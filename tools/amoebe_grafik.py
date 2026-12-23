"""Kampffigur Riesenamoebe (giant_amoeba): eigene Grafik, kein Originalmaterial. Ein Feld, Bezugspunkt = dessen Mitte.

    python tools/amoebe_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, skaliert, v

GROSS = 1.0
SCHLEIM, HELL, KERN, KERNLICHT, BLASE, KNOCHEN, HOEHLE, BLITZ = range(8)
STIL = Stil(120, 104, 60, 72, [
    {"farben": ["1c2008", "303810", "495518", "657524", "829638", "a2b651", "c7d379", "eff3b2"], "glanz": 0.5},
    {"farben": ["495518", "6d7d28", "92a241", "bac769", "e3e7a2"], "glanz": 0.5, "zugabe": 0.05},
    {"farben": ["0c1c14", "14341c", "204d24", "346d2c"], "gewicht": 1.3, "glanz": 0.4},
    {"farben": ["d37d10", "f3b230", "ffeb8a"], "gewicht": 2.0, "leuchtet": True},
    {"farben": ["aed34d", "dff38a", "ffffe3"], "gewicht": 2.0, "zugabe": 0.1, "ohne_rand": True},
    {"farben": ["696938", "a2a265", "d3d39a", "f7f7d3"], "gewicht": 1.8, "zugabe": 0.05},
    {"farben": ["142404", "1c300c"], "gewicht": 2.5},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.3)

# puls verschiebt die Wellen des Schleims; arm streckt Scheinfuesse nach vorn, welle hebt den Leib davor
GRUND = dict(vorn=0.0, hinten=0.0, hoehe=1.0, breite=1.0, puls=0.0, arm=0.0, welle=0.0, neigen=0.0)
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    b, h = p["breite"], p["hoehe"]

    def ort(x, y, z):
        t = min(1, max(0, (y + 9) / 18))
        return v(x * b, y * b + p["hinten"] + (p["vorn"] - p["hinten"]) * t + z * p["neigen"], z * h)
    # Fladen mit gelapptem Rand, darauf der bucklige Leib
    for i in range(11):
        a = 2 * math.pi * i / 11
        r = 9.2 + 1.7 * math.sin(3 * a + p["puls"]) + 1.0 * math.sin(5 * a - p["puls"] * 1.3)
        m.ell(ort(r * math.sin(a), r * math.cos(a), 1.3), (3.8, 3.8, 1.9), SCHLEIM if i % 3 else HELL)
    m.ell(ort(0, 0, 3.4), (10.2 * b, 10.2 * b + (p["vorn"] - p["hinten"]) * 0.4, 4.6 * h), SCHLEIM)
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.5
        q = 1 + 0.16 * math.sin(p["puls"] + i * 2.1)
        m.ell(ort(3.6 * math.sin(a), 3.6 * math.cos(a), 6.4), (6.2 * q, 6.2 * q, 6.2 * h), SCHLEIM)
    for i in range(7):  # ein glatter Buckel, der sich nach oben verjuengt und mit der Welle aufrichtet
        t = i / 6
        r = 8.2 - 3.0 * t * t
        m.ell(ort(0, 2.5 * t * t * p["welle"] - 0.4, 6 + t * (6.5 + 8 * p["welle"])), (r, r, 4.6 * h), SCHLEIM)
    # Kern, der dunkel durchschimmert, mit glimmendem Punkt
    m.ell(ort(-0.6, 4.2 + 2 * p["welle"], 11.4 + p["welle"] * 7), (3.7, 3.6, 3.7 * min(h, 1)), KERN)
    m.ell(ort(-0.7, 7.0 + 2 * p["welle"], 12.4 + p["welle"] * 7), (1.5, 1.5, 1.5), KERNLICHT)
    # halb verdaute Beute: ein Schaedel und ein Knochen
    s = ort(6.0, 6.0, 6.6)
    m.ell(s, (2.7, 2.7, 2.6), KNOCHEN)
    m.ell(s + v(0.4, 1.6, -2.0), (1.8, 1.5, 1.4), KNOCHEN)
    for x in (-0.6, 1.5):
        m.ell(s + v(x, 2.4, -0.1), (0.75, 0.6, 0.8), HOEHLE)
    m.kegel(ort(-7.5, 0.0, 6.6), ort(-10.8, 4.0, 10.0), 0.9, 0.9, KNOCHEN)
    m.ell(ort(-11.0, 4.4, 10.4), (1.4, 1.4, 1.4), KNOCHEN)
    # Blasen
    for i, (x, y, z) in enumerate(((-6.8, 5.4, 7.0), (2.6, -5.0, 12.0), (7.6, -3.6, 8.4), (-4.4, -7.4, 9.0), (1.2, 8.8, 6.0))):
        g = 1.0 + 0.5 * math.sin(p["puls"] * 1.5 + i * 1.7)
        m.ell(ort(x, y, z + g), (g, g, g), BLASE)
    # Scheinfuesse
    if p["arm"] > 0.05:
        for x, hoch, lang in ((-5.5, 12, 0.85), (0, 19, 1.0), (5.5, 13, 0.8)):
            l = p["arm"] * lang
            spitze = ort(x * 0.6, 6, 6) + v(0, 19 * l, 3 + hoch * (1 - p["arm"]) * 0.8)
            m.horn([ort(x * 0.7, 3, 9), ort(x, 6, 9) + v(0, 8 * l, hoch * l), spitze], 4.2, 1.9, SCHLEIM)
            m.ell(spitze, (2.3, 2.3, 2.1), HELL)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    feld = FELD / GROSS
    ganz = math.floor(weg + 1e-6)
    t = weg - ganz
    glatt = lambda x: (lambda c: c * c * (3 - 2 * c))(min(1, max(0, x)))
    vorn, hinten = ganz + glatt(t / 0.6), ganz + glatt((t - 0.35) / 0.65)
    return dict(vorn=vorn * feld, hinten=hinten * feld, hoehe=1 - 0.28 * (vorn - hinten), puls=weg * 5)


BAEUMT = dict(welle=0.6, hoehe=1.1, breite=0.9, puls=1.5, hinten=-1, vorn=-2)
HOCH = dict(welle=1.0, hoehe=1.2, breite=0.82, puls=3.0, vorn=-1, arm=0.3)
SCHLAEGT = dict(welle=0.3, arm=0.75, puls=4.0, vorn=4, neigen=0.3)
GREIFT = dict(arm=1.0, hoehe=0.85, puls=5.0, vorn=6, neigen=0.25)
WEICHT = dict(hoehe=0.62, breite=1.14, puls=2.0, vorn=-3, hinten=-2)


def zerflossen(anteil):
    """Tot: der Schleim zerlaeuft, Kern und Knochen bleiben liegen"""
    return koerper(dict(hoehe=1 - 0.80 * anteil, breite=1 + 0.42 * anteil, puls=6 + anteil * 3))


def sterben(i):
    """11 Bilder: Aufwallen, Zittern, Zerlaufen"""
    if i < 4:
        return koerper([BAEUMT, HOCH, dict(BAEUMT, puls=4.5, breite=1.0), dict(HOCH, puls=6, arm=0.0)][i])
    return zerflossen([0.15, 0.4, 0.62, 0.8, 0.92, 1.0, 1.0][i - 4])


FIGUR = Figur("giant_amoeba", "riesenamoebe_animationen.gif", STIL, koerper, gang,
              angriff=[BAEUMT, misch(BAEUMT, HOCH, 0.8), HOCH, SCHLAEGT, GREIFT, misch({}, SCHLAEGT, 0.35)],
              parade=[misch({}, WEICHT, 0.6), WEICHT, dict(WEICHT, puls=3.5), misch({}, WEICHT, 0.4)],
              treffer=[misch({}, BAEUMT, 0.7), WEICHT, HOCH, misch({}, WEICHT, 0.4)],
              sterben=sterben, tod=11, marken_tod={5: 12}, felder=(1, 1), skript="amoebe_grafik.py", sprite_id=29,
              portrait=({}, "sw", 1.35, -17, -33), blitz=dict(mat=BLITZ, radius=13, hoch=17, unten=2, mitte=0), tafel=(132, 100, 66), mass=4)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
