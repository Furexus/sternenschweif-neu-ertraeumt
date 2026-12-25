class_name FightScreen
extends Control
## Kampfbildschirm (docs/formate/KAMPF_UI.md), 640 × 360 vor dem Sternenhimmel: Das 320 × 200 große Kampfbild steht
## in der Mitte über der Holzleiste. Oben links Name, Portrait und Lebensenergie der handelnden Figur, oben rechts das
## Handlungsmenü im Popup-Fenster des Originals und links davor das Ziel (`TargetPanel`). Unten würfeln links die
## Gegner, rechts die Helden (Würfelblöcke mit Brett für Name und Handlung); dazwischen das Kampfprotokoll
## (`log_line`). Meldungen stehen im Popup-Fenster über dem Kampfbild (`_notice`). Ein Klick auf die Würfel kürzt die
## laufende Anzeige ab (`skip`).
##
## Bisher: Bewegen (Weg anzeigen und ablaufen, ein Feld = ein BP; über den Brettrand = Flucht),
## Angriff (Nah- und Fernkampf mit sichtbaren Würfeln, docs/formate/WUERFELFENSTER.md), Zaubern und
## „Runde beenden“ (beendet die Phase des Helden). Die Zugfolge wechselt zwischen Helden und Gegnern
## (`_next_phase`); Gegner und Helden unter fremder Kontrolle steuert `FightAI`. Der Kampf endet mit
## Sieg, Flucht oder Niederlage (Signal `finished`).

enum Mode { MENU, MOVE, TARGET, SPELL_TARGET, ITEM_TARGET, BUSY, FINISHED, DEPLOY, PICK_UP }
## Ergebnis des Kampfes (0 gewonnen, 1 geflohen, 2 unterlegen, 3 unbemerkt: Visibili, `SceneRouter.unseen`)
enum Result { VICTORY, FLED, DEFEAT, UNSEEN }

## Kampfende; Beute, AP und Folgen regelt das aufrufende Ereignis
signal finished(result: Result)

## Ergebnis, sobald `finished` gemeldet ist, sonst −1. Endet der Kampf schon beim Aufbau (kein Held kann handeln), kommt das
## Signal, bevor jemand darauf warten kann
var final_result := -1
## Klick auf die Würfel oder eine Meldung: laufende Würfel-, Text- und Warteanzeigen enden sofort (`SkipWait`)
signal skip

## Debug-Konsole `win auto on|off`: jeder Kampf endet gleich nach dem Aufbau mit einem Sieg (gilt bis zum Programmende)
static var auto_win := false

## Größe des Kampfbilds des Originals; es steht waagerecht mittig auf der Holzleiste (`_place_board`)
const VIEW_SIZE := Vector2(320, 200)
## Zeilen des Kampfprotokolls (eigene Texte)
const TEXT_LOG_ROUND := "– Runde %d –"
## A98 modern (Z-12): Solange Exposami wirkt, beginnt jeder Kampf mit einer Runde der Helden nur für Fernkampf und Zauber
## (Rundennummer 0); oben zählt eine Zeile die Gegnerwellen, die noch kommen
const AMBUSH_ROUND := 0
const TEXT_LOG_AMBUSH_ROUND := "– Exposami: Vorsprung der Helden –"
const TEXT_AMBUSH_ROUND := "Dank des Exposami seht Ihr die Gegner kommen: Eine Runde lang dürft Ihr schießen und zaubern, ehe sie handeln."
const TEXT_WAVES_ONE := "Exposami: noch eine Gegnerwelle unterwegs"
const TEXT_WAVES := "Exposami: noch %d Gegnerwellen unterwegs"
const TEXT_WAVES_NONE := "Exposami: keine Gegner mehr unterwegs"
const TEXT_LOG_ATTACK := "Angriff: %s gegen %s"
const TEXT_LOG_ROLL := "%s – %s: %s, %s"
const TEXT_LOG_DAMAGE := "%s erleidet %d Schaden."
const TEXT_SURRENDER := "Sich ergeben"
const TEXT_SURRENDER_ASK := "Wollt Ihr Euch ergeben? Die Meute verlangt %s und lässt Euch dann ziehen."
const TEXT_SURRENDER_POOR := "Sie verlangen %s, und so viel habt Ihr nicht. Anschreiben lassen sie nicht: Ihr müsst weiterkämpfen."
const TEXT_LOG_DEAD := "%s ist tot."
const TEXT_LOG_DOWN := "%s ist kampfunfähig."
const TEXT_LOG_FLED := "%s hat das Kampffeld verlassen."
const TEXT_LOG_WAITS := "%s wartet ab."
const TEXT_LOG_EVENT := "%s: %s"
## BP-Kosten eines Angriffs (KAMPF.md 9.2)
const ATTACK_BP := 3
const TEXT_ATTACK := "Attacke"
const TEXT_PARRY := "Parade"
const TEXT_DAMAGE := "Schaden"
const TEXT_SUCCESS := "geschafft!"
const TEXT_FAILURE := "nicht geschafft!"
const TEXT_DAMAGE_RESULT := "%d Schaden!"
## Zwischenschritte der Schadensanzeige: kritischer Zuschlag, Rüstungsschutz
const TEXT_CRITICAL_BONUS := "%+d kritisch"
const TEXT_ARMOUR_BONUS := "%+d RS"
const TEXT_SHOT := "Schuss"
const TEXT_THROW := "Wurf"
const TEXT_DODGE := "Ausweichen"
const TEXT_TOO_FAR := "zu weit!"
const TEXT_FUMBLE_QUESTION := "Patzer?"
const TEXT_FUMBLE_CONFIRM := "Patzer-Probe"
const TEXT_FUMBLE := "Patzer!"
const TEXT_LUCKY := "Glück gehabt!"
const TEXT_CRITICAL := "Kritischer Treffer!"
const TEXT_WEAPON_BROKEN := "Waffe zerbrochen!"
const TEXT_SELF_INJURY := "Selbstverletzung"
const TEXT_COUNTER := "Gegenschlag"
const TEXT_SECOND_STRIKE := "Nachschlag"
const TEXT_RESULTS := {Result.VICTORY: "Sieg!", Result.FLED: "Flucht!", Result.DEFEAT: "Niederlage!",
	Result.UNSEEN: "Unbemerkt"}
## Meldungen des Originals (FIGHT.LTX): keine Pfeile/Bolzen, Ziel blockiert, zu nah für einen
## %s, „Schuß“/„Wurf“, „Willst Du fliehen?“
const FIGHT_NO_ARROWS := 8
const FIGHT_NO_BOLTS := 9
const FIGHT_BLOCKED := 30
## Ein gefesselter Held kommt nicht los
const FIGHT_BOUND := 7
const FIGHT_TOO_CLOSE := 51
const FIGHT_SHOT_WORD := 81
const FIGHT_THROW_WORD := 82
const FIGHT_FLEE := 35
const FIGHT_INVALID_TARGET := 28
const FIGHT_TOO_FAR := 32
## Ecliptifactus nach Regelwerk: Talentprobe Selbstbeherrschung (Trio aus der Talenttabelle,
## tools/daten/talente.json), eigene Meldungen, BP des Schattens (Basis ohne Last)
const TALENT_SELF_CONTROL := "Selbstbeherrschung"
const TEXT_SHADOW := "Schatten"
const TEXT_SHADOW_RISES := "%s Schatten erhebt sich!"
const TEXT_SHADOW_DISTURBED := "%s verliert die Konzentration – der Zauber ist gestört."
const SHADOW_BP := 8
## Waffe wechseln, Sichern, Alte Optionen, Heldenoptionen (FIGHT.LTX)
const FIGHT_VALUES := 0
const FIGHT_NO_WEAPONS := 1
const FIGHT_WHICH_WEAPON := 2
const FIGHT_NO_BP := 17
const FIGHT_CHECK_VALUES := 26
const FIGHT_NOT_DANGEROUS := 29
const FIGHT_OUT_OF_POSITION := 39
const FIGHT_HOW_TO_ATTACK := 52
const FIGHT_BROKEN := 60
const FIGHT_CURSED := 61
const FIGHT_ATTACK_STYLE := 93
const FIGHT_HERO_OPTIONS := 94
const FIGHT_TARGET_FLEES := 102
const FIGHT_WAITS_AGAIN := 103
## Texte der Attackearten: Normal 54, Aggressiv 53, Vorsichtig 55
const STYLE_TEXTS := {Hero.AttackStyle.NORMAL: 54, Hero.AttackStyle.AGGRESSIVE: 53, Hero.AttackStyle.CAUTIOUS: 55}
const SWITCH_WEAPON_BP := 2
## Munition aus dem Rucksack nachladen (PT51): kostet wie Anlegen im Inventar 2 BP; eigene Texte (Pfeile, Bolzen)
const RELOAD_BP := 2
enum Reload { NONE, DONE, REFUSED }
const TEXT_RELOAD_ARROWS := "%s hat keine Pfeile mehr in der linken Hand und kann nicht mehr angreifen. Es gibt aber noch Pfeile im Rucksack. Sollen diese in die Hand genommen werden (%d BP)?"
const TEXT_RELOAD_BOLTS := "%s hat keine Bolzen mehr in der linken Hand und kann nicht mehr angreifen. Es gibt aber noch Bolzen im Rucksack. Sollen diese in die Hand genommen werden (%d BP)?"
const TEXT_RELOAD_ARROWS_NO_BP := "%s hat keine Pfeile mehr in der linken Hand und kann nicht mehr angreifen. Es gibt zwar noch Pfeile im Rucksack, aber %s hat nicht mehr genug BP, um sie in die linke Hand zu nehmen."
const TEXT_RELOAD_BOLTS_NO_BP := "%s hat keine Bolzen mehr in der linken Hand und kann nicht mehr angreifen. Es gibt zwar noch Bolzen im Rucksack, aber %s hat nicht mehr genug BP, um sie in die linke Hand zu nehmen."
## Gegenstände: Menütitel, benutzen, „%s benutzen“; das Inventar ersetzt „Ggst. wechseln“ (FIGHT 16)
## und „Ggst. wegwerfen“ (40) des Originals
const FIGHT_ITEMS := 25
const FIGHT_USE := 23
const FIGHT_USE_ITEM := 92
const TEXT_INVENTORY := "Inventar~(mind. 1 BP)"
const INVENTORY_MIN_BP := 1
## Tooltips im Handlungsmenü (eigene Texte)
const TEXT_TOOLTIP_AUTO_FIGHT := "Der Computer steuert deinen Helden oder die ganze Gruppe."
const TEXT_TOOLTIP_GUARD := "Beendet die Runde. Bis zu deinem nächsten Zug steigt deine Parade um %d."
const TEXT_TOOLTIP_GUARD_DSA2 := "Beendet die Runde. Wie im Original wirkt Sichern wie Abwarten, ohne den Paradebonus von %d (Regelvariante A8)."
const TEXT_TOOLTIP_REPEAT_MELEE := "Nahkampf gegen %s wiederholen."
const TEXT_TOOLTIP_REPEAT_RANGED := "Fernkampf auf %s wiederholen."
const TEXT_TOOLTIP_REPEAT_SPELL := "Zauber „%s“ auf %s wiederholen."
const TEXT_TOOLTIP_REPEAT_SPELL_NO_TARGET := "Zauber „%s“ wiederholen."
## Bei Bedarf geladen statt vorgeladen (G18.11 c): ohne `nlt.pck` darf das Laden der Skripte nichts Erzeugtes anfassen
static var CHARACTER_SCREEN: PackedScene:
	get:
		return load("res://ui/screens/CharacterScreen.tscn")
## Gegenstand benutzen: BP, Meldungen (nichts in der linken Hand, nicht jetzt, kann nicht benutzt
## werden, leeres Feld, kämpft auf Eurer Seite) und Gegenstände, die der Kampf ablehnt (Heidekraut,
## Noctrux-Dokument)
const USE_ITEM_BP := 3
const FIGHT_NOTHING_IN_LEFT_HAND := 71
const FIGHT_NOT_NOW := 91
const FIGHT_CANNOT_USE := 99
const FIGHT_EMPTY_FIELD := 75
const FIGHT_ON_YOUR_SIDE := 83
## A114: Zustände, die ein Angriff der Helden bricht
const CHARMED: Array[StringName] = [&"ally", &"bewitched", &"pacified"]
const TEXT_PROVOKED := "%s wendet sich nach Eurem Angriff gegen jeden in seiner Nähe – gegen Euch ebenso wie gegen Eure Gegner. Nur ein neuer Zauber kann den Zorn besänftigen."  # TR
## Sumpfrantzendokument (333) wie im Original nie im Kampf (Bugfix-Fassung 76: gegen einen Gegner gelesen, F90)
const NOT_IN_FIGHT: Array[int] = [333, 334, 335, 336]
## Ring (silber): zielt wie ein Wurfgegenstand und wirkt als Ignifaxius
const SILVER_RING := 251
## Netz (KAMPF.md 15.3): nur in Kampfart 3 (Sumpfrantze) auf ein Ziel; FIGHT 87 mit den Antworten 88–90
## (verschnürt mitnehmen → Gegenstand Sumpfrantze, totschlagen, laufenlassen)
const NET := 97
const SWAMP_RAT := 326
const FIGHT_NET_CAUGHT := 87
const FIGHT_NET_OPTIONS: Array[int] = [88, 89, 90]
## Kopfzeile der Spruchliste: Zauber, Fertigkeitswert, Kosten
const SPELL_HEADER: PackedStringArray = ["Zauber", "Reichweite", "ZfW", "AE"]  # TR
## Spalte Reichweite (Playtest 20.12.2026): Berührung, Fernzauber, ohne Ziel
const TEXT_RANGE_NEAR := "nah"
const TEXT_RANGE_FAR := "fern"
const TEXT_RANGE_NONE := "–"  # NO_TRANSLATE
## Gründe gesperrter Sprüche und Zauberfelder im Tooltip (die AE nennt FIGHT 58)
const TEXT_SPELL_NOT_IN_FIGHT := "Dieser Zauber lässt sich im Kampf nicht sprechen."
const TEXT_SPELL_NOT_ALLOWED := "Diesen Hexenfluch können nur Hexen sprechen."
const TEXT_SPELL_TOO_LOW := "ZfW %d: Sprechen lässt sich ein Zauber erst ab ZfW −5."
const TEXT_SCHOOL_NOT_IN_FIGHT := "Keiner dieser Zauber lässt sich im Kampf sprechen."
const TEXT_SCHOOL_TOO_LOW := "Keinen dieser Zauber beherrscht %s gut genug (ab ZfW −5)."
const TEXT_SCHOOL_REST_NOT_IN_FIGHT := "Die übrigen lassen sich im Kampf nicht sprechen."
## Probe im Tooltip der Zauberliste (PT29): Eigenschaften mit den Werten des Zaubernden, ZfW, ggf. gegen die MR
const TEXT_SPELL_PROBE := "Probe: %s (%s), ZfW %d"  # TR
const TEXT_SPELL_AGAINST_MR := " gegen MR"  # TR
## Heldensprüche, die im Kampf ohne Probe gelingen (Blitz); alle anderen würfeln, auch die mit eigenem Ablauf
const NO_PROBE_SPELLS: Array[int] = [49]
## „Zu wenig Astralenergie!“ im Tooltip gesperrter Zaubergruppen und Sprüche (PT30)
const FIGHT_TOO_LITTLE_ASTRAL := 58
## Computerkampf: Titel, „Nur dieser Held“, „Die ganze Gruppe“, Magie-Frage
const FIGHT_AUTO_FIGHT := 34
const FIGHT_ONLY_THIS_HERO := 63
const FIGHT_WHOLE_GROUP := 64
const FIGHT_CALCULATE := 65
## Kampfende (KAMPF.md 16.2/16.3): Beutemenü (FIGHT 14), Geld (15), AP je Held (33), Tagebuch Geld (85)
const TEXT_LOOT_QUESTION := 14
const TEXT_LOOT_MONEY := 15
const TEXT_AP_SHARE := 33
const TEXT_DIARY_MONEY := 85
## Tagebuch bei neuen Monsterarten (wie `DiarySystem.fight_text`; der Kampf lädt die Weltsysteme nicht, sonst Ladezyklus)
const TEXT_DIARY_FIGHT := 84
const TEXT_TAKE_ALL := "Alles nehmen"
const TEXT_DISTRIBUTE := "Einige nehmen / verteilen"
const TEXT_LOOT_NO_ROOM := "Nicht alles findet Platz (Rucksäcke voll oder Höchstlast erreicht): %s. Willst du die Beute im Inventar verteilen?"
## Beutemenü: Einträge je Seite wie im Original
const LOOT_PAGE := 15
## Kämpfe ohne Tagebucheintrag
const FIGHTS_WITHOUT_DIARY: Array[int] = [32, 131]
## Endkampf gegen den Drachen (0x493) und sein Tagebucheintrag
const DRAGON_FIGHT := 1171
## Schwierigkeitsgrad (G13.1d): Kämpfe ohne zusätzliche Gegner – Anführer und Einzelgegner mit eigenen Helfern (Ritter,
## Orkhäuptling, Hexe, Troll, Altar, Schloss der Elfen, Reisegesellschaft); dazu jeder Sonderkampf, jede Kampfart außer
## der gewöhnlichen und jeder Kampf, in dem keine Gegnerart mehrfach vorkommt
## A81: Kampf mit den Wellen der Schwarzmagier, Gegner je Welle und Runden zwischen zwei Wellen
const WAVES_FIGHT := 41
const WAVE_SIZE := 5
const WAVE_GAP := 3
const FIGHTS_WITHOUT_EXTRA_ENEMIES: Array[int] = [32, 131, 152, 163, 164, 165, 169, 170]
const TEXT_DIARY_DRAGON := 104
## Zeitraffer, solange der Kampf berechnet wird (das Original zeichnet dann gar nicht)
const CALCULATE_TIME_SCALE := 25.0
## Bild beim Berechnen: Hintergrund FI_CBACK (`tools/ace_godot.py`), Lage der Animation darauf, Leiste der Helden
## Pause nach dem Schlussbild (im Original 50 Bildwechsel)
const CALCULATE_END_SECONDS := 50.0 / 70.0
const CALCULATE_BACKGROUND := "res://assets/nlt/ace/FI_CALC/FI_CBACK.png"
const CALCULATE_ANIMATION_OFFSET := Vector2(8, 7)
const CALCULATE_ROW_GAP := 8
const CALCULATE_PORTRAIT := Vector2(32, 32)
const CALCULATE_FRAME_COLOR := Color(0.35, 0.35, 0.35)
const FIGHT_MAGIC_QUESTION := 47
const TEXT_REMEDIES_QUESTION := "Dürfen schwer verletzte Helden im Computerkampf Heilmittel benutzen?"
static var POPUP_LIST: PackedScene:
	get:
		return load("res://ui/common/PopupList.tscn")
static var POPUP_QUESTION: PackedScene:
	get:
		return load("res://ui/common/PopupQuestion.tscn")
static var POPUP_SPLIT: PackedScene:
	get:
		return load("res://ui/common/PopupSplit.tscn")

## Die Kampfszene (scenes/fights/dsa/…)
@export var fight: PackedScene
## Karte, auf der der Kampf beginnt (bestimmt die Szenenpalette, `FightPalette`)
@export var map_name := ""
## Gegnerzahl (Lagergefechte, Zufallskämpfe): nur die ersten so vielen Gegner der Liste, 0 = alle
@export var enemy_limit := 0
## Helden, die beim Kampfbeginn schlafen (Lagergefecht):
## Erscheinungsrunde 1, also Nachzügler der zweiten Runde, und noch schlafend
var sleeping_heroes: Array[Hero] = []
## Nur diese Helden kämpfen (leer = alle; Engine `solo_fighter` der Ereignisse)
var only_heroes: Array[Hero] = []
## Initiative der ersten Runde aus dem Ereignis (Kampfparameter: 1 Gegner, 2 Helden, sonst Zufall);
## −1 = die der Kampfszene
var initiative_override := -1
## A97 (T-07): die Gegner sind durchschaut – in der ersten Runde AT −2 (`fight_param` 3, dazu beginnen die Helden)
var enemies_caught_out := false
const CAUGHT_OUT_ATTACK := -2
## A97 (T-26): Hinterhalt der Helden – sie beginnen und haben in der ersten Runde AT +2 (`fight_param` 4)
var heroes_ambush := false
const AMBUSH_ATTACK := 2
## A97 (T-39): die Gegner sind gereizt – in der ersten Runde AT +2 (`fight_param` 5, sonst Initiative der Kampfszene)
var enemies_enraged := false
const ENRAGED_ATTACK := 2
## A97 (S-06): die Gruppe sieht den Kampf kommen – Kriegskunst und Aufstellung vor der ersten Runde (`FightDeployment`)
var tactics := false
var deployment: FightDeployment = null
var deployment_waits := not Settings.test_run
## Darf ein Held über den Brettrand fliehen? (Ereignisknoten `can_flee`)
var can_flee := true
## Nummer des Kampfs (FIGHT.LST bzw. 171) und gespeicherter Zustand zum Fortsetzen (`FightSave`, 29.11.2026)
var fight_number := -1
var _restore := {}
## Wetter auf dem Kampffeld (A123)
var weather := FightWeather.Kind.CLEAR
## Schalter A130 (Umgebung des Bretts, Rand), wie sie gerade gezeigt sind
var _surroundings_shown: Array = []
## Bilder je Sekunde der Laufanimationen (Original-Takt noch nicht ermittelt)
@export var walk_fps := 8.0
## Sekunden je Zwischenrichtung beim Drehen (z. B. Blick nach Osten zwischen NO und SO)
@export var turn_frame_duration := 0.08
## Bilder je Sekunde der Angriffs- und Paradeanimationen
@export var action_fps := 8.0
## So lange bleiben „geschafft!“/„nicht geschafft!“ von Attacke und Parade stehen
@export var result_hold_ms := 1200
## So lange bleibt „X Schaden!“ stehen
@export var damage_hold_ms := 1500
## Pause zwischen den Schritten der Schadensanzeige (Würfel → „+4“ → „−2 RS“ → „X Schaden!“)
@export var damage_step_ms := 600
## So lange bleibt ein Hinweis („Ziel: Blockiert.“) über dem Kampfbild stehen
@export var notice_ms := 1500
## Zauberprojektil (Stern): Millisekunden je 10-px-Schritt (KAMPFGRAFIK.md 6.1)
@export var projectile_step_ms := 30
## Geschosse im Fernkampf: Waffengattung → erste FIGHTDIV-Gruppe (+ Blickrichtung 0–3)
const MISSILE_SHOT := 4
const MISSILE_THROW := 5
const MISSILE_SPEAR := 6
const MISSILE_FIRST := {MISSILE_SHOT: 204, MISSILE_THROW: 241, MISSILE_SPEAR: 245}

var battlefield: FightScene
var active_slot: FightHeroSlot
## Verbleibende Bewegungspunkte des Helden am Zug
var bp_left := 0
var mode := Mode.MENU:
	set(value):
		var before := mode
		mode = value
		if (before == Mode.PICK_UP) != (value == Mode.PICK_UP):
			loot.show_choice(value == Mode.PICK_UP)
## A126: Rauferei ohne Waffen und ohne Tote (Option `brawl`), sonst null
var brawl: Brawl
## A125: Gegenstände auf dem Boden und die Beute, die die Gegner bei sich tragen
var loot := FightLoot.new(self)
## Laufende Kampfrunde (1 = erste); Nachzügler erscheinen zu Beginn ihrer Runde
var round_number := 1
## Grund des Kampfendes fürs Kampfprotokoll (`FightLog`)
var end_reason := ""
## A98: Zeile der Gegnerwellen (`update_wave_info`); hatte der Kampf je Wellen?
var _wave_info: Label
var _had_waves := false
## Geworfene Waffen [Heldenplatz, Gegenstand]; nach einem Sieg bekommt die Gruppe sie zurück
var thrown_items: Array = []
## Zauber im Kampf (Spruchliste, Proben, Wirkungen)
var magic: CombatMagic
var ai: FightAI
## Die Figur, die gerade handelt (Anzeige rechts oben)
var _actor: FightFigure
## Inventar für „Ggst. wechseln“ (Charakterbildschirm im Kampfmodus), beim ersten Öffnen erzeugt
var _inventory: CharacterScreen
## Kampfart dieses Kampfes (FightScene.kind); der Zweikampf kann im Lauf zur normalen werden
var fight_kind := FightScene.Kind.NORMAL
## Merker der Kampfart, den die Ereignisse vor dem Kampf setzen (`game_next_fight_mode`)
## Der letzte Sieg: alle Gegner sind geflohen, keiner ist gefallen (Ausgang `driven_off` des Kampfknotens)
static var driven_off := false
## Die geflohenen Helden des letzten Kampfs (`FightAftermath.scatter`)
static var escaped: Array[Hero] = []
## Was der letzte Kampf hinterlassen hat, für das Ereignis danach (A128, `EventWorldNodes.FIGHT_COUNTERS`): `powder_left`,
## `powder_burst` (heile Pulverfässer, Explosionen), `ally_fallen`, `ally_provoked` (Verbündete des Ereignisses, der Packesel nicht)
static var outcome := {}
const FIGHT_MODE_FLAG := &"game_next_fight_mode"
## Meldung über den reglosen ersten Gegner zu Beginn der Kampfart 3
const FIGHT_FIRST_ENEMY_IDLE := 101
## Kampfart 6: ein Bannbaladin hat ein Skelett getroffen, der Kampf ist gewonnen (`CombatMagicDSA2._bannbaladin`)
var skeleton_peace := false
## Kampfart 2: die übrigen Gegner sind schon auf der Flucht
var _all_flee := false
## „Kampf berechnen“ läuft: Zeitraffer, FI_CALC über dem Brett, eigene Zuschläge
var calculating := false
## Schlussbild des berechneten Kampfs, solange es läuft
var _calc_end: AcePlayer = null
var _calc_end_skipped := false
## Blendet große Gegner ab, die eine Figur dahinter verdecken
var _cover := FightCover.new()
var _fade := DecorFade.new()
## Wasser und Fässer auf dem Brett (A122)
var terrain := FightTerrain.new(self)
## Nach so vielen Runden ohne jede Veränderung gibt der Computerkampf die Helden zurück (`_stalled`): ohne einen einzigen
## Angriff bzw. mit Angriffen, die nie etwas bewirken
const STALLED_ROUNDS := 6
const FRUITLESS_ROUNDS := 40
const TEXT_LOG_STALLED := "Der Kampf tritt auf der Stelle. Eure Helden warten auf Befehle."  # TR
var _stalled_rounds := 0
var _idle_rounds := 0
var _attacked := false
var _last_picture := []
## Bot und Zufallsläufe (G18.12, Option `auto`): die ganze Gruppe kämpft per Computer, wo erlaubt per „Kampf berechnen“
var auto_play := false
## Prüfläufe (`CheckRuleExtremes`): `auto_play` nimmt nie „Kampf berechnen“, sondern immer den Computerkampf, auf Wunsch
## mit Zaubern
var auto_play_calculate := true
var auto_play_magic := false
var auto_play_remedies := true
## Zusätzliche Beute aus dem Ereignis (Kampf 171: z. B. das Kult-Dokument in FINAL3) und Geld
var extra_loot: Array[int] = []
## Gegner austauschen (A97, Vampir Praiodan): die ersten Gegner der Szene werden zu diesen Gegnerarten (MONSTER-Nummern), die
## übrigen fallen weg; Beute und Geld der Szene entfallen dann (Ereigniskampf auf einem fremden Brett)
var replace_enemies: Array[int] = []
## Verbündete (A121, die Krieger aus Ansvell gegen das Untier): Gegnerarten, die neben den Helden erscheinen, für sie kämpfen
## und beim Sieg nicht zählen
var allies: Array[int] = []
## Die Verbündeten sind angekettet (A128): am Rand des Bretts, reglos, für die Gegner kein Ziel; greift ein Held sie an, schlagen sie
## nach allem, was neben ihnen steht. Für den Sieg zählen sie nicht
var allies_chained := false
## Feste Dekoration des Ereignisses: [[Name, x, y], …] (`FightDecor.setup`)
var decor_place: Array = []
var extra_money := 0
## Ergebnis der Belohnung (für Prüfungen): AP je Held, Summe, neue Monsterarten
var last_rewards := {}
var _calc_layer: CanvasLayer
## Leiste beim Berechnen: je Held {slot, portrait, life, astral}
var _calc_bars: Array[Dictionary] = []
## Gegner (und Verbündete) handeln selbst; Prüfläufe schalten das ab, dann verfallen ihre Phasen
var enemies_act := true
## Nur für die Testszene (`tools/SpellLab.tscn`): der Kampf endet nie; diese Helden stehen nur da und handeln nie
var endless := false
var spectators: Array[FightHeroSlot] = []
## Der Spruch, für den gerade ein Ziel gewählt wird
var _spell: Spell
## Endkampf gegen den Drachen (0x493): Ablauf und Darstellung (`Dragon`); sonst null
var dragon: Dragon
## Prüfläufe: Eingangssequenz des Drachen überspringen
var skip_dragon_intro := false
## Feuerdämon (0x495), solange die Szene läuft (Speichern im wartenden Fenster)
var fire_demon: FireDemon

var _pathfinder: FightPathfinder
## Derselbe Weg um das Wasser herum (null = kein Wasser auf dem Brett)
var _dry_pathfinder: FightPathfinder
## Zugfolge: Seite am Zug, wie viele Phasen sie noch hintereinander ausführt, schon gewählt?
var _heroes_side := true
var _run_left := 0
var _side_chosen := false
## Taste während des Computerkampfs: die Helden kehren zum Spieler zurück
var _stop_auto := false
## Werte von `walk_fps` & Co. aus der Szene (Tempo Mittel), `_apply_speed` rechnet das eingestellte Tempo darauf
var _speed_base := {}
var _path: Array[Vector2i] = []
var _path_target := Vector2i(-1, -1)
## Geschlossene Tür, zu der `_path` führt (`FightDoors`), sonst leer
var _door: Array[Dictionary] = []
var _path_tile: Vector2i
var _out_of_reach_tile: Vector2i
var _attack_from_tile: Vector2i

## Verschiebung des Kampfbilds gegenüber seiner Lage mittig auf der Holzleiste
@export var board_offset := Vector2.ZERO
## Meldungen und Untertitel brechen ab dieser Breite um
@export var notice_max_width := 260.0
## Zeilen des Kampfprotokolls, wie sie angezeigt werden (für Prüfungen)
var log_lines: PackedStringArray = []
## Die Figur im Zielfeld oben rechts (null = keine)
var _target_figure: FightFigure
var _notice_tween: Tween

@onready var _menu: Control = %ActionMenu
## Die Würfelblöcke (Brett und Rahmen um je ein Würfelfenster) und ihre Plätze; fest gemerkt, weil ein Block beim
## Umhängen kurz aus dem Baum ist (dann findet `%` ihn nicht)
@onready var _first_block: Control = %FirstBlock
@onready var _second_block: Control = %SecondBlock
@onready var _left_slot: Control = %LeftSlot
@onready var _right_slot: Control = %RightSlot
## Größe des Menüfensters wie im Original; längere Übersetzungen machen es breiter (G17.7, `_fit_menu`)
@onready var _menu_size: Vector2 = %MenuSlot.custom_minimum_size
@onready var _move_option: PopupOption = %ActionMenu/Margin/Lines/Move
@onready var _donkey_life: LifeBar = %DonkeyLife
@onready var _attack_option: PopupOption = %ActionMenu/Margin/Lines/Attack
## Kampfprotokoll: Höhe der Lücke zwischen zwei Einträgen (Schriftgröße der Leerzeile) und Zeilen je Pfeilklick
const LOG_GAP := 3
const LOG_SCROLL_LINES := 3
## `Music.generation` beim Auflegen der Kampfmusik (nach einem Laden nimmt der Kampf nichts mehr herunter)
var _music_generation := -1


func _ready() -> void:
	_speed_base = {"walk_fps": walk_fps, "action_fps": action_fps, "turn_frame_duration": turn_frame_duration,
		"projectile_step_ms": projectile_step_ms}
	_apply_speed()
	# Pfeile des Kampfprotokolls: drei Zeilen je Klick statt weniger Pixel (Playtest PT32)
	var log_label: RichTextLabel = %Log
	log_label.get_v_scroll_bar().custom_step = log_label.get_theme_font(&"normal_font").get_height(
		log_label.get_theme_font_size(&"normal_font_size")) * LOG_SCROLL_LINES
	# Als eigene Szene gestartet (Spielwiese, Prüfung): die Startgruppe; im Spiel kämpft die Gruppe, die da ist (G18.4)
	if get_tree().current_scene == self:
		GameState.fill_demo_group()
	# Wer im Menü weiterklickt, hat die Meldungen gelesen
	for option in %ActionMenu/Margin/Lines.get_children():
		if option.has_signal(&"pressed"):
			option.connect(&"pressed", _close_notices)
	_move_option.pressed.connect(_start_move)
	_attack_option.pressed.connect(_start_attack)
	%CastSpell.pressed.connect(_start_spell)
	magic = GameState.rules.combat.new_magic(self)
	%ActionMenu/Margin/Lines/EndTurn.pressed.connect(_wait)
	%ActionMenu/Margin/Lines/SwitchWeapon.pressed.connect(_switch_weapon)
	%ActionMenu/Margin/Lines/Guard.pressed.connect(_guard)
	%ActionMenu/Margin/Lines/OldOptions.pressed.connect(_old_options)
	%ActionMenu/Margin/Lines/HeroOptions.pressed.connect(_hero_options)
	%ActionMenu/Margin/Lines/Items.pressed.connect(_items_menu)
	%ActionMenu/Margin/Lines/AutoFight.pressed.connect(_start_auto_fight)
	%ActionMenu/Margin/Lines/LoadGame.pressed.connect(_load_game)
	%Surrender.pressed.connect(_surrender)
	%Surrender.visible = brawl != null
	%Surrender.own_text = I18n.t(TEXT_SURRENDER)
	_setup_hud()
	if fight == null:
		return
	battlefield = fight.instantiate()
	if initiative_override >= 0:
		battlefield.initiative = initiative_override as FightScene.Initiative
	%Battlefield.add_child(battlefield)
	_place_board()
	FightDecor.setup(battlefield, map_name, _travel_landscape(), not Settings.rules.no_new_decorations, _restore, decor_place)
	weather = FightWeather.choose(FightDecor.is_outdoors(battlefield, map_name, _travel_landscape()), (battlefield.get_node("%Ground") as FightGround).snow,
		int(_restore.get("weather", -1)))
	FightWeather.show_on(battlefield, weather)
	FightPalette.apply(battlefield, map_name)
	battlefield.set_meta(&"dressed", true)
	if not (_restore.get("surroundings", {}) as Dictionary).is_empty():
		battlefield.set_meta(FightSurroundings.RECORD, _restore.surroundings)
	_update_surroundings()
	_path_tile = battlefield.marker_tile("path")
	_out_of_reach_tile = battlefield.marker_tile("out_of_reach")
	_attack_from_tile = battlefield.marker_tile("attack_from")
	_place_heroes()
	EnemyFigures.assign_missing(battlefield.get_node("%Enemies").get_children(), battlefield.fight_id)
	_limit_enemies()
	_replace_enemies()
	if brawl != null:
		brawl.dress(battlefield.get_node("%Enemies").get_children())
	if _restore.is_empty():
		_spread_waves()
		_add_extra_enemies()
		EnemyFigures.avoid(battlefield.get_node("%Enemies").get_children(), GameState.active_heroes())
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		enemy.prepare()
		enemy.apply_difficulty(GameState.difficulty)
		enemy.visible = enemy.appear_round == 0
		if enemies_caught_out and _restore.is_empty():
			enemy.add_modifier(&"at", CAUGHT_OUT_ATTACK, 1, &"caught_out")
		if enemies_enraged and _restore.is_empty():
			enemy.add_modifier(&"at", ENRAGED_ATTACK, 1, &"enraged")
	if heroes_ambush and _restore.is_empty():
		for slot in _hero_slots():
			slot.add_modifier(&"at", AMBUSH_ATTACK, 1, &"ambush")
	if _restore.is_empty():
		_add_allies()
		FightDonkey.setup(self)
	ai = FightAI.new(self)
	fight_kind = battlefield.kind
	# Kampfart aus dem Ereignis (`game_next_fight_mode`), gilt für diesen einen Kampf
	var event_kind := GameState.world.flag(FIGHT_MODE_FLAG)
	if event_kind in FightScene.Kind.values():
		fight_kind = event_kind as FightScene.Kind
	Music.push(battlefield.music if battlefield.music != null else MusicTrack.by_id(FightScene.DEFAULT_MUSIC))
	_music_generation = Music.generation
	FightLog.begin(self)
	loot.setup()
	# Debug-Konsole `win auto on`: jeden Kampf sofort gewinnen
	if auto_win:
		await get_tree().process_frame
		debug_win()
		return
	# Drache (0x493): ein Kampf auf dem Brett mit eigenem Rundenbeginn und eigenem Gegner
	if battlefield.special == FightScene.Special.DRAGON:
		for node in battlefield.get_node("%Enemies").get_children():
			if node is DragonEnemy:
				dragon = Dragon.new(self, node)
		if dragon != null:
			_menu.hide()
			await dragon.start(not skip_dragon_intro)
	elif battlefield.special != FightScene.Special.NONE:
		var special_result: Result = await _run_special()
		end_reason = "Sonderkampf %s" % FightScene.Special.find_key(battlefield.special)
		_finish(special_result)
		return
	# Gespeicherter Kampf (29.11.2026): Zustand einsetzen, der Held am Zug bekommt wieder das Menü
	if not _restore.is_empty():
		FightSave.apply(self, _restore)
		_resume_turn()
		return
	# Kampfart 3 (`game_next_fight_mode`, Sumpfrantze im Sumpf): Startmeldung im ersten Bild
	if event_kind == FightScene.Kind.FIRST_ENEMY_IDLE:
		await Ui.message(NltTexts.text("FIGHT", FIGHT_FIRST_ENEMY_IDLE))
	update_wave_info()
	deployment = FightDeployment.new(self)
	await deployment.run()
	if ambush_round_allowed():
		_start_round(AMBUSH_ROUND)
		_notice(I18n.t(TEXT_AMBUSH_ROUND), 2.5)
	else:
		_start_round(1)
	_next_phase()


## Würfelblöcke, Meldungen und Kampfbild verbinden: Klicks auf die Würfel kürzen ab, ein geöffnetes Würfelfenster
## kommt auf die Seite der Würfelnden, das Kampfbild folgt der Größe seines Bereichs
func _setup_hud() -> void:
	for window: DiceWindow in [%FirstDice, %SecondDice]:
		window.skip_signal = skip
		window.skip_requested.connect(skip.emit)
		window.opened.connect(_place_dice_block.bind(window))
	for block: Control in [_first_block, _second_block]:
		for part: Control in [block.get_node("Plank"), block.get_node("Frame")]:
			part.mouse_filter = Control.MOUSE_FILTER_STOP
			part.gui_input.connect(_on_skip_input)
	%Notice.gui_input.connect(_on_skip_input)
	%Notice.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_close_notice())
	%BoardArea.resized.connect(_place_board)


## Kampfbild waagerecht mittig, unten auf der Holzleiste (`board_offset` verschiebt es)
func _place_board() -> void:
	var area: Control = %BoardArea
	%Battlefield.position = Vector2(floorf((area.size.x - VIEW_SIZE.x) / 2), area.size.y - VIEW_SIZE.y) + board_offset
	_update_surroundings()


## Umgebung des Bretts (A130) nach den Schaltern; auch mitten im Kampf umzuschalten (`_process`)
func _update_surroundings() -> void:
	if battlefield == null or not battlefield.has_meta(&"dressed"):
		return
	_surroundings_shown = [Settings.rules.no_fight_extension, Settings.rules.fight_border]
	var area := Rect2(-%Battlefield.position, (%BoardArea as Control).size)
	FightWeather.surroundings = area
	FightSurroundings.update(battlefield, area, FightDecor.themes_here(battlefield, map_name, _travel_landscape()))
	FightWeather.show_on(battlefield, weather)


func _on_skip_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		skip.emit()


## Würfelblock des Fensters auf die Seite der Würfelnden: Helden rechts, Gegner links. Steht dort schon der andere
## Block (beide würfeln für dieselbe Seite), nimmt er die freie Seite. Das Brett zeigt Name und Handlung.
func _place_dice_block(window: DiceWindow) -> void:
	var block := _dice_block(window)
	var other_window: DiceWindow = %SecondDice if window == %FirstDice else %FirstDice
	var slot := _right_slot if window.heroes_act else _left_slot
	if other_window.visible and _dice_block(other_window).get_parent() == slot:
		slot = _left_slot if slot == _right_slot else _right_slot
	if block.get_parent() != slot:
		block.reparent(slot, false)
	var who := window.who if not window.who.is_empty() else window.title()
	(block.get_node("Plank/Lines/Who") as Label).text = who
	(block.get_node("Plank/Lines/What") as Label).text = window.title() if not window.who.is_empty() else ""
	block.visible = window.visible


## Ein Würfelblock steht, solange sein Fenster offen ist (die Abläufe öffnen und schließen nur die Fenster)
func _process(delta: float) -> void:
	if not _surroundings_shown.is_empty() and _surroundings_shown != [Settings.rules.no_fight_extension, Settings.rules.fight_border]:
		_update_surroundings()
	if not calculating:
		_cover.update(battlefield, delta)
		_fade.update(battlefield, delta)
		terrain.update()
	_update_donkey()
	for window: DiceWindow in [%FirstDice, %SecondDice]:
		var block := _dice_block(window)
		if block.visible != window.visible:
			block.visible = window.visible


## Packesel (A127): Symbol mit LE-Balken unter dem Portrait, solange er mitkämpft
func _update_donkey() -> void:
	var donkey := FightDonkey.find(self) if battlefield != null else null
	%DonkeyRow.visible = FightDonkey.is_prey(donkey)
	if %DonkeyRow.visible:
		_donkey_life.show_value(donkey.life, donkey.max_life)


func _dice_block(window: DiceWindow) -> Control:
	return _first_block if _first_block.is_ancestor_of(window) else _second_block


## Eine Zeile ins Kampfprotokoll (unten in der Mitte, scrollbar; die neueste Zeile bleibt sichtbar)
func log_line(text: String) -> void:
	var line := NltTexts.plain(text).replace("\n", " ").strip_edges()
	if line.is_empty():
		return
	FightLog.shown("Protokoll", line)
	var label: RichTextLabel = %Log
	if not log_lines.is_empty():
		label.newline()
		# kleiner Abstand zwischen zwei Einträgen, damit umbrochene Zeilen zusammen bleiben (PT32)
		label.push_font_size(LOG_GAP)
		label.add_text(" ")
		label.pop()
		label.newline()
	label.add_text(line)
	log_lines.append(line)


## Wurf im Protokoll: wer, was, die Augen, das Ergebnis
func log_roll(who: String, what: String, rolls: Array, result: String) -> void:
	var eyes: PackedStringArray = []
	for value: Variant in rolls:
		eyes.append(str(value))
	log_line(I18n.t(TEXT_LOG_ROLL) % [who, what, ", ".join(eyes), result])


## Zustand einer Figur vor dem Schaden (`log_damage`): 2 handlungsfähig, 1 lebt, 0 tot
static func figure_state(figure: FightFigure) -> int:
	return 2 if figure.is_capable() else (1 if figure.is_alive() else 0)


## Schaden im Protokoll, dazu Tod bzw. Kampfunfähigkeit, wenn er sie gebracht hat (`before`: `figure_state` vorher)
func log_damage(target: FightFigure, amount: int, before: int) -> void:
	log_line(I18n.t(TEXT_LOG_DAMAGE) % [target.display_name(), amount])
	if before > 0 and not target.is_alive():
		log_line(I18n.t(TEXT_LOG_DEAD if brawl == null else TEXT_LOG_DOWN) % target.display_name())
	elif before > 1 and not target.is_capable():
		log_line(I18n.t(TEXT_LOG_DOWN) % target.display_name())


## Kampf vor dem Einhaengen setzen (`SceneRouter.change_mode(&"fight", {"fight": …})`)
## Sonderkampf als Szene statt der Runden auf dem Brett (0x495 Feuerdämon); liefert das Ergebnis
func _run_special() -> Result:
	_menu.hide()
	match battlefield.special:
		FightScene.Special.FIRE_DEMON:
			fire_demon = FireDemon.new(self)
			if _restore.get("fire_demon") is Dictionary:
				fire_demon.restore(_restore.fire_demon)
			var result: Result = await fire_demon.run()
			fire_demon = null
			return result
	return Result.VICTORY


func configure(options: Dictionary) -> void:
	if options.has("fight"):
		fight = options.fight
	map_name = options.get("map", "")
	enemy_limit = options.get("enemy_limit", 0)
	sleeping_heroes.assign(options.get("sleeping_heroes", []))
	only_heroes.assign(options.get("only_heroes", []))
	can_flee = options.get("can_flee", true)
	brawl = options.get("brawl")
	fight_number = int(options.get("number", -1))
	_restore = options.get("restore", {})
	skip_dragon_intro = options.get("skip_dragon_intro", skip_dragon_intro) or not _restore.is_empty()
	auto_play = options.get("auto", false)
	extra_loot.assign(options.get("loot", []).map(func(item: Variant) -> int: return int(item)))
	extra_money = int(options.get("money", 0))
	replace_enemies.assign(options.get("replace_enemies", []).map(func(id: Variant) -> int: return int(id)))
	allies.assign(options.get("allies", []).map(func(id: Variant) -> int: return int(id)))
	allies_chained = bool(options.get("allies_chained", false))
	decor_place = options.get("decor_place", [])
	var fight_param := int(options.get("fight_param", 0))
	tactics = bool(options.get("tactics", false)) or fight_param in [2, 3, 4]
	match fight_param:
		1:
			initiative_override = FightScene.Initiative.ENEMIES
		2:
			initiative_override = FightScene.Initiative.HEROES
		3:
			initiative_override = FightScene.Initiative.HEROES
			enemies_caught_out = true
		4:
			initiative_override = FightScene.Initiative.HEROES
			heroes_ambush = true
		5:
			initiative_override = -1
			enemies_enraged = true
		_:
			initiative_override = -1
	if options.has("initiative_override"):
		initiative_override = int(options.initiative_override)


func _enter_tree() -> void:
	DebugConsole.register("roll", _debug_roll, "roll 4W6+6 – Würfelwurf im Würfelfenster zeigen (W6/W20, 1–9 Würfel)")  # NO_TRANSLATE
	DebugConsole.register("force", _debug_force,
			"force 20 20 2 – die nächsten Würfe im Kampf vorgeben (z. B. Patzer, kritischer Treffer)")  # NO_TRANSLATE


func _exit_tree() -> void:
	Audio.set_computer_fight(false)
	DebugConsole.unregister("roll")
	DebugConsole.unregister("force")
	_end_calculation()
	if battlefield != null and Music.generation == _music_generation:
		Music.pop()


func _debug_force(args: String) -> String:
	for part in args.split(" ", false):
		if part.is_valid_int():
			GameState.rules.dice.forced.append(int(part))
	return "Vorgegeben: %s" % [GameState.rules.dice.forced]


## Gegner austauschen (`replace_enemies`): die ersten Gegner bekommen die neuen Gegnerarten, die übrigen fallen weg;
## Beute und Geld der Szene gelten nicht
func _replace_enemies() -> void:
	if replace_enemies.is_empty():
		return
	battlefield.loot = []
	battlefield.money = 0
	var enemies := battlefield.get_node("%Enemies")
	var nodes := enemies.get_children()
	for index in nodes.size():
		var node := nodes[index] as FightEnemy
		if index < replace_enemies.size():
			node.enemy = Database.enemy(replace_enemies[index])
			node.appear_round = 0
			EnemyFigures.dress(node, nodes)
		else:
			enemies.remove_child(node)
			node.queue_free()
	# Große Gegner: der Startplatz der Szene gilt nur einem Feld
	for node: FightEnemy in enemies.get_children():
		if node.is_queued_for_deletion():
			continue
		if node.is_wide():
			var place := Archdemon.find_place(battlefield, node.cell, node, node.span())
			if place != null and place.victims.is_empty():
				node.cell = place.field
		elif node.enemy != null and node.enemy.two_cell:
			_place_long(node)


## Gegner mit Hinterfeld: das nächste Feld, auf dem beide Felder begehbar und frei sind
func _place_long(node: FightEnemy) -> void:
	var walkable := {}
	for field in battlefield.walkable_fields():
		walkable[field] = true
	for other in battlefield.figures_on_board():
		if other != node:
			for field in other.occupied_fields():
				walkable.erase(field)
	var start := node.cell
	var back := FightEnemy.BACK_FIELD[node.facing]
	var best := 1 << 20
	for field: Vector2i in walkable:
		var distance := absi(field.x - start.x) + absi(field.y - start.y)
		if distance < best and walkable.has(field + back):
			best = distance
			node.cell = field


## Gegnerzahl: nur die ersten `enemy_limit` Gegner der Liste kämpfen
func _limit_enemies() -> void:
	if enemy_limit <= 0:
		return
	var enemies := battlefield.get_node("%Enemies")
	for node in enemies.get_children().slice(enemy_limit):
		enemies.remove_child(node)
		node.queue_free()


## A81 (O1, Nutzerentscheidung 12.12.2026): Die Schwarzmagier an Kreuzung 41 (Kampf 41) kommen modern in kleineren
## Wellen von `WAVE_SIZE` Gegnern mit `WAVE_GAP` Runden Abstand statt 10 sofort und 4/3/3 in den Runden 3/6/8. Reihenfolge:
## erst die Gegner der frühen Wellen des Originals, die erste Welle gemischt (Kampfmagier und Streuner im Wechsel)
func _spread_waves() -> void:
	if battlefield.fight_id != WAVES_FIGHT or Settings.rules.black_mages_original_waves:
		return
	var enemies: Array[FightEnemy] = []
	for node in battlefield.get_node("%Enemies").get_children():
		enemies.append(node as FightEnemy)
	var first := enemies.filter(func(enemy: FightEnemy) -> bool: return enemy.appear_round == 0)
	var later := enemies.filter(func(enemy: FightEnemy) -> bool: return enemy.appear_round > 0)
	later.sort_custom(func(a: FightEnemy, b: FightEnemy) -> bool: return a.appear_round < b.appear_round)
	# Erste Welle des Originals nach Art aufteilen und im Wechsel einreihen
	var kinds := {}
	for enemy: FightEnemy in first:
		kinds.get_or_add(enemy.enemy.monster_id, []).append(enemy)
	var order: Array = []
	while order.size() < first.size():
		for kind: Array in kinds.values():
			if not kind.is_empty():
				order.append(kind.pop_front())
	order.append_array(later)
	for i in order.size():
		@warning_ignore("integer_division")
		(order[i] as FightEnemy).appear_round = i / WAVE_SIZE * WAVE_GAP


## Schwierigkeitsgrad (G13.1d): 1 bis `extra_enemies` weitere Gegner einer Art, die in diesem Kampf mehrfach vorkommt,
## auf freie Felder neben einem von ihnen; sie erscheinen mit ihm und bringen AP wie jeder andere
func _add_extra_enemies() -> void:
	var most := GameState.difficulty.extra_enemies
	if most <= 0 or not allows_extra_enemies():
		return
	var groups := {}
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		groups.get_or_add(enemy.enemy.monster_id, []).append(enemy)
	var sources: Array[FightEnemy] = []
	for monster: int in groups:
		if groups[monster].size() >= 2:
			sources.append_array(groups[monster])
	var dice := GameState.rules.dice
	for i in dice.between(1, most):
		var source := sources[dice.between(0, sources.size() - 1)]
		var extra := _spawn(source.enemy, "Extra_%d" % (i + 1), source.cell, false)
		extra.facing = source.facing
		extra.appear_round = source.appear_round


## Verbündete auf freie Felder neben den ersten Helden; ein gespeicherter Kampf bringt sie selbst mit (`FightSave`)
func _add_allies() -> void:
	var slots := _hero_slots()
	for i in allies.size():
		if slots.is_empty() or Database.enemy(allies[i]) == null:
			return
		var beside := slots[i % slots.size()]
		var ally := _spawn(Database.enemy(allies[i]), "Ally_%d" % (i + 1), beside.cell, true)
		ally.facing = beside.facing
		ally.add_status(&"comrade")
		if allies_chained:
			ally.add_status(&"chained")
		var place := _place_of_ally(ally, beside.cell)
		if place.x < 0:   # kein Platz auf dem Brett
			battlefield.get_node("%Enemies").remove_child(ally)
			ally.queue_free()
			continue
		ally.cell = place


## Freier Platz für alle Felder eines Verbündeten: so nah wie möglich bei `start`; angekettet am Rand des Bretts, weit weg von den
## Helden. (−1, −1) = keiner
func _place_of_ally(ally: FightEnemy, start: Vector2i) -> Vector2i:
	var free := {}
	for field in battlefield.walkable_fields():
		if not battlefield.is_deep_water(field):
			free[field] = true
	var ground := free.duplicate()
	for figure in battlefield.figures_on_board():
		if figure != ally:
			for field in figure.occupied_fields():
				free.erase(field)
	var best := Vector2i(-1, -1)
	var best_score := INF
	var before := ally.cell
	for anchor in battlefield.walkable_fields():
		ally.cell = anchor
		var fields := ally.occupied_fields()
		if not fields.all(func(field: Vector2i) -> bool: return free.has(field)):
			continue
		var score := float((anchor - start).length_squared())
		if ally.has_status(&"chained"):
			# Rand: möglichst viele Nachbarfelder liegen nicht mehr auf dem Brett
			var edge := 0
			for field in fields:
				for step in FightFigure.STEPS:
					if not ground.has(field + step) and not (field + step) in fields:
						edge += 1
			score = -100.0 * mini(edge, 3) - (anchor - start).length()
		if score < best_score:
			best_score = score
			best = anchor
	ally.cell = before
	return best


## Ob dieser Kampf zusätzliche Gegner bekommen darf (`_add_extra_enemies`)
func allows_extra_enemies() -> bool:
	if brawl != null:
		return false
	if battlefield.special != FightScene.Special.NONE or battlefield.fight_id in FIGHTS_WITHOUT_EXTRA_ENEMIES:
		return false
	if battlefield.kind != FightScene.Kind.NORMAL or GameState.world.flag(FIGHT_MODE_FLAG) in FightScene.Kind.values() \
			and GameState.world.flag(FIGHT_MODE_FLAG) != FightScene.Kind.NORMAL:
		return false
	var seen := {}
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy.is_arkandor():
			return false
		if seen.has(enemy.enemy.monster_id):
			return true
		seen[enemy.enemy.monster_id] = true
	return false


## Helden der aktiven Gruppe auf die Plätze 1–6, der Gast-NPC auf Platz 7; freie Plätze verschwinden
func _place_heroes() -> void:
	var members := GameState.active().members
	for node in battlefield.get_node("%Heroes").get_children():
		var slot := node as FightHeroSlot
		var hero: Hero = null
		if slot.slot <= members.size():
			hero = members[slot.slot - 1]
		elif slot.slot == 7:
			hero = GameState.guest
		if not only_heroes.is_empty() and not hero in only_heroes:
			hero = null
		slot.hero = hero
		slot.visible = hero != null
		if hero != null and hero in sleeping_heroes:
			slot.appear_round = 1
			slot.visible = false
			slot.add_status(&"asleep")


## Besetzte Heldenplätze in Zugreihenfolge (nach Platznummer)
func _hero_slots() -> Array[FightHeroSlot]:
	var slots: Array[FightHeroSlot] = []
	for node in battlefield.get_node("%Heroes").get_children():
		if (node as FightHeroSlot).hero != null:
			slots.append(node)
	slots.sort_custom(func(a: FightHeroSlot, b: FightHeroSlot) -> bool: return a.slot < b.slot)
	return slots


## Phase eines Helden, den der Spieler steuert: Menü mit den BP, die er in dieser Runde noch hat
func _start_turn(slot: FightHeroSlot) -> void:
	active_slot = slot
	bp_left = slot.bp
	_show_actor(slot)
	_show_menu()


## Nach dem Laden: der gespeicherte Held am Zug mit seinen übrigen BP
func _resume_turn() -> void:
	for slot in _hero_slots():
		if slot.slot == int(_restore.get("active_slot", -1)):
			slot.bp = int(_restore.get("bp_left", slot.bp))
			_start_turn(slot)
			return
	_next_phase()


## Lässt sich jetzt speichern? Nur, wenn ein Held des Spielers am Zug ist und das Menü wartet (auch gegen den Drachen) –
## nicht beim Durchrechnen und nicht, wenn das Ereignis des Kampfs nicht fortsetzbar ist. Der Feuerdämon ist eine Szene
## mit Fragen in Fenstern ohne Heldenzug; dort gibt es keinen Speicherpunkt (wie in Ereignissen)
func can_save() -> bool:
	if fire_demon != null:   # Feuerdämon: in einem Fenster der Szene
		return fire_demon.waiting and SceneRouter.fight_saveable
	return mode == Mode.MENU and active_slot != null and battlefield != null \
		and battlefield.special != FightScene.Special.FIRE_DEMON and not calculating and not auto_play \
		and SceneRouter.fight_saveable and _menu.visible


## „Sich ergeben“ (nur in einer Rauferei, A126): gegen Geld ziehen lassen. Wer nicht genug hat, muss weiterkämpfen.
func _surrender() -> void:
	var trade := GameState.rules.trade
	var amount := Brawl.money_text(brawl.price)
	if GameState.active().money_heller < brawl.price:
		_notice(I18n.t(TEXT_SURRENDER_POOR) % amount)
		return
	mode = Mode.BUSY
	if not await Ui.confirm(I18n.t(TEXT_SURRENDER_ASK) % amount):
		_show_menu()
		return
	trade.pay(GameState.active(), brawl.price)
	brawl.surrendered = true
	end_reason = "Rauferei: die Helden haben sich ergeben"  # NO_TRANSLATE
	_finish(Result.FLED)


## „Runde beenden“: Der Held wartet ab (Handlung 0x0C), seine Phase ist vorbei
func _wait() -> void:
	active_slot.last_action = FightHeroSlot.Action.WAIT
	log_line(I18n.t(TEXT_LOG_WAITS) % active_slot.display_name())
	end_turn()


## Der Held am Zug beendet seine Phase („Runde beenden“ bzw. nach einem Angriff oder Zauber); die
## übrigen BP behält er für eine zweite Phase (Axxeleratus)
func end_turn() -> void:
	_menu.hide()
	_clear_path()
	active_slot.bp = bp_left
	_next_phase()


## Neue Runde (KAMPF.md 3, 9.1): Zustände zählen herunter, Nachzügler erscheinen auf ihrem Platz
## bzw., wenn der belegt ist, auf dem nächsten freien Feld in Kreuzform (8.4). Dann bekommt jede
## Figur ihre Phasen und BP, und die Initiative legt fest, welche Seite beginnt.
func _start_round(number: int) -> void:
	round_number = number
	log_line(I18n.t(TEXT_LOG_AMBUSH_ROUND) if number == AMBUSH_ROUND else I18n.t(TEXT_LOG_ROUND) % number)
	if number > 1:
		terrain.next_round()
		for group in ["%Enemies", "%Heroes"]:
			for node in battlefield.get_node(group).get_children():
				(node as FightFigure).tick_round()
		for node in battlefield.get_node("%Enemies").get_children():
			var enemy := node as FightEnemy
			FightAggro.cool_down(enemy)
			# Kampfart 4: keine Nachzügler
			if enemy.appear_round <= 0 or fight_kind == FightScene.Kind.ENEMIES_FRIGHTENED:
				continue
			enemy.appear_round -= 1
			if enemy.appear_round == 0:
				enemy.cell = _free_field_near(enemy)
				enemy.visible = true
		# Schlafende Helden des Lagergefechts kommen ebenso auf ihren Platz bzw. daneben
		for slot in _hero_slots():
			if slot.appear_round > 0:
				slot.appear_round -= 1
				if slot.appear_round == 0:
					slot.cell = _free_field_near(slot)
					slot.visible = true
		_count_shadows()
	for group in ["%Enemies", "%Heroes"]:
		for node in battlefield.get_node(group).get_children():
			var figure := node as FightFigure
			figure.phases = figure.round_phases() if figure.takes_phases() and not figure in spectators else 0
			figure.bp = figure.round_bp()
	# Kampfarten: 3 – der erste Gegner handelt nicht; 5 – nur er
	var first := _first_enemy()
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if fight_kind == FightScene.Kind.FIRST_ENEMY_IDLE and enemy == first \
				or fight_kind == FightScene.Kind.DUEL and enemy != first:
			enemy.phases = 0
		# Kampfart 4: alle Gegner sind verängstigt
		if fight_kind == FightScene.Kind.ENEMIES_FRIGHTENED and number == 1:
			enemy.add_status(&"fleeing")
	update_wave_info()
	FightLog.snapshot(self, "Rundenbeginn")
	# Exposami-Runde: nur die Helden, die der Spieler führt
	if number == AMBUSH_ROUND:
		for node in battlefield.get_node("%Enemies").get_children():
			(node as FightEnemy).phases = 0
		for slot in _hero_slots():
			if not slot.is_controllable():
				slot.phases = 0
		_heroes_side = true
		_run_left = 0
		_side_chosen = false
		return
	# Die Initiative des Kampfes gilt nur für die erste Runde
	var initiative := battlefield.initiative if number == 1 else FightScene.Initiative.RANDOM
	match initiative:
		FightScene.Initiative.HEROES:
			_heroes_side = true
		FightScene.Initiative.ENEMIES:
			_heroes_side = false
		_:
			_heroes_side = GameState.rules.dice.chance(2)
	_run_left = 0
	_side_chosen = false


## A98 modern: Exposami wirkt, und der Kampf ist ein gewöhnlicher (kein Zweikampf, kein Drache, kein Sonderkampf)
func ambush_round_allowed() -> bool:
	return ExposamiSense.active() and fight_kind != FightScene.Kind.DUEL and dragon == null \
		and battlefield.special == FightScene.Special.NONE and not _enemies_on_board().is_empty()


## Gegnerwellen, die noch kommen: verschiedene Ankunftsrunden der lebenden, noch nicht erschienenen Gegner
func pending_waves() -> int:
	var rounds := {}
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy.appear_round > 0 and enemy.is_alive():
			rounds[enemy.appear_round] = true
	return rounds.size()


## Zeile oben über dem Brett (A98 modern, solange Exposami wirkt): Gegnerwellen, die noch kommen; nur in Kämpfen mit
## Wellen, danach „keine mehr“
func update_wave_info() -> void:
	if battlefield == null:
		return
	var waves := pending_waves() if ExposamiSense.active() else 0
	_had_waves = _had_waves or waves > 0
	if _wave_info == null:
		if not _had_waves:
			return
		_wave_info = Label.new()
		_wave_info.name = "WaveInfo"
		_wave_info.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_wave_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_wave_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_wave_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		get_node("Hud/TopMargin/TopRow/Spacer").add_child(_wave_info)
	_wave_info.visible = _had_waves and ExposamiSense.active()
	if waves == 0:
		_wave_info.text = I18n.t(TEXT_WAVES_NONE)
	else:
		_wave_info.text = I18n.t(TEXT_WAVES_ONE) if waves == 1 else I18n.t(TEXT_WAVES) % waves


## Ecliptifactus nach Regelwerk: Sind die bezahlten Runden um, vergeht der Schatten (ohne die Strafe für einen gefallenen
## Schatten)
func _count_shadows() -> void:
	for slot in _hero_slots():
		var shadow := slot.shadow
		if shadow == null or not shadow.is_alive():
			continue
		shadow.shadow_rounds -= 1
		if shadow.shadow_rounds <= 0:
			shadow.fled = true
			shadow.hide()
			slot.shadow = null


## Zugfolge (KAMPF.md 3 und 9.1): Die Seiten wechseln sich ab; hat die Seite am Zug
## mehr Phasen übrig als die andere, führt sie (eigene ÷ andere) Phasen hintereinander aus, sonst
## eine. Welche Figur der Seite handelt, ist Zufall. Gegner und Helden, die der Spieler nicht steuert,
## übernimmt die KI; die Schleife endet, sobald ein Held des Spielers am Zug ist oder der Kampf endet.
## Haben beide Seiten keine Phasen mehr, beginnt die nächste Runde.
func _next_phase() -> void:
	while true:
		await _notices_closed()   # erst weiter, wenn der Spieler alle Meldungen gelesen hat
		if _check_end():
			return
		var heroes := _figures_with_phases(true)
		var enemies := _figures_with_phases(false)
		if heroes.is_empty() and enemies.is_empty():
			if _computer_fight() and _stalled():
				_hand_back_stalled()
				await get_tree().process_frame   # auch der Bot friert nicht ein
				if not is_inside_tree():
					return
			_start_round(round_number + 1)
			if _figures_with_phases(true).is_empty() and _figures_with_phases(false).is_empty():
				push_error("Kampf: niemand kann handeln")
				return
			continue
		if _run_left <= 0:
			if _side_chosen:
				_heroes_side = not _heroes_side
			_side_chosen = true
			if (heroes if _heroes_side else enemies).is_empty():
				_heroes_side = not _heroes_side
			# Kampfart 4: die Gegner ziehen immer, solange sie Phasen haben
			if fight_kind == FightScene.Kind.ENEMIES_FRIGHTENED:
				_heroes_side = enemies.is_empty()
			var own := _phase_sum(heroes if _heroes_side else enemies)
			var other := _phase_sum(enemies if _heroes_side else heroes)
			@warning_ignore("integer_division")
			_run_left = own / other if own > other and other > 0 else 1
		var side := heroes if _heroes_side else enemies
		if side.is_empty():
			_run_left = 0
			continue
		_run_left -= 1
		var figure: FightFigure = GameState.rules.dice.pick(side)
		# Zweikampf: der Held des Zweikampfs zuerst
		if fight_kind == FightScene.Kind.DUEL and duel_hero() in side:
			figure = duel_hero()
		figure.phases -= 1
		FightLog.phase(self, figure)
		if figure is FightHeroSlot:
			if await _hero_phase(figure):
				return
		elif dragon != null and figure == dragon.enemy:
			if enemies_act:
				_menu.hide()
				_show_actor(figure)
				await dragon.take_turn()
		elif magic.release_states(figure as FightEnemy) and enemies_act:
			_menu.hide()
			_show_actor(figure)
			await FightMorale.check(self, figure as FightEnemy)
			await ai.take_turn(figure)


## Tritt der Computerkampf auf der Stelle? Zählt die Runden, in denen sich niemand bewegt, niemand LE oder AE verloren und
## (`_idle_rounds`) niemand angegriffen hat (z. B. steht ein Gegner in einer Nische, und ein Bewusstloser versperrt den einzigen Zugang)
func _stalled() -> bool:
	var picture := []
	for group in ["%Enemies", "%Heroes"]:
		for node in battlefield.get_node(group).get_children():
			var figure := node as FightFigure
			if not figure.visible or not figure.is_alive() or FightDonkey.is_donkey(figure):
				continue
			picture.append_array([figure, figure.cell, figure.astral(), figure.appear_round, figure.is_capable(), FightAI._life(figure)])
	var unchanged := picture == _last_picture and pending_waves() == 0
	_stalled_rounds = _stalled_rounds + 1 if unchanged else 0
	_idle_rounds = _idle_rounds + 1 if unchanged and not _attacked else 0
	_last_picture = picture
	_attacked = false
	return _idle_rounds >= STALLED_ROUNDS or _stalled_rounds >= FRUITLESS_ROUNDS


## F98: Der Computer findet keinen Zug mehr, der etwas ändert – die Helden kommen zurück in die Hand des Spielers. Ohne das
## rechnete „Kampf berechnen“ endlos weiter und das Spiel blieb stehen.
func _hand_back_stalled() -> void:
	_stalled_rounds = 0
	_idle_rounds = 0
	_stop_auto = true
	_end_calculation()
	log_line(I18n.t(TEXT_LOG_STALLED))


## Phase eines Helden (KAMPF.md 3): Schläft er,
## wacht er mit 75 % auf; geblendet verliert er die Phase. Auf der Flucht läuft er zum Rand; im
## Computerkampf, verhext oder als NPC handelt die KI, aber nur mit mehr als 2 BP. Liefert true, wenn
## der Spieler am Zug ist.
func _hero_phase(slot: FightHeroSlot) -> bool:
	if _stop_auto:
		_stop_auto = false
		for other in _hero_slots():
			other.auto_fight = false
	_apply_speed()
	if slot.has_status(&"asleep"):
		if GameState.rules.dice.chance(4):
			return false
		slot.remove_status(&"asleep")
		slot.update_figure()
	if slot.has_status(&"blinded"):
		return false
	# Ecliptifactus (DSA2): der Zähler sinkt zu Beginn jeder Phase
	if slot.eclipse_left > 0:
		slot.eclipse_left -= 1
		if slot.eclipse_left == 0:
			slot.remove_status(&"ecliptifactus")
	# Ecliptifactus nach Regelwerk: die Konzentration ist vorbei, der Schatten erhebt sich
	if slot.has_status(&"concentrating"):
		await _complete_shadow(slot)
	await FightPanic.check(self, slot)
	if not slot.is_controllable():
		if slot.is_capable() and (slot.has_status(&"fleeing") or slot.bp > 2):
			active_slot = slot
			_menu.hide()
			_show_actor(slot)
			await ai.take_turn(slot)
		return false
	_start_turn(slot)
	return true


## Figuren einer Seite (Heldenplätze bzw. Gegner), die in dieser Runde noch Phasen haben
func _figures_with_phases(hero_side: bool) -> Array[FightFigure]:
	var out: Array[FightFigure] = []
	for node in battlefield.get_node("%Heroes" if hero_side else "%Enemies").get_children():
		var figure := node as FightFigure
		if figure.phases > 0 and figure.takes_phases():
			out.append(figure)
	return out


func _phase_sum(figures: Array[FightFigure]) -> int:
	var total := 0
	for figure in figures:
		total += figure.phases
	return total


## Freies Feld suchen wie im Original: Abstand 1, 2, 3 … je in −x, +y, +x, −y; bei Zweifeld-Gegnern
## muss auch das Hinterfeld frei sein. Die Figur selbst zählt nicht: Eine Beschwörung steht schon auf ihrem Zielfeld
func _free_field_near(figure_to_place: FightFigure) -> Vector2i:
	var occupied := {}
	for figure in battlefield.figures_on_board():
		if figure == figure_to_place:
			continue
		for field in figure.occupied_fields():
			occupied[field] = true
	var walkable := {}
	for field in battlefield.walkable_fields():
		walkable[field] = true
	var start := figure_to_place.cell
	var directions: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1)]
	for distance in range(0, FightScene.BOARD_SIZE.x + FightScene.BOARD_SIZE.y):
		for direction in (directions if distance > 0 else [Vector2i.ZERO]):
			var field: Vector2i = start + direction * distance
			figure_to_place.cell = field
			var free := true
			for f in figure_to_place.occupied_fields():
				free = free and walkable.has(f) and not occupied.has(f)
			if free:
				return field
	return start


## Erster Gegner des Kampfes (erster Eintrag in FIGHT.LST)
func _first_enemy() -> FightEnemy:
	var enemies := battlefield.get_node("%Enemies")
	return enemies.get_child(0) as FightEnemy if enemies.get_child_count() > 0 else null


## Held des Zweikampfs: der erste lebende Held nach Platz
func duel_hero() -> FightHeroSlot:
	for slot in _hero_slots():
		if slot.is_alive():
			return slot
	return null


const TEXT_SATED := "%s hat sich satt getrunken und löst sich in der Dunkelheit auf."
const FADE_SECONDS := 1.2


## Greift ein Held im Zweikampf einen anderen als den ersten Gegner an, wird es ein normaler Kampf
func _check_duel_target(enemy: FightEnemy) -> void:
	if fight_kind == FightScene.Kind.DUEL and enemy != _first_enemy():
		fight_kind = FightScene.Kind.NORMAL


## Die Figur hat das Brett über den Rand verlassen (Flucht). Im Zweikampf endet damit der
## Zweikampfmodus.
func leave_board(figure: FightFigure) -> void:
	figure.fled = true
	figure.hide()
	log_line(I18n.t(TEXT_LOG_FLED) % figure.display_name())
	if fight_kind == FightScene.Kind.DUEL:
		fight_kind = FightScene.Kind.NORMAL


## „Computerkampf“ (FIGHT.LTX 34, KAMPF.md 9.4): „Nur dieser Held“ (63) oder „Die ganze Gruppe“ (64).
## Magiekundige werden gefragt, ob gezaubert werden darf (47); bei der ganzen Gruppe einmal für alle.
## Bot (`auto_play`): „Kampf berechnen“, wo das Menü es erlaubt, sonst Computerkampf der ganzen Gruppe ohne Zauber
func _auto_play() -> void:
	if not _menu.visible or calculating:
		return
	if auto_play_calculate and not %ActionMenu/Margin/Lines/AutoFight.disabled:
		await start_calculation()
		return
	for slot in _hero_slots():
		slot.auto_fight = true
		slot.auto_magic = auto_play_magic
		slot.auto_remedies = auto_play_remedies
	_menu.hide()
	active_slot.bp = bp_left
	if active_slot.bp > 2:
		await ai.take_turn(active_slot)
	_next_phase()


## Der Held am Zug handelt gleich in dieser Phase durch die KI. Eine Taste (Esc) oder ein Rechtsklick
## während des Computerkampfs gibt die Helden in ihrer nächsten Phase an den Spieler zurück.
## „Kampf berechnen“ (65) siehe `start_calculation`.
func _start_auto_fight() -> void:
	var entries := [{"text": NltTexts.text("FIGHT", FIGHT_ONLY_THIS_HERO)},
			{"text": NltTexts.text("FIGHT", FIGHT_WHOLE_GROUP)},
			{"text": NltTexts.text("FIGHT", FIGHT_CALCULATE)}]
	var choice := await _choose(NltTexts.text("FIGHT", FIGHT_AUTO_FIGHT), entries)
	if choice < 0:
		_show_menu()
		return
	if choice == 2:
		# Auch beim Berechnen vorher fragen, was die Helden dürfen (PT43)
		var may := await _ask_permissions(_hero_slots())
		if may.is_empty():
			_show_menu()
			return
		await start_calculation(may.magic, may.remedies)
		return
	var slots: Array[FightHeroSlot] = [active_slot] if choice == 0 else _hero_slots()
	var allowed := await _ask_permissions(slots)
	if allowed.is_empty():
		_show_menu()
		return
	for slot in slots:
		slot.auto_fight = true
		slot.auto_remedies = allowed.remedies
		slot.auto_magic = allowed.magic and slot.hero.is_spellcaster()
	_apply_speed()
	_menu.hide()
	active_slot.bp = bp_left
	if active_slot.bp > 2:
		await ai.take_turn(active_slot)
	_next_phase()


## Die letzte Wahl gilt als Vorschlag für den nächsten Kampf, bis das Spiel endet
static var _last_permissions := {"magic": true, "remedies": true}


## Was dürfen die Helden im Computerkampf? Ein Fenster mit Kippschaltern für Zauber und Heilmittel, nur soweit jemand zaubern kann bzw.
## etwas dabei hat; die KI des Originals fragt nur nach Zaubern, mit dessen Text. {magic, remedies}, leer = abgebrochen
func _ask_permissions(slots: Array[FightHeroSlot]) -> Dictionary:
	var casters := slots.any(func(slot: FightHeroSlot) -> bool: return slot.hero.is_spellcaster())
	var remedies := not Settings.rules.original_ai and slots.any(func(slot: FightHeroSlot) -> bool: return FightTactics.has_remedy(slot.hero))
	if Settings.rules.original_ai or Ui._scripted():
		return {"magic": casters and await _ask(FIGHT_MAGIC_QUESTION),
			"remedies": remedies and await _ask_text(I18n.t(TEXT_REMEDIES_QUESTION))}
	if not casters and not remedies:
		return {"magic": false, "remedies": false}
	var entries: Array = []
	if casters:
		entries.append({"key": "magic", "text": I18n.t("Zaubern"), "on": _last_permissions.magic,
			"tooltip": I18n.t("Zauberkundige setzen ihre Kampfzauber ein.")})
	if remedies:
		entries.append({"key": "remedies", "text": I18n.t("Heilmittel benutzen"), "on": _last_permissions.remedies,
			"tooltip": I18n.t("Schwer verletzte Helden nehmen Heiltränke und Heilkräuter aus ihrem Gepäck.")})
	var popup: PopupToggles = load("res://ui/common/PopupToggles.tscn").instantiate()
	_popup_at_menu(popup)
	_menu.hide()
	var answer := await popup.ask(I18n.t("Eure Helden dürfen:"), entries, I18n.t("Kampf beginnen"))
	popup.queue_free()
	if answer.is_empty():
		return {}
	_last_permissions.merge(answer, true)
	return {"magic": answer.get("magic", false), "remedies": answer.get("remedies", false)}


## „Kampf berechnen“ (KAMPF.md 9.4): kein Formelergebnis, sondern der ganze Kampf läuft mit der
## Helden-KI zu Ende, ohne Darstellung (im Port Zeitraffer unter der Animation FI_CALC) und ohne Unterbrechung.
## Zuschläge siehe `CALCULATE_*`. Zaubern dürfen die Magiekundigen, wenn `magic` (im Port fragt das Menü vorher wie
## beim Computerkampf, PT43; Vermutung: im Original keine Frage). Sonderkämpfe kommen nicht ins Menü, im Zweikampf ist
## der Computerkampf gesperrt.
func start_calculation(magic_allowed := true, remedies_allowed := false) -> void:
	calculating = true
	for slot in _hero_slots():
		slot.auto_fight = true
		slot.auto_magic = magic_allowed and slot.hero.is_spellcaster()
		slot.auto_remedies = remedies_allowed
	_apply_speed()
	_menu.hide()
	_show_calculation()
	Engine.time_scale = CALCULATE_TIME_SCALE
	active_slot.bp = bp_left
	if active_slot.bp > 2:
		await ai.take_turn(active_slot)
	_next_phase()


## Darstellung beim Berechnen wie im Original: FI_CBACK.NVF (Hintergrund mit Rahmen, Datei 0x8A) mittig,
## darüber FI_CALC.ACE im Kreis (im Original um (8, 7) versetzt: beide mittig auf 320 × 200), oben eine Leiste mit
## Portrait, LE- und AE-Balken je Held (im Original 16er-Köpfe in Zellen 28 × 37 ab x = 63, y = 6; der Port zeigt die
## Portraits in voller Größe). Das Brett läuft dahinter im Zeitraffer weiter.
func _show_calculation() -> void:
	_calc_layer = CanvasLayer.new()
	_calc_layer.layer = 50
	add_child(_calc_layer)
	var screen_size := get_viewport_rect().size
	var back := TextureRect.new()
	back.texture = load(CALCULATE_BACKGROUND)
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.size = back.texture.get_size()
	back.position = ((screen_size - back.size) / 2).floor()
	_calc_layer.add_child(back)
	var player := AcePlayer.new()
	player.position = CALCULATE_ANIMATION_OFFSET
	back.add_child(player)
	# Die Bildfolge läuft unter dem Zeitraffer, also langsamer angeben
	player.start("FI_CALC", 0, 12.0 / CALCULATE_TIME_SCALE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", CALCULATE_ROW_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calc_layer.add_child(row)
	_calc_bars.clear()
	for slot in _hero_slots():
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 1)
		var frame := PanelContainer.new()
		var border := StyleBoxFlat.new()
		border.draw_center = false
		border.set_border_width_all(1)
		border.border_color = CALCULATE_FRAME_COLOR
		frame.add_theme_stylebox_override("panel", border)
		# Portraits in Originalgröße 32 × 32, auch wenn große (64) eingestellt sind
		var portrait := TextureRect.new()
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size = CALCULATE_PORTRAIT
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		frame.add_child(portrait)
		cell.add_child(frame)
		var life := LifeBar.new()
		life.colors = load("res://ui/common/life_colors.tres")
		var astral := LifeBar.new()
		astral.fill_color = Color.RED
		for bar: LifeBar in [life, astral]:
			bar.custom_minimum_size = Vector2(5, CALCULATE_PORTRAIT.y + 2)
			cell.add_child(bar)
		row.add_child(cell)
		_calc_bars.append({"slot": slot, "portrait": portrait, "life": life, "astral": astral})
	_update_calculation_bars()
	row.reset_size()
	row.position = Vector2(roundf((screen_size.x - row.size.x) / 2), maxf(2.0, back.position.y - row.size.y - 4.0))
	get_tree().process_frame.connect(_update_calculation_bars)


## Leiste beim Berechnen nachführen: Portrait (verletzt, tot, verwandelt) und LE/AE je Held
func _update_calculation_bars() -> void:
	for entry: Dictionary in _calc_bars:
		var hero: Hero = (entry.slot as FightHeroSlot).hero
		var portrait: TextureRect = entry.portrait
		var texture := hero.current_portrait()
		portrait.texture = texture
		(entry.life as LifeBar).show_value(hero.life, hero.max_life - hero.life_loss)
		(entry.astral as LifeBar).show_value(hero.astral_energy, hero.max_astral)
		(entry.astral as LifeBar).visible = hero.max_astral > 0


## Schlussbild des berechneten Kampfs wie im Original: FI_DEAD1 nach einem Sieg, sonst FI_DEAD2, einmal auf demselben
## Hintergrund, danach eine kurze Pause; Klick oder Taste beendet es
func _show_calculation_end(victory: bool) -> void:
	Engine.time_scale = 1.0
	if _calc_layer == null or Ui.skip_presentations:
		return
	var back: Control = _calc_layer.get_child(0)
	for child in back.get_children():
		child.queue_free()
	_calc_end = AcePlayer.new()
	back.add_child(_calc_end)
	if _calc_end.load_only("FI_DEAD1" if victory else "FI_DEAD2"):
		_calc_end.position = ((back.size - _calc_end.size) / 2).round()
		await _calc_end.play_loaded()
		if is_instance_valid(_calc_end) and not _calc_end_skipped and is_inside_tree():
			await get_tree().create_timer(CALCULATE_END_SECONDS).timeout
	_calc_end = null


func _end_calculation() -> void:
	if not calculating:
		return
	calculating = false
	Engine.time_scale = 1.0
	if get_tree().process_frame.is_connected(_update_calculation_bars):
		get_tree().process_frame.disconnect(_update_calculation_bars)
	_calc_bars.clear()
	if _calc_layer != null:
		_calc_layer.queue_free()
		_calc_layer = null


## Computerkampf und Berechnen abbrechen: jede Taste und jeder Mausklick (im Original eine
## Taste). Das Berechnen endet sofort (Bild weg, kein Zeitraffer, keine Zuschläge
## mehr); die Helden kommen in ihrer nächsten Phase zurück in die Hand des Spielers.
func _unhandled_input(event: InputEvent) -> void:
	if _calc_end != null:
		if event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton):
			_calc_end_skipped = true
			_calc_end.stop()
		return
	if not calculating and not _hero_slots().any(func(slot: FightHeroSlot) -> bool: return slot.auto_fight):
		return
	var key := event is InputEventKey and event.is_pressed() and not event.is_echo()
	var click := event is InputEventMouseButton and event.is_pressed() \
		and (event as InputEventMouseButton).button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
			MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]
	# Offene Fenster (Fragen, Meldungen, Konsole, Charakterbildschirm) bekommen ihre Tasten selbst
	if not key and not click or InputManager.context() in [InputManager.Context.POPUP, InputManager.Context.CONSOLE,
			InputManager.Context.CHARACTER_SCREEN]:
		return
	get_viewport().set_input_as_handled()
	_stop_auto = true
	_end_calculation()


## Feld rechts oben: Name, Bild und LE-/AE-Balken der Figur, die gerade handelt (Held: Portrait,
## Gegner: MONPICS). Treffer auf andere Figuren ändern die Anzeige nicht.
func _show_actor(figure: FightFigure) -> void:
	_actor = figure
	_fill_figure(figure, %ActorName, %Portrait, %LifeBar, %AstralBar)


## Feld links vor dem Menü: das Ziel (Figur unter der Maus beim Zielen, der Verteidiger beim Angriff); null nimmt es weg
func _show_target_figure(figure: FightFigure) -> void:
	_target_figure = figure if figure != _actor else null
	%TargetPanel.visible = _target_figure != null
	if _target_figure != null:
		_fill_figure(_target_figure, %TargetName, %TargetPortrait, %TargetLifeBar, %TargetAstralBar)


## Name, Bild und LE-/AE-Balken einer Figur in ein Feld schreiben
func _fill_figure(figure: FightFigure, label: Label, portrait: TextureRect, life: Control, astral: Control) -> void:
	if figure is FightHeroSlot:
		var hero := (figure as FightHeroSlot).hero
		label.text = hero.character_name
		# Großes Portrait (Option, 64 × 64), sonst das Originalbild
		_set_portrait(portrait, hero.current_portrait(), [life, astral])
		life.call("show_value", hero.life, hero.max_life - hero.life_loss)
		astral.call("show_value", hero.astral_energy, hero.max_astral)
		astral.visible = hero.max_astral > 0
	elif figure is FightEnemy:
		var enemy := figure as FightEnemy
		label.text = enemy.display_name()
		_set_portrait(portrait, enemy.enemy.portrait, [life, astral])
		life.call("show_value", enemy.life, enemy.max_life)
		astral.call("show_value", enemy.astral_energy, enemy.max_astral)
		# Wer überhaupt keine AE hat, bekommt keinen AE-Balken; ein Zauberer mit 0 AE einen leeren
		astral.visible = enemy.max_astral > 0


## Portrait in Originalgröße (Gegner 32 × 32, Helden 32 × 32 bzw. groß 64 × 64); die
## Balken daneben sind so hoch wie das Bild samt Rahmen
func _set_portrait(portrait: TextureRect, texture: Texture2D, bars: Array) -> void:
	portrait.texture = texture
	var side := texture.get_size() if texture != null else Vector2(32, 32)
	portrait.custom_minimum_size = side
	portrait.size = side
	for bar: Control in bars:
		bar.custom_minimum_size.y = side.y + 2


## Menü zeigen. Rote Hinweisfelder („hier müsstest du stehen“) bleiben stehen, bis eine Handlung
## gewählt wird. Wie im Original gibt es das Menü nur mit mindestens 1 BP: Bei 0 BP endet der Zug von selbst, auch
## „Sichern“ geht dann nicht mehr (F100, Testspieler 23.12.2026).
func _show_menu() -> void:
	if bp_left <= 0:
		mode = Mode.BUSY
		_menu.hide()
		end_turn.call_deferred()
		return
	mode = Mode.MENU
	_show_target_figure(null)
	%Title.format_args = [bp_left]
	# Exposami-Runde (A98): nur Fernkampf und Zauber
	var ambush := round_number == AMBUSH_ROUND
	_move_option.disabled = bp_left <= 0 or ambush
	# Besänftigte Helden greifen nicht an (Monster-Bannbaladin)
	_attack_option.disabled = bp_left < ATTACK_BP or _enemies_on_board().is_empty() \
			or active_slot.has_status(&"pacified") or ambush and active_slot.ranged_weapon() == null
	%ActionMenu/Margin/Lines/Items.disabled = ambush
	# Zaubern nur für Magiekundige (Klasse > 6, KAMPF.md 8.4) mit einem sprechbaren Spruch
	%CastSpell.disabled = bp_left < magic.cast_bp() or magic.castable(active_slot).is_empty()
	# Computerkampf: nicht im Zweikampf (KAMPF.md 9.4)
	# Computerkampf: gesperrt im Zweikampf und in den Sonderkämpfen (≥ 0x493)
	%ActionMenu/Margin/Lines/AutoFight.disabled = fight_kind == FightScene.Kind.DUEL \
			or battlefield.special != FightScene.Special.NONE or ambush
	%ActionMenu/Margin/Lines/AutoFight.tooltip_text = I18n.t(TEXT_TOOLTIP_AUTO_FIGHT)
	var guard_text := I18n.t(TEXT_TOOLTIP_GUARD_DSA2 if Settings.rules.guard_without_effect else TEXT_TOOLTIP_GUARD)
	%ActionMenu/Margin/Lines/Guard.tooltip_text = guard_text % GameState.rules.combat.guard_parry_bonus()
	# „Alte Optionen“ erst, wenn der Held angegriffen oder gezaubert hat; der Tooltip sagt, was
	# wiederholt wird
	var repeat: PopupOption = %ActionMenu/Margin/Lines/OldOptions
	repeat.tooltip_text = _repeat_text(active_slot)
	repeat.disabled = repeat.tooltip_text.is_empty() or ambush
	_fit_menu()
	_menu.show()
	if auto_play:
		_auto_play.call_deferred()


## Menüfenster mindestens so groß wie im Original, breiter bzw. höher, wenn die Texte es brauchen (G17.7: längere
## Übersetzungen; der Rahmen ist ein 9-Patch und wächst mit)
func _fit_menu() -> void:
	var needed := (%ActionMenu/Margin as Control).get_combined_minimum_size()
	%MenuSlot.custom_minimum_size = Vector2(maxf(_menu_size.x, needed.x), maxf(_menu_size.y, needed.y))


## Was „Alte Optionen“ wiederholen würde; leer, wenn der Held noch nicht angegriffen oder
## gezaubert hat
func _repeat_text(slot: FightHeroSlot) -> String:
	var target := slot.last_target.display_name() if slot.last_target != null else ""
	match slot.last_action:
		FightHeroSlot.Action.MELEE:
			return I18n.t(TEXT_TOOLTIP_REPEAT_MELEE) % target
		FightHeroSlot.Action.RANGED:
			return I18n.t(TEXT_TOOLTIP_REPEAT_RANGED) % target
		FightHeroSlot.Action.SPELL:
			if target.is_empty():
				return I18n.t(TEXT_TOOLTIP_REPEAT_SPELL_NO_TARGET) % SkillListPage.display_name(slot.last_spell.spell_name, false)
			return I18n.t(TEXT_TOOLTIP_REPEAT_SPELL) % [SkillListPage.display_name(slot.last_spell.spell_name, false), target]
	return ""


## Nach jeder Handlung: Kampfende prüfen, sonst zurück ins Menü. Nahkampf, Fernkampf und Zauber
## beenden die Phase (`ends_phase`, KAMPF.md 2), Bewegen nicht; ebenso endet sie, wenn der Held
## nicht mehr handeln kann.
func _after_action(ends_phase := false) -> void:
	if _check_end():
		return
	if ends_phase or not active_slot.is_capable():
		end_turn()
	else:
		_show_menu()


## Kampfende (KAMPF.md 16.2): Sieg, wenn kein Gegner mehr steht; sonst, wenn kein Held mehr handeln
## kann, Flucht (mindestens einer ist geflohen) oder Niederlage. Liefert true, wenn der Kampf endet.
func _check_end() -> bool:
	if mode == Mode.FINISHED:
		return true
	if endless:
		return false
	if brawl != null and brawl.foes_give_up(battlefield.get_node("%Enemies").get_children()):
		end_reason = "Rauferei: genug Gegner haben genug"  # NO_TRANSLATE
		_finish(Result.VICTORY)
		return true
	# Kampfart 6: Bannbaladin auf ein Skelett hat den Kampf beendet (ebenso eine im Netz freigelassene Sumpfrantze)
	if skeleton_peace:
		end_reason = "Kampfart 6: Bannbaladin auf ein Skelett bzw. freigelassene Sumpfrantze"  # NO_TRANSLATE
		_finish(Result.VICTORY)
		return true
	# Kampfart 2: fällt ein Gegner, fliehen die übrigen
	if fight_kind == FightScene.Kind.ONE_FALLS_ALL_FLEE and not _all_flee:
		var enemies := battlefield.get_node("%Enemies").get_children()
		var fallen := false
		for node in enemies:
			var enemy := node as FightEnemy
			fallen = fallen or (enemy != null and enemy.visible and not enemy.is_alive())
		if fallen:
			_all_flee = true
			for node in enemies:
				var enemy := node as FightEnemy
				if enemy != null and enemy.is_alive():
					enemy.add_status(&"fleeing")
	# Zweikampf: fällt der Gegner, ist der Kampf vorbei
	if fight_kind == FightScene.Kind.DUEL and _first_enemy() != null and not _first_enemy().is_alive():
		end_reason = "Zweikampf: der Gegner ist gefallen"  # NO_TRANSLATE
		_finish(Result.VICTORY)
		return true
	var standing := _enemies_on_board()
	if standing.all(func(enemy: FightEnemy) -> bool:
			return enemy.has_status(&"bewitched") or enemy.has_status(&"ally") or enemy.has_status(&"chained")):
		var names := ", ".join(standing.map(func(enemy: FightEnemy) -> String: return enemy.display_name()))
		end_reason = "kein feindlicher Gegner mehr auf dem Brett"  # NO_TRANSLATE
		if not standing.is_empty():
			end_reason = "alle Gegner auf dem Brett sind verhext oder kämpfen für die Helden: %s" % names  # NO_TRANSLATE
		_finish(Result.VICTORY)
		return true
	var slots := _hero_slots()
	# Schlafende Helden (Lagergefecht) sind noch im Kampf: Sie wachen in ihrer Phase auf (KAMPF.md 2). Ohne Wache
	# schlafen alle – vorher endete das Lagergefecht dann sofort als Niederlage (gefunden vom Bot, G18.12)
	if slots.any(func(slot: FightHeroSlot) -> bool:
			return slot.is_capable() or (slot.has_status(&"asleep") and slot.is_alive() and not slot.hero.unconscious
				and not slot.fled)):
		return false
	end_reason = "kein Held kann mehr handeln"  # NO_TRANSLATE
	_finish(Result.FLED if slots.any(func(slot: FightHeroSlot) -> bool: return slot.fled) else Result.DEFEAT)
	return true


## Debug-Konsole (`win`): den laufenden Kampf sofort gewinnen; stehende Gegner gelten als besiegt, Beute, Geld und AP
## wie bei jedem Sieg. false, wenn der Kampf schon vorbei ist
func debug_win() -> bool:
	if mode == Mode.FINISHED:
		return false
	end_reason = "Debug: win"
	_finish(Result.VICTORY)
	return true


func _finish(result: Result) -> void:
	mode = Mode.FINISHED
	driven_off = result == Result.VICTORY and _all_driven_off()
	outcome = _outcome()
	if calculating:
		await _show_calculation_end(result == Result.VICTORY)
	_end_calculation()
	# wie im Original: die Kampfart gilt nur für einen Kampf
	if GameState.world.flag(FIGHT_MODE_FLAG) != 0:
		GameState.world.set_flag(FIGHT_MODE_FLAG, 0)
	_menu.hide()
	_clear_path()
	await _notices_closed()
	escaped.clear()
	if result == Result.VICTORY:
		_return_thrown_items()
	elif battlefield != null and brawl == null:
		# Niederlage und Flucht: wer noch auf dem Brett liegt oder schläft, stirbt (KAMPF.md 16.2)
		_abandon_heroes()
	# Kampfende: nach jedem Kampf Schlachtfeldfieber mit 4 % für den am stärksten verwundeten Helden
	if battlefield != null:
		var fought: Array[Hero] = []
		for slot in _hero_slots():
			fought.append(slot.hero)
		GameState.rules.conditions.after_fight(fought)
		# A86 modern (Forum E-01): ein aktivierter Kraftgürtel hält genau einen Kampf
		for hero in fought:
			if hero != null:
				hero.end_power_belt()
		if brawl == null:
			GameState.rules.combat.note_killed(_killed_enemies(result))
	_show_target_figure(null)
	log_line(I18n.t(TEXT_RESULTS[result]))
	_show_notice(I18n.t(TEXT_RESULTS[result]))
	FightLog.end(self, String(Result.find_key(result)), end_reason if not end_reason.is_empty() else "anderer Grund")
	# Packesel (A127): vor der Beute, damit eine herrenlose Last gleich mit verteilt wird
	var donkey_goods: Array[ItemStack] = []
	if battlefield != null:
		donkey_goods = await FightDonkey.finish(self, result)
	if not donkey_goods.is_empty() and not Ui._scripted():
		await _hand_out(donkey_goods, result)
	# Der Feuerdämon regelt Beute und AP selbst (Ereignis SU-8); der Drache verteilt sie wie jeder Kampf
	if result == Result.VICTORY and brawl == null and battlefield != null and battlefield.special != FightScene.Special.FIRE_DEMON:
		await _victory_rewards()
	if result != Result.DEFEAT and not calculating and not terrain.soaked.is_empty():
		await ColdBath.run(terrain.soaked)
	# Endkampf verloren oder geflohen: der erste NPC verlässt die Gruppe, `dragon_lost`
	if dragon != null:
		dragon.finish()
		# A46 (Forum B-46): Im Original befreit nur die Gnade den versteinerten NPC; modern jeder Sieg
		if result == Result.VICTORY and not Settings.rules.dragon_kill_keeps_petrified:
			dragon.release_companion()
		if result != Result.VICTORY:
			GameState.world.dragon_lost = true
			GameState.leave_npc()
	final_result = result
	finished.emit(result)


## Niederlage oder Flucht: Wer noch auf dem Brett ist, verliert seine ganze LE; die Geflohenen stehen in `escaped`. Was danach
## mit der Gruppe geschieht, regelt `FightAftermath`
func _abandon_heroes() -> void:
	var messages: Array[String] = []
	for slot in _hero_slots():
		if slot.hero.dead:
			continue
		if slot.fled:
			escaped.append(slot.hero)
		else:
			GameState.rules.conditions.damage(slot.hero, maxi(slot.hero.life, 1), messages)


func _outcome() -> Dictionary:
	if battlefield == null:
		return {}
	var out := {"powder_left": terrain.powder_fields().size(), "powder_burst": terrain.explosions(), "ally_fallen": 0, "ally_provoked": 0}
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy == null or not enemy.has_status(&"comrade") or FightDonkey.is_donkey(enemy):
			continue
		if not enemy.is_alive():
			out.ally_fallen += 1
		elif enemy.has_status(&"provoked"):
			out.ally_provoked += 1
	return out


## Kein Gegner ist gefallen, alle sind geflohen (eigene Beschwörungen und Verbündete zählen nicht)
func _all_driven_off() -> bool:
	if battlefield == null:
		return false
	var foes := battlefield.get_node("%Enemies").get_children().filter(func(enemy: FightEnemy) -> bool:
		return not enemy.has_status(&"ally") and not enemy.has_status(&"comrade") and not enemy.has_status(&"summoned") and (enemy.visible or enemy.fled or not enemy.is_alive()))
	return not foes.is_empty() and foes.all(func(enemy: FightEnemy) -> bool: return enemy.fled)


## Getötete Gegner: im Sieg alle, die nicht geflohen sind (wie `_victory_rewards`), sonst die ohne LE
func _killed_enemies(result: Result) -> Array[FightEnemy]:
	var killed: Array[FightEnemy] = []
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy == null or enemy.fled or enemy.has_status(&"comrade") or (not enemy.visible and enemy.appear_round > 0):
			continue
		if result == Result.VICTORY or not enemy.is_alive():
			killed.append(enemy)
	return killed


## Sieg (KAMPF.md 16.2): Gegner, die noch stehen, gelten als besiegt (nicht die Nachzügler, die
## noch nicht erschienen sind, und nicht die geflohenen); Beute und Geld, dann die AP.
func _victory_rewards() -> void:
	var defeated: Array[FightEnemy] = []
	var escaped: Array[FightEnemy] = []
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy == null or enemy.has_status(&"comrade") or (not enemy.visible and enemy.appear_round > 0 and not enemy.fled):
			continue   # Verbündete des Ereignisses (`allies`) sind keine besiegten Gegner
		if enemy.is_sated():
			continue   # der satte Nachtalp hat bekommen, was er wollte
		if enemy.fled:
			# A96: entkommene Gegner (nicht die eigenen Beschwörungen) zählen anteilig
			if not enemy.has_status(&"ally") and not enemy.has_status(&"summoned"):
				escaped.append(enemy)
		elif not enemy.has_status(&"summoned"):   # A114: aufgebrachte eigene Beschwörungen bringen keine AP
			defeated.append(enemy)
	var heroes: Array[Hero] = []
	for slot in _hero_slots():
		if slot.is_alive() and not slot.fled:
			heroes.append(slot.hero)
	await _take_loot(loot.left_over(), battlefield.money + extra_money, heroes)
	last_rewards = await split_ap(defeated, heroes, battlefield.fight_id, escaped)


## Beutemenü (FIGHT 14): Stück für Stück oder alles, 15 Einträge je Seite; „Einige nehmen / verteilen“ öffnet das
## Inventar mit den Beuteplätzen (PT58). Was nicht passt (Platz, Höchstlast), wird aufgezählt, mit dem Angebot, im Inventar
## zu verteilen. Danach das Geld in die Kasse (FIGHT 15, Tagebuch 85). Gleiche Gegenstände stehen zusammen in einer Zeile.
## Was liegen bleibt, verfällt wie im Original; Questrelevantes bleibt am Kampfort (`LeftItems`).
func _take_loot(items: Array[int], money: int, heroes: Array[Hero]) -> void:
	var stacks: Array[ItemStack] = []
	for index in items:
		var item := Database.item(index)
		if item == null:
			continue
		var found := stacks.filter(func(stack: ItemStack) -> bool: return stack.item == item)
		if found.is_empty():
			stacks.append(ItemStack.of(item, 1))
		else:
			(found[0] as ItemStack).count += 1
	# Der Bot (G18.12) verteilt nicht im Inventar
	var can_distribute := not Ui._scripted()
	var page := 0
	while not stacks.is_empty() and not heroes.is_empty():
		var shown := stacks.slice(page * LOOT_PAGE, (page + 1) * LOOT_PAGE)
		var entries: Array = shown.map(func(stack: ItemStack) -> Dictionary:
			return {"text": "%d x %s" % [stack.count, stack.item.item_name] if stack.count > 1 else stack.item.item_name})
		entries.append({"text": I18n.t(TEXT_TAKE_ALL)})
		if can_distribute:
			entries.append({"text": I18n.t(TEXT_DISTRIBUTE)})
		var more := stacks.size() > LOOT_PAGE
		if more:
			entries.append({"text": I18n.t("Weitere ...")})
		var choice := await _choose(NltTexts.text("FIGHT", TEXT_LOOT_QUESTION), entries)
		if choice < 0:
			break
		if more and choice == entries.size() - 1:
			page = (page + 1) % ceili(stacks.size() / float(LOOT_PAGE))
			continue
		if can_distribute and choice == shown.size() + 1:
			stacks = await _distribute_loot(stacks, heroes)
			break
		# getypt aufbauen: `[shown[choice]]` wäre ein ungetyptes Array, die Zuweisung schlüge fehl (das einzelne Stück
		# käme nie an, das Menü käme immer wieder)
		var picked: Array[ItemStack] = []
		if choice == shown.size():
			picked.assign(stacks)
		else:
			picked.append(shown[choice])
		var rest: Array[ItemStack] = []
		for stack in picked:
			stack.count = GameState.rules.combat.give_loot(heroes, stack.item, stack.count)
			if stack.count > 0:
				rest.append(stack)
			else:
				stacks.erase(stack)
		if not rest.is_empty():
			if can_distribute and await Ui.confirm(I18n.t(TEXT_LOOT_NO_ROOM) % LootPanel.describe(rest)):
				stacks = await _distribute_loot(stacks, heroes)
				break
			if choice == shown.size() or not can_distribute:
				break   # „Alles nehmen“: der Rest bleibt (wie im Original)
		page = mini(page, maxi(ceili(stacks.size() / float(LOOT_PAGE)) - 1, 0))
	for rest in stacks:
		if LeftItems.is_quest_item(rest.item):
			LeftItems.leave(rest.item, rest.count)
	if money > 0:
		GameState.rules.trade.receive(GameState.active(), money)
		var text := money_words(money)
		_notice(NltTexts.format(NltTexts.text("FIGHT", TEXT_LOOT_MONEY), [text]), 2.0)
		GameState.world.add_diary(NltTexts.format(NltTexts.text("FIGHT", TEXT_DIARY_MONEY), [text]))
		await notice_read(2.0)


## Inventar mit den Beuteplätzen (PT58); liefert, was beim Schließen übrig blieb (der Spieler hat zugestimmt, es
## zurückzulassen)
func _distribute_loot(stacks: Array[ItemStack], heroes: Array[Hero]) -> Array[ItemStack]:
	_open_inventory()
	_inventory.open_for_loot(heroes[0], stacks, heroes)
	await _inventory.closed
	return _inventory.loot_left()


## Die Last eines toten Packesels: Einträge wie sie sind (Anwendungen, Zustand) im Inventar verteilen
func _hand_out(entries: Array[ItemStack], result: Result) -> void:
	var heroes: Array[Hero] = []
	for slot in _hero_slots():
		# auch wer geflohen ist; nach einer Flucht aber nicht, wer zurückblieb
		if slot.is_alive() and (slot.fled or result == Result.VICTORY):
			heroes.append(slot.hero)
	if heroes.is_empty():
		return
	_open_inventory()
	_inventory.open_for_entries(heroes[0], entries, heroes)
	await _inventory.closed


## Geld in Worten („3 Dukaten, 5 Silbertaler und 2 Heller“; Vermutung zur Schreibweise des Originals)
static func money_words(heller: int) -> String:
	var parts: PackedStringArray = []
	@warning_ignore("integer_division")
	var ducats := heller / 100
	@warning_ignore("integer_division")
	var silver := heller % 100 / 10
	if ducats > 0:
		parts.append((I18n.t("%d Dukaten") if ducats != 1 else I18n.t("%d Dukat")) % ducats)
	if silver > 0:
		parts.append(I18n.t("%d Silbertaler") % silver)
	if heller % 10 > 0:
		parts.append(I18n.t("%d Heller") % (heller % 10))
	if parts.size() > 1:
		return ", ".join(parts.slice(0, -1)) + I18n.t(" und ") + parts[-1]
	return "".join(parts)


## AP für einen Sieg (KAMPF.md 16.3; Regel `CombatRules.experience`, G18.6): die Regel rechnet
## und verteilt, der Bildschirm meldet den Anteil und schreibt das Tagebuch (FIGHT 84 bei neuen Arten, nicht in den
## Kämpfen 32 und 131; im Endkampf immer FIGHT 104). Liefert {"total", "share", "new_kinds"}.
func split_ap(defeated: Array[FightEnemy], heroes: Array[Hero], fight_id: int,
		escaped: Array[FightEnemy] = []) -> Dictionary:
	var world := GameState.world
	var result := GameState.rules.combat.experience(defeated, heroes, fight_id, escaped)
	var share: int = result.share
	if share > 0 and is_inside_tree():
		_notice(NltTexts.format(NltTexts.text("FIGHT", TEXT_AP_SHARE), [share, "" if share == 1 else "e"]).replace("^", " "), 2.0)
		await notice_read(2.0)
	var new_names: PackedStringArray = result.new_names
	# Endkampf 0x493: immer der eigene Eintrag FIGHT 104 („Was für ein Urviech dieser Drache! …“)
	if fight_id == DRAGON_FIGHT:
		world.add_diary(NltTexts.plain(NltTexts.text("FIGHT", TEXT_DIARY_DRAGON)))
	elif not new_names.is_empty() and fight_id not in FIGHTS_WITHOUT_DIARY:
		world.add_diary(NltTexts.format(NltTexts.text("FIGHT", TEXT_DIARY_FIGHT), [", ".join(new_names)]))
	return {"total": result.total, "share": share, "new_kinds": result.new_kinds}


## Geworfene Waffen zurück an ihre Werfer: in die rechte Hand, sonst in den ersten freien
## Rucksackplatz (KAMPF.md 16.2, Sieg Schritt 2)
func _return_thrown_items() -> void:
	for entry in thrown_items:
		if entry[0] == null:
			continue   # weggeworfen: bleibt liegen
		var hero: Hero = entry[0].hero
		var item: Item = entry[1]
		if hero.item_at(FightHeroSlot.RIGHT_HAND) == null:
			hero.set_slot(FightHeroSlot.RIGHT_HAND, item)
		else:
			hero.add_to_backpack(item)
	thrown_items.clear()
	loot.refresh()


## Meldungen bleiben stehen, bis der Spieler sie anklickt (Nutzerwunsch 22.12.2026). Kämpft der Computer oder spielt ein
## Prüflauf, verschwinden sie von selbst.
var notices_wait := not Settings.test_run
signal notice_closed
## Meldungen, die noch auf ihren Platz im Fenster warten
var _waiting_notices: Array[String] = []
## Liegt gerade eine Meldung offen, die ein Klick schließt?
var _notice_open := false


func _notices_stay() -> bool:
	return notices_wait and not auto_play and not calculating and not _computer_fight() and not Ui._scripted()


## Hinweis des Originals (FIGHT.LTX, SPELLS.LTX) über dem Kampfbild zeigen, bis man ihn anklickt; mehrere kommen
## nacheinander. Läuft er von selbst ab (`_notices_stay`), verlängert `duration` die Dauer (Vielfaches von `notice_ms`)
func _notice(text: String, duration := 1.0) -> void:
	log_line(text)
	if _notices_stay():
		if _notice_open:
			_waiting_notices.append(text)
			return
		_show_notice(text)
		_notice_open = true
		return
	_show_notice(text)
	_notice_tween = create_tween()
	_notice_tween.tween_interval(notice_ms * duration * Settings.fight_message_factor(_computer_fight()) / 1000.0)
	_notice_tween.tween_property(%Notice, "modulate:a", 0.0, 0.3)
	_notice_tween.tween_callback(%Notice.hide)


## Warten, bis die Meldungen gelesen sind; laufen sie von selbst ab, `times` · `notice_ms`
func notice_read(times := 1.0) -> void:
	if _notice_open:
		await _notices_closed()
	else:
		await _hold(int(notice_ms * times))


func _notices_closed() -> void:
	while _notice_open and is_inside_tree():
		await notice_closed


## Klick auf die Meldung: die nächste zeigen oder das Fenster schließen
func _close_notice() -> void:
	if not _notice_open:
		return
	if not _waiting_notices.is_empty():
		_show_notice(_waiting_notices.pop_front())
		return
	_notice_open = false
	%Notice.hide()
	notice_closed.emit()


## Alle Meldungen schließen (der Spieler hat schon die nächste Handlung gewählt)
func _close_notices() -> void:
	_waiting_notices.clear()
	_close_notice()


## Meldung im Popup-Fenster mittig über dem Kampfbild, bleibt stehen (Kampfende); `_notice` blendet sie wieder aus
func _show_notice(text: String) -> void:
	if _notice_tween != null:
		_notice_tween.kill()
		_notice_tween = null
	_fit_window_text(%Notice, NltTexts.plain(text))
	%Notice.modulate.a = 1.0
	%Notice.show()


## Untertitel (Drache) im Popup-Fenster unten über dem Kampfbild; leer nimmt ihn weg
func show_subtitle(text: String) -> void:
	_fit_window_text(%Subtitle, text)
	%Subtitle.visible = not text.is_empty()


## Text ins Fenster; lange Texte brechen bei `notice_max_width` um, kurze machen das Fenster schmal
func _fit_window_text(window: Control, text: String) -> void:
	var label: Label = window.get_node("Text")
	label.text = text
	var font := label.get_theme_font("font")
	var width := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x
	label.custom_minimum_size.x = minf(ceilf(width) + 1.0, notice_max_width)
	window.reset_size()


## „Bewegen“: Menü ausblenden, Weg zum Feld unter der Maus zeigen. Linksklick läuft, Rechtsklick
## bricht ab.
func _start_move() -> void:
	# Gefesselt (Bann und Fessel): Mutprobe, sonst bleibt der Held stehen (FIGHT 7)
	if active_slot.has_status(&"banned") and not magic.break_bonds(active_slot):
		_notice(NltTexts.text("FIGHT", FIGHT_BOUND) % active_slot.hero.character_name)
		_show_menu()
		return
	mode = Mode.MOVE
	_menu.hide()
	_clear_path()
	var occupied: Array[Vector2i] = []
	for figure in battlefield.figures_on_board():
		if figure != active_slot:
			occupied.append_array(figure.occupied_fields())
	_pathfinder = FightPathfinder.new(battlefield.walkable_fields(), occupied, active_slot.cell)
	var wet := terrain.wet_fields(active_slot)
	_dry_pathfinder = null
	if not wet.is_empty():
		_dry_pathfinder = FightPathfinder.new(battlefield.walkable_fields(), occupied + wet, active_slot.cell)
	_show_path(_field_under_mouse())


## „Angriff“ wie im Original: Das Feld unter der Maus ist blau. Klick auf einen angrenzenden
## Gegner greift an; auf einen entfernten Gegner markiert rot die Felder, von denen aus er
## angreifbar wäre, und kehrt ins Menü zurück; auf ein Feld ohne Gegner kehrt ins Menü zurück.
func _start_attack() -> void:
	var weapon := active_slot.ranged_weapon()
	if weapon != null and not active_slot.has_ammo():
		var reload := await _offer_reload(active_slot)
		if reload == Reload.NONE:
			var text := FIGHT_NO_BOLTS if weapon.item_index in FightHeroSlot.CROSSBOWS else FIGHT_NO_ARROWS
			_notice(NltTexts.text("FIGHT", text) % active_slot.hero.character_name)
		if reload != Reload.DONE or bp_left < ATTACK_BP:
			_show_menu()
			return
	active_slot.apply_attack_style()
	mode = Mode.TARGET
	_menu.hide()
	_clear_path()
	_show_target(_field_under_mouse())


## Das Feld, auf das der Klick auf `field` zielt: bei einer Figur auf 2 × 2 Feldern ihr nächstes, sonst `field`
func _aimed_field(field: Vector2i) -> Vector2i:
	if mode == Mode.SPELL_TARGET and not magic.area_of(_spell, field).is_empty():
		return field   # Flächenzauber: das Feld selbst
	var figure := _figure_at(field)
	return figure.nearest_field(active_slot.cell) if figure != null and figure.is_wide() and figure.is_alive() else field


func _show_target(field: Vector2i) -> void:
	if mode == Mode.PICK_UP:
		loot.hover(field)
	field = _aimed_field(field)
	if field == _path_target:
		return
	_clear_path()
	_path_target = field
	var on_board := field in battlefield.board_fields()
	_show_target_figure(_figure_at(field) if on_board else null)
	var layer: TileMapLayer = battlefield.get_node("%Path")
	# Transversalis: Ziel ist jedes freie Feld, auch eines hinter dem Rand
	if mode == Mode.SPELL_TARGET and not magic.confirm_text(active_slot, _spell, field).is_empty():
		var possible := magic.check_target(active_slot, _spell, _figure_at(field), field) == 0
		if on_board or possible:
			layer.set_cell(FightScene.to_cell(field), 0, _path_tile if possible else _out_of_reach_tile)
		return
	if not on_board:
		return
	# Flächenzauber: alle Felder, die er trifft, statt der Linie
	var area := magic.area_of(_spell, field) if mode == Mode.SPELL_TARGET else ([] as Array[Vector2i])
	if not area.is_empty():
		for part in area:
			if part in battlefield.board_fields():
				layer.set_cell(FightScene.to_cell(part), 0, _path_tile)
		return
	if not _aims_from_afar():
		layer.set_cell(FightScene.to_cell(field), 0, _path_tile)
		return
	# Fernkampf und Fernzauber: Linie vom Helden zum Ziel wie beim Bewegen; ab einem Feld, das die
	# Sicht versperrt, grau
	var blocked := battlefield.sight_blockers()
	blocked.erase(active_slot.cell)
	var clear := true
	var line := FightScene.line_fields(active_slot.cell, field)
	for i in range(1, line.size()):
		layer.set_cell(FightScene.to_cell(line[i]), 0, _path_tile if clear else _out_of_reach_tile)
		if blocked.has(line[i]):
			clear = false


## Zielt der Held gerade mit einer Fernwaffe oder einem Fernzauber?
func _aims_from_afar() -> bool:
	if mode == Mode.SPELL_TARGET:
		return _spell != null and _spell.ranged
	if mode == Mode.ITEM_TARGET:
		return true
	return mode == Mode.TARGET and active_slot.ranged_weapon() != null


func _click_target(field: Vector2i) -> void:
	_clear_path()
	field = _aimed_field(field)
	var enemy := _enemy_at(field)
	if enemy == null:
		_show_menu()
		return
	_check_duel_target(enemy)
	var weapon := active_slot.ranged_weapon()
	if weapon != null:
		var delta := (field - active_slot.cell).abs()
		if delta.x + delta.y < 2 or delta == Vector2i.ONE:
			var word := FIGHT_SHOT_WORD if weapon.weapon_category == 4 else FIGHT_THROW_WORD
			_notice(NltTexts.text("FIGHT", FIGHT_TOO_CLOSE) % NltTexts.text("FIGHT", word))
		elif not battlefield.line_of_sight(active_slot.cell, field):
			_notice(NltTexts.text("FIGHT", FIGHT_BLOCKED))
		else:
			_remember(FightHeroSlot.Action.RANGED, enemy)
			bp_left -= ATTACK_BP
			await ranged_attack(active_slot, enemy, field)
			_after_action(true)
			return
	elif (field - active_slot.cell) in FightFigure.STEPS:
		_remember(FightHeroSlot.Action.MELEE, enemy)
		bp_left -= ATTACK_BP
		await melee(active_slot, enemy, field)
		_after_action(true)
		return
	else:
		_mark_attack_positions(enemy)
	_after_action()


## „Zaubern“: erst das Zauberfeld, dann der Spruch (Name, Reichweite, ZfW, Kosten), dann das Ziel. Alle Felder und Sprüche
## des Helden stehen da; was er jetzt nicht sprechen kann, ist gesperrt, der Tooltip nennt den Grund (PT30, Playtest
## 20.12.2026). Sprüche ohne Ziel wirken sofort.
func _start_spell() -> void:
	_clear_path()
	var spells := magic.menu_spells(active_slot)
	var schools: Array[String] = []
	for spell in spells:
		if not spell.school in schools:
			schools.append(spell.school)
	var title := NltTexts.text("FIGHT", 22).split("~")[0]
	while true:
		var school := await _choose(title, schools.map(func(school_name: String) -> Dictionary:
			var reasons: Array = spells.filter(func(spell: Spell) -> bool: return spell.school == school_name) \
				.map(func(spell: Spell) -> int: return magic.block_reason(active_slot, spell))
			var open := CombatMagic.Block.OK in reasons
			return {"text": SkillListPage.school_title(school_name), "disabled": not open,
					"tooltip": "" if open else _school_block_text(reasons)}))
		if school < 0:
			_show_menu()
			return
		var in_school := spells.filter(func(spell: Spell) -> bool: return spell.school == schools[school])
		var entries: Array = []
		for spell: Spell in in_school:
			var reason := magic.block_reason(active_slot, spell)
			var tooltip := _spell_tooltip(active_slot, spell)
			if reason != CombatMagic.Block.OK:
				tooltip = _spell_block_text(spell, reason) + ("\n" + tooltip if not tooltip.is_empty() else "")
			entries.append({"text": SkillListPage.display_name(spell.spell_name, false),
					"columns": [_spell_range(spell), str(active_slot.spell_value(spell)), magic.cost_text(spell)],
					"disabled": reason != CombatMagic.Block.OK, "tooltip": tooltip})
		var header := PackedStringArray()
		for column in SPELL_HEADER:
			header.append(I18n.t(column))
		var index := await _choose(SkillListPage.school_title(schools[school]), entries, header)
		if index >= 0:
			_spell = in_school[index]
			break
	if magic.fight_target(_spell) == Spell.Target.NONE:
		await _cast(null, active_slot.cell)
		return
	mode = Mode.SPELL_TARGET
	_menu.hide()
	_show_target(_field_under_mouse())


## Zauberziel angeklickt: prüfen (Meldung bei ungültigem Ziel), dann sprechen
func _click_spell_target(field: Vector2i) -> void:
	_clear_path()
	field = _aimed_field(field)
	var target := _figure_at(field)
	var problem := magic.check_target(active_slot, _spell, target, field)
	if problem != 0:
		_notice(NltTexts.text("FIGHT", problem))
		# Berührungszauber außer Reichweite: wie beim Nahkampf die Felder rot, von denen aus er ginge (PT31)
		if problem == FIGHT_TOO_FAR and target != null:
			_mark_attack_positions(target)
		_show_menu()
		return
	var question := magic.confirm_text(active_slot, _spell, field)
	if not question.is_empty():
		mode = Mode.BUSY
		if not await _ask_text(question):
			_show_menu()
			return
	await _cast(target, field)


func _cast(target: FightFigure, field: Vector2i) -> void:
	mode = Mode.BUSY
	_menu.hide()
	_show_target_figure(target)
	bp_left -= magic.cast_bp()
	if target is FightEnemy:
		_check_duel_target(target)
	_remember(FightHeroSlot.Action.SPELL, target)
	active_slot.last_spell = _spell
	await magic.cast(active_slot, _spell, target, field)
	_after_action(true)


## „Spiel laden“ (FIGHT.LTX 45): die Liste der Spielstände des Spielmenüs (`GameMenu`); bleibt man, geht es im Kampf weiter
func _load_game() -> void:
	# ohne den Typ GameMenu: der zöge beim Laden über den Spielstand wieder `World` nach (Ladezyklus)
	var menu: Node = get_tree().root.find_child("GameMenu", true, false)
	if menu == null:
		return
	menu.call("open")
	menu.call("show_slots", false)


## Auswahl im Popup-Fenster an der Stelle des Menüs (−1 = abgebrochen)
func _choose(title: String, entries: Array, header := PackedStringArray()) -> int:
	# eine eingesetzte Umsetzung der Rückfragen (Bot, G18.12) beantwortet auch die Fenster des Kampfs
	if Ui._scripted():
		var texts: Array = entries.map(func(entry: Variant) -> String:
			return str(entry.get("text", "")) if entry is Dictionary else str(entry))
		var disabled: Array = range(entries.size()).filter(func(i: int) -> bool:
			return entries[i] is Dictionary and entries[i].get("disabled", false))
		return await Ui.dialogs.choose(title, texts, disabled)
	var popup: PopupList = POPUP_LIST.instantiate()
	_popup_at_menu(popup)
	_menu.hide()
	var index := await popup.choose(title, entries, header)
	popup.queue_free()
	return index


## Zahl von 1 bis `most` am Schieberegler (`PopupSplit`), `describe` beschriftet sie; −1 = abgebrochen
func _choose_amount(title: String, most: int, start: int, describe: Callable) -> int:
	if Ui._scripted():
		var number: int = await Ui.dialogs.number(title, 1, most)
		return -1 if number == Ui.CANCELLED else number
	var popup: PopupSplit = POPUP_SPLIT.instantiate()
	_popup_at_menu(popup)
	_menu.hide()
	InputManager.push_context(InputManager.Context.POPUP)
	var amount := await popup.ask_amount(title, most, start, describe)
	InputManager.pop_context(InputManager.Context.POPUP)
	popup.queue_free()
	return -1 if amount == Ui.CANCELLED else amount


## Fenster an die Stelle des Menüs (oben rechts); breitere Fenster rücken nach links, damit sie ganz zu sehen sind
func _popup_at_menu(popup: Control) -> void:
	add_child(popup)
	var place := func() -> void:
		popup.position = Vector2(minf(_menu.global_position.x, size.x - popup.size.x - 2.0), _menu.global_position.y)
	place.call()
	popup.resized.connect(place)


## Lebende Figur auf dem Brett (Held oder Gegner), die `field` belegt; sonst eine sichtbare Leiche
## dort (für Skelettarius)
func _figure_at(field: Vector2i) -> FightFigure:
	for figure in battlefield.figures_on_board():
		if field in figure.occupied_fields():
			return figure
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy.visible and not enemy.is_alive() and enemy.cell == field:
			return enemy
	return null


## Ein Wesen erscheinen lassen (Beschwörung): Gegnerart `monster_id` auf `field` bzw. dem nächsten
## freien Feld; verbündet (`ally`) kämpft es für die Helden und zählt beim Sieg nicht als Gegner
func spawn_enemy(monster_id: int, field: Vector2i, ally: bool) -> FightEnemy:
	var data: Enemy = Database.enemy(monster_id)
	return _spawn(data, "Summoned_%03d" % monster_id, field, ally)


## Gegner aus einem eigenen Gegnerblatt (z. B. der Erzdämon, A31)
func spawn_enemy_data(data: Enemy, node_name: String, field: Vector2i, ally: bool) -> FightEnemy:
	return _spawn(data, node_name, field, ally)


func _spawn(data: Enemy, node_name: String, field: Vector2i, ally: bool) -> FightEnemy:
	var enemy := FightEnemy.new()
	enemy.enemy = data
	enemy.name = node_name
	enemy.cell = field
	battlefield.get_node("%Enemies").add_child(enemy, true)
	EnemyFigures.dress(enemy, enemy.get_parent().get_children())
	enemy.prepare()
	enemy.cell = _free_field_near(enemy)
	if ally:
		enemy.add_status(&"ally")
	return enemy


## Ecliptifactus nach Regelwerk: Ende der Konzentration. Je Treffer, den der Held dabei eingesteckt
## hat, eine Selbstbeherrschungsprobe; misslingt eine, ist der Zauber gestört (die Hälfte der AE
## ist verloren, der Rest kommt zurück). Sonst erhebt sich der Schatten.
func _complete_shadow(slot: FightHeroSlot) -> void:
	slot.remove_status(&"concentrating")
	_show_actor(slot)
	for i in slot.concentration_hits:
		if not await magic.roll_trio(slot, SkillListPage.display_name(TALENT_SELF_CONTROL, true), Database.talent(TALENT_SELF_CONTROL).trio,
				-slot.hero.skill(TALENT_SELF_CONTROL)):
			@warning_ignore("integer_division")
			slot.hero.change_astral(magic.shadow_cost(slot.shadow_rounds) - magic.shadow_cost(slot.shadow_rounds) / 2)
			_close_windows()
			_notice(I18n.t(TEXT_SHADOW_DISTURBED) % slot.hero.character_name)
			return
	_close_windows()
	raise_shadow(slot)
	_notice(I18n.t(TEXT_SHADOW_RISES) % Character.genitive(slot.hero.character_name))


## Der Schatten des Helden als Verbündeter (Ecliptifactus nach Regelwerk, Vorgabe des Nutzers):
## - Werte des Helden ohne Ausrüstung und ohne Zauberwirkungen: Eigenschaften (Grundwerte), Stufe,
##   MR, AT/PA waffenlos, LE = seine LE im Augenblick des Erhebens, RS 0, BP 8 (ohne Last).
## - Schaden der Schattenfäuste W6 wie ein waffenloser Held (KAMPF.md 11.3; das Regelwerk nennt
##   hier keinen Wert).
## - Bild: die Kampffigur des Helden, ganz schwarz (alle undurchsichtigen Bildpunkte).
## - Er kämpft selbständig (KI), seine ersten Angriffe kann niemand parieren (Überraschung).
func raise_shadow(slot: FightHeroSlot) -> FightEnemy:
	var hero := slot.hero
	var data := Enemy.new()
	data.display_name = I18n.t(TEXT_SHADOW)
	data.figure = hero.figure if hero.figure != null else hero.class_figure()
	data.portrait = hero.portrait_texture()
	data.level = slot.level()
	for key in Character.ATTRIBUTES:
		data.attributes[key] = _fixed_roll(hero.base_attribute(key))
	data.life = _fixed_roll(hero.life)
	data.astral = _fixed_roll(0)
	data.armour = _fixed_roll(0)
	data.magic_resistance = _fixed_roll(hero.total_magic_resistance())
	data.attack = hero.attack(Hero.WeaponType.UNARMED)
	data.parry = hero.parry(Hero.WeaponType.UNARMED)
	var fists := DiceRoll.new()
	fists.count = 1
	fists.sides = 6
	data.damage_1 = fists
	data.damage_2 = fists
	data.movement_points = SHADOW_BP
	var shadow := _spawn(data, "Shadow_%d" % slot.slot, slot.cell, true)
	shadow.shadow_of = slot
	shadow.shadow_rounds = maxi(slot.shadow_rounds, 1)
	shadow.self_modulate = Color.BLACK
	# Zwei Runden: der Zähler sinkt schon zu Beginn der nächsten Runde, in der der Schatten zuerst
	# handelt
	shadow.add_status(&"surprise", 2)
	slot.shadow = shadow
	if SpellVisuals.modern():
		magic.view.visuals.summon(shadow, SpellVisuals.SHADOW)
	return shadow


static func _fixed_roll(value: int) -> DiceRoll:
	var roll := DiceRoll.new()
	roll.modifier = value
	return roll


## Lebender Gegner auf dem Brett, der `field` belegt (bei Zweifeld-Gegnern auch das Hinterfeld)
func _enemy_at(field: Vector2i) -> FightEnemy:
	for enemy in _enemies_on_board():
		if field in enemy.occupied_fields():
			return enemy
	return null


func _enemies_on_board() -> Array[FightEnemy]:
	var enemies: Array[FightEnemy] = []
	if battlefield != null:
		for figure in battlefield.figures_on_board():
			if figure is FightEnemy:
				enemies.append(figure)
	return enemies


## Rote Hinweisfelder: freie, begehbare Nachbarfelder des Gegners (bzw. des Zauberziels)
func _mark_attack_positions(enemy: FightFigure) -> void:
	var occupied: Array[Vector2i] = []
	for figure in battlefield.figures_on_board():
		if figure != active_slot:
			occupied.append_array(figure.occupied_fields())
	var walkable := battlefield.walkable_fields()
	var layer: TileMapLayer = battlefield.get_node("%Path")
	for field in enemy.occupied_fields():
		for step in FightFigure.STEPS:
			var next: Vector2i = field + step
			if next in walkable and not next in occupied:
				layer.set_cell(FightScene.to_cell(next), 0, _attack_from_tile)


func _gui_input(event: InputEvent) -> void:
	if mode == Mode.DEPLOY and deployment != null and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			deployment.click(_field_under_mouse())
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			deployment.cancel()
		accept_event()
		return
	if not mode in [Mode.MOVE, Mode.TARGET, Mode.SPELL_TARGET, Mode.ITEM_TARGET, Mode.PICK_UP]:
		return
	if event is InputEventMouseMotion:
		if mode == Mode.MOVE:
			_show_path(_field_under_mouse())
		else:
			_show_target(_field_under_mouse())
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_clear_path()
			_show_menu()
		elif event.button_index == MOUSE_BUTTON_LEFT and mode == Mode.MOVE:
			_walk()
		elif event.button_index == MOUSE_BUTTON_LEFT and mode == Mode.SPELL_TARGET:
			_click_spell_target(_field_under_mouse())
		elif event.button_index == MOUSE_BUTTON_LEFT and mode == Mode.ITEM_TARGET:
			_click_item_target(_field_under_mouse())
		elif event.button_index == MOUSE_BUTTON_LEFT and mode == Mode.PICK_UP:
			_click_pick_up(_field_under_mouse())
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_click_target(_field_under_mouse())
		accept_event()


## Nahkampf (KAMPF.md 11.2–11.5, Regel `CombatRules.resolve_melee`, G18.6): Die Regel würfelt und rechnet alles, der
## Bildschirm spielt die Schritte ab. Wie im Original laufen Angriffs- und Paradeanimation und beide Würfe gleichzeitig:
## links das Fenster des Handelnden, rechts das des Verteidigers. `target_field`: das angegriffene Feld des Verteidigers
## (bei Zweifeld-Gegnern eines von zweien). Patzer, Gegenschlag, Nachschlag, Waffenbruch und Schaden erscheinen in
## derselben Folge wie vorher; den Schaden wendet erst die Anzeige an (Ton, Sterbeanimation).
func melee(attacker: FightFigure, defender: FightFigure, target_field: Vector2i) -> void:
	var turns := provokes(attacker, defender)
	var hunting := FightDonkey.watch(self, attacker)
	var lives := FightAggro.watch(self, attacker)
	await _play_melee(attacker, defender, target_field)
	FightDonkey.distract(hunting)
	FightAggro.remember(attacker, defender, lives)
	if turns:
		await provoke(defender)
	if attacker is FightEnemy and attacker.is_alive() and not attacker.fled and (attacker as FightEnemy).is_sated():
		await _sated(attacker as FightEnemy)


## A121: Der Nachtalp hat sich satt getrunken und verschwindet, wo er steht
func _sated(ghost: FightEnemy) -> void:
	_notice(I18n.t(TEXT_SATED) % ghost.display_name(), 3.0)
	await fade_away(ghost)
	leave_board(ghost)
	await notice_read(3.0)


## Eine Geisterfigur verweht (`dissolve` der Hülle)
func fade_away(figure: FightFigure) -> void:
	if not is_inside_tree() or calculating:
		return
	var tween := create_tween()
	tween.tween_property(FigureHull.of(figure), "shader_parameter/dissolve", 1.0, FADE_SECONDS).from(0.0)
	await tween.finished


## A114 modern: Greift ein Held (nicht verhext) damit ein beschworenes, verhextes oder besänftigtes Wesen an? Der eigene
## Schatten (Ecliptifactus) bleibt treu. Verbündete eines Ereignisses (`allies`) schlagen immer zurück, auch ohne A114.
func provokes(attacker: FightFigure, target: FightFigure) -> bool:
	if not attacker is FightHeroSlot or not target is FightEnemy \
			or Settings.rules.charmed_attack_without_consequence and not target.has_status(&"comrade"):
		return false
	return attacker.fights_for_heroes() and (target as FightEnemy).shadow_of == null and not FightDonkey.is_donkey(target) \
			and CHARMED.any(func(status: StringName) -> bool: return target.has_status(status))


## Das Wesen wendet sich gegen alle – Helden wie Gegner –, bis es fällt oder erneut bezaubert wird
func provoke(target: FightFigure) -> void:
	if not target.is_alive():
		return
	if target.has_status(&"ally"):
		target.add_status(&"summoned")
	for status in CHARMED:
		target.remove_status(status)
	target.add_status(&"provoked")
	_notice(I18n.t(TEXT_PROVOKED) % target.display_name(), 3.0)
	await notice_read(3.0)


func _play_melee(attacker: FightFigure, defender: FightFigure, target_field: Vector2i) -> void:
	_attacked = true
	mode = Mode.BUSY
	var first: DiceWindow = %FirstDice
	var second: DiceWindow = %SecondDice
	await attacker.face_towards(target_field, turn_frame_duration)
	if defender.occupied_fields().size() == 1 or defender.is_wide():
		await defender.face_towards(attacker.nearest_field(defender.cell), turn_frame_duration)
	var outcome := GameState.rules.combat.resolve_melee(attacker, defender, combat_context())
	var steps := outcome.steps
	var attack: CombatRules.Step = steps[0]
	var heroes_act := attack.heroes_roll
	var next := 1
	_show_target_figure(defender)
	log_line(I18n.t(TEXT_LOG_ATTACK) % [attacker.display_name(), defender.display_name()])

	first.open(I18n.t(TEXT_ATTACK), heroes_act, attacker.display_name())
	attacker.perform(attacker.attack_animation(), action_fps)
	if attack.parries:
		second.open(I18n.t(TEXT_PARRY), not heroes_act, defender.display_name())
		defender.perform(defender.parry_animation(), action_fps)
		second.roll(20, [attack.parry_roll])
	else:
		second.hide()
	await first.roll(20, [attack.roll])
	var attack_text := I18n.t(TEXT_FUMBLE_QUESTION) if attack.roll == 20 \
			else (I18n.t(TEXT_SUCCESS) if attack.success else I18n.t(TEXT_FAILURE))
	first.show_result(attack_text, DiceWindow.Style.NORMAL if attack.roll == 20 else DiceWindow.check_style(attack.success))
	log_roll(attacker.display_name(), I18n.t(TEXT_ATTACK), [attack.roll], attack_text)
	if attack.parries:
		var parry_text := I18n.t(TEXT_FUMBLE_QUESTION) if attack.parry_roll == 20 \
				else (I18n.t(TEXT_SUCCESS) if attack.parried else I18n.t(TEXT_FAILURE))
		second.show_result(parry_text, DiceWindow.Style.NORMAL if attack.parry_roll == 20 else DiceWindow.check_style(attack.parried))
		log_roll(defender.display_name(), I18n.t(TEXT_PARRY), [attack.parry_roll], parry_text)
	await _hold(result_hold_ms)

	# Patzer des Angreifers: bestätigt endet der Angriff mit der Folge
	if attack.roll == 20:
		second.hide()
		var confirm: CombatRules.Step = steps[next]
		next += 1
		await _show_fumble_confirm(first, confirm)
		if confirm.success:
			while next < steps.size():
				var step: CombatRules.Step = steps[next]
				next += 1
				match step.kind:
					CombatRules.Kind.WEAPON_BROKEN:
						log_line(I18n.t(TEXT_LOG_EVENT) % [attacker.display_name(), I18n.t(TEXT_WEAPON_BROKEN)])
						await first.show_result(I18n.t(TEXT_WEAPON_BROKEN), DiceWindow.Style.FUMBLE)
						await _hold(result_hold_ms)
					CombatRules.Kind.SELF_INJURY:
						await _show_self_injury(first, step)
					CombatRules.Kind.STRIKE:
						first.hide()
						next = await _show_strike(second, steps, next - 1)
			_close_windows()
			return
		if not attack.success:
			_close_windows()
			return
	# Patzer der Parade: bestätigt misslingt sie, und der Angreifer schlägt womöglich nach
	if attack.parries and attack.parry_roll == 20:
		first.hide()
		var confirm: CombatRules.Step = steps[next]
		next += 1
		await _show_fumble_confirm(second, confirm)
		if confirm.success and next < steps.size():
			var step: CombatRules.Step = steps[next]
			if step.kind == CombatRules.Kind.SELF_INJURY:
				next += 1
				await _show_self_injury(second, step)
			elif step.kind == CombatRules.Kind.STRIKE:
				second.hide()
				next = await _show_strike(first, steps, next)
				second.show()
		first.show()
	if next < steps.size() and steps[next].kind == CombatRules.Kind.WEAPON_BROKEN:
		var broken: CombatRules.Step = steps[next]
		next += 1
		var owner_figure := attacker if broken.window == CombatRules.Pane.FIRST else defender
		log_line(I18n.t(TEXT_LOG_EVENT) % [owner_figure.display_name(), I18n.t(TEXT_WEAPON_BROKEN)])
		await (first if broken.window == CombatRules.Pane.FIRST else second).show_result(I18n.t(TEXT_WEAPON_BROKEN),
				DiceWindow.Style.FUMBLE)
		await _hold(result_hold_ms)
	if next < steps.size() and steps[next].kind == CombatRules.Kind.DAMAGE:
		second.hide()
		await _show_damage(first, steps[next])
	_close_windows()
	_show_target_figure(null)


## Umstände einer Kampfhandlung für die Regel (Runde, „Kampf berechnen“)
func combat_context() -> CombatRules.Context:
	return CombatRules.Context.new(round_number, calculating)


## Würfelwurf W`sides` über die Würfel des Regelwerks (vorgegebene Würfe: `Dice.forced`)
func _roll(sides: int) -> int:
	return GameState.rules.dice.roll(sides)


## Zufallszahl `low`..`high` (Patzerfolgen)
func _roll_between(low: int, high: int) -> int:
	return GameState.rules.dice.between(low, high)


func _close_windows() -> void:
	%FirstDice.hide()
	%SecondDice.hide()


## Anzeige stehen lassen (nach dem Kampftempo); ein Klick auf die Würfel beendet das Warten (`skip`)
func _hold(ms: int) -> void:
	await SkipWait.seconds(self, ms * Settings.fight_message_factor(_computer_fight()) / 1000.0, skip)


## Feste Pause zwischen zwei Anzeigen (Schadensschritte, Fernkampf), ebenso abkürzbar
func _pause(ms: int) -> void:
	await SkipWait.seconds(self, ms / 1000.0, skip)


## Kampftempo (G9.4, `Settings.fight_animation_factor`): im Computerkampf dessen Stufe, sonst „Manueller Kampf“
func _apply_speed() -> void:
	if _speed_base.is_empty():
		return
	var factor := Settings.fight_animation_factor(_computer_fight())
	Audio.set_computer_fight(_computer_fight(), factor)
	walk_fps = _speed_base.walk_fps * factor
	action_fps = _speed_base.action_fps * factor
	turn_frame_duration = _speed_base.turn_frame_duration / factor
	projectile_step_ms = maxi(int(_speed_base.projectile_step_ms / factor), 1)


## Kämpft gerade der Computer für die Gruppe?
func _computer_fight() -> bool:
	return is_inside_tree() and battlefield != null and _hero_slots().any(func(slot: FightHeroSlot) -> bool: return slot.auto_fight)


## Patzerprobe im Fenster `window` zeigen (Schritt `FUMBLE_CONFIRM`)
func _show_fumble_confirm(window: DiceWindow, step: CombatRules.Step) -> void:
	# Die Patzerprobe würfelt, wer im Fenster schon gewürfelt hat (Angreifer bzw. Verteidiger)
	var who := _name_of(step.actor) if step.actor != null else window.who
	window.open(I18n.t(TEXT_FUMBLE_CONFIRM), step.heroes_roll, who)
	await window.roll(20, [step.roll])
	var text := I18n.t(TEXT_FUMBLE) if step.success else I18n.t(TEXT_LUCKY)
	log_roll(who, I18n.t(TEXT_FUMBLE_CONFIRM), [step.roll], text)
	await window.show_result(text, DiceWindow.Style.FUMBLE if step.success else DiceWindow.Style.NORMAL)
	await _hold(result_hold_ms)


## Selbstverletzung zeigen und anwenden: W6 ohne Rüstungsschutz (Schritt `SELF_INJURY`)
func _show_self_injury(window: DiceWindow, step: CombatRules.Step) -> void:
	window.open(I18n.t(TEXT_SELF_INJURY), step.heroes_roll, _name_of(step.target))
	await window.roll(6, [step.roll])
	await window.show_result(I18n.t(TEXT_DAMAGE_RESULT) % step.roll, DiceWindow.Style.FUMBLE)
	var before := figure_state(step.target)
	step.target.take_damage(step.total)
	log_damage(step.target, step.total, before)
	_refresh_active_hero()
	await _hold(damage_hold_ms)


## Zusätzlicher Schlag ohne Parade (Gegenschlag, Nachschlag; Schritt `STRIKE` an `index`), danach sein Schaden, falls
## der nächste Schritt ihn bringt. Liefert den Index nach den gezeigten Schritten.
func _show_strike(window: DiceWindow, steps: Array[CombatRules.Step], index: int) -> int:
	var step := steps[index]
	var title := I18n.t(TEXT_COUNTER) if step.title == "counter" else I18n.t(TEXT_SECOND_STRIKE)
	window.open(title, step.heroes_roll, _name_of(step.actor))
	step.actor.perform(step.actor.attack_animation(), action_fps)
	await window.roll(20, [step.roll])
	var text := I18n.t(TEXT_SUCCESS) if step.success else I18n.t(TEXT_FAILURE)
	log_roll(_name_of(step.actor), title, [step.roll], text)
	await window.show_result(text, DiceWindow.check_style(step.success))
	await _hold(result_hold_ms)
	index += 1
	if step.success and index < steps.size() and steps[index].kind == CombatRules.Kind.DAMAGE \
			and steps[index].actor == step.actor:
		await _show_damage(window, steps[index])
		index += 1
	return index


## Schaden zeigen und anwenden (Schritt `DAMAGE`): Würfel, Zuschlag, kritischer Zuschlag, Faktor, RS Schritt für
## Schritt, eine Meldung der Regel (Totenkopfgürtel), dann die Summe. `melee`: Wartezeit nach dem Kampftempo (Nahkampf);
## der Fernkampf wartet wie bisher fest.
func _show_damage(window: DiceWindow, step: CombatRules.Step, melee_timing := true) -> void:
	window.open(I18n.t(TEXT_DAMAGE), step.heroes_roll, _name_of(step.actor))
	if step.critical:
		log_line(I18n.t(TEXT_LOG_EVENT) % [_name_of(step.actor), I18n.t(TEXT_CRITICAL)])
		await window.show_result(I18n.t(TEXT_CRITICAL), DiceWindow.Style.CRITICAL)
		await _hold(result_hold_ms)
	await _show_roll_with_bonus(window, 6, step.rolls, step.bonus, step.armour, step.critical_bonus, step.factor)
	if not step.notice.is_empty():
		_notice(step.notice)
	window.show_result(I18n.t(TEXT_DAMAGE_RESULT) % step.total)
	var before := figure_state(step.target)
	step.target.take_damage(step.total)
	log_damage(step.target, step.total, before)
	# Lebensraub (A97, Vampir): der Angreifer heilt sich um die gesaugten LE
	if step.drain > 0:
		step.actor.heal(step.drain)
		if step.actor is FightEnemy:
			(step.actor as FightEnemy).drained += step.drain
	if melee_timing:
		_refresh_active_hero()
		await _hold(damage_hold_ms)
		return
	if step.target == active_slot:
		_refresh_active_hero()
	await _pause(damage_hold_ms)


## Name einer Figur fürs Brett und das Protokoll (leer, wenn keine)
static func _name_of(figure: FightFigure) -> String:
	return figure.display_name() if figure != null else ""


## Anzeige der handelnden Figur nach Schaden, Heilung oder AE-Verbrauch auffrischen
func _refresh_active_hero() -> void:
	if _actor != null:
		_show_actor(_actor)
	if _target_figure != null:
		_show_target_figure(_target_figure)


## Fernkampf eines Helden (KAMPF.md 12.5, 11.3; Regel `CombatRules.resolve_ranged`, G18.6): Trefferwurf, Geschossflug,
## Schaden bzw. „zu weit“; das verbrauchte Geschoss merkt sich der Bildschirm (geworfene Waffen kommen nach dem Sieg
## zurück).
func ranged_attack(slot: FightHeroSlot, enemy: FightEnemy, target_field: Vector2i) -> void:
	var turns := provokes(slot, enemy)
	var hunting := FightDonkey.watch(self, slot)
	var lives := FightAggro.watch(self, slot)
	await _play_ranged_attack(slot, enemy, target_field)
	FightDonkey.distract(hunting)
	FightAggro.remember(slot, enemy, lives)
	if turns:
		await provoke(enemy)


func _play_ranged_attack(slot: FightHeroSlot, enemy: FightEnemy, target_field: Vector2i) -> void:
	_attacked = true
	mode = Mode.BUSY
	var first: DiceWindow = %FirstDice
	%SecondDice.hide()
	await slot.face_towards(target_field, turn_frame_duration)
	var weapon := slot.ranged_weapon()
	var outcome := GameState.rules.combat.resolve_ranged(slot, enemy, target_field, combat_context())
	var step: CombatRules.Step = outcome.steps[0]
	var title := I18n.t(TEXT_SHOT) if step.missile == "shot" else I18n.t(TEXT_THROW)
	_show_target_figure(enemy)
	log_line(I18n.t(TEXT_LOG_ATTACK) % [slot.display_name(), enemy.display_name()])
	first.open(title, true, slot.display_name())
	slot.perform(slot.ranged_animation(), action_fps)
	await first.roll(20, [step.roll])
	await _fly_missile(slot.cell, target_field, weapon.weapon_category, slot.facing)
	var text := I18n.t(TEXT_SUCCESS) if step.success else I18n.t(TEXT_FAILURE)
	log_roll(slot.display_name(), title, [step.roll], text)
	first.show_result(text, DiceWindow.check_style(step.success))
	await _pause(result_hold_ms)
	if step.too_far:
		log_line(I18n.t(TEXT_LOG_EVENT) % [slot.display_name(), I18n.t(TEXT_TOO_FAR)])
		await first.show_result(I18n.t(TEXT_TOO_FAR))
		await _pause(result_hold_ms)
	elif outcome.steps.size() > 1:
		await _show_damage(first, outcome.steps[1], false)
	if step.thrown != null:
		loot.land(slot, step.thrown, target_field)
	first.hide()
	_show_target_figure(null)


## Fernkampf eines Gegners (KAMPF.md 12.6; Regel `CombatRules.resolve_enemy_ranged`): Schuss
## bzw. Wurf links, Ausweichen des Helden rechts (beide Würfe gleichzeitig), dann der Schaden. Für die KI.
func enemy_ranged_attack(enemy: FightEnemy, target: FightFigure) -> void:
	_attacked = true
	mode = Mode.BUSY
	var first: DiceWindow = %FirstDice
	var second: DiceWindow = %SecondDice
	await enemy.face_towards(target.nearest_field(enemy.cell), turn_frame_duration)
	var outcome := GameState.rules.combat.resolve_enemy_ranged(enemy, target, combat_context())
	var step: CombatRules.Step = outcome.steps[0]
	var shot := step.missile == "shot"
	var title := I18n.t(TEXT_SHOT) if shot else I18n.t(TEXT_THROW)
	_show_target_figure(target)
	log_line(I18n.t(TEXT_LOG_ATTACK) % [enemy.display_name(), target.display_name()])
	first.open(title, false, enemy.display_name())
	enemy.perform("shoot" if shot else "attack", action_fps)
	if step.parries:
		second.open(I18n.t(TEXT_DODGE), true, target.display_name())
		second.roll(20, [step.parry_roll])
	else:
		second.hide()
	await first.roll(20, [step.roll])
	await _fly_missile(enemy.cell, target.nearest_field(enemy.cell), MISSILE_SHOT if shot and not enemy.enemy.natural_missiles else MISSILE_THROW, enemy.facing)
	var text := I18n.t(TEXT_SUCCESS) if step.success else I18n.t(TEXT_FAILURE)
	log_roll(enemy.display_name(), title, [step.roll], text)
	first.show_result(text, DiceWindow.check_style(step.success))
	if step.parries:
		var dodge_text := I18n.t(TEXT_SUCCESS) if step.parried else I18n.t(TEXT_FAILURE)
		log_roll(target.display_name(), I18n.t(TEXT_DODGE), [step.parry_roll], dodge_text)
		second.show_result(dodge_text, DiceWindow.check_style(step.parried))
	await _pause(result_hold_ms)
	if outcome.steps.size() > 1:
		second.hide()
		await _show_damage(first, outcome.steps[1], false)
	first.hide()
	second.hide()
	_show_target_figure(null)


## Das Geschoss eines Fernangriffs (Gegner, KAMPFGRAFIK.md 6): ab
## zwei Feldern Abstand fliegt die Effektfigur von FIGHTDIV nach Gattung und Blickrichtung zum Ziel –
## Schusswaffen ein Pfeil (204–207), Wurfwaffen ein kleines Geschoss (241–244), Speere ein Speer
## (245–248). Gegner schießen mit Pfeilen, wenn sie Schüsse haben, sonst werfen sie.
func _fly_missile(from: Vector2i, to: Vector2i, category: int, facing: int) -> void:
	var delta := (to - from).abs()
	if delta.x + delta.y <= 1:
		return
	var first: int = MISSILE_FIRST.get(category, MISSILE_FIRST[MISSILE_SPEAR])
	await magic.view.fly(from, to, "id%d" % (first + facing))


## Würfelt `count` Würfel mit `sides` Seiten sichtbar in `window`, zeigt danach Schritt für Schritt
## den Zuschlag („+4“), den kritischen Zuschlag („+7 kritisch“) und den Rüstungsschutz („−2 RS“)
## und liefert die Summe (mindestens 0). Noch für den Drachen und die Debug-Würfe; Nahkampf und Zauber würfeln in der Regel
## in der Regel (`CombatRules`, `CombatMagic`) und zeigen nur (`_show_roll_with_bonus`).
func _roll_with_bonus(window: DiceWindow, sides: int, count: int, bonus: int, armour := 0,
		critical_bonus := 0, factor := 1) -> int:
	var rolls: Array[int] = []
	for i in count:
		rolls.append(_roll(sides))
	await _show_roll_with_bonus(window, sides, rolls, bonus, armour, critical_bonus, factor)
	return CombatDSA2.sum_damage(rolls, bonus, critical_bonus, factor, armour)


## Schon gewürfelte Würfel in `window` zeigen, dann Zuschlag, Faktor (Ecliptifactus), kritischen Zuschlag und RS
func _show_roll_with_bonus(window: DiceWindow, sides: int, rolls: Array[int], bonus: int, armour := 0,
		critical_bonus := 0, factor := 1) -> void:
	if not rolls.is_empty():
		await window.roll(sides, rolls)
	for step in [[bonus, "%+d", DiceWindow.Style.NORMAL], [factor if factor != 1 else 0, "×%d", DiceWindow.Style.CRITICAL],
			[critical_bonus, I18n.t(TEXT_CRITICAL_BONUS), DiceWindow.Style.CRITICAL], [-armour, I18n.t(TEXT_ARMOUR_BONUS), DiceWindow.Style.NORMAL]]:
		if step[0] != 0:
			await _pause(damage_step_ms)
			await window.show_result(step[1] % step[0], step[2])
	await _pause(damage_step_ms)


## Debug-Befehl „roll 4W6+6“: Wurf im linken Würfelfenster zeigen
func _debug_roll(args: String) -> String:
	var regex := RegEx.create_from_string("^\\s*(\\d*)\\s*[wWdD]\\s*(\\d+)\\s*([+-]\\s*\\d+)?\\s*$")
	var found := regex.search(args)
	if found == null:
		return "Format: roll 1W20, roll 4W6+6"
	var count := int(found.get_string(1)) if found.get_string(1) != "" else 1
	var sides := int(found.get_string(2))
	var bonus := int(found.get_string(3).replace(" ", "")) if found.get_string(3) != "" else 0
	if not sides in [6, 20] or count < 1 or count > 9:
		return "Nur W6 und W20, 1–9 Würfel."  # NO_TRANSLATE (Debug-Konsole)
	if mode == Mode.BUSY:
		return "Gerade läuft eine Handlung."  # NO_TRANSLATE (Debug-Konsole)
	_show_debug_roll(count, sides, bonus)
	return "%dW%d%s wird gewürfelt" % [count, sides, "%+d" % bonus if bonus else ""]  # NO_TRANSLATE (Debug-Konsole)


func _show_debug_roll(count: int, sides: int, bonus: int) -> void:
	var previous := mode
	mode = Mode.BUSY
	var window: DiceWindow = %FirstDice
	%SecondDice.hide()
	window.open("%dW%d%s" % [count, sides, "%+d" % bonus if bonus else ""], true)
	var total := await _roll_with_bonus(window, sides, count, bonus)
	await window.show_result("= %d" % total)
	DebugConsole.print_line("Ergebnis: %d" % total)
	await _pause(damage_hold_ms)
	window.hide()
	mode = previous


func _field_under_mouse() -> Vector2i:
	return battlefield.field_at(battlefield.get_node("%Board").get_local_mouse_position())


## Weg zum Feld `target`: so weit die BP reichen blau (FIGHTOBJ 124), danach grau. Liegt `target`
## außerhalb des Bretts, führt der Weg über den Rand hinaus (Flucht).
func _show_path(target: Vector2i) -> void:
	if target == _path_target:
		return
	_clear_path()
	_path_target = target
	var inside := target in battlefield.board_fields()
	_door = FightDoors.closed_at(battlefield, target)
	if not _door.is_empty():
		_show_way_to_door(target)
		return
	_path = _pathfinder.path_to(target) if inside else _pathfinder.path_out_to(target)
	# trockenen Fußes, wenn die BP dafür reichen oder der Weg nicht länger ist
	if _dry_pathfinder != null:
		var dry := _dry_pathfinder.path_to(target) if inside else _dry_pathfinder.path_out_to(target)
		if not dry.is_empty() and dry.size() <= maxi(bp_left, _path.size()):
			_path = dry
	var layer: TileMapLayer = battlefield.get_node("%Path")
	for i in _path.size():
		layer.set_cell(FightScene.to_cell(_path[i]), 0, _path_tile if i < bp_left else _out_of_reach_tile)


## Geschlossene Tür unter der Maus: der Weg davor (`_path` endet an der Schwelle), die Tür selbst zählt `FightDoors.BP`
func _show_way_to_door(target: Vector2i) -> void:
	var before: Array[Vector2i] = FightDoors.fields_before(_door)
	if not active_slot.cell in before:
		var place := _pathfinder.nearest(before)
		if place.x < 0:
			_door.clear()
			return
		_path = _pathfinder.path_to(place)
	var layer: TileMapLayer = battlefield.get_node("%Path")
	for i in _path.size():
		layer.set_cell(FightScene.to_cell(_path[i]), 0, _path_tile if i < bp_left else _out_of_reach_tile)
	layer.set_cell(FightScene.to_cell(target), 0, _path_tile if _path.size() + FightDoors.BP <= bp_left else _out_of_reach_tile)


## Zur Tür laufen und sie öffnen, wenn die BP reichen; sonst nur so weit es geht
func _walk_to_door() -> void:
	var door := _door.duplicate()
	var steps: Array[Vector2i] = _path.slice(0, bp_left)
	mode = Mode.BUSY
	_clear_path()
	if not steps.is_empty():
		bp_left -= await terrain.walk(active_slot, steps)
		active_slot.last_action = FightHeroSlot.Action.MOVE
		active_slot.remove_status(&"chameleon")
	if terrain.stranded and not steps.is_empty():
		bp_left = 0
		_after_action(true)
		return
	if active_slot.cell in FightDoors.fields_before(door):
		if not can_flee:
			_notice(I18n.t(FightDoors.TEXT_LOCKED))
		elif bp_left < FightDoors.BP:
			_notice(NltTexts.text("FIGHT", FIGHT_NO_BP) % active_slot.hero.character_name)
		else:
			bp_left -= FightDoors.BP
			await active_slot.face_towards(active_slot.cell - FightDoors.front(door[0]), turn_frame_duration)
			FightDoors.open(battlefield, door)
			_notice(I18n.t(FightDoors.TEXT_OPENS) % active_slot.display_name())
	_after_action()


func _clear_path() -> void:
	_path.clear()
	_door = []
	_path_target = Vector2i(-1, -1)
	if battlefield != null:
		battlefield.get_node("%Path").clear()


## Läuft den angezeigten Weg bis zum letzten erreichbaren Feld. Endet er erreichbar außerhalb des
## Bretts, fragt das Spiel „Willst Du fliehen?“ (FIGHT.LTX 35); bei Ja verlässt der Held das Brett.
func _walk() -> void:
	if not _door.is_empty():
		await _walk_to_door()
		return
	var steps: Array[Vector2i] = _path.slice(0, bp_left)
	if steps.is_empty():
		return
	var flees := steps.size() == _path.size() and not steps[-1] in battlefield.board_fields()
	if flees and not can_flee:
		# keine Flucht möglich (Ereignis): nur bis zum letzten Feld auf dem Brett
		steps = steps.filter(func(field: Vector2i) -> bool: return field in battlefield.board_fields())
		flees = false
		if steps.is_empty():
			return
	mode = Mode.BUSY
	_clear_path()
	if flees and not await _ask(FIGHT_FLEE):
		_show_menu()
		return
	bp_left -= await terrain.walk(active_slot, steps)
	active_slot.last_action = FightHeroSlot.Action.MOVE
	# Chamaeleoni wirkt nur, solange sich der Held nicht bewegt
	active_slot.remove_status(&"chameleon")
	if terrain.stranded:
		bp_left = 0
	elif flees:
		leave_board(active_slot)
	_after_action(terrain.stranded)


func _remember(action: FightHeroSlot.Action, target: FightFigure) -> void:
	active_slot.last_action = action
	active_slot.last_target = target


## „Gegenstände“ (FIGHT 25): benutzen (3 BP, Gegenstand in der linken Hand) und das
## Inventar (Wechseln und Wegwerfen, statt der Original-Listen; KAMPF_UI.md 9b). Die Kosten stehen
## mit „BP“ in der rechten Spalte.
func _items_menu() -> void:
	var left: Item = active_slot.hero.body.get(FightHeroSlot.LEFT_HAND)
	var use_text := NltTexts.text("FIGHT", FIGHT_USE)
	if left != null:
		use_text = NltTexts.text("FIGHT", FIGHT_USE_ITEM) % left.item_name
	var entries := [
		{"text": _with_bp(use_text), "disabled": left == null},
		{"text": I18n.t(TEXT_INVENTORY)},
	]
	if FightLoot.is_active():
		var something := loot.anything_there()
		entries.append({"text": I18n.t(FightLoot.TEXT_PICK_UP), "disabled": not something,
			"tooltip": "" if something else I18n.t(FightLoot.TEXT_NOTHING_ANYWHERE)})
	match await _choose(NltTexts.text("FIGHT", FIGHT_ITEMS), entries):
		0:
			await _use_item()
		1:
			await _change_items()
		2:
			mode = Mode.PICK_UP
			_menu.hide()
			_show_target(_field_under_mouse())
		_:
			_show_menu()


## „Gegenstand aufheben“ (A125): das angeklickte Feld; die Phase geht weiter
func _click_pick_up(field: Vector2i) -> void:
	_clear_path()
	mode = Mode.BUSY
	await loot.pick(field)
	_refresh_active_hero()
	_show_menu()


## Einen Toten durchsuchen (`FightLoot`): das Inventar des Helden mit den Beuteplätzen; liefert, was liegen bleibt
func search_corpse(slot: FightHeroSlot, stacks: Array[ItemStack]) -> Array[ItemStack]:
	if Ui._scripted():
		var left: Array[ItemStack] = []
		for stack in stacks:
			stack.count -= GameState.rules.items.give(slot.hero, stack.item, stack.count)
			if stack.count > 0:
				left.append(stack)
		return left
	_open_inventory()
	_inventory.open_for_corpse(slot.hero, bp_left, stacks)
	await _inventory.closed
	bp_left = _inventory.fight_bp
	return _inventory.loot_left()


func _open_inventory() -> void:
	if _inventory == null:
		_inventory = CHARACTER_SCREEN.instantiate()
		_inventory.item_dropped.connect(func(item: Item, count: int) -> void: loot.drop(active_slot, item, count))
		add_child(_inventory)


## „Ggst. benutzen“ (KAMPF.md 15.3, 3 BP, beendet die Phase): benutzt wird der Gegenstand in
## der linken Hand. Wurfgegenstände brauchen ein Ziel (Reichweite 99, Sichtlinie); Heidekraut, das Sumpfrantzen- und das
## Noctrux-Dokument lehnt der Kampf ab (FIGHT 91); nicht benutzbare Gegenstände FIGHT 99; alles
## andere wirkt wie außerhalb des Kampfs (`ItemRules.use`), die Meldungen als Hinweis über dem
## Kampfbild (`UseWindows`).
func _use_item() -> void:
	var hero := active_slot.hero
	var item: Item = hero.body.get(FightHeroSlot.LEFT_HAND)
	if bp_left < USE_ITEM_BP:
		_notice(NltTexts.text("FIGHT", FIGHT_NO_BP) % hero.character_name)
		_show_menu()
		return
	if item == null:
		_notice(NltTexts.text("FIGHT", FIGHT_NOTHING_IN_LEFT_HAND))
		_show_menu()
		return
	if item.item_index in NOT_IN_FIGHT or brawl != null and item.item_index == SILVER_RING:
		_notice(NltTexts.text("FIGHT", FIGHT_NOT_NOW))
		_show_menu()
		return
	if GameState.rules.items.is_throwable(item) 			or item.item_index == NET and fight_kind == FightScene.Kind.FIRST_ENEMY_IDLE:
		mode = Mode.ITEM_TARGET
		_menu.hide()
		_show_target(_field_under_mouse())
		return
	if not item.usable:
		_notice(NltTexts.text("FIGHT", FIGHT_CANNOT_USE) % item.item_name)
		_show_menu()
		return
	mode = Mode.BUSY
	_menu.hide()
	bp_left -= USE_ITEM_BP
	active_slot.last_action = FightHeroSlot.Action.ITEM
	await GameState.rules.items.use(hero, FightHeroSlot.LEFT_HAND, "", UseWindows.new(self), true)
	active_slot.update_figure()
	_refresh_active_hero()
	_after_action(true)


## Fenster für „Ggst. benutzen“ (`ItemRules.use`): Meldungen als Hinweis über dem Kampfbild,
## Rückfragen wie sonst über `Ui`; Zaubergegenstände wirken über `CombatMagic` auf `target` (der Ring
## (silber) zielt wie ein Wurfgegenstand, sonst der Held selbst)
class UseWindows:
	var screen: FightScreen
	var target: FightFigure

	func _init(owner: FightScreen, item_target: FightFigure = null) -> void:
		screen = owner
		target = item_target

	func cast_item_spell(hero: Hero, spell_number: int) -> void:
		if not await screen.magic.cast_item(screen.active_slot, spell_number, target):
			await GameState.rules.magic.cast_from_item(hero, spell_number, self)

	func arrivals_text() -> String:
		return screen.magic.arrivals_text()

	func number(question: String, minimum: int, maximum: int) -> int:
		return await Ui.number(question, minimum, maximum)

	func message(text: String) -> void:
		screen._notice(text, 2.0)
		await screen.notice_read()

	func confirm(text: String) -> bool:
		return await Ui.confirm(text)

	func choose(title: String, options: Array) -> int:
		return await Ui.choose(title, options)


## Wurfgegenstand: Ziel angeklickt. Leeres Feld FIGHT 75, eigener Verbündeter FIGHT 83, keine
## Sichtlinie FIGHT 30; sonst Wurf: Schaden ohne RS bzw. AE-Verlust (`ItemRules.throw_effect`), der
## Gegenstand ist verbraucht.
func _click_item_target(field: Vector2i) -> void:
	_clear_path()
	field = _aimed_field(field)
	var hero := active_slot.hero
	var item: Item = hero.body.get(FightHeroSlot.LEFT_HAND)
	var target := _figure_at(field)
	var problem := ""
	if target == null or not target.is_alive():
		problem = NltTexts.text("FIGHT", FIGHT_EMPTY_FIELD)
	elif target is FightEnemy and target.fights_for_heroes() and not provokes(active_slot, target):
		problem = NltTexts.text("FIGHT", FIGHT_ON_YOUR_SIDE) % target.display_name()
	elif field != active_slot.cell and not battlefield.line_of_sight(active_slot.cell, field):
		problem = NltTexts.text("FIGHT", FIGHT_BLOCKED)
	if problem != "":
		_notice(problem)
		_show_menu()
		return
	mode = Mode.BUSY
	_menu.hide()
	bp_left -= USE_ITEM_BP
	active_slot.last_action = FightHeroSlot.Action.ITEM
	await active_slot.face_towards(field, turn_frame_duration)
	if item.item_index == SILVER_RING:
		# Der Ring (silber) steht in der Wurfliste, wirkt aber als Ignifaxius über `item_effect`
		await GameState.rules.items.use(hero, FightHeroSlot.LEFT_HAND, "", UseWindows.new(self, target), true)
		_refresh_active_hero()
		_after_action(true)
		return
	active_slot.perform(active_slot.ranged_animation(), action_fps)
	if item.item_index == NET:
		await _net_caught(target)
		_refresh_active_hero()
		_after_action(true)
		return
	var turns := provokes(active_slot, target)
	var effect := GameState.rules.items.throw_effect(item, target)
	hero.remove_one(FightHeroSlot.LEFT_HAND)
	if not effect.text.is_empty():
		_notice(effect.text, 2.0)
	if effect.damage > 0:
		var window: DiceWindow = %FirstDice
		%SecondDice.hide()
		window.open(item.item_name, true, active_slot.display_name())
		await window.show_result(I18n.t(TEXT_DAMAGE_RESULT) % effect.damage)
		var before := figure_state(target)
		target.take_damage(effect.damage)
		log_damage(target, effect.damage, before)
		await _hold(damage_hold_ms)
		_close_windows()
	else:
		await notice_read()
	if turns:
		await provoke(target)
	_refresh_active_hero()
	_after_action(true)


## Netz auf ein Ziel geworfen (Kampfart 3): das Netz ist verbraucht, das Tier verheddert sich (FIGHT 87). Mitnehmen:
## es verlässt den Kampf, die Gruppe bekommt die Sumpfrantze (326); totschlagen: es verlässt den Kampf, das Netz
## kommt zurück; laufenlassen: das Netz kommt zurück, der Kampf endet (wie Kampfart 6 als Sieg gewertet –
## Vermutung)
func _net_caught(target: FightFigure) -> void:
	var hero := active_slot.hero
	hero.remove_one(FightHeroSlot.LEFT_HAND)
	var options: Array = FIGHT_NET_OPTIONS.map(func(index: int) -> String: return NltTexts.text("FIGHT", index))
	var choice := -1
	while choice < 0:
		choice = await Ui.choose(NltTexts.text("FIGHT", FIGHT_NET_CAUGHT), options)
	match choice:
		0:
			leave_board(target)
			GameState.rules.items.give_group(GameState.active_heroes(), Database.item(SWAMP_RAT))
		1:
			leave_board(target)
			GameState.rules.items.give(hero, Database.item(NET))
		_:
			GameState.rules.items.give(hero, Database.item(NET))
			skeleton_peace = true


## Waffengift eines Treffers (Regel `CombatRules.weapon_poison`); liefert den Zusatzschaden
func _weapon_poison(slot: FightHeroSlot, target: FightFigure, damage: int) -> int:
	return GameState.rules.combat.weapon_poison(slot, target, damage)


## Kostenspalte „(3)“ als „(3 BP)“
static func _with_bp(text: String) -> String:
	var parts := text.split("~")
	if parts.size() < 2:
		return text
	return parts[0] + "~" + parts[1].replace(")", " " + I18n.t("BP") + ")")


## Inventar (Charakterbildschirm im Kampfmodus): Anlegen auf einen Körperplatz kostet 2 BP, Ablegen
## in den Rucksack 3 BP, ein Tausch 5 BP, jeweils mit Rückfrage; danach schließt sich das Inventar.
## Wegwerfen kostet 1 BP, das Inventar bleibt offen. Schließen ohne Änderung kostet nichts. Vorher
## braucht der Held mindestens 1 BP.
func _change_items() -> void:
	if bp_left < INVENTORY_MIN_BP:
		_notice(NltTexts.text("FIGHT", FIGHT_NO_BP) % active_slot.hero.character_name)
		_show_menu()
		return
	_open_inventory()
	_menu.hide()
	_inventory.open_for_fight(active_slot.hero, bp_left)
	await _inventory.closed
	bp_left = _inventory.fight_bp
	active_slot.update_figure()
	_show_actor(active_slot)
	_show_menu()


## „Waffe wechseln“ (2 BP, beendet die Phase nicht): Auswahl unter den Waffen im Rucksack
## und, wenn die rechte Hand belegt ist, einem leeren Platz („Bloße Hand“)
func _switch_weapon() -> void:
	var name_text := active_slot.hero.character_name
	if bp_left < SWITCH_WEAPON_BP:
		_notice(NltTexts.text("FIGHT", FIGHT_NO_BP) % name_text)
		return
	var choices := active_slot.weapon_choices()
	if choices.is_empty():
		_notice(NltTexts.text("FIGHT", FIGHT_NO_WEAPONS) % name_text)
		return
	var entries: Array = []
	for slot_name in choices:
		var item: Item = active_slot.hero.backpack.get(slot_name)
		entries.append({"text": _item_label(item)})
	var current: Item = active_slot.hero.body.get(FightHeroSlot.RIGHT_HAND)
	var index := await _choose(NltTexts.text("FIGHT", FIGHT_WHICH_WEAPON) % [name_text, _item_name(current)],
			entries)
	if index >= 0:
		bp_left -= SWITCH_WEAPON_BP
		active_slot.take_weapon(choices[index])
	_show_menu()


## Keine Munition in der linken Hand, aber im Rucksack (PT51): fragen und für `RELOAD_BP` nachladen bzw. melden, dass
## die BP nicht reichen. NONE = keine Munition im Rucksack (der Aufrufer meldet wie im Original)
func _offer_reload(slot: FightHeroSlot) -> Reload:
	if slot.backpack_ammo_slot().is_empty():
		return Reload.NONE
	var bolts := slot.ammo_index() == FightHeroSlot.BOLT
	var name_text := slot.hero.character_name
	if bp_left < RELOAD_BP:
		_notice(I18n.t(TEXT_RELOAD_BOLTS_NO_BP if bolts else TEXT_RELOAD_ARROWS_NO_BP) % [name_text, name_text])
		return Reload.REFUSED
	if not await Ui.confirm(I18n.t(TEXT_RELOAD_BOLTS if bolts else TEXT_RELOAD_ARROWS) % [name_text, RELOAD_BP]):
		return Reload.REFUSED
	slot.reload_ammo()
	bp_left -= RELOAD_BP
	slot.update_figure()
	return Reload.DONE


## Name eines Gegenstands; leer = Gegenstand 0 „Bloße Hand“ wie im Original
func _item_name(item: Item) -> String:
	if item != null:
		return item.item_name
	var bare_hand := Database.item(0)
	return bare_hand.item_name if bare_hand != null else ""


## Eintrag einer Gegenstandsliste: Name, bei zerbrochenen Waffen „zerbrochen“ (FIGHT 60)
func _item_label(item: Item) -> String:
	var text := _item_name(item)
	if item is Weapon and (item as Weapon).broken:
		text += " " + NltTexts.plain(NltTexts.text("FIGHT", FIGHT_BROKEN))
	return text


## „Sichern“: BP 0, Phase vorbei. Im Original wird daraus immer Abwarten ohne
## Paradebonus (A8 `guard_without_effect`); korrigiert ist es gleich Handlung 3 (+3 PA).
func _guard() -> void:
	bp_left = 0
	active_slot.last_action = FightHeroSlot.Action.WAIT if Settings.rules.guard_without_effect \
			else FightHeroSlot.Action.GUARD
	end_turn()


## „Alte Optionen“:
## - nach Abwarten oder Sichern: „%s wartet eine weitere Runde.“ (FIGHT 103), echtes Sichern
##   (Handlung 3, +3 PA), BP 0, Phase vorbei;
## - nach einem Angriff oder Zauber: dasselbe noch einmal auf dasselbe Ziel. Ist es tot (FIGHT 29),
##   auf der Flucht (102), nicht mehr in Reichweite (39) oder fehlen Munition (8/9) bzw. BP (17),
##   erscheint die Meldung, und der Held wartet ab (zurück ins Menü);
## - nach Bewegen: nichts.
func _old_options() -> void:
	var slot := active_slot
	var name_text := slot.hero.character_name
	match slot.last_action:
		FightHeroSlot.Action.WAIT, FightHeroSlot.Action.GUARD:
			_notice(NltTexts.text("FIGHT", FIGHT_WAITS_AGAIN) % name_text)
			slot.last_action = FightHeroSlot.Action.GUARD
			bp_left = 0
			end_turn()
			return
		FightHeroSlot.Action.MOVE:
			return
	var target := slot.last_target
	var problem := ""
	if target != null and (not target.is_alive() or target.fled or not target.visible):
		problem = NltTexts.text("FIGHT", FIGHT_NOT_DANGEROUS)
	elif target != null and target.has_status(&"fleeing"):
		problem = NltTexts.text("FIGHT", FIGHT_TARGET_FLEES) % target.display_name()
	elif slot.last_action == FightHeroSlot.Action.SPELL:
		var field := target.nearest_field(slot.cell) if target != null else slot.cell
		var check := magic.check_target(slot, slot.last_spell, target, field)
		if check != 0:
			problem = NltTexts.text("FIGHT", check)
		elif bp_left < magic.cast_bp():
			problem = NltTexts.text("FIGHT", FIGHT_NO_BP) % name_text
	elif slot.last_action == FightHeroSlot.Action.RANGED:
		var weapon := slot.ranged_weapon()
		var target_field := target.nearest_field(slot.cell)
		var delta := (target_field - slot.cell).abs()
		var reload := Reload.NONE
		if weapon != null and not slot.has_ammo():
			reload = await _offer_reload(slot)
		if reload == Reload.REFUSED:
			problem = " "   # die Meldung kam schon mit der Frage
		elif weapon == null or not slot.has_ammo():
			var crossbow := weapon != null and weapon.item_index in FightHeroSlot.CROSSBOWS
			problem = NltTexts.text("FIGHT", FIGHT_NO_BOLTS if crossbow else FIGHT_NO_ARROWS) % name_text
		elif delta.x + delta.y < 2 or delta == Vector2i.ONE or not battlefield.line_of_sight(slot.cell, target_field):
			problem = NltTexts.text("FIGHT", FIGHT_OUT_OF_POSITION)
	elif FightAI._adjacent_field(slot, target).x < 0:
		problem = NltTexts.text("FIGHT", FIGHT_OUT_OF_POSITION)
	if problem == "" and slot.last_action != FightHeroSlot.Action.SPELL and bp_left < ATTACK_BP:
		problem = NltTexts.text("FIGHT", FIGHT_NO_BP) % name_text
	if problem != "":
		if not problem.strip_edges().is_empty():
			_notice(problem)
		slot.last_action = FightHeroSlot.Action.WAIT
		_show_menu()
		return
	_menu.hide()
	match slot.last_action:
		FightHeroSlot.Action.SPELL:
			_spell = slot.last_spell
			await _cast(target, target.nearest_field(slot.cell) if target != null else slot.cell)
		FightHeroSlot.Action.RANGED:
			bp_left -= ATTACK_BP
			await ranged_attack(slot, target as FightEnemy, target.nearest_field(slot.cell))
			_after_action(true)
		FightHeroSlot.Action.MELEE:
			bp_left -= ATTACK_BP
			await melee(slot, target, FightAI._adjacent_field(slot, target))
			_after_action(true)


## „Heldenoptionen“ (FIGHT 94): „Werte prüfen“ (26) oder „Attackeart ändern“ (93); beides kostet
## nichts und beendet die Phase nicht
func _hero_options() -> void:
	var choice := await _choose(NltTexts.text("FIGHT", FIGHT_HERO_OPTIONS), [
			{"text": NltTexts.text("FIGHT", FIGHT_CHECK_VALUES)}, {"text": NltTexts.text("FIGHT", FIGHT_ATTACK_STYLE)}])
	if choice == 0:
		await _choose(_values_text(active_slot), [])
	elif choice == 1:
		var hero := active_slot.hero
		var current: int = STYLE_TEXTS[hero.attack_style]
		var styles := [Hero.AttackStyle.NORMAL, Hero.AttackStyle.AGGRESSIVE, Hero.AttackStyle.CAUTIOUS]
		var entries := styles.map(func(style: Hero.AttackStyle) -> Dictionary:
			return {"text": NltTexts.text("FIGHT", STYLE_TEXTS[style])})
		var index := await _choose(NltTexts.text("FIGHT", FIGHT_HOW_TO_ATTACK) % NltTexts.text("FIGHT", current),
				entries)
		if index >= 0:
			hero.attack_style = styles[index]
	_show_menu()


## „Werte prüfen“ (FIGHT 0): Name, Klasse und Stufe, AT/PA/RS, Waffe mit TP, LE, AE und
## ein Hinweis, wenn der Held verhext ist (FIGHT 61 „verflucht“; Gifte gibt es noch nicht)
func _values_text(slot: FightHeroSlot) -> String:
	var hero := slot.hero
	var damage := slot.damage_roll()
	# Waffe in der rechten Hand, auch eine Fernwaffe: TP aus ihrer Waffentabelle, der
	# KK-Zuschlag nur bei Nahkampfwaffen
	var weapon: Item = hero.body.get(FightHeroSlot.RIGHT_HAND)
	if weapon is Weapon:
		var w := weapon as Weapon
		damage = {"dice": w.damage_dice_w6, "bonus": w.damage_bonus + hero.druid_dagger_bonus()
				+ (0 if w.is_ranged() else maxi(0, slot.attribute("KK") - w.kk_threshold))}
	else:
		weapon = null
	var cursed := NltTexts.text("FIGHT", FIGHT_CURSED) if slot.has_status(&"bewitched") else ""
	return NltTexts.plain(NltTexts.text("FIGHT", FIGHT_VALUES) % [hero.character_name, hero.class_title(),
			hero.level, slot.attack_value(), slot.parry_value(), slot.armour_value(), _item_name(weapon),
			damage.dice + damage.bonus, damage.dice * 6 + damage.bonus, hero.life,
			hero.max_life, hero.astral_energy, hero.max_astral, "", cursed])


## Ja/Nein-Frage aus FIGHT.LTX im Popup-Fenster an der Stelle des Menüs
func _ask(text_index: int) -> bool:
	return await _ask_text(NltTexts.text("FIGHT", text_index))


func _ask_text(question: String) -> bool:
	if Ui._scripted():
		return await Ui.dialogs.confirm(question)
	var popup: PopupQuestion = POPUP_QUESTION.instantiate()
	_popup_at_menu(popup)
	var yes := await popup.ask_text(question)
	popup.queue_free()
	return yes


## Spalte Reichweite: „nah“ (Berührung), „fern“ (Fernzauber), „–“ ohne Ziel oder außerhalb des Kampfs
func _spell_range(spell: Spell) -> String:
	if spell.target == Spell.Target.NONE or not magic.usable_in_fight(spell):
		return TEXT_RANGE_NONE
	return I18n.t(TEXT_RANGE_FAR if spell.ranged else TEXT_RANGE_NEAR)


## Grund eines gesperrten Spruchs
func _spell_block_text(spell: Spell, reason: CombatMagic.Block) -> String:
	match reason:
		CombatMagic.Block.NOT_IN_FIGHT:
			return I18n.t(TEXT_SPELL_NOT_IN_FIGHT)
		CombatMagic.Block.NOT_ALLOWED:
			return I18n.t(TEXT_SPELL_NOT_ALLOWED)
		CombatMagic.Block.TOO_LOW:
			return I18n.t(TEXT_SPELL_TOO_LOW) % active_slot.spell_value(spell)
		CombatMagic.Block.NO_ASTRAL:
			return NltTexts.text("FIGHT", FIGHT_TOO_LITTLE_ASTRAL)
	return ""


## Grund eines gesperrten Zauberfelds: je vorkommendem Grund eine Zeile (nicht im Kampf, zu niedrig, zu wenig AE)
func _school_block_text(reasons: Array) -> String:
	var lines: PackedStringArray = []
	if reasons.all(func(reason: int) -> bool: return reason == CombatMagic.Block.NOT_IN_FIGHT):
		return I18n.t(TEXT_SCHOOL_NOT_IN_FIGHT)
	if CombatMagic.Block.TOO_LOW in reasons:
		lines.append(I18n.t(TEXT_SCHOOL_TOO_LOW) % active_slot.hero.character_name)
	if CombatMagic.Block.NO_ASTRAL in reasons:
		lines.append(NltTexts.text("FIGHT", FIGHT_TOO_LITTLE_ASTRAL))
	if CombatMagic.Block.NOT_ALLOWED in reasons:
		lines.append(I18n.t(TEXT_SPELL_NOT_ALLOWED))
	if CombatMagic.Block.NOT_IN_FIGHT in reasons:
		lines.append(I18n.t(TEXT_SCHOOL_REST_NOT_IN_FIGHT))
	return "\n".join(lines)


## Tooltip eines Spruchs in der Zauberliste: die konkrete Probe des Zaubernden (PT29), dann die Beschreibung
func _spell_tooltip(caster: FightFigure, spell: Spell) -> String:
	var text := magic.description(spell)
	# Blitz würfelt in DSA2 nicht (A101 an), modern mit Probe
	if spell.trio.is_empty() or (not spell.monster and spell.number in NO_PROBE_SPELLS
			and not magic.probed_lightning(spell)):
		return text
	var values: Array[String] = []
	for key: String in spell.trio:
		values.append(str(caster.attribute(key)))
	var probe := I18n.t(TEXT_SPELL_PROBE) % ["/".join(spell.trio), "/".join(values), caster.spell_value(spell)]
	if spell.uses_mr:
		probe += I18n.t(TEXT_SPELL_AGAINST_MR)
	# Probe zuerst, mit Leerzeile vor der Beschreibung (Playtest 20.12.2026)
	return probe if text.is_empty() else probe + "\n\n" + text


## Landschaft der Reise für die Dekoration (leer ohne Reise). Zur Laufzeit geladen: Ein fester Verweis auf
## `EventConditions` schlösse beim Laden der Autoloads einen Kreis.
func _travel_landscape() -> String:
	return load("res://events/event_conditions.gd").travel_landscape()
