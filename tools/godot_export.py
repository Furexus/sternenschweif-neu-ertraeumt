#!/usr/bin/env python3
"""godot_export.py - die ganze Pipeline in einem Befehl (GODOT_FAHRPLAN.md G0.6).

Aus den Originaldaten (CD/ bzw. gamedata/) entsteht alles, was das Godot-Projekt braucht:
extracted/ (Zwischenstand) und godot/assets/nlt/ (Godot-Assets). Danach ist ein frischer Klon
vollständig bearbeitbar. Die Schritte laufen in fester Reihenfolge, weil spätere auf früheren
aufbauen (Karten brauchen das Entpackte, die Helden ihre Kampffiguren, die Kampfszenen
importierte Bilder).

    python tools/godot_export.py                    # alles
    python tools/godot_export.py --liste            # nur die Schritte zeigen
    python tools/godot_export.py --ab helden        # ab einem Schritt weitermachen
    python tools/godot_export.py --nur items,ui     # nur bestimmte Schritte
    python tools/godot_export.py --kartenszenen-neu # auch vorhandene Kartenszenen neu schreiben

Unabhängige Schritte laufen gleichzeitig (`VORAUSSETZUNGEN`, höchstens `quellen.gleichzeitig()`); mit
--nacheinander wie früher einzeln.

Trennlinie (G18.7, CODE_DURCHSICHT K3): Was im Repository liegt, bleibt (Git ist die Wahrheit) - die
Kartenszenen in godot/locations/maps/ schreibt die Pipeline nur mit --kartenszenen-neu neu, sonst
ergänzt sie sie. Alles Erzeugte außerhalb des Repositorys (godot/assets/nlt/, die Weltkarte, die
Kampfszenen in godot/combat/fights/dsa/) entsteht bei jedem Lauf neu; Handarbeit daran ist nicht
zulässig. Godot: Umgebungsvariable GODOT, sonst der Pfad aus CLAUDE.md.

Am Ende ergänzt das Skript godot/assets/nlt/export_manifest.json (K4): je Schritt der letzte Lauf
(Ergebnis, Dauer, Zeit, Commit), dazu Größe und SHA-256 der Original-Eingaben. Teilläufe (--ab, --nur)
überschreiben nur ihre Schritte.
"""
import argparse
import datetime
import hashlib
import json
import os
import subprocess
import sys
import time
from concurrent.futures import FIRST_COMPLETED, ThreadPoolExecutor, wait
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from quellen import EXE, GAMES, RAW_DAT, RAW_FN, REPO, STAR_DAT, datei, gleichzeitig  # noqa: E402

GODOT = os.environ.get(
    "GODOT", r"D:\Code\Godot\Godot_v4.4-rc1_win64.exe\Godot_v4.4-rc1_win64_console.exe")
NLT = "godot/assets/nlt"
PY = [sys.executable]
STAR = str(STAR_DAT)


def godot(*args):
    return [GODOT, "--headless", "--path", "godot", *args]


## Original-Eingaben, deren Größe und Prüfsumme das Manifest festhält (fehlende werden übergangen)
EINGABEN = [datei(n) for n in ("STAR.DAT", "RAW.DAT", "FX.DAT", "SPEECH.DAT", "SPEECHCD.DAT", "STARCD.DAT")] + [
    EXE, RAW_FN]


def pruefsummen():
    """{Pfad relativ zum Repository: {"bytes", "sha256"}} der vorhandenen Eingaben"""
    out = {}
    for p in EINGABEN:
        if not p.exists():
            continue
        h = hashlib.sha256()
        with open(p, "rb") as f:
            for block in iter(lambda: f.read(1 << 20), b""):
                h.update(block)
        out[p.relative_to(REPO).as_posix()] = {"bytes": p.stat().st_size, "sha256": h.hexdigest()}
    return out


def manifest_ergaenzen(ziel, protokoll, commit):
    """Vorhandenes Manifest lesen (auch das alte Format mit der Schrittliste) und die Schritte dieses Laufs
    eintragen; die übrigen behalten ihren letzten Lauf"""
    alt = {}
    if ziel.exists():
        try:
            alt = json.loads(ziel.read_text(encoding="utf-8"))
        except ValueError:
            alt = {}
    schritte_alt = alt.get("schritte", {})
    if isinstance(schritte_alt, list):   # Format bis G18.7: nur der letzte Lauf
        schritte_alt = {p["schritt"]: {k: v for k, v in p.items() if k != "schritt"}
                        | {"zeit": alt.get("zeit"), "commit": alt.get("commit")} for p in schritte_alt}
    jetzt = datetime.datetime.now().isoformat(timespec="seconds")
    for p in protokoll:
        schritte_alt[p["schritt"]] = {"ok": p["ok"], "sekunden": p["sekunden"], "zeit": jetzt, "commit": commit}
    return {"zeit": jetzt, "commit": commit, "star_dat": STAR_DAT.relative_to(REPO).as_posix(),
            "eingaben": pruefsummen(), "schritte": schritte_alt}


def schritte(kartenszenen_neu=False):
    """(Name, Beschreibung, Befehl) in Ausführungsreihenfolge"""
    bau = ["res://tools/BuildFightAssets.tscn"]
    return [
        ("entpacken", "STAR.DAT nach extracted/STAR",
         PY + ["tools/nlt.py", "unpack", STAR, "-o", "extracted"]),
        ("entpacken_raw", "RAW.DAT nach extracted/RAW",
         PY + ["tools/nlt.py", "unpack", str(RAW_DAT), "-o", "extracted"]),
        ("karten", "Karten, 3D-Modelle, Texturen",
         PY + ["tools/nltmap.py", "--dat", STAR, "export", "extracted/STAR", str(EXE), "-o", NLT,
               "--raw", "extracted/RAW"]),
        ("texturen_gross", "3D-Texturen in doppelter Größe: hochskalierte Vorlage plus eigene Ebene (nach den Karten)",
         PY + ["tools/texturen_gross.py"]),
        ("automap", "Automap-Kachelsätze",
         PY + ["tools/nltmap.py", "--dat", STAR, "automap", "extracted/STAR", str(EXE), "-o",
               NLT + "/automap"]),
        ("icons", "Icons der 3D-Oberfläche (alle 72, Gebäudemenüs)",
         PY + ["tools/icons.py", "export", STAR, "-o", NLT + "/ui/icons"]),
        ("koerperansicht", "Körperansicht des Charakterbildschirms",
         PY + ["tools/icons.py", "export", STAR, "--datei", "CMASKP.NVF", "-o", NLT + "/ui/body_view",
               "--nur", "0"]),
        ("zeitanzeige", "Zeitanzeige des HUD (Himmel, Berge, Sonne, Mond)",
         PY + ["tools/icons.py", "export", STAR, "--datei", "TIMEDISP.NVF", "-o", NLT + "/ui/time_display",
               "--transparent", "1", "3", "4", "5", "6", "7"]),
        ("kompass", "Kompass der 3D-Ansicht (COMPASS.NVF: Buchstabenstreifen, Rahmen Stadt und Dungeon)",
         PY + ["tools/icons.py", "export", STAR, "--datei", "COMPASS.NVF", "-o", NLT + "/ui/compass",
               "--transparent", "0", "1", "2"]),
        ("mauszeiger", "Mauszeiger (MOUSE.NVF: Zeiger, vier Pfeile der 3D-Ansicht, Sanduhr, rote Pfeile)",
         PY + ["tools/icons.py", "export", STAR, "--datei", "MOUSE.NVF", "-o", NLT + "/ui/mouse",
               "--transparent"] + [str(i) for i in range(12)]),
        ("audio", "Musik (CD-Spuren als MP3, Stück-Ressourcen) und Geräusche (VOC als WAV)",
         PY + ["tools/audio_godot.py"]),
        ("paletten", "Farbtabellen des Palettenbegrenzers je Szenenpalette (nach dem Entpacken)",
         PY + ["tools/palette_godot.py", "-o", NLT + "/ui/palettes"]),
        ("items", "Gegenstände und ihre Icons",
         PY + ["tools/items.py", "export", STAR, "-o", NLT + "/items"]),
        ("referenz", "Talente, Heldenklassen, Gebäude (nach den Gegenständen)",
         PY + ["tools/referenz_godot.py"]),
        ("kartenszenen", "Kartenszenen mit TileSet je Karte (nach Karten, Automap und Gebäudedaten)",
         PY + ["tools/karten_godot.py"] + (["--neu", "--ja"] if kartenszenen_neu else [])),
        ("ui", "Schrift, Popup-Fenster", PY + ["tools/ui_godot.py"]),
        ("gespraech", "Grafiken des Gesprächsfensters (Steinflächen, Trennleiste, Tagebuch-Symbol aus TALKMASK)",
         PY + ["tools/gespraech_godot.py"]),
        ("tagebuch", "Tagebuch: Suchbegriffe (D_SEARCH), Gegenstände mit Eintrag (I_ENTRY), Symbole aus DIARY",
         PY + ["tools/tagebuch_godot.py"]),
        ("gebaeude", "Gebäudeanimationen (BOB)", PY + ["tools/gebaeude_godot.py"]),
        ("ereignisbilder", "Bilder der Ereignis- und Gesprächsfenster", PY + ["tools/ereignisbilder_godot.py"]),
        ("ace", "ACE-Animationen der Spielabläufe (Götteranimation, Ereignisfenster)", PY + ["tools/ace_godot.py"]),
        ("zwischensequenzen", "Zwischensequenzen der Ereignisse (Kvirasim, Gashok, Traum, Schwarzmagier; nach den BOB)",
         PY + ["tools/zwischensequenzen_godot.py"]),
        ("videos", "FLI-Videos der CD-Fassung als Ogg Theora (Golem, Magistrat, Outro, Intro; braucht ffmpeg)", PY + ["tools/video_godot.py"]),
        ("truhen", "Truhen der Dungeons (CHEST.DAT) als Feldobjekte in die Kartenszenen (nach den Kartenszenen)", PY + ["tools/truhen_godot.py"]),
        ("feldobjekte", "Treppen, Behälter, Fallen, Teleporter, Hebel als Feldobjekte in die Kartenszenen", PY + ["tools/feldobjekte_godot.py"]),
        ("lager", "Lagerregeln (CampZone: Dieb, Kampftabelle) in die Kartenszenen", PY + ["tools/lager_godot.py", "--exe", str(EXE)]),
        ("texte", "alle Texte: LTX, TLK, Gesprächsthemen, allgemeine Antworten", PY + ["tools/texte_godot.py"]),
        ("gespraeche", "Gespräche mit anderem Aufbau in der Sprache der Originaldaten (nur nicht deutsch, nach dem Entpacken)",
         PY + ["tools/gespraeche_godot.py"]),
        ("zauber", "Zaubersprüche", PY + ["tools/spells_godot.py"]),
        ("kampf", "Kampfgrafiken und Manifest der Kämpfe", PY + ["tools/kampf_godot.py"]),
        ("kampf_dynamisch", "Tabellen des dynamischen Kampfs 171 (FCONV, FBTABLES, FDEFMAT, ...; nach den Karten)",
         PY + ["tools/kampf_dynamisch_godot.py"]),
        ("reiseleiste", "Grafiken der Reiseleiste und der Kompassrose", PY + ["tools/reiseleiste_godot.py"]),
        ("reise", "Weltkarte der Reise (Wege, Kreuzungen, Orte, Ereignismarker)",
         PY + ["tools/reise_godot.py", "-o", NLT + "/travel"]),
        ("importvorgaben", "Import-Vorgaben: 3D-Texturen (VRAM, Mipmaps), UIDs aus den verfolgten Dateien (K5)",
         PY + ["tools/import_vorgaben.py"]),
        ("import", "Godot importiert die neuen Dateien", godot("--import")),
        ("kampfszenen", "TileSets, Kampffiguren, Gegner, Kampfszenen", godot(*bau)),
        ("helden", "vorgefertigte Helden (nach den Kampffiguren)",
         PY + ["tools/chr.py", "export", str(GAMES / "*.CHR"), str(GAMES / "START.GAM"),
               "-o", NLT + "/characters/pre-made/heroes", "--star", STAR,
               "--portraits", "tools/daten/vorgefertigte_portraits.json",
               "--items", NLT + "/items"]),
        ("npcs", "Gast-NPCs (STAR/NPC/*.NPC)",
         PY + ["tools/chr.py", "export", "extracted/STAR/NPC/*.NPC",
               "-o", NLT + "/characters/pre-made/playable_npcs", "--star", STAR,
               "--portraits", "tools/daten/vorgefertigte_portraits.json",
               "--items", NLT + "/items"]),
        ("erschaffung", "Bilder der Erschaffung: alle Portraits (CHEADS, CHEADS2), Klassenbilder (DUALPICS)",
         PY + ["tools/erschaffung_godot.py", "--star", STAR]),
        ("spielende", "Bilder von Spielende, Outro (Diskettenfassung) und Credits", PY + ["tools/spielende_godot.py"]),
        ("bilder_sprachen", "Bilder mit Text aus einer weiteren Fassung (beide Sprachen beim Spieler) nach lang/<sprache>/",
         PY + ["tools/bilder_sprachen.py"]),
        ("importvorgaben2", "Import-Vorgaben für die seit dem ersten Import erzeugten Dateien",
         PY + ["tools/import_vorgaben.py"]),
        ("import2", "Godot importiert Helden und Szenen", godot("--import")),
        ("heldendateien", "vorgefertigte Helden als .d2c (Charaktererschaffung, nach dem Import)",
         godot("res://tools/BuildPremadeHeroes.tscn")),
    ]


## Schritt -> Schritte, die vorher fertig sein müssen (nur diese dürfen sich überlappen). Ein Schritt ohne Eintrag wartet
## auf alle davor; wer einen einträgt, prüft, welche Dateien der Schritt liest und ob ein anderer dieselben schreibt
VORAUSSETZUNGEN = {
    "entpacken": [], "entpacken_raw": [], "videos": [],
    "karten": ["entpacken", "entpacken_raw"],
    "texturen_gross": ["karten"],
    "kampf_dynamisch": ["karten"],
    "referenz": ["entpacken", "items"],
    "kartenszenen": ["karten", "automap", "items", "referenz"],
    # ergänzen dieselben Kartenszenen: nacheinander
    "truhen": ["kartenszenen"], "feldobjekte": ["truhen"], "lager": ["feldobjekte"],
    "zwischensequenzen": ["entpacken", "gebaeude"],
    # unabhängig vom Bau der Kampfszenen, der nach dem ersten Import läuft
    "kampfszenen": ["import"], "erschaffung": ["import"], "spielende": ["import"], "bilder_sprachen": ["spielende"],
    "helden": ["kampfszenen"], "npcs": ["helden"],
}
VORAUSSETZUNGEN |= {n: ["entpacken"] for n in (
    "automap", "icons", "koerperansicht", "zeitanzeige", "kompass", "mauszeiger", "audio", "paletten", "items", "ui",
    "gespraech", "tagebuch", "gebaeude", "ereignisbilder", "ace", "texte", "gespraeche", "zauber", "kampf",
    "reiseleiste", "reise")}


def ausfuehren(schritt):
    """Einen Schritt ausführen -> (Schritt, Ergebnis, Dauer in Sekunden)"""
    befehl = schritt[2]
    start = time.time()
    try:
        ergebnis = subprocess.run(befehl, cwd=REPO, capture_output=True, text=True, encoding="utf-8", errors="replace")
    except OSError as f:   # Programm fehlt oder ist gesperrt (z. B. Virenschutz)
        ergebnis = subprocess.CompletedProcess(befehl, 1, "", "%s lässt sich nicht starten: %s" % (befehl[0], f))
    return schritt, ergebnis, round(time.time() - start, 1)


def abarbeiten(gewaehlt, anzahl):
    """Die Schritte ausführen, bis zu `anzahl` gleichzeitig: ein Schritt startet, sobald alle seine Voraussetzungen
    fertig sind (ohne Eintrag in `VORAUSSETZUNGEN`: alle davor). Nach einem Fehler startet nichts mehr, laufende
    Schritte enden noch; dessen Ausgabe steht zuletzt. Liefert das Protokoll je Schritt"""
    namen = [s[0] for s in gewaehlt]
    wartet = {n: (set(VORAUSSETZUNGEN[n]) if n in VORAUSSETZUNGEN else set(namen[:i])) & set(namen)
              for i, n in enumerate(namen)}
    offen, laufend, fertig, protokoll, fehler = list(gewaehlt), set(), set(), [], []
    with ThreadPoolExecutor(anzahl) as gruppe:
        while laufend or (offen and not fehler):
            if not fehler:
                for s in [s for s in offen if wartet[s[0]] <= fertig][:anzahl - len(laufend)]:
                    offen.remove(s)
                    print("== %s: %s" % s[:2], flush=True)
                    laufend.add(gruppe.submit(ausfuehren, s))
            beendet, laufend = wait(laufend, return_when=FIRST_COMPLETED)
            for f in beendet:
                (name, _text, _befehl), ergebnis, dauer = f.result()
                ok = ergebnis.returncode == 0
                protokoll.append({"schritt": name, "ok": ok, "sekunden": dauer})
                print("   %s: %s (%.1f s)" % (name, "ok" if ok else "FEHLER, Exitcode %d" % ergebnis.returncode, dauer),
                      flush=True)
                if ok:
                    fertig.add(name)
                else:
                    fehler.append((name, ergebnis))
    for name, ergebnis in fehler:
        print("Ausgabe von %s:" % name)
        print("\n".join((ergebnis.stdout + ergebnis.stderr).splitlines()[-20:]))
    return protokoll


def main():
    if hasattr(sys.stdout, "reconfigure"):   # Umlaute in der Windows-Konsole
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--liste", action="store_true", help="Schritte zeigen und beenden")
    ap.add_argument("--ab", help="ab diesem Schritt (Name aus --liste)")
    ap.add_argument("--nur", help="nur diese Schritte, durch Komma getrennt")
    ap.add_argument("--kartenszenen-neu", action="store_true",
                    help="auch vorhandene Kartenszenen neu schreiben (überschreibt Handarbeit)")
    ap.add_argument("--nacheinander", action="store_true", help="immer nur ein Schritt zugleich")
    a = ap.parse_args()
    if a.kartenszenen_neu and not a.liste and input(
            "WARNUNG: --kartenszenen-neu überschreibt alle Kartenszenen in godot/locations/maps/ (eigene Änderungen "
            "und Auslöser-Ebenen gehen verloren). Wirklich? (ja/nein) ").strip().lower() != "ja":
        sys.exit("Abgebrochen.")
    alle = schritte(a.kartenszenen_neu)
    if a.liste:
        for name, text, _ in alle:
            print("%-15s %s" % (name, text))
        return 0
    namen = [s[0] for s in alle]
    gewaehlt = alle
    if a.ab:
        if a.ab not in namen:
            sys.exit("Unbekannter Schritt %s (siehe --liste)" % a.ab)
        gewaehlt = alle[namen.index(a.ab):]
    if a.nur:
        nur = a.nur.split(",")
        unbekannt = [n for n in nur if n not in namen]
        if unbekannt:
            sys.exit("Unbekannte Schritte %s (siehe --liste)" % unbekannt)
        gewaehlt = [s for s in alle if s[0] in nur]

    protokoll = abarbeiten(gewaehlt, 1 if a.nacheinander else gleichzeitig())

    try:
        commit = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=REPO,
                                capture_output=True, text=True).stdout.strip()
    except OSError:   # beim Spieler ist Git meist nicht installiert
        commit = ""
    ziel = REPO / NLT / "export_manifest.json"
    ziel.parent.mkdir(parents=True, exist_ok=True)
    manifest = manifest_ergaenzen(ziel, protokoll, commit)
    ziel.write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    fehler = [p["schritt"] for p in protokoll if not p["ok"]]
    print("\n%d Schritte, %s" % (len(protokoll), "Fehler in %s" % fehler[0] if fehler else "alles ok"))
    return 1 if fehler else 0


if __name__ == "__main__":
    sys.exit(main())
