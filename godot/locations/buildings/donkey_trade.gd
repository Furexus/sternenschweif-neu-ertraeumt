class_name DonkeyTrade
extends RefCounted
## Packesel kaufen und zurückgeben (A127, Nutzerwunsch 22.12.2026): nur an den Ständen der Krämer auf dem Marktplatz, nicht in den
## Krämerläden. Fester Preis (`PackDonkey.PRICE`); zurück nimmt der Händler nur einen abgeladenen Esel, zum halben Preis.

## Eigenes Symbol (`tools/esel_grafik.py --symbole`)
const ICON := 901
const TEXT_OFFER := "Hinter dem Stand steht ein grauer Esel, angebunden an einen Karren, und kaut an der Plane. »%s«, sagt der Händler. »Gutmütig, trittfest, und tragen kann er mehr als zwei von Euch zusammen. Nur kämpfen tut er nicht. Darauf müsst Ihr achten.« Wollt Ihr den Esel kaufen?"
const TEXT_TOO_POOR := "So viel habt Ihr nicht. Der Esel kostet %s."
const TEXT_BOUGHT := "Der Händler drückt Euch den Strick in die Hand. Der Esel sieht Euch an, seufzt und trottet hinterher. (Beladen könnt Ihr ihn im Inventar, im Fach neben dem Rucksack.)"
const TEXT_ELSEWHERE := "»Ihr habt doch schon einen Esel. Holt den erst ab, wo Ihr ihn gelassen habt. Zwei von der Sorte, und Ihr kommt nie wieder vom Fleck.«"
const TEXT_SELL := "»Ist das nicht einer von meinen? Für %s nehme ich ihn zurück.« Der Esel stellt die Ohren auf. Wollt Ihr ihn wirklich hierlassen?"
const TEXT_SELL_LOADED := "»Zurücknehmen? Gern. Aber ladet ihn vorher ab.«"
const TEXT_SOLD := "Ihr bekommt %s. Der Esel sieht Euch lange nach."


static func offered(shop: ShopData) -> bool:
	return PackDonkey.is_active() and shop != null and shop.kind == ShopData.Kind.GENERAL and shop.index == GameState.rules.trade.market_shop()


static func run() -> void:
	var party := GameState.active()
	if party.donkey != null:
		await _sell(party)
		return
	if PackDonkey.anywhere():
		await Ui.message(I18n.t(TEXT_ELSEWHERE))
		return
	var price := Brawl.money_text(PackDonkey.PRICE)
	if not await Ui.confirm(I18n.t(TEXT_OFFER) % price):
		return
	if not GameState.rules.trade.pay(party, PackDonkey.PRICE):
		await Ui.message(I18n.t(TEXT_TOO_POOR) % price)
		return
	party.donkey = PackDonkey.new()
	GameState.groups_changed.emit()
	await Ui.message(I18n.t(TEXT_BOUGHT))


static func _sell(party: Party) -> void:
	if not party.donkey.entries.is_empty():
		await Ui.message(I18n.t(TEXT_SELL_LOADED))
		return
	var price := Brawl.money_text(PackDonkey.SELL_PRICE)
	if not await Ui.confirm(I18n.t(TEXT_SELL) % price):
		return
	party.donkey = null
	GameState.rules.trade.receive(party, PackDonkey.SELL_PRICE)
	GameState.groups_changed.emit()
	await Ui.message(I18n.t(TEXT_SOLD) % price)
