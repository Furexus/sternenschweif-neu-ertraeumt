"""Weitere eigene Häuser: Stadtwache, Stadttor, Bordell, die öffentlichen Bauten der Städte und die Zwergenhäuser.

Bausteine und Maler wie in haeuser_grafik.py; aufgerufen wird alles von dort:

    python tools/haeuser_grafik.py wache_a tor_a
"""
from __future__ import annotations

import numpy as np

from haeuser_grafik import (G, RB, ROT, STAHL, STAHL_DUNKEL, Seite, Wand, _bogenring, _bogentuer, _dachteil, _fass, _flecken, _gastfenster, _rohr,
    _saeule, _strecke, balken, balken_rot, blumen, dunkel, einfarbig, eisen, feldmauer, feldstein, feuer, fensterglas, fenstermass, findling, firstziegel_grat, gelaender,
    gold, gras, holz_hell, kalkputz, laterne, mauerfoto, quaderstein, rotstein, schiefer, schieferfirst, stirnholz, tuer, werkstein, wirtstor, ziegel_hell, ziegel_ruhig)
from haus3d import BODEN, Haus, einfaerben

quadermauer = mauerfoto("quadermauer", 140, (134, 114, 84), 0.95)
tormauer = mauerfoto("quadermauer", 140, (96, 84, 64), 0.85)
schiefermauer = mauerfoto("schiefermauer", 120, (112, 110, 106), 0.8)
backstein_alt = mauerfoto("backstein_alt", 120, (130, 66, 46), 0.9)
rosenputz = mauerfoto("putz", 150, (164, 102, 78), 0.95)
ockerputz = mauerfoto("putz", 150, (206, 172, 116), 0.85)
kalkgrau = mauerfoto("putz", 150, (172, 164, 144), 0.8)
quaderrot = mauerfoto("quadermauer", 128, (150, 100, 80), 0.75)
RUND = [(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 12, endpoint=False)]


# ---- Gemeinsame Bausteine

def bogenumriss(r, hoch, teile=9):
    """Umriss einer Fläche der Breite 2r und Höhe `hoch` mit Rundbogen oben"""
    return [(0.5 + 0.5 * np.cos(a), (r - r * np.sin(a)) / hoch) for a in np.linspace(np.pi, 0, teile)] + [(1, 1), (0, 1)]


def wappenschild(eins, zwei, bild=None):
    """Wappen: gespaltener Schild mit goldenem Rand; `bild` malt darüber (farbe, u, v)"""
    def malen(f, orte, rng):
        y, x = np.mgrid[0:f.h, 0:f.b]
        u, v = (x + 0.5) / f.b * 2 - 1, (y + 0.5) / f.h * 2 - 1
        farbe = np.where((u < 0)[..., None], eins, zwei).astype(float)
        farbe *= (1.0 - 0.10 * (u + v))[..., None]
        if bild:
            bild(farbe, u, v)
        rand = np.maximum(np.abs(u), np.where(v > 0.1, np.abs(u) + 0.9 * np.maximum(v - 0.1, 0) ** 1.6 + 0.05, -v))
        farbe[rand > 0.86] = (200, 148, 40)
        farbe[(rand > 0.86) & (u + v < -0.2)] = (248, 224, 136)
        return farbe
    return malen


SCHILDFORM = [(0, 0), (1, 0), (1, 0.55), (0.88, 0.76), (0.5, 1), (0.12, 0.76), (0, 0.55)]


def _turmbild(farbe, u, v):
    """Stadtturm mit Zinnen und Tor"""
    turm = (np.abs(u) < 0.42) & (v > -0.42) & (v < 0.62)
    turm |= (np.abs(u) < 0.56) & (v > -0.42) & (v < -0.20)
    turm |= (v > -0.64) & (v <= -0.42) & ((np.abs(u) < 0.14) | ((np.abs(u) > 0.32) & (np.abs(u) < 0.56)))
    farbe[turm] = (212, 204, 184)
    farbe[turm & (u > 0.2)] = (180, 172, 148)
    farbe[(np.abs(u) < 0.17) & (v > 0.16) & (v < 0.62)] = (34, 40, 46)


def gitterfenster(f, orte, rng):
    """Dunkle Öffnung mit eisernen Stäben"""
    farbe = einfaerben(0.14 + 0.10 * rng.random((f.h, f.b)), (6, 7, 8), (74, 78, 84))
    for x in np.linspace(0, f.b, 5)[1:-1].astype(int):
        farbe[:, x:x + 2] = STAHL_DUNKEL
        farbe[:, x] = STAHL
    for y in np.linspace(0, f.h, 4)[1:-1].astype(int):
        farbe[y:y + 2] = STAHL_DUNKEL
    farbe[:3] *= 0.5
    return farbe


def _gitterfenster(seite: Seite, m, halb, y0, y1, stein=ROT):
    halb, y0, y1, _ = fenstermass(m, halb, y0, y1)
    seite.flaeche(m - halb, m + halb, y0, y1, gitterfenster, "eisen", aus=0.4)
    for s in (m - halb - 1.7, m + halb + 1.7):
        seite.kasten(s - 1.7, s + 1.7, y0, y1, 0, 2.2, *stein, ohne="ou")
    seite.kasten(m - halb - 4.6, m + halb + 4.6, y1, y1 + 4.2, 0, 2.8, *stein)
    seite.kasten(m - halb - 4.6, m + halb + 4.6, y0 - 3, y0, 0, 3.8, *stein)


def _laterne(seite: Seite, s, y, aus=0.0):
    """Eiserne Wandlaterne, `y` = Oberkante"""
    seite.kasten(s - 0.6, s + 0.6, y, y + 1.2, aus, aus + 8, eisen, "eisen")
    seite.kasten(s - 2.4, s + 2.4, y - 10, y, aus + 3.6, aus + 8.4, laterne, "lampe", ohne="ou")
    seite.kasten(s - 3, s + 3, y - 0.6, y + 0.6, aus + 3.0, aus + 9.0, eisen, "eisen", ohne="")


def _zeltdach(h: Haus, rx, rz, y0, spitze, maler=ziegel_ruhig, holz=balken, rampe="balken", x=0.0, z=0.0, knick=0.0):
    """Pyramidendach über dem Rechteck ±rx, ±rz mit Untersicht und Graten; `knick`: unteres Stück flacher (Aufschiebling)"""
    m = lambda px, y, pz: (x + px, y, z + pz)
    a = 0.80 if knick else 1.0                            # Lage des Knicks von der Spitze aus
    yk = y0 + knick
    for nach, quer, weit, breit in (((0, -1), (-1, 0), rz, rx), ((0, 1), (1, 0), rz, rx), ((1, 0), (0, -1), rx, rz), ((-1, 0), (0, 1), rx, rz)):
        p = lambda t, y, d: m(nach[0] * weit * d + quer[0] * breit * t, y, nach[1] * weit * d + quer[1] * breit * t)
        h.aussen([p(-a, spitze, 0), p(a, spitze, 0), p(a, yk, a), p(-a, yk, a)], (nach[0], 0.6, nach[1]), maler, "schindel", umriss=[(0.5, 0), (1, 1), (0, 1)], schatten=0.8)
        if knick:
            h.aussen([p(-1, yk, a), p(1, yk, a), p(1, y0, 1), p(-1, y0, 1)], (nach[0], 1, nach[1]), maler, "schindel",
                umriss=[((1 - a) / 2, 0), ((1 + a) / 2, 0), (1, 1), (0, 1)], schatten=0.8)
        h.aussen([p(-1, y0, 1), p(1, y0, 1), p(1, y0 - 3, 1), p(-1, y0 - 3, 1)], (nach[0], 0, nach[1]), holz, rampe)
        innen = 1 - 14 / max(weit, 15)
        h.aussen([p(-1, y0 - 3, innen), p(1, y0 - 3, innen), p(1, y0 - 3, 1), p(-1, y0 - 3, 1)], (0, -1, 0), holz, rampe)
    for vx in (-1, 1):
        for vz in (-1, 1):
            linie = [np.array(m(0, spitze + 1.2, 0))] + ([np.array(m(vx * rx * a, yk + 1.2, vz * rz * a))] if knick else []) + [np.array(m(vx * rx, y0 + 1.2, vz * rz))]
            for o, u in zip(linie, linie[1:]):
                for ab in ((-vx * 4.0, -1.0, 0), (0, -1.0, -vz * 4.0)):
                    h.aussen([o, u, u + ab, o + ab], (0, 1, 0), firstziegel_grat, "schindel", schatten=0.3)


def _zinnen(h: Haus, seite: Seite, s0, s1, y, hoch, dick, M, n, deck=ROT):
    """`n` Zinnen auf der Mauerkrone, mit Deckplatten"""
    weite = (s1 - s0) / (n + (n - 1) * 0.72)
    for k in range(n):
        s = s0 + k * weite * 1.72
        seite.kasten(s, s + weite, y, y + hoch, -dick, 0, *M, ohne="uo")
        h.aussen([seite.ort(s, y + hoch, -dick), seite.ort(s + weite, y + hoch, -dick), seite.ort(s + weite, y, -dick), seite.ort(s, y, -dick)],
            np.array(seite.ort(0, 0, 0)) - np.array(seite.ort(0, 0, 1)), *M)
        seite.kasten(s - 0.8, s + weite + 0.8, y + hoch, y + hoch + 2.4, -dick - 0.8, 0.8, *deck, ohne="u")


def _fahne(h: Haus, x, y0, y1, z, ton):
    """Wimpel an einer Stange, weht nach +x"""
    _saeule(h, x, z, ((y0, 0.9), (y1, 0.7)), maler=eisen, rampe="eisen", seiten=5)
    _saeule(h, x, z, ((y1, 0.6), (y1 + 1.4, 1.6), (y1 + 3, 0.2)), maler=gold, rampe="lampe", seiten=6)
    for zu in (-1, 1):
        h.aussen([(x, y1 - 1, z), (x + 11, y1 - 1.4, z + 1.6), (x + 11, y1 - 9.4, z + 1.6), (x, y1 - 11, z)], (0, 0, zu), einfarbig(ton), "banner", schatten=0.1)
        h.aussen([(x + 11, y1 - 1.4, z + 1.6), (x + 21, y1 - 3.2, z - 0.6), (x + 21, y1 - 7.6, z - 0.6), (x + 11, y1 - 9.4, z + 1.6)], (0, 0, zu), einfarbig([t * 0.86 for t in ton]),
            "banner", schatten=0.1, umriss=[(0, 0), (1, 0.5), (0, 1)])


def _untersicht(h: Haus, hoehe, z0, z1, weit, holz):
    """Verschalung unter einem weit vorstehenden Giebeldach zwischen z0 und z1"""
    for v in (-1, 1):
        for d0, d1 in zip(np.linspace(0, weit, 4), np.linspace(0, weit, 4)[1:]):
            h.aussen([(v * d0, hoehe(d0, z0) - 2.7, z0), (v * d0, hoehe(d0, z1) - 2.7, z1), (v * d1, hoehe(d1, z1) - 2.7, z1), (v * d1, hoehe(d1, z0) - 2.7, z0)], (0, -1, 0), *holz)


def _bank(seite: Seite, s0, s1, aus, holz=(balken_rot, RB), boden=BODEN):
    seite.kasten(s0, s1, boden + 14, boden + 16.4, aus, aus + 10, *holz, ohne="")
    for s in (s0 + 4, s1 - 4):
        seite.kasten(s - 1.4, s + 1.4, boden, boden + 14, aus + 1.5, aus + 8.5, *holz, ohne="ou")


def _hellebarde(h: Haus, unten, oben):
    """Hellebarde vom Fuß zur Spitze; Blatt zeigt nach +x"""
    a, b = np.array(unten, float), np.array(oben, float)
    d = (b - a) / np.linalg.norm(b - a)
    kopf = b - d * 11
    _rohr(h, ((tuple(a), 0.75), (tuple(kopf), 0.75)), holz_hell, "stirn", 4)
    _rohr(h, ((tuple(kopf), 1.0), (tuple(b), 0.1)), eisen, "eisen", 4)
    for zu in (-1, 1):
        h.aussen([tuple(kopf + (0.4, 3, 0)), tuple(kopf + (5.4, 4.2, 0)), tuple(kopf + (5.4, -4.6, 0)), tuple(kopf + (0.4, -2.6, 0))], (0, 0, zu), eisen, "eisen", schatten=0)
        h.aussen([tuple(kopf + (-4.4, 0.6, 0)), tuple(kopf + (0, 1.6, 0)), tuple(kopf + (0, -1.6, 0)), tuple(kopf + (-4.4, -0.6, 0))], (0, 0, zu), eisen, "eisen", schatten=0)


def _ecksteine(seite: Seite, enden, y0, reihen, hoch=10.0, quer=False, stein=ROT, aus=1.2):
    """Eckquader, abwechselnd lang und kurz"""
    for ende in enden:
        innen = -np.sign(ende)
        for k in range(reihen):
            y = y0 + k * hoch
            lang = 15.0 if (k % 2 == 0) != quer else 9.5
            s0, s1 = sorted((ende - innen * aus, ende + innen * lang))
            seite.kasten(s0, s1, y + 0.2, y + hoch - 0.2, 0, aus, *stein, ohne="ou" + ("l" if innen > 0 else "r"))


# ---- Stadtwache

def wache_a() -> Haus:
    """Stadtwache in der Mauer: gedrungener Turm aus hellen Quadern mit Zinnen, runden Erkertürmchen an den vorderen Ecken und
    Zeltdach; Tor unter dem Stadtwappen, vergitterte Fenster, davor Hellebarden, Bank und Fass"""
    h = Haus("wache_a", 137)
    Q = (quadermauer, "quadermauer")
    w = balken
    breit, krone = 74.0, 56.0
    seiten = [Seite(h, r, breit, w) for r in "nosw"]
    vorn, ost, hinten, west = seiten
    for k, seite in enumerate(seiten):
        seite.flaeche(-breit, breit, BODEN, krone, *Q)
        seite.kasten(-breit - 2, breit + 2, BODEN, -47, 0, 3, *Q, ohne="u")
        seite.kasten(-breit - 1.6, breit + 1.6, 36, 40, 0, 2.4, *ROT)
        for s in np.linspace(-breit + 8, breit - 8, 9):   # Kragsteine unter dem Wehrgang
            seite.kasten(s - 2.4, s + 2.4, 40, 46, 0, 4.4, *ROT, ohne="o")
        seite.kasten(-breit - 5, breit + 5, 46, krone + 4, 0, 5, *Q)
        oben = Seite(h, seite.richtung, breit + 5, w)
        _zinnen(h, oben, -breit - 5, breit + 5, krone + 4, 12, 7, Q, 6)
        h.aussen([seite.ort(-breit - 5, krone + 4, 5), seite.ort(breit + 5, krone + 4, 5), seite.ort(breit + 5, krone + 4, -22), seite.ort(-breit - 5, krone + 4, -22)], (0, 1, 0), *Q)
        if seite is not vorn:
            _ecksteine(seite, (-breit, breit), -47, 8, quer=k % 2 == 1)
    _zeltdach(h, 62, 62, krone + 9, 122, knick=6.0, maler=ziegel_ruhig)
    for seite in seiten:                                  # Wand unter dem Dach
        Seite(h, seite.richtung, 54, w).flaeche(-54, 54, krone + 4, krone + 8, *Q)
    _fahne(h, 0, 119, 146, 0, (168, 68, 52))

    # ---- Erkertürmchen an den vorderen Ecken
    for v in (-1, 1):
        x, z = v * breit, -breit
        _saeule(h, x, z, ((6, 1.5), (14, 6.0), (22, 11.5), (24, 12.4)), maler=rotstein, rampe="sandstein", seiten=10)
        _saeule(h, x, z, ((24, 11.4), (74, 11.4)), maler=quadermauer, rampe="quadermauer", seiten=10)
        _saeule(h, x, z, ((72, 12.6), (75, 13.4)), maler=rotstein, rampe="sandstein", seiten=10)
        _saeule(h, x, z, ((75, 14.6), (99, 0.2)), maler=ziegel_hell, rampe="schindel", seiten=10)
        _saeule(h, x, z, ((98, 0.6), (100, 1.7), (103, 0.2)), maler=gold, rampe="lampe", seiten=6)
        for seite, s in ((Seite(h, "n", breit + 11.2, w), -x), (Seite(h, "o" if v > 0 else "w", breit + 11.2, w), breit if v > 0 else -breit)):
            seite.kasten(s - 1.4, s + 1.4, 44, 60, 0, 0.3, dunkel, G, ohne="lrou")

    # ---- Tor mit Wappen
    m = -26.0
    _bogentuer(h, vorn, m - 14, m + 14, -56, -14, dick=6.0, stein=ROT)
    vorn.kasten(m - 22, m + 22, BODEN, -56, 0, 13, *ROT, ohne="u")
    vorn.flaeche(m - 11, m + 11, 8.6, 34.6, wappenschild((168, 68, 52), (40, 64, 92), _turmbild), "banner", aus=3.4, umriss=SCHILDFORM, schatten=0.1)
    vorn.flaeche(m - 12.2, m + 12.2, 7.4, 35.8, eisen, "eisen", aus=2.2, umriss=SCHILDFORM)
    _laterne(vorn, m - 25, 4)
    _laterne(vorn, m + 25, 4)

    # ---- Fenster
    _gitterfenster(vorn, 34, 7.5, -23, -1)
    for s in (8, 34, 58):
        vorn.kasten(s - 1.5, s + 1.5, 12, 28, 0, 0.4, dunkel, G, ohne="lrou")
        vorn.kasten(s - 4, s + 4, 28, 31, 0, 1.6, *ROT)
    for seite in (ost, hinten, west):
        for s in (-36, 36):
            _gitterfenster(seite, s, 7.5, -23, -1)
        for s in (-46, 0, 46):
            seite.kasten(s - 1.5, s + 1.5, 10, 26, 0, 0.4, dunkel, G, ohne="lrou")
            seite.kasten(s - 4, s + 4, 26, 29, 0, 1.6, *ROT)

    # ---- Hellebardenständer, Bank, Fass
    HB = (balken_rot, RB)
    for y in (-46, -31):
        vorn.kasten(44, 72, y, y + 2.4, 6, 8.4, *HB, ohne="")
    for s in (45, 71):
        vorn.kasten(s - 1.3, s + 1.3, BODEN, -28, 5.6, 8.8, *HB, ohne="u")
    for k, s in enumerate((50, 57.5, 65)):
        _hellebarde(h, vorn.ort(s, BODEN + 1, 11), vorn.ort(s + 0.6, 6 - 4 * (k % 2), 5))
    _bank(vorn, 4, 40, 4, HB)
    _fass(h, 62, -90, 8.0, 23)
    return h


# ---- Stadttor

def fallgatter(f, orte, rng):
    """Eisenbeschlagenes Fallgatter, ausgeschnitten"""
    y, x = np.mgrid[0:f.h, 0:f.b]
    bild = np.zeros((f.h, f.b, 4))
    weite = max(f.b / 11, 5)
    a = np.abs((x / weite) % 1 - 0.5)
    stab = a < 0.17
    quer = (y % 13 < 3) & (y < f.h - 9)
    spitze = f.h - y > 9 * a / 0.17 * 0.8
    bild[quer] = (70, 48, 30, 1)
    bild[quer & (y % 13 == 0)] = (112, 80, 52, 1)
    bild[stab & spitze] = (86, 60, 38, 1)
    bild[stab & spitze & ((x / weite) % 1 < 0.42)] = (124, 90, 58, 1)
    bild[f.h - 9:][(stab & spitze)[f.h - 9:]] = (*STAHL, 1)
    return bild


def tor_a() -> Haus:
    """Stadttor: Durchfahrt aus dunklen Quadern mit Rundbogen und hochgezogenem Fallgatter, darüber die Wachstube aus Fachwerk
    unter einem Zeltdach; das Wappen der Stadt über beiden Bögen"""
    h = Haus("tor_a", 139)
    T = (tormauer, "tormauer")
    HB = (balken_rot, RB)
    w = balken_rot
    r, kaempfer, decke, breit, tief = 50.0, -14.0, 44.0, 84.0, 74.0
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=RB, **mehr)
    vorn, hinten = Seite(h, "n", tief, w), Seite(h, "s", tief, w)
    ost, west = Seite(h, "o", breit, w), Seite(h, "w", breit, w)
    winkel = np.linspace(np.pi, 0, 13)

    # ---- Mauerwerk mit dem Bogen, vorn und hinten gleich
    for seite in (vorn, hinten):
        for s0, s1 in ((-breit, -r), (r, breit)):
            seite.flaeche(s0, s1, BODEN, decke, *T)
        raus = np.array(seite.ort(0, 0, 1)) - np.array(seite.ort(0, 0, 0))
        for a, c in zip(winkel, winkel[1:]):
            (sa, ya), (sb, yb) = [(r * np.cos(v), kaempfer + r * np.sin(v)) for v in (a, c)]
            oben = lambda y: (decke - y) / (decke - kaempfer)
            seite.flaeche(sa, sb, kaempfer, decke, *T, umriss=[(0, 0), (1, 0), (1, oben(yb)), (0, oben(ya))])
        _bogenring(seite, 0, kaempfer, r - 0.5, r + 8, 3.0, unten=BODEN, teile=13, stein=ROT, hinten=-8)
        for v in (-1, 1):                                 # Prellsteine
            x, _, z = seite.ort(v * (r + 5), 0, 6)
            _saeule(h, x, z, ((BODEN, 6), (-44, 4.4), (-40, 2.0)), maler=rotstein, rampe="sandstein", seiten=7)
            _laterne(seite, v * (r + 20), 0)
            seite.kasten(v * 69 - 1.6, v * 69 + 1.6, 14, 32, 0, 0.4, dunkel, G, ohne="lrou")
        seite.kasten(-breit - 1.5, breit + 1.5, decke - 4, decke, 0, 3, *ROT)
    for seite in (ost, west):
        seite.flaeche(-tief, tief, BODEN, decke, *T)
        seite.kasten(-tief - 1.5, tief + 1.5, decke - 4, decke, 0, 3, *ROT)
    # Durchfahrt: Wände, Gewölbe, Fallgatter, offene Torflügel
    for v in (-1, 1):
        h.aussen([(v * r, kaempfer, -tief), (v * r, kaempfer, tief), (v * r, BODEN, tief), (v * r, BODEN, -tief)], (-v, 0, 0), *T)
        fluegel = Seite(h, "w" if v > 0 else "o", -r, w)
        s0, s1 = (-tief + 26, -tief + 72) if v > 0 else (tief - 72, tief - 26)
        fluegel.kasten(s0, s1, -58, 12, 1.0, 4.0, w, RB, ohne="")
        for y in (-46, -20, 4):
            fluegel.kasten(s0 + 1, s1 - 1, y, y + 3.4, 4.0, 4.8, eisen, "eisen", ohne="")
    for a, c in zip(winkel, winkel[1:]):
        (xa, ya), (xb, yb) = [(r * np.cos(v), kaempfer + r * np.sin(v)) for v in (a, c)]
        h.aussen([(xa, ya, -tief), (xa, ya, tief), (xb, yb, tief), (xb, yb, -tief)], (-(xa + xb) / 2, kaempfer - (ya + yb) / 2, 0), *T)
    for zu in (-1, 1):
        h.aussen([(-41, 34, -52), (41, 34, -52), (41, 6, -52), (-41, 6, -52)], (0, 0, zu), fallgatter, "stirn", schnitt=True, schatten=0.4)

    # ---- Wachstube: vorkragendes Fachwerk
    y0, y1 = decke + 2, 88.0
    oben = {r_: Seite(h, r_, (tief if r_ in "ns" else breit) + 5, w) for r_ in "nosw"}
    for r_, seite in oben.items():
        halb = (breit if r_ in "ns" else tief) + 5
        for s in np.linspace(-halb + 6, halb - 6, 9):
            seite.kasten(s - 2.6, s + 2.6, decke - 5, decke + 1, -5, 1.6, *HB, ohne="", vorn=(stirnholz, "stirn"))
        seite.flaeche(-halb, halb, y0, y1, kalkputz, "putz")
        b(seite, -halb, y0 + 2, halb, y0 + 2, dick=6, tief=2.6)
        b(seite, -halb, y1 - 3, halb, y1 - 3, dick=6, tief=2.6)
        b(seite, -halb, 63.5, halb, 63.5, dick=4.4, tief=1.8)
        pfosten = (-halb + 2.6, -halb * 0.40, halb * 0.40, halb - 2.6)
        for s in pfosten:
            b(seite, s, y0 + 5, s, y1 - 6, dick=5, tief=2.2)
        for v in (-1, 1):
            b(seite, v * (halb - 6), y0 + 6, v * halb * 0.46, 61, dick=4, tief=1.5)
            _gastfenster(seite, v * halb * 0.70, 7.5, 67, 80, laeden=9.0 if r_ in "ns" else 0.0, scheiben=(2, 2))
        if r_ in "ns":
            seite.flaeche(-13, 13, 50, 82, wappenschild((168, 68, 52), (40, 64, 92), _turmbild), "banner", aus=4.6, umriss=SCHILDFORM, schatten=0.1)
            seite.flaeche(-14.4, 14.4, 48.4, 83.4, eisen, "eisen", aus=3.2, umriss=SCHILDFORM)
        else:
            _gastfenster(seite, 0, 7.5, 67, 80, scheiben=(2, 2))
    h.aussen([(-breit - 5, y0 - 1, -tief - 5), (breit + 5, y0 - 1, -tief - 5), (breit + 5, y0 - 1, tief + 5), (-breit - 5, y0 - 1, tief + 5)], (0, -1, 0), *HB)
    _zeltdach(h, breit + 13, tief + 13, y1 + 1, 164, knick=9.0, maler=ziegel_hell, holz=w, rampe=RB)
    _fahne(h, 0, 161, 188, 0, (52, 84, 124))
    return h


# ---- Bordell

def vorhangfenster(f, orte, rng):
    """Dunkles Fenster hinter gerafften roten Vorhängen, Sprossen davor"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b]
    u, v = np.abs((x + 0.5) / b * 2 - 1), (y + 0.5) / h
    farbe = einfaerben(0.20 + 0.12 * (1 - v), (12, 14, 20), (92, 100, 116))
    stoff = u > np.where(v < 0.62, 0.10 + 0.72 * (v / 0.62) ** 1.6, 0.82 - 0.35 * (v - 0.62) / 0.38)
    falten = einfaerben(0.52 + 0.30 * np.sin(u * 17 + v * 2.0), (76, 20, 16), (196, 80, 64))
    farbe[stoff] = falten[stoff]
    farbe[(v > 0.60) & (v < 0.66) & stoff] = (200, 148, 40)
    farbe[:, b // 2 - 1:b // 2 + 1] = farbe[h // 2 - 1:h // 2 + 1] = (112, 60, 42)
    farbe[:2] *= 0.6
    return farbe


def rosenschild(f, orte, rng):
    """Schild mit einer roten Rose"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b] + 0.5
    farbe = einfaerben(0.55 + 0.12 * _flecken(orte), (22, 32, 14), (62, 92, 26)) * 0.62
    if min(h, b) < 14:
        return einfaerben(np.full((h, b), 0.4), (52, 24, 16), (150, 80, 56))
    e = h / 34.0
    mx, my = b / 2, h * 0.40
    for x1, y1 in ((mx, h * 0.95),):
        farbe[_strecke(x, y, mx, my, x1, y1) < 1.3 * e] = (106, 140, 52)
    for v in (-1, 1):
        d = np.hypot((x - mx - v * 7 * e) / 1.7, (y - h * 0.78 + v * (x - mx - v * 7 * e) * 0.35) / 0.9)
        farbe[d < 3.1 * e] = (62, 92, 26)
        farbe[d < 1.8 * e] = (106, 140, 52)
    ab, w = np.hypot(x - mx, y - my), np.arctan2(y - my, x - mx)
    rand = (9.6 + 1.2 * np.cos(5 * w)) * e
    farbe[ab < rand + 1] = (76, 20, 16)
    farbe[ab < rand] = (168, 68, 52)
    spirale = np.sin(ab / e * 1.35 - w * 1.0)
    farbe[(ab < rand) & (spirale > 0.55)] = (108, 32, 24)
    farbe[(ab < rand) & (spirale < -0.62)] = (196, 100, 80)
    farbe[ab < 1.6 * e] = (108, 32, 24)
    farbe[[0, 1, h - 1, h - 2]] = farbe[:, [0, 1, b - 1, b - 2]] = (200, 148, 40)
    farbe[0] = farbe[:, 0] = (248, 224, 136)
    return farbe


def rosenranke(f, orte, rng):
    """Kletterrosen, ausgeschnitten"""
    h, b = f.h, f.b
    bild = np.zeros((h, b, 4))
    y, x = np.mgrid[0:h, 0:b]
    stamm = b * 0.5 + b * 0.16 * np.sin(np.arange(h) * 0.11)
    bild[np.abs(x - stamm[:, None]) < 1.2] = (80, 50, 30, 1)
    toene = ((32, 50, 14), (46, 70, 20), (62, 92, 26), (90, 122, 44))
    for _ in range(h * b // 16):
        j = int(rng.integers(h))
        weit = b * 0.40 * (0.55 + 0.45 * np.sin(j * 0.16 + 1.0))
        i = int(stamm[j] + rng.normal() * weit * 0.55)
        ton = toene[int(rng.integers(4))]
        for dj, di in ((0, 0), (0, 1), (1, 0), (1, 1), (0, 2)):
            if 0 <= j + dj < h and 0 <= i + di < b:
                bild[j + dj, i + di] = (*ton, 1)
    for _ in range(h * b // 210):
        j, i = int(rng.integers(2, max(3, h - 3))), 0
        i = int(np.clip(stamm[j] + rng.normal() * b * 0.20, 1, b - 4))
        bild[j:j + 3, i:i + 3] = (168, 56, 40, 1)
        bild[j, i] = bild[j + 1, i + 1] = (212, 120, 96, 1)
    return bild


def _rosenfenster(seite: Seite, m, halb, y0, y1, kasten=False):
    halb, y0, y1, _ = fenstermass(m, halb, y0, y1)
    seite.flaeche(m - halb, m + halb, y0, y1, vorhangfenster, "banner", aus=0.4, schatten=0.5)
    for s in (m - halb - 1.6, m + halb + 1.6):
        seite.balken(s, y0, s, y1, dick=3.2, tief=2.2, maler=balken_rot, rampe=RB)
    seite.kasten(m - halb - 4, m + halb + 4, y1, y1 + 3.8, 0, 3.0, balken_rot, RB)
    seite.kasten(m - halb - 4.6, m + halb + 4.6, y0 - 2.8, y0, 0, 3.8, balken_rot, RB)
    if kasten:
        seite.kasten(m - halb - 2, m + halb + 2, y0 - 9, y0 - 2.6, 0.6, 8, balken_rot, RB, ohne="o")
        seite.flaeche(m - halb - 4, m + halb + 4, y0 - 13, y0 + 4, blumen, "blumen", aus=8.6, schnitt=True, schatten=0.2)


def bordell_a() -> Haus:
    """Bordell „Zur Rose“: unten rosenroter Putz, oben Fachwerk hinter einem Holzbalkon mit roten Tüchern, geraffte Vorhänge,
    rote Laternen, Kletterrosen und das Schild mit der Rose"""
    h = Haus("bordell_a", 149)
    w = balken_rot
    HB, P = (balken_rot, RB), (rosenputz, "rosenputz")
    first, neigung = 104.0, 0.86
    hoehe = _dachteil(h, first, neigung, 0.0, (89, 89), -87, 86, False, 2.0, maler=ziegel_ruhig, holz=w, rampe=RB)
    _untersicht(h, hoehe, -87, -68, 89, (w, RB))
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=RB, **mehr)
    unter = lambda d: first - 3 - neigung * abs(d)
    vorn, hinten = Seite(h, "n", 68, w), Seite(h, "s", 76, w)
    ost, west = Seite(h, "o", 77, w), Seite(h, "w", 77, w)
    stock, traufe, kehl = 12.0, unter(77), 72.0
    halb = (first - 3 - kehl) / neigung

    # ---- Wände: unten Putz, oben Fachwerk
    for seite in (vorn, hinten):
        seite.flaeche(-77, 77, BODEN, stock, *P)
        teil = (kehl - traufe) / (kehl - stock)
        seite.flaeche(-77, 77, stock, kehl, kalkputz, "putz", umriss=[(0.5 - halb / 154, 0), (0.5 + halb / 154, 0), (1, teil), (1, 1), (0, 1), (0, teil)])
        seite.flaeche(-halb, halb, kehl, first - 3, kalkputz, "putz", umriss=[(0.5, 0), (1, 1), (0, 1)])
        b(seite, -77, stock + 2, 77, stock + 2, dick=7, tief=3.0)
        b(seite, -halb, kehl, halb, kehl, dick=5.4, tief=2.4)
        for v in (-1, 1):
            b(seite, v * 74, stock + 5, v * 74, traufe, dick=5.4, tief=2.2)
            b(seite, v * 13.4, kehl + 2, v * 13.4, unter(13.4) - 1, dick=4.4, tief=2.0)
        _rosenfenster(seite, 0, 7.5, 76.4, 91)
    for seite, s0, s1 in ((ost, -76, 68), (west, -68, 76)):
        seite.flaeche(s0, s1, BODEN, stock, *P)
        seite.flaeche(s0, s1, stock, traufe, kalkputz, "putz")
        b(seite, s0, stock + 2, s1, stock + 2, dick=7, tief=3.0)
        b(seite, s0, traufe - 1, s1, traufe - 1, dick=5, tief=2.4)
        m = (s0 + s1) / 2
        for k, s in enumerate(np.linspace(s0 + 3, s1 - 3, 5)):
            b(seite, s, stock + 5, s, traufe - 3, dick=5, tief=2.0)
        for v in (-1, 1):
            _rosenfenster(seite, m + v * 36, 7.5, -23, -1)
            b(seite, m + v * 66, stock + 6, m + v * 39, traufe - 4, dick=4, tief=1.5)
            _rosenfenster(seite, m + v * 17, 7.5, 17, 31.6)
    for v in (-1, 1):
        b(hinten, v * 26, stock + 5, v * 26, kehl - 2, dick=5, tief=2.2)
        _rosenfenster(hinten, v * 40, 7.5, -23, -1)
        _rosenfenster(hinten, v * 47, 7.5, 22, 44)
        b(hinten, v * 23, stock + 6, v * 3, kehl - 3, dick=4, tief=1.6)
    for seite, s0, s1 in ((vorn, -77, 77), (hinten, -77, 77), (ost, -76, 68), (west, -68, 76)):
        seite.kasten(s0 - 1, s1 + 1, BODEN, -48, 0, 2.2, feldstein, "feldstein", ohne="u")

    # ---- Erdgeschoss vorn: Tür unter dem Rosenschild, zwei Fenster
    m = -36.0
    _bogentuer(h, vorn, m - 14, m + 14, -56, -14, dick=5.4, stein=ROT)
    vorn.kasten(m - 20, m + 20, BODEN, -56, 0, 13, *ROT, ohne="u")
    for s in (10, 48):
        _rosenfenster(vorn, s, 7.5, -23, -1, kasten=True)
    for s in (m - 25, m + 25):                            # rote Laternen
        vorn.kasten(s - 0.6, s + 0.6, -10, -8.8, 0, 8, eisen, "eisen")
        x, _, z = vorn.ort(s, 0, 6.4)
        _saeule(h, x, z, ((-23, 1.6), (-21, 3.4), (-14, 3.8), (-11, 1.8)), maler=einfarbig((204, 84, 58)), rampe="banner", seiten=8)
        _saeule(h, x, z, ((-11.4, 2.4), (-9.6, 0.6)), maler=eisen, rampe="eisen", seiten=6)

    # ---- Oberes Geschoss vorn: Balkontür, Fenster, Balkon
    vorn.flaeche(-14, 14, stock, stock + 56, tuer, "tuerbild", aus=0.8)
    for v in (-1, 1):
        b(vorn, v * 16.4, stock, v * 13, kehl - 2, dick=4.6, tief=2.4)
        _rosenfenster(vorn, v * 43, 7.5, 24, 46)
        b(vorn, v * 59, stock + 6, v * 59, unter(59) - 1, dick=4.6, tief=2.2)
        b(vorn, v * 28, stock + 6, v * 28, kehl - 2, dick=4.6, tief=2.2)
    tief = 20.0
    vorn.kasten(-79, 79, stock - 4, stock - 0.4, 0, tief + 1, *HB, ohne="")
    for s in (-72, -36, 0, 29, 72):
        vorn.kasten(s - 2.4, s + 2.4, stock - 7.6, stock - 4, 0, tief - 1, *HB, ohne="o", vorn=(stirnholz, "stirn"))
    o = vorn.ort
    beide = lambda e, nach, *a, **mehr: [h.aussen(e, tuple(v * np.array(nach, float)), *a, **mehr) for v in (1, -1)]
    a = tief - 1.0
    for s0, s1 in ((-77, -26), (-26, 26), (26, 77)):
        beide([o(s0, stock + 15, a), o(s1, stock + 15, a), o(s1, stock, a), o(s0, stock, a)], (0, 0, -1), gelaender, RB, schnitt=True, schatten=0.25)
    for s in (-77, 77):
        beide([o(s, stock + 15, a), o(s, stock + 15, 0), o(s, stock, 0), o(s, stock, a)], (1, 0, 0), gelaender, RB, schnitt=True, schatten=0.25)
    vorn.kasten(-79, 79, stock + 14.4, stock + 16.6, a - 1.4, a + 1.4, *HB, ohne="")
    for s in (-77, -26, 26, 77):
        vorn.kasten(s - 1.9, s + 1.9, stock, unter(s) + 1, a - 1.9, a + 1.9, *HB, ohne="uo")
    # Tücher über der Brüstung, Schild davor
    tuch = lambda f, orte, rng: einfaerben(0.52 + 0.26 * np.sin(np.arange(f.b)[None] * 0.9) + np.zeros((f.h, f.b)), (76, 20, 16), (196, 80, 64))
    for s in (-52, 52):
        vorn.flaeche(s - 13, s + 13, stock + 2, stock + 17.4, tuch, "banner", aus=a + 1.7, schatten=0.3, umriss=[(0, 0), (1, 0), (1, 0.62), (0.75, 0.9), (0.5, 1), (0.25, 0.9), (0, 0.62)])
        vorn.kasten(s - 13, s + 13, stock + 16.6, stock + 17.6, a - 1.8, a + 1.8, tuch, "banner", ohne="u")
    vorn.kasten(-15, 15, stock - 6, stock + 22, a + 1.6, a + 3.6, *HB, ohne="", vorn=(rosenschild, "banner"))
    # Kletterrosen am linken Eck und über der Tür
    vorn.flaeche(-78, -58, BODEN, stock - 2, rosenranke, "blumen", aus=3.0, schnitt=True, schatten=0.3)
    vorn.flaeche(58, 78, BODEN, stock - 2, rosenranke, "blumen", aus=3.0, schnitt=True, schatten=0.3)
    ost.flaeche(50, 67, BODEN, 12, rosenranke, "blumen", aus=3.0, schnitt=True, schatten=0.3)

    # Schornstein
    h.quader((30, 58, 22), (45, 112, 36), backstein_alt, "backsteinalt", ohne="tu")
    h.quader((28.4, 112, 20.4), (46.6, 115, 37.6), *ROT)
    return h


# ---- Schweifgiebel, Obelisken, Steinfenster

def schnecke(f, orte, rng):
    """Eingerollte Volute"""
    y, x = np.mgrid[0:f.h, 0:f.b]
    u, v = (x + 0.5) / f.b * 2 - 1, (y + 0.5) / f.h * 2 - 1
    ab, w = np.hypot(u, v), np.arctan2(v, u)
    return einfaerben(0.62 + 0.24 * np.sin(ab * 9 - w), (92, 82, 58), (226, 214, 182))


def _bogenlauf(w0, y0, w1, y1, n=5):
    """Einwärts geschwungenes Stück der Giebelkontur"""
    return [(w1 + (w0 - w1) * (1 - np.sin(t)), y0 + (y1 - y0) * (1 - np.cos(t))) for t in np.linspace(0, np.pi / 2, n)]


def _schweifgiebel(h: Haus, seite: Seite, m, profil, dick, M, stein, haelften=(-1, 1)):
    """Freistehender Giebel mit geschwungener Kontur. `profil`: (halbe Breite, Höhe) von unten nach oben; `haelften`: nur eine
    Hälfte für Gebäude, die über zwei Felder gehen"""
    o = seite.ort
    raus = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    for (w0, y0), (w1, y1) in zip(profil, profil[1:]):
        for v in haelften:
            s = lambda w: m + v * w
            if y1 > y0 + 0.01:
                weit = max(w0, w1)
                for aus, zu in ((0.0, raus), (-dick, -raus)):
                    h.aussen([o(s(0), y1, aus), o(s(weit), y1, aus), o(s(weit), y0, aus), o(s(0), y0, aus)], zu, *M,
                        umriss=[(0, 0), (w1 / weit, 0), (w0 / weit, 1), (0, 1)])
            d = np.array([w1 - w0, y1 - y0])
            if np.hypot(*d) < 0.05:
                continue
            n = np.array([d[1], -d[0]]) / np.hypot(*d)    # nach außen und oben
            a, b = np.array([w0, y0]), np.array([w1, y1])
            a1, b1, a0, b0 = a + n * 1.0, b + n * 1.0, a - n * 2.4, b - n * 2.4
            quer = (np.array(o(1, 0, 0)) - np.array(o(0, 0, 0))) * v * n[0] + np.array([0, n[1], 0])
            h.aussen([o(s(a1[0]), a1[1], 1.6), o(s(b1[0]), b1[1], 1.6), o(s(b1[0]), b1[1], -dick - 1), o(s(a1[0]), a1[1], -dick - 1)], quer, *stein)
            for aus, zu in ((1.6, raus), (-dick - 1, -raus)):
                h.aussen([o(s(a1[0]), a1[1], aus), o(s(b1[0]), b1[1], aus), o(s(b0[0]), b0[1], aus), o(s(a0[0]), a0[1], aus)], zu, *stein)


def _volute(seite: Seite, s, y, r, aus=3.0, rampe="kalkstein"):
    """Schnecke am Fuß eines Schwungs"""
    a, b = np.array(seite.ort(s, y, 0.4)), np.array(seite.ort(s, y, aus))
    _rohr(seite.haus, ((tuple(a), r), (tuple(b), r)), schnecke, rampe, 10)
    seite.flaeche(s - r, s + r, y - r, y + r, schnecke, rampe, aus=aus, umriss=RUND)


def _obelisk(h: Haus, x, y, z, hoch, stein, kugel=True):
    b = hoch * 0.16
    h.quader((x - b, y, z - b), (x + b, y + hoch * 0.22, z + b), *stein, ohne="u")
    _saeule(h, x, z, ((y + hoch * 0.22, b * 1.15), (y + hoch * 0.88, b * 0.35)), maler=stein[0], rampe=stein[1], seiten=4)
    if kugel:
        k = y + hoch * 0.88
        _saeule(h, x, z, ((k - 0.4, 0.4), (k + 1.2, 1.7), (k + 3.0, 0.2)), maler=gold, rampe="lampe", seiten=6)


def _steinfenster(seite: Seite, m, halb, y0, y1, stein, giebel=False):
    """Fenster mit Gewände aus Werkstein, auf Wunsch mit kleinem Dreiecksgiebel"""
    halb, y0, y1, scheiben = fenstermass(m, halb, y0, y1)
    seite.flaeche(m - halb, m + halb, y0, y1, fensterglas(*scheiben), "glasbild", aus=0.4)
    for s in (m - halb - 1.6, m + halb + 1.6):
        seite.kasten(s - 1.6, s + 1.6, y0, y1, 0, 2.0, *stein, ohne="ou")
    seite.kasten(m - halb - 4.2, m + halb + 4.2, y1, y1 + 3.4, 0, 2.8, *stein)
    seite.kasten(m - halb - 4.6, m + halb + 4.6, y0 - 2.8, y0, 0, 3.6, *stein)
    if giebel:
        b = halb + 4.6
        seite.flaeche(m - b, m + b, y1 + 3.4, y1 + 9.4, *stein, aus=2.0, umriss=[(0.5, 0), (1, 1), (0, 1)])
        for v in (-1, 1):
            seite.balken(m + v * b, y1 + 3.8, m, y1 + 9.8, dick=2.0, tief=3.2, maler=stein[0], rampe=stein[1])


# ---- Patrizierhaus

KS = (werkstein, "kalkstein")


def patrizier_a() -> Haus:
    """Patrizierhaus nach Art der Hansestädte um 1600: Backstein mit hellen Werksteinbändern, geschweifter Giebel mit Voluten und
    Obelisken, rechts eine Utlucht, links das Portal hinter einem Beischlag (Terrasse mit Brüstung und Wangensteinen)"""
    h = Haus("patrizier_a", 151)
    B = (backstein_alt, "backsteinalt")
    w = balken
    breit, traufe, first, neigung = 74.0, 60.0, 128.0, 0.92
    _dachteil(h, first, neigung, 0.0, (82, 82), -66, 72, False, 1.4, offen=(-66, 72), maler=ziegel_ruhig, holz=w, rampe="balken")
    vorn, hinten = Seite(h, "n", 72, w), Seite(h, "s", 78, w)
    ost, west = Seite(h, "o", breit, w), Seite(h, "w", breit, w)
    profil = [(breit, 60), (breit, 68)] + _bogenlauf(68, 68, 50, 91) + [(50, 94), (45, 94)] + _bogenlauf(45, 94, 28, 117) + [(28, 120), (23, 120)] \
        + _bogenlauf(23, 120, 11, 135) + [(11, 138)] + [(11 * np.cos(t), 138 + 9 * np.sin(t)) for t in np.linspace(0.3, np.pi / 2, 5)]

    for seite, s0, s1 in ((vorn, -breit, breit), (hinten, -breit, breit), (ost, -78, 72), (west, -72, 78)):
        seite.flaeche(s0, s1, BODEN, 60, *B)
        seite.kasten(s0 - 1.6, s1 + 1.6, BODEN, -47, 0, 2.6, *KS, ohne="u")
        for y in (12.0,):
            seite.kasten(s0 - 1.2, s1 + 1.2, y, y + 4, 0, 2.0, *KS)
        if seite in (ost, west):
            seite.kasten(s0 - 1, s1 + 1, 54, 58, 0, 3.0, *KS)
        for ende in (s0, s1):                             # helle Ecksteine
            innen = 1 if ende == s0 else -1
            for k, y in enumerate((-45, -32, -19, -6, 20, 32, 44)):
                a, c = sorted((ende - innen * 1.2, ende + innen * (12 if k % 2 == 0 else 8)))
                seite.kasten(a, c, y, y + 6.5, 0, 1.4, *KS, ohne="ou")
    # ---- Giebel
    for seite in (vorn, hinten):
        _schweifgiebel(h, seite, 0, profil, 6, B, KS)
        for y, weit in ((60, breit), (90.6, 50), (116.6, 28)):
            seite.kasten(-weit - 1, weit + 1, y - 0.5, y + 3, 0, 2.6, *KS)
        for s in (-57.5, -18.5) if seite is vorn else (-48, -16, 16, 48):
            _steinfenster(seite, s, 7.5, 24, 46, KS)
        for s in (-28, 0, 28):
            _steinfenster(seite, s, 7.5, 66, 88, KS)
        _steinfenster(seite, 0, 7.5, 96, 110.6, KS)
        seite.flaeche(-4.6, 4.6, 124, 133.2, dunkel, G, aus=0.5, umriss=RUND)
        _bogenring(seite, 0, 128.6, 4.6, 7.0, 1.8, teile=10, rund=2 * np.pi, stein=KS)
        for v in (-1, 1):
            for s, y, r in ((62, 72.5, 4.8), (39, 98, 4.2), (19.5, 123.6, 3.4)):
                _volute(seite, v * s, y, r)
        for v in (-1, 1):
            for s, y in ((71, 69), (47.4, 95), (25.4, 121)):
                x, _, z = seite.ort(v * s, 0, -3)
                _obelisk(h, x, y, z, 17, KS)
        x, _, z = seite.ort(0, 0, -3)
        _obelisk(h, x, 147, z, 14, KS)
        for s, y in ((-34, 53), (0, 53), (34, 53)):   # Maueranker
            if seite is hinten:
                seite.balken(s, y - 4, s, y + 4, dick=1.4, tief=1.2, maler=eisen, rampe="eisen")
                seite.balken(s - 2.6, y - 2.6, s + 2.6, y + 2.6, dick=1.2, tief=1.0, maler=eisen, rampe="eisen")

    # ---- Portal
    m = -38.0
    _bogentuer(h, vorn, m - 14, m + 14, -54, -12, dick=5.4, stein=KS)
    for v in (-1, 1):
        x, _, z = vorn.ort(m + v * 23.6, 0, 4.0)
        vorn.kasten(m + v * 23.6 - 4, m + v * 23.6 + 4, -54, -46, 0, 8.4, *KS, ohne="u")
        _saeule(h, x, z, ((-46, 3.3), (-44.6, 2.6), (1, 2.2), (2.4, 3.4), (5, 3.6)), maler=werkstein, rampe="kalkstein", seiten=8)
    vorn.kasten(m - 29, m + 29, 5, 10, 0, 8.6, *KS, ohne="")
    vorn.kasten(m - 30.4, m + 30.4, 10, 12.4, 0, 10, *KS, ohne="")
    vorn.flaeche(m - 27, m + 27, 12.4, 23, *KS, aus=3.0, umriss=[(0.5, 0), (1, 1), (0, 1)])
    for v in (-1, 1):
        vorn.balken(m + v * 29.6, 13.2, m, 24.6, dick=2.8, tief=7, maler=werkstein, rampe="kalkstein")
    vorn.flaeche(m - 6, m + 6, 28, 42, wappenschild((40, 64, 92), (212, 204, 184), _schiffbild), "banner", aus=2.4, umriss=SCHILDFORM, schatten=0.1)
    vorn.flaeche(m - 6.9, m + 6.9, 27.2, 42.8, eisen, "eisen", aus=1.2, umriss=SCHILDFORM)
    # Beischlag
    vorn.kasten(m - 36, m + 36, BODEN, -54, 0, 21, *KS, ohne="u")
    vorn.kasten(m - 14, m + 14, BODEN, -57, 21, 26, *KS, ohne="u")
    for v in (-1, 1):
        s0, s1 = sorted((m + v * 16, m + v * 36))
        vorn.kasten(s0, s1, -54, -37, 18, 20.4, *KS, ohne="u")
        vorn.kasten(s0 - 0.8, s1 + 0.8, -37, -35, 17, 21.4, *KS, ohne="")
        t0, t1 = sorted((m + v * 33.6, m + v * 36))
        vorn.kasten(t0, t1, -54, -37, 0, 18, *KS, ohne="uv")
        vorn.kasten(t0 - 0.8, t1 + 0.8, -37, -35, 0, 18, *KS, ohne="v")
        x, _, z = vorn.ort(m + v * 17, 0, 19.4)
        _saeule(h, x, z, ((-54, 3.2), (-33, 3.0), (-32, 3.8), (-29.6, 3.8), (-28, 1.4), (-25.6, 2.8), (-23.2, 2.8), (-21.4, 0.2)), maler=werkstein, rampe="kalkstein", seiten=8)

    # ---- Utlucht: vorspringender Standerker über zwei Geschosse
    u0, u1, tief, hoch = 12.0, 68.0, 17.0, 47.0
    vorn.kasten(u0, u1, BODEN, hoch, 0, tief, *B, ohne="uo")
    front = Seite(h, "n", 72 + tief, w)
    vorn.kasten(u0 - 1.6, u1 + 1.6, BODEN, -47, 0, tief + 2.2, *KS, ohne="u")
    vorn.kasten(u0 - 1.4, u1 + 1.4, 12, 16, 0, tief + 2, *KS, ohne="")
    vorn.kasten(u0 - 2, u1 + 2, hoch, hoch + 4, 0, tief + 3, *KS, ohne="")
    um = (u0 + u1) / 2
    for y0 in (-23.0, 22.0):
        y1 = y0 + 21.9
        for v in (-1, 0, 1):
            front.flaeche(um + v * 17.4 - 7.5, um + v * 17.4 + 7.5, y0, y1, fensterglas(2, 3), "glasbild", aus=0.4)
        for s in (-26.1, -8.7, 8.7, 26.1):
            front.kasten(um + s - 1.2, um + s + 1.2, y0, y1, 0, 2.2, *KS, ohne="ou")
        front.kasten(um - 27.6, um + 27.6, y1, y1 + 3, 0, 3.0, *KS)
        front.kasten(um - 27.6, um + 27.6, y0 - 3, y0, 0, 3.6, *KS)
    aufsatz = [(20, hoch + 4), (20, hoch + 5)] + _bogenlauf(20, hoch + 5, 9, hoch + 12, 4) + [(9 * np.cos(t), hoch + 12 + 5 * np.sin(t)) for t in np.linspace(0.3, np.pi / 2, 4)]
    _schweifgiebel(h, front, um, aufsatz, 4, KS, KS)
    for v in (-1, 1):
        x, _, z = front.ort(um + v * 26, 0, -2)
        _obelisk(h, x, hoch + 4, z, 12, KS)
    _laterne(vorn, -72, 2)

    # ---- Seiten
    for seite, sm in ((ost, -3), (west, 3)):
        for y0, y1 in ((-23, -1), (24, 46)):
            for s in (-48, -16, 16, 48):
                _steinfenster(seite, sm + s, 7.5, y0, y1, KS)
    for s in (-48, -16, 16, 48):
        _steinfenster(hinten, s, 7.5, -23, -1, KS)
    h.quader((36, 92, 24), (50, 136, 38), *B, ohne="tu")
    h.quader((34.4, 136, 22.4), (51.6, 139, 39.6), *KS)
    return h


def _schiffbild(farbe, u, v):
    """Kogge auf Wellen"""
    rumpf = (v > 0.12) & (v < 0.42) & (np.abs(u) < 0.62 - 0.5 * np.maximum(v - 0.12, 0))
    farbe[rumpf] = (160, 108, 24)
    farbe[(np.abs(u) < 0.05) & (v > -0.72) & (v < 0.14)] = (112, 72, 12)
    farbe[(np.abs(u) < 0.40 - 0.10 * v) & (v > -0.56) & (v < 0.02)] = (236, 226, 202)
    farbe[(np.abs(u) < 0.08) & (v > -0.56) & (v < 0.02)] = (168, 68, 52)
    farbe[(v > 0.40 + 0.05 * np.sin(u * 16)) & (v < 0.52 + 0.05 * np.sin(u * 16))] = (104, 140, 180)


# ---- Magistrat (zwei Felder)

class Haelfte:
    """Eine Längsseite eines Gebäudes, das über zwei Felder geht: `t` läuft von der Fuge (x = +86) nach außen; `v`: Richtung auf der
    Wand. Die Rückseite des einen Feldes und die Vorderseite des anderen ergeben zusammen die ganze Fassade"""

    def __init__(self, seite: Seite):
        self.seite = seite
        self.v = 1 if seite.richtung == "n" else -1
        self.fuge = -86.0 * self.v

    def s(self, t):
        return self.fuge + self.v * t

    def flaeche(self, t0, t1, *a, umriss=None, **mehr):
        if umriss and self.v < 0:
            umriss = [(1 - u, y) for u, y in umriss][::-1]
        self.seite.flaeche(*sorted((self.s(t0), self.s(t1))), *a, umriss=umriss, **mehr)

    def kasten(self, t0, t1, *a, ohne="", **mehr):
        if self.v < 0:
            ohne = ohne.translate(str.maketrans("lr", "rl"))
        self.seite.kasten(*sorted((self.s(t0), self.s(t1))), *a, ohne=ohne, **mehr)

    def viertelbogen(self, kaempfer, r0, r1, aus, stein, hinten=0.0, teile=6):
        start = np.pi / 2 if self.v > 0 else np.pi
        _bogenring(self.seite, self.fuge, kaempfer, r0, r1, aus, teile=teile, rund=np.pi / 2, start=start, hinten=hinten, stein=stein)


def uhrhaelfte(rechts):
    """Eine Hälfte des Zifferblatts (zehn Minuten vor zwei); `rechts`: die Hälfte rechts der Fuge"""
    def malen(f, orte, rng):
        y, x = np.mgrid[0:f.h, 0:f.b]
        u, v = (x + 0.5) / f.b, (y + 0.5) / f.h * 2 - 1
        u = u if rechts else u - 1
        ab, w = np.hypot(u, v), np.arctan2(u, -v)
        farbe = np.where((ab > 0.66)[..., None], (40, 64, 92), (236, 226, 202)).astype(float)
        stunde = np.abs((w / (np.pi / 6) + 0.5) % 1 - 0.5) * (np.pi / 6) * ab
        farbe[(ab > 0.72) & (ab < 0.88) & (stunde < 0.045)] = (248, 224, 136)
        farbe[ab > 0.92] = (200, 148, 40)
        for winkel, lang, dick in ((np.radians(-60), 0.62, 0.045), (np.radians(55), 0.42, 0.06)):
            farbe[_strecke(u, v, 0, 0, lang * np.sin(winkel), -lang * np.cos(winkel)) < dick] = (34, 40, 46)
        farbe[ab < 0.09] = (160, 108, 24)
        return farbe
    return malen


def anschlag(f, orte, rng):
    """Brett mit Bekanntmachungen"""
    h, b = f.h, f.b
    farbe = einfaerben(0.42 + 0.1 * _flecken(orte), (48, 30, 16), (128, 88, 50))
    if min(h, b) < 16:
        return farbe
    zug = np.random.default_rng(12)
    for x0, y0, bx, hy in ((0.08, 0.10, 0.36, 0.52), (0.54, 0.08, 0.36, 0.40), (0.56, 0.56, 0.30, 0.34), (0.14, 0.70, 0.30, 0.22)):
        i0, i1, j0, j1 = int(x0 * b), int((x0 + bx) * b), int(y0 * h), int((y0 + hy) * h)
        farbe[j0:j1, i0:i1] = (228, 216, 180)
        farbe[j1 - 1, i0:i1] = farbe[j0:j1, i1 - 1] = (172, 156, 120)
        for j in range(j0 + 3, j1 - 2, 3):
            farbe[j, i0 + 2:i1 - 2 - int(zug.integers(0, 4))] = (120, 104, 78)
        farbe[j0 + 1, (i0 + i1) // 2] = (168, 56, 40)
    farbe[[0, h - 1]] = farbe[:, [0, b - 1]] = (76, 48, 24)
    return farbe


def _rund(h: Haus, x, z, stufen, von, bis, teile, maler, rampe):
    """Teil einer Säule: Winkel `von` bis `bis` (Grad, 0 = −z, 90 = +x)"""
    punkt = lambda w, y, r: (x + r * np.sin(w), y, z - r * np.cos(w))
    winkel = np.radians(np.linspace(von, bis, teile + 1))
    for a, b in zip(winkel, winkel[1:]):
        m = (a + b) / 2
        for (y0, r0), (y1, r1) in zip(stufen, stufen[1:]):
            h.aussen([punkt(a, y1, r1), punkt(b, y1, r1), punkt(b, y0, r0), punkt(a, y0, r0)], (np.sin(m), (r0 - r1) / max(abs(y1 - y0), 0.1), -np.cos(m)), maler, rampe)


def kupfer(f, orte, rng):
    """Grün angelaufenes Kupferblech in Bahnen"""
    farbe = einfaerben(0.60 + 0.16 * _flecken(orte * 1.4), (44, 64, 54), (142, 172, 146))
    if f.b > 5:
        farbe[:, 0] *= 0.72
    return farbe


def magistrat_a() -> Haus:
    """Halbes Rathaus: zwei Felder nebeneinander ergeben das ganze Gebäude. In der Mitte das große Portal mit Freitreppe unter einem
    geschweiften Zwerchgiebel mit Uhr, daneben Lauben aus rotem Stein mit den Anschlägen, über der Mitte ein Türmchen mit
    welscher Haube"""
    h = Haus("magistrat_a", 157)
    w = balken
    P = (ockerputz, "ockerputz")
    aussen, tief, traufe, first = -76.0, 72.0, 62.0, 122.0
    neigung = (first - traufe) / tief
    hoehe = _dachteil(h, first, neigung, 0.0, (80, 80), -70, 86, True, 0.0, offen=(-70, 86), maler=ziegel_ruhig, holz=w, rampe="balken")

    # ---- Außengiebel
    west = Seite(h, "w", 76, w)
    west.flaeche(-tief, tief, BODEN, 62, *P)
    profil = [(tief, 62), (tief, 68)] + _bogenlauf(66, 68, 47, 90) + [(47, 93), (42, 93)] + _bogenlauf(42, 93, 24, 116) + [(24, 119), (20, 119)] \
        + _bogenlauf(20, 119, 9, 131) + [(9 * np.cos(t), 131 + 7 * np.sin(t)) for t in np.linspace(0.3, np.pi / 2, 4)]
    _schweifgiebel(h, west, 0, profil, 6, P, ROT)
    for y, weit in ((60, tief), (89.4, 47), (115.4, 24)):
        west.kasten(-weit - 1, weit + 1, y, y + 3.4, 0, 2.6, *ROT)
    for v in (-1, 1):
        for s, y, r in ((60, 72.4, 4.6), (37, 97, 4.0)):
            _volute(west, v * s, y, r, rampe="sandstein")
        for s, y in ((69, 69), (44.4, 94)):
            _obelisk(h, -73, y, v * s, 16, ROT)
    _obelisk(h, -73, 137, 0, 13, ROT)
    west.kasten(-tief - 1.2, tief + 1.2, 4, 9, 0, 2.4, *ROT)
    west.kasten(-tief - 2, tief + 2, BODEN, -48, 0, 2.6, *ROT, ohne="u")
    for s in (-48, -16, 16, 48):
        _steinfenster(west, s, 7.5, -23, -1, ROT)
        _steinfenster(west, s, 7.5, 24, 46, ROT)
    for s in (-26, 0, 26):
        _steinfenster(west, s, 6, 68, 83, ROT)
    _steinfenster(west, 0, 5.5, 96, 109, ROT)
    _ecksteine(west, (-tief, tief), -48, 5, quer=True)
    _ecksteine(west, (-tief, tief), 9, 5, quer=True)

    # ---- Längsseiten, beide gleich
    for seite in (Seite(h, "n", tief, w), Seite(h, "s", tief, w)):
        f = Haelfte(seite)
        lang = 162.0
        f.flaeche(0, lang, 9, traufe, *P)
        f.kasten(0, lang + 1.2, 4, 9, 0, 3.4, *ROT, ohne="l")
        f.kasten(0, lang + 1.2, 56, 60, 0, 3.6, *ROT, ohne="l")
        _ecksteine(seite, (76.0 * f.v,), 9, 5)
        # Laubengang: Pfeiler und Bögen aus rotem Stein vor der Wand
        r, kaempfer, vor = 14.5, -12.5, 9.0
        mitten = (50.0, 88.0, 126.0)
        f.flaeche(0, lang, BODEN, 4, *P)
        grenzen = [26.0] + [t for m in mitten for t in (m - r, m + r)] + [lang + 1]
        raus = np.array(seite.ort(0, 0, 1)) - np.array(seite.ort(0, 0, 0))
        S = (quaderrot, "sandstein")
        for a, b in zip(grenzen[::2], grenzen[1::2]):
            f.kasten(a, b, BODEN, 4, 0, vor, *S, ohne="uo")
            f.kasten(a - 1, b + 1, kaempfer - 2, kaempfer + 1, 0, vor + 1.2, *ROT, ohne="")
        for m in mitten:
            sm = f.s(m)
            for a, b in zip(np.linspace(np.pi, 0, 9), np.linspace(np.pi, 0, 9)[1:]):
                (xa, ya), (xb, yb) = [(sm + r * np.cos(q), kaempfer + r * np.sin(q)) for q in (a, b)]
                oben = lambda y: (4 - y) / (4 - kaempfer)
                seite.flaeche(xa, xb, kaempfer, 4, *S, aus=vor, umriss=[(0, 0), (1, 0), (1, oben(yb)), (0, oben(ya))])
            _bogenring(seite, sm, kaempfer, r - 0.4, r + 4.6, vor + 1.4, teile=9, stein=ROT, hinten=0)
            seite.kasten(sm - 2.6, sm + 2.6, kaempfer + r - 1, 4, vor, vor + 2.8, *ROT, ohne="o")
        f.kasten(26, lang + 2.4, 4, 7, 0, vor + 2.4, *ROT, ohne="")
        # Anschlagbrett im ersten Bogen, Fenster in den anderen
        sm = f.s(mitten[0])
        seite.kasten(sm - 12, sm + 12, -34, -4, 0, 2.4, balken_rot, RB, ohne="", vorn=(anschlag, "waren"))
        for m in mitten[1:]:
            _steinfenster(seite, f.s(m), 7.5, -26, -4, ROT)

        # Portal in der Mitte
        rp, kp = 19.0, -19.0
        viertel = [(np.cos(q), (rp - rp * np.sin(q)) / (kp + rp + 56)) for q in np.linspace(np.pi / 2, 0, 7)]
        f.kasten(0, 26, BODEN, 9, 0, 11, *S, ohne="uol")
        f.flaeche(0, rp, -56, kp + rp, tuer, "tuerbild", aus=11.6, umriss=viertel + [(1, 1), (0, 1)])
        f.viertelbogen(kp, rp, rp + 5.4, 15, ROT, hinten=11)
        f.kasten(rp, rp + 5.4, -56, kp, 11, 15, *ROT, ohne="ou")
        f.kasten(0, 2.8, kp + rp - 1, 6, 11, 17, *ROT, ohne="l")
        f.kasten(0, 29, 5, 9, 0, 17, *ROT, ohne="l")
        for stufe, (aus, y) in enumerate(((25, -56),)):
            f.kasten(0, 26 + stufe * 1.5, BODEN, y, 0, aus, *ROT, ohne="ul")
        _laterne(seite, f.s(31), -4, vor)
        # Balkon über dem Portal, Banner an seinen Seiten
        f.kasten(0, 28, 9, 11.4, 0, 18, *ROT, ohne="l")
        for k in range(5):
            x, _, z = seite.ort(f.s(3 + k * 5.6), 0, 16)
            _saeule(h, x, z, ((11.4, 1.4), (14, 2.1), (17, 1.2), (20, 1.7)), maler=rotstein, rampe="sandstein", seiten=6)
        f.kasten(0, 28, 20, 22.4, 14, 18.4, *ROT, ohne="l")
        f.kasten(25.4, 28, 11.4, 22.4, 0, 18, *ROT, ohne="ou")
        # Fenster im Obergeschoss
        for t in (17, 50, 88, 126):
            _steinfenster(seite, f.s(t), 7.5, 24, 46, ROT, giebel=t > 20)

        # Zwerchgiebel mit Uhr
        zwerch = [(45, 60), (45, 66)] + _bogenlauf(40, 66, 28, 86) + [(28, 89), (24, 89)] + _bogenlauf(24, 89, 14, 107) + [(14, 110), (11, 110)] \
            + [(11 * np.cos(q), 112 + 9 * np.sin(q)) for q in np.linspace(0, np.pi / 2, 5)]
        vorne = Seite(h, seite.richtung, tief + 1.5, w)
        _schweifgiebel(h, vorne, f.fuge, zwerch, 5, P, ROT, haelften=(f.v,))
        g = Haelfte(vorne)
        g.kasten(0, 46, 60, 63.4, 0, 3.2, *ROT, ohne="l")
        g.kasten(0, 29, 85.6, 89, 0, 2.6, *ROT, ohne="l")
        _steinfenster(vorne, f.s(15), 6.2, 66, 80, ROT)
        ru = 10.5
        halbrund = [(np.sin(q), 0.5 - 0.5 * np.cos(q)) for q in np.linspace(0, np.pi, 11)]
        g.flaeche(0, ru, 101 - ru, 101 + ru, uhrhaelfte(f.v > 0), "banner", aus=2.4, umriss=halbrund, schatten=0.1)
        _bogenring(vorne, f.fuge, 101, ru, ru + 2.2, 3.4, teile=10, rund=np.pi, start=np.pi / 2 if f.v > 0 else 3 * np.pi / 2, stein=ROT)
        for t, y, rr in ((35.5, 70, 4.2), (20.6, 92.6, 3.6)):
            _volute(vorne, f.s(t), y, rr, rampe="sandstein")
        for t, y in ((42.6, 67), (26, 90)):
            x, _, z = vorne.ort(f.s(t), 0, -2.5)
            _obelisk(h, x, y, z, 14, ROT)
        # Dach des Zwerchhauses bis zum Hauptdach
        d = -1 if seite.richtung == "n" else 1
        o = lambda t, y, a: (86 - t, y, d * a)
        spitze, unten = 104.0, 62.0
        lage = lambda y: (first - y) / neigung            # Abstand vom First, wo das Hauptdach die Höhe y hat
        h.aussen([o(0, spitze, tief - 3), o(0, spitze, lage(spitze)), o(42, unten, lage(unten)), o(42, unten, tief - 3)], (-1, 1, 0), ziegel_ruhig, "schindel", schatten=0.8)

    # ---- Türmchen über der Mitte, halb
    x, z = 86.0, 0.0
    R = lambda stufen, maler, rampe: _rund(h, x, z, stufen, -180, 0, 4, maler, rampe)
    R(((first - 14, 15), (first + 6, 15)), *P)
    R(((first + 6, 17), (first + 8.6, 17)), rotstein, "sandstein")
    R(((first + 8.6, 12.6), (first + 24, 12.6)), dunkel, G)
    for w0 in (-180, -135, -90, -45, 0):
        q = np.radians(w0)
        px, pz = x + 13 * np.sin(q), z - 13 * np.cos(q)
        h.quader((px - 1.6, first + 8.6, pz - 1.6), (min(px + 1.6, 86), first + 24, pz + 1.6), *ROT, ohne="tu")
    R(((first + 24, 16.4), (first + 26, 16.8)), rotstein, "sandstein")
    R(((first + 26, 17.4), (first + 30, 16.2), (first + 36, 13.4), (first + 41, 8), (first + 45, 4), (first + 48, 3.6), (first + 51, 5.0), (first + 54, 3.4), (first + 57, 1.2), (first + 68, 0.4)), kupfer, "kupfer")
    R(((first + 66, 0.4), (first + 68, 2.4), (first + 70.4, 0.2)), gold, "lampe")
    return h


# ---- Ordensburg der Grauen Stäbe (vier Felder)

def _spitzbogen(seite: Seite, m, halb, y0, kaempfer, fuellung, stein, dick=3.0, aus=1.8, tief=0.3):
    """Spitzbogige Öffnung oder Blende mit Gewände"""
    links = [(m + halb + 2 * halb * np.cos(q), kaempfer + 2 * halb * np.sin(q)) for q in np.linspace(np.pi, 2 * np.pi / 3, 5)]
    punkte = links + [(2 * m - s, y) for s, y in links[::-1][1:]]
    oben = kaempfer + halb * np.sqrt(3)
    seite.flaeche(m - halb, m + halb, y0, oben, *fuellung, aus=tief, umriss=[((s - m + halb) / (2 * halb), (oben - y) / (oben - y0)) for s, y in punkte] + [(1, 1), (0, 1)])
    if not dick:
        return
    h, o = seite.haus, seite.ort
    raus = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    faktor = (halb + dick) / halb
    weit = [(m + (s - m) * faktor, kaempfer + (y - kaempfer) * faktor) for s, y in punkte]
    for (a, b), (c, d) in zip(zip(punkte, punkte[1:]), zip(weit, weit[1:])):
        zu = np.array(o(*((np.array(c) + np.array(d)) / 2), 0)) - np.array(o(m, kaempfer, 0))
        h.aussen([o(*c, aus), o(*d, aus), o(*b, aus), o(*a, aus)], raus, *stein)
        h.aussen([o(*c, 0), o(*d, 0), o(*d, aus), o(*c, aus)], zu, *stein)
        h.aussen([o(*a, 0), o(*b, 0), o(*b, aus), o(*a, aus)], -zu, *stein)
    for s0, s1 in ((m - halb - dick, m - halb), (m + halb, m + halb + dick)):
        seite.kasten(s0, s1, y0, kaempfer, 0, aus, *stein, ohne="ou")


def stabbanner(f, orte, rng):
    """Banner des Ordens: zwei gekreuzte graue Stäbe unter einem Stern auf dunklem Blau"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b] + 0.5
    farbe = einfaerben(0.56 + 0.10 * np.sin(x * 0.5) + 0.0 * y, (24, 38, 56), (60, 92, 132))
    if min(h, b) < 12:
        return farbe
    e = b / 22.0
    for v in (-1, 1):
        d = _strecke(x, y, b / 2 - v * 7 * e, h * 0.36, b / 2 + v * 7 * e, h * 0.80)
        farbe[d < 1.5 * e] = (90, 98, 106)
        farbe[d < 0.8 * e] = (212, 204, 184)
        farbe[np.hypot(x - b / 2 + v * 7 * e, y - h * 0.36) < 2.1 * e] = (232, 188, 72)
    ab, w = np.hypot(x - b / 2, y - h * 0.17), np.arctan2(y - h * 0.17, x - b / 2)
    farbe[ab < (2.6 + 1.6 * np.cos(4 * w)) * e] = (248, 224, 136)
    farbe[:, [0, 1, b - 1, b - 2]] = (160, 108, 24)
    farbe[[0, 1]] = (160, 108, 24)
    return farbe


BS, SM, BW = (backstein_alt, "backsteinalt"), (schiefermauer, "schiefermauer"), 74.0


def _burgmauer(h: Haus, seite: Seite, s0, s1, blenden):
    """Wehrmauer mit Spitzbogenblenden, Ziegelfries und Zinnen, innen glatt"""
    krone = 40.0
    seite.flaeche(s0, s1, BODEN, krone, *SM)
    seite.kasten(s0, s1, BODEN, -44, 0, 4.0, *SM, ohne="ulr")
    seite.kasten(s0, s1, -44, -41.4, 0, 3.0, *BS, ohne="lr")
    h.aussen([seite.ort(s0, krone, -14), seite.ort(s1, krone, -14), seite.ort(s1, BODEN, -14), seite.ort(s0, BODEN, -14)], np.array(seite.ort(0, 0, -1)) - np.array(seite.ort(0, 0, 0)), *SM)
    h.aussen([seite.ort(s0, krone, 0), seite.ort(s1, krone, 0), seite.ort(s1, krone, -14), seite.ort(s0, krone, -14)], (0, 1, 0), *SM)
    for m in blenden:
        _spitzbogen(seite, m, 8.5, -30, 6, (kalkgrau, "kalkstein"), BS, dick=2.8, aus=1.6)
        seite.kasten(m - 1.3, m + 1.3, -16, 2, 0, 0.8, dunkel, G, ohne="lrou")
    seite.kasten(s0, s1, 27, 30, 0, 2.4, *BS, ohne="lr")
    n = int(round((s1 - s0) / 9.5))
    for k in range(n):                                    # Rautenfries aus Ziegeln
        s = s0 + (k + 0.5) * (s1 - s0) / n
        seite.flaeche(s - 3.4, s + 3.4, 30.8, 37.2, *BS, aus=0.8, umriss=[(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)])
    seite.kasten(s0, s1, 38, 41, 0, 3.0, *BS, ohne="lr")
    m = max(2, int(round((s1 - s0) / 25)))
    weite = (s1 - s0) / m
    for k in range(m):                                    # Zinnen mittig auf ihrem Abschnitt, damit es an den Feldgrenzen passt
        s = s0 + (k + 0.5) * weite
        h_ = weite * 0.30
        seite.kasten(s - h_, s + h_, 41, 54, -8, 2, *SM, ohne="uo")
        h.aussen([seite.ort(s - h_, 54, -8), seite.ort(s + h_, 54, -8), seite.ort(s + h_, 40, -8), seite.ort(s - h_, 40, -8)], np.array(seite.ort(0, 0, -1)) - np.array(seite.ort(0, 0, 0)), *SM)
        seite.kasten(s - h_ - 1, s + h_ + 1, 54, 56.6, -9, 3, *BS, ohne="u")


def _burgturm(h: Haus, x, z, r=23.0):
    """Runder Eckturm mit Ziegelbändern und Kegeldach aus Schiefer"""
    _saeule(h, x, z, ((BODEN, r + 3), (-44, r + 1.6), (-41, r)), maler=schiefermauer, rampe="schiefermauer", seiten=14)
    _saeule(h, x, z, ((-41, r), (72, r)), maler=schiefermauer, rampe="schiefermauer", seiten=14)
    for y in (27, 62):
        _saeule(h, x, z, ((y, r + 1.6), (y + 3, r + 1.6)), maler=backstein_alt, rampe="backsteinalt", seiten=14)
    _saeule(h, x, z, ((65, r), (70, r + 4), (84, r + 4)), maler=schiefermauer, rampe="schiefermauer", seiten=14)
    _saeule(h, x, z, ((84, r + 5.4), (87, r + 5.4)), maler=backstein_alt, rampe="backsteinalt", seiten=14)
    _saeule(h, x, z, ((86, r + 7.4), (92, r + 2.4), (134, 0.6)), maler=schiefer, rampe="schiefer", seiten=14)
    _saeule(h, x, z, ((133, 0.6), (136, 2.2), (139, 0.8), (146, 0.2)), maler=gold, rampe="lampe", seiten=6)
    nach = np.array([np.sign(x), np.sign(z)])
    for w0 in (0, 90, 180, 270, 45, 135, 225, 315):
        q = np.radians(w0)
        d = np.array([np.sin(q), -np.cos(q)])
        if d @ nach < -0.1:
            continue
        fenster = Wand(h, (x, z), w0, r * np.cos(np.pi / 14) + 0.2, balken)
        if w0 % 90 == 0:
            _spitzbogen(fenster, 0, 2.6, 36, 48, (dunkel, G), BS, dick=2.2, aus=1.2)
            _spitzbogen(fenster, 0, 2.6, -18, -4, (dunkel, G), BS, dick=2.2, aus=1.2)


def burg_a() -> Haus:
    """Ordensburg, Eckfeld: zwei Wehrmauern (vorn und rechts, +x) mit rundem Turm an der Außenecke; drei davon und das Tor bilden
    die Burg um ihren Hof"""
    h = Haus("burg_a", 163)
    vorn, ost = Seite(h, "n", BW, balken), Seite(h, "o", BW, balken)
    _burgmauer(h, vorn, -52, 86, (-26, 4, 34, 64))        # s läuft von der Ecke (+x) zur Fuge
    _burgmauer(h, ost, -86, 52, (-64, -34, -4, 26))
    _burgturm(h, 72, -72)
    return h


def burg_b() -> Haus:
    """Ordensburg, Torfeld: Mauern vorn und links (−x), Eckturm und in der Mitte der hohe Torturm mit Spitzbogentor, Bannern des
    Ordens und Staffelgiebeln"""
    h = Haus("burg_b", 167)
    vorn, west = Seite(h, "n", BW, balken), Seite(h, "w", BW, balken)
    _burgmauer(h, vorn, -86, 52, (-70, 42))
    _burgmauer(h, west, -52, 86, (-26, 4, 34, 64))
    _burgturm(h, -72, -72)
    # ---- Torturm
    mx, halb, z0, z1, krone = 14.0, 42.0, -90.0, -26.0, 92.0
    front, rueck = Seite(h, "n", -z0, balken), Seite(h, "s", z1, balken)
    ost, west = Seite(h, "o", mx + halb, balken), Seite(h, "w", halb - mx, balken)
    m = -mx
    for seite, s0, s1 in ((front, m - halb, m + halb), (rueck, mx - halb, mx + halb), (ost, -z1, -z0), (west, z0, z1)):
        seite.flaeche(s0, s1, BODEN, krone, *SM)
        for y in (27, 60, 88):
            seite.kasten(s0 - 1.4, s1 + 1.4, y, y + 3, 0, 2.4, *BS)
        for ende in (s0, s1):
            innen = 1 if ende == s0 else -1
            for k in range(14):
                a, c = sorted((ende - innen * 1.2, ende + innen * (10 if k % 2 == 0 else 6)))
                seite.kasten(a, c, BODEN + k * 10.8, BODEN + k * 10.8 + 7.4, 0, 1.4, *BS, ohne="ou")
        sm = (s0 + s1) / 2
        for v in (-1, 1):
            _spitzbogen(seite, sm + v * 14, 7, 65, 74, (kalkgrau, "kalkstein"), BS, dick=2.4, aus=1.4)
            seite.kasten(sm + v * 14 - 2.4, sm + v * 14 + 2.4, 67, 78, 0, 0.8, dunkel, G, ohne="lrou")
        if seite is not front:
            _spitzbogen(seite, sm, 6, 36, 47, (dunkel, G), BS, dick=2.6, aus=1.6)
    # Staffelgiebel vorn und hinten, dazwischen das Schieferdach
    first = 134.0
    for seite, sm, rueckseitig in ((front, m, -1), (rueck, mx, -1)):
        for k, (w0, w1, y) in enumerate(((42, 32, 101), (32, 21, 113), (21, 10, 125), (10, -10, 137))):
            for v in ((-1, 1) if w1 > 0 else (1,)):
                s0, s1 = sorted((sm + v * w0, sm + v * w1))
                seite.kasten(s0, s1, krone - 1, y, -6, 0, *SM, ohne="uo")
                h.aussen([seite.ort(s0, y, -6), seite.ort(s1, y, -6), seite.ort(s1, krone, -6), seite.ort(s0, krone, -6)], np.array(seite.ort(0, 0, -1)) - np.array(seite.ort(0, 0, 0)), *SM)
                seite.kasten(s0 - 0.8, s1 + 0.8, y, y + 2.8, -7, 1.4, *BS, ohne="")
                if w1 > 0:
                    _spitzbogen(seite, (s0 + s1) / 2, 2.8, krone + 2, y - 9, (kalkgrau, "kalkstein"), BS, dick=0)
        _spitzbogen(seite, sm, 5.0, krone + 4, 118, (kalkgrau, "kalkstein"), BS, dick=2.2, aus=1.2)
        seite.kasten(sm - 1.8, sm + 1.8, krone + 10, 118, 0, 0.8, dunkel, G, ohne="lrou")
    for v in (-1, 1):
        h.aussen([(mx, first - 6, z0 + 5), (mx, first - 6, z1 - 5), (mx + v * (halb + 3), krone - 1, z1 - 5), (mx + v * (halb + 3), krone - 1, z0 + 5)], (v, 1, 0), schiefer, "schiefer", schatten=0.8)
    # Tor, Banner, Stufen
    _spitzbogen(front, m, 19, -56, -19 * np.sqrt(3), (wirtstor, "wirtstor"), BS, dick=6.0, aus=3.4, tief=0.6)
    _spitzbogen(front, m, 25, -56, -19 * np.sqrt(3), (kalkgrau, "kalkstein"), SM, dick=2.6, aus=2.0, tief=0.2)
    front.kasten(m - 26, m + 26, BODEN, -56, 0, 9, *SM, ohne="u")
    for v in (-1, 1):
        s = m + v * 34
        front.kasten(s - 9.4, s + 9.4, 21, 22.6, 1, 4.4, eisen, "eisen", ohne="")
        front.flaeche(s - 7.4, s + 7.4, -26, 21, stabbanner, "banner", aus=3.4, umriss=[(0, 0), (1, 0), (1, 0.88), (0.5, 1), (0, 0.88)], schatten=0.2)
    front.flaeche(m - 11, m + 11, 32, 58, wappenschild((40, 64, 92), (40, 64, 92), _stabbild), "banner", aus=2.6, umriss=SCHILDFORM, schatten=0.1)
    front.flaeche(m - 12.2, m + 12.2, 30.8, 59.2, eisen, "eisen", aus=1.4, umriss=SCHILDFORM)
    return h


def _stabbild(farbe, u, v):
    for q in (-1, 1):
        d = _strecke(u, v, -q * 0.52, -0.42, q * 0.42, 0.46)
        farbe[d < 0.11] = (212, 204, 184)
        farbe[np.hypot(u + q * 0.52, v + 0.42) < 0.17] = (232, 188, 72)
    ab, w = np.hypot(u, v + 0.55), np.arctan2(v + 0.55, u)
    farbe[ab < 0.16 + 0.10 * np.cos(4 * w)] = (248, 224, 136)


# ---- Mühlenruine

def verkohlt(f, orte, rng):
    """Verkohltes Holz: schwarz mit grauer Asche in den Rissen"""
    farbe = balken(f, orte, rng) * 0.34
    asche = np.clip(_flecken(orte * 2.6 + 9) - 0.40, 0, 0.6)[..., None]
    return farbe * (1 - asche) + np.array([92, 88, 82]) * asche


def rusmauer(f, orte, rng):
    """Feldsteinmauer mit Brandspuren, nach oben und um die Öffnungen schwarz verrußt"""
    farbe = feldmauer(f, orte, rng)
    russ = np.clip((orte[..., 1] + 34 + 40 * (_flecken(orte * 1.3 + 3) - 0.3)) / 78, 0, 0.80)[..., None]
    return farbe * (1 - russ) + np.array([22, 19, 17]) * russ


def schutt(f, orte, rng):
    """Asche, verkohlte Reste und Steine auf dem Boden"""
    farbe = einfaerben(0.36 + 0.42 * _flecken(orte * 3.0) + 0.10 * rng.random((f.h, f.b)), (16, 14, 12), (112, 104, 94))
    return farbe


def _ruinenmauer(h: Haus, seite: Seite, stuecke, dick):
    """Mauer mit gezackter Krone: (s0, s1, unten, oben links, oben rechts) je Stück"""
    o = seite.ort
    raus = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    quer = np.array(o(1, 0, 0)) - np.array(o(0, 0, 0))
    R = (rusmauer, "russ")
    for s0, s1, u, a, b in stuecke:
        hoch = max(a, b)
        for aus, zu in ((0.0, raus), (-dick, -raus)):
            h.aussen([o(s0, hoch, aus), o(s1, hoch, aus), o(s1, u, aus), o(s0, u, aus)], zu, *R, umriss=[(0, (hoch - a) / (hoch - u)), (1, (hoch - b) / (hoch - u)), (1, 1), (0, 1)])
        h.aussen([o(s0, a, 0), o(s1, b, 0), o(s1, b, -dick), o(s0, a, -dick)], (0, 1, 0), *R)
        for s, y, v in ((s0, a, -1), (s1, b, 1)):
            h.aussen([o(s, y, 0), o(s, y, -dick), o(s, u, -dick), o(s, u, 0)], quer * v, *R)
        if u > BODEN + 1:
            h.aussen([o(s0, u, 0), o(s1, u, 0), o(s1, u, -dick), o(s0, u, -dick)], (0, -1, 0), *R)


def muehle_a() -> Haus:
    """Abgebrannte Wassermühle: verrußte Feldsteinmauern mit gezackter Krone, verkohlte Reste des Fachwerks und des Dachstuhls, am
    Wasser (−x) das zerbrochene Mühlrad, vor der Tür ein Mühlstein"""
    h = Haus("muehle_a", 173)
    V, F = (verkohlt, "kohlholz"), (findling, "findling")
    vorn, hinten, ost, west = Seite(h, "n", 76, balken), Seite(h, "s", 78, balken), Seite(h, "o", 78, balken), Seite(h, "w", 66, balken)
    d = 11.0
    # ---- Mauern: vorn Tür links und Fenster rechts, hinten hoch erhaltener Giebel
    _ruinenmauer(h, vorn, ((-78, -62, BODEN, 24, 14), (-62, -52, BODEN, 14, 18), (-52, -24, 1, 18, 7), (-24, -10, BODEN, 7, -4), (-10, 6, BODEN, -4, 2),
        (6, 16.5, BODEN, 2, 9), (16.5, 31.5, BODEN, -23, -23), (16.5, 23, -1, 9, 13), (23, 31.5, -1, 13, 5), (31.5, 46, BODEN, 5, 14), (46, 66, BODEN, 14, 9)), d)
    _ruinenmauer(h, hinten, ((-66, -52, BODEN, 20, 32), (-52, -38, BODEN, 32, 38), (-38, -22, BODEN, 44, 60), (-22, -8, BODEN, 56, 72), (-8, 6, BODEN, 72, 64), (6, 20, BODEN, 58, 46),
        (20, 34, BODEN, 40, 22), (34, 48, BODEN, 22, 26), (48, 62, BODEN, 18, 4), (62, 78, BODEN, 4, 10)), d)
    _ruinenmauer(h, ost, ((-78, -60, BODEN, 10, 2), (-60, -44, BODEN, 2, -10), (-44, -28, BODEN, -10, -22), (-28, -12, BODEN, -26, -18), (-12, 6, BODEN, -18, -30), (6, 22, BODEN, -26, -8),
        (22, 40, BODEN, -8, 6), (40, 58, BODEN, 6, 16), (58, 76, BODEN, 16, 24)), d)
    _ruinenmauer(h, west, ((-76, -58, BODEN, 9, 16), (-58, -40, BODEN, 16, 8), (-40, -22, BODEN, 8, 20), (-22, -4, BODEN, 20, 26), (-4, 14, BODEN, 26, 18), (14, 32, BODEN, 18, 28), (32, 50, BODEN, 28, 24), (50, 78, BODEN, 24, 20)), d)
    h.aussen([(-60, -59.6, -70), (72, -59.6, -70), (72, -59.6, 70), (-60, -59.6, 70)], (0, 1, 0), schutt, "russ")
    # Türsturz, Fenstersturz aus verkohltem Holz, Türflügel hängt schief
    vorn.kasten(-57, -19, 0, 5.6, -d - 0.6, 1.4, *V, ohne="")
    vorn.kasten(11, 37, -1.4, 3.4, -d - 0.6, 1.2, *V, ohne="")
    vorn.kasten(14, 34, -25.6, -23, -1, 2.4, *F, ohne="")
    for s in (-52, -25.6):
        vorn.kasten(s, s + 1.6, BODEN, 0, -6, 0.6, *V, ohne="ou")
    a, b = np.array(vorn.ort(-50, 0, -7)), np.array(vorn.ort(-29, 0, -22))
    for zu in (-1, 1):
        h.aussen([(a[0], -3, a[2]), (b[0], -9, b[2]), (b[0], -59, b[2]), (a[0], -57, a[2])], (zu * 0.6, 0, -zu), *V)
    vorn.kasten(-58, -20, BODEN, -57, 0, 10, *F, ohne="u")

    # ---- Reste des Dachstuhls und der Decke
    def holz(p, q, r=2.6):
        _rohr(h, ((p, r), (q, r * 0.8)), *V, seiten=4)
    for z, y1 in ((-52, 58), (-14, 74), (24, 66)):        # Sparren, teils abgebrochen
        holz((-60, 16, z), (-60 + (y1 - 16) * 0.92, y1, z + 2))
    holz((-14, 70, 66), (-10, 76, 6), 2.8)                # Rest der Firstpfette
    holz((-10, 76, 6), (-6, 60, -20), 2.6)
    for z in (-40, -4, 34):
        holz((-60, 6, z), (18 + z * 0.3, 4 - abs(z) * 0.1, z))
    holz((74, -8, -44), (6, -56, 8), 3.2)                 # herabgestürzte Balken
    holz((-30, -56, -34), (40, 8, 40), 3.0)
    holz((20, -57, -62), (64, 14, -70), 2.8)
    holz((46, -57, 20), (70, 30, 66), 2.6)
    zug = np.random.default_rng(21)
    for _ in range(16):                                   # Steine und Balkenstücke im Schutt
        x, z, r = float(zug.uniform(-50, 62)), float(zug.uniform(-58, 58)), float(zug.uniform(4, 9))
        h.quader((x - r, BODEN, z - r * 0.8), (x + r, BODEN + r * float(zug.uniform(0.8, 1.6)), z + r * 0.8), rusmauer, "russ", ohne="u")
    for x, z, r in ((82, -62, 6), (88, -30, 5), (84, 4, 7), (80, 22, 4), (30, -86, 5), (-4, -84, 4)):
        h.quader((x - r, BODEN, z - r), (x + r, BODEN + r * 1.1, z + r * 0.8), *F, ohne="u")

    # ---- Mühlstein an der Mauer, einer liegt davor
    def stein(mitte, achse, r, dick):
        m, n = np.array(mitte, float), np.array(achse, float) / np.linalg.norm(achse)
        _rohr(h, ((tuple(m - n * dick / 2), r), (tuple(m + n * dick / 2), r)), *F, seiten=14)
        q = np.cross(n, (0, 1, 0)) if abs(n[1]) < 0.9 else np.array([1.0, 0, 0])
        q = q / np.linalg.norm(q)
        k = np.cross(n, q)
        p = m + n * dick / 2
        h.aussen([tuple(p - q * r + k * r), tuple(p + q * r + k * r), tuple(p + q * r - k * r), tuple(p - q * r - k * r)], tuple(n), muehlstein, "findling",
            umriss=[(0.5 + 0.5 * np.cos(t), 0.5 + 0.5 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 14, endpoint=False)])
    stein(vorn.ort(55, -41.5, 8), (0, 0.22, -1), 18, 7)
    stein((-10, -56, -92), (0, 1, -0.08), 11, 6)

    # ---- Mühlrad am Wasser: Welle, zwei Kränze, einige Speichen und Schaufeln fehlen
    cy, cz, r = -20.0, 4.0, 36.0
    _rohr(h, (((-60, cy, cz), 4.4), ((-98, cy, cz), 4.0)), *V, seiten=8)
    teile = 16
    for x in (-76.0, -93.0):
        for k in range(teile):
            if k in (2, 3, 4) or (x < -90 and k in (1, 5, 10)):
                continue                                  # oben herausgebrochen
            a, b = 2 * np.pi * k / teile, 2 * np.pi * (k + 1.08) / teile
            p, q = [(x, cy + (r - 3) * np.sin(t), cz + (r - 3) * np.cos(t)) for t in (a, b)]
            if min(p[1], q[1]) > -96:
                _rohr(h, ((p, 3.4), (q, 3.4)), *V, seiten=4)
        for k in (0, 6, 8, 11, 14):
            t = 2 * np.pi * k / teile
            _rohr(h, (((x, cy, cz), 2.2), ((x, cy + (r - 3) * np.sin(t), cz + (r - 3) * np.cos(t)), 1.8)), *V, seiten=4)
    for k in (0, 6, 7, 8, 9, 11, 12, 14, 15):
        t = 2 * np.pi * (k + 0.5) / teile
        p = lambda x, w: (x, cy + w * np.sin(t), cz + w * np.cos(t))
        for v in (-1, 1):
            h.aussen([p(-76, r + 3), p(-93, r + 3), p(-93, r - 11), p(-76, r - 11)], (0, v * np.cos(t), -v * np.sin(t)), *V)
    # Grün zwischen den Steinen
    for seite, s0, s1, y in ((ost, -30, 14, -40), (hinten, 52, 76, -20), (vorn, 38, 64, -52)):
        seite.flaeche(s0, s1, BODEN, y, gras, "laub", aus=2.4, schnitt=True, schatten=0.2)
    return h


def muehlstein(f, orte, rng):
    """Mahlfläche mit Furchen und Loch"""
    y, x = np.mgrid[0:f.h, 0:f.b]
    u, v = (x + 0.5) / f.b * 2 - 1, (y + 0.5) / f.h * 2 - 1
    ab, w = np.hypot(u, v), np.arctan2(v, u)
    farbe = einfaerben(0.66 + 0.10 * _flecken(orte * 2), (36, 31, 24), (172, 156, 126))
    furche = np.abs(((w + ab * 0.7) / (np.pi / 6)) % 1 - 0.5) * ab < 0.05
    farbe[furche & (ab > 0.26)] *= 0.66
    farbe[ab < 0.18] = (28, 24, 20)
    farbe[ab > 0.93] *= 0.8
    return farbe


# ---- Zwergenhäuser (Finsterkoppen: niedrig, alles aus Stein)

def zickzack(f, orte, rng):
    """Zwergischer Fries: goldenes Zickzackband mit Rauten auf dunklem Stein"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b] + 0.5
    if h < 6:
        return np.full((h, b, 3), (160, 108, 24.0))
    n = max(1, round(b / (h * 1.7)))
    u, v = (x / b * n) % 1, y / h
    farbe = einfaerben(0.42 + 0.10 * _flecken(orte * 2), (16, 20, 24), (70, 78, 88))
    zack = np.abs(v - 0.22 - 0.56 * np.abs(2 * u - 1))
    farbe[zack < 0.17] = (112, 72, 12)
    farbe[zack < 0.11] = (200, 148, 40)
    farbe[(zack < 0.11) & (v < 0.5)] = (232, 188, 72)
    for mitte, oben in ((0.0, 0.24), (0.5, 0.80)):
        d = np.minimum(np.abs(u - mitte), 1 - np.abs(u - mitte)) * 1.7 + np.abs(v - oben)
        farbe[d < 0.13] = (68, 104, 140)
    farbe[0] = farbe[-1] = (112, 72, 12)
    return farbe


def zwergentor(gold_):
    """Zweiflügeliges Tor: eisenbeschlagene Bohlen, für Reiche mit goldenen Rauten und Strahlen"""
    def malen(f, orte, rng):
        h, b = f.h, f.b
        y, x = np.mgrid[0:h, 0:b] + 0.5
        u, v = np.abs(x / b * 2 - 1), y / h               # u = 0 an der Fuge
        if gold_:
            farbe = einfaerben(0.40 + 0.14 * _flecken(orte * 2), (46, 30, 16), (120, 84, 44))
            for mitte in (0.40, 0.76):
                d = np.abs(u - 0.5) * 1.3 + np.abs(v - mitte) * 2.6
                farbe[np.abs(d - 0.42) < 0.07] = (200, 148, 40)
                farbe[np.abs(d - 0.40) < 0.03] = (248, 224, 136)
                farbe[d < 0.17] = (160, 108, 24)
                farbe[d < 0.09] = (232, 188, 72)
            strahl = np.abs(((np.arctan2(0.30 - v, u + 0.02) / (np.pi / 8)) % 1) - 0.5) < 0.14
            farbe[strahl & (v < 0.24)] = (200, 148, 40)
            farbe[(np.abs(v - 0.25) < 0.012) | (np.abs(v - 0.58) < 0.012) | (v > 0.965)] = (232, 188, 72)
        else:
            farbe = einfaerben(0.52 + 0.20 * _flecken(orte * 1.6) + 0.1 * np.sin(x * 0.9), (28, 18, 10), (120, 84, 44))
            farbe[(u * 4) % 1 < 0.10] *= 0.45
            for mitte in (0.34, 0.62, 0.90):
                band = np.abs(v - mitte) < 0.028
                farbe[band] = (46, 54, 62)
                farbe[band & (v < mitte - 0.012)] = (84, 92, 100)
                farbe[band & ((u * 6) % 1 < 0.16)] = (16, 20, 24)
        farbe[u < 0.045] = (16, 14, 12)
        ring = np.hypot((u - 0.17) * b / 2, (v - 0.54) * h)
        farbe[(ring < 3.4) & (ring > 1.7)] = (232, 188, 72) if gold_ else (84, 92, 100)
        return farbe
    malen.tor = True
    return malen


def hammerschild(f, orte, rng):
    """Runder Schild mit gekreuzten Hämmern"""
    y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
    u, v = x / f.b * 2 - 1, y / f.h * 2 - 1
    ab = np.hypot(u, v)
    farbe = einfaerben(0.62 - 0.16 * (u + v), (28, 40, 56), (68, 104, 140))
    for s in (-1, 1):
        farbe[_strecke(u, v, s * 0.42, 0.56, -s * 0.36, -0.36) < 0.07] = (160, 108, 60)
        farbe[_strecke(u, v, -s * 0.56, -0.16, -s * 0.16, -0.56) < 0.15] = (212, 204, 184)
        farbe[_strecke(u, v, -s * 0.50, -0.14, -s * 0.14, -0.50) < 0.05] = (140, 132, 112)
    farbe[ab > 0.80] = (160, 108, 24)
    farbe[(ab > 0.80) & (u + v < -0.2)] = (232, 188, 72)
    return farbe


def schieferplatten(f, orte, rng):
    """Schiefer ohne Moos"""
    ton = schiefer(f, orte, rng) @ np.array([0.30, 0.55, 0.15])
    return ton[..., None] * np.array([0.98, 1.05, 1.16])


def _zwergenhaus(h: Haus, first, neigung, M, eck, dach, eckbreite=11.0):
    """Gedrungener Steinbau: Wände, Giebel, Sockel, Eckpfeiler und flaches Plattendach; gibt vorn, hinten, ost, west zurück"""
    w = balken
    _dachteil(h, first, neigung, 0.0, (83, 83), -80, 82, False, 0.0, maler=dach[0], holz=eck[0], rampe=eck[1], dachrampe=dach[1], firstmaler=schieferfirst)
    vorn, hinten = Seite(h, "n", 72, w), Seite(h, "s", 76, w)
    ost, west = Seite(h, "o", 76, w), Seite(h, "w", 76, w)
    traufe = first - 3 - neigung * 76
    for seite, s0, s1 in ((vorn, -76, 76), (hinten, -76, 76), (ost, -76, 72), (west, -72, 76)):
        seite.flaeche(s0, s1, BODEN, traufe, *M)
        if seite in (vorn, hinten):
            seite.flaeche(s0, s1, traufe, first - 3, *M, umriss=[(0.5, 0), (1, 1), (0, 1)])
        seite.kasten(s0 - 1, s1 + 1, BODEN, -50, 0, 3.0, *eck, ohne="u")
        if eckbreite:
            for a, c in ((s0 - 2, s0 + eckbreite), (s1 - eckbreite, s1 + 2)):
                seite.kasten(a, c, BODEN, traufe - 1, 0, 3.4, *eck, ohne="uo")
                seite.kasten(a - 1.4, c + 1.4, traufe - 6, traufe - 1, 0, 5.0, *eck, ohne="")
    return vorn, hinten, ost, west


def _bogenfenster(seite: Seite, m, y0, stein, dick=4.4):
    """Fenster aus gleich großen Scheiben unter einem flachen Bogen aus Keilsteinen"""
    halb, y0, y1, scheiben = fenstermass(m, 7.5, y0, y0 + 22)
    seite.flaeche(m - halb, m + halb, y0, y1, fensterglas(*scheiben), "glasbild", aus=0.4)
    for s in (m - halb - dick / 2, m + halb + dick / 2):
        for k in range(3):
            mehr = 1.6 if k % 2 == 0 else 0.0
            seite.kasten(s - dick / 2 - (mehr if s < m else 0), s + dick / 2 + (mehr if s > m else 0), y0 + k * 7.3 + 0.2, y0 + k * 7.3 + 7.1, 0, 2.4, *stein, ohne="ou")
    o = seite.ort
    raus = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    for k in range(5):                                    # Keilsteine, der mittlere steht vor
        a, c = (m - halb - dick + k * (2 * halb + 2 * dick) / 5 for k in (k, k + 1))
        hoch = lambda s: y1 + 5.0 + 3.0 * (1 - ((s - m) / (halb + dick)) ** 2)
        aus = 3.6 if k == 2 else 2.4
        h = seite.haus
        h.aussen([o(a, hoch(a), aus), o(c, hoch(c), aus), o(c, y1, aus), o(a, y1, aus)], raus, *stein, umriss=[(0, 0), (1, 0), (1, 1), (0, 1)])
        h.aussen([o(a, hoch(a), 0), o(c, hoch(c), 0), o(c, hoch(c), aus), o(a, hoch(a), aus)], (0, 1, 0), *stein)
    seite.kasten(m - halb - dick - 1.6, m + halb + dick + 1.6, y0 - 3.4, y0, 0, 4.0, *stein)


def _hacke(h: Haus, unten, oben):
    """Angelehnte Spitzhacke"""
    a, b = np.array(unten, float), np.array(oben, float)
    _rohr(h, ((tuple(a), 0.9), (tuple(b), 0.9)), holz_hell, "stirn", 4)
    kopf = a + (b - a) * 0.93
    for v in (-1, 1):
        _rohr(h, ((tuple(kopf), 1.7), (tuple(kopf + (v * 6, -0.6, 0)), 1.3), (tuple(kopf + (v * 11, -3.4, 0)), 0.2)), eisen, "eisen", 4)


def zwerg_a() -> Haus:
    """Zwergenhaus der Bergleute: Findlinge und Bruchstein unter schweren Schieferplatten, Rundbogentür, Laden am Fenster, davor
    Spitzhacke, Schaufelkarren mit Erz und eine Bank"""
    h = Haus("zwerg_a", 179)
    F = (findling, "findling")
    vorn, hinten, ost, west = _zwergenhaus(h, 48.0, 0.44, (feldmauer, "findling"), F, (schieferplatten, "schiefer"), 0.0)
    zug = np.random.default_rng(8)
    for seite, enden in ((vorn, (-76, 76)), (hinten, (-76, 76)), (ost, (-76, 72)), (west, (-72, 76))):
        for ende in enden:                                # ungleiche Findlinge an den Ecken
            innen, y = -np.sign(ende), BODEN
            while y < 4:
                hoch, lang = float(zug.uniform(9, 14)), float(zug.uniform(10, 20))
                s0, s1 = sorted((ende - innen * 2, ende + innen * lang))
                seite.kasten(s0, s1, y + 0.3, min(y + hoch, 9) - 0.3, 0, float(zug.uniform(1.6, 3.4)), *F)
                y += hoch
    m = -30.0
    _bogentuer(h, vorn, m - 14, m + 14, -56, -14, dick=7.0, stein=F)
    vorn.kasten(m - 21, m + 21, BODEN, -56, 0, 12, *F, ohne="u")
    _gastfenster(vorn, 34, 7.5, -23, -1, laeden=8.0)
    for seite in (ost, west, hinten):
        _gastfenster(seite, 0, 7.5, -23, -1)
    vorn.flaeche(-8, 8, 16, 32, hammerschild, "banner", aus=2.2, umriss=RUND, schatten=0.1)
    _bogenring(vorn, 0, 24, 7.6, 9.6, 2.8, teile=10, rund=2 * np.pi, stein=(eisen, "eisen"))
    for s in (-52, -26, 26, 52):                          # Steinkonsolen unter dem Dach
        y = 48 - 0.44 * abs(s) - 7
        vorn.kasten(s - 3, s + 3, y - 4, y + 2, 0, 7, *F, ohne="")
    _laterne(vorn, 0, 2)
    _bank(vorn, 16, 52, 3, (balken_rot, RB))
    _hacke(h, vorn.ort(-60, BODEN + 1, 14), vorn.ort(-57, -16, 3))
    # Hunt mit Erz
    x0, x1, z0, z1 = -80.0, -56.0, -98.0, -82.0
    h.quader((x0, -54, z0), (x1, -42, z1), balken, "balken", ohne="t")
    for y in (-53, -43.6):
        h.quader((x0 - 0.7, y, z0 - 0.7), (x1 + 0.7, y + 1.8, z1 + 0.7), eisen, "eisen", ohne="")
    for x in (x0 + 5, x1 - 5):
        _rohr(h, (((x, -55.6, z0 - 1), 4.2), ((x, -55.6, z1 + 1), 4.2)), eisen, "eisen", seiten=8)
    for _ in range(9):
        x, z, r = float(zug.uniform(x0 + 4, x1 - 4)), float(zug.uniform(z0 + 4, z1 - 4)), float(zug.uniform(2.6, 4.4))
        h.quader((x - r, -44, z - r * 0.8), (x + r, -41 + r * float(zug.uniform(0.6, 1.4)), z + r * 0.8), feldstein, "feldstein", ohne="u")
    return h


def zwerg_b() -> Haus:
    """Zwergenhaus der Handwerker: dunkle Quader mit grauen Eckpfeilern, großes Bogenportal mit Eisentor, Zickzackfries und
    Schild mit gekreuzten Hämmern"""
    h = Haus("zwerg_b", 181)
    H, Q = (quaderstein, "stein"), (tormauer, "tormauer")
    vorn, hinten, ost, west = _zwergenhaus(h, 50.0, 0.46, Q, H, (schieferplatten, "schiefer"))
    for seite, s0, s1 in ((vorn, -65, 65), (hinten, -65, 65), (ost, -65, 61), (west, -61, 65)):
        seite.kasten(s0, s1, 4, 11, 0, 1.6, zickzack, "zwergentor", ohne="ou")
        m = (s0 + s1) / 2
        for s in ((-46, 46) if seite is vorn else (m - 34, m + 34)):
            _bogenfenster(seite, s, -28, H)
    _bogentuer(h, vorn, -19, 19, -56, -19, dick=8.0, stein=H, blatt=(zwergentor(False), "zwergentor"))
    vorn.kasten(-4, 4, -1, 12, 0, 5.4, *H, ohne="")
    vorn.kasten(-30, 30, BODEN, -56, 0, 15, *H, ohne="u")
    vorn.flaeche(-9, 9, 17, 35, hammerschild, "banner", aus=2.4, umriss=RUND, schatten=0.1)
    _bogenring(vorn, 0, 26, 8.6, 11.6, 3.0, teile=12, rund=2 * np.pi, stein=H)
    for v in (-1, 1):
        x, _, z = vorn.ort(v * 34, 0, 10)
        _saeule(h, x, z, ((BODEN, 6), (-55, 6), (-53, 4), (-34, 3.4), (-32, 5), (-30, 5)), maler=quaderstein, rampe="stein", seiten=8)
        h.quader((x - 3, -30, z - 3), (x + 3, -19, z + 3), laterne, "lampe", ohne="tu")
        _saeule(h, x, z, ((-19, 5), (-17, 5), (-13, 0.4)), maler=eisen, rampe="eisen", seiten=6)
    return h


def zwerg_c() -> Haus:
    """Zwergenhaus der Reichen: dunkle Quader zwischen hellen Pfeilern mit goldenen Kapitellen, Säulenportal mit goldenem Tor,
    Zickzackfries, im Giebel ein geschliffener Edelstein, davor Feuerschalen"""
    h = Haus("zwerg_c", 191)
    Q, L, GO = (tormauer, "tormauer"), (werkstein, "kalkstein"), (gold, "lampe")
    vorn, hinten, ost, west = _zwergenhaus(h, 52.0, 0.48, Q, L, (schieferplatten, "schiefer"), 12.0)
    traufe = 52 - 3 - 0.48 * 76
    for seite, s0, s1 in ((vorn, -76, 76), (hinten, -76, 76), (ost, -76, 72), (west, -72, 76)):
        seite.kasten(s0 + 12, s1 - 12, 3, 11, 0, 2.0, zickzack, "zwergentor", ohne="")
        for s in (s0 + 5, s1 - 5):                        # goldenes Band und Raute an den Pfeilern
            seite.kasten(s - 7.4, s + 7.4, traufe - 9, traufe - 6.4, 0, 4.4, *GO, ohne="")
            seite.flaeche(s - 4, s + 4, -32, -12, *GO, aus=3.8, umriss=[(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)])
            seite.flaeche(s - 2.4, s + 2.4, -28, -16, einfarbig((68, 104, 140)), "banner", aus=4.2, umriss=[(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)])
        m = (s0 + s1) / 2
        for s in ((-47, 47) if seite is vorn else (m - 32, m + 32)):
            _bogenfenster(seite, s, -28, L)
    # Portal
    _bogentuer(h, vorn, -19, 19, -56, -19, dick=5.4, stein=L, blatt=(zwergentor(True), "zwergentor"))
    vorn.kasten(-36, 36, BODEN, -56, 0, 18, *L, ohne="u")
    for v in (-1, 1):
        x, _, z = vorn.ort(v * 29, 0, 9)
        h.quader((x - 5.4, -56, z - 5.4), (x + 5.4, -51, z + 5.4), *L, ohne="u")
        _saeule(h, x, z, ((-51, 4.6), (-49, 3.8), (-4, 3.4)), maler=werkstein, rampe="kalkstein", seiten=8)
        for y in (-47, -28, -7):
            _saeule(h, x, z, ((y, 4.4), (y + 2.6, 4.4)), maler=gold, rampe="lampe", seiten=8)
        h.quader((x - 5.4, -4, z - 5.4), (x + 5.4, 1, z + 5.4), *L)
        _saeule(h, v * 56, -92, ((BODEN, 6), (-56, 6), (-55, 3.4), (-36, 2.8), (-35, 3.6)), maler=werkstein, rampe="kalkstein", seiten=8)
        _saeule(h, v * 56, -92, ((-35, 2.4), (-32, 5.4), (-28, 7), (-27, 7)), maler=gold, rampe="lampe", seiten=8)
        _saeule(h, v * 56, -92, ((-28, 6.2), (-23, 4.0), (-17, 0.3)), maler=feuer, rampe="feuer", seiten=6)
    vorn.kasten(-37, 37, 1, 13, 0, 15.6, *L, ohne="", vorn=(zickzack, "zwergentor"))
    vorn.kasten(-38.4, 38.4, 13, 15.4, 0, 17, *L, ohne="")
    # Edelstein im Giebel
    m, y, r = 0.0, 28.5, 9.0
    o = vorn.ort
    vorn.flaeche(-11.4, 11.4, y - 11.4, y + 11.4, *GO, aus=1.4, umriss=RUND)
    kranz = [(m + r * np.cos(a), y + r * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 7)]
    toene = ((104, 140, 180), (184, 204, 220), (68, 104, 140), (40, 64, 92), (28, 40, 60), (52, 84, 124))
    for (a, c), ton in zip(zip(kranz, kranz[1:]), toene):
        i, k = [(m + (p[0] - m) * 0.46, y + (p[1] - y) * 0.46) for p in (a, c)]
        h.aussen([o(*a, 1.8), o(*c, 1.8), o(*k, 6.0), o(*i, 6.0)], (0, 0, -1), einfarbig(ton), "banner", schatten=0.1)
    vorn.flaeche(m - r * 0.46, m + r * 0.46, y - r * 0.40, y + r * 0.40, einfarbig((104, 140, 180)), "banner", aus=6.0, umriss=[(0, 0.5), (0.25, 0), (0.75, 0), (1, 0.5), (0.75, 1), (0.25, 1)], schatten=0.1)
    return h


HAEUSER = {"wache_a": wache_a, "tor_a": tor_a, "bordell_a": bordell_a, "patrizier_a": patrizier_a, "magistrat_a": magistrat_a, "burg_a": burg_a, "burg_b": burg_b, "muehle_a": muehle_a, "zwerg_a": zwerg_a, "zwerg_b": zwerg_b, "zwerg_c": zwerg_c}
