# Murojaah Tracker v2.2 — Mushaf Madinah 15 Baris Offline-First

Aplikasi Murojaah & Tahfidz Al-Qur'an 15 Baris standar Mushaf Madinah untuk **Android**, **iOS**, dan **Web Preview**.

## Pembaruan Utama v2.2
1. **Performa Halus 60–120 FPS & Anti-Kedip:**
   - Geser halaman murni *slide* GPU tanpa animasi 3D berat dan tanpa `setState()` saat layar digeser.
   - *Pre-warm* otomatis halaman sekitar (`hal - 2` s.d. `hal + 2`) dalam 1 batch SQLite + pembacaan RAM sinkron + *cache* tata letak baris Arab + `allowImplicitScrolling: true` & `RepaintBoundary`.
   - Pemisahan `ValueNotifier` khusus tema, Sifr, dan halaman terakhir agar geser halaman tidak memicu *rebuild* global.
2. **Border "Satu Tatap / 1 Kaca":**
   - Pasangan halaman satu bukaan (1–2, 3–4, 5–6, dst.) menyatu mulus tanpa celah di sisi jilid saat digeser.
   - Perpindahan ke lembaran baru (misal 4 → 5) otomatis membentuk celah dan bingkai membulat baru.
3. **Jam Beranda Ringkas & Hemat CPU:**
   - Jam sekarang tampil ringkas (`HH:mm` tanpa detik), hitung mundur menuju waktu sholat berikutnya tetap lengkap (`-HH:mm:ss`), dan *timer* otomatis berhenti saat pengguna berada di tab Mushaf.
4. **Profil & Cadangan Cloud (Google Drive + Kode Instan):**
   - Login **Akun Google** untuk mencadangkan dan memulihkan catatan hafalan, kalender, dan target ke **Google Drive (`appDataFolder`)**.
   - **Cadangan Kode Instan (`MT2:...`)** yang langsung bekerja offline untuk simpan catatan atau pindah HP tanpa setup tambahan.

## Cara Aktifkan Login Google di APK Sendiri (Opsional)
1. Buka **Google Cloud Console** → aktifkan **Google Drive API**.
2. Buka **APIs & Services → Credentials → Create OAuth Client ID (Android)**.
3. Masukkan package name `com.murojaah.tracker` dan sidik jari **SHA-1** keystore APK Anda.
4. Fitur **Cadangan Kode Instan** tetap berfungsi langsung tanpa langkah di atas.

## Cara Build di GitHub Actions
1. Ekstrak ZIP ini dan unggah isinya ke repositori GitHub.
2. Buka tab **Actions** → jalankan **Build Android APK & Play Store AAB**.
