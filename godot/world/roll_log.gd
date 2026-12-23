class_name RollLog
extends Node
## Würfelprotokoll (A117 modern, Nutzerwunsch 22.12.2026; Teil des Autoloads `World`): schreibt jeden Wurf außerhalb des
## Kampfs nach `WorldState.roll_log` – Proben mit Ergebnis, Zufälle mit ihrer Schwelle (auch wenn nichts geschah),
## gewürfelte Mengen und Änderungen der Göttergunst. Zu lesen im Tagebuch (`DiaryScreen`, Knopf mit dem Würfel).
##
## Wofür ein Wurf ist, sagt die Stelle, die würfelt (`Dice.about`); Proben melden sich selbst (`CheckRules.probed`).
## Kämpfe haben ihr eigenes Protokoll (`FightLog`); Heldenerschaffung und reine Wortwahl fehlen (`Dice.UNLOGGED`).

## So viele Einträge behält der Spielstand, die ältesten fallen heraus
const MAX_ENTRIES := 2000
## Verfehlte Zufälle mit derselben Beschriftung zählt der Eintrag weiter, wenn er unter den letzten so vielen steht
## (Reiseereignisse würfeln an jedem Wegpunkt)
const MERGE_WITHIN := 8

## Würfe ohne Beschriftung seit dem letzten Eintrag: [low, high, values, modifier]; eine Probe holt sich ihre heraus
static var _pending: Array = []


func _ready() -> void:
	GameState.rules.dice.logged.connect(_on_logged)
	GameState.rules.dice.picked.connect(_on_picked)
	GameState.rules.checks.probed.connect(_on_probed)
	EventBus.favour_changed.connect(_on_favour_changed)


static func is_on() -> bool:
	return not Settings.rules.rolls_not_logged and not InputManager.is_open(InputManager.Context.FIGHT) \
		and SceneRouter.current_mode != &"fight" and GameState.active().has_members()


## Offene Würfe ohne Beschriftung eintragen (vor dem Lesen und vor jedem neuen Eintrag)
static func flush() -> void:
	var open := _pending
	_pending = []
	for roll: Array in open:
		_add(I18n.t("Wurf: %s") % amount_text(roll[0], roll[1], roll[2], roll[3]))


## Name eines Ereignisses für die Beschriftung: der Titel aus dem Editor, in anderen Sprachen die Kennung
static func event_name(flow: EditorFlow) -> String:
	if flow == null:
		return ""
	return flow.title if TranslationServer.get_locale().begins_with("de") and not flow.title.is_empty() else str(flow.id)


## „W100 = 57“, „2W6 + 2 = 3 + 5 + 2 = 10“, „10–40 = 22“
static func amount_text(low: int, high: int, values: Array, modifier: int) -> String:
	var die := I18n.t("W%d") % high if low == 1 else "%d–%d" % [low, high]
	var total: int = values.reduce(func(sum: int, value: int) -> int: return sum + value, modifier)
	if values.size() == 1 and modifier == 0:
		return "%s = %d" % [die, total]
	var sign_text := "" if modifier == 0 else (" + %d" if modifier > 0 else " − %d") % absi(modifier)
	var dice_text := (str(values.size()) if values.size() > 1 else "") + die + sign_text
	# Bei vielen Würfeln (Kukris 50W6) genügt die Summe
	if values.size() > 6:
		return "%s = %d" % [dice_text, total]
	return "%s = %s%s = %d" % [dice_text, " + ".join(values.map(func(value: int) -> String: return str(value))), sign_text,
		total]


static func _on_logged(what: String, up_to: int, from: int, low: int, high: int, values: Array[int], modifier: int) -> void:
	if not is_on():
		_pending.clear()
		return
	if what.is_empty():
		_pending.append([low, high, values, modifier])
		return
	flush()
	if up_to < 0 and from < 0:
		_add("%s: %s" % [what, amount_text(low, high, values, modifier)])
		return
	var total: int = values.reduce(func(sum: int, value: int) -> int: return sum + value, modifier)
	var hit := total <= up_to if up_to >= 0 else total >= from
	var limit := (I18n.t("trifft bis %d") % up_to) if up_to >= 0 else (I18n.t("trifft ab %d") % from)
	if not hit and _count_on(what, limit, low, high):
		return
	var entry := _add("%s: %s (%s) – %s" % [what, amount_text(low, high, values, modifier), limit,
		I18n.t("ja") if hit else I18n.t("nein")])
	if not hit:
		entry.what = what
		entry.count = 1


## Derselbe Zufall ist eben schon verfehlt worden: dort mitzählen statt einer neuen Zeile
static func _count_on(what: String, limit: String, low: int, high: int) -> bool:
	var entries := GameState.world.roll_log
	for i in range(entries.size() - 1, maxi(entries.size() - 1 - MERGE_WITHIN, -1), -1):
		var entry := entries[i]
		if entry.get("what", "") != what:
			continue
		var stamp := GameState.world.diary_stamp()
		if ["day", "month", "year", "place"].any(func(key: String) -> bool: return entry.get(key) != stamp[key]):
			return false
		entry.count = int(entry.count) + 1
		var die := I18n.t("W%d") % high if low == 1 else "%d–%d" % [low, high]
		entry.text = "%s %s: %s" % [_time_text(int(entry.time)), what, I18n.t("%d-mal %s (%s) – immer nein")
			% [entry.count, die, limit]]
		return true
	return false


static func _on_picked(what: String, value: Variant) -> void:
	if not is_on():
		return
	flush()
	var value_name := (value as Hero).character_name if value is Hero else str(value)
	_add("%s: %s" % [what, value_name])


static func _on_probed(title: String, values: Array[int], success: bool, _result: int) -> void:
	if not is_on():
		_pending.clear()
		return
	# Die Würfel der Probe stehen als einzelne Würfe am Ende
	_pending.resize(maxi(_pending.size() - values.size(), 0))
	flush()
	_add("%s: %s %s – %s" % [title, I18n.t("W%d") % 20, ", ".join(values.map(func(v: int) -> String: return str(v))),
		I18n.t("gelungen") if success else I18n.t("misslungen")])


static func _on_favour_changed(god: int, amount: int, value: int) -> void:
	if is_on():
		flush()
		_add(I18n.t("Gunst von %s: %s, jetzt %d") % [GameState.god_name(god), "%+d" % amount, value])


static func _add(text: String) -> Dictionary:
	var world := GameState.world
	var entry := world.diary_stamp()
	entry.text = "%s %s" % [_time_text(int(entry.time)), text]
	world.roll_log.append(entry)
	if world.roll_log.size() > MAX_ENTRIES:
		world.roll_log.pop_front()
	return entry


static func _time_text(time: int) -> String:
	var minutes := posmod(floori(time / 60.0), 24 * 60)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]
