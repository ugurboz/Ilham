"""build_verses.py birim testleri. Ağ kullanılmaz; küçük sahte (fixture) dosyalarla çalışır.

Fixture metinleri gerçek Kur'an metni değildir; yalnızca biçimi taklit eden yer tutuculardır.
"""
import json
import os
import sys

import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import build_verses as bv  # noqa: E402

ARABIC_XML = """<?xml version="1.0" encoding="utf-8" ?>
<!--
# PLEASE DO NOT REMOVE OR CHANGE THIS COPYRIGHT BLOCK
#====================================================================
#  Tanzil Quran Text (test)
#====================================================================
-->
<quran>
  <sura index="1" name="S1">
    <aya index="1" text="a-1-1" />
    <aya index="2" text="a-1-2" />
    <aya index="3" text="a-1-3" />
  </sura>
  <sura index="2" name="S2">
    <aya index="1" text="a-2-1" bismillah="besmele" />
    <aya index="2" text="a-2-2 &amp; x" />
  </sura>
</quran>
"""

TRANSLATION_TXT = """1|1|t-1-1
1|2|t-1-2
1|3|t-1-3
2|1|t-2-1
2|2|t-2-2

# --------------------------------------------------------------------
#  Name: test
# --------------------------------------------------------------------
"""

METADATA_XML = "<quran><suras>" + "".join(
    f'<sura index="{i}" ayas="{3 if i == 1 else 2}" />' for i in range(1, 115)
) + "</suras></quran>"

WIKI = "{| class=\"wikitable\"\n|-\n! No !! Sure\n" + "".join(
    f"|-\n| {i} || [[S{i} Suresi|Sure{i}]] \n| {3 if i == 1 else 2} || 1 || anlam || Mekke\n| 1\n| \n"
    for i in range(1, 115)
) + "|}\n"


def counts():
    return bv.parse_quran_metadata(METADATA_XML)


# ---------------------------------------------------------------- referanslar

def test_parse_refs_single_range_and_comments():
    text = "# başlık\n\n1:2\n2:1-2   # aralık\n  1:3  \n"
    assert bv.parse_refs(text) == [bv.VerseRef(1, 2, 2), bv.VerseRef(2, 1, 2), bv.VerseRef(1, 3, 3)]


@pytest.mark.parametrize("bad", ["1", "1:", "a:1", "1:2-", "1:3-2", "1 : 2", "1:2,3"])
def test_parse_refs_rejects_malformed(bad):
    with pytest.raises(bv.BuildError):
        bv.parse_refs(bad)


def test_ref_id_and_label():
    assert bv.VerseRef(2, 286, 286).id == "v-2-286"
    assert bv.VerseRef(94, 5, 6).id == "v-94-5-6"
    assert bv.VerseRef(94, 5, 6).label() == "94:5-6"
    assert list(bv.VerseRef(94, 5, 6).ayahs()) == [5, 6]


@pytest.mark.parametrize("refs", ["115:1", "1:4", "1:0", "2:1-3"])
def test_validate_refs_rejects_missing(refs):
    with pytest.raises(bv.BuildError):
        bv.validate_refs(bv.parse_refs(refs), counts())


def test_validate_refs_rejects_overlap():
    with pytest.raises(bv.BuildError, match="zaten"):
        bv.validate_refs(bv.parse_refs("1:1-2\n1:2"), counts())


# ---------------------------------------------------------------- kaynak dosyaları

def test_parse_tanzil_xml_excludes_bismillah_and_unescapes():
    verses = bv.parse_tanzil_xml(ARABIC_XML)
    assert verses[(2, 1)] == "a-2-1"
    assert verses[(2, 2)] == "a-2-2 & x"
    assert len(verses) == 5


def test_parse_copyright_block():
    assert bv.parse_copyright_block(ARABIC_XML).startswith("# PLEASE DO NOT REMOVE")
    with pytest.raises(bv.BuildError):
        bv.parse_copyright_block("<quran/>")


def test_parse_translation_skips_comments():
    verses = bv.parse_translation_txt(TRANSLATION_TXT)
    assert verses[(1, 3)] == "t-1-3"
    assert len(verses) == 5


def test_parse_translation_keeps_pipes_in_text():
    assert bv.parse_translation_txt("1|1|a|b")[(1, 1)] == "a|b"


def test_parse_translation_rejects_broken_line():
    with pytest.raises(bv.BuildError):
        bv.parse_translation_txt("1|x|metin")


def test_parse_surah_names():
    names = bv.parse_surah_names(WIKI, counts())
    assert names[1] == "Sure1" and names[114] == "Sure114" and len(names) == 114


def test_parse_surah_names_checks_ayah_counts():
    with pytest.raises(bv.BuildError, match="uyuşmuyor"):
        bv.parse_surah_names(WIKI.replace("| 3 || 1 ||", "| 4 || 1 ||", 1), counts())


# ---------------------------------------------------------------- üretim

def build(refs_text, turkish=None):
    turkish = turkish or bv.parse_translation_txt(TRANSLATION_TXT)
    refs = bv.parse_refs(refs_text)
    bv.validate_refs(refs, counts())
    return bv.build_items(refs, bv.parse_tanzil_xml(ARABIC_XML), turkish, bv.parse_surah_names(WIKI, counts()))


def test_build_items_joins_ranges_and_sorts():
    items = build("2:1-2\n1:2")
    assert [i["id"] for i in items] == ["v-1-2", "v-2-1-2"]
    assert items[1]["arabic"] == "a-2-1 a-2-2 & x"
    assert items[1]["turkish"] == "t-2-1 t-2-2"
    assert items[1]["reference"] == "Sure2 2:1-2"
    assert items[1]["kind"] == "verse"
    assert items[1]["attribution"] == bv.ATTRIBUTION


def test_build_items_rejects_empty_text():
    turkish = bv.parse_translation_txt(TRANSLATION_TXT)
    turkish[(1, 2)] = "   "
    with pytest.raises(bv.BuildError, match="boş"):
        build("1:2", turkish)


def test_build_items_rejects_merged_translation():
    turkish = bv.parse_translation_txt(TRANSLATION_TXT)
    turkish[(1, 2)] = turkish[(1, 3)]
    with pytest.raises(bv.BuildError, match="birleştirilmiş"):
        build("1:3", turkish)


def test_build_items_rejects_editorial_marks():
    turkish = bv.parse_translation_txt(TRANSLATION_TXT)
    turkish[(1, 1)] = "metin {*} not"
    with pytest.raises(bv.BuildError, match="tefsir"):
        build("1:1", turkish)


def test_render_is_deterministic_and_matches_swift_schema():
    out = bv.render(build("1:1\n2:2"))
    assert out == bv.render(build("2:2\n1:1"))
    data = json.loads(out)
    assert data["version"] == bv.LIBRARY_VERSION
    assert set(data["items"][0]) == {"id", "kind", "arabic", "turkish", "reference", "attribution"}


def test_warnings_flag_long_and_unbalanced():
    items = [{"id": "x", "turkish": "a" * (bv.SOFT_MAX_TURKISH_CHARS + 1) + ' ( "'}]
    assert len(bv.warnings_for(items)) == 3
