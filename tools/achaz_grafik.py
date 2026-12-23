"""Kampffigur Achaz-Krieger (achaz_warrior): eigene Grafik, kein Originalmaterial. Ein Feld, Bezugspunkt = dessen Mitte.

    python tools/achaz_grafik.py [--gif | --nur-gif | --probe a.png]     (danach --import und BuildOwnFigures.tscn)
"""
import functools
import math

import figur3d
from figur3d import FELD, Figur, Modell, Stil, drehung, fellmuster, gelenk, gerollt, norm, skaliert, v

GROSS = 1.0
SCHUPPE, BAUCH, KAMM, AUGE, MAUL, LEDER, HOLZ, SPITZE, PANZER, PANZER_HELL, BLITZ, ZAHN = range(12)
STIL = Stil(136, 116, 68, 80, [
    {"farben": ["04181c", "08302c", "10493d", "1c6551", "308265", "51a27d", "82c39a"], "rau": 0.10, "glanz": 0.22},
    {"farben": ["41381c", "6d5d2c", "9a8641", "c3ae61", "e3d38a", "f3ebba"], "zugabe": 0.06},
    {"farben": ["590c04", "922008", "cb4510", "f3822c", "ffb251"], "gewicht": 1.8, "zugabe": 0.08},
    {"farben": ["d3a200", "ffeb20", "ffffa2"], "gewicht": 4.5},
    {"farben": ["380408", "751018", "a2303d"], "gewicht": 1.6},
    {"farben": ["1c1008", "38200c", "593818", "795128", "9a713d"], "gewicht": 1.2},
    {"farben": ["34200c", "594120", "826538", "aa8a55"], "gewicht": 2.4, "ohne_rand": True},
    {"farben": ["656971", "9aa2aa", "cbd3d7", "ffffff"], "gewicht": 2.4, "glanz": 0.4, "ohne_rand": True},
    {"farben": ["241c0c", "413414", "655520", "8a7530", "ae9a49"], "glanz": 0.3},
    {"farben": ["75693d", "a2925d", "cbbe86", "ebe3b2"], "gewicht": 1.5, "glanz": 0.2},
    {"farben": ["2020a2", "5151e3", "a2a2f3", "ffffff"], "gewicht": 2.4, "leuchtet": True},
    {"farben": ["d3cfba", "ffffff"], "gewicht": 2.2, "ohne_rand": True},
], falten=0.8)

# speer: Richtung des Dreizacks (Spitze); schwanz: Ausschlag zur Seite
GRUND = dict(wurzel=0.0, becken=(0.0, -2.0, 15.0), neigen=16.0, drehen=0.0, kippen=0.0, fuss_l=(4.0, 2.5, 0.0), fuss_r=(-4.0, -1.5, 0.0),
             hand_l=(6.0, 8.0, 5.5), hand_r=(-8.6, 6.5, 6.0), ell_l=(1.0, -0.6, -0.5), ell_r=(-1.0, -0.6, -0.5), speer=(0.02, 0.10, 1.0),
             schild=(0.35, 1.0, 0.1), kopf_neigen=4.0, kopf_drehen=0.0, maul=0.0, schwanz=3.0)
misch = functools.partial(figur3d.misch, GRUND)


def koerper(pose):
    p = dict(GRUND)
    p.update(pose)
    m = Modell()
    becken = v(*p["becken"]) + v(0, p["wurzel"], 0)
    R = drehung(p["neigen"], p["drehen"], p["kippen"])

    def t(x, y, z):
        return becken + R @ v(x, y, z)
    m.ell(t(0, 0, 0.4), (4.0, 3.7, 3.6), SCHUPPE, R)
    m.ell(t(0, -0.2, 5.0), (4.0, 3.3, 4.0), SCHUPPE, R)
    m.ell(t(0, -0.2, 9.4), (5.2, 3.5, 3.8), SCHUPPE, R)
    for z, b in ((1.6, 2.9), (4.4, 2.9), (7.2, 3.4), (10.0, 3.6)):  # Bauchplatten
        m.ell(t(0, 2.3, z), (b, 1.7, 1.55), BAUCH, R)
    # Lendenschurz und Schultergurt mit Muscheln
    for i in range(12):
        a = 2 * math.pi * i / 12
        m.ell(t(4.3 * math.sin(a), 3.9 * math.cos(a), 0.4), (1.2, 1.2, 1.0), LEDER, R)
    for x in (-1.6, 0, 1.6):
        m.kegel(t(x, 3.6, 0), t(x * 1.2, 4.4, -6.0 + abs(x) * 0.6), 1.2, 1.1, LEDER)
    for i in range(9):
        w = -1 + i / 4
        m.ell(t(w * 4.0, 3.7 - 1.2 * w * w, 7.0 + w * 3.6), (0.95, 0.9, 0.95), LEDER if i % 3 else ZAHN, R)
    # Schwanz: Gegengewicht, schleift hinten
    s0, s = t(0, -2.0, -0.5), p["schwanz"]
    m.horn([s0, v(s0[0] + s * 0.6, s0[1] - 8.5, 6.5), v(s0[0] + s * 2.2, s0[1] - 15.5, 1.8)], 3.3, 0.8, SCHUPPE)
    for i in range(5):
        q = i / 5 + 0.08
        a = (1 - q) ** 2 * s0 + 2 * q * (1 - q) * v(s0[0] + s * 0.6, s0[1] - 8.5, 6.5) + q * q * v(s0[0] + s * 2.2, s0[1] - 15.5, 1.8)
        r = 3.3 - 2.5 * q
        m.horn([a + v(0, 0, r * 0.7), a + v(0, -0.6, r + 0.8), a + v(0, -1.6, r + 1.7)], 0.9, 0.35, KAMM)
    # Kopf: flache Echsenschnauze, Kehlsack, Stachelkamm
    K = R @ drehung(p["kopf_neigen"] - p["neigen"], p["kopf_drehen"], 0)
    kopf = t(0, 3.0, 16.4)

    def k(x, y, z):
        return kopf + K @ v(x, y, z)
    m.kegel(t(0, 0.2, 11.0), k(0, -0.6, -0.6), 2.7, 2.2, SCHUPPE)
    m.ell(k(0, 0, 0.5), (2.9, 3.3, 2.6), SCHUPPE, K)
    m.kegel(k(0, 1.6, 0.4), k(0, 6.2, -0.2), 2.3, 1.45, SCHUPPE)
    auf = p["maul"]
    m.ell(k(0, 4.0, -1.3 - 0.5 * auf), (1.6, 3.0, 0.5 + 0.9 * auf), MAUL, K)
    m.kegel(k(0, 0.8, -1.7 - 0.4 * auf), k(0, 5.6, -1.6 - 1.7 * auf), 2.0, 1.1, BAUCH)
    if auf > 0.5:
        for s in (1, -1):
            m.ell(k(s * 1.0, 6.2, -1.3), (0.4, 0.4, 0.8), ZAHN, K)
    for s in (1, -1):
        m.ell(k(s * 2.2, 1.6, 1.6), (0.95, 1.0, 0.9), AUGE, K)
        m.ell(k(s * 0.7, 7.2, 0.4), (0.4, 0.5, 0.4), MAUL, K)
    for i, (y, z, l) in enumerate(((1.4, 2.6, 2.6), (-0.6, 2.9, 4.4), (-2.4, 2.0, 4.6), (-3.4, 0.0, 3.8))):
        m.horn([k(0, y, z), k(0, y - 1.0, z + l * 0.6), k(0, y - 2.6 - 0.3 * i, z + l * (1 - 0.18 * i))], 1.15, 0.45, KAMM)
    for z in (11.5, 8.0, 4.5):
        m.horn([t(0, -3.2, z), t(0, -4.6, z + 0.8), t(0, -5.6, z + 2.4)], 1.0, 0.35, KAMM)
    # Arme
    hand_l = hand_r = None
    for s, seite in ((1, "l"), (-1, "r")):
        schulter = t(s * 5.0, 0.2, 10.6)
        hin = R @ norm(v(*p["ell_" + seite]))
        ell, hand = gelenk(schulter, t(*p["hand_" + seite]), 6.6, 6.8, hin)
        m.ell(schulter, (2.3, 2.3, 2.3), SCHUPPE)
        m.muskel(schulter, ell, 1.8, 2.1, 1.4, SCHUPPE)
        m.muskel(ell, hand, 1.4, 1.8, 1.2, SCHUPPE)
        m.ell(hand, (1.7, 1.7, 1.7), SCHUPPE)
        if s == 1:
            hand_l = hand
        else:
            hand_r = hand
    # Dreizack in der Rechten
    d = norm(R @ v(*p["speer"]) if p.get("speer_rumpf") else v(*p["speer"]))
    quer = norm(v(d[2], 0, -d[0])) if abs(d[1]) < 0.7 else v(1, 0, 0)
    ende, hals = hand_r - d * 13.0, hand_r + d * 11.5
    if ende[2] < 0.6 and d[2] > 0.2:  # Schaft nicht in den Boden
        ende = hand_r - d * (hand_r[2] - 0.6) / d[2]
    m.kegel(ende, hals, 0.62, 0.62, HOLZ)
    m.kegel(hals - quer * 2.1, hals + quer * 2.1, 0.6, 0.6, SPITZE)
    for f, l in ((-1, 4.6), (0, 6.2), (1, 4.6)):
        m.kegel(hals + quer * f * 2.1, hals + quer * f * 2.3 + d * l, 0.6, 0.35, SPITZE)
    # Schildkroetenpanzer als Schild am linken Unterarm
    n = norm(R @ v(*p["schild"]))
    a = norm(v(0, 0, 1) - n * n[2])
    b = v(a[1] * n[2] - a[2] * n[1], a[2] * n[0] - a[0] * n[2], a[0] * n[1] - a[1] * n[0])
    S = figur3d.np.stack([b, n, a], axis=1)
    mitte = hand_l + n * 1.4
    m.ell(mitte, (4.7, 1.2, 5.6), PANZER_HELL, S)
    m.ell(mitte + n * 0.7, (4.1, 1.8, 5.0), PANZER, S)
    for x, z in ((0, 3.0), (0, -0.2), (0, -3.2), (2.5, 1.5), (-2.5, 1.5), (2.5, -1.7), (-2.5, -1.7)):
        m.ell(mitte + S @ v(x, 2.0 - 0.09 * (x * x + z * z * 0.6), z), (0.8, 0.6, 0.8), PANZER_HELL, S)
    # Beine: Zehengaenger mit Krallen
    for s, seite in ((1, "l"), (-1, "r")):
        huefte = becken + drehung(0, p["drehen"] * 0.35, 0) @ v(s * 2.8, 0, -0.6)
        fx, fy, fz = p["fuss_" + seite]
        ferse = v(fx, fy - 2.6, fz + 4.2)
        knie, ferse = gelenk(huefte, ferse, 6.8, 6.4, norm(v(s * 0.3, 1, 0.1)))
        m.muskel(huefte, knie, 3.1, 3.1, 1.9, SCHUPPE)
        m.muskel(knie, ferse, 1.9, 1.8, 1.2, SCHUPPE)
        ballen = v(ferse[0], ferse[1] + 3.0, fz + 1.2)
        m.kegel(ferse, ballen, 1.3, 1.4, SCHUPPE)
        for f in (-1, 0, 1):
            m.horn([ballen, ballen + v(f * 1.2 + s * 0.3, 1.6, 0), ballen + v(f * 1.9 + s * 0.4, 3.0, -0.6)], 1.0, 0.5, SCHUPPE)
    fellmuster(m, R, becken)
    return skaliert(m, GROSS)


def gang(weg, gesamt):
    r, l = figur3d.diagonalgang(weg, gesamt, 3.0)
    schwung = (r[0] - l[0]) * 14
    feld = FELD / GROSS
    lx, ly, _ = GRUND["fuss_l"]
    rx, ry, _ = GRUND["fuss_r"]
    return dict(wurzel=weg * feld, neigen=24, drehen=schwung * 0.5, becken=(0, -2, 14.4 + 0.1 * (r[1] + l[1])), fuss_l=(lx, ly + l[0] * feld, l[1]),
                fuss_r=(rx, ry + r[0] * feld, r[1]), hand_r=(-8.4, 6.5 - schwung * 0.15, 5.0), speer=(0.1, 0.8, 0.75), schwanz=3 - schwung * 0.35, kopf_neigen=0)


ZIELT = dict(drehen=-34, neigen=8, becken=(0, -3.5, 14.2), hand_r=(-8.5, -3.0, 10.5), ell_r=(-0.6, -1, 0.1), speer=(0.12, 1, 0.06), hand_l=(6, 9, 8), kopf_drehen=28, schwanz=-3, maul=0.2)
SPANNT = dict(ZIELT, drehen=-42, becken=(0, -4.5, 13.6), kopf_drehen=36, schwanz=-6, maul=0.5)
STOESST = dict(drehen=30, neigen=30, becken=(0, 3.5, 13.2), hand_r=(-2.0, 13.0, 9.5), ell_r=(-1, 0, -0.2), speer=(0.0, 1, -0.08), hand_l=(9, -1, 6), schild=(1, 0.2, 0.1),
               fuss_l=(4.0, 8.0, 0), fuss_r=(-4.0, -4.0, 0), kopf_drehen=-24, schwanz=5, maul=1.0)
DREHT = dict(STOESST, neigen=24, becken=(0, 2.5, 13.8), hand_r=(-3.5, 11, 11), speer=(0.25, 1, 0.3), maul=0.6)
DECKT = dict(neigen=22, drehen=-16, becken=(0, -3.5, 12.4), hand_l=(1.5, 9.5, 9.5), schild=(0.0, 1, 0.25), ell_l=(1, 0, -0.5), hand_r=(-9.0, 1, 5), speer=(-0.15, 0.4, 1), kopf_neigen=18, schwanz=6)
ZISCHT = dict(neigen=-8, kopf_neigen=-20, maul=1.2, hand_l=(9.5, 3, 12), schild=(1, 0.5, 0.3), hand_r=(-10, 2, 11), speer=(-0.35, 0.1, 1), becken=(0, -3, 14.6), schwanz=-7)
SACKT = dict(becken=(0, -3, 8.5), neigen=32, kopf_neigen=34, maul=0.7, hand_l=(7, 7, 0), schild=(0.8, 0.4, 0.8), hand_r=(-7, 7, 1), speer=(-0.7, 0.6, 0.35), fuss_l=(4.6, 3.5, 0), fuss_r=(-4.4, -6, 0))
LIEGT = dict(becken=(0, -1, 14), neigen=6, kopf_neigen=16, maul=0.6, hand_l=(7, 7, 4), schild=(1, 0.3, 0), hand_r=(-6, 9, 5), speer=(0, -0.45, 1), fuss_l=(3.4, 3.0, 1.0), fuss_r=(-3.4, -2.5, 0), schwanz=5)


def sterben(i):
    """11 Bilder: Fauchen, Wanken, auf die Seite Fallen"""
    if i < 5:
        return koerper([misch({}, ZISCHT, 0.6), ZISCHT, misch(ZISCHT, DECKT, 0.5), SACKT, misch(SACKT, LIEGT, 0.6)][i])
    return gerollt(koerper(LIEGT), [22, 55, 92, 80, 88, 88][i - 5], 13)


FIGUR = Figur("achaz_warrior", "achaz_animationen.gif", STIL, koerper, gang,
              angriff=[misch({}, ZIELT, 0.6), ZIELT, SPANNT, STOESST, DREHT, misch({}, DREHT, 0.35)],
              parade=[misch({}, DECKT, 0.6), DECKT, dict(DECKT, drehen=-8), misch({}, DECKT, 0.4)],
              treffer=[misch({}, ZISCHT, 0.6), ZISCHT, DECKT, misch({}, ZISCHT, 0.3)],
              sterben=sterben, tod=11, marken_tod={7: 12}, felder=(1, 1), skript="achaz_grafik.py", sprite_id=5,
              portrait=(dict(maul=0.6, kopf_neigen=10), "sw", 1.7, -22, -58), blitz=dict(mat=BLITZ, radius=11, hoch=28, unten=3, mitte=-1),
              tafel=(140, 112, 78), mass=4)


def male(auftrag):
    return FIGUR.male(auftrag)


if __name__ == "__main__":
    FIGUR.programm(male, __doc__)
