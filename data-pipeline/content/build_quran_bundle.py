#!/usr/bin/env python3
"""Uygulamanın Kur'an okuma ekranı için Diyanet mealini ve Arapça metnini paketler.

Girdi: quran_diyanet_tr.json (build_quran_meal.py) ve quran_diyanet_ar.json (build_quran_arabic.py).
Çıktı: ContentKit/Resources/quran.json. Her meal bloğu kapsadığı ayetlerin Arapçasını sırayla taşır ("arabic").
Dipnotlar alınmaz: PDF'ten çıkarılan dipnotların bir kısmı yanlış ayete bağlı ve kesik olduğu için doğrulanana kadar
gösterilmez. Her surenin ayetleri 1'den başlayıp boşluksuz ve çakışmasız olmalıdır; aksi hâlde betik hata verir.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = ROOT / "data-pipeline/content/quran_diyanet_tr.json"
ARABIC = ROOT / "data-pipeline/content/quran_diyanet_ar.json"
OUTPUT = ROOT / "Packages/ContentKit/Sources/ContentKit/Resources/quran.json"
# Diyanet sayımı: toplam 6236 ayet.
EXPECTED_TOTAL = 6236


def main() -> int:
    data = json.loads(SOURCE.read_text(encoding="utf-8"))
    arabic = json.loads(ARABIC.read_text(encoding="utf-8"))
    surahs = data["surahs"]
    errors = []
    if len(surahs) != 114:
        errors.append(f"sure sayısı {len(surahs)} (114 olmalı)")
    total = 0
    out = []
    for index, surah in enumerate(surahs, start=1):
        if surah["number"] != index:
            errors.append(f"sure sırası bozuk: {surah['number']} (beklenen {index})")
        expected = 1
        for verse in surah["verses"]:
            if verse["from"] != expected or verse["to"] < verse["from"]:
                errors.append(f"{index}:{verse['from']}-{verse['to']} boşluk/çakışma (beklenen {expected})")
            if not verse["text"].strip():
                errors.append(f"{index}:{verse['from']} boş metin")
            expected = verse["to"] + 1
        count = expected - 1
        total += count
        ar = arabic["surahs"][index - 1]["verses"] if len(arabic["surahs"]) >= index else []
        if len(ar) != count:
            errors.append(f"{index}. sure: mealde {count}, Arapça metinde {len(ar)} ayet")
            continue
        out.append({"number": index, "name": surah["name"], "verseCount": count,
                    "verses": [{"from": v["from"], "to": v["to"], "text": v["text"].strip(),
                                "arabic": ar[v["from"] - 1:v["to"]]} for v in surah["verses"]]})
    if total != EXPECTED_TOTAL:
        errors.append(f"toplam ayet {total} ({EXPECTED_TOTAL} olmalı)")
    if errors:
        print("\n".join(errors[:30]), file=sys.stderr)
        return 1
    OUTPUT.write_text(json.dumps({"version": 1, "source": data["source"], "arabicSource": arabic["source"],
                                  "surahs": out}, ensure_ascii=False,
                                 separators=(",", ":")), encoding="utf-8")
    print(f"{OUTPUT.relative_to(ROOT)}: 114 sure, {total} ayet, {OUTPUT.stat().st_size // 1024} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
