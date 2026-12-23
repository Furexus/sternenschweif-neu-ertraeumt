#!/usr/bin/env python3
"""release.py - die ZIP-Datei für ein GitHub-Release bauen und prüfen (ohne Originaldaten)

    python tools/release.py                 # exportieren, Hilfsprogramm bauen, zusammenstellen, prüfen, packen
    python tools/release.py --nur-packen    # build/spiel/ vom letzten Lauf verwenden

Ergebnis: build/release/Sternenschweif-<Version>.zip mit Prüfsumme (.sha256). Der Ordner enthält das Spiel, das
Hilfsprogramm der Einrichtung, Anleitung und Lizenzen, nie nlt.pck. Geprüft wird: nur bekannte Dateien; jede Datei des
Spielpakets stammt aus dem Repository; projekt.zip enthält genau die Dateien des letzten Commits; keine Datei gleicht
einer Originaldatei. Nur mit sauberem Git-Stand. Exitcode 0 = Release ist fertig.
"""
import argparse
import hashlib
import importlib.metadata
import os
import re
import shutil
import subprocess
import sys
import sysconfig
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from auslieferung import ERZEUGT, pck_dateien  # noqa: E402
from quellen import REPO  # noqa: E402
from repo_pruefung import AUSGENOMMEN, QUELLEN  # noqa: E402

BAU = REPO / "build" / "spiel"
ZIEL = REPO / "build" / "release"
TEILE = ["Sternenschweif.exe", "Sternenschweif.console.exe", "Sternenschweif.pck", "lizenzen", "einrichtung"]


def git(*a):
    return subprocess.run(["git", *a], cwd=REPO, capture_output=True, check=True).stdout.decode("utf-8")


def lizenzen(ordner):
    ordner.mkdir(exist_ok=True)
    for p in (REPO / "tools" / "lizenzen").iterdir():
        shutil.copy2(p, ordner / p.name)
    fassung = subprocess.run([str(BAU / "einrichtung" / "ffmpeg" / "ffmpeg.exe"), "-version"], capture_output=True, text=True)
    with open(ordner / "FFMPEG.txt", "a", encoding="utf-8") as f:
        f.write("\n".join(fassung.stdout.splitlines()[:3]) + "\n")
    # Godot (MIT) mit den Lizenzen seiner Bestandteile zeigt das Spiel selbst in den Credits; hier der Verweis
    (ordner / "GODOT.txt").write_text(
        "Godot Engine (Sternenschweif.exe, einrichtung/godot/)\n\nCopyright (c) 2014-present Godot Engine contributors "
        "(see AUTHORS.md).\nCopyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.\n\n" +
        (REPO / "LICENSE").read_text(encoding="utf-8").split("\n\n", 2)[2].split("\n-----")[0] +
        "\nThird-party components: https://github.com/godotengine/godot/blob/master/COPYRIGHT.txt\n", encoding="utf-8")
    # Bestandteile von einrichtung.exe
    shutil.copy2(next(Path(sysconfig.get_config_var("prefix")).glob("LICENSE*.txt")), ordner / "PYTHON.txt")
    for paket in ("pillow", "numpy", "pyinstaller"):
        for d in importlib.metadata.files(paket):
            if re.search(r"dist-info/(licenses/)?(LICENSE|COPYING)[^/]*$", str(d)):
                shutil.copy2(d.locate(), ordner / ("%s.txt" % paket.upper()))
                break


def pruefen(ordner):
    fehler = []
    erlaubt = set(TEILE) | {"ANLEITUNG.txt", "LICENSE.txt", "CREDITS.txt"}
    fehler += ["unerwartet: " + p.name for p in ordner.iterdir() if p.name not in erlaubt]
    fehler += ["Originaldaten: %s" % p for p in ordner.rglob("nlt.pck*")]
    verfolgt = set(git("-c", "core.quotepath=off", "ls-files").splitlines())
    im_projekt = {v[len("godot/"):] for v in verfolgt if v.startswith("godot/")}
    namen = {Path(v).name for v in im_projekt}
    for p in pck_dateien(ordner / "Sternenschweif.pck"):
        p = p.replace("res://", "")
        if p.startswith(ERZEUGT):
            fehler.append("erzeugte Datei im Spielpaket: " + p)
        elif p.startswith(".godot/imported/"):
            n = re.sub(r"-[0-9a-f]{32}\..*$", "", Path(p).name)
            if n not in namen:
                fehler.append("nicht aus dem Repository: " + p)
        elif p.startswith(".godot/exported/"):
            n = re.sub(r"^export-[0-9a-f]{32}-", "", Path(p).stem)
            if n + ".tscn" not in namen and n + ".tres" not in namen:
                fehler.append("nicht aus dem Repository: " + p)
        elif not p.startswith(".godot/") and p != "project.binary":
            n = re.sub(r"\.gdc$", ".gd", re.sub(r"\.remap$", "", p))
            if n not in im_projekt and n + ".import" not in im_projekt:
                fehler.append("nicht aus dem Repository: " + p)
    with zipfile.ZipFile(ordner / "einrichtung" / "projekt.zip") as z:
        im_zip = {i.filename for i in z.infolist() if not i.is_dir()}
        fehler += ["projekt.zip, nicht im Commit: " + n for n in sorted(im_zip - verfolgt)]
    # Byte-Vergleich mit den Originaldaten
    groessen = {}
    for p in ordner.rglob("*"):
        if p.is_file() and p.stat().st_size > 64:
            groessen.setdefault(p.stat().st_size, []).append(p)
    for wurzel in QUELLEN:
        for d, _, dateien in os.walk(REPO / wurzel):
            if AUSGENOMMEN.search(d):
                continue
            for n in dateien:
                q = Path(d) / n
                for p in groessen.get(q.stat().st_size, ()):
                    if hashlib.sha256(p.read_bytes()).digest() == hashlib.sha256(q.read_bytes()).digest():
                        fehler.append("gleich wie Originaldatei %s: %s" % (q.relative_to(REPO), p.name))
    return fehler


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--nur-packen", action="store_true")
    a = ap.parse_args()
    if git("status", "--porcelain").strip():
        sys.exit("Erst committen: projekt.zip entsteht aus dem letzten Commit.")
    if not a.nur_packen:
        for befehl in (["tools/auslieferung.py"] + (["--ohne-pack"] if (BAU / "nlt.pck").exists() else []),
                       ["tools/einrichtung_paket.py"]):
            if subprocess.run([sys.executable, *befehl], cwd=REPO).returncode:
                sys.exit("%s fehlgeschlagen" % befehl[0])
    version = re.search(r'config/version="([\d.]+)"', (REPO / "godot" / "project.godot").read_text(encoding="utf-8")).group(1)
    ordner = ZIEL / ("Sternenschweif-%s" % version)
    if ZIEL.exists():
        shutil.rmtree(ZIEL)
    ordner.mkdir(parents=True)
    for teil in TEILE:
        (shutil.copytree if (BAU / teil).is_dir() else shutil.copy2)(BAU / teil, ordner / teil)
    for name in ("ANLEITUNG.md", "CREDITS.md", "LICENSE"):
        shutil.copy2(REPO / name, ordner / (Path(name).stem + ".txt"))
    lizenzen(ordner / "lizenzen")
    fehler = pruefen(ordner)
    for f in fehler[:40]:
        print("  " + f)
    if fehler:
        print("%d Fehler - keine ZIP-Datei" % len(fehler))
        return 1
    archiv = ordner.with_name(ordner.name + ".zip")
    with zipfile.ZipFile(archiv, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for p in sorted(ordner.rglob("*")):
            if p.is_file():
                z.write(p, p.relative_to(ZIEL))
    with open(archiv, "rb") as f:
        summe = hashlib.file_digest(f, "sha256").hexdigest()
    archiv.with_name(archiv.name + ".sha256").write_text("%s  %s\n" % (summe, archiv.name), encoding="utf-8")
    print("Release: %s (%.0f MB), sauber\nSHA-256: %s" % (archiv, archiv.stat().st_size / 1048576, summe))
    return 0


if __name__ == "__main__":
    sys.exit(main())
