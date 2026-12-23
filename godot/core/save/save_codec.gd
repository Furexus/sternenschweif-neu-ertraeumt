class_name SaveCodec
extends RefCounted
## Wandelt Spielzustand in lesbares JSON und zurück (G1.5, `docs/regeln/SPEICHERN_LADEN.md` §6).
##
## Gespeichert wird von einem Objekt alles, was `@export` ist; ein neues Feld an `Hero` & Co. landet
## damit ohne weitere Arbeit im Spielstand. Werte ohne `@export` bleiben draußen.
##
## - Zahlen, Texte, Wahrheitswerte stehen wie sie sind; `Vector2i` als `[x, y]`.
## - Dictionaries werden JSON-Objekte (Schlüssel als Text, `Vector2i` als "x,y"), Arrays Listen.
## - Eine Ressource aus dem Spiel (`res://…`, z. B. ein Gegenstand, ein Portrait) steht als Pfad.
## - Eine eigene Ressource (Zeitwirkung, Krankheit, ein veränderter Gegenstand) steht eingebettet
##   mit `"class"`. Hat sie eine Vorlage (`save_base()`, z. B. der Gegenstand aus `ITEMS.DAT`),
##   stehen nur `"base"` und die abweichenden Felder drin. Verglichen wird mit der **unveränderten**
##   Vorlage von der Platte (`pristine`), nicht mit der geladenen: Hat Code versehentlich ein geteiltes
##   Exemplar verändert (statt es vorher zu kopieren), steht es trotzdem vollständig im Spielstand
##   (mit Warnung) – so geht beim Speichern nichts verloren.
##
## Beim Lesen bestimmt der Typ des Zielfelds, was aus einem JSON-Wert wird (JSON kennt nur
## Kommazahlen). Sicherheit: Geladen wird nur, was unter `res://` liegt und zum Feldtyp passt;
## eingebettete Klassen müssen globale Skriptklassen sein, die zum Feldtyp passen. Aus `user://`
## wird nie eine Ressource geladen, ein Spielstand kann also keinen Code mitbringen.

const CLASS_KEY := "class"
const BASE_KEY := "base"
## Verschobene Ressourcen älterer Spielstände: alter Pfad → neuer (das Notizbuch war bis 18.12.2026 Gegenstand 353
## in den erzeugten Daten, jetzt eigener Gegenstand 402)
const MOVED := {"res://assets/nlt/items/353 - Notizbuch.tres": "res://items/own/402 - Notizbuch.tres"}  # NO_TRANSLATE

## Unveränderte Vorlagen von der Platte (Pfad → Ressource), am Cache vorbei geladen
static var _pristine := {}


## Die Ressource `path` so, wie sie auf der Platte steht – nicht das geladene (womöglich veränderte)
## Exemplar aus dem Cache. Nur lesen, nie verändern.
static func pristine(path: String) -> Resource:
	if not _pristine.has(path):
		_pristine[path] = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) \
			if ResourceLoader.exists(path) else null
	return _pristine[path]


## Alle `@export`-Felder von `object` als Dictionary (bzw. nur `names`); mit Vorlage nur die abweichenden
static func encode_object(object: Object, names: PackedStringArray = [], base_override: Resource = null) -> Dictionary:
	var result := {}
	var base: Resource = base_override
	if base == null and object.has_method("save_base"):
		base = object.save_base()
		if base != null and not base.resource_path.is_empty():
			base = pristine(base.resource_path)
	for property in _stored_properties(object, names):
		var value: Variant = object.get(property.name)
		if base != null and _same(value, base.get(property.name)):
			continue
		result[property.name] = encode(value)
	return result


## Felder aus `data` in `object` schreiben (Gegenstück zu `encode_object`); unbekannte Schlüssel
## werden übergangen, fehlende Felder behalten ihren Wert
static func decode_into(object: Object, data: Dictionary, names: PackedStringArray = []) -> void:
	for property in _stored_properties(object, names):
		if data.has(property.name):
			var current: Variant = object.get(property.name)
			var value: Variant = _decode_typed(data[property.name], property.type, _property_class(property), current)
			if value is Array or value is Dictionary:
				current.assign(value)   # typisierte Behälter behalten ihren Typ
			else:
				object.set(property.name, value)


static func encode(value: Variant) -> Variant:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return value
		TYPE_STRING_NAME:
			return String(value)
		TYPE_VECTOR2I, TYPE_VECTOR2:
			return [value.x, value.y]
		TYPE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return Array(value).map(encode)
		TYPE_DICTIONARY:
			var result := {}
			for key: Variant in value:
				result["%d,%d" % [key.x, key.y] if key is Vector2i else str(key)] = encode(value[key])
			return result
		TYPE_OBJECT:
			return _encode_resource(value)
	push_warning("SaveCodec: Typ %s wird nicht gespeichert" % type_string(typeof(value)))
	return null


static func _encode_resource(resource: Object) -> Variant:
	if resource == null:
		return null
	if not resource is Resource:
		push_warning("SaveCodec: %s ist keine Ressource" % resource)
		return null
	var path: String = resource.resource_path
	if path.begins_with("res://") and not path.contains("::"):
		# Ein geteilter Gegenstand muss unverändert sein; sonst als eigenes Exemplar speichern
		var original := pristine(path) if resource is Item else null
		var changes := encode_object(resource, [], original) if original != null else {}
		if changes.is_empty():
			return path
		push_warning("SaveCodec: geteilter Gegenstand %s wurde verändert (%s) – gespeichert als eigenes Exemplar"
			% [path, ", ".join(changes.keys())])
		var changed := {CLASS_KEY: _class_of(resource), BASE_KEY: path}
		changed.merge(changes)
		return changed
	var result := {CLASS_KEY: _class_of(resource)}
	if resource.has_method("save_base") and resource.save_base() != null:
		result[BASE_KEY] = resource.save_base().resource_path
	result.merge(encode_object(resource))
	return result


## Wandelt einen JSON-Wert in den Typ `type` (für Objekte: Klasse `class_hint`); `current` ist der
## bisherige Wert des Felds (für typisierte Behälter)
static func _decode_typed(value: Variant, type: int, class_hint: StringName, current: Variant = null) -> Variant:
	match type:
		TYPE_BOOL:
			return bool(value)
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_STRING:
			return str(value)
		TYPE_STRING_NAME:
			return StringName(str(value))
		TYPE_VECTOR2I:
			if value is String:   # Schlüssel eines Dictionaries: "x,y"
				value = value.split(",")
			return Vector2i(int(value[0]), int(value[1])) if value is Array or value is PackedStringArray else Vector2i.ZERO
		TYPE_VECTOR2:
			return Vector2(float(value[0]), float(value[1])) if value is Array and value.size() == 2 else Vector2.ZERO
		TYPE_PACKED_INT32_ARRAY:
			return PackedInt32Array(Array(value).map(func(v: Variant) -> int: return int(v))) if value is Array else PackedInt32Array()
		TYPE_PACKED_STRING_ARRAY:
			return PackedStringArray(Array(value).map(str)) if value is Array else PackedStringArray()
		TYPE_ARRAY:
			return _decode_array(value, current)
		TYPE_DICTIONARY:
			return _decode_dictionary(value, current)
		TYPE_OBJECT:
			return _decode_resource(value, class_hint)
	return _plain(value)


## Werte ohne Typangabe (untypisierte Dictionaries, z. B. Tagebucheinträge): JSON kennt nur
## Kommazahlen, ganze Zahlen werden wieder `int` – gespeichert werden ohnehin nur ganze
static func _plain(value: Variant) -> Variant:
	if value is float and value == floorf(value) and absf(value) < 1e15:
		return int(value)
	if value is Array:
		return value.map(_plain)
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[key] = _plain(value[key])
		return result
	return value


static func _decode_array(value: Variant, current: Variant) -> Array:
	var result := []
	if not value is Array:
		return result
	var element_type: int = current.get_typed_builtin() if current is Array else TYPE_NIL
	var element_class: StringName = &""
	if current is Array:
		element_class = _container_class(current.get_typed_class_name(), current.get_typed_script())
	for element: Variant in value:
		result.append(_decode_typed(element, element_type, element_class) if element_type != TYPE_NIL else _plain(element))
	return result


static func _decode_dictionary(value: Variant, current: Variant) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	var typed: bool = current is Dictionary and current.is_typed()
	for key: String in value:
		if not typed:
			result[key] = _plain(value[key])
			continue
		var decoded_key: Variant = _decode_typed(key, current.get_typed_key_builtin(), current.get_typed_key_class_name())
		result[decoded_key] = _decode_typed(value[key], current.get_typed_value_builtin(),
				_container_class(current.get_typed_value_class_name(), current.get_typed_value_script()))
	return result


static func _decode_resource(value: Variant, class_hint: StringName) -> Resource:
	if value is String:
		return _load_game_resource(value, class_hint)
	if not value is Dictionary or not value.has(CLASS_KEY):
		return null
	var resource: Resource = null
	if value.has(BASE_KEY):
		var base := _load_game_resource(value[BASE_KEY], class_hint)
		if base != null:
			# von der unveränderten Vorlage ausgehen, mit eigenen Listen (`duplicate` teilt Arrays/Dictionaries)
			resource = (pristine(base.resource_path) if pristine(base.resource_path) != null else base).duplicate()
			_unshare(resource)
	if resource == null:
		resource = _instantiate(value[CLASS_KEY], class_hint)
	if resource != null:
		decode_into(resource, value)
	return resource


## Arrays und Dictionaries einer frisch kopierten Ressource von der Vorlage lösen
static func _unshare(resource: Resource) -> void:
	for property in _stored_properties(resource, []):
		var value: Variant = resource.get(property.name)
		if value is Array or value is Dictionary:
			resource.set(property.name, value.duplicate())


## Nur Ressourcen des Spiels selbst, und nur vom erwarteten Typ
static func _load_game_resource(path: String, class_hint: StringName) -> Resource:
	path = MOVED.get(path, path)
	if not path.begins_with("res://") or not ResourceLoader.exists(path):
		push_warning("SaveCodec: Ressource '%s' fehlt" % path)
		return null
	var resource := load(path)
	if resource == null or not class_hint.is_empty() and not _is_class(resource, class_hint):
		push_warning("SaveCodec: '%s' ist kein %s" % [path, class_hint])
		return null
	return resource


## Neue Instanz der globalen Skriptklasse `wanted`, wenn sie `class_hint` ist bzw. erbt
static func _instantiate(wanted: String, class_hint: StringName) -> Resource:
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if entry.class == wanted:
			var instance: Object = load(entry.path).new()
			if instance is Resource and (class_hint.is_empty() or _is_class(instance, class_hint)):
				return instance
			push_warning("SaveCodec: Klasse %s passt nicht zu %s" % [wanted, class_hint])
			return null
	push_warning("SaveCodec: unbekannte Klasse %s" % wanted)
	return null


## Klasse eines Objektfelds: Skriptklasse (`IsoFigure`) oder Engineklasse (`Texture2D`)
static func _property_class(property: Dictionary) -> StringName:
	if property.type != TYPE_OBJECT:
		return &""
	if property.hint == PROPERTY_HINT_RESOURCE_TYPE and not property.hint_string.is_empty():
		return StringName(property.hint_string)
	return property.class_name


## Elementklasse eines typisierten Behälters: die Skriptklasse, falls es eine ist
static func _container_class(native: StringName, script: Variant) -> StringName:
	if script is Script and not script.get_global_name().is_empty():
		return script.get_global_name()
	return native


static func _class_of(object: Object) -> String:
	var script: Script = object.get_script()
	return String(script.get_global_name()) if script != null else object.get_class()


## Ist `object` vom Typ `wanted` (Engine- oder Skriptklasse, auch geerbt)?
static func _is_class(object: Object, wanted: StringName) -> bool:
	if object.is_class(wanted):
		return true
	var script: Script = object.get_script()
	while script != null:
		if script.get_global_name() == wanted:
			return true
		script = script.get_base_script()
	return false


static func _stored_properties(object: Object, names: PackedStringArray) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	# Felder, die das Objekt selbst aus anderen wiederherstellt (z. B. Texturen eigener Portraits, `Hero`)
	var transient: PackedStringArray = object.transient_properties() if object.has_method("transient_properties") \
		else PackedStringArray()
	for property in object.get_property_list():
		if property.name in transient:
			continue
		var usage: int = property.usage
		if names.is_empty():
			if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or usage & PROPERTY_USAGE_STORAGE == 0:
				continue
		elif property.name not in names:
			continue
		result.append(property)
	return result


static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b
