"""Waende, Tueren und Tore der eigenen Kampfdekoration (tools/dekoration_grafik.py).

Ein Wandstil ersetzt alle Mauerstuecke einer Art (Stein: ein Feld dick, duenn: Holzwaende und Zaeune) auf einem Brett. Das
Muster laeuft ueber `P` = 4 Felder durch und wiederholt sich dann: Jedes Feld bekommt das Stueck, das zu seiner Lage im
Lauf gehoert, so passen Balken, Fenster und Fugen ueber die Felder hinweg zusammen.

Gezeichnet wird in den Koordinaten eines Laufs entlang a, Schauseite nach -b (`vorn`); die andere Richtung entsteht durch
Spiegeln. `von`/`bis` = erstes und letztes Feld. Stuecke (Namen in decor.json: `<stil>/<hoch|niedrig><Form><Lage>`):
  L, R   Lauf mit Schauseite links bzw. rechts, Lage 0-3
  E, S   vorderes Ende eines Laufs L bzw. R mit seiner Stirnseite, Lage 0-3 (nur Stein)
  V, A   vordere Ecke (beide Schauseiten aussen) und hintere Ecke (innen), nur Stein
  T, U   Tuer im Lauf L bzw. R, vier Felder
  O, Q   dieselbe Tuer offen: die Fluegel stehen nach vorn, die beiden mittleren Felder sind frei
"""
import math

import numpy as np

from dekor3d import F, Szene, drehung

P = 4
HOCH_STEIN, NIEDRIG_STEIN = 39.0, 11.0
HOCH_DUENN, NIEDRIG_DUENN = 40.0, 10.0

STOFFE_WAND = {
    "putz": {"farben": "82703c a08c5c b8a478 ccb98c dccca4 ece0c0", "rausch": (4.0, 0.10), "korn": 0.05, "heller": 0.10},
    "putz_weiss": {"farben": "7c7c80 a0a0a0 b8b8b4 ccccc4 dcdcd4 ecece4", "rausch": (4.0, 0.10), "korn": 0.05, "heller": 0.10},
    "lehm": {"farben": "4d3008 6a4818 82601c 9a7434 b28a4c c8a468", "rausch": (2.4, 0.16), "korn": 0.10},
    "balken": {"farben": "180800 200c00 301400 402008 542c10 683c18", "rausch": (2.0, 0.14), "korn": 0.07},
    "diele": {"farben": "4d2c08 643c10 7c4c18 946024 a87434 bc8a48", "rausch": (3.0, 0.10), "korn": 0.05},
    "stamm": {"farben": "281404 402008 583010 704018 885424 a06c34", "rausch": (2.6, 0.14), "korn": 0.07},
    "edelholz": {"farben": "180400 280800 401004 581808 702410 8c3c1c b05c30", "rausch": (4.0, 0.08), "korn": 0.03},
    "quader": {"farben": "38383c 505054 686868 807f7c 98968e b0ada0 c8c4b4", "rausch": (3.0, 0.12), "korn": 0.05},
    "bruch": {"farben": "202020 343430 4a4840 605c50 787262 908a76 a8a18a", "rausch": (2.6, 0.14), "korn": 0.07},
    "ziegel": {"farben": "300c04 4c1408 681c0c 802814 983820 b05030", "rausch": (2.0, 0.10), "korn": 0.07},
    "zwerg": {"farben": "0c0c14 181824 262634 363648 4a4a60 62627c 8080a0", "rausch": (3.4, 0.10), "korn": 0.04},
    "moertel": {"farben": "302c24 484034 605848 787060", "korn": 0.08},
    "scheibe": {"farben": "081018 102030 183850 306080 60a0c0", "korn": 0.05, "rausch": (3.0, 0.15)},
    "scheibe_hell": {"farben": "a86010 d89020 f0b838 ffe080", "leuchtet": True, "korn": 0.05, "heller": 0.1},
    "bronze": {"farben": "281804 483008 6c4c10 90701c b89834 e0c860", "korn": 0.05},
}

WAENDE = {}


def wand(name, art, themen, titel, gewicht=1.0, schmuck=True):
    """`schmuck`: Fackeln, Banner und Schilde duerfen davor haengen (keine Fenster oder Saeulen); `art`: stein (ersetzt FIGHTOBJ 0-19, 108-123) oder duenn (20-39)"""
    def an(f):
        WAENDE[name] = {"f": f, "art": art, "themen": themen.split(), "titel": titel, "gewicht": gewicht, "schmuck": schmuck}
        return f
    return an


class Lauf:
    """Ein Stueck Wand: Grenzen, Tiefe und Helfer zum Zeichnen"""

    def __init__(self, s, von, bis, art, tuer=None, offen=False):
        self.s, self.von, self.bis, self.tuer, self.offen = s, von, bis, tuer, offen
        self.a0, self.a1 = (von - 0.5) * F, (bis + 0.5) * F
        self.dick = F if art == "stein" else 3.0
        self.vorn = -self.dick / 2
        self.hinten = self.dick / 2
        self.h = HOCH_STEIN if art == "stein" else HOCH_DUENN

    def zufall(self, *n):
        """Fester Zufall 0..1 je Stein, wiederholt sich mit dem Muster"""
        x = 17
        for i in n:
            x = (x * 1103515245 + int(i) * 12345 + 1013904223) & 0x7FFFFFFF
        return ((x >> 8) & 0xFFFF) / 65535.0

    def kasten(self, a0, a1, h0, h1, stoff, heller=0.0, vor=0.0, tief=None, muster=None):
        """Quader an der Schauseite, `vor` steht er heraus, `tief` = Dicke (sonst durch die ganze Wand)"""
        a0, a1 = max(a0, self.a0), min(a1, self.a1)
        if a1 - a0 < 0.05:
            return
        b0 = self.vorn - vor
        b1 = self.hinten if tief is None else b0 + tief
        self.s.quader(((a0 + a1) / 2, (b0 + b1) / 2, (h0 + h1) / 2), (a1 - a0, b1 - b0, h1 - h0), stoff, heller, None, muster)

    def strebe(self, a0, h0, a1, h1, dicke, stoff, vor=0.6, heller=0.0):
        """Schraeger Balken in der Wandflaeche"""
        if (a0 + a1) / 2 < self.a0 or (a0 + a1) / 2 > self.a1:
            return
        l = math.hypot(a1 - a0, h1 - h0)
        w = -math.degrees(math.atan2(h1 - h0, a1 - a0))
        self.s.quader(((a0 + a1) / 2, self.vorn - vor + 0.6, (h0 + h1) / 2), (l, 1.2, dicke), stoff, heller, drehung(0, 0, w))

    def felder(self, schritt=1):
        """Anfaenge der Musterabschnitte, die den Lauf beruehren"""
        n = self.von // schritt * schritt
        while n <= self.bis:
            yield n, (n - 0.5) * F
            n += schritt


def bloecke(l, stoff, reihen, je_modul, fuge=0.5, streuung=0.14, vor=0.4, fugenstoff="moertel", versatz=0.5, bis_h=None):
    """Mauerverband: `reihen` Lagen, `je_modul` Steine auf vier Felder"""
    h = bis_h or l.h
    l.kasten(l.a0, l.a1, 0, h - 0.4, fugenstoff, -0.1)
    lang, hoch = P * F / je_modul, h / reihen
    for r in range(reihen):
        i = math.floor((l.a0 + 0.5 * F) / lang) - 1
        while i * lang - 0.5 * F < l.a1:
            a = (i + (versatz if r % 2 else 0)) * lang - 0.5 * F
            t = (l.zufall(r, i % je_modul) - 0.5) * 2 * streuung
            l.kasten(a + fuge / 2, a + lang - fuge / 2, r * hoch + fuge / 2, (r + 1) * hoch - fuge / 2, stoff, t, vor)
            i += 1
        # Stirnseite am Ende des Laufs: derselbe Stein, ein Block je Lage oder zwei
        tief = l.hinten - l.vorn
        teile = [(0, 1)] if tief < lang * 0.8 else [(0, 0.5), (0.5, 1)] if r % 2 else [(0, 0.25), (0.25, 0.75), (0.75, 1)]
        for k, (u, v) in enumerate(teile):
            m = l.vorn + tief * (u + v) / 2
            l.s.quader((l.a1 - 0.4, m, (r + 0.5) * hoch), (1.0, tief * (v - u) - fuge, hoch - fuge), stoff, (l.zufall(r, k, 5) - 0.5) * 2 * streuung)


def fenster(l, a, h, breit=9, hoch=11, scheibe="scheibe", rahmen="balken", kreuz=True, laden=None):
    l.kasten(a - breit / 2 - 1, a + breit / 2 + 1, h - 1, h + hoch + 1, rahmen, 0.05, 0.9, 1.4)
    l.kasten(a - breit / 2, a + breit / 2, h, h + hoch, scheibe, 0, 1.0, 1.4)
    if kreuz:
        l.kasten(a - 0.5, a + 0.5, h, h + hoch, rahmen, 0.05, 1.3, 1)
        l.kasten(a - breit / 2, a + breit / 2, h + hoch * 0.55, h + hoch * 0.55 + 1, rahmen, 0.05, 1.3, 1)
    if laden:
        for u in (-1, 1):
            m = a + u * (breit / 2 + 3.4)
            l.kasten(m - 2.1, m + 2.1, h - 0.6, h + hoch + 0.6, laden, 0.05, 1.3, 1.4, lambda p: np.where(np.abs((p[:, 2] / 2.4) % 1 - 0.5) > 0.36, -0.18, 0.0))
    l.kasten(a - breit / 2 - 2, a + breit / 2 + 2, h - 2, h - 0.8, rahmen, 0.15, 1.9, 2)


def tuer(l, blatt="holz", rahmen="quader", bogen=True, beschlag="eisen", breit=25.0, hoch=31.0, gitter=False, muster=None, feld=None):
    """Zweifluegelige Tuer in der Mitte des Tuermoduls"""
    m = (l.tuer + 1.5) * F
    r = breit / 2
    knick = hoch - r * 0.62 if bogen else hoch
    oben = lambda x: knick + (hoch - knick) * math.sqrt(max(1 - (x / r) ** 2, 0)) if bogen else hoch
    n = 10
    for i in range(n):
        x0, x1 = -r + breit * i / n, -r + breit * (i + 1) / n
        x = (x0 + x1) / 2
        o = oben(x)
        l.kasten(m + x0, m + x1, 0, o, "schwarz", 0, 0.7, 1.2)
        if l.offen:      # dahinter ist es dunkel, unten faellt etwas Licht auf die Schwelle
            l.kasten(m + x0, m + x1, 0, 1.6, rahmen or blatt, -0.25, 0.8, 1.2)
            l.kasten(m + x0, m + x1, 1.6, 3.6, rahmen or blatt, -0.55, 0.75, 1.2)
        elif gitter:
            if i % 2 == 0:
                l.kasten(m + x - 0.55, m + x + 0.55, 0, o, "eisen", 0.12, 1.1, 1)
        else:
            l.kasten(m + x0 + 0.12, m + x1 - 0.12, 0.6, o - 0.4, blatt, (l.zufall(3, i) - 0.5) * 0.16, 1.0, 1.2, muster)
    if l.offen:
        _fluegel(l, m, r, knick, blatt, beschlag, gitter, muster)
    elif gitter:
        for h in (6, 14, 22):
            l.kasten(m - r, m + r, h, h + 1.1, "eisen", 0.0, 1.2, 1)
        l.kasten(m - 1.8, m + 1.8, 11.4, 16, "eisen", 0.15, 1.6, 1)
    else:
        l.kasten(m - 0.35, m + 0.35, 0, hoch - 0.6, "schwarz", 0, 1.1, 1)
        if beschlag:
            for h in (6, hoch - r * 0.62 - 3):
                for u in (-1, 1):
                    l.kasten(min(m + u * r, m + u * 3), max(m + u * r, m + u * 3), h, h + 1.6, beschlag, 0.06, 1.4, 1)
        for u in (-1.8, 1.8):
            l.s.kette([(m + u + math.cos(w) * 1.0, l.vorn - 1.6, 14.5 + math.sin(w) * 1.3) for w in np.linspace(0, 6.3, 8)], 0.55, 0.55, "gold", 0.1)
    # Gewaende und Bogen
    if rahmen:
        steine = 6
        for u in (-1, 1):
            for i in range(steine):
                h0, h1 = knick * i / steine, knick * (i + 1) / steine
                w = 3.6 if i % 2 else 2.8
                a = m + u * (r + w / 2)
                l.kasten(a - w / 2, a + w / 2, h0 + 0.2, h1 - 0.2, rahmen, 0.12 + (l.zufall(7, i, u + 2) - 0.5) * 0.14, 1.3, 2)
        if bogen:
            for i in range(9):
                w = math.pi * (i + 0.5) / 9
                x, h = math.cos(w) * (r + 1.5), knick + math.sin(w) * (hoch - knick + 1.5)
                l.s.quader((m + x, l.vorn - 0.4, h), (3.4, 2, 4.4), rahmen, 0.12 + (l.zufall(8, i) - 0.5) * 0.14, drehung(0, 0, 90 - math.degrees(w)))
        else:
            l.kasten(m - r - 3.4, m + r + 3.4, hoch, hoch + 3, rahmen, 0.14, 1.4, 2)


def _fluegel(l, m, r, hoch, blatt, beschlag, gitter, muster):
    """Offene Tuerfluegel, rechtwinklig nach vorn geschwenkt"""
    for u in (-1, 1):
        a, b = m + u * (r - 0.6), l.vorn - 1.0
        if gitter:
            for i in range(5):
                l.s.quader((a, b - (i + 0.5) * r / 5, hoch / 2), (1.1, 1.1, hoch), "eisen", 0.12)
            for h in (6, 14, 22):
                l.s.quader((a, b - r / 2, h), (1.2, r, 1.2), "eisen", 0.05)
            continue
        for i in range(4):
            l.s.quader((a, b - (i + 0.5) * r / 4, hoch / 2 + 0.4), (1.3, r / 4 - 0.25, hoch - 0.8), blatt, (l.zufall(3, i, u + 2) - 0.5) * 0.16, None, muster)
        if beschlag:
            for h in (6, hoch - 4):
                l.s.quader((a, b - r / 2, h), (1.9, r - 1.5, 1.6), beschlag, 0.06)
        l.s.kugel((a - u * 1.2, b - r + 2.2, 14.5), 1.0, "gold", 0.1)


# --- Stein ------------------------------------------------------------------------------------------------------------

@wand("ashlar", "stein", "stadt markt burg tempel", "Saubere Quadermauer", 1.4)
def _(l):
    bloecke(l, "quader", 5, 6, 0.55, 0.10, bis_h=l.h - 3)
    l.kasten(l.a0, l.a1, l.h - 3, l.h, "quader", 0.12, 1.1)
    for n, a in l.felder():
        l.kasten(a - 0.25, a + 0.25, l.h - 3, l.h + 0.05, "moertel", -0.1, 1.15)
    if l.tuer is not None:
        tuer(l, "diele", "quader")


@wand("fieldstone", "stein", "stadt markt burg kerker gruft", "Mauer aus Bruchsteinen", 1.2)
def _(l):
    l.kasten(l.a0, l.a1, 0, l.h - 1, "moertel", 0.0)
    n = 11
    lang = P * F / n
    for r in range(8):
        i = math.floor((l.a0 + 0.5 * F) / lang) - 1
        while i * lang - 0.5 * F < l.a1 + lang:
            z = [l.zufall(r, i % n, k) for k in range(5)]
            a = (i + (0.5 if r % 2 else 0) + (z[0] - 0.5) * 0.3) * lang - 0.5 * F + lang / 2
            if l.a0 + 1 < a < l.a1 - 0.5:
                for b in ((l.vorn + 1.0, l.vorn + 5, l.vorn + 10) if r == 7 else (l.vorn + 1.0,)):
                    l.s.fels((a, b, (r + 0.5) * l.h / 8 + (z[1] - 0.5)), (lang * (0.50 + z[2] * 0.14), 2.0 if r < 7 else 3.4, 2.7 + z[3] * 0.6), "bruch", (z[4] - 0.5) * 0.3 + 0.05, 14, r * 100 + i % n)
            i += 1
        # Stirnseite
        for k in range(3):
            l.s.fels((l.a1 - 1.0, l.vorn + 2.5 + k * 4.6 + (r % 2) * 1.2, (r + 0.5) * l.h / 8), (2.0, 2.7, 2.8), "bruch", (l.zufall(r, k, 9) - 0.5) * 0.3, 14, r * 10 + k)
    if l.tuer is not None:
        tuer(l, "stamm", "quader", bogen=False)


@wand("brick", "stein", "stadt markt kerker kanzlei", "Backsteinmauer", 1.2)
def _(l):
    bloecke(l, "ziegel", 14, 12, 0.5, 0.16, 0.3, bis_h=l.h - 3)
    for r in (0, 1):
        l.kasten(l.a0, l.a1, r * 2.6, r * 2.6 + 2.4, "bruch", 0.05 - r * 0.1, 0.9)
    lang = F / 4
    for n, a in l.felder():   # Rollschicht als Abschluss
        for k in range(4):
            l.kasten(a + k * lang + 0.2, a + (k + 1) * lang - 0.2, l.h - 3, l.h, "ziegel", 0.12 + (l.zufall(n % P, k) - 0.5) * 0.2, 1.0)
    if l.tuer is not None:
        tuer(l, "holz", "bruch", gitter="kerker" in getattr(l, "themen", ()))


@wand("brick_cells", "stein", "kerker", "Backsteinmauer mit Gittertür", 1.2, schmuck=False)
def _(l):
    bloecke(l, "ziegel", 14, 12, 0.5, 0.2, 0.3, bis_h=l.h - 3)
    l.kasten(l.a0, l.a1, 0, 5, "bruch", 0, 0.9)
    l.kasten(l.a0, l.a1, l.h - 3, l.h, "bruch", 0.08, 1.0)
    for n, a in l.felder(P):
        if l.tuer is None:
            for u in (-3, 0, 3):
                l.kasten(a + 1.5 * F - 5.5, a + 1.5 * F + 5.5, 22, 32, "schwarz", 0, 0.5, 1)
                l.kasten(a + 1.5 * F + u - 0.5, a + 1.5 * F + u + 0.5, 22, 32, "eisen", 0.12, 0.9, 1)
            l.kasten(a + 1.5 * F - 6.5, a + 1.5 * F + 6.5, 20.4, 22, "bruch", 0.15, 1.3, 2)
    if l.tuer is not None:
        tuer(l, "holz", "bruch", bogen=False, gitter=True)


@wand("dwarven", "stein", "mine tempel gruft burg", "Zwergische Mauer mit Zierband", 1.3, schmuck=False)
def _(l):
    bloecke(l, "zwerg", 3, 4, 0.7, 0.08, 0.3, "schwarz", bis_h=l.h - 11)
    l.kasten(l.a0, l.a1, l.h - 11, l.h - 3, "zwerg", 0.08, 0.6)
    for n, a in l.felder():     # Rautenband
        m = a + F / 2
        for k in range(4):
            l.strebe(m + (-6.6 if k in (0, 1) else 0), l.h - 7, m + (0 if k in (0, 1) else 6.6), l.h - (4.4 if k in (0, 3) else 9.6), 0.9, "bronze", 1.0, 0.05) if k < 2 else \
                l.strebe(m, l.h - (4.4 if k == 2 else 9.6), m + 6.6, l.h - 7, 0.9, "bronze", 1.0, 0.05)
        l.kasten(m - 0.9, m + 0.9, l.h - 7.9, l.h - 6.1, "gold", 0.1, 1.1, 1)
    l.kasten(l.a0, l.a1, l.h - 3, l.h, "zwerg", 0.2, 1.3)
    for n, a in l.felder(2):    # Pfeiler
        l.kasten(a - 2.2, a + 2.2, 0, l.h - 11, "zwerg", 0.16, 1.4, 3)
        l.kasten(a - 3, a + 3, 0, 3, "zwerg", 0.1, 2.0, 3)
    if l.tuer is not None:
        zier = lambda p: np.where(np.abs(np.abs(p[:, 2] - 1) * 0.55 + np.abs(p[:, 0]) - 4.2) < 0.7, 0.35, 0.0)
        tuer(l, "zwerg", "zwerg", bogen=False, beschlag="bronze", muster=zier, hoch=27)
        m = (l.tuer + 1.5) * F
        for x, h in ((-7, 20), (-4, 17), (4, 17), (7, 20), (-6, 10), (6, 10)):
            l.kasten(m + x - 0.5, m + x + 0.5, h, h + 4, "bronze", 0.2, 1.7, 1)


@wand("marble", "stein", "tempel", "Marmorwand mit Halbsäulen", 1.6, schmuck=False)
def _(l):
    l.kasten(l.a0, l.a1, 0, l.h - 4, "marmor", 0.0)
    l.kasten(l.a0, l.a1, 0, 4, "marmor", -0.14, 1.0)
    l.kasten(l.a0, l.a1, l.h - 6.2, l.h - 4.6, "gold", 0.0, 0.7, 1)
    l.kasten(l.a0, l.a1, l.h - 4, l.h, "marmor", 0.12, 1.5)
    for n, a in l.felder(2):
        m = a + F
        if l.tuer is None or (n - l.tuer) not in (0, 1, 2):
            l.kasten(m - F * 0.62, m + F * 0.62, 8, l.h - 10, "tuch_blau", -0.02, 0.35, 1, lambda p: np.where(np.abs(p[:, 0]) > 7.4, -0.12, 0.0))
            l.kasten(m - 1, m + 1, 14, 24, "gold", 0.05, 0.7, 1)
            l.kasten(m - 3.4, m + 3.4, 18.4, 20.4, "gold", 0.05, 0.7, 1)
        if l.a0 - 1 <= a <= l.a1 + 1:
            l.s.walze((a, l.vorn, 0), 2.6, l.h - 4, "marmor", 0.10)
            for h in (0, l.h - 7):
                l.kasten(a - 3.4, a + 3.4, h, h + 3, "marmor", 0.08, 3.2, 3.4)
    if l.tuer is not None:
        tuer(l, "bronze", "marmor", beschlag="gold")


@wand("town_house", "stein", "stadt markt", "Fachwerkhaus auf Steinsockel", 2.4, schmuck=False)
def _(l):
    bloecke(l, "bruch", 2, 8, 0.5, 0.12, 0.7, bis_h=9)
    fachwerk(l, 9, l.h, True)
    if l.tuer is not None:
        tuer(l, "tuch_gruen", "balken", bogen=False, breit=19, hoch=27)


@wand("plastered", "stein", "stadt markt kanzlei", "Verputztes Haus", 1.6, schmuck=False)
def _(l):
    l.kasten(l.a0, l.a1, 0, l.h - 3, "putz_weiss", 0.0)
    l.kasten(l.a0, l.a1, 0, 5, "quader", -0.1, 0.8)
    l.kasten(l.a0, l.a1, l.h - 3, l.h, "ziegel", 0.1, 1.6, None, lambda p: np.where(np.abs((p[:, 0] / 3.5) % 1 - 0.5) > 0.4, -0.25, 0.0))
    for n, a in l.felder(P):
        if l.tuer is None:
            fenster(l, a + F * 1.0, 16, laden="tuch_blau", rahmen="diele")
            fenster(l, a + F * 3.0, 16, laden="tuch_blau", rahmen="diele")
            for k, (x, h) in enumerate(((0.1, 8), (2.0, 27), (2.2, 9), (3.8, 30))):   # abgeplatzter Putz
                for q in range(3):
                    l.kasten(a + x * F + q * 1.3, a + x * F + 3.4 + q * 1.3, h + q * 1.5, h + 1.3 + q * 1.5, "ziegel", 0.0, 0.15, 1)
    if l.tuer is not None:
        tuer(l, "tuch_blau", "quader", breit=20, hoch=28)


@wand("rock_wall", "stein", "hoehle mine", "Gewachsener Fels", 2.0)
def _(l):
    l.kasten(l.a0, l.a1, 0, l.h - 6, "bruch", -0.2)
    n = 9
    lang = P * F / n
    for r in range(5):
        for i in range(math.floor((l.a0 + 0.5 * F) / lang) - 1, math.ceil((l.a1 + 0.5 * F) / lang) + 1):
            z = [l.zufall(r, i % n, k, 5) for k in range(6)]
            a = (i + z[0]) * lang - 0.5 * F
            if not l.a0 - 0.5 < a < l.a1 - 1:
                continue
            m = (lang * (0.7 + z[2] * 0.5), 2.6 + z[3] * 2.6, 5.0 + z[4] * 4)
            l.s.fels((a, l.vorn + 2.4, r * 7.6 + 3 + z[1] * 3), m, "bruch", (z[5] - 0.5) * 0.22 - 0.02 * (4 - r), 13, r * 50 + i % n)
            if r == 4:
                l.s.fels((a, l.vorn + 8, 31 + z[1] * 6), (m[0], 6, m[2]), "bruch", (z[5] - 0.5) * 0.2, 13, r * 70 + i % n)
    for r in range(5):
        l.s.fels((l.a1 - 2.5, 0, r * 7.6 + 4), (4, 7.4, 6), "bruch", (l.zufall(r, 77) - 0.5) * 0.2, 13, r + 900)
    if l.tuer is not None:
        m = (l.tuer + 1.5) * F
        tuer(l, "diele", None, bogen=False, breit=24, hoch=28)
        for u in (-1, 1):
            l.kasten(m + u * 14 - 2, m + u * 14 + 2, 0, 30, "stamm", 0.05, 3, 4)
        l.kasten(m - 18, m + 18, 28.5, 33, "stamm", 0.12, 3.4, 4)


# --- Duenn ------------------------------------------------------------------------------------------------------------

def fachwerk(l, unten, oben, fensterlicht=False):
    """Pfosten, Riegel, Streben; ueber vier Felder: Fenster, Kreuz, Fenster, Strebe"""
    l.kasten(l.a0, l.a1, unten, oben - 0.6, "putz", 0.0)
    mitte = unten + (oben - unten) * 0.42
    for h, d in ((unten, 2.6), (mitte, 2.2), (oben - 2.8, 2.8)):
        l.kasten(l.a0, l.a1, h, h + d, "balken", 0.05, 0.8)
    for n, a in l.felder():
        k = n % P
        tuerfeld = l.tuer is not None and 0 <= n - l.tuer < P
        for x in ((a,) if k % 2 == 0 or tuerfeld else (a,)):
            l.kasten(x - 1.3, x + 1.3, unten, oben, "balken", 0.02, 0.9)
        if n == l.bis:
            l.kasten(l.a1 - 2.0, l.a1, unten, oben, "balken", 0.02, 0.9)
        if tuerfeld:
            continue
        if k == 1:
            l.strebe(a + 1, unten + 2, a + F - 1, mitte + 1, 1.9, "balken")
            l.strebe(a + 1, mitte + 1, a + F - 1, unten + 2, 1.9, "balken")
            l.strebe(a + 1, mitte + 2, a + F - 1, oben - 2, 1.9, "balken")
        elif k == 3:
            l.strebe(a + 1, oben - 2, a + F - 1, mitte + 2, 1.9, "balken")
            l.strebe(a + 1, unten + 2, a + F - 1, mitte + 1, 1.9, "balken")
        else:
            fenster(l, a + F / 2, mitte + 3.4, 7, (oben - mitte) * 0.48, "scheibe_hell" if fensterlicht and k == 0 else "scheibe")


@wand("timber_frame", "duenn", "haus taverne magier kanzlei markt", "Fachwerkwand", 2.4)
def _(l):
    fachwerk(l, 0, l.h)
    if l.tuer is not None:
        tuer(l, "diele", "balken", bogen=False, breit=19, hoch=29)


@wand("boards", "duenn", "haus taverne schiff kanzlei markt", "Sauber gezimmerte Bretterwand", 2.0)
def _(l):
    l.kasten(l.a0, l.a1, 0, l.h - 1, "schwarz")
    reihen = 8
    for r in range(reihen):
        i = l.von // P - 1
        while True:
            a = (i * P - 0.5 + (0, 2, 1, 3)[r % 4]) * F
            if a > l.a1:
                break
            l.kasten(a + 0.2, a + P * F - 0.2, r * l.h / reihen + 0.3, (r + 1) * l.h / reihen, "diele", (l.zufall(r, 3) - 0.5) * 0.14, 0.2)
            i += 1
    l.kasten(l.a0, l.a1, 0, 3, "stamm", 0.08, 0.9)
    l.kasten(l.a0, l.a1, l.h - 3, l.h, "stamm", 0.14, 1.1)
    for n, a in l.felder(2):
        l.kasten(a - 1.8, a + 1.8, 0, l.h, "stamm", 0.08, 1.0)
        for h in (7, l.h - 8):
            l.kasten(a - 0.5, a + 0.5, h, h + 1, "eisen", 0.2, 1.3, 0.8)
    if l.tuer is not None:
        tuer(l, "holz", "stamm", bogen=False, breit=20, hoch=30)


@wand("logs", "duenn", "haus taverne sumpf lager", "Blockhauswand", 1.6)
def _(l):
    n = 7
    r = l.h / n / 2
    for i in range(n):
        for v in range(l.von, l.bis + 1):
            t = (l.zufall(i, 5) - 0.5) * 0.12
            a = (v - 0.5) * F
            l.s.walze((a, 0, r + i * 2 * r), r + 0.15, F, "stamm", t, drehung(0, 0, 90), seiten=14)
        l.kasten(l.a0, l.a1, i * 2 * r - 0.5, i * 2 * r + 0.5, "lehm", 0.0, -0.3, 0.6)
    l.vorn = -r + 0.2
    if l.tuer is not None:
        tuer(l, "diele", "balken", bogen=False, breit=19, hoch=29)
    else:
        for m, a in l.felder(P):
            fenster(l, a + 2 * F, 17, 8, 9)


@wand("panelled", "duenn", "magier kanzlei haus", "Dunkle Täfelung", 1.4)
def _(l):
    l.kasten(l.a0, l.a1, 0, l.h, "edelholz", -0.05)
    l.kasten(l.a0, l.a1, 0, 3, "edelholz", 0.1, 1.0)
    l.kasten(l.a0, l.a1, 17, 19, "edelholz", 0.22, 0.9)
    l.kasten(l.a0, l.a1, l.h - 3, l.h, "edelholz", 0.22, 1.2)
    l.kasten(l.a0, l.a1, 20.5, l.h - 4.5, "tuch_gruen", -0.05, 0.2, 1, lambda p: np.where((np.abs((p[:, 0] / 3.5 + np.round(p[:, 2] / 3.5) * 0.5) % 1 - 0.5) < 0.2) & (np.abs((p[:, 2] / 3.5) % 1 - 0.5) < 0.25), 0.35, 0.0))
    for n, a in l.felder():
        l.kasten(a - 1.1, a + 1.1, 0, l.h, "edelholz", 0.12, 0.7)
        l.kasten(a + 3, a + F - 3, 5, 15, "edelholz", 0.10, 0.6, 1, lambda p: np.where((np.abs(p[:, 0]) < 2.8) & (np.abs(p[:, 2]) < 3.8), -0.16, 0.0))
        if n % P == 2 and l.tuer is None:   # Bild an der Wand
            l.kasten(a + F / 2 - 5, a + F / 2 + 5, 22.5, 34, "gold", 0.0, 0.9, 1)
            l.kasten(a + F / 2 - 4, a + F / 2 + 4, 23.5, 33, "tuch_blau", 0.0, 1.0, 1, lambda p: np.where(p[:, 2] < -1 + np.sin(p[:, 0]) * 1.2, -0.3, 0.25))
    if l.tuer is not None:
        tuer(l, "edelholz", "edelholz", bogen=False, beschlag="gold", breit=20, hoch=30)


@wand("whitewashed", "duenn", "haus taverne kanzlei markt", "Gekalkte Wand mit Holzsockel", 1.6)
def _(l):
    l.kasten(l.a0, l.a1, 0, l.h, "putz_weiss", 0.0)
    for n, a in l.felder():
        for k in range(4):
            l.kasten(a + k * F / 4 + 0.15, a + (k + 1) * F / 4 - 0.15, 0, 12, "diele", (l.zufall(n % P, k) - 0.5) * 0.16, 0.5)
    l.kasten(l.a0, l.a1, 12, 13.6, "stamm", 0.15, 1.0)
    l.kasten(l.a0, l.a1, l.h - 4, l.h, "stamm", 0.08, 1.0)
    for n, a in l.felder(P):
        l.kasten(a - 1.5, a + 1.5, 0, l.h, "stamm", 0.05, 0.9)
        if l.tuer is None:
            fenster(l, a + F, 19, 8, 11, rahmen="stamm")
            l.kasten(a + 2.4 * F, a + 3.7 * F, 25, 26.2, "stamm", 0.2, 3.0, 3.4)      # Bord mit Kruegen
            for k, t in enumerate(("lehm", "eisen", "tuch_gruen", "lehm")):
                if l.a0 < a + (2.55 + k * 0.33) * F < l.a1:
                    l.s.walze((a + (2.55 + k * 0.33) * F, l.vorn - 1.6, 26.2), 1.4, 3.6 - k % 2, t, 0.1)
    if l.tuer is not None:
        tuer(l, "diele", "stamm", bogen=False, breit=19, hoch=29)


@wand("wattle", "duenn", "haus sumpf lager", "Lehmwand mit Flechtwerk", 1.2)
def _(l):
    l.kasten(l.a0, l.a1, 0, l.h - 1, "lehm", 0.0)
    for n, a in l.felder(P):      # der Lehm ist abgefallen, das Geflecht liegt frei
        if l.tuer is None:
            for q in range(5):
                breit = (4, 7, 8, 6, 3)[q]
                l.kasten(a + 2 * F - breit, a + 2 * F + breit, 14 + q * 2.6, 16.7 + q * 2.6, "schwarz", 0, 0.1, 1)
                for k in range(-2, 3):
                    if abs(k * 3) < breit:
                        l.kasten(a + 2 * F + k * 3 - 1.4, a + 2 * F + k * 3 + 1.4, 14.4 + q * 2.6, 16.2 + q * 2.6, "holz_hell", 0.12 if (k + q) % 2 else -0.12, 0.5 if (k + q) % 2 else 0.2, 1)
    for n, a in l.felder(2):
        if l.a0 - 0.5 <= a:
            l.s.kette([(a, l.vorn - 0.3, 0), (a + 0.6, l.vorn - 0.3, l.h * 0.5), (a - 0.3, l.vorn - 0.3, l.h + 1)], 1.7, 1.5, "stamm")
    l.kasten(l.a0, l.a1, l.h - 3, l.h - 0.6, "stamm", 0.1, 0.9)
    if l.tuer is not None:
        tuer(l, "holz", "stamm", bogen=False, breit=18, hoch=28)


@wand("plank_fence", "duenn", "stadt markt steppe", "Bretterzaun", 1.6)
def _(l):
    for n, a in l.felder():
        for k in range(4):
            x = a + (k + 0.5) * F / 4
            o = l.h - 6 + (l.zufall(n % P, k) - 0.5) * 2
            l.kasten(x - 1.55, x + 1.55, 0.5, o, "diele", (l.zufall(n % P, k, 2) - 0.5) * 0.22)
            l.kasten(x - 0.8, x + 0.8, o, o + 1.6, "diele", 0.1)
    for h in (6, l.h - 12):
        l.kasten(l.a0, l.a1, h, h + 2.2, "stamm", 0.1, 0.9, 1.2)
    for n, a in l.felder(2):
        l.kasten(a - 1.6, a + 1.6, 0, l.h - 2, "stamm", 0.1, 1.2)
    if l.tuer is not None:
        tuer(l, "holz", "stamm", bogen=False, breit=22, hoch=30)


@wand("hurdle", "duenn", "stadt steppe sumpf lager", "Flechtzaun", 1.0)
def _(l):
    l.kasten(l.a0, l.a1, 1, l.h - 7, "schwarz", 0, -0.8, 1)
    for n, a in l.felder():
        for k in range(2):
            x = a + (k + 0.5) * F / 2
            l.s.kette([(x, 0, 0), (x + 0.4, 0, l.h - 4 + 2 * l.zufall(n % P, k))], 1.1, 0.8, "stamm", 0.1)
    n = 15
    for r in range(n):
        h = 1.5 + r * (l.h - 8) / n
        p = [(a, math.sin(math.pi * (a + 0.5 * F) / (F / 2) + (r % 2) * math.pi) * 1.5, h) for a in np.arange(l.a0, l.a1 + 0.1, F / 8)]
        l.s.kette(p, 1.05, 1.05, "holz_hell", (l.zufall(r, 1) - 0.5) * 0.3 - 0.12)
    if l.tuer is not None:
        tuer(l, "stamm", "stamm", bogen=False, breit=22, hoch=29)


# --- Zeichnen ---------------------------------------------------------------------------------------------------------

def _szene(stoffe, quer, niedrig, art):
    s = Szene(stoffe, "wand", 90, 90, 70, 60)
    if quer:
        s.dreh = np.array([[0, -1, 0], [-1, 0, 0], [0, 0, 1.0]])
    if niedrig:
        s.deckel = NIEDRIG_STEIN if art == "stein" else NIEDRIG_DUENN
    return s


def _abbruch(s, l, stein):
    """Niedrige Stuecke: abgetragener Rand mit einzelnen Steinen bzw. Brettern"""
    s.deckel = None
    for n in range(l.von, l.bis + 1):
        if l.tuer is not None and 0 < n - l.tuer < 3:
            continue
        for k in range(3):
            z = [l.zufall(n % P, k, q, 31) for q in range(3)]
            a = (n - 0.5 + (k + 0.5) / 3) * F
            if stein and z[0] < 0.7:
                s.fels((a, l.vorn + 3 + z[1] * 8, NIEDRIG_STEIN + 0.5), (2.6 + z[2], 2.6, 1.6 + z[1] * 1.8), stein, (z[2] - 0.5) * 0.3, 12, int(z[0] * 999))


BRUCH = {"ashlar": "quader", "fieldstone": "bruch", "brick": "ziegel", "brick_cells": "ziegel", "dwarven": "zwerg", "marble": "marmor",
         "town_house": "bruch", "plastered": "putz_weiss", "rock_wall": "bruch"}


def stuecke(name, stoffe):
    """{Stueck: (Bild, linke obere Ecke zum Fusspunkt)}"""
    w = WAENDE[name]
    art = w["art"]
    aus = {}

    def lauf(quer, niedrig, von, bis, t=None, offen=False):
        """R zaehlt gegen die Laufrichtung: Lage k liegt bei a = −k"""
        s = _szene(stoffe, quer, niedrig, art)
        l = Lauf(s, von, bis, art, t, offen)
        w["f"](l)
        if niedrig:
            _abbruch(s, l, BRUCH.get(name))
        return s

    def ab(s, x0, x1, feld, titel):
        """Spalten [x0, x1) zum Fusspunkt des Felds (a, b in der Welt)"""
        fx, fy = 10 * (feld[0] + feld[1]), 5 * (feld[0] - feld[1])
        b = s.bild(rand=0.10)
        b = b.crop((s.ox + fx + x0, 0, s.ox + fx + x1, s.h))
        k = b.getbbox()
        aus[titel] = (b.crop(k), (x0 + k[0], k[1] - s.oy - fy))

    for niedrig in (False, True):
        q = "low" if niedrig else "high"
        li = (-10, 0) if art == "stein" else (-5, 5)
        re = (0, 10) if art == "stein" else (-5, 5)
        # Laeufe: weit genug gezeichnet, dass die Nachbarn dabei sind
        s = lauf(False, niedrig, -2, 5)
        for k in range(P):
            ab(s, *li, (k, 0), "%sL%d" % (q, k))
        s = lauf(True, niedrig, -5, 2)
        for k in range(P):
            ab(s, *re, (0, k), "%sR%d" % (q, k))
        for offen, vorn, seite in ((False, "T", "U"), (True, "O", "Q")):
            s = lauf(False, niedrig, -2, 5, 0, offen)
            for k in range(P):
                ab(s, *li, (k, 0), "%s%s%d" % (q, vorn, k))
            s = lauf(True, niedrig, -5, 2, -3, offen)
            for k in range(P):
                ab(s, *re, (0, k), "%s%s%d" % (q, seite, k))
        if art != "stein":
            continue
        for k in range(P):
            s = lauf(False, niedrig, k - 1, k)
            ab(s, -10, 10, (k, 0), "%sE%d" % (q, k))
            s = lauf(True, niedrig, -k - 1, -k)
            ab(s, -10, 10, (0, k), "%sS%d" % (q, k))
        for ecke in ("V", "A", "W"):   # vorn, hinten, links
            s = _szene(stoffe, False, niedrig, art)
            grenzen = ((-1, 0), (-1, 0)) if ecke == "V" else ((0, 1), (0, 1)) if ecke == "A" else ((0, 1), (-1, 0))
            for quer in (False, True):
                s.dreh = np.array([[0, -1, 0], [-1, 0, 0], [0, 0, 1.0]]) if quer else np.eye(3)
                l = Lauf(s, *grenzen[quer], art)
                w["f"](l)
                if niedrig:
                    _abbruch(s, l, BRUCH.get(name))
                    s.deckel = NIEDRIG_STEIN
            ab(s, -10, 10, (0, 0), q + ecke + "0")
    return aus
