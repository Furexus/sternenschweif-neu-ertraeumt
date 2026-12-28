"""Eigene Wände, Böden und Decken der Dungeons nach godot/assets/eigen/dungeon/ (<Material des Originals>.png, Wände auch .obj).

Jeder Stein wird einzeln gelegt (Vieleck in Einheiten), bekommt einen eigenen Ausschnitt einer Fotovorlage (CC0,
tools/daten/*_texturen/QUELLEN.md), einen eigenen Farbton, Fugen, Kantenlicht und Moos. Wandtexturen reichen über vier Felder
(688 x 120 Einheiten), Böden und Decken über zwei mal zwei; alle sind in beide Richtungen kachelbar. Zu jeder Wand gehört ein
Relief mit einer Oberfläche je Feld (Vorderseite -z, Ebene z = -86): gefaste Steine bzw. bei gewachsenem Fels ein Höhengitter.

    python tools/dungeon_grafik.py [Material ...] [--bogen screens/dungeon_waende.png]      danach Godot --import
"""
from __future__ import annotations

import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

from haus3d import DICHTE, WURZEL, _hex, helligkeit

ZIEL = WURZEL / "godot" / "assets" / "eigen" / "dungeon"
QUELLEN = [WURZEL / "tools" / "daten" / o for o in ("natur_texturen", "haus_texturen")]
FELD, HOCH = 172.0, 120.0
FB, FH = 292, 204                      # Texel je Feld in der Breite, Texel je Wandhöhe
HOHE = ("f1w02", "f1w03", "f1w05")       # Räume des Palasts: 140 statt 120 Einheiten hoch, die Textur wird gestreckt
WAND, BODEN = (4 * FELD, HOCH), (2 * FELD, 2 * FELD)


# --- Rauschen und Fotos -------------------------------------------------------------------------------------------------------

def flecken(form, teile, saat, stufen=3):
    """Weiches kachelbares Rauschen 0 … 1; `teile` Gitterpunkte (hoch, breit)"""
    rng = np.random.default_rng(saat)
    summe, gewicht, staerke = np.zeros(form), 0.0, 1.0
    ty, tx = teile
    for _ in range(stufen):
        g = rng.random((ty, tx))
        y, x = np.arange(form[0]) / form[0] * ty, np.arange(form[1]) / form[1] * tx
        i, j, fy, fx = y.astype(int), x.astype(int), y % 1, x % 1
        fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None]
        i1, j1 = (i + 1) % ty, (j + 1) % tx
        summe += staerke * ((g[i][:, j] * (1 - fx) + g[i][:, j1] * fx) * (1 - fy) + (g[i1][:, j] * (1 - fx) + g[i1][:, j1] * fx) * fy)
        gewicht, staerke, ty, tx = gewicht + staerke, staerke * 0.55, ty * 2, tx * 2
    return summe / gewicht


def foto(name):
    pfad = next(q / f"{name}.jpg" for q in QUELLEN if (q / f"{name}.jpg").exists())
    bild = helligkeit(np.asarray(Image.open(pfad).convert("RGB"), float))
    return np.clip(bild, -1.1 if name == "fels" else -2.0, 2.2)          # tiefe Risse der Felsvorlage würden sich sichtbar wiederholen


# --- Verbände: Listen von Vielecken (x nach rechts, y nach unten, in Einheiten) -------------------------------------------------

def _teile(rng, summe, klein, gross):
    """Zufällige Längen zwischen klein und gross, die zusammen `summe` ergeben"""
    n = max(1, round(summe / ((klein + gross) / 2)))
    w = rng.uniform(klein, gross, n)
    return w * summe / w.sum()


def _eck(x0, y0, x1, y1, rng, wackeln, fase):
    def z():
        return rng.uniform(0, wackeln) if wackeln else 0.0
    f = [min(fase * rng.uniform(0.5, 1.4), (x1 - x0) / 3, (y1 - y0) / 3) for _ in range(4)] if fase else [0] * 4
    p = [(x0 + z(), y0 + z()), (x1 - z(), y0 + z()), (x1 - z(), y1 - z()), (x0 + z(), y1 - z())]
    if not fase:
        return np.array(p)
    (a, b, c, d) = p
    return np.array([(a[0], a[1] + f[0]), (a[0] + f[0], a[1]), (b[0] - f[1], b[1]), (b[0], b[1] + f[1]),
                     (c[0], c[1] - f[2]), (c[0] - f[2], c[1]), (d[0] + f[3], d[1]), (d[0], d[1] - f[3])])


def lagen(groesse, rng, hoch, breit, wackeln=0.6, fase=0.0, doppelt=0.0):
    """Mauerwerk in Lagen; `doppelt`: Anteil der Stücke, die in zwei flache Steine zerfallen"""
    steine, y = [], 0.0
    hoehen = _teile(rng, groesse[1], *hoch) if hoch[0] != hoch[1] else np.full(round(groesse[1] / hoch[0]), hoch[0])
    for h in hoehen:
        x = rng.uniform(0, breit[1])
        for b in _teile(rng, groesse[0], *breit):
            if doppelt and rng.random() < doppelt:
                m = h * rng.uniform(0.38, 0.62)
                steine += [_eck(x, y, x + b, y + m, rng, wackeln, fase), _eck(x, y + m, x + b, y + h, rng, wackeln, fase)]
            else:
                steine.append(_eck(x, y, x + b, y + h, rng, wackeln, fase))
            x += b
        y += h
    return steine


def verband(groesse, rng, hoch, breit, wackeln=0.3):
    """Gleichmäßiger Läuferverband"""
    steine = []
    for r in range(round(groesse[1] / hoch)):
        for s in range(round(groesse[0] / breit)):
            x = (s + 0.5 * (r % 2)) * breit
            steine.append(_eck(x, r * hoch, x + breit, (r + 1) * hoch, rng, wackeln, 0))
    return steine


def platten(groesse, rng, mass, wackeln=0.2):
    """Unregelmäßige rechteckige Platten im Raster `mass` (ungefähr), 1 bis 3 Raster breit und 1 bis 2 hoch"""
    nx, ny = 2 * round(groesse[0] / mass / 2), round(groesse[1] / mass)
    mx, my = groesse[0] / nx, groesse[1] / ny
    belegt, steine = np.zeros((ny, nx), bool), []
    for j in range(ny):
        for i in range(nx):
            if belegt[j, i]:
                continue
            for b, h in [(int(rng.integers(1, 4)), int(rng.integers(1, 3))), (2, 1), (1, 2), (1, 1)]:
                feld = np.ix_(range(j, min(j + h, ny)), [(i + k) % nx for k in range(b)])
                if j + h <= ny and not belegt[feld].any():
                    belegt[feld] = True
                    steine.append(_eck(i * mx, j * my, (i + b) * mx, (j + h) * my, rng, wackeln, 0))
                    break
    return steine


def zellen(groesse, rng, mass, unruhe=0.36, flach=1.0):
    """Rundliche Feldsteine: Voronoizellen eines verschobenen Wabengitters, über den Rand umlaufend"""
    nx, ny = round(groesse[0] / mass), 2 * round(groesse[1] / (mass * 0.9 * flach) / 2)
    sx, sy = groesse[0] / nx, groesse[1] / ny
    p = np.array([((i + 0.5 * (j % 2) + rng.uniform(-unruhe, unruhe)) * sx, (j + rng.uniform(-unruhe, unruhe)) * sy)
                  for j in range(ny) for i in range(nx)])
    alle = np.concatenate([p + (a * groesse[0], b * groesse[1]) for a in (-1, 0, 1) for b in (-1, 0, 1)])
    steine = []
    for q in p:
        eck = np.array([(q[0] - 2 * mass, q[1] - 2 * mass), (q[0] + 2 * mass, q[1] - 2 * mass), (q[0] + 2 * mass, q[1] + 2 * mass), (q[0] - 2 * mass, q[1] + 2 * mass)])
        ab = np.hypot(*(alle - q).T)
        for k in np.argsort(ab)[1:19]:
            n = alle[k] - q
            eck = schneiden(eck, n, n @ (alle[k] + q) / 2)
        steine.append(eck)
    return steine


def schneiden(eck, n, d):
    """Vieleck auf die Halbebene n·p <= d beschneiden"""
    raus = []
    for a, b in zip(eck, np.roll(eck, -1, 0)):
        u, v = n @ a - d, n @ b - d
        if u <= 0:
            raus.append(a)
        if (u < 0 < v) or (v < 0 < u):
            raus.append(a + (b - a) * u / (u - v))
    return np.array(raus) if len(raus) > 2 else np.zeros((0, 2))


# --- Malen ----------------------------------------------------------------------------------------------------------------------

class Bild:
    def __init__(self, groesse, saat):
        self.groesse, self.saat = groesse, saat
        self.b, self.h = round(groesse[0] / FELD * FB), FH if groesse[1] == HOCH else round(groesse[1] / FELD * FB)
        self.sx, self.sy = self.b / groesse[0], self.h / groesse[1]
        self.form = (self.h, self.b)
        self.rng = np.random.default_rng(saat)
        self.farbe = np.zeros((*self.form, 3))
        self.hoehe = np.zeros(self.form)           # 0 Fuge … 1 Steinfläche
        self.steine = []                           # (Vieleck, Höhe des Reliefs)

    def mauern(self, steine, vorlage, toene, fuge=None, fugenbreite=1.5, rund=2.6, kontrast=0.13, relief=(2.0, 4.2), risse=0.12, streuung=0.10, foto_mass=1.0):
        bild, rng = foto(vorlage), self.rng
        if foto_mass != 1.0:
            bild = np.asarray(Image.fromarray(bild.astype(np.float32)).resize([round(s * foto_mass) for s in bild.shape[::-1]], Image.LANCZOS), float)
        wackel = (flecken(self.form, (max(2, round(self.groesse[1] / 9)), round(self.groesse[0] / 9)), self.saat + 7, 2) - 0.5) * 3.2
        if fuge is None:                           # Mörtel in der Farbe der Steine
            fuge = np.mean([np.array(a, float) * 0.82 + np.array(c, float) * 0.13 for a, c in toene], 0)
        self.farbe[:] = np.array(fuge, float) * (0.75 + 0.5 * flecken(self.form, (30, 60), self.saat + 8, 2)[..., None])
        for eck in steine:
            if len(eck) < 3:
                continue
            x0, y0 = np.floor(eck.min(0) * (self.sx, self.sy)).astype(int)
            x1, y1 = np.ceil(eck.max(0) * (self.sx, self.sy)).astype(int)
            yy, xx = np.mgrid[y0:y1, x0:x1]
            iy, ix = yy % self.h, xx % self.b
            px, py = (xx + 0.5) / self.sx, (yy + 0.5) / self.sy
            ab = []
            for a, b in zip(eck, np.roll(eck, -1, 0)):
                k = b - a
                lang = np.hypot(*k)
                if lang > 0.01:
                    ab.append(((px - a[0]) * -k[1] + (py - a[1]) * k[0]) / lang)
            ab = np.array(ab)
            tief = -rund * np.log(np.exp(-np.clip(ab, -20, 40) / rund).sum(0))     # weiche Ecken
            tief = tief - fugenbreite * 0.5 + wackel[iy, ix] * 0.45
            h = np.clip(tief / 2.4, 0, 1)
            drin = tief > 0
            hoch, breit = yy.shape
            oy, ox = rng.integers(0, bild.shape[0]), rng.integers(0, bild.shape[1])
            struktur = bild[(np.arange(hoch) + oy) % bild.shape[0]][:, (np.arange(breit) * rng.choice([-1, 1]) + ox) % bild.shape[1]]
            ton = toene[rng.choice(len(toene))]
            wert = 0.50 + rng.normal(0, streuung) + kontrast * struktur
            # Kantenlicht: oben und links hell, unten und rechts dunkel, dazu leichte Wölbung
            gy, gx = np.gradient(np.clip(tief / 4.0, 0, 1)) if min(hoch, breit) > 1 else (0, 0)
            wert = wert + np.clip(gy * 1.5 + gx * 0.7, -0.26, 0.30) + 0.05 * ((py - eck[:, 1].mean()) / max(1, np.ptp(eck[:, 1])) * -1.2)
            if rng.random() < risse and min(hoch, breit) > 14:                    # Riss als Zickzack
                lauf = np.cumsum(rng.normal(0, 1.1, hoch)) + rng.uniform(0.25, 0.75) * breit
                wert = wert - 0.30 * (np.abs(np.arange(breit)[None] - lauf[:, None]) < 0.8)
            dunkel, hell = np.array(ton[0], float), np.array(ton[1], float)
            stein = dunkel + (hell - dunkel) * np.clip(wert, 0, 1.12)[..., None]
            stein *= (0.55 + 0.45 * h)[..., None]
            self.farbe[iy[drin], ix[drin]] = stein[drin]
            self.hoehe[iy[drin], ix[drin]] = h[drin]
            self.steine.append((eck, rng.uniform(*relief)))
        return self

    def fels(self, vorlage, dunkel, hell, grob=(3, 14), tief=8.0, kontrast=0.15, adern=None):
        """Gewachsener Fels: Höhen aus Rauschen mit Graten, darauf die Fotovorlage"""
        r = flecken(self.form, grob, self.saat + 1, 4)
        grat = 1 - np.abs(flecken(self.form, (grob[0] * 2, grob[1] * 2), self.saat + 2, 3) - 0.5) * 2
        h = 0.62 * r + 0.38 * grat ** 2
        h = (h - h.min()) / (h.max() - h.min())
        bild = foto(vorlage)
        gross = np.asarray(Image.fromarray(bild.astype(np.float32)).resize((2 * FB, 2 * FB), Image.LANCZOS), float)     # kachelbar über zwei Felder
        s = np.tile(gross, (1, 2))[:self.h, :self.b].copy()
        if self.h < 2 * FB:                                                       # Wand: unten in das überblenden, was oben vorausgeht
            a = np.linspace(0, 1, 40)[:, None]
            s[-40:] = s[-40:] * (1 - a) + np.tile(gross, (1, 2))[-40:, :self.b] * a
        gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * self.h / 60
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * self.h / 60
        wert = 0.20 + 0.52 * h + kontrast * s + np.clip(gy * 0.9 + gx * 0.4, -0.22, 0.22)
        self.farbe = np.array(dunkel, float) + (np.array(hell, float) - np.array(dunkel, float)) * np.clip(wert, 0, 1.1)[..., None]
        if adern is not None:
            m = np.clip((flecken(self.form, (5, 18), self.saat + 5, 4) - 0.60) * 9, 0, 1)[..., None]
            self.farbe = self.farbe * (1 - m) + np.array(adern, float) * (0.45 + 0.8 * np.clip(wert, 0, 1))[..., None] * m
        self.hoehe, self.tief = h, tief
        return self

    def mauerfoto(self, name, toene, tief=5.0, buntheit=0.7, zeile=0, kontrast=0.19):
        """Echtes Bruchsteinmauerwerk: Fotovorlage in ihrer eigenen Größe, je Gegend anders getönt; das Relief folgt dem Bild"""
        pfad = next(q / f"{name}.jpg" for q in QUELLEN if (q / f"{name}.jpg").exists())
        kante = self.b // 3
        bild = np.asarray(Image.open(pfad).convert("RGB").resize((self.b - 2 * kante, 2 * FH - 20), Image.LANCZOS), float)
        bild = np.concatenate([bild, bild, bild], 1)[:, :self.b]
        alle = np.roll(bild, -zeile, 0)
        a = np.linspace(0, 1, 16)[:, None, None]
        s = alle[:self.h].copy()
        s[-16:] = s[-16:] * (1 - a) + alle[-16:] * a
        wert = np.clip(helligkeit(s), -2.6, 2.4)
        ton = s / (s.mean(2, keepdims=True) + 1) - (s.mean((0, 1)) / s.mean())
        lage = flecken(self.form, (4, 23), self.saat + 1, 3)
        reihe = np.clip((lage - lage.min()) / np.ptp(lage) * len(toene), 0, len(toene) - 1.001)
        i = reihe.astype(int)
        f = (reihe - i)[..., None]
        d, h = (np.array([p[k] for p in toene], float) for k in (0, 1))
        j = np.minimum(i + 1, len(toene) - 1)
        w = np.clip(0.46 + kontrast * wert, 0, 1.1)[..., None]
        self.farbe = (d[i] * (1 - f) + d[j] * f) * (1 - w) + (h[i] * (1 - f) + h[j] * f) * w
        self.farbe *= 1 + buntheit * ton
        weich = np.asarray(Image.fromarray(wert.astype(np.float32)), float)
        for _ in range(3):                         # das Relief nimmt nur die Steine, nicht ihr Korn
            weich = sum(np.roll(weich, (y, x), (0, 1)) for y in (-2, 0, 2) for x in (-2, 0, 2)) / 9
        self.hoehe = np.clip((weich + 1.3) / 2.2, 0, 1)
        self.tief = tief
        return self

    def moos(self, farbe=(52, 74, 30), menge=0.5, fugen=True):
        """Moos wächst fleckig aus den Fugen"""
        m = np.clip((flecken(self.form, (max(3, round(self.groesse[1] / 30)), round(self.groesse[0] / 30)), self.saat + 21, 4) - 1 + menge) * 6, 0, 1)
        if fugen:
            m = m * np.clip(1.25 - self.hoehe * 0.9, 0, 1)
        fein = 0.6 + 0.8 * self.rng.random(self.form)
        self.farbe = self.farbe * (1 - m[..., None]) + np.array(farbe, float) * fein[..., None] * m[..., None]
        return self

    def tupfen(self, farbe, menge, staerke=0.5, teile=26):
        """Weiche Verfärbungen (Ruß, Rost, Feuchte)"""
        m = np.clip((flecken(self.form, (max(2, round(self.groesse[1] / teile)), round(self.groesse[0] / teile)), self.saat + 31, 3) - 1 + menge) * 4, 0, 1)[..., None] * staerke
        hell = self.farbe.mean(2, keepdims=True) / 110
        self.farbe = self.farbe * (1 - m) + np.array(farbe, float) * hell * m
        return self

    def rechteck(self, x0, y0, x1, y1):
        """Schnitt in Texeln für Einheiten"""
        return slice(round(y0 * self.sy), round(y1 * self.sy)), slice(round(x0 * self.sx), round(x1 * self.sx))

    def schreiben(self, name, farben=28):
        ZIEL.mkdir(parents=True, exist_ok=True)
        bild = Image.fromarray(np.clip(self.farbe, 0, 255).astype(np.uint8)).quantize(farben, Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
        bild.quantize(farben).save(ZIEL / f"{name}.png", optimize=True)


# --- Relief ---------------------------------------------------------------------------------------------------------------------

def relief_schreiben(name, bild):
    """Je Feld der Wandtextur eine Oberfläche `feld_0` … `feld_3`; x nach links gesehen (+x = Westen), Vorderseite -z"""
    ecken, uvs, raus = [], [], []
    oben = 80.0 if name in HOHE else 60.0

    def punkt(x, y, tief):                         # x, y in Einheiten der Textur, Feld beginnt bei x0
        ecken.append((86.0 - (x - x0), oben - y * (oben + 60.0) / HOCH, -86.0 - tief))
        uvs.append((x / bild.groesse[0], 1 - y / bild.groesse[1]))
        return len(ecken)

    for feld in range(4):
        x0 = feld * FELD
        flaechen = []
        if hasattr(bild, "tief"):
            nx, ny = 20, 14
            h = lambda x, y: float(bild.hoehe[int(y * bild.sy) % bild.h, int(x * bild.sx) % bild.b]) * bild.tief
            g = [[punkt(x0 + i * FELD / nx, j * HOCH / ny, h(x0 + i * FELD / nx, j * HOCH / ny)) for i in range(nx + 1)] for j in range(ny + 1)]
            flaechen += [(g[j][i], g[j + 1][i], g[j + 1][i + 1], g[j][i + 1]) for j in range(ny) for i in range(nx)]
            for i, um in ((0, False), (nx, True)):                                 # Seiten schließen
                r = [punkt(x0 + i * FELD / nx, j * HOCH / ny, 0) for j in range(ny + 1)]
                for j in range(ny):
                    q = (g[j][i], r[j], r[j + 1], g[j + 1][i])
                    flaechen.append(q[::-1] if um else q)
        else:
            q = [punkt(x0, 0, 0), punkt(x0, HOCH, 0), punkt(x0 + FELD, HOCH, 0), punkt(x0 + FELD, 0, 0)]
            flaechen.append(tuple(q))
            for eck, hoch in bild.steine:
                for schub in [(a, c) for a in (0, -bild.groesse[0], bild.groesse[0]) for c in (0, -HOCH, HOCH)]:
                    e = eck + schub                                                # auf das Feld beschneiden
                    for n, d in (((-1.0, 0.0), -x0), ((1.0, 0.0), x0 + FELD), ((0.0, -1.0), 0.0), ((0.0, 1.0), HOCH)):
                        e = schneiden(e, np.array(n), d) if len(e) else e
                    if len(e) < 3 or np.ptp(e[:, 0]) < 1.5 or np.ptp(e[:, 1]) < 1.5:
                        continue
                    m = e.mean(0)
                    innen = e.copy()
                    for k in range(len(e)):                                        # Fase; an der Feldgrenze gerade
                        for achse in (0, 1):
                            if not (achse == 0 and min(abs(e[k, 0] - x0), abs(e[k, 0] - x0 - FELD)) < 0.01):
                                innen[k, achse] += np.sign(m[achse] - e[k, achse]) * min(2.0, abs(m[achse] - e[k, achse]) * 0.4)
                    a = [punkt(*p, 0) for p in e]
                    b = [punkt(*p, hoch) for p in innen]
                    n = len(e)
                    flaechen.append(tuple(b[::-1]))
                    flaechen += [(b[k], b[(k + 1) % n], a[(k + 1) % n], a[k]) for k in range(n)]
        raus.append((feld, flaechen))
    with open(ZIEL / f"{name}.obj", "w", encoding="ascii", newline="\n") as f:
        f.write(f"mtllib {name}.mtl\n")
        f.writelines("v %.2f %.2f %.2f\n" % p for p in ecken)
        f.writelines("vt %.4f %.4f\n" % p for p in uvs)
        for feld, flaechen in raus:
            f.write(f"usemtl feld_{feld}\n")
            f.writelines("f " + " ".join(f"{i}/{i}" for i in q) + "\n" for q in flaechen)
    with open(ZIEL / f"{name}.mtl", "w", encoding="ascii", newline="\n") as f:
        f.writelines(f"newmtl feld_{i}\nKd 1 1 1\nmap_Kd {name}.png\n" for i in range(4))


# --- Materialien ----------------------------------------------------------------------------------------------------------------

def _wand(saat):
    return Bild(WAND, saat)


def _boden(saat):
    return Bild(BODEN, saat)


BLAU = [((12, 18, 38), (92, 120, 176)), ((10, 20, 44), (76, 112, 180)), ((18, 22, 38), (104, 122, 160))]
ROT = [((34, 8, 6), (176, 66, 38)), ((40, 10, 6), (190, 84, 42)), ((30, 10, 10), (150, 56, 44))]
OCKER = [((34, 22, 6), (176, 132, 54)), ((40, 26, 8), (188, 146, 70)), ((30, 20, 10), (156, 114, 56))]
GRAU = [((20, 19, 20), (150, 142, 140)), ((24, 21, 20), (160, 146, 134)), ((18, 20, 22), (132, 136, 140))]
BRAUN = [((26, 16, 8), (164, 118, 66)), ((30, 18, 8), (178, 134, 76)), ((22, 16, 12), (132, 104, 74)), ((32, 16, 8), (158, 100, 54))]
VIOLETT = [((12, 8, 32), (92, 82, 168)), ((14, 8, 36), (80, 70, 158)), ((18, 10, 30), (110, 84, 150))]
ERDIG = [((24, 16, 10), (146, 116, 78)), ((28, 18, 10), (162, 126, 82)), ((22, 17, 13), (122, 104, 80)), ((34, 16, 10), (150, 90, 58))]
TEMPEL = [((26, 26, 30), (150, 148, 154)), ((30, 28, 30), (164, 156, 156)), ((22, 24, 30), (136, 140, 152))]
ROSA = [((120, 90, 74), (240, 210, 180)), ((130, 98, 80), (246, 218, 188)), ((112, 86, 72), (230, 198, 170))]
BUNT = [((26, 16, 10), (150, 108, 62)), ((22, 18, 18), (112, 100, 96)), ((24, 14, 14), (124, 78, 62)), ((18, 20, 20), (98, 106, 104)), ((30, 20, 8), (166, 124, 66))]


def quader(saat, toene, moos=0.0, **mehr):
    b = _wand(saat)
    b.mauern(lagen(WAND, b.rng, (21, 27), (34, 62), 0.7), "fels", toene, **mehr)
    return b.moos(menge=moos) if moos else b


def bruchmauer(saat, toene, hoch=(11, 19), breit=(18, 44), moos=0.0, **mehr):
    b = _wand(saat)
    b.mauern(lagen(WAND, b.rng, hoch, breit, 1.0, 3.0, 0.16), "fels", toene, **{"streuung": 0.13, "kontrast": 0.15, "relief": (1.6, 5.0), "risse": 0.05, "rund": 0.8, "fugenbreite": 0.9, **mehr})
    return b.moos(menge=moos) if moos else b


def kopfstein(saat, toene, mass=30, moos=0.0, **mehr):
    b = _boden(saat)
    b.mauern(zellen(BODEN, b.rng, mass), "findling", toene, **{"rund": 4.0, "kontrast": 0.12, "fugenbreite": 1.8, **mehr})
    return b.moos(menge=moos) if moos else b


def plattenboden(saat, toene, mass, vorlage="fels", moos=0.0, **mehr):
    b = _boden(saat)
    b.mauern(platten(BODEN, b.rng, mass), vorlage, toene, **{"rund": 1.2, "fugenbreite": 1.2, "kontrast": 0.12, **mehr})
    return b.moos(menge=moos) if moos else b


def schachbrett(saat, a, c, n=4, **mehr):
    """n Platten je Feld, abwechselnd zwei Steinsorten"""
    b, m = _boden(saat), FELD / n
    for welche, toene in enumerate((a, c)):
        steine = [_eck(i * m, j * m, (i + 1) * m, (j + 1) * m, b.rng, 0, 0) for j in range(2 * n) for i in range(2 * n) if (i + j) % 2 == welche]
        if welche:
            alt, hoehe = b.farbe.copy(), b.hoehe.copy()
        b.mauern(steine, "fels", toene, **{"rund": 0.8, "fugenbreite": 0.8, "streuung": 0.06, "risse": 0.10, **mehr})
        if welche:
            b.farbe[hoehe > 0] = alt[hoehe > 0]
    return b


def achteck(saat, stein, band, mitte):
    """Marmorboden: je Feld ein Achteck mit Rosette, in den Ecken kleine Quadrate"""
    b = _boden(saat)
    b.mauern(platten(BODEN, b.rng, FELD / 2), "fels", stein, rund=1.0, fugenbreite=0.6, streuung=0.03, risse=0.2)
    y, x = (np.mgrid[0:b.h, 0:b.b] + 0.5)
    x, y = (x / b.sx) % FELD - 86, (y / b.sy) % FELD - 86
    fein = 1 + 0.10 * np.tile(foto("fels"), (2, 2))[:b.h, :b.b]
    acht = np.maximum(np.maximum(abs(x), abs(y)), (abs(x) + abs(y)) / 1.4142)
    ecke = np.hypot(86 - abs(x), 86 - abs(y))
    r, w = np.hypot(x, y), np.arctan2(y, x)

    def setzen(maske, farbe, wert=1.0):
        b.farbe[maske] = (np.array(farbe, float) * (fein * wert)[..., None])[maske]
    for a, i, farbe in ((74, 66, band), (30, 27, band)):
        ring = (acht < a) & (acht > i)
        setzen(ring, farbe, 1.12 - 0.3 * (acht - i) / (a - i))
        setzen((abs(acht - a) < 0.7) | (abs(acht - i) < 0.7), (52, 36, 30))
    setzen(acht < 27, mitte)
    blatt = 15 + 7 * np.cos(8 * w)
    setzen((r < blatt) & (acht < 27), band, 1.05 - 0.012 * r)
    setzen(abs(r - blatt) < 0.8, (60, 44, 36))
    setzen(r < 6, mitte, 0.8)
    setzen(ecke < 24, band, 1.0)
    setzen((ecke < 19), mitte)
    setzen((abs(ecke - 24) < 0.7) | (abs(ecke - 19) < 0.7), (52, 36, 30))
    return b


def rosettendecke(saat, toene):
    """Deckenplatte mit gemeißelter Rosette in der Feldmitte"""
    b = _boden(saat)
    b.mauern(zellen(BODEN, b.rng, 24), "findling", toene, rund=3.0, kontrast=0.10, streuung=0.05, fugenbreite=1.0, fuge=(158, 126, 102))
    y, x = (np.mgrid[0:b.h, 0:b.b] + 0.5)
    x, y = (x / b.sx) % FELD - 86, (y / b.sy) % FELD - 86
    r, w = np.hypot(x, y), np.arctan2(y, x)
    h = np.zeros(b.form)
    for a, i in ((68, 63), (46, 42), (24, 21), (11, 8)):
        h += np.clip(1.6 - abs(r - (a + i) / 2) / (a - i) * 2, 0, 1)
    h += np.clip(1.2 - abs(((w * 12 / np.pi) % 2) - 1) * 1.6, 0, 1) * ((r > 46) & (r < 62)) * np.clip(np.sin((r - 46) / 16 * np.pi) * 1.6, 0, 1)
    h += np.clip(1.2 - abs(((w * 6 / np.pi) % 2) - 1) * 1.5, 0, 1) * ((r > 24) & (r < 42)) * np.clip(np.sin((r - 24) / 18 * np.pi) * 1.6, 0, 1)
    h += (r < 7) * np.sqrt(np.clip(1 - (r / 7) ** 2, 0, 1)) * 1.5
    gy, gx = np.gradient(h)
    fein = 0.09 * np.tile(foto("fels"), (2, 2))[:b.h, :b.b]
    wert = np.clip(0.42 + gy * 2.2 + gx * 1.4 + 0.24 * np.clip(h, 0, 1) + fein, 0, 1.05)
    scheibe = r < 70
    b.farbe[scheibe] = (np.array([66, 44, 34.0]) + np.array([172, 150, 132.0]) * wert[..., None])[scheibe]
    b.farbe[abs(r - 70) < 1.0] = (56, 38, 30)
    return b


def _leiste(b, y, hoch, farbe, licht=1.0):
    """Waagerechtes Gesims über die ganze Wand, oben hell, unten Schattenkante"""
    s = slice(round(y * b.sy), round((y + hoch) * b.sy))
    n = s.stop - s.start
    profil = np.interp(np.arange(n) / max(1, n - 1), [0, 0.15, 0.5, 0.85, 1], [0.6, 1.25, 1.0, 0.72, 0.35]) * licht
    b.farbe[s] = np.array(farbe, float) * (profil[:, None] * (1 + 0.07 * np.tile(foto("fels"), (1, 4))[:n, :b.b]))[..., None]
    b.leisten.append((y, y + hoch, 5.0))


def _feld_rahmen(b, x0, y0, x1, y1, farbe):
    """Gerahmte Platte: Rahmen als Fase mit Licht von oben links"""
    for k in range(4):
        d = k * 1.1
        for (a, c, e, f), hell in (((x0 + d, y0 + d, x1 - d, y0 + d + 1.1), 1.2), ((x0 + d, y0 + d, x0 + d + 1.1, y1 - d), 1.05),
                                   ((x0 + d, y1 - d - 1.1, x1 - d, y1 - d), 0.6), ((x1 - d - 1.1, y0 + d, x1 - d, y1 - d), 0.7)):
            b.farbe[b.rechteck(a, c, e, f)] = np.array(farbe, float) * (hell if k < 3 else 0.42)


def _ranken(b, x0, y0, x1, y1, grund, ranke):
    """Band mit gemeißelten Ranken"""
    s = b.rechteck(x0, y0, x1, y1)
    y, x = np.mgrid[0:s[0].stop - s[0].start, 0:s[1].stop - s[1].start].astype(float)
    y, x = y / b.sy, x / b.sx
    m, h = (y1 - y0) / 2, y1 - y0
    lang = (x1 - x0) / max(1, round((x1 - x0) / (h * 2.2)))
    welle = m + np.sin(x / lang * 2 * np.pi) * h * 0.24
    ab = np.abs(y - welle) - 1.0
    for k in range(int((x1 - x0) / lang * 2) + 1):
        mx, oben = (k + 0.5) * lang / 2 + lang / 4 * 0, k % 2
        cy = m + (h * 0.13 if oben else -h * 0.13) * -1
        r, w = np.hypot(x - mx, y - cy), np.arctan2(y - cy, x - mx)
        ab = np.minimum(ab, np.abs(r - h * 0.21 - 1.0 * np.sin(5 * w)) - 0.8)
        ab = np.minimum(ab, r - 1.7)
    hoehe = np.clip(1 - ab / 1.4, 0, 1)
    gy, gx = np.gradient(hoehe)
    wert = np.clip(1 + gy * 0.8 + gx * 0.4, 0.4, 1.6)[..., None]
    b.farbe[s] = (np.array(grund, float) * (1 - hoehe[..., None]) + np.array(ranke, float) * hoehe[..., None]) * wert


def _marmor(b, x0, y0, x1, y1, dunkel, hell, saat):
    s = b.rechteck(x0, y0, x1, y1)
    adern = 1 - np.abs(flecken(b.form, (6, 30), saat, 4) - 0.5) * 9
    wert = 0.42 + 0.5 * (flecken(b.form, (12, 60), saat + 1, 3) - 0.5) + 0.42 * np.clip(adern, 0, 1) ** 2
    b.farbe[s] = (np.array(dunkel, float) + (np.array(hell, float) - np.array(dunkel, float)) * wert[..., None])[s]


def prunkwand(saat, art):
    """Helle Mauer des Palasts: Rubinrot der Vorlage bleibt zartrosa; Sockel aus blauem Marmor bzw. grüne Rankenbänder"""
    b = _wand(saat)
    b.leisten = []
    b.mauern(lagen(WAND, b.rng, (13, 19), (22, 44), 1.0, 2.0, 0.1), "findling", ROSA, fuge=(150, 116, 94), kontrast=0.10, streuung=0.06, relief=(1.2, 2.6), risse=0.04, rund=0.8, fugenbreite=0.8)
    gesims = (226, 196, 170)
    if art == "ranken":
        baender, frei = [(3, 29), (91, 117)], (34, 86)
    else:
        baender, frei = [(88, 116)], (0, 82)
    for y0, y1 in baender:
        for f in range(4):
            x0, x1 = f * FELD, (f + 1) * FELD
            b.farbe[b.rechteck(x0, y0 - 3, x1, y1 + 3)] = (206, 170, 144)
            for a, c in ((x0 + 5, x0 + 84), (x0 + 88, x1 - 5)):
                (_ranken(b, a, y0, c, y1, (66, 88, 72), (150, 168, 134)) if art == "ranken" else _marmor(b, a, y0, c, y1, (22, 36, 76), (150, 174, 214), saat))
                _feld_rahmen(b, a, y0, c, y1, (212, 178, 150))
    for y in ((29.5, 86) if art == "ranken" else (81.5,)):
        _leiste(b, y, 4.5, gesims)
    if art != "ranken":
        _leiste(b, 116, 4, gesims, 0.9)
    b.steine = [(e, h) for e, h in b.steine if e[:, 1].min() >= frei[0] - 1 and e[:, 1].max() <= frei[1] + 1]
    b.steine += [(np.array([(f * FELD, a), ((f + 1) * FELD, a), ((f + 1) * FELD, c), (f * FELD, c)]), t) for a, c, t in b.leisten for f in range(4)]
    return b


def stollen(saat):
    """Fels, abgestützt mit Balken"""
    b = _wand(saat).fels("fels", (18, 17, 18), (150, 142, 138), (3, 12), 5.0)
    maserung = np.asarray(Image.fromarray(foto("balken").astype(np.float32)).resize((204, 204)), float)
    for f in range(4):
        for x in (18.0, 128.0):
            breit = 17.0
            s = b.rechteck(f * FELD + x, 0, f * FELD + x + breit, HOCH)
            n = s[1].stop - s[1].start
            quer = np.interp(np.linspace(0, 1, n), [0, 0.12, 0.4, 0.85, 1], [0.35, 1.15, 1.0, 0.72, 0.3])
            holz = maserung[:, (np.arange(n) + 23 * f + int(x)) % 204]
            b.farbe[s] = (np.array([22, 13, 6.0]) + np.array([138, 96, 50.0]) * np.clip(0.55 + 0.16 * holz, 0, 1)[..., None]) * quer[None, :, None]
            b.hoehe[s] = 1.0
    return b


def geroell(saat):
    b = _wand(saat)
    return b.mauern(zellen(WAND, b.rng, 15, 0.42), "fels", GRAU, rund=2.2, streuung=0.18, kontrast=0.16, relief=(3, 9), fugenbreite=1.4)


def mosaik(saat, toene):
    """Mauer mit Moos in breiten Platten"""
    b = _wand(saat)
    return b.mauern(platten(WAND, b.rng, 20), "fels", toene, rund=1.0, fugenbreite=1.3, kontrast=0.11, streuung=0.07, relief=(1.0, 2.6), risse=0.16)


def spaltplatten(saat):
    """Trockener rissiger Lehmboden"""
    b = _boden(saat)
    return b.mauern(zellen(BODEN, b.rng, 48, 0.42), "erde", [((58, 38, 10), (172, 128, 52)), ((52, 34, 12), (158, 116, 48))], rund=1.6, fugenbreite=1.6, kontrast=0.10, streuung=0.05)


def felsboden(saat, dunkel, hell, vorlage="fels", grob=(9, 9), **mehr):
    return _boden(saat).fels(vorlage, dunkel, hell, grob, **mehr)


def garten(saat):
    """Mauer des Innenhofs: überwachsen, je Feld eine Bogennische mit gemeißelten Blütenzweigen"""
    b = _wand(saat)
    b.mauern(lagen(WAND, b.rng, (13, 19), (22, 44), 1.0, 2.0, 0.1), "findling", OCKER, streuung=0.06, rund=0.8, fugenbreite=0.8, relief=(1.0, 2.0))
    b.moos((52, 86, 34), 0.66, False).moos((92, 128, 50), 0.46, False)
    y, x = np.mgrid[0:b.h, 0:b.b] + 0.5
    x, y = (x / b.sx) % FELD - 86, y / b.sy
    fein = 1 + 0.06 * np.tile(foto("findling"), (1, 4))[:b.h, :b.b]
    bogen = np.where(y < 62, np.hypot(x, (y - 62) * 1.08), np.where(y < 78, abs(x), 999.0))       # Abstand von der Bogenmitte
    zweige = np.full(b.form, 99.0)

    def strich(x0, y0, x1, y1, dick):
        lang = np.hypot(x1 - x0, y1 - y0)
        s = np.clip(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / lang ** 2, 0, 1)
        np.minimum(zweige, np.hypot(x - x0 - s * (x1 - x0), y - y0 - s * (y1 - y0)) - dick, out=zweige)

    def bluete(mx, my, r):
        rr, w = np.hypot(x - mx, y - my), np.arctan2(y - my, x - mx)
        np.minimum(zweige, np.where(rr < 1.3, 1.0, rr - r * (0.72 + 0.28 * np.cos(5 * w))), out=zweige)
    for seite in (-1, 1):
        for fuss, hoch, aus in ((0, 52, 0), (14, 40, 16), (30, 24, 14)):
            if fuss == 0 and seite > 0:
                continue
            ox, oy = seite * fuss, 78.0
            for k in range(6):
                nx, ny = seite * (fuss + aus * ((k + 1) / 6) ** 1.6), 78 - hoch * (k + 1) / 6
                strich(ox, oy, nx, ny, 0.75)
                for z in (-1, 1):
                    strich(nx, ny + 3, nx + z * 6.5, ny - 1.5, 1.2)
                ox, oy = nx, ny
            bluete(ox, oy - 2, 5.2)
    nische = bogen < 58
    hoehe = np.clip(0.5 - zweige, 0, 1)
    gy, gx = np.gradient(hoehe)
    wert = np.clip(0.94 + gy * 0.5 + gx * 0.3 - 0.34 * hoehe, 0.3, 1.15) * fein * np.clip(0.72 + (58 - bogen) / 22, 0.72, 1.0)
    b.farbe[nische] = (np.array([226, 206, 180.0]) * wert[..., None])[nische]
    rand = (bogen >= 58) & (bogen < 64)
    b.farbe[rand] = (np.array([176, 140, 104.0]) * (fein * np.where(x < 0, 1.1, 0.75))[..., None])[rand]
    b.steine = []
    return b


# Material des Originals -> Werkstück; gleiche Werkstücke für mehrere Materialien stehen in GLEICH
WAENDE = {
    "k2wall1": lambda: quader(101, BLAU, 0.30),
    "k4wall1": lambda: quader(102, ROT).tupfen((60, 40, 34), 0.45),
    "k7wall1": lambda: quader(103, OCKER, 0.28),
    "k2wall2": lambda: _wand(104).fels("fels", (16, 17, 18), (152, 150, 146), (3, 13), 8.0),
    "k4wall2": lambda: stollen(105),
    "k4rubble": lambda: geroell(106),
    "k5brook1": lambda: _wand(107).mauerfoto("bruchstein_grau", GRAU, zeile=150).moos(menge=0.42),
    "z0wall2": lambda: _wand(108).mauerfoto("bruchstein_grau", BRAUN, 6.0, 0.2, 70, 0.30).tupfen((112, 82, 40), 0.40),
    "z0wall1": lambda: _wand(109).fels("fels", (14, 20, 19), (136, 150, 140), (3, 12), 9.0).moos((40, 58, 36), 0.42, False),
    "f2w01": lambda: _wand(110).mauerfoto("bruchstein_grau", VIOLETT, 6.0, 0.3, 210, 0.34),
    "f3w01": lambda: _wand(111).mauerfoto("bruchstein", ERDIG, 6.0, kontrast=0.27).tupfen((150, 62, 36), 0.45),
    "ph_wall1": lambda: (lambda b: b.mauern(verband(WAND, b.rng, 17.142857, 34.4), "fels", TEMPEL, rund=1.2, relief=(1.4, 2.6)))(_wand(112)),
    "ph_wall3": lambda: mosaik(113, TEMPEL),
    "ph_wall4": lambda: mosaik(114, TEMPEL),
    "f1w02": lambda: prunkwand(115, "marmor"),
    "f1w05": lambda: prunkwand(116, "ranken"),
    "f1w03": lambda: garten(117),
}
BOEDEN = {
    "k2floor1": lambda: kopfstein(201, BLAU, moos=0.30),
    "k4floor1": lambda: kopfstein(202, ROT),
    "k4floor2": lambda: kopfstein(203, GRAU, moos=0.26),
    "k7floor1": lambda: kopfstein(204, OCKER),
    "z0floor1": lambda: felsboden(205, (14, 20, 19), (122, 136, 126)).moos((40, 58, 36), 0.46, False),
    "z0ceil1": lambda: felsboden(206, (10, 15, 15), (108, 122, 114), grob=(7, 7)),
    "z0floor2": lambda: plattenboden(207, BUNT, FELD / 6, streuung=0.08),
    "z0ceil2": lambda: (lambda b: b.mauern(verband(BODEN, b.rng, 28.6667, 57.3333), "fels", BUNT, rund=1.2, streuung=0.06))(_boden(208)),
    "f2d02": lambda: plattenboden(209, [((8, 5, 24), (72, 62, 142)), ((10, 6, 28), (62, 54, 134))], FELD / 5),
    "f2b02": lambda: plattenboden(210, VIOLETT, FELD / 6, moos=0.0),
    "f3d03": lambda: plattenboden(211, [((18, 14, 10), (112, 92, 66)), ((22, 15, 9), (124, 98, 64))], FELD / 5),
    "f3b02": lambda: plattenboden(212, ERDIG[:3], FELD / 6).tupfen((130, 58, 36), 0.36),
    "ph_ceil1": lambda: schachbrett(213, [((20, 20, 24), (96, 96, 106))], [((32, 30, 32), (140, 136, 138))], 4),
    "ph_ceil2": lambda: (lambda b: b.mauern(verband(BODEN, b.rng, 57.3333, 86), "fels", TEMPEL, rund=1.2, streuung=0.05))(_boden(214)),
    "ph_flor1": lambda: schachbrett(215, [((24, 24, 28), (104, 104, 114))], [((40, 38, 40), (164, 160, 160))], 4),
    "ph_flor2": lambda: schachbrett(216, [((10, 14, 36), (74, 88, 150))], [((48, 46, 48), (190, 184, 180))], 4),
    "f01d02": lambda: (lambda b: b.mauern(zellen(BODEN, b.rng, 24), "findling", ROSA, rund=3.0, kontrast=0.10, streuung=0.05, fugenbreite=1.0, fuge=(158, 126, 102)))(_boden(217)),
    "f01d03": lambda: rosettendecke(218, ROSA),
    "f01b01": lambda: achteck(219, [((36, 58, 104), (150, 180, 220))], (196, 158, 128), (150, 170, 200)),
    "f01b02": lambda: plattenboden(220, [((34, 54, 98), (150, 180, 220)), ((40, 62, 108), (162, 190, 226))], FELD / 2, streuung=0.03),
    "f01b03": lambda: spaltplatten(221),
}
MATERIALIEN = {**WAENDE, **BOEDEN}


# Mittlere Farbe je Material: So hell und satt sollen die Flächen im Dungeonlicht wirken
MITTE = {
    "k2wall1": (24, 41, 65), "k4wall1": (74, 11, 8), "k7wall1": (84, 52, 6), "k2wall2": (61, 57, 52), "k4wall2": (67, 55, 42),
    "k4rubble": (60, 55, 50), "k5brook1": (74, 68, 61), "z0wall2": (63, 45, 27), "z0wall1": (46, 52, 48), "f2w01": (50, 15, 62),
    "f3w01": (62, 44, 27), "ph_wall1": (87, 82, 85), "ph_wall3": (97, 95, 82), "ph_wall4": (104, 98, 99), "f1w02": (166, 150, 135),
    "f1w05": (154, 136, 117), "f1w03": (127, 117, 80), "k2floor1": (28, 51, 81), "k4floor1": (72, 4, 12), "k4floor2": (69, 59, 54),
    "k7floor1": (81, 49, 3), "z0floor1": (43, 50, 44), "z0ceil1": (51, 59, 54), "z0floor2": (57, 43, 33), "z0ceil2": (43, 32, 22),
    "f2d02": (50, 15, 66), "f2b02": (57, 15, 73), "f3d03": (66, 47, 28), "f3b02": (59, 45, 29), "ph_ceil1": (68, 63, 67),
    "ph_ceil2": (86, 80, 81), "ph_flor1": (72, 67, 71), "ph_flor2": (69, 68, 81), "f01d02": (193, 167, 141), "f01d03": (178, 155, 132),
    "f01b01": (120, 118, 120), "f01b02": (81, 107, 139), "f01b03": (110, 73, 16),
}


# Im Spiel gemessen (Fotos von tools/grafikvergleich.py): So viel dunkler muss die Mitte sein, damit die Wand wie das Original wirkt,
# denn dessen Helligkeit steckt zum Teil in tiefschwarzen Fugen
DUNKLER = {
    "k2wall1": 0.80, "k2wall2": 0.74, "k4wall1": 0.68, "k4wall2": 0.68, "k7wall1": 0.80, "z0wall1": 0.68, "z0wall2": 0.76, "f2w01": 0.60,
    "f3w01": 0.65, "ph_wall1": 0.77, "ph_wall3": 0.78, "ph_wall4": 0.80, "f1w02": 0.92, "f1w05": 0.92, "f1w03": 0.85,
    "f01d02": 0.92, "f01d03": 0.94, "f01b01": 0.95, "f01b02": 0.95, "f01b03": 0.95,
}


MOOS = {"ph_wall3": ((32, 66, 0), 0.50, False)}


def machen(name):
    bild = MATERIALIEN[name]()
    bild.farbe *= (np.array(MITTE[name]) * DUNKLER.get(name, 0.86) + 6.0) / (np.clip(bild.farbe, 0, 255).mean((0, 1)) + 6.0)
    if name in MOOS:                                                   # nach dem Angleichen, damit das Grün satt bleibt
        bild.moos(*MOOS[name])
    bild.schreiben(name)
    if name in WAENDE:
        relief_schreiben(name, bild)
    return name


def bogen(ziel, namen):
    W = Image.new("RGB", (1240, sum(214 if n in WAENDE else 0 for n in namen) + 320 * ((sum(n in BOEDEN for n in namen) + 3) // 4)))
    y = 0
    for n in namen:
        if n in WAENDE:
            W.paste(Image.open(ZIEL / f"{n}.png").convert("RGB"), (0, y))
            y += 214
    for i, n in enumerate([n for n in namen if n in BOEDEN]):
        W.paste(Image.open(ZIEL / f"{n}.png").convert("RGB").resize((306, 306)), (i % 4 * 310, y + i // 4 * 320))
    W.save(ziel)


def main():
    argumente = sys.argv[1:]
    ziel = argumente.pop(argumente.index("--bogen") + 1) if "--bogen" in argumente else None
    namen = [a for a in argumente if not a.startswith("--")] or list(MATERIALIEN)
    with ProcessPoolExecutor(8) as p:
        for n in p.map(machen, namen):
            print(n)
    if ziel:
        bogen(ziel, namen)


if __name__ == "__main__":
    main()
