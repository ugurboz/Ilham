"""Diyanet'in Kur'an-ı Kerim Word dosyasından ayet ayet Arapça metin üretir (quran_diyanet_ar.json).

Kaynak: Diyanet İşleri Başkanlığı, Kur'an Yolu > Yayınlar > "Kur'an-ı Kerim (Word)"
        https://kuran.diyanet.gov.tr/Yayinlar  (dosya: https://kuran.diyanet.gov.tr/Content/dosyalar/kuran.docx)
Metin kelimesi kelimesine alınır: yalnızca ayet sonu numaraları (﴿n﴾) ayırıcı olarak kullanılıp çıkarılır, satır sonları
tek boşluğa indirilir ve baş/son boşluk kırpılır. Fatiha dışındaki surelerin başındaki (numarasız) besmele ayet değildir,
alınmaz. Metin Diyanet'in mushaf yazı tipiyle (Shaikh Hamdullah Mushaf) doğru görünür; Türk mushafı işaretleri içerir.

Kullanım (repo kökünden):
    python3 data-pipeline/content/build_quran_arabic.py [kuran.docx yolu]
    python3 data-pipeline/content/build_quran_arabic.py --check
"""
import argparse
import hashlib
import html
import json
import os
import re
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
DOCX_PATH = "/Users/ugurboz/Documents/ayet ve hadis/kuran.docx"
OUTPUT_PATH = os.path.join(HERE, "quran_diyanet_ar.json")
SOURCE_URL = "https://kuran.diyanet.gov.tr/Content/dosyalar/kuran.docx"
# Standart (Kûfe) sayımında sure başına ayet sayısı toplamı.
TOTAL_AYAHS = 6236

_SURAH_HEADER = re.compile("\ufdcd\\s*\ufd3f(\\d+)\ufd3e\\s*([^\ufdcc]*)\ufdcc")
_AYAH_END = re.compile("\ufd3f(\\d+)\ufd3e")
BESMELE = "\ufdfd"


class BuildError(Exception):
    pass


def docx_text(path: str) -> str:
    xml = zipfile.ZipFile(path).read("word/document.xml").decode("utf-8")
    xml = re.sub(r"</w:p>", "\n", xml)
    xml = re.sub(r"<w:tab/>", " ", xml)
    return html.unescape(re.sub(r"<[^>]+>", "", xml))


def parse(text: str) -> list[dict]:
    """Belge metni -> [{"number", "name", "verses": [...]}]."""
    headers = list(_SURAH_HEADER.finditer(text))
    if len(headers) != 114:
        raise BuildError(f"114 yerine {len(headers)} sure başlığı bulundu")
    if text[:headers[0].start()].strip():
        raise BuildError("ilk sureden önce beklenmeyen metin var")
    surahs = []
    for i, header in enumerate(headers):
        number = int(header.group(1))
        if number != i + 1:
            raise BuildError(f"sure sırası bozuk: {i + 1}. başlık {number}")
        end = headers[i + 1].start() if i + 1 < len(headers) else len(text)
        body = re.sub(r"\s+", " ", text[header.end():end].replace("‌‌", "‌")).strip()
        pieces = _AYAH_END.split(body)
        verses, tail = [], pieces[-1].strip()
        for j in range(0, len(pieces) - 1, 2):
            chunk, n = pieces[j].strip(), int(pieces[j + 1])
            if n != len(verses) + 1:
                raise BuildError(f"{number}. sure: {len(verses) + 1}. ayet beklenirken {n} geldi")
            if n == 1 and number != 1 and chunk.startswith(BESMELE):
                chunk = chunk[len(BESMELE):].strip()  # numarasız besmele ayet değildir
            if not chunk:
                raise BuildError(f"{number}:{n} boş")
            verses.append(chunk)
        if tail:
            raise BuildError(f"{number}. surenin sonunda numarasız metin: {tail[:40]!r}")
        surahs.append({"number": number, "name": header.group(2).strip(), "verses": verses})
    total = sum(len(s["verses"]) for s in surahs)
    if total != TOTAL_AYAHS:
        raise BuildError(f"{TOTAL_AYAHS} yerine {total} ayet")
    return surahs


def render(surahs: list[dict], sha256: str) -> str:
    data = {
        "source": "Diyanet İşleri Başkanlığı, Kur'an-ı Kerim (Word), " + SOURCE_URL,
        "sourceSha256": sha256,
        "surahs": surahs,
    }
    return json.dumps(data, ensure_ascii=False, indent=1) + "\n"


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("docx", nargs="?", default=DOCX_PATH)
    parser.add_argument("--check", action="store_true", help="yazma; mevcut çıktı güncel değilse 1 dön")
    args = parser.parse_args(argv)
    with open(args.docx, "rb") as f:
        sha = hashlib.sha256(f.read()).hexdigest()
    output = render(parse(docx_text(args.docx)), sha)
    if args.check:
        current = open(OUTPUT_PATH, encoding="utf-8").read() if os.path.exists(OUTPUT_PATH) else None
        if current != output:
            print("quran_diyanet_ar.json güncel değil", file=sys.stderr)
            return 1
        print("quran_diyanet_ar.json güncel")
        return 0
    with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
        f.write(output)
    print(f"{TOTAL_AYAHS} ayet yazıldı -> {os.path.basename(OUTPUT_PATH)} ({len(output.encode())} bayt)")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except BuildError as e:
        print("hata:", e, file=sys.stderr)
        sys.exit(2)
