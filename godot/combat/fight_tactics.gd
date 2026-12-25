class_name FightTactics
extends RefCounted
## Verhalten im Kampf, das nur die verbesserte KI kennt (A6, Nutzerwunsch 25.12.2026, `docs/analyse/13_KAMPF_KI.md`). Für die
## eigenen Helden im Computerkampf: Heilmittel (nur nach Rückfrage, `FightHeroSlot.auto_remedies`), Sichern, geworfene Waffen
## aufheben, Rückzug mit schweren Wunden, dem Packesel beistehen. Für beide Seiten: Türen, Abstand zu Pulverfässern und Feuer.

## Heilmittel, das schwächste zuerst, und wie viele LE jedes ungefähr bringt: Einbeere, getrocknete Einbeere, Wirselkraut, Heiltrank,
## getrocknetes Wirselkraut, starker Heiltrank, Superheiltrank, Wunderkur
const REMEDIES := {60: 3, 309: 7, 61: 10, 145: 10, 267: 14, 146: 20, 296: 40, 236: 200}
## Schwer verletzt: höchstens so ein Teil der LE (oder so wenig, dass die Panik droht)
const BADLY_WOUNDED := 3
## Weiter als so viele Felder weg von den Gegnern braucht sich niemand zurückzuziehen
const RETREAT_FAR := 6
## So viele Schritte weit kommt ein Held dem Esel zu Hilfe
const DONKEY_REACH := 10
## Eine Tür öffnen lohnt, wenn der Weg dadurch mindestens so viele Felder kürzer wird
const DOOR_DETOUR := 6
## So viele Felder Umweg ist es wert, nicht neben einem Pulverfass bzw. (Tiere) neben einem brennenden Fass zu stehen
const POWDER_DETOUR := 3
const FIRE_DETOUR := 8

var ai: FightAI
var screen: FightScreen


func _init(owner: FightAI) -> void:
	ai = owner
	screen = owner.screen


static func badly_wounded(hero: Hero) -> bool:
	return FightPanic.is_desperate(hero) or hero.life * BADLY_WOUNDED <= hero.max_life


# --- Heilmittel ---

## Hat er ein Heilmittel dabei?
static func has_remedy(hero: Hero) -> bool:
	return not _remedy_slot(hero).is_empty()


## Platz des passenden Mittels: das schwächste, das die Wunde schließt, sonst das stärkste
static func _remedy_slot(hero: Hero) -> String:
	var best := ""
	for index: int in REMEDIES:
		var slot_name := hero.slot_of(index)
		if slot_name.is_empty():
			continue
		best = slot_name
		if REMEDIES[index] >= hero.max_life - hero.life:
			break
	return best


## Ein Heilmittel ist nötig: bei schweren Wunden, und neben einem Gegner schon ab der halben LE (ein starker Gegner nimmt sonst den
## Rest in einer Runde)
func needs_remedy(slot: FightHeroSlot) -> bool:
	if badly_wounded(slot.hero):
		return true
	return slot.hero.life * 2 <= slot.hero.max_life and FightDonkey._nearest(slot.cell, _foe_fields(slot)) <= 1


## Verwundet ein Heilmittel nehmen, solange die BP reichen; danach geht die Phase mit den übrigen BP weiter. false = nichts genommen
func drink(slot: FightHeroSlot) -> bool:
	if not slot.auto_remedies or slot.has_status(&"bewitched"):
		return false
	var taken := false
	while slot.bp >= FightScreen.USE_ITEM_BP and slot.is_capable() and needs_remedy(slot):
		var place := _remedy_slot(slot.hero)
		if place.is_empty():
			break
		slot.bp -= FightScreen.USE_ITEM_BP
		taken = true
		await GameState.rules.items.use(slot.hero, place, "", FightScreen.UseWindows.new(screen), true)
		slot.update_figure()
		screen._refresh_active_hero()
	return taken


# --- Sichern, Rückzug ---

## Kein Angriff möglich: sichern (+3 PA), wenn das wirkt (A8)
static func guard(slot: FightHeroSlot) -> void:
	if not Settings.rules.guard_without_effect and not slot.has_status(&"bewitched") and slot.bp >= FightScreen.ATTACK_BP:
		slot.last_action = FightHeroSlot.Action.GUARD
	slot.bp = 0


func _foe_fields(slot: FightHeroSlot) -> Array[Vector2i]:
	var foes: Array[Vector2i] = []
	for foe in ai._candidates(slot, FightAI.Filter.ENEMIES):
		if foe.is_capable() and not foe.has_status(&"fleeing"):
			foes.append_array(foe.occupied_fields())
	return foes


## Schwer verletzte Nahkämpfer gehen hinter die anderen, solange mindestens die Hälfte der Gruppe noch gut steht. true = seine
## Phase ist vorbei
func withdraw(slot: FightHeroSlot) -> bool:
	if not badly_wounded(slot.hero) or slot.has_status(&"bewitched") or slot.has_status(&"banned") or screen.fight_kind == FightScene.Kind.DUEL:
		return false
	var able := screen._hero_slots().filter(func(other: FightHeroSlot) -> bool:
		return other.visible and other.is_capable() and not other.has_status(&"bewitched") and not other.has_status(&"fleeing"))
	var fit := able.filter(func(other: FightHeroSlot) -> bool: return not badly_wounded(other.hero))
	if fit.is_empty() or fit.size() * 2 < able.size():
		return false
	var foes := _foe_fields(slot)
	if foes.is_empty():
		return false
	var friends: Array[Vector2i] = []
	for other: FightHeroSlot in fit:
		friends.append(other.cell)
	var risky := risky_fields(slot)
	var score := func(field: Vector2i) -> float:
		return 2.0 * mini(FightDonkey._nearest(field, foes), RETREAT_FAR) - 0.5 * FightDonkey._nearest(field, friends) - float(risky.get(field, 0))
	var finder := ai._pathfinder(slot)
	var best := slot.cell
	var most: float = score.call(best)
	for field in screen.battlefield.walkable_fields():
		var steps := finder.distance_to(field)
		if steps <= 0 or steps > slot.bp:
			continue
		var value: float = score.call(field) - steps * 0.1
		if value > most:
			most = value
			best = field
	if best == slot.cell:
		if FightDonkey._nearest(slot.cell, foes) <= 1:
			return false   # eingekeilt: weiterkämpfen
		guard(slot)
		return true
	slot.bp -= await screen.terrain.walk(slot, finder.path_to(best))
	guard(slot)
	return true


## Rund um die Gegner ist kein Platz frei: trotzdem aufschließen und dahinter bereitstehen, statt weit weg stehen zu bleiben
func close_up(slot: FightHeroSlot) -> void:
	if slot.has_status(&"banned") or slot.bp <= 0:
		return
	var foes: Array[Vector2i] = []   # auch versteinerte und schlafende: Die gilt es ja noch zu besiegen
	for foe in ai._candidates(slot, FightAI.Filter.ENEMIES):
		if not foe.has_status(&"fleeing"):
			foes.append_array(foe.occupied_fields())
	if foes.is_empty():
		return
	var risky := risky_fields(slot)
	var finder := ai._pathfinder(slot)
	var best := slot.cell
	var least := float(FightDonkey._nearest(best, foes)) + float(risky.get(best, 0))
	var steps_to_best := 0
	for field in screen.battlefield.walkable_fields():
		var steps := finder.distance_to(field)
		if steps <= 0:
			continue
		var value := float(FightDonkey._nearest(field, foes)) + float(risky.get(field, 0))
		if value < least or value == least and steps_to_best > 0 and steps < steps_to_best:
			least = value
			best = field
			steps_to_best = steps
	if best != slot.cell:
		slot.bp -= await screen.terrain.walk(slot, finder.path_to(best).slice(0, slot.bp))


# --- Geworfene Waffe ---

## Ohne Waffe in der Hand: die eigene geworfene aufheben, wenn sie in Reichweite liegt, sonst eine andere aus dem Rucksack ziehen
func fetch_weapon(slot: FightHeroSlot) -> void:
	if slot.hero.item_at(FightHeroSlot.RIGHT_HAND) != null or slot.bp < FightLoot.PICK_UP_BP or slot.has_status(&"bewitched") or screen.brawl != null:
		return
	if FightLoot.is_active() and not slot.has_status(&"banned"):
		var finder := ai._pathfinder(slot)
		for entry: Array in screen.thrown_items:
			var field := FightLoot.field_of(entry)
			if entry[0] != slot or not entry[1] is Weapon or field.x < 0 or _enemy_on(field):
				continue
			var beside: Array[Vector2i] = [field]
			for step in FightFigure.STEPS:
				beside.append(field + step)
			var place := finder.nearest(beside)
			if place.x < 0 or finder.distance_to(place) + FightLoot.PICK_UP_BP > slot.bp:
				continue
			if place != slot.cell:
				slot.bp -= await screen.terrain.walk(slot, finder.path_to(place))
			if screen.terrain.stranded or slot.cell != place:
				slot.bp = 0
				return
			screen.bp_left = slot.bp
			await screen.loot._pick_up(slot, entry, field)
			slot.bp = screen.bp_left
			return
	for place in slot.weapon_choices():
		var weapon := slot.hero.item_at(place) as Weapon
		if weapon != null and not weapon.is_ranged() and not weapon.broken and weapon.weapon_skill != Weapon.WeaponSkill.NONE:
			slot.take_weapon(place)
			slot.bp = maxi(0, slot.bp - 2)
			return


func _enemy_on(field: Vector2i) -> bool:
	var figure := screen._figure_at(field)
	return figure != null and figure.is_alive() and not figure.fights_for_heroes()


# --- Packesel ---

## Steht ein Gegner neben dem Esel, und ist dieser Held der nächste, der nichts zu tun hat? Liefert den Gegner, sonst null
func donkey_threat(slot: FightHeroSlot) -> FightFigure:
	var donkey := FightDonkey.find(screen)
	if not FightDonkey.is_prey(donkey) or slot.has_status(&"bewitched"):
		return null
	for foe in ai._candidates(slot, FightAI.Filter.ENEMIES):
		if foe.has_status(&"fleeing") or not foe.is_capable() or FightAI._adjacent_field(foe, donkey).x < 0:
			continue
		var next: FightHeroSlot = null
		for other in screen._hero_slots():
			if other.visible and other.is_capable() and not other.is_controllable() and other.ranged_weapon() == null \
					and not other.has_status(&"fleeing") and not other.has_status(&"bewitched") and not badly_wounded(other.hero) and not _is_engaged(other) \
					and (next == null or FightAI._gap(other, foe) < FightAI._gap(next, foe)):
				next = other
		if next == slot and FightAI._gap(slot, foe) <= DONKEY_REACH:
			return foe
	return null


func _is_engaged(slot: FightHeroSlot) -> bool:
	return ai._candidates(slot, FightAI.Filter.ENEMIES).any(func(foe: FightFigure) -> bool:
		return foe.is_capable() and FightAI._adjacent_field(slot, foe).x >= 0)


# --- Türen, Pulver, Feuer ---

## Felder, auf denen die Figur ungern stehen bleibt → Umweg, den es ihr wert ist
func risky_fields(figure: FightFigure) -> Dictionary:
	var out := {}
	if Settings.rules.no_new_decorations or figure is FightEnemy and (figure as FightEnemy).enemy.ethereal:
		return out
	for center in screen.terrain.powder_fields():
		for dx in range(-FightTerrain.BLAST_RADIUS, FightTerrain.BLAST_RADIUS + 1):
			for dy in range(-FightTerrain.BLAST_RADIUS, FightTerrain.BLAST_RADIUS + 1):
				if FightTerrain.in_blast(center, center + Vector2i(dx, dy)):
					out[center + Vector2i(dx, dy)] = POWDER_DETOUR
	if figure is FightEnemy and (figure as FightEnemy).enemy.is_animal:
		for field in screen.terrain.burning_fields():
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					out[field + Vector2i(dx, dy)] = FIRE_DETOUR
	return out


## Verkürzt eine geschlossene Tür den Weg zu `goals` deutlich, läuft die Figur hin und öffnet sie. Liefert true, wenn sie dafür
## gelaufen ist oder die Tür geöffnet hat. Tiere, Untote und große Wesen öffnen keine Türen; ist verriegelt (keine Flucht), niemand
func open_door(figure: FightFigure, goals: Array[Vector2i]) -> bool:
	if not screen.can_flee or Settings.rules.no_new_decorations or figure.is_wide() or goals.is_empty() or figure.occupied_fields().size() > 1:
		return false
	if figure is FightEnemy and FightAggro.kind_of(figure as FightEnemy) in [FightAggro.Kind.ANIMAL, FightAggro.Kind.MINDLESS]:
		return false
	var doors := closed_doors()
	if doors.is_empty():
		return false
	var finder := ai._pathfinder(figure)
	var now := finder.nearest(goals)
	var steps := finder.distance_to(now) if now.x >= 0 else 1 << 20
	if steps <= DOOR_DETOUR:
		return false
	var best := []
	for door: Array[Dictionary] in doors:
		var through := ai._pathfinder(figure, false, FightDoors.openings(screen.battlefield, door))
		var place := through.nearest(goals)
		var before := finder.nearest(FightDoors.fields_before(door))
		if place.x < 0 or before.x < 0:
			continue
		var cost := through.distance_to(place) + FightDoors.BP
		if cost + DOOR_DETOUR <= steps and (best.is_empty() or cost < best[0]):
			best = [cost, door, before]
	if best.is_empty():
		return false
	var before: Vector2i = best[2]
	if before != figure.cell:
		var walked := await screen.terrain.walk(figure, finder.path_to(before).slice(0, figure.bp))
		figure.bp = 0 if screen.terrain.stranded else figure.bp - walked
	if figure.cell != before or figure.bp < FightDoors.BP:
		figure.bp = 0
		return true
	figure.bp -= FightDoors.BP
	var door: Array[Dictionary] = best[1]
	await figure.face_towards(figure.cell - FightDoors.front(door[0]), screen.turn_frame_duration)
	FightDoors.open(screen.battlefield, door)
	screen._notice(I18n.t(FightDoors.TEXT_OPENS) % figure.display_name(), 1.5)
	return true


## Alle geschlossenen Türen, jede einmal
func closed_doors() -> Array:
	var out := []
	var seen := {}
	for entry: Dictionary in screen.battlefield.decor_placements:
		var field := Vector2i(int(entry.x), int(entry.y))
		if seen.has(field) or not FightDoors.letter(entry) in ["T", "U"]:
			continue
		var door := FightDoors.closed_at(screen.battlefield, field)
		for part in door:
			seen[Vector2i(int(part.x), int(part.y))] = true
		if not door.is_empty():
			out.append(door)
	return out
