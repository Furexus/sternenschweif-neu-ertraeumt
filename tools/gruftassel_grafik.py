"""Kampffigur Gruftassel (crypt_louse): eigene Grafik, kein Originalmaterial. Ein Feld, Bezugspunkt = dessen Mitte.

    python tools/gruftassel_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, gerollt, norm, skaliert, v

GROSS = 1.12
PANZER, KANTE, UNTEN, BEIN, AUGE, ZANGE, FUEHLER, FLECK, BLITZ = range(9)
STIL = Stil(116, 96, 58, 66, [
    {"farben": ["0c0c14", "1c1c2c", "303045", "49495d", "656579", "86869a", "b2b2c3"], "glanz": 0.45},
    {"farben": ["716d61", "a29e8a", "cbc7ae", "ebe7cf"], "gewicht": 1.3, "glanz": 0.25},
    {"farben": ["38242c", "5d3c45", "86595d", "aa7d79", "cba69a"], "gewicht": 1.1},
    {"farben": ["34202c", "614149", "8e6569", "b28e8a"], "gewicht": 1.7},
    {"farben": ["41a200", "9aeb20", "efffa2"], "gewicht": 4.0, "leuchtet": True},
    {"farben": ["280c08", "61200c", "9e4118", "d37d38"], "gewicht": 2.0, "glanz": 0.4},
    {"farben": ["594149", "8e6d6d", "c3a29a"], "gewicht": 2.4, "ohne_rand": True},
    {"farben": ["2c4110", "516d18", "829e28"], "gewicht": 1.3},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=1.0)

RINGE = 9
# beuge: Kruemmung des Leibs (Grad je Ring, positiv = Kopf nach unten, 34 = Kugel); heben: Neigung des Vorderleibs nach oben
GRUND = dict(weg=0.0, hoch=0.0, beuge=3.0, heben=0.0, drehen=0.0, lauf=0.0, zange=0.3, fuehler=0.0, neigen=0.0)
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose, liegend=0.0):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    W = drehung(p["neigen"], p["drehen"], 0)
    # Kette der Ringe vom Hinterende zum Kopf in der y-z-Ebene; `winkel` = Neigung des Rings
    abstand = 2.15
    mitte = (RINGE - 1) / 2
    winkel = [-(i - mitte) * p["beuge"] + (p["heben"] * max(0, (i - 3) / (RINGE - 4))) for i in range(RINGE)]
    ort = [v(0, 0, 0)]
    for i in range(1, RINGE):
        w = math.radians((winkel[i - 1] + winkel[i]) / 2)
        ort.append(ort[-1] + v(0, abstand * math.cos(w), abstand * math.sin(w)))
    schwer = sum(ort) / RINGE
    tief = min(o[2] - 1.9 * math.cos(math.radians(a)) for o, a in zip(ort, winkel))
    boden = v(0, p["weg"], p["hoch"] + 1.6 - tief)
    kugel = p["beuge"] > 20
    lage = []
    for i, (o, a) in enumerate(zip(ort, winkel)):
        breit = 6.2 * math.sin(math.pi * (i + 1.6) / (RINGE + 2.0)) ** 0.55
        hoch = 4.4 * math.sin(math.pi * (i + 1.8) / (RINGE + 2.4)) ** 0.6
        R = W @ drehung(-a, 0, 0)
        q = W @ (o - v(0, schwer[1], 0)) + boden
        lage.append((q, R, breit, hoch))
        # Rueckenplatte: gewoelbter Halbring, die helle Kante hinten
        for w in range(-84, 85, 7):
            x, z = breit * math.sin(math.radians(w)), hoch * math.cos(math.radians(w))
            tief_ = 1.0 if abs(w) < 70 else 1.15
            m.ell(q + R @ v(x, 0.2, z), (1.15, 1.75, tief_), PANZER, R)
            m.ell(q + R @ v(x * 1.02, -1.35, z * 1.03), (0.8, 0.55, 0.8), KANTE, R)
        m.ell(q + R @ v(0, 0, 0.0 if liegend else 0.8), (breit * 0.86, 1.5, 1.7), UNTEN, R)
        m.ell(q + R @ v(0, 0.1, hoch * 0.5), (breit * 0.8, 1.6, hoch * 0.52), PANZER, R)
        if i in (2, 4, 6):  # Moderflecken
            m.ell(q + R @ v((1.8, -2.4, 1.2)[i // 2 - 1], 0.5, hoch * 0.96), (1.2, 0.9, 0.7), FLECK, R)
        # Beine
        if 0 < i < RINGE - 1 and not kugel:
            for s in (1, -1):
                takt = p["lauf"] * 2 * math.pi + i * 1.25 + (0 if s > 0 else math.pi)
                vor, hebt = (1.3 * math.sin(takt), max(0, 1.3 * math.cos(takt))) if p["lauf"] else (0.0, 0.0)
                a0 = q + R @ v(s * breit * 0.6, 0, 0.4)
                if liegend:  # auf dem Ruecken: Beine nach oben gekruemmt
                    a1, a2 = q + R @ v(s * breit * 0.8, 0, -3.4), q + R @ v(s * breit * 0.25, 0.8, -5.6)
                else:
                    a1 = q + R @ v(s * (breit + 0.9), vor * 0.5, 0.9 + hebt)
                    a2 = q + R @ v(s * (breit + 1.9), vor, -1.5 + hebt)
                m.kegel(a0, a1, 0.7, 0.6, BEIN)
                m.kegel(a1, a2, 0.6, 0.38, BEIN)
    # Kopf mit Zangen, Augen und Fuehlern
    q, R, _, _ = lage[-1]
    if not kugel:
        def k(x, y, z):
            return q + R @ v(x, y, z)
        m.ell(k(0, 1.6, 1.0), (3.0, 1.9, 2.1), PANZER, R)
        m.ell(k(0, 2.7, 0.3), (1.8, 1.1, 1.2), UNTEN, R)
        z = p["zange"]
        for s in (1, -1):
            m.ell(k(s * 1.9, 2.7, 1.9), (0.8, 0.7, 0.75), AUGE, R)
            m.horn([k(s * 1.4, 2.8, -0.1), k(s * (2.6 + 1.8 * z), 4.6, -0.4), k(s * (0.5 + 1.7 * z), 6.6, -0.5)], 0.85, 0.35, ZANGE)
            f = p["fuehler"] * s
            m.horn([k(s * 1.4, 2.4, 2.4), k(s * 3.6, 5.0 + f, 6.0), k(s * 6.4, 7.2 + 1.6 * f, 3.6)], 0.5, 0.36, FUEHLER)
        for s in (1, -1):  # Schwanzgriffel
            q0, R0, _, _ = lage[0]
            m.horn([q0 + R0 @ v(s * 1.2, -1.2, 1.0), q0 + R0 @ v(s * 1.8, -2.8, 0.8), q0 + R0 @ v(s * 2.4, -4.2, 0.2)], 0.65, 0.35, BEIN)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    return dict(weg=weg * FELD / GROSS, lauf=weg * 1.5 if weg < gesamt else 0.0, hoch=0.0, beuge=3 + 1.2 * math.sin(weg * 6), fuehler=math.sin(weg * 7))


BAEUMT = dict(heben=62, beuge=2, zange=1.0, fuehler=1.0, weg=-1.5)
HOCH = dict(heben=86, beuge=0, zange=1.3, fuehler=-1.0, weg=-0.5)
SCHNAPPT = dict(heben=8, beuge=5, zange=0.0, weg=6.5, fuehler=-1.5)
ZERRT = dict(heben=26, beuge=3, zange=0.1, weg=4.0, drehen=16)
DUCKT = dict(beuge=11, zange=0.0, fuehler=-2.0, weg=-1.5)
KUGEL = dict(beuge=39, weg=-2.0, neigen=20)
ZUCKT = dict(heben=48, beuge=-3, zange=1.3, weg=-3.0, drehen=-14)


def sterben(i):
    """11 Bilder: Aufbaeumen, auf den Ruecken Rollen, Zappeln, Beine angezogen"""
    if i < 3:
        return koerper([misch({}, ZUCKT, 0.6), ZUCKT, dict(HOCH, drehen=12)][i])
    return gerollt(koerper(dict(beuge=[3, 4, 5, 6, 3, 7, 8, 8][i - 3], zange=0.8, fuehler=(-1) ** i), liegend=1.0), [50, 110, 170, 205, 185, 192, 188, 188][i - 3], 4)


FIGUR = Figur("crypt_louse", "gruftassel_animationen.gif", STIL, koerper, gang,
              angriff=[BAEUMT, HOCH, SCHNAPPT, ZERRT, misch({}, ZERRT, 0.4)],
              parade=[DUCKT, KUGEL, dict(KUGEL, weg=-3.5, neigen=-40), DUCKT],
              treffer=[misch({}, ZUCKT, 0.6), ZUCKT, KUGEL, DUCKT],
              sterben=sterben, tod=11, marken_tod={5: 12}, felder=(1, 1), skript="gruftassel_grafik.py", sprite_id=11,
              portrait=(dict(heben=30, zange=0.8), "s", 1.9, -16, -34), blitz=dict(mat=BLITZ, radius=12, hoch=13, unten=2, mitte=0),
              tafel=(124, 92, 60), mass=4)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
