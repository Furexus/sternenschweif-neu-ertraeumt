"""Zeichner der eigenen Kampfdekoration (tools/dekoration_grafik.py).

Kleine Modelle aus Ellipsoiden, Ketten (Aeste, Halme) und konvexen Koerpern (Bretter, Faesser, Felsen) werden in der
Ansicht des Kampfbretts gezeichnet (Raute 20 x 10, Kamera 30 Grad) und auf die Farbstufen des Materials begrenzt.
Koordinaten: a = Spalte (nach rechts unten), b = Zeile (nach rechts oben), h = Hoehe; 1 Einheit = 1 Pixel quer, ein Feld
ist F = 14,14 Einheiten breit, der Ursprung ist die Mitte des Ankerfelds.
"""
import math
import random

import numpy as np
from PIL import Image

F = 10 * math.sqrt(2)
SS = 4
_W = math.sqrt(0.5)
RECHTS = np.array([_W, _W, 0.0])
VORN = np.array([_W, -_W, 0.0])
OBEN = np.array([0, 0, 1.0])
_K = math.cos(math.radians(30))
ZUR_KAMERA = VORN * _K + OBEN * 0.5
RUNTER = VORN * 0.5 - OBEN * _K
LICHT = -0.62 * RECHTS + 0.42 * VORN + 0.72 * OBEN
LICHT /= np.linalg.norm(LICHT)


def norm(a):
    a = np.asarray(a, float)
    return a / (np.linalg.norm(a) + 1e-9)


def drehung(um_h=0.0, um_a=0.0, um_b=0.0):
    """Drehmatrix (Grad)"""
    x, y, z = (math.radians(w) for w in (um_a, um_b, um_h))
    ra = np.array([[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]])
    rb = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    rh = np.array([[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]])
    return rh @ rb @ ra


def _streu(ix, iy, iz):
    n = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def rauschen(p):
    """Weiches Rauschen 0..1 an den Punkten p (n, 3)"""
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                g = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + g * _streu(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return out


class Szene:
    """Zeichenflaeche: `links`/`rechts`/`hoch`/`tief` Pixel um den Fusspunkt des Ankerfelds"""

    def __init__(self, stoffe, name="", links=60, rechts=60, hoch=100, tief=24):
        self.stoffe, self.namen = stoffe, list(stoffe)
        self.zufall = random.Random(name)
        self.ox, self.oy, self.w, self.h = links, hoch, links + rechts, hoch + tief
        n = (self.h * SS, self.w * SS)
        self.tiefe = np.full(n, -1e9)
        self.stoff = np.full(n, -1, int)
        self.ton = np.zeros(n)
        self.dreh = np.eye(3)
        self.ort = np.zeros(3)
        self.boden = -0.7   # nichts darunter (Bordwaende reichen tiefer)
        self.deckel = None  # Hoehe, in der alles abgeschnitten wird (niedrige Mauern)
        self.schnee = False
        self.bewuchs = None  # (Stoff, wie flach die Flaeche sein muss, Anteil): Moos oder Gras auf der Oberseite

    # --- Zeichnen ---

    def _kasten(self, punkte, rand):
        u, w = punkte @ RECHTS, punkte @ RUNTER
        x0 = max(int((u.min() - rand + self.ox) * SS), 0)
        x1 = min(int((u.max() + rand + self.ox) * SS) + 2, self.w * SS)
        y0 = max(int((w.min() - rand + self.oy) * SS), 0)
        y1 = min(int((w.max() + rand + self.oy) * SS) + 2, self.h * SS)
        if x0 >= x1 or y0 >= y1:
            return None
        yy, xx = np.mgrid[y0:y1, x0:x1]
        grund = ((xx + 0.5) / SS - self.ox)[..., None] * RECHTS + ((yy + 0.5) / SS - self.oy)[..., None] * RUNTER
        return (slice(y0, y1), slice(x0, x1)), grund

    def _setzen(self, feld, grund, k, n, treffer, stoff, heller, muster):
        vorn = treffer & (k > self.tiefe[feld])
        vorn &= grund[..., 2] + k * ZUR_KAMERA[2] > self.boden
        if self.deckel is not None:
            vorn &= grund[..., 2] + k * ZUR_KAMERA[2] < self.deckel + 0.2
        if not vorn.any():
            return
        p = grund[vorn] + k[vorn][:, None] * ZUR_KAMERA
        nn = n[vorn]
        m = self.stoffe[stoff]
        ton = 0.16 + 0.74 * np.clip(nn @ LICHT, 0, 1) + 0.10 * np.clip(nn @ OBEN, 0, 1) + heller + m.get("heller", 0.0)
        if "rausch" in m:
            g, s = m["rausch"]
            ton = ton + (rauschen(p / np.array(g) + 7.3) - 0.5) * 2 * s
        if "rillen" in m:  # Maserung laengs der Hoehe (Rinde)
            g, s = m["rillen"]
            w = np.arctan2(p[:, 1] - self.ort[1], p[:, 0] - self.ort[0])
            ton = ton + (rauschen(np.stack([w * g, p[:, 2] * 0.12, w * 0], 1) + 3.1) - 0.5) * 2 * s
        if muster is not None:
            ton = ton + muster((p - self.ort) @ self.dreh)
        if not m.get("leuchtet"):
            ton = ton - 0.16 * np.clip(1 - p[:, 2] / 7.0, 0, 1)
        nummer = np.full(len(ton), self.namen.index(stoff))
        if self.bewuchs:
            b, flach, anteil = self.bewuchs
            nummer[(nn[:, 2] + (rauschen(p / 3.0) - 0.5) * 0.9 > flach) & (rauschen(p / 4.5 + 20) < anteil)] = self.namen.index(b)
        if self.schnee:
            nummer[nn[:, 2] + (rauschen(p / 2.4 + 7) - 0.5) * 0.8 > 0.50] = self.namen.index("schnee")
        self.tiefe[feld][vorn] = k[vorn]
        self.stoff[feld][vorn] = nummer
        self.ton[feld][vorn] = ton

    def welt(self, p):
        return self.dreh @ np.asarray(p, float) + self.ort

    def kugel(self, mitte, r, stoff, heller=0.0, dreh=None, muster=None):
        c = self.welt(mitte)
        r = np.array([r] * 3 if np.isscalar(r) else r, float)
        k = self._kasten(c[None], r.max())
        if k is None:
            return
        feld, grund = k
        R = (self.dreh @ (np.eye(3) if dreh is None else dreh)) / r  # Spalten = Achsen / Radius
        o = (grund - c) @ R
        d = ZUR_KAMERA @ R
        aa, bb, cc = d @ d, o @ d, (o * o).sum(-1) - 1
        disk = bb * bb - aa * cc
        t = disk > 0
        kk = np.where(t, (-bb + np.sqrt(np.maximum(disk, 0))) / aa, -1e9)
        q = o + kk[..., None] * d
        n = q @ R.T
        n = n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9)
        self._setzen(feld, grund, kk, n, t, stoff, heller, muster)

    def kette(self, punkte, r0, r1, stoff, heller=0.0, muster=None):
        """Ast, Halm, Seil: runde Kette durch die Punkte, Dicke von r0 nach r1"""
        punkte = [np.asarray(p, float) for p in punkte]
        laenge = sum(np.linalg.norm(q - p) for p, q in zip(punkte, punkte[1:])) + 1e-9
        weg = 0.0
        for p, q in zip(punkte, punkte[1:]):
            d = np.linalg.norm(q - p)
            r = r0 + (r1 - r0) * weg / laenge
            for i in range(max(int(d / max(r * 0.45, 0.22)), 1)):
                t = i / max(int(d / max(r * 0.45, 0.22)), 1)
                self.kugel(p + (q - p) * t, max(r0 + (r1 - r0) * (weg + d * t) / laenge, 0.2), stoff, heller, None, muster)
            weg += d

    def konvex(self, mitte, normalen, abstaende, stoff, heller=0.0, dreh=None, muster=None):
        """Koerper aus Ebenen: n · (p − mitte) <= abstand"""
        c = self.welt(mitte)
        N = np.asarray(normalen, float) @ (self.dreh @ (np.eye(3) if dreh is None else dreh)).T
        D = np.asarray(abstaende, float)
        if self.deckel is not None:
            if self.deckel <= c[2] - D.max() * 1.8:
                return
            N, D = np.vstack([N, OBEN]), np.append(D, self.deckel - c[2])
            if D[-1] < -D[:-1].max():
                return
        R = float(np.asarray(abstaende, float).max()) * 2.0 + 1
        k = self._kasten(c[None], R)
        if k is None:
            return
        feld, grund = k
        o = (grund - c) @ N.T
        d = N @ ZUR_KAMERA
        with np.errstate(divide="ignore", invalid="ignore"):
            t = (D - o) / d
        ein = np.where(d > 1e-9, t, np.inf)
        aus = np.where(d < -1e-9, t, -np.inf)
        innen = np.all(np.where(np.abs(d) <= 1e-9, o <= D, True), -1)
        welche = ein.argmin(-1)
        kk = ein.min(-1)
        treffer = innen & (kk > aus.max(-1))
        self._setzen(feld, grund, kk, N[welche], treffer, stoff, heller, muster)

    def quader(self, mitte, masse, stoff, heller=0.0, dreh=None, muster=None):
        """Mitte und Kantenlaengen (a, b, h)"""
        n = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
        self.konvex(mitte, n, np.repeat(np.array(masse, float) / 2, 2), stoff, heller, dreh, muster)

    def walze(self, fuss, r, hoehe, stoff, heller=0.0, dreh=None, r_oben=None, seiten=24, muster=None):
        """Zylinder oder Kegelstumpf, Achse h, `fuss` = Mitte der Unterseite"""
        r2 = r if r_oben is None else r_oben
        s = (r - r2) / hoehe
        w = [2 * math.pi * (i + 0.5) / seiten for i in range(seiten)]
        l = math.sqrt(1 + s * s)
        n = [[math.cos(x) / l, math.sin(x) / l, s / l] for x in w] + [[0, 0, 1], [0, 0, -1]]
        d = [(r + r2) / 2 / l] * seiten + [hoehe / 2] * 2
        R = np.eye(3) if dreh is None else dreh
        self.konvex(np.asarray(fuss, float) + R @ np.array([0, 0, hoehe / 2]), n, d, stoff, heller, dreh, muster)

    def gelaende(self, hoehe, x0, x1, y0, y1, oben, stoff, hang=None, steil=0.62, muster=None, heller=0.0):
        """Huegel, Haenge, Mulden: `hoehe(a, b)` (Felder gleicher Form) ueber dem Rechteck x0..x1 / y0..y1, hoechstens `oben`
        hoch. Wo die Flaeche steiler ist als `steil` (Normale nach oben), liegt der Stoff `hang`."""
        fein = 0.5
        ga, gb = np.meshgrid(np.arange(x0, x1 + fein, fein), np.arange(y0, y1 + fein, fein), indexing="ij")
        karte = np.maximum(hoehe(ga, gb), 0.0)
        da, db = np.gradient(karte, fein)
        ecken = np.array([[a, b, h] for a in (x0, x1) for b in (y0, y1) for h in (0, oben)], float)
        k = self._kasten(ecken @ self.dreh.T + self.ort, 1)
        if k is None:
            return
        feld, grund = k
        g = (grund - self.ort) @ self.dreh   # Rechnen im gedrehten Modell
        d = ZUR_KAMERA @ self.dreh
        form = g.shape[:2]
        treffer, kk = np.zeros(form, bool), np.full(form, -1e9)
        n = np.zeros(form + (3,))
        for h in np.arange(oben, 0.4, -0.3):
            t = (h - g[..., 2]) / d[2]
            ia = np.rint((g[..., 0] + t * d[0] - x0) / fein).astype(int)
            ib = np.rint((g[..., 1] + t * d[1] - y0) / fein).astype(int)
            drin = ~treffer & (ia >= 0) & (ib >= 0) & (ia < karte.shape[0]) & (ib < karte.shape[1])
            ia, ib = np.where(drin, ia, 0), np.where(drin, ib, 0)
            neu = drin & (karte[ia, ib] >= h)
            kk[neu] = t[neu]
            n[neu] = np.stack([-da[ia, ib][neu], -db[ia, ib][neu], np.ones(neu.sum())], -1)
            treffer |= neu
        n = n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9)
        schroff = treffer & (n[..., 2] < steil) if hang else np.zeros(form, bool)
        n = n @ self.dreh.T
        self._setzen(feld, grund, kk, n, treffer & ~schroff, stoff, heller, muster)
        if hang:
            self._setzen(feld, grund, kk, n, schroff, hang, heller, muster)

    def fels(self, mitte, masse, stoff="fels", heller=0.0, kanten=16, samen=None):
        """Brocken mit Bruchflaechen; Masse = halbe Achsen"""
        z = random.Random(samen if samen is not None else self.zufall.random())
        n, d = [], []
        m = np.array(masse, float)
        for i in range(kanten):
            h = 1 - 2 * (i + 0.5) / kanten
            w = i * 2.399963 + z.uniform(-0.35, 0.35)
            q = math.sqrt(1 - h * h)
            r = np.array([q * math.cos(w), q * math.sin(w), h + z.uniform(-0.15, 0.15)])
            r = r / np.linalg.norm(r)
            stuetze = np.linalg.norm(r * m) * z.uniform(0.74, 0.94)
            n.append(r)
            d.append(stuetze)
        self.konvex(mitte, n, d, stoff, heller)

    # --- Bild ---

    def bild(self, rand=0.16, korn_samen=1):
        """Verkleinern, Kanten absetzen, auf Farbstufen begrenzen"""
        H, W = self.h, self.w
        st = self.stoff.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, -1)
        to = self.ton.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, -1)
        ti = self.tiefe.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, -1)
        gew = np.array([self.stoffe[n].get("gewicht", 1.0) for n in self.namen] + [0.0])[st]
        decke = gew.sum(-1) / (SS * SS)
        voll = decke >= 0.42
        n = len(self.namen)
        stimmen = np.stack([(gew * (st == i)).sum(-1) for i in range(n)], -1)
        wahl = stimmen.argmax(-1)
        eigen = st == wahl[..., None]
        zahl = np.maximum(eigen.sum(-1), 1)
        ton = (to * eigen).sum(-1) / zahl
        tief = np.where(eigen, ti, 0).sum(-1) / zahl
        tief = np.where(voll, tief, -1e9)
        # Kanten: wer hinter einem Nachbarn liegt, wird dunkler; am unteren und rechten Umriss ebenso
        for dy, dx, s in ((0, 1, 1.0), (0, -1, 0.6), (1, 0, 1.0), (-1, 0, 0.6)):
            nachbar = np.roll(tief, (-dy, -dx), (0, 1))
            ton = ton - np.where(voll & (nachbar > -1e8) & (nachbar - tief > 2.2), rand * s, 0)
            if (dy, dx) in ((0, 1), (1, 0)):
                ton = ton - np.where(voll & (nachbar < -1e8), rand * 0.7, 0)
        z = np.random.RandomState(korn_samen)
        korn = z.uniform(-1, 1, (H, W))
        aus = np.zeros((H, W, 4), np.uint8)
        for i, name in enumerate(self.namen):
            m = self.stoffe[name]
            w = voll & (wahl == i)
            if not w.any():
                continue
            farben = np.array([[int(f[j:j + 2], 16) for j in (0, 2, 4)] for f in m["farben"].split()])
            t = ton[w] + korn[w] * m.get("korn", 0.06)
            stufe = np.clip((np.clip(t, 0, 0.999) * len(farben)).astype(int), 0, len(farben) - 1)
            aus[w, :3] = farben[stufe]
            aus[w, 3] = 255
        return Image.fromarray(aus, "RGBA")
