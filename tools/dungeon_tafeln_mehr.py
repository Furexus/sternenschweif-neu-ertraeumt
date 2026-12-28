"""Weitere Tafeln der Dungeons (Aufruf und Verzeichnis: tools/dungeon_tafeln.py): Mauerstücke, Gitter, Mechanik, Böden, Bilder, Figuren.

Tafeln mit `davor` sind ausgeschnitten und liegen im Spiel vor der eigenen Mauer bzw. auf dem eigenen Boden (`OwnDungeon.OVERLAYS`).
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter

from dungeon_grafik import ZIEL
import tafel as tafel_modul
from tafel import Tafel, foto, kreis, rechteck, strich, tafel

PI = np.pi


# --- Helfer ---------------------------------------------------------------------------------------------------------------------

def rauschen(t, gross, saat=3):
    r = gaussian_filter(np.random.default_rng(saat).random((t.n, t.b)), gross * t.d, mode="wrap")
    return (r - r.min()) / np.ptp(r)


def malen(t, maske, farbe, deck=1.0):
    """Farbe (Tupel oder Feld) mit Deckkraft in die Maske"""
    m = np.asarray(maske, float)[..., None] * deck
    t.farbe = t.farbe * (1 - m) + np.asarray(farbe, float) * m
    return t


def mauerwerk(t, stoff, reihe=11, lang=22, h=1.2, x0=0, y0=0, x1=None, y1=None, koerper=False, streu=0.12, fugen="schwarz", auf=0.0):
    """Steinlagen mit versetzten Stößen"""
    x1, y1 = x1 or t.w, y1 or t.h
    t.form(rechteck(x0, y0, x1, y1), fugen, 0, koerper=False, auf=auf)
    n = max(1, round((y1 - y0) / reihe))
    for j in range(n):
        a, b = y0 + (y1 - y0) * j / n, y0 + (y1 - y0) * (j + 1) / n
        x = x0 - (lang * 0.5 if j % 2 else 0)
        while x < x1 - 1:
            l = lang * t.rng.uniform(0.75, 1.25)
            p, q = max(x, x0), min(x + l, x1)
            if q - p > 1.5:
                t.form(rechteck(p + 0.4, a + 0.4, q - 0.4, b - 0.4), stoff, h * t.rng.uniform(0.7, 1.2), 1.3, auf, ton=t.rng.uniform(1 - streu, 1 + streu), koerper=koerper)
            x += l
    return t


def eigene_mauer(t, name):
    """Die eigene Mauer als Grund (erstes Feld ihrer Textur)"""
    a = Image.open(ZIEL / f"{name}.png").convert("RGB")
    a = a.crop((0, 0, a.width // 4, a.height)).resize((t.b, t.n), Image.LANCZOS)
    t.farbe = np.asarray(a, float).copy()
    t.alpha[:] = True
    return t


def knochen(t, x0, y0, x1, y1, b=3.0, auf=0.0, stoff="knochen"):
    t.form(strich(x0, y0, x1, y1, b * 0.8), stoff, b * 0.55, rund=True, auf=auf)
    for x, y in ((x0, y0), (x1, y1)):
        t.form(kreis(x, y, b * 0.72), stoff, b * 0.6, rund=True, auf=auf)
    return t


def schaedel(t, x, y, r, stoff=None, auf=0.0):
    return t.kopf("schaedel", x, y + r * 0.12, r * 2.15, r * 0.6 + auf, stoff, ton=0.95)


def gesicht(t, x, y, r, stoff, tiefe=None, maul=False, streng=False, hub=0.0):
    """Rohform eines Kopfs von vorn für `koepfe_bilder.py`; r = halbe Höhe, `maul`: aufgerissen, `streng`: gesenkte Brauen"""
    z = tiefe or r * 0.34
    t.huegel(x, y, r * 0.74, r, z, stoff)
    f = z / 10
    t.huegel(x, y + r * 0.72, r * 0.26, r * 0.2, 2.4 * f)                                     # Kinn
    for s in (-1, 1):
        t.huegel(x + s * r * 0.29, y - r * 0.08, r * 0.22, r * 0.14, -4.2 * f)                  # Augenhöhlen
        t.huegel(x + s * r * 0.30, y - r * 0.29, r * 0.28, r * 0.085, 3.0 * f, dreh=s * (-0.3 if streng else 0.14))
        t.huegel(x + s * r * 0.36, y + r * 0.24, r * 0.2, r * 0.16, 2.2 * f)                    # Wangen
        t.huegel(x + s * r * 0.24, y + r * 0.42, r * 0.05, r * 0.2, -1.6 * f, dreh=s * -0.5)
        t.huegel(x + s * r * 0.29, y - r * 0.08, r * 0.13, r * 0.07, 2.4 * f)
        auge = ((t.x - x - s * r * 0.29) / (r * 0.15)) ** 2 + ((t.y - y + r * 0.08) / (r * 0.065)) ** 2
        t.glanz = t.glanz * (1 - 0.5 * np.exp(-(auge - 1) ** 2 * 5)) * np.where(np.hypot(t.x - x - s * r * 0.29, t.y - y + r * 0.08) < r * 0.045, 0.45, 1)
        t.huegel(x + s * r * 0.1, y + r * 0.27, r * 0.08, r * 0.06, 2.0 * f)                    # Nasenflügel
    t.huegel(x, y + r * 0.04, r * 0.08, r * 0.3, 4.4 * f)
    t.huegel(x, y + r * 0.22, r * 0.11, r * 0.08, 2.6 * f)
    if maul:
        m = ((t.x - x) / (r * 0.33)) ** 2 + ((t.y - y - r * 0.52) / (r * 0.17)) ** 2
        t.hoehe -= 5 * f * np.exp(-m * m)
        t.glanz = t.glanz * np.where(m < 0.9, 0.25, 1)
        for k in np.linspace(-0.21, 0.21, 7):
            for oben in (0.41, 0.62):
                t.form(rechteck(x + k * r - r * 0.028, y + r * oben - r * 0.04, x + k * r + r * 0.028, y + r * oben + r * 0.04), "knochen", 0.2, auf=float(z * 0.72), koerper=False)
                m = t.maske(rechteck(x + k * r - r * 0.028, y + r * oben - r * 0.04, x + k * r + r * 0.028, y + r * oben + r * 0.04))
                t.glanz[m] = 0.62
    else:
        t.huegel(x, y + r * 0.45, r * 0.22, r * 0.045, 1.8 * f)
        t.huegel(x, y + r * 0.55, r * 0.17, r * 0.05, 1.8 * f)
        linie = np.exp(-((t.y - y - r * 0.5 - (0.04 * r if streng else -0.03 * r) * ((t.x - x) / (r * 0.25)) ** 2) / (r * 0.02)) ** 2) * (abs(t.x - x) < r * 0.25)
        t.glanz = t.glanz * (1 - 0.55 * linie)
    return t


def ranken(t, x0, y0, x1, y1, stoff, r=4.0, b=1.8, h=1.2, auf=0.0, n=None):
    """Wellenranke mit Voluten von links nach rechts"""
    n = n or max(2, round((x1 - x0) / (r * 4)))
    my, dx = (y0 + y1) / 2, (x1 - x0) / n
    a = (y1 - y0) / 2 - b
    xs = np.linspace(x0, x1, n * 6 + 1)
    t.linie([(x, my + a * 0.7 * np.sin((x - x0) / dx * PI)) for x in xs], b, stoff, h, auf)
    for k in range(n):
        s = 1 if k % 2 else -1
        cx, cy = x0 + dx * (k + 0.5), my + s * a * 0.15
        t.linie([(cx + np.cos(w) * a * 0.55 * (1 - w / 9), cy + s * np.sin(w) * a * 0.55 * (1 - w / 9)) for w in np.linspace(0, 6, 9)], b * 0.8, stoff, h, auf)
    return t


# --- Mauerstücke, Brunnen, Steine -----------------------------------------------------------------------------------------------

@tafel("f2brua", "f2brua2", "f2brui", "z1well1", "f1stat3", "f2bruo", "f3st02", "f3loch01", "k5fount2", "f2f01", "k2chimne")
def steinwerk(name):
    w, h, stoff, reihe, lang = {
        "f2brua": (87, 40, "stein", 10, 20), "f2brua2": (83, 40, "stein", 10, 20), "f2brui": (105, 40, "stein", 10, 20),
        "z1well1": (84, 40, "erdstein", 10, 21), "f1stat3": (104, 15, "sandstein", 15, 18), "f2bruo": (119, 10, "stein", 10, 17),
        "f3st02": (172, 12, "erdstein", 12, 20), "f3loch01": (68, 120, "erdstein", 13, 25), "k5fount2": (172, 120, "erdstein", 15, 27),
        "f2f01": (60, 40, "violett", 13, 20), "k2chimne": (84, 180, "dunkelstein", 14, 26)}[name]
    t = mauerwerk(Tafel(w, h, 100 + sum(map(ord, name))), stoff, reihe, lang, koerper=name in ("f2brua", "z1well1", "k5fount2"))
    if name == "z1well1":
        t.farbe *= 0.82
    if name in ("f2brua2", "f2brui"):
        nass = t.y > (19 if name == "f2brua2" else 24)
        malen(t, nass, t.farbe * (0.35, 0.8, 0.8), 0.75)
    if name == "f3loch01":
        t.farbe *= 0.7
    return t


@tafel("f2brub")
def brunnengrund(_):
    t = Tafel(84, 60, 111)
    x, y = t.rng.uniform(0, 84, 60), t.rng.uniform(0, 60, 60)
    t.form(rechteck(-1, -1, 85, 61), "schwarz", 0, koerper=False)
    ab = np.sort(np.stack([np.hypot(t.x - a, t.y - b) for a, b in zip(x, y)]), 0)
    t.form(None, "stein", 1.4, 1.5, maske=ab[1] - ab[0] > 0.9)
    t.farbe *= (0.22, 0.62, 0.62)
    return t


@tafel("k2daywo1", "k2daywo2", "k2daywo3", "k2daywo4", "z1altar1", "ph_sanc2", "ph_sanc3", "f3gold01")
def platte(name):
    w, h, stoff, ton = {"k2daywo1": (80, 80, "stein", 0.9), "k2daywo2": (44, 10, "gold", 0.75), "k2daywo3": (6, 48, "stein", 1.0),
                        "k2daywo4": (6, 48, "stein", 0.75), "z1altar1": (84, 45, "stein", 0.8), "ph_sanc2": (100, 64, "marmor", 1.0),
                        "ph_sanc3": (100, 10, "stein", 1.0), "f3gold01": (34, 26, "gold", 0.95)}[name]
    t = Tafel(w, h, 120 + sum(map(ord, name)), stoff)
    t.farbe *= ton
    if name == "k2daywo1":
        t.rahmen(0, 0, w, h, 3, stoff, 1.0)
    if name == "z1altar1":
        t.rahmen(0, 0, w, h, 5, stoff, 2.0)
        ranken(t, 9, 14, 75, 31, "stein", 5, 1.8, 1.2)
        for x in (26, 47, 58):                                               # getrocknetes Blut am Rand
            malen(t, t.maske(strich(x, 0, x + 1, 10 + x % 13, 5, 1.5)), (74, 10, 8), 0.75)
    return t


@tafel("z1altar2")
def altarplatte(_):
    t = Tafel(84, 84, 131, "stein")
    t.farbe *= 0.8
    t.rahmen(0, 0, 84, 84, 5, "stein", 1.2)
    t.form(kreis(42, 42, 21), "stein", 2.2, 2.0).form(kreis(42, 42, 16.5), "schwarz", 0.4, auf=0, koerper=False)
    m = np.hypot(t.x - 42, t.y - 42) < 16.2
    malen(t, m, np.array([128, 10, 10.0]) * (0.75 + 0.6 * rauschen(t, 3))[..., None])
    malen(t, np.hypot((t.x - 37) / 5, (t.y - 36) / 2.2) < 1, (214, 90, 80), 0.6)
    for a, l in ((0.6, 12), (2.4, 9), (4.2, 14)):
        malen(t, t.maske(strich(42 + np.cos(a) * 20, 42 + np.sin(a) * 20, 42 + np.cos(a) * (22 + l), 42 + np.sin(a) * (22 + l), 4, 1.5)), (92, 10, 8), 0.8)
    return t


@tafel("k2altar4")
def altarfries(_):
    t = Tafel(172, 15, 133, "blaustein")
    t.form(rechteck(0, 0, 172, 3), "gold", 1.2).form(rechteck(0, 12, 172, 15), "gold", 1.2)
    for k in range(11):
        x = 172 / 11 * (k + 0.5)
        t.form(rechteck(x - 5, 4, x + 5, 11), "gold", 1.0).form(rechteck(x - 3.4, 5.2, x + 3.4, 9.8), "rot", 1.6, 1.6, 1.0)
    return t


@tafel("k4altar")
def goldaltar(_):
    t = Tafel(172, 100, 134, "gold")
    t.farbe *= 0.72
    for y in (0, 34, 92):
        t.form(rechteck(0, y, 172, y + 7), "gold", 2.6, 1.6)
    for k in range(10):
        x = 8.6 + 17.2 * k
        t.form(kreis(x, 20, 6.4, 11), "gold", 3.0, rund=True).form(kreis(x, 14, 2.2, 3.4), "gold", 1.6, rund=True, auf=2.4, ton=1.1)
        t.form([(x + 6, 9), (x + 8.6, 30), (x + 11, 9)], "gold", 1.6)
    ranken(t, 4, 44, 168, 90, "gold", 9, 3.2, 2.4, n=5)
    for k in range(5):
        x = 4 + 32.8 * (k + 0.5)
        t.form(kreis(x, 66 + (3 if k % 2 else -3), 3.6), "rot", 2.6, rund=True)
    return t


@tafel("z3sarc")
def sarkophag(_):
    t = Tafel(140, 53, 135, "stein")
    t.farbe *= 0.86
    t.rahmen(0, 0, 140, 53, 5, "stein", 2.2)
    for s in (-1, 1):
        ranken(t, 70 + s * 18, 12, 70 + s * 62, 41, "stein", 7, 3.0, 2.2, n=2)
    schaedel(t, 70, 24, 11, "stein")
    return t


@tafel("z3shrine")
def schrein(_):
    t = Tafel(30, 15, 136, "gold").rahmen(0, 0, 30, 15, 2, "gold", 1.6)
    for k in range(6):
        t.form(rechteck(3.2 + 4 * k, 3.4, 6.2 + 4 * k, 11.6), "dunkelholz", 0.6, auf=-0.4, koerper=False)
    return t


# --- Gitter und Zäune (ausgeschnitten) --------------------------------------------------------------------------------------------

@tafel("k7ciste3")
def gitterfenster(_):
    t = Tafel(66, 92, 141, "schwarz").rahmen(0, 0, 66, 92, 7, "altes_eisen", 3.0)
    for y in (32, 60):
        t.form(rechteck(6, y - 2.5, 60, y + 2.5), "altes_eisen", 2.0, auf=0.6)
    for x in (20, 33, 46):
        t.form(strich(x, 6, x, 86, 4.4), "altes_eisen", 3.0, rund=True, auf=0.8)
    for x in (3.5, 62.5):
        for y in (4, 46, 88):
            t.nagel(x, y, 1.6, auf=3)
    t.flecken((130, 66, 24), 0.35, 0.6)
    return t


@tafel("ph_gate1")
def goldgitter(_):
    t = Tafel(148, 110, 142)
    for y in (10, 46, 82):
        t.form(strich(0, y, 148, y, 5), "gold", 2.4, rund=True)
    for x in (4, 39, 74, 109, 144):
        t.form(strich(x, 0, x, 100, 5), "gold", 2.8, rund=True, auf=0.6)
        t.form([(x - 4, 98), (x + 4, 98), (x, 110)], "gold", 2.8, auf=0.6)
        for y in (10, 46, 82):
            t.form(kreis(x, y, 5), "gold", 4.2, rund=True, auf=0.8)
    return t


@tafel("f1g01")
def wabengitter(_):
    t = Tafel(151, 98, 143)
    r = 9.0
    for j in range(-1, 8):
        for i in range(-1, 11):
            x, y = i * r * np.sqrt(3) + (j % 2) * r * np.sqrt(3) / 2, j * r * 1.5
            p = [(x + r * np.cos(PI / 6 + k * PI / 3), y + r * np.sin(PI / 6 + k * PI / 3)) for k in range(6)]
            for k in (0, 1, 2):
                t.form(strich(*p[k], *p[(k + 1) % 6], 2.2), "gold", 1.6, rund=True, koerper=False, ton=0.9)
    return t.rahmen(0, 0, 151, 98, 4, "gold", 2.2)


@tafel("f2gitt03")
def knochengitter(_):
    t = Tafel(42, 120, 144)
    for k in range(4):
        y = 6 + k * 27
        for s in (-1, 1):
            knochen(t, 21, y, 21 + s * 19, y + 13.5, 4)
            knochen(t, 21 + s * 19, y + 13.5, 21, y + 27, 4)
    for k in range(5):
        schaedel(t, 21, 5 + k * 27, 5.4, auf=1.5)
    return t


@tafel("k6fence")
def chorgitter(_):
    t = Tafel(172, 60, 145)
    for x in np.arange(6, 172, 10):
        t.form(strich(x, 9, x, 60, 2.4), "bronze", 1.8, rund=True)
        t.form([(x - 2.6, 9), (x, 0), (x + 2.6, 9), (x, 12)], "bronze", 1.8)
    for y in (16, 34, 56):
        t.form(rechteck(0, y - 1.6, 172, y + 1.6), "bronze", 2.0, auf=0.6)
    ranken(t, 0, 18, 172, 32, "bronze", 5, 1.7, 1.4, 0.6, n=10)
    return t


@tafel("z1box1")
def verschlag(_):
    t = Tafel(172, 120, 146)
    for x in np.linspace(6, 166, 7):
        t.form(rechteck(x - 5, t.rng.uniform(0, 7), x + 5, 120), "altholz", 2.0, stehend=True)
    for y in (16, 96):
        t.form([(0, y), (172, y + 2), (172, y + 14), (0, y + 13)], "altholz", 2.4, auf=2)
        for x in np.linspace(6, 166, 7):
            t.nagel(x, y + 7, 1.6, auf=4.4)
    return t


@tafel("k4slide")
def bohlengelaender(_):
    t = Tafel(172, 70, 147)
    for x in (10, 86, 162):
        t.form(rechteck(x - 8, 0, x + 8, 70), "eiche", 2.6, stehend=True)
    for y in (4, 44):
        t.form([(0, y), (172, y + 1), (172, y + 12), (0, y + 11)], "eiche", 2.6, auf=2.4)
        for x in (10, 86, 162):
            t.nagel(x, y + 5.5, 1.8, auf=5)
    return t


@tafel("k5wheel")
def rad(_):
    t = Tafel(92, 80, 148)
    p = lambda r, a: (46 + np.cos(a) * r * 1.14, 40 + np.sin(a) * r)
    for k in range(8):
        a = k * PI / 4
        t.form(strich(*p(6, a), *p(35, a), 4.4, 3.6), "eiche", 1.8)
    for k in range(16):
        a, b = k * PI / 8, (k + 1) * PI / 8 - 0.012
        t.form([p(39.5, a), p(39.5, b), p(33.5, b), p(33.5, a)], "eiche", 3.0, auf=0.6)
        t.nagel(*p(36.5, (a + b) / 2), 1.0, auf=3.6)
    t.form(kreis(46, 40, 8), "eisen", 3.0, auf=1).form(kreis(46, 40, 4), "eiche", 5, rund=True, auf=3)
    return t


@tafel("f01bush")
def strauch(_):
    t = Tafel(66, 58, 149)
    for _k in range(420):
        w, r = t.rng.uniform(0, 2 * PI), np.sqrt(t.rng.random())
        x, y, a = 33 + np.cos(w) * r * 30, 31 + np.sin(w) * r * 27, t.rng.uniform(0, 2 * PI)
        l = t.rng.uniform(3, 5)
        q = np.array([(np.cos(a), np.sin(a)), (-np.sin(a), np.cos(a))])
        t.form([np.array([x, y]) + q[0] * u * l + q[1] * v * l for u, v in ((-1, 0), (0, 0.45), (1, 0), (0, -0.45))], "gruen", 1.0, auf=t.rng.uniform(0, 3), koerper=False, ton=t.rng.uniform(0.55, 1.25) * (1.15 - 0.4 * y / 58))
    return t


def _wasser(w, h, saat, tief, hell, deck=0.62):
    """Bewegtes Wasser, halb durchsichtig durch ein Punktraster wie im Original"""
    t = Tafel(w, h, saat, "schwarz", 1.0)
    r = 0.6 * rauschen(t, 5, saat) + 0.4 * rauschen(t, 1.6, saat + 1)
    kamm = np.exp(-((r - 0.5) / 0.022) ** 2) * (rauschen(t, 7, saat + 2) > 0.45)
    t.farbe = np.array(tief, float) * (0.6 + 0.8 * r)[..., None] + np.array(hell, float) * kamm[..., None] * 0.42
    muster = np.tile(np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]), (h // 4 + 1, w // 4 + 1))[:t.n, :t.b] / 16
    t.alpha = (muster < deck) | (kamm > 0.75)
    t.hoehe[:] = 0
    return t


tafel("z1water")(lambda _: _wasser(128, 128, 151, (22, 40, 92), (110, 150, 220)))


@tafel("f1wa01")
def spruehwasser(_):
    """Fontäne des Springbrunnens: einzelne Tropfen und kurze Fäden, dazwischen durchsichtig"""
    t = Tafel(84, 44, 152, "schwarz", 2.0)
    r = gaussian_filter(t.rng.random((t.n, t.b)), (0.5, 1.6))
    r = (r - r.min()) / np.ptp(r)
    t.farbe = np.array([34, 74, 98.0]) + np.array([150, 160, 150.0]) * np.clip((r - 0.55) * 2.6, 0, 1)[..., None]
    t.alpha = r > 0.60
    t.hoehe[:] = 0
    return t


tafel("f2wasser")(lambda _: _wasser(84, 84, 153, (12, 76, 80), (90, 190, 180)))


@tafel("k7ciste5")
def wasserstrahl(_):
    t = Tafel(30, 45, 154, "schwarz", 2.0)
    r = gaussian_filter(t.rng.random((t.n, t.b)), (9, 0.9))
    r = (r - r.min()) / np.ptp(r)
    t.farbe = np.array([46, 80, 150.0]) + np.array([150, 150, 105.0]) * (r ** 2)[..., None]
    t.alpha = abs(t.x - 15) < 7 + 5 * t.y / 45 + 5 * (r - 0.5)
    t.alpha &= (r > 0.28)
    t.hoehe[:] = 0
    return t


# --- Mechanik und Eisen ---------------------------------------------------------------------------------------------------------------

@tafel("k2lock")
def schlossplatte(_):
    t = Tafel(30, 40, 161, "altes_eisen").rahmen(0, 0, 30, 40, 3, "eisen", 1.8)
    t.form(kreis(15, 17, 7), "stahl", 1.6).form(kreis(15, 16, 3), "schwarz", 0.4, auf=1.4, koerper=False)
    t.form([(13.6, 17), (16.4, 17), (17.6, 27), (12.4, 27)], "schwarz", 0.4, auf=1.2, koerper=False)
    for x, y in ((6, 6), (24, 6), (6, 34), (24, 34)):
        t.nagel(x, y, 1.5, auf=0.4)
    return t


def _hebel(t, x, y, unten, s=1.0):
    """Hebel im Eisenkasten; `unten`: umgelegt"""
    t.form(kreis(x, y, 9.5 * s, 13 * s), "eisen", 2.4, 1.6).form(kreis(x, y, 5.5 * s, 9 * s), "schwarz", 0.4, auf=1.6, koerper=False)
    z = 1 if unten else -1
    t.form(strich(x, y, x, y + z * 17 * s, 3.6 * s), "stahl", 3.4, rund=True, auf=1.6)
    t.form(rechteck(x - 11 * s, y + z * 18.5 * s - 4 * s, x + 11 * s, y + z * 18.5 * s + 4 * s), "eiche", 4.4, 2.4, 3)
    return t


tafel("k3lever1")(lambda _: _hebel(Tafel(24, 48, 162), 12, 32, False))
tafel("k3lever2")(lambda _: _hebel(Tafel(24, 48, 163), 12, 16, True))


@tafel("k3mecha1", "k3mecha2")
def hebel_mit_kurbel(name):
    t = _hebel(Tafel(60, 40, 164), 48, 25, False, 0.86)
    t.form(kreis(11, 21, 8), "eisen", 1.6).form(kreis(11, 21, 5.6), "schwarz", 0.4, auf=1.0, koerper=False)
    if name.endswith("2"):
        t.form(kreis(11, 21, 4.2), "stahl", 2.4, rund=True, auf=1)
        t.form(strich(11, 21, 26, 31, 4), "stahl", 2.0, auf=2).form(kreis(26, 32, 3.8), "eiche", 5, rund=True, auf=2.4)
    return t


@tafel("k4forge2")
def esse_lade(_):
    t = Tafel(32, 28, 165, "stein").rahmen(0, 0, 32, 28, 2.4, "eisen", 1.4)
    t.farbe *= 0.8
    t.linie([(11, 12), (13, 16), (19, 16), (21, 12)], 2.0, "stahl", 1.8, 0.4)
    return t


@tafel("k4forge3")
def zugkette(_):
    t = Tafel(10, 60, 166)
    for k in range(9):
        y = 3 + k * 5.4
        if k % 2:
            t.form(rechteck(4.2, y - 3, 5.8, y + 3), "eisen", 1.4, rund=True)
        else:
            t.linie([(3.4, y - 1.4), (3.4, y + 1.4), (6.6, y + 1.4), (6.6, y - 1.4), (3.4, y - 1.4)], 1.3, "stahl", 1.0)
    return t.linie([(1.6, 51), (8.4, 51), (8.4, 58), (1.6, 58), (1.6, 51)], 1.8, "eisen", 1.4)


@tafel("k4lorry1", "k4lorry2")
def lore(name):
    t = Tafel(164, 61, 167, "altes_eisen")
    t.farbe *= 0.92
    for y in (0, 40):
        t.form(rechteck(0, y, 164, y + 6), "eisen", 2.0)
    for x in np.linspace(4, 160, 5):
        t.form(rechteck(x - 3.5, 0, x + 3.5, 46), "eisen", 1.6, auf=0.4)
        for y in (3, 16, 30, 43):
            t.nagel(x, y, 1.5, auf=2.0)
    t.flecken((150, 72, 26), 0.55, 0.65, 10)
    if name.endswith("1"):                                                   # Räder, dazwischen frei
        t.alpha &= t.y < 46
        t.koerper = [k for k in t.koerper if k[0][:, 1].max() < 47]
        for x in (22, 82, 142):
            t.form(kreis(x, 50, 11), "eisen", 2.6).form(kreis(x, 50, 7), "altes_eisen", 0.6, auf=2.2, ton=0.6, koerper=False)
            t.form(kreis(x, 50, 3), "stahl", 2.6, rund=True, auf=2.4)
    return t


@tafel("k4track", davor=True)
def gleis(_):
    t = Tafel(172, 172, 168)
    for y in np.arange(17, 172, 34.4):
        s = t.rng.uniform(-2, 2, 4)
        t.form([(8 + s[0], y - 8), (164 + s[1], y - 8), (164 + s[2], y + 8), (8 + s[3], y + 8)], "eiche", 3.0, 1.6, ton=0.9)
    for x in (30, 142):
        t.form(rechteck(x - 7, 0, x + 7, 172), "eisen", 1.4, auf=3).form(rechteck(x - 3.4, 0, x + 3.4, 172), "stahl", 3.4, auf=4.2)
        for y in np.arange(17, 172, 34.4):
            for s in (-5.4, 5.4):
                t.nagel(x + s, y, 1.7, auf=4.4)
    return t


@tafel("k4wood", "z1well3", "f01holz1")
def pfosten(name):
    w, h, stoff = {"k4wood": (40, 172, "eiche"), "z1well3": (12, 60, "altholz"), "f01holz1": (9, 90, "eiche")}[name]
    return Tafel(w, h, 169).bretter(0, 0, w, h, 2 if w > 20 else 1, stoff, h=0.6)


def _stange(stoff):
    def bauen(name):
        quer = name[-1] in "124"
        t = Tafel(86 if quer else 8, 8 if quer else 86, 170)
        return t.form(rechteck(0, 0, t.w, t.h), stoff, 2.0, rund=True, koerper=False)
    return bauen


tafel("ph_coal1", "ph_coal4", "ph_coal5", "ph_coal6")(_stange("gold"))
tafel("ph_coal2")(_stange("kupfer"))


@tafel("k6plate", "k7plate", "ph_sanc1")
def druckplatte(name):
    if name == "ph_sanc1":
        t = Tafel(24, 15, 171, "gold").rahmen(0, 0, 24, 15, 2, "gold", 1.0)
        return t
    w, stoff = (80, "stein") if name[1] == "6" else (132, "tuch_rot")
    t = Tafel(w, w, 172, stoff)
    if name[1] == "6":
        t.farbe *= 0.85
        t.rahmen(0, 0, w, w, 5, stoff, 1.6)
        for y in (20, 60):                                                  # eingelassene Griffe
            t.form(rechteck(26, y - 5, 54, y + 5), "schwarz", 0.6, kerbe=True)
            t.form(strich(27, y, 53, y, 4), "eisen", 2.0, rund=True)
            for x in (26, 54):
                t.form(kreis(x, y, 5), "eisen", 2.4, rund=True)
    else:
        t.farbe = t.stoff(("fels", (50, 8, 4), (170, 34, 18), 0.18))
        t.rahmen(0, 0, w, w, 12, ("fels", (22, 4, 4), (92, 20, 12), 0.12), 2.0)
        ranken(t, 26, 40, 106, 92, ("fels", (50, 8, 4), (190, 50, 26), 0.12), 10, 4, 1.6, n=3)
    return t


@tafel("k2fpan1")
def feuerpfanne(_):
    t = Tafel(140, 70, 173, "kupfer")
    t.farbe *= (0.92, 0.62, 0.55)
    for y in (0, 58):
        t.form(rechteck(0, y, 140, y + 12), "kupfer", 1.6, koerper=False)
        t.farbe[(t.y >= y) & (t.y < y + 12)] *= (0.92, 0.66, 0.58)
    ranken(t, 4, 16, 136, 54, "bronze", 8, 3, 1.2, n=5)
    t.koerper = []
    return t


@tafel("k2fpan2")
def kohlehaufen(_):
    t = Tafel(100, 100, 174, "schwarz")
    p = t.rng.uniform(0, 100, (150, 2))
    ab = np.sort(np.stack([np.hypot(t.x - a, t.y - b) for a, b in p]), 0)
    t.form(None, "kohle", 2.6, 2.4, maske=ab[1] - ab[0] > 0.8)
    return t


@tafel("k4ore")
def erz(_):
    t = Tafel(120, 84, 175, "schwarz")
    p = t.rng.uniform(0, 1, (120, 2)) * (120, 84)
    d = np.stack([np.hypot(t.x - a, t.y - b) for a, b in p])
    ab, nr = np.sort(d, 0), d.argmin(0)
    for k, stoff in enumerate((("fels", (30, 28, 26), (138, 130, 120), 0.14), ("fels", (72, 20, 8), (206, 96, 36), 0.16), ("fels", (24, 24, 26), (104, 104, 108), 0.14))):
        t.form(None, stoff, 3, 2.4, maske=(ab[1] - ab[0] > 0.8) & (nr % 3 == k))
    t.hoehe += (nr % 5) * 0.5
    return t


@tafel("k7wall2")
def ziegelpfropf(_):
    t = mauerwerk(Tafel(132, 90, 176), ("fels", (40, 24, 6), (170, 116, 40), 0.13), 11.25, 26, 1.6, koerper=True)
    return t


# --- Auf der Mauer (ausgeschnitten, `davor`) --------------------------------------------------------------------------------------------

def _loch(t, punkte, rand="stein", dick=9, stoff="schwarz"):
    """Öffnung mit Kranz aus Steinen; `punkte`: Umriss im Uhrzeigersinn"""
    p = np.array(punkte, float)
    t.form(p, stoff, 0.3, koerper=False)
    m = p.mean(0)
    for a, b in zip(p, np.roll(p, -1, 0)):
        aus = lambda q: q + (q - m) / np.hypot(*(q - m)) * dick * t.rng.uniform(0.85, 1.15)
        if np.hypot(*(b - a)) > 1:
            t.form([a, b, aus(b), aus(a)], rand, 3.0, 1.4, ton=t.rng.uniform(0.82, 1.12))
    return t


@tafel("z1hearth", davor=True)
def herdloch(_):
    t = Tafel(172, 120, 181)
    p = np.concatenate([[(44 + 9.2 * k, 16) for k in range(10)], [(130, 16 + 12.4 * k) for k in range(1, 5)], [(44, 78 - 12.4 * k) for k in range(5)]])
    _loch(t, p, "erdstein", 8)
    t.form(rechteck(38, 74, 136, 82), "erdstein", 5, 2)
    malen(t, (t.y > 50) & t.maske(rechteck(46, 18, 130, 74)), (70, 22, 8), 0.4)
    return t


@tafel("z1wall2", "k7ciste2", davor=True)
def wandloch(name):
    x, y, r = (86, 58, 42) if name[0] == "z" else (86, 36, 25)
    t = _loch(Tafel(172, 120, 182), kreis(x, y, r, n=18), "erdstein" if name[0] == "z" else "stein", 9)
    if name[0] == "k":                                                       # Wasserspur unter dem Rohr
        malen(t, t.maske([(70, 62), (102, 62), (112, 120), (60, 120)]) & (rauschen(t, 3) > 0.45), (40, 60, 62))
        t.alpha |= t.maske([(70, 62), (102, 62), (112, 120), (60, 120)]) & (rauschen(t, 3) > 0.45)
    return t


@tafel("z1wall1", davor=True)
def wandnische(_):
    t = Tafel(172, 120, 183).form(rechteck(68, 40, 104, 80), "schwarz", 0.3, koerper=False).rahmen(68, 40, 104, 80, 6, "stein", 3.4)
    t.form(rechteck(82, 46, 90, 62), "eisen", 2.0, auf=0.4).form(rechteck(77, 58, 95, 66), "eisen", 2.6, auf=0.6)
    return t


@tafel("z3wall1", davor=True)
def schiessloecher(_):
    t = Tafel(172, 120, 184)
    for y in (22, 48, 72, 98):
        t.form(kreis(86, y, 9), "stein", 1.8, 2).form(kreis(86, y, 6), "schwarz", 0.3, auf=0.6, koerper=False)
    return t


@tafel("z2wall1", davor=True)
def blutzeichen(_):
    t = Tafel(172, 120, 185)
    blut = lambda *p: [t.form(strich(*a, *b, t.rng.uniform(2.4, 4)), "rot", 0.1, koerper=False, ton=0.62) for a, b in zip(p, p[1:])]
    blut(*[(86 + np.cos(w) * 34, 58 + np.sin(w) * 34) for w in np.linspace(0, 2 * PI, 22)])
    blut(*[(86 + np.cos(w) * 34, 58 + np.sin(w) * 34) for w in -PI / 2 + np.arange(6) * 4 * PI / 5])
    for x, y in ((20, 26), (150, 30), (24, 88), (148, 92)):
        for a in t.rng.uniform(0, 2 * PI, 3):
            blut((x, y), (x + np.cos(a) * 11, y + np.sin(a) * 11))
    for x in (60, 80, 101, 118):
        t.form(strich(x, 84, x + 1, 84 + t.rng.uniform(12, 32), 2.6, 1.0), "rot", 0.1, koerper=False, ton=0.55)
    return t


@tafel("f2t02", davor=True)
def spalt(_):
    t = Tafel(172, 120, 186)
    y = np.linspace(26, 100, 9)
    x = 86 + np.array([0, 3, -3, 4, -2, 5, -1, 3, 0])
    b = np.array([0.5, 2, 4, 6, 7, 5, 4, 2, 0.5])
    return t.form(np.concatenate([np.stack([x + b, y], 1), np.stack([x - b, y], 1)[::-1]]), "schwarz", 0.4, koerper=False)


def _daemon(t, x, y, r, stoff):
    return t.kopf("daemon", x, y, r * 2.7, r * 0.45, stoff)


@tafel("f2w05", "f2w06", davor=True)
def daemonenaltar(name):
    t = Tafel(172, 120, 191)
    if name.endswith("5"):
        mauerwerk(t, "stein", 11, 15, 3, 71, 54, 101, 120, koerper=True)
        t.form(rechteck(64, 48, 108, 56), "stein", 6, 2)
    else:
        for k in range(5):
            mauerwerk(t, "stein", 13, 21, 3 + 0.5 * k, 60 - 10 * k, 55 + 13 * k, 112 + 10 * k, 68 + 13 * k, koerper=True)
    return _daemon(t, 86, 33, 23, "stein")


@tafel("f2w07", davor=True)
def pentagramm(_):
    t = Tafel(172, 120, 192)
    ecke = [(86 + np.cos(w) * 50, 60 + np.sin(w) * 50) for w in -PI / 2 + np.arange(5) * 4 * PI / 5]
    for a, b in zip(ecke, ecke[1:] + ecke[:1]):
        a, b = np.array(a), np.array(b)
        for k in range(8):
            t.form(strich(*(a + (b - a) * (k + 0.06) / 8), *(a + (b - a) * (k + 0.94) / 8), t.rng.uniform(5, 7.5)), "stein", 2.4, 1.4, ton=t.rng.uniform(0.8, 1.1))
    for k in range(28):
        w = k * 2 * PI / 28
        t.form(strich(86 + np.cos(w - 0.1) * 53, 60 + np.sin(w - 0.1) * 53, 86 + np.cos(w + 0.1) * 53, 60 + np.sin(w + 0.1) * 53, t.rng.uniform(8, 10)), "stein", 3.4, 1.6, ton=t.rng.uniform(0.8, 1.12))
    return t


@tafel("f2w08", davor=True)
def schaedelbanner(_):
    t = Tafel(172, 120, 193)
    t.form(strich(38, 5, 134, 5, 5), "dunkelholz", 4, rund=True, auf=1)
    t.form(rechteck(46, 5, 126, 116), "tuch_rot", 1.4, 0.8)
    m = t.maske(rechteck(46, 5, 126, 116))
    t.hoehe += 0.7 * np.sin(t.x * 0.35) * m
    for x0, y0, x1, y1 in ((50, 10, 122, 112),):
        t.rahmen(x0, y0, x1, y1, 3, "gold", 0.6, 1.4)
    schaedel(t, 86, 36, 17, "gold", 1.6)
    for x, y in ((68, 72), (104, 72), (70, 96), (102, 96), (86, 82)):
        schaedel(t, x, y, 8, "gold", 1.6)
    return t


INSCHRIFTEN = {
    "f3tafel": (("Wo Finsternis", "herrscht, hört", "niemand", "deinen Schrei ..."), ("Where darkness", "rules, no one", "hears", "your scream ...")),
    "f3tafel2": (("Tretet nur ein,", "ich höre schon", "eure Herzen", "schlagen ..."), ("Come closer,", "I can hear", "the beating", "of your hearts ...")),
    "ph_boron": (("Borons Fluch", "treffe jeden, der", "die Ruhe dieses", "Ortes stört!"), ("May Boron's curse", "strike all who", "disturb the peace", "of this place!")),
}
SCHRIFT = Path(__file__).parent.parent / "godot" / "assets" / "eigen" / "fonts" / "CelticTime_ger.ttf"


def inschrift(t, zeilen, x, y, breit, gemeisselt=False):
    """Zeilen in CelticTime: ins Holz gebrannt bzw. in den Stein gemeißelt"""
    schrift = ImageFont.truetype(str(SCHRIFT), 16)                                   # Pixelschrift: Raster der Größe 16
    bilder = []
    for z in zeilen:
        k = schrift.getbbox(z)
        b = Image.new("1", (k[2] + 2, 22))
        d = ImageDraw.Draw(b)
        d.fontmode = "1"
        d.text((1, 1), z, font=schrift, fill=1)
        bilder.append(np.asarray(b))
    s = int(min(breit * t.d / max(b.shape[1] for b in bilder), 92 * t.d / 19 / len(bilder))) or 1                     # ganze Bildpunkte je Schriftpunkt
    hoch = round(25 * t.d) if not gemeisselt else 19 * s                             # Holz: eine Zeile je Brett
    m = np.zeros((t.n, t.b), bool)
    oben = int(y * t.d - hoch * len(bilder) / 2) + (hoch - 21 * s) // 2
    for i, b in enumerate(bilder):
        g = b.repeat(s, 0).repeat(s, 1)
        links = int(x * t.d - g.shape[1] / 2)
        m[oben + i * hoch:oben + i * hoch + g.shape[0], links:links + g.shape[1]] |= g
    if gemeisselt:
        rand = np.roll(m, (s // 2 + 1, s // 2 + 1), (0, 1)) & ~m
        t.farbe[rand] *= 1.45
        t.farbe[m] = t.farbe[m] * 0.16
    else:
        saum = gaussian_filter(m.astype(float), 0.7 * s)[..., None]
        t.farbe *= 1 - 0.4 * saum
        t.farbe[m] = np.array([16, 9, 5.0]) * (0.8 + 0.5 * rauschen(t, 1.0, 9)[m])[:, None]
    return t


@tafel("f3tafel", "f3tafel2", "ph_boron", "f3tafel_en", "f3tafel2_en", "ph_boron_en", davor=True)
def schrifttafel(name):
    """Tafel mit eigener Inschrift; `_en`: englische Fassung"""
    stamm, sprache = name.removesuffix("_en"), int(name.endswith("_en"))
    t = Tafel(172, 120, 194, dichte=3.35)
    if stamm == "ph_boron":
        t.form(rechteck(8, 8, 164, 114), "marmor", 0.4, koerper=False, ton=0.62)
        t.farbe = t.farbe.mean(2, keepdims=True) * np.array([0.92, 0.96, 1.06])
        t.rahmen(4, 4, 168, 118, 9, "stein", 5)
        for x, y in ((8.5, 8.5), (163.5, 8.5), (60, 7), (86, 7), (112, 7)):
            t.form([(x, y - 6), (x + 6, y), (x, y + 6), (x - 6, y)], "rot", 3, 2.5, 4.6)
    else:
        t.form(rechteck(20, 7, 148, 107), "schwarz", 0.1, koerper=False)
        for k in range(4):                                                           # je Zeile ein Brett
            t.form(rechteck(20, 7.5 + 25 * k, 148, 31.5 + 25 * k), "hellholz", 0.8, 0.8, stehend=False, ton=t.rng.uniform(0.82, 0.98), koerper=False)
        t.rahmen(17, 4, 151, 110, 6, "altholz", 4)
        for x in (20, 148):
            for y in (7, 107):
                t.nagel(x, y, 2.4, auf=4)
    return inschrift(t, INSCHRIFTEN[stamm][sprache], 86, 62 if stamm == "ph_boron" else 57, 142 if stamm == "ph_boron" else 118, gemeisselt=stamm == "ph_boron")


@tafel("ph_wall2", davor=True)
def phexrelief(_):
    t = Tafel(172, 120, 195)
    for s in (-1, 1):
        x = lambda v: 86 + s * v
        aus = [(x(46 + np.cos(w) * 34), 40 + np.sin(w) * 38) for w in np.linspace(-1.35, 1.9, 16)]
        inn = [(x(38 + np.cos(w) * 31), 34 + np.sin(w) * 34) for w in np.linspace(1.75, -1.2, 16)]
        t.form(aus + inn, "marmor", 4, 2.4, ton=1.25)
        t.einsetzen("traeger", min(x(30), x(72)), 56, max(x(30), x(72)), 120, lambda a: (a[..., 0] - a[..., 2] > 0.42 * a[..., 0] + 6) | (a.max(-1) < 55), (1.12, 1.0, 0.72), 4.5, spiegeln=s > 0, bis=0.93)      # Träger der Sichel
    for x, y, r, st in ((86, 14, 10, "stahl"), (64, 9, 6, "stahl"), (108, 9, 6, "stahl"), (72, 32, 7, "stahl"), (100, 32, 7, "stahl"), (86, 48, 10, "stahl"), (86, 74, 8, "gold"), (70, 88, 7, "gold"), (102, 88, 7, "gold"), (86, 104, 9, "stahl")):
        t.form([(x + np.cos(w) * (r if k % 2 == 0 else r * 0.55), y + np.sin(w) * (r if k % 2 == 0 else r * 0.55)) for k, w in enumerate(np.arange(8) * PI / 4)], st, 2.4, 2)
        t.form(kreis(x, y, r * 0.34), "rot" if st == "gold" else "marmor", 2, rund=True, auf=2)
    return t


@tafel("ph_wall6", davor=True)
def steinrahmen(_):
    t = Tafel(172, 120, 196).form(rechteck(44, 30, 128, 88), "stein", 0.6, koerper=False).rahmen(44, 30, 128, 88, 8, "stein", 4.4)
    ranken(t, 56, 42, 116, 76, "stein", 7, 2.4, 1.6, 0.4, n=3)
    return t


def _aussicht(t, nacht=False):
    """Nordische Landschaft: Wolkenhimmel, Schneeberge, Wald, Wiese mit Pfad, Tannen und ein kahler Baum"""
    u, v = t.x / t.w, t.y / t.h
    wolken = 0.65 * rauschen(t, 10, 11) + 0.35 * rauschen(t, 3.5, 12)
    misch = lambda a, b, k: np.array(a, float) + (np.array(b, float) - np.array(a, float)) * np.clip(k, 0, 1)[..., None]
    t.farbe = misch(*(((8, 12, 20), (38, 50, 60)) if nacht else ((58, 92, 138), (150, 166, 178))), v * 1.9)
    malen(t, np.clip((wolken - 0.5) * 3.2, 0, 1) * (v < 0.6), (52, 60, 68) if nacht else (184, 186, 184), 0.8)
    if nacht:
        malen(t, np.hypot((u - 0.58) * t.w, (v - 0.16) * t.h) < 6, (196, 202, 188))
    grob = lambda saat, n: np.interp(u, np.linspace(0, 1, n), np.random.default_rng(saat).random(n)) + 0.18 * np.interp(u, np.linspace(0, 1, n * 6), np.random.default_rng(saat + 1).random(n * 6))
    for saat, n, hoch, hub, fels, schnee in ((41, 9, 0.30, 0.26, (86, 98, 114), 0.5), (43, 7, 0.44, 0.22, (74, 80, 84), 0.56)):
        grat = hoch + hub * (1 - grob(saat, n))
        m = v > grat
        hang = rauschen(t, 1.4, saat + 5)
        licht = np.gradient(grat, axis=1) * t.b
        malen(t, m, np.array(fels, float) * (0.7 + 0.5 * hang + np.clip(-licht * 0.5, -0.4, 0.3))[..., None] * (0.26 if nacht else 1))
        malen(t, m & (v < schnee + 0.10 * (hang - 0.5)) & (hang > 0.52 - 0.5 * licht.clip(-0.4, 0.2)), np.array([176, 186, 198.0]) * (0.8 + np.clip(-licht * 0.5, -0.45, 0.16))[..., None] * (0.34 if nacht else 1), 0.9)
    wald = 0.62 + 0.05 * (1 - grob(47, 6)) - 0.03 * abs(((t.x * 0.42) % 1) * 2 - 1)
    malen(t, v > wald, np.array([34, 48, 38.0]) * (0.7 + 0.6 * rauschen(t, 1.0, 48))[..., None] * (0.3 if nacht else 1))
    boden = v > 0.71 + 0.04 * np.sin(u * 5 + 0.6)
    malen(t, boden, misch((96, 98, 56), (62, 66, 34), (v - 0.7) * 3.4) * (0.75 + 0.5 * rauschen(t, 1.2, 49))[..., None] * (0.24 if nacht else 1))
    malen(t, boden & (abs(u - 0.5 - 0.13 * np.sin(v * 10)) < (v - 0.69) * 0.42), np.array([126, 106, 76.0]) * (0.8 + 0.4 * rauschen(t, 0.8, 50))[..., None] * (0.3 if nacht else 1))
    rng = np.random.default_rng(6)

    def tanne(x, y, h):
        for k in range(11):
            a = k / 11
            b = h * 0.2 * (0.12 + a) * rng.uniform(0.85, 1.15)
            yy = y - h * (1 - a * 0.94)
            f = np.array([26, 44, 30.0]) * rng.uniform(0.7, 1.25) * (0.3 if nacht else 1)
            malen(t, t.maske([(x, yy - h * 0.06), (x + b, yy + h * 0.085), (x + b * 0.4, yy + h * 0.06), (x - b * 0.4, yy + h * 0.06), (x - b, yy + h * 0.085)]), f)

    def ast(x, y, a, l, b):
        if l < 2.5 or b < 0.45:
            return
        q = (x + np.cos(a) * l, y + np.sin(a) * l)
        malen(t, t.maske(strich(x, y, *q, b, b * 0.72)), (8, 9, 10) if nacht else (64, 48, 36))
        for d in (-1, 1):
            ast(*q, a + d * rng.uniform(0.2, 0.7), l * rng.uniform(0.6, 0.82), b * 0.66)
    for x, y, h in ((0.30, 0.80, 0.22), (0.37, 0.77, 0.16), (0.66, 0.78, 0.18), (0.72, 0.80, 0.24), (0.06, 0.98, 0.62), (0.17, 0.92, 0.44), (0.95, 0.99, 0.66)):
        tanne(x * t.w, y * t.h, h * t.h)
    ast(0.83 * t.w, 0.96 * t.h, -PI / 2 - 0.08, 0.2 * t.h, 5)
    t.alpha[:] = True
    t.hoehe[:] = 0
    return t.ausgearbeitet("z1exit2" if nacht else "z1exit1", ton=0.95)


@tafel("z1exit1", "z1exit2")
def ausblick(name):
    return _aussicht(Tafel(172, 120, 197, dichte=2.7), name.endswith("2"))


@tafel("k7exit")
def durchbruch(_):
    t = Tafel(112, 80, 199)
    p = [(20, 42), (6, 26), (20, 8), (48, 2), (72, 12), (76, 30), (92, 52), (110, 74), (84, 79), (30, 78)]
    m = t.maske(p)
    _aussicht(t).alpha = m
    rand = np.array(p, float)
    for a, b in zip(rand, np.roll(rand, -1, 0)):
        t.form([a, b, b + (rand.mean(0) - b) * 0.12, a + (rand.mean(0) - a) * 0.16], "dunkelstein", 2.6, 1.6, ton=t.rng.uniform(0.7, 1.1))
    return t


@tafel("ph_wall5", davor=True)
def wandgemaelde(_):
    """Das Titelbild des Spiels als altes Wandgemälde: ausgeblichen auf Putz, mit Rissen, Kratzern und abgeplatzten Stellen"""
    t = Tafel(172, 120, 200, dichte=3.2)
    x0, y0, x1, y1 = 14, 7, 158, 113
    m = t.maske(rechteck(x0, y0, x1, y1))
    t.form(rechteck(x0, y0, x1, y1), "leinen", 0.4, koerper=False)
    bild = Image.open(ZIEL.parent / "title" / "dsa2_title_notext.png").convert("RGB")
    breit = round(bild.height * (x1 - x0) / (y1 - y0))
    zeilen, spalten = np.where(m.any(1))[0], np.where(m.any(0))[0]
    teil = np.s_[zeilen[0]:zeilen[-1] + 1, spalten[0]:spalten[-1] + 1]
    a = np.asarray(bild.crop((56, 0, 56 + breit, bild.height)).resize((len(spalten), len(zeilen)), Image.LANCZOS), float)
    grau = a.mean(2, keepdims=True)
    a = (grau + (a - grau) * 0.98) * 0.86 + np.array([24, 20, 8.0])                         # ausgeblichen, warmer Firnis
    putz, stein = foto("putz"), foto("fels")
    n, b = a.shape[:2]
    kachel = lambda f: f[(np.arange(n) + 40) % f.shape[0]][:, (np.arange(b) + 60) % f.shape[1]]
    korn, ader = kachel(putz), kachel(stein)
    a *= (1 + 0.06 * korn + 0.05 * np.clip(ader, -1.5, 0.5))[..., None]
    y, x = t.y[teil], t.x[teil]
    rand = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(y - y0, y1 - y))
    flecken = 0.55 * rauschen(t, 5, 71)[teil] + 0.3 * rauschen(t, 1.7, 72)[teil] + 0.15 * rauschen(t, 0.5, 73)[teil]
    lose = flecken + 0.30 * np.exp(-rand / 4.5) + 0.05 * (y > 92)
    ab = lose > np.quantile(lose, 0.915)                                                       # abgeplatzt: heller Putz mit Schattenkante
    grund = np.array([176, 158, 130.0]) * (0.86 + 0.09 * korn + 0.05 * ader)[..., None]
    a = np.where(ab[..., None], grund, a)
    kante = np.clip(np.roll(ab.astype(float), (-2, -2), (0, 1)) - ab, 0, 1)
    schatten = np.clip(np.roll(~ab, (2, 2), (0, 1)) & ab, 0, 1)
    a = a * (1 - 0.45 * schatten)[..., None] + 26 * kante[..., None]
    strichbild = np.zeros_like(t.x)
    hell = np.zeros_like(t.x)
    rng = np.random.default_rng(12)
    for sx, sy, w in ((52, 7, 1.7), (128, 7, 1.35), (158, 74, 2.9), (14, 66, -0.25)):              # verzweigte Risse vom Rand her
        zweige = [(sx, sy, w, 0.9, 26)]
        while zweige:
            px, py, w, dick, rest = zweige.pop()
            while rest > 0 and dick > 0.25:
                w += rng.uniform(-0.55, 0.55)
                q = (px + np.cos(w) * 3.2, py + np.sin(w) * 3.2)
                strichbild = np.maximum(strichbild, t.maske(strich(px, py, *q, max(dick, 0.42))))
                px, py = q
                rest -= 1
                dick *= 0.965
                if rng.random() < 0.13:
                    zweige.append((px, py, w + rng.choice([-1, 1]) * 0.9, dick * 0.7, rest * 0.5))
    for _k in range(34):                                                                         # Kratzer
        px, py, w, l = rng.uniform(x0, x1), rng.uniform(y0, y1), rng.normal(-0.7, 0.35), rng.uniform(3, 17)
        hell = np.maximum(hell, t.maske(strich(px, py, px + np.cos(w) * l, py + np.sin(w) * l, 0.45, 0.32)) * rng.uniform(0.3, 0.75))
    a = a * (1 - 0.72 * strichbild[teil])[..., None]
    a += (np.array([198, 180, 148.0]) - a) * (hell[teil] * (rauschen(t, 0.5, 74)[teil] > 0.42))[..., None]
    a *= (0.72 + 0.28 * np.clip(rand / 9, 0, 1))[..., None]                                       # Ruß zum Rand hin
    t.farbe[teil] = np.clip(a, 0, 255)
    t.hoehe[m] = 0.4
    t.rahmen(6, 0, 166, 120, 9, "stein", 4.5)
    for k in range(9):
        for y in (4.5, 115.5):
            t.form(rechteck(14 + 16.4 * k, y - 1.6, 26 + 16.4 * k, y + 1.6), "schwarz", 0.4, auf=4.2, koerper=False)
    return t


@tafel("f1w01", davor=True)
def gruenes_bogenfeld(_):
    t = Tafel(172, 140, 201)
    bogen = lambda r, u: np.concatenate([[(86 + r, u)], kreis(86, 52, r, r * 0.92, 18, 0, -PI), [(86 - r, u)]])
    t.form(bogen(48, 94), "marmor", 3.6, 2).form(bogen(42, 94), ("fels", (58, 88, 66), (156, 190, 158), 0.07), 0.8, auf=1.2, koerper=False)
    if not tafel_modul.ROH:
        return t.einsetzen("kartusche", 45, 12, 127, 96, None, (0.98, 1.10, 0.92), 2.2, auf=1.4, form=bogen(41, 93), kontrast=0.72)
    g = ("fels", (30, 44, 34), (120, 146, 118), 0.1)
    t.form(kreis(86, 52, 15, 20), g, 2.2, 1.6, 2).form(kreis(86, 52, 11, 16), ("fels", (58, 88, 66), (156, 190, 158), 0.07), 0.6, auf=3)
    t.huegel(86, 51, 8, 11, 2).form(kreis(86, 50, 6.5, 9), "marmor", 2.4, rund=True, auf=3.4)
    for s in (-1, 1):
        t.linie([(86 + s * 15, 38), (86 + s * 25, 48), (86 + s * 33, 42)], 2.6, g, 1.4, 2)
        for y in (54, 62, 70, 78, 86):
            t.form(kreis(86 + s * 33, y, 3 - (y - 54) * 0.05), g, 1.6, rund=True, auf=2)
        t.linie([(86 + s * 6, 74), (86 + s * 14, 84), (86 + s * 24, 82)], 2.2, g, 1.4, 2)
    return t


@tafel("f1w04", davor=True)
def friese(_):
    t = Tafel(172, 140, 202)
    g = ("fels", (52, 62, 50), (150, 158, 130), 0.09)
    for y in (6, 104):
        t.form(rechteck(8, y, 164, y + 30), "marmor", 2.4, 1.4).form(rechteck(12, y + 4, 160, y + 26), ("fels", (30, 38, 32), (96, 108, 90), 0.1), 0.4, auf=1.6, koerper=False)
        ranken(t, 14, y + 5, 158, y + 25, g, 6, 2.4, 1.6, 1.6, n=6)
    t.form(kreis(86, 70, 28), "marmor", 3, 2)
    b = lambda a: ("fels", (30 + a, 58 + a, 118 + a), (140 + a, 176 + a, 226), 0.08)
    for r, h, a in ((25, 0.8, 0), (19, 1.4, 20), (12, 2, 0), (6, 2.6, 24)):
        t.form(kreis(86, 70, r), b(a), h, 1.4, 2.4)
    for k in range(16):
        w = k * PI / 8
        t.form(kreis(86 + np.cos(w) * 22, 70 + np.sin(w) * 22, 1.8), b(30), 1.4, rund=True, auf=3.2, koerper=False)
        t.form(strich(86 + np.cos(w) * 13, 70 + np.sin(w) * 13, 86 + np.cos(w) * 18, 70 + np.sin(w) * 18, 1, 3.4), b(30), 1.0, auf=3.8, koerper=False)
    return t


@tafel("f3t02")
def steinplatte_kopf(_):
    t = Tafel(160, 110, 203, "erdstein")
    t.farbe *= 0.95
    for x in (18, 82, 146):
        t.form(rechteck(x - 6, 0, x + 6, 30), "eisen", 2.4)
        t.nagel(x, 24, 2, auf=2.4)
    t.form(rechteck(0, 92, 160, 102), "eisen", 2.4)
    for x in np.linspace(12, 148, 7):
        t.nagel(x, 97, 1.8, auf=2.4)
    return _daemon(t, 86, 62, 22, "erdstein")


@tafel("f3w08", "z3wall2")
def mauer_mit_bogen(name):
    t = eigene_mauer(Tafel(172, 120, 204), "f3w01" if name[0] == "f" else "z0wall2")
    bogen = lambda x, r, o, u, s=1.0: np.concatenate([kreis(x, o, r, r * s, 14, PI, 2 * PI), [(x + r, u), (x - r, u)]])
    if name[0] == "f":
        oeffnung = [bogen(58, 13, 46, 102), bogen(86, 13, 36, 102), bogen(114, 13, 46, 102), kreis(70, 20, 7), kreis(102, 20, 7), kreis(86, 12, 7)]
        for p in oeffnung:
            m = p.mean(0)
            t.form(m + (p - m) * (1.22, 1.08), "erdstein", 2.4, 2)
    else:
        oeffnung = [bogen(44, 24, 60, 121, 0.9), bogen(128, 24, 60, 121, 0.9)]
        for p in oeffnung:
            for a, b in zip(p[:14], p[1:14]):
                m = np.array([(p[0][0] + p[13][0]) / 2, 60.0])
                t.form([a, b, m + (b - m) * 1.32, m + (a - m) * 1.32], "erdstein", 2.4, 1.2, ton=t.rng.uniform(0.8, 1.1))
    for p in oeffnung:
        m = t.maske(p)
        t.farbe[m], t.hoehe[m], t.alpha[m] = (3, 2, 4), 0, False
    t.koerper = []
    return t


# --- Auf dem Boden ----------------------------------------------------------------------------------------------------------------------

def _stroh(t, x, y, rx, ry, n=420):
    for k in range(n):
        w, r, a = t.rng.uniform(0, 2 * PI), t.rng.random() ** 0.6, t.rng.uniform(0, PI)
        l = t.rng.uniform(9, 20)
        p, q = x + np.cos(w) * r * rx, y + np.sin(w) * r * ry
        t.form(strich(p - np.cos(a) * l, q - np.sin(a) * l, p + np.cos(a) * l, q + np.sin(a) * l, 1.7), "stroh", 0.8, rund=True, auf=k / n * 3, koerper=k > n * 0.8, ton=t.rng.uniform(0.6, 1.2))
    return t


@tafel("f2straw", "z1straw", "z2straw", "z3straw", davor=True)
def strohlager(name):
    t = Tafel(172, 172, 210 + ord(name[1]))
    if name[1] == "3":                                                        # Lager mit Fell zwischen zwei Teppichen
        _stroh(t, 86, 88, 42, 62, 460)
        t.form([(56, 34), (112, 30), (120, 60), (114, 100), (120, 140), (86, 148), (54, 140), (60, 96), (52, 60)], "leder", 2.2, 4, 3)
        for x in (4, 132):
            _teppich(t, x, 34, 36, 40, 0)
        return t
    _stroh(t, 86, 86, 62, 62)
    if name[0] == "z":
        t.form([(54, 62), (90, 56), (116, 70), (112, 96), (84, 102), (58, 90)], "leder", 2.0, 4, 3)
        knochen(t, 104, 44, 132, 56, 5, 3)
        t.form([(108, 112), (128, 106), (134, 126), (114, 130)], "tuch_rot", 1.4, 2, 3, ton=0.6)
    else:
        knochen(t, 98, 34, 136, 52, 7, 3)
        knochen(t, 32, 112, 56, 80, 7, 3)
        malen(t, np.hypot(t.x - 54, t.y - 84) < 6 * (0.6 + rauschen(t, 2)), (128, 14, 10), 0.8)
        for k in range(4):
            t.linie([(104 + 9 * k + 10 * np.sin(v), 96 + 9 * v) for v in np.linspace(0, 3, 6)], 3, "knochen", 1.6, 3)
    return t


def _teppich(t, x, y, w, h, dreh, stoff="tuch_rot"):
    m = np.array([x + w / 2, y + h / 2])
    c, s = np.cos(dreh), np.sin(dreh)
    leg = lambda p: [m + (c * (a - w / 2) - s * (b - h / 2), s * (a - w / 2) + c * (b - h / 2)) for a, b in p]
    f = dict(koerper=False)
    t.form(leg(rechteck(0, 0, w, h)), stoff, 1.2, 0.6)
    for r, st in ((2.4, "gold"), (3.8, stoff), (6.5, "tuch_blau"), (8, stoff)):
        t.form(leg(rechteck(r, r, w - r, h - r)), st, 0.1, auf=1.2, ton=0.9, **f)
    for u in np.arange(12, w - 8, 14):
        for v in np.arange(12, h - 8, 14):
            t.form(leg([(u, v - 5), (u + 5, v), (u, v + 5), (u - 5, v)]), "gold", 0.1, auf=1.3, **f)
            t.form(leg([(u, v - 2.6), (u + 2.6, v), (u, v + 2.6), (u - 2.6, v)]), "tuch_blau", 0.1, auf=1.4, **f)
    return t


@tafel("z3floor1")
def teppiche(_):
    t = eigener_boden(Tafel(172, 172, 215), "z0floor2")
    _teppich(t, 16, 8, 140, 52, 0.03)
    _teppich(t, 10, 74, 68, 78, 0.5)
    _teppich(t, 96, 84, 66, 60, -0.2, "leder")
    t.form([(40, 26), (62, 14), (96, 20), (128, 16), (140, 30), (120, 42), (132, 56), (112, 54), (88, 44), (62, 50), (52, 60), (46, 42)], "leder", 2.0, 4, 1.4, koerper=False)
    t.koerper = []                                                              # der Schrein zeigt nur Teile dieses Bilds
    return t


def eigener_boden(t, name):
    a = Image.open(ZIEL / f"{name}.png").convert("RGB")
    a = a.crop((0, 0, a.width // 2, a.height // 2)).resize((t.b, t.n), Image.LANCZOS)
    t.farbe = np.asarray(a, float).copy()
    t.alpha[:] = True
    return t


@tafel("f3telep", davor=True)
def bannkreis(_):
    t = Tafel(172, 172, 216)
    rot = lambda p, b: t.form(p, "rot", 0.1, koerper=False, ton=b)
    for r, b in ((76, 6), (62, 3)):
        for k in range(40):
            a, c = k * PI / 20, (k + 1.1) * PI / 20
            rot(strich(86 + np.cos(a) * r, 86 + np.sin(a) * r, 86 + np.cos(c) * r, 86 + np.sin(c) * r, b * t.rng.uniform(0.7, 1.2)), 0.7)
    e = [(86 + np.cos(w) * 62, 86 + np.sin(w) * 62) for w in -PI / 2 + np.arange(5) * 4 * PI / 5]
    for a, b in zip(e, e[1:] + e[:1]):
        rot(strich(*a, *b, 6, 4), 0.72)
    for k in range(10):                                                          # Zeichen zwischen den Ringen
        w = k * PI / 5 + 0.3
        x, y = 86 + np.cos(w) * 69, 86 + np.sin(w) * 69
        rot(strich(x - 3, y - 3, x + 3, y + 3, 1.8), 0.9)
        rot(strich(x + 3, y - 3, x - 3 * (k % 2), y + 3, 1.8), 0.9)
    t.alpha &= rauschen(t, 0.6, 9) > 0.3
    return t


@tafel("k3orname")
def bodenmosaik(_):
    t = Tafel(172, 172, 217, "blaustein")
    t.farbe *= 0.72
    t.rahmen(0, 0, 172, 172, 9, "gold", 1.6)
    t.rahmen(9, 9, 163, 163, 3, "schwarz", 0.1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = 86 + sx * 57, 86 + sy * 57
            t.linie([(x + sx * np.cos(w) * 13 * (1 - w / 10), y + sy * np.sin(w) * 13 * (1 - w / 10)) for w in np.linspace(0, 7, 14)], 3, "gold", 1.4)
            t.linie([(86 + sx * 14, 86 + sy * 70), (86 + sx * 30, 86 + sy * 64), (x - sx * 12, y + sy * 8)], 2.6, "gold", 1.2)
            t.linie([(86 + sx * 70, 86 + sy * 14), (86 + sx * 64, 86 + sy * 30), (x + sx * 8, y - sy * 12)], 2.6, "gold", 1.2)
    t.form(kreis(86, 86, 62, n=32), "gold", 1.8, 1.4).form(kreis(86, 86, 56, n=32), "bronze", 0.4, auf=1.4, koerper=False)
    for k in range(10):
        w = k * PI / 5
        p = lambda r, d: (86 + np.cos(w + d) * r, 86 + np.sin(w + d) * r)
        t.form([p(17, 0), p(38, 0.2), p(54, 0.12), p(54, -0.12), p(38, -0.2)], "gold", 1.6, 2, 1.6, ton=1.05 if k % 2 else 0.82)
    t.form(kreis(86, 86, 15), "gold", 3, rund=True, auf=1.6)
    return t


@tafel("z3ceil1", davor=True)
def deckenrose(_):
    t = Tafel(172, 172, 218)
    for n, r0, r1, b, a in ((18, 20, 72, 9, 0), (14, 14, 54, 9, 1.6), (10, 8, 34, 8, 3.2)):
        for k in range(n):
            w = 2 * PI * (k + (n % 4) / 8) / n
            p = lambda r, q: (86 + np.cos(w) * r - np.sin(w) * q, 86 + np.sin(w) * r + np.cos(w) * q)
            t.form([p(r0, -b * 0.25), p((r0 + r1) / 2, -b), p(r1 * 0.92, -b * 0.7), p(r1, 0), p(r1 * 0.92, b * 0.7), p((r0 + r1) / 2, b), p(r0, b * 0.25)], "stahl", 2.4, 2.5, a, ton=0.72 + a * 0.06)
    return t.form(kreis(86, 86, 11), "gold", 4, rund=True, auf=4.6)


def kohlen(t, m, x, y, weit, name):
    """Kohlestücke, dunkel verkrustet, dazwischen und in Rissen glühend; das letzte Zeichen des Namens wählt den Augenblick"""
    bild = int(name[-1]) if name[-2] == "_" else 1
    rng = np.random.default_rng(61)
    ab, bis = np.array([t.x[m].min(), t.y[m].min()]), np.array([t.x[m].max(), t.y[m].max()])
    abstand = 7.0
    q = [(ab[0] + (i + 0.5 * (j % 2)) * abstand + rng.uniform(-2.6, 2.6), ab[1] + j * abstand * 0.87 + rng.uniform(-2.6, 2.6)) for i in range(int((bis - ab)[0] / abstand) + 2) for j in range(int((bis - ab)[1] / abstand / 0.87) + 2)]
    q = np.array(q)
    d, wer = cKDTree(q).query(np.stack([t.x, t.y], -1), k=2)
    rand, stueck = d[..., 1] - d[..., 0], wer[..., 0]
    hoch = np.clip((rand - 0.5) / 1.8, 0, 1)                                                # Mitte des Stücks 1, Fuge 0
    licht = 0.75 + 0.35 * ((q[stueck][..., 1] - t.y) + 0.6 * (q[stueck][..., 0] - t.x)) / abstand
    phase = np.random.default_rng(62).random((len(q), 2))
    puls = 0.5 + 0.5 * np.sin(2 * PI * (phase[:, 0] + bild / 3))                    # jedes Stück glüht in seinem Takt
    heiss = np.clip(1.12 - np.hypot(t.x - x, t.y - y) / weit * 0.62, 0, 1) * (0.45 + 0.42 * puls[stueck] + 0.3 * phase[stueck, 1])
    korn = rauschen(t, 0.8, 63)
    facette = np.random.default_rng(64).uniform(-1, 1, (len(q), 2))                 # jedes Stück liegt anders im Licht
    seite = ((t.x - q[stueck][..., 0]) * facette[stueck, 0] + (t.y - q[stueck][..., 1]) * facette[stueck, 1]) / abstand
    glut = np.clip(heiss * (0.10 + 0.72 * hoch + 0.45 * seite) + 0.55 * (korn - 0.5) * hoch, 0, 1)
    kohle = np.array([34, 22, 20.0]) * (0.25 + 1.1 * hoch * licht * (0.7 + 0.6 * korn))[..., None]
    stufen = np.array([(0, 0, 0), (78, 10, 5), (160, 26, 8), (226, 74, 14), (255, 176, 64)], float)
    k = glut * 4
    feuer = np.stack([np.interp(k, range(5), stufen[:, c]) for c in range(3)], -1)
    asche = (hoch > 0.8) & (korn > 0.62) & (heiss < 0.5)
    kohle[asche] = np.array([92, 84, 78.0]) * licht[asche][:, None]
    t.farbe[m] = np.maximum(kohle, feuer)[m]
    t.hoehe[m] = 0
    t.fertig |= m
    t.alpha |= m
    return t


@tafel("z1fire1", "z1fire1_2", "z1fire1_3", "z2fire1", "z2fire1_2", "z2fire1_3", davor=True)
def feuerstelle(name):
    """Kohlebecken im Steinkranz; `_2`, `_3`: dieselben Kohlen, anders durchgeglüht (`OwnDungeon.EMBERS`)"""
    t = eigener_boden(Tafel(172, 172, 219), "z0floor2" if name[1] == "1" else "z0floor1")
    kohlen(t, np.hypot(t.x - 86, t.y - 86) < 63, 86, 86, 60, name)
    kranz = 13
    for k in range(kranz):
        a, b = 2 * PI * (k + 0.04) / kranz, 2 * PI * (k + 0.96) / kranz
        r = t.rng.uniform(76, 82)
        t.form([(86 + np.cos(w) * q, 86 + np.sin(w) * q) for w, q in ((a, 61), (a, r), ((a + b) / 2, r + 2), (b, r), (b, 61))], "stein", t.rng.uniform(7, 11), 3, ton=t.rng.uniform(0.6, 0.85))
    return t


@tafel("ph_coal3", "ph_coal3_2", "ph_coal3_3")
def kohlebecken(name):
    t = Tafel(52, 86, 220, "schwarz", 2.6)
    return kohlen(t, np.ones_like(t.alpha), 26, 43, 200, name)


@tafel("k4latrin")
def abtritt(_):
    t = Tafel(30, 30, 220)
    p = [(15 + np.cos(w) * (13 + 1.6 * np.sin(w * 5)), 15 + np.sin(w) * (13 + 1.6 * np.cos(w * 4))) for w in np.arange(16) * PI / 8]
    return t.form(p, "dunkelstein", 1.4, 2).form([(15 + (x - 15) * 0.72, 15 + (y - 15) * 0.72) for x, y in p], "schwarz", 0.2, auf=0.4, koerper=False)


@tafel("k3rathol")
def rattenloch(_):
    t = Tafel(60, 30, 221)
    t.form([(1, 30), (6, 16), (16, 6), (30, 1), (46, 4), (56, 16), (59, 30)], "dunkelstein", 1.6, 1.4)
    return t.form([(6, 31), (11, 18), (19, 10), (30, 5.5), (43, 8.5), (51, 18), (54, 31)], "schwarz", 0.2, auf=0.4, koerper=False)


@tafel("k5abyss")
def abgrund(_):
    t = Tafel(128, 128, 222, "schwarz")
    r, q = rauschen(t, 9, 4), rauschen(t, 3, 5)
    w = np.clip(0.7 * r + 0.3 * q, 0, 1)[..., None]
    t.farbe = np.array([44, 6, 3.0]) + np.array([210, 96, 34.0]) * np.clip(w - 0.25, 0, 1) ** 1.3 * 1.15
    return t


# --- Kleinteile und Zeichen (ausgeschnitten) ------------------------------------------------------------------------------------------------

@tafel("k2altar1")
def hammer_und_amboss(_):
    t = Tafel(50, 80, 231)
    rot = ("fels", (74, 14, 10), (206, 58, 40), 0.09)
    t.form(strich(24, 19, 46, 32, 5), rot, 2.6, rund=True)
    t.form(strich(6, 24, 32, 5, 17), rot, 5, 2)
    t.form([(1, 44), (48, 44), (48, 52), (36, 56), (35, 66), (44, 71), (44, 79), (18, 79), (18, 71), (25, 66), (24, 57), (10, 54)], rot, 4, 1.6)
    return t


@tafel("k2altar2", "k2altar3")
def schale(name):
    t = Tafel(30, 15, 232)
    t.form([(0, 0), (30, 0), (28, 8), (22, 14.5), (8, 14.5), (2, 8)], "stein", 2.4, 1.6)
    t.form(kreis(15, 5, 10, 2.8), "schwarz", 0.3, auf=1.6, koerper=False)
    if name.endswith("3"):
        for x in np.linspace(8, 22, 7):
            t.form(kreis(x, 5 + 1.2 * np.sin(x * 2), 1.8), "gold", 1.2, rund=True, auf=1.8)
    return t


@tafel("k4axe")
def doppelaxt(_):
    t = Tafel(60, 65, 233).form(strich(30, 8, 30, 65, 5), "eiche", 3, rund=True)
    for s in (-1, 1):
        t.form([(30, 14), (30 + s * 10, 13), (30 + s * 24, 0), (30 + s * 30, 18), (30 + s * 24, 36), (30 + s * 10, 23), (30, 23)], "stahl", 3.4, 3.4, 1, ton=0.85)
    return t.form(kreis(30, 18, 5), "eisen", 2.4, auf=4)


@tafel("k7door2")
def schmiedezeichen(_):
    t = Tafel(112, 100, 234)
    for s in (-1, 1):
        t.form(strich(56 + s * 34, 11, 56 - s * 32, 50, 5), "eiche", 2.4, rund=True, auf=1 + s)
        t.form(strich(56 + s * 23, 3, 56 + s * 42, 21, 15), "eisen", 5, 2, 1)
    t.form([(4, 54), (108, 54), (108, 61), (82, 66), (78, 78), (92, 92), (92, 100), (20, 100), (20, 92), (34, 78), (30, 66), (12, 62)], "eisen", 4, 2)
    t.form(kreis(56, 74, 17), "gold", 3, 2, 3, ton=0.62).form(kreis(56, 74, 13.5), "gold", 0.6, auf=5.6, ton=0.8)
    for k in range(12):                                                                        # getriebene Sonnenscheibe
        w = k * PI / 6
        t.form(strich(56 + np.cos(w) * 6, 74 + np.sin(w) * 6, 56 + np.cos(w) * 12, 74 + np.sin(w) * 12, 2.4, 0.8), "gold", 1.2, auf=6, ton=0.58)
    return t.form(kreis(56, 74, 4.5), "gold", 2, rund=True, auf=6, ton=0.7)


@tafel("ph_sanc4", "ph_sanc5")
def fuchstafel(name):
    t = Tafel(60, 30, 235, "stein")
    t.farbe *= 0.85
    for x in (0, 53):
        t.form(rechteck(x, 0, x + 7, 30), "stein", 1.4)
    if name.endswith("5"):
        ranken(t, 12, 7, 48, 23, "stein", 5, 2, 1.4, n=2)
        return t
    t.form(rechteck(13, 4, 47, 26), "schwarz", 0.4, koerper=False).rahmen(13, 4, 47, 26, 2, "stein", 1.8)
    f = ("fels", (120, 40, 6), (244, 140, 40), 0.08)
    for s in (-1, 1):
        t.form([(30 + s * 3, 9.5), (30 + s * 11, 5), (30 + s * 11, 14)], f, 1.6, auf=0.6)
    t.form([(19, 12), (30, 9), (41, 12), (37, 18), (30, 25), (23, 18)], f, 2.4, 2, 0.8)
    t.form([(26, 17), (34, 17), (30, 25)], "leinen", 1, auf=2.8)
    for s in (-1, 1):
        t.form(kreis(30 + s * 5, 14.6, 1.3, 0.9), "schwarz", 0.2, auf=3, koerper=False)
    return t.form(kreis(30, 24, 1.4), "schwarz", 1.2, rund=True, auf=2.8)


@tafel("ph_supl1")
def vorraete(_):
    t = Tafel(156, 100, 236, "dunkelholz")
    t.farbe *= 0.5
    for k in range(70):                                                           # Obst und Rüben
        x, y = t.rng.uniform(3, 40), t.rng.uniform(4, 46)
        t.form(kreis(x, y, t.rng.uniform(3, 4.6)), [("findling", (90, 12, 8), (220, 60, 40), 0.06), ("findling", (120, 70, 10), (240, 176, 60), 0.06), "gruen"][k % 3], 3, rund=True, auf=1, koerper=False)
    t.bretter(43, 0, 100, 49, 5, "altholz", stehend=False, h=1.2)
    t.rahmen(43, 0, 100, 49, 4, "altholz", 1.6, 1.2)
    t.bretter(100, 0, 156, 49, 4, "altholz", h=1)
    t.form(rechteck(108, 6, 148, 42), "schwarz", 0.2, auf=0.6, koerper=False)
    for j, y in enumerate((60, 76, 92)):                                          # Säcke
        for x in (16, 50, 84, 118, 146):
            t.form(kreis(x - 6 * (j % 2), y, 18, 9.5), ("putz", (70, 48, 26), (186, 142, 90), 0.07), 4, rund=True, koerper=False, ton=t.rng.uniform(0.85, 1.1))
    t.koerper = []
    return t


@tafel("z1fire4")
def spiessbraten(_):
    t = Tafel(148, 25, 237, "schwarz").form(strich(0, 12, 148, 12, 2.4), "eisen", 2.4, rund=True)
    b = ("findling", (72, 30, 10), (204, 118, 56), 0.09)
    t.form([(32, 12), (42, 3), (62, 5), (80, 3), (96, 6), (106, 13), (94, 21), (74, 20), (56, 22), (40, 20)], b, 6, rund=True)
    return knochen(t, 100, 14, 116, 19, 3.4, 1)


@tafel("z1fire5")
def kessel(_):
    t = Tafel(42, 40, 238, "altes_eisen")
    t.farbe *= 0.7
    t.form(rechteck(0, 0, 42, 5), "eisen", 1.8).form(kreis(21, 8, 3), "eisen", 2, rund=True)
    m = np.clip((t.y - 24) / 16 + 0.5 * (rauschen(t, 3) - 0.5), 0, 1)
    return malen(t, m, (150, 34, 12), 0.55)


def _spinnennetz(t, x, y, stoff="leinen", speichen=13, r=110):
    w = np.linspace(0, 2 * PI, speichen, endpoint=False) + 0.1
    p = lambda a, q: (x + np.cos(a) * q, y + np.sin(a) * q)
    f = dict(koerper=False)
    for a in w:
        t.form(strich(x, y, *p(a, r * 1.6), 1.0), stoff, 0.4, ton=0.72, **f)
    for q in (9, 19, 31, 45, 61, 79, 99, 121):
        for a, b in zip(w, np.roll(w, -1) + (np.arange(speichen) == speichen - 1) * 2 * PI):
            m = p((a + b) / 2, q * 0.86)
            t.form(strich(*p(a, q), *m, 0.9), stoff, 0.4, ton=0.66, **f).form(strich(*m, *p(b, q), 0.9), stoff, 0.4, ton=0.66, **f)
    return t


@tafel("z2web1", "z2web3")
def netz(name):
    t = _spinnennetz(Tafel(172, 120, 239), 104, 26)
    if name.endswith("3"):
        t.einsetzen("ph_skel1", 34, 14, 118, 110, lambda a: a.max(-1) > 46, (1.1, 1.0, 0.8), 3, drehen=38, auf=1)
        for y in np.arange(26, 62, 5):
            t.form(strich(44, y, 96, y - 7, 0.9), "leinen", 0.3, auf=5, koerper=False, ton=0.9)
    return t


def _gerippe(t, x, y, h, arme, beine=None, auf=0.0, von_hinten=False):
    """Skelett: Kopf oben bei (x, y), Höhe h; Hände und Füße als Zielpunkte"""
    e = h / 100
    schulter, becken = y + 22 * e, y + 52 * e
    t.form(strich(x, y + 10 * e, x, becken, 3.2 * e), "knochen", 2.2 * e, rund=True, auf=auf)
    for k in range(6):
        b = (12, 13, 13, 12, 10, 8)[k] * e
        yy = schulter + (2 + k * 3.9) * e
        t.linie([(x - b, yy + 3 * e), (x - b * 0.8, yy), (x, yy + 1 * e), (x + b * 0.8, yy), (x + b, yy + 3 * e)], 1.9 * e, "knochen", 1.6 * e, auf + 1.4 * e, enden=False)
    t.form([(x - 11 * e, becken - 5 * e), (x - 4 * e, becken - 1 * e), (x + 4 * e, becken - 1 * e), (x + 11 * e, becken - 5 * e), (x + 8 * e, becken + 6 * e), (x, becken + 8 * e), (x - 8 * e, becken + 6 * e)], "knochen", 3 * e, 1.6, auf, ton=0.9)
    knochen(t, x - 12 * e, schulter, x + 12 * e, schulter, 2.8 * e, auf + 1)
    for s, (hx, hy) in zip((-1, 1), arme):
        sx = x + s * 13 * e
        m = np.array([(sx + hx) / 2, (schulter + hy) / 2]) + (s * 4 * e, 2 * e)
        knochen(t, sx, schulter + e, *m, 3.4 * e, auf + 1)
        knochen(t, *m, hx, hy, 3 * e, auf + 1)
        t.form(kreis(hx, hy, 3 * e), "knochen", 2 * e, rund=True, auf=auf + 1)
    beine = beine or ((x - 9 * e, y + 74 * e, x - 7 * e, y + 97 * e), (x + 9 * e, y + 74 * e, x + 7 * e, y + 97 * e))
    for s, (kx, ky, fx, fy) in zip((-1, 1), beine):
        knochen(t, x + s * 7 * e, becken + 4 * e, kx, ky, 4 * e, auf)
        knochen(t, kx, ky, fx, fy, 3.4 * e, auf)
        t.form([(fx - 3 * e, fy - 1.5 * e), (fx + 3 * e, fy - 1.5 * e), (fx + (3 + max(s, 0) * 3) * e, fy + 3 * e), (fx - (3 + max(-s, 0) * 3) * e, fy + 3 * e)], "knochen", 2 * e, auf=auf)
    if von_hinten:
        return t.form(kreis(x, y + 4 * e, 7.4 * e, 8.4 * e), "knochen", 5 * e, rund=True, auf=auf)
    return schaedel(t, x, y + 3 * e, 8.4 * e, auf=auf)


@tafel("k2skelet", "f2sk01", "f2sk02", "ph_skel1", "ph_skel2")
def skelett(name):
    if name[0] == "k":
        t, bild = _gerippe(Tafel(42, 133, 240), 21, 6, 124, ((6, 78), (36, 78))), "k2skelet"
    elif name[0] == "f":
        t = Tafel(30, 110, 241, dichte=3)
        t.form(rechteck(14, 0, 16, 9), "eisen", 1.4)
        t, bild = _gerippe(t, 15, 9, 98, ((4, 64), (26, 64)), von_hinten=name.endswith("2")), "f2sk02" if name.endswith("2") else "k2skelet"
    else:
        breit = name.endswith("2")
        w, h = (40, 106) if breit else (35, 100)
        t, bild = Tafel(w, h, 242), "ph_skel1"
        hand = ((3, 9), (37, 9)) if breit else ((9, 9), (26, 9))
        _gerippe(t, w / 2, 19, 82, hand)
        for x, y in hand:                                                          # Ketten
            t.form(rechteck(x - 1, 0, x + 1, y - 2), "eisen", 1.4).form(rechteck(x - 3, y - 3, x + 3, y), "eisen", 2.4, auf=2)
    t.koerper, t.gitter = [], (16, 48)
    return t.ausgearbeitet(bild, umriss=34 if bild != "ph_skel1" else 44, tiefe=4, spiegeln=name.endswith("skel2"))


@tafel("fackel3", "fackel4")
def flamme(name):
    t = Tafel(28, 57, 243 + ord(name[-1]), None, 1.7)
    s = 0.0 if name.endswith("3") else 1.7
    for stufe, (r, farbe) in enumerate(((1.0, (214, 62, 10)), (0.8, (246, 140, 26)), (0.6, (255, 210, 80)), (0.36, (255, 248, 200)))):
        v = np.clip((56 - t.y) / (54 * (0.55 + 0.45 * r)), 0, 1.2)
        breite = 11.5 * r * np.sin(np.clip(v, 0, 1) ** 0.62 * PI) ** 0.8 * (1.05 - 0.35 * v)
        mitte = 14 + 3 * v * np.sin(v * 6 + s) + 1.1 * np.sin(v * 17 + s * 2)
        m = (abs(t.x - mitte) < breite) & (v < 1)
        t.farbe[m] = farbe
        t.alpha |= m
    return t


@tafel("k5spong1", "k5spong2", "k5spong3")
def geflecht(name):
    """Wurzelgeflecht vor dem Durchgang: grau, brennend, halb verbrannt"""
    t = Tafel(172, 120, 246)
    rng = np.random.default_rng(3)
    grau, glut = ("fels", (50, 58, 62), (170, 184, 188), 0.12), ("fels", (150, 60, 8), (255, 196, 80), 0.16)

    def zweig(x, y, a, b):
        for _k in range(rng.integers(5, 11)):
            a += rng.uniform(-0.7, 0.7)
            l = rng.uniform(5, 10)
            q = (x + np.cos(a) * l, y + np.sin(a) * l)
            stoff = {"1": grau, "2": glut}.get(name[-1], glut if x + 20 * np.sin(y * 0.1) < 92 else grau)
            t.form(strich(x, y, *q, b, b * 0.93), stoff, b * 0.7, rund=True, auf=rng.uniform(0, 3), koerper=b > 2.2)
            x, y = q
            if b > 1.1 and rng.random() < 0.34:
                zweig(x, y, a + rng.choice([-1, 1]) * rng.uniform(0.5, 1.1), b * 0.7)
            if not (-5 < x < 177 and -5 < y < 125):
                return
    for k in range(18):
        s = k % 4
        x, y, a = ((rng.uniform(0, 172), 0, PI / 2), (rng.uniform(0, 172), 120, -PI / 2), (0, rng.uniform(0, 120), 0), (172, rng.uniform(0, 120), PI))[s]
        zweig(x, y, a + rng.uniform(-0.5, 0.5), rng.uniform(1.8, 3.2))
    return t


# --- Köpfe und Figuren (Höhengitter) ----------------------------------------------------------------------------------------------------------

@tafel("f1statue", "f1stat2")
def frauenkopf(name):
    t = mauerwerk(Tafel(84, 110, 251), "sandstein", 13, 21, 0.8)
    t.koerper = []
    return t.kopf("goettin", 42, 55, 104, 13, "sandstein") if name.endswith("2") else t.kopf("frau", 42, 55, 92, 13, "sandstein")


@tafel("f3st01")
def schreikopf(_):
    t = mauerwerk(Tafel(124, 100, 252), "erdstein", 14, 25, 0.8)
    t.rahmen(22, 2, 102, 98, 5, "erdstein", 3)
    t.form(rechteck(27, 7, 97, 93), "dunkelstein", 0.2, koerper=False, ton=0.6)
    return t.kopf("schrei", 62, 50, 88, 14, "erdstein", ton=1.08)


@tafel("f3st03")
def blattkopf(_):
    t = mauerwerk(Tafel(84, 100, 253), "erdstein", 14, 21, 0.8)
    for s in (-1, 1):                                                                # Blattschwingen, von hinten nach vorn
        for k, (a, l) in enumerate(((0.75, 34), (0.3, 38), (-0.15, 41), (-0.6, 45), (-1.0, 50))):
            p = lambda q, w: (42 + s * (13 + np.cos(a + w) * q * 0.62), 48 + np.sin(a + w) * q)
            t.form([p(6, 0), p(l * 0.45, 0.2), p(l, 0), p(l * 0.45, -0.2)], "erdstein", 3 + k * 0.7, 3, ton=0.95 + 0.06 * k)
    return t.kopf("schmal", 42, 50, 74, 12, "erdstein")


@tafel("f3st04")
def schaedelnische(_):
    t = mauerwerk(Tafel(42, 40, 254, dichte=3), "erdstein", 10, 16, 0.8)
    return schaedel(t, 21, 18, 17)


@tafel("k2relief")
def zwergenhaupt(_):
    return Tafel(120, 110, 255).kopf("zwerg", 60, 55, 109, 17, "blaustein", breite=108)


@tafel("z1stat1", "z1stat2")
def holzbild(name):
    """Geschnitzte Tafel im Balkenrahmen: Schnitter bzw. Krieger mit Helm"""
    t = Tafel(172, 120, 256).bretter(0, 0, 172, 120, 9, "eiche")
    t.farbe *= 0.72
    x, y, r = (86, 50, 27) if name.endswith("1") else (86, 60, 38)
    if name.endswith("1"):
        t.huegel(86, 100, 48, 26, 8, "eiche", ton=0.85)
        t.linie([(36, 112), (52, 18)], 5, "eiche", 4, 2)
        t.form([(52, 16), (24, 20), (20, 48), (34, 32), (52, 25)], "eisen", 2, 1.6, 3)
        t.huegel(140, 46, 9, 14, 6, "dunkelholz").huegel(140, 31, 6, 6, 7, "dunkelholz")
        t.form([(144, 29), (153, 32), (144, 34)], "eisen", 1, auf=4)
        t.huegel(126, 88, 12, 22, 7, "eiche", ton=0.95, dreh=-0.5)
    else:
        for s in (-1, 1):
            t.huegel(86 + s * 50, 98, 26, 22, 10, "eiche", ton=0.9)
            for k in range(3):                                                       # Schulterplatten
                t.form(kreis(86 + s * 52, 104 + 7 * k, 25 - 4 * k, 15 - 2 * k), "eisen", 3, 3, 8 + 2 * k, ton=0.7)
    haar = ("reet", (30, 14, 4), (150, 84, 36), 0.2)
    for s in (-1, 1):
        for k in range(4):
            t.huegel(x + s * r * (0.68 + 0.05 * k), y - r * 0.1 + k * r * 0.24, r * 0.17, r * 0.26, r * 0.22, haar)
    for k in range(7):
        u = (k - 3) / 3
        t.huegel(x + u * r * 0.55, y + r * (0.98 - 0.2 * u * u), r * 0.13, r * 0.34, r * 0.3, haar, ton=0.95 + 0.1 * (k % 2))
    gesicht(t, x, y, r, ("findling", (70, 38, 16), (204, 134, 78), 0.05), r * 0.36, maul=True, streng=True)
    for s in (-1, 1):                                                                # Schnurrbart
        t.huegel(x + s * r * 0.24, y + r * 0.35, r * 0.24, r * 0.08, r * 0.4, haar, dreh=s * 0.35)
    helm = ((t.x - x) / (r * 0.86)) ** 2 + ((t.y - y + r * 0.42) / (r * 0.76)) ** 2
    m = (helm < 1) & (t.y < y - r * 0.36)
    t.form(None, "altes_eisen", 0, maske=m)
    t.hoehe[m] = (r * 0.44 * np.sqrt(np.clip(1 - helm, 0, 1)) + 2.5)[m]
    t.form(rechteck(x - r * 0.9, y - r * 0.46, x + r * 0.9, y - r * 0.3), "bronze", 3, rund=True, auf=r * 0.24)
    for s in (-1, 1):
        for k in range(8):
            t.huegel(x + s * r * (0.8 + 0.1 * k - 0.006 * k * k), y - r * (0.5 + 0.02 * k * k * 0.6), r * 0.13 * (1.2 - k * 0.1), r * 0.13 * (1.2 - k * 0.1), 7, "knochen", ton=0.8)
    t.rahmen(0, 0, 172, 120, 10, "eiche", 6)
    t.koerper, t.gitter = [], (60, 42)
    return t.ausgearbeitet(name, ("balken", (96, 58, 24), (168, 110, 54), 0.17))


@tafel("f3dwarf")
def zwergenstatue(_):
    s = "dunkelstein"
    t = Tafel(74, 97, 257)
    for k in (-1, 1):
        t.huegel(37 + k * 12, 78, 10, 17, 7, s, ton=0.95).huegel(37 + k * 14, 92, 11, 6, 8, s)
        t.huegel(37 + k * 22, 45, 10, 12, 9, s, ton=1.05).huegel(37 + k * 28, 60, 7, 13, 8, s, dreh=k * 0.2).huegel(37 + k * 28, 73, 6, 6, 9, s)
        t.form([(37 + k * 11, 15), (37 + k * 22, 10), (37 + k * 21, 0), (37 + k * 14, 8)], "knochen", 5, 2, ton=0.6)
    t.huegel(37, 52, 22, 22, 12, s).huegel(37, 60, 19, 13, 12, "dunkelstein", ton=0.8)
    t.form(rechteck(19, 63, 55, 69), "altes_eisen", 1.6, auf=10).form(rechteck(32, 62, 42, 70), "bronze", 1.6, auf=11, ton=0.8)
    for x, l in ((-8, 16), (0, 22), (8, 16)):
        t.huegel(37 + x, 36 + l * 0.3, 6, l * 0.7, 14, s, ton=1.12)
    gesicht(t, 37, 21, 15, s, 13, streng=True)
    t.huegel(37, 11, 13, 9, 14, "altes_eisen")
    t.gitter = (34, 44)
    return t.ausgearbeitet("f3dwarf", "dunkelstein", umriss=9, tiefe=13)


@tafel("f1stat4")
def vermummter(_):
    """Hagere Gestalt in schwarzer Robe, die Hände um einen Kelch"""
    tuch = ("putz", (6, 6, 8), (58, 56, 62), 0.06)
    t = Tafel(60, 90, 258)
    robe = [(30, 14), (42, 22), (48, 40), (50, 88), (10, 88), (12, 40), (18, 22)]
    t.form(robe, tuch, 7, rund=9)
    m = t.maske(robe)
    t.hoehe += (1.3 * np.sin((t.x - 30) * 0.75 * (1.3 - t.y / 200)) * np.clip((t.y - 40) / 30, 0, 1)) * m
    for s in (-1, 1):
        t.huegel(30 + s * 13, 34, 7, 12, 9, tuch, dreh=s * -0.5, ton=1.2)
        t.huegel(30 + s * 4, 31, 5, 3.6, 12, "fleisch", ton=0.8)
    t.form([(26, 22), (34, 22), (32, 28), (33, 32), (27, 32), (28, 28)], "zinn", 3, 1, 11)
    t.huegel(30, 12, 11, 12, 9, tuch, ton=0.9)
    gesicht(t, 30, 12, 9.5, "fleisch", 9, streng=True)
    t.gitter = (28, 42)
    return t.ausgearbeitet("f1stat4", ton=0.9, umriss=9, tiefe=10)


@tafel("z2statue")
def bueste(_):
    g = "bronze"
    t = Tafel(60, 95, 259)
    t.form(rechteck(6, 88, 54, 95), g, 7).form(rechteck(8, 47, 52, 53), g, 7).form(rechteck(12, 53, 48, 88), g, 5)
    for k in range(6):
        t.form(rechteck(13 + 6 * k, 55, 17.4 + 6 * k, 87), g, 2.4, rund=True, auf=4, ton=1.05)
    return t.kopf("bueste", 30, 24, 49, 11)


@tafel("k5fount1")
def wasserspeier(_):
    """Hockender Gargyl vor dunkler Nische"""
    g = ("fels", (44, 30, 12), (182, 134, 74), 0.11)
    t = Tafel(69, 100, 260, "schwarz")
    for s in (-1, 1):
        t.huegel(34.5 + s * 22, 36, 8, 24, 5, g, dreh=s * -0.25, ton=0.7)
        t.huegel(34.5 + s * 16, 72, 11, 17, 10, g, dreh=s * 0.2).huegel(34.5 + s * 16, 92, 10, 6, 11, g)
        t.huegel(34.5 + s * 14, 46, 8, 9, 10, g, ton=1.05).huegel(34.5 + s * 11, 66, 5, 19, 14, g, ton=1.08).huegel(34.5 + s * 10, 86, 6, 5, 14, g)
        t.form([(34.5 + s * 6, 14), (34.5 + s * 12, 16), (34.5 + s * 17, 1), (34.5 + s * 11, 8)], g, 7, 2, ton=0.9)
        t.form([(34.5 + s * 11, 20), (34.5 + s * 23, 15), (34.5 + s * 13, 30)], g, 5, 1.6)
    t.huegel(34.5, 56, 15, 21, 11, g, ton=0.95)
    gesicht(t, 34.5, 27, 16, g, 14, maul=True, streng=True)
    t.gitter = (32, 46)
    return t.ausgearbeitet("k5fount1", ("fels", (44, 30, 12), (206, 156, 92), 0.11))


@tafel("z1box2")
def bestie(_):
    """Geduckter Raubwolf im Verschlag, Kopf links"""
    f = ("reet", (30, 18, 8), (134, 92, 50), 0.2)
    t = Tafel(70, 60, 261)
    for x, y, a, b, z, w in ((44, 24, 23, 13, 9, 0.1), (28, 24, 14, 14, 10, 0), (60, 30, 9, 12, 7, 0), (24, 42, 5, 14, 8, 0.35), (36, 43, 4.5, 14, 6, 0.1), (58, 46, 4.5, 13, 6, -0.15), (64, 47, 4, 12, 7, 0.1)):
        t.huegel(x, y, a, b, z, f, dreh=w, ton=t.rng.uniform(0.85, 1.05))
    for x, y in ((18, 56), (36, 57), (57, 58), (64, 58)):
        t.huegel(x, y, 6, 2.6, 8, f)
    t.huegel(15, 24, 13, 11, 14, f, ton=1.05).huegel(8, 30, 9, 7, 16, f, ton=1.0)
    for x in (12, 23):
        t.form([(x - 3, 16), (x + 1, 5), (x + 5, 16)], f, 8, 2, 4, koerper=False)
    t.form([(1, 31), (18, 31), (13, 38), (4, 38)], "schwarz", 0.2, auf=12, koerper=False)
    for x in (3, 6, 9, 12, 15):
        t.form([(x - 1.2, 31), (x + 1.2, 31), (x, 35)], "leinen", 0.6, auf=12.4, koerper=False)
    for x in (9, 17):
        t.form(kreis(x, 22, 1.7, 1.2), "rot", 0.6, auf=13, koerper=False, ton=1.2)
    t.form(kreis(3, 27, 2), "schwarz", 1, auf=14, koerper=False)
    t.gitter = (32, 28)
    return t.ausgearbeitet("z1box2", umriss=13, tiefe=12)


@tafel("f1ice01")
def eisblock(_):
    """Eine im Eis eingeschlossene Gestalt"""
    t = Tafel(78, 98, 262, ("fels", (96, 142, 190), (236, 246, 255), 0.10))
    g = np.zeros_like(t.x)
    for p in (kreis(40, 22, 7, 9), [(32, 32), (49, 32), (52, 56), (47, 84), (33, 84), (30, 56)], strich(32, 36, 22, 60, 7, 5), strich(49, 36, 58, 50, 7, 5), strich(58, 50, 46, 62, 5, 4)):
        g = np.maximum(g, t.maske(p))
    malen(t, gaussian_filter(g, 1.4 * t.d), (44, 78, 128), 0.72)
    malen(t, gaussian_filter(np.clip(g - np.roll(g, 6, 1), 0, 1), 1.0 * t.d), (150, 190, 226), 0.5)
    for _k in range(9):                                                               # Risse und Glanz
        x, y, a = t.rng.uniform(0, 78), t.rng.uniform(0, 98), t.rng.uniform(-0.9, -0.5)
        l = t.rng.uniform(10, 34)
        malen(t, t.maske(strich(x, y, x + np.cos(a) * l, y + np.sin(a) * l, 2.2, 0.8)), (250, 253, 255), 0.55)
    p = t.rng.uniform(0, 1, (16, 2)) * (78, 98)
    d = np.stack([np.hypot(t.x - a, t.y - b) for a, b in p])
    t.hoehe = 1.6 * d.argmin(0) % 5 * 0.5
    t.gitter = (14, 18)
    return t


@tafel("barrier1", "barrier2", "hensger")
def figur_im_freien(name):
    """Torwächter, Zeltreihe vor dem Tor, Wanderer unter dem Baum"""
    w, h, n = {"barrier1": (60, 95, 3.2), "barrier2": (168, 80, 2.3), "hensger": (52, 78, 3.2)}[name]
    return Tafel(w, h, 263, dichte=n).ausgearbeitet(name, umriss={"barrier1": 58, "barrier2": 26, "hensger": 13}[name])
