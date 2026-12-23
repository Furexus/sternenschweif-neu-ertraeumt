"""Kampffigur Tatzelwurm (tatzelwurm): sechsbeiniger, fluegelloser Drachenverwandter, gruen geschuppt mit roetlicher Maehne;
sein Gestank ist sichtbar. Eigene Grafik, kein Originalmaterial. 3 x 3 Felder, Bezugspunkt = Mitte des mittleren Felds.

    python tools/tatzelwurm_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, gerollt, norm, skaliert, v

GROSS = 1.25
SCHUPPE, BAUCH, MAEHNE, KRALLE, AUGE, MAUL, ZAHN, DUNST, BLITZ = range(9)
STIL = Stil(272, 208, 136, 142, [
    {"farben": ["041404", "0c2c08", "1c4910", "306518", "498224", "6da238", "9abe59", "c7db8a"], "rau": 0.11, "glanz": 0.16},
    {"farben": ["38300c", "655920", "928238", "beae59", "dfd386", "f3ebb2"], "zugabe": 0.05, "glanz": 0.1},
    {"farben": ["300800", "591808", "8a3010", "b6511c", "db7d38"], "rau": 0.12, "gewicht": 1.3},
    {"farben": ["41382c", "8a7d65", "cbc3a6", "ffffef"], "gewicht": 1.5, "ohne_rand": True},
    {"farben": ["db8200", "ffdb20", "ffffaa"], "gewicht": 4.5, "leuchtet": True},
    {"farben": ["300408", "79101c", "b23038", "d35d5d"], "gewicht": 1.4},
    {"farben": ["cbc3a6", "ffffff"], "gewicht": 2.2, "ohne_rand": True},
    {"farben": ["414908", "596510", "75821c", "929e34"], "ohne_rand": True, "rau": 0.2},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.7)

# hals: Hoehe des Kopfes; vor: Kopf nach vorn; biegen: S-Bogen des Leibs; flach: 1 = Bauch am Boden
GRUND = dict(wurzel=0.0, hoch=0.0, hals=20.0, vor=0.0, seite=0.0, kopf_neigen=8.0, kopf_drehen=0.0, maul=0.25, biegen=1.0, schwanz=0.0,
             b0l=(9.5, 9.0, 0.0), b0r=(-9.5, 6.0, 0.0), b1l=(10.0, -4.5, 0.0), b1r=(-10.0, -1.5, 0.0), b2l=(9.0, -14.0, 0.0), b2r=(-9.0, -17.0, 0.0))
misch = functools.partial(figur3d.misch, GRUND)


def bogen(punkte, n):
    """Glatte Kurve (Catmull-Rom) durch die Punkte"""
    P = [2 * punkte[0] - punkte[1], *punkte, 2 * punkte[-1] - punkte[-2]]
    aus = []
    for i in range(1, len(P) - 2):
        for s in np.linspace(0, 1, n, endpoint=False):
            a, b, c, d = P[i - 1], P[i], P[i + 1], P[i + 2]
            aus.append(0.5 * (2 * b + (c - a) * s + (2 * a - 5 * b + 4 * c - d) * s * s + (3 * b - a - 3 * c + d) * s ** 3))
    return aus + [punkte[-1]]


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    w, h, b, sw = p["wurzel"], 9.0 + p["hoch"], p["biegen"], p["schwanz"]
    kopf = v(p["seite"], 21.0 + w + p["vor"], p["hals"] + p["hoch"] * 0.6)
    # Rueckgrat: Schwanz rollt sich hinten zur Seite ein, der Hals steigt auf
    grat = [v(-15 + sw, -13 + w * 0.6, 2.0), v(-13 + sw * 0.7, -21 + w * 0.7, 2.4), v(-4.0 + sw * 0.4, -26 + w, 3.6), v(2.2 * b, -20 + w, h * 0.72), v(2.0 * b, -13 + w, h),
            v(-1.6 * b, -4 + w, h + 0.6), v(-1.0 * b, 5 + w, h + 1.4), v(0.4 * b + p["seite"] * 0.3, 12 + w + p["vor"] * 0.4, h * 0.6 + p["hals"] * 0.42), kopf - v(p["seite"] * 0.15, 5.0, 1.0)]
    dick = [0.9, 2.0, 3.6, 5.4, 6.8, 7.2, 7.4, 6.0, 4.6]
    linie = bogen(grat, 9)
    n = len(linie)
    richtung = [norm(linie[min(i + 1, n - 1)] - linie[max(i - 1, 0)]) for i in range(n)]
    radius = [float(np.interp(i / 9, range(len(dick)), dick)) for i in range(n)]
    for i, (q, d, r) in enumerate(zip(linie, richtung, radius)):
        q = v(q[0], q[1], max(q[2], r * 0.8))
        linie[i] = q
        m.ell(q, (r * 1.08, r, r), SCHUPPE)
        if 18 < i:
            unten = norm(np.cross(np.cross(d, v(0, 0, 1)), d)) * -1
            m.ell(q + unten * r * 0.42, (r * 0.78, r * 0.5, r * 0.72), BAUCH)
    # Rueckenzacken und rote Maehne auf Hals und Schultern
    for i in range(4, n - 3, 2):
        d, r = richtung[i], radius[i]
        auf = norm(v(0, 0, 1) - d * d[2])
        o = linie[i] + auf * r * 0.8
        if i < n * 0.58:
            m.horn([o, o + auf * (1.2 + r * 0.35) - d * 0.6, o + auf * (1.6 + r * 0.42) - d * 2.4], 1.1 + r * 0.1, 0.3, KRALLE if i % 4 else MAEHNE)
        else:
            quer = norm(np.cross(d, auf))
            for f in (-1.1, -0.5, 0, 0.5, 1.1):
                a = linie[i] + (auf * math.cos(f) + quer * math.sin(f)) * r * 0.92
                m.horn([a, a + auf * 1.6 + quer * f * 1.6 - d * 1.4, a + quer * f * 2.2 - d * 4.8 + auf * 0.2], 1.6, 0.35, MAEHNE)
    # Kopf: breite Echsenschnauze, Backenbart, kurze Hoerner
    K = drehung(p["kopf_neigen"], p["kopf_drehen"], 0)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    auf = p["maul"]
    m.ell(k(0, -1, 0.4), (5.2, 5.4, 4.6), SCHUPPE, K)
    m.kegel(k(0, 2.0, 0.4), k(0, 9.2, -0.6), 4.0, 2.7, SCHUPPE)
    m.ell(k(0, 10.6, -0.2), (2.6, 1.8, 1.9), SCHUPPE, K)
    m.ell(k(0, 5.8, -2.0 - 0.8 * auf), (2.9, 5.2, 0.6 + 1.7 * auf), MAUL, K)
    m.kegel(k(0, 0.6, -3.0 - 0.6 * auf), k(0, 8.8, -2.8 - 3.4 * auf), 3.2, 1.8, BAUCH)
    if auf > 0.6:
        m.horn([k(0, 5, -2.6 - auf), k(0, 11, -2.4 - auf), k(1.6, 15.5, -4.6 - auf)], 1.0, 0.4, MAUL)
    for s in (1, -1):
        m.ell(k(s * 3.4, 2.6, 2.7), (1.7, 1.9, 1.3), SCHUPPE, K)
        m.ell(k(s * 3.7, 3.5, 2.4), (1.05, 1.1, 0.95), AUGE, K)
        m.ell(k(s * 1.4, 11.9, 0.5), (0.6, 0.6, 0.6), MAUL, K)
        m.horn([k(s * 3.0, -2.0, 3.6), k(s * 4.6, -5.0, 6.6), k(s * 4.0, -9.0, 7.0)], 1.5, 0.35, KRALLE)
        for i in range(4):
            a = k(s * 4.6, -0.5 - i * 1.2, 1.6 - i * 1.7)
            m.horn([a, a + K @ v(s * 2.6, -1.2, 0.2), a + K @ v(s * 3.4, -4.6, -1.4)], 1.5, 0.35, MAEHNE)
        for y in (9.6, 7.2, 4.8):
            m.horn([k(s * 2.4, y, -1.2), k(s * 2.5, y, -2.4), k(s * 2.3, y - 0.2, -3.6)], 0.62, 0.25, ZAHN)
        m.horn([k(s * 1.8, 8.6, -2.6 - 3.0 * auf), k(s * 2.0, 8.8, -1.6 - 2.4 * auf), k(s * 1.9, 8.6, -0.8 - 2.0 * auf)], 0.6, 0.25, ZAHN)
    # Sechs kurze, gespreizte Beine
    for paar, stelle in ((0, 0.74), (1, 0.60), (2, 0.42)):
        i = int(stelle * (n - 1))
        for s, seite in ((1, "l"), (-1, "r")):
            quer = norm(v(richtung[i][1], -richtung[i][0], 0)) * s
            schulter = linie[i] + quer * radius[i] * 0.75 - v(0, 0, 1.0)
            x, y, z = p["b%d%s" % (paar, seite)]
            fuss = v(x, y, z + 1.7)
            knie, fuss = gelenk(schulter, fuss, 6.0, 6.4, norm(v(s * 1.0, 0.1, 1.1)))
            m.muskel(schulter, knie, 3.6, 3.3, 2.2, SCHUPPE)
            m.muskel(knie, fuss, 2.2, 2.2, 1.7, SCHUPPE)
            m.ell(fuss + v(s * 0.4, 0.8, -0.4), (2.6, 2.7, 1.4), SCHUPPE)
            for f in (-1, 0, 1):
                g = fuss + v(f * 1.5 + s * 0.6, 2.2 - abs(f) * 0.4, -0.5)
                m.horn([g, g + v(f * 0.4 + s * 0.3, 1.7, 0.5), g + v(f * 0.6 + s * 0.4, 3.0, -0.9)], 0.95, 0.3, KRALLE)
    fellmuster(m)
    return skaliert(m, GROSS)


def gestank(pose, phase):
    """Gelbgruene Schwaden aus dem Maul"""
    m = koerper(pose)
    for i in range(70):
        q = (i + 1) / 70
        w = i * 2.4 + phase
        g = (0.7 + 1.5 * q) * (0.6 if i % 3 else 1.0)
        m.ell(v(8 * q * math.cos(w), 36 + 17 * q + phase * 2, 20 - 8 * q + 5 * q * math.sin(w) + 1.5 * math.sin(i)) * GROSS, (g * 1.5, g * 1.5, g * 0.7), DUNST)
    return m


def gang(weg, gesamt):
    """Dreifussgang wie bei einem Insekt, dazu schlaengelt der Leib"""
    a, b = figur3d.diagonalgang(weg, gesamt, 3.0)
    feld = FELD / GROSS
    d = dict(wurzel=weg * feld, biegen=1.0 + 1.6 * (a[0] - b[0]), kopf_drehen=(b[0] - a[0]) * 8, seite=(a[0] - b[0]) * 2.5, schwanz=(b[0] - a[0]) * 5, hals=18.5, vor=1.5)
    for name, (ort, hoch) in (("b0r", a), ("b1l", a), ("b2r", a), ("b0l", b), ("b1r", b), ("b2l", b)):
        x, y, _ = GRUND[name]
        d[name] = (x, y + ort * feld, hoch)
    return d


BAEUMT = dict(hals=33, vor=-9, kopf_neigen=-6, maul=1.0, hoch=1.5, b0l=(10, 9, 12), b0r=(-10, 8, 14), schwanz=6)
HOLT = dict(BAEUMT, hals=35, vor=-12, seite=-5, kopf_drehen=16, kopf_neigen=10, schwanz=9)
SCHNAPPT = dict(hals=13, vor=9, wurzel=4, kopf_neigen=6, maul=1.3, biegen=-0.6, schwanz=-4, b0l=(10, 15, 0), b0r=(-10, 11, 0), b1l=(10, 0, 0), b1r=(-10, 3, 0))
STINKT = dict(hals=22, vor=3, kopf_neigen=2, maul=1.4, schwanz=4)
DUCKT = dict(hals=10, vor=-4, kopf_neigen=16, kopf_drehen=-18, seite=4, hoch=-2.5, maul=0.4, biegen=2.0, schwanz=-6)
BRUELLT = dict(hals=31, vor=-7, kopf_neigen=-32, maul=1.4, schwanz=8, biegen=1.8)
SACKT = dict(hals=9, vor=2, hoch=-4.2, kopf_neigen=14, maul=0.8, biegen=1.8, b0l=(13, 11, 0), b0r=(-13, 8, 0), b1l=(13, -4, 0), b1r=(-13, -1, 0), b2l=(12, -14, 0), b2r=(-12, -17, 0))
TOT = dict(SACKT, hals=5.0, hoch=-5.0, kopf_neigen=4, kopf_drehen=24, seite=5, vor=1, maul=1.0, schwanz=5)


def sterben(i):
    """13 Bilder: Bruellen, Winden, Zusammensacken"""
    folge = [misch({}, BRUELLT, 0.6), BRUELLT, dict(BRUELLT, biegen=-1.8, seite=-5, kopf_drehen=-20), dict(BAEUMT, seite=5, biegen=2.4), misch(BAEUMT, SACKT, 0.45), misch(BAEUMT, SACKT, 0.8), SACKT,
             dict(SACKT, hals=12), misch(SACKT, TOT, 0.5), misch(SACKT, TOT, 0.8), TOT, TOT, TOT]
    return koerper(folge[i])


FIGUR = Figur("tatzelwurm", "tatzelwurm_animationen.gif", STIL, koerper, gang,
              angriff=[misch({}, BAEUMT, 0.6), BAEUMT, HOLT, SCHNAPPT, functools.partial(gestank, STINKT, 0.0), functools.partial(gestank, misch({}, STINKT, 0.6), 1.2)],
              parade=[misch({}, DUCKT, 0.6), DUCKT, dict(DUCKT, kopf_drehen=10), misch({}, DUCKT, 0.4)],
              treffer=[misch({}, BRUELLT, 0.6), BRUELLT, DUCKT, misch({}, BRUELLT, 0.3)],
              sterben=sterben, tod=13, marken_tod={6: 12}, felder=(3, 3), skript="tatzelwurm_grafik.py", sprite_id=44,
              portrait=(dict(maul=0.8), "sw", 0.85, -35, -38), blitz=dict(mat=BLITZ, radius=30, hoch=34, unten=4, mitte=-3),
              tafel=(236, 190, 128), mass=2)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
