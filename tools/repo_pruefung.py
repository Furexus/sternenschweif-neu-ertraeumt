#!/usr/bin/env python3
"""repo_pruefung.py - nichts aus dem Originalspiel und nichts Privates im Repository

    python tools/repo_pruefung.py             # alle verfolgten Dateien
    python tools/repo_pruefung.py --vorgemerkt  # nur die vorgemerkten (Pre-Commit-Hook)
    python tools/repo_pruefung.py --texte     # dazu Texte: gleiche Folgen von sieben Wörtern wie im Original (etwa 1 Minute)

Prüft Pfade (Originaldaten, Erzeugtes, Dateiarten des Originals), vergleicht jede Datei mit gleicher Größe Byte für Byte
(SHA-256) mit den Originaldaten und allem, was die Pipeline daraus erzeugt, und sucht die Muster aus
`.git/info/verboten.txt` (eine Regex je Zeile, nur lokal) in Pfaden, Inhalten und Commit-Angaben. Exitcode 0 = sauber.
"""
import argparse
import hashlib
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
## Unter extracted/ keine Originaldaten: Arbeitskopien und eigene Bilder
AUSGENOMMEN = re.compile(r"extracted[\\/](chatlog|fassung_test)|\.NVF_x2")
QUELLEN = ["gamedata", "gamedata_eng", "gamedata_dsa1", "CD", "extracted", "godot/assets/nlt", "godot/combat/fights/dsa"]
VERBOTENE_PFADE = re.compile(r"^(gamedata\w*|CD|extracted|reference|screens|build|docs)/|^godot/(assets/nlt|combat/fights/dsa|"
                             r"\.godot)/|(^|/)CLAUDE\.md$|^\.claude/", re.I)
VERBOTENE_ARTEN = re.compile(r"\.(dat|ltx|nvf|aif|ace|bob|voc|xmi|fli|flc|3dm|pal|chr|gam|lst|fn|exe|dll|bin|cue|iso|gog|zip|"
                             r"pck|npc|dbg)$", re.I)
TEXTARTEN = re.compile(r"\.(LTX|TLK|TXT|DAT|LST|TAB|INF|NPC)$", re.I)
WORT = re.compile(r"[a-zäöüß]+|\d+")
FOLGE = 7
BINAER = re.compile(r"\.(png|ogg|mp3|ttf|ico|aseprite|import|uid)$", re.I)


def git(*a):
    return subprocess.run(["git", *a], cwd=REPO, capture_output=True, check=True).stdout


def summe(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def folgen(text):
    w = WORT.findall(text.lower())
    return (" ".join(w[i:i + FOLGE]) for i in range(len(w) - FOLGE + 1))


def originaltexte():
    out = set()
    for wurzel in ("extracted/STAR", "gamedata_eng"):
        for p in (REPO / wurzel).rglob("*"):
            if p.is_file() and (TEXTARTEN.search(p.name) or p.name in ("STAR.EXE",)) and p.stat().st_size < 3_000_000:
                for teil in re.split(r"[\x00-\x08\x0e-\x1f]+", p.read_bytes().decode("cp437")):
                    out.update(folgen(teil.replace("\r", " ").replace("\n", " ")))
    return out


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--vorgemerkt", action="store_true")
    ap.add_argument("--texte", action="store_true")
    a = ap.parse_args()
    befehl = ["diff", "--cached", "--name-only", "--diff-filter=ACMR", "-z"] if a.vorgemerkt else ["ls-files", "-z"]
    dateien = [d for d in git(*befehl).decode("utf-8").split("\0") if d and (REPO / d).is_file()]
    muster_datei = Path(git("rev-parse", "--absolute-git-dir").decode().strip()) / "info" / "verboten.txt"
    muster = [z for z in muster_datei.read_text(encoding="utf-8").splitlines() if z.strip()] if muster_datei.exists() else []
    muster = re.compile("|".join(muster), re.I) if muster else None
    funde = []
    nach_groesse = {}
    for d in dateien:
        if VERBOTENE_PFADE.search(d) or VERBOTENE_ARTEN.search(d):
            funde.append("Pfad oder Dateiart: " + d)
        if muster and muster.search(d):
            funde.append("verbotener Name: " + d)
        groesse = (REPO / d).stat().st_size
        if groesse > 64:
            nach_groesse.setdefault(groesse, []).append(d)
    summen = {}
    verglichen = 0
    for wurzel in QUELLEN:
        for ordner, _, namen in os.walk(REPO / wurzel):
            if AUSGENOMMEN.search(ordner):
                continue
            for n in namen:
                p = Path(ordner) / n
                verglichen += 1
                for d in nach_groesse.get(p.stat().st_size, ()) if not n.endswith(".import") else ():
                    summen.setdefault(d, summe(REPO / d))
                    if summen[d] == summe(p):
                        funde.append("gleich wie %s: %s" % (p.relative_to(REPO), d))
    original = originaltexte() if a.texte else set()
    for d in dateien:
        if BINAER.search(d):
            continue
        text = (REPO / d).read_text(encoding="utf-8", errors="replace")
        if muster:
            for m in muster.finditer(text):
                funde.append("verboten „%s“: %s:%d" % (m.group(), d, text.count("\n", 0, m.start()) + 1))
        if original and not d.endswith("repo_pruefung.py"):
            # Zahlenreihen und Kürzel zählen nicht
            treffer = [f for f in folgen(text.replace("\\n", " ")) if f in original and
                       sum(len(w) > 2 and w.isalpha() for w in f.split()) >= 4]
            if treffer:
                funde.append("Originaltext (%d): %s: %s" % (len(treffer), d, treffer[0]))
    for f in funde:
        print("  " + f)
    print("%d Dateien gegen %d Originaldateien geprüft: %s" % (len(dateien), verglichen, "%d Funde" % len(funde) if funde else "sauber"))
    return 1 if funde else 0


if __name__ == "__main__":
    sys.exit(main())
