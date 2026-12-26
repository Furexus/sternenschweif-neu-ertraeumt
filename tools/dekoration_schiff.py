"""Das Schiff rings um das Kampfdeck (Fortsetzung von tools/dekoration_riesen.py): Bordwand, Rumpf, Bug, Kajuete, Grossmast, Beiboot,
Luke, Rotzen. `FightSurroundings` stellt sie fest auf (`SHIP`), ausgewuerfelt wird nichts davon (Gewicht 0).
Das Schiff laeuft laengs der Zeilen (b), der Bug liegt vorn links, das Heck hinten rechts."""
import math

import numpy as np

import dekoration_modelle as M
from dekoration_modelle import F, LISTE, block, deko
from dekor3d import drehung, norm

M.STOFFE.update({
    "planke": {"farben": "200800 300C04 411404 511804 652404 713018 7D4120", "rausch": (3.0, 0.12), "korn": 0.06},
    "segel": {"farben": "51493C 696151 8A8265 A69A79 BEAA92 C7BEA6", "rausch": (9.0, 0.06), "korn": 0.03},
    "segel_rot": {"farben": "300C04 411008 5D200C 713018 863414", "rausch": (9.0, 0.06), "korn": 0.03},
    "tau": {"farben": "3C280C 514114 7D5D24 8E7D51", "gewicht": 1.5, "korn": 0.08},
})
VORHER = set(LISTE)
H = 1 / math.cos(math.radians(30))   # Hoehe eines Bildpunkts in Einheiten
KASTELL = 36 * H


def schiff(name, a, b, titel, links, rechts, hoch, tief=10, **kw):
    assert name not in VORHER, "Name schon vergeben: " + name
    return deko(name, "zusatz" if max(a, b) < 3 else "riese", "", block(a, b), kw.pop("niedrig", False), titel, links=links, rechts=rechts, hoch=hoch, tief=tief,
                gewicht=0.0, **kw)


def planken(s, mitte, masse, reihen, stoff="planke", heller=0.0):
    """Waagrechte Planken uebereinander"""
    h = masse[2] / reihen
    for i in range(reihen):
        s.quader((mitte[0], mitte[1], mitte[2] - masse[2] / 2 + (i + 0.5) * h), (masse[0], masse[1], h - 0.5), stoff, heller + 0.05 * ((i * 7) % 3 - 1))


@schiff("ship_rail", 1, 4, "Reling", 16, 50, 60, beide=True, niedrig=True)
def _(s):
    m = 1.5 * F
    planken(s, (-F / 2 + 1.4, m, 7.5), (2.8, 4 * F, 13), 4)
    for i in range(4):
        s.quader((-F / 2 + 3, i * F, 9.5), (3.6, 3.2, 19), "planke", 0.06)
    s.quader((-F / 2 + 2.4, m, 20), (5.4, 4 * F, 2.4), "planke", 0.12)


@schiff("ship_hull", 1, 4, "Bordwand mit Rumpf", 16, 62, 60, 60)
def _(s):
    s.boden = -46
    m = 1.5 * F
    planken(s, (F / 2 - 1.4, m, 7.5), (2.8, 4 * F, 13), 4)
    s.quader((F / 2 - 2.0, m, 16), (6, 4 * F, 2.4), "planke", 0.14)
    s.quader((F / 2 + 1, m, 0), (3.6, 4 * F, 3), "planke", 0.14)
    for i in range(8):      # der Rumpf zieht nach unten ein
        s.quader((F / 2 - 0.6 - (i / 7) ** 1.6 * 9, m, -4 - i * 5.0), (4, 4 * F, 4.7), "planke", -0.04 - 0.035 * i + 0.04 * (i % 2))
    for i in range(4):
        s.quader((F / 2 + 0.6, i * F, 7), (2, 2.8, 15), "planke", 0.08)


def _kajuete(s):
    planken(s, (-1.5 * F, F / 2 - 1.5, KASTELL / 2), (4 * F, 3, KASTELL), 8)
    s.quader((-1.5 * F, F / 2 - 2.4, KASTELL - 1.4), (4 * F, 6, 3), "planke", 0.14)
    s.quader((-1.5 * F, F / 2 - 2.0, 1.4), (4 * F, 4.4, 2.8), "planke", 0.08)
    s.quader((-3.4 * F, F / 2 - 2.4, KASTELL / 2), (3.4, 5, KASTELL), "planke", 0.08)


@schiff("ship_cabin", 4, 1, "Kajütenwand", 54, 16, 90)
def _(s):
    _kajuete(s)


@schiff("ship_cabin_window", 4, 1, "Kajütenwand mit Fenstern", 54, 16, 90)
def _(s):
    _kajuete(s)
    for a in (-2.4, -0.9):
        s.quader((a * F, F / 2 - 3.4, 22), (13, 1.2, 14), "planke", 0.2)
        s.quader((a * F, F / 2 - 4.0, 22), (10.4, 1, 11.4), "glut", -0.35)
        s.quader((a * F, F / 2 - 4.7, 22), (1.2, 0.8, 11.4), "planke", 0.05)
        s.quader((a * F, F / 2 - 4.7, 22), (10.4, 0.8, 1.2), "planke", 0.05)


@schiff("ship_cabin_door", 4, 1, "Kajütentür", 54, 16, 90)
def _(s):
    _kajuete(s)
    a = -1.6 * F
    s.quader((a, F / 2 - 3.4, 16), (21, 1.4, 32), "planke", 0.2)
    for i in range(4):
        s.quader((a - 6.4 + i * 4.3, F / 2 - 4.2, 14.4), (4, 1.2, 28), "holz", -0.05 + 0.05 * (i % 2))
    for h in (6, 23):
        s.quader((a, F / 2 - 5, h), (16, 0.8, 1.8), "eisen")
    s.kugel((a + 5.4, F / 2 - 5.4, 14), 1.2, "gold")
    s.kette([(a - 17, F / 2 - 4, 31), (a - 17, F / 2 - 9, 31)], 0.7, 0.7, "eisen")
    s.kugel((a - 17, F / 2 - 9, 27), (2.6, 2.6, 3.2), "glut")
    s.kugel((a - 17, F / 2 - 9, 30.4), (2.8, 2.8, 1), "eisen")


@schiff("ship_stairs", 3, 4, "Treppe zum Achterdeck", 40, 50, 96)
def _(s):
    n = 9
    for i in range(n):
        y, h = (-0.4 + i * 3.8 / n) * F, (i + 1) * KASTELL / n
        s.quader((-F, y, h - 1.2), (2.2 * F, 3.8 * F / n + 1.6, 2.4), "planke", 0.12)
        s.quader((-F, y + 2.4, h / 2 - 1), (2.1 * F, 1, h - 1), "planke", -0.16)
    for a in (-2.15, 0.15):
        s.kette([(a * F, -0.5 * F, 2), (a * F, 3.4 * F, KASTELL)], 2.2, 2.2, "planke", 0.05)
        for i in range(4):
            y, h = (-0.4 + i * 1.2) * F, KASTELL * (i * 1.2 / 3.9)
            s.kette([(a * F, y, h), (a * F, y, h + 17)], 1.2, 1.2, "planke", 0.06)
        s.kette([(a * F, -0.5 * F, 17), (a * F, 3.4 * F, KASTELL + 17)], 1.5, 1.5, "planke", 0.14)


def _mast(s, hoehe, r):
    x, y = -F / 2, F / 2
    s.walze((x, y, 0), r + 4, 3, "planke", 0.06)
    s.kette([(x, y, 0), (x, y, hoehe)], r, r * 0.62, "rinde_braun", 0.04)
    for h in (14, 17, 58, 61, 104, 107):
        s.walze((x, y, h), r * (1 - 0.38 * h / hoehe) + 0.9, 1.6, "tau")
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):      # Nagelbank
        s.quader((x + a * 11, y + b * 11, 6), (2.6, 2.6, 12), "planke", 0.05)
    for d in (-11, 11):
        s.quader((x + d, y, 11.6), (2.6, 25, 2.2), "planke", 0.12)
        s.quader((x, y + d, 11.6), (25, 2.6, 2.2), "planke", 0.12)
    for i in range(5):
        s.kugel((x + 12.4, y - 9 + i * 4.5, 8.4), (1.6, 1.7, 3.2), "tau", 0.08 * (i % 2))
    return x, y


def _wanten(s, x, y, hoehe, weit):
    """Taue vom Mast zur Reling mit Webeleinen (`weit` > 0: hinten, < 0: vorn)"""
    unten = [np.array([x - weit, y + d, 18.0]) for d in (-26, -13, 0, 13, 26)]
    oben = np.array([x - 2, y, hoehe])
    for u in unten:
        s.kette([u, oben], 0.65, 0.65, "tau")
    for i in range(1, 11):
        t = i / 13
        s.kette([unten[0] + (oben - unten[0]) * t, unten[2] + (oben - unten[2]) * t - (0, 0, 0.8), unten[4] + (oben - unten[4]) * t], 0.5, 0.5, "tau", -0.05)


@schiff("ship_mast", 2, 2, "Großmast mit Segel", 225, 215, 275, 125, beide=False)
def _(s):
    x, y = _mast(s, 250, 8.5)
    # Das Schiff ist 36 Felder breit, das Segel reicht fast von Bordwand zu Bordwand
    for weit in (17.5 * F, -17.5 * F):
        _wanten(s, x, y, 172, weit)
    breite, oben, unten = 15.2 * F, 196.0, 60.0
    s.kette([(x - breite - 8, y - 11, oben), (x, y - 12, oben + 1), (x + breite + 8, y - 11, oben)], 2.0, 2.0, "rinde_braun", 0.05)
    # das Segel blaeht sich zum Bug
    nu, nv = 30, 12

    def punkt(u, v):
        bauch = math.sin(math.pi * (0.06 + 0.88 * v)) * (1 - 0.55 * (2 * u - 1) ** 2) * 34
        rand = breite * (1 - 0.05 * math.sin(math.pi * v))
        return np.array([x + (2 * u - 1) * rand, y - 13 - bauch, oben - 2 - (oben - unten) * v - 9 * math.sin(math.pi * u) * v * -1])
    for i in range(nu):
        for j in range(nv):
            p, q, r = punkt(i / nu, j / nv), punkt((i + 1) / nu, j / nv), punkt(i / nu, (j + 1) / nv)
            m = punkt((i + 0.5) / nu, (j + 0.5) / nv)
            e1, e2 = norm(q - p), norm(r - p)
            n = norm(np.cross(e1, e2))
            e2 = np.cross(n, e1)
            s.quader(m, (np.linalg.norm(q - p) + 1.2, np.linalg.norm(r - p) + 1.2, 0.9), "segel_rot" if i % 4 in (1, 2) else "segel", 0.0,
                     np.stack([e1, e2, n], 1))
    for u in (0, 1):
        p = punkt(u, 1)
        s.kette([p, (p[0], p[1] - 14, 18 if u == 0 else 60)], 0.6, 0.6, "tau")


@schiff("ship_bow", 19, 14, "Reling am Bug", 140, 40, 200, 60, niedrig=True)
def _(s):
    """Bogen von der Ecke hinten links bis zum Bug (Anker): Halbe Breite 18 Felder auf 13 Felder Laenge"""
    s.boden = -46
    def ort(t):
        return np.array([-0.5 * F - 17.93 * F * math.sin(t * math.pi / 2) ** 0.8, t * 13.5 * F, 0.0])
    n = 66
    for i in range(n):
        p, q = ort(i / n), ort((i + 1) / n)
        d = q - p
        laenge = float(np.hypot(d[0], d[1]))
        dreh = drehung(0, 0, math.degrees(math.atan2(d[1], d[0])))
        m = (p + q) / 2
        for k in range(4):
            s.quader(m + (0, 0, 2.6 + k * 3.25), (laenge + 0.6, 2.8, 2.75), "planke", 0.05 * ((k * 7) % 3 - 1), dreh)
        s.quader(m + (0, 0, 20), (laenge + 0.8, 5.4, 2.4), "planke", 0.12, dreh)
        if i % 4 == 0:
            s.quader(p + (0, 0, 9.5), (3.4, 3.4, 19), "planke", 0.06, dreh)
        # Rumpf unter dem Deck, wo die Bordwand zum Betrachter zeigt; nach unten zieht er ein
        aussen = np.array([d[1], -d[0], 0.0]) / laenge
        aussen = aussen if aussen[0] < 0 else -aussen
        if aussen[0] - aussen[1] > 0.05:
            for k in range(9):
                s.quader(m - aussen * (0.4 + (k / 8) ** 1.6 * 9) + (0, 0, -1 - k * 5.0), (laenge + 1.2, 3, 4.7), "planke", -0.02 - 0.03 * k + 0.04 * (k % 2), dreh)


@schiff("ship_hatch", 4, 4, "Ladeluke", 48, 48, 60, niedrig=True)
def _(s):
    x, y = -1.5 * F, 1.5 * F
    s.quader((x, y, 2), (3.4 * F, 3.4 * F, 4), "schwarz")
    for d in (-1, 1):
        s.quader((x + d * 1.7 * F, y, 3.6), (4, 3.7 * F, 7.2), "planke", 0.06)
        s.quader((x, y + d * 1.7 * F, 3.6), (3.7 * F, 4, 7.2), "planke", 0.06)
    for i in range(9):
        t = (i - 4) * 5.2
        s.quader((x + t, y, 5.4), (1.9, 3.3 * F, 1.8), "holz_hell", -0.16)
        s.quader((x, y + t, 6.0), (3.3 * F, 1.9, 1.8), "holz_hell", -0.08)


@schiff("ship_boat", 3, 7, "Beiboot", 40, 84, 70, beide=True, niedrig=True)
def _(s):
    x, y, l = -F, 3 * F, 3.3 * F
    for d in (-0.55, 0.55):
        s.quader((x, y + d * l, 3), (26, 4, 6), "planke", 0.05)
    breit = lambda t: 15.5 * (1 - abs(t) ** 2.4) + 0.6
    for i in range(57):
        t = i / 28 - 1
        b, sprung = breit(t), 5 * t * t
        for j in range(9):       # Spanten als Bogen, oben offen
            w = math.pi * j / 8
            s.kugel((x + math.cos(w) * b, y + t * l, 18 + sprung - math.sin(w) * 12 * (1 - 0.4 * abs(t) ** 3)), (1.9, 1.7, 2.6), "holz_hell", -0.12 + 0.05 * (j % 2))
        for d in (-1, 1):
            s.kugel((x + d * b, y + t * l, 19.5 + sprung), (1.7, 1.8, 1.4), "planke", 0.2)
    for t in (-0.5, 0.0, 0.5):
        s.quader((x, y + t * l, 16.5 + 5 * t * t), (2 * breit(t) - 2, 6, 1.6), "holz_hell", 0.05)
    for d in (-4, 3):
        s.kette([(x + d, y - 0.75 * l, 20), (x + d * 0.6, y + 0.8 * l, 21)], 1.0, 1.0, "holz_hell", 0.1)
        s.quader((x + d * 0.6, y + 0.72 * l, 21), (4, 13, 1.2), "holz_hell", 0.1)


@schiff("ship_capstan", 2, 2, "Gangspill", 34, 34, 50, niedrig=True)
def _(s):
    x, y = -F / 2, F / 2
    s.walze((x, y, 0), 11, 3, "planke", 0.05)
    s.walze((x, y, 3), 7.6, 11, "holz", 0, None, 5.4)
    for h in (6, 8.4, 10.8):
        s.walze((x, y, h), 7.4, 1.9, "tau", 0.05)
    s.walze((x, y, 14), 8.4, 4.6, "planke", 0.1)
    for i in range(6):
        w = i * math.pi / 3 + 0.3
        s.kette([(x + math.cos(w) * 7, y + math.sin(w) * 7, 16.4), (x + math.cos(w) * 21, y + math.sin(w) * 21, 16.4)], 1.2, 1.1, "holz_hell")


@schiff("ship_rotze", 2, 2, "Rotze", 36, 36, 56, niedrig=True)
def _(s):
    """Schwere Armbrust auf Lafette, zielt ueber die hintere Reling (−a)"""
    x, y = -F / 2, F / 2
    for d in (-1, 1):
        s.kette([(x + 9, y + d * 8, 1), (x - 1, y + d * 2, 14)], 1.7, 1.5, "holz")
        s.kette([(x - 10, y + d * 8, 1), (x - 1, y + d * 2, 14)], 1.7, 1.5, "holz")
    R = drehung(0, 0, 8)
    s.quader((x, y, 17), (36, 5, 4), "holz_hell", 0, R)
    for d in (-1, 1):
        s.kette([(x - 13, y, 19.5), (x - 11, y + d * 10, 20), (x - 5, y + d * 18, 20)], 1.9, 1.1, "holz", 0.05)
        s.kette([(x - 5, y + d * 18, 20), (x + 8, y, 18.6)], 0.5, 0.5, "tau")
    s.kette([(x + 8, y, 19), (x - 19, y, 22.5)], 0.9, 0.7, "eisen", 0.1)
    s.walze((x + 13, y - 5, 16), 2.4, 10, "eisen", 0, drehung(0, 90, 0))


@schiff("ship_wheel", 2, 2, "Steuerrad", 30, 30, 60, niedrig=True)
def _(s):
    x, y = -F / 2, F / 2
    s.quader((x, y + 3, 8), (7, 7, 16), "planke", 0.05)
    c = np.array([x, y - 2.0, 19.0])
    for i in range(24):
        w, v = i * math.pi / 12, (i + 1) * math.pi / 12
        s.kette([c + (math.cos(w) * 10, 0, math.sin(w) * 10), c + (math.cos(v) * 10, 0, math.sin(v) * 10)], 1.3, 1.3, "holz_hell")
    for i in range(8):
        w = i * math.pi / 4
        s.kette([c, c + (math.cos(w) * 14, 0, math.sin(w) * 14)], 0.8, 0.9, "holz_hell", 0.08)
    s.kugel(c, 2.4, "gold")


NAMEN = set(LISTE) - VORHER
