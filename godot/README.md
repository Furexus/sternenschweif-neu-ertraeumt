# Godot-Projekt: Ordnerstruktur

Die Ordner sind nach Themen geordnet, nicht nach Dateityp: Skripte, Szenen und Ressourcen
eines Themas liegen beieinander (`docs/GODOT_FAHRPLAN.md` 2.4, eingeführt mit G0.2).
Datei-, Klassen- und Knotennamen sind englisch, Kommentare und Anzeigetexte deutsch
(`docs/UMBENENNUNG_G0.md`).

| Ordner | Inhalt |
|---|---|
| `main/` | Einstieg: `Main.tscn` mit `ModeSlot`, in den der `SceneRouter` genau einen Spielmodus hängt |
| `autoload/` | Autoloads: `Settings` (Optionen, Regelvarianten), `InputManager` (Eingabekontexte, Tastenaktionen), `KeyBindings` (Tastenbelegung der Optionen, kein Autoload), `GameState` (Gruppen, Gast, Weltzustand `world`), `SceneRouter` (Moduswechsel), `Database` (Referenzdaten: Gegenstände, Talente, Heldenklassen, Gebäude, Merkerkatalog), `EventBus` (Signale), `Ui` (Hinweis, Ja/Nein mit `await`), `Audio` (Klangpool, nur Geräusche), `Music` (Musik über allen Szenen). `World` liegt in `world/` |
| `audio/` | Musik und Geräusche (G3.8): `MusicTrack` (ein Stück; die Stücke des Originals in `audio/music/dsa/`), `SoundLibrary`/`SoundEntry` (Klangkatalog `audio/sounds.tres`: Name, Kategorie, Datei, Lautstärke), `Fx` (Nummern der Geräusche in FX.DAT), `Footsteps` (Schrittgeräusche), `AudioLoop` (Schleifen für jedes Format) |
| `world/` | Autoload `World` (`World.tscn`): Uhr (`Clock`, Kalender aus `GameState.rules.calendar`) und die Systeme, die auf sie hören: Zeitwirkungen, Gifte, Krankheiten, Stündliches und Tollwutanfall (`ConditionSystem`), Hunger und Durst (`NeedsSystem`), Licht, das abbrennt (`ItemSystem`), Tageswechsel der Läden und Märkte (`TradeSystem`), Wetter (`WeatherSystem`), Zeitgeber (`TimerSystem`), Tagebuch-Auslöser (`DiarySystem`, Texte und Suche in `Diary`). Dazu der Weltzustand des Spielstands (`WorldState`: Merker, Götterstimmung, gehalten von `GameState.world`) und der Merkerkatalog (`FlagCatalog`, liest `data/dsa/events/flags.json`) |
| `core/` | regelneutrale Bausteine: GIF schreiben (`GifWriter`, für die GIF-Aufnahme der Debug-Konsole), alle Originaltexte über Datei und Nummer (`NltTexts`: LTX, TLK, Gesprächsthemen, allgemeine Antworten, Formate und Platzhalter), Spielstand (`save/`: `SaveSerializer`, `SaveCodec`) |
| `rules/` | Regelwerk, austauschbar: Schnittstellen `Ruleset` (aktiv: `GameState.rules`), `CheckRules` (Proben), `AdvancementRules` (Stufenaufstieg), `CreationRules` (Erschaffung), `CalendarRules`, `WeatherRules`, Kampf `CombatRules` mit Zaubern im Kampf `CombatMagic`, Würfel `Dice`; `RuleOptions` (Regelvarianten DSA2/Regelbuch) |
| `rules/dsa2/` | DSA2-Regeln: Regelwerk `RulesetDSA2` mit den Proben `ChecksDSA2`, dem Stufenaufstieg `AdvancementDSA2`, der Erschaffung `CreationDSA2`, Kalender `CalendarDSA2`, Wetter `WeatherDSA2`, Zuständen (Schaden, Krankheiten, Gifte, Zeitwirkungen, Rausch) `ConditionsDSA2`, Hunger und Durst `NeedsDSA2`, Schlaf `RestDSA2`, Traglast `CarryingDSA2`, Handel `TradeDSA2`, Magie `MagicDSA2` (mit `AlchemyDSA2`), Kampf `CombatDSA2` (mit Zaubern im Kampf `CombatMagicDSA2`), Tempel (Opfer, Wunder) `TempleDSA2`, Herbergen `InnDSA2`, Tavernen `TavernDSA2`, Heiler `HealerDSA2`, Bordelle `BrothelDSA2`, Schmieden `SmithDSA2`, Lagerhäuser `DepotDSA2`, „Talent anwenden“ `SkillUse` und Gegenständen `ItemsDSA2` (mit `ConsumeDSA2` für Essen, Trinken und Gifte und `ItemCollectionsDSA2` für Schlüsselbund und Rezeptbuch); Abläufe mit Rückfragen: Heiltalente (`HealingSkills`), Tollwutanfall (`RabiesAttack`), Türen öffnen (`DoorLock`), Truhen öffnen und leeren (`ChestLock`); Regeldaten als Ressourcen in `talents/`, `hero_classes/` und `magic_schools/` (erzeugt von `tools/referenz_godot.py`, im Repo) |
| `characters/` | `Character`, `Hero`, `Party`, Erschaffung (`HeroCreation`), Portraits (`PortraitCatalog`), Heldendateien `.d2c` (`HeroFile`), Krankheits- und Giftverlauf (`Affliction`), Zeiteffekte (`TimedEffect`), Referenzklassen `Talent`, `HeroClassData` und `MagicSchoolData` |
| `items/` | `Item` mit `Armour`, `Weapon`, `Food`, `Consumable` (nur Daten; was man damit tut, regelt `GameState.rules.items`) |
| `locations/` | 3D-Erkundung: `ExplorationMode.tscn` (3D-Ansicht und HUD; zeigt im Editor die Karte als 3D-Vorschau, Automap und Charakterbildschirm hängt `exploration_mode.gd` erst beim Start ein), Kartenaufbau (`MapLoader`, baut 3D aus der Layout-Szene `MapLayout`; bewegliche Teile der Modelle als
Bildfolge, `ModelAnimation`), Spielerbewegung, Ortszustand für den Spielstand (`LocationState`: aufgedeckte Felder, Feldobjekte) |
| `locations/fields/` | Feldobjekte der Kartenszenen (im 2D-Editor aufs Feld gerastet): `Door` (Schloss, Schlüssel, Zustand) und `BuildingEntrance` (Gebäude: Art, Datensatz, Eingangsseite, Marktstand) |
| `locations/maps/` | Kartenszenen (`MapLayout`): die Originalkarten (erzeugt von `tools/karten_godot.py`, mit den Ereignisauslösern unter `Events`) und die bemalte Testkarte `testmap.tscn` |
| `locations/buildings/` | Gebäude: Datensätze der DAT-Tabellen (`BuildingData` mit `ShopData`, `InnData`, `TavernData`, `HealerData`, `SmithData`, `TempleData`, `BrothelData`; Dateien in `assets/nlt/data/buildings/`), der Innenbildschirm `BuildingScreen` (Animation statt 3D-Ansicht, Menü in den HUD-Sockeln), der Ladenbildschirm `ShopScreen` mit einem Geschäft je Aufruf (`ShopDeal`: `ShopBuyDeal`, `ShopSellDeal`, `RepairDeal`, `DepositDeal`, `WithdrawDeal`), der Lagerbestand `DepotStock`, die Dienste je Gebäudeart (`BuildingService` mit `TempleService`, `InnService`, `TavernService`, `HealerService`, `BrothelService`, `SmithService`, `DepotService`) und `BobPlayer` (spielt BOB-Animationen aus `assets/nlt/bob/`); der Spielmodus „Gebäude“ `BuildingMode` für Häuser außerhalb einer Stadtkarte (Dörfer an der Reise, Ereignisknoten `enter_building`) |
| `locations/automap/` | Automap als eigene Szene `Automap.tscn` (Kartenübersicht mit Taste M; zeigt die Kacheln der geladenen Kartenszene), in `ExplorationMode.tscn` instanziert |
| `combat/` | Kampf: `FightScreen.tscn`, Figuren, KI, Wegfindung, Gegner- und Würfeldaten |
| `combat/magic/` | Darstellung der Zauber im Kampf (`FightMagicView`; die Wirkung steht im Regelwerk, `CombatMagicDSA2`) und die `Spell`-Ressource |
| `combat/dice/` | sichtbare 3D-Würfel im Würfelfenster |
| `combat/decor/` | eigene Dekoration der Kampffelder (A122): `FightDecor`, Verteilung, Boden (`FightGround`), Ausblenden (`DecorFade`), TileSet, Themen je Kampf |
| `combat/fights/dsa/` | die 171 Kämpfe des Originals als Szenen; **erzeugt** von `tools/build_fight_assets.gd`, nicht im Repo |
| `ui/common/` | gemeinsame Fenster: Ereignisfenster mit Bild (`EventWindow`), Popup-Liste, Ja/Nein-Frage, Zahleneingabe, Stapel teilen/Regler (`PopupSplit`), Lebensbalken, Seitenwechsel mit Gleiten (`SlideTransition`), Debug-Konsole mit Spielbefehlen (`DebugCommands`) und GIF-Aufnahme mit F11 (`GifRecorder`) und Auswahltabelle (`DebugTable`) |
| `ui/cutscene/` | Zwischensequenzen der Ereignisse mit eigenem Szenensystem (`CutscenePlayer`: Kvirasim, Gashok, Traum, Schwarzmagier; `Ui.cutscene`), bildfüllende Szene eines Ereignisses mit Texten und Antworten unter dem Bild (`EventScene`, `Ui.open_event_scene`: Phextempel) |
| `ui/dialog/` | Gesprächsfenster (`DialogTalk`, G6.6): Portrait, Frage, Antwort, Stichwörter, Tagebuch-Symbol; den Ablauf steuert `events/DialogRunner` |
| `locale/` | Übersetzungen der eigenen Texte (G17): Vorlage `messages.pot`, je Sprache `<code>.po` (gettext, `tools/lokalisierung.py`, `docs/LOKALISIERUNG.md`) |
| `ui/title/` | Titelablauf beim Start (`TitleSequence`, G9.2): Titelbild, Hinweise, Studio; danach das Hauptmenü (`GameMenu.open_title`) |
| `ui/diary/` | Tagebuch (`DiaryScreen`, G6.7): zwei Seiten im 16:9-Buch, blättern, schreiben, suchen; Daten und Texte in `world/Diary`, Einträge in `WorldState.diary` |
| `ui/hud/` | Rahmen der 3D-Ansicht mit Heldenportraits (`Hud`) |
| `ui/menus/` | Spielmenü (Esc: Neues Spiel, Laden, Speichern, Optionen, Beenden; `GameMenu`) und Optionsbildschirm (`OptionsMenu`, G9.3: Vollbild mit Reitern Ton, Bild, Spiel, Proben, Regeln; Aussehen `ui/themes/options_theme.tres`) und Hilfe (Untermenü im `GameMenu`: Waffen und Rüstungen je Klasse `ClassEquipment`, PT46; Voraussetzungen der Klassen) |
| `ui/screens/` | Vollbildschirme, bisher der Charakterbildschirm |
| `ui/new_game/` | Neues Spiel (G13.1): Startbildschirm (`NewGameSetup`: Startgruppe, Spielmodus, Regeln, Schwierigkeit) und Ablauf bis ins Spiel (`NewGameFlow`, auch die Erschaffung im Tempel) |
| `ui/character_generation/` | Charaktererschaffung (G13.1, `CharacterGeneration`) mit eigenen Szenen für Kampfwerte/Talente/Zauber (`CreationListPage`), Klassenwahl, Portraitwahl und Heldendateien `.d2c`; Logik in `characters/HeroCreation` |
| `ui/game_over/` | Spielende (G13.2): Wächter `GameOver` unter der Hauptszene (auch der Sieg nach dem Outro) und Bildschirm `EndingScreen` |
| `ui/credits/` | Credits des Originals (`OriginalCredits`) und des Ports (`PortCredits`), Intro (`Credits.play_intro`; G13.3) |
| `ui/themes/` | Themes (Popup, Charakterbildschirm, Erschaffung) |
| `tools/` | Editor- und Kommandozeilenskripte, z. B. der Bau der Kampfszenen; der Klangtest `SoundBoard.tscn` (Lautstärke je Klang abstimmen, F6) |
| `tests/` | Prüfszenen und -skripte (`Check*.tscn`, `check_*.gd`) und der Testläufer `RunTests.tscn`, der sie alle als eigene Prozesse startet (Befehle in `CLAUDE.md`) |
| `events/` | Ereignisse und Gespräche aus den Editor-Dateien: Lader `EditorFileLoader` (`load()` auf `.devt`, `.evt`, `.dtlk`, `.tlk`), `EditorFile` mit je einem `EditorFlow` pro Ereignis bzw. Gespräch, `EventImage` (Bild und Lage im Ereignisfenster); Ereignisläufer `EventRunner` mit den Handlern `EventFlowNodes`, `EventTextNodes`, `EventHeroNodes`, `EventWorldNodes`, `EventPlaceNodes` (Ortswechsel, Kartenänderung, Bild/Ton/Musik, Beute), `EventPartyNodes` (Gegenstand hergeben, Held verlässt die Gruppe, Laden), dazu `EventLocation` (Erkundung, Karte, Figur), `EventConditions`, `EventFormula`, `EventPlaceholders`, `EventHeroes`, `EventStatus`, `EventEngine`, Fenster/Eingaben `EventUi`, Ereignisliste der Debug-Konsole `EventCatalog` |
| `data/` | Editor-Dateien (Ereignisse, Gespräche); DSA-Inhalte unter `data/dsa/`; eigene Gebäude (Ressourcen `InnData`, `ShopData` …) unter `data/buildings/` – der Ereigniseditor listet sie im Knoten „Gebäude betreten“ |
| `assets/eigen/` | eigene Grafiken (im Repo) |
| `assets/nlt/` | aus den Originaldaten erzeugte Assets (`tools/*.py`), **nicht im Repo** |
| `addons/` | Editor-Plugins (Vorschau der Kampffiguren) |

`locations/sky/`: Himmel und Licht der 3D-Ansicht (`SkyState` rechnet Tageszeit, Dämmerung, Lichttabelle
und Zeitanzeige wie das Original; `LocationSky` stellt Environment und Licht ein, klassisch oder modern; Himmels-Shader, Palettenbegrenzer,
`WeatherEffects` für Regen und Schnee).

`locations/props/`: Bausteine für eigene Objekte unter `Props` (`NltModel`, `GridSnap`, `Blocker`,
`Interactable`). `content/dsa/locations/`: die 3D-Ortsszene je Karte (`MapLoader` mit Kartennamen und den Werten des
Orts – Ortsart, Startplatz, Licht, Palette, Musik, Wasserereignis –, `Props` für eigene 3D-Objekte; angelegt von
`tools/karten_godot.py`, im Repo). `ui/setup/`: Bildschirm „Originaldaten einrichten“ (`OriginalDataSetup`, ohne `nlt.pck`); `core/nlt_pack.gd` (`NltPack`): hängt `nlt.pck` ein. `content/game_content.gd` (`GameContent`) mit `content/dsa/game_content.tres`: der
Inhalt des Spiels (Regelwerk-Kennung, Startgruppe, NPCs, Datenordner, Orte des Ereigniskatalogs); `events/dsa/`:
DSA-Tabellen der Engine-Funktionen (`EngineTablesDSA`).

`camp/`: Lager (G10.7): Spielmodus `CampMode.tscn` mit HUD, Lager-Animation und dem Menü „Lager-Optionen“
(Wachen, Vorräte, Kräuter, Talent, Magie, Schlafen mit Vorfall, Weiterreisen); Regeln in `GameState.rules.camp`.
Nächtliche Besucher und die Folgen am Morgen sind Ereignisse der Art `camp_night` (`data/dsa/events/reise_lager.devt`).
Später auch für das Lager in Stadt und Dungeon (G5.7).

`travel/`: Überlandreise (G10). Weltkarte `WorldMap` (erzeugt nach `assets/nlt/travel/world_map.tscn`)
mit Wegen `TravelRoute` (Line2D), Kreuzungen `TravelJunction` (Ankunft in Orten), Orten `TravelPlace` und festen
Ereignissen `TravelEventMarker` (fest oder zufällig je zugeordneter Strecke; rasten im Editor auf Kreuzung
oder Route ein; `TravelMode` startet sie mit der Lage für die Reisebedingungen); `JunctionGraph` (Richtungen,
Halteregel, kürzester bekannter Weg); Spielmodus `TravelMode.tscn` (Karte, Figur, rote Wegline, Klick-Ziel)
mit `TravelController` (Takte, Tempo aus `GameState.rules.travel`, Abschnitte und Kreuzungen bekannt, Umdrehen,
Bootsfahrt) und der Reiselage der Gruppe `TravelPosition` (`Party.travel`, im Spielstand); Debug-Beschriftung
`TravelDebugLabels` (Befehl `travel labels`/`ids`); Orte betreten und verlassen, Sonderziele `TravelPlaces`;
was unterwegs von selbst geschieht `TravelUnderway`;
Reiseleiste
`TravelBar.tscn` (mit `TravelHorse`), Kompassrose `CompassRose`, Reisemenüs `TravelMenus`. Das Logo-Menü
(Spiel-Optionen, Tagebuch, Credits) ist `ui/menus/logo_menu.gd` (`LogoMenu`).
