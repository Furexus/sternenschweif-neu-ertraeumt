class_name TimerSystem
extends Node
## Zeitgeber (Teil des Autoloads `World`, G2.4): Countdowns in Ticks des Originals, die mit der Uhr
## ablaufen (die vergangenen Ticks werden abgezogen, nie unter 0). Das Original hat 50 Plätze; hier tragen sie
## Namen und liegen im Weltzustand (`WorldState.timers`), also im Spielstand. Dazu laufen die Zähler der
## Ereignisse ab, die der Merkerkatalog als Zeitgeber führt (z. B. `lowangen_well_healing_timer`).
##
## Bekannte Plätze: 0 `no_magic` (keine Magie, Rondra-Wunder), 1–5 Wasser finden, Schutz zu Wasser,
## Jagdglück, Nachtschutz, Schutz vor Untoten, 10–25 Sperren der Tempelwunder (Namen in `TempleDSA2`), 26
## Sturmgebrüll, 27 Silentium, 29–37
## Ereignisse (Blutzinnen, Lowangen); `GEBAEUDE.md` §8. Belegt werden sie mit den Systemen, die sie
## setzen (Tempel G7, Lager G5, Ereignisse G6).

const NO_MAGIC := &"no_magic"
## Platz 26 Sturmgebrüll, 27 Silentium (`MagicDSA2`)
const STORM_ROAR := &"storm_roar"
const SILENTIUM := &"silentium"

var _flag_timers: Array[StringName] = []


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).advanced.connect(_on_advanced)


## Zeitgeber `name` auf `ticks` setzen (0 = aus)
func start_timer(timer_name: StringName, ticks: int) -> void:
	if ticks > 0:
		GameState.world.timers[timer_name] = ticks
	else:
		GameState.world.timers.erase(timer_name)


## Verbleibende Ticks, 0 = abgelaufen
func remaining(timer_name: StringName) -> int:
	return GameState.world.timers.get(timer_name, 0)


func is_running(timer_name: StringName) -> bool:
	return remaining(timer_name) > 0


func _on_advanced(before: int, after: int, _seconds: int) -> void:
	var elapsed := Clock.ticks(after) - Clock.ticks(before)
	if elapsed <= 0:
		return
	var world := GameState.world
	for timer_name: StringName in world.timers.keys():
		start_timer(timer_name, world.timers[timer_name] - elapsed)
	for timer_name in _catalog_timers():
		if world.flag(timer_name) > 0:
			world.set_flag(timer_name, maxi(0, world.flag(timer_name) - elapsed))


## Zähler der Ereignisse, die mit der Spielzeit herunterzählen (Merkerkatalog)
func _catalog_timers() -> Array[StringName]:
	if _flag_timers.is_empty():
		for entry in Database.flags().entries():
			if entry.is_timer:
				_flag_timers.append(entry.name)
	return _flag_timers
