class_name GifWriter
extends RefCounted
## Schreibt Bilder als animiertes GIF (GIF89a, Endlosschleife), ohne fremde Bibliothek: eine Farbtabelle
## für alle Bilder – genau die Farben der Bilder, wenn es höchstens 256 sind (mit Palettenbegrenzer der
## Normalfall), sonst ein Farbwürfel 6 × 7 × 6 –, je Bild LZW nach der GIF-Spezifikation. Läuft auch in
## einem Thread (keine Szenenzugriffe). Für die GIF-Aufnahme der Debug-Konsole (`GifRecorder`).

const MAX_COLORS := 256
const CUBE := Vector3i(6, 7, 6)


## GIF aus gleich großen Bildern; `delay_cs` = Anzeigedauer je Bild in Hundertstelsekunden
static func encode(frames: Array[Image], delay_cs: int) -> PackedByteArray:
	if frames.is_empty():
		return PackedByteArray()
	var width := frames[0].get_width()
	var height := frames[0].get_height()
	var pixels: Array[PackedByteArray] = []
	for frame in frames:
		var copy := frame.duplicate() as Image
		copy.convert(Image.FORMAT_RGB8)
		pixels.append(copy.get_data())
	var palette := PackedByteArray()
	var indexed := _exact_colors(pixels, palette)
	if indexed.is_empty():
		palette = _cube_palette()
		indexed = []
		for data in pixels:
			indexed.append(_cube_indices(data))
	palette.resize(MAX_COLORS * 3)
	var out := PackedByteArray()
	out.append_array("GIF89a".to_ascii_buffer())
	_word(out, width)
	_word(out, height)
	out.append_array([0xF7, 0, 0])
	out.append_array(palette)
	out.append_array([0x21, 0xFF, 0x0B])
	out.append_array("NETSCAPE2.0".to_ascii_buffer())
	out.append_array([0x03, 0x01, 0x00, 0x00, 0x00])
	for indices: PackedByteArray in indexed:
		out.append_array([0x21, 0xF9, 0x04, 0x00])
		_word(out, delay_cs)
		out.append_array([0x00, 0x00, 0x2C])
		_word(out, 0)
		_word(out, 0)
		_word(out, width)
		_word(out, height)
		out.append_array([0x00, 0x08])
		var compressed := _lzw(indices)
		for start in range(0, compressed.size(), 255):
			var block := compressed.slice(start, mini(start + 255, compressed.size()))
			out.append(block.size())
			out.append_array(block)
		out.append(0x00)
	out.append(0x3B)
	return out


## Farbnummern je Bild, wenn alle Bilder zusammen höchstens 256 Farben haben (`palette` wird gefüllt);
## sonst leer
static func _exact_colors(pixels: Array[PackedByteArray], palette: PackedByteArray) -> Array:
	var colors := {}
	var indexed: Array = []
	for data in pixels:
		var indices := PackedByteArray()
		@warning_ignore("integer_division")
		indices.resize(data.size() / 3)
		for i in indices.size():
			var key := (data[3 * i] << 16) | (data[3 * i + 1] << 8) | data[3 * i + 2]
			var index: int = colors.get(key, -1)
			if index < 0:
				if colors.size() == MAX_COLORS:
					return []
				index = colors.size()
				colors[key] = index
				palette.append_array([data[3 * i], data[3 * i + 1], data[3 * i + 2]])
			indices[i] = index
		indexed.append(indices)
	return indexed


static func _cube_palette() -> PackedByteArray:
	var palette := PackedByteArray()
	for r in CUBE.x:
		for g in CUBE.y:
			for b in CUBE.z:
				palette.append_array([_level(r, CUBE.x), _level(g, CUBE.y), _level(b, CUBE.z)])
	return palette


static func _level(step: int, steps: int) -> int:
	@warning_ignore("integer_division")
	return (2 * step + 1) * 255 / (2 * steps)


static func _cube_indices(data: PackedByteArray) -> PackedByteArray:
	var indices := PackedByteArray()
	@warning_ignore("integer_division")
	indices.resize(data.size() / 3)
	for i in indices.size():
		var r := data[3 * i] * CUBE.x >> 8
		var g := data[3 * i + 1] * CUBE.y >> 8
		var b := data[3 * i + 2] * CUBE.z >> 8
		indices[i] = (r * CUBE.y + g) * CUBE.z + b
	return indices


## LZW mit 8 Bit Grundcodelänge, Codes bis 12 Bit, Tabelle voll → Löschcode (wie gif.js/GIFENC)
static func _lzw(indices: PackedByteArray) -> PackedByteArray:
	var writer := _Bits.new()
	var clear := 256
	var table := {}
	var next := clear + 2
	writer.write(clear)
	var prefix := indices[0]
	for i in range(1, indices.size()):
		var symbol := indices[i]
		var key := (prefix << 8) | symbol
		var found: int = table.get(key, -1)
		if found >= 0:
			prefix = found
			continue
		writer.write(prefix)
		writer.grow_after(next)
		prefix = symbol
		if next < 4096:
			table[key] = next
			next += 1
		else:
			table.clear()
			next = clear + 2
			writer.write(clear)
			writer.reset()
	writer.write(prefix)
	writer.grow_after(next)
	writer.write(clear + 1)
	return writer.finish()


static func _word(out: PackedByteArray, value: int) -> void:
	out.append(value & 0xFF)
	out.append((value >> 8) & 0xFF)


## Codes mit wachsender Länge, niederwertige Bits zuerst
class _Bits:
	var bytes := PackedByteArray()
	var size := 9
	var _accumulator := 0
	var _count := 0

	func write(code: int) -> void:
		_accumulator |= code << _count
		_count += size
		while _count >= 8:
			bytes.append(_accumulator & 0xFF)
			_accumulator >>= 8
			_count -= 8

	## Nach einem geschriebenen Code: braucht der nächste Eintrag `next` mehr Bits?
	func grow_after(next: int) -> void:
		if next > (1 << size) - 1 and size < 12:
			size += 1

	func reset() -> void:
		size = 9

	func finish() -> PackedByteArray:
		if _count > 0:
			bytes.append(_accumulator & 0xFF)
		return bytes
