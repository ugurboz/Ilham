"""Dini günler (kandiller, bayramlar, Ramazan): Diyanet tablosundaki hicri tarihten bulunur, tüm Türkiye için tektir.

Tarihler hesaplanmaz; Diyanet'in her güne yazdığı hicri tarih kullanılır. Kurallar (Diyanet takvimiyle doğrulandı):
- Kandiller gecesinin başladığı miladi güne yazılır: Mevlid 11 Rebîülevvel, Miraç 26 Receb, Berat 14 Şaban,
  Kadir 26 Ramazan. Regaib: Receb'in ilk cumasından önceki perşembe.
- Diğerleri doğrudan hicri gün: Üç aylar 1 Receb, Ramazan 1 Ramazan, Ramazan Bayramı 1-3 Şevval (arefe: önceki gün),
  Kurban arefe 9 Zilhicce, bayram 10-13 Zilhicce, hicri yılbaşı 1 Muharrem, Aşure 10 Muharrem.

Uygulamadaki `ReligiousDay` adlarıyla aynı anahtarlar kullanılır.

Elle düzeltme: religious-days-overrides.json → {"days": [{"date": "yyyy-MM-dd", "day": "<ad>"}]}. Her kayıt, aynı
türden ±60 gün içindeki hesaplanmış kaydın yerine geçer (ör. Diyanet bir tarihi değiştirdiyse).
"""
import json
import os
from datetime import date, timedelta

SCHEMA_VERSION = 1
HERE = os.path.dirname(os.path.abspath(__file__))
OVERRIDES_PATH = os.path.join(HERE, "religious-days-overrides.json")

BY_HIJRI = {
    (7, 1): "ucAylarBaslangici", (7, 26): "miracKandili", (8, 14): "beratKandili",
    (9, 1): "ramazanBaslangici", (9, 26): "kadirGecesi",
    (10, 1): "ramazanBayrami1", (10, 2): "ramazanBayrami2", (10, 3): "ramazanBayrami3",
    (12, 9): "kurbanBayramiArefe", (12, 10): "kurbanBayrami1", (12, 11): "kurbanBayrami2",
    (12, 12): "kurbanBayrami3", (12, 13): "kurbanBayrami4",
    (1, 1): "hicriYilbasi", (1, 10): "asureGunu", (3, 11): "mevlidKandili",
}
NAMES = set(BY_HIJRI.values()) | {"regaibKandili", "ramazanBayramiArefe"}
OVERRIDE_WINDOW_DAYS = 60


def _hijri(day: dict):
    value = day.get("hijri")
    if not value:
        return None
    year, month, dom = (int(x) for x in value.split("-"))
    return year, month, dom


def occurrences(days: list) -> list:
    """Gün listesinden (hicri tarihli) dini günler: [{"date", "day"}], tarih sırasıyla.

    Liste kesintili olabilir (Diyanet'in aylık ve yıllık tablosu arasında boşluk); "önceki gün" gerektiren kurallar
    yalnızca miladi olarak ardışık iki gün varsa uygulanır.
    """
    dated = [(d["date"], _hijri(d)) for d in sorted(days, key=lambda d: d["date"]) if _hijri(d)]
    by_date = dict(dated)
    found = []
    seen_receb_friday = set()
    for iso, (year, month, dom) in dated:
        name = BY_HIJRI.get((month, dom))
        if name:
            found.append({"date": iso, "day": name})
        previous = (date.fromisoformat(iso) - timedelta(days=1)).isoformat()
        if month == 10 and dom == 1 and by_date.get(previous, (0, 0, 0))[1] == 9:
            found.append({"date": previous, "day": "ramazanBayramiArefe"})
        # Ayın ilk cuması 1-7. günlerdedir; tablo boşluğu yüzünden ikinci cuma ilk sanılmasın.
        if month == 7 and dom <= 7 and date.fromisoformat(iso).weekday() == 4 and year not in seen_receb_friday:
            seen_receb_friday.add(year)
            if previous in by_date:  # önceki gün de tabloda olmalı (Receb 1 cuma ise önceki ayın son günü)
                found.append({"date": previous, "day": "regaibKandili"})
    return sorted(found, key=lambda o: (o["date"], o["day"]))


def disagreements(reference: list, other_days: list) -> list:
    """Başka bir ilçenin tablosundan çıkan dini günler, ortak tarih aralığında referansla aynı olmalı."""
    other = occurrences(other_days)
    dates = [d["date"] for d in other_days if d.get("hijri")]
    if not dates:
        return []
    lo, hi = min(dates), max(dates)
    ref_in_range = {(o["date"], o["day"]) for o in reference if lo <= o["date"] <= hi}
    other_set = {(o["date"], o["day"]) for o in other}
    return sorted(ref_in_range ^ other_set)


def changes_from_published(new: list, published: list, today: date) -> list:
    """Yayınlanmış ve hâlâ gelecekte olan bir dini günün tarihi değiştiyse ya da kaybolduysa listeler.

    Yeni eklenen (daha ileri) tarihler değişiklik sayılmaz. Kontrol, yeni listenin kapsadığı aralıkla sınırlıdır.
    """
    if not new:
        return []
    horizon = max(o["date"] for o in new)
    today_iso = today.isoformat()
    new_set = {(o["date"], o["day"]) for o in new}
    changed = []
    for old in published:
        if today_iso <= old["date"] <= horizon and (old["date"], old["day"]) not in new_set:
            moved = [o["date"] for o in new if o["day"] == old["day"]
                     and abs((date.fromisoformat(o["date"]) - date.fromisoformat(old["date"])).days) <= OVERRIDE_WINDOW_DAYS]
            changed.append(f"{old['day']}: {old['date']} -> {moved[0] if moved else 'yok'}")
    return changed


def load_overrides(path: str = OVERRIDES_PATH) -> list:
    if not os.path.exists(path):
        return []
    with open(path, encoding="utf-8") as f:
        entries = json.load(f).get("days", [])
    for entry in entries:
        if entry.get("day") not in NAMES:
            raise ValueError(f"religious-days-overrides.json: bilinmeyen gün {entry.get('day')!r}")
        date.fromisoformat(entry["date"])
    return entries


def apply_overrides(found: list, overrides: list) -> list:
    result = list(found)
    for entry in overrides:
        target = date.fromisoformat(entry["date"])
        result = [o for o in result if not (o["day"] == entry["day"] and
                                            abs((date.fromisoformat(o["date"]) - target).days) <= OVERRIDE_WINDOW_DAYS)]
        result.append({"date": entry["date"], "day": entry["day"]})
    return sorted(result, key=lambda o: (o["date"], o["day"]))


def merge_with_published(new: list, published: list, today: date) -> list:
    """Yeni hesap esastır; yeni listenin kapsamadığı ama daha önce yayınlanmış gelecek günler korunur."""
    horizon = max((o["date"] for o in new), default="")
    kept = [o for o in published if o["date"] >= today.isoformat() and o["date"] > horizon]
    return sorted(new + kept, key=lambda o: (o["date"], o["day"]))


def document(days: list, generated_at: str) -> dict:
    return {"schemaVersion": SCHEMA_VERSION, "generatedAt": generated_at, "source": "diyanet", "days": days}
