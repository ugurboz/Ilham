"""Tek ilçenin vakit tablosunu üretir: iki kaynaktan çek, doğrula, 0 dk çapraz kontrol, gerekirse eski veriyi taşı."""
import json
import os
from dataclasses import dataclass, field
from zoneinfo import ZoneInfo
from datetime import date, datetime, timedelta, timezone

from fetcher import PRIMARY, SECONDARY, contiguous_from
from validator import diff_days, remaining_days, validate_days

TIMETABLE_SCHEMA_VERSION = 1
# Eski veri en az bu kadar gün kapsıyorsa, taze veri alınamadığında yayında tutulur.
CARRY_FORWARD_MIN_DAYS = 7


@dataclass
class DistrictResult:
    district_id: int
    status: str  # "fresh" | "carried" | "failed"
    timetable: dict | None = None
    problems: list = field(default_factory=list)
    rewritten: list = field(default_factory=list)  # yayınlanmış geçmiş verideki değişiklikler


def turkey_today() -> date:
    """Vakit tabloları Türkiye takvimiyle; derleme makinesinin saat diliminden bağımsız "bugün"."""
    return datetime.now(ZoneInfo("Europe/Istanbul")).date()


def utc_now_iso() -> str:
    # Saniyeden küçük kısım atılır: Swift JSONDecoder .iso8601 kesirli saniyeyi okuyamaz.
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def load_previous(previous_dir: str | None, api_version: str, district_id: int) -> dict | None:
    if not previous_dir:
        return None
    path = os.path.join(previous_dir, api_version, "times", f"{district_id}.json")
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def build_district(district: dict, primary, secondary, config: dict, today: date, generated_at: str,
                   previous: dict | None) -> DistrictResult:
    """primary/secondary: kaynaktan normalize gün listesi ya da çekme hatası (Exception)."""
    district_id = district["id"]
    result = DistrictResult(district_id, "failed")

    for value in (primary, secondary):
        if isinstance(value, Exception):
            result.problems.append(str(value))
    if result.problems:
        primary = None

    if primary is not None:
        # Geçmiş günler atılır; resmi sayfadaki aylık ve yıllık tablo arasındaki boşluktan sonrası yayınlanmaz.
        # Derleme gece yarısını aşabilir: kaynak sayfası bugün ya da yarından başlayabilir.
        start = today if any(d["date"] == today.isoformat() for d in primary) else today + timedelta(days=1)
        primary = contiguous_from(primary, start.isoformat())
        # Gece yarısından imsaka kadar "şu anki vakit" dünün yatsısıdır; kaynak sayfası bugünden başladığı için
        # dün, önceki yayından (doğrulanmış) alınıp başa eklenir. Uygulama ilerleme çubuğunu bununla çizer.
        yesterday = (start - timedelta(days=1)).isoformat()
        carried = next((d for d in (previous or {}).get("days", []) if d.get("date") == yesterday), None)
        if primary and carried:
            primary = [carried] + primary
        result.problems += validate_days(primary, today, config["minDaysAhead"], config["maxDailyShiftMinutes"])
        common, diffs = diff_days(primary, secondary)
        if common < config["minCommonDaysWithSecondary"]:
            result.problems.append(f"ikincil kaynakla yalnızca {common} ortak gün")
        result.problems += [f"kaynak uyuşmazlığı {d}" for d in diffs]

    if primary is not None and not result.problems:
        if previous:
            # Hicri tarih değişikliği vakit "geçmiş değişikliği" sayılmaz; dini günler kontrolü ayrıca izler.
            _, result.rewritten = diff_days(primary, previous.get("days", []), include_hijri=False)
        result.status = "fresh"
        result.timetable = {
            "schemaVersion": TIMETABLE_SCHEMA_VERSION,
            "districtId": district_id,
            "districtName": district["name"],
            "cityId": district["cityId"],
            "cityName": district["city"],
            "countryId": district["countryId"],
            "source": f"{PRIMARY.name}+{SECONDARY.name}",
            "generatedAt": generated_at,
            "days": primary,
        }
        return result

    # Taze veri yok: daha önce doğrulanıp yayınlanmış veri hâlâ yeterliyse onu koru.
    if previous and remaining_days(previous.get("days", []), today) >= CARRY_FORWARD_MIN_DAYS:
        result.status = "carried"
        result.timetable = previous
    return result
