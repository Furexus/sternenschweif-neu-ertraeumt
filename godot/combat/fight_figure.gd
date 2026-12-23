@tool
class_name FightFigure
extends AnimatedSprite2D
## Figur auf dem Kampfbrett (Gegner oder Heldenstartplatz), siehe docs/formate/KAMPFSZENEN.md.
##
## Figuren sind Knoten statt Kacheln, weil jede eigene Werte trägt (Gegnerart, Erscheinungsrunde,
## Heldenplatz). Welche IsoFigure gezeigt wird, bestimmt die Unterklasse (`_figure()`); Lage und
## Animation ergeben sich aus `cell` und `facing`. Beim Ziehen im Editor rastet die Figur auf das
## nächste Feld ein. Ein Elternknoten mit y_sort sortiert sie zusammen mit den Objekt-Kacheln
## (Sortierpunkt = Fußpunkt = Knotenposition).

## Blick 0–3 wie in FIGHT.LST: 0 rechts unten (+x), 1 links unten (−y), 2 links oben, 3 rechts oben
@export_enum("SE", "SW", "NW", "NE") var facing := 0:
	set(value):
		facing = value
		update_figure()
## Feld wie im Original: x = Spalte (nach rechts unten), y = Zeile (nach rechts oben)
@export var cell := Vector2i.ZERO:
	set(value):
		cell = value
		position = foot()
## Kampfrunde, in der die Figur erscheint (0 = von Anfang an)
@export var appear_round := 0:
	set(value):
		appear_round = value
		self_modulate.a = 0.6 if value > 0 else 1.0

## Runde, in der die Figur zuletzt pariert hat bzw. (Gegner) zuletzt angegriffen wurde – jede Figur pariert
## einmal je Runde (KAMPF.md 11.2/11.4)
var parried_round := -1
## Zustände (KAMPF.md 14.6) → verbleibende Runden, −1 = bis Kampfende. Bekannt: blinded, asleep,
## petrified, banned, fly_agaric, pacified, bewitched, provoked (A114: kämpft gegen alle), summoned (war beschworen, ohne
## AP), fleeing, dancing, berserk, chameleon,
## weapon_broken, ecliptifactus, fire_ward, axxeleratus
var statuses := {}
## Werteänderungen auf Zeit: {"stat": &"at"/&"pa"/&"rs"/&"mr"/&"damage"/Eigenschaftskürzel,
## "value": int, "rounds": int (−1 = bis Kampfende)}
var modifiers: Array[Dictionary] = []
## Gardianum: verbleibende Schildstärke (CombatMagicDSA2._absorb_by_gardianum); bei „Modern“ mit sichtbarer Kuppel
var gardianum := 0:
	set(value):
		var before := gardianum
		gardianum = value
		MagicDome.update(self, before)
## Kampfrunden, die der Schild des Gardianum noch hält (eine Spielrunde = 50 Kampfrunden)
var gardianum_rounds := 0
## Aktionsphasen und Bewegungspunkte, die in dieser Runde noch übrig sind (KAMPF.md 9.1); gesetzt
## zu Rundenbeginn aus `round_phases()`/`round_bp()`
var phases := 0
var bp := 0
## Hat das Brett über den Rand verlassen (Flucht)
var fled := false


## Blickrichtungen des Stehens im Uhrzeigersinn; die vier Laufrichtungen (FACINGS) liegen auf
## den geraden Plätzen, dazwischen die Zwischenrichtungen fürs Drehen
const RING: Array[String] = ["se", "s", "sw", "w", "nw", "n", "ne", "e"]
## Feldschritt je Blick 0–3 (SO = +x, SW = −y, NW = −x, NO = +y)
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1)]


func _init() -> void:
	centered = false
	if Engine.is_editor_hint():
		set_notify_transform(true)
	else:
		frame_changed.connect(_on_frame_changed)


## Bilder mit einer Marke lösen ein Kampfgeräusch aus (`Fx.fight_marker`, G15.10)
func _on_frame_changed() -> void:
	var iso := sprite_frames as IsoFigure
	if iso != null and is_playing():
		Fx.fight_marker(self, iso.marker(animation, frame))


func _notification(what: int) -> void:
	# Im Editor gezogen: auf das nächste Feld einrasten
	if what == NOTIFICATION_TRANSFORM_CHANGED and position != foot():
		cell = board_to_cell(position - foot() + cell_to_board(cell))


## Fußpunkt eines Feldes relativ zum Knoten "Board" (dort liegt Feld (0, 0) bei (10, 5))
static func cell_to_board(c: Vector2i) -> Vector2:
	return Vector2(10 + 10 * (c.x + c.y), 5 + 5 * (c.x - c.y))


static func board_to_cell(p: Vector2) -> Vector2i:
	var u := (p.x - 10.0) / 10.0
	var v := (p.y - 5.0) / 5.0
	return Vector2i(roundi((u + v) / 2.0), roundi((u - v) / 2.0))


## Felder, die die Figur belegt (Zweifeld-Gegner zusätzlich ihr Hinterfeld)
func occupied_fields() -> Array[Vector2i]:
	return [cell]


## Seitenlänge des Platzes: 1 Feld, 2 × 2 oder 3 × 3 Felder (`square`, unabhängig vom Blick)
func span() -> int:
	return 1


## Belegt 2 × 2 oder mehr Felder
func is_wide() -> bool:
	return span() > 1


## Die Felder (`side` × `side`) zum Ankerfeld `anchor`, dem hintersten von ihnen
static func square(anchor: Vector2i, side := 2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in side:
		for x in side:
			out.append(anchor + Vector2i(x, -y))
	return out


## Ankerfelder, auf denen eine Figur mit `side` × `side` Feldern an `field` grenzt (nicht diagonal)
static func anchors_beside(field: Vector2i, side := 2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for step in STEPS:
		for part in square(Vector2i.ZERO, side):
			var anchor := field + step - part
			if not field in square(anchor, side) and not anchor in out:
				out.append(anchor)
	return out


## Fußpunkt auf dem Brett: Mitte des Felds bzw. des ganzen Platzes (auch der Sortierpunkt)
func foot() -> Vector2:
	return cell_to_board(cell) + Vector2(0, 5 * (span() - 1))


## Das Feld der Figur, von dem aus bzw. auf das hin ein Angriff, Schuss oder Zauber von `from` rechnet: ihr Feld, bei
## großen Figuren das nächste ihrer Felder
func nearest_field(from: Vector2i) -> Vector2i:
	var reach := span() - 1
	return Vector2i(clampi(from.x, cell.x, cell.x + reach), clampi(from.y, cell.y - reach, cell.y))


## Läuft `path` (Nachbarfelder, ohne Startfeld) ab wie im Original:
## Zwei Schritte in dieselbe Richtung spielen am Stück die Zwei-Felder-Animation `double_step`
## (22–28), sonst geht jedes Feld mit `step` (14–20). Den Weg über das Feld zeichnen die Bilder
## selbst; erst wenn die Animation durch ist, springt die Figur auf ihr neues Feld.
## `fps`: Bilder je Sekunde. Wechselt die Richtung, dreht sich die Figur vorher über die
## Zwischenrichtungen des Stehens (z. B. NO → O → SO), je `turn_time` Sekunden.
func walk(path: Array[Vector2i], fps: float, turn_time: float) -> void:
	var i := 0
	while i < path.size():
		var dir := STEPS.find(path[i] - cell)
		if dir < 0:
			push_error("%s: %s ist kein Nachbarfeld von %s" % [name, path[i], cell])
			break
		await turn_to(dir, turn_time)
		var fields := 2 if i + 1 < path.size() and path[i + 1] - path[i] == STEPS[dir] else 1
		var anim := IsoFigure.animation_for("double_step" if fields == 2 else "step", facing)
		if sprite_frames.has_animation(anim):
			play(anim, fps / sprite_frames.get_animation_speed(anim))
			await animation_finished
		cell = path[i + fields - 1]
		i += fields
	update_figure()


## Dreht die Figur über die Zwischenrichtungen zum Blick `dir` (0–3), kürzester Drehsinn
func turn_to(dir: int, turn_time: float) -> void:
	var from := facing * 2
	var diff := posmod(dir * 2 - from, RING.size())
	var step := 1 if diff <= 4 else -1
	for i in range(1, diff if step > 0 else RING.size() - diff):
		stop()
		animation = StringName("stand_" + RING[posmod(from + i * step, RING.size())])
		await get_tree().create_timer(turn_time).timeout
	facing = dir


## Dreht die Figur zum Feld `field` (bei Nachbarfeldern genau, sonst grob)
func face_towards(field: Vector2i, turn_time: float) -> void:
	var delta := field - nearest_field(field)
	var dir := STEPS.find(delta)
	if dir < 0:
		dir = STEPS.find(Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y)))
	await turn_to(dir, turn_time)


## Spielt die Animation `base` in der aktuellen Blickrichtung (bzw. ohne Blick, z. B. „die“) einmal
## ab (`fps` Bilder je Sekunde) und zeigt danach die Ruhelage; fehlt sie der Figur, passiert nichts
func perform(base: String, fps: float) -> void:
	var anim := _animation(base)
	if anim.is_empty():
		return
	play(anim, fps / sprite_frames.get_animation_speed(anim))
	await animation_finished
	update_figure()


## Name der Animation `base` mit Blickrichtung, sonst ohne; leer, wenn die Figur sie nicht hat
func _animation(base: String) -> StringName:
	if sprite_frames == null:
		return &""
	for anim in [IsoFigure.animation_for(base, facing), StringName(base)]:
		if sprite_frames.has_animation(anim):
			return anim
	return &""


# --- Zustände und Werteänderungen (KAMPF.md 14.6) ------------------------------------------------

func add_status(status: StringName, rounds := -1) -> void:
	statuses[status] = rounds


func has_status(status: StringName) -> bool:
	return statuses.has(status)


func remove_status(status: StringName) -> void:
	statuses.erase(status)


func add_modifier(stat: StringName, value: int, rounds := -1, source := &"") -> void:
	modifiers.append({"stat": stat, "value": value, "rounds": rounds, "source": source})


## Werteänderungen einer Quelle (z. B. `&"armatrutz"`) entfernen
func remove_modifiers(source: StringName) -> void:
	for m in modifiers.duplicate():
		if m.get("source", &"") == source:
			modifiers.erase(m)


## Summe der Werteänderungen für `stat`
func modifier(stat: StringName) -> int:
	var total := 0
	for m in modifiers:
		if m.stat == stat:
			total += m.value
	return total


## Neue Kampfrunde: Zustände und Werteänderungen mit Rundendauer laufen ab
func tick_round() -> void:
	if gardianum_rounds > 0:
		gardianum_rounds -= 1
		if gardianum_rounds == 0:
			gardianum = 0
	for status in statuses.keys():
		if statuses[status] > 0:
			statuses[status] -= 1
			if statuses[status] == 0:
				statuses.erase(status)
	for m in modifiers.duplicate():
		if m.rounds > 0:
			m.rounds -= 1
			if m.rounds == 0:
				modifiers.erase(m)


# --- Kampfwerte (docs/regeln/KAMPF.md 11–14); die Unterklassen liefern die Grundwerte -----------

func is_hero() -> bool:
	return false


## Lebt (Tote verschwinden vom Brett bzw. bleiben als Leiche liegen)
func is_alive() -> bool:
	return true


## Lebt die Figur noch, wenn `damage` Schadenspunkte angekommen sind? (Kampfregeln rechnen innerhalb einer Handlung mit
## ausstehendem Schaden, `CombatRules.Context`; muss zu `take_damage` passen)
func alive_after(_damage: int) -> bool:
	return is_alive()


## Kann handeln: lebt, schläft nicht, ist nicht versteinert (Helden: auch nicht bewusstlos)
func is_capable() -> bool:
	return is_alive() and not has_status(&"asleep") and not has_status(&"petrified")


## Bekommt in der Zugfolge Phasen: auf dem Brett, lebt, nicht versteinert, nicht geflohen.
## Schlafende zählen mit (Helden wachen in ihrer Phase vielleicht auf, KAMPF.md 2). Im Hexenknoten (A97) keine Phase.
func takes_phases() -> bool:
	return visible and appear_round == 0 and is_alive() and not fled and not has_status(&"petrified") \
		and not has_status(&"knotted")


## Kämpft auf der Seite der Helden: Helden, solange sie nicht verhext sind; Gegner, die verbündet
## (beschworen) oder verhext sind (Böser Blick)
func fights_for_heroes() -> bool:
	return not has_status(&"bewitched") if is_hero() else has_status(&"ally") or has_status(&"bewitched")


## A114: von den Helden angegriffen, obwohl beschworen, verhext oder besänftigt – kämpft gegen alle
func fights_everyone() -> bool:
	return has_status(&"provoked")


## Aktionsphasen je Runde (KAMPF.md 9.1)
func round_phases() -> int:
	return 1


## Bewegungspunkte je Runde (KAMPF.md 9.1)
func round_bp() -> int:
	return 0


## Bedrohung für die Zielwahl der KI (KAMPF.md 13.1): Stufe · 10
## (Magiekundige bzw. magische Wesen doppelt) + LE + AE
func threat() -> int:
	return 0


## AT, PA und RS mit Zuständen und Werteänderungen: Regel `CombatRules.attack_value` usw. (G18.6, Scheibe 5); die
## Figur liefert die Grundwerte (`base_attack` …)
func attack_value() -> int:
	return GameState.rules.combat.attack_value(self)


func parry_value() -> int:
	return GameState.rules.combat.parry_value(self)


func armour_value() -> int:
	return GameState.rules.combat.armour_value(self)


## Grundwerte ohne Zustände (AT/PA des Waffentalents, RS der Rüstung bzw. des Gegnerblatts)
func base_attack() -> int:
	return _base_attack()


func base_parry() -> int:
	return _base_parry()


func base_armour() -> int:
	return _base_armour()


func magic_resistance() -> int:
	return _base_magic_resistance() + modifier(&"mr")


## Eigenschaft (MU, KL, CH, FF, GE, IN, KK) mit Werteänderungen
func attribute(key: String) -> int:
	return _base_attribute(key) + modifier(StringName(key))


func _base_attack() -> int:
	return 0


func _base_parry() -> int:
	return 0


func _base_armour() -> int:
	return 0


func _base_magic_resistance() -> int:
	return 0


func _base_attribute(_key: String) -> int:
	return 0


## Stufe (Zauberwirkungen wie Fulminictus 3W6 + Stufe)
func level() -> int:
	return 1


## Astralenergie und ihr Verbrauch
func astral() -> int:
	return 0


func spend_astral(_amount: int) -> void:
	pass


## Zauberfertigkeit für einen Spruch (Helden: ZfW; Gegner 0)
func spell_value(_spell: Spell) -> int:
	return 0


## Sperrt Sichtlinien (KAMPF.md 12.3: lebende, handlungsfähige Figuren)
func blocks_sight() -> bool:
	return is_capable()


func display_name() -> String:
	return name


## Schaden eines Treffers gegen `target` vor Abzug des Rüstungsschutzes: {"dice": Anzahl W6, "bonus": Zuschlag}
## (Regel `CombatRules.damage_roll`; manche Waffen wirken gegen bestimmte Gegner anders, KAMPF.md 11.3)
func damage_roll(target: FightFigure = null) -> Dictionary:
	return GameState.rules.combat.damage_roll(self, target)


## Zielgröße für Fernkampfproben auf diese Figur (KAMPF.md 11.3: 2 klein … 5 riesig)
func target_size() -> int:
	return 3


## Zieht Lebensenergie ab und spielt Bewusstlosigkeit bzw. Tod ab
func take_damage(_amount: int) -> void:
	pass


## Heilt Lebensenergie (höchstens bis zum Maximum)
func heal(_amount: int) -> void:
	pass


## Animationen für Angriff und Parade
func attack_animation() -> String:
	return "attack"


func parry_animation() -> String:
	return "parry"


## Die anzuzeigende Figur; überschreiben die Unterklassen
func _figure() -> IsoFigure:
	return null


## Ruhelage: Stehen in Blickrichtung; Unterklassen liefern Liegen bzw. Leiche
func _rest_animation() -> StringName:
	return IsoFigure.animation_for("stand", facing)


func update_figure() -> void:
	var figure := _figure()
	sprite_frames = figure
	if figure == null:
		return
	offset = figure.origin
	var rest := _rest_animation()
	animation = rest if figure.has_animation(rest) else IsoFigure.animation_for("stand", facing)
