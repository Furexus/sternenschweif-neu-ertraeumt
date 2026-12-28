#!/usr/bin/env python3
"""einrichtung_paket.py - das Hilfsprogramm der Einrichtung neben das exportierte Spiel legen (G18.11 d)

Legt `build/spiel/einrichtung/` an (nach `tools/auslieferung.py`):

    einrichtung/
      einrichtung.exe        das Hilfsprogramm (PyInstaller, falls installiert) - zugleich Python-Ersatz für die
                             Werkzeuge der Pipeline (`einrichtung.exe werkzeug.py …`)
      tools/                 ohne PyInstaller: einrichtung.py und was es braucht (dann ist Python 3 mit Pillow und
                             numpy beim Spieler nötig, `tools/requirements.txt`)
      originaldaten*.json    die Listen der Originaldateien je Fassung (Größen und Prüfsummen)
      projekt.zip            das Projekt ohne Erzeugtes (`git archive HEAD`)
      godot/                 der Godot-Editor für Import und Paketbau (headless; MIT-Lizenz)
      ffmpeg/ffmpeg.exe      für Musik und Videos (die Lizenz der eigenen ffmpeg-Fassung beachten)

Der Bildschirm „Originaldaten einrichten“ ruft `einrichtung/einrichtung.exe` bzw. `python einrichtung/tools/
einrichtung.py` auf. Exitcode 0 = Paket vollständig (mit oder ohne EXE).
"""
import argparse
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from godot_export import GODOT  # noqa: E402
from quellen import REPO  # noqa: E402

ZIEL = REPO / "build" / "spiel" / "einrichtung"
## Was `einrichtung.py` selbst braucht (ohne PyInstaller als Skripte mitgeliefert)
WERKZEUGE = ["einrichtung.py", "cd_abbild.py", "cd_laufwerk.py", "godot_export.py", "quellen.py"]
## Eigene 3D-Grafiken in Arbeit: im Repository, aber noch nicht im Spiel (auch in `godot/export_presets.cfg` ausgenommen)
NOCH_NICHT = ["godot/assets/eigen/buildings", "godot/assets/eigen/nature", "godot/assets/eigen/dungeon", "godot/tools/HouseViewer.tscn",
              "godot/tools/CompareGraphics.tscn", "godot/tests/CheckHouses.tscn", "godot/tests/CheckOwnDungeon.tscn", "tools/daten/koepfe"]
## Standardbibliotheken, die die Werkzeuge der Pipeline benutzen (PyInstaller sieht sie nicht, weil die Werkzeuge
## erst zur Laufzeit aus der Projektkopie geladen werden)
VERSTECKT = ["argparse", "base64", "bisect", "collections", "concurrent.futures", "csv", "ctypes", "datetime", "functools", "glob", "hashlib",
             "html", "io", "itertools", "json", "math", "random", "re", "shutil", "sqlite3", "struct", "subprocess",
             "tempfile", "unicodedata", "wave", "xml.etree.ElementTree", "zipfile", "zlib", "PIL.Image", "PIL.ImageDraw",
             "PIL.ImageFont", "numpy"]


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--ohne-exe", action="store_true", help="kein PyInstaller-Lauf, nur Skripte")
    a = ap.parse_args()
    if ZIEL.exists():
        shutil.rmtree(ZIEL)
    ZIEL.mkdir(parents=True)
    # Projekt ohne Erzeugtes
    # fester Zeitstempel: sonst ändert sich mit jedem Commit jeder Eintrag und das Update lädt das halbe ZIP neu
    subprocess.run(["git", "archive", "--format=zip", "--mtime=2026-01-01 00:00:00 +0000",
                    "-o", str(ZIEL / "projekt.zip"), "HEAD", "--", "."] + [":(exclude)" + p for p in NOCH_NICHT], cwd=REPO, check=True)
    for liste in ("originaldaten.json", "originaldaten_en.json"):
        shutil.copyfile(REPO / "tools" / liste, ZIEL / liste)
    # Godot (Konsolenfassung und Hauptprogramm daneben)
    godot = Path(GODOT)
    (ZIEL / "godot").mkdir()
    for datei in godot.parent.glob(godot.name.replace("_console", "").replace(".exe", "") + "*.exe"):
        shutil.copyfile(datei, ZIEL / "godot" / datei.name)
    # ffmpeg aus dem PATH
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg:
        (ZIEL / "ffmpeg").mkdir()
        shutil.copyfile(ffmpeg, ZIEL / "ffmpeg" / "ffmpeg.exe")
    else:
        print("Warnung: ffmpeg nicht im PATH - Musik und Videos gehen beim Spieler nicht")
    # Hilfsprogramm: EXE, sonst Skripte
    try:
        import PyInstaller  # noqa: F401
        mit_exe = not a.ohne_exe
    except ImportError:
        mit_exe = False
        print("Hinweis: PyInstaller fehlt - Hilfsprogramm als Skripte (beim Spieler ist Python 3 mit Pillow und numpy "
              "nötig). Für eine EXE: python -m pip install pyinstaller")
    if mit_exe:
        bau = REPO / "build" / "pyinstaller"
        befehl = [sys.executable, "-m", "PyInstaller", "--onefile", "--console", "--name", "einrichtung",
                  "--distpath", str(ZIEL), "--workpath", str(bau), "--specpath", str(bau),
                  "--paths", str(REPO / "tools"), "--collect-submodules", "PIL", "--collect-submodules", "numpy"]
        for modul in VERSTECKT:
            befehl += ["--hidden-import", modul]
        befehl.append(str(REPO / "tools" / "einrichtung.py"))
        r = subprocess.run(befehl, cwd=REPO, capture_output=True, text=True, encoding="utf-8", errors="replace")
        if r.returncode != 0:
            print("FEHLER PyInstaller:\n" + "\n".join((r.stdout + r.stderr).splitlines()[-15:]))
            return 1
    else:
        (ZIEL / "tools").mkdir()
        for name in WERKZEUGE:
            shutil.copyfile(REPO / "tools" / name, ZIEL / "tools" / name)
        for liste in ("originaldaten.json", "originaldaten_en.json"):
            shutil.copyfile(REPO / "tools" / liste, ZIEL / "tools" / liste)
    groesse = sum(p.stat().st_size for p in ZIEL.rglob("*") if p.is_file())
    print("Einrichtung %s nach %s (%.0f MB)" % ("mit EXE" if mit_exe else "als Skripte", ZIEL, groesse / 1048576))
    return 0


if __name__ == "__main__":
    sys.exit(main())
