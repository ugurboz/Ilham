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
from fetcher import MTOPAL, PRIMARY, SECONDARY, SourceError, make_session
from validator import diff_days, validate_days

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
    # Resmi sayfa ~31 gün kesintisiz veri verir; seed'i mtopal'ın ~3 aylık verisiyle uzat (ortak günlerde 0 dk şartıyla).
    days = result.timetable["days"]
    try:
        extra = MTOPAL.times(session, 9541)
    except SourceError as e:
        print(f"Uzatma kaynağına ulaşılamadı ({e}); yalnızca resmi veri kullanılıyor.", file=sys.stderr)
        extra = []
    common, diffs = diff_days(days, extra)
    if diffs or common < config["minCommonDaysWithSecondary"]:
        print(f"Uzatma reddedildi: {common} ortak gün, {len(diffs)} fark", file=sys.stderr)
    else:
        known = {d["date"] for d in days}
        extended = days + [d for d in extra if d["date"] > days[-1]["date"] and d["date"] not in known]
        if not validate_days(extended, date.today(), config["minDaysAhead"], config["maxDailyShiftMinutes"]):
            days = extended
            result.timetable["days"] = days
            result.timetable["source"] = f"{PRIMARY.name}+{SECONDARY.name}+{MTOPAL.name}"
    with open(SEED_PATH, "w", encoding="utf-8") as f:
        json.dump(result.timetable, f, ensure_ascii=False, separators=(",", ":"))
    print(f"Seed yazıldı: {len(days)} gün ({days[0]['date']} → {days[-1]['date']})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
