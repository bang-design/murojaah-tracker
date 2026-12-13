# Panduan Font Murojaah Tracker v2

Script `scripts/build_madani_mushaf.py` akan otomatis mengunduh dan memverifikasi font berikut saat build di GitHub Actions:
1. **KFGQPC Uthmanic Script HAFS** (`UthmanicHafs.ttf`) — lolos cek glyph `U+06DF` (Sifr Mustadir), `U+0670`, `U+06E1`, `U+06DD`.
2. **Amiri Quran** (`AmiriQuran.ttf`) — fallback Rasm Utsmani resmi.
3. **Plus Jakarta Sans** (`Regular`, `Medium`, `SemiBold`, `Bold`) — tipografi antarmuka Indonesia.
