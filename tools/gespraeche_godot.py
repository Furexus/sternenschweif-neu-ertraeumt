#!/usr/bin/env python3
"""gespraeche_godot.py - Gespräche in der Sprache der eingerichteten Originaldaten (LOKALISIERUNG.md 5c)

Die Gesprächsdateien im Repo (`godot/data/dsa/dialogs/*.dtlk`) erzeugt `tools/dsa_ereignisse/gespraeche.py` aus den
deutschen TLK. Die TLK der englischen Fassung ergeben bei 15 von 194 Gesprächen einen anderen Aufbau (andere
Textnummern, ein Stichwort mehr oder weniger, eine Abfolge weniger …). Dieser Pipeline-Schritt erzeugt deshalb bei
anderen als den deutschen Daten alle Gespräche aus den eigenen TLK (`extracted/STAR/TLK`) und schreibt **nur die
Gespräche, deren Aufbau vom Repo abweicht**, nach `godot/assets/nlt/dialogs/<datei>.dtlk`. Beim Laden ersetzt
`EditorFileLoader` die Gespräche mit derselben ID; alle übrigen kommen weiter aus dem Repo (auch Änderungen aus dem
Editor). Unterschiede nur in Titel, Notizen und Partnername zählen nicht: den Namen nimmt das Spiel ohnehin aus den
Originaldaten (`tlk_names.json`, `DialogRunner._partner_name`).

Bei deutschen Daten leert der Schritt nur den Ordner.

    python tools/gespraeche_godot.py                   # Sprache aus tools/quellen.py
    python tools/gespraeche_godot.py --tlk extracted/fassung_test/en/STAR/TLK --ziel extracted/fassung_test/dialogs
"""
import argparse
import contextlib
import io
import json
import shutil
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "tools"))
sys.path.insert(0, str(REPO / "tools" / "dsa_ereignisse"))
import quellen  # noqa: E402

REPO_GESPRAECHE = REPO / "godot" / "data" / "dsa" / "dialogs"
ZIEL = REPO / "godot" / "assets" / "nlt" / "dialogs"


def vergleichbar(gespraech):
    """Ein Gespräch ohne die Angaben, die nur der Anzeige im Editor dienen bzw. aus den Originaldaten kommen"""
    g = json.loads(json.dumps(gespraech))
    g.pop("title", None)
    g.pop("notes", None)
    g.get("nodes", {}).get("start", {}).pop("name", None)
    return g


def erzeugen(tlk, ordner):
    """Alle Gesprächsdateien aus den TLK in `tlk` nach `ordner` -> {Dateiname: Inhalt}"""
    import gespraeche
    gespraeche.setze_tlk(tlk)
    with contextlib.redirect_stdout(io.StringIO()):
        pfade = [erzeuger().schreibe(ordner=ordner, force=True) for erzeuger in gespraeche.DATEIEN]
    return {p.name: json.loads(p.read_text(encoding="utf-8")) for p in pfade}


def abweichungen(erzeugt):
    """{Dateiname: Datei nur mit den abweichenden Gesprächen}"""
    out = {}
    for name, daten in erzeugt.items():
        repo_pfad = REPO_GESPRAECHE / name
        im_repo = {}
        if repo_pfad.exists():
            im_repo = {g["id"]: g for g in json.loads(repo_pfad.read_text(encoding="utf-8"))["dialogs"]}
        anders = [g for g in daten["dialogs"]
                  if g["id"] not in im_repo or vergleichbar(g) != vergleichbar(im_repo[g["id"]])]
        if anders:
            out[name] = {**{k: v for k, v in daten.items() if k != "dialogs"},
                         "_quelle": "Erzeugt von tools/gespraeche_godot.py aus den TLK der eingerichteten "
                                    "Originaldaten: nur die Gespräche, deren Aufbau von godot/data/dsa/dialogs/%s "
                                    "abweicht (LOKALISIERUNG.md 5c)." % name,
                         "dialogs": anders}
    return out


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--tlk", help="TLK-Ordner (Standard: extracted/STAR/TLK); erzwingt den Vergleich auch deutsch")
    ap.add_argument("--ziel", default=str(ZIEL))
    a = ap.parse_args()
    ziel = Path(a.ziel).resolve()
    if ziel.is_dir():
        for alt in ziel.glob("*.dtlk"):
            alt.unlink()
    if not a.tlk:
        weitere(ziel)
    if quellen.SPRACHE == "de" and not a.tlk:
        print("deutsche Originaldaten: alle Gespräche aus %s" % REPO_GESPRAECHE.relative_to(REPO))
        return 0
    tlk = Path(a.tlk).resolve() if a.tlk else REPO / "extracted" / "STAR" / "TLK"
    schreibe(tlk, ziel)
    return 0


def weitere(ziel):
    """Gespräche mit eigenem Aufbau jeder nicht deutschen weiteren Fassung nach <ziel>/<sprache>/ (beide Sprachen
    beim Spieler, LOKALISIERUNG.md 5j); die TLK kommen direkt aus deren STAR.DAT"""
    import nlt
    fassungen = [q for q in quellen.weitere_fassungen() if q.sprache != "de"]
    for unterordner in [p for p in ziel.glob("*") if p.is_dir()] if ziel.is_dir() else []:
        if unterordner.name not in {q.sprache for q in fassungen}:
            shutil.rmtree(unterordner)
    for q in fassungen:
        tlk = Path(tempfile.mkdtemp(prefix="tlk_"))
        try:
            for name, da, blob in nlt.read_container(str(q.datei("STAR.DAT"))):
                if da and name.upper().endswith(".TLK"):
                    (tlk / name.upper()).write_bytes(blob)
            unterordner = ziel / q.sprache
            if unterordner.is_dir():
                shutil.rmtree(unterordner)
            schreibe(tlk, unterordner)
        finally:
            shutil.rmtree(tlk, ignore_errors=True)


def schreibe(tlk, ziel):
    tmp = Path(tempfile.mkdtemp(prefix="gespraeche_"))
    try:
        dateien = abweichungen(erzeugen(tlk, tmp))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    ziel.mkdir(parents=True, exist_ok=True)
    ids = []
    for name, daten in dateien.items():
        (ziel / name).write_text(json.dumps(daten, ensure_ascii=False, indent=1) + "\n", encoding="utf-8",
                                 newline="\n")
        ids += [g["id"] for g in daten["dialogs"]]
    print("%d Gespräche mit eigenem Aufbau -> %s: %s" % (len(ids), ziel, ", ".join(ids) or "keine"))


if __name__ == "__main__":
    sys.exit(main())
