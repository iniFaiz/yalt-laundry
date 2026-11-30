import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/env.dart';
import 'models/customer_model.dart';
import 'repositories/auth_repository.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'widgets/app_logo.dart';

Future<void> main() async {
  // binding harus siap sebelum inisialisasi plugin
  WidgetsFlutterBinding.ensureInitialized();

  // tampilkan petunjuk di layar (bukan crash) jika app dijalankan tanpa .env
  if (Env.isMissing) {
    runApp(const _MissingConfigApp());
    return;
  }
  // inisialisasi client Supabase sekali di awal, dipakai lewat Supabase.instance.client
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yalt',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF007BFF),
          primary: const Color(0xFF007BFF),
        ),
        scaffoldBackgroundColor: Colors.white,
      ),
      // cek sesi tersimpan dulu agar pengguna tidak perlu login ulang setiap buka aplikasi
      home: const _AuthGate(),
    );
  }
}

/// Gerbang awal: memulihkan sesi Supabase tersimpan jika ada, atau menampilkan LoginScreen.
/// Jika gagal karena jaringan offline, sesi tetap dipertahankan dan pengguna bisa menekan Coba Lagi.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late Future<CustomerModel?> _sessionFuture = AuthRepository.instance.restoreSession();

  void _retry() {
    setState(() {
      _sessionFuture = AuthRepository.instance.restoreSession();
    });
  }

  Future<void> _signOutToLogin() async {
    await AuthRepository.instance.signOut();
    if (!mounted) return;
    setState(() {
      _sessionFuture = Future<CustomerModel?>.value(null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CustomerModel?>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppLogo(size: 96),
                  SizedBox(height: 20),
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ],
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          final message = snapshot.error is AuthFailure
              ? (snapshot.error as AuthFailure).message
              : 'Tidak dapat terhubung ke server. Periksa koneksi internet lalu coba lagi.';
          return Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppLogo(size: 88),
                      const SizedBox(height: 20),
                      const Icon(Icons.cloud_off, size: 40, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text(message, textAlign: TextAlign.center),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _retry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _signOutToLogin,
                        child: const Text('Keluar ke Halaman Login'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        final user = snapshot.data;
        if (user != null) {
          return HomeScreen(currentUser: user);
        }
        return const LoginScreen();
      },
    );
  }
}

// layar petunjuk saat SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY tidak terisi
class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.settings_suggest_outlined, size: 64, color: Color(0xFF007BFF)),
                SizedBox(height: 16),
                Text(
                  'Konfigurasi Supabase belum terisi',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 12),
                Text(
                  'Jalankan aplikasi dengan file .env:\n\nflutter run --dart-define-from-file=.env',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
