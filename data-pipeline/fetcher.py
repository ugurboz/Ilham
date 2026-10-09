"""Diyanet takviminden ham veri çekme ve normalize etme.

İki bağımsız kaynak kullanılır:
- PRIMARY (Diyanet, namazvakitleri.diyanet.gov.tr): resmi sayfa. Tek istekte bugünden itibaren ~31 gün
  ve Diyanet'in yayımladığı yıllık tablo gelir; yayınlanan tablo buradan, bugünden başlayan kesintisiz kısımdır.
- SECONDARY (emushaf, Diyanet'in eski ezanvakti uç noktasının yansısı): ~1 aylık veri; ortak günlerde
  birebir (0 dk) karşılaştırma için.

mtopal yansısı da aynı şemayı sunar ama saatlik kotası tam derlemeye yetmiyor (ölçüm: 6 sn aralıkla bile 429);
yedek olarak tanımlı kalır.
"""
import html
import logging
import re
import time
from dataclasses import dataclass
from datetime import datetime

import requests

PRAYERS = ["imsak", "gunes", "ogle", "ikindi", "aksam", "yatsi"]
_RAW_KEYS = {"imsak": "Imsak", "gunes": "Gunes", "ogle": "Ogle", "ikindi": "Ikindi", "aksam": "Aksam", "yatsi": "Yatsi"}


class SourceError(Exception):
    pass


class RateLimiter:
    """Kaynak başına istek aralığı. 429 gelince bekler ve aralığı kalıcı olarak açar.

    Kaynaklar limitlerini belgelemiyor (ölçümde mtopal ~5, emushaf ~40 ardışık istekten sonra 429),
    bu yüzden sabit bir hız yerine geri basınca uyum sağlanır.
    """

    # Bu kadar ardışık başarılı istekten sonra aralık başlangıç değerine doğru kısalır.
    RECOVER_AFTER = 25

    def __init__(self, interval: float, max_interval: float = 20.0, sleep=time.sleep, clock=time.monotonic):
        self.base_interval = interval
        self.interval = interval
        self.max_interval = max_interval
        self._successes = 0
        self._sleep = sleep
        self._clock = clock
        self._next_at = 0.0

    def wait(self):
        delay = self._next_at - self._clock()
        if delay > 0:
            self._sleep(delay)
        self._next_at = self._clock() + self.interval

    def succeeded(self):
        self._successes += 1
        if self._successes >= self.RECOVER_AFTER and self.interval > self.base_interval:
            self.interval = max(self.base_interval, self.interval / 1.25)
            self._successes = 0

    def throttled(self, attempt: int, retry_after: str | None):
        self._successes = 0
        self.interval = min(self.max_interval, self.interval * 1.5)
        try:
            pause = float(retry_after) if retry_after else 0.0
        except ValueError:
            pause = 0.0
        self._sleep(max(pause, min(300.0, 30.0 * 2 ** attempt)))


@dataclass
class PrayerSource:
    name: str
    base_url: str
    limiter: RateLimiter
    timeout: float = 15.0
    retries: int = 6

    def _request(self, session: requests.Session, path: str) -> requests.Response:
        last_error = None
        for attempt in range(self.retries):
            self.limiter.wait()
            try:
                resp = session.get(f"{self.base_url}{path}", timeout=self.timeout)
                if resp.status_code == 429:
                    last_error = "429 Too Many Requests"
                    logging.warning("%s 429, bekleniyor (aralık %.1fs)", self.name, self.limiter.interval)
                    self.limiter.throttled(attempt, resp.headers.get("Retry-After"))
                    continue
                resp.raise_for_status()
                self.limiter.succeeded()
                return resp
            except requests.RequestException as e:
                last_error = e
                time.sleep(2.0 * (attempt + 1))
        raise SourceError(f"{self.name} {path}: {last_error}")

    def _get(self, session: requests.Session, path: str):
        try:
            return self._request(session, path).json()
        except ValueError as e:
            raise SourceError(f"{self.name} {path}: geçersiz JSON ({e})") from e

    def countries(self, session):
        return self._get(session, "/ulkeler")

    def cities(self, session, country_id: int):
        return self._get(session, f"/sehirler/{country_id}")

    def districts(self, session, city_id: int):
        return self._get(session, f"/ilceler/{city_id}")

    def times(self, session, district_id: int) -> list:
        return normalize_days(self._get(session, f"/vakitler/{district_id}"))


@dataclass
class DiyanetSource(PrayerSource):
    """Resmi sayfa: /tr-TR/<ilçe id> → haftalık, aylık ve yıllık HTML tabloları.

    Sayfa UTC ofseti vermez; şimdilik yalnızca Türkiye (sabit UTC+3) desteklenir. Yurtdışı ilçeler için
    `utc_offset_minutes` ülkeye göre verilmeli ya da ofset taşıyan yansı kaynak kullanılmalıdır.
    """
    utc_offset_minutes: int = 180

    def times(self, session, district_id: int) -> list:
        return parse_diyanet_html(self._request(session, f"/tr-TR/{district_id}").text, self.utc_offset_minutes)


# ---------------------------------------------------------------- kaynak kaydı
#
# Yeni bir vakit kaynağı eklemek:
#   1. Kaynak emushaf/mtopal ile aynı şemayı (/ulkeler, /sehirler, /ilceler, /vakitler) sunuyorsa yalnızca
#      aşağıya bir `PrayerSource("ad", "https://...", RateLimiter(interval=...))` satırı ekleyin.
#      Farklı bir biçimse `PrayerSource`'tan türetip `times(session, district_id)` metodunu yazın; dönüş değeri
#      `normalize_days` çıktısıyla aynı biçimde gün listesi olmalıdır (bkz. DiyanetSource).
#   2. `register(...)` ile kaydedin.
#   3. config.json → "sources" içinde kullanın: "primary", "fallbacks" (birincil başarısız olunca sırayla denenir)
#      veya "check" (örnek ilçelerde 0 dk karşılaştırma).
# Kaynağın ilçe numaraları Diyanet ilçe numaralarıyla aynı olmalıdır; farklıysa `times` içinde eşleyin.

SOURCES: dict[str, PrayerSource] = {}


def register(source: PrayerSource) -> PrayerSource:
    if source.name in SOURCES:
        raise ValueError(f"kaynak zaten kayıtlı: {source.name}")
    SOURCES[source.name] = source
    return source


def get_source(name: str) -> PrayerSource:
    try:
        return SOURCES[name]
    except KeyError:
        raise SourceError(f"bilinmeyen kaynak: {name} (kayıtlı: {', '.join(sorted(SOURCES))})") from None


PRIMARY = register(DiyanetSource("diyanet", "https://namazvakitleri.diyanet.gov.tr", RateLimiter(interval=1.5)))
SECONDARY = register(PrayerSource("emushaf", "https://ezanvakti.emushaf.net", RateLimiter(interval=1.5)))
MTOPAL = register(PrayerSource("mtopal", "https://namazvakti.mtopal.dev", RateLimiter(interval=6.0)))
# AwqatSalah (resmi Diyanet API'si): kimlik bilgisi ve ilçe eşlemesi gelince burada kaydedilecek.
# Kota dar (servis başına günde ~10 istek); "fallbacks" veya "check" içinde az sayıda ilçe için kullanılmalı.

_TR_MONTHS = {"ocak": 1, "şubat": 2, "mart": 3, "nisan": 4, "mayıs": 5, "haziran": 6, "temmuz": 7,
              "ağustos": 8, "eylül": 9, "ekim": 10, "kasım": 11, "aralık": 12}
# Diyanet sayfasındaki yazımla (ASCII "u", şapkasız).
_HIJRI_MONTHS = {"muharrem": 1, "safer": 2, "rebiulevvel": 3, "rebiulahir": 4, "cemaziyelevvel": 5,
                 "cemaziyelahir": 6, "recep": 7, "şaban": 8, "ramazan": 9, "şevval": 10, "zilkade": 11, "zilhicce": 12}
_ROW = re.compile(r"<tr>\s*(.*?)</tr>", re.S)
_CELL = re.compile(r"<td[^>]*>(.*?)</td>", re.S)
_TIME = re.compile(r"^\d{2}:\d{2}$")


def parse_diyanet_html(page: str, utc_offset_minutes: int) -> list:
    """Sayfadaki tüm vakit tablolarını (haftalık/aylık/yıllık) birleştirir; aynı gün farklıysa hata verir."""
    by_date = {}
    for table in re.findall(r'<table class="table vakit-table".*?</table>', page, re.S):
        for row in _ROW.findall(table):
            cells = [html.unescape(re.sub(r"<[^>]+>", "", c)).strip() for c in _CELL.findall(row)]
            if len(cells) != 8:
                continue
            day_text, hijri_text, *times = cells
            parts = day_text.split()
            try:
                day, month, year = int(parts[0]), _TR_MONTHS[parts[1].lower()], int(parts[2])
            except (IndexError, KeyError, ValueError) as e:
                raise SourceError(f"diyanet: tarih okunamadı '{day_text}'") from e
            if not all(_TIME.match(t) for t in times):
                raise SourceError(f"diyanet: saat okunamadı {times}")
            record = {"date": f"{year:04d}-{month:02d}-{day:02d}", "utcOffsetMinutes": utc_offset_minutes}
            record.update(zip(PRAYERS, times))
            record["hijri"] = parse_diyanet_hijri(hijri_text)
            existing = by_date.get(record["date"])
            if existing is not None and existing != record:
                raise SourceError(f"diyanet: {record['date']} tablolarda çelişkili")
            by_date[record["date"]] = record
    if not by_date:
        raise SourceError("diyanet: sayfada vakit tablosu bulunamadı")
    return [by_date[d] for d in sorted(by_date)]


def parse_diyanet_hijri(text: str) -> str:
    """"28 Rebiulahir 1448" -> "1448-04-28" (Diyanet'in ilan ettiği hicri tarih; hesaplanmaz)."""
    parts = text.split()
    try:
        day, month, year = int(parts[0]), _HIJRI_MONTHS[parts[1].lower()], int(parts[2])
    except (IndexError, KeyError, ValueError) as e:
        raise SourceError(f"diyanet: hicri tarih okunamadı '{text}'") from e
    return f"{year:04d}-{month:02d}-{day:02d}"


def contiguous_from(days: list, start_iso: str) -> list:
    """`start_iso` gününden başlayan kesintisiz gün dizisi (resmi sayfadaki aylık ve yıllık tablo arasında boşluk olabilir)."""
    from datetime import date, timedelta
    by_date = {d["date"]: d for d in days}
    result = []
    current = date.fromisoformat(start_iso)
    while current.isoformat() in by_date:
        result.append(by_date[current.isoformat()])
        current += timedelta(days=1)
    return result


def make_session() -> requests.Session:
    session = requests.Session()
    session.headers.update({"User-Agent": "IlhamAppDataPipeline/2.0 (+https://github.com/ugurboz/Ilham)"})
    return session


def _mirror_hijri(item: dict) -> str | None:
    """Yansı kaynaklarda hicri tarih: "23.4.1448" (emushaf) ya da "27 Rebiulahir 1448" (mtopal).

    Okunamazsa `None`: hicri tarih isteğe bağlıdır, vakit kaydını düşürmez.
    """
    for key in ("HicriTarihKisa", "HicriTarihUzun"):
        value = str(item.get(key) or "").strip()
        if not value:
            continue
        try:
            if "." in value:
                h_day, h_month, h_year = (int(x) for x in value.split("."))
                if 1 <= h_month <= 12 and 1 <= h_day <= 30:
                    return f"{h_year:04d}-{h_month:02d}-{h_day:02d}"
            else:
                return parse_diyanet_hijri(value)
        except (ValueError, SourceError):
            continue
    return None


def normalize_days(raw: list) -> list:
    """Ham kaynak kayıtlarını uygulamanın gün formatına çevirir, tarihe göre sıralar.

    Çıktı: {"date": "yyyy-MM-dd", "utcOffsetMinutes": int, "imsak": "HH:mm", ...}
    utcOffsetMinutes kaynaktaki GreenwichOrtalamaZamani'ndan gelir; yurtdışı ve yaz saati
    geçişleri gün bazında doğru kalsın diye saat dilimi adı yerine o günün ofseti tutulur.
    """
    if not isinstance(raw, list):
        raise SourceError("vakit yanıtı liste değil")
    days = []
    for item in raw:
        try:
            date = datetime.strptime(item["MiladiTarihKisa"], "%d.%m.%Y").strftime("%Y-%m-%d")
            offset = round(float(item["GreenwichOrtalamaZamani"]) * 60)
            day = {"date": date, "utcOffsetMinutes": offset}
            for p in PRAYERS:
                day[p] = str(item[_RAW_KEYS[p]]).strip()
            hijri = _mirror_hijri(item)
            if hijri:
                day["hijri"] = hijri
        except (KeyError, TypeError, ValueError) as e:
            raise SourceError(f"bozuk vakit kaydı: {e}") from e
        days.append(day)
    days.sort(key=lambda d: d["date"])
    return days


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO)
    s = make_session()
    for src in (PRIMARY, SECONDARY):
        days = src.times(s, 9541)
        print(src.name, len(days), days[0])
