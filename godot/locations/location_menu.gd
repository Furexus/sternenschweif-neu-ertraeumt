class_name LocationMenu
extends Node
## Stadt- bzw. Dungeon-Optionen der 3D-Ansicht (G4.4):
## sieben Icons in den HUD-Sockeln, dieselben Punkte als Liste „Stadt-Optionen“ bzw. „Dungeon-Optionen“ per
## Rechtsklick in die 3D-Ansicht (GLOBLTXT 427/434, Punkte 428–433, 436):
## Gruppe aufteilen (Icon 12), Gruppen vereinen (15, grau 45), Nächste Gruppe (29, grau 68), Automap (39),
## Magie anwenden (11), Lager aufschlagen (65, grau 47), Disk-Optionen (40).
## Grau wie im Original: Vereinen nur mit einer anderen Gruppe am selben Ort (`GameState.same_place`),
## Wechseln nur mit mehr als einer Gruppe. Teilen, Vereinen und Wechseln: `GroupChoices` (G5.6). Das Lager hängt am
## Modell des Standfelds (`camp_allowed`); das Lager in Stadt und Dungeon ist `CampMode` (G5.7).

enum Option { SPLIT, MERGE, NEXT_GROUP, AUTOMAP, MAGIC, CAMP, DISK }

const ICONS := {Option.SPLIT: 12, Option.MERGE: 15, Option.NEXT_GROUP: 29, Option.AUTOMAP: 39, Option.MAGIC: 11,
	Option.CAMP: 65, Option.DISK: 40}
## Ausgegraute Icons, wenn der Punkt gerade nicht geht
const GREY_ICONS := {Option.MERGE: 45, Option.NEXT_GROUP: 68, Option.CAMP: 47}
## GLOBLTXT: Titel Stadt bzw. Dungeon, Punkte in der Reihenfolge von `Option`
const TEXT_TOWN := 427
const TEXT_DUNGEON := 434
const TEXT_OPTIONS: Array[int] = [428, 430, 429, 431, 432, 433, 436]
## CAMP.LTX „Wer soll zaubern?“, INN.LTX „nur für magisch Begabte“
const TEXT_WHICH_MAGIC := 32
## Tooltip eines gesperrten Helden in „Wer will zaubern?“; %s = Name
const TEXT_NO_MAGIC := "%s ist der Magie nicht mächtig."  # TR
const TEXT_GIFTED_ONLY := 27
## Lager gesperrt nach dem Modell des Standfelds. Das Original vergleicht Byte 0 der Objektschicht, die rohe
## Modellnummer (Modell-ID − 1, nicht die Kachelnummer; geprüft 31.10.2026):
## Städte: Modell 3 = Wasser, außer in Finsterkoppen (dort ist 3 die Taverne); Kvirasim 0x17, Gashok und
## Tjolmar 0x14 = Barriere
const CAMP_TOWN_MODELS := ["WATER.3D"]
const CAMP_TOWN_EXCEPTION := "FINSTER"
const CAMP_TOWN_EXTRA := {"KVIRASIM": ["BARRIER.3D"], "GASHOK": ["BARRIER.3D"], "TJOLMAR": ["BARRIER.3D"]}
## Dungeons: im Sumpf (Dungeon 4) nur auf Modell 0/2 (trockener Boden), nicht in
## Binge Ebene 5 (Dungeon 13) auf dem Bach (11) und nicht im vollen Becken (BINGE6B, Dungeon 15) auf Wasser und Treppe
const CAMP_DUNGEON_ONLY := {"NATURE": ["N_FLOOR1.3D", "N_FLOOR3.3D"]}
const CAMP_DUNGEON_MODELS := {"BINGE5": ["K5BROOK1.3D"], "BINGE6": ["K6WATER.3D", "K6STAIR2.3D"]}
## Spielzeit eines Zaubers außerhalb des Kampfs (wie im Lager)
const MAGIC_SECONDS := 5 * 60

var mode: ExplorationMode
var hud: Hud
var map: MapLoader
var _busy := false


func _ready() -> void:
	hud.icon_pressed.connect(_on_icon)
	GameState.groups_changed.connect(update_icons)
	GameState.active_group_changed.connect(func(_index: int) -> void: update_icons())
	update_icons()


func _exit_tree() -> void:
	if hud != null and hud.icon_pressed.is_connected(_on_icon):
		hud.icon_pressed.disconnect(_on_icon)


## Icons neu setzen (nach jedem Schritt: Vereinen hängt am Feld); im Gebäude gehören die Sockel dem Gebäude
func update_icons(_field := Vector2i.ZERO, _facing := 0) -> void:
	if hud == null or _building_open():
		return
	var icons: Array[int] = []
	var texts: Array[String] = []
	for option: Option in Option.values():
		var usable := available(option)
		icons.append(ICONS[option] if usable else GREY_ICONS.get(option, ICONS[option]))
		# Tooltip (PT59): der Menüpunkt des Originals, ein graues Symbol sagt, warum es nicht geht (`IconTooltips`)
		texts.append(NltTexts.text("GLOBLTXT", TEXT_OPTIONS[option]) if usable or not GREY_ICONS.has(option) else "")
	if icons != hud.icons():
		hud.set_icons(icons, texts)


func available(option: Option) -> bool:
	match option:
		Option.MERGE:
			return not GroupChoices.groups_here().is_empty()
		Option.NEXT_GROUP:
			return GameState.used_groups().size() > 1
		Option.CAMP:
			return camp_allowed()
	return true


## Darf die Gruppe auf ihrem Feld ein Lager aufschlagen? (Modell des Standfelds, siehe `CAMP_*`)
func camp_allowed() -> bool:
	var place := MapLoader.place_of(map.map)
	var model := map.model_at(GameState.active().field)
	if CAMP_DUNGEON_ONLY.has(place):
		return model in CAMP_DUNGEON_ONLY[place]
	if model in CAMP_DUNGEON_MODELS.get(place, []) or model in CAMP_TOWN_EXTRA.get(place, []):
		return false
	return not (MapLoader.is_city(map.map) and place != CAMP_TOWN_EXCEPTION and model in CAMP_TOWN_MODELS)


## Rechtsklick in die 3D-Ansicht: die Optionen als Liste
func open_list() -> void:
	if _busy or not InputManager.is_active(InputManager.Context.EXPLORATION):
		return
	var title := NltTexts.text("GLOBLTXT", TEXT_DUNGEON if map.sky_place() == SkyState.Place.DUNGEON else TEXT_TOWN)
	var disabled: Array = []
	for option: Option in Option.values():
		if not available(option):
			disabled.append(option)
	_busy = true
	var texts := TEXT_OPTIONS.map(func(text: int) -> String: return NltTexts.text("GLOBLTXT", text))
	# Bei integrierter Automap ersetzt „Integrierte Automap beenden“ den Punkt „Automap“
	var automap := _automap()
	if automap != null and automap.integrated:
		texts[Option.AUTOMAP] = I18n.t(Automap.TEXT_END_INTEGRATED)
	var index := await Ui.choose(title, texts, disabled)
	_busy = false
	if index >= 0:
		await run(index as Option)


func _on_icon(icon: int) -> void:
	if _busy or _building_open() or not InputManager.is_active(InputManager.Context.EXPLORATION):
		return
	for option: Option in ICONS:
		if ICONS[option] == icon:
			await run(option)


func run(option: Option) -> void:
	if not available(option):
		return
	_busy = true
	match option:
		Option.AUTOMAP:
			var automap := _automap()
			if automap != null and automap.integrated:
				automap.end_integrated()
			else:
				InputManager.action_pressed.emit(&"automap", InputManager.Context.EXPLORATION)
		Option.MAGIC:
			await _use_magic()
		Option.NEXT_GROUP:
			await _next_group()
		Option.SPLIT:
			await GroupChoices.split()
		Option.MERGE:
			await GroupChoices.merge()
		Option.DISK:
			var game_menu := get_tree().root.find_child("GameMenu", true, false) as GameMenu
			if game_menu != null:
				game_menu.open()
		Option.CAMP:
			_camp()
	_busy = false


func _automap() -> Automap:
	return mode.get_node_or_null("Automap") as Automap if mode != null else null


## Lager aufschlagen: Gebäudecode 9 in der Stadt, 10 im Dungeon, Lagerbildschirm
## (`CampMode`); danach steht die Gruppe wieder auf diesem Feld
func _camp() -> void:
	mode.store_state()
	var kind := CampMode.Kind.TOWN if map.sky_place() != SkyState.Place.DUNGEON else CampMode.Kind.DUNGEON
	GameState.active().building = CampMode.KIND_BUILDINGS[kind]
	SceneRouter.change_mode(&"camp", {"kind": kind, "new": true})


## Magie anwenden (wie im Lager): einen Helden wählen, nur Zauberkundige; die übrigen stehen gesperrt (dunkel) mit
## Grund im Tooltip da (Playtest 21.12.2026)
func _use_magic() -> void:
	var heroes: Array[Hero] = []
	heroes.assign(GameState.active().members.filter(func(member: Hero) -> bool: return member != null))
	var locks := caster_locks(heroes)
	var index := await Ui.choose(NltTexts.text("CAMP", TEXT_WHICH_MAGIC),
		heroes.map(func(member: Hero) -> String: return member.character_name), locks.locked, locks.tooltips)
	if index < 0:
		return
	var hero := heroes[index]
	if not hero.is_spellcaster():
		await Ui.message(NltTexts.text("INN", TEXT_GIFTED_ONLY))
	elif await GameState.rules.magic.magic_menu(hero):
		World.clock.advance(MAGIC_SECONDS)


## Sperren für „Wer will zaubern?“ (3D-Ansicht, Lager, Herberge): {"locked": Indizes der Nicht-Zauberkundigen,
## "tooltips": Index → „… ist der Magie nicht mächtig.“}
static func caster_locks(heroes: Array) -> Dictionary:
	var locked: Array = []
	var tooltips := {}
	for i in heroes.size():
		var hero: Hero = heroes[i]
		if hero != null and not hero.is_spellcaster():
			locked.append(i)
			tooltips[i] = I18n.t(TEXT_NO_MAGIC) % hero.character_name
	return {"locked": locked, "tooltips": tooltips}


## Auf eine andere Gruppe umschalten (Auswahl, `GroupChoices.switch`); ihr Ort (Karte, Reise, Lager) wird betreten wie
## nach dem Laden
func _next_group() -> void:
	var target := await GroupChoices.switch()
	if target >= 0:
		mode.store_state()
		GroupChoices.enter(target)


func _building_open() -> bool:
	var building := mode.get_node_or_null("BuildingScreen") as Control
	return building != null and building.visible
