# Murojaah Tracker — Pondasi Lintas Platform (Android & iOS)

Aplikasi Murojaah & Tahfidz Al-Qur'an 15 Baris *offline-first* dengan desain bersih (*Apple feeling* / *anti-slop*), dibangun tanpa perlu menginstal Android Studio atau Xcode di perangkat lokal.

## Fitur Inti yang Sudah Tertanam
1. **Halaman 1 — Mode Hafalan (Mushaf 15 Baris Fullscreen):** Navigasi *swipe* kanan-ke-kiri mulus tanpa jeda putih (*pre-rendered*), mode fokus layar penuh (ketuk sekali), dan sorot baris aktif.
2. **Halaman 2 — Mode Audio Murojaah:** Pemutar per halaman atau per ayat dengan pengulangan (`1x`, `3x`, `5x`, `10x`, `∞ Loop`) dan dukungan *background audio*.
3. **Halaman 3 — Mode Murojaah Blur 50% + Ra'sul Ayat Sejajar Baris:** Halaman mushaf di-blur 50% (atau mode Tutup/Buka), dilengkapi kolom *Ra'sul Ayat* di samping bingkai yang sejajar presisi pada 15 baris mushaf serta fitur **Hold-to-Peek** yang otomatis mencatat titik lupa ke database lokal.
4. **Statistik & AI Murojaah Coach:** Pelacakan kekuatan hafalan (*Mutqin*, *Perlu Dijaga*, *Titik Rawan*) dan rekomendasi rencana harian otomatis yang tetap bekerja saat offline.

## Cara Menggunakan Paket Ini di GitHub (Dari 0)
1. Ekstrak file ZIP ini.
2. Buat repositori baru di GitHub, lalu unggah seluruh isi folder ini ke repositori tersebut.
3. Buka tab **Actions** di repositori GitHub Anda:
   - Pilih **Preview UI di Browser HP (GitHub Pages)** untuk melihat tampilan aplikasi langsung di browser HP tanpa mengunduh APK.
   - Pilih **Build Android APK & Play Store AAB** lalu klik **Run workflow** untuk mendapatkan file `.apk` siap instal di HP Android.
   - Saat siap rilis ke Apple App Store di masa depan, jalankan workflow **Build iOS (App Store / TestFlight Ready)**.
