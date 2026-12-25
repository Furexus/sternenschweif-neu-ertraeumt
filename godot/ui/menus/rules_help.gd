class_name RulesHelp
extends Control
## Hilfe „Spielregeln“ (Playtest PT54, aus dem Menü): die Spielmechaniken für neue Spieler in eigenen Worten, je Thema eine
## Seite (links die Themen, rechts der Text). Grundlage sind unsere Regeln (`docs/regeln/`, `rules/dsa2/`); Angaben, die von
## einer Regelvariante abhängen, bleiben allgemein. Keine Lösungshinweise.

signal closed

## Je Thema: Titel, dann die Absätze (BBCode)
const TOPICS := [  # TR
	[
		"Erste Schritte",
		"Du führst eine Gruppe von bis zu sechs Helden durch das Nordland; ein Gast kann sich als siebter anschließen. Unten stehen die Portraits, rechts die Symbole für alles, was die Gruppe gerade tun kann – fährst du mit der Maus darüber, sagt ein Hinweis, wofür sie stehen.",
		"[color=#ffcc73]Bewegen:[/color] Pfeiltasten, W, A, S, D oder ein Klick in die 3D-Ansicht. Ein Rechtsklick in der Stadt oder im Dungeon öffnet die Möglichkeiten am Ort (Lager, Magie, Gruppe teilen …).",
		"[color=#ffcc73]Helden:[/color] Ein Doppelklick auf ein Portrait öffnet den Charakterbildschirm mit Inventar, Talenten und Zaubern. Portraits lassen sich mit der Maus auf einen anderen Platz ziehen.",
		"[color=#ffcc73]Tasten:[/color] Esc öffnet das Spielmenü (Speichern, Laden, Optionen, Hilfe), F5 speichert schnell, F9 lädt den Schnellspielstand. Alle Tasten lassen sich in den Optionen unter „Tasten“ umlegen.",
		"[color=#ffcc73]Regelvarianten:[/color] Viele Abläufe lassen sich in den Optionen unter „Regeln“ zwischen dem Original (DSA2) und einer modernen Fassung umschalten. Diese Hilfe beschreibt die Grundzüge; einzelne Zahlen können je nach Einstellung abweichen.",
	],
	[
		"Eigenschaften",
		"Jeder Held hat sieben [color=#ffcc73]gute Eigenschaften[/color]: Mut (MU), Klugheit (KL), Charisma (CH), Fingerfertigkeit (FF), Gewandtheit (GE), Intuition (IN) und Körperkraft (KK). Je höher, desto besser.",
		"Dazu kommen sieben [color=#ffcc73]schlechte Eigenschaften[/color]: Aberglaube (AG), Höhenangst (HA), Raumangst (RA), Goldgier (GG), Totenangst (TA), Neugier (NG) und Jähzorn (JZ). Hier ist ein niedriger Wert gut: Gelingt eine Probe auf eine schlechte Eigenschaft, gibt der Held seiner Schwäche nach. Ein jähzorniger Held tobt etwa an einem Schloss, das nicht aufgehen will, und verletzt sich dabei; wer Totenangst hat, kann vor Untoten davonlaufen.",
		"Einige Werte wirken überall: Die Körperkraft bestimmt, wie viel ein Held tragen kann. Mut, Klugheit und die Stufe heben die [color=#ffcc73]Magieresistenz[/color] (MR), die vor feindlichen Zaubern schützt; Aberglaube senkt sie deutlich.",
		"Gute Eigenschaften steigen beim Stufenaufstieg, schlechte lassen sich dabei senken. Zauber, Tränke, Krankheiten, Gifte und manche Gegenstände ändern sie zeitweise.",
	],
	[
		"Proben",
		"Ob etwas gelingt, entscheiden Würfel. Auf Wunsch zeigt ein Würfelfenster jeden Wurf (Optionen, Reiter „Proben“); verdeckte Proben bleiben auch dann verborgen.",
		"[color=#ffcc73]Eigenschaftsprobe:[/color] ein zwanzigseitiger Würfel (W20). Die Probe gelingt, wenn der Wurf den Wert der Eigenschaft nicht übersteigt. Eine Erschwernis wird zum Wurf gezählt, eine Erleichterung abgezogen. Eine 20 misslingt immer.",
		"[color=#ffcc73]Talent- und Zauberprobe:[/color] drei W20, je einer für die drei Eigenschaften, die zum Talent oder Zauber gehören. Die Augensumme wird mit der Summe der drei Eigenschaften verglichen; der Talentwert (TaW) bzw. Zauberfertigkeitswert (ZfW) gleicht schlechte Würfe aus, eine Erschwernis zehrt ihn auf. Zwei Zwanzigen misslingen immer.",
		"Schuss- und Wurfwaffen würfeln nur einen W20 gegen einen Wert aus Klugheit, Gewandtheit, Körperkraft und dem Talent. Nahkampftalente werden nicht so geprobt, sie stecken in Attacke und Parade.",
		"Wenn die Gruppe etwas gemeinsam versucht, würfelt oft der Held mit dem besten Talent. Ein hoher Wert in Talenten wie Sinnesschärfe, Fährtensuchen oder Wildnisleben zahlt sich deshalb schon bei einem Helden aus.",
	],
	[
		"Lebensenergie und Heilung",
		"Die [color=#ffcc73]Lebensenergie[/color] (LE, roter Balken am Portrait) sinkt durch Wunden, Stürze, Gifte, Krankheiten, Hunger und Durst. Unter 5 LE bricht ein Held bewusstlos zusammen und kann nichts mehr tun; bei 0 LE ist er tot. Tote kehren nur mit göttlicher Hilfe zurück – speichere also rechtzeitig.",
		"[color=#ffcc73]Von selbst:[/color] Jede ungestörte Nacht bringt LE zurück, in einer guten Herberge mehr als in einer schlechten oder im Lager.",
		"[color=#ffcc73]Heilkunde:[/color] Mit dem Talent „Wunden heilen“ versorgt ein Held die Wunden eines anderen – nie seine eigenen; danach muss der Verletzte einen Tag warten, bis man es wieder versuchen kann. Darum lohnt es sich, wenn zwei Helden heilen können.",
		"[color=#ffcc73]Weitere Hilfe:[/color] Heiler in den Städten nehmen Geld für ihre Dienste, Heiltränke und Kräuter wirken sofort, manche Zauber ebenso, und auch die Götter helfen gelegentlich.",
	],
	[
		"Krankheiten und Gifte",
		"Krankheiten holt man sich auf der Reise bei schlechtem Wetter ohne Kopfbedeckung und Umhang, bei Kälte ohne Wintermantel und Schuhe, durch Wunden nach einem Kampf, durch Tierbisse – und bei kranken Gefährten. In einer Herberge wird niemand krank.",
		"Eine Krankheit kostet jeden Tag LE oder schwächt die Eigenschaften. Die meisten klingen nach einigen Tagen von selbst ab, Frostschäden aber nie, und manches Fieber kann sogar töten. Kranke Helden erholen sich im Schlaf nicht.",
		"Gifte wirken schneller: Ein vergifteter Held verliert in kurzen Abständen LE oder wird geschwächt, bis das Gift abklingt oder behandelt wird.",
		"Heilen lassen sich beide mit den Talenten „Krankheit heilen“ und „Gift heilen“ (wieder nur an anderen Helden), bei einem Heiler, mit passenden Kräutern, Tränken und Zaubern und mit etwas Glück im Tempel. Welches Leiden ein Held hat, zeigt der Charakterbildschirm.",
	],
	[
		"Hunger, Durst und Schlaf",
		"Hunger und Durst steigen mit jeder Stunde, der Durst doppelt so schnell. Die beiden Balken im Charakterbildschirm zeigen den Stand. Wird es knapp, essen und trinken die Helden von selbst aus dem Gepäck; du kannst ihnen auch Essen oder ein Getränk aus dem Inventar auf den Mund oder auf den passenden Balken ziehen.",
		"Ist nichts mehr da, verlieren die Helden LE. Verhungern können sie nicht, aber sie werden bewusstlos, und ihre höchste LE schrumpft. In einer Stadt findet sich immer Wasser, und in einer Herberge ruhen Hunger und Durst.",
		"[color=#ffcc73]Vorräte:[/color] Proviantpakete und gefüllte Wasserschläuche gehören in jedes Gepäck. Unterwegs kann die Gruppe im Lager jagen und Wasser suchen (Wildnisleben, Fährtensuchen).",
		"[color=#ffcc73]Schlaf:[/color] Wer nicht schläft, erholt sich nicht. Schlafen geht in einer Herberge (Zimmer mieten) oder im Lager. Je besser die Unterkunft und die Ausrüstung, desto erholsamer die Nacht.",
	],
	[
		"Lager",
		"Unterwegs und in Dungeons schlägt die Gruppe ein Lager auf. Dort kann sie essen, schlafen, Wachen einteilen, Kräuter suchen, Vorräte auffüllen und Magie wirken.",
		"[color=#ffcc73]Wachen:[/color] Nachts kann etwas geschehen – ein Überfall, ein Dieb, wilde Tiere. Mit eingeteilten Wachen passiert das seltener, und die Wache weckt die anderen. Wer Wache hält, schläft weniger; wer zu viele Schichten übernimmt, schläft auf dem Posten ein.",
		"[color=#ffcc73]Kräuter:[/color] Mit Pflanzenkunde findet die Gruppe heilende und magische Kräuter. Was wächst, hängt von der Landschaft und der Jahreszeit ab.",
		"In Städten ist ein Lager auf der Straße möglich, aber Diebe sind nicht weit; Herbergen sind dort die bessere Wahl.",
	],
	[
		"Traglast",
		"Jeder Held kann höchstens so viel tragen, wie seine Körperkraft zulässt (Körperkraft × 100 Unzen). Ist diese Höchstlast erreicht, nimmt er nichts mehr auf. Im Charakterbildschirm steht unter „Last“, wie viel er gerade trägt.",
		"Schon vorher wird ein Held langsamer: Ab der Hälfte der Höchstlast hat er im Kampf weniger Bewegungspunkte, bei voller Last nur noch sehr wenige. Verteile schwere Dinge also auf die Starken in der Gruppe und lass Überflüssiges im Lagerhaus.",
		"Beute nach einem Kampf lässt sich im Inventar frei auf die Helden verteilen; was keinen Platz findet, bleibt zurück.",
	],
	[
		"Kampf",
		"Ein Kampf läuft in Runden auf einem Feld mit Kästchen. Jeder Held hat je Runde [color=#ffcc73]Bewegungspunkte[/color] (BP), meist 8, weniger mit schwerem Gepäck. Ein Feld weit gehen kostet 1 BP, ein Angriff 3, einen Gegenstand benutzen 3, die Waffe wechseln 2, ein Zauber 5. Wer sich sichert, pariert besser.",
		"[color=#ffcc73]Nahkampf:[/color] Der Angreifer würfelt einen W20 gegen seine Attacke (AT). Trifft er, darf der Verteidiger einmal je Runde mit einem W20 gegen seine Parade (PA) abwehren. Ein Treffer richtet den Schaden der Waffe an, abzüglich des Rüstungsschutzes (RS) des Getroffenen. Vor dem Angriff wählst du aggressiv (mehr AT, weniger PA), normal oder vorsichtig. Angreifen kann man nur Gegner direkt neben sich, nicht schräg.",
		"[color=#ffcc73]Rüstung:[/color] Schwere Rüstung schützt besser, behindert aber (BE) und senkt Attacke und Parade. Welche Waffen und Rüstungen eine Klasse tragen darf, steht unter „Waffen und Rüstungen“.",
		"[color=#ffcc73]Fernkampf:[/color] Bögen, Armbrüste und Wurfwaffen brauchen freie Sicht und Munition; je weiter das Ziel, desto schwerer der Treffer. Ein Gegner direkt nebenan ist zu nah für einen Schuss.",
		"Eine Zwanzig beim Angriff kann ein Patzer sein (die Waffe kann sogar brechen), ein sehr niedriger Wurf ein kritischer Treffer – je länger der Kampf dauert, desto öfter. Wer über den Rand des Kampffelds zieht, flieht. „Computerkampf“ und „Kampf berechnen“ nehmen dir die Züge ab.",
	],
	[
		"Magie",
		"Zauberkundig sind Hexen, Druiden, Magier und die drei Elfen. Jeder Zauber kostet [color=#ffcc73]Astralenergie[/color] (AE, blauer Balken), und jede Anwendung ist eine Zauberprobe; misslingt sie, ist meist trotzdem die Hälfte der AE verbraucht. Manche Zauber müssen außerdem die Magieresistenz des Ziels überwinden.",
		"AE kehrt im Schlaf zurück. Bei einer Rast kann ein Zauberkundiger [color=#ffcc73]meditieren[/color] und dabei LE in AE umwandeln; Magier können das von sich aus, alle anderen brauchen eine Thonnysblüte.",
		"[color=#ffcc73]Magier[/color] tragen einen Zauberstab, auf den sie nacheinander Stabzauber legen. Jede Stufe kostet AE und dauerhaft etwas von der höchsten AE, macht den Stab aber mächtiger.",
		"Auch Gegenstände können zaubern: Sie wirken ohne Probe und ohne AE. Mit Alchemie und den passenden Zutaten brauen Kundige selbst Tränke.",
		"Welche Zauber ein Held kennt und wie gut, steht im Charakterbildschirm unter „Zauber“.",
	],
	[
		"Abenteuerpunkte und Aufstieg",
		"Für Siege, gelöste Aufgaben und manche Entdeckungen gibt es [color=#ffcc73]Abenteuerpunkte[/color] (AP). Ein Gegner bringt seine vollen AP nur, wenn die Gruppe diese Art zum ersten Mal besiegt, danach nur noch ein Zehntel. Neue Wege und Aufgaben lohnen sich also mehr als immer gleiche Kämpfe.",
		"Ab 100 AP steigt ein Held auf Stufe 2, ab 300 auf Stufe 3, ab 600 auf Stufe 4 – jede weitere Stufe braucht 100 AP mehr als die vorige, bis Stufe 21.",
		"[color=#ffcc73]Beim Aufstieg[/color] (im Charakterbildschirm) steigt eine gute Eigenschaft um 1, eine schlechte lässt sich zu senken versuchen, und die LE wächst; Zauberkundige verteilen ihren Zuwachs selbst auf LE und AE. Dazu kommen Steigerungsversuche für Talente und Zauber: Jeder Versuch ist ein Wurf, der bei hohen Werten öfter misslingt, und je Talent ist nur eine kleine Steigerung je Stufe möglich.",
		"Wer sich nicht selbst kümmern will, lässt den Computer steigern.",
	],
	[
		"Geld und Handel",
		"Gerechnet wird in Dukaten (D), Silbertalern (S) und Hellern (H): 1 Dukat sind 10 Silbertaler, 1 Silbertaler sind 10 Heller. Die Gruppe hat eine gemeinsame Kasse.",
		"Händler verkaufen, was zu ihrem Laden passt, und kaufen Gegenstände für die Hälfte ihres Preises an; beschädigte Ware bringt fast nichts. Mit dem Talent [color=#ffcc73]Feilschen[/color] lässt sich der Preis drücken bzw. heben – ein grober Fehler verärgert den Händler aber bis zum nächsten Tag.",
		"Wer viel von einer Ware kauft, treibt ihren Preis nach oben; wer viel verkauft, nach unten.",
		"Geld bringen außer Beute auch Auftritte in Tavernen (Musizieren, Tanzen, Akrobatik) und weniger ehrliche Talente wie Falschspielen – wer dabei erwischt wird, bekommt Ärger.",
	],
	[
		"Götter und Tempel",
		"Die Zwölfgötter wachen über Aventurien. Jeder Held hat einen [color=#ffcc73]Schutzgott[/color], den er bei der Erschaffung erhält und der ihm einen kleinen Vorteil schenkt.",
		"In einem Tempel kann die Gruppe opfern und um ein Wunder bitten. Die Opfer sammeln sich beim jeweiligen Gott; je mehr geopfert wurde und je gnädiger der Gott ist, desto eher wird eine Bitte erhört. Jede Bitte verbraucht einen Teil der Opfer.",
		"Die Wunder hängen vom Gott ab: Heilung, Schutz, Sättigung, bessere Talente oder Eigenschaften auf Zeit und manches mehr. Viele Wunder gewährt ein Gott nur von Zeit zu Zeit. Ganz selten holt ein Gott sogar einen toten Helden zurück.",
	],
	[
		"Reisen",
		"Zwischen den Orten reist die Gruppe über die Landkarte: Ziel wählen, dann zieht sie die Straßen und Pfade entlang. Unterwegs ereignet sich manches – Begegnungen, Wetter, Kämpfe –, und abends wird gelagert.",
		"[color=#ffcc73]Tempo:[/color] Gute Straßen und gutes Wetter sind schneller als Pfade, Schnee und Sturm. Geschwächte Helden bremsen die Gruppe. Im Eilmarsch kommt die Gruppe schneller voran, verliert dabei aber LE.",
		"[color=#ffcc73]Ausrüstung:[/color] Schuhe nutzen sich unterwegs ab; barfuß tun die Füße bald weh. Kopfbedeckung, Umhang und ein Wintermantel schützen vor Wetter und Kälte, Wasserschläuche und Proviant vor Durst und Hunger.",
		"Auf manchen Flüssen und Seen fährt man mit dem Boot – schneller, aber nicht jeder verträgt die Fahrt.",
	],
]

var _tabs: Array[Button] = []
var _current := 0


func _ready() -> void:
	%Back.pressed.connect(back)
	var group := ButtonGroup.new()
	for i in TOPICS.size():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 16)
		button.text = TOPICS[i][0]
		button.pressed.connect(show_topic.bind(i))
		%Tabs.add_child(button)
		_tabs.append(button)


func open() -> void:
	show_topic(_current)


func back() -> void:
	closed.emit()


func topic_count() -> int:
	return TOPICS.size()


## Seite des Themas Nummer `index` (Reihenfolge der Knöpfe links)
func show_topic(index: int) -> void:
	_current = clampi(index, 0, TOPICS.size() - 1)
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == _current)
	var topic: Array = TOPICS[_current]
	%TopicTitle.text = I18n.t(topic[0])
	var paragraphs := PackedStringArray()
	for i in range(1, topic.size()):
		paragraphs.append(I18n.t(topic[i]))
	(%Text as RichTextLabel).text = "\n\n".join(paragraphs)
	(%Scroll as ScrollContainer).scroll_vertical = 0


## Angezeigter Text ohne BBCode (für die Prüfung)
func shown_text() -> String:
	return (%Text as RichTextLabel).get_parsed_text()
