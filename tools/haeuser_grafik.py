"""Eigene Varianten der Häuser (3D-Modell und Textur) nach godot/assets/eigen/buildings/; danach Godot --import.

    python tools/haeuser_grafik.py [buergerhaus_a ...]

Baukasten und Backen: tools/haus3d.py. Ansehen im Spiel: godot/tools/HouseViewer.tscn (F6).
"""
from __future__ import annotations

import sys

import numpy as np

from haus3d import BODEN, DICHTE, Haus, einfaerben, foto, helligkeit, kacheln, rauschen

# ---- Maler: (Fläche, Weltpunkte, Zufall) -> Farben


def _kanten(farbe, hell=26, dunkel=34, seiten="ou"):
    """Von Hand gesetzte Lichtkante oben (o) und Schattenkante unten (u), links/rechts (l, r)"""
    if "o" in seiten:
        farbe[0] += hell
    if "u" in seiten:
        farbe[-1] -= dunkel
    if "l" in seiten:
        farbe[:, 0] -= dunkel
    if "r" in seiten:
        farbe[:, -1] -= dunkel
    return farbe


def balken(f, orte, rng):
    """Holz, Maserung längs der Fläche"""
    laengs = f.b >= f.h
    h, b = (f.h, f.b) if laengs else (f.b, f.h)
    vorlage = helligkeit(foto("balken", 70)).T
    wert = 0.40 + 0.15 * kacheln(vorlage, h, b, int(rng.integers(200)), int(rng.integers(200)))
    wert += 0.22 * (rauschen((h, b), 14, int(rng.integers(1 << 30))) - 0.5)
    farbe = einfaerben(wert, (24, 14, 6), (128, 88, 50))
    # vereinzelt grünlich verwittert wie im Original
    moos = np.clip(rauschen((h, b), 22, int(rng.integers(1 << 30))) - 0.52, 0, 1)[..., None] * 2.6
    farbe = farbe * (1 - moos) + np.array([62, 58, 26]) * moos
    farbe = _kanten(farbe, 24, 26) if h >= 4 else farbe
    return farbe if laengs else np.swapaxes(farbe, 0, 1)


def stirnholz(f, orte, rng):
    y, x = np.mgrid[0:f.h, 0:f.b]
    ab = np.hypot(y - f.h / 2 + 0.5, x - f.b / 2 + 0.5)
    farbe = einfaerben(0.62 + 0.18 * np.sin(ab * 2.4) - 0.04 * ab + rng.random((f.h, f.b)) * 0.1, (52, 32, 16), (196, 156, 98))
    return _kanten(farbe, 10, 40, "oulr")


# Ort (x, y, z) und halbe Breite der Stellen mit abgefallenem Putz
PUTZSCHAEDEN = [(71, -36, -80, 8), (-68, -37, -80, 6), (82, -36, 9, 8), (-82, -36, -30, 9), (-82, 6, 62, 6), (-34, -36, 82, 9), (60, 8, 82, 7), (52, 25, -86, 5)]


def putz(f, orte, rng):
    h, b = f.h, f.b
    y = orte[..., 1]
    wert = 0.84 + 0.05 * kacheln(helligkeit(foto("putz", 150)), h, b, int(rng.integers(99)), int(rng.integers(99)))
    wert += 0.20 * (rauschen((h, b), 40, int(rng.integers(1 << 30))) - 0.5) + 0.06 * (rng.random((h, b)) - 0.5)
    farbe = einfaerben(wert, (86, 74, 52), (238, 230, 206))
    # Wasserläufer: schmale senkrechte Schlieren
    spur = rauschen((1, b), 5, int(rng.integers(1 << 30)))[0]
    lang = rauschen((h, b), 60, int(rng.integers(1 << 30)))
    streifen = np.clip(spur[None] - 0.62, 0, 1) * np.clip(lang - 0.35, 0, 1) * 3.0
    farbe *= (1 - 0.55 * np.clip(streifen, 0, 1))[..., None]
    # Spritzwasser über dem Sockel
    nass = np.clip((-26 - y + 14 * rauschen((h, b), 9, int(rng.integers(1 << 30)))) / 26, 0, 1)[..., None]
    farbe = farbe * (1 - 0.6 * nass) + np.array([122, 104, 72]) * 0.6 * nass
    # Stellen, an denen der Putz abgefallen ist (von Hand gesetzt): Ziegel darunter, dunkler Rand
    zacken = 5.0 * (rauschen((h, b), 9, int(rng.integers(1 << 30))) - 0.5)
    ab = np.full((h, b), 99.0)
    for x, hoch, z, breit in PUTZSCHAEDEN:
        ab = np.minimum(ab, np.sqrt(((orte - (x, hoch, z)) ** 2 * (1, 2.2, 1)).sum(2)) - breit)
    loch = ab + zacken * 2 < 0
    rand = (ab + zacken * 2 < 1.1) & ~loch
    zeile = np.floor(np.arange(h) / 5).astype(int)
    fuge_h = (np.arange(h) % 5 == 0)[:, None] | ((np.arange(b)[None] + (zeile % 2)[:, None] * 5) % 10 == 0)
    ziegelstein = einfaerben(0.45 + 0.4 * rauschen((h, b), 7, int(rng.integers(1 << 30))), (92, 52, 34), (176, 112, 76))
    ziegelstein[np.broadcast_to(fuge_h, (h, b))] = (92, 80, 62)
    farbe[loch] = ziegelstein[loch]
    farbe[rand] *= 0.66
    return farbe


def bruchstein(f, orte, rng):
    bild = foto("bruchstein", 74)
    # Ort entlang der Wand, damit die Steine über Eck weiterlaufen
    teil = kacheln(bild, f.h, f.b, int(rng.integers(120)), int(rng.integers(120)))
    grau = (teil - bild.mean((0, 1))) * 1.35
    farbe = np.array([112, 100, 80]) + grau * np.array([0.9, 0.92, 0.95])
    moos = np.clip(rauschen((f.h, f.b), 12, int(rng.integers(1 << 30))) - 0.58, 0, 1)[..., None] * 1.8
    farbe = farbe * (1 - moos) + np.array([66, 72, 42]) * moos
    farbe *= np.clip(1.06 - 0.35 * np.linspace(0, 1, f.h) ** 3, 0, 2)[:, None, None]
    return _kanten(farbe, 20, 30)


def ziegel(f, orte, rng):
    """Dachziegel in Reihen, nach dem Weltort, damit die Reihen über alle Teilflächen laufen"""
    schraeg = 1.158
    quer = np.abs(f.normale[2]) > np.abs(f.normale[0])   # Dach der Gaube: fällt nach z
    ab = (np.abs(orte[..., 2]) if quer else np.abs(orte[..., 0])) * schraeg
    laengs = orte[..., 0] if quer else orte[..., 2]
    hoch, breit = 7.0, 5.9   # Einheiten je Reihe und Ziegel (12 bzw. 10 Texel)
    reihe = np.floor(ab / hoch)
    versatz = laengs / breit + 0.5 * (reihe % 2) + 100
    stein = np.floor(versatz)
    v, u = ab / hoch - reihe, versatz - stein
    # jeder Ziegel hat seine eigene Farbe
    zahl = np.abs(np.sin(reihe * 12.9898 + stein * 78.233) * 43758.5453) % 1
    art = np.abs(np.sin(reihe * 39.34 + stein * 11.13) * 24634.6345) % 1
    bild = foto("ziegel", 60)
    hoehe, breite = bild.shape[:2]
    probe = helligkeit(bild)[(ab * DICHTE).astype(int) % hoehe, (laengs * DICHTE).astype(int) % breite]
    wert = 0.38 + 0.36 * zahl + 0.09 * probe
    farbe = einfaerben(wert, (62, 18, 12), (164, 78, 48))
    farbe[art > 0.90] = einfaerben(wert, (74, 42, 24), (150, 100, 60))[art > 0.90]
    farbe[art < 0.06] = einfaerben(wert, (36, 14, 10), (92, 44, 30))[art < 0.06]
    # Wölbung, Fuge, abgerundete Unterkante mit Schatten auf die nächste Reihe
    farbe *= (0.80 + 0.38 * np.sin(np.pi * np.clip(u, 0, 1)))[..., None]
    farbe[(u < 0.11)] *= 0.55
    unten = 1 - 0.30 * (np.abs(u - 0.5) * 2) ** 2.5
    farbe[v > unten] *= 0.42
    farbe[(v > unten - 0.16) & (v <= unten)] += 22
    farbe[v < 0.14] *= 0.62
    # Moos nahe der Traufe
    flecken = rauschen((f.h, f.b), 14, int(rng.integers(1 << 30)))
    moos = np.clip(flecken - 0.62 + 0.0016 * (ab - 60), 0, 1)[..., None] * 3.2
    moos = np.clip(moos, 0, 0.8)
    return farbe * (1 - moos) + np.array([70, 74, 34]) * moos * (0.7 + 0.5 * zahl[..., None])


def firstziegel(f, orte, rng):
    laengs = orte[..., 0] if abs(f.normale[2]) > abs(f.normale[0]) else orte[..., 2]
    u = (laengs / 11.0) % 1
    farbe = einfaerben(0.62 + 0.3 * rauschen((f.h, f.b), 9, int(rng.integers(1 << 30))) - 0.2 * np.linspace(0, 1, f.h)[:, None], (62, 18, 12), (168, 84, 52))
    farbe[u < 0.14] *= 0.45
    farbe[(u >= 0.14) & (u < 0.28)] += 26
    farbe[-1] *= 0.5
    return farbe


def tuer(f, orte, rng):
    h, b = f.h, f.b
    vorlage = helligkeit(foto("tuer", 90))[:60]
    farbe = einfaerben(0.52 + 0.10 * kacheln(vorlage, h, b, 4, 9) + 0.25 * (rauschen((h, b), 12, 3) - 0.5), (40, 14, 8), (134, 62, 42))
    brett = b / 5
    for i in range(6):
        x = min(b - 1, int(round(i * brett)))
        farbe[:, x] *= 0.35
        if x + 1 < b:
            farbe[:, x + 1] += 22
        farbe[:, int(i * brett):int((i + 1) * brett)] *= 0.90 + 0.2 * rng.random()
    # Bänder mit Nägeln, Ring
    for mitte in (0.17, 0.82):
        y = int(h * mitte)
        breit = int(b * 0.74)
        for dy in (-2, -1, 0, 1, 2):
            ende = breit - abs(dy) * 4
            farbe[y + dy, b - ende:] = (74, 82, 90) if dy < 0 else (46, 54, 62)
        farbe[y + 3, b - breit + 10:] *= 0.45
        for x in range(b - breit + 9, b, 9):
            farbe[y, x] = (16, 20, 24)
    y, x = int(h * 0.52), int(b * 0.13)
    farbe[y - 4:y + 6, x - 1:x + 4] = (46, 54, 62)
    farbe[y - 4, x - 1:x + 4] = (96, 104, 112)
    farbe[y - 1:y + 2, x + 1:x + 9] = (84, 92, 100)
    farbe[y + 2, x + 2:x + 10] *= 0.4
    farbe[-4:] *= 0.7
    return farbe


def fensterglas(breit, hoch):
    """Scheiben mit Sprossen, Vorhang und Spiegelung; gerade Sprossen von Hand gesetzt"""
    def malen(f, orte, rng):
        h, b = f.h, f.b
        y, x = np.mgrid[0:h, 0:b]
        farbe = einfaerben(0.22 + 0.25 * (1 - y / h), (6, 10, 16), (92, 118, 128))
        # Vorhang links und rechts
        rand = b * (0.20 + 0.10 * (y / h) ** 2)
        falten = 0.55 + 0.25 * np.sin(x * 1.7)
        stoff = einfaerben(falten, (92, 86, 72), (226, 218, 198)) * 0.8
        vorhang = (x < rand) | (x > b - 1 - rand)
        farbe[vorhang] = stoff[vorhang]
        # Spiegelung des Himmels, schräg
        glanz = ((x + y) % (b * 0.9) < b * 0.13) & ~vorhang
        farbe[glanz] = farbe[glanz] * 0.4 + np.array([128, 156, 160]) * 0.6
        for i in range(1, breit):
            s = int(round(i * b / breit))
            farbe[:, s - 1:s + 1] = (226, 216, 192)
            farbe[:, min(b - 1, s + 1)] *= 0.5
        for i in range(1, hoch):
            z = int(round(i * h / hoch))
            farbe[z - 1:z + 1] = (214, 204, 180)
            farbe[min(h - 1, z + 1)] *= 0.5
        farbe[:2] *= 0.45
        farbe[:, :1] *= 0.5
        return farbe
    return malen


def laden(f, orte, rng):
    h, b = f.h, f.b
    if min(h, b) < 6:
        return einfaerben(np.full((h, b), 0.3), (20, 26, 14), (112, 122, 70))
    wert = 0.52 + 0.08 * kacheln(helligkeit(foto("balken", 60)), h, b, int(rng.integers(90)), int(rng.integers(90)))
    farbe = einfaerben(wert, (22, 28, 14), (126, 136, 78))
    for x in np.linspace(0, b, 4)[1:-1].astype(int):
        farbe[:, x] *= 0.5
    for m in (0.16, 0.80):
        y = int(h * m)
        farbe[y:y + 4] = farbe[y:y + 4] * 1.18 + 6
        farbe[y + 4] *= 0.5
        farbe[y] += 14
    return _kanten(farbe, 20, 34, "oulr")


def rahmen(f, orte, rng):
    farbe = einfaerben(0.62 + 0.3 * (rauschen((f.h, f.b), 7, int(rng.integers(1 << 30))) - 0.5), (80, 62, 40), (238, 226, 200))
    return _kanten(farbe, 14, 40) if min(f.h, f.b) > 3 else farbe


def eisen(f, orte, rng):
    return einfaerben(0.45 + 0.3 * rng.random((f.h, f.b)) - 0.2 * np.linspace(0, 1, f.h)[:, None], (10, 14, 18), (96, 104, 112))


def laterne(f, orte, rng):
    farbe = np.tile(np.array([232, 168, 40], float), (f.h, f.b, 1))
    farbe[f.h // 3:, f.b // 4: -max(1, f.b // 4)] = (240, 204, 80)
    farbe[[0, -1]] = farbe[:, [0, -1]] = (20, 26, 30)
    return farbe


def blumen(f, orte, rng):
    """Blumenkasten: Laub mit Blüten, ausgeschnitten; Tupfer für Tupfer"""
    h, b = f.h, f.b
    bild = np.zeros((h, b, 4))
    hoch = 0.62 + 0.38 * rauschen((1, b), 6, int(rng.integers(1 << 30)))[0]
    kante = np.minimum(np.arange(b), np.arange(b)[::-1])
    hoch *= np.clip(0.45 + kante / 8, 0, 1)
    y, x = np.mgrid[0:h, 0:b]
    dicht = rng.random((h, b))
    laub = (y > h * (1 - hoch)[None]) & (dicht > 0.10)
    haengt = y > h * 0.80
    laub &= ~(haengt & (rauschen((h, b), 5, int(rng.integers(1 << 30))) < 0.5))
    gruen = einfaerben(0.25 + 0.6 * rng.random((h, b)) * (1.15 - y / h), (14, 22, 8), (112, 142, 48))
    bild[laub, :3], bild[laub, 3] = gruen[laub], 1
    farben = ((200, 44, 16), (224, 84, 24), (156, 24, 14), (240, 176, 40), (236, 224, 200))
    for _ in range(int(b * 0.95)):
        bx, by = int(rng.integers(1, b - 2)), int(rng.integers(0, int(h * 0.62)))
        if by < h * (1 - hoch[bx]) - 1:
            continue
        ton = np.array(farben[int(rng.choice(5, p=[0.38, 0.26, 0.14, 0.14, 0.08]))], float)
        for dy, dx, m in ((0, 0, 1.08), (0, 1, 0.94), (1, 0, 0.8), (1, 1, 0.55)):
            if by + dy < h:
                bild[by + dy, bx + dx] = (*np.clip(ton * m, 0, 255), 1)
    return bild


def scheite(f, orte, rng):
    """Holzstapel von vorn: runde Stirnseiten"""
    h, b = f.h, f.b
    farbe = np.tile(np.array([22, 14, 8], float), (h, b, 1))
    y, x = np.mgrid[0:h, 0:b]
    r = 5.2
    for zeile in range(int(h / (r * 1.75)) + 1):
        for spalte in range(int(b / (2 * r)) + 2):
            my, mx = h - r - zeile * r * 1.75, spalte * 2 * r + (zeile % 2) * r
            ab = np.hypot(y - my, x - mx) * (0.98 + 0.12 * rng.random())
            ton = 0.62 + 0.3 * rng.random()
            innen = ab < r - 0.6
            farbe[innen] = einfaerben(ton + 0.16 * np.sin(ab * 2.2), (70, 44, 22), (206, 166, 108))[innen]
            rinde = (ab >= r - 1.4) & (ab < r - 0.2)
            farbe[rinde] = (52, 34, 18)
    return farbe


def scheitseite(f, orte, rng):
    """Holzstapel von der Seite und von oben: runde Scheite längs"""
    farbe = balken(f, orte, rng)
    oben = abs(f.normale[1]) > 0.5
    n = f.b if oben else f.h
    welle = 0.45 + 0.75 * np.abs(np.sin(np.arange(n) * np.pi / 9.1))
    return farbe * (welle[None, :, None] if oben else welle[::-1][:, None, None])


# ---- Bauteile

class Seite:
    """Eine Hauswand von außen gesehen: s nach rechts, y nach oben, `aus` vor die Wand (Abstand der Wand zur Mitte: `weit`)"""

    def __init__(self, haus, richtung, weit):
        self.haus, self.richtung, self.weit = haus, richtung, weit

    def ort(self, s, y, aus=0.0):
        w = self.weit + aus
        return {"n": (-s, y, -w), "s": (s, y, w), "o": (w, y, -s), "w": (-w, y, s)}[self.richtung]

    def flaeche(self, s0, s1, y0, y1, maler, rampe, aus=0.0, **mehr):
        self.haus.flaeche(self.ort(s0, y1, aus), self.ort(s1, y1, aus), self.ort(s1, y0, aus), self.ort(s0, y0, aus), maler, rampe, **mehr)

    def kasten(self, s0, s1, y0, y1, aus0, aus1, maler, rampe, ohne="", vorn=None):
        """Quader an der Wand; `ohne`: l, r, o, u, v"""
        o, h = self.ort, self.haus
        if "v" not in ohne:
            h.flaeche(o(s0, y1, aus1), o(s1, y1, aus1), o(s1, y0, aus1), o(s0, y0, aus1), *(vorn or (maler, rampe)))
        if "o" not in ohne:
            h.flaeche(o(s0, y1, aus0), o(s1, y1, aus0), o(s1, y1, aus1), o(s0, y1, aus1), maler, rampe)
        if "u" not in ohne:
            h.flaeche(o(s0, y0, aus1), o(s1, y0, aus1), o(s1, y0, aus0), o(s0, y0, aus0), maler, rampe)
        if "l" not in ohne:
            h.flaeche(o(s0, y1, aus0), o(s0, y1, aus1), o(s0, y0, aus1), o(s0, y0, aus0), maler, rampe)
        if "r" not in ohne:
            h.flaeche(o(s1, y1, aus1), o(s1, y1, aus0), o(s1, y0, aus0), o(s1, y0, aus1), maler, rampe)

    def balken(self, s0, y0, s1, y1, dick=7.0, tief=1.8, maler=balken, rampe="balken", enden=False):
        """Balken von (s0, y0) nach (s1, y1), steht `tief` vor der Wand"""
        d = np.array([s1 - s0, y1 - y0], float)
        d /= np.linalg.norm(d)
        q = np.array([-d[1], d[0]]) * dick / 2
        o = self.ort
        a, b, c, e = (s0 + q[0], y0 + q[1]), (s1 + q[0], y1 + q[1]), (s1 - q[0], y1 - q[1]), (s0 - q[0], y0 - q[1])
        h = self.haus
        h.flaeche(o(*a, tief), o(*b, tief), o(*c, tief), o(*e, tief), maler, rampe)
        h.flaeche(o(*a, 0), o(*b, 0), o(*b, tief), o(*a, tief), maler, rampe)
        h.flaeche(o(*e, tief), o(*c, tief), o(*c, 0), o(*e, 0), maler, rampe)
        if enden:
            h.flaeche(o(*a, 0), o(*a, tief), o(*e, tief), o(*e, 0), maler, rampe)
            h.flaeche(o(*b, tief), o(*b, 0), o(*c, 0), o(*c, tief), maler, rampe)

    def fenster(self, s0, s1, y0, y1, scheiben=(4, 3), laeden=0.0, kasten=False):
        self.flaeche(s0, s1, y0, y1, fensterglas(*scheiben), "glasbild", aus=0.4)
        for a in ((s0 - 1.5, y0 - 3, s0 - 1.5, y1 + 3), (s1 + 1.5, y0 - 3, s1 + 1.5, y1 + 3), (s0, y1 + 1.5, s1, y1 + 1.5)):
            self.balken(*a, dick=3.0, tief=2.8, maler=rahmen, rampe="rahmen", enden=True)
        self.kasten(s0 - 4.5, s1 + 4.5, y0 - 3, y0, 0, 5.0, rahmen, "rahmen")
        for links in ((True, False) if laeden else ()):
            self._laden(s0 - 3 if links else s1 + 3, y0 - 1, y1 + 2, -laeden if links else laeden)
        if kasten:
            self.kasten(s0 - 2, s1 + 2, y0 - 9, y0 - 1.5, 0.5, 8.5, balken, "balken", ohne="o")
            for aus, saum in ((9.2, 0.0), (5.0, 3.0)):
                self.flaeche(s0 - 6, s1 + 6, y0 - 13 + saum, y0 + 8 + saum, blumen, "blumen", aus=aus, schnitt=True, schatten=0.25)

    def _laden(self, s, y0, y1, breite):
        """Offener Laden, am Rahmen angeschlagen, die freie Kante steht etwas ab"""
        o, h, dick = self.ort, self.haus, 1.4
        frei = s + breite
        l, r = ((s, 1.6), (frei, 4.6)) if breite > 0 else ((frei, 4.6), (s, 1.6))
        h.flaeche(o(l[0], y1, l[1]), o(r[0], y1, r[1]), o(r[0], y0, r[1]), o(l[0], y0, l[1]), laden, "laden")
        h.flaeche(o(l[0], y1, l[1] - dick), o(r[0], y1, r[1] - dick), o(r[0], y1, r[1]), o(l[0], y1, l[1]), laden, "laden")
        h.flaeche(o(l[0], y0, l[1]), o(r[0], y0, r[1]), o(r[0], y0, r[1] - dick), o(l[0], y0, l[1] - dick), laden, "laden")
        if breite > 0:
            h.flaeche(o(frei, y1, 4.6), o(frei, y1, 4.6 - dick), o(frei, y0, 4.6 - dick), o(frei, y0, 4.6), laden, "laden")
        else:
            h.flaeche(o(frei, y1, 4.6 - dick), o(frei, y1, 4.6), o(frei, y0, 4.6), o(frei, y0, 4.6 - dick), laden, "laden")


# ---- Das Bürgerhaus

FIRST, NEIGUNG = 66.0, 0.583


def _dach(h: Haus):
    """Satteldach mit durchhängendem First und flacherer Traufe, First längs z"""
    stuecke = np.linspace(-91, 91, 7)
    senke = lambda z: 2.2 * (1 - (z / 91) ** 2)
    def punkt(x, z):
        y = FIRST - NEIGUNG * min(x, 76) - 0.40 * max(0, x - 76) - senke(z) * (1 - x / 130)
        return y
    baender = [0, 38, 76, 92]
    for seite in (1, -1):
        for z0, z1 in zip(stuecke, stuecke[1:]):
            links, rechts = (z1, z0) if seite > 0 else (z0, z1)
            for x0, x1 in zip(baender, baender[1:]):
                e = [(seite * x, punkt(x, z), z) for x, z in ((x0, links), (x0, rechts), (x1, rechts), (x1, links))]
                h.flaeche(*e, ziegel, "ziegel", schatten=0.8)
            # Traufkante und Unterseite des Überstands
            u = [(seite * 92, punkt(92, z) - d, z) for d, z in ((0, links), (0, rechts), (3, rechts), (3, links))]
            h.flaeche(*u, firstziegel, "ziegel")
            h.flaeche((seite * 92, punkt(92, links) - 3, links), (seite * 92, punkt(92, rechts) - 3, rechts),
                (seite * 80, punkt(80, rechts) - 3, rechts), (seite * 80, punkt(80, links) - 3, links), balken, "balken")
            # Firstziegel
            h.flaeche((0, punkt(0, links) + 2.2, links), (0, punkt(0, rechts) + 2.2, rechts),
                (seite * 5, punkt(5, rechts) + 1.0, rechts), (seite * 5, punkt(5, links) + 1.0, links), firstziegel, "ziegel", schatten=0.3)
        # Windbretter vorn und hinten, darunter der Überstand
        for z, nach in ((-91, -1), (91, 1)):
            for x0, x1 in zip(baender, baender[1:]):
                e = [(seite * x0, punkt(x0, z) + 0.8, z), (seite * x1, punkt(x1, z) + 0.8, z),
                    (seite * x1, punkt(x1, z) - 5.2, z), (seite * x0, punkt(x0, z) - 5.2, z)]
                if seite * nach < 0:
                    e = [e[1], e[0], e[3], e[2]]
                h.flaeche(*e, balken, "balken")
                innen = nach * 81.5
                e = [(seite * x0, punkt(x0, z) - 3, innen), (seite * x1, punkt(x1, z) - 3, innen), (seite * x1, punkt(x1, z) - 3, z), (seite * x0, punkt(x0, z) - 3, z)]
                if seite * nach > 0:
                    e = [e[1], e[0], e[3], e[2]]
                h.flaeche(*e, balken, "balken")
    return punkt


def _giebel(seite: Seite, weite: float, unten: float, spitze: float):
    """Giebeldreieck in ganzer Breite"""
    seite.flaeche(-weite, weite, unten, spitze, putz, "putz", umriss=[(0.5, 0), (1, 1), (0, 1)])


def _hoehe(s):
    """Unterkante des Dachs über der Stelle s des Giebels"""
    return FIRST - 3 - NEIGUNG * abs(s)


def buergerhaus_a() -> Haus:
    """Fachwerk mit Bruchsteinsockel, vorkragendem Giebel, Gaube und Schornstein; Tür vorn (-z)"""
    h = Haus("buergerhaus_a", 7)
    vorn, hinten, rechts, links = Seite(h, "n", 80), Seite(h, "s", 82), Seite(h, "o", 82), Seite(h, "w", 82)
    oben_vorn = Seite(h, "n", 86)
    ecke, sockel = 82.0, -44.0
    dach = _dach(h)

    # Sockel; vorn mit Lücke für die Tür
    for seite in (hinten, rechts, links):
        seite.kasten(-86, 86, BODEN, sockel, 0, 4, bruchstein, "stein", ohne="ulr")
    for s0, s1, ohne in ((-86, -61, "ul"), (-13, 86, "ur")):
        vorn.kasten(s0, s1, BODEN, sockel, 0, 6, bruchstein, "stein", ohne=ohne)
    # Stufe und Türschwelle
    vorn.kasten(-62, -12, BODEN, -56, 0, 10, bruchstein, "stein", ohne="u")

    # Wände und Fachwerk
    for seite in (vorn, hinten, rechts, links):
        seite.flaeche(-ecke, ecke, BODEN if seite is vorn else sockel, 19, putz, "putz")
        for s in (-78.5, 78.5):
            seite.balken(s, sockel, s, 18, dick=8, tief=2.2)
    # vorn: Tür links, Fenster rechts
    tuer0, tuer1 = -56.0, -18.0
    vorn.flaeche(tuer0, tuer1, -56, 6, tuer, "tuerbild", aus=0.5)
    for s in (tuer0 - 2.5, tuer1 + 2.5):
        vorn.balken(s, -56, s, 12, dick=5.5, tief=3.6)
    vorn.balken(tuer0 - 5, 9, tuer1 + 5, 9, dick=6, tief=4.0, enden=True)
    vorn.balken(-9, sockel, -9, 14, dick=6.5)
    vorn.balken(-6, sockel + 3, 75, sockel + 3, dick=6.5)
    vorn.balken(-6, 12, 75, 12, dick=6)
    vorn.balken(15, -21, 57, -21, dick=5)
    vorn.balken(12, sockel + 6, 12, 9, dick=5.5)
    vorn.balken(60, sockel + 6, 60, 9, dick=5.5)
    vorn.balken(-6, -18, 9, -18, dick=5)
    vorn.balken(63, -18, 75, -18, dick=5)
    vorn.balken(28, sockel + 6, 17, -23.5, dick=5)
    vorn.balken(44, sockel + 6, 55, -23.5, dick=5)
    vorn.fenster(20, 52, -14, 7, scheiben=(4, 3), kasten=True)

    # Balkenköpfe tragen den vorkragenden Giebel
    for s in np.linspace(-74, 74, 7):
        vorn.kasten(s - 3, s + 3, 13, 18.5, 0, 9.0, balken, "balken", ohne="", vorn=(stirnholz, "stirn"))
    h.flaeche((86, 17.2, -88), (-86, 17.2, -88), (-86, 17.2, -80), (86, 17.2, -80), balken, "balken")
    _giebel(oben_vorn, 84, 14.5, 63.5)
    oben_vorn.balken(-80, 21, 80, 21, dick=7.5, tief=2.4, enden=True)
    for s in (-17, 17):
        oben_vorn.balken(s, 24.5, s, _hoehe(s) - 3, dick=5.5, tief=2)
    oben_vorn.balken(0, 51.5, 0, 61, dick=5.5, tief=2)
    oben_vorn.balken(-20, 50.5, 20, 50.5, dick=4.5, tief=2)
    for v in (-1, 1):
        oben_vorn.balken(v * 62, 24.5, v * 40, 37, dick=5, tief=1.8) if v > 0 else oben_vorn.balken(-40, 37, -62, 24.5, dick=5, tief=1.8)
        oben_vorn.balken(v * 38, 24.5, v * 38, _hoehe(38) - 3, dick=5, tief=1.8)
        oben_vorn.balken(20, 24.5, 35.5, 38, dick=4.5, tief=1.6) if v > 0 else oben_vorn.balken(-35.5, 38, -20, 24.5, dick=4.5, tief=1.6)
    oben_vorn.fenster(-9, 9, 28, 46, scheiben=(2, 3), laeden=0.0, kasten=False)
    # Ladebaum
    oben_vorn.kasten(-2, 2, 54.5, 58.5, 0, 14, balken, "balken", vorn=(stirnholz, "stirn"))
    # Laterne neben der Tür
    vorn.kasten(-9.8, -8.2, 2, 3.4, 2, 8.5, eisen, "eisen")
    vorn.kasten(-11, -7, -7, 0, 4.8, 8.8, laterne, "lampe", ohne="ou")
    vorn.kasten(-11.8, -6.2, 0, 1.6, 4, 9.6, eisen, "eisen")
    vorn.kasten(-11.6, -6.4, -8, -7, 4.2, 9.4, eisen, "eisen")

    # hinten: ein Fenster, Holzstapel
    _giebel(Seite(h, "s", 82.2), 84, 14.5, 63.5)
    giebel = Seite(h, "s", 82.2)
    for a in ((-75, sockel + 3, 75, sockel + 3), (-75, 16, 75, 16), (-75, -16, -22, -16), (22, -16, 75, -16)):
        hinten.balken(*a, dick=6.5)
    for s in (-25, 25):
        hinten.balken(s, sockel + 6, s, 13, dick=6)
    hinten.balken(-72, sockel + 6, -48, -19, dick=5)
    hinten.balken(48, -19, 72, sockel + 6, dick=5)
    hinten.balken(-72, 13, -48, -13, dick=5)
    hinten.balken(48, -13, 72, 13, dick=5)
    hinten.balken(-50, -19, -50, sockel + 6, dick=5)
    hinten.balken(50, -19, 50, sockel + 6, dick=5)
    hinten.fenster(-16, 16, -17, 6, scheiben=(4, 3), laeden=0.0)
    for s in (-30, 0, 30):
        giebel.balken(s, 19, s, _hoehe(s) - 3, dick=5.5)
    giebel.balken(-42, 36, 42, 36, dick=5)
    giebel.balken(-58, 19, -34, 33.5, dick=5)
    giebel.balken(34, 33.5, 58, 19, dick=5)
    hinten.kasten(30, 74, BODEN, -26, 4, 10, scheitseite, "balken", ohne="u", vorn=(scheite, "stirn"))

    # Traufseiten: je zwei Fenster mit Läden bzw. eines mit Blumen
    for seite in (rechts, links):
        for a in ((-75, sockel + 3, 75, sockel + 3), (-75, 14, 75, 14)):
            seite.balken(*a, dick=6.5)
        seite.balken(0, sockel + 6, 0, 11, dick=6.5) if seite is rechts else None
    for m in (-38, 38):
        rechts.fenster(m - 11, m + 11, -15, 7, scheiben=(2, 3), laeden=13.0)
        rechts.balken(m - 35, -21, m + 35, -21, dick=5)
        for v in (-1, 1):
            rechts.balken(m + v * 14, sockel + 6, m + v * 14, -23.5, dick=5)
        rechts.balken(m - 32, -23.5, m - 17, sockel + 6, dick=4.5)
        rechts.balken(m + 17, sockel + 6, m + 32, -23.5, dick=4.5)
    for s in (-40, 40):
        links.balken(s, sockel + 6, s, 11, dick=6)
        links.balken(np.sign(s) * 75 if s < 0 else 43, -17, -43 if s < 0 else 75, -17, dick=5)
        links.balken(*((-73, 9, -45, -13) if s < 0 else (45, -13, 73, 9)), dick=5)
        links.balken(*((-73, sockel + 7, -45, -20) if s < 0 else (45, -20, 73, sockel + 7)), dick=5)
    links.balken(-37, -22, 37, -22, dick=5)
    for s in (-14, 14):
        links.balken(s, sockel + 6, s, -24.5, dick=5)
    links.fenster(-18, 18, -15, 6, scheiben=(4, 3), laeden=15.0, kasten=True)

    # Gaube über der rechten Traufseite
    gaube = Seite(h, "o", 64)
    y_wand = FIRST - NEIGUNG * 64 - 2
    gaube.flaeche(-14, 14, y_wand, 44, putz, "putz")
    gaube.flaeche(-14, 14, 43, 52, putz, "putz", umriss=[(0.5, 0), (1, 1), (0, 1)])
    for s in (-12, 12):
        gaube.balken(s, y_wand, s, 43, dick=4, tief=1.5, enden=True)
    gaube.balken(-15, 42.5, 15, 42.5, dick=3.6, tief=2.2, enden=True)
    gaube.fenster(-7, 7, 29.5, 39, scheiben=(2, 2))
    x_first, x_traufe = (FIRST - 53.5) / NEIGUNG - 1, (FIRST - 41.8) / NEIGUNG - 1
    for v in (1, -1):
        e = [(69, 53.5, 0), (x_first, 53.5, 0), (x_traufe, 41.8, v * 18), (69, 41.8, v * 18)]
        if v > 0:
            e = [e[1], e[0], e[3], e[2]]
        h.flaeche(*e, ziegel, "ziegel", schatten=0.7)
        e = [(69, 53.9, 0), (69, 42.2, v * 18), (69, 39.4, v * 18), (69, 50.6, 0)]
        if v > 0:
            e = [e[1], e[0], e[3], e[2]]
        h.flaeche(*e, balken, "balken")
        # Wange: Dreieck zwischen Vorderwand, Gaubendach und Hauptdach
        x_oben = (FIRST - 44) / NEIGUNG
        if v > 0:
            h.flaeche((x_oben, 44, 14), (64, 44, 14), (64, y_wand, 14), (x_oben, y_wand, 14), putz, "putz", umriss=[(0, 0), (1, 0), (1, 1)])
        else:
            h.flaeche((64, 44, -14), (x_oben, 44, -14), (x_oben, y_wand, -14), (64, y_wand, -14), putz, "putz", umriss=[(0, 0), (1, 0), (0, 1)])

    # Schornstein
    h.quader((-40, 36, 28), (-26, 76, 44), bruchstein, "stein", ohne="tu")
    h.quader((-41.8, 76, 26.2), (-24.2, 80, 45.8), bruchstein, "stein")
    h.quader((-36, 80, 32), (-30, 86, 40), firstziegel, "ziegel", ohne="u")
    return h


HAEUSER = {"buergerhaus_a": buergerhaus_a}


def main():
    for name in sys.argv[1:] or HAEUSER:
        print(name, HAEUSER[name]().schreiben())


if __name__ == "__main__":
    main()
