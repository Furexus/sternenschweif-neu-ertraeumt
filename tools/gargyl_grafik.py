"""Kampffigur Gargyl (gargyle): steinerne, gefluegelte Kreatur. Eigene Grafik, kein Originalmaterial. Ein Feld, Bezugspunkt = dessen Mitte.

    python tools/gargyl_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math
import random

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, norm, skaliert, v

GROSS = 1.0
STEIN, HELL, FLECHTE, HAUT, HORN, AUGE, MAUL, BLITZ = range(8)
STIL = Stil(168, 136, 84, 94, [
    {"farben": ["14181c", "282c34", "3d454d", "555d65", "717982", "929a9e", "b6bab6"], "rau": 0.13, "glanz": 0.05},
    {"farben": ["34383d", "555d61", "7d8686", "a2aaa6", "c7cbc3"], "rau": 0.08, "zugabe": 0.05},
    {"farben": ["2c3820", "495930", "6d7d45", "929e61"], "gewicht": 1.2},
    {"farben": ["181820", "2c2c38", "414151", "595d6d", "757986"], "rau": 0.08},
    {"farben": ["1c1c20", "49494d", "8a8a86", "c3c3ba"], "gewicht": 1.6},
    {"farben": ["ff6100", "ffaa10", "ffff8a"], "gewicht": 4.5, "leuchtet": True},
    {"farben": ["180404", "4d0c08"], "gewicht": 1.6},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.9)

# fluegel: 0 = angelegt, 1 = ausgebreitet; schlag hebt (+) oder senkt (-) die Spitzen; flug = Hoehe ueber dem Boden
GRUND = dict(wurzel=0.0, flug=0.0, becken=(0.0, -2.5, 11.0), neigen=30.0, drehen=0.0, kippen=0.0, fuss_l=(4.8, 1.5, 0.0), fuss_r=(-4.8, -1.0, 0.0),
             hand_l=(8.5, 7.5, 1.0), hand_r=(-8.5, 8.5, 2.0), ell_l=(1.0, -0.6, 0.1), ell_r=(-1.0, -0.6, 0.1),
             kopf_neigen=2.0, kopf_drehen=0.0, maul=0.2, fluegel=0.08, schlag=0.0, schwanz=4.0)
misch = functools.partial(figur3d.misch, GRUND)


def fluegel(m, t, p, s):
    """Fledermausschwinge: Arm, drei Finger, dazwischen gespannte Haut"""
    auf, hub = p["fluegel"], p["schlag"]
    wurzel = t(s * 2.8, -3.0, 10.5)

    def ort(x, y, z):
        return t(s * x, y, z)
    # angelegt ragen die Schwingen wie ein spitzer Mantel ueber die Schultern
    eng = [ort(4.6, -6.2, 19.0), ort(6.8, -7.8, 9.0), ort(5.0, -8.8, 2.0), ort(2.6, -8.0, -3.0)]
    weit = [ort(10.0, -4.5, 19.5 + 4 * hub), ort(27.0, -5.0, 19.0 + 11 * hub), ort(23.5, -7.0, 6.0 + 8 * hub), ort(13.0, -7.0, -1.0 + 3 * hub)]
    gelenk_, *spitzen = [a + (b - a) * auf for a, b in zip(eng, weit)]
    unten = t(s * 1.6, -3.4, 1.5)
    m.kegel(wurzel, gelenk_, 1.7, 1.2, STEIN)
    m.horn([gelenk_, gelenk_ + v(0, 0, 1.4), gelenk_ + t(0, 0.8, 3.0) - t(0, 0, 0)], 0.9, 0.3, HORN)
    for f in spitzen:
        m.kegel(gelenk_, f, 0.95, 0.45, STEIN)
    rand = [*spitzen, unten]
    for a, b in zip(rand, rand[1:]):
        for i in range(17):
            q = i / 16
            saum = a + (b - a) * q
            saum = saum + (gelenk_ - saum) * 0.30 * math.sin(math.pi * q)  # Bogen zwischen den Fingern
            innen = gelenk_ + (wurzel - gelenk_) * (q if b is unten else 0)
            n = max(4, int(np.linalg.norm(saum - innen) / 1.0))
            for j in range(1, n + 1):
                m.ell(innen + (saum - innen) * j / n, (0.8, 0.7, 0.8), HAUT)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    hoch = v(0, p["wurzel"], p["flug"])
    becken = v(*p["becken"]) + hoch
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    # gedrungener, geduckter Rumpf mit breiten Schultern
    m.ell(t(0, 0, 0), (4.4, 4.0, 4.0), STEIN, R)
    m.ell(t(0, 0.2, 4.6), (4.6, 3.8, 4.2), STEIN, R)
    m.ell(t(0, 0, 9.2), (6.8, 4.4, 4.6), STEIN, R)
    for s in (1, -1):
        m.ell(t(s * 2.6, 3.0, 9.0), (2.9, 1.9, 2.4), HELL, R)
        m.ell(t(s * 1.5, 3.2, 5.0), (1.6, 1.2, 1.3), HELL, R)
        m.ell(t(s * 1.5, 3.2, 2.2), (1.6, 1.2, 1.2), HELL, R)
    for z in (11.5, 7.5, 3.5):
        m.horn([t(0, -3.6, z), t(0, -5.0, z + 0.8), t(0, -6.0, z + 2.6)], 1.1, 0.35, HORN)
    for x, y, z, r in ((-4.6, -2.6, 11.0, 1.7), (3.4, -3.2, 7.0, 1.4), (-2.8, -3.2, 2.4, 1.5), (5.6, 0.6, 11.4, 1.3)):
        m.ell(t(x, y, z), (r, r, r), FLECHTE, R)
    s0, s = t(0, -3.2, -0.5), p["schwanz"]
    ende = v(s0[0] + s * 2.0, s0[1] - 10.5, 6.0 + p["flug"])
    m.horn([s0, v(s0[0] + s * 0.4, s0[1] - 8, 2.5 + p["flug"]), ende], 1.8, 0.7, STEIN)
    m.horn([ende - v(0, 0, 1.4), ende + v(0, -1.2, 1.2), ende + v(0, -1.6, 4.0)], 1.5, 0.3, HORN)
    for s in (1, -1):
        fluegel(m, t, p, s)
    # Kopf: Hundeschnauze, spitze Ohren, kurze Hoerner, gluehende Augen
    K = R @ drehung(p["kopf_neigen"] - p["neigen"], p["kopf_drehen"], 0)
    kopf = t(0, 4.4, 13.6)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 1.2, 11), k(0, -0.8, -0.4), 3.3, 2.6, STEIN)
    m.ell(k(0, 0, 0.6), (3.4, 3.3, 3.0), STEIN, K)
    m.kegel(k(0, 1.8, -0.2), k(0, 5.0, -0.7), 2.1, 1.5, HELL)
    m.ell(k(0, 6.0, 0.0), (1.1, 0.8, 0.8), HORN, K)
    auf = p["maul"]
    m.ell(k(0, 3.6, -1.7 - 0.5 * auf), (1.5, 2.4, 0.4 + 1.0 * auf), MAUL, K)
    m.kegel(k(0, 1.2, -2.2 - 0.5 * auf), k(0, 4.6, -2.1 - 1.7 * auf), 1.7, 1.1, STEIN)
    for s in (1, -1):
        m.ell(k(s * 1.7, 2.3, 2.1), (1.4, 1.1, 0.7), STEIN, K)
        m.ell(k(s * 1.6, 2.9, 1.2), (0.75, 0.75, 0.6), AUGE, K)
        m.horn([k(s * 2.6, -0.6, 1.4), k(s * 5.0, -1.4, 2.6), k(s * 6.0, -2.4, 5.6)], 1.3, 0.3, STEIN)
        m.horn([k(s * 1.4, 0.6, 3.0), k(s * 2.0, 0.6, 5.0), k(s * 1.7, 2.0, 6.6)], 1.1, 0.35, HORN)
        m.horn([k(s * 1.0, 5.2, -1.4), k(s * 1.0, 5.3, -2.2), k(s * 0.9, 5.2, -3.1 - 0.5 * auf)], 0.5, 0.25, HORN)
    # Arme
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * 6.4, 0.4, 10.6)
        hin = R @ norm(v(*p["ell_" + seite]))
        ell, hand = gelenk(schulter, t(*p["hand_" + seite]), 7.2, 7.4, hin)
        m.ell(schulter, (3.1, 3.0, 3.0), STEIN)
        m.muskel(schulter, ell, 2.4, 2.6, 1.7, STEIN)
        m.muskel(ell, hand, 1.7, 2.5, 1.6, STEIN)
        u = norm(hand - ell)
        quer = norm(np.cross(u, hin))
        m.ell(hand + u, (2.1, 2.1, 2.1), HELL)
        for f in (-1, 0, 1):
            g = hand + u * 2.2 + quer * f * 1.5
            m.horn([g, g + norm(u + quer * f * 0.4) * 1.8, g + norm(u - hin * 0.7) * 3.6], 0.9, 0.3, HORN)
    # Beine: kurz, gebeugt, Klauenfuesse
    for s, seite in ((1, "l"), (-1, "r")):
        huefte = becken + drehung(0, p["drehen"] * 0.35, 0) @ v(s * 3.2, 0, -0.8)
        fx, fy, fz = p["fuss_" + seite]
        knie, ferse = gelenk(huefte, v(fx, fy + p["wurzel"] * 0 - 1.6, fz + p["flug"] + 2.6), 6.0, 6.0, norm(v(s * 0.7, 1, 0.2)))
        m.muskel(huefte, knie, 3.2, 3.3, 2.1, STEIN)
        m.muskel(knie, ferse, 2.1, 2.0, 1.4, STEIN)
        ballen = v(ferse[0] + s * 0.5, ferse[1] + 2.4, fz + p["flug"] + 1.3)
        m.kegel(ferse, ballen, 1.5, 1.6, STEIN)
        for f in (-1, 0, 1):
            g = ballen + v(f * 1.3, 0.8, 0)
            m.horn([g, g + v(f * 0.5, 1.4, 0), g + v(f * 0.7, 2.6, -0.8)], 0.95, 0.3, HORN)
    fellmuster(m, R, becken)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    """Halb Sprung, halb Flug: abstossen, gleiten, aufsetzen"""
    teil = weg / gesamt
    bogen = math.sin(math.pi * teil)
    ort = weg * FELD / GROSS
    lx, ly, _ = GRUND["fuss_l"]
    rx, ry, _ = GRUND["fuss_r"]
    return dict(wurzel=ort, flug=(4 + 3 * gesamt) * bogen, neigen=30 + 18 * bogen, fluegel=0.08 + 0.9 * min(1, bogen * 1.4), schlag=math.cos(math.pi * 2 * weg),
                fuss_l=(lx, ly + ort - 5 * bogen, 0), fuss_r=(rx, ry + ort - 7 * bogen, 0), hand_l=(8, 9, 4), hand_r=(-8, 9, 4), schwanz=4 - 6 * bogen)


DROHT = dict(neigen=6, becken=(0, -3, 12.6), fluegel=1.0, schlag=0.7, hand_l=(12, 5, 12), hand_r=(-12, 5, 12), maul=1.1, kopf_neigen=-12)
HOLT = dict(neigen=10, drehen=-32, becken=(0, -3, 13), flug=5, fluegel=1.0, schlag=1.0, hand_r=(-11, -2, 17), ell_r=(-1, -0.2, 0.3), hand_l=(8, 9, 8), kopf_drehen=24, maul=0.8, schwanz=-3)
SCHLAEGT = dict(neigen=44, drehen=34, becken=(0, 4, 12.4), flug=2, fluegel=0.9, schlag=-0.7, hand_r=(-1, 14, 3), ell_r=(-1, 0, 0.3), hand_l=(10, 0, 8), kopf_drehen=-24, maul=1.1,
                fuss_l=(4.8, 8, 0), fuss_r=(-4.8, -4, 0), schwanz=6)
BEISST = dict(neigen=48, becken=(0, 5, 10.6), fluegel=0.6, schlag=0.1, hand_l=(6, 12, 5), hand_r=(-6, 12, 5), maul=1.3, kopf_neigen=16, fuss_l=(4.8, 8, 0), fuss_r=(-4.8, -3, 0))
STARRT = dict(neigen=38, becken=(0, -3, 8.6), fluegel=0.0, hand_l=(4, 7.5, 6), hand_r=(-4, 7.5, 6), ell_l=(1, 0.4, 0), ell_r=(-1, 0.4, 0), kopf_neigen=26, maul=0.0, schwanz=6)
SCHREIT = dict(neigen=-4, becken=(0, -3.5, 12), fluegel=0.7, schlag=0.4, hand_l=(12, 3, 9), hand_r=(-12, 3, 9), kopf_neigen=-30, maul=1.4)


def truemmer(m, anteil):
    """Haufen aus Steinbrocken, darauf der Kopf mit erloschenen Augen"""
    zufall = random.Random(4)
    for i in range(34):
        w, r = zufall.random() * 2 * math.pi, zufall.random() ** 0.7
        g = zufall.uniform(1.2, 2.9) * (1.1 - 0.4 * r)
        m.ell(v(9.5 * r * math.cos(w), 8 * r * math.sin(w), max(0.6, (3.2 * (1 - r)) * anteil)), (g, g * 0.85, g * 0.75), [STEIN, STEIN, HELL, HAUT][i % 4],
              drehung(zufall.uniform(0, 90), zufall.uniform(0, 180), zufall.uniform(0, 90)))
    if anteil > 0.8:
        m.ell(v(-2.5, 3.0, 4.6), (3.0, 3.2, 2.7), STEIN)
        m.kegel(v(-3.2, 5.0, 4.2), v(-4.2, 7.4, 3.4), 1.8, 1.3, HELL)
        for s in (1, -1):
            m.horn([v(-2.5 + s * 1.8, 2.6, 6.6), v(-2.3 + s * 2.6, 2.4, 8.4), v(-2.3 + s * 2.2, 3.6, 9.8)], 1.0, 0.35, HORN)
        m.kegel(v(4, -3, 2.5), v(9.0, -6, 7.5), 1.2, 0.6, STEIN)
        m.kegel(v(4, -3, 2.5), v(11.5, -1, 4.0), 1.0, 0.5, STEIN)
    return m


def sterben(i):
    """12 Bilder: Schrei, Erstarren, Zerbrechen"""
    if i < 5:
        return koerper([misch({}, SCHREIT, 0.7), SCHREIT, DROHT, misch(DROHT, STARRT, 0.5), STARRT][i])
    t = min(1, (i - 4) / 4)
    m = koerper(STARRT)
    zufall = random.Random(9)
    teile = []
    for mitte, achsen, mat in m.teile:
        if zufall.random() > t * 1.25:
            wurf = v(zufall.uniform(-1, 1), zufall.uniform(-1, 1), 0) * 7 * t
            ort = mitte * v(1, 1, 1 - 0.75 * t) + wurf
            teile.append((v(ort[0], ort[1], max(ort[2], 0.8)), achsen, HORN if mat == AUGE else mat))
    m.teile = teile
    return truemmer(m, t)


FIGUR = Figur("gargyle", "gargyl_animationen.gif", STIL, koerper, gang,
              angriff=[misch({}, DROHT, 0.6), DROHT, HOLT, SCHLAEGT, BEISST, misch({}, BEISST, 0.35)],
              parade=[misch({}, STARRT, 0.6), STARRT, dict(STARRT, drehen=-10), misch({}, STARRT, 0.4)],
              treffer=[misch({}, SCHREIT, 0.6), SCHREIT, STARRT, misch({}, SCHREIT, 0.3)],
              sterben=sterben, tod=12, marken_tod={6: 12}, felder=(1, 1), skript="gargyl_grafik.py", sprite_id=44,
              portrait=(dict(maul=0.8, neigen=14), "sw", 1.7, -26, -56), blitz=dict(mat=BLITZ, radius=12, hoch=24, unten=2, mitte=0),
              tafel=(150, 124, 88), mass=4)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
