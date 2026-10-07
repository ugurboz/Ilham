"""Uygulamaya gömülü İstanbul seed tablosunu yeniler (yayından önce çalıştırın).

İlk açılışta internet yokken vakitlerin görünmesi için PrayerTimesKit'e ~3 aylık İstanbul tablosu gömülür.
Tablo yayın hattıyla aynı kurallarla (iki kaynak, 0 dk) doğrulanır. Seed 30 günden az kapsarsa
PrayerTimesKit'teki `bundledSeedStillCoversEnoughDays` testi başarısız olur.

Kullanım: python3 data-pipeline/make_seed.py
"""
import json
import os
import sys
from datetime import date

from builder import build_district, utc_now_iso
from fetcher import PRIMARY, SECONDARY, make_session

HERE = os.path.dirname(os.path.abspath(__file__))
SEED_PATH = os.path.join(HERE, "..", "Packages", "PrayerTimesKit", "Sources", "PrayerTimesKit", "Resources", "seed-9541.json")
ISTANBUL = {"id": 9541, "name": "İSTANBUL", "cityId": 539, "city": "İSTANBUL", "countryId": 2}


def main() -> int:
    with open(os.path.join(HERE, "config.json"), encoding="utf-8") as f:
        config = json.load(f)
    session = make_session()
    result = build_district(ISTANBUL, PRIMARY.times(session, 9541), SECONDARY.times(session, 9541),
                            config, date.today(), utc_now_iso(), None)
    if result.status != "fresh":
        print("Seed üretilemedi:", "; ".join(result.problems[:5]), file=sys.stderr)
        return 1
    with open(SEED_PATH, "w", encoding="utf-8") as f:
        json.dump(result.timetable, f, ensure_ascii=False, separators=(",", ":"))
    days = result.timetable["days"]
    print(f"Seed yazıldı: {len(days)} gün ({days[0]['date']} → {days[-1]['date']})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
