# Änderungen

*[English version](CHANGELOG.en.md)*

Alle wichtigen Änderungen je Version, die neueste oben. Aufbau nach [Keep a Changelog](https://keepachangelog.com/de/1.1.0/).
Fertige Pakete gibt es unter [Releases](https://github.com/Furexus/sternenschweif-neu-ertraeumt/releases).

## [0.9.3.6] – 2026-12-28

### Behoben

- **Dungeons:** Hebel, Rattenlöcher, Pilzgeflecht und ein Ausgang konnten hinter ihrer Wand verschwinden. Sie sind jetzt immer zu sehen.
- **3D-Ansicht:** Häuser, Türen und Einrichtung waren in sich spiegelverkehrt, dadurch lief zum Beispiel die Schrift auf Tafeln rückwärts. Bei einer neuen
  Einrichtung stimmt das von selbst. Wer schon eingerichtet hat, braucht dafür einmal eine neue: das Spiel beenden, im Ordner `%APPDATA%\Sternenschweif`
  die Datei `nlt.pck` löschen, das Spiel starten und die Originaldaten wieder auswählen. Das ist freiwillig; Spielstände und Einstellungen bleiben.

## [0.9.3.5] – 2026-12-26

### Behoben

- **Lager in Stadt und Dungeon:** Das Spiel fragt wieder, wie viele Stunden die Gruppe schlafen soll (mindestens drei, höchstens bis 8 Uhr), und die Helden
  erholen sich entsprechend. Bisher brachte eine ruhige Nacht dort nur wenige LE. Kommt ein Dieb, erholt sich niemand, wie im Original.
- **Praiodan:** Ist er in der Gruppe, hat eine ruhige Nacht im Lager jetzt dieselben Folgen wie im Original.
- **Spielmenü:** Ein Doppelklick auf „Optionen“ oder Esc während des Seitenwechsels verschiebt die Seiten nicht mehr. Liegt ein Ereignisfenster darunter,
  schließt Esc das Menü trotzdem. Würfelfenster erscheinen nicht mehr über dem Menü; das Spiel wartet mit der Probe, bis es geschlossen ist.
- **Tasten belegen:** Esc bricht die Eingabe ab, statt selbst zugewiesen zu werden.
- **Schnellladen:** Wer im selben Augenblick die Automap öffnete, konnte danach nichts mehr bedienen.
- **Heldenerschaffung:** Knöpfe hinter dem Kontextmenü leuchten nicht mehr auf.
- **Truhen:** Nach vielen Versuchen stand im Text „%s“ statt des Namens.

## [0.9.3.4] – 2026-12-26

### Geändert

- **Klassenwahl zeigt alle Klassen:** Hinter den wählbaren stehen abgedunkelt alle übrigen, die am besten passende zuerst, jeweils mit den Werten, die noch
  fehlen. Ein Klick darauf erklärt, was umzuverteilen ist und ob schon Tauschen genügt.
- **Eigenschaften:** Lebensenergie, Astralenergie, Ausdauer und Magieresistenz stehen direkt unter den Eigenschaften statt am unteren Rand, die Zeilen haben
  mehr Abstand, und alle Zahlen stehen in einer Linie.

## [0.9.3.3] – 2026-12-26

### Neu

- **Ein ganzes Schiff:** Der Kampf an Bord findet jetzt auf einem richtigen Schiff statt, mit Bug, Bordwand, Mast und Segel, Beiboot, Ladeluke, Rotzen,
  Kajüte und Achterdeck. Mast und Segel stehen hinter dem Kampffeld und verdecken keine Figur.
- **Gelände um das Kampffeld:** Felsstufen, Hänge und Wiesen ziehen sich in freien Formen durch die Landschaft.
- **Große Motive:** Felsmassive, Wäldchen, Seen, Ruinen, ein Steinkreis und das Gerippe eines Riesentiers. Einige der kleineren stehen auch auf den
  Kampffeldern selbst.

### Geändert

- **Ruhigere Umgebung:** Statt vieler kleiner Dinge gibt es wenige große und viel freien Boden, nur manchmal steht mehr herum. Stehen auf dem Kampffeld
  viele Bäume, geht der Wald ringsum weiter.
- **Charaktererschaffung:** Rückgängig und Vorwärts für jeden Schritt, bis ganz zum Anfang (Pfeile oben, Strg+Z und Strg+Y). Derselbe Wurf bringt
  danach wieder dasselbe Ergebnis.
- **Klassisch Schritt für Schritt:** Auf Wunsch startet die Erschaffung mit einem einzigen Knopf, fragt bei jedem Wurf, für welche Eigenschaft er gilt, und
  führt dann mit „Weiter“ durch Klasse, Kampfwerte, Talente, Zauber, Portrait und Namen. Das Spiel fragt nach dem Startbildschirm
  von „Neues Spiel“ danach; umschalten geht auch unter dem Würfel oder in den Optionen.
- **Warum geht das nicht?** Lässt sich etwas nicht steigern oder verschieben, bleibt das Plus grau stehen; ein Klick oder die Maus darüber nennt den Grund.
- Ist keine Klasse wählbar, steht da, welche am nächsten dran ist und was fehlt, dazu, welche allein durch Tauschen der Werte ginge.
- Die Auswahl der Kampffigur zeigt die Figuren in Originalgröße statt vergrößert.
- Der Würfel der Erschaffung leuchtet, solange noch nicht gewürfelt ist.
- **Marktplatz:** Die Gebäude am Rand sind geschlossen und eingerichtet, Mauerenden zeigen Stein statt grauer Flächen, und am Bildrand halbierte Büsche und
  Felsen sind wieder ganz.

## [0.9.3.2] – 2026-12-25

### Neu

- **Zwanzig weitere Kampffiguren für die Helden:** Jede Heldenklasse hat jetzt für Mann und Frau drei Figuren zur Wahl. Neu sind zum Beispiel ein Ritter mit
  Topfhelm, ein Jäger im Wolfsfell, ein Magier mit Turban und ein Druide mit Widderschädel. Auswählen lassen sie sich in der Charaktererschaffung.
- **Neue Figuren in bestehenden Kämpfen:** Viele Gegner teilten sich bisher eine Figur. Jetzt tragen sie passende eigene: Die Hexe im Moor ist eine alte Frau,
  Schwarzmagier tragen dunkle Roben, Druiden sehen nicht mehr aus wie Priester, und Räuber, Elfen, Jäger und Verfolger sind bunt gemischt. Unter Optionen →
  Regeln → Kampf → Gegner lässt sich das auf den Stand von DSA2 zurückstellen.

### Geändert

- **Kämpfe starten fast ohne Ladepause:** Das Spiel lädt Figuren und Kampfbretter nach dem Start im Hintergrund, und die eigenen Figuren liegen jetzt in je
  einem Sammelbild statt in Hunderten Einzelbildern.

## [0.9.3.1] – 2026-12-25

### Neu

- **Tempo einstellen:** Unter Optionen → Spiel lässt sich eintippen, wievielmal so schnell die Zeit beim Schlafen und auf der Reise abläuft.

### Geändert

- **Schlafen und Reisen gehen schneller:** beim Schlafen dreimal, auf der Reise zweimal so schnell wie bisher.
- **Inventar:** Holzknöpfe statt der gelben Pfeile, auch am Beutefach und beim Packesel. Beide Fächer haben eine neue Schriftrolle mit Holzschiene, das Schwert scheint nicht mehr durch. Ohne Krankheit, Gift und Ähnliches folgt „Größe“ direkt auf „Schutzgott“.
- **Umgebungsgeräusche** (Wetter, Städte, Dungeons, Gebäude) sind 3 dB lauter. Alles andere bleibt, wie es war.
- **Kampffeld:** Bäume und Mauern ragen links und rechts nicht mehr über den Bildrand hinaus.
- **Neues Spiel:** mehr Abstand zwischen den Fragen.
- **Portraits** von Melina und Arva von Harben ausgebessert.

## [0.9.3.0] – 2026-12-25

### Neu

- **Zwanzig neue Kampffiguren für die Helden:** Zu jeder Heldenklasse gibt es für Mann und Frau eine zweite, ganz neu gebaute Figur mit denselben
  Animationen wie die des Originals.
- **Kampffigur wählen:** Die Charaktererschaffung zeigt neben dem Geschlecht die Kampffigur. Ein Klick darauf öffnet die Auswahl: zuerst die Figuren der
  Klasse, auf Wunsch alle.

## [0.9.2.3] – 2026-12-25

### Behoben

- **Nachtlager auf Reisen:** An verschütteten Wegen, am Fähranleger und in Dragans Unterkünften schläft die Gruppe bis 8 Uhr morgens, nicht mehr
  einfach acht Stunden.
- **Fähre:** Der Fährmann nennt die richtige Wartezeit statt „0 Stunden“. Kommt vor 18 Uhr kein volles Boot zusammen, vergeht beim Fragen keine Zeit.
- **Blutzinnen:** Eine entschärfte Türfalle verletzt niemanden mehr.
- **Startgeld:** Wer die Helden der Startgruppe einzeln lädt, bekommt je Held nur dessen Anteil. Alle sechs zusammen haben 131 Dukaten statt 786.
- **Zauber gegen Skelette, Tiere und magische Wesen**, denen sie nichts anhaben: Es kostet nur noch die halben AE, bei Tieren gar keine.
- **Zauber im Kampf:** „Verwandlung beenden“ kostet, was es soll, und misslingt bei zu wenig AE. Eigenschaften lassen sich nicht mehr mehrfach steigern.
  Der Böse Blick gibt dem Verhexten zwei Attacken je Runde. Duplicatus zum dritten Mal und ein zweiter Feuerbann kosten nichts.
- **Balsam und Armatrutz** gehen auch mit wenigen AE. Misslungene Beschwörungen und Radau ohne Hexenbesen kosten AE wie im Original.
- **Zauber der Gegner:** Ring und Feuerbann schützen zusammen besser vor dem Ignifaxius. Balsam, Eisenrost und „Verwandlung beenden“ kosten die Gegner
  so viel wie im Original.
- **Esc** schließt das Inventar auch, wenn das Spielmenü auf einer anderen Taste liegt.

## [0.9.2.2] – 2026-12-25

### Neu

- **Stufenaufstieg:** Die Meldung bietet „Ja, der Computer steigert automatisch“ an. Danach steht da, was gestiegen ist – ganz ohne Inventar.
- **„Computer verteilt“** fragt mit Kippschaltern, was der Computer übernehmen soll: Eigenschaften, Talente, Zauber. Was du schon selbst verteilt hast,
  bleibt und zählt als verbraucht.
- **AT und PA umlegen:** Ein Minus neben AT und PA nimmt Punkte aus dem laufenden Aufstieg wieder weg, solange er nicht abgeschlossen ist. Ältere
  Punkte bleiben, wo sie sind.
- **W, A, S und D** bewegen in der 3D-Ansicht wie die Pfeiltasten. Wer Tasten umgelegt hat, behält seine Belegung.
- **Packesel im Inventar:** Der Pfeil zu den Packtaschen trägt sein Bild.

### Geändert

- **Erinnerung an offene Steigerungen:** Sie kommt nur noch für den Helden, der beim Schließen des Inventars gezeigt wird.
- **Computerkampf:** Die Geräusche sind leiser, je schneller, desto mehr, und es klingen nur noch wenige zugleich.

### Behoben

- **Erweiterte Kampffelder:** Regen und Schnee fallen jetzt überall im Bild und gleich dicht. Auf manchen Brettern blieb rechts und unten ein Streifen
  trocken und zu hell.
- **Pfeile am Beutefach und am Packesel** zeigten in die falsche Richtung.
- **Fenster vor dem Computerkampf:** Der Text ragte unten in den Rahmen.

## [0.9.2.1] – 2026-12-25

### Behoben

- **Nach Updates suchen:** Der Knopf steht jetzt immer im Hauptmenü. Bisher fehlte er, wenn im Spielordner die Datei `dateien.json` nicht lag, etwa
  nach einem Kopieren von Hand. Das Update lädt in diesem Fall alle Dateien ganz.

## [0.9.2.0] – 2026-12-25

Gegner und Computerkampf verhalten sich glaubwürdiger, der Packesel wird lebendiger, und fehlende Bilder des Originals sind da.

### Neu

- **Moral der Gegner:** Fällt der Anführer oder die halbe Gruppe, verlieren menschenähnliche Gegner manchmal den Mut und fliehen. Abschaltbar unter
  Regeln → Kampf → Gegner.
- **Heilmittel im Computerkampf:** Schwer verletzte Helden nehmen Heiltränke und Heilkräuter aus ihrem Gepäck. Ein Fenster mit Kippschaltern fragt
  vor dem Kampf, ob Zauber und Heilmittel erlaubt sind.
- **Panik bei schweren Wunden:** Ein Held mit kaum noch Lebensenergie muss eine Probe auf Selbstbeherrschung bestehen. Misslingt sie, flieht er
  und lässt sich nicht mehr steuern, bis ihn jemand heilt. Abschaltbar unter Regeln → Kampf → Helden.
- **Den Packesel versorgen:** „Wunden heilen“, Balsam und Hexenspeichel wirken auch auf ihn. Heiltränke bekommt er per Rechtsklick auf den Trank:
  „Dem Esel verabreichen“.
- **Lebensenergie des Packesels** als Balken neben seinem Symbol, im Kampf unter dem Portrait.
- **Computerkampf:** Wer dem Tod nahe ist und Transversalis beherrscht, rettet sich damit, wenn Zaubern erlaubt ist.
- **Phextempel:** Die Szene vor der Statue zeigt die drei Phexgeweihten bildfüllend, Texte und Antworten stehen darunter.
- **Blutzinnen:** Die Höhlenspinnenkönigin ist zu sehen.
- **Kerker von Lowangen:** Landet die Gruppe in der Zelle, erscheint deren Bild.
- **Destructibo:** Wird ein Gegenstand zerstört, läuft die Animation mit Pentagramm und Kerzen.
- **Kampf berechnen:** Am Ende zeigt ein Schlussbild Sieg oder Niederlage.

### Geändert

- **Computerkampf:** Wer keinen freien Platz neben einem Gegner findet, schließt auf, statt weit weg stehen zu bleiben.
- **Ziele der Gegner:** Gegner greifen eher an, wer nah ist oder sie gerade verletzt hat, statt alle auf denselben Magier zu zielen. Tiere,
  Untote, einfache Kämpfer und Anführer verhalten sich verschieden. Gegen ein Gardianum verschwenden Zauberer keine Schadenszauber mehr.
- **Zauber im Computerkampf:** Eure Helden wählen nach dem Nutzen statt zufällig, kennen mehr Sprüche (etwa Armatrutz, Gardianum, Hexenspeichel
  und Hagelschlag) und sparen Astralenergie für die Heilung.
- **Helden im Computerkampf** sichern, wenn sie nicht angreifen können, ziehen sich mit schweren Wunden zurück, heben geworfene Waffen auf und
  helfen dem Packesel.
- **Türen, Eis und Pulverfässer:** Alle von der KI gesteuerten Figuren machen einen Bogen um Eis und Pulverfässer. Türen öffnen sie, wenn der Weg
  sonst viel länger wäre (Tiere, Untote und große Wesen nicht). Zauberkundige Helden zünden Pulverfässer, neben denen nur Gegner stehen.
- **Wasser im Kampf:** Gegner und Helden im Computerkampf gehen um Wasser herum, wenn der Umweg nicht zu lang ist. Tiere gehen nie hinein.
  Wer im Wasser steht, versinkt darin bis zum Bauch.
- **Beute und Packtaschen im Inventar:** Die Schriftrolle ist etwas breiter und hat keine dunklen Reste mehr am Rand.
- **Packesel im Kampf:** Schwer beladen ist er langsamer. Er trottet umher, wenn keine Gefahr droht, und geht oft durch, wenn er verletzt wird.
  „Sanftmut“ und „Herr der Tiere“ beruhigen ihn.
- **Durchgegangener Packesel:** Nach dem Kampf sucht Ihr ihn. Meist findet Ihr ihn wieder, selten bleibt er samt seiner Last verschwunden. Was dabei
  geschieht, erzählen über hundert kleine Texte je nach Landschaft und Wetter.
- Gegner beachten den Packesel kaum noch, außer sie stehen direkt neben ihm. Verletzt sie ein Held, lassen sie von ihm ab.
- Stirbt der Packesel, dürft Ihr seine Last auch nach einer Flucht verteilen.
- **Ehrung in Lowangen:** Der Magistrat spricht seine beiden Sätze wie im Original während des Films, der Text steht unter dem Bild.

## [0.9.1.12] – 2026-12-25

Noch eine Runde Vergleich mit dem Original. **Niederlagen und Fluchten sind jetzt gefährlicher.**

### Geändert

- **Niederlage und Flucht:** Wer am Ende noch bewusstlos, schlafend oder versteinert auf dem Kampffeld liegt, stirbt. Lebt sonst niemand,
  ist das Spiel zu Ende.
- **Flucht aus einem Dungeonkampf:** Die Helden verlieren sich aus den Augen. Jeder steht als eigene Gruppe bis zu acht Schritte entfernt und
  muss die anderen wiederfinden.

### Behoben

- **Das Spiel blieb stehen,** wenn ein Kampf begann und kein Held handeln konnte.
- **Gespräche mit Wirten:** Nach Zimmer, Essen oder Wein geht das Gespräch weiter. Dasselbe gilt für die Musik beim Schäfer, die Legende der
  Roglima und den Stadtplan im Hesinde-Tempel.
- Lowangen: Die Wirte geben die richtigen Hinweise auf Ailian und Ansvell; sie waren vertauscht. Dragan und zwei Vermieter wollen nach ihrem
  Angebot erst einmal nicht mehr reden.
- Lernt die Gruppe ein neues Stichwort, obwohl die Geduld des Gegenübers gerade zu Ende ist, darf sie noch eine Frage stellen.
- Im Haus gespeichert und geladen: Gavrons Verfolgung und das Nachspiel im Schauhaus beginnen trotzdem, sobald die Gruppe draußen ist.
- Zwingtanz senkt auch die Parade des Gegners. Beschworene und verhexte Gegner verletzen Wesen nicht, die gegen gewöhnliche Waffen immun sind.
- Ecliptifactus verdoppelt auch Fernkampfschaden und Waffengift, aber nicht den Zuschlag eines kritischen Treffers. Dazu kleine Korrekturen
  bei Patzern, zerbrochenen Waffen und Tollwut.

## [0.9.1.11] – 2026-12-25

Noch einmal gründlich mit dem Original verglichen. Einige Kämpfe und Fallen sind dadurch etwas schwerer, viele Proben etwas leichter.

### Behoben

- **Wer beginnt:** Bei Überfällen auf der Reise, im Lager in der Wildnis und in einigen festen Kämpfen haben wie im Original die Gegner
  die erste Runde.
- **Aufstellung:** In rund 20 Kämpfen beginnen Schützen, Zauberer und Anführer weiter hinten statt gleich vor den Helden.
- **Hindernisse:** Durch Büsche, Bäume, Truhen und Statuen, über Brückenränder und die Brüstung der Empore in der Zwergenbinge kann man nicht
  mehr hindurchgehen. Truhen öffnet man wie bisher vom Feld davor.
- **Knapp verfehlt:** An rund 35 weiteren Stellen (Fallgruben, Geheimtüren, Schwimmen, Schleichen …) gilt eine um einen Punkt verfehlte
  Probe wie im Original als gelungen. Der Schalter dafür steht wie bisher in den Optionen.
- Zwergenbinge: 13 Fallen und Unfälle richten den vollen Schaden an; nach dem Durchwühlen eines Grabs ohne Axt steht ein untoter Zwerg auf;
  der Ablauf am Altar, an der Zisterne und am Wasserrad stimmt.
- Tempel des Namenlosen: Das Fallgitter lässt sich mit einer zweiten Gruppe an den Haken heben. Gibt es keine zweite Gruppe, geht es auch so,
  damit niemand gefangen ist. Gartengeräte und Krüge verhalten sich wie im Original.
- Blutzinnen: Brunnen, Schmutz und Gestank wirken nach 24 Stunden wieder, statt nur einmal im ganzen Spiel.
- Reise: Nach einer Nacht in der Herberge steht das Boot in Svellmia und Norhus weiter zur Wahl, die Fähre in Hilvalla immer. Zum Jagen
  taugt auch der zweite Speer. An der Burgruine kommt der Tagebucheintrag schon bei der Ankunft.
- Kvirasim: Nach dem Vorspann sitzt die Gruppe gleich am Tisch, ohne noch einmal nach dem Platz gefragt zu werden.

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
