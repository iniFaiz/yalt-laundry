import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/main.dart';
import 'package:my_app/repositories/auth_repository.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fakes.dart';

// login dengan mengisi nomor hp & password lalu tekan tombol login
Future<void> _login(WidgetTester tester, String phone, String password) async {
  await tester.enterText(find.byType(TextField).at(0), phone);
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
  await tester.pumpAndSettle();
}

void main() {
  late FakeBackend backend;

  // client Supabase palsu agar Supabase.instance tersedia; semua repository diganti versi palsu
  setUpAll(() async {
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test-key',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryAsyncStorage(),
        detectSessionInUri: false,
      ),
    );
  });

  // ukuran layar seperti hp (360 x 800) dan data palsu yang baru di setiap tes
  setUp(() {
    backend = FakeBackend()..install();
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(1080, 2400);
    view.devicePixelRatio = 3.0;
  });

  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first.reset();
  });

  testWidgets('Halaman login tampil, toggle password, dan Kebijakan Privasi berfungsi', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Yalt'), findsOneWidget);
    expect(find.text('Nomor HP (Contoh: 081234567890)'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);

    // ikon mata untuk tampilkan / sembunyikan password
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

    // tautan kebijakan privasi dapat dibuka dari halaman login
    await tester.tap(find.text('Kebijakan Privasi'));
    await tester.pumpAndSettle();
    expect(find.text('Kebijakan Privasi YALT'), findsOneWidget);
    expect(find.textContaining('Hapus Akun Permanen'), findsOneWidget);
  });

  testWidgets('Login gagal menampilkan pesan error', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '081234567890', 'salah');

    expect(find.text('Nomor HP atau password salah'), findsOneWidget);
  });

  testWidgets('Login admin masuk ke panel admin dan bisa ganti password', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '081111111111', 'ayamgoreng');

    expect(find.text('Panel Kasir / Admin'), findsOneWidget);

    // ganti password admin langsung dari AppBar
    await tester.tap(find.byTooltip('Ganti Password Admin'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'ayamgoreng');
    await tester.enterText(find.byType(TextFormField).at(1), 'adminbaru123');
    await tester.enterText(find.byType(TextFormField).at(2), 'adminbaru123');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Password admin berhasil diubah.'), findsOneWidget);
    expect(backend.passwords['081111111111'], 'adminbaru123');

    // semua tab admin bisa dibuka tanpa error tampilan
    await tester.tap(find.text('Monitoring'));
    await tester.pumpAndSettle();
    expect(find.text('Monitoring & Laporan'), findsOneWidget);

    await tester.tap(find.text('Layanan'));
    await tester.pumpAndSettle();
    expect(find.text('Master Layanan & Tarif'), findsOneWidget);
    expect(find.text('Cuci Kilat'), findsOneWidget);
  });

  testWidgets('Pelanggan membuka detail pesanan: timeline, QR aktif, struk, lalu kembali', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '081234567890', 'ayamgoreng');
    expect(find.text('Halo, Budi Santoso 👋'), findsOneWidget);
    // pesanan milik pelanggan lain tidak tampil
    expect(find.text('ORD-00002'), findsNothing);

    // push ke halaman detail pesanan
    await tester.tap(find.text('ORD-00001'));
    await tester.pumpAndSettle();
    expect(find.text('Detail ORD-00001'), findsOneWidget);
    // timeline: waktu tiap langkah diambil dari riwayat status, 4 langkah muat dalam satu layar
    expect(find.text('Siap Diambil'), findsWidgets);
    expect(find.text('Selesai'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Selesai')).dy, lessThan(800));
    final qrMessage = find.text('Tunjukkan QR ini ke kasir saat mengambil pakaian');
    await tester.dragUntilVisible(qrMessage, find.byType(ListView).last, const Offset(0, -200));
    expect(qrMessage, findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    // struk digital memakai snapshot tarif: 3 kg x Rp 8.000
    await tester.dragUntilVisible(find.text('Total Bayar'), find.byType(ListView).last, const Offset(0, -200));
    expect(find.text('Rp 24.000'), findsWidgets);
    expect(find.text('3 kg × Rp 8.000 / kg'), findsOneWidget);

    // pop kembali ke beranda pelanggan
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Halo, Budi Santoso 👋'), findsOneWidget);
  });

  testWidgets('Admin menambah pelanggan baru di tab Pelanggan', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '081111111111', 'ayamgoreng');

    // buka tab data pelanggan
    await tester.tap(find.text('Pelanggan'));
    await tester.pumpAndSettle();
    expect(find.text('Data Pelanggan'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('081234567890 • 1 pesanan'), findsOneWidget);

    // nomor hp salah format memunculkan pesan validasi
    await tester.tap(find.text('Tambah Pelanggan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Rina Kusuma');
    await tester.enterText(find.byType(TextFormField).at(1), '123');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Nomor HP harus diawali 08 dan berisi 10-13 angka'), findsOneWidget);
    // password awal wajib diisi admin (tidak ada password bawaan)
    expect(find.text('Password tidak boleh kosong'), findsOneWidget);

    // nomor hp benar dan password awal terisi, pelanggan tersimpan dan tampil di daftar
    await tester.enterText(find.byType(TextFormField).at(1), '085700000001');
    await tester.enterText(find.byType(TextFormField).at(2), 'rahasia123');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Rina Kusuma'), findsOneWidget);
    expect(find.text('085700000001 • 0 pesanan'), findsOneWidget);

    // pelanggan yang sudah punya pesanan ditolak dihapus (aturan dari server)
    await tester.tap(find.byTooltip('Hapus Pelanggan').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Pelanggan tidak bisa dihapus karena sudah memiliki riwayat pesanan'), findsOneWidget);
  });

  testWidgets('Kasir POS registrasi pelanggan baru lalu langsung buat pesanan', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '081111111111', 'ayamgoreng');

    // buka dialog registrasi dari tab Kasir POS (dialog yang sama dengan tab Pelanggan)
    await tester.tap(find.byTooltip('Registrasi Pelanggan Baru'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Andi Wijaya');
    await tester.enterText(find.byType(TextFormField).at(2), 'rahasia123');

    // nomor hp yang sudah dipakai pelanggan lain ditolak server
    await tester.enterText(find.byType(TextFormField).at(1), '081234567890');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Nomor HP sudah terdaftar'), findsOneWidget);

    // nomor hp baru tersimpan dan pelanggan langsung terpilih di dropdown
    await tester.enterText(find.byType(TextFormField).at(1), '085700000002');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Andi Wijaya (085700000002)'), findsOneWidget);
    // tunggu snackbar sukses hilang agar tidak menutupi tombol simpan
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // pilih layanan dan isi berat
    final serviceDropdown = find.byType(DropdownButtonFormField<String>).at(1);
    await tester.ensureVisible(serviceDropdown);
    await tester.tap(serviceDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuci Kering (Rp 6.000 / kg)').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Contoh: 3.5'), '2');
    await tester.pumpAndSettle();
    final totalRow = find.ancestor(of: find.text('Total Tagihan:'), matching: find.byType(Row));
    expect(find.descendant(of: totalRow, matching: find.text('Rp 12.000')), findsOneWidget);

    // simpan pesanan: struk digital tampil, form kembali kosong
    final submitButton = find.text('Buat Pesanan & Cetak Bukti');
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(find.text('Pesanan untuk "Andi Wijaya" berhasil dibuat!'), findsOneWidget);
    expect(find.text('Bukti Pesanan'), findsOneWidget);
    expect(find.text('ORD-00003'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(find.text('-- Pilih Pelanggan --'), findsOneWidget);
    expect(find.text('Pilih Layanan'), findsOneWidget);
    expect(backend.orders.first.customerName, 'Andi Wijaya');
  });

  testWidgets('Admin mengubah status pesanan di Monitoring', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '081111111111', 'ayamgoreng');
    await tester.tap(find.text('Monitoring'));
    await tester.pumpAndSettle();

    // ORD-00002 masih diterima -> tombol Mulai Cuci (geser daftar agar tidak tertutup tombol scan)
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai Cuci'));
    await tester.pumpAndSettle();
    expect(find.text('Pesanan ORD-00002 sekarang berstatus: Sedang Dicuci'), findsOneWidget);
    expect(backend.orders.firstWhere((o) => o.code == 'ORD-00002').status, 'dicuci');

    // pesanan siap diambil tidak punya tombol, hanya lewat scan QR
    expect(find.text('Menunggu Scan QR Pelanggan'), findsOneWidget);
  });

  testWidgets('Pelanggan ganti password di tab Profil lalu login dengan password baru', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '089876543210', 'ayamgoreng');

    // buka tab profil
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Ganti Password'), findsOneWidget);
    expect(find.text('CUST-02'), findsOneWidget);
    expect(find.text('1 pesanan'), findsOneWidget);

    final saveButton = find.text('Simpan Password Baru');

    // konfirmasi tidak sama memunculkan pesan validasi
    await tester.enterText(find.byType(TextFormField).at(0), 'salah123');
    await tester.enterText(find.byType(TextFormField).at(1), 'rahasia123');
    await tester.enterText(find.byType(TextFormField).at(2), 'rahasia999');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi password tidak sama'), findsOneWidget);

    // password lama salah ditolak oleh server
    await tester.enterText(find.byType(TextFormField).at(2), 'rahasia123');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('Password lama salah'), findsOneWidget);

    // input benar, password tersimpan dan form kosong lagi
    await tester.enterText(find.byType(TextFormField).at(0), 'ayamgoreng');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(
      find.text('Password berhasil diubah. Gunakan password baru saat login berikutnya.'),
      findsOneWidget,
    );

    // logout, password lama ditolak dan password baru diterima
    await tester.tap(find.byTooltip('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Keluar'));
    await tester.pumpAndSettle();

    await _login(tester, '089876543210', 'ayamgoreng');
    expect(find.text('Nomor HP atau password salah'), findsOneWidget);

    await _login(tester, '089876543210', 'rahasia123');
    expect(find.text('Halo, Siti Rahma 👋'), findsOneWidget);
  });

  testWidgets('Pelanggan hapus akun permanen di Profil: ditolak saat ada cucian aktif, berhasil saat selesai',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    // Budi Santoso punya ORD-00001 yang masih aktif (siap_diambil)
    await _login(tester, '081234567890', 'ayamgoreng');
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    final deleteTile = find.text('Hapus Akun Permanen');
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.ensureVisible(deleteTile);
    await tester.pumpAndSettle();
    await tester.tap(deleteTile);
    await tester.pumpAndSettle();

    // ditolak karena masih ada cucian aktif
    await tester.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)),
      'ayamgoreng',
    );
    await tester.tap(find.text('Hapus Permanen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('masih ada cucian yang sedang berlangsung'), findsOneWidget);

    // selesaikan pesanan di backend, lalu coba hapus lagi -> berhasil & kembali ke Login
    backend.orders[0] = backend.copyWithStatus(backend.orders[0], 'diambil', usedAt: DateTime.now());
    await tester.tap(find.text('Hapus Permanen'));
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Akun dan data pribadi Anda telah dihapus secara permanen.'), findsOneWidget);
    expect(backend.users.any((u) => u.phone == '081234567890'), isFalse);
  });

  testWidgets('Sesi tersimpan dipulihkan otomatis tanpa perlu login ulang', (WidgetTester tester) async {
    AuthRepository.instance = FakeAuthRepository(backend, savedUser: backend.users[1]);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Halo, Budi Santoso 👋'), findsOneWidget);
    expect(find.text('Login'), findsNothing);
  });

  testWidgets('Offline saat restoreSession tidak langsung logout dan bisa Coba Lagi', (WidgetTester tester) async {
    final fakeAuth = FakeAuthRepository(
      backend,
      savedUser: backend.users[1],
      failRestoreWithNetworkError: true,
    );
    AuthRepository.instance = fakeAuth;
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    // sesi tidak dihapus; tampil tombol Coba Lagi
    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(fakeAuth.savedUser, isNotNull);

    // koneksi pulih -> tekan Coba Lagi langsung masuk ke beranda
    fakeAuth.failRestoreWithNetworkError = false;
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Halo, Budi Santoso 👋'), findsOneWidget);
  });

  testWidgets('Form layanan menampilkan validasi dan menyimpan layanan baru urut abjad', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '081111111111', 'ayamgoreng');
    await tester.tap(find.text('Layanan'));
    await tester.pumpAndSettle();

    // tekan simpan dalam kondisi kosong -> muncul pesan validasi
    await tester.tap(find.text('Tambah Layanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Nama layanan tidak boleh kosong'), findsOneWidget);
    expect(find.text('Tarif per kg harus lebih dari 0'), findsOneWidget);

    // isi valid (termasuk format ribuan bertitik) -> tersimpan
    await tester.enterText(find.byType(TextFormField).at(0), 'Bedcover');
    await tester.enterText(find.byType(TextFormField).at(1), '15.000');
    await tester.enterText(find.byType(TextFormField).at(2), '72');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Bedcover'), findsOneWidget);
    expect(find.text('Rp 15.000 / kg • ±3 hari'), findsOneWidget);
  });

  testWidgets('Pencarian Monitoring & Pelanggan berfungsi serta draft POS bertahan saat pindah tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await _login(tester, '081111111111', 'ayamgoreng');

    // isi berat di Kasir POS lalu pindah ke Monitoring
    await tester.enterText(find.widgetWithText(TextField, 'Contoh: 3.5'), '4.5');
    await tester.tap(find.text('Monitoring'));
    await tester.pumpAndSettle();

    // cari berdasarkan kode pesanan (hanya 1 TextField pencarian untuk kedua tab)
    final monitoringSearch = find.widgetWithText(TextField, 'Cari kode ORD, nama, atau nomor HP...');
    expect(monitoringSearch, findsOneWidget);
    await tester.enterText(monitoringSearch, 'ORD-00001');
    await tester.pumpAndSettle();
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Siti Rahma'), findsNothing);

    // hasil kosong tetap mempertahankan kolom pencarian
    await tester.enterText(monitoringSearch, 'TIDAKADA');
    await tester.pumpAndSettle();
    expect(find.text('Pesanan tidak ditemukan untuk "TIDAKADA"'), findsOneWidget);
    expect(monitoringSearch, findsOneWidget);

    // pindah ke Pelanggan dan cari nama
    await tester.tap(find.text('Pelanggan'));
    await tester.pumpAndSettle();
    final customerSearch = find.widgetWithText(TextField, 'Cari nama atau nomor HP...');
    await tester.enterText(customerSearch, 'Siti');
    await tester.pumpAndSettle();
    expect(find.text('Siti Rahma'), findsWidgets);
    expect(find.text('Budi Santoso'), findsNothing);

    // kembali ke Kasir POS: isian berat tetap tersimpan
    await tester.tap(find.text('Kasir POS'));
    await tester.pumpAndSettle();
    expect(find.text('4.5'), findsOneWidget);
  });
}

// penyimpanan PKCE di memori, pengganti SharedPreferences saat tes
class _MemoryAsyncStorage extends GotrueAsyncStorage {
  final Map<String, String> _data = {};

  @override
  Future<String?> getItem({required String key}) async => _data[key];

  @override
  Future<void> removeItem({required String key}) async => _data.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async => _data[key] = value;
}
