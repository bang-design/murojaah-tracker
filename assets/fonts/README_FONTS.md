# Panduan Font Resmi KFGQPC & Kepatuhan EULA

1. **KFGQPC Uthmanic Script HAFS (`UthmanicHafs.ttf`):**
   - Disertakan utuh tanpa modifikasi glif, struktur internal, maupun nama resmi font sesuai KFGQPC EULA.
   - Script `scripts/build_madani_mushaf.py` memverifikasi tabel `cmap` & kontur `glyf` (`U+06DF`, `U+0670`, `U+06E1`) sehingga *Sifr Mustadir* (`قَالُوا۟`) merender sebagai lingkaran berlubang asli KFGQPC dan nomor ayat tampil dalam **satu medali tunggal** (tanpa `۝` ganda).
   - Dirender dengan `TextDirection.rtl`, `fontWeight: FontWeight.w400`, serta `letterSpacing: 0.0` agar sambungan huruf Arab dan tanda waqaf tetap akurat.
2. **Plus Jakarta Sans:** Tipografi antarmuka Indonesia.
