"""Kampffigur Mammut (mammoth): eigene Grafik, kein Originalmaterial. 3 x 3 Felder, Bezugspunkt = Mitte des mittleren Felds.

    python tools/mammut_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, gerollt, norm, skaliert, v

GROSS = 1.22
FELL, ZOTTEL, HAUT, ELFENBEIN, AUGE, MAUL, NAGEL, BLITZ = range(8)
STIL = Stil(264, 220, 132, 152, [
    {"farben": ["180800", "2c1004", "411c08", "592c10", "713d1c", "8a4d28", "a26539", "ba7d4d", "d39a69"], "rau": 0.13, "glanz": 0.03},
    {"farben": ["140800", "241004", "381808", "4d240c", "653414", "7d4520", "965930"], "rau": 0.16, "glanz": 0.02, "zugabe": 0.03},
    {"farben": ["20140c", "382418", "513828", "6d4d39", "8a6549", "a6825d"], "rau": 0.05},
    {"farben": ["594528", "92794d", "c3ae7d", "e7d7aa", "ffffe3"], "gewicht": 1.7, "zugabe": 0.05, "ohne_rand": True},
    {"farben": ["100400", "200800"], "gewicht": 5.0},
    {"farben": ["300000", "710000", "a22018"], "gewicht": 1.2},
    {"farben": ["594938", "8a7961", "b2a28a"], "gewicht": 1.2},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.6)

# ruessel: Stuetzpunkte zwei und drei vor dem Kopf (y, z)
GRUND = dict(wurzel=0.0, hoch=0.0, neigen=0.0, drehen=0.0, kippen=0.0, kopf_neigen=0.0, kopf_drehen=0.0, maul=0.0,
             ruessel=(9.0, -16.0, 5.0, -27.0), vorn_l=(7.0, 4.0, 0.0), vorn_r=(-7.0, 1.0, 0.0),
             hinten_l=(7.0, -21.0, 0.0), hinten_r=(-7.0, -18.0, 0.0))
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    becken = v(0, -20 + p["wurzel"], 24 + p["hoch"])
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    # Rumpf: abfallender Ruecken, Buckel ueber den Schultern, tief haengendes Fell
    m.ell(t(0, 0, 0), (9.6, 9.0, 10.5), FELL, R)
    m.ell(t(0, 9, 1.5), (11.0, 11.5, 11.5), FELL, R)
    m.ell(t(0, 19, 4), (11.2, 10.0, 13.0), FELL, R)
    m.ell(t(0, 5, 1), (10.4, 11, 11.2), FELL, R)
    m.ell(t(0, 14, 3.6), (11.2, 11, 12.4), FELL, R)
    m.ell(t(0, 17, 10.5), (8.4, 12.0, 7.4), FELL, R)
    m.ell(t(0, 11, 7.5), (8.4, 12.0, 6.6), FELL, R)
    m.ell(t(0, 9, -7), (9.8, 15.0, 6.5), ZOTTEL, R)
    m.horn([t(0, -8.5, 3), t(0, -11.5, -3), t(0, -10.5, -11)], 1.5, 0.8, FELL)
    m.ell(t(0, -10.5, -12), (1.5, 1.5, 2.6), ZOTTEL, R)
    # Zotteln an Flanken, Brust und Hinterteil
    for s in (1, -1):
        for i in range(13):
            y = -6 + i * 2.6
            lang = 9 + 3.5 * math.sin(i * 2.4 + s)
            aussen = 9.6 + 1.6 * math.sin(math.pi * (i + 1) / 14)
            oben = 3 * math.sin(i * 1.9 + s) - 1
            m.horn([t(s * (aussen - 0.9), y, oben), t(s * (aussen + 1.2), y - 0.6, -5), t(s * (aussen - 1.2), y - 1.6, -6 - lang)], 1.9, 0.35, FELL if i % 3 else ZOTTEL)
    for i in range(7):
        x = (i - 3) * 2.6
        m.horn([t(x, 27, 0), t(x, 28, -6), t(x, 25, -15 - 2.5 * math.cos(i * 2.1))], 2.0, 0.35, ZOTTEL if i % 2 else FELL)
    # Beine: Saeulen mit Zottelfell und hellen Naegeln
    for vorn in (True, False):
        for s, seite in ((1, "l"), (-1, "r")):
            fuss = v(*p[("vorn_" if vorn else "hinten_") + seite]) + v(0, 0, 2.2)
            oben = t(s * 7.0, 20 if vorn else 1, -4)
            knie, fuss = gelenk(oben, fuss, 10.5, 10.5, norm(R @ v(s * 0.1, 1.0 if vorn else 0.5, 0)))
            m.muskel(oben, knie, 6.2, 5.8, 4.7, FELL)
            m.muskel(knie, fuss, 4.7, 4.6, 4.1, FELL)
            m.ell(fuss - v(0, 0, 0.6), (4.6, 5.0, 2.2), HAUT)
            for f in (-1, 0, 1):
                m.ell(fuss + v(f * 2.4, 4.0 - abs(f) * 0.9, -0.9), (1.2, 1.0, 1.2), NAGEL)
            for w in range(6):
                a = w * math.pi / 3 + 0.4
                q = knie + v(math.cos(a) * 3.9, math.sin(a) * 3.9, 0)
                m.horn([q, q + v(0, 0, -3), q + (fuss - knie) * 0.8 + v(math.cos(a), math.sin(a), 0)], 1.4, 0.3, ZOTTEL)
    # Kopf: hoher Schaedel mit Schopf, kleine Ohren, Ruessel, weit geschwungene Stosszaehne
    K = drehung(p["neigen"] * 0.35 + p["kopf_neigen"], p["drehen"] + p["kopf_drehen"], p["kippen"] * 0.5)
    kopf = t(0, 28, 8)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 21, 6), k(0, 1, 0), 9.0, 7.5, FELL)
    m.ell(k(0, 4, 0), (7.6, 7.5, 9.0), FELL, K)
    m.ell(k(0, 3, 8.5), (5.6, 5.4, 5.0), FELL, K)
    for i in range(5):
        m.horn([k((i - 2) * 2.0, 5.5, 11.5), k((i - 2) * 2.4, 9.8, 10), k((i - 2) * 2.7, 10.8, 5.5)], 1.6, 0.4, ZOTTEL)
    m.ell(k(0, 9.5, -3), (4.6, 4.2, 5.6), FELL, K)
    for s in (1, -1):
        m.ell(k(s * 8.0, -0.5, 1.5), (1.4, 3.4, 4.4), FELL, K)
        m.ell(k(s * 8.8, 0.2, 1.0), (0.8, 2.2, 3.0), HAUT, K)
        m.ell(k(s * 5.6, 9.0, 1.4), (1.1, 1.1, 1.1), AUGE, K)
        m.ell(k(s * 4.6, 10.5, -6.5), (2.5, 2.6, 2.8), HAUT, K)
        m.horn([k(s * 4.6, 11.0, -7.5), k(s * 11.5, 21.0, -21.0), k(s * 7.5, 30.0, -4.0)], 2.1, 0.5, ELFENBEIN)
        m.horn([k(s * 7.5, 30.0, -4.0), k(s * 6.2, 32.0, 0.0), k(s * 3.8, 31.5, 3.0)], 0.9, 0.3, ELFENBEIN)
    y1, z1, y2, z2 = p["ruessel"]
    a, b, c = k(0, 12.5, -4), k(0, 12.5 + y1, z1), k(0, 12.5 + y2, z2)
    m.horn([a, b, c], 3.7, 1.7, HAUT)
    m.ell(c, (1.9, 1.9, 1.9), HAUT)
    if p["maul"] > 0.1:
        m.ell(k(0, 9.5, -8.5), (2.6, 3.0, 1.2 + 1.8 * p["maul"]), MAUL, K)
    m.ell(k(0, 7.5, -8.0 - 2.6 * p["maul"]), (3.0, 3.8, 2.0), HAUT, K)
    fellmuster(m, R, becken)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    a, b = figur3d.diagonalgang(weg, gesamt, 3.6)
    feld = FELD / GROSS
    d = dict(wurzel=weg * feld, hoch=0.10 * (a[1] + b[1]), drehen=(a[0] - b[0]) * 4, kippen=(a[1] - b[1]) * 0.5,
             kopf_neigen=3 + (a[1] + b[1]) * 0.6, kopf_drehen=(b[0] - a[0]) * 5, ruessel=(9, -16, 5 + (a[0] - b[0]) * 6, -27))
    for name, (ort, hoch) in (("vorn_r", a), ("hinten_l", a), ("vorn_l", b), ("hinten_r", b)):
        x, y, _ = GRUND[name]
        d[name] = (x, y + ort * feld, hoch)
    return d


RUFT = dict(kopf_neigen=-24, maul=0.9, ruessel=(17, 0, 13, 22), neigen=-5, hoch=0.5)
STEIGT = dict(neigen=-27, hoch=1.5, kopf_neigen=-10, maul=1.0, ruessel=(17, 2, 16, 22), vorn_l=(7, 8, 17), vorn_r=(-7, 5, 13))
SENKT = dict(neigen=7, hoch=-1, kopf_neigen=26, maul=0.3, ruessel=(6, -14, -2, -20), vorn_l=(7.5, 8, 0), vorn_r=(-7.5, 2, 0))
STOSS = dict(neigen=3, wurzel=6, kopf_neigen=12, maul=0.8, ruessel=(12, -12, 14, 6), vorn_l=(7.5, 9, 0), vorn_r=(-7.5, 5, 0))
HEBT = dict(neigen=-8, wurzel=5, kopf_neigen=-26, kopf_drehen=16, maul=1.0, ruessel=(17, -4, 18, 16), vorn_l=(7.5, 9, 0), vorn_r=(-7.5, 5, 0))
WEICHT = dict(neigen=-6, wurzel=-2, kopf_neigen=14, kopf_drehen=-20, maul=0.6, ruessel=(7, -8, 14, -6))
KNIET = dict(neigen=20, hoch=-9, kopf_neigen=2, maul=0.7, ruessel=(10, -12, 16, -16), vorn_l=(8, 6, 0), vorn_r=(-8, 3, 0))
SACKT = dict(neigen=6, hoch=-12, kopf_neigen=16, maul=0.6, ruessel=(10, -10, 18, -11), vorn_l=(9, 12, 0), vorn_r=(-9, 9, 0),
             hinten_l=(9, -13, 0), hinten_r=(-9, -11, 0))
LIEGT = dict(SACKT, neigen=0, kopf_neigen=6, ruessel=(12, -8, 20, -4), vorn_l=(5, 14, 4), vorn_r=(-5, 8, 4), hinten_l=(5, -8, 2), hinten_r=(-5, -14, 2))


def sterben(i):
    """14 Bilder: Aufbaeumen, Wanken, in die Knie, auf die Seite stuerzen"""
    if i < 7:
        return koerper([misch({}, RUFT, 0.6), RUFT, dict(RUFT, kippen=-7), dict(RUFT, kippen=8, kopf_neigen=-8), misch({}, KNIET, 0.6), KNIET, SACKT][i])
    return gerollt(koerper(misch(SACKT, LIEGT, min(1, (i - 6) / 3))), [14, 38, 68, 86, 78, 84, 84][i - 7], 14)


FIGUR = Figur("mammoth", "mammut_animationen.gif", STIL, koerper, gang,
              angriff=[RUFT, STEIGT, SENKT, STOSS, HEBT, misch({}, HEBT, 0.4)],
              parade=[misch({}, WEICHT, 0.6), WEICHT, SENKT, misch({}, SENKT, 0.4)],
              treffer=[misch({}, RUFT, 0.6), WEICHT, RUFT, misch({}, WEICHT, 0.4)],
              sterben=sterben, tod=14, marken_tod={9: 12}, felder=(3, 3), skript="mammut_grafik.py", sprite_id=44,
              portrait=(dict(kopf_neigen=0), "s", 0.72, -16, -36), blitz=dict(mat=BLITZ, radius=33, hoch=46, unten=6, mitte=0),
              tafel=(236, 208, 148), mass=2)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
