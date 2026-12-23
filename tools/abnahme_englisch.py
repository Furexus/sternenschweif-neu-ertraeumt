#!/usr/bin/env python3
"""abnahme_englisch.py - Abnahme der englischen Fassung (G17.9, docs/LOKALISIERUNG.md 7).

Läuft der Reihe nach:

1. `lokalisierung.py pruefen` (jeder Text aus Code und Szenen übersetzt, Platzhalter, Zeichen der Pixelschrift) und
   `lokalisierung.py deutsch` (deutsche Literale ohne Übersetzung),
2. `CheckLocalization` (Übersetzung wie Godot sie lädt, Sprachwechsel, Pseudolokalisierung, Bilder je Sprache),
3. alle Prüfszenen mit Bildschirmen auf Englisch mit dem Deutsch-Sucher (`--find-german`) und dem Layout-Sucher
   (`--find-overflow`); die Bilder jeder Szene landen in `screens/abnahme_en/<Szene>/`,
4. den Bot (Drehbücher und Zufallslauf) auf Englisch als Durchspieltest-Auszug; sein Protokoll mit allen Fenstertexten
   wird nach deutsch aussehenden Zeilen durchsucht.

Bericht nach `screens/abnahme_en/bericht.txt`. Exitcode 0, wenn 1–2 bestanden sind und die Sucher nichts außer den
bekannten Ausnahmen (AUSNAHMEN) finden. Die Prüfszenen selbst laufen auf Englisch teils mit Fehlern, weil sie deutsche
Texte erwarten (Prüfungen laufen absichtlich deutsch); ihre Fehlerzahl steht nur im Bericht. Dauer etwa 30 Minuten.

  python tools/abnahme_englisch.py [--nur Szene,Szene] [--ohne-bot]
"""

import os
import re
import shutil
import subprocess
import sys
import time

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GODOT_PROJEKT = os.path.join(REPO, "godot")
GODOT = r"D:\Code\Godot\Godot_v4.4-rc1_win64.exe\Godot_v4.4-rc1_win64_console.exe"
LOGS = os.path.join(os.environ.get("APPDATA", ""), "Sternenschweif", "test_logs")
SCREENS = os.path.join(REPO, "screens")
ZIEL = os.path.join(SCREENS, "abnahme_en")

SZENEN = ["CheckTitle", "CheckOptions", "CheckSave", "CheckCharacterGeneration", "CheckCharacterScreen", "CheckHud",
          "CheckEventWindow", "CheckDialog", "CheckDiary", "CheckDocument", "CheckBuildings", "CheckSky", "CheckAutomap",
          "CheckWorldMap", "CheckTravel", "CheckCamp", "CheckCutscenes", "CheckGameOver", "CheckCredits",
          "CheckOriginalDataSetup", "CheckFightScreen"]
# Kampfbildschirm in mehreren Läufen: die Gruppen laufen in fester Reihenfolge in einem Kampf, Flucht und Sieg beenden ihn
LAEUFE = {"CheckFightScreen": {"menu": ["--check=menu,items,popups,use,equipment,spells"],
                               "victory": ["--check=victory"], "flight": ["--check=flight"]}}
# Prüfskripte, die deutsche Prüfdaten (Antworten, Würfeltitel, Untertitel) auf den Bildschirm bringen
PRUEFDATEN_DATEIEN = ["check_event_window.gd", "check_credits.gd"]

# Deutsch sieht ein Text aus wie im Laufzeit-Sucher (tests/german_finder.gd)
WOERTER = ["der", "die", "das", "und", "oder", "nicht", "kein", "keine", "ein", "eine", "einen", "mit", "für", "ist",
           "sind", "wird", "werden", "auf", "aus", "bei", "nach", "zum", "zur", "vom", "beim", "im", "wenn", "noch",
           "alle", "Held", "Helden", "Gruppe", "Probe", "Kampf", "Waffe", "Zauber", "Talent", "Spiel", "Zurück",
           "Abbrechen", "Speichern", "Laden", "Beenden", "Weiter", "Seite", "Stufe", "Wert", "Gewicht", "Größe", "Ja",
           "Nein", "Schließen"]
DEUTSCH = re.compile(r"[äöüÄÖÜß]|\b(" + "|".join(WOERTER) + r")\b")
# Bekannte, gewollte Funde (G17.2): Debug-Konsole, Prüfknoten, Markenrechtszeile (englisch, mit den deutschen Marken),
# Eigennamen des Originals. Prüfdaten der Prüfszenen (deutsche Texte in tests/*.gd) erkennt pruefdaten().
AUSNAHMEN = [
    re.compile(r"DebugConsole|/root/Check\w+/(?!.*(Screen|Menu|Window|Mode|Ui))"),
    re.compile(r"Das Schwarze Auge|Ulisses Spiele", re.I),
    re.compile(r"\b(Thorwal|Thorwaler|Phexcaer|Lowangen|Tjolmar|Kvirasim|Gashok|Rahja|Praios|Firun|Ingerimm|Hesinde)\b"),
]
# Zeilen der Fenstertexte im Bot-Protokoll (tests/bot/bot_ui.gd: "    <Art>: <Text>"); die Art bleibt deutsch
BOT_ZEILE = re.compile(r"^    (Antwort|Auswahl|Dokument|Fenster|Frage|Heldenansicht|Heldenwahl|Hinweis|Kampf|Kampfende|"
                       r"Probe|Proben|Szene|Texteingabe|Zahl|misslungen): (.*)$")


def _literal_muster():
    """Alle Zeichenkettenliterale der Prüfskripte als Muster (%d, %s als Platzhalter, \n trennt Zeilen)."""
    muster = []
    for wurzel, _, dateien in os.walk(os.path.join(GODOT_PROJEKT, "tests")):
        for datei in dateien:
            if datei not in PRUEFDATEN_DATEIEN:
                continue
            quelltext = open(os.path.join(wurzel, datei), encoding="utf-8", errors="replace").read()
            for literal in re.findall(r'"((?:[^"\\\n]|\\.){4,})"', quelltext):
                for teil in literal.split("\\n"):
                    if len(re.sub(r"%[ds]", "", teil)) >= 4:   # nicht nur Platzhalter
                        rx = re.escape(teil).replace("%d", r"\d+").replace("%s", ".+")
                        muster.append(re.compile("^" + rx + "$"))
    return muster


PRUEFDATEN = None


def pruefdaten(text):
    """Stammt ein gefundener Text (Zeilen mit " / " verbunden) ganz aus den Prüfdaten einer Prüfszene?"""
    global PRUEFDATEN
    if PRUEFDATEN is None:
        PRUEFDATEN = _literal_muster()
    return all(any(m.match(teil.strip()) for m in PRUEFDATEN) for teil in text.split(" / "))


def laufen(befehl, protokoll, zeitlimit=1200):
    start = time.time()
    with open(protokoll, "w", encoding="utf-8", errors="replace") as f:
        try:
            ergebnis = subprocess.run(befehl, cwd=GODOT_PROJEKT, stdout=f, stderr=subprocess.STDOUT, timeout=zeitlimit)
            code = ergebnis.returncode
        except subprocess.TimeoutExpired:
            code = "Zeitlimit"
    return code, time.time() - start


def fehlerzahl(protokoll):
    text = open(protokoll, encoding="utf-8", errors="replace").read()
    treffer = re.findall(r"^(?:Fehler: |.*\b)(\d+) Fehler\b|^Fehler: (\d+)", text, re.M)
    if not treffer:
        # Charakterbildschirm: je Teilprüfung "<Name>-Check: ok|FEHLER"
        teile = re.findall(r"^\S+-Check: (ok|FEHLER)", text, re.M)
        return teile.count("FEHLER") if teile else "?"
    a, b = treffer[-1]
    return int(a or b)


def skriptfehler(protokoll):
    return len(re.findall(r"^SCRIPT ERROR", open(protokoll, encoding="utf-8", errors="replace").read(), re.M))


def ausnahme(zeile):
    return any(m.search(zeile) for m in AUSNAHMEN)


def main():
    args = sys.argv[1:]
    szenen = SZENEN
    if "--nur" in args:
        szenen = args[args.index("--nur") + 1].split(",")
    os.makedirs(ZIEL, exist_ok=True)
    bericht = [f"Abnahme Englisch (G17.9), {time.strftime('%d.%m.%Y %H:%M')}", ""]
    ok = True

    # 1. Übersetzungsdateien
    for teil in ("pruefen", "deutsch"):
        r = subprocess.run([sys.executable, os.path.join(REPO, "tools", "lokalisierung.py"), teil], cwd=REPO,
                           capture_output=True, text=True, encoding="utf-8", errors="replace")
        ok &= r.returncode == 0
        bericht.append(f"lokalisierung.py {teil}: {'ok' if r.returncode == 0 else 'FEHLER'}")
        bericht += ["    " + z for z in r.stdout.strip().splitlines()[-5:]]

    # 2. CheckLocalization (deutsch gestartet, wechselt selbst)
    code, dauer = laufen([GODOT, "--path", ".", "res://tests/CheckLocalization.tscn"],
                         os.path.join(LOGS, "abnahme_CheckLocalization.log"))
    fehler = fehlerzahl(os.path.join(LOGS, "abnahme_CheckLocalization.log"))
    ok &= fehler == 0
    bericht.append(f"CheckLocalization: {fehler} Fehler ({dauer:.0f} s)")
    bericht.append("")

    # 3. Prüfszenen auf Englisch
    for name in ("german_finder.txt", "layout_finder.txt"):
        if os.path.exists(os.path.join(LOGS, name)):
            os.remove(os.path.join(LOGS, name))
    bericht.append("Prüfszenen auf Englisch (Fehler = deutsche Soll-Texte der Prüfungen, keine Abnahmefehler):")
    laeufe = [(f"{s}_{teil}" if teil else s, s, extra) for s in szenen
              for teil, extra in LAEUFE.get(s, {"": []}).items()]
    for name, szene, extra in laeufe:
        beginn = time.time()
        protokoll = os.path.join(LOGS, f"abnahme_{name}.log")
        code, dauer = laufen([GODOT, "--path", ".", f"res://tests/{szene}.tscn", "--", "--lang=en", "--find-german",
                              "--find-overflow"] + extra, protokoll)
        ordner = os.path.join(ZIEL, name)
        shutil.rmtree(ordner, ignore_errors=True)
        bilder = [n for n in os.listdir(SCREENS) if n.endswith(".png") and os.path.getmtime(os.path.join(SCREENS, n)) >= beginn]
        if bilder:
            os.makedirs(ordner, exist_ok=True)
            for n in bilder:
                shutil.copy2(os.path.join(SCREENS, n), os.path.join(ordner, n))
        bericht.append(f"  {name}: {fehlerzahl(protokoll)} Fehler, {skriptfehler(protokoll)} SCRIPT ERROR, Exitcode {code}, "
                       f"{len(bilder)} Bilder ({dauer:.0f} s)")
    git = subprocess.run(["git", "checkout", "godot/locations/maps/testmap.tscn"], cwd=REPO, capture_output=True)

    # 4. Bot auf Englisch
    bot_funde = []
    if "--ohne-bot" not in args:
        bot_log = os.path.join(LOGS, "bot.log")
        code, dauer = laufen([GODOT, "--headless", "--path", ".", "res://tests/CheckBot.tscn", "--", "--lang=en"],
                             os.path.join(LOGS, "abnahme_CheckBot.log"), 1800)
        ok &= code == 0
        bericht.append(f"  CheckBot (Drehbücher und Zufallslauf): Exitcode {code} ({dauer:.0f} s)")
        if os.path.exists(bot_log):
            shutil.copy2(bot_log, os.path.join(ZIEL, "bot.log"))
            for zeile in open(bot_log, encoding="utf-8", errors="replace"):
                treffer = BOT_ZEILE.match(zeile.rstrip())
                if treffer and DEUTSCH.search(treffer.group(2)) and not ausnahme(treffer.group(2)):
                    bot_funde.append(zeile.strip())
    bericht.append("")

    # Sucher auswerten
    deutsch, deutsch_aus = [], []
    pfad = os.path.join(LOGS, "german_finder.txt")
    if os.path.exists(pfad):
        for zeile in open(pfad, encoding="utf-8", errors="replace"):
            zeile = zeile.rstrip()
            if zeile and not zeile.startswith("=="):
                (deutsch_aus if ausnahme(zeile) or pruefdaten(zeile.split("\t")[0]) else deutsch).append(zeile)
    layout = []
    pfad = os.path.join(LOGS, "layout_finder.txt")
    if os.path.exists(pfad):
        layout = [z.rstrip() for z in open(pfad, encoding="utf-8", errors="replace") if z.strip() and not z.startswith("==")]
    ok &= not deutsch and not bot_funde
    bericht.append(f"Deutsch-Sucher: {len(deutsch)} Funde, {len(deutsch_aus)} bekannte Ausnahmen")
    bericht += ["    " + z[:220] for z in deutsch]
    bericht.append(f"Bot-Protokoll: {len(bot_funde)} deutsch aussehende Zeilen")
    bericht += ["    " + z[:220] for z in bot_funde[:200]]
    bericht.append(f"Layout-Sucher: {len(layout)} Funde (zur Durchsicht, kein Abnahmefehler)")
    bericht += ["    " + z[:220] for z in layout]
    bericht.append("")
    bericht.append("ERGEBNIS: " + ("bestanden" if ok else "NICHT bestanden"))
    with open(os.path.join(ZIEL, "bericht.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(bericht) + "\n")
    print("\n".join(bericht[:60]))
    print(f"Bericht: {os.path.relpath(os.path.join(ZIEL, 'bericht.txt'), REPO)}")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
