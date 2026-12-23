class_name OwnItemTexts
extends RefCounted
## Texte der eigenen Gegenstände (`res://items/own/`, Nummern ab `Item.OWN_FIRST`) für die Sprachdateien: Die
## Ressourcen tragen die deutschen Texte, `Item._localized` übersetzt sie. Neue eigene Gegenstände hier eintragen.

## 400, 401: Zauberwaffen aus den Glücksspielen (A97, T-13)
const TEXT_RAPIER := "Magischer Rapier"
const TEXT_RAPIER_PLURAL := "Magische Rapiere"
const TEXT_AXE := "Magische Streitaxt"
const TEXT_AXE_PLURAL := "Magische Streitäxte"
## 402: Notizbuch eines Beschwörers in Truhe 7 der Sümpfe (G20.3, Forum C-12)
const TEXT_NOTEBOOK := "Notizbuch"
const TEXT_NOTEBOOK_PLURAL := "Notizbücher"
const TEXT_NOTEBOOK_PAGES: Array[String] = [  # TR
	"Ein abgegriffenes Notizbuch, offenbar die Aufzeichnungen eines Beschwörers. Die Schrift ist zittrig, als habe der Schreiber in großer Hast geschrieben:",
	"{gelb}„Der Meister im Turm hat ein Wesen aus lebendem Feuer an sich gebunden. Es lauscht jedem Wort, das man ihm entgegenruft – und es antwortet mit Flammen auf alles, was nach Gewalt, Herrschaft oder Gier klingt. Wer ihm von Macht spricht, von Gold, von Waffen oder vom Tod, den verzehrt es.“{/rot}",
	"{gelb}„Ich glaube, ich habe verstanden, wie man es besänftigt. Nenne ihm das Element, das Sumu einst allen Geschöpfen schenkte und das Tsa in jedem Frühling erneuert. Und dann sprich, wie man zu den Zwölfen fleht, wenn man ihnen ausgeliefert ist – um ihr Erbarmen, um ihre Gnade, um ihren Schutz.“{/rot}",
	"{gelb}„Zwei solche Worte, aufrichtig gesprochen und kein hartes dazwischen, und das Feuer weicht. Mir selbst fehlt der Mut, es zu versuchen …“{/rot} Hier brechen die Aufzeichnungen ab.",
]
## 404: Armreif des Sterndeuters, im Turm des Sterndeuters auf der Reise (A97, Nutzerentscheidung 18.12.2026): KL +1
const TEXT_BRACELET := "Armreif des Sterndeuters"
const TEXT_BRACELET_PLURAL := "Armreifen des Sterndeuters"
## 405: Rezept für das CH-Elixier (228), von Susann Heder auf der Reise (A97, T-42); im Original gibt es nur den Trank
const TEXT_CHARM_RECIPE := "Rezept für CH Elixier"
const TEXT_CHARM_RECIPE_PLURAL := "Rezept für CH Elixier"
## 406–410: magischer Schmuck am Hals, je eine Eigenschaft +1 (`Hero.ATTRIBUTE_JEWELLERY`, A97, Nutzerentscheidung 22.12.2026)
const TEXT_DANCE_CHAIN := "Reigenkette"
const TEXT_DANCE_CHAIN_PLURAL := "Reigenketten"
const TEXT_LUCKY_PENNY := "Phexens Glückspfennig"
const TEXT_LUCKY_PENNY_PLURAL := "Phexens Glückspfennige"
const TEXT_DEEP_SHARD := "Splitter der Tiefe"
const TEXT_HAMMER_CHAIN := "Hammerkette"
const TEXT_HAMMER_CHAIN_PLURAL := "Hammerketten"
## 410: Schulring der Magistra Selwine Tannhaus, an der Schnur am Hals KL +1 (A97, OA-2, Nutzerentscheidung 22.12.2026)
const TEXT_SCHOOL_RING := "Schulring"
const TEXT_SCHOOL_RING_PLURAL := "Schulringe"
## 411: Brief des Boten Jost an seine Schwester in Tiefhusen (A97, NE-1, Nutzerentscheidung 22.12.2026)
const TEXT_LETTER := "Brief an Alma"
const TEXT_LETTER_PLURAL := "Briefe an Alma"
const TEXT_LETTER_PAGES: Array[String] = [  # TR
	"Ein mehrfach gefalteter Bogen, an den Rändern etwas fettig. Die Schrift ist groß und rund und läuft am Ende jeder Zeile bergab:",
	"{gelb}„Liebe Alma, ich bin bald zu Hause. Der Weg ist lang, aber die Blumen sind schön, ich bringe Dir welche mit. Nein, ich habe sie nicht gepflückt, ich habe sie gekauft, wie immer.“{/rot}",
	"{gelb}„In Lowangen haben sie jetzt eine Wurst mit Pfeffer. Du würdest sie nicht mögen. Ich habe drei. Ich kaue, Alma, ich kaue! Back den Kuchen mit den Pflaumen. Dein Jost“{/rot}",
]
## 403: Plan der Ordensburg, dem Boten der Grauen Stäbe in Lowangen gestohlen (A97, T-15)
const TEXT_PLAN := "Plan der Ordensburg"
const TEXT_PLAN_PLURAL := "Pläne der Ordensburg"
const TEXT_PLAN_PAGES: Array[String] = [  # TR
	"Ein mehrfach gefalteter Bogen festes Papier mit dem Siegel der Grauen Stäbe. Mit feiner Feder ist darauf der Grundriss der Ordensburg gezeichnet: Haupttor, Innenhof, Bibliothek, die Türme und die Kellergewölbe, sauber beschriftet.",
	"An der Rückseite der Burg, zwischen dem Nordturm und der alten Stallung, ist eine kleine Pforte in die Mauer gezeichnet und mit roter Tinte umkringelt: {gelb}„Poterne – nur für Boten.“{/rot} Ein Gang führt von dort durch die Keller bis zu einer Tür, neben der steht: {gelb}„Studierzimmer M. Eolan“{/rot}.",
	"Am Rand hat jemand in großer Eile etwas hinzugefügt: {gelb}„Wer den Hof kehren will, frage nach Meister Eolan.“{/rot}",
]
