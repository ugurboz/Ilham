#!/usr/bin/env python3
"""
Diyanet İşleri Başkanlığı "Kur'an-ı Kerim Meâli" (12. baskı, 2011)
PDF Çıkarıcı ve Yapılandırıcı Script

Kaynak: /Users/ugurboz/Documents/ayet ve hadis/Download.pdf
Çıktı: data-pipeline/content/quran_diyanet_tr.json
"""

import os
import re
import json
import pymupdf

PDF_PATH = "/Users/ugurboz/Documents/ayet ve hadis/Download.pdf"
OUTPUT_JSON_PATH = os.path.join(os.path.dirname(__file__), "quran_diyanet_tr.json")

SOURCE_TEXT = (
    "Kur'an-ı Kerim Meâli, Diyanet İşleri Başkanlığı Yayınları "
    "(Hazırlayanlar: Halil Altuntaş, Muzaffer Şahin), 12. baskı, 2011"
)

surah_title_re = re.compile(r"^([A-ZÇĞİÖŞÜÂÎÛ\s\'-’]+)\s+SÛRESİ$")
multi_margin_re = re.compile(r"^(\d+)\.\s+(\d+(?:\s*[,-]\s*\d+)+)\.\s*(.*)")
consec_margin_re = re.compile(r"^(\d+)\.\s+(\d+)\.\s*(.*)")
standard_vnum_re = re.compile(r"^(\d+(?:\s*[,-]\s*\d+)*)\s*\.\s*(.*)")


# PDF dizgisinde satır ortasına kalmış heceleme tireleri (yeniden akışta silinmemiş); kelimenin kendisinde tire yoktur.
HYPHENATION_FIXES = {
    (24, 23): [("mü’-min", "mü’min")],
    (35, 32): [("Muham-med’in", "Muhammed’in")],
    (70, 24): [("kalan-lar", "kalanlar")],
}


def clean_joined_text(lines):
    text = ""
    for l in lines:
        l = l.strip()
        if not l:
            continue
        if not text:
            text = l
        elif text.endswith("-") or text.endswith("–"):
            text = text[:-1] + l
        else:
            text = text + " " + l

    # Specific typographical fix: Bakarah 5 "üzeredir ler" -> "üzeredirler"
    text = re.sub(r"\büzeredir\s+ler\b", "üzeredirler", text)

    # Punctuation spacing cleanup
    text = re.sub(r"\s+([,.:;!?])", r"\1", text)
    text = re.sub(r"\s+([”\'])", r"\1", text)
    text = re.sub(r"([“\'\(])\s+", r"\1", text)
    text = re.sub(r"\s+([\)\]])", r"\1", text)
    text = re.sub(r"\.\s+”", r".”", text)
    text = re.sub(r"\s+", " ", text).strip()
    return text


def get_grouped_page_lines(page):
    drawings = page.get_drawings()
    fn_y = None
    for d in drawings:
        for it in d["items"]:
            if it[0] == "l" and abs(it[1].y - it[2].y) < 1e-2 and it[1].y > 50:
                fn_y = it[1].y
                break

    data = page.get_text("dict")
    raw_body = []
    raw_fn = []
    for b in data["blocks"]:
        if "lines" not in b:
            continue
        for l in b["lines"]:
            y = l["spans"][0]["bbox"][1]
            if y < 34.0:
                continue  # Header text
            if fn_y and y >= fn_y:
                raw_fn.append(l)
            else:
                raw_body.append(l)

    # Group body lines by visual y (tolerance 3.5 pt)
    raw_body.sort(key=lambda l: (l["spans"][0]["bbox"][1], l["spans"][0]["bbox"][0]))
    body_grouped = []
    for l in raw_body:
        y = l["spans"][0]["bbox"][1]
        if body_grouped and abs(body_grouped[-1]["y"] - y) < 3.5:
            body_grouped[-1]["spans"].extend(l["spans"])
            body_grouped[-1]["spans"].sort(key=lambda s: s["bbox"][0])
            body_grouped[-1]["y"] = min(body_grouped[-1]["y"], y)
        else:
            body_grouped.append({"y": y, "spans": list(l["spans"])})
    body_grouped.sort(key=lambda g: g["y"])

    # Group footnote lines by visual y (tolerance 2.5 pt)
    raw_fn.sort(key=lambda l: (l["spans"][0]["bbox"][1], l["spans"][0]["bbox"][0]))
    fn_grouped = []
    for l in raw_fn:
        y = l["spans"][0]["bbox"][1]
        if fn_grouped and abs(fn_grouped[-1]["y"] - y) < 2.5:
            fn_grouped[-1]["spans"].extend(l["spans"])
            fn_grouped[-1]["spans"].sort(key=lambda s: s["bbox"][0])
            fn_grouped[-1]["y"] = min(fn_grouped[-1]["y"], y)
        else:
            fn_grouped.append({"y": y, "spans": list(l["spans"])})
    fn_grouped.sort(key=lambda g: g["y"])

    return body_grouped, fn_grouped


def build_quran():
    print("Opening PDF:", PDF_PATH)
    doc = pymupdf.open(PDF_PATH)

    # 1. Parse official fihrist from page 64 (0-indexed 63)
    fihrist_text = doc[63].get_text()
    flines = [l.strip() for l in fihrist_text.split("\n") if l.strip()]
    fihrist_names = {}
    i = 0
    while i < len(flines):
        if flines[i].isdigit() and 1 <= int(flines[i]) <= 114:
            sno = int(flines[i])
            if i + 1 < len(flines):
                sname = (
                    flines[i + 1]
                    .replace("(*)", "")
                    .strip()
                    .replace("’", "'")
                    .replace("‘", "'")
                )
                fihrist_names[sno] = sname
                i += 4
                continue
        i += 1

    surahs = []
    current_surah = None
    current_verse = None

    fn_refs = {}  # (surah_no, fn_num) -> verse_num
    raw_footnotes = []
    current_fn = None
    active_surah_no = 1

    for pno in range(64, 769):
        page = doc[pno]
        body_lines, fn_lines = get_grouped_page_lines(page)

        # Process BODY lines
        for item in body_lines:
            spans = item["spans"]
            full_line_text = "".join(s["text"] for s in spans).strip()

            # Check if this line is a Surah title
            m_title = surah_title_re.match(full_line_text)
            if m_title:
                if current_verse is not None:
                    current_surah["verses"].append(current_verse)
                    current_verse = None
                if current_surah is not None:
                    surahs.append(current_surah)

                s_num = len(surahs) + 1
                active_surah_no = s_num
                current_surah = {
                    "number": s_num,
                    "name": fihrist_names[s_num],
                    "verses": [],
                }
                continue

            if current_surah is None:
                continue

            # Check for isolated surah number preceding title (e.g. "2" before "BAKARA SÛRESİ")
            next_surah_num = current_surah["number"] + 1
            if full_line_text.isdigit() and int(full_line_text) == next_surah_num:
                # This is the surah number header for the next surah; don't attach to current verse!
                if current_verse is not None:
                    current_surah["verses"].append(current_verse)
                    current_verse = None
                continue

            # Detect footnote references in body text spans
            for s in spans:
                stxt = s["text"].strip()
                if s["size"] < 6.5 and stxt.isdigit():
                    ref_num = int(stxt)
                    v_num = current_verse["from"] if current_verse else 1
                    fn_refs[(current_surah["number"], ref_num)] = v_num

            # Remove footnote reference digits from verse text
            clean_text_spans = []
            for s in spans:
                if s["size"] < 6.5 and s["text"].strip().isdigit():
                    continue
                clean_text_spans.append(s["text"])
            line_str = "".join(clean_text_spans).strip()
            if not line_str:
                continue

            # Handle introductory description & unnumbered Bismillah before verse 1
            if not current_surah["verses"] and current_verse is None:
                if line_str.isdigit() and len(line_str) <= 3:
                    continue
                if spans[0]["size"] <= 7.8:
                    continue
                if "Bismillâhirrahmânirrahîm" in line_str and not line_str.startswith("1."):
                    continue

            # Check verse number patterns
            m_multi = multi_margin_re.match(line_str)
            m_consec = consec_margin_re.match(line_str)
            m_std = standard_vnum_re.match(line_str)

            v_from, v_to, rest = None, None, None
            if m_multi:
                num_spec = m_multi.group(2).replace(" ", "")
                rest = m_multi.group(3).strip()
                parts = [int(x) for x in re.split(r"[,-]", num_spec)]
                v_from, v_to = parts[0], parts[-1]
            elif m_consec and int(m_consec.group(2)) == int(m_consec.group(1)) + 1:
                v_from = int(m_consec.group(1))
                v_to = int(m_consec.group(2))
                rest = m_consec.group(3).strip()
            elif m_std:
                is_bold = any("Bold" in s["font"] for s in spans[:2])
                num_spec = m_std.group(1).replace(" ", "")
                parts = [int(x) for x in re.split(r"[,-]", num_spec)]
                cand_from, cand_to = parts[0], parts[-1]
                expected_next = (
                    (current_verse["to"] + 1)
                    if current_verse
                    else (
                        current_surah["verses"][-1]["to"] + 1
                        if current_surah["verses"]
                        else 1
                    )
                )
                if is_bold or cand_from == expected_next or (current_verse is None and cand_from == 1):
                    v_from, v_to = cand_from, cand_to
                    rest = m_std.group(2).strip()

            if v_from is not None:
                if current_verse is not None:
                    current_surah["verses"].append(current_verse)
                current_verse = {
                    "from": v_from,
                    "to": v_to,
                    "lines": [rest] if rest else [],
                }
            else:
                if current_verse is not None:
                    current_verse["lines"].append(line_str)

        # Process FOOTNOTE lines
        for item in fn_lines:
            spans = item["spans"]
            txt = "".join(s["text"] for s in spans).strip()
            if re.search(r"\d+\s*/\s*.*SÛRESİ", txt) or re.search(r"\d+\s*/\s*.*SÛRELERİ", txt):
                continue

            # Expected next footnote number
            expected_fn_num = (current_fn["num"] + 1) if (current_fn and current_fn["surah"] == active_surah_no) else 1

            # Match start of footnote item
            m_fn = re.match(r"^(\d+)\s*[.]?\s+(.*)", txt)
            is_new_fn = False
            if m_fn:
                cand_num = int(m_fn.group(1))
                # Match if it matches expected or is in body references
                if cand_num == expected_fn_num or (active_surah_no, cand_num) in fn_refs:
                    is_new_fn = True
                elif cand_num == 2 and active_surah_no == 93:  # Duha exception
                    is_new_fn = True

            if is_new_fn:
                if current_fn is not None:
                    raw_footnotes.append(current_fn)
                current_fn = {
                    "pno": pno + 1,
                    "surah": active_surah_no,
                    "num": int(m_fn.group(1)),
                    "lines": [m_fn.group(2).strip()] if m_fn.group(2).strip() else [],
                }
            else:
                if current_fn is not None:
                    current_fn["lines"].append(txt)

    # Finalize remaining items
    if current_verse is not None:
        current_surah["verses"].append(current_verse)
    if current_surah is not None:
        surahs.append(current_surah)
    if current_fn is not None:
        raw_footnotes.append(current_fn)

    # Clean verse texts
    for s in surahs:
        for v in s["verses"]:
            v["text"] = clean_joined_text(v["lines"])
            del v["lines"]
            # Puntosu metinle aynı çıkan dipnot işaretleri (ör. Bakara 59 "indirdik.16"): mealde rakam yoktur,
            # harf/noktalamaya bitişik rakam dizisi dipnot işaretidir.
            v["text"] = re.sub(r"(?<=[^\s\d])\d+(?=\s|$)", "", v["text"])
            for wrong, right in HYPHENATION_FIXES.get((s["number"], v["from"]), []):
                if wrong not in v["text"]:
                    raise SystemExit(f"Heceleme düzeltmesi bulunamadı: {s['number']}:{v['from']} {wrong!r}")
                v["text"] = v["text"].replace(wrong, right)

    # Finalize footnotes list
    final_footnotes = []
    for r in raw_footnotes:
        s_no = r["surah"]
        f_num = r["num"]
        v_no = fn_refs.get((s_no, f_num), 1)
        fn_text = clean_joined_text(r["lines"])
        final_footnotes.append({
            "surah": s_no,
            "verse": v_no,
            "text": fn_text,
        })

    # Prepare final JSON
    output_data = {
        "source": SOURCE_TEXT,
        "surahs": surahs,
        "footnotes": final_footnotes,
    }

    os.makedirs(os.path.dirname(OUTPUT_JSON_PATH), exist_ok=True)
    with open(OUTPUT_JSON_PATH, "w", encoding="utf-8") as f:
        json.dump(output_data, f, ensure_ascii=False, indent=2)

    total_records = sum(len(s["verses"]) for s in surahs)
    print(f"Extraction complete!")
    print(f"  Surahs: {len(surahs)}")
    print(f"  Total records: {total_records}")
    print(f"  Footnotes: {len(final_footnotes)}")
    print(f"  Saved to: {OUTPUT_JSON_PATH}")


if __name__ == "__main__":
    build_quran()
