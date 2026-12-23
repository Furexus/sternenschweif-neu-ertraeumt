class_name Credits
extends RefCounted
## Credits und Intro (G13.3), aus dem Hauptmenü (`GameMenu`, je ein eigener Eintrag) und im Spiel über „Spiel-Optionen“
## bzw. F8 (nur die des Originals, wie dort):
##
## - `show_original`: Credits des Originals (`OriginalCredits`, CREDITS.AIF mit den Mitwirkenden)
## - `show_port`: Credits des Ports (`PortCredits`)
## - `play_intro`: die Intro-Videos der CD-Fassung (Videos 2–6, dann 7–11 – ATTIC, FANPRO,
##   STARTR, INTRO1–7); ein Klick überspringt ein Video, Esc oder Rechtsklick das ganze Intro. Fehlen die Videos
##   (`tools/video_godot.py`), endet es gleich.

const ORIGINAL := "res://ui/credits/OriginalCredits.tscn"
const PORT := "res://ui/credits/PortCredits.tscn"
const VIDEO := "res://assets/nlt/video/%s.ogv"
const INTRO_VIDEOS: PackedStringArray = ["ATTIC", "FANPRO", "STARTR", "INTRO1", "INTRO2", "INTRO3", "INTRO4", "INTRO5",
	"INTRO6", "INTRO7"]


static func show_original() -> void:
	await Ui.run_scene(load(ORIGINAL).instantiate())


static func show_port() -> void:
	await Ui.run_scene(load(PORT).instantiate())


## Musik zum Intro: die Titelmusik THETRAIL (CD 1, Spur 2) von vorn; die Videos selbst sind stumm. Danach wieder die
## Musik des Menüs an derselben Stelle (Nutzerwunsch 19.12.2026; vorher lief die Menümusik einfach weiter)
const INTRO_MUSIC := 45


static func play_intro() -> void:
	Music.push(MusicTrack.by_id(INTRO_MUSIC))
	for video in INTRO_VIDEOS:
		if await Ui.video(VIDEO % video):
			break
	Music.pop()
