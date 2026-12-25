class_name FightAftermath
extends RefCounted
## Was ein verlorener oder geflohener Kampf mit den Helden macht (KAMPF.md 16.2), wie im Original:
## - Wer noch auf dem Brett liegt, schläft oder versteinert ist, stirbt (`FightScreen._abandon_heroes`).
## - Nach der Flucht aus einem Dungeonkampf ist die Gruppe versprengt (`scatter`): Die Zurückgelassenen bleiben als eigene
##   Gruppe auf dem Feld des Kampfs, jeder Geflohene steht allein auf einem der entferntesten Felder in höchstens acht
##   Schritten; gespielt wird mit dem ersten, der marschieren kann. Der Gast bleibt bei ihm (im Original steht auch er
##   allein; eine Gruppe nur aus dem Gast ließe sich hier nicht wiederfinden).
## - Kann danach nur noch der Gast stehen, verabschiedet er sich (`dismiss_lonely_guest`).
## - Kann die aktive Gruppe nichts mehr tun, aber eine andere, geht es mit ihr weiter (`next_group`).

const TEXT_SCATTERED := "Ihr flieht in alle Richtungen und verliert Euch aus den Augen. Jeder ist jetzt auf sich allein gestellt."


## Die aktive Gruppe nach der Flucht versprengen; nur in der Erkundung eines Dungeons. Liefert, ob sich jemand verloren hat
static func scatter(escaped: Array[Hero]) -> bool:
	if escaped.is_empty() or not DynamicFight.available_here():
		return false
	var members := GameState.active().members.duplicate()
	var fled := members.filter(func(hero: Hero) -> bool: return hero in escaped)
	var left: Array[Hero] = []
	left.assign(members.filter(func(hero: Hero) -> bool: return not hero in escaped))
	if fled.is_empty():
		return false
	var alone := fled.duplicate()
	# Kann unter den Zurückgebliebenen noch jemand marschieren (Zweikampf, die übrigen sahen zu), spielt man mit ihnen weiter
	var stays := left.any(func(hero: Hero) -> bool: return hero.can_act())
	if not stays:
		var able := fled.filter(func(hero: Hero) -> bool: return hero.can_act())
		alone.erase(able[0] if not able.is_empty() else fled[0])
		if not left.is_empty():
			GameState.split_off(left, GameState.guest != null and GameState.guest.dead)
	for hero: Hero in alone:
		var index := GameState.split_off([hero])
		if index >= 0:   # sechs Gruppen: der Rest bleibt zusammen
			CityGuard.hide_group(index)
	if not stays:
		CityGuard.hide_group(GameState.active_group)
	return not alone.is_empty()


static func scatter_with_text(escaped: Array[Hero]) -> void:
	if scatter(escaped):
		await Ui.message(I18n.t(TEXT_SCATTERED))


## Steht von der aktiven Gruppe nur noch der Gast, geht er mit seinem Abschiedstext
static func dismiss_lonely_guest() -> void:
	var guest := GameState.guest
	if guest == null or guest.dead or guest.group != GameState.active_group + 1 and guest.group != 0:
		return
	if GameState.active().members.any(func(hero: Hero) -> bool: return hero.can_act()):
		return
	await EventHeroes.dismiss_companion()


## Die aktive Gruppe kann nichts mehr tun, eine andere schon: auswählen, dorthin wechseln und ihren Ort betreten.
## false = nichts zu tun (oder Spielende, das meldet der Aufrufer bzw. `GameOver`)
static func next_group() -> bool:
	if not GroupChoices.must_switch():
		return false
	var target := await GroupChoices.switch(null, true)
	if target < 0:
		return false
	GameState.world.camp_pending_night = {}
	GroupChoices.enter(target)
	return true
