# Installation – Schritt für Schritt

*[English version below](#installation--step-by-step)*

## Das brauchst du

1. Einen Windows-Rechner (64 Bit) mit etwa **5 GB freiem Platz**.
2. **Dein eigenes Sternenschweif**, Version 1.02. Am einfachsten ist die Ausgabe von GOG
   (*Realms of Arkania: Star Trail – Digital Deluxe Edition*) oder Steam (*Realms of Arkania 2 – Star Trail Classic*).
   Die alten CDs gehen auch.

Ohne das Originalspiel startet der Port nicht. Er bringt keine Grafiken, keine Musik und keine Texte daraus mit.

## 1. Original installieren

Installiere Sternenschweif ganz normal, zum Beispiel über GOG oder Steam. Merke dir den Ordner, in den es installiert wird.
In GOG Galaxy findest du ihn über die Einstellungen des Spiels: **Installation verwalten → Ordner anzeigen**.
In Steam: Rechtsklick auf das Spiel, **Verwalten → Lokale Dateien durchsuchen**.
Wer die alten CDs benutzt, legt sie bereit.

## 2. Port herunterladen

1. Öffne auf der GitHub-Seite rechts den Bereich **Releases** und klicke auf die neueste Version.
2. Lade unter **Assets** die Datei `Sternenschweif-….zip` herunter.
   (Nicht „Source code“ – das ist nur der Quelltext.)

## 3. Entpacken

Klicke mit der rechten Maustaste auf die ZIP-Datei und wähle **Alle extrahieren …**. Nimm einen Ordner, in dem du
schreiben darfst, zum Beispiel `C:\Spiele\Sternenschweif`, nicht `C:\Programme`.
Starte das Spiel nie direkt aus der ZIP-Datei.

## 4. Starten

Doppelklick auf **`Sternenschweif.exe`**.

Vielleicht meldet Windows: *„Der Computer wurde durch Windows geschützt“*. Das passiert bei kleinen Projekten ohne
gekauftes Zertifikat. Klicke auf **Weitere Informationen** und dann auf **Trotzdem ausführen**.

## 5. Originaldaten einrichten (nur beim ersten Mal)

1. Klicke auf **Ordner hinzufügen …** und wähle den Ordner deines Sternenschweif aus Schritt 1.
2. Nur mit alten CDs: CD einlegen, **CD-Laufwerk hinzufügen …** anklicken, danach dasselbe mit der zweiten CD.
3. Klicke auf **Einrichten** und warte etwa 5 bis 15 Minuten (je nach Rechner). Das Fenster muss offen bleiben.
4. Danach startet das Spiel neu – fertig!

## Wenn etwas nicht klappt

| Problem | Lösung |
|---|---|
| „Es fehlen Dateien“ | Füge den obersten Ordner des Originalspiels hinzu, nicht einen Unterordner. Bei CDs beide einlesen. |
| „andere Fassung“ | Die Datei stammt nicht aus Version 1.02 oder wurde verändert. Installiere das Original neu. |
| Virenscanner meldet sich | Das Hilfsprogramm `einrichtung.exe` ist nicht signiert, dabei gibt es Fehlalarme. Lade nur von dieser GitHub-Seite. |
| Vorgefertigte Helden | Unter „Neues Spiel“ bei der ersten Frage **Vorgefertigte Gruppe** wählen (voreingestellt ist „Neue Gruppe“). Einzeln gibt es sie in der Heldenerschaffung über **Laden**. Fehlen sie dort, melde das mit der Datei `helden.txt` (Explorer: `%APPDATA%\Sternenschweif` in die Adresszeile eingeben). |
| Die Einrichtung bricht ab | **Protokoll öffnen** anklicken und den Text bei GitHub unter **Issues** melden. |

**Bitte hänge bei Fehlermeldungen niemals Originaldateien oder die Datei `nlt.pck` an.** Sie enthalten Daten des
Originalspiels und dürfen nicht weitergegeben werden.

**Spielstände** liegen in `%APPDATA%\Sternenschweif\saves`. 

## Aktualisieren

Im Hauptmenü auf **Nach Updates suchen** klicken. Das Spiel zeigt, was sich geändert hat, lädt nur die Unterschiede und startet
neu. Auf Wunsch sieht es beim Start von selbst nach (Optionen, Seite „Spiel“). Ist das aus, stellt das Spiel keine Verbindung ins
Internet her, solange du nicht auf den Knopf klickst.
Von einer Version vor 0.9.1.9 oder wenn das nicht klappt: neue ZIP in einen neuen Ordner entpacken. Spielstände, Einstellungen und
die eingerichteten Originaldaten bleiben in beiden Fällen erhalten, die Einrichtung ist nicht noch einmal nötig.
Was neu ist, steht in [CHANGELOG.md](CHANGELOG.md).

---

# Installation – step by step

**You need** a 64-bit Windows PC with about 5 GB of free space and **your own copy of Star Trail**, version 1.02
(easiest: *Realms of Arkania: Star Trail – Digital Deluxe Edition* from GOG or *Realms of Arkania 2 – Star Trail Classic* from
Steam; the old CDs work too).
The port contains no graphics, music or texts of the original and will not start without it.

1. **Install the original** as usual and remember its folder.
2. **Download the port:** open **Releases** on the GitHub page, choose the latest version and download
   `Sternenschweif-….zip` under **Assets** (not “Source code”).
3. **Extract** the ZIP (right-click, **Extract All …**) to a folder you can write to, e.g. `C:\Games\Sternenschweif`.
4. **Start** `Sternenschweif.exe`. If Windows shows “Windows protected your PC”, click **More info**, then
   **Run anyway**.
5. **Set up the original data** (first start only): add the folder of your original game (or the CD drive, one CD after
   the other), start the setup and wait about 5 to 15 minutes. The game then restarts.

If files are missing, add the top-level folder of the original game. If the setup fails, open its log and report the
text under **Issues**. **Never attach original game files or `nlt.pck`**; they must not be redistributed.
Saved games are in `%APPDATA%\Sternenschweif\saves` and survive updates.

**Updating:** click **Check for updates** in the main menu. The game shows what has changed, downloads only the differences and
restarts. If you like, it checks by itself at start (options, “Game” page). If that is off, the game never connects to the internet
unless you click the button. From a version before 0.9.1.9, or if this fails, unzip the
new ZIP to a new folder. Saved games, settings and the original data you have set up are kept either way; you do not have to run the
setup again. See [CHANGELOG.en.md](CHANGELOG.en.md) for what is new.
