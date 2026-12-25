extends Node
## Prüfung der eigenen Kampffiguren der Helden (`FigureCatalog`, `tools/helden_grafik.py`) im Kampf: je sechs neue Figuren auf
## einem Brett; stehen auf demselben Fußpunkt wie die Originalfigur, greifen an, zaubern, fallen und bleiben nach einem
## Spielstand dieselben. Bilder nach screens/hero_figures_*.png (echtes Rendering).

const NEEDS_RENDERING := true
const SCREENS := "res://../screens/"

var errors := 0


func _ready() -> void:
	Settings.persist = false
	GameState.rules.dice.set_seed(7)
	Engine.time_scale = 6.0
	var names := Array(FigureCatalog.names(0, Hero.Gender.DIVERSE)).filter(func(text: String) -> bool: return FigureCatalog.is_own(text))
	for argument in OS.get_cmdline_user_args():   # -- --form=_3: nur diese
		if argument.begins_with("--form="):
			names = names.filter(func(text: String) -> bool: return text.ends_with(argument.trim_prefix("--form=")))
	_expect(names.size() in [20, 40], "zwanzig eigene Figuren je Form (%d)" % names.size())
	var start := 0
	while start < names.size():
		await _check_fight(names.slice(start, start + 6), start / 6)
		start += 6
	print("Fehler: %d" % errors)
	get_tree().quit(1 if errors > 0 else 0)


func _check_fight(names: Array, number: int) -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	var heroes := GameState.active_heroes()
	for i in heroes.size():
		heroes[i].figure = FigureCatalog.load_figure(names[i % names.size()])
		var copy := Hero.new()
		SaveCodec.decode_into(copy, SaveCodec.encode_object(heroes[i]))
		_expect(copy.figure == heroes[i].figure, "%s im Spielstand" % names[i % names.size()])
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": load(Database.fight_scene_path(5))})
	screen.enemies_act = false
	screen.notices_wait = false
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	var slots: Array[FightHeroSlot] = []
	for node in screen.find_children("*", "", true, false):
		if node is FightHeroSlot and node.hero in heroes:
			slots.append(node)
	_expect(slots.size() == heroes.size(), "alle Helden auf dem Brett")
	for slot in slots:
		var figure := slot.hero.figure
		var original := FigureCatalog.load_figure(FigureCatalog.original_of(FigureCatalog.name_of(figure)))
		_expect(slot.sprite_frames == figure and slot.offset == figure.origin, "%s steht" % FigureCatalog.name_of(figure))
		var own_foot := _bottom(figure)
		var foot := _bottom(original)
		_expect(absf(own_foot.y - foot.y) <= 2 and absf(own_foot.x - foot.x) <= 3, "… auf demselben Fußpunkt (%s, %s)" % [own_foot, foot])
	await _shot("%d_stand" % number)
	for action: String in ["attack_dagger", "cast", "die"]:
		for slot in slots:
			var animation := slot._animation(action if not slot._animation(action).is_empty() else "shoot")
			slot.stop()
			slot.animation = animation
			@warning_ignore("integer_division")
			slot.frame = slot.sprite_frames.get_frame_count(animation) / 2
		await _shot("%d_%s" % [number, action])
	screen.queue_free()
	for i in 3:
		await get_tree().process_frame


## Mitte und Unterkante des Stehbilds, bezogen auf den Fußpunkt
func _bottom(figure: IsoFigure) -> Vector2:
	var texture := figure.get_frame_texture(&"stand_sw", 0) as AtlasTexture
	var used := texture.get_image().get_used_rect()
	return figure.origin + texture.margin.position + Vector2(used.get_center().x, used.end.y)


func _shot(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + "hero_figures_%s.png" % title))


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		errors += 1
