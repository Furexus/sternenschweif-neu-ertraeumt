class_name EventServices
extends RefCounted
## Dienste der Ereignisschicht für Regeln und Weltsysteme (G18.10, CODE_DURCHSICHT S5). Regeln und Weltsysteme kennen
## die Ereignisschicht nicht (ein fester Verweis zöge beim Laden von `World` über die Ereignisse und den Reisemodus
## wieder `World` nach), sie fragen `EventBus.request`; der lädt dieses Skript beim ersten Aufruf (`install`).
##
## - `join_companion(npc_id)`: ein Gast-NPC schließt sich an (`EventHeroes.join_companion`)
## - `run_event(datei, kennung, held)`: ein Ereignis ausführen und abwarten (`EventRunner`)
## - `jail_daily()`: die Hafttage zählen herunter, liefert, ob jemand frei kommt; `jail_released_text()` dazu die
##   Meldung (`CityGuard`)


static func install() -> void:
	EventBus.provide(&"join_companion", func(npc_id: int) -> Hero: return await EventHeroes.join_companion(npc_id))
	EventBus.provide(&"run_event", func(file: Resource, event_id: String, hero: Hero) -> void:
		await EventRunner.new(file, event_id, hero).run())
	EventBus.provide(&"jail_daily", func() -> bool: return CityGuard.daily())
	EventBus.provide(&"jail_released_text", func() -> String: return CityGuard.released_text())
