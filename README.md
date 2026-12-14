# Murojaah Tracker v2 — Mushaf Madinah 15 Baris Offline-First

Aplikasi Murojaah & Tahfidz Al-Qur'an 15 Baris standar Mushaf Madinah untuk **Android**, **iOS**, dan **Web Preview**.

## Fitur Utama v2
1. **Menu Utama (Beranda Hub):** Profil penghafal, jam real-time, kalender Hijriah, jadwal waktu sholat 5 waktu offline (standar Kemenag RI, 20 kota Indonesia, default Banjarbaru), kartu lanjutkan halaman terakhir, progres target harian, dan akses cepat ke seluruh fitur.
2. **Mushaf Madinah 15 Baris Asli + Pinch-to-Zoom:**
   - **Tatap Muka vs Buka Lembaran Baru:** Geser datar untuk halaman satu bukaan (ganjil <-> genap) dengan getaran tipis; efek balik halaman 3D + bayangan lipatan untuk membuka lembaran baru (genap <-> ganjil berikutnya) dengan getaran lebih terasa.
   - **Bayangan Lipatan Jilid (Spine):** Otomatis di kiri untuk halaman ganjil (kanan) dan di kanan untuk halaman genap (kiri).
   - **Pinch-to-Zoom (Cubit 2 Jari) + Ketuk Ganda:** Layar bersih tanpa tombol atau angka persentase zoom yang mengganggu hafalan. Geser halaman otomatis terkunci saat layar diperbesar agar tidak tidak sengaja berpindah halaman.
3. **Mode Muroja'ah Geser + Ra'sul Ayat Lebar (Multi-Ayat Sebaris):** Bisa digeser antar halaman, dilengkapi Hold-to-Peek, Pinch-to-Zoom, serta bilah *Ra'sul Ayat* di margin luar (kanan untuk halaman ganjil, kiri untuk halaman genap).
4. **Audio Murojaah Normal (LTR):** Kontrol pemutar rata kiri-ke-kanan dengan pengulangan per ayat maupun per halaman (`1x`, `3x`, `5x`, `10x`, `∞ Loop`).
5. **Unduh Mushaf On-Demand & Cache Lokal (Per Halaman / Per Juz / 30 Juz):** Aplikasi tetap ringan karena hanya merender halaman yang sudah diunduh di cache lokal, lengkap dengan menu unduhan di Beranda.
6. **Statistik 30 Juz, Kalender Hafalan, Target & Estimasi Khatam, AI Coach Tahfidz, dan Pengaturan Tema 3 Mode (Terang / Gelap / Ikuti HP).**

## Cara Build di GitHub Actions
1. Ekstrak ZIP ini dan unggah isinya ke repositori GitHub baru.
2. Buka tab **Actions** -> jalankan **Build Android APK & Play Store AAB** (atau **Preview UI di Browser HP** / **Build iOS**).
3. Script `scripts/build_madani_mushaf.py` akan otomatis membangun seluruh 604 halaman Mushaf Madinah 15 baris serta mengunduh font `UthmanicHafs`, `AmiriQuran`, dan `Plus Jakarta Sans`.
