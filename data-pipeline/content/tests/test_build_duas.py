"""build_duas.py ayrıştırma testleri (ağ yok)."""
import os
import sys

import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import build_duas as bd  # noqa: E402
import build_verses as bv  # noqa: E402


def test_parse_categories_verses_and_hadiths():
    cats = bd.parse_refs("[a] Bağışlanma\n7:23  # not\n20:25-28\n\n[b] Dualar\nhadis:h-bukhari-7394\n")
    assert [c["id"] for c in cats] == ["a", "b"]
    assert cats[0]["entries"][1].label() == "20:25-28"
    assert cats[1]["entries"] == ["h-bukhari-7394"]


@pytest.mark.parametrize("text", ["7:23\n", "[a] A\n", "[a] A\n7:23\n7:23\n", "[a] A\nbozuk\n"])
def test_parse_rejects_bad_input(text):
    with pytest.raises(bv.BuildError):
        bd.parse_refs(text)


def test_bundled_refs_file_parses():
    with open(bd.REFS_PATH, encoding="utf-8") as f:
        cats = bd.parse_refs(f.read())
    assert sum(len(c["entries"]) for c in cats) >= 20
