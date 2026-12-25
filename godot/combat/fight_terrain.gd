class_name FightTerrain
extends RefCounted
## Was der Boden und die Dekoration im Kampf bewirken (A122, Nutzerwunsch 22.12.2026):
## - Schwimmen: Wer vom Land in tiefes Wasser oder ein Sumpfloch geht (`FightScene.is_deep_water`), macht eine Probe.
##   Helden auf Schwimmen (Gewandtheit und Körperkraft wie überall), Gegner haben kein Talent und schaffen es mit
##   `ENEMY_SWIMS` %. Misslungen: 1W6 SP und die Bewegung ist zu Ende. Eine Furt ist harmlos; Große waten, Geister
##   schweben, Wasserwesen sind hier zu Hause.
## - Eis (A124): Im Winter ist das Wasser zugefroren und begehbar; bei jedem Schritt bricht man mit `ICE_BREAKS` % ein. Dann
##   Schwimmen +3 bzw. `ENEMY_SWIMS_COLD` %, misslungen 2W6 SP. Das Loch bleibt (`~hole` in `decor_placements`). Helden, die
##   im Eiswasser waren, frieren nach dem Kampf (`soaked`, `ColdBath`).
## - Fässer: „Brenne toter Stoff“ (`CombatMagicDSA2`, dazu A97) setzt sie in Brand. Gewöhnliche brennen nur, Pulverfässer
##   explodieren und reißen andere Pulverfässer in der Nähe mit.

const SWIMMING := "Schwimmen"  # NO_TRANSLATE (Schlüssel des Talents)
const ENEMY_SWIMS := 60
const SWALLOW_DICE := 1
const ICE_BREAKS := 5
const COLD_HANDICAP := 3
const COLD_DICE := 2
const ENEMY_SWIMS_COLD := 45
## Kampffiguren, die im Wasser leben oder darüber schweben
const AT_HOME: Array[String] = ["achaz_warrior", "giant_amoeba", "swamp_rat", "harpy", "fire_spirit"]
const TEXT_SWALLOWS := "%s schluckt Wasser und kommt nicht weiter."
const TEXT_SWAMP := "%s versinkt bis zur Hüfte und kommt nicht weiter."
const TEXT_ICE_BREAKS := "Es knackt – und das Eis bricht! %s stürzt ins schwarze Wasser."
const TEXT_ICE_CLIMBS := "%s bekommt die Eiskante zu fassen und hält sich."
const TEXT_ICE_SINKS := "Das eisige Wasser raubt %s den Atem."
const HOLE := "~hole"

## Fässer, die brennen können, und Pulverfässer
const BARRELS: Array[String] = ["barrel", "barrel_lying", "barrels_stacked", "barrels_stacked_q"]
const POWDER: Array[String] = ["powder_keg", "powder_kegs", "powder_kegs_q"]
const BURNING := "_burning"
const BURNT := "_burnt"
const SCORCH := "scorch_mark"
## So viele Kampfrunden brennt ein Fass
const BURN_ROUNDS := 3
const BLAST_DICE := 2
const BLAST_SIDES := 20
## So weit reicht die Explosion (Felder um das Fass, rund)
const BLAST_RADIUS := 3
const TEXT_BLAST := "Explosion"
const TEXT_EXPLODES := "Das Pulverfass explodiert!"
const FIRE_MISSES := 40
const TEXT_FIRE_MISSES := "Das Feuer geht knapp am Fass vorbei und verlischt."
const TEXT_FIRE_ARROW := "%s hält einen Pfeil ins Feuer und zielt auf das Pulverfass!"
const TEXT_AIMS_AT_POWDER := "%s hat es auf das Pulverfass abgesehen!"
const TEXT_BURNS := "Das Fass steht in Flammen."

var screen: FightScreen
## Letzter Weg (`walk`) endete im Wasser
var stranded := false
## Helden, die in diesem Kampf im Eiswasser waren
var soaked: Array[Hero] = []
## Nächster Schritt aufs Eis bricht ein bzw. hält (Prüfung, Wettertester): 1, 0; −1 = Würfel
var forced_ice := -1


func _init(fight_screen: FightScreen) -> void:
	screen = fight_screen


# --- Schwimmen ----------------------------------------------------------------------------------------------------------

## Muss die Figur schwimmen, wenn sie ins tiefe Wasser geht?
static func must_swim(figure: FightFigure) -> bool:
	if figure.is_wide():
		return false
	var enemy := figure as FightEnemy
	if enemy == null or enemy.enemy == null:
		return true
	var figure_name: String = enemy.enemy.figure.resource_path.get_file().get_basename() if enemy.enemy.figure != null else ""
	return not enemy.enemy.ethereal and not figure_name in AT_HOME


## Geht die Figur für den Computer auch durchs Wasser, wenn sich der Umweg nicht lohnt? Tiere nie: Sie laufen außen herum
## oder warten am Ufer (Nutzerwunsch 25.12.2026)
static func crosses_water(figure: FightFigure) -> bool:
	return not (figure is FightEnemy and (figure as FightEnemy).enemy != null and (figure as FightEnemy).enemy.is_animal)


## Den Weg laufen; am Wasser hält die Figur für die Schwimmprobe. Liefert die Zahl der Schritte (`stranded`: sie kommt
## nicht weiter)
func walk(figure: FightFigure, path: Array[Vector2i]) -> int:
	stranded = false
	var done := 0
	var swims := must_swim(figure)
	while done < path.size():
		var end := path.size()
		var cracks := false
		if swims:
			for i in range(done, path.size()):
				var before := figure.cell if i == done else path[i - 1]
				if screen.battlefield.is_deep_water(path[i]) and not screen.battlefield.is_deep_water(before):
					end = i + 1
					break
				if screen.battlefield.is_ice(path[i]) and _ice_breaks():
					cracks = true
					end = i + 1
					break
		var plunges := swims and screen.battlefield.is_deep_water(path[end - 1]) \
				and not screen.battlefield.is_deep_water(path[end - 2] if end - 2 >= done else figure.cell)
		await figure.walk(path.slice(done, end), screen.walk_fps, screen.turn_frame_duration)
		done = end
		if cracks:
			await break_ice(figure)
			plunges = true
		if plunges and not await _swim(figure):
			stranded = true
			break
	return done


func _ice_breaks() -> bool:
	if Settings.rules.ice_never_breaks:
		return false
	return forced_ice == 1 if forced_ice >= 0 else GameState.rules.dice.roll(100) <= ICE_BREAKS


## Das Eis unter der Figur gibt nach: Dort ist jetzt ein Loch
func break_ice(figure: FightFigure) -> void:
	var entry := {"name": HOLE, "x": figure.cell.x, "y": figure.cell.y, "removed": [], "fields": [[figure.cell.x, figure.cell.y]]}
	screen.battlefield.decor_placements.append(entry)
	(screen.battlefield.get_node("%Ground") as FightGround).add(screen.battlefield, entry)
	screen._notice(I18n.t(TEXT_ICE_BREAKS) % figure.display_name(), 2.0)
	await screen.notice_read(2.0)


func _swim(figure: FightFigure) -> bool:
	var cold := screen.battlefield.ground_at(figure.cell) == FightGround.Kind.HOLE
	Audio.play_variant("footstep_swim")
	var dice := GameState.rules.dice
	var success: bool
	var slot := figure as FightHeroSlot
	if slot != null and slot.hero != null:
		if cold and not slot.hero in soaked:
			soaked.append(slot.hero)
		var talent := Database.talent(SWIMMING)
		success = await screen.magic.roll_trio(slot, NltTexts.skill_name(talent.engine_index), talent.trio, 
			(COLD_HANDICAP if cold else 0) - slot.hero.skill(SWIMMING))
	else:
		success = dice.roll(100) <= (ENEMY_SWIMS_COLD if cold else ENEMY_SWIMS)
	if success:
		if cold:
			screen._notice(I18n.t(TEXT_ICE_CLIMBS) % figure.display_name(), 1.5)
			await screen.notice_read(1.5)
		screen._close_windows()
		return true
	var swamp := screen.battlefield.ground_at(figure.cell) == FightGround.Kind.SWAMP
	screen._notice(I18n.t(TEXT_ICE_SINKS if cold else TEXT_SWAMP if swamp else TEXT_SWALLOWS) % figure.display_name(), 2.0)
	var rolls: Array[int] = []
	for i in COLD_DICE if cold else SWALLOW_DICE:
		rolls.append(dice.roll(6))
	var window := await screen.magic.view.show_damage_roll(figure, rolls, 0)
	await screen.magic.view.show_damage(window, figure, CombatDSA2.sum_damage(rolls, 0, 0, 1, 0))
	await screen.notice_read(2.0)
	screen._close_windows()
	return false


## Felder, um die der Computer einen Bogen macht
func wet_fields(figure: FightFigure) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not must_swim(figure):
		return out
	var ground := screen.battlefield.get_node_or_null("%Ground") as FightGround
	if ground != null:
		for field: Vector2i in ground.kinds:
			if ground.is_deep(field) and field != figure.cell:
				out.append(field)
	return out


## Eis, auf dem die Figur einbrechen kann (A124)
func icy_fields(figure: FightFigure) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if Settings.rules.ice_never_breaks or not must_swim(figure):
		return out
	var ground := screen.battlefield.get_node_or_null("%Ground") as FightGround
	if ground != null and ground.frozen:
		for field: Vector2i in ground.kinds:
			if ground.is_ice(field):
				out.append(field)
	return out


# --- Fässer --------------------------------------------------------------------------------------------------------------

## Stelle des Fasses auf `field` in `decor_placements`, −1 wenn dort keines steht, das noch brennen kann
func barrel_at(field: Vector2i) -> int:
	var placements := screen.battlefield.decor_placements
	for i in placements.size():
		var entry: Dictionary = placements[i]
		if (entry.name in BARRELS or entry.name in POWDER) and field in _fields(entry):
			return i
	return -1


static func _fields(entry: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Array in FightDecor.data()[entry.name].cells:
		out.append(Vector2i(int(entry.x) + int(cell[0]), int(entry.y) + int(cell[1])))
	return out


## Wer die Explosion des Pulverfasses auf `field` abbekommt, die mitgerissenen eingerechnet (leer bei gewöhnlichen Fässern)
func blast_victims(field: Vector2i) -> Array[FightFigure]:
	var out: Array[FightFigure] = []
	var index := barrel_at(field)
	if index < 0 or not screen.battlefield.decor_placements[index].name in POWDER:
		return out
	var waiting: Array = [screen.battlefield.decor_placements[index]]
	var seen := waiting.duplicate()
	while not waiting.is_empty():
		var center := Vector2i(int(waiting[0].x), int(waiting[0].y))
		waiting.pop_front()
		for other: Dictionary in screen.battlefield.decor_placements:
			if other.name in POWDER and not other in seen and _fields(other).any(func(at: Vector2i) -> bool: return in_blast(center, at)):
				seen.append(other)
				waiting.append(other)
		for figure in screen.battlefield.figures_on_board():
			if not figure in out and figure.occupied_fields().any(func(at: Vector2i) -> bool: return in_blast(center, at)):
				out.append(figure)
	return out


## Felder aller Pulverfässer, die noch nicht explodiert sind
func powder_fields() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for entry: Dictionary in screen.battlefield.decor_placements:
		if entry.name in POWDER:
			out.append(Vector2i(int(entry.x), int(entry.y)))
	return out


## Felder der gerade brennenden Fässer
func burning_fields() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for entry: Dictionary in screen.battlefield.decor_placements:
		if (entry.name as String).ends_with(BURNING):
			out.append(Vector2i(int(entry.x), int(entry.y)))
	return out


## Feuer aus der Ferne (Ignifaxius, Brandpfeil) geht oft daneben: `FIRE_MISSES` %; „Brenne toter Stoff“ trifft immer
func fire_at(field: Vector2i) -> void:
	if GameState.rules.dice.roll(100) <= FIRE_MISSES:
		screen._notice(I18n.t(TEXT_FIRE_MISSES), 1.5)
		await screen.notice_read(1.5)
		return
	await ignite(field)


## So viele Pulverfässer sind explodiert
func explosions() -> int:
	return screen.battlefield.decor_placements.filter(func(entry: Dictionary) -> bool: return entry.name == SCORCH).size()


func ignite(field: Vector2i) -> void:
	var index := barrel_at(field)
	if index < 0:
		return
	var entry: Dictionary = screen.battlefield.decor_placements[index]
	if entry.name in BARRELS:
		_set_on_fire(entry)
		screen._notice(I18n.t(TEXT_BURNS), 1.5)
		await screen.notice_read(1.5)
		return
	await _explode(entry)


func _set_on_fire(entry: Dictionary) -> void:
	_rename(entry, entry.name + BURNING)
	entry["rounds"] = BURN_ROUNDS


func _rename(entry: Dictionary, decor_name: String) -> void:
	FightDecor.erase(screen.battlefield, entry)
	entry.name = decor_name
	FightDecor.draw(screen.battlefield, entry)


## Ein Pulverfass und alle, die es mitreißt
func _explode(first: Dictionary) -> void:
	var waiting: Array[Dictionary] = [first]
	while not waiting.is_empty():
		var entry: Dictionary = waiting.pop_front()
		var center := Vector2i(int(entry.x), int(entry.y))
		FightDecor.erase(screen.battlefield, entry)
		screen.battlefield.decor_placements.erase(entry)
		screen._notice(I18n.t(TEXT_EXPLODES), 1.5)
		await screen.magic.view.visuals.blast(center, BLAST_RADIUS)
		var mark := {"name": SCORCH, "x": center.x, "y": center.y, "removed": entry.get("removed", [])}
		screen.battlefield.decor_placements.append(mark)
		FightDecor.draw(screen.battlefield, mark)
		for other: Dictionary in screen.battlefield.decor_placements.duplicate():
			if not (other.name in BARRELS or other.name in POWDER) \
					or not _fields(other).any(func(at: Vector2i) -> bool: return in_blast(center, at)):
				continue
			if other.name in BARRELS:
				_set_on_fire(other)
			elif not other in waiting:
				waiting.append(other)
		await _blast_damage(center)


## Trifft jeden im Umkreis, Freund wie Feind: ein Wurf für alle, ohne Rüstungsschutz; Feuerbann halbiert
func _blast_damage(center: Vector2i) -> void:
	var hit := screen.battlefield.figures_on_board().filter(func(figure: FightFigure) -> bool:
		return figure.occupied_fields().any(func(field: Vector2i) -> bool: return in_blast(center, field)))
	if hit.is_empty():
		await screen.notice_read(1.5)
		return
	var rolls: Array[int] = []
	for i in BLAST_DICE:
		rolls.append(GameState.rules.dice.roll(BLAST_SIDES))
	var window: DiceWindow = screen.get_node("%FirstDice")
	window.open(I18n.t(TEXT_BLAST), true, "")
	await screen._show_roll_with_bonus(window, BLAST_SIDES, rolls, 0)
	for figure: FightFigure in hit:
		if not figure.is_alive():
			continue
		var damage := CombatDSA2.sum_damage(rolls, 0, 0, 1, 0)
		if figure.has_status(&"fire_ward"):
			@warning_ignore("integer_division")
			damage = damage / 2
		window.open(I18n.t(TEXT_BLAST), figure.is_hero(), figure.display_name())
		await screen.magic.view.show_damage(window, figure, damage)


static func in_blast(center: Vector2i, field: Vector2i) -> bool:
	return (field - center).length() <= BLAST_RADIUS + 0.3


## Neue Kampfrunde: Fässer brennen herunter
func next_round() -> void:
	for entry: Dictionary in screen.battlefield.decor_placements:
		if not (entry.name as String).ends_with(BURNING):
			continue
		entry["rounds"] = int(entry.get("rounds", 1)) - 1
		if entry.rounds <= 0:
			_rename(entry, (entry.name as String).trim_suffix(BURNING) + BURNT)
			entry.erase("rounds")


# --- Anzeige --------------------------------------------------------------------------------------------------------------

## Wer im Wasser steht, steckt bis zu den Knien darin (`FightWaterline`)
func update() -> void:
	var ground := screen.battlefield.get_node_or_null("%Ground") as FightGround
	if ground == null or not ground.has_deep_water():
		return
	for figure in screen.battlefield.figures_on_board():
		var field := FightFigure.board_to_cell(figure.position)
		FightWaterline.show_on(figure, ground.kind_at(field) if ground.is_deep(field) and must_swim(figure) else FightGround.Kind.NONE)
