#!/usr/bin/env python3
"""version.py - Spielversion zeigen bzw. setzen (Nutzerentscheidung 19.12.2026, `godot/core/game_version.gd`)

Die Version hat vier Zahlen Haupt.Groß.Mittel.Klein. Sie steht in `godot/project.godot` (`config/version`, im Spiel
unten links auf dem Titelbild) und in `godot/export_presets.cfg` (Datei- und Produktversion der EXE, unter Windows in
den Eigenschaften der Datei), dazu in `README.md` und `README.en.md` („Version … (Beta)“). Das Werkzeug hält alle gleich.

    python tools/version.py                 # zeigen (und prüfen, ob alle Stellen übereinstimmen)
    python tools/version.py --klein         # letzte Zahl +1 (kleinste Änderungen)
    python tools/version.py --mittel        # dritte Zahl +1, dahinter 0
    python tools/version.py --gross         # zweite Zahl +1, dahinter 0 (nur nach Rückfrage)
    python tools/version.py --setze 0.9.0.0
"""
import argparse
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
PROJEKT = REPO / "godot" / "project.godot"
EXPORT = REPO / "godot" / "export_presets.cfg"
LIESMICH = [REPO / "README.md", REPO / "README.en.md"]
MUSTER_LIESMICH = re.compile(r"(\b[Vv]ersion )([0-9]+(?:\.[0-9]+)+)(?= \([Bb]eta\))")
MUSTER_PROJEKT = re.compile(r'^config/version="([0-9.]+)"$', re.M)
MUSTER_EXPORT = re.compile(r'^application/(file|product)_version="([0-9.]+)"$', re.M)


def lesen():
    projekt = MUSTER_PROJEKT.search(PROJEKT.read_text(encoding="utf-8"))
    export = sorted({m.group(2) for m in MUSTER_EXPORT.finditer(EXPORT.read_text(encoding="utf-8"))})
    return projekt.group(1) if projekt else None, export


def liesmich_versionen():
    """{Dateiname: genannte Versionen}"""
    return {p.name: sorted({m.group(2) for m in MUSTER_LIESMICH.finditer(p.read_text(encoding="utf-8"))}) for p in LIESMICH}


def schreiben(version):
    for pfad in LIESMICH:
        text = MUSTER_LIESMICH.sub(lambda m: m.group(1) + version, pfad.read_text(encoding="utf-8"))
        pfad.write_text(text, encoding="utf-8", newline="\n")
    for pfad, muster, ersatz in ((PROJEKT, MUSTER_PROJEKT, 'config/version="%s"' % version),
                                 (EXPORT, MUSTER_EXPORT, None)):
        text = pfad.read_text(encoding="utf-8")
        if ersatz:
            text = muster.sub(ersatz, text)
        else:
            text = muster.sub(lambda m: 'application/%s_version="%s"' % (m.group(1), version), text)
        pfad.write_text(text, encoding="utf-8", newline="\n")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    gruppe = ap.add_mutually_exclusive_group()
    gruppe.add_argument("--klein", action="store_true")
    gruppe.add_argument("--mittel", action="store_true")
    gruppe.add_argument("--gross", action="store_true")
    gruppe.add_argument("--setze")
    a = ap.parse_args()
    projekt, export = lesen()
    if projekt is None:
        sys.exit("config/version fehlt in godot/project.godot")
    teile = [int(t) for t in projekt.split(".")]
    neu = None
    if a.setze:
        if not re.fullmatch(r"\d+\.\d+\.\d+\.\d+", a.setze):
            sys.exit("Version mit vier Zahlen, z. B. 0.8.0.1")
        neu = a.setze
    elif a.klein or a.mittel or a.gross:
        stelle = 3 if a.klein else (2 if a.mittel else 1)
        teile[stelle] += 1
        teile[stelle + 1:] = [0] * (3 - stelle)
        neu = ".".join(map(str, teile))
    if neu:
        schreiben(neu)
        print("Version %s -> %s" % (projekt, neu))
        return 0
    print("Version %s" % projekt)
    for name, versionen in liesmich_versionen().items():
        if versionen != [projekt]:
            print("ABWEICHUNG: %s nennt %s" % (name, versionen))
            return 1
    if export != [projekt]:
        print("ABWEICHUNG: export_presets.cfg hat %s" % export)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
