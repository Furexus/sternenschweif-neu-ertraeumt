"""Köpfe und Figuren für die Tafeln der Dungeons: Höhenbilder der CC0-Vorlagen (`daten/koepfe/`) verschieben, mischen und
verformen (Löwenmähne als Bart, Stierhörner am Helm, aufgerissener Mund). Ergebnis ist eine `Leinwand` in Bildpunkten;
`Tafel.kopf` setzt sie mit Stoffen und Tiefe auf die Tafel.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, median_filter

DATEN = Path(__file__).parent / "daten" / "koepfe"
_vorlagen = {}
LEER = -9999.0


def vorlage(name):
    if name not in _vorlagen:
        roh = np.asarray(Image.open(DATEN / f"{name}.png")).astype(float)
        z = np.where(roh > 0, roh / 100.0, LEER)
        z = np.where(roh > 0, median_filter(z, 3), LEER)
        h, b = z.shape
        spitze = z[int(h * 0.2):int(h * 0.75), int(b * 0.25):int(b * 0.75)].max() if name != "bueste" else z.max()
        _vorlagen[name] = np.where(roh > 0, z - spitze, LEER)              # Nasenspitze = 0
    return _vorlagen[name]


def glocke(r):
    return np.exp(-r * r)


class Leinwand:
    def __init__(self, b=400, h=500):
        self.z = np.full((h, b), LEER)
        self.art = np.zeros((h, b), int)          # Nummer des Stoffs je Punkt
        self.ton = np.ones((h, b))
        self.y, self.x = np.mgrid[0:h, 0:b].astype(float)

    def _auf(self, z, art, ton=1.0):
        m = z > self.z
        self.z, self.art, self.ton = np.where(m, z, self.z), np.where(m, art, self.art), np.where(m, ton, self.ton)
        return self

    def lege(self, name, anker, nach, s=1.0, dz=0.0, art=0, sicht=None, ohne=None, sx=None, tief=1.0, dreh=0.0, spiegeln=False, weich=70):
        """Vorlage so auflegen, dass ihr Punkt `anker` auf `nach` liegt; `sicht`: Ellipse (x, y, rx, ry) der Vorlage, die bleibt"""
        v = vorlage(name)
        c, d = np.cos(dreh), np.sin(dreh)
        X, Y = self.x - nach[0], self.y - nach[1]
        u, w = (X * c + Y * d) / (sx or s), (-X * d + Y * c) / s
        u = (-u if spiegeln else u) + anker[0]
        w = w + anker[1]
        z = map_coordinates(v, [w, u], order=1, cval=LEER)
        leer = z < -900
        z = np.where(leer, 0, z) * s * tief + dz
        if sicht:
            r = np.hypot((u - sicht[0]) / sicht[2], (w - sicht[1]) / sicht[3])
            z = z - weich * np.clip(r - 1, 0, 1) ** 2 * 4
            leer |= r > 1.5
        if ohne:
            leer |= np.hypot((u - ohne[0]) / ohne[2], (w - ohne[1]) / ohne[3]) < 1
        return self._auf(np.where(leer, LEER, z), art)

    def buckel(self, x, y, rx, ry, h, auf=0.0, art=0, dreh=0.0, ton=1.0):
        """Halbes Ellipsoid"""
        c, s, g = np.cos(dreh), np.sin(dreh), max(rx, ry) + 1
        n, m = self.z.shape
        teil = np.s_[max(0, int(y - g)):min(n, int(y + g) + 2), max(0, int(x - g)):min(m, int(x + g) + 2)]
        X, Y = self.x[teil] - x, self.y[teil] - y
        r = ((X * c + Y * s) / rx) ** 2 + ((-X * s + Y * c) / ry) ** 2
        z = auf + h * np.sqrt(np.clip(1 - r, 0, 1))
        w = (r < 1) & (z > self.z[teil])
        self.z[teil][w], self.art[teil][w], self.ton[teil][w] = z[w], art, ton
        return self

    def druck(self, x, y, rx, ry, h, dreh=0.0):
        """Weich eindrücken (h < 0) oder herausziehen"""
        c, s = np.cos(dreh), np.sin(dreh)
        u, w = ((self.x - x) * c + (self.y - y) * s) / rx, (-(self.x - x) * s + (self.y - y) * c) / ry
        self.z = np.where(self.z > LEER / 2, self.z + h * np.exp(-(u * u + w * w)), self.z)
        return self

    def horn(self, punkte, dick0, dick1, z0=0.0, z1=0.0, art=0, ringe=True):
        """Gebogenes Horn durch die Punkte (Bézier), Dicke und Höhe laufen von der Wurzel zur Spitze"""
        p = np.array(punkte, float)
        for t in np.linspace(0, 1, 90):
            q = p.copy()
            while len(q) > 1:
                q = q[:-1] * (1 - t) + q[1:] * t
            d = dick0 + (dick1 - dick0) * t
            d *= 1 + (0.07 * np.sin(t * 70) if ringe else 0)
            self.buckel(*q[0], d, d, d, z0 + (z1 - z0) * t, art, ton=0.8 + 0.25 * t)
        return self

    def mund(self, x, y, halb, auf, kinn=60, zaehne=4, art=0, zahn=0, schlund=0, biegen=0.0, reiss=False):
        """Mund aufreißen: alles unter der Mundlinie rückt nach unten, dazwischen Schlund und Zähne"""
        linie = y + biegen * ((self.x - x) / halb) ** 2
        r = np.clip(1 - ((self.x - x) / halb) ** 2, 0, 1)
        oeffnung = auf * np.sqrt(r)
        w = self.y - linie
        lang = kinn * 2.2
        aussen = np.clip(1 - np.abs(self.x - x) / (halb * 3.2), 0, 1) ** 0.5 * auf             # Wangen ziehen mit
        ziel = np.maximum(aussen, oeffnung)
        quelle = np.where(w <= 0, w, np.where(w < oeffnung, 0, (w - oeffnung) * lang / np.maximum(lang + ziel - oeffnung, 1)))
        quelle = np.where(w > lang + ziel, w - ziel, quelle)
        holen = lambda feld, o: map_coordinates(feld, [linie + quelle, self.x], order=o, mode="nearest")
        z, art_neu, ton = holen(self.z, 1), holen(self.art, 0), holen(self.ton, 1)
        offen = (w > 0) & (w < oeffnung)
        lippe = float(np.median(self.z[int(y) - 4:int(y) + 4, int(x) - 8:int(x) + 8]))
        if offen.any():
            rand = np.minimum(w, oeffnung - w) / max(auf * 0.5, 1)
            z = np.where(offen, lippe - 14 - 26 * np.clip(rand * 1.6, 0, 1), z)
            art_neu, ton = np.where(offen, schlund, art_neu), np.where(offen, 1.0, ton)
        self.z, self.art, self.ton = z, art_neu, ton
        for s in np.arange(-zaehne, zaehne + 1):
            tx = x + s * halb * 0.8 / zaehne
            rr = max(0.0, 1 - ((tx - x) / halb) ** 2)
            ly, o = y + biegen * ((tx - x) / halb) ** 2, auf * np.sqrt(rr)
            b = halb * 0.36 / zaehne
            for oben in (True, False):
                l = auf * (0.2 if oben else 0.16) * (0.75 + 0.25 * rr)
                if reiss and abs(s) in (2, 3):
                    l *= 2.1
                if o < l * 1.9:
                    continue
                yy = ly + l * 0.7 if oben else ly + o - l * 0.7
                m = (np.abs(self.x - tx) < b * (1 - (0.75 if reiss else 0.12) * np.clip((self.y - ly if oben else ly + o - self.y) / (l * 1.5), 0, 1))) & (np.abs(self.y - yy) < l * 0.8)
                self._auf(np.where(m, lippe - 5 - 4 * (abs(s) / zaehne) ** 2, LEER), zahn, 1.0 if oben else 0.86)
        return self

    def kinnlinie(self, x, kinn, halb, hoch=120):
        """Hals wegschneiden: unterhalb eines Bogens, der am Kinn bei `kinn` liegt und außen um `hoch` steigt"""
        self.z = np.where(self.y > kinn - hoch * np.abs((self.x - x) / halb) ** 2.4, LEER, self.z)
        return self

    def fertig(self):
        """(Höhe ab Rand, Stoffnummern, Licht, Maske), auf den belegten Teil beschnitten"""
        m = self.z > LEER / 2
        zeilen, spalten = np.where(m.any(1))[0], np.where(m.any(0))[0]
        teil = np.s_[zeilen[0]:zeilen[-1] + 1, spalten[0]:spalten[-1] + 1]
        z, m = self.z[teil], m[teil]
        grund = np.quantile(z[m], 0.02)
        z = np.where(m, np.maximum(z - grund, 0), 0)
        glatt = gaussian_filter(z, 0.7)
        gy, gx = np.gradient(glatt)
        n = np.sqrt(gx ** 2 + gy ** 2 + 1)
        licht = 0.30 + 0.78 * np.clip((gy * 0.55 + gx * 0.35 + 0.76) / n, 0, 1)
        mulde = sum(np.clip(gaussian_filter(z, r) - z, 0, r) / r for r in (4, 10, 22))              # Verschattung in Vertiefungen
        return z, self.art[teil], licht * np.clip(1.08 - 0.42 * mulde, 0.3, 1.1) * self.ton[teil], m


# --- Köpfe ----------------------------------------------------------------------------------------------------------------------------------
MANN = (175, 198, 313, 376, 57)                  # Vorlage „mann“: Mitte, Augen, Mund, Kinn, halber Augenabstand
# Stoffnummern: 0 Haut/Stein, 1 Haar, 2 Zahn, 3 Schlund, 4 Helm, 5 Horn, 6 Beschlag, 7 Auge

def maehne(k, x=200, y=230, s=1.45, dz=-20, art=1, sx=None):
    """Löwenmähne ohne Gesicht: wildes Haar und Bart"""
    return k.lege("loewe", (165, 165), (x, y), s, dz, art, sx=sx, ohne=(165, 168, 66, 92))


def augen(k, x, y, abstand, s=1.0, zorn=0.16, pupille=True):
    """Augäpfel mit Lidern in unscharfe Höhlen setzen"""
    for v in (-1, 1):
        cx = x + v * abstand
        mitte = float(np.median(k.z[int(y) - 5:int(y) + 6, int(cx) - 6:int(cx) + 7]))
        k.druck(cx, y, 26 * s, 13 * s, -7 * s)
        k.buckel(cx, y, 19 * s, 8 * s, 10 * s, mitte - 8 * s, 0, dreh=v * zorn)
        lid = ((k.x - cx) / (19 * s)) ** 2 + ((k.y - y - v * zorn * (k.x - cx)) / (8 * s)) ** 2
        k.z = np.where((np.abs(lid - 1.15) < 0.3) & (k.y < y + 2), k.z + 4 * s, k.z)
        if pupille:
            iris = np.hypot(k.x - cx, k.y - y + 1) < 5.2 * s
            k.ton = np.where(iris & (lid < 1), 0.5, k.ton)
    return k


def straehnen(k, x, wege, dick0, dick1, z0, z1):
    """Je Weg eine Haarsträhne auf beiden Seiten"""
    for j, weg in enumerate(wege):
        for s in (-1, 1):
            k.horn([(x + s * a, b) for a, b in weg], dick0, dick1, z0 - 4 * j, z1 - 4 * j, 1, False)
    return k


def frau(langes_haar=False):
    k = Leinwand(420, 560)
    k.lege("frau", (145, 170), (205, 210), 1.0)
    k.kinnlinie(198, 364, 140, 150)
    haar = np.hypot((k.x - 205) / 92, (k.y - 232) / 114) > 1
    k.art = np.where(haar & (k.y < 260), 1, k.art)
    if langes_haar:
        maehne(k, 208, 236, 1.3, -60, 1, sx=1.16)
    return k


def zwerg():
    """Strenger Kopf mit wilder Mähne, Bart und Schnurrbart"""
    k = Leinwand(560, 700)
    k.lege("streng", (150, 185), (280, 235), 1.2)
    k.kinnlinie(280, 404, 150, 110)
    k.art = np.where((k.y < 140) & (k.z > LEER / 2), 1, k.art)
    maehne(k, 280, 318, 1.66, -30, 1)
    augen(k, 278, 243, 47, 1.05, 0.2)
    straehnen(k, 280, [[(6 + 3 * j, 322 + 5 * j), (46, 312 + 8 * j), (82, 372 + 9 * j), (112, 344 + 28 * j)] for j in range(3)], 13, 5, -26, -70)
    straehnen(k, 280, [[(14 + 15 * j, 232 - 5 * j), (32 + 14 * j, 212 - 6 * j), (50 + 14 * j, 222 - 2 * j)] for j in range(4)], 7, 3, -34, -46)
    k.lege("loewe", (165, 262), (280, 366), 1.5, -46, 1, sicht=(165, 330, 110, 96), sx=1.4, weich=60)
    return k


def schrei():
    """Aufgerissener Mund, zusammengezogene Brauen"""
    k = Leinwand(440, 600)
    k.lege("streng", (150, 185), (220, 215), 1.2)
    k.kinnlinie(222, 390, 180, 120)
    k.art = np.where((k.y < 120) & (k.z > LEER / 2), 1, k.art)
    augen(k, 218, 224, 48, 1.1, 0.3)
    for s in (-1, 1):
        k.druck(218 + s * 26, 192, 10, 26, 12, dreh=s * 0.75).druck(218 + s * 9, 178, 4, 20, -8)
        k.druck(218 + s * 78, 306, 9, 44, -9, dreh=s * 0.35).druck(218 + s * 62, 290, 9, 34, 9, dreh=s * 0.4)
    k.mund(220, 306, 60, 70, 74, 4, zahn=2, schlund=3, biegen=8)
    return k


def krieger(offen=True, horn=True):
    """Nordländer mit Hörnerhelm und Bart"""
    k = Leinwand(720, 700)
    k.lege("mann", (MANN[0], MANN[1]), (360, 280), 1.12)
    k.kinnlinie(360, 280 + (MANN[3] - MANN[1]) * 1.12, 190, 110)
    a = MANN[4] * 1.12
    for s in (-1, 1):
        k.druck(360 + s * a, 246, 40, 9, 9, dreh=s * 0.2)
    y = 280 + (MANN[2] - MANN[1]) * 1.12
    if offen:
        k.mund(360, y, 54, 30, 52, 4, zahn=2, schlund=3, biegen=-10)
    unten = y + (38 if offen else 6)
    straehnen(k, 360, [[(4 + 3 * j, y - 18 + 4 * j), (44, y - 34 + 6 * j), (88, y + 14 + 8 * j), (106, y + 60 + 18 * j)] for j in range(3)], 12, 5, -24, -76)
    k.lege("loewe", (165, 262), (360, unten + 4), 1.5, -62, 1, sicht=(165, 330, 120, 92), sx=1.6, weich=60)
    maehne(k, 360, 330, 1.62, -90, 1)
    r = np.hypot((k.x - 360) / 176, (k.y - 236) / 206)                                       # Glocke, Stirnreif, Spangen
    glocke_z = -222 + 212 * np.sqrt(np.clip(1 - r * r, 0, 1))
    k._auf(np.where((r < 1) & (k.y < 226), glocke_z, LEER), 4)
    reif_z = -180 + 184 * np.sqrt(np.clip(1 - ((k.x - 360) / 190) ** 2, 0, 1))
    k._auf(np.where((np.abs(k.y - 218 + 0.00045 * (k.x - 360) ** 2) < 16) & (np.abs(k.x - 360) < 176), reif_z, LEER), 6)
    k._auf(np.where((np.abs(k.x - 360) < 13) & (r < 1) & (k.y < 222), glocke_z + 12, LEER), 6)
    k._auf(np.where((np.abs(k.x - 360) < 12 - (k.y - 222) * 0.05) & (k.y > 215) & (k.y < 312), 9.0, LEER), 6)
    for j in range(-5, 6):
        k.buckel(360 + 29 * j, 218 - 0.38 * j * j, 6, 6, 8, -180 + 184 * np.sqrt(max(0, 1 - (29 * j / 190) ** 2)), 6, ton=1.15)
    if horn:
        for s in (-1, 1):
            k.horn([(360 + s * 158, 190), (360 + s * 262, 196), (360 + s * 312, 120), (360 + s * 276, 12)], 34, 6, -120, -80, 5)
            k.horn([(360 + s * 150, 190), (360 + s * 172, 192)], 39, 37, -118, -116, 6, False)
    return k


def daemon():
    """Löwenfratze mit Hörnern, Fledermausohren und Reißzähnen"""
    k = Leinwand(660, 620)
    m = 330
    k.lege("loewe", (165, 165), (m, 300), 2.05, sicht=(165, 178, 66, 92), weich=210)
    for s in (-1, 1):
        for j in range(4):                                                               # Ohren mit Rippen
            k.horn([(m + s * 118, 250 + 16 * j), (m + s * 200, 226 + 8 * j), (m + s * (306 - 34 * j), 150 + 52 * j)], 25, 4, -130, -120 - 4 * j, 0, False)
        k.horn([(m + s * 62, 176), (m + s * 160, 170), (m + s * 236, 70), (m + s * 140, 10)], 36, 5, -96, -40, 5)
        k.horn([(m + s * 12, 240), (m + s * 70, 226), (m + s * 142, 176)], 17, 10, -46, -92, 0, False)        # Brauenwulst
        k.horn([(m + s * 20, 252), (m + s * 60, 262)], 8, 4, -44, -60, 0, False)
        auge = np.hypot((k.x - m - s * 80) / 24, (k.y - 250 + s * 0.3 * (k.x - m - s * 80)) / 10) < 1
        k.art, k.ton = np.where(auge, 7, k.art), np.where(auge, 1.0, k.ton)
        k.ton = np.where(np.hypot((k.x - m - s * 80) / 4, (k.y - 250) / 10) < 1, 0.2, k.ton)
    k.mund(m, 402, 82, 74, 66, 4, zahn=2, schlund=3, biegen=-20, reiss=True)
    for j in range(-2, 3):
        k.horn([(m + 22 * j, 528 - 7 * abs(j)), (m + 14 * j, 570), (m + 8 * j, 612 - 12 * abs(j))], 14, 4, -52 - 8 * abs(j), -90, 0, False)
    return k


def schmal():
    """Hageres Gesicht für den Blattkopf"""
    k = Leinwand(420, 560)
    k.lege("mann", (MANN[0], MANN[1]), (210, 215), 1.16, sx=0.9)
    k.kinnlinie(210, 215 + (MANN[3] - MANN[1]) * 1.16, 160, 120)
    for s in (-1, 1):
        k.druck(210 + s * 62, 335, 24, 54, -22, dreh=s * 0.25).druck(210 + s * MANN[4] * 1.04, 180, 40, 9, 11, dreh=s * -0.38)
        k.druck(210 + s * 24, 196, 8, 22, 10, dreh=s * 0.7)
    return k


def totenschaedel():
    k = Leinwand(400, 500)
    k.buckel(200, 168, 142, 148, 150).buckel(200, 262, 106, 78, 122)
    for s in (-1, 1):
        k.horn([(200 + s * 92, 240), (200 + s * 128, 256), (200 + s * 118, 306)], 18, 13, 84, 50, 0, False)       # Jochbein
        k.horn([(200 + s * 90, 306), (200 + s * 92, 392), (200 + s * 50, 436)], 22, 24, 44, 76, 0, False)         # Kiefer
    k.buckel(200, 338, 76, 62, 124).buckel(200, 434, 60, 36, 110)
    k.z = np.where(k.z > LEER / 2, gaussian_filter(np.maximum(k.z, -30), 7), LEER)
    k._auf(np.where((np.abs(k.x - 200) < 84) & (np.abs(k.y - 350) < 76), 24.0, LEER), 3, 0.6)
    for s in (-1, 1):
        k.druck(200 + s * 56, 226, 37, 33, -92, dreh=s * 0.2).druck(200 + s * 58, 184, 48, 12, 14, dreh=s * 0.16)
        k.druck(200 + s * 116, 170, 24, 50, -20).druck(200 + s * 9, 296, 10, 22, -54, dreh=s * -0.28)
    k.druck(200, 262, 11, 20, 12)
    k.z -= 22 * np.exp(-((k.y - 372) / 5.5) ** 4) * (np.abs(k.x - 200) < 62)
    for j in range(-4, 5):
        for y0, y1 in ((342, 368), (377, 402)):
            k._auf(np.where((np.abs(k.x - 200 - 13.4 * j) < 6) & (k.y > y0 + 0.3 * j * j) & (k.y < y1), 124 - 1.9 * j * j, LEER), 2)
    mulde = np.maximum.reduce([glocke(np.hypot((k.x - 200 - s * 56) / 36, (k.y - 226) / 32)) for s in (-1, 1)] + [glocke(np.hypot((k.x - 200) / 20, (k.y - 298) / 22))])
    k.ton = np.where(k.art == 0, k.ton * (1 - 0.82 * np.clip(mulde * 1.6 - 0.35, 0, 1)), k.ton)
    return k


def bueste():
    k = Leinwand(460, 600)
    k.lege("bueste", (100, 120), (230, 240), 1.35)
    for s in (-1, 1):
        k.horn([(230 + s * 60, 132), (230 + s * 126, 120), (230 + s * 158, 70), (230 + s * 124, 18)], 24, 4, -110, -80, 5)
    return k


KOEPFE = {"frau": frau, "goettin": lambda: frau(True), "zwerg": zwerg, "schrei": schrei, "krieger": krieger, "krieger_ernst": lambda: krieger(False),
          "schnitter": lambda: krieger(True, False), "daemon": daemon, "schmal": schmal, "schaedel": totenschaedel, "bueste": bueste}
_fertig = {}


def kopf(name):
    if name not in _fertig:
        _fertig[name] = KOEPFE[name]().fertig()
    return _fertig[name]


if __name__ == "__main__":
    import sys
    from concurrent.futures import ProcessPoolExecutor
    farben = np.array([(196, 172, 146), (140, 96, 60), (240, 228, 200), (60, 14, 10), (150, 156, 166), (222, 200, 150), (206, 160, 70), (250, 190, 40)], float)
    bogen = Image.new("RGB", (4 * 420, -(-len(KOEPFE) // 4) * 420))
    with ProcessPoolExecutor(8) as p:
        for i, (z, art, licht, m) in enumerate(p.map(kopf, KOEPFE)):
            b = Image.fromarray(np.clip(farben[art] * (licht * m)[..., None], 0, 255).astype(np.uint8))
            b.thumbnail((416, 416))
            bogen.paste(b, (i % 4 * 420, i // 4 * 420))
    bogen.save(sys.argv[1])
