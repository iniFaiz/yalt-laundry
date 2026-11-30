# Kebijakan Privasi YALT (Yet Another Laundry Tracking)

Terakhir diperbarui: 30 November 2026

YALT adalah aplikasi pelacakan pesanan laundry untuk outlet laundry. Kebijakan ini menjelaskan data apa yang dikumpulkan aplikasi, untuk apa data dipakai, dan bagaimana pengguna dapat menghapus akun serta datanya.

> Ganti semua teks dalam tanda `[...]` sebelum dipublikasikan ke URL publik.

## 1. Pengelola

Aplikasi dikelola oleh [nama pengelola / outlet laundry]. Kontak: [email kontak].

## 2. Data yang dikumpulkan

| Data | Sumber | Tujuan |
| --- | --- | --- |
| Nama lengkap | Diisi admin outlet saat mendaftarkan pelanggan | Identitas pada pesanan dan struk |
| Nomor HP | Diisi admin outlet | Nomor login dan identitas pelanggan |
| Password | Diisi admin (password awal) lalu dapat diganti pelanggan | Autentikasi; disimpan dalam bentuk hash (bcrypt) oleh Supabase Auth, tidak dapat dibaca siapa pun |
| Data pesanan (layanan, berat, harga, status, waktu) | Dibuat admin outlet | Menampilkan status, estimasi selesai, riwayat, dan struk digital |

Aplikasi **tidak** mengumpulkan lokasi, kontak, foto galeri, data iklan, maupun data pembayaran.

## 3. Izin kamera & SDK pemindai barcode

Izin kamera hanya dipakai di akun admin untuk memindai QR pengambilan pesanan. Gambar kamera diproses langsung di perangkat menggunakan **Google ML Kit** dan tidak disimpan maupun dikirim ke server. Hanya isi token QR yang dikirim ke server untuk verifikasi. Google ML Kit dapat mengumpulkan data diagnostik kinerja dasar sesuai kebijakan Google Play Services.

## 4. Penyimpanan dan keamanan

- Data disimpan di layanan cloud Supabase (PostgreSQL) dan dikirim melalui koneksi terenkripsi (HTTPS).
- Akses data dibatasi dengan Row Level Security: pelanggan hanya dapat melihat pesanannya sendiri; pengelolaan data hanya dapat dilakukan admin.
- Data tidak dijual dan tidak dibagikan ke pihak ketiga untuk iklan; pemrosesan hanya dilakukan oleh penyedia infrastruktur (Supabase) dan SDK pemindai barcode di perangkat (Google ML Kit).

## 5. Masa simpan

Data akun dan riwayat pesanan disimpan selama akun aktif untuk keperluan pelacakan dan riwayat transaksi outlet.

## 6. Penghapusan akun dan data

Pelanggan dapat menghapus akun dan data pribadinya secara permanen kapan saja melalui dua cara:

1. **Di dalam aplikasi**: buka menu **Profil → Privasi & Akun → Hapus Akun Permanen**, lalu masukkan password saat ini untuk konfirmasi (pastikan tidak ada cucian yang masih aktif/belum diambil). Penghapusan diproses **seketika**.
2. **Di luar aplikasi (web/kontak)**: jika aplikasi sudah dihapus, pelanggan dapat meminta penghapusan akun melalui outlet secara langsung atau mengirim email ke [email kontak] dengan menyertakan nomor HP yang terdaftar. Permintaan diproses paling lambat 7–30 hari.

Saat akun dihapus, kredensial login, nama lengkap, dan nomor HP **dihapus permanen**. Catatan transaksi pesanan yang telah selesai disimpan dalam bentuk **anonim** (tanpa nama, nomor HP, atau tautan akun) untuk keperluan pembukuan outlet.

## 7. Anak-anak

Aplikasi tidak ditujukan untuk anak di bawah 13 tahun.

## 8. Perubahan kebijakan

Perubahan kebijakan akan diumumkan melalui halaman ini dan di menu **Kebijakan Privasi** di dalam aplikasi dengan memperbarui tanggal di atas.
