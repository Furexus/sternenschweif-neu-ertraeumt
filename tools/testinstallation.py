#!/usr/bin/env python3
"""testinstallation.py - einen Ordner wie beim Spieler neu erzeugen (Nutzerwunsch 19.12.2026)

Exportiert das Spiel (`tools/auslieferung.py`), legt bei Bedarf das Hilfsprogramm der Einrichtung an
(`tools/einrichtung_paket.py`) und kopiert alles in einen frischen Ordner: Sternenschweif.exe, die Konsolenfassung,
das Spielpaket, `lizenzen/` und `einrichtung/`.

    python tools/testinstallation.py                     # D:/Sternenschweif-Test, ohne Originaldaten (Einrichtung)
    python tools/testinstallation.py --daten             # mit nlt.pck (neben dem Spiel und im Benutzerordner)
    python tools/testinstallation.py --daten --neues-paket   # nlt.pck vorher aus dem jetzigen Stand neu bauen
    python tools/testinstallation.py --erster-start      # dazu die Frage Vollbild/Fenster wieder stellen lassen
    python tools/testinstallation.py --ohne-export       # nur neu kopieren (der letzte Export in build/spiel/)
    python tools/testinstallation.py --einrichtung-testen    # nlt.pck im Benutzerordner beiseitelegen (.bak)

Das Spiel sucht nlt.pck zuerst im Benutzerordner (%APPDATA%/Sternenschweif/, dort legt die Einrichtung es ab), dann
neben dem Programm. Liegt eins im Benutzerordner, startet auch eine Installation ohne --daten gleich ins Spiel; das
meldet das Werkzeug. Einstellungen und Spielstände teilt jede Installation mit der Entwicklung (derselbe Benutzerordner).
"""
import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from quellen import REPO  # noqa: E402

BUILD = REPO / "build" / "spiel"
STANDARD = Path("D:/Sternenschweif-Test")
TEILE = ["Sternenschweif.exe", "Sternenschweif.console.exe", "Sternenschweif.pck", "lizenzen", "einrichtung"]


def benutzerordner():
    if sys.platform == "win32":
        return Path(os.environ.get("APPDATA", Path.home())) / "Sternenschweif"
    return Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "Sternenschweif"


def laufen(befehl):
    print("> " + " ".join(befehl), flush=True)
    return subprocess.run(befehl, cwd=REPO).returncode


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ordner", nargs="?", default=str(STANDARD), help="Zielordner (Standard: %(default)s)")
    ap.add_argument("--daten", action="store_true", help="nlt.pck neben das Spiel legen (keine Einrichtung)")
    ap.add_argument("--neues-paket", action="store_true", help="nlt.pck vorher neu bauen (mit --daten)")
    ap.add_argument("--ohne-export", action="store_true", help="nicht neu exportieren")
    ap.add_argument("--erster-start", action="store_true", help="Frage Vollbild/Fenster beim nächsten Start stellen")
    ap.add_argument("--einrichtung-testen", action="store_true",
                    help="nlt.pck im Benutzerordner in nlt.pck.bak umbenennen, damit die Einrichtung erscheint")
    a = ap.parse_args()
    ziel = Path(a.ordner)

    # Sicherheit: nur einen leeren Ordner oder eine frühere Testinstallation ersetzen
    if ziel.exists() and any(ziel.iterdir()) and not (ziel / "Sternenschweif.exe").exists():
        sys.exit("%s ist nicht leer und keine Testinstallation - abgebrochen" % ziel)

    if not a.ohne_export:
        befehl = [sys.executable, "tools/auslieferung.py"]
        if not (a.daten and (a.neues_paket or not (BUILD / "nlt.pck").exists())):
            befehl.append("--ohne-pack")
        if laufen(befehl) != 0:
            sys.exit("Export fehlgeschlagen (build/export.log)")
    if not (BUILD / "einrichtung").is_dir():
        if laufen([sys.executable, "tools/einrichtung_paket.py"]) != 0:
            sys.exit("Hilfsprogramm der Einrichtung fehlgeschlagen")
    if a.daten and not (BUILD / "nlt.pck").exists():
        sys.exit("build/spiel/nlt.pck fehlt (ohne --ohne-export bauen lassen)")

    if ziel.exists():
        shutil.rmtree(ziel)
    ziel.mkdir(parents=True)
    for teil in TEILE + (["nlt.pck"] if a.daten else []):
        quelle = BUILD / teil
        if quelle.is_dir():
            shutil.copytree(quelle, ziel / teil)
        elif quelle.exists():
            shutil.copy2(quelle, ziel / teil)
        else:
            print("fehlt: build/spiel/%s" % teil)
    print("Testinstallation: %s%s" % (ziel, " (mit nlt.pck)" if a.daten else " (ohne Originaldaten)"))
    # Explorer merkt sich Symbole je Pfad: ohne Auffrischen zeigt die ersetzte EXE noch das alte (Godot-)Symbol
    if sys.platform == "win32":
        subprocess.run(["ie4uinit.exe", "-show"], capture_output=True)

    benutzer = benutzerordner()
    paket = benutzer / "nlt.pck"
    if a.daten:
        # Das Spiel nimmt das Paket im Benutzerordner vor dem neben dem Programm: dort ebenfalls erneuern
        benutzer.mkdir(parents=True, exist_ok=True)
        shutil.copy2(BUILD / "nlt.pck", paket)
        print("Benutzerordner: nlt.pck erneuert")
    elif a.einrichtung_testen and paket.exists():
        paket.replace(paket.with_suffix(".pck.bak"))
        print("Benutzerordner: nlt.pck -> nlt.pck.bak (zurück: umbenennen oder die Einrichtung neu laufen lassen)")
    elif paket.exists() and not a.daten:
        print("Hinweis: %s liegt vor - das Spiel startet ohne Einrichtung (--einrichtung-testen legt es beiseite)"
              % paket)
    if a.erster_start:
        cfg = benutzer / "settings.cfg"
        if cfg.exists():
            text = cfg.read_text(encoding="utf-8")
            text = text.replace("window_mode_chosen=true", "window_mode_chosen=false")
            cfg.write_text(text, encoding="utf-8")
            print("Einstellungen: beim nächsten Start kommt die Frage Vollbild/Fenster")
    return 0


if __name__ == "__main__":
    sys.exit(main())
