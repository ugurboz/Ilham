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
from datetime import date

from builder import build_district, load_previous, turkey_today, utc_now_iso
from fetcher import PRIMARY, SECONDARY, SourceError, make_session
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


def fetch_catalog(session, config: dict, limit_cities: int | None) -> dict:
    # Katalog, limiti daha geniş olan ikincil kaynaktan çekilir (~80 istek).
    countries_by_id = {int(c["UlkeID"]): c for c in SECONDARY.countries(session)}
    countries, districts = [], []
    for entry in config["countries"]:
        raw = countries_by_id.get(entry["id"])
        if raw is None:
            raise RuntimeError(f"ülke bulunamadı: {entry['id']}")
        countries.append({"id": entry["id"], "name": raw["UlkeAdi"], "nameEn": raw["UlkeAdiEn"], "isoCode": entry["isoCode"]})
        cities = SECONDARY.cities(session, entry["id"])
        if limit_cities:
            cities = cities[:limit_cities]
        for city in cities:
            for d in SECONDARY.districts(session, int(city["SehirID"])):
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


def make_manifest(config: dict, data_version: str, catalog_sha: str, religious_sha: str | None = None) -> dict:
    manifest = {
        "schemaVersion": MANIFEST_SCHEMA_VERSION,
        "dataVersion": data_version,
        "generatedAt": utc_now_iso(),
        "killSwitch": config["killSwitch"],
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

    # Her kaynak kendi hız sınırıyla sıralı; iki kaynak birbirini beklemeden paralel çekilir.
    def fetch_all(source):
        fetched = {}
        for i, d in enumerate(districts, 1):
            try:
                fetched[d["id"]] = source.times(session_for[source.name], d["id"])
            except SourceError as e:
                fetched[d["id"]] = e
            if i % 50 == 0:
                logging.info("%s: %d/%d", source.name, i, len(districts))
        return fetched

    session_for = {PRIMARY.name: session, SECONDARY.name: make_session()}
    with ThreadPoolExecutor(max_workers=2) as pool:
        primary_future = pool.submit(fetch_all, PRIMARY)
        secondary_future = pool.submit(fetch_all, SECONDARY)
        primary_data, secondary_data = primary_future.result(), secondary_future.result()

    results = [
        build_district(d, primary_data[d["id"]], secondary_data[d["id"]], config, today, generated_at,
                       load_previous(previous, api, d["id"]))
        for d in districts
    ]

    fresh = [r for r in results if r.status == "fresh"]
    carried = [r for r in results if r.status == "carried"]
    failed = [r for r in results if r.status == "failed"]
    rewritten = [r for r in fresh if r.rewritten]

    for r in results:
        if r.timetable:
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
    religious_changes = religious_days.changes_from_published(combined, published_religious, today)
    final_religious = religious_days.apply_overrides(
        religious_days.merge_with_published(combined, published_religious, today), religious_days.load_overrides())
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

    lines = [
        "## Veri derleme raporu",
        f"- Toplam: {total} · Taze: {len(fresh)} · Eski veri korunan: {len(carried)} · Başarısız: {len(failed)}"
        f" · Geçmişi değişen: {len(rewritten)}",
        f"- Dini günler: {len(final_religious)} kayıt"
        + (f", sıradaki {final_religious[0]['day']} {final_religious[0]['date']}" if final_religious else ""),
        f"- Durum: {'❌ YAYIN DURDURULDU' if gates else '✅ yayınlanabilir'}",
        *[f"  - ⚠️ Dini gün tarihi güncellendi: {c}" for c in religious_changes],
        *[f"  - ⚠️ {n}" for n in religious_notes],
    ]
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
        if religious_changes or religious_notes:
            # Yayını durdurmaz; workflow bilgilendirme issue'su açar.
            with open(os.path.join(os.path.dirname(os.path.abspath(report_path)), "alerts.md"), "a", encoding="utf-8") as f:
                f.write("".join(f"- Dini gün tarihi güncellendi: {c}\n" for c in religious_changes))
                f.write("".join(f"- {n}\n" for n in religious_notes))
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
