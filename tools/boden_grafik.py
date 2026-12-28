"""Eigene Bodentexturen (Erde, Pflaster, Gras, Moosboden, Lehm, Laub, Wasser) und Säume dazwischen nach godot/assets/eigen/nature/.

Jede Bodentextur reicht über 4 x 4 Felder und ist kachelbar: Fotovorlage (CC0, zwei Felder breit), darüber weiche große Flecken und
gemalte Einzelheiten (Grasbüschel, Kiesel, Halme), damit sich nichts sichtbar wiederholt; am Ende wenige feste Farben.
Die Säume sind Streifen mit ausgefranstem Rand, die am Übergang auf das Nachbarfeld ragen.

    python tools/boden_grafik.py      danach Godot --import
"""
from __future__ import annotations

import numpy as np
from PIL import Image

from haus3d import WURZEL, _hex, einfaerben, helligkeit

VORLAGEN = WURZEL / "tools" / "daten" / "natur_texturen"
ZIEL = WURZEL / "godot" / "assets" / "eigen" / "nature"
FELD = 294               # Texel je Feld (172 Einheiten)
N = 4 * FELD


def foto(name) -> np.ndarray:
    """Vorlage über zwei Felder, auf vier wiederholt"""
    bild = np.asarray(Image.open(VORLAGEN / f"{name}.jpg").convert("RGB").resize((2 * FELD, 2 * FELD), Image.LANCZOS), float)
    return np.tile(bild, (2, 2, 1))


def flecken(teile, saat, stufen=3) -> np.ndarray:
    """Weiches kachelbares Rauschen 0 … 1 mit `teile` Gitterpunkten je Bild"""
    rng = np.random.default_rng(saat)
    summe, gewicht, staerke = np.zeros((N, N)), 0.0, 1.0
    for _ in range(stufen):
        g = rng.random((teile, teile))
        y = np.arange(N) / N * teile
        i, f = y.astype(int), y % 1
        f = f * f * (3 - 2 * f)
        j = (i + 1) % teile
        summe += staerke * ((g[i][:, i] * (1 - f) + g[i][:, j] * f) * (1 - f)[:, None] + (g[j][:, i] * (1 - f) + g[j][:, j] * f) * f[:, None])
        gewicht += staerke
        staerke *= 0.55
        teile *= 2
    return summe / gewicht


def stempel(bild, y, x, maske, farbe):
    """Farbe in die Maske setzen, über den Rand hinaus umlaufend"""
    yy, xx = np.nonzero(maske)
    bild[(yy + int(y)) % bild.shape[0], (xx + int(x)) % bild.shape[1]] = farbe[yy, xx] if farbe.ndim == 3 else farbe


def halm(lang, neigung, dick=1.3):
    """Grashalm: Maske, unten breit, oben spitz"""
    b = int(abs(neigung) + 6)
    yy, xx = np.mgrid[0:lang, 0:2 * b] + 0.5
    t = 1 - yy / lang
    return np.abs(xx - b - neigung * t ** 1.7) < dick * (1 - t) ** 0.6 + 0.25, t


def grasbueschel(bild, y, x, rng, toene, anzahl=9, lang=11):
    for _ in range(anzahl):
        l = int(lang * rng.uniform(0.6, 1.2))
        maske, t = halm(l, rng.normal(0, lang * 0.45))
        ton = np.clip(1 + t * (len(toene) - 2) + rng.normal(0, 0.5), 0, len(toene) - 1).astype(int)
        stempel(bild, y - l + rng.normal(0, 2), x + rng.normal(0, lang * 0.35), maske, toene[ton])


def reduzieren(farbe, farben=24) -> Image.Image:
    """Auf wenige Farben bringen, ohne Rasterung"""
    return Image.fromarray(np.clip(farbe, 0, 255).astype(np.uint8)).quantize(farben, Image.MEDIANCUT, dither=Image.NONE).convert("RGB")


GRUEN = _hex("1c280e 2a3a14 3a4e1a 4c6422 607a2c 78903c 94a652")
WIESE = _hex("1c300c 284410 385a14 4a701c 5e8626 789a34 98ae4a")


def erde() -> np.ndarray:
    rng = np.random.default_rng(3)
    grob, steine = helligkeit(foto("erde")), foto("erde_steine")
    gross, mittel = flecken(5, 1), flecken(17, 2)
    wert = 0.44 + 0.115 * grob + 0.34 * (gross - 0.5) + 0.20 * (mittel - 0.5)
    farbe = einfaerben(wert, (38, 17, 12), (140, 84, 60))
    trocken = np.clip((flecken(7, 5) - 0.52) * 4, 0, 1)[..., None] * 0.35
    farbe = farbe * (1 - trocken) + einfaerben(wert + 0.05, (52, 34, 24), (156, 116, 86)) * trocken
    hell = helligkeit(steine)                             # helle Steinchen der zweiten Vorlage
    farbe[hell > 2.6] = einfaerben(0.35 + 0.06 * hell, (60, 52, 46), (150, 136, 120))[hell > 2.6]
    for _ in range(420):                                  # Kiesel mit Schatten
        r = rng.uniform(1.4, 4.2)
        yy, xx = np.mgrid[-6:7, -6:7]
        ab = np.hypot(xx / r, yy / (r * rng.uniform(0.6, 0.9)))
        y, x = rng.integers(0, N, 2)
        stempel(farbe, y + 1, x + 1, ab < 1.05, np.array([34, 17, 13.0]))
        ton = rng.choice([0, 1, 2], p=[0.5, 0.3, 0.2])
        stein = np.array([(116, 100, 84), (88, 88, 88), (134, 92, 70)][ton], float)
        stempel(farbe, y, x, ab < 1, stein[None, None] * (1.05 - 0.28 * (xx + yy) / r / 1.4)[..., None])
    gruen = flecken(9, 8) * 0.7 + flecken(30, 9) * 0.3    # einzelne Halme dort, wo es grünt
    for _ in range(900):
        y, x = rng.integers(0, N, 2)
        if gruen[y, x] > 0.60:
            grasbueschel(farbe, y, x, rng, GRUEN[:6], int(rng.integers(3, 8)), int(rng.integers(5, 10)))
    return farbe


def pflaster() -> np.ndarray:
    bild = foto("pflaster")
    wert = helligkeit(bild)
    farbton = bild - bild.mean(2, keepdims=True)
    grau = 100 + 30 * wert + 34 * (flecken(5, 11)[...] - 0.5)
    farbe = grau[..., None] * np.array([1.05, 0.98, 0.95]) + farbton * 1.2
    fuge = np.clip((-0.75 - wert) * 1.6, 0, 1)[..., None]  # Fugen: dunkel, stellenweise bemoost
    moos = np.clip((flecken(9, 12) - 0.50) * 5, 0, 1)[..., None]
    farbe = farbe * (1 - fuge) + ((np.array([40, 33, 28]) * (1 - moos) + np.array([58, 66, 32]) * moos) * (1 + 0.12 * wert[..., None])) * fuge
    nass = np.clip((flecken(6, 14) - 0.60) * 5, 0, 1)[..., None] * 0.22
    return farbe * (1 - nass)


def gras() -> np.ndarray:
    rng = np.random.default_rng(6)
    wert = 0.40 + 0.10 * helligkeit(foto("gras")) + 0.40 * (flecken(5, 21) - 0.5) + 0.25 * (flecken(19, 22) - 0.5)
    farbe = einfaerben(wert, (18, 40, 10), (112, 152, 48))
    gelb = np.clip((flecken(7, 23) - 0.55) * 4, 0, 1)[..., None] * 0.38
    farbe = farbe * (1 - gelb) + einfaerben(wert, (48, 46, 18), (160, 150, 76)) * gelb
    dicht = flecken(11, 24)
    for _ in range(5200):
        y, x = rng.integers(0, N, 2)
        if rng.random() < 0.25 + dicht[y, x]:
            grasbueschel(farbe, y, x, rng, WIESE[:6] if gelb[y, x, 0] < 0.2 else WIESE[1:], 3, int(rng.integers(6, 12)))
    for _ in range(150):                                  # Gänseblümchen und Löwenzahn in Gruppen
        y, x = rng.integers(0, N, 2)
        if dicht[y, x] < 0.56:
            continue
        yy, xx = np.mgrid[-3:4, -3:4]
        ab = np.hypot(yy, xx)
        weiss = dicht[(y + 300) % N, x] > 0.5
        stempel(farbe, y, x, ab < 2.3, np.array([206, 200, 176.0]) if weiss else np.array([196, 156, 44.0]))
        stempel(farbe, y, x, ab < 1.1, np.array([200, 160, 50.0]) if weiss else np.array([226, 194, 84.0]))
    return farbe


MOOS = _hex("0e1c0e 142614 1c321a 264022 32502a 446434 5c7a40")


def sumpf() -> np.ndarray:
    """Moosboden mit dunklen nassen Stellen, Grasbüscheln und einzelnen hellen Moospolstern"""
    rng = np.random.default_rng(71)
    wert = 0.36 + 0.09 * helligkeit(foto("gras")) + 0.34 * (flecken(6, 72) - 0.5) + 0.22 * (flecken(21, 73) - 0.5)
    farbe = einfaerben(wert, (10, 24, 14), (86, 116, 56))
    schlamm = np.clip((flecken(8, 74) - 0.56) * 6, 0, 1)[..., None] * 0.8
    farbe = farbe * (1 - schlamm) + einfaerben(wert + 0.05 * helligkeit(foto("erde")), (22, 20, 14), (92, 76, 50)) * schlamm
    lache = flecken(8, 74) + 0.12 * flecken(40, 75)       # Pfützen in der Mitte der Schlammstellen
    farbe[lache > 0.80] = einfaerben(0.3 + 0.5 * (flecken(30, 76) - 0.3), (20, 32, 36), (74, 98, 98))[lache > 0.80]
    farbe[(lache > 0.785) & (lache <= 0.80)] *= 0.55
    for _ in range(4200):
        y, x = rng.integers(0, N, 2)
        if schlamm[y, x, 0] < 0.35:
            grasbueschel(farbe, y, x, rng, MOOS[:6] if rng.random() < 0.8 else MOOS[1:], 3, int(rng.integers(6, 13)))
    return farbe


def lehm() -> np.ndarray:
    """Trockener Lehm, in Schollen gerissen"""
    rng = np.random.default_rng(81)
    wert = 0.46 + 0.08 * helligkeit(foto("erde")) + 0.24 * (flecken(5, 82) - 0.5) + 0.12 * (flecken(23, 83) - 0.5)
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    yy += 26 * (flecken(20, 84) - 0.5) + 12 * (flecken(60, 85) - 0.5)
    xx += 26 * (flecken(20, 86) - 0.5) + 12 * (flecken(60, 87) - 0.5)
    k = 17                                                # Schollen: nächster und zweitnächster Punkt im verschobenen Raster
    punkte = rng.uniform(0.12, 0.88, (k, k, 2))
    ton = rng.uniform(-0.06, 0.06, (k, k))
    zelle = N / k
    iy, ix = np.floor(yy / zelle).astype(int), np.floor(xx / zelle).astype(int)
    d1, d2, nr = np.full((N, N), 1e9), np.full((N, N), 1e9), np.zeros((N, N))
    oben = np.zeros((N, N))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            j, i = iy + dy, ix + dx
            p = punkte[j % k, i % k]
            ay, ax = yy - (j + p[..., 0]) * zelle, xx - (i + p[..., 1]) * zelle
            d = np.hypot(ay, ax)
            naeher = d < d1
            d2 = np.where(naeher, d1, np.minimum(d2, d))
            nr, oben, d1 = np.where(naeher, ton[j % k, i % k], nr), np.where(naeher, -(ay + ax), oben), np.where(naeher, d, d1)
    rand = d2 - d1
    farbe = einfaerben(wert + nr + 0.0016 * oben, (54, 24, 14), (168, 104, 70))
    farbe[(rand > 4.0) & (rand < 8.0) & (oben > 0)] *= 1.12
    farbe[rand < 4.0] = (54, 26, 18)
    farbe[rand < 2.0] = (34, 16, 12)
    gruen = flecken(9, 88)
    for _ in range(700):
        y, x = rng.integers(0, N, 2)
        if gruen[y, x] > 0.60:
            grasbueschel(farbe, y, x, rng, GRUEN[:6], int(rng.integers(3, 8)), int(rng.integers(5, 11)))
    return farbe


def laub() -> np.ndarray:
    """Dunkler Waldboden unter altem Laub"""
    rng = np.random.default_rng(91)
    farbe = einfaerben(0.34 + 0.12 * helligkeit(foto("erde")) + 0.25 * (flecken(6, 92) - 0.5), (26, 13, 9), (108, 62, 40))
    toene = np.array([(74, 36, 20), (88, 46, 24), (102, 58, 28), (64, 30, 22), (112, 72, 34), (52, 28, 16)], float)
    dicht = flecken(9, 93)
    yy, xx = np.mgrid[-11:12, -11:12]
    for _ in range(6500):
        y, x = rng.integers(0, N, 2)
        if rng.random() > 0.35 + dicht[y, x]:
            continue
        w, l = rng.random() * 6.3, rng.uniform(5.0, 9.5)
        u, v = xx * np.cos(w) + yy * np.sin(w), -xx * np.sin(w) + yy * np.cos(w)
        da = np.abs(v + 0.10 * u * u / l) < l * rng.uniform(0.36, 0.6) * np.clip(1 - np.abs(u / l) ** 1.7, 0, 1) * (1 + 0.22 * np.sin(u * 1.9))   # gebogen, Rand gebuchtet
        stempel(farbe, y + 1, x + 1, da, np.array([26, 13, 9.0]))
        t = toene[rng.integers(6)] * rng.uniform(0.8, 1.1)
        stempel(farbe, y, x, da, np.where((np.abs(v) < 0.5)[..., None], t * 0.72, np.where((v < 0)[..., None], t * 1.1, t)))
    return farbe


def wellen() -> Image.Image:
    """Zwei Wellenbilder (rot, grün) für den Wasser-Shader, der sie gegeneinander verschiebt und in feste Blautöne umsetzt"""
    a = 1 - 2 * np.abs(flecken(10, 31, 2) - 0.5)          # Kämme, wo das Rauschen die Mitte kreuzt
    b = 1 - 2 * np.abs(flecken(14, 32, 2) - 0.5)
    c = flecken(4, 33, 2)
    bild = np.dstack([a ** 2, b ** 2, c]) * 255
    return Image.fromarray(np.clip(bild, 0, 255).astype(np.uint8)).resize((N // 2, N // 2), Image.LANCZOS)


SAUM = 56                # Höhe eines Saumstreifens in Texeln (33 Einheiten); oben liegt die Feldkante


def saeume(boeden) -> Image.Image:
    """Je Zeile ein Streifen, vier Felder lang: Gras, Erde, Pflasterkante, Sumpf"""
    rng = np.random.default_rng(41)
    alle = np.zeros((SAUM * 4, N, 4), np.uint8)
    x = np.arange(N)
    def rand(saat, teile):
        return flecken(teile, saat)[0]
    # Gras: Boden mit weichem Rand, davor Büschel
    for zeile, name, tief in ((0, "gras", 10), (1, "erde", 14), (3, "sumpf", 10)):
        grenze = tief + 16 * (rand(50 + zeile, 16) - 0.4) + 8 * (rand(60 + zeile, 60) - 0.5)
        yy = np.arange(SAUM)[:, None]
        da = yy < np.maximum(grenze, 2)[None]
        farbe = np.array(boeden[name][:SAUM], float)
        if name == "erde":
            farbe[(yy > grenze - 3) & da] *= 0.62        # nasse Kante
            for _ in range(160):
                px = int(rng.integers(N))
                r, py = rng.uniform(2, 4.5), max(2, grenze[px] - rng.uniform(0, 5))
                y0, x0 = np.mgrid[-5:6, -5:6]
                m = np.hypot(x0 / r, y0 / (r * 0.75)) < 1
                ton = np.array([(112, 98, 84), (86, 86, 88), (128, 90, 70)][rng.integers(3)], float)
                ys, xs = np.nonzero(m)
                ok = (ys - 5 + py >= 0) & (ys - 5 + py < SAUM)
                farbe[(ys[ok] - 5 + py).astype(int), (xs[ok] - 5 + px) % N] = ton * (1.05 - 0.06 * (y0 + x0)[ys[ok], xs[ok]])[:, None]
                da[(ys[ok] - 5 + py).astype(int), (xs[ok] - 5 + px) % N] = True
        else:
            for _ in range(900):
                px = int(rng.integers(N))
                l = int(rng.integers(7, 15))
                maske, t = halm(l, rng.normal(0, 5))
                maske, t = maske[::-1], t[::-1]           # Halme fallen nach außen
                y0 = max(0, int(grenze[px] - rng.uniform(2, 8)))
                ys, xs = np.nonzero(maske)
                ok = ys + y0 < SAUM
                ton = (MOOS if name == "sumpf" else WIESE)[np.clip(1 + t[ys[ok], xs[ok]] * 4 + rng.normal(0, 0.6), 0, 6).astype(int)]
                farbe[ys[ok] + y0, (xs[ok] + px) % N] = ton
                da[ys[ok] + y0, (xs[ok] + px) % N] = True
        alle[zeile * SAUM:(zeile + 1) * SAUM] = np.dstack([np.clip(farbe, 0, 255), da * 255])
    # Pflasterkante: behauene Randsteine
    y0, px = 2 * SAUM, 0
    grenzen = np.linspace(0, N, 4 * 7 + 1)
    for k in range(4 * 7):
        a, b = int(grenzen[k]), int(grenzen[k + 1])
        h = int(19 + rng.integers(-1, 2))
        yy, xx = np.mgrid[0:h, 0:b - a]
        koernung = rng.normal(0, 5, (h, b - a))
        ton = rng.uniform(-10, 12)
        f = (104 + ton + koernung)[..., None] * np.array([1.05, 0.98, 0.90])
        f[(yy < 2) | (xx < 2)] += 16
        f[(yy > h - 3) | (xx > b - a - 3)] *= 0.62
        f[xx < 1] *= 0.4
        alle[y0:y0 + h, a:b] = np.dstack([np.clip(f, 0, 255), np.full((h, b - a), 255)])
    rgb = reduzieren(alle[..., :3].astype(float), 48)
    return Image.fromarray(np.dstack([np.asarray(rgb), alle[..., 3]]))


def main():
    ZIEL.mkdir(parents=True, exist_ok=True)
    boeden = {"erde": erde(), "pflaster": pflaster(), "gras": gras(), "sumpf": sumpf(), "lehm": lehm(), "laub": laub()}
    for name, farbe in boeden.items():
        reduzieren(farbe, 28).quantize(32).save(ZIEL / f"boden_{name}.png", optimize=True)
        print(name, farbe.mean((0, 1)).round())
    wellen().save(ZIEL / "wellen.png", optimize=True)
    saeume(boeden).save(ZIEL / "saeume.png", optimize=True)


if __name__ == "__main__":
    main()
