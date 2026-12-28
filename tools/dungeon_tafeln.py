"""Einrichtung der Dungeons: eine Tafel je Material des Originals nach godot/assets/eigen/dungeon/tafeln/ (Baukasten tools/tafel.py).

    python tools/dungeon_tafeln.py [Material ...] [--bogen screens/tafeln.png]      danach Godot --import
"""
from __future__ import annotations

import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

from tafel import TAFEL, TAFELN, Tafel, kreis, rechteck, strich, tafel

# --- Türen ----------------------------------------------------------------------------------------------------------------------

def _langband(t, y, von, bis, stoff="eisen", auf=1.0):
    """Türband mit Lilienspitze, von der Angel bei `von` zur Spitze bei `bis`"""
    r = np.sign(bis - von)
    t.form([(von, y - 3), (bis - r * 14, y - 2), (bis - r * 14, y + 2), (von, y + 3)], stoff, 1.5, 0.8, auf)
    t.form([(bis - r * 15, y), (bis - r * 9, y - 5), (bis, y), (bis - r * 9, y + 5)], stoff, 1.5, 0.8, auf)
    for k in (0.12, 0.4, 0.68):
        t.nagel(von + (bis - von) * k, y, 1.3, auf=auf + 1.5)


@tafel("k2door", "k3door")
def zwergentuer(name):
    alt = name == "k3door"
    t = Tafel(148, 110, 31 + alt)
    t.bretter(0, 0, 148, 110, 7 if alt else 8, "altholz" if alt else "eiche", h=1.0)
    for y in (24, 84):
        _langband(t, y, 148, 38)
    for x in np.linspace(9, 139, 9):
        for y in (6, 104):
            t.nagel(x, y, 1.9, auf=1.0)
    t.form(rechteck(14, 46, 28, 66), "eisen", 1.6, auf=1)
    t.form(kreis(21, 53, 2.4), "schwarz", 0.5, auf=2.6, koerper=False).form(rechteck(20, 53, 22, 61), "schwarz", 0.5, auf=2.6, koerper=False)
    if alt:
        t.flecken((70, 60, 46), 0.45, 0.5)
    return t


@tafel("k2portal")
def zwergenportal(_):
    t = Tafel(118, 120, 33).bretter(0, 0, 118, 120, 6, "eiche", h=1.0)
    for y in (16, 60, 104):
        t.form(rechteck(0, y - 5, 118, y + 5), "eisen", 1.8, auf=1)
        for x in np.linspace(8, 110, 8):
            t.nagel(x, y, 2.0, auf=2.8)
    t.rahmen(0, 0, 118, 120, 5, "altes_eisen", 2.4, 1)
    return t


@tafel("f2t01")
def kerkertuer(_):
    t = Tafel(148, 110, 34).bretter(0, 0, 148, 110, 8, "eiche", h=1.0)
    for x in (34, 114):
        t.form(rechteck(x - 5, 0, x + 5, 110), "altes_eisen", 1.6, auf=1)
    for y in (18, 90):
        t.form(rechteck(0, y - 5, 148, y + 5), "altes_eisen", 2.2, auf=1)
        for x in np.linspace(9, 139, 11):
            t.nagel(x, y, 1.6, auf=3.2)
    for y in (32, 46, 60, 74):
        for x in (34, 114):
            t.nagel(x, y, 1.5, auf=2.6)
    t.form(kreis(74, 48, 4), "altes_eisen", 2.5, auf=1)
    w = np.linspace(-1.3, np.pi + 1.3, 12)
    t.linie([(74 + np.cos(a) * 11, 59 + np.sin(a) * 11) for a in w], 3.0, "eisen", 2.4, 1.2)
    return t


@tafel("f3t04")
def brettertuer(_):
    t = Tafel(148, 110, 35).bretter(0, 0, 148, 110, 7, "eiche", h=1.0)
    t.form(rechteck(0, 98, 148, 110), "eisen", 1.6, auf=1)
    for x in np.linspace(11, 137, 7):
        t.form([(x - 6, 98), (x, 87), (x + 6, 98)], "eisen", 1.6, auf=1)
        t.nagel(x, 103, 1.8, auf=2.6)
    t.form(kreis(74, 54, 9), "altes_eisen", 1.5, auf=1).form(kreis(74, 54, 6), "eisen", 4.5, rund=True, auf=2)
    return t


@tafel("f1t02", "ph_door1", "z1door")
def fluegeltuer(name):
    """Zwei Flügel mit Kassetten; Palast: Goldton, Phextempel: geschnitzt, Blutzinnen: eisenbeschlagen"""
    w, h = (172, 110) if name == "f1t02" else (148, 110)
    holz = {"f1t02": "goldholz", "ph_door1": "dunkelholz", "z1door": "altholz"}[name]
    t = Tafel(w, h, 36 + len(name), holz)
    for f in (0, 1):
        a, b = f * w / 2 + 0.6, (f + 1) * w / 2 - 0.6
        if name == "z1door":
            t.bretter(a, 0, b, h, 3, holz, h=1.0)
            for y in (14, 96):
                t.form(rechteck(a, y - 6, b, y + 6), "altes_eisen", 1.8, auf=1)
                for x in np.linspace(a + 7, b - 7, 5):
                    t.nagel(x, y, 2.0, auf=2.8)
            aussen = a if f == 0 else b
            t.form(rechteck(min(aussen, aussen + (9 if f == 0 else -9)), 0, max(aussen, aussen + (9 if f == 0 else -9)), h), "altes_eisen", 1.8, auf=1)
            t.form(rechteck(w / 2 - 7 if f == 0 else w / 2, 20, w / 2 if f == 0 else w / 2 + 7, 90), "altes_eisen", 1.4, auf=1)
            continue
        t.rahmen(a, 0, b, h, 8, holz, 2.4)
        t.form(rechteck(a + 8, 50, b - 8, 58), holz, 2.4, 1.0)
        for y0, y1 in ((8, 50), (58, h - 8)):
            t.form(rechteck(a + 11, y0 + 3, b - 11, y1 - 3), holz, 1.6, 3.0, ton=1.05)
            mx, my = (a + b) / 2, (y0 + y1) / 2
            if name == "ph_door1":                                    # Mondsichel und Sterne des Phex
                if y0 < 20:
                    aussen, innen = kreis(mx, my, 13, von=0.7, bis=5.6, n=14), kreis(mx + 5, my, 10, von=5.3, bis=1.0, n=12)
                    t.form(np.concatenate([aussen, innen]), "bronze", 1.4, 0.8, 1.6)
                else:
                    for dx, dy, r in ((0, 0, 9), (-15, -8, 4), (15, 8, 4)):
                        w8 = np.arange(8) * np.pi / 4
                        t.form([(mx + dx + np.cos(q) * (r if k % 2 == 0 else r * 0.38), my + dy + np.sin(q) * (r if k % 2 == 0 else r * 0.38)) for k, q in enumerate(w8)], "bronze", 1.4, 0.8, 1.6)
            else:
                for r, hh in ((13, 1.2), (8, 1.8)):
                    t.form([(mx, my - r), (mx + r * 1.8, my), (mx, my + r), (mx - r * 1.8, my)], holz, hh, 1.2, 1.6 + (13 - r) * 0.2)
        t.nagel(w / 2 + (-5 if f == 0 else 5), 54, 3.4, "bronze" if name != "f1t02" else "stahl", 2.4)
    t.form(rechteck(w / 2 - 0.6, 0, w / 2 + 0.6, h), "schwarz", 0.5, kerbe=True)
    return t


# --- Truhen: vorn, hinten, seitlich, Deckel ---------------------------------------------------------------------------------------

def _truhe(w, h, holz, eisen, teil, saat, schloss="stahl", ecken=9.0):
    t = Tafel(w, h, saat)
    t.bretter(0, 0, w, h, 4 if teil == "oben" else 3 + (h > 45), holz, stehend=False, h=0.8)
    t.rahmen(0, 0, w, h, 5, eisen, 1.8, 0.8)
    if teil == "oben":
        for x in (w * 0.28, w * 0.72):
            t.form(rechteck(x - 3.5, 5, x + 3.5, h - 5), eisen, 1.5, auf=0.8)
            for y in (10, h / 2, h - 10):
                t.nagel(x, y, 1.4, eisen, 2.3)
    else:
        t.form(rechteck(0, 13, w, 16.5), eisen, 1.6, auf=0.8)           # Deckelkante
        t.dunkeln((t.y > 16.5) & (t.y < 18), 0.55)
    for x, y in ((0, 0), (w, 0), (w, h), (0, h)):
        sx, sy = (1 if x == 0 else -1), (1 if y == 0 else -1)
        t.form([(x, y), (x + sx * ecken, y), (x + sx * ecken, y + sy * 4), (x + sx * 4, y + sy * ecken), (x, y + sy * ecken)], eisen, 1.0, auf=2.6)
        t.nagel(x + sx * 3.4, y + sy * 3.4, 1.5, eisen, 3.6)
    if teil == "vorn":
        m = w / 2
        t.form(rechteck(m - 7, 6, m + 7, 30), schloss, 1.6, auf=2.2)
        t.form(rechteck(m - 4.5, 4, m + 4.5, 18), schloss, 1.4, auf=3.8)
        t.form(kreis(m, 22, 1.8), "schwarz", 0.3, auf=3.8, koerper=False).form(rechteck(m - 0.8, 22, m + 0.8, 27), "schwarz", 0.3, auf=3.8, koerper=False)
    elif teil == "hinten":
        for x in (w * 0.22, w * 0.78):
            t.form(rechteck(x - 4, 7, x + 4, 24), eisen, 1.4, auf=2.2)
            t.form(rechteck(x - 5, 12.5, x + 5, 16), eisen, 2.2, rund=True, auf=2.4)
    elif teil == "seite":
        m = w / 2
        for x in (m - 9, m + 9):
            t.form(rechteck(x - 2.5, 23, x + 2.5, 29), eisen, 1.6, auf=0.8)
        t.linie([(m - 9, 26), (m - 7, 34), (m + 7, 34), (m + 9, 26)], 2.6, eisen, 1.8, 1.6)
    return t


TRUHEN = {
    "k2chest": (("rotholz", "eisen"), {"1": "hinten", "2": "vorn", "3": "seite", "4": "oben"}, "gold"),
    "z1chest": (("rotholz", "eisen"), {"1": "vorn", "2": "hinten", "3": "seite", "4": "oben"}, "gold"),
    "f01t": (("rotholz", "bronze"), {"1": "vorn", "2": "hinten", "3": "seite", "4": "oben"}, "gold"),
    "t06_": (("rotholz", "gold"), {"v": "vorn", "s": "seite", "o": "oben"}, "gold"),
    "ph_chst": (("dunkelholz", "zinn"), {"2": "vorn", "1": "seite", "3": "oben"}, "kupfer"),
}
MASSE = {"vorn": (80, 50), "hinten": (80, 50), "seite": (40, 50), "oben": (80, 40)}
for _stamm, (_stoffe, _teile, _schloss) in TRUHEN.items():
    for _z, _teil in _teile.items():
        @tafel(_stamm + _z, stoffe=_stoffe, teil=_teil, schloss=_schloss)
        def truhe(name, stoffe, teil, schloss):
            w, h = MASSE[teil] if not name.startswith("ph_") else {"vorn": (88, 50), "seite": (62, 50), "oben": (88, 62)}[teil]
            return _truhe(w, h, *stoffe, teil, sum(map(ord, name)), schloss)


# --- Stufen, Bretter, Tische, Betten ------------------------------------------------------------------------------------------------

@tafel("k2step", w=172, h=24, stoff="stein")
@tafel("f3tr01", "f3tr02", w=172, h=28, stoff="erdstein")
@tafel("f2tr01", w=172, h=24, stoff="violett")
@tafel("f2tr02", w=172, h=34, stoff="stein")
@tafel("f01tr02", w=172, h=34, stoff=None)
def stufe(name, w, h, stoff):
    if stoff is None:
        t = Tafel(w, h, 60).bretter(0, 0, w, h, 2, "hellholz", stehend=False, h=0.6)
        t.form(rechteck(0, 0, w, 4), "hellholz", 1.4, 1.2, 0.6, ton=1.1)
        for x in (12, 86, 160):
            t.nagel(x, h / 2, 0.9, "eisen", 0.6)
        return t.dunkeln(t.y > h - 3, 0.6)
    t = Tafel(w, h, 61 + sum(map(ord, name)), "dunkelstein")
    x = 0.0
    for b in t.rng.dirichlet(np.ones(5) * 9) * w:                        # behauene Blöcke mit ausgetretener Kante
        t.form(rechteck(x + 0.4, 0, x + b - 0.4, h), stoff, 1.4, 1.4, ton=t.rng.uniform(0.86, 1.1), koerper=False)
        x += b
    t.form(rechteck(0, 0, w, 4), stoff, 1.4, 1.4, 1.0, ton=1.15)
    t.dunkeln(t.y > h - 2.5, 0.6)
    return t


@tafel("z1table1")
def tischplatte(_):
    t = Tafel(128, 128, 71).bretter(0, 0, 128, 128, 7, "altholz", h=1.0)
    t.form(rechteck(0, 0, 128, 6), "altholz", 1.4, auf=1).form(rechteck(0, 122, 128, 128), "altholz", 1.4, auf=1)
    for x, y, r in ((40, 52, 9), (84, 80, 6)):                             # Weinränder
        ab = abs(np.hypot(t.x - x, t.y - y) - r)
        t.dunkeln(ab < 0.8, 0.72)
    t.form(kreis(70, 34, 3.6), "hellholz", 2.0, auf=1).nagel(70, 34, 1.4, "leinen", 3.0, 3.0)
    return t


@tafel("z1table2")
def tischseite(_):
    t = Tafel(128, 45, 72)
    for x in (0, 119):
        t.form(rechteck(x, 8, x + 9, 45), "altholz", 3.0, stehend=True)
    t.form([(9, 16), (30, 12), (98, 12), (119, 16), (119, 9), (9, 9)], "altholz", 1.6)
    t.form(rechteck(0, 0, 128, 9), "altholz", 3.4, ton=1.1)
    return t


def _tuch(t, unten, falten, saum="leinen", stoff="leinen", tiefe=2.4):
    """Hängendes Tuch mit Falten und welligem Saum"""
    xs = np.linspace(0, t.w, 40)
    kante = unten - 2.5 + 2.0 * np.cos(xs / t.w * falten * 2 * np.pi)
    m = t.y < np.interp(t.x, xs, kante)
    t.form(None, "schwarz", 0, maske=np.ones_like(m), koerper=False)
    t.form(None, stoff, 0, maske=m, koerper=False)
    anteil = np.clip(t.y / t.h * 1.6, 0.25, 1)
    t.hoehe[m] = (tiefe * (0.5 - 0.5 * np.cos(t.x / t.w * falten * 2 * np.pi)) ** 1.3 * anteil)[m]
    streif = m & (np.interp(t.x, xs, kante) - t.y < 5) & (np.interp(t.x, xs, kante) - t.y > 3)
    t.farbe[streif] = t.stoff(saum)[streif]
    return t


@tafel("f3tisch1", "f3tisch2", "f3tisch3")
def schreibtisch(name):
    """Schreibtisch aus Eiche: Platte, Front mit Schubladen und Kniefach, Seite"""
    if name.endswith("1"):
        t = Tafel(168, 84, 74).bretter(0, 0, 168, 84, 4, "eiche", stehend=False, h=0.8)
        t.rahmen(0, 0, 168, 84, 5, "eiche", 1.2, 0.8)
        t.form([(58, 24), (96, 20), (99, 50), (61, 54)], "leinen", 0.8, 0.6, 0.8, ton=0.85)                 # Pergament, Feder, Tintenfass
        for k in range(6):
            t.form(strich(64, 29 + 3.4 * k, 92 - 5 * (k % 3), 26.5 + 3.4 * k, 0.9), "schwarz", 0.1, auf=1.6, koerper=False)
        t.form(kreis(112, 28, 4.5), "zinn", 4, auf=0.8).form(kreis(112, 28, 2.6), "schwarz", 0.2, auf=4.8)
        return t.form(strich(104, 48, 122, 36, 2.6, 0.8), "leinen", 1, rund=True, auf=0.8)
    w = 172 if name.endswith("2") else 86
    t = Tafel(w, 45, 75).bretter(0, 0, w, 45, 3, "eiche", stehend=False, h=0.6)
    if w > 100:
        t.form(rechteck(63, 6, 109, 45), "schwarz", 0.2, koerper=False)
        for x0 in (4, 113):
            for y in (8, 20, 32):
                t.form(rechteck(x0, y, x0 + 55, y + 10.5), "eiche", 1.6, 1.4, 0.6, ton=t.rng.uniform(0.95, 1.12))
                t.linie([(x0 + 22, y + 4), (x0 + 24, y + 6.6), (x0 + 31, y + 6.6), (x0 + 33, y + 4)], 1.5, "bronze", 1.4, 2.0)
        for x in (0, 59, 109, 168):
            t.form(rechteck(x, 5, x + 4, 45), "eiche", 2.4, stehend=True)
    else:
        t.rahmen(0, 5, 86, 45, 6, "eiche", 1.8)
    return t.form(rechteck(0, 0, w, 6), "eiche", 3.2, ton=1.1)


@tafel("f2tisch1", "f2bett01")
def tuch_oben(name):
    if name == "f2bett01":
        t = Tafel(172, 86, 73, "tuch_gruen")
        t.form(rechteck(4, 8, 40, 78), "leinen", 5, 3)                      # Kissen und umgeschlagene Decke
        t.form(rechteck(48, 0, 58, 86), "leinen", 1.6, 1.5)
        t.hoehe += 1.0 * np.sin(t.x * 0.09 + 2 * np.sin(t.y * 0.08)) * (t.x > 60)
        return t
    t = Tafel(168, 84, 74, "leinen")
    t.hoehe += 0.5 * np.sin(t.x * 0.13 + np.sin(t.y * 0.1) * 1.4)
    for r in (5, 8):
        rand = np.minimum(np.minimum(t.x, 168 - t.x), np.minimum(t.y, 84 - t.y))
        m = abs(rand - r) < 0.8
        t.farbe[m] = t.stoff("tuch_rot")[m]
    return t


@tafel("f2tisch2", "f2tisch3")
def tuch_seite(name):
    w = 172 if name.endswith("2") else 86
    t = _tuch(Tafel(w, 45, 75), 43, 7 if w > 100 else 4, "tuch_rot")
    return t.dunkeln(True, 0.72 + 0.28 * np.clip(t.hoehe / 1.6, 0, 1))


@tafel("f2bett02", "f2bett03")
def bett_seite(name):
    w = 172 if name.endswith("2") else 86
    t = Tafel(w, 25, 76).bretter(0, 0, w, 25, 1, "hellholz", stehend=False, h=0.5)
    xs = np.linspace(0, w, 30)
    m = t.y < 8 + 1.5 * np.interp(t.x, xs, np.sin(xs * 0.16))
    t.form(None, "tuch_gruen", 2.0, 2.0, maske=m)
    for x in (0, w - 7):
        t.form(rechteck(x, 0, x + 7, 25), "hellholz", 2.4, stehend=True)
    return t


@tafel("k3bed1")
def zwergenbett(_):
    t = Tafel(172, 86, 77, "erde").bretter(0, 0, 172, 86, 5, "eiche", stehend=False)
    t.form(rechteck(6, 6, 166, 80), "leinen", 1.4, 2.0)
    t.form(rechteck(12, 10, 44, 76), "leinen", 5, 4.0, 1.0, ton=1.06)
    m = t.maske([(52, 6), (166, 6), (166, 80), (60, 80), (56, 56), (62, 36)])
    t.form([(52, 6), (166, 6), (166, 80), (60, 80), (56, 56), (62, 36)], "tuch_rot", 1.6, 1.6, 1.4)
    t.hoehe += (1.3 * np.sin(t.x * 0.11 + 1.8 * np.sin(t.y * 0.09))) * m
    m = t.maske([(120, 6), (166, 6), (166, 80), (128, 80), (118, 40)])       # Fell am Fußende
    t.form([(120, 6), (166, 6), (166, 80), (128, 80), (118, 40)], "leder", 1.4, 2.0, 2.6)
    return t


@tafel("k3bed2")
def zwergenbett_seite(_):
    t = Tafel(172, 30, 78).bretter(0, 0, 172, 30, 2, "eiche", stehend=False, h=0.8)
    for x in (0, 163):
        t.form(rechteck(x, 0, x + 9, 30), "eiche", 2.6, stehend=True, auf=0.8)
        t.nagel(x + 4.5, 8, 1.6, auf=3.4).nagel(x + 4.5, 22, 1.6, auf=3.4)
    xs = np.linspace(0, 172, 40)
    t.form(None, "tuch_rot", 1.8, 1.5, 0.8, maske=(t.y < 9 + 1.6 * np.interp(t.x, xs, np.sin(xs * 0.19))) & (t.x > 55) & (t.x < 163))
    return t


# --- Schränke und Regale ----------------------------------------------------------------------------------------------------------

SCHRANKHOLZ = {"k": "eiche", "f": "hellholz", "z": "altholz"}


@tafel("k3locke1", "f01locks", "f2schrs", "z1shelf1")
def schrankseite(name):
    w, h = {"k3locke1": (44, 90), "f01locks": (44, 100)}.get(name, (86, 110))
    holz = SCHRANKHOLZ[name[0]]
    t = Tafel(w, h, 81 + ord(name[-1])).bretter(0, 0, w, h, 2 + (w > 50) * 2, holz, h=0.6)
    for y in (0, h - 7):
        t.form(rechteck(0, y, w, y + 7), holz, 1.6, auf=0.6, ton=1.08)
    return t


@tafel("k3locke2", "f01lockv")
def schranktuer(name):
    h = 90 if name[0] == "k" else 100
    holz = SCHRANKHOLZ[name[0]]
    t = Tafel(45, h, 84, holz)
    t.rahmen(0, 0, 45, h, 6, holz, 2.2)
    t.form(rechteck(6, h * 0.46, 39, h * 0.46 + 6), holz, 2.2)
    for y0, y1 in ((6, h * 0.46), (h * 0.46 + 6, h - 6)):
        t.form(rechteck(9, y0 + 3, 36, y1 - 3), holz, 1.4, 3.0, stehend=True, ton=1.06)
    t.nagel(40.5, h * 0.52, 2.0, "bronze", 2.2)
    for y in (12, h - 12):
        t.form(rechteck(0, y - 3, 8, y + 3), "eisen", 1.0, auf=2.2)
    return t


def _gefaess(t, x, unten, breit, hoch, stoff, auf=1.0):
    """Krug, Topf oder Flasche im Regal"""
    p = [(-0.32, 0), (-0.5, 0.35), (-0.44, 0.7), (-0.24, 0.86), (-0.3, 1), (0.3, 1), (0.24, 0.86), (0.44, 0.7), (0.5, 0.35), (0.32, 0)]
    t.form([(x + a * breit, unten - b * hoch) for a, b in p], stoff, breit * 0.28, rund=True, auf=auf)
    t.form(kreis(x, unten - hoch, breit * 0.26, 1.3), "schwarz", 0.2, auf=auf + 1, koerper=False)


def _buecher(t, x0, x1, unten, hoch, auf=0.5):
    x = x0
    while x < x1 - 4:
        b, h = t.rng.uniform(3.5, 7.5), hoch * t.rng.uniform(0.72, 0.98)
        t.form(rechteck(x, unten - h, min(x + b, x1), unten), t.rng.choice(["leder", "tuch_rot", "tuch_blau", "dunkelholz", "tuch_gruen"]), 2.2, 1.2, auf, stehend=True, ton=t.rng.uniform(0.7, 1.05))
        for k in (0.2, 0.8):
            t.form(rechteck(x + 0.4, unten - h * k - 0.6, min(x + b, x1) - 0.4, unten - h * k + 0.6), "gold", 0.3, auf=auf + 2.2, koerper=False, ton=0.8)
        x += b + 0.3


def _axt(t, x, y, lang, auf=1.0):
    t.form(strich(x, y, x, y + lang, 2.6), "hellholz", 1.6, rund=True, auf=auf)
    t.form([(x - 2, y + 2), (x + 12, y - 1), (x + 16, y + 8), (x + 12, y + 16), (x - 2, y + 10)], "eisen", 1.6, 2.0, auf + 1)


@tafel("z1shelf2", "z1shelf3", "z2shelf1", "f2regal1", "f2regal2")
def regal(name):
    holz = SCHRANKHOLZ[name[0]] if name != "z2shelf1" else "dunkelholz"
    t = Tafel(172, 110, 90 + sum(map(ord, name)))
    t.bretter(0, 0, 172, 110, 7, "dunkelholz", h=0.0)
    t.dunkeln(True, 0.42)
    rng = t.rng
    boeden = {"z1shelf3": [104], "z2shelf1": [52, 104]}.get(name, [38, 72, 104])
    faecher = list(zip([6] + [b + 5 for b in boeden], boeden))
    hell = np.ones_like(t.glanz)
    for k, (y0, y1) in enumerate(faecher):
        if y0 > 100:
            continue
        vorher = t.glanz.copy()
        if name == "z1shelf3":                                                # Waffen und Rüstung
            t.form(strich(20, 100, 27, 8, 2.4), "hellholz", 1.6, rund=True, auf=1).form([(24, 14), (28, 2), (31, 15)], "stahl", 1.4, auf=1)
            _axt(t, 44, 14, 84)
            for x in (128, 140, 152, 162):
                t.form([(x - 2, 20), (x + 2, 20), (x + 1.6, 66), (x, 74), (x - 1.6, 66)], "stahl", 1.2, 1.0, 1, stehend=True)
                t.form(rechteck(x - 5, 17, x + 5, 20), "bronze", 1.6, auf=1.2).form(rechteck(x - 1.4, 8, x + 1.4, 17), "leder", 1.6, rund=True, auf=1.2)
            t.form(kreis(94, 72, 27), "eisen", 2.6, 4, 1).form(kreis(94, 72, 20), "tuch_rot", 1.2, 2, 3.0).form(kreis(94, 72, 7), "stahl", 5, rund=True, auf=3)
            t.form([(66, 12), (76, 8), (92, 8), (102, 12), (98, 36), (84, 42), (70, 36)], "stahl", 3.5, 3.5, 1)
            for x in (128, 140, 152):
                _gefaess(t, x, 103, 9, 20, "zinn")
        elif name == "z2shelf1":
            _buecher(t, 9, 60 + 25 * k, y1, 34)
            for i in range(5):                                                 # Schriftrollen, gestapelt
                t.form(kreis(98 + 30 * k + i % 3 * 9 + (i > 2) * 4.5, y1 - 4.5 - (i > 2) * 8, 4.4), "leinen", 3, 1.5, 0.5, ton=0.86)
            t.form(rechteck(130, y1 - 12, 162, y1), "tuch_rot" if k else "leinen", 3.0, 3.0, 0.5)
        else:
            x = 16.0
            if k == 0 and name in ("z1shelf2", "f2regal2"):
                for x0 in (34, 104):
                    _axt(t, x0, 10, 26)
                x = 200
            while x < 160:
                b = rng.uniform(13, 21)
                stoff = "rot" if (name == "f2regal1" and k == 2 and rng.random() < 0.6) else rng.choice(["zinn", "ton", "ton", "zinn"])
                _gefaess(t, x + b / 2 - 6, y1, b, rng.uniform(0.55, 0.92) * (y1 - y0) if stoff == "rot" else rng.uniform(0.45, 0.8) * (y1 - y0), stoff)
                x += b + rng.uniform(1, 6)
        neu = t.hoehe > 0.4
        t.glanz = np.where(neu, np.maximum(vorher, 0.92), vorher)
    t.glanz = np.where(t.hoehe > 0.4, 0.95, t.glanz) * hell
    for y in boeden:
        m = t.maske(rechteck(0, y, 172, y + 5))
        t.form(rechteck(0, y, 172, y + 5), holz, 3.2, 1.0, ton=1.05)
        t.glanz[m] = 1
    t.rahmen(0, 0, 172, 110, 6, holz, 4.0)
    rand = (t.x < 6) | (t.x > 166) | (t.y < 6) | (t.y > 104)
    t.glanz[rand] = 1
    return t


# --- Fässer und Kübel --------------------------------------------------------------------------------------------------------------

@tafel("z1cask1", "f1bucket")
def fassmantel(name):
    w, h = (60, 60) if name[0] == "z" else (54, 30)
    t = Tafel(w, h, 95).bretter(0, 0, w, h, 4, "altholz" if name[0] == "z" else "eiche", h=0.8)
    for y in ((9, 18, 42, 51) if name[0] == "z" else (5, 25)):
        t.form(rechteck(0, y - 2.4, w, y + 2.4), "eisen", 1.0, auf=0.8)
        for x in (w * 0.25, w * 0.75):
            t.nagel(x, y, 1.1, auf=1.8)
    return t


@tafel("z1cask3")
def fassdeckel(_):
    t = Tafel(100, 100, 96, "eisen").bretter(0, 0, 100, 100, 6, "altholz", h=0.8)
    t.form(rechteck(8, 44, 92, 56), "altholz", 1.6, stehend=False, auf=0.8, ton=1.1)
    t.form(kreis(50, 28, 5), "hellholz", 2.4, auf=0.8)
    return t


import dungeon_tafeln_mehr                     # noqa: E402,F401  (die übrigen Tafeln, gleiches Verzeichnis TAFEL)


def machen(name):
    f, n, mehr = TAFEL[name]
    f(n, **{k: v for k, v in mehr.items() if k != "davor"}).schreiben(name)
    return name


def bogen(ziel, namen, breit=9):
    W = Image.new("RGB", (breit * 200, 170 * (-(-len(namen) // breit))), (70, 0, 80))
    for i, n in enumerate(namen):
        a = Image.open(TAFELN / f"{n}.png").convert("RGBA")
        s = min(196 / a.width, 166 / a.height)
        a = a.resize((max(1, int(a.width * s)), max(1, int(a.height * s))), Image.BILINEAR)
        W.paste(a, (i % breit * 200, i // breit * 170), a)
    W.save(ziel)


def main():
    argumente = sys.argv[1:]
    ziel = argumente.pop(argumente.index("--bogen") + 1) if "--bogen" in argumente else None
    namen = [a for a in argumente if not a.startswith("--")] or list(TAFEL)
    with ProcessPoolExecutor(8) as p:
        print(len(list(p.map(machen, namen))), "Tafeln")
    if ziel:
        bogen(ziel, namen)


if __name__ == "__main__":
    main()
