"""Bausteine, um die Original-Ereignisse von Sternenschweif als Editor-Graphen
(.devt, Format nlt.events) zu beschreiben.

Texte stehen nie im Wortlaut in der Datei, sondern als Verweis auf die
Original-LTX (text_ref), Kürzel wie in der Doku: E3, A117, BLA38 … (Arbeitsregel 2).

Beispiel:
    d = Datei('reise_abschnitte', 'static', kuerzel=REISE)
    e = d.ereignis('A3', 'Wirselkraut am Wegesrand', block='SECTION.LTX', wo='Abschnitt 3 …')
    p = e.probe('skill', 29, mod_expr='sect8_3*3+5')
    e.start() >> p
    p.success >> e.text('A3', args=[p.held, ...]) >> ...
"""

import json
import sys
from pathlib import Path

import merker_namen

WURZEL = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(WURZEL / "tools"))
import referenz_godot  # noqa: E402
ZIEL = WURZEL / "godot" / "data" / "dsa" / "events"

# Ereignisse, die seit 30.10.2026 Feldobjekte der Kartenszenen sind (Treppen, Ausgänge, Behälter, Fallen, Teleporter,
# Hebel; tools/feldobjekte_godot.py, Nutzerentscheidung): der Erzeuger lässt sie weg.
_BEHAELTER = None


def _behaelter():
    """Vorräte, die als Behälter in den Kartenszenen liegen (tools/feldobjekte_godot.py)"""
    global _BEHAELTER
    if _BEHAELTER is None:
        import feldobjekte_godot
        _BEHAELTER = {b["stock"] for b in feldobjekte_godot.BEHAELTER}
    return _BEHAELTER


ALS_FELDOBJEKT = frozenset([
    "binge2.B2-1", "binge2.B2-2", "binge3.B3-1-0-14", "binge3.B3-1-12-12",
    "binge4.B4-1-0-18", "binge4.B4-1-12-12", "binge5.B5-1-0-18", "binge6.B6-1",
    "binge7.B7-2-Ausgang", "blut1.BZ1-1-1-1", "blut1.BZ1-1-9-18", "blut2.BZ2-8-20-1",
    "blut2.BZ2-8-27-6", "blut2.BZ2-8-28-16", "blut2.BZ2-8-28-18", "blut3.BZ3-1-22-14",
    "blut3.BZ3-1-26-2", "final1.FN1-3-23-17", "final1.FN1-3-30-10", "final2.FN2-1-30-11",
    "final3.FN3-9-19-27", "suempfe.SU-1-0-16", "suempfe.SU-1-0-6", "suempfe.SU-1-24-31",
    "suempfe.SU-1-3-31", "suempfe.SU-1-35-0", "suempfe.SU-1-41-31", "suempfe.SU-1-47-6",
    "blut2.BZ2-6-10-18", "blut2.BZ2-6-27-2", "blut3.BZ3-3", "phextempel.PT4",
    "phextempel.PT8", "final3.FN3-6-Wirbel", "binge3.B3-3",
])
GESPRAECHE = WURZEL / "godot" / "data" / "dsa" / "dialogs"

# Textkürzel -> LTX-Datei (tools/daten/*.json, _meta.textkuerzel)
REISE = {"E": None, "A": "ALL_SECT.LTX", "F": "FEATURE.LTX", "GL": "GLOBLTXT.LTX", "SEQ": "SEQUENCE.LTX"}
ORTE = {"T": None, "K": "KVIRASIM.LTX", "AD": "ADEPT.LTX", "G": "GASHOK.LTX", "S": "STREET.LTX", "N": "NAKED.LTX",
        "GL": "GLOBLTXT.LTX", "I": "INN.LTX", "SEQ": "SEQUENCE.LTX", "H": "GETOFF.LTX", "TJ": "TJOLMAR.LTX",
        "TH": "TIEFHUS.LTX", "LW": "LOWANGEN.LTX", "XD": "XDS.LTX", "TV": "TAVERN.LTX", "FK": "FINSTER.LTX"}
DUNGEON = {"FN": "FINAL.LTX", "BLA": "BLUT1.LTX", "BLB": "BLUT2.LTX", "BLC": "BLUT3.LTX", "NA": "NATURE.LTX",
           "BA": "BINGE.LTX", "BB": "BINGE2.LTX", "BC": "BINGE3.LTX", "BD": "BINGE4.LTX", "BE": "BINGE5.LTX",
           "BF": "BINGE6.LTX", "BG": "BINGE7.LTX", "PT": "PHEXTEMP.LTX", "CH": "CHEST.LTX", "DO": "DOOR.LTX",
           "SP": "SPOIL.LTX", "SPL": "SPELLS.LTX", "GL": "GLOBLTXT.LTX", "OU": "OUTRO.LTX"}

_SPOIL = None

PORTS_OUT = {"start", "text", "receive_item", "set_flag", "counter", "effect", "shop", "party", "diary", "dialog",
             "travel_to", "turn_back", "map_change", "media", "comment", "enter_building"}


# Gebäudetyp in SUBLOCS.DAT -> Ordner der Gebäude-Ressourcen (tools/referenz_godot.py)
GEBAEUDEARTEN = {1: "temple", 2: "tavern", 3: "inn", 4: "shop", 5: "smith", 6: "healer", 12: "brothel"}
_SUBLOCS = []
_GEBAEUDENAMEN = {}


def haus_pfad(subloc):
    """Gebäude-Ressource zum SUBLOCS-Eintrag (Dateiname wie tools/referenz_godot.py ihn schreibt). Ein Gebäudecode
    0x80 + n eines Orts ist SUBLOCS[Basis des Orts + n − 1] (ORTE_UND_EREIGNISSE.md 2)."""
    if not _SUBLOCS:
        _SUBLOCS.extend(json.load(open(WURZEL / "tools" / "daten" / "sublocs.json", encoding="utf-8"))["eintraege"])
        _GEBAEUDENAMEN.update(referenz_godot.gebaeude_namen())
    eintrag = _SUBLOCS[subloc]
    art = GEBAEUDEARTEN[eintrag["gebaeudetyp_id"]]
    nummer = eintrag["subdatei_index"]
    return "res://assets/nlt/data/buildings/%s/%s" % (art, referenz_godot.dateiname(nummer, _GEBAEUDENAMEN.get((art, nummer))))


def flag(name):
    """Merker bzw. Zähler beim Namen (merker_namen.MERKER, Abschnittsbyte sect8_n, Hilfszähler tmp_* oder ein Merker,
    den nur der Port kennt)"""
    if not isinstance(name, str):
        raise TypeError(f"Merker {name!r}: bitte mit Namen")
    return name


class Knoten:
    def __init__(self, ev, nid, daten):
        self.ev, self.id, self.d = ev, nid, daten

    # Verbinden: k >> ziel (Ausgang 'out'), k.port('x') >> ziel bzw. k.success >> ziel
    def __rshift__(self, ziel):
        return self.port("out") >> ziel

    def port(self, name):
        return Ausgang(self, name)

    def __getattr__(self, name):
        if name.startswith("_") or name in ("ev", "id", "d"):
            raise AttributeError(name)
        return Ausgang(self, name)

    @property
    def held(self):
        return "{hero:%s}" % self.id

    @property
    def helden(self):
        return "{heroes:%s}" % self.id

    @property
    def item(self):
        return "{item:%s}" % self.id

    @property
    def anzahl(self):
        return "{count:%s}" % self.id


class Ausgang:
    def __init__(self, k, name):
        self.k, self.name = k, name

    def __rshift__(self, ziel):
        if isinstance(ziel, Ausgang):
            raise TypeError("Ziel muss ein Knoten sein")
        if ziel is None:
            return None
        nxt = self.k.d.setdefault("next", {})
        if self.name in nxt and nxt[self.name] != ziel.id:
            raise ValueError(f"{self.k.ev.id}/{self.k.id}: Ausgang {self.name} schon verbunden")
        nxt[self.name] = ziel.id
        return ziel


class C:
    """Bedingungen."""
    @staticmethod
    def flag(name, gesetzt=True):
        return {"kind": "flag", "flag": flag(name), "value": gesetzt}

    @staticmethod
    def zaehler(name, op, wert):
        return {"kind": "counter", "counter": flag(name), "op": op, "value": wert}

    @staticmethod
    def phase(*werte):
        return {"kind": "travel_phase", "values": list(werte)}

    @staticmethod
    def von(*kreuzungen):
        return {"kind": "travel_from", "values": [str(k) for k in kreuzungen]}

    @staticmethod
    def wert(stat_id, wer, op, wert, art="value"):
        """wer: best|worst|any|all|average|sum oder ein Knoten (Held aus diesem Knoten)."""
        if isinstance(wer, Knoten):
            return {"kind": "stat", "stat": {"kind": art, "id": stat_id}, "who": "ref", "ref": wer.id, "op": op, "value": wert}
        return {"kind": "stat", "stat": {"kind": art, "id": stat_id}, "who": wer, "op": op, "value": wert}

    @staticmethod
    def geld(op, wert):
        return {"kind": "money", "op": op, "value": wert}

    @staticmethod
    def helden(op, wert):
        return {"kind": "party_size", "op": op, "value": wert}

    @staticmethod
    def item(item_id, anzahl=1, vorhanden=True, held=None, alle=None, wirkt=False):
        """wirkt = nur, wenn er gerade wirkt (A116: Schmuck angelegt); held = Knoten, der einen Helden liefert (nur dessen Gepäck); alle = Liste von IDs, die alle da sein müssen."""
        terms = [{"item": i, "count": 1} for i in alle] if alle else [{"item": item_id, "count": anzahl}]
        if wirkt:
            for t in terms:
                t["where"] = "effect"
        c = {"kind": "item", "query": {"op": "all" if alle else "any", "terms": terms}, "value": vorhanden}
        if held is not None:
            c["ref"] = held.id
        return c

    @staticmethod
    def item_art(typ=None, untertyp=None, gruppe=None, magisch=None, anzahl=1, vorhanden=True, held=None):
        """Gegenstand nach Eigenschaft: Typ (mit Untertyp) bzw. Gruppe des Editors, magisch (True/False); nur magisch =
        irgendein (nicht) magischer Gegenstand."""
        term = {"count": anzahl}
        if typ:
            term.update(type=typ, subtype=untertyp)
        elif gruppe:
            term["group"] = gruppe
        if magisch is not None:
            term["magic"] = magisch
        c = {"kind": "item", "query": {"op": "any", "terms": [term]}, "value": vorhanden}
        if held is not None:
            c["ref"] = held.id
        return c

    @staticmethod
    def regel(schalter, an=True):
        """DSA: Regelvariante (Schalter in RuleOptions, docs/regeln/ABWEICHUNGEN_DSA2.md) an bzw. aus."""
        return {"kind": "rule_option", "option": schalter, "value": an}

    @staticmethod
    def regel_stufe(schalter, stufe):
        """DSA: Stufenschalter (RuleOptions.CHOICES) steht auf `stufe` (0 = wie im Original)."""
        return {"kind": "rule_option", "option": schalter, "equals": stufe}

    @staticmethod
    def item_eins(*ids, vorhanden=True):
        """Mindestens einer der Gegenstände ist in der Gruppe."""
        return {"kind": "item", "query": {"op": "any", "terms": [{"item": i, "count": 1} for i in ids]}, "value": vorhanden}

    @staticmethod
    def engine(name, *args, wahr=True):
        return {"kind": "engine", "name": name, "args": [str(a) for a in args], "value": wahr}

    @staticmethod
    def npc(npc_id, dabei=True, zustand="present", ausser=()):
        """Begleiter npc_id ("any" = irgendeiner, außer denen in ausser) im zustand present|available|alive|unavailable."""
        c = {"kind": "companion", "companion": npc_id, "state": zustand, "value": dabei}
        if ausser:
            c["except"] = list(ausser)
        return c

    @staticmethod
    def zeitgeber(name, laeuft=True):
        return {"kind": "timer", "timer": name, "value": laeuft}

    @staticmethod
    def feld(*felder):
        """Das auslösende Feld ist eines davon: ("10,0", "12,1-3", …)"""
        return {"kind": "field", "fields": "; ".join(felder)}

    @staticmethod
    def eilmarsch(an=True):
        return {"kind": "forced_march", "value": an}

    @staticmethod
    def bewegung(*richtungen):
        """Letzter Schritt: vorwärts ("forward") bzw. rückwärts ("backward")"""
        return {"kind": "movement", "values": list(richtungen)}

    @staticmethod
    def gegeben(knoten, item=None, op=">", preis=None, wahr=True, tabelle=None):
        """Der Gegenstand eines „Item geben“-Knotens: genau item, ITEMS.DAT Byte 5 = tabelle bzw. Wert (Preis × Einheit)
        op preis"""
        c = {"kind": "given_item", "ref": knoten.id, "value": wahr}
        if tabelle is not None:
            c["table_index"] = tabelle
        elif preis is None:
            c["item"] = item
        else:
            c.update(op=op, price=preis)
        return c

    @staticmethod
    def behaelter(art, nr, items, op="all", wahr=True):
        """Truhe (art="chest", nr) bzw. Vorrat ("stock", id): alle items da (op "all") bzw. eines fehlt ("any_missing")"""
        return {"kind": "container", "container": art, "id": str(nr), "items": list(items), "op": op, "value": wahr}

    @staticmethod
    def probe_ergebnis(knoten, was="all_failed", wahr=True):
        return {"kind": "check_result", "ref": knoten.id, "what": was, "value": wahr}

    @staticmethod
    def wert_summe(stat_id, knoten, op, wert, art="attribute"):
        """Summe eines Werts der Helden aus mehreren Knoten (z. B. KK zweier Helden), Vergleichswert auch als Formel"""
        return {"kind": "stat", "stat": {"kind": art, "id": stat_id}, "who": "refs", "refs": [k.id for k in knoten], "op": op,
                "value": wert}

    @staticmethod
    def uhr(von, bis):
        return {"kind": "clock", "from": von, "to": bis}

    @staticmethod
    def welt(art, *werte):
        return {"kind": art, "values": list(werte)}

    @staticmethod
    def gruppenmerkmal(kennung, wert=True):
        return {"kind": "party_mark", "mark": kennung, "value": wert}

    @staticmethod
    def gott(gott, op, wert):
        return {"kind": "god_favor", "god": gott, "op": op, "value": wert}

    @staticmethod
    def zustand(status, wer="any", ref=None, hat=True):
        c = {"kind": "status", "status": status, "who": wer, "ref": ref, "value": hat}
        return c

    @staticmethod
    def klasse(*werte, dabei=True):
        return {"kind": "class", "values": list(werte), "value": dabei}

    @staticmethod
    def stichwort(thema, bekannt=True):
        """Die Gruppe kennt das Stichwort (Gesprächsthema, ID aus vocab/dsa/topics.json)."""
        return {"kind": "topic", "topic": thema, "value": bekannt}


class Ereignis:
    def __init__(self, datei, eid, titel, block=None, wo="", notiz="", repeat="always"):
        self.datei, self.block = datei, block
        self.id = f"{datei.prefix}.{eid}"
        self.daten = {"id": self.id, "title": f"{eid} · {titel}", "notes": "", "next_ids": {}, "nodes": {}}
        notes = []
        if notiz:
            notes.append(notiz)
        notes.append(f"Doku: {datei.doku}")
        self.daten["notes"] = "\n".join(notes)
        self._start = None
        self.wo, self.repeat = wo, repeat

    # ------------------------------------------------------------ Hilfen
    def _neu(self, typ, **felder):
        nr = self.daten["next_ids"][typ] = self.daten["next_ids"].get(typ, 0) + 1
        nid = f"{typ}_{nr}"
        d = {"type": typ, **{k: v for k, v in felder.items()}, "next": {}}
        self.daten["nodes"][nid] = d
        return Knoten(self, nid, d)

    def ref(self, *codes):
        out = []
        for c in codes:
            for p in sorted(self.datei.kuerzel, key=len, reverse=True):
                if c.startswith(p) and c[len(p):].isdigit():
                    f = self.datei.kuerzel[p] or self.block
                    if not f:
                        raise ValueError(f"{self.id}: Kürzel {c} ohne Textblock")
                    out.append({"file": f, "index": int(c[len(p):])})
                    break
            else:
                raise ValueError(f"{self.id}: unbekanntes Textkürzel {c}")
        return out

    def kette(self, *knoten):
        """Verbindet Knoten der Reihe nach über 'out'; liefert den letzten."""
        for a, b in zip(knoten, knoten[1:]):
            a >> b
        return knoten[-1]

    # ------------------------------------------------------------ Knoten
    def start(self, repeat=None):
        if self._start:
            return self._start
        d = {"type": "start", "repeat": repeat or self.repeat, "next": {}}
        if self.wo:
            d["where"] = self.wo
        self.daten["nodes"]["start"] = d
        self._start = Knoten(self, "start", d)
        return self._start

    def text(self, *codes, args=None, bild=None, eigen=None, titel=None, stimme=None):
        """titel = Kürzel des Fenstertitels (Original: Bildfenster mit Überschrift, z. B. S54 „Ein Bettler“).
        stimme = (Datei, Nummer) der Sprachprobe der CD-Fassung ("SPEECH" bzw. "SPEECHCD", Eintrag der .DAT), die beim Zeigen spricht."""
        if eigen is not None:
            k = self._neu("text", text=eigen)
        else:
            k = self._neu("text", text_ref=self.ref(*codes))
            if args:
                k.d["text_args"] = list(args)
        if bild:
            k.d["image"] = {"file": bild[0], "index": bild[1]}
        if titel:
            k.d["title_ref"] = self.ref(titel)
        if stimme:
            k.d["voice"] = {"file": stimme[0], "index": stimme[1]}
        return k

    # ------------------------------------------------------------ Gespräche (.dtlk)
    def gespraech(self, name, bild=None, geduld=None, dsa=None, wo=""):
        """Gesprächsbeginn (statt start): Ausgänge greeting, topics, answers, farewell, refuse."""
        d = {"type": "dialog_start", "name": name, "portrait": {"file": "HEADS.NVF", "index": bild} if bild is not None else None,
             "tolerance": geduld, "next": {}}
        if dsa:
            d["dsa"] = dsa
        if wo:
            d["where"] = wo
        self.daten["nodes"]["start"] = d
        self._start = Knoten(self, "start", d)
        return self._start

    def tlk(self, datei, *nummern, args=None, bild=None, titel=None):
        """Text aus einer TLK-Datei (Textnummer siehe tools/tlk_skript.py)."""
        k = self._neu("text", text_ref=[{"file": datei, "index": n} for n in nummern])
        if args:
            k.d["text_args"] = list(args)
        if bild is not None:
            k.d["image"] = {"file": "HEADS.NVF", "index": bild}
        if titel is not None:
            k.d["title_ref"] = [{"file": datei, "index": titel}]
        return k

    def themen(self, eintraege):
        """Stichwortliste: eintraege = [(thema, sichtbar)] mit sichtbar 'always'|'known'; Ausgang je Thema = Knoten.port(thema)."""
        k = self._neu("topics", entries=[{"id": f"k{i}", "topic": t, "visible": v, "requires": None} for i, (t, v) in enumerate(eintraege, 1)])
        k.thema = {t: f"k{i}" for i, (t, _) in enumerate(eintraege, 1)}
        return k

    def reihe(self, anzahl, bleibt=(), schleife=False):
        """Der Reihe nach: Zweige s1 … beim 1., 2. … Erreichen; bleibt = Nummern (1-basiert), die nicht weiterrücken."""
        return self._neu("sequence", branches=[{"id": f"s{i}", **({"stay": True} if i in bleibt else {})} for i in range(1, anzahl + 1)],
                         after_last="loop" if schleife else "repeat_last")

    def allgemein(self, liste, thema=""):
        """Allgemeine Antwort: liste true|false|not_more|ignorance|refuse (XDIALOG.DAT)."""
        return self._neu("common_answer", list=liste, topic=thema)

    def stichwort(self, thema, lernen=True):
        return self._neu("learn_topic", topic=thema, value=lernen)

    def mc(self, *optionen, abbruch=False):
        """Optionen: 'E1' | ('E1', Bedingung[, 'disable']) | {'code': 'E1', 'req': …, 'args': […]} |
        eigener Text mit Präfix '=' (z. B. '=Ja')."""
        opts = []
        for i, o in enumerate(optionen, 1):
            req = None
            mode = "hide"
            args = None
            if isinstance(o, dict):
                req, mode, args, o = o.get("req"), o.get("mode", "hide"), o.get("args"), o["code"]
            elif isinstance(o, tuple):
                o, req, *rest = o
                mode = rest[0] if rest else "hide"
            e = {"id": f"o{i}"}
            if o.startswith("="):
                e["text"] = o[1:]
            else:
                e["text_ref"] = self.ref(*o.split("+"))
                if args:
                    e["text_args"] = list(args)
            if req:
                e["requires"] = {"combine": "and", "conditions": req if isinstance(req, list) else [req]}
            else:
                e["requires"] = None
            e["unavailable"] = mode
            opts.append(e)
        k = self._neu("mc", options=opts)
        if abbruch:
            k.d["cancelable"] = True        # Ausgang cancelled: ESC/Rechtsklick (Menü wiederholt sich bis zum Abbruch)
        return k

    def janein(self, *codes, args=None, bild=None):
        """Frage (Text) + Auswahl Ja/Nein; liefert (Text, Auswahl) – Ausgänge auswahl.o1 = Ja, auswahl.o2 = Nein."""
        t = self.text(*codes, args=args, bild=bild)
        m = self.mc("=Ja", "=Nein")
        t >> m
        return t, m

    def wenn(self, *bedingungen, oder=False):
        return self._neu("if", combine="or" if oder else "and", conditions=list(bedingungen))

    def zufall(self, *prozente):
        """Zweige b1, b2 … mit Prozent, Rest = else."""
        return self._neu("random", mode="once", branches=[{"id": f"b{i}", "percent": p} for i, p in enumerate(prozente, 1)], percent=5)

    def je_held(self, prozent):
        return self._neu("random", mode="each_hero", branches=[], percent=prozent)

    def verzweige(self, dimension):
        return self._neu("switch", dimension=dimension)

    def probe(self, art, wert, mod=0, wer="best", nach=None, mod_expr=None, mr=False, regel="any", anzahl=None, ref=None, ohne=None, knapp=False):
        """Verdeckte Probe. wer: best|worst|all|random_one|random_some|ref; nach = (art, id) für Auswahl.
        knapp = auch ein um genau einen Punkt verfehlter Wurf gilt als gelungen (Regelvariante A10)."""
        chk = {"kind": art, "id": wert, "modifier": mod}
        if mod_expr:
            chk["modifier_expr"] = mod_expr
        if mr:
            chk["add_mr"] = True
        if knapp:
            chk["at_zero"] = True
        k = self._neu("hidden_check", check=chk, performer=wer, select_by={"kind": nach[0], "id": nach[1]} if nach else None,
                      success_rule=regel)
        if anzahl:
            k.d["count"] = {"what": anzahl[0], "op": anzahl[1], "value": anzahl[2]}
        if ref is not None:
            k.d["ref"] = ref.id
        if ohne is not None:
            k.d["exclude_ref"] = ohne.id
        return k

    def held(self, modus="first", nach=None, ohne=None, geschlecht="any", typen=(), ref=None, waffe=None, traegt=None, reihe=None, nr=None, nur_npc=False, leer=None, ohne_npc=None,
             sonst_erster=False, kein_npc=False, mit_zustand=None, ohne_zustand=None, ohne_auto=None, nach_probe=None):
        """Held bestimmen ohne Probe: modus best|worst (nach = (art, id) oder nach_probe = verdeckte Probe, deren Würfe zählen), first, random, choose, ref.
        Ausgänge: out, none (keiner passt)."""
        k = self._neu("select_hero", mode=modus, by={"kind": nach[0], "id": nach[1]} if nach else None,
                      exclude_ref=([o.id for o in ohne] if isinstance(ohne, (list, tuple)) else ohne.id) if ohne is not None else None, sex=geschlecht, classes=list(typen),
                      ref=ref.id if ref is not None else None)
        if nach_probe is not None:
            k.d["by_check"] = nach_probe.id
        if waffe:
            k.d["wielding"] = waffe
        if traegt:
            k.d["carrying"] = traegt
        if reihe:
            k.d["tries"] = reihe
        if nur_npc:
            k.d["npc_only"] = True
        if leer:
            k.d["slot_empty"] = leer
        if ohne_npc:
            k.d["exclude_companions"] = list(ohne_npc)
        if mit_zustand:
            k.d["has_status"] = mit_zustand
        if ohne_zustand:
            k.d["lacks_status"] = ohne_zustand
        if kein_npc:
            k.d["no_companions"] = True
        if ohne_auto is not None:
            k.d["exclude_auto"] = ohne_auto.id   # nicht, wer diese Probe ohne Würfeln bestanden hat (auto_success)
        if sonst_erster:
            k.d["or_first"] = True          # passt keiner: erster verfügbarer Held
        if nr is not None:
            k.d["mode"] = "nth"
            k.d["index"] = nr
        return k

    def jeder(self, ohne=None, geschlecht="any", typen=(), traegt=None, kein_npc=False, mit_zustand=None, ohne_zustand=None):
        """Für jeden passenden verfügbaren Helden: Ausgang each (je Held, {hero:knoten}), danach after."""
        k = self._neu("each_hero", exclude_ref=ohne.id if ohne is not None else None, sex=geschlecht, classes=list(typen))
        if traegt:
            k.d["carrying"] = traegt
        if kein_npc:
            k.d["no_companions"] = True
        if mit_zustand:
            k.d["has_status"] = mit_zustand
        if ohne_zustand:
            k.d["lacks_status"] = ohne_zustand
        return k

    def spielerprobe(self, art, wert, mod=0, modus="single", max_versuche=None, schritt=None):
        k = self._neu("check", check={"kind": art, "id": wert, "modifier": mod}, mode=modus, max_heroes=7, max_attempts=max_versuche)
        if schritt:
            k.d["modifier_step"] = schritt
        return k

    def wirkung(self, stat, menge=None, ziel="party", ref=None, **extra):
        d = {"target": ziel, "ref": ref.id if ref is not None else None, "stat": stat}
        if menge is not None:
            d["amount"] = str(menge)
        d.update(extra)
        if ziel == "companion" and "companion" not in d:
            raise ValueError("companion fehlt")
        return self._neu("effect", **d)

    def ap(self, n, ziel="party", ref=None, verteilt=False):
        """verteilt = Gesamtmenge gleichmäßig auf die lebenden Helden, sonst jeder den vollen Wert;
        verteilt="auf" rundet die Summe auf ein Vielfaches der Heldenzahl auf (wie bei den Abenteuerpunkten eines Kampfs)."""
        k = self.wirkung("ap", f"+{n}" if n > 0 else n, ziel, ref)
        if verteilt:
            k.d["split"] = "up" if verteilt == "auf" else True
        return k

    def le(self, menge, ziel="party", ref=None, grenze=None):
        k = self.wirkung("le", menge, ziel, ref)
        if grenze is not None:
            k.d["limit"] = grenze
        return k

    def ae(self, menge, ziel="party", ref=None, zauberkosten=False):
        """zauberkosten: wie Zauberkosten abziehen (nur Zauberkundige, Magier mit Stab ab Stufe 4 zahlen 2 weniger)"""
        k = self.wirkung("ae", menge, ziel, ref)
        if zauberkosten:
            k.d["spell_cost"] = True
        return k

    def geld(self, menge):
        return self.wirkung("money", menge)

    def minuten(self, n):
        return self.wirkung("minutes", f"+{n}")

    def stunden(self, n):
        return self.wirkung("hours", f"+{n}")

    def wert_aendern(self, art, wert_id, menge, ziel="party", ref=None, grenze=None, dauer=None):
        k = self.wirkung("value", menge, ziel, ref, value={"kind": art, "id": wert_id})
        if grenze is not None:
            k.d["limit"] = grenze
        if dauer:
            k.d["duration_hours"] = dauer
        return k

    def zustand(self, status, ziel="party", ref=None, chance=None, weg=False):
        k = self.wirkung("status_remove" if weg else "status_add", None, ziel, ref, status=status)
        if chance is not None:
            k.d["chance"] = chance
        return k

    def gott(self, gott, menge, ziel="party", ref=None):
        """gott = Nummer oder 'birth' (Geburtsgott des betroffenen Helden, ziel='ref')."""
        m = menge if isinstance(menge, str) else (f"+{menge}" if menge > 0 else menge)
        return self.wirkung("god_favor", m, ziel, ref, god=gott)

    def item(self, item_id, anzahl=1, held=None, platz=None, jeder=False, geschlecht="any"):
        """held = Gegenstand zuerst an diesen Helden (sonst an die Gruppe); platz = jeder verfügbare Held legt ihn dort an;
        jeder = jeder verfügbare Held bekommt die Anzahl; geschlecht = nur male/female (mit platz/jeder). Ausgang „partial“, wenn
        nicht alles Platz hatte."""
        k = self._neu("receive_item", item=item_id, count=anzahl)
        if held is not None:
            k.d["hero_ref"] = held.id
        if platz:
            k.d["slot"] = platz
        if jeder:
            k.d["each"] = True
        if geschlecht != "any":
            k.d["sex"] = geschlecht
        return k

    def item_benutzen(self, item_id):
        """Der erste verfügbare Held mit dem Gegenstand benutzt ihn; Ausgänge out, not_found"""
        return self._neu("item_effect", item=item_id)

    def abnehmen(self, filt, nach="destroy", ziel_id="", alle_helden=False):
        """„Item entfernen“ nach Filter (EventItems): filt = {magic, kinds, slots, keep_slots, keep_slots_female,
        except_items}; nach = destroy|backpack|stock|chest mit ziel_id"""
        k = self._neu("remove_item", source="filter", filter=filt, to=nach, to_id=str(ziel_id), count="all")
        if alle_helden:
            k.d["all_heroes"] = True
        return k

    def zuruecklegen(self, item_id, nach, ziel_id):
        """Ein Stück aus der Gruppe in eine Truhe (nach="chest") bzw. einen Vorrat ("stock") legen"""
        k = self.item_weg(item_id)
        k.d.update(to=nach, to_id=str(ziel_id))
        return k

    def zeitgeber(self, name, minuten):
        return self._neu("timer", timer=name, minutes=str(minuten))

    def blick(self, modus="set", richtung=0):
        """Blickrichtung: modus set (richtung 0–3), turn (um richtung Vierteldrehungen), random"""
        return self._neu("face", mode=modus, dir=richtung)

    def schlafen(self, stunden=8, qualitaet=0):
        return self._neu("rest", mode="sleep", hours=stunden, quality=qualitaet)

    def lager(self):
        """Lager aufschlagen (Stadt/Dungeon); das Ereignis endet hier."""
        return self._neu("rest", mode="camp")

    def identifizieren(self, modus="choose", ref=None):
        """Gegenstände untersuchen lassen (sicherer Analüs): modus choose|ref|hero|party; Befund {identify_result}."""
        return self._neu("identify_item", mode=modus, ref=ref.id if ref is not None else None)

    def szene(self, pfad, zaehler=""):
        """Eigene Godot-Szene (.tscn) zeigen, bis sie finished(result) meldet; Ergebnis in den Zähler."""
        return self._neu("godot_scene", scene=pfad, counter=zaehler)

    def heldenansicht(self, held=None, rueckfrage=True, text=""):
        """Heldenansicht öffnen und warten, bis sie zu ist; mit rueckfrage danach „alles erledigt?“."""
        return self._neu("hero_screen", ref=held.id if held is not None else None, confirm=rueckfrage, confirm_text=text)

    def item_weg(self, item_id, anzahl=1, held=None):
        """anzahl = Zahl oder 'all'; held = nur aus dem Gepäck dieses Helden. Ausgänge out, not_found."""
        k = self._neu("remove_item", source="query", query={"op": "any", "terms": [{"item": item_id, "count": 1}]}, ref=None, count=anzahl)
        if held is not None:
            k.d["hero_ref"] = held.id
        return k

    def engine(self, name, *args, ziel="party", ref=None):
        return self.wirkung("engine", None, ziel, ref, name=name, args=[str(a) for a in args])

    def beute(self, vorrat, posten, dauerhaft=True, texte=None):
        """Vorrat/Beute zur Auswahl: posten = [(item, anzahl), …]; texte = {rolle: kürzel} für die Auswahl-Oberfläche.
        Liegt der Vorrat als Behälter (`Stash`) in einer Kartenszene (tools/feldobjekte_godot.py), steht der Inhalt nur
        dort; der Knoten nennt dann nur den Vorrat."""
        if vorrat in _behaelter():
            return self._neu("loot", stock=vorrat, persistent=dauerhaft, dynamic=True)
        k = self._neu("loot", stock=vorrat, persistent=dauerhaft, items=[{"item": i, "count": n} for i, n in posten])
        if texte:
            k.d["ui_text_refs"] = {r: self.ref(*c.split("+")) for r, c in texte.items()}
        return k

    def item_geben(self, *items, held=None, abgeben=True, auch_abgelehnt=False):
        """Spieler wählt einen Gegenstand (Ausgänge accepted/rejected/cancelled); items = akzeptierte (leer = alle)."""
        k = self._neu("item_handover", accept={"op": "any", "terms": [{"item": i, "count": 1} for i in items]} if items else None, consume=abgeben)
        if auch_abgelehnt:
            k.d["consume_rejected"] = True
        if held is not None:
            k.d["hero_ref"] = held.id
        return k

    def spoil(self, satz):
        """Beute aus SPOIL.DAT: einmalig, der Rest wird zurückgeschrieben – Vorrat spoil_<satz>."""
        global _SPOIL
        if _SPOIL is None:
            _SPOIL = {b["satz"]: b["inhalt"] for b in json.load(open(WURZEL / "tools" / "daten" / "dungeons.json", encoding="utf-8"))["beute"]}
        posten = [(i, n) for i, n in _SPOIL[satz] if i]
        k = self.beute(f"spoil_{satz}", posten)
        if not posten:
            k.d["dynamic"] = True          # z. B. Ablagesätze der Blutzinnen, gefüllt bei der Gefangennahme
        return k

    def hat_item(self, *items, alle=False):
        return self._neu("has_item", query={"op": "all" if alle else "any", "terms": [{"item": i, "count": 1} for i in items]})

    def setze(self, name, wert=True):
        return self._neu("set_flag", flag=flag(name), value=wert)

    def zaehler(self, name, wert, op="add", min=None, max=None, held=None):
        """held = Knoten, dessen Held die Heldenwerte der Formel liefert (le, rs …)"""
        d = {"counter": flag(name), "op": op, "value": wert}
        if held is not None:
            d["hero_ref"] = held.id
        if min is not None:
            d["min"] = min
        if max is not None:
            d["max"] = max
        return self._neu("counter", **d)

    def kampf(self, nr, flucht=True, anzahl=None, param=None, gruppen=None, allein=None, taktik=False):
        """param = Kampfparameter des Originals (wer in der ersten Runde beginnt: 1 Gegner, 2 Helden, sonst Zufall).
        taktik = die Gruppe sieht den Kampf kommen: Kriegskunst und Aufstellung (A97, S-06; mit param 2–4 immer).
        gruppen = dynamische Gegnergruppen (Kampf 171): [(monster, anzahl[, band[, runde[, chance %[, Wurfkennung]]]]), …]."""
        k = self._neu("combat", enemies=str(nr), can_flee=flucht)
        if gruppen:
            k.d["groups"] = []
            for g in gruppen:
                g = tuple(g) + (0, 0, 100)[len(g) - 2:]     # Abstandsband, Erscheinungsrunde (meist 0), Chance (meist 100 %)
                grp = {"monster": g[0], "count": g[1], "band": g[2], "round": g[3]}
                if g[4] != 100:
                    grp["chance"] = g[4]
                if len(g) > 5:
                    grp["roll"] = g[5]               # gleiche Kennung = ein gemeinsamer Wurf für mehrere Gruppen
                k.d["groups"].append(grp)
        if param:
            k.d["fight_param"] = param
        if taktik:
            k.d["tactics"] = True
        if anzahl:
            k.d["enemy_count"] = anzahl
        if allein is not None:
            k.d["solo_ref"] = allein.id
        return k

    def dialog_id(self, nr):
        """Gesprächsnummer (XDIALOG2), TLK-Name („GASH09.TLK“) oder Dialogbaum mit Partner („LOW48.TLK#1“) → Gesprächs-ID (.dtlk)."""
        import gespraeche
        return gespraeche.dialog_id(nr)

    def dialog(self, nr, partner=""):
        """Gespräch starten; nr wie dialog_id oder schon eine Gesprächs-ID („suempfe.SWAMP2“)."""
        return self._neu("dialog", dialog=nr if isinstance(nr, str) and "." in nr and not nr.upper().endswith(".TLK") and "#" not in nr
                         else self.dialog_id(nr), partner=partner)

    def tagebuch(self, *codes, args=None, eigen=None):
        """eigen = eigener Text statt der Kürzel"""
        if eigen is not None:
            return self._neu("diary", text=eigen)
        k = self._neu("diary", text_ref=self.ref(*codes))
        if args:
            k.d["text_args"] = list(args)
        return k

    def warten(self, sekunden):
        """Echtzeit: Ausgänge timeout (Zeit abgelaufen) und interrupt (Spieler unterbricht)."""
        return self._neu("wait", seconds=sekunden)

    def raetsel(self, *codes, antworten, laenge=20, anfang=False, versuche=1):
        """Texteingabe mit richtigen Antworten; Ausgänge correct, wrong, cancelled.
        anfang = richtig, wenn die Eingabe mit einer Antwort beginnt; versuche = Anzahl Versuche."""
        return self._neu("input_text", text_ref=self.ref(*codes), answers=list(antworten), match="prefix" if anfang else "exact",
                         attempts=versuche, max_length=laenge)

    def kampf171(self, *gruppen, param=None):
        """Dynamischer Dungeon-Kampf 171 mit bis zu drei Monstergruppen."""
        return self.kampf(171, gruppen=gruppen, param=param)

    def zahl(self, zaehler, *codes, min="0", max="", args=None):
        """Zahleneingabe in einen Zähler; Ausgänge out, cancelled."""
        k = self._neu("input_number", counter=zaehler, min=str(min), max=str(max), text_ref=self.ref(*codes))
        if args:
            k.d["text_args"] = list(args)
        return k

    def bild(self, datei, nr):
        return self._neu("media", kind="image", file=datei, index=nr)

    def ton(self, nr, datei="SOUND"):
        return self._neu("media", kind="sound", file=datei, index=nr)

    def sprache(self, nr, datei="SPEECH", weiblich=None, warten=False):
        """Sprachprobe der CD-Fassung (Eintrag `nr` in SPEECH.DAT bzw. SPEECHCD.DAT). `weiblich`: Eintrag, wenn der
        erste Held der Gruppe eine Frau ist; `warten`: der Ablauf wartet, bis sie verklungen ist."""
        k = self._neu("media", kind="speech", file=datei, index=nr)
        if weiblich is not None:
            k.d["female_index"] = weiblich
        if warten:
            k.d["wait"] = True
        return k

    def video(self, datei, sprache=(), untertitel=None):
        """FLI-Video der CD-Fassung (STARCD.DAT, tools/video_godot.py), dazu nacheinander Sprachproben (SPEECHCD) und
        ein Untertitel (Textkürzel); Klick bricht ab."""
        k = self._neu("media", kind="video", file=datei)
        if sprache:
            k.d["speech"] = list(sprache)
        if untertitel:
            k.d["subtitle_ref"] = self.ref(untertitel)
        return k

    def grosses_bild(self, datei):
        """BOB-Animation bildfüllend, die Texte und Antworten darunter, bis das Ereignis endet oder ein Kampf beginnt"""
        return self._neu("media", kind="animation", file=datei, index=0, scene=True)

    def gebaeudebild(self, datei, sekunden=0):
        """BOB-Animation über der 3D-Ansicht, bis das Ereignis endet; `sekunden`: so lange vor dem nächsten Text frei zu sehen"""
        k = self._neu("media", kind="animation", file=datei, index=0)
        if sekunden:
            k.d["seconds"] = sekunden
        return k

    def ausblenden(self, sekunden=0.6):
        return self._neu("media", kind="fade_out", seconds=sekunden)

    def einblenden(self, sekunden=0.6):
        return self._neu("media", kind="fade_in", seconds=sekunden)

    def drehen(self, sekunden=None):
        """Wirbel: die 3D-Ansicht dreht sich"""
        k = self._neu("media", kind="view_spin")
        if sekunden is not None:
            k.d["seconds"] = sekunden
        return k

    def heldenleiste(self):
        """Reisekarte: die Portraits der Gruppe zeigen, bis das Ereignis zu Ende ist."""
        return self._neu("media", kind="hero_bar")

    def feldanimation(self, x, y):
        return self._neu("media", kind="field_animation", x=x, y=y)

    def musik(self, nr, datei="MUSIC"):
        """Musikstück des Originals (Nummer des Stücks, z. B. 0x0f)."""
        return self._neu("media", kind="music", file=datei, index=nr)

    def umkehren(self):
        return self._neu("turn_back")

    def haus(self, pfad):
        """Gebäude betreten: Pfad der Gebäude-Ressource in Godot (res://…/buildings/<art>/NNN - Name.tres)."""
        return self._neu("enter_building", building=pfad)

    def reise(self, ort="", x=0, y=0, blick=None, sonder="", wer="party", ref=None):
        return self._neu("travel_to", who=wer, ref=ref.id if ref is not None else None, location=ort, x=x, y=y, dir=blick, special=sonder)

    def teilen(self, wer, mit_gast=False, nur_handlungsfaehig=False, nach=None):
        """Knoten „Gruppe teilen“: wer = Heldenknoten oder "unfit" (alle nicht verfügbaren) bzw. "each" (jeder
        außer dem ersten einzeln); nur_handlungsfaehig: nur, solange danach noch jemand in der Gruppe handeln kann"""
        if isinstance(wer, str):
            k = self._neu("split_group", who=wer, ref=None, with_guest=mit_gast, keep_able=nur_handlungsfaehig, move=False)
        else:
            k = self._neu("split_group", who="ref", ref=wer.id, with_guest=mit_gast, keep_able=nur_handlungsfaehig, move=False)
        if nach is not None:
            # nach = (x, y), auch als Formel wie "party_x"
            k.d.update(move=True, location="", x=nach[0], y=nach[1], dir=None)
        return k

    def vereinen(self, feld=None):
        """Knoten „Gruppen vereinen“; feld = (x, y): auch die Gruppen auf diesem Feld"""
        if feld is None:
            return self._neu("join_groups", field=False, x=0, y=0)
        return self._neu("join_groups", field=True, x=feld[0], y=feld[1])

    def versetzen(self, von, x, y, alle=False):
        """Knoten „Gruppen versetzen“: andere (bzw. alle) Gruppen auf den Feldern von („18,11-13; 12,5“) nach (x, y)"""
        return self._neu("move_groups", which="all" if alle else "others", **{"from": von}, x=x, y=y)

    def karte(self, x, y, aenderung, wert="", ort="", ab=None):
        """x/y auch als Bereich ("9-12"); x = "trigger": das Feld, das das Ereignis ausgelöst hat; aenderung auch restore
        (wie in der Kartenszene) und toggle (wert "0x36/0x37"); ab = Kachelblock (nur dort, Drehung bleibt)"""
        if x == "trigger":
            k = self._neu("map_change", location=ort, at="trigger", change=aenderung, value=str(wert))
        else:
            k = self._neu("map_change", location=ort, x=x, y=y, change=aenderung, value=str(wert))
        if ab is not None:
            k.d["from"] = str(ab)
        return k

    def laden(self, nr):
        return self._neu("shop", shop=str(nr))

    def laden_eigen(self, number, kind, threshold, markup, food_markup, limit=0, hehler=None, **mehr):
        """Eigener Laden (Art general/weapons/herbs, Sortimentsschwelle, Aufschläge %, Höchstzahl Rucksackplätze je
        Besuch, 0 = ohne); hehler goods/weapons/food (A97, T-08; mehr: extra_items, prices, food_price); Ausgänge out, bought"""
        k = self._neu("shop", shop="custom", number=number, kind=kind, threshold=threshold, markup=markup,
                      food_markup=food_markup, limit=limit)
        if hehler:
            k.d["fence"] = hehler
        k.d.update(mehr)
        return k

    def npc(self, aktion, npc=None, ref=None, geldanteil=False, ausser=()):
        """npc = "any": beim Verlassen der Begleiter, wer es auch ist (außer denen in ausser)"""
        d = {"action": aktion, "npc": npc or ""}
        if ausser:
            d["except"] = list(ausser)
        if ref is not None:
            d["ref"] = ref.id
            d["take_money"] = geldanteil
        return self._neu("party", **d)

    def gruppenmerkmal(self, kennung, wert=True):
        """Merkmal der aktiven Gruppe setzen bzw. löschen (Party.marks; Original: Felder des Gruppenblocks)"""
        return self._neu("party", action="mark", key=kennung, value=wert)

    def weg(self, ref, kennung):
        """Held aus ref verlässt die Gruppe vorübergehend (Heldenpool, Name unter kennung; Text {away:kennung})"""
        return self._neu("party", action="hero_away", ref=ref.id, key=kennung)

    def zurueck(self, kennung=""):
        """Vorübergehend fortgegangene Helden zurück (leer = alle)"""
        return self._neu("party", action="hero_return", key=kennung)

    def notiz(self, text):
        return self._neu("comment", text=text)

    def ende(self, abbruch=False, spielende=False, gewonnen=False):
        result = "game_won" if gewonnen else "game_over" if spielende else "abort" if abbruch else "done"
        return self._neu("end", result=result)

    def sprung(self, ziel_eid, datei=None, zurueck=False):
        """Sprung zu einem Ereignis dieser Datei oder (datei = (Dateiname, Präfix)) einer anderen; zurueck = wie ein
        Unterprogramm aufrufen, danach weiter über „out“."""
        extra = {"return": True} if zurueck else {}
        if datei:
            return self._neu("jump", event=f"{datei[1]}.{ziel_eid}", file=datei[0], **extra)
        return self._neu("jump", event=f"{self.datei.prefix}.{ziel_eid}", **extra)

    def todo(self, k, notiz):
        k.d["todo"] = True
        k.d["todo_note"] = notiz
        return k


def feld_probe_hinweis(ereignis):
    """Verdeckte Proben aller (bzw. einiger) Helden in Ereignissen, die beim Betreten eines Feldes auslösen
    (Wasser, Fallen): nur ein Hinweis, wer nicht bestanden hat, statt Würfelfenstern (Nutzer, 26.10.2026)."""
    knoten = ereignis["nodes"]
    if not str(knoten.get("start", {}).get("where", "")).lstrip().startswith(("Feldwechsel", "Jeder Feldwechsel")):
        return False
    geaendert = False
    for k in knoten.values():
        if k.get("type") == "hidden_check" and k.get("performer") in ("all", "random_some") and "display" not in k:
            k["display"] = "failed_notice"
            geaendert = True
    return geaendert


class Datei:
    def __init__(self, name, kategorie="static", kuerzel=REISE, prefix=None, doku=""):
        self.name, self.kategorie, self.kuerzel = name, kategorie, kuerzel
        self.prefix = prefix or name
        self.doku = doku
        self.ereignisse = []

    def ereignis(self, eid, titel, **kw):
        e = Ereignis(self, eid, titel, **kw)
        self.ereignisse.append(e)
        return e

    def daten(self):
        self.ereignisse = [e for e in self.ereignisse if e.daten["id"] not in ALS_FELDOBJEKT]
        for e in self.ereignisse:
            if "start" not in e.daten["nodes"]:
                raise ValueError(f"{e.id}: kein Start-Knoten")
            feld_probe_hinweis(e.daten)
            # Start-Knoten zuerst (Lesbarkeit)
            n = e.daten["nodes"]
            e.daten["nodes"] = {"start": n["start"], **{k: v for k, v in n.items() if k != "start"}}
        if self.kategorie == "dialog":
            return {"format": "nlt.dialogs", "version": 1, "id_prefix": self.prefix, "next_event_number": 1,
                    "_quelle": "Erzeugt von tools/dsa_ereignisse/gespraeche.py (" + self.doku + "); Texte nur als Verweis auf die Original-TLK/LTX.",
                    "dialogs": [e.daten for e in self.ereignisse]}
        return {"format": "nlt.events", "version": 1, "category": self.kategorie, "id_prefix": self.prefix,
                "next_event_number": 1, "_quelle": "Erzeugt von tools/dsa_ereignisse (" + self.doku + "); Texte nur als Verweis auf die Original-LTX.",
                "events": [e.daten for e in self.ereignisse]}

    def schreibe(self, ordner=None, force=False):
        gespraech = self.kategorie == "dialog"
        ordner = ordner or (GESPRAECHE if gespraech else ZIEL)
        ordner.mkdir(parents=True, exist_ok=True)
        p = ordner / f"{self.name}.{'dtlk' if gespraech else 'devt'}"
        if p.exists() and not force:
            print(f"übersprungen (existiert, --force): {p.name}")
            return p
        # Abschnittsbytes (sect8_n) und alte Hilfszähler bekommen ihre sprechenden Namen
        text = merker_namen.ersetze(json.dumps(self.daten(), ensure_ascii=False, indent=1))
        with open(p, "w", encoding="utf-8", newline="\n") as f:
            f.write(text + "\n")
        print(f"geschrieben: {p.relative_to(WURZEL) if p.is_relative_to(WURZEL) else p} ({len(self.ereignisse)} {'Gespräche' if gespraech else 'Ereignisse'})")
        return p
