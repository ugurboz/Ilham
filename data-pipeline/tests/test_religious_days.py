"""religious_days.py testleri. Beklenen tarihler Diyanet'in ilan ettiği 2027 takvimidir."""
import os
import sys
from datetime import date, timedelta

import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import religious_days as rd  # noqa: E402


def set_sources(monkeypatch, primary_times, check_times):
    """Kaynak kaydını sahte Diyanet ve emushaf ile değiştirir (ağ yok)."""
    import fetcher

    class Fake:
        def __init__(self, name, times):
            self.name, self.times = name, times
    monkeypatch.setattr(fetcher, "SOURCES", {"diyanet": Fake("diyanet", primary_times), "emushaf": Fake("emushaf", check_times)})


def days_from(start: str, hijri_start: tuple, n: int, month_lengths: dict):
    """Ardışık günler; hicri ay uzunlukları {(yıl, ay): 29|30}."""
    out, d = [], date.fromisoformat(start)
    y, m, dom = hijri_start
    for _ in range(n):
        out.append({"date": d.isoformat(), "hijri": f"{y:04d}-{m:02d}-{dom:02d}"})
        d += timedelta(days=1)
        dom += 1
        if dom > month_lengths.get((y, m), 30):
            dom, m = 1, m + 1
            if m > 12:
                m, y = 1, y + 1
    return out


# 2027-01-04 = 26 Receb 1448. Receb ve Şaban 1448: 30 gün, Ramazan 1448: 29 gün (Diyanet tablosundan).
SPRING_2027 = days_from("2027-01-04", (1448, 7, 26), 70, {(1448, 7): 30, (1448, 8): 30, (1448, 9): 29})


def found(days):
    return {o["day"]: o["date"] for o in rd.occurrences(days)}


def test_matches_diyanet_2027():
    f = found(SPRING_2027)
    assert f["miracKandili"] == "2027-01-04"
    assert f["beratKandili"] == "2027-01-22"
    assert f["ramazanBaslangici"] == "2027-02-08"
    assert f["kadirGecesi"] == "2027-03-05"
    assert f["ramazanBayramiArefe"] == "2027-03-08"
    assert f["ramazanBayrami1"] == "2027-03-09"


def test_regaib_is_thursday_before_first_friday_and_not_after_gap():
    # 1 Receb 1448 = 2026-12-10 perşembe; ilk cuma 11 Aralık -> Regaib 10 Aralık.
    receb = days_from("2026-12-09", (1448, 6, 30), 10, {})
    assert found(receb)["regaibKandili"] == "2026-12-10"
    # Receb'in ilk haftası tabloda yoksa (boşluk) ikinci cuma Regaib sayılmaz.
    assert "regaibKandili" not in found([d for d in receb if d["date"] >= "2026-12-17"])


def test_disagreement_between_districts_is_reported():
    other = [dict(d) for d in SPRING_2027]
    other[10]["hijri"] = "1448-08-14"  # 2027-01-14'ü Berat yapar
    assert rd.disagreements(rd.occurrences(SPRING_2027), other)
    assert rd.disagreements(rd.occurrences(SPRING_2027), SPRING_2027) == []


def test_changed_published_date_is_detected_but_new_dates_are_not():
    new = rd.occurrences(SPRING_2027)
    published = [{"date": "2027-02-09", "day": "ramazanBaslangici"}, {"date": "2027-01-22", "day": "beratKandili"}]
    changes = rd.changes_from_published(new, published, date(2027, 1, 1))
    assert changes == ["ramazanBaslangici: 2027-02-09 -> 2027-02-08"]
    assert rd.changes_from_published(new, [], date(2027, 1, 1)) == []


def test_overrides_replace_same_day_nearby_and_validate_names(tmp_path):
    new = rd.apply_overrides(rd.occurrences(SPRING_2027), [{"date": "2027-02-09", "day": "ramazanBaslangici"}])
    assert [o["date"] for o in new if o["day"] == "ramazanBaslangici"] == ["2027-02-09"]
    bad = tmp_path / "o.json"
    bad.write_text('{"days": [{"date": "2027-02-09", "day": "yok"}]}')
    with pytest.raises(ValueError):
        rd.load_overrides(str(bad))


def test_merge_keeps_published_future_beyond_new_horizon():
    published = [{"date": "2028-01-28", "day": "ramazanBaslangici"}, {"date": "2026-01-01", "day": "hicriYilbasi"}]
    merged = rd.merge_with_published(rd.occurrences(SPRING_2027), published, date(2027, 1, 1))
    assert {"date": "2028-01-28", "day": "ramazanBaslangici"} in merged
    assert {"date": "2026-01-01", "day": "hicriYilbasi"} not in merged


def test_full_build_publishes_religious_days_and_updates_changed_date(tmp_path, monkeypatch):
    import json
    import builder_all

    start = builder_all.turkey_today()
    times = {"imsak": "05:40", "gunes": "07:03", "ogle": "12:58", "ikindi": "16:06", "aksam": "18:42", "yatsi": "20:00"}
    # Bugünden itibaren 40 gün; 3. gün 1 Ramazan olsun.
    table = [dict(d, utcOffsetMinutes=180, **times)
             for d in days_from(start.isoformat(), (1448, 8, 28), 40, {(1448, 8): 30, (1448, 9): 29})]
    ramazan = next(d["date"] for d in table if d["hijri"].endswith("-09-01"))
    set_sources(monkeypatch, lambda session, i: [dict(d) for d in table], lambda session, i: [dict(d) for d in table])
    districts = [{"id": i, "name": "X", "cityId": 1, "city": "X", "countryId": 2} for i in (9541, 2)]
    monkeypatch.setattr(builder_all, "fetch_catalog", lambda *a: {"countries": [], "districts": [dict(d) for d in districts]})
    monkeypatch.setattr(builder_all, "fetch_official_religious_days", lambda session, year: [])
    config = {"apiVersion": "v1", "defaultDistrictId": 9541, "killSwitch": {"enabled": False, "message": None},
              "minDaysAhead": 28, "minCommonDaysWithSecondary": 7, "maxDailyShiftMinutes": 30,
              "maxFailedDistrictRatio": 0.5, "maxRewrittenDistrictRatio": 0.5}

    out = tmp_path / "out"
    assert builder_all.full_build(config, str(out), None, None, None) == 0
    published = json.loads((out / "v1" / "religious-days.json").read_text())
    assert {"date": ramazan, "day": "ramazanBaslangici"} in published["days"]
    manifest = json.loads((out / "v1" / "manifest.json").read_text())
    assert manifest["religiousDaysPath"] == "religious-days.json" and len(manifest["religiousDaysSha256"]) == 64

    # Diyanet tarihi bir gün kaydırdı: yeni tarih yayınlanır, değişiklik uyarı olarak raporlanır.
    moved = [dict(d, hijri=table[i - 1]["hijri"]) if i else dict(d, hijri="1448-08-27") for i, d in enumerate(table)]
    set_sources(monkeypatch, lambda session, i: [dict(d) for d in moved], lambda session, i: [dict(d) for d in moved])
    report = tmp_path / "report.md"
    assert builder_all.full_build(config, str(tmp_path / "out2"), str(out), str(report), None) == 0
    updated = json.loads((tmp_path / "out2" / "v1" / "religious-days.json").read_text())["days"]
    new_date = next(o["date"] for o in updated if o["day"] == "ramazanBaslangici")
    assert new_date != ramazan
    assert f"ramazanBaslangici: {ramazan} -> {new_date}" in (tmp_path / "alerts.md").read_text()


def test_full_build_stops_when_districts_disagree(tmp_path, monkeypatch):
    import builder_all

    start = builder_all.turkey_today()
    times = {"imsak": "05:40", "gunes": "07:03", "ogle": "12:58", "ikindi": "16:06", "aksam": "18:42", "yatsi": "20:00"}
    table = [dict(d, utcOffsetMinutes=180, **times)
             for d in days_from(start.isoformat(), (1448, 8, 28), 40, {(1448, 8): 30, (1448, 9): 29})]
    # Okunma hatası benzetimi: ikinci ilçede hicri tarihler bir gün kaymış (kendi içinde tutarlı).
    other = [dict(d, hijri=table[i - 1]["hijri"]) if i else dict(d, hijri="1448-08-27") for i, d in enumerate(table)]
    set_sources(monkeypatch, lambda session, i: [dict(d) for d in (table if i == 9541 else other)], lambda session, i: [dict(d) for d in table])
    districts = [{"id": i, "name": "X", "cityId": 1, "city": "X", "countryId": 2} for i in (9541, 2)]
    monkeypatch.setattr(builder_all, "fetch_catalog", lambda *a: {"countries": [], "districts": [dict(d) for d in districts]})
    monkeypatch.setattr(builder_all, "fetch_official_religious_days", lambda session, year: [])
    config = {"apiVersion": "v1", "defaultDistrictId": 9541, "killSwitch": {"enabled": False, "message": None},
              "minDaysAhead": 28, "minCommonDaysWithSecondary": 7, "maxDailyShiftMinutes": 30,
              "maxFailedDistrictRatio": 0.9, "maxRewrittenDistrictRatio": 0.5}
    assert builder_all.full_build(config, str(tmp_path / "out"), None, None, None) == 1


# ---------------------------------------------------------------- resmi liste

FIXTURE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fixtures_dinigunler_2026.html")


def test_parse_official_2026():
    with open(FIXTURE, encoding="utf-8") as f:
        days = rd.parse_official(f.read(), 2026)
    found = {o["day"]: o["date"] for o in days}
    assert found["miracKandili"] == "2026-01-15"
    assert found["ramazanBayramiArefe"] == "2026-03-19"
    assert found["kurbanBayramiArefe"] == "2026-05-26"
    assert found["mevlidKandili"] == "2026-08-24"
    assert found["regaibKandili"] == "2026-12-10" and found["ucAylarBaslangici"] == "2026-12-10"
    assert len(days) == 18


def test_parse_official_unpublished_year_is_empty_and_unknown_name_fails():
    assert rd.parse_official("<html><body>yok</body></html>", 2027) == []
    with open(FIXTURE, encoding="utf-8") as f:
        page = f.read().replace("AŞURE GÜNÜ", "YENİ BİR GÜN")
    with pytest.raises(ValueError):
        rd.parse_official(page, 2026)


def test_official_list_wins_and_differences_are_reported():
    computed = [{"date": "2026-12-10", "day": "regaibKandili"}, {"date": "2026-12-11", "day": "ucAylarBaslangici"},
                {"date": "2027-02-08", "day": "ramazanBaslangici"}]
    official = {2026: [{"date": "2026-12-10", "day": "regaibKandili"}, {"date": "2026-12-10", "day": "ucAylarBaslangici"}],
                2027: []}
    combined, differences = rd.combine_with_official(computed, official)
    assert {"date": "2026-12-10", "day": "ucAylarBaslangici"} in combined
    assert {"date": "2026-12-11", "day": "ucAylarBaslangici"} not in combined
    assert {"date": "2027-02-08", "day": "ramazanBaslangici"} in combined  # resmi listesi olmayan yıl: tablodan
    assert differences


# --- B-13: tablo boşluğu yayınlanmış dini günü silmemeli ---

def test_published_day_in_a_table_gap_is_kept():
    from datetime import date
    import religious_days as rd
    published = [{"date": "2026-12-10", "day": "regaibKandili"}, {"date": "2026-12-10", "day": "ucAylarBaslangici"}]
    # Yeni tablo 9 Aralık'ı ve 20 Aralık'ı kapsıyor ama 10–11 Aralık boşlukta: karar verilemez → korunur.
    covered = {"2026-12-09", "2026-12-20"}
    merged = rd.merge_with_published([], published, date(2026, 12, 1), covered)
    assert merged == published
    assert rd.changes_from_published([{"date": "2026-12-20", "day": "x"}], published, date(2026, 12, 1), covered) == []


def test_regaib_needs_the_friday_too():
    from datetime import date
    import religious_days as rd
    published = [{"date": "2026-12-10", "day": "regaibKandili"}]
    only_thursday = {"2026-12-10"}
    assert rd.merge_with_published([], published, date(2026, 12, 1), only_thursday) == published


def test_decidable_absence_removes_and_moves_are_followed():
    from datetime import date
    import religious_days as rd
    published = [{"date": "2026-12-10", "day": "regaibKandili"}]
    covered = {"2026-12-09", "2026-12-10", "2026-12-11"}
    # Tablo iki günü de kapsıyor ve Regaib yok → düşer.
    assert rd.merge_with_published([], published, date(2026, 12, 1), covered) == []
    # Diyanet tarihi bir gün kaydırdı → yeni tarih kalır, eskisi korunmaz.
    moved = [{"date": "2026-12-11", "day": "regaibKandili"}]
    assert rd.merge_with_published(moved, published, date(2026, 12, 1), covered | {"2026-12-12"}) == moved
