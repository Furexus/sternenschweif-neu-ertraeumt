#!/usr/bin/env python3
"""Den Bot (godot/tests/CheckBot.tscn) in Abschnitten spielen lassen: jeder Abschnitt reicht von einem Kontrollpunkt zum nächsten,
läuft in einem eigenen Godot mit eigenem Benutzerordner und alle laufen gleichzeitig.

    python tools/bot.py                     # nur Abschnitte, die von Änderungen seit dem letzten Commit berührt sind
    python tools/bot.py --seit HEAD~3       # … von Änderungen seit HEAD~3
    python tools/bot.py --alle              # alle Abschnitte (wenige Minuten statt einer Stunde)
    python tools/bot.py 14 19 26_westtuer   # Kapitel bzw. der Abschnitt ab diesem Kontrollpunkt
    python tools/bot.py --alle --seeds 1 2 3  # dieselben Abschnitte mit anderen Würfeln (findet seltene Fehler)
    python tools/bot.py 26 --zufall         # mit Zufallsereignissen und Auslösern „ganze Karte“ (sonst wie in allen Prüfszenen aus)
    python tools/bot.py --alle --neu-laden  # nach jedem Schritt speichern und laden (Protokoll „NACH DEM LADEN ANDERS“)
    python tools/bot.py --alle --regeln off # alle Regelschalter aus (bzw. on = wie das Original)
    python tools/bot.py --umher [BLUT1 …] --seeds 1 2   # Zufallsläufe: die Gruppe irrt auf jeder Karte umher
    python tools/bot.py --fenster --ungeduldig --orte building town_camp travel --seeds 1 2   # hastig, in Gebäuden, Lager, Reise
    python tools/bot.py --fenster --seeds 1 2 3         # Zufallsläufe über die Fenster (Tasten, Knöpfe, Bildpunkte)
    python tools/bot.py --alle --streng     # ohne Zweitversuch: sonst spielt ein gescheiterter Abschnitt noch einmal mit zwei anderen
                                            # Seeds; gelingen beide, gilt er als „Pech“ (unglückliche Würfel) statt als Fehler
    python tools/bot.py --am-stueck         # wie früher alles hintereinander (prüft, ob die Abschnitte zueinander passen)
    python tools/bot.py --liste             # Abschnitte mit Dauer zeigen
    python tools/bot.py 18 19 --merken --parallel 1   # nacheinander, jeder ab dem neuen Kontrollpunkt des vorigen
    python tools/bot.py --alle --merken     # die neuen Kontrollpunkte bestandener Abschnitte als Referenz übernehmen

Referenz (Spielstände, Dauer, was ein Abschnitt berührt): build/bot/ (nicht im Repo). Fehlt sie, dienen die
Kontrollpunkte des letzten ganzen Laufs (%APPDATA%/Sternenschweif/bot). Protokolle: screens/bot/<Abschnitt>.log. Exitcode 0 = bestanden.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", r"D:\Code\Godot\Godot_v4.4-rc1_win64.exe\Godot_v4.4-rc1_win64_console.exe")
BUCH = REPO / "godot" / "tests" / "walkthrough"
HEIM = Path(os.environ.get("APPDATA", "")) / "Sternenschweif"
REFERENZ = REPO / "build" / "bot"
AUSGABE = REPO / "screens" / "bot"
ZEITLIMIT = 600
# Welche Ordner des Spiels welche Spielweise betreffen; alles andere (Autoloads, Regeln, Helden, Kern) betrifft alle
MODI = {"godot/combat/": "modus:fight", "godot/camp/": "modus:camp", "godot/travel/": "modus:travel",
        "godot/locations/buildings/": "modus:building", "godot/locations/": "modus:exploration"}
# ohne Einfluss auf den Ablauf
EGAL = ("tools/", "README", "CHANGELOG", "ANLEITUNG", "VETERANEN", "docs/", "godot/locale/", "godot/assets/", "godot/ui/menus/",
        "godot/tests/check_", "godot/tests/Check", "godot/audio/", ".git")
# Für allgemeine Änderungen: schnelle Abschnitte, die zusammen alle Spielweisen abdecken
SCHNELL = 60
# Zweitversuche eines gescheiterten Abschnitts: Seed plus diese Werte
ZWEITE_SEEDS = (1001, 2002)


def abschnitte():
    """[(Name = Kontrollpunkt am Ende, Kapitel, Einstieg innerhalb des Kapitels oder "", Startpunkt)]"""
    liste = []
    for datei in sorted(BUCH.glob("*.json")):
        d = json.loads(datei.read_text(encoding="utf-8"))
        nummer, einstieg, start = datei.name[:2], "", d.get("start", "neues_spiel")
        for schritt in d["schritte"]:
            if "kontrollpunkt" in schritt:
                name = schritt["kontrollpunkt"]
                liste.append((name, nummer, einstieg, start))
                einstieg = start = name
        if "kontrollpunkt" not in d["schritte"][-1]:   # Rest nach dem letzten Kontrollpunkt
            liste.append((datei.stem + "_ende", nummer, einstieg, start))
    return liste


def merkblatt():
    p = REFERENZ / "abschnitte.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}


def kontrollpunkt(name):
    for ordner in (REFERENZ, HEIM / "bot"):
        if (ordner / (name + ".json")).exists():
            return ordner / (name + ".json")
    return None


def spiele(abschnitt, seed, behalten, extra=()):
    name, kapitel, einstieg, start = abschnitt
    marke = name if seed is None else "%s-%d" % (name, seed)
    heim = Path(tempfile.mkdtemp(prefix="bot_"))
    benutzer = heim / "Sternenschweif"
    (benutzer / "bot").mkdir(parents=True)
    if (HEIM / "settings.cfg").exists():
        shutil.copy(HEIM / "settings.cfg", benutzer)
    if start != "neues_spiel":
        quelle = kontrollpunkt(start)
        if quelle is None:
            return dict(name=marke, ok=False, dauer=0, fehler=["Kontrollpunkt %s fehlt: erst --am-stueck" % start], berührt=[])
        shutil.copy(quelle, benutzer / "bot")
    aufruf = [GODOT, "--headless", "--path", str(REPO / "godot"), "res://tests/CheckBot.tscn", "--", "--walkthrough=" + kapitel, "--segment"]
    aufruf += ["--from=" + einstieg] if einstieg else []
    aufruf += ["--seed=%d" % seed] if seed is not None else []
    return laufe(name, marke, heim, aufruf + list(extra), behalten)


def zufallslauf(marke, szene, argumente):
    """Zufallslauf (Bot läuft umher bzw. Fenster) in einem eigenen Benutzerordner"""
    heim = Path(tempfile.mkdtemp(prefix="bot_"))
    (heim / "Sternenschweif").mkdir()
    # keine Verbindung nach außen: die Update-Quelle ist ein Ordner, den es nicht gibt
    aufruf = [GODOT, "--headless", "--path", str(REPO / "godot"), "res://tests/%s.tscn" % szene, "--",
              "--update-source=" + str(heim / "leer")] + argumente
    return laufe(marke, marke, heim, aufruf, False)


ORTE = ["building", "town_camp", "dungeon_camp", "wild_camp", "travel"]


def karten():
    return sorted(p.stem.upper() for p in (REPO / "godot/locations/maps").glob("*.tscn") if p.stem != "testmap")


def laufe(name, marke, heim, aufruf, behalten):
    benutzer = heim / "Sternenschweif"
    t = time.time()
    fehler = []
    ausgabepfad = heim / "ausgabe.txt"
    with open(ausgabepfad, "wb") as ziel:
        p = subprocess.Popen(aufruf, env=dict(os.environ, APPDATA=str(heim)), stdout=ziel, stderr=subprocess.STDOUT)
        while p.poll() is None:
            time.sleep(0.5)
            grund = ""
            if time.time() - t > ZEITLIMIT:
                grund = "Zeitlimit %d s" % ZEITLIMIT
            elif time.time() - t < 60 and b"Parse Error" in ausgabepfad.read_bytes():   # sonst hängt die leere Szene
                grund = "ein Skript lädt nicht"
            if grund:
                subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)
                fehler.append(grund)
                break
        code = p.wait()
    ausgabe = ausgabepfad.read_bytes()
    ausgabe = ausgabe.decode("utf-8", "replace")
    protokoll = benutzer / "test_logs" / "bot.log"
    log = protokoll.read_text(encoding="utf-8", errors="replace") if protokoll.exists() else ausgabe
    AUSGABE.mkdir(parents=True, exist_ok=True)
    (AUSGABE / (marke + ".log")).write_text(log + "\n--- Ausgabe ---\n" + ausgabe, encoding="utf-8")
    fehler += [z.strip()[:300] for z in log.splitlines() if z.startswith("FEHLER")]
    fehler += [z.strip()[:300] for z in ausgabe.splitlines() if "SCRIPT ERROR" in z][:5]
    if not protokoll.exists():
        fehler += [z.strip()[:300] for z in ausgabe.splitlines() if z.startswith("FEHLER")][:5]
    if "Fehler: " not in ausgabe and not fehler:
        fehler.append("Lauf endete vorzeitig, siehe Protokoll")
    if code != 0 and not fehler:
        fehler.append("Exitcode %d ohne Meldung, siehe Protokoll" % code)
    berührt = benutzer / "test_logs" / "bot_touched.json"
    berührt = json.loads(berührt.read_text(encoding="utf-8")) if berührt.exists() else []
    if behalten and not fehler and (benutzer / "bot" / (name + ".json")).exists():
        REFERENZ.mkdir(parents=True, exist_ok=True)
        shutil.copy(benutzer / "bot" / (name + ".json"), REFERENZ)
    shutil.rmtree(heim, ignore_errors=True)
    return dict(name=marke, ok=not fehler, dauer=round(time.time() - t), fehler=fehler, berührt=berührt)


def berührte(liste, seit, merk):
    """Abschnitte, die eine Änderung betrifft: geänderte Drehbücher, Ereignisse, Karten und Ordner des Spiels"""
    dateien = subprocess.run(["git", "diff", "--name-only", seit], cwd=REPO, capture_output=True, text=True, encoding="utf-8").stdout.split("\n")
    dateien += subprocess.run(["git", "ls-files", "-o", "--exclude-standard"], cwd=REPO, capture_output=True, text=True, encoding="utf-8").stdout.split("\n")
    dateien = [d for d in dateien if d and not d.startswith(EGAL)]
    marken, kapitel, alles = set(), set(), []
    for d in dateien:
        m = re.match(r"godot/tests/walkthrough/(\d\d)", d)
        karte = re.match(r"godot/locations/maps/(\w+)\.tscn", d)
        if m:
            kapitel.add(m.group(1))
        elif karte:
            marken.add("karte:" + karte.group(1).upper())
        elif d.startswith("godot/data/dsa/"):
            marken |= geänderte_ereignisse(d, seit)
        elif any(d.startswith(o) for o in MODI):
            marken.add(next(v for o, v in MODI.items() if d.startswith(o)))
        elif d.startswith("godot/"):
            alles.append(d)
    gewählt = [a for a in liste if a[1] in kapitel or marken & set(merk.get(a[0], {}).get("berührt", []))]
    if alles or any(m.startswith("modus:") for m in marken):
        # Betrifft vieles: je Marke der schnellste Abschnitt, statt alle
        offen = {b for a in liste for b in merk.get(a[0], {}).get("berührt", []) if b.startswith(("modus:", "karte:"))}
        if not alles:
            offen = {m for m in marken if m.startswith("modus:")}
            gewählt = [a for a in gewählt if a[1] in kapitel or (marken - offen) & set(merk.get(a[0], {}).get("berührt", []))]
            gewählt += [a for a in liste if offen & set(merk.get(a[0], {}).get("berührt", [])) and merk[a[0]]["dauer"] <= SCHNELL]
        while alles and offen:
            beste = max(liste, key=lambda a: len(offen & set(merk.get(a[0], {}).get("berührt", []))) / (10 + merk.get(a[0], {}).get("dauer", 999)))
            neu = offen & set(merk.get(beste[0], {}).get("berührt", []))
            if not neu:
                break
            gewählt.append(beste)
            offen -= neu
    print("%d geänderte Dateien mit Einfluss auf den Ablauf" % len(dateien))
    return [a for a in liste if a in gewählt]


def geänderte_ereignisse(datei, seit):
    def lesen(text):
        try:
            d = json.loads(text)
        except ValueError:
            return {}
        return {e["id"]: e for e in d.get("events", d.get("flows", [])) if "id" in e}
    alt = subprocess.run(["git", "show", "%s:%s" % (seit, datei)], cwd=REPO, capture_output=True, text=True, encoding="utf-8").stdout
    neu = (REPO / datei).read_text(encoding="utf-8") if (REPO / datei).exists() else ""
    alt, neu = lesen(alt), lesen(neu)
    return {"ereignis:" + k for k in set(alt) | set(neu) if alt.get(k) != neu.get(k)}


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("namen", nargs="*", help="Kapitel (14) oder Kontrollpunkte (Abschnitt ab dort)")
    ap.add_argument("--alle", action="store_true")
    ap.add_argument("--seit", default="HEAD")
    ap.add_argument("--seeds", type=int, nargs="+", default=[None])
    ap.add_argument("--parallel", type=int, default=max(2, (os.cpu_count() or 4) // 2))
    ap.add_argument("--merken", action="store_true")
    ap.add_argument("--am-stueck", action="store_true")
    ap.add_argument("--liste", action="store_true")
    ap.add_argument("--zufall", action="store_true", help="Zufallsereignisse und Auslöser „ganze Karte“ wie im Spiel")
    ap.add_argument("--regeln", choices=["on", "off"], help="alle Regelschalter an (wie das Original) bzw. aus")
    ap.add_argument("--neu-laden", action="store_true", help="nach jedem Schritt speichern und laden")
    ap.add_argument("--umher", action="store_true", help="statt der Geschichte: je Karte und Seed ein Zufallslauf")
    ap.add_argument("--fenster", action="store_true", help="statt der Geschichte: Zufallsläufe über die Fenster")
    ap.add_argument("--ungeduldig", action="store_true", help="zu --fenster: Doppelklicks, Tastenstöße, mehrere Eingaben im selben Bild")
    ap.add_argument("--orte", nargs="+", choices=ORTE, default=[""], help="zu --fenster: Beginn in Gebäuden, im Lager oder auf der Reise")
    ap.add_argument("--schritte", type=int, default=200)
    ap.add_argument("--streng", action="store_true", help="gescheiterte Abschnitte nicht mit anderen Seeds wiederholen")
    a = ap.parse_args()
    if a.am_stueck:
        return subprocess.run([GODOT, "--headless", "--path", str(REPO / "godot"), "res://tests/CheckBot.tscn"]).returncode
    liste, merk = abschnitte(), merkblatt()
    if a.liste:
        for name, kapitel, _, start in liste:
            print("%s  %-32s ab %-28s %4s s" % (kapitel, name, start, merk.get(name, {}).get("dauer", "?")))
        return 0
    if a.umher or a.fenster:
        seeds = [1 if s is None else s for s in a.seeds]
        if a.umher:
            läufe = [("umher-%s-%d" % (k, s), "CheckBot", ["--random", "--monkey=%d:%d:%s" % (s, a.schritte, k)] + (["--rules=" + a.regeln] if a.regeln else []))
                     for s in seeds for k in (a.namen or karten())]
        else:
            läufe = [("-".join(filter(None, ["fenster", k, o, "ungeduldig" if a.ungeduldig else "", str(s)])), "CheckWindowMonkey",
                      ["--seed=%d" % s, "--steps=%d" % a.schritte, "--map=" + k] + (["--place=" + o] if o else [])
                      + (["--impatient"] if a.ungeduldig else []))
                     for s in seeds for k in (a.namen or ["KVIRASIM"]) for o in a.orte]
        return berichte(a.parallel, [lambda l=l: zufallslauf(*l) for l in läufe])
    if a.namen:
        wahl = [x for x in liste if any(x[1] == n or x[3] == n for n in a.namen)]
    elif a.alle:
        wahl = liste
    else:
        wahl = berührte(liste, a.seit, merk)
    if not wahl:
        print("Kein Abschnitt betroffen.")
        return 0
    aufträge = [(x, s) for s in a.seeds for x in wahl]
    if a.parallel > 1:   # die langen zuerst; nacheinander gilt die Reihenfolge der Geschichte
        aufträge.sort(key=lambda p: -merk.get(p[0][0], {}).get("dauer", 0))
    def gemerkt(r):
        if a.merken and r["ok"]:
            merk[r["name"]] = {"dauer": r["dauer"], "berührt": r["berührt"]}
    extra = ["--random"] if a.zufall else []
    extra += ["--rules=" + a.regeln] if a.regeln else []
    extra += ["--reload"] if a.neu_laden else []
    def lauf(x, s):
        r = spiele(x, s, a.merken, extra)
        if not r["ok"] and r["dauer"] > 0 and not a.streng and not a.merken:
            versuche = [spiele(x, (s or 0) + weiter, False, extra) for weiter in ZWEITE_SEEDS]
            gelungen = sum(v["ok"] for v in versuche)
            r["pech"] = gelungen == len(versuche)
            r["fehler"].append("Zweitversuche: %d von %d gelungen" % (gelungen, len(versuche)))
        return r
    code = berichte(a.parallel, [lambda x=x, s=s: lauf(x, s) for x, s in aufträge], gemerkt)
    if a.merken:
        REFERENZ.mkdir(parents=True, exist_ok=True)
        (REFERENZ / "abschnitte.json").write_text(json.dumps(merk, ensure_ascii=False, indent=1), encoding="utf-8")
    return code


def berichte(parallel, läufe, je_lauf=lambda r: None):
    """Alle Läufe spielen, je Lauf eine Zeile; Exitcode 1, wenn einer scheitert (Pech bei den Würfeln zählt nicht)"""
    print("%d Läufe, %d gleichzeitig" % (len(läufe), parallel), flush=True)
    t, schlecht, pech = time.time(), 0, 0
    with ThreadPoolExecutor(parallel) as pool:
        for r in pool.map(lambda lauf: lauf(), läufe):
            print("%s %-34s %4d s  %s" % ("ok    " if r["ok"] else "PECH  " if r.get("pech") else "FEHLER", r["name"], r["dauer"], " | ".join(r["fehler"])), flush=True)
            pech += r.get("pech", False)
            schlecht += not r["ok"] and not r.get("pech")
            je_lauf(r)
    print("%d von %d bestanden%s, %d s" % (len(läufe) - schlecht - pech, len(läufe),
                                            ", %d an den Würfeln gescheitert" % pech if pech else "", time.time() - t))
    return 1 if schlecht else 0


if __name__ == "__main__":
    sys.exit(main())
