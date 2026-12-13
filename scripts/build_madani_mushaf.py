import json
import os
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

OUTPUT_JSON = "assets/data/mushaf_madinah_604.json"
OUTPUT_FONT = "assets/fonts/UthmanicHafs.ttf"

FONT_CANDIDATES = [
    "https://raw.githubusercontent.com/quran/quran.com-frontend-next/master/public/fonts/quran/hafs/uthmanic_hafs/UthmanicHafs1Ver18.ttf",
    "https://github.com/quran/quran.com-frontend-next/raw/master/public/fonts/quran/hafs/uthmanic_hafs/UthmanicHafs1Ver18.ttf",
]


def fetch_json(url, retries=4):
    headers = {"User-Agent": "MurojaahTrackerBuilder/1.0"}
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=25) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as exc:
            if attempt == retries - 1:
                raise RuntimeError(f"Failed to fetch {url}: {exc}") from exc
            time.sleep(1.2 * (attempt + 1))


def download_uthmanic_font():
    os.makedirs(os.path.dirname(OUTPUT_FONT), exist_ok=True)
    headers = {"User-Agent": "MurojaahTrackerBuilder/1.0"}
    for url in FONT_CANDIDATES:
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=30) as resp:
                data = resp.read()
                if len(data) > 100_000:
                    with open(OUTPUT_FONT, "wb") as f:
                        f.write(data)
                    print(f"Downloaded authentic KFGQPC Uthmanic Hafs font ({len(data)} bytes)")
                    return True
        except Exception as e:
            print(f"Font candidate failed ({url}): {e}")
    return False


def register_font_in_pubspec():
    pubspec_path = "pubspec.yaml"
    if not os.path.exists(pubspec_path):
        return
    with open(pubspec_path, "r", encoding="utf-8") as f:
        content = f.read()
    if "family: UthmanicHafs" not in content:
        font_block = (
            "\n  fonts:\n"
            "    - family: UthmanicHafs\n"
            "      fonts:\n"
            "        - asset: assets/fonts/UthmanicHafs.ttf\n"
        )
        content = content.rstrip() + font_block
        with open(pubspec_path, "w", encoding="utf-8") as f:
            f.write(content)
        print("Registered UthmanicHafs font in pubspec.yaml")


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
                    formatted_token = f"﴿{txt}﴾"
                else:
                    formatted_token = txt
                    ayah_text_parts.append(txt)
                    if len(first_two_words) < 2:
                        first_two_words.append(txt)

                if lnum and 1 <= lnum <= 15:
                    line_words[lnum].append(formatted_token)

                if pos == 1 and lnum and 1 <= lnum <= 15:
                    first_word_line = lnum

        # Deteksi awal surat baru untuk memasang bingkai judul surat & basmalah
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

        # Deteksi Ra'sul Ayat sejajar baris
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
        "surahNameLatin": ", ".join(latin_names) if latin_names else f"Page {page_num}",
        "juzNumber": juz_num,
        "isRightPage": (page_num % 2) == 1,
        "lines": lines_out,
        "verses": verses_audio,
    }


def main():
    os.makedirs(os.path.dirname(OUTPUT_JSON), exist_ok=True)
    print("Fetching chapters metadata from Quran.com / KFGQPC API...")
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

    if download_uthmanic_font():
        register_font_in_pubspec()


if __name__ == "__main__":
    main()
