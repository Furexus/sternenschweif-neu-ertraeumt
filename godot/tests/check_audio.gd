extends Node
## Musik und Geräusche (G3.8, `docs/formate/AUDIO.md`): Musikstücke des Originals mit CD-Spur und
## MIDI-Vorlage, Wechsel, vorübergehende Stücke, Musik je Ort, Gebäude und Kampf, Geräusche nach
## Nummer, Zaubergeräusche, Treffergeräusche je Gegnerart, Schreie bei Schaden, Wettergeräusche.
## Ohne exportierte Klänge (`tools/audio_godot.py`) werden die Klangdateien nicht geprüft.
##
##     Godot --headless --path godot res://tests/CheckAudio.tscn

var _errors := 0


func _ready() -> void:
	_check_tracks()
	_expect(MusicTrack.by_id(25).title == "F037", "Stück 25 F037 (Ziffern im Namen)")
	_expect(Fx.instrument(37, true) == 175 and Fx.instrument(37, false) == 176 and Fx.instrument(46, true) == 177
			and Fx.instrument(95, false) == 180 and Fx.instrument(1, true) == 0, "Instrumentklänge: Harfe, Flöte, Laute")
	_expect(Fx.stream(Fx.HARP_GOOD) != null and Fx.stream(Fx.LUTE_BAD) != null, "Instrumentklänge liegen im Katalog")
	if FileAccess.file_exists("res://assets/nlt/speech/index.json"):
		var voice := Audio.play_speech(18)
		_expect(voice != null and voice.stream != null and Audio.play_speech(240) != null and Audio.play_speech(5000) == null,
				"Sprache: Eintrag 18 (ADEPT01), 240 (ARKAN_9), unbekannter Eintrag still")
		Audio.play_speech(240).stop()
		await Audio.say_spell(1, false)
		var male: String = Audio._voice.stream.resource_path
		await Audio.say_spell(85, true)
		_expect(male.ends_with("msp01.wav") and Audio._voice.stream.resource_path.ends_with("fsp85.wav"),
				"Zaubername: Spruch 1 Mann = MSP01, Spruch 85 Frau = FSP85")
	await _check_music()
	_check_places()
	_check_fx()
	await _check_computer_fight()
	_check_fight_marks()
	await _check_library()
	await _check_weather()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_tracks() -> void:
	var kvirasim := MusicTrack.by_id(28)
	_expect(kvirasim != null and kvirasim.title == "KVIRASIM" and kvirasim.cd == 1 and kvirasim.cd_track == 13
		and kvirasim.midi == "KVIRASIM.XMI", "Stück 28 KVIRASIM: CD 1 Spur 13, MIDI-Vorlage")
	_expect(MusicTrack.by_id(1).cd_track == MusicTrack.by_id(4).cd_track,
		"Tempel und Schmiede teilen sich eine CD-Spur (mehr MIDIs als Spuren)")
	_expect(MusicTrack.by_id(5).midi_songs == 8 and MusicTrack.by_id(6).midi_songs == 8,
		"STATUS und TAVERN haben 8 MIDI-Stücke")
	_expect(MusicTrack.by_id(39).stream_path == "res://assets/eigen/music/ELSURION.mp3",
		"eigene Fassung: Pfad unter assets/eigen/music")
	if ResourceLoader.exists(kvirasim.cd_path()):
		# MP3 aus den CD-Abbildern bzw. OGG der GOG-Ausgabe
		var stream := kvirasim.make_stream()
		_expect((stream is AudioStreamMP3 or stream is AudioStreamOggVorbis) and stream.get("loop"),
			"CD-Spur als MP3 bzw. OGG, läuft in Schleife")


func _check_music() -> void:
	Music.stop(0.0)
	var town := MusicTrack.by_id(28)
	var automap := MusicTrack.by_id(43)
	Music.play(town, 0.0)
	_expect(Music.current == town, "Stadtmusik läuft")
	Music.play(town, 0.0)
	_expect(Music.current == town, "dasselbe Stück läuft weiter")
	Music.push(automap, 0.0)
	_expect(Music.current == automap, "Automap verdrängt die Stadtmusik vorübergehend")
	Music.pop(0.0)
	_expect(Music.current == town, "zurück zur Stadtmusik")
	# Laden aus dem Esc-Menü in einen Kampf (PT8): das Menü legt seine Musik auf, das Laden leert den Stapel, der Kampf
	# legt seine auf; das Menü darf danach nichts mehr herunternehmen
	var fight_music := MusicTrack.by_id(FightScene.DEFAULT_MUSIC)
	Music.push(automap, 0.0)
	var menu_generation := Music.generation
	Music.clear_stack()
	Music.push(fight_music, 0.0)
	if Music.generation == menu_generation:
		Music.pop(0.0)
	_expect(Music.current == fight_music and Music.generation != menu_generation,
		"nach dem Laden bleibt die Kampfmusik, das Menü nimmt nichts herunter")
	Music.clear_stack()
	Music.play(town, 0.0)
	# Zwischensequenz mit demselben Stück (K1: ELSURION läuft schon): push/pop lassen es weiterlaufen; Vorspulen
	var before := Music.position()
	Music.push(town, 0.0)
	Music.skip_ahead(5.0)
	var after := Music.position()
	Music.pop(0.0)
	_expect(Music.current == town and (after - before >= 4.5 or town.make_stream() == null) and Music.position() >= after - 0.5,
		"dasselbe Stück in der Zwischensequenz läuft weiter, Vorspulen um 5 s (%.1f → %.1f)" % [before, after])
	var silent := MusicTrack.new()
	Music.play(silent, 0.0)
	_expect(Music.current == silent and silent.make_stream() == null, "Stück ohne Klang: still, aber aktuell")
	var layered := MusicTrack.new()
	layered.stream_path = town.cd_path()
	if town.make_stream() != null:
		layered.layers.append(town.make_stream())
	if not layered.layers.is_empty():
		_expect(layered.make_stream() is AudioStreamSynchronized, "dynamische Spuren laufen synchron")
	# Sequenzen (G3.8a): Instrument bei TAVERN/STATUS wechselt auf Sequenz 3/1/5, sonst nichts
	var tavern := MusicTrack.by_id(6)
	_expect(tavern.variant_paths.size() == 8 and tavern.variant_paths[3].ends_with("TAVERN_3.mp3")
		and MusicTrack.by_id(5).variant_paths[5].ends_with("STATUS_5.mp3"), "STATUS und TAVERN: Plätze für 8 Sequenzen")
	_expect(MusicTrack.instrument_sequence(46, true) == 1 and MusicTrack.instrument_sequence(46, false) == 2
		and MusicTrack.instrument_sequence(37, true) == 3 and MusicTrack.instrument_sequence(37, false) == 4
		and MusicTrack.instrument_sequence(95, true) == 5 and MusicTrack.instrument_sequence(95, false) == 6
		and MusicTrack.INSTRUMENT_TRACKS == [5, 6], "Sequenzen: Flöte 1/2, Harfe 3/4, Laute 5/6, gut/schlecht")
	var sample := Fx.stream(Fx.HARP_GOOD)
	if sample != null:
		var multi := MusicTrack.new()
		multi.stream_path = sample.resource_path
		multi.variant_paths = PackedStringArray(["", "", "", sample.resource_path])
		Music.play(multi, 0.0)
		_expect(not Music.play_variant(1) and Music.variant == 0, "Sequenz ohne eigene Fassung: Stück bleibt")
		_expect(Music.play_variant(3) and Music.variant == 3 and Music.current == multi, "Sequenz 3 läuft")
		Music.push(automap, 0.0)
		Music.pop(0.0)
		_expect(Music.current == multi and Music.variant == 3, "nach push/pop wieder Sequenz 3")
		Music.play(multi, 0.0)
		_expect(Music.variant == 0, "dasselbe Stück neu gespielt: wieder Sequenz 0")
		# Musizieren: nur bei STATUS/TAVERN; eigene Fassung der Sequenz einmal, dann wieder das Stück
		await SkillUse._play_instrument(37, false)
		_expect(Music.variant == 0, "Musizieren ohne Taverne/Status: nichts")
		multi.id = 6
		multi.variant_paths = PackedStringArray(["", "", "", "", sample.resource_path])
		Music.stop(0.0)
		Music.play(multi, 0.0)
		var heard := [-1]
		Music.track_changed.connect(func(_t: MusicTrack) -> void: if heard[0] < 0: heard[0] = Music.variant,
			CONNECT_ONE_SHOT)
		await SkillUse._play_instrument(37, false)
		_expect(heard[0] == 4 and Music.variant == 0 and Music.current == multi,
			"Harfe misslungen: Sequenz 4 einmal, danach wieder Sequenz 0")
	Music.stop(0.0)
	await get_tree().process_frame


func _check_places() -> void:
	_expect(MapLoader.info("BINGE3").music == MusicTrack.by_id(38), "BINGE3 spielt BINGE")
	_expect(MapLoader.info(MapLoader.TEST_MAP).music == MusicTrack.by_id(28), "Testkarte spielt KVIRASIM")
	_expect(MapLoader.info("NATURE").music == MusicTrack.by_id(42), "Sumpf spielt SWAMP")
	_expect(BuildingScreen.BUILDING_MUSIC[BuildingEntrance.Type.TEMPLE] == 1
		and BuildingScreen.BUILDING_MUSIC[BuildingEntrance.Type.SHOP] == 24, "Gebäudemusik: Tempel 1, Laden 24")
	_expect(FightScene.DEFAULT_MUSIC == 26, "Kampfmusik QCOMBAT")


func _check_fx() -> void:
	var exported := Fx.stream(Fx.MONEY) != null
	if exported:
		_expect(Fx.stream(0x99) == null, "leerer Eintrag in FX.DAT: kein Klang")
		_expect(Fx.spell(1) == Fx.SPELL_HERO and Fx.spell(2) == 144, "Zaubergeräusch: Tabelle, leer → 0x97")
	var dog := Enemy.new()
	dog.figure = IsoFigure.new()
	dog.figure.resource_path = "res://assets/nlt/fight/iso_chars/grim_wolf/grim_wolf.tres"
	_expect(Fx.enemy_hit(dog) == Fx.HIT_CANINE, "Grimwolf getroffen: Hundegeräusch")
	var beast := Enemy.new()
	beast.is_animal = true
	_expect(Fx.enemy_hit(beast) == Fx.HIT_ANIMAL and Fx.enemy_hit(Enemy.new()) == Fx.HIT_MONSTER,
		"Tier bzw. sonstiger Gegner")
	if exported:
		var hero := Hero.new()
		hero.max_life = 30
		hero.life = 30
		GameState.rules.conditions.damage(hero, 3, [] as Array[String])
		_expect(Audio.is_playing(), "Schaden außerhalb des Kampfs: Schmerzlaut")


## Kampfgeräusche an den Bildmarken (G15.10)
func _check_fight_marks() -> void:
	var hero := Hero.new()
	_expect(Fx.melee_category(hero) == -1 and Fx.hero_marker(hero, Fx.MARK_ATTACK) == 0x5A, "Held ohne Waffe: 0x5A")
	var sword := Weapon.new()
	sword.weapon_category = 2
	hero.body[Hero.RIGHT_HAND_SLOT] = sword
	_expect(Fx.hero_marker(hero, Fx.MARK_ATTACK) == 0x79 and Fx.hero_marker(hero, Fx.MARK_PARRY) == 0x79,
			"Held mit Schwert: Angriff und Parade 0x79")
	sword.weapon_category = 0
	var dagger := Fx.hero_marker(hero, Fx.MARK_ATTACK)
	sword.weapon_category = 1
	var blunt := Fx.hero_marker(hero, Fx.MARK_ATTACK)
	sword.weapon_category = 3
	var axe := Fx.hero_marker(hero, Fx.MARK_ATTACK)
	sword.broken = true
	var broken := Fx.hero_marker(hero, Fx.MARK_ATTACK)
	sword.broken = false
	sword.weapon_category = 4
	var bow := Fx.hero_marker(hero, Fx.MARK_ATTACK)
	_expect([dagger, blunt, axe, broken, bow] == [0x57, 0x59, 0x58, 0x5A, 0x5A],
			"Held: Messer 0x57, stumpf 0x59, Axt 0x58, zerbrochen und Fernwaffe 0x5A")
	_expect(Fx.hero_marker(hero, Fx.MARK_USE_ITEM) == 0x5D and Fx.hero_marker(hero, Fx.MARK_SHOOT) == 0xAB
			and Fx.hero_marker(hero, Fx.MARK_DIE) == 0, "Held: Gegenstand 0x5D, Schuss 0xAB, Sterben ohne Klang")
	_expect(Fx.enemy_marker(35, true, Fx.MARK_ATTACK) == 0x7F and Fx.enemy_marker(36, true, Fx.MARK_ATTACK) == 0x66
			and Fx.enemy_marker(41, false, Fx.MARK_ATTACK) == 0x89 and Fx.enemy_marker(41, false, Fx.MARK_PARRY) == 0x8B
			and Fx.enemy_marker(66, false, Fx.MARK_ATTACK) == 0x7E and Fx.enemy_marker(66, false, Fx.MARK_PARRY) == 0x8A
			and Fx.enemy_marker(29, true, Fx.MARK_ATTACK) == 0x78 and Fx.enemy_marker(21, false, Fx.MARK_ATTACK) == 0x7A,
			"Gegner greifen an: Hund 0x7F, Löwe 0x66, Zant 0x89/0x8B, Schlinger 0x7E/0x8A, Tier 0x78, sonst 0x7A")
	_expect(Fx.enemy_marker(35, true, Fx.MARK_DIE) == 0x4D and Fx.enemy_marker(23, false, Fx.MARK_DIE) == 0x4F
			and Fx.enemy_marker(28, false, Fx.MARK_DIE) == 0x76 and Fx.enemy_marker(46, false, Fx.MARK_DIE) == 0x4C
			and Fx.enemy_marker(20, false, Fx.MARK_DIE) == 0x4D, "Gegner sterben: Tier 0x4D, Dämon 0x4F, Harpyie 0x76, "
			+ "Menschenähnliche 0x4C, sonst 0x4D")
	var dog: IsoFigure = load("res://assets/nlt/fight/iso_chars/steppe_dog/steppe_dog.tres")
	var warrior: IsoFigure = load("res://assets/nlt/fight/iso_chars/m_warrior/m_warrior.tres")
	_expect(dog != null and dog.kind == "enemy" and dog.sprite_id == 35 and dog.marker(&"attack_se", 1) == Fx.MARK_ATTACK
			and dog.marker(&"step_se", 1) == Fx.MARK_STEP_ENEMY, "Steppenhund: Sprite 35, Angriffsmarke auf Bild 2, Schritt 0x19")
	_expect(warrior != null and warrior.kind == "hero" and warrior.marker(&"attack_sword_se", 1) == Fx.MARK_ATTACK
			and warrior.marker(&"parry_se", 1) == Fx.MARK_PARRY, "Krieger: Marken für Angriff und Parade")
	var dog_enemy := Enemy.new()
	dog_enemy.is_animal = true
	_expect(Fx.fight_step(dog, dog_enemy) == 0x56 and Fx.fight_step(warrior, null) == 0x54, "Feldschritt: Tier 0x56, Held 0x54")


func _check_library() -> void:
	var library := SoundLibrary.get_default()
	_expect(library.by_id(Fx.DEATH_MALE).name == "hero_death_male" and library.by_id(Fx.DEATH_MALE).category == "Held",
		"Klangkatalog: 0x4C heißt hero_death_male (Held)")
	_expect(library.by_name("fight_dice_throw") != null and library.by_name("footstep_snow_4") != null
		and library.by_name("footstep_swim_4") != null and library.by_name("ambience_tavern_3") != null,
		"eigene Klänge im Katalog: Würfel, Schritte")
	if library.by_name("fight_dice_throw").stream() != null:
		_expect(Audio.play_sound("fight_dice_throw", 1.0, 0.15) != null
			and Audio.play_sound("fight_dice_throw", 1.0, 0.15) == null, "zwei Würfe zugleich: ein Würfelklang")
	var footsteps := Settings.footsteps
	Settings.footsteps = true
	_expect(Footsteps.surface(SkyState.Place.DUNGEON) == "dungeon", "Schritte im Dungeon")
	GameState.world.weather_index = 0
	GameState.world.weather_level = 4
	_expect(Footsteps.surface(SkyState.Place.CITY) in ["mud", "snow"], "Schritte bei Regen: Matsch bzw. Schnee")
	GameState.world.weather_level = 0
	_expect(Footsteps.surface(SkyState.Place.CITY) == "road" and Footsteps.surface(SkyState.Place.CITY, "GRASS") == "grass"
		and Footsteps.surface(SkyState.Place.CITY, "WATER") == "swim", "Schritte: Straße, Gras, Schwimmen")
	Audio._next_variant.erase("footstep_road")
	Footsteps.step(SkyState.Place.CITY)
	Footsteps.step(SkyState.Place.CITY)
	_expect(Audio._next_variant.get("footstep_road") == 2, "Schritte reihum (Round Robin)")
	# erweitertes Tonmenü: ausgeschaltete Klänge werden übersprungen, der Pegel wirkt
	var off := Settings.sounds_off
	var levels := Settings.sound_levels
	Settings.sounds_off = PackedStringArray(["footstep_road_3"])
	Settings.sound_levels = {"footstep_road_1": 150}
	_expect(Audio.next_variant("footstep_road").name == "footstep_road_4", "ausgeschalteter Klang übersprungen")
	_expect(Audio.play_sound("footstep_road_3") == null, "ausgeschalteter Klang bleibt still")
	var entry := library.by_name("footstep_road_1")
	_expect(is_equal_approx(entry.play_volume_db(), entry.volume_db + linear_to_db(1.5)), "Pegel 150 %")
	Settings.sounds_off = off
	Settings.sound_levels = levels
	Settings.footsteps = footsteps
	# Umgebungsgeräusche: Arten nach Ort, Tageszeit, Wetter, Gebäude; Varianten reihum
	GameState.world.weather_level = 0
	World.clock.advance(((12 - World.clock.hour()) % 24 + 24) % 24 * 3600)
	_expect(Ambience.location_kind("KVIRASIM", SkyState.Place.CITY) == "village_day_sunny"
		and Ambience.location_kind("LOWANGEN", SkyState.Place.CITY) == "city_day"
		and Ambience.location_kind("BINGE3", SkyState.Place.DUNGEON) == "dungeon_binge"
		and Ambience.location_kind("NATURE", SkyState.Place.SWAMP) == "swamp", "Umgebung je Ort am Tag")
	World.clock.advance(12 * 3600)
	_expect(Ambience.location_kind("KVIRASIM", SkyState.Place.CITY) == "village_night+wolves"
		and Ambience.location_kind("LOWANGEN", SkyState.Place.CITY) == "city_night", "nachts Wolfsgeheul, nicht in Lowangen")
	GameState.world.weather_level = 4
	_expect(Ambience.travel_kind() in ["weather_rain_heavy", "weather_snow"], "Reise: starker Regen bzw. Schnee")
	GameState.world.weather_level = 0
	_expect(Ambience.building_kind(BuildingEntrance.Type.TAVERN, null) == "tavern"
		and Ambience.building_kind(BuildingEntrance.Type.BROTHEL, null) == "silence", "Umgebung je Gebäude")
	Ambience._next.erase("tavern")
	var first := Ambience._next_entry("tavern")
	_expect(first.name == "ambience_tavern_1" and Ambience._next_entry("tavern").name == "ambience_tavern_2",
		"Varianten reihum")
	var holder := Node.new()
	add_child(holder)
	Ambience.set_kind(holder, "inn")
	Ambience._check_left = 0.0
	await get_tree().process_frame
	_expect(Ambience.current_kind() == "inn" and Ambience.current_entry().name == "ambience_inn", "Gasthaus: Schleife läuft")
	var duck_inn := Music.duck_db()
	# Taverne: die Musik wird leiser, solange die Tavernengeräusche mit ihren Musikern laufen (PT44)
	var volume_before := Settings.ambience_volume
	var on_before := Settings.ambience_on
	Settings.ambience_on = true
	Settings.ambience_volume = maxf(volume_before, 0.5)
	Ambience.set_kind(holder, "tavern")
	Ambience._check_left = 0.0
	await get_tree().process_frame
	var duck_tavern := Music.duck_db()
	Settings.ambience_on = false
	Ambience._check_left = 0.0
	await get_tree().process_frame
	var duck_off := Music.duck_db()
	Settings.ambience_on = on_before
	Settings.ambience_volume = volume_before
	_expect(duck_inn == 0.0 and duck_tavern == Ambience.TAVERN_MUSIC_DB and duck_off == 0.0,
		"Taverne: Musik %d dB leiser, Gasthaus und Umgebung aus nicht" % Ambience.TAVERN_MUSIC_DB)
	holder.queue_free()
	await get_tree().process_frame
	Ambience._check_left = 0.0
	await get_tree().process_frame
	_expect(Ambience.current_kind() == "" and Ambience.current_entry() == null and Music.duck_db() == 0.0,
		"Quelle fort: Stille, Musik wieder normal")


## Computerkampf: leiser, höchstens wenige Geräusche zugleich, dasselbe nie doppelt; danach wieder normal
func _check_computer_fight() -> void:
	await get_tree().process_frame
	var streams: Array[AudioStream] = []
	for i in 8:
		var tone := AudioStreamWAV.new()
		tone.data = PackedByteArray()
		tone.data.resize(44100)
		streams.append(tone)
	Audio.set_computer_fight(true, 1.0)
	var medium := Audio.play(streams[0]).volume_db
	Audio.set_computer_fight(true, 8.0)
	var turbo := 0.0
	for stream in streams + streams:
		turbo = Audio.play(stream).volume_db
	Audio.play(streams[7])
	var playing := Audio._players.filter(func(player: AudioStreamPlayer) -> bool: return player.playing)
	var same := playing.filter(func(player: AudioStreamPlayer) -> bool: return player.stream == streams[7])
	_expect(medium == -4.0 and turbo == -10.0 and playing.size() <= Audio.COMPUTER_FIGHT_VOICES and same.size() == 1,
		"Computerkampf: %.0f dB, Turbo %.0f dB, %d Geräusche zugleich" % [medium, turbo, playing.size()])
	Audio.set_computer_fight(false)
	_expect(Audio.play(streams[1]).volume_db == 0.0, "danach wieder normal laut")
	for player: AudioStreamPlayer in Audio._players:
		player.stop()


func _check_weather() -> void:
	var effects: WeatherEffects = load("res://locations/sky/WeatherEffects.tscn").instantiate()
	add_child(effects)
	effects.show_weather(1.0, false)
	_expect(effects.heavy_rain_sound.playing and not effects.rain_sound.playing, "starker Regen: Geräusch läuft")
	effects.show_weather(0.5, true)
	_expect(effects.snow_sound.playing and effects.snow_sound.stream is AudioStreamOggVorbis
		and (effects.snow_sound.stream as AudioStreamOggVorbis).loop, "Schnee: Schneewind in Schleife")
	_expect(SoundLibrary.get_default().variants(effects.thunder_sound_name).size() == 2, "zwei Donner im Klangkatalog")
	effects.queue_free()
	await get_tree().process_frame


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
