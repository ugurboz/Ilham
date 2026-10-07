"""Diyanet takvimini yansıtan kaynaklardan ham veri çekme ve normalize etme.

İki bağımsız kaynak kullanılır:
- PRIMARY (mtopal): ~3 aylık veri döner, yayınlanan tablo buradan gelir.
- SECONDARY (emushaf): ~1 aylık veri döner, ortak günlerde birebir (0 dk) karşılaştırma için.

Her iki kaynak da Diyanet'in eski "ezanvakti" uç noktalarıyla aynı şemayı kullanır,
bu yüzden tek bir sınıf yeterlidir. Kaynak eklemek/değiştirmek için yeni bir PrayerSource yeter.
"""
import logging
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

    def _get(self, session: requests.Session, path: str):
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
                data = resp.json()
                self.limiter.succeeded()
                return data
            except (requests.RequestException, ValueError) as e:
                last_error = e
                time.sleep(2.0 * (attempt + 1))
        raise SourceError(f"{self.name} {path}: {last_error}")

    def countries(self, session):
        return self._get(session, "/ulkeler")

    def cities(self, session, country_id: int):
        return self._get(session, f"/sehirler/{country_id}")

    def districts(self, session, city_id: int):
        return self._get(session, f"/ilceler/{city_id}")

    def times(self, session, district_id: int) -> list:
        return normalize_days(self._get(session, f"/vakitler/{district_id}"))


PRIMARY = PrayerSource("mtopal", "https://namazvakti.mtopal.dev", RateLimiter(interval=6.0))
SECONDARY = PrayerSource("emushaf", "https://ezanvakti.emushaf.net", RateLimiter(interval=1.5))


def make_session() -> requests.Session:
    session = requests.Session()
    session.headers.update({"User-Agent": "IlhamAppDataPipeline/2.0 (+https://github.com/ugurboz/Ilham)"})
    return session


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
