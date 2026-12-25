# Änderungen

*[English version](CHANGELOG.en.md)*

Alle wichtigen Änderungen je Version, die neueste oben. Aufbau nach [Keep a Changelog](https://keepachangelog.com/de/1.1.0/).
Fertige Pakete gibt es unter [Releases](https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases).

## [0.9.1.10] – 2026-12-25

### Behoben

- **Blutzinnen:** Die Wachposten greifen nur noch auf ihren eigenen Feldern an, nicht mehr bei jedem Schritt irgendwo auf der Ebene.
- **Spielmenü über die Stadt-Optionen:** Rückfragen („Wirklich ein neues Spiel beginnen?“) liegen wieder über dem Menü und lassen sich mit
  Esc oder Rechtsklick schließen.
- Zwergenbinge: Der Einstieg ins Wasserbecken wird bei jeder Annäherung geprüft, nicht nur beim ersten Mal.
- Phex-Tempel: Ein Kampf beginnt auch auf den Feldern vor der Statue, nicht erst beim Blick auf die Truhe.
- Lowangen: Zwei Unterkünfte haben an manchen Tagen einen Platz frei; bisher waren sie immer belegt.
- Lowangen: Ein ehrlicher Bericht bei Meister Eolan ist wieder möglich.
- Bootsfahrt auf dem Svellt: Leck und Überfall kommen nur bei der ersten Fahrt.
- Tjolmar: Beim Straßenereignis um „Bengram“ trifft es die Helden mit den schlechtesten Würfen.
- Eine Pfeiltaste, die die Pause beendet, bewegt die Gruppe nicht mehr.

## [0.9.1.9] – 2026-12-25

### Neu

- **Updates im Spiel:** Im Hauptmenü sucht „Nach Updates suchen“ nach einer neuen Version, zeigt die Änderungen und lädt nur das,
  was sich geändert hat, statt jedes Mal das ganze Paket. Auf Wunsch sieht das Spiel beim Start von selbst nach.
- **Erweiterte Kampffelder (experimentell, ab Werk aus):** Landschaft, Stadt und Räume gehen rings um das Kampffeld weiter und füllen
  das ganze Bild. Den Rand zeigt eine Abdunklung, eine rote Linie oder beides (Optionen, Seite „Regeln“, Kampf).
- Alle Änderungen stehen jetzt gesammelt in `CHANGELOG.md`.

### Geändert

- Wer in einer Taverne Streit sucht und hinausgeworfen wird, darf sie einen Tag lang nicht mehr betreten.
- Name und Klasse im Inventar sitzen etwas tiefer.

### Behoben

- Knöpfe und Felder, die unter oder neben einem offenen Fenster liegen, reagieren nicht mehr auf die Maus.
- Mit ausgeklapptem Packesel im Inventar landen Gegenstände nicht mehr aus Versehen in den Körperplätzen dahinter.

## [0.9.1.8] – 2026-12-24

### Behoben

- Die Einrichtung erkennt die Steam-Ausgabe (Realms of Arkania 2 – Star Trail Classic, auf Deutsch). Bisher brach sie mit
  „DSA2_CD1.cue und DSA2_CD2.cue fehlen“ ab.
- Auch andere Abbilder derselben CDs (.bin/.cue) werden eher erkannt.

## [0.9.1.7] – 2026-12-24

### Geändert

- Die Einrichtung ist rund 30 % schneller.

## [0.9.1.6] – 2026-12-24

### Behoben

- Die Einrichtung braucht kein installiertes Git mehr (Abbruch bei 68 % mit „WinError 2“).

## [0.9.1.5] – 2026-12-23

Erste öffentliche Version.
