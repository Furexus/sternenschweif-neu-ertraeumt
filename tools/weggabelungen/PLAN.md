# Weggabelungen – modulares Textsystem (Plan)

Stand: 23.09.2026 · Status: Schema v2 (englisch), visueller Editor fertig, ~230 von ~1000 Bausteinen als Stilvorlage.

> [!important] Umstellung am 23.09.2026
> - Daten liegen jetzt in `godot/data/junctions/`: **`junction_texts.jtx`** (Bausteine, Wegarten, Ziele, Konfiguration) und **`*.jnc`** (Kreuzungen). `tools/weggabelungen/daten/` gibt es nicht mehr.
> - Schlüssel, Werte, Pools und Platzhalter sind englisch – Übersetzungstabelle und Bedeutungen in **[PLATZHALTER.md](PLATZHALTER.md)**. Deutsche Begriffe in diesem Plan (z. B. `licht`, `{L.ein}`) entsprechen dort `sky`, `{L.indef}` usw.
> - Bearbeiten im Editor: `python tools/ereignis_editor/server.py`, Reiter „Weggabelungs-Texte“ und „Weggabelungen“.
> - Neu: Nebel, Schneedecke (`snow_cover`), Gefährten-Bemerkungen (`companion_remark`), Richtungsmodus relativ/absolut/gemischt, fester Haupttext je Ankunftsweg.
> - Zufallsereignisse an Kreuzungen sind `.evt`-Ereignisse mit `location: junction` (die 14 Teaser sind als Gerüste in `ueberlandreise_random.evt`).
> - **Stand 23.09. (2):** Landschaft und Schild-Aussehen sind **fest je Kreuzung** (Bibliotheken `scenery`, `sign_looks` mit Varianten), dazu `static_text`. Zufällig je Besuch bleiben Himmel, Temperatur (neu), Wind, Geräusche, Wegzustand, Gefährten. ~530 Bausteine vorhanden.
> - Die Arbeitspakete für kleine Modelle (Abschnitt 9, Prompt-Vorlage) entfallen – die Texte schreibt Claude im Dialog.

Dieses Dokument beschreibt **was** wir für die Weggabelungstexte der
Überlandreise (M4) brauchen, **wie** es funktioniert (Referenz: `gabelung.py`)
und **welche Arbeitsschritte** noch anstehen, jeweils so zugeschnitten, dass
man sie an kleine KI-Modelle geben kann.

---

## 1. Ziel

An jeder Weggabelung erscheint im Buch-UI ein Text aus zusammengesetzten Bausteinen:

1. **Stimmung** (1–3 Bausteine, je 1–2 Sätze): Licht/Himmel, Landschaft, Wind, Geräusche/Gerüche, ggf. Saum einer Veränderung
2. **Haupttext**: Form der Gabelung mit den Wegen, ihren Richtungen und Zielen, optional der Zustand eines Weges (Schlamm, Schnee …)
3. **Schild** (falls vorhanden): generierter Rahmensatz, danach die feste Beschriftung
4. **Zufallsereignis** (falls ausgelöst): ein Teaser-Satz, danach übernimmt das CYOA-Ereignissystem
5. **Wahl**: je Weg eine Schaltfläche („Den schmalen Pfad halb links – Schild: „Albaaue““)

Beispiel (echte Ausgabe des Tools):

> Der Morgen kommt nass. Regen fällt in feinen Fäden, und die Kleidung wird schwer, ehe ihr es recht bemerkt. Auf den Stoppelfeldern suchen Krähen nach Körnern. Über einem fernen Gehöft steigt Rauch auf; ob von einem Herd oder einem Brand, lässt sich nicht sagen. Der Hohlweg endet an einem Querweg. Nach Westen führt ein Stück jener glatten Straßen der Magierkönige auf einen einsamen Turmstumpf zu, nach Osten ein schlammiger Karrenweg an Äckern entlang.
>
> Ein Wegweiser liegt umgestürzt im Graben. Der Pfahl ist abgebrochen, und die Arme zeigen in den Himmel. Die Beschriftung westwärts ist in den verschnörkelten Lettern der alten Königshöfe gehalten, die ihr nicht lesen könnt. Was nach Osten geschrieben stand, hat das Wetter längst getilgt.

**Dynamisch** (im Spiel): Jahreszeit, Tageszeit, Wetter, Wind, Biom, Topologie, Richtungen, Wegzustand, Ereignis.
**Fest** (je Knoten vom Autor): Wege mit Winkel, Wegart und Ziel; Schild mit Material, Zustand und Beschriftung.

---

## 2. Kontext-Achsen

| Achse | Werte | Anmerkung |
|---|---|---|
| Jahreszeit | frühling, sommer, herbst, winter | |
| Tageszeit | nacht, morgen, mittag, nachmittag, abend | |
| Wetter | sonne, bewölkt, regen, schneeregen, schnee | **„sonne“ nachts = klare Nacht** (Sterne/Mond) |
| Wind | still, leicht, stark | eigene Achse, mit jedem Wetter kombinierbar |
| Biom | wald, flusstal, weideland, ackerland, gebirge, steinwüste, sandwüste, steppe, marsch, eis, küste | 11 Biome |
| Biomgruppe | bewaldet, offen, gebirge, wüste, nass, kalt | wird aus dem Biom abgeleitet; spart Bausteine |
| Klima | gemäßigt, steppe, gebirge, wüste, eis | wird abgeleitet; steuert die Wetterwahrscheinlichkeit |
| Saum | keiner, myzelum, knochenwald, stille_felder, atmende_berge | Überlagerung am Rand einer Veränderung |

Zuordnung Biom → Gruppe/Klima und Wetter-/Windtabellen: `config` in `junction_texts.jtx`.

**Empfehlungen (noch nicht umgesetzt, bitte entscheiden):**
- **Nebel** als sechster Wetterwert. Passt perfekt zur Welt („Nebel steht morgens zwischen den Stämmen“), kostet ca. 5 Kombinationen × 3 = 15 Licht-Bausteine plus ein paar Wegzustände. Bis dahin: Nebel als Ereignis (`ev_nebel`).
- **Schneedecke** als Zustand statt als Wetter: Im Winter kann Schnee liegen, obwohl die Sonne scheint. Vorschlag: boolescher Kontextwert `schneedecke` (vom Wettergenerator gesetzt), dann können Landschaft und Wegzustand darauf reagieren.

---

## 3. Bausteinformat

Alle Texte liegen in `junction_texts.jtx` (Schema v1 zur Erläuterung, v2-Namen siehe PLATZHALTER.md). Ein Baustein:

```json
{"id": "licht.morgen.regen.01",
 "wenn":  {"tageszeit": "morgen", "wetter": "regen"},
 "nicht": {"biomgruppe": "wueste"},
 "deckt": ["himmel", "niederschlag"],
 "gewicht": 1.0,
 "status": "geprueft",
 "text": "Der Morgen kommt nass. Regen fällt in feinen Fäden …"}
```

| Feld | Bedeutung |
|---|---|
| `id` | eindeutig, Schema `pool.achse1.achse2.nn` |
| `wenn` | alle Bedingungen müssen zutreffen (Wert oder Liste). Fehlt eine Achse → gilt für alle Werte |
| `nicht` | keine dieser Bedingungen darf zutreffen |
| `deckt` | Motive, die der Satz schon abdeckt (himmel, niederschlag, wind, geruch, geraeusch, landschaft, saum, hitze). Innerhalb eines Textes wird kein Motiv doppelt verwendet |
| `gewicht` | relative Häufigkeit (Standard 1.0) |
| `status` | `entwurf` (Standard) oder `geprueft`. `--nur-geprueft` nutzt nur Kuratiertes |

**Auswahlregel:** Aus allen passenden Bausteinen wird gewichtet gezogen. Speziellere Bausteine (mehr `wenn`-Bedingungen) werden je Bedingung um Faktor 1,5 bevorzugt. Ein Gedächtnis der letzten 40 IDs verhindert kurzfristige Wiederholungen.

**Vorlagensyntax:**
- `{L.ein}` – Platzhalter (siehe unten)
- `[, {L.relpron} {L.ziel} führt]` – optionaler Teil, entfällt, wenn ein Platzhalter darin leer ist
- `{~alten|mächtigen|vom Blitz gespaltenen}` – zufällige Alternative (billige Variation, sparsam!)
- Satzanfänge werden automatisch großgeschrieben; „von dem“ → „vom“ usw. wird automatisch zusammengezogen.

---

## 4. Haupttext: Gabelung

### 4.1 Geometrie → Topologie

Am Knoten hat jeder Weg einen absoluten **Winkel** (0 = Norden, im Uhrzeigersinn). Aus dem Weg, über den die Gruppe ankommt, ergibt sich die Fahrtrichtung; daraus der relative Winkel jedes Weiterwegs. Die Topologie wird **automatisch** bestimmt (gerade = ±25°, quer = mehr als ±65°):

| Weiterwege | Topologie | Kürzel | Beispiel |
|---|---|---|---|
| 1 | `wegpunkt` (gerade) / `biegung` | H, W | Knoten nur für Schild oder Ereignis |
| 2 | `abzweig` (einer geradeaus) | H, G, Z | „Der Weg führt weiter geradeaus, ein anderer biegt links ab …“ |
| 2 | `t_kreuzung` (beide quer, verschiedene Seiten) | H, L, R | „Der Weg endet hier, zwei Wege führen nach Osten und Westen …“ |
| 2 | `gabel` (sonst) | H, L, R | „Hier teilt sich der Weg …“ |
| 3 | `kreuzung` (links, gerade, rechts) | H, L, G, R | |
| 3 | `faecher` (sonst) | H, L, M, R | „Drei Wege laufen auseinander wie Finger …“ |

Maximal 4 Wege je Knoten (inklusive Ankunftsweg); jeder Weg kann Ankunftsweg sein. `gabelung.py pruefen` testet alle Ankunftsrichtungen jedes Knotens.

### 4.2 Platzhalter je Weg

| Feld | Beispiel (m) | Beispiel (f) |
|---|---|---|
| `ein` | ein schmaler Pfad | eine breite Viehtrift |
| `der` / `den` / `dem` | der/den/dem schmalen Pfad | die/die/der breiten Viehtrift |
| `kurz` / `kurz_den` / `kurz_dem` | der/den/dem Pfad | die/die/der Viehtrift |
| `pron` / `relpron` | er / der | sie / die |
| `richtung` | halb links · nach Nordosten | |
| `ziel` | ins Unterholz (kann leer sein!) | |

Die Adjektivformen sind **fertig gebeugt** in `wege.json` hinterlegt – freie Adjektiv-Kombinatorik würde im Deutschen ständig falsch deklinieren.

**Richtungen:** je Text entweder relativ (links/rechts) oder absolut (Himmelsrichtungen), nie gemischt. Absolut nur, wenn man sich orientieren kann (nicht in bedeckter Nacht) – später koppelbar an Orientierungsprobe, Kompass oder Schild.

**Ziele** (`ziel` am Weg, optional) sind kurze Richtungsadverbiale **ohne Komma und ohne Nebensatz** („hinab zu den Weiden“, „auf einen einsamen Turmstumpf zu“), weil sie auch vor Verben stehen können. Varianten können von Tageszeit/Jahreszeit abhängen („in die Dunkelheit zwischen den Stämmen“).

**Wegzustand** (Pool `wegzustand`): Wegklasse (erde, pflaster, sand, schnee_eis, holz, fels) × Wetter (× Jahreszeit), z. B. „Der Karrenweg ist vom Regen aufgeweicht.“ Das ist der Ort, an dem Wetter in die Wegbeschreibung einfließt – ohne jede Wegart × jedes Wetter einzeln schreiben zu müssen.

---

## 5. Schilder

Schilder sind **fest je Knoten** (Autor), nur der Rahmen ist generiert:

```json
"schild": {"material": "holz", "zustand": "verwittert",
  "arme": [
    {"weg": "no", "lesbarkeit": "lesbar", "text": "Albaaue · 3 Tagesmärsche"},
    {"weg": "w",  "lesbarkeit": "fremd", "sprache": "al'qorischer Zierschrift",
     "text": "Jilqua", "uebersetzung": "Jilqua – Wasser in vier Tagen, so die Stille will"},
    {"weg": "nw", "lesbarkeit": "bruchstueck", "text": "…lermei…"}
  ]}
```

| Achse | Werte |
|---|---|
| Material | holz, stein (Meilenstein), metall (eorisch), stoff (Fetzen), knochenholz, baum (Kerben in Rinde), steinmann (Pfadrûner Brauch) |
| Zustand | neu, verwittert, beschädigt, umgestürzt |
| Lesbarkeit je Arm | lesbar, bruchstück, unlesbar, fremd (Sprache + Übersetzung nach Probe), zeichen (Symbol, Gaunerzinken, Pilgerzeichen) |

**Mehrdeutig/irreführend** braucht keine eigene Technik: zwei Arme mit gleichem Text (`k_duenen`: zweimal „Zum alten Brunnen“) oder ein **verdrehtes** Schild (Arm zeigt auf einen anderen Weg als gemeint) – ein optionales Feld `"eigentlich": "<weg-id>"` kann Godot später für Proben nutzen.

**Generierte Teile:** `schild_einleitung` (Material × Anzahl Arme × Zustand), `schild_wetter` (Material × Wetter/Licht: „Schnee klebt an den Brettern …“), `schild_arm` (je Lesbarkeit), `schild_nacht` (ohne Licht nicht lesbar). Mechanik: **nachts ohne Fackel keine Schrift** – dann fehlen auch die Schildhinweise in den Wahl-Schaltflächen.

---

## 6. Zufallsereignisse an Kreuzungen

Mechanik (`ereignisse.json`):
- Grundchance je Besuch 20 % (`satzplan.ereignis_chance`), je Knoten überschreibbar (`ereignis_chance`, z. B. 50 % am Galgenkreuz).
- Filter über dieselben `wenn`/`nicht`-Bedingungen wie Bausteine, plus `hat_schild`, `akt_min` (Story-Sperre), `einmalig`.
- Ein Ereignis hat 1–3 **Teaser** (wetter-/tageszeitabhängig) und verweist per `cyoa` auf ein CYOA-Ereignis im bestehenden Ereignisformat.
- In Godot zusätzlich: Abklingzeit je Ereignis-ID, Region/Königreich als Filter, Gefahrenstufe je Region für Kämpfe.

### Ideensammlung (52, ✔ = schon als Teaser angelegt)

**Fund**
1. ✔ Flugblatt am Wegweiser (Kopfgeld, ab Akt II Steckbrief der Gruppe möglich)
2. ✔ Umgekippter Karren, Ladung verstreut – nehmen oder nur das Nötige (Alte Pfade)
3. Pulverhorn eines Musketiers im Graben
4. Tote Krähe mit Botenröhre am Bein
5. Wanderstab mit eingekerbten Tagen, der Besitzer liegt nicht weit
6. Zerbrochene Laterne der Stummen, daneben Pilgerspuren
7. Warmer Herzstein im Geröll (Gebirge, Nähe Atmende Berge)
8. Verlorener Schuh eines Kindes (führt zu Nr. 26)

**Versteck**
9. ✔ Steinmann mit frisch bewegtem Stein
10. ✔ Walknochen-Markierung über einem Proviantdepot der Gletscherjäger (Gastrecht: nimm, lass etwas da)
11. Hohler Meilenstein mit Schmugglerzinken
12. Wurzelhöhle unter einer Grenzeiche (Wilderer; die Fährtenleserin erkennt es)
13. Frisch aufgeworfene Erde: vergrabene Söldnerbeute (Ländereien)
14. Doppelter Boden im Opferstock eines Wegschreins

**Begegnung**
15. ✔ Pilger im Schweigegelübde zeigt den Weg mit Gesten
16. ✔ Leierkastenmann singt von Ondrûn (Akt II+, einmalig; diegetische Musik)
17. Eiliger Bote zu Pferd – die Anklage aus Dunckelbrunn reist mit (Akt II)
18. Hirte, dessen Herde die Kreuzung blockiert (Dialekt)
19. Deserteur aus den Ländereien, hungrig und bewaffnet
20. Eorischer Kartograph vermisst die Kreuzung und streitet über das Schild
21. Leichenzug: Kreuzungen als Begräbnisort für Ungesegnete (historisch), ein Pfarrer der Stummen
22. „Zöllner“ eines Kleinfürsten mit Schranke (legal? Wegelagerei?)
23. Acephale beobachtet stumm vom Waldrand
24. Pilzstecher vom Myzelsaum mit Husten, verkauft Leuchtsporen
25. Rastende Karawane (Wüste) – Gastrecht
26. Verirrtes Kind
27. Pfadrûner Sippe auf Wanderweide (Frühling/Herbst)
28. Kräuterweib, das an der Kreuzung Wurzeln gräbt (Heilerin reagiert)

**Händler**
29. ✔ Hausierer mit Kiepe
30. ✔ Wasserverkäufer (Wüste)
31. Salzhändler mit Maultier
32. Marketenderin eines Söldnertrosses (Pulver, teuer)
33. Pferdehändler aus Albaaue
34. Tran- und Eisfischhändler mit Hundeschlitten
35. Reliquienkrämer mit Knochenholz-Amuletten (moralisch heikel)

**Kampf**
36. ✔ Wolfsrudel (Herbst/Winter, Abend/Nacht)
37. ✔ Marodierende Söldner (Ländereien)
38. Wegelagerer im Hohlweg (nur Knoten mit Wegart `hohlweg`)
39. Wildschweinrotte (Herbst, Wald)
40. Kynokephale Räuber am Steppenrand
41. Agenten Ondrûns / die Nemesis (Akt II+, story-gesteuert)
42. Basilisk in der Steinwüste
43. Verändertes Tier am Saum (pilzbewachsener Hirsch)

**Zeichen & Brauch**
44. ✔ Galgen an der Kreuzung (Echo des Dorfgerichts; Elira reagiert)
45. ✔ Milch und Brot als Opfergabe – nehmen = Bruch der Pfade, verzögerte Folgen
46. ✔ Verstummter Hain – Spur frischer Geister-Tode (Akt II+)
47. Wegschrein der Stummen: Rast, Segen, Opferstock
48. Steinmann-Brauch: wer einen Stein dazulegt, dem ist der Weg gewogen
49. Verdrehtes Schild – Spaßvögel oder Sturm, Probe erkennt es

**Natur**
50. ✔ Nebel verschluckt die Wege (Orientierungsprobe, sonst falscher Weg)
51. Gewitter/Sturm zwingt zur Rast (nur Wind stark)
52. Rückwärts fließender Bach an der Furt (kleine Veränderung im Herzland)

---

## 7. Mengengerüst

Voll ausgeschrieben wäre der Kontextraum 11 Biome × 4 Jahreszeiten × 5 Tageszeiten × 5 Wetter × 3 Wind = **3 300 Kombinationen** – nicht schreibbar. Deshalb deckt jeder Pool nur **zwei Achsen** ab, der Rest kommt über Gruppen und Kombination:

| Bereich | Pool | Achsen (Kombinationen) | je Kombi | Ziel |
|---|---|---|---|---|
| Stimmung | licht | Tageszeit × Wetter (25) | 3 + Wüste/Winter-Spezialfälle | 105 |
| | landschaft | Biom × Jahreszeit (44) + Nacht je Biomgruppe (6) | 3 | 130 |
| | sinne | Biom (11) | 4–5 | 55 |
| | wind | Wind × Biomgruppe (12) + Wind × Niederschlag | 3 | 50 |
| | saum | Saum × Jahreszeit (16) | 2–3 | 40 |
| Haupttext | rahmen | Topologie (7) + biomspezifische | 8–12 | 90 |
| | wegarten | 15–20 Wegarten | 3 Varianten | 60 |
| | ziele | ~18 Zielarten | 4 | 70 |
| | wegzustand | Wegklasse × Wetter (28) + Jahreszeit | 2–3 | 75 |
| Schilder | schild_* | Material × Arme, × Wetter, Lesbarkeit, Nacht | 1–3 | 125 |
| Ereignisse | Teaser | ~50 Ereignisse | 3 | 150 |
| | | | **Summe** | **≈ 950–1 000** |

**Ergebnis: ~1 000 Bausteine reichen**, wenn man die Achsen so aufteilt. Nicht darin enthalten:
- **CYOA-Körper der Ereignisse** (Optionen, Proben, Ausgänge): grob 50 × 6–10 kurze Texte = **300–500**. Das ist ein eigenes Arbeitspaket im Ereignisformat.
- **Feste Schildbeschriftungen**: hängen an der Karte, grob 1 Zeile je Arm (bei 150 Knoten und 40 % mit Schild ≈ 100–150 Zeilen).

**Wiederholungen (Überschlag):** Angenommen 150 Knoten und rund 600 Gabelungsbesuche je Durchgang, dann werden ~1 500 Stimmungssätze aus ~380 gezogen, also sieht man jeden im Schnitt 4-mal. Das ist vertretbar, weil die **Kombination** praktisch nie gleich ist. Rahmen sind auffälliger (600 Züge / 90 ≈ 7-mal), dort helfen `{~…}`-Alternativen und die Wegart-/Zielvarianten.
**Wichtig:** Bausteine nach **Spielhäufigkeit** verteilen, nicht gleichmäßig. Die Akte I–III spielen im gemäßigten Geltarien; Wald, Weideland, Ackerland und Flusstal brauchen eher 4–5 Varianten je Jahreszeit, Eis und Wüste reichen mit 2.

Aktueller Stand: `python tools/weggabelungen/gabelung.py statistik` · Lücken: `… abdeckung`.

---

## 8. Umsetzung in Godot

Das Python-Tool ist die **Referenzimplementierung**; Godot baut die Logik 1:1 nach.

```
godot/data/junctions/junction_texts.jtx   ← Bausteine (im Editor kuratiert, von Godot geladen)
godot/data/junctions/*.jnc                ← Kreuzungen (Winkel, Wegarten, Ziele, Schilder, feste Texte)
```

| Datei (Vorschlag) | Inhalt |
|---|---|
| `scripts/reise/reise_kontext.gd` | `class_name ReiseKontext extends RefCounted`: jahreszeit, tageszeit, wetter, wind, biom (+ abgeleitet biomgruppe, klima), saum, akt, licht. `als_dict()` für den Bedingungsabgleich |
| `scripts/reise/textbausteine.gd` | Autoload: lädt die JSON, indiziert Pools, `passt()`, `waehle(pool, ctx, vermeide)` mit Gewicht, Spezifitätsbonus und Gedächtnis (Ringpuffer der letzten IDs) |
| `scripts/reise/vorlage.gd` | `rendere(text, werte, rng)` (Platzhalter, `[...]`, `{~…}`), `glaetten()` |
| `scripts/reise/gabelungs_text.gd` | Komposition wie `Erzeuger.erzeuge()`: Topologie, Richtungen, Satzplan, Schild, Ereignis, Wahl-Labels. Rückgabe: Absätze + Optionen + Ereignis-ID |
| `scripts/reise/wegknoten.gd` | `class_name Wegknoten extends Resource`: id, name, biom, saum, wege (Array von Dictionaries oder Sub-Resource `Weg`), schild, ereignis_chance |
| `scripts/reise/wetter.gd` | Wettergenerator: Markov-Kette je Klima und Jahreszeit (Wetter hält einige Stunden, Wechsel zur Tageszeitgrenze), Wind unabhängig; liefert später auch `schneedecke` |
| `scenes/PruefWeggabelung.tscn` | Prüfszene nach Projektmuster: festen Knoten und Kontext laden, Text ausgeben, mit dem Python-Ergebnis vergleichen |

**Zufall:** `RandomNumberGenerator` mit Seed aus `hash([knoten_id, spieltag, tageszeit])`. So bleibt der Text stabil, wenn man die Kreuzung im selben Moment erneut ansieht (Laden, UI neu öffnen), und ändert sich beim nächsten Besuch.

**Paritätstest:** Python und Godot haben verschiedene Zufallsgeneratoren. Deshalb die **deterministischen** Teile vergleichen: Topologie und Richtungsklassen für alle Beispielknoten × Ankunftswege, sowie `rendere()` mit festen Werten. Dafür schreibt ein kleiner Zusatzbefehl (AP-T2) Testfälle nach `daten/testfaelle.json`.

**Daten auf der Karte:** Die Überlandkarte (M4) liefert je Knoten nur Winkel, Wegart, Ziel, Schild. Die Winkel lassen sich später automatisch aus den Kartenkoordinaten der Strecken berechnen (Richtung des ersten Streckenabschnitts).

---

## 9. Arbeitspakete

Legende: 🧑 = du (Entscheidung/Kuratieren) · 🤖 = kleines Modell geeignet · 🛠 = Code (größeres Modell oder du)

### Phase A – Grundlagen (erledigt ✔ / offen)
- ✔ A1 🛠 Schema, Tool (`text`, `stichprobe`, `pruefen`, `abdeckung`, `statistik`, `export`), Stilvorlage mit ~240 Bausteinen
- A2 🧑 Stilvorlage lesen (`stichprobe -n 20 --debug`), gute Bausteine auf `"status": "geprueft"` setzen, schlechte löschen. **Erst danach Masse schreiben lassen**, sonst vervielfältigt sich der Stil der Vorlage
- A3 🧑 Offene Entscheidungen (Abschnitt 11) treffen; ggf. Achsen in `kontext.json` anpassen

### Phase B – Textbausteine schreiben (🤖, je Paket eine Sitzung)
Jedes Paket: Lückenliste mit `abdeckung --pool X` erzeugen → mit Prompt-Vorlage (unten) an das Modell → Ergebnis in die JSON einfügen → `pruefen` → `stichprobe` lesen → kuratieren.

| Paket | Pool / Datei | Umfang |
|---|---|---|
| B1 | `licht` (atmosphaere.json) | 25 Kombinationen auf je 3 + ~15 Spezialfälle (Wüste, Winter, Eis) |
| B2a–B2k | `landschaft`, **ein Biom je Paket** | 4 Jahreszeiten × 3–5; Nachtbausteine je Biomgruppe |
| B3 | `sinne` | 11 Biome × 4–5 (Tageszeit- und Jahreszeitvarianten) |
| B4 | `wind` | 12 Kombinationen × 3 + Kombinationen mit Niederschlag |
| B5 | `saum` | 4 Veränderungen × 4 Jahreszeiten × 2–3 (Wiki-Seiten der Veränderungen mitgeben!) |
| B6 | `rahmen` | je Topologie auf 8–12, dazu biomgruppenspezifische |
| B7 | Wegarten + Ziele (wege.json) | 3 Varianten je Wegart, 4 je Ziel, neue Wegarten/Ziele vorschlagen |
| B8 | `wegzustand` | Wegklasse × Wetter auf je 2–3 |
| B9 | `schild_*` | nach Lückenliste |
| B10 | Ereignis-Teaser | je Ereignis aus der Ideenliste 2–3 Teaser + Bedingungen |
| B11 | CYOA-Körper der Ereignisse | eigenes Format (Ereignissystem), je Ereignis Optionen/Proben/Ausgänge |

### Phase C – Godot (🛠)
- C1 `export`-Ziel festlegen, Datei ins Godot-Projekt übernehmen
- C2 `ReiseKontext` + `Textbausteine`-Autoload (Laden, `passt`, `waehle`)
- C3 `vorlage.gd` (rendern, glätten) + Unit-Prüfszene
- C4 `gabelungs_text.gd` (Komposition) + `Wegknoten`-Resource
- C5 Wettergenerator
- C6 Anbindung an Buch-UI (Absätze + Wahl-Schaltflächen) und Ereignissystem
- C7 Paritätstest gegen `testfaelle.json`

### Phase T – Tool-Ausbau (🛠, klein)
- T1 Warnung bei Wortwiederholung im selben Text (z. B. „Pfad … Pfad“)
- T2 `testfaelle`-Befehl für den Paritätstest
- T3 Optional: `vorschau` als HTML-Seite mit Schiebereglern für alle Achsen

### Prompt-Vorlage für kleine Modelle

````text
Du schreibst Textbausteine für ein deutschsprachiges Rollenspiel (Welt „Mireth“:
spätmittelalterlich–frühneuzeitlich, Stimmung des Dreißigjährigen Kriegs, modrig,
geerdet, dunkel aber nicht nihilistisch; Magie ist selten und unheimlich).

STIL
- Präsens, Erzählerstimme, die Gruppe wird mit „ihr/euch“ angesprochen.
- 1–2 Sätze je Baustein, höchstens ca. 30 Wörter.
- Konkret und sinnlich (Geruch, Geräusch, Material, Temperatur); lieber ein
  genaues Detail als drei Adjektive. Leichte altertümliche Patina erlaubt,
  kein Dialekt, keine Namen von Personen, keine Dialoge.
- Keine Aussage, die dem Kontext widersprechen kann: Ein Baustein für
  „regen“ erwähnt keine Sonne; ein Baustein ohne Tageszeit-Bedingung
  beschreibt nichts, was man nachts nicht sehen könnte.
- Keine Fantasy-Klischees (keine Elfen, kein Glitzern, keine „mystischen“ Wälder).

AUFGABE
Pool: <POOL> – <BESCHREIBUNG>
Schreibe für jede Zeile der folgenden Lückenliste so viele Bausteine, wie dort
„fehlen N“ steht. Jeder Baustein muss sich vom anderen in Motiv und Satzbau
deutlich unterscheiden.

<LÜCKENLISTE aus: python tools/weggabelungen/gabelung.py abdeckung --pool <POOL>>

VORHANDENE BAUSTEINE (nicht wiederholen, aber Ton übernehmen):
<3–6 als "geprueft" markierte Beispiele aus demselben Pool>

FORMAT
Gib ausschließlich ein JSON-Array zurück, ein Objekt je Baustein:
{"id": "<pool>.<achse1>.<achse2>.<nn>", "wenn": {<Bedingungen>},
 "deckt": [<Motive aus: himmel, niederschlag, wind, geruch, geraeusch,
 landschaft, saum, hitze>], "text": "<Text>"}
Nummern <nn> ab <STARTNUMMER> fortlaufend.
````

Für `rahmen`, `wegzustand` und `schild_*` zusätzlich die Platzhalter-Tabelle aus Abschnitt 4.2 bzw. 5 und zwei fertige Beispiele mitgeben; Hinweis: „Platzhalter exakt so schreiben, optionale Teile in eckige Klammern.“

---

## 10. Stilregeln (Kurzfassung für Kuratierung)

1. Jeder Baustein funktioniert **allein und in beliebiger Reihenfolge** mit den anderen.
2. **Nichts behaupten, was ein anderer Pool bestimmt**: Landschaft beschreibt kein Wetter, Licht keine Bäume (außer mit passender Bedingung).
3. **Nachts nichts Sichtbares** ohne `tageszeit: nacht`-Bedingung (Landschaft wird nachts automatisch auf Nachtbausteine beschränkt).
4. Ziel-Phrasen und Wegformen **ohne Komma** (sonst bricht der Satzbau).
5. Die Welt ist in Phase 3: Geister sind zurück, die Welt lebt – Verfall ja, Ödnis nur an den Veränderungen.
6. Dialekt nur in NPC-Rede (Ereignisse), nie im Erzähltext.
7. Wetter gehört in Licht, Wind und Wegzustand, nicht in jede Zeile.

---

## 11. Entscheidungen (23.09.2026) – noch umzusetzen

- ✔ **Nebel** wird sechster Wetterwert (`kontext.json`, Wettertabellen, Licht-/Wegzustand-Pools).
- ✔ **Liegender Schnee** wird eigener Zustand (`schneedecke`, vom Wettergenerator gesetzt), nicht Wetter.
- ✔ **Gefährten** dürfen in Gabelungstexten vorkommen, **nur im Haupttext** (Rahmen/Wegzustand), nicht in den Stimmungssätzen.
- ✔ **Himmelsrichtungen** nur nach gelungener Probe oder mit Item (z. B. Kompass); links/rechts/geradeaus gehen immer.
- ✔ **Zufallsereignisse** wandern in den separaten Ereignis-Editor (`.evt`-Dateien); Auslöser (Prozent/verdeckte Probe) stehen dort im Root-Node. `ereignisse.json` hier ist damit nur noch Ideensammlung/Übergang.
- offen: Ab wann Text neu würfeln – je Besuch (Vorschlag) oder je Spieltag?
