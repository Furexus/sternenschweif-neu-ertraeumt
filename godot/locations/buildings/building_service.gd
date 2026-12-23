class_name BuildingService
extends RefCounted
## Die Dienste einer Gebäudeart (Tempel `TempleService`, Herberge `InnService`, …): `BuildingScreen`
## fragt beim Betreten, ob die Gruppe hinein darf, zeigt die Icons des Menüs und reicht jeden Klick
## hierher weiter. Wer nichts davon braucht, überschreibt es nicht.

## Der Datensatz des Hauses
var data: BuildingData
## Der Dienst schickt die Gruppe hinaus (nach einem Icon prüft `BuildingScreen` das)
var wants_leave := false


func _init(building: BuildingData) -> void:
	data = building


## Darf die Gruppe hinein? Sonst zeigt der Dienst selbst die Abfuhr.
func may_enter() -> bool:
	return true


## Gleich nach dem Betreten (der Spielbeginn im Tempel)
func entered() -> void:
	pass


## Die Icons des Menüs; leer = die festen Icons der Gebäudeart (`BuildingScreen.ICONS`)
func icons() -> Array[int]:
	return []


## Ein Icon des Menüs; liefert false, wenn der Dienst es (noch) nicht bedient
func on_icon(_icon: int) -> bool:
	return false


## Darf die Gruppe gehen? Sonst sagt der Dienst, warum nicht.
func can_leave() -> bool:
	return true


## Der Besuch für den Spielstand (`BuildingScreen.save_state`); Dienste mit eigenem Stand überschreiben beides
func save_state() -> Dictionary:
	return {}


func restore(_state: Dictionary) -> void:
	pass


## Nach dem Laden: ein Gespräch oder Ereignis dieses Dienstes lief zu Ende (`EventRunner.after`, Art `kind`)
func after_resumed(tag: Dictionary, _runner: EventRunner) -> void:
	if str(tag.get("kind", "")) == "leave":
		wants_leave = true


## Ein Held der aktiven Gruppe nach Frage `title`; null bei Abbruch
## `casters_only`: Nicht-Zauberkundige gesperrt mit Grund (Playtest 21.12.2026)
func choose_hero(title: String, casters_only := false) -> Hero:
	var members := GameState.active().members
	var names := members.map(func(hero: Hero) -> String: return hero.character_name)
	var index: int
	if casters_only:
		var locks := LocationMenu.caster_locks(members)
		index = await Ui.choose(title, names, locks.locked, locks.tooltips)
	else:
		index = await Ui.choose(title, names)
	return members[index] if index >= 0 else null
