"""Koerper und Kleidung der eigenen Heldenfiguren (tools/helden_grafik.py): ein Baukasten aus Rumpf, Rock oder Robe, Aermeln,
Stiefeln, Frisuren, Baerten, Kopfbedeckungen und Umhang. Je Figur steht unten eine Tracht (`TRACHTEN` fuer die zweiten,
`TRACHTEN_3` fuer die dritten Figuren): was sie traegt und in welchen Farben. Der Krieger (m_warrior_2) hat seinen eigenen Koerper in helden_grafik.py.
"""
import math

import numpy as np

from figur3d import Modell, drehung, gelenk, norm, v

# Materialien; die ersten 15 auch fuer den Krieger und alle Waffen
(HAUT, KETTE, STAHL, ROCK, GOLD, LEDER, FEDER, BART, KLINGE, HOLZ, AUGE, BLUT, FUNKE, GLAS, SEHNE,
 HEMD, HOSE, STIEFEL, HUT, UMHANG, ZWEIT, HAAR, KNOCHEN, RAUCH, FLAMME, LAUB, ZAUBER, STERN) = range(28)

FARBEN = {
    "rot": ["510000", "710000", "920000", "b20000", "f30000"],
    "dunkelrot": ["300000", "510000", "710000", "920000", "b20000"],
    "blau": ["000051", "101082", "2020b2", "3030d3", "6151f3"],
    "hellblau": ["202082", "4141b2", "6151f3", "8282f3", "b2b2f3"],
    "gruen": ["004100", "005100", "007100", "008a00", "00a200"],
    "oliv": ["303010", "414120", "515130", "717141", "8a8a51"],
    "tuerkis": ["004151", "006171", "008292", "20a2a2", "71d3c3"],
    "violett": ["300041", "510061", "712082", "9241a2", "b271c3"],
    "gelb": ["716110", "a28220", "c3a230", "e3d341", "f3f382"],
    "orange": ["712000", "a24110", "c36120", "e38230", "f3a251"],
    "braun": ["301010", "412020", "613020", "825141", "a26151"],
    "leder": ["412020", "613020", "825141", "a26151", "c38261"],
    "sand": ["715130", "92714a", "b29261", "d3b282", "f3d3a2"],
    "schwarz": ["101010", "202020", "303030", "414141", "616161"],
    "grau": ["303030", "515151", "717171", "929292", "b2b2b2"],
    "weiss": ["717171", "a2a2a2", "c3c3c3", "e3e3e3", "f3f3f3"],
    "blond": ["825120", "b28230", "d3a241", "f3d371"],
    "silber": ["717182", "a2a2b2", "d3d3e3", "f3f3f3"],
    "fuchs": ["611000", "922010", "c34120", "e36130"],
    "dunkel": ["200808", "301010", "412020", "613020"],
    "kastanie": ["412010", "613020", "824120", "a26130"],
}
GRUNDFARBEN = {HEMD: "braun", HOSE: "braun", STIEFEL: "braun", HUT: "braun", UMHANG: "braun", ZWEIT: "weiss", HAAR: "dunkel"}


def materialien(krieger, tracht):
    """Materialliste einer Figur: die des Kriegers, dahinter Kleidung (Farben aus der Tracht) und Effekte"""
    farben = dict(GRUNDFARBEN)
    farben.update(tracht.get("farben", {}))
    liste = [dict(m) for m in krieger]
    for platz in (HEMD, HOSE, STIEFEL, HUT, UMHANG, ZWEIT, HAAR):
        liste.append({"farben": FARBEN[farben[platz]], "glanz": 0.08, "zugabe": 0.05, "gewicht": 1.2 if platz in (HAAR, ZWEIT) else 1.0})
    for platz in (ROCK, FEDER, LEDER, KETTE):
        if platz in farben:
            liste[platz] = {"farben": FARBEN[farben[platz]], "glanz": 0.08, "zugabe": 0.05, "gewicht": 1.3 if platz == FEDER else 1.0}
    liste[BART] = {"farben": FARBEN[farben.get(BART, farben[HAAR])], "gewicht": 1.4, "zugabe": 0.05}
    liste += [{"farben": ["717161", "a2a292", "d3d3c3", "f3f3e3"], "gewicht": 1.6, "zugabe": 0.05},
              {"farben": ["515151", "717171", "a2a2a2", "d3d3d3", "f3f3f3"], "rau": 0.10, "zugabe": 0.05},
              {"farben": ["b20000", "f33000", "f38220", "f3e341"], "gewicht": 1.4, "leuchtet": True},
              {"farben": ["005100", "007100", "00a200", "61c330"], "gewicht": 1.3, "rau": 0.12, "zugabe": 0.05},
              {"farben": ["4141b2", "6151f3", "a2a2f3", "f3f3f3"], "gewicht": 1.6, "leuchtet": True},
              {"farben": ["b2b230", "e3e341", "f3f382", "ffffff"], "gewicht": 1.6, "leuchtet": True}]
    return liste


# --- Kopf -------------------------------------------------------------------------------------------------------------

def frisur(m, k, K, art, mat=HAAR):
    if art == "glatze":
        return
    m.ell(k(0, -0.5, 0.9), (2.25, 2.2, 2.0), mat, K)
    m.ell(k(0, -1.1, -0.5), (2.1, 1.5, 2.1), mat, K)
    if art in ("lang", "wild"):
        for x in (-1.5, 0, 1.5):
            m.kegel(k(x, -1.5, 0), k(x * 1.15, -2.2, -6.8), 1.25, 0.85, mat)
        for s in (1, -1):
            m.kegel(k(s * 1.9, -0.2, 0.6), k(s * 2.3, -0.3, -4.2), 0.8, 0.6, mat)
    if art == "wild":
        for i in range(9):
            a = -2.4 + i * 0.6
            m.horn([k(1.8 * math.sin(a), -1.2, 1.2), k(3.2 * math.sin(a), -2.0, 1.4 + 1.6 * math.cos(a * 1.3)),
                    k(4.0 * math.sin(a), -2.6, 0.4 + 2.0 * math.cos(a * 1.7))], 0.95, 0.45, mat)
    if art == "zopf":
        m.horn([k(0, -2.0, 0.6), k(0, -3.8, -3.5), k(0.6, -2.8, -9.0)], 1.25, 0.6, mat)
        m.ell(k(0.5, -2.9, -7.8), (0.8, 0.8, 0.6), GOLD, K)
    if art == "zoepfe":
        for s in (1, -1):
            m.horn([k(s * 1.9, 0.2, -0.6), k(s * 2.9, 0.8, -3.6), k(s * 2.3, 2.0, -7.6)], 1.0, 0.65, mat)
            m.ell(k(s * 2.35, 1.9, -6.9), (0.75, 0.75, 0.55), GOLD, K)
    if art == "bob":  # kinnlang
        for x in (-1.4, 0, 1.4):
            m.kegel(k(x, -1.5, 0), k(x * 1.2, -1.7, -3.0), 1.2, 1.1, mat)
        for s in (1, -1):
            m.kegel(k(s * 1.9, -0.1, 0.8), k(s * 2.2, 0.3, -2.6), 0.85, 0.9, mat)
    if art == "dutt":
        m.ell(k(0, -2.9, 1.5), (1.45, 1.3, 1.4), mat, K)
        m.ell(k(0, -2.1, 1.3), (1.3, 0.7, 1.25), GOLD, K)
    if art == "pferdeschwanz":
        m.horn([k(0, -2.2, 1.6), k(0, -5.0, 1.6), k(0, -4.2, -5.6)], 1.2, 0.6, mat)


def bart(m, k, K, art):
    if art == "voll":
        m.ell(k(0, 1.0, -1.7), (1.75, 1.65, 1.5), BART, K)
    elif art == "lang":
        m.ell(k(0, 1.0, -1.7), (1.7, 1.6, 1.4), BART, K)
        m.horn([k(0, 1.7, -2.0), k(0, 2.8, -4.8), k(0, 2.6, -8.4)], 1.5, 0.6, BART)
    elif art == "ziege":
        m.horn([k(0, 2.0, -1.5), k(0, 2.5, -2.4), k(0, 2.6, -3.6)], 0.8, 0.4, BART)
    elif art == "zwerg":
        m.ell(k(0, 1.1, -1.6), (2.3, 1.7, 1.6), BART, K)
        for x in (-1.3, 0, 1.3):
            m.horn([k(x, 1.7, -2.0), k(x * 1.2, 3.2, -4.4), k(x * 0.8, 3.0, -7.4)], 1.45, 0.75, BART)


def ring(m, k, mat, z=1.1, r=2.4, dicke=0.62, wechsel=None):
    for i in range(14):
        a = 2 * math.pi * i / 14
        m.ell(k(r * math.sin(a), r * 1.05 * math.cos(a), z), (dicke, dicke, dicke), wechsel if wechsel is not None and i % 3 == 0 else mat)


def hut(m, k, K, art):
    if art == "spitzhut":
        m.ell(k(0, 0, 1.9), (3.5, 3.6, 0.6), HUT, K)
        m.kegel(k(0, 0, 2.0), k(0, -1.0, 8.4), 2.25, 0.5, HUT)
        ring(m, k, GOLD, 2.5, 2.2, 0.5)
    elif art == "hexenhut":
        m.ell(k(0, 0, 1.8), (4.5, 4.6, 0.6), HUT, K)
        m.kegel(k(0, 0, 2.0), k(0, -0.6, 5.6), 2.3, 1.2, HUT)
        m.kegel(k(0, -0.6, 5.6), k(0, -3.4, 7.8), 1.2, 0.45, HUT)
        ring(m, k, ZWEIT, 2.6, 2.2, 0.55)
    elif art == "schlapphut":
        m.ell(k(0, 0, 1.6), (4.1, 4.0, 0.6), HUT, K @ drehung(0, 0, 8))
        m.ell(k(0, -0.2, 2.6), (2.5, 2.5, 1.8), HUT, K)
        m.horn([k(2.2, 0.6, 2.6), k(4.2, -1.6, 5.6), k(3.4, -5.6, 4.0)], 0.9, 0.6, FEDER)
    elif art == "kapuze":
        m.ell(k(0, -0.9, 0.5), (2.75, 2.5, 3.0), HUT, K)
        m.ell(k(0, -0.7, -2.6), (3.0, 2.4, 1.6), HUT, K)
        m.horn([k(0, -2.4, 1.8), k(0, -3.6, 1.6), k(0, -4.4, 0.2)], 1.3, 0.6, HUT)
        for s in (1, -1):
            m.kegel(k(s * 1.9, 0.7, 1.7), k(s * 2.1, 0.6, -2.0), 0.75, 0.75, HUT)
        m.kegel(k(-1.6, 1.0, 2.2), k(1.6, 1.0, 2.2), 0.8, 0.8, HUT)
    elif art == "narrenkappe":
        for s, mat in ((1, HUT), (-1, ZWEIT)):
            m.ell(k(s * 0.8, -0.3, 1.5), (1.75, 2.45, 1.8), mat, K)
            m.horn([k(s * 1.2, -0.2, 2.4), k(s * 3.6, -0.4, 6.2), k(s * 5.0, -0.2, 2.2)], 1.45, 0.6, mat)
            m.ell(k(s * 5.0, -0.2, 1.5), (0.85, 0.85, 0.85), GOLD, K)
    elif art == "stirnband":
        ring(m, k, HUT)
        m.horn([k(0, -2.5, 1.0), k(0.8, -3.6, 0), k(1.2, -3.4, -2.6)], 0.6, 0.45, HUT)
    elif art == "reif":
        ring(m, k, GOLD, 1.3, 2.35, 0.5)
        m.ell(k(0, 2.5, 1.5), (0.7, 0.5, 0.8), FUNKE, K)
    elif art == "kranz":
        ring(m, k, LAUB, 1.5, 2.4, 0.85, FEDER)
    elif art == "geweih":
        ring(m, k, LEDER, 1.4, 2.35, 0.65)
        for s in (1, -1):
            m.horn([k(s * 1.4, 0, 2.2), k(s * 3.6, -0.6, 3.6), k(s * 3.4, -0.4, 7.4)], 0.75, 0.45, KNOCHEN)
            m.horn([k(s * 2.8, -0.4, 4.0), k(s * 4.2, 0, 4.6), k(s * 5.0, 0.2, 6.4)], 0.55, 0.4, KNOCHEN)
    elif art == "kappe":
        m.ell(k(0, -0.1, 1.6), (2.5, 2.6, 2.0), STAHL, K)
        ring(m, k, GOLD, 1.1, 2.45, 0.6)
        m.ell(k(0, -0.1, 3.7), (0.7, 0.7, 0.8), GOLD, K)
    elif art == "topfhelm":  # geschlossener Helm mit Sehschlitz
        m.kegel(k(0, 0.2, -2.4), k(0, 0.1, 2.3), 2.75, 2.65, STAHL)
        m.ell(k(0, 0.1, 2.9), (2.45, 2.45, 1.1), STAHL, K)
        for x in (-2.1, -1.4, -0.7, 0, 0.7, 1.4, 2.1):
            m.ell(k(x, 2.95 - 0.16 * x * x, 0.4), (0.7, 0.5, 0.62), AUGE, K)
        for z in (-2.4, -1.4):
            m.ell(k(0, 3.0, z), (0.5, 0.4, 0.7), AUGE, K)
        m.horn([k(0, 0, 3.6), k(0, -1.2, 6.2), k(0, -4.2, 5.4)], 0.9, 0.8, FEDER)
    elif art == "fluegelhelm":
        m.ell(k(0, -0.1, 1.6), (2.5, 2.6, 2.1), STAHL, K)
        ring(m, k, GOLD, 1.0, 2.45, 0.55)
        for s in (1, -1):
            for i in range(3):
                m.horn([k(s * 2.4, 0.2 - 0.6 * i, 1.6), k(s * (3.8 + 0.3 * i), -0.6 - 0.7 * i, 3.4 - 0.5 * i), k(s * (3.9 + 0.7 * i), -1.0 - 0.8 * i, 7.4 - 1.6 * i)], 0.75, 0.42, ZWEIT)
    elif art == "wolf":  # Wolfskopf als Kapuze
        m.ell(k(0, -0.7, 1.3), (2.9, 2.8, 2.6), HUT, K)
        m.kegel(k(0, 1.2, 2.7), k(0, 3.8, 1.9), 1.5, 0.9, HUT)
        m.ell(k(0, 4.4, 1.9), (0.7, 0.6, 0.55), AUGE, K)
        for s in (1, -1):
            m.horn([k(s * 1.6, -0.6, 3.0), k(s * 2.1, -0.8, 4.6), k(s * 2.3, -0.8, 5.8)], 1.0, 0.4, HUT)
            m.ell(k(s * 1.1, 2.5, 3.1), (0.45, 0.45, 0.45), GOLD, K)
            m.kegel(k(s * 2.2, 0.2, 1.0), k(s * 2.6, 0.2, -3.6), 1.0, 0.9, HUT)
    elif art == "turban":
        for i in range(16):
            a = 2 * math.pi * i / 16
            m.ell(k(2.35 * math.sin(a), 2.35 * math.cos(a) - 0.2, 1.7 + 0.5 * math.sin(a)), (1.15, 1.15, 1.0), HUT, K)
            m.ell(k(1.7 * math.sin(a), 1.7 * math.cos(a) - 0.2, 3.0 - 0.4 * math.sin(a)), (1.2, 1.2, 0.95), HUT, K)
        m.ell(k(0, -0.2, 3.7), (1.5, 1.5, 0.9), HUT, K)
        m.ell(k(0, 3.2, 2.1), (0.75, 0.5, 0.85), BLUT, K)
        m.horn([k(0, 2.9, 2.8), k(0, 2.6, 5.0), k(0.4, 1.4, 6.8)], 0.55, 0.6, FEDER)
    elif art == "barett":
        m.ell(k(0.9, -0.2, 2.3), (3.3, 3.1, 1.15), HUT, K @ drehung(0, 0, 14))
        ring(m, k, HUT, 1.4, 2.25, 0.6)
        m.horn([k(-1.6, 1.0, 2.6), k(-2.6, -1.6, 5.0), k(-1.4, -5.0, 4.6)], 0.8, 0.55, FEDER)
    elif art == "schaedel":  # Tierschaedel mit Widderhoernern
        m.ell(k(0, 0.2, 1.9), (2.35, 2.5, 1.7), KNOCHEN, K)
        m.kegel(k(0, 1.8, 1.8), k(0, 4.0, 0.6), 1.35, 0.8, KNOCHEN)
        for s in (1, -1):
            m.ell(k(s * 1.15, 2.2, 2.1), (0.65, 0.6, 0.6), AUGE, K)
            m.horn([k(s * 1.8, -0.4, 2.8), k(s * 4.4, -1.8, 4.6), k(s * 5.0, -1.4, 1.4)], 1.05, 0.8, KNOCHEN)
            m.horn([k(s * 5.0, -1.4, 1.4), k(s * 5.2, -0.6, -0.6), k(s * 4.2, 0.9, -0.8)], 0.8, 0.45, KNOCHEN)
        m.ell(k(0, -1.4, 0.2), (2.6, 2.2, 2.8), HUT, K)
    elif art == "krempe":  # flacher Hut mit sehr breiter Krempe
        m.ell(k(0, 0, 1.7), (4.6, 4.6, 0.55), HUT, K)
        m.kegel(k(0, -0.1, 1.9), k(0, -0.2, 4.0), 2.3, 1.9, HUT)
        ring(m, k, ZWEIT, 2.4, 2.25, 0.5)
    elif art == "hoernerhelm":
        m.ell(k(0, -0.1, 1.5), (2.6, 2.7, 2.1), STAHL, K)
        ring(m, k, GOLD, 1.0, 2.5, 0.6)
        for s in (1, -1):
            m.horn([k(s * 2.2, 0, 2.0), k(s * 4.4, 0.2, 2.6), k(s * 4.8, 0.4, 5.6)], 1.0, 0.45, KNOCHEN)
    elif art == "zipfel":  # lange Zipfelmuetze mit Schelle
        m.ell(k(0, -0.2, 1.6), (2.45, 2.5, 1.6), HUT, K)
        m.horn([k(0, -0.4, 2.2), k(-0.4, -1.4, 5.6), k(-2.6, -2.0, 6.6)], 2.0, 1.3, HUT)
        m.horn([k(-2.6, -2.0, 6.6), k(-4.8, -2.3, 6.8), k(-5.4, -2.2, 4.2)], 1.3, 0.6, HUT)
        ring(m, k, ZWEIT, 1.2, 2.4, 0.8)
        m.ell(k(-5.5, -2.2, 3.4), (0.95, 0.95, 0.95), GOLD, K)
    elif art == "pelzmuetze":
        m.ell(k(0, -0.3, 2.0), (2.5, 2.5, 2.2), HUT, K)
        ring(m, k, ZWEIT, 1.2, 2.45, 1.0)
    elif art == "kopftuch":
        m.ell(k(0, -0.3, 1.5), (2.4, 2.5, 1.8), HUT, K)
        m.horn([k(0, -2.5, 1.0), k(0.7, -4.0, 0.4), k(1.4, -4.4, -2.4)], 0.95, 0.6, HUT)


# --- Koerper ----------------------------------------------------------------------------------------------------------

def held(p, tr, waffe, waffe_zeichnen):
    """Eine Figur in Pose `p` mit der Tracht `tr`; liefert Modell und die Haende (1 links, -1 rechts)"""
    frau, zwerg = tr.get("frau", False), tr.get("zwerg", False)
    kb = 0.72 if zwerg else 1.0  # Beinlaenge
    ka = 0.92 if zwerg else 1.0  # Arme
    br = 1.12 if zwerg else 0.92 if frau else 1.0  # Breite
    m = Modell()
    boden = v(0, p["wurzel"], 0)
    becken = v(p["becken"][0], p["becken"][1], p["becken"][2] * kb) + boden
    R = drehung(p["neigen"], p["drehen"], p["kippen"])
    U = drehung(p["neigen"] * 0.35, p["drehen"] * 0.45, 0)
    hoch = 0.9 if zwerg else 0.97 if frau else 1.0

    def t(x, y, z):
        return becken + R @ v(x * br, y, z * hoch)
    hemd, hose, stiefel = tr.get("hemd", HEMD), tr.get("hose", HOSE), tr.get("stiefel", STIEFEL)
    halb = tr.get("halb")  # linke Haelfte in anderer Farbe
    bauch = tr.get("bauch", hemd)
    # Rumpf
    seiten = ((1, halb), (-1, None)) if halb is not None else ((0, None),)
    for s, anders in seiten:
        x, w = s * 1.0, 0.72 if s else 1.0
        o, u = (anders, anders) if anders is not None else (hemd, bauch)
        if frau:
            m.ell(t(x, 0, 0.2), (3.35 * w * br, 2.3, 2.3), hose if tr.get("hueften", False) else u, R)
            m.ell(t(x * 0.8, 0, 4.3), (2.55 * w * br, 1.85, 3.4), u, R)
            m.ell(t(x, 0.1, 8.5), (3.5 * w * br, 2.2, 2.8), o, R)
        else:
            m.ell(t(x, 0, 0.2), (3.1 * w * br, 2.3, 2.4), hose if tr.get("hueften", False) else u, R)
            m.ell(t(x, 0, 4.2), (3.0 * w * br, 2.2, 3.6), u, R)
            m.ell(t(x, 0.1, 8.4), (3.9 * w * br, 2.6, 3.1), o, R)
    if frau:
        for s in (1, -1):
            m.ell(t(s * 1.45, 1.75, 8.2), (1.35, 1.25, 1.3), halb if halb is not None and s > 0 else hemd, R)
        if tr.get("ausschnitt", True):
            m.ell(t(0, 1.2, 10.4), (2.3, 1.4, 1.5), HAUT, R)
    m.ell(t(0, 0, 11.1), (2.4 if frau else 2.6, 1.9, 1.3), tr.get("kragen", HAUT), R)
    if "weste" in tr:  # offene Weste: Seiten und Ruecken
        for s in (1, -1):
            m.ell(t(s * 2.2, 0.2, 7.4), (2.1 * br, 2.75, 4.2), tr["weste"], R)
        m.ell(t(0, -0.8, 7.2), (3.6 * br, 2.2, 4.4), tr["weste"], R)
    if "schuerze" in tr:
        m.ell(t(0, 1.0, 5.6), (2.3 * br, 1.9, 4.6), tr["schuerze"], R)
    if "schaerpe" in tr:
        for i in range(9):
            q = i / 8
            m.ell(t(-3.0 + 6.0 * q, 2.25 - 1.0 * abs(q - 0.5), 10.6 - 8.0 * q), (0.95, 0.7, 0.95), tr["schaerpe"], R)
    if "bandelier" in tr:  # Riemen mit Wurfmessern
        for i in range(9):
            q = i / 8
            m.ell(t(3.0 - 6.0 * q, 2.4 - 0.8 * abs(q - 0.5), 10.4 - 7.6 * q), (0.8, 0.6, 0.8), tr["bandelier"], R)
            if i in (2, 4, 6):
                m.kegel(t(3.0 - 6.0 * q, 3.1, 11.0 - 7.6 * q), t(3.0 - 6.0 * q, 3.1, 8.6 - 7.6 * q), 0.42, 0.3, KLINGE)
    if "rauten" in tr:  # Rautenmuster auf der Brust
        for z in range(4):
            for x in range(-2, 3):
                if (x + z) % 2 == 0:
                    m.ell(t(x * 1.45, 2.35 - 0.16 * x * x, 2.6 + z * 2.1), (0.85, 0.75, 1.05), tr["rauten"], R)
    if "platte" in tr:  # Brustplatte
        m.ell(t(0, 0.4, 7.6), (3.5 * br, 2.6, 3.6), STAHL, R)
        if frau:
            for s in (1, -1):
                m.ell(t(s * 1.45, 1.9, 8.3), (1.4, 1.3, 1.35), STAHL, R)
    # Beine
    huefte, knie, fuesse = {}, {}, {}
    for s, seite in ((1, "l"), (-1, "r")):
        huefte[s] = becken + U @ v(s * 1.7 * br, 0, -1.0 * kb)
        fx, fy, fz = p["fuss_" + seite]
        knie[s], fuesse[s] = gelenk(huefte[s], boden + v(fx, (fy - 0.6) * (0.85 if zwerg else 1), fz * kb + 1.7), 8.0 * kb, 8.0 * kb, norm(v(s * p["knie"], 1, 0)))
        dick = 1.2 if zwerg else 0.95 if frau else 1.0
        bein = halb if halb is not None and s < 0 else hose
        m.kegel(huefte[s], knie[s], 1.8 * dick, 1.35 * dick, bein)
        ab = tr.get("schaft", 0.25)  # wo der Stiefel beginnt (1 = nur Schuhe)
        if ab > 0.05:
            m.kegel(knie[s], knie[s] + (fuesse[s] - knie[s]) * min(ab + 0.1, 1), 1.35 * dick, 1.2 * dick, bein)
        if "pluder" in tr:  # weite Hose, unten gebunden
            m.ell(huefte[s] + (knie[s] - huefte[s]) * 0.55, (2.5, 2.5, 3.0), bein)
            m.ell(knie[s] + (fuesse[s] - knie[s]) * 0.25, (2.2, 2.2, 2.7), bein)
            m.ell(knie[s] + (fuesse[s] - knie[s]) * 0.68, (1.45, 1.45, 0.7), tr["pluder"])
        if tr.get("streifen"):
            for i in range(5):
                q = 0.12 + i * 0.2
                m.ell(huefte[s] + (knie[s] - huefte[s]) * q, (1.95 - 0.25 * q, 1.95 - 0.25 * q, 0.55), ZWEIT)
        if ab < 0.95:
            m.kegel(knie[s] + (fuesse[s] - knie[s]) * ab, fuesse[s], 1.5 * dick, 1.2 * dick, stiefel)
        spitze = v(*p["spitze"]) if "spitze" in p else v(s * 0.4, 2.3, -0.55)
        m.kegel(fuesse[s] + v(0, -0.4, -0.5), fuesse[s] + spitze, 1.2, 1.05, stiefel)
    # Rock oder Robe: faellt entlang der Beine, `laenge` 0.5 = Knie, 1 = Boden
    if "rock" in tr:
        r = tr["rock"]
        lang, weit = r["laenge"], r.get("weite", 1.6)
        zahl = 22 if lang > 0.6 else 18
        for i in range(zahl):
            a = 2 * math.pi * i / zahl
            sa, ca = math.sin(a), math.cos(a)
            if r.get("schlitz") and abs(sa) < 0.12:
                continue
            links = min(max(0.5 + 0.8 * sa, 0), 1)

            def entlang(q):
                eins, zwei = [(huefte[s] + (knie[s] - huefte[s]) * min(q * 2, 1)) + (fuesse[s] - knie[s]) * max(q * 2 - 1, 0) for s in (1, -1)]
                return eins * links + zwei * (1 - links) - (huefte[1] * links + huefte[-1] * (1 - links))
            basis = becken + U @ v((3.0 if frau else 2.9) * br * sa, 2.15 * ca, 0)
            falte = 0.35 * math.sin(i * 2.3)
            vorher, letzter = basis, 0.0
            mat = r["mat"] if not (halb is not None and sa > 0) else halb
            for q in ([lang] if lang <= 0.5 else [0.5, lang]):
                raus = (weit + falte) * q * 2
                ort = basis + entlang(q) + U @ v(raus * sa * 0.75, raus * ca * 0.75, 0)
                ort[2] = max(ort[2], 0.9)
                m.kegel(vorher, ort, 1.0 + 0.25 * letzter, 1.0 + 0.25 * q, mat)
                vorher, letzter = ort, q
            if "saum" in r and i % r.get("jede", 1) == 0:
                m.ell(vorher + v(0, 0, -0.3), (1.15, 1.15, 0.75), r["saum"])
    # Guertel
    if tr.get("guertel", LEDER) is not None:
        g = tr.get("guertel", LEDER)
        for i in range(16):
            a = 2 * math.pi * i / 16
            m.ell(t(3.15 * math.sin(a), 2.35 * math.cos(a), 1.5), (0.75, 0.75, 0.65), g, R)
        if tr.get("schnalle", True):
            m.ell(t(0, 2.85, 1.5), (0.95, 0.5, 0.8), GOLD, R)
    # Umhang
    if "umhang" in tr:
        u = tr["umhang"]
        weht = min(abs(p["wurzel"]) * 0.05, 0.6) + max(p["neigen"], 0) * 0.04
        for i in range(15):
            q = -1 + 2 * i / 14
            oben = t(4.0 * q, -2.3 - 0.5 * (1 - q * q), 10.8 - 0.8 * abs(q))
            for j in range(12):
                h = j / 11
                ort = oben + v(q * 1.6 * h, -(1.6 + 3 * weht) * h - 0.3 * math.sin(i * 1.9) * h, -u["laenge"] * h * kb)
                zottig = u.get("zottig", 0) * (0.5 + 0.5 * math.sin(i * 2.7 + j * 1.9))
                stoff = u["bunt"] if "bunt" in u and (i * 3 + j) % 4 == 0 else u.get("mat", UMHANG)
                m.ell(v(ort[0], ort[1] - zottig, max(ort[2], 0.8)), (0.95 + zottig * 0.3, 0.8 + zottig * 0.3, 1.15), stoff)
    if tr.get("koecher"):
        m.kegel(t(2.4, -3.0, 3.6), t(-1.8, -3.3, 11.2), 1.25, 1.4, LEDER)
        for x, y in ((-2.6, -3.6), (-1.7, -4.0), (-2.4, -2.8)):
            m.kegel(t(x, y, 11.4), t(x - 0.6, y, 13.2), 0.55, 0.6, ZWEIT if tr.get("federn_weiss") else FEDER)
    if "tasche" in tr:
        m.ell(becken + U @ v(-3.4 * br, 0.6, -1.4), (1.2, 1.4, 1.5), tr["tasche"])
    # Kopf
    K = R @ drehung(p["kopf_neigen"] - p["neigen"] * 0.7, p["kopf_drehen"], 0)
    kopf = t(0, 0.5, 14.4)
    gr = 1.08 if zwerg else 0.95 if frau else 1.0

    def k(x, y, z):
        return kopf + K @ (v(x, y, z) * gr)
    m.kegel(t(0, 0, 11), k(0, -0.2, -1), 1.3 if frau else 1.5, 1.3 if frau else 1.5, HAUT)
    m.ell(k(0, 0.3, 0), (1.95 * gr, 2.2 * gr, 2.4 * gr), HAUT, K)
    frisur(m, k, K, tr.get("haar", "kurz"))
    bart(m, k, K, tr.get("bart"))
    if tr.get("tuch"):  # Tuch vor Mund und Nase
        m.ell(k(0, 0.8, -1.3), (2.05, 1.95, 1.35), tr["tuch"], K)
    if tr.get("hut"):
        hut(m, k, K, tr["hut"])
    if tr.get("elf"):
        for s in (1, -1):
            m.horn([k(s * 1.9, 0.1, 0), k(s * 3.1, -0.5, 1.0), k(s * 3.9, -1.2, 2.8)], 0.8, 0.4, HAUT)
    for s in (1, -1):
        m.ell(k(s * 0.95, 2.25, 0.05), (0.5, 0.5, 0.42), AUGE, K)
    # Arme
    oberarm, unterarm = tr.get("aermel", (hemd, hemd))
    handschuh = tr.get("handschuh")
    haende = {}
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * (3.7 if frau else 4.1), 0, 9.9)
        wink = v(*p["hand_" + seite]) * v(br if zwerg else 1, 1, 1) * ka
        ell, hand = gelenk(schulter, becken + wink, 6.0 * ka, 6.2 * ka, norm(v(*p["ell_" + seite])))
        haende[s] = hand
        dick = 1.2 if zwerg else 0.85 if frau else 1.0
        o, u = oberarm, unterarm
        if halb is not None and s < 0 and tr.get("aermel") is None:
            o = u = halb
        weit = tr.get("weite_aermel", 0.0)
        m.kegel(schulter, ell, 1.45 * dick, (1.2 + weit * 0.3) * dick, o)
        m.kegel(ell, ell + (hand - ell) * 0.7, (1.2 + weit * 0.3) * dick, (1.05 + weit) * dick, u)
        m.kegel(ell + (hand - ell) * 0.6, hand - norm(hand - ell) * 0.9, 1.0 * dick, 0.95 * dick, handschuh if handschuh is not None else HAUT if weit == 0 else u)
        if tr.get("armreif"):
            m.ell(ell + (hand - ell) * 0.72, (1.25 * dick, 1.25 * dick, 1.0), tr["armreif"])
        m.ell(hand, (1.1, 1.1, 1.1), HAUT)
        if "schulter" in tr:
            m.ell(schulter + R @ v(s * 0.3, 0, 0.6), (1.95, 2.0, 1.5), tr["schulter"], R)
    if tr.get("fell"):  # Fellkragen
        for i in range(11):
            a = 2 * math.pi * i / 11
            m.ell(t(3.4 * math.sin(a), 2.1 * math.cos(a) - 0.2, 10.6 + 0.3 * (i % 2)), (1.4, 1.3, 1.2), tr["fell"], R)
    if tr.get("kette"):
        for x, z in ((-1.4, 10.0), (-0.8, 9.0), (0, 8.5), (0.8, 9.0), (1.4, 10.0)):
            m.ell(t(x, 2.6 if not frau else 3.0, z), (0.5, 0.4, 0.5), GOLD, R)
    if tr.get("stab") and p.get("stab", True) and waffe not in ("staff", "bow", "bow_arrow"):
        stab(m, haende[1], norm(v(*p.get("stab_richtung", (0.0, 0.06, 1)))), 11.5)
    if waffe:
        waffe_zeichnen(m, waffe, haende[-1], p["klinge"], p, haende[1])
    if p["wunde"]:
        w = p["wunde"]
        for x, z, r in ((0.8, 4.5, 0.9), (1.6, 2.8, 0.8), (1.4, -0.5, 0.8), (1.7, -3.0, 0.7), (1.8, -6.0, 0.7)):
            if 5 - z <= w * 11 and (z > -4 or not zwerg):
                m.ell(t(x, 2.7, z), (r, 0.8, r + 0.3), BLUT, R)
    return m, haende


def stab(m, hand, u, oben):
    """Magierstab mit Kristall"""
    unten = 15.5
    if u[2] > 0.3:
        unten = min(unten, (hand[2] - 0.4) / u[2])
    m.kegel(hand - u * unten, hand + u * oben, 0.55, 0.55, HOLZ)
    m.ell(hand + u * (oben + 0.8), (1.15, 1.15, 1.3), FUNKE)
    m.ell(hand + u * (oben - 0.7), (0.85, 0.85, 0.6), GOLD)


def gerippe(p):
    """Skelett in derselben Pose (Tod der Druidin)"""
    m = Modell()
    becken = v(*p["becken"])
    R = drehung(p["neigen"], p["drehen"], 0)

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    m.ell(t(0, 0, 0), (2.4, 1.3, 1.2), KNOCHEN)
    m.kegel(t(0, -0.3, 0), t(0, -0.3, 12.5), 0.6, 0.6, KNOCHEN)
    for i in range(4):
        z = 5.2 + i * 1.6
        for s in (1, -1):
            m.horn([t(0, -0.6, z), t(s * 3.6, 0, z), t(s * 0.8, 1.9, z - 0.4)], 0.42, 0.42, KNOCHEN)
    m.kegel(t(-3.4, 0, 10.2), t(3.4, 0, 10.2), 0.55, 0.55, KNOCHEN)
    m.ell(t(0, 0.4, 14.6), (1.8, 2.0, 2.1), KNOCHEN)
    m.ell(t(0, 1.0, 13.0), (1.2, 1.3, 0.9), KNOCHEN)
    for s in (1, -1):
        m.ell(t(s * 0.8, 2.2, 14.6), (0.55, 0.5, 0.55), AUGE)
    for s, seite in ((1, "l"), (-1, "r")):
        a = t(s * 3.4, 0, 10.0)
        ell, hand = gelenk(a, becken + v(*p["hand_" + seite]), 5.8, 6.0, norm(v(*p["ell_" + seite])))
        m.kegel(a, ell, 0.6, 0.55, KNOCHEN)
        m.kegel(ell, hand, 0.55, 0.6, KNOCHEN)
        h = becken + v(s * 1.6, 0, -0.8)
        fx, fy, fz = p["fuss_" + seite]
        kn, fu = gelenk(h, v(fx, fy - 0.4, fz + 1.2), 8, 8, norm(v(s * 0.3, 1, 0)))
        m.kegel(h, kn, 0.75, 0.65, KNOCHEN)
        m.kegel(kn, fu, 0.65, 0.6, KNOCHEN)
        m.kegel(fu, fu + v(s * 0.3, 2.2, -0.4), 0.6, 0.55, KNOCHEN)
    return m


# --- Trachten ---------------------------------------------------------------------------------------------------------

TRACHTEN = {
    # Kriegerin: Brustplatte, roter Rock und Umhang, brauner Zopf, runder Helm
    "w_warrior": dict(frau=True, hemd=KETTE, bauch=KETTE, platte=True, aermel=(KETTE, KETTE), handschuh=LEDER, schulter=STAHL, hose=KETTE, schaft=0.2,
                      rock=dict(mat=ROCK, laenge=0.42, saum=GOLD, jede=3, schlitz=True), umhang=dict(laenge=15), haar="zopf", hut="kappe", ausschnitt=False, kragen=KETTE,
                      farben={ROCK: "rot", UMHANG: "dunkelrot", HAAR: "kastanie", STIEFEL: "braun"}),
    # Thorwaler: blosser Oberkoerper mit Fell, gestreifte Hose, roter Bart
    "m_thorwaler": dict(hemd=HAUT, bauch=HAUT, aermel=(HAUT, HAUT), handschuh=LEDER, hose=HOSE, hueften=True, streifen=True, schaft=0.3, schaerpe=LEDER, fell=HUT,
                        haar="lang", bart="lang", farben={HOSE: "blau", ZWEIT: "weiss", HAAR: "fuchs", HUT: "grau", STIEFEL: "leder"}),
    # Thorwalerin: blaue Tunika, Fellkragen, blonde Zoepfe
    "w_thorwaler": dict(frau=True, hemd=HEMD, aermel=(HAUT, HAUT), armreif=GOLD, hose=HOSE, schaft=0.25, fell=UMHANG, haar="zoepfe", hut="stirnband",
                        rock=dict(mat=HEMD, laenge=0.36, saum=ZWEIT, schlitz=True), ausschnitt=False,
                        farben={HEMD: "blau", HOSE: "sand", HAAR: "blond", HUT: "rot", UMHANG: "grau", STIEFEL: "braun"}),
    # Jaeger: Kapuzenumhang, olivgruenes Hemd, Koecher
    "m_hunter": dict(hemd=HEMD, aermel=(HEMD, HEMD), handschuh=LEDER, hose=HOSE, schaft=0.15, rock=dict(mat=HEMD, laenge=0.34), umhang=dict(laenge=13), hut="kapuze", bart="voll",
                     haar="kurz", koecher=True, farben={HEMD: "oliv", HOSE: "sand", UMHANG: "braun", HUT: "braun", HAAR: "dunkel", FEDER: "rot", STIEFEL: "dunkel"}),
    # Jaegerin: gruene Tunika, Pferdeschwanz, Koecher
    "w_hunter": dict(frau=True, hemd=HEMD, aermel=(ZWEIT, ZWEIT), handschuh=LEDER, hose=HOSE, schaft=0.0, rock=dict(mat=HEMD, laenge=0.4, saum=LEDER, schlitz=True), haar="pferdeschwanz",
                     koecher=True, farben={HEMD: "gruen", ZWEIT: "sand", HOSE: "leder", HAAR: "blond", FEDER: "weiss", STIEFEL: "braun"}),
    # Streuner: Schlapphut mit Feder, weisses Hemd, dunkle Weste, gelbe Schaerpe
    "m_rogue": dict(hemd=ZWEIT, bauch=ZWEIT, aermel=(ZWEIT, ZWEIT), weite_aermel=0.35, weste=HEMD, hose=HOSE, hueften=True, schaft=0.1, guertel=ROCK, schnalle=False, hut="schlapphut",
                    haar="kurz", bart="ziege", farben={HEMD: "violett", HOSE: "schwarz", ROCK: "gelb", HUT: "schwarz", FEDER: "rot", HAAR: "dunkel", STIEFEL: "braun"}),
    # Streunerin: rotes Kopftuch, schwarzes Mieder, hohe Stiefel
    "w_rogue": dict(frau=True, hemd=ZWEIT, bauch=HEMD, aermel=(ZWEIT, HAUT), hose=HOSE, hueften=True, schaft=0.0, guertel=HUT, schnalle=False, hut="kopftuch", haar="lang", kette=True,
                    farben={HEMD: "schwarz", HOSE: "leder", HUT: "rot", HAAR: "fuchs", STIEFEL: "dunkel"}),
    # Magier: blaue Robe, Spitzhut, langer weisser Bart, Stab
    "m_mage": dict(hemd=HEMD, aermel=(HEMD, HEMD), weite_aermel=0.75, hose=HEMD, stiefel=LEDER, rock=dict(mat=HEMD, laenge=0.95, weite=1.0, saum=GOLD), guertel=GOLD, schnalle=False,
                   hut="spitzhut", haar="lang", bart="lang", kragen=HEMD, stab=True, farben={HEMD: "blau", HUT: "blau", HAAR: "weiss"}),
    # Magierin: violette Robe, silberner Guertel, schwarzes Haar, Stirnreif
    "w_mage": dict(frau=True, hemd=HEMD, aermel=(HEMD, HEMD), weite_aermel=0.6, hose=HEMD, stiefel=LEDER, rock=dict(mat=HEMD, laenge=0.95, weite=1.0, saum=ZWEIT), guertel=ZWEIT, schnalle=True,
                   hut="reif", haar="lang", farben={HEMD: "violett", ZWEIT: "silber", HAAR: "schwarz"}),
    # Hexer: dunkles Gewand mit gruenem Hemd, wildes schwarzes Haar
    "m_witch": dict(hemd=HEMD, aermel=(HEMD, HAUT), weste=UMHANG, hose=HOSE, hueften=True, schaft=0.35, rock=dict(mat=UMHANG, laenge=0.6, weite=1.4, schlitz=True), haar="wild", bart="ziege", kette=True,
                    farben={HEMD: "gruen", UMHANG: "schwarz", HOSE: "grau", HAAR: "dunkel", STIEFEL: "leder"}),
    # Hexe: grosser Hut, schwarzes Kleid mit violettem Saum, rotes Haar
    "w_witch": dict(frau=True, hemd=HEMD, aermel=(HAUT, HEMD), hose=HAUT, schaft=0.55, rock=dict(mat=HEMD, laenge=0.72, weite=1.4, saum=ZWEIT, jede=2), guertel=ZWEIT, schnalle=False, hut="hexenhut",
                    haar="wild", farben={HEMD: "schwarz", ZWEIT: "violett", HUT: "schwarz", HAAR: "orange", STIEFEL: "violett"}),
    # Druide: gruene Robe, Fellkragen, Geweih
    "m_druid": dict(hemd=HEMD, aermel=(HEMD, HEMD), weite_aermel=0.6, hose=HEMD, stiefel=LEDER, rock=dict(mat=HEMD, laenge=0.93, weite=0.95), fell=UMHANG, hut="geweih", haar="lang", bart="lang",
                    kragen=HEMD, farben={HEMD: "gruen", UMHANG: "braun", HAAR: "kastanie"}),
    # Druidin: erdfarbenes Kleid, gruener Umhang, Blaetterkranz
    "w_druid": dict(frau=True, hemd=HEMD, aermel=(HAUT, HAUT), armreif=GOLD, hose=HAUT, stiefel=LEDER, schaft=0.8, rock=dict(mat=HEMD, laenge=0.88, weite=1.1, saum=LAUB, jede=2), umhang=dict(laenge=20),
                    hut="kranz", haar="lang", farben={HEMD: "sand", UMHANG: "gruen", HAAR: "fuchs", FEDER: "rot"}),
    # Elf: langes blondes Haar, weisse Tunika mit blauem Saum
    "m_elf": dict(elf=True, hemd=ZWEIT, aermel=(ZWEIT, ZWEIT), handschuh=LEDER, hose=HOSE, schaft=0.1, rock=dict(mat=ZWEIT, laenge=0.38, saum=HEMD, schlitz=True), haar="lang", hut="stirnband", umhang=dict(laenge=12),
                  farben={HEMD: "blau", HOSE: "grau", HAAR: "blond", HUT: "blau", UMHANG: "blau", STIEFEL: "braun"}),
    # Elfe: silbernes Haar, tuerkise Tunika
    "w_elf": dict(elf=True, frau=True, hemd=HEMD, aermel=(HAUT, HAUT), armreif=ZWEIT, hose=HOSE, schaft=0.15, rock=dict(mat=HEMD, laenge=0.46, saum=ZWEIT, schlitz=True), haar="lang", hut="stirnband",
                  farben={HEMD: "tuerkis", HOSE: "weiss", HAAR: "silber", HUT: "tuerkis", STIEFEL: "leder"}),
    # Zwerg: orangeroter Riesenbart, Kettenhemd, Lederschuerze, runde Kappe
    "m_dwarf": dict(zwerg=True, hemd=KETTE, bauch=KETTE, schuerze=LEDER, aermel=(KETTE, KETTE), handschuh=LEDER, schulter=STAHL, hose=HOSE, schaft=0.3, rock=dict(mat=KETTE, laenge=0.36), hut="kappe", haar="kurz",
                    bart="zwerg", kragen=KETTE, farben={HOSE: "blau", HAAR: "orange", STIEFEL: "braun"}),
    # Zwergin: gruener Rock, blonde Zoepfe
    "w_dwarf": dict(zwerg=True, frau=True, hemd=HEMD, aermel=(KETTE, KETTE), handschuh=LEDER, hose=HOSE, schaft=0.25, rock=dict(mat=HEMD, laenge=0.5, saum=GOLD, jede=2), haar="zoepfe", hut="stirnband", ausschnitt=False,
                    farben={HEMD: "gruen", HOSE: "leder", HAAR: "blond", HUT: "rot", STIEFEL: "dunkel"}),
    # Gaukler: rot und gelb geteilt, Narrenkappe
    "m_jester": dict(hemd=HEMD, halb=ROCK, hose=HEMD, schaft=1.0, hut="narrenkappe", haar="kurz", kragen=ZWEIT, rock=dict(mat=HEMD, laenge=0.3, saum=GOLD, jede=3), guertel=None,
                     farben={HEMD: "rot", ROCK: "gelb", HUT: "rot", ZWEIT: "gelb", HAAR: "dunkel", STIEFEL: "braun"}),
    # Gauklerin: blau und weiss geteilt, Narrenkappe, kurzer Rock
    "w_jester": dict(frau=True, hemd=HEMD, halb=ROCK, aermel=None, hose=HAUT, schaft=0.5, hut="narrenkappe", haar="pferdeschwanz", rock=dict(mat=HEMD, laenge=0.4, weite=2.2, saum=GOLD, jede=2), guertel=GOLD,
                     schnalle=False, farben={HEMD: "violett", ROCK: "gelb", HUT: "violett", ZWEIT: "gelb", HAAR: "fuchs", STIEFEL: "violett"}),
}
# Die dritten Figuren: andere Umrisse als das Original und die zweiten
TRACHTEN_3 = {
    # Ritter: geschlossener Topfhelm mit rotem Busch, weisser Waffenrock, schwarzer Umhang
    "m_warrior": dict(hemd=KETTE, bauch=ROCK, schuerze=ROCK, aermel=(KETTE, STAHL), handschuh=STAHL, schulter=STAHL, hose=KETTE, stiefel=STAHL, schaft=0.05, schaerpe=FEDER,
                      rock=dict(mat=ROCK, laenge=0.5, saum=FEDER, jede=2, schlitz=True), umhang=dict(laenge=21), hut="topfhelm", haar="glatze", kragen=KETTE,
                      farben={ROCK: "weiss", UMHANG: "schwarz", FEDER: "rot"}),
    # Ritterin: ganz in Platte, blondes kurzes Haar, tuerkiser Schurz
    "w_warrior": dict(frau=True, hemd=STAHL, bauch=KETTE, platte=True, aermel=(STAHL, STAHL), handschuh=STAHL, schulter=STAHL, hose=STAHL, stiefel=STAHL, schaft=0.0, ausschnitt=False, kragen=GOLD,
                      rock=dict(mat=ROCK, laenge=0.34, saum=GOLD, jede=2), haar="bob", hut="reif", farben={ROCK: "tuerkis", HAAR: "blond"}),
    # Thorwaler: Glatze und schwarzer Bart, Baerenfell ueber den Schultern, rote Hose
    "m_thorwaler": dict(hemd=HEMD, aermel=(HAUT, HAUT), armreif=GOLD, hose=HOSE, schaft=0.2, rock=dict(mat=HEMD, laenge=0.3, saum=UMHANG), umhang=dict(laenge=17, zottig=1.3), fell=UMHANG, kette=True,
                        haar="glatze", bart="lang", farben={HEMD: "oliv", HOSE: "dunkelrot", BART: "schwarz", UMHANG: "braun", STIEFEL: "leder"}),
    # Thorwalerin: Fluegelhelm, rote Zoepfe, Lederpanzer, weisser Pelz
    "w_thorwaler": dict(frau=True, hemd=LEDER, aermel=(HAUT, HAUT), handschuh=ZWEIT, hose=HOSE, schaft=0.1, fell=ZWEIT, haar="zoepfe", hut="fluegelhelm", ausschnitt=False, schulter=STAHL,
                        rock=dict(mat=LEDER, laenge=0.3, saum=STAHL, jede=2), farben={LEDER: "leder", HOSE: "grau", HAAR: "fuchs", STIEFEL: "dunkel"}),
    # Jaeger: Wolfsfell mit Kopf als Kapuze
    "m_hunter": dict(hemd=HEMD, aermel=(HEMD, HAUT), handschuh=LEDER, hose=HOSE, schaft=0.2, rock=dict(mat=HEMD, laenge=0.36, schlitz=True), umhang=dict(laenge=16, zottig=1.1), fell=UMHANG, hut="wolf",
                     haar="lang", bart="voll", kette=False, farben={HEMD: "leder", HOSE: "oliv", UMHANG: "grau", HUT: "grau", HAAR: "dunkel", STIEFEL: "braun"}),
    # Jaegerin: breiter Hut, rostrote Tunika, kurzer Umhang, dunkler Zopf
    "w_hunter": dict(frau=True, hemd=HEMD, aermel=(HEMD, HEMD), handschuh=LEDER, hose=HOSE, schaft=0.0, rock=dict(mat=HEMD, laenge=0.34, saum=LEDER, schlitz=True), umhang=dict(laenge=9), haar="zopf", hut="krempe",
                     ausschnitt=False, bandelier=LEDER, farben={HEMD: "orange", HOSE: "sand", UMHANG: "oliv", HUT: "oliv", ZWEIT: "gelb", HAAR: "dunkel", STIEFEL: "braun"}),
    # Streuner: vermummt, schwarze Kapuze, Wurfmesser am Riemen
    "m_rogue": dict(hemd=HEMD, aermel=(HEMD, HEMD), handschuh=LEDER, hose=HOSE, schaft=0.0, rock=dict(mat=HEMD, laenge=0.3, schlitz=True), umhang=dict(laenge=18), hut="kapuze", tuch=ROCK, bandelier=LEDER, guertel=ROCK,
                    schnalle=False, haar="kurz", farben={HEMD: "grau", HOSE: "schwarz", UMHANG: "schwarz", HUT: "schwarz", ROCK: "dunkelrot", STIEFEL: "dunkel"}),
    # Streunerin: gruenes Barett mit Feder, gruener Rock, weisse Hose, kurzes schwarzes Haar
    "w_rogue": dict(frau=True, hemd=ZWEIT, bauch=HEMD, weste=HEMD, aermel=(HEMD, ZWEIT), weite_aermel=0.3, hose=HOSE, schaft=0.0, rock=dict(mat=HEMD, laenge=0.36, weite=1.3, saum=GOLD, jede=2, schlitz=True), haar="bob", hut="barett",
                    guertel=LEDER, farben={HEMD: "gruen", ZWEIT: "weiss", HOSE: "sand", HUT: "gruen", FEDER: "gelb", HAAR: "schwarz", STIEFEL: "braun"}),
    # Magier aus dem Sueden: Turban, goldgelbe Robe, schwarzer Bart, Stab
    "m_mage": dict(hemd=HEMD, aermel=(HEMD, HEMD), weite_aermel=0.7, weste=UMHANG, hose=HEMD, stiefel=LEDER, rock=dict(mat=HEMD, laenge=0.95, weite=0.9, saum=UMHANG), guertel=UMHANG, schnalle=True, hut="turban", haar="kurz",
                   bart="lang", kragen=HEMD, stab=True, farben={HEMD: "gelb", UMHANG: "dunkelrot", HUT: "weiss", FEDER: "tuerkis", HAAR: "schwarz"}),
    # Magierin: weisse Robe mit blauem Mantel, hochgestecktes blondes Haar, Stab
    "w_mage": dict(frau=True, hemd=HEMD, aermel=(HEMD, HEMD), weite_aermel=0.7, hose=HEMD, stiefel=LEDER, rock=dict(mat=HEMD, laenge=0.95, weite=0.95, saum=GOLD), guertel=GOLD, schnalle=False, umhang=dict(laenge=22),
                   schulter=UMHANG, haar="dutt", stab=True, farben={HEMD: "weiss", UMHANG: "blau", HAAR: "blond"}),
    # Hexer: breiter schwarzer Hut, Rabenfedern um die Schultern, violette Weste
    "m_witch": dict(hemd=ZWEIT, bauch=HEMD, weste=HEMD, aermel=(ZWEIT, ZWEIT), weite_aermel=0.3, hose=HOSE, hueften=True, schaft=0.1, umhang=dict(laenge=15, zottig=1.2), fell=UMHANG, hut="krempe", haar="lang", kette=True,
                    guertel=ROCK, farben={HEMD: "violett", ZWEIT: "dunkelrot", HOSE: "schwarz", UMHANG: "schwarz", HUT: "schwarz", ROCK: "orange", HAAR: "silber", STIEFEL: "dunkel"}),
    # Kraeuterhexe: orangefarbenes Kopftuch, graues Haar, gruenes Kleid mit heller Schuerze
    "w_witch": dict(frau=True, hemd=HEMD, aermel=(ZWEIT, ZWEIT), weite_aermel=0.2, hose=HAUT, schaft=0.55, schuerze=ZWEIT, rock=dict(mat=HEMD, laenge=0.78, weite=1.5, saum=ROCK, jede=2), hut="kopftuch", haar="lang", ausschnitt=False,
                    tasche=LEDER, kette=True, farben={HEMD: "oliv", ZWEIT: "sand", HUT: "orange", ROCK: "orange", HAAR: "grau", STIEFEL: "braun"}),
    # Druide: Widderschaedel auf dem Kopf, schwarzgraue Robe, Knochenkette
    "m_druid": dict(hemd=HEMD, aermel=(HEMD, HAUT), armreif=KNOCHEN, hose=HEMD, stiefel=LEDER, rock=dict(mat=HEMD, laenge=0.93, weite=0.95, saum=LAUB, jede=3), schaerpe=KNOCHEN, fell=UMHANG, hut="schaedel", haar="lang", bart="lang",
                    kragen=HEMD, farben={HEMD: "schwarz", UMHANG: "braun", HUT: "braun", HAAR: "grau"}),
    # Druidin: Kleid aus Blaettern, Geweih, wildes dunkles Haar
    "w_druid": dict(frau=True, hemd=LAUB, aermel=(HAUT, HAUT), armreif=LEDER, hose=HAUT, stiefel=HAUT, schaft=1.0, rock=dict(mat=LAUB, laenge=0.5, weite=1.6, saum=HEMD, jede=2), umhang=dict(laenge=16, zottig=0.8, bunt=LAUB), hut="geweih",
                    haar="lang", guertel=LEDER, schnalle=False, farben={HEMD: "orange", UMHANG: "oliv", HAAR: "dunkel"}),
    # Elf: schwarzes Haar im Zopf, violette Tunika mit Silber
    "m_elf": dict(elf=True, hemd=HEMD, aermel=(HEMD, HEMD), handschuh=ZWEIT, hose=HOSE, schaft=0.0, rock=dict(mat=HEMD, laenge=0.5, weite=1.2, saum=ZWEIT, schlitz=True), schulter=ZWEIT, guertel=ZWEIT, haar="pferdeschwanz", hut="reif",
                  koecher=True, farben={HEMD: "violett", ZWEIT: "silber", HOSE: "schwarz", HAAR: "schwarz", STIEFEL: "grau", FEDER: "weiss"}),
    # Elfe aus dem Eis: weisser Pelz, hellblaues Kleid, blonder Zopf
    "w_elf": dict(elf=True, frau=True, hemd=HEMD, aermel=(HEMD, HEMD), handschuh=ZWEIT, hose=HOSE, schaft=0.0, rock=dict(mat=HEMD, laenge=0.42, saum=ZWEIT), fell=ZWEIT, umhang=dict(laenge=14, mat=ZWEIT, zottig=0.7), ausschnitt=False, haar="zopf",
                  hut="pelzmuetze", farben={HEMD: "hellblau", HOSE: "grau", HAAR: "blond", HUT: "hellblau", STIEFEL: "weiss"}),
    # Zwerg: Hoernerhelm, schwarzer Bart, rote Ruestung mit Goldguertel
    "m_dwarf": dict(zwerg=True, hemd=HEMD, platte=True, aermel=(HEMD, HAUT), armreif=GOLD, hose=HOSE, schaft=0.2, rock=dict(mat=HEMD, laenge=0.4, saum=GOLD, jede=2), guertel=GOLD, fell=UMHANG, hut="hoernerhelm", haar="kurz", bart="zwerg",
                    farben={HEMD: "violett", HOSE: "schwarz", UMHANG: "grau", HAAR: "schwarz", STIEFEL: "dunkel"}),
    # Zwergin: Platte ueber blauem Kleid, brauner Haarknoten, Fellkragen
    "w_dwarf": dict(zwerg=True, frau=True, hemd=HEMD, platte=True, aermel=(HEMD, HEMD), handschuh=LEDER, schulter=STAHL, hose=HOSE, schaft=0.1, rock=dict(mat=HEMD, laenge=0.75, weite=1.2, saum=ZWEIT), haar="dutt", ausschnitt=False,
                    guertel=LEDER, fell=UMHANG, farben={HEMD: "blau", ZWEIT: "gelb", HOSE: "braun", HAAR: "fuchs", UMHANG: "sand", STIEFEL: "braun"}),
    # Gaukler: Rauten in Schwarz und Weiss, lange Zipfelmuetze
    "m_jester": dict(hemd=ZWEIT, rauten=HEMD, hose=HEMD, streifen=True, aermel=(HEMD, ZWEIT), schaft=0.9, hut="zipfel", haar="kurz", kragen=ZWEIT, rock=dict(mat=HEMD, laenge=0.26, saum=ROCK, jede=2), guertel=ROCK, schnalle=False,
                     farben={HEMD: "blau", ZWEIT: "weiss", HUT: "blau", ROCK: "rot", HAAR: "fuchs", STIEFEL: "rot"}),
    # Taenzerin: weite tuerkise Hose, rotes Wams, langer schwarzer Pferdeschwanz, Goldschmuck
    "w_jester": dict(frau=True, hemd=HEMD, aermel=(ZWEIT, ZWEIT), weite_aermel=0.55, armreif=GOLD, hose=HOSE, hueften=True, pluder=GOLD, schaft=0.8, rock=dict(mat=ROCK, laenge=0.2, saum=GOLD), guertel=GOLD, haar="pferdeschwanz", hut="reif",
                     kette=True, farben={HEMD: "rot", ZWEIT: "orange", HOSE: "tuerkis", ROCK: "rot", HAAR: "schwarz", STIEFEL: "gelb"}),
}


def tracht(fig):
    """Tracht einer Figur nach ihrem Namen, z. B. „m_mage_3“"""
    return (TRACHTEN_3 if fig.endswith("_3") else TRACHTEN)[fig[:-2]]


for _name, _tracht in TRACHTEN.items():
    if "aermel" in _tracht and _tracht["aermel"] is None:
        del _tracht["aermel"]
