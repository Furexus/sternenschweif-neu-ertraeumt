"""Kampffigur Bergtroll (mountain_troll): bleich bis olivfarben, stark behaart, mit Baumstamm. Eigene Grafik, kein
Originalmaterial. Ein Feld, Bezugspunkt = dessen Mitte.

    python tools/bergtroll_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, gerollt, norm, skaliert, v

GROSS = 1.0
HAUT, HELL, HAAR, FELL, HOLZ, STEIN, AUGE, MAUL, ZAHN, BLITZ = range(10)
STIL = Stil(200, 176, 100, 120, [
    {"farben": ["34281c", "554530", "796545", "9a865d", "b6a279", "d3c099", "ebdfbe"], "rau": 0.05, "glanz": 0.06},
    {"farben": ["655538", "967d59", "be9e7d", "dfc3a2", "f7e7cb"], "zugabe": 0.05},
    {"farben": ["180c04", "30200c", "4d3418", "6d4d28", "8e6d41"], "rau": 0.15, "gewicht": 1.2},
    {"farben": ["1c1410", "382820", "594134", "7d6151", "a28a75"], "rau": 0.16},
    {"farben": ["1c1008", "38240c", "5d3c18", "82592c", "a27d45"], "rau": 0.10, "gewicht": 1.2},
    {"farben": ["34383d", "656d71", "9aa29e", "cbcfc7"], "gewicht": 1.4},
    {"farben": ["ffd300", "ffffa2"], "gewicht": 5.0},
    {"farben": ["200404", "59140c", "8a2c1c"], "gewicht": 1.5},
    {"farben": ["c3b68a", "f3ebc7", "ffffff"], "gewicht": 2.2, "ohne_rand": True},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.7)

# keule: Richtung des Stamms aus der rechten Hand
GRUND = dict(wurzel=0.0, becken=(0.0, -2.0, 15.0), neigen=20.0, drehen=0.0, kippen=0.0, fuss_l=(6.2, 2.0, 0.0), fuss_r=(-6.2, -1.5, 0.0),
             hand_l=(13.0, 7.5, -1.0), hand_r=(-13.0, 9.0, 1.0), ell_l=(1.0, -0.8, 0.0), ell_r=(-1.0, -0.8, 0.0), keule=(-0.25, 0.35, 1.0),
             kopf_neigen=6.0, kopf_drehen=0.0, maul=0.2)
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    becken = v(*p["becken"]) + v(0, p["wurzel"], 0)
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    # Rumpf: Wanst, gewaltiger Brustkorb, Buckel
    m.ell(t(0, 0, 0), (6.8, 5.8, 5.4), HAUT, R)
    m.ell(t(0, 1.6, 5.4), (7.8, 6.8, 6.4), HAUT, R)
    m.ell(t(0, 4.6, 4.4), (5.6, 4.6, 4.8), HELL, R)
    m.ell(t(0, 0, 13.4), (10.4, 6.8, 7.0), HAUT, R)
    m.ell(t(0, -3.4, 16.0), (8.4, 5.0, 5.6), HAUT, R)
    for s in (1, -1):
        m.ell(t(s * 4.2, 5.0, 12.8), (4.4, 2.8, 3.4), HAUT, R)
    for i in range(24):  # Haarbueschel auf Schultern und Ruecken
        w = -1.35 + 2.7 * (i % 8) / 7
        z = [19.5, 14.0, 8.5][i // 8] + 1.2 * math.sin(i * 2.1)
        r = [8.8, 9.0, 7.4][i // 8]
        a = t(r * math.sin(w), -6.6 * math.cos(w) - 0.6, z)
        m.horn([a, a + R @ v(1.4 * math.sin(w), -1.6, -1.6), a + R @ v(1.0 * math.sin(w), -1.4, -5.6)], 1.8, 0.35, HAAR)
    # Lendenschurz aus Fell mit Guertel und Knochen
    for i in range(16):
        w = 2 * math.pi * i / 16
        a = t(6.6 * math.sin(w), 5.8 * math.cos(w), 0.5)
        m.ell(a, (1.8, 1.8, 1.4), HAAR if i % 2 else FELL)
        m.kegel(a, a + v(0.8 * math.sin(w), 0.8 * math.cos(w), -7.0 + 1.6 * math.sin(i * 2.7)), 2.0, 1.3, FELL)
    m.kegel(t(-2.2, 6.8, 0.6), t(2.2, 6.8, 0.2), 0.7, 0.7, ZAHN)
    # Kopf: niedrige Stirn, riesige Nase, Hauer, Zottelhaar
    K = R @ drehung(p["kopf_neigen"] - p["neigen"], p["kopf_drehen"], 0)
    kopf = t(0, 5.6, 20.8)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 1, 16.5), k(0, -1, -0.6), 5.2, 4.4, HAUT)
    m.ell(k(0, 0, 0.6), (4.8, 4.8, 4.6), HAUT, K)
    m.ell(k(0, 2.4, -2.6), (4.5, 3.6, 2.9), HAUT, K)
    auf = p["maul"]
    m.ell(k(0, 4.7, -2.6 - 0.5 * auf), (2.9, 1.4, 0.4 + 1.3 * auf), MAUL, K)
    m.ell(k(0, 3.6, -4.2 - 1.1 * auf), (3.7, 2.4, 1.4), HAUT, K)
    m.kegel(k(0, 4.2, 1.8), k(0, 6.8, -0.8), 1.4, 2.1, HELL)
    for s in (1, -1):
        m.ell(k(s * 1.6, 6.0, -1.0), (1.2, 1.2, 1.0), HELL, K)
        m.ell(k(s * 2.4, 4.0, 2.6), (2.0, 1.4, 0.9), HAAR, K)
        m.ell(k(s * 2.2, 4.5, 1.4), (0.75, 0.6, 0.6), AUGE, K)
        m.horn([k(s * 2.2, 5.3, -3.6 - auf), k(s * 2.7, 6.2, -2.4 - 0.7 * auf), k(s * 2.6, 6.0, -0.4 - 0.6 * auf)], 0.85, 0.35, ZAHN)
        m.horn([k(s * 4.4, -0.2, 0.8), k(s * 7.4, -0.8, 1.4), k(s * 8.8, -1.8, 3.4)], 1.7, 0.45, HAUT)
    for i in range(13):  # Maehne
        w = -1.9 + 3.8 * i / 12
        a = k(4.3 * math.sin(w), -3.8 * math.cos(w), 3.4)
        m.horn([k(1.4 * math.sin(w), -0.6 * math.cos(w), 5.2), a, a + v(0.6 * math.sin(w), -0.6, -6.4 - 1.4 * math.sin(i * 1.9))], 2.0, 0.4, HAAR)
    # Arme: lang, bis zu den Knien
    hand_r = None
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * 10.4, 0.2, 15.6)
        hin = R @ norm(v(*p["ell_" + seite]))
        ell, hand = gelenk(schulter, t(*p["hand_" + seite]), 10.4, 10.6, hin)
        m.ell(schulter, (4.8, 4.6, 4.6), HAUT)
        m.muskel(schulter, ell, 3.7, 4.0, 2.8, HAUT)
        m.muskel(ell, hand, 2.9, 3.8, 2.4, HAUT)
        for i in range(5):
            q = ell + (hand - ell) * (0.1 + 0.15 * i) + hin * 2.6
            m.horn([q, q + hin * 1.2 - v(0, 0, 1.2), q + hin * 0.8 - v(0, 0, 4.2)], 1.3, 0.35, HAAR)
        u = norm(hand - ell)
        m.ell(hand + u * 1.2, (3.1, 3.1, 3.1), HAUT)
        quer = norm(np.cross(u, hin))
        for f in (-1.1, 0, 1.1):
            g = hand + u * 2.8 + quer * f * 1.8
            m.kegel(g, g + norm(u - hin * 0.8) * 2.6, 1.3, 1.0, HELL)
        if s == -1:
            hand_r = hand + u * 1.6
    # Baumstamm mit eingeschlagenem Stein
    d = norm(v(*p["keule"]))
    a, b = hand_r - d * 4.5, hand_r + d * 22.0
    if a[2] < 1.4:
        a = hand_r - d * max(0.0, (hand_r[2] - 1.4) / max(d[2], 0.15))
    m.kegel(a, b, 1.5, 3.5, HOLZ)
    q1 = norm(np.cross(d, v(0.3, 1, 0.2)))
    q2 = np.cross(d, q1)
    for i, h in enumerate((9, 13, 17, 20, 11, 18.5)):
        w = i * 2.4
        n = q1 * math.cos(w) + q2 * math.sin(w)
        o = hand_r + d * h
        m.horn([o + n * 1.8, o + n * 4.2, o + n * 5.6 + d * 1.4], 1.0, 0.4, HOLZ if i % 2 else STEIN)
    m.ell(b, (3.4, 3.4, 3.4), HOLZ)
    # Beine: kurz und saeulenartig, grosse Fuesse
    for s, seite in ((1, "l"), (-1, "r")):
        huefte = becken + drehung(0, p["drehen"] * 0.35, 0) @ v(s * 4.4, 0, -1.4)
        fx, fy, fz = p["fuss_" + seite]
        knie, fuss = gelenk(huefte, v(fx, fy - 1.2, fz + 3.0), 7.8, 7.6, norm(v(s * 0.45, 1, 0)))
        m.muskel(huefte, knie, 4.8, 4.7, 3.5, HAUT)
        m.muskel(knie, fuss, 3.5, 3.6, 2.8, HAUT)
        ballen = v(fuss[0] + s * 0.8, fuss[1] + 4.2, fz + 1.7)
        m.kegel(fuss - v(0, 0, 0.8), ballen, 2.8, 2.6, HAUT)
        for f in (-1, 0, 1):
            m.ell(ballen + v(f * 1.8, 2.2 - abs(f) * 0.5, -0.4), (1.2, 1.2, 1.1), HELL)
        for i in range(4):
            w = i * math.pi / 2 + 0.5
            q = knie + v(math.cos(w) * 2.8, math.sin(w) * 2.8, -0.5)
            m.horn([q, q + v(0, 0, -2), q + v(math.cos(w), math.sin(w), -5.0)], 1.3, 0.35, HAAR)
    fellmuster(m, R, becken)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    r, l = figur3d.diagonalgang(weg, gesamt, 3.6)
    schwung = (r[0] - l[0]) * 14
    feld = FELD / GROSS
    lx, ly, _ = GRUND["fuss_l"]
    rx, ry, _ = GRUND["fuss_r"]
    return dict(wurzel=weg * feld, neigen=26, drehen=schwung * 0.6, kippen=(l[1] - r[1]) * -0.9, becken=(0, -2, 14.6 + 0.1 * (r[1] + l[1])),
                fuss_l=(lx, ly + l[0] * feld, l[1]), fuss_r=(rx, ry + r[0] * feld, r[1]), hand_l=(13, 7 + schwung * 0.4, -1), hand_r=(-13, 9 - schwung * 0.2, 2),
                keule=(-0.35, 0.2, 1), kopf_drehen=-schwung * 0.4)


HOLT = dict(neigen=2, drehen=-36, kippen=6, becken=(0, -3.5, 16), hand_r=(-13, -3, 28), ell_r=(-1, -0.2, 0.4), keule=(-0.25, -0.75, 0.6), hand_l=(12, 11, 10), kopf_drehen=28, maul=0.9)
OBEN = dict(neigen=-8, drehen=-20, becken=(0, -3, 17), hand_r=(-6, 2, 35), ell_r=(-1, 0, 0.3), keule=(0.1, -0.35, 1), hand_l=(12, 9, 14), kopf_drehen=16, maul=1.2)
SCHLAEGT = dict(neigen=44, drehen=26, becken=(0, 3.5, 12.6), hand_r=(-3, 19, 6), ell_r=(-1, 0, 0.4), keule=(0.15, 1, -0.38), hand_l=(14, 0, 6), kopf_drehen=-18, maul=1.0,
                fuss_l=(6.4, 8, 0), fuss_r=(-6.4, -4, 0))
FEGT = dict(neigen=32, drehen=52, becken=(0, 3, 13), hand_r=(4, 17, 6), ell_r=(-1, 0, 0.2), keule=(0.95, 0.4, 0.05), hand_l=(14, -3, 6), kopf_drehen=-40, maul=0.7,
            fuss_l=(6.4, 7, 0), fuss_r=(-6.4, -4, 0))
DECKT = dict(neigen=26, drehen=-12, becken=(0, -4, 12.6), hand_r=(-7, 13, 13), ell_r=(-1, 0, -0.4), keule=(0.95, 0.1, 0.4), hand_l=(8, 12, 14), kopf_neigen=20, maul=0.1)
BRUELLT = dict(neigen=-8, becken=(0, -3, 15.4), hand_l=(18, 3, 8), hand_r=(-18, 3, 9), keule=(-0.6, 0.1, 0.8), kopf_neigen=-26, maul=1.5)
KNIET = dict(neigen=36, becken=(0, -3, 9), hand_l=(10, 13, -4), hand_r=(-11, 13, -2), keule=(-0.8, 0.5, 0.1), kopf_neigen=34, maul=0.8, fuss_l=(6.6, 5, 0), fuss_r=(-6.4, -7, 0))
LIEGT = dict(neigen=6, becken=(0, -2, 15), hand_l=(3, 14, 1), ell_l=(0.6, 0.8, -0.5), hand_r=(-10, 11, 4), keule=(0.05, 0.4, 0.9), kopf_neigen=10, maul=0.7, fuss_l=(5, 3, 1), fuss_r=(-5, -3, 0))


def sterben(i):
    """12 Bilder: Bruellen, Taumeln, in die Knie, auf die Seite"""
    if i < 6:
        return koerper([misch({}, BRUELLT, 0.6), BRUELLT, dict(BRUELLT, kippen=10), dict(misch(BRUELLT, KNIET, 0.4), kippen=-8), KNIET, misch(KNIET, LIEGT, 0.5)][i])
    return gerollt(koerper(LIEGT), [20, 52, 88, 78, 84, 84][i - 6], 15)


FIGUR = Figur("mountain_troll", "bergtroll_animationen.gif", STIL, koerper, gang,
              angriff=[misch({}, HOLT, 0.6), HOLT, OBEN, SCHLAEGT, FEGT, misch({}, FEGT, 0.35)],
              parade=[misch({}, DECKT, 0.6), DECKT, dict(DECKT, drehen=-4), misch({}, DECKT, 0.4)],
              treffer=[misch({}, BRUELLT, 0.6), BRUELLT, DECKT, misch({}, BRUELLT, 0.3)],
              sterben=sterben, tod=12, marken_tod={8: 12}, felder=(1, 1), skript="bergtroll_grafik.py", sprite_id=39,
              portrait=(dict(maul=0.7, neigen=10), "sw", 1.25, -22, -47), blitz=dict(mat=BLITZ, radius=15, hoch=38, unten=3, mitte=0),
              tafel=(164, 150, 112), mass=3)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
