"""Kampffiguren Baer (bear) und Borkenbaer (bark_bear): eigene Grafik, kein Originalmaterial.

Ein Modell, zwei Felle (Vorbild fuer Farben und Haltung: die Bilder der Ereignisse auf den Abschnitten 66 und 198). Zeichnen
und Ablegen stehen in tools/figur3d.py. Animationen und Bildmarken wie bei den Raubkatzen des Originals; 2 x 2 Felder,
Bezugspunkt = Mitte dieser vier Felder.

    python tools/baer_grafik.py                  alle Bilder und <name>.json nach godot/assets/eigen/fight/iso_chars/<name>/
                                                 (danach Godot --import und res://tools/BuildOwnFigures.tscn)
    python tools/baer_grafik.py --gif            zusaetzlich die Vorschauen screens/baer_animationen.gif, borkenbaer_...
    python tools/baer_grafik.py --nur-gif        nur die Vorschauen aus den vorhandenen Bildern
    python tools/baer_grafik.py --probe a.png    nur ein Kontaktbogen einiger Posen (zum Einstellen)
"""
import argparse
import functools
import math

import numpy as np
from PIL import Image

import figur3d
from figur3d import BLICKE, FELD, Modell, Stil, aura, blitzband, drehung, gelenk, norm, v

W, H = 176, 160  # Zeichenflaeche in Pixeln
OX, OY = 88, 112  # Bezugspunkt (Mitte der vier Felder) darin

GROSS = 1.32  # Modell -> Figur
FELL, BAUCH, SCHNAUZE, KRALLE, AUGE, NASE, MAUL, ZAHN, BLITZ = range(9)


def stil(fell, bauch, schnauze, rau):
    return Stil(W, H, OX, OY, [
        {"farben": fell, "rau": rau, "glanz": 0.04},
        {"farben": bauch, "rau": rau, "glanz": 0.02, "zugabe": -0.04},
        {"farben": schnauze, "rau": rau * 0.4, "zugabe": 0.08},
        {"farben": ["716151", "b2a28a", "e3d7be", "ffffff"], "gewicht": 1.1, "zugabe": -0.05, "ohne_rand": True},
        {"farben": ["100400", "200800"], "gewicht": 6.0},
        {"farben": ["080404", "181010", "413028"], "gewicht": 2.4},
        {"farben": ["300000", "710000", "a22018"], "gewicht": 1.4},
        {"farben": ["b2a28a", "e3d7be", "ffffff"], "gewicht": 2.6},
        {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
    ], falten=0.6)


FIGUREN = {
    "bear": ("baer_animationen.gif", stil(
        ["1c0800", "300c00", "491800", "612400", "793410", "924920", "aa6130", "c37d49", "db9a65"],
        ["180800", "280c00", "3d1400", "512000", "652c0c", "793c18"],
        ["41200c", "6d3c1c", "926138", "b28255", "d3a67d"], 0.12)),
    "bark_bear": ("borkenbaer_animationen.gif", stil(
        ["0c0800", "1c1000", "301c08", "452c10", "5d4120", "755534", "8e6d49", "aa8a65", "c7aa86"],
        ["0c0804", "1c1408", "2c2010", "3d2c18", "4d3c24", "615138"],
        ["2c2008", "594120", "826541", "a68a61", "c7ae86"], 0.19)),
}

# Alle Pfoten in Weltkoordinaten; neigen < 0 richtet den Rumpf auf
GRUND = dict(
    wurzel=0.0, becken=(0.0, -12.0, 17.0), neigen=0.0, drehen=0.0, kippen=0.0,
    vorn_l=(7.5, 8.5, 0.0), vorn_r=(-7.5, 5.5, 0.0), hinten_l=(7.5, -15.0, 0.0), hinten_r=(-7.5, -11.0, 0.0),
    kopf_neigen=12.0, kopf_drehen=0.0, maul=0.15, kopf_hoch=0.0,
)
misch = functools.partial(figur3d.misch, GRUND)


def pfote(m, ort, vor, hoch, gross, seite):
    """Tatze mit fuenf Krallen; `vor` = Richtung der Zehen, `hoch` = Ruecken der Tatze"""
    quer = norm(np.cross(vor, hoch))
    m.ell(ort + vor * 1.0, (gross, gross, gross * 0.85), FELL)
    for f in (-1, -0.5, 0, 0.5, 1):
        z = ort + vor * (gross * 0.9 + 0.5 * (1 - abs(f))) + quer * f * gross * 0.75 - hoch * gross * 0.25
        m.ell(z, (1.25, 1.25, 1.15), FELL)
        m.horn([z + vor * 0.8 + hoch * 0.3, z + vor * 1.9 + hoch * 0.2, z + vor * 2.7 - hoch * 1.0], 0.42, 0.2, KRALLE)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    weg = v(0, p["wurzel"], 0)
    becken = v(*p["becken"]) + weg
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)

    # Rumpf: breites Hinterteil, haengender Bauch, Buckel ueber den Schultern
    m.ell(t(0, -0.5, 0.8), (8.8, 9.0, 8.6), FELL, R)
    m.ell(t(0, 7, 0.4), (9.4, 9.5, 8.8), FELL, R)
    m.ell(t(0, 14, 0.8), (9.0, 9.0, 9.0), FELL, R)
    m.ell(t(0, 7.5, -3.6), (7.4, 11.5, 6.0), BAUCH, R)
    m.ell(t(0, 16.5, 6.0), (6.6, 7.0, 5.6), FELL, R)
    m.ell(t(0, 19.5, -1.5), (6.8, 5.2, 6.8), FELL, R)
    m.ell(t(0, -8.6, 3.0), (1.6, 1.9, 1.9), FELL, R)  # Stummelschwanz
    for s in (1, -1):
        m.ell(t(s * 5.5, -1.0, -0.5), (4.6, 6.6, 7.4), FELL, R)
        m.ell(t(s * 6.6, 15.5, 1.0), (4.0, 5.2, 7.2), FELL, R)

    # Kopf
    K = drehung(p["neigen"] * 0.25 + p["kopf_neigen"], p["drehen"] + p["kopf_drehen"], p["kippen"] * 0.6)
    kopf0 = t(0, 24.0, 6.0) + K @ v(0, 3.5, 0) + v(0, 0, p["kopf_hoch"])

    def k(x, y, z):
        return kopf0 + K @ v(x, y, z) * 1.1

    m.kegel(t(0, 17, 2.5), k(0, -1.5, -0.4), 7.4, 5.4, FELL)
    m.ell(k(0, 0, 0.6), (6.2, 5.9, 5.5), FELL, K)
    auf = p["maul"]
    m.ell(k(0, 5.6, -0.7), (3.3, 5.0, 2.4), SCHNAUZE, K)
    m.ell(k(0, 3.6, 1.0), (2.9, 3.6, 2.4), FELL, K)
    m.ell(k(0, 9.8, 0.3), (1.6, 1.1, 1.2), NASE, K)
    m.ell(k(0, 5.4, -2.4 - 0.9 * auf), (2.3, 3.9, 0.5 + 1.5 * auf), MAUL, K)
    m.ell(k(0, 4.8 - 0.8 * auf, -3.1 - 2.9 * auf), (2.5, 4.0, 1.2), SCHNAUZE, K)
    for s in (1, -1):
        m.ell(k(s * 4.3, -1.6, 5.0), (2.2, 1.2, 2.3), FELL, K)
        m.ell(k(s * 4.3, -0.7, 4.9), (1.2, 0.7, 1.3), BAUCH, K)
        m.ell(k(s * 4.2, 0.2, -1.8), (2.6, 3.6, 3.0), FELL, K)  # Backen
        m.ell(k(s * 2.6, 4.5, 2.4), (0.85, 0.8, 0.8), AUGE, K)
        if auf > 0.3:
            m.horn([k(s * 1.7, 8.2, -1.6), k(s * 1.7, 8.4, -2.8), k(s * 1.6, 8.2, -4.0)], 0.75, 0.3, ZAHN)
            u = -2.7 - 2.6 * auf
            m.horn([k(s * 1.6, 7.6 - auf, u), k(s * 1.7, 7.9 - auf, u + 1.1), k(s * 1.6, 7.8 - auf, u + 2.2)], 0.7, 0.3, ZAHN)

    # Vorderbeine: Schulter - Ellbogen (nach hinten) - Tatze
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * 6.8, 16.0, -1.0)
        ziel = v(*p["vorn_" + seite]) + v(0, 0, 3.0)
        frei = min(1.0, max(0.0, (ziel[2] - 8.0) / 10.0))  # erhoben: die Tatze folgt dem Unterarm
        hin = norm(R @ v(s * 0.35, -1, -0.5 * frei))
        ell, hand = gelenk(schulter, ziel, 10.0, 10.0, hin)
        m.muskel(schulter, ell, 5.8, 5.6, 4.7, FELL)
        m.muskel(ell, hand, 4.7, 4.8, 3.9, FELL, bauch=0.35)
        u = norm(hand - ell)
        flach = norm(R @ v(0, 1, 0) * v(1, 1, 0) + v(0, 1e-3, 0))
        vor = norm(flach * (1 - frei) + u * frei)
        hoch = v(0, 0, 1) * (1 - frei) - hin * frei
        hoch = norm(hoch - vor * np.dot(hoch, vor))
        pfote(m, hand + (v(0, 0, -0.6) if frei == 0 else u * 1.5), vor, hoch, 3.6, s)

    # Hinterbeine: Knie nach vorn, Sohle flach am Boden
    Rb = drehung(0, p["drehen"] * 0.5, 0)
    for s, seite in ((1, "l"), (-1, "r")):
        huefte = becken + R @ v(s * 5.6, -1.0, -1.0)
        knoechel = v(*p["hinten_" + seite]) + v(0, 0, 3.4)
        vor = Rb @ norm(v(s * 0.15, 1, 0))
        knie, knoechel = gelenk(huefte, knoechel, 10.0, 9.5, norm(v(s * 0.35, 1, 0.15)))
        m.muskel(huefte, knie, 6.6, 6.6, 5.0, FELL, bauch=0.35)
        m.muskel(knie, knoechel, 5.0, 4.4, 3.6, FELL, bauch=0.3)
        ballen = knoechel + vor * 3.6 - v(0, 0, 1.0)
        m.kegel(knoechel - vor * 0.8 - v(0, 0, 0.8), ballen, 2.7, 3.0, FELL)
        pfote(m, ballen, vor, v(0, 0, 1), 3.2, s)
    # Fellmuster je Teil versetzen, sonst wiederholt es sich auf jeder Kugel
    for i, (mitte, _, _) in enumerate(m.teile):
        m.fell[i] = R.T @ (mitte - becken)
    m.teile = [(mitte * GROSS, achsen * GROSS, mat) for mitte, achsen, mat in m.teile]
    return m


# --- Animationen ------------------------------------------------------------------------------------------------------

def gang(weg, gesamt):
    """Pose nach `weg` Feldern: Diagonalpaare im Wechsel, stehende Tatzen bleiben am Boden"""
    def tritt(plan):
        ort = 0.0
        for von, bis, ziel in plan:
            if weg >= bis:
                ort = ziel
            elif weg > von:
                t = (weg - von) / (bis - von)
                return ort + (ziel - ort) * t, 4.0 * math.sin(math.pi * t)
        return ort, 0.0
    if gesamt == 1:
        a, b = tritt([(0, 0.55, 1.0)]), tritt([(0.45, 1.0, 1.0)])
    else:
        a, b = tritt([(0, 0.7, 1.2), (1.35, 2.0, 2.0)]), tritt([(0.65, 1.4, 2.0)])
    feld = FELD / GROSS
    d = dict(wurzel=weg * feld, becken=(0.0, -12.0, 16.6 + 0.12 * (a[1] + b[1])), drehen=(a[0] - b[0]) * 5,
             kippen=(a[1] - b[1]) * 0.6, kopf_neigen=16.0, kopf_drehen=(b[0] - a[0]) * 6)
    for name, (ort, hoch) in (("vorn_r", a), ("hinten_l", a), ("vorn_l", b), ("hinten_r", b)):
        x, y, _ = GRUND[name]
        d[name] = (x, y + ort * feld, hoch)
    return d


STAND_H = dict(hinten_l=(8.0, -7.0, 0), hinten_r=(-8.0, -5.0, 0))
AUFRECHT = dict(STAND_H, becken=(0, -6, 17.5), neigen=-74, kopf_neigen=14, maul=0.9,
                vorn_l=(13, 11, 27), vorn_r=(-13, 11, 27))
HALB = dict(STAND_H, becken=(0, -9, 16.5), neigen=-36, kopf_neigen=6, maul=0.5, vorn_l=(8, 13, 13), vorn_r=(-8, 13, 15))
RECHTS_HOCH = dict(AUFRECHT, drehen=-22, neigen=-78, vorn_r=(-19, 3, 48), vorn_l=(13, 13, 25), kopf_drehen=20, maul=1.0)
RECHTS_HIEB = dict(AUFRECHT, drehen=28, neigen=-52, becken=(0, -4, 16), vorn_r=(1, 27, 17), vorn_l=(14, 6, 27),
                   kopf_drehen=-22, maul=1.0)
LINKS_HIEB = dict(AUFRECHT, drehen=-28, neigen=-46, becken=(0, -3, 16), vorn_l=(-1, 28, 15), vorn_r=(-14, 6, 24),
                  kopf_drehen=22, maul=1.0)
GEDUCKT = dict(becken=(0, -14, 14.5), neigen=6, vorn_l=(8.5, 7, 0), vorn_r=(-8.5, 5, 0), kopf_neigen=24, kopf_hoch=-3, maul=0.5)
DECKUNG = dict(HALB, neigen=-50, becken=(0, -10, 16), vorn_l=(4, 12, 24), vorn_r=(-6, 14, 26), kopf_neigen=22, maul=0.6,
               kopf_drehen=14)
ZUSAMMEN = dict(becken=(0, -12, 12.0), neigen=8, vorn_l=(10, 12, 0), vorn_r=(-10, 10, 0), kopf_neigen=30, kopf_hoch=-5, maul=0.7)
LIEGT = dict(becken=(0, -12, 12.0), neigen=0, vorn_l=(5, 13, 1), vorn_r=(-5, 9, 1), hinten_l=(6, -9, -3),
             hinten_r=(-6, -15, -3), kopf_neigen=8, kopf_hoch=-1, maul=0.5)


def gerollt(m, grad):
    """Ganze Figur auf die rechte Seite rollen (Grad), ohne im Boden zu versinken"""
    r = drehung(0, 0, -grad)
    teile = [(r @ (mitte - v(0, 0, 12 * GROSS)), r @ achsen, mat) for mitte, achsen, mat in m.teile]
    tief = min(mitte[2] - np.linalg.norm(achsen[2]) for mitte, achsen, _ in teile)
    m.teile = [(mitte - v(0, 0, tief), achsen, mat) for mitte, achsen, mat in teile]
    return m


def spuren(m, seite):
    """Helle Wischspuren der Krallen beim Prankenhieb"""
    s = 1 if seite == "l" else -1
    for i in (-1, 0, 1):
        a, b, c = v(s * (26 + i), 18 + i, 60 + i * 4), v(s * (22 + i * 3), 39 + i, 45 + i * 3), v(-s * 1, 40 + i * 2, 24 - i * 4)
        m.horn([c, b, a], 0.9, 0.2, KRALLE)


def sterben(i):
    """13 Bilder: Aufbaeumen, Taumeln, Zusammenbrechen, auf die Seite rollen, still liegen"""
    if i < 6:
        return koerper([misch({}, HALB, 0.5), HALB, misch(HALB, AUFRECHT, 0.75),
                        dict(misch(HALB, AUFRECHT, 0.75), kippen=-9, kopf_neigen=-14), misch(HALB, ZUSAMMEN, 0.55), ZUSAMMEN][i])
    return gerollt(koerper(misch(ZUSAMMEN, LIEGT, min(1, (i - 5) / 3))), [22, 50, 82, 76, 84, 84, 84][i - 6])


def male(fell, auftrag):
    anim, blick, i, _ = auftrag
    zeichne = functools.partial(figur3d.zeichne, stil=FIGUREN[fell][1])
    if anim in ("stand", "petrified"):
        return zeichne(koerper({}), blick, grau=anim == "petrified")
    if anim in ("die", "corpse"):
        return zeichne(sterben(12 if anim == "corpse" else i), "sw")
    if anim in ("step", "double_step"):
        return zeichne(koerper(gang((i + 1) / 3, 1 if anim == "step" else 2)), blick)
    if anim == "parry":
        return zeichne(koerper([misch({}, GEDUCKT, 0.6), DECKUNG, misch(DECKUNG, GEDUCKT, 0.35), GEDUCKT][i]), blick)
    if anim == "attack":
        m = koerper([HALB, misch(HALB, RECHTS_HOCH, 0.75), RECHTS_HOCH, RECHTS_HIEB, LINKS_HIEB, misch({}, HALB, 0.5)][i])
        if i in (3, 4):
            spuren(m, "r" if i == 3 else "l")
        return zeichne(m, blick)
    m = koerper([misch({}, HALB, 0.6), GEDUCKT, HALB, misch({}, GEDUCKT, 0.5)][i])
    blitzband(m, i * 1.7, 20 + i, BLITZ, radius=25, hoch=42, unten=5, mitte=2)
    return aura(*zeichne(m, blick), [3, 4.5, 4, 3][i], 40 + i)


def portrait(fell):
    """Kopf und Schultern des aufgerichteten Tiers von Suedwesten"""
    bild, deckung = figur3d.zeichne(koerper(dict(AUFRECHT, maul=0.7)), "sw", FIGUREN[fell][1])
    return bild, deckung, *PORTRAIT


PORTRAIT = (72, 46)


def probe(datei):
    posen = [({}, b) for b in BLICKE] + [(gang(2 / 3, 1), "sw"), (HALB, "sw"), (RECHTS_HOCH, "sw"), (RECHTS_HIEB, "sw"),
                                         (LINKS_HIEB, "se"), (DECKUNG, "se"), (ZUSAMMEN, "sw"), (None, "sw")]
    tafel = Image.new("RGB", (4 * 420, 4 * 420), (84, 70, 48))
    for i, (pose, b) in enumerate(posen):
        m = sterben(12) if pose is None else koerper(pose)
        f, d = figur3d.zeichne(m, b, FIGUREN["bark_bear" if i in (6, 12, 13, 15) else "bear"][1])
        im = Image.fromarray(np.dstack([f, d * 255]).astype(np.uint8), "RGBA").crop((28, 24, 148, 144)).resize((420, 420), 0)
        tafel.paste(im, ((i % 4) * 420, (i // 4) * 420), im)
    tafel.save(datei)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--probe")
    p.add_argument("--gif", action="store_true")
    p.add_argument("--nur-gif", action="store_true")
    a = p.parse_args()
    if a.probe:
        probe(a.probe)
    else:
        for name, (gif, st) in FIGUREN.items():
            if not a.nur_gif:
                figur3d.erzeuge(name, figur3d.bilder(6, 13, {3: 12}, 0), functools.partial(male, name), st, 36,
                                "Eigene Grafik (tools/baer_grafik.py); Bezugspunkt = Mitte der 2 x 2 Felder", portrait(name))
            if a.gif or a.nur_gif:
                figur3d.vorschau(name, gif)
