"""'Dualar' bölümünün veri setini (ContentKit/Resources/duas.json) üretir.

Kur'an duaları build_verses.py ile aynı kaynaktan (Tanzil Uthmani + tr.yazir) ve aynı kontrollerle alınır;
hadis duaları veri setindeki Buhârî kayıtlarından (hadiths.json) kimlikle eklenir. Hiçbir metin elle yazılmaz.

Kullanım (repo kökünden):
    python3 data-pipeline/content/build_duas.py           # üret
    python3 data-pipeline/content/build_duas.py --check   # yazmadan güncel mi kontrol et
"""
import argparse
import json
import os
import re
import sys

import build_verses as bv

HERE = os.path.dirname(os.path.abspath(__file__))
REFS_PATH = os.path.join(HERE, "dua_refs.txt")
RESOURCES = os.path.join(bv.REPO_ROOT, "Packages", "ContentKit", "Sources", "ContentKit", "Resources")
OUTPUT_PATH = os.path.join(RESOURCES, "duas.json")
HADITHS_PATH = os.path.join(RESOURCES, "hadiths.json")
LIBRARY_VERSION = 1

_CATEGORY = re.compile(r"^\[([a-z0-9-]+)\]\s+(.+)$")
_HADITH = re.compile(r"^hadis:(h-[a-z]+-\d+)$")


def parse_refs(text: str) -> list[dict]:
    """dua_refs.txt -> [{"id", "title", "entries": [VerseRef | "h-…"]}]."""
    categories, seen = [], set()
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        if m := _CATEGORY.match(line):
            categories.append({"id": m.group(1), "title": m.group(2).strip(), "entries": []})
            continue
        if not categories:
            raise bv.BuildError(f"dua_refs.txt satır {lineno}: kategori satırından önce dua")
        if m := _HADITH.match(line):
            entry = m.group(1)
        else:
            refs = bv.parse_refs(line)
            if len(refs) != 1:
                raise bv.BuildError(f"dua_refs.txt satır {lineno}: geçersiz satır {line!r}")
            entry = refs[0]
        key = entry if isinstance(entry, str) else entry.id
        if key in seen:
            raise bv.BuildError(f"dua_refs.txt satır {lineno}: {key} tekrar ediyor")
        seen.add(key)
        categories[-1]["entries"].append(entry)
    if not categories or any(not c["entries"] for c in categories):
        raise bv.BuildError("dua_refs.txt: boş kategori")
    return categories


def build(categories, arabic, turkish, names, counts, hadiths: dict) -> dict:
    out = []
    for category in categories:
        items = []
        for entry in category["entries"]:
            if isinstance(entry, str):
                if entry not in hadiths:
                    raise bv.BuildError(f"{entry}: hadiths.json'da yok")
                items.append(dict(hadiths[entry]))
                continue
            bv.validate_refs([entry], counts)
            items += bv.build_items([entry], arabic, turkish, names)
        out.append({"id": category["id"], "title": category["title"], "items": items})
    return {"version": LIBRARY_VERSION, "notice": bv.NOTICE, "categories": out}


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--refresh", action="store_true")
    args = parser.parse_args(argv)

    arabic_raw = bv.fetch(bv.ARABIC_URL, "quran-uthmani.xml", args.refresh)
    bv.parse_copyright_block(arabic_raw)
    arabic = bv.parse_tanzil_xml(arabic_raw)
    turkish = bv.parse_translation_txt(bv.fetch(bv.TRANSLATION_URL, f"{bv.TRANSLATION_ID}.txt", args.refresh))
    counts = bv.parse_quran_metadata(bv.fetch(bv.METADATA_URL, "quran-data.xml", args.refresh))
    names = bv.parse_surah_names(bv.fetch(bv.SURAH_NAMES_URL, f"sureler-{bv.SURAH_NAMES_REVISION}.wiki", args.refresh), counts)
    with open(HADITHS_PATH, encoding="utf-8") as f:
        hadiths = {h["id"]: h for h in json.load(f)["items"]}
    with open(REFS_PATH, encoding="utf-8") as f:
        library = build(parse_refs(f.read()), arabic, turkish, names, counts, hadiths)

    output = json.dumps(library, ensure_ascii=False, indent=1) + "\n"
    total = sum(len(c["items"]) for c in library["categories"])
    if args.check:
        current = open(OUTPUT_PATH, encoding="utf-8").read() if os.path.exists(OUTPUT_PATH) else None
        if current != output:
            print("duas.json güncel değil; build_duas.py çalıştırın", file=sys.stderr)
            return 1
        print(f"duas.json güncel ({total} dua)")
        return 0
    with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
        f.write(output)
    print(f"{total} dua, {len(library['categories'])} kategori -> {os.path.relpath(OUTPUT_PATH, bv.REPO_ROOT)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except bv.BuildError as e:
        print("hata:", e, file=sys.stderr)
        sys.exit(2)
