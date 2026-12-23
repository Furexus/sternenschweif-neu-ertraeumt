"""Kachelbares Pergament fuer die Automap (Nutzerwunsch 21.12.2026).

Quelle ist das Papier der Eigenschaften im Inventar (eigene Grafik
godot/assets/eigen/ui/character_screen/paper_attributes.png, im Godot-Projekt als
9-Patch mit den Raendern 40/34/40/34 benutzt). Gedehnt sieht es auf grossen
Flaechen verzerrt aus, gekachelt zeigen die Raender Absaetze. Dieses Skript baut
daraus ein 9-Patch-Bild, dessen Randstreifen und Mitte gespiegelt aneinandergesetzt
sind (A + gespiegeltes A): wiederholt (NinePatchRect, axis_stretch TILE) gibt es
keine Kanten mehr. Die Ecken bleiben, wie sie sind; die Raender bleiben 40/34.

    python tools/papier_kachel.py
"""

from pathlib import Path

from PIL import Image, ImageOps

WURZEL = Path(__file__).resolve().parent.parent
QUELLE = WURZEL / "godot/assets/eigen/ui/character_screen/paper_attributes.png"
ZIEL = WURZEL / "godot/assets/eigen/ui/automap/paper_tile.png"
RAND_X = 40
RAND_Y = 34


def _gespiegelt_x(bild: Image.Image) -> Image.Image:
    neu = Image.new(bild.mode, (bild.width * 2, bild.height))
    neu.paste(bild, (0, 0))
    neu.paste(ImageOps.mirror(bild), (bild.width, 0))
    return neu


def _gespiegelt_y(bild: Image.Image) -> Image.Image:
    neu = Image.new(bild.mode, (bild.width, bild.height * 2))
    neu.paste(bild, (0, 0))
    neu.paste(ImageOps.flip(bild), (0, bild.height))
    return neu


def main() -> None:
    quelle = Image.open(QUELLE).convert("RGBA")
    breite, hoehe = quelle.size
    mitte_b = breite - 2 * RAND_X
    mitte_h = hoehe - 2 * RAND_Y

    def teil(x: int, y: int, b: int, h: int) -> Image.Image:
        return quelle.crop((x, y, x + b, y + h))

    oben = _gespiegelt_x(teil(RAND_X, 0, mitte_b, RAND_Y))
    unten = _gespiegelt_x(teil(RAND_X, hoehe - RAND_Y, mitte_b, RAND_Y))
    links = _gespiegelt_y(teil(0, RAND_Y, RAND_X, mitte_h))
    rechts = _gespiegelt_y(teil(breite - RAND_X, RAND_Y, RAND_X, mitte_h))
    mitte = _gespiegelt_y(_gespiegelt_x(teil(RAND_X, RAND_Y, mitte_b, mitte_h)))

    ziel = Image.new("RGBA", (2 * RAND_X + 2 * mitte_b, 2 * RAND_Y + 2 * mitte_h))
    ziel.paste(teil(0, 0, RAND_X, RAND_Y), (0, 0))
    ziel.paste(teil(breite - RAND_X, 0, RAND_X, RAND_Y), (RAND_X + 2 * mitte_b, 0))
    ziel.paste(teil(0, hoehe - RAND_Y, RAND_X, RAND_Y), (0, RAND_Y + 2 * mitte_h))
    ziel.paste(teil(breite - RAND_X, hoehe - RAND_Y, RAND_X, RAND_Y), (RAND_X + 2 * mitte_b, RAND_Y + 2 * mitte_h))
    ziel.paste(oben, (RAND_X, 0))
    ziel.paste(unten, (RAND_X, RAND_Y + 2 * mitte_h))
    ziel.paste(links, (0, RAND_Y))
    ziel.paste(rechts, (RAND_X + 2 * mitte_b, RAND_Y))
    ziel.paste(mitte, (RAND_X, RAND_Y))
    ZIEL.parent.mkdir(parents=True, exist_ok=True)
    ziel.save(ZIEL)
    print(f"geschrieben: {ZIEL.relative_to(WURZEL)} ({ziel.width} x {ziel.height})")


if __name__ == "__main__":
    main()
