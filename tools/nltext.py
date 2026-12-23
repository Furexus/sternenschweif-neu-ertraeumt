#!/usr/bin/env python3
"""
nltext.py - Texte und Kartendaten der Nordlandtrilogie

Ergaenzt nlt.py um die nicht-grafischen Formate:

    LTX   Textbausteine          (C-Strings, CP437 mit Sonderbelegungen)
    INF   Automap-Beschriftung   (100 x 256 Byte: x, y, C-String)
    MAD   Kartenlayout           (Big-Endian, Kachelindex je Feld)
    CYB   Kachel -> 3D-Modell    (256 x 3 Byte)

    python nltext.py scan   out/STAR/LTX/
    python nltext.py ltx    out/STAR/LTX/CHEST.LTX  [-o ziel/]
    python nltext.py ltx    out/STAR/LTX/           -o texte/
    python nltext.py unltx  texte/CHEST.json        -o CHEST.LTX
    python nltext.py inf    out/STAR/INF/KVIRASIM.INF
    python nltext.py map    out/STAR/MAD/KVIRASIM.MAD --cyb out/STAR/CYB/KVIRASIM.CYB

Alle Decoder sind verlustfrei: 'ltx' -> 'unltx' liefert die Originalbytes.
"""

import argparse
import json
import os
import struct
import sys

# --------------------------------------------------------------------------
# Zeichenkodierung der C-Strings
# --------------------------------------------------------------------------
# Grundlage ist CP437 (die DOS-Standardcodepage; Ae=0x8E, Oe=0x99, Ue=0x9A,
# ae=0x84, oe=0x94, ue=0x81, sz=0xE1). Acht Bytes sind abweichend belegt. Die Farbbytes 0xF1-0xF4
# waehlen die Textfarben 1-4 der Schrift (Palette 0xFD rot, 0xF9 gelb, 0xFC gruen,
# 0xE7 braun; gelesen 26.10.2026), 0xF0 schaltet jede Farbe wieder ab. '^' (0x5E) ist ein festes
# Leerzeichen und bleibt im Text (Anzeige: NltTexts).

SPECIAL = {
    0x3C: "\u201e",   # oeffnendes Anfuehrungszeichen  (ASCII '<')
    0x3E: "\u201c",   # schliessendes                  (ASCII '>')
    0x40: "\n",       # Zeilenumbruch                  (ASCII '@')
    0xF1: "{rot}",    # Beginn roter Text
    0xF2: "{gelb}",   # Beginn gelber Text
    0xF3: "{gruen}",  # Beginn gruener Text
    0xF4: "{braun}",  # Beginn brauner Text
    0xF0: "{/rot}",   # Ende der Farbe (gilt fuer alle Farben)
}
FARBMARKEN = ("{rot}", "{gelb}", "{gruen}", "{braun}", "{/rot}")
BACK = {v: k for k, v in SPECIAL.items()}


def decode(raw):
    """Bytes eines C-Strings -> lesbarer Text (verlustfrei umkehrbar)."""
    out = []
    for b in raw:
        if b in SPECIAL:
            out.append(SPECIAL[b])
        else:
            ch = bytes([b]).decode("cp437")
            # geschweifte Klammern maskieren, damit {rot} eindeutig bleibt
            out.append("{{" if ch == "{" else ch)
    return "".join(out)


def encode(text):
    """Lesbarer Text -> Bytes. Exakte Umkehrung von decode()."""
    out = bytearray()
    i = 0
    while i < len(text):
        if text.startswith("{{", i):
            out += "{".encode("cp437")
            i += 2
            continue
        hit = None
        for tok in FARBMARKEN:
            if text.startswith(tok, i):
                hit = tok
                break
        if hit:
            out.append(BACK[hit])
            i += len(hit)
            continue
        ch = text[i]
        if ch in BACK:
            out.append(BACK[ch])
        else:
            out += ch.encode("cp437")
        i += 1
    return bytes(out)


def split_strings(blob):
    """LTX/Textblock -> Liste der C-Strings (ohne die 0-Bytes)."""
    parts = blob.split(b"\x00")
    # ein abschliessendes 0-Byte erzeugt ein leeres letztes Element
    trailing = blob.endswith(b"\x00")
    if trailing:
        parts = parts[:-1]
    return [bytes(p) for p in parts], trailing


def join_strings(parts, trailing=True):
    b = b"\x00".join(parts)
    if trailing:
        b += b"\x00"
    return b


# --------------------------------------------------------------------------
# scan - Belegungsstatistik, um die Tabelle oben empirisch zu pruefen
# --------------------------------------------------------------------------

def cmd_scan(a):
    files = _files(a.src, ".LTX")
    hist = {}
    beispiel = {}
    total = 0
    for p in files:
        blob = open(p, "rb").read()
        total += len(blob)
        for i, b in enumerate(blob):
            if 0x20 <= b < 0x7F and b not in (0x3C, 0x3E, 0x40):
                continue
            if b == 0x00:
                continue
            hist[b] = hist.get(b, 0) + 1
            if b not in beispiel:
                ctx = blob[max(0, i - 28):i + 28]
                beispiel[b] = "".join(
                    "\u00b7" if c < 0x20 else bytes([c]).decode("cp437")
                    for c in ctx)
    print("%d Dateien, %d Byte" % (len(files), total))
    print("%-6s %-8s %-9s %s" % ("BYTE", "ANZAHL", "CP437", "KONTEXT"))
    for b in sorted(hist, key=lambda x: -hist[x]):
        try:
            cp = bytes([b]).decode("cp437")
        except Exception:
            cp = "?"
        note = {0x3C: "-> \u201e", 0x3E: "-> \u201c", 0x40: "-> \\n",
                0xF0: "-> {/rot}", 0xF1: "-> {rot}", 0xF2: "-> {gelb}", 0xF3: "-> {gruen}",
                0xF4: "-> {braun}"}.get(b, "")
        print("0x%02X  %-8d %-4s %-4s %s"
              % (b, hist[b], repr(cp)[1:-1], note, beispiel[b]))
    # CP437-Umlaute sind erwartbar und keine Auffaelligkeit
    ERWARTET = {0x81, 0x84, 0x8E, 0x94, 0x99, 0x9A, 0xE1, 0x0A, 0x0D}
    offen = [b for b in hist if b not in SPECIAL and b not in ERWARTET
             and not (0x20 <= b < 0x7F)]
    if offen:
        print("\nNicht erklaert - bitte melden: "
              + ", ".join("0x%02X (%dx)" % (b, hist[b]) for b in sorted(offen)))
    else:
        print("\nAlle Bytes durch CP437 + Sondertabelle erklaert.")


# --------------------------------------------------------------------------
# ltx / unltx
# --------------------------------------------------------------------------

def cmd_ltx(a):
    files = _files(a.src, ".LTX")
    os.makedirs(a.out, exist_ok=True)
    for p in files:
        blob = open(p, "rb").read()
        parts, trailing = split_strings(blob)
        texte = [decode(s) for s in parts]
        stem = os.path.splitext(os.path.basename(p))[0]
        d = {"quelle": os.path.basename(p), "trailing_null": trailing,
             "texte": texte}
        with open(os.path.join(a.out, stem + ".json"), "w",
                  encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, indent=1)
        with open(os.path.join(a.out, stem + ".txt"), "w",
                  encoding="utf-8") as f:
            for i, t in enumerate(texte):
                f.write("[%d]\n%s\n\n" % (i, t))
        # Selbstkontrolle
        if join_strings([encode(t) for t in texte], trailing) != blob:
            print("  ! %s: Rueckkodierung weicht ab" % p, file=sys.stderr)
        print("%-16s %4d Texte" % (os.path.basename(p), len(texte)))


def cmd_unltx(a):
    with open(a.src, encoding="utf-8") as f:
        d = json.load(f)
    blob = join_strings([encode(t) for t in d["texte"]],
                        d.get("trailing_null", True))
    with open(a.out, "wb") as f:
        f.write(blob)
    print("%s geschrieben (%d Byte, %d Texte)"
          % (a.out, len(blob), len(d["texte"])))


# --------------------------------------------------------------------------
# inf
# --------------------------------------------------------------------------

def cmd_inf(a):
    for p in _files(a.src, ".INF"):
        blob = open(p, "rb").read()
        n = len(blob) // 256
        eintraege = []
        for i in range(n):
            rec = blob[i * 256:(i + 1) * 256]
            x, y = struct.unpack_from("<hh", rec, 0)
            if x == -1 and y == -1:
                continue
            txt = decode(rec[4:].split(b"\x00")[0])
            eintraege.append({"x": x, "y": y, "text": txt})
        print("== %s: %d von %d Feldern belegt"
              % (os.path.basename(p), len(eintraege), n))
        for e in eintraege[:a.limit]:
            print("  (%3d,%3d) %s" % (e["x"], e["y"],
                                      e["text"].replace("\n", " / ")))
        if a.out:
            os.makedirs(a.out, exist_ok=True)
            stem = os.path.splitext(os.path.basename(p))[0]
            with open(os.path.join(a.out, stem + ".json"), "w",
                      encoding="utf-8") as f:
                json.dump(eintraege, f, ensure_ascii=False, indent=1)


# --------------------------------------------------------------------------
# map  (MAD + CYB)
# --------------------------------------------------------------------------

def parse_mad(blob):
    w, h = struct.unpack_from("<HH", blob, 0)
    if 4 + 2 * w * h != len(blob):
        raise ValueError("MAD: %dx%d passt nicht zu %d Byte (erwartet %d)"
                         % (w, h, len(blob), 4 + 2 * w * h))
    grid, extra = [], []
    for y in range(h):
        grid.append(list(blob[4 + 2 * (y * w + x)] for x in range(w)))
        extra.append(list(blob[5 + 2 * (y * w + x)] for x in range(w)))
    return {"w": w, "h": h, "kacheln": grid, "zweitbyte": extra}


def parse_cyb(blob):
    return [{"modell": blob[i * 3], "richtung": blob[i * 3 + 1] & 0x03,
             "rest": blob[i * 3 + 2]}
            for i in range(len(blob) // 3)]


def load_model_tables(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)["tabellen"]


def cmd_map(a):
    mad = parse_mad(open(a.src, "rb").read())
    cyb = parse_cyb(open(a.cyb, "rb").read()) if a.cyb else None
    tab = None
    if a.modelle is not None and a.tabelle is not None:
        tab = load_model_tables(a.modelle)[a.tabelle]["eintraege"]
    print("%s  %d x %d Felder" % (os.path.basename(a.src), mad["w"], mad["h"]))
    benutzt = sorted({v for row in mad["kacheln"] for v in row})
    print("verwendete Kachelindizes (%d): %s"
          % (len(benutzt), " ".join("%02X" % v for v in benutzt)))
    z = sorted({v for row in mad["zweitbyte"] for v in row})
    print("Zweitbytes (%d): %s" % (len(z), " ".join("%02X" % v for v in z)))
    if cyb:
        print("CYB: %d Eintraege" % len(cyb))
        for v in benutzt:
            if v < len(cyb):
                c = cyb[v]
                nm = ""
                if tab and c["modell"] < len(tab):
                    nm = "  " + tab[c["modell"]]
                print("  Kachel %02X -> Modell %3d, Eingang %s%s"
                      % (v, c["modell"], "NOSW"[c["richtung"]], nm))
    print()
    for row in mad["kacheln"]:
        print("".join("." if v == 0 else
                      "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"[v % 36]
                      for v in row))
    if a.out:
        with open(a.out, "w") as f:
            json.dump({"mad": mad, "cyb": cyb}, f, indent=1)
        print("\n%s geschrieben" % a.out)


# --------------------------------------------------------------------------

def _files(src, ext):
    if os.path.isdir(src):
        return sorted(os.path.join(src, f) for f in os.listdir(src)
                      if f.upper().endswith(ext))
    return [src]


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    p = sub.add_parser("scan", help="Bytebelegung der LTX-Dateien zaehlen")
    p.add_argument("src")
    p.set_defaults(fn=cmd_scan)

    p = sub.add_parser("ltx", help="LTX -> JSON + TXT")
    p.add_argument("src")
    p.add_argument("-o", "--out", default="texte")
    p.set_defaults(fn=cmd_ltx)

    p = sub.add_parser("unltx", help="JSON -> LTX")
    p.add_argument("src")
    p.add_argument("-o", "--out", required=True)
    p.set_defaults(fn=cmd_unltx)

    p = sub.add_parser("inf", help="INF -> Automap-Beschriftung")
    p.add_argument("src")
    p.add_argument("-o", "--out")
    p.add_argument("--limit", type=int, default=100)
    p.set_defaults(fn=cmd_inf)

    p = sub.add_parser("map", help="MAD (+CYB) auswerten")
    p.add_argument("src")
    p.add_argument("--cyb")
    p.add_argument("--modelle", help="modelltabellen.json (Modelltabelle des Originals)")
    p.add_argument("--tabelle", type=int, help="Index der Modelltabelle")
    p.add_argument("-o", "--out")
    p.set_defaults(fn=cmd_map)

    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
