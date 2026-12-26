class_name RuleOptions
extends Resource
## Regelvarianten: wo DSA2 vom Regelwerk (DSA 3. Edition) abweicht oder einen Fehler hat, wählt je
## ein Schalter das Verhalten. `true` = genau wie DSA2, `false` = nach Regelwerk bzw. mit
## Ergänzung. Die Abweichungen mit Quellen stehen in `docs/regeln/ABWEICHUNGEN_DSA2.md`; jeder
## Schalter hier hat dort eine Zeile mit derselben Kennung.
##
## Drei Voreinstellungen (`dsa2()`, `rulebook()`, `recommended()`) setzen alle Schalter auf einmal; danach lässt
## sich jeder einzeln umstellen (`preset()` meldet dann CUSTOM). Gespeichert wird über den
## Autoload `Settings`.
##
## **Empfohlen** (Nutzerentscheidung 14.11.2026, Startbildschirm „Neues Spiel“, G13.1): echte Fehler behoben, die
## bewusste Spielbalance von DSA2 bleibt – DSA2 bei `RECOMMENDED_DSA2` (A1, A3, A4, A5, A9, A26 …), sonst
## Regelwerk bzw. Ergänzung (auch A28 modern und A29 freie Verteilung der Würfe).

enum Preset { DSA2, RULEBOOK, RECOMMENDED, CUSTOM }
## A37: Meister Eolan nach dem Verrat (drei Stufen, `CHOICES`)
enum EolanBetrayal { ORIGINAL, GAME_OVER, MODERN }
## A2: Schutzschild Gardianum (drei Stufen, `CHOICES`)
enum Gardianum { ORIGINAL, GLOBAL, MODERN }
## A123: Wetter auf dem Kampffeld
enum BoardWeather { ORIGINAL, SNOW_ONLY, MODERN }
## A130: woran man erkennt, wo das erweiterte Kampffeld endet
enum FightBorder { DIMMED, LINE, BOTH }

## Schalter, die bei „Empfohlen“ auf DSA2 bleiben (Spielbalance, keine Fehler)
const RECOMMENDED_DSA2: Array[StringName] = [&"hero_attack_bonus", &"attack_base_from_parry_formula",
	&"no_double_one_success", &"throwing_dagger_plus_nine",
	&"no_single_one_success", &"full_skill_income", &"carrying_dsa2",
	# Nutzerentscheidung 20.11.2026 (G15.6, F20): Standard wie das Original
	&"impossible_march_spoils_night",
	# Nutzerentscheidung 21.11.2026: Steigerungswurf gleichverteilt wie das Original
	&"increase_roll_uniform",
	# Nutzerentscheidung 02.12.2026 (G13.1c): Geld beim Import aus der Schicksalsklinge wie im Original begrenzt
	&"dsa1_import_money_cap",
	# Vorschlag 12.12.2026 (O3): das Mondsichelamulett wirkt nur als Ergänzung, „Empfohlen“ behält das Original
	&"crescent_amulet_without_effect",
	# Playtest PT45 (20.12.2026): DSA2 verbietet Druiden Dolch und Sichel; modern nur als Schalter
	&"druid_no_blades",
	# Nutzervorgabe 22.12.2026: das Würfelprotokoll ist erst einmal aus
	&"rolls_not_logged"]
## Schalter, die einzelne Ereignisse betreffen (im Startbildschirm unter „Ereignisse, Achtung Spoiler“)
const EVENT_OPTIONS: Array[StringName] = [&"horseflies_hero_screen", &"vindaria_after_intro", &"magistrate_small_rewards",
	&"eolan_betrayal", &"blut3_secret_wall_original", &"binge3_first_trap_inactive", &"blutzinnen_alarm_inert",
	&"phextempel_switch_inert", &"dragon_kill_keeps_petrified", &"winter_ambush_every_pass", &"no_ice_surfaces",
	&"basin_pinch_harmless", &"town_camp_thief_only", &"magistrate_certificate_repeat",
	&"rondra_loan_unconditional", &"rondra_fight_beginners_only", &"swamp_witch_always_betrays", &"amulet_pieces_decay",
	&"black_mages_original_waves", &"dragon_ap_split", &"instant_deaths", &"zombie_house_repeatable", &"pursuers_five_fights",
	&"dwarf_grave_sacrilege_without_axe", &"rhino_damage_below_minimum", &"dragon_head_butt_wrong_field", &"animal_fights_as_text",
	&"no_new_monsters"]
## G20.3 (Nutzerentscheidung 02.12.2026): Sackgassen, aus denen das Original keinen Ausweg bietet (`FORUM_ABGLEICH.md`,
## Abschnitt „G20.3 – Entscheidungen“). Ein Sammelschalter (`DEAD_ENDS`, kein eigener Wert) setzt alle Einzelschalter; die
## Oberfläche zeigt sie unter den Ereignissen (Spoiler). Voreinstellung: modern (wie alle Schalter außerhalb von DSA2).
const DEAD_END_OPTIONS: Array[StringName] = [&"phex_offering_no_hint", &"tiefhusen_execution_no_warning",
	&"dragan_jandora_costs_answer", &"falkert_clears_dragan", &"eolan_two_hostages", &"fake_stone_undetectable",
	&"gavron_no_rumour", &"gavron_pauses", &"ailian_single_visit", &"valpor_four_visits", &"gashok_lynch_execution",
	&"leather_lost_locks_stairs", &"kobold_closed_chamber", &"lizards_never_forgive", &"orc_camp_no_warning"]
## Schalter, die (noch) niemand im Spiel sieht: nicht in `option_names` (Oberfläche, Voreinstellungen, Einstellungsdatei)
const HIDDEN_OPTIONS: Array[StringName] = [&"npc_secrets_hidden"]
## Experimentelle Schalter: Jede Voreinstellung lässt sie auf DSA2, einschalten muss man sie selbst. „Empfohlen“ und „Regelwerk“ gelten
## auch dann noch, wenn einer davon modern steht
const EXPERIMENTAL: Array[StringName] = [&"no_fight_extension"]
## Stufenschalter, die nur mit einem anderen Schalter auf „Modern“ wirken (sonst gesperrt); keine Voreinstellung stellt sie um
const DEPENDENT := {&"fight_border": &"no_fight_extension"}
## Name des Sammelschalters in `LABELS`/`SIDES` (kein Schalter dieses Skripts)
const DEAD_ENDS := &"dead_ends"
## Regelvarianten mit mehr als zwei Stufen (Zahl statt Schalter; Oberfläche `RuleChoice`): je Stufe [kurzer Name,
## Beschreibung]. Stufe 0 = wie im Original (Voreinstellung „DSA“), die letzte = modern („Empfohlen“, „Regelwerk“).
const CHOICES := {  # TR
	&"eolan_betrayal": [
		["DSA2", "Wer Meister Eolan anlügt, ertappt wird und aus der Ordensburg flieht, wird beim nächsten Besuch wieder empfangen, als wäre nichts gewesen – die Strafe, die das Spiel dafür enthält, kommt nie vor."],
		["DSA2 wie gemeint", "Kehrt die Gruppe nach dieser Flucht zurück, wird sie umzingelt und eingekerkert: Das Spiel ist verloren."],
		["Modern", "Kehrt die Gruppe zurück, wird sie umzingelt: Sie kann kämpfen, sich ergeben (Keller, Fesseln abstreifen, Flucht durch einen alten Gang) oder Geld und Ausrüstung abgeben und gehen. Kein Spielende."],
	],
	&"gardianum": [
		["DSA2", "Der Zauber kostet Astralenergie, der Schutzschild wird aber nie benutzt – er schützt vor nichts."],
		["Global", "Der Schild schützt alle Helden, wo sie auch stehen, wie in der Schicksalsklinge: Er fängt magischen Schaden ab (Stärke aus eingesetzter Astralenergie und Stufe), bis er aufgebraucht ist."],
		["Modern", "Um den Zaubernden entsteht eine sichtbare Kuppel von drei Schritt (6 Felder) Radius, die mit ihm wandert. Sie fängt jeden magischen Schaden ab und schützt alles, was darin steht – auch Gegner. Die Felder darunter leuchten blau."],
	],
	&"fight_weather": [
		["DSA2", "Auf dem Kampffeld ist immer gutes Wetter: kein Regen, kein Schnee."],
		["Nur Schnee", "Im Winter liegt auf Kampffeldern in der Landschaft Schnee. Es regnet und schneit aber nicht."],
		["Modern", "Regen und Schneeflocken fallen auf das Kampffeld, Wolken werfen Schatten auf den Boden, und im Winter liegt draußen Schnee – je nachdem, wie das Wetter gerade ist."],
	],
	&"fight_border": [
		["Abgedunkelt", "Was nicht mehr zum Kampffeld gehört, ist dunkler."],
		["Rote Linie", "Eine rote Linie fasst das Kampffeld ein, die Umgebung bleibt hell."],
		["Beides", "Eine rote Linie fasst das Kampffeld ein, und die Umgebung ist dunkler."],
	],
}

## A1: Helden bekommen im Nahkampf +4 auf jede Attacke (KAMPF.md 11.2).
## Regelwerk: kein Zuschlag.
@export var hero_attack_bonus := true
## A2 (drei Stufen seit 22.12.2026): Gardianum kostet AE, der Schild wirkt aber nie (KAMPF.md 14.3). „Global“: Schild aus
## AE + Stufe für alle Helden. „Modern“: Kuppel mit 6 Feldern Radius um den Zaubernden (`MagicDome`).
@export var gardianum := Gardianum.MODERN
## A123 (Nutzerwunsch 22.12.2026, drei Stufen): Kein Wetter auf dem Kampffeld. „Nur Schnee“: im Winter verschneite Dekoration
## und Schnee am Boden. „Modern“: dazu Regen, Schneefall und Wolkenschatten (`FightWeather`).
@export var fight_weather := BoardWeather.MODERN
## A130 (Nutzerwunsch 25.12.2026, experimentell): Das Kampffeld steht als Ausschnitt vor dem Sternenhimmel. Modern: Boden und Dekoration
## laufen ringsum weiter und füllen das Bild (`FightSurroundings`), begehbar bleibt nur das Brett. Reine Anzeige.
@export var no_fight_extension := true
## A130: Rand des erweiterten Kampffelds
@export var fight_border := FightBorder.DIMMED
## A101 (Nutzerwunsch 20.12.2026): Blitz (Heldenspruch 49) gelingt immer, ohne Zauberprobe. Modern: Zauberprobe auf KL/IN/GE
## wie jeder andere Spruch; misslingt sie, kostet er die halben AE.
@export var lightning_no_probe := false
## A114 (Nutzerwunsch 22.12.2026): Beschworene, verhexte und besänftigte Wesen lassen sich angreifen, ohne dass es ihre
## Haltung ändert. Modern: sie wenden sich gegen alle (`FightScreen.provoke`) und lassen sich neu bezaubern.
@export var charmed_attack_without_consequence := false
## A115 (Nutzerwunsch 22.12.2026): Beherrschungszauber (besänftigt, verhext, Flucht, Schlaf, Tanz, Fessel, Verwirrung)
## bestehen auf demselben Ziel nebeneinander. Modern: der zuletzt gesprochene löst die früheren ab
## (`CombatMagicDSA2._control`).
@export var control_spells_stack := false
## A116 (Nutzerwunsch 22.12.2026): Amulette und Ringe mit Dauerwirkung (`Hero.WORN_JEWELLERY`) wirken auch im Rucksack und
## in der Hand. Modern: nur angelegt (`Hero.has_effect_of`).
@export var jewellery_works_in_pack := false
## A117 (Nutzerwunsch 22.12.2026): Würfe außerhalb des Kampfs bleiben verborgen. Modern: das Tagebuch führt ein
## Würfelprotokoll (`RollLog`). Voreinstellung DSA2.
@export var rolls_not_logged := true
## A118 (Nutzerwunsch 22.12.2026): Große Verwirrung senkt AT und PA im Kampf um 2. Modern: um 4
## (`CombatMagicDSA2._great_confusion`).
@export var confusion_minus_two := false
## A119 (Nutzerwunsch 22.12.2026): Skelettarius kostet 15 AE. Modern: 7 AE (`Spell.cost`), der untere Wert des
## Regelwerks (7 bis 15 AE).
@export var skelettarius_fifteen_ae := false
## A3: Der Attacke-Grundwert wird mit der Parade-Formel (IN + GE + KK) / 5 gerechnet (aus DSA1
## geerbt, TALENTE.md). Regelwerk: (MU + GE + KK) / 5.
@export var attack_base_from_parry_formula := false
## A4: Bei Proben auf drei Eigenschaften (3W20) sind zwei Einsen kein automatischer Erfolg
## (WUERFELMECHANIK.md). Regelwerk: zwei oder drei Einsen gelingen immer.
@export var no_double_one_success := true
## A5: Der Wurfdolch hat auf jede Entfernung +9 Schaden (Fernkampftabelle Zeile 7, KAMPF.md 15.2,
## vermutlich ein Datenfehler). Ergänzung: Zuschläge wie Wurfmesser/Wurfstern (Zeile 0).
@export var throwing_dagger_plus_nine := true
## A6: Die Kampf-KI handelt wie in DSA2, mit ihren Lücken (z. B. Gegner sprechen nie Sprüche auf die
## eigene Seite, Zauberziele werden erst nach der Wahl geprüft). Ergänzung: „Verbesserte KI“
## (`FightAI`, docs/formate/KAMPF_UI.md 9).
## „Empfohlen“ ist seit 0.9.1.5 die verbesserte KI (Nutzerentscheidung 23.12.2026).
@export var original_ai := false
## A7: Ecliptifactus belebt keinen Schatten, sondern verdoppelt n Runden lang den Waffenschaden
## des Zaubernden. Regelwerk: Der Schatten erhebt sich als eigener Kämpfer
## (`CombatMagicDSA2._ecliptifactus_shadow`, ABWEICHUNGEN_DSA2.md).
@export var ecliptifactus_double_damage := true
## A8: „Sichern“ im Kampfmenü setzt die BP auf 0 und prüft erst danach, ob 3 BP da sind; es wird
## deshalb immer zu „Abwarten“ ohne Paradebonus (Fehler). Echtes Sichern (+3 PA) gibt es
## nur über „Alte Optionen“. Korrektur: „Sichern“ wirkt direkt.
@export var guard_without_effect := true
## A9: Bei Proben auf eine Eigenschaft (1W20) ist eine Eins kein automatischer
## Erfolg, nur die 20 entscheidet (Fehlschlag). Regelwerk: eine Eins gelingt immer.
@export var no_single_one_success := true
## A10: An einigen Stellen zählt eine Probe schon mit Ergebnis 0 als gelungen (Schloss knacken, Phiole lesen, dazu rund
## 35 Proben der Ereignisse: Fallgruben, Geheimtüren, Schwimmen, Schleichen in den Blutzinnen …), obwohl die Probe Überschuss + 1 liefert (vermutlich ein
## Fehler um eins). Korrektur: gelungen erst ab 1 wie überall sonst.
@export var zero_result_success := true
## A11: Die Computerverteilung der Talentversuche beim Stufenaufstieg setzt nach einem
## Erfolg den Fehlversuchszähler auf 1, statt die Steigerung zu zählen: Die Grenze „höchstens n
## Steigerungen je Talent und Stufe“ wirkt nie, ein Talent steigt bis zu sechsmal. Die
## Computerverteilung der Erschaffung kennt gar keine Grenze. Korrektur: Grenzen wie beim
## Selbststeigern.
@export var auto_increase_counter_bug := true
## A12: Für die Zauberliste des Magiers bei der Erschaffung im Anfängermodus nimmt das
## Original das Schulgebiet aus der Tabelle je Zauberfeld mit der Nummer der Schule; ab der
## vierten Schule ist das ein falsches Feld (Bewegung bekommt Elemente, Kampf Hellsicht …). Korrektur:
## das Schulgebiet wie beim Stufenaufstieg.
@export var creation_mage_field_bug := true
## A13: Beim Talentsteigern während der Erschaffung würfelt das Original immer 2–12, auch
## ab TaW 11 (sonst überall 3–18). Korrektur: wie überall.
@export var creation_skill_low_roll := true
## A14: Beim Tollwutanfall gilt der Kranke als beruhigt, wenn mindestens ein Held der Gruppe die
## CH-Probe nicht schafft (das Original wertet die Zahl der Misslungenen verkehrt herum aus); schaffen
## sie alle, misslingt es. Korrektur: beruhigt, wenn alle die Probe schaffen.
@export var rabies_calm_bug := true
## A15: Beim An- und Abhängen am Schlüsselbund läuft die Schleife über einen Eintrag zu
## viel; der 27. ist der Kurzbogen, der sich so wie ein Schlüssel anhängen lässt. Korrektur: nur die
## 26 Schlüssel.
@export var keyring_bow_bug := true
## A16: Der Magierstab ab Stufe 4 senkt die Kosten eines Spruchs über 2 um 2, und die
## AE-Ausgabe zieht beim Magier noch einmal 2 ab (nie unter 0): Sprüche kosten so
## bis zu 4 weniger, Meditation und Sprüche mit 1–2 AE nichts. Korrektur: nur der erste Nachlass.
@export var staff_double_discount := true
## A17: Die Probe des Stabzaubers (`spell_action`) liest die erste Eigenschaft der Tabelle
## und zweimal die zweite; die dritte wird nie benutzt (beim zweiten Stabzauber KL/KL/KL statt
## KL/KL/CH). Korrektur: alle drei.
@export var staff_probe_bug := true
## A18: Hexenspeichel fragt bis zu AE Lebenspunkte ab und zieht 2 AE je Punkt ab; die AE
## fallen dabei nur auf 0 (die Prüfung dagegen vergleicht mit dem falschen Wert und greift nie).
## Korrektur: nur so viele Punkte, wie die AE doppelt bezahlen.
@export var witch_saliva_overdraw := true
## A19: Beim Kaufen verteilt der Laden die Ware auf die Gruppe und hört beim ersten Stück
## auf, das keiner mehr tragen kann (mit Hinweis) – bezahlt wird
## trotzdem der ganze Korb. Korrektur: nur, was die Gruppe bekommen hat.
@export var shop_pays_undelivered := true
## A20: Bei Ingerimms Einzelwundern sind die Aufrufe vertauscht: „wird auf der Stelle
## repariert“ macht die erste heile Waffe magisch, „zur magischen Waffe umgearbeitet“ repariert die
## erste zerbrochene. Korrektur: Die Wirkung passt zum Text.
@export var ingerimm_weapon_swap := true
## A21: „Talent anwenden“ → Tanzen prüft das Talent Musizieren statt Tanzen.
## Korrektur: Tanzen.
@export var dance_probes_music := true
## A22: Bordell, „Amüsieren“ kassiert ein Zehntel des Preises, den die Puffmutter nennt
## (BROTHEL 4: Dukaten pro Kopf, Übernachtung inbegriffen). Korrektur: den genannten Preis.
@export var brothel_amuse_tenth := true
## A23: Bordell, „Übernachten“ rechnet die Schlafstunden als 32 − Stunde, auch nach
## Mitternacht (um 2 Uhr 30 statt 6 Stunden); sie gehen als Schlafqualität in die Regeneration.
## Korrektur: Stunden bis 8 Uhr.
@export var brothel_hours_after_midnight := true
## A24: Lagerhaus: Die Lagerkosten werden beim Hereinkommen nur gemeldet („Ihr bezahlt Eure
## Schulden …“, DEPOT 37), abgebucht werden sie nie; nur wer sie nicht hätte, kommt nicht hinein.
## Korrektur: bezahlen.
@export var depot_fees_unpaid := true
## A25: Lagerhaus, Abholen nach mehr als 365 Tagen: Ein Posten ist verkauft, wenn W100 >
## Tage − 365 – je länger gelagert, desto seltener. Korrektur: W100 ≤ Tage − 365.
@export var depot_overdue_inverted := true
## A26: „Talent anwenden“ in Taverne und Laden bringt den vollen Betrag des Originals
## (ohne Unterschied je Ort): Taschendieb und Falschspielen 500–1000 Heller,
## Akrobatik 10–200, Musizieren und Tanzen 100–300 – im Vergleich zu Preisen und Belohnungen sehr viel.
## Ergänzung: nur `income_percent` Prozent davon.
@export var full_skill_income := true
## A27: Eilmarsch: Zu Beginn jedes Abschnitts rechnet das Original das Tempo ohne Eilmarsch;
## erst die Neuberechnung nach einem Prüfpunkt (1/3 des Abschnitts oder ein früheres Ereignis) wendet
## × 13/10 wieder an. Korrektur: Eilmarsch gilt den ganzen Abschnitt.
@export var forced_march_late := true
## A28: Riesenbremsen (A78): „Abwehrmaßnahmen ergreifen“ öffnet nur die Heldenansicht; schützen kann nur eine dort
## angezündete Fackel, ohne dass das Spiel es sagt. Modern (Voreinstellung des Ports): A78B fragt, ob eine mitgebrachte
## Fackel angezündet wird.
@export var horseflies_hero_screen := false
## A29: Erschaffung: Die 14 Würfe kommen einzeln, und der Spieler legt jeden sofort auf eine noch freie
## Eigenschaft. Ergänzung (Voreinstellung des Ports): alle Würfe auf einmal, die Werte lassen sich danach frei
## zwischen den guten bzw. den schlechten Eigenschaften tauschen.
@export var creation_assign_rolls := false
## A30: Höchstlast KK × 100 Unzen. Regelwerk (DSA3, Nutzerangabe 16.11.2026): KK × 50 Unzen.
## Die Staffel der Bewegungspunkte (C2) bleibt.
@export var carrying_dsa2 := true
## A31: Heptagon misslungen mit W6 = 6 („Erzdämon“): Es erscheint kein Wesen, nur die Strafen (ZfW −5,
## max. AE −W(2..40)). Ergänzung (Nutzerentscheidung 20.11.2026, Voreinstellung des Ports): Dazu erscheint ein
## feindlicher Erzdämon (eigene Figur auf 2 × 2 Feldern, `Archdemon`).
@export var archdemon_no_creature := false
## A32: Eilmarsch unmöglich: Das Original verdirbt trotzdem die nächste Lagernacht (Verlauf 99, wie ein
## Eilmarsch trotz Warnung). Korrektur: nur ein wirklich begonnener Eilmarsch zählt. Standard wie das Original
## (Nutzerentscheidung 20.11.2026, auch bei „Empfohlen“).
@export var impossible_march_spoils_night := true
## A33: Steigerungswurf für Talente und Zauber (Erschaffung und Stufenaufstieg): gleichverteilt
## 2–12 bzw. ab Wert 11 3–18. Regelwerk (DSA3): 2W6 bzw. 3W6 (Glockenkurve). Standard wie das
## Original (Nutzerentscheidung 21.11.2026, auch bei „Empfohlen“).
@export var increase_roll_uniform := true
## A34: Erschaffung, „Werte ändern“: Eine gute Eigenschaft steigt nur, wenn dafür zwei schlechte steigen,
## und sinkt nur zusammen mit zwei schlechten. Ergänzung (Nutzerwunsch 21.11.2026, Voreinstellung des Ports): Minus an
## einer guten Eigenschaft legt einen Punkt in den Vorrat, Plus nimmt zuerst aus dem Vorrat (sonst wie im Original zwei
## schlechte +1); der Vorrat muss vor der Klassenwahl aufgebraucht sein.
@export var creation_exchange_only := false
## A35: Kvirasim K1 setzt `kvirasim_elsurion_quest_state`, das sich die Adresse mit Vindaria Egelbronn in Lowangen (LW16) teilt: Hat die Gruppe den
## Salamanderstein an Gavron verloren, öffnet Vindaria, ohne dass Gavron verfolgt wurde (G15.4, F27). Korrektur
## (Nutzerentscheidung 21.11.2026, Voreinstellung): K1 setzt den Merker nicht, Vindaria öffnet erst nach der Verfolgung.
@export var vindaria_after_intro := false
## A36: Magistrat von Lowangen (LOW47CD Z6/Z7): Spenden bringen 1 bzw. 2 AP je Held; die Zweige mit 10 × bzw. 20 × setzen
## `lowangen_magistrate_small_bonus_given`/279a voraus, die nur sie selbst setzen – tot (G15.4, F30). Ergänzung wie vermutlich gemeint (Nutzerentscheidung
## 21.11.2026, Voreinstellung): Die erste Spende jeder Größe bringt einmal 10 bzw. 20 AP je Held.
@export var magistrate_small_rewards := false
## A37 (drei Stufen): Meister Eolan nach dem Verrat (LOW48 Partner 5, LW7 Fall 4): Wer Eolan anlügt, ertappt wird und zur
## Ruine flieht (Partner 2 Z7 bzw. 3 Z5), müsste `lowangen_order_castle_quest_state` := 4 bekommen; das setzt das Original nie (G15.4, F33).
## ORIGINAL: so; GAME_OVER: wie gemeint, bei der Rückkehr Gefangenschaft (Spielende); MODERN (Nutzerentscheidung 21.11.2026,
## Voreinstellung): umzingelt → Kampf 158, Ergeben (Keller, Fesseln-Probe jedes Helden, Flucht durch einen alten Gang;
## misslungen: Geld und Ausrüstung abgeben) oder gleich Geld und Ausrüstung abgeben.
@export var eolan_betrayal := EolanBetrayal.MODERN
## A38: Blutzinnen Ebene 3, Geheimwände (BZ3-12): Auch der Blick auf (21,12) öffnet die Wand (25,11), (21,12) bleibt stehen
## (G15.4, F42). Korrektur (Nutzerentscheidung 21.11.2026, Voreinstellung): Es öffnet sich die Wand, die man ansieht.
@export var blut3_secret_wall_original := false
## A39: Binge Ebene 3, die erste von drei Bolzenfallen (B3-4, (3,18)) löst nie aus – es fehlt der Aufruf (F44).
## Ergänzung (Nutzerentscheidung 21.11.2026, Voreinstellung): Sie löst einmal aus wie die beiden anderen.
@export var binge3_first_trap_inactive := false
## A40: Blutzinnen Ebene 1 und 2: Lärm wird gezählt, aber nie ausgewertet (Auswertung leer, Alarmmerker `blut1_full_alarm`/265f nie
## gesetzt; E1, G15.4). Ergänzung (Nutzerentscheidung 21.11.2026, Voreinstellung): ab Zähler 100 Alarm („Vollalarm!“) –
## Wachposten in Alarmstärke, Fallgruben scharf, der Stolperdraht löst Alarm aus; 24 Stunden ohne Lärm beenden ihn.
@export var blutzinnen_alarm_inert := false
## A41: Phextempel, Schalterfeld (1,20) schaltet einen Merker, den nichts liest (F52). Ergänzung (Nutzerentscheidung
## 21.11.2026, Voreinstellung): Das Feld entschärft die Fallgrube nebenan, solange sie noch nicht ausgelöst hat.
@export var phextempel_switch_inert := false
## A42: Gibt ein Ereignis einen Gegenstand und hat kein Held mehr Platz, verfällt der Rest ohne Meldung
## (Forum B-35: auch Quest-Gegenstände wie der Geheimgang-Schlüssel). Ergänzung (Nutzerentscheidung 22.11.2026,
## Voreinstellung): Ein Fenster zeigt, was nicht passt; die Gruppe kann im Gepäck Platz schaffen und es dann nehmen.
@export var event_items_lost_when_full := false
## A43: Stufenaufstieg, Kampftalent steigern: AT + ⌈n/2⌉, PA + ⌊n/2⌋ je Steigerung n, bei
## +1 also immer die Attacke (Forum B-50, wie Version 1.02c). Ergänzung (Nutzerentscheidung 22.11.2026, Voreinstellung):
## Der Spieler wählt Attacke oder Parade; verteilt der Computer, abwechselnd (AT bei ungeradem, PA bei geradem Wert).
@export var level_up_always_attack := false
## A44: Schmied: Rüstungen nimmt er nur abgenutzt an (Platz +7); das Bruch-Bit prüft er nur bei Waffen – eine
## zerbrochene Rüstung oder ein zerbrochener Schild wird nie repariert (Forum B-04: der goldene Schild). Korrektur
## (Nutzerentscheidung 22.11.2026, Voreinstellung): auch zerbrochene Rüstungen und Schilde.
@export var smith_refuses_broken_armour := false
## A45: Die Magieresistenz der NPC steht fest in ihren Dateien (STAR/NPC/*.NPC); bei Korima (−7 statt −4), Thurazz (0 statt
## −3) und Vinsalter (2 statt 1) passt sie nicht zur Formel (KL + MU + Stufe)/3 − 2·AG + Klassenzuschlag (Forum B-54).
## Korrektur (Nutzerentscheidung 22.11.2026, Voreinstellung): beim Beitritt nach der Formel.
@export var npc_mr_from_file := false
## A46: Arkandor (Sonderkampf 0x493): Nur seine Gnade (LE ≤ 100) befreit den versteinerten NPC; stirbt er
## vorher, bleibt Ingramosch versteinert (Forum B-46). Korrektur (Nutzerentscheidung 22.11.2026, Voreinstellung): jeder
## Sieg über Arkandor befreit ihn.
@export var dragon_kill_keeps_petrified := false
## A47: Überfälle im Winter (A186, A187, A217, A245): Der Zähler (SECTION Byte 8) soll 1 → 2 → 3 → 4 → 1 laufen, Kampf bei 2 –
## nach dem Kampf bleibt er aber stehen, jeder weitere Winter-Durchgang bringt denselben Kampf. Korrektur
## (Nutzerentscheidung 27.11.2026, Voreinstellung): Nach dem Kampf läuft der Zähler weiter, gekämpft wird jeden vierten
## Winter-Durchgang.
@export var winter_ambush_every_pass := false
## A48: Vereiste Stellen (Ergänzung, Nutzerentscheidung 27.11.2026): Im Original gibt es keine Stelle, an der man über Eis
## gehen müsste – der Zauber Über Eis hätte nichts zu tun. Ergänzung (Voreinstellung): Eisboden am Eisbrunnen im Finale,
## im Winter vereiste Lawinenstrecken (A147–A151) und eine vereiste Schlucht (A111); wer nicht über Eis gehen kann, legt eine
## Akrobatik-Probe ab. An = wie im Original (keine Eisflächen).
@export var no_ice_surfaces := false
## A49: Kohlebecken in der Binge (B2-7, B2-8): Wer sich beim Verschieben die Finger einklemmt (GE-Probe
## misslungen), bekommt nur den Text BB35, keinen Schaden. Ergänzung (Nutzerentscheidung 28.11.2026, Voreinstellung):
## der Held verliert 2 LE.
@export var basin_pinch_harmless := false
## A50 (G16.1): Lager in der Stadt (Modus 1): Ein nächtlicher Vorfall ist immer der Dieb. Ergänzung
## (Nutzerentscheidung 28.11.2026, Voreinstellung): etwa jeder dritte Vorfall ist stattdessen ein Überfall – Bettler,
## streunende Hunde, betrunkene Söldner, Diebe, ein eifersüchtiger Ehemann, die Stadtwache oder Grabräuber; nach einem
## Einleitungstext greifen sie sofort an (`reise_lager.devt`, Phase `town_raid`, `TownFight`). Nur draußen, nicht in
## Herbergen.
@export var town_camp_thief_only := false
## A51 (G20.1c, Forum B-37): Ruß aus der Binge (CH −2, Zustand „rußig“) lässt sich nur dort abwaschen (B5-5, B6-2, B7-10).
## Korrektur (Nutzerentscheidung 28.11.2026, Voreinstellung): nach einer Nacht in der Herberge bzw. im Lager mit Wasser im
## Wasserschlauch ist er ab.
@export var soot_stays := false
## A52 (G20.1c, Forum B-38): Belmart und Menchal geben je Einnahme MR +1 bzw. +2 für 24 Stunden, mehrere zählen zusammen.
## Korrektur (Nutzerentscheidung 28.11.2026, Voreinstellung): je Kraut zählt nur eine Einnahme, eine weitere verlängert sie.
@export var mr_herbs_stack := false
## A53 (G20.1c, Forum B-14): Ehrenbürgerurkunde Lowangens (LOW47CD Z9) mit 100 AP je Held, solange keine Urkunde im Gepäck
## ist – wer sie verkauft, verdient sie wieder. Korrektur (Nutzerentscheidung 28.11.2026, Voreinstellung): nur einmal.
@export var magistrate_certificate_repeat := false
## A54 (G20.3, Forum C-01): Phex-Tempel (PT21): Den Ausgang gibt Phex erst nach einem Opfer von mehr als 50 D frei,
## ohne jeden Hinweis. Modern: Ein Hinweis an der Opferschale (und im Tagebuch) sagt, dass Phex ein großzügiges Opfer
## erwartet; die Schwelle bleibt.
@export var phex_offering_no_hint := false
## A55 (G20.3, Forum C-02/B-33): Tiefhusen (TH12): Nach dem Angriff auf Hensger wird die Gruppe in jeder Tiefhusener
## Herberge hingerichtet (Spielende). Modern: Beim ersten Mal droht der Wirt und wirft die Gruppe hinaus; erst danach
## wie im Original.
@export var tiefhusen_execution_no_warning := false
## A56 (G20.3, Forum C-04): Lowangen (LW18): Dragan gibt je erledigtem Auftrag eine Auskunft; wer die über Jandora
## (`lowangen_dragan_tip_jandora`) nie wählt, findet keinen Weg aus der Stadt. Modern: Nach dem ersten erledigten Auftrag nennt Dragan
## Jandora immer dazu, ohne dass eine Auskunft verbraucht wird.
@export var dragan_jandora_costs_answer := false
## A57 (G20.3, Forum C-05): Lowangen (LW20): Das Gespräch mit Falkert löscht Dragans Auskunft über ihn (`lowangen_dragan_tip_falkert`);
## danach bleibt seine Tür zu. Modern: Falkert bleibt bekannt; nur die Ladensperre (1 bzw. 3 Tage) bleibt.
@export var falkert_clears_dragan := false
## A58 (G20.3, Forum C-06): Ordensburg (LW7): Meister Eolan verlangt zwei Geiseln; mit weniger als drei Helden gibt
## es keinen Ausweg. Modern: Zwei Helden: eine Geisel; ein Held: keine Geisel, sondern 50 D Pfand (fehlt das Geld,
## geht er trotzdem); ab drei Helden wie im Original.
@export var eolan_two_hostages := false
## A59 (G20.3, Forum C-08): Lowangen (LW16): Vindarias „Salamanderstein“ (252) ist eine Fälschung, die man nicht
## erkennen kann. Modern: Beim Aufheben eine Probe auf Magiekunde (ersatzweise KL) des Besten; gelungen: der Stein
## wirkt seltsam leblos, mit Tagebucheintrag.
@export var fake_stone_undetectable := false
## A60 (G20.3, Forum C-09): Lowangen (LW24): Wo Gavron zu finden ist, erfährt man nur zufällig; die Frist läuft
## (Warnung nach 7 Tagen, Ende ab Tag 12). Modern: Jeden Gesprächspartner in Lowangen kann man auf „Gavron“
## ansprechen; mit 50 % kommt der Hinweis, dass er sich abends im Orkentod herumtreibt.
@export var gavron_no_rumour := false
## A61 (G20.3, Forum C-10): Lowangen (LW24): Nachdem man Gavron ignoriert oder gestellt hat, bleibt er 1 bzw. 2 Tage
## aus der Taverne fort. Modern: Gavron kommt jeden Abend wieder.
@export var gavron_pauses := false
## A62 (G20.3, Forum C-11): Lowangen (LW15): Ein Besuch bei Ailian nur auf einen Hinweis verbraucht die Chance;
## danach öffnet er nur nach einer Verfolgung oder Dragans Auskunft. Modern: Nach dem ersten Besuch lässt sich an der
## Tür der Einbruch wählen (Kampf, Beute mit dem Stein).
@export var ailian_single_visit := false
## A63 (G20.3, Forum C-14): Valpor gibt nur bei vier Besuchen Auskunft, danach keine mehr. Modern: Keine
## Besuchsgrenze: ab dem fünften Besuch bleibt der Preis bei 6 D.
@export var valpor_four_visits := false
## A64 (G20.3, Forum C-15): Gashok (G17): Wer den falschen Verdächtigen getötet hat und das Dokument nicht vorweisen
## kann, wird hingerichtet (Spielende). Modern: Keine Hinrichtung: Prügel (LE-Verlust), das Geld ist weg und Gashoks
## Herbergen und Läden sind gesperrt, bis das Dokument abgegeben ist.
@export var gashok_lynch_execution := false
## A65 (G20.3, Forum C-16): Binge (B7-7): Wer das Lederzeug nimmt, dem bleibt die Treppe (15,2) verschlossen, bis
## alle drei Teile zurückliegen; ein verlorenes Teil sperrt die Ebene für immer. Modern: Die Treppe öffnet sich,
## sobald kein Teil des Lederzeugs mehr in der Gruppe ist; verlorene Teile zählen nicht.
@export var leather_lost_locks_stairs := false
## A66 (G20.3, Forum C-18): Binge (B3-12): Der Kobold kann Helden in eine rundum geschlossene Kammer versetzen, aus
## der nur Transversalis herausführt. Modern: Statt der geschlossenen Kammer landet der Held an einem anderen Ziel
## derselben Liste; die verstreute Gruppe bleibt.
@export var kobold_closed_chamber := false
## A67 (G20.3, Forum B-19): Sumpf (SU-5): Wer die Bitte der Echsenmenschen ablehnt oder sie beleidigt, mit dem
## sprechen sie nie wieder. Modern: Ist das Untier (der Schlinger) tot, danken sie und sprechen wie nach einer
## angenommenen Bitte.
@export var lizards_never_forgive := false
## A68 (G13.1c, `IMPORT_DSA1.md`): Beim Import aus der Schicksalsklinge begrenzt das Original das Geld jedes Helden auf
## 1000 Heller; die neue Gruppenkasse ist deren Summe. Modern: Die Gruppenkasse der Schicksalsklinge kommt
## ganz mit.
@export var dsa1_import_money_cap := true
## A69 (G21.1, Forum B-45): Armatrutz mehrfach gezaubert addiert die RS-Boni (zweimal gezaubert RS 20, praktisch
## unverwundbar). Regelwerk (Nutzerentscheidung 09.12.2026): ein neuer Armatrutz ersetzt den noch wirkenden.
@export var armatrutz_stacks := false
## A70 (G21.1, Forum B-68): Bei einem Vorfall weckt die Wache jeden anderen marschfähigen Helden nur mit 30 %;
## die übrigen kämpfen schlafend. Ergänzung (Nutzerentscheidung 09.12.2026): Eine Wache, die nicht eingeschlafen
## ist, weckt alle marschfähigen Helden.
@export var camp_guard_wakes_few := false
## A71 (G21.1, Forum B-64): Das Talent Reiten fragt das Spiel nie ab; bei den Steppenrindern (A32) bleibt der
## Versuch, ein Tier zuzureiten, ohne Wirkung. Ergänzung (Nutzerentscheidung 09.12.2026): A32, A83 und A136 mit
## Reiten-Probe – gelungen Fleisch ohne Kampf (je Held ein Proviantpaket), misslungen abgeworfen (1W6 LE).
@export var riding_without_use := false
## A72 (G21.1, Forum B-17): Die Rondra-Geweihte droht bei der zweiten Begegnung, die Leihgabe bei ehrlosem Kampf
## zurückzufordern, aber nichts prüft das. Ergänzung (Nutzerentscheidung 09.12.2026): Sie warnt schon in A0 vor Gift und
## Hieben gegen Fliehende; wer es danach tut, verliert bei der zweiten Begegnung die 300 AP (die Stufe bleibt).
@export var rondra_loan_unconditional := false
## A73 (G21.1, Forum B-18): Die Rondra-Geweihte im Kampf mit den Orks (A0) erscheint nur, wenn die Gruppe im Schnitt
## unter 101 AP hat. Ergänzung (Nutzerentscheidung 09.12.2026): Erfahrene Gruppen treffen sie auch, bekommen aber nur
## die AP des Kampfs und einen Dank, keine Leihgabe (und damit keine zweite Begegnung).
@export var rondra_fight_beginners_only := false
## A74 (G21.1, Forum B-55): Blaue Keuche (KK, LE-Maximum) und Frostschäden (GE) hinterlassen bleibende Schäden, die
## nichts heilt. Ergänzung (Nutzerentscheidung 09.12.2026): Ein Heiler heilt sie für 100 Dukaten (mit seinem
## Aufschlag) unter „Krankheit heilen“, wenn der Held gerade keine Krankheit hat.
@export var disease_damage_lasting := false
## A75 (G21.1, Forum B-22): Die Hexe im Sumpf verrät die Gruppe immer, sobald sie die Kristallkugel bringt („auch
## Ihr habt meine Tiere getötet“). Ergänzung (Nutzerentscheidung 09.12.2026): Sie warnt beim Auftrag, ihre
## Sumpfrantzen zu verschonen; tötet die Gruppe danach keine, nimmt sie die Kugel friedlich an, gibt Hinweise,
## heilt und bringt je Held 150 AP.
@export var swamp_witch_always_betrays := false
## A77 (Forum B-03, Nutzerentscheidung 12.12.2026, O2): Vor dem Heerlager der Orks vor Lowangen warnt nichts, dass sie
## alles Nichtmagische nehmen. Modern: vor dem Weitergehen eine Warnung mit der Liste, was verloren ginge.
@export var orc_camp_no_warning := false
## A78 (Forum B-07, O3): Das Mondsichelamulett (282) hat keine Wirkung. Ergänzung: getragen MR +1, Hexen und Druiden
## dazu AE-Maximum +5.
@export var crescent_amulet_without_effect := false
## A79 (Forum B-52, O4): Ein Bewusstloser wacht erst ab 5 LE auf – hat Hungern das LE-Maximum darunter gedrückt, nie.
## Modern: ab der Hälfte des erreichbaren LE-Maximums (höchstens 5).
@export var starved_never_wake := false
## A80 (Forum C-22b, O5): Die Amulettteile im Tempel des Namenlosen verfallen nach einer Weile (Zähler, FN2-3).
## Modern: Sie bleiben (der Zähler zählt nicht weiter); der Hinweis beim Aufnehmen kommt immer.
@export var amulet_pieces_decay := false
## A81 (Forum B-47, O1): Die Schwarzmagier an Kreuzung 41 (Kampf 41) kommen mit 10 Gegnern sofort, dann 4, 3 und 3 in den
## Runden 3, 6 und 8. Modern: Wellen von je 5 Gegnern alle 3 Runden (0, 3, 6, 9).
@export var black_mages_original_waves := false
## A82 (Forum B-46, Nutzerentscheidung 12.12.2026): Arkandor bringt 750 AP, aufgeteilt auf die Gruppe (bei sechs Helden je
## 125). Modern: jeder Held bekommt 600 AP.
@export var dragon_ap_split := false
## A83 (Forum B-49): Araxgift lähmt nur (BP −2, AT −1, PA −1), Schaden macht es nicht mehr (in der Schicksalsklinge
## +50 je Treffer). Modern: lähmt und macht dazu W6 Schaden wie das Shurinknollengift.
@export var arax_paralysis_only := false
## A84 (Forum D-15): Die Gunst der Götter ist im Spiel nirgends zu sehen. Modern: Im Tempel lässt sich der Priester
## nach der Gunst seines Gottes fragen; er beschreibt sie in Worten.
@export var god_favour_hidden := false
## A85 (Forum D-15): Gegenstände mit einem Spielzweck tragen beim Ansehen nur ihre Beschreibung. Modern: ein dezenter
## Hinweis, wozu sie gut sein könnten.
@export var item_purpose_hidden := false
## A86 (Forum E-01): Der Kraftgürtel gibt am Körper dauerhaft KK +5. Modern: Er muss aktiviert werden (Benutzen) und
## wirkt dann für genau einen Kampf; fünfmal je Gürtel.
@export var power_belt_permanent := false
## A87 (Forum D-20, E-15): Auch ein mit Analüs erkannter Zaubergegenstand zeigt beim Ansehen nur
## seine Beschreibung. Modern: Ist er erkannt, steht dort seine Wirkung; vorher nur ein Satz über sein Aussehen.
@export var magic_effect_hidden := false
## A88 (Forum E-12): Hesindes Wunder 8 und 9 bewirken nichts. Modern: 8 gibt jedem Helden W20 AP (Sperre 7 Tage),
## 9 jedem Zauberkundigen AE-Maximum +W6, einmal im Spiel.
@export var hesinde_miracles_original := false
## A89 (Forum E-10): Wunden heilen heilt LE in Höhe des TaW, Klarum Purum ist nicht erschwert, das
## Anti-Krankheitselixier kostet 10 D. Modern: TaW + W6, Klarum Purum um die Stufe des stärksten Gifts erschwert, 30 D.
@export var healing_arts_original := false
## A90 (Forum E-09): Druiden haben keine Nähe zur Natur. Modern: im Lager unter freiem Himmel W3 + 1 AE mehr; der
## Vulkanglasdolch in der Hand eines Druiden ist magisch und gibt TP, AT und PA je +1.
@export var druid_original := false
## A100 (Playtest PT45): Druiden dürfen weder Dolch noch Sichel führen (Waffenverbote der Klasse). Modern: Dolch und Sichel
## sind erlaubt, die übrigen Verbote bleiben (`Hero.DRUID_BLADES`).
@export var druid_no_blades := true
## A91 (Forum E-20): Sumpf, glühende Platten, Schmiedehitze, Fallgrube, Spinnennetz, Bärin und der Rauswurf aus der
## Finsterkoppener Halle töten sofort. Modern: schwerer Schaden, aber der Held überlebt mit mindestens 1 LE.
@export var instant_deaths := false
## A92 (Forum E-15, W13): Feueramulett, rotes Amulett, Speer und Zwergengoldschlüssel bewirken nichts, obwohl ihr
## Analüs etwas verspricht. Modern: Feueramulett halbiert Ignifaxius, rotes Amulett gibt Feuerbann, der Speer TP +4 gegen
## Spinnen, der Zwergengoldschlüssel öffnet jede Tür.
@export var analysis_items_without_effect := false
## A93 (Forum Teil F): Das verlassene Haus im Sumpf (SU-11) lässt sich beliebig oft betreten, jedes Mal zwei Zombies.
## Modern: nur einmal; danach stürzt die Tür ein.
@export var zombie_house_repeatable := false
## A94 (Nutzerwunsch 13.12.2026): Auch eine Hexe mit Hexenbesen muss an Gruben, Furten, Wasserfeldern, Eis- und
## Geröllstrecken und Kletterstellen würfeln. Modern: Sie fliegt auf dem Besen hinüber, die Probe gelingt ohne Würfeln
## (Probenknoten mit `auto_success`, `EventHeroes.auto_succeeds`).
@export var no_broom_flight := false
## A120 (Nutzerwunsch 22.12.2026, Ereignis): Die Kämpfe gegen die Bärin (Abschnitte 66, 69) und den Borkenbären (198)
## werden nur erzählt und kosten Lebensenergie. Modern: echte Kämpfe mit eigenen Figuren (Gegnerarten 201–203).
@export var animal_fights_as_text := false
## A121 (Nutzerwunsch 22.12.2026, Ereignis): Mammut, Spinnendämon, Morfu, Wildschwein, Riesenamöbe,
## Achaz-Krieger, Haubenotter, Rattenmeute und Gruftassel kommen nicht vor (für die ersten beiden gibt es im Original nur
## Werte). Modern: eigene Ereignisse mit Kampf (Gegnerarten 52, 76, 204–210), zwei Achaz helfen gegen das Untier (SU-6).
## Ebenso Gargyl, Tatzelwurm, Warzennashorn (Abschnitt 31), Bergtroll und der Nachtalp im Lager (211–215); „Geister bannen“
## wirkt im Kampf gegen ihn. Ein Viertel der Zufallsbegegnungen bringt gewöhnliche neue Gegner, auch im Sumpf (`NEUE` in
## tools/dsa_ereignisse/reise_zufall.py).
@export var no_new_monsters := false
## A122 (Nutzerwunsch 22.12.2026): Kampffelder nur mit den Objekten des Originals. Modern: Teile davon sind gegen eigene
## Varianten mit denselben Feldern getauscht, dazu Zusätze, Wandschmuck und flache Zier (`FightDecor`). Unabhängig von A121.
@export var no_new_decorations := false
## A129 (Nutzerwunsch 23.12.2026): Keine Bäche, Teiche und Sumpflöcher auf den Kampffeldern, die übrige neue Dekoration bleibt.
## Modern: Wasser wie bisher (nur mit A122).
@export var no_fight_water := false
## A124 (Nutzerwunsch 22.12.2026): Im Winter trägt das Eis auf Flüssen, Teichen und Sümpfen immer. Modern: es kann brechen –
## Schwimmen +3 oder 2W6 SP, nach dem Kampf drohen Frostschäden (`FightTerrain`, `ColdBath`). Wasser gibt es nur mit A122.
@export var ice_never_breaks := false
## A125 (Nutzerwunsch 22.12.2026): Beute gibt es erst nach dem Sieg, geworfene Waffen kommen erst dann zurück. Modern: „Gegenstände –
## Gegenstand aufheben“ hebt geworfene und weggeworfene Gegenstände auf (3 BP) und durchsucht Tote (immer 5 BP; `FightLoot`).
@export var no_fight_pickup := false
## A126 (Nutzerwunsch 22.12.2026): In den Tavernen bleibt es friedlich. Modern: Raufereien ohne Waffen und ohne Tote, zufällig (sehr
## selten), nach verpatzten Auftritten, entdecktem Falschspiel oder auf eigenen Wunsch (`TavernBrawl`, `Brawl`).
@export var no_tavern_brawls := false
## A127 (Nutzerwunsch 22.12.2026): Es gibt keine Packesel. Modern: beim Krämer auf dem Marktplatz zu kaufen; er trägt 32 Gegenstände
## und 4.000 Unzen und steht im Kampf mit auf dem Brett (`PackDonkey`, `FightDonkey`), dazu das Stichwort „Esel“ (`OwnTopics`).
@export var no_pack_donkey := false
## A131 (Nutzerwunsch 25.12.2026): Schwer verletzte Helden kämpfen weiter, solange sie stehen. Modern: Probe auf Selbstbeherrschung;
## misslingt sie, fliehen sie und gehorchen nicht mehr (`FightPanic`).
@export var no_panic := false
## A132 (Nutzerwunsch 25.12.2026): Gegner kämpfen weiter, auch wenn ihr Anführer oder die halbe Gruppe gefallen ist. Modern:
## Menschenähnliche legen dann eine Mutprobe ab; misslingt sie, fliehen sie (`FightMorale`).
@export var no_enemy_morale := false
## A133 (Nutzerwunsch 25.12.2026): Die Gegner sehen aus wie im Original, viele Arten teilen sich eine Figur. Modern: die eigenen
## Kampffiguren, wo sie zu den Ereignissen passen (`EnemyFigures`); je Kampf im Inspector der Gegner einstellbar.
@export var old_enemy_figures := false
## A95 (Forum B-31, Nutzerentscheidung 14.12.2026): Die Verfolger des Salamandersteins greifen höchstens fünfmal an; ab
## dem zweiten Kampf bringen schon bekannte Gegnerarten nur ein Zehntel ihrer AP. Modern: Sie greifen an, solange die
## reisende Gruppe den Stein trägt, und bekannte Arten bringen in diesen Kämpfen ein Viertel.
@export var pursuers_five_fights := false
## A96 (Forum B-67, Nutzerentscheidung 14.12.2026): Gegner, die aus dem Kampf entkommen, bringen keine AP. Modern: Bei
## einem Sieg bringt jeder entkommene Gegner 75 % seiner AP, seine Art gilt danach als besiegt.
@export var fled_enemies_no_ap := false
## A97 (Nutzerentscheidung 14.12.2026, `docs/analyse/3_VORSCHLAEGE_TALENTE.md`, `4_VORSCHLAEGE_ZAUBER.md`): Viele Talente
## und Zauber haben im Original kaum Verwendung, manche Sprüche gar keine Wirkung. Modern: zusätzliche Proben und Inhalte,
## die sie nutzen (Hexenblick bei Gerlanje, Solidirid an Schlucht und Hängebrücke, Aeolitus, Destructibo gegen
## unheilige Gegenstände, Abvenenum, Chamaeleoni und Dunkelheit außerhalb des Kampfs).
@export var no_extra_probes := false
## A98 (Nutzerentscheidung 15.12.2026, `docs/analyse/4_VORSCHLAEGE_ZAUBER.md` Z-12): Exposami zeigt nur im Kampf, welche
## Gegner noch kommen. Modern: Außerhalb des Kampfs wirkt er für 4 AE einen Tag (`ExposamiSense`) – die Hinterhalte A97,
## A99 und A250 sind aufgedeckt (10 AP), jeder Kampf beginnt mit einer Runde der Helden nur für Fernkampf und Zauber, die
## Kampfanzeige zählt die Gegnerwellen, und beim Betreten eines Dungeons spürt die Gruppe Gefangene samt Richtung.
@export var exposami_without_effect := false
## Verborgen (Nutzerentscheidung 15.12.2026, Z-14): Respondami und Sensibar zeigen bei einem Gast-NPC nur dessen Antworttext.
## Aus: beim ersten Mal je NPC ein Geheimnis dahinter (`MagicDSA2.NPC_SECRETS`, 10 AP). Noch nicht entschieden, ob es ins
## Spiel kommt – darum nicht in der Oberfläche, nicht in den Voreinstellungen und nicht im Spielstand (`HIDDEN_OPTIONS`);
## nur hier im Inspector von `autoload/Settings.tscn` bzw. im Skript umzustellen.
@export var npc_secrets_hidden := true
## A99 (Nutzerentscheidung 15.12.2026, `docs/analyse/4_VORSCHLAEGE_ZAUBER.md` Z-03): Mutabili hat keine Wirkung. Modern:
## An seine Stelle tritt der Hexenfluch Hagelschlag (`Hailstorm`) – eigene Gruppe „Hexenflüche“, nur für Hexen, im Kampf
## 1W6+4 SP für jeden auf 3 × 3 Feldern, Helden eingeschlossen.
@export var mutabili_original := false
## A102 (Abgleich 21.12.2026): Nach der Shurinknolle kommt in der Genesung ein Punkt KK bzw. GE nur alle 128 Schritte
## (gut 10 Stunden) zurück; wer sie in der Genesung erneut nimmt, wird nicht wieder vergiftet. Modern: ein Punkt je
## Stunde; erneut genommen beginnt eine neue Vergiftung, ausstehende Punkte bleiben.
@export var shurin_recovery_original := false
## A103 (Abgleich 21.12.2026): Blaue Keuche steckt die Gefährten mit Dumpfschädel an, und Dumpfschädel wird nur zu 4 %
## je Tag zur Blauen Keuche. Modern: Ansteckung mit Blauer Keuche, 5 %.
@export var disease_spread_original := false
## A104 (Abgleich 21.12.2026): Meditation bei wenig LE kostet LE und bringt keine AE. Modern: kein LE-Verlust, wenn
## nichts umzuwandeln bleibt.
@export var meditation_low_life_loss := false
## A105 (Abgleich 21.12.2026): Nihilatio Gravitas bietet Stufen bis zum Größeren aus Heldenstufe und AE/5 an. Modern: bis
## zum Kleineren.
@export var weightless_field_overoffer := false
## A106 (Abgleich 21.12.2026): Spurlos trittlos fährtenlos gelingt immer, ohne Zauberprobe. Modern: Probe wie jeder
## Spruch, misslungen die halben AE.
@export var trackless_no_probe := false
## A107 (Abgleich 21.12.2026): Steigert der Computer die Zauber, gehen Hexe und Druide ihre Listen nur zweimal durch.
## Modern: dreimal wie die Elfen (eigene Sprüche, Liste, eigene Sprüche).
@export var auto_spells_two_passes := false
## A108 (Abgleich 21.12.2026, Ereignis B4-11): Wer im Zwergengrab der Binge die Axt nehmen will, frevelt auch ohne Platz
## im Gepäck (Ingerimm −100, Hausverbot in Finsterkoppen). Modern: Frevel erst mit der Axt im Gepäck.
@export var dwarf_grave_sacrilege_without_axe := false
## A109 (Abgleich 21.12.2026, Reiseereignis A31): Das Warzennashorn kann trotz Mindestschaden 5 weniger anrichten.
## Modern: immer mindestens 5 LE.
@export var rhino_damage_below_minimum := false
## A110 (Abgleich 21.12.2026): Wird die Gruppe vor der Stadtgarde nur teilweise versprengt, entkommt ein Held weniger als
## ausgewürfelt (bei einer 1 keiner). Modern: so viele, wie ausgewürfelt.
@export var guard_escape_one_too_few := false
## A111 (Abgleich 21.12.2026, Bugfix-Fassung 8): In der Steppe überdeckt das Orkband die Räuber, W60 6–15 bleibt ohne
## Begegnung. Modern: Räuber bei 1–5, Orks bei 6–15.
@export var steppe_encounter_gap := false
## A112 (Abgleich 21.12.2026, Bugfix-Fassung 191): Erster Gegnertrupp eines Dungeonlagers: Mindestzahl und Anzahl mit zwei
## verschiedenen W11. Modern: ein Wurf für beides.
@export var camp_dungeon_count_two_rolls := false
## A113 (Abgleich 21.12.2026, Bugfix-Fassung 189, Ereignis): Der Kopfstoß des Drachen auf (8,8)/(9,8) trifft statt (9,8)
## das Feld (9,0), ein Held auf (9,8) bleibt heil. Modern: (9,8).
@export var dragon_head_butt_wrong_field := false

## Anteil in Prozent, den Gaunereien und Auftritte ohne A26 bringen (kein Schalter, gilt für keine
## Voreinstellung; steht ebenfalls im Abschnitt `rules`)
@export_range(1, 100) var income_percent := 25
## Zahlenwerte neben den Schaltern (gespeichert wie diese)
const VALUE_NAMES: Array[StringName] = [&"income_percent", &"eolan_betrayal", &"gardianum", &"fight_weather", &"fight_border"]


## Themen und Unterthemen der Schalter (Nutzerwunsch 20.11.2026) für den Startbildschirm und das Optionsmenü:
## [[Thema, [[Unterthema, [Schalter …]], …]], …]. Die Ereignis-Schalter (`EVENT_OPTIONS`) stehen eigens („Spoiler“).
const CATEGORIES: Array = [  # TR
	["Kampf", [
		["Angriff und Abwehr", [&"hero_attack_bonus", &"attack_base_from_parry_formula", &"guard_without_effect"]],
		["Waffen", [&"throwing_dagger_plus_nine", &"arax_paralysis_only"]],
		["Kampfzauber", [&"gardianum", &"ecliptifactus_double_damage", &"archdemon_no_creature",
			&"armatrutz_stacks", &"lightning_no_probe",
			&"charmed_attack_without_consequence", &"control_spells_stack",
			&"confusion_minus_two", &"skelettarius_fifteen_ae"]],
		["Heilkunde", [&"healing_arts_original"]],
		["Helden", [&"no_panic"]],
		["Gegner", [&"original_ai", &"no_enemy_morale", &"fled_enemies_no_ap", &"old_enemy_figures"]],
		["Kampffeld", [&"no_new_decorations", &"no_fight_water", &"fight_weather", &"ice_never_breaks", &"no_fight_pickup",
			&"no_fight_extension", &"fight_border"]],
	]],
	["Proben und Würfel", [
		["Erfolg und Misserfolg", [&"no_double_one_success", &"no_single_one_success", &"zero_result_success"]],
	]],
	["Helden", [
		["Erschaffung", [&"creation_assign_rolls", &"creation_exchange_only", &"creation_mage_field_bug",
			&"creation_skill_low_roll"]],
		["Steigern", [&"increase_roll_uniform", &"auto_increase_counter_bug", &"level_up_always_attack",
			&"auto_spells_two_passes"]],
		["Talente", [&"dance_probes_music", &"full_skill_income", &"riding_without_use"]],
		["Traglast", [&"carrying_dsa2"]],
		["Krankheiten und Zustände", [&"rabies_calm_bug", &"soot_stays", &"disease_damage_lasting",
			&"starved_never_wake", &"shurin_recovery_original", &"disease_spread_original"]],
		["Begleiter", [&"npc_mr_from_file"]],
		["Import aus der Schicksalsklinge", [&"dsa1_import_money_cap"]],
	]],
	["Magie", [
		["Magierstab", [&"staff_double_discount", &"staff_probe_bug"]],
		["Sprüche und Meditation", [&"meditation_low_life_loss", &"weightless_field_overoffer", &"trackless_no_probe"]],
		["Hexen", [&"witch_saliva_overdraw", &"no_broom_flight", &"mutabili_original"]],
		["Mehr Inhalt", [&"no_extra_probes", &"exposami_without_effect"]],
		["Druiden", [&"druid_original", &"druid_no_blades"]],
		["Kräuter", [&"mr_herbs_stack"]],
	]],
	["Gegenstände", [
		["Besondere Gegenstände", [&"jewellery_works_in_pack", &"keyring_bow_bug", &"crescent_amulet_without_effect", &"power_belt_permanent",
			&"item_purpose_hidden", &"magic_effect_hidden", &"analysis_items_without_effect"]],
		["Gepäck", [&"event_items_lost_when_full", &"no_pack_donkey"]],
	]],
	["Städte und Gebäude", [
		["Läden", [&"shop_pays_undelivered"]],
		["Tempel", [&"ingerimm_weapon_swap", &"god_favour_hidden", &"hesinde_miracles_original"]],
		["Schmieden", [&"smith_refuses_broken_armour"]],
		["Tavernen", [&"no_tavern_brawls"]],
		["Weitere Häuser", [&"brothel_amuse_tenth", &"brothel_hours_after_midnight"]],
		["Lagerhäuser", [&"depot_fees_unpaid", &"depot_overdue_inverted"]],
		["Stadtgarde", [&"guard_escape_one_too_few"]],
	]],
	["Reise und Lager", [
		["Eilmarsch", [&"forced_march_late", &"impossible_march_spoils_night"]],
		["Lager", [&"camp_guard_wakes_few", &"camp_dungeon_count_two_rolls"]],
		["Zufallsbegegnungen", [&"steppe_encounter_gap"]],
	]],
	["Tagebuch", [
		["Würfelprotokoll", [&"rolls_not_logged"]],
	]],
]


## Thema je Schalter (Nutzerwunsch 20.11.2026: ohne Kennung) und je Seite eine genaue Beschreibung: `SIDES[option]`
## = [DSA2 (Schalter an, links), modern (Schalter aus, rechts)]; die Oberfläche zeigt die Beschreibung der gewählten
## Seite (`RuleSwitch`). Die Kennungen A1 … stehen nur im Register `docs/regeln/ABWEICHUNGEN_DSA2.md` (`IDS`).
const LABELS := {  # TR
	&"hero_attack_bonus": "Attacke-Bonus der Helden im Nahkampf",
	&"gardianum": "Zauber Gardianum",
	&"lightning_no_probe": "Zauber Blitz",
	&"charmed_attack_without_consequence": "Angriff auf bezauberte und beschworene Wesen",
	&"control_spells_stack": "Mehrere Beherrschungszauber auf einem Ziel",
	&"confusion_minus_two": "Zauber Große Verwirrung",
	&"skelettarius_fifteen_ae": "Zauber Skelettarius",
	&"attack_base_from_parry_formula": "Grundwert der Attacke",
	&"no_double_one_success": "Zwei Einsen bei Talent- und Zauberproben",
	&"throwing_dagger_plus_nine": "Schaden des Wurfdolchs",
	&"original_ai": "Kampfverhalten der Gegner",
	&"ecliptifactus_double_damage": "Zauber Ecliptifactus",
	&"guard_without_effect": "Kampfbefehl „Sichern“",
	&"no_single_one_success": "Eine Eins bei Eigenschaftsproben",
	&"zero_result_success": "Proben, die um genau einen Punkt verfehlt werden",
	&"auto_increase_counter_bug": "Steigern durch den Computer",
	&"creation_mage_field_bug": "Zauberliste neuer Magier, wenn der Computer verteilt",
	&"creation_skill_low_roll": "Talente steigern bei der Erschaffung",
	&"rabies_calm_bug": "Tollwütigen Helden beruhigen",
	&"keyring_bow_bug": "Schlüsselbund",
	&"staff_double_discount": "Rabatt durch den Magierstab (ab Stufe 4)",
	&"staff_probe_bug": "Probe für den zweiten Stabzauber",
	&"witch_saliva_overdraw": "Zauber Hexenspeichel",
	&"shop_pays_undelivered": "Einkauf, wenn die Gruppe nicht alles tragen kann",
	&"ingerimm_weapon_swap": "Ingerimms Wunder im Tempel",
	&"dance_probes_music": "Talent Tanzen in der Taverne",
	&"brothel_amuse_tenth": "Preis fürs Amüsieren",
	&"brothel_hours_after_midnight": "Übernachten nach Mitternacht",
	&"depot_fees_unpaid": "Kosten im Lagerhaus",
	&"depot_overdue_inverted": "Ware länger als ein Jahr im Lagerhaus",
	&"full_skill_income": "Einnahmen aus Taschendiebstahl, Falschspiel und Auftritten",
	&"forced_march_late": "Eilmarsch auf der Reise",
	&"horseflies_hero_screen": "Riesenbremsen auf der Reise",
	&"creation_assign_rolls": "Würfeln bei der Erschaffung",
	&"carrying_dsa2": "Traglast der Helden",
	&"archdemon_no_creature": "Heptagon misslingt mit einer 6",
	&"impossible_march_spoils_night": "Eilmarsch, der nicht möglich ist",
	&"increase_roll_uniform": "Würfel beim Steigern von Talenten und Zaubern",
	&"creation_exchange_only": "Gute Eigenschaften umverteilen bei der Erschaffung",
	&"vindaria_after_intro": "Vindaria Egelbronn in Lowangen",
	&"magistrate_small_rewards": "Spenden an den Magistrat von Lowangen",
	&"eolan_betrayal": "Rückkehr zu Meister Eolan nach einem Verrat",
	&"blut3_secret_wall_original": "Zwei Geheimwände nahe beieinander",
	&"binge3_first_trap_inactive": "Eine von drei Fallen in einem Gang",
	&"blutzinnen_alarm_inert": "Alarm in einer Festung",
	&"phextempel_switch_inert": "Eine Bodenplatte neben einer Falle",
	&"event_items_lost_when_full": "Gefundenes, wenn das Gepäck voll ist",
	&"level_up_always_attack": "Kampftalent steigern beim Stufenaufstieg",
	&"smith_refuses_broken_armour": "Zerbrochene Rüstung beim Schmied",
	&"npc_mr_from_file": "Magieresistenz der Begleiter",
	&"dragon_kill_keeps_petrified": "Der versteinerte Begleiter im Endkampf",
	&"winter_ambush_every_pass": "Überfälle auf winterlichen Wegen",
	&"no_ice_surfaces": "Vereiste Stellen",
	&"basin_pinch_harmless": "Schwere Becken verschieben",
	&"town_camp_thief_only": "Nächte im Freien in Städten",
	&"soot_stays": "Ruß im Gesicht",
	&"mr_herbs_stack": "Kräuter gegen Magie",
	&"magistrate_certificate_repeat": "Eine Urkunde für Spender",
	&"dead_ends": "Sackgassen entschärfen (alle unten)",
	&"phex_offering_no_hint": "Ausgang aus dem Phex-Tempel",
	&"tiefhusen_execution_no_warning": "Nach dem Angriff auf Hensger",
	&"dragan_jandora_costs_answer": "Dragans Auskunft über Jandora",
	&"falkert_clears_dragan": "Falkert und Dragans Auskunft",
	&"eolan_two_hostages": "Geiseln in der Ordensburg",
	&"fake_stone_undetectable": "Der falsche Salamanderstein",
	&"gavron_no_rumour": "Wo steckt Gavron?",
	&"gavron_pauses": "Gavron in der Taverne",
	&"ailian_single_visit": "Ailians Tür",
	&"valpor_four_visits": "Besuche bei Valpor",
	&"gashok_lynch_execution": "Der Lynchmob in Gashok",
	&"leather_lost_locks_stairs": "Das Lederzeug in der Binge",
	&"kobold_closed_chamber": "Der Kobold in der Binge",
	&"lizards_never_forgive": "Das Echsendorf",
	&"dsa1_import_money_cap": "Geld importierter Helden",
	&"armatrutz_stacks": "Zauber Armatrutz mehrfach",
	&"camp_guard_wakes_few": "Wachen im Lager",
	&"riding_without_use": "Talent Reiten bei den Steppenrindern",
	&"rondra_loan_unconditional": "Leihgabe der Rondra",
	&"rondra_fight_beginners_only": "Rondra-Geweihte für erfahrene Gruppen",
	&"disease_damage_lasting": "Bleibende Krankheitsschäden",
	&"swamp_witch_always_betrays": "Hexe im Sumpf",
	&"orc_camp_no_warning": "Warnung vor dem Orklager",
	&"crescent_amulet_without_effect": "Mondsichelamulett",
	&"jewellery_works_in_pack": "Amulette und Ringe anlegen",
	&"rolls_not_logged": "Würfe außerhalb des Kampfs",
	&"starved_never_wake": "Aufwachen nach dem Hungern",
	&"amulet_pieces_decay": "Amulettteile im Tempel des Namenlosen",
	&"black_mages_original_waves": "Wellen der Schwarzmagier",
	&"dragon_ap_split": "Abenteuerpunkte für den Drachen",
	&"arax_paralysis_only": "Araxgift",
	&"god_favour_hidden": "Gunst der Götter im Tempel erfragen",
	&"magic_effect_hidden": "Wirkung erkannter Zaubergegenstände",
	&"hesinde_miracles_original": "Hesindes Wunder",
	&"healing_arts_original": "Wunden heilen, Klarum Purum, Anti-Krankheitselixier",
	&"druid_original": "Druiden und die Natur",
	&"druid_no_blades": "Dolch und Sichel der Druiden",
	&"instant_deaths": "Sofortiger Tod in Fallen und Gefahren",
	&"analysis_items_without_effect": "Feueramulett, rotes Amulett, Speer, Zwergengoldschlüssel",
	&"zombie_house_repeatable": "Verlassenes Haus im Sumpf",
	&"animal_fights_as_text": "Kämpfe gegen Bären",
	&"no_new_monsters": "Neue Gegner",
	&"no_new_decorations": "Neue Dekorationen",
	&"no_fight_water": "Wasser auf Kampffeldern",
	&"fight_weather": "Wettereffekte im Kampf",
	&"no_fight_extension": "Erweiterte Kampffelder (experimentell)",
	&"fight_border": "Rand der erweiterten Kampffelder",
	&"ice_never_breaks": "Wasser als Eis im Winterkampf",
	&"no_tavern_brawls": "Tavernenraufereien",
	&"no_pack_donkey": "Packesel",
	&"no_panic": "Panik bei schweren Wunden",
	&"no_enemy_morale": "Moral der Gegner",
	&"old_enemy_figures": "Neue Figuren in bestehenden Kämpfen",
	&"no_fight_pickup": "Gegenstände während des Kampfes einsammelbar",
	&"no_broom_flight": "Flug auf dem Hexenbesen",
	&"pursuers_five_fights": "Verfolger des Salamandersteins",
	&"no_extra_probes": "Zusätzliche Talent- und Zauberproben (mehr Content)",
	&"exposami_without_effect": "Exposami spürt lebende Wesen",
	&"mutabili_original": "Hexenfluch Hagelschlag statt Mutabili",
	&"fled_enemies_no_ap": "Abenteuerpunkte für entkommene Gegner",
	&"item_purpose_hidden": "Hinweise zu Gegenständen",
	&"power_belt_permanent": "Kraftgürtel",
	&"shurin_recovery_original": "Shurinknollengift",
	&"disease_spread_original": "Dumpfschädel und Blaue Keuche",
	&"meditation_low_life_loss": "Meditation mit wenig Lebensenergie",
	&"weightless_field_overoffer": "Zauber Nihilatio Gravitas",
	&"trackless_no_probe": "Zauber Spurlos trittlos fährtenlos",
	&"auto_spells_two_passes": "Zauber steigern durch den Computer (Hexe, Druide)",
	&"dwarf_grave_sacrilege_without_axe": "Axt aus dem Zwergengrab in der Binge",
	&"rhino_damage_below_minimum": "Schaden durch das Warzennashorn",
	&"guard_escape_one_too_few": "Flucht vor der Stadtgarde",
	&"steppe_encounter_gap": "Zufallsbegegnungen in der Steppe",
	&"camp_dungeon_count_two_rolls": "Gegnerzahl im Dungeonlager",
	&"dragon_head_butt_wrong_field": "Kopfstoß des Drachen",
}
const SIDES := {  # TR
	&"shurin_recovery_original": [
		"Nach dem Gift kommt nur etwa alle zehn Stunden ein Punkt Körperkraft bzw. Gewandtheit zurück. Wer die Knolle in der Genesung erneut nimmt, wird nicht wieder vergiftet.",
		"In der Genesung kommt jede Stunde ein Punkt zurück. Wer die Knolle erneut nimmt, wird wieder vergiftet; was noch zurückkommen soll, bleibt erhalten."],
	&"disease_spread_original": [
		"Wer an Blauer Keuche leidet, steckt die Gefährten mit Dumpfschädel an; Dumpfschädel wird zu 4 % je Tag zur Blauen Keuche.",
		"Blaue Keuche steckt mit Blauer Keuche an; Dumpfschädel wird zu 5 % je Tag zur Blauen Keuche."],
	&"meditation_low_life_loss": [
		"Wer mit wenig Lebensenergie meditiert, verliert trotzdem LE und gewinnt keine Astralenergie.",
		"Bleibt nichts umzuwandeln, kostet die Meditation keine LE; nur der Einsatz von 1 AE ist weg."],
	&"weightless_field_overoffer": [
		"Der Zauber bietet so viele Schritt an, wie die Stufe oder die AE erlauben – das Größere, auch wenn die AE nicht reichen.",
		"Der Zauber bietet höchstens so viele Schritt an, wie Stufe und AE beide erlauben."],
	&"trackless_no_probe": [
		"Spurlos trittlos fährtenlos gelingt immer, ohne Zauberprobe.",
		"Spurlos trittlos fährtenlos braucht eine Zauberprobe wie jeder andere Spruch; misslingt sie, kostet er die halben AE."],
	&"auto_spells_two_passes": [
		"Steigert der Computer die Zauber einer Hexe oder eines Druiden, geht er die Listen nur zweimal durch.",
		"Er geht sie dreimal durch wie bei den Elfen: eigene Sprüche, feste Liste, noch einmal die eigenen Sprüche."],
	&"dwarf_grave_sacrilege_without_axe": [
		"Wer die Axt aus einem Zwergengrab nehmen will, frevelt auch dann, wenn niemand Platz für sie hat.",
		"Der Frevel zählt erst, wenn die Axt im Gepäck ist; passt sie nicht, bleibt sie ohne Folgen liegen."],
	&"rhino_damage_below_minimum": [
		"Wen das Warzennashorn umrennt, der kann trotz des vorgesehenen Mindestschadens von 5 LE weniger verlieren.",
		"Wer umgerannt wird, verliert immer mindestens 5 LE."],
	&"guard_escape_one_too_few": [
		"Wird die Gruppe auf der Flucht vor der Stadtgarde nur teilweise versprengt, entkommt ein Held weniger als ausgewürfelt; bei einer 1 entkommt keiner.",
		"Es entkommen so viele Helden, wie ausgewürfelt wurden; die übrigen kommen in den Kerker."],
	&"steppe_encounter_gap": [
		"In der Steppe fällt jede sechste Zufallsbegegnung aus, und Orks kommen öfter als Räuber, weil sich zwei Würfelbereiche überdecken.",
		"Jeder Würfelbereich hat seine Begegnung: Räuber bei 1–5, Orks bei 6–15."],
	&"camp_dungeon_count_two_rolls": [
		"Beim ersten Gegnertrupp im Dungeonlager werden Mindestzahl und Anzahl mit zwei verschiedenen Würfen bestimmt.",
		"Ein Wurf bestimmt beides."],
	&"dragon_head_butt_wrong_field": [
		"Zielt der Drache im Endkampf mit dem Kopf auf die beiden Felder vor seinem Hals, trifft er nur das linke; wer rechts davon steht, bleibt heil.",
		"Der Kopfstoß trifft beide Felder."],
	&"orc_camp_no_warning": [
		"Vor dem Heerlager der Orks vor Lowangen warnt nichts: Wer weitergeht, verliert alles Nichtmagische.",
		"Bevor die Gruppe auf das Heerlager zugeht, sagt eine Warnung, was die Orks nehmen werden (mit Liste) und was bleibt (Geld, Magisches). Man kann umdrehen und Sachen einlagern."],
	&"jewellery_works_in_pack": [
		"Magische Amulette und Ringe wirken auch, wenn sie nur im Rucksack liegen.",
		"Magische Amulette und Ringe wirken nur, wenn sie angelegt sind – am Hals bzw. am Finger, nicht in der Hand oder im Rucksack."],
	&"rolls_not_logged": [
		"Was das Spiel außerhalb des Kampfs würfelt, erfahrt Ihr nicht.",
		"Das Tagebuch führt ein Würfelprotokoll: Dort steht jeder Wurf außerhalb des Kampfs – Proben, Krankheiten, Wetter, Reise und Lager, auch wenn nichts geschehen ist. Vorsicht: Das verrät manches, was das Spiel sonst verschweigt."],
	&"crescent_amulet_without_effect": [
		"Das Mondsichelamulett hat keine Wirkung.",
		"Das Mondsichelamulett gibt getragen MR +1; Hexen und Druiden bekommen dazu AE +5."],
	&"starved_never_wake": [
		"Ein Bewusstloser wacht erst ab 5 LE auf. Hat langes Hungern das LE-Maximum darunter gesenkt, wacht der Held nie mehr auf, bis ein Heiler den Verlust zurückgibt.",
		"Ein Bewusstloser wacht ab der Hälfte seines erreichbaren LE-Maximums auf (höchstens 5 LE), auch wenn Hungern das Maximum gesenkt hat."],
	&"dragon_ap_split": [
		"Der Sieg über den Drachen bringt 750 AP, die sich die Gruppe teilt.",
		"Der Sieg über den Drachen bringt jedem Helden 600 AP."],
	&"arax_paralysis_only": [
		"Araxgift lähmt den Getroffenen nur (weniger Bewegung, Attacke und Parade), Schaden macht es nicht.",
		"Araxgift lähmt den Getroffenen und richtet dazu W6 Schaden an."],
	&"god_favour_hidden": [
		"Wie die Götter zur Gruppe stehen, erfährt man nirgends.",
		"Im Tempel kann man den Priester nach der Gunst seines Gottes fragen; er beschreibt sie in Worten."],
	&"item_purpose_hidden": [
		"Gegenstände zeigen beim Ansehen nur ihre gewöhnliche Beschreibung.",
		"Gegenstände, die im Spiel einen Zweck haben, tragen beim Ansehen einen dezenten Hinweis, wozu sie gut sein könnten."],
	&"magic_effect_hidden": [
		"Auch ein als magisch erkannter Gegenstand zeigt beim Ansehen nur seine Beschreibung.",
		"Hat ein Analüs einen Zaubergegenstand erkannt, steht beim Ansehen seine Wirkung; vorher nur ein Satz über sein Aussehen."],
	&"hesinde_miracles_original": [
		"Zwei der Wunder Hesindes bewirken nichts.",
		"Hesinde schenkt mitunter Erfahrung (jeder Held bis 20 AP, höchstens einmal je Woche) oder einmal im Spiel den Zauberkundigen mehr Astralenergie (AE +W6)."],
	&"healing_arts_original": [
		"Wunden heilen heilt so viele LE, wie der TaW beträgt; Klarum Purum ist gegen jedes Gift gleich leicht; das Anti-Krankheitselixier kostet 10 D.",
		"Wunden heilen heilt TaW + W6 LE; Klarum Purum ist um die Stufe des stärksten Gifts erschwert (Bannstaub +15); das Anti-Krankheitselixier kostet 30 D."],
	&"druid_no_blades": [
		"Druiden dürfen weder Dolch noch Sichel führen; wie bei allen Klassen gelten die Waffenverbote des Originals.",
		"Druiden dürfen Dolch und Sichel führen; ihre übrigen Waffenverbote bleiben."],
	&"druid_original": [
		"Druiden erholen sich wie alle Zauberkundigen; der Vulkanglasdolch ist ein gewöhnlicher Dolch.",
		"Ein Druide gewinnt bei einer Nacht im Freien W3 + 1 AE mehr; in seiner Hand ist der Vulkanglasdolch ein magischer Ritualdolch (TP, AT, PA je +1)."],
	&"instant_deaths": [
		"Manche Fallen und Gefahren töten sofort: Sumpflöcher, glühende Platten und Schmiedehitze in der Binge, eine Grube, Spinnennetze, die Bärin, der Zorn der Zwerge.",
		"Diese Gefahren richten schweren Schaden an, ein Held überlebt aber mit mindestens 1 LE (im Sumpf verliert er dabei seine Ausrüstung in den Händen und im Rucksack)."],
	&"zombie_house_repeatable": [
		"Das verlassene Haus im Sumpf lässt sich beliebig oft betreten; jedes Mal warten zwei Zombies – eine unerschöpfliche Quelle für Abenteuerpunkte.",
		"Das Haus lässt sich nur einmal betreten; danach stürzt die morsche Tür ein."],
	&"pursuers_five_fights": [
		"Die Verfolger greifen höchstens fünfmal an; nur der erste Kampf bringt viele Abenteuerpunkte.",
		"Die Verfolger greifen an, solange Ihr den Stein tragt; jeder weitere Kampf bringt ein Viertel der vollen Abenteuerpunkte."],
	&"fled_enemies_no_ap": [
		"Ein Gegner, der aus dem Kampf entkommt, bringt keine Abenteuerpunkte.",
		"Ein entkommener Gegner bringt bei einem Sieg drei Viertel seiner Abenteuerpunkte – wer Fliehende ziehen lässt, geht nicht leer aus."],
	&"mutabili_original": [
		"Mutabili steht in der Zauberliste, hat aber keine Wirkung.",
		"Statt Mutabili beherrschen Hexen den Hexenfluch Hagelschlag: Hagel prasselt im Kampf auf 3 × 3 Felder und trifft jeden dort mit 1W6+4 – auch die eigenen Helden."],
	&"exposami_without_effect": [
		"Exposami lässt sich nur im Kampf sprechen und zeigt dort, welche Gegner noch unterwegs sind.",
		"Exposami wirkt für 4 AE einen ganzen Tag: Hinterhalte sind aufgedeckt, jeder Kampf beginnt mit einer Runde für Fernkampf und Zauber, die Kampfanzeige zählt die Gegnerwellen, und in Dungeons spürt Ihr Gefangene."],
	&"no_extra_probes": [
		"Viele Talente werden nie geprüft, und manche Zauber haben keine Wirkung oder nützen nur im Kampf.",
		"Zusätzliche Proben und Inhalte für selten genutzte Talente und Zauber: Hexenblick, Solidirid, Aeolitus, Destructibo, Abvenenum, Chamaeleoni und Dunkelheit bekommen Aufgaben, die sich lohnen. Der Transversalis versetzt den Zaubernden auch im Kampf, und „Brenne toter Stoff“ setzt dort Fässer in Brand (nur mit „Neue Dekorationen“). Wurfhaken, Messingspiegel und Trinkhorn sind zu etwas nütze."],
	&"animal_fights_as_text": [
		"Der Kampf gegen die Bärin und den Borkenbären wird nur erzählt; die Helden verlieren dabei Lebensenergie.",
		"Bärin und Borkenbär stehen als Gegner auf dem Kampfbrett. Schwer verletzt fliehen sie, statt bis zum Tod zu kämpfen."],
	&"no_new_monsters": [
		"Die neuen Gegner kommen nicht vor, weder in Ereignissen noch in Zufallsbegegnungen.",
		"Vierzehn neue Gegner mit eigenen Figuren, in eigenen Ereignissen und in einem Viertel der Zufallsbegegnungen: Mammut und Haubenottern in der Steppe, Wildschweine im Wald, Morfus und Achaz-Krieger im Sumpf, Ratten und Riesenamöben in der Zwergenbinge, Gruftasseln im Phextempel und ein Spinnendämon im Tempel des Namenlosen. In den Bergen warten ein Gargyl, ein Tatzelwurm und ein Troll mit einer Mauer, in der Steppe ein Warzennashorn. Nachts sucht manchmal ein Nachtalp das Lager heim; „Geister bannen“ vertreibt ihn auch im Kampf. Wer den Echsen von Ansvell beisteht, bekommt gegen das Untier zwei Krieger an die Seite."],
	&"ice_never_breaks": [
		"Im Winter sind Bäche, Teiche und Sümpfe auf den Kampffeldern zugefroren, und das Eis trägt immer.",
		"Das Eis kann brechen: Wer einbricht, muss gut schwimmen oder verliert 2W6 LE. Nach dem Kampf drohen Frostschäden, wenn die Gruppe nicht sofort ein Lager aufschlägt – am besten mit einem Feuer."],
	&"no_tavern_brawls": [
		"In den Tavernen bleibt es friedlich. Wer beim Falschspielen auffällt, fliegt hinaus.",
		"In jeder Taverne kann eine Rauferei ausbrechen: ganz selten ohne Anlass, eher nach einem verpatzten Auftritt und oft nach entdecktem Falschspiel. Ihr könnt auch selbst Streit suchen. Gekämpft wird nur mit den Händen und ohne Kampfzauber, niemand stirbt, und wer genug hat, kann sich gegen Geld ergeben."],
	&"no_panic": [
		"Die Helden kämpfen, bis sie umfallen.",
		"Hat ein Held kaum noch Lebensenergie (ein Viertel, höchstens 10), muss er eine Probe auf Selbstbeherrschung bestehen. Misslingt sie, flieht er vom Kampffeld und lässt sich nicht mehr steuern, bis ihn jemand heilt. Das gilt auch im Computerkampf, aber nicht für Begleiter, in Zweikämpfen, Raufereien und Kämpfen, aus denen man nicht fliehen kann."],
	&"no_enemy_morale": [
		"Gegner fliehen nur, wenn sie selbst kaum noch Lebensenergie haben.",
		"Fällt der Anführer oder die Hälfte der Gruppe, legen menschenähnliche Gegner eine Mutprobe ab. Misslingt sie, fliehen sie. Tiere, Untote, Dämonen und besonders entschlossene Gegner bleiben, ebenso in Zweikämpfen, Raufereien und Gruppen aus weniger als drei Gegnern."],
	&"old_enemy_figures": [
		"Die Gegner sehen aus wie im Original. Viele teilen sich dieselbe Figur, zum Beispiel Druiden und Priester.",
		"Wo es zur Beschreibung passt, tragen menschliche Gegner, Elfen, Zwerge und Wasserspeier neue Figuren. Gruppen aus Räubern, Elfen oder Jägern sehen dadurch abwechslungsreicher aus. An den Werten der Gegner ändert sich nichts."],
	&"no_pack_donkey": [
		"Es gibt keine Packesel.",
		"Bei den Krämern auf dem Marktplatz gibt es Packesel zu kaufen (30 Dukaten). Ein Esel trägt 32 Gegenstände und bis zu 4.000 Unzen; beladen wird er im Inventar über das Fach neben dem Rucksack. Was die Helden unterwegs brauchen (Essen, Seile, Werkzeug), müssen sie selbst bei sich haben. Im Kampf ist er dabei, wehrt sich aber nicht: Die Helden müssen ihn beschützen."],
	&"no_fight_pickup": [
		"Beute gibt es erst nach dem Sieg. Auch geworfene Waffen kommen erst dann zurück.",
		"Unter „Gegenstände – Gegenstand aufheben“ holt sich ein Held schon im Kampf geworfene Waffen zurück (3 BP) oder durchsucht einen toten Gegner (immer 5 BP). Er muss dafür auf dem Feld oder direkt daneben stehen, und kein Gegner darf darauf stehen. Was liegen bleibt, gibt es nach dem Sieg."],
	&"no_new_decorations": [
		"Die Kampffelder zeigen nur die Bäume, Felsen und Mauern des Originals.",
		"Abwechslungsreiche Kampffelder: neue Bäume, Felsen, Sträucher und Mauern, dazu passend zum Ort Fässer, Wagen, Zelte, Möbel, Säulen, Kohlebecken und vieles mehr. Mauern gibt es aus Fachwerk, Ziegeln, Bruchstein, Marmor und mehr. Bäche, Teiche und Sümpfe liegen im Weg: Wer hineingeht, muss schwimmen können. Zufallskämpfe sehen jedes Mal anders aus. Ein Durchgang bleibt immer frei."],
	&"no_fight_water": [
		"Auf den Kampffeldern gibt es keine neuen Bäche, Teiche und Sumpflöcher. Die übrigen neuen Dekorationen bleiben.",
		"Bäche, Teiche und Sumpflöcher liegen auf manchen Kampffeldern im Weg: Wer hineingeht, muss schwimmen können. Das gilt nur, wenn auch „Neue Dekorationen“ modern eingestellt ist."],
	&"no_fight_extension": [
		"Das Kampffeld liegt wie im Original als Ausschnitt vor dem Sternenhimmel.",
		"Die Landschaft geht rings um das Kampffeld weiter und füllt das ganze Bild, mit passenden Häusern, Bäumen, Felsen und Gegenständen. Am Kampf ändert das nichts: Betreten lassen sich nur die Felder von vorher. Experimentell – keine Voreinstellung schaltet das ein."],
	&"no_broom_flight": [
		"Auch eine Hexe muss über Gruben springen, durch Furten waten, über Eis balancieren und klettern wie alle anderen.",
		"Trägt eine Hexe ihren Hexenbesen bei sich, fliegt sie über Gruben, Wasser, Eis, Geröll und Kletterstellen hinweg – ohne Probe."],
	&"analysis_items_without_effect": [
		"Feueramulett, rotes Amulett, Speer und Zwergengoldschlüssel bewirken nichts, obwohl der Analüs anderes sagt.",
		"Sie wirken, wie der Analüs sagt: Das Feueramulett halbiert Ignifaxius, das rote Amulett gibt Feuerbann, der Speer TP +4 gegen Spinnen, der Zwergengoldschlüssel öffnet jede Tür."],
	&"power_belt_permanent": [
		"Der Kraftgürtel gibt am Körper dauerhaft KK +5.",
		"Der Kraftgürtel muss aktiviert werden (Benutzen) und gibt dann für genau einen Kampf KK +5; das geht fünfmal."],
	&"black_mages_original_waves": [
		"Bei den Schwarzmagiern greifen sofort zehn Gegner an, weitere vier, drei und drei folgen in den Runden 3, 6 und 8.",
		"Die Schwarzmagier kommen in Wellen von je fünf Gegnern, alle drei Runden eine neue (insgesamt gleich viele)."],
	&"amulet_pieces_decay": [
		"Die Amulettteile im Tempel des Namenlosen verschwinden nach einer Weile wieder aus dem Gepäck, und ihr Wächter steht erneut.",
		"Die Amulettteile bleiben im Gepäck, bis das Amulett zusammengesetzt ist."],
	&"swamp_witch_always_betrays": [
		"Die Hexe im Sumpf greift die Helden an, sobald sie ihr die Kristallkugel bringen, weil sie ihre Tiere getötet haben.",
		"Die Hexe warnt beim Auftrag, ihre Sumpfrantzen zu verschonen. Wer keine tötet, kann ihr die Kugel friedlich übergeben: Hinweise, Heilung und 150 AP je Held. Wer eine tötet, wird verraten wie im Original."],
	&"disease_damage_lasting": [
		"Was Blaue Keuche und Frostschäden an Kraft, Gewandtheit und Lebensenergie dauerhaft nehmen, bekommt ein Held nie zurück.",
		"Ein Heiler heilt die bleibenden Schäden von Blauer Keuche und Frostschäden für 100 Dukaten (unter „Krankheit heilen“, wenn der Held gesund ist)."],
	&"rondra_fight_beginners_only": [
		"Nur eine unerfahrene Gruppe (im Schnitt unter 101 AP) trifft hinter Kvirasim auf die Rondra-Geweihte im Kampf mit den Orks.",
		"Auch eine erfahrene Gruppe trifft die Geweihte und kann ihr helfen; sie bekommt die AP des Kampfs und einen Dank, aber keine Leihgabe der Göttin."],
	&"rondra_loan_unconditional": [
		"Die Leihgabe der Rondra-Geweihten bleibt, wie auch immer die Helden kämpfen.",
		"Die Geweihte warnt nach dem Kampf gegen die Orks vor Gift und Hieben gegen Fliehende. Wer das danach tut, verliert bei ihrer zweiten Begegnung die geliehene Erfahrung (300 AP)."],
	&"riding_without_use": [
		"Das Talent Reiten bringt nichts: Wer eine Herde Steppenrinder zureiten will, sieht nur, wie sie davonläuft.",
		"Bei Steppenrindern kann der beste Reiter ein Tier zureiten, bis es zusammenbricht (Reiten +3): Fleisch für alle ohne Kampf; wer abgeworfen wird, verliert 1W6 LE."],
	&"camp_guard_wakes_few": [
		"Bei einem Überfall weckt die Wache jeden anderen nur mit Glück (30 %); wer weiterschläft, kommt erst später ins Gefecht.",
		"Bei einem Überfall weckt eine Wache, die nicht eingeschlafen ist, alle Helden sofort."],
	&"armatrutz_stacks": [
		"Wer Armatrutz mehrmals zaubert, bekommt die Rüstung jedes Mal dazu – zweimal gezaubert, trifft kaum noch ein Gegner.",
		"Ein neuer Armatrutz ersetzt den, der noch wirkt, wie im Regelwerk; die Rüstung wächst nicht weiter."],
	&"dsa1_import_money_cap": [
		"Jeder Held bringt höchstens 10 Dukaten mit; die neue Gruppenkasse ist die Summe.",
		"Die ganze Gruppenkasse aus der Schicksalsklinge kommt mit."],
	&"hero_attack_bonus": [
		"Jeder Held bekommt auf jede Nahkampf-Attacke +4. Gegner bekommen nichts.",
		"Kein Zuschlag: Helden greifen mit ihrem normalen Attacke-Wert an, wie im Regelwerk."],
	&"charmed_attack_without_consequence": [
		"Beschworene Wesen und besänftigte Gegner lassen alles mit sich geschehen, auch wenn Ihr sie angreift; verhexte kämpfen danach wieder nur gegen Euch.",
		"Greift Ihr ein beschworenes, verhextes oder besänftigtes Wesen an, wendet es sich gegen alle – Helden wie Gegner –, bis es fällt oder erneut bezaubert wird."],
	&"control_spells_stack": [
		"Mehrere Beherrschungszauber wirken nebeneinander, zum Beispiel Bannbaladin und Zwingtanz auf demselben Gegner.",
		"Nur der zuletzt gesprochene Beherrschungszauber zählt; er löst jeden früheren auf demselben Ziel ab."],
	&"confusion_minus_two": [
		"Große Verwirrung senkt Attacke und Parade des Gegners um 2.",
		"Große Verwirrung senkt Attacke und Parade des Gegners um 4."],
	&"skelettarius_fifteen_ae": [
		"Skelettarius kostet 15 Astralpunkte.",
		"Skelettarius kostet 7 Astralpunkte, den niedrigsten Wert des Regelwerks (7 bis 15)."],
	&"lightning_no_probe": [
		"Blitz gelingt immer, ohne Zauberprobe.",
		"Blitz braucht eine Zauberprobe auf Klugheit, Intuition und Gewandtheit wie jeder andere Spruch; misslingt sie, kostet er die halben AE."],
	&"attack_base_from_parry_formula": [
		"Der Attacke-Grundwert wird wie der Parade-Grundwert berechnet: (IN + GE + KK) / 5.",
		"Attacke-Grundwert wie im Regelwerk: (MU + GE + KK) / 5. Mutige Helden greifen besser an."],
	&"no_double_one_success": [
		"Bei Proben mit drei W20 sind zwei Einsen kein sicherer Erfolg; nur zwei Zwanzigen entscheiden (Misserfolg).",
		"Zwei oder drei Einsen gelingen immer, wie im Regelwerk."],
	&"throwing_dagger_plus_nine": [
		"Der Wurfdolch macht auf jede Entfernung +9 Schaden – vermutlich ein Tippfehler in den Daten.",
		"Der Wurfdolch bekommt dieselben Entfernungszuschläge wie Wurfmesser und Wurfstern (nah +1, weit −1)."],
	&"original_ai": [
		"Gegner handeln wie im Original: Sie sprechen nie Zauber auf ihre eigene Seite (z. B. Heilung), und Zauberziele werden erst nach der Wahl geprüft.",
		"Verbesserte KI: Gegner greifen eher an, wer nah ist oder sie gerade verletzt hat, statt alle auf denselben Magier zu zielen. Tiere, Untote, einfache Kämpfer und Anführer verhalten sich verschieden, und Gegner heilen und stärken auch Verbündete. Im Computerkampf wählen Eure Helden ihre Zauber nach dem Nutzen, nehmen auf Wunsch Heilmittel, sichern und ziehen sich mit schweren Wunden zurück."],
	&"ecliptifactus_double_damage": [
		"Es erscheint kein Schatten. Stattdessen zählt einige Runden lang der Waffenschaden des Zaubernden doppelt.",
		"Wie im Regelwerk erhebt sich der Schatten des Zaubernden und kämpft mit seinen Werten auf der Seite der Helden, so viele Runden, wie Ihr bezahlt."],
	&"guard_without_effect": [
		"„Sichern“ wirkt nicht: Der Held wartet nur ab, ohne Parade-Bonus. Der Bonus ist nur über „Alte Optionen“ zu bekommen.",
		"„Sichern“ gibt wie gedacht +3 auf die Parade bis zur nächsten Runde."],
	&"no_single_one_success": [
		"Bei Proben auf eine Eigenschaft (ein W20) ist eine Eins kein sicherer Erfolg; nur die Zwanzig entscheidet (Misserfolg).",
		"Eine Eins gelingt immer, wie im Regelwerk."],
	&"zero_result_success": [
		"Beim Schlossknacken, beim Lesen einer Phiole und an rund 35 Stellen in Ereignissen (Fallgruben, Geheimtüren, Schwimmen, Schleichen …) gilt so eine Probe als gelungen.",
		"Sie misslingt dort wie überall sonst."],
	&"auto_increase_counter_bug": [
		"Verteilt der Computer die Steigerungen, wirkt die Grenze „höchstens so oft je Talent und Stufe“ nie; ein Talent kann bis zu sechsmal steigen.",
		"Die Grenze gilt wie beim eigenen Steigern, auch bei der Erschaffung."],
	&"creation_mage_field_bug": [
		"Die bevorzugten Zauber kommen ab der vierten Magierschule aus einer falschen Tabelle.",
		"Die bevorzugten Zauber passen zur gewählten Magierschule."],
	&"creation_skill_low_roll": [
		"Beim eigenen Steigern während der Erschaffung gilt immer der niedrige Wurf (2 bis 12), auch ab Talentwert 11 – so steigen hohe Talente viel leichter.",
		"Ab Talentwert 11 gilt wie sonst überall der hohe Wurf (3 bis 18)."],
	&"rabies_calm_bug": [
		"Alle legen eine Charisma-Probe ab; beruhigt ist der Kranke, wenn mindestens einer die Probe NICHT schafft.",
		"Beruhigt ist der Kranke, wenn alle die Probe schaffen."],
	&"keyring_bow_bug": [
		"Neben den Schlüsseln lässt sich auch ein Kurzbogen an den Bund hängen.",
		"Nur Schlüssel lassen sich anhängen."],
	&"staff_double_discount": [
		"Der Rabatt von 2 Astralpunkten wird zweimal abgezogen: Sprüche werden bis zu 4 Punkte billiger, kleine Sprüche und Meditation kosten nichts.",
		"Der Rabatt wird einmal abgezogen: 2 Punkte weniger, mindestens 1 Punkt."],
	&"staff_probe_bug": [
		"Die Probe prüft dreimal Klugheit statt Klugheit, Klugheit und Charisma.",
		"Die Probe prüft Klugheit, Klugheit und Charisma."],
	&"witch_saliva_overdraw": [
		"Man kann mehr Heilpunkte wählen, als die Astralenergie bezahlen kann; sie fällt dann einfach auf 0.",
		"Man kann höchstens so viele Punkte wählen, wie bezahlbar sind (2 Astralpunkte je Punkt)."],
	&"shop_pays_undelivered": [
		"Der Laden hört beim ersten Stück auf, das keiner mehr tragen kann, kassiert aber den ganzen Korb.",
		"Bezahlt wird nur, was die Gruppe tatsächlich bekommen hat."],
	&"ingerimm_weapon_swap": [
		"Kündigt der Geweihte eine Reparatur an, wird eine heile Waffe magisch; kündigt er eine magische Waffe an, wird eine zerbrochene repariert.",
		"Es geschieht, was der Geweihte ankündigt."],
	&"dance_probes_music": [
		"Wer tanzt, legt die Probe auf Musizieren ab.",
		"Wer tanzt, legt die Probe auf Tanzen ab."],
	&"brothel_amuse_tenth": [
		"Kassiert wird nur ein Zehntel des genannten Preises.",
		"Kassiert wird der genannte Preis."],
	&"brothel_hours_after_midnight": [
		"Nach Mitternacht rechnet das Spiel falsch: Wer um 2 Uhr schlafen geht, schläft rechnerisch 30 statt 6 Stunden und erholt sich entsprechend besser.",
		"Geschlafen und erholt wird bis 8 Uhr."],
	&"depot_fees_unpaid": [
		"Der Verwalter nennt die Lagerkosten, abgebucht wird aber nichts.",
		"Die Lagerkosten werden bezahlt."],
	&"depot_overdue_inverted": [
		"Je länger die Ware über ein Jahr liegt, desto seltener wird sie verkauft.",
		"Je länger die Ware über ein Jahr liegt, desto eher wird sie verkauft."],
	&"full_skill_income": [
		"Voller Betrag: 5 bis 10 Dukaten je Diebstahl oder Falschspiel, bis zu 3 Dukaten je Auftritt, an jedem Ort gleich – sehr viel Geld.",
		"Nur ein einstellbarer Anteil davon (Vorgabe 25 %)."],
	&"forced_march_late": [
		"Der Eilmarsch macht die Gruppe 30 % schneller. Zu Beginn jedes Wegstücks rechnet das Spiel das Tempo aber ohne ihn; erst ab etwa einem Drittel des Stücks gilt er wieder.",
		"Der Eilmarsch macht die Gruppe auf dem ganzen Wegstück 30 % schneller."],
	&"horseflies_hero_screen": [
		"„Abwehrmaßnahmen ergreifen“ öffnet nur die Heldenansicht. Schutz bringt allein eine Fackel, die man dort selbst anzünden muss – das Spiel sagt es nicht.",
		"Das Spiel fragt, ob eine mitgebrachte Fackel angezündet wird."],
	&"creation_assign_rolls": [
		"Die 14 Würfe kommen einzeln; jeder muss sofort einer noch freien Eigenschaft zugeordnet werden. Danach führt „Weiter“ Schritt für Schritt durch die Erschaffung.",
		"Alle Würfe kommen auf einmal; danach lassen sich die Werte frei zwischen den guten bzw. den schlechten Eigenschaften tauschen."],
	&"carrying_dsa2": [
		"Ein Held trägt bis zu Körperkraft × 100 Unzen, bevor er langsamer wird.",
		"Ein Held trägt bis zu Körperkraft × 50 Unzen, wie im Regelwerk."],
	&"archdemon_no_creature": [
		"Der Zaubernde verliert Zauberkraft und Astralenergie; es erscheint kein Wesen.",
		"Zusätzlich erscheint ein feindlicher Erzdämon (sehr stark, nur mit magischen Waffen verletzbar)."],
	&"impossible_march_spoils_night": [
		"Können zu viele Helden nicht laufen, verdirbt schon der Versuch die nächste Lagernacht: Keiner erholt sich.",
		"Ein Eilmarsch, der nicht stattfindet, bleibt ohne Folgen."],
	&"increase_roll_uniform": [
		"Ein Versuch gelingt, wenn eine Zufallszahl über dem Wert liegt: bis Wert 10 von 2 bis 12, ab 11 von 3 bis 18, jede Zahl gleich wahrscheinlich. Ein Wert von 9 steigt so in 3 von 11 Fällen (27 %).",
		"Wie im Regelwerk mit 2W6 bzw. ab Wert 11 mit 3W6: Mittlere Würfe sind häufig, hohe selten. Niedrige Werte steigen leichter, hohe schwerer – ein Wert von 9 nur noch in 6 von 36 Fällen (17 %), ein Wert von 5 in 72 % statt 64 %."],
	&"creation_exchange_only": [
		"Eine gute Eigenschaft steigt nur um 1, wenn dafür zwei schlechte um je 1 steigen; sie sinkt nur zusammen mit zwei schlechten.",
		"Senkt man eine gute Eigenschaft, gibt das einen frei verteilbaren Punkt für eine andere gute (alle Punkte müssen verteilt sein). Daneben geht weiter: zwei schlechte +1 für eine gute +1."],
	&"vindaria_after_intro": [
		"Hat Gavron den Salamanderstein, öffnet Vindaria schon, ohne dass ihr Gavron verfolgt habt – ein Merker aus der Ankunft in Kvirasim schaltet sie frei.",
		"Vindaria öffnet erst, nachdem ihr Gavron verfolgt habt."],
	&"blut3_secret_wall_original": [
		"An einer Stelle öffnet der Blick auf die eine Geheimwand eine andere; die angesehene bleibt stehen.",
		"Es öffnet sich immer die Wand, die man gerade ansieht."],
	&"binge3_first_trap_inactive": [
		"In einem Gang mit drei Fallen kann man die erste entdecken, sie löst aber nie aus.",
		"Auch die erste der drei Fallen löst einmal aus, wenn man sie nicht entdeckt."],
	&"blutzinnen_alarm_inert": [
		"Wer beim Schleichen auffällt oder Lärm macht, wird zwar gezählt, aber die Wachen schlagen nie Alarm.",
		"Zu viel Lärm löst Alarm aus: Die Wachen kommen in voller Stärke, Fallen sind scharf. Nach einem Tag Ruhe legt sich der Alarm wieder."],
	&"phextempel_switch_inert": [
		"Eine Bodenplatte schaltet etwas um, das nirgends eine Wirkung hat.",
		"Die Bodenplatte entschärft eine Falle in der Nähe, solange diese noch nicht ausgelöst hat."],
	&"magistrate_small_rewards": [
		"Jede Spende an Waffen oder Nahrung bringt 1 AP je Held, eine größere 2 AP je Held (und 250 Dukaten).",
		"Die erste kleinere Spende bringt einmal 10 AP je Held, die erste größere 20 AP je Held (und 250 Dukaten); spätere wie links."],
	&"event_items_lost_when_full": [
		"Bekommt die Gruppe etwas und hat keiner mehr Platz, ist der Rest ohne Meldung verloren – auch wichtige Gegenstände wie Schlüssel.",
		"Ein Fenster zeigt, was nicht mehr passt. Man kann im Gepäck Platz schaffen und es dann nehmen oder es bewusst liegen lassen."],
	&"level_up_always_attack": [
		"Steigt ein Kampftalent, geht der Punkt immer auf die Attacke.",
		"Steigt ein Kampftalent, wählt man Attacke oder Parade. Verteilt der Computer, wechselt er ab."],
	&"npc_mr_from_file": [
		"Begleiter bringen die Magieresistenz aus den Spieldaten mit; bei dreien ist sie falsch berechnet.",
		"Die Magieresistenz der Begleiter wird beim Beitritt wie bei den Helden berechnet."],
	&"dragon_kill_keeps_petrified": [
		"Nur wenn der Drache Gnade gewährt, wird der versteinerte Begleiter wieder frei; stirbt der Drache vorher, bleibt er versteinert.",
		"Jeder Sieg über den Drachen befreit den versteinerten Begleiter."],
	&"smith_refuses_broken_armour": [
		"Der Schmied repariert Rüstungen und Schilde nur, wenn sie abgenutzt sind; zerbrochene nimmt er nicht an.",
		"Der Schmied repariert auch zerbrochene Rüstungen und Schilde."],
	&"winter_ambush_every_pass": [
		"Auf einigen Wegen wird die Gruppe im Winter überfallen – nach dem ersten Mal bei jedem weiteren Durchgang.",
		"Auf diesen Wegen kommt der Überfall im Winter nur bei jedem vierten Durchgang."],
	&"no_ice_surfaces": [
		"Nirgends muss man über Eis gehen; der Zauber Über Eis wirkt nur wie Schneeschuhe.",
		"An einigen Orten und auf manchen Wegen im Winter ist der Boden vereist. Wer dort nicht sicher über Eis gehen kann, muss sich mit Akrobatik behelfen."],
	&"basin_pinch_harmless": [
		"Wer sich beim Verschieben eines schweren Beckens die Finger einklemmt, kommt mit dem Schrecken davon.",
		"Wer sich beim Verschieben eines schweren Beckens die Finger einklemmt, verliert 2 LE."],
	&"town_camp_thief_only": [
		"Wer in einer Stadt unter freiem Himmel schläft, muss nachts höchstens mit einem Dieb rechnen.",
		"Wer in einer Stadt unter freiem Himmel schläft, wird manchmal auch überfallen – von Gesindel, Hunden oder Schlimmerem."],
	&"soot_stays": [
		"Wer sich mit Ruß beschmutzt, wirkt weniger anziehend (CH −2) – abwaschen kann er ihn nur an wenigen Stellen.",
		"Wer sich mit Ruß beschmutzt, wäscht ihn bei der nächsten Rast ab, wenn Wasser da ist (in der Herberge immer)."],
	&"mr_herbs_stack": [
		"Kräuter, die gegen Magie schützen, wirken stärker, je mehr man davon nimmt.",
		"Kräuter, die gegen Magie schützen, wirken nur einmal; eine weitere Einnahme verlängert die Wirkung."],
	&"magistrate_certificate_repeat": [
		"Eine Auszeichnung für großzügige Spenden lässt sich immer wieder verdienen, wenn man die alte nicht mehr bei sich hat.",
		"Die Auszeichnung für großzügige Spenden gibt es nur einmal."],
	&"dead_ends": [
		"Alle Stellen unten wie im Original: Manche Fehler lassen sich nicht wiedergutmachen, und das Spiel kann dann nicht mehr gewonnen werden.",
		"Alle Stellen unten entschärft: Kein Fehler macht das Spiel unlösbar; Warnungen, Hinweise oder ein zweiter Weg helfen weiter."],
	&"phex_offering_no_hint": [
		"Den Ausgang aus dem Tempel des Phex öffnet erst ein großes Opfer – niemand verrät es.",
		"Den Ausgang aus dem Tempel des Phex öffnet erst ein großes Opfer; ein Hinweis an der Opferschale deutet es an."],
	&"tiefhusen_execution_no_warning": [
		"Wer in Tiefhusen einen angesehenen Bürger angreift, wird in der nächsten Herberge gerichtet.",
		"Wer in Tiefhusen einen angesehenen Bürger angreift, wird einmal gewarnt und hinausgeworfen; erst beim nächsten Mal gerichtet."],
	&"dragan_jandora_costs_answer": [
		"Der Hehler gibt für jeden Auftrag genau eine Auskunft – wer die falschen wählt, findet keinen Weg aus der belagerten Stadt.",
		"Der Hehler verrät nach dem ersten Auftrag immer auch den Weg zum Schmuggler; die übrigen Auskünfte bleiben eine je Auftrag."],
	&"falkert_clears_dragan": [
		"Wer es sich mit Falkert verdirbt, steht danach für immer vor verschlossener Tür.",
		"Wer es sich mit Falkert verdirbt, muss nur einige Tage warten, bis er wieder öffnet."],
	&"eolan_two_hostages": [
		"Der Meister verlangt immer zwei Geiseln – eine kleine Gruppe kommt nicht weiter.",
		"Der Meister verlangt weniger Geiseln, wenn die Gruppe klein ist; ein einzelner Held hinterlegt Geld."],
	&"fake_stone_undetectable": [
		"Eine wichtige Fälschung ist nicht als solche zu erkennen.",
		"Eine wichtige Fälschung kann ein kundiger Held beim Aufheben erkennen."],
	&"gavron_no_rumour": [
		"Einen gesuchten Mann findet man nur, wenn man zufällig am richtigen Ort ist.",
		"Einen gesuchten Mann kann man in der Stadt erfragen; manche wissen, wo er abends trinkt."],
	&"gavron_pauses": [
		"Wer den gesuchten Mann verscheucht, muss einige Tage warten, bis er wiederkommt – die Frist läuft weiter.",
		"Der gesuchte Mann kommt jeden Abend wieder."],
	&"ailian_single_visit": [
		"Wer zu früh an eine bestimmte Tür klopft, kommt nicht wieder hinein.",
		"Wer zu früh an eine bestimmte Tür klopft, kann später einbrechen."],
	&"valpor_four_visits": [
		"Ein kundiger Mann gibt nur wenige Male Auskunft.",
		"Ein kundiger Mann gibt Auskunft, solange man zahlt."],
	&"gashok_lynch_execution": [
		"Wer in Gashok den Falschen tötet, wird gerichtet, wenn er seine Unschuld nicht beweisen kann.",
		"Wer in Gashok den Falschen tötet, wird verprügelt, ausgeraubt und ausgesperrt, bis er seine Unschuld beweist."],
	&"leather_lost_locks_stairs": [
		"Wer geliehene Ausrüstung verliert, kommt nie wieder heraus.",
		"Wer geliehene Ausrüstung verliert, kommt trotzdem heraus, wenn er den Rest zurückgibt."],
	&"kobold_closed_chamber": [
		"Wer unhöflich zu einem Kobold ist, kann an einem Ort landen, aus dem nur Magie herausführt.",
		"Wer unhöflich zu einem Kobold ist, wird verstreut, landet aber nie an einem Ort ohne Ausgang."],
	&"lizards_never_forgive": [
		"Wer ein Dorf beleidigt, mit dem spricht es nie wieder.",
		"Wer ein Dorf beleidigt, dem verzeiht es, wenn er ihm trotzdem hilft."],
}
## Kennung im Register `ABWEICHUNGEN_DSA2.md`
const IDS := {
	&"hero_attack_bonus": "A1",
	&"gardianum": "A2",
	&"attack_base_from_parry_formula": "A3",
	&"no_double_one_success": "A4",
	&"throwing_dagger_plus_nine": "A5",
	&"original_ai": "A6",
	&"ecliptifactus_double_damage": "A7",
	&"guard_without_effect": "A8",
	&"no_single_one_success": "A9",
	&"zero_result_success": "A10",
	&"auto_increase_counter_bug": "A11",
	&"creation_mage_field_bug": "A12",
	&"creation_skill_low_roll": "A13",
	&"rabies_calm_bug": "A14",
	&"keyring_bow_bug": "A15",
	&"staff_double_discount": "A16",
	&"staff_probe_bug": "A17",
	&"witch_saliva_overdraw": "A18",
	&"shop_pays_undelivered": "A19",
	&"ingerimm_weapon_swap": "A20",
	&"dance_probes_music": "A21",
	&"brothel_amuse_tenth": "A22",
	&"brothel_hours_after_midnight": "A23",
	&"depot_fees_unpaid": "A24",
	&"depot_overdue_inverted": "A25",
	&"full_skill_income": "A26",
	&"forced_march_late": "A27",
	&"horseflies_hero_screen": "A28",
	&"creation_assign_rolls": "A29",
	&"carrying_dsa2": "A30",
	&"archdemon_no_creature": "A31",
	&"impossible_march_spoils_night": "A32",
	&"increase_roll_uniform": "A33",
	&"creation_exchange_only": "A34",
	&"vindaria_after_intro": "A35",
	&"magistrate_small_rewards": "A36",
	&"eolan_betrayal": "A37",
	&"blut3_secret_wall_original": "A38",
	&"binge3_first_trap_inactive": "A39",
	&"blutzinnen_alarm_inert": "A40",
	&"phextempel_switch_inert": "A41",
	&"event_items_lost_when_full": "A42",
	&"level_up_always_attack": "A43",
	&"smith_refuses_broken_armour": "A44",
	&"npc_mr_from_file": "A45",
	&"dragon_kill_keeps_petrified": "A46",
	&"winter_ambush_every_pass": "A47",
	&"no_ice_surfaces": "A48",
	&"basin_pinch_harmless": "A49",
	&"town_camp_thief_only": "A50",
	&"soot_stays": "A51",
	&"mr_herbs_stack": "A52",
	&"magistrate_certificate_repeat": "A53",
	&"phex_offering_no_hint": "A54",
	&"tiefhusen_execution_no_warning": "A55",
	&"dragan_jandora_costs_answer": "A56",
	&"falkert_clears_dragan": "A57",
	&"eolan_two_hostages": "A58",
	&"fake_stone_undetectable": "A59",
	&"gavron_no_rumour": "A60",
	&"gavron_pauses": "A61",
	&"ailian_single_visit": "A62",
	&"valpor_four_visits": "A63",
	&"gashok_lynch_execution": "A64",
	&"leather_lost_locks_stairs": "A65",
	&"kobold_closed_chamber": "A66",
	&"lizards_never_forgive": "A67",
	&"dsa1_import_money_cap": "A68",
	&"armatrutz_stacks": "A69",
	&"camp_guard_wakes_few": "A70",
	&"riding_without_use": "A71",
	&"rondra_loan_unconditional": "A72",
	&"rondra_fight_beginners_only": "A73",
	&"disease_damage_lasting": "A74",
	&"swamp_witch_always_betrays": "A75",
	&"orc_camp_no_warning": "A77",
	&"crescent_amulet_without_effect": "A78",
	&"jewellery_works_in_pack": "A116",
	&"rolls_not_logged": "A117",
	&"starved_never_wake": "A79",
	&"amulet_pieces_decay": "A80",
	&"black_mages_original_waves": "A81",
	&"dragon_ap_split": "A82",
	&"arax_paralysis_only": "A83",
	&"god_favour_hidden": "A84",
	&"item_purpose_hidden": "A85",
	&"power_belt_permanent": "A86",
	&"magic_effect_hidden": "A87",
	&"hesinde_miracles_original": "A88",
	&"healing_arts_original": "A89",
	&"druid_original": "A90",
	&"druid_no_blades": "A100",
	&"lightning_no_probe": "A101",
	&"charmed_attack_without_consequence": "A114",
	&"control_spells_stack": "A115",
	&"confusion_minus_two": "A118",
	&"skelettarius_fifteen_ae": "A119",
	&"instant_deaths": "A91",
	&"analysis_items_without_effect": "A92",
	&"zombie_house_repeatable": "A93",
	&"animal_fights_as_text": "A120",
	&"no_new_monsters": "A121",
	&"no_new_decorations": "A122",
	&"no_fight_water": "A129",
	&"fight_weather": "A123",
	&"no_fight_extension": "A130",
	&"fight_border": "A130",
	&"ice_never_breaks": "A124",
	&"no_fight_pickup": "A125",
	&"no_tavern_brawls": "A126",
	&"no_pack_donkey": "A127",
	&"no_panic": "A131",
	&"no_enemy_morale": "A132",
	&"old_enemy_figures": "A133",
	&"no_broom_flight": "A94",
	&"pursuers_five_fights": "A95",
	&"fled_enemies_no_ap": "A96",
	&"no_extra_probes": "A97",
	&"exposami_without_effect": "A98",
	&"mutabili_original": "A99",
	&"shurin_recovery_original": "A102",
	&"disease_spread_original": "A103",
	&"meditation_low_life_loss": "A104",
	&"weightless_field_overoffer": "A105",
	&"trackless_no_probe": "A106",
	&"auto_spells_two_passes": "A107",
	&"dwarf_grave_sacrilege_without_axe": "A108",
	&"rhino_damage_below_minimum": "A109",
	&"guard_escape_one_too_few": "A110",
	&"steppe_encounter_gap": "A111",
	&"camp_dungeon_count_two_rolls": "A112",
	&"dragon_head_butt_wrong_field": "A113",
}


## Ertrag aus Gaunereien und Auftritten (A26): voll oder `income_percent` Prozent, mindestens 1 Heller
func skill_income(heller: int) -> int:
	return heller if full_skill_income else maxi(1, roundi(heller * income_percent / 100.0))


## Alle Sackgassen-Schalter (`DEAD_END_OPTIONS`) wie im Original
func dead_ends_original() -> bool:
	return DEAD_END_OPTIONS.all(func(name: StringName) -> bool: return bool(get(name)))


## Sammelschalter: alle Sackgassen-Schalter auf einmal
func set_dead_ends(original: bool) -> void:
	for name in DEAD_END_OPTIONS:
		set(name, original)


## Alle Schalter auf DSA2
static func dsa2() -> RuleOptions:
	var options := RuleOptions.new()
	options.apply_preset(Preset.DSA2)
	return options


## Alle Schalter auf Regelwerk bzw. Ergänzung
static func rulebook() -> RuleOptions:
	var options := RuleOptions.new()
	options.apply_preset(Preset.RULEBOOK)
	return options


## Fehler behoben, Spielbalance wie DSA2 (siehe Kopf)
static func recommended() -> RuleOptions:
	var options := RuleOptions.new()
	options.apply_preset(Preset.RECOMMENDED)
	return options


## Namen aller Schalter (die exportierten Eigenschaften dieses Skripts)
func option_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for property in get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.type == TYPE_BOOL \
				and not StringName(property.name) in HIDDEN_OPTIONS:
			names.append(StringName(property.name))
	return names


func apply_preset(which: Preset) -> void:
	if which == Preset.CUSTOM:
		return
	for name in option_names():
		set(name, which == Preset.DSA2 or name in EXPERIMENTAL or which == Preset.RECOMMENDED and name in RECOMMENDED_DSA2)
	for name: StringName in _preset_choices():
		set(name, 0 if which == Preset.DSA2 else (CHOICES[name] as Array).size() - 1)


## Stufenschalter, die zu den Voreinstellungen gehören
func _preset_choices() -> Array:
	return CHOICES.keys().filter(func(name: StringName) -> bool: return not DEPENDENT.has(name))


## Wirkt der Schalter gerade nicht, weil ein anderer auf „DSA2“ steht (`DEPENDENT`)?
func is_locked(option: StringName) -> bool:
	return DEPENDENT.has(option) and bool(get(DEPENDENT[option]))


## Welcher Voreinstellung die Schalter gerade entsprechen
func preset() -> Preset:
	var names := option_names().filter(func(name: StringName) -> bool: return not name in EXPERIMENTAL)
	var values := names.map(func(name: StringName) -> bool: return get(name))
	var experiments := EXPERIMENTAL.any(func(name: StringName) -> bool: return not get(name))
	var choices_original := _preset_choices().all(func(name: StringName) -> bool: return int(get(name)) == 0)
	var choices_modern := _preset_choices().all(func(name: StringName) -> bool:
		return int(get(name)) == (CHOICES[name] as Array).size() - 1)
	if not values.has(false) and choices_original and not experiments:
		return Preset.DSA2
	if not values.has(true) and choices_modern:
		return Preset.RULEBOOK
	if values == names.map(func(name: StringName) -> bool: return name in RECOMMENDED_DSA2) and choices_modern:
		return Preset.RECOMMENDED
	return Preset.CUSTOM
