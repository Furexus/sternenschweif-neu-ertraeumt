class_name DonkeyCare
extends RefCounted
## Den Packesel versorgen (Nutzerwunsch 25.12.2026, außerhalb des Kampfs): „Wunden heilen“, Balsam und Hexenspeichel und
## Heiltränke. Zauber und Tränke wirken auf einen Stellvertreter (`patient`), damit dieselben Regeln und Texte gelten wie bei Helden;
## danach übernimmt `take_over` seine LE.

## „Wunden heilen“: Proben und Wirkung wie bei Helden (`HealingSkills.heal_wounds`), aber ohne Wundfieber; einmal in 24 Stunden
const BLOCK_SECONDS := 24 * 3600
const FAILURE_DAMAGE := 3
## Balsam, Hexenspeichel
const SPELLS: Array[int] = [33, 34]
## Heiltrank, starker Heiltrank, Superheiltrank, Wunderkur
const POTIONS: Array[int] = [145, 146, 236, 296]
const MARK := &"pack_donkey"

const TEXT_NAME := "Packesel"
const TEXT_HEALTHY := "Eurem Packesel fehlt nichts."
const TEXT_TOO_SOON := "Die Wunden Eures Packesels sind frisch versorgt. Mehr könnt Ihr heute nicht für ihn tun."
const TEXT_NO_LUCK := "%s findet bei dem unruhigen Tier keinen Ansatz. Die Wunden bleiben, wie sie sind."
const TEXT_HURT := "Der Esel tritt aus, und die Wunden reißen wieder auf. Er verliert %d LE."
const TEXT_HEALED := "%s versorgt die Wunden Eures Packesels. Er gewinnt %d LE zurück."


## Der Esel der Gruppe von `helper`, null ohne
static func donkey_of(helper: Hero) -> PackDonkey:
	return PackDonkey.of() if helper in GameState.active_heroes() else null


static func patient(donkey: PackDonkey) -> Hero:
	var hero := Hero.new()
	hero.character_name = I18n.t(TEXT_NAME)
	hero.max_life = PackDonkey.MAX_LIFE
	hero.life = donkey.life
	hero.set_meta(MARK, donkey)
	return hero


static func take_over(hero: Hero) -> void:
	if hero != null and hero.has_meta(MARK):
		(hero.get_meta(MARK) as PackDonkey).life = hero.life


static func heal_wounds(healer: Hero, donkey: PackDonkey) -> void:
	if donkey.life >= PackDonkey.MAX_LIFE:
		await Ui.message(I18n.t(TEXT_HEALTHY))
		return
	if World.clock.now() < donkey.treated_until:
		await Ui.message(I18n.t(TEXT_TOO_SOON))
		return
	donkey.treated_until = World.clock.now() + BLOCK_SECONDS
	var checks := GameState.rules.checks
	if checks.skill(healer, HealingSkills.WOUNDS, -HealingSkills.EASE) <= 0:
		await Ui.message(I18n.t(TEXT_NO_LUCK) % healer.character_name)
		return
	if checks.skill(healer, HealingSkills.WOUNDS, -HealingSkills.EASE) <= 0:
		var damage := mini(FAILURE_DAMAGE, donkey.life - 1)
		donkey.life -= damage
		await Ui.message(I18n.t(TEXT_HURT) % damage)
		return
	var bonus := 0 if Settings.rules.healing_arts_original else GameState.rules.dice.roll(HealingSkills.WOUNDS_BONUS_DIE)
	var gained := mini(maxi(healer.skill(HealingSkills.WOUNDS), 1) + bonus, PackDonkey.MAX_LIFE - donkey.life)
	donkey.life += gained
	await Ui.message(I18n.t(TEXT_HEALED) % [healer.character_name, gained])


## Den Heiltrank auf `slot_name` von `holder` verabreichen; liefert die Meldung
static func give_potion(holder: Hero, slot_name: String, donkey: PackDonkey) -> String:
	if donkey.life >= PackDonkey.MAX_LIFE:
		return I18n.t(TEXT_HEALTHY)
	var drinker := patient(donkey)
	var text := GameState.rules.items.consume(drinker, slot_name, holder)
	take_over(drinker)
	return text
