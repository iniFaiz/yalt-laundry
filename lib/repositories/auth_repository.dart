import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/customer_model.dart';
import 'api_error.dart';

// error login / ganti password / hapus akun yang pesannya siap ditampilkan ke pengguna
class AuthFailure implements Exception {
  final String message;
  final String? code; // misal: 'update_failed', 'delete_failed', 'network_error'

  const AuthFailure(this.message, {this.code});

  @override
  String toString() => message;
}

// akses Supabase Auth + tabel profiles, terpisah dari UI
class AuthRepository {
  // instance yang dipakai aplikasi, bisa diganti versi palsu saat tes
  static AuthRepository instance = AuthRepository();

  SupabaseClient get _client => Supabase.instance.client;

  // Supabase Auth memakai email, jadi nomor HP diubah menjadi email internal
  static String emailFromPhone(String phone) => '${phone.trim()}@yalt.test';

  // gunakan email akun aktif di Auth bila tersedia agar tetap valid meski nomor HP baru diubah admin
  String _activeEmail(String fallbackPhone) => _client.auth.currentUser?.email ?? emailFromPhone(fallbackPhone);

  // pulihkan sesi login tersimpan saat aplikasi dibuka ulang (null jika belum login).
  // Error jaringan tidak menghapus sesi (lempar AuthFailure code='network_error') agar user
  // tidak langsung ter-logout hanya karena membuka aplikasi saat offline.
  Future<CustomerModel?> restoreSession() async {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    try {
      return await _fetchProfile(session.user.id);
    } on AuthFailure {
      // profil sudah dihapus: bersihkan sesi lokal dan arahkan ke login
      await signOut();
      return null;
    } on AuthApiException {
      // token tidak valid / kedaluwarsa di server
      await signOut();
      return null;
    } on PostgrestException catch (e) {
      if (e.code == '42501' || e.code == 'PGRST301' || e.code == 'PGRST302') {
        await signOut();
        return null;
      }
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa koneksi internet lalu coba lagi.',
        code: 'network_error',
      );
    } catch (_) {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa koneksi internet lalu coba lagi.',
        code: 'network_error',
      );
    }
  }

  // ambil profil terbaru pengguna yang sedang login (misal setelah admin mengubah nama/nomor HP)
  Future<CustomerModel?> fetchCurrentProfile() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;
    final row = await _client.from('profiles').select('id, full_name, phone, role').eq('id', userId).maybeSingle();
    if (row == null) return null;
    return CustomerModel.fromJson(row);
  }

  // POST /auth/v1/token?grant_type=password lalu GET /rest/v1/profiles
  Future<CustomerModel> signIn(String phone, String password) async {
    try {
      final response = await _client.auth.signInWithPassword(email: emailFromPhone(phone), password: password);
      return await _fetchProfile(response.user!.id);
    } on AuthApiException catch (e) {
      if (e.code == 'invalid_credentials') {
        throw const AuthFailure('Nomor HP atau password salah');
      }
      throw AuthFailure('Login gagal: ${e.message}');
    } on AuthException catch (_) {
      throw const AuthFailure('Tidak dapat terhubung ke server. Periksa koneksi internet.');
    }
  }

  // hapus sesi; jika server tidak terjangkau, cukup hapus sesi di perangkat
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      await _client.auth.signOut(scope: SignOutScope.local);
    }
  }

  // cek password lama dengan login ulang, lalu simpan password baru
  Future<void> changePassword(String phone, String oldPassword, String newPassword) async {
    try {
      await _client.auth.signInWithPassword(email: _activeEmail(phone), password: oldPassword);
    } on AuthApiException catch (e) {
      if (e.code == 'invalid_credentials') {
        throw const AuthFailure('Password lama salah');
      }
      throw AuthFailure('Verifikasi password gagal: ${e.message}', code: 'update_failed');
    } on AuthException catch (_) {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        code: 'update_failed',
      );
    }

    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthApiException catch (e) {
      if (e.code == 'same_password') {
        throw const AuthFailure('Password baru harus berbeda dari password lama', code: 'update_failed');
      }
      if (e.code == 'weak_password') {
        throw const AuthFailure(
          'Password terlalu lemah atau pernah bocor. Gunakan kombinasi lain.',
          code: 'update_failed',
        );
      }
      throw AuthFailure('Gagal mengubah password: ${e.message}', code: 'update_failed');
    } on AuthException catch (_) {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        code: 'update_failed',
      );
    }
  }

  // hapus akun pelanggan sendiri secara permanen (verifikasi password + RPC sp_delete_my_account)
  Future<void> deleteAccount(String phone, String password) async {
    try {
      await _client.auth.signInWithPassword(email: _activeEmail(phone), password: password);
    } on AuthApiException catch (e) {
      if (e.code == 'invalid_credentials') {
        throw const AuthFailure('Password salah');
      }
      throw AuthFailure('Verifikasi password gagal: ${e.message}', code: 'delete_failed');
    } on AuthException catch (_) {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        code: 'delete_failed',
      );
    }

    try {
      await _client.rpc('sp_delete_my_account');
    } catch (e) {
      throw AuthFailure(
        apiErrorMessage(e, fallback: 'Gagal menghapus akun. Periksa koneksi internet lalu coba lagi.'),
        code: 'delete_failed',
      );
    }

    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // akun sudah terhapus di server; abaikan error pembersihan sesi lokal
    }
  }

  Future<CustomerModel> _fetchProfile(String userId) async {
    final row = await _client.from('profiles').select('id, full_name, phone, role').eq('id', userId).maybeSingle();
    if (row == null) {
      await _client.auth.signOut();
      throw const AuthFailure('Profil akun tidak ditemukan. Hubungi admin.');
    }
    // password tidak pernah diambil dari server
    return CustomerModel.fromJson(row);
  }
}
