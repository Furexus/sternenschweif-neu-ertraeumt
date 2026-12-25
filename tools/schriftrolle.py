"""Schriftrolle des Beute- und Eselfachs im Inventar (ui/screens/LootPanel.tscn): Pixel für Pixel in den Farben der
Inventarpalette (dsa_inv.hex) gezeichnet, Maße nach dem Entwurf des Nutzers vom 25.12.2026. Zwei Rollen, dazwischen ein
geschlossenes Pergament ohne Risse. Oben links ist die Rolle weggebrannt, damit Portrait, Lebensbalken und Heldenpfeil frei bleiben.

Das zerknitterte linke Ende der oberen Rolle ist ein eigenes Bild (scroll_end.png): Es rollt sich erst nach dem Ausfahren auf den Rucksack.

    python tools/schriftrolle.py        -> godot/assets/eigen/ui/character_screen/, danach --import
"""
import math
import random
from pathlib import Path

from PIL import Image

ORDNER = Path(__file__).resolve().parent.parent / "godot/assets/eigen/ui/character_screen"
BREITE, HOEHE = 147, 304
ROLLE_OBEN, ROLLE_UNTEN = 28, 23
PAPIER_LINKS = 3         # das Papier beginnt etwas weiter rechts als die Rollen
BRAND = (26, 13)         # so viel bleibt oben links frei
SCHATTEN_LINKS = 20
ENDE = (27, 40)          # linkes Ende der oberen Rolle: Breite, Höhe


def farbe(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


PALETTE = [farbe(z.strip()) for z in (ORDNER / "dsa_inv.hex").read_text().splitlines() if z.strip()]


def passend(text):
    ziel = farbe(text)
    return min(PALETTE, key=lambda p: sum((a - b) ** 2 for a, b in zip(p[:3], ziel[:3])))


# dunkel -> hell
STUFEN = [passend(f) for f in ("300800", "4f0700", "652208", "743108", "834314", "924910", "a25930", "b26941", "c37951", "d38a61")]
FLAECHE = STUFEN[5]
KOHLE = [passend(f) for f in ("000000", "200800", "300800", "4f0700", "652208", "743108")]


class Rauschen:
    """Weiches Rauschen über x, je Zeile eigen: ergibt die langen waagerechten Streifen der gemalten Rollen"""

    def __init__(self, zufall, laenge):
        self.laenge = laenge
        self.werte = {}
        self.zufall = zufall

    def __call__(self, x, zeile=0):
        lage = x / self.laenge
        i, t = int(math.floor(lage)), lage % 1
        a, b = (self.werte.setdefault((k, zeile), self.zufall.uniform(-1, 1)) for k in (i, i + 1))
        return a + (b - a) * t * t * (3 - 2 * t)


def durchhang(x):
    """So weit hängt das abgerissene Ende links herab"""
    t = min(max((7 - x) / 17, 0), 1)
    return round(9 * t * t * (3 - 2 * t))


def rolle(hoehe, saat, sprung, ende=0):
    """Aufgerolltes Pergament: Licht im oberen Drittel, Maserung längs, ausgefranste Kanten, ein Sprung. `ende`: so weit läuft
    die Rolle links über die Schriftrolle hinaus (Nullpunkt des Bilds entsprechend verschoben), abgerissen und zerknittert"""
    zufall = random.Random(saat)
    lang, kurz, kante_o, kante_u, breit = (Rauschen(zufall, n) for n in (26, 7, 17, 21, 40))
    bild = Image.new("RGBA", (ende + BREITE, hoehe + (12 if ende else 0)))
    riss = Rauschen(zufall, 2)
    # Helligkeit quer über die Rolle: (Lage 0..1, Stufe)
    verlauf = [(0, 2.2), (0.10, 4.2), (0.22, 6.2), (0.34, 8.0), (0.44, 7.4), (0.56, 5.6), (0.70, 4.6), (0.82, 3.0), (0.93, 1.8), (1, 1.0)]
    for x in range(-ende, BREITE):
        oben = 0 if x < 3 and not ende else round(0.6 + 0.8 * kante_o(x))
        unten = hoehe - 1 - (0 if x < 3 and not ende else round(0.6 + 0.8 * kante_u(x)))
        oben = max(0, oben)
        unten = min(hoehe - 1, unten)
        if ende:
            oben, unten = oben + durchhang(x), unten + durchhang(x)
        for y in range(oben, unten + 1):
            lage = (y - oben) / (unten - oben) + 0.035 * breit(x)
            lage = min(max(lage, 0), 1)
            for (l0, s0), (l1, s1) in zip(verlauf, verlauf[1:]):
                if lage <= l1:
                    stufe = s0 + (s1 - s0) * (lage - l0) / (l1 - l0)
                    break
            stufe += 0.85 * lang(x, y) + 0.35 * kurz(x, y)
            if ende:
                # Knitterfalten: dunkle Kehle, heller Grat, quer über das lose Ende
                mitte = y - durchhang(x)
                for lage_x, neigung, von, bis in ((-14, 0.75, 13, 28), (-7, -0.9, 14, 24), (-5, 0.5, 19, 28), (4, -0.55, 17, 27)):
                    falte = x - (lage_x + neigung * (mitte - 20) + 0.9 * riss(y, lage_x))
                    if not von <= mitte < bis:
                        continue
                    if -0.5 <= falte < 0.5:
                        stufe -= 2.4
                    elif 0.5 <= falte < 1.5 + riss(y, 60 + lage_x):
                        stufe += 1.4
                    elif -3.5 <= falte < -0.5:
                        stufe -= 0.9
                # abgerissene Kante
                rand = x - (-ende + 3.6 + 2.0 * riss(y, 77) + 2.4 * kurz(y, 78))
                if rand < 0:
                    continue
                if rand < 1:
                    stufe = 0
                elif rand < 2:
                    stufe = max(stufe, 8)
            if y in (oben, unten) or x == 0 and not ende:
                stufe = 0 if y != oben else 2
            elif x == 1 and not ende:
                stufe += 1.6          # Schnittkante am Ende der Rolle
            elif x == 2 and not ende:
                stufe -= 1.4
            bild.putpixel((ende + x, y), STUFEN[min(max(round(stufe), 0), len(STUFEN) - 1)])
    # Ein Sprung läuft schräg über die Rolle, darunter eine helle Kante
    x, y = ende + BREITE * sprung, hoehe * 0.30
    schluss = x + 52
    while x < min(schluss, bild.width - 6) and y < hoehe - 4:
        for dx in range(zufall.choice((2, 3, 4))):
            bild.putpixel((int(x) + dx, int(y)), STUFEN[1])
            if zufall.random() < 0.7:
                bild.putpixel((int(x) + dx, int(y) + 1), STUFEN[7])
        x += dx + 1
        y += zufall.choice((0, 1, 1))
    # kurze Schrammen
    for _ in range(9):
        x, y, n = ende + zufall.randrange(8, BREITE - 16), zufall.randrange(4, hoehe - 5), zufall.randrange(3, 9)
        for dx in range(n):
            alt = bild.getpixel((x + dx, y))
            if alt in STUFEN:
                bild.putpixel((x + dx, y), STUFEN[max(0, STUFEN.index(alt) - 2)])
    return bild


def papier(bild, von, bis):
    """Geschlossene Fläche; links dunkler wie unter einer gewölbten Kante, unter den Rollen ein Schlagschatten"""
    zufall = random.Random(5)
    kante, zunge = Rauschen(zufall, 19), Rauschen(zufall, 5)
    for y in range(von, bis):
        for x in range(PAPIER_LINKS, BREITE):
            links = x - PAPIER_LINKS
            weite = SCHATTEN_LINKS + 3.5 * kante(y) + 1.8 * zunge(y, 1)
            stufe = 2 + 3.2 * links / weite
            stufe = min(stufe, 5)
            # Übergänge gezackt statt gepunktet
            stufe += 0.35 * zunge(y, 2 + links // 5) if stufe < 5 else 0
            unter_rolle = min((y - von) / 1.7, (bis - 1 - y) / 1.2) + 1.2 + 0.7 * kante(x, 9)
            stufe = min(stufe, unter_rolle, 5)
            if x >= BREITE - 4:   # Schatten der Schiene
                stufe = min(stufe, 4)
            if links == 0:
                stufe = 0
            elif links == 1:
                stufe = max(stufe, 3)
            bild.putpixel((x, y), STUFEN[min(max(round(stufe), 0), 5)])


def ausbrennen(bild, null):
    """Die linke obere Ecke der Rolle ist verbrannt: gezackter Rand, verkohlt bis hinein ins Pergament. `null`: Spalte des
    Bilds, in der die Schriftrolle beginnt"""
    zufall = random.Random(11)
    zacke, fein = Rauschen(zufall, 5), Rauschen(zufall, 2)
    b, h = BRAND

    def verbrannt(x, y):
        tiefe = h + 0.6 + 1.0 * zacke(x) + 0.7 * fein(x)      # untere Kante, nie über dem freien Bereich
        rechts = b + 3.5 + 2.0 * zacke(y, 1) + 1.2 * fein(y, 1) - 0.35 * y
        ecke = (max(x - b + 5, 0) / 9) ** 2 + (max(y - h + 6, 0) / 8) ** 2 > 1.6
        return x < b and y < h - 1 or y < max(tiefe, h - 1) and x < rechts and not ecke

    loch = {(x, y) for x in range(-null, b + 12) for y in range(h + 6) if verbrannt(x, y)}
    for x in range(-null, b + 22):
        for y in range(h + 12):
            if (x, y) in loch:
                bild.putpixel((null + x, y), (0, 0, 0, 0))
                continue
            if not bild.getpixel((null + x, y))[3]:
                continue
            weg = min(math.hypot(x - u, y - v) for u, v in loch) + 0.9 * zacke(x, 5 + y // 3) + 0.5 * fein(x, 40 + y)
            if weg < 7:
                stufe = min(max(int(weg - 0.4), 0), len(KOHLE) - 1)
                neu = KOHLE[stufe]
                if sum(neu) < sum(bild.getpixel((null + x, y))):
                    bild.putpixel((null + x, y), neu)


def main():
    innen = Image.new("RGBA", (BREITE, HOEHE))
    papier(innen, ROLLE_OBEN - 2, HOEHE - ROLLE_UNTEN + 2)
    innen.alpha_composite(rolle(ROLLE_UNTEN, 8, 0.16), (0, HOEHE - ROLLE_UNTEN))
    # Rolle und Ende in einem Zug zeichnen, dann an der Kante trennen: Maserung, Falten und Brandrand laufen durch
    bild = Image.new("RGBA", (ENDE[0] + BREITE, HOEHE))
    bild.alpha_composite(innen, (ENDE[0], 0))
    bild.alpha_composite(rolle(ROLLE_OBEN, 3, 0.62, ENDE[0]), (0, 0))
    ausbrennen(bild, ENDE[0])
    bild.crop((ENDE[0], 0, bild.width, HOEHE)).save(ORDNER / "paper_loot.png")
    bild.crop((0, 0, *ENDE)).save(ORDNER / "scroll_end.png")
    print("paper_loot.png, scroll_end.png")


if __name__ == "__main__":
    main()
