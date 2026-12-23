class_name Ruleset
extends RefCounted
## Austauschbares Regelwerk (GODOT_FAHRPLAN.md 3.5): Die Spiellogik fragt immer das aktive
## Regelwerk `GameState.rules`, nie eine Regelklasse direkt. So lässt sich DSA2 später durch ein
## anderes Regelwerk ersetzen, ohne Kampf, Ereignisse oder Bildschirme anzufassen.
##
## Je Thema ein Teil mit fester Schnittstelle (Basisklasse hier in `rules/`, Umsetzung im Ordner
## des Regelwerks, z. B. `rules/dsa2/`). Bisher: `checks` (Proben, G2.1), `advancement`
## (Stufenaufstieg, G2.2), `creation` (Erschaffung, G2.3), `calendar` und `weather` (G2.4),
## `conditions`, `needs`, `rest` und `carrying` (G2.5), `items` (G2.6), `trade` (G2.7), `magic`
## (G2.8), `temple` (G7.3), `inn` und `tavern` (G7.4), `healer`, `brothel`, `smith` und `depot` (G7.5), `travel` (G10.2), `camp` (G10.7), `dialog` (G15), `combat` (G18.6; Entwurf
## `docs/regeln/KAMPF_REGELWERK_ENTWURF.md`, in Scheiben aus dem Kampfbildschirm herausgelöst).

## Kennung des Regelwerks (S3, G18.9): steht im Spielstand; ein Stand mit fremder Kennung lässt sich nicht laden.
## Das Spiel wählt sein Regelwerk über `GameContent.ruleset_id` (`GameState.ruleset_for`)
var id: StringName = &""
## Würfel, die alle Teile gemeinsam benutzen
var dice := Dice.new()
## Proben auf Eigenschaften, Talente und Zauber, bester/schlechtester Held
var checks: CheckRules
## Stufenaufstieg: Eigenschaften, LE/AE, MR, Steigerungsversuche (G2.2)
var advancement: AdvancementRules
## Charaktererschaffung (G2.3)
var creation: CreationRules
## Kalender: Spielbeginn, Tageswechsel, Feste, Jahreszeit, Datumstext (G2.4)
var calendar: CalendarRules
## Wetter (G2.4)
var weather: WeatherRules
## Zustände am Helden: Schaden und Heilung, Bewusstlosigkeit, Gifte, Krankheiten, Zeitwirkungen (G2.5)
var conditions: ConditionRules
## Hunger und Durst (G2.5)
var needs: NeedsRules
## Schlaf und Regeneration (G2.5)
var rest: RestRules
## Traglast und Bewegung (G2.5)
var carrying: CarryingRules
## Gegenstände: Körperplätze, Anschauen, Benutzen, Essen und Trinken, Licht (G2.6)
var items: ItemRules
## Geld, Preise, Feilschen, Läden und Märkte (G2.7)
var trade: TradeRules
## Magie außerhalb des Kampfs: Magie-Menü, Sprüche, Zaubergegenstände, Alchemie; AE-Kosten (G2.8)
var magic: MagicRules
## Tempel: Opfer und Wunder (G7.3)
var temple: TempleRules
## Herbergen: Essen, Zimmer, Nächte (G7.4)
var inn: InnRules
## Tavernen: Bier, Wein, Essen, Zeche, Runden (G7.4)
var tavern: TavernRules
## Heiler: Wunden, Krankheiten, Gifte, Versteinerung (G7.5)
var healer: HealerRules
## Bordelle: Preis, Stündchen, Nacht (G7.5)
var brothel: BrothelRules
## Schmieden: Öffnungszeit, Reparatur, Werkstatt (G7.5)
var smith: SmithRules
## Lagerhäuser: Unglücke, Lagerkosten, Einlagern, Abholen (G7.5)
var depot: DepotRules
## Gespräche: Themen zu Gesprächsbeginn (G15)
var dialog: DialogRules
## Überlandreise: Tempo, Bootsfahrt, Eilmarsch (G10.2)
var travel: TravelRules
## Lager: Essen, Vorfälle, Wachen, Vorräte, Kräuter, Erschöpfung (G10.7)
var camp: CampRules
## Kampf: Nahkampf, Schaden, Patzer, Waffengift, Schutz der Helden (G18.6)
var combat: CombatRules
