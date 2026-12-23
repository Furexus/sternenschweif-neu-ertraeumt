"""Kampffigur Vampir (vampire, Praiodan): eigene Grafik, kein Originalmaterial. Ein Feld, Bezugspunkt = dessen Mitte.

    python tools/vampir_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math
import random

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, gelenk, norm, skaliert, v

GROSS = 1.0
HAUT, KETTE, HOSE, TUCH, FUTTER, AUGE, MAUL, ZAHN, KRALLE, BLITZ, ASCHE = range(11)
STIL = Stil(132, 124, 66, 88, [
    {"farben": ["413d49", "656171", "8a8696", "aeaab6", "cbc7cf", "ebe7eb"], "zugabe": 0.05},
    {"farben": ["180c08", "341c10", "55301c", "754d30", "966d49", "b69271"], "glanz": 0.35},
    {"farben": ["08080c", "14141c", "24242c", "38383d", "4d4d51"], "gewicht": 1.1},
    {"farben": ["080408", "140c14", "201420", "301c30", "452841", "5d3859"], "glanz": 0.06},
    {"farben": ["300408", "590810", "820c14", "aa1018", "cb2020", "e34938"], "zugabe": 0.05},
    {"farben": ["ff2000", "ff6120", "ffc351"], "gewicht": 4.0, "leuchtet": True},
    {"farben": ["200000", "590000", "920808"], "gewicht": 1.8},
    {"farben": ["e3dfd3", "ffffff"], "gewicht": 1.5, "ohne_rand": True},
    {"farben": ["9a96a2", "d3cfd3", "ffffff"], "gewicht": 2.2, "ohne_rand": True},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
    {"farben": ["282428", "454145", "656165", "8a868a", "aeaaae"], "rau": 0.12},
], falten=0.8)

# umhang: 0 = faellt vom Ruecken, 1 = an den Haenden aufgespannt; Haende im Rumpfraum ueber dem Becken
GRUND = dict(wurzel=0.0, becken=(0.0, -0.5, 17.8), neigen=7.0, drehen=0.0, kippen=0.0, fuss_l=(3.4, 1.8, 0.0), fuss_r=(-3.4, -2.0, 0.0),
             hand_l=(8.6, 6.0, 3.0), hand_r=(-8.0, 7.0, 5.0), ell_l=(1.0, -0.5, -0.4), ell_r=(-1.0, -0.5, -0.4),
             kopf_neigen=6.0, kopf_drehen=0.0, maul=0.3, umhang=0.0, wehen=0.0)
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    becken = v(*p["becken"]) + v(0, p["wurzel"], 0)
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    # ausgezehrter Rumpf im rostigen Kettenhemd
    m.ell(t(0, 0, 0), (3.6, 2.7, 2.8), KETTE, R)
    m.ell(t(0, 0, 4), (3.5, 2.5, 4.0), KETTE, R)
    m.ell(t(0, 0.1, 8.2), (5.0, 3.1, 4.0), KETTE, R)
    for i in range(9):  # Saum des Kettenhemds
        a = 2 * math.pi * i / 9
        m.kegel(t(3.0 * math.sin(a), 2.2 * math.cos(a), -1), t(3.9 * math.sin(a), 3.0 * math.cos(a), -5.0 - i % 2), 1.4, 1.2, KETTE)
    m.kegel(t(-3.4, 2.3, 1.2), t(3.4, 2.3, 1.2), 0.8, 0.8, HOSE)
    # Kopf: kahl, spitze Ohren, tiefe Augen
    K = R @ drehung(p["kopf_neigen"] - p["neigen"], p["kopf_drehen"], 0)
    kopf = t(0, 1.4, 16.2)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 0.4, 11), k(0, 0, -1), 1.7, 1.6, HAUT)
    m.ell(k(0, -0.2, 1.1), (2.8, 3.1, 3.0), HAUT, K)
    m.ell(k(0, 1.0, -1.1), (2.1, 2.2, 2.4), HAUT, K)
    auf = p["maul"]
    m.ell(k(0, 2.9, -2.0 - 0.5 * auf), (1.2, 0.8, 0.3 + 1.1 * auf), MAUL, K)
    for s in (1, -1):
        m.ell(k(s * 1.25, 2.6, 0.7), (0.62, 0.7, 0.5), AUGE, K)
        m.horn([k(s * 2.5, -0.4, 0.4), k(s * 4.0, -0.8, 1.6), k(s * 4.3, -1.4, 3.6)], 0.95, 0.3, HAUT)
        m.horn([k(s * 0.85, 3.5, -1.5), k(s * 0.85, 3.6, -1.9), k(s * 0.8, 3.5, -2.2 - 0.5 * auf)], 0.36, 0.2, ZAHN)
    # Arme mit Krallen
    haende = {}
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * 5.0, 0, 10.2)
        hin = R @ norm(v(*p["ell_" + seite]))
        ell, hand = gelenk(schulter, t(*p["hand_" + seite]), 7.2, 7.6, hin)
        haende[s] = hand
        m.ell(schulter, (2.2, 2.2, 2.2), KETTE)
        m.kegel(schulter, ell, 1.8, 1.5, KETTE)
        m.kegel(ell, ell + (hand - ell) * 0.55, 1.5, 1.3, KETTE)
        m.kegel(ell + (hand - ell) * 0.5, hand, 1.2, 1.1, HAUT)
        u = norm(hand - ell)
        quer = norm(np.cross(u, hin))
        m.ell(hand + u * 0.8, (1.5, 1.5, 1.5), HAUT)
        for f in (-1, 0, 1):
            g = hand + u * 1.8 + quer * f * 1.1
            m.horn([g, g + norm(u + quer * f * 0.5) * 2.2, g + norm(u + quer * f * 0.3 - hin * 0.7) * 4.4], 0.7, 0.28, KRALLE)
    # Beine
    for s, seite in ((1, "l"), (-1, "r")):
        huefte = becken + drehung(0, p["drehen"] * 0.35, 0) @ v(s * 2.2, 0, -1)
        fx, fy, fz = p["fuss_" + seite]
        knie, fuss = gelenk(huefte, v(fx, fy - 0.8, fz + 2.0), 8.2, 8.2, norm(v(s * 0.25, 1, 0)))
        m.kegel(huefte, knie, 2.3, 1.8, HOSE)
        m.kegel(knie, fuss, 1.8, 1.5, HOSE)
        m.kegel(fuss - v(0, 0.6, 0.7), fuss + v(s * 0.6, 2.8, -0.8), 1.5, 1.2, HOSE)
    # Umhang: aussen schwarz, innen blutrot, mit zerschlissenem Saum; aufgespannt haengt er an den Haenden
    spann = p["umhang"]
    spalten, reihen = 37, 23
    for i in range(spalten):
        q = -1 + 2 * i / (spalten - 1)
        s = 1 if q >= 0 else -1
        a = abs(q)
        phi = q * math.radians(100)
        oben = t(5.0 * math.sin(phi), -2.6 * math.cos(phi) - 0.4, 11.6 - 1.4 * a)
        arm = (t(0, -2.6, 11.0) * (1 - min(1, a * 3)) + t(s * 5.0, -1.8, 10.8) * min(1, a * 3)) if a < 1 / 3 else \
            t(s * 5.0, -1.8, 10.8) + (haende[s] + v(0, -0.6, 0) - t(s * 5.0, -1.8, 10.8)) * (a - 1 / 3) * 1.5
        zacke = 1 - 0.09 * (i % 3) - 0.05 * ((i * 7) % 4)
        for j in range(reihen):
            h = j / (reihen - 1) * zacke
            r = 1 + 0.75 * h
            falt = 0.7 * math.sin(i * 1.9) * h
            unten = v(becken[0], becken[1], 0) + R @ v((5.0 * r + falt) * math.sin(phi), (-3.4 * r - 3.5 * h * (0.5 + p["wehen"]) - falt) * math.cos(phi), 0)
            ruhe = oben + (v(unten[0], unten[1], 1.6) - oben) * h
            fluegel = arm + (v(arm[0] * (1 - 0.15 * h), arm[1] - 2.0 - 5 * h * (1 - a) - 3 * p["wehen"] * h, max(2.0, arm[2] - 31 + 8 * a * a)) - arm) * h
            ort = ruhe + (fluegel - ruhe) * spann
            ort = v(ort[0], ort[1], max(ort[2], 1.0))
            nach_innen = R @ v(-math.sin(phi) * (1 - spann), math.cos(phi) * (1 - spann) + spann, 0) * 0.75
            g = 0.95 + 0.35 * spann
            m.ell(ort, (g, g, 1.05), TUCH)
            m.ell(ort + nach_innen, (g * 0.95, g * 0.95, 1.0), FUTTER)
    for s in (1, -1):  # hoher Kragen
        for i in range(7):
            w = math.radians(28 + i * 17)
            a, b = t(s * 3.2 * math.sin(w), -3.0 * math.cos(w), 11.5), t(s * 4.7 * math.sin(w), -4.0 * math.cos(w), 16.4 - 0.2 * i)
            m.kegel(a, b, 0.9, 0.6, TUCH)
            m.kegel(a + (t(0, 0, 0) - becken) + R @ v(-s * 0.6 * math.sin(w), 0.7 * math.cos(w), 0), b + R @ v(-s * 0.6 * math.sin(w), 0.7 * math.cos(w), -0.5), 0.8, 0.5, FUTTER)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    r, l = figur3d.diagonalgang(weg, gesamt, 2.6)
    schwung = (r[0] - l[0]) * 14
    feld = FELD / GROSS
    lx, ly, _ = GRUND["fuss_l"]
    rx, ry, _ = GRUND["fuss_r"]
    return dict(wurzel=weg * feld, neigen=14, drehen=schwung * 0.5, becken=(0, -0.5, 17.2), fuss_l=(lx, ly + l[0] * feld, l[1]),
                fuss_r=(rx, ry + r[0] * feld, r[1]), hand_l=(8.6, 6 + schwung * 0.2, 5), hand_r=(-8.4, 6 - schwung * 0.2, 5), wehen=0.9, kopf_neigen=2)


SPANNT = dict(umhang=1.0, hand_l=(17, 0.5, 15.5), hand_r=(-17, 0.5, 15.5), ell_l=(0.1, -0.6, -1), ell_r=(-0.1, -0.6, -1), neigen=-6, kopf_neigen=-12, maul=1.0,
              becken=(0, -1.5, 18.2))
HOLT = dict(umhang=0.6, drehen=-30, neigen=2, hand_r=(-9, -2, 19), ell_r=(-1, -0.3, 0.2), hand_l=(8, 8, 9), maul=0.9, kopf_drehen=20, becken=(0, 0, 17.5), wehen=0.4)
KRALLT = dict(umhang=0.25, drehen=32, neigen=28, hand_r=(0, 13.5, 5), ell_r=(-1, 0, 0.4), hand_l=(9, -1, 8), maul=1.0, kopf_drehen=-22, kopf_neigen=6, wehen=1.2,
              becken=(0, 4.5, 15.8), fuss_l=(3.4, 8.0, 0), fuss_r=(-3.4, -4.0, 0))
BEISST = dict(umhang=0.35, drehen=-14, neigen=34, hand_l=(5, 13, 9), hand_r=(-5, 13, 9), ell_l=(1, 0, 0), ell_r=(-1, 0, 0), maul=1.2, kopf_neigen=22, wehen=1.2,
              becken=(0, 5.0, 16.0), fuss_l=(3.4, 8.0, 0), fuss_r=(-3.4, -4.0, 0))
HUELLT = dict(umhang=0.0, neigen=20, becken=(0, -3, 14.5), hand_l=(-3, 7.5, 13), hand_r=(4, 7, 9), ell_l=(1, 0.5, 0), ell_r=(-1, 0.5, 0), kopf_neigen=26, maul=0.0, wehen=0.3)
FAUCHT = dict(neigen=-14, kopf_neigen=-26, maul=1.3, hand_l=(13, 4, 12), hand_r=(-13, 4, 12), umhang=0.5, becken=(0, -2.5, 17.5), wehen=0.5)
KNIET = dict(becken=(0, -2, 10.5), neigen=26, kopf_neigen=34, hand_l=(6, 8, 0), hand_r=(-6, 8, 0), maul=0.9, fuss_l=(3.6, 3.5, 0), fuss_r=(-3.4, -8, 0.5))


def asche(m, anteil):
    """Haufen aus Asche, darin Kettenhemd und Umhang"""
    zufall = random.Random(7)
    for _ in range(24):
        w, r = zufall.random() * 2 * math.pi, zufall.random() ** 0.6
        m.ell(v(8.5 * r * math.cos(w), 7.5 * r * math.sin(w), 0.4), (2.6, 2.6, (0.8 + 2.4 * (1 - r)) * anteil), ASCHE)
    if anteil > 0.7:
        m.ell(v(1.5, -1.0, 2.2), (4.6, 3.4, 1.5), KETTE)
        m.kegel(v(-2.5, 1.0, 2.2), v(-5.5, 2.4, 1.2), 1.4, 1.1, KETTE)
        for i in range(12):
            m.ell(v(2 + i * 0.75, -4.0 + 1.2 * math.sin(i * 1.1), 1.6 - i * 0.07), (1.5, 1.5, 0.8), TUCH if i % 4 else FUTTER)
        m.ell(v(-3.0, 4.4, 2.0), (1.9, 2.0, 1.8), KRALLE)  # Schaedel
        for s in (0.7, -0.7):
            m.ell(v(-3.0 + s, 6.0, 2.2), (0.5, 0.5, 0.5), MAUL)
    return m


def sterben(i):
    """12 Bilder: Aufschrei, Niederknien, Zerfall zu Asche"""
    if i < 5:
        return koerper([misch({}, FAUCHT, 0.7), FAUCHT, SPANNT, misch(FAUCHT, KNIET, 0.6), KNIET][i])
    t = min(1, (i - 4) / 5)
    m = koerper(dict(KNIET, neigen=26 + 20 * t))
    zufall = random.Random(3)
    hoehe = 26 * (1 - t) + 0.5
    teile = []
    for mitte, achsen, mat in m.teile:
        if mitte[2] < hoehe - zufall.random() * 3:
            teile.append((mitte, achsen, ASCHE if zufall.random() < t * 1.3 else mat))
    if t < 1:  # davonwehende Flocken
        for _ in range(14):
            teile.append((v(zufall.uniform(-7, 7), zufall.uniform(-5, 5), hoehe + zufall.uniform(1, 11)), np.eye(3) * 0.85, ASCHE))
    m.teile = teile
    return asche(m, min(1, t + 0.1))


FIGUR = Figur("vampire", "vampir_animationen.gif", STIL, koerper, gang,
              angriff=[misch({}, SPANNT, 0.6), SPANNT, HOLT, KRALLT, BEISST, misch({}, BEISST, 0.35)],
              parade=[misch({}, HUELLT, 0.6), HUELLT, dict(HUELLT, drehen=-14), misch({}, HUELLT, 0.4)],
              treffer=[misch({}, FAUCHT, 0.7), FAUCHT, HUELLT, misch({}, FAUCHT, 0.3)],
              sterben=sterben, tod=12, marken_tod={5: 12}, felder=(1, 1), skript="vampir_grafik.py", sprite_id=65,
              portrait=(dict(maul=1.0, umhang=0.0), "s", 1.75, -16, -68), blitz=dict(mat=BLITZ, radius=10, hoch=32, unten=3, mitte=0),
              tafel=(136, 112, 82), mass=4)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
