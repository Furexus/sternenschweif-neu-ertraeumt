class_name ModelAnimation
extends AnimationPlayer
## Bewegliche Teile eines Original-Modells (G3.6, `docs/formate/NLT_FORMATE_3D.md` „Animierte
## Vertices“): Türflügel, Geheimtüren, Blöcke, Bojen, Bach, Baum. Das Original rechnet die animierten
## Punkte je Bild aus ihrer Bahn; die Pipeline exportiert dafür jeden Keyframe als eigenes Modell
## (`modelle/frames/<MODELL>_NN.obj`). Dieser Knoten hängt unter der `MeshInstance3D` der Kachel und
## wechselt deren Mesh Bild für Bild (Animation `move`, diskrete Spur `.:mesh`; `root_node` ist der
## Elternknoten, also die Kachel).
##
## Auslösende Modelle (`TRIGGERED_KEYWORDS`: Türen, Geheimtüren, Blöcke) stehen still, bis `play_once`
## sie einmal durchlaufen lässt (`MapLoader.open_door`); alle anderen laufen in Schleife.

const ANIMATION := &"move"
## Diese Modelle bewegen sich nur auf Anlass (Tür geht auf), die übrigen immer
const TRIGGERED_KEYWORDS: PackedStringArray = ["DOOR", "SEC", "BLOCK"]

## Bilder je Sekunde (das Original zeichnet ein Bild je Durchlauf der 3D-Schleife; Wert geschätzt)
var fps := 20.0


## Die Keyframes eines Modells als Meshes, leer, wenn es keine Bildfolge gibt
static func frames_of(export_dir: String, file: String) -> Array[Mesh]:
	var frames: Array[Mesh] = []
	var stem := file.get_basename().to_upper()
	while true:
		var path := "%smodelle/frames/%s_%02d.obj" % [export_dir, stem, frames.size()]
		if not ResourceLoader.exists(path):
			break
		frames.append(load(path) as Mesh)
	return frames


static func is_triggered(file: String) -> bool:
	return MapLoader.matches(file.get_basename().to_upper(), TRIGGERED_KEYWORDS)


## Animation für `frames` anlegen; `loop`: endlos (sonst einmal auf Anlass)
func setup(frames: Array[Mesh], loop: bool, frames_per_second: float) -> void:
	fps = frames_per_second
	var animation := Animation.new()
	animation.length = frames.size() / fps
	animation.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath(".:mesh"))
	animation.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
	for i in frames.size():
		animation.track_insert_key(track, i / fps, frames[i])
	var library := AnimationLibrary.new()
	library.add_animation(ANIMATION, animation)
	add_animation_library(&"", library)
	if loop:
		# autoplay wirkt nur vor dem Einhängen (sonst Warnung); play() startet sie ohnehin
		if not is_inside_tree():
			autoplay = ANIMATION
		play(ANIMATION)


## Einmal von vorn bis hinten (Tür geht auf); kehrt zurück, wenn das letzte Bild steht
func play_once() -> void:
	play(ANIMATION)
	await animation_finished
