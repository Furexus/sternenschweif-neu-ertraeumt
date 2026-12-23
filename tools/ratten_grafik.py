"""Kampffigur Rattenmeute (rat_pack): drei Ratten auf einem Feld; eigene Grafik, kein Originalmaterial. Bezugspunkt = Mitte des
Felds.

    python tools/ratten_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, norm, skaliert, v

GROSS = 1.18
GRAU, BRAUN, DUNKEL, BAUCH, HAUT, AUGE, ZAHN, MAUL, BLITZ = range(9)
STIL = Stil(116, 96, 58, 64, [
    {"farben": ["100c10", "241f24", "3c363c", "595155", "797171", "9e9692", "beb6ae"], "rau": 0.12, "glanz": 0.05},
    {"farben": ["140c04", "2c1c10", "49301c", "69492c", "8a6541", "aa865d"], "rau": 0.12, "glanz": 0.05},
    {"farben": ["040404", "101014", "202024", "343438", "4d4d51", "6d6d71"], "rau": 0.12, "glanz": 0.08},
    {"farben": ["59493c", "8a7561", "b29e86", "d3c3aa"], "rau": 0.06},
    {"farben": ["714141", "a26561", "cb8e86", "ebb6aa"], "gewicht": 2.2, "zugabe": 0.06},
    {"farben": ["d31000", "ff5130"], "gewicht": 2.6, "leuchtet": True},
    {"farben": ["ebe3b2", "ffffe3"], "gewicht": 3.0, "ohne_rand": True},
    {"farben": ["410408", "821018"], "gewicht": 1.8},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.7)

# Platz, Blickwinkel und Fell der drei Ratten
MEUTE = ((v(-4.6, 3.4, 0), 10, GRAU), (v(4.6, 1.0, 0), -9, BRAUN), (v(-1.0, -5.6, 0), 2, DUNKEL))
GRUND = dict(weg=0.0, hoch=0.0, quer=0.0, neigen=0.0, drehen=0.0, maul=0.0, kopf_neigen=6.0, kopf_drehen=0.0, lauf=-1.0, rolle=0.0, schwanz=0.0)
misch = functools.partial(figur3d.misch, GRUND)


def ratte(m, platz, winkel, fell, pose):
    p = dict(GRUND)
    p.update(pose)
    teil = Modell()
    W = drehung(0, winkel + p["drehen"], 0)
    R = drehung(p["neigen"], 0, 0)
    mitte = v(0, -2.2, 3.6)

    def t(x, y, z):
        return mitte + R @ v(x, y, z)
    teil.ell(t(0, -1.2, 0.2), (3.1, 3.8, 3.1), fell, R)
    teil.ell(t(0, 2.0, 0.0), (2.6, 3.4, 2.6), fell, R)
    teil.ell(t(0, 0.4, -1.4), (2.2, 4.2, 1.7), BAUCH, R)
    K = drehung(p["kopf_neigen"] + p["neigen"] * 0.5, p["kopf_drehen"], 0)
    kopf = t(0, 5.4, 0.9)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    teil.ell(k(0, 0.2, 0), (2.0, 2.4, 1.9), fell, K)
    teil.kegel(k(0, 1.2, -0.2), k(0, 4.6, -0.9), 1.6, 0.7, fell)
    teil.ell(k(0, 5.0, -0.8), (0.6, 0.5, 0.5), HAUT, K)
    auf = p["maul"]
    if auf > 0.1:
        teil.ell(k(0, 3.0, -1.3 - 0.4 * auf), (0.9, 1.6, 0.3 + 0.8 * auf), MAUL, K)
        teil.kegel(k(0, 1.4, -1.4 - 0.4 * auf), k(0, 3.4, -1.5 - 1.5 * auf), 0.9, 0.5, BAUCH)
        teil.kegel(k(0, 4.4, -1.2), k(0, 4.3, -2.0 - 0.6 * auf), 0.55, 0.35, ZAHN)
    for s in (1, -1):
        teil.ell(k(s * 1.6, -0.4, 1.8), (0.95, 0.5, 1.1), HAUT, K)
        teil.ell(k(s * 1.35, 1.8, 0.6), (0.42, 0.5, 0.42), AUGE, K)
    # nackter Schwanz
    a, s = t(0, -4.4, -0.8), p["schwanz"]
    teil.horn([a, v(a[0] + 2.4 + s, a[1] - 4.5, 0.9), v(a[0] - 1.6 + 1.5 * s, a[1] - 8.2, 0.7)], 0.85, 0.42, HAUT)
    # Beine; lauf >= 0: Takt des Galopps
    for vorn in (True, False):
        for s in (1, -1):
            oben = t(s * 1.9, 2.6 if vorn else -2.6, -1.0)
            fuss = v(s * 2.3, 1.0 if vorn else -4.0, 0.5)
            if p["lauf"] >= 0:
                w = 2 * math.pi * p["lauf"] + (0 if vorn else math.pi) + 0.5 * s
                fuss = fuss + v(0, 2.8 * math.sin(w), max(0, 1.9 * math.cos(w)))
            elif p["hoch"] > 1.0:  # im Sprung
                fuss = oben + v(0, 2.6 if vorn else -2.6, -1.4)
            knie, fuss = gelenk(oben, fuss, 1.9, 1.9, v(0, -0.5 if vorn else 1, 0))
            teil.kegel(oben, knie, 1.2 if vorn else 1.6, 0.8, fell)
            teil.kegel(knie, fuss, 0.75, 0.55, HAUT)
            teil.ell(fuss + v(0, 0.7, -0.1), (0.6, 1.1, 0.45), HAUT)
    fellmuster(teil)
    if p["rolle"]:
        figur3d.gerollt(teil, p["rolle"], 3.0)
    ort = platz + v(p["quer"], p["weg"], p["hoch"])
    for mitte_, achsen, mat in teil.teile:
        m.teile.append((ort + W @ mitte_, W @ achsen, mat))


def koerper(posen):
    """Eine Pose fuer alle oder eine Liste mit dreien"""
    if isinstance(posen, dict):
        posen = [posen] * 3
    m = Modell()
    for i, ((platz, winkel, fell), pose) in enumerate(zip(MEUTE, posen)):
        ratte(m, platz, winkel, fell, dict(dict(schwanz=(0.8, -1.4, 0.4)[i], kopf_drehen=(-14, 10, 0)[i]), **pose))
    fellmuster(m)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    """Die Ratten laufen leicht versetzt; am Ende stehen alle wieder auf ihrem Platz"""
    posen = []
    for i in range(3):
        versatz = (0.10, 0.0, -0.10)[i] * math.sin(math.pi * min(1, weg / gesamt))
        posen.append(dict(weg=(weg + versatz) * FELD / GROSS, lauf=(weg * 1.5 + i * 0.33) % 1 if weg < gesamt else -1.0, hoch=0.5 * abs(math.sin(weg * 6 + i)), schwanz=1.5 * math.sin(weg * 6 + i * 2)))
    return posen


STEHT = {}
MAENNCHEN = dict(neigen=-42, maul=0.8, kopf_neigen=4, hoch=0.6)
DUCKT = dict(neigen=8, weg=-3, kopf_neigen=16, maul=0.4)
SPRINGT = dict(neigen=-22, weg=9, hoch=8.5, maul=1.0, kopf_neigen=-6)
BEISST = dict(neigen=18, weg=12, hoch=3.0, maul=1.0, kopf_neigen=16)
WEICHT = dict(weg=-5, neigen=-10, maul=0.7, hoch=0.8, kopf_neigen=-8)
FLITZT_L = dict(quer=3.5, weg=-2, drehen=34, lauf=0.3)
FLITZT_R = dict(quer=-3.5, weg=-3, drehen=-34, lauf=0.7)
QUIEKT = dict(neigen=-30, hoch=2.5, maul=1.2, kopf_neigen=-22)


def einzelne():
    m = Modell()
    ratte(m, v(0, 0, 0), 0, GRAU, dict(neigen=-14, maul=1.0, kopf_neigen=16, hoch=0.3))
    fellmuster(m)
    return m


def tot(anteil):
    return dict(rolle=125 * min(1, anteil), maul=0.6, kopf_neigen=2, hoch=2.5 * math.sin(math.pi * min(1, anteil)))


def sterben(i):
    """11 Bilder: eine Ratte nach der anderen bleibt liegen"""
    def lage(ab, vorher):
        return vorher if i < ab else dict(tot((i - ab + 1) / 2.0), quer=vorher.get("quer", 0), weg=vorher.get("weg", 0))
    return koerper([lage(1, QUIEKT), lage(3, WEICHT if i < 2 else QUIEKT), lage(5, DUCKT if i < 3 else (QUIEKT if i == 4 else WEICHT))])


FIGUR = Figur("rat_pack", "ratten_animationen.gif", STIL, koerper, gang,
              angriff=[[DUCKT, MAENNCHEN, STEHT], [SPRINGT, DUCKT, MAENNCHEN], [BEISST, SPRINGT, DUCKT], [dict(BEISST, hoch=0, weg=8), BEISST, dict(SPRINGT, weg=12)],
                       [WEICHT, dict(BEISST, hoch=0, weg=6), dict(BEISST, weg=14)], [STEHT, DUCKT, dict(weg=5, lauf=0.4)]],
              parade=[[WEICHT, FLITZT_R, STEHT], [FLITZT_L, dict(FLITZT_R, quer=5), WEICHT], [dict(FLITZT_L, quer=2, lauf=0.8), WEICHT, MAENNCHEN], [STEHT, STEHT, DUCKT]],
              treffer=[[QUIEKT, WEICHT, STEHT], [WEICHT, QUIEKT, QUIEKT], [QUIEKT, FLITZT_R, WEICHT], [STEHT, DUCKT, STEHT]],
              sterben=sterben, tod=11, marken_tod={6: 12}, felder=(1, 1), skript="ratten_grafik.py", sprite_id=22,
              portrait=(einzelne, "sw", 2.9, -28, -28), blitz=dict(mat=BLITZ, radius=12, hoch=14, unten=2, mitte=0),
              tafel=(124, 92, 58), mass=4)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
