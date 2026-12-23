#!/usr/bin/env python3
"""Weggabelungs-Texte – Referenzimplementierung des modularen Textsystems.

Setzt aus Textbausteinen (godot/data/junctions/*.jtx) und Kreuzungen
(godot/data/junctions/*.jnc) Beschreibungen für Weggabelungen zusammen,
abhängig von Jahreszeit, Tageszeit, Wetter, Wind, Schneedecke, Biom und
anwesenden Gefährten. Der Ereignis-Editor nutzt dieses Modul für seine
Vorschau; die Godot-Umsetzung folgt diesem Verhalten (siehe PLAN.md,
Platzhalter in PLATZHALTER.md).

Befehle:
  text        einen Text erzeugen (Kontext vorgeben, Rest zufällig)
  stichprobe  mehrere zufällige Texte erzeugen
  pruefen     Daten auf Fehler prüfen
  abdeckung   Lücken je Pool auflisten
  statistik   Bausteine zählen und mit den Zielmengen vergleichen

Beispiele:
  python tools/weggabelungen/gabelung.py text --kreuzung beispiele.001 --weather rain --debug
  python tools/weggabelungen/gabelung.py stichprobe -n 5 --biome steppe
  python tools/weggabelungen/gabelung.py abdeckung --pool senses
"""

import argparse
import json
import random
import re
import sys
from collections import Counter, deque
from itertools import product
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "godot" / "data" / "junctions"
PARTY_VOCAB = ROOT / "tools" / "ereignis_editor" / "vocab" / "party.json"

FORMAT_TEXTS = "mireth.junction_texts"
FORMAT_JUNCTIONS = "mireth.junctions"

WAY_FIELDS = ("indef", "def", "acc", "dat", "short", "short_acc", "short_dat", "pron", "rel", "dir", "dest")
TOPOLOGY_KEYS = {
    "waypoint": {"I", "W"},
    "bend": {"I", "W"},
    "branch": {"I", "S", "B"},
    "fork": {"I", "L", "R"},
    "t_junction": {"I", "L", "R"},
    "crossroads": {"I", "L", "S", "R"},
    "fan": {"I", "L", "M", "R"},
}
# Artikel für short/short_acc/short_dat sowie Personalpronomen
ARTICLES = {"m": ("der", "den", "dem", "er"), "f": ("die", "die", "der", "sie"), "n": ("das", "das", "dem", "es")}
NUMBER_WORDS = {1: "ein", 2: "zwei", 3: "drei", 4: "vier"}

PLACEHOLDER = re.compile(r"\{([^{}~][^{}]*)\}")
ALTERNATIVE = re.compile(r"\{~([^{}]*)\}")
OPTIONAL = re.compile(r"\[([^\[\]]*)\]")


# ---------------------------------------------------------------- Daten

def _as_lists(cond):
    return {d: (v if isinstance(v, list) else [v]) for d, v in (cond or {}).items()}


def normalize(frag):
    frag["when"] = _as_lists(frag.get("when"))
    frag["unless"] = _as_lists(frag.get("unless"))
    frag.setdefault("weight", 1.0)
    frag.setdefault("status", "draft")
    return frag


class Texts:
    """Textbausteine, Wegarten, Ziele und Konfiguration aus einer .jtx-Datei."""

    def __init__(self, data):
        if data.get("format") != FORMAT_TEXTS:
            raise ValueError(f"keine Textdatei (Formatkennung '{FORMAT_TEXTS}' fehlt)")
        data = json.loads(json.dumps(data))  # eigene Kopie, Normalisierung verändert sie
        self.config = data["config"]
        self.pools = {p: [normalize(f) for f in lst] for p, lst in data.get("pools", {}).items()}
        self.way_types = data.get("way_types", {})
        self.destinations = data.get("destinations", {})
        for tid, t in self.way_types.items():
            for i, v in enumerate(t["variants"], 1):
                v.setdefault("id", f"way_type.{tid}.{i:02d}")
                normalize(v)
        for did, d in self.destinations.items():
            for i, v in enumerate(d["variants"], 1):
                v.setdefault("id", f"destination.{did}.{i:02d}")
                normalize(v)
        # Feste Elemente einer Kreuzung: Landschaft und Schild-Aussehen, je mit Varianten
        self.scenery = data.get("scenery", {})
        self.sign_looks = data.get("sign_looks", {})
        for lib, prefix in ((self.scenery, "scenery"), (self.sign_looks, "sign_look")):
            for eid, e in lib.items():
                for i, v in enumerate(e["variants"], 1):
                    v.setdefault("id", f"{prefix}.{eid}.{i:02d}")
                    normalize(v)
        self.plan = self.config["plan"]
        self.dims = dict(self.config["dimensions"], **self.config["local_dimensions"])

    @classmethod
    def load(cls, path):
        with open(path, encoding="utf-8") as f:
            return cls(json.load(f))


def load_junctions(paths):
    junctions = {}
    for p in paths:
        with open(p, encoding="utf-8") as f:
            d = json.load(f)
        if d.get("format") != FORMAT_JUNCTIONS:
            raise ValueError(f"{p}: keine Kreuzungsdatei")
        for j in d["junctions"]:
            junctions[j["id"]] = j
    return junctions


def companion_names():
    try:
        with open(PARTY_VOCAB, encoding="utf-8") as f:
            return {c["id"]: c["name"] for c in json.load(f)["companions"]}
    except OSError:
        return {}


# ---------------------------------------------------------------- Auswahl

def _hit(ctx_value, allowed):
    if isinstance(ctx_value, (list, set, tuple)):  # z. B. anwesende Gefährten
        return any(v in allowed for v in ctx_value)
    return ctx_value in allowed


def matches(frag, ctx):
    """True, wenn alle when-Bedingungen erfüllt und keine unless-Bedingung zutrifft."""
    for dim, allowed in frag["when"].items():
        if not _hit(ctx.get(dim), allowed):
            return False
    for dim, forbidden in frag["unless"].items():
        if _hit(ctx.get(dim), forbidden):
            return False
    return True


class Picker:
    """Gewichtete Zufallsauswahl mit Gedächtnis gegen Wiederholungen."""

    def __init__(self, rng, memory=40, bonus=1.5, approved_only=False):
        self.rng = rng
        self.recent = deque(maxlen=memory)
        self.bonus = bonus
        self.approved_only = approved_only

    def pick(self, candidates, ctx, avoid=()):
        ok = [f for f in candidates if matches(f, ctx) and (not self.approved_only or f["status"] == "approved")]
        if not ok:
            return None
        fresh = [f for f in ok if f["id"] not in self.recent and f["id"] not in avoid]
        choice = fresh or [f for f in ok if f["id"] not in avoid] or ok
        # Speziellere Bausteine (mehr Bedingungen) werden bevorzugt
        weights = [f["weight"] * self.bonus ** len(f["when"]) for f in choice]
        f = self.rng.choices(choice, weights)[0]
        self.recent.append(f["id"])
        return f


def weighted(rng, table):
    keys = [k for k, v in table.items() if v > 0]
    return rng.choices(keys, [table[k] for k in keys])[0]


def stable_hash(s):
    """FNV-1a (32 Bit) – identisch in textcore.js, damit Editor und Generator dieselbe Variante wählen."""
    h = 0x811C9DC5
    for b in s.encode("utf-8"):
        h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
    return h


def pick_fixed(variants, ctx, key):
    """Feste Auswahl: die speziellste passende Variante; bei Gleichstand entscheidet der Schlüssel, nicht der Zufall."""
    ok = [v for v in variants if matches(v, ctx)]
    if not ok:
        return None
    best = max(len(v["when"]) for v in ok)
    top = [v for v in ok if len(v["when"]) == best]
    return top[stable_hash(key) % len(top)]


# ---------------------------------------------------------------- Vorlagen

def render(text, values, rng):
    text = ALTERNATIVE.sub(lambda m: rng.choice(m.group(1).split("|")), text)

    def optional(m):
        inner = m.group(1)
        return inner if all(values.get(n) for n in PLACEHOLDER.findall(inner)) else ""

    text = OPTIONAL.sub(optional, text)

    def replace(m):
        name = m.group(1)
        if name not in values:
            raise KeyError(f"unbekannter Platzhalter {{{name}}}")
        return values[name]

    return PLACEHOLDER.sub(replace, text)


CONTRACTIONS = {"von": "vom", "zu": "zum", "an": "am", "bei": "beim"}


def smooth(text):
    text = re.sub(r"\s+", " ", text).strip()
    text = re.sub(r"\s+([,.;:!?“])", r"\1", text)
    text = re.sub(r",\s*,", ",", text)
    # Präposition + Artikel zusammenziehen (von dem → vom …)
    text = re.sub(r"\b(von|zu|an|bei) dem\b", lambda m: CONTRACTIONS[m.group(1)], text)
    text = re.sub(r"\b(Von|Zu|An|Bei) dem\b", lambda m: CONTRACTIONS[m.group(1).lower()].capitalize(), text)
    # Satzanfänge groß schreiben (nach . ! ? und am Anfang, auch hinter „)
    return re.sub(r"(^|[.!?]\s+)(„?)([a-zäöü])", lambda m: m.group(1) + m.group(2) + m.group(3).upper(), text)


# ---------------------------------------------------------------- Geometrie

def normalize_angle(d):
    d = (d + 180) % 360 - 180
    return 180.0 if d == -180 else d


def relative_class(d, th):
    a = abs(d)
    if a <= th["straight"]:
        return "straight"
    side = "right" if d > 0 else "left"
    if a <= th["half"]:
        return "half_" + side
    if a <= th["full"]:
        return side
    return "sharp_" + side


def absolute_class(angle):
    return ("n", "ne", "e", "se", "s", "sw", "w", "nw")[int(((angle % 360) + 22.5) // 45) % 8]


def classify(exits, th):
    """exits: Liste (weg, relativer Winkel). Liefert Topologie und Kürzel-Zuordnung."""
    s = sorted(exits, key=lambda x: x[1])  # von links (negativ) nach rechts
    straight = [x for x in s if abs(x[1]) <= th["straight"]]
    across = th["half"]
    if len(s) == 1:
        return ("waypoint" if straight else "bend"), {"W": s[0]}
    if len(s) == 2:
        if len(straight) == 1:
            g = straight[0]
            z = s[1] if s[0] is g else s[0]
            return "branch", {"S": g, "B": z}
        if s[0][1] < -across and s[1][1] > across:
            return "t_junction", {"L": s[0], "R": s[1]}
        return "fork", {"L": s[0], "R": s[1]}
    if len(s) == 3:
        if abs(s[1][1]) <= th["straight"] and s[0][1] < -across and s[2][1] > across:
            return "crossroads", {"L": s[0], "S": s[1], "R": s[2]}
        return "fan", {"L": s[0], "M": s[1], "R": s[2]}
    raise ValueError("mehr als vier Wege je Kreuzung werden nicht unterstützt")


def exits_for(junction, arrival):
    ways = {w["id"]: w for w in junction["ways"]}
    heading = (ways[arrival]["angle"] + 180) % 360
    return heading, [(w, normalize_angle(w["angle"] - heading)) for w in junction["ways"] if w["id"] != arrival]


# ---------------------------------------------------------------- Kontext

def make_context(texts, rng, preset=None, junction=None):
    preset = preset or {}
    dims = texts.config["dimensions"]
    ctx = {}
    ctx["biome"] = preset.get("biome") or (junction or {}).get("biome") or rng.choice(dims["biome"])
    info = texts.config["biomes"][ctx["biome"]]
    ctx["biome_group"], ctx["climate"] = info["group"], info["climate"]
    ctx["fringe"] = preset.get("fringe") or (junction or {}).get("fringe") or "none"
    ctx["season"] = preset.get("season") or rng.choice(dims["season"])
    ctx["time_of_day"] = preset.get("time_of_day") or rng.choice(dims["time_of_day"])
    ctx["weather"] = preset.get("weather") or weighted(rng, texts.config["weather_tables"][ctx["climate"]][ctx["season"]])
    ctx["wind"] = preset.get("wind") or weighted(rng, texts.config["wind_tables"][ctx["climate"]])
    ctx["temperature"] = preset.get("temperature") or pick_temperature(texts, rng, ctx)
    if preset.get("snow_cover"):
        ctx["snow_cover"] = preset["snow_cover"]
    elif ctx["temperature"] in ("scorching", "hot", "mild"):
        ctx["snow_cover"] = "no"
    else:  # grobe Annahme fürs Testen; in Godot führt der Wettergenerator Buch
        ctx["snow_cover"] = "yes" if ctx["weather"] == "snow" or (ctx["temperature"] in ("cold", "freezing") and rng.random() < 0.6) else "no"
    ctx["companion"] = list(preset.get("companion") or [])
    return ctx


def pick_temperature(texts, rng, ctx):
    """Temperatur passend zu Klima, Jahreszeit und Wetter; nachts kühler (in der Wüste deutlich)."""
    cfg = texts.config
    order = cfg["dimensions"]["temperature"]  # von heiß nach kalt
    allowed = cfg["temperature_by_weather"].get(ctx["weather"], order)
    table = {t: w for t, w in cfg["temperature_tables"][ctx["climate"]][ctx["season"]].items() if t in allowed and w > 0}
    if table:
        t = weighted(rng, table)
    else:  # nächstliegende erlaubte Stufe zur wahrscheinlichsten der Tabelle
        base = max(cfg["temperature_tables"][ctx["climate"]][ctx["season"]].items(), key=lambda x: x[1])[0]
        t = min(allowed, key=lambda a: abs(order.index(a) - order.index(base)))
    if ctx["time_of_day"] == "night":
        i = min(len(order) - 1, order.index(t) + cfg["night_cooling"].get(ctx["climate"], 1))
        t = min(allowed, key=lambda a: abs(order.index(a) - i))
    return t


def random_junction(texts, rng, ctx):
    """Plausible Kreuzung für das Biom des Kontexts (nur zum Testen)."""
    biome = ctx["biome"]
    types = [t for t, v in texts.way_types.items() if biome in v.get("biomes", [])] or list(texts.way_types)
    dests = [d for d, v in texts.destinations.items() if biome in v.get("biomes", [])]
    n = rng.choices([1, 2, 3], [0.15, 0.6, 0.25])[0]
    angles = []
    while len(angles) < n:
        a = rng.randrange(-150, 151, 5)
        if all(abs(a - x) >= 40 for x in angles):
            angles.append(a)
    incoming = rng.choice(types)
    ways = [{"id": "w1", "angle": 180, "way_type": incoming, "destination": None}]
    for i, a in enumerate(angles, 2):
        ways.append({"id": f"w{i}", "angle": a % 360,
                     "way_type": incoming if rng.random() < 0.4 else rng.choice(types),
                     "destination": rng.choice(dests) if dests and rng.random() < 0.75 else None})
    scen = [s for s, v in texts.scenery.items() if biome in v.get("biomes", [])]
    j = {"id": f"zufall{rng.randrange(10**6)}", "name": "Zufallskreuzung", "biome": biome, "fringe": ctx["fringe"], "ways": ways,
         "scenery": rng.sample(scen, min(len(scen), rng.choice([1, 1, 2]))), "static_text": "", "sign": None, "fixed_text": {}}
    if rng.random() < 0.4 and texts.sign_looks:
        places = texts.config["example_place_names"].get(ctx["climate"], ["Irgendwo"])
        arms = []
        for w in rng.sample(ways[1:], rng.randint(1, len(ways) - 1)):
            leg = rng.choices(["legible", "fragment", "illegible", "foreign"], [6, 1, 1, 1])[0]
            place = rng.choice(places)
            arms.append({"way": w["id"], "legibility": leg, "text": place if leg == "legible" else place[:3] + "…",
                         "language": "fremden Lettern", "translation": ""})
        look = rng.choice(sorted(texts.sign_looks))
        j["sign"] = {"look": look, "material": texts.sign_looks[look]["material"], "condition": "weathered", "arms": arms}
    return j, "w1"


# ---------------------------------------------------------------- Erzeugen

class Generator:
    def __init__(self, texts, rng, picker, directions="relative", light=False, show_translation=False, names=None):
        self.t = texts
        self.rng = rng
        self.p = picker
        self.directions = directions  # relative | absolute | mixed
        self.light = light
        self.show_translation = show_translation
        self.names = names or {}
        self.th = texts.config["directions"]["thresholds"]
        self.mode = "relative"

    def dir_phrase(self, way, d, is_arrival=False):
        r = self.t.config["directions"]
        if self.mode == "absolute":
            return self.rng.choice(r["absolute"][absolute_class(way["angle"])])
        return self.rng.choice(r["relative"]["back" if is_arrival else relative_class(d, self.th)])

    def way_values(self, key, way, d, ctx, avoid, is_arrival=False):
        wt = self.t.way_types[way["way_type"]]
        var = self.p.pick(wt["variants"], ctx, avoid) or wt["variants"][0]
        avoid.add(var["id"])
        # short/pron beziehen sich auf den Namen der Wegart, rel auf die gewählte Variante
        der, den, dem, pron = ARTICLES[wt["gender"]]
        rel = ARTICLES[var.get("gender", wt["gender"])][0]
        dest = ""
        if way.get("destination") and not is_arrival:
            z = self.p.pick(self.t.destinations[way["destination"]]["variants"], ctx, avoid)
            if z:
                dest = z["text"]
                avoid.add(z["id"])
        fields = {
            "indef": var["indef"], "def": var["def"], "acc": var["acc"], "dat": var["dat"],
            "short": f"{der} {wt['name']}", "short_acc": f"{den} {wt['name']}", "short_dat": f"{dem} {wt['name']}",
            "pron": pron, "rel": rel, "dir": self.dir_phrase(way, d, is_arrival), "dest": dest,
        }
        return {f"{key}.{f}": v for f, v in fields.items()}

    def companion_values(self, frag, ctx):
        present = ctx.get("companion") or []
        wanted = frag["when"].get("companion")
        pool = [c for c in present if not wanted or c in wanted] or present
        vals = {f"companion:{c}": n for c, n in self.names.items()}
        if pool:
            c = self.rng.choice(pool)
            vals["companion"] = self.names.get(c, c)
        return vals

    def generate(self, junction, arrival, ctx):
        heading, exits = exits_for(junction, arrival)
        ways = {w["id"]: w for w in junction["ways"]}
        topology, assign = classify(exits, self.th)
        if self.directions == "mixed":
            self.mode = "absolute" if self.rng.random() < self.t.plan["absolute_direction_chance"] else "relative"
        else:
            self.mode = self.directions

        values, avoid = {}, set()
        values.update(self.way_values("I", ways[arrival], 180.0, ctx, avoid, is_arrival=True))
        for key, (way, d) in assign.items():
            values.update(self.way_values(key, way, d, ctx, avoid))
        by_id = {}  # für feste Haupttexte: Platzhalter je Weg-ID
        for key, (way, d) in assign.items():
            by_id.update({f"{way['id']}.{f}": values[f"{key}.{f}"] for f in WAY_FIELDS})
        by_id.update({f"{arrival}.{f}": values[f"I.{f}"] for f in WAY_FIELDS})

        main = []
        jid = junction["id"]
        # 1. Stimmung: zufällige Pools wechseln bei jedem Besuch, @scenery und @static sind fest
        covered, count = set(), 0
        for slot in self.t.plan["atmosphere"]:
            pool = slot["pool"]
            if pool == "@scenery":
                for sid in junction.get("scenery") or []:
                    e = self.t.scenery.get(sid)
                    v = e and pick_fixed(e["variants"], ctx, f"{jid}|{sid}")
                    if v:
                        text = render(v["text"], {}, random.Random(stable_hash(f"{jid}|{v['id']}")))
                        main.append(self._out(text, v["id"], "scenery"))
                        covered |= set(v.get("covers", []))
                continue
            if pool == "@static":
                if junction.get("static_text"):
                    main.append(self._out(junction["static_text"], "static_text", "static"))
                continue
            if count >= self.t.plan["max_atmosphere"] or self.rng.random() > slot["chance"]:
                continue
            cand = [f for f in self.t.pools.get(pool, []) if not set(f.get("covers", [])) & covered]
            f = self.p.pick(cand, ctx)
            if f:
                main.append(self._out(render(f["text"], {}, self.rng), f["id"], pool))
                covered |= set(f.get("covers", []))
                count += 1

        # 2. Haupttext: fester Text der Kreuzung oder generierter Rahmen
        fixed = (junction.get("fixed_text") or {}).get(arrival)
        if fixed:
            main.append(self._out(render(fixed, {**values, **by_id}, self.rng), f"fixed_text.{arrival}", "fixed"))
        else:
            f = self.p.pick(self.t.pools.get("frame", []), dict(ctx, topology=topology))
            if f is None:
                raise RuntimeError(f"kein Rahmen-Baustein für Topologie '{topology}'")
            main.append(self._out(render(f["text"], values, self.rng), f["id"], "frame"))

        # 3. Zustand eines Weges, 4. Bemerkung eines Gefährten (beides Haupttext)
        for pool, chance in (("way_state", self.t.plan["way_state_chance"]), ("companion_remark", self.t.plan["companion_chance"])):
            if pool == "companion_remark" and not ctx.get("companion"):
                continue
            if self.rng.random() >= chance:
                continue
            key = self.rng.choice(sorted(assign))
            way = assign[key][0]
            wt = self.t.way_types[way["way_type"]]
            f = self.p.pick(self.t.pools.get(pool, []), dict(ctx, way_class=wt["class"], way_type=way["way_type"], topology=topology))
            if f:
                wvals = {f"W.{x}": values[f"{key}.{x}"] for x in WAY_FIELDS}
                wvals.update(self.companion_values(f, ctx))
                main.append(self._out(render(f["text"], wvals, self.rng), f["id"], pool))

        paragraphs = [main]
        if junction.get("sign"):
            paragraphs.append(self.sign(junction["sign"], ways, heading, arrival, ctx, jid))

        readable = self.readable_arms(junction.get("sign"), ctx)
        options = []
        for key, (way, d) in sorted(assign.items(), key=lambda x: x[1][1]):
            label = f"{values[key + '.acc']} {values[key + '.dir']}"
            if way["id"] in readable:
                label += f" – Schild: „{readable[way['id']]}“"
            options.append({"way": way["id"], "label": smooth(label)})
        return {"topology": topology, "mode": self.mode, "paragraphs": paragraphs, "options": options}

    @staticmethod
    def _out(text, kennung, pool):
        return {"text": smooth(text), "id": kennung, "pool": pool}

    def sign_readable_now(self, ctx):
        return ctx["time_of_day"] != "night" or self.light

    def readable_arms(self, sign, ctx):
        if not sign or not self.sign_readable_now(ctx):
            return {}
        return {a["way"]: a["text"] for a in sign["arms"] if a["legibility"] == "legible"}

    def sign(self, sign, ways, heading, arrival, ctx, jid):
        """Aussehen, Nachttext und Formulierung der Arme sind fest; nur das Wetter auf dem Schild wechselt."""
        arms = sign["arms"]
        look = self.t.sign_looks.get(sign.get("look"))
        material = (look or {}).get("material") or sign.get("material", "wood")
        sctx = dict(ctx, material=material, condition=sign.get("condition", "weathered"),
                    arms="one" if len(arms) == 1 else "many")
        fixed_rng = lambda k: random.Random(stable_hash(f"{jid}|{k}"))
        out = []
        if not self.sign_readable_now(ctx):
            f = pick_fixed(self.t.pools.get("sign_night", []), sctx, f"{jid}|night")
            return [self._out(f["text"], f["id"], "sign_night")] if f else []
        if look:
            v = pick_fixed(look["variants"], sctx, f"{jid}|look")
            if v:
                out.append(self._out(render(v["text"], {"count": NUMBER_WORDS.get(len(arms), str(len(arms)))}, fixed_rng(v["id"])), v["id"], "sign_look"))
        if self.rng.random() < self.t.plan["sign_weather_chance"]:
            f = self.p.pick(self.t.pools.get("sign_weather", []), sctx)
            if f:
                out.append(self._out(f["text"], f["id"], "sign_weather"))
        for arm in arms:
            way = ways[arm["way"]]
            d = normalize_angle(way["angle"] - heading)
            f = pick_fixed(self.t.pools.get("sign_arm", []), dict(sctx, legibility=arm["legibility"]), f"{jid}|arm|{arm['way']}")
            if not f:
                continue
            text = render(f["text"], {"arm.dir": self.dir_phrase(way, d, arm["way"] == arrival),
                                      "text": arm.get("text", ""), "language": arm.get("language", "")}, fixed_rng(arm["way"]))
            if self.show_translation and arm.get("translation"):
                text += f" [Übersetzung nach gelungener Probe: „{arm['translation']}“]"
            out.append(self._out(text, f["id"], "sign_arm"))
        return out


def preview(texts_data, junction=None, arrival=None, preset=None, directions="relative", light=False,
            show_translation=False, seed=None, count=1, approved_only=False, names=None):
    """Einstieg für den Editor: erzeugt count Texte aus (ggf. ungespeicherten) Daten."""
    texts = Texts(texts_data)
    rng = random.Random(seed)
    plan = texts.plan
    picker = Picker(rng, plan["memory"], plan["specificity_bonus"], approved_only)
    gen = Generator(texts, rng, picker, directions, light, show_translation, names if names is not None else companion_names())
    results = []
    for _ in range(count):
        if junction:
            ctx = make_context(texts, rng, preset, junction)
            j, arr = junction, arrival or rng.choice([w["id"] for w in junction["ways"]])
        else:
            ctx = make_context(texts, rng, preset)
            j, arr = random_junction(texts, rng, ctx)
        res = gen.generate(j, arr, ctx)
        res.update({"context": ctx, "junction": j["id"], "junction_name": j["name"], "arrival": arr})
        results.append(res)
    return results


# ---------------------------------------------------------------- Prüfen

def check(texts, junctions=None):
    """Liefert (Fehler, Warnungen) als Textlisten."""
    errors, warnings = [], []
    dims = texts.dims
    ph_cfg = texts.config.get("placeholders", {})
    ids = Counter()

    def check_conds(f, where):
        for kind in ("when", "unless"):
            for dim, vals in f[kind].items():
                if dim not in dims:
                    errors.append(f"{where}: unbekannte Dimension '{dim}'")
                    continue
                for v in vals:
                    if v not in dims[dim]:
                        errors.append(f"{where}: unbekannter Wert '{v}' für '{dim}'")

    def check_text(text, where, allowed):
        if text.count("[") != text.count("]") or text.count("{") != text.count("}"):
            errors.append(f"{where}: Klammern nicht ausgeglichen")
        for name in PLACEHOLDER.findall(text):
            if name.startswith("companion:"):
                continue
            if not allowed(name):
                errors.append(f"{where}: Platzhalter {{{name}}} hier nicht erlaubt")
        if not text.rstrip().endswith((".", "!", "?", "“", ":")):
            warnings.append(f"{where}: Text endet nicht mit Satzzeichen")

    def way_ph(keys, extra=()):
        def ok(name):
            if name in extra:
                return True
            parts = name.split(".")
            return len(parts) == 2 and parts[0] in keys and parts[1] in WAY_FIELDS
        return ok

    for pool, lst in texts.pools.items():
        if pool not in texts.config["pools"]:
            warnings.append(f"Pool '{pool}' ist nicht konfiguriert")
        for f in lst:
            where = f"{pool}/{f.get('id', '?')}"
            if "id" not in f or "text" not in f:
                errors.append(f"{where}: 'id' oder 'text' fehlt")
                continue
            ids[f["id"]] += 1
            check_conds(f, where)
            if pool == "frame":
                tops = f["when"].get("topology")
                if not tops:
                    errors.append(f"{where}: Rahmen braucht die Bedingung 'topology'")
                    continue
                keys = set.intersection(*(TOPOLOGY_KEYS[t] for t in tops if t in TOPOLOGY_KEYS))
                check_text(f["text"], where, way_ph(keys))
            else:
                allowed = ph_cfg.get(pool, [])
                extra = [a for a in allowed if not a.endswith(".*")]
                check_text(f["text"], where, way_ph({"W"} if "W.*" in allowed else set(), extra))

    for tid, t in texts.way_types.items():
        if t.get("gender") not in ARTICLES:
            errors.append(f"way_type/{tid}: gender muss m, f oder n sein")
        if t.get("class") not in dims["way_class"]:
            errors.append(f"way_type/{tid}: unbekannte class '{t.get('class')}'")
        for v in t["variants"]:
            for form in ("indef", "def", "acc", "dat"):
                if not v.get(form):
                    errors.append(f"{v['id']}: Form '{form}' fehlt")
            if "," in v.get("indef", ""):
                warnings.append(f"{v['id']}: Komma in der Wegform bricht den Satzbau")
            check_conds(v, v["id"])
    for did, d in texts.destinations.items():
        for v in d["variants"]:
            check_conds(v, v["id"])
            if "," in v["text"]:
                warnings.append(f"{v['id']}: Ziel-Phrasen dürfen keine Kommas/Nebensätze enthalten")

    for lib, name in ((texts.scenery, "scenery"), (texts.sign_looks, "sign_look")):
        for eid, e in lib.items():
            if not e["variants"]:
                errors.append(f"{name}/{eid}: keine Varianten")
            if not any(not v["when"] for v in e["variants"]):
                warnings.append(f"{name}/{eid}: keine Variante ohne Bedingung – bei unpassendem Kontext fehlt der Satz")
            if name == "scenery" and not any("night" in v["when"].get("time_of_day", []) for v in e["variants"]):
                warnings.append(f"{name}/{eid}: keine Nacht-Variante")
            for v in e["variants"]:
                ids[v["id"]] += 1
                check_conds(v, v["id"])
                check_text(v["text"], v["id"], lambda n: name == "sign_look" and n == "count")

    th = texts.config["directions"]["thresholds"]
    for j in (junctions or {}).values():
        where = f"kreuzung/{j['id']}"
        way_ids = {w["id"] for w in j["ways"]}
        for sid in j.get("scenery") or []:
            if sid not in texts.scenery:
                errors.append(f"{where}: unbekanntes Landschaftselement '{sid}'")
        if j.get("sign") and j["sign"].get("look") not in texts.sign_looks:
            errors.append(f"{where}: Schild ohne gültiges Aussehen ('{j['sign'].get('look')}')")
        if "{" in (j.get("static_text") or ""):
            warnings.append(f"{where}: der feste Text „immer“ enthält Platzhalter – er wird wörtlich ausgegeben")
        if not 2 <= len(j["ways"]) <= 4:
            errors.append(f"{where}: 2 bis 4 Wege erwartet, {len(j['ways'])} vorhanden")
        if j.get("biome") not in dims["biome"]:
            errors.append(f"{where}: unbekanntes Biom '{j.get('biome')}'")
        for w in j["ways"]:
            if w["way_type"] not in texts.way_types:
                errors.append(f"{where}: unbekannte Wegart '{w['way_type']}'")
            if w.get("destination") and w["destination"] not in texts.destinations:
                errors.append(f"{where}: unbekanntes Ziel '{w['destination']}'")
        if 2 <= len(j["ways"]) <= 4:
            for arr in way_ids:
                try:
                    classify(exits_for(j, arr)[1], th)
                except ValueError as ex:
                    errors.append(f"{where}: {ex}")
        for arr, txt in (j.get("fixed_text") or {}).items():
            if arr not in way_ids:
                errors.append(f"{where}: fester Text für unbekannten Ankunftsweg '{arr}'")
            if txt:
                check_text(txt, f"{where}/fester Text ({arr})", way_ph(way_ids | {"I"}))
        for arm in (j.get("sign") or {}).get("arms", []):
            if arm["way"] not in way_ids:
                errors.append(f"{where}: Schildarm zeigt auf unbekannten Weg '{arm['way']}'")
            if arm["legibility"] in ("legible", "fragment", "symbol") and not arm.get("text"):
                errors.append(f"{where}: Schildarm '{arm['way']}' braucht einen Text")
            if arm["legibility"] == "foreign" and not arm.get("language"):
                errors.append(f"{where}: fremdsprachiger Schildarm braucht 'language'")

    for kennung, n in ids.items():
        if n > 1:
            errors.append(f"ID '{kennung}' kommt {n}-mal vor")
    return errors, warnings


# ---------------------------------------------------------------- CLI

def load_default(args):
    texts = Texts.load(args.texte)
    junctions = load_junctions(sorted(DATA.glob("*.jnc")))
    return texts, junctions


def print_result(res, debug):
    c = res["context"]
    comp = f" · Gefährten: {', '.join(c['companion'])}" if c["companion"] else ""
    print(f"── {res['junction_name']} ({res['junction']}, Ankunft über {res['arrival']}) ── "
          f"{c['biome']} · {c['fringe']} · {c['season']} · {c['time_of_day']} · {c['weather']} · {c['temperature']} · Wind {c['wind']} · Schnee {c['snow_cover']}{comp}")
    if debug:
        print(f"   [Topologie: {res['topology']}, Richtungen: {res['mode']}]")
    for par in res["paragraphs"]:
        if not par:
            continue
        if debug:
            print()
            for s in par:
                print(f"  {s['text']}\n      ↳ {s['id']}")
        else:
            print("\n" + " ".join(s["text"] for s in par))
    print("\nWohin?")
    for o in res["options"]:
        print(f"  → {o['label']}")
    print()


def cmd_text(args, n=1):
    _, junctions = load_default(args)
    preset = {k: getattr(args, k) for k in ("biome", "season", "time_of_day", "weather", "temperature", "wind", "fringe", "snow_cover") if getattr(args, k)}
    if args.companion:
        preset["companion"] = args.companion.split(",")
    junction = None
    if args.kreuzung:
        if args.kreuzung not in junctions:
            sys.exit(f"Kreuzung '{args.kreuzung}' unbekannt. Vorhanden: {', '.join(junctions)}")
        junction = junctions[args.kreuzung]
    with open(args.texte, encoding="utf-8") as f:
        data = json.load(f)
    for res in preview(data, junction, args.von, preset, args.richtungen, args.licht, args.alles_lesen, args.seed, n, args.nur_geprueft):
        print_result(res, args.debug)


def cmd_check(args):
    texts, junctions = load_default(args)
    errors, warnings = check(texts, junctions)
    for w in warnings:
        print(f"Warnung: {w}")
    for e in errors:
        print(f"FEHLER:  {e}")
    print(f"\n{len(errors)} Fehler, {len(warnings)} Warnungen.")
    return 1 if errors else 0


def derived(texts, combo):
    c = dict(combo)
    if "biome" in c:
        info = texts.config["biomes"][c["biome"]]
        c.setdefault("biome_group", info["group"])
        c.setdefault("climate", info["climate"])
    return c


def partial_match(f, c):
    for dim, v in c.items():
        if dim in f["when"] and v not in f["when"][dim]:
            return False
        if dim in f["unless"] and v in f["unless"][dim]:
            return False
    return True


def cmd_coverage(args):
    texts, _ = load_default(args)
    pools = [args.pool] if args.pool else list(texts.config["pools"])
    total = 0
    for pool in pools:
        cfg = texts.config["pools"].get(pool)
        if not cfg:
            sys.exit(f"Pool '{pool}' unbekannt.")
        lst = texts.pools.get(pool, [])
        print(f"=== {pool} – {cfg['name']} (Minimum {cfg['min']} allgemeine Bausteine je Kombination)")
        for spec in cfg["coverage"]:
            dims = list(spec)
            lists = [texts.dims[d] if spec[d] == "*" else spec[d] for d in dims]
            gaps = 0
            for vals in product(*lists):
                combo = dict(zip(dims, vals))
                if any(all(combo.get(k) == v for k, v in a.items()) for a in cfg.get("exceptions", [])):
                    continue
                c = derived(texts, combo)
                general = special = 0
                for f in lst:
                    if not partial_match(f, c):
                        continue
                    if set(f["when"]) <= set(c):
                        general += 1
                    else:
                        special += 1
                missing = max(0, cfg["min"] - general)
                if missing or args.alle:
                    line = ", ".join(f"{k}={v}" for k, v in combo.items())
                    extra = f" (+{special} spezielle)" if special else ""
                    print(f"  {line:45s} {general}/{cfg['min']}{extra:18s} {'fehlen ' + str(missing) if missing else 'ok'}")
                gaps += missing
            total += gaps
            print(f"  → {gaps} Bausteine fehlen bis zum Minimum\n")
    if len(pools) > 1:
        print(f"Insgesamt fehlen {total} Bausteine bis zu den Minima.")


def cmd_stats(args):
    texts, junctions = load_default(args)
    total = 0
    print(f"{'Pool':20s} {'gesamt':>7s} {'geprüft':>8s} {'Ziel':>6s}")
    for pool, cfg in texts.config["pools"].items():
        lst = texts.pools.get(pool, [])
        total += len(lst)
        print(f"{pool:20s} {len(lst):7d} {sum(f['status'] == 'approved' for f in lst):8d} {cfg['target']:6d}")
    other = texts.config["targets_other"]
    nw = sum(len(t["variants"]) for t in texts.way_types.values())
    nd = sum(len(d["variants"]) for d in texts.destinations.values())
    ns = sum(len(e["variants"]) for e in texts.scenery.values())
    nl = sum(len(e["variants"]) for e in texts.sign_looks.values())
    total += nw + nd + ns + nl
    print(f"{'Landschaft (Var.)':20s} {ns:7d} {'':8s} {other['scenery_variants']:6d}   ({len(texts.scenery)} Elemente)")
    print(f"{'Schilder (Var.)':20s} {nl:7d} {'':8s} {other['sign_look_variants']:6d}   ({len(texts.sign_looks)} Aussehen)")
    print(f"{'Wegarten (Var.)':20s} {nw:7d} {'':8s} {other['way_type_variants']:6d}")
    print(f"{'Ziele (Var.)':20s} {nd:7d} {'':8s} {other['destination_variants']:6d}")
    print(f"\nKreuzungen: {len(junctions)} · Summe Textbausteine: {total} von {texts.config['total_target']} "
          f"({100 * total / texts.config['total_target']:.0f} %)")


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--texte", default=str(DATA / "junction_texts.jtx"), help="Textdatei (.jtx)")
    sub = p.add_subparsers(dest="befehl", required=True)

    def ctx_options(sp):
        sp.add_argument("--kreuzung", help="Kreuzungs-ID (sonst Zufallskreuzung)")
        sp.add_argument("--von", help="Weg-ID, über die ihr ankommt")
        for dim in ("biome", "season", "time_of_day", "weather", "temperature", "wind", "fringe"):
            sp.add_argument(f"--{dim}")
        sp.add_argument("--snow-cover", dest="snow_cover", choices=["yes", "no"])
        sp.add_argument("--companion", help="anwesende Gefährten, mit Komma getrennt (z. B. tracker,healer)")
        sp.add_argument("--richtungen", choices=["relative", "absolute", "mixed"], default="relative")
        sp.add_argument("--seed", type=int)
        sp.add_argument("--licht", action="store_true", help="Fackel/Laterne (Schilder nachts lesbar)")
        sp.add_argument("--alles-lesen", action="store_true", help="Übersetzungen fremder Schilder zeigen")
        sp.add_argument("--nur-geprueft", action="store_true", help="nur kuratierte Bausteine")
        sp.add_argument("--debug", action="store_true", help="Baustein-IDs anzeigen")

    sp = sub.add_parser("text")
    ctx_options(sp)
    sp.set_defaults(f=lambda a: cmd_text(a, 1))
    sp = sub.add_parser("stichprobe")
    ctx_options(sp)
    sp.add_argument("-n", type=int, default=5)
    sp.set_defaults(f=lambda a: cmd_text(a, a.n))
    sp = sub.add_parser("pruefen")
    sp.set_defaults(f=cmd_check)
    sp = sub.add_parser("abdeckung")
    sp.add_argument("--pool")
    sp.add_argument("--alle", action="store_true")
    sp.set_defaults(f=cmd_coverage)
    sp = sub.add_parser("statistik")
    sp.set_defaults(f=cmd_stats)

    args = p.parse_args()
    sys.exit(args.f(args) or 0)


if __name__ == "__main__":
    main()
