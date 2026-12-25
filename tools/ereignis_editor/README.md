# Mireth-Editor (`.evt`, `.devt`, `.tlk`, `.dtlk`, `.jtx`, `.jnc`)

> **Hinweis:** Der Editor wird für zwei Projekte genutzt: für diesen Port (Modus **DSA**, `.devt`/`.dtlk`) und für ein
> eigenes, davon unabhängiges Spiel (Modus **Mireth**, `.evt`/`.tlk`/`.jtx`/`.jnc`). Dessen Inhalte gehören nicht zu
> diesem Repository; für den Port zählt nur der DSA-Modus.

Visueller Editor mit drei Reitern, im Browser, ein kleiner lokaler Python-Server
liest und schreibt die Dateien:

| Reiter | Dateien | Inhalt |
|---|---|---|
| **Ereignisse** | `godot/data/events/*.evt` (Mireth), `godot/data/dsa/events/*.devt` (DSA) | Entscheidungsbäume (Zufalls- und feste Ereignisse, CYOA) – dieses Dokument |
| **Ereignisse** (Gespräche) | `godot/data/dialogs/*.tlk` (Mireth), `godot/data/dsa/dialogs/*.dtlk` (DSA) | Gespräche mit Stichwörtern und Adventure-Antworten – gleicher Reiter, siehe [Gespräche](#gespräche-tlk-dtlk) |
| **Weggabelungs-Texte** | `godot/data/junctions/*.jtx` | Textbausteine, Wegarten, Ziele; Abdeckungsmatrix, Kuratieren, Vorschau |
| **Weggabelungen** | `godot/data/junctions/*.jnc` | Kreuzungen: Wegwinkel am Kompass, Wegarten, Ziele, Schilder, feste Haupttexte |

Die Weggabelungs-Reiter sind unten unter [Weggabelungen](#weggabelungen) beschrieben;
Platzhalter und Begriffe erklärt `tools/weggabelungen/PLATZHALTER.md`.

```
python tools/ereignis_editor/server.py
```

Öffnet `http://127.0.0.1:8765/`. Bei jedem Speichern landet eine Sicherung in
`tools/ereignis_editor/_backup/` (nicht in Git, die letzten 20 je Datei).

## Zwei Regelwerke: DSA und Mireth

**Die Datei wählt den Modus**
(Kennung `format`); das Abzeichen links in der Leiste zeigt ihn an. Je Modus gibt
es eigene Wortlisten, Probenarten, Bedingungen und Auswirkungen (`web/js/rules.js`).

| | DSA (Nachbau Nordlandtrilogie) | Mireth (eigenes Spiel) |
|---|---|---|
| Kennung, Endung, Ordner | `nlt.events` v1, `.devt`, `godot/data/dsa/events/` | `mireth.events` v2, `.evt`, `godot/data/events/` |
| Gespräche | `nlt.dialogs` v1, `.dtlk`, `godot/data/dsa/dialogs/` | `mireth.dialogs` v1, `.tlk`, `godot/data/dialogs/` |
| Stichwörter | 84 Themen des Originals (`vocab/dsa/topics.json` aus `TOPICS.TOP`) | `vocab/mireth/topics.json` (von Hand) + `topics_custom.json` („+ neu“) |
| Wortlisten | `vocab/dsa/` (`build_vocab.py`) | `vocab/mireth/` (`build_vocab_mireth.py`) |
| Proben | Eigenschaft, Talent (Index), Zauber, Kampfwert, **negative Eigenschaft** (Ausgänge `succumb`/`resist`); Zuschlag Magieresistenz (`add_mr`) | Eigenschaft (ZÄH neu, SCH ohne Probe), Talent (Text-ID), Zauber (vorerst DSA-Index), Kampfwert, **gegen die eigene Natur** (`ocean_against`, `direction: high/low`); `ocean_modifier` auf Talentproben |
| Modifikator | ganze Zahlen (W20) | Schritte von 5 (W100) |
| Weltwerte | Tageszeit, Wetterstufe, Jahreszeit, Landschaft, Monat, Ort | Tageszeit, Wetter, Temperatur, Jahreszeit, Wind, Biom, Schnee |
| eigene Bedingungen | Heldentyp | Maß, Ernährungsstufe, Nässe, Kniff, Qualitätsstufe einer Probe, Klasse, Volk |
| eigene Auswirkungen | LE, AE | LE, Ausdauer, Astralpunkte, Müdigkeit, Verwahrlosung, Kälte, Maß, Nässe, Kniff erhalten/verlieren |
| Texte | eigener Text **oder Verweis auf den Originaltext** (`text_ref`, siehe unten) | eigener Text |
| Weggabelungen | – (Kompassrose aus dem Wegenetz) | Reiter „Weggabelungs-Texte“/„Weggabelungen“ |

**Umwandeln.** „Umwandeln …“ wandelt die ganze Datei ins andere Regelwerk um und
öffnet das Ergebnis als neue, ungespeicherte Datei (die alte bleibt). Grundlage ist
`vocab/konvertierung.json` (Modifikator × 5, Eigenschaften, Talente nach
`MIRETH_REGELSYSTEM.md` §16, Kampfwerte, Gegenstände, Item-Typen/-Gruppen, Zustände,
Weltwerte). Was sich nicht übersetzen lässt, wird **„?“** und der Knoten **violett**
(`"unconverted": true`, Begründung in `unconverted_notes`, Fehler in der Fehlerliste).
Der Originalwert bleibt erhalten (`foreign: {"dsa": …}` am Knoten bzw. am ersetzten
Objekt, `foreign_item` an Item-Abfragen) – die Rückumwandlung stellt ihn wieder her,
Hin- und Rückweg sind verlustfrei. Im Eigenschaftsfenster zeigt ein violetter Kasten
die offenen Punkte; „Erledigt“ entfernt die Markierung, sobald ein gültiger Wert
eingetragen ist.

**Altformat.** Dateien `mireth.events` Version 1 (Mischform: DSA-Werte mit Mireth-Welt
und OCEAN) hebt der Editor beim Öffnen automatisch auf Version 2. Für mehrere Dateien
gibt es das Werkzeug (gleiche Logik, Node):

```bash
node tools/ereignis_editor/convert_cli.mjs godot/data/events/*.evt --in-place --report bericht.md
```

```bash
node tools/ereignis_editor/convert_cli.mjs datei.evt --to dsa --out ordner
```

**Originaltexte (nur DSA).** Ein Text, eine Antwort oder ein Tagebucheintrag darf statt
Wortlaut `"text_ref": [{"file": "BLUT1.LTX", "index": 14}, …]` tragen (mehrere Verweise
werden hintereinandergehängt). `"text_args": ["{hero:hidden_check_1}", …]` füllt die
`%s` des Originaltexts der Reihe nach. Der Editor zeigt den Text aus `extracted/STAR/LTX`
(Server `/api/ltx`), die Datei enthält ihn nie – so dürfen `.devt`-Dateien ins Repo
(Arbeitsregel 2). Godot löst die Verweise im Spiel aus den exportierten Daten auf.

## Bedienung

| Aktion | So geht's |
|---|---|
| Ansicht verschieben | Linksklick halten und ziehen (überall) |
| Zoomen | Mausrad (um den Mauszeiger) |
| Alles einpassen | `F`, Doppelklick auf freie Fläche oder „Einpassen“ |
| Knoten bearbeiten | anklicken → rechts im Eigenschaftsfenster |
| Neuer Knoten | Rechtsklick auf freie Fläche |
| Verbinden | vom Ausgang (Punkt am unteren Rand) auf einen Knoten ziehen |
| Neuen Knoten anhängen | vom Ausgang ins Leere ziehen → Typ wählen (am Rand scrollt die Fläche mit) |
| Knoten dazwischen einfügen | Kreis in der Mitte einer Verbindung anklicken (erscheint beim Überfahren und an den Verbindungen des gewählten Knotens) |
| Verbindung lösen | Rechtsklick auf den Ausgang (oder im Eigenschaftsfenster „— (Ende)“) |
| Knoten löschen/duplizieren | Rechtsklick auf den Knoten, `Entf`, oder Knöpfe im Eigenschaftsfenster |
| Rückgängig/Wiederholen | `Strg+Z` / `Strg+Y` |
| Speichern | `Strg+S` |
| Fehler finden | Fehlerzahl unten anklicken: springt nacheinander zu allen Fehlern (dann Hinweisen), zoomt heran und lässt den Knoten aufblinken; „Liste“ klappt alle auf, ein Eintrag springt zum Knoten |
| Suchen | Suchfeld (`Strg+F`): sucht in ID, Typ und allen Texten (auch Item-Namen, Flags, Voraussetzungen), mehrere Wörter = alle müssen vorkommen. Treffer bekommen einen Rahmen; `Enter`/`Umschalt+Enter` springt zum nächsten/vorigen, auch in andere Ereignisse der Datei |
| Enden / Vorgänger / TODO | Schalter „Enden“: alle Knoten, an denen das Ereignis enden kann (Ende-Knoten und offene Ausgänge ohne Rückfall-Regel); „Vorgänger“: alle Knoten, die zum gewählten Knoten führen können; „TODO“: Knoten mit TODO-Häkchen (oben im Eigenschaftsfenster, mit optionaler Notiz `todo_note`) und Notizen, deren Text „TODO“ enthält. Trifft mehreres zu, wird der Knoten schräg gestreift |
| Ereignis kopieren | „Kopieren nach …“: kopiert das Ereignis als neues Ereignis in eine andere `.evt`-Datei (neue ID dort; Flags mit dem alten Präfix werden auf Wunsch umbenannt; bei anderer Kategorie wird der Start-Knoten angepasst) |
| Farben | „Farben …“: Hervorhebungen, Ausgänge und Knotengruppen; gespeichert in `editor_settings.json` |
| Neuer Gegenstand | im Item-Feld „+ neu“ – landet in `vocab/<modus>/items_custom.json`; DSA: Zahl ab 1000, Mireth: Text-ID (aus dem Namen oder frei gewählt) |
| Flags | Neue Flags beginnen mit `random_ueberland_<nr>_` (bzw. `random_lokal_`, `fest_`), löschbar. Vorschläge nur aus dem eigenen Ereignis; kommt ein Flag in einem anderen Ereignis vor, steht das rot darunter (Quelle: `flags.json` im Ordner des Regelwerks, wird beim Speichern erneuert) |
| Übersicht | Knopf „Übersicht“: Verteilung nach Kategorie, Biom (mit Summe der Auslösechancen), Ort, Wetter, Temperatur, Tageszeit, Jahreszeit; Proben und Voraussetzungen je Eigenschaft/Talent/Zauber/OCEAN; Erwähnungen der Gefährten – für diese Datei oder alle. Zeile anklicken springt zum Ereignis |

Das Layout ist automatisch (von oben nach unten); Positionen werden nicht gespeichert.

## Sprache der Oberfläche (G17.6)

Rechts in der Reiterleiste wählt man Deutsch oder English (gemerkt im Browser, die Seite lädt neu). Die Texte der
Oberfläche stehen im Quelltext des Editors als `$t('deutscher Text')` bzw. `$t('… {0} …', wert)` (`web/js/i18n.js`); der deutsche Text
ist der Schlüssel, jede weitere Sprache eine Datei `web/i18n/<code>.json`. Nach Änderungen an Texten:

```
python tools/ereignis_editor/i18n.py            # en.json anpassen (neue Texte leer, weggefallene raus)
python tools/ereignis_editor/i18n.py --pruefen  # fehlende Übersetzungen, andere Platzhalter: Exitcode 1
```

Neue Anzeigetexte also immer in `$t(…)` schreiben, ganze Sätze mit `{0}` statt zusammengesetzter Stücke. Nicht
übersetzt werden Spielinhalte: die Texte der Dateien, die deutsche Grammatik der Weggabelungen (`textcore.js`) und die
Ortsangaben von `convert.js`, die als Schlüssel in den Rückumwandlungsdaten stehen (`textField`).

**Wortlisten und Originaltexte je Sprache.** In der englischen Oberfläche liefert der Server die DSA-Wortlisten mit
englischen Namen: `vocab/dsa/en/original.json` (aus den englischen Originaldaten, `python
tools/ereignis_editor/build_vocab_sprache.py --de CD/1/DATA/STAR.DAT --andere gamedata_eng/DATA/STAR.DAT`) und
`vocab/dsa/en/eigen.json` (eigene Beschriftungen von Hand, gewinnt). Die Vorschau der Originaltexte (`text_ref`) liest
die `STAR.DAT` der gewählten Sprache, wenn sie im Repo-Ordner liegt (Spracherkennung wie `tools/quellen.py`), sonst
`extracted/`. Die Mireth-Wortlisten bleiben deutsch (Mireth-Inhalte sind zurückgestellt, Fahrplan G17.5).

## Wortlisten (`vocab/dsa/`, `vocab/mireth/`)

Je Regelwerk ein Ordner; der Server liefert sie über `/api/vocab?mode=dsa|mireth`.
Beide Skripte überschreiben vorhandene Dateien nur mit `--force` (danach von Hand
pflegbar); `items_custom.json` (im Editor angelegte Gegenstände) wird nie überschrieben.

- **DSA** (`python tools/ereignis_editor/build_vocab.py`, aus den DSA-Referenzdaten):
  Eigenschaften, negative Eigenschaften (`negative.json`), Talente/Zauber (Index als
  Zahl), Kampfwerte, Items 1–352 (Typ/Subtyp, Gruppen), Heldenwerte (`character.json`),
  Welt (Tageszeit, Wetterstufe, Jahreszeit, Landschaft, Monat, Götter, Orte, Heldentypen),
  NPCs und Zustände/Krankheiten/Gifte mit sprechenden IDs, Gesprächsthemen (`topics.json` aus `extracted/STAR/TOP/TOPICS.TOP`).
- **Mireth** (`python tools/ereignis_editor/build_vocab_mireth.py`, aus
  `docs/mireth/charaktere/`): Eigenschaften, OCEAN mit Spielnamen, 53 Talente (Text-IDs,
  `trained_only`), Waffentalente und Kampfwerte, Heldenwerte, Überlebenswerte, Nässe,
  Ernährungsstufen, Maß-Stufen, Kniffe, Klassen, Völker (`character.json`), Gegenstände
  aus `gegenstaende_v1.json` plus Pflanzen, Zutaten, Tränke, Gifte und Elixiere aus
  `MIRETH_KRANKHEITEN_GIFTE_PFLANZEN.md`, Zustände mit den 15 Krankheiten und 12 Giften.
  `world.json` (Biome, Wetter …) und `topics.json` (Stichwörter) werden von Hand gepflegt.
- Eigene Stichwörter (im Editor „+ neu“) landen in `topics_custom.json` des Regelwerks (wie `items_custom.json` nie überschrieben).
- **Stichwörter mit Schalter** (nur DSA, zuerst „Esel“, A127): `godot/data/dsa/dialogs/own_topics.json`, gelesen vom Spiel
  (`events/own_topics.gd`) und vom Editor. Je Thema `id`, `name`, `rule_option`/`rule_value` (nur wenn die Regeloption diesen Wert
  hat), `rule_label` (Anzeige), `questions`, `excluded` (Gespräche ohne das Thema), `answers` nach Rolle des Gesprächspartners
  (`priest`, `innkeeper`, `tavern_host`, `guest`, `smith`, `healer`, `shop`, `shop_weapons`, `shop_herbs`, `market_general`,
  `market_other`, `depot`, `brothel`, `dwarf`, `traveller`, `town`) und `people` nach Gespräch. Das Spiel bietet das Thema in jedem
  Gespräch mit Fragemenü an. Wer einer Person einen ganzen Zweig geben will, nimmt das Stichwort im Knoten „Stichwörter“ auf
  („nur mit Schalter“ steht dabei) und verbindet seinen Ausgang; der geht vor. Einzelne Antworten oder Stichwörter lassen sich
  außerdem überall mit der Bedingung „Regelvariante“ an einen Schalter binden.
- `vocab/konvertierung.json`: Zuordnungen für „Umwandeln“ (siehe oben).

---

## Dateiformat

Intern JSON, Endung `.evt` (Kennung `"format": "mireth.events"`, Version 2) bzw.
`.devt` (`"nlt.events"`, Version 1). Eine Datei enthält **eine Kategorie**.
Schlüssel englisch, Texte deutsch. Was nur in einem Regelwerk gilt, ist unten markiert.

```json
{
 "format": "mireth.events", "version": 2,
 "category": "overland_random",
 "id_prefix": "ueberlandreise_random",
 "next_event_number": 4,
 "events": [ { "id": "ueberlandreise_random.001", "title": "…", "notes": "…",
               "next_ids": {"text": 4, "mc": 1}, "nodes": { "start": {…}, "text_1": {…} } } ]
}
```

- **IDs vergibt der Editor**: Ereignis `<id_prefix>.<nnn>`, Knoten `<typ>_<n>`.
  Zähler (`next_event_number`, `next_ids`) werden nie zurückgesetzt, gelöschte
  Nummern also nicht wiederverwendet – Spielstände und Flags bleiben gültig.
- Jeder Knoten: `"type"`, typabhängige Felder, `"next": {"<ausgang>": "<knoten-id>"}`.
- Ein **nicht verbundener Ausgang beendet das Ereignis** – außer bei den Rückfall-Regeln unten.

### Kategorien und Start-Knoten

| Kategorie | Start-Knoten |
|---|---|
| `static` | `repeat` |
| `local_random` (3D, Stadt/Dungeon) | `repeat`, `trigger` |
| `camp_night` (Lager-Nachtereignis, Wildnis) | `repeat` (meist `once`), `camp_phase` (`night`: nächtlicher Besucher, `morning`: nach dem Aufwachen), `routes` (Lagerstrecken: nur wenn die Gruppe an einem dieser Abschnitte lagert; Godot setzt je Strecke einen Marker „L:“), `routes_not` |
| `overland_random` | `repeat`, `trigger`; DSA zusätzlich `landscapes`, `routes`, `routes_not` (Zuordnung zu den Strecken, Godot setzt je Strecke einen Marker); Mireth zusätzlich `location`, `biome`, `biome_not`, `weather`, `temperature`, `wind`, `routes`, `routes_not` |

- `repeat`: `once` (einmalig) | `always`
- `clock` (alle Kategorien): Zeit- bzw. Merkerauslöser – `{"at": "08:00"}` täglich, wenn die Spielzeit diese Uhrzeit überschreitet
  (`"00:00"` = Tageswechsel), `{"every_minutes": n}` alle n Spielminuten (nach Schlafen oder Rasten so oft, wie Takte vergangen
  sind, höchstens 288), `{"flag": Merker, "op": "==", "value": n}` sobald sich der Merker so ändert; dazu `per_hero: true`
  (einmal je verfügbarem Helden, Auswahl „auslösender Held“) und `outside: true` (erst, wenn die Gruppe draußen in der Ansicht
  ist). Godot (`EventClockSystem`) startet das Ereignis überall, sobald kein Fenster offen ist; Ort und Voraussetzungen prüft
  das Ereignis selbst (Bedingungen). Beispiele: das 8-Uhr-Signal Lowangens (`lowangen.LW-8Uhr`), Tageswechsel und Stundentakt
  (`gemein.Tageswechsel`, `gemein.Stundentakt`), der gebannte Poltergeist (`phextempel.PT16-Bann`).
- `trigger`: `{"chance": 0–100 | null, "hidden_check": <verdeckte Probe> | null, "fire_on": "success" | "failure"}` – erst wird die Chance gewürfelt, dann (falls gesetzt) die verdeckte Probe.
- `location`: `any` | `route` | `junction` (Weggabelungs-Ereignisse sind Überland-Ereignisse mit `junction`).
- Wo genau ein festes/3D-Ereignis liegt oder für welche Stadt eine Datei gilt, legt **Godot** fest, nicht die Datei.
  DSA: `where` (Freitext, nur Doku) beschreibt den Auslöser des Originals, z. B. „Feldwechsel auf (4,16)“.

### Gemeinsame Bausteine

**Probe** `{"kind": …, "id": …, "modifier": 0}` – `modifier` positiv = erschwert.
`kind`: DSA `attribute|skill|spell|combat|negative`, Mireth `attribute|skill|spell|combat|ocean_against`
(mit `direction: high|low`). DSA optional `add_mr: true` (Magieresistenz als Zuschlag) und
`at_zero: true` (auch ein um genau einen Punkt verfehlter Wurf gelingt, Regelvariante A10),
Mireth optional `ocean_modifier: "<ocean-id>"` auf Talentproben.
Waffentalente sind keine Probe; stattdessen `combat` – DSA `at_<talent>`/`pa_<talent>`
(z. B. `at_swords`, `at_bows`), Mireth `attack_<talent>`/`parry_<talent>`/`ranged_<talent>`,
oder `*_equipped` für die ausgerüstete Waffe.
Bei `*_equipped` optional `require_groups: ["axe", "sword"]` – nur wählbar, wenn die
ausgerüstete Waffe zu einer der Gruppen gehört (ODER).

**Verdeckte Probe** (Knoten `hidden_check` und `trigger.hidden_check`):
`check`, `performer` (`all` | `best` | `worst` | `random_one` | `random_some` | `ref` mit `ref`: derselbe Held wie in einem früheren Knoten),
`select_by` (optional, anderer Wert für best/worst, auch negative Eigenschaften), `exclude_ref` (optional: nicht derselbe Held wie dort, dann der nächste),
`success_rule` (`all` | `any` | `count`, nur bei `all`/`random_some`; `count`: `{"what": "success|fail", "op": "<", "value": "party/2"}` – Zahl oder halbe Gruppe).

**Voraussetzung einer Antwort** (`mc.options[].requires`): `null` oder
`{"combine": "and|or", "conditions": [Bedingung, …]}`; bei `unavailable: disable`
zeigt Godot `unavailable_hint` als Tooltip der grauen Antwort.

**Bedingung** (`if.conditions[]`, `requires.conditions[]`), `kind`:
Weltwerte mit `values[]` (wahr wenn einer passt) – Mireth `time_of_day|weather|temperature|season|wind|biome`,
DSA `time_of_day|weather|season|landscape|month|location` ·
`snow_cover` (Mireth, `value`) · `stat` (`stat` mit `kind` auch `value` = Heldenwert wie `ap`/`le`/`level`, Mireth auch `ocean`/`survival`;
`who`: best/worst/any/all/**average**/**sum**, `op`, `value`) ·
`flag` (`flag`, `value`) · `counter` (`counter`, `op`, `value`) · `companion` (`companion`, `value`) ·
`status` (`status`, `who`: any/all/ref, `ref`, `value`) ·
Mireth: `measure`/`nutrition` (`who`, `op`, `value`), `wetness` (`values[]`), `trait` (`trait`, `value`),
`quality` (`ref` = Probenknoten, `op`, `value`: QS), `class`/`people` (`values[]`, `value`) · DSA: `class` ·
`equipped` (`mode`: `talent` (Kampftalent-ID) / `item` / `group`, `who`: `any`/`all`, `value`) – ausgerüstete Waffe ·
`item` (`query`, `value`, optional `hero_ref`: nur im Gepäck dieses Helden) · `money` / `party_size` (`op`, `value`; Geld DSA in Heller, Mireth in Pfennig) ·
DSA außerdem: `clock` (`from`, `to` als „HH:MM“, über Mitternacht erlaubt) · `travel_phase` / `travel_from` / `travel_heading` (Reiseteil) ·
`god_favor` (`god` 1–14, `op`, `value`) · `engine` (`name`, `args[]`, `value`: Abfrage einer Engine-Routine, siehe unten).
`topic` (`topic`, `value`: die Gruppe kennt das Stichwort) · `money`-Wert darf eine Formel sein (`50*party_size`).
`companion` mit `companion: any` (irgendein Begleiter, `except[]`: diese nicht) und `state` (`present` dabei, `available`
verfügbar, `alive` lebt, `unavailable` dabei, aber nicht verfügbar) · `stat` mit `who: refs` und `refs[]` (Summe der Helden
aus diesen Knoten; `value` darf Würfel enthalten, z. B. `33-1W5`) · `timer` (`timer`, `value`: läuft) · `field` (`fields`:
„10,0; 12,1-3“ – das Feld, das das Ereignis ausgelöst hat) · `given_item` (`ref` = Knoten „Item geben“, `item` bzw. `op`/`price`:
Wert in Heller) · `container` (`container`: `chest`/`stock`, `id`, `items[]`, `op`: `all`/`any_missing`) · `check_result` (`ref` =
Probenknoten, `what`: `all_failed`/`any_failed`/`all_passed`) · DSA: `forced_march` (`value`: Eilmarsch an), `movement`
(`values[]`: `forward`/`backward` – der letzte Schritt), `rule_option` (`option`: Schalter aus `RuleOptions`,
`value`: an = wie DSA2 – so lassen sich Ereignisvarianten wählen, z. B. A78/A78B mit A28).
`op`: `>=`, `<=`, `>`, `<`, `==`, `!=`.

**Item-Abfrage** `{"op": "any|all", "terms": [{"item": 121, "count": 1} | {"group": "axe", "count": 1} | {"type": "weapon", "subtype": "swords", "count": 1}]}`.
`count` darf eine Formel sein (`2*party_size+1`); `where: backpack` zählt nur die Rucksäcke. `magic: true/false` schränkt
jeden Abfrageteil auf (nicht) magische Gegenstände ein; ein Teil nur mit `magic` (ohne `item`/`type`/`group`) heißt „irgendein
(nicht) magischer Gegenstand“. Typ, Untertyp und Gruppen der Gegenstände liest Godot aus `godot/data/dsa/item_classes.json`
(schreibt `tools/dsa_ereignisse/erzeuge.py` aus `vocab/dsa/items.json`).

### Knotentypen

| Typ | Felder | Ausgänge |
|---|---|---|
| `start` | siehe oben | `out` |
| `text` | `text` oder (DSA) `text_ref`/`text_args`, `title_ref` (Fenstertitel), `image` (optional, `{"file", "index"}`; Bilder aus `tools/ereignisbilder_godot.py`), `image_position` (optional: `top_left` = Vorgabe wie DSA2, Text fließt rechts vorbei und darunter weiter; `top_right`; `top_center` = Bild über dem Text; Regeln in `docs/formate/EREIGNISFENSTER.md`) | `out` |
| `mc` | `options[]`: `id`, `text`/`text_ref`/`text_args`, `requires` (Bedingung/null), `unavailable` (`hide`/`disable`); `cancelable` (ESC/Rechtsklick erlaubt) | je Antwort ihre `id` (`o1`, `o2` …), bei `cancelable` zusätzlich `cancelled` |
| `random` | `mode`: `once` – `branches[]`: `id`, `percent` · `each_hero` – `percent` (Chance je Held) | once: je Zweig `b1` …, `else` (Rest bis 100 %) · each_hero: `hit`, `miss` (je Held, kehren zurück), `all_hit`, `all_miss`, `after` |
| `jump` | `event` (ID), optional `file` (Sprung in eine andere Datei), `return` (wie ein Unterprogramm: das Ziel läuft mit denselben Zählern, Helden und `tmp_`-Werten, ein Ende „erledigt“ dort kehrt zurück, Abbruch/Spielende beenden auch den Aufrufer) | – bzw. mit `return` `out` |
| `end` | `result`: `done` / `abort` / `game_over` | – |
| `hidden_check` | verdeckte Probe; `dice_position` (optional: `top_left` = Vorgabe, `top_right`, `bottom_left`, `bottom_right`: Ecke der 3D-Ansicht für den Hinweis „Verdeckte Probe“ bzw. das Würfelfenster; würfeln mehrere Helden, stehen alle Fenster zugleich neben- und untereinander); `display` (optional: `dice` = Vorgabe, `failed_notice` = keine Würfelfenster, nur ein Hinweis in der Ecke je Held, der nicht bestanden hat – „… hat die …-Probe nicht bestanden.“, bei schlechten Eigenschaften: erlegen ist; haben alle bestanden, nichts. Der Generator setzt es bei allen Proben aller Helden in Ereignissen, die beim Betreten eines Feldes auslösen: Wasser, Fallen); `auto_success` (optional, auch bei `check`, siehe unten) | `crit`, `success`, `fail`, mit `auto_success` dazu `auto`; bei `all`/`random_some` mit `success_rule` `all`/`count` nur `success`, `fail`; negative Eigenschaft: `succumb`, `resist` |
| `check` | `check`, `mode` (`single` / `multiple`: jeder Held einmal / `repeat`: Helden dürfen wiederholen), `max_heroes` (1–7, bei multiple), `max_attempts` (Zahl oder `null` = unbegrenzt, bei repeat), `modifier_step` (optional: Zuschlag je weiterem Versuch), `dice_position` (Ecke des Würfelfensters, wie bei `hidden_check`), `auto_success` (optional) | single: `crit`, `success`, `fail`, `cancelled` (mit `auto_success` dazu `auto`) · multiple/repeat: `on_fail`, `crit`, `success`, `all_failed`, `cancelled` |
| `select_hero` | `mode` (`first`/`best`/`worst` mit `by`/`random`/`choose`/`ref`/`nth` mit `index`/`last`/`trigger` = auslösender Held eines heldenweisen Zeitgebers), Filter (siehe unten), `or_first` (passt keiner: erster verfügbarer Held), `tries[]` (Filter der Reihe nach) | `out`, `none` |
| `each_hero` | Filter (siehe unten) – Für jeden passenden verfügbaren Helden in Gruppenreihenfolge | `each` (je Held, kehrt zurück), `after` |
| `if` | `combine` (`and`/`or`), `conditions[]` | `true`, `false` |
| `switch` | `dimension` – Mireth `time_of_day`/`weather`/`temperature`/`season`/`wind`, DSA `time_of_day`/`weather`/`season`/`landscape`/`month` | je Wert, `else` |
| `has_item` | `query` | `true`, `false` |
| `receive_item` | `item`, `count`, `hero_ref` (optional: zuerst an diesen Helden), `each` (jeder verfügbare Held bekommt die Anzahl), `slot` (DSA: jeder verfügbare Held legt ihn auf diesem Ausrüstungsplatz an), `sex` (`any`/`male`/`female`, mit `each`/`slot`) | `out`, `partial` (nicht alles hatte Platz; Rückfall `out`) |
| `item_effect` | `item` – der erste verfügbare Held mit dem Gegenstand benutzt ihn wie im Inventar | `out`, `not_found` |
| `identify_item` | `mode` (`choose` Spieler wählt Held und Gegenstand, `ref` Gegenstand aus Knoten, `hero` alles des Helden aus `ref`, `party` alles der Gruppe), `ref` – wie ein sicher gelungener Analüs (DSA: Akademie Lowangen), Magisches gilt danach als erkannt; Befund im Platzhalter `{identify_result}` | `out`, `cancelled` |
| `item_handover` | `accept` (Abfrage/null), `consume`, `consume_rejected`, `hero_ref` (aus dem Gepäck dieses Helden), DSA `ui_text_refs` (`hero`/`item`: Auswahlfragen) | `accepted`, `rejected`, `cancelled` |
| `remove_item` | `source` (`query`/`ref`/`filter`), `query`, `ref`, `count` (Zahl oder `all`), `hero_ref`; `filter` = alles, was passt: `{magic: any/magic/nonmagic, kinds: [food, armour, weapon, consumable, other], slots: all/body/backpack/hands, keep_slots[], keep_slots_female[], except_items[], keep_first_weapon (jeder behält seine erste Waffe samt passender Munition), keep_personal (persönliche Gegenstände bleiben),
chance_after_first (Prozent: das erste passende Stück der Gruppe geht immer, jedes weitere mit dieser Chance, je Platz ein Stück)}`, `all_heroes` (auch nicht verfügbare Helden); `to` (`destroy` = weg, `backpack`, `stock`/`chest` mit `to_id`) | `out`, `not_found` |
| `loot` | `stock` (Vorrat-ID), `persistent`, `items[]` (`item`, `count`), `dynamic` (wird im Spiel gefüllt, darf leer sein), DSA `ui_text_refs` | `out`, `empty` (nichts da; Rückfall `out`) |
| `set_flag` | `flag`, `value` (true = setzen, false = löschen) | `out` |
| `counter` | `counter` (Name), `op` (`add`/`set`), `value` (Zahl oder Formel), `min`/`max` (Grenzen), `hero_ref` (Heldenwerte der Formel sind die dieses Helden) | `out` |
| `timer` | `timer` (Name), `minutes` (Zahl oder Formel; 0 löscht) – Zeitgeber, läuft mit der Spielzeit ab; Abfrage mit der Bedingung `timer` | `out` |
| `effect` | `target` (`party`/`random_one`/`ref`/`companion`/`choose`), `ref`, `companion`, `choose_max`, `stat`, `amount` (Zahl, Würfel wie `-1W6+2`, `=15` setzt, Formel), `status` + `chance` (Zahl oder Formel), `value` (bei `stat: value`: `{kind, id}`), `limit`, `duration_hours`, `slot`/`chance`/`keep_personal`/`keep_items[]` (bei `item_destroy`), `god` (bei `god_favor`: 1–14, `birth`, `all`), `name`/`args[]` (bei `engine`), `split` (Geld/AP gleichmäßig verteilen), `trait` | `out` |
| `combat` | `enemies` (Mireth: Gegnergruppen-ID, DSA: Kampfnummer – der Inspector bietet alle Kampfszenen aus Godot an (`godot/combat/fights/**/fight_NNN_*.tscn`, Server `/api/fights`) und zeigt ihre Gegner; ohne Szene warnt die Prüfung), `can_flee` (sonst endet ein Fluchtweg am Brettrand), DSA: `fight_param` (Initiative der ersten Runde: 1 Gegner, 2 Helden zuerst, 3 Helden zuerst und Gegner in der ersten Runde AT −2 (A97, durchschaut), sonst wie die Szene), `enemy_count` (Formel), `outside_fight` (Kampf 171 außerhalb eines Dungeons: Brett dieser Kampfnummer, deren Gegner durch die der Gruppen ersetzt werden, ohne ihre Beute – A97, Vampir Praiodan), `replace_enemies` (MONSTER-Nummern statt der Gegner der Szene), `allies` (MONSTER-Nummern, kämpfen für die Helden), `allies_chained` (angekettet am Rand), `decor_place` ([[Name, x, y], …], feste Dekoration), `groups[]` (dynamischer Kampf 171 – Godot baut das Brett aus der Dungeonkarte um die Gruppe, `DynamicFight`; im Inspector ein
Formular je Gruppe; kommt keine Gruppe zustande, Ausgang `none` „kein Kampf“: `monster`, `count` (Zahl/Formel), `band` (0: 3–6, 1: 6–12, 2: 13+ Felder), `round` (Erscheinungsrunde), optional `chance` (%) und `roll` (gleiche Kennung = ein gemeinsamer Wurf; kommt keine Gruppe zustande, gibt es keinen Kampf)), `solo_ref` (nur der Held aus diesem Knoten kämpft) | `won`, `fled`, `lost`, `unseen` (unbemerkt, Rückfall `fled`); bei 171 auch `none` |
| `shop` | `shop` (Sortiment-ID; DSA auch `market:<stadt>:<stand>` – Marktstand von KVIRASIM bzw. GASHOK, Stand 1 Waffen, 2 Kräuter, 3 Gemischtes; `custom` = eigener Laden mit `kind` `general`/`weapons`/`herbs`, `threshold` Sortimentsschwelle, `markup`/`food_markup` Aufschlag %, `number`; A97 `fence` = Hehler `goods` (kauft Orkwaren und Schmuck), `weapons` (kauft Waffen), beide zum 1,5-fachen Preis ohne Angebot, oder `food` (verkauft `extra_items` zu `prices`, kauft Nahrung zu `food_price` Heller)) – `{value:Knoten}` = Ausgabe in Heller | `out`, `bought` (Geld ausgegeben; Rückfall `out`) |
| `hero_screen` | `ref` (leer = erster verfügbarer Held), `confirm` (danach „Habt Ihr alles erledigt?“, bei Nein wieder die Heldenansicht), `confirm_text` | `out` |
| `rest` | `mode` (`sleep`: `hours`, `quality` – alle schlafen wie in der Herberge; `camp`: Lager aufschlagen in Stadt/Dungeon, das Ereignis endet dort; Schlafbonus je Held aus dem Merker `camp_sleep_bonus`) | `out` (bei `camp` keiner) |
| `party` | `action` (`join`/`leave` mit `npc`; beim Verlassen auch `npc: any` = der Begleiter, wer es auch ist, mit `except[]`; `hero_leave` mit `ref` und `take_money`: Held verlässt die Gruppe dauerhaft; `hero_away` mit `ref` und `key`: vorübergehend – er
wartet mit seinem Geldanteil im Heldenpool, `{away:key}` = sein Name; `hero_return` mit `key` (leer = alle): zurück in die aktive Gruppe, wenn dort Platz ist; `mark` mit `key` und `value`: Merkmal der aktiven Gruppe setzen bzw. löschen, abzufragen mit der Bedingung `party_mark` {`mark`, `value`} – z. B. `poltergeist`, im Original ein Feld des Gruppenblocks) | `out` |
| `diary` | Tagebuch: `action` (`add` = eintragen, Standard; `remove` = alle Einträge mit `entry_id` löschen), `entry_id` (Kennung; leer = `<Ereignis-ID>.<Knoten-ID>`), `text` oder (DSA) `text_ref`/`text_args`. Datum und Ort setzt das Spiel | `out` |
| `dialog` | `dialog` (Gesprächs-ID aus den `.tlk`/`.dtlk`-Dateien, z. B. `lowangen.LOW48_1`), `partner` (nur Doku) | `out` |
| `travel_to` | `who` (`party` / `ref` – der Held wird eigene Gruppe), `ref`, `location` (leer = aktuelle Karte), `x`, `y` (Zahl oder Formel), `dir` (0–3 oder `null`), `special` (Sonderziel statt Feld) | `out` |
| `turn_back` | – Gruppe kehrt auf der Reise um | `out` |
| `face` | Blickrichtung: `mode` (`set` mit `dir` 0–3, `turn` um `dir` Vierteldrehungen, `random`) | `out` |
| `split_group` | „Gruppe teilen“: `who` (`ref` = Held aus Knoten `ref`, `unfit` = alle nicht verfügbaren Helden, `each` = jeder außer dem ersten einzeln), `with_guest` (der Gast geht mit), `keep_able` (nur, solange danach noch jemand in der Gruppe handeln kann), `move` mit `location`/`x`/`y`/`dir` (Ort der neuen Gruppe; `x`/`y` auch als Formel, z. B. `party_x`). Die aktive Gruppe bleibt die bisherige; ein folgendes `travel_to` mit `who: ref` versetzt die Gruppe des Helden (auch, wenn er allein war) | `out`, `not_split` (niemand abgespalten: allein, sechs Gruppen, Einschränkung; Rückfall `out`) |
| `join_groups` | „Gruppen vereinen“: alle Gruppen am selben Ort schließen sich der aktiven an; `field` mit `x`/`y`: auch die Gruppen auf diesem Feld (z. B. in einer Grube) | `out` |
| `move_groups` | „Gruppen versetzen“: `which` (`others` = die anderen, `all` = auch die aktive), `from` (Felder der aktuellen Karte: `x,y`, Bereiche `x,y1-y2`/`x1-x2,y`, getrennt mit `;`), Ziel `x`/`y` (Blick bleibt) | `out` |
| `enter_building` | `building` (Pfad der Gebäude-Ressource in Godot, z. B. `res://assets/nlt/data/buildings/inn/017 - Wegrast.tres`; Auswahlliste aus `/api/buildings`: die Gebäude des Originals und eigene in `godot/data/buildings/`, bei jedem Laden und Speichern neu gelesen) – „Gebäude betreten“: in der Stadt öffnet das Haus in der Erkundung und das Ereignis geht danach weiter; auf der Reise und im Lager wechselt das Spiel in den Modus „Gebäude“ und danach zurück (das Ereignis endet dort; Dörfer setzen vorher den Reisezustand 4, dann läuft ihr Punktereignis nach der Rückkehr erneut) | `out` |
| `map_change` | `location`, `x`, `y` (auch Bereiche „9-12“), `at: trigger` (statt `x`/`y`: das Feld, das das Ereignis ausgelöst hat), `change` (`tile`/`toggle` mit `value` „0x36/0x37“/`restore` = wie in der Kartenszene/`open`/`close`/`remove`/`walkable`/`blocked`), `value`, `from` (bei `tile`: nur wenn die Kachel im Block `from`…`from`+3 liegt, dann in derselben Drehung) – dauerhaft im Spielstand | `out` |
| `media` | Medien/Effekte: `kind` (`image`/`animation`/`sound`/`speech`/`music`, `file`, `index`; `video` mit `file` (FLI-Name der CD, `tools/video_godot.py`), `speech[]` (Sprachproben nacheinander), `subtitle_ref`/`subtitle`, `cues[]` (Sätze zu festen Zeiten: `at` in Sekunden, `speech`, `text_ref`/`text`, stehen unter dem Bild); `fade_out`/`fade_in` mit `seconds` (Schwarzblende, bleibt bis zum Einblenden); `field_animation` mit `x`/`y` bzw. `at: trigger` (3D-Animation des Modells, z. B. Türflügel); `hero_bar` (Reisekarte: Portraits bis zum Ende des Ereignisses); `animation` mit `file`: `.ACE` läuft im nächsten Textfenster im
Kreis (`index` = Gruppe der Datei, `tools/ace_godot.py`), `.BOB` steht als Gebäudebild über der 3D-Ansicht bis zum Ende des
Ereignisses (`seconds`: so lange frei zu sehen, bevor der nächste Text kommt; `scene: true`: bildfüllend, Texte und Antworten stehen darunter, `EventScene`); `view_spin` mit `seconds`: die 3D-Ansicht dreht sich einmal (Wirbel)) | `out` |
| `godot_scene` | `scene` (`res://….tscn`; die Szene meldet ihr Ende mit dem Signal `finished(result)`), `counter` (Ergebnis) – z. B. das Aufdeckspiel `res://locations/minigames/MemoryGame.tscn` | `out` |
| `wait` | `seconds` – Echtzeit | `timeout`, `interrupt` (Spieler unterbricht) |
| `input_number` | `counter`, `min`, `max` (Formel, z. B. `money/100`), Text | `out`, `cancelled` |
| `input_text` | `answers[]`, `match` (`exact` / `prefix`: Eingabe beginnt mit einer Antwort), `attempts` (Versuche), `max_length`, Text – Groß-/Kleinschreibung egal | `correct`, `wrong`, `cancelled` |
| `comment` | `text` (Notiz im Editor; Godot geht einfach weiter) | `out` |
| `sequence` | Der Reihe nach: `branches[]` (`id`, optional `stay`: rückt nicht weiter), `after_last` (`repeat_last` / `loop`) – Godot merkt sich je Knoten, wie oft er erreicht wurde | je Zweig `s1`, `s2` … |
| `learn_topic` | Stichwort lernen/vergessen: `topic`, `value` (true = lernen) – gilt für die ganze Gruppe und alle Gespräche | `out` |
| `dialog_start`, `topics`, `answers`, `common_answer`, `answer_toggle`, `speaker` | nur in Gesprächsdateien, siehe [Gespräche](#gespräche-tlk-dtlk) | |

**Heldenfilter** (`select_hero`, `each_hero`, `tries[]`): `exclude_ref`, `sex`, `classes[]`, `npc_only` + `exclude_companions[]`,
`no_companions`, `slot_empty`, `has_status` / `lacks_status`, `wielding` (`talents[]`, `items[]`), `carrying`
(`items[]`, `slot` – `body` = am Körper –, `all`: alle statt einer, `negate`: trägt sie nicht), `exclude_auto` (Kennung einer
Probe: nicht die Helden, die sie ohne Würfeln bestanden haben).

**Automatischer Erfolg** (`hidden_check`, `check`): `auto_success` = `{classes[], items[], rule}` – ein Held des Heldentyps
(`classes`, leer = alle), der einen der Gegenstände (`items`, leer = keiner nötig) bei sich trägt und nicht zerbrochen, würfelt
nicht und besteht; steht der Schalter `rule` (RuleOptions) an, gilt das nicht. Ein Fenster nennt jeden solchen Helden:
`auto_success_text` (eigener Text, übersetzbar, `{hero:<Knoten>}` = dieser Held) bzw. „… gelingt das ohne Probe.“. Beim
besten Helden (`performer` `best`) geht ein passender vor; bei `all` würfeln die übrigen. Musste niemand würfeln, geht es beim
Ausgang `auto` weiter (unverbunden: `success`). DSA: die Hexe mit Hexenbesen fliegt über Gruben, Furten, Wasser, Eis und
Kletterstellen (Schalter `no_broom_flight`, A94; Baustein `besen()` in `tools/dsa_ereignisse/gemeinsam.py`).

`effect.stat`: beide `money`, `ap`, `hunger`, `thirst`, `hours`/`minutes` (Zeit vergeht, ganze Gruppe), `value` (Heldenwert ändern),
`status_add`, `status_remove`, `item_destroy`, `dialog_anger` (Ärger des Gesprächs `dialog`, z. B. `=0`); DSA `le`, `ae`, `god_favor`, `engine`,
`weapon_break` (Bruchzähler aller Waffen der Betroffenen, `slots`: `all` auch im Rucksack bzw. `body`, `amount` ±, Grenzen 0–20,
unzerbrechliche bleiben); Mireth `life`, `stamina`, `astral`, `fatigue`, `grooming`,
`cold`, `measure`, `wetness` (`amount` = Stufe), `trait_add`, `trait_remove`.
DSA: `ae` mit `spell_cost: true` zieht wie Zauberkosten ab (nur Zauberkundige, Magier mit Stab ab Stufe 4 zahlen 2 weniger);
`value` auch mit `{kind: value, id: ae_max}` (AE-Höchstwert dauerhaft) und `{kind: spell, id: <Nummer>}` (Zauberwert, `=15` setzt).

### Rückfall-Regeln (unverbundene Ausgänge)

| Ausgang | gilt als |
|---|---|
| `crit` | `success` |
| `auto` (Probe ohne Würfeln bestanden) | `success` |
| `not_found` | `out` |
| `not_split` | `out` |
| `partial`, `bought` | `out` |
| `empty` (bei `loot`: Vorrat leer, z. B. beim zweiten Besuch) | `out` – das Ereignis läuft weiter wie nach der Beute |
| `cancelled` (bei `check`) | Godot-Regel: wiederholbares Ereignis → Abbruch; einmaliges → Hinweis „kein Held gewählt“, Probe gilt als gescheitert (`fail` bzw. `all_failed`) |
| `on_fail`, `hit`, `miss` | kein Unterablauf, direkt zurück (zur Probe bzw. zum nächsten Helden) |
| `all_hit`, `all_miss` | `after` |
| `unseen` (bei `combat`: ein einzelner unsichtbarer Held wird nicht bemerkt, Visibili) | `fled` |
| `driven_off` (bei `combat`: gewonnen, aber alle Gegner sind geflohen und keiner ist gefallen) | `won` |
| offener Ausgang **innerhalb** eines `on_fail`/`hit`/`miss`-Zweigs | zurück zum Knoten, der den Zweig gestartet hat |
| alle anderen | Ereignis endet |

### Datenweitergabe und Platzhalter

Knoten, die einen Helden oder ein Item „liefern“, merken sich das unter ihrer ID:

| Knoten | liefert |
|---|---|
| `hidden_check`, `check` | den würfelnden Helden (bei mehreren: den zuletzt relevanten – im `on_fail`-Zweig den gescheiterten, bei `success` den erfolgreichen) |
| `has_item`, `item_handover` | das Item und seinen Träger |
| `effect` mit `random_one` | den getroffenen Helden |
| `effect` mit `choose` | den/die vom Spieler gewählten Helden (bei `choose_max` > 1 als Liste: `{heroes:effect_3}`) |
| `random` mit `each_hero` | **nur innerhalb** `hit`/`miss`: den gerade gewürfelten Helden |
| `select_hero` | den bestimmten Helden |
| `each_hero` | **innerhalb** `each`: den aktuellen Helden; `{heroes:each_hero_1}` = alle Helden, auf die der Filter passt |

Darauf verweisen `remove_item` (`source: ref`), `effect` (`target: ref`), `hidden_check`
(`performer: ref`) und Platzhalter in Texten:
`{hero:check_1}`, `{item:has_item_2}`, `{companion:healer}`.

- **Pronomen**: `{hero:check_1:er}`, `{hero:check_1:seinem}`, `{companion:elira:ihn}` –
  immer die männliche Form (`er ihn ihm sein seine seinen seinem seiner seines`),
  Godot setzt bei Heldinnen `sie sie ihr ihr ihre ihren ihrem ihrer ihres` ein.
- **Getroffene Helden nach „für jeden Helden würfeln“**: `{heroes:random_1.hit}` bzw.
  `{heroes:random_1.miss}` – Godot schreibt die Namen als Aufzählung („Alrik und Jorna“).
  Der Editor meldet `{hero:random_1}` außerhalb der Zweige als Fehler.
- **DSA-Texte** (`text_ref`): `%s` des Originals werden der Reihe nach durch `text_args` ersetzt; der Editor prüft die Anzahl.
  Weitere Platzhalter: `{count:knoten}` (erhaltene Anzahl), `{value:knoten}` (tatsächliche Menge einer Auswirkung),
  `{calc:formel}` (Zahl), `{money:formel}` (Betrag in Heller als Geldangabe „1 Dukat, 2 Silber …“), `{text:DATEI.LTX#n}` (anderer
  Originaltext, auch mit `|`-Argumenten), `{sex:knoten:männlich|weiblich}` (Text je nach Geschlecht, je ein `DATEI.LTX#n`),
  `{plural:knoten:einzahl|mehrzahl}`; Pronomen zusätzlich `der` (Relativpronomen, weiblich `die`); groß geschrieben (`{hero:x:Er}`) am Satzanfang.
- **Von Godot gefüllte Platzhalter** (DSA, kein Knoten): `{money}` (Gruppengeld), `{god:knoten}` (Geburtsgott), `{weapon:knoten}` (Waffe in der Hand),
  `{npc_first}` (erster NPC-Begleiter), `{away:kennung}` (Name eines vorübergehend fortgegangenen Helden), `{woke_hero}` (wer aufgewacht ist), `{innkeeper_title}`, `{caster}` (wer den auslösenden Zauber
  gewirkt hat), `{holder:item}` (Träger eines Gegenstands), `{hook_holder}` (Hakenhalter, Tempel des Namenlosen), `{pit_hero}` (Held in der
  Grube, Binge 4), `{unfit_hero}` (einziger nicht handlungsfähiger Held), `{hostage_1}`/`{hostage_2}` (Geiseln der Ordensburg, Engine
  `remember_hostages`), `{identify_result}` (Ergebnis der Gegenstandsuntersuchung, Engine `identify_item`) – jeweils auch mit Pronomen (`{woke_hero:er}`).

### Formeln (DSA)

Erlaubt in `amount`, `counter.value`, `min`/`max`, `enemy_count`, `groups[].count`, `chance`, Probenzuschlag `modifier_expr` und
`input_number.max`: Zahlen, Würfel (`1W6`, `2W6+2`), `+ − * / ( )`, Zähler- und Merkernamen (`tmp_donation`,
`suempfe_rantzen_remaining`), Gruppenwerte `party_size`, `money` (Heller), `party_x`/`party_y` (Feld der Gruppe) sowie Heldenwerte des Zielhelden (`le`, `ae`, `strength`, `rs`, `staff_level` …) und die
Funktionen `min`, `max`, `abs`, `rnd(n)`, `count_class(n)` (Zahl der verfügbaren Helden mit Heldentyp n), `items(n)` (Stück von
Gegenstand n bei den verfügbaren Helden), `backpack_items(n)`, `backpack_weapons()`, `visible_backpack_weapons()` (ohne getarnte Helden, A97), `hero_items(n)` (beim Helden des Knotens),
`now_minutes` (Spielzeit in Minuten), `%` und `&`. Die Kennung eines früheren Knotens steht für seinen Wert: Probe = Ergebnis des
Helden, Auswirkung = tatsächliche Menge, Item entfernen = Stückzahl bzw. beim Filter der Wert in Heller.
In Gesprächen zusätzlich `tolerance` (Geduld der Person) und der Zähler `dialog_anger` (Ärger-Zähler dieses Gesprächs).

### Merkernamen (DSA)

Merker und Zähler heißen wie bei Mireth: Präfix des Gebiets (`reise_`, `punkt_`, `kvirasim_`, `binge4_`, `blut2_`, `final1_` …),
bei Reise-/Punktereignissen, die einen Merker allein benutzen, dazu die Ereigniskennung, dann die Bedeutung
(`reise_asked_to_scout_ahead`, `reise_a99_rockfall_trap_passed`, `blut2_web_19_33_cut`). `game_…` sind gebietsübergreifende Zustände,
`reise_a<n>_event_state` ist Byte 8 des Reiseabschnitts n, `tmp_…` sind Hilfszähler ohne Gegenstück im Original-Spielstand.
Länge und Beschreibung jedes Merkers stehen in `tools/daten/merker_namen.json`
(erzeugt von `tools/dsa_ereignisse/merker_namen.py`, dort auch die Tabelle).

### Merkerverzeichnis `flags.json`

Beim Speichern schreibt der Editor in den Ereignisordner des Regelwerks ein Verzeichnis aller Merker und Zähler
(`build_flag_index` in `server.py`, Format Version 2). Godot liest es als Merkerkatalog (`FlagCatalog`, `Database.flags()`).
Je Name:

| Feld | Inhalt |
|---|---|
| `kind` | `flag` (Ja/Nein, `set_flag`) oder `counter` (Zählerknoten, Zahleneingabe, Zählerbedingung; auch ein Merker, der irgendwo gezählt wird) |
| `areas` | Bereiche nach den Dateien, in denen er vorkommt: Dateiname bis zum ersten `_` als Oberbereich (`dungeon/binge3`, `stadt/kvirasim`, `reise/abschnitte`), Gesprächsdateien als `gespraech/<name>` |
| `set_in`, `read_in` | Ereignisse, die ihn setzen bzw. abfragen; Zähler auch in Rechenausdrücken (`-tmp_spende*100`) |
| `length`, `description` | nur DSA, aus `merker_namen.json`; Merker, die dort stehen, aber in keinem Ereignis vorkommen, bekommen den Bereich `spiel/<Präfix>` |

`tmp_…`-Hilfszähler fehlen, sie leben nur innerhalb eines Ereignisses.

### Engine-Funktionen (DSA)

Spielabläufe ohne eigenen Baustein: als Auswirkung `{"stat": "engine", "name", "args"}` bzw. als Bedingung
`{"kind": "engine", "name", "args", "value"}`. Godot muss sie umsetzen; das Ereignis, das sie benutzt, beschreibt die Wirkung
in seinen Notizen. Argumente, die wie eine Knoten-ID aussehen (`select_hero_2`), meinen den Helden dieses Knotens.

Auswirkungen (Stand: alle erzeugten Ereignisse und Gespräche):
- `advance_clock_to` – reise_eigene, stadt_kvirasim
- `ban_from_smithy` – tjolmar.dtlk
- `ban_from_temple` – kvirasim.dtlk, lowangen.dtlk
- `boat_end_at` – reise_punkte
- `boat_route` – reise_punkte
- `camp_guest_eats` – reise_lager
- `cast_spell` – dungeon_binge3, dungeon_binge4, dungeon_binge6, dungeon_binge7, dungeon_blutzinnen1, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser1, dungeon_namenloser2, dungeon_phextempel, dungeon_suempfe, gemeinsam, lowangen.dtlk, reise_abschnitte, reise_eigene, reise_punkte, stadt_finsterkoppen, stadt_gashok, stadt_lowangen, stadt_strasse, stadt_tiefhusen
- `chest` – dungeon_phextempel
- `clear_rubble` – dungeon_binge4
- `confiscate_gear` – lowangen.dtlk
- `door` – dungeon_binge2, dungeon_binge3, dungeon_binge4, dungeon_binge5, dungeon_binge7, dungeon_blutzinnen1, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser1, dungeon_namenloser2, dungeon_namenloser3, dungeon_phextempel
- `dungeon_jail` – lowangen.dtlk, stadt_lowangen, stadt_strasse
- `exit_dungeon` – dungeon_blutzinnen1, dungeon_blutzinnen3, lowangen.dtlk
- `forced_march_on` – reise_abschnitte
- `fur_heal` – dungeon_binge5, dungeon_binge_gemein
- `fur_progress` – dungeon_binge_gemein
- `fur_set` – dungeon_binge5
- `guard_escape` – lowangen.dtlk, stadt_lowangen, stadt_strasse
- `hook_holder` – dungeon_namenloser1
- `hook_holder_damage` – dungeon_namenloser1
- `inn_lodging` – gashok.dtlk, kvirasim.dtlk, lowangen.dtlk, reise.dtlk, tiefhusen.dtlk, tjolmar.dtlk
- `inn_meal` – gashok.dtlk, kvirasim.dtlk, lowangen.dtlk, reise.dtlk, tiefhusen.dtlk, tjolmar.dtlk
- `kobold_scatter` – dungeon_binge3
- `leave_place` – reise_punkte
- `leave_town` – stadt_finsterkoppen, stadt_tiefhusen
- `leave_town_tunnel` – lowangen.dtlk, stadt_lowangen
- `mark_direction_known` – reise_lager
- `mark_point_known` – reise_abschnitte, reise_lager
- `mark_section_known` – lowangen.dtlk, reise_abschnitte, reise_lager, stadt_strasse, tiefhusen.dtlk
- `party_income` – stadt_strasse
- `pit_cross` – dungeon_binge4
- `pit_fall` – dungeon_binge4
- `push_groups_out_of` – dungeon_namenloser1
- `refill_water` – dungeon_binge7, dungeon_blutzinnen1, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser2, reise_abschnitte, stadt_lowangen
- `relocate_map_groups` – dungeon_binge5
- `restful_night` – stadt_lowangen
- `route_back` – reise_punkte
- `route_ends_here` – reise_punkte
- `scatter_groups` – dungeon_namenloser1
- `set_route` – reise_punkte
- `set_travel_landscape` – reise_abschnitte
- `shoe_wear` – reise_abschnitte
- `sign_of_the_twelve` – dungeon_namenloser3
- `tavern_meal` – finsterkoppen.dtlk, gashok.dtlk, kvirasim.dtlk, tiefhusen.dtlk, tjolmar.dtlk
- `tavern_refresh` – lowangen.dtlk
- `travel_rope_up` – reise_abschnitte
- `travel_secure_ahead` – reise_abschnitte
- `use_water` – dungeon_binge5, dungeon_binge_gemein
- `web_cut_time` – dungeon_blutzinnen2
- `web_removed` – dungeon_blutzinnen2

Bedingungen:
- `available_heroes_without_npc_at_least` – dungeon_binge4, lowangen.dtlk
- `camp_guard_awake` – reise_lager
- `cd_version` – dungeon_binge7, lowangen.dtlk, stadt_finsterkoppen
- `door_is_open` – dungeon_binge2, dungeon_binge3, dungeon_binge4, dungeon_binge5, dungeon_binge7, dungeon_blutzinnen1, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser1, dungeon_namenloser2, dungeon_namenloser3, dungeon_phextempel
- `escape_caught` – stadt_lowangen
- `first_two_wield` – dungeon_blutzinnen2
- `fur_kind_is` – dungeon_binge5
- `fur_state` – dungeon_binge_gemein
- `group_on_field` – dungeon_binge4
- `hook_holder_in_moving_group` – dungeon_namenloser1
- `hook_holder_on` – dungeon_namenloser1
- `hook_holder_other_group` – dungeon_namenloser1
- `item_with_other_group` – stadt_lowangen
- `no_group_on` – dungeon_namenloser1
- `other_groups_here` – dungeon_binge2
- `party_has_food` – reise_lager
- `same_hero` – reise_abschnitte
- `several_groups` – dungeon_namenloser1, dungeon_namenloser3
- `spell_castable` – dungeon_binge3, dungeon_binge4, dungeon_binge6, dungeon_binge7, dungeon_blutzinnen1, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser1, dungeon_namenloser2, dungeon_phextempel, dungeon_suempfe, gemeinsam, lowangen.dtlk, reise_abschnitte, reise_eigene, reise_punkte, stadt_gashok, stadt_lowangen, stadt_strasse, stadt_tiefhusen
- `spell_failed` – dungeon_binge4, dungeon_binge7, dungeon_blutzinnen1, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser1, dungeon_phextempel, dungeon_suempfe, lowangen.dtlk, reise_abschnitte, reise_eigene, reise_punkte, stadt_gashok, stadt_lowangen, stadt_strasse
- `spell_known` – dungeon_binge7, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser1, dungeon_phextempel, dungeon_suempfe, reise_abschnitte, stadt_finsterkoppen, stadt_gashok, stadt_lowangen, stadt_strasse
- `spell_succeeded` – dungeon_binge3, dungeon_binge4, dungeon_binge6, dungeon_binge7, dungeon_blutzinnen1, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser1, dungeon_namenloser2, dungeon_phextempel, dungeon_suempfe, lowangen.dtlk, reise_abschnitte, reise_eigene, reise_punkte, stadt_finsterkoppen, stadt_gashok, stadt_lowangen, stadt_strasse, stadt_tiefhusen
- `stock_empty` – dungeon_binge4, dungeon_binge5, dungeon_binge7, dungeon_binge_gemein, dungeon_blutzinnen1, dungeon_blutzinnen2, dungeon_blutzinnen3, dungeon_namenloser1
- `stock_taken_any` – dungeon_binge7
- `trackless` – reise_abschnitte
- `unfit_heroes` – dungeon_binge6
- `water_available` – dungeon_binge5, dungeon_binge_gemein
- `water_refillable` – reise_abschnitte
