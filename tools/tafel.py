"""Baukasten für die Einrichtung der Dungeons: eine Tafel je Material des Originals (Türblatt, Truhenseite, Regal, Relief …).

Eine Tafel hat Maße in Einheiten (x nach rechts, y nach unten) und wird aus Formen zusammengesetzt; jede Form hat einen Stoff
(Fotovorlage CC0 plus Farbe) und eine Höhe. Am Ende entstehen Licht und Schatten aus den Höhen, und die erhabenen Formen werden
zu Körpern mit Fase (`teile`) oder die ganze Tafel zu einem Höhengitter (`gitter`, für Gesichter und Figuren). Das Spiel setzt die
Tafel in den Rahmen der Originalfläche (`OwnDungeon`).
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_closing, binary_erosion, binary_fill_holes, binary_opening, distance_transform_edt, gaussian_filter, label

from dungeon_grafik import QUELLEN, ZIEL
from haus3d import helligkeit

TAFELN = ZIEL / "tafeln"
_fotos = {}
# Helligkeit je Tafel, an das Bild des Originals angeglichen
HELL = json.loads((Path(__file__).parent / "daten" / "tafel_helligkeit.json").read_text(encoding="utf8"))
BILDER = Path(__file__).parent / "daten" / "koepfe" / "bilder"      # ausgearbeitete Köpfe und Figuren (`koepfe_bilder.py`)
ROH = False                                    # beim Ausarbeiten: Rohform statt fertigem Bild
TAFEL = {}                                     # Material -> Funktion, die die Tafel baut


def tafel(*namen, **mehr):
    def merken(f):
        for n in namen:
            TAFEL[n] = (f, n, mehr)
        return f
    return merken


def foto(name, stehend=False):
    if name not in _fotos:
        pfad = next(q / f"{name}.jpg" for q in QUELLEN if (q / f"{name}.jpg").exists())
        _fotos[name] = np.clip(helligkeit(np.asarray(Image.open(pfad).convert("RGB"), float)), -1.6, 2.0)
    return _fotos[name].T if stehend else _fotos[name]


# Stoff: Fotovorlage, dunkel, hell, Kontrast
STOFFE = {
    "eiche": ("balken", (40, 23, 7), (156, 98, 38), 0.17), "dunkelholz": ("balken", (24, 13, 6), (112, 70, 36), 0.17),
    "rotholz": ("balken", (40, 6, 4), (158, 40, 24), 0.18), "altholz": ("balken", (28, 18, 9), (118, 80, 42), 0.18),
    "hellholz": ("balken", (74, 48, 22), (198, 146, 82), 0.14), "goldholz": ("balken", (66, 42, 6), (190, 138, 40), 0.15),
    "eisen": ("fels", (24, 25, 28), (118, 120, 124), 0.09), "altes_eisen": ("fels", (22, 20, 18), (112, 102, 92), 0.12),
    "stahl": ("fels", (54, 58, 66), (214, 218, 222), 0.07), "gold": ("fels", (92, 54, 8), (250, 206, 84), 0.07),
    "bronze": ("fels", (44, 30, 8), (188, 142, 60), 0.09), "kupfer": ("fels", (54, 22, 10), (206, 116, 70), 0.09),
    "stein": ("fels", (34, 33, 33), (164, 158, 152), 0.13), "dunkelstein": ("fels", (20, 19, 20), (104, 98, 94), 0.13),
    "erdstein": ("fels", (34, 25, 16), (156, 126, 86), 0.14), "sandstein": ("fels", (112, 82, 62), (240, 208, 174), 0.09),
    "marmor": ("findling", (84, 72, 58), (196, 182, 156), 0.10), "blaustein": ("fels", (18, 28, 62), (122, 140, 208), 0.10),
    "violett": ("fels", (20, 6, 34), (112, 58, 160), 0.13), "knochen": ("findling", (74, 58, 36), (226, 204, 156), 0.09),
    "leinen": ("putz", (120, 100, 78), (232, 210, 182), 0.05), "tuch_rot": ("putz", (54, 6, 6), (184, 40, 30), 0.06),
    "tuch_blau": ("putz", (16, 26, 66), (92, 120, 190), 0.06), "tuch_gruen": ("putz", (24, 40, 26), (150, 170, 146), 0.06),
    "stroh": ("reet", (62, 40, 12), (206, 158, 72), 0.18), "kohle": ("fels", (8, 7, 7), (62, 56, 54), 0.16),
    "glut": ("fels", (120, 14, 4), (255, 150, 40), 0.30), "schwarz": ("fels", (2, 2, 3), (9, 8, 8), 0.04),
    "ton": ("findling", (84, 40, 16), (212, 128, 70), 0.06), "zinn": ("findling", (58, 60, 62), (188, 190, 190), 0.05),
    "leder": ("putz", (38, 20, 10), (138, 84, 46), 0.08), "fleisch": ("findling", (92, 50, 34), (224, 162, 120), 0.05),
    "erde": ("erde", (34, 22, 12), (140, 98, 56), 0.13), "gruen": ("gras", (16, 34, 10), (112, 150, 60), 0.16),
    "rot": ("findling", (60, 6, 6), (214, 44, 34), 0.06), "blau": ("findling", (10, 18, 60), (70, 104, 200), 0.06),
}


def rechteck(x0, y0, x1, y1):
    return np.array([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], float)


def kreis(x, y, r, ry=None, n=None, von=0.0, bis=2 * np.pi):
    n = n or (8 if r < 3 else 14 if r < 12 else 22)
    voll = abs(bis - von - 2 * np.pi) < 0.01
    w = von + (bis - von) * np.arange(n) / (n if voll else n - 1)
    return np.stack([x + np.cos(w) * r, y + np.sin(w) * (ry or r)], 1)


def strich(x0, y0, x1, y1, b0, b1=None):
    """Balken von Punkt zu Punkt, Breite b0 nach b1"""
    b1 = b0 if b1 is None else b1
    a, b = np.array([x0, y0], float), np.array([x1, y1], float)
    q = (b - a) / max(1e-6, np.hypot(*(b - a)))
    q = np.array([-q[1], q[0]])
    return np.array([a - q * b0 / 2, b - q * b1 / 2, b + q * b1 / 2, a + q * b0 / 2])


def _dreiecke(p):
    """Vieleck in Dreiecke zerlegen (Ohren abschneiden), Nummern der Ecken"""
    n = list(range(len(p)))
    kreuz = lambda a, b, c: (p[b][0] - p[a][0]) * (p[c][1] - p[a][1]) - (p[b][1] - p[a][1]) * (p[c][0] - p[a][0])
    raus = []
    while len(n) > 3:
        for i in range(len(n)):
            a, b, c = n[i - 1], n[i], n[(i + 1) % len(n)]
            if kreuz(a, b, c) > 1e-9 and not any(kreuz(a, b, k) > 0 and kreuz(b, c, k) > 0 and kreuz(c, a, k) > 0 for k in n if k not in (a, b, c)):
                raus.append((a, b, c))
                n.pop(i)
                break
        else:
            break
    return raus + [tuple(n[:3])]


def _freistellen(a, schwelle):
    """Figur vor schlichtem Grund: Hintergrund ist, was vom Rand her zusammenhängt und seiner (weich verlaufenden) Farbe gleicht"""
    n, b, _ = a.shape
    y, x = np.mgrid[0:n, 0:b] / max(n, b)
    basis = np.stack([np.ones_like(x), x, y, x * y, x * x, y * y], -1)
    rand = np.zeros((n, b), bool)
    rand[:6], rand[-6:], rand[:, :6], rand[:, -6:] = True, True, True, True
    weich = gaussian_filter(a, (1.2, 1.2, 0))
    for _ in range(3):                                                             # Ausreißer (Figur am Rand) fallen weg
        grund = basis @ np.linalg.lstsq(basis[rand], weich[rand], rcond=None)[0]
        ab = np.abs(weich - grund).max(-1)
        rand &= ab < max(12, np.quantile(ab[rand], 0.8))
    felder, _ = label(ab < schwelle)
    if schwelle >= 13:                                                             # auch eingeschlossene Stellen, etwa zwischen den Beinen
        innen, _ = label(ab < 8)
        flaechen = np.bincount(innen.ravel())
        flaechen[0] = 0
        loecher = np.isin(innen, np.where(flaechen > n * b * 0.0012)[0])
    else:
        loecher = np.zeros((n, b), bool)
    aussen = loecher | np.isin(felder, np.unique(np.r_[felder[0], felder[-1], felder[:, 0], felder[:, -1]])[1:])
    m = binary_opening(binary_closing(np.pad(~aussen, 9), iterations=2), iterations=2)
    if a[:6].mean() > 128:                                                         # heller Saum vor hellem Grund
        m = binary_erosion(m, iterations=3)
    m = m[9:-9, 9:-9]
    teile, _ = label(m)
    gross = np.bincount(teile.ravel())
    gross[0] = 0
    return np.isin(teile, np.where(gross > gross.max() * 0.03)[0])


class Tafel:
    def __init__(self, w, h, saat=1, grund=None, dichte=2.3):
        """`grund`: Stoff der ganzen Tafel; ohne ihn ist die Tafel ein Ausschnitt (durchsichtig, wo keine Form liegt)"""
        self.w, self.h, self.d = w, h, dichte
        self.b, self.n = round(w * dichte), round(h * dichte)
        self.rng = np.random.default_rng(saat)
        self.farbe = np.zeros((self.n, self.b, 3))
        self.alpha = np.zeros((self.n, self.b), bool)
        self.hoehe = np.zeros((self.n, self.b))
        self.glanz = np.ones((self.n, self.b))
        self.fertig = np.zeros((self.n, self.b), bool)      # Bild bringt sein Licht schon mit
        self.koerper, self.gitter, self.gitterteile = [], None, []
        y, x = np.mgrid[0:self.n, 0:self.b] + 0.5
        self.x, self.y = x / dichte, y / dichte
        if grund:
            self.form(rechteck(-1, -1, w + 1, h + 1), grund, 0, koerper=False)

    # --- Flächen --------------------------------------------------------------------------------------------------------------
    def stoff(self, name, stehend=False, ton=1.0, teil=None):
        vorlage, dunkel, hell, kontrast = STOFFE[name] if isinstance(name, str) else name
        bild = foto(vorlage, stehend)
        oy, ox = self.rng.integers(0, bild.shape[0]), self.rng.integers(0, bild.shape[1])
        zeilen, spalten = teil or (slice(0, self.n), slice(0, self.b))
        s = bild[(np.arange(zeilen.start, zeilen.stop) + oy) % bild.shape[0]][:, (np.arange(spalten.start, spalten.stop) + ox) % bild.shape[1]]
        wert = np.clip(0.52 + kontrast * s, 0, 1.1)[..., None]
        return (np.array(dunkel, float) + (np.array(hell, float) - np.array(dunkel, float)) * wert) * ton

    def maske(self, punkte, teil=None):
        zeilen, spalten = teil or (slice(0, self.n), slice(0, self.b))
        n, b = zeilen.stop - zeilen.start, spalten.stop - spalten.start
        gross = Image.new("L", (b * 3, n * 3))
        ImageDraw.Draw(gross).polygon([(float((x * self.d - spalten.start) * 3), float((y * self.d - zeilen.start) * 3)) for x, y in punkte], fill=255)
        return np.asarray(gross.resize((b, n), Image.BOX)) > 127

    def form(self, punkte, stoff, h=1.5, fase=1.0, auf=0.0, rund=False, stehend=False, ton=1.0, koerper=None, kerbe=False, maske=None):
        """Form aufsetzen: Oberkante `auf` + `h`; `rund`: gewölbt statt gefast; `kerbe`: vertieft (nur gemalt)"""
        if maske is None:
            q = np.asarray(punkte, float) * self.d
            teil = (slice(max(0, int(q[:, 1].min()) - 1), min(self.n, int(q[:, 1].max()) + 2)), slice(max(0, int(q[:, 0].min()) - 1), min(self.b, int(q[:, 0].max()) + 2)))
            if teil[0].start >= teil[0].stop or teil[1].start >= teil[1].stop:
                return self
            m = self.maske(punkte, teil)
        else:
            teil, m = (slice(0, self.n), slice(0, self.b)), maske
        if not m.any():
            return self
        ab = distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1] / self.d
        if rund:
            r = max(ab.max(), 0.1) if rund is True else rund
            profil = np.sqrt(np.clip(1 - (1 - np.minimum(ab / r, 1)) ** 2, 0, 1))
        else:
            profil = np.clip(ab / max(fase, 0.05), 0, 1)
        self.farbe[teil][m] = self.stoff(stoff, stehend, ton * self.rng.uniform(0.94, 1.06), teil)[m]
        self.hoehe[teil][m] = (auf + (-h if kerbe else h) * profil)[m]
        self.alpha[teil] |= m
        if koerper is None:
            koerper = h >= 0.8 and not kerbe
        if koerper and maske is None:
            p = np.array(punkte, float)
            if sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p))) < 0:
                p = p[::-1]
            self.koerper.append((p, auf, h, min(fase if not rund else h * 0.8, 2.5)))
        return self

    def bretter(self, x0, y0, x1, y1, n, stoff, stehend=True, h=0.0, fuge=0.7, auf=0.0, koerper=False):
        """Bretterfläche mit dunklen Fugen; jedes Brett hat seinen eigenen Ton"""
        lang = (x1 - x0) if stehend else (y1 - y0)
        k = np.cumsum(np.r_[0, self.rng.uniform(0.8, 1.2, n)])
        k = k / k[-1] * lang
        self.form(rechteck(x0, y0, x1, y1), "schwarz", 0, auf=auf - 0.6, koerper=False)
        for a, b in zip(k, k[1:]):
            r = rechteck(x0 + a + fuge / 2, y0, x0 + b - fuge / 2, y1) if stehend else rechteck(x0, y0 + a + fuge / 2, x1, y0 + b - fuge / 2)
            self.form(r, stoff, h, 0.8, auf, stehend=stehend, ton=self.rng.uniform(0.82, 1.14), koerper=koerper)
        return self

    def nagel(self, x, y, r=1.6, stoff="eisen", auf=0.0, h=None):
        return self.form(kreis(x, y, r, n=6), stoff, h or r * 0.9, rund=True, auf=auf)

    def rahmen(self, x0, y0, x1, y1, breit, stoff, h=2.0, auf=0.0, fase=1.0):
        """Vier Leisten, auf Gehrung"""
        a, i = rechteck(x0, y0, x1, y1), rechteck(x0 + breit, y0 + breit, x1 - breit, y1 - breit)
        for k in range(4):
            j = (k + 1) % 4
            self.form([a[k], a[j], i[j], i[k]], stoff, h, fase, auf, stehend=k % 2 == 1)
        return self

    def linie(self, punkte, breit, stoff, h=1.2, auf=0.0, rund=True, enden=True):
        """Rundstab durch mehrere Punkte"""
        p = np.array(punkte, float)
        for a, b in zip(p, p[1:]):
            self.form(strich(*a, *b, breit), stoff, h, auf=auf, rund=rund)
        if enden:
            for q in p:
                self.form(kreis(*q, breit / 2), stoff, h, auf=auf, rund=rund, koerper=False)
        return self

    def huegel(self, x, y, rx, ry, h, stoff=None, dreh=0.0, ton=1.0):
        """Weicher Buckel auf das Höhenbild (für `gitter`); mit Stoff wird auch die Fläche gefüllt"""
        c, s = np.cos(dreh), np.sin(dreh)
        u, v = ((self.x - x) * c + (self.y - y) * s) / rx, (-(self.x - x) * s + (self.y - y) * c) / ry
        r = u * u + v * v
        if stoff:
            m = r < 1
            self.farbe[m] = self.stoff(stoff, ton=ton)[m]
            self.alpha |= m
            self.hoehe[m] = np.maximum(self.hoehe[m], (h * np.sqrt(np.clip(1 - r, 0, 1)))[m])
        else:
            self.hoehe += h * np.exp(-r * 2.2)
        return self

    def dunkeln(self, maske, staerke):
        self.glanz = self.glanz * np.where(maske, staerke, 1.0)
        return self

    def flecken(self, farbe, menge=0.4, staerke=0.5, gross=14, saat=5):
        """Rost, Ruß, Moos in weichen Flecken"""
        rng = np.random.default_rng(saat)
        r = gaussian_filter(rng.random((self.n, self.b)), gross * self.d / 3) * 1.0
        r = (r - r.min()) / max(1e-6, np.ptp(r)) + 0.12 * gaussian_filter(rng.random((self.n, self.b)), 1.2) * 3
        m = np.clip((r - 1.1 + menge) * 5, 0, 1)[..., None] * staerke
        self.farbe = self.farbe * (1 - m) + np.array(farbe, float) * (self.farbe.mean(2, keepdims=True) / 90) * m
        return self

    # --- Ausgearbeitete Köpfe und Figuren ---------------------------------------------------------------------------------------
    def kopf(self, name, x, y, h, tiefe, stoff=None, ton=1.0, form=None, saettigung=1.0, breite=None):
        """Kopf aus `koepfe.py` mit seinem ausgearbeiteten Bild aufsetzen: Mitte (x, y), Höhe h; `stoff` gibt die Farbe vor"""
        from koepfe import kopf
        z, _art, licht, m = kopf(form or name)
        b = breite or h * z.shape[1] / z.shape[0]
        zeilen, spalten = (self.y - y) / h + 0.5, (self.x - x) / b + 0.5
        drin = (zeilen >= 0) & (zeilen < 1) & (spalten >= 0) & (spalten < 1)
        i, j = np.clip((zeilen * z.shape[0]).astype(int), 0, z.shape[0] - 1), np.clip((spalten * z.shape[1]).astype(int), 0, z.shape[1] - 1)
        maske = drin & (distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1][i, j] > z.shape[0] / 200)
        weich = Image.open(BILDER / f"{name}.jpg").convert("RGB").resize((z.shape[1], z.shape[0]), Image.LANCZOS)
        schritt = z.shape[0] / (h * self.d)
        a = gaussian_filter(np.asarray(weich, float), (max(0, schritt * 0.32), max(0, schritt * 0.32), 0))[i, j]
        self._ausgemalt(a, maske, stoff, ton, saettigung)
        self.hoehe[maske] = np.maximum(self.hoehe, 0.8 + tiefe * np.minimum(z / max(1.0, np.quantile(z[m], 0.985)), 1.05)[i, j])[maske]
        self.alpha |= maske
        nx = max(8, min(46, round(b / 2.2)))
        self.gitterteile.append((x - b / 2, y - h / 2, x + b / 2, y + h / 2, nx, max(8, round(nx * h / b))))
        return self

    def _ausgemalt(self, a, maske, stoff, ton, saettigung=1.0):
        grau = a.mean(2, keepdims=True)
        if stoff:
            _v, dunkel, hell, _k = STOFFE[stoff] if isinstance(stoff, str) else stoff
            w = grau / max(1.0, np.quantile(grau[maske], 0.97))
            a = np.array(dunkel, float) * 0.35 * np.minimum(w * 4, 1) + (np.array(hell, float) - np.array(dunkel, float) * 0.35) * w ** 1.05
        else:
            a = grau + (a - grau) * saettigung
        self.farbe[maske] = np.clip(a * ton, 0, 255)[maske]
        self.fertig |= maske

    def ausgearbeitet(self, name, stoff=None, ton=1.0, saettigung=1.0, umriss=None, tiefe=None, spiegeln=False):
        """Ganze Figur: das ausgearbeitete Bild ersetzt die Farben. `umriss`: Schwelle, ab der sich die Figur vom Hintergrund des Bilds
        abhebt (sonst gilt der Umriss der Rohform); `tiefe`: Wölbung aus dem Umriss statt der Höhe der Rohform"""
        if ROH:
            return self
        bild = Image.open(BILDER / f"{name}.jpg").convert("RGB")
        if umriss:
            m = _freistellen(np.asarray(bild, float), umriss)
            zeilen, spalten = np.where(m.any(1))[0], np.where(m.any(0))[0]
            k = (spalten[0], zeilen[0], spalten[-1] + 1, zeilen[-1] + 1)
            bild = bild.crop(k)
            self.alpha = np.asarray(Image.fromarray(m[k[1]:k[3], k[0]:k[2]].astype(np.uint8) * 255).resize((self.b, self.n), Image.BOX)) > 110
        a = np.asarray(bild.resize((self.b, self.n), Image.LANCZOS), float)
        if spiegeln:
            a, self.alpha = a[:, ::-1], self.alpha[:, ::-1]
        self._ausgemalt(a, self.alpha, stoff, ton, saettigung)
        if tiefe:
            ab = distance_transform_edt(np.pad(self.alpha, 1))[1:-1, 1:-1]
            self.hoehe = tiefe * np.sqrt(np.clip(gaussian_filter(ab / ab.max(), 0.8 * self.d), 0, 1)) * self.alpha
        return self

    def einsetzen(self, name, x0, y0, x1, y1, umriss=None, ton=(1.0, 1.0, 1.0), tiefe=3.0, spiegeln=False, drehen=0, auf=0.0, form=None, kontrast=1.0, bis=1.0):
        """Ausgearbeitetes Bild als Teilstück in das Rechteck setzen, freigestellt (`umriss`) oder auf ein Vieleck (`form`) begrenzt;
        `drehen` in Grad, `bis`: nur der obere Teil des Bilds (ohne Sockel)"""
        if ROH:
            return self
        bild = Image.open(BILDER / f"{name}.jpg").convert("RGB")
        a = np.asarray(bild, float)
        if callable(umriss):                                                        # eigene Regel, etwa nach Sättigung
            m = binary_opening(binary_closing(np.pad(umriss(a), 9), iterations=3), iterations=2)[9:-9, 9:-9]
            teile, _ = label(m)
            m = binary_fill_holes(teile == np.argmax(np.bincount(teile.ravel())[1:]) + 1)
        else:
            m = _freistellen(a, umriss) if umriss else np.ones(a.shape[:2], bool)
        m[round(len(m) * bis):] = False
        zeilen, spalten = np.where(m.any(1))[0], np.where(m.any(0))[0]
        k = (spalten[0], zeilen[0], spalten[-1] + 1, zeilen[-1] + 1)
        vier = Image.fromarray(np.dstack([a, m * 255.0]).astype(np.uint8)).crop(k)
        if spiegeln:
            vier = vier.transpose(Image.FLIP_LEFT_RIGHT)
        if drehen:
            vier = vier.rotate(drehen, Image.BICUBIC, expand=True)
        z, s = slice(round(y0 * self.d), round(y1 * self.d)), slice(round(x0 * self.d), round(x1 * self.d))
        s = slice(s.start, min(s.stop, self.b))
        z = slice(z.start, min(z.stop, self.n))
        a = np.asarray(vier.resize((s.stop - s.start, z.stop - z.start), Image.LANCZOS), float)
        maske = a[..., 3] > 120
        if form is not None:
            maske &= self.maske(form)[z, s] > 0.5
        farbe = a[..., :3]
        farbe = np.clip((farbe - farbe[maske].mean(0)) * kontrast + farbe[maske].mean(0), 0, 255) * np.array(ton)
        self.farbe[z, s][maske] = farbe[maske]
        self.glanz[z, s][maske] = 1.0
        self.fertig[z, s] |= maske
        self.alpha[z, s] |= maske
        ab = distance_transform_edt(np.pad(maske, 1))[1:-1, 1:-1]
        hoch = auf + tiefe * np.sqrt(np.clip(gaussian_filter(ab / max(ab.max(), 1), 0.6 * self.d), 0, 1))
        self.hoehe[z, s][maske] = hoch[maske]
        return self

    # --- Fertigstellen ----------------------------------------------------------------------------------------------------------
    def bild(self, licht=1.0):
        gy, gx = np.gradient(self.hoehe * self.d)
        hell = np.clip((gy * 0.24 + gx * 0.14) * licht, -0.42, 0.36)
        schatten = np.clip(gaussian_filter(self.hoehe, 2.2 * self.d) - self.hoehe, 0, 3) * 0.10
        wurf = np.clip(np.roll(self.hoehe, (round(1.6 * self.d), round(1.0 * self.d)), (0, 1)) - self.hoehe - 0.4, 0, 2) * 0.13
        return np.clip(self.farbe * np.where(self.fertig, 1.0, self.glanz * (1 + hell - schatten - wurf))[..., None], 0, 255)

    def schreiben(self, name, farben=40):
        farben = 96 if self.d > 3 or self.fertig.any() else farben                      # Gemälde
        TAFELN.mkdir(parents=True, exist_ok=True)
        rgb = Image.fromarray((np.clip(self.bild() * HELL.get(name, 0.8), 0, 255)).astype(np.uint8))
        klein = rgb.quantize(farben, Image.MEDIANCUT, dither=Image.NONE)
        if self.alpha.all():
            klein.save(TAFELN / f"{name}.png", optimize=True)
        else:
            f = np.asarray(klein.convert("RGB")).copy()
            naechste = distance_transform_edt(~self.alpha, return_distances=False, return_indices=True)       # Rand ausbluten lassen
            f = f[naechste[0], naechste[1]]
            Image.fromarray(np.dstack([f, self.alpha.astype(np.uint8) * 255])).save(TAFELN / f"{name}.png", optimize=True)
        self._relief(name)

    def _relief(self, name):
        """x, y als Bildanteile 0 … 1, z = Höhe in Einheiten"""
        ecken, flaechen = [], []

        def punkt(x, y, z):
            ecken.append((min(max(x / self.w, 0), 1), min(max(y / self.h, 0), 1), z))
            return len(ecken)
        voll = self.alpha.all()
        for x0, y0, x1, y1, nx, ny in self.gitterteile + ([(0, 0, self.w, self.h, *self.gitter)] if self.gitter else []):
            dx, dy = (x1 - x0) / nx, (y1 - y0) / ny
            glatt = gaussian_filter(self.hoehe, dx * self.d * 0.3)
            holen = lambda x, y: float(glatt[min(max(int(y * self.d), 0), self.n - 1), min(max(int(x * self.d), 0), self.b - 1)])
            z = np.array([[holen(x0 + i * dx, y0 + j * dy) for i in range(nx + 1)] for j in range(ny + 1)])
            g = [[punkt(x0 + i * dx, y0 + j * dy, z[j, i]) for i in range(nx + 1)] for j in range(ny + 1)]
            for j in range(ny):
                for i in range(nx):
                    s = np.s_[max(0, int((y0 + j * dy) * self.d)):max(0, int((y0 + (j + 1) * dy) * self.d) + 1), max(0, int((x0 + i * dx) * self.d)):max(0, int((x0 + (i + 1) * dx) * self.d) + 1)]
                    if self.alpha[s].any() and (not voll or z[j:j + 2, i:i + 2].max() > 0.35):     # flache Stellen zeigt schon die Fläche dahinter
                        flaechen += [(g[j][i], g[j + 1][i], g[j + 1][i + 1]), (g[j][i], g[j + 1][i + 1], g[j][i + 1])]
        for p, auf, h, fase in ([] if self.gitter else self.koerper):
            n = len(p)
            kante = np.roll(p, -1, 0) - p
            lang = np.maximum(np.hypot(*kante.T), 1e-6)
            innen_n = np.stack([-kante[:, 1], kante[:, 0]], 1) / lang[:, None]
            eng = distance_transform_edt(np.pad(self.maske(p), 1)).max() / self.d
            f = min(fase, eng * 0.55)
            innen = []
            for k in range(n):
                a, b = innen_n[k - 1], innen_n[k]
                q = (a + b) / max(0.35, 1 + a @ b)
                innen.append(p[k] + q * f)
            unten = [punkt(*q, auf) for q in p]
            oben = [punkt(*q, auf + h) for q in innen]
            flaechen += [(oben[a], oben[c], oben[b]) for a, b, c in _dreiecke(p)]
            for k in range(n):
                j = (k + 1) % n
                flaechen += [(unten[k], oben[k], oben[j]), (unten[k], oben[j], unten[j])]
        ziel = TAFELN / f"{name}.obj"
        if not flaechen:
            ziel.unlink(missing_ok=True)
            return
        with open(ziel, "w", encoding="ascii", newline="\n") as d:
            d.writelines("v %.4f %.4f %.2f\n" % p for p in ecken)
            d.writelines("vt %.4f %.4f\n" % (x, 1 - y) for x, y, _ in ecken)
            d.writelines("f %d/%d %d/%d %d/%d\n" % (a, a, b, b, c, c) for a, b, c in flaechen)
