"""Baukasten der eigenen Häuser (3D-Varianten der Originalhäuser): Flächen sammeln, Textur je Fläche backen, OBJ schreiben.

Maße in Original-Einheiten wie die Modelle der Karten: ein Feld ist 172 breit, Boden bei y = -60, Vorderseite bei -z,
Augenhöhe der Gruppe y = 0. Jede Fläche bekommt ihren eigenen Platz im Texturbogen (DICHTE Texel je Einheit). Ein Maler je
Werkstoff mischt dort Fotovorlage (tools/daten/haus_texturen/, CC0) und gemalte Einzelheiten, darüber kommen Schatten aus der
Geometrie (Umgebungsverdeckung), am Ende werden die Farben auf feste Farbreihen gebracht (RAMPEN, leicht gerastert): So bleibt der
Eindruck der digitalisierten Texturen des Originals.
"""
from __future__ import annotations

from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

WURZEL = Path(__file__).resolve().parent.parent
VORLAGEN = WURZEL / "tools" / "daten" / "haus_texturen"
ZIEL = WURZEL / "godot" / "assets" / "eigen" / "buildings"
# Texel je Einheit: wie die großen Texturen des Spiels (278 · 2 Texel auf zwei Hauswände)
DICHTE = 1.7
BODEN = -60.0


def _hex(text: str) -> np.ndarray:
    return np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in text.split()], float)


# Feste Farbreihen je Werkstoff, dunkel nach hell
RAMPEN = {
    "balken": _hex("140c06 20140a 2c1c0e 382412 442c16 50341a 5c3e20 6a4a28 785632 88643c 3a3018 4a3e20"),
    "putz": _hex("3c3428 544a3a 6c604c 847660 9c8e76 b0a288 c0b49a d0c6ac dcd4bc e8e2cc f2eedc b89c70 a08458 8a7a50"),
    "stein": _hex("18140f 28221a 383026 484034 585042 685e4e 786c5a 887c68 988c76 a89c86 6c5438 80684a 54583c 404830"),
    "ziegel": _hex("180806 28100a 381610 481c12 582216 682a1a 783220 883c28 984a32 a85c40 5c4424 4c4c24 3c4020 70582c"),
    "backstein": _hex("140e0a 20160f 2e1e14 3c261a 4a2c1e 583424 663e2a 744a32 84583c 5c5038 726448 483c2a 343420"),
    "schindel": _hex("120a08 1e100c 2c1810 3a2016 4a281a 583020 683a26 78462e 8a5438 4c4026 5e5030 3c4020 2e3218"),
    "schiefer": _hex("0c0e12 16191e 21252b 2d3238 3a4046 485055 586064 687074 7c8484 3a3c28 4a4c32 4c4038 60524a"),
    "klinker": _hex("1c0a08 32120e 481a14 5c241a 702e20 823a28 944832 a6583e b46a4c 5a4638 7c6450 9c8468 c0a470 d4bc88 e4d0a0 8c7044"),
    "sandstein": _hex("1e100c 34201a 4c3026 624034 785042 8c6250 a07460 b48a74 c49e88 5c5a34 74503c"),
    "ziegelrot": _hex("1c0806 340e0a 4e1810 662216 7e2e1c 943c26 a84c32 b85e40 c87450 70402a 5a3c24 58502c"),
    "ladenhell": _hex("2c2c2a 4a4a46 66665f 827f76 9c988c b4afa2 c8c4b6 dcd8ca eceade"),
    "schwarzholz": _hex("080808 101010 1a1918 242220 302d29 3e3a34 4e4840 60594e 766d60 2e3024 3c2c22"),
    "rotholz": _hex("160606 300c0a 4c1612 6a221c 863028 9c4036 b05448 c87464 141414 2e2e2e"),
    "grauholz": _hex("0e0c0a 1c1916 2c2723 3c3630 4c453d 5e564b 70675a 82786a 968c7c aa9f8c 3e3e2a 4a3626"),
    "lehm": _hex("241c12 3c3020 544430 6c5a40 846e50 9a8462 b09a76 c4b08c d6c6a4 e4d8bc 8c6034 a87a44 6e4a34 7c7464 9c9484"),
    "laub": _hex("0a1006 14200a 20320e 2e4614 3e5c1a 527424 6a8c34 86a44a 50481e 6e6428"),
    "kalkstein": _hex("1e1a14 342e22 4c4434 665c46 80755a 968a6c aa9e7e bcb08e ccc09e dacfae e6dcbe f0e8d0 6a6844 88825a b09868"),
    "taupe": _hex("16100c 261e18 362c24 463a30 584a3e 6a5a4c 7c6b5b 90806e a49482 3a3828"),
    "gruenrahmen": _hex("141a14 222c22 323e32 445244 566656 6a7a6a 80907e 98a694"),
    "rotbraun": _hex("180a06 2a130c 3e1d13 52281a 663324 7a4130 8e513c a2634b b67a60 3a2418"),
    "feldstein": _hex("1b1812 24211b 2a2721 2e2b25 312e28 35312a 39352d 3f3a30 453f35 494339 4d473d 514b41 565045 59544a 5f584c 655d51 6c6457 746c5f 7e7669 8c8477 1a1814 46462e"),
    "sandputz": _hex("241e14 3a3022 504432 665842 7a6a50 8c7b5e 9a886a a69476 b09e80 baa88a c4b294 cebca0 6c6e50 60646a 84888a"),
    "tuer": _hex("100604 1c0a06 2a100a 38160e 461c12 542418 622c1e 703626 804432"),
    "laden": _hex("10140a 1c220e 283014 343e1a 424c22 505a2a 606a34 707a42 848c54"),
    "eisen": _hex("080a0c 14181c 22282c 32383e 444c52 5a6268"),
    "glas": _hex("06080e 0c121c 14202e 1e3040 2c4456 40606e 607e88 88a0a0"),
    "rahmen": _hex("3c3020 5c4c34 807050 a09070 c0b090 dcd0b4 f0e8d0"),
    "stoff": _hex("706858 948c78 b4ac98 d0c8b4 e8e2d0"),
    "blumen": _hex("0c1406 18260a 243a10 345016 4a681e 648428 681008 981c0c c83010 e05018 e8901c f0c838 e8dcc0"),
    "stirn": _hex("1c1008 342010 4c3018 644224 805832 9c7044 b88a58 cca470"),
}
# Bilder aus mehreren Werkstoffen
RAMPEN["glasbild"] = np.vstack([RAMPEN[n] for n in ("glas", "rahmen", "stoff")])
RAMPEN["tuerbild"] = np.vstack([RAMPEN[n] for n in ("tuer", "eisen")])
RAMPEN["waben"] = np.vstack([RAMPEN["glas"], _hex("0a0a0c 24282c 34444e 4c5c66 708088 98a4a4 c0c4b8")])
RAMPEN["schild"] = np.vstack([RAMPEN["schwarzholz"], _hex("70480c a06c18 c89428 e8bc48 f8e088")])
# Stärke des Rasters zwischen den Farbstufen, wo es auf ruhigen Flächen stören würde (sonst 7)
RASTER = {"waechter": 0, "halle": 2, "fernblick": 2, "huegel": 2, "ruine": 2, "steg": 2, "fels": 2, "felswand": 2, "kohl": 2, "beet": 2, "mist": 0, "brunnen": 2, "rost": 2, "tafel": 0, "leinen": 2, "zwergentor": 0, "ockerputz": 2, "russ": 2, "kohlholz": 2, "kupfer": 2, "quadermauer": 2, "tormauer": 2, "schiefermauer": 2, "backsteinalt": 2, "rosenputz": 2, "banner": 0, "schindelholz": 2, "storch": 0, "heilschild": 0, "findling": 2, "reet": 3, "feuer": 3, "mauer": 2, "waffen": 0, "kraut": 0, "sandputz": 3, "waren": 0, "nachtschild": 0, "rotbraun": 2, "feldstein": 2, "wirtstor": 2, "krug": 0, "taupe": 2, "lehm": 0, "grauholz": 2, "kalkstein": 2}
RAMPEN["wirtstor"] = np.vstack([RAMPEN["tuer"], RAMPEN["eisen"], RAMPEN["glas"]])
RAMPEN["krug"] = np.vstack([RAMPEN["stirn"], RAMPEN["eisen"], _hex("70480c a06c18 c89428 e8bc48 f8e088 fff8e0 c8c0a8 20320e 3e5c1a 6a8c34")])
RAMPEN["nachtschild"] = np.vstack([RAMPEN["rotbraun"], _hex("0e1420 18202e 242e3e 344052 485464 6c2018 8a3024 a44a38 b87868 8c8c88 b4b0a4 d4ccb8 ece4d0 70480c a06c18 c89428 e8bc48 f8e088")])
RAMPEN["waren"] = np.vstack([RAMPEN["stirn"], RAMPEN["rotbraun"], RAMPEN["eisen"], _hex("20320e 3e5c1a 6a8c34 8a3024 a83828 c85840 a06c18 c89428 e8bc48 f8e088 b4b0a4 d4ccb8 ece4d0 34485c 58708a")])
RAMPEN["kraut"] = np.vstack([RAMPEN["laub"], _hex("4a3a5c 6c5884 9884a8 c8a848 e0d8c0 a08850 70542c 7c8a5c")])
RAMPEN["mauer"] = _hex("251a11 2b2015 2f2419 33281d 3e2b1b 382d22 3d3226 453221 4c3825 4e3d2c 56402b 594633 64482e 604e3a 6c5137 6a5641 765b40 7e644a 896f54 947a5e 1a1814 46462e")
RAMPEN["waffen"] = np.vstack([RAMPEN["eisen"], RAMPEN["rotbraun"], _hex("0c0a0c 1c1816 98a4ac c0ccd0 e8f0f0 70480c a06c18 d8a434 f4d878 28405c 44688c d4ccb8 8a2018 b83828")])
RAMPEN["findling"] = _hex("211d15 28231b 2c2820 312b20 312d25 353128 393224 3c362a 433c2d 494131 4e4637 544b3a 554f42 5c523f 615846 695f4b 726651 796e59 82765f 8e8169 1a1814 46462e")
RAMPEN["reet"] = _hex("1c140c 2e2216 413220 54422b 675237 7a6344 8d7552 a08762 b39a74 c4ac86 4c4c2a 62603a")
RAMPEN["feuer"] = np.vstack([RAMPEN["eisen"], _hex("1c0804 401004 701c08 a83408 d85810 f08820 f8b840 fce080 fcf4c0")])
RAMPEN["schindelholz"] = _hex("1c140e 2a1e16 382a1e 463426 54402e 624a38 705642 7e624c 8c6e56 9a7c62 aa8c70 4c4c2a 62603a")
RAMPEN["storch"] = _hex("141214 242224 343236 4a464a 6a6454 868070 a49c88 bcb4a0 d4ccb8 e4dec8 f0eadc 5c200e 8c3416 b04420 d0602c")
RAMPEN["heilschild"] = np.vstack([RAMPEN["rotbraun"], _hex("16281a 1e3420 284228 345032 42603c 50703f 70480c a06c18 c89428 e8bc48 f8e088 281c12 c4b292 d8ccb0 ece2ca")])
RAMPEN["quadermauer"] = _hex("2f261b 342b1f 352e23 372f22 3a3022 3a3225 3e3629 4a3d2c 544531 594c38 5f4d36 5f523d 67553d 655944 6e5e45 786549 806c4f 887455 907c5d 9b8869 1a1814 46462e")
RAMPEN["tormauer"] = _hex("201a13 241f17 26221a 28231a 2a241b 2b261d 2e2920 362e23 3e3426 40392c 483a29 453d2f 4b4131 4e4637 574834 574d3c 5d5442 63533c 675b46 716651 1a1814 46462e")
RAMPEN["schiefermauer"] = _hex("1b1a18 232220 282826 2d2c2b 31302f 353432 3a3937 413f3b 444442 4a4844 4e4d4a 545350 5b5955 5f5e5c 666461 6d6b68 767471 82807d 928f8a a5a19b 1a1814 46462e")
RAMPEN["backsteinalt"] = _hex("2d120a 33140a 33170e 351a12 392018 4d1d0f 3f271f 532214 5d2514 572a1c 5e3022 712b17 643a2c 753421 80331b 6d4436 7e3e2b 864b37 905743 99614e 1a1814 46462e")
RAMPEN["rosenputz"] = _hex("000000 43291f 432a20 442a1f 442a20 442a21 452a20 452b21 724635 744836 754837 764938 784b3a 7a4d3c a1644c a3654d a4664e a3674e a5674f a86951 1a1814 46462e")
RAMPEN["ockerputz"] = _hex("000000 000000 54462f 54472f 554730 564730 554830 564830 564831 574931 927a52 937b53 947b53 957d54 cbaa72 cdab73 ccac73 ceac74 cfac74 d1af77 1a1814 46462e")
RAMPEN["russ"] = np.vstack([RAMPEN["findling"], _hex("0c0a09 141210 1c1916 242019 2e2a26 5c5850 706a60")])
RAMPEN["kohlholz"] = _hex("080706 0e0c0a 161310 1e1a16 28231d 342d25 40382e 4c463e 5c564e 6c665e")
RAMPEN["kupfer"] = _hex("141c18 1e2a24 2a3a32 384c42 486052 587464 6c8a76 82a08a 98b49c 1a1814")
RAMPEN["zwergentor"] = np.vstack([RAMPEN["eisen"], _hex("1c120a 2e1e10 442c16 5c3e20 78542c 70480c a06c18 c89428 e8bc48 f8e088 1e2c3a 34546c")])
RAMPEN["ruine"] = _hex("0e1412 161f1b 1f2a25 293630 34433b 405148 4e6056 5e7166 728578 8a9a8a a4b09c 2a3c1c 3e5426 587034")
RAMPEN["steg"] = _hex("140a08 20110c 2e1a12 3e251a 503224 634030 78503c 8e644c a47a60 28341a 3a4a24 50642f")
RAMPEN["huegel"] = _hex("0c0805 1c140c 2c2113 3c2e1b 4e3d24 604c2e 725c39 866e46 222e14 344420 485a2a 5e7036")
RAMPEN["waechter"] = _hex("1a1412 2a201c 42362e 54301c 6a4024 7a3a1a 925c3e b07652 c48a62 501814 701e1a 8a2e24 4a4e56 5e636b 70767e 969ca4 b4bac0 c4ba9e")
RAMPEN["halle"] = _hex("060608 0e0d0e 171513 211d1a 2c2722 38322b 453e35 544b3f 655a4b 786b58 8e7f68 5a3414 7a4818 a4601c d87820 f8d870")
RAMPEN["fernblick"] = _hex("16281a 1e3420 2a4426 38562c 4a6a32 5e7e3a 749044 869e4a 2c4a40 3e5e50 58745c 465c68 5c7480 748c94 8ca0a8 a4bac8 3a2618 4e341e 6c4a2e 8a6442 a88458 b28e62")
RAMPEN["fels"] = _hex("16150f 201f18 2b2a22 37352c 434036 4f4c41 5c584c 696558 777264 868172 969182 a8a392 262c12 363e1a 485224 5c6830 70803e")
RAMPEN["felswand"] = _hex("14120d 1c1a13 26231a 302d22 3b372a 464233 524d3c 5e5946 6b6550 79725c 878069 979078 a8a188 46462e")
RAMPEN["kohl"] = _hex("141e10 1e2e16 2a3e1e 3a5228 4c6834 627e44 7c965a 96aa70 aebc8a")
RAMPEN["beet"] = _hex("1a0c08 28140e 361c13 46261a 563022 663c2c 784a38 8a5a46")
RAMPEN["mist"] = _hex("180c08 26140c 361e12 482a1a 5a3622 70462c 885c38 a27646 bc925c")
RAMPEN["brunnen"] = _hex("101828 182238 223048 2e405c 3c5474 4c688e 6484ac 86a2c4")
RAMPEN["rost"] = _hex("100e0e 1c1a1a 2a2726 38342f 48423b 585048 6a6056 7e7268 5a3c28 6e4a30")
RAMPEN["tafel"] = _hex("180e0c 2c1610 442218 5a3022 70402e 865040 4a3a30 988c74 bcb298 dcd4ba")
RAMPEN["leinen"] = _hex("1c1612 2c241c 44382c 5c4e40 766654 90806c a89882 beae96 d2c4aa e2d6be 4c1a12 6c281c 8a3828 a44e3a 22303a 344654 48606e 607a88")
RAMPEN["banner"] = np.vstack([RAMPEN["eisen"], _hex("4c1410 6c2018 8a3024 a84434 c46450 70480c a06c18 c89428 e8bc48 f8e088 8c8470 b4ac94 d4ccb8 ece4d0 28405c 44688c 20320e 3e5c1a 6a8c34")])
RAMPEN["zeichen"] = np.vstack([RAMPEN["kalkstein"], _hex("70480c a06c18 c89428 e8bc48 f8e088")])
RAMPEN["lampe"] = np.vstack([RAMPEN["eisen"], _hex("a86810 d08c20 e8a828 f0cc50 fce890")])


def rauschen(form, groesse, saat, stufen=3) -> np.ndarray:
    """Weiches Rauschen 0 … 1, `groesse` in Texeln"""
    rng = np.random.default_rng(saat)
    h, b = form
    summe, gewicht, staerke = np.zeros(form), 0.0, 1.0
    for _ in range(stufen):
        gh, gb = int(h / groesse) + 3, int(b / groesse) + 3
        gitter = rng.random((gh, gb))
        y, x = np.arange(h) / groesse, np.arange(b) / groesse
        y0, x0 = y.astype(int), x.astype(int)
        fy, fx = y - y0, x - x0
        fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None]
        a = gitter[y0][:, x0] * (1 - fx) + gitter[y0][:, x0 + 1] * fx
        c = gitter[y0 + 1][:, x0] * (1 - fx) + gitter[y0 + 1][:, x0 + 1] * fx
        summe += staerke * (a * (1 - fy) + c * fy)
        gewicht += staerke
        staerke *= 0.55
        groesse = max(groesse / 2, 1.0)
    return summe / gewicht


_fotos: dict = {}


def foto(name: str, breite: float) -> np.ndarray:
    """Fotovorlage, `breite` Einheiten für das ganze Bild, gleich auf Texelgröße verkleinert (Werte 0 … 255)"""
    texel = max(8, round(breite * DICHTE))
    if (name, texel) not in _fotos:
        bild = Image.open(VORLAGEN / f"{name}.jpg").convert("RGB").resize((texel, texel), Image.LANCZOS)
        _fotos[(name, texel)] = np.asarray(bild, float)
    return _fotos[(name, texel)]


def kacheln(bild: np.ndarray, h: int, b: int, dy=0, dx=0) -> np.ndarray:
    return bild[(np.arange(h) + dy) % bild.shape[0]][:, (np.arange(b) + dx) % bild.shape[1]]


def helligkeit(bild: np.ndarray) -> np.ndarray:
    """Helligkeit einer Vorlage, um 0 (Mittel) mit Streuung 1"""
    grau = bild @ np.array([0.3, 0.59, 0.11])
    return (grau - grau.mean()) / (grau.std() + 1e-6)


def einfaerben(wert: np.ndarray, dunkel, hell) -> np.ndarray:
    wert = np.clip(wert, 0, 1)[..., None]
    return np.array(dunkel, float) * (1 - wert) + np.array(hell, float) * wert


class Flaeche:
    """Viereck a, b, c, d (oben links, oben rechts, unten rechts, unten links, von außen gesehen). `umriss`: nur dieses Vieleck
    davon, als Anteile (rechts, unten) im Uhrzeigersinn, z. B. ein Giebeldreieck"""

    def __init__(self, ecken, maler, rampe, schatten=1.0, umriss=None, schnitt=False):
        self.ecken = [np.array(e, float) for e in ecken]
        self.maler, self.rampe, self.schatten, self.schnitt = maler, rampe, schatten, schnitt
        a, b, c, d = self.ecken
        self.breite = max(np.linalg.norm(b - a), np.linalg.norm(c - d))
        self.hoehe = max(np.linalg.norm(d - a), np.linalg.norm(c - b))
        self.umriss = umriss or [(0, 0), (1, 0), (1, 1), (0, 1)]
        self.b = max(2, round(self.breite * DICHTE))
        self.h = max(2, round(self.hoehe * DICHTE))
        normale = np.cross(b - a, d - a)
        if np.linalg.norm(normale) < 1e-6:
            normale = np.cross(c - b, d - b)
        self.normale = -normale / np.linalg.norm(normale)

    def orte(self, zeilen, spalten) -> np.ndarray:
        """Weltpunkte an den Anteilen (0 … 1) nach unten und rechts"""
        a, b, c, d = self.ecken
        v, u = np.asarray(zeilen)[:, None, None], np.asarray(spalten)[None, :, None]
        return a * (1 - u) * (1 - v) + b * u * (1 - v) + c * u * v + d * (1 - u) * v


    def punkte(self) -> list:
        return [self.orte([v], [u])[0, 0] for u, v in self.umriss]


def verdeckung(orte: np.ndarray, normale: np.ndarray, drei: np.ndarray, weit=34.0, strahlen=40) -> np.ndarray:
    """Anteil freier Richtungen je Ort (1 = ganz frei), nahe Hindernisse zählen stärker"""
    rng = np.random.default_rng(5)
    z, w = np.sqrt(rng.random(strahlen)), rng.random(strahlen) * 2 * np.pi
    r = np.sqrt(1 - z * z)
    hilf = np.array([0, 1, 0]) if abs(normale[1]) < 0.9 else np.array([1, 0, 0])
    t = np.cross(hilf, normale)
    t /= np.linalg.norm(t)
    k = np.cross(normale, t)
    richtung = (r * np.cos(w))[:, None] * t + (r * np.sin(w))[:, None] * k + z[:, None] * normale
    start = orte + normale * 0.25
    # nur Dreiecke in Reichweite
    nah = (drei.min(1) <= start.max(0) + weit).all(1) & (drei.max(1) >= start.min(0) - weit).all(1)
    drei = drei[nah]
    frei = np.ones((len(orte), strahlen))
    e1, e2 = drei[:, 1] - drei[:, 0], drei[:, 2] - drei[:, 0]
    for i, d in enumerate(richtung):
        p = np.cross(d, e2)
        det = (e1 * p).sum(1)
        gut = np.abs(det) > 1e-9
        inv = 1 / det[gut]
        s = start[:, None] - drei[gut, 0][None]
        u = (s * p[gut]).sum(2) * inv
        q = np.cross(s, e1[gut][None])
        v = (q @ d) * inv
        weg = (q * e2[gut][None]).sum(2) * inv
        weg = np.where((u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (weg > 1e-3), weg, 1e9).min(1, initial=1e9)
        frei[:, i] = np.clip(weg / weit, 0, 1) ** 0.6
    return frei.mean(1)


def _verdeckung_einer(auftrag) -> np.ndarray:
    orte, normale, drei, form = auftrag
    # in kleinen Kacheln: weniger Speicher, und je Kachel sind nur wenige Dreiecke in Reichweite
    orte, frei = orte.reshape(*form, 3), np.ones(form)
    for y in range(0, form[0], 8):
        for x in range(0, form[1], 8):
            teil = orte[y:y + 8, x:x + 8]
            frei[y:y + 8, x:x + 8] = verdeckung(teil.reshape(-1, 3), normale, drei).reshape(teil.shape[:2])
    return frei


class Haus:
    def __init__(self, name: str, saat=1):
        self.name = name
        self.flaechen: list[Flaeche] = []
        self.rng = np.random.default_rng(saat)
        self.gespiegelt = False                           # fertiges Modell links-rechts umkehren (samt Textur)

    def flaeche(self, a, b, c, d, maler, rampe, **mehr):
        self.flaechen.append(Flaeche((a, b, c, d), maler, rampe, **mehr))

    def aussen(self, ecken, zu, maler, rampe, **mehr):
        """Fläche, deren Vorderseite nach `zu` zeigt; tauscht dafür links und rechts, wenn nötig"""
        f = Flaeche(ecken, maler, rampe, **mehr)
        if f.normale @ np.array(zu, float) < 0:
            a, b, c, d = ecken
            if mehr.get("umriss"):
                mehr["umriss"] = [(1 - u, v) for u, v in mehr["umriss"]][::-1]
            f = Flaeche((b, a, d, c), maler, rampe, **mehr)
        self.flaechen.append(f)

    def quader(self, ecke0, ecke1, maler, rampe, ohne="", **mehr):
        """Achsenparalleler Quader; `ohne`: Seiten, die niemand sieht (Buchstaben aus nsowtu: -z, +z, +x, -x, oben, unten)"""
        x0, y0, z0 = np.minimum(ecke0, ecke1)
        x1, y1, z1 = np.maximum(ecke0, ecke1)
        seiten = {
            "n": ((x1, y1, z0), (x0, y1, z0), (x0, y0, z0), (x1, y0, z0)),
            "s": ((x0, y1, z1), (x1, y1, z1), (x1, y0, z1), (x0, y0, z1)),
            "o": ((x1, y1, z1), (x1, y1, z0), (x1, y0, z0), (x1, y0, z1)),
            "w": ((x0, y1, z0), (x0, y1, z1), (x0, y0, z1), (x0, y0, z0)),
            "t": ((x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)),
            "u": ((x0, y0, z1), (x1, y0, z1), (x1, y0, z0), (x0, y0, z0)),
        }
        for seite, ecken in seiten.items():
            if seite not in ohne:
                self.flaeche(*ecken, maler, rampe, **mehr)

    # ---- Backen

    def _dreiecke(self) -> np.ndarray:
        liste = []
        for f in self.flaechen:
            if f.schnitt:
                continue
            p = f.punkte()
            liste += [(p[0], p[i], p[i + 1]) for i in range(1, len(p) - 1)]
        g = 400.0   # der Boden wirft ebenfalls Schatten zurück
        e = [np.array(p, float) for p in ((-g, BODEN, -g), (g, BODEN, -g), (g, BODEN, g), (-g, BODEN, g))]
        liste += [(e[0], e[1], e[2]), (e[0], e[2], e[3])]
        return np.array(liste)

    def backen(self, breite=1024) -> tuple[Image.Image, list]:
        """Flächen auf den Bogen legen und malen; liefert Bild und je Fläche das Rechteck (x, y)"""
        drei = self._dreiecke()
        auftraege = []
        for f in self.flaechen:
            form = (max(2, int(np.ceil(f.h / 3)) + 1), max(2, int(np.ceil(f.b / 3)) + 1))
            orte = f.orte(np.linspace(0.02, 0.98, form[0]), np.linspace(0.02, 0.98, form[1])).reshape(-1, 3)
            auftraege.append((orte, f.normale, drei, form))
        with ProcessPoolExecutor(8) as gruppe:
            frei = list(gruppe.map(_verdeckung_einer, auftraege, chunksize=8))
        folge = sorted(range(len(self.flaechen)), key=lambda i: (-self.flaechen[i].h, -self.flaechen[i].b))
        platz, x, y, zeile = {}, 1, 1, 0
        gelegt: dict = {}
        fertig = {}
        for i in folge:
            f = self.flaechen[i]
            bild = self._malen(f, frei[i], i)
            schluessel = bild.tobytes() + bytes(str(bild.shape), "ascii")
            if schluessel in gelegt:
                platz[i] = gelegt[schluessel]
                continue
            h, b = bild.shape[:2]
            if x + b + 1 > breite:
                x, y, zeile = 1, y + zeile + 2, 0
            platz[i] = gelegt[schluessel] = (x, y)
            fertig[i] = bild
            x += b + 2
            zeile = max(zeile, h)
        hoehe = y + zeile + 1
        bogen = np.zeros((int(np.ceil(hoehe / 64) * 64), breite, 4), np.uint8)
        for i, bild in fertig.items():
            px, py = platz[i]
            rand = np.pad(bild, ((1, 1), (1, 1), (0, 0)), mode="edge")   # ein Texel Rand gegen fremde Farben an der Kante
            bogen[py - 1:py - 1 + rand.shape[0], px - 1:px - 1 + rand.shape[1]] = rand
        return Image.fromarray(bogen), [platz[i] for i in range(len(self.flaechen))]

    def _malen(self, f: Flaeche, frei: np.ndarray, nummer: int) -> np.ndarray:
        zeilen, spalten = (np.arange(f.h) + 0.5) / f.h, (np.arange(f.b) + 0.5) / f.b
        farbe = f.maler(f, f.orte(zeilen, spalten), np.random.default_rng(1000 + nummer))
        deckend = np.ones((f.h, f.b), bool)
        if farbe.shape[2] == 4:
            deckend, farbe = farbe[..., 3] > 0.5, farbe[..., :3]
        if f.schatten > 0:
            ganz = np.array(Image.fromarray(frei.astype(np.float32)).resize((f.b, f.h), Image.BILINEAR))
            licht = 1 - f.schatten * (1 - np.clip(ganz * 1.3, 0, 1)) * 0.95
            farbe = farbe * licht[..., None]
        palette = RAMPEN[f.rampe]
        # leichtes 2x2-Raster zwischen den Farbstufen
        raster = np.tile(np.array([[-0.5, 0.17], [0.5, -0.17]]), (f.h // 2 + 1, f.b // 2 + 1))[:f.h, :f.b]
        farbe = farbe + raster[..., None] * RASTER.get(f.rampe, 7)
        abstand = (((farbe[:, :, None] - palette[None, None]) ** 2) * np.array([0.3, 0.59, 0.11])).sum(3)
        gemalt = palette[abstand.argmin(2)].astype(np.uint8)
        return np.dstack([gemalt, np.where(deckend, 255, 0).astype(np.uint8)])

    # ---- Schreiben

    def schreiben(self) -> dict:
        ZIEL.mkdir(parents=True, exist_ok=True)
        bogen, plaetze = self.backen()
        bogen.save(ZIEL / f"{self.name}.png", optimize=True)
        b, h = bogen.size
        zeilen = [f"# {self.name} – eigenes Modell, tools/haeuser_grafik.py", f"mtllib {self.name}.mtl"]
        ecken, uv, normalen, gruppen = [], [], [], {"wand": [], "wand__cut": []}
        dreiecke = 0
        for f, (px, py) in zip(self.flaechen, plaetze):
            v0, t0 = len(ecken) + 1, len(uv) + 1
            ecken += f.punkte()
            for u, v in f.umriss:
                uv.append(((px + 0.02 + u * (f.b - 0.04)) / b, 1 - (py + 0.02 + v * (f.h - 0.04)) / h))
            normalen.append(f.normale)
            punkte = [f"{v0 + k}/{t0 + k}/{len(normalen)}" for k in range(len(f.umriss))]
            for k in range(1, len(punkte) - 1):   # gegen den Uhrzeigersinn
                eins, zwei = (punkte[k], punkte[k + 1]) if self.gespiegelt else (punkte[k + 1], punkte[k])
                gruppen["wand__cut" if f.schnitt else "wand"].append(f"f {punkte[0]} {eins} {zwei}")
                dreiecke += 1
        seite = np.array([-1 if self.gespiegelt else 1, 1, 1])
        zeilen += ["v %.3f %.3f %.3f" % tuple(e * seite) for e in ecken]
        zeilen += ["vt %.6f %.6f" % t for t in uv]
        zeilen += ["vn %.4f %.4f %.4f" % tuple(n * seite) for n in normalen]
        for name, inhalt in gruppen.items():
            if inhalt:
                zeilen += [f"usemtl {name}"] + inhalt
        (ZIEL / f"{self.name}.obj").write_text("\n".join(zeilen) + "\n", encoding="utf8", newline="\n")
        (ZIEL / f"{self.name}.mtl").write_text("".join(f"newmtl {name}\nKd 1 1 1\nmap_Kd {self.name}.png\n\n"
            for name, inhalt in gruppen.items() if inhalt), encoding="utf8", newline="\n")
        return {"dreiecke": dreiecke, "flaechen": len(self.flaechen), "bogen": bogen.size, "farben": len(bogen.convert("RGB").getcolors(99999))}
