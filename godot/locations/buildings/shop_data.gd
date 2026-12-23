@tool
class_name ShopData
extends BuildingData
## Laden (SHOP.DAT, `docs/regeln/HANDEL.md`).

enum Kind { NONE, WEAPONS, HERBS, GENERAL }
## A97 (T-08): Hehler aus einem Ereignis – GOODS kauft Orkwaren und Schmuck, WEAPONS Waffen, beide zum 1,5-fachen
## Preis und ohne Angebot; FOOD verkauft nur, was `extra_items` nennt, und kauft Nahrung zum festen Preis `fence_food_price`
enum Fence { NONE, GOODS, WEAPONS, FOOD }

@export var kind := Kind.NONE
## Sortimentsschwelle: der Laden fuehrt jeden Gegenstand seiner Art, dessen Verfuegbarkeit
## (`sortiment_id`) mindestens diesen Wert hat
@export var assortment_threshold := 0
## Gegenstaende, die der Laden zusaetzlich immer fuehrt
@export var extra_items: Array[Item] = []
## Aufschlag beim Kaufen in Prozent auf den Grundpreis, getrennt fuer Waren und Nahrung
@export var markup_percent := 0
@export var food_markup_percent := 0

## Sonderladen aus einem Ereignis (die Läden hinter den Gesprächen in Lowangen, LW20): ohne Öffnungszeiten
var special := false
## Sonderladen: höchstens so viele Rucksackplätze Ware je Besuch (SHOP 60), 0 = ohne Grenze. Ist die Grenze nach einem
## Kauf erreicht, ist der Besuch vorbei.
var basket_limit := 0
## Rucksackplätze, die in diesem Besuch schon gekauft sind
var visit_slots := 0
## Nachlass auf alle Kaufpreise in Prozent (aus einem Ereignis, z. B. Gerlanje für eine Hexe, A97); 0 = keiner
var discount_percent := 0
## A97 (T-08): Hehler (siehe `Fence`) und was der Essenshändler für ein Stück Nahrung zahlt (Heller)
var fence := Fence.NONE
var fence_food_price := 0
## Feste Kaufpreise in Heller je Gegenstandsnummer (aus einem Ereignis), vor Nachlass und Schwierigkeitsgrad
var fixed_prices: Dictionary[int, int] = {}
