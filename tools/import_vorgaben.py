#!/usr/bin/env python3
"""import_vorgaben.py - Vorgaben für den Godot-Import erzeugter Dateien (G18.8, CODE_DURCHSICHT K5)

Ein frischer Klon soll nach der Pipeline dieselben Import-Einstellungen und UIDs haben wie unser Stand:

1. **3D-Texturen** (`godot/assets/nlt/texturen/*.png`): VRAM-Kompression mit Mipmaps. Der Editor stellt eine Textur
   so um, sobald er sie zum ersten Mal in 3D sieht (`detect_3d`); ohne Vorgabe hätte ein frischer Klon bis dahin
   unkomprimierte Texturen ohne Mipmaps. Die großen (`texturen_gross/*.png`) bleiben verlustfrei, damit die
   Blockkompression ihre Farben nicht verändert, und haben ebenfalls Mipmaps.
2. **UIDs**: Verfolgte Szenen und Ressourcen verweisen mit `uid="…"` auf erzeugte Dateien unter `res://assets/nlt/`.
   Diese Dateien bekommen genau die UID, die das Repository erwartet - in der `.import`-Datei (Bilder, Schriften,
   Klänge) bzw. im Kopf einer erzeugten `.tres`/`.tscn`. Sonst meldet Godot „invalid UID“ und schreibt beim
   Speichern eine neue UID in die verfolgte Datei. Git ist die Wahrheit: Die UID kommt aus der verfolgten Datei.
3. **Schriftseiten** (`assets/nlt/ui/fonts/*.png`): Importer „skip“ - die `.fnt`-Schriften lesen ihre Seitenbilder
   selbst.

Fehlt die `.import`-Datei noch (vor dem ersten Import), legt das Skript eine kleine an (Importer, UID, Parameter);
Godot ergänzt den Rest und behält UID und Parameter. Läuft in `tools/godot_export.py` vor beiden Import-Schritten;
mehrfaches Ausführen ändert nichts mehr.

    python tools/import_vorgaben.py [--pruefen]   # --pruefen: nur melden, nichts schreiben (Exitcode 1 = Abweichung)
"""
import argparse
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from quellen import REPO  # noqa: E402

GODOT_DIR = REPO / "godot"
NLT = "res://assets/nlt/"
TEXTUREN = GODOT_DIR / "assets" / "nlt" / "texturen"
TEXTUREN_GROSS = GODOT_DIR / "assets" / "nlt" / "texturen_gross"
## Schriften (BMFont, `ui_godot.py`): ihre Seitenbilder werden nicht als Textur importiert
SCHRIFTEN = GODOT_DIR / "assets" / "nlt" / "ui" / "fonts"
SKIP = '[remap]\n\nimporter="skip"\n'
## Parameter einer 3D-Textur, wie der Editor sie nach `detect_3d` schreibt (Reihenfolge wie Godot 4.4)
PARAMS_3D = [
    ("compress/mode", "2"), ("compress/high_quality", "false"), ("compress/lossy_quality", "0.7"),
    ("compress/hdr_compression", "1"), ("compress/normal_map", "0"), ("compress/channel_pack", "0"),
    ("mipmaps/generate", "true"), ("mipmaps/limit", "-1"), ("roughness/mode", "0"), ("roughness/src_normal", '""'),
    ("process/fix_alpha_border", "true"), ("process/premult_alpha", "false"), ("process/normal_map_invert_y", "false"),
    ("process/hdr_as_srgb", "false"), ("process/hdr_clamp_exposure", "false"), ("process/size_limit", "0"),
    ("detect_3d/compress_to", "0"),
]
PARAMS_3D_GROSS = [("compress/mode", "0")] + PARAMS_3D[1:]
## Importer je Endung für neu angelegte .import-Dateien
IMPORTER = {".png": ("texture", "CompressedTexture2D"), ".fnt": ("font_data_bmfont", "FontFile"),
            ".wav": ("wav", "AudioStreamWAV"), ".mp3": ("mp3", "AudioStreamMP3"),
            ".ogg": ("oggvorbisstr", "AudioStreamOggVorbis")}
VERWEIS = re.compile(r'\[ext_resource[^\]]*?uid="(uid://[a-z0-9]+)"[^\]]*?path="(res://assets/nlt/[^"]+)"')
KOPF_UID = re.compile(r'^(\[gd_(?:resource|scene)[^\]]*?)( uid="uid://[a-z0-9]*")?(\])', re.M)


## Erzeugte Ordner unter godot/ (stehen in .gitignore)
ERZEUGT = ("assets/nlt/", "combat/fights/dsa/", ".godot/")


def verfolgte_dateien():
    """Verfolgte .tscn/.tres unter godot/ (relativ dazu). Beim Spieler gibt es kein Repository und meist auch kein Git:
    dann alle vorhandenen ohne die erzeugten Ordner (die Projektkopie enthält sonst nur Verfolgtes)"""
    try:
        r = subprocess.run(["git", "ls-files", "-z", "--", "*.tscn", "*.tres"], cwd=GODOT_DIR, capture_output=True)
        dateien = [d for d in r.stdout.decode("utf-8").split("\0") if d] if r.returncode == 0 else []
    except OSError:   # Git nicht installiert
        dateien = []
    if dateien:
        return dateien
    alle = (p.relative_to(GODOT_DIR).as_posix() for e in ("*.tscn", "*.tres") for p in GODOT_DIR.rglob(e))
    return sorted(d for d in alle if not d.startswith(ERZEUGT))


def verfolgte_verweise():
    """{res-Pfad: UID} aus allen verfolgten .tscn/.tres unter godot/ (ohne erzeugte Ordner)"""
    out = {}
    for rel in verfolgte_dateien():
        text = (GODOT_DIR / rel).read_text(encoding="utf-8", errors="replace")
        for uid, pfad in VERWEIS.findall(text):
            if out.get(pfad, uid) != uid:
                print("Warnung: %s hat in den verfolgten Dateien zwei UIDs (%s, %s)" % (pfad, out[pfad], uid))
            out[pfad] = uid
    return out


def _abschnitte(text):
    """[(Kopf, [Zeilen])] einer .import-Datei; Kopf '' für alles vor dem ersten Abschnitt"""
    teile = [("", [])]
    for zeile in text.split("\n"):
        m = re.fullmatch(r"\[(\w+)\]", zeile.strip())
        if m:
            teile.append((m.group(1), []))
        else:
            teile[-1][1].append(zeile)
    return teile


def _text(teile):
    out = []
    for kopf, zeilen in teile:
        if kopf:
            out.append("[%s]" % kopf)
        out.extend(zeilen)
    return "\n".join(out)


def _setzen(zeilen, schluessel, wert, nach=None):
    """`schluessel=wert` in einem Abschnitt setzen (ersetzen oder nach `nach` bzw. am Ende einfügen)"""
    for i, z in enumerate(zeilen):
        if z.startswith(schluessel + "="):
            zeilen[i] = "%s=%s" % (schluessel, wert)
            return
    pos = len(zeilen)
    while pos > 0 and not zeilen[pos - 1].strip():
        pos -= 1
    if nach is not None:
        for i, z in enumerate(zeilen):
            if z.startswith(nach + "="):
                pos = i + 1
    zeilen.insert(pos, "%s=%s" % (schluessel, wert))


def neue_import_datei(quelle, uid, params):
    importer, typ = IMPORTER[quelle.suffix.lower()]
    res = "res://" + quelle.relative_to(GODOT_DIR).as_posix()
    zeilen = ["[remap]", "", 'importer="%s"' % importer, 'type="%s"' % typ]
    if uid:
        zeilen.append('uid="%s"' % uid)
    zeilen += ["", "[deps]", "", 'source_file="%s"' % res]
    if params:
        zeilen += ["", "[params]", ""] + ["%s=%s" % kv for kv in params]
    return "\n".join(zeilen) + "\n"


def import_vorgabe(quelle, uid, params):
    """Neuer Text der .import-Datei von `quelle` oder None, wenn sie schon stimmt"""
    datei = quelle.with_name(quelle.name + ".import")
    if not datei.exists():
        return neue_import_datei(quelle, uid, params)
    alt = datei.read_text(encoding="utf-8")
    teile = _abschnitte(alt.replace("\r\n", "\n"))
    namen = [k for k, _ in teile]
    if uid:
        if "remap" not in namen:
            teile.insert(1, ("remap", [""]))
            namen = [k for k, _ in teile]
        _setzen(teile[namen.index("remap")][1], "uid", '"%s"' % uid, nach="type")
    if params:
        if "params" not in namen:
            teile.append(("params", [""]))
            namen = [k for k, _ in teile]
        for k, v in params:
            _setzen(teile[namen.index("params")][1], k, v)
    neu = _text(teile)
    return None if neu == alt.replace("\r\n", "\n") else neu


def kopf_vorgabe(datei, uid):
    alt = datei.read_text(encoding="utf-8")
    neu = KOPF_UID.sub(lambda m: '%s uid="%s"%s' % (m.group(1), uid, m.group(3)), alt, count=1)
    return None if neu == alt else neu


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--pruefen", action="store_true", help="nur melden, nichts schreiben")
    a = ap.parse_args()

    vorgaben = {}   # Quelldatei -> [uid, params]
    for ordner, params in ((TEXTUREN, PARAMS_3D), (TEXTUREN_GROSS, PARAMS_3D_GROSS)):
        for png in sorted(ordner.glob("*.png")):
            vorgaben[png] = [None, params]
    fehlend = []
    for pfad, uid in verfolgte_verweise().items():
        quelle = GODOT_DIR / pfad[len("res://"):]
        if not quelle.exists():
            fehlend.append(pfad)
            continue
        vorgaben.setdefault(quelle, [None, None])[0] = uid

    geaendert = []
    for quelle, (uid, params) in vorgaben.items():
        if quelle.suffix.lower() in (".tres", ".tscn"):
            ziel, neu = quelle, kopf_vorgabe(quelle, uid) if uid else None
        elif quelle.suffix.lower() in IMPORTER:
            ziel, neu = quelle.with_name(quelle.name + ".import"), import_vorgabe(quelle, uid, params)
        else:
            print("Warnung: keine Vorgabe für %s (Endung unbekannt)" % quelle.relative_to(REPO))
            continue
        if neu is not None:
            geaendert.append(ziel.relative_to(REPO).as_posix())
            if not a.pruefen:
                ziel.write_text(neu, encoding="utf-8", newline="\n")
    # Seitenbilder der BMFont-Schriften liest der Schrift-Importer selbst; als Textur importiert wären sie doppelt
    for png in sorted(SCHRIFTEN.glob("*.png")) if SCHRIFTEN.exists() else []:
        ziel = png.with_name(png.name + ".import")
        if not ziel.exists() or ziel.read_text(encoding="utf-8").replace("\r\n", "\n") != SKIP:
            geaendert.append(ziel.relative_to(REPO).as_posix())
            if not a.pruefen:
                ziel.write_text(SKIP, encoding="utf-8", newline="\n")
    for pfad in fehlend:
        print("Hinweis: %s fehlt (noch nicht erzeugt?)" % pfad)
    print("%d Vorgaben (%d UIDs aus verfolgten Dateien), %d %s"
          % (len(vorgaben), sum(1 for u, _ in vorgaben.values() if u), len(geaendert),
             "abweichend" if a.pruefen else "geschrieben"))
    for pfad in geaendert[:20]:
        print("  " + pfad)
    return 1 if a.pruefen and geaendert else 0


if __name__ == "__main__":
    sys.exit(main())
