"""Uygulamaya gömülü ilçe kataloğunu yeniler (yayından önce, il/ilçe değişince).

İlçe listesi ve konumdan eşleştirme internet/CDN olmadan da çalışsın diye PrayerTimesKit'e
`catalog-seed.json` gömülür. Yalnızca ülke/şehir/ilçe adlarını içerir (vakit yok); ~80 istek.

Kullanım: python3 data-pipeline/make_catalog_seed.py
"""
import json
import os
import sys

from builder import utc_now_iso
from builder_all import CATALOG_SCHEMA_VERSION, fetch_catalog
from fetcher import make_session

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Packages", "PrayerTimesKit", "Sources", "PrayerTimesKit", "Resources", "catalog-seed.json")


def main() -> int:
    with open(os.path.join(HERE, "config.json"), encoding="utf-8") as f:
        config = json.load(f)
    catalog = fetch_catalog(make_session(), config, None)
    if not any(d["id"] == config["defaultDistrictId"] for d in catalog["districts"]):
        print("Varsayılan ilçe katalogda yok", file=sys.stderr)
        return 1
    catalog["schemaVersion"] = CATALOG_SCHEMA_VERSION
    catalog["generatedAt"] = utc_now_iso()
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(catalog, f, ensure_ascii=False, separators=(",", ":"))
    print(f"Katalog yazıldı: {len(catalog['countries'])} ülke, {len(catalog['districts'])} ilçe")
    return 0


if __name__ == "__main__":
    sys.exit(main())
