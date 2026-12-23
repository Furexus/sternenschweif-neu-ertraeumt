class_name EventGroups
extends RefCounted
## Gruppen im Ereignisläufer (G5.6): die Knoten `split_group` („Gruppe teilen“),
## `join_groups` („Gruppen vereinen“) und `move_groups` („Gruppen versetzen“)
## sowie die Engine-Funktionen mit eigener Logik einzelner Orte (über `EventEngine`): Illusionswand, Fallen-Treppe,
## Kobold, Grube der Binge und der Hakenhalter am Gitter (FN1-5/FN1-6). „Andere Gruppen“ sind die übrigen
## Gruppen mit Helden auf derselben Karte wie die aktive.
##
## Engine-Auswirkungen: `push_groups_out_of`, `scatter_groups`, `kobold_scatter`, `relocate_map_groups`, `pit_cross`, `pit_fall`, `hook_holder`,
## `hook_holder_damage`. Abfragen: `other_groups_here`, `group_on_field`, `no_group_on`, `unfit_heroes`,
## `available_heroes_without_npc_at_least`, `hook_holder_on`, `hook_holder_in_moving_group`, `hook_holder_other_group`.
## Platzhalter `{hook_holder}`, `{pit_hero}`, `{unfit_hero}` (mit Pronomen) löst `EventPlaceholders` hierüber auf.

const EFFECTS: PackedStringArray = ["push_groups_out_of", "scatter_groups", "kobold_scatter", "relocate_map_groups", "hook_holder",
	"hook_holder_damage", "pit_cross", "pit_fall"]
const QUERIES: PackedStringArray = ["several_groups", "other_groups_here", "group_on_field", "no_group_on", "unfit_heroes", "hook_holder_on",
	"hook_holder_in_moving_group", "hook_holder_other_group", "available_heroes_without_npc_at_least"]

## Abschied des Kobolds (B3-12) je Unhöflichkeit: [Karte, Feld] der Teile; ab 3 einzeln der Reihe nach
## (ein siebter Held läse im Original über das Tabellenende hinaus, hier bleibt er beim letzten Ziel)
const KOBOLD_TARGETS := {
	0: [["BINGE3", Vector2i(18, 13)]],
	1: [["BINGE3", Vector2i(18, 13)], ["BINGE3", Vector2i(11, 6)]],
	2: [["BINGE2", Vector2i(9, 4)], ["BINGE4", Vector2i(18, 5)]],
	3: [["BINGE3", Vector2i(10, 1)], ["BINGE3", Vector2i(18, 13)], ["BINGE3", Vector2i(11, 6)], ["BINGE2", Vector2i(9, 4)],
		["BINGE4", Vector2i(18, 5)], ["BINGE4", Vector2i(2, 1)]],
}
## A66 (G20.3, Forum C-18): das Ziel (9,4) in Ebene 2 ist eine rundum geschlossene Kammer (ein Feld, nur Transversalis führt
## hinaus; geprüft 02.12.2026 mit einer Flutfüllung über die Begehbarkeit). Modern landet dort niemand, sondern auf (11,6) in
## Ebene 3, einem Ziel derselben Tabelle
const KOBOLD_CLOSED := ["BINGE2", Vector2i(9, 4)]
const KOBOLD_INSTEAD := ["BINGE3", Vector2i(11, 6)]
## Grube der Binge, Ebene 4 (B4-10): die Grube und die Landefelder links und rechts
const PIT := Vector2i(11, 14)
const PIT_LEFT := Vector2i(10, 14)
const PIT_RIGHT := Vector2i(12, 14)
## Der Held, der die Haken hält (FN1-5): Merker in `Hero.event_states`
const HOOK_HOLDER := &"hook_holder"


func handlers() -> Dictionary:
	return {"split_group": _split_group, "join_groups": _join_groups, "move_groups": _move_groups}


## Gruppe teilen: die Helden (`who`: `ref` ein Held aus einem Knoten, `unfit` alle nicht verfügbaren, `each` jeder außer
## dem ersten einzeln) bilden je eine eigene Gruppe am Ort der aktiven, die aktive bleibt. `with_guest`: der Gast geht
## mit; `keep_able`: nur, solange danach in der aktiven Gruppe noch jemand handeln kann (B6-2); `move`: die neue Gruppe
## steht danach auf `location`/`x`/`y`/`dir`. „not_split“, wenn niemand abgespalten wurde (allein, sechs Gruppen …).
func _split_group(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var parts: Array = []
	match node.get("who", "ref"):
		"unfit":
			parts.append(unfit_heroes())
		"each":
			for hero in GameState.active().members.slice(1):
				parts.append([hero])
		_:
			var hero := runner.hero_of(node.get("ref"))
			if hero != null and hero.npc_id == 0 and hero.group == GameState.active_group + 1:
				parts.append([hero])
	var split := false
	for part: Array in parts:
		var heroes: Array[Hero] = []
		heroes.assign(part)
		if node.get("keep_able", false) and not GameState.active().members.any(func(member: Hero) -> bool:
				return member != null and member.can_act() and not member in heroes):
			continue
		var index := GameState.split_off(heroes, node.get("with_guest", false))
		if index < 0:
			continue
		split = true
		if node.get("move", false):
			var group := GameState.groups[index]
			if not str(node.get("location", "")).is_empty():
				group.map = str(node.location)
			# Formeln erlaubt, z. B. `party_x` (Spalte der Gruppe)
			group.field = Vector2i(EventFormula.evaluate(runner, node.get("x", 0)),
				EventFormula.evaluate(runner, node.get("y", 0)))
			if node.get("dir") is int:
				group.facing = node.dir
	return "out" if split else "not_split"


## Gruppen vereinen: alle Gruppen am selben Ort (`GroupChoices.same_place`), mit `field` auch die auf (`x`, `y`) dieser
## Karte (Grube B4-10), schließen sich der aktiven an
func _join_groups(_runner: EventRunner, _id: String, node: Dictionary) -> String:
	if node.get("field", false):
		for i in groups_on(Vector2i(int(node.get("x", 0)), int(node.get("y", 0))), false):
			GameState.groups[i].copy_place(GameState.active())
	GroupChoices.merge_here()
	return "out"


## Gruppen versetzen: die anderen (`which: others`) bzw. alle Gruppen (`all`) auf den Feldern `from` („18,11-13; 12,5“)
## der Karte der aktiven landen auf (`x`, `y`); die aktive wechselt dabei das Feld in der 3D-Ansicht
func _move_groups(_runner: EventRunner, _id: String, node: Dictionary) -> String:
	var to := Vector2i(int(node.get("x", 0)), int(node.get("y", 0)))
	var from: Array[Vector2i] = []
	for spec in str(node.get("from", "")).split(";", false):
		from.append_array(fields(spec.strip_edges()))
	for field in from:
		_move_others(field, to)
	if node.get("which", "others") == "all" and GameState.active().field in from:
		EventLocation.travel("", to, -1)
	return "out"


## `hero`: der Held des Knotens (`target: ref`)
static func effect(runner: EventRunner, name: String, args: Array, hero: Hero = null) -> void:
	match name:
		"pit_cross":
			# Sprung über die Grube: auf die andere Seite (Anlaufseite = Seite der Gruppe); angeseilt die ganze Gruppe,
			# sonst der Springer allein (eigene Gruppe, wenn sie größer ist)
			var landing := PIT_RIGHT if GameState.active().field.x < PIT.x else PIT_LEFT
			if args.is_empty() or args[0] == "party" or hero == null:
				EventLocation.travel("", landing, -1)
			else:
				_place_alone(hero, landing)
		"pit_fall":
			# Ohne Seil misslungen: der Springer liegt tot als eigene Gruppe in der Grube
			if hero != null:
				_place_alone(hero, PIT)
		"push_groups_out_of":
			# Wer in der Wand stand, landet auf der Seite der Gruppe ((29,14) → (29,15), sonst (27,15))
			var wall := Vector2i(int(args[0]), int(args[1]))
			_move_others(wall, wall + Vector2i(1 if GameState.active().field.x > wall.x else -1, 0))
		"scatter_groups":
			_scatter(args.map(func(arg: Variant) -> Vector2i:
				return Vector2i(str(arg).get_slice(",", 0).to_int(), str(arg).get_slice(",", 1).to_int())))
		"relocate_map_groups":
			# Gruppen auf Karte args[0] (nicht die aktive) auf dasselbe Feld der Karte args[1], z. B. Wasserrad B5-4:
			# volles Becken BINGE6B → leeres Becken BINGE6A
			_relocate_map_groups(str(args[0]), str(args[1]))
		"kobold_scatter":
			_kobold_scatter(runner.counter(str(args[0])) if not args.is_empty() else 0)
		"hook_holder":
			for member in GameState.all_heroes():
				member.event_states.erase(HOOK_HOLDER)
			var holder := EventEngine.hero_arg(runner, args[0]) if not args.is_empty() and args[0] != "none" else null
			if holder != null:
				holder.event_states[HOOK_HOLDER] = 1
		"hook_holder_damage":
			var holder := hook_holder()
			if holder != null:
				var messages: Array[String] = []
				GameState.rules.conditions.damage(holder, EventFormula.evaluate(runner, args[0] if not args.is_empty() else 1),
					messages)


static func query(runner: EventRunner, name: String, args: Array) -> bool:
	match name:
		"several_groups":   # mehr als eine Gruppe (Outro)
			return GameState.used_groups().size() > 1
		"other_groups_here":
			return not GroupChoices.groups_here().is_empty()
		"group_on_field":
			return not groups_on(Vector2i(int(args[0]), int(args[1])), true).is_empty()
		"no_group_on":
			return args.all(func(arg: Variant) -> bool:
				return fields(str(arg)).all(func(field: Vector2i) -> bool: return groups_on(field, true).is_empty()))
		"available_heroes_without_npc_at_least":
			return GameState.active().members.filter(func(member: Hero) -> bool:
				return member != null and member.is_available()).size() >= EventFormula.evaluate(runner, args[0])
		"unfit_heroes":
			return EventConditions.compare(unfit_heroes().size(), str(args[0]), EventFormula.evaluate(runner, args[1]))
		"hook_holder_on":
			var holder := hook_holder()
			return holder != null and _group_index(holder) in groups_on(Vector2i(int(args[0]), int(args[1])), true)
		"hook_holder_in_moving_group":
			var holder := hook_holder()
			return holder != null and _group_index(holder) == GameState.active_group
		"hook_holder_other_group":
			var holder := hook_holder()
			return holder != null and _group_index(holder) >= 0 and _group_index(holder) != GameState.active_group
	return false


## Platzhalter: der Hakenhalter, der Held in der Grube (B4-10: der erste der Gruppe auf (11,14)), der eine nicht
## verfügbare Held (B6-2)
static func placeholder_hero(placeholder: String) -> Hero:
	match placeholder:
		"hook_holder":
			return hook_holder()
		"pit_hero":
			for i in groups_on(PIT, false):
				return GameState.groups[i].members[0]
		"unfit_hero":
			var unfit := unfit_heroes()
			return unfit[0] if not unfit.is_empty() else null
	return null


## „18,11-13“ → (18,11), (18,12), (18,13); „26,2“ → (26,2); Bereiche auch in x („3-5,7“)
static func fields(spec: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var xs := _range(spec.get_slice(",", 0))
	var ys := _range(spec.get_slice(",", 1))
	for x in xs:
		for y in ys:
			result.append(Vector2i(x, y))
	return result


## Indizes der Gruppen mit Helden auf `field` der Karte der aktiven Gruppe (`with_active`: die aktive mitzählen)
static func groups_on(field: Vector2i, with_active: bool) -> Array[int]:
	var result: Array[int] = []
	var map := GameState.active().map
	for i in GameState.used_groups():
		var group := GameState.groups[i]
		if (with_active or i != GameState.active_group) and group.map == map and group.field == field and group.building == 0:
			result.append(i)
	return result


## Die nicht verfügbaren Helden der aktiven Gruppe (tot, bewusstlos, versteinert), ohne den Gast
static func unfit_heroes() -> Array[Hero]:
	var result: Array[Hero] = []
	result.assign(GameState.active().members.filter(func(hero: Hero) -> bool: return hero != null and not hero.is_available()))
	return result


static func hook_holder() -> Hero:
	for hero in GameState.all_heroes():
		if hero.event_states.get(HOOK_HOLDER, 0) != 0:
			return hero
	return null


## `hero` als eigene Gruppe auf `field` dieser Karte; ist er allein, zieht die ganze Gruppe dorthin
static func _place_alone(hero: Hero, field: Vector2i) -> void:
	var index := GameState.split_off([hero])
	if index < 0:
		EventLocation.travel("", field, -1)
	else:
		GameState.groups[index].field = field


## Andere Gruppen von `from` nach `to` (gleiche Karte, Blick bleibt)
static func _move_others(from: Vector2i, to: Vector2i) -> void:
	for i in groups_on(from, false):
		GameState.groups[i].field = to


## Alle Gruppen außer der aktiven von Karte `from` auf dasselbe Feld der Karte `to` (Blick bleibt)
static func _relocate_map_groups(from: String, to: String) -> void:
	for i in GameState.groups.size():
		var group: Party = GameState.groups[i]
		if i != GameState.active_group and group.map == from and not group.members.is_empty():
			group.map = to


## Fallen-Treppe FN1-3: jeder Held eine eigene Gruppe, jede Gruppe auf diesem Feld auf ein zufälliges Feld der
## Liste (die aktive Gruppe zuletzt, ihr Bild wechselt)
static func _scatter(targets: Array) -> void:
	if targets.is_empty():
		return
	var party := GameState.active()
	for hero in party.members.duplicate().slice(1):
		GameState.split_off([hero])
	var dice := GameState.rules.dice
	for i in groups_on(party.field, false):
		GameState.groups[i].field = targets[dice.about(I18n.t("Falle: Feld der Gruppe")).roll(targets.size()) - 1]
	EventLocation.travel("", targets[dice.about(I18n.t("Falle: Feld der Gruppe")).roll(targets.size()) - 1], -1)


## Abschied des Kobolds Mumpitz (B3-12): je Unhöflichkeit die ganze Gruppe, zwei Hälften oder jeder Held einzeln
## an die Ziele `KOBOLD_TARGETS`; die erste Hälfte bzw. der erste Held bleibt die aktive Gruppe
static func _kobold_scatter(rudeness: int) -> void:
	var targets: Array = KOBOLD_TARGETS[clampi(rudeness, 0, 3)]
	if not Settings.rules.kobold_closed_chamber:
		targets = targets.map(func(target: Array) -> Array: return KOBOLD_INSTEAD if target == KOBOLD_CLOSED else target)
	var party := GameState.active()
	var parts: Array = []
	if targets.size() == 1 or party.members.size() == 1:
		parts.append(party.members.duplicate())
	elif rudeness < 3:
		@warning_ignore("integer_division")
		var half := (party.members.size() + 1) / 2
		parts.append(party.members.slice(0, half))
		parts.append(party.members.slice(half))
	else:
		for hero in party.members:
			parts.append([hero])
	for p in range(parts.size() - 1, 0, -1):
		var heroes: Array[Hero] = []
		heroes.assign(parts[p])
		var index := GameState.split_off(heroes)
		if index >= 0:
			var target: Array = targets[mini(p, targets.size() - 1)]
			GameState.groups[index].map = target[0]
			GameState.groups[index].field = target[1]
	EventLocation.travel(targets[0][0], targets[0][1], -1)


static func _group_index(hero: Hero) -> int:
	if hero == GameState.guest:
		return hero.group - 1 if hero.group >= 1 else GameState.active_group
	return hero.group - 1 if hero.group >= 1 else -1


static func _range(text: String) -> Array[int]:
	var result: Array[int] = []
	var bounds := text.split("-")
	for value in range(bounds[0].to_int(), bounds[-1].to_int() + 1):
		result.append(value)
	return result
