class_name SkipWait
extends RefCounted
## Warten, das ein Signal vorzeitig beendet (Mausklick auf die Würfel im Kampf: weiter zur nächsten Anzeige).
##
##     var skipped := await SkipWait.seconds(self, 0.7, skip)   # true = abgekürzt
##     await SkipWait.tween(tween, skip)                         # abgekürzt: der Tween springt ans Ende
##
## Ein Klick beendet alle gerade laufenden Wartezeiten, die an demselben Signal hängen; die nächste läuft wieder
## normal. Ein leeres Signal (`Signal()`) wartet einfach die Zeit ab.

signal done

var skipped := false
var _finished := false
var _skip := Signal()
var _tween: Tween


## `time` Sekunden warten oder bis `skip` kommt; liefert true, wenn `skip` das Warten beendet hat
static func seconds(node: Node, time: float, skip := Signal()) -> bool:
	if time <= 0.0 or not node.is_inside_tree():
		return false
	var wait := SkipWait.new()
	node.get_tree().create_timer(time).timeout.connect(wait._finish)
	wait._listen(skip)
	if not wait._finished:
		await wait.done
	return wait.skipped


## Bis der Tween fertig ist oder `skip` kommt (dann springt er ans Ende); liefert true, wenn abgekürzt
static func tween(running: Tween, skip := Signal()) -> bool:
	if running == null or not running.is_valid() or not running.is_running():
		return false
	var wait := SkipWait.new()
	wait._tween = running
	running.finished.connect(wait._finish)
	wait._listen(skip)
	if not wait._finished:
		await wait.done
	return wait.skipped


func _listen(skip: Signal) -> void:
	if skip.is_null():
		return
	_skip = skip
	skip.connect(_on_skip)


func _on_skip() -> void:
	skipped = true
	if _tween != null and _tween.is_valid():
		# Ans Ende springen: alle Schritte bekommen ihren Endwert, `finished` beendet das Warten
		_tween.custom_step(3600.0)
	_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if is_instance_valid(_skip.get_object()) and _skip.is_connected(_on_skip):
		_skip.disconnect(_on_skip)
	done.emit()
