import json
import os
import struct
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

OUTPUT_JSON = "assets/data/mushaf_madinah_604.json"
AMIRI_QURAN_FONT_PATH = "assets/fonts/AmiriQuran.ttf"
SCHEHERAZADE_FONT_PATH = "assets/fonts/ScheherazadeNew.ttf"

AMIRI_QURAN_CANDIDATES = [
    "https://raw.githubusercontent.com/google/fonts/main/ofl/amiriquran/AmiriQuran-Regular.ttf",
    "https://raw.githubusercontent.com/aliftype/amiri/main/fonts/AmiriQuran.ttf",
]

SCHEHERAZADE_CANDIDATES = [
    "https://raw.githubusercontent.com/google/fonts/main/ofl/scheherazadenew/ScheherazadeNew-Regular.ttf",
    "https://raw.githubusercontent.com/silnrsi/font-scheherazade/master/results/ScheherazadeNew-Regular.ttf",
]

JAKARTA_FONTS = {
    "assets/fonts/PlusJakartaSans-Regular.ttf": (
        400,
        [
            "https://raw.githubusercontent.com/google/fonts/main/ofl/plusjakartasans/static/PlusJakartaSans-Regular.ttf",
            "https://raw.githubusercontent.com/tokotype/PlusJakartaSans/master/fonts/ttf/PlusJakartaSans-Regular.ttf",
        ],
    ),
    "assets/fonts/PlusJakartaSans-Medium.ttf": (
        500,
        [
            "https://raw.githubusercontent.com/google/fonts/main/ofl/plusjakartasans/static/PlusJakartaSans-Medium.ttf",
            "https://raw.githubusercontent.com/tokotype/PlusJakartaSans/master/fonts/ttf/PlusJakartaSans-Medium.ttf",
        ],
    ),
    "assets/fonts/PlusJakartaSans-SemiBold.ttf": (
        600,
        [
            "https://raw.githubusercontent.com/google/fonts/main/ofl/plusjakartasans/static/PlusJakartaSans-SemiBold.ttf",
            "https://raw.githubusercontent.com/tokotype/PlusJakartaSans/master/fonts/ttf/PlusJakartaSans-SemiBold.ttf",
        ],
    ),
    "assets/fonts/PlusJakartaSans-Bold.ttf": (
        700,
        [
            "https://raw.githubusercontent.com/google/fonts/main/ofl/plusjakartasans/static/PlusJakartaSans-Bold.ttf",
            "https://raw.githubusercontent.com/tokotype/PlusJakartaSans/master/fonts/ttf/PlusJakartaSans-Bold.ttf",
        ],
    ),
}

REQUIRED_CODEPOINTS = [
    0x06DF,  # ARABIC SMALL HIGH ROUNDED ZERO (Sifr Mustadir pada قَالُوا۟ / أُو۟لَٰٓئِكَ)
    0x0670,  # ARABIC LETTER SUPERSCRIPT ALEF
    0x06E1,  # ARABIC SMALL HIGH DOTLESS HEAD OF KHAH
    0x06DD,  # ARABIC END OF AYAH (Subtending mark enclosing ayah digits)
]

ASCII_TO_ARABIC_INDIC = str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩")


def to_arabic_indic_digits(raw_text, fallback_num=1):
    digits = "".join(ch for ch in raw_text if ch in "٠١٢٣٤٥٦٧٨٩0123456789")
    if not digits:
        digits = str(fallback_num)
    return digits.translate(ASCII_TO_ARABIC_INDIC)


def font_supports_codepoint(ttf_bytes, target_cp):
    if len(ttf_bytes) < 12:
        return False
    num_tables = struct.unpack(">H", ttf_bytes[4:6])[0]
    cmap_offset = None
    for i in range(num_tables):
        entry_off = 12 + i * 16
        if entry_off + 16 > len(ttf_bytes):
            break
        tag, _, offset, _ = struct.unpack(">4sIII", ttf_bytes[entry_off:entry_off + 16])
        if tag == b"cmap":
            cmap_offset = offset
            break
    if cmap_offset is None or cmap_offset + 4 > len(ttf_bytes):
        return False

    num_subtables = struct.unpack(">H", ttf_bytes[cmap_offset + 2:cmap_offset + 4])[0]
    for i in range(num_subtables):
        rec_off = cmap_offset + 4 + i * 8
        if rec_off + 8 > len(ttf_bytes):
            break
        _, _, sub_rel = struct.unpack(">HHI", ttf_bytes[rec_off:rec_off + 8])
        sub = cmap_offset + sub_rel
        if sub + 4 > len(ttf_bytes):
            continue
        fmt = struct.unpack(">H", ttf_bytes[sub:sub + 2])[0]
        if fmt == 4:
            seg_count_x2 = struct.unpack(">H", ttf_bytes[sub + 6:sub + 8])[0]
            seg_count = seg_count_x2 // 2
            end_start = sub + 14
            start_start = end_start + seg_count_x2 + 2
            delta_start = start_start + seg_count_x2
            range_start = delta_start + seg_count_x2
            for s in range(seg_count):
                end_c = struct.unpack(">H", ttf_bytes[end_start + s * 2:end_start + s * 2 + 2])[0]
                start_c = struct.unpack(">H", ttf_bytes[start_start + s * 2:start_start + s * 2 + 2])[0]
                if start_c <= target_cp <= end_c:
                    id_delta = struct.unpack(">h", ttf_bytes[delta_start + s * 2:delta_start + s * 2 + 2])[0]
                    ro_pos = range_start + s * 2
                    id_ro = struct.unpack(">H", ttf_bytes[ro_pos:ro_pos + 2])[0]
                    if id_ro == 0:
                        gid = (target_cp + id_delta) & 0xFFFF
                    else:
                        g_pos = ro_pos + id_ro + 2 * (target_cp - start_c)
                        if g_pos + 2 > len(ttf_bytes):
                            continue
                        gid = struct.unpack(">H", ttf_bytes[g_pos:g_pos + 2])[0]
                    if gid != 0:
                        return True
        elif fmt == 12:
            n_groups = struct.unpack(">I", ttf_bytes[sub + 12:sub + 16])[0]
            for g in range(n_groups):
                g_off = sub + 16 + g * 12
                if g_off + 12 > len(ttf_bytes):
                    break
                sc, ec, sg = struct.unpack(">III", ttf_bytes[g_off:g_off + 12])
                if sc <= target_cp <= ec and sg != 0:
                    return True
    return False


def verify_quran_font_bytes(ttf_bytes, label):
    if len(ttf_bytes) < 80_000:
        return False
    missing = [hex(cp) for cp in REQUIRED_CODEPOINTS if not font_supports_codepoint(ttf_bytes, cp)]
    if missing:
        print(f"[WARN] Font {label} rejected — missing Unicode glyphs: {missing}")
        return False
    return True


def fetch_json(url, retries=4):
    headers = {"User-Agent": "MurojaahTrackerBuilder/2.1"}
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=25) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as exc:
            if attempt == retries - 1:
                raise RuntimeError(f"Failed to fetch {url}: {exc}") from exc
            time.sleep(1.2 * (attempt + 1))


def download_verified_quran_font(candidates, dest_path, label):
    os.makedirs(os.path.dirname(dest_path), exist_ok=True)
    headers = {"User-Agent": "MurojaahTrackerBuilder/2.1"}
    for url in candidates:
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=30) as resp:
                data = resp.read()
                if verify_quran_font_bytes(data, label):
                    with open(dest_path, "wb") as f:
                        f.write(data)
                    print(f"[OK] Verified {label} ({len(data)} bytes) with full Unicode Uthmani support")
                    return True
        except Exception as exc:
            print(f"[WARN] Candidate failed for {label} ({url}): {exc}")
    return False


def download_ui_fonts():
    os.makedirs("assets/fonts", exist_ok=True)
    headers = {"User-Agent": "MurojaahTrackerBuilder/2.1"}
    downloaded = []
    for dest_path, (weight, urls) in JAKARTA_FONTS.items():
        for url in urls:
            try:
                req = urllib.request.Request(url, headers=headers)
                with urllib.request.urlopen(req, timeout=25) as resp:
                    data = resp.read()
                    if len(data) > 25_000:
                        with open(dest_path, "wb") as f:
                            f.write(data)
                        downloaded.append((dest_path, weight))
                        print(f"[OK] Downloaded UI font {dest_path} ({len(data)} bytes)")
                        break
            except Exception as exc:
                print(f"[WARN] UI font candidate failed ({url}): {exc}")
    return downloaded


def register_fonts_in_pubspec(has_amiri, has_scheherazade, jakarta_entries):
    pubspec_path = "pubspec.yaml"
    if not os.path.exists(pubspec_path):
        return
    with open(pubspec_path, "r", encoding="utf-8") as f:
        content = f.read()

    if "\n  fonts:" in content:
        content = content.split("\n  fonts:")[0]

    blocks = ["\n  fonts:"]
    if has_amiri:
        blocks.append(
            "    - family: AmiriQuran\n"
            "      fonts:\n"
            "        - asset: assets/fonts/AmiriQuran.ttf"
        )
    if has_scheherazade:
        blocks.append(
            "    - family: ScheherazadeNew\n"
            "      fonts:\n"
            "        - asset: assets/fonts/ScheherazadeNew.ttf"
        )
    if jakarta_entries:
        jk_lines = ["    - family: PlusJakartaSans", "      fonts:"]
        for asset_path, weight in jakarta_entries:
            jk_lines.append(f"        - asset: {asset_path}")
            jk_lines.append(f"          weight: {weight}")
        blocks.append("\n".join(jk_lines))

    with open(pubspec_path, "w", encoding="utf-8") as f:
        f.write(content.rstrip() + "\n" + "\n".join(blocks) + "\n")
    print("Updated pubspec.yaml with verified standard-Unicode Quran & UI fonts.")


def build_single_page(page_num, chapters_map):
    url = (
        f"https://api.quran.com/api/v4/verses/by_page/{page_num}"
        "?words=true&word_fields=text_uthmani,line_number&per_page=50"
    )
    data = fetch_json(url)
    verses_raw = data.get("verses", [])

    line_words = {i: [] for i in range(1, 16)}
    headers_by_line = {}
    bismillah_lines = set()
    rasul_by_line = {}
    verses_audio = []

    surahs_on_page = []
    juz_num = 1

    for v in verses_raw:
        juz_num = v.get("juz_number", juz_num)
        verse_key = v.get("verse_key", "1:1")
        surah_str, ayah_str = verse_key.split(":")
        surah_num = int(surah_str)
        ayah_num = int(ayah_str)

        if surah_num not in surahs_on_page:
            surahs_on_page.append(surah_num)

        words = v.get("words", [])
        ayah_text_parts = []
        first_word_line = None
        first_two_words = []

        for w in words:
            lnum = w.get("line_number")
            txt = w.get("text_uthmani", "").strip()
            char_type = w.get("char_type_name", "word")
            pos = w.get("position", 0)

            if txt:
                if char_type == "end":
                    # Ekstrak digit murni saja lalu bungkus dengan satu \u06DD
                    # agar AmiriQuran / ScheherazadeNew merender 1 kolom nomor ayat utuh
                    clean_digits = to_arabic_indic_digits(txt, fallback_num=ayah_num)
                    formatted_token = f"\u06DD{clean_digits}"
                else:
                    formatted_token = txt
                    ayah_text_parts.append(txt)
                    if len(first_two_words) < 2:
                        first_two_words.append(txt)

                if lnum and 1 <= lnum <= 15:
                    line_words[lnum].append(formatted_token)

                if pos == 1 and lnum and 1 <= lnum <= 15:
                    first_word_line = lnum

        if ayah_num == 1 and first_word_line:
            ch_info = chapters_map.get(surah_num, {})
            surah_title = f"سُورَةُ {ch_info.get('name_arabic', '')}".strip()
            if surah_num in (1, 9):
                hdr_line = first_word_line - 1
                if 1 <= hdr_line <= 15:
                    headers_by_line[hdr_line] = surah_title
            else:
                hdr_line = first_word_line - 2
                bis_line = first_word_line - 1
                if 1 <= hdr_line <= 15:
                    headers_by_line[hdr_line] = surah_title
                if 1 <= bis_line <= 15:
                    bismillah_lines.add(bis_line)

        if first_word_line and first_two_words:
            snippet = " ".join(first_two_words) + "..."
            if first_word_line not in rasul_by_line:
                rasul_by_line[first_word_line] = {
                    "ayah": ayah_num,
                    "snippet": snippet,
                }

        verses_audio.append({
            "ayah": ayah_num,
            "surah": surah_num,
            "arabic": " ".join(ayah_text_parts),
            "audioUrl": f"https://everyayah.com/data/Alafasy_128kbps/{surah_num:03d}{ayah_num:03d}.mp3",
        })

    lines_out = []
    for lnum in range(1, 16):
        if lnum in headers_by_line:
            lines_out.append({
                "lineNumber": lnum,
                "text": headers_by_line[lnum],
                "isHeader": True,
                "isBismillah": False,
                "rasulAyat": None,
            })
        elif lnum in bismillah_lines:
            lines_out.append({
                "lineNumber": lnum,
                "text": "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
                "isHeader": False,
                "isBismillah": True,
                "rasulAyat": None,
            })
        else:
            lines_out.append({
                "lineNumber": lnum,
                "text": " ".join(line_words[lnum]),
                "isHeader": False,
                "isBismillah": False,
                "rasulAyat": rasul_by_line.get(lnum),
            })

    arabic_names = []
    latin_names = []
    for s_id in surahs_on_page:
        ch = chapters_map.get(s_id, {})
        if ch.get("name_arabic"):
            arabic_names.append(f"سُورَةُ {ch['name_arabic']}")
        if ch.get("name_simple"):
            latin_names.append(ch["name_simple"])

    return {
        "pageNumber": page_num,
        "surahName": " • ".join(arabic_names) if arabic_names else "القرآن الكريم",
        "surahNameLatin": ", ".join(latin_names) if latin_names else f"Halaman {page_num}",
        "juzNumber": juz_num,
        "isRightPage": (page_num % 2) == 1,
        "lines": lines_out,
        "verses": verses_audio,
    }


def main():
    has_amiri = download_verified_quran_font(
        AMIRI_QURAN_CANDIDATES, AMIRI_QURAN_FONT_PATH, "Amiri Quran"
    )
    has_scheherazade = download_verified_quran_font(
        SCHEHERAZADE_CANDIDATES, SCHEHERAZADE_FONT_PATH, "Scheherazade New"
    )
    if not has_amiri and not has_scheherazade:
        raise RuntimeError(
            "FATAL: Tidak ada font Rasm Utsmani Unicode yang lolos verifikasi."
        )

    jakarta_entries = download_ui_fonts()
    register_fonts_in_pubspec(has_amiri, has_scheherazade, jakarta_entries)

    os.makedirs(os.path.dirname(OUTPUT_JSON), exist_ok=True)
    print("Fetching chapters metadata from Quran.com API...")
    chapters_resp = fetch_json("https://api.quran.com/api/v4/chapters?language=id")
    chapters_map = {c["id"]: c for c in chapters_resp.get("chapters", [])}

    print("Building all 604 pages of authentic 15-line Madani Mushaf...")
    pages = [None] * 604
    with ThreadPoolExecutor(max_workers=12) as pool:
        future_map = {
            pool.submit(build_single_page, p, chapters_map): p
            for p in range(1, 605)
        }
        completed = 0
        for fut in as_completed(future_map):
            p = future_map[fut]
            pages[p - 1] = fut.result()
            completed += 1
            if completed % 100 == 0 or completed == 604:
                print(f"  Progress: {completed}/604 pages built")

    with open(OUTPUT_JSON, "w", encoding="utf-8") as f:
        json.dump(pages, f, ensure_ascii=False, separators=(",", ":"))

    size_kb = os.path.getsize(OUTPUT_JSON) / 1024
    print(f"Saved {OUTPUT_JSON} ({size_kb:.1f} KB)")


if __name__ == "__main__":
    main()
