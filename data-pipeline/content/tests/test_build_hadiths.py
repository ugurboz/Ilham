"""build_hadiths.py birim testleri. Ağ kullanılmaz; küçük sahte (fixture) edisyonlarla çalışır.

Fixture metinleri gerçek hadis metni değildir; yalnızca kaynağın biçimini taklit eden yer tutuculardır.
"""
import json
import os
import sys

import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import build_hadiths as bh  # noqa: E402

AR = "نص عربي"  # "nass arabi" yer tutucusu (Arapça harfler)
TR_OK = "Ravi şöyle demiştir: Bu bir yer tutucu Türkçe metindir ve kırk karakterden uzundur"


def edition(rows):
    return json.dumps({"metadata": {"name": "test"}, "hadiths": rows}, ensure_ascii=False)


def row(number, text, arabicnumber=None):
    r = {"hadithnumber": number, "text": text, "grades": [], "reference": {"book": 1, "hadith": 1}}
    if arabicnumber is not None:
        r["arabicnumber"] = arabicnumber
    return r


def editions(tr_bukhari=None, tr_muslim=None):
    bukhari_ar = bh.parse_edition(edition([row(1, AR + " 1"), row(2, AR + " 2"), row(3, AR + " 3")]))
    bukhari_tr = bh.parse_edition(edition(tr_bukhari or [row(1, TR_OK + " bir"), row(2, TR_OK + " iki"), row(3, TR_OK + " üç")]))
    muslim_ar = bh.parse_edition(edition([row(10, AR + " 10", "2564.03"), row(11, AR + " 11")]))
    muslim_tr = bh.parse_edition(edition(tr_muslim or [row(10, TR_OK + " on", "2564.03"), row(11, TR_OK + " on bir")]))
    return {"bukhari": (bukhari_ar, bukhari_tr), "muslim": (muslim_ar, muslim_tr)}


def build(refs_text, **kw):
    return bh.build_items(bh.parse_refs(refs_text), editions(**kw))


# ---------------------------------------------------------------- referanslar

def test_parse_refs_with_comments():
    refs = bh.parse_refs("# başlık\n\nbukhari:13\n  muslim:6543   # yorum\n")
    assert refs == [bh.HadithRef("bukhari", 13), bh.HadithRef("muslim", 6543)]
    assert refs[0].id == "h-bukhari-13" and refs[1].label() == "muslim:6543"


@pytest.mark.parametrize("bad", ["bukhari", "bukhari:", "tirmizi:1", "Bukhari:1", "bukhari:1a", "bukhari 1", "bukhari:-1"])
def test_parse_refs_rejects_malformed(bad):
    with pytest.raises(bh.BuildError):
        bh.parse_refs(bad)


def test_parse_refs_rejects_duplicates():
    with pytest.raises(bh.BuildError, match="zaten"):
        bh.parse_refs("bukhari:1\nmuslim:1\nbukhari:1")


# ---------------------------------------------------------------- edisyon

def test_parse_edition_skips_fractional_numbers():
    ed = bh.parse_edition(edition([row(1, "a"), row(402.2, "b"), row(5.0, "c")]))
    assert sorted(ed) == [1, 5]
    assert ed[5].text == "c"


def test_parse_edition_rejects_duplicates_and_garbage():
    with pytest.raises(bh.BuildError, match="iki kez"):
        bh.parse_edition(edition([row(1, "a"), row(1, "b")]))
    with pytest.raises(bh.BuildError):
        bh.parse_edition("{not json")
    with pytest.raises(bh.BuildError):
        bh.parse_edition(edition([]))


# ---------------------------------------------------------------- Türkçe metin

def test_turkish_text_cuts_trailing_editorial_note_only():
    text, cut = bh.turkish_text('  Ravi: "Söz burada biter." Diğer tahric: Tirmizi, İman  ')
    assert (text, cut) == ('Ravi: "Söz burada biter."', True)
    assert bh.turkish_text("  Metin olduğu gibi kalır  ") == ("Metin olduğu gibi kalır", False)


@pytest.mark.parametrize("marker", ["Tekrar: 54, 2529", "Tekrarı: 3215", "Fethu'l-Bari Açıklaması: uzun şerh",
                                    "Bu Hadis İleride 3759 numara ile gelecektir", "İZAHI İÇİN BURAYA TIKLA"])
def test_turkish_text_known_markers(marker):
    text, cut = bh.turkish_text(f"{TR_OK}. {marker}")
    assert cut and text == TR_OK + "."


# ---------------------------------------------------------------- üretim

def test_build_items_sorts_and_maps_schema():
    items = build("muslim:10\nbukhari:2\nbukhari:1")
    assert [i["id"] for i in items] == ["h-bukhari-1", "h-bukhari-2", "h-muslim-10"]
    assert items[0] == {
        "id": "h-bukhari-1", "kind": "hadith", "arabic": AR + " 1", "turkish": TR_OK + " bir",
        "reference": "Buhârî, 1", "attribution": bh.BOOKS["bukhari"].attribution,
    }
    assert items[2]["reference"] == "Müslim, 2564"  # Abdülbâkî numarası, alt sıra numarası atılır


def test_build_items_rejects_missing_hadith():
    with pytest.raises(bh.BuildError, match="böyle bir hadis yok"):
        build("bukhari:99")


def test_build_items_requires_arabicnumber_for_muslim():
    with pytest.raises(bh.BuildError, match="Abdülbâkî"):
        build("muslim:11")


def test_build_items_rejects_mismatched_arabicnumber():
    with pytest.raises(bh.BuildError, match="uyuşmuyor"):
        build("muslim:10", tr_muslim=[row(10, TR_OK, "2565.01")])


@pytest.mark.parametrize("text,match", [
    ("   ", "kısa"),
    ("Çok kısa metin", "kısa"),
    (TR_OK + " Tuhfetu'l-Eşraf", "kalıntısı"),
    (TR_OK + " A.DAVUDOĞLU", "kalıntısı"),
    (TR_OK + " <br> devam", "işaretleme"),
    (TR_OK + " [not]", "işaretleme"),
    (TR_OK + " https://example.com", "işaretleme"),
    (TR_OK + " (1/41b) devam", "rakam"),
    (TR_OK + " ve sonra şunu dedi:", "yarım"),
    (TR_OK + " devam ediyor Tekrar: 12", "cümle sonuyla"),  # kesilen metin cümle sonuyla bitmeli
])
def test_build_items_rejects_bad_turkish(text, match):
    with pytest.raises(bh.BuildError, match=match):
        build("bukhari:1", tr_bukhari=[row(1, text)])


def test_build_items_accepts_cut_text_ending_with_quote():
    items = build("bukhari:1", tr_bukhari=[row(1, f'{TR_OK}: "Söz." Diğer tahric edenler: X')])
    assert items[0]["turkish"] == f'{TR_OK}: "Söz."'


def test_build_items_rejects_duplicate_turkish():
    with pytest.raises(bh.BuildError, match="aynı"):
        build("bukhari:1\nbukhari:2", tr_bukhari=[row(1, TR_OK), row(2, TR_OK + "  "), row(3, TR_OK + " x")])


def test_check_rejects_non_arabic():
    with pytest.raises(bh.BuildError, match="Arapça"):
        bh.check_texts(bh.HadithRef("bukhari", 1), "latin text", TR_OK, False)


def test_render_is_deterministic_and_matches_swift_schema():
    out = bh.render(build("bukhari:1\nmuslim:10"))
    assert out == bh.render(build("muslim:10\nbukhari:1"))
    data = json.loads(out)
    assert data["version"] == bh.LIBRARY_VERSION
    assert set(data["items"][0]) == {"id", "kind", "arabic", "turkish", "reference", "attribution"}
    assert all(i["kind"] == "hadith" for i in data["items"])


def test_warnings_flag_long_soft_hyphen_and_summarise_quotes():
    items = [{"id": "x", "turkish": "a" * (bh.SOFT_MAX_TURKISH_CHARS + 1) + ' ( "­'},
             {"id": "y", "turkish": 'b "'}]
    warnings = bh.warnings_for(items)
    assert len(warnings) == 4
    assert warnings[-1].startswith("2 kayıtta tırnak")


def test_fetch_verifies_digest(tmp_path, monkeypatch):
    monkeypatch.setattr(bh, "CACHE_DIR", str(tmp_path))
    path = tmp_path / f"hadith-api-{bh.SOURCE_COMMIT[:12]}-tur-bukhari.min.json"
    path.write_bytes(b"{}")
    with pytest.raises(bh.BuildError, match="sha256"):
        bh.fetch("tur-bukhari")
