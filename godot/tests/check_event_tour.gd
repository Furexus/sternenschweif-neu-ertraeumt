extends Node
## Ereignis-Rundgang (G18.12, `EventTour`): jede Auslöser-Ebene jeder Karte im echten Spiel auslösen, je Karte ab dem
## ersten Kontrollpunkt des Gesamtlaufs dort (erst `CheckBot` laufen lassen), danach jedes feste Reiseereignis der
## Weltkarte (`TravelTour`). Berichte nach user://test_logs/event_tour.txt bzw. travel_tour.txt; Exitcode 1, wenn ein
## Ereignis an seinem Auslöser nicht startet oder eine Invariante verletzt ist.
##
##     Godot --headless --path godot res://tests/CheckEventTour.tscn [-- --maps=KVIRASIM,BINGE | --travel]
##
## `--maps=…` nur diese Karten (ohne Reise), `--travel` nur die Reise.
##
## Nicht im Standardlauf des Testläufers (`RunTests -- --only=CheckEventTour`).

const TIMEOUT_SECONDS := 7200
## Nicht im Standardlauf des Testläufers
const ON_DEMAND := true


func _ready() -> void:
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	for i in 10:
		await get_tree().process_frame
	var only := PackedStringArray()
	var travel_only := "--travel" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--maps="):
			only = arg.trim_prefix("--maps=").split(",", false)
	var bot := WalkthroughBot.new(get_tree())
	var ok := true
	var errors := 0
	if not travel_only:
		var tour := EventTour.new(bot)
		ok = await tour.run(only)
		errors += tour.errors
		print("Bericht: %s" % ProjectSettings.globalize_path(EventTour.REPORT))
	if only.is_empty():
		var travel := TravelTour.new(bot)
		ok = await travel.run_travel() and ok
		errors += travel.errors
		print("Bericht: %s" % ProjectSettings.globalize_path(TravelTour.TRAVEL_REPORT))
	bot.finish()
	print("Fehler: %d" % errors)
	get_tree().quit(0 if ok else 1)
