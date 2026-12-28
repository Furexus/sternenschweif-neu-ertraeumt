"""Eigene Einzelstücke im Freien: Torgitter mit Wächter (Tiefhusen), Portal von Finsterkoppen mit Seitenwänden und im Sumpf Turm,
Inselufer, Waldhaus, Hexenhaus, Truhe, Skelett und die Ausgänge.

Bausteine und Maler wie in haeuser_grafik.py; aufgerufen wird alles von dort:

    python tools/haeuser_grafik.py turm_a hexenhaus_a
"""
from __future__ import annotations

import numpy as np

from haeuser_gelaende import (F, S, W, _bohlen, _brocken, _dreieck, _felsgitter, _grasbueschel, _handlauf, moosbart, rost)
from haeuser_grafik import (G, RB, Seite, Wand, _arkade, _bogenring, _bogentuer, _dachteil, _fass, _flecken, _gastfenster, _korn, _rohr, _saeule, _strecke,
    balken_rot, bretter_senk, efeu, einfarbig, eisen, feldmauer, feuer, findling, gold, glut, gras, holz_hell, holzschindeln, mauerfoto, schieferfirst, stirnholz, werkstein)
from haeuser_stadt import RUND, _bank, _hellebarde, _laterne, hammerschild, schieferplatten, tormauer, zickzack
from haus3d import BODEN, Haus, einfaerben, rauschen

L = (werkstein, "kalkstein")
D = (tormauer, "tormauer")
turmmauer = mauerfoto("quadermauer", 140, (46, 58, 52), 0.95)
T = (turmmauer, "ruine")
turmstein = mauerfoto("quadermauer", 90, (62, 76, 68), 0.7)
Q = (findling, "findling")


def _umformen(h: Haus, ab: int, abbildung):
    """Alle Flächen ab Nummer `ab` Ecke für Ecke verschieben"""
    for f in h.flaechen[ab:]:
        f.ecken = np.array([abbildung(np.array(e, float)) for e in f.ecken])


def _gedreht(ort, hoch=0.0, neig=0.0, kipp=0.0):
    """Drehung um die Hochachse, dann um x (neig) und z (kipp), dann an den Ort"""
    a, b, c = hoch, neig, kipp
    ry = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    rx = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    rz = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    m = ry @ rx @ rz
    return lambda p: m @ p + np.array(ort, float)


def _auf_boden(h: Haus) -> Haus:
    """Was unter den Boden ragt, endet an ihm"""
    _umformen(h, 0, lambda p: np.array([p[0], max(p[1], BODEN), p[2]]))
    return h


# ---- Wächter

def gesicht(bart):
    def malen(f, orte, rng):
        y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
        u, v = x / f.b * 2 - 1, y / f.h
        farbe = np.full((f.h, f.b, 3), (176, 118, 82.0))
        farbe[u > 0.35] = (146, 92, 62)
        farbe[np.abs(v - 0.30) < 0.08] = (96, 52, 34)
        for s in (-1, 1):
            farbe[(np.abs(u - s * 0.42) < 0.20) & (np.abs(v - 0.42) < 0.07)] = (30, 22, 20)
        farbe[(np.abs(u) < 0.14) & (v > 0.40) & (v < 0.68)] = (196, 138, 98)
        farbe[(np.abs(u) < 0.34) & (np.abs(v - 0.80) < 0.06)] = (104, 52, 40)
        if bart:
            farbe[(v > 0.66) & ~((np.abs(u) < 0.2) & (np.abs(v - 0.80) < 0.06))] = (122, 58, 26)
        return farbe
    return malen


def _waechter(h: Haus, x, z, blick, zwerg=False):
    """Wächter im Kettenhemd: Mensch mit Umhang und Hellebarde oder Zwerg mit Axt; `blick` 0 = nach -z"""
    ab = len(h.flaechen)
    R = "waechter"
    hell, stahl, kette = einfarbig((150, 156, 164)), einfarbig((112, 118, 126)), einfarbig((74, 78, 86))
    haut, leder, tuch_ = einfarbig((176, 118, 82)), einfarbig((84, 48, 28)), einfarbig((112, 30, 26))
    haar = einfarbig((122, 58, 26))
    b = 1.42 if zwerg else 1.0                            # Breite
    k = 0.70 if zwerg else 1.0                            # Beinlänge
    r = lambda punkte, ton, seiten=6: _rohr(h, tuple(((px, py, pz), pr) for px, py, pz, pr in punkte), ton, R, seiten)
    g = 32 * k
    for v in (-1, 1):
        r(((v * 4 * b, 0.4, 0, 3.6 * b), (v * 4 * b, g * 0.45, 0, 3.1 * b)), leder)
        r(((v * 4 * b, 1.9, 1, 2.5 * b), (v * 4.8 * b, 1.7, -7, 1.7 * b)), leder, 5)
        r(((v * 4 * b, g * 0.45, 0, 2.9 * b), (v * 3.6 * b, g, 0, 3.6 * b)), einfarbig((66, 56, 50)))
        r(((v * 8.4 * b, g + 22, 0, 0.6), (v * 9.0 * b, g + 20, 0, 4.3 * b), (v * 10.4 * b, g + 15, 0, 2.8 * b)), hell)
        r(((v * 9.6 * b, g + 18, 0, 2.7 * b), (v * 11 * b, g + 10, -1, 2.4 * b), (v * 8.6 * b, g + 9, -9, 1.9 * b)), haut if zwerg else kette)
        r(((v * 9.4 * b, g + 9, -7, 2.4 * b), (v * 8.0 * b, g + 9, -11.5, 2.0 * b)), leder, 5)
    r(((0, g - 7, 0, 8.6 * b), (0, g + 5, 0, 6.8 * b)), kette, 8)
    r(((0, g + 3.4, 0, 7.3 * b), (0, g + 6, 0, 7.3 * b)), leder, 8)
    r(((0, g + 5, 0, 6.8 * b), (0, g + 14, 0, 8.4 * b), (0, g + 22, 0, 6.2 * b), (0, g + 24, 0, 2.6 * b)), stahl, 8)
    kopf = g + 24
    r(((0, kopf, 0, 2.6), (0, kopf + 3, 0, 4.0), (0, kopf + 7, 0, 4.4), (0, kopf + 10, 0, 3.4)), haut, 8)
    h.aussen([(-3.3, kopf + 9, -4.5), (3.3, kopf + 9, -4.5), (2.9, kopf + 1, -4.2), (-2.9, kopf + 1, -4.2)], (0, 0, -1), gesicht(zwerg), R, schatten=0.1)
    r(((0, kopf + 8, 0, 5.2), (0, kopf + 11, 0, 4.8), (0, kopf + 15, 0, 2.6), (0, kopf + 17.5, 0, 0.3)), stahl, 8)
    r(((0, kopf + 7.6, 0, 5.5), (0, kopf + 9.0, 0, 5.4)), hell, 8)
    if zwerg:
        r(((0, kopf + 2, -4.4, 3.0), (0, kopf - 6, -9.6, 5.0), (0, kopf - 15, -11.5, 3.6), (0, kopf - 22, -11.0, 0.3)), haar)
        for v in (-1, 1):
            r(((v * 4.4, kopf + 10, 0, 1.6), (v * 8.6, kopf + 12, 0, 1.3), (v * 9.6, kopf + 18, -1, 0.2)), einfarbig((196, 186, 158)), 5)
        r(((9, g - 9, -14, 1.1), (-9, g + 24, -15, 1.1)), leder, 5)
        for zu in (-1, 1):
            m = np.array([-8.0, g + 21.5, -15.0])
            for v in (-1, 1):
                d, q = np.array([0.88, 0.48, 0]) * v, np.array([-0.48, 0.88, 0])
                h.aussen([m + d * 1 + q * 3.4, m + d * 12 + q * 9, m + d * 12 - q * 9, m + d * 1 - q * 3.4], (0, 0, zu), hell, R, schatten=0,
                    umriss=[(0, 0.3), (0.45, 0.18), (0.8, 0), (1, 0.3), (1, 0.7), (0.8, 1), (0.45, 0.82), (0, 0.7)])
    else:
        r(((0, 3, 3.4, 11.5), (0, 24, 3.2, 9.0), (0, kopf - 3, 2.0, 6.2)), tuch_, 8)
        a = len(h.flaechen)
        _hellebarde(h, (12.4, 0.5, -12), (12.4, 84, -12))
        for f in h.flaechen[a:]:
            f.rampe = R
    _umformen(h, ab, _gedreht((x, BODEN, z), -blick))


def torgitter_a() -> Haus:
    """Fallgitter unter einem Zinnenbalken, dahinter der Wächter"""
    h = Haus("torgitter_a", 301)
    E = (rost, "rost")
    h.quader((-86, 62, -9), (86, 84, 9), *D)
    h.quader((-86, 59, -11), (86, 63, 11), *Q)
    for k in range(4):
        m = -64.5 + k * 43
        h.quader((m - 12.5, 84, -9), (m + 12.5, 97, 9), *D, ohne="u")
        h.quader((m - 13.7, 97, -10.2), (m + 13.7, 100, 10.2), *Q, ohne="")
    for v in (-1, 1):
        for k in range(8):                                # Gewände
            breit = 11.0 if k % 2 else 8.0
            x0, x1 = sorted((v * 86, v * (86 - breit)))
            h.quader((x0, BODEN + k * 14.9, -8), (x1, BODEN + (k + 1) * 14.9 - 0.4, 8), *Q, ohne="u")
    for k in range(8):
        x = -66.5 + k * 19
        _rohr(h, (((x, -58.8, 0), 0.2), ((x, -52, 0), 2.6), ((x, -50, 0), 2.0), ((x, 60, 0), 2.0)), *E, 6)
    for y in (-42.0, 22.0):
        h.quader((-78, y - 2.4, -2.8), (78, y + 2.4, 2.8), *E, ohne="")
        for k in range(8):
            x = -66.5 + k * 19
            h.quader((x - 1.4, y - 1.4, -3.8), (x + 1.4, y + 1.4, 3.8), eisen, "eisen")
    _waechter(h, -56, -26, 0.25)
    return _auf_boden(h)


# ---- Portal von Finsterkoppen

def kannelur(f, orte, rng):
    """Pfeiler mit Rillen"""
    farbe = werkstein(f, orte, rng)
    u = (np.arange(f.b) + 0.5) / f.b
    t = (u * 7 - 0.0) % 1
    licht = np.where((u < 0.04) | (u > 0.96), 1.05, 0.62 + 0.55 * t)
    licht[np.abs(t - 0.95) < 0.09] = 1.12
    return farbe * licht[None, :, None]


def halle(f, orte, rng):
    """Blick in eine dunkle Zwergenhalle: Pfeilerreihen, Fackeln, in der Ferne Schwärze"""
    y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
    u, v = x / f.b * 2 - 1, (y / f.h - 0.62) * 1.9        # Fluchtpunkt etwas unter der Mitte
    decke, boden_ = 1.15, 0.62
    tiefe = 1 / np.maximum(np.maximum(np.abs(u), np.where(v < 0, -v / decke, v / boden_)), 0.02)
    wand = np.abs(u) * tiefe > 0.995
    unten = (v > 0) & ~wand
    quer, hoch = u * tiefe, -v * tiefe
    fuge = np.zeros(u.shape, bool)
    reihe = np.floor(hoch * 5)
    fuge |= wand & (((hoch * 5) % 1 < 0.12) | (((tiefe * 1.6 + 0.5 * (reihe % 2)) % 1) < 0.07))
    fuge |= unten & (((tiefe * 1.3) % 1 < 0.09) | ((quer * 3 + 0.5) % 1 < 0.06))
    fuge |= ~wand & ~unten & ((tiefe * 0.8) % 1 < 0.10)
    ton = np.where(unten, 0.46, np.where(wand, 0.56, 0.30)) + 0.05 * rng.random(u.shape)
    pfeiler = wand & ((tiefe * 0.8) % 1 < 0.26)
    ton[pfeiler] = 0.74
    ton[fuge & ~pfeiler] *= 0.55
    ton = ton * np.exp(-0.34 * (tiefe - 1))
    warm = np.zeros(u.shape)
    for d in (1.55, 2.80, 4.05, 5.3):                     # Fackeln an den Pfeilern
        for s in (-1, 1):
            fx, fy = s * 0.93 / d, -0.30 / d
            ab = np.hypot(u - fx, v - fy) * d
            warm += np.exp(-(ab / 0.42) ** 2) * 0.55 / d ** 0.4
    farbe = einfaerben(np.clip(ton * (0.55 + warm), 0, 1), (6, 6, 8), (150, 140, 118))
    farbe += np.array([90, 44, 10]) * (warm * ton)[..., None]
    for d in (1.55, 2.80, 4.05, 5.3):
        for s in (-1, 1):
            fx, fy = s * 0.93 / d, -0.30 / d
            ab = np.hypot((u - fx) * 1.7, v - fy - 0.02) * d
            farbe[ab < 0.085] = (216, 120, 32)
            farbe[ab < 0.045] = (248, 216, 112)
    return farbe


def _dunkler(maler, wert):
    return lambda f, orte, rng: np.asarray(maler(f, orte, rng))[..., :3] * wert


def _aufrundung(h: Haus, r, kaempfer, z0, z1, maler, rampe, teile=10):
    """Tonnengewölbe von innen"""
    w = np.linspace(np.pi, 0, teile + 1)
    for a, b in zip(w, w[1:]):
        p, q = [(r * np.cos(t), kaempfer + r * np.sin(t)) for t in (a, b)]
        h.aussen([(*p, z0), (*q, z0), (*q, z1), (*p, z1)], (-(p[0] + q[0]), -(p[1] + q[1] - 2 * kaempfer), 0), maler, rampe, schatten=0.5)


def portal_a() -> Haus:
    """Portal der Zwerge, zu beiden Seiten gleich: Rundbogen zwischen gerillten Pfeilern, Gebälk mit Zickzackfries und Hämmern, darin ein
    Gang, der in eine Halle führt, davor je zwei Wächter; darüber Fels"""
    h = Haus("portal_a", 311)
    r, kaempfer = 94.0, 20.0
    dunkel_ = (_dunkler(tormauer, 0.55), "halle")
    for nr, richtung in enumerate("ns"):
        s = Seite(h, richtung, 80)
        z = -1 if richtung == "n" else 1
        _arkade(s, [0], r, -106, 106, BODEN, kaempfer, 140, 6)
        _bogenring(s, 0, kaempfer, r, r + 11, 9.0, teile=13, unten=BODEN, stein=L)
        s.kasten(-9, 9, 110, 141, 4, 15, *L, ohne="")     # Schlussstein
        s.flaeche(-7, 7, 118, 133, hammerschild, "banner", aus=15.6, umriss=RUND, schatten=0.1)
        for v in (-1, 1):
            m = v * 138
            s.kasten(m - 32, m + 32, BODEN, 140, -4, 12, *L, ohne="uo", vorn=(kannelur, "kalkstein"))
            s.kasten(m - 36, m + 36, BODEN, -44, -4, 18, *L, ohne="u")
            s.kasten(m - 34, m + 34, -44, -39, -4, 15.5, *L, ohne="u")
            for y0, y1, breit, aus in ((104, 109, 34, 14), (109, 126, 33, 13.2), (126, 131, 36, 17), (131, 140, 38, 19)):
                s.kasten(m - breit, m + breit, y0, y1, -4, aus, *L, ohne="")
            for k in (-1, 0, 1):                          # goldene Rauten am Kapitell
                s.flaeche(m + k * 20 - 6, m + k * 20 + 6, 110.5, 124.5, gold, "lampe", aus=13.8, umriss=[(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)])
        s.kasten(-170, 170, 140, 153, -4, 15, *L, ohne="")
        s.kasten(-168, 168, 153, 184, -4, 12, *L, ohne="uo")
        for k in range(5):                                # Fries aus fünf Feldern, dazwischen Schilde
            m = -132 + k * 66
            s.flaeche(m - 20, m + 20, 156, 181, zickzack, "zwergentor", aus=12.6)
            if k < 4:
                s.flaeche(m + 23, m + 43, 158.5, 178.5, hammerschild, "banner", aus=13.0, umriss=RUND, schatten=0.1)
        s.kasten(-171, 171, 184, 191, -4, 17, *L, ohne="")
        s.kasten(-173, 173, 191, 200, -4, 21, *L, ohne="")
        _felsgitter(h, 312 + nr, ((172 * -z, 78 * z), (-172 * -z, 78 * z)), (0, z), (199, 238, 286, 338, 394, 450))
        for v in (-1, 1):
            _waechter(h, v * 70, 58 * z, (0.0 if z < 0 else np.pi) + v * z * 0.25, True)
    for v in (-1, 1):
        h.aussen([(v * r, kaempfer, -80), (v * r, kaempfer, 80), (v * r, BODEN, 80), (v * r, BODEN, -80)], (-v, 0, 0), *dunkel_, schatten=0.5)
        for z in (-28, 28):
            h.quader((v * r - 5, BODEN, z - 7), (v * r + 5, kaempfer, z + 7), *dunkel_, ohne="u")
    _aufrundung(h, r, kaempfer, -80, 80, *dunkel_)
    # am Ende des Gangs die Halle; von hinten ist das Bild unsichtbar, aus dem Berg sieht man durch den Bogen die Stadt
    h.aussen([(-r, kaempfer + r, 79), (r, kaempfer + r, 79), (r, BODEN, 79), (-r, BODEN, 79)], (0, 0, -1), halle, "halle", schatten=0)
    h.aussen([(-r, BODEN + 0.6, -86), (r, BODEN + 0.6, -86), (r, BODEN + 0.6, 86), (-r, BODEN + 0.6, 86)], (0, 1, 0), _dunkler(tormauer, 0.8), "halle", schatten=0.3)
    return h


def _portalwand(name, saat, v) -> Haus:
    """Mauer neben dem Portal (Modellseite `v` = -1: x -86 … -1), darüber Fels; außen abgeschlossen"""
    h = Haus(name, saat)
    x0, x1 = sorted((v * 86, v * 0.5))
    for z in (-1, 1):
        s = Seite(h, "n" if z < 0 else "s", 80)
        s0, s1 = sorted((x0 * z, x1 * z))
        s.flaeche(s0, s1, BODEN, 196, *D)
        s.kasten(s0, s1, BODEN, -46, 0, 5, *Q, ohne="u")
        s.kasten(s0, s1, 193, 200, -4, 7, *Q, ohne="")
        for k in range(17):                               # Eckquader außen
            breit = 20 if k % 2 else 13
            a, b = sorted((v * 86 * z, v * (86 - breit) * z))
            s.kasten(a, b, -46 + k * 14 + 0.3, -46 + (k + 1) * 14 - 0.3, 0, 2.2, *Q, ohne="uo")
        punkte = ((x1, 78 * z), (x0, 78 * z)) if z < 0 else ((x0, 78 * z), (x1, 78 * z))
        _felsgitter(h, saat + 1 + z, punkte, (0, z), (199, 238, 286, 338, 394, 450))
    aussen = Seite(h, "o" if v > 0 else "w", 86)
    aussen.flaeche(-80, 80, BODEN, 200, *D)
    _felsgitter(h, saat + 5, ((v * 86, 78 * v), (v * 86, -78 * v)), (v, 0), (199, 238, 286, 338, 394, 450))
    return h


def portalwand_l() -> Haus:
    return _portalwand("portalwand_l", 321, 1)


def portalwand_r() -> Haus:
    return _portalwand("portalwand_r", 331, -1)


# ---- Turm im Sumpf

def _stumpf(h: Haus, y0, r0, y1, r1, maler, rampe):
    for k in range(4):
        s = Wand(h, (0, 0), k * 90, 0)
        h.flaeche(s.ort(-r1, y1, r1), s.ort(r1, y1, r1), s.ort(r0, y0, r0), s.ort(-r0, y0, r0), maler, rampe)


def turm_a() -> Haus:
    """Turm des Schwarzmagiers: geschwungener Schaft mit Rippen, Gesimsen und Schlitzfenstern, Spitzdach mit vier glühenden Augen und Hörnern"""
    h = Haus("turm_a", 341)
    fuss = -30.0
    linie = [(fuss, 85.5), (6, 68), (60, 54), (124, 47.5), (190, 44), (226, 48), (260, 54), (308, 48), (360, 44)]
    for (y0, r0), (y1, r1) in zip(linie, linie[1:]):
        _stumpf(h, y0, r0, y1, r1, *T)
    for a in range(4):                                    # Rippen an den Kanten
        vx, vz = ((-1, -1), (1, -1), (1, 1), (-1, 1))[a]
        for (y0, r0), (y1, r1) in zip(linie, linie[1:]):
            _rohr(h, (((vx * r0, y0, vz * r0), 5.0 if y0 < 60 else 4.0), ((vx * r1, y1, vz * r1), 4.0)), turmstein, "ruine", 6)
        _rohr(h, (((vx * 48, 364, vz * 48), 6.0), ((vx * 58, 384, vz * 58), 4.6), ((vx * 60, 404, vz * 60), 3.0), ((vx * 55, 424, vz * 55), 0.3)), turmstein, "ruine", 6)
    for y, r, hoch in ((60, 57, 6), (190, 48, 6), (258, 58, 7), (358, 50, 8)):
        h.quader((-r, y, -r), (r, y + hoch, r), turmstein, "ruine", ohne="")
        h.quader((-r - 2.4, y + hoch - 2.4, -r - 2.4), (r + 2.4, y + hoch, r + 2.4), turmstein, "ruine", ohne="")
    for k in range(4):                                    # Schlitzfenster
        s = Wand(h, (0, 0), k * 90, 0)
        for y, r in ((92, 52.5), (300, 50.6)):
            s.flaeche(-4, 4, y, y + 34, einfarbig((12, 10, 14)), "ruine", aus=r + 1.4, umriss=[(0, 1), (0, 0.3), (0.5, 0), (1, 0.3), (1, 1)])
            for v in (-1, 1):
                s.kasten(min(v * 4, v * 9), max(v * 4, v * 9), y - 2, y + 26, r - 6, r + 3, turmstein, "ruine", ohne="")
            s.kasten(-10, 10, y - 6, y - 2, r - 6, r + 5, turmstein, "ruine", ohne="")
            for v in (-1, 1):
                s.haus.aussen([s.ort(v * 9.5, y + 26, r + 3), s.ort(0, y + 41, r + 3), s.ort(0, y + 33, r + 3), s.ort(v * 3.6, y + 25, r + 3)], np.array(s.ort(0, 0, 1)), turmstein, "ruine")
        _dreieck(h, (0, 450, 0), s.ort(-47, 366, 47), s.ort(47, 366, 47), np.array(s.ort(0, 0.5, 1)), _dunkler(schieferplatten, 0.62), "ruine")
        n = np.array(s.ort(0, 0.55, 0.83))                # glühendes Auge auf der Dachfläche
        mitte, hoch_, quer = np.array(s.ort(0, 390, 33.6)) + n * 2.0, np.array(s.ort(0, 0.86, -0.50)), np.array(s.ort(1, 0, 0))
        for r, maler, rampe, dy in ((14.0, turmstein, "ruine", 0.0), (10.4, einfarbig((92, 14, 8)), "feuer", 0.5), (7.0, einfarbig((200, 48, 16)), "feuer", 0.9), (3.4, einfarbig((248, 176, 72)), "feuer", 1.3)):
            m = mitte + n * dy
            h.aussen([m - quer * r * 0.8 + hoch_ * r, m + quer * r * 0.8 + hoch_ * r, m + quer * r * 0.8 - hoch_ * r, m - quer * r * 0.8 - hoch_ * r], n, maler, rampe, umriss=RUND, schatten=0)
    # Vorbau mit Tür
    h.quader((-30, fuss, -90), (30, 46, -56), *T, ohne="u")
    vorn = Seite(h, "n", 90)
    _bogentuer(h, vorn, -14, 14, fuss, 12, dick=7.0, stein=(turmstein, "ruine"))
    vorn.kasten(-34, 34, 46, 51, -36, 4, turmstein, "ruine", ohne="")
    for v in (-1, 1):
        h.quader((v * 30 - 4, fuss, -95), (v * 30 + 4, 46, -88), turmstein, "ruine", ohne="uo")
        h.aussen([(0, 78, -88), (v * 34, 51, -88), (v * 34, 51, -52), (0, 78, -52)], (v, 1, 0), _dunkler(schieferplatten, 0.62), "ruine")
        _saeule(h, v * 30, -91.5, ((51, 3), (56, 5), (62, 6), (66, 4.4), (69, 0.4)), maler=turmstein, rampe="ruine", seiten=6)
    _dreieck(h, (0, 78, -88), (-34, 51, -88), (34, 51, -88), (0, 0, -1), *T)
    vorn.flaeche(-7, 7, 54, 68, einfarbig((200, 48, 16)), "feuer", aus=-1.4, umriss=RUND, schatten=0)
    return h


def ufer(f, orte, rng):
    """Uferhang: unten nasser Schlamm, nach oben Gras und Moos"""
    y = orte[..., 1] + 4 * _flecken(orte * 0.4)
    wert = 0.42 + 0.16 * _korn(f, rng) + 0.16 * _flecken(orte * 1.1)
    erde_ = einfaerben(wert, (26, 19, 12), (110, 86, 54))
    gruen = np.clip((y + 53) / 9, 0, 0.85)[..., None]
    nass = np.clip((-55 - y) / 4, 0, 1)[..., None] * 0.45
    return (erde_ * (1 - gruen) + einfaerben(wert, (24, 34, 15), (96, 112, 50)) * gruen) * (1 - nass)


def _hang(name, saat, hoehe, steine) -> Haus:
    """Boden mit der Höhe `hoehe(x, z)`, an den Rändern genau, innen etwas uneben"""
    h = Haus(name, saat)
    rng = np.random.default_rng(saat)
    n = 6
    x = np.linspace(-86, 86, n + 1)
    p = [[np.array([a, hoehe(a, b) + 0.05 + (rng.uniform(-1.0, 3.0) if 0 < i < n and 0 < k < n else 0), b]) for i, a in enumerate(x)] for k, b in enumerate(x)]
    for k in range(n):
        for i in range(n):
            h.aussen([p[k][i], p[k][i + 1], p[k + 1][i + 1], p[k + 1][i]], (0, 1, 0), ufer, "huegel", schatten=0.3)
    for sx, sz, r in steine:
        ab = len(h.flaechen)
        _brocken(h, (0, BODEN + r * 0.3, 0), (r, r * 0.7, r * 0.9), saat + int(sx))
        _umformen(h, ab, lambda q, sx=sx, sz=sz: q + np.array([sx, hoehe(sx, sz) - BODEN - 1.5, sz]))
    ab = len(h.flaechen)
    orte = [(a, b) for a, b in rng.uniform(-70, 70, (16, 2)) if hoehe(a, b) > -54]
    _grasbueschel(h, orte, 13, 17)
    _umformen(h, ab, lambda q: q + np.array([0, hoehe(q[0], q[2]) - BODEN, 0]))
    return h


def inselufer_a() -> Haus:
    return _hang("inselufer_a", 351, lambda x, z: -45.0 - z * 15 / 86, ((-50, 60, 11), (44, 68, 8), (62, -10, 7)))


def inselufer_ecke() -> Haus:
    """Hoch ist nur die Ecke rechts hinten (+x, -z), wo der Turm anschließt"""
    return _hang("inselufer_ecke", 352, lambda x, z: -60.0 + 30 * (x + 86) / 172 * (86 - z) / 172, ((-30, 10, 10), (20, 60, 9), (-60, -40, 7)))


# ---- Häuser im Sumpf

wandbrett = bretter_senk
B = (wandbrett, RB)
SCHINDEL = dict(maler=holzschindeln, holz=balken_rot, rampe=RB, dachrampe="schindelholz", firstmaler=holzschindeln)


def _kamin(h: Haus, x, z, y0, y1, r=9.0):
    h.quader((x - r, y0, z - r), (x + r, y1, z + r), feldmauer, "findling", ohne="u")
    h.quader((x - r - 2, y1, z - r - 2), (x + r + 2, y1 + 4, z + r + 2), *Q, ohne="")
    h.quader((x - r * 0.55, y1 + 4, z - r * 0.55), (x + r * 0.55, y1 + 4.4, z + r * 0.55), einfarbig((16, 12, 10)), "findling", ohne="u")


def waldhaus_a() -> Haus:
    """Zweistöckiges Holzhaus auf Feldsteinsockel: senkrechte Bretter zwischen kräftigen Balken, Vordach über der Tür, Holzstapel"""
    h = Haus("waldhaus_a", 361)
    first, neigung = 122.0, 1.04
    _dachteil(h, first, neigung, 0.0, (84, 84), -90, 90, False, 2.5, **SCHINDEL)
    vorn, hinten, ost, west = Seite(h, "n", 80, balken_rot), Seite(h, "s", 80, balken_rot), Seite(h, "o", 74, balken_rot), Seite(h, "w", 74, balken_rot)
    traufe = first - 3 - neigung * 74
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=RB, **mehr)
    for seite, halb in ((vorn, 74), (hinten, 74), (ost, 80), (west, 80)):
        seite.flaeche(-halb, halb, -46, traufe, *B)
        for s0, s1 in (((-halb - 2, 24), (60, halb + 2)) if seite is vorn else ((-halb - 2, halb + 2),)):
            seite.kasten(s0, s1, BODEN, -45, 0, 3.0, feldmauer, "findling", ohne="u")
        if seite in (vorn, hinten):
            seite.flaeche(-halb, halb, traufe, first - 3, *B, umriss=[(0.5, 0), (1, 1), (0, 1)])
            b(seite, -halb, 40, halb, 40, dick=6, tief=3.0, enden=True)
            b(seite, 0, 88, 0, first - 9, dick=5, tief=2.6)
            b(seite, -26, 86, 26, 86, dick=5, tief=3.0)
            _gastfenster(seite, 0, 7.5, 54, 76, laeden=8.0)
            for v in (-1, 1):
                b(seite, *((44, 44, 30, 62) if v > 0 else (-30, 62, -44, 44)), dick=4.4, tief=2.4)
        b(seite, -halb, 5, halb, 5, dick=7, tief=3.4, enden=True)
        for s in (-halb + 3, halb - 3):
            b(seite, s, -45, s, min(traufe, 42), dick=7, tief=2.8)
        for s in ((-42, 42) if seite not in (ost, west) else (-40, 40)):
            _gastfenster(seite, s, 7.5, 13, 35, laeden=8.0)
        if seite is not vorn:
            for s in (-40, 40):
                _gastfenster(seite, s, 7.5, -29, -7, laeden=8.0)
    _gastfenster(vorn, -38, 7.5, -29, -7, laeden=8.0)
    from haeuser_grafik import tuer
    vorn.flaeche(28, 56, -56, 0, tuer, "tuerbild", aus=0.5)
    for s in (25.5, 58.5):
        vorn.kasten(s - 2.5, s + 2.5, -56, 1, 0, 3.6, *W, ohne="u")
    vorn.kasten(20, 64, BODEN, -56, 0, 13, *Q, ohne="u")
    o = vorn.ort                                          # Vordach
    h.aussen([o(20, 13, 2), o(64, 13, 2), o(66, 4, 23), o(18, 4, 23)], (0, 1, -0.4), holzschindeln, "schindelholz")
    h.aussen([o(20, 11, 2), o(64, 11, 2), o(66, 2, 23), o(18, 2, 23)], (0, -1, 0.4), *W)
    vorn.kasten(18, 66, 1.6, 4.4, 21, 23.2, *W, ohne="")
    for s in (21, 63):
        x, _, z = o(s, 0, 20)
        _rohr(h, (((x, BODEN + 0.3, z), 2.2), ((x, 3, z), 2.0)), *W, 6)
    _laterne(vorn, 12, -4)
    from haeuser_grafik import scheite, scheitseite
    ost.kasten(-30, 30, BODEN + 1, -36, 3.4, 18, scheitseite, "stirn", ohne="u", vorn=(scheite, "stirn"))
    h.aussen([ost.ort(-34, -27, 2), ost.ort(34, -27, 2), ost.ort(34, -33, 22), ost.ort(-34, -33, 22)], (1, 1, 0), holzschindeln, "schindelholz")
    west.flaeche(-74, -30, BODEN, 30, efeu, "laub", aus=1.6, schnitt=True, schatten=0.3)
    hinten.flaeche(30, 72, BODEN, 6, efeu, "laub", aus=1.6, schnitt=True, schatten=0.3)
    _kamin(h, 30, 30, 70, 132)
    _fass(h, 64, -92, 9, 24)
    return h


def _schaedel(h: Haus, mitte, r, blick=0.0):
    """Totenschädel, `blick` 0 = nach -z"""
    ab = len(h.flaechen)
    bein, dunkel_ = einfarbig((206, 198, 170)), einfarbig((30, 20, 18))
    _rohr(h, (((0, 0.55 * r, 0.75 * r), 0.3 * r), ((0, 0.5 * r, 0.3 * r), 0.85 * r), ((0, 0.4 * r, -0.35 * r), 0.8 * r), ((0, 0.25 * r, -0.85 * r), 0.42 * r)), bein, "tafel", 8)
    h.quader((-0.42 * r, -0.62 * r, -0.86 * r), (0.42 * r, -0.05 * r, -0.2 * r), bein, "tafel", ohne="")
    for v in (-1, 1):
        h.aussen([(v * 0.30 * r - 0.2 * r, 0.52 * r, -0.90 * r), (v * 0.30 * r + 0.2 * r, 0.52 * r, -0.90 * r), (v * 0.30 * r + 0.2 * r, 0.10 * r, -0.95 * r), (v * 0.30 * r - 0.2 * r, 0.10 * r, -0.95 * r)],
            (0, 0, -1), dunkel_, "tafel", umriss=RUND, schatten=0)
    h.aussen([(-0.4 * r, -0.30 * r, -0.90 * r), (0.4 * r, -0.30 * r, -0.90 * r), (0.4 * r, -0.42 * r, -0.90 * r), (-0.4 * r, -0.42 * r, -0.90 * r)], (0, 0, -1), dunkel_, "tafel", schatten=0)
    _umformen(h, ab, _gedreht(mitte, -blick))


def hexenhaus_a() -> Haus:
    """Windschiefe Hexenhütte: krummes hohes Dach, schiefer Kamin, Kessel überm Feuer, Kräuter unter der Traufe, Besen und Schädel"""
    from haeuser_grafik import buendel, tuer
    h = Haus("hexenhaus_a", 371)
    first, neigung = 100.0, 1.42
    _dachteil(h, first, neigung, 0.0, (64, 66), -63.6, 63.6, False, 7.0, **SCHINDEL)
    vorn, hinten, ost, west = (Seite(h, r, 54, balken_rot) for r in "nsow")
    traufe = first - 3 - neigung * 54
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=RB, **mehr)
    for seite in (vorn, hinten, ost, west):
        seite.flaeche(-54, 54, BODEN, traufe, *B)
        if seite in (vorn, hinten):
            seite.flaeche(-54, 54, traufe, first - 3, *B, umriss=[(0.5, 0), (1, 1), (0, 1)])
            b(seite, -52, 9, 52, 13, dick=6, tief=3.2, enden=True)
            b(seite, -24, 50, 24, 47, dick=5, tief=2.6)
            seite.flaeche(-8, 8, 24, 40, einfarbig((20, 14, 12)), RB, aus=1.0, umriss=RUND)
            _bogenring(seite, 0, 32, 8, 11, 3.0, teile=9, rund=2 * np.pi, stein=W)
        for s in (-51, 51):
            b(seite, s, BODEN + 1, s, traufe if seite in (ost, west) else 10, dick=7, tief=2.8)
        if seite is not vorn:
            _gastfenster(seite, -4, 7.5, -30, -8, laeden=8.0)
    # Tür links, Fenster rechts (von vorn gesehen)
    vorn.flaeche(-40, -12, -58, -2, tuer, "tuerbild", aus=0.5)
    for s in (-42.4, -9.6):
        vorn.kasten(s - 2.4, s + 2.4, BODEN, -1, 0, 3.6, *W, ohne="u")
    b(vorn, -47, 0, -5, 2.5, dick=5, tief=4.6, enden=True)
    vorn.kasten(-44, -8, BODEN, -57.6, 0, 14, *Q, ohne="u")
    _gastfenster(vorn, 24, 7.5, -30, -8, laeden=8.0)
    _schaedel(h, vorn.ort(-26, 10, 7), 4.6)
    for s, art in ((42, 0), (33, 1), (10, 2), (1, 0)):  # Kräuterbündel
        vorn.flaeche(s - 4, s + 4, -10 if s != 33 else -4, 9, buendel(art), "kraut", aus=5.0, schnitt=True, schatten=0.2)
    for seite, s in ((west, 20), (ost, -34)):
        seite.flaeche(s - 16, s + 16, BODEN, 8, efeu, "laub", aus=1.4, schnitt=True, schatten=0.3)
        seite.flaeche(-46, 46, traufe - 16, traufe + 1, moosbart, "laub", aus=8.0, schnitt=True, schatten=0.2)
    ab = len(h.flaechen)
    _kamin(h, -30, 20, 30, 88, 8.0)
    _umformen(h, ab, lambda p: p + np.array([-0.0022 * max(p[1] - 30, 0) ** 2, 0, 0.0010 * max(p[1] - 30, 0) ** 2]))
    _umformen(h, 0, lambda p: p + np.array([0.11 * max(p[1], 0), 0, 0]))   # über den Wänden neigt sich alles
    # Besen
    a, c = np.array(vorn.ort(-54, BODEN + 13, 11)), np.array(vorn.ort(-51, -6, 3.4))
    _rohr(h, ((tuple(a), 0.9), (tuple(c), 0.9)), holz_hell, "stirn", 5)
    _rohr(h, ((tuple(a + (0, 3, 0)), 1.4), (tuple(a - (0, 2, 0)), 3.4), (tuple(a - (0, 12.4, -0.6)), 4.6)), einfarbig((150, 112, 62)), "stirn", 7)
    # Kessel am Dreibein
    kx, kz = -62.0, -78.0
    for k in range(3):
        w = k * 2.094 + 0.5
        _rohr(h, (((kx + 17 * np.cos(w), BODEN + 0.4, kz + 17 * np.sin(w)), 1.2), ((kx - 1.5 * np.cos(w), -22, kz - 1.5 * np.sin(w)), 1.0)), *W, 5)
    _rohr(h, (((kx, -25, kz), 0.5), ((kx, -39, kz), 0.5)), eisen, "eisen", 4)
    _saeule(h, kx, kz, ((-52, 4), (-49, 8), (-44, 9.4), (-40, 8), (-38.6, 9)), maler=eisen, rampe="eisen", seiten=9)
    _saeule(h, kx, kz, ((-39.2, 7.6), (-39.1, 0.2)), maler=einfarbig((96, 128, 48)), rampe="kraut", seiten=9)
    for k in range(3):
        w = k * 2.094
        _rohr(h, (((kx - 11 * np.cos(w), -58, kz - 11 * np.sin(w)), 1.9), ((kx + 7 * np.cos(w), -57.5, kz + 7 * np.sin(w)), 1.7)), *W, 5)
    _saeule(h, kx, kz, ((BODEN + 0.5, 6), (-57, 5), (-52, 0.4)), maler=feuer, rampe="feuer", seiten=6)
    _grasbueschel(h, ((70, -60), (-74, -30), (-70, 40), (66, 30), (30, 74), (10, -80)), 13, 18)
    return _auf_boden(h)


# ---- Truhe und Skelett

def truhe_a() -> Haus:
    """Halb eingesunkene Schatztruhe mit Messingbändern und Vorhängeschloss"""
    h = Haus("truhe_a", 381)
    rng = np.random.default_rng(4)
    GO = (_dunkler(gold, 0.72), "lampe")
    ab = len(h.flaechen)
    x, z, y = 27.0, 14.0, 15.0
    h.quader((-x, -4, -z), (x, y, z), *W, ohne="tu")
    w = np.linspace(0, np.pi, 8)
    bogen = lambda t, r=0.0: (-(z + r) * np.cos(t), y + 1.4 + (10.5 + r) * np.sin(t))
    for a, b in zip(w, w[1:]):
        (za, ya), (zb, yb) = bogen(a), bogen(b)
        h.aussen([(-x, ya, za), (x, ya, za), (x, yb, zb), (-x, yb, zb)], (0, np.sin((a + b) / 2), -np.cos((a + b) / 2)), *W)
        for s in (-x + 3, 0.0, x - 3):                    # Bänder über den Deckel
            (zc, yc), (zd, yd) = bogen(a, 0.8), bogen(b, 0.8)
            h.aussen([(s - 2.6, yc, zc), (s + 2.6, yc, zc), (s + 2.6, yd, zd), (s - 2.6, yd, zd)], (0, np.sin((a + b) / 2), -np.cos((a + b) / 2)), *GO)
    umriss = [(0.5 - 0.5 * np.cos(t), 1 - np.sin(t)) for t in w]
    for v in (-1, 1):
        h.aussen([(v * x, y + 11.9, -z), (v * x, y + 11.9, z), (v * x, y + 1.4, z), (v * x, y + 1.4, -z)], (v, 0, 0), stirnholz, "stirn", umriss=umriss)
        _rohr(h, tuple(((v * (x + 1.6 + 2.2 * np.sin(t)), 9 - 3.4 * np.sin(t), -5 * np.cos(t)), 0.9) for t in np.linspace(0, np.pi, 6)), eisen, "eisen", 5)
    for s in (-x + 3, 0.0, x - 3):
        for zz in (-z, z):
            h.quader((s - 2.6, -4, zz - 0.8), (s + 2.6, y, zz + 0.8), *GO, ohne="u")
    for y0, y1 in ((y - 2.6, y + 1.8),):
        h.quader((-x - 0.9, y0, -z - 1.0), (x + 0.9, y1, z + 1.0), *GO, ohne="tu")
    h.quader((-4, y - 3, -z - 2.2), (4, y + 5, -z), *GO, ohne="s")
    h.quader((-3.6, y - 11, -z - 4.0), (3.6, y - 4, -z - 1.4), eisen, "eisen", ohne="")
    _rohr(h, tuple(((2.4 * np.cos(t), y - 4 + 3.6 * np.sin(t), -z - 2.7), 0.7) for t in np.linspace(0, np.pi, 6)), eisen, "eisen", 5)
    h.quader((-0.8, y - 9, -z - 4.3), (0.8, y - 6, -z - 4.0), einfarbig((14, 12, 12)), "eisen", ohne="s")
    _umformen(h, ab, _gedreht((0, BODEN + 1.5, 4), 0.18, 0.05, -0.17))
    for k in range(9):                                    # Laub und Erde am Rand
        a = k * 0.7 + rng.uniform(0, 0.3)
        _brocken(h, (33 * np.cos(a), BODEN, 4 + 21 * np.sin(a)), (rng.uniform(5, 10), rng.uniform(2, 4), rng.uniform(4, 8)), 60 + k, maler=ufer)
    _grasbueschel(h, ((-40, -18), (36, -20), (44, 26), (-30, 34), (4, 36)), 12, 18)
    return h


def blutlache(f, orte, rng):
    y, x = np.mgrid[0:f.h, 0:f.b] + 0.5
    u, v = x / f.b * 2 - 1, y / f.h * 2 - 1
    da = np.hypot(u, v) + 0.35 * (rauschen((f.h, f.b), 9, 3) - 0.5) < 0.78
    farbe = einfaerben(0.4 + 0.3 * rauschen((f.h, f.b), 6, 5), (34, 12, 10), (78, 26, 18))
    return np.dstack([farbe, da.astype(float)])


def skelett_a() -> Haus:
    """Skelett auf dem Rücken, den Kopf nach hinten, daneben ein rostiges Schwert und Reste des Wamses"""
    h = Haus("skelett_a", 391)
    ab = len(h.flaechen)
    bein = einfarbig((164, 152, 118))
    K = (bein, "tafel")
    r = lambda *p, seiten=5: _rohr(h, tuple(((a, b, c), d) for a, b, c, d in p), *K, seiten)
    knochen = lambda p, q, d: r((*p, d * 1.6), (*(np.array(p) * 0.85 + np.array(q) * 0.15), d), (*(np.array(p) * 0.15 + np.array(q) * 0.85), d), (*q, d * 1.6))
    h.aussen([(-26, 0.5, -6), (24, 0.5, -6), (24, 0.5, 44), (-26, 0.5, 44)], (0, 1, 0), blutlache, "tafel", schnitt=True, schatten=0)
    for k in range(9):                                    # Wirbel
        r((0, 3.0, -2 + k * 4.6, 1.8), (0, 3.4, 1 + k * 4.6, 1.8))
    for k in range(6):                                    # Rippen
        z, weit = 13 + k * 4.4, (8, 10, 11, 11, 10, 7)[k]
        for v in (-1, 1):
            r((0, 3, z, 0.9), (v * weit * 0.8, 3.4, z - 1, 0.9), (v * weit, 6.5, z - 2, 0.8), (v * weit * 0.7, 10.5, z - 3, 0.8), (v * 1.5, 11.4, z - 3, 0.7))
    r((0, 11.5, 11, 1.2), (0, 11.5, 34, 1.5))
    for v in (-1, 1):
        r((v * 1, 9.5, 37, 1.0), (v * 12, 7, 39, 1.1))
        r((0, 3, -3, 2.0), (v * 6, 5, -5, 2.6), (v * 9, 3, -2, 1.4))
        knochen((v * 6.5, 3.2, -6), (v * 11, 4.4, -29), 1.6)
        knochen((v * 11, 3.6, -30), (v * (9 if v > 0 else 16), 2, -52), 1.3)
        r((v * (9 if v > 0 else 16), 2, -52, 1.3), (v * (9 if v > 0 else 16) + v * 2, 5, -58, 0.8))
    knochen((12, 6, 38), (27, 2.4, 26), 1.3)
    knochen((27, 2.4, 26), (35, 1.8, 8), 1.0)
    knochen((-12, 6, 38), (-27, 2.4, 46), 1.3)
    knochen((-27, 2.4, 46), (-25, 2.0, 66), 1.0)
    for (hx, hz), d in (((35, 8), (0.4, -1)), ((-25, 66), (0.1, 1))):
        for k in range(4):
            w = np.arctan2(d[1], d[0]) + (k - 1.5) * 0.3
            r((hx, 1.6, hz, 0.8), (hx + 8 * np.cos(w), 1.2, hz + 8 * np.sin(w), 0.4), seiten=4)
    n = len(h.flaechen)
    _schaedel(h, (0, 0, 0), 7.6)
    _umformen(h, n, _gedreht((1, 6.0, 53), 0.35, -1.05))
    # Schwert
    for zu, y in ((1, 1.5),):
        h.aussen([(44, y, -34), (48, y, -34), (48, y, 6), (44, y, 6)], (0, 1, 0), rost, "rost", umriss=[(0.5, 0), (1, 0.1), (1, 1), (0, 1)])
    r((39, 1.6, 7, 1.2), (53, 1.6, 7, 1.2))
    _rohr(h, (((46, 1.6, 7), 1.1), ((46, 1.6, 17), 1.1), ((46, 1.6, 18), 1.9)), eisen, "eisen", 5)
    _umformen(h, ab, _gedreht((0, BODEN, 0), 0.45))
    _grasbueschel(h, ((-52, -20), (56, 40), (-40, 66), (20, -72), (60, -46)), 14, 18)
    return h


# ---- Ausgänge

def fernblick(f, orte, rng):
    """Blick aus dem Sumpf ins offene Land: ferne Hügel, Baumreihen, ein See und der Weg dorthin; oben frei"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b] + 0.5
    u, v = x / b, y / h
    bild = np.zeros((h, b, 4))
    linie = lambda saat, teile, hoch: (np.interp(u[0] * teile, np.arange(teile + 1), np.random.default_rng(saat).random(teile + 1)) * hoch)[None]
    def setze(da, farbe):
        bild[da, :3] = farbe[da] if np.ndim(farbe) == 3 else farbe
        bild[da, 3] = 1
    korn = rauschen((h, b), 5, 7)
    setze(v > 0.40 - linie(1, 5, 0.16), einfaerben(0.45 + 0.2 * korn, (70, 92, 104), (120, 142, 148)))
    kronen = 0.055 * np.abs(np.sin(u * 61 + 2 * np.sin(u * 17))) + 0.03 * rauschen((h, b), 3, 4)[0]
    for tief, saat, teile, hoch, ton0, ton1 in ((0.44, 2, 9, 0.14, (44, 66, 58), (88, 112, 84)), (0.52, 3, 7, 0.22, (22, 42, 26), (78, 104, 52))):
        kante = tief - linie(saat, teile, hoch) - kronen
        licht = 0.55 - 1.9 * (v - kante) + 0.5 * (korn - 0.5)
        setze(v > kante, einfaerben(np.clip(licht, 0, 1), ton0, ton1))
    setze((np.abs(v - 0.535) < 0.028) & (u > 0.52), einfaerben(0.5 + 0.4 * np.sin(v * 160), (92, 116, 140), (164, 186, 200)))
    wiese = einfaerben(np.clip(0.75 - 0.9 * (v - 0.55) + 0.35 * (korn - 0.5) + 0.12 * np.sin(v * 40 + 5 * korn), 0, 1), (36, 50, 26), (118, 130, 72))
    setze(v > 0.56, wiese)
    t = np.clip((v - 0.56) / 0.44, 0, 1)
    mitte, weit = 0.50 + 0.10 * np.sin((1 - t) * 3.0) * (1 - t), 0.012 + 0.30 * t ** 1.5
    ab = np.abs(u - mitte) / weit + 0.2 * (korn - 0.5)
    setze((v > 0.56) & (ab < 1), einfaerben(0.62 - 0.25 * ab + 0.25 * (korn - 0.5), (78, 52, 30), (178, 142, 98)))
    for bx, gross in ((0.10, 0.62), (0.86, 0.52), (0.72, 0.26)):   # einzelne Bäume
        fuss = 0.56 + gross * 0.36
        stamm = (np.abs(u - bx) < 0.010 * (0.5 + gross)) & (v < fuss) & (v > fuss - gross * 0.6)
        setze(stamm, np.array([58, 38, 24.0]))
        zug = np.random.default_rng(int(bx * 100))
        for _ in range(int(20 + 40 * gross)):
            w, d = zug.random() * 6.3, np.sqrt(zug.random())
            cx, cy = bx + 0.12 * gross * d * np.cos(w), fuss - gross * 0.62 + 0.26 * gross * d * np.sin(w)
            da = np.hypot((u - cx) * b, (v - cy) * h) < h * 0.05 * (0.5 + gross)
            hell = np.clip(0.5 - 1.1 * (cy - fuss + gross * 0.62) / gross + zug.normal(0, 0.12), 0, 1)
            setze(da, einfaerben(np.array([hell]), (24, 40, 18), (116, 138, 58))[0])
    return bild


def _ausgang(name, saat, steg) -> Haus:
    h = Haus(name, saat)
    rng = np.random.default_rng(saat)
    if steg:
        _bohlen(h, -86, 60, (-66, 66), True, rng)
        _handlauf(h, [((66, -86), (66, 58)), ((-66, -86), (-66, 58))], rng)
    h.aussen([(-86, 14, 60), (86, 14, 60), (86, BODEN, 60), (-86, BODEN, 60)], (0, 0, -1), fernblick, "fernblick", schnitt=True, schatten=0)
    _grasbueschel(h, ((-78, 54), (-72, 40), (76, 54), (80, 38), (-50, 56), (48, 56)) if not steg else ((-78, 54), (-76, 36), (77, 54), (78, 30)), 16, 20)
    return h


def ausgang_a() -> Haus:
    return _ausgang("ausgang_a", 401, False)


def ausgang_steg() -> Haus:
    return _ausgang("ausgang_steg", 402, True)


HAEUSER = {f.__name__: f for f in (torgitter_a, portal_a, portalwand_l, portalwand_r, turm_a, inselufer_a, inselufer_ecke, waldhaus_a, hexenhaus_a, truhe_a, skelett_a,
    ausgang_a, ausgang_steg)}
