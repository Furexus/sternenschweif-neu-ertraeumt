class_name LoadingScreen
extends CanvasLayer
## Minimaler Ladebildschirm: schwarz, darauf ein Balken. Wer lädt, setzt `progress` (0–1) und
## entfernt ihn danach (z. B. das Vorladen der Gebäude einer Karte in `ExplorationMode`).

@onready var _bar: ProgressBar = %Bar


func set_progress(value: float) -> void:
	_bar.value = value
