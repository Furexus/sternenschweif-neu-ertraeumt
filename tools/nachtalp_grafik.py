"""Kampffigur Nachtalp (nightmare): schwebendes Geistwesen, das sich von Lebensenergie naehrt. Eigene Grafik, kein
Originalmaterial. Ein Feld, Bezugspunkt = dessen Mitte. Halb durchsichtig und wabernd wird er erst im Kampf (Shader).

    python tools/nachtalp_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math
import random

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, gelenk, norm, skaliert, v

GROSS = 1.0
NEBEL, DUNKEL, HAUT, KRALLE, AUGE, MAUL, LICHT, BLITZ = range(8)
STIL = Stil(152, 136, 76, 100, [
    {"farben": ["18143d", "2c2861", "45458a", "656db2", "8a9ed3", "b6cfef"], "glanz": 0.05},
    {"farben": ["0c0820", "18143d", "28245d", "3d3d7d"]},
    {"farben": ["34385d", "596189", "828eb2", "b2bed7", "e3ebfb"], "gewicht": 1.2, "zugabe": 0.05},
    {"farben": ["596596", "8a9ec3", "d3e3f3"], "gewicht": 1.5},
    {"farben": ["c300e3", "f361ff", "ffdbff"], "gewicht": 5.0, "leuchtet": True},
    {"farben": ["080010", "200028"], "gewicht": 2.0},
    {"farben": ["8210a2", "c341e3", "f3a2ff"], "gewicht": 1.8, "leuchtet": True, "ohne_rand": True},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.6)

GRUND = dict(wurzel=0.0, hoch=15.0, neigen=16.0, drehen=0.0, kippen=0.0, hand_l=(8.5, 10.0, 4.0), hand_r=(-8.5, 11.0, 6.5),
             ell_l=(1.0, -0.4, 0.3), ell_r=(-1.0, -0.4, 0.3), kopf_neigen=10.0, kopf_drehen=0.0, maul=0.5, schweif=4.0, welle=0.0, gross=1.0)
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    mitte = v(0, p["wurzel"], p["hoch"])
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return mitte + R @ v(x, y, z)
    # Leib: nach unten in Fetzen auslaufender Nebel
    m.ell(t(0, 0, 7.0), (6.0, 4.0, 4.4), NEBEL, R)
    m.ell(t(0, -0.4, 3.0), (4.8, 3.6, 4.4), NEBEL, R)
    m.ell(t(0, 1.6, 6.0), (3.0, 3.0, 3.6), DUNKEL, R)
    unten = v(p["schweif"], p["wurzel"] - 7.5, 2.0)
    for i in range(11):
        w = 2 * math.pi * i / 11
        a = t(3.8 * math.sin(w), 3.0 * math.cos(w), 1.5)
        lang = 0.72 + 0.28 * math.sin(i * 2.3 + p["welle"])
        ziel = a + (unten + v(5.0 * math.sin(w), 3.8 * math.cos(w), 0) - a) * lang
        bauch = (a + ziel) / 2 + v(2.0 * math.sin(p["welle"] + i), 1.6 * math.cos(p["welle"] + i * 1.7), 0)
        m.horn([a, bauch, ziel], 2.6, 0.4, NEBEL if i % 3 else DUNKEL)
    # Kapuze aus Dunst, darin ein hageres Gesicht
    K = R @ drehung(p["kopf_neigen"] - p["neigen"], p["kopf_drehen"], 0)
    kopf = t(0, 3.0, 13.4)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 0.4, 8), k(0, -1.2, -0.4), 3.6, 3.4, NEBEL)
    m.ell(k(0, -1.4, 1.2), (4.3, 3.9, 4.4), NEBEL, K)
    m.horn([k(0, -2.4, 4.0), k(0, -5.0, 6.0), k(p["schweif"] * 0.3, -9.0, 5.0)], 2.8, 0.4, NEBEL)
    m.ell(k(0, 1.2, 0.6), (2.9, 2.3, 3.4), DUNKEL, K)
    m.ell(k(0, 1.9, 0.6), (2.3, 2.0, 2.9), HAUT, K)
    auf = p["maul"]
    m.ell(k(0, 3.3, -1.6 - 0.5 * auf), (0.7 + 0.35 * auf, 0.9, 0.6 + 1.5 * auf), MAUL, K)
    for s in (1, -1):
        m.ell(k(s * 1.15, 3.3, 1.2), (0.95, 0.8, 0.95), MAUL, K)
        m.ell(k(s * 1.15, 3.9, 1.2), (0.6, 0.6, 0.55), AUGE, K)
    # duerre, zu lange Arme
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * 5.4, 0.2, 8.6)
        hin = R @ norm(v(*p["ell_" + seite]))
        ell, hand = gelenk(schulter, t(*p["hand_" + seite]), 8.0, 8.4, hin)
        m.kegel(schulter, ell, 2.3, 1.5, NEBEL)
        m.horn([ell - norm(hand - ell), ell + v(0, 0, -3), ell + v(0, -1.5, -7.5)], 1.7, 0.35, NEBEL)
        m.kegel(ell, hand, 1.2, 0.9, HAUT)
        u = norm(hand - ell)
        quer = norm(np.cross(u, hin))
        m.ell(hand + u * 0.6, (1.3, 1.3, 1.3), HAUT)
        for f in (-1, 0, 1):
            g = hand + u * 1.2 + quer * f * 0.9
            m.horn([g, g + norm(u + quer * f * 1.0) * 3.4, g + norm(u + quer * f * 0.75 - hin * 0.5) * 7.0], 0.55, 0.25, KRALLE)
    return skaliert(m, GROSS * p["gross"])


def gang(weg, gesamt):
    return dict(wurzel=weg * FELD / GROSS, neigen=30, hoch=15.0 + 1.6 * math.sin(math.pi * weg), welle=weg * 4, schweif=4 - 5 * math.sin(math.pi * weg), hand_l=(7, 11, 5), hand_r=(-7, 11, 7))


BAEUMT = dict(neigen=-10, hoch=19, hand_l=(12, 5, 15), hand_r=(-12, 5, 15), maul=1.3, kopf_neigen=-10, welle=1.5)
GREIFT = dict(neigen=36, hoch=15, wurzel=4, hand_l=(4, 15, 6), hand_r=(-4, 15, 6), maul=1.0, welle=3.0, schweif=-2)
SAUGT = dict(neigen=30, hoch=15, wurzel=4, hand_l=(5, 13, 8), hand_r=(-5, 13, 8), maul=1.6, kopf_neigen=4, welle=4.5, schweif=-4)
WEICHT = dict(neigen=-4, hoch=17, wurzel=-4, hand_l=(5, 7, 10), hand_r=(-5, 7, 8), kippen=14, maul=0.2, schweif=9, welle=2.0)
HEULT = dict(neigen=-22, hoch=17, hand_l=(13, 0, 11), hand_r=(-13, 0, 11), maul=1.8, kopf_neigen=-34, welle=5.0, schweif=-6)


def saugend(phase):
    """Lebensenergie stroemt in den offenen Mund"""
    m = koerper(dict(SAUGT, welle=4.5 + phase))
    for i in range(16):
        q = i / 15
        w = q * 7 + phase * 2
        m.ell(v(2.6 * q * math.cos(w), 14 + 13 * q, 27 - 9 * q + 2.2 * q * math.sin(w)), (1.25 - 0.4 * q,) * 3, LICHT)
    return m


def sterben(i):
    """12 Bilder: Aufheulen, dann verweht er; zurueck bleibt ein dunkler Fleck"""
    if i < 4:
        return koerper([misch({}, HEULT, 0.6), HEULT, dict(HEULT, welle=6.5, schweif=6), dict(HEULT, welle=8)][i])
    t = min(1, (i - 3) / 6)
    m = koerper(dict(HEULT, welle=8 + i, hoch=17 + 7 * t))
    zufall = random.Random(6)
    teile = []
    for mitte, achsen, mat in m.teile:
        if zufall.random() > t * 1.2:
            weg = v(zufall.uniform(-1, 1), zufall.uniform(-1, 1), zufall.uniform(-0.2, 1.2)) * 12 * t
            teile.append((mitte + weg, achsen * (1 - 0.6 * t), mat))
    for j in range(int(18 * t)):
        w, r = zufall.random() * 2 * math.pi, zufall.random() ** 0.6
        teile.append((v(6.5 * r * math.cos(w), 5.5 * r * math.sin(w), 0.3), np.diag([2.4, 2.4, 0.4]), DUNKEL if j % 4 else NEBEL))
    m.teile = teile
    return m


FIGUR = Figur("nightmare", "nachtalp_animationen.gif", STIL, koerper, gang,
              angriff=[misch({}, BAEUMT, 0.6), BAEUMT, GREIFT, functools.partial(saugend, 0.0), functools.partial(saugend, 1.5), misch({}, SAUGT, 0.35)],
              parade=[misch({}, WEICHT, 0.6), WEICHT, dict(WEICHT, kippen=20, welle=3), misch({}, WEICHT, 0.4)],
              treffer=[misch({}, HEULT, 0.6), HEULT, WEICHT, misch({}, HEULT, 0.3)],
              sterben=sterben, tod=12, marken_tod={5: 12}, felder=(1, 1), skript="nachtalp_grafik.py", sprite_id=47,
              portrait=(dict(maul=0.9, neigen=4), "s", 1.8, -16, -62), blitz=dict(mat=BLITZ, radius=10, hoch=26, unten=6, mitte=0),
              tafel=(140, 122, 92), mass=4)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
