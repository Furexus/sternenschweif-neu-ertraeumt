class_name RulePresets
extends RefCounted
## Voreinstellungen der Spielregeln (Startbildschirm „Neues Spiel“, G13.1): alle Regelvarianten (`RuleOptions`) und die
## Darstellung des Wetters (`Settings.sky_style`) auf einmal. Drei fest eingebaute (Empfohlen, DSA, Regelwerk) und
## eigene, die der Spieler unter einem Namen speichert (`user://rule_presets/<Name>.cfg`, ConfigFile mit denselben
## Abschnitten und Schlüsseln wie `settings.cfg`). Werte stehen wie in `Settings.snapshot()` als „abschnitt/schlüssel“.

const DIR := "user://rule_presets"
const EXTENSION := "cfg"
const SKY_KEY := "display/sky_style"
## Licht in Dungeons folgt dem Wetter: DSA wie im Original, sonst modern
const LIGHT_KEY := "display/dungeon_light"
## ebenso Feuer und Kampfzauber
const FIRE_KEY := "display/fire_style"
const SPELL_KEY := "display/spell_style"
## und die großen 3D-Texturen
const TEXTURE_KEY := "display/hd_textures"
## und die weitergezeichneten Bilder der BOB-Animationen
const PICTURE_KEY := "display/extended_animations"

enum BuiltIn { RECOMMENDED, DSA, RULEBOOK }
const BUILT_IN_NAMES := ["Empfohlen", "DSA (wie im Original)", "Regelwerk"]  # TR


## Schlüssel einer Voreinstellung: alle Regelvarianten und Zahlenwerte, dazu das Wetter
static func keys() -> PackedStringArray:
	var result := PackedStringArray()
	for name in RuleOptions.new().option_names() + RuleOptions.VALUE_NAMES:
		result.append(Settings.RULES_SECTION + "/" + name)
	result.append(SKY_KEY)
	result.append(LIGHT_KEY)
	result.append(FIRE_KEY)
	result.append(SPELL_KEY)
	result.append(TEXTURE_KEY)
	result.append(PICTURE_KEY)
	return result


## Die Werte einer eingebauten Voreinstellung
static func built_in(which: BuiltIn) -> Dictionary:
	var options := RuleOptions.new()
	match which:
		BuiltIn.RECOMMENDED:
			options.apply_preset(RuleOptions.Preset.RECOMMENDED)
		BuiltIn.DSA:
			options.apply_preset(RuleOptions.Preset.DSA2)
		BuiltIn.RULEBOOK:
			options.apply_preset(RuleOptions.Preset.RULEBOOK)
	var values := {}
	for name in options.option_names() + RuleOptions.VALUE_NAMES:
		values[Settings.RULES_SECTION + "/" + name] = options.get(name)
	values[SKY_KEY] = Settings.SkyStyle.CLASSIC if which == BuiltIn.DSA else Settings.SkyStyle.MODERN
	values[LIGHT_KEY] = Settings.DungeonLight.CLASSIC if which == BuiltIn.DSA else Settings.DungeonLight.MODERN
	values[FIRE_KEY] = Settings.FireStyle.TEXTURE if which == BuiltIn.DSA else Settings.FireStyle.SHADER
	values[SPELL_KEY] = Settings.SpellStyle.ORIGINAL if which == BuiltIn.DSA else Settings.SpellStyle.MODERN
	values[TEXTURE_KEY] = which != BuiltIn.DSA
	values[PICTURE_KEY] = which != BuiltIn.DSA
	return values


## Die gerade gültigen Werte aus `Settings`
static func current() -> Dictionary:
	var all := Settings.snapshot()
	var values := {}
	for key in keys():
		values[key] = all.get(key)
	return values


## Werte in `Settings` übernehmen (ohne zu speichern)
static func apply(values: Dictionary) -> void:
	var filtered := {}
	for key in keys():
		if values.has(key):
			filtered[key] = values[key]
	Settings.restore(filtered)


## Namen der eigenen Voreinstellungen, alphabetisch
static func names() -> PackedStringArray:
	var result := PackedStringArray()
	if DirAccess.dir_exists_absolute(DIR):
		for file in DirAccess.get_files_at(DIR):
			if file.get_extension() == EXTENSION:
				result.append(file.get_basename())
	result.sort()
	return result


## Name als Dateiname tauglich; "" wenn nichts übrig bleibt
static func clean_name(preset_name: String) -> String:
	return preset_name.strip_edges().validate_filename()


static func save(preset_name: String, values: Dictionary) -> Error:
	var file_name := clean_name(preset_name)
	if file_name.is_empty():
		return ERR_INVALID_PARAMETER
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := ConfigFile.new()
	for key: String in values:
		file.set_value(key.get_slice("/", 0), key.get_slice("/", 1), values[key])
	return file.save(DIR.path_join(file_name + "." + EXTENSION))


## Werte einer eigenen Voreinstellung; fehlende Schlüssel (neue Schalter) nach „Empfohlen“
static func load_preset(preset_name: String) -> Dictionary:
	var values := built_in(BuiltIn.RECOMMENDED)
	var file := ConfigFile.new()
	if file.load(DIR.path_join(clean_name(preset_name) + "." + EXTENSION)) != OK:
		return values
	for key in keys():
		var section := key.get_slice("/", 0)
		var name := key.get_slice("/", 1)
		if file.has_section_key(section, name):
			var value: Variant = file.get_value(section, name)
			if typeof(value) == typeof(values[key]) or values[key] is int and value is float:
				values[key] = int(value) if values[key] is int else value
	return values


static func delete(preset_name: String) -> Error:
	return DirAccess.remove_absolute(DIR.path_join(clean_name(preset_name) + "." + EXTENSION))


static func exists(preset_name: String) -> bool:
	return FileAccess.file_exists(DIR.path_join(clean_name(preset_name) + "." + EXTENSION))
