# Platzhalter und Begriffe der Weggabelungs-Texte

Kurzreferenz für `godot/data/junctions/junction_texts.jtx` und `*.jnc`.
Im Editor fügen die Knöpfe über dem Textfeld die Platzhalter ein – man muss
sie nicht auswendig kennen.

## Welcher Weg? (Kürzel vor dem Punkt)

Der Weg, auf dem die Gruppe ankommt, bestimmt, was „links“ und „rechts“ ist.
Die Wege werden danach automatisch einem Kürzel zugeordnet:

| Kürzel | Bedeutung | gibt es bei |
|---|---|---|
| `I` | **incoming** – der Weg, auf dem ihr gekommen seid | immer |
| `W` | **way** – der einzige Weiterweg; in `way_state` und `companion_remark` der Weg, über den der Satz spricht | `waypoint`, `bend`, `way_state`, `companion_remark` |
| `S` | **straight** – der Weg geradeaus | `branch`, `crossroads` |
| `B` | **branch** – der Abzweig | `branch` |
| `L` / `M` / `R` | **left / middle / right** – von links nach rechts | `fork`, `t_junction`, `crossroads` (L, R), `fan` (L, M, R) |
| `w1`, `w2` … | ein Weg über seine ID | nur in festen Haupttexten einer Kreuzung |

## Was vom Weg? (Feld nach dem Punkt)

Beispiele für den Karrenweg (männlich) mit der Variante „ausgefahren“:

| Feld | Bedeutung | Beispiel |
|---|---|---|
| `indef` | unbestimmter Artikel, Nominativ (**indefinite**) | ein ausgefahrener Karrenweg |
| `def` | bestimmter Artikel, Nominativ (**definite**) | der ausgefahrene Karrenweg |
| `acc` | bestimmter Artikel, Akkusativ (**accusative**) | den ausgefahrenen Karrenweg |
| `dat` | bestimmter Artikel, Dativ (**dative**) | dem ausgefahrenen Karrenweg |
| `short` | nur Artikel + Name, Nominativ – für die zweite Erwähnung | der Karrenweg |
| `short_acc` | dasselbe im Akkusativ | den Karrenweg |
| `short_dat` | dasselbe im Dativ | dem Karrenweg |
| `pron` | Personalpronomen (**pronoun**) | er |
| `rel` | Relativpronomen (**relative**) | der (… „ein Karrenweg, **der** ins Dorf führt“) |
| `dir` | Richtung (**direction**) | halb links · nach links · geradeaus · nach Nordosten |
| `dest` | Ziel-Hinweis (**destination**), kann leer sein | hinab zu den Weiden |

Faustregel: `indef` beim ersten Nennen, `short` beim zweiten.

## Weitere Platzhalter

| Platzhalter | Bedeutung | wo |
|---|---|---|
| `{companion}` | Name des Gefährten, auf den die Bedingung passt | `companion_remark` |
| `{companion:healer}` | Name eines bestimmten Gefährten | überall |
| `{count}` | Zahlwort für die Anzahl der Schildarme („zwei“) | `sign_looks` |
| `{arm.dir}` | Richtung, in die ein Schildarm zeigt | `sign_arm` |
| `{text}` | Beschriftung des Schildarms | `sign_arm` |
| `{language}` | Sprache/Schrift im Dativ („al'qorischer Zierschrift“) | `sign_arm` |

## Syntax

| Schreibweise | Wirkung |
|---|---|
| `[ … ]` | optionaler Teil: fällt weg, wenn ein Platzhalter darin leer ist, z. B. `[ {L.dest}]` |
| `{~alten\|mächtigen}` | zufällige Alternative |

Satzanfänge werden automatisch großgeschrieben, „von dem“ wird zu „vom“ usw.

## Bedingungen (`when` / `unless`)

`when`: alle genannten Achsen müssen passen (je Achse reicht ein Wert).
`unless`: trifft einer der Werte zu, ist der Baustein gesperrt. Im Editor:
Chip einmal klicken = **wenn** (grün), zweimal = **nicht** (rot), dreimal = neutral.

| Achse | Werte |
|---|---|
| `season` | spring, summer, autumn, winter |
| `time_of_day` | night, morning, noon, afternoon, evening |
| `weather` | sun (nachts: klare Nacht), overcast, rain, sleet, snow, fog |
| `temperature` | scorching (extreme Hitze), hot (heiß), mild (angenehm), cool (etwas kühl), cold (kalt), freezing (winterlich) – unabhängig vom Wetter |
| `wind` | calm, light, strong |
| `snow_cover` | yes, no – liegender Schnee, unabhängig vom aktuellen Wetter |
| `biome` | forest, river_valley, pasture, farmland, mountains, stone_desert, sand_desert, steppe, marsh, ice, coast |
| `biome_group` | wooded, open, mountain, desert, wet, cold (aus dem Biom abgeleitet) |
| `climate` | temperate, steppe, mountain, desert, ice (aus dem Biom abgeleitet) |
| `fringe` | none, mycelium, bone_forest, still_fields, breathing_mountains – Saum einer Veränderung |
| `topology` | waypoint, bend, branch, fork, t_junction, crossroads, fan (nur `frame`, `companion_remark`) |
| `way_class`, `way_type` | Belag bzw. Art des besprochenen Weges (nur `way_state`, `companion_remark`) |
| `material`, `condition`, `arms`, `legibility` | Schild (nur `sign_*`) |
| `companion` | Gefährte muss in der Gruppe sein |

`covers` (Motive: sky, precipitation, wind, smell, sound, landscape, fringe, heat)
(auch temperature) verhindert, dass zwei Stimmungssätze dasselbe beschreiben. `status`: `draft` oder `approved`.

## Pools

**Zufällig bei jedem Besuch** (Pools):

| Pool | Inhalt |
|---|---|
| `sky` | Licht und Himmel |
| `temperature` | Temperatur |
| `senses` | Geräusche und Gerüche |
| `wind` | Wind |
| `fringe` | Rand einer Veränderung |
| `frame` | Haupttext: Form der Gabelung |
| `way_state` | Zustand eines Weges (Wetter, Jahreszeit, Schneedecke) |
| `companion_remark` | Bemerkung eines Gefährten (Haupttext, ca. 10 %) |
| `sign_weather` | Wetter und Licht auf dem Schild |
| `sign_arm`, `sign_night` | Formulierung der Schildarme / Schild im Dunkeln (je Kreuzung fest gewählt) |

**Fest an der Kreuzung** (Bibliotheken mit Varianten):

| Bibliothek | Inhalt |
|---|---|
| `scenery` | Landschaftselemente (krummes Haus, alte Eiche, Grundbild des Bioms …). Die Kreuzung listet sie in `scenery`; es gilt die speziellste passende Variante, bei Gleichstand entscheidet die Kreuzungs-ID – nie der Zufall. Regel: eine Standardvariante und eine Nachtvariante; Tagesbilder mit „nicht Nacht“. |
| `sign_looks` | Aussehen eines Schildes (Material, Form); die Kreuzung wählt es in `sign.look`. Platzhalter `{count}`. |

Außerdem je Kreuzung `static_text` („immer“, wortgleich bei jeder Ankunft) und `fixed_text` (je Ankunftsweg, ersetzt den Rahmensatz).

Reihenfolge im Text: Himmel → feste Landschaft → Freitext „immer“ → Saum → bis zu zwei zufällige Stimmungssätze (Temperatur, Wind, Geräusche) → Rahmen bzw. fester Haupttext → Wegzustand → Gefährte → (Absatz) Schild.

## Topologien

| ID | Bedeutung |
|---|---|
| `waypoint` | ein Weiterweg geradeaus |
| `bend` | ein Weiterweg, abknickend |
| `branch` | geradeaus weiter plus ein Abzweig |
| `fork` | zwei Wege, keiner geradeaus (Y) |
| `t_junction` | Weg endet, zwei Wege quer nach links und rechts |
| `crossroads` | links, geradeaus, rechts |
| `fan` | drei Wege fächerförmig |
