import json
import os
import struct
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

OUTPUT_JSON = "assets/data/mushaf_madinah_604.json"
UTHMANIC_FONT_PATH = "assets/fonts/UthmanicHafs.ttf"

# Official KFGQPC Uthmanic Script HAFS font mirrors (prioritizing V22 / v2.0 before v18)
KFGQPC_CANDIDATES = [
    "https://raw.githubusercontent.com/thetruetruth/quran-data-kfgqpc/main/hafs/font/UthmanicHafs_V22.ttf",
    "https://raw.githubusercontent.com/nuqayah/quran-fonts/master/UthmanicHafs_v2-0.ttf",
    "https://raw.githubusercontent.com/quran/quran.com-frontend-next/master/public/fonts/quran/hafs/uthmanic_hafs/UthmanicHafs1Ver18.ttf",
    "https://raw.githubusercontent.com/nuqayah/quran-fonts/master/UthmanicHafs1Ver18.ttf",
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
    0x06DF,  # ARABIC SMALL HIGH ROUNDED ZERO (Sifr Mustadir pada قَالُوا۟)
    0x0670,  # ARABIC LETTER SUPERSCRIPT ALEF
    0x06E1,  # ARABIC SMALL HIGH DOTLESS HEAD OF KHAH
]

ASCII_TO_ARABIC_INDIC = str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩")


def to_arabic_indic_digits(raw_text, fallback_num=1):
    digits = "".join(ch for ch in raw_text if ch in "٠١٢٣٤٥٦٧٨٩0123456789")
    if not digits:
        digits = str(fallback_num)
    return digits.translate(ASCII_TO_ARABIC_INDIC)


def _get_ttf_tables(ttf_bytes):
    if len(ttf_bytes) < 12:
        return {}
    num_tables = struct.unpack(">H", ttf_bytes[4:6])[0]
    tables = {}
    for i in range(num_tables):
        entry_off = 12 + i * 16
        if entry_off + 16 > len(ttf_bytes):
            break
        tag, _, offset, length = struct.unpack(">4sIII", ttf_bytes[entry_off:entry_off + 16])
        tables[tag] = (offset, length)
    return tables


def get_glyph_id(ttf_bytes, tables, target_cp):
    if b"cmap" not in tables:
        return 0
    cmap_offset, _ = tables[b"cmap"]
    if cmap_offset + 4 > len(ttf_bytes):
        return 0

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
                        return gid
        elif fmt == 12:
            n_groups = struct.unpack(">I", ttf_bytes[sub + 12:sub + 16])[0]
            for g in range(n_groups):
                g_off = sub + 16 + g * 12
                if g_off + 12 > len(ttf_bytes):
                    break
                sc, ec, sg = struct.unpack(">III", ttf_bytes[g_off:g_off + 12])
                if sc <= target_cp <= ec and sg != 0:
                    return sg + (target_cp - sc)
    return 0


def get_glyph_contours(ttf_bytes, tables, gid):
    if gid == 0 or not all(k in tables for k in (b"head", b"loca", b"glyf")):
        return None
    head_off, _ = tables[b"head"]
    loca_off, _ = tables[b"loca"]
    glyf_off, _ = tables[b"glyf"]
    if head_off + 52 > len(ttf_bytes):
        return None
    index_to_loc_format = struct.unpack(">h", ttf_bytes[head_off + 50:head_off + 52])[0]
    if index_to_loc_format == 0:
        pos = loca_off + gid * 2
        if pos + 4 > len(ttf_bytes):
            return None
        off1, off2 = struct.unpack(">HH", ttf_bytes[pos:pos + 4])
        off1 *= 2
        off2 *= 2
    else:
        pos = loca_off + gid * 4
        if pos + 8 > len(ttf_bytes):
            return None
        off1, off2 = struct.unpack(">II", ttf_bytes[pos:pos + 8])
    if off1 == off2 or glyf_off + off1 + 2 > len(ttf_bytes):
        return 0
    return struct.unpack(">h", ttf_bytes[glyf_off + off1:glyf_off + off1 + 2])[0]


def inspect_kfgqpc_font(ttf_bytes, label):
    if len(ttf_bytes) < 80_000:
        return None
    tables = _get_ttf_tables(ttf_bytes)
    missing = [hex(cp) for cp in REQUIRED_CODEPOINTS if get_glyph_id(ttf_bytes, tables, cp) == 0]
    if missing:
        print(f"[WARN] Font {label} rejected — missing Unicode glyphs: {missing}")
        return None

    gid_06df = get_glyph_id(ttf_bytes, tables, 0x06DF)
    contours = get_glyph_contours(ttf_bytes, tables, gid_06df)
    is_hollow_ring = contours is not None and (contours >= 2 or contours < 0)
    print(f"[INFO] {label}: U+06DF gid={gid_06df}, contours={contours}, hollow_ring={is_hollow_ring}")
    return {"hollow_ring": is_hollow_ring}


def fetch_json(url, retries=4):
    headers = {"User-Agent": "MurojaahTrackerBuilder/2.2"}
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=25) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as exc:
            if attempt == retries - 1:
                raise RuntimeError(f"Failed to fetch {url}: {exc}") from exc
            time.sleep(1.2 * (attempt + 1))


def download_kfgqpc_font():
    os.makedirs(os.path.dirname(UTHMANIC_FONT_PATH), exist_ok=True)
    headers = {"User-Agent": "MurojaahTrackerBuilder/2.2"}
    fallback_bytes = None
    fallback_url = None

    for url in KFGQPC_CANDIDATES:
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=30) as resp:
                data = resp.read()
                info = inspect_kfgqpc_font(data, url.split("/")[-1])
                if info is not None:
                    if info["hollow_ring"]:
                        with open(UTHMANIC_FONT_PATH, "wb") as f:
                            f.write(data)
                        print(f"[OK] Selected KFGQPC font with hollow Sifr Mustadir: {url}")
                        return True
                    elif fallback_bytes is None:
                        fallback_bytes = data
                        fallback_url = url
        except Exception as exc:
            print(f"[WARN] Candidate failed ({url}): {exc}")

    if fallback_bytes is not None:
        with open(UTHMANIC_FONT_PATH, "wb") as f:
            f.write(fallback_bytes)
        print(f"[OK] Selected KFGQPC fallback font: {fallback_url}")
        return True

    return False


def download_ui_fonts():
    os.makedirs("assets/fonts", exist_ok=True)
    headers = {"User-Agent": "MurojaahTrackerBuilder/2.2"}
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


def register_fonts_in_pubspec(has_kfgqpc, jakarta_entries):
    pubspec_path = "pubspec.yaml"
    if not os.path.exists(pubspec_path):
        return
    with open(pubspec_path, "r", encoding="utf-8") as f:
        content = f.read()

    if "\n  fonts:" in content:
        content = content.split("\n  fonts:")[0]

    blocks = ["\n  fonts:"]
    if has_kfgqpc:
        blocks.append(
            "    - family: UthmanicHafs\n"
            "      fonts:\n"
            "        - asset: assets/fonts/UthmanicHafs.ttf"
        )
    if jakarta_entries:
        jk_lines = ["    - family: PlusJakartaSans", "      fonts:"]
        for asset_path, weight in jakarta_entries:
            jk_lines.append(f"        - asset: {asset_path}")
            jk_lines.append(f"          weight: {weight}")
        blocks.append("\n".join(jk_lines))

    with open(pubspec_path, "w", encoding="utf-8") as f:
        f.write(content.rstrip() + "\n" + "\n".join(blocks) + "\n")
    print("Updated pubspec.yaml with KFGQPC Uthmanic Script HAFS & Plus Jakarta Sans.")


def build_single_page(page_num, chapters_map):
    url = (
        f"https://api.quran.com/api/v4/verses/by_page/{page_num}"
        "?words=true&word_fields=text_qpc_hafs,text_uthmani,line_number&per_page=50"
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
            txt = (w.get("text_qpc_hafs") or w.get("text_uthmani") or "").strip()
            char_type = w.get("char_type_name", "word")
            pos = w.get("position", 0)

            if txt:
                if char_type == "end":
                    # KFGQPC Uthmanic Script HAFS otomatis membungkus digit Arab-Indik
                    # menjadi 1 medali nomor ayat tunggal tanpa karakter \u06DD tambahan
                    formatted_token = to_arabic_indic_digits(txt, fallback_num=ayah_num)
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
            rasul_by_line.setdefault(first_word_line, []).append({
                "ayah": ayah_num,
                "snippet": snippet,
            })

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
                "rasulAyatList": [],
            })
        elif lnum in bismillah_lines:
            lines_out.append({
                "lineNumber": lnum,
                "text": "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ",
                "isHeader": False,
                "isBismillah": True,
                "rasulAyat": None,
                "rasulAyatList": [],
            })
        else:
            line_markers = rasul_by_line.get(lnum, [])
            lines_out.append({
                "lineNumber": lnum,
                "text": " ".join(line_words[lnum]),
                "isHeader": False,
                "isBismillah": False,
                "rasulAyat": line_markers[0] if line_markers else None,
                "rasulAyatList": line_markers,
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
    has_kfgqpc = download_kfgqpc_font()
    if not has_kfgqpc:
        raise RuntimeError(
            "FATAL: Gagal mengunduh font KFGQPC Uthmanic Script HAFS."
        )

    jakarta_entries = download_ui_fonts()
    register_fonts_in_pubspec(has_kfgqpc, jakarta_entries)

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
