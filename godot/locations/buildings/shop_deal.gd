class_name ShopDeal
extends RefCounted
## Ein Geschäft im Ladenbildschirm (`ShopScreen`): was im Raster liegt, was dort unter dem Bild steht,
## wie viel davon in den Korb darf und wie „Feilschen“ (Icon 23) abschließt. Das Original benutzt
## denselben Bildschirm (15 Waren je Seite, Icons 23, 26/27, 28, 8) für den Laden,
## die Reparatur beim Schmied und das Lagerhaus.
##
## Umsetzungen: Kaufen `ShopBuyDeal`, Verkaufen `ShopSellDeal`, Reparatur `RepairDeal`, Einlagern
## `DepositDeal`, Abholen `WithdrawDeal`. Der Korb (`cart`) gehört dem Bildschirm: Schlüssel
## (`key`) → Stück.

## Wie es nach dem Abschluss weitergeht
enum Result {
	## im Bildschirm bleiben (nichts gewählt, abgebrochen)
	OPEN,
	## abgeschlossen, zurück ins Haus
	DONE,
	## hinausgeworfen: auch das Haus verlassen
	THROWN_OUT,
}

const ICON_CONCLUDE := 23
const ICON_NEXT := 26
const ICON_PREVIOUS := 27
const ICON_OTHER_HERO := 28
const ICON_DONE := 8
const PAGE := 15
const MAX_COUNT := 99
## SHOP.LTX: Preise in der Preiseinheit, „Wie viele … zurücklegen?“, Waren und Gewicht im Korb
const SHOP := "SHOP"
const TEXT_PRICE := {Item.PriceUnit.HELLER: 10, Item.PriceUnit.SILVER: 11, Item.PriceUnit.DUCAT: 12}
const TEXT_HOW_MANY_BACK := 13
const TEXT_ITEMS := 57
const TEXT_WEIGHT := 58
const TEXT_OUNCES := 59

## Die Einträge des Rasters (die Umsetzung legt fest, was ein Eintrag ist)
var goods: Array = []


## Vor dem Öffnen (etwa: wer verkauft?); false = gar nicht erst öffnen
func start() -> bool:
	return true


## Kopfzeile (der gewählte Held)
func title() -> String:
	return ""


func item(_index: int) -> Item:
	return null


## Schlüssel im Korb
func key(index: int) -> Variant:
	return index


## Was unter dem Bild steht
func label(_index: int) -> String:
	return ""


## Stückpreis in Heller (Kaufen: was es kostet, Verkaufen: was der Laden zahlt; 0 = kein Handel)
func price(_index: int) -> int:
	return 0


## Preis bzw. Erlös des ganzen Korbs in Heller (ohne Feilschen)
func cart_total(_cart: Dictionary) -> int:
	return 0


## Gewicht des Korbs in Unzen; −1 = ohne Angabe
func cart_weight(_cart: Dictionary) -> int:
	return -1


## Warum `amount` weitere Stück von Eintrag `index` nicht in den Korb dürfen (Meldung), "" = sie dürfen
func add_block(_index: int, _cart: Dictionary, _amount: int) -> String:
	return ""


## Lässt sich der Eintrag in den Korb legen?
func selectable(index: int) -> bool:
	return item(index) != null


## Höchstens so viele Stück in den Korb
func stock(index: int) -> int:
	return 1 if item(index) != null else 0


## Nur ein Eintrag zugleich im Korb (die Reparatur)
func single() -> bool:
	return false


## Linksklick: bis zu `stock` Stück; Stapel fragen nach der Zahl. Liefert, wie viele dazukommen
## sollen (0 = keins).
func amount_to_add(index: int, cart: Dictionary) -> int:
	var left := stock(index) - int(cart.get(key(index), 0))
	if left <= 0:
		return 0
	if left == 1:
		return 1
	return await ask(how_many_text(index), left)


func how_many_text(_index: int) -> String:
	return ""


## Rechts oben: was der Korb gerade bedeutet
func summary(_cart: Dictionary) -> String:
	return ""


## Icons im Bildschirm (ohne Seiten, die setzt der Bildschirm dazu)
func has_other_hero() -> bool:
	return false


## Icon 28: einen anderen Helden wählen; liefert, ob gewechselt wurde
func other_hero() -> bool:
	return false


## Gleich zu `hero` wechseln (Klick aufs Portrait, Pfeiltasten; PT20); false, wenn das Geschäft keinen Helden kennt oder
## er nicht handeln kann
func switch_hero(_hero: Hero) -> bool:
	return false


## Der Held, um den es gerade geht (null: keiner)
func current_hero() -> Hero:
	return null


## Icon 23: abschließen
func conclude(_cart: Dictionary) -> Result:
	return Result.OPEN


## Infozeile beim Darüberfahren
func info(index: int, count: int) -> String:
	var entry := item(index)
	if entry == null:
		return ""
	var text := "%d %s" % [count, NltTexts.noun(NltTexts.text("ITEMS", entry.item_index), count != 1)]
	if entry is Weapon:
		text += ", " + NltTexts.text("GLOBLTXT", 75 + (entry as Weapon).weapon_skill)
	return text


# --- Hilfen für die Umsetzungen ---

## Stück im Korb
static func pieces(cart: Dictionary) -> int:
	var total := 0
	for count: int in cart.values():
		total += count
	return total


## „D 12“, „S 5“, „H 3“ in der Preiseinheit des Gegenstands (SHOP 10–12)
static func price_text(entry: Item, heller: int) -> String:
	var unit := entry.price_unit if heller % entry.price_unit == 0 else Item.PriceUnit.HELLER
	@warning_ignore("integer_division")
	return NltTexts.text(SHOP, TEXT_PRICE[unit]) % (heller / unit)


## Zahleneingabe 1 … `maximum`; 0 bei Abbruch
static func ask(question: String, maximum: int) -> int:
	var value: int = await Ui.number(question, 1, maximum)
	return 0 if value == Ui.CANCELLED else value


static func group() -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in GameState.active().members:
		if hero != null:
			result.append(hero)
	return result


## Ein Held aus `candidates`; null = Abbruch
static func choose_from(title_text: String, candidates: Array[Hero]) -> Hero:
	var names: Array = candidates.map(func(hero: Hero) -> String: return hero.character_name)
	var index: int = await Ui.choose(title_text, names)
	return candidates[index] if index >= 0 else null


## Ein Held der Gruppe, der handeln kann; null = Abbruch
static func choose_able(title_text: String) -> Hero:
	var able: Array[Hero] = []
	able.assign(group().filter(func(hero: Hero) -> bool: return hero.can_act()))
	return await choose_from(title_text, able)


static func hero_named(hero_name: String) -> Hero:
	for hero in group():
		if hero.character_name == hero_name:
			return hero
	return null
