extends Node
## Autoload `World`: die laufende Welt (`docs/GODOT_FAHRPLAN.md` 2.2). Kinder sind die
## Uhr und die Systeme, die auf sie hoeren; jedes laesst sich im Editor einzeln abschalten
## (Knoten deaktivieren). Kommt spaeter dazu: Tagebuch.

@onready var clock: Clock = $Clock
@onready var weather: WeatherSystem = $Weather
@onready var timers: TimerSystem = $Timers
@onready var needs: NeedsSystem = $Needs
@onready var event_clock: EventClockSystem = $EventClock
