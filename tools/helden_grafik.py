"""Eigene Kampffiguren der Heldenklassen, kein Originalmaterial. Je Klasse und Geschlecht zwei (m_warrior_2, m_warrior_3 ...).

    python tools/helden_grafik.py [namen ...] [--gif | --nur-gif | --probe | --bogen a.png]     (danach --import und BuildOwnFigures.tscn)

Das Modell steht in figur3d.py, die Kleidung in helden_trachten.py, hier stehen die Posen. Animationen, Bildzahlen, Reihenfolge,
Schrittweiten und Bildmarken sind die der Originalfigur; jede Bewegung ist hier einmal beschrieben und aus allen Blickrichtungen
dieselbe. Die Vorschau (screens/<name>_animationen.gif) zeigt oben die Originalfigur und darunter die neue, sie bleibt lokal.
"""
import argparse
import json
import math
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache, partial
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import binary_dilation

import helden_trachten as ht
from figur3d import BLICKE, FELD, REPO, SCHRAEG, Modell, Stil, drehung, erzeuge, gelenk, norm, ordner_von, skaliert, v, zeichne

HAUT, KETTE, STAHL, ROCK, GOLD, LEDER, FEDER, BART, KLINGE, HOLZ, AUGE, BLUT, FUNKE, GLAS, SEHNE = range(15)
KRIEGER = [
    {"farben": ["714141", "a26151", "d38261", "f3a271", "f3b292"], "zugabe": 0.10, "gewicht": 1.3},
    {"farben": ["303030", "414141", "616161", "828282", "a2a2a2"], "rau": 0.10, "glanz": 0.15},
    {"farben": ["414141", "616161", "828282", "a2a2a2", "d3d3d3", "f3f3f3"], "glanz": 0.45, "zugabe": 0.08},
    {"farben": ["000051", "101082", "2020b2", "3030d3", "6151f3"], "glanz": 0.08, "zugabe": 0.04},
    {"farben": ["b2b230", "e3e341", "f3f382"], "gewicht": 2.0, "ohne_rand": True},
    {"farben": ["301010", "412020", "513020", "613020", "825141"]},
    {"farben": ["820000", "b20000", "e30000", "f34130"], "gewicht": 1.3, "zugabe": 0.12},
    {"farben": ["825120", "b28230", "d3a241", "f3d371"], "gewicht": 1.5, "zugabe": 0.05},
    {"farben": ["d3d3d3", "f3f3f3", "ffffff"], "gewicht": 2.8, "ohne_rand": True},
    {"farben": ["613020", "825141", "a26151", "c37151"], "gewicht": 2.6, "ohne_rand": True},
    {"farben": ["301010"], "gewicht": 2.2, "ohne_rand": True},
    {"farben": ["820000", "a20000", "c30000"], "gewicht": 1.6},
    {"farben": ["0000b2", "3030f3", "8282f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
    {"farben": ["a2a2a2", "d3d3d3", "f3f3f3"], "gewicht": 2.4, "ohne_rand": True},
    {"farben": ["a2a2a2", "d3d3d3"], "gewicht": 1.3, "ohne_rand": True},
]


def gross(fig):
    return 0.96 if fig.startswith("m_") or "dwarf" in fig else 0.94


@lru_cache(None)
def stil(fig):
    if fig == "m_warrior_2":
        return Stil(120, 112, 60, 74, KRIEGER, falten=0.85)
    return Stil(120, 112, 60, 74, ht.materialien(KRIEGER, ht.tracht(fig)), falten=0.85)

# Haende und Waffen im Raum der Figur (x links, y vorn, z hoch), Haende ab der Beckenmitte; `waffe`: Art, `klinge`: Richtung
STAND = dict(wurzel=0.0, becken=(0.0, 0.0, 18.0), neigen=0.0, drehen=0.0, kippen=0.0,
             fuss_l=(2.3, 0.3, 0.0), fuss_r=(-2.3, 0.0, 0.0), knie=0.35,
             hand_l=(6.6, 1.4, -1.6), hand_r=(-6.6, 1.4, -1.6), ell_l=(1.0, -0.7, 0.0), ell_r=(-1.0, -0.7, 0.0),
             kopf_neigen=0.0, kopf_drehen=0.0, klinge=(0.0, 1.0, 0.0), zug=0.0, wunde=0.0)


def waffe_zeichnen(m, art, hand, richtung, p, links):
    u = norm(v(*richtung))
    if art == "sword":
        quer = norm(np.cross(u, v(0.2, 0.3, 1)))
        m.kegel(hand - u * 1.8, hand + u * 0.9, 0.55, 0.55, LEDER)
        m.kegel(hand + u * 1.1 - quer * 1.7, hand + u * 1.1 + quer * 1.7, 0.5, 0.5, GOLD)
        m.kegel(hand + u * 1.5, hand + u * 12.5, 0.48, 0.34, KLINGE)
    elif art == "dagger":
        m.kegel(hand - u * 1.2, hand + u * 0.8, 0.5, 0.5, LEDER)
        m.kegel(hand + u * 1.0, hand + u * 5.0, 0.5, 0.36, KLINGE)
    elif art == "blunt":
        m.kegel(hand - u * 1.6, hand + u * 5.0, 0.6, 0.75, HOLZ)
        m.kegel(hand + u * 5.0, hand + u * 11.5, 0.85, 1.25, HOLZ)
    elif art == "spear":
        m.kegel(hand - u * 10, hand + u * 9, 0.5, 0.5, HOLZ)
        m.horn([hand + u * 9, hand + u * 11, hand + u * 13], 0.75, 0.3, GLAS)
    elif art in ("bow", "bow_arrow"):
        # Bogen in der linken Hand: `klinge` zeigt laengs des Bogens nach oben, die Sehne liegt zum Schuetzen hin
        vorn = norm(v(*p.get("bogen_vorn", (0, 1, 0))))
        oben, unten = links + u * 9.5 - vorn * 3.6, links - u * 9.5 - vorn * 3.6
        for ende, s in ((oben, 1), (unten, -1)):
            m.horn([links, links + u * s * 6.0 + vorn * 0.6, ende], 0.62, 0.42, HOLZ)
        griff = hand if p["zug"] else (oben + unten) / 2
        m.kegel(oben, griff, 0.24, 0.24, SEHNE)
        m.kegel(unten, griff, 0.24, 0.24, SEHNE)
        if art == "bow_arrow":
            a = norm(links - hand)
            m.kegel(hand, hand + a * 15, 0.3, 0.38, HOLZ)
            m.kegel(hand + a * 15, hand + a * 16.2, 0.5, 0.35, KLINGE)
    elif art == "staff":
        ht.stab(m, hand, u, 9.0)
    elif art == "flask":
        m.ell(hand + v(0, 0.4, 1.4), (1.2, 1.2, 1.3), GLAS)
        m.kegel(hand + v(0, 0.4, 2.2), hand + v(0, 0.4, 3.8), 0.6, 0.6, GLAS)
    elif art == "arrow":
        m.kegel(hand - u * 7, hand + u * 5, 0.38, 0.38, HOLZ)
    elif art.startswith("spark"):
        g = {"1": 0.8, "2": 1.1, "3": 1.6}[art[-1]]
        ort = hand + v(0, 1.0, 1.8 + g)
        m.ell(ort, (g, g, g), FUNKE)
        if g > 1.5:
            for d in ((3.6, 0, -0.6), (-3.6, 0, -0.6), (0, 0, 4.0), (0, 3.6, -0.6)):
                m.horn([ort, ort + v(*d) * 0.6, ort + v(*d)], 0.8, 0.4, FUNKE)


def krieger(pose, waffe=""):
    p = dict(STAND)
    p.update(pose)
    m = Modell()
    boden = v(0, p["wurzel"], 0)
    becken = v(*p["becken"]) + boden
    R = drehung(p["neigen"], p["drehen"], p["kippen"])
    U = drehung(p["neigen"] * 0.35, p["drehen"] * 0.45, 0)

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    # Rumpf: Kettenhemd, darueber der Waffenrock
    m.ell(t(0, 0, 0.2), (3.1, 2.2, 2.4), ROCK, R)
    m.ell(t(0, 0, 4.2), (3.0, 2.1, 3.6), ROCK, R)
    m.ell(t(0, 0.1, 8.4), (3.9, 2.5, 3.1), ROCK, R)
    m.ell(t(0, 0, 11.2), (2.6, 1.9, 1.3), KETTE, R)
    # Guertel mit Schnalle, Wappen auf der Brust
    for i in range(16):
        a = 2 * math.pi * i / 16
        m.ell(t(3.15 * math.sin(a), 2.3 * math.cos(a), 1.5), (0.75, 0.75, 0.65), LEDER, R)
    m.ell(t(0, 2.8, 1.5), (1.0, 0.5, 0.8), GOLD, R)
    m.ell(t(0, 2.5, 8.6), (1.25, 0.55, 1.6), GOLD, R)
    # Schoss des Waffenrocks, vorn und hinten geschlitzt, faellt senkrecht und folgt den Schenkeln
    huefte, knie, fuesse = {}, {}, {}
    for s, seite in ((1, "l"), (-1, "r")):
        huefte[s] = becken + U @ v(s * 1.7, 0, -1.0)
        fx, fy, fz = p["fuss_" + seite]
        knie[s], fuesse[s] = gelenk(huefte[s], boden + v(fx, fy - 0.6, fz + 1.7), 8.0, 8.0, norm(v(s * p["knie"], 1, 0)))
    for i in range(18):
        a = 2 * math.pi * i / 18
        s = 1 if math.sin(a) >= 0 else -1
        if abs(math.sin(a)) < 0.12:
            continue
        zug = (knie[s] - huefte[s]) * 0.46
        o = becken + U @ v(2.9 * math.sin(a), 2.1 * math.cos(a), 0)
        u = o + zug + U @ v(1.0 * math.sin(a), 0.8 * math.cos(a), -0.6)
        m.kegel(o, u, 0.95, 0.8, ROCK)
        m.ell(u + norm(zug) * 0.4, (0.75, 0.75, 0.6), GOLD if i % 3 == 0 else ROCK)
    # Beine: Kettenbeinlinge und Stiefel
    for s in (1, -1):
        m.kegel(huefte[s], knie[s], 1.75, 1.35, KETTE)
        m.ell(knie[s] + v(0, 0.4, 0), (1.45, 1.45, 1.3), STAHL)
        m.kegel(knie[s] + (fuesse[s] - knie[s]) * 0.25, fuesse[s], 1.5, 1.2, LEDER)
        spitze = v(*p["spitze"]) if "spitze" in p else v(s * 0.4, 2.3, -0.55)
        m.kegel(fuesse[s] + v(0, -0.4, -0.5), fuesse[s] + spitze, 1.2, 1.1, LEDER)
    # Kopf: Nasalhelm mit Federbusch, blonder Bart
    K = R @ drehung(p["kopf_neigen"] - p["neigen"] * 0.7, p["kopf_drehen"], 0)
    kopf = t(0, 0.5, 14.4)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 0, 11), k(0, -0.2, -1), 1.5, 1.5, KETTE)
    m.ell(k(0, 0.3, 0), (1.95, 2.2, 2.4), HAUT, K)
    m.ell(k(0, 1.0, -1.7), (1.75, 1.65, 1.5), BART, K)
    m.ell(k(0, -0.9, -0.6), (2.15, 1.7, 2.6), KETTE, K)  # Kettenhaube im Nacken
    m.ell(k(0, 0, 1.7), (2.35, 2.55, 2.3), STAHL, K)
    m.kegel(k(0, 0, 3.0), k(0, 0, 4.2), 1.4, 0.8, STAHL)
    m.kegel(k(0, 2.5, 1.3), k(0, 2.6, -0.2), 0.45, 0.4, STAHL)
    for s in (1, -1):
        m.ell(k(s * 0.95, 2.25, 0.05), (0.5, 0.5, 0.42), AUGE, K)
    m.horn([k(0, 0.8, 4.3), k(0, -1.2, 6.4), k(0, -3.8, 4.0)], 0.9, 0.75, FEDER)
    m.horn([k(0, -2.4, 4.8), k(0, -4.6, 4.0), k(0, -4.3, 0.8)], 0.85, 0.5, FEDER)
    # Arme: Kettenaermel, Schulterstuecke, Lederhandschuhe
    haende = {}
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * 4.1, 0, 9.9)
        ell, hand = gelenk(schulter, becken + v(*p["hand_" + seite]), 6.0, 6.2, norm(v(*p["ell_" + seite])))
        haende[s] = hand
        m.kegel(schulter, ell, 1.45, 1.2, KETTE)
        m.kegel(ell, ell + (hand - ell) * 0.65, 1.2, 1.05, KETTE)
        m.kegel(ell + (hand - ell) * 0.55, hand - norm(hand - ell) * 0.9, 1.25, 1.1, LEDER)
        m.ell(hand, (1.15, 1.15, 1.15), HAUT)
        m.ell(schulter + R @ v(s * 0.3, 0, 0.6), (1.9, 1.95, 1.5), STAHL, R)
    if waffe:
        waffe_zeichnen(m, waffe, haende[-1], p["klinge"], p, haende[1])
    if p["wunde"]:
        w = p["wunde"]
        for x, z, r in ((0.8, 4.5, 0.9), (1.6, 2.8, 0.8), (1.4, -0.5, 0.8), (1.7, -3.0, 0.7), (1.8, -6.0, 0.7)):
            if 5 - z <= w * 11:
                m.ell(t(x, 2.5, z), (r, 0.7, r + 0.3), BLUT, R)
    return skaliert(m, gross("m_warrior_2"))


def funke(m, ort, g, mat, strahlen=False):
    m.ell(ort, (g, g, g), mat)
    if strahlen:
        for d in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0, 1, 0), (0, -1, 0), (0.6, 0, 0.6), (-0.6, 0, 0.6)):
            m.horn([ort, ort + v(*d) * g * 1.4, ort + v(*d) * g * 2.6], g * 0.45, 0.35, mat)


def zauber(m, art, hand, links):
    """Lichter der Zaubergesten: `art` = (Name, Bild)"""
    name, i = art
    if name == "stern":  # ueber dem Kopf
        funke(m, hand + v(0, 0, 3.0), 1.0 if i == 0 else 2.2, ht.STERN, i > 0)
    elif name == "sammeln":  # blaues Licht kreist um den Arm und ballt sich in der Hand
        for k in range(9):
            a = k * 0.45 + i * 1.7
            z = -7.0 + 0.8 * k + 1.5 * i
            m.ell(hand + v(2.0 * math.cos(a), 2.0 * math.sin(a), min(z, 2.5)), (0.65, 0.65, 0.65), ht.ZAUBER)
    elif name == "ball":
        funke(m, hand + v(0, 0.6, 1.8), 1.7 + 0.4 * i, ht.ZAUBER, True)
    elif name == "strahl":
        lang = 7.0 + 5.0 * i
        m.horn([hand + v(0, 1, 0), hand + v(0, 1 + lang * 0.5, 0.4), hand + v(0, 1 + lang, 0.6)], 1.3, 0.45, ht.ZAUBER)
        for k in range(4):
            m.ell(hand + v((-1) ** k * 1.5, 2.0 + 2.4 * k, 0.8 * (-1) ** (k // 2)), (0.55, 0.55, 0.55), ht.ZAUBER)
    elif name == "bogen":  # Sterne wandern von Hand zu Hand
        orte = {0: (0.08, 0.92), 1: (0.38, 0.62), 2: (0.05, 0.35, 0.65, 0.95), 3: (0.05, 0.28, 0.5, 0.72, 0.95), 4: (0.02, 0.2, 0.4, 0.6, 0.8, 0.98)}[i]
        for q in orte:
            funke(m, hand + (links - hand) * q + v(0, 0, 2.2 + 5.0 * math.sin(math.pi * q)), 0.6 + 0.16 * i, ht.STERN, True)


def person(fig, pose, waffe="", licht=None):
    """Eine Figur in einer Pose, dazu Waffe und Licht der Zaubergesten"""
    if fig == "m_warrior_2":
        return krieger(pose, waffe)
    p = dict(STAND)
    p.update(pose)
    m, haende = ht.held(p, ht.tracht(fig), waffe, waffe_zeichnen)
    if licht:
        zauber(m, licht, haende[-1], haende[1])
    return skaliert(m, gross(fig))


# --- Posen ------------------------------------------------------------------------------------------------------------

def aus(grund, **a):
    return dict(grund, **a)


WACHT = aus(STAND, becken=(0, 0, 17.0), fuss_l=(4.2, -1.0, 0), fuss_r=(-4.2, 1.6, 0), knie=0.5, drehen=12,
            hand_l=(7.4, 1.5, 2.0), hand_r=(-6.2, 5.0, 2.5), ell_l=(1, -0.8, 0), ell_r=(-1, -0.6, -0.2))
AUSFALL = aus(WACHT, becken=(-0.5, 2.0, 16.0), fuss_r=(-3.4, 6.5, 0), fuss_l=(3.6, -4.0, 0.3))

HIEB = [aus(WACHT, neigen=6, hand_r=(-5.6, 5.0, 0.5), klinge=(0.35, 0.55, -0.75)),
        aus(AUSFALL, neigen=12, drehen=34, hand_r=(0.5, 18.0, 10.0), klinge=(0.1, 1, 0.25), hand_l=(6.5, -2.5, 1.5)),
        aus(WACHT, neigen=-4, drehen=-34, hand_r=(-10.5, -1.5, 6.0), klinge=(-0.35, 0.3, -0.7), hand_l=(6.0, 4.5, 4.0)),
        aus(WACHT, neigen=-6, drehen=-16, hand_r=(-6.0, 0.5, 21.0), ell_r=(-1, 0, 0.3), klinge=(0.25, -0.8, 0.45), hand_l=(8.5, 3.5, 5.0), becken=(0, -0.5, 17.6)),
        aus(AUSFALL, neigen=20, drehen=26, hand_r=(0.0, 17.0, 3.0), klinge=(0.1, 1, -0.15), hand_l=(7.5, -2.0, 4.5))]
FAUST = [aus(WACHT, hand_r=(-5.0, 5.0, 7.5), hand_l=(5.6, 4.5, 5.5)),
         aus(AUSFALL, neigen=12, drehen=34, hand_r=(1.0, 19.0, 11.5), hand_l=(5.6, 1.0, 4.5)),
         aus(WACHT, neigen=2, hand_r=(-4.5, 6.0, 12.0), ell_r=(-1, -0.3, -0.5), hand_l=(6.5, 1.0, 1.5)),
         aus(WACHT, neigen=6, drehen=-24, hand_r=(-6.5, 1.5, 5.5), hand_l=(3.5, 6.5, 8.0)),
         aus(AUSFALL, neigen=28, drehen=22, hand_r=(0.5, 16.0, 2.5), hand_l=(6.5, -1.5, 3.5), kopf_neigen=-4)]
ABWEHR = [aus(WACHT, hand_r=(-6.0, 6.0, 3.5), klinge=(-0.15, 0.65, 0.75)),
          aus(STAND, becken=(0, -1.0, 17.6), drehen=20, neigen=-4, fuss_r=(-2.0, 1.5, 0), hand_r=(-4.0, 7.0, 6.0), klinge=(0.1, 0.55, 0.85), hand_l=(6.4, -0.5, 0.5)),
          aus(WACHT, becken=(0, -1.5, 15.4), fuss_l=(6.4, -3.0, 0), fuss_r=(-5.0, 1.0, 0), neigen=-2, hand_r=(-6.0, 6.0, 9.5), klinge=(1, 0.25, 0.12), hand_l=(8.0, 3.0, 5.0)),
          aus(WACHT, becken=(0, -3.5, 13.2), fuss_l=(3.5, -6.5, 0), fuss_r=(-4.0, 4.5, 0), neigen=-16, drehen=-6, hand_r=(-3.5, 8.0, 15.0), ell_r=(-1, 0, 0.5), klinge=(0.75, -0.1, -0.65), hand_l=(7.5, 0, -1.0))]
SCHILD = [aus(WACHT, hand_r=(-5.6, 5.0, 5.5), hand_l=(6.6, 3.0, 3.0)),
          aus(STAND, becken=(0, -1.0, 17.6), drehen=16, neigen=-4, fuss_r=(-2.0, 1.5, 0), hand_r=(-4.5, 6.0, 6.5), hand_l=(6.4, -0.5, 0.5)),
          aus(WACHT, becken=(0, -4.5, 13.4), fuss_l=(3.5, -6.5, 0), fuss_r=(-4.0, 4.0, 0), neigen=-22, hand_r=(-4.0, 6.5, 8.0), hand_l=(5.0, 5.0, 3.0), kopf_neigen=4),
          aus(WACHT, becken=(0, -1.5, 15.4), fuss_l=(6.4, -3.0, 0), fuss_r=(-5.0, 1.0, 0), hand_r=(-8.0, 3.5, 5.5), hand_l=(8.0, 3.5, 5.5))]
SEITLICH = aus(STAND, drehen=-62, kopf_drehen=60, becken=(0, 0, 17.4), fuss_l=(1.6, 3.8, 0), fuss_r=(-2.0, -3.4, 0), hand_l=(1.5, 13.0, 10.5), ell_l=(1, 0, -0.6))
SCHUSS = [(aus(WACHT, hand_r=(-3.5, -2.5, 15.0), ell_r=(-1, 0.2, 0.6), hand_l=(7.0, 4.5, 1.0), klinge=(0.15, 0.5, 0.85), bogen_vorn=(0.1, 0.9, -0.5)), "bow"),
          (aus(SEITLICH, hand_r=(-0.4, 7.5, 10.5), zug=1.0, klinge=(0, 0.05, 1), ell_r=(-1, -0.5, 0)), "bow_arrow"),
          (aus(SEITLICH, hand_r=(-1.6, 1.0, 12.0), zug=1.0, klinge=(0, 0.05, 1), ell_r=(-1, -1, 0.2)), "bow_arrow"),
          (aus(SEITLICH, hand_r=(-2.6, -0.5, 12.0), klinge=(0, 0.05, 1), ell_r=(-1, -1, 0.2)), "bow")]
HOLT = aus(WACHT, neigen=-7, drehen=-28, hand_r=(-5.5, -2.0, 20.5), ell_r=(-1, -0.2, 0.3), klinge=(0.1, -0.7, 0.6), hand_l=(4.5, 7.0, 5.0),
           becken=(0, -0.8, 17.2), fuss_l=(3.8, 3.5, 0), fuss_r=(-3.8, -4.0, 0))
GEWORFEN = aus(AUSFALL, neigen=22, drehen=32, hand_r=(1.0, 18.0, 6.0), hand_l=(7.0, -2.0, 4.0))
NACH = aus(WACHT, neigen=12, drehen=18, hand_r=(-4.5, 7.0, 0.5), hand_l=(7.0, 0.5, 2.0))
WURF = [(HOLT, "dagger"), (GEWORFEN, ""), (NACH, "")]
SPEER = [(aus(HOLT, hand_r=(-6.0, -0.5, 17.0), klinge=(0, 1, 0.12)), "spear"), (GEWORFEN, ""), (NACH, ""), (WACHT, "")]
REICHT = aus(STAND, hand_r=(-3.5, 11.5, 8.0), ell_r=(-1, -0.4, -0.6))
TRINKT = aus(STAND, hand_r=(-1.4, 4.2, 12.6), ell_r=(-1, 0.2, -0.3), kopf_neigen=-18, neigen=-4)
GEGENSTAND = [(REICHT, "flask"), (TRINKT, "flask"), (REICHT, "flask")]
GEBEN = [(REICHT, w) for w in ("", "spark1", "spark2", "spark3", "spark2", "")]
GETROFFEN = [aus(WACHT, neigen=-8, hand_l=(8.0, 3.0, 7.0), hand_r=(-8.0, 3.0, 7.0), kopf_neigen=-8),
             aus(WACHT, becken=(0, -2.0, 15.6), neigen=16, hand_l=(5.0, 6.0, 3.0), hand_r=(-5.0, 6.0, 3.0), kopf_neigen=22, fuss_l=(4.2, -4.0, 0), fuss_r=(-4.0, 2.5, 0))]
BOGEN = aus(STAND, hand_l=(6.6, 3.0, 0.0), klinge=(0.05, 0.75, 0.55), bogen_vorn=(0, 0.55, -0.75))
SPIESS = aus(STAND, hand_r=(-6.6, 2.0, -0.6), klinge=(0, 1, 0.12))

STERBEN = [aus(WACHT, neigen=14, drehen=-8, hand_l=(1.5, 4.5, 5.0), hand_r=(-7.0, 2.0, 3.0), kopf_neigen=20, wunde=0.6),
           aus(WACHT, becken=(0, -1.0, 9.6), neigen=22, hand_l=(1.0, 5.0, 4.0), hand_r=(-6.0, 6.0, -4.0), kopf_neigen=30, wunde=1.0,
               fuss_r=(-3.6, 5.0, 0), fuss_l=(3.0, -9.0, 0.4))]

# Zaubergesten: Stern ueber dem Kopf und Ausfallschritt; blaues Licht sammeln und schleudern; Hexen: Sternenbogen
HOCHOBEN = aus(STAND, hand_r=(-3.0, 2.5, 23.5), ell_r=(-1, 0, 0.2), hand_l=(5.5, 5.0, 3.0), neigen=-3, kopf_neigen=-10, fuss_l=(2.2, -3.0, 0.6))
ZEIGT = aus(AUSFALL, neigen=14, drehen=24, hand_r=(-1.0, 17.0, 6.5), hand_l=(7.5, -2.0, 4.5))
CAST = [(HOCHOBEN, "", ("stern", 0)), (HOCHOBEN, "", ("stern", 1)), (ZEIGT, "", None), (aus(AUSFALL, neigen=8, hand_r=(-6.5, 5.0, 3.0), hand_l=(7.0, 1.0, 3.0)), "", None), (WACHT, "", None)]
SAMMELT = aus(WACHT, neigen=-4, drehen=-14, hand_r=(-4.5, 2.5, 21.5), ell_r=(-1, 0, 0.2), hand_l=(6.5, 5.0, 4.5), kopf_neigen=-8, fuss_l=(3.0, 2.5, 0), fuss_r=(-3.0, -3.0, 0))
SCHLEUDERT = aus(AUSFALL, neigen=10, drehen=28, hand_r=(-1.0, 17.0, 11.5), hand_l=(7.5, -1.5, 3.5))
CAST2 = [(SAMMELT, "", ("sammeln", i)) for i in range(3)] + [(SAMMELT, "", ("ball", i)) for i in range(2)]
CAST2 += [(SCHLEUDERT, "", ("strahl", i)) for i in range(2)] + [(SCHLEUDERT, "", None)]
BEIDE = aus(STAND, hand_l=(8.5, 2.5, 20.5), hand_r=(-8.5, 2.5, 20.5), ell_l=(1, 0, 0), ell_r=(-1, 0, 0), kopf_neigen=-14, neigen=-5, fuss_l=(3.6, 1.5, 0), fuss_r=(-3.6, -1.5, 0))
HEXEN = [(aus(WACHT, neigen=8, hand_r=(-6.0, 4.0, -1.0), hand_l=(6.0, 4.0, -1.0)), "", None), (BEIDE, "", None)]
HEXEN += [(BEIDE, "", ("bogen", i)) for i in range(5)] + [(BEIDE, "", None)]

# Weg der Gruppe je Bild in Feldern, wie bei der Originalfigur (Zwerge gehen mit vier Bildern je Feld)
WEGE = {6: [0.25, 0.55, 0.75, 1.25, 1.55, 1.85], 8: [0.25, 0.5, 0.75, 0.97, 1.25, 1.5, 1.75, 1.97]}
SCHRITTE = {6: [(-2.0, 2.0, 0.6, 0), (-6.0, 4.5, 2.6, 0), (-1.5, 1.0, 1.6, 0), (4.5, -4.0, 0, 0.3), (6.0, -6.0, 0, 1.4), (1.2, -1.0, 0, 0.6)],
            8: [(-2.0, 2.0, 0.8, 0), (-5.0, 4.0, 2.2, 0), (-2.0, 1.5, 1.8, 0), (2.5, -2.0, 0, 0.2), (4.0, -4.0, 0, 0.8), (4.5, -5.0, 0, 2.0), (2.0, -1.5, 0, 1.6), (0, 0, 0, 0)]}


def gang(fig, i):
    """Abwechselnd vorschwingende Beine; der stehende Fuss bleibt am Ort"""
    je = 8 if "dwarf" in fig else 6
    l, r, hl, hr = SCHRITTE[je][i]
    return aus(STAND, wurzel=WEGE[je][i] * FELD / gross(fig), becken=(0, 0, 17.5 if i % (je // 2) == 1 else 17.9), neigen=6, drehen=(r - l) * 1.6, kopf_neigen=2,
               fuss_l=(2.0, l, hl), fuss_r=(-2.0, r, hr), hand_l=(6.0, 1.2 + r * 0.8, 0.0), hand_r=(-6.0, 1.2 + l * 0.8, 0.0))


def gelegt(m, bauch=False, vor=0.0, mitte=18):
    """Die stehende Figur hinlegen: auf den Ruecken (Fuesse in Blickrichtung) oder auf den Bauch (Kopf in Blickrichtung)"""
    r = drehung(90 if bauch else -90, 0, 0)
    teile = [(r @ (o - v(0, 0, mitte)), r @ a, mat) for o, a, mat in m.teile]
    tief = min(o[2] - np.linalg.norm(a[2]) for o, a, _ in teile)
    m.teile = [(o - v(0, -vor, tief), a, mat) for o, a, mat in teile]
    return m


def liegend(fig):
    return gelegt(person(fig, aus(STAND, hand_l=(3.0, 3.6, 4.0), hand_r=(-3.0, 3.6, 3.0), fuss_l=(2.6, -0.5, 0), spitze=(0.3, 1.8, -0.4), stab=False)), vor=-1,
                  mitte=13 if "dwarf" in fig else 18)


def tot(fig, vorher=False):
    """Letzte Todesbilder: noch einmal aufgestuetzt, dann auf dem Bauch in seinem Blut"""
    if vorher:
        m = person(fig, aus(STAND, becken=(0, -3, 5.0 if "dwarf" in fig else 3.6), neigen=48, fuss_l=(3.0, -17, 0.6), fuss_r=(-2.0, -18, 0.6), spitze=(0.3, -2.0, -0.4), knie=1.5,
                            hand_r=(-6.0, 11.0, -2.0), hand_l=(6.0, 9.0, -2.4), ell_l=(1, 0, 0.6), ell_r=(-1, 0, 0.6), kopf_neigen=52, wunde=1.0))
    else:
        m = gelegt(person(fig, aus(STAND, hand_l=(6.5, 0, 17.0), hand_r=(-4.0, 0, 20.5), ell_l=(1, 0, 0), ell_r=(-1, 0, 0), kopf_drehen=35,
                                   fuss_l=(3.4, 0.3, 0.8), spitze=(0.6, -1.0, -2.2))), bauch=True, vor=1, mitte=13 if "dwarf" in fig else 18)
        for x, y, r in ((1.5, 1, 1.0), (2.4, -2, 0.9), (-1.0, 0, 0.8), (1.0, -5, 0.8)):
            m.ell(v(x, y, 4.4), (r, r * 1.3, 0.8), BLUT)
    for x, y, r in ((4.5, 1, 2.6), (6.0, -2.5, 1.8), (-3.6, -1, 1.6)):
        m.ell(v(x, y, 0.1), (r, r * 1.2, 0.35), BLUT)
    return m


# --- Tod der Zauberkundigen: wie bei den Originalfiguren vergehen sie ---------------------------------------------------

KOERPER = (HAUT, ht.HAAR, BART, AUGE)


def gestaucht(m, hoch, breit, ohne=()):
    """Alles faellt in sich zusammen: Hoehe mal `hoch`, Breite mal `breit`"""
    S = np.diag([breit, breit, hoch])
    m.teile = [(S @ o, S @ a, mat) for o, a, mat in m.teile if mat not in ohne]
    return m


def streu(n):
    """Feste Pseudozufallszahl 0..1 je Teil (jeder Lauf gleich)"""
    return (math.sin(n * 127.1 + 11.7) * 43758.5453) % 1.0


ARME_AUS = aus(STAND, hand_l=(11.0, 1.0, 9.5), hand_r=(-11.0, 1.0, 9.5), ell_l=(1, 0, -0.3), ell_r=(-1, 0, -0.3), stab=False)
ARME_HOCH = aus(STAND, hand_l=(9.5, 1.0, 18.5), hand_r=(-9.5, 1.0, 18.5), ell_l=(1, 0, 0), ell_r=(-1, 0, 0), kopf_neigen=-12, stab=False)


def tod_magier(fig, i, n):
    """Das Gewand faellt leer in sich zusammen; der Stab des Magiers steht noch einen Augenblick allein"""
    mit_stab = fig.startswith("m_")
    stufen = [None, None, None, None, (0.8, 1.05), (0.52, 1.2), (0.27, 1.4), (0.13, 1.5), (0.13, 1.5), (0.13, 1.5)] if n == 10 else \
        [None, None, None, (0.97, 1.0), (0.75, 1.05), (0.45, 1.25), (0.2, 1.4), (0.12, 1.5)]
    pose = aus([STAND, ARME_AUS, ARME_HOCH, ARME_HOCH][min(i, 3)], stab=False)
    m = person(fig, pose)
    if stufen[i]:
        gestaucht(m, *stufen[i], ohne=KOERPER)
    if i == 3:
        for k in range(10):
            m.ell(v(9 * math.sin(k * 2.1), 3 * math.cos(k * 1.7), 14 + 22 * streu(k)), (0.6, 0.6, 0.6), ht.STERN)
    if mit_stab:
        fuss = v(9.5, 1.5, 0.6)
        u = norm(v(0, 0, 1)) if i < 8 else norm(v(-0.65, -0.2, 1)) if i == 8 else norm(v(-1, -0.35, 0.06))
        ht.stab(m, fuss + u * 15.0, u, 11.0)
    return m


def tod_hexer(fig, i):
    """Er sackt in seine Kleider, und zwischen den Schuhen brennen zuletzt zwei Flaemmchen"""
    stufen = [None, (0.93, 1.0), (0.84, 1.02), (0.7, 1.05), (0.48, 1.1), (0.28, 1.1), (0.14, 0.9)]
    if i < len(stufen):
        m = person(fig, aus(STAND, kopf_neigen=6 * i, stab=False))
        return gestaucht(m, *stufen[i], ohne=KOERPER if i > 2 else ()) if stufen[i] else m
    m = schuhe(LEDER)
    for s in (1, -1):
        m.horn([v(s * 5.0, 0, 0.6), v(s * 5.2, 0, 2.6), v(s * 4.8, 0, 6.5 if i == 7 else 3.4)], 1.2 if i == 7 else 0.8, 0.4, ht.FLAMME)
    return m


def schuhe(mat):
    m = Modell()
    for s, dreh in ((1, 0.5), (-1, -0.2)):
        m.kegel(v(s * 2.2, -1.0, 1.2), v(s * 2.2 + dreh, 2.4, 0.9), 1.3, 1.0, mat)
        m.kegel(v(s * 2.2, -1.0, 1.2), v(s * 2.2, -1.2, 3.4), 1.3, 1.4, mat)
    return m


def tod_hexe(fig, i):
    """Rauch steigt an ihr auf, verweht, und es bleiben nur Hut und Stiefel"""
    if i < 5:
        m = person(fig, STAND)
        hoch = [0, 3, 9, 17, 27][i]
    else:
        m = schuhe(ht.STIEFEL)
        m.ell(v(6.5, 1.5, 0.8), (3.6, 3.6, 0.5), ht.HUT)
        m.kegel(v(6.5, 1.5, 1.0), v(7.0, 1.0, 4.6), 1.9, 0.6, ht.HUT)
        for k in range(12):
            m.ell(v(6.5 + 2.0 * math.sin(k * math.pi / 6), 1.5 + 2.0 * math.cos(k * math.pi / 6), 1.5), (0.7, 0.7, 0.6), ht.ZWEIT)
        hoch = 34
    if 0 < i < 7:
        weite = 4.2 if i < 6 else 6.4
        for k in range(int(hoch * 2.2)):
            z = hoch * streu(k)
            r = weite * (0.55 + 0.45 * streu(k + 90))
            if i == 6:
                r *= 0.35 + z / hoch
            g = 1.5 + 1.6 * streu(k + 40)
            m.ell(v(r * math.sin(k * 2.4), r * 0.8 * math.cos(k * 2.4), z + 1.0), (g, g, g), ht.RAUCH)
    elif 7 <= i < 10:
        zahl, weite, g = [(34, 9.0, 1.15), (26, 11.0, 0.75), (9, 2.0, 0.55)][i - 7]
        for k in range(zahl):
            m.ell(v(weite * (streu(k) - 0.5) * 2, weite * (streu(k + 30) - 0.5), 8 + 30 * streu(k + 60)), (g, g, g), ht.RAUCH)
    return m


def tod_druide(fig, i):
    """Haar und Bart wachsen ihm bis zum Boden, fangen Feuer und verbrennen zu Asche"""
    m = person(fig, aus(STAND, hand_l=(4.0, 3.5, 2.0), hand_r=(-4.0, 3.5, 2.0)))
    if i >= 9:
        m = Modell()
    hoch = 1.0 if i < 13 else max(1.0 - (i - 12) * 0.115, 0.0)
    if i < 21 and hoch > 0:
        lang = min((i + 1) / 9, 1.0) * 30
        for k in range(26):
            a = 2 * math.pi * k / 26
            for j in range(int(lang / 1.9)):
                z = 32 - j * 1.9
                if z > 32 * hoch or (i >= 13 and streu(k * 40 + j + i) < (i - 12) * 0.10):
                    continue
                r = 2.6 + min(j * 0.42, 3.6) + 0.35 * math.sin(k * 2.7)
                if i < 6 and abs(math.sin(a)) < 0.55 and math.cos(a) > 0 and z > 28:
                    continue
                m.ell(v(r * math.sin(a), r * 0.85 * math.cos(a) + 0.3, z), (0.95, 0.85, 1.3), BART)
    if i >= 10:
        gross_ = {10: 5, 11: 11, 12: 18}.get(i, max(26 - (i - 13) * 3.6, 0))
        for k in range(int(gross_ * 1.5)):
            a = k * 2.4 + i
            fuss = v(4.6 * math.sin(a), 3.8 * math.cos(a), gross_ * 0.55 * streu(k + i))
            m.horn([fuss, fuss + v(0.8 * math.sin(a * 3), 0.6, 2.4), fuss + v(-0.6, 0, 3.0 + gross_ * 0.28)], 1.25, 0.4, ht.FLAMME)
        for k in range(max(0, 24 - abs(i - 15) * 4)):
            m.ell(v(8 * (streu(k + i * 7) - 0.5) * 2, 4 * (streu(k + 5) - 0.5), 14 + 26 * streu(k + i * 3)), (0.5, 0.5, 0.5), ht.FLAMME if k % 3 else ht.RAUCH)
    if i >= 17:
        for k in range(16):
            m.ell(v(6.5 * (streu(k) - 0.5) * 2, 4.5 * (streu(k + 9) - 0.5) * 2, 0.5), (1.6, 1.4, 0.7), ht.RAUCH if k % 3 else LEDER)
    return m


def tod_druidin(fig, i):
    """Der Wind nimmt ihr den Umhang, dann zerfaellt sie: Es bleibt ein Gerippe, das zusammenbricht"""
    if i < 15:
        pose = aus(STAND, neigen=-3 if i < 8 else 0, kopf_neigen=-8 if i < 8 else 0)
        m = person(fig, pose)
        if i >= 8:
            m.teile = [t for t in m.teile if t[2] != ht.UMHANG]
            fort = (i - 7) / 7  # Anteil, der schon verweht ist
            m.teile = [t for k, t in enumerate(m.teile) if streu(k * 3) > fort]
            p = dict(STAND, **pose)
            m.teile += skaliert(ht.gerippe(p), gross(fig)).teile
            for k in range(int(42 * math.sin(math.pi * min(fort, 0.98)))):
                weit = 5 + 18 * streu(k + i)
                m.ell(v(-weit, -2 + 5 * streu(k + 50), 4 + 27 * streu(k + 20) + weit * 0.15), (0.65, 0.65, 0.65), [ht.LAUB, ht.HEMD, FEDER][k % 3])
        elif i >= 1:
            # der Umhang loest sich und fliegt davon
            weg = [0, 2, 5, 9, 14, 19, 0, 0][i]
            m.teile = [(o + v(-weg, 0, weg * 0.35 + 0.8 * math.sin(o[2] * 0.5 + i)) if mat == ht.UMHANG else o, a, mat) for o, a, mat in m.teile if mat != ht.UMHANG or i < 6]
        return m
    m = skaliert(ht.gerippe(STAND), gross(fig))
    hoch, breit = [(0.88, 1.0), (0.66, 1.05), (0.42, 1.15), (0.24, 1.3), (0.17, 1.4)][i - 15]
    gestaucht(m, hoch, breit)
    m.teile = [(o + v(1.6 * (streu(k) - 0.5), 1.6 * (streu(k + 70) - 0.5), 0) * (i - 14) * 0.6, a, mat) for k, (o, a, mat) in enumerate(m.teile)]
    return m


# --- Bilder -----------------------------------------------------------------------------------------------------------

DOLCH_STAND = aus(STAND, klinge=(-0.1, 0.45, -0.85))
HOCH = aus(HIEB[3], hand_r=(-7.0, 4.5, 18.5), klinge=(0, 0.45, 0.9), drehen=4)
TIEFER = aus(HIEB[4], neigen=16, hand_r=(-2.5, 13.5, 1.5), klinge=(0.05, 0.9, -0.4), drehen=14)
DUCKT = aus(ABWEHR[3], hand_r=(-1.5, 9.0, 13.0), klinge=(0.95, 0.1, -0.2))
# Je Bildzahl der Originalfigur die passende Folge
ANGRIFF = {4: [HIEB[0], HIEB[3], HIEB[4], STAND], 5: HIEB, 6: [HIEB[0], HIEB[1], HIEB[2], HIEB[3], HIEB[4], TIEFER],
           7: [DOLCH_STAND, HIEB[0], HIEB[2], HIEB[1], HIEB[3], HOCH, HIEB[4]]}
PARADE = {4: ABWEHR, 5: [DOLCH_STAND] + ABWEHR, 6: ABWEHR + [DUCKT, WACHT], 7: [DOLCH_STAND] + ABWEHR + [DUCKT, WACHT]}
STABHIEB = [aus(WACHT, neigen=6, hand_r=(-3.0, 9.0, 9.0), hand_l=(3.0, 6.0, 3.5), klinge=(-0.35, 0.7, 0.75)),
            aus(WACHT, neigen=-8, hand_r=(-3.0, 1.0, 21.0), ell_r=(-1, 0, 0.3), hand_l=(3.0, 3.5, 18.0), klinge=(-0.35, -0.85, 0.25)),
            aus(AUSFALL, neigen=18, drehen=8, hand_r=(-2.0, 13.0, 8.0), hand_l=(2.5, 9.0, 3.5), klinge=(-0.2, 1, 0.25)),
            aus(WACHT, neigen=-6, hand_r=(-3.0, 0.5, 20.0), ell_r=(-1, 0, 0.3), hand_l=(3.0, 3.0, 17.5), klinge=(0.45, -0.8, 0.3))]
EINZELN = {"shoot": SCHUSS, "throw": WURF, "throw_spear": SPEER, "item_effect": GEGENSTAND, "apply_item_target": GEBEN, "cast2": CAST2}


def modell(fig, anim, i, n):
    """Bild `i` von `n` der Animation `anim`"""
    teil, _, art = anim.partition("_")
    if anim == "attack" and n == 4:
        return person(fig, STABHIEB[i], "staff")
    if teil == "attack":
        return person(fig, ANGRIFF[n][i] if art else FAUST[i], art)
    if teil == "parry":
        return person(fig, PARADE[n][i] if art else SCHILD[i], art)
    if anim == "cast":
        return person(fig, *(HEXEN if n == 8 else CAST)[i])
    if anim in EINZELN:
        return person(fig, *EINZELN[anim][i])
    if anim in ("step", "double_step"):
        return person(fig, gang(fig, i))
    if anim == "stand_bow":
        return person(fig, BOGEN, "bow")
    if anim == "stand_spear":
        return person(fig, SPIESS, "spear")
    if anim == "lying" or anim == "fall" and i == 1:
        return liegend(fig)
    if anim == "corpse":  # wie das letzte Todesbild
        n = len(original(fig)["die"]["-"]["frames"])
        return modell(fig, "die", n - 1, n)
    if anim == "die":
        if "mage" in fig:
            return tod_magier(fig, i, n)
        if "witch" in fig:
            return tod_hexer(fig, i) if fig.startswith("m_") else tod_hexe(fig, i)
        if "druid" in fig:
            return tod_druide(fig, i) if fig.startswith("m_") else tod_druidin(fig, i)
        return person(fig, STERBEN[i]) if i < 2 else tot(fig, i == 2)
    if anim == "magic_hit":
        return person(fig, GETROFFEN[i % 2])
    return person(fig, STAND)


def schein(bild, deckung):
    """Gelber und blauer Rand des Zaubertreffers, je ein Pixel"""
    bild = bild.copy()
    for farbe in ((243, 227, 65), (97, 81, 243)):
        neu = binary_dilation(deckung) & ~deckung
        bild[neu] = farbe
        deckung = deckung | neu
    return bild, deckung


def male(fig, auftrag):
    anim, blick, i, _ = auftrag
    n = len(original(fig)[anim][blick]["frames"])
    ergebnis = zeichne(modell(fig, anim, i, n), "sw" if blick == "-" else blick, stil(fig), grau=anim == "petrified")
    return schein(*ergebnis) if anim == "magic_hit" else ergebnis


@lru_cache(None)
def original(fig):
    vorlage = fig[:-2]
    return json.loads((REPO / f"godot/assets/nlt/fight/iso_chars/{vorlage}/{vorlage}.json").read_text(encoding="utf-8"))["animations"]


def auftraege(fig):
    """Dieselben Animationen, Richtungen, Bildzahlen und Bildmarken wie bei der Originalfigur"""
    return [(anim, blick, i, f.get("marker", 0)) for anim, je in original(fig).items() for blick, b in je.items() for i, f in enumerate(b["frames"])]


# --- Vorschau ---------------------------------------------------------------------------------------------------------

def probe(fig, datei, blicke=("sw", "ne"), hoechste=8):
    """Kontaktbogen: je Animation Original (links) und neue Figur (rechts)"""
    vor = original(fig)
    W, H, z = 60, 50, 2
    zeilen = [("stand", b) for b in ("s", "sw", "w", "nw", "n", "ne", "e", "se")]
    zeilen += [(a, b) for a, je in vor.items() for b in je if a != "stand" and (b == "-" or b in blicke)]
    bogen = []
    alle = [(a, b, i, 0) for a, b in zeilen for i in range(min(hoechste, len(vor[a][b]["frames"])))]
    with ProcessPoolExecutor(max_workers=6) as prozesse:
        fertig = dict(zip(alle, prozesse.map(partial(male, fig), alle, chunksize=4)))
    for anim, blick in zeilen:
        reihe = Image.new("RGB", (2 * hoechste * W * z, H * z), (84, 70, 48))
        for i, f in enumerate(vor[anim][blick]["frames"][:hoechste]):
            alt = Image.open(REPO / "godot/assets/nlt/fight" / f["file"]).convert("RGBA")
            bild, deckung = fertig[anim, blick, i, 0]
            neu = Image.fromarray(np.dstack([bild, deckung * 255]).astype(np.uint8), "RGBA")
            for spalte, im, x, y in ((i, alt, *f["top_left"]), (hoechste + i, neu, -60, -74)):
                t = Image.new("RGBA", (W + 120, H + 120), (84, 70, 48, 255))
                t.alpha_composite(im, (60 + W // 2 + x, 60 + 40 + y))
                reihe.paste(t.crop((60, 60, 60 + W, 60 + H)).resize((W * z, H * z), 0).convert("RGB"), (spalte * W * z, 0))
        ImageDraw.Draw(reihe).text((3, 3), f"{anim} {blick}", fill=(255, 255, 255))
        bogen.append(reihe)
    datei = Path(datei)
    je = 12
    for n in range(0, len(bogen), je):
        im = Image.new("RGB", (bogen[0].width, je * H * z))
        for k, r in enumerate(bogen[n:n + je]):
            im.paste(r, (0, k * H * z))
        im.save(datei.with_stem(f"{datei.stem}{n // je}"))


TITEL = [("step", "Schritt (1 Feld)", 130, 3), ("double_step", "Doppelschritt (2 Felder)", 130, 2), ("attack_sword", "Angriff mit dem Schwert", 170, 2),
         ("parry_sword", "Parade mit dem Schwert", 170, 2), ("attack_dagger", "Angriff mit dem Dolch", 170, 2), ("parry_dagger", "Parade mit dem Dolch", 170, 1),
         ("attack_blunt", "Angriff mit der Keule", 170, 2), ("parry_blunt", "Parade mit der Keule", 170, 1), ("attack", "Angriff mit der Faust", 170, 2),
         ("parry", "Parade ohne Waffe", 170, 2), ("stand_bow", "Mit Bogen", 900, 1), ("shoot", "Bogenschuss", 220, 2), ("throw", "Wurf", 200, 2), ("cast", "Zaubern", 170, 2), ("cast2", "Kampfzauber", 170, 2),
         ("stand_spear", "Mit Speer", 900, 1), ("throw_spear", "Speerwurf", 200, 2), ("item_effect", "Trank", 320, 2),
         ("apply_item_target", "Gegenstand anwenden", 180, 2), ("magic_hit", "Zaubertreffer", 110, 2), ("petrified", "Versteinert", 1000, 1),
         ("fall", "Bewusstlos", 500, 1), ("lying", "Liegend", 900, 1), ("die", "Tod (eine Ansicht)", 260, 2), ("corpse", "Leiche", 1300, 1)]


def bogen(figuren, datei):
    """Uebersicht: je Figur eine Zeile, links das Original, rechts die neue, in vier Ansichten"""
    W, H, z = 44, 50, 4
    blicke = ("sw", "se", "ne", "nw")
    im = Image.new("RGB", (8 * W * z, len(figuren) * H * z), (84, 70, 48))
    with ProcessPoolExecutor(max_workers=8) as prozesse:
        fertig = {(f, b): prozesse.submit(male, f, ("stand", b, 0, 0)) for f in figuren for b in blicke}
        fertig = {k: e.result() for k, e in fertig.items()}
    for y, fig in enumerate(figuren):
        for x, blick in enumerate(blicke):
            f = original(fig)["stand"][blick]["frames"][0]
            bild, deckung = fertig[fig, blick]
            neu = Image.fromarray(np.dstack([bild, deckung * 255]).astype(np.uint8), "RGBA")
            for spalte, b, ort in ((x, Image.open(REPO / "godot/assets/nlt/fight" / f["file"]).convert("RGBA"), f["top_left"]), (4 + x, neu, (-60, -74))):
                t = Image.new("RGBA", (W + 120, H + 120), (84, 70, 48, 255))
                t.alpha_composite(b, (60 + W // 2 + ort[0], 60 + 41 + ort[1]))
                im.paste(t.crop((60, 60, 60 + W, 60 + H)).resize((W * z, H * z), 0).convert("RGB"), (spalte * W * z, y * H * z))
        ImageDraw.Draw(im).text((3, y * H * z + 3), fig, fill=(255, 255, 255))
    im.save(datei)


def galerie(ziel, form):
    """GIF: alle Figuren einer Form („_2“, „_3“) nebeneinander (oben Maenner, unten Frauen) mit einer Auswahl der Animationen"""
    klassen = [n[2:] for n in ht.TRACHTEN if n.startswith("w_")]
    schrift = ImageFont.truetype(str(REPO / "godot/assets/eigen/fonts/CelticTime_ger.ttf"), 16)
    zw, zh, fuss, mass = 62, 74, 58, 2
    alle = {}
    for y, g in enumerate("mw"):
        for x, k in enumerate(klassen):
            fig = f"{g}_{k}{form}"
            alle[x % 5, y + 2 * (x // 5)] = json.loads((ordner_von(fig) / f"{fig}.json").read_text(encoding="utf-8"))["animations"]
    filme = []

    def dazu(titel, ms, eintrag):
        im = Image.new("RGBA", (5 * zw, 4 * zh + 20), (84, 70, 48, 255))
        z = ImageDraw.Draw(im)
        z.fontmode = "1"
        z.text((6, 1), titel, font=schrift, fill=(243, 235, 219))
        for (x, y), anims in alle.items():
            f = eintrag(anims)
            im.alpha_composite(Image.open(REPO / "godot/assets/eigen/fight" / f["file"]).convert("RGBA"), (x * zw + zw // 2 + f["top_left"][0], max(y * zh + fuss + 20 + f["top_left"][1], 0)))
        filme.append((im.convert("RGB").resize((im.width * mass, im.height * mass), 0), ms))
    for b in ("sw", "s", "se", "e", "ne", "n", "nw", "w", "sw"):
        dazu("Stehen", 350, lambda an: an["stand"][b]["frames"][0])
    for titel, arten, ms, mal in (("Laufen", ("step",), 160, 3), ("Angriff", ("attack_sword", "attack_dagger"), 190, 2), ("Parade", ("parry_sword", "parry_dagger"), 190, 2),
                                  ("Bogen bzw. Zauber", ("cast", "shoot"), 220, 2), ("Tod", ("die",), 230, 1)):
        je = {k: next(an[a] for a in arten if a in an) for k, an in alle.items()}
        bild = {id(alle[k]): b.get("sw", b.get("-"))["frames"] for k, b in je.items()}
        zahl = max(len(b) for b in bild.values())
        for _ in range(mal):
            for i in range(zahl):
                # kuerzere Folgen beginnen von vorn, beim Tod bleibt das letzte Bild
                dazu(titel, ms, lambda an: bild[id(an)][min(i, len(bild[id(an)]) - 1)])
        dazu(titel, 700, lambda an: bild[id(an)][-1])
    farben = sorted({c for im, _ in filme for _, c in im.getcolors(1000000)})
    pal = Image.new("P", (1, 1))
    pal.putpalette(sum((list(c) for c in farben[:256]), []))
    p = [im.quantize(palette=pal, dither=0) for im, _ in filme]
    p[0].save(ziel, save_all=True, append_images=p[1:], duration=[ms for _, ms in filme], loop=0, optimize=False)
    print(len(farben), "Farben", ziel)


def vorschau(fig):
    """GIF: oben die Originalfigur, unten die neue, jeweils in den vier schraegen Blickrichtungen"""
    figuren = [("Original", original(fig), REPO / "godot/assets/nlt/fight"),
               ("Neu", json.loads((ordner_von(fig) / f"{fig}.json").read_text(encoding="utf-8"))["animations"], REPO / "godot/assets/eigen/fight")]
    schrift = ImageFont.truetype(str(REPO / "godot/assets/eigen/fonts/CelticTime_ger.ttf"), 16)
    zw, zh, fuss, mass = 78, 72, 52, 4
    richtung = {"se": (10, 5), "sw": (-10, 5), "nw": (-10, -5), "ne": (10, -5)}
    grund = Image.new("RGBA", (4 * zw, 2 * zh + 20), (24, 20, 16, 255))
    z = ImageDraw.Draw(grund)
    for k in range(8):
        mx, my = (k % 4) * zw + zw // 2, (k // 4) * zh + fuss + 20
        for a in range(-4, 5):
            for b in range(-4, 5):
                if abs(a) + abs(b) <= 3:
                    x, y = mx + (a - b) * 10, my + (a + b) * 5
                    if abs(a - b) <= 2 and y + 5 <= (k // 4 + 1) * zh + 20:
                        z.polygon([(x, y - 5), (x + 10, y), (x, y + 5), (x - 10, y)], fill=(92, 78, 54) if (a + b) % 2 else (84, 70, 48), outline=(60, 50, 34))
    filme = []

    def dazu(titel, ms, eintrag, weg=0.0):
        im = grund.copy()
        z = ImageDraw.Draw(im)
        z.fontmode = "1"
        z.text((6, 1), titel, font=schrift, fill=(243, 235, 219))
        for r, (name, anims, wurzel) in enumerate(figuren):
            z.text((3, r * zh + 19), name, font=schrift, fill=(211, 162, 65))
            for k, blick in enumerate(("sw", "se", "ne", "nw")):
                f = eintrag(anims, blick)
                rx, ry = richtung[blick]
                mx, my = k * zw + zw // 2 + round(rx * weg), r * zh + fuss + 20 + round(ry * weg)
                im.alpha_composite(Image.open(wurzel / f["file"]).convert("RGBA"), (mx + f["top_left"][0], my + f["top_left"][1]))
        filme.append((im, ms))
    kreis = ["sw", "s", "se", "e", "ne", "n", "nw", "w"]
    for i in range(9):
        dazu("Stehen, 8 Blickrichtungen", 300, lambda an, b: an["stand"][kreis[(kreis.index(b) + i) % 8]]["frames"][0])
    for anim, titel, ms, mal in TITEL:
        if anim not in figuren[0][1]:
            continue
        einzel = anim in ("stand_bow", "stand_spear", "petrified", "lying", "corpse")
        if not einzel:
            dazu(titel, 300, lambda an, b: an["stand"][b]["frames"][0])
        for n in range(mal):
            je = figuren[0][1][anim]
            zahl = max(len(b["frames"]) for b in je.values())  # manche Richtung hat ein Bild weniger
            weg = {"step": n - 1.5, "double_step": n * 2 - 2.0}.get(anim, 0.0)
            for i in range(zahl):
                dazu(titel, ms, lambda an, b: an[anim]["-" if "-" in an[anim] else b]["frames"][:i + 1][-1], weg)
    farben = sorted({c for im, _ in filme for _, c in im.convert("RGB").getcolors(100000)})
    print(len(farben), "Farben,", len(filme), "Bilder")
    pal = Image.new("P", (1, 1))
    pal.putpalette(sum((list(c) for c in farben[:256]), []))
    p = [im.convert("RGB").resize((im.width * mass, im.height * mass), 0).quantize(palette=pal, dither=0) for im, _ in filme]
    ziel = REPO / "screens" / f"{fig}_animationen.gif"
    p[0].save(ziel, save_all=True, append_images=p[1:], duration=[ms for _, ms in filme], loop=0, optimize=False)
    print(ziel.relative_to(REPO), ziel.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    ALLE = [n + "_2" for n in ["m_warrior"] + list(ht.TRACHTEN)] + [n + "_3" for n in ht.TRACHTEN_3]
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("figuren", nargs="*", help="Namen (m_mage_2 ...), sonst alle")
    a.add_argument("--probe", action="store_true", help="nur Kontaktboegen Original/neu nach screens/ (zum Einstellen)")
    a.add_argument("--bogen", help="nur eine Uebersicht aller Figuren im Stehen")
    a.add_argument("--gif", action="store_true", help="zusaetzlich die Vorschau")
    a.add_argument("--nur-gif", action="store_true", help="nur die Vorschau aus den vorhandenen Bildern")
    a.add_argument("--galerie", choices=("_2", "_3"), help="nur ein GIF mit allen Figuren dieser Form nebeneinander (screens/helden_galerie_3.gif)")
    a = a.parse_args()
    if a.galerie:
        galerie(REPO / f"screens/helden_galerie{a.galerie}.gif", a.galerie)
    if a.bogen:
        bogen(a.figuren or ALLE, a.bogen)
    for figur in [] if a.bogen or a.galerie else a.figuren or ALLE:
        if a.probe:
            probe(figur, REPO / f"screens/probe_{figur}.png")
            continue
        if not a.nur_gif:
            erzeuge(figur, auftraege(figur), partial(male, figur), stil(figur), None, "Eigene Grafik (tools/helden_grafik.py)", None, (1, 1), art="hero")
        if a.gif or a.nur_gif:
            vorschau(figur)
