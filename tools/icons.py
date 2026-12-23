#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""icons.py - Icon-Grafiken (ICONS.NVF & Co.) aus STAR.DAT nach Godot exportieren.

Kleine 24x24-Symbole, die die 3D-UI in ihre Sockel legt (Zauber, Kampf-
aktionen, Werkzeuge). Ein eigenes Werkzeug statt `nlt.py unpack`, weil die
Godot-Assets direkt aus STAR.DAT entstehen sollen (siehe CLAUDE.md,
Ordnerstruktur) statt über den Umweg `extracted/`.

Befehle
-------
    python tools/icons.py export gamedata/DATA/STAR.DAT \\
           -o godot/assets/nlt/ui/icons
    python tools/icons.py export gamedata/DATA/STAR.DAT \\
           -o godot/assets/nlt/ui/icons --nur 1 5 12
    python tools/icons.py export gamedata/DATA/STAR.DAT --datei ICONS2.NVF \\
           -o godot/assets/nlt/ui/icons2
    python tools/icons.py export CD/1/DATA/STAR.DAT --datei TIMEDISP.NVF \\
           -o godot/assets/nlt/ui/time_display --transparent 1 3 4 5 6 7
"""

import argparse
import os
import sys

HIER = os.path.dirname(os.path.abspath(__file__))


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    unter = ap.add_subparsers(dest="befehl", required=True)
    p = unter.add_parser("export")
    p.add_argument("star", help="Pfad zu STAR.DAT")
    p.add_argument("-o", "--out", required=True)
    p.add_argument("--datei", default="ICONS.NVF",
                   help="Eintragsname im Container (Standard: ICONS.NVF)")
    p.add_argument("--nur", type=int, nargs="*", default=None,
                   help="nur diese Bildnummern exportieren (sonst alle)")
    p.add_argument("--transparent", type=int, nargs="*", default=[],
                   help="in diesen Bildern ist Index 0 durchsichtig (Ebenen, die vor anderen liegen)")
    args = ap.parse_args()

    export(args.star, args.datei, args.out, args.nur, args.transparent)


def export(star, datei, out, nur=None, transparent=(), alle_transparent=False, recs=None, palette=None):
    """Bilder `nur` (None = alle) des NVF-Eintrags `datei` als PNG nach `out`; in `transparent`
    (bzw. allen, `alle_transparent`) ist Index 0 durchsichtig. `recs`: schon gelesener Container.
    `palette`: Farben statt der eigenen Palette des NVF (z. B. die des Bildes, auf dem es liegt)."""
    sys.path.insert(0, HIER)
    import nlt
    if recs is None:
        recs = {n: b for n, _, b in nlt.read_container(star)}
    if datei not in recs:
        raise SystemExit("'%s' nicht in %s gefunden." % (datei, star))
    info = nlt.parse_nvf(recs[datei])
    flach = nlt.flat_palette(palette if palette is not None else info["palette"])

    os.makedirs(out, exist_ok=True)
    from PIL import Image
    indizes = nur if nur is not None else range(len(info["frames"]))
    for i in indizes:
        w, h, px = info["frames"][i]
        bild = Image.frombytes("P", (w, h), bytes(px))
        bild.putpalette(flach)
        ziel = os.path.join(out, "%03d.png" % i)
        if alle_transparent or i in transparent:
            bild.save(ziel, transparency=0)
        else:
            bild.save(ziel)
        print("geschrieben:", ziel)


if __name__ == "__main__":
    main()
