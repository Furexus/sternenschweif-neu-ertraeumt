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
from scipy.ndimage import distance_transform_edt, gaussian_filter

from dungeon_grafik import QUELLEN, ZIEL
from haus3d import helligkeit

TAFELN = ZIEL / "tafeln"
_fotos = {}
# Helligkeit je Tafel, an das Bild des Originals angeglichen
HELL = json.loads((Path(__file__).parent / "daten" / "tafel_helligkeit.json").read_text(encoding="utf8"))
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
        self.koerper, self.gitter = [], None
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

    # --- Fertigstellen ----------------------------------------------------------------------------------------------------------
    def bild(self, licht=1.0):
        gy, gx = np.gradient(self.hoehe * self.d)
        hell = np.clip((gy * 0.24 + gx * 0.14) * licht, -0.42, 0.36)
        schatten = np.clip(gaussian_filter(self.hoehe, 2.2 * self.d) - self.hoehe, 0, 3) * 0.10
        wurf = np.clip(np.roll(self.hoehe, (round(1.6 * self.d), round(1.0 * self.d)), (0, 1)) - self.hoehe - 0.4, 0, 2) * 0.13
        return np.clip(self.farbe * self.glanz[..., None] * (1 + hell - schatten - wurf)[..., None], 0, 255)

    def schreiben(self, name, farben=40):
        farben = 96 if self.d > 3 else farben                      # Gemälde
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
        if self.gitter:
            nx, ny = self.gitter
            glatt = gaussian_filter(self.hoehe, self.w / nx * self.d * 0.3)
            holen = lambda feld, x, y: feld[min(int(y * self.d), self.n - 1), min(int(x * self.d), self.b - 1)]
            g = [[punkt(i * self.w / nx, j * self.h / ny, float(holen(glatt, i * self.w / nx, j * self.h / ny))) for i in range(nx + 1)] for j in range(ny + 1)]
            for j in range(ny):
                for i in range(nx):
                    s = np.s_[int(j * self.n / ny):int((j + 1) * self.n / ny) + 1, int(i * self.b / nx):int((i + 1) * self.b / nx) + 1]
                    if self.alpha[s].any():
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
