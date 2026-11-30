import 'package:flutter/material.dart';
import '../../models/customer_model.dart';
import '../../repositories/auth_repository.dart';
import '../login_screen.dart';
import '../privacy_policy_screen.dart';
import 'service_screen.dart';
import 'order_entry_screen.dart';
import 'order_monitoring_screen.dart';
import 'customer_screen.dart';

class AdminDashboard extends StatefulWidget {
  final CustomerModel? admin;

  const AdminDashboard({super.key, this.admin});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  // var index tab aktif
  int _currentIndex = 0;

  // tab dibuat saat pertama kali dibuka lalu dipertahankan di IndexedStack
  // agar draft Kasir POS tidak hilang saat pindah tab dan tidak boros request di awal
  final Set<int> _visitedTabs = {0};

  final _posKey = GlobalKey<OrderEntryScreenState>();
  final _monitoringKey = GlobalKey<OrderMonitoringScreenState>();
  final _customerKey = GlobalKey<CustomerScreenState>();
  final _serviceKey = GlobalKey<ServiceScreenState>();

  void _selectTab(int index) {
    final alreadyVisited = _visitedTabs.contains(index);
    setState(() {
      _currentIndex = index;
      _visitedTabs.add(index);
    });
    if (!alreadyVisited) return;
    // segarkan data referensi secara ringan tanpa menghapus isian form
    switch (index) {
      case 0:
        _posKey.currentState?.refreshReferenceData();
      case 1:
        _monitoringKey.currentState?.refresh();
      case 2:
        _customerKey.currentState?.refresh();
      case 3:
        _serviceKey.currentState?.refresh();
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AdminChangePasswordDialog(phone: widget.admin?.phone ?? ''),
    );
    if (changed != true || !mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Colors.green,
        content: Text('Password admin berhasil diubah.'),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Keluar'),
        content: const Text('Apakah kamu yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              // hapus sesi Supabase Auth, lalu kembali ke login
              await AuthRepository.instance.signOut();
              if (!context.mounted) return;
              // kembali ke Login pakai push & bersihkan riwayat halaman
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel Kasir / Admin'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lock_reset),
            tooltip: 'Ganti Password Admin',
            onPressed: _showChangePasswordDialog,
          ),
          IconButton(
            icon: const Icon(Icons.privacy_tip_outlined),
            tooltip: 'Kebijakan Privasi',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            tooltip: 'Keluar Akun',
            onPressed: () => _showLogoutDialog(context),
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          OrderEntryScreen(key: _posKey),
          _visitedTabs.contains(1) ? OrderMonitoringScreen(key: _monitoringKey) : const SizedBox.shrink(),
          _visitedTabs.contains(2) ? CustomerScreen(key: _customerKey) : const SizedBox.shrink(),
          _visitedTabs.contains(3) ? ServiceScreen(key: _serviceKey) : const SizedBox.shrink(),
        ],
      ),
      // navbarnya
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            label: 'Kasir POS',
          ),
          NavigationDestination(
            icon: Icon(Icons.track_changes_outlined),
            selectedIcon: Icon(Icons.track_changes),
            label: 'Monitoring',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Pelanggan',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_laundry_service_outlined),
            selectedIcon: Icon(Icons.local_laundry_service),
            label: 'Layanan',
          ),
        ],
      ),
    );
  }
}

/// Dialog ganti password khusus admin dari AppBar Panel Kasir / Admin.
class _AdminChangePasswordDialog extends StatefulWidget {
  final String phone;

  const _AdminChangePasswordDialog({required this.phone});

  @override
  State<_AdminChangePasswordDialog> createState() => _AdminChangePasswordDialogState();
}

class _AdminChangePasswordDialogState extends State<_AdminChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _oldController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSaving = false;
  String? _oldError;
  String? _generalError;

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _oldError = null;
    setState(() => _generalError = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await AuthRepository.instance.changePassword(
        widget.phone,
        _oldController.text,
        _newController.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Ganti password admin gagal: $e');
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (e is AuthFailure && e.code != 'update_failed') {
        _oldError = e.message;
        _formKey.currentState!.validate();
      } else {
        setState(() {
          _generalError = e is AuthFailure ? e.message : 'Gagal mengubah password. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Ganti Password Admin'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _oldController,
              enabled: !_isSaving,
              obscureText: _obscureOld,
              decoration: InputDecoration(
                labelText: 'Password Lama',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscureOld ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscureOld = !_obscureOld),
                ),
              ),
              validator: (v) => (v ?? '').isEmpty ? 'Password lama tidak boleh kosong' : _oldError,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _newController,
              enabled: !_isSaving,
              obscureText: _obscureNew,
              decoration: InputDecoration(
                labelText: 'Password Baru',
                helperText: 'Minimal 6 karakter, tanpa spasi',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscureNew ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscureNew = !_obscureNew),
                ),
              ),
              validator: (v) {
                final err = CustomerModel.validatePassword(v ?? '');
                if (err != null) return err;
                if (v == _oldController.text) return 'Password baru harus berbeda dari password lama';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmController,
              enabled: !_isSaving,
              obscureText: _obscureConfirm,
              decoration: InputDecoration(
                labelText: 'Konfirmasi Password Baru',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              validator: (v) => v != _newController.text ? 'Konfirmasi password tidak sama' : null,
            ),
            if (_generalError != null) ...[
              const SizedBox(height: 12),
              Text(_generalError!, style: const TextStyle(color: Colors.red, fontSize: 13)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          child: _isSaving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Simpan'),
        ),
      ],
    );
  }
}
