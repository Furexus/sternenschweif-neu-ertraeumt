"""Kampffigur Packesel (pack_donkey, A127): eigene Grafik, kein Originalmaterial. Belegt wie die Raubkatzen des Originals sein Feld
und das dahinter; Bezugspunkt = Mitte des vorderen Felds.

    python tools/esel_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
    python tools/esel_grafik.py --symbole                              (Symbol zum Kaufen und in der grauen Leiste)
"""
import functools
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, gerollt, norm, skaliert, v

GROSS = 1.0
FELL, HELL, DUNKEL, AUGE, MAUL, HUF, DECKE, SACK, HOLZ, SEIL, BLITZ = range(11)
STIL = Stil(140, 132, 70, 90, [
    {"farben": ["1c1c20", "343438", "4d4d51", "696965", "86827d", "a29e96", "beb6ae"], "rau": 0.08, "glanz": 0.02},
    {"farben": ["514d49", "827d75", "aea69a", "d7cfc3", "efebe3"], "rau": 0.04, "gewicht": 1.3},
    {"farben": ["0c0808", "1c1818", "302c2c", "494141"], "rau": 0.06, "gewicht": 1.3},
    {"farben": ["080404", "1c1008"], "gewicht": 4.0},
    {"farben": ["411014", "8a3438", "ba6d69"], "gewicht": 1.6},
    {"farben": ["0c0804", "1c1410", "342820"], "gewicht": 1.4},
    {"farben": ["2c0808", "590c0c", "861818", "ae3024", "cf5538"], "gewicht": 1.2},
    {"farben": ["34240c", "5d4520", "86693c", "ae925d", "cfba86"], "rau": 0.07, "gewicht": 1.2},
    {"farben": ["201004", "412408", "693c14", "8e5928"], "gewicht": 1.3},
    {"farben": ["45341c", "867149", "c3ae7d"], "gewicht": 1.8, "zugabe": 0.05},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.6)

GRUND = dict(wurzel=0.0, hoch=0.0, neigen=0.0, drehen=0.0, kippen=0.0, hals=0.0, kopf_neigen=34.0, kopf_drehen=0.0, maul=0.0, ohren=0.0,
             schwanz=0.0, vorn_l=(3.4, 0.5, 0.0), vorn_r=(-3.4, -1.5, 0.0), hinten_l=(3.4, -19.5, 0.0), hinten_r=(-3.4, -17.0, 0.0))
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    becken = v(0, -17 + p["wurzel"], 19.5 + p["hoch"])
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    # Rumpf: runder Bauch mit hellem Unterbauch, dunkler Aalstrich
    m.ell(t(0, 0, 0.2), (5.0, 5.6, 5.4), FELL, R)
    m.ell(t(0, 8, -0.3), (5.7, 8.5, 5.7), FELL, R)
    m.ell(t(0, 15.5, 0.5), (4.8, 5.2, 5.9), FELL, R)
    m.ell(t(0, 8, -3.2), (4.6, 8.0, 3.4), HELL, R)
    m.kegel(t(0, -3, 5.0), t(0, 18, 5.8), 0.9, 0.9, DUNKEL)
    s = p["schwanz"]
    m.horn([t(0, -5, 3.5), t(s * 0.6, -7.5, 0), t(s, -7.5, -6)], 0.9, 0.6, FELL)
    m.ell(t(s * 1.1, -7.5, -8), (1.2, 1.2, 2.6), DUNKEL, R)
    # Packsattel: Decke, Holzbock, zwei Saecke, Rolle, Gurte
    m.ell(t(0, 8.5, 1.6), (6.2, 6.4, 5.2), DECKE, R)
    for y in (5.0, 12.0):
        for seite in (1, -1):
            m.kegel(t(seite * 2.6, y, 5.6), t(-seite * 1.4, y, 10.4), 0.7, 0.6, HOLZ)
    for seite in (1, -1):
        m.ell(t(seite * 7.0, 8.4, 1.0), (3.4, 5.4, 5.2), SACK, R)
        m.ell(t(seite * 6.4, 8.4, 5.8), (1.8, 2.6, 1.7), SACK, R)
        m.kegel(t(seite * 6.2, 5.6, 5.0), t(seite * 6.2, 11.2, 5.0), 0.7, 0.7, SEIL)
        m.kegel(t(seite * 10.2, 8.4, 3.6), t(seite * 9.8, 8.4, -2.4), 0.5, 0.5, SEIL)
    m.kegel(t(-4.6, 8.5, 8.2), t(4.6, 8.5, 8.2), 2.7, 2.7, DECKE)
    for x in (-2.6, 2.6):
        m.ell(t(x, 8.5, 8.2), (0.6, 3.0, 3.0), SEIL, R)
    # Beine: schlank, helle Innenseite, dunkle Fesseln
    for vorn in (True, False):
        for s, seite in ((1, "l"), (-1, "r")):
            fuss = v(*p[("vorn_" if vorn else "hinten_") + seite]) + v(0, 0, 1.4)
            oben = t(s * 3.2, 16.5 if vorn else 0.0, -1.5)
            knie, fuss = gelenk(oben, fuss, 9.0, 8.6, norm(R @ v(0, 0.6 if vorn else -0.9, 0)))
            m.muskel(oben, knie, 3.3 if vorn else 3.8, 2.5, 1.6, FELL)
            m.muskel(knie, fuss, 1.6, 1.4, 1.15, FELL)
            m.ell(knie, (1.7, 1.7, 1.6), FELL)
            m.kegel(fuss + v(0, 0, 1.4), fuss + v(0, 0, 0.6), 1.3, 1.4, DUNKEL)
            m.ell(fuss + v(0, 0.5, -0.4), (1.5, 1.8, 1.1), HUF)
    # Hals mit Stehmaehne, langer Kopf mit heller Schnauze, lange Ohren
    H = drehung(p["neigen"] * 0.6 + p["hals"], p["drehen"] * 0.8 + p["kopf_drehen"] * 0.5, p["kippen"] * 0.5)
    ansatz = t(0, 17.5, 2.6)

    def h(x, y, z):
        return ansatz + H @ v(x, y, z)
    m.muskel(h(0, 0, 0), h(0, 7.0, 9.0), 4.4, 3.5, 2.8, FELL)
    for i in range(7):
        m.ell(h(0, -2.2 + i * 1.25, 4.4 + i * 1.35), (0.8, 1.2, 1.9), DUNKEL, H)
    K = drehung(p["neigen"] * 0.4 + p["hals"] * 0.4 + p["kopf_neigen"], p["drehen"] + p["kopf_drehen"], p["kippen"] * 0.5)
    kopf = h(0, 7.6, 10.2)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.ell(k(0, 0.6, 0), (3.1, 3.7, 3.5), FELL, K)
    m.kegel(k(0, 2.5, -0.3), k(0, 8.4, -1.1), 2.8, 1.9, FELL)
    m.ell(k(0, 9.8, -1.2), (2.2, 2.4, 2.1), HELL, K)
    auf = p["maul"]
    if auf > 0.1:
        m.ell(k(0, 9.0, -2.9 - auf), (1.4, 2.6, 0.5 + auf), MAUL, K)
    m.kegel(k(0, 3.5, -2.2 - 0.5 * auf), k(0, 9.4, -2.7 - 2.2 * auf), 1.8, 1.2, HELL)
    m.ell(k(0, 1.5, 3.2), (1.0, 2.0, 1.0), DUNKEL, K)
    # Halfter
    m.ell(k(0, 6.6, -0.9), (2.7, 0.55, 2.9), SEIL, K)
    o = p["ohren"]
    for s in (1, -1):
        m.ell(k(s * 2.4, 3.0, 1.1), (1.0, 1.1, 1.0), HELL, K)
        m.ell(k(s * 2.8, 3.1, 1.1), (0.75, 0.85, 0.75), AUGE, K)
        m.ell(k(s * 1.0, 11.6, -0.6), (0.45, 0.5, 0.6), MAUL, K)
        spitze = k(s * (3.6 + o * 1.5), -2.6 - o * 5.0, 11.6 - o * 5.0)
        m.horn([k(s * 1.7, -0.8, 2.6), k(s * (3.2 + o), -1.2 - o * 2, 7.4 - o * 2), spitze], 1.7, 0.7, FELL)
        m.ell(spitze, (0.8, 0.8, 1.2), DUNKEL)
    fellmuster(m, R, becken)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    a, b = figur3d.diagonalgang(weg, gesamt, 4.0)
    feld = FELD / GROSS
    d = dict(wurzel=weg * feld, hoch=0.2 * (a[1] + b[1]), drehen=(a[0] - b[0]) * 3, hals=(a[1] + b[1]) * 1.2, kopf_neigen=36,
             ohren=0.15 + 0.05 * (a[1] - b[1]), schwanz=(a[0] - b[0]) * 2)
    for name, (ort, hoch) in (("vorn_r", a), ("hinten_l", a), ("vorn_l", b), ("hinten_r", b)):
        x, y, _ = GRUND[name]
        d[name] = (x, y + ort * feld, hoch)
    return d


SCHREIT = dict(hals=8, kopf_neigen=-14, maul=1.5, ohren=0.9, neigen=-2, schwanz=3)
SCHEUT = dict(wurzel=-3, neigen=-12, hoch=1.0, hals=10, kopf_neigen=10, kopf_drehen=-18, maul=0.7, ohren=0.8, schwanz=4,
              vorn_l=(3.8, 0, 4), vorn_r=(-3.8, -1, 2.5))
STEIGT = dict(wurzel=-3, neigen=-26, hoch=1.4, hals=8, kopf_neigen=14, maul=1.0, ohren=0.9, schwanz=5, vorn_l=(3.8, 4, 13), vorn_r=(-3.8, 3, 9),
              hinten_l=(4, -18, 0), hinten_r=(-4, -16, 0))
DUCKT = dict(wurzel=-3, neigen=4, hoch=-1.5, hals=-18, kopf_neigen=44, kopf_drehen=16, ohren=1.0)
SACKT = dict(hoch=-9, neigen=5, hals=-14, kopf_neigen=34, maul=0.7, ohren=0.9, vorn_l=(4.6, 6, 0), vorn_r=(-4.6, 4, 0), hinten_l=(4.6, -12, 0),
             hinten_r=(-4.6, -11, 0))
LIEGT = dict(SACKT, neigen=0, hoch=-8, hals=-62, kopf_neigen=20, vorn_l=(2.6, 8, 5), vorn_r=(-2.6, 2, 5), hinten_l=(2.6, -10, 3), hinten_r=(-2.6, -18, 3))


def sterben(i):
    """12 Bilder: Schrei, Straucheln, auf die Seite"""
    if i < 5:
        return koerper([misch({}, SCHREIT, 0.6), SCHREIT, dict(SCHREIT, kippen=-10), misch(SCHREIT, SACKT, 0.6), SACKT][i])
    return gerollt(koerper(misch(SACKT, LIEGT, min(1, (i - 4) / 3))), [18, 46, 76, 68, 74, 74, 74][i - 5], 9)


FIGUR = Figur("pack_donkey", "esel_animationen.gif", STIL, koerper, gang,
              angriff=[SCHEUT, STEIGT, SCHREIT, misch({}, SCHREIT, 0.5)],
              parade=[misch({}, SCHEUT, 0.6), SCHEUT, DUCKT, misch({}, DUCKT, 0.4)],
              treffer=[misch({}, SCHREIT, 0.6), STEIGT, SCHREIT, misch({}, SCHREIT, 0.4)],
              sterben=sterben, tod=12, marken_tod={6: 12}, felder=(1, 2), skript="esel_grafik.py", sprite_id=24,
              portrait=(dict(maul=0.0, kopf_neigen=24), "s", 1.5, -16, -56), blitz=dict(mat=BLITZ, radius=14, hoch=26, unten=3, mitte=-7), tafel=(156, 136, 92))


def male(auftrag):
    return FIGUR.male(auftrag)


def symbole():
    """Symbol zum Kaufen (24 x 24, wie die Icons des Originals auf Schwarz) und das kleine der grauen Leiste (Hud)"""
    ziel = Path(__file__).resolve().parent.parent / "godot/assets/eigen/ui"

    def bild(blick, faktor, licht):
        FIGUR.portrait = (dict(kopf_neigen=24), blick, faktor, 0, 0)
        farben, deckung, _, _ = FIGUR.bild_portrait()
        ys, xs = np.nonzero(deckung)
        farben = np.clip(farben * np.array(licht), 0, 255)
        return Image.fromarray(np.dstack([farben, deckung * 255]).astype(np.uint8), "RGBA").crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    # Kaufen: der Kopf auf Schwarz
    kopf = Image.new("RGBA", (24, 24), (0, 0, 0, 255))
    kopf.alpha_composite(bild("sw", 1.0, (1.55, 1.45, 1.35)).crop((0, 0, 23, 24)), (1, 0))
    kopf.save(ziel / "icons/901.png")
    # Leiste: der ganze Esel, bräunlich und dunkel umrandet, damit er sich vom Stein abhebt
    esel = bild("e", 0.31, (1.5, 1.2, 0.95))
    klein = Image.new("RGBA", (esel.width + 2, esel.height + 2))
    schatten = Image.new("RGBA", esel.size, (24, 16, 12, 255))
    schatten.putalpha(esel.getchannel("A"))
    for ort in ((0, 1), (2, 1), (1, 0), (1, 2)):
        klein.alpha_composite(schatten, ort)
    klein.alpha_composite(esel, (1, 1))
    (ziel / "hud").mkdir(parents=True, exist_ok=True)
    klein.save(ziel / "hud/pack_donkey.png")
    pfeile(ziel, klein)


def pfeile(ziel, esel):
    """Pfeile zum Aus- und Einklappen des Eselfachs im Inventar: gelbes Dreieck wie die übrigen Pfeile, nur breiter, mit dem Esel darin"""
    breite, hoehe = 24, 64
    raus = Image.new("RGBA", (breite, hoehe))
    for y in range(hoehe):
        halb = min(y, hoehe - 1 - y) + 1
        raus.paste((255, 255, 0, 255), (0, y, round(breite * halb / (hoehe / 2)), y + 1))
    rein = raus.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    oben = (hoehe - esel.height) // 2
    for bild, x, name in ((raus, 1, "out"), (rein, breite - esel.width - 1, "in")):
        bild.alpha_composite(esel, (x, oben))
        bild.save(ziel / f"character_screen/donkey_arrow_{name}.png")


if __name__ == "__main__":
    if "--symbole" in sys.argv:
        symbole()
    else:
        FIGUR.programm(male, __doc__)
