"""MusicXML als SVG-Seiten rendern (Verovio), zum Ansehen im Browser. Kein PDF/Dorico noetig.

    python tools/musicxml_vorschau.py extracted/audio/musicxml/DISKMENU.musicxml -o extracted/audio/vorschau
    python tools/musicxml_vorschau.py ... --seiten 1-2

Schreibt <Name>_<Seite>.svg (und <Name>.html mit allen Seiten untereinander).
"""
import argparse
from pathlib import Path

import verovio


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("datei")
    ap.add_argument("-o", "--out", required=True)
    ap.add_argument("--seiten", default="1-3", help="z. B. 1-3 oder 2")
    a = ap.parse_args()
    tk = verovio.toolkit()
    tk.setOptions({"pageWidth": 2100, "pageHeight": 2970, "scale": 40, "adjustPageHeight": True,
                   "breaks": "auto"})
    tk.loadFile(a.datei)
    n = tk.getPageCount()
    lo, _, hi = a.seiten.partition("-")
    lo, hi = int(lo), int(hi or lo)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    name = Path(a.datei).stem
    teile = []
    for s in range(lo, min(hi, n) + 1):
        svg = tk.renderToSVG(s)
        (out / ("%s_%d.svg" % (name, s))).write_text(svg, encoding="utf-8")
        teile.append(svg)
    (out / (name + ".html")).write_text(
        "<!doctype html><meta charset=utf-8><body style='background:#fff'>" + "<hr>".join(teile), encoding="utf-8")
    print("%s: %d Seiten gesamt, %d gerendert -> %s" % (name, n, len(teile), out))


if __name__ == "__main__":
    main()
