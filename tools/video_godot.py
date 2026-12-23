#!/usr/bin/env python3
"""video_godot.py - die FLI-Videos der CD-Fassung (STARCD.DAT) als Ogg Theora nach
godot/assets/nlt/video/<NAME>.ogv (Godot spielt nur Theora). Liste und Aufrufer: docs/regeln/INTRO_OUTRO.md 1.

Die FLI-Dateien landen dabei in extracted/video/. Braucht ffmpeg mit libtheora im Pfad.

    python tools/video_godot.py            # alle benutzten Videos
    python tools/video_godot.py GOLEM_1    # nur diese
"""
import argparse
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import nlt  # noqa: E402
import quellen  # noqa: E402

REPO = quellen.REPO
ROH = REPO / "extracted" / "video"
ZIEL = REPO / "godot" / "assets" / "nlt" / "video"
# Videos ohne Aufrufstelle im Original (INTRO_OUTRO.md 1)
UNBENUTZT = {"SIRTECH", "MAG_1", "MAG_2", "MAG_3", "USGOLD", "DUMMY"}


def eintraege():
    """[(Name ohne Endung, FLI-Daten)] aus STARCD.DAT"""
    return [(name.rsplit(".", 1)[0], blob) for name, _vorhanden, blob in nlt.read_container(quellen.datei("STARCD.DAT"))]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("nur", nargs="*", help="nur diese Videos (Name ohne Endung)")
    a = ap.parse_args()
    ROH.mkdir(parents=True, exist_ok=True)
    ZIEL.mkdir(parents=True, exist_ok=True)
    fertig = 0
    for name, blob in eintraege():
        if name in UNBENUTZT or not blob or (a.nur and name not in a.nur):
            continue
        fli = ROH / f"{name}.FLI"
        fli.write_bytes(blob)
        ogv = ZIEL / f"{name}.ogv"
        # Pixelgrafik: 320x200 auf 640x400 mit Nachbarpixeln, Theora in hoher Qualität
        befehl = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(fli), "-vf", "scale=640:400:flags=neighbor",
                  # nur Schlüsselbilder: die Zwischenbilder des Theora-Kodierers waren fehlerhaft (Blockartefakte, grüne
                  # Flächen; Nutzermeldung 19.12.2026), ffmpeg und Godot zeigten sie gleich
                  "-c:v", "libtheora", "-q:v", "9", "-g", "1", "-an",
                  # bit-genau: sonst zufällige Ogg-Seriennummern und Encoder-Kennung, jeder Lauf gäbe andere Bytes (G18.8)
                  "-fflags", "+bitexact", "-flags:v", "+bitexact", str(ogv)]
        subprocess.run(befehl, check=True)
        print(f"{name}: {len(blob)} Byte -> {ogv.relative_to(REPO)}")
        fertig += 1
    print(f"{fertig} Videos")
    return 0


if __name__ == "__main__":
    sys.exit(main())
