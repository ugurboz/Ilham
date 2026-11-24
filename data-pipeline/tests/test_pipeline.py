import copy
import os
import sys
from datetime import date, timedelta

import json

import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from builder import build_district  # noqa: E402
from fetcher import RateLimiter, SourceError, normalize_days  # noqa: E402
from validator import diff_days, validate_days  # noqa: E402

TODAY = date(2026, 10, 7)
CONFIG = {"minDaysAhead": 30, "minCommonDaysWithSecondary": 7, "maxDailyShiftMinutes": 30}
DISTRICT = {"id": 9541, "name": "İSTANBUL", "cityId": 539, "city": "İSTANBUL", "countryId": 2}


def make_days(n=60, start=TODAY, offset=180):
    return [
        {"date": (start + timedelta(days=i)).isoformat(), "utcOffsetMinutes": offset,
         "imsak": "05:40", "gunes": "07:03", "ogle": "12:58", "ikindi": "16:06", "aksam": "18:42", "yatsi": "20:00"}
        for i in range(n)
    ]


def test_normalize_raw_record():
    raw = [{"MiladiTarihKisa": "07.10.2026", "GreenwichOrtalamaZamani": 3.5, "Imsak": "05:35", "Gunes": "07:00",
            "Ogle": "12:57", "Ikindi": "16:09", "Aksam": "18:45", "Yatsi": "20:04"}]
    assert normalize_days(raw)[0] == {"date": "2026-10-07", "utcOffsetMinutes": 210, "imsak": "05:35", "gunes": "07:00",
                                      "ogle": "12:57", "ikindi": "16:09", "aksam": "18:45", "yatsi": "20:04"}


def test_normalize_rejects_broken_record():
    with pytest.raises(SourceError):
        normalize_days([{"MiladiTarihKisa": "07.10.2026"}])


def test_valid_table_passes():
    assert validate_days(make_days(), TODAY, 30, 30) == []


def test_wrong_order_fails():
    days = make_days()
    days[3]["ogle"] = "07:00"
    assert any("sırası" in e for e in validate_days(days, TODAY, 30, 30))


def test_yatsi_after_midnight_is_allowed():
    days = make_days()
    for d in days:
        d["yatsi"] = "00:30"
    assert validate_days(days, TODAY, 30, 30) == []


def test_date_gap_fails():
    days = make_days()
    del days[10]
    assert any("boşluğu" in e for e in validate_days(days, TODAY, 30, 30))


def test_short_horizon_fails():
    assert any("ufuk" in e for e in validate_days(make_days(n=10), TODAY, 30, 30))


def test_sudden_jump_fails():
    days = make_days()
    days[5]["imsak"] = "04:40"
    assert any("kaydı" in e for e in validate_days(days, TODAY, 30, 30))


def test_dst_change_is_not_a_jump():
    # Yaz saatinden çıkış: yerel saat 1 saat geri, ofset 60 dk azalır; UTC'de vakit aynı kalır.
    days = make_days(offset=120)
    for d in days[20:]:
        d["utcOffsetMinutes"] = 60
        for p, t in (("imsak", "04:40"), ("gunes", "06:03"), ("ogle", "11:58"),
                     ("ikindi", "15:06"), ("aksam", "17:42"), ("yatsi", "19:00")):
            d[p] = t
    assert validate_days(days, TODAY, 30, 30) == []


def test_diff_detects_single_minute():
    a = make_days(10)
    b = copy.deepcopy(a)
    b[4]["aksam"] = "18:43"
    common, diffs = diff_days(a, b)
    assert common == 10 and len(diffs) == 1


def build(primary, secondary=None, previous=None):
    secondary = make_days(30) if secondary is None else secondary
    return build_district(DISTRICT, primary, secondary, CONFIG, TODAY, "2026-10-07T00:00:00Z", previous)


def test_fresh_when_sources_agree():
    r = build(make_days())
    assert r.status == "fresh" and r.timetable["days"][0]["date"] == "2026-10-07"


def test_source_mismatch_blocks_fresh_data():
    secondary = make_days(30)
    secondary[2]["imsak"] = "05:41"
    r = build(make_days(), secondary)
    assert r.status == "failed" and any("uyuşmazlığı" in p for p in r.problems)


def test_mismatch_carries_previous_verified_data():
    secondary = make_days(30)
    secondary[2]["imsak"] = "05:41"
    previous = {"days": make_days(20)}
    r = build(make_days(), secondary, previous)
    assert r.status == "carried" and r.timetable is previous


def test_fetch_error_without_previous_fails():
    assert build(SourceError("ağ")).status == "failed"


def test_previous_without_future_days_is_not_carried():
    # B-05 sonrası: gelecek günü kalmayan eski tablo taşınmaz (az günlük tablo taşınır, ayrı testte).
    past = make_days(3, start=TODAY - timedelta(days=10))
    assert build(SourceError("ağ"), previous={"days": past}).status == "failed"


def test_rewritten_history_is_reported():
    previous = {"days": make_days(20)}
    previous["days"][1]["yatsi"] = "20:05"
    r = build(make_days(), previous=previous)
    assert r.status == "fresh" and len(r.rewritten) == 1


def test_rate_limiter_backs_off_and_widens_interval():
    sleeps = []
    limiter = RateLimiter(interval=2.0, sleep=sleeps.append, clock=lambda: 0.0)
    limiter.throttled(attempt=1, retry_after=None)
    assert sleeps == [60.0] and limiter.interval == 3.0
    limiter.throttled(attempt=0, retry_after="90")
    assert sleeps[-1] == 90.0


def test_rate_limiter_recovers_after_successes():
    limiter = RateLimiter(interval=2.0, sleep=lambda _: None, clock=lambda: 0.0)
    limiter.throttled(attempt=0, retry_after=None)
    assert limiter.interval == 3.0
    for _ in range(RateLimiter.RECOVER_AFTER * 3):
        limiter.succeeded()
    assert limiter.interval == 2.0


DIYANET_SAMPLE = """
<table class="table vakit-table"><caption>Aylık</caption><thead><tr><th>Miladi Tarih</th></tr></thead><tbody>
<tr> <td>07 Ekim 2026 &#199;arşamba</td> <td>26 Rebiulahir 1448</td> <td>05:35</td> <td>07:00</td>
<td>12:57</td> <td>16:09</td> <td>18:45</td> <td>20:04</td> </tr>
<tr> <td>08 Ekim 2026 Perşembe</td> <td>27 Rebiulahir 1448</td> <td>05:36</td> <td>07:01</td>
<td>12:57</td> <td>16:08</td> <td>18:43</td> <td>20:02</td> </tr>
</tbody></table>
<table class="table vakit-table" id="yourTable"><tbody>
<tr> <td>01 Ocak 2027 Cuma</td> <td>23 Recep 1448</td> <td>06:50</td> <td>08:22</td>
<td>13:12</td> <td>15:39</td> <td>17:52</td> <td>19:18</td> </tr>
</tbody></table>
"""


def test_parse_diyanet_html_merges_tables():
    from fetcher import parse_diyanet_html
    days = parse_diyanet_html(DIYANET_SAMPLE, 180)
    assert [d["date"] for d in days] == ["2026-10-07", "2026-10-08", "2027-01-01"]
    assert days[0] == {"date": "2026-10-07", "utcOffsetMinutes": 180, "imsak": "05:35", "gunes": "07:00",
                       "ogle": "12:57", "ikindi": "16:09", "aksam": "18:45", "yatsi": "20:04", "hijri": "1448-04-26"}


def test_parse_diyanet_rejects_conflicting_duplicate():
    from fetcher import parse_diyanet_html
    conflicting = DIYANET_SAMPLE + DIYANET_SAMPLE.replace("05:35", "05:34")
    with pytest.raises(SourceError):
        parse_diyanet_html(conflicting, 180)


def test_parse_diyanet_empty_page_fails():
    from fetcher import parse_diyanet_html
    with pytest.raises(SourceError):
        parse_diyanet_html("<html>bakım</html>", 180)


def test_contiguous_from_stops_at_gap_and_skips_past():
    from fetcher import contiguous_from, parse_diyanet_html
    days = parse_diyanet_html(DIYANET_SAMPLE, 180)
    assert [d["date"] for d in contiguous_from(days, "2026-10-08")] == ["2026-10-08"]
    assert contiguous_from(days, "2026-10-09") == []


def test_build_survives_midnight_rollover():
    # Derleme 7 Ekim'de başladı, sayfa gece yarısından sonra çekildi ve 8 Ekim'den başlıyor.
    tomorrow = TODAY + timedelta(days=1)
    r = build(make_days(start=tomorrow), make_days(30, start=tomorrow))
    assert r.status == "fresh" and r.timetable["days"][0]["date"] == tomorrow.isoformat()


def test_table_starting_two_days_late_fails():
    late = TODAY + timedelta(days=2)
    assert build(make_days(start=late), make_days(30, start=late)).status == "failed"


# ---------------------------------------------------------------- hicri tarih

def test_parse_diyanet_hijri():
    import fetcher
    assert fetcher.parse_diyanet_hijri("28 Rebiulahir 1448") == "1448-04-28"
    assert fetcher.parse_diyanet_hijri("3 Şaban 1449") == "1449-08-03"
    with pytest.raises(SourceError):
        fetcher.parse_diyanet_hijri("28 Yokay 1448")


def test_normalize_reads_hijri_from_mirror():
    raw = [{"MiladiTarihKisa": "04.10.2026", "HicriTarihKisa": "23.4.1448", "GreenwichOrtalamaZamani": 3.0,
            "Imsak": "05:35", "Gunes": "07:00", "Ogle": "12:57", "Ikindi": "16:09", "Aksam": "18:45", "Yatsi": "20:04"}]
    assert normalize_days(raw)[0]["hijri"] == "1448-04-23"


def with_hijri(days, start=(1448, 4, 28), month_length=29):
    year, month, dom = start
    for d in days:
        d["hijri"] = f"{year:04d}-{month:02d}-{dom:02d}"
        dom += 1
        if dom > month_length:
            dom, month = 1, month + 1
            if month > 12:
                month, year = 1, year + 1
    return days


def test_hijri_month_rollover_is_valid():
    assert validate_days(with_hijri(make_days(40)), TODAY, 30, 30) == []
    assert validate_days(with_hijri(make_days(40), start=(1447, 12, 20), month_length=30), TODAY, 30, 30) == []


def test_hijri_jump_fails():
    days = with_hijri(make_days(40))
    days[5]["hijri"] = "1448-05-20"
    assert any("hicri" in e for e in validate_days(days, TODAY, 30, 30))


def test_hijri_difference_with_check_source_is_a_mismatch():
    from validator import diff_days
    a, b = with_hijri(make_days(10)), with_hijri(make_days(10))
    b[3]["hijri"] = "1448-05-03"
    assert diff_days(a, b)[1]


def test_mirror_hijri_formats_and_unreadable_is_skipped():
    base = {"MiladiTarihKisa": "09.10.2026", "GreenwichOrtalamaZamani": 3.0, "Imsak": "05:37", "Gunes": "07:02",
            "Ogle": "12:57", "Ikindi": "16:07", "Aksam": "18:41", "Yatsi": "20:00"}
    assert normalize_days([dict(base, HicriTarihKisa="28.4.1448")])[0]["hijri"] == "1448-04-28"
    assert normalize_days([dict(base, HicriTarihKisa="28 Rebiulahir 1448")])[0]["hijri"] == "1448-04-28"
    assert "hijri" not in normalize_days([dict(base, HicriTarihKisa="bozuk")])[0]


def test_yesterday_is_carried_from_previous_publication():
    previous = {"days": make_days(5, start=TODAY - timedelta(days=2))}
    r = build_district(DISTRICT, make_days(), make_days(30), CONFIG, TODAY, "2026-10-07T00:00:00Z", previous)
    assert r.status == "fresh"
    assert r.timetable["days"][0]["date"] == (TODAY - timedelta(days=1)).isoformat()
    assert r.timetable["days"][1]["date"] == TODAY.isoformat()
    # Önceki yayın yoksa tablo bugünden başlar.
    r = build_district(DISTRICT, make_days(), make_days(30), CONFIG, TODAY, "2026-10-07T00:00:00Z", None)
    assert r.timetable["days"][0]["date"] == TODAY.isoformat()
# ---------------------------------------------------------------- kaynak yapılandırması

def test_district_without_check_sample_is_published():
    r = build_district(DISTRICT, make_days(), None, CONFIG, TODAY, "2026-10-07T00:00:00Z", None, "diyanet")
    assert r.status == "fresh" and not r.checked
    assert r.timetable["source"] == "diyanet"


def test_unreachable_check_source_does_not_fail_district():
    r = build_district(DISTRICT, make_days(), Exception("emushaf 429"), CONFIG, TODAY, "2026-10-07T00:00:00Z", None)
    assert r.status == "fresh" and not r.checked


def test_check_mismatch_marks_district():
    secondary = make_days(30)
    secondary[2]["imsak"] = "05:41"
    r = build_district(DISTRICT, make_days(), secondary, CONFIG, TODAY, "2026-10-07T00:00:00Z", None)
    assert r.checked and r.mismatched and r.status == "failed"


def test_check_sample_is_stable_weekly_and_includes_default():
    import builder_all
    districts = [{"id": i} for i in range(1, 501)]
    a = builder_all.check_sample(districts, 40, 7, TODAY)
    assert a == builder_all.check_sample(districts, 40, 7, TODAY)
    assert 7 in a and len(a) in (40, 41)
    assert builder_all.check_sample(districts, None, 7, TODAY) == {d["id"] for d in districts}


def test_check_sample_size_zero_is_only_default_every_week():
    # full_build testleri bu davranışa dayanır; haftaya göre değişirse yayın rastgele kilitlenir (B-01).
    import builder_all
    districts = [{"id": i} for i in (9541, 2, 3)]
    for offset in range(0, 371, 7):
        day = TODAY + timedelta(days=offset)
        assert builder_all.check_sample(districts, 0, 9541, day) == {9541}


def test_sources_are_registered_and_unknown_is_rejected():
    import fetcher
    assert {"diyanet", "emushaf", "mtopal"} <= set(fetcher.SOURCES)
    with pytest.raises(fetcher.SourceError, match="bilinmeyen kaynak"):
        fetcher.get_source("yok")


def test_full_build_falls_back_to_next_source(tmp_path, monkeypatch):
    import builder_all
    import fetcher

    class Fake:
        def __init__(self, name, failing=()):
            self.name, self.failing, self.calls = name, set(failing), []

        def times(self, session, district_id):
            self.calls.append(district_id)
            if district_id in self.failing:
                raise SourceError(f"{self.name} çöktü")
            return make_days(40, start=builder_all.turkey_today())

    districts = [dict(DISTRICT, id=i) for i in (9541, 2, 3)]
    primary, backup, check = Fake("p", failing={2}), Fake("b"), Fake("c")
    monkeypatch.setattr(fetcher, "SOURCES", {s.name: s for s in (primary, backup, check)})
    monkeypatch.setattr(builder_all, "fetch_catalog", lambda *a: {"countries": [], "districts": list(districts)})
    config = {"apiVersion": "v1", "defaultDistrictId": 9541, "killSwitch": {"enabled": False, "message": None},
              "sources": {"catalog": "p", "primary": "p", "fallbacks": ["b"],
                          "check": {"source": "c", "sampleSize": 0, "maxMismatchRatio": 0.1}},
              "minDaysAhead": 28, "minCoverageDaysAlert": 15, "minCommonDaysWithSecondary": 7,
              "maxDailyShiftMinutes": 30, "maxFailedDistrictRatio": 0.5, "maxRewrittenDistrictRatio": 0.5}
    report = tmp_path / "report.md"
    assert builder_all.full_build(config, str(tmp_path / "out"), None, str(report), None) == 0
    assert backup.calls == [2]                     # yalnızca birincilde düşen ilçe yedekten istendi
    assert check.calls == [9541]                   # örnek: varsayılan ilçe hep kontrol edilir
    published = json.loads((tmp_path / "out" / "v1" / "times" / "2.json").read_text())
    assert published["source"] == "b"
    assert "yedekten alındı" in (tmp_path / "alerts.md").read_text()


def test_catalog_falls_back_to_bundled_seed(monkeypatch):
    import builder_all

    def blocked(*a):
        raise SourceError("emushaf /ulkeler: 403 Client Error: Forbidden")
    monkeypatch.setattr(builder_all, "fetch_catalog_from_source", blocked)
    catalog = builder_all.fetch_catalog(None, {"countries": [{"id": 2, "isoCode": "TR"}]}, None)
    assert any(d["id"] == 9541 for d in catalog["districts"])
    assert len(catalog["districts"]) > 800 and catalog["countries"][0]["id"] == 2


# --- Kapsamlı kill-switch (K6) ---

def test_kill_switch_passes_plain_and_scoped_values():
    import builder_all
    assert builder_all.kill_switch({"killSwitch": {"enabled": False, "message": None}}) == {"enabled": False, "message": None}
    scoped = builder_all.kill_switch({"killSwitch": {"enabled": True, "message": "Bakım", "districtIds": [9551, 9541, 9541],
                                                     "until": "2027-02-10T00:00:00Z"}})
    assert scoped == {"enabled": True, "message": "Bakım", "districtIds": [9541, 9551], "until": "2027-02-10T00:00:00Z"}


@pytest.mark.parametrize("bad", [
    {"enabled": "true", "message": None},
    {"enabled": True, "message": None, "districtIds": []},
    {"enabled": True, "message": None, "districtIds": ["9541"]},
    {"enabled": True, "message": None, "districtIds": [True]},
    {"enabled": True, "message": None, "until": "2027-02-10"},
    {"enabled": True, "message": None, "until": "yarin Z"},
    {"enabled": True, "message": None, "districtId": [9541]},
    {"enabled": True, "message": 5},
])
def test_kill_switch_rejects_malformed_values(bad):
    import builder_all
    with pytest.raises(ValueError, match="killSwitch"):
        builder_all.kill_switch({"killSwitch": bad})


def test_repository_config_kill_switch_is_valid():
    import builder_all
    with open(os.path.join(os.path.dirname(__file__), "..", "config.json"), encoding="utf-8") as f:
        builder_all.kill_switch(json.load(f))


def test_short_last_good_table_is_carried_not_dropped():
    # B-05: kaynağı düşen ilçe, son doğrulanmış tablosunda gelecek gün kaldıkça yayında kalır (404 yerine).
    import builder
    previous = {"days": make_days(3, start=TODAY)}
    result = builder.build_district(DISTRICT, SourceError("çöktü"), None, CONFIG, TODAY, "2026-10-07T01:00:00Z",
                                    previous, "diyanet")
    assert result.status == "carried"
    assert result.timetable is previous


def test_every_published_timetable_carries_the_manifest_data_version(tmp_path, monkeypatch):
    # X1: CDN eski times/<id>.json sunarsa uygulama bunu manifest'teki sürümle karşılaştırıp yakalar.
    import builder_all
    import fetcher

    class Fake:
        def __init__(self, name):
            self.name, self.calls = name, []

        def times(self, session, district_id):
            return make_days(40, start=builder_all.turkey_today())

    districts = [dict(DISTRICT, id=i) for i in (9541, 2)]
    source = Fake("p")
    monkeypatch.setattr(fetcher, "SOURCES", {"p": source, "c": Fake("c")})
    monkeypatch.setattr(builder_all, "fetch_catalog", lambda *a: {"countries": [], "districts": list(districts)})
    config = {"apiVersion": "v1", "defaultDistrictId": 9541, "killSwitch": {"enabled": False, "message": None},
              "sources": {"catalog": "p", "primary": "p", "fallbacks": [],
                          "check": {"source": "c", "sampleSize": 0, "maxMismatchRatio": 0.1}},
              "minDaysAhead": 28, "minCoverageDaysAlert": 15, "minCommonDaysWithSecondary": 7,
              "maxDailyShiftMinutes": 30, "maxFailedDistrictRatio": 0.5, "maxRewrittenDistrictRatio": 0.5}
    assert builder_all.full_build(config, str(tmp_path / "out"), None, str(tmp_path / "r.md"), None) == 0
    v1 = tmp_path / "out" / "v1"
    version = json.loads((v1 / "manifest.json").read_text())["dataVersion"]
    for district_id in (9541, 2):
        assert json.loads((v1 / "times" / f"{district_id}.json").read_text())["dataVersion"] == version
