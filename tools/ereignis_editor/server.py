#!/usr/bin/env python3
"""Lokaler Server für den Ereignis-Editor.

Liefert die Editor-Seite aus, stellt die Wortlisten je Modus bereit
(vocab/dsa/*.json, vocab/mireth/*.json, dazu vocab/konvertierung.json) und
liest/schreibt Ereignisdateien – Mireth: .evt (godot/data/events/), DSA:
.devt (godot/data/dsa/events/, Texte nur als Verweis in die Original-LTX,
siehe /api/ltx) –, Gesprächsdateien (Mireth .tlk in godot/data/dialogs/,
DSA .dtlk in godot/data/dsa/dialogs/) sowie .jtx/.jnc
(godot/data/junctions/); die Vorschau der Weggabelungs-Texte nutzt
tools/weggabelungen/gabelung.py. Nur Standard-
bibliothek; lauscht ausschließlich auf 127.0.0.1.

  python tools/ereignis_editor/server.py [--port 8765] [--kein-browser]
"""

import argparse
import importlib
import json
import re
import shutil
import sys
import time
import webbrowser
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

HIER = Path(__file__).resolve().parent
WURZEL = HIER.parents[1]
EVENTS = WURZEL / "godot" / "data" / "events"
DSA_EVENTS = WURZEL / "godot" / "data" / "dsa" / "events"
DIALOGS = WURZEL / "godot" / "data" / "dialogs"
DSA_DIALOGS = WURZEL / "godot" / "data" / "dsa" / "dialogs"
# Gebäude für den Knoten „Gebäude betreten“: die erzeugten des Originals (tools/referenz_godot.py, nicht im Repo)
# und eigene (in Godot als Ressource InnData, ShopData … gespeichert)
BUILDING_DIRS = [WURZEL / "godot" / "assets" / "nlt" / "data" / "buildings", WURZEL / "godot" / "data" / "buildings"]
# Kampfszenen für den Knoten „Kampf“: die erzeugten des Originals (tools/kampf_godot.py, godot/combat/fights/dsa/, nicht im
# Repo) und eigene darunter (godot/combat/fights/<…>/fight_NNN_name.tscn)
FIGHT_DIR = WURZEL / "godot" / "combat" / "fights"
# Ressourcenklasse -> Gebäudeart (BuildingEntrance.Type in Godot)
BUILDING_KINDS = {"TempleData": "temple", "TavernData": "tavern", "InnData": "inn", "ShopData": "shop",
                  "SmithData": "smith", "HealerData": "healer", "BrothelData": "brothel"}
LTX = WURZEL / "extracted" / "STAR" / "LTX"
EVENT_IMAGES = WURZEL / "godot" / "assets" / "nlt" / "events"  # tools/ereignisbilder_godot.py
BOB = WURZEL / "godot" / "assets" / "nlt" / "bob"  # tools/gebaeude_godot.py
IMAGE_FILE = re.compile(r"^[A-Z0-9_]+\.(NVF|BOB)$")
JUNCTIONS = WURZEL / "godot" / "data" / "junctions"
VOCAB = HIER / "vocab"
EIGENE_THEMEN = HIER.parent.parent / "godot" / "data" / "dsa" / "dialogs" / "own_topics.json"
BACKUP = HIER / "_backup"
# Dateiart (Endung) -> Ordner und Formatkennung
KINDS = {
    "evt": (EVENTS, "mireth.events"),
    "devt": (DSA_EVENTS, "nlt.events"),
    "tlk": (DIALOGS, "mireth.dialogs"),
    "dtlk": (DSA_DIALOGS, "nlt.dialogs"),
    "jtx": (JUNCTIONS, "mireth.junction_texts"),
    "jnc": (JUNCTIONS, "mireth.junctions"),
}
NAME = re.compile(r"^[a-z0-9_]+\.(evt|devt|tlk|dtlk|jtx|jnc)$")
MODES = {"mireth": "evt", "dsa": "devt"}  # Regelmodus -> Endung der Ereignisdateien
DIALOG_EXT = {"mireth": "tlk", "dsa": "dtlk"}  # Regelmodus -> Endung der Gesprächsdateien

SETTINGS = HIER / "editor_settings.json"


def lade(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def schreibe_json(p, daten):
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        json.dump(daten, f, ensure_ascii=False, indent=1)
        f.write("\n")


def lade_vocab(mode, sprache="de"):
    """Wortlisten eines Modus; in einer anderen Sprache überlagert mit vocab/<mode>/<sprache>/original.json (Namen aus
    den Originaldaten, build_vocab_sprache.py) und eigen.json (von Hand): {Liste: {Kennung: Name}} (G17.6)"""
    vocab = {}
    for f in sorted((VOCAB / mode).glob("*.json")):
        vocab.update({k: v for k, v in lade(f).items() if not k.startswith("_")})
    # Stichwörter mit Schalter (README): gehören dem Spiel, der Editor zeigt sie mit an
    if mode == "dsa" and EIGENE_THEMEN.exists():
        vocab["custom_topics"] = vocab.get("custom_topics", []) + [
            {k: t.get(k) for k in ("id", "name", "rule_option", "rule_label", "excluded")} for t in lade(EIGENE_THEMEN)["topics"]]
    namen = {}
    for f in ("original.json", "eigen.json"):
        p = VOCAB / mode / sprache / f
        if sprache != "de" and p.exists():
            for liste, eintraege in lade(p).items():
                if not liste.startswith("_"):
                    namen.setdefault(liste, {}).update(eintraege)

    def ueberlagern(daten, liste=""):
        if isinstance(daten, dict):
            if "id" in daten and str(daten["id"]) in namen.get(liste, {}):
                daten["name"] = namen[liste][str(daten["id"])]
            for k, v in daten.items():
                ueberlagern(v, k if isinstance(v, list) else liste)
        elif isinstance(daten, list):
            for v in daten:
                ueberlagern(v, liste)

    if namen:
        ueberlagern(vocab)
    return vocab


# Originaltexte je Sprache (G17.6): die STAR.DAT, deren GLOBLTXT die Sprache hat (Spracherkennung wie tools/quellen.py);
# ohne passende Datei die von der Pipeline ausgepackten Texte in extracted/
STAR_KANDIDATEN = [WURZEL / "CD" / "1" / "DATA" / "STAR.DAT", WURZEL / "gamedata" / "DATA" / "STAR.DAT",
                   WURZEL / "gamedata_eng" / "DATA" / "STAR.DAT"]
_star_texte = {}


def star_eintraege(sprache):
    """{Dateiname: Inhalt} der STAR.DAT in dieser Sprache, None wenn es keine gibt"""
    if sprache not in _star_texte:
        sys.path.insert(0, str(WURZEL / "tools"))
        import nlt
        import quellen
        _star_texte[sprache] = None
        for p in STAR_KANDIDATEN:
            if p.exists() and quellen.fassung_der_texte(p) == sprache:
                _star_texte[sprache] = {n: b for n, da, b in nlt.read_container(str(p)) if da}
                break
    return _star_texte[sprache]


def ltx_texte(datei, sprache="de"):
    """Alle Texte eines LTX-Archivs (CP437, durch 0-Bytes getrennt, CR = Zeilenumbruch)
    bzw. einer TLK-Datei (Gesprächsskript oder Dialogbaum, Nummern siehe tools/tlk_skript.py) in der gewünschten
    Sprache, sonst in der Sprache der ausgepackten Daten."""
    if not re.match(r"^[A-Z0-9_]+\.(LTX|TLK)$", datei, re.I):
        raise ValueError("ungültiger Dateiname")
    eintraege = star_eintraege(sprache)
    blob = eintraege.get(datei.upper()) if eintraege else None
    if datei.upper().endswith(".TLK"):
        return tlk_skript.texte(blob if blob else (WURZEL / "extracted" / "STAR" / "TLK" / datei.upper()).read_bytes())
    if blob is None:
        blob = (LTX / datei.upper()).read_bytes()
    texte = blob.split(b"\x00")
    if texte and texte[-1] == b"":
        texte.pop()
    return [t.decode("cp437").replace("\r\n", "\n").replace("\r", "\n") for t in texte]


def slug(text):
    t = text.lower()
    for a, b in (("ä", "ae"), ("ö", "oe"), ("ü", "ue"), ("ß", "ss")):
        t = t.replace(a, b)
    return re.sub(r"[^a-z0-9]+", "_", t).strip("_")


MERKER_NAMEN = WURZEL / "tools" / "daten" / "merker_namen.json"
# Hilfszähler, die nur innerhalb eines Ereignisses leben (kein Spielstand, nicht im Verzeichnis)
TEMP_PREFIX = "tmp_"
WORT = re.compile(r"[a-z][a-z0-9_]*")
# Byte 8 eines Reiseabschnitts (SECTION-Block, merker_namen.json)
REISE_ABSCHNITT = re.compile(r"^reise_a(\d+)_event_state$")


def flag_uses(nodes):
    """Liefert (Name, 'flag'|'counter', 'set'|'read') für alle Merker und Zähler eines Ereignisses.
    Zähler in Rechenausdrücken (`-tmp_spende*100`) findet erst `build_flag_index`."""
    def conds(c):
        if not c:
            return []
        if "conditions" in c:  # Gruppe (mc-Voraussetzungen)
            return [x for sub in c["conditions"] for x in conds(sub)]
        return [c]
    for n in nodes.values():
        if n.get("type") == "set_flag" and n.get("flag"):
            yield n["flag"], "flag", "set"
        if n.get("type") in ("counter", "input_number") and n.get("counter"):
            yield n["counter"], "counter", "set"
        opts = [*(n.get("options") or []), *(n.get("entries") or [])]  # MC/Antworten, Stichwörter
        for c in [*(n.get("conditions") or []), *[o.get("requires") for o in opts]]:
            for x in conds(c):
                if x.get("kind") == "flag" and x.get("flag"):
                    yield x["flag"], "flag", "read"
                elif x.get("kind") == "counter" and x.get("counter"):
                    yield x["counter"], "counter", "read"


def ausdruck_woerter(o):
    """Alle Wörter in den Zeichenketten eines Knotens (für Zähler in Rechenausdrücken)."""
    if isinstance(o, str):
        return set(WORT.findall(o))
    if isinstance(o, dict):
        return set().union(*map(ausdruck_woerter, o.values())) if o else set()
    if isinstance(o, list):
        return set().union(*map(ausdruck_woerter, o)) if o else set()
    return set()


def bereich(datei):
    """Bereich eines Merkers nach der Datei, in der er vorkommt: `dungeon/binge3`, `stadt/kvirasim`,
    `reise/abschnitte` …; Gesprächsdateien `gespraech/<name>`."""
    stamm, ext = datei.rsplit(".", 1)
    if ext == DIALOG_EXT["dsa"] or ext == DIALOG_EXT["mireth"]:
        return "gespraech/" + stamm
    return stamm.replace("_", "/", 1) if "_" in stamm else stamm


def eintraege(data):
    """Ereignisse bzw. Gespräche einer Datei."""
    return data.get("events") or data.get("dialogs") or []


def mode_files(mode):
    """Alle Ereignis- und Gesprächsdateien eines Modus."""
    out = []
    for ext in (MODES[mode], DIALOG_EXT[mode]):
        ordner = KINDS[ext][0]
        out += sorted(ordner.glob(f"*.{ext}")) if ordner.exists() else []
    return out


def build_flag_index(mode="mireth"):
    """Verzeichnis aller Merker (Ja/Nein, `kind` "flag") und Zähler (`kind` "counter") über alle
    Ereignis- und Gesprächsdateien eines Modus – Merkerkatalog für Godot (`FlagCatalog`) und
    „kommt auch vor in“ im Editor. Je Eintrag: wo gesetzt/gelesen, Bereiche (`bereich`); im DSA-Modus
    dazu Länge und Beschreibung aus `merker_namen.json` sowie die Merker, die nur die Spiellogik
    kennt (Bereich `spiel/<Ort>`). `tmp_…`-Hilfszähler fehlen. Liegt im Ereignisordner des Modus."""
    ordner = KINDS[MODES[mode]][0]
    ordner.mkdir(parents=True, exist_ok=True)
    flags = {}
    ereignisse = []

    def eintragen(name, art, how, ev, datei):
        if name.startswith(TEMP_PREFIX):
            return
        e = flags.setdefault(name, {"kind": art, "areas": [], "set_in": [], "read_in": []})
        if art == "counter":
            e["kind"] = "counter"  # als Merker gesetzt, aber irgendwo gezählt: Zähler
        if bereich(datei) not in e["areas"]:
            e["areas"].append(bereich(datei))
        lst = e["set_in" if how == "set" else "read_in"]
        if ev["id"] not in [x["event"] for x in lst]:
            lst.append({"event": ev["id"], "title": ev.get("title", ""), "file": datei})

    for p in mode_files(mode):
        try:
            with open(p, encoding="utf-8") as f:
                data = json.load(f)
        except (OSError, ValueError):
            continue
        for ev in eintraege(data):
            ereignisse.append((ev, p.name))
            for name, art, how in flag_uses(ev.get("nodes", {})):
                eintragen(name, art, how, ev, p.name)
    # Zähler, die nur in Rechenausdrücken gelesen werden (Geld, Schaden, Höchstwerte …)
    zaehler = {n for n, e in flags.items() if e["kind"] == "counter"}
    for ev, datei in ereignisse:
        for name in ausdruck_woerter(ev.get("nodes", {})) & zaehler:
            eintragen(name, "counter", "read", ev, datei)
    if mode == "dsa" and MERKER_NAMEN.exists():
        for name, m in lade(MERKER_NAMEN)["merker"].items():
            if name not in flags:
                ort = name.split("_", 1)[0]
                flags[name] = {"kind": "counter", "areas": ["spiel/" + ort], "set_in": [], "read_in": []}
            flags[name].update({"length": m.get("length", 1), "description": m.get("description", "")})
            if m.get("timer"):
                flags[name]["timer"] = True
        # Startwerte von SECTION Byte 8 (erzeuge.py): auch Abschnitte ohne Ereignis, ihr Wert sperrt die Zufallsbegegnungen
        startwerte = ordner.parent / "travel_section_states.json"
        start = lade(startwerte).get("states", {}) if startwerte.exists() else {}
        for name in start:
            flags.setdefault(name, {"kind": "counter", "areas": ["reise/abschnitte"], "set_in": [], "read_in": []})
        for name, e in flags.items():
            m = REISE_ABSCHNITT.match(name)
            if m and not e.get("description"):
                e["description"] = f"Ereigniszustand von Reiseabschnitt {m[1]} (SECTION Byte 8)"
            if m:
                e["description"] = e["description"].split(" – Startwert")[0] + f" – Startwert {start.get(name, 0)}"
    for e in flags.values():
        e["areas"].sort()
    out = {"format": "mireth.flags" if mode == "mireth" else "nlt.flags", "version": 2,
           "_hinweis": f"Automatisch erzeugt beim Speichern von .{MODES[mode]}/.{DIALOG_EXT[mode]}-Dateien – nicht von Hand bearbeiten.",
           "flags": dict(sorted(flags.items()))}
    schreibe_json(ordner / "flags.json", out)
    return out


def dialog_index(mode):
    """Alle Gespräche eines Modus: [{id, title, file}] – für die Auswahl im Knoten „Gespräch“."""
    ext = DIALOG_EXT[mode]
    ordner = KINDS[ext][0]
    out = []
    for p in sorted(ordner.glob(f"*.{ext}")) if ordner.exists() else []:
        try:
            with open(p, encoding="utf-8") as f:
                data = json.load(f)
        except (OSError, ValueError):
            continue
        out += [{"id": d["id"], "title": d.get("title", ""), "file": p.name} for d in data.get("dialogs", [])]
    return out


def building_index():
    """Alle Gebäude-Ressourcen: [{path (res://…), kind, label, own}] – für den Knoten „Gebäude betreten“.
    Bei jedem Aufruf neu gelesen; die Art steht im Kopf der .tres (script_class)."""
    out = []
    for wurzel in BUILDING_DIRS:
        for p in sorted(wurzel.rglob("*.tres")) if wurzel.exists() else []:
            try:
                with open(p, encoding="utf-8") as f:
                    kopf = f.readline()
            except OSError:
                continue
            m = re.search(r'script_class="(\w+)"', kopf)
            kind = BUILDING_KINDS.get(m.group(1)) if m else None
            if kind is None:
                continue
            rel = p.relative_to(WURZEL / "godot").as_posix()
            out.append({"path": "res://" + rel, "kind": kind, "label": f"{kind}/{p.stem}",
                        "own": wurzel == BUILDING_DIRS[1]})
    return out


_GEGNERNAME = {}


def _gegner_name(res_pfad):
    """Anzeigename einer Enemy-Ressource (display_name), zwischengespeichert"""
    if res_pfad not in _GEGNERNAME:
        name = Path(res_pfad).stem
        p = WURZEL / "godot" / res_pfad.replace("res://", "")
        try:
            m = re.search(r'^display_name = "([^"]*)"', p.read_text(encoding="utf-8"), re.M)
            if m:
                name = m.group(1)
        except OSError:
            pass
        _GEGNERNAME[res_pfad] = name
    return _GEGNERNAME[res_pfad]


def monster_index():
    """Gegnerarten aus Godot (godot/assets/nlt/fight/enemies/NNN_<figur>.tres): [{nr, name}] – für die Gruppen des
    dynamischen Kampfs (Kampf 171)."""
    ordner = WURZEL / "godot" / "assets" / "nlt" / "fight" / "enemies"
    out = []
    for p in sorted(ordner.glob("*.tres")) if ordner.exists() else []:
        nr = p.stem.split("_")[0]
        if nr.isdigit():
            out.append({"nr": int(nr), "name": _gegner_name("res://" + p.relative_to(WURZEL / "godot").as_posix())})
    return sorted(out, key=lambda m: m["nr"])


def fight_index():
    """Alle Kampfszenen in Godot: [{nr, name, path, special, enemies: [{name, count, late}]}] – für den Knoten „Kampf“.
    Gelesen aus den .tscn (fight_id, fight_name, je Gegnerknoten `enemy` und `appear_round`); bei jedem Aufruf neu."""
    out = []
    for p in sorted(FIGHT_DIR.rglob("fight_*.tscn")) if FIGHT_DIR.exists() else []:
        try:
            text = p.read_text(encoding="utf-8")
        except OSError:
            continue
        nr = re.search(r"^fight_id = (\d+)", text, re.M)
        if not nr:
            continue
        name = re.search(r'^fight_name = "([^"]*)"', text, re.M)
        special = re.search(r"^special = (\d+)", text, re.M)
        res = {i: pfad for pfad, i in re.findall(r'\[ext_resource type="Resource"[^\]]*path="([^"]+)" id="([^"]+)"\]', text)}
        zaehler = {}
        for block in re.split(r"\n(?=\[node )", text):
            m = re.search(r'^enemy = ExtResource\("([^"]+)"\)', block, re.M)
            if not m or m.group(1) not in res:
                continue
            spaet = re.search(r"^appear_round = (\d+)", block, re.M)
            schluessel = (_gegner_name(res[m.group(1)]), bool(spaet and int(spaet.group(1)) > 0))
            zaehler[schluessel] = zaehler.get(schluessel, 0) + 1
        out.append({"nr": int(nr.group(1)), "name": name.group(1) if name else p.stem,
                    "path": "res://" + p.relative_to(WURZEL / "godot").as_posix(), "special": bool(special and special.group(1) != "0"),
                    "enemies": [{"name": n, "count": c, "late": spaet} for (n, spaet), c in zaehler.items()]})
    out.sort(key=lambda f: f["nr"])
    return out


# Generator der Weggabelungs-Texte für die Vorschau
sys.path.insert(0, str(WURZEL / "tools" / "weggabelungen"))
import gabelung  # noqa: E402
# Gesprächsdateien des Originals (Skripte und Dialogbäume)
sys.path.insert(0, str(WURZEL / "tools"))
import tlk_skript  # noqa: E402


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(HIER / "web"), **kwargs)

    def log_message(self, fmt, *args):
        if "/api/" in (str(args[0]) if args else ""):
            sys.stderr.write("%s\n" % (fmt % args))

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    # ---------------------------------------------------------------- Hilfen
    def antwort(self, status, daten):
        body = json.dumps(daten, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def dateiname(self):
        name = parse_qs(urlparse(self.path).query).get("name", [""])[0]
        if not NAME.match(name):
            self.antwort(400, {"error": "Ungültiger Dateiname (erlaubt: a-z, 0-9, _ und Endung .evt/.devt/.tlk/.dtlk/.jtx/.jnc)."})
            return None
        return KINDS[name.rsplit(".", 1)[1]][0] / name

    # ---------------------------------------------------------------- GET
    def do_GET(self):
        pfad = urlparse(self.path).path
        if pfad == "/favicon.ico":
            self.send_response(204)
            self.end_headers()
            return
        query = parse_qs(urlparse(self.path).query)
        mode = query.get("mode", ["mireth"])[0]
        sprache = query.get("lang", ["de"])[0]
        if mode not in MODES:
            return self.antwort(400, {"error": f"unbekannter Modus {mode}"})
        if pfad == "/api/vocab":
            return self.antwort(200, lade_vocab(mode, sprache))
        if pfad == "/api/conversion":
            # alles, was die Umwandlung DSA <-> Mireth braucht
            kpath = VOCAB / "konvertierung.json"
            return self.antwort(200, {"dsa": lade_vocab("dsa"), "mireth": lade_vocab("mireth"),
                                      "map": lade(kpath) if kpath.exists() else {}})
        if pfad == "/api/ltx":
            # Originaltext für einen text_ref {file, index} (nur lesend, aus extracted/)
            try:
                texte = ltx_texte(query.get("file", [""])[0], sprache)
            except (ValueError, OSError) as e:
                return self.antwort(404, {"error": f"LTX nicht lesbar: {e}"})
            if "index" in query:
                i = int(query["index"][0])
                return self.antwort(200, {"text": texte[i] if 0 <= i < len(texte) else None, "count": len(texte)})
            return self.antwort(200, {"texts": texte})
        if pfad == "/api/image":
            # Bild eines Textknotens {file, index} als PNG (aus der Pipeline, nur lesend); Animationen: erstes Bild
            datei = query.get("file", [""])[0].upper()
            if not IMAGE_FILE.match(datei):
                return self.antwort(400, {"error": "ungültige Bilddatei"})
            if datei.endswith(".BOB"):
                png = BOB / datei[:-4] / "base.png"
            else:
                png = EVENT_IMAGES / datei / ("%03d.png" % int(query.get("index", ["0"])[0]))
            if not png.exists():
                return self.antwort(404, {"error": f"{png.relative_to(WURZEL)} fehlt (python tools/ereignisbilder_godot.py)"})
            body = png.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "image/png")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        if pfad == "/api/flags":
            return self.antwort(200, build_flag_index(mode)["flags"])
        if pfad == "/api/dialogs":
            return self.antwort(200, dialog_index(mode))
        if pfad == "/api/buildings":
            return self.antwort(200, building_index())
        if pfad == "/api/fights":
            return self.antwort(200, fight_index())
        if pfad == "/api/monsters":
            return self.antwort(200, monster_index())
        if pfad == "/api/settings":
            if SETTINGS.exists():
                with open(SETTINGS, encoding="utf-8") as f:
                    return self.antwort(200, json.load(f))
            return self.antwort(200, {})
        if pfad == "/api/files":
            kind = query.get("kind", ["evt"])[0]
            if kind not in KINDS:
                return self.antwort(400, {"error": f"unbekannte Dateiart {kind}"})
            ordner = KINDS[kind][0]
            ordner.mkdir(parents=True, exist_ok=True)
            return self.antwort(200, sorted(p.name for p in ordner.glob(f"*.{kind}")))
        if pfad == "/api/file":
            ziel = self.dateiname()
            if ziel is None:
                return
            if not ziel.exists():
                return self.antwort(404, {"error": f"{ziel.name} existiert nicht."})
            with open(ziel, encoding="utf-8") as f:
                return self.antwort(200, json.load(f))
        return super().do_GET()

    # ---------------------------------------------------------------- POST
    def body(self):
        laenge = int(self.headers.get("Content-Length", 0))
        return json.loads(self.rfile.read(laenge).decode("utf-8"))

    def do_POST(self):
        pfad = urlparse(self.path).path
        if pfad == "/api/junction/preview":
            try:
                a = self.body()
                importlib.reload(gabelung)  # Änderungen am Generator ohne Neustart übernehmen
                res = gabelung.preview(a["texts"], a.get("junction"), a.get("arrival"), a.get("preset"),
                                       a.get("directions", "relative"), a.get("light", False), a.get("show_translation", False),
                                       a.get("seed"), a.get("count", 1), a.get("approved_only", False))
                return self.antwort(200, res)
            except Exception as e:  # Vorschau darf den Server nie beenden
                return self.antwort(400, {"error": f"{type(e).__name__}: {e}"})
        if pfad == "/api/settings":
            with open(SETTINGS, "w", encoding="utf-8", newline="\n") as f:
                json.dump(self.body(), f, ensure_ascii=False, indent=1)
                f.write("\n")
            return self.antwort(200, {"ok": True})
        if pfad == "/api/items/custom":
            # neuer eigener Gegenstand. DSA: Zahl ab 1000 (fortlaufend), Mireth: Text-ID aus dem Namen
            mode = parse_qs(urlparse(self.path).query).get("mode", ["mireth"])[0]
            if mode not in MODES:
                return self.antwort(400, {"error": f"unbekannter Modus {mode}"})
            a = self.body()
            name = (a.get("name") or "").strip()
            if not name or not a.get("type"):
                return self.antwort(400, {"error": "Name und Typ sind nötig."})
            basis = lade(VOCAB / mode / "items.json")["items"]
            cpath = VOCAB / mode / "items_custom.json"
            custom = lade(cpath) if cpath.exists() else {"custom_items": []}
            vorhanden = [i["id"] for i in basis] + [i["id"] for i in custom["custom_items"]]
            if mode == "dsa":
                new_id = max([999] + [i for i in vorhanden if isinstance(i, int) and i >= 1000]) + 1
            else:
                new_id = (a.get("id") or "").strip() or slug(name)
                if not re.match(r"^[a-z][a-z0-9_]*$", new_id):
                    return self.antwort(400, {"error": "ID: nur a-z, 0-9 und _, beginnt mit Buchstaben."})
                if new_id in vorhanden:
                    return self.antwort(400, {"error": f"ID '{new_id}' gibt es schon."})
            item = {"id": new_id, "name": name, "type": a["type"]}
            if a.get("subtype"):
                item["subtype"] = a["subtype"]
            item["groups"] = a.get("groups") or []
            if a.get("info"):
                item["info"] = a["info"]
            custom["custom_items"].append(item)
            schreibe_json(cpath, custom)
            return self.antwort(200, item)
        if pfad == "/api/topics/custom":
            # neues eigenes Stichwort (Gesprächsthema): Text-ID aus dem Namen
            mode = parse_qs(urlparse(self.path).query).get("mode", ["mireth"])[0]
            if mode not in MODES:
                return self.antwort(400, {"error": f"unbekannter Modus {mode}"})
            a = self.body()
            name = (a.get("name") or "").strip()
            new_id = (a.get("id") or "").strip() or slug(name)
            if not name or not re.match(r"^[a-z][a-z0-9_]*$", new_id):
                return self.antwort(400, {"error": "Name nötig; ID: nur a-z, 0-9 und _, beginnt mit Buchstaben."})
            tpath = VOCAB / mode / "topics.json"
            cpath = VOCAB / mode / "topics_custom.json"
            custom = lade(cpath) if cpath.exists() else {"custom_topics": []}
            vorhanden = [t["id"] for t in (lade(tpath)["topics"] if tpath.exists() else [])] + [t["id"] for t in custom["custom_topics"]] \
                + ([t["id"] for t in lade(EIGENE_THEMEN)["topics"]] if mode == "dsa" and EIGENE_THEMEN.exists() else [])
            if new_id in vorhanden:
                return self.antwort(400, {"error": f"Stichwort '{new_id}' gibt es schon."})
            topic = {"id": new_id, "name": name}
            custom["custom_topics"].append(topic)
            schreibe_json(cpath, custom)
            return self.antwort(200, topic)
        if pfad != "/api/file":
            return self.antwort(404, {"error": "unbekannt"})
        ziel = self.dateiname()
        if ziel is None:
            return
        try:
            daten = self.body()
        except ValueError as e:
            return self.antwort(400, {"error": f"Kein gültiges JSON: {e}"})
        ordner, format_ = KINDS[ziel.suffix[1:]]
        if daten.get("format") != format_:
            return self.antwort(400, {"error": f"Falsches Format (erwartet '{format_}')."})
        ordner.mkdir(parents=True, exist_ok=True)
        if ziel.exists():
            BACKUP.mkdir(exist_ok=True)
            shutil.copy2(ziel, BACKUP / f"{ziel.stem}_{time.strftime('%Y%m%d_%H%M%S')}{ziel.suffix}")
            # nur die letzten 20 Sicherungen je Datei behalten
            alte = sorted(BACKUP.glob(f"{ziel.stem}_*{ziel.suffix}"))
            for f in alte[:-20]:
                f.unlink()
        tmp = ziel.with_suffix(ziel.suffix + ".tmp")
        with open(tmp, "w", encoding="utf-8", newline="\n") as f:
            json.dump(daten, f, ensure_ascii=False, indent=1)
            f.write("\n")
        tmp.replace(ziel)
        if ziel.suffix in (".evt", ".tlk"):
            build_flag_index("mireth")
        elif ziel.suffix in (".devt", ".dtlk"):
            build_flag_index("dsa")
        return self.antwort(200, {"ok": True, "name": ziel.name})


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--kein-browser", action="store_true")
    args = ap.parse_args()
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    url = f"http://127.0.0.1:{args.port}/"
    print(f"Ereignis-Editor läuft auf {url}  (Beenden mit Strg+C)")
    print(f"Ereignisdateien: {EVENTS} (Mireth), {DSA_EVENTS} (DSA)")
    print(f"Gesprächsdateien: {DIALOGS} (Mireth), {DSA_DIALOGS} (DSA)")
    for mode in MODES:
        build_flag_index(mode)
    if not args.kein_browser:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
