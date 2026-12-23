#!/usr/bin/env python3
"""auslieferung.py - Spiel ohne Originaldaten exportieren und mit nlt.pck starten (G18.11 a/b, CODE_DURCHSICHT 10.3)

    python tools/auslieferung.py              # nlt.pck bauen, Spiel exportieren, pruefen, Probestart
    python tools/auslieferung.py --ohne-pack  # nur das Spiel (nlt.pck vom letzten Lauf bleibt)

1. `tools/BuildNltPack.tscn` packt alles Erzeugte (`NltPack.DIRS`) nach `build/spiel/nlt.pck` (nach der Pipeline).
2. Export mit der Voreinstellung „Spiel ohne Originaldaten“ (`godot/export_presets.cfg`, Filter `assets/nlt/*`,
   `combat/fights/dsa/*`) nach `build/spiel/Sternenschweif.exe` (Debug-Vorlage mit Konsole).
   Danach Symbol und Versionsangaben in beide EXE (`tools/exe_ressourcen.py`, Werte aus der Voreinstellung).
3. Pruefung: Das Spielpaket `Sternenschweif.pck` darf keine Datei aus diesen Ordnern enthalten.
4. Probestart des exportierten Spiels mit `nlt.pck` daneben (`-- --skip-title`, 600 Frames, ohne Fenster): keine
   Fehlermeldungen ausser den bekannten.

`build/` ist nicht im Repository. Exitcode 0 = alles sauber.
"""
import argparse
import re
import shutil
import struct
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from godot_export import GODOT  # noqa: E402
from quellen import REPO  # noqa: E402

ZIEL = REPO / "build" / "spiel"
## Lizenztexte, die neben dem Spiel liegen (Ordner `lizenzen/`)
LIZENZEN = ["godot/assets/eigen/fonts/comfortaa/OFL.txt", "godot/assets/eigen/fonts/CelticTime_LIZENZ.txt"]
VOREINSTELLUNG = "Spiel ohne Originaldaten"
ERZEUGT = ("assets/nlt/", "combat/fights/dsa/")
## Meldungen ohne Bezug zum Projekt (Beenden von 4.4-rc1)
BEKANNT = re.compile(r"resources still in use at exit|ObjectDB instances leaked")


def pck_dateien(pfad):
    """Pfade im Inhaltsverzeichnis einer Godot-PCK (Format 2 und 3)"""
    d = pfad.read_bytes()
    if d[:4] != b"GDPC":
        raise ValueError("%s ist keine PCK" % pfad)
    version = struct.unpack_from("<I", d, 4)[0]
    off = 20
    if version >= 2:
        off += 12
    verzeichnis = None
    if version >= 3:
        verzeichnis = struct.unpack_from("<Q", d, off)[0]
        off += 8
    off += 16 * 4
    if verzeichnis is not None:
        off = verzeichnis
    anzahl = struct.unpack_from("<I", d, off)[0]
    off += 4
    out = []
    for _ in range(anzahl):
        laenge = struct.unpack_from("<I", d, off)[0]
        off += 4
        out.append(d[off:off + laenge].rstrip(b"\0").decode("utf-8"))
        off += laenge + 32 + (4 if version >= 2 else 0)
    return out


def laufen(befehl, log):
    r = subprocess.run(befehl, cwd=REPO, capture_output=True, text=True, encoding="utf-8", errors="replace")
    log.write_text(r.stdout + r.stderr, encoding="utf-8")
    return r.returncode, (r.stdout + r.stderr).splitlines()


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--ohne-pack", action="store_true", help="nlt.pck nicht neu bauen")
    a = ap.parse_args()
    # ohne Pipeline fehlen dem Export die UIDs der erzeugten Dateien (das Spiel stürzt dann beim Laden eines Orts ab)
    if not (REPO / "godot" / "assets" / "nlt" / "export_manifest.json").exists():
        print("Fehler: erst die Pipeline (tools/godot_export.py bzw. tools/einrichtung.py) in diesem Projekt laufen lassen")
        return 1
    ZIEL.mkdir(parents=True, exist_ok=True)
    fehler = 0
    if not a.ohne_pack:
        code, zeilen = laufen([GODOT, "--headless", "--path", "godot", "res://tools/BuildNltPack.tscn", "--",
                               "--out=../build/spiel/nlt.pck"], ZIEL.parent / "nlt_pack.log")
        print("nlt.pck: %s" % next((z for z in zeilen if "Dateien," in z), "keine Ausgabe"))
        fehler += code != 0
    code, _ = laufen([GODOT, "--headless", "--path", "godot", "--export-debug", VOREINSTELLUNG,
                      "../build/spiel/Sternenschweif.exe"], ZIEL.parent / "export.log")
    # der Export speichert die Testkarte neu (Godot-Eigenheit, wie nach --import)
    subprocess.run(["git", "checkout", "--", "godot/locations/maps/testmap.tscn"], cwd=REPO, capture_output=True)
    if code != 0:
        print("FEHLER Export: Exitcode %d (build/export.log)" % code)
        return 1
    # Symbol und Versionsangaben der EXE (Godot braeuchte dafuer rcedit; tools/exe_ressourcen.py)
    code = subprocess.run([sys.executable, str(REPO / "tools" / "exe_ressourcen.py"), str(ZIEL / "Sternenschweif.exe"),
                           str(ZIEL / "Sternenschweif.console.exe")]).returncode
    fehler += code != 0
    # Lizenztexte neben das Spiel (Schriften: Comfortaa unter der SIL OFL verlangt den Text, Celtic Time gemeinfrei)
    (ZIEL / "lizenzen").mkdir(exist_ok=True)
    for quelle in LIZENZEN:
        shutil.copy2(REPO / quelle, ZIEL / "lizenzen" / Path(quelle).name)
    dateien = pck_dateien(ZIEL / "Sternenschweif.pck")
    drin = [p for p in dateien if p.startswith(ERZEUGT) or p.startswith(tuple("res://" + e for e in ERZEUGT))]
    print("Spielpaket: %d Dateien, %.1f MB, davon erzeugt: %d" % (len(dateien), (ZIEL / "Sternenschweif.pck").stat()
                                                                   .st_size / 1048576, len(drin)))
    fehler += bool(drin)
    code, zeilen = laufen([str(ZIEL / "Sternenschweif.console.exe"), "--headless", "--verbose", "--quit-after", "600",
                           "--", "--skip-title", "--mute"], ZIEL.parent / "start.log")
    meldungen = [z for z in zeilen if ("ERROR" in z or "SCRIPT ERROR" in z) and not BEKANNT.search(z)]
    eingehaengt = any("NltPack:" in z for z in zeilen)
    print("Probestart: Exitcode %d, nlt.pck %s, %d Fehlermeldungen (build/start.log)"
          % (code, "eingehängt" if eingehaengt else "NICHT eingehängt", len(meldungen)))
    for z in meldungen[:10]:
        print("   " + z)
    fehler += code != 0 or not eingehaengt
    print("Ergebnis: %s" % ("sauber" if not fehler else "Fehler"))
    return 1 if fehler else 0


if __name__ == "__main__":
    sys.exit(main())
