"""Kampffigur Wildschwein (wild_boar): eigene Grafik, kein Originalmaterial. Belegt wie die Raubkatzen des Originals ihr Feld
und das dahinter; Bezugspunkt = Mitte des vorderen Felds.

    python tools/wildschwein_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, gerollt, norm, skaliert, v

GROSS = 1.12
FELL, BORSTE, SCHNAUZE, HAUER, AUGE, SCHEIBE, MAUL, HUF, BLITZ = range(9)
STIL = Stil(128, 112, 64, 74, [
    {"farben": ["100c08", "201810", "342818", "493824", "615134", "796549", "927d61", "aa9679"], "rau": 0.13, "glanz": 0.03},
    {"farben": ["080404", "14100c", "241c14", "383020", "514530"], "rau": 0.10, "glanz": 0.02},
    {"farben": ["1c1410", "38281c", "554130", "755d49", "927965"], "rau": 0.05},
    {"farben": ["b2a28a", "e3d7be", "ffffff"], "gewicht": 2.6, "zugabe": 0.1, "ohne_rand": True},
    {"farben": ["8a2000", "e35920"], "gewicht": 3.0},
    {"farben": ["41201c", "714138", "a2655d", "c38a82"], "gewicht": 1.6},
    {"farben": ["300000", "710000", "a22018"], "gewicht": 1.6},
    {"farben": ["0c0804", "1c1410", "342820"], "gewicht": 1.4},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.6)

GRUND = dict(wurzel=0.0, hoch=0.0, neigen=0.0, drehen=0.0, kippen=0.0, kopf_neigen=20.0, kopf_drehen=0.0, maul=0.0,
             vorn_l=(3.8, 2.0, 0.0), vorn_r=(-3.8, -0.5, 0.0), hinten_l=(3.8, -17.5, 0.0), hinten_r=(-3.8, -15.0, 0.0))
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    becken = v(0, -16 + p["wurzel"], 11.5 + p["hoch"])
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    # Keil: hinten schmal, vorn hoher Widerrist mit Borstenkamm
    m.ell(t(0, 0, 0), (5.2, 6.0, 5.6), FELL, R)
    m.ell(t(0, 7, 0.6), (6.0, 8.0, 6.3), FELL, R)
    m.ell(t(0, 14, 1.8), (6.0, 6.4, 7.4), FELL, R)
    m.ell(t(0, 8, -3.2), (4.8, 8.5, 3.6), BORSTE, R)
    for i in range(12):
        y = 0 + i * 1.75
        z = 5.4 + 3.4 * math.sin(min(1, i / 9) * math.pi / 2)
        m.horn([t(0, y, z), t(0, y - 0.8, z + 1.8), t((i % 3 - 1) * 0.9, y - 2.6, z + 2.4 + (i % 2))], 1.2, 0.3, BORSTE)
    m.horn([t(0, -5.5, 2.5), t(1.0, -8.5, 1), t(0.4, -8.8, -4)], 0.8, 0.5, BORSTE)
    m.ell(t(0.4, -8.8, -5), (0.9, 0.9, 1.4), BORSTE, R)
    for vorn in (True, False):
        for s, seite in ((1, "l"), (-1, "r")):
            fuss = v(*p[("vorn_" if vorn else "hinten_") + seite]) + v(0, 0, 1.2)
            oben = t(s * 3.8, 14.5 if vorn else 0, -1.5)
            knie, fuss = gelenk(oben, fuss, 5.6, 5.6, norm(R @ v(0, 0.6 if vorn else 1.0, 0)))
            m.muskel(oben, knie, 3.6 if vorn else 3.9, 3.0, 1.9, FELL)
            m.muskel(knie, fuss, 1.9, 1.7, 1.3, BORSTE)
            for f in (-0.8, 0.8):
                m.ell(fuss + v(f, 0.9, -0.3), (0.9, 1.5, 1.1), HUF)
    # Kopf: langer Keil bis zur Ruesselscheibe, Hauer nach oben
    K = drehung(p["neigen"] * 0.4 + p["kopf_neigen"], p["drehen"] + p["kopf_drehen"], p["kippen"] * 0.5)
    kopf = t(0, 20, 2.0)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 15, 2.2), k(0, 0, 0), 6.2, 5.0, FELL)
    m.ell(k(0, 1.5, 0), (4.4, 5.0, 4.8), FELL, K)
    m.kegel(k(0, 3, -0.4), k(0, 11.5, -1.6), 3.7, 2.1, FELL)
    m.kegel(k(0, 8, -0.8), k(0, 12.0, -1.6), 2.5, 2.0, SCHNAUZE)
    m.ell(k(0, 13.4, -1.5), (2.2, 0.8, 2.0), SCHEIBE, K)
    for s in (1, -1):
        m.ell(k(s * 0.9, 14.1, -1.4), (0.45, 0.4, 0.6), MAUL, K)
        m.horn([k(s * 3.0, -0.5, 3.6), k(s * 4.4, 0.0, 6.4), k(s * 4.2, 0.9, 8.4)], 1.7, 0.5, FELL)
        m.ell(k(s * 2.9, 5.2, 1.6), (0.8, 0.9, 0.8), AUGE, K)
        m.horn([k(s * 1.9, 9.6, -3.4), k(s * 4.4, 11.2, -3.2), k(s * 3.9, 11.0, 1.2)], 0.95, 0.35, HAUER)
    auf = p["maul"]
    if auf > 0.1:
        m.ell(k(0, 8.6, -3.4 - auf), (1.6, 3.4, 0.6 + auf), MAUL, K)
    m.kegel(k(0, 4, -3.0 - 0.8 * auf), k(0, 10.4, -3.8 - 2.4 * auf), 2.3, 1.2, SCHNAUZE)
    fellmuster(m, R, becken)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    a, b = figur3d.diagonalgang(weg, gesamt, 3.0)
    feld = FELD / GROSS
    d = dict(wurzel=weg * feld, hoch=0.25 * (a[1] + b[1]), drehen=(a[0] - b[0]) * 4, kopf_drehen=(b[0] - a[0]) * 5, kopf_neigen=24)
    for name, (ort, hoch) in (("vorn_r", a), ("hinten_l", a), ("vorn_l", b), ("hinten_r", b)):
        x, y, _ = GRUND[name]
        d[name] = (x, y + ort * feld, hoch)
    return d


SCHARRT = dict(kopf_neigen=40, wurzel=-3, neigen=4, hoch=-0.8, vorn_r=(-3.8, 3.5, 3.5))
DUCKT = dict(kopf_neigen=48, wurzel=-4, neigen=7, hoch=-1.8, vorn_l=(4.4, -1, 0), vorn_r=(-4.4, -2.5, 0), maul=0.4)
RAMMT = dict(kopf_neigen=30, wurzel=8, neigen=2, vorn_l=(4, 11, 2.5), vorn_r=(-4, 9, 3.5), hinten_l=(4, -13, 0), hinten_r=(-4, -11, 0), maul=0.8)
REISST = dict(kopf_neigen=-22, kopf_drehen=20, wurzel=9, neigen=-14, hoch=0.8, vorn_l=(4, 11, 0), vorn_r=(-4, 9, 0), hinten_l=(4, -11, 0),
              hinten_r=(-4, -9, 0), maul=1.0)
SPRINGT = dict(wurzel=-4, neigen=-8, kopf_neigen=8, kopf_drehen=-24, hoch=0.8, maul=0.7, vorn_l=(4.5, -1, 2), vorn_r=(-4.5, -3, 0))
QUIEKT = dict(neigen=-16, hoch=0.5, kopf_neigen=-26, maul=1.0, vorn_l=(4, 2, 4), vorn_r=(-4, 0, 3))
SACKT = dict(hoch=-4.5, neigen=5, kopf_neigen=26, maul=0.6, vorn_l=(5, 6, 0), vorn_r=(-5, 4, 0), hinten_l=(5, -11, 0), hinten_r=(-5, -10, 0))
LIEGT = dict(SACKT, neigen=0, kopf_neigen=6, vorn_l=(2.5, 6, 3), vorn_r=(-2.5, 1, 3), hinten_l=(2.5, -9, 1.5), hinten_r=(-2.5, -15, 1.5))


def sterben(i):
    """12 Bilder: Aufbaeumen, Straucheln, Umkippen"""
    if i < 5:
        return koerper([misch({}, QUIEKT, 0.6), QUIEKT, dict(QUIEKT, kippen=-12), misch(QUIEKT, SACKT, 0.6), SACKT][i])
    return gerollt(koerper(misch(SACKT, LIEGT, min(1, (i - 4) / 3))), [24, 58, 92, 80, 88, 88, 88][i - 5], 8)


FIGUR = Figur("wild_boar", "wildschwein_animationen.gif", STIL, koerper, gang,
              angriff=[SCHARRT, DUCKT, RAMMT, REISST, misch({}, REISST, 0.35)],
              parade=[misch({}, SPRINGT, 0.6), SPRINGT, DUCKT, misch({}, DUCKT, 0.4)],
              treffer=[misch({}, QUIEKT, 0.6), QUIEKT, SPRINGT, misch({}, SPRINGT, 0.4)],
              sterben=sterben, tod=12, marken_tod={6: 12}, felder=(1, 2), skript="wildschwein_grafik.py", sprite_id=24,
              portrait=(dict(maul=0.6), "s", 1.3, -16, -38), blitz=dict(mat=BLITZ, radius=14, hoch=20, unten=3, mitte=-7), tafel=(148, 116, 76))


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
