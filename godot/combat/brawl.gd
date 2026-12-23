class_name Brawl
extends RefCounted
## Rauferei ohne Waffen und ohne Tote (A126, Nutzerwunsch 22.12.2026): der Zustand eines solchen Kampfs. Der Kampfbildschirm bekommt ihn
## als Option `brawl`; `running` gilt, solange der Kampf läuft.
##
## - Waffen, Schilde, Munition und Wurfgegenstände liegen am Tisch (`take_weapons`, `return_weapons`): alle kämpfen mit den Händen.
## - Niemand stirbt: Ein Held fällt höchstens auf 1 LE (bewusstlos), ein Gegner geht zu Boden.
## - Die Gegner geben auf, wenn `GIVE_UP_PERCENT` von ihnen höchstens noch `BEATEN_PERCENT` ihrer LE haben.
## - Gezaubert wird nur, was niemandem schadet (`ALLOWED_SPELLS`).
## - „Sich ergeben“ kostet `price` Heller (`FightScreen._surrender`).

const GIVE_UP_PERCENT := 60
const BEATEN_PERCENT := 35
## Heilen, Schutz, Bewegung, Eigenschaften, Hellsicht: Beherrschung, Verwandlung, Verwirrung und Illusionen beenden (1, 4, 5),
## Gardianum, Axxeleratus, Transversalis, Balsam, Hexenspeichel, Klarum Purum, Ruhe Körper, Adleraug, Analüs, Eigenschaften, Exposami,
## Odem Arcanum, Arcano, Armatrutz, die sieben Steigerungen, Feuerbann, Flim Flam
const ALLOWED_SPELLS: Array[int] = [1, 3, 4, 5, 27, 31, 33, 34, 35, 36, 38, 39, 40, 41, 42, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 82]

## Die Rauferei, die gerade läuft (null = keine)
static var running: Brawl = null

## Die Gegner der Reihe nach
var foes: Array[Enemy] = []
## Was es kostet, sich zu ergeben (Heller)
var price := 0
var surrendered := false
## Was am Tisch liegt: [Held, Platz, Gegenstand, Anzahl]
var _table: Array[Array] = []


static func allows_spell(number: int) -> bool:
	return running == null or number in ALLOWED_SPELLS


## „12 Dukaten“, mit Silber und Heller nur, wenn es nicht aufgeht
static func money_text(heller: int) -> String:
	if heller % 100 != 0:
		return GameState.rules.trade.money_text(heller)
	@warning_ignore("integer_division")
	var ducats := heller / 100
	return (I18n.t("%d Dukaten") if ducats != 1 else I18n.t("%d Dukat")) % ducats


static func is_weapon(item: Item) -> bool:
	if item == null:
		return false
	return item is Weapon or item is Armour and (item as Armour).armour_type == Armour.ArmourType.SHIELD \
		or item.item_index in [FightHeroSlot.ARROW, FightHeroSlot.BOLT] or GameState.rules.items.is_throwable(item)


## Die Gegner auf ihre Plätze (die Kampfszene bringt Platzhalter mit)
func dress(enemies: Array) -> void:
	for i in mini(enemies.size(), foes.size()):
		(enemies[i] as FightEnemy).enemy = foes[i]


func take_weapons(heroes: Array[Hero]) -> void:
	for hero in heroes:
		for slot_name: String in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if is_weapon(item):
				_table.append([hero, slot_name, item, hero.count_at(slot_name)])
		for entry in _table:
			if entry[0] == hero:
				hero.set_slot(entry[1], null)


## Alles zurück an seinen Platz; liegt dort inzwischen etwas anderes, in den nächsten freien
func return_weapons() -> void:
	for entry in _table:
		var hero: Hero = entry[0]
		var place: String = entry[1]
		if hero.item_at(place) != null:
			for slot_name: String in Hero.BACKPACK_SLOTS + Hero.HANDS:
				if hero.item_at(slot_name) == null:
					place = slot_name
					break
		if hero.item_at(place) == null:
			hero.set_slot(place, entry[2], entry[3])
	_table.clear()


## Haben genug Gegner genug?
func foes_give_up(enemies: Array) -> bool:
	if enemies.is_empty():
		return false
	var beaten := enemies.filter(func(enemy: FightEnemy) -> bool:
		return enemy.fled or enemy.life * 100 <= enemy.max_life * BEATEN_PERCENT).size()
	return beaten * 100 >= enemies.size() * GIVE_UP_PERCENT
