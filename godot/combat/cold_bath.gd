class_name ColdBath
extends RefCounted
## Nach einem Kampf, in dem Helden durchs Eis gebrochen sind (A124, Nutzerwunsch 22.12.2026): Sie sind nass bis auf die
## Haut. Die Gruppe kann sofort ein Lager aufschlagen oder weiterziehen; mit Feuer (`RestDSA2.FIRE_SOURCES` bzw. brennendes
## Licht) ist die Gefahr von Frostschäden klein, ohne Lager groß.

const WALK_ON := 60
const CAMP_WITHOUT_FIRE := 35
const CAMP_WITH_FIRE := 6

const TEXT_SHIVERS := "%s klappert mit den Zähnen und sein Gesicht hat eine ungute blaue Farbe angenommen. Das Eiswasser läuft ihm aus Stiefeln und Ärmeln und gefriert, ehe es den Boden erreicht. So hält er keine Stunde durch."  # TR
const TEXT_SHIVERS_FEMALE := "%s klappert mit den Zähnen und ihr Gesicht hat eine ungute blaue Farbe angenommen. Das Eiswasser läuft ihr aus Stiefeln und Ärmeln und gefriert, ehe es den Boden erreicht. So hält sie keine Stunde durch."  # TR
const TEXT_SHIVERS_MANY := "%s klappern mit den Zähnen, und ihre Gesichter haben eine ungute blaue Farbe angenommen. Das Eiswasser läuft ihnen aus Stiefeln und Ärmeln und gefriert, ehe es den Boden erreicht. So halten sie keine Stunde durch."  # TR
const TEXT_CAMP := "Sofort ein Lager aufschlagen"
const TEXT_WALK_ON := "Weiterziehen, in Bewegung bleibt man warm"

const TEXT_FIRE := "Mit klammen Fingern schlagt Ihr Funken, bis der Zunder endlich glimmt. Wenig später prasselt ein Feuer, die nassen Sachen dampfen an den Ästen, und jemand reicht heißes Wasser herum."
const TEXT_NO_FIRE := "Ihr habt nichts, womit sich ein Feuer machen ließe. So bleibt nur, die nassen Sachen auszuwringen, sich in alles zu wickeln, was trocken ist, und dicht aneinanderzurücken, während der Atem in der Luft gefriert."
const TEXT_WALKING := "Ihr stapft weiter durch den Schnee. Die nassen Kleider werden steif wie Bretter, und bei jedem Schritt knirscht das Eis in den Falten."

const TEXT_FIRE_SAVED := "Nach einer Stunde kehrt die Farbe in %s Gesicht zurück. Es kribbelt in Fingern und Zehen, dass man schreien möchte – aber was wehtut, lebt noch."
const TEXT_FIRE_FROST := "Doch das Feuer kam zu spät. Als %s die Stiefel auszieht, sind die Zehen weiß und hart wie Wachs, und keine Wärme bringt das Gefühl zurück: Frostschäden."
const TEXT_NO_FIRE_SAVED := "Es ist die längste Stunde des Winters. Dann hört das Zittern auf, und %s kann die Finger wieder bewegen, einen nach dem anderen. Das war knapp."
const TEXT_NO_FIRE_FROST := "Irgendwann hört %s auf zu zittern, und das ist kein gutes Zeichen. Finger und Zehen sind taub und fleckig, die Kälte sitzt tief im Fleisch: Frostschäden."
const TEXT_WALKING_SAVED := "Die Bewegung hält das Blut in Gang. Nach einer Stunde ist %s müde und halb trocken, flucht aber schon wieder. Die Götter waren gnädig."
const TEXT_WALKING_FROST := "Nach einer Stunde stolpert %s immer öfter und merkt nicht einmal, dass die Handschuhe fehlen. Darunter sind die Finger weiß und gefühllos: Frostschäden."

## Der Reisemodus schlägt nach dem Kampf das Lager auf (`TravelMode`)
static var camp_wanted := false


static func run(soaked: Array[Hero]) -> void:
	var heroes := soaked.filter(func(hero: Hero) -> bool: return hero != null and not hero.dead)
	if heroes.is_empty():
		return
	var names := PackedStringArray(heroes.map(func(hero: Hero) -> String: return hero.character_name))
	var text := I18n.t(TEXT_SHIVERS_MANY) % (", ".join(names.slice(0, -1)) + I18n.t(" und ") + names[-1])
	if heroes.size() == 1:
		text = I18n.t(TEXT_SHIVERS_FEMALE if (heroes[0] as Hero).uses_female_forms() else TEXT_SHIVERS) % names[0]
	var mode := str(SceneRouter.fight_return.get("mode", ""))
	var camp := true
	if mode == "camp":   # im Nachtlager überfallen: das Lager steht schon
		await Ui.message(text)
	else:
		camp = await Ui.choose(text, [I18n.t(TEXT_CAMP), I18n.t(TEXT_WALK_ON)]) != 1
	var fire := has_fire(GameState.active_heroes())
	var chance := frost_chance(camp, fire)
	var story := TEXT_WALKING
	var texts := [TEXT_WALKING_SAVED, TEXT_WALKING_FROST]
	if camp:
		story = TEXT_FIRE if fire else TEXT_NO_FIRE
		texts = [TEXT_FIRE_SAVED, TEXT_FIRE_FROST] if fire else [TEXT_NO_FIRE_SAVED, TEXT_NO_FIRE_FROST]
	var parts := PackedStringArray([I18n.t(story)])
	for hero: Hero in heroes:
		var ill := is_frostbitten(hero)
		if not ill:
			GameState.rules.conditions.disease_test(hero, Hero.Disease.FROSTBITE, chance)
		var frost := is_frostbitten(hero)
		var name := hero.character_name
		if not frost and texts[0] == TEXT_FIRE_SAVED:
			name = Character.genitive(name)
		parts.append(I18n.t(texts[int(frost)]) % name)
	World.clock.advance(3600)
	camp_wanted = camp and mode == "travel"
	await Ui.message("\n\n".join(parts))


## Gefahr der Frostschäden in Prozent (vor der Schwierigkeit)
static func frost_chance(camp: bool, fire: bool) -> int:
	return WALK_ON if not camp else CAMP_WITH_FIRE if fire else CAMP_WITHOUT_FIRE


static func is_frostbitten(hero: Hero) -> bool:
	var entry: Affliction = hero.diseases.get(Hero.Disease.FROSTBITE)
	return entry != null and entry.active()


static func has_fire(heroes: Array[Hero]) -> bool:
	return heroes.any(func(hero: Hero) -> bool:
		return RestDSA2.FIRE_SOURCES.any(func(index: int) -> bool: return not hero.slot_of(index).is_empty()))
