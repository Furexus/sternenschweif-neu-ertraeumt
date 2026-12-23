class_name Startup
extends RefCounted
## Programmstart (G18.3, Code-Durchsicht L4): liest beim Start hinter dem Titelbild alle kleinen Tabellen, die sonst beim
## ersten Gebrauch mitten im Spiel gelesen würden. Die Lader bleiben, wo sie sind; es ändert sich nur der Zeitpunkt.
## Die Referenzdaten lädt schon `Database` in seinem `_ready` (L1). Prüfszenen ohne Hauptszene laden weiter bei Bedarf.
##
## Gemessen am 14.11.2026: rund 0,15 s (die Hauptszene gibt die Dauer mit `print_verbose` aus; mit `--verbose` ist
## jeder Ladevorgang viel langsamer, dort nicht messen).


## Alles vorladen; liefert die Dauer in Millisekunden
static func warm_up() -> float:
	var start := Time.get_ticks_usec()
	NltTexts.preload_all()                 # 115 LTX, 185 Gespräche
	Diary.terms(0)                         # Suchbegriffe (D_SEARCH)
	Diary.diary_items()                    # Gegenstände mit Tagebucheintrag (I_ENTRY)
	EventConditions.item_class(0)          # Gegenstandsklassen der Bedingungen
	FightAI.monster_classes()              # Sprüche je Zauberklasse der Gegner
	DynamicFight.data()                    # Tabellen des dynamischen Kampfs
	FightSceneBuilder.manifest()           # Kampf-Manifest (3 MB, für den dynamischen Kampf)
	CutscenePlayer._load_data()            # Zwischensequenzen
	Audio.preload_speech_names()           # Namen der Sprachproben
	MusicTrack.by_id(0)                    # Musikstücke nach Nummer
	return (Time.get_ticks_usec() - start) / 1000.0
