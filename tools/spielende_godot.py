# -*- coding: utf-8 -*-
"""spielende_godot.py - Bilder von Spielende, Outro und Credits nach Godot (G13.2, G13.3, docs/regeln/INTRO_OUTRO.md).

- DEATH.AIF (STAR 0x337): Gefangenschaft bzw. tote Gruppe -> ui/game_over/death.png
- TIME_OUT.AIF (STAR 0x4B3): Salamanderstein verloren bzw. Ingramosch tot -> ui/game_over/time_out.png
- OUTRO1..9.AIF (STAR 0x3A7 + i): Outro der Diskettenfassung -> video/stills/OUTRO01..09.png (Standbild, wenn das
  Video fehlt, `Ui.video`)
- CREDITS.AIF (STAR 0x369): Credits des Originals -> ui/credits/credits.png, Palette credits_palette.json

Quelle ist das Entpackte (`nlt.py unpack`, Bilder mit ihrer eigenen Palette).
Ausgabe (Originaldaten, nicht committen): unter godot/assets/nlt/

Aufruf: python tools/spielende_godot.py [--entpackt extracted/STAR]
"""
import argparse
import os
import shutil
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
BILDER = {"DEATH.png": "ui/game_over/death.png", "TIME_OUT.png": "ui/game_over/time_out.png",
          "CREDITS.png": "ui/credits/credits.png", "CREDITS_palette.json": "ui/credits/credits_palette.json"}
BILDER.update({"OUTRO%d.png" % i: "video/stills/OUTRO%02d.png" % i for i in range(1, 10)})


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--entpackt", default=os.path.join(REPO, "extracted", "STAR"))
    ap.add_argument("-o", "--ziel", default=os.path.join(REPO, "godot", "assets", "nlt"))
    args = ap.parse_args()
    for quelle, ziel in BILDER.items():
        pfad = os.path.join(args.entpackt, "AIF", quelle)
        if not os.path.exists(pfad):
            sys.exit("%s fehlt: zuerst python tools/nlt.py unpack CD/1/DATA/STAR.DAT -o extracted" % pfad)
        os.makedirs(os.path.dirname(os.path.join(args.ziel, ziel)), exist_ok=True)
        shutil.copyfile(pfad, os.path.join(args.ziel, ziel))
    print("Spielende, Outro, Credits: %d Dateien -> %s" % (len(BILDER), args.ziel))


if __name__ == "__main__":
    main()
