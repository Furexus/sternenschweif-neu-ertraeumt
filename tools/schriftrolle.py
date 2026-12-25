"""Schriftrolle des Beute- und Eselfachs im Inventar (ui/screens/LootPanel.tscn): aus der liegenden Rolle des
Charakterbildschirms (paper_bottom.png) eine hohe, schmale setzen. Nichts wird skaliert: Die Mauerreste am Rand fallen
weg, Rollen und Papierränder werden Pixel für Pixel versetzt aneinandergelegt.

    python tools/schriftrolle.py        -> godot/assets/eigen/ui/character_screen/paper_loot.png, danach --import
"""
from collections import deque
from pathlib import Path

from PIL import Image

ORDNER = Path(__file__).resolve().parent.parent / "godot/assets/eigen/ui/character_screen"
BREITE, HOEHE = 142, 295
ROLLE = (2, 23)          # Zeilen der oberen Rolle in der Vorlage
OBEN = (23, 39)          # Schatten unter der Rolle, Riss rechts
MITTE = (39, 80)         # Papier mit einem Riss links
UNTEN = (80, 109)        # Risse auf beiden Seiten, dunkler Abschluss


def ist_mauer(p):
    r, g, b, a = p
    return a < 128 or max(r, g, b) < 62 or b > r


def freistellen(bild):
    """Mauer vom Rand her wegnehmen (nur, was mit dem Bildrand zusammenhängt)."""
    b, h = bild.size
    px = bild.load()
    offen = deque((x, y) for x in range(b) for y in range(h) if x in (0, b - 1) or y in (0, h - 1))
    besucht = set(offen)
    while offen:
        x, y = offen.popleft()
        if not ist_mauer(px[x, y]):
            continue
        px[x, y] = (0, 0, 0, 0)
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= n[0] < b and 0 <= n[1] < h and n not in besucht:
                besucht.add(n)
                offen.append(n)
    # lose Reste der Mauer: nur das größte zusammenhängende Stück bleibt
    stuecke, gesehen = [], set()
    for y in range(h):
        for x in range(b):
            if (x, y) in gesehen or not px[x, y][3]:
                continue
            stueck, offen = [(x, y)], deque([(x, y)])
            gesehen.add((x, y))
            while offen:
                u, v = offen.popleft()
                for n in ((u + 1, v), (u - 1, v), (u, v + 1), (u, v - 1)):
                    if 0 <= n[0] < b and 0 <= n[1] < h and n not in gesehen and px[n][3]:
                        gesehen.add(n)
                        offen.append(n)
                        stueck.append(n)
            stuecke.append(stueck)
    for stueck in sorted(stuecke, key=len)[:-1]:
        for n in stueck:
            px[n] = (0, 0, 0, 0)
    return bild


def begradigen(rolle):
    """Die Rolle hängt in der Mitte durch und würde beim Kürzen eine Taille bekommen: die Zeilen je Spalte nach oben füllen."""
    px = rolle.load()
    for x in range(14, rolle.width - 14):
        oben = next(y for y in range(rolle.height) if px[x, y][3])
        ziel = 3 if oben > 3 else oben
        for y in range(ziel, oben):
            px[x, y] = px[x, oben] if y == ziel else px[x, oben + 1]
    return rolle


def abstand(p, q):
    return sum(abs(a - b) for a, b in zip(p[:3], q[:3])) if p[3] and q[3] else 200


def schmaler(streifen, breite):
    """Linkes und rechtes Ende behalten, in der Mitte an der unauffälligsten Stelle aneinanderlegen."""
    b, h = streifen.size
    px = streifen.load()
    weg = b - breite
    naht = min(range(breite * 3 // 10, breite * 7 // 10),
               key=lambda x: sum(abstand(px[x, y], px[x + weg, y]) for y in range(h)))
    neu = Image.new("RGBA", (breite, h))
    neu.paste(streifen.crop((0, 0, naht, h)), (0, 0))
    neu.paste(streifen.crop((naht + weg, 0, b, h)), (naht, 0))
    return neu


def main():
    vorlage = freistellen(Image.open(ORDNER / "paper_bottom.png").convert("RGBA"))
    links, _, rechts, _ = vorlage.crop((0, 0, vorlage.width, ROLLE[1])).getbbox()
    zeilen = lambda von, bis: vorlage.crop((links, von, rechts, bis))
    rolle = schmaler(begradigen(zeilen(*ROLLE)), BREITE)
    rolle = rolle.crop((0, rolle.getbbox()[1], BREITE, rolle.height))
    oben, unten = schmaler(zeilen(*OBEN), BREITE), schmaler(zeilen(*UNTEN), BREITE)
    mitte = schmaler(zeilen(*MITTE), BREITE)
    bild = Image.new("RGBA", (BREITE, HOEHE))
    # Papier: das Mittelstück abwechselnd aufrecht und gespiegelt, damit die Ränder weiterlaufen
    start, ende = rolle.height, HOEHE - rolle.height - unten.height + 4   # die Rolle liegt auf dem Papier
    periode = 2 * mitte.height
    quelle, ziel = mitte.load(), bild.load()
    for y in range(start + oben.height, ende):
        for x in range(BREITE):
            n = (y - start - oben.height) % periode
            ziel[x, y] = quelle[x, n if n < mitte.height else periode - 1 - n]
    bild.alpha_composite(oben, (0, start))
    bild.alpha_composite(unten, (0, ende))
    bild.alpha_composite(rolle, (0, 0))
    bild.alpha_composite(rolle.transpose(Image.FLIP_LEFT_RIGHT), (0, HOEHE - rolle.height))
    bild.save(ORDNER / "paper_loot.png")
    print("paper_loot.png", bild.size, "Rolle", rolle.height)


if __name__ == "__main__":
    main()
