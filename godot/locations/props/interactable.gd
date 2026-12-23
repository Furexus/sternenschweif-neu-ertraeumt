class_name Interactable
extends Node
## Als Kind eines Objekts unter `Props` (Fahrplan G3.4): meldet, wenn die Gruppe das Feld des Objekts
## betritt (`stepped_on`) oder versucht, hineinzugehen, obwohl es gesperrt ist (`bumped`, z. B. mit
## einem `Blocker`). `event_id` nennt das Ereignis der Editor-Dateien, das es später auslöst (G6).

@warning_ignore("unused_signal")
signal stepped_on(facing: int)
@warning_ignore("unused_signal")
signal bumped(facing: int)

## Kennung des Ereignisses (Editor-Datei), leer = nur die Signale
@export var event_id := ""
