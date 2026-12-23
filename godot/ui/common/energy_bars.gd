class_name EnergyBars
extends HBoxContainer
## LE- und AE-Balken eines Helden nebeneinander (`LifeBar`), wie im Kampf neben dem Portrait: LE nach
## Füllstand grün bis rot, AE rot, nur für Zauberkundige. Benutzt im HUD neben jedem Portrait und im
## Charakterbildschirm. Ohne Zauberkraft (maximale AE 0 – nicht aktuelle AE 0: ein Magier mit 0 AE zeigt eine
## leere, schwarze Leiste) bleibt der Platz der AE-Leiste leer stehen, damit nichts verrutscht.

@onready var _life: LifeBar = $LifeBar
@onready var _astral: LifeBar = $AstralBar


## Werte von `hero` zeigen; ohne Helden sind die Balken weg
func show_hero(hero: Hero) -> void:
	visible = hero != null
	if hero == null:
		return
	_life.show_value(hero.life, hero.max_life - hero.life_loss)
	_astral.show_value(hero.astral_energy, hero.max_astral)
	# unsichtbar, aber mit ihrem Platz (nicht `visible`, das würde die Leisten zusammenschieben)
	_astral.modulate.a = 1.0 if hero.max_astral > 0 else 0.0
