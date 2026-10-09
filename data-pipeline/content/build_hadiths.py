"""'Günün Hadisi' veri setini (ContentKit/Resources/hadiths.json) üretir.

Buhârî'nin Türkçe metni bukhari_tr.json dosyasından (Mehmed Sofuoğlu tercümesi, izinli) okunur. Arapça metin (ve
Müslim için Türkçe) fawazahmed0/hadith-api deposunun sabitlenmiş bir
commit'inden indirilir (SHA-256 ile doğrulanır) ve kelimesi kelimesine kopyalanır. Yalnızca baş/son boşluk
kırpılır; Türkçe kaynakta hadisin ARDINA eklenmiş editör notları ("Diğer tahric: ...", "Tekrar: ...",
"Fethu'l-Bari Açıklaması: ...") işaretin başladığı yerden itibaren alınmaz. Hadis metninin kendisine dokunulmaz.
Kapsam yalnızca Sahîh-i Buhârî ve Sahîh-i Müslim'dir; seçilen numaralar hadith_refs.txt dosyasındadır.

Kullanım (repo kökünden):
    python3 data-pipeline/content/build_hadiths.py           # indir (önbellekli), doğrula, yaz
    python3 data-pipeline/content/build_hadiths.py --check   # yazmadan, mevcut dosya güncel mi kontrol et

Lisans ayrıntıları (hukuki teyit gerekli): Packages/ContentKit/Sources/ContentKit/Resources/CONTENT_LICENSES.md
"""
import argparse
import hashlib
import json
import os
import re
import sys
import urllib.request
from dataclasses import dataclass

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(os.path.dirname(HERE))
CACHE_DIR = os.path.join(HERE, ".cache")
REFS_PATH = os.path.join(HERE, "hadith_refs.txt")
# Buhârî Türkçesi: Mehmed Sofuoğlu tercümesi (izinli); {numara: metin}. Arapça metin hadith-api'den gelir.
BUKHARI_TR_PATH = os.path.join(HERE, "bukhari_tr.json")
OUTPUT_PATH = os.path.join(REPO_ROOT, "Packages", "ContentKit", "Sources", "ContentKit", "Resources", "hadiths.json")

# https://github.com/fawazahmed0/hadith-api (Unlicense) — 2026-06-03 tarihli commit'e sabitlenmiştir.
SOURCE_REPO = "fawazahmed0/hadith-api"
SOURCE_COMMIT = "df57907be35291c91ad6a6691180e22ca9920784"
SOURCE_URL = "https://raw.githubusercontent.com/{repo}/{commit}/editions/{edition}.min.json"
# Sabit commit'teki dosyaların özetleri; farklı içerik inerse derleme durur.
EDITION_SHA256 = {
    "ara-bukhari": "f887d8724f75fb6e1d5d29342a173af5346ad9b933173c85e6e3cb570063ea33",
    "tur-bukhari": "67ae849dda0e077169fa1f8bbdb407fcb1be680ab13cd9717b2aac0bb818fe48",
    "ara-muslim": "2cb296f3455ff8a3da9f6a0ca3de75da675788b2fb446ad316df297838e48217",
    "tur-muslim": "8e86dc8293c9ba8f397b8a51c4a6a2229cbe7683ae51b87ab194e681543fb929",
}

LIBRARY_VERSION = 1
NOTICE = ("Türkçe hadis metinleri Sahîh-i Buhârî'nin Mehmed Sofuoğlu tercümesinden izinle alınmıştır; Arapça "
          f"metin fawazahmed0/hadith-api (commit {SOURCE_COMMIT[:12]}, Unlicense). Ayrıntılar: CONTENT_LICENSES.md")
# Orta boy widget'a sığması için hedef üst sınır; aşanlar uyarı olarak raporlanır, hata değildir.
SOFT_MAX_TURKISH_CHARS = 300
MIN_TURKISH_CHARS = 40


class BuildError(Exception):
    pass


@dataclass(frozen=True)
class Book:
    key: str
    name: str            # referansta görünen Türkçe ad
    arabic_edition: str
    turkish_edition: str
    attribution: str
    # Müslim'de kaynak sıra numarası (hadithnumber) yaygın atıf numarası değildir; atıf için Fuâd Abdülbâkî
    # numarası (kaynaktaki "arabicnumber", örn. 2564.03 -> 2564) kullanılır. Buhârî'de ikisi aynıdır.
    cite_arabic_number: bool


BOOKS = {
    "bukhari": Book(
        key="bukhari", name="Buhârî", arabic_edition="ara-bukhari", turkish_edition="tur-bukhari",
        attribution="Sahîh-i Buhârî",
        cite_arabic_number=False),
    "muslim": Book(
        key="muslim", name="Müslim", arabic_edition="ara-muslim", turkish_edition="tur-muslim",
        attribution=("Sahîh-i Müslim · Arapça ve Türkçe metin: fawazahmed0/hadith-api (ara-muslim, tur-muslim); "
                     "Türkçe tercüme Ahmed Davudoğlu'na ait görünmektedir"),
        cite_arabic_number=True),
}


@dataclass(frozen=True)
class HadithRef:
    book: str
    number: int  # kaynaktaki hadithnumber

    @property
    def id(self) -> str:
        return f"h-{self.book}-{self.number}"

    def label(self) -> str:
        return f"{self.book}:{self.number}"


@dataclass(frozen=True)
class Hadith:
    number: int
    arabic_number: str | None  # kaynakta "2564.03" gibi metin ya da sayı
    text: str


# ---------------------------------------------------------------- indirme

def fetch(edition: str, refresh: bool = False) -> bytes:
    """Sabit commit'teki edisyonu önbelleğe indirir ve SHA-256 özetini doğrular."""
    path = os.path.join(CACHE_DIR, f"hadith-api-{SOURCE_COMMIT[:12]}-{edition}.min.json")
    if refresh or not os.path.exists(path):
        os.makedirs(CACHE_DIR, exist_ok=True)
        url = SOURCE_URL.format(repo=SOURCE_REPO, commit=SOURCE_COMMIT, edition=edition)
        req = urllib.request.Request(url, headers={"User-Agent": "Ilham-data-pipeline/1.0 (+https://github.com/ugurboz/Ilham)"})
        with urllib.request.urlopen(req, timeout=120) as resp:
            data = resp.read()
        with open(path + ".tmp", "wb") as f:
            f.write(data)
        os.replace(path + ".tmp", path)
    with open(path, "rb") as f:
        data = f.read()
    digest = hashlib.sha256(data).hexdigest()
    if digest != EDITION_SHA256[edition]:
        raise BuildError(f"{edition}: beklenmeyen içerik (sha256 {digest}); önbelleği silip --refresh deneyin")
    return data


# ---------------------------------------------------------------- ayrıştırma

def parse_edition(data: bytes | str) -> dict[int, Hadith]:
    """hadith-api edisyon JSON'u -> {hadithnumber: Hadith}. Kesirli numaralar (örn. 402.2) alınmaz."""
    try:
        root = json.loads(data)
        rows = root["hadiths"]
    except (ValueError, KeyError, TypeError) as e:
        raise BuildError(f"edisyon JSON'u okunamadı: {e}") from e
    out: dict[int, Hadith] = {}
    for row in rows:
        number = row.get("hadithnumber")
        if not isinstance(number, (int, float)) or number != int(number):
            continue
        number = int(number)
        if number in out:
            raise BuildError(f"edisyonda {number} numarası iki kez geçiyor")
        arabic_number = row.get("arabicnumber")
        out[number] = Hadith(number, None if arabic_number in (None, "") else str(arabic_number), row.get("text") or "")
    if not out:
        raise BuildError("edisyonda hadis bulunamadı")
    return out


def load_translation(path: str) -> dict[int, Hadith]:
    """bukhari_tr.json -> {numara: Hadith}. Metin olduğu gibi alınır."""
    with open(path, encoding="utf-8") as f:
        rows = json.load(f)["hadiths"]
    return {int(k): Hadith(int(k), None, v) for k, v in rows.items()}


_REF = re.compile(r"^([a-z]+):(\d+)$")


def parse_refs(text: str) -> list[HadithRef]:
    """hadith_refs.txt -> referanslar. '#' sonrası yorumdur. Biçim: 'bukhari:13', 'muslim:6543'. Tekrar hatadır."""
    refs, seen = [], {}
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        m = _REF.match(line)
        if not m or m.group(1) not in BOOKS:
            raise BuildError(f"hadith_refs.txt satır {lineno}: geçersiz referans {line!r}")
        ref = HadithRef(m.group(1), int(m.group(2)))
        if ref in seen:
            raise BuildError(f"hadith_refs.txt satır {lineno}: {ref.label()} zaten satır {seen[ref]}'de var")
        seen[ref] = lineno
        refs.append(ref)
    return refs


# ---------------------------------------------------------------- metin denetimi

# Kaynakta hadisin ardına eklenmiş editör notlarının başlangıcı. Bu noktadan sonrası alınmaz.
EDITORIAL_SUFFIX = re.compile(
    r"\s*(?:Diğer [Tt]ahric|Fethu[’']l-Bari Açıklaması|Tekrar[ıi]?\s*:|Bu Hadis İleride|İZAHI İÇİN)")
# Kesilmeden sonra metinde hâlâ bulunmaması gereken editör/site kalıntıları.
EDITORIAL_RESIDUE = re.compile(
    r"Tekrar[ıi]?\s*:|[Tt]ahric|Fethu[’']l-Bari|İZAH|İzah[ıi] için|TIKLA|[Tt]ıkla|AÇIKLAMA|Tuhfet|"
    r"Yalnız(?:ca)? (?:Müslim|Buhari) rivayet|DAVUDO[ĞG]LU|KİTABU|[Bb]u [Hh]adis(?:i|in)? (?:[İi]leride|\d)")
MARKUP = re.compile(r"[<>{}\[\]*|\\]|https?://|www\.|&[a-z]+;")
# Arapça edisyonda isnaddaki "{...}" köşeli ekleri kaynağın kendi düzenidir; yalnızca HTML/bağlantı aranır.
ARABIC_MARKUP = re.compile(r"<[^>]*>|https?://|www\.|&[a-z]+;")
DIGIT = re.compile(r"\d")  # sayfa/hadis numarası artığı (örn. "(1/41b)", "336")
TRUNCATED_END = ":,;-–("
ARABIC_LETTER = re.compile(r"[ء-ي]")
CLOSING_PUNCT = ".!?\"'»”’)"


def turkish_text(raw: str) -> tuple[str, bool]:
    """Kaynak Türkçe metin -> (hadis metni, editör notu kesildi mi). Metin değiştirilmez, yalnızca kesilir."""
    text = raw.strip()
    m = EDITORIAL_SUFFIX.search(text)
    if not m:
        return text, False
    return text[:m.start()].rstrip(), True


def check_texts(ref: HadithRef, arabic: str, turkish: str, cut: bool) -> None:
    where = ref.label()
    if not arabic or not ARABIC_LETTER.search(arabic):
        raise BuildError(f"{where}: Arapça metin boş veya Arapça değil")
    if ARABIC_MARKUP.search(arabic):
        raise BuildError(f"{where}: Arapça metinde işaretleme/bağlantı var")
    if len(turkish) < MIN_TURKISH_CHARS:
        raise BuildError(f"{where}: Türkçe metin boş veya çok kısa ({len(turkish)} karakter)")
    if m := EDITORIAL_RESIDUE.search(turkish):
        raise BuildError(f"{where}: Türkçe metinde editör notu kalıntısı: {m.group(0)!r}")
    if m := MARKUP.search(turkish):
        raise BuildError(f"{where}: Türkçe metinde işaretleme/bağlantı: {m.group(0)!r}")
    if DIGIT.search(turkish):
        raise BuildError(f"{where}: Türkçe metinde rakam var (sayfa/numara artığı olabilir)")
    if turkish[-1] in TRUNCATED_END:
        raise BuildError(f"{where}: Türkçe metin {turkish[-1]!r} ile bitiyor (yarım kalmış)")
    if cut and turkish[-1] not in CLOSING_PUNCT:
        raise BuildError(f"{where}: editör notu kesildikten sonra metin cümle sonuyla bitmiyor")


def reference_for(book: Book, ref: HadithRef, arabic: Hadith, turkish: Hadith) -> str:
    if not book.cite_arabic_number:
        return f"{book.name}, {ref.number}"
    if not arabic.arabic_number or not turkish.arabic_number:
        raise BuildError(f"{ref.label()}: kaynakta Abdülbâkî numarası (arabicnumber) yok")
    if arabic.arabic_number != turkish.arabic_number:
        raise BuildError(f"{ref.label()}: Arapça ve Türkçe edisyonun numaraları uyuşmuyor "
                         f"({arabic.arabic_number} != {turkish.arabic_number})")
    try:
        return f"{book.name}, {int(float(arabic.arabic_number))}"
    except ValueError as e:
        raise BuildError(f"{ref.label()}: geçersiz arabicnumber {arabic.arabic_number!r}") from e


# ---------------------------------------------------------------- üretim

def build_items(refs: list[HadithRef], editions: dict[str, tuple[dict[int, Hadith], dict[int, Hadith]]]) -> list[dict]:
    """editions: {kitap: (arapça, türkçe)}. Çıktı kitap sırası (BOOKS) ve numaraya göre dizilir."""
    order = list(BOOKS)
    items, seen_turkish = [], {}
    for ref in sorted(refs, key=lambda r: (order.index(r.book), r.number)):
        book = BOOKS[ref.book]
        arabic_ed, turkish_ed = editions[ref.book]
        arabic, turkish = arabic_ed.get(ref.number), turkish_ed.get(ref.number)
        if arabic is None or turkish is None:
            raise BuildError(f"{ref.label()}: kaynakta böyle bir hadis yok")
        arabic_text = arabic.text.strip()
        turkish_body, cut = turkish_text(turkish.text)
        check_texts(ref, arabic_text, turkish_body, cut)
        if turkish_body in seen_turkish:
            raise BuildError(f"{ref.label()}: Türkçe metin {seen_turkish[turkish_body]} ile aynı")
        seen_turkish[turkish_body] = ref.label()
        items.append({
            "id": ref.id,
            "kind": "hadith",
            "arabic": arabic_text,
            "turkish": turkish_body,
            "reference": reference_for(book, ref, arabic, turkish),
            "attribution": book.attribution,
        })
    return items


def warnings_for(items: list[dict]) -> list[str]:
    out, open_quotes = [], []
    for item in items:
        t = item["turkish"]
        if len(t) > SOFT_MAX_TURKISH_CHARS:
            out.append(f"{item['id']}: çeviri {len(t)} karakter (> {SOFT_MAX_TURKISH_CHARS})")
        if t.count("(") != t.count(")"):
            out.append(f"{item['id']}: parantez dengesiz")
        if t.count('"') % 2 or t.count("\u00ab") != t.count("\u00bb"):
            open_quotes.append(item["id"])
        if "\u00ad" in t:
            out.append(f"{item['id']}: görünmez yumuşak tire (U+00AD) içeriyor")
    if open_quotes:
        # Kaynak çoğu metnin sonundaki kapanış tırnağını düşürmüştür; metin olduğu gibi bırakılır.
        out.append(f"{len(open_quotes)} kayıtta tırnak dengesiz (kaynakta kapanış tırnağı yok), örn. {open_quotes[0]}")
    return out


def render(items: list[dict]) -> str:
    library = {"version": LIBRARY_VERSION, "notice": NOTICE, "items": items}
    return json.dumps(library, ensure_ascii=False, indent=1) + "\n"


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="dosyayı yazma; mevcut çıktı güncel değilse 1 dön")
    parser.add_argument("--refresh", action="store_true", help="önbelleği yok say, yeniden indir")
    args = parser.parse_args(argv)

    with open(REFS_PATH, encoding="utf-8") as f:
        refs = parse_refs(f.read())
    needed = {r.book for r in refs}
    editions = {
        key: (parse_edition(fetch(book.arabic_edition, args.refresh)),
              parse_edition(fetch(book.turkish_edition, args.refresh)))
        for key, book in BOOKS.items() if key in needed
    }
    if "bukhari" in editions:
        editions["bukhari"] = (editions["bukhari"][0], load_translation(BUKHARI_TR_PATH))
    items = build_items(refs, editions)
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
            print("hadiths.json güncel değil; build_hadiths.py çalıştırın", file=sys.stderr)
            return 1
        print(f"hadiths.json güncel ({len(items)} kayıt)")
        return 0

    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
        f.write(output)
    counts = {key: sum(1 for i in items if i["id"].startswith(f"h-{key}-")) for key in BOOKS}
    print(f"{len(items)} kayıt yazıldı {counts} -> {os.path.relpath(OUTPUT_PATH, REPO_ROOT)} ({len(output.encode())} bayt)")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except BuildError as e:
        print("hata:", e, file=sys.stderr)
        sys.exit(2)
