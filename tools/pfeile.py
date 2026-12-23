#!/usr/bin/env python3
"""
pfeile.py - Kachelsatz fuer die Spielermarkierung der Automap bauen

Baut aus vier von Hand gezeichneten Pfeilbildern (ARROW_N/E/S/W.png) einen
Atlas plus Godot-TileSet. Anders als alles andere in tools/ arbeitet dieses
Skript NICHT mit Originaldaten: Quelle und Ergebnis sind eigene Grafiken
(godot/assets/eigen/, deshalb auch nicht von .gitignore ausgeschlossen).

    python pfeile.py godot/assets/eigen/automap

Die Reihenfolge im Atlas ist N, E, S, W - dieselbe wie die CYB-Richtungen
(0=N 1=E 2=S 3=W, siehe nltmap.RICHTUNG), damit eine Blickrichtung direkt
die Atlasspalte ist.
"""

import argparse
import os
import sys

RICHTUNGEN = ["N", "E", "S", "W"]
ATLAS = "pfeile_atlas.png"
TILESET = "pfeile_tileset.tres"


def res_pfad(pfad):
    """Dateipfad -> Godot-'res://'-Pfad (sucht project.godot nach oben)."""
    p = os.path.abspath(pfad)
    ordner = os.path.dirname(p)
    while True:
        if os.path.exists(os.path.join(ordner, "project.godot")):
            return "res://" + os.path.relpath(p, ordner).replace(os.sep, "/")
        eltern = os.path.dirname(ordner)
        if eltern == ordner:
            return "res://" + os.path.basename(p)
        ordner = eltern


def baue(ordner):
    from PIL import Image
    bilder = []
    for r in RICHTUNGEN:
        pfad = os.path.join(ordner, "ARROW_%s.png" % r)
        if not os.path.exists(pfad):
            print("Fehlt: %s" % pfad, file=sys.stderr)
            return 1
        bilder.append(Image.open(pfad).convert("RGBA"))
    groessen = {b.size for b in bilder}
    if len(groessen) != 1:
        print("Pfeile haben unterschiedliche Groessen: %s" % groessen,
              file=sys.stderr)
        return 1
    kachel = bilder[0].size
    atlas = Image.new("RGBA", (kachel[0] * len(bilder), kachel[1]), (0, 0, 0, 0))
    for i, b in enumerate(bilder):
        atlas.paste(b, (i * kachel[0], 0), b)
    png = os.path.join(ordner, ATLAS)
    atlas.save(png)

    tres = os.path.join(ordner, TILESET)
    zeilen = ["%d:0/0 = 0" % i for i in range(len(bilder))]
    inhalt = [
        '[gd_resource type="TileSet" load_steps=3 format=3]',
        '',
        '[ext_resource type="Texture2D" path="%s" id="1_pfeile"]' % res_pfad(png),
        '',
        '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_1"]',
        'texture = ExtResource("1_pfeile")',
        'texture_region_size = Vector2i(%d, %d)' % kachel,
        "\n".join(zeilen),
        '',
        '[resource]',
        'tile_size = Vector2i(%d, %d)' % kachel,
        'sources/0 = SubResource("TileSetAtlasSource_1")',
        '',
    ]
    with open(tres, "w", encoding="utf-8") as f:
        f.write("\n".join(inhalt))
    print("%s (%dx%d) und %s geschrieben - Spalten: %s"
          % (ATLAS, atlas.size[0], atlas.size[1], TILESET, ", ".join(RICHTUNGEN)))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("ordner", help="Ordner mit ARROW_N/E/S/W.png")
    a = ap.parse_args()
    sys.exit(baue(a.ordner))


if __name__ == "__main__":
    main()
