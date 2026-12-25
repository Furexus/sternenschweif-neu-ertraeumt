extends Node
## Prüfung der Kampffelder mit Dekoration im laufenden Kampf (A122): Objekte vor verdeckten Figuren weichen zurück
## (`DecorFade`); Schwimmprobe von Helden und Gegnern, Wege ums Wasser; brennende und explodierende Fässer samt Spielstand
## (`FightTerrain`). Bilder nach screens/terrain_*.png (echtes Rendering). Teile: -- --fade, -- --water, -- --barrels
## Türen (--doors), Gegner und Ignifaxius gegen Pulverfässer (--fire), Eis und Frost danach (--ice), Wetter (--weather)
##   Godot_console --path godot res://tests/CheckFightTerrain.tscn

const SCREENS := "res://../screens/"
const NEEDS_RENDERING := true
const PARTS := ["--fade", "--water", "--barrels", "--doors", "--fire", "--ice", "--weather"]

var errors := 0


func _ready() -> void:
	Settings.persist = false
	GameState.rules.dice.set_seed(11)
	Engine.time_scale = 4.0
	var parts := Array(OS.get_cmdline_user_args()).filter(func(part: String) -> bool: return part in PARTS)
	if parts.is_empty() or "--fade" in parts:
		await _check_fade()
	if parts.is_empty() or "--water" in parts:
		await _check_water()
	if parts.is_empty() or "--barrels" in parts:
		await _check_barrels()
	if parts.is_empty() or "--doors" in parts:
		await _check_doors()
	if parts.is_empty() or "--fire" in parts:
		await _check_fire()
	if parts.is_empty() or "--ice" in parts:
		await _check_ice()
	if parts.is_empty() or "--weather" in parts:
		await _check_weather()
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _open(number: int, enemies: Array = []) -> FightScreen:
	GameState.new_game()
	GameState.fill_demo_group()
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	var options := {"fight": load(Database.fight_scene_path(number)), "fight_param": 2}
	if not enemies.is_empty():
		options["replace_enemies"] = enemies
	screen.configure(options)
	screen.enemies_act = false
	screen.notices_wait = false
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	return screen


func _close(screen: FightScreen) -> void:
	screen._finish(FightScreen.Result.VICTORY)
	await get_tree().process_frame
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


## Helden auf die am stärksten verdeckten freien Felder stellen: Dort muss die Dekoration zurückweichen, sonst nicht
func _check_fade() -> void:
	var tested := 0
	# die Verteilung ändert sich mit jedem Umbau: die ersten zwei Bretter mit verdeckten Feldern genügen
	for number: int in [157, 166, 59, 4, 76, 5, 153, 156]:
		if tested == 2:
			break
		var screen := await _open(number)
		await get_tree().process_frame
		await get_tree().process_frame
		var fade := screen._fade
		var slots := screen._hero_slots()
		var ranked: Array = []
		var probe := slots[0]
		var home := probe.cell
		for field in screen.battlefield.walkable_fields():
			probe.cell = field
			ranked.append([fade.share(probe), field])
		probe.cell = home
		ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var placed: Array[FightHeroSlot] = []
		for entry: Array in ranked:
			if placed.size() == slots.size() or entry[0] < 0.4:
				break
			if screen._figure_at(entry[1]) == null and placed.all(func(slot: FightHeroSlot) -> bool:
					return (slot.cell - entry[1]).length() > 2.5):
				slots[placed.size()].cell = entry[1]
				placed.append(slots[placed.size()])
		await get_tree().create_timer(2.0).timeout
		print("Brett %d: %d Helden verdeckt, am stärksten %.0f %%" % [number, placed.size(), 100 * float(ranked[0][0])])
		if placed.is_empty():
			await _close(screen)
			continue
		tested += 1
		for slot in placed:
			_expect(fade._strength.get(slot, 0.0) == 1.0, "Brett %d: Sicht auf %s" % [number, slot.cell])
		# im Bild: ohne das Ausblenden sähen die Stellen vor den Figuren anders aus
		var rest: Variant = fade._material.get_shader_parameter(&"rest")
		var faded := await _picture()
		fade._material.set_shader_parameter(&"rest", 1.0)
		var solid := await _picture()
		fade._material.set_shader_parameter(&"rest", rest if rest != null else 0.22)
		for slot in placed:
			_expect(_changed(faded, solid, slot) > 20, "Brett %d: Dekoration vor %s ist im Bild durchsichtig (%d Bildpunkte)" % [number, slot.cell,
				_changed(faded, solid, slot)])
		await _save("fade_%d" % number)
		for slot in placed:
			slot.cell = ranked.back()[1]
		await get_tree().create_timer(2.0).timeout
		for slot in placed:
			_expect(fade._strength.get(slot, 0.0) == 0.0, "Brett %d: freie Figur, nichts ausgeblendet" % number)
		await _close(screen)
	_expect(tested == 2, "zwei Bretter mit verdeckten Feldern")


## Brett mit einem Wasserstreifen quer über das Feld, die Helden davor
func _flood(screen: FightScreen) -> Array[Vector2i]:
	var walkable := screen.battlefield.walkable_fields()
	var ground := screen.battlefield.get_node("%Ground") as FightGround
	ground.clear()
	# ein freies Stück 1 × 5 in Laufrichtung, die mittleren drei Felder nass
	for field in walkable:
		var lane: Array[Vector2i] = []
		for i in 5:
			lane.append(field + Vector2i(i, 0))
		if lane.all(func(at: Vector2i) -> bool: return at in walkable and screen._figure_at(at) == null):
			ground.add(screen.battlefield, {"name": "~water", "x": field.x, "y": field.y, "removed": [],
				"fields": [[lane[1].x, lane[1].y], [lane[2].x, lane[2].y], [lane[3].x, lane[3].y]]})
			return lane
	return []


func _check_water() -> void:
	var screen := await _open(5)
	var lane := _flood(screen)
	_expect(lane.size() == 5 and screen.battlefield.is_deep_water(lane[2]) and not screen.battlefield.is_deep_water(lane[4]), "Wasserstreifen")
	var terrain := screen.terrain
	var slot := screen._hero_slots()[0]
	var way: Array[Vector2i] = lane.slice(1)
	slot.cell = lane[0]
	slot.hero.skills["Schwimmen"] = 60
	var life := slot.hero.life
	_expect(await terrain.walk(slot, way) == 4 and slot.cell == lane[4] and not terrain.stranded and slot.hero.life == life, "Schwimmer kommt durch")
	slot.cell = lane[0]
	slot.hero.skills["Schwimmen"] = -60
	_expect(await terrain.walk(slot, way) == 1 and slot.cell == lane[1] and terrain.stranded and slot.hero.life < life \
		and slot.hero.life >= life - 6, "Nichtschwimmer bleibt stecken (%s, LE %d → %d)" % [slot.cell, life, slot.hero.life])
	await get_tree().create_timer(0.5).timeout
	_expect(FightWaterline.depth(slot) >= 10.0 and slot.offset.y > (slot.sprite_frames as IsoFigure).origin.y, "steckt bis zum Bauch im Wasser (%d Pixel)" % FightWaterline.depth(slot))
	var second := screen._enemies_on_board()[0]
	var second_cell := second.cell
	second.cell = lane[3]
	await get_tree().create_timer(0.5).timeout
	await _save("water")
	second.cell = second_cell
	# wer schon drin ist, würfelt nicht noch einmal
	life = slot.hero.life
	_expect(await terrain.walk(slot, lane.slice(2)) == 3 and slot.hero.life == life, "weiter im Wasser ohne neue Probe")
	await get_tree().create_timer(0.5).timeout
	_expect(FightWaterline.depth(slot) == 0.0 and slot.offset == (slot.sprite_frames as IsoFigure).origin, "wieder an Land")
	# Gegner: Zufall, etwa 60 %
	var enemy := screen._enemies_on_board()[0]
	var through := 0
	enemy.life = 999
	enemy.max_life = 999
	for i in 30:
		enemy.cell = lane[0]
		await terrain.walk(enemy, way)
		through += int(not terrain.stranded)
	_expect(through > 10 and through < 26, "Gegner: %d von 30 kommen durch" % through)
	_expect(lane[2] in terrain.wet_fields(enemy), "Computer meidet das Wasser")
	enemy.enemy = Database.enemy(206)
	_expect(not FightTerrain.must_swim(enemy) and terrain.wet_fields(enemy).is_empty(), "Riesenamöbe ist im Wasser zu Hause")
	await _close(screen)


func _put(screen: FightScreen, decor_name: String, field: Vector2i) -> Dictionary:
	var entry := {"name": decor_name, "x": field.x, "y": field.y, "removed": []}
	screen.battlefield.decor_placements.append(entry)
	FightDecor.draw(screen.battlefield, entry)
	return entry


func _check_barrels() -> void:
	var screen := await _open(5)
	var terrain := screen.terrain
	var slots := screen._hero_slots()
	var enemy := screen._enemies_on_board()[0]
	var walkable := screen.battlefield.walkable_fields()
	# Mitte mit freiem Umkreis
	var center := Vector2i(-1, -1)
	for field in walkable:
		if [Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(3, 0), Vector2i(0, -5), Vector2i(0, -3)].all(func(d: Vector2i) -> bool:
				return field + d in walkable and screen._figure_at(field + d) == null):
			center = field
			break
	_expect(center.x >= 0, "Platz für ein Fass")
	# Spruch: nur mit beiden Schaltern, nur auf ein Fass
	var spell: Spell = screen.magic.spells[CombatMagicDSA2.BURN]
	_expect(screen.magic.usable_in_fight(spell), "Brenne ist im Kampf wählbar")
	Settings.rules.no_new_decorations = true
	_expect(not screen.magic.usable_in_fight(spell), "ohne neue Dekorationen nicht")
	Settings.rules.no_new_decorations = false
	Settings.rules.no_extra_probes = true
	_expect(not screen.magic.usable_in_fight(spell), "ohne neue Talente und Zauber nicht")
	Settings.rules.no_extra_probes = false
	slots[0].cell = center + Vector2i(0, -5)
	_expect(screen.magic.check_target(slots[0], spell, null, center) == FightScreen.FIGHT_INVALID_TARGET, "leeres Feld ist kein Ziel")
	var barrel := _put(screen, "barrel", center)
	_expect(not center in screen.battlefield.walkable_fields(), "ein Fass steht im Weg")
	screen.magic.training = true
	_expect(screen.magic.check_target(slots[0], spell, null, center) != FightScreen.FIGHT_INVALID_TARGET, "Fass ist ein Ziel")
	var lives := slots.map(func(slot: FightHeroSlot) -> int: return slot.hero.life)
	await screen.magic.cast(slots[0], spell, null, center)
	_expect(barrel.name == "barrel_burning" and terrain.barrel_at(center) < 0, "Fass brennt (%s)" % barrel.name)
	await _save("barrel")
	for i in FightTerrain.BURN_ROUNDS:
		terrain.next_round()
	_expect(barrel.name == "barrel_burnt" and slots.map(func(slot: FightHeroSlot) -> int: return slot.hero.life) == lives, "Fass verkohlt, niemand verletzt")
	FightDecor.erase(screen.battlefield, barrel)
	screen.battlefield.decor_placements.erase(barrel)
	# Pulverfass, daneben ein zweites und ein gewöhnliches; Held und Gegner im Umkreis, ein Held außerhalb
	_put(screen, "powder_keg", center)
	_put(screen, "powder_keg", center + Vector2i(3, 0))
	var next := _put(screen, "barrel", center + Vector2i(0, 2))
	slots[1].cell = center + Vector2i(-2, 0)
	slots[1].hero.life = slots[1].hero.max_life
	enemy.cell = center + Vector2i(0, -3)
	enemy.life = 200
	enemy.max_life = 200
	var before := slots[1].hero.life
	var far := slots[0].hero.life
	await get_tree().process_frame
	await _save("powder_before")
	Engine.time_scale = 1.0
	terrain.ignite(center)
	for i in 6:
		await get_tree().create_timer(0.22).timeout
		await _save("powder_blast%d" % i)
	Engine.time_scale = 4.0
	while not screen.battlefield.decor_placements.filter(func(e: Dictionary) -> bool: return e.name in FightTerrain.POWDER and FightTerrain.in_blast(center, Vector2i(e.x, e.y))).is_empty() \
			or enemy.life == 200:
		await get_tree().process_frame
	await get_tree().create_timer(12.0).timeout
	_expect(slots[1].hero.life < before and enemy.life < 200, "Explosion trifft Held (%d → %d) und Gegner (%d)" % [before, slots[1].hero.life, enemy.life])
	_expect(slots[0].hero.life == far, "wer weiter weg steht, bleibt heil")
	_expect(center in screen.battlefield.walkable_fields() and next.name == "barrel_burning", "Fass weg, das Nachbarfass brennt")
	var names := screen.battlefield.decor_placements.map(func(e: Dictionary) -> String: return e.name)
	_expect(names.count("scorch_mark") == 2, "Kettenreaktion (%s)" % [names.count("scorch_mark")])
	await _save("powder_after")
	var saved: Array = JSON.parse_string(JSON.stringify(screen.battlefield.decor_placements))
	FightDecor.apply(screen.battlefield, saved)
	names = screen.battlefield.decor_placements.map(func(e: Dictionary) -> String: return e.name)
	_expect(names.count("scorch_mark") == 2 and "barrel_burning" in names, "Spielstand behält Brandflecken und Feuer")
	await _close(screen)


## Geschlossene Türen aller Bretter: davor treten, öffnen, hinaus; der Zustand steht in den Platzierungen
func _check_doors() -> void:
	var tested := 0
	for number in 171:
		if tested == 2 or Database.fight_scene_path(number).is_empty():
			continue
		var probe: FightScene = load(Database.fight_scene_path(number)).instantiate()
		var doors := probe.decor_placements.filter(func(entry: Dictionary) -> bool: return FightDoors.letter(entry) in ["T", "U"])
		probe.free()
		if doors.is_empty():
			continue
		var screen := await _open(number)
		var field := screen.battlefield
		var used := false
		for entry: Dictionary in field.decor_placements.duplicate():
			if used or not FightDoors.letter(entry) in ["T", "U"]:
				continue
			var at := Vector2i(int(entry.x), int(entry.y))
			var door := FightDoors.closed_at(field, at)
			var before := FightDoors.fields_before(door).filter(func(f: Vector2i) -> bool: return f in field.walkable_fields())
			if door.size() != 4 or before.is_empty():
				continue
			used = true
			tested += 1
			var slot := screen.active_slot
			slot.cell = before[0]
			_expect(FightDoors.passages(field).is_empty(), "Brett %d: Tür zu" % number)
			await _save("door_%d_closed" % number)
			screen._start_move()
			screen._show_path(at)
			screen.bp_left = 6
			await screen._walk()
			await get_tree().process_frame
			var passages := FightDoors.passages(field)
			_expect(passages.size() == 2 and screen.bp_left == 4, "Brett %d: offen (%s), BP %d" % [number, passages, screen.bp_left])
			_expect(FightDoors.closed_at(field, at).is_empty(), "Brett %d: nicht mehr zu" % number)
			var way_out: Vector2i = before[0] - FightDoors.front(door[0])
			_expect(way_out in field.walkable_fields() or not way_out in field.board_fields(), "Brett %d: hinaus durch %s" % [number, way_out])
			slot.position = FightFigure.cell_to_board(way_out)
			await _save("door_%d_open" % number)
			slot.cell = before[0]
		await _close(screen)
	_expect(tested == 2, "zwei Bretter mit Türen (%d)" % tested)


## Pulverfass zwischen Helden: Ignifaxius des Helden (etwa 40 % daneben), Brandpfeil und Ignifaxius der Gegner
func _check_fire() -> void:
	Engine.time_scale = 12.0
	var screen := await _open(5)
	var slots := screen._hero_slots()
	var terrain := screen.terrain
	var walkable := screen.battlefield.walkable_fields()
	var enemy := screen._enemies_on_board()[0]
	for other in screen._enemies_on_board():
		if other != enemy:
			other.life = 0
			other.update_figure()
	var center := Vector2i(-1, -1)
	for field in walkable:
		if [Vector2i(0, 0), Vector2i(0, 5), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -5)].all(func(d: Vector2i) -> bool: return field + d in walkable) \
				and screen.battlefield.line_of_sight(field, field + Vector2i(0, 5)) and screen.battlefield.line_of_sight(field, field + Vector2i(0, -5)):
			center = field
			break
	_expect(center.x >= 0, "Platz für das Pulverfass")
	var spell: Spell = screen.magic.spells[CombatMagicDSA2.IGNIFAXIUS]
	screen.magic.training = true
	slots[0].cell = center + Vector2i(0, -5)
	enemy.cell = center + Vector2i(0, 5)
	enemy.max_life = 999
	var hits := 0
	for i in 12:
		var barrel := _put(screen, "barrel", center)
		_expect(screen.magic.check_target(slots[0], spell, null, center) == 0, "Ignifaxius darf aufs Fass")
		await screen.magic.cast(slots[0], spell, null, center)
		hits += int(barrel.name == "barrel_burning")
		FightDecor.erase(screen.battlefield, barrel)
		screen.battlefield.decor_placements.erase(barrel)
	_expect(hits >= 3 and hits <= 11, "Ignifaxius trifft das Fass %d von 12 Mal" % hits)
	_expect(screen.magic.check_target(slots[0], spell, null, center) == FightScreen.FIGHT_INVALID_TARGET, "ohne Fass kein Ziel")
	screen.magic.training = false
	# Gegner: nur, wenn mehr Helden als Gegner getroffen werden
	slots[1].cell = center + Vector2i(1, 0)
	slots[2].cell = center + Vector2i(-1, 0)
	for kind: String in ["arrow", "spell"]:
		_put(screen, "powder_keg", center)
		_expect(terrain.blast_victims(center).size() == 2, "zwei Helden im Umkreis (%d)" % terrain.blast_victims(center).size())
		enemy.missiles_left = 5 if kind == "arrow" else 0
		if kind == "spell":
			var mage := Database.enemy(_mage_with_fire(screen))
			enemy.enemy = mage
			enemy.max_astral = 60
			enemy.astral_energy = 60
		enemy.bp = 9
		for hero_slot in [slots[1], slots[2]]:
			hero_slot.hero.life = hero_slot.hero.max_life
		var tries := 0
		while not terrain.powder_fields().is_empty() and tries < 15:
			enemy.bp = 9
			_expect(await screen.ai._ignite_powder(enemy), "%s: der Gegner zündet" % kind)
			tries += 1
		_expect(terrain.powder_fields().is_empty() and slots[1].hero.life < slots[1].hero.max_life, "%s: Fass explodiert nach %d Versuchen" % [kind, tries])
		for hero_slot: FightHeroSlot in [slots[1], slots[2]]:
			hero_slot.hero.life = hero_slot.hero.max_life
			hero_slot.hero.unconscious = false
			hero_slot.hero.dead = false
	_put(screen, "powder_keg", center)
	slots[1].cell = center + Vector2i(0, -5) + Vector2i(1, 0)
	slots[2].cell = center + Vector2i(0, -5) + Vector2i(-1, 0)
	enemy.bp = 9
	enemy.missiles_left = 5
	_expect(not await screen.ai._ignite_powder(enemy) and enemy.bp == 9, "ohne Helden im Umkreis zündet er nicht")
	await _close(screen)
	Engine.time_scale = 4.0


## Eine Gegnerart, die Ignifaxius beherrscht
func _mage_with_fire(screen: FightScreen) -> int:
	for id in 200:
		var kind := Database.enemy(id)
		if kind != null and kind.spell_type < screen.ai._classes.size() and screen.ai._classes[kind.spell_type].has(float(CombatMagicDSA2.MONSTER_IGNIFAXIUS)):
			return id
	return -1


func _check_ice() -> void:
	FightWeather.forced_snow = 1
	FightWeather.forced_kind = FightWeather.Kind.SNOW
	var screen := await _open(5)
	var ground := screen.battlefield.get_node("%Ground") as FightGround
	var lane := _flood(screen)
	ground.frozen = true
	ground.snow = true
	var terrain := screen.terrain
	var slot := screen._hero_slots()[0]
	var way: Array[Vector2i] = lane.slice(1)
	_expect(screen.battlefield.is_ice(lane[2]) and not screen.battlefield.is_deep_water(lane[2]) and terrain.wet_fields(slot).is_empty(), "Eis trägt und ist kein Hindernis")
	slot.cell = lane[0]
	slot.hero.skills["Schwimmen"] = -60
	terrain.forced_ice = 0
	_expect(await terrain.walk(slot, way) == 4 and terrain.soaked.is_empty(), "über das Eis gelaufen")
	await _save("ice")
	terrain.forced_ice = 1
	slot.cell = lane[0]
	var life := slot.hero.life
	_expect(await terrain.walk(slot, way) == 1 and terrain.stranded and slot.hero.life <= life - 2 and slot.hero.life >= life - 12, "eingebrochen: LE %d → %d" % [life, slot.hero.life])
	_expect(terrain.soaked == [slot.hero] and screen.battlefield.is_deep_water(lane[1]) and lane[1] in terrain.wet_fields(screen._hero_slots()[1]), "nass, das Loch bleibt")
	await get_tree().process_frame
	await _save("ice_hole")
	var saved: Array = JSON.parse_string(JSON.stringify(screen.battlefield.decor_placements))
	_expect(saved.any(func(entry: Dictionary) -> bool: return entry.name == FightTerrain.HOLE), "Loch im Spielstand")
	Settings.rules.ice_never_breaks = true
	slot.cell = lane[2]
	_expect(await terrain.walk(slot, lane.slice(3)) == 2, "Schalter aus: das Eis hält immer")
	Settings.rules.ice_never_breaks = false
	terrain.forced_ice = -1
	var breaks := 0
	for i in 2000:
		breaks += int(terrain._ice_breaks())
	_expect(breaks > 60 and breaks < 145, "bricht bei %d von 2000 Schritten" % breaks)
	# danach: alle Wege des Frosts
	slot.hero.life = slot.hero.max_life
	for fire: bool in [false, true]:
		for hero in GameState.active_heroes():
			for index in RestDSA2.FIRE_SOURCES:
				while hero.has_item(index):
					hero.set_slot(hero.slot_of(index), null)
		if fire:
			slot.hero.add_to_backpack(Database.item(85))
		_expect(ColdBath.has_fire(GameState.active_heroes()) == fire, "Feuer: %s" % fire)
		for camp: bool in [true, false]:
			var ill := 0
			var runs := 30
			slot.hero.diseases.clear()
			ColdBath.run([slot.hero] as Array[Hero])
			await _answer(0 if camp else 1, true, "frost_%d%d" % [int(fire), int(camp)])
			Ui.dialogs = Answers.new()
			(Ui.dialogs as Answers).option = 0 if camp else 1
			for i in runs:
				slot.hero.diseases.clear()
				await ColdBath.run([slot.hero] as Array[Hero])
				ill += int(ColdBath.is_frostbitten(slot.hero))
			Ui.dialogs = Dialogs.new()
			print("Feuer %s, Lager %s: %d von %d krank" % [fire, camp, ill, runs])
			var expected := Difficulty.scaled(ColdBath.frost_chance(camp, fire), GameState.difficulty.disease_percent)
			_expect(absf(100.0 * ill / runs - expected) < 27, "Frost bei Feuer %s, Lager %s: %d %%" % [fire, camp, 100.0 * ill / runs])
	slot.hero.diseases.clear()
	terrain.soaked.clear()
	FightWeather.forced_snow = -1
	FightWeather.forced_kind = -1
	await _close(screen)


## Auswahl und Meldung des Frosts beantworten
func _answer(option: int, save: bool, image_name: String) -> void:
	for step: Array in [[option, image_name + "_question"], [-1, image_name]]:
		var popup := await _popup()
		if save:
			await get_tree().process_frame
			await _save(step[1])
		popup.chosen.emit(step[0])
		while is_instance_valid(popup) and not popup.is_queued_for_deletion():
			await get_tree().process_frame


func _popup() -> PopupList:
	while true:
		for child in Ui.get_children():
			if child is PopupList and not child.is_queued_for_deletion() and child.visible:
				return child
		await get_tree().process_frame
	return null


func _check_weather() -> void:
	Engine.time_scale = 1.0
	for entry: Array in [[1, 0, "clouds"], [2, 0, "rain"], [3, 0, "heavy_rain"], [4, 1, "snow"]]:
		FightWeather.forced_kind = entry[0]
		FightWeather.forced_snow = entry[1]
		var screen := await _open(5)
		var node: FightWeather = screen.battlefield.get_node("%Board/Weather")
		_expect(node.kind == entry[0] and screen.weather == entry[0], "Wetter %s" % entry[2])
		await get_tree().create_timer(1.5).timeout
		await _save("weather_%s" % entry[2])
		await _close(screen)
	FightWeather.forced_kind = -1
	FightWeather.forced_snow = -1
	# Schalter: ohne Effekte kein Wetter, drinnen nie
	GameState.world.weather_index = 2
	GameState.world.weather_level = 4
	_expect(FightWeather.choose(true, false) in [FightWeather.Kind.HEAVY_RAIN, FightWeather.Kind.SNOW], "Unwetter")
	_expect(FightWeather.choose(false, false) == FightWeather.Kind.CLEAR, "drinnen kein Wetter")
	Settings.rules.fight_weather = RuleOptions.BoardWeather.SNOW_ONLY
	_expect(FightWeather.choose(true, true) == FightWeather.Kind.CLEAR and FightWeather.snowy_boards(), "Nur Schnee: keine Teilchen")
	Settings.rules.fight_weather = RuleOptions.BoardWeather.ORIGINAL
	_expect(not FightWeather.snowy_boards(), "DSA2: kein Schnee")
	Settings.rules.fight_weather = RuleOptions.BoardWeather.MODERN


class Answers extends Dialogs:
	var option := 0

	func message(_text: String, _timeout := 0.0) -> void:
		pass

	func choose(_title: String, _options: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		return option


func _picture() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## Verschiedene Bildpunkte im Bereich der Figur
func _changed(one: Image, two: Image, slot: FightHeroSlot) -> int:
	var area := (slot.get_parent() as Node2D).get_global_transform() * FightCover.area(slot)
	var count := 0
	for y in range(int(area.position.y), int(area.end.y)):
		for x in range(int(area.position.x), int(area.end.x)):
			count += int(not one.get_pixel(x, y).is_equal_approx(two.get_pixel(x, y)))
	return count


func _expect(ok: bool, text: String) -> void:
	if not ok:
		errors += 1
		print("FEHLER: ", text)


func _save(image_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + "terrain_%s.png" % image_name))
