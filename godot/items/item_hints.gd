class_name ItemHints
extends RefCounted
## Dezente Hinweise beim Ansehen (A85 modern, Forum D-15, Nutzerentscheidung 12.12.2026): Gegenstände, die im Spiel einen
## Zweck haben, den ihre Beschreibung nicht verrät, deuten ihn an, ohne ihn auszusprechen. Mit A85 DSA2 tragen sie nur
## ihre gewöhnliche Beschreibung. Die Zwecke stehen in `docs/regeln/GEGENSTAENDE.md` (Abschnitt „Hinweise
## beim Ansehen“).
##
## Zaubergegenstände (A87 modern, Forum D-20 und E-15): Vor dem Erkennen (gelungener Analüs, Untersuchen lassen;
## Odem Arcanum zeigt nur, dass er magisch ist) steht bei ihnen nur ein Satz über ihr Aussehen; erst danach ihre
## Wirkung (`EFFECTS`, `effect`). Die Wirkungen
## stehen in `docs/regeln/GEGENSTAENDE.md` (Abschnitt „Wirkung erkannter Zaubergegenstände“).

const HINTS := {  # TR
	24: "An einem Seil hält er, wo kein Fuß mehr Halt findet – beim Klettern und am Rand so mancher Grube.",
	26: "Mit genug Hebelkraft bewegt man damit so manche schwere Platte.",
	28: "An einem fischreichen Bach könnte er die Vorräte auffüllen.",
	34: "Wer abends noch jemanden beeindrucken will, sollte vorher hineinschauen.",
	35: "Nicht jedes Schloss hält einem geübten Finger stand – auch das einer alten Truhe nicht.",
	38: "Aus dem eigenen Horn trinkt es sich gleich viel besser – und man verträgt mehr.",
	70: "Tief im Inneren der Kugel scheinen Schatten zu ziehen, wenn man lange hineinsieht.",
	73: "Geröll und verschüttete Gänge räumt man damit deutlich schneller beiseite.",
	85: "Damit lässt sich mehr entzünden als nur Fackeln und Laternen.",
	93: "Geröll und verschüttete Gänge räumt man damit deutlich schneller beiseite.",
	94: "Am Hals getragen: MU +1.",
	97: "An einem fischreichen Bach könnte es die Vorräte auffüllen – und im Kampf hält es so manches Tier fest.",
	121: "In den Bergen, über Gruben und in tiefen Schächten ist ein gutes Seil oft Gold wert.",
	161: "Der Griff ist mit Ranken und Blättern verziert, und die Klinge riecht noch nach frischen Kräutern.",
	163: "Ein tiefblauer Stein, der das Licht eher zu schlucken als zu spiegeln scheint.",
	182: "Altes, rissiges Leder, beschlagen mit kleinen Schädeln aus Knochen. Es riecht nach Grabeserde.",
	220: "Ein schlichter grüner Ring. Er fühlt sich kühl an, als käme er eben aus dem Wasser.",
	264: "Klar wie Bergwasser. Wer lange hineinsieht, wird seltsam ruhig.",
	286: "Er fühlt sich kühl an, selbst ganz nah am Feuer. Zwerge schätzen solche Ringe sehr.",
	291: "Ein weiches, warmes Fell – wer viel draußen bei seinen Tieren sitzt, würde es sicher gern eintauschen.",
	295: "Er scheppert bei jedem Schritt. Wo es still sein sollte, ist das vielleicht keine gute Idee.",
	315: "Zum Benutzen ist es zu feucht. In großer Hitze aber könnte es noch immer gewaltig auflodern.",
	316: "Zwergische Steinmetzarbeit mit einem Siegel. Ein Wächter aus Stein würde es wohl erkennen.",
	321: "Ein kleiner, blanker Spiegel in silberner Fassung. Das eigene Bild darin wirkt merkwürdig fremd.",
	337: "Irgendwo im Sumpf vermisst sie wohl jemand.",
	342: "Für Achsen und Räder, die lange stillgestanden haben – etwa die eines alten Grubenwagens.",
	343: "Sie gehört sicher zu einem Mechanismus, der ohne sie nicht in Gang kommt.",
	344: "Stark genug, um eine schwere Last zu heben.",
	400: "Der Rapier ist ungewöhnlich scharf wie eine Rasierklinge.",
	401: "Die Axt liegt extrem gut in der Hand und ist in der Lage, Haare zu spalten.",
	404: "Feine Sternbilder sind in das Metall geritzt. Im Dunkeln scheinen sie schwach zu schimmern.",
	406: "Feine silberne Glieder, leicht wie ein Hauch. Bei jedem Schritt klingen sie leise im Takt.",
	407: "Eine durchbohrte Münze mit einem Fuchskopf, blank gerieben von vielen flinken Fingern.",
	408: "Ein grüner Kristall in einer uralten Fassung. Manchmal wird er warm, ohne dass man weiß, warum.",
	409: "Ein kleiner eiserner Hammer an einer schweren Kette. Der rote Stein in seinem Kopf glimmt wie Glut.",
	410: "Viel zu groß für jeden Finger, dafür hängt er an einer Schnur. Innen steht: Für Ugo, damit er es diesmal begreift.",
}


## Wirkung eines erkannten Zaubergegenstands (A87 modern). Waffen bekommen dazu einen allgemeinen Satz
## (`effect`); einige Gegenstände, deren Analüs eine Wirkung nennt, die das Spiel nicht kennt, fehlen bewusst
const EFFECTS := {  # TR
	70: "Wer sie bei sich trägt, hat Gefahrensinn +2.",
	161: "Wer sie bei sich trägt, hat Pflanzenkunde +3.",
	163: "Wer es bei sich trägt, hat MR +5.",
	165: "Angelegt: MR +2. Benutzt wirkt der Ring einen Arcano Psychostabilis (MR +2 für eine Stunde).",
	171: "Im Kampf benutzt: Armatrutz, RS +5 für 50 Kampfrunden.",
	172: "Gegen Skelette und Zombies richtet er 1 TP mehr an.",
	174: "Benutzt: Flim Flam Funkel, Licht für einige Stunden.",
	175: "Wer es bei sich trägt, leidet weder Hunger noch Durst.",
	182: "Angelegt: TA −4. Wer ihn bei sich trägt, dem richten Skelette und Zombies kaum Schaden an; doch jeder ihrer Treffer kann ihn zerfallen lassen.",
	184: "Er füllt sich immer wieder: Wer ihn dabei hat, dessen Gruppe hungert nicht.",
	185: "Er leert sich nie: Wer ihn dabei hat, dessen Gruppe dürstet nicht.",
	196: "Angelegt: CH −1.",
	197: "Angelegt richten Skelette und Zombies 3 TP weniger an. Doch es kostet seinen Träger jede Stunde 1 LE.",
	215: "Angelegt: TA −2.",
	217: "Angelegt: MR +2.",
	218: "Er trifft auf jede Entfernung ungewöhnlich gut.",
	220: "Wer ihn bei sich trägt, erleidet durch Fulminictus und Ignifaxius feindlicher Wesen nur halben Schaden.",
	223: "Es heilt alle Krankheiten.",
	245: "Im Kampf benutzt: Armatrutz, RS +5 für 50 Kampfrunden.",
	251: "Im Kampf benutzt: Ignifaxius auf ein Ziel.",
	264: "Wer sie bei sich trägt, ist gegen Bannbaladin, Böser Blick und Horriphobus feindlicher Wesen gefeit.",
	265: "Im Kampf benutzt: zeigt, welche Gegner noch anrücken.",
	286: "Wer ihn bei sich trägt, erleidet durch Feuergeister, Drachenfeuer sowie Fulminictus und Ignifaxius feindlicher Wesen nur halben Schaden. Auch glühende Steine können ihm nichts anhaben.",
	311: "Mit den übrigen Teilen des Lederzeugs am Körper getragen schützt es vor großer Hitze.",
	312: "Mit den übrigen Teilen des Lederzeugs am Körper getragen schützt es vor großer Hitze.",
	313: "Mit den übrigen Teilen des Lederzeugs am Körper getragen schützt es vor großer Hitze.",
	321: "Angelegt wirft es Fulminictus und Ignifaxius feindlicher Wesen auf den Zaubernden zurück.",
	322: "Die Flasche leert sich nie.",
	323: "Angelegt: HA −3.",
	324: "Angelegt: CH +2.",
	327: "Jeder Held kann ihn tragen.",
	340: "Wer es bei sich trägt, hat im Kampf 1 BP weniger.",
	400: "Sie richtet 2 TP mehr an.",
	401: "Sie richtet 1 TP mehr an, und wer sie führt, hat AT +1 und PA +1.",
	404: "Am Handgelenk getragen: KL +1.",
	406: "Am Hals getragen: GE +1.",
	407: "Am Hals getragen: FF +1.",
	408: "Am Hals getragen: IN +1.",
	409: "Am Hals getragen: KK +1.",
	410: "Am Hals getragen: KL +1.",
}
## Schmuck, der mit A116 modern nur angelegt wirkt (`Hero.WORN_JEWELLERY`): Texte statt `EFFECTS` bzw. `PROMISED_EFFECTS`
const WORN_EFFECTS := {  # TR
	162: "Angelegt: durch Ignifaxius feindlicher Wesen nur halber Schaden.",
	163: "Angelegt: MR +5.",
	173: "Angelegt: Der Träger steht im Kampf unter einem Feuerbann.",
	175: "Angelegt: weder Hunger noch Durst.",
	220: "Angelegt: durch Fulminictus und Ignifaxius feindlicher Wesen nur halber Schaden.",
	286: "Angelegt: durch Feuergeister, Drachenfeuer sowie Fulminictus und Ignifaxius feindlicher Wesen nur halber Schaden. Auch glühende Steine können dem Träger nichts anhaben.",
}
## Wirkungen, die nur der Analüs verspricht: Sie gelten mit A92 modern und stehen nur dann hier
const PROMISED_EFFECTS := {  # TR
	162: "Wer es bei sich trägt, erleidet durch Ignifaxius feindlicher Wesen nur halben Schaden.",
	173: "Wer es bei sich trägt, steht im Kampf unter einem Feuerbann.",
	216: "Gegen Spinnen richtet er 4 TP mehr an.",
	280: "Er öffnet jede verschlossene Tür.",
}
## Bruchzähler bzw. -faktor einer unzerbrechlichen Waffe
const UNBREAKABLE := -99
const POWER_BELT := 183


## Wirkung von `item`, wenn ein Analüs sie erkannt hat (leer: nicht erkannt, keine bekannte Wirkung oder A87 DSA2)
static func effect(item: Item) -> String:
	if Settings.rules.magic_effect_hidden or not item.effect_known:
		return ""
	var worn := Hero.needs_wearing(item.item_index)
	var lines: Array[String] = []
	var weapon := item as Weapon
	if weapon != null and weapon.magic:
		lines.append(I18n.t("Eine magische Waffe: Sie trifft auch Wesen, denen gewöhnliche Waffen nichts anhaben."))
		if weapon.break_factor == UNBREAKABLE or weapon.break_counter == UNBREAKABLE:
			lines.append(I18n.t("Sie ist unzerbrechlich."))
	if EFFECTS.has(item.item_index):
		lines.append(I18n.t((WORN_EFFECTS if worn else EFFECTS)[item.item_index]))
	if PROMISED_EFFECTS.has(item.item_index) and not Settings.rules.analysis_items_without_effect:
		lines.append(I18n.t((WORN_EFFECTS if worn else PROMISED_EFFECTS)[item.item_index]))
	if item.item_index == POWER_BELT and Settings.rules.power_belt_permanent:
		lines.append(I18n.t("Angelegt: KK +5."))
	return " ".join(lines)


## Hinweis zu `item_index` (leer: keiner oder A85 DSA2)
static func hint(item_index: int) -> String:
	if Settings.rules.item_purpose_hidden or not HINTS.has(item_index):
		return ""
	return I18n.t(HINTS[item_index])
