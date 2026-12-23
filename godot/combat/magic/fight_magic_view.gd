class_name FightMagicView
extends RefCounted
## Darstellung der Zauber im Kampf (KAMPFGRAFIK.md 6.1): Zauberfolge des Zaubernden, Stern-Projektil, Magie-Treffer,
## Effektfiguren, Würfelfenster der Probe und des Zauberschadens. Die Regel (`CombatMagic`, DSA2 `CombatMagicDSA2`)
## würfelt und ruft diese Anzeige mit den fertigen Werten auf (G18.6, Scheibe 4).

## Effektfiguren (FIGHTDIV): Zaubersterne, Glitzerregen, Wirbel, Blitz, Geschosse, Fliegenpilz
const EFFECTS := "res://assets/nlt/fight/iso_chars/effects/effects.tres"
## Hagelschlag (A99): fallende Hagelkörner in der Fläche
const HAIL_SHADER := preload("res://combat/magic/hail.gdshader")
## Der Gardianum fängt Zauberschaden ab (A2): im Würfelfenster statt „%d Schaden“ bzw. als Meldung
const TEXT_WARDED := "abgewehrt"
const TEXT_ABSORBED := "Der Gardianum fängt %d Schadenspunkte ab. Der Schild hält noch %d aus."
const TEXT_ABSORBED_ALL := "Der Gardianum fängt %d Schadenspunkte ab und bricht zusammen."
## Höchstens so lange wartet ein Effekt auf das Ende der Zauberbewegung (Sekunden)
const GESTURE_LIMIT := 3.0

var screen: FightScreen
## Moderne Darstellung (`Settings.spell_style`), dazu die sichtbaren Dauerzustände
var visuals: SpellVisuals
## Stärke, die dem Schild des Gardianum nach dem letzten Abfangen bleibt
var shield_left := 0


func _init(fight_screen: FightScreen) -> void:
	screen = fight_screen
	visuals = SpellVisuals.new(fight_screen)
	fight_screen.add_child(visuals)


## Moderne Darstellung: Die Figur beginnt sofort zu zaubern, auch wenn die Probe noch rollt; der Effekt wartet nicht auf
## sie (Nutzerwunsch 22.12.2026). Je Zauber nur einmal.
func begin_cast(context: Dictionary) -> void:
	if context.has("gesture") or not SpellVisuals.modern() or not visuals.has_recipe(context.spell):
		return
	context.gesture = true
	await _gesture(context)
	context.gesture = false


## Zauberfolge des Zaubernden: Drehen zum Ziel, dann Folge 1 oder 2
func _gesture(context: Dictionary) -> void:
	var caster: FightFigure = context.caster
	var field: Vector2i = context.get("field", caster.cell)
	if field != caster.cell:
		await caster.face_towards(field, screen.turn_frame_duration)
	await caster.perform("cast2" if _second_sequence(context) else "cast", screen.action_fps)


## Hexen immer Folge 1, sonst Folge 1 bei gerader, Folge 2 bei ungerader Spruchnummer
func _second_sequence(context: Dictionary) -> bool:
	var caster: FightFigure = context.caster
	return context.spell.number % 2 == 1 and not (caster is FightHeroSlot
			and (caster as FightHeroSlot).hero.hero_class == Hero.HeroClass.WITCH)


## Zauberfolge des Zaubernden, bei Gelingen Stern-Projektil (Abstand > 1) und Magie-Treffer am Ziel; modern gleichzeitig
## mit der Zauberfolge der eigene Effekt des Spruchs (`SpellVisuals`)
func show_cast(context: Dictionary, success: bool) -> void:
	var caster: FightFigure = context.caster
	var spell: Spell = context.spell
	var field: Vector2i = context.field
	if SpellVisuals.modern() and visuals.has_recipe(spell):
		begin_cast(context)
		await visuals.play(context, success)
		var limit := Time.get_ticks_msec() + int(GESTURE_LIMIT * 1000.0)
		while context.gesture and Time.get_ticks_msec() < limit and screen.is_inside_tree():
			await screen.get_tree().process_frame
		return
	await _gesture(context)
	var second_sequence := _second_sequence(context)
	if not success or spell.target == Spell.Target.NONE:
		return
	var delta := (field - caster.cell).abs()
	if delta.x + delta.y > 1:
		await fly(caster.cell, field, "star_blue" if second_sequence else "star_white")
	await _magic_hit(context)


## Der Zaubernde des Transversalis taucht auf seinem neuen Feld auf
func show_arrival(figure: FightFigure) -> void:
	if SpellVisuals.modern():
		await visuals.arrive(figure)
		return
	var glitter := effect("glitter", figure.cell)
	glitter.play(&"glitter")
	await glitter.animation_finished
	glitter.queue_free()


## Figur wieder ganz zeigen (nach dem Verschwinden)
func reset_figure(figure: FightFigure) -> void:
	FigureHull.of(figure).set_shader_parameter(&"dissolve", 0.0)


## Effektfigur `animation` (Zauberstern, Geschoss) von Feld `from` nach `to`: eine Pixellinie zwischen
## den Fußpunkten in Schritten von 10 px
func fly(from: Vector2i, to: Vector2i, animation: String) -> void:
	var star := effect(animation, from)
	var start := FightFigure.cell_to_board(from)
	var end := FightFigure.cell_to_board(to)
	var steps := maxi(1, int(start.distance_to(end) / 10.0))
	var tween := star.create_tween()
	tween.tween_property(star, "position", end, steps * screen.projectile_step_ms / 1000.0)
	await tween.finished
	star.queue_free()


## Magie-Treffer nach der Darstellungsart: 0 Animation des Ziels, 3 Hexenknoten, sonst Glitzerregen
func _magic_hit(context: Dictionary) -> void:
	var spell: Spell = context.spell
	var target: FightFigure = context.target
	# Der Drache (0x493) zeigt jeden Zaubertreffer mit seiner eigenen Folge
	if spell.display == 0 and target != null or target is DragonEnemy:
		await target.perform("magic_hit", screen.action_fps)
	elif spell.display != 3 and spell.display != 7 and spell.display != 8:
		var glitter := effect("glitter", context.field)
		if target != null and target.is_wide():
			glitter.position = target.foot()
		glitter.play(&"glitter")
		await glitter.animation_finished
		glitter.queue_free()


## Effektfigur (FIGHTDIV) auf einem Feld, über allen Figuren
func effect(animation: String, field: Vector2i) -> AnimatedSprite2D:
	var figure: IsoFigure = load(EFFECTS)
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = figure
	sprite.centered = false
	sprite.offset = figure.origin
	sprite.animation = StringName(animation)
	sprite.position = FightFigure.cell_to_board(field)
	sprite.z_index = 1
	screen.battlefield.get_node("%Board").add_child(sprite)
	return sprite


## Hagelschlag (A99): die Raute der Felder um `center` (Abstand `radius`) mit dem Hagel-Shader, ein- und ausgeblendet;
## modern fallen die Körner sichtbar aus der Wolke (`SpellVisuals.hail`)
func show_hail(center: Vector2i, radius: int) -> void:
	var reach := radius + 0.5
	if SpellVisuals.modern():
		await visuals.hail(center, reach, screen.notice_ms / 1000.0 * 1.5)
		return
	var hail := Polygon2D.new()
	hail.polygon = PackedVector2Array([_board_point(center.x - reach, center.y - reach),
		_board_point(center.x + reach, center.y - reach), _board_point(center.x + reach, center.y + reach),
		_board_point(center.x - reach, center.y + reach)])
	var material := ShaderMaterial.new()
	material.shader = HAIL_SHADER
	material.set_shader_parameter(&"strength", 0.0)
	hail.material = material
	hail.z_index = 1
	screen.battlefield.get_node("%Board").add_child(hail)
	var fade := screen.notice_ms / 4000.0
	var tween := hail.create_tween()
	tween.tween_property(material, "shader_parameter/strength", 1.0, fade)
	tween.tween_interval(screen.notice_ms / 1000.0)
	tween.tween_property(material, "shader_parameter/strength", 0.0, fade)
	await tween.finished
	hail.queue_free()


## Punkt der Brettebene zu Feldkoordinaten mit Bruchteilen (Fußpunkt-Formel von `FightFigure.cell_to_board`)
static func _board_point(u: float, v: float) -> Vector2:
	return Vector2(10 + 10 * (u + v), 5 + 5 * (u - v))


## Erscheinen eines beschworenen Wesens: beim Zant zufällig blauer oder roter Wirbel, sonst ein Blitz
## (Darstellungsart 7/8). Die Farbe ist reine Darstellung und kommt nicht von den Regelwürfeln.
func show_summon(zant: bool, field: Vector2i) -> void:
	if SpellVisuals.modern():
		await visuals.summon(screen._figure_at(field))
		return
	var sprite := effect(("swirl_blue" if randi() % 2 == 0 else "swirl_red") if zant else "flash", field)
	var summoned := screen._figure_at(field)
	if summoned != null:
		sprite.position = summoned.foot()
	sprite.play()
	await sprite.animation_finished
	sprite.queue_free()


## Probe auf drei Eigenschaften mit drei sichtbaren W20 im linken Würfelfenster, dann „gelungen“/„misslungen“
func show_trio(figure: FightFigure, title: String, rolls: Array[int], success: bool) -> void:
	var window: DiceWindow = screen.get_node("%FirstDice")
	screen.get_node("%SecondDice").hide()
	window.open(title, figure.is_hero(), figure.display_name())
	await window.roll(20, rolls)
	var text := I18n.t(FightScreen.TEXT_SUCCESS) if success else I18n.t(FightScreen.TEXT_FAILURE)
	screen.log_roll(figure.display_name(), title, rolls, text)
	await window.show_result(text)
	await screen._hold(screen.result_hold_ms)


## Würfel des Zauberschadens (W6 und Zuschlag) im linken Fenster; liefert das Fenster für die Summe
func show_damage_roll(caster: FightFigure, rolls: Array[int], bonus: int) -> DiceWindow:
	var window: DiceWindow = screen.get_node("%FirstDice")
	window.open(I18n.t(FightScreen.TEXT_DAMAGE), caster.is_hero(), caster.display_name())
	await screen._show_roll_with_bonus(window, 6, rolls, bonus)
	return window


## Summe des Zauberschadens zeigen und den Schaden anwenden (Ton, Sterbefolge); `wait`: auf die Anzeige warten;
## `absorbed`: so viel hat der Gardianum abgefangen
func show_damage(window: DiceWindow, target: FightFigure, damage: int, wait := false, absorbed := 0) -> void:
	var result := I18n.t(TEXT_WARDED) if damage <= 0 and absorbed > 0 \
			else I18n.t(FightScreen.TEXT_DAMAGE_RESULT) % damage
	if absorbed > 0:
		screen._notice(I18n.t(TEXT_ABSORBED) % [absorbed, shield_left] if shield_left > 0
				else I18n.t(TEXT_ABSORBED_ALL) % absorbed, 1.5)
	if wait:
		await window.show_result(result)
	else:
		window.show_result(result)
	if damage <= 0 and absorbed > 0:
		await screen._hold(screen.damage_hold_ms)
		return
	var before := FightScreen.figure_state(target)
	target.take_damage(damage)
	screen.log_damage(target, damage, before)
	screen._refresh_active_hero()
	await screen._hold(screen.damage_hold_ms)


## Leeres Schadensfenster (Krähenruf: der Schaden kommt ohne sichtbare Würfel)
func open_damage(caster: FightFigure) -> DiceWindow:
	var window: DiceWindow = screen.get_node("%FirstDice")
	window.open(I18n.t(FightScreen.TEXT_DAMAGE), caster.is_hero(), caster.display_name())
	return window
