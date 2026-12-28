"""Eigene Kulissen im Freien: Stadtmauer, Palisade, Zaun, Beet, Felsen, Misthaufen, Brunnen, Brücke, Wassergitter, Netzbojen,
Marktzelt, Wegweiser, die Berge um Finsterkoppen sowie Stege, Erdhügel und Ruinenmauern im Sumpf.

Bausteine und Maler wie in haeuser_grafik.py; aufgerufen wird alles von dort:

    python tools/haeuser_grafik.py stadtmauer_a brunnen_a

Der Boden gehört nicht zu den Modellen (tools/boden_grafik.py). Stadtmauer und Palisade sind Stücke für eine Feldkante (vorn, -z);
die Häuserschau setzt sie an die Kanten, die man sieht.
"""
from __future__ import annotations

import numpy as np

from haeuser_grafik import (G, RB, ROT, Seite, Wand, _fass, _flecken, _korn, _rohr, _saeule, _strecke, aepfel, auslage, balken_rot, bretter_senk, efeu,
    einfarbig, eisen, feldmauer, findling, gold, gras, holz, holz_hell, mauerfoto, sack, stirnholz, ziegel_ruhig)
from haeuser_stadt import RUND, _bank, tormauer
from haus3d import BODEN, DICHTE, Haus, einfaerben, foto, helligkeit

NATUR = "../natur_texturen/"
mauer_lang = mauerfoto("quadermauer", 172, (84, 73, 54), 1.05)    # ein Bild je Feld: läuft von Feld zu Feld weiter
M = (mauer_lang, "tormauer")
F = (findling, "findling")
W = (balken_rot, RB)
pfahl = holz((40, 19, 12), (150, 84, 56), (74, 56, 32), 0.80, 0.10, 0.20)


def _dreieck(h: Haus, p, q, r, zu, maler, rampe, **mehr):
    """Dreieck mit der Spitze p"""
    p, q, r = (np.array(e, float) for e in (p, q, r))
    halb = (r - q) / 2
    h.aussen([p - halb, p + halb, r, q], zu, maler, rampe, umriss=[(0.5, 0), (1, 1), (0, 1)], **mehr)


# ---- Fels

def felsfoto(name, breite, mittel, kontrast, moos=0.0):
    """Fels aus einer Fotovorlage, nach dem Weltort auf die Achse gelegt, zu der die Fläche am ehesten zeigt"""
    def malen(f, orte, rng):
        bild = foto(NATUR + name, breite)
        achse = int(np.abs(f.normale).argmax())
        u, v = {0: (orte[..., 2], -orte[..., 1]), 1: (orte[..., 0], orte[..., 2]), 2: (orte[..., 0], -orte[..., 1])}[achse]
        n = bild.shape[0]
        wert = helligkeit(bild)[np.floor(v * DICHTE).astype(int) % n, np.floor(u * DICHTE).astype(int) % n]
        grob = _flecken(orte * 0.22)
        farbe = np.array(mittel, float) * (1 + kontrast * wert + 0.10 * grob)[..., None]
        if moos:
            gruen = np.clip(moos * (0.35 + 0.9 * f.normale[1]) + 0.35 * _flecken(orte * 0.5) - 0.12 * wert - 0.12, 0, 0.8)[..., None]
            farbe = farbe * (1 - gruen) + np.array([78, 88, 40]) * (1 + 0.22 * wert)[..., None] * gruen
        nass = np.clip((-48 - orte[..., 1] + 4 * grob) / 14, 0, 1)[..., None] * 0.4
        return farbe * (1 - nass) + np.array([48, 42, 30]) * nass
    return malen


grauer_fels = felsfoto("findling", 90, (112, 108, 98), 0.22, 0.5)
felswand = felsfoto("fels", 344, (70, 64, 52), 0.42)


def _brocken(h: Haus, mitte, r, saat, fein=False, maler=grauer_fels):
    """Felsblock: verbeulter Zwanzigflächner, unter dem Boden abgeschnitten"""
    rng = np.random.default_rng(saat)
    g = (1 + 5 ** 0.5) / 2
    ecken = [np.array(e, float) / np.hypot(1, g) for a in (-1, 1) for b in (-g, g) for e in ((0, a, b), (a, b, 0), (b, 0, a))]
    flaechen = [(i, j, k) for i in range(12) for j in range(i + 1, 12) for k in range(j + 1, 12)
        if all(np.linalg.norm(ecken[p] - ecken[q]) < 1.1 for p, q in ((i, j), (j, k), (i, k)))]
    if fein:
        neu, mitten = [], {}
        def zwischen(i, j):
            s = (min(i, j), max(i, j))
            if s not in mitten:
                e = ecken[i] + ecken[j]
                mitten[s] = len(ecken)
                ecken.append(e / np.linalg.norm(e))
            return mitten[s]
        for i, j, k in flaechen:
            a, b, c = zwischen(i, j), zwischen(j, k), zwischen(i, k)
            neu += [(i, a, c), (a, j, b), (c, b, k), (a, b, c)]
        flaechen = neu
    dreh = rng.random() * 6
    c, s = np.cos(dreh), np.sin(dreh)
    orte = []
    for e in ecken:
        e = np.array([e[0] * c - e[2] * s, e[1], e[0] * s + e[2] * c]) * rng.uniform(0.80, 1.14)
        o = np.array(mitte, float) + e * np.array(r, float)
        o[1] = max(o[1], BODEN)
        orte.append(o)
    for i, j, k in flaechen:
        a, b, d = orte[i], orte[j], orte[k]
        n = np.cross(b - a, d - a)
        if np.linalg.norm(n) < 1 or max(a[1], b[1], d[1]) <= BODEN + 0.1:
            continue
        hoch = sorted((a, b, d), key=lambda p: -p[1])
        _dreieck(h, hoch[0], hoch[1], hoch[2], (a + b + d) / 3 - np.array(mitte, float), maler, "fels", schatten=0.9)


def _grasbueschel(h: Haus, orte, hoch=11.0, breit=16.0):
    for x, z in orte:
        for a in (0.4, 0.4 + np.pi / 2):
            d = np.array([np.cos(a), 0, np.sin(a)]) * breit / 2
            for s in (-1, 1):
                p, q = np.array([x, BODEN, z]) - d * s, np.array([x, BODEN, z]) + d * s
                h.flaeche(p + (0, hoch, 0), q + (0, hoch, 0), q, p, gras, "laub", schnitt=True, schatten=0.2)


def fels_a() -> Haus:
    """Felsgruppe: ein großer bemooster Block, kleinere davor"""
    h = Haus("fels_a", 201)
    _brocken(h, (6, -46, 8), (58, 46, 50), 4, True)
    _brocken(h, (-46, -52, -34), (30, 24, 26), 5)
    _brocken(h, (52, -54, -42), (22, 17, 20), 6)
    _brocken(h, (-58, -56, 36), (18, 12, 20), 7)
    _brocken(h, (6, -57, -62), (12, 8, 10), 8)
    _grasbueschel(h, ((-20, -56), (34, -58), (-70, -8), (72, 0), (-34, 60), (40, 64)))
    return h


def fels_b() -> Haus:
    """Zwei aneinandergelehnte Blöcke"""
    h = Haus("fels_b", 202)
    _brocken(h, (-28, -44, 10), (42, 50, 46), 14, True)
    _brocken(h, (36, -48, -4), (40, 34, 42), 15, True)
    _brocken(h, (4, -55, -54), (24, 16, 18), 16)
    _brocken(h, (66, -57, 46), (14, 9, 14), 17)
    _grasbueschel(h, ((-54, -46), (36, -62), (-76, 20), (78, -20), (10, 66)))
    return h


def _wand_aus_fels(name, saat, punkte, normale):
    """Felswand zwischen zwei Punkten (x, z) bis in 450 Höhe; die Ränder liegen auf der Geraden, damit Nachbarn anschließen"""
    h = Haus(name, saat)
    _felsgitter(h, saat, punkte, normale, (BODEN, -22, 20, 66, 118, 176, 240, 306, 376, 450))
    _felsgitter(h, saat + 1, punkte[::-1], (-normale[0], -normale[1]), (BODEN, -22, 20, 66, 118, 176, 240, 306, 376, 450))   # Rückseite
    return h


def _felsgitter(h: Haus, saat, punkte, normale, hoehen):
    """Zerklüftete Felsfläche über der Strecke `punkte`, von der ersten bis zur letzten der `hoehen`"""
    rng = np.random.default_rng(saat)
    a, b = np.array([punkte[0][0], 0, punkte[0][1]], float), np.array([punkte[1][0], 0, punkte[1][1]], float)
    n = np.array([normale[0], 0, normale[1]], float) / np.hypot(*normale)
    spalten = max(5, round(np.linalg.norm(b - a) / 34))
    tief = np.zeros((len(hoehen), spalten + 1))
    for i, y in enumerate(hoehen):
        for k in range(1, spalten):                       # senkrechte Pfeiler mit Absätzen, unten vorgeschoben
            pfeiler = [0, 13, 4, 15, 6, 12, 3, 14, 5, 0][(k + saat) % 10]
            tief[i, k] = max(0, pfeiler + rng.uniform(-3, 6) + (10 - i * 4 if i < 3 and hoehen[0] == BODEN else 0))
    versatz = rng.uniform(-6, 6, (len(hoehen), spalten + 1))
    versatz[:, 0] = versatz[:, -1] = 0
    p = lambda i, k: a + (b - a) * (k / spalten) + n * tief[i, k] + np.array([0, hoehen[i], 0]) + (b - a) / np.linalg.norm(b - a) * versatz[i, k]
    for i in range(len(hoehen) - 1):
        for k in range(spalten):
            unten0, unten1, oben0, oben1 = p(i, k), p(i, k + 1), p(i + 1, k), p(i + 1, k + 1)
            for d in ((oben0, unten0, unten1), (unten1, oben0, oben1)) if (i + k) % 2 else ((oben1, unten0, unten1), (unten0, oben0, oben1)):
                _dreieck(h, d[0], d[1], d[2], n, felswand, "felswand", schatten=0.8)


def berg_a() -> Haus:
    return _wand_aus_fels("berg_a", 211, ((86, -86), (-86, -86)), (0, -1))


def berg_b() -> Haus:
    return _wand_aus_fels("berg_b", 214, ((86, -86), (-86, -86)), (0, -1))


def berg_ecke() -> Haus:
    """Schräg über das Feld"""
    return _wand_aus_fels("berg_ecke", 217, ((86, 86), (-86, -86)), (1, -1))


# ---- Mauer und Palisade

def _mauerstueck(name, saat) -> tuple[Haus, Seite]:
    """Mauer einer Feldkante: Sockel, Wand, Kragsteine, Zinnen mit Decksteinen"""
    h = Haus(name, saat)
    s = Seite(h, "n", 86)
    rng = np.random.default_rng(saat)
    s.flaeche(-86, 86, -48, 78, *M)
    s.kasten(-86, 86, BODEN, -50, 0, 4, *M, ohne="ulr")
    s.haus.flaeche(s.ort(-86, -48, 0), s.ort(86, -48, 0), s.ort(86, -50, 4), s.ort(-86, -50, 4), *F)
    s.kasten(-86, 86, 72, 78, 0, 4, *F, ohne="lr")
    for k in range(8):                                    # Kragsteine
        m = -75.25 + k * 21.5
        s.kasten(m - 3.4, m + 3.4, 65, 72, 0, 3.2, *F, ohne="o")
    s.flaeche(-86, 86, 78, 82, *M, aus=2)
    s.haus.flaeche(s.ort(86, 82, -11), s.ort(-86, 82, -11), s.ort(-86, 70, -11), s.ort(86, 70, -11), *M)
    s.haus.flaeche(s.ort(-86, 82, -11), s.ort(86, 82, -11), s.ort(86, 82, 2), s.ort(-86, 82, 2), *F)
    for k in range(4):
        m, halb, hoch = -64.5 + k * 43, 12.5, float(rng.uniform(95.5, 98))
        s.kasten(m - halb, m + halb, 82, hoch, -11, 2, *M, ohne="uo")
        s.haus.flaeche(s.ort(m + halb, hoch, -11), s.ort(m - halb, hoch, -11), s.ort(m - halb, 82, -11), s.ort(m + halb, 82, -11), *M)
        s.kasten(m - halb - 1.2, m + halb + 1.2, hoch, hoch + 3, -12, 3.2, *F, ohne="")
    return h, s


def stadtmauer_a() -> Haus:
    """Schlichtes Stück, unten etwas Gras"""
    h, s = _mauerstueck("stadtmauer_a", 221)
    s.flaeche(-60, -30, BODEN, -48, gras, "laub", aus=4.6, schnitt=True, schatten=0.2)
    s.flaeche(24, 70, BODEN, -50, gras, "laub", aus=4.6, schnitt=True, schatten=0.2)
    return h


def stadtmauer_b() -> Haus:
    """Mit zwei Schießscharten"""
    h, s = _mauerstueck("stadtmauer_b", 222)
    for m in (-43, 43):
        s.flaeche(m - 1.8, m + 1.8, 14, 46, einfarbig((14, 12, 10)), "tormauer", aus=0.5)
        for k in range(4):
            for v in (-1, 1):
                a = m + v * 1.8
                s.kasten(min(a, a + v * (5 + k % 2 * 3)), max(a, a + v * (5 + k % 2 * 3)), 14 + k * 8 + 0.2, 14 + k * 8 + 7.8, 0, 1.6, *F, ohne="")
        s.kasten(m - 9, m + 9, 46, 53, 0, 2.2, *F, ohne="")
        s.kasten(m - 9, m + 9, 10, 14, 0, 2.6, *F, ohne="")
    return h


def stadtmauer_c() -> Haus:
    """Mit Strebepfeiler und Efeu"""
    h, s = _mauerstueck("stadtmauer_c", 223)
    s.kasten(-11, 11, BODEN, 20, 0, 13, *M, ohne="uo")
    h.flaeche(s.ort(-12, 38, 0), s.ort(12, 38, 0), s.ort(12, 20, 14.4), s.ort(-12, 20, 14.4), *F)
    for v in (-1, 1):
        _dreieck(h, s.ort(v * 11, 38, 0), s.ort(v * 11, 20, 0), s.ort(v * 11, 20, 13), (-v, 0, 0), *M)
    s.flaeche(26, 74, BODEN, 34, efeu, "laub", aus=1.0, schnitt=True, schatten=0.3)
    return h


def _palisade(name, saat) -> Haus:
    """Angespitzte Pfähle an der Feldkante, innen eine Querstange mit Stricken"""
    h = Haus(name, saat)
    rng = np.random.default_rng(saat)
    n = 13
    for k in range(n):
        x = -86 + (k + 0.5) * 172 / n + float(rng.uniform(-0.6, 0.6))
        r, y = 7.9, float(rng.uniform(25, 34))
        z, neig = -86 + float(rng.uniform(-1, 1)), float(rng.uniform(-1.4, 1.4))
        _rohr(h, (((x, BODEN + 0.3, z), r), ((x + neig, y, z), r * 0.94), ((x + neig * 1.1, y + 11, z), 0.4)), pfahl, RB, 6)
    for y in (-34.0, 6.0):
        _rohr(h, (((-86, y, -77.2), 2.6), ((86, y, -77.2), 2.6)), pfahl, RB, 5)
    return h


def palisade_a() -> Haus:
    return _palisade("palisade_a", 231)


def palisade_b() -> Haus:
    return _palisade("palisade_b", 232)


def palisade_c() -> Haus:
    return _palisade("palisade_c", 233)


# ---- Garten

def kohl(f, orte, rng):
    """Kohlblätter: helle Rippen auf blaugrün"""
    y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
    u, v = x / f.b * 2 - 1, y / f.h
    farbe = einfaerben(0.45 + 0.35 * (1 - v) + 0.2 * np.cos(u * 3) + 0.1 * rng.random((f.h, f.b)), (30, 46, 22), (128, 152, 86))
    farbe[np.abs(u) < 0.10] = (150, 164, 108)
    farbe[np.abs(np.abs(u) - v * 0.8) < 0.07] = (122, 144, 84)
    return farbe


def beeterde(f, orte, rng):
    farbe = einfaerben(0.42 + 0.16 * _korn(f, rng) + 0.12 * _flecken(orte * 1.4), (32, 16, 11), (118, 74, 52))
    return farbe


def _kohlkopf(h: Haus, x, z, y, r):
    for k in range(5):                                    # äußere Blätter
        a = k * 2 * np.pi / 5 + x
        d, q = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
        m = np.array([x, y, z])
        h.aussen([m + d * r * 1.7 + q * r * 0.7 + (0, r * 0.9, 0), m + d * r * 1.7 - q * r * 0.7 + (0, r * 0.9, 0), m - q * r * 0.5, m + q * r * 0.5], (0, 1, 0), kohl, "kohl", schatten=0.5)
    _saeule(h, x, z, ((y, r * 0.7), (y + r * 0.6, r), (y + r * 1.3, r * 0.75), (y + r * 1.6, 0.2)), maler=kohl, rampe="kohl", seiten=6)


def _beete(h: Haus, von, bis, rng, reihen, blumig=()):
    """Aufgehäufelte Reihen längs z, abwechselnd Kohl und Lauch oder Kräuter"""
    for nr, x in enumerate(reihen):
        for s in (-1, 1):
            h.aussen([(x + s * 1.5, BODEN + 6, von), (x + s * 1.5, BODEN + 6, bis), (x + s * 11, BODEN + 0.2, bis), (x + s * 11, BODEN + 0.2, von)], (s, 1, 0), beeterde, "beet")
        h.aussen([(x - 1.5, BODEN + 6, von), (x + 1.5, BODEN + 6, von), (x + 1.5, BODEN + 6, bis), (x - 1.5, BODEN + 6, bis)], (0, 1, 0), beeterde, "beet")
        h.aussen([(x - 1.5, BODEN + 6, von), (x + 1.5, BODEN + 6, von), (x + 11, BODEN + 0.2, von), (x - 11, BODEN + 0.2, von)], (0, 0, -1), beeterde, "beet", umriss=[(0.43, 0), (0.57, 0), (1, 1), (0, 1)])
        if nr % 2 == 0:
            for z in np.arange(von + 10, bis - 4, 21):
                _kohlkopf(h, x + rng.uniform(-1, 1), z + rng.uniform(-2, 2), BODEN + 5, rng.uniform(5.0, 6.6))
        else:
            _grasbueschel(h, [(x, z) for z in np.arange(von + 8, bis - 2, 13)], 17.0, 13.0)


def zaun_a() -> Haus:
    """Gemüsegarten hinter Staketenzaun: links, hinten und rechts eingezäunt"""
    h = Haus("zaun_a", 241)
    rng = np.random.default_rng(3)
    _beete(h, -66, 72, rng, (-57, -19, 19, 57))
    for richtung in "sow":
        s = Seite(h, richtung, 84)
        for y in (-48, -25):
            s.kasten(-86, 86, y, y + 5, -1.8, 0, *W, ohne="")
            h.flaeche(s.ort(86, y + 5, -1.8), s.ort(-86, y + 5, -1.8), s.ort(-86, y, -1.8), s.ort(86, y, -1.8), *W)
        for k in range(9):
            m, hoch = -76.4 + k * 19.1, float(rng.uniform(-15, -12))
            s.kasten(m - 4.4, m + 4.4, BODEN + 0.5, hoch, 0, 1.8, *W, ohne="uo")
            h.flaeche(s.ort(m + 4.4, hoch, 0), s.ort(m - 4.4, hoch, 0), s.ort(m - 4.4, BODEN + 0.5, 0), s.ort(m + 4.4, BODEN + 0.5, 0), *W)
            for aus in (0, 1.8):                          # Spitze
                _dreieck(h, s.ort(m, hoch + 5, aus), s.ort(m - 4.4, hoch, aus), s.ort(m + 4.4, hoch, aus), np.array(s.ort(0, 0, aus * 2 - 1.8)) - s.ort(0, 0, 0), *W)
            for v in (-1, 1):
                h.aussen([s.ort(m, hoch + 5, 0), s.ort(m, hoch + 5, 1.8), s.ort(m + v * 4.4, hoch, 1.8), s.ort(m + v * 4.4, hoch, 0)], np.array(s.ort(v, 0.9)) - s.ort(0, 0), *W)
    return h


def beet_a() -> Haus:
    """Garten mit niedriger Feldsteinmauer auf drei Seiten"""
    h = Haus("beet_a", 242)
    rng = np.random.default_rng(5)
    _beete(h, -72, 58, rng, (-42, -14, 14, 42))
    stein = (feldmauer, "findling")
    for x0, x1, z0, z1 in ((-85, -68, -86, 86), (68, 85, -86, 86), (-68, 68, 69, 86)):
        h.quader((x0, BODEN, z0), (x1, -34, z1), *stein, ohne="tu")
        laengs = z1 - z0 > 50
        von, bis = (z0, z1) if laengs else (x0, x1)
        t = von
        while t < bis - 3:                                # Decksteine, ungleich lang
            e = min(bis, t + float(rng.uniform(15, 25)))
            e = bis if bis - e < 9 else e
            hoch = -34 + float(rng.uniform(3.6, 5.6))
            if laengs:
                h.quader((x0 - 1, -34, t + 0.4), (x1 + 1, hoch, e - 0.4), *F, ohne="u")
            else:
                h.quader((t + 0.4, -34, z0 - 1), (e - 0.4, hoch, z1 + 1), *F, ohne="u")
            t = e
    return h


def mist(f, orte, rng):
    """Mist mit Strohhalmen"""
    h, b = f.h, f.b
    farbe = einfaerben(0.36 + 0.14 * rng.random((h, b)) + 0.10 * _flecken(orte * 1.5), (32, 16, 10), (120, 72, 44))
    yy, xx = np.mgrid[0:h, 0:b] + 0.5
    for _ in range(max(3, h * b // 60)):
        x, y, w, l = rng.uniform(0, b), rng.uniform(0, h), rng.random() * np.pi, rng.uniform(4, 11)
        da = _strecke(xx, yy, x, y, x + np.cos(w) * l, y + np.sin(w) * l) < 0.62
        farbe[da] = np.array([(150, 108, 58), (116, 74, 42), (176, 134, 76), (90, 52, 30)][rng.integers(4)], float)
    return farbe


def _huegel(h: Haus, mx, mz, stufen, maler, rampe, rng, seiten=11):
    """Unregelmäßiger Haufen aus Ringen (Höhe, Halbmesser)"""
    beule = [rng.uniform(0.86, 1.12) for _ in range(seiten)]
    ringe = [[np.array([mx + r * beule[k] * np.sin(a), y + rng.uniform(-1.5, 1.5) * (i > 0), mz - r * beule[k] * np.cos(a)]) for k, a in enumerate(np.arange(seiten) * 2 * np.pi / seiten)]
        for i, (y, r) in enumerate(stufen)]
    for unten, oben in zip(ringe, ringe[1:]):
        for k in range(seiten):
            e = [oben[k], oben[(k + 1) % seiten], unten[(k + 1) % seiten], unten[k]]
            m = np.mean(e, 0)
            h.aussen(e, (m[0] - mx, 14, m[2] - mz), maler, rampe)


def mist_a() -> Haus:
    """Misthaufen in einer niedrigen Steineinfassung, darin die Mistgabel"""
    h = Haus("mist_a", 243)
    rng = np.random.default_rng(6)
    for x0, x1, z0, z1 in ((-66, -54, -66, 66), (54, 66, -66, 66), (-54, 54, 54, 66), (-54, -14, -66, -54), (30, 54, -66, -54)):
        h.quader((x0, BODEN, z0), (x1, -36, z1), feldmauer, "findling", ohne="tu")
        h.quader((x0 - 1.2, -36, z0 - 1.2), (x1 + 1.2, -32, z1 + 1.2), *F, ohne="u")
    _huegel(h, 0, 2, ((BODEN, 54), (-44, 52), (-28, 44), (-14, 31), (-5, 15), (-2, 0.4)), mist, "mist", rng)
    _huegel(h, 6, -58, ((BODEN, 19), (-52, 14), (-47, 0.4)), mist, "mist", rng, 8)
    stiel = holz_hell, "stirn"
    _rohr(h, (((-20, -26, -24), 1.2), ((-34, 38, -36), 1.1)), *stiel, 5)
    _rohr(h, (((-37.5, 37, -34), 1.1), ((-30.5, 39.4, -38), 1.1)), *stiel, 5)
    for v in (-1, 0, 1):
        _rohr(h, (((-20 + v * 0.6, -24, -24), 0.8), ((-19 + v * 5, -29, -23 + v), 0.8), ((-16 + v * 5.4, -42, -20 + v), 0.3)), eisen, "eisen", 4)
    _fass(h, 78, -74, 9, 24)
    return h


# ---- Brunnen, Brücke, Wasser

def brunnenwasser(f, orte, rng):
    y = _flecken(orte * 0.8)
    farbe = einfaerben(0.35 + 0.22 * y, (20, 30, 48), (74, 100, 142))
    farbe[np.abs(y - 0.35) < 0.05] = (104, 132, 172)
    return farbe


def brunnen_a() -> Haus:
    """Ziehbrunnen: achteckiger Steinkranz, Winde mit Seil und Eimer unter einem kleinen Ziegeldach"""
    h = Haus("brunnen_a", 251)
    r, innen, oben = 52.0, 40.0, -24.0
    halb, halb_i = r * np.tan(np.pi / 8), innen * np.tan(np.pi / 8)
    for k in range(8):
        s = Wand(h, (0, 0), k * 45, r)
        s.flaeche(-halb, halb, BODEN, oben, feldmauer, "findling")
        i = Wand(h, (0, 0), k * 45, innen)
        h.flaeche(i.ort(halb_i, oben), i.ort(-halb_i, oben), i.ort(-halb_i, -44), i.ort(halb_i, -44), feldmauer, "findling")
        breit = halb + 1.4                                # Deckplatten
        o0, o1 = s.ort(-breit, oben + 5, 3), s.ort(breit, oben + 5, 3)
        u0, u1 = s.ort(-breit, oben, 3), s.ort(breit, oben, 3)
        i0, i1 = i.ort(-halb_i, oben + 5, -1), i.ort(halb_i, oben + 5, -1)
        h.flaeche(o0, o1, u1, u0, *F)
        h.aussen([i0, i1, o1, o0], (0, 1, 0), *F)
        h.flaeche(i1, i0, i.ort(-halb_i, oben, -1), i.ort(halb_i, oben, -1), *F)
        s.kasten(-halb - 6, halb + 6, BODEN, -57, 0, 13, *F, ohne="u")
    achteck = [(0.5 + 0.5 * np.cos(a) / np.cos(np.pi / 8), 0.5 + 0.5 * np.sin(a) / np.cos(np.pi / 8)) for a in np.pi / 8 + np.arange(8) * np.pi / 4]
    h.aussen([(-innen, -42, -innen), (innen, -42, -innen), (innen, -42, innen), (-innen, -42, innen)], (0, 1, 0), brunnenwasser, "brunnen", umriss=achteck, schatten=0.5)
    for v in (-1, 1):                                     # Pfosten mit Streben
        h.quader((v * 46 - 4, oben + 5, -4), (v * 46 + 4, 30, 4), *W, ohne="u")
        for q in (-1, 1):
            _rohr(h, (((v * 46, 8, 0), 2.2), ((v * 46, 28, q * 19), 2.2)), *W, 4)
        h.quader((v * 46 - 3, 27, -24), (v * 46 + 3, 32, 24), *W, ohne="")
    _rohr(h, (((-58, 6, 0), 2.0), ((58, 6, 0), 2.0)), eisen, "eisen", 6)
    _rohr(h, (((-24, 6, 0), 0.5), ((-24, 6, 0.01), 6.6), ((24, 6, 0.01), 6.6), ((24, 6, 0), 0.5)), holz_hell, "stirn", 8)
    _rohr(h, (((58, 6, 0), 1.6), ((58.1, -10, 0), 1.6)), eisen, "eisen", 5)
    _rohr(h, (((58, -10, 0), 1.6), ((70, -10, 0), 1.6)), holz_hell, "stirn", 5)
    seil = einfarbig((150, 118, 76))
    for k in range(6):
        x = -14 + k * 5.0
        _rohr(h, (((x, 6, 0), 7.4), ((x + 2.6, 6, 0.01), 7.4)), seil, "stirn", 8)
    _rohr(h, (((12, 2, -7), 0.8), ((12, -13, -7), 0.8)), seil, "stirn", 4)
    _saeule(h, 12, -7, ((-31, 6.4), (-19, 8.0)), maler=balken_rot, rampe=RB, seiten=8)
    _saeule(h, 12, -7, ((-29, 6.9), (-27, 7.1)), maler=eisen, rampe="eisen", seiten=8)
    _saeule(h, 12, -7, ((-22, 7.8), (-20, 8.1)), maler=eisen, rampe="eisen", seiten=8)
    for v in (-1, 1):                                     # Dach, First längs x
        hoch, trauf, tief, lang = 56.0, 27.0, 33.0, 62.0
        h.aussen([(-lang, hoch, 0), (lang, hoch, 0), (lang, trauf, v * tief), (-lang, trauf, v * tief)], (0, 1, v), ziegel_ruhig, "schindel")
        h.aussen([(-lang, hoch - 2.4, 0), (lang, hoch - 2.4, 0), (lang, trauf - 2.4, v * tief), (-lang, trauf - 2.4, v * tief)], (0, -1, -v), *W)
        h.aussen([(-lang, trauf, v * tief), (lang, trauf, v * tief), (lang, trauf - 2.4, v * tief), (-lang, trauf - 2.4, v * tief)], (0, 0, v), *W)
        for u in (-1, 1):
            h.aussen([(u * lang, hoch, 0), (u * lang, trauf, v * tief), (u * lang, trauf - 3.4, v * tief), (u * lang, hoch - 3.4, 0)], (u, 0, 0), *W)
        _dreieck(h, (v * 46, 53, 0), (v * 46, 31, -24), (v * 46, 31, 24), (v, 0, 0), bretter_senk, RB)
    _rohr(h, (((-63, 56, 0), 2.6), ((63, 56, 0), 2.6)), ziegel_ruhig, "schindel", 6)
    _fass(h, -72, -70, 9, 24)
    return h


def bruecke_a() -> Haus:
    """Steinbrücke: Brüstungen links und rechts mit Decksteinen und Endpfeilern"""
    h = Haus("bruecke_a", 252)
    for v in (-1, 1):
        innen, aussen = v * 64, v * 82
        h.quader((innen, BODEN, -86), (aussen, -32, 86), *M, ohne="tu")
        for k in range(6):
            z = -86 + k * 172 / 6
            h.quader((innen - v * 2, -32, z + 0.5), (aussen + v * 2, -27.4 + (k % 3) * 0.5, z + 172 / 6 - 0.5), *F, ohne="u")
        for z in (-77, 77):
            h.quader((innen - v * 4, BODEN, z - 9), (aussen + v * 4, -23, z + 9), *M, ohne="tu")
            h.quader((innen - v * 5.4, -23, z - 10.4), (aussen + v * 5.4, -19.6, z + 10.4), *F, ohne="")
            m = (innen + aussen) / 2
            _saeule(h, m, z, ((-19.6, 6.5), (-15, 7.6), (-9, 6.4), (-5, 0.4)), maler=findling, rampe="findling", seiten=8)
    return h


def rost(f, orte, rng):
    return einfaerben(0.42 + 0.22 * _flecken(orte * 1.2) + 0.12 * rng.random((f.h, f.b)), (26, 24, 24), (118, 108, 100))


def wassergitter_a() -> Haus:
    """Eisengitter quer im Fluss, Stäbe mit Spitzen"""
    h = Haus("wassergitter_a", 253)
    E = (rost, "rost")
    for k in range(9):
        x = -76.4 + k * 19.1
        _rohr(h, (((x, BODEN + 0.02, 0), 2.2), ((x, 28, 0), 2.2)), *E, 6)
        _rohr(h, (((x, 28, 0), 3.4), ((x, 32, 0), 3.0), ((x, 41, 0), 0.2)), *E, 4)
    for y in (-34.0, -4.0, 22.0):
        h.quader((-86, y - 2.2, -2.8), (86, y + 2.2, 2.8), *E, ohne="")
    return h


def netz(f, orte, rng):
    """Netz: Maschen mit Knoten"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b] + 0.5
    durch = 5.0 * (x / b) * (1 - x / b) * 4
    u, v = (x + (y + durch)) / 9.0, (x - (y + durch)) / 9.0
    masche = np.minimum(np.abs(u % 1 - 0.5), np.abs(v % 1 - 0.5)) < 0.09
    rand = (y < 2.2) | (np.abs(y - h + 2) < 1.5)
    farbe = einfaerben(0.5 + 0.3 * rng.random((h, b)), (52, 40, 28), (150, 126, 90))
    return np.dstack([farbe, (masche | rand).astype(float)])


def totenkopf(f, orte, rng):
    """Warntafel: heller Schädel über gekreuzten Knochen"""
    y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
    u, v = x / f.b * 2 - 1, y / f.h * 2 - 1
    farbe = einfaerben(0.42 + 0.1 * np.sin(y * 1.1) + 0.12 * rng.random((f.h, f.b)), (44, 20, 14), (124, 68, 46))
    bein = np.minimum(_strecke(u, v, -0.62, 0.28, 0.62, 0.78), _strecke(u, v, 0.62, 0.28, -0.62, 0.78)) < 0.10
    farbe[bein] = (196, 186, 158)
    da = (np.hypot(u, (v + 0.28) * 1.05) < 0.46) | ((np.abs(u) < 0.26) & (v > 0) & (v < 0.36))
    farbe[da] = (220, 212, 186)
    farbe[da & (u > 0.2)] = (188, 178, 150)
    for s in (-1, 1):
        farbe[np.hypot(u - s * 0.19, v + 0.22) < 0.13] = (24, 16, 14)
    farbe[(np.abs(u) < 0.05) & (np.abs(v - 0.02) < 0.07)] = (40, 26, 20)
    farbe[da & (v > 0.18) & (np.abs((u * 9) % 1 - 0.5) < 0.12)] = (70, 52, 40)
    return farbe


def _boje(name, saat, netze) -> Haus:
    h = Haus(name, saat)
    y0, y1, r0, r1 = -56.0, -8.0, 30.0, 11.0
    for k in range(4):                                    # verbretterter Stumpf
        s = Wand(h, (0, 0), k * 90, 0)
        for p in range(4):
            t0, t1 = p / 4, (p + 1) / 4
            ra, rb = r0 + (r1 - r0) * t0, r0 + (r1 - r0) * t1
            a, b = y0 + (y1 - y0) * t0, y0 + (y1 - y0) * t1
            h.flaeche(s.ort(-rb, b - 0.7, rb), s.ort(rb, b - 0.7, rb), s.ort(ra, a, ra + 1.4), s.ort(-ra, a, ra + 1.4), *W)
        for v in (-1, 1):
            _rohr(h, ((s.ort(v * r0, y0, r0 + 0.6), 2.2), (s.ort(v * r1, y1 + 2, r1 + 0.4), 2.0)), balken_rot, RB, 4)
    h.quader((-13, y1, -13), (13, y1 + 3, 13), *W, ohne="")
    for v in (-1, 1):                                     # Schwimmer
        _rohr(h, (((v * 36, -52, -25), 5.6), ((v * 36, -52, 0), 7.4), ((v * 36, -52, 25), 5.6)), holz_hell, "stirn", 8)
    _rohr(h, (((0, y1, 0), 1.8), ((0, 36, 0), 1.4)), *W, 5)
    d = np.array([0.894, 0, -0.447])
    a, b = np.array([0, 0, 0]) - d * 13, d * 13
    for zu in (1, -1):
        n = np.array([-0.447, 0, -0.894]) * zu
        h.aussen([a + (0, 38, 0) + n, b + (0, 38, 0) + n, b + (0, 16, 0) + n, a + (0, 16, 0) + n], n, totenkopf, "tafel", schatten=0.2)
    for richtung in netze:
        r = np.array(richtung, float)
        a, b = r * 28, r * 86
        for zu in (1, -1):
            q = np.array([-r[2], 0, r[0]]) * zu
            h.aussen([a + (0, -26, 0) + q * 0.2, b + (0, -32, 0) + q * 0.2, b + (0, BODEN + 0.5, 0) + q * 0.2, a + (0, BODEN + 0.5, 0) + q * 0.2], q, netz, "stirn", schnitt=True, schatten=0)
        for t in (46, 66, 85):                            # Korken
            p = r * t
            _saeule(h, p[0], p[2], ((-33 + (66 - t) * 0.1, 0.4), (-31.5 + (66 - t) * 0.1, 3.0), (-27.5 + (66 - t) * 0.1, 3.0), (-26 + (66 - t) * 0.1, 0.4)), maler=holz_hell, rampe="stirn", seiten=6)
    return h


def boje_a() -> Haus:
    """Sperrboje, Netze nach links und rechts"""
    return _boje("boje_a", 254, ((-1, 0, 0), (1, 0, 0)))


def boje_b() -> Haus:
    """Sperrboje an der Ecke"""
    return _boje("boje_b", 255, ((-1, 0, 0), (0, 0, -1)))


def sperrmauer_a() -> Haus:
    """Niedrige Schanzmauer vor dem Lager"""
    h = Haus("sperrmauer_a", 256)
    h.quader((-86, BODEN, -14), (86, -24, 2), *M, ohne="tuow")
    for k in range(7):
        x = -86 + k * 172 / 7
        h.quader((x + 0.4, -24, -15.6), (x + 172 / 7 - 0.4, -19.6 + (k % 3) * 0.7, 3.6), *F, ohne="u")
    _grasbueschel(h, ((-64, -20), (-22, -20), (30, -20), (70, -20)), 12, 20)
    return h


# ---- Markt und Weg

def tuch(eins, zwei=None, bahnen=6):
    """Zelttuch mit Falten; `zwei`: Farbe jeder zweiten Bahn"""
    def malen(f, orte, rng):
        h, b = f.h, f.b
        y, x = np.mgrid[0:h, 0:b] + 0.5
        u, v = x / b, y / h
        falte = 0.5 * np.sin(u * bahnen * 2 * np.pi + 0.7 * np.sin(v * 2.4)) + 0.3 * np.sin(u * bahnen * 5.2 * np.pi + 1.4 + v)
        licht = 0.92 + 0.13 * falte * (0.35 + 0.65 * v) + 0.03 * _flecken(orte)
        farbe = np.array(eins, float) * licht[..., None]
        if zwei is not None:
            bahn = np.floor(u * bahnen).astype(int) % 2 == 1
            farbe[bahn] = (np.array(zwei, float) * licht[..., None])[bahn]
        naht = np.abs((u * bahnen) % 1 - 0.0) * b / bahnen < 1.0
        farbe[naht] *= 0.78
        schmutz = np.clip((v - 0.80) * 3, 0, 0.5)[..., None] * float(f.normale[1] < 0.3)
        return farbe * (1 - schmutz) + np.array([104, 82, 60]) * schmutz
    return malen


def zacken(eins, zwei):
    """Behang mit runden Zacken"""
    def malen(f, orte, rng):
        y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
        n = max(3, round(f.b / 14))
        u = (x / f.b * n) % 1
        da = y / f.h < 0.55 + 0.45 * np.sqrt(np.clip(1 - (2 * u - 1) ** 2, 0, 1))
        bahn = np.floor(x / f.b * n).astype(int) % 2 == 0
        farbe = np.where(bahn[..., None], eins, zwei).astype(float) * (1.04 - 0.22 * y / f.h)[..., None]
        farbe[y < 2] *= 0.72
        return np.dstack([farbe, da.astype(float)])
    return malen


def _zelt(name, saat, eins, zwei, saum) -> Haus:
    """Marktzelt: schräge Wände, vorn aufgeschlagen mit Warentisch, Zeltdach mit Behang und Wimpel"""
    h = Haus(name, saat)
    T = "leinen"
    wand, dach = tuch(eins, None, 7), tuch(eins, zwei, 8)
    o, u, y1 = 68.0, 80.0, 10.0
    for k in range(4):
        s = Wand(h, (0, 0), k * 90, 0)
        if k:
            h.flaeche(s.ort(-o, y1, o), s.ort(o, y1, o), s.ort(u, BODEN, u), s.ort(-u, BODEN, u), wand, T)
        else:                                             # vorn: zwei Bahnen, zur Seite gerafft
            for v in (-1, 1):
                aussen = [s.ort(v * o, y1, o), s.ort(v * 10, y1, o), s.ort(v * 40, -22, 75), s.ort(v * 76.5, -22, 74.7)]
                h.aussen(aussen, (0, 0, -1), tuch(eins, None, 4), T, schatten=0)
                h.aussen([aussen[3], aussen[2], s.ort(v * 48, BODEN, u + 2), s.ort(v * u, BODEN, u)], (0, 0, -1), tuch(eins, None, 4), T, schatten=0)
                h.aussen([s.ort(v * 41, -24, 76), s.ort(v * 76, -24, 75.6), s.ort(v * 76, -20, 75.6), s.ort(v * 41, -20, 76)], (0, 0, -1), einfarbig(saum[0]), T, schatten=0.3)
                h.aussen([aussen[1], (aussen[1][0], y1, -46), (aussen[2][0], -22, -46), aussen[2]], (v, 0, 0), wand, T)
        a = 72.0                                          # Dach
        _dreieck(h, (0, 50, 0), s.ort(-a, y1 - 1, a), s.ort(a, y1 - 1, a), np.array(s.ort(0, 1.4, 1)), dach, T, schatten=0.5)
        s.flaeche(-a, a, -1, y1 - 0.5, zacken(*saum), T, aus=a, schnitt=True, schatten=0.2)
        h.flaeche(s.ort(a, y1 - 0.5, a - 0.2), s.ort(-a, y1 - 0.5, a - 0.2), s.ort(-a, -1, a - 0.2), s.ort(a, -1, a - 0.2), zacken(*saum), T, schnitt=True, schatten=0.2)
        _rohr(h, ((s.ort(-u, BODEN + 0.5, u), 1.8), (s.ort(-o, y1, o), 1.8)), *W, 5)
    v = Seite(h, "n", 0)
    v.flaeche(-46, 46, -40, 8, auslage, "waren", aus=40, schatten=1.0)
    v.flaeche(-60, 60, BODEN, -40, einfarbig((40, 30, 24)), T, aus=40)
    v.kasten(-37, 37, -33, -30, 50, 76, *W, ohne="")      # Tisch mit Tuch und Ware
    v.flaeche(-37, 37, -46, -33, zacken(*saum), T, aus=76.4, schnitt=True, schatten=0.2)
    for s0 in (-33, 31):
        v.kasten(s0, s0 + 3, BODEN, -33, 70, 73, *W, ohne="uo")
    for s0, breit, maler, rampe in ((-32, 18, aepfel, "waren"), (-9, 15, sack, "waren"), (11, 20, aepfel, "waren")):
        v.kasten(s0, s0 + breit, -30, -24, 56, 71, *W, ohne="uo")
        h.flaeche(v.ort(s0, -24.4, 56), v.ort(s0 + breit, -24.4, 56), v.ort(s0 + breit, -24.4, 71), v.ort(s0, -24.4, 71), maler, rampe)
    _rohr(h, (((0, 46, 0), 1.6), ((0, 62, 0), 1.1)), *W, 5)
    for zu in (1, -1):
        _dreieck(h, (18, 56.5, zu * 0.2), (0, 60.5, zu * 0.2), (0, 52.5, zu * 0.2), (0, 0, zu), einfarbig(saum[0]), T, schatten=0)
    return h


def zelt_a() -> Haus:
    return _zelt("zelt_a", 261, (204, 188, 160), (150, 62, 46), ((150, 58, 42), (222, 208, 180)))


def zelt_b() -> Haus:
    return _zelt("zelt_b", 262, (196, 182, 152), (74, 94, 110), ((66, 86, 104), (218, 204, 174)))


def zeltgeruest_a() -> Haus:
    """Marktstand außerhalb der Marktzeit: das Gestänge und der leere Tisch"""
    h = Haus("zeltgeruest_a", 263)
    o, u, y1 = 68.0, 80.0, 10.0
    for k in range(4):
        s = Wand(h, (0, 0), k * 90, 0)
        _rohr(h, ((s.ort(-u, BODEN + 0.8, u), 2.4), (s.ort(-o, y1 + 2, o), 2.2)), *W, 6)
        _rohr(h, ((s.ort(-o - 3, y1, o), 2.0), (s.ort(o + 3, y1, o), 2.0)), *W, 6)
        _rohr(h, ((s.ort(-o, y1, o), 2.0), ((0, 50, 0), 2.0)), *W, 6)
        if k:
            _rohr(h, ((s.ort(-u + 5, -30, u - 6), 1.6), (s.ort(u - 5, -30, u - 6), 1.6)), *W, 5)
    _rohr(h, (((0, 50, 0), 2.6), ((0, 56, 0), 0.4)), *W, 6)
    v = Seite(h, "n", 0)
    v.kasten(-37, 37, -33, -30, 50, 76, *W, ohne="")
    for s0 in (-33, 30):
        for aus in (53, 70):
            v.kasten(s0, s0 + 3, BODEN, -33, aus, aus + 3, *W, ohne="uo")
    h.quader((30, BODEN, 20), (56, -44, 44), balken_rot, RB, ohne="u")
    h.quader((-52, BODEN, 26), (-30, -47, 46), holz_hell, "stirn", ohne="u")
    return h


def wegweiser_a() -> Haus:
    """Wegweiser: Pfosten zwischen Feldsteinen, zwei Bretter mit Spitze"""
    h = Haus("wegweiser_a", 264)
    w = (holz_hell, "stirn")
    _rohr(h, (((0, BODEN + 0.02, 0), 2.6), ((0, 27, 0), 2.2), ((0, 32, 0), 0.2)), *W, 6)
    for lage, y0, y1 in ((lambda t, q: (t, q), 9.0, 20.0), (lambda t, q: (q, -t), -2.0, 8.6)):
        a, b, spitze = -7.0, 32.0, 40.0
        for q in (-3.4, 3.4):
            p = lambda t, y: (lage(t, q)[0], y, lage(t, q)[1])
            zu = np.array([lage(0, q)[0], 0, lage(0, q)[1]])
            h.aussen([p(a, y1), p(spitze, y1), p(spitze, y0), p(a, y0)], zu, *w, umriss=[(0, 0), ((b - a) / (spitze - a), 0), (1, 0.5), ((b - a) / (spitze - a), 1), (0, 1)])
        p = lambda t, y, q: (lage(t, q)[0], y, lage(t, q)[1])
        for y, zu in ((y1, 1), (y0, -1)):
            h.aussen([p(a, y, -3.4), p(b, y, -3.4), p(b, y, 3.4), p(a, y, 3.4)], (0, zu, 0), *w)
            ende, mitte = np.array(p(b, y, 0)), np.array(p(spitze, (y0 + y1) / 2, 0))
            h.aussen([p(b, y, -3.4), p(spitze, (y0 + y1) / 2, -3.4), p(spitze, (y0 + y1) / 2, 3.4), p(b, y, 3.4)], (mitte - ende) * (0.2, 0, 0.2) + (0, zu, 0), *w)
    for k, (x, z, r) in enumerate(((7, 4, 7), (-6, 6, 6), (-3, -8, 6.5), (9, -7, 4.5))):
        _brocken(h, (x, BODEN + 1, z), (r, r * 0.8, r), 40 + k)
    _grasbueschel(h, ((-16, -4), (14, 14), (18, -14), (-10, 18), (-26, 20), (30, 4)), 10, 16)
    return h


# ---- Sumpf

bohle = holz((32, 13, 9), (126, 66, 44), (46, 60, 30), 0.80, 0.10, 0.34)
S = (bohle, "steg")
ruinenmauer = mauerfoto("quadermauer", 172, (58, 72, 64), 0.95)
R = (ruinenmauer, "ruine")


def moosbart(f, orte, rng):
    """Herabhängendes Moos"""
    return gras(f, orte, rng)[::-1]


def _bohlen(h: Haus, von, bis, quer, laengs_z, rng):
    """Bohlenbelag: Bretter quer zur Laufrichtung, von `von` bis `bis`"""
    n = max(1, round((bis - von) / 12.3))
    breit = (bis - von) / n
    for k in range(n):
        a, b = von + k * breit + 0.5, von + (k + 1) * breit - 0.5
        l, r = quer[0] - rng.uniform(0, 4) * (quer[0] > -80), quer[1] + rng.uniform(0, 4) * (quer[1] < 80)
        oben = BODEN + float(rng.uniform(3.0, 4.2))
        if laengs_z:
            h.quader((l, BODEN + 0.3, a), (r, oben, b), *S, ohne="u")
        else:
            h.quader((a, BODEN + 0.3, l), (b, oben, r), *S, ohne="u")


def _handlauf(h: Haus, strecken, rng):
    """Geländer aus krummen Stangen zwischen Pfosten, daran Moos; Strecken: ((x, z), (x, z))"""
    for p, q in strecken:
        p, q = np.array(p, float), np.array(q, float)
        lang = np.linalg.norm(q - p)
        d = (q - p) / lang
        n = max(1, round(lang / 52))
        orte = [p + (q - p) * k / n for k in range(n + 1)]
        am_rand = lambda o: max(abs(o[0]), abs(o[1])) > 85
        for k, o in enumerate(orte):
            if am_rand(o) and k:                          # den Pfosten auf der Feldgrenze stellt das nächste Feld
                continue
            _rohr(h, (((o[0], BODEN + 0.3, o[1]), 3.0), ((o[0] + rng.normal(0, 1), -19, o[1] + rng.normal(0, 1)), 2.5), ((o[0], -16.5, o[1]), 0.3)), *S, 6)
        mitte = (p + q) / 2
        durch = 0.0 if lang < 30 else float(rng.uniform(1, 3))
        _rohr(h, (((p[0], -23, p[1]), 2.1), ((mitte[0], -23 - durch, mitte[1]), 2.4), ((q[0], -23, q[1]), 2.1)), *S, 6)
        for k in range(int(lang / 34)):
            m, halb, tief = p + d * rng.uniform(10, lang - 10), rng.uniform(5, 9), rng.uniform(8, 15)
            a, b = m - d * halb, m + d * halb
            for s in (1, -1):
                e, f = (a, b) if s > 0 else (b, a)
                h.flaeche((e[0], -23, e[1]), (f[0], -23, f[1]), (f[0], -23 - tief, f[1]), (e[0], -23 - tief, e[1]), moosbart, "laub", schnitt=True, schatten=0.2)


def _steg(name, saat, belag, gelaender_) -> Haus:
    h = Haus(name, saat)
    rng = np.random.default_rng(saat)
    for b in belag:
        _bohlen(h, *b, rng)
    _handlauf(h, gelaender_, rng)
    return h


def steg_a() -> Haus:
    """Bohlenweg geradeaus (längs z)"""
    return _steg("steg_a", 271, [(-86, 86, (-66, 66), True)], [((66, -86), (66, 86)), ((-66, -86), (-66, 86))])


def steg_ecke() -> Haus:
    """Bohlenweg um die Ecke, von +z nach +x"""
    return _steg("steg_ecke", 272, [(-66, 86, (-66, 66), True), (66.5, 86, (-66, 66), False)],
        [((-66, -66), (-66, 86)), ((-66, -66), (86, -66)), ((66, 66), (66, 86)), ((66, 66), (86, 66))])


def steg_abzweig() -> Haus:
    """Abzweig: durchgehend längs x, dazu nach -z"""
    return _steg("steg_abzweig", 273, [(-86, 86, (-66, 66), False), (-86, -66.5, (-66, 66), True)],
        [((-86, 66), (86, 66)), ((66, -66), (66, -86)), ((66, -66), (86, -66)), ((-66, -66), (-86, -66)), ((-66, -66), (-66, -86))])


def steg_offen() -> Haus:
    """Bohlenplatz ohne Geländer"""
    return _steg("steg_offen", 274, [(-86, 86, (-86, 86), True)], [])


def huegelerde(f, orte, rng):
    """Alte Erde, von Gras und Moos überzogen"""
    farbe = einfaerben(0.44 + 0.16 * _korn(f, rng) + 0.16 * _flecken(orte * 1.2), (30, 22, 13), (112, 88, 54))
    gruen = np.clip(0.8 * _flecken(orte * 0.35) + 0.25, 0, 0.7)[..., None]
    return farbe * (1 - gruen) + einfaerben(0.4 + 0.2 * _korn(f, rng), (28, 38, 16), (98, 112, 50)) * gruen


def bauloch(f, orte, rng):
    y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
    ab = np.hypot(x / f.b * 2 - 1, y / f.h * 2 - 1)
    return einfaerben(np.clip(ab * 0.55 - 0.15, 0, 1) + 0.05 * rng.random((f.h, f.b)), (12, 7, 5), (112, 74, 48))


def erdhuegel_a() -> Haus:
    """Erdhügel mit Eingang, davor abgenagte Knochen"""
    h = Haus("erdhuegel_a", 281)
    rng = np.random.default_rng(8)
    _huegel(h, 0, 0, ((BODEN, 62), (-46, 55), (-26, 42), (-10, 26), (-2, 11), (0, 0.4)), huegelerde, "huegel", rng, 12)
    n = np.array([0.40, 0.42, 0.90])                      # Eingang schaut wie im Original nach hinten rechts
    m = np.array([22.0, -40.0, 50.0])
    q = np.array([0.90, 0, -0.40])
    o = np.array([-0.14, 0.95, -0.36])
    h.aussen([m - q * 17 + o * 17, m + q * 17 + o * 17, m + q * 17 - o * 17, m - q * 17 - o * 17], n, bauloch, "huegel", umriss=RUND, schatten=0)
    for k in range(9):                                    # Wulst um das Loch
        a = np.pi * (k - 0.5) / 8
        b = np.pi * (k + 0.5) / 8
        _rohr(h, tuple((tuple(m + (q * np.cos(w) + o * np.sin(w)) * 17.5), 3.6) for w in (a, b)), huegelerde, "huegel", 6)
    bein = einfarbig((178, 166, 136))
    for x, z, a in ((40, 70, 0.4), (30, 78, 1.9), (52, 58, 2.6)):
        d = np.array([np.cos(a), 0, np.sin(a)]) * 6
        p0, p1 = np.array([x, BODEN + 2.3, z]) - d, np.array([x, BODEN + 2.3, z]) + d
        _rohr(h, ((tuple(p0), 1.9), (tuple(p0 + d * 0.3), 0.9), (tuple(p1 - d * 0.3), 0.9), (tuple(p1), 1.9)), bein, "tafel", 5)
    _grasbueschel(h, ((-58, 20), (-44, -46), (20, -62), (62, -8), (-16, 64)), 14, 18)
    return h


def steinauge(f, orte, rng):
    """Gemeißeltes Auge zwischen Ranken"""
    y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
    u, v = (x / f.b * 2 - 1), (y / f.h * 2 - 1)
    ab = np.hypot(u, v * 0.95)
    ranke = np.sin(9 * np.arctan2(v, u) + 14 * ab) * np.sin(16 * ab + 1)
    wert = 0.42 + 0.16 * ranke + 0.05 * _flecken(orte * 1.3)
    lid = np.abs(v) - 0.44 * np.sqrt(np.clip(1 - (u / 0.86) ** 2, 0, 1))
    wert[lid < 0.14] = 0.30
    wert[lid < 0.10] = 0.62 - 0.14 * v[lid < 0.10]
    wert[lid < 0.02] = 0.10
    r = np.hypot(u / 0.44, v / 0.40)
    kugel = r < 1
    wert[kugel] = (0.52 + 0.34 * np.sqrt(np.clip(1 - r ** 2, 0, 1)) - 0.20 * v - 0.12 * u)[kugel]
    wert[r < 0.30] = 0.16
    rand = np.maximum(np.abs(u), np.abs(v)) > 0.95
    wert[rand] = 0.66
    return einfaerben(wert + 0.03 * rng.random(wert.shape), (14, 20, 18), (164, 178, 156))


def _ruine(name, saat) -> tuple[Haus, Seite]:
    h = Haus(name, saat)
    s = Seite(h, "n", 86)
    rng = np.random.default_rng(saat)
    s.flaeche(-86, 86, BODEN, 48, *R)
    s.kasten(-86, 86, BODEN, -50, 0, 4, *R, ohne="ulr")
    x = -86.0
    while x < 86:                                         # ungleich hohe Krone
        e = min(86.0, x + float(rng.uniform(22, 38)))
        e = 86.0 if 86 - e < 12 else e
        s.kasten(x + 0.3, e - 0.3, 48, float(rng.uniform(55, 64)), -14, 2.2, *R, ohne="")
        x = e
    return h, s


def ruinenmauer_a() -> Haus:
    """Alte Mauer im Sumpf, bewachsen"""
    h, s = _ruine("ruinenmauer_a", 291)
    s.flaeche(-80, -34, BODEN, 40, efeu, "laub", aus=1.0, schnitt=True, schatten=0.3)
    s.flaeche(20, 74, -8, 50, moosbart, "laub", aus=1.2, schnitt=True, schatten=0.2)
    s.flaeche(-20, 60, BODEN, -46, gras, "laub", aus=4.6, schnitt=True, schatten=0.2)
    return h


def ruinenmauer_b() -> Haus:
    """Mit gemeißeltem Auge"""
    h, s = _ruine("ruinenmauer_b", 292)
    s.kasten(-40, 40, -42, 32, 0, 3.0, *R, ohne="", vorn=(steinauge, "ruine"))
    s.flaeche(-84, -46, 6, 52, moosbart, "laub", aus=1.2, schnitt=True, schatten=0.2)
    s.flaeche(40, 82, BODEN, 6, efeu, "laub", aus=1.0, schnitt=True, schatten=0.3)
    return h


def ruinenmauer_c() -> Haus:
    """Schlicht, mit Pfeiler"""
    h, s = _ruine("ruinenmauer_c", 293)
    s.kasten(-12, 12, BODEN, 44, 0, 6, *R, ohne="uo")
    s.kasten(-15, 15, 40, 48, 0, 8, *R, ohne="")
    s.flaeche(-80, -20, -2, 48, moosbart, "laub", aus=1.0, schnitt=True, schatten=0.2)
    s.flaeche(26, 80, BODEN, -40, gras, "laub", aus=4.6, schnitt=True, schatten=0.2)
    return h


HAEUSER = {f.__name__: f for f in (stadtmauer_a, stadtmauer_b, stadtmauer_c, palisade_a, palisade_b, palisade_c, zaun_a, beet_a, fels_a, fels_b, mist_a, brunnen_a,
    bruecke_a, wassergitter_a, boje_a, boje_b, sperrmauer_a, zelt_a, zelt_b, zeltgeruest_a, wegweiser_a, berg_a, berg_b, berg_ecke,
    steg_a, steg_ecke, steg_abzweig, steg_offen, erdhuegel_a, ruinenmauer_a, ruinenmauer_b, ruinenmauer_c)}
