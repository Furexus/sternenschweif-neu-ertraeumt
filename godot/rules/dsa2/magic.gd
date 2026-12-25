class_name MagicDSA2
extends MagicRules
## Magie außerhalb des Kampfs nach DSA2 (`docs/regeln/MAGIE.md`), Teil `magic` von `RulesetDSA2`:
## - Magie-Menü einer Rast (`spell_action`): Meditation, Zauber sprechen, für Magier der
##   Stabzauber.
## - Zauber sprechen (Auswahl): Spruch aus einer
##   der zwölf Gruppen, Ziel nach Zielart, Einsatzort; Vorab-Probe (außer bei eigener Probe), die
##   Wirkung (`_handlers`) und die AE nach dem Ergebnis (`spell_cost`).
## - Zauber aus Gegenständen (Handler der Gegenstände): keine Probe, keine AE.
## - Die AE-Ausgabe mit dem Magierstab (Regelvariante A16), auch für den Kampf.
## - Alchemie: `AlchemyDSA2`.
## Die Kampfwirkung der Sprüche steht in `CombatMagicDSA2`.

## Meditation: Magier brauchen nichts, alle anderen Magiekundigen eine Thonnysblüte; 1 AE, Probe
## MU/CH/KK; gelungen LE −(n + 3), AE +n, n so gekürzt, dass vor dem Abzug 8 LE bleiben
const THONNYS := 131
const MEDITATION_TRIO: PackedStringArray = ["MU", "CH", "KK"]
const MEDITATION_COST := 1
const MEDITATION_LIFE_KEPT := 8
const MEDITATION_LIFE_EXTRA := 3
## Stabzauber (je Stufe): Probe (Eigenschaftsnummern, `Character.ATTRIBUTES`),
## Zuschlag, AE, dauerhafter Verlust an AE-Maximum. Die Probe liest das zweite Byte doppelt (A17).
const STAFF_TABLE := [[1, 1, 2, 1, 21, 1], [1, 1, 2, 0, 23, 0], [1, 2, 2, 3, 19, 0], [1, 2, 2, 4, 27, 0]]
const STAFF_MAX := 4
const STAFF_SUCCESS_SECONDS := 5 * 3600
const STAFF_FAILURE_SECONDS := 2 * 3600
## Gelungener Stabzauber: 12 Stunden keine Regeneration im Schlaf (64800 Ticks)
const STAFF_REGENERATION_BLOCK := 12 * 3600
## Magierstab ab Stufe 4: Kosten über 2 werden um 2 billiger
const STAFF_DISCOUNT_LEVEL := 4
const STAFF_DISCOUNT := 2
## Unter dieser ZfW lässt sich ein Spruch nicht sprechen
const MIN_SPELL_VALUE := -5
## Klarum Purum: Kosten je Gift (Index `Hero.Poison`)
const POISON_CURE_COSTS: Array[int] = [0, 6, 5, 4, 5, 5, 4, 10, 12, 15]
## Dungeonnummern (`DUNGEONS.md`; `dungeon_number` der Ortsszene, G18.9): Transversalis geht nur in
## einem Dungeon, nicht in der Binge Ebene 2 und 7
const NO_TRANSVERSALIS: Array[int] = [10, 16]
const PHEX_TEMPLE := 5
const TRANSVERSALIS_COST := 20
## Schmelze: nur am Eisbrunnen der Ebene 1 des Tempels (Felder x 0–5, y 12–16; wirken an (3,13),
## (4,13), (2,14), (2,15))
const ICE_WELL_DUNGEON := 1
const ICE_WELL_AREA := Rect2i(0, 12, 6, 5)
const ICE_WELL_FIELDS: Array[Vector2i] = [Vector2i(3, 13), Vector2i(4, 13), Vector2i(2, 14), Vector2i(2, 15)]
## Animation des Destructibo: Pentagramm mit Kerzen
const DESTROY_ANIMATION := "ENTZAUB"
## Destructibo zerstört alles außer Persönlichem und den Waffen des Artherion
const INDESTRUCTIBLE: Array[int] = [255, 256]
## Untersuchen lassen: der Analüs gelingt mit so vielen Punkten
const IDENTIFY_POINTS := 99
## Odem Arcanum: diese beiden sind „offensichtlich magisch“
const OBVIOUSLY_MAGIC: Array[int] = [185, 184]
## Analüs: Gegenstand → [nötige Punkte, SPELLS-Text]; das Noctrux-Dokument verrät mehr,
## wenn der Zaubernde Verwandlung beenden kann
const ANALYSIS := {162: [2, 54], 165: [3, 56], 171: [4, 57], 245: [4, 57], 172: [3, 58], 173: [6, 59],
	174: [0, 60], 175: [6, 61], 178: [0, 62], 215: [3, 63], 216: [3, 64], 217: [4, 65], 158: [4, 66],
	159: [4, 67], 160: [4, 68], 161: [6, 69], 163: [2, 70], 188: [0, 71], 198: [15, 72], 183: [7, 73],
	199: [5, 74], 197: [5, 75], 223: [15, 76], 220: [5, 77], 218: [6, 78], 70: [2, 79], 264: [2, 31],
	265: [4, 32], 280: [0, 33], 286: [7, 146], 321: [8, 147], 323: [3, 148], 324: [3, 149],
	182: [5, 152], 185: [0, 153], 184: [0, 154], 322: [0, 155], 256: [2, 156], 255: [2, 157],
	196: [10, 158], 311: [10, 159], 313: [10, 159], 312: [10, 159], 251: [5, 175], 298: [5, 176],
	327: [5, 227], 336: [5, 228], 340: [5, 266]}
## Eigene Gegenstände (`Item.OWN_FIRST`): nötige Punkte und eigener Befund statt eines Textes aus SPELLS
const OWN_ANALYSIS := {  # TR
	400: [3, "Ein Kampfzauber liegt auf der Klinge: Sie schneidet tiefer als jede gewöhnliche und richtet 2 TP mehr an."],
	401: [4, "Alte Zwergenrunen, getränkt mit der Kraft der Esse: Die Axt richtet 1 TP mehr an, und wer sie führt, trifft und pariert besser (AT +1, PA +1)."],
	404: [3, "Der Armreif hat das Wissen seines Meisters bewahrt: Wer ihn trägt, denkt klarer (KL +1)."],
	406: [3, "Ein Elfenlied ist in die Glieder gewoben: Wer die Kette trägt, bewegt sich leichter und sicherer (GE +1)."],
	407: [3, "Auf der Münze liegt ein Segen des Phex: Wer sie trägt, hat flinkere Finger (FF +1)."],
	408: [4, "Der Kristall lauscht in die Zukunft, nur einen Herzschlag weit: Wer ihn trägt, ahnt Dinge früher als andere (IN +1)."],
	409: [4, "In dem Stein glüht ein Funke aus Ingerimms Esse: Wer die Kette trägt, wird stärker (KK +1)."],
	410: [3, "In dem Ring steckt die Geduld einer Lehrerin: Er erklärt es noch einmal, so oft es nötig ist (KL +1)."],
}
const NOCTRUX_DOCUMENT := 336
## Spruch 35 (Erschwernis nach Giftstufe, A89)
const KLARUM_PURUM := 35
const END_TRANSFORMATION := "Verwandlung"
## Nekropathia: eine der neun Botschaften
const NECROPATHIA_TEXTS: Array[int] = [44, 45, 46, 47, 48, 49, 50, 230, 231]
## Gegenstände der Zauber: Fackel, Laterne, Öl (brennend: `ItemsDSA2`); Abvenenum macht aus der
## schlechten Einbeere (310) die gute (309)
const SPOILED_BERRY := 310
const GOOD_BERRY := 309
## Zeiten der Zauberzustände (Ticks des Originals in Sekunden: 450 Ticks = 5 Minuten)
const MINUTE := 60
const FIVE_MINUTES := 300
const HOUR := 3600
## Zeitgeber für Silentium und Sturmgebrüll: 450 Ticks
const SILENTIUM_TICKS := 450
const SILENTIUM_SKILL := "Schleichen"
const SILENTIUM_BONUS := 10
const SILENTIUM_COST := 5
## Adleraug: Sinnesschärfe +7 für 540 Ticks (6 Minuten); Eigenschaft steigern: +2 für 2 Stunden;
## Arcano: MR +2 für eine Stunde
const EAGLE_EYE_SKILL := "Sinnesschaerfe"
const EAGLE_EYE_BONUS := 7
const EAGLE_EYE_SECONDS := 360
const RAISE_BONUS := 2
const RAISE_SECONDS := 2 * 3600
const ARCANO_BONUS := 2
## Die Sprüche, die einen toten Helden als Ziel annehmen: Balsam und Nekropathia
const DEAD_TARGET_SPELLS: Array[int] = [33, 59]

# --- A97 (Zusätzliche Talent- und Zauberproben, `docs/analyse/4_VORSCHLAEGE_ZAUBER.md`) ---------------------------------
## Z-16: unheilige Gegenstände, die Destructibo mit Gewinn vernichtet (Schwarze Statuette, Dämonenbuch, Kult-Dokument;
## das Mondsichelamulett 282 nicht, es ist seit A78 kein Frevelgut mehr)
const UNHOLY_ITEMS: Array[int] = [248, 318, 329]
const UNHOLY_AP := 75
const UNHOLY_FAVOUR := 200
## Die Schwarze Statuette öffnet Tür 175 im Tempel des Namenlosen (Ebene 1); solange die zu ist, braucht man sie noch
const STATUETTE := 248
const STATUETTE_MAP := "FINAL1"
const STATUETTE_DOOR := 175
## Z-22: Chamaeleoni und Dunkelheit wirken auch außerhalb des Kampfs
const CHAMAELEONI := 45
const DARKNESS := 80
## Z-23: Arcano außerhalb des Kampfs – eine Stunde MR +2 und Selbstbeherrschung +3 gegen Beherrschung in Ereignissen
const ARCANO := 61
const ARCANO_SKILL := "Selbstbeherrschung"
const ARCANO_SKILL_BONUS := 3
const OUTSIDE_FIGHT_EXTRA: Array[int] = [CHAMAELEONI, DARKNESS, ARCANO, ILLUSION_BANE]
## A97 modern (Z-13): Illusionen zerstören außerhalb des Kampfs – feste 5 AE; wo Illusionen stehen, folgt ein Ereignis
## (Karte → [Ereignisdatei, Ereignis]), sonst „keine Illusion“
const ILLUSION_BANE := 4
const ILLUSION_BANE_COST := 5
## Gast-NPC Praiodan (ein Vampir) und sein Entlarven per Illusionen zerstören aus dem Inventar
const PRAIODAN := 3
const PRAIODAN_UNMASKED: Array = ["dungeon_blutzinnen2.devt", "blut2.BZ2-Praiodan-Zauber"]  # NO_TRANSLATE
const ILLUSION_EVENTS := {"FINAL1": ["dungeon_namenloser1.devt", "final1.FN1-13-Bann"]}
const TEXT_NO_ILLUSION := "%s spricht die Formel, doch nichts flimmert, nichts verblasst. Hier ist alles echt."
## Verborgener Schalter `npc_secrets_hidden` aus (Z-14): Respondami oder Sensibar entlocken jedem Gast-NPC einmal ein
## Geheimnis (Merker, AP für den Zaubernden); Schlüssel npc_id
const NPC_SECRET_AP := 10
const TEXT_SECRET_THURAZZ := "Thurazz senkt den Blick. Stockend erzählt er, dass er seinen Stamm verlassen hat, weil er einen gefangenen Menschenjungen nicht töten wollte. Seither gilt er bei den Seinen als Verräter – und fürchtet jeden Ork mehr als jeden Menschen."
const TEXT_SECRET_INGRAMOSCH := "Ingramosch knurrt in seinen Bart: Er hat seiner Sippe geschworen, nicht ohne Ehre heimzukehren. Ohne den Salamanderstein, so glaubt er, ist er für sie gestorben."
const TEXT_SECRET_PRAIODAN := "Etwas stimmt nicht mit Praiodan. Er weicht dem Licht aus, seine Haut ist kalt, und als Ihr ihn drängt, zischt er nur: „Fragt nicht, was ich bin. Seid froh, dass ich auf Eurer Seite stehe.“ Ihr solltet ihn im Auge behalten."
const TEXT_SECRET_HELEN := "Helen gesteht leise, dass sie nicht weiß, wie lange sie im Eis gefangen war. Sie fürchtet, dass niemand mehr lebt, den sie kannte – und dass sie nirgends mehr hingehört."
const TEXT_SECRET_AGDAN := "Agdan wird bleich. In den Sümpfen hat er Dinge getan, um zu überleben, die er niemandem erzählen will. Und er hat Angst vor dem, was Meister Eolan von ihm verlangen wird."
const TEXT_SECRET_ANTHARON := "Antharon trägt einen versiegelten Brief bei sich, den er in Lowangen abgeben soll. Für wen, verrät er nicht – nur, dass er niemandem traut, der ihn danach fragt, Euch eingeschlossen."
const TEXT_SECRET_KORIMA := "Korima grinst schief: Gewiss, wer mehr zahlt, bekäme ihr Schwert. Aber so schlecht seid Ihr gar nicht – sie würde es sich zumindest zweimal überlegen."
const TEXT_SECRET_VINSALTER := "Der Vinsalter druckst herum und gibt schließlich zu, dass er die Akademie nie abgeschlossen hat: Man warf ihn hinaus, weil er Bücher aus der Bibliothek verkauft hatte."
const NPC_SECRETS := {
	1: [&"npc_thurazz_secret_told", TEXT_SECRET_THURAZZ],
	2: [&"npc_ingramosch_secret_told", TEXT_SECRET_INGRAMOSCH],
	3: [&"npc_praiodan_secret_told", TEXT_SECRET_PRAIODAN],
	4: [&"npc_helen_secret_told", TEXT_SECRET_HELEN],
	5: [&"npc_agdan_secret_told", TEXT_SECRET_AGDAN],
	6: [&"npc_antharon_secret_told", TEXT_SECRET_ANTHARON],
	7: [&"npc_korima_secret_told", TEXT_SECRET_KORIMA],
	8: [&"npc_vinsalter_secret_told", TEXT_SECRET_VINSALTER],
}
## A98 modern (Z-12): Exposami außerhalb des Kampfs – einen Tag lang (`ExposamiSense`), 4 AE
const EXPOSAMI := 41
const EXPOSAMI_COST := 4
## Die Sumpfrantze (verwandelter Mensch) im Gepäck
const SWAMP_RAT := 326
const TEXT_EXPOSAMI := "%s spricht die Formel, und die Welt füllt sich mit Lebensfunken: Mensch und Tier, Freund und Feind glimmen durch Stein und Dickicht. Einen Tag lang entgeht Euch kein lauerndes Leben."
const TEXT_EXPOSAMI_RAT := "Seltsam: Die Sumpfrantze in Eurem Gepäck leuchtet im Exposami viel zu hell für ein Tier – es ist das Leben eines Menschen."
## A97 modern (Z-05): Geister rufen – rastlose Seelen je Karte: Ereignisdatei, Ereignis, Merker „erschienen“
const GHOSTS := {
	"NATURE": ["dungeon_suempfe.devt", "suempfe.SU-Geist", &"suempfe_ghost_met"],
	"GASHOK": ["stadt_gashok.devt", "gashok.G-Geist", &"gashok_ghosts_met"],
	"BLUT1": ["dungeon_blutzinnen3.devt", "blut3.BZ3-Geist", &"blut3_dwarf_ghost_met"],
	"BLUT2": ["dungeon_blutzinnen3.devt", "blut3.BZ3-Geist", &"blut3_dwarf_ghost_met"],
	"BLUT3": ["dungeon_blutzinnen3.devt", "blut3.BZ3-Geist", &"blut3_dwarf_ghost_met"],
}
const CHAMAELEONI_SKILLS: Array[String] = ["Schleichen", "Verstecken"]
const CHAMAELEONI_BONUS := 5
const CHAMAELEONI_SECONDS := 600
const DARKNESS_BONUS := 3
## Dunkelheit hilft nur dort, wo Wachen patrouillieren: Blutzinnen und Finsterkoppen
const DARKNESS_MAPS: Array[String] = ["BLUT1", "BLUT2", "BLUT3", "FINSTER"]
## A97: Spurlos wirkt drei Tage (Zeitgeber); solange finden Verfolger und Orkpatrouillen die Gruppe nicht
const TRACKLESS := 30
## A97 (Z-09): Sturmgebrüll schützt die Gruppe einen Tag vor dem Wetter (3 AE): Reise und Mittag rechnen wie bei Sonnenschein
const STORM_SHIELD_COST := 3
const STORM_SHIELD_SECONDS := 24 * 3600
const TEXT_STORM_SHIELD := "Ein tiefes Grollen geht von %s aus, als antworte der Himmel selbst. Wind, Regen und Schnee weichen der Gruppe aus: Einen Tag lang kümmert Euch das Wetter nicht."
const TRACKLESS_TIMER := &"trackless"
const TRACKLESS_SECONDS := 3 * 24 * 3600
## A97: Odem Arcanum – 10 AP, wenn er einen magischen Gegenstand erstmals als magisch erkennt
const ODEM_AP := 10
const TEXT_TRACKLESS_DAYS := "Wo %s vorbeigegangen ist, glätten sich Gras und Erde, als wäre nie jemand hier gewesen. Drei Tage lang wird kein Verfolger die Spur der Gruppe finden."
const TEXT_ODEM_AP := "%s spürt die fremde Kraft deutlich (10 AP)."
const TEXT_UNHOLY_GOD := "Wem soll die Vernichtung geweiht sein?"
const TEXT_UNHOLY_DESTROYED := "Unter %ss Händen zerfällt %s zu schwarzem Staub. Ein kalter Hauch fährt durch den Raum, dann ist es still – als hätte die Welt erleichtert aufgeatmet. %s hat dieses Werk der Finsternis %s geweiht."
const TEXT_STATUETTE_NEEDED := "Die Statuette widersteht dem Zauber. Ein dunkles Ziehen geht von ihr aus, als wäre sie noch an ein Schloss im Tempel des Namenlosen gebunden – erst wenn es sich geöffnet hat, wird sie zerbrechen."
const TEXT_CHAMAELEONI := "%ss Haut und Kleidung nehmen die Farben der Umgebung an. Wer nicht genau hinsieht, übersieht %s – Schleichen und Verstecken fallen leichter (+5, 10 Minuten)."
const TEXT_DARKNESS := "Eine undurchdringliche Finsternis legt sich um die Gruppe. In den dunklen Gängen schleicht es sich so leichter an den Wachen vorbei (Schleichen +3, 5 Minuten)."
const TEXT_DARKNESS_USELESS := "Eine undurchdringliche Finsternis legt sich um die Gruppe – und verfliegt bald wieder. Hier gibt es niemanden, vor dem sie Euch verbergen müsste."

## SPELLS.LTX
const TEXT_SELF_REBELLION := 0
const TEXT_NOT_PETRIFIED_ANY_MORE := 4
const TEXT_NO_TRANSFORMATION := 5
const TEXT_ONLY_DUNGEON := 18
const TEXT_HOW_MUCH_LIFE := 19
const TEXT_NO_SELF_SALIVA := 20
const TEXT_NOT_POISONED := 21
const TEXT_POISON_CURED := 22
const TEXT_EAGLE_EYE := 24
const TEXT_RESTFUL := 51
const TEXT_NOTHING_SPECIAL := 52
const TEXT_MEDITATES := 53
const TEXT_ANALYSIS_FAILED := 55
const TEXT_DEAD_TARGET := 80
const TEXT_IS_MAGIC := 81
const TEXT_NOT_MAGIC := 82
const TEXT_FIRE_WARD := 102
const TEXT_HOW_LONG_INVISIBLE := 105
const TEXT_INVISIBLE := 106
const TEXT_WHAT_TO_LIGHT := 107
const TEXT_TORCH_LIT := 108
const TEXT_LIGHT := 110
const TEXT_SILENTIUM := 111
const TEXT_NOT_ON_SELF := 112
const TEXT_ALREADY_RAISED := 113
const TEXT_LANTERN_LIT := 119
const TEXT_NO_OIL := 120
const TEXT_NOTHING_TO_LIGHT := 121
const TEXT_TOO_LITTLE_ASTRAL := 140
const TEXT_FAILED := 141
const TEXT_MAGIC_ANYWAY := 150
const TEXT_OBVIOUSLY_MAGIC := 151
const TEXT_NOT_MAGIC_PLURAL := 174
const TEXT_BALSAM_DEAD := 179
const TEXT_NO_HEALING_NEEDED := 180
const TEXT_HEALED := 181
const TEXT_CANNOT_CAST := 182
const TEXT_NOT_SKILLED := 183
const TEXT_HOW_MUCH_ROBBED := 185
const TEXT_NO_PARTNER := 186
const TEXT_NO_SPIRITS := 187
const TEXT_HOW_WIDE_FIELD := 188
const TEXT_HOW_LONG_BRIDGE := 189
const TEXT_NOTHING_TO_FLOAT := 190
const TEXT_TRACKLESS := 191
const TEXT_HOW_LONG_ICE := 192
const TEXT_NO_THOUGHTS := 193
const TEXT_CHILD := 194
const TEXT_NO_WITCH := 195
const TEXT_NO_DEAD := 196
const TEXT_DOG := 197
const TEXT_USELESS_MAGIC := 198
const TEXT_BERRIES := 200
const TEXT_WIND := 201
const TEXT_NOTHING_TO_FREEZE := 203
const TEXT_NOTHING_TO_MELT := 204
const TEXT_CALM := 205
const TEXT_FIELD := 209
const TEXT_BRIDGE := 210
const TEXT_ALREADY_ICE := 212
const TEXT_ICE := 213
## Über Eis im Port (D4): ein Tag für alle Helden, feste Kosten
const ICE_WALK_SECONDS := 24 * 3600
const ICE_WALK_COST := 5
const ICE_WALK_FAILED_COST := 2
## Merker, den das Ablaufen von Über Eis setzt (Auslöser des Ereignisses `gemein.UeberEis-Ende`)
const ICE_WALK_FADING := &"port_ice_walk_fading"
const TEXT_ICE_PARTY := "%s zeichnet mit dem Finger eine Rune in die kalte Luft und murmelt die Formel. Ein feines Knistern läuft über die Stiefel der ganzen Gruppe, und für einen Augenblick glitzern Eiskristalle auf dem Leder. Bis morgen um diese Zeit findet jeder Fuß sicheren Halt – auf Schnee wie auf Eis."
const TEXT_ALREADY_CHILD := 215
const TEXT_ALREADY_FIRE_WARD := 220
const TEXT_HOW_LONG_WATER := 221
const TEXT_WATER := 222
const TEXT_ALREADY_INVISIBLE := 223
const TEXT_NO_BAD_FOOD := 224
const TEXT_ALREADY_SILENTIUM := 226
const TEXT_NOCTRUX := 228
const TEXT_BORON := 232
const TEXT_NO_ANIMAL := 235
const TEXT_NO_GHOST := 239
const TEXT_NOT_CURSED := 259
const TEXT_DESTROYED := 260
const TEXT_WONT_DESTROY := 261
const TEXT_ALREADY_DOG := 267
const TEXT_NOTHING_TO_OPEN := 268
const TEXT_MELTS := 269
const TEXT_CLAUDIBUS := 270
const TEXT_NO_CONCENTRATION := 271
const TEXT_STEP_BACK := 272
const TEXT_SENSIBAR := 272
const TEXT_RESPONDAMI := 280
const TEXT_NO_ROBBING := 289
const TEXT_ROBBED := 290
const TEXT_FULL_ASTRAL := 291
const TEXT_POLTERGEIST := 292
## Gruppenmerkmal „vom Poltergeist eingesperrt“ (Ereignisse PT16)
const POLTERGEIST_MARK := &"poltergeist"
const TEXT_PLURAL := 26
## GLOBLTXT
const GLOBL_ATTRIBUTE_NAMES := 308
const GLOBL_WHICH_MAGIC := 327
const GLOBL_MEDITATION := 328
const GLOBL_STAFF := 329
const GLOBL_CAST := 330
const GLOBL_NO_THONNYS := 331
const GLOBL_HOW_MUCH := 332
const GLOBL_NO_CONCENTRATION := 333
const GLOBL_STAFF_FULL := 335
const GLOBL_STAFF_DONE := 336
const GLOBL_STAFF_FAILED := 337
const GLOBL_GIFTED_ONLY := 338
const GLOBL_NO_ASTRAL := 340
const GLOBL_GROUP_UNAVAILABLE := 343
const GLOBL_FIGHT_ONLY := 344
const GLOBL_WHICH_SPELL := 346
const GLOBL_NOT_ABLE := 347
const GLOBL_NOT_SENSIBLE := 348
const GLOBL_ON_WHOM := 349
const GLOBL_FULL_ASTRAL := 435
## USE.LTX: „Bitte Gegenstand auswählen“
const USE_SELECT_ITEM := 93

var items: ItemsDSA2
var rest: RestRules
var alchemy_rules := AlchemyDSA2.new()
## Wirkung je Spruchnummer: bekommt den Zauberkontext, liefert das Ergebnis (`SUCCESS` …)
var _handlers := {}
## Die Fenster des laufenden Aufrufs
var _windows: Object = null


func _init(ruleset_dice: Dice, ruleset_checks: CheckRules, ruleset_conditions: ConditionRules,
		ruleset_items: ItemsDSA2, ruleset_rest: RestRules) -> void:
	super(ruleset_dice, ruleset_checks, ruleset_conditions)
	items = ruleset_items
	rest = ruleset_rest
	_handlers = {
		1: _break_control, 2: _destructibo, 5: _end_transformation, 13: _magic_robbery,
		ILLUSION_BANE: _illusion_bane, 14: _npc_answer.bind(TEXT_RESPONDAMI, TEXT_NO_PARTNER), 19: _banish_spirits,
		20: _call_ghost, 25: _weightless_field, 26: _rainbow_bridge,
		28: _without_effect.bind(TEXT_NOTHING_TO_OPEN), 29: _without_effect.bind(TEXT_NOTHING_TO_FLOAT),
		30: _trackless, 31: _transversalis, 32: _ice_walk, 33: _balsam, 34: _witch_saliva,
		35: _klarum_purum, 36: _restful_body, 37: _without_effect.bind(TEXT_NO_ANIMAL), 38: _eagle_eye,
		39: _analysis, EXPOSAMI: _exposami, 42: _odem_arcanum, 43: _penetrizzel,
		44: _npc_answer.bind(TEXT_SENSIBAR, TEXT_NO_THOUGHTS), 47: _child_form,
		58: _without_effect.bind(TEXT_NO_WITCH), 59: _necropathia, 60: _dog_form, 61: _arcano,
		63: _raise.bind("CH"), 64: _fire_ward, 65: _raise.bind("FF"), 66: _raise.bind("GE"),
		67: _raise.bind("IN"), 68: _raise.bind("KK"), 69: _raise.bind("KL"), 70: _raise.bind("MU"),
		71: _without_effect.bind(TEXT_USELESS_MAGIC), 74: _water_breathing, 75: _visibili,
		76: _abvenenum, 77: _aeolitus, 78: _burn, 79: _claudibus,
		81: _without_effect.bind(TEXT_NOTHING_TO_FREEZE), 82: _flim_flam, 83: _melt, 84: _silentium,
		85: _storm_roar, CHAMAELEONI: _chamaeleoni, DARKNESS: _darkness,
	}


# --- Magie-Menü ----------------------------------------------------------------------------------

## `spell_action`: Meditation, Zauber sprechen, für Magier der Stabzauber; nur der Stabzauber
## verbraucht die Rast (Herberge und Lager merken sich damit den Stabzauber)
func magic_menu(hero: Hero, ui: Object = null) -> bool:
	_windows = ui
	if not hero.is_spellcaster():
		await say(_globl(GLOBL_GIFTED_ONLY))
		return false
	var options := [_globl(GLOBL_MEDITATION), _globl(GLOBL_CAST)]
	if hero.hero_class == Hero.HeroClass.MAGE:
		options.append(_globl(GLOBL_STAFF))
	match await windows().choose(_globl(GLOBL_WHICH_MAGIC), options):
		0:
			await meditate(hero, ui)
		1:
			await cast_menu(hero, ui)
		2:
			return await enchant_staff(hero, ui)
	return false


func meditate(hero: Hero, ui: Object = null) -> bool:
	_windows = ui
	if hero.astral_energy >= hero.max_astral:
		await say(_globl(GLOBL_FULL_ASTRAL) % hero.character_name)
		return false
	var thonnys := ""
	if hero.hero_class != Hero.HeroClass.MAGE:
		thonnys = hero.slot_of(THONNYS)
		if thonnys.is_empty():
			await say(_globl(GLOBL_NO_THONNYS))
			return false
	var amount: int = await windows().number(_globl(GLOBL_HOW_MUCH), 0, hero.max_astral - hero.astral_energy)
	if amount == Ui.CANCELLED:
		return false
	if not thonnys.is_empty():
		hero.remove_one(thonnys)
	spend_astral(hero, MEDITATION_COST)
	if _reported_trio(hero, I18n.t("%s: Meditation") % hero.character_name, MEDITATION_TRIO, 0) < 1:
		await say(_globl(GLOBL_NO_CONCENTRATION) % hero.character_name)
		return true
	if hero.life <= amount + MEDITATION_LIFE_KEPT:
		amount = hero.life - MEDITATION_LIFE_KEPT
	# A104 modern: Bleibt bei wenig LE nichts umzuwandeln, kostet die Meditation keine LE (der Einsatz von 1 AE bleibt).
	# DSA2: Der Held verliert trotzdem LE und bekommt keine AE.
	if amount < 1 and not Settings.rules.meditation_low_life_loss:
		return true
	var messages: Array[String] = []
	conditions.damage(hero, amount + MEDITATION_LIFE_EXTRA, messages)
	_add_astral(hero, amount)
	if not messages.is_empty():
		await say("\n".join(PackedStringArray(messages)))
	return true


## Stabzauber (nur Magier, höchstens Stufe 4): Probe nach Tabelle; gelungen AE − Kosten, AE-Maximum −
## Verlust, nächste Stufe, 12 Stunden keine Regeneration, 5 Stunden; misslungen halbe Kosten,
## 2 Stunden
func enchant_staff(hero: Hero, ui: Object = null) -> bool:
	_windows = ui
	if hero.staff_spell >= STAFF_MAX:
		await say(_globl(GLOBL_STAFF_FULL))
		return false
	var row: Array = STAFF_TABLE[hero.staff_spell]
	if hero.astral_energy < row[4]:
		await say(_globl(GLOBL_NO_ASTRAL) % hero.character_name)
		return false
	var third: int = row[1] if Settings.rules.staff_probe_bug else row[2]
	var trio := PackedStringArray([Character.ATTRIBUTES[row[0]], Character.ATTRIBUTES[row[1]],
		Character.ATTRIBUTES[third]])
	if _reported_trio(hero, I18n.t("%s: Stabzauber") % hero.character_name, trio, row[3]) < 1:
		await say(_globl(GLOBL_STAFF_FAILED))
		@warning_ignore("integer_division")
		spend_astral(hero, row[4] / 2)
		World.clock.advance(STAFF_FAILURE_SECONDS)
		return true
	await say(_globl(GLOBL_STAFF_DONE) % (hero.staff_spell + 1))
	spend_astral(hero, row[4])
	hero.max_astral -= row[5]
	hero.astral_energy = mini(hero.astral_energy, hero.max_astral)
	hero.staff_spell += 1
	hero.regeneration_block_seconds = STAFF_REGENERATION_BLOCK
	World.clock.advance(STAFF_SUCCESS_SECONDS)
	return true


# --- Zauber sprechen -----------------------------------------------------------------------------

## Zauber sprechen: wer nicht zaubern kann, SPELLS 182; Spruch wählen; Zielart 1 (nur Gegner)
## geht nicht, 2 und 3 fragen nach einem Helden (Tote nur für Balsam und Nekropathia), sonst wirkt
## er auf den Zaubernden; Sprüche nur für den Kampf lehnt das Spiel ab
func cast_menu(hero: Hero, ui: Object = null) -> void:
	_windows = ui
	if not hero.is_spellcaster() or not hero.can_act():
		await say(spells_text(TEXT_CANNOT_CAST) % hero.character_name)
		return
	var spell := await _choose_spell(hero)
	if spell == null:
		return
	var target := hero
	match spell.target:
		Spell.Target.OPPONENTS:
			await say(_globl(GLOBL_NOT_SENSIBLE))
			return
		Spell.Target.OWN_SIDE, Spell.Target.ANY:
			target = await _choose_target(hero, DonkeyCare.donkey_of(hero) if spell.number in DonkeyCare.SPELLS else null)
			if target == null:
				return
			if target.dead and spell.number not in DEAD_TARGET_SPELLS:
				await say(spells_text(TEXT_DEAD_TARGET))
				return
	if not usable_outside_fight(spell):
		await say(_globl(GLOBL_FIGHT_ONLY))
		return
	await cast(hero, spell, target, ui)
	DonkeyCare.take_over(target)


## Außerhalb des Kampfs wirkbar? A97 modern (Z-22): auch Chamaeleoni und Dunkelheit
func usable_outside_fight(spell: Spell) -> bool:
	return spell.usage != Spell.Usage.FIGHT_ONLY \
		or (not Settings.rules.no_extra_probes and spell.number in OUTSIDE_FIGHT_EXTRA) \
		or (not spell.monster and spell.number == EXPOSAMI and not Settings.rules.exposami_without_effect)


## `event`: aus einem Ereignis (Engine `cast_spell`, A97): Gelingt der Spruch, erzählt das Ereignis die Wirkung selbst
## (keine Meldung des Spruchs), und Sprüche mit einem Ziel im Ereignis (Abvenenum) wirken dort statt im Gepäck.
## `event`: aus einem Ereignis (Engine `cast_spell`); gelungen erzählt das Ereignis die Wirkung. `event_cost` > 0 (A97):
## das Ereignis gibt die Wirkung vor – Probe (`modifier`), feste Kosten, misslungen die Hälfte – statt der Wirkung des
## Spruchs (z. B. die Regenbogenbrücke über die Schlucht, Motoricus am Hebel)
func cast(hero: Hero, spell: Spell, target: Hero = null, ui: Object = null, event := false, event_cost := 0,
		modifier := 0) -> int:
	_windows = ui
	var context := _context(hero, spell, target if target != null else hero, false)
	context.event = event
	context.event_cost = event_cost if event else 0
	context.modifier = modifier
	var result := await _spell_cast(context)
	if not event or not (result == SUCCESS or result > 0):
		await say(context.text)
	# A97 (Z-05, Z-13): ein gerufener Geist bzw. gebannte Illusionen erscheinen als Ereignis
	if not event and context.has("ghost"):
		var ghost: Array = context.ghost
		await EventBus.request(&"run_event", [EventCatalog.event_files().get(ghost[0]), ghost[1], hero])
	return result


func cast_from_item(hero: Hero, spell_number: int, ui: Object = null) -> void:
	_windows = ui
	var context := _context(hero, Database.spell_by_number(spell_number), hero, true)
	await _spell_cast(context)
	await say(context.text)


func _context(hero: Hero, spell: Spell, target: Hero, from_item: bool) -> Dictionary:
	return {"caster": hero, "target": target, "spell": spell, "item": from_item, "modifier": 0,
		"failed_cost": 0, "text": "", "event": false, "event_cost": 0}


## Spruch wirken: Voraussetzungen (nicht bei Gegenständen), Vorab-Probe außer bei eigener
## Probe, Wirkung, AE; ein misslungener Spruch ohne eigene Meldung meldet SPELLS 141. Außerhalb des
## Kampfs danach das Geräusch des Spruchs (`Fx.spell`), auch wenn er misslang
func _spell_cast(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var spell: Spell = context.spell
	if not context.item:
		if not hero.is_spellcaster() or not hero.can_act():
			context.text = spells_text(TEXT_CANNOT_CAST) % hero.character_name
			return ABORTED
		if hero.spell_value(spell.spell_name) < MIN_SPELL_VALUE:
			context.text = spells_text(TEXT_NOT_SKILLED) % hero.character_name
			return ABORTED
		if hero.astral_energy == 0 or (spell.cost() >= 0 and hero.astral_energy < spell.cost()) \
				or hero.astral_energy < context.event_cost:
			context.text = spells_text(TEXT_TOO_LITTLE_ASTRAL)
			return ABORTED
	var handler: Callable = _handlers.get(spell.number, Callable())
	if context.event_cost > 0:
		handler = _event_effect
		@warning_ignore("integer_division")
		context.failed_cost = context.event_cost / 2
	if not handler.is_valid():
		return ABORTED
	var result := FAILED
	if spell.number == KLARUM_PURUM and context.target is Hero:
		context.modifier += poison_cure_handicap(context.target)
	if spell.own_test or _probe(context):
		result = await handler.call(context)
	if result != ABORTED and not InputManager.is_open(InputManager.Context.FIGHT):
		await Audio.say_spell(spell.number, hero.uses_female_forms())   # CD-Fassung: der Zaubername
		Audio.play_fx(Fx.spell(spell.number))
	if (result == FAILED or result == FAILED_FREE) and context.text.is_empty():
		context.text = spells_text(TEXT_FAILED)
	var cost := spell_cost(hero, spell, result, context.failed_cost)
	if context.item and result != FAILED:
		cost = 0
	spend_astral(hero, cost)
	return result


## Probe des Spruchs, bei MR-Sprüchen mit der MR des Ziels; Zauber aus einem
## Gegenstand gelingen immer
func _probe(context: Dictionary) -> bool:
	if context.item:
		return true
	return _probe_points(context) > 0


func _probe_points(context: Dictionary) -> int:
	if context.item:
		return 99
	var spell: Spell = context.spell
	var target: Hero = context.target
	var target_mr := target.total_magic_resistance() if spell.uses_mr and target != null else 0
	return checks.spell(context.caster, spell, context.modifier, target_mr)


# --- Kosten --------------------------------------------------------------------------------------

## Kosten: gelungen die Tabellenkosten (variable: keine) bzw. das Ergebnis, mit dem Magierstab ab
## Stufe 4 je 2 weniger (bei Kosten über 2); misslungen `failed_cost` bzw. die halben Tabellenkosten
## (variable: W(5..10)), ohne Stab
## Probe ohne Talent und Spruch, die sich fürs Würfelprotokoll unter `title` meldet
func _reported_trio(hero: Hero, title: String, attributes: PackedStringArray, handicap: int) -> int:
	dice.start_recording()
	var result := checks.trio(hero, attributes, handicap)
	checks.probed.emit(title, dice.stop_recording(), result >= 1, result)
	return result


func spell_cost(hero: Hero, spell: Spell, result: int, failed_cost := 0) -> int:
	var cost := 0
	if result == SUCCESS:
		cost = maxi(spell.cost(), 0)
	elif result > 0:
		cost = result
	elif result == FAILED:
		if failed_cost > 0:
			return failed_cost
		@warning_ignore("integer_division")
		return spell.cost() / 2 if spell.cost() >= 0 else dice.about(I18n.t("Kosten des misslungenen Zaubers in AE")).between(5, 10)
	if hero != null and hero.staff_spell >= STAFF_DISCOUNT_LEVEL and cost > STAFF_DISCOUNT:
		cost -= STAFF_DISCOUNT
	return cost


## AE ausgeben: nur lebende Zauberkundige; ein Magier mit Stab ab Stufe 4 zahlt hier noch einmal
## 2 weniger (nie unter 0, Regelvariante A16)
func spend_astral(hero: Hero, amount: int) -> void:
	if hero.dead or amount <= 0 or not hero.is_spellcaster():
		return
	if Settings.rules.staff_double_discount and hero.hero_class == Hero.HeroClass.MAGE \
			and hero.staff_spell >= STAFF_DISCOUNT_LEVEL:
		amount = maxi(0, amount - STAFF_DISCOUNT)
	hero.change_astral(-amount)


## A89 modern (Forum E-10, wie im Regelwerk): Klarum Purum ist um die Stufe des stärksten Gifts erschwert
## (`HealingSkills.POISON_DIFFICULTY`: Shurinknolle 6 … Bannstaub 15); DSA2 bzw. ohne Gift: 0
static func poison_cure_handicap(hero: Hero) -> int:
	if Settings.rules.healing_arts_original or hero == null:
		return 0
	var strongest := 0
	for kind: int in hero.poisons:
		if hero.poisons[kind].active():
			strongest = maxi(strongest, HealingSkills.POISON_DIFFICULTY.get(kind, 0))
	return strongest


func poison_cure_cost(hero: Hero) -> int:
	var cost := 0
	for kind: int in hero.poisons:
		if hero.poisons[kind].active() and kind < POISON_CURE_COSTS.size():
			cost += POISON_CURE_COSTS[kind]
	return cost


func cure_poisons(hero: Hero) -> void:
	while conditions.cure_poison(hero):
		pass


## DSA2 fragt bis zu AE Punkte ab und zieht 2 je Punkt ab, die AE fallen dabei höchstens auf 0
## (Regelvariante A18); sonst muss das Doppelte da sein
func witch_saliva_allowed(points: int, astral: int) -> bool:
	return points <= astral if Settings.rules.witch_saliva_overdraw else 2 * points <= astral


# --- Alchemie ------------------------------------------------------------------------------------

func alchemy(hero: Hero, lodging: Lodging, ui: Object = null) -> bool:
	_windows = ui
	return await alchemy_rules.alchemy(self, hero, lodging)


func recipes(hero: Hero) -> Array[int]:
	return alchemy_rules.recipes(hero)


func brew(hero: Hero, recipe: int, aborted := false) -> String:
	return alchemy_rules.brew(self, hero, recipe, aborted)


# --- Wirkungen (MAGIE.md 2, KAMPF.md 14.3) -------------------------------------------------------

## Sprüche ohne Wirkung (der Merker dafür wird nie gesetzt, Abweichung D2): nur die Meldung, keine AE
## A97: Wirkung, die ein Ereignis vorgibt (`event_cost`): bei Sprüchen mit eigener Probe hier die Probe; gelungen die
## festen Kosten, den Rest erzählt das Ereignis
func _event_effect(context: Dictionary) -> int:
	if context.spell.own_test and not _probe(context):
		return FAILED
	return context.event_cost


## 20 Geister rufen: im Original ohne Wirkung (SPELLS 239). A97 modern (Z-05): im Sumpf des Vergessens, in Gashok und in
## den Blutzinnen erscheint einmal ein Geist (Ereignis nach dem Spruch, `GHOSTS`)
func _call_ghost(context: Dictionary) -> int:
	var ghost := ghost_here(context.caster)
	if ghost.is_empty():
		return _without_effect(context, TEXT_NO_GHOST)
	context.ghost = ghost
	return SUCCESS


## Der Geist am Ort des Helden, der noch nicht erschienen ist ([Datei, Ereignis, Merker]); leer = keiner (oder A97 aus)
func ghost_here(hero: Hero) -> Array:
	if Settings.rules.no_extra_probes:
		return []
	var ghost: Array = GHOSTS.get(_party(hero).map, [])
	if ghost.is_empty() or GameState.world.flag(ghost[2]) != 0 or EventCatalog.event_files().get(ghost[0]) == null:
		return []
	return ghost


func _without_effect(context: Dictionary, text: int) -> int:
	context.text = spells_text(text)
	return FAILED_FREE


## 1 Beherrschung brechen: nicht auf sich selbst; außerhalb des Kampfs ist niemand beherrscht
## (das setzt nur der Kampf)
func _break_control(context: Dictionary) -> int:
	if context.target == context.caster:
		context.text = spells_text(TEXT_SELF_REBELLION)
	else:
		context.text = spells_text(TEXT_NOT_CURSED) % context.target.character_name
	return ABORTED


## 2 Destructibo: zerstört einen gewählten Gegenstand (ganzer Stapel), Kosten W(5..50); Persönliches
## und die Waffen des Artherion verweigert der Held (dann ohne AE)
func _destructibo(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var slot := await items.choose_item(hero, NltTexts.text("USE", USE_SELECT_ITEM), windows())
	if slot.is_empty():
		return ABORTED
	var item := hero.item_at(slot)
	var plural := _plural(hero, slot)
	if item.personal or item.item_index in INDESTRUCTIBLE:
		context.text = spells_text(TEXT_WONT_DESTROY) % item.with_article(Item.Case.ACCUSATIVE, false, plural)
		return SUCCESS
	if is_unholy(item):
		return await _destroy_unholy(context, slot, item)
	hero.set_slot(slot, null)
	await windows().animation(DESTROY_ANIMATION)
	context.text = _capitalized(spells_text(TEXT_DESTROYED) % [item.with_article(Item.Case.NOMINATIVE,
		true, plural), spells_text(TEXT_PLURAL) if plural else ""])
	return dice.about(I18n.t("%s: Kosten des Zaubers in AE") % hero.character_name).between(5, 50)


## A97 modern (Z-16): ein unheiliger Gegenstand, den Destructibo mit Gewinn vernichtet
static func is_unholy(item: Item) -> bool:
	return item != null and not Settings.rules.no_extra_probes and item.item_index in UNHOLY_ITEMS


## Unheiliges vernichten: 75 AP für den Zaubernden, Praios oder Boron (Wahl) +200 Götterstimmung, Kosten wie sonst.
## Die Schwarze Statuette widersteht, solange die Tür, die sie öffnet, noch zu ist (ohne AE).
func _destroy_unholy(context: Dictionary, slot: String, item: Item) -> int:
	var hero: Hero = context.caster
	if item.item_index == STATUETTE and not _statuette_door_open():
		context.text = TranslationServer.translate(I18n.t(TEXT_STATUETTE_NEEDED))
		return ABORTED
	var gods := [TempleDSA2.God.PRAIOS, TempleDSA2.God.BORON]
	var choice: int = await windows().choose(TranslationServer.translate(I18n.t(TEXT_UNHOLY_GOD)),
		gods.map(func(number: int) -> String: return GameState.god_name(number)))
	var god: int = gods[maxi(choice, 0)]
	var name := item.with_article(Item.Case.NOMINATIVE, true)
	hero.set_slot(slot, null)
	await windows().animation(DESTROY_ANIMATION)
	hero.adventure_points += UNHOLY_AP
	GameState.world.change_favour(god, UNHOLY_FAVOUR)
	context.text = TranslationServer.translate(I18n.t(TEXT_UNHOLY_DESTROYED)) % [hero.character_name, name,
		hero.character_name, GameState.god_name(god)]
	return dice.about(I18n.t("%s: Kosten des Zaubers in AE") % hero.character_name).between(5, 50)


## Ist Tür 175 im Tempel des Namenlosen offen? Steht die Gruppe dort, gilt die Tür der geladenen Karte (Feldobjekt
## `Door_175`), sonst der Spielstand. Zustände wie `Door.State`: 1 entriegelt, 2 offen, 3 aufgebrochen.
func _statuette_door_open() -> bool:
	const OPEN_STATES: Array[int] = [1, 2, 3]
	var node_name := "Door_%d" % STATUETTE_DOOR
	var tree := Engine.get_main_loop() as SceneTree
	if GameState.active().map == STATUETTE_MAP and tree != null:
		for door in tree.root.find_children(node_name, "Node2D", true, false):
			if int(door.get("door_number")) == STATUETTE_DOOR:
				return int(door.get("state")) in OPEN_STATES
	var saved: Dictionary = GameState.location(STATUETTE_MAP).objects.get(node_name, {})
	return int(saved.get("state", 0)) in OPEN_STATES


## 5 Verwandlung beenden: löst eine Versteinerung, Kosten W10·5 (reichen die AE nicht, misslungen mit
## allen AE); andere Verwandlungen kennt der Port außerhalb des Kampfs nicht
func _end_transformation(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var target: Hero = context.target
	if not target.petrified:
		context.text = spells_text(TEXT_NO_TRANSFORMATION) % target.character_name
		return ABORTED
	var cost := dice.about(I18n.t("%s: Kosten des Zaubers in AE, mal 5") % hero.character_name).roll(10) * 5
	if hero.astral_energy < cost:
		context.failed_cost = hero.astral_energy
		return FAILED
	target.petrified = false
	context.text = spells_text(TEXT_NOT_PETRIFIED_ANY_MORE) % target.character_name
	return cost


## 13 Magischer Raub: einem anderen Helden mit mindestens 7 AE zwischen 7 und so vielen AE rauben, wie
## er hat und dem Zaubernden fehlen
func _magic_robbery(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var target: Hero = context.target
	if target == hero:
		context.text = spells_text(TEXT_NOT_ON_SELF)
		return ABORTED
	if target.astral_energy < 7:
		context.text = spells_text(TEXT_NO_ROBBING) % target.character_name
		return ABORTED
	if hero.astral_energy >= hero.max_astral:
		context.text = spells_text(TEXT_FULL_ASTRAL) % hero.character_name
		return ABORTED
	var most := mini(target.astral_energy, hero.max_astral - hero.astral_energy)
	var least := mini(7, most)
	var amount := await _number(spells_text(TEXT_HOW_MUCH_ROBBED) % [hero.character_name,
		target.character_name, least, most], least, most)
	if amount <= 0:
		return ABORTED
	spend_astral(target, amount)
	_add_astral(hero, amount)
	context.text = spells_text(TEXT_ROBBED) % [hero.character_name, amount, target.character_name]
	return SUCCESS


## 14 Respondami, 44 Sensibar: nur mit einem NPC in der Gruppe (dessen Text), sonst ohne AE
func _npc_answer(context: Dictionary, base_text: int, missing_text: int) -> int:
	var npc := _npc_in_group(context.caster)
	if npc == null:
		context.text = spells_text(missing_text)
		return FAILED_FREE
	context.text = spells_text(base_text + npc.npc_id)
	_npc_secret(context, npc)
	return SUCCESS


## Verborgener Schalter `npc_secrets_hidden` aus (Z-14): beim ersten Mal je NPC ein Geheimnis hinter der Antwort des
## Originals, AP für den Zaubernden
func _npc_secret(context: Dictionary, npc: Hero) -> void:
	var secret: Array = NPC_SECRETS.get(npc.npc_id, [])
	if Settings.rules.npc_secrets_hidden or Settings.rules.no_extra_probes or secret.is_empty() or GameState.world.flag(secret[0]) != 0:
		return
	GameState.world.set_flag(secret[0], 1)
	context.text += "\n\n" + I18n.t(secret[1])
	context.caster.adventure_points += NPC_SECRET_AP


## 4 Illusionen zerstören (A97 modern, Z-13): wo Illusionen stehen, bannt ein Ereignis sie (`context.ghost`), sonst
## bleibt der Spruch ohne Wirkung; feste Kosten
func _illusion_bane(context: Dictionary) -> int:
	var found: Array = ILLUSION_EVENTS.get(_party(context.caster).map, [])
	# A97 (Nutzerentscheidung 18.12.2026): mit Praiodan in der Gruppe fällt seine Maske, wo es auch ist
	if GameState.guest != null and GameState.guest.npc_id == PRAIODAN and GameState.guest in GameState.active_heroes():
		found = PRAIODAN_UNMASKED
	if found.is_empty() or EventCatalog.event_files().get(found[0]) == null:
		context.text = TranslationServer.translate(I18n.t(TEXT_NO_ILLUSION)) % context.caster.character_name
		return FAILED_FREE
	context.ghost = found
	return ILLUSION_BANE_COST


## 19 Geister bannen: tobt der Poltergeist im Phex-Tempel, ist er gebannt (ohne Meldung)
func _banish_spirits(context: Dictionary) -> int:
	if GameState.world.flag(&"phextempel_poltergeist_state") == 1:
		GameState.world.set_flag(&"phextempel_poltergeist_state", 3)
		return SUCCESS
	context.text = spells_text(TEXT_NO_SPIRITS)
	return FAILED_FREE


## 25 Nihilatio: Radius wählen (höchstens Stufe und AE/5, das Kleinere; A105 DSA2: das Größere), eigene Probe,
## 5 AE je Schritt; der Wert wird nie gelesen (D3)
func _weightless_field(context: Dictionary) -> int:
	var hero: Hero = context.caster
	@warning_ignore("integer_division")
	var by_astral: int = hero.astral_energy / 5
	var most := maxi(hero.level, by_astral) if Settings.rules.weightless_field_overoffer else mini(hero.level, by_astral)
	var steps := await _number(spells_text(TEXT_HOW_WIDE_FIELD) % [hero.character_name, most], 0, most)
	if steps <= 0:
		return ABORTED
	if not _probe(context):
		@warning_ignore("integer_division")
		context.failed_cost = steps * 5 / 2
		return FAILED
	context.text = NltTexts.fill("SPELLS", TEXT_FIELD, [hero.character_name, steps * 2], {1: hero})
	return steps * 5


## 26 Solidirid: Länge wählen (höchstens AE/2), eigene Probe, 2 AE je Schritt; ohne Wirkung (D3)
func _rainbow_bridge(context: Dictionary) -> int:
	var hero: Hero = context.caster
	@warning_ignore("integer_division")
	var most := hero.astral_energy / 2
	var steps := await _number(spells_text(TEXT_HOW_LONG_BRIDGE) % [hero.character_name, most], 0, most)
	if steps <= 0:
		return ABORTED
	if not _probe(context):
		context.failed_cost = steps
		return FAILED
	context.text = spells_text(TEXT_BRIDGE) % [hero.character_name, steps]
	return steps * 2


## 30 Spurlos: nur die Meldung
## A97 (Z-11): drei Tage lang findet kein Verfolger die Spur (Zeitgeber `TRACKLESS_TIMER`, Abfrage in den Ereignissen und
## bei den Verfolgern des Salamandersteins)
## A106 modern: erst eine Zauberprobe (IN/GE/GE), misslungen die halben AE. DSA2: gelingt immer
func _trackless(context: Dictionary) -> int:
	if not Settings.rules.trackless_no_probe and not _probe(context):
		return FAILED
	context.text = spells_text(TEXT_TRACKLESS) % context.caster.character_name
	if not Settings.rules.no_extra_probes:
		World.timers.start_timer(TRACKLESS_TIMER, Clock.ticks(TRACKLESS_SECONDS))
		context.text = TranslationServer.translate(I18n.t(TEXT_TRACKLESS_DAYS)) % context.caster.character_name
	return SUCCESS


## Wirkt Spurlos gerade (A97)?
static func trackless() -> bool:
	return not Settings.rules.no_extra_probes and World.timers.is_running(TRACKLESS_TIMER)


## 31 Transversalis: nur in einem Dungeon, nicht solange der Poltergeist tobt und die Gruppe in den Phex-Tempel
## einsperrt (`Party.marks.poltergeist`); 20 AE. Die Gruppe steht wieder am Eingang des Orts; in der Binge Ebene 2 und 7
## gelingt das nicht, kostet aber die 20 AE (F12)
func _transversalis(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var dungeon: int = MapLoader.info(_party(hero).map).dungeon_number
	if dungeon == 0:
		context.text = spells_text(TEXT_ONLY_DUNGEON)
		return ABORTED
	# Gruppe vom Poltergeist eingesperrt und `phextempel_poltergeist_state` = 1
	if _party(hero).marks.get(POLTERGEIST_MARK, false) and GameState.world.flag(&"phextempel_poltergeist_state") == 1:
		context.text = spells_text(TEXT_POLTERGEIST)
		return ABORTED
	if hero.astral_energy < TRANSVERSALIS_COST:
		return FAILED
	if dungeon in NO_TRANSVERSALIS:
		context.text = spells_text(TEXT_NO_CONCENTRATION) % hero.character_name
		return TRANSVERSALIS_COST
	EventBus.party_to_entrance.emit()
	return TRANSVERSALIS_COST


## 32 Über Eis – bewusste Abweichung (Nutzerentscheidung 27.11.2026, ABWEICHUNGEN_DSA2.md D4): Im Original wählt man Minuten
## (Kosten (n/5)·3 + 5) und setzt einen Zustand, den niemand liest. Hier wirkt der Zauber einen Tag lang auf alle Helden der
## Gruppe, als trügen sie Schneeschuhe (Schneewehen, Schuhwerk auf der Reise) und als könnten sie über Eis gehen (vereiste
## Stellen, Schalter A48). Feste Kosten 5 AE, misslungen 2; eigene Probe zusätzlich zur Vorab-Probe wie im Original. Wirkt er
## schon auf alle, nicht doppelt (SPELLS 212); sonst frischt er die Dauer auf. Läuft er ab, meldet das Ereignis
## `gemein.UeberEis-Ende` (Merker `ICE_WALK_FADING`), dass er nachlässt, und bietet an, ihn zu erneuern.
func _ice_walk(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var members := _members(hero)
	if members.all(func(member: Hero) -> bool: return member.has_spell_state(TimedEffect.Kind.ICE_WALK)):
		context.text = spells_text(TEXT_ALREADY_ICE) % hero.character_name
		return ABORTED
	if not _probe(context):
		context.failed_cost = ICE_WALK_FAILED_COST
		return FAILED
	for member in members:
		var running: Array = member.timed_effects.filter(func(effect: TimedEffect) -> bool:
			return effect.kind == TimedEffect.Kind.ICE_WALK)
		if running.is_empty():
			_effect(member, TimedEffect.Kind.ICE_WALK, "", 1, ICE_WALK_SECONDS)
		else:
			for effect: TimedEffect in running:
				effect.seconds_left = ICE_WALK_SECONDS
	context.text = TranslationServer.translate(I18n.t(TEXT_ICE_PARTY)) % hero.character_name
	return ICE_WALK_COST


## 33 Balsam: LE wählen (1 … AE), Kosten = LE, mindestens 7, höchstens die fehlende LE; reichen die
## AE nicht, so viel sie hergeben; eigene Probe. Nicht für Tote.
func _balsam(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var target: Hero = context.target
	if target.dead:
		context.text = spells_text(TEXT_BALSAM_DEAD)
		return ABORTED
	Ui.next_number_preset = hero.astral_energy   # Vorgabe die ganze AE (Playtest PT12)
	var points := await _number(spells_text(TEXT_HOW_MUCH_LIFE) % [hero.character_name,
		target.character_name], 1, hero.astral_energy)
	var missing := target.missing_life()
	if points <= 0 or missing == 0:
		if missing == 0:
			context.text = spells_text(TEXT_NO_HEALING_NEEDED) % target.character_name
		return ABORTED
	var cost := points
	if points < 7:
		cost = 7
	elif missing < points:
		cost = missing
		points = missing
	if hero.astral_energy < cost:
		cost = hero.astral_energy
		points = cost
	if not _probe(context):
		@warning_ignore("integer_division")
		context.failed_cost = cost / 2
		return FAILED
	conditions.heal(target, points)
	context.text = spells_text(TEXT_HEALED) % target.character_name
	return cost


## 34 Hexenspeichel: nicht auf sich selbst; LE wählen, 2 AE je Punkt (höchstens die fehlende LE);
## eigene Probe
func _witch_saliva(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var target: Hero = context.target
	if target == hero:
		context.text = spells_text(TEXT_NO_SELF_SALIVA) % hero.character_name
		return ABORTED
	@warning_ignore("integer_division")
	var most := hero.astral_energy if Settings.rules.witch_saliva_overdraw else hero.astral_energy / 2
	var points := await _number(spells_text(TEXT_HOW_MUCH_LIFE) % [hero.character_name,
		target.character_name], 0, most)
	if points <= 0:
		return ABORTED
	var missing := target.missing_life()
	if missing == 0:
		context.text = spells_text(TEXT_NO_HEALING_NEEDED) % target.character_name
		return ABORTED
	var cost := 2 * mini(points, missing)
	if not _probe(context):
		@warning_ignore("integer_division")
		context.failed_cost = cost / 2
		return FAILED
	@warning_ignore("integer_division")
	conditions.heal(target, cost / 2)
	context.text = spells_text(TEXT_HEALED) % target.character_name
	return cost


## 35 Klarum Purum: heilt alle Gifte; kostet je Gift, reichen die AE nicht, misslungen
func _klarum_purum(context: Dictionary) -> int:
	var target: Hero = context.target
	var cost := poison_cure_cost(target)
	if cost == 0:
		context.text = spells_text(TEXT_NOT_POISONED) % target.character_name
		return ABORTED
	if context.caster.astral_energy < cost:
		@warning_ignore("integer_division")
		context.failed_cost = cost / 2
		return FAILED
	cure_poisons(target)
	context.text = spells_text(TEXT_POISON_CURED) % target.character_name
	return cost


## 36 Ruhe Körper: die nächsten Nächte ruhig (10)
func _restful_body(context: Dictionary) -> int:
	context.target.restful_nights = 10
	context.text = spells_text(TEXT_RESTFUL) % context.target.character_name
	return SUCCESS


## 38 Adleraug: Sinnesschärfe +7 für 6 Minuten
func _eagle_eye(context: Dictionary) -> int:
	_effect(context.caster, TimedEffect.Kind.TALENT, EAGLE_EYE_SKILL, EAGLE_EYE_BONUS, EAGLE_EYE_SECONDS)
	context.text = spells_text(TEXT_EAGLE_EYE) % context.caster.character_name
	return SUCCESS


## 39 Analüs: Gegenstand wählen, eigene Probe; die Übrigen Punkte entscheiden, ob die Wirkung erkannt
## wird; sonst „nichts Besonderes“ bzw. „magisch, aber nichts zu erkennen“
func _analysis(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var slot := await items.choose_item(hero, NltTexts.text("USE", USE_SELECT_ITEM), windows())
	if slot.is_empty():
		return ABORTED
	var item := hero.item_at(slot)
	var points := _probe_points(context)
	if not checks.succeeded(points, true):
		context.text = spells_text(TEXT_MEDITATES) % [hero.character_name, spells_text(TEXT_ANALYSIS_FAILED)]
		return FAILED
	context.text = spells_text(TEXT_MEDITATES) % [hero.character_name, _analysis_finding(item, points, hero)]
	if reveals_effect(item, points):
		_mark_effect_known(items.own(hero, slot))
	return SUCCESS


## Erkennt ein Analüs mit `points` übrigen Punkten die Wirkung von `item`? (A87: danach steht sie beim Ansehen)
static func reveals_effect(item: Item, points: int) -> bool:
	var entry: Array = ANALYSIS.get(item.item_index, OWN_ANALYSIS.get(item.item_index, []))
	return not entry.is_empty() and points >= entry[0]


## Wirkung erkannt (A87); ein magischer Gegenstand gilt damit auch als magisch erkannt
static func _mark_effect_known(item: Item) -> void:
	item.effect_known = true
	if item.magic:
		item.magic_known = true


## Befund des Analüs mit `points` übrigen Punkten; das Noctrux-Dokument verrät mehr, wenn `hero` den Zauber
## Verwandlung beenden gut genug kann
func _analysis_finding(item: Item, points: int, hero: Hero = null) -> String:
	var finding := spells_text(TEXT_MAGIC_ANYWAY if item.magic else TEXT_NOTHING_SPECIAL)
	if OWN_ANALYSIS.has(item.item_index):
		var own: Array = OWN_ANALYSIS[item.item_index]
		finding = spells_text(TEXT_ANALYSIS_FAILED) if points < own[0] else I18n.t(own[1])
	elif ANALYSIS.has(item.item_index):
		var entry: Array = ANALYSIS[item.item_index]
		if points < entry[0]:
			finding = spells_text(TEXT_ANALYSIS_FAILED)
		else:
			finding = spells_text(entry[1])
			if item.item_index == NOCTRUX_DOCUMENT and hero != null \
					and hero.spell_value(END_TRANSFORMATION) > MIN_SPELL_VALUE:
				finding = spells_text(TEXT_NOCTRUX)
	return finding


## Untersuchen lassen (Analüs mit fest 99 Punkten)
func identify(item: Item) -> String:
	return _analysis_finding(item, IDENTIFY_POINTS)


## 42 Odem Arcanum: ist der Gegenstand magisch?
func _odem_arcanum(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var slot := await items.choose_item(hero, NltTexts.text("USE", USE_SELECT_ITEM), windows())
	if slot.is_empty():
		return ABORTED
	var item := hero.item_at(slot)
	var plural := _plural(hero, slot)
	var first_time := item.magic and not item.magic_known
	if first_time:
		items.own(hero, slot).magic_known = true   # Platz-Bit 7: beim Anschauen steht „(magisch)“
	if not item.magic:
		context.text = spells_text(TEXT_NOT_MAGIC_PLURAL if plural else TEXT_NOT_MAGIC) \
			% item.with_article(Item.Case.NOMINATIVE, true, plural)
	elif item.item_index in OBVIOUSLY_MAGIC:
		context.text = spells_text(TEXT_OBVIOUSLY_MAGIC)
	else:
		context.text = _capitalized(spells_text(TEXT_IS_MAGIC) % item.with_article(Item.Case.NOMINATIVE, true))
	# A97 (Z-17): erstmals als magisch erkannt – 10 AP (einmal je Gegenstand: danach ist er als magisch bekannt)
	if first_time and not Settings.rules.no_extra_probes:
		hero.adventure_points += ODEM_AP
		context.text += "\n" + TranslationServer.translate(I18n.t(TEXT_ODEM_AP)) % hero.character_name
	return SUCCESS


## 43 Penetrizzel: deckt die Automap 5 × 5 Felder um die Gruppe auf (auch durch Wände)
func _penetrizzel(context: Dictionary) -> int:
	var party := _party(context.caster)
	var revealed := GameState.location(party.map).revealed
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var field := party.field + Vector2i(dx, dy)
			if field.x >= 0 and field.y >= 0:
				revealed[field] = true
	return SUCCESS


## 47 Harmlos: Kindgestalt für Stufe·5 Minuten; nicht doppelt
func _child_form(context: Dictionary) -> int:
	var hero: Hero = context.caster
	if hero.has_spell_state(TimedEffect.Kind.CHILD_FORM):
		context.text = spells_text(TEXT_ALREADY_CHILD) % hero.character_name
		return ABORTED
	_effect(hero, TimedEffect.Kind.CHILD_FORM, "", 1, hero.level * FIVE_MINUTES)
	context.text = NltTexts.fill("SPELLS", TEXT_CHILD, [hero.character_name, hero.level * 5], {1: hero})
	return SUCCESS


## 59 Nekropathia: Botschaft eines toten Helden der Gruppe (eine von neun); ohne Toten ohne AE
func _necropathia(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var dead: Hero = null
	for other in GameState.group_of(hero):
		if other != null and other.dead:
			dead = other
			break
	if dead == null:
		context.text = spells_text(TEXT_NO_DEAD)
		return FAILED_FREE
	context.text = spells_text(TEXT_BORON) % [hero.character_name, dead.genitive_name(),
		spells_text(NECROPATHIA_TEXTS[dice.about(Dice.UNLOGGED).roll(NECROPATHIA_TEXTS.size()) - 1])]
	return SUCCESS


## 60 Adler, Wolf: Hundegestalt für Stufe·5 Minuten; nicht doppelt
func _dog_form(context: Dictionary) -> int:
	var hero: Hero = context.caster
	if hero.has_spell_state(TimedEffect.Kind.DOG_FORM):
		context.text = spells_text(TEXT_ALREADY_DOG) % hero.character_name
		return ABORTED
	_effect(hero, TimedEffect.Kind.DOG_FORM, "", 1, hero.level * FIVE_MINUTES)
	context.text = spells_text(TEXT_DOG) % [hero.character_name, hero.level * 5]
	return SUCCESS


## 61 Arcano (außerhalb des Kampfs nur aus dem roten Ring): MR +2 für eine Stunde, ohne Meldung
func _arcano(context: Dictionary) -> int:
	_effect(context.target, TimedEffect.Kind.MAGIC_RESISTANCE, "", ARCANO_BONUS, HOUR)
	if not Settings.rules.no_extra_probes:
		_effect(context.target, TimedEffect.Kind.TALENT, ARCANO_SKILL, ARCANO_SKILL_BONUS, HOUR)
	return SUCCESS


## 63, 65–70 Eigenschaft steigern: nicht auf sich selbst; +2 für zwei Stunden. Ist die Eigenschaft
## schon erhöht, nur die Meldung – die AE sind trotzdem weg (F14).
func _raise(context: Dictionary, key: String) -> int:
	var target: Hero = context.target
	if target == context.caster:
		context.text = spells_text(TEXT_NOT_ON_SELF)
		return ABORTED
	if target.attribute_mods.get(key, 0) > 0:
		context.text = spells_text(TEXT_ALREADY_RAISED) % [target.character_name,
			_globl(GLOBL_ATTRIBUTE_NAMES + Character.ATTRIBUTES.find(key))]
		return SUCCESS
	_effect(target, TimedEffect.Kind.ATTRIBUTE, key, RAISE_BONUS, RAISE_SECONDS)
	return SUCCESS


## 64 Feuerbann: Feuerschaden halbiert für Stufe·5 Minuten; nicht doppelt
func _fire_ward(context: Dictionary) -> int:
	var hero: Hero = context.caster
	if hero.has_spell_state(TimedEffect.Kind.FIRE_WARD):
		context.text = spells_text(TEXT_ALREADY_FIRE_WARD) % hero.character_name
		return ABORTED
	_effect(hero, TimedEffect.Kind.FIRE_WARD, "", 1, hero.level * FIVE_MINUTES)
	context.text = spells_text(TEXT_FIRE_WARD) % hero.character_name
	return SUCCESS


## 74 In See und Fluss: die Gruppe atmet unter Wasser. Minuten wählen (höchstens AE·10/(7·Helden)),
## mindestens 5, eigene Probe; Kosten (n/5)·7·Helden/2
func _water_breathing(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var heroes := _members(hero).size()
	@warning_ignore("integer_division")
	if hero.astral_energy < heroes * 7 / 2:
		context.text = spells_text(TEXT_TOO_LITTLE_ASTRAL)
		return ABORTED
	@warning_ignore("integer_division")
	var most := hero.astral_energy * 10 / (heroes * 7)
	var minutes := await _number(spells_text(TEXT_HOW_LONG_WATER) % most, 0, most)
	if minutes <= 0:
		return ABORTED
	minutes = maxi(minutes, 5)
	@warning_ignore("integer_division")
	var cost := minutes / 5 * heroes * 7
	if not _probe(context):
		@warning_ignore("integer_division")
		context.failed_cost = cost / 4
		return FAILED
	for member in _members(hero):
		_effect(member, TimedEffect.Kind.WATER_BREATHING, "", 1, minutes * MINUTE)
	context.text = spells_text(TEXT_WATER) % minutes
	@warning_ignore("integer_division")
	return cost / 2


## 75 Visibili: unsichtbar für n Spielrunden (n · 5 Minuten), 5 AE je Spielrunde, eigene Probe;
## nicht doppelt
func _visibili(context: Dictionary) -> int:
	var hero: Hero = context.caster
	if hero.has_spell_state(TimedEffect.Kind.INVISIBLE):
		context.text = spells_text(TEXT_ALREADY_INVISIBLE) % hero.character_name
		return ABORTED
	var rounds := await _number(spells_text(TEXT_HOW_LONG_INVISIBLE) % hero.character_name, 0, 99)
	if rounds <= 0:
		return ABORTED
	if hero.astral_energy < rounds * 5:
		context.text = spells_text(TEXT_TOO_LITTLE_ASTRAL)
		return ABORTED
	if not _probe(context):
		@warning_ignore("integer_division")
		context.failed_cost = rounds * 5 / 2
		return FAILED
	_effect(hero, TimedEffect.Kind.INVISIBLE, "", 1, rounds * FIVE_MINUTES)
	context.text = NltTexts.fill("SPELLS", TEXT_INVISIBLE, [hero.character_name, hero.pronoun()], {1: hero, 2: hero})
	return rounds * 5


## 76 Abvenenum: jede schlechte Einbeere (310) des Zaubernden wird gut (309); ohne sie 2 AE
func _abvenenum(context: Dictionary) -> int:
	var hero: Hero = context.caster
	if context.event:   # A97: im Ereignis reinigt er, was das Ereignis meint (Vorräte, Wasser)
		return SUCCESS
	var slot := hero.slot_of(SPOILED_BERRY)
	if slot.is_empty():
		context.text = spells_text(TEXT_NO_BAD_FOOD) % hero.character_name
		return 2
	while not slot.is_empty():
		hero.set_slot(slot, Database.item(GOOD_BERRY), hero.count_at(slot))
		slot = hero.slot_of(SPOILED_BERRY)
	context.text = spells_text(TEXT_BERRIES) % hero.character_name
	return SUCCESS


## 77 Aeolitus: nur die Meldung
func _aeolitus(context: Dictionary) -> int:
	context.text = spells_text(TEXT_WIND) % context.caster.character_name
	return SUCCESS


## 78 Brenne: entzündet eine Fackel bzw. eine Laterne (braucht Öl, die Flasche bleibt); bei beiden
## wird gefragt; eigene Probe, Kosten W20 (misslungen die Hälfte)
func _burn(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var torch := hero.slot_of(ItemsDSA2.TORCH)
	var lantern := hero.slot_of(ItemsDSA2.LANTERN)
	if torch.is_empty() and lantern.is_empty():
		context.text = spells_text(TEXT_NOTHING_TO_LIGHT) % hero.character_name
		return FAILED_FREE
	if not torch.is_empty() and not lantern.is_empty():
		var choice: int = await windows().choose(spells_text(TEXT_WHAT_TO_LIGHT) % hero.character_name,
			[Database.item(ItemsDSA2.TORCH).item_name, Database.item(ItemsDSA2.LANTERN).item_name])
		if choice < 0:
			return ABORTED
		if choice == 0:
			lantern = ""
		else:
			torch = ""
	var oil := ""
	if torch.is_empty():
		oil = hero.slot_of(ItemsDSA2.OIL)
		if oil.is_empty():
			context.text = spells_text(TEXT_NO_OIL) % hero.character_name
			return FAILED_FREE
	if not _probe(context):
		@warning_ignore("integer_division")
		context.failed_cost = dice.about(I18n.t("%s: Kosten des Zaubers in AE") % hero.character_name).roll(20) / 2
		return FAILED
	if not torch.is_empty():
		items.set_burning(hero, torch, ItemsDSA2.BURNING_TORCH, ItemsDSA2.TORCH_QUARTERS)
		context.text = spells_text(TEXT_TORCH_LIT) % hero.character_name
	else:
		items.set_burning(hero, lantern, ItemsDSA2.BURNING_LANTERN, ItemsDSA2.LANTERN_QUARTERS)
		hero.remove_one(oil)
		hero.add_to_backpack(Database.item(ItemsDSA2.BRONZE_BOTTLE))
		context.text = spells_text(TEXT_LANTERN_LIT) % hero.character_name
	return dice.about(I18n.t("%s: Kosten des Zaubers in AE") % hero.character_name).roll(20)


## 79 Claudibus: an Türen nur im Türmenü (`DoorLock`). A97 (CL-1, Nutzerwunsch 22.12.2026): im Dungeon-Lager versiegelt
## er die Nacht (`WorldState.camp_sealed`, `CampMode.sleep`): kein Vorfall, auch ohne Wache. Nicht auf der letzten Ebene
## des Tempels, dort lauert das Ende.
const CAMP_SEAL_COST := 7
## `Party.building` im Dungeon-Lager (`CampMode.DUNGEON_CAMP_BUILDING`; direkt verwiesen entstünde ein Ladekreis)
const DUNGEON_CAMP := 10
const NO_CAMP_SEAL_MAP := "FINAL3"
const TEXT_CAMP_SEALED := "%s schreitet einmal rund um das Lager und murmelt dabei vor sich hin. Am Ende knackt es leise, als schnappten ringsum hundert kleine Riegel zu. Heute Nacht kommt hier niemand herein. (Ihr könnt ruhig schlafen, auch ohne Wache.)"
const TEXT_CAMP_SEAL_FAILED := "%s murmelt, es knackt vielversprechend, und dann fällt alles, was eben noch verschlossen war, hörbar wieder auf. Darunter ein Rucksack."
const TEXT_CAMP_ALREADY_SEALED := "Das Lager ist schon versiegelt. Noch fester als zu geht nicht."
const TEXT_CAMP_SEAL_REFUSED := "Hier unten nimmt der Fels den Zauber nicht an. Es fühlt sich an, als hielte jemand von der anderen Seite die Tür offen."


func _claudibus(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var party := _party(hero)
	if Settings.rules.no_extra_probes or party.building != DUNGEON_CAMP:
		context.text = spells_text(TEXT_CLAUDIBUS)
		return ABORTED
	if party.map == NO_CAMP_SEAL_MAP:
		context.text = I18n.t(TEXT_CAMP_SEAL_REFUSED)
		return ABORTED
	if GameState.world.camp_sealed:
		context.text = I18n.t(TEXT_CAMP_ALREADY_SEALED)
		return ABORTED
	if hero.astral_energy < CAMP_SEAL_COST:
		context.text = spells_text(TEXT_TOO_LITTLE_ASTRAL)
		return ABORTED
	if not _probe(context):
		@warning_ignore("integer_division")
		context.failed_cost = CAMP_SEAL_COST / 2
		context.text = I18n.t(TEXT_CAMP_SEAL_FAILED) % hero.character_name
		return FAILED
	GameState.world.camp_sealed = true
	context.text = I18n.t(TEXT_CAMP_SEALED) % hero.character_name
	return CAMP_SEAL_COST


## 82 Flim Flam: Licht für (Stufe + 3) Stunden
func _flim_flam(context: Dictionary) -> int:
	var hero: Hero = context.caster
	_effect(hero, TimedEffect.Kind.LIGHT, "", 1, (hero.level + 3) * HOUR)
	context.text = spells_text(TEXT_LIGHT)
	return SUCCESS


## 83 Schmelze: nur am Eisbrunnen (Ebene 1 des Tempels), eigene Probe, Kosten W10 + 10; der Brunnen
## taut (Merker `final1_ice_well_state`). Daneben, aber zu nah am Becken, SPELLS 272.
func _melt(context: Dictionary) -> int:
	var hero: Hero = context.caster
	var party := _party(hero)
	if MapLoader.info(party.map).dungeon_number != ICE_WELL_DUNGEON or not ICE_WELL_AREA.has_point(party.field):
		context.text = spells_text(TEXT_NOTHING_TO_MELT)
		return FAILED_FREE
	if party.field not in ICE_WELL_FIELDS:
		context.text = spells_text(TEXT_STEP_BACK)
		return SUCCESS
	if not _probe(context):
		@warning_ignore("integer_division")
		context.failed_cost = (dice.about(I18n.t("%s: Kosten des Zaubers in AE") % hero.character_name).sum(1, 10, 10)) / 2
		return FAILED
	GameState.world.set_flag(&"final1_ice_well_state", 1)
	context.text = spells_text(TEXT_MELTS) % [hero.character_name, hero.pronoun()]
	return dice.about(I18n.t("%s: Kosten des Zaubers in AE") % hero.character_name).sum(1, 10, 10)


## 84 Silentium: die Gruppe schleicht 5 Minuten mit +10; solange (Zeitgeber) nicht noch einmal
func _silentium(context: Dictionary) -> int:
	if World.timers.is_running(TimerSystem.SILENTIUM):
		context.text = spells_text(TEXT_ALREADY_SILENTIUM)
		return FAILED_FREE
	for member in _members(context.caster):
		_effect(member, TimedEffect.Kind.TALENT, SILENTIUM_SKILL, SILENTIUM_BONUS, FIVE_MINUTES)
	World.timers.start_timer(TimerSystem.SILENTIUM, SILENTIUM_TICKS)
	context.text = spells_text(TEXT_SILENTIUM)
	return SILENTIUM_COST


## 45 Chamaeleoni außerhalb des Kampfs (A97, Z-22): Schleichen und Verstecken +5 für 10 Minuten
func _chamaeleoni(context: Dictionary) -> int:
	var hero: Hero = context.caster
	for skill in CHAMAELEONI_SKILLS:
		_effect(hero, TimedEffect.Kind.TALENT, skill, CHAMAELEONI_BONUS, CHAMAELEONI_SECONDS)
	context.text = TranslationServer.translate(I18n.t(TEXT_CHAMAELEONI)) % [hero.character_name, hero.character_name]
	return SUCCESS


## 80 Dunkelheit außerhalb des Kampfs (A97, Z-22): in den Blutzinnen und in Finsterkoppen Schleichen +3 für die Gruppe,
## 5 Minuten; anderswo verpufft er (Kosten wie gelungen)
func _darkness(context: Dictionary) -> int:
	var hero: Hero = context.caster
	if _party(hero).map not in DARKNESS_MAPS:
		context.text = TranslationServer.translate(I18n.t(TEXT_DARKNESS_USELESS))
		return SUCCESS
	for member in _members(hero):
		_effect(member, TimedEffect.Kind.TALENT, SILENTIUM_SKILL, DARKNESS_BONUS, FIVE_MINUTES)
	context.text = TranslationServer.translate(I18n.t(TEXT_DARKNESS))
	return SUCCESS


## 41 Exposami (A98 modern, außerhalb des Kampfs nur so sprechbar): einen Tag lang spürt die Gruppe lebende Wesen
## (`ExposamiSense`: Hinterhalte, Kampfrunde, Gegnerwellen, Gefangene); 4 AE. Die Sumpfrantze verrät sich als Mensch.
func _exposami(context: Dictionary) -> int:
	World.timers.start_timer(ExposamiSense.TIMER, Clock.ticks(ExposamiSense.SECONDS))
	var text: String = TranslationServer.translate(I18n.t(TEXT_EXPOSAMI)) % context.caster.character_name
	if GameState.active_heroes().any(func(hero: Hero) -> bool: return hero.has_item(SWAMP_RAT)):
		text += "\n\n" + I18n.t(TEXT_EXPOSAMI_RAT)
	context.text = text
	return EXPOSAMI_COST


## 85 Sturmgebrüll: setzt nur einen Zeitgeber, den niemand liest (D3); mit A97 schützt er einen Tag vor dem Wetter
## (3 AE, `WeatherSystem.felt_level`)
func _storm_roar(context: Dictionary) -> int:
	if not Settings.rules.no_extra_probes:
		World.timers.start_timer(TimerSystem.STORM_ROAR, Clock.ticks(STORM_SHIELD_SECONDS))
		context.text = TranslationServer.translate(I18n.t(TEXT_STORM_SHIELD)) % context.caster.character_name
		return STORM_SHIELD_COST
	World.timers.start_timer(TimerSystem.STORM_ROAR, SILENTIUM_TICKS)
	context.text = spells_text(TEXT_CALM)
	return SUCCESS



# --- Hilfen --------------------------------------------------------------------------------------

## Sprüche, die außerhalb des Kampfs nur in Ereignissen etwas bewirken (dort bietet das Ereignis sie an); aus dem
## Magie-Menü gesprochen melden sie nur „hier nicht sinnvoll“: Foramen, Motoricus, Tiere heilen, Hexenblick, Mutabili,
## Erstarre
const EVENT_ONLY_SPELLS: Array[int] = [28, 29, 37, 58, 71, 81]


## Steht der Spruch in der Spruchwahl des Magie-Menüs? Nutzerentscheidung 18.12.2026: nur Sprüche, die außerhalb des
## Kampfs eine Wirkung haben können (nicht nur im Kampf, nicht nur auf Gegner, nicht nur in Ereignissen)
func listed_outside_fight(spell: Spell) -> bool:
	return not spell.monster and usable_outside_fight(spell) and spell.target != Spell.Target.OPPONENTS \
		and spell.number not in EVENT_ONLY_SPELLS and _handlers.has(spell.number)


## Tooltip eines gesperrten Spruchs (derselbe Text wie im Kampf); %d = ZfW
const TEXT_SPELL_TOO_LOW := "ZfW %d: Sprechen lässt sich ein Zauber erst ab ZfW −5."  # TR


## Spruchwahl: erst die Gruppe (Zauberfeld), nur Gruppen mit einem Spruch, der außerhalb des Kampfs wirkt
## (`listed_outside_fight`), und nur diese Sprüche; ohne einen mit mindestens ZfW −5 GLOBL 343, dann der Spruch (mit
## seiner Beschreibung als Tooltip); zu schwach: GLOBL 347. Im Fenster sind solche Gruppen und Sprüche gleich gesperrt
## (dunkel), der Tooltip nennt den Grund (Playtest 20.12.2026)
func _choose_spell(hero: Hero) -> Spell:
	var schools: Array[String] = []
	for spell in Database.spells():
		if listed_outside_fight(spell) and spell.school not in schools:
			schools.append(spell.school)
	var able := func(spell: Spell) -> bool: return hero.spell_value(spell.spell_name) >= MIN_SPELL_VALUE
	var school: int
	if windows().get_script() == Dialogs:
		var locked: Array = []
		var reasons := {}
		for i in schools.size():
			if not Database.spells().any(func(spell: Spell) -> bool:
					return listed_outside_fight(spell) and spell.school == schools[i] and able.call(spell)):
				locked.append(i)
				reasons[i] = _globl(GLOBL_GROUP_UNAVAILABLE) % hero.character_name
		school = await windows().choose(_globl(GLOBL_WHICH_SPELL), schools.map(SkillListPage.school_title), locked,
			reasons)
	else:
		school = await windows().choose(_globl(GLOBL_WHICH_SPELL), schools.map(SkillListPage.school_title))
	if school < 0:
		return null
	var in_school := Database.spells().filter(func(spell: Spell) -> bool:
		return listed_outside_fight(spell) and spell.school == schools[school])
	if not in_school.any(func(spell: Spell) -> bool: return hero.spell_value(spell.spell_name) >= MIN_SPELL_VALUE):
		await say(_globl(GLOBL_GROUP_UNAVAILABLE) % hero.character_name)
		return null
	var names: Array = in_school.map(func(spell: Spell) -> String:
		return "%s (%d)" % [SkillListPage.display_name(spell.spell_name, false), hero.spell_value(spell.spell_name)])
	var tooltips := {}
	var too_low: Array = []
	for i in in_school.size():
		var spell: Spell = in_school[i]
		tooltips[i] = Database.spell_description(spell.number)
		if not able.call(spell):
			too_low.append(i)
			tooltips[i] = I18n.t(TEXT_SPELL_TOO_LOW) % hero.spell_value(spell.spell_name) + "\n\n" + tooltips[i]
	var index: int
	if windows().get_script() == Dialogs:
		index = await windows().choose(SkillListPage.school_title(schools[school]), names, too_low, tooltips)
	else:
		index = await windows().choose(SkillListPage.school_title(schools[school]), names)
	if index < 0:
		return null
	var chosen: Spell = in_school[index]
	if hero.spell_value(chosen.spell_name) < MIN_SPELL_VALUE:
		await say(_globl(GLOBL_NOT_ABLE) % hero.character_name)
		return null
	return chosen


## Ziel aus der Gruppe (GLOBL 349); null = Abbruch
func _choose_target(hero: Hero, donkey: PackDonkey = null) -> Hero:
	var candidates: Array[Hero] = []
	for other in GameState.group_of(hero):
		if other != null:
			candidates.append(other)
	if donkey != null:
		candidates.append(DonkeyCare.patient(donkey))
	var names: Array = candidates.map(func(other: Hero) -> String: return other.character_name)
	var index: int = await windows().choose(_globl(GLOBL_ON_WHOM), names)
	return candidates[index] if index >= 0 else null


## Zahl wählen; Abbruch = -1
func _number(question: String, minimum: int, maximum: int) -> int:
	var value: int = await windows().number(question, minimum, maximum)
	Ui.next_number_preset = Ui.CANCELLED   # gilt nur für diese Frage, auch wenn sie nicht über `Ui.number` lief
	return -1 if value == Ui.CANCELLED else value


func _effect(hero: Hero, kind: TimedEffect.Kind, key: String, value: int, seconds: int) -> void:
	var messages: Array[String] = []
	conditions.add_effect(hero, kind, key, value, seconds, messages)


## `add_ae`: nur lebende Zauberkundige, höchstens bis zum Maximum
func _add_astral(hero: Hero, amount: int) -> void:
	if amount > 0 and not hero.dead and hero.is_spellcaster():
		hero.change_astral(amount)


## Mehrzahl beim Namen: ein Stapel aus mehreren Stück oder ein Name in der Mehrzahl
func _plural(hero: Hero, slot: String) -> bool:
	var item := hero.item_at(slot)
	return (item.stackable and hero.count_at(slot) > 1) or item.is_plural_name()


func _npc_in_group(hero: Hero) -> Hero:
	for other in GameState.group_of(hero):
		if other != null and other.npc_id != 0:
			return other
	return null


func _members(hero: Hero) -> Array[Hero]:
	var result: Array[Hero] = []
	for other in GameState.group_of(hero):
		if other != null and not other.dead:
			result.append(other)
	return result


func _party(hero: Hero) -> Party:
	if hero.group >= 1 and hero.group <= GameState.groups.size():
		return GameState.groups[hero.group - 1]
	return GameState.active()


func _capitalized(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Meldung im aktuellen Fenster (leer: keine)
func say(text: String) -> void:
	if not text.is_empty():
		await windows().message(text)


func windows() -> Object:
	return _windows if _windows != null else Ui.dialogs


func spells_text(index: int) -> String:
	return NltTexts.text("SPELLS", index).replace("^", NltTexts.NO_BREAK_SPACE)


func _globl(index: int) -> String:
	return NltTexts.text("GLOBLTXT", index).replace("^", NltTexts.NO_BREAK_SPACE)
