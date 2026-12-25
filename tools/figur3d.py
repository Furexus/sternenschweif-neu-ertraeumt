"""Gemeinsamer Teil der eigenen Kampffiguren (tools/erzdaemon_grafik.py, baer_, mammut_, spinnendaemon_, morfu_,
wildschwein_ und amoebe_grafik.py).

Ein kleines Koerpermodell (Kugeln, Kegel, Ellipsoide an einem Skelett) wird je Bild in Pose gebracht, in der Ansicht des
Kampfbretts (Raute 20 x 10, Kamera 30 Grad) gezeichnet und auf wenige Farbstufen begrenzt. So stimmt die Figur aus allen
Blickrichtungen ueberein. Hier stehen Rechnen, Zeichnen, Ablegen (Bilder, <name>.json, Portrait) und die GIF-Vorschau;
Modell, Posen und Farben stehen im Skript der Figur. Koordinaten: x zur linken Hand, y nach vorn, z nach oben.
"""
import argparse
import json
import math
import random
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, label

REPO = Path(__file__).resolve().parent.parent
SS = 4  # Ueberabtastung
FELD = 10 * math.sqrt(2)  # ein Feld in Modelleinheiten (1 Einheit = 1 Pixel quer)
BLICKE = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
SCHRAEG = ["se", "sw", "nw", "ne"]


def ordner_von(name):
    return REPO / "godot/assets/eigen/fight/iso_chars" / name


class Stil:
    """Zeichenflaeche und Materialien. Je Material: Farbstufen (dunkel -> hell), Gewicht beim Verkleinern (Duennes soll
    nicht verschwinden), Glanz, Zugabe zum Ton, `leuchtet` (kein Schatten), `ohne_rand` (kein dunkler Rand), `rau` (Fell)"""

    def __init__(self, breite, hoehe, ox, oy, materialien, falten=1.0):
        self.falten = falten  # wie stark sich Koerperteile gegeneinander absetzen
        self.breite, self.hoehe, self.ox, self.oy = breite, hoehe, ox, oy
        self.rampen = [np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in m["farben"]]) for m in materialien]

        def spalte(name, sonst):
            return np.array([m.get(name, sonst) for m in materialien])
        self.gewicht = spalte("gewicht", 1.0)
        self.glanz = spalte("glanz", 0.10)
        self.zugabe = spalte("zugabe", 0.0)
        self.leuchtet = spalte("leuchtet", False)
        self.ohne_rand = spalte("ohne_rand", False)
        self.rau = {i: m["rau"] for i, m in enumerate(materialien) if m.get("rau")}


# --- Rechnen ----------------------------------------------------------------------------------------------------------

def v(*a):
    return np.array(a, float)


def norm(a):
    return a / (np.linalg.norm(a) + 1e-9)


def drehung(neigen=0.0, drehen=0.0, kippen=0.0):
    """Neigen nach vorn, Drehen nach links (von der Figur aus), Kippen zur linken Seite; Grad"""
    a, b, c = (math.radians(x) for x in (neigen, drehen, kippen))
    rx = np.array([[1, 0, 0], [0, math.cos(a), math.sin(a)], [0, -math.sin(a), math.cos(a)]])
    rz = np.array([[math.cos(b), math.sin(b), 0], [-math.sin(b), math.cos(b), 0], [0, 0, 1]])
    ry = np.array([[math.cos(c), 0, math.sin(c)], [0, 1, 0], [-math.sin(c), 0, math.cos(c)]])
    return rz @ ry @ rx


def gelenk(a, b, l1, l2, hin):
    """Mittelgelenk zwischen a und b (Knie, Ellbogen), gebeugt in Richtung `hin`; liefert Gelenk und erreichtes Ende"""
    d = b - a
    n = np.linalg.norm(d)
    n2 = min(max(n, abs(l1 - l2) + 0.5), l1 + l2 - 0.2)
    u = norm(d)
    x = (l1 * l1 - l2 * l2 + n2 * n2) / (2 * n2)
    h = math.sqrt(max(l1 * l1 - x * x, 0))
    quer = norm(hin - u * np.dot(hin, u))
    return a + u * x + quer * h, a + u * n2


# --- Modell -----------------------------------------------------------------------------------------------------------

class Modell:
    """Sammelt Kugeln (Mitte, Radius) und Ellipsoide (Mitte, Achsenmatrix) mit Material"""

    def __init__(self):
        self.teile = []
        self.fell = {}  # Teilnummer -> Versatz des Fellmusters

    def ell(self, m, achsen, mat, r=None):
        """Ellipsoid: Halbachsen `achsen`, gedreht um die Matrix r"""
        r = np.eye(3) if r is None else r
        self.teile.append((m, r @ np.diag(achsen), mat))

    def kegel(self, a, b, ra, rb, mat):
        n = max(2, int(np.linalg.norm(b - a) / max(0.22 * min(ra, rb), 0.18)) + 1)
        for t in np.linspace(0, 1, min(n, 60)):
            r = ra + (rb - ra) * t
            self.teile.append((a + (b - a) * t, np.eye(3) * r, mat))

    def muskel(self, a, b, ra, rm, rb, mat=0, bauch=0.4):
        m = a + (b - a) * bauch
        self.kegel(a, m, ra, rm, mat)
        self.kegel(m, b, rm, rb, mat)

    def horn(self, p, r0, r1=0.25, mat=2):
        """Bogen (quadratische Bezierkurve) durch drei Stuetzpunkte, spitz zulaufend"""
        p0, p1, p2 = p
        laenge = np.linalg.norm(p1 - p0) + np.linalg.norm(p2 - p1)
        for t in np.linspace(0, 1, int(laenge / 0.45) + 2):
            q = (1 - t) ** 2 * p0 + 2 * t * (1 - t) * p1 + t * t * p2
            self.teile.append((q, np.eye(3) * (r0 + (r1 - r0) * t ** 1.15), mat))


# --- Zeichnen ---------------------------------------------------------------------------------------------------------

def zeichne(modell, blick, stil, versinken=0.0, grau=False):
    """Modell -> (Farben H x W x 3, Deckung H x W); `versinken` schneidet unter dieser Hoehe ab"""
    H, W, OX, OY = stil.hoehe, stil.breite, stil.ox, stil.oy
    w = math.radians(BLICKE.index(blick) * 45)
    links = v(math.cos(w), -math.sin(w), 0)
    vorn = v(-math.sin(w), -math.cos(w), 0)
    welt = np.stack([links, vorn, v(0, 0, 1)], axis=1)  # Modell -> Welt (x rechts, y vom Betrachter weg, z hoch)
    c, s = math.cos(math.radians(30)), 0.5
    kamera = np.array([[1, 0, 0], [0, s, c], [0, -c, s]])  # rechts, oben, zum Betrachter
    A = kamera @ welt
    hh, ww = H * SS, W * SS
    tiefe = np.full((hh, ww), -1e9)
    normale = np.zeros((hh, ww, 3))
    stoff = np.full((hh, ww), -1, int)
    struktur = np.zeros((hh, ww))
    for nummer, (mitte, achsen, mat) in enumerate(modell.teile):
        if mitte[2] < versinken:
            continue
        q = A @ (mitte - v(0, 0, versinken))
        M = A @ achsen
        halb = np.linalg.norm(M, axis=1)
        cx, cy = (OX + q[0]) * SS, (OY - q[1]) * SS
        x0, x1 = max(int(cx - halb[0] * SS) - 1, 0), min(int(cx + halb[0] * SS) + 2, ww)
        y0, y1 = max(int(cy - halb[1] * SS) - 1, 0), min(int(cy + halb[1] * SS) + 2, hh)
        if x0 >= x1 or y0 >= y1:
            continue
        gx = (np.arange(x0, x1) + 0.5 - cx) / SS
        gy = -(np.arange(y0, y1) + 0.5 - cy) / SS
        X, Y = np.meshgrid(gx, gy)
        Q = np.linalg.inv(M @ M.T)  # p^T Q p = 1
        a = Q[2, 2]
        b = 2 * (Q[0, 2] * X + Q[1, 2] * Y)
        e = Q[0, 0] * X * X + 2 * Q[0, 1] * X * Y + Q[1, 1] * Y * Y - 1
        D = b * b - 4 * a * e
        innen = D > 0
        Z = np.where(innen, (-b + np.sqrt(np.maximum(D, 0))) / (2 * a), 0)
        T = np.where(innen, Z + q[2], -1e9)
        teil = tiefe[y0:y1, x0:x1]
        nah = T > teil
        if not nah.any():
            continue
        P = np.stack([X, Y, Z], -1) @ Q
        P /= np.linalg.norm(P, axis=-1, keepdims=True) + 1e-9
        teil[nah] = T[nah]
        normale[y0:y1, x0:x1][nah] = P[nah]
        stoff[y0:y1, x0:x1][nah] = mat
        rau = stil.rau.get(mat, 0.0)
        # Fell: ein Muster, das am Koerperteil haftet (Punkt im Raum des Modells, nicht des Bildes)
        if rau:
            ort = np.stack([X, Y, Z], -1) @ A + np.array(modell.fell.get(nummer, (0, 0, 0)))
            muster = np.sin(ort[..., 0] * 1.9 + 1.3 * np.sin(ort[..., 1] * 0.7)) * np.sin(ort[..., 2] * 1.5 + ort[..., 1] * 0.9)
            muster += 0.6 * np.sin(ort[..., 1] * 2.3 + ort[..., 0] * 0.8 + 2.0 * np.sin(ort[..., 2] * 0.9))
            struktur[y0:y1, x0:x1][nah] = rau * muster[nah]
        else:
            struktur[y0:y1, x0:x1][nah] = 0.0
    voll = stoff >= 0
    if not voll.any():
        return np.zeros((H, W, 3), np.uint8), np.zeros((H, W), bool)

    # Licht von links oben, dazu Verschattung der Falten aus der Tiefe
    licht = norm(v(-0.55, 0.72, 0.55))
    hell = np.clip(normale @ licht, 0, 1)
    glanz = np.clip(normale @ norm(licht + v(0, 0, 1)), 0, 1) ** 22
    falte = np.zeros_like(tiefe)
    t0 = np.where(voll, tiefe, 0)
    for sig, staerke in ((1.3 * SS, 0.30), (3.2 * SS, 0.10)):
        g = gaussian_filter(voll.astype(float), sig) + 1e-6
        mittel = gaussian_filter(t0, sig) / g
        falte += stil.falten * staerke * np.clip(mittel - tiefe, 0, 3.0)
    ton = 0.20 + 0.63 * hell + 0.10 * np.clip(normale[..., 1], 0, 1) - 0.62 * np.clip(falte, 0, 0.8)
    # `stoff` -1 (leer) greift auf den letzten Platz zu; leere Pixel zaehlen spaeter nicht
    ton += stil.glanz[stoff] * glanz
    ton += stil.zugabe[stoff] + struktur
    ton = np.where(stil.leuchtet[stoff], 0.15 + 0.85 * np.clip(normale[..., 2], 0, 1) ** 1.5, ton)

    # Verkleinern: je Pixel das gewichtig haeufigste Material, dessen mittlerer Ton
    def block(a):
        return a.reshape(H, SS, W, SS).sum((1, 3))
    n = len(stil.gewicht)
    zahl = np.stack([block((stoff == i).astype(float)) for i in range(n)], -1)
    summe = np.stack([block(np.where(stoff == i, ton, 0)) for i in range(n)], -1)
    deckung = (zahl * np.maximum(stil.gewicht, 1)).sum(-1) >= 0.46 * SS * SS
    wahl = (zahl * stil.gewicht).argmax(-1)
    ii, jj = np.indices(wahl.shape)
    mittelton = summe[ii, jj, wahl] / np.maximum(zahl[ii, jj, wahl], 1)
    # Rand rechts und unten abdunkeln, damit sich die Figur vom Boden loest
    rand = deckung & ~(np.roll(deckung, -1, 1) & np.roll(deckung, -1, 0))
    mittelton = mittelton - np.where(rand & ~stil.ohne_rand[wahl], 0.12, 0)
    bild = np.zeros((H, W, 3), np.uint8)
    for i, r in enumerate(stil.rampen):
        maske = deckung & (wahl == i)
        stufe = np.clip((mittelton * len(r)).astype(int), 0, len(r) - 1)
        bild[maske] = r[stufe[maske]]
    if grau:
        g = bild @ np.array([0.45, 0.40, 0.15])
        g = np.clip(g * 1.15 + 22, 0, 243)
        bild = np.repeat((np.round(g / 16.2) * 16.2).astype(np.uint8)[..., None], 3, -1)
    return bild, deckung


def blitzband(m, phase, saat, mat, radius=21, hoch=50, unten=8, mitte=3):
    """Zwei gezackte Blitzschlangen quer ueber den Koerper, weisser Kern mit blauem Rand"""
    zufall = random.Random(saat)
    for start in (0.0, math.pi * 0.9):
        punkte = []
        for n in range(9):
            t = n / 8
            w = phase + start + t * 0.75 * 2 * math.pi
            r = radius + zufall.uniform(-3, 3)
            hoehe = unten + hoch * (t if start == 0.0 else 1 - t) + zufall.uniform(-6, 6)
            punkte.append(v(r * math.cos(w), mitte + r * 0.85 * math.sin(w), hoehe))
        for a, b in zip(punkte, punkte[1:]):
            m.kegel(a, b, 1.45, 1.45, mat)


ROT = [np.array(c) for c in ((255, 65, 16), (227, 0, 0), (178, 0, 0), (130, 0, 0), (81, 0, 0))]


def aura(bild, deckung, breite, saat):
    """Roter, flackernder Schein um den Umriss (wie beim Tod und Zaubertreffer des Heshthot)"""
    if breite <= 0:
        return bild, deckung
    rng = np.random.default_rng(saat)
    rausch = gaussian_filter(rng.random(deckung.shape), 1.7)
    rausch = (rausch - rausch.mean()) / rausch.std()
    d = distance_transform_edt(~deckung)
    grenze = breite * (1 + 0.28 * rausch)
    neu = (~deckung) & (d <= grenze)
    stufe = np.clip((d / np.maximum(grenze, 0.1) * len(ROT)).astype(int), 0, len(ROT) - 1)
    bild = bild.copy()
    bild[neu] = np.array(ROT)[stufe[neu]]
    return bild, deckung | neu


def saeubern(bild, deckung):
    """Lose Pixelreste unter vier Pixeln entfernen"""
    marken, zahl = label(deckung, np.ones((3, 3)))
    klein = np.bincount(marken.ravel(), minlength=zahl + 1) < 4
    return bild, deckung & ~klein[marken]


def misch(grund, a, b, t):
    """Pose zwischen a und b (fehlende Werte aus `grund`)"""
    e = {}
    for k in set(a) | set(b):
        x, y = np.array(a.get(k, grund[k]), float), np.array(b.get(k, grund[k]), float)
        e[k] = x + (y - x) * t
        e[k] = float(e[k]) if e[k].ndim == 0 else tuple(e[k])
    return e


# --- Ablegen ----------------------------------------------------------------------------------------------------------

def bilder(angriff, tod, marken_tod, leiche, schuss=0):
    """Alle Bilder als Auftraege (Animation, Blick, Nummer, Bildmarke); `angriff`/`tod`/`schuss`: Bildzahlen, `leiche`: Marke"""
    a = []
    for blick in ("se", "s", "sw", "w", "nw", "n", "ne", "e"):
        a.append(("stand", blick, 0, 0))
    a.append(("corpse", "-", 0, leiche))
    schritt = {"se": 1, "sw": 3, "nw": 5, "ne": 7}
    for anim, zahl in (("step", 3), ("double_step", 6), ("magic_hit", 4), ("attack", angriff), ("parry", 4), ("petrified", 1),
                       ("shoot", schuss)):
        for blick in SCHRAEG:
            for i in range(zahl):
                marke = {"step": [schritt[blick], 25, 0], "double_step": [schritt[blick], 25, 0] * 2,
                         "magic_hit": [0, 19, 0, 0], "attack": [0, 0, 14] + [0] * (angriff - 3), "parry": [0, 13, 0, 0],
                         "shoot": [0, 0, 20] + [0] * max(schuss - 3, 0)}.get(anim, [0])[i]
                a.append((anim, blick, i, marke))
    for i in range(tod):
        a.append(("die", "-", i, marken_tod.get(i, 0)))
    return a


def erzeuge(name, auftraege, male, stil, sprite_id, hinweis, portrait, felder=(2, 2), art="enemy"):
    """Alle Bilder zeichnen (`male`: Auftrag -> Farben, Deckung) und mit <name>.json (Aufbau wie bei den Originalfiguren)
    ablegen; `portrait`: (Farben, Deckung, x, y) des Stehbilds und die linke obere Ecke des 32 x 40 grossen Ausschnitts, None: keins (Helden);
    `art`: enemy oder hero"""
    ZIEL = ordner_von(name)
    ZIEL.mkdir(parents=True, exist_ok=True)
    W, H, OX, OY = stil.breite, stil.hoehe, stil.ox, stil.oy
    with ProcessPoolExecutor(max_workers=6) as p:
        ergebnis = list(p.map(male, auftraege, chunksize=4))
    if ZIEL.exists():
        for ordner in ZIEL.iterdir():
            if ordner.is_dir():
                for png in ordner.glob("*.png"):
                    png.unlink()
    anims = {}
    for (anim, blick, i, marke), (bild, deckung) in zip(auftraege, ergebnis):
        bild, deckung = saeubern(bild, deckung)
        ys, xs = np.where(deckung)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        if x0 == 0 or y0 == 0 or x1 == W or y1 == H:
            print("Achtung: Bild stoesst an den Rand:", anim, blick, i)
        teil = "" if blick == "-" else blick + "_"
        datei = f"{name}_{anim}_{teil}{i + 1:03d}.png"
        (ZIEL / anim).mkdir(parents=True, exist_ok=True)
        rgba = np.dstack([bild, deckung.astype(np.uint8) * 255])[y0:y1, x0:x1]
        rgba[rgba[..., 3] == 0] = 0
        Image.fromarray(rgba, "RGBA").save(ZIEL / anim / datei)
        eintrag = {"file": f"iso_chars/{name}/{anim}/{datei}", "size": [int(x1 - x0), int(y1 - y0)],
                   "top_left": [int(x0 - OX), int(y0 - OY)]}
        if marke:
            eintrag["marker"] = marke
        anims.setdefault(anim, {}).setdefault(blick, {"frames": []})["frames"].append(eintrag)
    daten = {"ace": "", "kind": art, "sprite_id": sprite_id, "footprint": list(felder),
             "_hinweis": hinweis,
             "animations": anims}
    (ZIEL / f"{name}.json").write_text(json.dumps(daten, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    from figuren_bogen import bogen
    print(bogen(name))
    # Portrait des Kampfmenues (32 x 40)
    if portrait is None:
        print(len(auftraege), "Bilder nach", ZIEL.relative_to(REPO))
        return
    bild, deckung, x, y = portrait
    rgba = np.dstack([bild, deckung.astype(np.uint8) * 255])[y:y + 40, x:x + 32]
    Image.fromarray(rgba, "RGBA").save(ZIEL / "portrait.png")
    print(len(auftraege), "Bilder nach", ZIEL.relative_to(REPO))


def vorschau(name, ausgabe, tafel_mass=(176, 172, 118), mass=3):
    """GIF mit allen Animationen in den vier schraegen Blickrichtungen nach screens/<ausgabe>; `tafel_mass`: Breite und Hoehe
    einer Teilansicht und Hoehe des Bezugspunkts darin. Die goldenen Rauten sind die belegten Felder (`footprint`)"""
    ZIEL = ordner_von(name)
    from PIL import ImageFont
    daten = json.loads((ZIEL / f"{name}.json").read_text(encoding="utf-8"))
    anims, felder = daten["animations"], daten["footprint"]
    schrift = ImageFont.truetype(str(REPO / "godot/assets/eigen/fonts/CelticTime_ger.ttf"), 16)
    zw, zh, fuss = tafel_mass
    richtung = {"se": (10, 5), "sw": (-10, 5), "nw": (-10, -5), "ne": (10, -5)}

    def boden():
        im = Image.new("RGBA", (2 * zw, 2 * zh + 20), (24, 20, 16, 255))
        z = ImageDraw.Draw(im)
        for k in range(4):
            mx, my = (k % 2) * zw + zw // 2, (k // 2) * zh + fuss + 20
            versatz = 0 if felder[0] % 2 == 0 else -5  # ungerade: der Bezugspunkt ist eine Feldmitte
            weit = zw // 22 - 1
            for a in range(-7, 8):
                for b in range(-7, 8):
                    if abs(a + (0.5 if versatz == 0 else 0)) + abs(b + (0.5 if versatz == 0 else 0)) > weit:
                        continue
                    x, y = mx + (a - b) * 10, my + (a + b) * 5 + versatz
                    ecken = [(x, y), (x + 10, y + 5), (x, y + 10), (x - 10, y + 5)]
                    if y + 10 <= (k // 2 + 1) * zh + 20:
                        z.polygon(ecken, fill=(92, 78, 54) if (a + b) % 2 else (84, 70, 48), outline=(60, 50, 34))
        return im
    grund = boden()

    def tafel(titel, je_blick):
        """je_blick: Blick -> (Bildeintrag, Feldversatz)"""
        im = grund.copy()
        z = ImageDraw.Draw(im)
        z.fontmode = "1"
        z.text((6, 2), titel, font=schrift, fill=(243, 235, 219))
        for k, blick in enumerate(("nw", "ne", "sw", "se")):
            if blick not in je_blick:
                continue
            f, (fx, fy) = je_blick[blick]
            mx, my = (k % 2) * zw + zw // 2 + fx, (k // 2) * zh + fuss + 20 + fy
            quer, hoch = 10 * felder[0], 5 * felder[0]
            rx, ry = richtung[blick]
            for platz in range(felder[1] if felder[0] != felder[1] else 1):  # Zweifeld-Tiere: das Hinterfeld dazu
                cx, cy = mx - rx * platz, my - ry * platz
                raute = [(cx, cy - hoch), (cx + quer, cy), (cx, cy + hoch), (cx - quer, cy)]
                z.line(raute + raute[:1], fill=(211, 162, 65))
            teil = Image.open(ZIEL.parent.parent / f["file"])
            im.alpha_composite(teil, (mx + f["top_left"][0], my + f["top_left"][1]))
        return im
    filme = []

    def dazu(im, ms):
        filme.append((im, ms))

    def stand(titel, ms):
        dazu(tafel(titel, {b: (anims["stand"][b]["frames"][0], (0, 0)) for b in SCHRAEG}), ms)
    kreis = ["se", "s", "sw", "w", "nw", "n", "ne", "e"]
    for i in range(9):
        dazu(tafel("Stehen, 8 Blickrichtungen", {b: (anims["stand"][kreis[(kreis.index(b) + i) % 8]]["frames"][0], (0, 0))
                                                for b in SCHRAEG}), 260)
    for titel, folge in (("Schritt (1 Feld)", ["step"] * 3), ("Doppelschritt (2 Felder)", ["double_step"] * 2)):
        weg = -1 if folge[0] == "step" else -2
        for anim in folge:
            for i in range(len(anims[anim]["sw"]["frames"])):
                dazu(tafel(titel, {b: (anims[anim][b]["frames"][i],
                                      (round(richtung[b][0] * weg), round(richtung[b][1] * weg))) for b in SCHRAEG}), 130)
            weg += 1 if anim == "step" else 2
    for titel, anim, ms, mal in (("Angriff", "attack", 170, 2), ("Schuss", "shoot", 170, 2), ("Parade", "parry", 170, 2),
                                ("Zaubertreffer", "magic_hit", 130, 3), ("Versteinert", "petrified", 1100, 1)):
        if anim not in anims:
            continue
        stand(titel, 350)
        for _ in range(mal):
            for i in range(len(anims[anim]["sw"]["frames"])):
                dazu(tafel(titel, {b: (anims[anim][b]["frames"][i], (0, 0)) for b in SCHRAEG}), ms)
    stand("Tod", 350)
    for i, f in enumerate(anims["die"]["-"]["frames"]):
        dazu(tafel("Tod (für alle Richtungen gleich)", {b: (f, (0, 0)) for b in SCHRAEG}), 150)
    dazu(tafel("Überrest", {b: (anims["corpse"]["-"]["frames"][0], (0, 0)) for b in SCHRAEG}), 1400)
    gross = [im.convert("RGB").resize((im.width * mass, im.height * mass), 0) for im, _ in filme]
    # eine gemeinsame Palette aus allen vorkommenden Farben (unter 256), damit nichts verfaelscht wird
    farben = sorted({c for im, _ in filme for _, c in im.convert("RGB").getcolors(100000)})
    print(len(farben), "Farben,", len(filme), "Bilder")
    pal = Image.new("P", (1, 1))
    pal.putpalette(sum((list(c) for c in farben[:256]), []))
    p = [im.quantize(palette=pal, dither=0) for im in gross]
    ziel = REPO / "screens" / ausgabe
    p[0].save(ziel, save_all=True, append_images=p[1:], duration=[ms for _, ms in filme], loop=0, optimize=False)
    print(ziel.relative_to(REPO), ziel.stat().st_size // 1024, "KB")


# --- Gemeinsamer Ablauf der Figuren ab dem Mammut -----------------------------------------------------------------------

def diagonalgang(weg, gesamt, heben):
    """Tritte zweier Beinpaare nach `weg` von `gesamt` (1 oder 2) Feldern: je Paar (Ort in Feldern, Hoehe). Wer steht, bleibt
    am Boden stehen, waehrend sich der Rumpf weiterbewegt"""
    def tritt(plan):
        ort = 0.0
        for von, bis, ziel in plan:
            if weg >= bis:
                ort = ziel
            elif weg > von:
                t = (weg - von) / (bis - von)
                return ort + (ziel - ort) * t, heben * math.sin(math.pi * t)
        return ort, 0.0
    if gesamt == 1:
        return tritt([(0, 0.55, 1.0)]), tritt([(0.45, 1.0, 1.0)])
    return tritt([(0, 0.7, 1.2), (1.35, 2.0, 2.0)]), tritt([(0.65, 1.4, 2.0)])


def fellmuster(m, R=None, mitte=None):
    """Fellmuster je Teil versetzen, sonst wiederholt es sich auf jeder Kugel"""
    R = np.eye(3) if R is None else R
    for i, (ort, _, _) in enumerate(m.teile):
        m.fell[i] = R.T @ (ort - (0 if mitte is None else mitte))


def skaliert(m, faktor):
    m.teile = [(mitte * faktor, achsen * faktor, mat) for mitte, achsen, mat in m.teile]
    return m


def gerollt(m, grad, hoehe):
    """Ganze Figur um ihre Laengsachse in `hoehe` auf die rechte Seite rollen (Grad), ohne im Boden zu versinken"""
    r = drehung(0, 0, -grad)
    teile = [(r @ (mitte - v(0, 0, hoehe)), r @ achsen, mat) for mitte, achsen, mat in m.teile]
    tief = min(mitte[2] - np.linalg.norm(achsen[2]) for mitte, achsen, _ in teile)
    m.teile = [(mitte - v(0, 0, tief), achsen, mat) for mitte, achsen, mat in teile]
    return m


class Figur:
    """Beschreibung einer Figur. `koerper(pose)` liefert das Modell; `gang(weg, gesamt)` eine Pose; `angriff`, `parade`,
    `treffer`, `schuss`: Listen von Posen (oder fertigen Modellen); `sterben(i)` das Modell des Todesbilds i"""

    def __init__(self, name, gif, stil, koerper, gang, angriff, parade, treffer, sterben, tod, marken_tod, felder, skript,
                 sprite_id, portrait, blitz, schuss=(), leiche=0, tafel=(176, 172, 118), mass=3):
        self.name, self.gif, self.stil, self.koerper, self.gang = name, gif, stil, koerper, gang
        self.angriff, self.parade, self.treffer, self.schuss = angriff, parade, treffer, schuss
        self.sterben, self.tod, self.marken_tod, self.leiche = sterben, tod, marken_tod, leiche
        self.felder, self.skript, self.sprite_id = felder, skript, sprite_id
        self.portrait, self.blitz, self.tafel, self.mass = portrait, blitz, tafel, mass

    def modell(self, pose):
        return pose() if callable(pose) else self.koerper(pose)

    def male(self, auftrag):
        anim, blick, i, _ = auftrag
        if anim in ("stand", "petrified"):
            return zeichne(self.koerper({}), blick, self.stil, grau=anim == "petrified")
        if anim in ("die", "corpse"):
            return zeichne(self.sterben(self.tod - 1 if anim == "corpse" else i), "sw", self.stil)
        if anim in ("step", "double_step"):
            return zeichne(self.koerper(self.gang((i + 1) / 3, 1 if anim == "step" else 2)), blick, self.stil)
        if anim == "magic_hit":
            m = self.modell(self.treffer[i])
            blitzband(m, i * 1.7, 20 + i, **self.blitz)
            return aura(*zeichne(m, blick, self.stil), [3, 4.5, 4, 3][i], 40 + i)
        return zeichne(self.modell({"attack": self.angriff, "parry": self.parade, "shoot": self.schuss}[anim][i]), blick, self.stil)

    def bild_portrait(self):
        """Pose, Blick, Vergroesserung und linke obere Ecke des Ausschnitts (vom Bezugspunkt aus)"""
        pose, blick, faktor, x, y = self.portrait
        st = self.stil
        alt = st.breite, st.hoehe, st.ox, st.oy
        st.breite, st.hoehe, st.ox, st.oy = 400, 360, 200, 260
        bild, deckung = zeichne(skaliert(self.modell(pose), faktor), blick, st)
        st.breite, st.hoehe, st.ox, st.oy = alt
        return bild, deckung, 200 + x, 260 + y

    def probe(self, datei):
        """Kontaktbogen: acht Blicke, Laufen, Angriff, Schuss, Parade, Tod, Portrait"""
        a = [("stand", b, 0, 0) for b in BLICKE] + [("step", "sw", 1, 0), ("double_step", "se", 3, 0)]
        a += [("attack", "sw" if i % 2 else "se", i, 0) for i in range(len(self.angriff))]
        a += [("shoot", "sw", i, 0) for i in range(len(self.schuss))] + [("parry", "sw", 1, 0), ("magic_hit", "sw", 1, 0)]
        a += [("die", "-", i, 0) for i in range(2, self.tod, 3)] + [("corpse", "-", 0, 0)]
        spalten, z = 6, 2 if self.stil.breite > 190 else 4
        rx, ry = int(self.stil.breite * 0.13), int(self.stil.hoehe * 0.16)  # leeren Rand weglassen
        w, h = (self.stil.breite - 2 * rx) * z, (self.stil.hoehe - 2 * ry) * z
        t = Image.new("RGB", (spalten * w, (len(a) // spalten + 1) * h), (84, 70, 48))
        for i, auftrag in enumerate(a + [None]):
            if auftrag is None:
                f, d, x, y = self.bild_portrait()
                f, d = f[y:y + 40, x:x + 32], d[y:y + 40, x:x + 32]
            else:
                f, d = self.male(auftrag)
            im = Image.fromarray(np.dstack([f, d * 255]).astype(np.uint8), "RGBA")
            im = im.resize((im.width * z, im.height * z), 0)
            ecke = (i % spalten) * w, (i // spalten) * h
            if auftrag is not None:
                im = im.crop((rx * z, ry * z, rx * z + w, ry * z + h))
            if auftrag is not None:
                x, y = ecke[0] + (self.stil.ox - rx) * z, ecke[1] + (self.stil.oy - ry) * z
                q = 10 * self.felder[0] * z
                ImageDraw.Draw(t).line([(x, y - q // 2), (x + q, y), (x, y + q // 2), (x - q, y), (x, y - q // 2)], fill=(211, 162, 65))
            t.paste(im, ecke, im)
        t.save(datei)

    def programm(self, male, doc):
        """Kommandozeile der Figurenskripte; `male`: Funktion auf Modulebene (fuer die Prozesse)"""
        p = argparse.ArgumentParser(description=doc, formatter_class=argparse.RawDescriptionHelpFormatter)
        p.add_argument("--probe", help="nur ein Kontaktbogen einiger Posen (zum Einstellen)")
        p.add_argument("--gif", action="store_true", help="zusaetzlich die Vorschau screens/%s" % self.gif)
        p.add_argument("--nur-gif", action="store_true", help="nur die Vorschau aus den vorhandenen Bildern")
        a = p.parse_args()
        if a.probe:
            return self.probe(a.probe)
        if not a.nur_gif:
            auftraege = bilder(len(self.angriff), self.tod, self.marken_tod, self.leiche, len(self.schuss))
            erzeuge(self.name, auftraege, male, self.stil, self.sprite_id, "Eigene Grafik (tools/%s)" % self.skript,
                    self.bild_portrait(), self.felder)
        if a.gif or a.nur_gif:
            vorschau(self.name, self.gif, self.tafel, self.mass)
