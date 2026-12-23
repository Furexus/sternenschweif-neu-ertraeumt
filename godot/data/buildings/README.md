# Eigene Gebäude

Hier liegen selbst erstellte Gebäude als Godot-Ressourcen, z. B. eine Herberge oder ein Laden für neue Inhalte.

1. Im Godot-Dateisystem Rechtsklick auf diesen Ordner → *Neu* → *Ressource…* → `InnData`, `ShopData`, `TavernData`,
   `TempleData`, `SmithData`, `HealerData` oder `BrothelData` wählen.
2. Werte im Inspector setzen und hier speichern (z. B. `herberge_am_fluss.tres`).
3. Im Ereigniseditor erscheint das Gebäude danach im Knoten „Gebäude betreten“ (die Liste wird bei jedem Laden und
   Speichern neu gelesen), markiert als „eigenes“.

Die Gebäude des Originals erzeugt `tools/referenz_godot.py` nach `godot/assets/nlt/data/buildings/` (nicht im Repo).
