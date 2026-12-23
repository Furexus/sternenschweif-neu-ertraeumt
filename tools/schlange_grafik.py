"""Kampffigur Haubenotter (hooded_viper): eigene Grafik, kein Originalmaterial. Belegt wie die Raubkatzen des Originals ihr Feld
und das dahinter; Bezugspunkt = Mitte des vorderen Felds.

    python tools/schlange_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import numpy as np

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, norm, skaliert, v

GROSS = 1.0
RUECKEN, BAND, BAUCH, AUGE, MAUL, ZAHN, ZUNGE, MAL, BLITZ = range(9)
STIL = Stil(128, 112, 64, 74, [
    {"farben": ["241408", "4d3010", "75511c", "9e752c", "c39a45", "dfbe69", "f3df9a"], "glanz": 0.35},
    {"farben": ["0c0808", "1c1410", "34241c", "513c2c", "715941"], "glanz": 0.35},
    {"farben": ["6d5530", "a28a55", "cbb679", "ebdba6", "fff7d3"], "zugabe": 0.26, "glanz": 0.1},
    {"farben": ["b21000", "f35100", "ffc351"], "gewicht": 3.6, "leuchtet": True},
    {"farben": ["510818", "922030", "cb4959"], "gewicht": 1.6},
    {"farben": ["e3dfd3", "ffffff"], "gewicht": 2.4, "ohne_rand": True},
    {"farben": ["921018", "db2828"], "gewicht": 3.2, "ohne_rand": True},
    {"farben": ["b2aa92", "e3dbc3", "fffff3"], "gewicht": 1.8, "zugabe": 0.1},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.8)

# hoch: Hoehe des aufgerichteten Halses; vor: wie weit der Kopf nach vorn geht; haube: 0-1; phase/welle: Schlaengeln am Boden
GRUND = dict(wurzel=0.0, hoch=23.5, vor=1.5, quer=0.0, haube=1.0, phase=0.0, welle=1.0, kopf_neigen=0.0, kopf_drehen=0.0, maul=0.0, zunge=1.0, ring=1.0)
misch = functools.partial(figur3d.misch, GRUND)


def kurve(p, n=130):
    """Mittellinie vom Schwanz bis zum Kopf und die Halbmesser"""
    boden = []
    for i in range(101):
        s = i / 100
        # am Boden schlaengelnd (ring 0) oder eingerollt (ring 1): zwei Windungen, die innere liegt auf der aeusseren
        breit = 5.0 * p["welle"] * math.sin(math.pi * min(1, s * 1.12)) ** 0.6
        lang = v(breit * math.sin(s * 4.1 * math.pi + p["phase"]), -24 + 21 * s, 0)
        w = 0.6 * math.pi + s * 4.4 * math.pi
        r = 8.4 - 4.6 * s ** 1.2
        rund = v(r * math.sin(w), -9.0 + r * math.cos(w), 5.4 * max(0, s - 0.42) ** 0.8)
        boden.append(lang + (rund - lang) * p["ring"] + v(0, p["wurzel"], 0))
    fuss = boden[-1]
    kopf = v(p["quer"], p["vor"] + p["wurzel"], p["hoch"])
    # Hals: S-Bogen, erst nach vorn, dann zurueck und hoch
    a, b = fuss + v(-1.2 * fuss[0], 6.0, 1.0), v(p["quer"] * 0.6, p["wurzel"] + p["vor"] - 1.0 - 0.7 * max(0, p["vor"] - 4), p["hoch"] * 0.5)
    hals = []
    for i in range(1, 41):
        t = i / 40
        hals.append((1 - t) ** 3 * fuss + 3 * t * (1 - t) ** 2 * a + 3 * t * t * (1 - t) * b + t ** 3 * kopf)
    return boden, hals


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    boden, hals = kurve(p)
    punkte = []
    for i, q in enumerate(boden):
        s = i / 100
        r = 0.5 + 2.0 * min(1, s / 0.6) ** 0.7
        punkte.append((q + v(0, 0, r * 0.92), r))
    zahl = len(punkte)
    for i, q in enumerate(hals):
        t = (i + 1) / 40
        r = 2.5 - 0.4 * t
        punkte.append((v(q[0], q[1], max(q[2], r * 0.92)), r))
    lauf = 0.0
    fein = []
    for (a, ra), (b, rb) in zip(punkte, punkte[1:]):
        for k in range(3):
            fein.append((a + (b - a) * k / 3, ra + (rb - ra) * k / 3))
    fein.append(punkte[-1])
    for i, (q, r) in enumerate(fein):
        n = fein[min(i + 1, len(fein) - 1)][0] - fein[max(i - 1, 0)][0]
        lauf += np.linalg.norm(n) / 2
        u = norm(n)
        band = (lauf % 5.0) < 1.5
        m.ell(q, (r, r, r), BAND if band else RUECKEN)
        # helle Bauchseite: unten bzw. am Hals vorn
        unten = norm(v(0, 0, -1) + u * u[2]) if abs(u[2]) < 0.95 else v(0, 1, 0)
        if u[2] > 0.25:
            unten = norm(v(0, 1, 0) - u * u[1])
        if i % 2 == 0:
            m.ell(q + unten * r * 0.45, (r * 0.78, r * 0.78, r * 0.78), BAUCH)
    # Haube: flacher Schild um den oberen Hals, hinten ein helles Augenmal
    breit = p["haube"]
    ende = len(fein) - 1
    for i in range(54):
        j = ende - 3 - i
        q, r = fein[j]
        u = norm(fein[min(j + 2, ende)][0] - fein[j - 2][0])
        seite = norm(np.cross(u, v(0, 1, 0.01))) if abs(u[1]) < 0.96 else v(1, 0, 0)
        if seite[0] < 0:
            seite = -seite
        ruecken = norm(np.cross(seite, u))
        if ruecken[1] > 0 and u[2] > 0.3:
            ruecken = -ruecken
        w = math.sin(math.pi * min(1, (i + 4) / 56)) ** 0.75 * 7.0 * breit
        if w < r * 0.8:
            continue
        S = np.stack([seite, ruecken, u], axis=1)
        m.ell(q + ruecken * 0.7, (w + 0.5, 1.0, 1.2), BAND if i % 14 > 10 else RUECKEN, S)
        m.ell(q - ruecken * 0.5, (w, 1.1, 1.2), BAND if i % 14 > 11 else BAUCH, S)
        if 17 <= i <= 31:
            rund = math.sqrt(max(0, 1 - ((i - 24) / 7.5) ** 2)) * 3.6 * breit
            m.ell(q + ruecken * 1.3, (rund, 0.9, 1.0), MAL if abs(i - 24) > 3 else BAND, S)
            if abs(i - 24) <= 3:
                for s in (1, -1):
                    m.ell(q + ruecken * 1.35 + seite * s * rund * 0.72, (rund * 0.36, 0.9, 1.0), MAL, S)
    # Kopf
    q = punkte[-1][0]
    K = drehung(p["kopf_neigen"], p["kopf_drehen"], 0)

    def k(x, y, z):
        return q + K @ v(x, y, z)
    auf = p["maul"]
    m.ell(k(0, 0.8, 1.6), (2.8, 3.4, 2.0), RUECKEN, K)
    m.ell(k(0, 3.6, 1.4), (2.0, 2.8, 1.5), RUECKEN, K)
    m.ell(k(0, 0.6, 3.0), (1.5, 2.6, 0.8), BAND, K)
    m.ell(k(0, 3.0, 0.2 - 0.6 * auf), (1.7, 2.9, 0.5 + 1.2 * auf), MAUL, K)
    m.kegel(k(0, 0.6, -0.2 - 0.3 * auf), k(0, 4.6 - 0.8 * auf, -0.4 - 2.8 * auf), 1.9, 1.1, BAUCH)
    for s in (1, -1):
        m.ell(k(s * 2.2, 2.4, 2.1), (0.75, 0.9, 0.75), AUGE, K)
        if auf > 0.4:
            m.kegel(k(s * 1.0, 5.2, 0.6), k(s * 0.9, 5.0, -1.0 - 0.9 * auf), 0.45, 0.25, ZAHN)
    if p["zunge"] > 0.1:
        l = 3.4 * p["zunge"]
        a = k(0, 5.6, 0.2 - 0.8 * auf)
        b = k(0, 5.6 + l, -0.6 - 0.8 * auf)
        m.kegel(a, b, 0.42, 0.38, ZUNGE)
        for s in (1, -1):
            m.kegel(b, k(s * 1.2, 7.0 + l, -0.2 - 0.8 * auf), 0.36, 0.3, ZUNGE)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    feld = FELD / GROSS
    return dict(wurzel=weg * feld, hoch=14.5 + 1.2 * math.sin(weg * 6), vor=5.5, quer=1.6 * math.sin(weg * 2 * math.pi), haube=0.55, phase=-weg * 2 * math.pi, zunge=weg % 1,
                welle=1.1, ring=0.0)


HOCH = dict(hoch=28.0, vor=-1.5, haube=1.15, maul=0.3, kopf_neigen=6, zunge=1.2)
ZURUECK = dict(hoch=23.0, vor=-6.0, haube=1.1, maul=0.9, kopf_neigen=-4, zunge=0.0)
STOESST = dict(hoch=11.5, vor=17.0, haube=0.75, maul=1.4, kopf_neigen=8, zunge=0.0, welle=0.7)
BEISST = dict(hoch=8.5, vor=19.5, haube=0.7, maul=0.4, kopf_neigen=26, zunge=0.0, welle=0.65)
WEICHT = dict(hoch=15.0, vor=-8.0, quer=6.0, haube=0.8, kopf_neigen=-4, kopf_drehen=-16, maul=0.5)
DUCKT = dict(hoch=8.0, vor=1.0, quer=-5.0, haube=0.5, kopf_drehen=14, maul=0.2)
ZUCKT = dict(hoch=23.0, vor=-6.0, quer=-5.0, haube=0.9, maul=1.3, kopf_neigen=-34, kopf_drehen=24)
LIEGT = dict(hoch=2.2, vor=13.0, quer=5.0, haube=0.35, maul=0.7, kopf_neigen=4, kopf_drehen=-26, zunge=1.4, welle=1.25, ring=0.0)


def sterben(i):
    """11 Bilder: Aufbaeumen, Winden, Zusammensinken; tot liegt sie lang, die Haube faellt zusammen"""
    folge = [misch({}, ZUCKT, 0.6), ZUCKT, dict(ZUCKT, quer=6.0, kopf_drehen=-28, phase=1.2), dict(ZUCKT, hoch=17, quer=-7, phase=2.2)]
    if i < 4:
        return koerper(folge[i])
    t = [0.35, 0.7, 1.05, 0.96, 1.0, 1.0, 1.0][i - 4]
    return koerper(dict(misch(folge[3], LIEGT, t), phase=2.2 + 0.8 * min(1, (i - 4) / 4)))


FIGUR = Figur("hooded_viper", "haubenotter_animationen.gif", STIL, koerper, gang,
              angriff=[HOCH, ZURUECK, STOESST, BEISST, misch({}, STOESST, 0.35)],
              parade=[misch({}, WEICHT, 0.6), WEICHT, DUCKT, misch({}, DUCKT, 0.4)],
              treffer=[misch({}, ZUCKT, 0.6), ZUCKT, WEICHT, misch({}, WEICHT, 0.4)],
              sterben=sterben, tod=11, marken_tod={6: 12}, felder=(1, 2), skript="schlange_grafik.py", sprite_id=25,
              portrait=(dict(maul=1.0, zunge=1.0, kopf_neigen=14), "s", 1.7, -16, -52), blitz=dict(mat=BLITZ, radius=12, hoch=22, unten=3, mitte=-6), tafel=(140, 112, 76))


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
