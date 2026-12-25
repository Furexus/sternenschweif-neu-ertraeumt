class_name PackDonkey
extends Resource
## Der Packesel der Gruppe (A127, Nutzerwunsch 22.12.2026, nicht im Original): trägt doppelt so viele Gegenstände wie ein Held im
## Rucksack und bis zu `MAX_LOAD` Unzen. Zu kaufen nur beim Krämer auf dem Marktplatz (`BuildingScreen`), beladen wird er im Inventar
## (ausklappbares Fach, `LootPanel`). Es gibt immer nur einen im Spiel; er gehört der Gruppe (`Party.donkey`), beim Teilen bleibt er
## bei der alten, und wer die letzten Helden einer Gruppe aufnimmt, bekommt ihn mit (`GameState.add_hero`).
##
## Im Kampf steht er mit auf dem Brett (`FightDonkey`), wehrt sich nicht und kann sterben. Seine LE bleiben danach, wie sie sind, und
## steigen mit jedem Tag um `HEAL_PER_DAY`.
##
## Ereignisse, die nach einem Gegenstand fragen, sehen nur ins Gepäck der Helden. Deshalb nimmt er nichts an, was für die
## Geschichte wichtig ist (`LeftItems.is_quest_item`) – und mit ihm kann so auch nichts Wichtiges verloren gehen.

const MONSTER_ID := 216
const MAX_LIFE := 35
const HEAL_PER_DAY := 4
## Doppelt so viele Plätze wie ein Rucksack
const SLOTS := 32
## Unzen
const MAX_LOAD := 4000
## Heller
const PRICE := 3000
const SELL_PRICE := 1500

const TEXT_QUEST_ITEM := "%s behaltet Ihr lieber selbst. Das ist zu wichtig für einen Eselsrücken."
const TEXT_BURNING := "%s in einer Packtasche? Der Esel sieht Euch entsetzt an."
const TEXT_NO_SLOT := "Die Packtaschen sind voll."
const TEXT_TOO_HEAVY := "Der Esel stemmt die Hufe in den Boden und legt die Ohren an. Mehr als %d Unzen trägt er nicht."

@export var life := MAX_LIFE
## Bis dahin hilft „Wunden heilen“ nicht noch einmal (`World.clock.now`, `DonkeyCare`)
@export var treated_until := 0
## Einträge wie Inventarplätze (`LootPanel`): ein stapelbarer Gegenstand mit Anzahl, ein nicht stapelbarer je Stück mit seinen
## Anwendungen
@export var entries: Array[ItemStack] = []


static func is_active() -> bool:
	return not Settings.rules.no_pack_donkey


## Der Esel von `party` (Vorgabe: der aktiven Gruppe), null ohne bzw. wenn der Schalter aus ist
static func of(party: Party = null) -> PackDonkey:
	if not is_active():
		return null
	return (party if party != null else GameState.active()).donkey


## Hat irgendeine Gruppe schon einen?
static func anywhere() -> bool:
	return GameState.groups.any(func(group: Party) -> bool: return group.donkey != null)


## Ein Tag vergeht (`ConditionSystem`)
static func rest_all() -> void:
	for group in GameState.groups:
		if group.donkey != null:
			group.donkey.life = mini(group.donkey.life + HEAL_PER_DAY, MAX_LIFE)


func load_ounces() -> int:
	var total := 0
	for entry in entries:
		total += entry.item.weight_ounces * (entry.count if entry.item.stackable else 1)
	return total


## So viele von `count` Stück passen noch hinauf (`count` ist bei nicht stapelbaren die Zahl der Anwendungen: ganz oder gar nicht)
func room_for(item: Item, count: int) -> int:
	if not refusal(item).is_empty():
		return 0
	if not item.stackable or item.weight_ounces <= 0:
		return count
	@warning_ignore("integer_division")
	return mini(count, (MAX_LOAD - load_ounces()) / item.weight_ounces)


## Warum er `item` nicht nimmt, "" = er nimmt (mindestens) ein Stück
func refusal(item: Item) -> String:
	if item.item_index in [ItemsDSA2.BURNING_TORCH, ItemsDSA2.BURNING_LANTERN]:
		return I18n.t(TEXT_BURNING) % item.item_name
	if LeftItems.is_quest_item(item):
		return I18n.t(TEXT_QUEST_ITEM) % item.item_name
	if load_ounces() + item.weight_ounces > MAX_LOAD:
		return I18n.t(TEXT_TOO_HEAVY) % MAX_LOAD
	if entries.size() >= SLOTS and not (item.stackable and entries.any(func(entry: ItemStack) -> bool: return entry.item == item)):
		return I18n.t(TEXT_NO_SLOT)
	return ""


## Aufladen, was passt; liefert, wie viel davon er genommen hat
func add(item: Item, count: int) -> int:
	var taken := room_for(item, count)
	if taken <= 0:
		return 0
	if item.stackable:
		for entry in entries:
			if entry.item == item:
				entry.count += taken
				return taken
	entries.append(ItemStack.of(item, taken))
	return taken
