#!/usr/bin/env python3
"""klon_pruefung.py - frischer Klon = unser Stand? (G18.8, CODE_DURCHSICHT_2026-11.md 6)

Wer nur das Repository klont und die Originaldaten hat, soll nach `tools/godot_export.py` dasselbe
Godot-Projekt haben wie wir. Zwei Betriebsarten:

    python tools/klon_pruefung.py --schreiben       # Fingerabdruck unseres Stands -> tools/klon_fingerabdruck.json
    python tools/klon_pruefung.py --pruefen         # frischer Klon, Pipeline, Vergleich, Import, Tests
    python tools/klon_pruefung.py --pruefen --zweiter-lauf   # dazu: Pipeline ein zweites Mal (idempotent?)
    python tools/klon_pruefung.py --pruefen --vorhanden      # vorhandenen Klon nur neu vergleichen (kein Export)

**Fingerabdruck** (`--schreiben`): je erzeugter Datei unter `godot/assets/nlt/` und `godot/combat/fights/dsa/` eine
Prüfsumme (SHA-256, die ersten 16 Zeichen) über den normalisierten Inhalt: Zeilenenden vereinheitlicht, in
`.tscn`/`.tres` ohne `uid="…"`, bei `.import` nur `source_file` und `[params]`, Bilder über die Pixel statt über die
Datei; `.uid`-Dateien und `export_manifest.json` zählen nicht. Dazu der Commit, die Umgebung (Python, Pillow, numpy,
ffmpeg, Godot) und Größe und SHA-256 der Originaldaten (nur Prüfsummen, keine Daten). Verfolgte Dateien prüft Git
selbst. Geänderte verfolgte Dateien unter `tools/` brechen ab (der Fingerabdruck gehört zu einem Commit); andere
geänderte Dateien der Arbeitskopie werden vermerkt.

**Prüfung** (`--pruefen`, Bericht nach `screens/klon_pruefung.txt`, Exitcode 0 nur, wenn alles sauber ist):

1. `git clone` des Repositorys (Stand HEAD) nach `--ziel` (Standard `../sternenschweif-klon`); die Originaldaten
   (`gamedata/`, `gamedata_eng/`, `CD/`) kommen als Verzeichnisverbindungen (Junctions) dazu, nur lesend genutzt.
2. Prüfsummen der Originaldaten gegen den Fingerabdruck: Abweichung = andere Fassung des Spiels, Abbruch.
3. `python tools/godot_export.py` vollständig.
4. `git status --porcelain` im Klon: Keine verfolgte Datei darf sich ändern, keine neue entstehen.
5. Erzeugte Dateien gegen den Fingerabdruck: fehlende, zusätzliche, abweichende - nach Ordner gruppiert.
6. Godot `--headless --import`: keine Fehler, keine Meldungen über ungültige UIDs.
7. `tests/RunTests.tscn -- --fight=melee` (alle Prüfszenen und eine Kampfgruppe): Exitcode 0.

Umgebungsunterschiede (andere Godot-, ffmpeg-, Pillow-Version) meldet der Bericht als Warnung.
"""
import argparse
import datetime
import hashlib
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from godot_export import GODOT, pruefsummen  # noqa: E402
from quellen import REPO  # noqa: E402

FINGERABDRUCK = REPO / "tools" / "klon_fingerabdruck.json"
BERICHT = REPO / "screens" / "klon_pruefung.txt"
## Erzeugte Ordner (relativ zum Repository), deren Dateien der Fingerabdruck erfasst
ORDNER = ["godot/assets/nlt", "godot/combat/fights/dsa"]
## Originaldaten, die der Klon als Verzeichnisverbindung bekommt
ORIGINALE = ["gamedata", "gamedata_eng", "CD"]
OHNE = {"export_manifest.json"}
BILDER = {".png", ".jpg", ".jpeg", ".bmp", ".webp"}
TEXTE = {".tscn", ".tres", ".import", ".json", ".gd", ".txt", ".fnt", ".csv", ".cfg", ".md", ".devt", ".dtlk"}
UID = re.compile(r' uid="uid://[a-z0-9]*"')
## Meldungen beim Import, die als Fehler zählen
IMPORT_FEHLER = re.compile(r"ERROR|SCRIPT ERROR|invalid UID|Unrecognized UID", re.IGNORECASE)
## Bekannte Meldungen von Godot 4.4-rc1 ohne Bezug zum Projekt: der Fortschrittsdialog des Editors beim Import ohne
## Fenster und die Ressourcen, die beim Beenden noch belegt sind
IMPORT_BEKANNT = re.compile(r"progress dialog|tasks\.has\(p_task\)|resources still in use at exit")


# --- Fingerabdruck -------------------------------------------------------------------------------------------------

def normalisiert(pfad):
    """Prüfsumme (16 Hex-Zeichen) über den normalisierten Inhalt einer Datei"""
    endung = pfad.suffix.lower()
    h = hashlib.sha256()
    if endung in BILDER:
        try:
            from PIL import Image
            with Image.open(pfad) as bild:
                h.update(("%s %dx%d\n" % (bild.mode, *bild.size)).encode())
                h.update(bild.tobytes())
                return h.hexdigest()[:16]
        except Exception:   # kein lesbares Bild: über die Bytes
            pass
    daten = pfad.read_bytes()
    if endung in TEXTE:
        text = daten.decode("utf-8", errors="replace").replace("\r\n", "\n")
        if endung == ".import":
            zeilen = text.split("\n")
            behalten = [z for z in zeilen if z.startswith("source_file=")]
            if "[params]" in zeilen:
                behalten += zeilen[zeilen.index("[params]"):]
            text = "\n".join(behalten)
        elif endung in (".tscn", ".tres"):
            text = UID.sub("", text)
        daten = text.encode("utf-8")
    h.update(daten)
    return h.hexdigest()[:16]


def _eintrag(args):
    wurzel, rel = args
    return rel, normalisiert(Path(wurzel) / rel)


def erzeugte_dateien(wurzel):
    """Pfade (relativ zu `wurzel`, mit /) aller erzeugten Dateien unter ORDNER"""
    out = []
    for ordner in ORDNER:
        basis = wurzel / ordner
        if not basis.exists():
            continue
        for dirpath, _dirs, files in os.walk(basis):
            for name in files:
                if name.endswith(".uid") or name in OHNE:
                    continue
                out.append((Path(dirpath) / name).relative_to(wurzel).as_posix())
    return sorted(out)


def fingerabdruck(wurzel):
    dateien = erzeugte_dateien(wurzel)
    with ProcessPoolExecutor() as pool:
        return dict(pool.map(_eintrag, [(str(wurzel), rel) for rel in dateien], chunksize=256))


def _ausgabe(befehl, cwd=None):
    try:
        r = subprocess.run(befehl, cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        return (r.stdout + r.stderr).strip().split("\n")[0]
    except OSError:
        return "nicht gefunden"


def umgebung():
    try:
        import PIL
        pillow = PIL.__version__
    except ImportError:
        pillow = "fehlt"
    try:
        import numpy
        numpy_version = numpy.__version__
    except ImportError:
        numpy_version = "fehlt"
    return {"python": sys.version.split()[0], "pillow": pillow, "numpy": numpy_version,
            "ffmpeg": _ausgabe(["ffmpeg", "-version"]), "godot": _ausgabe([GODOT, "--version"])}


def git(*args, cwd=REPO):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, encoding="utf-8",
                          errors="replace").stdout


def schreiben():
    git("update-index", "-q", "--refresh")   # nur neu geschriebene, inhaltlich gleiche Dateien zählen nicht
    geaendert = [z[3:] for z in git("status", "--porcelain", "--untracked-files=no").splitlines() if z.strip()]
    werkzeuge = [p for p in geaendert if p.startswith("tools/")]
    if werkzeuge:
        sys.exit("Abbruch: geänderte Werkzeuge in der Arbeitskopie (erst committen): %s" % ", ".join(werkzeuge))
    start = time.time()
    dateien = fingerabdruck(REPO)
    daten = {"commit": git("rev-parse", "--short", "HEAD").strip(),
             "zeit": datetime.datetime.now().isoformat(timespec="seconds"),
             "umgebung": umgebung(), "eingaben": pruefsummen(), "ordner": ORDNER,
             "arbeitskopie_geaendert": geaendert, "dateien": dateien}
    # eine Datei je Zeile, damit Git-Diffs zeigen, was sich geändert hat
    kopf = {k: v for k, v in daten.items() if k != "dateien"}
    text = json.dumps(kopf, ensure_ascii=False, indent=1)[:-2] + ',\n "dateien": {\n'
    text += ",\n".join("  %s: %s" % (json.dumps(k, ensure_ascii=False), json.dumps(v)) for k, v in dateien.items())
    text += "\n }\n}\n"
    FINGERABDRUCK.write_text(text, encoding="utf-8", newline="\n")
    print("%d Dateien in %.0f s -> %s" % (len(dateien), time.time() - start, FINGERABDRUCK.relative_to(REPO)))
    if geaendert:
        print("Hinweis: geänderte verfolgte Dateien in der Arbeitskopie (vermerkt): %s" % ", ".join(geaendert))


# --- Prüfung -------------------------------------------------------------------------------------------------------

class Bericht:
    def __init__(self):
        self.zeilen = []
        self.fehler = []
        self.warnungen = []

    def __call__(self, text=""):
        print(text, flush=True)
        self.zeilen.append(text)

    def fehlschlag(self, schritt, text):
        self.fehler.append(schritt)
        self("FEHLER %s: %s" % (schritt, text))

    def warnung(self, text):
        self.warnungen.append(text)
        self("Warnung: %s" % text)

    def speichern(self):
        BERICHT.parent.mkdir(parents=True, exist_ok=True)
        BERICHT.write_text("\n".join(self.zeilen) + "\n", encoding="utf-8")


def _junction(ziel, quelle):
    subprocess.run(["cmd", "/c", "mklink", "/J", str(ziel), str(quelle)], check=True, capture_output=True)


def _ist_verbindung(pfad):
    try:
        return pfad.is_junction() or pfad.is_symlink()
    except OSError:
        return False


def klon_entfernen(ziel):
    """Einen früheren Klon löschen: erst die Verbindungen zu den Originaldaten lösen (nur die Verbindung, nicht
    ihr Inhalt), dann den Rest. Nur Ordner mit der Marke dieses Skripts."""
    # Marke oder (nach einem abgebrochenen Löschen ohne Marke) ein Klon dieses Repositorys
    herkunft = git("config", "--get", "remote.origin.url", cwd=ziel).strip() if (ziel / ".git").exists() else ""
    if not (ziel / ".git" / "klon_pruefung").exists() and Path(herkunft or "-").resolve() != REPO:
        sys.exit("Abbruch: %s gibt es schon und ist kein Klon dieses Skripts" % ziel)
    for name in ORIGINALE:
        p = ziel / name
        if _ist_verbindung(p):
            os.rmdir(p)   # löst nur die Verbindung
        elif p.exists():
            sys.exit("Abbruch: %s ist keine Verbindung – nicht löschen" % p)

    def schreibbar(funktion, pfad, _fehler):   # Git-Objekte sind schreibgeschützt
        os.chmod(pfad, stat.S_IWRITE)
        funktion(pfad)

    shutil.rmtree(ziel, onexc=schreibbar)


def klonen(ziel, b):
    if ziel.exists():
        klon_entfernen(ziel)
    subprocess.run(["git", "clone", "--quiet", str(REPO), str(ziel)], check=True)
    (ziel / ".git" / "klon_pruefung").write_text("Klon von tools/klon_pruefung.py\n", encoding="utf-8")
    for name in ORIGINALE:
        if (REPO / name).exists():
            _junction(ziel / name, REPO / name)
    b("Klon %s (Commit %s), Originaldaten verbunden: %s" % (ziel, git("rev-parse", "--short", "HEAD", cwd=ziel).strip(),
      ", ".join(n for n in ORIGINALE if (ziel / n).exists())))


def pipeline(ziel, b, log_name):
    log = REPO / "screens" / log_name
    start = time.time()
    r = subprocess.run([sys.executable, "tools/godot_export.py"], cwd=ziel, capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    log.write_text(r.stdout + r.stderr, encoding="utf-8")
    zeilen = [z for z in r.stdout.splitlines() if z.strip()]
    b("Pipeline: %s (%.0f s, Protokoll %s)" % (zeilen[-1] if zeilen else "keine Ausgabe", time.time() - start,
                                              log.relative_to(REPO)))
    if r.returncode != 0:
        b.fehlschlag("3 Pipeline", "Exitcode %d" % r.returncode)
        return False
    return True


def git_sauber(ziel, b, schritt):
    status = [z for z in git("status", "--porcelain", cwd=ziel).splitlines() if z.strip()]
    if status:
        b.fehlschlag(schritt, "%d verfolgte bzw. neue Dateien geändert:" % len(status))
        for z in status[:40]:
            b("    " + z)
        if len(status) > 40:
            b("    … und %d weitere" % (len(status) - 40))
    else:
        b("%s: git status sauber" % schritt)


def _gruppe(rel):
    teile = rel.split("/")
    return "/".join(teile[:4 if teile[1] == "assets" else 3])


def vergleich(ziel, soll, b, schritt):
    ist = fingerabdruck(ziel)
    fehlend = sorted(set(soll) - set(ist))
    zusaetzlich = sorted(set(ist) - set(soll))
    anders = sorted(k for k in set(soll) & set(ist) if soll[k] != ist[k])
    b("%s: %d Dateien im Klon, %d im Fingerabdruck; %d fehlen, %d zusätzlich, %d abweichend"
      % (schritt, len(ist), len(soll), len(fehlend), len(zusaetzlich), len(anders)))
    for titel, liste in (("fehlen im Klon (nur bei uns)", fehlend), ("zusätzlich im Klon", zusaetzlich),
                         ("abweichend", anders)):
        if not liste:
            continue
        gruppen = {}
        for rel in liste:
            gruppen.setdefault(_gruppe(rel), []).append(rel)
        b("  %s:" % titel)
        for g, dateien in sorted(gruppen.items()):
            b("    %-45s %5d   z. B. %s" % (g, len(dateien), ", ".join(d.split("/")[-1] for d in dateien[:3])))
    if fehlend or zusaetzlich or anders:
        b.fehlschlag(schritt, "erzeugte Dateien weichen vom Fingerabdruck ab")
    return ist


def godot_import(ziel, b):
    r = subprocess.run([GODOT, "--headless", "--path", str(ziel / "godot"), "--import"], capture_output=True,
                       text=True, encoding="utf-8", errors="replace")
    zeilen = (r.stdout + r.stderr).splitlines()
    (REPO / "screens" / "klon_import.log").write_text("\n".join(zeilen), encoding="utf-8")
    treffer = [z for z in zeilen if IMPORT_FEHLER.search(z) and not IMPORT_BEKANNT.search(z)]
    if treffer or r.returncode != 0:
        b.fehlschlag("6 Import", "Exitcode %d, %d Meldungen (screens/klon_import.log):" % (r.returncode, len(treffer)))
        for z in treffer[:30]:
            b("    " + z.strip())
    else:
        b("6 Import: keine Fehler, keine UID-Meldungen")


def tests(ziel, b):
    start = time.time()
    r = subprocess.run([GODOT, "--headless", "--path", str(ziel / "godot"), "res://tests/RunTests.tscn", "--",
                        "--fight=melee"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    zeilen = (r.stdout + r.stderr).splitlines()
    (REPO / "screens" / "klon_tests.log").write_text("\n".join(zeilen), encoding="utf-8")
    ergebnis = [z for z in zeilen if "Prüfungen," in z or z.strip().startswith("FEHLER")]
    b("7 Tests (%.0f s): %s" % (time.time() - start, "; ".join(z.strip() for z in ergebnis) or "keine Ausgabe"))
    if r.returncode != 0:
        b.fehlschlag("7 Tests", "Exitcode %d (screens/klon_tests.log)" % r.returncode)


def pruefen(args):
    b = Bericht()
    ziel = Path(args.ziel).resolve()
    if REPO in ziel.parents or ziel == REPO:
        sys.exit("Abbruch: der Klon darf nicht im Repository liegen")
    b("Klon-Prüfung %s" % datetime.datetime.now().isoformat(timespec="seconds"))
    if args.vorhanden:
        if not (ziel / ".git" / "klon_pruefung").exists():
            sys.exit("Abbruch: kein Klon in %s (ohne --vorhanden anlegen)" % ziel)
    else:
        klonen(ziel, b)
    datei = ziel / "tools" / "klon_fingerabdruck.json"
    if not datei.exists():
        sys.exit("Abbruch: im Klon fehlt tools/klon_fingerabdruck.json (erst --schreiben und committen)")
    soll = json.loads(datei.read_text(encoding="utf-8"))
    b("Fingerabdruck von Commit %s (%s), %d Dateien" % (soll["commit"], soll["zeit"], len(soll["dateien"])))
    if soll.get("arbeitskopie_geaendert"):
        b.warnung("beim Schreiben waren verfolgte Dateien geändert: %s" % ", ".join(soll["arbeitskopie_geaendert"]))

    # 2. Originaldaten
    eingaben = pruefsummen()
    for name, werte in soll["eingaben"].items():
        if name not in eingaben:
            b.fehlschlag("2 Originaldaten", "%s fehlt" % name)
        elif eingaben[name]["sha256"] != werte["sha256"]:
            b.fehlschlag("2 Originaldaten", "%s ist eine andere Fassung (SHA-256 weicht ab)" % name)
    if b.fehler:
        b.speichern()
        return 1
    b("2 Originaldaten: %d Dateien gleich" % len(soll["eingaben"]))
    jetzt = umgebung()
    for k, v in soll["umgebung"].items():
        if jetzt.get(k) != v:
            b.warnung("Umgebung %s: %s statt %s" % (k, jetzt.get(k), v))

    # 3.–5.
    if not args.vorhanden and not pipeline(ziel, b, "klon_export.log"):
        b.speichern()
        return 1
    git_sauber(ziel, b, "4 Git")
    erster = vergleich(ziel, soll["dateien"], b, "5 Fingerabdruck")
    if args.zweiter_lauf:
        # idempotent: der zweite Lauf muss genau das Ergebnis des ersten liefern
        if pipeline(ziel, b, "klon_export2.log"):
            git_sauber(ziel, b, "4b Git nach dem zweiten Lauf")
            vergleich(ziel, erster, b, "5b zweiter Lauf gegen den ersten")
    # 6.–7.
    godot_import(ziel, b)
    if not args.ohne_tests:
        tests(ziel, b)
    b()
    b("Ergebnis: %s%s" % ("sauber" if not b.fehler else "Fehler in %s" % ", ".join(dict.fromkeys(b.fehler)),
                          " (%d Warnungen)" % len(b.warnungen) if b.warnungen else ""))
    b.speichern()
    print("Bericht: %s" % BERICHT.relative_to(REPO))
    return 1 if b.fehler else 0


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    modus = ap.add_mutually_exclusive_group(required=True)
    modus.add_argument("--schreiben", action="store_true", help="Fingerabdruck unseres Stands schreiben")
    modus.add_argument("--pruefen", action="store_true", help="frischen Klon bauen und vergleichen")
    ap.add_argument("--ziel", default=str(REPO.parent / "sternenschweif-klon"), help="Ordner des Klons")
    ap.add_argument("--zweiter-lauf", action="store_true", help="Pipeline ein zweites Mal (idempotent?)")
    ap.add_argument("--vorhanden", action="store_true", help="vorhandenen Klon nur vergleichen, ohne Export")
    ap.add_argument("--ohne-tests", action="store_true", help="Prüfszenen auslassen")
    args = ap.parse_args()
    if args.schreiben:
        schreiben()
        return 0
    return pruefen(args)


if __name__ == "__main__":
    sys.exit(main())
