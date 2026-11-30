import 'package:flutter/material.dart';
import '../../models/customer_model.dart';
import '../../repositories/auth_repository.dart';
import '../login_screen.dart';
import '../privacy_policy_screen.dart';

/// Halaman profil pelanggan, ditampilkan sebagai tab ketiga di beranda pelanggan.
/// Berisi data akun, form ganti password, kebijakan privasi, dan hapus akun permanen.
class ProfileScreen extends StatefulWidget {
  final CustomerModel customer;
  final int orderCount; // jumlah pesanan dari data server (dimuat beranda pelanggan)

  const ProfileScreen({super.key, required this.customer, this.orderCount = 0});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // key form untuk menjalankan validasi input
  final _formKey = GlobalKey<FormState>();

  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // status sembunyikan teks tiap kolom password
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  bool _isSaving = false; // status loading saat proses simpan asinkron
  String? _oldPasswordError; // pesan dari server jika password lama salah

  @override
  void dispose() {
    // controller dibersihkan agar tidak memory leak
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // UUID 36 karakter dipersingkat agar ramah dibaca; ID pendek (mis. di tes) ditampilkan utuh
  static String _formatCustomerId(String rawId) {
    final isUuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
        .hasMatch(rawId);
    if (!isUuid) return rawId;
    return 'YALT-${rawId.substring(0, 8).toUpperCase()}';
  }

  // fungsi simpan password baru secara asinkron
  Future<void> _changePassword() async {
    // tutup keyboard lalu hentikan proses jika ada input yang tidak valid
    FocusScope.of(context).unfocus();
    _oldPasswordError = null;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    // cek password lama lalu simpan password baru di Supabase Auth
    try {
      await AuthRepository.instance.changePassword(
        widget.customer.phone,
        _oldPasswordController.text,
        _newPasswordController.text,
      );
    } catch (e) {
      debugPrint('Ganti password gagal: $e');
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (e is AuthFailure && e.code != 'update_failed') {
        // tampilkan pesan di bawah kolom password lama
        _oldPasswordError = e.message;
        _formKey.currentState!.validate();
      } else {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            content: Text(
              e is AuthFailure
                  ? e.message
                  : 'Gagal mengubah password. Periksa koneksi internet lalu coba lagi.',
            ),
          ),
        );
      }
      return;
    }
    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    // kosongkan semua kolom form setelah berhasil
    _formKey.currentState!.reset();
    _oldPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Colors.green,
        content: Text('Password berhasil diubah. Gunakan password baru saat login berikutnya.'),
      ),
    );
  }

  // dialog konfirmasi hapus akun permanen (memenuhi Google Play Account Deletion Policy)
  Future<void> _showDeleteAccountDialog() async {
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(phone: widget.customer.phone),
    );
    if (deleted != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(
        backgroundColor: Colors.green,
        content: Text('Akun dan data pribadi Anda telah dihapus secara permanen.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;
    final orderCount = widget.orderCount;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      children: [
        // KARTU DATA AKUN
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: const Color(0xFF007BFF).withValues(alpha: 0.12),
                child: Text(
                  customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?',
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF007BFF)),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                customer.name,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text('Pelanggan', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const Divider(height: 28),
              _buildInfoRow(Icons.badge_outlined, 'ID Pelanggan', _formatCustomerId(customer.id)),
              _buildInfoRow(Icons.phone_outlined, 'Nomor HP', customer.phone),
              _buildInfoRow(Icons.receipt_long_outlined, 'Jumlah Pesanan', '$orderCount pesanan'),
            ],
          ),
        ),

        const SizedBox(height: 22),

        // FORM GANTI PASSWORD
        const Text(
          'Ganti Password',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPasswordField(
                  controller: _oldPasswordController,
                  label: 'Password Lama',
                  obscure: _obscureOld,
                  onToggle: () => setState(() => _obscureOld = !_obscureOld),
                  validator: (value) {
                    if ((value ?? '').isEmpty) return 'Password lama tidak boleh kosong';
                    // hasil pengecekan password lama dari server (jika salah)
                    return _oldPasswordError;
                  },
                ),
                const SizedBox(height: 12),
                _buildPasswordField(
                  controller: _newPasswordController,
                  label: 'Password Baru',
                  helperText: 'Minimal 6 karakter, tanpa spasi',
                  obscure: _obscureNew,
                  onToggle: () => setState(() => _obscureNew = !_obscureNew),
                  validator: (value) {
                    // validasi format memakai fungsi dari model
                    final error = CustomerModel.validatePassword(value ?? '');
                    if (error != null) return error;
                    if (value == _oldPasswordController.text) {
                      return 'Password baru harus berbeda dari password lama';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                _buildPasswordField(
                  controller: _confirmPasswordController,
                  label: 'Konfirmasi Password Baru',
                  obscure: _obscureConfirm,
                  onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                  validator: (value) {
                    if (value != _newPasswordController.text) return 'Konfirmasi password tidak sama';
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _changePassword,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007BFF),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.lock_reset),
                    label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Password Baru'),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 22),

        // PRIVASI & PENGHAPUSAN AKUN
        const Text(
          'Privasi & Akun',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        const SizedBox(height: 12),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined, color: Color(0xFF007BFF)),
                title: const Text('Kebijakan Privasi'),
                subtitle: const Text('Informasi data yang dikumpulkan dan keamanan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
                title: const Text('Hapus Akun Permanen', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                subtitle: const Text('Hapus akun login dan data pribadi Anda dari YALT'),
                trailing: const Icon(Icons.chevron_right, color: Colors.red),
                onTap: _showDeleteAccountDialog,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // baris info akun: ikon, label di kiri, nilai di kanan
  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade600),
          const SizedBox(width: 10),
          Text(label, style: TextStyle(color: Colors.grey.shade700)),
          const SizedBox(width: 12),
          // Expanded agar nilai panjang dipotong, bukan overflow
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // kolom password dengan tombol tampilkan / sembunyikan
  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
    required FormFieldValidator<String> validator,
    String? helperText,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        prefixIcon: const Icon(Icons.lock_outline),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        suffixIcon: IconButton(
          icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
          tooltip: obscure ? 'Tampilkan Password' : 'Sembunyikan Password',
          onPressed: onToggle,
        ),
      ),
      validator: validator,
    );
  }
}

/// Dialog konfirmasi penghapusan akun permanen dengan verifikasi password.
class _DeleteAccountDialog extends StatefulWidget {
  final String phone;

  const _DeleteAccountDialog({required this.phone});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _isDeleting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isDeleting = true);
    try {
      await AuthRepository.instance.deleteAccount(widget.phone, _passwordController.text);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Hapus akun gagal: $e');
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _errorMessage = e is AuthFailure ? e.message : 'Gagal menghapus akun. Coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Hapus Akun Permanen'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tindakan ini tidak dapat dibatalkan. Akun login, nama lengkap, dan nomor HP Anda akan dihapus permanen. '
              'Riwayat pesanan yang sudah selesai akan dianonimkan untuk pembukuan outlet.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              enabled: !_isDeleting,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Masukkan Password Saat Ini',
                prefixIcon: const Icon(Icons.lock_outline),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  tooltip: _obscure ? 'Tampilkan Password' : 'Sembunyikan Password',
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (value) => (value ?? '').isEmpty ? 'Password wajib diisi' : null,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 13)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
          onPressed: _isDeleting ? null : _submit,
          child: _isDeleting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Hapus Permanen'),
        ),
      ],
    );
  }
}
