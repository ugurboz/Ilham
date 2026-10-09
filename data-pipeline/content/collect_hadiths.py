"""Sofuoğlu Buhârî tercümesinden (OCR metni) "Günün Hadisi" adaylarını toplar ve genel Buhârî numarasına eşler.

Hiçbir metin elle yazılmaz ya da tahminle eşlenmez:
1. Ayrıştırma: OCR metni hadis hadis bölünür. Hadis "N- <Sahâbî> (R) şöyle demiştir: ..." satırıyla başlar ve ilk
   dipnot işaretinde (ör. "2 i 2 i", "21 I 21 ]") ya da sonraki hadiste/bâbda biter. Sınırı belirsiz olan alınmaz.
2. Kitap eşlemesi: Sofuoğlu'nun N. kitabı = hadith-api'nin N+1. kitabı (orada 1. kitap Bed'ü'l-Vahy'dir); kitap,
   hadis sırasının 1'e dönmesinden anlaşılır.
3. Hadis eşlemesi: her kitapta iki dizi sırası korunarak hizalanır (Needleman-Wunsch); benzerlik, Sofuoğlu metni ile
   hadith-api'nin Türkçe edisyonu arasındaki ortak kelime kökleridir. Benzerliği eşiğin altındaki ya da komşusundan
   belirgin biçimde ayrışmayan eşleşme alınmaz.
4. Doğrulama: mevcut bukhari_tr.json kayıtlarının (numarası bilinen) bu yöntemle aynı numaraya eşlendiği raporlanır.

Kullanım (repo kökünden):
    python3 data-pipeline/content/collect_hadiths.py --source "<djvu.txt yolu>" --out candidates.json
"""
import argparse
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_hadiths as bh  # noqa: E402

# "N- ... (R) şöyle demiştir:" — hadis başlangıcı (bâb başlıkları ve içindekiler "(R)" taşımaz).
_START = re.compile(r"^(\d{1,4})- (.{2,80}?)\s*\((?:R|r)\)\s*(?:[şs]öyle (?:demiştir|dedi|der idi|derdi|haber verdi|haber vermiştir)|dedi ki|(?=:))\s*:\s*")
# Dipnot işareti: sayı, ayraç benzeri OCR karakteri, (yine sayı). Ör. "2 i 2 i", "i30[i30]", "21 I 21 ]", "257 [ 257 h".
_FOOTNOTE = re.compile(
    r"(?:\s|^)\d{1,3}\s?°?\s?\[\s?[\dioIl°]{1,3}\s?°?\s?[\]h_]"          # "105 [ios]", "6 °[ 6 °]", "257 [ 257 h"
    r"|(?:\s|^)\d{1,3}\s?[iIl|!]\s?\d{0,3}\s?[\]iIl|!h_]?(?=\s|$)"         # "2 i 2 i", "21 I 21 ]"
    r"|[iı]\d{1,3}\[[iı]?\d{1,3}\]"                                        # "i30[i30]"
    r"|(?:\s|^)\d{4,7}\s?\]"                                               # "1221122 ]"
    r"|\s\d{1,3}\s?(?:P\d|Pi|\[\d)"                                        # "2 P1", "31 Pi]"
    r"|(?:\s|^)\d{1,3}\s?[1lItU°P]\s?\d{1,3}\s?[\]1l)](?=\W|$)"           # "29 1 29 ]", "66 t 66 ]", "14 1 14 1"
    r"|\s\d{1,3}\s?°[lI1]\s?\d{1,3}\s?°?\]"                               # "2 °l 2 °]"
    r"|\s\d{1,4}- (?:B[âa]b\b|[A-ZÇĞİÖŞÜ][^.]{0,120}?B[âa]b[ıi]\b)"          # sonraki bâb başlığı
    r"|https?://"                                                          # web sayfası kalıntısı
)
# İsnadlı hadis: "N- Bize ... o da Ebû Hureyre (R)'den tahdîs etti ki, Rasûlullah ..." — isnad sahâbîde biter.
_NUMBERED = re.compile(r"^(\d{1,4})- (?!B[âa]b)(.*)")
_ISNAD_END = re.compile(
    r"([A-ZÂÎÛÇĞİÖŞÜ][\w'’ -]{1,40}?)\s*\(R\)\s*(?:['’][dt][ae]n|['’]?[dt][ae]n)?\s*"
    r"(?:(?:tahd[îi]s etti|haber verdi|rivayet etti|naklen|işittim|işitmiştir)[^:\"“]{0,25}?(?:ki\s*,|ki|:)|:|,? ?[şs]öyle (?:demiştir|dedi)\s*:)\s*")
_BOOK = re.compile(r"^\d{1,2}- K[İIl1]T[ÂA]B")
_STEM = re.compile(r"[a-zçğıöşüâîû]+")
_STOP = set("""ve bir bu ki da de ile için ne o şu ben sen biz siz onlar onu ona onun bana beni dedi şöyle demiştir
buyurdu buyurmuştur rasûlullah resulullah resûlullah peygamber allah sallallahu aleyhi sellem nebi olan gibi kadar daha
çok her ise ya mi mı mu mü diye idi iken sonra zaman kendisi kendi rivayet etmiştir edilmiştir nakledilmiştir bize
haber verdi anlattı tahdis""".split())


def stems(text: str) -> set:
    text = text.replace("İ", "i").replace("I", "ı").lower()
    return {w[:5] for w in _STEM.findall(text) if len(w) > 3 and w not in _STOP}


def parse_source(raw: str) -> list:
    """OCR metni -> [{"seq", "narrator", "text", "clean_end", "isnad"}], metindeki sırayla.

    Her numaralı satır bir sonraki numaralı satıra (hadis/bâb) kadar bir blok sayılır. "(R) şöyle demiştir:" ile
    başlayan blokta metin bu kalıptan sonra başlar; isnadlı blokta ("Bize ... tahdîs etti") isnad ilk ~450 karakterde
    bir sahâbînin "(R)" işaretiyle biter ve metin ondan sonra başlar.
    """
    lines = [x.strip() for x in raw.splitlines()]
    starts = [k for k, x in enumerate(lines) if _NUMBERED.match(x)]
    units = []
    for idx, k in enumerate(starts):
        stop = starts[idx + 1] if idx + 1 < len(starts) else len(lines)
        block = re.sub(r"\s+", " ", " ".join(x for x in lines[k:stop] if x))[:2500]
        n = _NUMBERED.match(lines[k])
        seq = int(n.group(1))
        m = _START.match(block)
        if m:
            narrator, body, isnad = m.group(2).strip(), block[m.end():], False
        elif re.search(r"\b(Bize|Bana|tahd[îi]s|haber ver)", n.group(2)[:60]):
            ends = list(_ISNAD_END.finditer(block[:450]))
            if not ends:
                continue
            e = ends[-1]
            narrator = re.split(r"\b(?:o da|ona da|onada|odan|ise|ki)\b|;|,|\.\s|\bet(?:ti|miştir)\b|\bverdi\b|demiştir:?",
                                e.group(1))[-1].strip()
            narrator = re.sub(r"^(?:Ben|Bana|Bize)\s+", "", narrator)
            body, isnad = block[e.end():], True
        else:
            continue
        cut = _FOOTNOTE.search(body)
        text = (body[:cut.start()] if cut else body).strip()
        clean_end = ends_sentence(text) and (bool(cut) or len(text) < 450)
        units.append({"seq": seq, "narrator": narrator, "text": text, "clean_end": clean_end, "isnad": isnad})
    return units


_NAME_STOP = {"ibn", "ibnu", "bin", "binti", "ebû", "ebu", "ümmü", "ummu", "el", "abd", "abdullah"}


def narrator_matches(narrator: str, other_text: str) -> bool:
    """Sofuoğlu'daki sahâbî adının ayırt edici bir parçası hadith-api Türkçe metninin başında geçiyor mu?"""
    fold = lambda t: t.replace("İ", "i").replace("I", "ı").lower().translate(str.maketrans("âîûêô", "aiueo"))  # noqa: E731
    head = re.sub(r"[^a-zçğıöşü ]", " ", fold(other_text[:160]))
    parts = [w for w in re.findall(r"[a-zçğıöşü]+", fold(narrator)) if len(w) >= 4 and w not in _NAME_STOP]
    return any(p[:4] in head for p in parts) if parts else False


_END = re.compile(r"""([.!?…"”'’]\)?|buyurdu|buyurmuştur|dedi|demiştir|derdi|ederdi|eylerdi|yapardı|kılardı|okurdu)$""")


def ends_sentence(text: str) -> bool:
    return bool(_END.search(text.rstrip()))


def clean(text: str) -> str:
    """Yalnızca kesin OCR bozulmaları: metin içi dipnot işaretleri ("[851", "[40 ]"), satır sonu tirelemesi
    ("ka- lır" -> "kalır") ve boşluk."""
    text = re.sub(r"\s*\[\s*\d{1,3}\s*\]?", "", text)
    text = re.sub(r"^[\s:;,—–-]+", "", text)
    text = re.sub(r"(\w)- (\w)", lambda m: m.group(1) + m.group(2) if m.group(2).islower() else m.group(0), text)
    return re.sub(r"\s+", " ", text).strip()


def similarity_matrix(src: list, dst: list):
    """Kosinüs benzerliği |a ∩ b| / √(|a|·|b|); uzun hadisleri kayırmaz."""
    import numpy as np
    vocab = {w: k for k, w in enumerate(sorted(set().union(*src, *dst)))}
    A = np.zeros((len(src), len(vocab)), dtype=np.float32)
    B = np.zeros((len(dst), len(vocab)), dtype=np.float32)
    for i, a in enumerate(src):
        A[i, [vocab[w] for w in a]] = 1
    for j, b in enumerate(dst):
        B[j, [vocab[w] for w in b]] = 1
    return (A @ B.T) / np.sqrt(np.maximum(1, A.sum(axis=1, keepdims=True)) * np.maximum(1, B.sum(axis=1))[None, :])


def align(sim, floor: float = 0.15) -> list:
    """Sıra korumalı hizalama (boşluk cezasız Needleman-Wunsch); dönüş [(src_i, dst_j)]."""
    import numpy as np
    n, m = sim.shape
    prev = np.zeros(m + 1, dtype=np.float32)
    choice = np.zeros((n, m + 1), dtype=np.int8)  # 0: eşle, 1: kaynağı atla, 2: hedefi atla
    for i in range(n):
        diag = np.concatenate(([-1e9], prev[:-1] + sim[i] - floor))
        tmp = np.maximum(diag, prev)
        cur = np.maximum.accumulate(tmp)
        choice[i] = np.where(cur > tmp, 2, np.where(diag >= prev, 0, 1))
        prev = cur
    pairs, i, j = [], n - 1, m
    while i >= 0 and j > 0:
        c = choice[i, j]
        if c == 0:
            pairs.append((i, j - 1))
            i, j = i - 1, j - 1
        elif c == 1:
            i -= 1
        else:
            j -= 1
    return pairs[::-1]


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--min-sim", type=float, default=0.35)
    parser.add_argument("--margin", type=float, default=0.1)
    args = parser.parse_args(argv)

    with open(args.source, encoding="utf-8") as f:
        units = parse_source(f.read())
    if True:
        with open(os.path.join(HERE, ".cache", "hadith-api-df57907be352-tur-bukhari.min.json"), encoding="utf-8") as f:
            edition = json.load(f)

    dst = sorted((h for h in edition["hadiths"] if float(h["hadithnumber"]).is_integer()),
                 key=lambda h: h["hadithnumber"])
    plain = [k for k, u in enumerate(units) if not u["isnad"]]
    sim = similarity_matrix([stems(u["text"]) for u in units], [stems(h["text"]) for h in dst])
    # 1. geçiş: yalnızca "(R) şöyle demiştir" hadisleri (isnadsız, güvenilir) sırayla hizalanır.
    anchors = [(plain[si], dj) for si, dj in align(sim[plain])]
    # 2. geçiş: isnadlı hadisler, komşu sabit noktaların arasındaki aralıkta en benzer hadise eşlenir.
    placed = dict(anchors)
    anchor_list = sorted(anchors)
    import bisect
    keys = [a for a, _ in anchor_list]
    for k, u in enumerate(units):
        if not u["isnad"]:
            continue
        pos = bisect.bisect_left(keys, k)
        lo = anchor_list[pos - 1][1] + 1 if pos > 0 else 0
        hi = anchor_list[pos][1] if pos < len(anchor_list) else len(dst)
        if hi - lo < 1 or hi - lo > 60:
            continue
        placed[k] = lo + int(sim[k, lo:hi].argmax())
    candidates = []
    for si, dj in sorted(placed.items()):
        row = sim[si]
        lo, hi = max(0, dj - 8), min(len(row), dj + 9)
        ranked = sorted(range(lo, hi), key=lambda x: -float(row[x]))
        best, second = ranked[0], ranked[1] if len(ranked) > 1 else None
        s, rival = float(row[best]), float(row[second]) if second is not None else 0.0
        u = units[si]
        narrator_ok = narrator_matches(u["narrator"], dst[best]["text"])
        candidates.append({
            "number": int(dst[best]["hadithnumber"]), "seq": u["seq"], "narrator": u["narrator"],
            "text": clean(u["text"]), "clean_end": u["clean_end"], "sim": round(s, 3), "rival": round(rival, 3),
            "narrator_ok": narrator_ok, "isnad_stripped": u["isnad"],
            "accepted": u["clean_end"] and narrator_ok and s >= args.min_sim and s - rival >= args.margin,
        })

    # Doğrulama: numarası bilinen mevcut kayıtlar aynı numaraya mı eşlendi?
    with open(os.path.join(HERE, "bukhari_tr.json"), encoding="utf-8") as f:
        known = {int(k): v for k, v in json.load(f)["hadiths"].items()}
    norm = lambda t: re.sub(r"[\W\d_]", "", t.lower())  # noqa: E731
    index = [(norm(c["text"]), c) for c in candidates]
    hits = wrong = acc_hits = acc_wrong = 0
    for number, text in known.items():
        body = norm(re.sub(r"^[^:]{0,80}\(R\) şöyle demiştir:\s*", "", text))
        probe = body[len(body) // 3: len(body) // 3 + 30]
        matches = [c for n, c in index if len(probe) == 30 and probe in n]
        if len(matches) != 1:
            continue
        c = matches[0]
        if c["number"] == number:
            hits += 1
            acc_hits += c["accepted"]
        else:
            wrong += 1
            acc_wrong += c["accepted"]
            print(f"uyumsuz: bilinen {number}, eşlenen {c['number']} (sim {c['sim']}, kabul {c['accepted']})",
                  file=sys.stderr)
    accepted = [c for c in candidates if c["accepted"]]
    print(f"ayrıştırılan {len(units)} hadis; eşlenen {len(candidates)}, "
          f"kabul {len(accepted)}; bilinen kayıtlarda doğru {hits}, yanlış {wrong} (kabul edilenlerde {acc_hits}/{acc_wrong})")
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(candidates, f, ensure_ascii=False, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
