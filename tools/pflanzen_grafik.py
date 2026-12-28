"""Eigene Bäume und Büsche (3D-Varianten zu TREE1–3 und BUSH) nach godot/assets/eigen/nature/.

Aufbau: Stamm und Äste als Röhren mit Rinde (Fotovorlage, CC0), die Krone aus Ballen. Jeder Ballen hat einen dunklen Kern und darum
Karten mit gemalten Blattbüscheln; ihre Normalen zeigen vom Ballen weg, damit das Licht über die ganze Krone läuft. Je Art gibt es
einen Bogen mit Büscheln in vier Helligkeiten, wenige feste Farben, 1,7 Texel je Einheit wie an den Häusern.
Maße wie dort: ein Feld ist 172 breit, Boden bei y = -60, Augenhöhe y = 0.

    python tools/pflanzen_grafik.py [baum_linde busch_hasel …]      danach Godot --import
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

from haus3d import BODEN, DICHTE, WURZEL, _hex, helligkeit, rauschen

VORLAGEN = WURZEL / "tools" / "daten" / "natur_texturen"
ZIEL = WURZEL / "godot" / "assets" / "eigen" / "nature"
BUESCHEL = 64            # Texel je Büschelbild
FORMEN, STUFEN = 4, 4    # Spalten (Formen) und Zeilen (dunkel … hell) des Bogens

# Laubfarben dunkel → hell, Blattform, Blattlänge (Texel), Dichte, Tupfen (Blüten, Früchte: Farben, Anzahl, Radius)
LAUB = {
    "linde": ("161c0a 222a0f 323c15 46531d 5e6e29 7c8a38 9ca64e", "rund", 7.5, 150, None),
    "eiche": ("12170a 1c230e 2a3313 3a4519 4d5a22 65732e 82903f", "rund", 6.5, 165, None),
    "birke": ("1c220b 2c3511 424d18 5c6923 7a8733 9aa449 b8bf66", "spitz", 6.5, 95, None),
    "apfel": ("182010 263016 384620 4e5f2a 687a36 879648 a6ae5e", "rund", 7.0, 140, (("5c140c", "8e2416", "c04a2c", "d88c50"), 5, 2.6)),
    "ahorn": ("2c0e06 48180a 6c260c 903a10 b05418 c87428 dc983e", "stern", 9.0, 130, None),
    "eiche_herbst": ("1e1208 301d0c 462b10 603e16 7c541e 966c2a b0883e", "rund", 6.5, 160, None),
    "birke_herbst": ("342408 503a0c 725411 94701a b48e28 ceaa3e e0c460", "spitz", 6.5, 95, None),
    "buche_herbst": ("200b08 34110a 4c1b0d 682a12 843c1a 9e5426 b66f38", "spitz", 7.5, 150, None),
    "kastanie": ("1e1c08 302d0d 484213 625819 7e6e22 9a8630 b49e46", "finger", 11.0, 120, (("4a2c12", "6e441c", "94642c", "b88c48"), 3, 1.8)),
    "hasel": ("12180a 1c250f 2a3616 3c4a1e 51622a 6b7c3a 88964e", "rund", 8.0, 130, None),
    "rose": ("121a0c 1c2812 2a3a1a 3a4e24 4e6430 667c40 829456", "spitz", 5.5, 140, (("8a3a4a", "b86474", "d898a0", "ecc8c4"), 9, 2.8)),
    "holunder": ("141c0c 202b12 2f3e1a 425424 586c30 728540 8f9e56", "spitz", 7.5, 135, (("a09c78", "c0bc98", "dcd8b8", "eeead0"), 6, 4.2)),
    "hecke": ("0c160c 13210f 1c3014 28401c 375426 4c6a32 668444", "spitz", 7.5, 150, None),
    "flechte": ("141c14 1e2a1c 2a3a26 3a4c32 4e6240 667a50 829464", "flechte", 0, 0, None),
    "ginster": ("161c0c 222b11 313e17 445220 5a682a 74823a 909c50", "nadel", 7.0, 150, (("8a6a10", "b48e1c", "d8b434", "ecd468"), 26, 1.7)),
}
NADELN = "0a120e 121e16 1b2e20 28402a 375436 4a6a44 648457".split()
FARN = "18200a 263210 384818 4e6222 688030 88a044 a8ba60".split()

MOOSFARN = "121c0e 1c2c14 293f1d 385428 4a6a34 608244 7c9a5a".split()


def _palette(text) -> np.ndarray:
    return _hex(text if isinstance(text, str) else " ".join(text))


def _blatt(bild, x, y, winkel, lang, form, ton, rng):
    """Ein Blatt: helle und dunkle Hälfte, `ton` = Farbstufe"""
    r = int(lang) + 2
    y0, x0 = max(0, int(y) - r), max(0, int(x) - r)
    yy, xx = np.mgrid[y0:min(bild.shape[0], int(y) + r + 1), x0:min(bild.shape[1], int(x) + r + 1)] + 0.5
    if yy.size == 0:
        return
    c, s = np.cos(winkel), np.sin(winkel)
    u, v = ((xx - x) * c + (yy - y) * s) / lang, (-(xx - x) * s + (yy - y) * c) / lang
    if form == "rund":
        da = (u / 0.5) ** 2 + (v / 0.32) ** 2 < 1
    elif form == "spitz":
        da = np.abs(v) < 0.27 * np.clip(1 - np.abs(u / 0.5) ** 1.6, 0, 1)
    elif form == "nadel":
        da = (np.abs(v) < 0.09) & (np.abs(u) < 0.5)
    else:                                                 # stern, finger: Lappen
        w, ab = np.arctan2(v, u), np.hypot(u, v)
        zahl = 5 if form == "stern" else 7
        da = ab < 0.20 + 0.32 * np.abs(np.cos(w * zahl / 2)) ** (1.2 if form == "stern" else 2.5)
    bild[yy.astype(int)[da], xx.astype(int)[da]] = np.where((v * c - u * s < 0.0) if form != "nadel" else np.ones_like(da), ton + 1, ton)[da]


def bueschel(art: str, form_nr: int) -> np.ndarray:
    """Büschelbild als Farbstufen 1 … 7 (0 = leer), Tupfen 11 … 14"""
    _, form, lang, dichte, tupfen = LAUB[art]
    rng = np.random.default_rng(100 + form_nr)
    n, m = BUESCHEL, BUESCHEL / 2
    bild = np.zeros((n, n), int)
    anzahl = dichte
    for k in range(anzahl):
        w, r = rng.random() * 2 * np.pi, m * 0.90 * np.sqrt(rng.random())
        r *= 0.84 + 0.16 * np.sin(w * 3 + form_nr * 2)    # unregelmäßiger Rand
        x, y = m + r * np.cos(w), m + r * np.sin(w)
        if not lang * 0.55 < x < n - lang * 0.55 or not lang * 0.55 < y < n - lang * 0.55:
            continue
        ton = 1 + 3.6 * k / anzahl + 1.1 * (1 - y / n) + rng.normal(0, 0.55)
        _blatt(bild, x, y, w + rng.normal(0, 0.8) + (0.7 if np.cos(w) > 0 else -0.7), lang * rng.uniform(0.8, 1.15), form, int(np.clip(ton, 1, 6)), rng)
    if tupfen:
        yy, xx = np.mgrid[0:n, 0:n] + 0.5
        for _ in range(tupfen[1]):
            w, r = rng.random() * 2 * np.pi, m * 0.74 * np.sqrt(rng.random())
            x, y, gross = m + r * np.cos(w), m + r * np.sin(w), tupfen[2] * rng.uniform(0.8, 1.15)
            ab = np.hypot(xx - x, yy - y)
            if tupfen[2] > 4:                             # Dolde: lockere Punkte
                da = (np.hypot(xx - x, (yy - y) * 1.6) < gross) & (rng.random((n, n)) < 0.75)
            else:
                da = ab < gross
            licht = np.hypot(xx - x + gross * 0.35, yy - y + gross * 0.35) / gross
            bild[da] = np.clip(14.2 - licht * 2.6 + (rng.random((n, n)) - 0.5) * (1.6 if tupfen[2] > 4 else 0.2), 11, 14).astype(int)[da]
    return bild


def zweig(farben_nr: int) -> np.ndarray:
    """Nadelzweig von oben (Ansatz links), Farbstufen"""
    n = BUESCHEL
    rng = np.random.default_rng(300 + farben_nr)
    bild = np.zeros((n, n), int)
    aeste = [(2.0, n / 2, 0.0, n - 7.0)]
    for x in np.arange(6, n - 9, 5.5):
        for s in (-1, 1):
            aeste.append((x + (s > 0) * 2.5, n / 2, s * rng.uniform(0.62, 0.85), (n - x) * 0.50 * rng.uniform(0.85, 1.1) + 3))
    for nr, (x, y, w, lang) in enumerate(sorted(aeste, key=lambda a: -abs(a[2]))):
        for t in np.arange(0, lang, 1.1):
            px, py = x + t * np.cos(w), y + t * np.sin(w)
            spitze = 1 - 0.45 * t / lang
            for s in (-1, 1):
                ton = int(np.clip(1.6 + 2.6 * t / lang + (1.0 if s * np.cos(w) < 0 else 0) + rng.normal(0, 0.7), 1, 6))
                _blatt(bild, px + 2.2 * np.cos(w + s * 0.9) * spitze, py + 2.2 * np.sin(w + s * 0.9) * spitze, w + s * 0.9, 6.4 * spitze, "nadel", ton, rng)
    return bild


def wedel(nr: int) -> np.ndarray:
    """Farnwedel (Ansatz unten)"""
    n = BUESCHEL
    rng = np.random.default_rng(400 + nr)
    bild = np.zeros((n, n), int)
    for t in np.arange(0.06, 0.99, 0.066):   # Fiedern mit Lücken dazwischen, zur Spitze schmaler
        y, weit = n * (1 - t), n * 0.46 * np.sin(np.pi * (0.20 + 0.80 * t)) ** 0.9
        for s in (-1, 1):
            for u in np.arange(0.0, 1.0, 1.2 / max(weit, 2)):
                x = n / 2 + s * u * weit
                ton = int(np.clip(1.6 + 2.2 * t + 1.8 * u + (0.8 if s < 0 else 0) + rng.normal(0, 0.5), 1, 6))
                _blatt(bild, x, y - u * weit * 0.30, np.pi / 2 - s * 0.35, (4.2 * (1 - u) ** 0.6 + 1.2) * (1 - 0.35 * t), "rund", ton, rng)
    bild[int(n * 0.05):, n // 2] = 2
    return bild


def flechte(nr: int) -> np.ndarray:
    """Hängende Moosbärte (Ansatz oben)"""
    n = BUESCHEL
    rng = np.random.default_rng(500 + nr)
    bild = np.zeros((n, n), int)
    x = 3.0
    while x < n - 3:
        lang = n * (0.22 + 0.70 * rng.random() * (1 - 0.5 * abs(2 * x / n - 1)))
        dick, schwung = rng.uniform(1.2, 2.8), rng.normal(0, 2.0)
        for y in range(int(lang)):
            t = y / lang
            m, r = x + schwung * np.sin(t * 2.4), dick * (1 - t) ** 0.5
            ton = int(np.clip(4.4 - 2.4 * t + rng.normal(0, 0.7), 1, 6))
            bild[y, max(0, int(m - r)):min(n, int(m + r) + 1)] = ton
        x += dick + rng.uniform(0.6, 3.4)
    return bild


def bogen(art: str) -> Image.Image:
    """Alle Büschel einer Art: Spalten = Formen, Zeilen = Helligkeit; darunter ein undurchsichtiger dunkler Streifen für die Kerne"""
    n = BUESCHEL
    if art == "fichte":
        farben, tupfen, bilder = _palette(NADELN), None, [zweig(k) for k in range(FORMEN)]
    elif art in ("farn", "moosfarn"):
        farben, tupfen, bilder = _palette(FARN if art == "farn" else MOOSFARN), None, [wedel(k) for k in range(FORMEN)]
    elif art == "flechte":
        farben, tupfen, bilder = _palette(LAUB[art][0]), None, [flechte(k) for k in range(FORMEN)]
    else:
        farben, tupfen, bilder = _palette(LAUB[art][0]), LAUB[art][4], [bueschel(art, k) for k in range(FORMEN)]
    alle = np.zeros((n * (STUFEN + 1), n * FORMEN, 4), np.uint8)
    for zeile in range(STUFEN):
        for k, bild in enumerate(bilder):
            stufe = np.clip(bild - 1 + (zeile - 2), 0, 6)
            farbe = farben[stufe]
            if tupfen:
                da = bild > 10
                farbe[da] = _palette(tupfen[0])[np.clip(bild[da] - 11 + min(0, zeile - 2), 0, 3)]
            feld = np.dstack([farbe, np.where(bild > 0, 255, 0)])
            feld[bild == 0, :3] = farben[max(0, zeile)]
            alle[zeile * n:(zeile + 1) * n, k * n:(k + 1) * n] = feld
    # Kern: dicht gedrängte dunkle Blätter
    kern = np.zeros((n, n * FORMEN), int)
    rng = np.random.default_rng(9)
    form, lang = ("nadel", 7.0) if art in ("fichte", "farn", "moosfarn", "flechte") else (LAUB[art][1], LAUB[art][2])
    for k in range(1500):
        _blatt(kern, rng.uniform(0, n * FORMEN), rng.uniform(0, n), rng.random() * 6.3, lang, form, int(rng.integers(1, 3)), rng)
    alle[STUFEN * n:] = np.dstack([farben[np.clip(kern - 1, 0, 2)], np.full(kern.shape, 255)])
    return Image.fromarray(alle)


RINDEN = {   # Vorlage, Farbreihe, Breite der Vorlage in Einheiten
    "braun": ("rinde", "1a100a 281a10 382518 4a3220 5c402a 705036 866446 9c7a5a"),
    "rotbraun": ("rinde", "1c0e08 2c160e 402014 542c1c 683a26 7e4c32 946244 aa7a5a"),
    "grau": ("rinde_hell", "1c1814 2a241e 3a332b 4c443a 5e554a 72685c 887e70 9e9486"),
    "moor": ("rinde", "14130f 1f1d18 2c2a22 3b382e 4c483b 5f5a4a 746e5b 8b846e"),
    "wurzel": ("rinde", "140a07 20110b 301a11 422619 563423 6c442f 82563e 987052"),
    "birke": ("rinde_glatt", "1a1614 38322c 6e675c a09888 b8b09e ccc4b2 dcd6c6 ece8da"),
}


def rinde(art: str) -> Image.Image:
    """Kachelbare Rinde, 96 x 192 Texel"""
    vorlage, farben = RINDEN[art]
    palette = _palette(farben)
    bild = np.asarray(Image.open(VORLAGEN / f"{vorlage}.jpg").convert("RGB").resize((96, 192), Image.LANCZOS), float)
    wert = helligkeit(bild)
    if art == "birke":
        rng = np.random.default_rng(4)
        stufe = 5.2 + 0.7 * wert
        yy, xx = np.mgrid[0:192, 0:96]
        for _ in range(46):                               # quer liegende schwarze Risse
            y, x, lang, dick = rng.uniform(0, 192), rng.uniform(0, 96), rng.uniform(4, 17), rng.uniform(0.7, 2.0)
            dy, dx = np.abs((yy - y + 96) % 192 - 96), np.abs((xx - x + 48) % 96 - 48)
            d = (dx / lang) ** 2 + (dy / dick) ** 2
            stufe = np.where(d < 1, np.minimum(stufe, 0.4 + d * 1.6), stufe)
    else:
        stufe = 3.4 + 1.55 * wert
    raster = np.tile(np.array([[-0.2, 0.1], [0.2, -0.1]]), (96, 48))
    return Image.fromarray(palette[np.clip(np.round(stufe + raster), 0, 7).astype(int)].astype(np.uint8))


# ---- Körper

def _norm(v):
    v = np.array(v, float)
    return v / (np.linalg.norm(v) + 1e-9)


class Pflanze:
    def __init__(self, name: str, laub: str, rinde_: str, saat: int):
        self.name, self.laub, self.rinde = name, laub, rinde_
        self.rng = np.random.default_rng(saat)
        self.ecken, self.uv, self.normalen = [], [], []
        self.gruppen: dict[str, list] = {"rinde": [], "laub__cut": []}

    def _dreieck(self, gruppe, punkte, uv, normalen):
        """Vorderseite dorthin, wo die Normalen hinzeigen"""
        a, b, c = punkte
        if np.cross(b - a, c - a) @ sum(normalen) > 0:    # Reihenfolge der Dreiecke wie in haus3d: im Uhrzeigersinn = vorn
            pass
        else:
            punkte, uv, normalen = [a, c, b], [uv[0], uv[2], uv[1]], [normalen[0], normalen[2], normalen[1]]
        start = len(self.ecken) + 1
        self.ecken += punkte
        self.uv += uv
        self.normalen += normalen
        self.gruppen[gruppe].append((start, start + 1, start + 2))

    def rohr(self, punkte, radien, seiten=7, wurzeln=0.0):
        """Stamm oder Ast durch `punkte`; `wurzeln`: Wurzelanläufe am untersten Ring"""
        punkte = [np.array(p, float) for p in punkte]
        ringe, lauf = [], 0.0
        hilf = np.array([0.31, 0.12, 0.94])
        for i, (p, r) in enumerate(zip(punkte, radien)):
            t = _norm(punkte[min(i + 1, len(punkte) - 1)] - punkte[max(i - 1, 0)])
            u = _norm(np.cross(t, hilf))
            w = np.cross(t, u)
            if i:
                lauf += np.linalg.norm(p - punkte[i - 1])
            ring = []
            for k in range(seiten + 1):
                a = 2 * np.pi * k / seiten
                rr = r * (1 + (wurzeln * (0.5 + 0.5 * np.cos(a * max(3, seiten // 2) + 1)) if i == 0 else 0))
                n = np.cos(a) * u + np.sin(a) * w
                ring.append((p + n * rr, (k / seiten * max(1, round(2 * np.pi * radien[0] / 56)), -lauf / 112), n))
            ringe.append(ring)
        for unten, oben in zip(ringe, ringe[1:]):
            for k in range(seiten):
                a, b, c, d = oben[k], oben[k + 1], unten[k + 1], unten[k]
                for drei in ((a, b, c), (a, c, d)):
                    self._dreieck("rinde", [e[0] for e in drei], [e[1] for e in drei], [e[2] for e in drei])

    def karte(self, mitte, rechts, hoch, normale, stufe, form=None, biegung=0.0):
        """Büschelkarte, von beiden Seiten sichtbar, beide Seiten mit derselben Beleuchtung. `biegung`: Mitte nach vorn gezogen"""
        form = int(self.rng.integers(FORMEN)) if form is None else form
        stufe = int(np.clip(stufe, 0, STUFEN - 1))
        rand, b, h = 0.6, BUESCHEL * FORMEN, BUESCHEL * (STUFEN + 1)
        u0, u1 = (form * BUESCHEL + rand) / b, ((form + 1) * BUESCHEL - rand) / b
        v0, v1 = 1 - (stufe * BUESCHEL + rand) / h, 1 - ((stufe + 1) * BUESCHEL - rand) / h
        if self.rng.random() < 0.5 and biegung >= 0:
            u0, u1 = u1, u0
        m, r, o = np.array(mitte, float), np.array(rechts, float), np.array(hoch, float)
        p = [m - r + o, m + r + o, m + r - o, m - r - o]
        uv = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
        self._flach(p, uv, [_norm(normale)] * 4)

    def _flach(self, p, uv, n, seiten=(1, -1)):
        for s in seiten:
            for i, j, k in ((0, 1, 2), (0, 2, 3)):
                if s < 0:
                    j, k = k, j
                start = len(self.ecken) + 1
                self.ecken += [p[i], p[j], p[k]]
                self.uv += [uv[i], uv[j], uv[k]]
                self.normalen += [n[i], n[j], n[k]]
                self.gruppen["laub__cut"].append((start, start + 1, start + 2))

    def kern(self, mitte, r, ringe=4, seiten=7):
        """Undurchsichtiger dunkler Kern eines Ballens"""
        mitte, r = np.array(mitte, float), np.array(r, float)
        v0, v1 = 1 / (STUFEN + 1) - 0.004, 0.004
        dreh = self.rng.random() * 6
        def punkt(i, k):
            a, c = np.pi * i / ringe, 2 * np.pi * k / seiten + dreh
            n = np.array([np.sin(a) * np.cos(c), np.cos(a), np.sin(a) * np.sin(c)])
            return mitte + n * r, (0.01 + 0.98 * k / seiten, v0 + (v1 - v0) * i / ringe), _norm(n + (0, 0.3, 0))
        for i in range(ringe):
            for k in range(seiten):
                a, b, c, d = punkt(i, k), punkt(i, k + 1), punkt(i + 1, k + 1), punkt(i + 1, k)
                for drei in ((a, b, c), (a, c, d)):
                    if np.linalg.norm(np.cross(drei[1][0] - drei[0][0], drei[2][0] - drei[0][0])) > 1e-6:
                        self._dreieck("laub__cut", [e[0] for e in drei], [e[1] for e in drei], [e[2] for e in drei])

    def krone(self, ballen, mitte, gross=19.0, je=15, kern=0.70, haengen=0.0, licht=0.0):
        """Ballen (x, y, z, r[, flach]) mit Kern und Karten; `gross`: halbe Kartenbreite"""
        mitte = np.array(mitte, float)
        koerper = [(np.array(b[:3], float), np.array([b[3], b[3] * (b[4] if len(b) > 4 else 0.85), b[3]])) for b in ballen]
        oben, unten = max(m[1] + r[1] for m, r in koerper), min(m[1] - r[1] for m, r in koerper)
        for nr, (m, r) in enumerate(koerper):
            if kern:
                self.kern(m, r * kern)
            anzahl = max(6, round(je * (r[0] / 30) ** 1.5))
            dreh = self.rng.random() * 6
            for k in range(anzahl):                       # gleichmäßig über die Kugel verteilt
                y = 1 - 2 * (k + 0.5) / anzahl
                a = k * 2.39996 + dreh
                n = np.array([np.sqrt(1 - y * y) * np.cos(a), y, np.sqrt(1 - y * y) * np.sin(a)])
                ort = m + n * r * 0.80
                if any(j != nr and (((ort - m2) / r2) ** 2).sum() < 0.42 for j, (m2, r2) in enumerate(koerper)):
                    continue
                blick = _norm(n + self.rng.normal(0, 0.32, 3))
                auf = np.array([0, 1.0, 0]) if abs(blick[1]) < 0.92 else np.array([1.0, 0, 0])
                rechts = _norm(np.cross(auf, blick))
                hoch = np.cross(blick, rechts)
                w = self.rng.normal(0, 0.45) if haengen else self.rng.random() * 6.3
                rechts, hoch = np.cos(w) * rechts + np.sin(w) * hoch, -np.sin(w) * rechts + np.cos(w) * hoch
                g = gross * self.rng.uniform(0.88, 1.14)
                hell = 1.5 + 1.25 * n[1] + 1.1 * ((ort[1] - unten) / (oben - unten) - 0.5) + licht + self.rng.normal(0, 0.35)
                normale = n * 0.8 + _norm(ort - mitte) * 0.6 + np.array([0, 0.45, 0])
                self.karte(ort - np.array([0, haengen, 0]), rechts * g, hoch * g * (1 + haengen / 30), normale, round(hell))

    def schreiben(self) -> dict:
        ZIEL.mkdir(parents=True, exist_ok=True)
        e = np.array(self.ecken)
        zeilen = [f"# {self.name} – eigenes Modell, tools/pflanzen_grafik.py", f"mtllib {self.name}.mtl"]
        zeilen += ["v %.2f %.2f %.2f" % tuple(p) for p in e]
        zeilen += ["vt %.5f %.5f" % t for t in self.uv]
        zeilen += ["vn %.3f %.3f %.3f" % tuple(n) for n in self.normalen]
        bilder = {"rinde": f"rinde_{self.rinde}.png", "laub__cut": f"laub_{self.laub}.png"}
        mtl = ""
        for gruppe, dreiecke in self.gruppen.items():
            if dreiecke:
                zeilen.append(f"usemtl {gruppe}")
                zeilen += ["f " + " ".join(f"{i}/{i}/{i}" for i in d) for d in dreiecke]
                mtl += f"newmtl {gruppe}\nKd 1 1 1\nmap_Kd {bilder[gruppe]}\n\n"
        (ZIEL / f"{self.name}.obj").write_text("\n".join(zeilen) + "\n", encoding="utf8", newline="\n")
        (ZIEL / f"{self.name}.mtl").write_text(mtl, encoding="utf8", newline="\n")
        return {"dreiecke": sum(map(len, self.gruppen.values())), "von": e.min(0).round().tolist(), "bis": e.max(0).round().tolist()}


def _aeste(p: Pflanze, gabel, ballen, dick, seiten=5, durchhang=0.0):
    """Je Ballen ein Ast von der Gabel hinein"""
    gabel = np.array(gabel, float)
    for b in ballen:
        ziel = np.array(b[:3], float)
        mitte = gabel * 0.5 + ziel * 0.5 + np.array([0, -durchhang + 0.12 * np.linalg.norm(ziel - gabel) * 0.4, 0]) + p.rng.normal(0, 2.5, 3)
        p.rohr([gabel - (0, 5, 0), mitte, ziel], [dick, dick * 0.66, dick * 0.3], seiten)


def _laubbaum(name, laub, rinde_, saat, stamm, dick, ballen, gross=19.0, je=15, neigung=(0, 0), knick=4.0, **mehr) -> Pflanze:
    """Stamm bis zur Höhe `stamm`, darüber Ballen"""
    p = Pflanze(name, laub, rinde_, saat)
    gabel = np.array([neigung[0], stamm, neigung[1]], float)
    h = stamm - BODEN
    p.rohr([(0, BODEN - 1, 0), (0, BODEN + 7, 0), (neigung[0] * 0.3 + knick * 0.5, BODEN + h * 0.4, neigung[1] * 0.3 - knick * 0.3),
        (neigung[0] * 0.7 - knick * 0.3, BODEN + h * 0.75, neigung[1] * 0.7), gabel], [dick * 1.55, dick * 1.12, dick * 0.94, dick * 0.86, dick * 0.80], 9, 0.55)
    _aeste(p, gabel, ballen, dick * 0.5)
    m = np.mean([b[:3] for b in ballen], 0)
    p.krone(ballen, m - (0, 12, 0), gross, je, **mehr)
    return p


def _linde(name, laub, rinde_, saat):
    """Hohe, geschlossene Kuppel"""
    b = [(0, 128, 0, 32), (-30, 100, -20, 34), (30, 104, -16, 33), (4, 98, 33, 34), (-42, 62, 14, 34), (38, 64, 28, 33), (12, 66, -44, 34), (0, 78, 0, 40), (-24, 52, -36, 28)]
    return _laubbaum(name, laub, rinde_, saat, 26, 11.5, b)


def _eiche(name, laub, rinde_, saat):
    """Kurzer dicker Stamm, breite, zerklüftete Krone"""
    b = [(-52, 66, 6, 31, 0.72), (50, 74, -10, 32, 0.72), (6, 74, 52, 31, 0.72), (-8, 80, -52, 32, 0.72), (-26, 106, 22, 31, 0.75), (28, 112, -20, 30, 0.75), (2, 92, 2, 36, 0.8), (36, 52, 40, 24, 0.7), (-38, 48, -36, 24, 0.7)]
    return _laubbaum(name, laub, rinde_, saat, 14, 16.0, b, 18.0, 16, (4, -3), 7.0)


def _birke(name, laub, rinde_, saat):
    """Schlanker weißer Stamm, lockere hängende Zweige"""
    b = [(2, 132, 2, 19, 1.3), (-18, 108, 8, 23, 1.25), (19, 104, -8, 23, 1.25), (0, 88, -24, 23, 1.25), (6, 80, 26, 23, 1.25), (-26, 72, -14, 21, 1.25), (28, 66, 14, 21, 1.25), (-14, 54, 22, 17, 1.2)]
    p = _laubbaum(name, laub, rinde_, saat, 64, 7.0, b, 16.0, 22, (5, 3), 5.0, kern=0.0, haengen=5.0)
    p.rohr([(5, 62, 3), (2, 100, 2), (2, 138, 2)], [5.4, 3.4, 1.0], 6)
    return p


def _apfel(name, laub, rinde_, saat):
    """Kleiner Obstbaum: krummer kurzer Stamm, runde niedrige Krone mit Äpfeln"""
    b = [(4, 70, 2, 30, 0.8), (-32, 48, 12, 28, 0.8), (34, 50, -10, 28, 0.8), (6, 44, -36, 27, 0.8), (10, 46, 36, 27, 0.8), (-14, 58, -18, 26, 0.8)]
    return _laubbaum(name, laub, rinde_, saat, 4, 9.0, b, 17.0, 16, (7, 2), 8.0)


def _ahorn(name, laub, rinde_, saat):
    """Eiförmige Krone, unten breit"""
    b = [(0, 136, 0, 24), (-20, 112, 12, 29), (22, 108, -12, 29), (-34, 80, -18, 31), (36, 78, 18, 31), (0, 82, 38, 31), (4, 78, -40, 31), (0, 60, 0, 36), (-38, 52, 24, 25)]
    return _laubbaum(name, laub, rinde_, saat, 22, 11.0, b, 19.0, 15, (-3, 2), 4.0)


def _buche(name, laub, rinde_, saat):
    """Glatter grauer Stamm, Krone in Etagen"""
    b = [(4, 130, -4, 25, 0.7), (-26, 112, 8, 28, 0.62), (30, 102, 6, 29, 0.62), (-4, 96, 36, 28, 0.62), (0, 90, -40, 29, 0.62), (-46, 74, -8, 28, 0.6), (46, 66, -18, 28, 0.6), (8, 74, 6, 36, 0.7), (-20, 56, 40, 26, 0.6), (18, 52, 44, 20, 0.6)]
    return _laubbaum(name, laub, rinde_, saat, 30, 12.0, b, 18.0, 17, (3, 4), 3.0)


def _fichte(name, laub, rinde_, saat):
    """Nadelbaum: Kränze hängender Zweige um einen dunklen Kegel"""
    p = Pflanze(name, laub, rinde_, saat)
    p.rohr([(0, BODEN - 1, 0), (0, BODEN + 8, 0), (1, 20, 0), (0, 100, 0), (0, 158, 0)], [13, 9, 7.5, 4.4, 0.8], 8, 0.5)
    for y, r in ((-6, 24), (34, 19), (76, 12)):
        p.kern((0, y + 14, 0), (r, 34, r), 4, 7)
    hoehen = np.linspace(-26, 146, 13)
    for i, y in enumerate(hoehen):
        t = i / (len(hoehen) - 1)
        lang = (72 * (1 - t) ** 0.92 + 11) * (0.94 + 0.12 * (i % 2))
        zahl = max(5, round(11 - 5 * t))
        for k in range(zahl):
            a = 2 * np.pi * (k + 0.5 * (i % 2)) / zahl + p.rng.normal(0, 0.10)
            l = lang * p.rng.uniform(0.88, 1.08)
            aus, quer = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
            breit = min(l * 0.52, 2.1 * np.pi * l / zahl * 0.46 + 5)
            fall = l * (0.34 + 0.16 * (1 - t))
            innen, aussen = np.array([0, y + 9, 0]) + aus * 2, np.array([0, y + 9 - fall, 0]) + aus * l
            form, stufe = int(p.rng.integers(FORMEN)), int(np.clip(round(1.1 + 1.6 * t + p.rng.normal(0, 0.45)), 0, 3))
            b, h = BUESCHEL * FORMEN, BUESCHEL * (STUFEN + 1)
            u0, u1 = (form * BUESCHEL + 0.6) / b, ((form + 1) * BUESCHEL - 0.6) / b
            v = [1 - (stufe * BUESCHEL + z) / h for z in (0.6, BUESCHEL / 2, BUESCHEL - 0.6)]
            senk = np.array([0, breit * 0.42, 0])         # Zweig als flaches Dach: Mittelrippe oben, Seiten hängen
            n0 = _norm(aus * 0.55 + (0, 0.75, 0))
            for s, vv in ((-1, v[0]), (1, v[2])):
                ecken = [innen, aussen, aussen + quer * breit * s - senk, innen + quer * breit * s - senk]
                n = _norm(n0 + quer * s * 0.45)
                p._flach(ecken, [(u0, v[1]), (u1, v[1]), (u1, vv), (u0, vv)], [n0, n0, n, n])
    for a in (0, np.pi / 3, 2 * np.pi / 3):               # Spitze
        q = np.array([np.cos(a), 0, np.sin(a)])
        m, b, h = np.array([0, 152, 0.0]), BUESCHEL * FORMEN, BUESCHEL * (STUFEN + 1)
        z0, z1 = 1 - (2 * BUESCHEL + 0.6) / h, 1 - (3 * BUESCHEL - 0.6) / h
        p._flach([m - q * 9 + (0, -16, 0), m - q * 9 + (0, 14, 0), m + q * 9 + (0, 14, 0), m + q * 9 + (0, -16, 0)],
            [(0.6 / b, z0), ((BUESCHEL - 0.6) / b, z0), ((BUESCHEL - 0.6) / b, z1), (0.6 / b, z1)], [_norm(q * 0.3 + (0, 1, 0))] * 4)
    return p


def _busch(name, laub, rinde_, saat, ballen, gross=14.0, je=24, kern=0.72, staemme=5, **mehr):
    """Busch: die Gruppe kann hineintreten, deshalb bleibt alles unter Augenhöhe"""
    p = Pflanze(name, laub, rinde_, saat)
    for b in ballen[:staemme]:
        fuss = np.array([b[0] * 0.55, BODEN - 1, b[2] * 0.55])
        p.rohr([fuss, (fuss + b[:3]) / 2 + p.rng.normal(0, 2, 3), b[:3]], [2.6, 1.9, 1.0], 5)
    m = np.mean([b[:3] for b in ballen], 0)
    p.krone(ballen, (m[0], BODEN, m[2]), gross, je, kern, **mehr)
    return p


def busch_hasel():
    return _busch("busch_hasel", "hasel", "braun", 21, [(0, -33, 0, 26), (-32, -36, 12, 25), (30, -35, -10, 26), (4, -36, 34, 24), (-4, -37, -34, 24), (-34, -43, -28, 18), (34, -43, 28, 18)])


def busch_rose():
    return _busch("busch_rose", "rose", "rotbraun", 22, [(-8, -34, 4, 25), (22, -38, -18, 23), (-30, -41, -20, 21), (18, -40, 26, 22), (-26, -42, 30, 19), (44, -47, 6, 14), (2, -46, -42, 15)], 13.0, 27)


def busch_holunder():
    return _busch("busch_holunder", "holunder", "grau", 23, [(-20, -30, -14, 25), (22, -32, 12, 26), (6, -36, -36, 22), (-12, -36, 32, 23), (-46, -44, 10, 16), (48, -45, -18, 15)], 14.0, 25)


def busch_ginster():
    return _busch("busch_ginster", "ginster", "braun", 24, [(-24, -38, 10, 22, 1.0), (18, -36, -14, 24, 1.0), (14, -42, 28, 19, 1.0), (-20, -43, -30, 18, 1.0), (46, -47, 14, 14, 1.0)], 13.0, 30)


def busch_farn():
    """Adlerfarn: Stauden aus gebogenen Wedeln"""
    p = Pflanze("busch_farn", "farn", "braun", 25)
    for x, z, gross in ((0, 0, 1.0), (-42, 18, 0.86), (38, -22, 0.9), (22, 40, 0.8), (-26, -42, 0.82), (52, 24, 0.6), (-54, -16, 0.62)):
        zahl = round(10 * gross) + 2
        for k in range(zahl):
            a = 2 * np.pi * k / zahl + p.rng.normal(0, 0.15)
            aus, quer = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
            l, breit = 40 * gross * p.rng.uniform(0.85, 1.1), 11.5 * gross
            innen = k % 3 == 0
            hoch = (46 if innen else 32) * gross * p.rng.uniform(0.9, 1.05)
            weit = l * (0.62 if innen else 1.0)
            weg = [np.array([x, BODEN, z]) + aus * weit * t + np.array([0, hoch * np.sin(np.pi * 0.62 * t) , 0]) for t in (0, 0.4, 0.75, 1.0)]
            form, stufe = int(p.rng.integers(FORMEN)), int(np.clip(round((1.8 if innen else 1.2) + p.rng.normal(0, 0.5)), 0, 3))
            b, h = BUESCHEL * FORMEN, BUESCHEL * (STUFEN + 1)
            u0, u1 = (form * BUESCHEL + 0.6) / b, ((form + 1) * BUESCHEL - 0.6) / b
            hoehe = [1 - ((stufe + 1) * BUESCHEL - 0.6 - (BUESCHEL - 1.2) * t) / h for t in (0, 0.38, 0.72, 1.0)]
            for i in range(3):
                n = _norm(aus * 0.3 + (0, 1, 0) + aus * 0.35 * i)
                p._flach([weg[i + 1] - quer * breit, weg[i + 1] + quer * breit, weg[i] + quer * breit, weg[i] - quer * breit],
                    [(u0, hoehe[i + 1]), (u1, hoehe[i + 1]), (u1, hoehe[i]), (u0, hoehe[i])], [n] * 4)
    return p


# ---- Sumpf

def _kahler_baum(name, saat, stamm, aeste, bart=9):
    """Abgestorbener Baum: krummer Stamm und verdrehte Äste, daran hängen Moosbärte"""
    p = Pflanze(name, "flechte", "moor", saat)
    p.rohr([(0, BODEN - 1, 0), (0, BODEN + 6, 0), *stamm], [15.0, 10.5, *np.linspace(9.0, 5.0, len(stamm))], 8, 0.7)
    for gabel, *weg in aeste:
        start = np.array(stamm[gabel], float)
        punkte = [start, *[np.array(q, float) for q in weg]]
        dick = (6.2, 5.6, 4.8, 4.4)[min(gabel, 3)]
        p.rohr(punkte, np.linspace(dick, 0.5, len(punkte)), 6)
        for a, b in zip(punkte, punkte[1:]):
            for t in (0.35, 0.8):
                m, quer = a + (b - a) * t, (b - a) * (1, 0, 1)
                if np.linalg.norm(quer) < 4 or p.rng.random() > bart / 10:
                    continue
                quer = _norm(quer)
                g = p.rng.uniform(9, 15)
                p.karte(m - (0, g * 0.95, 0), quer * g * 0.8, np.array([0, g, 0]), _norm(np.cross(quer, (0, 1, 0)) + (0, 0.6, 0)), int(p.rng.integers(1, 4)))
    return p


def sumpfbaum_a():
    return _kahler_baum("sumpfbaum_a", 41, [(7, -36, 2), (2, -10, -3), (-9, 12, 2), (-6, 32, 6)], [
        (3, (-2, 50, 4), (-13, 62, 0), (-10, 74, -6)), (3, (10, 42, 12), (22, 40, 18), (28, 52, 16)),
        (2, (-28, 20, -4), (-44, 14, -10), (-60, 22, -8), (-68, 34, -14)), (1, (22, 2, -8), (40, 4, -14), (52, 18, -12), (66, 14, -20)),
        (2, (-6, 24, -22), (-14, 26, -42), (-8, 38, -54)), (1, (6, 0, 20), (0, 8, 40), (8, 22, 54))])


def sumpfbaum_b():
    """Gabelt sich dicht über dem Boden"""
    return _kahler_baum("sumpfbaum_b", 42, [(-4, -40, -2), (-12, -14, 3), (-24, 10, 4), (-30, 34, -2)], [
        (3, (-26, 52, -8), (-36, 66, -10)), (3, (-46, 40, 4), (-60, 34, 12), (-66, 46, 16)),
        (0, (18, -18, -6), (30, 8, -4), (28, 34, -10), (40, 54, -8), (36, 70, -14)), (0, (12, -20, 14), (22, -4, 34), (18, 16, 48)),
        (2, (-20, 20, -24), (-28, 18, -44), (-24, 30, -58)), (1, (-34, -6, 18), (-46, 2, 36))], 10)


def sumpfbaum_c():
    """Abgebrochener Stumpf mit wenigen Ästen"""
    return _kahler_baum("sumpfbaum_c", 43, [(4, -38, 0), (0, -16, 4), (5, 4, 6)], [
        (2, (4, 14, 4), (0, 22, 8)), (2, (10, 12, 10), (14, 26, 12)), (1, (-22, -4, 0), (-38, 0, -8), (-44, 14, -6), (-58, 18, -14)), (0, (24, -24, -10), (44, -22, -22), (56, -10, -24)),
        (1, (6, -6, 26), (2, 0, 44))], 10)


def _wurzelstock(name, saat, zahl, halb):
    """Wurzelwerk, das aus dem Moor ragt, darauf Farn- und Grasbüschel"""
    p = Pflanze(name, "moosfarn", "wurzel", saat)
    rng = p.rng
    for k in range(zahl):
        a = 2 * np.pi * k / zahl + rng.normal(0, 0.2)
        d, q = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
        weit, hoch = halb * rng.uniform(0.5, 1.2), rng.uniform(9, 27)
        s = rng.normal(0, 11)
        p.rohr([(0, BODEN + 15, 0), d * weit * 0.3 + (0, BODEN + hoch, 0), d * weit * 0.65 + q * s + (0, BODEN + hoch * 0.75, 0), d * weit * 0.85 + q * s * 1.5 + (0, BODEN + 7, 0), d * weit + q * s * 2 + (0, BODEN - 2, 0)],
            np.array([6.5, 5.4, 4.3, 3.2, 2.0]) * rng.uniform(0.7, 1.1), 6)
    p.rohr([(0, BODEN - 1, 0), (1, BODEN + 18, 0), (-2, BODEN + 33, 2)], [11, 9, 6.5], 8, 0.5)
    for nr in range(22):                                  # Farn oben und zwischen den Wurzeln
        a = rng.random() * 6.3
        d = np.array([np.cos(a), 0, np.sin(a)])
        g = rng.uniform(8, 13)
        ort = d * rng.uniform(2, 12) + (0, BODEN + 26 + g * 0.6, 0) if nr < 8 else d * rng.uniform(16, 40) + (0, BODEN + g * 0.8, 0)
        p.karte(ort, np.array([-d[2], 0, d[0]]) * g * 0.7, _norm(d * 0.7 + (0, 1, 0)) * g, _norm(d * 0.4 + (0, 1, 0)), int(rng.integers(1, 4)))
    return p


def _hecke(name, saat):
    """Undurchdringliches Gestrüpp an einer Feldkante (vorn, -z), mannshoch; dahinter ist nichts"""
    p = Pflanze(name, "hecke", "moor", saat)
    rng = p.rng
    ballen = []
    for reihe, (y, r) in enumerate(((-37, 27), (0, 27), (36, 25))):
        for k in range(4):
            x = -61.5 + k * 41 + (reihe % 2) * 6 - 3 + rng.normal(0, 3)
            ballen.append((x, y + rng.normal(0, 4), -64 + rng.normal(0, 3), r * rng.uniform(0.9, 1.08), 1.0))
    for k in range(6):                                    # Stämmchen
        x = -72 + k * 29 + rng.normal(0, 5)
        p.rohr([(x, BODEN - 1, -74), (x + rng.normal(0, 7), -30, -80), (x + rng.normal(0, 12), 4, -68)], [3.0, 2.2, 1.0], 5)
    p.krone(ballen, (0, -30, 60), 15.5, 14, 0.86)
    return p


ALLE = {
    "sumpfbaum_a": sumpfbaum_a, "sumpfbaum_b": sumpfbaum_b, "sumpfbaum_c": sumpfbaum_c,
    "wurzelstock_a": lambda: _wurzelstock("wurzelstock_a", 44, 13, 56), "wurzelstock_b": lambda: _wurzelstock("wurzelstock_b", 45, 11, 50),
    "hecke_a": lambda: _hecke("hecke_a", 46), "hecke_b": lambda: _hecke("hecke_b", 47), "hecke_c": lambda: _hecke("hecke_c", 48),
    "baum_linde": lambda: _linde("baum_linde", "linde", "braun", 1), "baum_eiche": lambda: _eiche("baum_eiche", "eiche", "braun", 2),
    "baum_birke": lambda: _birke("baum_birke", "birke", "birke", 3), "baum_fichte": lambda: _fichte("baum_fichte", "fichte", "rotbraun", 4),
    "baum_apfel": lambda: _apfel("baum_apfel", "apfel", "grau", 5),
    "herbst_ahorn": lambda: _ahorn("herbst_ahorn", "ahorn", "rotbraun", 6), "herbst_eiche": lambda: _eiche("herbst_eiche", "eiche_herbst", "braun", 7),
    "herbst_birke": lambda: _birke("herbst_birke", "birke_herbst", "birke", 8), "herbst_buche": lambda: _buche("herbst_buche", "buche_herbst", "grau", 9),
    "herbst_kastanie": lambda: _linde("herbst_kastanie", "kastanie", "rotbraun", 10),
    "busch_hasel": busch_hasel, "busch_rose": busch_rose, "busch_holunder": busch_holunder, "busch_ginster": busch_ginster, "busch_farn": busch_farn,
}


def main():
    namen = sys.argv[1:] or list(ALLE)
    ZIEL.mkdir(parents=True, exist_ok=True)
    pflanzen = [ALLE[n]() for n in namen]
    for art in sorted({p.laub for p in pflanzen}):
        bogen(art).save(ZIEL / f"laub_{art}.png", optimize=True)
    for art in sorted({p.rinde for p in pflanzen}):
        rinde(art).save(ZIEL / f"rinde_{art}.png", optimize=True)
    for p in pflanzen:
        print(p.name, p.schreiben())


if __name__ == "__main__":
    main()
