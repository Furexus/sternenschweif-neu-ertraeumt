"""Kampffigur des Erzdaemons (A31): eigene Grafik, kein Originalmaterial.

Zeichnen und Ablegen stehen in tools/figur3d.py, hier Modell, Posen und Farben. Animationen, Bildzahlen, Schrittweite und
Bildmarken entsprechen dem Heshthot (demon_heshthot); die Figur ist fuer 2 x 2 Felder gebaut, ihr Bezugspunkt ist
die Mitte dieser vier Felder.

    python tools/erzdaemon_grafik.py                  alle Bilder und archdemon.json nach godot/assets/eigen/fight/iso_chars/archdemon/
                                                      (danach Godot --import und res://tools/BuildOwnFigures.tscn)
    python tools/erzdaemon_grafik.py --gif            zusaetzlich die Vorschau screens/erzdaemon_animationen.gif
    python tools/erzdaemon_grafik.py --nur-gif        nur die Vorschau aus den vorhandenen Bildern
    python tools/erzdaemon_grafik.py --probe a.png    nur ein Kontaktbogen einiger Posen (zum Einstellen)
"""
import argparse
import functools
import math
import random

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

import figur3d
from figur3d import BLICKE, FELD, Modell, Stil, aura, blitzband, drehung, gelenk, norm, v

NAME = "archdemon"
W, H = 176, 168  # Zeichenflaeche in Pixeln
OX, OY = 88, 124  # Bezugspunkt (Mitte der vier Felder) darin
PORTRAIT = (66, 64)  # linke obere Ecke des Portraits im Stehbild nach Suedwesten

FLEISCH, BAUCH, HORN, AUGE, MAUL, ZAHN, GLUT, BLITZ, KOHLE = range(9)
STIL = Stil(W, H, OX, OY, [
    {"farben": ["180404", "300808", "510000", "710000", "920808", "b21010", "d32818", "e34128", "fb7951"],
     "glanz": 0.38, "zugabe": -0.05},
    {"farben": ["1c1008", "302010", "4d3820", "6d5130", "8a6d41", "a68a59", "c3a671", "dbc392", "f3e3b2"], "zugabe": 0.13},
    {"farben": ["302418", "4d4130", "716151", "928271", "b2a28a", "cbbea6", "e3d7be", "f3ebdb", "ffffff"],
     "gewicht": 1.7, "glanz": 0.22, "zugabe": 0.16, "ohne_rand": True},
    {"farben": ["ffc300", "ffe341", "ffffa2"], "gewicht": 5.0},
    {"farben": ["100000", "300000", "610000"]},
    {"farben": ["b2a28a", "e3d7be", "ffffff"], "gewicht": 2.4},
    {"farben": ["b21000", "f35100", "ff9a10", "ffe341"], "gewicht": 2.2, "leuchtet": True},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
    {"farben": ["080404", "181010", "281c18", "413028", "594138"]},
])
zeichne = functools.partial(figur3d.zeichne, stil=STIL)


# --- Modell -----------------------------------------------------------------------------------------------------------

GRUND = dict(
    wurzel=0.0,  # Weg nach vorn (Schritt)
    becken=(0.0, -1.0, 25.5), neigen=14.0, drehen=0.0, kippen=0.0,
    fuss_l=(9.5, 4.5, 0.0), fuss_r=(-9.5, -3.0, 0.0),
    # Haende im Rumpfraum ueber dem Becken; Ellbogen weisen nach aussen hinten
    hand_l=(22.0, 13.0, 9.0), hand_r=(-20.5, 12.5, 19.0), ell_l=(1.0, -0.7, -0.5), ell_r=(-0.9, -0.4, -0.9),
    kopf_neigen=2.0, kopf_drehen=0.0, maul=0.45, faust=0.0,
)

misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    weg = v(0, p["wurzel"], 0)
    becken = v(*p["becken"]) + weg
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)

    # Rumpf: roter Ruecken und Flanken, heller Rippenpanzer vorn
    m.ell(t(0, -1, 3), (9.0, 6.5, 6.5), FLEISCH, R)
    m.ell(t(0, -1.5, 11), (9.5, 6.8, 8.5), FLEISCH, R)
    m.ell(t(0, -2.5, 20), (13.0, 8.0, 8.4), FLEISCH, R)
    for s in (1, -1):
        m.ell(t(s * 7.5, -5.0, 19), (6.0, 4.6, 8.0), FLEISCH, R)  # Ruecken
        m.ell(t(s * 5.0, -5.6, 9), (3.4, 3.0, 6.5), FLEISCH, R)
        m.ell(t(s * 8.6, -3.5, 26), (6.5, 5.0, 3.8), FLEISCH, R)  # Nacken
        m.ell(t(s * 9.0, 1.0, 12), (2.6, 4.2, 6.4), FLEISCH, R)  # Flanke
        m.ell(t(s * 5.6, 4.4, 20.5), (6.2, 4.0, 4.6), BAUCH, R)  # Brust
        for i, z in enumerate((14.6, 10.9, 7.4)):  # Rippenplatten
            m.ell(t(s * 3.7, 5.2 - 0.25 * i, z), (4.3 - 0.35 * i, 2.7, 1.95), BAUCH, R)
    m.ell(t(0, 5.0, 2.4), (5.6, 3.3, 3.6), BAUCH, R)  # Unterbauch
    m.ell(t(0, 3.0, -2.6), (3.6, 3.0, 3.4), FLEISCH, R)

    # Kopf: tief zwischen den Schultern, Widderhoerner, Kamm
    K = R @ drehung(p["kopf_neigen"] - p["neigen"] * 0.6, p["kopf_drehen"], 0)
    kopf0 = t(0, 6.8, 27.5)

    def k(x, y, z):
        return kopf0 + K @ v(x, y, z) * 1.16

    m.kegel(t(0, 0, 24), k(0, -1, 0), 6.0, 4.6, FLEISCH)
    m.ell(k(0, 0, 1.2), (5.2, 5.4, 5.2), FLEISCH, K)
    m.ell(k(0, 4.4, 0.0), (3.5, 3.9, 2.6), FLEISCH, K)  # Schnauze
    auf = p["maul"]
    m.ell(k(0, 4.1, -2.2 - 0.6 * auf), (2.5, 3.0, 0.7 + 1.4 * auf), MAUL, K)
    m.ell(k(0, 3.6, -3.4 - 2.6 * auf), (2.7, 3.2, 1.3), FLEISCH, K)  # Unterkiefer
    for s in (1, -1):
        m.ell(k(s * 2.3, 3.7, 3.1), (1.9, 1.4, 0.9), FLEISCH, K)  # Brauen
        m.ell(k(s * 2.1, 4.3, 1.9), (0.95, 0.75, 0.62), AUGE, K)
        m.horn([k(s * 1.9, 6.4, -1.2), k(s * 2.0, 6.7, -2.4), k(s * 1.7, 6.7, -3.5 - auf)], 0.65, 0.3, ZAHN)
        m.horn([k(s * 1.7, 5.7, -3.2 - 2.4 * auf), k(s * 2.2, 6.1, -2.4 - 1.6 * auf), k(s * 2.2, 6.0, -0.9 - auf)],
               0.55, 0.25, ZAHN)
        # Widderhorn: vom Scheitel nach hinten aussen, unter dem Ohr nach vorn
        vor = None
        for i in range(15):
            w = math.radians(100 + i * 19)
            q = k(s * (3.7 + i * 0.30), -0.6 + 4.3 * math.cos(w), 1.6 + 4.3 * math.sin(w))
            if vor is not None:
                m.kegel(vor, q, 1.75 - i * 0.095, 1.65 - i * 0.095, HORN)
            vor = q
    for i, (y, z, l) in enumerate(((3.0, 4.6, 4.5), (0.3, 5.6, 6.5), (-2.6, 5.2, 6.0))):  # Kamm
        m.horn([k(0, y, z), k(0, y - 0.6, z + l * 0.6), k(0, y - 2.6, z + l)], 1.3, 0.3, FLEISCH if i else HORN)

    # Stachelkranz auf dem Ruecken
    for s in (1, -1):
        m.horn([t(s * 4.5, -7, 24), t(s * 7.0, -17, 38), t(s * 8.0, -8, 57)], 2.5)
        m.horn([t(s * 9.0, -6, 25), t(s * 19, -15, 34), t(s * 20, -7, 49)], 2.3)
        m.horn([t(s * 11.5, -5, 21), t(s * 26, -13, 24), t(s * 29, -7, 36)], 2.0)
        m.horn([t(s * 9.5, -6, 14), t(s * 21, -15, 12), t(s * 27, -13, 19)], 1.7)
    for z, l in ((17, 7), (10, 6), (4, 5)):
        m.horn([t(0, -7.5, z), t(0, -8 - l * 0.7, z + 0.5), t(0, -8 - l, z + 4)], 1.5)

    # Arme
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * 14.2, -0.5, 22.5)
        hand = t(*p["hand_" + seite])
        hin = R @ norm(v(*p["ell_" + seite]))
        ell, hand = gelenk(schulter, hand, 13.0, 13.5, hin)
        m.ell(schulter + R @ v(s * 0.6, 0, 0.6), (6.4, 6.0, 6.0), FLEISCH, R)
        m.muskel(schulter, ell, 4.4, 5.0, 3.2, bauch=0.45)
        m.ell(schulter + (ell - schulter) * 0.55 - hin * 2.0, (2.9, 2.9, 2.9), FLEISCH)
        m.muskel(ell, hand, 3.3, 4.8, 2.6, bauch=0.32)
        u = norm(hand - ell)
        # Dorne an Schulter, Ellbogen und Unterarm
        m.horn([schulter + R @ v(s * 3, 0, 4), schulter + R @ v(s * 6.5, -1, 8), schulter + R @ v(s * 6.0, 1, 13)], 1.7)
        m.horn([ell + hin * 1.5, ell + hin * 5 - u * 1.5, ell + hin * 7.5 - u * 6], 1.7)
        m.horn([ell + u * 5 + hin * 3, ell + u * 4 + hin * 6, ell + u * 1 + hin * 8.5], 1.1)
        # Hand mit Krallen: Finger aufgefaechert um die Unterarmachse
        quer = norm(np.cross(u, hin))
        hand2 = hand + u * 2.0
        m.ell(hand2, (3.5, 3.5, 3.5), FLEISCH)
        beuge = norm(-hin * 0.8 + u * 0.9)
        for f in (-1.0, -0.33, 0.33, 1.0):
            g0 = hand2 + quer * f * 3.0 + u * 1.4
            g1 = g0 + norm(u + quer * f * 0.7) * 3.6
            g2 = g1 + beuge * 1.6
            m.kegel(g0, g1, 1.45, 1.2, FLEISCH)
            m.horn([g1, g2, g2 + norm(beuge - hin * 0.5) * 3.8], 1.15, 0.3)
        d0 = hand2 - hin * 1.6
        d1 = d0 + norm(-hin + u * 0.6) * 2.6
        m.kegel(d0, d1, 1.3, 1.0, FLEISCH)
        m.horn([d1, d1 + u * 1.6 - hin * 0.6, d1 + u * 3.0], 0.95, 0.25)

    # Beine
    Rb = drehung(0, p["drehen"] * 0.35, 0)
    for s, seite in ((1, "l"), (-1, "r")):
        huefte = becken + Rb @ v(s * 5.6, 0, -1.5)
        fx, fy, fz = p["fuss_" + seite]
        knoechel = v(fx, fy - 1.5, fz + 4.2)
        hin = norm(v(s * 0.55, 1, 0))
        knie, knoechel = gelenk(huefte, knoechel, 12.6, 12.6, hin)
        m.muskel(huefte, knie, 5.6, 6.6, 3.8, bauch=0.35)
        m.ell(huefte + (knie - huefte) * 0.5 + v(s * 2.2, 1.0, 0), (3.2, 3.4, 5.2), FLEISCH)
        m.ell(knie + hin * 0.8, (3.5, 3.5, 3.6), FLEISCH)
        m.muskel(knie, knoechel, 3.6, 4.8, 2.8, bauch=0.35)
        m.horn([knie + hin * 2.5, knie + hin * 5 + v(0, 0, 1), knie + hin * 6 + v(0, 0, 4.5)], 1.4)
        fr = norm(v(s * 0.32, 1, 0))
        ballen = v(knoechel[0], knoechel[1], fz + 2.0) + fr * 4.0
        m.kegel(knoechel - fr * 0.8 - v(0, 0, 1.6), ballen, 2.8, 2.7, FLEISCH)
        lk = v(-fr[1], fr[0], 0)
        for f in (-1, 0, 1):
            z0 = ballen + lk * f * 2.0 + fr * 1.2
            z1 = z0 + norm(fr + lk * f * 0.35) * 2.4 - v(0, 0, 0.6)
            m.kegel(z0, z1, 1.6, 1.3, FLEISCH)
            m.horn([z1, z1 + fr * 1.8 + v(0, 0, 0.3), z1 + fr * 3.4 - v(0, 0, 1.0)], 1.15, 0.35)
    return m


# --- Animationen ------------------------------------------------------------------------------------------------------

def gang(weg, gesamt):
    """Pose nach `weg` Feldern eines Wegs von `gesamt` Feldern: der stehende Fuss bleibt am Boden, der andere holt aus"""
    def fuss(plan):
        ort, hoch = 0.0, 0.0
        for von, bis, ziel in plan:
            if weg >= bis:
                ort = ziel
            elif weg > von:
                t = (weg - von) / (bis - von)
                return ort + (ziel - ort) * t, 5.5 * math.sin(math.pi * t)
        return ort, hoch
    if gesamt == 1:
        r, l = fuss([(0, 0.55, 1.0)]), fuss([(0.45, 1.0, 1.0)])
    else:
        r, l = fuss([(0, 0.7, 1.2), (1.35, 2.0, 2.0)]), fuss([(0.65, 1.4, 2.0)])
    schwung = (r[0] - l[0]) * 14
    lx, ly, _ = GRUND["fuss_l"]
    rx, ry, _ = GRUND["fuss_r"]
    hl, hr = GRUND["hand_l"], GRUND["hand_r"]
    return dict(
        wurzel=weg * FELD, neigen=17.0, drehen=schwung * 0.8, kippen=(l[1] - r[1]) * -0.7,
        becken=(0.0, -1.0, 25.0 + 0.10 * (l[1] + r[1])),
        fuss_l=(lx, ly + l[0] * FELD, l[1]), fuss_r=(rx, ry + r[0] * FELD, r[1]),
        hand_l=(hl[0], hl[1] + schwung * 0.35, hl[2] + schwung * 0.2),
        hand_r=(hr[0], hr[1] - schwung * 0.35, hr[2] - schwung * 0.2), kopf_drehen=-schwung * 0.6)


RECHTS_HOCH = dict(neigen=-2, drehen=-28, kippen=8, becken=(0, -2.5, 26), hand_r=(-21, -1, 43), ell_r=(-1, 0.2, 0.2),
                   hand_l=(19, 15, 13), kopf_drehen=22, kopf_neigen=-10, maul=0.9)
RECHTS_HIEB = dict(neigen=30, drehen=34, kippen=-4, becken=(0, 4, 22.5), hand_r=(-3, 27, 6), ell_r=(-1, 0.1, 0.5),
                   hand_l=(25, -4, 12), ell_l=(0.6, -1, 0.1), kopf_drehen=-26, kopf_neigen=0, maul=1.0,
                   fuss_l=(9.5, 5.5, 0))
LINKS_HOCH = dict(neigen=4, drehen=30, kippen=-8, becken=(0, 1, 25), hand_l=(21, 0, 42), ell_l=(1, 0.2, 0.2),
                  hand_r=(-19, 12, 9), kopf_drehen=-24, kopf_neigen=-6, maul=0.8, fuss_l=(9.5, 5.5, 0))
LINKS_HIEB = dict(neigen=30, drehen=-32, kippen=4, becken=(0, 4, 22.5), hand_l=(3, 27, 6), ell_l=(1, 0.1, 0.5),
                  hand_r=(-25, -4, 12), ell_r=(-0.6, -1, 0.1), kopf_drehen=24, kopf_neigen=0, maul=1.0,
                  fuss_l=(9.5, 5.5, 0))
DECKUNG = dict(neigen=20, becken=(0, -3, 22.5), hand_l=(-3, 18, 27), hand_r=(4, 19, 22), ell_l=(1, 0.2, -0.6),
               ell_r=(-1, 0.2, -0.6), kopf_neigen=22, maul=0.2)
DECKUNG_TIEF = dict(neigen=30, drehen=-20, becken=(0, -5, 19), hand_l=(-5, 17, 28), hand_r=(3, 18, 22),
                    ell_l=(1, 0.4, -0.2), ell_r=(-1, 0.2, -0.6), kopf_neigen=26, kopf_drehen=14, maul=0.2)
ABWEHR = dict(neigen=6, becken=(0, 1, 25.5), hand_l=(25, 17, 24), hand_r=(-25, 17, 26), kopf_neigen=-6, maul=0.9)
BRUELLEN = dict(neigen=-6, becken=(0, -2, 26), hand_l=(27, 6, 34), hand_r=(-27, 6, 35), ell_l=(0.6, -0.4, -1),
                ell_r=(-0.6, -0.4, -1), kopf_neigen=-24, maul=1.1)
KRUMM = dict(neigen=34, becken=(0, -5, 19), hand_l=(13, 14, 13), hand_r=(-13, 14, 12), kopf_neigen=20, maul=0.8)


def hiebspur(m, seite):
    """Glutspuren der Krallen: von oben aussen nach vorn unten"""
    s = 1 if seite == "l" else -1
    for i in (-1, 0, 1):
        a = v(s * (22 + i * 2.5), 14 + i, 62 + i * 3)
        b = v(s * (20 + i * 3), 36 + i * 3, 42 + i * 2)
        c = v(-s * (2 + i), 33 + i * 2.5, 21 - i * 3)
        m.horn([c, b, a], 1.5, 0.2, GLUT)


def rest_modell(m=None, hoch=1.0):
    """Ueberrest: Aschehaufen mit Schaedel, Widderhoernern und Stacheln"""
    m = m or Modell()
    zufall = random.Random(4)
    for i in range(26):
        w, r = zufall.random() * 2 * math.pi, zufall.random() ** 0.6
        m.ell(v(17 * r * math.cos(w), 15 * r * math.sin(w), 0.6), (4.5, 4.5, (1.2 + 4.2 * (1 - r)) * hoch), KOHLE)
    kopf = v(-4, 7, 4.5)
    m.ell(kopf, (4.6, 5.0, 4.0), HORN)
    m.ell(kopf + v(0, 4.4, -1.4), (2.8, 3.2, 2.0), HORN)
    for s in (1, -1):
        m.ell(kopf + v(s * 2.0, 4.2, 0.9), (1.4, 1.2, 1.2), MAUL)
        vor = None
        for i in range(14):
            w = math.radians(100 + i * 20)
            q = kopf + v(s * (4.2 + i * 0.3), 4.6 * math.cos(w) - 0.5, 1.5 + 4.4 * math.sin(w))
            if vor is not None:
                m.kegel(vor, q, 1.6 - i * 0.09, 1.5 - i * 0.09, HORN)
            vor = q
    for a, b, c, r in (((8, -4, 2), (13, -9, 14), (8, -6, 27), 2.1), ((-9, -5, 2), (-18, -9, 10), (-17, -6, 21), 1.9),
                       ((3, -9, 2), (2, -16, 9), (-3, -13, 18), 1.7), ((9, 4, 3), (17, 9, 5), (24, 6, 3), 1.7),
                       ((-10, 2, 2), (-18, 6, 5), (-25, 3, 6), 1.5), ((5, 9, 2), (9, 15, 4), (7, 20, 1), 1.3)):
        m.horn([v(*a), v(*b), v(*c)], r)
    return m


FEUER = np.array([[81, 0, 0], [130, 0, 0], [178, 0, 0], [227, 0, 0], [255, 65, 16], [255, 146, 32], [255, 227, 97]])


def flamme(bild, deckung, hoehe, breite, saat, kugel=0.0):
    """Feuersaeule ueber dem Bezugspunkt; `kugel` blaeht die Spitze zur Feuerwolke auf"""
    rng = np.random.default_rng(saat)
    rausch = gaussian_filter(rng.random((H, W)), (3.2, 1.5))
    rausch = (rausch - rausch.mean()) / rausch.std()
    yy, xx = np.indices((H, W))
    z, x = OY + 5 - yy, xx - OX + 0.5
    t = np.clip(z / hoehe, 0, 1.2)
    halb = breite * np.clip(1 - t, 0, 1) ** 0.8 * (0.75 + 0.5 * np.sin(np.pi * np.clip(t * 1.4, 0, 1))) if kugel == 0 else None
    if kugel:
        stiel = breite * 0.42 * np.clip(1 - 0.5 * t, 0, 1) * (t < 0.8)
        wolke = np.sqrt(np.clip(kugel ** 2 - ((z - hoehe * 0.68) * 1.15) ** 2, 0, None))
        fuss = breite * np.clip(1 - z / 12, 0, 1)
        halb = np.maximum(np.maximum(stiel, wolke), fuss)
    halb = np.where((z < 5 - 6 * np.sqrt(np.clip(1 - (x / breite) ** 2, 0, 1))) | (t >= 1.1), 0, halb)
    staerke = 1 - np.abs(x) / np.maximum(halb * (1 + 0.16 * rausch), 0.01)
    f = (halb > 0.6) & (staerke > 0)
    wert = np.clip(staerke * 0.95 + 0.13 * rausch - 0.18 * t, 0, 0.999)
    bild = bild.copy()
    bild[f] = FEUER[(wert * len(FEUER)).astype(int)][f]
    return bild, deckung | f


def ausbruch(bild, deckung, radius, saat, zerfall):
    """Zerplatzende Feuerwolke: Ring aus Flammenzungen, der mit `zerfall` (0-1) in Glutfetzen zerfaellt"""
    rng = np.random.default_rng(saat)

    def rauschen(sigma):
        a = gaussian_filter(rng.random((H, W)), sigma)
        return (a - a.mean()) / a.std()
    yy, xx = np.indices((H, W))
    dx, dy = xx - OX + 0.5, (yy - (OY - 46)) * 1.08
    ab, w = np.hypot(dx, dy), np.arctan2(dy, dx)
    winkel = sum(a * np.sin(n * w + p) for n, a, p in
                 ((7, 0.5, rng.random() * 6), (12, 0.4, rng.random() * 6), (19, 0.25, rng.random() * 6)))
    aussen = radius * (1 + 0.17 * winkel)
    innen = radius * (0.30 + 0.35 * zerfall)
    lage = (ab - innen) / np.maximum(aussen - innen, 1)
    wert = np.sin(np.pi * np.clip(lage, 0, 1)) ** 0.7
    wert += 0.16 * rauschen(1.5) + 0.12 * winkel - zerfall * (0.95 - 0.50 * rauschen(2.0))
    f = (wert > 0.12) & (lage > 0) & (lage < 1)
    stufe = np.clip(((wert - 0.12) * (6.5 - 1.5 * zerfall)).astype(int), 0, len(FEUER) - 1)
    bild = bild.copy()
    bild[f] = FEUER[stufe[f]]
    return bild, deckung | f


def sterben(i):
    """16 Bilder: roter Schein und Aufbaeumen, Versinken in Asche, Feuersaeule, Wolke, Zerplatzen, Ueberrest"""
    if i <= 9:
        pose = [misch({}, BRUELLEN, 0.6), BRUELLEN, misch(BRUELLEN, KRUMM, 0.15), misch(BRUELLEN, KRUMM, 0.6), KRUMM, KRUMM,
                misch(KRUMM, BRUELLEN, 0.3), misch(KRUMM, BRUELLEN, 0.4), misch(KRUMM, BRUELLEN, 0.4), KRUMM][i]
        tief = [0, 0, 0, 3, 9, 17, 27, 36, 44, 50][i]
        m = koerper(pose)
        if tief:  # die Gestalt sinkt durch die Asche; der Haufen selbst bleibt oben
            haufen = rest_modell(hoch=min(1.0, tief / 30))
            m.teile = [t for t in m.teile if t[0][2] >= tief]
            for mitte, _, _ in m.teile:
                mitte[2] -= tief
            haufen.teile = [t for t in haufen.teile if t[2] == KOHLE] if i < 9 else haufen.teile
            if i >= 5:
                m.teile += haufen.teile
        b, d = zeichne(m, "s")
        return aura(b, d, [2.5, 4, 5.5, 6, 6, 6, 6.5, 6.5, 6, 5][i], 100 + i)
    b, d = zeichne(rest_modell(), "s")
    if i == 10:
        return flamme(b, d, 40, 13, 7)
    if i == 11:
        return flamme(b, d, 78, 17, 8)
    if i == 12:
        return flamme(b, d, 84, 20, 9, kugel=30)
    if i == 13:
        return ausbruch(b, d, 46, 3, 0.12)
    if i == 14:
        return ausbruch(b, d, 54, 5, 0.75)
    return b, d


MARKEN_TOD = {7: 12}


def male(auftrag):
    anim, blick, i, _ = auftrag
    if anim == "stand":
        return zeichne(koerper({}), blick)
    if anim == "petrified":
        return zeichne(koerper({}), blick, grau=True)
    if anim == "corpse":
        return zeichne(rest_modell(), "s")
    if anim == "die":
        return sterben(i)
    if anim == "step":
        return zeichne(koerper(gang((i + 1) / 3, 1)), blick)
    if anim == "double_step":
        return zeichne(koerper(gang((i + 1) / 3, 2)), blick)
    if anim == "parry":
        return zeichne(koerper([misch({}, DECKUNG, 0.35), DECKUNG, DECKUNG_TIEF, ABWEHR][i]), blick)
    if anim == "attack":
        m = koerper([misch({}, RECHTS_HOCH, 0.35), misch({}, RECHTS_HOCH, 0.85), RECHTS_HOCH, RECHTS_HIEB, LINKS_HOCH,
                     LINKS_HIEB][i])
        if i in (3, 5):
            hiebspur(m, "r" if i == 3 else "l")
        return zeichne(m, blick)
    m = koerper([misch({}, BRUELLEN, 0.5), misch({}, KRUMM, 0.6), BRUELLEN, misch({}, KRUMM, 0.4)][i])
    blitzband(m, i * 1.7, 20 + i, BLITZ)
    b, d = zeichne(m, blick)
    return aura(b, d, [4.5, 6, 5, 4][i], 40 + i)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--probe")
    p.add_argument("--gif", action="store_true")
    p.add_argument("--nur-gif", action="store_true")
    a = p.parse_args()
    if a.probe:
        S = Image.new("RGB", (1760, 1000), (70, 60, 45))
        for i, b in enumerate(BLICKE):
            f, d = zeichne(koerper({}), b)
            im = Image.fromarray(np.dstack([f, d * 255]).astype(np.uint8), "RGBA").crop((44, 36, 132, 136))
            im = im.resize((440, 500), 0)
            S.paste(im, ((i % 4) * 440, (i // 4) * 500), im)
        S.save(a.probe)
    else:
        if not a.nur_gif:
            figur3d.erzeuge(NAME, figur3d.bilder(6, 16, MARKEN_TOD, 11), male, STIL, 23,
                            "Eigene Grafik (tools/erzdaemon_grafik.py); Bezugspunkt = Mitte der 2 x 2 Felder",
                            (*zeichne(koerper({}), "sw"), *PORTRAIT))
        if a.gif or a.nur_gif:
            figur3d.vorschau(NAME, "erzdaemon_animationen.gif")
