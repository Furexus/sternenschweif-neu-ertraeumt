extends Node
## Lokalisierung prüfen (G17.1, Abnahme Englisch G17.9, echtes Rendering; eigene Ereignistexte und Regelschalter 27.11.2026): Übersetzungen geladen, Sprachwechsel Deutsch ↔ Englisch über `Settings`,
## `tr()` und automatisch übersetzte Steuerelemente (Spielmenü, Optionsbildschirm mit Sprachwahl), Pseudolokalisierung;
## Bilder nach screens/localization_*.png. Ändert die Einstellungsdatei nicht.
##
##     Godot --path godot res://tests/CheckLocalization.tscn

const NEEDS_RENDERING := true
const OUTPUT := "res://../screens/localization_%s.png"

var _errors := 0


func _ready() -> void:
	_expect(Array(Settings.languages()).has("de") and Array(Settings.languages()).has("en"),
		"Sprachen: %s" % ", ".join(Settings.languages()))
	_expect(TranslationServer.get_locale() == "de" and tr("Neues Spiel") == "Neues Spiel",
		"Prüfläufe auf Deutsch (Quellsprache; %s, %s)" % [TranslationServer.get_locale(), tr("Neues Spiel")])

	var menu: GameMenu = load("res://ui/menus/GameMenu.tscn").instantiate()
	add_child(menu)
	menu.open()
	await _frames(3)
	var new_game := menu.get_node("%NewGame") as Button
	_set_language("en")
	await _frames(3)
	_expect(TranslationServer.get_locale() == "en" and tr("Neues Spiel") == "New Game"
		and new_game.atr(new_game.text) == "New Game", "Englisch: tr() und Knopf des Spielmenüs („New Game“)")
	_expect(LogoMenu.tr_text(LogoMenu.TEXT_DATE_TIME) == "Date and time", "statische Texte über TranslationServer")
	await _shot("menu_en")

	await menu._show_options()
	var options: OptionsMenu = menu.get_node("%Options")
	options.show_page(2)
	await _frames(3)
	var language := options.get_node("%Language") as OptionButton
	var items := range(language.item_count).map(func(i: int) -> String: return language.get_item_text(i))
	_expect(items.has("Deutsch") and items.has("English"), "Sprachwahl im Optionsbildschirm: %s" % [items])
	var tab := options.get_node("%TabSound") as Button
	_expect(tab.atr(tab.text) == "Sound", "Reiter übersetzt („Sound“)")
	await _shot("options_en")
	await _check_own_texts()
	_check_catalog()

	_set_language("de")
	await _frames(3)
	_expect(tab.atr(tab.text) == "Ton" and tr("Neues Spiel") == "Neues Spiel", "zurück auf Deutsch (%s, %s)" % [TranslationServer.get_locale(), tab.atr(tab.text)])

	await _check_pseudo()
	await _shot("options_pseudo")
	PseudoTranslation.set_enabled(false)
	_set_language("de")
	menu.close()
	await _check_glyphs()
	await _check_images()
	_set_language("de")
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Pseudolokalisierung (G17.7): Akzente, +40 %, « », Platzhalter und BBCode unverändert, Englisch über en.po, alle
## Zeichen in der Pixelschrift
func _check_pseudo() -> void:
	PseudoTranslation.set_enabled(true)
	await _frames(3)
	var text := tr("Neues Spiel")
	_expect(text.begins_with("«") and text.ends_with("»") and text != "Neues Spiel" and text.length() >= 14,
		"Pseudolokalisierung verändert und verlängert die Texte (%s)" % text)
	var sample := PseudoTranslation.pseudo("{name} hat %d [b]Dukaten[/b]\nund %s.")
	_expect(sample.contains("{name}") and sample.contains("%d") and sample.contains("[b]") and sample.contains("[/b]")
		and sample.contains("%s") and sample.contains("\n"), "Platzhalter, BBCode, Zeilenumbruch bleiben (%s)" % sample)
	var font: FontFile = load("res://assets/nlt/ui/fonts/font_nvf.fnt")
	var missing := ""
	for letter: String in PseudoTranslation.ACCENTS.values() + ["«", "»"]:
		if not font.has_char(letter.unicode_at(0)):
			missing += letter
	_expect(missing.is_empty(), "Pseudobuchstaben in der Pixelschrift (fehlen: %s)" % missing)
	_set_language("en")
	await _frames(3)
	text = tr("Neues Spiel")
	_expect(text.begins_with("«Ñéŵ") or text.begins_with("«Ñ"), "Pseudo auf Englisch geht über en.po (%s)" % text)
	_set_language("de")
	await _frames(3)
	_expect(tr("Neues Spiel").begins_with("«Ñéüéš"), "Pseudo zurück auf Deutsch (%s)" % tr("Neues Spiel"))


## Eigene Texte der Ereignisse (EventRunner.text_of: erst übersetzen, dann Platzhalter auflösen) und der Regelschalter
## (RuleOptions.LABELS/SIDES in RuleSwitch, Hinweis aus übersetzten Teilen, auch nach einem Sprachwechsel). Läuft auf
## Englisch; Regelschalter mit den Übersetzungen aus en.po, der Text mit Farbmarke aus einer eigenen, nur für die
## Prüfung eingehängten Übersetzung.
func _check_own_texts() -> void:
	var probe := Translation.new()
	probe.locale = "en"
	probe.add_message("Probe {rot}Rot{/rot}", "Test {rot}red{/rot}")
	TranslationServer.add_translation(probe)
	var option := &"hero_attack_bonus"
	var label_de: String = RuleOptions.LABELS[option]
	var side_de: String = RuleOptions.SIDES[option][0]
	var label_en := String(TranslationServer.translate(label_de))
	var side_en := String(TranslationServer.translate(side_de))
	_expect(label_en != label_de and side_en != side_de, "Regelschalter in en.po übersetzt (%s)" % label_en)

	var runner := EventRunner.new(null, "")
	_expect(runner.text_of({"text": "Ja"}) == "Yes", "eigener Antworttext übersetzt (Ja → %s)" % runner.text_of({"text": "Ja"}))
	var shown := runner.text_of({"text": "Probe {rot}Rot{/rot}"})
	_expect(shown == "Test {rot}red{/rot}", "eigener Ereignistext übersetzt, Platzhalter erhalten (%s)" % shown)
	_expect(runner.text_of({"text": "Gibt es nicht"}) == "Gibt es nicht", "eigener Text ohne Übersetzung bleibt deutsch")

	_set_language("de")
	await _frames(2)
	var switch := RuleSwitch.new(option)
	add_child(switch)
	await _frames(2)
	_expect(side_de in switch.tooltip_text, "Regelschalter auf Deutsch: Hinweis mit deutscher Seite")
	_set_language("en")
	await _frames(3)
	var label := switch.get_child(0).get_child(0) as Label
	_expect(side_en in switch.tooltip_text and tr("DSA2") in switch.tooltip_text and not side_de in switch.tooltip_text,
		"Regelschalter nach Sprachwechsel: Hinweis aus übersetzten Teilen (%s)" % switch.tooltip_text.get_slice("\n", 0))
	_expect(label.atr(label.text) == label_en, "Thema des Regelschalters übersetzt (%s)" % label.atr(label.text))
	switch.queue_free()
	runner = null
	TranslationServer.remove_translation(probe)


## Sprache nur für diesen Lauf (die Einstellungsdatei bleibt unberührt)
func _set_language(code: String) -> void:
	Settings._test_language = code
	Settings.apply_language()


func _shot(name_part: String) -> void:
	await _frames(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % name_part))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1


## Zusatzzeichen der Pixelschriften (G17.7, `tools/schrift_zusatz.py`): Musterseite beider Schriften, alle Zeichen da
func _check_glyphs() -> void:
	var lines := PackedStringArray([
		"ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞß àáâãäåæçèéêëìíîïðñòóôõöøùúûüýþÿ",
		"ĀāĂăĄąĆćĈĉĊċČčĎďĐđĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĦħĨĩĪīĬĭĮįİıĲĳĴĵĶķĸĹĺĻļĽľĿŀŁł",
		"ŃńŅņŇňŉŊŋŌōŎŏŐőŒœŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŦŧŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽž",
		"… → ← © « » ‹ › ¡ ¿ ° · • ` ‘ ’ ‚ ” − Señor Łódź Ærøskøbing, ça va? «Ŝéñĝéŝ»",
	])
	var background := ColorRect.new()
	background.color = Color(0.16, 0.16, 0.35)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var box := VBoxContainer.new()
	box.position = Vector2(4, 4)
	background.add_child(box)
	for path: String in ["res://assets/nlt/ui/fonts/font_nvf.fnt", "res://assets/nlt/ui/fonts/font2_nvf.fnt"]:
		var font: FontFile = load(path)
		var size := 8 if path.contains("font_nvf") else 15
		var missing := ""
		for line in lines:
			var label := Label.new()
			label.text = line
			label.add_theme_font_override(&"font", font)
			label.add_theme_font_size_override(&"font_size", size)
			box.add_child(label)
			for i in line.length():
				if not font.has_char(line.unicode_at(i)) and not missing.contains(line[i]):
					missing += line[i]
		# FONT2 hat keine eigenen Zeichnungen, sondern Ersatz aus vorhandenen Glyphen (KAMPF_UI.md 4)
		_expect(missing.is_empty(), "alle Musterzeichen in %s (fehlen: %s)" % [path.get_file(), missing])
	await _shot("glyphs")
	background.queue_free()


# --- Abnahme Englisch (G17.9) ---------------------------------------------------------------------------------------

## Bilder mit Text, die es in der englischen Fassung anders gibt (LOKALISIERUNG.md 5k): Originalbilder nur, wenn die
## englischen Originaldaten eingerichtet sind; die eigene Grafik immer
const ENGLISH_IMAGES_ORIGINAL: Array[String] = [
	"res://assets/nlt/events/LOWANGEN.AIF/000.png",
	"res://assets/nlt/items/documents/SCROLL1.png",
	"res://assets/nlt/items/documents/SCROLL2.png",
	"res://assets/nlt/ui/credits/credits.png",
	"res://assets/nlt/ui/game_over/death.png",
	"res://assets/nlt/ui/travel/mmask/000.png",
	"res://assets/nlt/ui/travel/rose/004.png",
	"res://assets/nlt/ui/travel/rose/012.png",
	"res://assets/nlt/video/stills/OUTRO03.png",
	"res://assets/nlt/video/stills/OUTRO05.png",
	"res://assets/nlt/video/stills/OUTRO08.png",
	"res://assets/nlt/video/stills/OUTRO09.png",
]
const ENGLISH_IMAGES_OWN: Array[String] = ["res://assets/eigen/ui/character_screen/weapon_filler.png"]


## Jeder Text der Vorlage (messages.pot) hat in der englischen Übersetzung, wie Godot sie geladen hat, einen Text mit
## denselben Platzhaltern, und jedes Zeichen davon steht in der Pixelschrift FONT.NVF
func _check_catalog() -> void:
	var english := TranslationServer.get_translation_object("en")
	_expect(english != null and not english is PseudoTranslation, "englische Übersetzung geladen")
	if english == null:
		return
	var font: FontFile = load("res://assets/nlt/ui/fonts/font_nvf.fnt")
	var placeholders := RegEx.new()
	# ohne das Leerzeichen-Flag: „30 % schneller“ ist kein Platzhalter
	placeholders.compile("\\{[^{}]*\\}|%[-+0#]*\\d*(\\.\\d+)?[sdifxXc]")
	var ids := _pot_ids("res://locale/messages.pot")
	var missing: Array[String] = []
	var wrong: Array[String] = []
	var glyphs := ""
	for id in ids:
		var text := String(english.get_message(id))
		if text.is_empty():
			missing.append(id)
			continue
		var want := placeholders.search_all(id).map(func(m: RegExMatch) -> String: return m.get_string())
		var have := placeholders.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string())
		want.sort()
		have.sort()
		# Pronomen der Helden ({hero:…}) darf eine Sprache anders oft brauchen (LOKALISIERUNG.md 3)
		if want.filter(func(p: String) -> bool: return not p.begins_with("{hero:")) \
				!= have.filter(func(p: String) -> bool: return not p.begins_with("{hero:")):
			wrong.append(id)
		for i in text.length():
			var c := text.unicode_at(i)
			if c >= 32 and not font.has_char(c) and not glyphs.contains(text[i]):
				glyphs += text[i]
	_expect(ids.size() > 800 and missing.is_empty(), "jeder Text der Vorlage übersetzt (%d Texte, fehlen %d: %s)"
		% [ids.size(), missing.size(), missing.slice(0, 3)])
	_expect(wrong.is_empty(), "gleiche Platzhalter in Vorlage und Übersetzung (abweichend: %s)" % [wrong.slice(0, 3)])
	_expect(glyphs.is_empty(), "alle Zeichen der Übersetzung in der Pixelschrift (fehlen: %s)" % glyphs)


## Die msgid aller Einträge einer .pot-Datei (ohne den Kopf)
func _pot_ids(path: String) -> PackedStringArray:
	var ids := PackedStringArray()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ids
	var current := ""
	var in_id := false
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.begins_with("msgid "):
			current = _po_string(line.trim_prefix("msgid "))
			in_id = true
		elif line.begins_with("\"") and in_id:
			current += _po_string(line)
		else:
			if in_id and not current.is_empty():
				ids.append(current)
			in_id = false
	if in_id and not current.is_empty():
		ids.append(current)
	return ids


func _po_string(quoted: String) -> String:
	return quoted.substr(1, quoted.length() - 2).c_unescape()


## Bilder je Sprache (LOKALISIERUNG.md 5k): Varianten vorhanden, und auf Englisch zeigt die geladene Textur wirklich
## die englischen Bilddaten (echtes Rendering)
func _check_images() -> void:
	var paths: Array[String] = ENGLISH_IMAGES_OWN.duplicate()
	if DirAccess.dir_exists_absolute("res://assets/nlt/lang/en"):
		paths.append_array(ENGLISH_IMAGES_ORIGINAL)
	else:
		print("       (keine englischen Originaldaten eingerichtet: nur die eigenen Bilder)")
	var missing := paths.filter(func(p: String) -> bool: return not LocalizedTextures.has_variant(p, "en"))
	_expect(missing.is_empty(), "englische Bilder vorhanden (%d, fehlen: %s)" % [paths.size(), missing])
	_set_language("de")
	LocalizedTextures.apply()
	await _frames(2)
	var german := {}
	for path in paths:
		german[path] = (load(path) as Texture2D).get_image().get_data()
	_set_language("en")
	LocalizedTextures.apply()
	await _frames(2)
	var same := paths.filter(func(p: String) -> bool: return (load(p) as Texture2D).get_image().get_data() == german[p])
	_expect(same.is_empty(), "auf Englisch zeigen die Texturen die englischen Bilder (unverändert: %s)" % [same])
	_set_language("de")
	LocalizedTextures.apply()
	await _frames(2)
	var back := paths.filter(func(p: String) -> bool: return (load(p) as Texture2D).get_image().get_data() != german[p])
	_expect(back.is_empty(), "zurück auf Deutsch wieder die deutschen Bilder (abweichend: %s)" % [back])
