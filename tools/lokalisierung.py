#!/usr/bin/env python3
"""Übersetzungen der eigenen Texte des Ports (G17, docs/LOKALISIERUNG.md) – gettext ohne fremde Werkzeuge.

Godot 4.4 erzeugt die Vorlage (POT) nur im Editor; die gettext-Werkzeuge (xgettext, msgmerge) braucht man hier nicht.
Dieses Skript sammelt die Texte so, wie Godots eigene POT-Erzeugung es täte, und hält die Sprachdateien aktuell:

  pot              godot/locale/messages.pot neu schreiben. Gesammelt wird
                   - aus Szenen (.tscn): text, tooltip_text, placeholder_text (Steuerelemente übersetzen sie
                     automatisch, `auto_translate_mode`);
                   - aus Skripten (.gd): tr("…"), tr("…", "Kontext"), tr_n("…", "…", n), atr("…") und jede
                     Konstante `const TEXT_… := "…"` (am Ort der Anzeige mit tr(TEXT_…) übersetzt), dazu Listen
                     mit dem Kommentar `# TR` am Ende der Zeile (`const SPEEDS := ["Turbo", …]  # TR`); steht
                     `# TR` hinter der öffnenden Klammer eines mehrzeiligen Wörterbuchs oder einer Liste
                     (`const LABELS := {  # TR`), zählen alle Texte bis zur schließenden Klammer am Zeilenanfang,
                     außer StringName-Schlüsseln (`&"…"`) – so die Regelschalter in rules/rule_options.gd
                     (LABELS, SIDES, CHOICES; RuleSwitch/RuleChoice zeigen sie übersetzt);
                   - aus Ereignis- und Gesprächsdateien (.devt, .dtlk): eigene Texte der Knoten (`text`, `title`,
                     `subtitle` ohne zugehöriges `…_ref`, nicht die Notizknoten `comment`) und der Antworten
                     (`options[].text`). Das Spiel übersetzt sie in EventRunner.text_of, bevor die Platzhalter
                     ({hero:…}, {rot} …) aufgelöst werden – die Übersetzung muss sie unverändert enthalten.
                   - aus eigenen Datendateien (`JSON_TEXTE`): Zaubertooltips (data/texts/spell_descriptions.json,
                     `text`) und Credits des Ports (data/credits_port.json: Titel, Abschnitte, beide Seiten der Zeilen;
                     reine Namen übersetzen sich selbst); übersetzt in Database bzw. PortCredits;
                   - die Namen der eigenen Gegnerarten (combat/enemies/*.tres); übersetzt in Enemy.localized_name.
                   Zeilen mit `# NO_TRANSLATE` bleiben draußen, `# TRANSLATORS: …` (gleiche oder vorige Zeile) wird
                   Kommentar für die Übersetzer. Ausgenommen sind die Ordner tests/, tools/, assets/, addons/ und
                   die Debug-Oberflächen (`AUSGENOMMEN`).
  po <sprache>     godot/locale/<sprache>.po anlegen bzw. an die Vorlage anpassen: vorhandene Übersetzungen bleiben,
                   neue Texte kommen leer dazu, weggefallene werden als veraltet (#~) aufgehoben; die Sprache wird in
                   project.godot eingetragen (internationalization/locale/translations)
  pruefen          je Sprache: fehlende Übersetzungen, abweichende Platzhalter (%s, %d, {name}) und BBCode-Marken;
                   Exitcode 1 bei Platzhalterfehlern
  deutsch          deutsche Textliterale in Skripten, Szenen und Ressourcen, die nicht gesammelt werden (also nie
                   übersetzt); ausgenommen Kommentare, Zeilen mit `# NO_TRANSLATE`, Ausgaben (print, push_error …),
                   Inspector-Gruppen (`@export_group`) und die Entwicklerdateien `ENTWICKLER`. Exitcode 1 bei Funden

Die Quellsprache ist Deutsch (msgid = deutscher Text). Ein späterer Umstieg auf Englisch als Quelle wäre ein eigenes
Skript (Quelltexte in den Skripten durch die englischen aus en.po ersetzen, aus den alten msgid eine de.po machen).

    python tools/lokalisierung.py pot
    python tools/lokalisierung.py po en
    python tools/lokalisierung.py pruefen
"""
import json
import os
import re
import sys

import schrift_zusatz
import ui_godot

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(WURZEL, "godot")
LOCALE = os.path.join(GODOT, "locale")
POT = os.path.join(LOCALE, "messages.pot")
PROJEKT = os.path.join(GODOT, "project.godot")

ORDNER_AUS = {"tests", "tools", "assets", "addons", ".godot", "locale"}
# Debug-Oberflächen bleiben deutsch
AUSGENOMMEN = {"ui/common/DebugConsole.tscn", "ui/common/debug_console.gd", "ui/common/debug_commands.gd",
               "ui/common/DebugFlags.tscn", "ui/common/debug_flags.gd", "ui/common/DebugTable.tscn",
               "ui/common/debug_table.gd"}
## Texte nur für Entwickler (Protokolle, Inspector, Editor-Werkzeuge, Prüfungen des Spielstands): bleiben deutsch, der
## Suchlauf `deutsch` übergeht sie
ENTWICKLER = {"autoload/database.gd", "autoload/scene_router.gd", "camp/camp_log.gd", "core/state_audit.gd",
              "core/nlt_pack.gd", "events/editor_file.gd", "events/editor_flow.gd", "events/event_catalog.gd",
              "ui/common/gif_recorder.gd", "locations/sky/sky_preview.gd", "world/flag_catalog.gd",
              "audio/sounds.tres", "combat/decor/fight_decor.tres", "content/game_content.gd", "locations/map_loader.gd", "locations/player.gd",
              "locations/fields/event_trigger.gd", "locations/fields/field_object.gd", "locations/fields/chest.gd",
              "locations/fields/door.gd", "items/armour.gd", "items/weapon.gd", "combat/enemy.gd",
              "content/dsa/game_content.tres", "rules/dsa2/hero_classes/00_none.tres"}
## Wie ENTWICKLER, als Ordneranfang (Gesprächsthemen-Listen: Beschreibungen für den Editor)
ENTWICKLER_ORDNER = ("content/dsa/topics/", "locations/maps/")
DEUTSCH = re.compile(r"[äöüÄÖÜß]|\b(der|die|das|und|nicht|ist|mit|ein|eine|einen|Euch|Ihr|für|auf|von|zu|den|dem|des|"
                     r"kein|keine|wird|sind|noch|oder|aus|bei|nach|Held|Helden|Gruppe|Zauber|Gegenstand|Tag|Tage|"
                     r"Stunden|Minuten|Seite|Zurück|Weiter|Abbrechen|Speichern|Laden|Neu|Ende|du|dein|deine|ab|im|am|als|wie|wenn|"
                     r"beim|vom|zum|zur|bis|Unzen|Heller|Silber|Dukaten|Stufe|Wert|Probe|Kampf|Waffe|Talent|Ja|Nein|"
                     r"Runde|Runden|BP|LE|AE|Schaden|Gift|Krank|Rüstung|Leben)\b")
MEHRZAHL = {"en": "nplurals=2; plural=(n != 1);", "de": "nplurals=2; plural=(n != 1);",
            "fr": "nplurals=2; plural=(n > 1);", "es": "nplurals=2; plural=(n != 1);"}

STRING = r'"((?:[^"\\]|\\.)*)"'
SZENE = re.compile(r'^(text|tooltip_text|placeholder_text) = ' + STRING, re.M | re.S)
TR = re.compile(r'(?:\b(?:tr|atr)|\bI18n\.t)\(\s*' + STRING + r'(?:\s*,\s*' + STRING + r')?\s*\)')
TR_N = re.compile(r'\b(?:tr_n|atr_n)\(\s*' + STRING + r'\s*,\s*' + STRING + r'(?:\s*,[^,)]*)(?:\s*,\s*' + STRING
                  + r')?\s*\)')
KONSTANTE = re.compile(r'^const TEXT_[A-Z0-9_]*\s*(?::\s*\w+\s*)?:?=\s*' + STRING)
LISTE = re.compile(r'^const [A-Z0-9_]+\s*(?::[^=]*)?:?=\s*\[(.*)\]\s*#\s*TR\b')
## Mehrzeilige Liste bzw. Wörterbuch (Konstante oder @export-Variable, auch `PackedStringArray([`), Kommentar `# TR`
## hinter der öffnenden Klammer
BLOCK = re.compile(r'^(?:const [A-Z0-9_]+|(?:@export\w*(?:\([^)]*\))?\s+)?var \w+)\s*(?::[^=]*)?:?=\s*(?:Packed\w+Array\(\s*)?[\[{]\s*#\s*TR\b')
## Eine Zeile mit `# TR` am Ende: alle Texte der Zeile (z. B. `@export var tip := "…"  # TR`)
ZEILE_TR = re.compile(r'#\s*TR\s*$')
SCHLUESSEL = re.compile(r'[&^]' + STRING + r'|' + STRING + r'(?=\s*:)')
EIGENE_TEXTE = ("text", "title", "subtitle", "auto_success_text")


def unescape(text):
    return re.sub(r'\\(.)', lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), text)


def po_text(text):
    text = text.replace("\\", "\\\\").replace('"', '\\"').replace("\t", "\\t")
    if "\n" not in text:
        return '"%s"' % text
    teile = text.split("\n")
    zeilen = ['""'] + ['"%s\\n"' % t for t in teile[:-1]] + (['"%s"' % teile[-1]] if teile[-1] else [])
    return "\n".join(zeilen)


def nuetzlich(text):
    return bool(re.search(r"[A-Za-zÄÖÜäöüß]", text))


class Eintrag:
    def __init__(self, msgid, ctx="", plural=""):
        self.msgid, self.ctx, self.plural = msgid, ctx, plural
        self.orte, self.kommentare, self.msgstr, self.msgstr_n = [], [], "", {}
        self.fuzzy = False

    def schluessel(self):
        return (self.ctx, self.msgid)


def dateien():
    for wurzel, ordner, namen in os.walk(GODOT):
        ordner[:] = sorted(o for o in ordner if o not in ORDNER_AUS)
        for name in sorted(namen):
            if name.endswith((".gd", ".tscn", ".devt", ".dtlk")):
                pfad = os.path.join(wurzel, name)
                rel = os.path.relpath(pfad, GODOT).replace("\\", "/")
                if rel not in AUSGENOMMEN:
                    yield rel, pfad


## Eigene Datendateien mit angezeigtem Text (Pfad unter godot/ -> Funktion, die die Texte liefert)
def _zaubertooltips(daten):
    for schluessel, wert in daten.items():
        if isinstance(wert, dict):
            # "text_probe": Fassung einer Regelvariante (Blitz mit Zauberprobe, A101), "text_fight": Transversalis im Kampf
            # (A97)
            for feld in ("text", "text_probe", "text_fight", "text_strong", "text_ghost"):
                if isinstance(wert.get(feld), str):
                    yield wert[feld]


def _credits(daten):
    yield daten.get("title", "")
    for abschnitt in daten.get("sections", []):
        yield abschnitt.get("title", "")
        for zeile in abschnitt.get("lines", []):
            yield from zeile.split("|")


def _eselsuche(daten):
    for ausgang in ("found", "lost"):
        for wetter in daten.get(ausgang, {}).values():
            for texte in wetter.values():
                yield from texte


def _eigene_themen(daten):
    for thema in daten.get("topics", []):
        yield thema["name"]
        yield from thema.get("questions", [])
        for gruppe in ("answers", "people"):
            for texte in thema.get(gruppe, {}).values():
                yield from texte


JSON_TEXTE = {"data/texts/pack_donkey_flight.json": _eselsuche,
              "data/dsa/dialogs/own_topics.json": _eigene_themen, "data/texts/spell_descriptions.json": _zaubertooltips, "data/credits_port.json": _credits}


def sammeln():
    eintraege = {}

    def dazu(msgid, rel, zeile, ctx="", plural="", kommentar=""):
        if not nuetzlich(msgid):
            return
        e = eintraege.setdefault((ctx, msgid), Eintrag(msgid, ctx, plural))
        e.orte.append("%s:%d" % (rel, zeile))
        if kommentar and kommentar not in e.kommentare:
            e.kommentare.append(kommentar)

    for rel, liefere in JSON_TEXTE.items():
        inhalt = open(os.path.join(GODOT, rel), encoding="utf-8").read()
        for text in liefere(json.loads(inhalt)):
            pos = inhalt.find(json.dumps(text, ensure_ascii=False)[1:-1])
            dazu(text, rel, inhalt.count("\n", 0, pos) + 1 if pos >= 0 else 0)
    # Namen der eigenen Gegnerarten (übersetzt in Enemy.localized_name)
    for name in sorted(os.listdir(os.path.join(GODOT, "combat", "enemies"))):
        if name.endswith(".tres"):
            rel = "combat/enemies/" + name
            for nr, zeile in enumerate(open(os.path.join(GODOT, rel), encoding="utf-8"), 1):
                m = re.match(r'display_name = "(.+)"', zeile)
                if m:
                    dazu(m.group(1), rel, nr)
    for rel, pfad in dateien():
        inhalt = open(pfad, encoding="utf-8").read()
        if rel.endswith((".devt", ".dtlk")):
            for text in ereignis_texte(json.loads(inhalt)):
                pos = inhalt.find(json.dumps(text, ensure_ascii=False))
                zeile = inhalt.count("\n", 0, pos) + 1 if pos >= 0 else 0
                bisher = eintraege.get(("", text))
                if not (bisher and "%s:%d" % (rel, zeile) in bisher.orte):
                    dazu(text, rel, zeile)
            continue
        if rel.endswith(".tscn"):
            for m in SZENE.finditer(inhalt):
                dazu(unescape(m.group(2)), rel, inhalt.count("\n", 0, m.start()) + 1)
            continue
        zeilen = inhalt.split("\n")
        im_block = False
        for i, zeile in enumerate(zeilen):
            if "NO_TRANSLATE" in zeile:
                continue
            if im_block:
                # mehrzeiliges Wörterbuch/Liste mit `# TR`: alle Texte außer Schlüsseln, ohne Kommentarzeilen; endet an
                # der Zeile, die die Klammer schließt (auch hinter dem letzten Element)
                if not zeile.lstrip().startswith("#"):
                    code = zeile.split(" #")[0]
                    for s in re.finditer(STRING, SCHLUESSEL.sub("", code)):
                        dazu(unescape(s.group(1)), rel, i + 1)
                    tiefe += klammern(code)
                if tiefe <= 0:
                    im_block = False
                continue
            if BLOCK.match(zeile):
                im_block = True
                tiefe = klammern(zeile.split(" #")[0])
                continue
            kommentar = ""
            for z in (zeile, zeilen[i - 1] if i else ""):
                k = re.search(r"#\s*TRANSLATORS:\s*(.*)", z)
                if k:
                    kommentar = k.group(1).strip()
            for m in TR_N.finditer(zeile):
                dazu(unescape(m.group(1)), rel, i + 1, unescape(m.group(3) or ""), unescape(m.group(2)), kommentar)
            for m in TR.finditer(zeile):
                dazu(unescape(m.group(1)), rel, i + 1, unescape(m.group(2) or ""), kommentar=kommentar)
            m = KONSTANTE.match(zeile)
            if m:
                dazu(unescape(m.group(1)), rel, i + 1, kommentar=kommentar)
            m = LISTE.match(zeile)
            if m:
                for s in re.finditer(STRING, m.group(1)):
                    dazu(unescape(s.group(1)), rel, i + 1, kommentar=kommentar)
            elif ZEILE_TR.search(zeile) and not KONSTANTE.match(zeile):
                for s in re.finditer(STRING, SCHLUESSEL.sub("", zeile.split(" #")[0])):
                    dazu(unescape(s.group(1)), rel, i + 1, kommentar=kommentar)
    return eintraege


def klammern(code):
    """Öffnende minus schließende Klammern ([ {) außerhalb von Texten"""
    ohne = re.sub(STRING, "", code)
    return ohne.count("[") + ohne.count("{") - ohne.count("]") - ohne.count("}")


def ereignis_texte(daten):
    """Eigene, angezeigte Texte einer Ereignis- oder Gesprächsdatei (Knoten und Antworten), in Dateireihenfolge."""
    for ereignis in (daten.get("events") or []) + (daten.get("dialogs") or []):
        for knoten in (ereignis.get("nodes") or {}).values():
            if not isinstance(knoten, dict):
                continue
            if knoten.get("type") != "comment":
                for schluessel in EIGENE_TEXTE:
                    if isinstance(knoten.get(schluessel), str) and not knoten.get(schluessel + "_ref"):
                        yield knoten[schluessel]
            for option in knoten.get("options") or []:
                if isinstance(option, dict) and isinstance(option.get("text"), str) and not option.get("text_ref"):
                    yield option["text"]


def schreibe(pfad, eintraege, kopf, veraltet=()):
    zeilen = ['msgid ""', 'msgstr ""'] + ['"%s\\n"' % k for k in kopf] + [""]
    for e in sorted(eintraege, key=lambda e: (e.orte[0] if e.orte else "~", e.ctx, e.msgid)):
        zeilen += ["#. " + k for k in e.kommentare]
        zeilen += ["#: " + o for o in e.orte]
        if e.fuzzy:
            zeilen.append("#, fuzzy")
        if e.ctx:
            zeilen.append("msgctxt " + po_text(e.ctx))
        zeilen.append("msgid " + po_text(e.msgid))
        if e.plural:
            zeilen.append("msgid_plural " + po_text(e.plural))
            for n in range(max(2, len(e.msgstr_n))):
                zeilen.append("msgstr[%d] %s" % (n, po_text(e.msgstr_n.get(n, ""))))
        else:
            zeilen.append("msgstr " + po_text(e.msgstr))
        zeilen.append("")
    for e in veraltet:
        if e.ctx:
            zeilen.append("#~ msgctxt " + po_text(e.ctx).replace("\n", "\n#~ "))
        zeilen.append("#~ msgid " + po_text(e.msgid).replace("\n", "\n#~ "))
        zeilen.append("#~ msgstr " + po_text(e.msgstr).replace("\n", "\n#~ "))
        zeilen.append("")
    os.makedirs(os.path.dirname(pfad), exist_ok=True)
    with open(pfad, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(zeilen))


def lesen(pfad):
    """Einträge einer PO-Datei (ohne Kopf und veraltete)."""
    eintraege, e, feld = {}, None, None

    def fertig():
        if e is not None and e.msgid:
            eintraege[e.schluessel()] = e

    def wert(s):
        return unescape(s.strip()[1:-1])

    if not os.path.exists(pfad):
        return eintraege
    for zeile in open(pfad, encoding="utf-8").read().split("\n") + [""]:
        if zeile.startswith("#~"):
            continue
        if not zeile.strip():
            fertig()
            e, feld = None, None
            continue
        if e is None:
            e = Eintrag("")
        if zeile.startswith("#,") and "fuzzy" in zeile:
            e.fuzzy = True
        elif zeile.startswith("#. "):
            e.kommentare.append(zeile[3:])
        elif zeile.startswith("#"):
            continue
        elif zeile.startswith("msgctxt "):
            feld, e.ctx = "ctx", wert(zeile[8:])
        elif zeile.startswith("msgid_plural "):
            feld, e.plural = "plural", wert(zeile[13:])
        elif zeile.startswith("msgid "):
            feld, e.msgid = "id", wert(zeile[6:])
        elif zeile.startswith("msgstr["):
            n = int(zeile[7:zeile.index("]")])
            feld = ("n", n)
            e.msgstr_n[n] = wert(zeile[zeile.index("]") + 1:])
        elif zeile.startswith("msgstr "):
            feld, e.msgstr = "str", wert(zeile[7:])
        elif zeile.startswith('"'):
            mehr = wert(zeile)
            if feld == "ctx":
                e.ctx += mehr
            elif feld == "id":
                e.msgid += mehr
            elif feld == "plural":
                e.plural += mehr
            elif feld == "str":
                e.msgstr += mehr
            elif isinstance(feld, tuple):
                e.msgstr_n[feld[1]] += mehr
    return eintraege


def kopf(sprache=""):
    k = ["Project-Id-Version: Sternenschweif - Neu erträumt", "MIME-Version: 1.0",
         "Content-Type: text/plain; charset=UTF-8", "Content-Transfer-Encoding: 8-bit"]
    if sprache:
        k += ["Language: %s" % sprache, "Plural-Forms: %s" % MEHRZAHL.get(sprache, "nplurals=2; plural=(n != 1);")]
    return k


def cmd_pot():
    eintraege = sammeln()
    schreibe(POT, eintraege.values(), kopf())
    print("geschrieben: %s (%d Texte)" % (os.path.relpath(POT, WURZEL), len(eintraege)))


def cmd_po(sprache):
    vorlage = lesen(POT)
    if not vorlage:
        sys.exit("Erst die Vorlage erzeugen: python tools/lokalisierung.py pot")
    pfad = os.path.join(LOCALE, sprache + ".po")
    alt = lesen(pfad)
    for schluessel, e in vorlage.items():
        bisher = alt.get(schluessel)
        if bisher is not None:
            e.msgstr, e.msgstr_n, e.fuzzy = bisher.msgstr, bisher.msgstr_n, bisher.fuzzy
        e.orte = []
    # Orte wieder aus der Vorlage (lesen() überspringt sie): neu sammeln
    frisch = sammeln()
    for schluessel, e in vorlage.items():
        e.orte = frisch[schluessel].orte if schluessel in frisch else []
    veraltet = [e for k, e in alt.items() if k not in vorlage and (e.msgstr or e.msgstr_n)]
    schreibe(pfad, vorlage.values(), kopf(sprache), veraltet)
    _eintragen(sprache)
    fehlend = sum(1 for e in vorlage.values() if not (e.msgstr or any(e.msgstr_n.values())))
    print("geschrieben: %s (%d Texte, %d noch nicht übersetzt, %d veraltet aufgehoben)"
          % (os.path.relpath(pfad, WURZEL), len(vorlage), fehlend, len(veraltet)))


def _eintragen(sprache):
    """Die Sprache in project.godot unter internationalization/locale/translations eintragen."""
    text = open(PROJEKT, encoding="utf-8").read()
    res = "res://locale/%s.po" % sprache
    m = re.search(r'^locale/translations=PackedStringArray\((.*)\)$', text, re.M)
    if m and res in m.group(1):
        return
    if m:
        neu = m.group(1) + (', ' if m.group(1).strip() else '') + '"%s"' % res
        text = text[:m.start(1)] + neu + text[m.end(1):]
    elif "[internationalization]" in text:
        text = text.replace("[internationalization]\n",
                            '[internationalization]\n\nlocale/translations=PackedStringArray("%s")\n' % res, 1)
    else:
        text = text.rstrip("\n") + '\n\n[internationalization]\n\nlocale/translations=PackedStringArray("%s")\n' % res
    # Rückfall auf die Quellsprache: sonst zeigt Godot für Deutsch (ohne eigene .po) die Texte des Standards „en“
    if "locale/fallback=" not in text:
        text = text.replace("[internationalization]\n\n", '[internationalization]\n\nlocale/fallback="de"\n', 1)
    open(PROJEKT, "w", encoding="utf-8", newline="\n").write(text)


PLATZHALTER = re.compile(r"%-?0?\d*l?[sdiuxXc]|\{[a-z_]+(?::[^{}]*)?\}|\[/?[a-z]+[^\]]*\]")
# Helden-Platzhalter mit Pronomen: das Pronomen ist sprachabhängig ({hero:each_hero_1:er} -> {hero:each_hero_1:he}),
# und eine Sprache braucht mehr oder weniger davon („catches himself“): bei {hero:…} zählt nur, welche Helden vorkommen
HELD_PRONOMEN = re.compile(r"^\{hero:([^:{}]+)(?::[^{}]*)?\}$")


def platzhalter(text):
    gefunden = PLATZHALTER.findall(text)
    helden = sorted({m.group(1) for m in map(HELD_PRONOMEN.match, gefunden) if m})
    return sorted(p for p in gefunden if not HELD_PRONOMEN.match(p)), helden


## Zeichen der Pixelschrift FONT.NVF (tools/ui_godot.py: ASCII, Umlaute, „ “ – — ×, dazu die eigenen Akzentbuchstaben
## und Zeichen aus tools/schrift_zusatz.py, G17.7); was eine Übersetzung darüber hinaus braucht, zeigt das Spiel als
## Kästchen
SCHRIFT = schrift_zusatz.zeichensatz(ui_godot.ZEICHEN + "".join(ui_godot.ZUSATZ) + "".join(ui_godot.EIGENE_GLYPHEN)) \
    | set("\n\t")


def cmd_pruefen():
    """Abnahme (G17.9, Exitcode 1 bei Funden): jeder Text aus Skripten und Szenen in jeder .po, übersetzt und nicht
    unsicher, gleiche Platzhalter, alle Zeichen in der Pixelschrift"""
    fehler = 0
    quellen = {e.msgid for e in sammeln().values()}
    for name in sorted(os.listdir(LOCALE)):
        if not name.endswith(".po"):
            continue
        eintraege = lesen(os.path.join(LOCALE, name))
        neu = sorted(quellen - {e.msgid for e in eintraege.values()})
        if neu:
            fehler += len(neu)
            print("%s: %d Texte aus dem Code fehlen in der Datei (python tools/lokalisierung.py pot, po %s), z. B. %r"
                  % (name, len(neu), name[:-3], neu[0][:60]))
        fehlend = 0
        for e in eintraege.values():
            uebersetzt = [e.msgstr] if not e.plural else list(e.msgstr_n.values())
            if not any(uebersetzt) or e.fuzzy:
                fehlend += 1
                continue
            soll = platzhalter(e.msgid)
            for t in uebersetzt:
                if t and platzhalter(t) != soll:
                    fehler += 1
                    print("%s: Platzhalter weichen ab: %r -> %r" % (name, e.msgid[:60], t[:60]))
                fremd = sorted({z for z in t if z not in SCHRIFT})
                if fremd:
                    fehler += 1
                    print("%s: Zeichen ohne Glyphe in der Pixelschrift %s: %r" % (name, "".join(fremd), t[:60]))
        print("%s: %d Texte, %d fehlen" % (name, len(eintraege), fehlend))
        fehler += fehlend
    sys.exit(1 if fehler else 0)


def cmd_deutsch():
    """Deutsche Textliterale, die nicht als msgid gesammelt werden (Exitcode 1 bei Funden)"""
    msgids = {e.msgid for e in sammeln().values()}
    # Talentnamen sind Schlüssel (Anzeige über NltTexts/GLOBLTXT), keine Anzeigetexte
    schluessel = {os.path.splitext(n)[0].split("_", 1)[1].replace("-", "/")
                  for n in os.listdir(os.path.join(GODOT, "rules", "dsa2", "talents")) if n.endswith(".tres")}
    funde = []
    for wurzel, ordner, namen in os.walk(GODOT):
        rel_ordner = os.path.relpath(wurzel, GODOT).replace("\\", "/")
        ordner[:] = [o for o in ordner if not (rel_ordner == "." and o in ORDNER_AUS)]
        for name in sorted(namen):
            if not name.endswith((".gd", ".tres")):
                continue
            rel = os.path.relpath(os.path.join(wurzel, name), GODOT).replace("\\", "/")
            if rel in AUSGENOMMEN or rel in ENTWICKLER or rel.startswith(ENTWICKLER_ORDNER):
                continue
            for nr, zeile in enumerate(open(os.path.join(wurzel, name), encoding="utf-8"), 1):
                roh = zeile.strip()
                if roh.startswith("#") or "NO_TRANSLATE" in zeile or roh.startswith("[gd_resource") \
                        or roh.startswith("@export_group") \
                        or roh.startswith("@export_subgroup"):
                    continue
                code = zeile.split(" #")[0] if name.endswith(".gd") else zeile
                if re.search(r"\b(push_error|push_warning|print|printerr|print_debug|assert|note|CampLog\.\w+|log_state)\(", code):
                    continue
                for m in re.finditer(r'(&?)' + STRING + r'(\s*:(?!=))?', code):
                    text = unescape(m.group(2))
                    if m.group(1) or m.group(3) or len(text) < 3 or text in msgids or text in schluessel \
                            or not DEUTSCH.search(text):
                        continue
                    if re.match(r"^(res|user)://", text):
                        continue
                    funde.append((rel, nr, text))
    for rel, nr, text in funde:
        print("%s:%d  %s" % (rel, nr, text.replace("\n", " ")[:110]))
    print("%d deutsche Texte ohne Übersetzung" % len(funde))
    return 1 if funde else 0


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in ("pot", "po", "pruefen", "deutsch"):
        sys.exit(__doc__)
    if sys.argv[1] == "pot":
        cmd_pot()
    elif sys.argv[1] == "po":
        if len(sys.argv) < 3:
            sys.exit("Sprache fehlt, z. B.: python tools/lokalisierung.py po en")
        cmd_po(sys.argv[2])
    elif sys.argv[1] == "deutsch":
        sys.exit(cmd_deutsch())
    else:
        cmd_pruefen()


if __name__ == "__main__":
    main()
