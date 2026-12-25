class_name EventHeroNodes
extends RefCounted
## Heldenknoten des Ereignisläufers: `select_hero` (Held bestimmen), `each_hero` (für jeden Helden),
## `hidden_check` (verdeckte Probe) und `check` (Probe mit Heldenwahl). Sie legen den Helden unter
## ihrer Kennung ab (`EventRunner.heroes`).

const TEXT_WHICH_HERO := "Welcher Held?"
## Anzeige „nur Hinweis“ (Proben beim Betreten eines Feldes): je Held, der nicht bestanden hat; eigener Text
const TEXT_FAILED_CHECK := "%s hat die %s-Probe nicht bestanden."
## Automatischer Erfolg ohne eigenen Text (`auto_success`)
const TEXT_AUTO_SUCCESS := "%s gelingt das ohne Probe."


func handlers() -> Dictionary:
	return {"select_hero": _select_hero, "each_hero": _each_hero, "hidden_check": _hidden_check,
		"check": _check}


func _select_hero(runner: EventRunner, id: String, node: Dictionary) -> String:
	var hero: Hero = null
	var filters: Array = [node]
	for attempt: Dictionary in node.get("tries", []):
		filters.append(node.merged(attempt, true))
	if not node.get("tries", []).is_empty():
		filters.pop_front()
	for filter: Dictionary in filters:
		hero = await _pick(runner, filter, _matching(runner, filter))
		if hero != null:
			break
	if hero == null and node.get("or_first", false) and not runner.available_heroes().is_empty():
		hero = runner.available_heroes()[0]
	var forced := runner.force_start and runner.next_of(node, "none").is_empty()
	if hero == null and forced and not runner.available_heroes().is_empty():
		hero = runner.available_heroes()[0]
		runner.note("%s: kein passender Held, erzwungen: %s" % [id, hero.character_name])
	if hero == null:
		return "none"
	runner.heroes[id] = hero
	return "out"


func _pick(runner: EventRunner, node: Dictionary, matching: Array[Hero]) -> Hero:
	match node.get("mode", "first"):
		"trigger":
			return runner.trigger_hero if runner.trigger_hero in matching else null
		"ref":
			var hero := runner.hero_of(node.get("ref"))
			return hero if hero in matching else null
	if matching.is_empty():
		return null
	match node.get("mode", "first"):
		"last":
			return matching[-1]
		"random":
			return GameState.rules.dice.about(I18n.t("Ereignis %s: gewählter Held") % RollLog.event_name(runner.flow)).pick(matching)
		"nth":
			var index := int(node.get("index", 1)) - 1
			return matching[index] if index >= 0 and index < matching.size() else null
		"best", "worst":
			return _extreme(runner, matching, {"kind": "check", "id": node.by_check} if node.get("by_check") is String else node.get("by", {}), node.mode == "best")
		"choose":
			var chosen := await runner.ui.choose_heroes(I18n.t(TEXT_WHICH_HERO), matching, 1)
			return chosen[0] if not chosen.is_empty() else null
	return matching[0]


func _each_hero(runner: EventRunner, id: String, node: Dictionary) -> String:
	var matching := _matching(runner, node)
	runner.hero_lists[id] = matching
	return await _each_loop(runner, id, node, matching)


## Die Schleife „für jeden Helden“ über `heroes`; der Rahmen hält die noch übrigen (Speichern im Kampf des Zweigs)
func _each_loop(runner: EventRunner, id: String, node: Dictionary, heroes: Array) -> String:
	var frame := runner.push_frame({"type": "each_hero", "node": id, "left": []})
	for i in heroes.size():
		var hero := heroes[i] as Hero
		if hero == null:
			continue
		runner.heroes[id] = hero
		frame.left = heroes.slice(i + 1)
		if await runner.run_port(node, "each"):
			runner.pop_frame()
			return ""
	runner.pop_frame()
	runner.heroes.erase(id)
	return "after"


## Nach dem Laden: die Schleife mit den übrigen Helden fortsetzen
func continue_each(runner: EventRunner, frame: Dictionary) -> String:
	var id := str(frame.get("node", ""))
	return await _each_loop(runner, id, runner.flow.node(id), frame.get("left", []))


## Verdeckte Probe: wer würfelt (`performer`), wann sie gelingt (`success_rule`); `secret` = geheim: auch mit offenen
## Proben kein Würfelfenster und kein Eintrag im Würfelprotokoll
func _hidden_check(runner: EventRunner, id: String, node: Dictionary) -> String:
	var check: Dictionary = node.get("check", {})
	var performers := _performers(runner, node, check)
	if performers.is_empty():
		return _port(check, false)
	var passed: Array[Hero] = []
	var failed: Array[Hero] = []
	performers = await _auto_success(runner, id, node, performers, passed)
	# Ergebnis je Wurf, für „Held bestimmen“ nach dieser Probe (`by_check`)
	var results: Array[int] = []
	var auto := passed.duplicate()
	var notice: bool = node.get("display", "dice") == "failed_notice"
	var secret: bool = node.get("secret", false)
	var shown := Settings.hidden_checks_open and not notice and not secret
	if performers.is_empty():
		pass   # alle ohne Würfeln bestanden (auto_success)
	elif shown and performers.size() == 1:
		(passed if await _roll_shown(runner, performers[0], check, node, true, id) else failed).append(performers[0])
		results.append(int(runner.values[id]))
	else:
		# Alle würfeln zugleich: offen alle Würfelfenster nebeneinander, sonst ein Hinweis
		var rolls: Array = []
		var dice := GameState.rules.dice
		dice.secret = secret
		for hero in performers:
			dice.start_recording()
			var result := EventHeroes.roll(runner, hero, check)
			runner.values[id] = result
			results.append(result)
			var passed_check := GameState.rules.checks.succeeded(result)
			var values := dice.stop_recording()
			(passed if passed_check else failed).append(hero)
			var resisted := not passed_check if check.get("kind") == "negative" else passed_check
			rolls.append({"title": EventHeroes.check_title(hero, check), "values": values, "success": resisted,
				"hero": hero})
		dice.secret = false
		if notice:
			var lines := PackedStringArray()
			for entry: Dictionary in rolls:
				if not entry.success:
					lines.append(I18n.t(TEXT_FAILED_CHECK) % [(entry.hero as Hero).character_name, EventHeroes.check_name(check)])
			await runner.ui.show_failed(lines, _corner(node))
		elif shown:
			await runner.ui.show_checks(rolls, 20, true, _corner(node))
		elif not secret:
			await runner.ui.show_check("", 20, [], not passed.is_empty(), true, _corner(node))
	var success := not passed.is_empty()
	match node.get("success_rule", "any"):
		"all":
			success = failed.is_empty()
		"count":
			var rule: Dictionary = node.get("count", {})
			var counted := passed.size() if rule.get("what", "success") == "success" else failed.size()
			success = EventConditions.compare(counted, rule.get("op", ">="), EventFormula.evaluate(runner, rule.get("value", 1)))
	runner.check_results[id] = {"passed": passed, "failed": failed, "auto": auto, "rolled": performers, "results": results}
	runner.last_check = id
	runner.heroes[id] = (passed[0] if success and not passed.is_empty() else failed[0] if not failed.is_empty() else passed[0])
	# Niemand musste würfeln (alle ohne Probe bestanden): eigener Ausgang „auto“, unverbunden „success“
	if success and performers.is_empty() and not passed.is_empty() and check.get("kind") != "negative":
		return "auto"
	return _port(check, success)


## Automatischer Erfolg (`auto_success`, `EventHeroes.auto_succeeds`): wer passt, besteht ohne Würfeln; ein Fenster
## nennt ihn (eigener Text `auto_success_text` mit {hero:<Knoten>}, sonst TEXT_AUTO_SUCCESS). Liefert die übrigen.
func _auto_success(runner: EventRunner, id: String, node: Dictionary, performers: Array[Hero],
		passed: Array[Hero]) -> Array[Hero]:
	if not node.has("auto_success"):
		return performers
	var rest: Array[Hero] = []
	for hero in performers:
		if EventHeroes.auto_succeeds(hero, node):
			passed.append(hero)
			await _show_auto_success(runner, id, node, hero)
		else:
			rest.append(hero)
	return rest


func _show_auto_success(runner: EventRunner, id: String, node: Dictionary, hero: Hero) -> void:
	var before: Variant = runner.heroes.get(id)
	runner.heroes[id] = hero
	var text := runner.text_of(node, "", "auto_success_text") if str(node.get("auto_success_text", "")) != "" \
		else I18n.t(TEXT_AUTO_SUCCESS) % hero.character_name
	if before == null:
		runner.heroes.erase(id)
	else:
		runner.heroes[id] = before
	await runner.ui.message(text)


## Probe würfeln und zeigen (Würfelfenster bzw. Hinweis, `EventUi.show_check`); liefert, ob sie gelang.
## Bei schlechten Eigenschaften heißt gelungen „erlegen“, das Fenster zeigt dann „nicht geschafft!“
func _roll_shown(runner: EventRunner, hero: Hero, check: Dictionary, node: Dictionary, hidden: bool, id := "") -> bool:
	var dice := GameState.rules.dice
	dice.start_recording()
	var result := EventHeroes.roll(runner, hero, check)
	if not id.is_empty():
		runner.values[id] = result
	var success := GameState.rules.checks.succeeded(result)
	var values := dice.stop_recording()
	var resisted := not success if check.get("kind") == "negative" else success
	await runner.ui.show_check(EventHeroes.check_title(hero, check), 20, values, resisted, hidden, _corner(node))
	return success


## Ecke für Würfelfenster und Hinweis (Feld `dice_position`, Vorgabe oben links)
static func _corner(node: Dictionary) -> String:
	var corner: String = node.get("dice_position", "top_left")
	return corner if corner in Ui.CORNERS else "top_left"


## Ausgang einer Probe; negative Eigenschaften: gelungen = erlegen
static func _port(check: Dictionary, success: bool) -> String:
	if check.get("kind") == "negative":
		return "succumb" if success else "resist"
	return "success" if success else "fail"


func _performers(runner: EventRunner, node: Dictionary, check: Dictionary) -> Array[Hero]:
	var available := runner.available_heroes()
	var excluded := runner.hero_of(node.get("exclude_ref"))
	available.assign(available.filter(func(hero: Hero) -> bool: return hero != excluded))
	if available.is_empty():
		return []
	match node.get("performer", "all"):
		"ref":
			var hero := runner.hero_of(node.get("ref"))
			var performer: Array[Hero] = []
			if hero != null and hero.is_available():
				performer.append(hero)
			return performer
		"best", "worst":
			# Bester Held: wer ohne Würfeln besteht (auto_success), geht vor
			if node.performer == "best":
				for hero in available:
					if EventHeroes.auto_succeeds(hero, node):
						return [hero]
			var by: Dictionary = node.get("select_by") if node.get("select_by") is Dictionary else check
			return [_extreme(runner, available, by, node.performer == "best")]
		"random_one":
			return [GameState.rules.dice.about(I18n.t("Ereignis %s: gewählter Held") % RollLog.event_name(runner.flow)).pick(available)]
		"random_some":
			var some: Array[Hero] = []
			some.assign(available.filter(func(_hero: Hero) -> bool: return GameState.rules.dice.about(I18n.t("Ereignis %s, %s ist dabei") % [RollLog.event_name(runner.flow), _hero.character_name], 1).between(1, 2) == 1))
			if some.is_empty():
				some.append(GameState.rules.dice.about(I18n.t("Ereignis %s: gewählter Held") % RollLog.event_name(runner.flow)).pick(available))
			return some
	return available


## Probe mit Heldenwahl (`mode`: `single`, `multiple` – jeder einmal –, `repeat`)
func _check(runner: EventRunner, id: String, node: Dictionary) -> String:
	return await _check_loop(runner, id, node, [], 0)


## Nach dem Laden: die Probe mit den schon versuchten Helden und Versuchen fortsetzen (nach dem Fehlschlag-Zweig)
func continue_check(runner: EventRunner, frame: Dictionary) -> String:
	var id := str(frame.get("node", ""))
	return await _check_loop(runner, id, runner.flow.node(id), frame.get("tried", []), int(frame.get("attempts", 0)))


func _check_loop(runner: EventRunner, id: String, node: Dictionary, tried_before: Array, attempts_before: int) -> String:
	var check: Dictionary = node.get("check", {})
	var single: bool = node.get("mode", "single") == "single"
	var tried: Array[Hero] = []
	tried.assign(tried_before.filter(func(hero: Variant) -> bool: return hero is Hero))
	var attempts := attempts_before
	var max_heroes := int(node.get("max_heroes", 7))
	var max_attempts: Variant = node.get("max_attempts")
	while runner.count_step():
		var candidates := runner.available_heroes()
		if node.get("mode") == "multiple":
			candidates.assign(candidates.filter(func(candidate: Hero) -> bool: return not candidate in tried))
		if candidates.is_empty() or (not single and node.get("mode") == "multiple" and tried.size() >= max_heroes) \
				or (max_attempts != null and attempts >= int(max_attempts)):
			return "all_failed"
		var chosen := await runner.ui.choose_heroes(I18n.t(TEXT_WHICH_HERO), candidates, 1)
		if chosen.is_empty():
			return "cancelled" if node.get("next", {}).has("cancelled") or single else "all_failed"
		var hero := chosen[0]
		if EventHeroes.auto_succeeds(hero, node):
			runner.heroes[id] = hero
			await _show_auto_success(runner, id, node, hero)
			return "auto"
		var step := check.duplicate()
		step.modifier = int(check.get("modifier", 0)) + attempts * int(node.get("modifier_step", 0))
		attempts += 1
		tried.append(hero)
		runner.heroes[id] = hero
		var success := await _roll_shown(runner, hero, step, node, false)
		if single or success:
			return "success" if success else "fail"
		runner.push_frame({"type": "check", "node": id, "tried": tried.duplicate(), "attempts": attempts})
		var ended := await runner.run_port(node, "on_fail")
		runner.pop_frame()
		if ended:
			return ""
	return ""


static func _matching(runner: EventRunner, filter: Dictionary) -> Array[Hero]:
	var matching: Array[Hero] = []
	matching.assign(runner.available_heroes().filter(func(hero: Hero) -> bool:
		return EventHeroes.matches(runner, hero, filter)))
	return matching


## Held mit dem höchsten bzw. niedrigsten Wert (bei Gleichstand der erste)
static func _extreme(runner: EventRunner, heroes: Array[Hero], by: Dictionary, best: bool) -> Hero:
	var chosen: Hero = null
	var chosen_score := 0
	for hero in heroes:
		var score := EventHeroes.score(runner, hero, by)
		if chosen == null or (score > chosen_score if best else score < chosen_score):
			chosen = hero
			chosen_score = score
	return chosen
