# -*- coding: utf-8 -*-
"""karten_objekte.py - Objektcodes je Kartenfeld aus den 3D-Modellen.

Beim Ansehen/Anklicken eines Feldes zählt ein Objektcode. Der steckt im 3D-Modell: Flächen mit Flag 0x40 sind
einfarbige Trefferflächen, ihr Farbwert ist der Code (1 Tür, 2 Truhe, ab 100 ortsspezifisch; siehe
docs/formate/NLT_FORMATE_3D.md). Weg zum Feld: MAD-Kachel -> CYB-Eintrag (Modell-ID, Richtung) -> Modelltabelle der
Karte (nltmap.load_tables) -> .3D-Datei -> Codes.

Aufruf:
  python tools/karten_objekte.py PHEXTEMP
  python tools/karten_objekte.py FINSTER --tabelle BINGE1 --kacheln DBG/BINGE1.DBG
         (Dungeon 9: gleiche Karte wie Stadt 3, aber Modelltabelle BINGE1 und Kacheltabelle BINGE1.DBG - identisch
         mit BINGE1.CYB, die nur in der vollen STAR.DAT der CD gefüllt ist)
  python tools/karten_objekte.py FINSTER --alle   (auch Felder ohne Code)

Ausgabe: x, y, Kachel, Modell, Richtung, Codes (hex) – eine Zeile je Feld.
"""
import argparse
import os
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.insert(0, os.path.join(REPO, "tools"))
import nltmap  # noqa: E402
import nlt3d   # noqa: E402
import quellen  # noqa: E402

F_TREFFER = 0x40


def codes_von(pfad3d, datei, cache={}):
    """Objektcodes (Farbwerte der 0x40-Flächen) eines Modells."""
    if datei not in cache:
        p = os.path.join(pfad3d, datei)
        cs = set()
        if os.path.exists(p):
            modell, _ = nlt3d.load(p)
            for f in (modell or {}).get("faces", []):
                if f["flags"] & F_TREFFER and "farbe" in f:
                    cs.add(f["farbe"])
        cache[datei] = sorted(cs)
    return cache[datei]


def felder(name, tabelle=None, alle=False, root=None, kacheln=None):
    root = root or os.path.join(REPO, "extracted", "STAR")
    tables = nltmap.load_tables(str(quellen.EXE), str(quellen.STAR_DAT))
    basis = nltmap.ZUSATZ_KARTEN.get(name, name)
    if not os.path.exists(os.path.join(root, "CYB", basis + ".CYB")) and basis[-1:] in "AB":
        basis = basis[:-1]      # BINGE6A/6B teilen sich BINGE6.CYB
    mad = os.path.join(root, "MAD", name + ".MAD")
    w, h, tiles, subs = nltmap.read_mad(mad)
    cyb = nltmap.read_cyb(os.path.join(root, kacheln or os.path.join("CYB", basis + ".CYB")))
    modelle = tables[tabelle or basis]["modelle"]
    p3d = os.path.join(root, "3D")
    out = []
    for i, t in enumerate(tiles):
        mid, ri, _, _ = cyb[t]
        if mid + nltmap.CYB_MODELL_ID_VERSATZ < len(modelle):
            mid += nltmap.CYB_MODELL_ID_VERSATZ
        datei = modelle[mid] if 0 < mid < len(modelle) else ""
        cs = codes_von(p3d, datei) if datei else []
        if cs or alle:
            out.append((i % w, i // w, t, datei, nltmap.RICHTUNG[ri], cs, subs[i]))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("karte")
    ap.add_argument("--tabelle", help="andere Modelltabelle (z. B. BINGE1)")
    ap.add_argument("--kacheln", help="andere Kacheltabelle relativ zu extracted/STAR (z. B. DBG/BINGE1.DBG)")
    ap.add_argument("--alle", action="store_true")
    a = ap.parse_args()
    for x, y, t, datei, ri, cs, sub in felder(a.karte, a.tabelle, a.alle, kacheln=a.kacheln):
        print("(%2d,%2d) Kachel 0x%02X %-14s %-5s Codes %s%s" % (
            x, y, t, datei, ri, " ".join("0x%02x" % c for c in cs) or "-",
            "  Subloc %d" % sub if sub else ""))


if __name__ == "__main__":
    main()
