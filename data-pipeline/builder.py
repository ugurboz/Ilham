"""Tek ilçenin vakit tablosunu üretir: birincil (veya yedek) kaynağı doğrula, örnek ilçelerde 0 dk çapraz kontrol,
gerekirse eski veriyi taşı."""
import json
import os
from dataclasses import dataclass, field
from zoneinfo import ZoneInfo
from datetime import date, datetime, timedelta, timezone

from fetcher import contiguous_from
from validator import diff_days, remaining_days, validate_days

TIMETABLE_SCHEMA_VERSION = 1
# Eski veri en az bu kadar gün kapsıyorsa, taze veri alınamadığında yayında tutulur.
# Taze veri alınamayan ilçenin son doğrulanmış tablosu, en az bir gelecek günü kaldıkça yayında kalır: kullanıcı 404
# yerine kalan vakitleri görür, uygulama "vakitler N gün sonra bitiyor" uyarısını gösterir. Rapor uyarı verir.
CARRY_FORWARD_MIN_DAYS = 1


@dataclass
class DistrictResult:
    district_id: int
    status: str  # "fresh" | "carried" | "failed"
    timetable: dict | None = None
    problems: list = field(default_factory=list)
    rewritten: list = field(default_factory=list)  # yayınlanmış geçmiş verideki değişiklikler
    checked: bool = False      # örnek kontrol kaynağıyla karşılaştırıldı mı
    mismatched: bool = False   # karşılaştırmada fark çıktı mı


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
                   previous: dict | None, source_label: str = "diyanet") -> DistrictResult:
    """primary: kaynaktan normalize gün listesi ya da çekme hatası (Exception).

    secondary: örnek kontrol kaynağının verisi; bu ilçe örneğe girmediyse `None`. Kontrol kaynağına
    ulaşılamaması (Exception) ilçeyi düşürmez, yalnızca karşılaştırma yapılmaz.
    """
    district_id = district["id"]
    result = DistrictResult(district_id, "failed")

    if isinstance(primary, Exception):
        result.problems.append(str(primary))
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
        if isinstance(secondary, list):
            result.checked = True
            common, diffs = diff_days(primary, secondary)
            if common < config["minCommonDaysWithSecondary"]:
                result.problems.append(f"kontrol kaynağıyla yalnızca {common} ortak gün")
                result.mismatched = True
            if diffs:
                result.mismatched = True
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
            "source": source_label,
            "generatedAt": generated_at,
            "days": primary,
        }
        return result

    # Taze veri yok: daha önce doğrulanıp yayınlanmış veri hâlâ yeterliyse onu koru.
    if previous and remaining_days(previous.get("days", []), today) >= CARRY_FORWARD_MIN_DAYS:
        result.status = "carried"
        result.timetable = previous
    return result
