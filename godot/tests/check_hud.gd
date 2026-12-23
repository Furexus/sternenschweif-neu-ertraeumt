extends Node
## Screenshot-Lauf fuer die 3D-UI: laedt die Weltszene und legt ein PNG in
## screens/ ab; prueft dazu das Umordnen der Gruppe durch Ziehen der Portraits und den Kompass (Lage hinter dem
## Rahmen, Ausschnitt je Blickwinkel, mitten in der Drehung, verborgen im Gebäude; Bilder nach screens/hud_compass_*.png). Braucht echtes Rendering (also OHNE --headless starten):
##
##     Godot --path godot res://tests/CheckHud.tscn

## Braucht echtes Rendering (Screenshots); der Testläufer startet sie nicht headless
const NEEDS_RENDERING := true

const OUTPUT := "res://../screens/hud.png"


func _ready() -> void:
	GameState.fill_demo_group()   # seit G18.4 füllt das HUD die Gruppe nicht mehr selbst
	var world: Node = load("res://locations/ExplorationMode.tscn").instantiate()
	add_child(world)
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_error := image.save_png(path)
	print("Hud-Screenshot: %s (%s, %dx%d)"
		% [path, "ok" if save_error == OK else "FEHLER %d" % save_error,
		   image.get_width(), image.get_height()])
	var errors := 0 if save_error == OK else 1
	errors += _check_reorder(world.get_node("Hud"))
	errors += await _check_compass(world)
	errors += await _check_icon_tooltips(world.get_node("Hud"))
	print("Fehler: %d" % errors)
	get_tree().quit(1 if errors > 0 else 0)


## PT59: Tooltips der Symbole – Stadt-Optionen mit den Texten des Originals, graues Symbol mit Grund, Gebäudesymbol aus
## `IconTooltips`; mit ausgeschaltetem Schalter keiner
func _check_icon_tooltips(hud: Hud) -> int:
	var split := hud.tooltip_of(12)
	var grey := hud.tooltip_of(68)
	var saved_icons := hud.icons()
	hud.set_icons([21, 22, 8])
	var shop := hud.tooltip_of(22)
	var socket: Control = hud.get_node("Sockets").get_child(1)
	Settings.icon_tooltips = true
	var tip: HoverTooltip = hud.get_node("IconTooltip")
	socket.mouse_entered.emit()
	var shown := tip.pending_text()
	# Stil wie im Inventar (Nutzerwunsch 21.12.2026): eigener Tooltip, kein eingebauter; Bild screens/hud_icon_tooltip.png
	Input.warp_mouse(socket.get_global_rect().get_center())
	await get_tree().create_timer(tip.delay + 0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/hud_icon_tooltip.png"))
	var styled := tip.visible and socket.tooltip_text.is_empty()
	socket.mouse_exited.emit()
	Settings.icon_tooltips = false
	socket.mouse_entered.emit()
	var hidden := tip.pending_text()
	Settings.icon_tooltips = true
	hud.set_icons(saved_icons)
	print("  | %s / %s / %s / „%s“ / „%s“" % [split, grey, shop, shown, hidden])
	return _report(split == "Gruppe aufteilen" and grey.begins_with("Nächste Gruppe (") and shop == "Kaufen"
		and shown == "Kaufen" and hidden.is_empty() and styled,
		"Tooltips der Symbole (Stadt-Optionen, grau, Gebäude, Schalter, Stil wie im Inventar)")


## Portrait 5 auf Platz 2 ziehen: der Held rückt nach vorn, die anderen nach hinten; auf einen leeren
## Platz: ans Ende; der Gastplatz nimmt nichts an
func _check_reorder(hud: Hud) -> int:
	var members := GameState.active().members
	var order := members.duplicate()
	var portraits := hud._portrait_nodes()
	var data: Variant = hud._portrait_drag(Vector2.ZERO, portraits[4])
	var ok: bool = data is Dictionary and data.hero == order[4] and hud._portrait_can_drop(Vector2.ZERO, data, portraits[1]) \
		and not hud._portrait_can_drop(Vector2.ZERO, data, hud.get_node("Portraits/PortraitGuest"))
	hud._portrait_drop(Vector2.ZERO, data, portraits[1])
	ok = ok and members == [order[0], order[4], order[1], order[2], order[3], order[5]] \
		and order[4].group_position == 2 and portraits[1].texture == order[4].current_portrait()
	var first := members[0]
	GameState.remove_hero(first)
	hud._portrait_drop(Vector2.ZERO, {"hero": members[0]}, portraits[5])
	ok = ok and members[-1] == order[4] and portraits[5].mouse_filter == Control.MOUSE_FILTER_PASS
	GameState.add_hero(first, 0)
	print(("ok     " if ok else "FEHLER ") + "Portraits ziehen: 5. auf 2. Platz, leerer Platz = ans Ende")
	return 0 if ok else 1


## Kompass: im HUD vor dem Rahmen (also dahinter gezeichnet), oben mittig über der Ansicht; Ausschnitt N/O/S/W bei 0, 24,
## 48, 72, halb gedreht dazwischen (er gleitet mit der Drehung); im Gebäude verborgen
func _check_compass(world: Node) -> int:
	var errors := 0
	var hud: Node = world.get_node("Hud")
	var compass := hud.get_node_or_null("Compass") as Compass
	var area := ExplorationMode.VIEW_AREA
	var ok := compass != null and compass.get_index() < hud.get_node("Frame").get_index() \
		and compass.position == Vector2(area.position.x + floorf((area.size.x - 50) / 2.0), area.position.y) and compass.city
	errors += _report(ok, "Kompass im HUD hinter dem Rahmen, oben mittig, Stadtrahmen")
	if compass == null:
		return errors
	var expected := [0, 24, 48, 72]
	var offsets: Array[int] = []
	for facing in 4:
		offsets.append(Compass.strip_offset(Compass.view_angle(-facing * 90.0)))
	errors += _report(offsets == expected and Compass.strip_offset(1023) == 96,
		"Ausschnitt je Blickrichtung N/O/S/W: %s" % [offsets])
	var player: Player = world.get_node("Screen/View3D/Player")
	player.place(player.field, 0)
	await _frames(2)
	var north := compass._offset
	await _save_compass("hud_compass_n.png")
	player.rotation_degrees.y = -45.0   # mitten in der Drehung nach Osten
	await _frames(2)
	var half := compass._offset
	await _save_compass("hud_compass_no.png")
	player.place(player.field, 1)
	await _frames(2)
	await _save_compass("hud_compass_o.png")
	errors += _report(north == 0 and half == 12 and compass._offset == 24,
		"Kompass gleitet mit der Drehung: N %d, halb %d, O %d" % [north, half, compass._offset])
	var building: CanvasItem = world.get_node("BuildingScreen")
	building.visible = true
	await _frames(2)
	var hidden := not compass.visible
	building.visible = false
	await _frames(2)
	errors += _report(hidden and compass.visible, "Kompass im Gebäude verborgen")
	return errors


func _report(ok: bool, text: String) -> int:
	print(("ok     " if ok else "FEHLER ") + text)
	return 0 if ok else 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## Ausschnitt um den Kompass, vierfach vergrößert
func _save_compass(file: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var scale := image.get_height() / 360.0
	var region := Rect2i(Vector2i(Vector2(180, 0) * scale), Vector2i(Vector2(100, 30) * scale))
	var part := image.get_region(region)
	part.resize(400, 120, Image.INTERPOLATE_NEAREST)
	part.save_png(ProjectSettings.globalize_path("res://../screens/" + file))
