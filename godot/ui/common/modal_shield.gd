class_name ModalShield
extends Control
## Macht ein Fenster modal: Solange es zu sehen ist, reagiert nichts, was darunter oder daneben liegt – keine Knöpfe, kein
## Überfahren, kein Mausrad, keine Tasten eines Knopfs mit Fokus. Der Schild ist das unterste Kind des Fensters (die
## Bedienfelder des Fensters gehen vor) und fängt jeden Punkt des Bildschirms.
##
##     ModalShield.guard(self)   # in `_ready` des Fensters
##
## Bildschirme, die Mausereignisse in `_input` selbst auswerten, sieht der Schild nicht; sie fragen
## `InputManager.pointer_free` bzw. `InputManager.covered`.

## Alle modalen Fenster
const GROUP := &"modal_window"
## Bedienfelder, die trotz eines Kontextmenüs oder Hinweises (`Ui.DISMISSABLE`) erreichbar bleiben: die Portraits, solange kein
## ganzer Bildschirm (`Ui.run_scene`, z. B. die Heldenerschaffung) sie überdeckt
const PASS_GROUP := &"through_dismissable"

## Wer den Tastaturfokus hatte, bevor das Fenster kam
var _focus_before: WeakRef = null
## … und es schloss, während schon das nächste Fenster offen war: Das letzte gibt ihn zurück
static var _pending: WeakRef = null


static func guard(window: Control) -> void:
	window.add_to_group(GROUP)
	var shield := ModalShield.new()
	shield.name = "ModalShield"
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	window.add_child(shield, false, Node.INTERNAL_MODE_FRONT)


func _has_point(point: Vector2) -> bool:
	var window := get_parent()
	if InputManager.under_menu(window):
		return false
	if window.has_meta(Ui.DISMISSABLE) and not InputManager.is_open(InputManager.Context.CHARACTER_SCREEN) \
			and not Ui.has_screen():
		var at := get_global_transform() * point
		for control: Control in get_tree().get_nodes_in_group(PASS_GROUP):
			if control.is_visible_in_tree() and control.get_global_rect().has_point(at):
				return false
	return true


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE, NOTIFICATION_VISIBILITY_CHANGED:
			if is_inside_tree():
				if is_visible_in_tree():
					_take_focus()
				else:
					_return_focus()
		NOTIFICATION_EXIT_TREE:
			_return_focus()


func _take_focus() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and not get_parent().is_ancestor_of(focused) and focused != get_parent():
		_focus_before = weakref(focused)
		focused.release_focus()
	elif focused == null and _focus_before == null and _pending != null:
		_focus_before = _pending
		_pending = null


func _return_focus() -> void:
	if _focus_before == null:
		_focus_before = _pending
		_pending = null
	if _focus_before != null:
		_give_focus.call_deferred(_focus_before)
		_focus_before = null


static func _give_focus(before: WeakRef) -> void:
	var control := before.get_ref() as Control
	if control != null and control.is_inside_tree() and control.is_visible_in_tree() \
			and control.focus_mode != Control.FOCUS_NONE and control.get_viewport().gui_get_focus_owner() == null:
		if _behind_window(control):
			_pending = before
		else:
			control.grab_focus()


static func _behind_window(control: Control) -> bool:
	return control.get_tree().get_nodes_in_group(GROUP).any(func(window: Node) -> bool:
		return not window.is_queued_for_deletion() and (window as Control).is_visible_in_tree() \
			and not InputManager.under_menu(window) and window != control and not window.is_ancestor_of(control) \
			and (window.get_parent() != Ui or not Ui.is_ancestor_of(control) or window.is_greater_than(control)))
