"""Tüm ilçeleri üretir ve GitHub Pages'e yayınlanacak ağacı yazar.

Çıktı (out/<apiVersion>/):
  manifest.json      küçük; uygulama sık indirir. Kill-switch ve dataVersion burada.
  districts.json     ülke/şehir/ilçe kataloğu (ilçe seçimi ve konumdan eşleştirme için)
  times/<id>.json    ilçe vakit tablosu

Kullanım:
  python builder_all.py --out out --previous prev [--report report.md] [--limit-cities N]
  python builder_all.py --out out --previous prev --manifest-only   # yalnızca kill-switch/manifest güncelle

Çıkış kodu 0 değilse workflow yayın yapmaz; eski veri yayında kalır.
"""
import argparse
import hashlib
import json
import logging
import os
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta

from builder import build_district, load_previous, turkey_today, utc_now_iso
from validator import remaining_days
from fetcher import SourceError, get_source, make_session
import religious_days

MANIFEST_SCHEMA_VERSION = 1
CATALOG_SCHEMA_VERSION = 1
HERE = os.path.dirname(os.path.abspath(__file__))


def write_json(path: str, value) -> str:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with open(path, "wb") as f:
        f.write(data)
    return hashlib.sha256(data).hexdigest()


def source_config(config: dict) -> dict:
    """config.json → "sources". Eski config'ler için varsayılan: diyanet + emushaf (tam karşılaştırma)."""
    return config.get("sources") or {"catalog": "emushaf", "primary": "diyanet", "fallbacks": [],
                                     "check": {"source": "emushaf", "sampleSize": None, "maxMismatchRatio": 0.0}}


def check_sample(districts: list, size: int | None, default_id: int, today: date) -> set:
    """Örnek kontrol edilecek ilçeler: her hafta değişen, tekrarlanabilir bir seçim; varsayılan ilçe hep dahil.

    `size` None ise tüm ilçeler kontrol edilir.
    """
    ids = sorted(d["id"] for d in districts)
    if size is None or size >= len(ids):
        return set(ids)
    week = today.isocalendar()
    salt = f"{week.year}-{week.week}"
    ranked = sorted(ids, key=lambda i: hashlib.sha256(f"{salt}:{i}".encode()).hexdigest())
    sample = set(ranked[:size])
    if default_id in ids:
        sample.add(default_id)
    return sample


CATALOG_SEED_PATH = os.path.join(HERE, "..", "Packages", "PrayerTimesKit", "Sources", "PrayerTimesKit", "Resources",
                                 "catalog-seed.json")


def load_catalog_seed(config: dict, limit_cities: int | None) -> dict:
    """Uygulamaya gömülü, daha önce doğrulanmış katalog (make_catalog_seed.py). Katalog kaynağına ulaşılamazsa
    (ör. emushaf GitHub sunucularına 403 veriyor) ilçe listesi buradan alınır."""
    with open(CATALOG_SEED_PATH, encoding="utf-8") as f:
        seed = json.load(f)
    wanted = {c["id"] for c in config["countries"]}
    districts = [d for d in seed["districts"] if d["countryId"] in wanted]
    if limit_cities:
        cities = sorted({d["cityId"] for d in districts})[:limit_cities]
        districts = [d for d in districts if d["cityId"] in cities]
    return {"countries": [c for c in seed["countries"] if c["id"] in wanted], "districts": districts}


def fetch_catalog(session, config: dict, limit_cities: int | None) -> dict:
    try:
        return fetch_catalog_from_source(session, config, limit_cities)
    except (SourceError, RuntimeError) as e:
        logging.warning("Katalog kaynağına ulaşılamadı (%s); gömülü katalog kullanılıyor", e)
        return load_catalog_seed(config, limit_cities)


def fetch_catalog_from_source(session, config: dict, limit_cities: int | None) -> dict:
    # Katalog, limiti daha geniş olan kaynaktan çekilir (~80 istek).
    catalog_source = get_source(source_config(config)["catalog"])
    countries_by_id = {int(c["UlkeID"]): c for c in catalog_source.countries(session)}
    countries, districts = [], []
    for entry in config["countries"]:
        raw = countries_by_id.get(entry["id"])
        if raw is None:
            raise RuntimeError(f"ülke bulunamadı: {entry['id']}")
        countries.append({"id": entry["id"], "name": raw["UlkeAdi"], "nameEn": raw["UlkeAdiEn"], "isoCode": entry["isoCode"]})
        cities = catalog_source.cities(session, entry["id"])
        if limit_cities:
            cities = cities[:limit_cities]
        for city in cities:
            for d in catalog_source.districts(session, int(city["SehirID"])):
                districts.append({
                    "id": int(d["IlceID"]),
                    "name": d["IlceAdi"],
                    "nameEn": d["IlceAdiEn"],
                    "cityId": int(city["SehirID"]),
                    "city": city["SehirAdi"],
                    "cityEn": city["SehirAdiEn"],
                    "countryId": entry["id"],
                })
    return {"countries": countries, "districts": districts}


RELIGIOUS_DAYS_FILE = "religious-days.json"
# Dini günlerin tutarlılığı için tabloları karşılaştırılan ek ilçe sayısı (tüm Türkiye'de aynı olmalı).
RELIGIOUS_CROSS_CHECK_DISTRICTS = 5


def fetch_official_religious_days(session, year: int) -> list:
    """Diyanet'in resmi dini günler listesi; yıl henüz yayınlanmadıysa boş liste."""
    url = religious_days.OFFICIAL_URL.format(year=year)
    try:
        resp = session.get(url, timeout=30)
        resp.raise_for_status()
    except Exception as e:  # noqa: BLE001 - ağ hatası: o yıl için resmi liste yok sayılır, raporlanır
        raise SourceError(str(e)) from e
    return religious_days.parse_official(resp.text, year)


def load_published_religious_days(previous: str | None, api: str) -> list:
    if not previous:
        return []
    try:
        with open(os.path.join(previous, api, RELIGIOUS_DAYS_FILE), encoding="utf-8") as f:
            return json.load(f).get("days", [])
    except (OSError, ValueError):
        return []


def kill_switch(config: dict) -> dict:
    """config.json → "killSwitch"; biçimi bozuksa yayın durur (yanlış yazılmış bir kill-switch sessizce yok sayılmasın).

    Alanlar: enabled (bool), message (str|null), districtIds (int listesi, isteğe bağlı: yalnızca bu ilçeler),
    until (ISO 8601 UTC "2027-02-10T00:00:00Z", isteğe bağlı: bu andan sonra kendiliğinden kalkar).
    Uygulamanın eski sürümleri districtIds/until alanlarını bilmez; enabled true ise her yerde uygular.
    """
    raw = config.get("killSwitch")
    if not isinstance(raw, dict) or not isinstance(raw.get("enabled"), bool):
        raise ValueError("killSwitch: {'enabled': true/false, 'message': ...} olmalı")
    unknown = set(raw) - {"enabled", "message", "districtIds", "until"}
    if unknown:
        raise ValueError(f"killSwitch: bilinmeyen alan(lar) {sorted(unknown)}")
    message = raw.get("message")
    if message is not None and not isinstance(message, str):
        raise ValueError("killSwitch.message metin ya da null olmalı")
    result = {"enabled": raw["enabled"], "message": message}
    if raw.get("districtIds") is not None:
        ids = raw["districtIds"]
        if not isinstance(ids, list) or not ids or not all(isinstance(i, int) and not isinstance(i, bool) for i in ids):
            raise ValueError("killSwitch.districtIds boş olmayan bir tamsayı listesi olmalı (ör. [9541, 9551])")
        result["districtIds"] = sorted(set(ids))
    if raw.get("until") is not None:
        until = raw["until"]
        if not isinstance(until, str) or not until.endswith("Z"):
            raise ValueError("killSwitch.until UTC ISO 8601 olmalı (ör. \"2027-02-10T00:00:00Z\")")
        try:
            datetime.fromisoformat(until.replace("Z", "+00:00"))
        except ValueError as exc:
            raise ValueError(f"killSwitch.until okunamadı: {until}") from exc
        result["until"] = until
    return result


def make_manifest(config: dict, data_version: str, catalog_sha: str, religious_sha: str | None = None) -> dict:
    manifest = {
        "schemaVersion": MANIFEST_SCHEMA_VERSION,
        "dataVersion": data_version,
        "generatedAt": utc_now_iso(),
        "killSwitch": kill_switch(config),
        "defaultDistrictId": config["defaultDistrictId"],
        "catalogPath": "districts.json",
        "catalogSha256": catalog_sha,
        "timetablePathTemplate": "times/{id}.json",
    }
    if religious_sha:
        manifest["religiousDaysPath"] = RELIGIOUS_DAYS_FILE
        manifest["religiousDaysSha256"] = religious_sha
    return manifest


def copy_site(out: str):
    """data-pipeline/site/ içeriğini (gizlilik politikası vb.) yayın köküne kopyalar."""
    site = os.path.join(HERE, "site")
    if os.path.isdir(site):
        shutil.copytree(site, out, dirs_exist_ok=True)


def manifest_only(config: dict, out: str, previous: str) -> int:
    api = config["apiVersion"]
    src = os.path.join(previous, api)
    old_manifest_path = os.path.join(src, "manifest.json")
    if not os.path.exists(old_manifest_path):
        logging.error("Yayında veri yok; manifest-only çalışamaz, önce tam derleme gerekli.")
        return 1
    with open(old_manifest_path, encoding="utf-8") as f:
        old = json.load(f)
    dst = os.path.join(out, api)
    if os.path.abspath(src) != os.path.abspath(dst):
        shutil.copytree(src, dst, dirs_exist_ok=True)
    religious_sha = old.get("religiousDaysSha256")
    published = load_published_religious_days(previous, api)
    if published or religious_days.load_overrides():
        days = religious_days.apply_overrides(published, religious_days.load_overrides())
        religious_sha = write_json(os.path.join(out, api, RELIGIOUS_DAYS_FILE), religious_days.document(days, utc_now_iso()))
    write_json(os.path.join(out, api, "manifest.json"),
               make_manifest(config, old["dataVersion"], old["catalogSha256"], religious_sha))
    logging.info("Manifest güncellendi. killSwitch=%s", config["killSwitch"])
    return 0


def full_build(config: dict, out: str, previous: str | None, report_path: str | None, limit_cities: int | None,
               accept_rewrites: bool = False) -> int:
    api = config["apiVersion"]
    today = turkey_today()
    generated_at = utc_now_iso()
    session = make_session()

    catalog = fetch_catalog(session, config, limit_cities)
    districts = catalog["districts"]
    if not any(d["id"] == config["defaultDistrictId"] for d in districts) and not limit_cities:
        logging.error("Varsayılan ilçe katalogda yok: %s", config["defaultDistrictId"])
        return 1
    logging.info("%d ilçe işlenecek", len(districts))

    sources = source_config(config)
    primary_source = get_source(sources["primary"])
    fallback_sources = [get_source(n) for n in sources.get("fallbacks", [])]
    check = sources.get("check") or {}
    check_source = get_source(check["source"]) if check.get("source") else None
    sample = check_sample(districts, check.get("sampleSize"), config["defaultDistrictId"], today) if check_source else set()
    sessions = {}

    def session_for(source):
        return sessions.setdefault(source.name, make_session())

    # Her kaynak kendi hız sınırıyla sıralı; birincil ve kontrol kaynağı birbirini beklemeden paralel çekilir.
    def fetch_all(source, targets):
        fetched = {}
        for i, d in enumerate(targets, 1):
            try:
                fetched[d["id"]] = source.times(session_for(source), d["id"])
            except SourceError as e:
                fetched[d["id"]] = e
            if i % 50 == 0:
                logging.info("%s: %d/%d", source.name, i, len(targets))
        return fetched

    sessions[primary_source.name] = session
    with ThreadPoolExecutor(max_workers=2) as pool:
        primary_future = pool.submit(fetch_all, primary_source, districts)
        check_future = pool.submit(fetch_all, check_source, [d for d in districts if d["id"] in sample]) if check_source else None
        primary_data = primary_future.result()
        check_data = check_future.result() if check_future else {}

    # Birincil kaynak başarısız olan ilçeler yedek kaynaklardan sırayla denenir.
    labels = {d["id"]: primary_source.name for d in districts}
    for fallback in fallback_sources:
        missing = [d for d in districts if isinstance(primary_data[d["id"]], Exception)]
        if not missing:
            break
        logging.info("%s: %d ilçe yedek kaynaktan deneniyor", fallback.name, len(missing))
        for district_id, value in fetch_all(fallback, missing).items():
            if not isinstance(value, Exception):
                primary_data[district_id] = value
                labels[district_id] = fallback.name

    results = []
    for d in districts:
        checked = check_data.get(d["id"])
        if check_source and labels[d["id"]] == check_source.name:
            # Yedek olarak kontrol kaynağından alınmış ilçe kendisiyle karşılaştırılmaz (her zaman "0 fark" çıkardı).
            checked = None
        label = labels[d["id"]] + (f"+{check_source.name}" if isinstance(checked, list) else "")
        results.append(build_district(d, primary_data[d["id"]], checked, config, today, generated_at,
                                      load_previous(previous, api, d["id"]), label))

    fresh = [r for r in results if r.status == "fresh"]
    carried = [r for r in results if r.status == "carried"]
    failed = [r for r in results if r.status == "failed"]
    rewritten = [r for r in fresh if r.rewritten]

    for r in results:
        if r.timetable:
            # Uygulama, manifest'teki sürümle eşleşmeyen (CDN'in bayat sunduğu) tabloyu güncel saymaz.
            r.timetable["dataVersion"] = generated_at
            write_json(os.path.join(out, api, "times", f"{r.district_id}.json"), r.timetable)

    # Yalnızca yayınlanabilir tablosu olan ilçeler katalogda yer alır; uygulama 404 görmez.
    published_ids = {r.district_id for r in results if r.timetable}
    catalog["districts"] = [d for d in districts if d["id"] in published_ids]
    catalog["schemaVersion"] = CATALOG_SCHEMA_VERSION
    catalog["generatedAt"] = generated_at
    catalog_sha = write_json(os.path.join(out, api, "districts.json"), catalog)

    # Dini günler: varsayılan ilçenin tam Diyanet tablosundan (yıllık tablo dahil) çıkarılır, birkaç ilçeyle
    # karşılaştırılır. Daha önce yayınlanmış bir tarih değiştiyse yeni tarih yayınlanır ve raporlanır.
    religious_problems, religious_changes, religious_notes = [], [], []
    published_religious = load_published_religious_days(previous, api)
    official = {}
    for year in (today.year, today.year + 1):
        try:
            official[year] = fetch_official_religious_days(session, year)
        except (SourceError, ValueError) as e:
            official[year] = []
            religious_notes.append(f"Diyanet dini günler listesi {year} okunamadı: {e}")
    reference_days = primary_data.get(config["defaultDistrictId"])
    if isinstance(reference_days, list) and any(d.get("hijri") for d in reference_days):
        computed = religious_days.occurrences(reference_days)
        others = [primary_data[d["id"]] for d in districts
                  if d["id"] != config["defaultDistrictId"] and isinstance(primary_data[d["id"]], list)]
        for other in others[:RELIGIOUS_CROSS_CHECK_DISTRICTS]:
            religious_problems += [f"{day} {when}" for when, day in religious_days.disagreements(computed, other)]
    else:
        computed = []
        if not limit_cities:
            religious_notes.append("varsayılan ilçenin tablosunda hicri tarih yok; yalnızca resmi liste kullanıldı")
    combined, differences = religious_days.combine_with_official(computed, official)
    religious_notes += [f"Resmi liste ile vakit tablosu farklı (resmi liste esas alındı): {d}" for d in differences]
    # Resmi listesi okunan yıllar tamamen "karar verilebilir"; diğer günler yalnızca tabloda hicri tarihi varsa.
    covered = {d["date"] for d in reference_days if d.get("hijri")} if isinstance(reference_days, list) else set()
    official_years = {year for year, days in official.items() if days}
    covered |= {o["date"] for o in published_religious if int(o["date"][:4]) in official_years}
    covered |= {(date.fromisoformat(o["date"]) + timedelta(days=1)).isoformat()
                for o in published_religious if int(o["date"][:4]) in official_years}
    religious_changes = religious_days.changes_from_published(combined, published_religious, today, covered)
    final_religious = religious_days.apply_overrides(
        religious_days.merge_with_published(combined, published_religious, today, covered),
        religious_days.load_overrides())
    final_religious = [o for o in final_religious if o["date"] >= today.isoformat()]
    religious_sha = write_json(os.path.join(out, api, RELIGIOUS_DAYS_FILE),
                               religious_days.document(final_religious, generated_at))
    write_json(os.path.join(out, api, "manifest.json"), make_manifest(config, generated_at, catalog_sha, religious_sha))

    total = len(results)
    gates = []
    if (len(carried) + len(failed)) / total > config["maxFailedDistrictRatio"]:
        gates.append(f"taze olmayan ilçe oranı yüksek: {len(carried) + len(failed)}/{total}")
    if len(rewritten) / total > config["maxRewrittenDistrictRatio"] and not accept_rewrites:
        gates.append(f"yayınlanmış geçmişi değişen ilçe oranı yüksek: {len(rewritten)}/{total}")
    if config["defaultDistrictId"] not in published_ids and not limit_cities:
        gates.append("varsayılan ilçe yayınlanamıyor")
    if religious_problems:
        # Dini günler tüm ilçelerde aynı olmalı; fark, Diyanet sayfasının okunmasında hata olduğunu gösterir.
        gates.append("dini günler ilçeler arasında tutarsız: " + "; ".join(religious_problems[:5]))
    checked = [r for r in results if r.checked]
    mismatched = [r for r in checked if r.mismatched]
    if checked and len(mismatched) / len(checked) > check.get("maxMismatchRatio", 0.0):
        # Örnek ilçelerin çoğunda fark varsa sorun tek tek ilçede değil, okuyucudadır (ör. sayfa yapısı değişti).
        gates.append(f"kontrol kaynağıyla uyuşmayan örnek ilçe oranı yüksek: {len(mismatched)}/{len(checked)}")

    # Uyarılar yayını durdurmaz; workflow bunları issue olarak açar (ör. yıl sonunda yeni tablo gelmedi).
    alerts = []
    coverage = [remaining_days(r.timetable["days"], today) for r in results if r.timetable]
    if coverage and not limit_cities and min(coverage) < config.get("minCoverageDaysAlert", 0):
        alerts.append(f"en kısa kapsam {min(coverage)} gün (< {config['minCoverageDaysAlert']}); "
                      "Diyanet yeni dönemin tablosunu henüz yayınlamamış olabilir")
    if check_source and sample and not limit_cities and len(checked) < 0.5 * len(sample):
        # Çapraz kontrol okuyucu hatalarına karşı asıl savunma; sessizce kapanmamalı.
        alerts.append(f"örnek kontrol yapılamadı: {len(checked)}/{len(sample)} ilçe karşılaştırıldı "
                      f"({check_source.name} erişilemiyor olabilir)")
    if carried or failed:
        names = ", ".join(sorted(f"{r.district_id}" for r in carried + failed)[:20])
        alerts.append(f"taze veri alınamayan ilçe: {len(carried)} eski veriyle yayında, {len(failed)} yayından düştü "
                      f"({names})")
    fallback_used = sum(1 for d in districts if labels[d["id"]] != primary_source.name)
    if fallback_used:
        alerts.append(f"{fallback_used} ilçe birincil kaynak ({primary_source.name}) yerine yedekten alındı")

    lines = [
        "## Veri derleme raporu",
        f"- Toplam: {total} · Taze: {len(fresh)} · Eski veri korunan: {len(carried)} · Başarısız: {len(failed)}"
        f" · Geçmişi değişen: {len(rewritten)}",
        f"- Kaynak: {primary_source.name}"
        + (f" · yedek: {', '.join(f.name for f in fallback_sources)}" if fallback_sources else "")
        + (f" · örnek kontrol: {check_source.name} ({len(checked)} ilçe, {len(mismatched)} fark)" if check_source else ""),
        f"- Dini günler: {len(final_religious)} kayıt"
        + (f", sıradaki {final_religious[0]['day']} {final_religious[0]['date']}" if final_religious else ""),
        f"- Durum: {'❌ YAYIN DURDURULDU' if gates else '✅ yayınlanabilir'}",
        *[f"  - ⚠️ Dini gün tarihi güncellendi: {c}" for c in religious_changes],
        *[f"  - ⚠️ {n}" for n in religious_notes],
    ]
    lines += [f"  - ⚠️ {a}" for a in alerts]
    if accept_rewrites and rewritten:
        lines.append("  - ⚠️ Geçmiş değişiklikleri elle onaylandı (--accept-rewrites)")
    lines += [f"  - {g}" for g in gates]
    for title, group, attr in (("Sorunlu ilçeler", carried + failed, "problems"), ("Geçmişi değişen ilçeler", rewritten, "rewritten")):
        if group:
            lines.append(f"\n### {title}")
            lines += [f"- {r.district_id} ({r.status}): {'; '.join(getattr(r, attr)[:3])}" for r in group[:50]]
    report = "\n".join(lines)
    print(report)
    if report_path:
        with open(report_path, "w", encoding="utf-8") as f:
            f.write(report + "\n")
        all_alerts = alerts + [f"Dini gün tarihi güncellendi: {c}" for c in religious_changes] + religious_notes
        if all_alerts:
            # Yayını durdurmaz; workflow bilgilendirme issue'su açar.
            with open(os.path.join(os.path.dirname(os.path.abspath(report_path)), "alerts.md"), "w", encoding="utf-8") as f:
                f.write("\n".join(f"- {a}" for a in all_alerts) + "\n")
    return 1 if gates else 0


def main() -> int:
    logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default="out")
    parser.add_argument("--previous", default=None, help="Yayındaki (gh-pages) ağacın yerel kopyası")
    parser.add_argument("--config", default=os.path.join(HERE, "config.json"))
    parser.add_argument("--report", default=None)
    parser.add_argument("--limit-cities", type=int, default=None, help="Yerel deneme için şehir sınırı")
    parser.add_argument("--manifest-only", action="store_true")
    parser.add_argument("--accept-rewrites", action="store_true",
                        help="Diyanet resmi düzeltme yaptıysa: yayınlanmış günlerin değişmesine izin ver (iki kaynak yine uyuşmalı)")
    args = parser.parse_args()

    with open(args.config, encoding="utf-8") as f:
        config = json.load(f)
    try:
        kill_switch(config)  # derlemeye başlamadan doğrula (tam derleme saatler sürebilir)
    except ValueError as exc:
        logging.error("config.json: %s", exc)
        return 2
    if args.manifest_only:
        if not args.previous:
            parser.error("--manifest-only için --previous gerekli")
        code = manifest_only(config, args.out, args.previous)
    else:
        code = full_build(config, args.out, args.previous, args.report, args.limit_cities, args.accept_rewrites)
    copy_site(args.out)
    return code


if __name__ == "__main__":
    sys.exit(main())
