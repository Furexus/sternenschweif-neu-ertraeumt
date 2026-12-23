"""Kampffigur Morfu (morfu): riesige Schnecke mit poroesem Mantel, rundem Zahnmaul und zwei Stielen; verschiesst
Hornsplitter. Eigene Grafik, kein Originalmaterial. Belegt ihr Feld und das dahinter; Bezugspunkt = Mitte des vorderen Felds.

    python tools/morfu_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math
import random

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, skaliert, v

GROSS = 1.0
MANTEL, LOCH, FLEISCH, FURCHE, SAUM, ZAHN, SCHLUND, KUGEL, BLITZ = range(9)
STIL = Stil(136, 120, 68, 82, [
    {"farben": ["2c1814", "492c20", "694530", "8a6145", "aa7d5d", "c79e7d", "e3c3a2"], "rau": 0.12, "glanz": 0.06},
    {"farben": ["180c08", "301c14", "492c20"], "gewicht": 1.5},
    {"farben": ["300408", "5d1014", "8a2420", "b24138", "d3695d"], "glanz": 0.25},
    {"farben": ["200004", "38080c", "5d1014"], "gewicht": 1.3},
    {"farben": ["7d594d", "ae8a7d", "d7b8a8", "f7e3d7"], "glanz": 0.25, "gewicht": 1.3},
    {"farben": ["b2a286", "e3d7be", "ffffff"], "gewicht": 1.25, "zugabe": 0.2, "ohne_rand": True},
    {"farben": ["080000", "180408"], "gewicht": 1.7},
    {"farben": ["490008", "86080c", "ba1c14", "eb5538", "ffaa92"], "gewicht": 1.6, "glanz": 0.4},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.7)

# vorn/hinten verschieben die Enden (Kriechen), heben richtet den Vorderleib auf, flach drueckt alles zu Boden
GRUND = dict(vorn=0.0, hinten=0.0, heben=0.0, flach=0.0, seite=0.0, maul=0.45, stiele=0.0, blick=0.0)
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    R = drehung(-p["heben"] * 26, 0, p["seite"])
    dreh = v(0, -12, 3)

    def ort(x, y, z):
        """Punkt des ruhenden Koerpers -> Pose"""
        t = min(1, max(0, (y + 26) / 30))
        q = v(x * (1 + 0.25 * p["flach"]), y, z * (1 - 0.62 * p["flach"]))
        vorne = min(1, max(0, (y + 14) / 12))  # nur der Vorderleib hebt sich
        q = q + (R @ (q - dreh) + dreh - q) * vorne * vorne * (3 - 2 * vorne)
        return q + v(0, p["hinten"] + (p["vorn"] - p["hinten"]) * t, 0)

    def ell(x, y, z, achsen, mat, r=None):
        a = (achsen[0] * (1 + 0.25 * p["flach"]), achsen[1], achsen[2] * (1 - 0.6 * p["flach"]))
        m.ell(ort(x, y, z), a, mat, R if r is None and y > -8 else r)
    # Mantel: vorn hoher Buckel, nach hinten abfallend
    huelle = [(0, -1.0, 14.5, (8.8, 6.0, 9.6)), (0, -5.5, 13.5, (9.8, 7.5, 10.6)), (0, -11.0, 11.0, (9.6, 8.0, 9.6)), (0, -17.0, 7.5, (8.0, 8.0, 7.6)),
              (0, -23.0, 4.0, (5.2, 6.5, 4.6)), (0, -28.0, 1.6, (2.6, 4.0, 2.0))]
    for x, y, z, achsen in huelle:
        ell(x, y, z, achsen, MANTEL)
    # zerklueftete Platten auf Ruecken und Flanken, dazwischen Poren
    zufall = random.Random(5)
    for i in range(44):
        n = zufall.randrange(1, 5)
        x, y, z, (ax, ay, az) = huelle[n]
        w = zufall.uniform(-1.25, 1.25)
        laengs = zufall.uniform(-0.45, 0.45)
        r = math.sqrt(1 - laengs * laengs)
        q = (x + ax * math.sin(w) * r, y + ay * laengs, z + az * math.cos(w) * r)
        if i % 3 == 0:
            ell(*q, (2.6, 2.8, 1.6), MANTEL)
        else:
            ell(*q, (zufall.uniform(0.9, 1.6),) * 2 + (1.1,), LOCH)
    for s in (1, -1):
        for i in range(8):
            y = 1 - i * 3.4
            breit = [9.2, 10.2, 10.4, 10.0, 9.2, 8.0, 6.4, 4.4][i]
            hoch = [7, 7.5, 7, 6, 5.4, 4.4, 3.2, 2.2][i]
            m.horn([ort(s * (breit - 1.6), y, hoch + 2), ort(s * (breit + 1.0), y - 0.5, hoch - 1), ort(s * (breit + 1.2 + (i % 2)), y - 2.4, 0.8 + 1.4 * (i % 2))],
                   2.3, 0.5, MANTEL)
    # Kriechsohle: blasser, schleimiger Saum
    for i in range(9):
        y = 4 - i * 3.4
        ell(0, y, 1.0, ([8.8, 9.6, 9.8, 9.6, 9.0, 8.0, 6.6, 5.0, 3.0][i], 2.6, 1.3), SAUM)
    for s in (1, -1):
        ell(s * 7.0, 6.0, 1.3, (4.2, 3.4, 1.6), SAUM)
        ell(s * 9.6, 7.4, 1.0, (2.6, 2.2, 1.1), SAUM)
    # Vorderseite: roter, gefurchter Bauch im hellen Mantelsaum
    ell(0, 3.0, 8.5, (6.8, 4.6, 8.6), FLEISCH)
    for i in range(5):
        ell(0, 5.4 + 0.5 * math.sin(i * 1.2), 2.6 + i * 2.1, (5.6 - 0.25 * i, 2.3, 0.75), FURCHE)
    for w in np.linspace(-0.12, 1.12, 34):
        a = math.pi * w
        x, z = 8.0 * math.cos(a), 6.5 + 17.0 * max(-0.32, math.sin(a))
        ell(x, 4.6 + 0.7 * math.sin(w * 19), z, (1.35, 1.5, 1.35), SAUM)
    # Maul: Lippenring, schwarzer Schlund, Kranz spitzer Zaehne
    auf = 0.55 + 0.6 * p["maul"]
    ell(0, 5.4, 16.6, (5.6, 2.8, 5.6), FLEISCH)
    ell(0, 7.7, 16.6, (4.9 * auf, 1.5, 4.9 * auf), SCHLUND)
    for i in range(9):
        a = 2 * math.pi * i / 9 + 0.3
        c, s = math.cos(a), math.sin(a)
        aussen, innen = 4.6 * auf + 0.9, 2.3 * auf + 0.3 * p["maul"]
        m.horn([ort(c * aussen, 7.4, 16.6 + s * aussen), ort(c * (aussen + innen) / 2, 9.6, 16.6 + s * (aussen + innen) / 2),
                ort(c * innen, 9.6, 16.6 + s * innen)], 0.85, 0.3, ZAHN)
    # Stiele mit roten Kugeln
    for s in (1, -1):
        w = p["stiele"]
        spitze = (s * (9.0 + 2.5 * w) + p["blick"], 5.0 - 11.0 * w, 36.0 - 9.0 * w)
        m.horn([ort(s * 4.2, 0.5, 22.5), ort(s * 5.0 + p["blick"] * 0.3, 2.0 - 3 * w, 30.0), ort(*spitze)], 2.0, 1.05, MANTEL)
        m.ell(ort(*spitze) + v(0, 0, 0.6), (2.1, 2.1, 2.1), KUGEL)
    fellmuster(m)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    """Raupenartig: erst streckt sich der Vorderleib, dann zieht das Ende nach"""
    feld = FELD / GROSS
    ganz = math.floor(weg + 1e-6)
    t = weg - ganz
    glatt = lambda x: (lambda c: c * c * (3 - 2 * c))(min(1, max(0, x)))
    vorn, hinten = ganz + glatt(t / 0.6), ganz + glatt((t - 0.35) / 0.65)
    return dict(vorn=vorn * feld, hinten=hinten * feld, flach=0.22 * (vorn - hinten), stiele=0.3 * (vorn - hinten), blick=2.0 * math.sin(weg * 4))


BAEUMT = dict(heben=0.8, vorn=-2, maul=1.0, stiele=0.5)
HOCH = dict(heben=1.15, vorn=-3, maul=1.0, stiele=0.8)
BEISST = dict(heben=-0.25, vorn=7, maul=1.0, stiele=1.0)
BOHRT = dict(heben=-0.45, vorn=8, maul=0.1, stiele=0.8)
ZIEHT = dict(vorn=-5, flach=0.35, maul=0.0, stiele=1.0)
PUMPT = dict(heben=0.35, vorn=-4, maul=0.0, stiele=0.6)
SPUCKT = dict(heben=0.15, vorn=3.5, maul=1.15, stiele=1.1)


def splitter():
    """Hornsplitter vor dem Maul"""
    m = koerper(SPUCKT)
    for x, z, y in ((-2.5, 19, 21), (1.5, 21, 25), (0.5, 16, 19)):
        m.horn([v(x, y, z), v(x * 1.2, y + 3, z), v(x * 1.4, y + 6, z)], 1.0, 0.3, ZAHN)
    return m


def zerlaufen(anteil):
    """Tot: der Leib sackt zusammen, die Stiele liegen am Boden"""
    m = koerper(dict(flach=0.25 + 0.65 * anteil, maul=0.6 + 0.4 * anteil, stiele=0.6 + 2.0 * anteil, seite=8 * anteil, vorn=2 * anteil))
    m.teile = [(v(q[0], q[1], max(q[2], 0.4)), a, mat) for q, a, mat in m.teile]
    for i in range(int(9 * anteil)):  # Schleimlache
        w = i * 0.7
        m.ell(v(11 * math.cos(w), -8 + 15 * math.sin(w), 0.2), (4.0, 4.5, 0.4), SAUM)
    return m


def sterben(i):
    """13 Bilder: Aufbaeumen, Schwanken, Zusammensacken"""
    if i < 5:
        return koerper([BAEUMT, HOCH, dict(HOCH, seite=12, blick=4), dict(HOCH, seite=-14, blick=-4), dict(BAEUMT, seite=8, stiele=1.0)][i])
    return zerlaufen([0.1, 0.35, 0.65, 0.55, 0.8, 0.92, 1.0, 1.0][i - 5])


FIGUR = Figur("morfu", "morfu_animationen.gif", STIL, koerper, gang,
              angriff=[misch({}, BAEUMT, 0.7), HOCH, BAEUMT, BEISST, BOHRT, misch({}, BOHRT, 0.35)],
              schuss=[PUMPT, dict(PUMPT, heben=0.6, flach=0.12), splitter, SPUCKT, misch({}, SPUCKT, 0.35)],
              parade=[misch({}, ZIEHT, 0.6), ZIEHT, dict(ZIEHT, flach=0.45), misch({}, ZIEHT, 0.4)],
              treffer=[misch({}, BAEUMT, 0.6), ZIEHT, BAEUMT, misch({}, ZIEHT, 0.4)],
              sterben=sterben, tod=13, marken_tod={7: 12}, felder=(1, 2), skript="morfu_grafik.py", sprite_id=24,
              portrait=({}, "sw", 1.0, -20, -39), blitz=dict(mat=BLITZ, radius=15, hoch=24, unten=3, mitte=-9), tafel=(148, 128, 86))


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
