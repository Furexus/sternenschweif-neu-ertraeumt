class_name RulesetDSA2
extends Ruleset
## Das Regelwerk von DSA2 (*Sternenschweif*), nach `docs/regeln/` und `docs/charaktere/`.
## Abweichungen vom Regelwerk und Fehler des Originals schaltet `Settings.rules` (`RuleOptions`).


func _init() -> void:
	id = &"dsa2"
	checks = ChecksDSA2.new(dice)
	advancement = AdvancementDSA2.new(dice)
	creation = CreationDSA2.new(dice, advancement)
	calendar = CalendarDSA2.new()
	weather = WeatherDSA2.new(dice)
	conditions = ConditionsDSA2.new(dice)
	needs = NeedsDSA2.new()
	rest = RestDSA2.new(dice, conditions)
	carrying = CarryingDSA2.new()
	items = ItemsDSA2.new(dice, conditions)
	trade = TradeDSA2.new(dice, checks)
	magic = MagicDSA2.new(dice, checks, conditions, items, rest)
	temple = TempleDSA2.new(dice, conditions, items, trade)
	inn = InnDSA2.new(dice, rest, trade, conditions, needs)
	tavern = TavernDSA2.new(dice, checks, conditions, trade, needs)
	healer = HealerDSA2.new(dice, conditions)
	brothel = BrothelDSA2.new(dice, conditions, needs, rest, trade)
	smith = SmithDSA2.new(dice, trade, items)
	depot = DepotDSA2.new(dice, trade, items)
	dialog = DialogTopicsDSA2.new()
	travel = TravelDSA2.new(dice, conditions, items)
	camp = CampDSA2.new(dice, checks, conditions, items, travel)
	combat = CombatDSA2.new(dice)
