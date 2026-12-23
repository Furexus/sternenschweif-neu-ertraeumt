class_name Footsteps
extends RefCounted
## Schrittgeräusche in der 3D-Ansicht (Option `Settings.footsteps`; im Original nicht vorhanden). Je
## Untergrund eine Reihe von Klängen im Klangkatalog (`footstep_<untergrund>_<n>`, `assets/eigen/audio/footsteps/`),
## die reihum gespielt werden (Round Robin): Straße (gewöhnlicher Boden der Städte), Gras (Kachelmodell GRASS),
## Matsch (ab Wetterstufe 3), Schnee (Wetterstufe 3 im Winter), Dungeon, Schwimmen (Wasserfeld, Modell WATER).
## Ausgeschaltete Klänge (erweitertes Tonmenü) werden übersprungen.

const PREFIX := "footstep_%s"
## Ab dieser Wetterstufe ist der Boden nass bzw. verschneit
const WET_LEVEL := 3
## Kachelmodelle (Name ohne .3D) mit eigenem Geräusch
const GRASS_MODEL := "GRASS"
const WATER_MODEL := "WATER"


## Untergrund nach Ortsart, Kachelmodell des Felds (`MapLoader.ground_model`) und Wetter
static func surface(place: SkyState.Place, model := "") -> String:
	if model == WATER_MODEL:
		return "swim"
	if place == SkyState.Place.DUNGEON:
		return "dungeon"
	if World.weather.level() >= WET_LEVEL:
		var winter := GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER
		return "snow" if winter else "mud"
	return "grass" if model == GRASS_MODEL or place == SkyState.Place.SWAMP else "road"


## Ein Schritt (nichts, wenn die Option aus ist; Schwimmen klingt immer)
static func step(place: SkyState.Place, model := "") -> void:
	var ground := surface(place, model)
	if not Settings.footsteps and ground != "swim":
		return
	Audio.play_variant(PREFIX % ground)
