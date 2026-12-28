"""Eigene Varianten der Häuser (3D-Modell und Textur) nach godot/assets/eigen/buildings/; danach Godot --import.

    python tools/haeuser_grafik.py [buergerhaus_a ...]
    python tools/haeuser_grafik.py --masse        # Türen und Fenster aller Häuser gegen das gemeinsame Maß prüfen

Baukasten und Backen: tools/haus3d.py. Ansehen im Spiel: godot/tools/HouseViewer.tscn (F6).
"""
from __future__ import annotations

import sys

import numpy as np

from haus3d import BODEN, DICHTE, Haus, einfaerben, foto, helligkeit, kacheln, rauschen

# ---- Gemeinsames Maß aller Häuser (86 Einheiten = 1 m): gleiche Türen, Fenster aus gleich großen Scheiben. Prüfung: --masse
TUER = (28.0, 56.0)                                       # Haustür, Balkontür
PORTAL = (38.0, 56.0)                                     # zweiflügeliges Tor von Taverne, Rathaus, Burg
SCHEIBE = (7.5, 7.3)                                      # eine Fensterscheibe


def fenstermass(m, halb, y0, y1):
    """Nächstes Fenster aus ganzen Scheiben (1–4 breit, 1–3 hoch) um dieselbe Mitte: halbe Breite, unten, oben, Scheiben"""
    breit = 1 if 2 * halb < 9 else int(np.clip(np.floor(2 * halb / SCHEIBE[0] + 0.5), 2, 4))
    hoch = int(np.clip(np.floor((y1 - y0) / SCHEIBE[1] + 0.5), 1, 3))
    mitte, h = (y0 + y1) / 2, hoch * SCHEIBE[1] / 2
    return breit * SCHEIBE[0] / 2, mitte - h, mitte + h, (breit, hoch)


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


def holz(dunkel, hell, moosfarbe, moosgrenze, maserung=0.15, flecken=0.22):
    """Maler für Balken, Maserung längs der Fläche"""
    def malen(f, orte, rng):
        laengs = f.b >= f.h
        h, b = (f.h, f.b) if laengs else (f.b, f.h)
        vorlage = helligkeit(foto("balken", 70)).T
        wert = 0.40 + maserung * kacheln(vorlage, h, b, int(rng.integers(200)), int(rng.integers(200)))
        wert += flecken * (rauschen((h, b), 14, int(rng.integers(1 << 30))) - 0.5)
        farbe = einfaerben(wert, dunkel, hell)
        # vereinzelt grünlich verwittert wie im Original
        moos = np.clip(rauschen((h, b), 22, int(rng.integers(1 << 30))) - moosgrenze, 0, 1)[..., None] * 2.6
        farbe = farbe * (1 - moos) + np.array(moosfarbe, float) * moos
        farbe = _kanten(farbe, 24, 26) if h >= 4 else farbe
        return farbe if laengs else np.swapaxes(farbe, 0, 1)
    return malen


balken = holz((24, 14, 6), (128, 88, 50), (62, 58, 26), 0.52)
balken_dunkel = holz((18, 12, 6), (104, 78, 44), (66, 62, 30), 0.40)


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


def ziegel(f, orte, rng, dunkel=(62, 18, 12), hell=(164, 78, 48), alt=(150, 100, 60), moosgrenze=0.62, schief=False):
    """Dachziegel in Reihen, nach dem Weltort, damit die Reihen über alle Teilflächen laufen"""
    quer = np.abs(f.normale[2]) > np.abs(f.normale[0])   # Gaube, Walm, Vordach: fällt nach z
    schraeg = 1 / max(abs(f.normale[1]), 0.01) if quer else 1.158
    ab = (np.abs(orte[..., 2]) if quer else np.abs(orte[..., 0])) * schraeg
    laengs = orte[..., 0] if quer else orte[..., 2]
    if schief:   # beliebig gedrehte Flächen (Turmhelm): Gefälle und Waagerechte aus der Normalen
        n = f.normale
        flach = np.hypot(n[0], n[2])
        ab, laengs = (140 - orte[..., 1]) / flach, orte @ np.array([-n[2], 0, n[0]]) / flach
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
    farbe = einfaerben(wert, dunkel, hell)
    farbe[art > 0.90] = einfaerben(wert, (74, 42, 24), alt)[art > 0.90]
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
    moos = np.clip(flecken - moosgrenze + 0.0016 * (ab - 60), 0, 1)[..., None] * 3.2
    moos = np.clip(moos, 0, 0.8)
    return farbe * (1 - moos) + np.array([70, 74, 34]) * moos * (0.7 + 0.5 * zahl[..., None])


def ziegel_dunkel(f, orte, rng):
    """Älteres Dach: braun, stärker bemoost"""
    return ziegel(f, orte, rng, (40, 18, 12), (128, 70, 46), (112, 94, 56), 0.53)


def schiefer(f, orte, rng):
    """Graue Schindeln, stellenweise bemoost"""
    return ziegel(f, orte, rng, (30, 34, 40), (116, 124, 126), (104, 90, 78), 0.60, True)


def schieferfirst(f, orte, rng):
    laengs = f.b >= f.h
    h, b = (f.h, f.b) if laengs else (f.b, f.h)
    u = (np.arange(b) / DICHTE / 9.0) % 1
    farbe = einfaerben(0.5 + 0.35 * rauschen((h, b), 8, int(rng.integers(1 << 30))), (28, 32, 38), (122, 130, 132))
    farbe[:, u < 0.14] *= 0.5
    farbe[:, (u >= 0.14) & (u < 0.26)] += 18
    return farbe if laengs else np.swapaxes(farbe, 0, 1)


def quaderstein(f, orte, rng):
    """Behauener Eck- und Bogenstein"""
    probe = helligkeit(foto("bruchstein", 74))
    wert = 0.55 + 0.22 * (rng.random() - 0.5) + 0.07 * kacheln(probe, f.h, f.b, int(rng.integers(99)), int(rng.integers(99)))
    return _kanten(einfaerben(wert, (62, 54, 40), (178, 164, 134)), 18, 44, "oulr")


def backstein(f, orte, rng):
    """Dunkle Ziegelfüllung im Fachwerk, Reihen nach dem Weltort"""
    laengs = orte[..., 0] if abs(f.normale[2]) > abs(f.normale[0]) else orte[..., 2]
    hoch, breit = 4.2, 9.4
    reihe = np.floor((orte[..., 1] + 60) / hoch)
    versatz = laengs / breit + 0.5 * (reihe % 2) + 0.12 * np.sin(reihe * 7.3) + 50
    stein = np.floor(versatz)
    v, u = (orte[..., 1] + 60) / hoch - reihe, versatz - stein
    zahl = np.abs(np.sin(reihe * 21.17 + stein * 57.31) * 9731.337) % 1
    art = np.abs(np.sin(reihe * 5.71 + stein * 83.7) * 4513.77) % 1
    wert = 0.28 + 0.50 * zahl + 0.12 * helligkeit(rng.random((f.h, f.b, 3))) * 0.6
    farbe = einfaerben(wert, (42, 24, 16), (134, 80, 54))
    farbe[art > 0.80] = einfaerben(wert, (56, 46, 30), (122, 106, 74))[art > 0.80]
    farbe[v > 0.72] += 14
    fuge = (v < 0.25) | (u < 0.11)
    farbe[fuge] = einfaerben(0.4 + 0.5 * rng.random((f.h, f.b)), (44, 36, 26), (96, 84, 60))[fuge]
    feucht = np.clip((-22 - orte[..., 1]) / 30, 0, 1)[..., None] * 0.4
    return farbe * (1 - feucht) + np.array([48, 48, 28]) * feucht


def fass(f, orte, rng):
    farbe = einfaerben(0.45 + 0.35 * rauschen((f.h, f.b), 6, int(rng.integers(1 << 30))), (48, 28, 14), (150, 104, 62))
    farbe[:, 0] *= 0.5
    return farbe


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
        farbe[min(h - 1, y + 4)] *= 0.5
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

    def __init__(self, haus, richtung, weit, holz=balken):
        self.haus, self.richtung, self.weit, self.holz = haus, richtung, weit, holz
        self.laeden = (laden, "laden")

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

    def balken(self, s0, y0, s1, y1, dick=7.0, tief=1.8, maler=None, rampe="balken", enden=False):
        """Balken von (s0, y0) nach (s1, y1), steht `tief` vor der Wand"""
        maler = maler or self.holz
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

    def fenster(self, s0, s1, y0, y1, scheiben=(4, 3), laeden=0.0, kasten=False, welche=(True, False)):
        m = (s0 + s1) / 2
        halb, y0, y1, scheiben = fenstermass(m, (s1 - s0) / 2, y0, y1)
        s0, s1 = m - halb, m + halb
        self.flaeche(s0, s1, y0, y1, fensterglas(*scheiben), "glasbild", aus=0.4)
        for a in ((s0 - 1.5, y0 - 3, s0 - 1.5, y1 + 3), (s1 + 1.5, y0 - 3, s1 + 1.5, y1 + 3), (s0, y1 + 1.5, s1, y1 + 1.5)):
            self.balken(*a, dick=3.0, tief=2.8, maler=rahmen, rampe="rahmen", enden=True)
        self.kasten(s0 - 4.5, s1 + 4.5, y0 - 3, y0, 0, 5.0, rahmen, "rahmen")
        for links in (welche if laeden else ()):
            self._laden(s0 - 3 if links else s1 + 3, y0 - 1, y1 + 2, -laeden if links else laeden)
        if kasten:
            self.kasten(s0 - 2, s1 + 2, y0 - 9, y0 - 1.5, 0.5, 8.5, self.holz, "balken", ohne="o")
            for aus, saum in ((9.2, 0.0), (5.0, 3.0)):
                self.flaeche(s0 - 6, s1 + 6, y0 - 13 + saum, y0 + 8 + saum, blumen, "blumen", aus=aus, schnitt=True, schatten=0.25)

    def _laden(self, s, y0, y1, breite):
        """Offener Laden, am Rahmen angeschlagen, die freie Kante steht etwas ab"""
        o, h, dick = self.ort, self.haus, 1.4
        frei = s + breite
        l, r = ((s, 1.6), (frei, 4.6)) if breite > 0 else ((frei, 4.6), (s, 1.6))
        h.flaeche(o(l[0], y1, l[1]), o(r[0], y1, r[1]), o(r[0], y0, r[1]), o(l[0], y0, l[1]), *self.laeden)
        h.flaeche(o(l[0], y1, l[1] - dick), o(r[0], y1, r[1] - dick), o(r[0], y1, r[1]), o(l[0], y1, l[1]), *self.laeden)
        h.flaeche(o(l[0], y0, l[1]), o(r[0], y0, r[1]), o(r[0], y0, r[1] - dick), o(l[0], y0, l[1] - dick), *self.laeden)
        if breite > 0:
            h.flaeche(o(frei, y1, 4.6), o(frei, y1, 4.6 - dick), o(frei, y0, 4.6 - dick), o(frei, y0, 4.6), *self.laeden)
        else:
            h.flaeche(o(frei, y1, 4.6 - dick), o(frei, y1, 4.6), o(frei, y0, 4.6), o(frei, y0, 4.6 - dick), *self.laeden)


class Wand(Seite):
    """Wie Seite, aber beliebig gedreht um einen Punkt (x, z); `winkel` in Grad: 0 = -z (vorn), 90 = +x"""

    def __init__(self, haus, mitte, winkel, weit, holz=balken):
        super().__init__(haus, "", weit, holz)
        w = np.radians(winkel)
        self.mitte, self.n = mitte, (np.sin(w), -np.cos(w))

    def ort(self, s, y, aus=0.0):
        w, (nx, nz) = self.weit + aus, self.n
        return (self.mitte[0] + nx * w + nz * s, y, self.mitte[1] + nz * w - nx * s)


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
    vorn.kasten(-60, -14, BODEN, -56, 0, 10, bruchstein, "stein", ohne="u")

    # Wände und Fachwerk
    for seite in (vorn, hinten, rechts, links):
        seite.flaeche(-ecke, ecke, BODEN if seite is vorn else sockel, 19, putz, "putz")
        for s in (-78.5, 78.5):
            seite.balken(s, sockel, s, 18, dick=8, tief=2.2)
    # vorn: Tür links, Fenster rechts
    tuer0, tuer1 = -51.0, -23.0
    vorn.flaeche(tuer0, tuer1, -56, 0, tuer, "tuerbild", aus=0.5)
    for s in (tuer0 - 2.5, tuer1 + 2.5):
        vorn.balken(s, -56, s, 12, dick=5.5, tief=3.6)
    vorn.balken(tuer0 - 5, 3, tuer1 + 5, 3, dick=6, tief=4.0, enden=True)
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


def _walmdach(h: Haus, first: float, neigung: float, walm: float, maler, holzmaler, wand=(81.5, 81.5)):
    """Satteldach (First längs z) mit abgewalmten Giebelspitzen oberhalb der Höhe `walm`; `wand`: Abstand der Giebelwände vorn und
    hinten, bis dorthin reicht die Untersicht"""
    ende, kante = 91.0, (first - walm) / neigung
    firstende = ende - 27
    senke = lambda z: 2.0 * (1 - (z / ende) ** 2)
    punkt = lambda x, z: (first - neigung * min(x, 76) - 0.40 * max(0, x - 76) - senke(z) * (1 - x / 130))
    stuecke = [-ende, -firstende, -firstende / 3, firstende / 3, firstende, ende]
    baender = [0, kante, 76, 92]
    for seite in (1, -1):
        for z0, z1 in zip(stuecke, stuecke[1:]):
            for x0, x1 in zip(baender, baender[1:]):
                e = [(seite * x, punkt(x, z), z) for x, z in ((x0, z0), (x0, z1), (x1, z1), (x1, z0))]
                umriss = None
                if x0 == 0 and z0 == -ende:
                    umriss = [(1, 0), (1, 1), (0, 1)]
                elif x0 == 0 and z1 == ende:
                    umriss = [(0, 0), (1, 1), (0, 1)]
                h.aussen(e, (0, 1, 0), maler, "schindel", schatten=0.8, umriss=umriss)
            tr = [(seite * 92, punkt(92, z), z) for z in (z0, z1)]
            h.aussen([tr[0], tr[1]] + [(x, y - 3, z) for x, y, z in tr[::-1]], (seite, 0, 0), firstziegel, "schindel")
            h.aussen([(x, y - 3, z) for x, y, z in tr] + [(seite * 80, punkt(80, z) - 3, z) for z in (z1, z0)], (0, -1, 0), holzmaler, "balken")
            if abs(z0 + z1) < 2 * firstende:
                h.aussen([(0, punkt(0, z0) + 2, z0), (0, punkt(0, z1) + 2, z1), (seite * 5, punkt(5, z1) + 1, z1), (seite * 5, punkt(5, z0) + 1, z0)],
                    (0, 1, 0), firstziegel, "schindel", schatten=0.3)
        for nach in (-1, 1):
            z, zf = nach * ende, nach * firstende
            # Gratziegel vom First zur Ecke des Walms
            oben, unten = np.array([0, punkt(0, zf) + 1.6, zf]), np.array([seite * kante, punkt(kante, z) + 1.6, z])
            for ab in ((0, -0.9, -nach * 4.5), (-seite * 4.5, -0.9, 0)):
                h.aussen([oben, unten, unten + ab, oben + ab], (0, 1, 0), firstziegel_grat, "schindel", schatten=0.3)
            # Windbretter unterhalb des Walms und Untersicht
            for x0, x1 in zip(baender[1:], baender[2:]):
                e = [(seite * x0, punkt(x0, z) + 0.8, z), (seite * x1, punkt(x1, z) + 0.8, z), (seite * x1, punkt(x1, z) - 5.2, z), (seite * x0, punkt(x0, z) - 5.2, z)]
                h.aussen(e, (0, 0, nach), holzmaler, "balken")
                innen = nach * wand[nach > 0]
                e = [(seite * x0, punkt(x0, z) - 3, innen), (seite * x1, punkt(x1, z) - 3, innen), (seite * x1, punkt(x1, z) - 3, z), (seite * x0, punkt(x0, z) - 3, z)]
                h.aussen(e, (0, -1, 0), holzmaler, "balken")
    for nach in (-1, 1):
        z, zf, y = nach * ende, nach * firstende, punkt(kante, ende)
        h.aussen([(-kante, punkt(0, zf), zf), (kante, punkt(0, zf), zf), (kante, y, z), (-kante, y, z)], (0, 1, nach), maler, "schindel",
            umriss=[(0.5, 0), (1, 1), (0, 1)], schatten=0.8)
        h.aussen([(-kante - 1, y + 0.8, z), (kante + 1, y + 0.8, z), (kante + 1, y - 4, z), (-kante - 1, y - 4, z)], (0, 0, nach), holzmaler, "balken")
        h.aussen([(-kante, y - 3, nach * wand[nach > 0]), (kante, y - 3, nach * wand[nach > 0]), (kante, y - 3, z), (-kante, y - 3, z)], (0, -1, 0), holzmaler, "balken")


def firstziegel_grat(f, orte, rng):
    """Gratziegel, Teilung längs der Fläche"""
    u = (np.arange(f.b) / DICHTE / 9.0) % 1
    farbe = einfaerben(0.55 + 0.3 * rauschen((f.h, f.b), 9, int(rng.integers(1 << 30))), (40, 18, 12), (132, 74, 48))
    farbe[:, u < 0.16] *= 0.45
    farbe[:, (u >= 0.16) & (u < 0.3)] += 20
    return farbe


def _fass(h: Haus, x, z, radius, hoch):
    """Achteckiges Fass mit Bauch und zwei Reifen"""
    ringe = [(BODEN, 0.84), (BODEN + hoch * 0.28, 0.98), (BODEN + hoch * 0.36, 1.0), (BODEN + hoch * 0.66, 1.0), (BODEN + hoch * 0.74, 0.98), (BODEN + hoch, 0.84)]
    ecke = lambda i, y, r: (x + radius * r * np.cos((i + 0.5) * np.pi / 4), y, z + radius * r * np.sin((i + 0.5) * np.pi / 4))
    for i in range(8):
        mitte = (np.cos((i + 1) * np.pi / 4), 0, np.sin((i + 1) * np.pi / 4))
        for k, ((y0, r0), (y1, r1)) in enumerate(zip(ringe, ringe[1:])):
            reif = k in (1, 3)
            h.aussen([ecke(i, y1, r1), ecke(i + 1, y1, r1), ecke(i + 1, y0, r0), ecke(i, y0, r0)], mitte, eisen if reif else fass, "eisen" if reif else "stirn")
    a = radius * 0.84
    h.aussen([(x - a, BODEN + hoch, z - a), (x + a, BODEN + hoch, z - a), (x + a, BODEN + hoch, z + a), (x - a, BODEN + hoch, z + a)], (0, 1, 0), fass, "stirn",
        umriss=[(0.5 + 0.54 * np.cos((i + 0.5) * np.pi / 4), 0.5 + 0.54 * np.sin((i + 0.5) * np.pi / 4)) for i in range(8)])


def buergerhaus_b() -> Haus:
    """Dunkles Fachwerk mit Ziegelfüllung, Krüppelwalmdach, Vordach auf Streben und Schornstein an der Rückwand; Tür vorn"""
    h = Haus("buergerhaus_b", 11)
    first, neigung, walm = 67.5, 0.60, 47.0
    w = balken_dunkel
    _walmdach(h, first, neigung, walm, ziegel_dunkel, w)
    vorn, hinten, rechts, links = (Seite(h, r, 82, w) for r in "nsow")
    sockel = -48.0
    unter = lambda s: min(first - neigung * abs(s), walm) - 3   # Unterkante des Dachs am Giebel

    for seite in (hinten, rechts, links):
        seite.kasten(-86, 86, BODEN, sockel, 0, 4, bruchstein, "stein", ohne="ulr")
    for s0, s1, ohne in ((-86, -61, "ul"), (-13, 86, "ur")):
        vorn.kasten(s0, s1, BODEN, sockel, 0, 4, bruchstein, "stein", ohne=ohne)
    vorn.kasten(-64, -10, BODEN, -56, 0, 13, bruchstein, "stein", ohne="u")

    for seite in (vorn, hinten, rechts, links):
        seite.flaeche(-82, 82, BODEN if seite is vorn else sockel, 17.5, backstein, "backstein")
        for s in (-78, 78):
            seite.balken(s, sockel, s, 17, dick=8.5, tief=2.4)
    kante = (first - walm + 3) / neigung
    for giebel in (vorn, hinten):
        giebel.flaeche(-84, 84, 14, walm - 3, backstein, "backstein", umriss=[(0.5 - kante / 168 - 0.02, 0), (0.5 + kante / 168 + 0.02, 0), (1, 1), (0, 1)])
        giebel.balken(-80, 16.5, 80, 16.5, dick=7.5, tief=3.0, enden=True)

    # vorn: Tür links unter dem Vordach, Fenster rechts
    vorn.flaeche(-51, -23, -56, 0, tuer, "tuerbild", aus=0.5)
    for s in (-54, -20):
        vorn.balken(s, -56, s, 12.5, dick=6, tief=3.6)
    vorn.balken(-57, 3, -17, 3, dick=6, tief=4.0, enden=True)
    vorn.balken(-73.5, -18, -57, -18, dick=5)
    vorn.balken(-12, sockel + 3, 73.5, sockel + 3, dick=6.5)
    vorn.balken(-4, sockel + 6, -4, 12.5, dick=6)
    for s in (12, 60):
        vorn.balken(s, sockel + 6, s, 12.5, dick=5.5)
    vorn.balken(15, -21, 57, -21, dick=5)
    vorn.balken(17, sockel + 7, 55, -24, dick=4.5, tief=1.6)
    vorn.balken(17, -24, 55, sockel + 7, dick=4.5, tief=1.9)
    for s0, s1 in ((-1, 9.2), (62.8, 73.5)):
        vorn.balken(s0, -10, s1, -10, dick=5)
    vorn.balken(63.5, 11, 73, -7, dick=4.5)
    vorn.balken(63.5, sockel + 7, 73, -13, dick=4.5)
    vorn.fenster(23, 49, -14, 7, scheiben=(2, 3), laeden=7.5, kasten=True)

    # Vordach: Platte mit Ziegeln auf zwei Streben
    o = vorn.ort
    s0, s1, yo, yu, weit = -65.0, -9.0, 24.0, 13.5, 17.0
    h.aussen([o(s0, yo, 0), o(s1, yo, 0), o(s1, yu, weit), o(s0, yu, weit)], (0, 1, -1), ziegel_dunkel, "schindel", schatten=0.6)
    h.aussen([o(s0, yo - 3, 0), o(s1, yo - 3, 0), o(s1, yu - 3, weit), o(s0, yu - 3, weit)], (0, -1, 0), w, "balken")
    h.aussen([o(s0, yu, weit), o(s1, yu, weit), o(s1, yu - 3, weit), o(s0, yu - 3, weit)], (0, 0, -1), w, "balken")
    for s, zu in ((s0, 1), (s1, -1)):
        h.aussen([o(s, yo, 0), o(s, yu, weit), o(s, yu - 3, weit), o(s, yo - 3, 0)], (zu, 0, 0), w, "balken")
    for s in (-60.5, -13.5):
        a, b = np.array([-14.0, 2.0]), np.array([10.5, 14.5])   # (Höhe, Abstand) unten und oben
        q = np.array([b[1] - a[1], a[0] - b[0]]) / np.linalg.norm(b - a) * 2.0
        for zu, t0 in ((1, s - 2), (-1, s + 2)):
            h.aussen([o(t0, *(b + q)), o(t0, *(b - q)), o(t0, *(a - q)), o(t0, *(a + q))], (zu, 0, 0), w, "balken")
        for v, zu in ((1, 1), (-1, -1)):
            h.aussen([o(s - 2, *(b + v * q)), o(s + 2, *(b + v * q)), o(s + 2, *(a + v * q)), o(s - 2, *(a + v * q))],
                np.array(o(0, *(q * zu))) - np.array(o(0, 0, 0)), w, "balken")

    # Giebel vorn: Fenster mit Läden, schräge Streben
    vorn.fenster(-9, 9, 25, 38.5, scheiben=(2, 2), laeden=9.0)
    for v in (-1, 1):
        vorn.balken(v * 25, 20, v * 25, unter(25) - 1, dick=5, tief=2)
        vorn.balken(*((29, 38, 50, 20.5) if v > 0 else (-50, 20.5, -29, 38)), dick=4.5, tief=1.6)
    _fass(h, *[vorn.ort(72, 0, 13)[i] for i in (0, 2)], 9.5, 25)

    # hinten: Schornstein aus Bruchstein, daneben Fenster
    hinten.kasten(14, 46, BODEN, 6, 0, 13, bruchstein, "stein", ohne="u")
    h.aussen([hinten.ort(14, 6, 13), hinten.ort(46, 6, 13), hinten.ort(40, 17, 11.5), hinten.ort(20, 17, 11.5)][::-1], (0, 1, 1), bruchstein, "stein")
    hinten.kasten(20, 40, 6, 76, -4, 11.5, bruchstein, "stein", ohne="u")
    hinten.kasten(17.5, 42.5, 76, 80, -6.5, 14, bruchstein, "stein")
    hinten.kasten(25, 35, 80, 85, -1, 8, firstziegel, "schindel", ohne="u")
    # über dem Dach sieht man auch die dem Haus zugewandte Seite
    for s0, s1, y0, y1, aus, maler, rampe in ((20, 40, 30, 76, -4, bruchstein, "stein"), (17.5, 42.5, 76, 80, -6.5, bruchstein, "stein"), (25, 35, 80, 85, -1, firstziegel, "schindel")):
        h.aussen([hinten.ort(s0, y1, aus), hinten.ort(s1, y1, aus), hinten.ort(s1, y0, aus), hinten.ort(s0, y0, aus)], (0, 0, -1), maler, rampe)
    hinten.balken(-73.5, sockel + 3, 14, sockel + 3, dick=6.5)
    hinten.balken(46, sockel + 3, 73.5, sockel + 3, dick=6.5)
    for s in (-52, -12):
        hinten.balken(s, sockel + 6, s, 12.5, dick=5.5)
    hinten.balken(-49, -21, -15, -21, dick=5)
    hinten.balken(-73, -14, -55, -14, dick=5)
    hinten.balken(-72, 11, -56, -10, dick=4.5)
    hinten.balken(-72, -18, -56, sockel + 7, dick=4.5)
    hinten.balken(-9, 11, 13, -14, dick=4.5)
    hinten.balken(50, 11, 72, -16, dick=4.5)
    hinten.balken(48, -20, 73, -20, dick=5)
    hinten.balken(-47, sockel + 7, -17, -24, dick=4.5)
    hinten.fenster(-43, -21, -14, 7, scheiben=(2, 3))
    for s in (-46, -18, 8):
        hinten.balken(s, 20, s, unter(s) - 2, dick=5)
    hinten.balken(-43, 24, -22, 40, dick=4.5)

    # rechte Traufseite: ein breites Fenster mit Läden und Blumen, geneigte Streben wie beim Vorbild
    for seite in (rechts, links):
        seite.balken(-73.5, sockel + 3, 73.5, sockel + 3, dick=6.5)
        seite.balken(-73.5, 13.5, 73.5, 13.5, dick=6.5)
    for v in (-1, 1):
        rechts.balken(v * 41, sockel + 6, v * 41, 10, dick=6)
        a, b = sorted((v * 44, v * 73.5))
        rechts.balken(a, -17, b, -17, dick=5)
        rechts.balken(*((50, 10, 61, -14.5) if v > 0 else (-61, -14.5, -50, 10)), dick=5)
        rechts.balken(*((50, -19.5, 66, sockel + 7) if v > 0 else (-66, sockel + 7, -50, -19.5)), dick=5)
    rechts.balken(-38, -23, 38, -23, dick=5)
    for s in (-20, 0, 20):
        rechts.balken(s, sockel + 6, s, -25.5, dick=4.5)
    rechts.fenster(-19, 19, -15, 6, scheiben=(4, 3), laeden=16.0, kasten=True)

    # linke Traufseite: zwei kleine Fenster, darunter hängt eine Leiter
    for m in (-40, 40):
        for v in (-15, 15):
            links.balken(m + v, sockel + 6, m + v, 10, dick=5)
        links.fenster(m - 9, m + 9, -11, 6, scheiben=(2, 2))
        links.balken(m - 12, -18, m + 12, -18, dick=4.5)
    links.balken(-22, 9, 0, -20, dick=4.5)
    links.balken(0, -20, 22, 9, dick=4.5, tief=1.6)
    links.balken(-22, -20, 22, -20, dick=5, tief=2.0)
    for y in (-26, -37):
        links.kasten(-58, 58, y - 1.3, y + 1.3, 3.2, 5.6, balken, "balken")
    for s in np.linspace(-52, 52, 11):
        links.kasten(s - 1, s + 1, -36, -27, 3.8, 5.0, balken, "balken", ohne="ou")
    return h


def _querdach(h: Haus, first: float, neigung: float, maler, rampe, holzmaler, kappe=None, first_z=False, auslauf=0.45):
    """Satteldach mit dem First längs x (Traufe zur Straße; `first_z`: Giebel zur Straße), leicht durchhängend"""
    kappe = kappe or schieferfirst
    if first_z:
        echt, h = h, type("Gedreht", (), {})()
        h.aussen = lambda ecken, zu, *rest, **mehr: echt.aussen([e[::-1] for e in ecken], zu[::-1], *rest, **mehr)
    ende, baender = 92.0, [0, 40, 78, 96]
    senke = lambda x: 2.4 * (1 - (x / ende) ** 2)
    punkt = lambda z, x: first - neigung * min(z, 78) - auslauf * max(0, z - 78) - senke(x) * (1 - z / 130)
    stuecke = np.linspace(-ende, ende, 7)
    for seite in (1, -1):
        for x0, x1 in zip(stuecke, stuecke[1:]):
            for z0, z1 in zip(baender, baender[1:]):
                h.aussen([(x0, punkt(z0, x0), seite * z0), (x1, punkt(z0, x1), seite * z0), (x1, punkt(z1, x1), seite * z1), (x0, punkt(z1, x0), seite * z1)],
                    (0, 1, 0), maler, rampe, schatten=0.8)
            tr = [(x, punkt(96, x), seite * 96) for x in (x0, x1)]
            h.aussen(tr + [(x, y - 3, z) for x, y, z in tr[::-1]], (0, 0, seite), holzmaler, "balken")
            h.aussen([(x, y - 3, z) for x, y, z in tr] + [(x, punkt(80, x) - 3, seite * 80) for x in (x1, x0)], (0, -1, 0), holzmaler, "balken")
            h.aussen([(x0, punkt(0, x0) + 2, 0), (x1, punkt(0, x1) + 2, 0), (x1, punkt(5, x1) + 1, seite * 5), (x0, punkt(5, x0) + 1, seite * 5)],
                (0, 1, seite * 0.1), kappe, rampe, schatten=0.3)
        for x in (-ende, ende):
            aus = np.sign(x)
            for z0, z1 in zip(baender, baender[1:]):
                y0, y1 = punkt(z0, x), punkt(z1, x)
                h.aussen([(x, y0 + 0.8, seite * z0), (x, y1 + 0.8, seite * z1), (x, y1 - 5.2, seite * z1), (x, y0 - 5.2, seite * z0)], (aus, 0, 0), holzmaler, "balken")
                h.aussen([(aus * 81.5, y0 - 3, seite * z0), (aus * 81.5, y1 - 3, seite * z1), (x, y1 - 3, seite * z1), (x, y0 - 3, seite * z0)], (0, -1, 0), holzmaler, "balken")
    return punkt


def _erker(h: Haus, mx: float, mz: float, w):
    """Achteckiges Türmchen an der Ecke des Obergeschosses mit spitzem Helm"""
    r = 17.0                                      # Abstand der Wände von der Mitte
    ecke = lambda i, y, weit: (mx + weit / np.cos(np.pi / 8) * np.sin((i - 0.5) * np.pi / 4), y, mz - weit / np.cos(np.pi / 8) * np.cos((i - 0.5) * np.pi / 4))
    halb = r * np.tan(np.pi / 8)
    for i in range(8):
        aus = (np.sin(i * np.pi / 4), 0, -np.cos(i * np.pi / 4))
        wand = Wand(h, (mx, mz), i * 45, r, w)
        wand.flaeche(-halb, halb, 14, 89, putz, "putz")
        # Fuß: läuft nach unten in Stufen zusammen
        for (y0, w0), (y1, w1) in zip(((-16, 3.0), (-3, 11.0), (8, 16.0)), ((-3, 11.0), (8, 16.0), (14, 18.6))):
            h.aussen([ecke(i, y1, w1), ecke(i + 1, y1, w1), ecke(i + 1, y0, w0), ecke(i, y0, w0)], (aus[0], -0.4, aus[2]), quaderstein if y0 < 8 else w, "stein" if y0 < 8 else "balken")
        h.aussen([ecke(i, 14, 18.6), ecke(i + 1, 14, 18.6), ecke(i + 1, 14, 16), ecke(i, 14, 16)], (0, 1, 0), w, "balken")
        for y, dick in ((17.5, 5.5), (40, 4.0), (86, 5.0)):
            wand.balken(-halb - 0.6, y, halb + 0.6, y, dick=dick, tief=1.7)
        for s in (-halb + 0.6, halb - 0.6):
            wand.balken(s, 20, s, 84, dick=2.8, tief=1.5)
        if i in (0, 6, 7):                        # die drei Seiten zur Straße
            wand.flaeche(-3.75, 3.75, 47.5, 69.4, fensterglas(1, 3), "glasbild", aus=0.4)
            for s in (-4.6, 4.6):
                wand.balken(s, 46, s, 71.4, dick=1.8, tief=1.9, maler=rahmen, rampe="rahmen")
            wand.balken(-5.4, 70.6, 5.4, 70.6, dick=2.0, tief=2.2, maler=rahmen, rampe="rahmen")
            wand.kasten(-6, 6, 45, 47.5, 0, 3.2, rahmen, "rahmen")
        # Helm: unten flach ausgestellt, oben steil
        for (y0, w0), (y1, w1) in zip(((87, 22.5), (96, 15.5), (118, 7.5)), ((96, 15.5), (118, 7.5), (144, 0.35))):
            h.aussen([ecke(i, y1, w1), ecke(i + 1, y1, w1), ecke(i + 1, y0, w0), ecke(i, y0, w0)], (aus[0], 0.5, aus[2]), schiefer, "schiefer", schatten=0.5)
        h.aussen([ecke(i, 87, 22.5), ecke(i + 1, 87, 22.5), ecke(i + 1, 86, 16), ecke(i, 86, 16)], (0, -1, 0), w, "balken")
    h.quader((mx - 0.7, 142, mz - 0.7), (mx + 0.7, 153, mz + 0.7), eisen, "eisen", ohne="u")
    h.quader((mx - 1.8, 146, mz - 1.8), (mx + 1.8, 149, mz + 1.8), eisen, "eisen")


def _bogentuer(h: Haus, seite: Seite, s0: float, s1: float, unten: float, kaempfer: float, dick=6.0, blatt=(tuer, "tuerbild"), stein=(quaderstein, "stein")):
    """Rundbogentür mit Gewände aus behauenen Steinen"""
    mitte, r = (s0 + s1) / 2, (s1 - s0) / 2
    winkel = np.linspace(np.pi, 0, 10)
    hoch = kaempfer + r - unten
    bogen = [(0.5 + 0.5 * np.cos(a), (r - r * np.sin(a)) / hoch) for a in winkel]
    seite.flaeche(s0, s1, unten, kaempfer + r, *blatt, aus=0.5, umriss=bogen + [(1, 1), (0, 1)])
    o = seite.ort
    for a, b in zip(winkel[::1], winkel[1:]):
        def p(w, weit, aus):
            return o(mitte + weit * np.cos(w), kaempfer + weit * np.sin(w), aus)
        w0, w1 = a - 0.018, b + 0.018
        zu = np.array(p((a + b) / 2, 1, 0)) - np.array(p((a + b) / 2, 0, 0))
        vorn = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
        h.aussen([p(w0, r + dick, 3.4), p(w1, r + dick, 3.4), p(w1, r, 3.4), p(w0, r, 3.4)], vorn, *stein)
        h.aussen([p(w0, r + dick, 0), p(w1, r + dick, 0), p(w1, r + dick, 3.4), p(w0, r + dick, 3.4)], zu, *stein)
        h.aussen([p(w0, r, 0), p(w1, r, 0), p(w1, r, 3.4), p(w0, r, 3.4)], -zu, *stein)
    stufen = np.linspace(unten, kaempfer, 5)
    for k, (y0, y1) in enumerate(zip(stufen, stufen[1:])):
        mehr = 2.5 if k % 2 == 0 else 0.0
        seite.kasten(s0 - dick - mehr, s0, y0 + 0.3, y1 - 0.3, 0, 3.4, *stein)
        seite.kasten(s1, s1 + dick + mehr, y0 + 0.3, y1 - 0.3, 0, 3.4, *stein)


def buergerhaus_c() -> Haus:
    """Zweistöckiges Stadthaus, Traufe zur Straße: Erdgeschoss aus Bruchstein mit Rundbogentür, vorkragendes Fachwerkgeschoss,
    Eckerker mit spitzem Helm, Zwerchgiebel, hinten eine Laube; Schieferdach"""
    h = Haus("buergerhaus_c", 23)
    w = balken_dunkel
    punkt = _querdach(h, 134.0, 0.68, schiefer, "schiefer", w)
    unten = {r: Seite(h, r, 80, w) for r in "nsow"}
    vorn, hinten = Seite(h, "n", 87, w), Seite(h, "s", 82, w)
    rechts, links = Seite(h, "o", 82, w), Seite(h, "w", 82, w)

    # Erdgeschoss: Bruchstein mit Eckquadern
    for r, seite in unten.items():
        seite.flaeche(-80, 80, BODEN, 16, bruchstein, "stein")
        seite.kasten(-82, 82, BODEN, -52, 0, 2.4, bruchstein, "stein", ohne="ulr") if r != "n" else None
    unten["n"].kasten(-82, -68, BODEN, -52, 0, 2.4, bruchstein, "stein", ohne="ul")
    unten["n"].kasten(-6, 82, BODEN, -52, 0, 2.4, bruchstein, "stein", ohne="ur")
    hoehen = np.linspace(-52, 13, 8)
    for x in (-1, 1):
        for z in (-1, 1):
            for k, (y0, y1) in enumerate(zip(hoehen, hoehen[1:])):
                lx, lz = (17, 10) if k % 2 else (10, 17)
                h.quader((x * 81.3, y0 + 0.35, z * 81.3), (x * (81.3 - lx), y1 - 0.35, z * (81.3 - lz)), quaderstein, "stein",
                    ohne=("w" if x > 0 else "o") + ("n" if z > 0 else "s"))

    eg = unten["n"]
    _bogentuer(h, eg, -52, -24, -56, -14)
    eg.kasten(-62, -14, BODEN, -56, 0, 11, quaderstein, "stein", ohne="u")
    eg.fenster(8, 40, -20, 0, scheiben=(4, 3), laeden=11.0, kasten=True)
    for k, s in enumerate(np.linspace(2, 46, 8)):   # Entlastungsbogen über dem Fenster
        n = s + 44 / 7
        if k < 7:
            y = lambda q: 3.6 + 4.5 * (1 - ((q - 24) / 22) ** 2)
            h.aussen([eg.ort(s + 0.3, y(s) + 6, 1.6), eg.ort(n - 0.3, y(n) + 6, 1.6), eg.ort(n - 0.3, y(n), 1.6), eg.ort(s + 0.3, y(s), 1.6)], (0, 0, -1), quaderstein, "stein")
    # Laterne zwischen Tür und Fenster
    eg.kasten(-8.3, -6.7, -1, 0.4, 0, 7, eisen, "eisen")
    eg.kasten(-9.5, -5.5, -10, -3, 3.3, 7.3, laterne, "lampe", ohne="ou")
    eg.kasten(-10.3, -4.7, -3, -1.4, 2.5, 8.1, eisen, "eisen")
    eg.kasten(-10.1, -4.9, -11, -10, 2.7, 7.9, eisen, "eisen")

    # Vorkragung: Balkenköpfe, Streben, Untersicht
    for s in np.linspace(-76, 50, 8):
        eg.kasten(s - 3, s + 3, 9.5, 15.5, 0, 9.5, w, "balken", ohne="", vorn=(stirnholz, "stirn"))
    h.aussen([(82, 15.6, -87), (-82, 15.6, -87), (-82, 15.6, -79), (82, 15.6, -79)], (0, -1, 0), w, "balken")
    for x, zu in ((82, 1), (-82, -1)):
        h.aussen([(x, 15.6, -87), (x, 15.6, 82), (x - zu * 2.5, 15.6, 82), (x - zu * 2.5, 15.6, -87)], (0, -1, 0), w, "balken")

    # Obergeschoss
    vorn.flaeche(-82, 82, 15.6, 75.5, putz, "putz")
    hinten.flaeche(-82, 82, 15.6, 77.0, putz, "putz")
    rechts.flaeche(-82, 87, 15.6, 71.5, putz, "putz")
    links.flaeche(-87, 82, 15.6, 71.5, putz, "putz")
    for seite, spiegel in ((rechts, False), (links, True)):
        u = [(82 / 169, 0), (1, 59 / 61.5), (1, 1), (0, 1), (0, 55.8 / 61.5)]
        if spiegel:
            u = [(1 - a, b) for a, b in u]
            u = [u[0]] + u[1:][::-1]
        seite.flaeche(-87 if spiegel else -82, 82 if spiegel else 87, 69, 130.5, putz, "putz", umriss=u)

    vorn.balken(-82, 19, 55, 19, dick=7, tief=2.6, enden=True)
    vorn.balken(-82, 72, 55, 72, dick=6, tief=2.2)
    vorn.balken(-75, 40, 52, 40, dick=5, tief=1.8)
    for s in (-78, -48, -12, 0, 36, 52):
        vorn.balken(s, 22.5, s, 69, dick=6, tief=2.1)
    for m in (-30, 18):
        vorn.fenster(m - 8, m + 8, 46, 65, scheiben=(2, 3), laeden=7.0, kasten=m > 0)
        vorn.balken(m - 13, 24, m + 13, 37.5, dick=4.4, tief=1.5)
        vorn.balken(m - 13, 37.5, m + 13, 24, dick=4.4, tief=1.7)
    for a in ((-75, 24, -52, 37), (-52, 43, -74, 67), (-9.5, 24, -2.5, 37)):
        vorn.balken(*a, dick=4.4, tief=1.6)

    # Traufseiten des Obergeschosses und Giebel
    for seite, v in ((rechts, 1), (links, -1)):
        lang = lambda a, b: sorted((v * a, v * b))
        for y, dick in ((19, 7), (72, 6), (42, 5)):
            a, b = lang(-81, 86)
            seite.balken(a, y, b, y, dick=dick, tief=2.4 if y != 42 else 1.8)
        for s in (-78, -40, -14, 20, 46, 83):
            seite.balken(v * s, 22.5, v * s, 69, dick=6, tief=2.1)
        for s0, y0, s1, y1 in ((-74, 24.5, -44, 39), (-74, 67, -44, 45), (50, 24.5, 79, 39), (50, 45, 79, 67), (-10, 24.5, 16, 39)):
            if v < 0:
                s0, s1 = -s0, -s1
            if s0 > s1:
                s0, y0, s1, y1 = s1, y1, s0, y0
            seite.balken(s0, y0, s1, y1, dick=4.6, tief=1.6)
        a, b = lang(-36, -18)
        seite.fenster(a, b, 47, 65, scheiben=(2, 3))
        a, b = lang(24, 42)
        seite.fenster(a, b, 47, 65, scheiben=(2, 3))
        # Giebel
        dach = lambda s: 130 - 0.68 * abs(s)
        seite.balken(-40, 98, 40, 98, dick=5, tief=2.0)
        for s in (-13, 13):
            seite.balken(s, 75, s, dach(13) - 0.3, dick=5.5, tief=2.2)
        for s in (-42, 42):
            seite.balken(s, 75, s, dach(42) - 0.3, dick=5, tief=1.9)
        seite.balken(-38, 76, -17, 95, dick=4.6, tief=1.6)
        seite.balken(17, 95, 38, 76, dick=4.6, tief=1.6)
        seite.balken(0, 101, 0, 127, dick=5, tief=1.8)
        seite.fenster(-7, 7, 79, 93, scheiben=(2, 2))
        unten["o" if v > 0 else "w"].fenster(-14, 14, -22, -3, scheiben=(4, 2), laeden=12.0 if v > 0 else 0.0)

    _erker(h, -72, -77, w)

    # Zwerchgiebel über der Straße
    mitte, halb = -30.0, 17.0
    zwerch = Seite(h, "n", 85, w)
    zwerch.flaeche(mitte - halb, mitte + halb, 74, 101, putz, "putz")
    zwerch.flaeche(mitte - halb, mitte + halb, 100, 114, putz, "putz", umriss=[(0.5, 0), (1, 1), (0, 1)])
    for s in (-halb + 2, halb - 2):
        zwerch.balken(mitte + s, 78, mitte + s, 99, dick=4.4, tief=1.8)
    zwerch.balken(mitte - halb - 1, 100, mitte + halb + 1, 100, dick=4.4, tief=2.4, enden=True)
    zwerch.balken(mitte - halb, 78.5, mitte + halb, 78.5, dick=4, tief=2.0)
    zwerch.fenster(mitte - 7, mitte + 7, 83, 96, scheiben=(2, 2))
    x = -mitte                                      # vorn läuft s gegen x
    hinter = lambda y: -(134 - 2.2 - y) / 0.68 + 1.5   # hier trifft die Höhe y das Hauptdach
    for v in (1, -1):
        h.aussen([(x, 116, -92), (x, 116, hinter(116)), (x + v * 22, 97.5, hinter(97.5)), (x + v * 22, 97.5, -92)], (v, 1, 0), schiefer, "schiefer", schatten=0.7)
        h.aussen([(x, 116.5, -92), (x + v * 22, 98, -92), (x + v * 22, 94.5, -92), (x, 113, -92)], (0, 0, -1), w, "balken")
        h.aussen([(x, 113.5, -92), (x + v * 22, 95, -92), (x + v * 22, 95, -84), (x, 113.5, -84)], (0, -1, 0), w, "balken")
        # Wange als Dreieck bis zum Hauptdach
        h.aussen([(x + v * halb, 101, -85), (x + v * halb, 101, hinter(101)), (x + v * halb, 74, hinter(101)), (x + v * halb, 74, -85)], (v, 0, 0), putz, "putz",
            umriss=[(0, 0), (1, 0), (0, 1)])
        h.aussen([(x, 117.6, -92), (x, 117.6, hinter(117)), (x + v * 3.5, 115, hinter(115)), (x + v * 3.5, 115, -92)], (v, 1, 0), schieferfirst, "schiefer", schatten=0.3)

    # hinten: Laube unter dem Dachüberstand, darunter Streben
    hinten.balken(-82, 19, -16, 19, dick=7, tief=2.4)
    hinten.balken(16, 19, 82, 19, dick=7, tief=2.4)
    hinten.balken(-82, 74, 82, 74, dick=6, tief=2.2)
    for s in (-78, -50, -22, 22, 50, 78):
        hinten.balken(s, 22.5, s, 71, dick=6, tief=2.0)
    hinten.balken(-75, 45, -53, 45, dick=5)
    hinten.balken(53, 45, 75, 45, dick=5)
    for m in (-36, 36):
        hinten.fenster(m - 9, m + 9, 45, 64, scheiben=(2, 3))
    hinten.flaeche(-14, 14, 15, 71, tuer, "tuerbild", aus=0.5)
    for s in (-16.5, 16.5):
        hinten.balken(s, 15, s, 71, dick=5, tief=2.6)
    hinten.kasten(-64, 64, 11, 15, 0, 13.5, w, "balken")
    for s in (-62, -21, 21, 62):
        hinten.kasten(s - 2, s + 2, 15, 73, 9.3, 13.3, w, "balken", ohne="ou")
        a, b = np.array([-10.0, 0.0]), np.array([10.0, 11.5])
        q = np.array([b[1] - a[1], a[0] - b[0]]) / np.linalg.norm(b - a) * 2.0
        o = Seite(h, "s", 80, w).ort
        for zu, t0 in ((1, s + 2), (-1, s - 2)):
            h.aussen([o(t0, *(b + q)), o(t0, *(b - q)), o(t0, *(a - q)), o(t0, *(a + q))], (zu, 0, 0), w, "balken")
        for v in (1, -1):
            h.aussen([o(s - 2, *(b + v * q)), o(s + 2, *(b + v * q)), o(s + 2, *(a + v * q)), o(s - 2, *(a + v * q))],
                np.array(o(0, *(q * v))) - np.array(o(0, 0, 0)), w, "balken")
    for s0, s1 in ((-60, -23), (-19, 19), (23, 60)):
        hinten.kasten(s0, s1, 30.5, 33.5, 9.8, 12.8, w, "balken", ohne="lr")
        for s in np.linspace(s0 + 3, s1 - 3, 8):
            hinten.kasten(s - 0.8, s + 0.8, 15, 30.5, 10.5, 12.1, w, "balken", ohne="ou")
    unten["s"].fenster(-50, -28, -24, -4, scheiben=(2, 2), laeden=11.0)
    unten["s"].fenster(28, 50, -24, -4, scheiben=(2, 2), laeden=11.0)

    # Schornstein auf dem hinteren Dach
    h.quader((38, 108, 8), (54, 146, 22), bruchstein, "stein", ohne="tu")
    h.quader((36, 146, 6), (56, 150, 24), quaderstein, "stein")
    for x0 in (40.5, 47.5):
        h.quader((x0, 150, 12), (x0 + 5, 156, 18), firstziegel, "ziegel", ohne="u")
    return h


# ---- Klinkerhaus

GELB = ((150, 120, 74), (226, 206, 156))
KLINKER = ((84, 32, 22), (170, 84, 58))


def _ziegelreihen(orte, normale, hoch, breit):
    """Reihe, Stein und Lage im Stein (0 … 1) nach dem Weltort, dazu eine Zufallszahl je Stein"""
    laengs = orte[..., 0] if abs(normale[2]) > abs(normale[0]) else orte[..., 2]
    ab = (orte[..., 1] + 60) / hoch
    reihe = np.floor(ab)
    quer = laengs / breit + 0.5 * (reihe % 2) + 50
    stein = np.floor(quer)
    return reihe, stein, ab - reihe, quer - stein, np.abs(np.sin(reihe * 21.17 + stein * 57.31) * 9731.337) % 1


def klinker(f, orte, rng):
    reihe, stein, v, u, zahl = _ziegelreihen(orte, f.normale, 3.0, 8.2)
    farbe = einfaerben(0.30 + 0.50 * zahl + 0.12 * (rng.random((f.h, f.b)) - 0.5), *KLINKER)
    farbe[zahl > 0.93] *= 0.6
    fuge = (v < 0.22) | (u < 0.09)
    farbe[fuge] = farbe[fuge] * 0.35 + np.array([92, 68, 52]) * 0.65
    # Ruß und Feuchte: große, weiche Flecken
    farbe *= (0.86 + 0.28 * rauschen((f.h, f.b), 46, int(rng.integers(1 << 30))))[..., None]
    return farbe


def gelbziegel(f, orte, rng):
    _, _, v, u, zahl = _ziegelreihen(orte, f.normale, 3.0, 5.0)
    farbe = einfaerben(0.35 + 0.55 * zahl, *GELB)
    farbe[(v < 0.2) | (u < 0.12)] *= 0.62
    return farbe


def bogenziegel(f, orte, rng):
    return _kanten(einfaerben(np.full((f.h, f.b), 0.4 + 0.5 * rng.random()), *GELB), 10, 44, "olr")


def eckziegel(f, orte, rng):
    """Gelbe Eckverzahnung, abwechselnd rote Läufer"""
    reihe, _, v, _, zahl = _ziegelreihen(orte, f.normale, 3.0, 5.0)
    u = (np.arange(f.b) + 0.5) / f.b
    farbe = einfaerben(0.35 + 0.55 * zahl, *GELB)
    rot = einfaerben(0.35 + 0.4 * zahl, *KLINKER)
    teil = np.floor(u * 4)[None] + np.zeros((f.h, 1))
    wechsel = (reihe % 4 < 2) & ((teil == 1) | (teil == 3)) | (reihe % 4 >= 2) & (teil == 2)
    farbe[wechsel] = rot[wechsel]
    farbe[(v < 0.2)] *= 0.62
    farbe[:, np.abs(u * 4 - np.round(u * 4)) < 2.0 / f.b] *= 0.72
    return farbe


def zierband(f, orte, rng):
    """Gelbes Band mit rotem Zickzack zwischen zwei Rollschichten"""
    if f.h < 7:
        return gelbziegel(f, orte, rng)
    laengs = orte[..., 0] if abs(f.normale[2]) > abs(f.normale[0]) else orte[..., 2]
    v = ((np.arange(f.h) + 0.5) / f.h)[:, None]
    farbe = einfaerben(0.62 + 0.3 * rauschen((f.h, f.b), 4, int(rng.integers(1 << 30))), *GELB)
    welle = np.abs((laengs / 6.4) % 1 - 0.5) * 2          # 0 … 1 … 0
    farbe[np.abs(v - (0.30 + 0.40 * welle)) < 0.11] = (142, 62, 42)
    farbe[np.broadcast_to((v < 0.13) | (v > 0.87), (f.h, f.b)) & ((laengs / 3.2) % 1 < 0.2)] *= 0.6
    farbe[np.broadcast_to(np.abs(np.abs(v - 0.5) - 0.36) < 0.5 / f.h, (f.h, f.b))] *= 0.55
    return _kanten(farbe, 12, 50)


def sandstein(f, orte, rng):
    bild = foto("bruchstein", 74)
    teil = kacheln(bild, f.h, f.b, int(rng.integers(120)), int(rng.integers(120)))
    farbe = np.array([142, 88, 70]) + (teil - bild.mean((0, 1))) * 1.35
    nass = np.clip((-46 - orte[..., 1] + 10 * rauschen((f.h, f.b), 9, int(rng.integers(1 << 30)))) / 26, 0, 1)[..., None] * 0.5
    return _kanten(farbe * (1 - nass) + np.array([72, 68, 44]) * nass, 20, 34)


def ziegel_rot(f, orte, rng):
    return ziegel(f, orte, rng, (82, 28, 16), (190, 92, 56), (156, 104, 70), 0.86, True)


def firstziegel_rot(f, orte, rng):
    laengs = f.b >= f.h
    h, b = (f.h, f.b) if laengs else (f.b, f.h)
    farbe = einfaerben(0.5 + 0.35 * rauschen((h, b), 8, int(rng.integers(1 << 30))), (82, 28, 16), (196, 100, 62))
    farbe[:, (np.arange(b) / DICHTE / 9.0) % 1 < 0.14] *= 0.5
    return farbe if laengs else np.swapaxes(farbe, 0, 1)


def laden_hell(f, orte, rng):
    """Weiß gestrichener Laden: oben Lamellen, unten eine Füllung"""
    h, b = f.h, f.b
    farbe = einfaerben(0.72 + 0.16 * (rauschen((h, b), 8, int(rng.integers(1 << 30))) - 0.5), (52, 50, 46), (240, 238, 226))
    if min(h, b) < 6:
        return farbe * 0.8
    oben, unten = int(h * 0.09), int(h * 0.42)
    streifen = np.arange(oben, unten)
    farbe[streifen[streifen % 3 == 0], 3:b - 3] *= 0.45
    farbe[streifen[streifen % 3 == 1], 3:b - 3] *= 0.80
    a, c = int(h * 0.52), int(h * 0.92)
    farbe[a, 3:b - 3] *= 0.55
    farbe[a:c, 3] *= 0.6
    farbe[c, 3:b - 3] += 12
    farbe[a:c, b - 4] += 10
    farbe[int(h * 0.47)] *= 0.7
    # abgeblätterte Farbe an der Unterkante
    ab = (rauschen((h, b), 4, int(rng.integers(1 << 30))) > 0.66) & (np.arange(h) > h * 0.8)[:, None]
    farbe[ab] = (112, 100, 84)
    return _kanten(farbe, 8, 60, "oulr")


def _ziegelfenster(seite: Seite, m, halb, y0, y1, scheiben=(2, 3), laeden=8.0, welche=(True, False), konsolen=True):
    """Fenster mit flachem Bogen aus gelben Ziegeln, Sandsteinbank und zwei Konsolen"""
    halb, y0, y1, scheiben = fenstermass(m, halb, y0, y1)
    seite.fenster(m - halb, m + halb, y0, y1, scheiben=scheiben, laeden=laeden, welche=welche)
    _flachbogen(seite, m, halb + 4, y1 + 3.2)
    seite.kasten(m - halb - 5, m + halb + 5, y0 - 5.4, y0 - 3, 0, 5.6, sandstein, "sandstein")
    for s in ((m - halb, m + halb) if konsolen else ()):
        seite.kasten(s - 1.5, s + 1.5, y0 - 8.4, y0 - 5.4, 0, 3.6, gelbziegel, "klinker")
        seite.kasten(s - 0.9, s + 0.9, y0 - 10.8, y0 - 8.4, 0, 2.2, gelbziegel, "klinker")


def _flachbogen(seite: Seite, m, halb, y, dick=4.6, stich=2.4):
    n = max(5, int(round(halb / 1.7)) | 1)
    hoch = lambda s: y - stich * (s / halb) ** 2 + stich * 0.6
    s = np.linspace(-halb, halb, n + 1)
    o = seite.ort
    vor = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    for a, b in zip(s, s[1:]):
        oben = 1 + dick / (halb * 2.6)               # Fugen laufen nach oben auseinander
        h, k = hoch(a), hoch(b)
        seite.haus.aussen([o(m + a * oben, h + dick, 2.0), o(m + b * oben, k + dick, 2.0), o(m + b, k, 2.0), o(m + a, h, 2.0)], vor, bogenziegel, "klinker")
    seite.kasten(m - halb * (1 + dick / (halb * 2.6)), m + halb * (1 + dick / (halb * 2.6)), hoch(halb) + dick - 0.8, hoch(halb) + dick, 0, 2.0, gelbziegel, "klinker", ohne="uv")


def buergerhaus_d() -> Haus:
    """Klinkerhaus auf Sandsteinsockel: gelbe Ecken, Zierbänder und getreppter Giebel, helle Läden, große Schiefergaube"""
    h = Haus("buergerhaus_d", 31)
    w = balken_dunkel
    first, neigung = 106.0, 0.95
    _querdach(h, first, neigung, ziegel_rot, "ziegelrot", w, firstziegel_rot, first_z=True, auslauf=0.62)
    vorn, hinten, rechts, links = seiten = [Seite(h, r, 82, w) for r in "nsow"]
    for seite in seiten:
        seite.laeden = (laden_hell, "ladenhell")
    sockel = -37.0
    unter = lambda s: first - 3 - neigung * abs(s)         # Unterkante des Dachs am Giebel

    for seite in seiten:
        giebel = seite in (vorn, hinten)
        seite.flaeche(-82, 82, sockel if seite is not vorn else -52, 27 if not giebel else 25.1, klinker, "klinker")
        stuecke = ((-85, -57), (-21, 85)) if seite is vorn else ((-85, 85),)
        for s0, s1 in stuecke:
            seite.kasten(s0, s1, BODEN, sockel, 0, 3.2, sandstein, "sandstein", ohne="u" + ("r" if s1 == 85 else "") + ("l" if s0 == -85 else ""))
        for s0, s1 in (((-82, -58), (-20, 82)) if seite is vorn else ((-82, 82),)):
            seite.kasten(s0, s1, sockel, sockel + 3, 0, 1.8, gelbziegel, "klinker", ohne="ulr")
        for s0, s1 in ((-83.4, -71), (71, 83.4)):
            seite.kasten(s0, s1, sockel + 3, 21 if not giebel else 24, 0, 1.4, eckziegel, "klinker", ohne="uo" + ("l" if s0 < 0 else "r"))
        if giebel:
            seite.flaeche(-82, 82, 25.1, first - 3, klinker, "klinker", umriss=[(0.5, 0), (1, 1), (0, 1)])
            seite.kasten(-83.4, 83.4, 19.5, 27.5, 0, 2.2, zierband, "klinker", ohne="lr")
            breit = (first - 3 - 82) / neigung
            seite.kasten(-breit, breit, 73.5, 80.5, 0, 2.2, zierband, "klinker", ohne="lr")
            # getreppter Ortgang: zwei versetzte Lagen gelber Ziegel
            for v in (-1, 1):
                for k in range(12):
                    a, b = 5.5 + k * 6.1, 5.5 + (k + 1) * 6.1
                    y = unter(b)
                    s0, s1 = sorted((v * a, v * b))
                    if y < 28 or y > 84:
                        continue
                    seite.kasten(s0, s1, y - 4.6, y, 0, 2.6, gelbziegel, "klinker", ohne="ov")
                    o = seite.ort                       # vorn schließt die Stufe schräg am Dach ab
                    h.aussen([o(v * a, unter(a), 2.6), o(v * b, y, 2.6), o(v * b, y - 4.6, 2.6), o(v * a, y - 4.6, 2.6)],
                        np.array(o(0, 0, 1)) - np.array(o(0, 0, 0)), gelbziegel, "klinker")
                    if not (73 < y + 1 < 88 or y < 36):
                        s2, s3 = sorted((v * a, v * (a + 3.1)))
                        seite.kasten(s2, s3, y - 8.2, y - 4.6, 0, 1.7, gelbziegel, "klinker", ohne="o")
            for m, aussen in ((-20, (True,)), (20, (False,))):
                _ziegelfenster(seite, m, 7.0, 43, 61, laeden=8.0, welche=aussen)
            for m in (-4.6, 4.6):
                seite.flaeche(m - 2.2, m + 2.2, 83.5, 90.5, fensterglas(1, 1), "glasbild", aus=0.4)
                for s in (m - 2.5, m + 2.5):
                    seite.balken(s, 83, s, 91, dick=1.0, tief=1.2, maler=rahmen, rampe="rahmen")
                seite.kasten(m - 3.2, m + 3.2, 82.2, 83.5, 0, 2.0, sandstein, "sandstein")
                _flachbogen(seite, m, 3.0, 91.0, dick=2.6, stich=0.8)
        else:
            seite.kasten(-83.4, 83.4, 14.5, 21.5, 0, 2.2, zierband, "klinker", ohne="lr")

    # vorn: Tür mit Freitreppe, Fenster mit Läden, davor blühende Sträucher
    vorn.flaeche(-53, -25, -50, 6, tuer, "tuerbild", aus=0.5)
    for s in (-55.2, -22.8):
        vorn.kasten(s - 2.2, s + 2.2, -50, 7, 0, 3.4, sandstein, "sandstein", ohne="u")
    vorn.kasten(-57.4, -20.6, 6, 8.5, 0, 3.8, sandstein, "sandstein")
    _flachbogen(vorn, -39, 18, 9.6, dick=4.4, stich=1.8)
    for y, aus in ((-50, 7.5), (-55, 13.0)):
        vorn.kasten(-61, -17, BODEN, y, 0, aus, sandstein, "sandstein", ohne="u")
    _ziegelfenster(vorn, 34, 10, -15, 9, scheiben=(2, 3), laeden=10.5)
    for s0, s1, y1, aus in ((6, 44, -36, 6.5), (30, 74, -31, 9.5), (14, 66, -42, 12.5)):
        vorn.flaeche(s0, s1, BODEN, y1, blumen, "blumen", aus=aus, schnitt=True, schatten=0.35)
    vorn.kasten(-10, -8.4, 3, 4.4, 0, 7, eisen, "eisen")
    vorn.kasten(-11.2, -7.2, -6, 1, 3.3, 7.3, laterne, "lampe", ohne="ou")
    vorn.kasten(-12, -6.4, 1, 2.6, 2.5, 8.1, eisen, "eisen")
    vorn.kasten(-11.8, -6.6, -7, -6, 2.7, 7.9, eisen, "eisen")

    for m in (-38, 38):
        _ziegelfenster(hinten, m, 9, -15, 9, laeden=10.0)
    for seite in (rechts, links):
        for m in (-48, 0, 48):
            _ziegelfenster(seite, m, 7.5, -17, 5, laeden=8.5)
    # Kellerluke
    for seite, s in ((rechts, 30), (links, -52)):
        seite.kasten(s - 7, s + 7, -54, -42, 3.2, 4.4, laden, "laden", ohne="")

    # Schiefergaube mit Satteldach auf der rechten Seite
    hx = lambda y: (first - 1.2 - y) / neigung - 1.5       # dort trifft die Höhe y das Hauptdach
    gaube = Seite(h, "o", 67, w)
    gaube.laeden = seiten[0].laeden
    gaube.flaeche(-22, 22, 38, 66, schiefer, "schiefer")
    gaube.flaeche(-22, 22, 66, 90, schiefer, "schiefer", umriss=[(0.5, 0), (1, 1), (0, 1)])
    gaube.fenster(-8, 8, 46, 63, scheiben=(2, 3))
    gaube.kasten(-3, 3, 71, 79, 0, 1.2, laden, "laden", ohne="")
    for v in (1, -1):
        h.aussen([(67, 66, v * 22), (hx(66), 66, v * 22), (hx(66), 38, v * 22), (67, 38, v * 22)], (0, 0, v), schiefer, "schiefer", umriss=[(0, 0), (1, 0), (0, 1)])
        h.aussen([(74, 93, 0), (hx(93), 93, 0), (hx(62.5), 62.5, v * 28), (74, 62.5, v * 28)], (0, 1, v), ziegel_rot, "ziegelrot", schatten=0.7)
        h.aussen([(74, 93.6, 0), (74, 63.1, v * 28), (74, 59, v * 28), (74, 89.5, 0)], (1, 0, 0), w, "balken")
        h.aussen([(74, 90, 0), (74, 59.5, v * 28), (66, 59.5, v * 28), (66, 90, 0)], (0, -1, 0), w, "balken")
        h.aussen([(74, 62.5, v * 28), (hx(62), 62.5, v * 28), (hx(62), 59.5, v * 28), (74, 59.5, v * 28)], (0, 0, v), w, "balken")
        h.aussen([(74, 59.6, v * 28), (hx(60), 59.6, v * 28), (hx(60), 59.6, v * 21), (74, 59.6, v * 21)], (0, -1, 0), w, "balken")
        h.aussen([(74, 94.8, 0), (hx(94), 94.8, 0), (hx(90), 90.4, v * 4), (74, 90.4, v * 4)], (0, 1, v), firstziegel_rot, "ziegelrot", schatten=0.3)

    # Schornstein aus Klinker mit Haube
    x, z = 12.0, -44.0
    h.quader((x - 7, 86, z - 7), (x + 7, 121, z + 7), klinker, "klinker", ohne="tu")
    h.quader((x - 8.2, 115, z - 8.2), (x + 8.2, 118, z + 8.2), gelbziegel, "klinker")
    h.quader((x - 9.4, 121, z - 9.4), (x + 9.4, 123.5, z + 9.4), sandstein, "sandstein")
    for vx, vz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        a, b = (x + 9 * (vx - vz), 123.5, z + 9 * (vz + vx)), (x + 9 * (vx + vz), 123.5, z + 9 * (vz - vx))
        h.aussen([(a[0] - vx * 9, 129, a[2] - vz * 9), (b[0] - vx * 9, 129, b[2] - vz * 9), b, a], (vx, 1, vz), schieferfirst, "schiefer", umriss=[(0.5, 0), (1, 1), (0, 1)])
    h.quader((x - 0.7, 128, z - 0.7), (x + 0.7, 134, z + 0.7), eisen, "eisen", ohne="u")
    return h


# ---- Gotisches Haus

balken_schwarz = holz((12, 11, 10), (88, 82, 74), (46, 50, 36), 0.62)


def kalkputz(f, orte, rng):
    """Frisch gekalkter, hellerer Putz"""
    return putz(f, orte, rng) * 0.62 + np.array([250, 247, 236]) * 0.38


def ziegel_braun(f, orte, rng):
    return ziegel(f, orte, rng, (38, 18, 12), (126, 70, 46), (110, 92, 56), 0.80, True)


def rotholz(f, orte, rng):
    """Rot gestrichenes Brett mit Eisenhaken"""
    farbe = einfaerben(0.52 + 0.3 * (rauschen((f.h, f.b), 6, int(rng.integers(1 << 30))) - 0.5), (52, 14, 10), (196, 92, 78))
    if f.b > 40 and f.h > 3:
        for x in range(8, f.b - 4, 21):
            farbe[1:, x:x + 2] = (24, 24, 24)
    return _kanten(farbe, 20, 40)


def waben(f, orte, rng):
    """Bleiverglasung aus sechseckigen Scheiben"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b].astype(float)
    x = x - b / 2 + 0.5
    weite, zeile = 5.4, 4.7
    beste, zweite, nummer = np.full((h, b), 99.0), np.full((h, b), 99.0), np.zeros((h, b))
    for r in range(-1, int(h / zeile) + 2):
        for s in range(-int(b / weite / 2) - 2, int(b / weite / 2) + 3):
            ab = np.hypot(x - (s + 0.5 * (r % 2)) * weite, y - r * zeile)
            neu = ab < beste
            zweite = np.where(neu, beste, np.minimum(zweite, ab))
            nummer = np.where(neu, r * 31 + s, nummer)
            beste = np.minimum(beste, ab)
    zahl = np.abs(np.sin(nummer * 12.9898 + rng.random() * 9) * 43758.5453) % 1
    farbe = einfaerben(0.20 + 0.42 * zahl + 0.20 * (1 - y / h) - 0.03 * beste, (24, 38, 52), (176, 196, 196))
    farbe[zweite - beste < 1.0] = (16, 17, 20)
    farbe[:2] *= 0.5
    farbe[:, :1] *= 0.5
    return farbe


def schild(f, orte, rng):
    """Aushängeschild: goldene Brezel auf dunklem Holz"""
    h, b = f.h, f.b
    if min(h, b) < 8:
        return einfaerben(np.full((h, b), 0.4), (12, 11, 10), (88, 82, 74))
    y, x = np.mgrid[0:h, 0:b]
    u, v = (x + 0.5) / b * 2 - 1, (y + 0.5) / h * 2 - 1
    farbe = einfaerben(0.35 + 0.2 * rng.random((h, b)), (12, 11, 10), (88, 82, 74))
    ringe = np.minimum(np.abs(np.hypot((u + 0.30) / 0.36, (v + 0.12) / 0.42) - 1), np.abs(np.hypot((u - 0.30) / 0.36, (v + 0.12) / 0.42) - 1))
    unten = np.where(v > 0, np.abs(np.hypot(u / 0.66, (v + 0.1) / 0.66) - 1), 9)
    gold = (ringe < 0.28) | (unten < 0.17)
    farbe[gold] = einfaerben(0.8 - 0.35 * v, (112, 72, 12), (248, 224, 136))[gold]
    farbe[[0, -1]] = farbe[:, [0, -1]] = (168, 116, 32)
    return farbe


def _bogenband(seite: Seite, s0, y0, s1, y1, bauch, dick=4.8, tief=1.6):
    """Gebogenes Kopf- oder Fußband; `bauch`: Ausschlag quer zur Sehne"""
    p0, p1 = np.array([s0, y0], float), np.array([s1, y1], float)
    q = np.array([-(p1 - p0)[1], (p1 - p0)[0]]) / np.linalg.norm(p1 - p0) * bauch
    punkte = [p0 + (p1 - p0) * a + q * 4 * a * (1 - a) for a in np.linspace(0, 1, 5)]
    for k, (a, b) in enumerate(zip(punkte, punkte[1:])):
        weiter = (b - a) * 0.06                         # die Stücke greifen ineinander
        seite.balken(*(a - weiter), *(b + weiter), dick=dick, tief=tief + 0.04 * k, rampe="schwarzholz")


def _knagge(seite: Seite, s, breit, y0, y1, aus):
    """Geschnitzte Knagge: Stütze, die nach oben im Bogen bis `aus` vorspringt"""
    h, o, w = seite.haus, seite.ort, seite.holz
    a = np.linspace(0, 1, 5)
    ys, vor = y0 + (y1 - y0) * a, 2.6 + (aus - 2.6) * a ** 2.2
    ys = np.append(ys, y1 + 0.01)
    raus = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    quer = np.array(o(1, 0, 0)) - np.array(o(0, 0, 0))
    for k in range(4):
        u, v = (ys[k], vor[k]), (ys[k + 1], vor[k + 1])
        h.aussen([o(s - breit, *v), o(s + breit, *v), o(s + breit, *u), o(s - breit, *u)], raus, w, "schwarzholz")
        for zu in (-1, 1):
            t = s + zu * breit
            h.aussen([o(t, v[0], 0), o(t, *v), o(t, *u), o(t, u[0], 0)], quer * zu, w, "schwarzholz")
    seite.kasten(s - breit - 0.6, s + breit + 0.6, y0 - 2, y0, 0, 3.4, w, "schwarzholz")


def _fensterband(seite: Seite, s0, s1, y0, y1, n=3, pfosten=2.2):
    """Reihe schmaler Fenster mit Wabenglas zwischen Holzpfosten"""
    weite = (s1 - s0 - pfosten) / n
    for k in range(n + 1):
        s = s0 + pfosten / 2 + k * weite
        seite.balken(s, y0 - 1, s, y1 + 1, dick=pfosten, tief=1.5, rampe="schwarzholz")
        if k < n:
            seite.flaeche(s + pfosten / 2, s + weite - pfosten / 2, y0, y1, waben, "waben", aus=0.3)
    seite.balken(s0, y1 + 1.2, s1, y1 + 1.2, dick=2.6, tief=2.0, rampe="schwarzholz")
    seite.kasten(s0 - 1, s1 + 1, y0 - 2.4, y0, 0, 3.4, seite.holz, "schwarzholz")


def _vorkragung(unten: Seite, aus, y0, y1, s0, s1, koepfe):
    """Balkenköpfe und dazwischen die weiß verputzte Hohlkehle bis zur oberen Wand"""
    o = unten.ort
    raus = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0)) + (0, -1, 0)
    mitte = (y0 + (y1 - y0) * 0.62, aus * 0.42)
    for u, v in (((y0, 0), mitte), (mitte, (y1, aus))):
        unten.haus.aussen([o(s0, *v), o(s1, *v), o(s1, *u), o(s0, *u)], raus, kalkputz, "putz")
    for s in koepfe:
        unten.kasten(s - 2.8, s + 2.8, y0 - 0.5, y1 - 0.4, 0, aus + 1.6, unten.holz, "schwarzholz", ohne="")


def buergerhaus_e() -> Haus:
    """Gotisches Fachwerkhaus, Giebel zur Straße: zwei Vorkragungen auf Knaggen, schwarzes Holz, Wabenfenster in Dreiergruppen,
    rotes Blumenbrett, Spitzbogentür, rechts eine Brandmauer aus Sandstein"""
    h = Haus("buergerhaus_e", 41)
    w, S = balken_schwarz, "schwarzholz"
    first, neigung = 152.0, 0.95
    _querdach(h, first, neigung, ziegel_braun, "schindel", w, firstziegel_grat, first_z=True)
    unter = lambda s: first - 3 - neigung * abs(s)

    # Wände je Geschoss: Abstand von der Mitte vorn 74 / 82 / 88, an den Seiten 76 / 82
    eg = {"n": Seite(h, "n", 74, w), "s": Seite(h, "s", 76, w), "o": Seite(h, "o", 76, w), "w": Seite(h, "w", 76, w)}
    og = {r: Seite(h, r, 82, w) for r in "nsow"}
    giebel = {"n": Seite(h, "n", 88, w), "s": Seite(h, "s", 82.3, w)}
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=S, **mehr)

    grenzen = {"n": (-76, 76), "s": (-76, 76), "o": (-76, 74), "w": (-74, 76)}
    for r, seite in eg.items():
        s0, s1 = grenzen[r]
        if r == "w":
            seite.flaeche(s0, s1, BODEN, 15, sandstein, "sandstein")
        else:
            seite.flaeche(s0, s1, BODEN, 15, kalkputz, "putz")
            for a, c in (((s0 - 2, -70), (-30, s1 + 2)) if r == "n" else ((s0 - 2, s1 + 2),)):
                seite.kasten(a, c, BODEN, -51, 0, 2.4, sandstein, "sandstein", ohne="u")
    for r, seite in og.items():
        seite.flaeche(-82, 82, 20, 74, kalkputz, "putz")

    # ---- Erdgeschoss vorn: Spitzbogentür links, drei Dreierfenster
    vorn = eg["n"]
    pfosten = (-72, -27, 6, 39, 72)
    for s in pfosten:
        b(vorn, s, -51, s, 13, dick=7.5 if abs(s) == 72 else 6.5, tief=3.0)
    b(vorn, -76, 11.5, 76, 11.5, dick=6, tief=2.4)
    b(vorn, -23.5, -48, 68, -48, dick=6, tief=2.2)
    b(vorn, -23.5, -28.5, 68, -28.5, dick=4.6, tief=2.6)
    b(vorn, -23.5, 1.5, 68, 1.5, dick=4.6, tief=2.2)
    for s0, s1 in ((-22, 1), (11, 34), (44, 67)):
        _fensterband(vorn, s0 - 0.6, s1 + 0.6, -23.5, -3)
    for a in ((-23, -44, -8, -31, 1.5), (68, -44, 53, -31, -1.5)):
        x0, y0, x1, y1, bauch = a if a[0] < a[2] else (a[2], a[3], a[0], a[1], a[4])
        _bogenband(vorn, x0, y0, x1, y1, bauch, dick=4.2, tief=1.5)
    # Türfeld: Holzwand, darin der Spitzbogen
    vorn.flaeche(-68.5, -30, -56, 9, w, S, aus=0.4)
    breit, kaempfer, hoch = 28.0, -21.0, 21.0
    d0 = -49.3 - breit / 2
    a = np.linspace(0, np.pi / 3, 6)
    halb = [((1 - np.cos(x)), np.sin(x) / np.sin(np.pi / 3) * hoch) for x in a]       # links: Abstand vom Rand, Höhe über dem Kämpfer
    ganz = kaempfer + hoch + 56
    umriss = [(x, (hoch - y) / ganz) for x, y in halb] + [(1 - x, (hoch - y) / ganz) for x, y in halb[:-1][::-1]] + [(1, 1), (0, 1)]
    vorn.flaeche(d0, d0 + breit, -56, kaempfer + hoch, tuer, "tuerbild", aus=0.9, umriss=umriss)
    aussen = [(d0 + x * breit, kaempfer + y) for x, y in halb] + [(d0 + breit - x * breit, kaempfer + y) for x, y in halb[:-1][::-1]]
    aussen = [(d0, -56)] + aussen + [(d0 + breit, -56)]
    for (x0, y0), (x1, y1) in zip(aussen, aussen[1:]):
        b(vorn, x0, y0, x1, y1, dick=3.6, tief=3.2)
    vorn.kasten(-70, -30, BODEN, -56, 0, 13, sandstein, "sandstein", ohne="u")

    # Knaggen und erste Vorkragung
    for s in pfosten:
        _knagge(vorn, s, 2.8, -12, 14, 8.4)
    _vorkragung(vorn, 8, 14, 20.2, -82, 82, (-72, -50, -27, -10, 6, 22, 39, 56, 72))
    for r in "ow":
        _vorkragung(eg[r], 6, 14, 20.2, -82, 82, np.linspace(-72, 72, 8))
        for s in (-72, 72):
            _knagge(eg[r], s, 2.8, -8, 14, 6.4)
    _vorkragung(eg["s"], 6, 14, 20.2, -82, 82, np.linspace(-72, 72, 8))

    # ---- Obergeschoss vorn: vier Dreiergruppen über dem roten Blumenbrett
    vorn = og["n"]
    b(vorn, -82, 22.8, 82, 22.8, dick=6, tief=2.6, enden=True)
    b(vorn, -82, 70.5, 82, 70.5, dick=6, tief=2.4, enden=True)
    for s in (-78, -39, 0, 39, 78):
        b(vorn, s, 25.8, s, 67.5, dick=6.5, tief=2.8)
        _knagge(vorn, s, 2.8, 48, 70, 6.6)
    for m in (-58.5, -19.5, 19.5, 58.5):
        _fensterband(vorn, m - 15.5, m + 15.5, 43.5, 59.5)
        for v in (-5, 5):                                # kurze Stiele über den Fenstern
            b(vorn, m + v, 62, m + v, 67.5, dick=2, tief=1.4)
    for v in (-1, 1):
        for x0, y0, x1, y1, bauch in ((74, 38, 62, 26, 1.2),):
            x0, x1 = v * x0, v * x1
            _bogenband(vorn, *((x1, y1, x0, y0) if x1 < x0 else (x0, y0, x1, y1)), -bauch if v > 0 else -bauch, dick=4.2)
    for s0, s1 in ((-82, -40.5), (-39.5, -0.5), (0.5, 39.5), (40.5, 82)):
        vorn.kasten(s0, s1, 36.8, 41.0, 3.0, 9.0, rotholz, "rotholz", ohne="")
    for m in (-19.5, 58.5):
        vorn.flaeche(m - 17, m + 17, 38, 49, blumen, "blumen", aus=7.5, schnitt=True, schatten=0.25)
        vorn.flaeche(m - 16, m + 16, 39, 51, blumen, "blumen", aus=5.0, schnitt=True, schatten=0.25)

    # Zweite Vorkragung und Giebel
    _vorkragung(vorn, 6, 72.5, 78.2, -80, 80, (-78, -58.5, -39, -19.5, 0, 19.5, 39, 58.5, 78))
    unten_g = 73.0
    for r, seite in giebel.items():
        # Unterkante so breit wie das Dach dort
        g0 = 76.5 if r == "n" else unten_g
        halbe = (first - 3 - g0) / neigung
        seite.flaeche(-halbe, halbe, g0, first - 3, kalkputz, "putz", umriss=[(0.5, 0), (1, 1), (0, 1)])
        k = lambda y, dick=5: (first - 3 - y - dick / 2) / neigung - 1.0
        b(seite, -k(79.5), 79.5, k(79.5), 79.5, dick=5, tief=2.6)
        b(seite, -k(98), 98, k(98), 98, dick=4.6, tief=2.0)
        b(seite, -k(119), 119, k(119), 119, dick=4.6, tief=2.2)
        b(seite, -k(132, 4), 132, k(132, 4), 132, dick=3.6, tief=1.8)
        for v in (-1, 1):
            b(seite, v * 36, 82, v * 36, unter(36) - 1.5, dick=5, tief=2.2)
            b(seite, v * 18.5, 82, v * 18.5, 116.7, dick=5, tief=2.3)
            b(seite, v * 7, 121, v * 7, unter(7) - 1.5, dick=4, tief=2.0)
            x0, x1 = v * 42, v * 53
            _bogenband(seite, *((x0, 95.5, x1, 82) if v > 0 else (x1, 82, x0, 95.5)), 1.0, dick=4.2)
        b(seite, 0, 82, 0, 95.7, dick=4.4, tief=1.8)
        _fensterband(seite, -16, 16, 102.5, 114, n=4 if r == "n" else 3)
        seite.flaeche(-3.75, 3.75, 122, 129.3, fensterglas(1, 1), "glasbild", aus=0.4)
        if r == "n":
            seite.kasten(-17, 17, 97, 101, 2.4, 7.0, balken, "stirn", ohne="")

    # ---- Seiten und Rückwand
    for r in "ows":
        seite, unten = og[r], eg[r]
        b(seite, -82, 22.8, 82, 22.8, dick=6, tief=2.4)
        b(seite, -82, 70.5, 82, 70.5, dick=6, tief=2.4)
        b(seite, -75, 40.5, 75, 40.5, dick=4.6, tief=1.8)
        for s in (-78, -46, -16, 16, 46, 78):
            b(seite, s, 25.8, s, 67.5, dick=6, tief=2.2)
        for s0, s1 in ((-43, -19), (19, 43)):
            _fensterband(seite, s0 + 1, s1 - 1, 45, 60)
        for v in (-1, 1):
            for y0, y1, bauch in ((26, 38, 1.6), (67, 43, -1.8)):
                x0, x1 = v * 50, v * 74
                _bogenband(seite, *((x0, y0, x1, y1) if v > 0 else (x1, y1, x0, y0)), bauch)
        _bogenband(seite, -13, 43, 13, 67, 0.0)
        if r == "w":
            continue
        g0, g1 = grenzen[r]
        b(unten, g0, 11.5, g1, 11.5, dick=6, tief=2.2)
        b(unten, g0, -48, g1, -48, dick=6, tief=2.2)
        b(unten, g0 + 6, -20, g1 - 6, -20, dick=4.6, tief=1.8)
        for s in (-71, -38, -12, 12, 38, 70):
            b(unten, s, -45, s, 8.5, dick=6, tief=2.3)
        for s0, s1 in ((-35, -15), (15, 35)):
            _fensterband(unten, s0, s1, -15.5, 4)
        for v in (-1, 1):
            x0, x1 = v * 42, v * 67
            _bogenband(unten, *((x0, -44, x1, -23) if v > 0 else (x1, -23, x0, -44)), 2.0 * v)
            _bogenband(unten, *((x0, 8, x1, -17) if v > 0 else (x1, -17, x0, 8)), -2.0 * v)

    # Brandmauer rechts: Strebepfeiler, nach oben ausgebrochen
    mauer = eg["w"]
    for s0, s1, y, aus in ((-80, -56, 6, 8), (-80, -64, 17, 8), (-80, -48, -28, 11), (30, 52, -10, 7)):
        mauer.kasten(s0, s1, BODEN, y, -1, aus, sandstein, "sandstein", ohne="u")
    mauer.fenster(-14, 6, -16, 0, scheiben=(2, 2))

    # Aushängeschild und Laterne
    vorn = eg["n"]
    vorn.kasten(-20.6, -19.4, 8.6, 9.8, 0, 15, eisen, "eisen")
    vorn.kasten(-20.4, -19.6, 5.6, 8.6, 5.2, 6.0, eisen, "eisen", ohne="ou")
    vorn.kasten(-20.4, -19.6, 5.6, 8.6, 12.2, 13.0, eisen, "eisen", ohne="ou")
    vorn.kasten(-20.7, -19.3, -5, 5.8, 3.6, 14.6, schild, "schild", ohne="")

    # Schornstein
    h.quader((16, 118, 22), (32, 160, 38), bruchstein, "stein", ohne="tu")
    h.quader((14, 160, 20), (34, 164, 40), quaderstein, "stein")
    h.quader((20, 164, 26), (28, 169, 34), firstziegel, "schindel", ohne="u")
    return h


# ---- Ärmlicher Hof

balken_grau = holz((40, 36, 31), (138, 129, 113), (74, 72, 46), 0.66, 0.045, 0.14)
G = "grauholz"


def lehm(f, orte, rng):
    """Alter Lehmputz: ruhige Fläche mit großen Flecken, vereinzelt liegt das Mauerwerk frei"""
    h, b = f.h, f.b
    los = lambda weite: rauschen((h, b), weite, int(rng.integers(1 << 30)))
    farbe = einfaerben(0.66 + 0.26 * (los(34) - 0.5) + 0.05 * (los(8) - 0.5), (74, 58, 38), (226, 211, 178))
    ocker = np.clip(los(30) - 0.62, 0, 1)[..., None] * 1.8          # frischere Lehmflecken
    farbe = farbe * (1 - ocker) + np.array([178, 134, 82]) * ocker
    bild = foto("bruchstein", 40)
    steine = np.array([138, 121, 94]) + (kacheln(bild, h, b, int(rng.integers(60)), int(rng.integers(60))) - bild.mean((0, 1))) * 0.6
    blank = los(26)
    farbe[blank > 0.70] = steine[blank > 0.70]
    farbe[(blank > 0.68) & (blank <= 0.70)] *= 0.75
    nass = np.clip((-42 - orte[..., 1] + 8 * los(16)) / 26, 0, 1)[..., None] * 0.5
    return farbe * (1 - nass) + np.array([84, 78, 50]) * nass


def bretter(f, orte, rng):
    """Verwittertes Brettertor: breite Bretter, Ritzen, unten dunkler"""
    h, b = f.h, f.b
    if min(h, b) < 5:
        return einfaerben(np.full((h, b), 0.4), (40, 36, 31), (132, 123, 107))
    vorlage = helligkeit(foto("balken", 60))
    farbe = einfaerben(0.40 + 0.04 * kacheln(vorlage, h, b, int(rng.integers(90)), int(rng.integers(90))), (34, 30, 26), (132, 122, 105))
    x = 0
    while x < b:
        breit = int(rng.integers(10, 15))
        farbe[:, x:x + breit] *= 0.92 + 0.16 * rng.random()
        farbe[:, x] *= 0.45
        x += breit
    return farbe * (1.08 - 0.28 * np.linspace(0, 1, h) ** 3)[:, None, None]


def ziegel_alt(f, orte, rng):
    """Altes Dach: wenig Unterschied von Ziegel zu Ziegel, dafür große Flecken; einzelne Ziegel fehlen"""
    farbe = ziegel(f, orte, rng, (62, 32, 22), (136, 80, 54), (118, 84, 58), 0.74, True)
    mittel = np.array([98, 55, 37]) * (0.86 + 0.28 * rauschen((f.h, f.b), 32, int(rng.integers(1 << 30))))[..., None]
    farbe = farbe * 0.55 + mittel * 0.45
    for _ in range(int(f.h * f.b / 9000)):
        y, x = int(rng.integers(0, max(1, f.h - 13))), int(rng.integers(0, max(1, f.b - 12)))
        farbe[y:y + 11, x:x + 10] = (30, 20, 16)
    return farbe


def dachinnen(f, orte, rng):
    """Dachboden von innen: Sparren und Latten im Dunkeln, ein paar Lichtritzen"""
    farbe = einfaerben(0.20 + 0.16 * rauschen((f.h, f.b), 9, int(rng.integers(1 << 30))), (10, 8, 7), (112, 92, 70))
    farbe[(np.arange(f.h) % 9) < 2] *= 1.7
    farbe[:, (np.arange(f.b) % 24) < 4] *= 2.0
    farbe[rng.random((f.h, f.b)) > 0.996] = (150, 144, 124)
    return farbe


def dunkel(f, orte, rng):
    return einfaerben(0.10 + 0.12 * rng.random((f.h, f.b)), (8, 7, 6), (90, 80, 70))


def efeu(f, orte, rng):
    """Efeu: geschlossene dunkle Fläche mit wenigen größeren Blättern, am Rand ausfransend"""
    h, b = f.h, f.b
    bild = np.zeros((h, b, 4))
    y, x = np.mgrid[0:h, 0:b]
    rand = np.minimum(x, b - 1 - x) / (b / 2)
    da = rauschen((h, b), 12, int(rng.integers(1 << 30))) + 0.75 * rand + 0.35 * (y / h) > 0.80
    bild[da] = (36, 54, 20, 1)
    for _ in range(int(h * b / 34)):
        by, bx = int(rng.integers(0, max(1, h - 4))), int(rng.integers(0, max(1, b - 4)))
        if da[by:by + 4, bx:bx + 4].mean() < 0.7:
            continue
        ton = einfaerben(np.array([0.45 + 0.25 * rng.random()]), (20, 32, 10), (118, 146, 60))[0]
        bild[by:by + 3, bx:bx + 4] = (*ton, 1)
        bild[by + 3, bx + 1:bx + 3] = (*(ton * 0.8), 1)
    return bild


def gras(f, orte, rng):
    """Grasbüschel aus zwei Texel breiten Halmen"""
    h, b = f.h, f.b
    bild = np.zeros((h, b, 4))
    for x in range(0, b, 2):
        hoch = int(h * (0.25 + 0.6 * rng.random() ** 1.6))
        ton = einfaerben(np.linspace(0.6, 0.2, h), (24, 34, 12), (104, 122, 54)) * (0.9 + 0.2 * rng.random())
        bild[h - hoch:, x:x + 2, :3], bild[h - hoch:, x:x + 2, 3] = ton[h - hoch:, None], 1
    return bild


def wagenrad(f, orte, rng):
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b]
    u, v = (x + 0.5) / b * 2 - 1, (y + 0.5) / h * 2 - 1
    r, w = np.hypot(u, v), np.arctan2(v, u)
    speiche = np.abs(np.sin(w * 4)) * r < 0.13
    da = (np.abs(r - 0.86) < 0.13) | ((r < 0.86) & speiche) | (r < 0.2)
    farbe = einfaerben(0.45 + 0.3 * rng.random((h, b)) - 0.2 * v, (38, 32, 26), (156, 142, 118))
    farbe[(r > 0.93)] = (44, 46, 48)
    farbe[r < 0.09] = (18, 16, 14)
    return np.dstack([farbe, da.astype(float)])


def _dachteil(h: Haus, first, neigung, mitte, weiten, von, bis, quer, durchhang=3.0, offen=(), maler=ziegel_alt, holz=None, rampe=G, dachrampe="schindel", firstmaler=None):
    """Satteldach über einem Teil des Hauses. `quer`: First längs x, sonst längs z; `mitte`: Lage des Firsts, `weiten`: Dachtiefe
    zur negativen und zur positiven Seite, `von`/`bis`: Enden des Firsts; `offen`: Enden ohne Untersicht"""
    w = holz or balken_grau
    lage = (lambda t, y, d: (t, y, d)) if quer else (lambda t, y, d: (d, y, t))
    richtung = lambda t, y, d: np.array(lage(t, y, d), float)
    mitte_t, halb_t = (von + bis) / 2, (bis - von) / 2
    senke = lambda t: durchhang * (1 - ((t - mitte_t) / halb_t) ** 2)
    hoehe = lambda d, t: first - neigung * d - senke(t) * (1 - d / 150)
    stuecke = np.linspace(von, bis, 6)
    for seite, weite in zip((-1, 1), weiten):
        baender = [0, weite * 0.34, weite * 0.68, weite]
        for t0, t1 in zip(stuecke, stuecke[1:]):
            p = lambda t, d, dy=0.0: lage(t, hoehe(d, t) + dy, mitte + seite * d)
            for d0, d1 in zip(baender, baender[1:]):
                h.aussen([p(t0, d0), p(t1, d0), p(t1, d1), p(t0, d1)], (0, 1, 0), maler, dachrampe, schatten=0.8)
            h.aussen([p(t0, weite), p(t1, weite), p(t1, weite, -2.6), p(t0, weite, -2.6)], richtung(0, 0, seite), w, rampe)
            h.aussen([p(t0, weite, -2.6), p(t1, weite, -2.6), p(t1, weite - 13, -2.6), p(t0, weite - 13, -2.6)], (0, -1, 0), w, rampe)
            h.aussen([p(t0, 0, 2), p(t1, 0, 2), p(t1, 5, 1.6), p(t0, 5, 1.6)], richtung(0, 1, seite * 0.2), firstmaler or firstziegel_grat, dachrampe if firstmaler else "schindel", schatten=0.3)
        for t, nach in ((von, -1), (bis, 1)):
            p = lambda d, dy, dt=0.0: lage(t + dt, hoehe(d, t) + dy, mitte + seite * d)
            for d0, d1 in zip(baender, baender[1:]):
                h.aussen([p(d0, 0.7), p(d1, 0.7), p(d1, -3.6), p(d0, -3.6)], richtung(nach, 0, 0), w, rampe)
                if t not in offen:
                    h.aussen([p(d0, -2.6), p(d1, -2.6), p(d1, -2.6, -nach * 10), p(d0, -2.6, -nach * 10)], (0, -1, 0), w, rampe)
    return hoehe


def _luke(seite: Seite, s0, s1, y0, y1, maler, rampe, dick=3.0, tief=2.2):
    """Öffnung mit einfachem grauem Rahmen"""
    seite.flaeche(s0, s1, y0, y1, maler, rampe, aus=0.7)
    for a in ((s0 - dick / 2, y0 - 1, s0 - dick / 2, y1 + dick), (s1 + dick / 2, y0 - 1, s1 + dick / 2, y1 + dick), (s0 - dick, y1 + dick / 2, s1 + dick, y1 + dick / 2)):
        seite.balken(*a, dick=dick, tief=tief, rampe=G)
    seite.kasten(s0 - dick - 1, s1 + dick + 1, y0 - 2.6, y0, 0, tief + 1.4, seite.holz, G)


def _tor(seite: Seite, s0, s1, y0, y1, fluegel=2):
    """Zweiflügeliges Brettertor mit Querleisten, die Flügel stehen ungleich vor"""
    weite = (s1 - s0) / fluegel
    for k in range(fluegel):
        a, b = s0 + k * weite + 0.4, s0 + (k + 1) * weite - 0.4
        vor = 1.6 + 1.0 * (k % 2)
        seite.kasten(a, b, y0 + 1.2 * (k % 2), y1, 0.2, vor, bretter, G, ohne="u")
        for y in (y0 + (y1 - y0) * 0.18, y0 + (y1 - y0) * 0.80):
            seite.kasten(a + 0.5, b - 0.5, y - 1.5, y + 1.5, vor, vor + 1.0, seite.holz, G)
    m = (s0 + s1) / 2
    seite.kasten(m - 4.5, m + 4.5, (y0 + y1) / 2 - 0.9, (y0 + y1) / 2 + 0.9, 2.6, 3.6, eisen, "eisen")


def buergerhaus_f() -> Haus:
    """Ärmlicher Winkelhof: links ein niedriges Giebelhaus, rechts der hohe Wirtschaftsteil mit offenem Dachgiebel; graues Holz,
    bröckelnder Lehmputz, Brettertore, Efeu. Alles steht etwas schief."""
    h = Haus("buergerhaus_f", 53)
    w = balken_grau
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=G, **mehr)

    # ---- Dächer: hoher Teil x -82 … 12 (First längs x), Giebelhaus x 12 … 84 (First längs z)
    hf, hn = 112.0, 0.98
    _dachteil(h, hf, hn, 3.0, (91, 91), -92, 19, True, 4.0, offen=(19,))
    nf, nn = 60.0, 1.17
    _dachteil(h, nf, nn, 48.0, (36, 45), -91, 90, False, 3.0)

    # ---- Wände
    haupt, klein = Seite(h, "n", 76, w), Seite(h, "n", 82, w)          # vorn: s = -x
    rueck = Seite(h, "s", 82, w)                                      # hinten: s = x
    west, ost, mitte = Seite(h, "w", 82, w), Seite(h, "o", 84, w), Seite(h, "o", 12, w)
    haupt.flaeche(-12, 82, BODEN, 31, lehm, "lehm")
    klein.flaeche(-84, -12, BODEN, 16, lehm, "lehm")
    klein.flaeche(-84, -12, 16, nf - 3, lehm, "lehm", umriss=[(0.5, 0), (1, 1), (0, 1)])
    ost.flaeche(-82, 82, BODEN, 14.5, lehm, "lehm")
    h.aussen([(12, 16, -82), (12, 16, -76), (12, BODEN, -76), (12, BODEN, -82)], (-1, 0, 0), lehm, "lehm")
    rueck.flaeche(-82, 12, BODEN, 31, lehm, "lehm")
    rueck.flaeche(12, 84, BODEN, 16, lehm, "lehm")
    rueck.flaeche(12, 84, 16, nf - 3, lehm, "lehm", umriss=[(0.5, 0), (1, 1), (0, 1)])
    west.flaeche(-76, 82, BODEN, 31.6, lehm, "lehm")
    west.flaeche(-76, 82, 31.6, hf - 3, lehm, "lehm", umriss=[(0.5, 0), (1, 1), (0, 1)])
    mitte.flaeche(-78, 72, 8, 35, lehm, "lehm")

    # ---- offener Giebel: Dachstuhl vor dunklem Dachboden
    innen = lambda d: hf - hn * d - 5.0              # bleibt unter dem durchhängenden Dach
    for v in (-1, 1):
        h.aussen([(17, innen(0), 3), (-81, innen(0), 3), (-81, innen(77), 3 + v * 77), (17, innen(77), 3 + v * 77)], (0, -1, -v), dachinnen, G, schatten=0.6)
    h.aussen([(12, 35, -66), (-81, 35, -66), (-81, 35, 72), (12, 35, 72)], (0, 1, 0), dachinnen, G, schatten=0.6)
    h.aussen([(-81, 109, -76), (-81, 109, 82), (-81, 33, 82), (-81, 33, -76)], (1, 0, 0), dunkel, G, umriss=[(0.5, 0), (1, 1), (0, 1)])
    for tiefe, seite in ((0, mitte), (1, Seite(h, "o", -28, w))):     # zwei Binder hintereinander, s = -z, First bei s = -3
        dach = lambda s: innen(abs(s + 3)) - 1.5 - 1.5 * tiefe
        for v in (-1, 1):
            b(seite, *((-3, dach(-3), 67, dach(67)) if v > 0 else (-73, dach(-73), -3, dach(-3))), dick=5, tief=3.0)
            b(seite, v * 30 - 3, 37, v * 30 - 3, dach(v * 30 - 3), dick=5, tief=2.4)
            x0, y0, x1, y1 = -3 + v * 5, 88, -3 + v * 28, 66
            b(seite, *((x0, y0, x1, y1) if v > 0 else (x1, y1, x0, y0)), dick=4, tief=2.0)
            x0, y0, x1, y1 = -3 + v * 34, 40, -3 + v * 50, 58
            b(seite, *((x0, y0, x1, y1) if v > 0 else (x1, y1, x0, y0)), dick=4, tief=2.0)
        b(seite, -48, 64, 42, 64, dick=5, tief=3.4, enden=True)
        b(seite, -3, 40, -3, 103, dick=5.5, tief=2.8)
        b(seite, -24, 85, 18, 85, dick=4, tief=3.2, enden=True)
        b(seite, -70, 37, 64, 37, dick=6, tief=3.6, enden=True)
    for z in (-27, 33):                                               # Pfetten nach hinten
        h.quader((-80, 63, z - 2), (14, 67, z + 2), w, G, ohne="w")

    # ---- Giebelhaus vorn: Tor, darüber Ladeluke mit Bogen und ein Laden
    unter = lambda s: nf - 3 - nn * abs(s + 48)
    for s in (-81, -15):
        b(klein, s, -57, s, 13.5, dick=6, tief=2.6)
    b(klein, -84, -57, -76, -57, dick=5, tief=2.4)
    b(klein, -84, -8.5, -12, -8.5, dick=6.5, tief=2.8, enden=True)
    b(klein, -78, 13.5, -18, 13.5, dick=5, tief=2.2)
    b(klein, -65, 31, -31, 31, dick=4.6, tief=2.2)
    _tor(klein, -72, -24, -59, -13)
    for s in (-74.5, -21.5):
        b(klein, s, -59, s, -11, dick=5, tief=2.6)
    bogen = [(0.5 - 0.5 * np.cos(a), 0.24 * (1 - np.sin(a))) for a in np.linspace(0, np.pi, 9)]
    klein.flaeche(-59, -37, -5, 24, bretter, G, aus=1.4, umriss=bogen + [(1, 1), (0, 1)])
    for s in (-61, -35):
        b(klein, s, -5, s, 28.5, dick=4.4, tief=2.4)
    klein.kasten(-62, -34, -6.5, -4.5, 0, 4.2, w, G)
    _luke(klein, -54, -42, 35, 45, bretter, G, dick=2.6)
    for x0, y0, x1, y1 in ((-78, -4, -65, 11), (-31, 11, -18, -5)):
        b(klein, x0, y0, x1, y1, dick=4.2, tief=1.8)

    # ---- hoher Teil vorn: unten zwei Tore, dazwischen geflicktes Feld, oben Fachwerk
    b(haupt, 26, -6, 82, -6, dick=7.5, tief=3.0, enden=True)
    for s in np.linspace(-6, 76, 6):
        haupt.kasten(s - 2.2, s + 2.2, -1.8, 1.8, 0, 4.6, w, G, ohne="", vorn=(stirnholz, "stirn"))
    b(haupt, -12, 4.4, 82, 4.4, dick=5, tief=2.4)
    b(haupt, -12, 26.8, 82, 26.8, dick=5, tief=2.4)
    for s in (-9, 26, 46.5, 79):
        b(haupt, s, -59, s, -10 if s > 30 else 2, dick=6.5, tief=2.8)
    haupt.flaeche(-5.5, 22.5, -59, -3, tuer, "tuerbild", aus=0.6)
    b(haupt, -5.5, -0.8, 22.5, -0.8, dick=4.4, tief=2.6)
    _tor(haupt, 50.5, 75, -59, -11)
    haupt.flaeche(30, 43, -58, -38, backstein, "backstein", aus=0.6)
    b(haupt, 29.5, -36, 43.2, -36, dick=4, tief=1.8)
    haupt.flaeche(27, 46, -59.5, -40.5, wagenrad, G, aus=4.6, schnitt=True, schatten=0.0)
    for s in (-9, 8, 28, 47, 79):
        b(haupt, s, 7, s, 24.5, dick=5, tief=2.1)
    for x0, y0, x1, y1 in ((-6, 24, 5, 8), (31, 8, 44, 24), (66, 8, 76, 24)):
        b(haupt, x0, y0, x1, y1, dick=4.2, tief=1.7)
    _luke(haupt, 11.75, 19.25, 8.0, 22.6, fensterglas(1, 2), "glasbild", dick=2.2)
    haupt.kasten(20.6, 27, 9.5, 23, 0.6, 2.8, bretter, G)
    _luke(haupt, 57, 62, 12, 21, dunkel, G, dick=2.0)

    # ---- Rückseite, Seiten
    for s0, s1, oben in ((-82, 12, 26.8), (12, 84, 10)):
        b(rueck, s0, -57, s1, -57, dick=5, tief=2.0)
        b(rueck, s0, -8, s1, -8, dick=6.5, tief=2.6)
        b(rueck, s0, oben, s1, oben, dick=5, tief=2.2)
        for s in np.linspace(s0 + 3.5, s1 - 3.5, 5):
            b(rueck, s, -54.5, s, oben - 2.5, dick=5, tief=2.0)
    for x0, y0, x1, y1 in ((-76, -52, -60, -14), (-34, -14, -16, -52), (-55, -2, -40, 26), (-34, 24, -18, -2), (40, -52, 28, -14), (68, -14, 77, -52)):
        if x0 > x1:
            x0, y0, x1, y1 = x1, y1, x0, y0
        b(rueck, x0, y0, x1, y1, dick=4.2, tief=1.6)
    _luke(rueck, -52, -42, -36, -22, bretter, G)
    _luke(rueck, 43, 53, 20, 32, bretter, G)
    b(rueck, 20, 18, 76, 18, dick=4.4, tief=1.8)
    _luke(rueck, 36, 46, -38, -22, bretter, G)
    b(ost, -82, -8, 82, -8, dick=6, tief=2.4)
    b(ost, -82, 8.8, 82, 8.8, dick=5, tief=2.2)
    b(ost, -82, -57, 82, -57, dick=5, tief=2.0)
    for s in (-78, -40, -4, 34, 78):
        b(ost, s, -54.5, s, 6.3, dick=5.5, tief=2.0)
    for x0, y0, x1, y1 in ((-74, -52, -46, -13), (38, -13, 72, -52), (-34, -13, -10, -52)):
        b(ost, x0, y0, x1, y1, dick=4.4, tief=1.6)
    _luke(ost, 8, 20, -36, -20, bretter, G)
    b(west, -76, -57, 82, -57, dick=5, tief=2.0)
    b(west, -76, -6, 82, -6, dick=6.5, tief=2.6)
    b(west, -76, 30.5, 82, 30.5, dick=5.5, tief=2.4)
    b(west, -40, 66, 46, 66, dick=5, tief=2.0)
    for s in (-73, -36, 3, 42, 79):
        b(west, s, -54.5, s, 27.7, dick=5.5, tief=2.0)
    for s in (-30, 3, 36):
        b(west, s, 33.5, s, innen(abs(s - 3)) - 2, dick=5, tief=2.0)
    for x0, y0, x1, y1 in ((-69, -52, -41, -11), (46, -11, 75, -52), (-69, -1, -41, 26), (46, 26, 75, -1), (-60, 34, -36, 60), (42, 60, 66, 34)):
        b(west, x0, y0, x1, y1, dick=4.4, tief=1.6)
    _luke(west, -20, -8, -36, -18, dunkel, G)
    _luke(west, 14, 26, 42, 56, bretter, G)

    # ---- Efeu an der rechten Ecke, Gras am Fuß der Wände
    for s0, s1, y1, aus in ((66, 86, 27, 4.4), (72, 88, 4, 6.4)):
        haupt.flaeche(s0, s1, BODEN, y1, efeu, "laub", aus=aus, schnitt=True, schatten=0.35)
    for s0, s1, y1, aus in ((-80, -52, 24, 3.4), (-79, -62, -4, 5.4)):
        west.flaeche(s0, s1, BODEN, y1, efeu, "laub", aus=aus, schnitt=True, schatten=0.35)
    for seite, s0, s1 in ((klein, -86, -71), (klein, -30, -12), (haupt, 20, 52), (haupt, 72, 84), (rueck, -82, 34), (rueck, 48, 84), (ost, -84, 84), (west, -80, 84)):
        seite.flaeche(s0, s1, BODEN, -53, gras, "laub", aus=2.6, schnitt=True, schatten=0.3)
        seite.flaeche(s0, s1, BODEN, -55, gras, "laub", aus=4.0, schnitt=True, schatten=0.2)

    # Schornstein
    h.quader((-62, 88, 14), (-51, 116, 25), bruchstein, "stein", ohne="tu")
    h.quader((-63.2, 116, 12.8), (-49.8, 118.5, 26.2), bruchstein, "stein")

    # Alles steht schief: nach rechts geneigt, in sich leicht verdreht
    for f in h.flaechen:
        for e in f.ecken:
            hoch = e[1] - BODEN
            e += (-0.022 * hoch, 0.010 * e[0] * min(hoch, 40) / 40, 0.007 * hoch * e[0] / 82)
    return h


# ---- Romanischer Tempel

KALK_DUNKEL, KALK_HELL = (58, 50, 38), (212, 198, 168)


def _flecken(orte):
    """Große, weiche Helligkeitsflecken nach dem Weltort: laufen ohne Sprung über alle Teilflächen"""
    x, y, z = np.moveaxis(orte, -1, 0)
    return (np.sin(x * 0.061 + y * 0.043 + 1.3) + np.sin(z * 0.057 - y * 0.071 + 0.4) + np.sin((x + z) * 0.093 + y * 0.11)) / 3


def _verwittert(farbe, orte):
    """Unten feucht und leicht grünlich"""
    nass = np.clip((-44 - orte[..., 1] + 5 * _flecken(orte * 2.2)) / 24, 0, 1)[..., None] * 0.5
    return farbe * (1 - nass) + np.array([108, 104, 70]) * nass


def kalkquader(f, orte, rng):
    """Behauene Kalksteinquader mit zarten Fugen"""
    n = f.normale
    flach = np.hypot(n[0], n[2])
    laengs = orte @ np.array([-n[2], 0, n[0]]) / flach if flach > 0.3 else orte[..., 0]
    hoch = orte[..., 1] + 60 if flach > 0.3 else orte[..., 2]
    reihe = np.floor(hoch / 7.6)
    weit = laengs / 15.0 + np.abs(np.sin(reihe * 5.17)) + 40
    stein = np.floor(weit)
    zahl = np.abs(np.sin(reihe * 12.9898 + stein * 78.233) * 43758.5453) % 1
    farbe = einfaerben(0.70 + 0.14 * (zahl - 0.5) + 0.09 * _flecken(orte), KALK_DUNKEL, KALK_HELL)
    farbe[zahl > 0.90] = (farbe * 0.6 + np.array([168, 138, 98]) * 0.4)[zahl > 0.90]
    fuge = (hoch - reihe * 7.6 < 0.62) | ((weit - stein) * 15.0 < 0.62)
    farbe[fuge] *= 0.78
    return _verwittert(farbe, orte)


def kalkwand(f, orte, rng):
    """Glatt verputzte Wand"""
    wert = 0.78 + 0.13 * _flecken(orte) + 0.04 * (rauschen((f.h, f.b), 20, int(rng.integers(1 << 30))) - 0.5)
    return _verwittert(einfaerben(wert, KALK_DUNKEL, KALK_HELL), orte)


def werkstein(f, orte, rng):
    """Einzelner Bogen-, Gesims- oder Säulenstein, etwas heller mit Licht- und Schattenkante"""
    farbe = einfaerben(0.86 + 0.08 * (rng.random() - 0.5) + 0.06 * _flecken(orte), KALK_DUNKEL, KALK_HELL)
    return _kanten(_verwittert(farbe, orte), 8, 26) if min(f.h, f.b) > 3 else farbe


def ziegel_ruhig(f, orte, rng):
    """Dachziegel mit wenig Unterschied von Stein zu Stein"""
    farbe = ziegel(f, orte, rng, (66, 32, 20), (142, 82, 52), (124, 84, 54), 0.80, True)
    return farbe * 0.55 + np.array([104, 58, 37]) * (1 + 0.14 * _flecken(orte))[..., None] * 0.45


def zwoelferkreis(f, orte, rng):
    """Zwölf goldene Scheiben im Kreis: für jede der zwölf Gottheiten eine"""
    y, x = np.mgrid[0:f.h, 0:f.b]
    u, v = (x + 0.5) / f.b * 2 - 1, (y + 0.5) / f.h * 2 - 1
    r = np.hypot(u, v)
    farbe = einfaerben(0.40 + 0.12 * r, KALK_DUNKEL, KALK_HELL)
    gold = r < 0.24
    for k in range(12):
        w = k * np.pi / 6
        gold |= np.hypot(u - 0.66 * np.sin(w), v + 0.66 * np.cos(w)) < 0.135
    farbe[gold] = einfaerben(0.72 - 0.35 * v, (112, 72, 12), (248, 224, 136))[gold]
    return farbe


def gold(f, orte, rng):
    return einfaerben(np.full((f.h, f.b), 0.62 + 0.36 * f.normale[1]), (112, 72, 12), (248, 224, 136))


def glut(f, orte, rng):
    wert = rauschen((f.h, f.b), 4, int(rng.integers(1 << 30)))
    return einfaerben(np.clip(wert * 1.3 - 0.1, 0, 1), (90, 40, 10), (252, 220, 120))


def _saeule(h: Haus, x, z, stufen, maler=werkstein, rampe="kalkstein", nach=None, seiten=8, deckel=False):
    """Säule aus Ringen (Höhe, Halbmesser) von unten nach oben; `nach`: Halbsäule, nur was in diese Richtung (x, z) zeigt"""
    punkt = lambda w, y, r: (x + r * np.sin(w), y, z - r * np.cos(w))
    for k in range(seiten):
        w0, w1 = (k - 0.5) * 2 * np.pi / seiten, (k + 0.5) * 2 * np.pi / seiten
        aus = np.array([np.sin((w0 + w1) / 2), -np.cos((w0 + w1) / 2)])
        if nach is not None and aus @ np.array(nach) < -0.25:
            continue
        for (y0, r0), (y1, r1) in zip(stufen, stufen[1:]):
            h.aussen([punkt(w0, y1, r1), punkt(w1, y1, r1), punkt(w1, y0, r0), punkt(w0, y0, r0)], (aus[0], (r0 - r1) / max(abs(y1 - y0), 0.1), aus[1]), maler, rampe)
    if deckel:
        y, r = stufen[-1]
        rund = [(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, seiten, endpoint=False)]
        h.aussen([(x - r, y, z - r), (x + r, y, z - r), (x + r, y, z + r), (x - r, y, z + r)], (0, 1, 0), glut, "lampe", umriss=rund, schatten=0)


def _bogenring(seite: Seite, m, kaempfer, r0, r1, aus, unten=None, teile=9, rund=np.pi, start=np.pi, hinten=0.0, stein=None):
    """Bogen aus Werksteinen vom Halbmesser r0 bis r1, steht `aus` vor der Wand; `unten`: Gewände bis dort"""
    h, o = seite.haus, seite.ort
    bogen, gewaende = stein or (werkstein, "kalkstein"), stein or (kalkquader, "kalkstein")
    winkel = start - np.linspace(0, rund, teile + 1)
    p = lambda w, r, a: o(m + r * np.cos(w), kaempfer + r * np.sin(w), a)
    vorn = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    for a, b in zip(winkel, winkel[1:]):
        zu = np.array(p((a + b) / 2, 1, 0)) - np.array(p((a + b) / 2, 0, 0))
        h.aussen([p(a, r1, aus), p(b, r1, aus), p(b, r0, aus), p(a, r0, aus)], vorn, *bogen)
        h.aussen([p(a, r1, hinten), p(b, r1, hinten), p(b, r1, aus), p(a, r1, aus)], zu, *bogen)
        h.aussen([p(a, r0, hinten), p(b, r0, hinten), p(b, r0, aus), p(a, r0, aus)], -zu, *bogen)
    if unten is not None:
        for s0, s1 in ((m - r1, m - r0), (m + r0, m + r1)):
            seite.kasten(s0, s1, unten, kaempfer, hinten, aus, *gewaende, ohne="ou")


def _arkade(seite: Seite, mitten, r, s0, s1, y0, kaempfer, oben, tief, maler=kalkquader, teile=8):
    """Blendbögen: vorgesetzte Wandschicht mit rundbogigen Nischen (Mitten `mitten`, Halbmesser `r`)"""
    h, o = seite.haus, seite.ort
    grenzen = [s0] + [s for m in mitten for s in (m - r, m + r)] + [s1]
    vorn = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    quer = np.array(o(1, 0, 0)) - np.array(o(0, 0, 0))
    for a, b in zip(grenzen[::2], grenzen[1::2]):
        if b - a > 0.05:
            seite.flaeche(a, b, y0, oben, maler, "kalkstein", aus=tief)
    for m in mitten:
        winkel = np.linspace(np.pi, 0, teile + 1)
        for a, b in zip(winkel, winkel[1:]):
            (xa, ya), (xb, yb) = [(m + r * np.cos(w), kaempfer + r * np.sin(w)) for w in (a, b)]
            h.aussen([o(xa, oben, tief), o(xb, oben, tief), o(xb, yb, tief), o(xa, ya, tief)], vorn, maler, "kalkstein")
            innen = np.array(o(m, kaempfer)) - np.array(o((xa + xb) / 2, (ya + yb) / 2))
            h.aussen([o(xa, ya, 0), o(xb, yb, 0), o(xb, yb, tief), o(xa, ya, tief)], innen, werkstein, "kalkstein")
        for s, zu in ((m - r, quer), (m + r, -quer)):
            h.aussen([o(s, kaempfer, 0), o(s, kaempfer, tief), o(s, y0, tief), o(s, y0, 0)], zu, werkstein, "kalkstein")


def _schlitz(seite: Seite, m, y0, kaempfer, r):
    """Schmales Rundbogenfenster mit Steinrahmen"""
    hoch = kaempfer + r - y0
    bogen = [(0.5 + 0.5 * np.cos(a), (r - r * np.sin(a)) / hoch) for a in np.linspace(np.pi, 0, 8)]
    seite.flaeche(m - r, m + r, y0, kaempfer + r, dunkel, "grauholz", aus=0.3, umriss=bogen + [(1, 1), (0, 1)])
    _bogenring(seite, m, kaempfer, r, r + 2.4, 1.1, unten=y0, teile=6)
    seite.kasten(m - r - 3.2, m + r + 3.2, y0 - 2.4, y0, 0, 2.0, werkstein, "kalkstein")


def _strebe(seite: Seite, s, halb, fuss, kopf, tief):
    """Strebepfeiler mit schräger Abdeckung"""
    h, o = seite.haus, seite.ort
    raus = np.array(o(0, 0, 1)) - np.array(o(0, 0, 0))
    quer = np.array(o(1, 0, 0)) - np.array(o(0, 0, 0))
    seite.kasten(s - halb - 1.4, s + halb + 1.4, BODEN, -50, 0, tief + 1.6, kalkquader, "kalkstein", ohne="u")
    seite.flaeche(s - halb, s + halb, -50, fuss, kalkquader, "kalkstein", aus=tief)
    for zu in (-1, 1):
        t = s + zu * halb
        h.aussen([o(t, kopf, 0), o(t, fuss, tief), o(t, -50, tief), o(t, -50, 0)], quer * zu, kalkquader, "kalkstein")
    g = halb + 1.0
    steigung = (kopf - fuss) / tief
    h.aussen([o(s - g, kopf + 1.6, 0), o(s + g, kopf + 1.6, 0), o(s + g, fuss + 1.6 - steigung * 1.4, tief + 1.4), o(s - g, fuss + 1.6 - steigung * 1.4, tief + 1.4)], raus + (0, 1, 0), werkstein, "kalkstein")
    seite.flaeche(s - g, s + g, fuss - 1.4 - steigung * 1.4, fuss + 1.6 - steigung * 1.4, werkstein, "kalkstein", aus=tief + 1.4)
    for zu in (-1, 1):
        t = s + zu * g
        h.aussen([o(t, kopf + 1.6, 0), o(t, fuss + 1.6 - steigung * 1.4, tief + 1.4), o(t, fuss - 1.4 - steigung * 1.4, tief + 1.4), o(t, kopf - 1.4, 0)], quer * zu, werkstein, "kalkstein")


def _zeltring(h: Haus, innen, y_innen, aussen, y_aussen, wand):
    """Rundum fallendes Dach zwischen zwei Quadraten mit Traufkante und Untersicht bis zur Wand"""
    for k in range(4):
        w = k * np.pi / 2
        c, s = np.cos(w), np.sin(w)
        d = lambda q, y, weit: (q * c + weit * s, y, q * s - weit * c)
        zu = np.array([s, 0, -c])
        h.aussen([d(-innen, y_innen, innen), d(innen, y_innen, innen), d(aussen, y_aussen, aussen), d(-aussen, y_aussen, aussen)], zu + (0, 1, 0), ziegel_ruhig, "schindel", schatten=0.7)
        h.aussen([d(-aussen, y_aussen, aussen), d(aussen, y_aussen, aussen), d(aussen, y_aussen - 2.4, aussen), d(-aussen, y_aussen - 2.4, aussen)], zu, balken_dunkel, "balken")
        h.aussen([d(-aussen, y_aussen - 2.4, aussen), d(aussen, y_aussen - 2.4, aussen), d(wand, y_aussen - 2.4, wand), d(-wand, y_aussen - 2.4, wand)], (0, -1, 0), balken_dunkel, "balken")


def _konche(h: Haus, richtung, winkel, wand, r):
    """Halbrunder Anbau: fünf Blendbögen zwischen Halbsäulen, Kragsteine, halbes Kegeldach"""
    rad = np.radians(winkel)
    mx, mz = wand * np.sin(rad), -wand * np.cos(rad)
    ecke = r / np.cos(np.pi / 10)
    halb = r * np.tan(np.pi / 10)
    for k in range(-2, 3):
        teil = Wand(h, (mx, mz), winkel + k * 36, r)
        teil.flaeche(-halb, halb, -50, 17, kalkquader, "kalkstein")
        teil.kasten(-halb - 0.8, halb + 0.8, BODEN, -50, 0, 3.0, kalkquader, "kalkstein", ohne="ulr")
        _arkade(teil, (0,), 8.0, -halb, halb, -50, -4, 9.5, 2.0)
        if k % 2 == 0:
            _schlitz(teil, 0, -30, -14, 2.8)
        teil.kasten(-halb - 1.2, halb + 1.2, 9.5, 11.5, 0, 3.4, werkstein, "kalkstein", ohne="lr")
        for s in (-7.6, 0, 7.6):
            teil.kasten(s - 1.5, s + 1.5, 5.4, 9.5, 2.0, 4.0, werkstein, "kalkstein", ohne="o")
    for k in range(6):
        w = rad + (k - 2.5) * np.pi / 5
        aus = (np.sin(w), -np.cos(w))
        if k in (0, 5):                                   # dicht an der Hallenwand, ein wenig davor
            aus = tuple(np.array(aus) * 1.0)
        _saeule(h, mx + aus[0] * (ecke + 0.4), mz + aus[1] * (ecke + 0.4), ((-50, 4.6), (-46.5, 4.6), (-45.5, 3.4), (3, 3.2), (4, 3.6), (9.5, 5.2)), nach=aus)
    # Halbes Kegeldach
    weit, oben, unten = 43.0, 38.0, 17.6
    p = lambda w, y, a: (mx + a * np.sin(w), y, mz - a * np.cos(w))
    teile = np.linspace(rad - np.pi / 2, rad + np.pi / 2, 11)
    for a, b in zip(teile, teile[1:]):
        m = (a + b) / 2
        zu = np.array([np.sin(m), 0, -np.cos(m)])
        for (y1, r1), (y0, r0) in (((oben, 0.6), (27.8, 21.5)), ((27.8, 21.5), (unten, weit))):
            h.aussen([p(a, y1, r1), p(b, y1, r1), p(b, y0, r0), p(a, y0, r0)], zu + (0, 1, 0), ziegel_ruhig, "schindel", schatten=0.7)
        h.aussen([p(a, unten, weit), p(b, unten, weit), p(b, unten - 2.4, weit), p(a, unten - 2.4, weit)], zu, balken_dunkel, "balken")
        h.aussen([p(a, unten - 2.4, weit), p(b, unten - 2.4, weit), p(b, unten - 2.4, r - 1), p(a, unten - 2.4, r - 1)], (0, -1, 0), balken_dunkel, "balken")


def tempel_a() -> Haus:
    """Romanischer Tempel als Zentralbau: quadratische Halle mit gedrungenem Turm, an drei Seiten halbrunde Anbauten mit
    Blendbögen, vorn ein gestuftes Rundbogenportal unter dem Zwölferkreis, davor zwei Feuerschalen"""
    h = Haus("tempel_a", 67)
    w = 56.0
    K = "kalkstein"
    halle = {r: Seite(h, r, w, balken_dunkel) for r in "nsow"}
    for r, seite in halle.items():
        seite.flaeche(-w, w, BODEN, 42, kalkwand, K)
        seite.kasten(-w - 1.6, w + 1.6, 35.5, 38, 0, 2.2, werkstein, K, ohne="")
        for s in np.linspace(-50, 50, 9):
            seite.kasten(s - 1.7, s + 1.7, 31.5, 35.5, 0, 2.6, werkstein, K, ohne="o")
        for v in (-1, 1):
            if r == "n":                                  # vorn nur flache Ecklisenen, damit die Front offen bleibt
                seite.kasten(v * 52.4 - 4.4, v * 52.4 + 4.4, BODEN, 35.5, 0, 2.2, kalkquader, K, ohne="uo")
            else:
                _strebe(seite, v * 50.2, 4.8, 2, 26, 13)
    _zeltring(h, 33.5, 54, 62.5, 41.5, w)
    for r, winkel in (("o", 90), ("w", 270), ("s", 180)):
        _konche(h, r, winkel, w, 36.0)
    vorn = halle["n"]
    for v in (-1, 1):
        _schlitz(vorn, v * 40.8, -20, 6, 3.0)

    # ---- Turm
    t = 34.0
    for r in "nsow":
        seite = Seite(h, r, t, balken_dunkel)
        seite.flaeche(-t, t, 52, 76, kalkquader, K)
        _arkade(seite, (-20.5, 0, 20.5), 6.6, -t - 2, t + 2, 52, 62, 71, 2.0, maler=kalkwand)
        bogen = [(0.5 + 0.5 * np.cos(a), (4.4 - 4.4 * np.sin(a)) / 9.4) for a in np.linspace(np.pi, 0, 8)]
        for m in (-20.5, 0, 20.5):                        # Schallöffnungen in den Nischen
            seite.flaeche(m - 4.4, m + 4.4, 57, 66.4, dunkel, G, aus=0.3, umriss=bogen + [(1, 1), (0, 1)])
        for s in (-30.8, -10.25, 10.25, 30.8):
            seite.kasten(s - 4.0, s + 4.0, 60.6, 62.4, 2.0, 3.2, werkstein, K, ohne="")
        seite.kasten(-t - 3.2, t + 3.2, 71, 73, 0, 3.2, werkstein, K, ohne="")
    _zeltring(h, 0.8, 90, 40.5, 75, t)
    _saeule(h, 0, 0, ((89, 2.0), (91, 1.2), (92, 2.4), (94, 3.2), (96, 2.4), (97.5, 0.3)), maler=gold, rampe="lampe")

    # ---- Vorhalle mit Portal
    tor, giebel = Seite(h, "n", 82, balken_dunkel), lambda s: 39 - 0.75 * abs(s)
    b = 32.0
    tor.flaeche(-b, b, BODEN, giebel(b), kalkquader, K)
    tor.flaeche(-b, b, giebel(b), 39, kalkquader, K, umriss=[(0.5, 0), (1, 1), (0, 1)])
    for v in (-1, 1):
        x = v * b
        h.aussen([(x, 15, -82), (x, 15, -w), (x, BODEN, -w), (x, BODEN, -82)], (v, 0, 0), kalkquader, K)
        h.quader((x, BODEN, -84.4), (x + v * 2.4, -50, -w), kalkquader, K, ohne="u")
        # Dach der Vorhalle
        for x0, x1 in ((0, 19), (19, 38)):
            q = lambda x, z, dy=0.0: (v * x, 42 - 0.75 * x + dy, z)
            h.aussen([q(x0, -w), q(x0, -88), q(x1, -88), q(x1, -w)], (v, 1, 0), ziegel_ruhig, "schindel", schatten=0.7)
            h.aussen([q(x0, -88, 0.6), q(x1, -88, 0.6), q(x1, -88, -3), q(x0, -88, -3)], (0, 0, -1), werkstein, K)
            h.aussen([q(x0, -88, -3), q(x1, -88, -3), q(x1, -82, -3), q(x0, -82, -3)], (0, -1, 0), werkstein, K)
        h.aussen([q(38, -88), q(38, -w), q(38, -w, -2.6), q(38, -88, -2.6)], (v, 0, 0), balken_dunkel, "balken")
        h.aussen([q(38, -88, -2.6), q(38, -w, -2.6), q(31, -w, 2.6 - 5.3), q(31, -88, 2.6 - 5.3)], (0, -1, 0), balken_dunkel, "balken")
        h.aussen([(0, 43.6, -88.4), (0, 43.6, -w), (v * 4, 40.4, -w), (v * 4, 40.4, -88.4)], (v * 0.4, 1, 0), firstziegel_grat, "schindel", schatten=0.3)
    kaempfer, schwelle = -10.0, -52.0
    hoch = kaempfer + 14 - schwelle
    bogen = [(0.5 + 0.5 * np.cos(a), (14 - 14 * np.sin(a)) / hoch) for a in np.linspace(np.pi, 0, 12)]
    tor.flaeche(-14, 14, schwelle, kaempfer + 14, tuer, "tuerbild", aus=0.4, umriss=bogen + [(1, 1), (0, 1)])
    _bogenring(tor, 0, kaempfer, 14, 17.4, 1.6, unten=schwelle, teile=11)
    _bogenring(tor, 0, kaempfer, 17.4, 21.4, 3.4, teile=11)
    _bogenring(tor, 0, kaempfer, 21.4, 26, 5.4, unten=schwelle, teile=11)
    for v in (-1, 1):
        x, _, z = tor.ort(v * 19.4, 0, 1.8)
        _saeule(h, x, z, ((schwelle, 2.8), (schwelle + 3, 2.8), (schwelle + 4, 1.8), (-17, 1.7), (-16, 2.0), (-12, 2.9)), nach=(0, -1))
        s0, s1 = sorted((v * 14, v * 26.8))
        tor.kasten(s0, s1, kaempfer - 2, kaempfer, 0, 6.2, werkstein, K, ohne="")
    rund = [(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 16, endpoint=False)]
    tor.flaeche(-6.6, 6.6, 20.6, 33.8 - 0.0, zwoelferkreis, "zeichen", aus=0.8, umriss=rund, schatten=0.3)
    _bogenring(tor, 0, 27.2, 6.4, 8.2, 1.8, teile=16, rund=2 * np.pi)
    # Stufen
    h.quader((-29, BODEN, -96), (29, -56, -82), werkstein, K, ohne="us")
    h.quader((-27, -56, -90.5), (27, schwelle, -82), werkstein, K, ohne="us")
    # Feuerschalen
    for v in (-1, 1):
        _saeule(h, v * 37, -92, ((BODEN, 5.4), (-56, 5.4), (-55, 3.2), (-32, 2.8), (-31, 3.4), (-29, 3.4)))
        _saeule(h, v * 37, -92, ((-29, 2.4), (-26, 5.4), (-22, 7.0), (-21, 7.0)), maler=eisen, rampe="eisen")
        _saeule(h, v * 37, -92, ((-22, 6.4), (-21.6, 6.3)), maler=eisen, rampe="eisen", deckel=True)
    return h


# ---- Taverne

balken_taupe = holz((44, 36, 29), (124, 106, 89), (70, 66, 44), 0.74, 0.05, 0.14)
rahmen_gruen = holz((46, 57, 46), (124, 140, 122), (60, 70, 50), 0.9, 0.03, 0.10)
GLAS_DUNKEL, GLAS_HELL = (6, 10, 16), (92, 118, 128)       # wie fensterglas


def _korn(f, rng):
    """Helligkeit eines zufälligen Ausschnitts der Sandsteinvorlage"""
    korn = helligkeit(foto("sandstein", 90))
    return np.clip(kacheln(korn, f.h, f.b, int(rng.integers(korn.shape[0])), int(rng.integers(korn.shape[1]))), -2.5, 2.0)


def rotstein(f, orte, rng):
    """Rötlicher Werkstein, Körnung aus der Fotovorlage"""
    farbe = einfaerben(0.62 + 0.12 * (rng.random() - 0.5) + 0.05 * _flecken(orte) + 0.075 * _korn(f, rng), (76, 44, 32), (204, 156, 128))
    return _kanten(_verwittert(farbe, orte), 10, 34, "oulr") if min(f.h, f.b) > 3 else farbe


def schuppen(f, orte, rng):
    """Weiß gestrichene, unten runde Holzschindeln"""
    x, y = orte[..., 0], orte[..., 1]
    reihe = np.floor(y / 5.2)
    u = (x / 5.2 + 0.5 * (reihe % 2)) % 1
    v = y / 5.2 - reihe
    farbe = einfaerben(0.84 + 0.06 * _flecken(orte), (92, 84, 66), (240, 236, 222))
    farbe[v < 0.34 * (np.abs(u - 0.5) * 2) ** 2 + 0.10] *= 0.78
    return farbe


def wirtstor(f, orte, rng):
    """Zweiflügeliges Tor mit Fensterchen, im Bogen ein Oberlicht"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b]
    farbe = einfaerben(0.55 + 0.10 * (rauschen((h, b), 14, 5) - 0.5), (40, 14, 8), (134, 66, 42))
    brett = b / 8
    for k in range(8):
        farbe[:, int(k * brett)] *= 0.55
    oben = int(b * 0.5)                                   # Höhe des Bogens
    mitte = (b - 1) / 2
    fern = np.hypot(x - mitte, y - oben)
    winkel = np.arctan2(oben - y, x - mitte)
    licht = (y < oben - 2) & (fern < b * 0.5 - 3)
    farbe[licht] = einfaerben(0.20 + 0.30 * (1 - y / oben), GLAS_DUNKEL, GLAS_HELL)[licht]
    glanz = licht & ((x + y) % (b * 0.45) < b * 0.06)
    farbe[glanz] = farbe[glanz] * 0.4 + np.array([128, 156, 160]) * 0.6
    speiche = licht & ((np.abs(np.sin(winkel * 3)) * fern / 3 < 1.1) | (np.abs(fern - b * 0.2) < 1.0))
    farbe[speiche] = (54, 22, 12)
    farbe[oben - 2:oben + 2] = (54, 22, 12)
    farbe[oben - 2] = (122, 62, 40)
    for s0, s1 in ((0.10, 0.42), (0.58, 0.90)):
        x0, x1, y0, y1 = int(b * s0), int(b * s1), oben + 8, oben + 26
        farbe[y0 - 2:y1 + 2, x0 - 2:x1 + 2] = (54, 22, 12)
        farbe[y0:y1, x0:x1] = einfaerben(np.linspace(0.46, 0.22, y1 - y0)[:, None] * np.ones((1, x1 - x0)), GLAS_DUNKEL, GLAS_HELL)
        farbe[y0:y1, (x0 + x1) // 2] = farbe[(y0 + y1) // 2, x0:x1] = (54, 22, 12)
        for k in (oben + 33, h - 9):
            farbe[k:k + 3, x0 - 3:x1 + 3] = (56, 64, 72)
            farbe[k, x0 - 3:x1 + 3] = (88, 96, 104)
    farbe[oben + 2:, b // 2 - 1:b // 2 + 1] = (24, 10, 6)
    farbe[oben + 38:oben + 42, b // 2 - 6:b // 2 - 3] = farbe[oben + 38:oben + 42, b // 2 + 3:b // 2 + 6] = (90, 98, 106)
    return farbe


def _krug(farbe, u, v, maske=None):
    """Schäumender Krug in ein Bild gemalt; u nach rechts, v nach unten, je -1 … 1"""
    griff = (np.abs(np.hypot((u - 0.42) / 0.40, (v - 0.10) / 0.42) - 0.82) < 0.20) & (u > 0.36)
    leib = (np.abs(u + 0.12) < 0.52) & (v > -0.36) & (v < 0.72)
    schaum = (np.hypot((u + 0.44) / 0.27, (v + 0.44) / 0.24) < 1) | (np.hypot((u + 0.10) / 0.32, (v + 0.56) / 0.30) < 1) | (np.hypot((u - 0.24) / 0.25, (v + 0.44) / 0.24) < 1)
    tropfen = (np.abs(u + 0.44) < 0.10) & (v > -0.40) & (v < 0.02)
    farbe[griff] = (200, 148, 40)
    farbe[leib] = einfaerben(0.80 - 0.55 * np.abs(u + 0.30), (112, 72, 12), (248, 224, 136))[leib]
    farbe[leib & (np.abs(np.abs(v - 0.18) - 0.34) < 0.055)] = (68, 76, 82)
    farbe[schaum | tropfen] = (255, 248, 224)
    farbe[schaum & (v > -0.36) & ~tropfen] = (200, 192, 168)
    return griff | leib | schaum | tropfen


def krugschild(f, orte, rng):
    """Fassboden mit großem Bierkrug"""
    y, x = np.mgrid[0:f.h, 0:f.b]
    u, v = (x + 0.5) / f.b * 2 - 1, (y + 0.5) / f.h * 2 - 1
    farbe = einfaerben(np.full((f.h, f.b), 0.34), (28, 16, 8), (204, 164, 112))
    farbe[np.floor((u + 1) * 3.5) % 2 == 0] *= 0.88
    r = np.hypot(u, v)
    farbe[r > 0.86] = (68, 76, 82)
    farbe[(r > 0.80) & (r <= 0.86)] = (28, 16, 8)
    _krug(farbe, u / 0.72, v / 0.72)
    return farbe


def ausleger(links):
    """Schmiedeeiserner Ausleger mit Kranz und Krug, ausgeschnitten; `links`: Wand am linken Bildrand"""
    def malen(f, orte, rng):
        y, x = np.mgrid[0:f.h, 0:f.b]
        u, v = (x + 0.5) / f.b, (y + 0.5) / f.h
        u = u if links else 1 - u
        bild = np.zeros((f.h, f.b, 4))
        strich = (v < 0.07) | (u < 0.06) | ((np.abs(np.hypot(u - 0.02, (v - 0.98) / 0.98) - 0.62) < 0.035) & (u < 0.62) & (v < 0.98))
        for mu, mv, r in ((0.16, 0.22, 0.10), (0.13, 0.60, 0.08)):
            strich |= np.abs(np.hypot(u - mu, v - mv) - r) < 0.028
        strich |= (np.abs(u - 0.70) < 0.02) & (v < 0.30)
        bild[strich] = (34, 40, 46, 1)
        bild[(v < 0.03) & strich] = (82, 92, 100, 1)
        a, b = (u - 0.70) / 0.29, (v - 0.62) / 0.36
        r = np.hypot(a, b)
        kranz = np.abs(r - 0.84) < 0.16
        w = np.floor(np.arctan2(b, a) * 14 / np.pi)
        bild[kranz] = (32, 50, 14, 1)
        bild[kranz & (w % 2 == 0)] = (62, 92, 26, 1)
        bild[kranz & (w % 4 == 0) & (r > 0.84)] = (106, 140, 52, 1)
        innen = np.zeros((f.h, f.b, 3))
        krug = _krug(innen, a / 0.60 * (1 if links else -1), b / 0.60)
        bild[krug, :3], bild[krug, 3] = innen[krug], 1
        return bild
    return malen


def _wirtsfenster(seite: Seite, m, halb, y0, y1, scheiben=(2, 3), blumenkasten=False):
    """Fenster im grünen Rahmen, auf Wunsch mit Blumenkasten"""
    R = "gruenrahmen"
    halb, y0, y1, scheiben = fenstermass(m, halb, y0, y1)
    seite.flaeche(m - halb, m + halb, y0, y1, fensterglas(*scheiben), "glasbild", aus=0.4)
    for s in (m - halb - 1.5, m + halb + 1.5):
        seite.balken(s, y0 - 1, s, y1 + 1, dick=3.2, tief=2.6, maler=rahmen_gruen, rampe=R)
    seite.kasten(m - halb - 4.4, m + halb + 4.4, y1, y1 + 3.4, 0, 3.8, rahmen_gruen, R)
    seite.kasten(m - halb - 4.4, m + halb + 4.4, y0 - 3, y0, 0, 3.8, rahmen_gruen, R)
    if blumenkasten:
        seite.kasten(m - halb - 2.6, m + halb + 2.6, y0 - 8, y0 - 1.6, 1.0, 8.4, balken_taupe, "taupe", ohne="o")
        seite.flaeche(m - halb - 5, m + halb + 5, y0 - 12, y0 + 6, blumen, "blumen", aus=9.0, schnitt=True, schatten=0.2)


def taverne_a() -> Haus:
    """Gasthaus mit einem Geschoss: großer Sandsteinbogen, graubraunes Fachwerk, weiß geschindelter Quergiebel mit Krugschild,
    Ausleger, Fenster im grünen Rahmen; vor der Tür Fässer, Tisch und Bank"""
    h = Haus("taverne_a", 71)
    w, T = balken_taupe, "taupe"
    first, neigung, tiefe = 86.0, 0.78, 5.0
    _dachteil(h, first, neigung, tiefe, (83, 83), -89, 89, True, 2.4, maler=ziegel_ruhig, holz=w, rampe=T)
    vorn, hinten, ost, west = Seite(h, "n", 66, w), Seite(h, "s", 76, w), Seite(h, "o", 80, w), Seite(h, "w", 80, w)
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=T, **mehr)
    unter = lambda d: first - 3 - neigung * d

    for seite, s0, s1 in ((vorn, -80, 80), (hinten, -80, 80), (ost, -76, 66), (west, -66, 76)):
        seite.flaeche(s0, s1, -48, 25, kalkputz, "putz")
        seite.kasten(s0 - 1, s1 + 1, BODEN, -48, 0, 2.2, sandstein, "sandstein", ohne="u")
        b(seite, s0, -45.5, s1, -45.5, dick=5, tief=2.0)
        b(seite, s0, 18.5, s1, 18.5, dick=6, tief=2.2)

    # ---- Vorderseite: links das Tor, rechts drei Fenster
    fenster = (12, 40, 67)
    for s in (-77, -14, 26, 53.5, 77.4):
        b(vorn, s, -43, s, 15.5, dick=5.2, tief=2.4)
    b(vorn, -11.4, -23, 77, -23, dick=4.4, tief=1.8)
    for s in fenster:
        _wirtsfenster(vorn, s, 7.6, -17, 8, blumenkasten=True)
    for x0, y0, x1, y1 in ((-10, -42, 3, -25.5), (29, -42, 38, -25.5), (65, -25.5, 74, -42)):
        b(vorn, x0, y0, x1, y1, dick=4.2, tief=1.5)
    m, halb = -45.0, 19.0
    _bogentuer(h, vorn, m - halb, m + halb, -56, -19, dick=7.0, blatt=(wirtstor, "wirtstor"), stein=(rotstein, "sandstein"))
    vorn.kasten(m - 3.4, m + 3.4, -1.4, 9, 0, 5.0, rotstein, "sandstein", ohne="")
    vorn.kasten(m - 28, m + 28, BODEN, -56, 0, 13, rotstein, "sandstein", ohne="u")

    # ---- Quergiebel mit Schindeln und Krugschild
    mitte, spitze, steil, halbe = 8.0, 69.0, 0.95, 45.0
    giebel = Seite(h, "n", 70, w)
    g = lambda s: spitze - 3 - steil * abs(s)
    breite = (spitze - 3 - 25) / steil
    giebel.flaeche(mitte - breite, mitte + breite, 25, spitze - 3, schuppen, "putz", umriss=[(0.5, 0), (1, 1), (0, 1)])
    o = lambda s, y, z: (-(mitte + s), y, z)
    for v in (-1, 1):
        y1 = spitze - steil * halbe
        h.aussen([o(0, spitze, -77), o(0, spitze, -6), o(v * halbe, y1, -58), o(v * halbe, y1, -77)], (-v, 1, 0), ziegel_ruhig, "schindel", schatten=0.7)
        h.aussen([o(0, spitze + 0.6, -77), o(v * halbe, y1 + 0.6, -77), o(v * halbe, y1 - 4.4, -77), o(0, spitze - 4.4, -77)], (0, 0, -1), rahmen, "rahmen")
        h.aussen([o(0, spitze - 3.2, -77), o(v * halbe, y1 - 3.2, -77), o(v * halbe, y1 - 3.2, -70), o(0, spitze - 3.2, -70)], (0, -1, 0), rahmen, "rahmen")
        h.aussen([o(0, spitze + 1.8, -77.4), o(0, spitze + 1.8, -10), o(v * 4, spitze - 2.2, -10), o(v * 4, spitze - 2.2, -77.4)], (-v * 0.4, 1, 0), firstziegel_grat, "schindel", schatten=0.3)
    rund = [(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 16, endpoint=False)]
    r, y = 12.5, 43.0
    giebel.flaeche(mitte - r, mitte + r, y - r, y + r, krugschild, "krug", aus=2.6, umriss=rund, schatten=0.2)
    for a0, a1 in zip(np.linspace(0, 2 * np.pi, 17), np.linspace(0, 2 * np.pi, 17)[1:]):
        p = lambda a, aus: giebel.ort(mitte + r * np.cos(a), y + r * np.sin(a), aus)
        am = (a0 + a1) / 2
        h.aussen([p(a0, 0), p(a1, 0), p(a1, 2.6), p(a0, 2.6)], (-np.cos(am), np.sin(am), 0), eisen, "eisen")

    # ---- Ausleger neben dem Tor und Laterne
    s = -13.5
    ecken = [vorn.ort(s, 15, 2.4), vorn.ort(s, 15, 35), vorn.ort(s, -17, 35), vorn.ort(s, -17, 2.4)]
    for zu, reihe, links in ((1, (0, 1, 2, 3), True), (-1, (1, 0, 3, 2), False)):
        h.aussen([(ecken[k][0] + 0.3 * zu, *ecken[k][1:]) for k in reihe], (zu, 0, 0), ausleger(links), "krug", schnitt=True, schatten=0)
    vorn.kasten(-75.4, -74.2, 3, 4.2, 0, 8, eisen, "eisen")
    vorn.kasten(-77.2, -72.4, -7, 3, 3.6, 8.4, laterne, "lampe", ohne="ou")
    vorn.kasten(-77.8, -71.8, 2.4, 3.6, 3.0, 9.0, eisen, "eisen", ohne="")

    # ---- Seiten und Rückwand
    for seite, s0, s1, sm in ((ost, -76, 66, -5), (west, -66, 76, 5)):
        seite.flaeche(sm - 77.5, sm + 77.5, unter(77.5), first - 3, kalkputz, "putz", umriss=[(0.5, 0), (1, 1), (0, 1)])
        b(seite, s0, -20, s1, -20, dick=4.4, tief=1.6)
        for s in np.linspace(s0 + 3, s1 - 3, 5):
            b(seite, s, -43, s, 15.5, dick=5.2, tief=2.0)
        b(seite, sm - 42, 47, sm + 42, 47, dick=4.6, tief=1.8)
        for v in (-26, 0, 26):
            b(seite, sm + v, 21.5, sm + v, unter(abs(v)) - 2, dick=5, tief=2.0)
        for s in (sm - 17, sm + 17):
            _wirtsfenster(seite, s, 7.6, -14, 9)
        for x0, y0, x1, y1 in ((s0 + 6, -42, s0 + 33, -22.5), (s1 - 33, -22.5, s1 - 6, -42)):
            b(seite, x0, y0, x1, y1, dick=4.2, tief=1.4)
        _wirtsfenster(seite, sm + 13, 7.5, 25.6, 40.2, scheiben=(2, 2))
    b(hinten, -80, -20, 80, -20, dick=4.4, tief=1.6)
    for s in (-77, -40, 0, 40, 77):
        b(hinten, s, -43, s, 15.5, dick=5.2, tief=2.0)
    for s in (-20, 58):
        _wirtsfenster(hinten, s, 7.6, -14, 9)
    for x0, y0, x1, y1 in ((-74, -42, -43, -22.5), (-74, -17.5, -43, 15), (3, -22.5, 37, -42)):
        b(hinten, x0, y0, x1, y1, dick=4.2, tief=1.4)

    # ---- Fässer, Tisch und Bank
    _fass(h, 8.5, -80, 9.5, 27)
    _fass(h, -9.5, -83, 8.0, 21)
    vorn.kasten(28, 70, -33.4, -31, 21, 34, balken, "balken", ohne="")
    vorn.kasten(28, 70, -43.4, -41.2, 7, 14.5, balken, "balken", ohne="")
    for s in (33, 65):
        vorn.kasten(s - 1.6, s + 1.6, BODEN, -33.4, 24, 31, balken, "balken", ohne="ou")
        vorn.kasten(s - 1.6, s + 1.6, BODEN, -43.4, 8, 13.5, balken, "balken", ohne="ou")
    for s, aus in ((38, 28), (47, 25.5), (59, 29)):
        x, _, z = vorn.ort(s, 0, aus)
        _saeule(h, x, z, ((-31, 2.1), (-26, 2.0)), maler=gold, rampe="lampe", seiten=6)
        _saeule(h, x, z, ((-26, 2.3), (-24.4, 1.9), (-24, 0.2)), maler=rahmen, rampe="rahmen", seiten=6)
        vorn.kasten(s + 1.8, s + 3.4, -30, -27, aus - 0.5, aus + 0.5, gold, "lampe", ohne="l")

    # Schornstein
    h.quader((34, 62, 18), (50, 100, 32), bruchstein, "stein", ohne="tu")
    h.quader((32.4, 100, 16.4), (51.6, 103.4, 33.6), rotstein, "sandstein")
    return h


# ---- Herberge

balken_rot = holz((52, 24, 16), (150, 80, 56), (72, 48, 30), 0.86, 0.05, 0.14)
RB = "rotbraun"


def mauerfoto(name, breite, mittel, kontrast=0.8, laengs=None):
    """Mauerwerk aus einer Fotovorlage (`breite` Einheiten für das ganze Bild), auf die Farbe `mittel` gebracht; nach dem
    Weltort, damit es über Teilflächen läuft. `laengs`: eigene Richtung entlang der Mauer (runde Mauern)"""
    def malen(f, orte, rng):
        bild = foto(name, breite)
        n = f.normale
        flach = np.hypot(n[0], n[2])
        if laengs:
            u = laengs(orte)
        else:
            u = orte @ np.array([-n[2], 0, n[0]]) / flach + 31 * round(n[0]) + 57 * round(n[2]) if flach > 0.3 else orte[..., 0]
        v = -orte[..., 1] if flach > 0.3 else orte[..., 2]
        seite = bild.shape[0]
        stein = bild[np.floor(v * DICHTE).astype(int) % seite, np.floor(u * DICHTE).astype(int) % seite]
        farbe = np.array(mittel, float) + (stein - bild.mean((0, 1))) * kontrast
        farbe *= (1 + 0.05 * _flecken(orte))[..., None]
        nass = np.clip((-44 - orte[..., 1] + 5 * _flecken(orte * 2.2)) / 24, 0, 1)[..., None] * 0.35
        return farbe * (1 - nass) + np.array([62, 62, 44]) * nass
    return malen


feldstein = mauerfoto("bruchstein_grau", 118, (106, 98, 85), 0.68)


def laden_rot(f, orte, rng):
    """Roter Klappladen mit Querlatten"""
    farbe = einfaerben(0.62 + 0.10 * (rauschen((f.h, f.b), 10, int(rng.integers(1 << 30))) - 0.5), (52, 24, 16), (166, 88, 62))
    if min(f.h, f.b) > 5:
        farbe[np.arange(f.h) % 6 == 0] *= 0.68
        farbe[[0, -1]] = farbe[:, [0, -1]] = (74, 34, 24)
    return farbe


def bettschild(f, orte, rng):
    """Schild der Herberge: gemachtes Bett unter Mond und Sternen"""
    h, b = f.h, f.b
    if min(h, b) < 8:
        return einfaerben(np.full((h, b), 0.5), (52, 24, 16), (150, 80, 56))
    y, x = np.mgrid[0:h, 0:b]
    u, v = (x + 0.5) / b, (y + 0.5) / h
    farbe = einfaerben(0.15 + 0.75 * v, (16, 22, 34), (70, 82, 98))
    mond = (np.hypot((u - 0.70) * b / h, v - 0.28) < 0.17) & (np.hypot((u - 0.70) * b / h - 0.085, v - 0.24) > 0.145)
    farbe[mond] = (248, 224, 136)
    for su, sv in ((0.18, 0.18), (0.36, 0.30), (0.50, 0.15), (0.88, 0.48), (0.14, 0.40)):
        sy, sx = int(sv * h), int(su * b)
        farbe[sy, sx - 1:sx + 2] = farbe[sy - 1:sy + 2, sx] = (232, 188, 72)
    kiste = lambda u0, u1, v0, v1: (u >= u0) & (u < u1) & (v >= v0) & (v < v1)
    farbe[kiste(0.12, 0.18, 0.46, 0.90) | kiste(0.84, 0.90, 0.60, 0.90) | kiste(0.12, 0.90, 0.77, 0.84)] = (150, 84, 60)
    farbe[kiste(0.18, 0.84, 0.68, 0.77)] = (228, 224, 212)
    farbe[kiste(0.38, 0.84, 0.59, 0.77)] = (138, 48, 36)
    farbe[kiste(0.38, 0.84, 0.59, 0.625)] = (164, 74, 56)
    farbe[kiste(0.38, 0.45, 0.59, 0.77)] = (252, 248, 236)
    farbe[(np.hypot((u - 0.275) / 0.095, (v - 0.635) / 0.075) < 1)] = (252, 248, 236)
    for k, ton in ((0, (112, 72, 12)), (1, (232, 188, 72)), (2, (160, 108, 24))):
        farbe[[k, h - 1 - k], k:b - k] = ton
        farbe[k:h - k, [k, b - 1 - k]] = ton
    return farbe


def karo(f, orte, rng):
    """Rot-weiß karierter Bettbezug"""
    x, y, z = np.moveaxis(orte, -1, 0)
    a, b = np.floor(x / 3.0) % 2 == 0, np.floor((y - z) / 3.0) % 2 == 0
    farbe = np.where((a & b)[..., None], (138, 48, 36), np.where((a | b)[..., None], (184, 120, 104), (226, 218, 198))).astype(float)
    return farbe


def rosette(f, orte, rng):
    """Geschnitzte und bemalte Blüte"""
    y, x = np.mgrid[0:f.h, 0:f.b]
    u, v = (x + 0.5) / f.b * 2 - 1, (y + 0.5) / f.h * 2 - 1
    r, w = np.hypot(u, v), np.arctan2(v, u)
    farbe = np.tile(np.array([74.0, 34, 24]), (f.h, f.b, 1))
    farbe[r < 0.62 + 0.20 * np.cos(6 * w)] = (164, 74, 56)
    farbe[r < 0.26] = (200, 148, 40)
    return farbe


def wasser(f, orte, rng):
    return einfaerben(0.35 + 0.4 * rauschen((f.h, f.b), 9, int(rng.integers(1 << 30))), (14, 20, 32), (84, 96, 110))


def _gastfenster(seite: Seite, m, halb, y0, y1, laeden=0.0, stein=False, scheiben=(2, 3)):
    """Fenster im Holzrahmen oder mit Einfassung aus rotem Stein, auf Wunsch mit roten Läden"""
    maler, rampe = (rotstein, "sandstein") if stein else (balken_rot, RB)
    seite.laeden = (laden_rot, RB)
    halb, y0, y1, scheiben = fenstermass(m, halb, y0, y1)
    seite.flaeche(m - halb, m + halb, y0, y1, fensterglas(*scheiben), "glasbild", aus=0.4)
    dick = 3.6 if stein else 3.0
    for s in (m - halb - dick / 2, m + halb + dick / 2):
        seite.balken(s, y0, s, y1, dick=dick, tief=2.0, maler=maler, rampe=rampe)
    seite.kasten(m - halb - dick - 0.8, m + halb + dick + 0.8, y1, y1 + 3.8, 0, 2.8, maler, rampe)
    seite.kasten(m - halb - dick - 1.4, m + halb + dick + 1.4, y0 - 2.8, y0, 0, 3.8, maler, rampe)
    if laeden:
        for v in (-1, 1):
            seite._laden(m + v * (halb + dick + 0.4), y0, y1, v * laeden)


def herberge_a() -> Haus:
    """Herberge: Erdgeschoss aus Feldstein, darüber rötliches Fachwerk unter einem Krüppelwalmdach; großes Schild mit Bett und
    Mond, Fenster mit roten Läden, Federbett auf dem Fensterbrett, Pferdetränke mit Anbindebalken"""
    h = Haus("herberge_a", 83)
    w = balken_rot
    first, neigung = 140.0, 0.79
    _walmdach(h, first, neigung, 112.0, ziegel_ruhig, w)
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=RB, **mehr)
    unter = lambda s: first - 3 - neigung * abs(s)
    eg, og = {r: Seite(h, r, 78, w) for r in "nsow"}, {r: Seite(h, r, 82, w) for r in "nsow"}

    for r in "nsow":
        unten, oben = eg[r], og[r]
        unten.flaeche(-78, 78, BODEN, 12, feldstein, "feldstein")
        unten.kasten(-82, 82, 10.5, 14, 0, 4.0, w, RB, ohne="olrv")
        for s in np.linspace(-72, 72, 8):
            unten.kasten(s - 2.6, s + 2.6, 5.8, 10.5, 0, 5.0, w, RB, ohne="o")
        oben.flaeche(-82, 82, 12, 74, kalkwand, "kalkstein")
        b(oben, -82, 14, 82, 14, dick=7, tief=2.4)
        b(oben, -82, 69.5, 82, 69.5, dick=6, tief=2.4)
        b(oben, -76, 34, 76, 34, dick=4.6, tief=1.8)
        for s in (-78.6, 78.6):
            b(oben, s, 17.5, s, 66.5, dick=6.4, tief=2.8)

    # ---- Vorderseite unten: Tür rechts wie im Original, zwei Fenster mit Läden
    vorn = eg["n"]
    _bogentuer(h, vorn, 29, 57, -56, -14, dick=5.6, stein=(rotstein, "sandstein"))
    vorn.kasten(24, 62, BODEN, -56, 0, 13, rotstein, "sandstein", ohne="u")
    for s in (-51, -9):
        _gastfenster(vorn, s, 7.5, -24, -2, laeden=7.5, stein=True)
    vorn.kasten(68.4, 69.6, -3, -1.8, 0, 8, eisen, "eisen")
    vorn.kasten(66.6, 71.4, -13, -3, 3.6, 8.4, laterne, "lampe", ohne="ou")
    vorn.kasten(66.0, 72.0, -3.6, -2.4, 3.0, 9.0, eisen, "eisen", ohne="")

    # ---- Vorderseite oben: großes Schild zwischen zwei Fenstern
    vorn = og["n"]
    for s in (-66, -20, 20, 66):
        b(vorn, s, 17.5, s, 66.5, dick=5.4, tief=2.4)
    for s in (-43, 43):
        _gastfenster(vorn, s, 9.0, 39.5, 62, laeden=8.0)
    for x0, y0, x1, y1 in ((-62, 18, -24, 31.5), (-62, 31.5, -24, 18), (24, 18, 62, 31.5), (24, 31.5, 62, 18)):
        b(vorn, x0, y0, x1, y1, dick=4.0, tief=1.5 if y0 < y1 else 1.6)
    rund = [(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 12, endpoint=False)]
    vorn.flaeche(-48.4, -37.6, 19.4, 30.2, rosette, "nachtschild", aus=2.0, umriss=rund, schatten=0.2)
    for v in (-1, 1):
        x0, x1 = sorted((v * 69, v * 75.5))
        b(vorn, *((x0, 37, x1, 65) if v > 0 else (x0, 65, x1, 37)), dick=3.8, tief=1.5)
    for s in (-10, 10):                                   # Bänder, an denen das Schild sitzt
        vorn.kasten(s - 0.9, s + 0.9, 55, 66, 2.0, 4.6, eisen, "eisen")
    vorn.kasten(-19, 19, 24, 57, 2.4, 5.4, w, RB, ohne="", vorn=(bettschild, "nachtschild"))
    vorn.kasten(-20.5, 20.5, 57, 59.4, 2.0, 7.4, w, RB, ohne="")
    # Federbett zum Lüften
    vorn.kasten(35.5, 50.5, 23.5, 41.4, 3.4, 7.0, karo, "nachtschild", ohne="")

    # ---- Giebel mit Schlafkammer
    for r in "ns":
        seite = Seite(h, r, 82, w)
        halbe, oben = (first - 3 - 72) / neigung, 25.5
        seite.flaeche(-halbe, halbe, 72, 117, kalkwand, "kalkstein", umriss=[(0.5 - oben / 2 / halbe, 0), (0.5 + oben / 2 / halbe, 0), (1, 1), (0, 1)])
        b(seite, -42, 99, 42, 99, dick=4.8, tief=2.0)
        for s in (-13, 13):
            b(seite, s, 72.5, s, 96.6, dick=4.8, tief=2.2)
        for v in (-1, 1):
            b(seite, v * 34, 72.5, v * 34, 96.6, dick=4.8, tief=2.0)
            x0, x1 = sorted((v * 38, v * 54))
            b(seite, *((x0, 91, x1, 73) if v > 0 else (x0, 73, x1, 91)), dick=4.0, tief=1.5)
        _gastfenster(seite, 0, 7.0, 77.5, 92.5, scheiben=(2, 2))

    # ---- Seiten und Rückwand
    for r in "ows":
        unten, oben = eg[r], og[r]
        for s in (-40, 40) if r != "s" else (-46,):
            _gastfenster(unten, s, 7.5, -24, -2, stein=True)
        for s in (-52, -16, 16, 52):
            b(oben, s, 17.5, s, 66.5, dick=5.4, tief=2.2)
        for s in (-34, 34):
            _gastfenster(oben, s, 8.4, 39.5, 61)
        for x0, y0, x1, y1 in ((-49, 18, -19, 31.5), (19, 31.5, 49, 18), (-75, 18, -56, 31.5), (56, 31.5, 75, 18), (-75, 37, -56, 66), (56, 66, 75, 37)):
            b(oben, x0, y0, x1, y1, dick=4.0, tief=1.5)

    # ---- Ausleger mit kleinem Schild für alle, die die Straße entlangkommen
    vorn = eg["n"]
    vorn.kasten(13.3, 14.7, 1.0, 2.6, 0, 24.5, eisen, "eisen", ohne="")
    for aus in (7.0, 20.5):
        vorn.kasten(13.5, 14.5, -2.2, 1.0, aus, aus + 1.2, eisen, "eisen", ohne="ou")
    vorn.kasten(13.0, 15.0, -19, -2, 4.0, 24.0, bettschild, "nachtschild", ohne="")

    # ---- Tränke und Anbindebalken
    vorn.kasten(-68, -36, BODEN, -45, 9, 21, kalkquader, "feldstein", ohne="uo")
    vorn.flaeche(-68, -36, -45, -44.9, kalkquader, "feldstein", aus=9)
    x0, x1 = 36, 68
    h.aussen([(x0, -46.5, -98), (x1, -46.5, -98), (x1, -46.5, -88), (x0, -46.5, -88)], (0, 1, 0), wasser, "nachtschild", schatten=0.2)
    for s0, s1, a0, a1 in ((-68, -36, 19, 21), (-68, -36, 9, 11), (-68, -66, 11, 19), (-38, -36, 11, 19)):
        vorn.kasten(s0, s1, -47, -44.8, a0, a1, kalkquader, "feldstein", ohne="u")
    for s in (-28, 6):
        vorn.kasten(s - 1.8, s + 1.8, BODEN, -31, 17.5, 21, w, RB, ohne="u")
    vorn.kasten(-32, 10, -37.5, -34.5, 18, 20.6, w, RB, ohne="")

    # Schornstein
    h.quader((-34, 100, 20), (-18, 152, 34), feldstein, "feldstein", ohne="tu")
    h.quader((-35.6, 152, 18.4), (-16.4, 155.4, 35.6), rotstein, "sandstein")
    return h


# ---- Krämer

ROT = (rotstein, "sandstein")


def grobputz(f, orte, rng):
    """Alter sandfarbener Putz mit weichen Flecken; an wenigen Stellen schaut das Mauerwerk heraus (alles nach dem Weltort)"""
    farbe = einfaerben(0.74 + 0.045 * _flecken(orte) + 0.02 * _flecken(orte * 2.7 + 9), (74, 62, 44), (212, 196, 160))
    blank = _flecken(orte * 1.6 + (17, 5, 31)) + 0.10 * _flecken(orte * 7.0)
    offen = blank > 0.90
    if offen.any():
        farbe[offen] = (feldstein(f, orte, rng) * 0.7 + np.array([150, 130, 98]) * 0.3)[offen]
    farbe[(blank > 0.87) & ~offen] *= 0.85
    return _verwittert(farbe, orte)


def ziegel_hell(f, orte, rng):
    """Ruhiges Dach in hellerem Rot"""
    farbe = ziegel(f, orte, rng, (74, 36, 24), (150, 86, 56), (128, 86, 56), 0.82, True)
    return farbe * 0.5 + np.array([116, 64, 42]) * (1 + 0.12 * _flecken(orte))[..., None] * 0.5


def zahnband(f, orte, rng):
    """Ziegelband mit schräg gestellten Steinen"""
    farbe = einfaerben(np.full((f.h, f.b), 0.62), (76, 44, 32), (204, 156, 128))
    if f.b > 12 and f.h > 5:
        farbe[2:-2, np.arange(f.b) % 7 < 3] = (74, 46, 34)
        farbe[:2] = (176, 122, 98)
    return farbe


def _bild(farbe, x0, y0, muster, toene):
    """Kleines Pixelbild aus Zeichen; Punkt = durchsichtig"""
    for j, zeile in enumerate(muster):
        for i, z in enumerate(zeile):
            if z != "." and 0 <= y0 + j < farbe.shape[0] and 0 <= x0 + i < farbe.shape[1]:
                farbe[y0 + j, x0 + i] = toene[z]


WARENTOENE = {"b": (76, 48, 24), "h": (128, 88, 50), "t": (184, 138, 88), "s": (204, 164, 112), "g": (68, 76, 82), "w": (236, 228, 208), "e": (180, 176, 164),
    "r": (168, 56, 40), "R": (200, 88, 64), "l": (62, 92, 26), "L": (106, 140, 52), "o": (232, 188, 72), "O": (248, 224, 136), "B": (52, 72, 92), "a": (90, 98, 106), "d": (28, 16, 8)}
# Eigene Zeichnungen für das Warenschild
WAREN = {
    "hammer": (".aaaaaaaa...", "aaaaaaaaaaa.", "ggaaaaaagg..", ".gg.hs.g....", "....hs......", "....hs......", "....hs......", "....hs......", "....hs......", "....hs......", "....hs......", "....hb......", "....bb......"),
    "apfel": (".....b.LL...", ".....bLLl...", "..RRrbrRR...", ".RRRrrrrRr..", "RwRRrrrrrrr.", "RwRrrrrrrrr.", "RRRrrrrrrrr.", "RRrrrrrrrrr.", ".Rrrrrrrrr..", ".rrrrrrrrr..", "..rrrrrrr...", "...rr.rr....", "............"),
    "krug": ("..eeeeee....", "..wBBBBe....", "...wee......", "..wweee.aa..", ".wwweeeea.a.", ".wBwBeBea.a.", "wwwweeeea.a.", "wwwweeeea.a.", "wBwBeBeea...", "wwwweeee....", ".wwweeee....", "..wweee.....", "..eeeee....."),
    "brot": ("............", "............", "....tttt....", "..ttsssstt..", ".tsswsswsst.", "tssswsswssst", "tsswsswsssst", "tsswsswssssh", "ttsssssssshh", ".httssssthh.", "..hhhhhhhh..", "............", "............"),
    "stiefel": ("..tttttt....", "..ssttth....", "...stth.....", "...stth.....", "...stth.....", "...stth.....", "...stth.....", "...sttth....", "..sstttttt..", "..stttttttt.", "..ttttttttth", "..dddddddddd", "..dd........"),
}


def warenschild(f, orte, rng):
    """Schild des Krämers: Hammer, Brot, Krug, Apfel, Stiefel"""
    h, b = f.h, f.b
    farbe = einfaerben(np.full((h, b), 0.42), (52, 24, 16), (150, 80, 56))
    if min(h, b) < 16 or b < 90:
        return farbe
    for y in range(0, h, 8):
        farbe[y] *= 0.8
    for k, ton in ((0, (112, 72, 12)), (1, (200, 148, 40))):
        farbe[[k, h - 1 - k], k:b - k] = ton
        farbe[k:h - k, [k, b - 1 - k]] = ton
    for k, name in enumerate(("hammer", "brot", "krug", "apfel", "stiefel")):
        gross = ["".join(z * 2 for z in zeile) for zeile in WAREN[name] for _ in (0, 1)]
        _bild(farbe, int((k + 0.5) * (b - 6) / 5 + 3 - 12), (h - 26) // 2, gross, WARENTOENE)
    return farbe


def waagschild(f, orte, rng):
    """Kleines Schild mit goldener Krämerwaage"""
    h, b = f.h, f.b
    farbe = einfaerben(np.full((h, b), 0.36), (52, 24, 16), (150, 80, 56))
    if min(h, b) < 8:
        return farbe
    y, x = np.mgrid[0:h, 0:b]
    u, v = (x + 0.5) / b * 2 - 1, (y + 0.5) / h * 2 - 1
    waage = (np.abs(u) < 0.06) & (v > -0.70) & (v < 0.62) | (np.abs(v + 0.52) < 0.06) & (np.abs(u) < 0.66) | (v > 0.58) & (v < 0.72) & (np.abs(u) < 0.32)
    for m in (-0.58, 0.58):
        waage |= (np.abs(np.abs(u - m) - (v + 0.52) * 0.32) < 0.045) & (v > -0.52) & (v < 0.14)
        waage |= (np.hypot((u - m) / 0.26, (v - 0.12) / 0.20) < 1) & (v > 0.12)
    farbe[waage] = (232, 188, 72)
    farbe[[0, -1]] = farbe[:, [0, -1]] = (160, 108, 24)
    return farbe


def auslage(f, orte, rng):
    """Blick in den Laden: erleuchtete Regale mit Waren"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b]
    farbe = einfaerben(0.85 - 0.8 * np.hypot((x / b - 0.5) * 0.9, y / h - 0.55), (36, 20, 10), (190, 124, 58))
    zug = np.random.default_rng(5)
    toene = [(168, 56, 40), (62, 92, 26), (52, 72, 92), (180, 176, 164), (184, 138, 88), (200, 148, 40), (128, 88, 50)]
    for boden in (int(h * 0.42), int(h * 0.68), h - 1):
        links = 5
        while links < b - 8:
            breit, hoch, art = int(zug.integers(6, 10)), int(zug.integers(8, 14)), int(zug.integers(4))
            ton = np.array(toene[int(zug.integers(len(toene)))], float)
            oben = boden - hoch
            if art == 0:                                  # Flasche
                farbe[oben + 5:boden, links:links + 5], farbe[oben:oben + 5, links + 2:links + 3] = ton, ton * 0.8
                farbe[oben + 5:boden, links + 1] = ton * 0.6 + 100
                breit = 5
            elif art == 1:                                # Topf mit Tuch
                farbe[oben + 3:boden, links:links + breit] = (150, 92, 60)
                farbe[oben + 3:boden, links + 1:links + 3] = (188, 128, 92)
                farbe[oben:oben + 3, links:links + breit] = ton
            elif art == 2:                                # Brotlaibe
                farbe[boden - 6:boden, links:links + breit] = (184, 138, 88)
                farbe[boden - 6, links + 1:links + breit - 1] = (220, 180, 128)
            else:                                         # Kiste
                farbe[oben + 2:boden, links:links + breit] = ton * 0.85
                farbe[oben + 2, links:links + breit] = ton * 0.6 + 80
            links += breit + int(zug.integers(1, 4))
        farbe[boden:boden + 3] = (92, 56, 28)
        farbe[boden:boden + 1] = (150, 104, 58)
    farbe[:3] *= 0.4
    farbe[:, :3] *= 0.45
    farbe[:, -3:] *= 0.45
    return farbe


def aepfel(f, orte, rng):
    """Kiste voller Äpfel von oben"""
    farbe = np.tile(np.array([60.0, 34, 18]), (f.h, f.b, 1))
    for y in range(0, f.h - 3, 4):
        for x in range((y // 4 % 2) * 2, f.b - 3, 5):
            ton = np.array((168, 56, 40) if rng.random() < 0.7 else (106, 140, 52), float)
            farbe[y:y + 4, x:x + 4] = ton
            farbe[y:y + 2, x + 1:x + 3] = ton * 0.8 + 50
    return farbe


def sack(f, orte, rng):
    return _kanten(einfaerben(0.62 + 0.2 * (rauschen((f.h, f.b), 8, int(rng.integers(1 << 30))) - 0.5), (76, 48, 24), (214, 184, 136)), 6, 18)


def _kuppelfenster(seite: Seite, m, y0, kaempfer, r=5.0):
    """Zwei Rundbogenfenster mit Säulchen dazwischen unter einem gemeinsamen Entlastungsbogen"""
    gross = 2 * r + 4.0
    k0 = kaempfer - 1.0
    hoch = k0 + gross - y0
    bogen = [(0.5 + 0.5 * np.cos(a), (gross - gross * np.sin(a)) / hoch) for a in np.linspace(np.pi, 0, 10)]
    seite.flaeche(m - gross, m + gross, y0, k0 + gross, rotstein, "sandstein", aus=0.3, umriss=bogen + [(1, 1), (0, 1)])
    _bogenring(seite, m, k0, gross, gross + 3.6, 2.2, unten=y0, teile=9, stein=ROT)
    klein = [(0.5 + 0.5 * np.cos(a), (r - r * np.sin(a)) / (kaempfer + r - y0)) for a in np.linspace(np.pi, 0, 8)]
    for v in (-1, 1):
        s = m + v * (r + 1.6)
        seite.flaeche(s - r, s + r, y0, kaempfer + r, dunkel, G, aus=0.6, umriss=klein + [(1, 1), (0, 1)])
    x, _, z = seite.ort(m, 0, 1.0)
    raus = np.array(seite.ort(0, 0, 1)) - np.array(seite.ort(0, 0, 0))
    _saeule(seite.haus, x, z, ((y0, 2.4), (y0 + 1.6, 1.4), (kaempfer - 2, 1.3), (kaempfer + 1, 2.6)), nach=(raus[0], raus[2]), seiten=6)
    seite.kasten(m - gross - 4.6, m + gross + 4.6, y0 - 2.8, y0, 0, 3.6, *ROT)


def kraemer_a() -> Haus:
    """Krämerhaus: Treppengiebel, Ecken aus rotem Sandstein, gekuppelte Rundbogenfenster; vorn zwei große Bögen, links die Tür,
    rechts die Verkaufstheke vor erleuchteten Regalen, darüber das Warenschild"""
    h = Haus("kraemer_a", 97)
    w = balken
    first, neigung, breit = 92.0, 0.85, 76.0
    _dachteil(h, first, neigung, 0.0, (86, 86), -68, 72, False, 1.6, offen=(-68, 72), maler=ziegel_hell, holz=w, rampe="balken", dachrampe="schindel")
    dach = lambda s: first - neigung * abs(s)
    P = (grobputz, "sandputz")
    vorn, hinten = Seite(h, "n", 74, w), Seite(h, "s", 78, w)
    ost, west = Seite(h, "o", breit, w), Seite(h, "w", breit, w)

    # ---- Wände, Treppengiebel mit Abdeckplatten
    grenzen = [78, 66, 54, 42, 30, 18, 6]
    for seite, z0, z1 in ((vorn, -74, -66), (hinten, 70, 78)):
        seite.flaeche(-breit, breit, BODEN, 24, *P)
        stufen = [(-6, 6, first + 12)]
        for a, b in zip(grenzen, grenzen[1:]):
            stufen += [(b, a, dach(b) + 5), (-a, -b, dach(b) + 5)]
        for s0, s1, oben in stufen:
            seite.flaeche(s0, s1, 24, oben, *P)
            aussen, innen = max(abs(s0), abs(s1)), min(abs(s0), abs(s1))
            unten = dach(aussen) - 12 if s0 != -6 else first - 6
            r = z0 if seite is hinten else z1             # Rückseite der Giebelmauer, über dem Dach zu sehen
            x0, x1 = (-s1, -s0) if seite is vorn else (s0, s1)
            h.aussen([(x0, oben, r), (x1, oben, r), (x1, unten, r), (x0, unten, r)], (0, 0, 1 if seite is vorn else -1), *P)
            for x in (x0, x1):
                if abs(abs(x) - aussen) < 0.01:
                    h.aussen([(x, oben, z0), (x, oben, z1), (x, unten, z1), (x, unten, z0)], (np.sign(x), 0, 0), *P)
            h.quader((x0 - 0.9, oben, z0 - 1.4), (x1 + 0.9, oben + 2.6, z1 + 1.4), *ROT)
        # Kragstein unter der untersten Stufe
        for v in (-1, 1):
            s0, s1 = sorted((v * 76, v * 78))
            seite.kasten(s0, s1, 18, 24, -8, 0, *ROT)
    for seite, s0, s1 in ((ost, -78, 74), (west, -74, 78)):
        seite.flaeche(s0, s1, BODEN, 25, *P)
    h.quader((-2.6, first + 14.6, -72.6), (2.6, first + 19, -67.4), *ROT)
    _saeule(h, 0, -70, ((first + 19, 1.6), (first + 21, 2.8), (first + 23.5, 2.0), (first + 26, 0.2)), maler=rotstein, rampe="sandstein", seiten=6)

    # ---- Ecken aus rotem Sandstein, abwechselnd lang und kurz
    for seite, enden in ((vorn, (-76, 76)), (hinten, (-76, 76)), (ost, (-78, 74)), (west, (-74, 78))):
        quer = seite in (ost, west)
        for ende in enden:
            innen = -np.sign(ende)
            for k in range(8):
                y0 = BODEN + k * 10.0
                lang = 15.0 if (k % 2 == 0) != quer else 9.5
                s0, s1 = sorted((ende - innen * 1.2, ende + innen * lang))
                seite.kasten(s0, s1, y0 + 0.2, y0 + 9.8, 0, 1.2, *ROT, ohne="ou" + ("l" if innen > 0 else "r"))

    # ---- Vorderseite: Tür links, Verkaufsbogen rechts
    _bogentuer(h, vorn, -54, -26, -56, -14, dick=5.4, stein=ROT)
    vorn.kasten(-61, -19, BODEN, -56, 0, 12, *ROT, ohne="u")
    m, r, theke, kaempfer = 28.0, 22.0, -31.0, -12.0
    hoch = kaempfer + r - theke
    bogen = [(0.5 + 0.5 * np.cos(a), (r - r * np.sin(a)) / hoch) for a in np.linspace(np.pi, 0, 14)]
    vorn.flaeche(m - r, m + r, theke, kaempfer + r, auslage, "waren", aus=0.4, umriss=bogen + [(1, 1), (0, 1)], schatten=0.2)
    _bogenring(vorn, m, kaempfer, r, r + 5.4, 3.4, unten=theke, teile=13, stein=ROT)
    vorn.kasten(m - r - 5, m + r + 5, theke - 3.4, theke, 0, 15, w, "balken", ohne="")
    for s in (m - 20, m, m + 20):
        vorn.balken(s, theke - 20, s, theke - 3.4, dick=4, tief=3.0)
        vorn.kasten(s - 1.6, s + 1.6, theke - 7.4, theke - 3.4, 3.0, 12, w, "balken", ohne="o")
    # Waren auf der Theke
    vorn.kasten(m - 20, m - 7, theke, theke + 5.5, 3.5, 12.5, balken, "balken", ohne="ou")
    x0, x1 = -(m - 7), -(m - 20)
    h.aussen([(x0, theke + 5, -86.5), (x1, theke + 5, -86.5), (x1, theke + 5, -77.5), (x0, theke + 5, -77.5)], (0, 1, 0), aepfel, "waren", schatten=0.2)
    for s, aus, maler, rampe, ringe in ((m + 1, 8, rotstein, "sandstein", ((0, 2.6), (4, 3.6), (7, 2.4), (8.4, 2.8))),
            (m + 9, 9, sack, "stirn", ((0, 3.6), (3, 4.2), (6, 2.6), (7, 1.2), (8.4, 2.2))), (m + 18, 8, rotstein, "sandstein", ((0, 2.2), (5, 3.0), (9, 1.4), (11, 1.8)))):
        x, _, z = vorn.ort(s, 0, aus)
        _saeule(h, x, z, [(theke + y, a) for y, a in ringe], maler=maler, rampe=rampe, seiten=6)

    # ---- Schild, Ziegelband, Giebelfenster
    vorn.kasten(-39, 39, 16.4, 35.6, 3.6, 5.2, balken_rot, RB, ohne="", vorn=(warenschild, "waren"))
    vorn.kasten(-40.4, 40.4, 35.6, 37.4, 0, 7.4, balken_rot, RB, ohne="")
    for seite in (vorn, hinten):
        seite.kasten(-breit, breit, 38.6, 43.2, 0, 1.8, zahnband, "sandstein", ohne="lr")
        _kuppelfenster(seite, 0, 49, 59, 5.0)
    vorn.kasten(-2.0, 2.0, 82, 91, 0, 0.5, dunkel, G, ohne="lrou")
    vorn.kasten(-68.6, -67.4, 4, 5.2, 0, 8, eisen, "eisen")
    vorn.kasten(-70.4, -65.6, -6, 4, 3.6, 8.4, laterne, "lampe", ohne="ou")
    vorn.kasten(-71.0, -65.0, 3.4, 4.6, 3.0, 9.0, eisen, "eisen", ohne="")
    # Ausleger mit Waage zwischen Tür und Theke
    s = -8.5
    vorn.kasten(s - 0.7, s + 0.7, 8.4, 9.8, 0, 24.5, eisen, "eisen", ohne="")
    for aus in (7.0, 20.5):
        vorn.kasten(s - 0.5, s + 0.5, 5.4, 8.4, aus, aus + 1.2, eisen, "eisen", ohne="ou")
    vorn.kasten(s - 0.9, s + 0.9, -12, 5.6, 4.5, 23.5, waagschild, "waren", ohne="")

    # ---- Seiten und Rückwand
    for seite in (ost, west):
        for s in (-34, 34):
            _kuppelfenster(seite, s, -22, -10, 5.0)
    _kuppelfenster(hinten, -30, -22, -10, 5.0)
    hinten.flaeche(18, 46, -57, -1, tuer, "tuerbild", aus=0.6)
    for a in ((15.8, -58, 15.8, 1), (48.2, -58, 48.2, 1), (13.4, 1.3, 50.6, 1.3)):
        hinten.balken(*a, dick=4.6, tief=2.4)

    # ---- Vor dem Laden: Säcke, Fass, Kiste
    for x, z, dick, hoch in ((8, -86, 7.4, 17), (-3.5, -90, 6.4, 13)):
        _saeule(h, x, z, ((BODEN, dick * 0.86), (BODEN + hoch * 0.3, dick), (BODEN + hoch * 0.7, dick * 0.9), (BODEN + hoch * 0.86, dick * 0.4), (BODEN + hoch, dick * 0.62)), maler=sack, rampe="stirn", seiten=7)
        a = dick * 0.6
        h.aussen([(x - a, BODEN + hoch - 1, z - a), (x + a, BODEN + hoch - 1, z - a), (x + a, BODEN + hoch - 1, z + a), (x - a, BODEN + hoch - 1, z + a)], (0, 1, 0), sack, "stirn")
    _fass(h, 68, -86, 8.0, 23)
    vorn.kasten(57, 73, BODEN, -48, 8, 20, balken, "balken", ohne="uo")
    h.aussen([(-73, -48.6, -94), (-57, -48.6, -94), (-57, -48.6, -82), (-73, -48.6, -82)], (0, 1, 0), aepfel, "waren", schatten=0.2)
    return h


# ---- Kräuterladen

def _brettfarbe(lage, orte, weite):
    """Rötliche Bretter der Breite `weite` nach dem Weltort"""
    nummer = np.floor(lage / weite)
    zahl = np.abs(np.sin(nummer * 12.9898 + 4.1) * 43758.5453) % 1
    farbe = einfaerben(0.60 + 0.13 * (zahl - 0.5) + 0.05 * _flecken(orte), (52, 24, 16), (158, 88, 62))
    rest = lage / weite - nummer
    farbe[rest < 0.10] *= 0.58
    farbe[(rest >= 0.10) & (rest < 0.20)] += 9
    return farbe


def bretter_waag(f, orte, rng):
    return _verwittert(_brettfarbe(orte[..., 1] + 60, orte, 9.2), orte)


def bretter_senk(f, orte, rng):
    n = f.normale
    flach = max(np.hypot(n[0], n[2]), 0.01)
    return _brettfarbe(orte @ np.array([-n[2], 0, n[0]]) / flach + 400, orte, 8.0)


def ziegel_moos(f, orte, rng):
    """Ruhiges älteres Dach mit etwas Moos"""
    farbe = ziegel(f, orte, rng, (58, 30, 20), (126, 74, 48), (112, 84, 54), 0.68, True)
    return farbe * 0.6 + np.array([94, 58, 38]) * (1 + 0.14 * _flecken(orte))[..., None] * 0.4


def bogenleiste(f, orte, rng):
    """Zierleiste mit ausgesägtem Rand"""
    farbe = einfaerben(np.full((f.h, f.b), 0.82), (52, 24, 16), (166, 96, 68))
    farbe[f.h // 2:, np.arange(f.b) % 5 == 0] = (62, 29, 19)
    return farbe


def bruestung(f, orte, rng):
    """Brüstung der Laube: Bretter mit ausgesägten Mustern, dazwischen gemalte Kräuter"""
    h, b = f.h, f.b
    lage = orte[..., 0] + 400
    farbe = _brettfarbe(lage, orte, 8.0) * 1.08
    y = (np.arange(h) + 0.5)[:, None] / h
    rest = np.abs((lage / 8.0) % 1 - 0.5) * 8.0
    nummer = np.floor(lage / 8.0)
    tropfen = (rest < 1.5 * np.sin(np.clip((y - 0.24) / 0.52, 0, 1) * np.pi) ** 0.7) & (y > 0.24) & (y < 0.76) & (nummer % 3 != 0)
    farbe[tropfen] = (32, 16, 10)
    zweig = (nummer % 3 == 0) & ((rest < 0.5) | (np.abs((y * h) % 6 - 3 - rest * 0.6) < 1.1) & (rest < 2.8)) & (y > 0.2) & (y < 0.8)
    farbe[zweig] = (62, 92, 26)
    farbe[(nummer % 3 == 0) & (np.hypot(rest, (y - 0.24) * h / DICHTE) < 1.5)] = (232, 188, 72)
    return farbe


def _laubwerk(bild, da, rng, toene, dichte=26):
    """Dunkle Laubfläche mit einzelnen größeren Blättern"""
    h, b = da.shape
    bild[da] = (34, 50, 18, 1)
    for _ in range(int(h * b / dichte)):
        by, bx = int(rng.integers(0, max(1, h - 3))), int(rng.integers(0, max(1, b - 3)))
        if da[by:by + 3, bx:bx + 3].mean() < 0.8:
            continue
        ton = np.array(toene[int(rng.integers(len(toene)))], float)
        bild[by:by + 2, bx:bx + 3] = (*ton, 1)
        bild[by + 2, bx + 1:bx + 3] = (*(ton * 0.78), 1)


GRUEN = ((82, 116, 36), (62, 92, 26), (106, 140, 52), (124, 138, 92))


def kraeuter(bluete=(152, 132, 168)):
    """Kräuterbusch, oben rund ausfransend, mit wenigen Blüten"""
    def malen(f, orte, rng):
        h, b = f.h, f.b
        bild = np.zeros((h, b, 4))
        y, x = np.mgrid[0:h, 0:b]
        hoch = 0.55 + 0.40 * rauschen((1, b), 9, int(rng.integers(1 << 30)))[0]
        hoch *= np.clip(0.5 + np.minimum(np.arange(b), np.arange(b)[::-1]) / 7, 0, 1)
        da = y > h * (1 - hoch)[None]
        _laubwerk(bild, da, rng, GRUEN, 20)
        for _ in range(max(2, b // 7)):
            bx = int(rng.integers(1, max(2, b - 3)))
            by = int(h * (1 - hoch[bx]) + rng.integers(1, max(2, h // 3)))
            bild[by:by + 2, bx:bx + 2] = (*bluete, 1)
        return bild
    return malen


def buendel(art):
    """Kräuterbündel, kopfüber zum Trocknen aufgehängt"""
    toene = (((82, 116, 36), (106, 140, 52)), ((124, 138, 92), (106, 140, 52)), ((160, 136, 80), (200, 168, 72)), ((108, 88, 132), (152, 132, 168)))[art]

    def malen(f, orte, rng):
        h, b = f.h, f.b
        bild = np.zeros((h, b, 4))
        y, x = np.mgrid[0:h, 0:b]
        v, u = (y + 0.5) / h, np.abs((x + 0.5) / b * 2 - 1)
        weit = np.where(v < 0.24, 0.42 - 0.9 * v, 0.20 + 0.80 * np.sin(np.clip((v - 0.24) / 0.76, 0, 1) * np.pi * 0.86) ** 0.8)
        _laubwerk(bild, u < weit, rng, toene + toene[1:], 12)
        bild[(v < 0.24) & (u < weit)] = (112, 84, 44, 1)
        bild[(v > 0.19) & (v < 0.27) & (u < 0.30)] = (224, 216, 192, 1)
        bild[(v < 0.12) & (u < 0.12)] = (160, 136, 80, 1)
        return bild
    return malen


WAREN["moerser"] = ("..............hh....", ".............hsh....", "...L........hsh.....", "..LlL..L...hsh......", "..LlL.LlL.hsh.......", "...l..LlLhsh........", "...l...lhsh.........",
    ".aaaaaaaaaaaaaaaaa..", ".aeeaaaaaaaaaagggg..", "...eeaaaaaaaaggg....", "...eeaaaaaaaaggg....", "...eeaaaaaaaaggg....", "....eaaaaaaaagg.....", ".....aaaaaaagg......", "....aaaaaaaaggg.....", "...aaaaaaaaaagggg...")


def moerserschild(f, orte, rng):
    """Helles Schild mit Mörser, Stößel und Blättern"""
    h, b = f.h, f.b
    if min(h, b) < 18:
        return einfaerben(np.full((h, b), 0.5), (52, 24, 16), (150, 80, 56))
    farbe = np.tile(np.array([212.0, 204, 184]), (h, b, 1))
    farbe[[0, 1, h - 1, h - 2]] = farbe[:, [0, 1, b - 1, b - 2]] = (62, 92, 26)
    mal = 2 if h >= 36 and b >= 44 else 1
    bild = ["".join(z * mal for z in zeile) for zeile in WAREN["moerser"] for _ in range(mal)]
    _bild(farbe, (b - 19 * mal) // 2, (h - 16 * mal) // 2, bild, WARENTOENE)
    return farbe


def erde(f, orte, rng):
    return einfaerben(0.4 + 0.3 * (rauschen((f.h, f.b), 7, int(rng.integers(1 << 30))) - 0.5), (28, 16, 8), (110, 76, 44))


def _topfpflanze(h: Haus, x, z, dick, hoch, bluete):
    """Tontopf mit Kräuterbusch aus zwei gekreuzten Bildern"""
    _saeule(h, x, z, ((BODEN, dick * 0.72), (BODEN + hoch * 0.8, dick), (BODEN + hoch * 0.8 + 0.1, dick * 1.15), (BODEN + hoch, dick * 1.15)), maler=rotstein, rampe="sandstein", seiten=7)
    y0, y1, a = BODEN + hoch - 1.5, BODEN + hoch + dick * 2.0, dick * 1.5
    for dx, dz in ((0.8, 0.6), (0.8, -0.6)):
        e = [(x - a * dx, y1, z - a * dz), (x + a * dx, y1, z + a * dz), (x + a * dx, y0, z + a * dz), (x - a * dx, y0, z - a * dz)]
        for zu in (-1, 1):
            h.aussen(e, (-dz * zu, 0, dx * zu), kraeuter(bluete), "kraut", schnitt=True, schatten=0.2)


def _kraeuterfenster(seite: Seite, m, halb, y0, y1, busch=None):
    _gastfenster(seite, m, halb, y0, y1)
    if busch:
        seite.kasten(m - halb - 3, m + halb + 3, y0 - 8.4, y0 - 2.8, 0.8, 8.6, balken_rot, RB, ohne="o")
        seite.flaeche(m - halb - 4.4, m + halb + 4.4, y0 - 6, y0 + 7, kraeuter(busch), "kraut", aus=6.4, schnitt=True, schatten=0.2)


def kraeuter_a() -> Haus:
    """Kräuterladen: kleines Holzhaus mit weit vorgezogenem Dach, rundem Bretterbogen im Giebel und Laube; unter dem Bogen
    trocknen Kräuterbündel, vorn Kräuterbeet und Töpfe, an den Ecken Efeu"""
    h = Haus("kraeuter_a", 101)
    w = balken_rot
    first, neigung, walm, vor = 88.0, 0.80, 66.0, 64.0
    _walmdach(h, first, neigung, walm, ziegel_moos, w, wand=(vor - 1, 79))
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=RB, **mehr)
    unter = lambda s: first - 3 - neigung * abs(s)
    vorn, hinten, ost, west = Seite(h, "n", vor, w), Seite(h, "s", 80, w), Seite(h, "o", 76, w), Seite(h, "w", 76, w)
    WAAG, SENK = (bretter_waag, RB), (bretter_senk, RB)

    # ---- Wände auf niedrigem Steinsockel
    for seite, s0, s1, oben in ((vorn, -76, 76, 14), (hinten, -76, 76, 14), (ost, -80, vor, 26), (west, -vor, 80, 26)):
        seite.flaeche(s0, s1, -50, oben, *WAAG)
        seite.kasten(s0 - 2, s1 + 2, BODEN, -50, 0, 2.4, feldstein, "feldstein", ohne="u")
        for s in (s0 + 3, s1 - 3):
            b(seite, s, -50, s, oben, dick=6.4, tief=2.4)
    for seite in (vorn, hinten):
        seite.flaeche(-76, 76, 14, 24, *SENK)
        halbe, spitze = (first - 3 - 24) / neigung, 27.0
        seite.flaeche(-halbe, halbe, 24, 64, *SENK, umriss=[(0.5 - spitze / 2 / halbe, 0), (0.5 + spitze / 2 / halbe, 0), (1, 1), (0, 1)])
        b(seite, -76, 9.5, 76, 9.5, dick=6, tief=2.6)

    # ---- Runder Bretterbogen unter dem Vordach
    front = 88.6
    a, hoch, fuss = 68.0, 36.0, 17.0
    dach = lambda s: min(walm - 2.4, first - 2.6 - neigung * abs(s))
    winkel = np.linspace(np.pi, 0, 15)
    punkte = [(a * np.cos(x), fuss + hoch * np.sin(x)) for x in winkel]
    o = lambda s, y, z=front: (-s, y, -z)
    for (s0, y0), (s1, y1) in zip(punkte, punkte[1:]):
        h.aussen([o(s0, dach(s0)), o(s1, dach(s1)), o(s1, y1), o(s0, y0)], (0, 0, -1), *SENK)
        nach = (-(-(s0 + s1) / 2) / a, -(y0 + y1 - 2 * fuss) / 2 / hoch - 0.01, 0)
        h.aussen([o(s0, y0), o(s1, y1), o(s1, y1, vor), o(s0, y0, vor)], nach, w, RB)
        # Zierleiste am Bogenrand
        n0, n1 = [np.array([s / a ** 2, (y - fuss) / hoch ** 2]) for s, y in ((s0, y0), (s1, y1))]
        n0, n1 = n0 / np.linalg.norm(n0) * 3.4, n1 / np.linalg.norm(n1) * 3.4
        h.aussen([o(s0 + n0[0], y0 + n0[1], front + 0.9), o(s1 + n1[0], y1 + n1[1], front + 0.9), o(s1, y1, front + 0.9), o(s0, y0, front + 0.9)], (0, 0, -1), bogenleiste, RB)
    for v in (-1, 1):                                     # Zwickel bis zur Traufe
        s0, s1 = sorted((v * a, v * 85.5))
        umriss = [(0, 0), (1, 1), (0, 1)] if v > 0 else [(1, 0), (1, 1), (0, 1)]
        h.flaeche(o(s0, dach(a)), o(s1, dach(a)), o(s1, fuss), o(s0, fuss), *SENK, umriss=umriss)
        h.aussen([o(s0, fuss), o(s1, fuss), o(s1, fuss, vor), o(s0, fuss, vor)], (0, -1, 0), w, RB)

    # ---- Laube
    vorn.kasten(-66, 66, 12.6, 15.2, 0, 19, w, RB, ohne="")
    vorn.kasten(-65, 65, 15.2, 28, 16.4, 18.0, w, RB, ohne="ou", vorn=(bruestung, "waren"))
    vorn.kasten(-66, 66, 28, 30, 15.4, 19.2, w, RB, ohne="")
    for s in (-63, -21, 21, 63):
        vorn.kasten(s - 2, s + 2, 7.6, 12.6, 0, 17, w, RB, ohne="o")
    for s in (-24, 24):
        _gastfenster(vorn, s, 6.5, 26, 42, scheiben=(2, 2))
    # Schild und trocknende Kräuter
    vorn.kasten(-52, 52, 40.4, 41.8, 18.6, 20.0, w, RB, ohne="")
    vorn.kasten(-15, 15, 29.0, 51.4, 20.4, 22.0, w, RB, ohne="", vorn=(moerserschild, "waren"))
    for k, (s, art) in enumerate(((-46, 1), (-34.5, 0), (-23, 2), (23, 3), (34.5, 0), (46, 2))):
        lang = 13.0 + 1.5 * (k % 2)
        for zu in (1, -1):
            e = [vorn.ort(s - 5, 42, 19.6), vorn.ort(s + 5, 42, 19.6), vorn.ort(s + 5, 42 - lang, 19.6), vorn.ort(s - 5, 42 - lang, 19.6)]
            h.aussen([(x, y, z - 0.8 * zu) for x, y, z in e], (0, 0, -zu), buendel(art), "kraut", schnitt=True, schatten=0.1)

    # ---- Erdgeschoss: Tür links, Fensterreihe rechts
    m = -42.0
    vorn.flaeche(m - 14, m + 14, -56, 0, tuer, "tuerbild", aus=0.6)
    for p in ((m - 16.2, -58, m - 16.2, 3.6), (m + 16.2, -58, m + 16.2, 3.6)):
        b(vorn, *p, dick=5, tief=3.0)
    vorn.kasten(m - 20, m + 20, 0.4, 5.4, 0, 4.6, w, RB, ohne="")
    vorn.kasten(m - 19, m + 19, BODEN, -56, 0, 12, feldstein, "feldstein", ohne="u")
    for s, bluete in ((2, (224, 216, 192)), (29, (152, 132, 168)), (56, (200, 168, 72))):
        _kraeuterfenster(vorn, s, 8.0, -21, 1, busch=bluete)
    b(vorn, -23, -42, 73, -42, dick=4.4, tief=1.8)
    # Ausleger mit kleinem Schild zwischen Tür und Fenstern
    s = -17.5
    vorn.kasten(s - 0.7, s + 0.7, 4.4, 5.8, 0, 25, eisen, "eisen", ohne="")
    vorn.kasten(s - 0.9, s + 0.9, -13.5, 3.6, 5.5, 24, moerserschild, "waren", ohne="")
    vorn.kasten(-68.6, -67.4, -2, -0.8, 0, 8, eisen, "eisen")
    vorn.kasten(-70.4, -65.6, -12, -2, 3.6, 8.4, laterne, "lampe", ohne="ou")
    vorn.kasten(-71.0, -65.0, -2.6, -1.4, 3.0, 9.0, eisen, "eisen", ohne="")

    # ---- Seiten und Rückwand
    for seite, s0, s1 in ((ost, -80, vor), (west, -vor, 80)):
        mitte = (s0 + s1) / 2
        b(seite, s0, -14, s1, -14, dick=4.4, tief=1.8)
        b(seite, mitte, -50, mitte, 26, dick=5.4, tief=2.2)
        for s in (mitte - 36, mitte + 36):
            _gastfenster(seite, s, 8.0, -10, 8)
    b(hinten, 0, -50, 0, 6.5, dick=5.4, tief=2.2)
    for s in (-38, 38):
        _gastfenster(hinten, s, 8.0, -18, 2)
    _gastfenster(hinten, 0, 7.0, 26, 42, scheiben=(2, 2))

    # ---- Efeu wie am Original
    for seite, s0, s1, y1, aus in ((vorn, 58, 78, -18, 3.4), (west, -66, -34, 14, 3.2), (west, -66, -50, -14, 5.0), (ost, 30, 66, 6, 3.2), (hinten, 46, 78, 8, 3.2), (hinten, -78, -56, -10, 3.2)):
        seite.flaeche(s0, s1, BODEN, y1, efeu, "laub", aus=aus, schnitt=True, schatten=0.35)

    # ---- Kräuterbeet und Töpfe
    vorn.kasten(-4, 66, BODEN, -53, 16, 35, w, RB, ohne="uo")
    x0, x1 = -66, 4
    h.aussen([(x0, -54, -vor - 35), (x1, -54, -vor - 35), (x1, -54, -vor - 16), (x0, -54, -vor - 16)], (0, 1, 0), erde, "stirn")
    for s0, s1, aus, hoch, bluete in ((-2, 21, 29, 12, (224, 216, 192)), (21, 43, 29, 14, (152, 132, 168)), (43, 65, 29, 11, (200, 168, 72)), (4, 34, 21, 16, (200, 168, 72)), (34, 63, 21, 15, (152, 132, 168))):
        vorn.flaeche(s0, s1, -54.5, -54.5 + hoch, kraeuter(bluete), "kraut", aus=aus, schnitt=True, schatten=0.25)
        h.aussen([vorn.ort(s, y, aus - 0.3) for s, y in ((s0, -54.5 + hoch), (s1, -54.5 + hoch), (s1, -54.5), (s0, -54.5))], (0, 0, 1), kraeuter(bluete), "kraut", schnitt=True, schatten=0.25)
    _topfpflanze(h, 68, -84, 6.0, 12, (152, 132, 168))
    _topfpflanze(h, 15, -83, 5.0, 10, (224, 216, 192))

    # Schornstein
    h.quader((26, 58, 14), (39, 96, 27), feldstein, "feldstein", ohne="tu")
    h.quader((24.6, 96, 12.6), (40.4, 98.8, 28.4), rotstein, "sandstein")
    return h


# ---- Waffenladen

# Kräftig warmes Mauerwerk des Waffenladens
bruchstein_warm = mauerfoto("bruchstein_warm", 124, (118, 92, 66), 1.0)


STAHL, STAHL_DUNKEL, GOLD, GOLD_DUNKEL = (192, 204, 208), (96, 106, 114), (216, 164, 52), (112, 72, 12)


def _schwert(farbe, spitze, ende, breit=2.0):
    """Schwert von der Spitze zum Knauf (Texel: x, y)"""
    h, b = farbe.shape[:2]
    y, x = np.mgrid[0:h, 0:b]
    a, e = np.array(spitze, float), np.array(ende, float)
    lang = np.linalg.norm(e - a)
    d = (e - a) / lang
    laengs, quer = (x - a[0]) * d[0] + (y - a[1]) * d[1], (x - a[0]) * -d[1] + (y - a[1]) * d[0]
    griff = lang * 0.76
    weit = np.minimum(breit, 0.3 + laengs * 0.5)
    klinge = (laengs >= 0) & (laengs < griff)
    farbe[klinge & (np.abs(quer) < weit + 1.1)] = (12, 10, 12)
    farbe[klinge & (np.abs(quer) < weit)] = STAHL
    farbe[klinge & (quer > 0.2) & (quer < weit)] = STAHL_DUNKEL
    farbe[(laengs >= griff) & (laengs < lang) & (np.abs(quer) < 1.3)] = (112, 60, 36)
    farbe[(np.abs(laengs - griff) < 1.4) & (np.abs(quer) < breit * 2.6 + 1)] = GOLD
    farbe[np.hypot(laengs - lang, quer) < breit + 0.2] = GOLD


def schwertschild(f, orte, rng):
    """Schild des Waffenhändlers: Wappenschild vor gekreuzten Schwertern"""
    h, b = f.h, f.b
    farbe = einfaerben(np.full((h, b), 0.40), (52, 24, 16), (150, 80, 56))
    if min(h, b) < 20:
        return farbe
    for y in range(0, h, 11):
        farbe[y] *= 0.8
    m = b / 2 - 0.5
    for v in (-1, 1):
        _schwert(farbe, (m + v * b * 0.40, h * 0.12), (m - v * b * 0.36, h * 0.86), 2.2)
    y, x = np.mgrid[0:h, 0:b]
    v, u = (y - h * 0.18) / (h * 0.68), np.abs(x - m) / (h * 0.27)
    form = lambda rand: (v > rand) & (v < 1 - rand) & (u < np.sqrt(np.clip(1 - np.clip((v - 0.35) / 0.65, 0, 1) ** 2, 0, 1)) - rand * 1.6)
    farbe[form(-0.05)] = (12, 10, 12)
    farbe[form(0.0)] = GOLD
    innen = form(0.09)
    farbe[innen] = np.where(((x < m) ^ (y < h * 0.48))[..., None], (184, 56, 40), (212, 204, 184))[innen]
    for k, ton in ((0, GOLD_DUNKEL), (1, GOLD)):
        farbe[[k, h - 1 - k], k:b - k] = ton
        farbe[k:h - k, [k, b - 1 - k]] = ton
    return farbe


def rundschild(eins, zwei):
    """Runder Holzschild mit Eisenrand und Buckel, in Viertel geteilt"""
    def malen(f, orte, rng):
        y, x = np.mgrid[0:f.h, 0:f.b]
        u, v = (x + 0.5) / f.b * 2 - 1, (y + 0.5) / f.h * 2 - 1
        weit = np.hypot(u, v)
        farbe = np.where(((u < 0) ^ (v < 0))[..., None], eins, zwei).astype(float)
        farbe *= (1.0 - 0.18 * (u + v))[..., None]
        farbe[weit > 0.80] = STAHL_DUNKEL
        farbe[(weit > 0.80) & (u + v < -0.4)] = STAHL
        farbe[weit < 0.30] = STAHL_DUNKEL
        farbe[np.hypot(u + 0.06, v + 0.06) < 0.16] = STAHL
        return farbe
    return malen


def waffenfenster(f, orte, rng):
    """Vergitterte Auslage: Schwerter, Helm und Schild vor dunklem Grund"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b]
    farbe = einfaerben(0.42 - 0.30 * y / h, (12, 10, 12), (110, 76, 52))
    if min(h, b) < 20:
        return farbe
    farbe[int(h * 0.80):] = (92, 48, 32)
    farbe[int(h * 0.80)] = (150, 86, 60)
    for s in (0.13, 0.37):
        _schwert(farbe, (b * s, h * 0.76), (b * s, h * 0.10), 1.5)
    u, v = (x - b * 0.73) / (b * 0.17), (y - h * 0.62) / (h * 0.30)
    helm = (np.abs(u) < 1) & (v < 0.62) & (v > -np.sqrt(np.clip(1 - u ** 2, 0, 1)))
    farbe[helm] = STAHL_DUNKEL
    farbe[helm & (u < -0.15)] = STAHL
    farbe[helm & (np.abs(v - 0.05) < 0.10)] = (12, 10, 12)
    farbe[helm & (np.abs(u) < 0.12)] = GOLD
    for k in (0.25, 0.5, 0.75):                           # Gitter
        s = int(b * k)
        farbe[:, s - 1:s + 1] = (40, 46, 52)
        farbe[:, s - 1] = (88, 96, 104)
    z = int(h * 0.46)
    farbe[z - 1:z + 1] = (40, 46, 52)
    farbe[z - 1] = (88, 96, 104)
    farbe[:2] = farbe[:, :1] = (12, 10, 12)
    return farbe


def gelaender(f, orte, rng):
    """Brüstung aus schmalen Brettern mit Lücken, oben und unten ein Riegel"""
    h, b = f.h, f.b
    bild = np.ones((h, b, 4))
    farbe = einfaerben(0.62 + 0.10 * (rng.random((1, b // 6 + 1)).repeat(6, 1)[:, :b] - 0.5) + np.zeros((h, 1)), (40, 24, 14), (150, 102, 62))
    teil = np.arange(b) % 6
    farbe[:, teil == 4] *= 0.7
    riegel = np.zeros(h, bool)
    riegel[:4] = riegel[-3:] = True
    bild[..., 3] = np.where((teil == 5)[None] & ~riegel[:, None], 0, 1)
    farbe[riegel] = (118, 78, 46)
    farbe[0] = (154, 106, 66)
    farbe[3] = (56, 34, 20)
    bild[..., :3] = farbe
    return bild


def _schildscheibe(seite: Seite, s, y, r, aus, toene):
    rund = [(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 12, endpoint=False)]
    seite.flaeche(s - r, s + r, y - r, y + r, rundschild(*toene), "waffen", aus=aus, umriss=rund, schatten=0.2)


def waffen_a() -> Haus:
    """Waffenladen: gedrungener Wohnturm aus warmem Bruchstein mit roten Ecken; vorn eine überdachte Holztreppe zur oberen Tür,
    im Giebel ein kleiner Erker, links die Ladentür unter gekreuzten Schwertern, rechts die vergitterte Auslage"""
    h = Haus("waffen_a", 113)
    w = balken
    first, neigung, breit = 106.0, 0.92, 76.0
    traufe = first - 2.6 - neigung * breit
    _dachteil(h, first, neigung, 0.0, (84, 84), -71, 83, False, 1.6, maler=ziegel_hell, holz=w, rampe="balken")
    M = (bruchstein_warm, "mauer")
    vorn, hinten, ost, west = Seite(h, "n", 66, w), Seite(h, "s", 78, w), Seite(h, "o", breit, w), Seite(h, "w", breit, w)
    o = vorn.ort

    # ---- Mauern mit Ecken aus rotem Sandstein
    for seite in (vorn, hinten):
        seite.flaeche(-breit, breit, BODEN, traufe, *M)
        seite.flaeche(-breit, breit, traufe, first - 2.6, *M, umriss=[(0.5, 0), (1, 1), (0, 1)])
    for seite, s0, s1 in ((ost, -78, 66), (west, -66, 78)):
        seite.flaeche(s0, s1, BODEN, traufe, *M)
    for seite, enden in ((vorn, (-76, 76)), (hinten, (-76, 76)), (ost, (-78, 66)), (west, (-66, 78))):
        quer = seite in (ost, west)
        for ende in enden:
            innen = -np.sign(ende)
            for k in range(9):
                y0 = BODEN + k * 10.0
                lang = 15.0 if (k % 2 == 0) != quer else 9.5
                s0, s1 = sorted((ende - innen * 1.2, ende + innen * lang))
                seite.kasten(s0, s1, y0 + 0.2, y0 + 9.8, 0, 1.2, *ROT, ohne="ou" + ("l" if innen > 0 else "r"))

    # ---- Ladentür, Schild, Fenster
    m = -44.0
    _bogentuer(h, vorn, m - 14, m + 14, -56, -14, dick=5.4, stein=ROT)
    vorn.kasten(m - 19, m + 19, BODEN, -56, 0, 12, *ROT, ohne="u")
    vorn.kasten(m - 25, m + 25, 7, 33, 3.2, 5.0, balken_rot, RB, ohne="", vorn=(schwertschild, "waffen"))
    for s in (m - 17, m + 17):
        vorn.kasten(s - 0.8, s + 0.8, 32, 37, 0, 5.4, eisen, "eisen", ohne="")
    _kuppelfenster(vorn, 5, 17, 27, 5.0)

    # ---- Treppe: Lauf von links unten nach rechts oben, darüber die Laube vor der oberen Tür
    tief, stufe, podest = 21.0, 6.2, -10.4
    lauf = lambda s: s - 42.0                             # innere Kante der Stufen
    for k in range(8):
        s, y = -18 + stufe * k, BODEN + stufe * (k + 1)
        if k < 2:
            vorn.kasten(s, s + stufe * (2 - k), BODEN, y, 0, tief + 1 - k, *ROT, ohne="u")
        else:
            vorn.kasten(s, s + stufe, y - stufe, y, 0, tief - 1, w, "balken", ohne="ur")
    vorn.balken(-5.9, -52.1, 33, -13.2, dick=6, tief=tief, enden=True)
    vorn.kasten(29.6, 65.6, podest - 4.4, podest, 0, tief + 1, w, "balken", ohne="")
    beidseitig = lambda e, nach, *a, **mehr: [h.aussen(e, tuple(v * np.array(nach, float)), *a, **mehr) for v in (1, -1)]
    G2 = dict(schnitt=True, schatten=0.25)
    a = tief - 0.6
    beidseitig([o(-14, lauf(-14) + 15, a), o(30.6, lauf(30.6) + 15, a), o(30.6, lauf(30.6) + 1, a), o(-14, lauf(-14) + 1, a)], (0, 0, -1), gelaender, "balken", **G2)
    beidseitig([o(30.6, podest + 14.6, a), o(64.6, podest + 14.6, a), o(64.6, podest, a), o(30.6, podest, a)], (0, 0, -1), gelaender, "balken", **G2)
    beidseitig([o(64.6, podest + 14.6, a), o(64.6, podest + 14.6, 0), o(64.6, podest, 0), o(64.6, podest, a)], (-1, 0, 0), gelaender, "balken", **G2)
    for s, y0, y1 in ((-15, BODEN, -9), (31.1, podest, 47), (64.1, podest, 47)):
        vorn.kasten(s - 1.8, s + 1.8, y0, y1, tief - 2.6, tief + 1, w, "balken", ohne="uo")
    for s in (32.4, 63.6):                                # Streben von der Wand unter die Laube
        for v in (-1, 1):
            h.aussen([o(s + v * 1.6, podest - 4, tief - 5), o(s + v * 1.6, podest - 4, tief), o(s + v * 1.6, -42, 0), o(s + v * 1.6, -36, 0)], (-v, 0, 0), w, "balken")
        h.aussen([o(s - 1.6, podest - 4, tief), o(s + 1.6, podest - 4, tief), o(s + 1.6, -42, 0), o(s - 1.6, -42, 0)], (0, -0.6, -1), w, "balken")
        vorn.kasten(s - 2, s + 2, -45, podest - 4.4, 0, 3.2, w, "balken", ohne="o")
    # Dächer über Lauf und Laube
    innen, aussen, rand = 10.0, 4.0, tief + 5
    def pult(s0, s1, y):
        wand0, wand1, vor0, vor1 = o(s0, y(s0) + innen, 0), o(s1, y(s1) + innen, 0), o(s0, y(s0) + aussen, rand), o(s1, y(s1) + aussen, rand)
        unter = lambda p, d=2.6: (p[0], p[1] - d, p[2])
        h.aussen([wand0, wand1, vor1, vor0], (0, 1, -0.2), ziegel_hell, "schindel", schatten=0.6)
        h.aussen([unter(vor0), unter(vor1), unter(wand1), unter(wand0)], (0, -1, 0), w, "balken")
        h.aussen([vor0, vor1, unter(vor1, 3.2), unter(vor0, 3.2)], (0, 0, -1), w, "balken")
        for v, p, q in ((1, wand0, vor0), (-1, wand1, vor1)):
            h.aussen([p, q, unter(q, 3.2), unter(p, 3.2)], (v, 0, 0), w, "balken")
    pult(-22, 29, lambda s: float(s))
    pult(27.6, 68.6, lambda s: 43.0)
    # Obere Tür
    vorn.flaeche(34, 62, podest, podest + 56, tuer, "tuerbild", aus=0.6)
    for s in (32.4, 63.6):
        vorn.balken(s, podest, s, 46, dick=3.6, tief=2.2)
    # Auslage unter der Laube
    vorn.flaeche(37, 59, -45, -23, waffenfenster, "waffen", aus=0.4, schatten=0.1)
    for s in (35.7, 60.3):
        vorn.kasten(s - 1.3, s + 1.3, -45, -23, 0, 2.4, *ROT, ohne="ou")
    vorn.kasten(34.4, 61.6, -23, -19.4, 0, 2.8, *ROT)
    vorn.kasten(33, 63, -48, -45, 0, 4.4, *ROT)

    # ---- Erker im Giebel
    vorn.flaeche(-7.5, 7.5, 53.5, 75.4, fensterglas(2, 3), "glasbild", aus=0.5)
    vorn.kasten(-14, 14, 50.4, 53, 0, 16, w, "balken", ohne="")
    for s in (-10.5, 10.5):
        vorn.kasten(s - 1.5, s + 1.5, 46.4, 50.4, 0, 11, w, "balken", ohne="o")
    beidseitig([o(-13.4, 65, 15), o(13.4, 65, 15), o(13.4, 53, 15), o(-13.4, 53, 15)], (0, 0, -1), gelaender, "balken", **G2)
    for s in (-13.4, 13.4):
        beidseitig([o(s, 65, 15), o(s, 65, 0), o(s, 53, 0), o(s, 53, 15)], (1, 0, 0), gelaender, "balken", **G2)
        vorn.kasten(s - 1.3, s + 1.3, 53, 80, 13.4, 16, w, "balken", ohne="uo")
    innen, aussen, rand = 8.0, 2.0, 19.0
    pult(-17, 17, lambda s: 80.0)

    # ---- Schilde, Laterne, Fass mit Spießen
    ROTWEISS, BLAUGOLD = ((184, 56, 40), (212, 204, 184)), ((40, 64, 92), (216, 164, 52))
    _schildscheibe(vorn, -31, 55, 8.5, 1.6, BLAUGOLD)
    _schildscheibe(vorn, 31, 62, 7.5, 1.6, ROTWEISS)
    _schildscheibe(vorn, 47.6, podest + 8, 8.0, tief + 1.4, BLAUGOLD)
    s = -21.0
    vorn.kasten(s - 0.6, s + 0.6, 2, 3.2, 0, 8, eisen, "eisen")
    vorn.kasten(s - 2.4, s + 2.4, -8, 2, 3.6, 8.4, laterne, "lampe", ohne="ou")
    vorn.kasten(s - 3, s + 3, 1.4, 2.6, 3.0, 9.0, eisen, "eisen", ohne="")
    _fass(h, 71, -80, 8.0, 23)
    for x, z, oben in ((74, -82, -6), (68.5, -83, -12), (72, -77, 0)):
        _saeule(h, x, z, ((BODEN + 20, 0.8), (oben - 9, 0.8)), maler=w, rampe="balken", seiten=4)
        _saeule(h, x, z, ((oben - 9.4, 0.7), (oben - 7, 2.0), (oben, 0.1)), maler=eisen, rampe="eisen", seiten=4)

    # ---- Seiten und Rückwand
    for seite, mitte in ((ost, -6), (west, 6)):
        for s in (mitte - 34, mitte + 34):
            _kuppelfenster(seite, s, -8, 2, 5.0)
        for k in (-1, 0, 1):
            seite.kasten(mitte + 5.4 * k - 1.5, mitte + 5.4 * k + 1.5, -44, -34, 0, 0.4, dunkel, G, ohne="lrou")
        seite.kasten(mitte - 10, mitte + 10, -34, -31, 0, 1.6, *ROT)
    _kuppelfenster(hinten, 0, 44, 54, 5.0)
    for s in (-36, 36):
        _kuppelfenster(hinten, s, -14, -4, 5.0)
    return h


# ---- Schmied

FELDMAUER = ("feldstein", 118, (112, 101, 80), 0.85)
feldmauer = mauerfoto(*FELDMAUER)


def rundmauer(x0, z0, r):
    """Dasselbe Mauerwerk um eine runde Mauer herum, oben verrußt"""
    grund = mauerfoto(*FELDMAUER, laengs=lambda o: np.arctan2(o[..., 0] - x0, -(o[..., 2] - z0)) * r)

    def malen(f, orte, rng):
        russ = np.clip((orte[..., 1] - 84) / 60, 0, 0.6)[..., None]
        return grund(f, orte, rng) * (1 - russ) + np.array([24, 20, 16]) * russ
    return malen


def findling(f, orte, rng):
    """Ein einzelner grob behauener Stein, Oberfläche aus der Fotovorlage"""
    farbe = einfaerben(0.60 + 0.18 * (rng.random() - 0.5) + 0.05 * _flecken(orte * 2.3) + 0.11 * _korn(f, rng), (36, 31, 24), (172, 156, 126))
    return _kanten(_verwittert(farbe, orte), 10, 34, "oulr") if min(f.h, f.b) > 4 else farbe


def reet(f, orte, rng):
    """Reetdach: Halme in Fallrichtung, unten an jeder Lage ein dunkler Saum"""
    h, b = f.h, f.b
    halme = helligkeit(foto("reet", 96))
    halme = kacheln(halme, h, b, int(rng.integers(halme.shape[0])), int(rng.integers(halme.shape[1])))
    farbe = einfaerben(0.60 + 0.10 * np.clip(halme, -2.5, 2.5) + 0.06 * _flecken(orte), (42, 31, 19), (184, 158, 118))
    if h > 8:
        saum = (h - 3 - (rauschen((1, b), 4, 23)[0] * 3)).astype(int)
        farbe[np.arange(h)[:, None] > saum[None]] *= 0.62
        farbe[:2] *= 0.72
    moos = np.clip(_flecken(orte * 1.5 + 40) - 0.62, 0, 0.3)[..., None] * 2.0
    return farbe * (1 - moos) + np.array([84, 84, 46]) * moos


def feuer(f, orte, rng):
    """Blick in den Ofen: Glutbett, Flammen, dunkle Decke"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b]
    u, v = np.abs((x + 0.5) / b * 2 - 1), (y + 0.5) / h
    zunge = 0.62 - 0.30 * rauschen((1, b), 6, 7)[0] * (1 - u ** 2)
    wert = np.clip((v - zunge + 0.35) * 1.5, 0, 1) * (1 - 0.35 * u ** 2)
    farbe = einfaerben(np.clip(wert * 1.15, 0, 1), (70, 18, 6), (252, 190, 70))
    farbe[(v > 0.52) & (wert > 0.72) & (u < 0.7)] = (252, 226, 130)
    kohle = (v > 0.80) & (rauschen((h, b), 4, 9) > 0.52)
    farbe[kohle] = (62, 16, 6)
    return farbe


def kohlen(f, orte, rng):
    """Kohlen, dazwischen Glut"""
    wert = rauschen((f.h, f.b), 4, int(rng.integers(1 << 30)))
    farbe = einfaerben(wert, (14, 14, 16), (84, 84, 84))
    farbe[wert > 0.62] = (216, 88, 16)
    farbe[wert > 0.76] = (248, 184, 64)
    return farbe


def kohle(f, orte, rng):
    return einfaerben(0.15 + 0.75 * rauschen((f.h, f.b), 4, int(rng.integers(1 << 30))), (10, 12, 14), (88, 96, 102))


def korb(f, orte, rng):
    """Weidengeflecht"""
    y, x = np.mgrid[0:f.h, 0:f.b]
    farbe = einfaerben(0.55 + 0.22 * ((x // 3 + y // 3) % 2) + np.zeros((f.h, f.b)), (52, 32, 16), (184, 138, 88))
    farbe[y % 3 == 2] *= 0.72
    return farbe


def _hufeisen(farbe, mx, my, r, ton=STAHL, dunkel=STAHL_DUNKEL):
    h, b = farbe.shape[:2]
    y, x = np.mgrid[0:h, 0:b]
    u, v = (x - mx) / r, (y - my) / r
    unten = v > 0.15
    weit = np.where(unten, np.abs(u) + 0.16 * (v - 0.15), np.hypot(u, v - 0.15))
    da = (weit > 0.56) & (weit < 0.98) & (v < 1.05) & (v > -1)
    rand = (weit > 0.48) & (weit < 1.10) & (v < 1.14)
    farbe[rand] = (12, 14, 16)
    farbe[da] = ton
    farbe[da & (weit > 0.80)] = dunkel
    for a in np.radians((200, 235, 305, 340)):
        px, py = int(mx + 0.77 * r * np.cos(a)), int(my + 0.15 * r + 0.77 * r * np.sin(a))
        farbe[max(py, 0):py + 1, max(px, 0):px + 1] = (12, 14, 16)
    return rand


def schmiedeschild(f, orte, rng):
    """Schild des Schmieds: Hufeisen zwischen Hammer und Zange"""
    h, b = f.h, f.b
    farbe = einfaerben(np.full((h, b), 0.40), (52, 24, 16), (150, 80, 56))
    if min(h, b) < 20:
        return farbe
    for y in range(0, h, 11):
        farbe[y] *= 0.8
    _hufeisen(farbe, b / 2 - 0.5, h * 0.50, h * 0.36)
    hammer = ["".join(z * 2 for z in zeile) for zeile in WAREN["hammer"] for _ in (0, 1)]
    for x0, spiegeln in ((int(b * 0.05), False), (int(b * 0.95) - 24, True)):
        _bild(farbe, x0, (h - 26) // 2, [z[::-1] for z in hammer] if spiegeln else hammer, WARENTOENE)
    farbe[[0, 1, h - 1, h - 2]] = farbe[:, [0, 1, b - 1, b - 2]] = (56, 64, 72)
    return farbe


def hufeisen(f, orte, rng):
    bild = np.zeros((f.h, f.b, 4))
    farbe = np.zeros((f.h, f.b, 3))
    da = _hufeisen(farbe, f.b / 2 - 0.5, f.h * 0.50, f.h * 0.42, (120, 130, 136), (68, 76, 82))
    bild[..., :3], bild[..., 3] = farbe, da
    return bild


def schmied_a() -> Haus:
    """Schmiede: grobes Haus aus Feldsteinen mit dickem Reetdach, das rechts über die offene Werkstatt weiterläuft; darin der
    Schmelzofen mit rundem Schlot, davor Amboss, Löschfass und Kohlenkorb; links die Tür unter dem Hufeisenschild"""
    h = Haus("schmied_a", 127)
    w = balken
    M = (feldmauer, "findling")
    F = (findling, "findling")
    mitte, first, knick = -30.0, 80.0, 20.0
    dach = lambda s: first - 0.9 * abs(s - mitte) if s <= knick else first - 0.9 * (knick - mitte) - 0.36 * (s - knick)
    vorn, hinten = Seite(h, "n", 66, w), Seite(h, "s", 78, w)
    links, rechts = Seite(h, "o", 78, w), Seite(h, "w", 80, w)
    o = lambda s, y, z: (-s, y, z)

    # ---- Reetdach in Lagen, leicht durchhängend und krumm
    z0, z1 = -80.0, 88.0
    zs = np.linspace(z0, z1, 8)
    krumm = lambda s, z: 0.8 * np.sin(z * 0.07 + s * 0.05) - 2.4 * (1 - ((z - 4) / 84) ** 2)
    ober = lambda s, z: dach(s) + krumm(s, z)
    for lagen in ((mitte, -44, -58, -72, -87), (mitte, -14, 3, knick, 38, 55, 72, 89)):
        v = 1 if lagen[1] > mitte else -1
        for a, b in zip(zs, zs[1:]):
            for s0, s1 in zip(lagen, lagen[1:]):
                dick = 2.6 if s1 != lagen[-1] else 1.6
                e = [o(s0, ober(s0, a), a), o(s0, ober(s0, b), b), o(s1, ober(s1, b) + dick, b), o(s1, ober(s1, a) + dick, a)]
                h.aussen(e, (0, 1, 0), reet, "reet", schatten=0.7)
                tiefer = 0.0 if s1 != lagen[-1] else -6.0
                h.aussen([e[3], e[2], o(s1, ober(s1, b) + tiefer, b), o(s1, ober(s1, a) + tiefer, a)], (-v, 0, 0), reet, "reet")
                h.aussen([o(s0, ober(s0, a) - 6, a), o(s0, ober(s0, b) - 6, b), o(s1, ober(s1, b) - 6, b), o(s1, ober(s1, a) - 6, a)], (0, -1, 0), w, "balken")
            h.aussen([o(mitte, ober(mitte, a) + 4, a), o(mitte, ober(mitte, b) + 4, b), o(mitte + 8 * v, ober(mitte + 8 * v, b) + 3, b), o(mitte + 8 * v, ober(mitte + 8 * v, a) + 3, a)],
                (0, 1, 0), reet, "reet", schatten=0.3)
        for s0, s1 in zip(lagen, lagen[1:]):
            for z, nach in ((z0, -1), (z1, 1)):
                h.aussen([o(s0, ober(s0, z) + 1.5, z), o(s1, ober(s1, z) + 2.2, z), o(s1, ober(s1, z) - 6, z), o(s0, ober(s0, z) - 6, z)], (0, 0, nach), reet, "reet")

    # ---- Mauern
    def giebel(seite, s0, s1, zu):
        """Wand bis unters Dach; `zu` rechnet die Lage auf der Wand in die Lage unter dem Dach um"""
        oben = max(dach(zu(s0)), dach(zu(s1)), first if min(zu(s0), zu(s1)) < mitte < max(zu(s0), zu(s1)) else -99) - 4
        teil = lambda s, y: ((s - s0) / (s1 - s0), (oben - y) / (oben - BODEN))
        spitze = [teil(zu(mitte) if zu(1) == 1 else -mitte, oben)] if min(zu(s0), zu(s1)) < mitte < max(zu(s0), zu(s1)) else []
        seite.flaeche(s0, s1, BODEN, oben, *M, umriss=[teil(s0, dach(zu(s0)) - 4)] + spitze + [teil(s1, dach(zu(s1)) - 4), (1, 1), (0, 1)])
    giebel(vorn, -78, 18, lambda s: s)
    giebel(hinten, -18, 78, lambda s: -s)
    giebel(hinten, -80, -18, lambda s: -s)
    links.flaeche(-78, 66, BODEN, dach(-78) - 4, *M)
    innen = Seite(h, "w", 18, w)                          # Hauswand in der Werkstatt
    innen.flaeche(-66, 20, BODEN, dach(18) - 4, *M)
    rueck = Seite(h, "n", -20, w)
    giebel(rueck, 18, 80, lambda s: s)
    rechts.flaeche(20, 78, BODEN, dach(80) - 4, *M)
    # niedrige Mauer rechts, mit losen Decksteinen
    h.quader((-82, BODEN, -62), (-72, -34, 20), *M, ohne="us")
    zug = np.random.default_rng(3)
    z = -64.0
    while z < 16:
        lang = float(zug.uniform(10, 16))
        h.quader((-83.4, -34, z), (-70.8, -30.5 + float(zug.uniform(0, 3.5)), min(z + lang, 20) - 0.6), *F, ohne="u")
        z += lang
    # Ecken aus dicken, ungleichen Findlingen
    for seite, ende, innenrichtung, hoch in ((vorn, -78, 1, 30), (vorn, 18, -1, 28), (links, 66, -1, 30), (links, -78, 1, 30), (hinten, 78, -1, 30), (hinten, -80, 1, 6), (rechts, 78, -1, 6)):
        y = BODEN
        while y < hoch - 6:
            dick, lang, aus = float(zug.uniform(9, 14)), float(zug.uniform(9, 19)), float(zug.uniform(1.2, 2.8))
            s0, s1 = sorted((ende - innenrichtung * 1.6, ende + innenrichtung * lang))
            seite.kasten(s0, s1, y + 0.3, min(y + dick, hoch) - 0.3, 0, aus, *F)
            y += dick
    # Pfetten schauen aus dem Giebel
    for s in (-74, -52, mitte, -8, 13):
        y = dach(s) - 10.5
        vorn.kasten(s - 3, s + 3, y - 3, y + 3, 0, 11.5, w, "balken", ohne="", vorn=(stirnholz, "stirn"))
    vorn.balken(-74, 28.6, 14, 30.4, dick=5.5, tief=3.0, enden=True)

    # ---- Tür, Schild, Fenster
    m = -48.0
    vorn.flaeche(m - 14, m + 14, -57, -1, tuer, "tuerbild", aus=0.6)
    vorn.balken(m - 17.4, BODEN + 1, m - 16.6, 1, dick=7, tief=4.0)
    vorn.balken(m + 16.6, BODEN + 1, m + 17.6, 1, dick=7, tief=4.0)
    vorn.balken(m - 23, 1.6, m + 23, 3.0, dick=6, tief=5.4, enden=True)
    vorn.kasten(m - 19, m + 19, BODEN, -56.8, 0, 11, *F, ohne="u")
    vorn.kasten(m - 23, m + 23, 7, 27, 2.6, 4.4, balken_rot, RB, ohne="", vorn=(schmiedeschild, "waffen"))
    _gastfenster(vorn, -6, 7.5, -23, -1)
    _gastfenster(vorn, mitte, 6.5, 39, 52, scheiben=(2, 2))
    s = -22.0
    vorn.kasten(s - 0.6, s + 0.6, 2, 3.2, 0, 8, eisen, "eisen")
    vorn.kasten(s - 2.4, s + 2.4, -8, 2, 3.6, 8.4, laterne, "lampe", ohne="ou")
    vorn.kasten(s - 3, s + 3, 1.4, 2.6, 3.0, 9.0, eisen, "eisen", ohne="")

    # ---- Werkstatt: Pfosten und Tragbalken
    vorn.balken(16, dach(16) - 11.5, 86, dach(86) - 9, dick=6, tief=5, enden=True)
    for x, z, y in ((-78, -68.5, dach(78) - 10), (-20.5, -68.5, dach(20.5) - 11)):
        _saeule(h, x, z, ((BODEN, 4.4), (BODEN + 20, 3.6), (y - 14, 3.4), (y, 4.0)), maler=w, rampe="balken", seiten=7)
    vorn.balken(76, -18, 64, dach(64) - 11, dick=4, tief=4)
    for s in (34, 45, 56):
        y = dach(s) - 13.5
        vorn.kasten(s - 0.4, s + 0.4, y - 3.4, y, 5, 5.8, eisen, "eisen")
        vorn.flaeche(s - 3.8, s + 3.8, y - 11, y - 3, hufeisen, "eisen", aus=5.4, schnitt=True, schatten=0)

    # ---- Schmelzofen mit rundem Schlot
    x, z, m = -47.0, -8.0, 47.0
    ringe = ((BODEN, 27.5), (-38, 25.5), (-8, 21), (20, 17), (58, 14.6), (108, 12.4), (112, 14.6), (118, 14.0))
    _saeule(h, x, z, ringe, maler=rundmauer(x, z, 20.0), rampe="findling", seiten=12)
    kranz = [(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 12, endpoint=False)]
    h.aussen([(x - 14, 118, z - 14), (x + 14, 118, z - 14), (x + 14, 118, z + 14), (x - 14, 118, z + 14)], (0, 1, 0), kohle, "eisen", umriss=kranz)
    ofen = Seite(h, "n", 37, w)
    r0, kaempfer, sohle = 11.5, -26.0, -41.0
    hoch = kaempfer + r0 - sohle
    bogen = [(0.5 + 0.5 * np.cos(a), (r0 - r0 * np.sin(a)) / hoch) for a in np.linspace(np.pi, 0, 10)]
    ofen.flaeche(m - r0, m + r0, sohle, kaempfer + r0, feuer, "feuer", aus=0, umriss=bogen + [(1, 1), (0, 1)], schatten=0)
    _bogenring(ofen, m, kaempfer, r0, r0 + 6.5, 3.4, unten=sohle, teile=7, hinten=-14, stein=F)
    ofen.kasten(m - 20, m + 20, BODEN, sohle - 2.4, -14, 10, *M, ohne="u")
    ofen.kasten(m - 21.5, m + 21.5, sohle - 2.4, sohle, -14, 11.5, *F)
    h.aussen([ofen.ort(s, sohle + 0.4, a) for s, a in ((m - 10, 0), (m + 10, 0), (m + 10, 8), (m - 10, 8))], (0, 1, 0), kohlen, "feuer", schatten=0)
    ofen.flaeche(m - 7, m + 7, -57, -47, feuer, "feuer", aus=10.4, schatten=0, umriss=[(0, 0.4), (0.25, 0), (0.75, 0), (1, 0.4), (1, 1), (0, 1)])

    # ---- Amboss auf dem Holzklotz, mit Hammer
    x, z = -66.0, -68.0
    _saeule(h, x, z, ((BODEN, 8.0), (-45, 7.2)), maler=fass, rampe="stirn", seiten=8)
    h.aussen([(x - 7.2, -45, z - 7.2), (x + 7.2, -45, z - 7.2), (x + 7.2, -45, z + 7.2), (x - 7.2, -45, z + 7.2)], (0, 1, 0), fass, "stirn",
        umriss=[(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 8, endpoint=False)])
    E = (eisen, "eisen")
    h.quader((x - 5.5, -45, z - 3.6), (x + 5.5, -42, z + 3.6), *E, ohne="u")
    h.quader((x - 3, -42, z - 2.2), (x + 3, -38, z + 2.2), *E, ohne="tu")
    h.quader((x - 7, -38, z - 3.4), (x + 6, -32.5, z + 3.4), *E)
    spitze = (x + 14, -33.4, z)                           # Horn
    for a, b, nach in (((x + 6, -32.5, z - 3.2), (x + 6, -32.5, z + 3.2), (0, 1, 0)), ((x + 6, -32.5, z - 3.2), (x + 6, -37, z - 1.5), (0, 0, -1)), ((x + 6, -32.5, z + 3.2), (x + 6, -37, z + 1.5), (0, 0, 1)), ((x + 6, -37, z - 1.5), (x + 6, -37, z + 1.5), (0, -1, 0))):
        h.aussen([a, b, spitze, spitze], nach, *E, umriss=[(0, 0), (1, 0), (0.5, 1)])
    h.quader((x - 5, -32.5, z - 2.4), (x - 1.5, -29.4, z + 2.4), *E, ohne="u")
    h.quader((x - 1.5, -31.6, z - 0.7), (x + 8, -30.2, z + 0.7), w, "balken")

    # ---- Löschfass, Kohlenkörbe, Holz
    _fass(h, -30, -66, 7.0, 20)
    for x, z, dick, hoch in ((-6, -80, 8.0, 14), (9, -83, 6.4, 11)):
        _saeule(h, x, z, ((BODEN, dick * 0.82), (BODEN + hoch * 0.6, dick), (BODEN + hoch, dick * 0.96)), maler=korb, rampe="stirn", seiten=8)
        h.aussen([(x - dick, BODEN + hoch - 0.6, z - dick), (x + dick, BODEN + hoch - 0.6, z - dick), (x + dick, BODEN + hoch - 0.6, z + dick), (x - dick, BODEN + hoch - 0.6, z + dick)], (0, 1, 0), kohle, "eisen",
            umriss=[(0.5 + 0.49 * np.cos(a), 0.5 + 0.49 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 8, endpoint=False)])
    _fass(h, 74, -80, 7.5, 22)

    # ---- Seiten und Rückwand
    for s in (-40, 26):
        _gastfenster(links, s, 7.5, -23, -1)
        links.balken(s - 15, 4.5, s + 15, 5.2, dick=5, tief=4.2, enden=True)
    _gastfenster(hinten, 48, 7.5, -23, -1)
    _gastfenster(hinten, 0, 7.5, -23, -1)
    _gastfenster(hinten, -mitte, 6.5, 36, 49, scheiben=(2, 2))
    return h


# ---- Heiler

holz_hell = holz((70, 48, 28), (186, 148, 102), (96, 88, 56), 0.9, 0.05, 0.12)


def holzschindeln(f, orte, rng):
    """Dach aus gespaltenen Holzschindeln: versetzte Reihen, Maserung aus der Fotovorlage"""
    n = f.normale
    lage = orte[..., 2] if abs(n[0]) > abs(n[2]) else orte[..., 0]
    hang = orte[..., 1] * 1.58 / 9.0 + 50
    reihe = np.floor(hang)
    v = hang - reihe                                      # 0 = untere Kante der Schindel
    u = lage / 5.4 + 0.5 * (reihe % 2) + 0.23 * np.sin(reihe * 2.7) + 60
    nummer = np.floor(u)
    zahl = np.abs(np.sin(nummer * 12.9898 + reihe * 78.233) * 43758.5453) % 1
    maser = kacheln(helligkeit(foto("balken", 60)), f.b, f.h, int(rng.integers(90)), int(rng.integers(90))).T
    farbe = einfaerben(0.62 + 0.15 * (zahl - 0.5) + 0.06 * maser + 0.07 * _flecken(orte), (48, 34, 24), (164, 128, 96))
    farbe[(u - nummer) < 0.11] *= 0.66
    farbe[v < 0.16 + 0.10 * (zahl - 0.5)] *= 0.62
    moos = np.clip(_flecken(orte * 1.5 + 11) - 0.62, 0, 0.3)[..., None] * 2.0
    return farbe * (1 - moos) + np.array([84, 84, 46]) * moos


def reisig(f, orte, rng):
    """Storchennest: lauter kurze Zweige, meist waagerecht"""
    h, b = f.h, f.b
    farbe = einfaerben(np.full((h, b), 0.12), (52, 32, 16), (196, 156, 98))
    for _ in range(max(6, h * b // 7)):
        x, y, lang, steig = rng.integers(b), rng.integers(h), int(rng.integers(4, 10)), rng.uniform(-0.5, 0.5)
        ton = einfaerben(np.array([[rng.uniform(0.25, 0.95)]]), (52, 32, 16), (196, 156, 98))[0, 0]
        for i in range(lang):
            j = int(y + i * steig)
            if x + i < b and 0 <= j < h:
                farbe[j, x + i] = ton
    return farbe


def einfarbig(ton):
    """Eine Farbe mit wenig Licht von oben (Gefieder, Schnabel, Leinen)"""
    def malen(f, orte, rng):
        return np.array(ton, float) * (0.94 + 0.08 * np.clip(f.normale[1], -1, 1) + 0.03 * (rng.random((f.h, f.b)) - 0.5))[..., None]
    return malen


def leinenbinde(f, orte, rng):
    """Leinenstreifen zum Trocknen, Falten senkrecht"""
    farbe = einfaerben(0.80 + 0.22 * (rauschen((1, f.b), 3, int(rng.integers(1 << 30)))[0][None] - 0.5) + np.zeros((f.h, f.b)), (112, 104, 86), (240, 234, 216))
    farbe[-2:] *= 0.86
    return farbe


def _strecke(x, y, x0, y0, x1, y1):
    """Abstand jedes Bildpunkts von der Strecke (x0, y0) – (x1, y1)"""
    t = np.clip(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1)
    return np.hypot(x - x0 - t * (x1 - x0), y - y0 - t * (y1 - y0))


def heilerschild(f, orte, rng):
    """Schild des Heilers: goldene Strahlen mit Löffeln wie am Zeichen des Originals, darunter eine offene helfende Hand"""
    h, b = f.h, f.b
    y, x = np.mgrid[0:h, 0:b] + 0.5
    farbe = einfaerben(0.5 + 0.16 * _flecken(orte), (22, 40, 22), (62, 92, 50))
    if min(h, b) < 20:
        return farbe
    e = h / 40.0
    mx, my = b / 2, h * 0.70
    strecke = lambda *a: _strecke(x, y, *a)
    for w in np.radians((-78, -52, -26, 0, 26, 52, 78)):
        weit = (24 + 7 * abs(np.sin(w))) * e
        ex, ey = mx + weit * np.sin(w), my - weit * np.cos(w)
        d = np.minimum(strecke(mx, my, ex, ey) - 0.9 * e, np.hypot(x - ex, y - ey) - 2.9 * e)
        farbe[d < 1.0] = (112, 72, 12)
        farbe[d < 0] = (200, 148, 40)
        farbe[np.hypot(x - ex + 0.7 * e, y - ey + 0.7 * e) < 1.5 * e] = (248, 224, 136)
    # Hand: Ballen, vier Finger, Daumen
    d = np.hypot((x - mx) / 1.0, (y - my - 2 * e) / 1.1) - 6.4 * e
    for x0, y0, x1, y1, r in ((-4.6, -1, -6.4, -12, 1.55), (-1.6, -2, -2.1, -15, 1.65), (1.6, -2, 2.0, -14.5, 1.65), (4.6, -1, 5.8, -11, 1.5), (5, 4, 10.6, -3, 1.7)):
        d = np.minimum(d, strecke(mx + x0 * e, my + y0 * e, mx + x1 * e, my + y1 * e) - r * e)
    farbe[d < 1.3] = (40, 28, 18)
    farbe[d < 0] = (236, 226, 202)
    farbe[(d < 0) & (d > -1.1) & (x > mx - 3 * e)] = (196, 178, 146)
    farbe[[0, 1, h - 1, h - 2]] = farbe[:, [0, 1, b - 1, b - 2]] = (160, 108, 24)
    farbe[0] = farbe[:, 0] = (232, 188, 72)
    return farbe


def salbenregal(f, orte, rng):
    """Regal mit Salbentiegeln, Fläschchen und aufgerollten Binden"""
    h, b = f.h, f.b
    farbe = einfaerben(np.full((h, b), 0.22), (28, 16, 8), (128, 88, 50))
    zug = np.random.default_rng(8)
    for boden in (int(h * 0.33), int(h * 0.65), h - 3):
        links = 4
        while links < b - 8:
            art = int(zug.integers(3))
            if art == 0:                                  # Tiegel mit Tuch
                farbe[boden - 7:boden, links:links + 7] = (212, 204, 184)
                farbe[boden - 7:boden, links + 5:links + 7] = (164, 154, 132)
                farbe[boden - 5, links:links + 7] = (52, 72, 92)
                farbe[boden - 9:boden - 7, links:links + 7] = (168, 56, 40)
                breit = 7
            elif art == 1:                                # Fläschchen
                ton = np.array([(62, 92, 26), (52, 72, 92), (160, 108, 24)][int(zug.integers(3))], float)
                farbe[boden - 7:boden, links:links + 5] = ton
                farbe[boden - 6:boden - 1, links + 1] = ton + 70
                farbe[boden - 11:boden - 7, links + 2:links + 4] = ton * 0.8
                breit = 5
            else:                                         # Leinenrolle
                farbe[boden - 6:boden, links:links + 7] = (236, 228, 208)
                farbe[boden - 4:boden - 2, links + 2:links + 5] = (164, 150, 122)
                farbe[boden - 1, links:links + 7] = (180, 170, 146)
                breit = 7
            links += breit + int(zug.integers(2, 4))
        farbe[boden:boden + 3] = (110, 62, 40)
        farbe[boden] = (158, 92, 64)
    return farbe


def _rohr(h: Haus, punkte, maler, rampe, seiten=6):
    """Körper entlang einer Linie: ((x, y, z), Halbmesser) der Reihe nach, Enden spitz oder offen"""
    ringe = []
    for i, (p, r) in enumerate(punkte):
        a, b = np.array(punkte[max(i - 1, 0)][0], float), np.array(punkte[min(i + 1, len(punkte) - 1)][0], float)
        d = (b - a) / np.linalg.norm(b - a)
        q = np.array([0.0, 0.0, 1.0]) if abs(d[2]) < 0.9 else np.array([1.0, 0.0, 0.0])
        q -= d * (q @ d)
        q /= np.linalg.norm(q)
        k = np.cross(d, q)
        ringe.append([np.array(p, float) + max(r, 0.05) * (np.cos(w) * q + np.sin(w) * k) for w in np.arange(seiten) * 2 * np.pi / seiten])
    for i, (r0, r1) in enumerate(zip(ringe, ringe[1:])):
        achse = (np.array(punkte[i][0], float) + np.array(punkte[i + 1][0], float)) / 2
        for k in range(seiten):
            e = [r0[k], r0[(k + 1) % seiten], r1[(k + 1) % seiten], r1[k]]
            h.aussen([tuple(p) for p in e], np.mean(e, 0) - achse, maler, rampe, schatten=0.3)


def _storch(h: Haus, x, y, z):
    """Storch, steht auf (x, y, z) und schaut nach -x (von vorn gesehen nach rechts)"""
    weiss, schwarz, rot = (einfarbig(t) for t in ((236, 230, 214), (34, 32, 34), (196, 74, 36)))
    S = "storch"
    p = lambda dx, dy, dz=0.0: (x - dx, y + dy, z + dz)
    _rohr(h, ((p(-0.4, 0, -1.3), 0.55), (p(0.2, 11, -1.1), 0.7)), rot, S, 4)
    _rohr(h, ((p(1.0, 0, 1.3), 0.55), (p(0.2, 11, 1.1), 0.7)), rot, S, 4)
    _rohr(h, ((p(-7.5, 11.4), 1.0), (p(-4, 12.6), 3.4), (p(1, 14), 4.3), (p(5, 16.6), 3.2), (p(7, 20), 1.9), (p(6.8, 25), 1.5), (p(7.8, 28), 2.1), (p(10, 28.2), 1.2)), weiss, S, 7)
    _rohr(h, ((p(10, 28.2), 1.1), (p(18.5, 25.8), 0.1)), rot, S, 4)
    for v in (-1, 1):                                     # Schwungfedern
        h.aussen([p(-3, 15.4, v * 3.9), p(-12.5, 11.2, v * 1.2), p(-11.5, 9.4, v * 1.2), p(1, 11.6, v * 4.3)], (0, 0, v), schwarz, S, schatten=0.2)
    h.aussen([p(-3, 15.4, -3.9), p(-3, 15.4, 3.9), p(-12.5, 11.2, 1.2), p(-12.5, 11.2, -1.2)], (0, 1, 0), schwarz, S, schatten=0.2)
    for v in (-1, 1):
        h.aussen([p(8.0, 29.2, v * 2.0), p(9.0, 29.2, v * 1.8), p(9.0, 28.2, v * 1.9), p(8.0, 28.2, v * 2.1)], (0, 0, v), schwarz, S, schatten=0)


def heiler_a() -> Haus:
    """Heiler: Laubenhaus nach Art der Weichselniederung. Der weiß gekalkte Fachwerkgiebel ruht auf gedrechselten Säulen, in der
    Laube Bank, Salbenregal, Trage und Krücken; am Giebel das Schild mit der Hand, auf dem First ein Storchennest"""
    h = Haus("heiler_a", 131)
    w = balken_rot
    first, neigung = 82.0, 0.82
    hoehe = _dachteil(h, first, neigung, 0.0, (88, 88), -86, 86, False, 2.4, maler=holzschindeln, holz=w, rampe=RB, dachrampe="schindelholz")
    vorn, laube, hinten = Seite(h, "n", 76, w), Seite(h, "n", 38, w), Seite(h, "s", 76, w)
    ost, west = Seite(h, "o", 76, w), Seite(h, "w", 76, w)
    unter = lambda d: first - 3 - neigung * abs(d)
    b = lambda seite, *a, **mehr: seite.balken(*a, rampe=RB, **mehr)
    K, HB = (kalkputz, "putz"), (w, RB)

    # ---- Giebel vorn und hinten: unten gekalktes Fachwerk, oben Bretter
    traufe, kehl = unter(76), 38.0
    halb = (first - 3 - kehl) / neigung
    for seite, unten in ((vorn, 4.0), (hinten, BODEN)):
        teil = (kehl - traufe) / (kehl - unten)
        seite.flaeche(-76, 76, unten, kehl, *K, umriss=[(0.5 - halb / 152, 0), (0.5 + halb / 152, 0), (1, teil), (1, 1), (0, 1), (0, teil)])
        seite.flaeche(-halb, halb, kehl, first - 3, bretter_senk, RB, umriss=[(0.5, 0), (1, 1), (0, 1)])
        b(seite, -halb + 1, kehl, halb - 1, kehl, dick=5, tief=2.6)
        b(seite, -76, 7.5, 76, 7.5, dick=7, tief=3.0)
        for v in (-1, 1):
            b(seite, v * 73.4, 11, v * 73.4, traufe, dick=5, tief=2.2)
            b(seite, v * 52, 11, v * 52, unter(52) - 1, dick=4.6, tief=2.2)
            b(seite, v * 27, 11, v * 27, kehl - 2, dick=4.6, tief=2.2)
            b(seite, v * 55, 12, v * 63, unter(63) - 2, dick=3.8, tief=1.6)
            _gastfenster(seite, v * 39.5, 5.6, 16, 28, scheiben=(2, 2))
        _gastfenster(seite, 0, 6.0, 46, 58, scheiben=(2, 2))
    b(hinten, 0, 11, 0, kehl - 2, dick=4.6, tief=2.2)
    vorn.kasten(-22, 22, 11.5, 35.5, 2.6, 5.0, w, RB, ohne="", vorn=(heilerschild, "heilschild"))

    # ---- Seiten: Wand bis zur Laube, darüber läuft der Rähm durch
    for seite, s0, s1, l0, l1 in ((ost, -76, 38, 38, 76), (west, -38, 76, -76, -38)):
        seite.flaeche(s0, s1, BODEN, traufe, *K)
        seite.flaeche(l0, l1, 4, traufe, *K)
        b(seite, -76, 7.5, 76, 7.5, dick=7, tief=2.6)
        for s in np.linspace(s0 + 2.6, s1 - 2.6, 4):
            b(seite, s, -46, s, 4, dick=5, tief=2.0)
        m = (s0 + s1) / 2
        for v in (-1, 1):
            b(seite, m + v * 52, -45, m + v * 23, -28, dick=4, tief=1.5)
            b(seite, m + v * 54, -26, m + v * 20, -26, dick=4.4, tief=1.8)
            _gastfenster(seite, m + v * 37, 7.5, -22, 0)
        b(seite, m - 17, -26, m + 17, -26, dick=4.4, tief=1.8)
    for s in (-73.4, -26, 26, 73.4):
        b(hinten, s, -46, s, 4, dick=5, tief=2.0)
    b(hinten, -73, -26, 73, -26, dick=4.4, tief=1.8)
    for v in (-1, 1):
        b(hinten, v * 70, -45, v * 30, -28, dick=4, tief=1.5)
        _gastfenster(hinten, v * 50, 7.5, -22, 0)
    for seite, s0, s1 in ((laube, -76, 76), (hinten, -76, 76), (ost, -76, 38), (west, -38, 76)):
        seite.kasten(s0 - 1, s1 + 1, BODEN, -48, 0, 2.2, feldstein, "feldstein", ohne="u")

    # ---- Laube: Boden, Decke, Säulen
    h.quader((-80, BODEN, -82), (80, -56.5, -38), feldstein, "feldstein", ohne="us")
    h.aussen([(-76, 4, -76), (76, 4, -76), (76, 4, -38), (-76, 4, -38)], (0, -1, 0), bretter_senk, RB)
    for x in np.linspace(-60, 60, 5):
        h.quader((x - 2.4, 0.4, -73), (x + 2.4, 4, -38), *HB, ohne="tns")
    h.quader((-77, 1, -77.6), (77, 4.2, -70), *HB, ohne="t")
    for v in (-1, 1):
        h.quader((v * 77, 1, -70), (v * 70, 4.2, -38), *HB, ohne="tns")
    laube.flaeche(-76, 47, -48, 4, *K)
    laube.flaeche(47, 76, -48, 4, bretter_senk, RB)       # Bretter hinter Trage und Leinen
    saeulen = (-73, -12, 31.5, 73)
    ringe = ((-51.5, 2.7), (-49, 3.7), (-47, 2.6), (-39, 3.7), (-25, 3.2), (-14, 2.5), (-12.5, 3.7), (-10.5, 3.7), (-9, 2.7), (-6, 3.6))
    for s in saeulen:
        h.quader((-s - 4.6, -56.5, -77.8), (-s + 4.6, -51.5, -68.6), rotstein, "sandstein", ohne="u")
        _saeule(h, -s, -73.2, ringe, maler=w, rampe=RB)
        h.quader((-s - 4.2, -6, -77.4), (-s + 4.2, 1, -69), *HB, ohne="t")
        vorn.kasten(s - 3, s + 3, 4.6, 10.4, 3, 7, *HB, ohne="", vorn=(stirnholz, "stirn"))
    vor = Seite(h, "n", 72, w)
    for s, v in ((-73, 1), (-12, -1), (-12, 1), (31.5, -1), (31.5, 1), (73, -1)):
        b(vor, s + v * 3, -13, s + v * 14, 1, dick=4, tief=3.4, enden=True)
    for seite, s0, s1 in ((ost, 38, 70), (west, -70, -38)):   # Brüstung an den Schmalseiten
        seite.kasten(s0, s1, -36, -33, -5, -1, *HB, ohne="")
        seite.kasten(s0, s1, -53, -50.6, -4.4, -1.6, *HB, ohne="")
        for s in np.linspace(s0 + 4, s1 - 2, 5):
            seite.kasten(s - 1.2, s + 1.2, -50.6, -36, -4, -2, *HB, ohne="ou")

    # ---- Wand in der Laube: Tür, Fenster, Regal
    m = -36.0
    laube.flaeche(m - 14, m + 14, -56.4, -0.4, tuer, "tuerbild", aus=0.6)
    for v in (-1, 1):
        b(laube, m + v * 16.6, -56, m + v * 16.6, 0, dick=5.4, tief=3.6)
    b(laube, m - 19.4, 1.6, m + 19.4, 1.6, dick=4.0, tief=4.0, enden=True)
    laube.kasten(m - 18, m + 18, -56.5, -55.4, 0, 9, rotstein, "sandstein", ohne="u")
    _gastfenster(laube, 3, 7.5, -25, -3)
    laube.kasten(20, 43, -34, -3, 0, 4.0, *HB, ohne="", vorn=(salbenregal, "waren"))
    b(laube, 47, -46, 47, 2, dick=4.6, tief=1.8)
    b(laube, -73, -46, -73, 2, dick=4.6, tief=1.8)
    s = -16.0
    laube.kasten(s - 0.6, s + 0.6, -4, -2.8, 0, 8, eisen, "eisen")
    laube.kasten(s - 2.4, s + 2.4, -14, -4, 3.6, 8.4, laterne, "lampe", ohne="ou")
    laube.kasten(s - 3, s + 3, -4.6, -3.4, 3.0, 9.0, eisen, "eisen", ohne="")
    # Wartebank
    laube.kasten(-9, 45, -43, -40.8, 3, 13, *HB, ohne="")
    for s in (-5, 18, 41):
        laube.kasten(s - 1.4, s + 1.4, -56.5, -43, 5, 11.5, *HB, ohne="ou")

    # ---- Trage und Krücken lehnen an der Wand
    lehne = lambda s, y: laube.ort(s, y, 2.4 + 12 * (-6 - y) / 50)
    L = (leinenbinde, "storch")
    for s in (52, 70):
        _rohr(h, ((lehne(s, -56.3), 1.2), (lehne(s, -3), 1.2)), w, RB, 5)
    h.aussen([lehne(52, -9), lehne(70, -9), lehne(70, -49), lehne(52, -49)], laube.ort(0, 0, 60) - np.array(laube.ort(0, 0, 0)), *L)
    for s in (-68, -61):
        p = lambda ds, y: laube.ort(s + ds, y, 2.0 + 9 * (-10 - y) / 46)
        _rohr(h, ((p(0, -56.3), 0.9), (p(0, -36), 0.9)), holz_hell, "stirn", 5)
        for v in (-1, 1):
            _rohr(h, ((p(0, -36), 0.8), (p(v * 2.6, -17), 0.8)), holz_hell, "stirn", 4)
        _rohr(h, ((p(-3.6, -16.4), 1.3), (p(3.6, -16.4), 1.3)), L[0], "storch", 5)

    # ---- Waschschüssel auf dem Hocker, Eimer; Binden an der Leine
    x, z = -45.0, -64.0
    for dx in (-5, 5):
        for dz in (-5, 5):
            h.quader((x + dx - 1, -56.5, z + dz - 1), (x + dx + 1, -42, z + dz + 1), *HB, ohne="tu")
    h.quader((x - 7, -42, z - 7), (x + 7, -40, z + 7), *HB, ohne="")
    _saeule(h, x, z, ((-40, 3.6), (-37.6, 6.6), (-35.6, 7.6), (-35.4, 7.0)), maler=gold, rampe="lampe", seiten=10)
    rund = [(0.5 + 0.5 * np.cos(a), 0.5 + 0.5 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 10, endpoint=False)]
    h.aussen([(x - 7, -36.4, z - 7), (x + 7, -36.4, z - 7), (x + 7, -36.4, z + 7), (x - 7, -36.4, z + 7)], (0, 1, 0), wasser, "glas", umriss=rund)
    leine = Seite(h, "n", 64, w)
    leine.kasten(34, 70, -6.6, -6.0, 0, 0.6, *L, ohne="")
    for s, breit, lang in ((39, 4.4, 15), (45, 3.6, 11), (51, 4.6, 17), (57.5, 3.8, 12), (64, 4.6, 14)):
        leine.kasten(s - breit / 2, s + breit / 2, -6 - lang, -5.6, -0.3, 0.9, *L, ohne="")

    # ---- Schornstein, Nest und Storch
    h.quader((28, 48, 26), (43, 92, 40), feldstein, "feldstein", ohne="tu")
    h.quader((26.4, 92, 24.4), (44.6, 95, 41.6), rotstein, "sandstein")
    x, z = 0.0, -66.0
    _saeule(h, x, z, ((77, 7.0), (84, 12.0), (88, 13.0), (88.4, 10.5), (86.6, 4.0)), maler=reisig, rampe="stirn", seiten=10)
    zug = np.random.default_rng(6)
    for w0 in np.linspace(0, 2 * np.pi, 11, endpoint=False):  # abstehendes Reisig
        a, c = w0 + zug.uniform(-0.2, 0.2), w0 + zug.uniform(0.7, 1.1)
        y = float(zug.uniform(83.5, 88))
        _rohr(h, (((x + 11.4 * np.cos(a), y, z + 11.4 * np.sin(a)), 0.7), ((x + 14.6 * np.cos(c), y + zug.uniform(-2, 2.5), z + 14.6 * np.sin(c)), 0.4)), holz_hell, "stirn", 4)
    _storch(h, x + 1.0, 86.8, z)
    return h


HAEUSER = {"heiler_a": heiler_a, "schmied_a": schmied_a, "waffen_a": waffen_a, "kraeuter_a": kraeuter_a, "kraemer_a": kraemer_a, "herberge_a": herberge_a, "taverne_a": taverne_a, "tempel_a": tempel_a, "buergerhaus_f": buergerhaus_f, "buergerhaus_e": buergerhaus_e, "buergerhaus_a": buergerhaus_a, "buergerhaus_b": buergerhaus_b, "buergerhaus_c": buergerhaus_c, "buergerhaus_d": buergerhaus_d}


def pruefe_masse(alle):
    """Misst jede Tür und jedes Glasfenster aller Häuser nach; Exitcode 1 bei Abweichungen vom gemeinsamen Maß"""
    funde = 0
    for name, bauen in alle.items():
        for f in bauen().flaechen:
            breit, hoch = np.linalg.norm(f.ecken[1] - f.ecken[0]), np.linalg.norm(f.ecken[3] - f.ecken[0])
            if f.rampe in ("tuerbild", "wirtstor") or getattr(f.maler, "tor", False):
                erlaubt = (TUER, PORTAL, (PORTAL[0] / 2, PORTAL[1]))   # die Hälfte: Rathaus über zwei Felder
                gut = any(abs(breit - b) < 0.1 and abs(hoch - h) < 0.1 for b, h in erlaubt)
            elif f.rampe == "glasbild" and breit > 5:     # kleiner: Lüftungsluken
                gut = all(abs(x / s - round(x / s)) < 0.02 for x, s in ((breit, SCHEIBE[0]), (hoch, SCHEIBE[1])))
            else:
                continue
            if not gut:
                funde += 1
                print(f"{name}: {f.rampe} {breit:.1f} x {hoch:.1f} bei y = {min(p[1] for p in f.ecken):.1f}")
    print("Maße:", "in Ordnung" if not funde else f"{funde} Abweichungen")
    return int(funde > 0)


def main():
    from haeuser_abseits import HAEUSER as ABSEITS       # erst hier: die Module benutzen die Bausteine dieser Datei
    from haeuser_gelaende import HAEUSER as GELAENDE
    from haeuser_stadt import HAEUSER as STADT

    alle = HAEUSER | STADT | GELAENDE | ABSEITS
    if "--masse" in sys.argv:
        sys.exit(pruefe_masse(alle))
    # gebaut nach Originalen, die der Umwandler noch spiegelverkehrt ausgab: Türen und Ecken sitzen erst umgekehrt richtig
    umkehren = set(HAEUSER | STADT) | {"berg_ecke", "steg_ecke", "torgitter_a", "waldhaus_a", "hexenhaus_a"}
    for name in sys.argv[1:] or alle:
        haus = alle[name]()
        haus.gespiegelt = name in umkehren
        print(name, haus.schreiben())


if __name__ == "__main__":
    main()
