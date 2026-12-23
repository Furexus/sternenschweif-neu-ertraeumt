"""Kampffigur Spinnendaemon (spider_demon): eigene Grafik, kein Originalmaterial. 2 x 2 Felder, Bezugspunkt = deren Mitte.

    python tools/spinnendaemon_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, norm, skaliert, v

GROSS = 1.12
PANZER, PLATTE, BEIN, KLAUE, AUGE, GLUT, MAUL, BLITZ = range(8)
STIL = Stil(208, 176, 104, 116, [
    {"farben": ["080410", "140820", "241034", "381c4d", "512c69", "6d418a", "9261aa"], "glanz": 0.30},
    {"farben": ["100818", "281438", "452455", "654175", "8a6596", "b292ba", "dbc3df"], "glanz": 0.35, "zugabe": 0.05},
    {"farben": ["080410", "180c20", "301834", "4d2c4d", "715169", "9a7992"], "glanz": 0.2, "gewicht": 1.5},
    {"farben": ["41342c", "8a7561", "cfba9e", "f7efdb"], "gewicht": 1.6, "zugabe": 0.05},
    {"farben": ["b2c300", "f3ff30", "ffffb2"], "gewicht": 6.0, "leuchtet": True},
    {"farben": ["490000", "860400", "c31c00", "f35910"], "gewicht": 1.3, "leuchtet": True},
    {"farben": ["300000", "710810", "a22028"], "gewicht": 1.4},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
], falten=0.8)

# Beine: Winkel von vorn (Grad), Reichweite; hoch_* hebt die beiden Vorderbeine als Sensen
WINKEL = (28, 62, 104, 146)
WEITE = (25, 23, 22, 25)
GRUND = dict(wurzel=0.0, hoch=0.0, neigen=0.0, drehen=0.0, kippen=0.0, maul=0.2, sense_l=0.0, sense_r=0.0, hieb_l=0.0, hieb_r=0.0,
             a=(0.0, 0.0), b=(0.0, 0.0), kralle=0.0, hinterleib=0.0)
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    mitte = v(0, 3 + p["wurzel"], 13 + p["hoch"])
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return mitte + R @ v(x, y, z)
    # Vorderkoerper mit Rueckenschild und Hoernern
    m.ell(t(0, 1, 0), (7.4, 8.6, 5.6), PANZER, R)
    m.ell(t(0, 0, 3.0), (6.2, 6.6, 3.8), PLATTE, R)
    m.ell(t(0, 7.5, 0.6), (5.0, 4.0, 4.4), PANZER, R)
    for s in (1, -1):
        m.horn([t(s * 3.4, 5.5, 4.0), t(s * 6.6, 8.5, 10.5), t(s * 5.0, 14.0, 13.5)], 1.7, 0.35, KLAUE)
        m.horn([t(s * 5.4, -1.5, 3.5), t(s * 8.6, -2.5, 8.0), t(s * 8.6, -6.5, 10.5)], 1.4, 0.3, PLATTE)
        # Augen: zwei grosse, je zwei kleine daneben
        m.ell(t(s * 1.7, 11.0, 2.0), (1.35, 0.9, 1.35), AUGE, R)
        m.ell(t(s * 3.7, 9.9, 2.8), (0.95, 0.8, 0.95), AUGE, R)
        m.ell(t(s * 1.1, 10.3, 4.2), (0.8, 0.7, 0.8), AUGE, R)
        # Kieferklauen
        auf = p["maul"]
        m.kegel(t(s * 2.4, 9.5, -1.6), t(s * (3.0 + 2.4 * auf), 13.2, -3.6), 2.2, 1.8, PANZER)
        m.horn([t(s * (3.0 + 2.4 * auf), 13.2, -3.6), t(s * (3.8 + 3.0 * auf), 16.0, -6.5), t(s * (0.8 + 2.6 * auf), 15.0, -10.0)], 1.5, 0.35, KLAUE)
    m.ell(t(0, 10.6, -2.2), (2.2, 1.6, 1.4 + p["maul"]), MAUL, R)
    # Hinterleib: gepanzerte Ringe, dazwischen Glut
    H = R @ drehung(-14 + p["hinterleib"], 0, 0)
    hl = t(0, -6.5, 1.0)

    def h(x, y, z):
        return hl + H @ v(x, y, z)
    m.ell(h(0, -10, 2.4), (9.3, 11.0, 8.3), GLUT, H)
    for i, (y, rx, rz) in enumerate(((-2.0, 7.4, 6.8), (-6.6, 10.2, 9.0), (-11.4, 10.8, 9.6), (-16.0, 9.0, 8.0), (-20.0, 5.6, 5.2))):
        m.ell(h(0, y, 2.5), (rx, 3.3, rz), PANZER, H)
        m.ell(h(0, y + 0.5, 3.4), (rx * 0.6, 2.9, rz * 0.97), PLATTE, H)
        m.horn([h(0, y, 2.5 + rz), h(0, y - 1.2, 5.6 + rz), h(0, y - 4.0, 6.6 + rz)], 1.5, 0.3, KLAUE)
    m.horn([h(0, -21, 2), h(0, -25, 1), h(0, -27, -3)], 1.6, 0.3, KLAUE)
    # Acht Beine, abwechselnd zwei Vierergruppen
    for s, seite in ((1, "l"), (-1, "r")):
        for i, (w, weit) in enumerate(zip(WINKEL, WEITE)):
            a = math.radians(w)
            hebt = p["sense_" + seite] if i == 0 else 0.0
            ort, luft = p["a"] if (i % 2 == 0) == (s == 1) else p["b"]
            hueft = t(s * 5.6 * math.sin(a), 1 + 6.2 * math.cos(a), -0.6)
            fuss = v(s * weit * math.sin(a), 4 + weit * math.cos(a) * 0.95 + ort, luft)
            if hebt > 0:
                hi = p["hieb_" + seite]
                ziel = v(s * (15 - 13 * hi), 20 + 13 * hi + p["wurzel"], 33 - 26 * hi)
                fuss = fuss + (ziel - fuss) * hebt
            fuss = fuss * (1 - p["kralle"]) + (mitte + v(s * 5 * math.sin(a), 5 * math.cos(a), -15)) * p["kralle"]
            aussen = norm(v(s * math.sin(a), math.cos(a) * (0.6 if hebt == 0 else 0.1), 1.5 - 1.8 * p["kralle"]))
            knie, fuss = gelenk(hueft, fuss, 14.0, 21.0, aussen)
            m.muskel(hueft, knie, 2.1, 2.7, 1.8, BEIN)
            m.ell(knie, (2.0, 2.0, 2.0), PLATTE)
            m.horn([knie, knie + aussen * 2.0, knie + aussen * 4.2], 1.2, 0.3, KLAUE)
            unten = knie + (fuss - knie) * 0.72
            m.muskel(knie, unten, 1.8, 2.1, 1.1, BEIN, bauch=0.3)
            m.kegel(unten, fuss, 1.0, 0.45, KLAUE)
    fellmuster(m)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    a, b = figur3d.diagonalgang(weg, gesamt, 5.0)
    feld = FELD / GROSS
    return dict(wurzel=weg * feld, hoch=0.8 * math.sin(weg * math.pi * 2), a=(a[0] * feld, a[1]), b=(b[0] * feld, b[1]), maul=0.35)


DROHT = dict(neigen=-20, hoch=3, wurzel=-1, sense_l=0.8, sense_r=0.8, maul=0.9, hinterleib=14)
HOCH = dict(neigen=-32, hoch=5, wurzel=-2, sense_l=1.0, sense_r=1.0, maul=1.0, hinterleib=22)
HIEB = dict(neigen=8, hoch=0, wurzel=6, sense_l=1.0, sense_r=1.0, hieb_l=1.0, hieb_r=0.75, maul=1.0)
BISS = dict(neigen=16, hoch=0.5, wurzel=8, sense_l=0.7, sense_r=0.7, hieb_l=0.6, hieb_r=1.0, maul=0.0)
DECKT = dict(neigen=-10, hoch=-1, wurzel=-4, sense_l=0.9, sense_r=0.9, hieb_l=0.45, hieb_r=0.45, maul=0.5)
DUCKT = dict(hoch=-6, wurzel=-2, neigen=4, maul=0.3)
BRICHT = dict(hoch=-9.5, neigen=5, maul=0.8, kralle=0.12)


def auf_dem_ruecken(anteil):
    """Tot auf dem Ruecken, die Beine eingerollt"""
    m = koerper(dict(hoch=0, maul=0.6, kralle=0.45 + 0.5 * anteil))
    r = drehung(0, 0, 180 - 25 * (1 - anteil))
    teile = [(r @ mitte, r @ achsen, mat) for mitte, achsen, mat in m.teile]
    tief = min(q[2] for q, _, mat in teile if mat in (PANZER, PLATTE)) - 5
    m.teile = [(q - v(0, 0, tief), achsen, mat) for q, achsen, mat in teile]
    return m


def sterben(i):
    """14 Bilder: Aufbaeumen, Taumeln, Umfallen auf den Ruecken, Einrollen der Beine"""
    if i < 7:
        return koerper([DROHT, HOCH, dict(HOCH, kippen=14), dict(HOCH, kippen=-16), dict(DUCKT, kippen=10), BRICHT, dict(BRICHT, kippen=18, hoch=-7)][i])
    return auf_dem_ruecken([0.0, 0.25, 0.1, 0.5, 0.8, 1.0, 1.0][i - 7])


FIGUR = Figur("spider_demon", "spinnendaemon_animationen.gif", STIL, koerper, gang,
              angriff=[DROHT, misch(DROHT, HOCH, 0.8), HOCH, HIEB, BISS, misch({}, DROHT, 0.4)],
              parade=[misch({}, DECKT, 0.6), DECKT, misch(DECKT, DUCKT, 0.4), DUCKT],
              treffer=[misch({}, DROHT, 0.6), DUCKT, DROHT, misch({}, DUCKT, 0.5)],
              sterben=sterben, tod=14, marken_tod={7: 12}, felder=(2, 2), skript="spinnendaemon_grafik.py", sprite_id=29,
              portrait=(dict(maul=0.8), "s", 1.0, -16, -38), blitz=dict(mat=BLITZ, radius=25, hoch=28, unten=4, mitte=0))


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
