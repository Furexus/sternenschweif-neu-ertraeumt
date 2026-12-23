class_name DepotStock
extends Resource
## Was in einem Lagerhaus liegt und wie es dem Haus geht (Lagersatz des Originals, 0x16 Byte je
## Lagerhaus, dazu die Gegenstandsdatei; `docs/regeln/GEBAEUDE.md` 6). Steht in
## `WorldState.depots` (Lagerhaus 1–3) und damit im Spielstand.
##
## Das Original lagert nur Gegenstandsnummer und Stückzahl und gibt beim Abholen neue Stücke heraus
##: Der Zustand eines Stücks ginge verloren (F18 – Schlüssel am Bund, Rezepte, Ladungen, Gift,
## Magie, Bruch; Forum B-02). Der Port hebt das Stück selbst mit seinen Anwendungen auf (`items`, `charges`; behoben
## ohne Schalter, F57).

enum State {
	## offen
	OPEN,
	## abgebrannt (DEPOT 5), wird in 6 Monaten wieder aufgebaut
	BURNED,
	## geplündert (DEPOT 6), in 3 Monaten neu eröffnet
	PLUNDERED,
}

@export var state := State.OPEN
## Unglücksuhr (`Clock.now`): offen: ab 30 Tagen danach würfelt das Haus beim Besuch;
## abgebrannt bzw. geplündert: ab hier wieder offen
@export var event_at := 0
## Seit hier liegt die Ware (Satz +8: letztes Einlagern oder Abholen)
@export var since := 0
## Bis hier sind die Lagerkosten bezahlt (nur mit der Korrektur von A24)
@export var paid_until := 0
## Die Posten: Gegenstandsnummer und Stückzahl, ein Posten je eingelagertem Platz
@export var item_ids: Array[int] = []
@export var counts: Array[int] = []
## Je Posten das eingelagerte Stück selbst (mit Zustand) und bei nicht stapelbaren seine Anwendungen (F57). Fehlt ein
## Eintrag (Spielstand von vorher), gilt das Stück nach Nummer.
@export var items: Array[Item] = []
@export var charges: Array[int] = []


func is_empty() -> bool:
	return item_ids.is_empty()


## Das Stück des Postens `index` (eingelagert oder, wenn es fehlt, nach Nummer)
func item_of(index: int) -> Item:
	if index < items.size() and items[index] != null:
		return items[index]
	return Database.item(item_ids[index])


## Anwendungen des nicht stapelbaren Postens `index`; −1 = nicht bekannt (Anfangswert des Gegenstands)
func charges_of(index: int) -> int:
	return charges[index] if index < charges.size() else -1


func remove_lot(index: int) -> void:
	item_ids.remove_at(index)
	counts.remove_at(index)
	if index < items.size():
		items.remove_at(index)
	if index < charges.size():
		charges.remove_at(index)


func clear() -> void:
	item_ids.clear()
	counts.clear()
	items.clear()
	charges.clear()
