import 'package:flutter/material.dart';

/// Halaman Kebijakan Privasi dan Penghapusan Akun di dalam aplikasi.
/// Dapat dibuka dari halaman Login maupun tab Profil tanpa bergantung koneksi internet.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Kebijakan Privasi'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kebijakan Privasi YALT',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 4),
                Text(
                  'Terakhir diperbarui: 30 November 2026',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                SizedBox(height: 12),
                Text(
                  'YALT (Yet Another Laundry Tracking) adalah aplikasi pelacakan pesanan laundry '
                  'untuk outlet laundry. Kebijakan ini menjelaskan data apa yang dikumpulkan, '
                  'tujuan penggunaannya, serta hak Anda untuk menghapus akun dan data pribadi.',
                  style: TextStyle(height: 1.5),
                ),
                SizedBox(height: 18),
                _Section(
                  title: '1. Data yang Dikumpulkan',
                  body:
                      '• Nama lengkap: identitas pelanggan pada pesanan dan struk digital.\n'
                      '• Nomor HP: dipakai sebagai identitas login dan informasi pesanan.\n'
                      '• Password: disimpan dalam bentuk hash terenkripsi oleh Supabase Auth dan tidak dapat dibaca siapa pun.\n'
                      '• Data pesanan laundry (layanan, berat, tarif, status, dan waktu): untuk menampilkan status, estimasi selesai, riwayat, serta struk digital.\n\n'
                      'YALT tidak mengumpulkan data lokasi, daftar kontak, foto galeri, ID iklan, maupun informasi kartu pembayaran.',
                ),
                _Section(
                  title: '2. Penggunaan Izin Kamera',
                  body:
                      'Izin kamera hanya digunakan pada akun admin/kasir untuk memindai QR Code pengambilan cucian. '
                      'Gambar kamera diproses langsung di perangkat menggunakan Google ML Kit dan tidak pernah disimpan atau dikirim ke server. '
                      'Hanya kode token QR yang dikirim ke server untuk verifikasi.',
                ),
                _Section(
                  title: '3. Penyimpanan, Keamanan & Layanan Pihak Ketiga',
                  body:
                      '• Seluruh komunikasi aplikasi dengan server menggunakan koneksi terenkripsi HTTPS.\n'
                      '• Data disimpan di infrastruktur cloud Supabase (PostgreSQL) dengan pembatasan Row Level Security: pelanggan hanya dapat melihat pesanannya sendiri.\n'
                      '• SDK pemindai barcode (Google ML Kit) dapat mengumpulkan data diagnostik kinerja dasar sesuai kebijakan Google Play Services.\n'
                      '• Data pribadi tidak pernah dijual atau dibagikan untuk kepentingan periklanan.',
                ),
                _Section(
                  title: '4. Penghapusan Akun dan Data',
                  body:
                      'Pelanggan dapat menghapus akun dan data pribadinya secara permanen kapan saja melalui:\n'
                      '• Di dalam aplikasi: buka tab Profil → Privasi & Akun → Hapus Akun Permanen (pastikan tidak ada cucian yang sedang berlangsung).\n'
                      '• Di luar aplikasi: hubungi outlet laundry atau pengelola aplikasi melalui tautan penghapusan akun pada halaman Play Store dengan menyertakan nomor HP terdaftar.\n\n'
                      'Saat akun dihapus, kredensial login, nama lengkap, dan nomor HP akan dihapus permanen. '
                      'Catatan transaksi pesanan yang telah selesai dapat disimpan dalam bentuk anonim (tanpa nama dan nomor HP) untuk keperluan pembukuan outlet.',
                ),
                _Section(
                  title: '5. Anak-Anak',
                  body: 'Aplikasi ini tidak ditujukan untuk anak di bawah usia 13 tahun.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String body;

  const _Section({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(body, style: const TextStyle(height: 1.5, color: Colors.black87)),
        ],
      ),
    );
  }
}
