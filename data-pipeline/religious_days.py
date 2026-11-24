"""Dini günler (kandiller, bayramlar, Ramazan): Diyanet tablosundaki hicri tarihten bulunur, tüm Türkiye için tektir.

Tarihler hesaplanmaz; Diyanet'in her güne yazdığı hicri tarih kullanılır. Kurallar (Diyanet takvimiyle doğrulandı):
- Kandiller gecesinin başladığı miladi güne yazılır: Mevlid 11 Rebîülevvel, Miraç 26 Receb, Berat 14 Şaban,
  Kadir 26 Ramazan. Regaib: Receb'in ilk cumasından önceki perşembe.
- Diğerleri doğrudan hicri gün: Üç aylar 1 Receb, Ramazan 1 Ramazan, Ramazan Bayramı 1-3 Şevval (arefe: önceki gün),
  Kurban arefe 9 Zilhicce, bayram 10-13 Zilhicce, hicri yılbaşı 1 Muharrem, Aşure 10 Muharrem.

Diyanet'in resmi dini günler listesi (vakithesaplama.diyanet.gov.tr) yayınlanmış yıllar için esastır; vakit
tablosundan çıkarılan günler hem o listeyle karşılaştırılır hem de liste henüz yayınlanmamış yılları (ör. gelecek yıl)
kapsar.

Uygulamadaki `ReligiousDay` adlarıyla aynı anahtarlar kullanılır.

Elle düzeltme: religious-days-overrides.json → {"days": [{"date": "yyyy-MM-dd", "day": "<ad>"}]}. Her kayıt, aynı
türden ±60 gün içindeki hesaplanmış kaydın yerine geçer (ör. Diyanet bir tarihi değiştirdiyse).
"""
import html
import json
import os
import re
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


def changes_from_published(new: list, published: list, today: date, covered: set | None = None) -> list:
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
        if covered is not None and not is_decidable(old, covered):
            continue  # tablo boşluğu: karar verilemiyor, yayınlanmış gün korunur (merge_with_published)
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


# Bu günler hesaplanırken ertesi gün de gerekir (Regaib: Receb'in ilk cuması; arefe: 1 Şevval).
_NEEDS_NEXT_DAY = {"regaibKandili", "ramazanBayramiArefe"}


def is_decidable(entry: dict, covered: set) -> bool:
    """Vakit tablosu bu dini günün varlığına karar verebilecek kadar günü kapsıyor mu (aylık/yıllık tablo boşluğu)."""
    if entry["date"] not in covered:
        return False
    if entry["day"] in _NEEDS_NEXT_DAY:
        return (date.fromisoformat(entry["date"]) + timedelta(days=1)).isoformat() in covered
    return True


def merge_with_published(new: list, published: list, today: date, covered: set | None = None) -> list:
    """Yeni hesap esastır; daha önce yayınlanmış gelecek bir gün yalnızca yeni tablo o tarihe karar verebiliyorsa
    (tarih ve gerekirse ertesi gün tabloda hicri tarihli varsa) düşer. Tablo boşluğundaki ya da ufkun ötesindeki
    yayınlanmış günler korunur: kaynak tablonun eksikliği bir kandilin bildirimini silmemeli.

    `covered`: hicri tarihi olan gün tarihleri. Verilmezse yalnızca ufuk kuralı uygulanır (eski davranış).
    """
    # Ufuk: yeni hesabın ya da tablonun kapsadığı en ileri gün (hesap boş olsa da tablo bir aralığı kapsar).
    horizon = max([o["date"] for o in new] + sorted(covered or []), default="")
    new_keys = {(o["date"], o["day"]) for o in new}
    new_days = {o["day"] for o in new}
    kept = []
    for old in published:
        if old["date"] < today.isoformat() or (old["date"], old["day"]) in new_keys:
            continue
        beyond = old["date"] > horizon
        undecidable = covered is not None and not is_decidable(old, covered)
        # Yeni hesap aynı günü başka bir tarihte bulduysa (tarih düzeltmesi) eskisi korunmaz.
        moved = old["day"] in new_days and any(
            o["day"] == old["day"] and abs((date.fromisoformat(o["date"]) - date.fromisoformat(old["date"])).days)
            <= OVERRIDE_WINDOW_DAYS for o in new)
        if (beyond or undecidable) and not moved:
            kept.append(old)
    return sorted(new + kept, key=lambda o: (o["date"], o["day"]))


# ---------------------------------------------------------------- Diyanet'in resmi listesi

OFFICIAL_URL = "https://vakithesaplama.diyanet.gov.tr/dinigunler.php?yil={year}"
_OFFICIAL_NAMES = {
    "MİRAC KANDİLİ": "miracKandili", "BERAT KANDİLİ": "beratKandili", "RAMAZAN BAŞLANGICI": "ramazanBaslangici",
    "KADİR GECESİ": "kadirGecesi", "RAMAZAN BAYRAMI (1. GÜN)": "ramazanBayrami1",
    "RAMAZAN BAYRAMI (2. GÜN)": "ramazanBayrami2", "RAMAZAN BAYRAMI (3. GÜN)": "ramazanBayrami3",
    "KURBAN BAYRAMI (1. GÜN)": "kurbanBayrami1", "KURBAN BAYRAMI (2. GÜN)": "kurbanBayrami2",
    "KURBAN BAYRAMI (3. GÜN)": "kurbanBayrami3", "KURBAN BAYRAMI (4. GÜN)": "kurbanBayrami4",
    "HİCRİ YILBAŞI": "hicriYilbasi", "AŞURE GÜNÜ": "asureGunu", "MEVLİD KANDİLİ": "mevlidKandili",
    "ÜÇ AYLARIN BAŞLANGICI": "ucAylarBaslangici", "REGAİB KANDİLİ": "regaibKandili",
}
_TR_MONTHS = {"OCAK": 1, "ŞUBAT": 2, "MART": 3, "NİSAN": 4, "MAYIS": 5, "HAZİRAN": 6, "TEMMUZ": 7, "AĞUSTOS": 8,
              "EYLÜL": 9, "EKİM": 10, "KASIM": 11, "ARALIK": 12}


def parse_official(page: str, year: int) -> list:
    """vakithesaplama.diyanet.gov.tr dini günler tablosu -> [{"date", "day"}]. Liste yayınlanmadıysa boş.

    "AREFE" iki kez geçer; hicri aya göre ayrılır (Ramazan sonu / 9 Zilhicce). Ay başı satırları ("....") atlanır.
    Tanınmayan bir gün adı hatadır (sayfa değişmiş olabilir).
    """
    found = []
    for row in re.findall(r"<tr[^>]*>(.*?)</tr>", page, re.S):
        cells = [html.unescape(re.sub(r"<[^>]+>", "", c)).strip() for c in re.findall(r"<t[dh][^>]*>(.*?)</t[dh]>", row, re.S)]
        if len(cells) != 7 or not cells[0].isdigit():
            continue
        _h_day, h_month, _h_year, g_day, g_month_year, _weekday, name = cells
        name = " ".join(name.upper().split())
        if set(name) <= {"."}:
            continue
        month_name, _, g_year = g_month_year.replace(" ", "").partition("-")
        try:
            when = date(int(g_year), _TR_MONTHS[month_name.upper()], int(g_day))
        except (KeyError, ValueError) as e:
            raise ValueError(f"dini günler {year}: tarih okunamadı {cells}") from e
        if name == "AREFE":
            key = "ramazanBayramiArefe" if "RAMAZAN" in h_month.upper() else "kurbanBayramiArefe"
        elif name in _OFFICIAL_NAMES:
            key = _OFFICIAL_NAMES[name]
        else:
            raise ValueError(f"dini günler {year}: bilinmeyen gün adı {name!r}")
        found.append({"date": when.isoformat(), "day": key})
    if found and any(not o["date"].startswith(str(year)) for o in found):
        raise ValueError(f"dini günler {year}: başka yıla ait tarih var")
    return sorted(found, key=lambda o: (o["date"], o["day"]))


def combine_with_official(computed: list, official_by_year: dict) -> tuple:
    """Resmi listesi yayınlanmış yıllarda resmi liste esastır; diğer yıllarda tablodan çıkarılan kullanılır.

    Dönüş: (birleşik liste, farklar). Fark yayını durdurmaz; resmi tarih yayınlanır ve raporlanır.
    """
    years = {y for y, days in official_by_year.items() if days}
    result = [o for o in computed if int(o["date"][:4]) not in years]
    differences = []
    for year in sorted(years):
        official = official_by_year[year]
        result += official
        ours = {(o["date"], o["day"]) for o in computed if int(o["date"][:4]) == year}
        theirs = {(o["date"], o["day"]) for o in official}
        if ours:  # tablo bu yılı kapsıyorsa karşılaştır (kapsamadığı günler fark sayılmaz)
            lo, hi = min(o[0] for o in ours), max(o[0] for o in ours)
            differences += [f"resmi listede {d} {w}" for w, d in sorted(theirs - ours) if lo <= w <= hi]
            differences += [f"tablodan {d} {w}, resmi listede yok" for w, d in sorted(ours - theirs)]
    return sorted(result, key=lambda o: (o["date"], o["day"])), differences


def document(days: list, generated_at: str) -> dict:
    return {"schemaVersion": SCHEMA_VERSION, "generatedAt": generated_at, "source": "diyanet", "days": days}
