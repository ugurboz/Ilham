""""Günün Ayeti" veri setini (ContentKit/Resources/verses.json) üretir.

Hiçbir metin elle yazılmaz: Arapça metin Tanzil'den indirilir, Türkçe meal Diyanet mealinden (quran_diyanet_tr.json) alınır, sure adları
Türkçe Vikipedi'nin sabitlenmiş bir revizyonundan alınır ve hepsi Tanzil metaverisine göre doğrulanır.
Metinler kelimesi kelimesine kopyalanır (yalnızca baş/son boşluk kırpılır); aralıklarda ayetler tek boşlukla birleşir.

Kullanım (repo kökünden):
    python3 data-pipeline/content/build_verses.py           # indir (önbellekli), doğrula, yaz
    python3 data-pipeline/content/build_verses.py --check   # yazmadan, mevcut dosya güncel mi kontrol et

Lisans ayrıntıları: Packages/ContentKit/Sources/ContentKit/Resources/CONTENT_LICENSES.md
"""
import argparse
import json
import os
import re
import sys
import urllib.request
import xml.etree.ElementTree as ET
from dataclasses import dataclass

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(os.path.dirname(HERE))
CACHE_DIR = os.path.join(HERE, ".cache")
REFS_PATH = os.path.join(HERE, "verse_refs.txt")
OUTPUT_PATH = os.path.join(REPO_ROOT, "Packages", "ContentKit", "Sources", "ContentKit", "Resources", "verses.json")

# Tanzil indirme sayfasının (https://tanzil.net/download/) varsayılan seçenekleri; Uthmani metin, XML çıktı.
# XML seçildi çünkü besmele ilk ayetin metnine eklenmez, ayrı bir öznitelikte durur.
ARABIC_URL = ("https://tanzil.net/pub/download/index.php?marks=true&sajdah=true&alef=true&tatweel=true"
              "&quranType=uthmani&outType=xml&agree=true")
# Türkçe meal: Diyanet İşleri Başkanlığı Kur'an-ı Kerim Meâli (build_quran_meal.py çıktısı).
DIYANET_PATH = os.path.join(HERE, "quran_diyanet_tr.json")
METADATA_URL = "https://tanzil.net/res/text/metadata/quran-data.xml"
# Sure adlarının kaynağı sabit revizyona bağlıdır; sayfa değişse de çıktı değişmez.
SURAH_NAMES_REVISION = 37447386
SURAH_NAMES_URL = f"https://tr.wikipedia.org/w/index.php?title=Sureler_listesi&action=raw&oldid={SURAH_NAMES_REVISION}"

LIBRARY_VERSION = 1
ATTRIBUTION = ("Arapça: Tanzil Projesi (tanzil.net), Uthmani v1.1, CC BY 3.0 · "
               "Meal: Diyanet İşleri Başkanlığı, Kur'an-ı Kerim Meâli")
NOTICE = ("Arapça Kur'an metni Tanzil Project'ten değiştirilmeden alınmıştır (Tanzil Quran Text, Uthmani, "
          "Version 1.1, Copyright (C) 2007-2026 Tanzil Project, License: Creative Commons Attribution 3.0; "
          "http://tanzil.net/updates/). Türkçe meal: Diyanet İşleri Başkanlığı, Kur'an-ı Kerim Meâli. "
          "Ayrıntılar: CONTENT_LICENSES.md")
# Orta boy widget'a sığması için hedef üst sınır; aşanlar uyarı olarak raporlanır, hata değildir.
SOFT_MAX_TURKISH_CHARS = 300


class BuildError(Exception):
    pass


@dataclass(frozen=True)
class VerseRef:
    sura: int
    start: int
    end: int

    @property
    def id(self) -> str:
        return f"v-{self.sura}-{self.start}" + (f"-{self.end}" if self.end != self.start else "")

    def ayahs(self) -> range:
        return range(self.start, self.end + 1)

    def label(self) -> str:
        return f"{self.sura}:{self.start}" + (f"-{self.end}" if self.end != self.start else "")


# ---------------------------------------------------------------- indirme

def fetch(url: str, cache_name: str, refresh: bool = False) -> str:
    """URL'yi önbellek klasörüne indirir (yoksa veya refresh istenirse) ve metin olarak döner."""
    path = os.path.join(CACHE_DIR, cache_name)
    if refresh or not os.path.exists(path):
        os.makedirs(CACHE_DIR, exist_ok=True)
        req = urllib.request.Request(url, headers={"User-Agent": "Ilham-data-pipeline/1.0 (+https://github.com/ugurboz/Ilham)"})
        with urllib.request.urlopen(req, timeout=60) as resp:
            data = resp.read()
        with open(path + ".tmp", "wb") as f:
            f.write(data)
        os.replace(path + ".tmp", path)
    with open(path, encoding="utf-8") as f:
        return f.read()


# ---------------------------------------------------------------- ayrıştırma

def parse_tanzil_xml(text: str) -> dict[tuple[int, int], str]:
    """Tanzil Kur'an XML'i -> {(sure, ayet): metin}. Besmele özniteliği metne katılmaz."""
    root = ET.fromstring(text.encode("utf-8"))
    verses = {}
    for sura in root.iter("sura"):
        s = int(sura.get("index"))
        for aya in sura.iter("aya"):
            verses[(s, int(aya.get("index")))] = aya.get("text", "")
    if not verses:
        raise BuildError("Arapça metinde ayet bulunamadı")
    return verses


def parse_copyright_block(text: str) -> str:
    """Tanzil dosyasındaki '# PLEASE DO NOT REMOVE...' telif bloğunu aynen döner."""
    m = re.search(r"# PLEASE DO NOT REMOVE.*?#={10,}.*?#={10,}", text, re.S)
    if not m:
        raise BuildError("Tanzil telif bloğu bulunamadı")
    return m.group(0)


def load_diyanet(path: str = DIYANET_PATH) -> dict[int, list[tuple[int, int, str]]]:
    """quran_diyanet_tr.json -> {sure: [(ilk ayet, son ayet, meal)]}. Diyanet bazı ardışık ayetleri birlikte çevirir;
    bunlar tek kayıttır ve parçalanmaz."""
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    return {s["number"]: [(v["from"], v["to"], v["text"]) for v in s["verses"]] for s in data["surahs"]}


def resolve(ref: VerseRef, turkish: dict[int, list[tuple[int, int, str]]]) -> VerseRef:
    """Referansı, Diyanet'in birlikte çevirdiği ayetleri bölmeyecek şekilde genişletir (ör. 1:2 -> 1:2-4)."""
    overlapping = [(a, b) for a, b, _ in turkish.get(ref.sura, []) if a <= ref.end and b >= ref.start]
    if not overlapping:
        raise BuildError(f"{ref.label()}: Diyanet mealinde yok")
    return VerseRef(ref.sura, min(a for a, _ in overlapping), max(b for _, b in overlapping))


def diyanet_text(ref: VerseRef, turkish: dict[int, list[tuple[int, int, str]]]) -> str:
    parts = [t.strip() for a, b, t in turkish[ref.sura] if a >= ref.start and b <= ref.end]
    if not parts or any(not p for p in parts):
        raise BuildError(f"{ref.label()}: meal metni boş veya yok")
    return " ".join(parts)


def parse_quran_metadata(text: str) -> dict[int, int]:
    """Tanzil quran-data.xml -> {sure: ayet sayısı}."""
    root = ET.fromstring(text.encode("utf-8"))
    counts = {int(s.get("index")): int(s.get("ayas")) for s in root.iter("sura") if s.get("ayas")}
    if len(counts) != 114:
        raise BuildError(f"metaveride 114 yerine {len(counts)} sure var")
    return counts


_WIKI_ROW = re.compile(r"^\|\s*(\d+)\s*\|\|\s*(.+?)\s*\n\|\s*(\d+)\s*\|\|", re.M)


def _strip_wiki(s: str) -> str:
    s = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", s)
    s = re.sub(r"\{\{[^}]*\}\}|<[^>]+>", "", s)
    return s.strip()


def parse_surah_names(wikitext: str, ayah_counts: dict[int, int]) -> dict[int, str]:
    """Vikipedi 'Sureler listesi' tablosu -> {sure: Türkçe ad}. Ayet sayıları Tanzil'le tutmalı."""
    names = {}
    for no, name, ayas in _WIKI_ROW.findall(wikitext):
        no, ayas, name = int(no), int(ayas), _strip_wiki(name)
        if not name:
            raise BuildError(f"{no}. surenin adı boş")
        if ayah_counts.get(no) != ayas:
            raise BuildError(f"{no}. sure ({name}) ayet sayısı Tanzil ile uyuşmuyor: {ayas} != {ayah_counts.get(no)}")
        names[no] = name
    if sorted(names) != list(range(1, 115)):
        raise BuildError(f"sure adı tablosu eksik: {len(names)} sure bulundu")
    return names


_REF = re.compile(r"^(\d+):(\d+)(?:-(\d+))?$")


def parse_refs(text: str) -> list[VerseRef]:
    """verse_refs.txt -> referanslar. Satır başı/sonu '#' sonrası yorumdur. Biçim: 'sure:ayet' veya 'sure:ayet-ayet'."""
    refs = []
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        m = _REF.match(line)
        if not m:
            raise BuildError(f"verse_refs.txt satır {lineno}: geçersiz referans {line!r}")
        sura, start = int(m.group(1)), int(m.group(2))
        end = int(m.group(3)) if m.group(3) else start
        if end < start:
            raise BuildError(f"verse_refs.txt satır {lineno}: aralık ters {line!r}")
        refs.append(VerseRef(sura, start, end))
    return refs


def validate_refs(refs: list[VerseRef], ayah_counts: dict[int, int]) -> None:
    """Her ayet var mı, tekrar/çakışma var mı."""
    seen: dict[tuple[int, int], VerseRef] = {}
    for ref in refs:
        count = ayah_counts.get(ref.sura)
        if count is None:
            raise BuildError(f"{ref.label()}: böyle bir sure yok")
        if ref.start < 1 or ref.end > count:
            raise BuildError(f"{ref.label()}: {ref.sura}. sure {count} ayettir")
        for a in ref.ayahs():
            if (ref.sura, a) in seen:
                raise BuildError(f"{ref.label()}: {ref.sura}:{a} zaten {seen[(ref.sura, a)].label()} içinde")
            seen[(ref.sura, a)] = ref


# ---------------------------------------------------------------- üretim

def join_ayahs(ref: VerseRef, source: dict[tuple[int, int], str], what: str) -> str:
    parts = []
    for a in ref.ayahs():
        text = source.get((ref.sura, a), "").strip()
        if not text:
            raise BuildError(f"{ref.sura}:{a}: {what} metni boş veya yok")
        parts.append(text)
    return " ".join(parts)


def build_items(refs, arabic, turkish, surah_names) -> list[dict]:
    items = []
    for ref in sorted(refs, key=lambda r: (r.sura, r.start)):
        resolved = resolve(ref, turkish)
        if resolved != ref:
            print(f"bilgi: {ref.label()} -> {resolved.label()} (Diyanet bu ayetleri birlikte çevirir)", file=sys.stderr)
        ref = resolved
        items.append({
            "id": ref.id,
            "kind": "verse",
            "arabic": join_ayahs(ref, arabic, "Arapça"),
            "turkish": diyanet_text(ref, turkish),
            "reference": f"{surah_names[ref.sura]} {ref.label()}",
            "attribution": ATTRIBUTION,
        })
    ids = [i["id"] for i in items]
    if len(ids) != len(set(ids)):
        raise BuildError("tekrarlanan id")
    return items


def warnings_for(items: list[dict]) -> list[str]:
    out = []
    for item in items:
        t = item["turkish"]
        if len(t) > SOFT_MAX_TURKISH_CHARS:
            out.append(f"{item['id']}: meal {len(t)} karakter (> {SOFT_MAX_TURKISH_CHARS})")
        if t.count("(") != t.count(")"):
            out.append(f"{item['id']}: mealde parantez dengesiz")
        if t.count("“") != t.count("”") or t.count('"') % 2:
            out.append(f"{item['id']}: mealde tırnak dengesiz (alıntı başka ayette sürüyor olabilir)")
    return out


def render(items: list[dict]) -> str:
    library = {"version": LIBRARY_VERSION, "notice": NOTICE, "items": items}
    return json.dumps(library, ensure_ascii=False, indent=1) + "\n"


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="dosyayı yazma; mevcut çıktı güncel değilse 1 dön")
    parser.add_argument("--refresh", action="store_true", help="önbelleği yok say, yeniden indir")
    args = parser.parse_args(argv)

    arabic_raw = fetch(ARABIC_URL, "quran-uthmani.xml", args.refresh)
    parse_copyright_block(arabic_raw)  # telif bloğu yoksa yanlış dosya inmiştir
    arabic = parse_tanzil_xml(arabic_raw)
    turkish = load_diyanet()
    counts = parse_quran_metadata(fetch(METADATA_URL, "quran-data.xml", args.refresh))
    names = parse_surah_names(fetch(SURAH_NAMES_URL, f"sureler-{SURAH_NAMES_REVISION}.wiki", args.refresh), counts)

    total = sum(counts.values())
    covered = sum(b - a + 1 for records in turkish.values() for a, b, _ in records)
    if len(arabic) != total or covered != total:
        raise BuildError(f"ayet sayısı uyuşmuyor: metaveri {total}, Arapça {len(arabic)}, meal {covered}")

    with open(REFS_PATH, encoding="utf-8") as f:
        refs = parse_refs(f.read())
    validate_refs(refs, counts)
    items = build_items(refs, arabic, turkish, names)
    for w in warnings_for(items):
        print("uyarı:", w, file=sys.stderr)

    output = render(items)
    if args.check:
        try:
            with open(OUTPUT_PATH, encoding="utf-8") as f:
                current = f.read()
        except OSError:
            current = None
        if current != output:
            print("verses.json güncel değil; build_verses.py çalıştırın", file=sys.stderr)
            return 1
        print(f"verses.json güncel ({len(items)} kayıt)")
        return 0

    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
        f.write(output)
    print(f"{len(items)} kayıt yazıldı -> {os.path.relpath(OUTPUT_PATH, REPO_ROOT)} ({len(output.encode())} bayt)")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except BuildError as e:
        print("hata:", e, file=sys.stderr)
        sys.exit(2)
