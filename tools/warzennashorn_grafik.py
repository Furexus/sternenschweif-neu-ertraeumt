"""Kampffigur Warzennashorn (wart_rhino): gepanzertes Nashorn der Steppe. Eigene Grafik, kein Originalmaterial. 2 x 2 Felder,
Bezugspunkt = Mitte dieser vier Felder.

    python tools/warzennashorn_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math
import random

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, gerollt, norm, skaliert, v

GROSS = 1.18
HAUT, FALTE, WARZE, HORN, AUGE, MAUL, NAGEL, BLITZ, STAUB = range(9)
STIL = Stil(200, 164, 100, 112, [
    {"farben": ["1c1818", "343030", "514945", "6d655d", "8a8275", "a69e8e", "c3baaa"], "rau": 0.09, "glanz": 0.05},
    {"farben": ["140c0c", "2c2020", "493834", "65514d"], "gewicht": 1.3},
    {"farben": ["41302c", "715951", "9e8275", "c7ae9e"], "gewicht": 1.3, "zugabe": 0.05},
    {"farben": ["49412c", "82755d", "beb292", "efe7cb"], "gewicht": 1.7, "zugabe": 0.05, "ohne_rand": True},
    {"farben": ["100400", "300c00"], "gewicht": 5.0},
    {"farben": ["300404", "751818", "aa3830"], "gewicht": 1.4},
    {"farben": ["41382c", "756959", "a69a86"], "gewicht": 1.1},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
    {"farben": ["8a7549", "b29e6d", "d3c392"], "ohne_rand": True},
], falten=0.8)

GRUND = dict(wurzel=0.0, hoch=0.0, neigen=0.0, drehen=0.0, kippen=0.0, kopf_neigen=16.0, kopf_drehen=0.0, maul=0.0, schwanz=0.0,
             vorn_l=(6.8, 8.0, 0.0), vorn_r=(-6.8, 5.5, 0.0), hinten_l=(6.8, -14.5, 0.0), hinten_r=(-6.8, -11.5, 0.0))
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    becken = v(0, -12.5 + p["wurzel"], 15.5 + p["hoch"])
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    # Rumpf aus drei ueberlappenden Panzerplatten, dazwischen dunkle Falten
    m.ell(t(0, 9.5, -0.4), (8.4, 14.5, 7.8), FALTE, R)
    m.ell(t(0, -0.5, 0.6), (8.9, 7.0, 8.8), HAUT, R)
    m.ell(t(0, 9.4, 0.4), (9.6, 5.6, 8.9), HAUT, R)
    m.ell(t(0, 18.6, 1.4), (9.0, 6.4, 9.6), HAUT, R)
    m.ell(t(0, 19.5, 6.6), (6.2, 6.0, 5.4), HAUT, R)
    m.ell(t(0, 9, -5.2), (7.0, 11.5, 4.0), HAUT, R)
    zufall = random.Random(11)
    for i in range(46):  # Warzen
        platte = [(0, -0.5, 0.6, 8.9, 7.0, 8.8), (0, 9.4, 0.4, 9.6, 5.6, 8.9), (0, 18.6, 1.4, 9.0, 6.4, 9.6)][i % 3]
        w, l = zufall.uniform(-1.9, 1.9), zufall.uniform(-0.7, 0.7)
        q = math.sqrt(1 - l * l)
        g = zufall.uniform(0.75, 1.35)
        m.ell(t(platte[0] + platte[3] * math.sin(w) * q, platte[1] + platte[4] * l, platte[2] + platte[5] * math.cos(w) * q), (g, g, g), WARZE, R)
    s = p["schwanz"]
    m.horn([t(0, -7, 4), t(s, -10, 2 + abs(s)), t(s * 1.6, -9.5, -5 + 2 * abs(s))], 1.1, 0.7, HAUT)
    m.ell(t(s * 1.6, -9.5, -6 + 2 * abs(s)), (1.2, 1.2, 1.9), FALTE, R)
    # Beine: kurze Saeulen
    for vorn in (True, False):
        for s, seite in ((1, "l"), (-1, "r")):
            fuss = v(*p[("vorn_" if vorn else "hinten_") + seite]) + v(0, 0, 2.0)
            oben = t(s * 6.2, 18.5 if vorn else 0.0, -2.0)
            knie, fuss = gelenk(oben, fuss, 7.2, 7.2, norm(R @ v(s * 0.1, 0.7 if vorn else -0.7, 0)))
            m.muskel(oben, knie, 5.0, 4.8, 3.7, HAUT)
            m.muskel(knie, fuss, 3.7, 3.5, 3.1, HAUT)
            m.ell(knie, (3.8, 3.8, 1.0), FALTE)
            m.ell(fuss - v(0, 0, 0.5), (3.5, 3.8, 1.8), HAUT)
            for f in (-1, 0, 1):
                m.ell(fuss + v(f * 1.9, 3.0 - abs(f) * 0.7, -0.8), (1.1, 0.9, 1.1), NAGEL)
    # Kopf: lang, tief getragen, zwei Hoerner
    K = drehung(p["neigen"] * 0.35 + p["kopf_neigen"], p["drehen"] + p["kopf_drehen"], p["kippen"] * 0.5)
    kopf = t(0, 27.0, 1.8)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 20, 3), k(0, -0.5, 0), 8.0, 5.4, HAUT)
    m.kegel(t(0, 24, 1.8), t(0, 25, 1.4), 6.6, 6.4, FALTE)
    m.ell(k(0, 0.8, 0.4), (5.2, 5.0, 5.2), HAUT, K)
    m.kegel(k(0, 3.5, -0.2), k(0, 9.8, -1.8), 4.2, 3.4, HAUT)
    m.ell(k(0, 11.2, -1.9), (3.5, 2.7, 3.1), HAUT, K)
    auf = p["maul"]
    m.ell(k(0, 9.2, -4.2 - 0.6 * auf), (2.6, 3.6, 0.4 + 1.3 * auf), MAUL, K)
    m.kegel(k(0, 4.0, -3.6 - 0.5 * auf), k(0, 10.0, -4.8 - 2.2 * auf), 2.9, 2.0, HAUT)
    m.horn([k(0, 11.2, 0.4), k(0, 15.6, 3.8), k(0, 14.8, 14.0)], 2.7, 0.4, HORN)
    m.horn([k(0, 6.4, 2.4), k(0, 8.6, 5.4), k(0, 8.0, 10.0)], 2.1, 0.4, HORN)
    for s in (1, -1):
        m.ell(k(s * 4.3, 4.2, 1.9), (0.95, 1.1, 0.9), AUGE, K)
        m.ell(k(s * 4.1, 3.8, 3.2), (1.5, 1.9, 0.9), HAUT, K)
        m.ell(k(s * 1.9, 13.4, -1.6), (0.7, 0.7, 0.8), MAUL, K)
        m.horn([k(s * 3.6, -0.8, 4.4), k(s * 5.6, -1.6, 7.4), k(s * 5.0, -1.4, 9.8)], 1.9, 0.6, HAUT)
        for y, z, g in ((1.6, -1.8, 1.7), (5.2, -0.6, 1.4), (8.0, 0.9, 1.1)):  # grosse Gesichtswarzen
            m.ell(k(s * (4.9 - 0.12 * y), y, z), (g, g, g), WARZE, K)
    fellmuster(m, R, becken)
    return skaliert(m, GROSS)


def staub(pose, menge):
    """Erdbrocken und Staub hinter den Fuessen"""
    m = koerper(pose)
    zufall = random.Random(menge)
    for _ in range(menge):
        g = zufall.uniform(1.0, 2.4)
        m.ell(v(zufall.uniform(-10, 10), zufall.uniform(-30, -19), zufall.uniform(0.5, 6)), (g, g, g * 0.8), STAUB)
    return m


def gang(weg, gesamt):
    a, b = figur3d.diagonalgang(weg, gesamt, 3.6)
    feld = FELD / GROSS
    d = dict(wurzel=weg * feld, hoch=0.12 * (a[1] + b[1]), drehen=(a[0] - b[0]) * 4, kippen=(a[1] - b[1]) * 0.6, kopf_neigen=20 + (a[1] + b[1]) * 0.8,
             kopf_drehen=(b[0] - a[0]) * 4, schwanz=(a[0] - b[0]) * 2)
    for name, (ort, hoch) in (("vorn_r", a), ("hinten_l", a), ("vorn_l", b), ("hinten_r", b)):
        x, y, _ = GRUND[name]
        d[name] = (x, y + ort * feld, hoch)
    return d


SCHNAUBT = dict(kopf_neigen=-4, maul=0.7, hoch=0.4, neigen=-4, schwanz=3)
SCHARRT = dict(kopf_neigen=36, hoch=-0.8, neigen=5, wurzel=-3, vorn_r=(-6.8, -1.0, 2.5), schwanz=4)
STUERMT = dict(kopf_neigen=34, hoch=-0.6, neigen=6, wurzel=7, vorn_l=(6.8, 17, 3), vorn_r=(-6.8, 5, 0), hinten_l=(6.8, -14, 1), hinten_r=(-6.8, -6, 0), schwanz=5)
HEBT = dict(kopf_neigen=-24, neigen=-8, wurzel=8, hoch=0.5, maul=0.9, vorn_l=(6.8, 16, 0), vorn_r=(-6.8, 14, 0), hinten_l=(6.8, -9, 0), hinten_r=(-6.8, -5, 0), schwanz=5)
WEICHT = dict(kopf_neigen=26, kopf_drehen=-22, wurzel=-3, neigen=3, hoch=-1.2, maul=0.3)
KNIET = dict(neigen=20, hoch=-5, kopf_neigen=18, maul=0.8, vorn_l=(7.4, 9, 0), vorn_r=(-7.4, 7, 0))
SACKT = dict(neigen=4, hoch=-7, kopf_neigen=20, maul=0.7, vorn_l=(8, 13, 0), vorn_r=(-8, 11, 0), hinten_l=(8, -8, 0), hinten_r=(-8, -6, 0))
LIEGT = dict(SACKT, neigen=0, hoch=-3, kopf_neigen=8, vorn_l=(5, 12, 3), vorn_r=(-5, 6, 3), hinten_l=(5, -5, 1), hinten_r=(-5, -12, 1))


def sterben(i):
    """13 Bilder: Schnauben, Taumeln, in die Knie, auf die Seite"""
    if i < 6:
        return koerper([misch({}, SCHNAUBT, 0.6), dict(SCHNAUBT, kippen=-6), dict(SCHNAUBT, kippen=8, kopf_neigen=6), misch({}, KNIET, 0.6), KNIET, SACKT][i])
    return gerollt(koerper(misch(SACKT, LIEGT, min(1, (i - 5) / 3))), [16, 44, 80, 72, 82, 82, 82][i - 6], 10)


FIGUR = Figur("wart_rhino", "warzennashorn_animationen.gif", STIL, koerper, gang,
              angriff=[SCHNAUBT, SCHARRT, functools.partial(staub, dict(SCHARRT, vorn_r=(-6.8, 7, 0)), 14), functools.partial(staub, STUERMT, 20), HEBT, misch({}, HEBT, 0.35)],
              parade=[misch({}, WEICHT, 0.6), WEICHT, dict(WEICHT, kopf_drehen=12), misch({}, WEICHT, 0.4)],
              treffer=[misch({}, SCHNAUBT, 0.6), WEICHT, SCHNAUBT, misch({}, WEICHT, 0.4)],
              sterben=sterben, tod=13, marken_tod={8: 12}, felder=(2, 2), skript="warzennashorn_grafik.py", sprite_id=44,
              portrait=(dict(kopf_neigen=6), "sw", 0.95, -30, -36), blitz=dict(mat=BLITZ, radius=25, hoch=30, unten=4, mitte=2),
              tafel=(190, 160, 112), mass=3)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
