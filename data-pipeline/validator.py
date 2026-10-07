"""Vakit tablosu doğrulama kuralları. Hepsi saf fonksiyon; hata listesi döner (boş = geçerli)."""
from datetime import date, timedelta

from fetcher import PRAYERS


def _minutes(hhmm: str) -> int:
    h, m = hhmm.split(":")
    if len(h) != 2 or len(m) != 2:
        raise ValueError(hhmm)
    h, m = int(h), int(m)
    if not (0 <= h <= 23 and 0 <= m <= 59):
        raise ValueError(hhmm)
    return h * 60 + m


def _utc_minutes(day: dict, prayer: str) -> int:
    """Vaktin, günün UTC gece yarısına göre dakikası. Yatsı gece yarısını geçtiyse ertesi güne sayılır."""
    local = _minutes(day[prayer])
    if prayer == "yatsi" and local < _minutes(day["aksam"]):
        local += 24 * 60
    return local - day["utcOffsetMinutes"]


def validate_days(days: list, today: date, min_days_ahead: int, max_daily_shift: int) -> list:
    errors = []
    if not days:
        return ["gün listesi boş"]

    prev_date = None
    prev_day = None
    for day in days:
        d = day.get("date", "?")
        try:
            current = date.fromisoformat(d)
            offset = day["utcOffsetMinutes"]
            if not isinstance(offset, int) or not -720 <= offset <= 840:
                errors.append(f"{d}: geçersiz utc ofseti {offset}")
                continue
            t = {p: _minutes(day[p]) for p in PRAYERS}
        except (KeyError, ValueError, TypeError) as e:
            errors.append(f"{d}: okunamadı ({e})")
            continue

        if prev_date is not None and current != prev_date + timedelta(days=1):
            errors.append(f"{d}: tarih boşluğu/tekrarı (önceki {prev_date})")

        # imsak < güneş < öğle < ikindi < akşam; yatsı akşamdan sonra ya da gece yarısını geçip imsaktan önce.
        if not (t["imsak"] < t["gunes"] < t["ogle"] < t["ikindi"] < t["aksam"]):
            errors.append(f"{d}: vakit sırası bozuk")
        elif not (t["yatsi"] > t["aksam"] or t["yatsi"] < t["imsak"]):
            errors.append(f"{d}: yatsı akşamla imsak arasında değil")

        if prev_day is not None and not errors:
            for p in PRAYERS:
                shift = abs(_utc_minutes(day, p) - _utc_minutes(prev_day, p))
                if shift > max_daily_shift:
                    errors.append(f"{d}: {p} bir günde {shift} dk kaydı")

        prev_date, prev_day = current, day

    if not errors:
        first, last = date.fromisoformat(days[0]["date"]), date.fromisoformat(days[-1]["date"])
        if first > today + timedelta(days=1):
            errors.append(f"bugünü kapsamıyor (ilk gün {first})")
        if last < today + timedelta(days=min_days_ahead):
            errors.append(f"yetersiz ufuk: son gün {last}, en az {min_days_ahead} gün ileri gerekli")
    return errors


def diff_days(a: list, b: list) -> tuple:
    """Ortak tarihlerde vakit/ofset farkları. 0 dk kuralı: herhangi bir fark = uyuşmazlık.

    Dönüş: (ortak gün sayısı, fark listesi)
    """
    by_date = {d["date"]: d for d in b}
    common = 0
    diffs = []
    for day in a:
        other = by_date.get(day["date"])
        if other is None:
            continue
        common += 1
        for key in ["utcOffsetMinutes", *PRAYERS]:
            if day.get(key) != other.get(key):
                diffs.append(f"{day['date']} {key}: {day.get(key)} != {other.get(key)}")
    return common, diffs


def remaining_days(days: list, today: date) -> int:
    """Tablonun bugünden itibaren kaç gün daha kapsadığı (eski veriyi taşımak için)."""
    if not days:
        return 0
    return (date.fromisoformat(days[-1]["date"]) - today).days
