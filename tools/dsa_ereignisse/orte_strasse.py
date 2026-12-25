"""Städteübergreifende Ereignisse (W1–W5) und Straßenereignisse (S1–S22, SF1–SF4)
aus ORTE_UND_EREIGNISSE.md §3/§4.

stadt_gemein.devt (feste Ereignisse, Godot ruft sie auf):
  W1 beim Feldwechsel auf ein Wasserfeld, W2 beim Blick auf ein Marktzelt,
  W3 beim Blick auf eine nicht belegte Hausfront, W4 in der ersten
  Herbergsnacht um Mitternacht, W5 bei jedem 8. Feldwechsel (Zähler `town_step_counter`).
stadt_strasse.devt (3D-Zufallsereignisse): der Verteiler löst bei 2 % je
Feldwechsel aus (nicht auf Wasser) und springt zu S1–S22 bzw. in Finsterkoppen
zu SF1–SF4; die Einzelereignisse haben Chance 0 und prüfen Stadt und
Uhrzeit selbst – scheitert die Bedingung, passiert nichts.
"""

from bau import Datei, C, ORTE
import gemeinsam as G

DOKU = "docs/regeln/ORTE_UND_EREIGNISSE.md §3/§4"
TAG = ("07:00", "19:00")          # Tag: 7:00 < Uhrzeit ≤ 19:00
WIRSELKRAUT = 61
BIS_MITTERNACHT = "1440 - now_minutes % 1440"
STAEDTE5 = ("KVIRASIM", "GASHOK", "LOWANGEN", "TIEFHUS", "TJOLMAR")
STAEDTE4 = ("KVIRASIM", "LOWANGEN", "TIEFHUS", "TJOLMAR")

# A97 (T-06, Nutzerentscheidung 15.12.2026): die Amulettverkäuferin (S20) durchschauen
AMULETT_ODEM = {
    "kiesel": "{held} blinzelt, und die Welt wird grau, bis auf die Dinge, in denen Kraft wohnt. Das Amulett bleibt grau. {held} sieht genauer hin. Es "
              "ist ein Kiesel. Ein hübscher, aber ein Kiesel.\n„Nun?“, fragt die Alte. „Es schützt vor allem!“ Vor allem vor Zauberei, denkt "
              "{held}: Hier ist weit und breit keine.",
    "blau": "{held} blinzelt, und die Welt wird grau. Nur in der runzligen Hand der Alten glüht es, blau wie ein Bergsee in der Mittagssonne. „Und wo, "
            "sagt Ihr, habt Ihr das her?“, fragt {held} so beiläufig wie möglich.\n„Gefunden“, sagt die Alte. „Die anderen sind Kiesel. Der da war so "
            "aufdringlich.“",
    "misslungen": "{held} blinzelt, und die Welt wird grau. Alles. Auch die Alte, auch das Amulett, auch der Himmel. Nach einer Weile kommen die Farben "
                  "zurück, aber klüger ist davon niemand.",
}
AMULETT_DURCHSCHAUT = ("{held} beobachtet die Frau genauer: Während sie von Unheil und finsteren Mächten raunt, huscht ihr Blick "
                       "immer wieder zu Euren Geldbeuteln. Sie glaubt selbst kein Wort von dem, was sie sagt – das Amulett ist "
                       "wertlos.")
# A97 (T-08, Nutzerentscheidung 15.12.2026): Hehler in Lowangen und Gashok; {held} = wer die Gassenwissen-Probe schafft
HEHLER_HEUTE = "strasse_fence_today"
HEHLER = {
    "goods": "In einer Seitengasse raunt ein hagerer Kerl mit unstetem Blick {held} an: „Ihr seht aus, als hättet Ihr was zu "
             "verkaufen. Orkzeug? Schmuck? Ich frag nicht, woher – und ich zahl besser als jeder Krämer.“ Wollt Ihr",
    "weapons": "{held} kennt die Zeichen an den Türen: Hinter einem Bretterverschlag wartet ein vierschrötiger Mann neben "
               "einer verhängten Kiste. „Waffen sind knapp, seit die Orks vor den Toren liegen. Ich nehm alles, was schneidet "
               "oder sticht, und zahl mehr als jeder Krämer.“ Wollt Ihr",
    "food": "{held} folgt einem Gerücht in einen Hinterhof. Dort hockt eine dürre Frau auf einem Sack und flüstert: "
            "„Proviant, ehrlich und sättigend. Zwei Dukaten das Paket. Und wenn Ihr selbst Essbares übrig habt: einen Dukaten "
            "das Stück.“ Wollt Ihr",
}
# A97 (T-09, Nutzerentscheidung 15.12.2026): Ratschläge der Bettler (S7) je Stadt – (Text, Tagebuch); {held} = wer die
# Gassenwissen-Probe schafft
# A97 (HB-1, Nutzerentscheidung 22.12.2026): Die Bettlerin ist eine Hexe. Je Stadt einmal; der Laden mit dem schlechten Tag:
# Feilschen dort bis Mitternacht um 3 leichter (Zeitgeber HEXE_LADEN_ZEIT, Ladennummer HEXE_LADEN; TradeDSA2.haggle)
HEXE_LADEN = "strasse_witch_bargain_shop"
HEXE_LADEN_ZEIT = "strasse_witch_bargain"
HEXE_BETTLERIN = {
    "auftakt": "Die Bettlerin am Straßenrand streckt die Hand aus, und {held} greift schon nach dem Geldbeutel, da kribbelt es hinter {seiner} "
               "Stirn. Ganz von selbst tastet der Hexenblick nach der alten Frau, und ihre Augen leuchten rötlich auf.\n„Ach“, sagt die "
               "Bettlerin und zieht die Hand wieder ein. „Eine Schwester. Dann lassen wir das.“ Sie rückt auf ihrer Decke zur Seite, als "
               "biete sie einen Sessel an.",
    "gespraech": "„Ihr bettelt?“, fragt {held} leise.\n„Ich sitze“, sagt die Alte würdevoll. „Den Rest denken sich die Leute. Du glaubst nicht, was "
                 "sie alles erzählen, wenn sie meinen, es höre nur eine Bettlerin zu.“ Sie zählt ihre Einnahmen, nickt zufrieden und drückt {held} "
                 "ein Wirselkraut in die Hand. „Gegen die Welt“, sagt sie. {laden}",
}
HEXE_LAEDEN = {     # Stadt: (Ladennummer, was die Hexe über den Laden erzählt)
    "KVIRASIM": (1, "„Und wenn du einkaufen willst, geh heute zu Jadwina Grünsten. Ihr ist in der Nacht eine Ziege durchs Lager gelaufen. Sie hat "
                    "aufgehört zu weinen, aber gerechnet hat sie heute noch nicht wieder.“"),
    "LOWANGEN": (11, "„Und wenn du einkaufen willst, geh heute zu Ugo Plotz. Er hat seiner Frau zum Traviabund ein Sieb geschenkt. Der Mann verkauft "
                     "dir heute alles, solange du nett zu ihm bist.“"),
    "TIEFHUS": (17, "„Und wenn du einkaufen willst, geh heute zu Meldavia Gosht. Sie hat bis zum Morgen gewürfelt, und nicht gut. Vor Mitternacht "
                    "merkt die nicht, was sie dir verspricht.“"),
    "TJOLMAR": (22, "„Und wenn du einkaufen willst, geh heute zu Halina Druffin. Ihre Schwiegermutter ist zu Besuch und lobt jeden Kunden zur Tür "
                    "hinaus. Wer lange genug feilscht, tut Halina einen Gefallen.“"),
}


def hexe_am_strassenrand(e, weiter):
    """A97 (HB-1): vor der Bettlerin – eine Hexe mit Hexenblick (1 AE, von selbst) erkennt sie, einmal je Stadt. Liefert
    den Eingang; sonst geht es mit weiter."""
    ein = G.mehr_inhalt(e)
    ein.false >> weiter
    h = e.held("best", nach=("spell", G.HEXENBLICK), typen=[G.HEXE])
    ein.true >> h
    h.none >> weiter
    kann = e.wenn(C.engine("spell_known", G.HEXENBLICK, 1, h.id))
    h >> kann
    kann.false >> weiter
    vorher = kann.true
    for stadt, (laden, rat) in HEXE_LAEDEN.items():
        merker = f"strasse_beggar_witch_{stadt.lower()}"
        w = e.wenn(C.welt("location", stadt), C.flag(merker, False))
        vorher >> w
        e.kette(w.true >> e.setze(merker), e.ae("-1", ziel="ref", ref=h),
                e.text(eigen=HEXE_BETTLERIN["auftakt"].format(held=h.held, seiner=G._p(h, "seiner")), bild=("F_STREET.NVF", 4)),
                e.text(eigen=HEXE_BETTLERIN["gespraech"].format(held=h.held, laden=rat), bild=("F_STREET.NVF", 4)),
                e.item(WIRSELKRAUT, 1), e.zaehler(HEXE_LADEN, laden, op="set"), e.zeitgeber(HEXE_LADEN_ZEIT, BIS_MITTERNACHT),
                e.ap(10, ziel="ref", ref=h))
        vorher = w.false
    vorher >> weiter
    return ein


BETTLER_TIPPS = {
    "KVIRASIM": ("Der Bettler zieht {held} am Ärmel und flüstert: „Kauft Euren Proviant hier, Herrschaften. Im Sumpf wächst "
                 "nichts, was man essen will, und in Lowangen hungern sie schon, seit die Orks vor den Mauern liegen.“",
                 "Ein Bettler in Kvirasim riet uns, hier Proviant zu kaufen: Im Sumpf findet man nichts, und im belagerten "
                 "Lowangen wird das Essen knapp."),
    "LOWANGEN": ("Der Bettler sieht sich um, dann raunt er {held} zu: „Wer aus der Stadt will, ohne dass die Orks es merken, "
                 "fragt nach der schwarzen Jandora. Aber sie nimmt nicht wenig für ihre Dienste.“",
                 "Ein Bettler in Lowangen verriet uns: Wer unbemerkt aus der belagerten Stadt will, soll nach der schwarzen "
                 "Jandora fragen. Billig ist sie nicht."),
    "TIEFHUS": ("Der Bettler grinst zahnlos und flüstert {held} ins Ohr: „Der Phex-Tempel ist zu, aber die Phexdiener sind "
                "nicht fort. Fragt im Morgengrauen am Fluss nach einem gewissen Hensger.“",
                "Ein Bettler in Tiefhusen meinte, die Phexdiener der Stadt seien nicht fort, obwohl ihr Tempel geschlossen ist. "
                "Im Morgengrauen solle man am Fluss nach einem gewissen Hensger fragen."),
    "TJOLMAR": ("Der Bettler deutet mit dem Kinn nach Westen und murmelt {held} zu: „Das Haus des Zwerges Ingramosch dort drüben "
                "ist mit Zauberei verschlossen. Kein Brecheisen und kein Foramen bringt diese Tür auf.“",
                "Ein Bettler in Tjolmar warnte uns: Die Tür des Zwerges Ingramosch im Westen der Stadt ist mit starker Zauberei "
                "verschlossen. Gewöhnliche Mittel öffnen sie nicht."),
}
# A97 (T-12, Nutzerentscheidung 18.12.2026): die Predigerin des Bannstrahl-Ordens (S22); {opfer} = wem sie predigt,
# {held} = wer ihr widerspricht
PREDIGERIN_AMULETT = "strasse_preacher_amulet_given"
PREDIGERIN = {
    "s120": "Da erwacht die Frau aus ihrer Starre. Ihre Augen glänzen, während sie Praios preist, den Fürsten der Götter, und den Orden "
            "vom Bannstrahl. Sein Gesetz stehe über allem, wer es nicht ganz und gar befolge, sei verloren. Zauberei, Elfenvolk "
            "und Aberglaube seien Flecken auf Dere, die das Licht ausbrennen müsse. Auch {opfer} steht völlig erschlagen da!\n"
            "Wollt Ihr",
    "s123": "Schwärmerisch malt die Frau ein Leben in strenger Ordnung aus, unter dem Schutz des Ordens, und in "
            "dunkelstem Schwarz die Strafe für alle, die sich dem Licht verweigern. {opfer} steht mit offenem Mund da und hängt an ihren Lippen.\nWollt Ihr",
    "antwort": "oder ihr mit Praios' eigenem Gesetz widersprechen?",
    "wer": "Wer von Euch soll ihr widersprechen?",
    "rede": [
        "{held} tritt vor. „Ihr sprecht vom Gesetz des Herrn Praios, gute Frau. Doch er ist der Himmlische Richter, und Richten "
        "heißt: Anklage, Beweis und Urteil – nicht Angst und Fackeln.“\n„Das Licht braucht keinen Beweis!“, ruft die Frau. "
        "„Wer zögert, hat schon gewählt!“",
        "„Dann wart Ihr wohl auch dabei, als man in Gashok einem Müller ohne Urteil die Mühle anzündete?“, fragt {held}. "
        "„Praios verlangt Wahrheit und Demut. Wer sich selbst zum Richter macht, maßt sich an, was allein ihm und seinen "
        "Geweihten zusteht.“",
    ],
    "gelungen": "Ein Murmeln geht durch die Menge. {opfer} blinzelt, als erwache {opfer} aus einem Traum. „Was habe ich mir nur "
                "gedacht?“ Die Frau rollt ihr Pergament zusammen, faucht „Der Bannstrahl vergisst nicht!“ und verschwindet in "
                "der nächsten Gasse.",
    "amulett": "Da tritt ein alter Mann in verblichenem Gelb und Weiß auf {held} zu, ein Tempeldiener des Praios. „Der Bannstrahl "
               "predigt Feuer, wo der Herr Gericht verlangt. Ihr aber habt sein Gesetz verteidigt.“ Er nimmt sein Amulett ab und "
               "legt es {held} in die Hand. „Tragt es. Der Herr des Lichts sieht, wer ihm wahrhaft dient.“",
    "wieder": "Am Rand der Menge steht der alte Tempeldiener des Praios und nickt {held} anerkennend zu.",
    "misslungen": "„Hört Ihr? So redet, wer die Flamme fürchtet!“, ruft die Frau, und die Leute lachen {held} aus.",
}
# A97 (Nutzerentscheidung 18.12.2026): der Nahrungshändler in Lowangen mit den Trugbild-Körben; {held} = wer es merkt bzw.
# zaubert
# A97 (G-3, Nutzerentscheidung 18.12.2026): der Kartenhändler in Lowangen; {held} = wer die Fälschung erkennt
KARTE_HEUTE = "lowangen_map_seller_today"
KARTE_GEKAUFT = "lowangen_map_bought"
# die echten Wege der Karte: Svelltaue und Umland von Lowangen
KARTE_ABSCHNITTE = (11, 12, 13, 14, 15, 16, 17, 96, 102, 103, 107, 108)
KARTE = {
    "auftritt": "Ein hagerer Mann mit Tintenflecken an den Fingern hat am Straßenrand einen Klapptisch aufgebaut. Darauf liegen "
                "zusammengerollte Pergamente, ein Tintenfass und ein Messingzirkel. „Karten!“, ruft er. „Die beste Karte des "
                "Svellttals, gezeichnet nach den Berichten der kühnsten Reisenden! Jeder Weg, jede Furt, jedes Dorf – für nur "
                "zwanzig Dukaten!“ Er entrollt ein Blatt: sauber gezeichnete Flüsse, Wälder und Hügel, die Wege mit roter Tinte "
                "eingetragen.",
    "erkannt": "{held} beugt sich über die Karte und runzelt die Stirn. Der Svellt macht hier einen Bogen, den er nie gemacht "
               "hat, ein Pass führt mitten durch einen Gipfel, und von einem Dorf namens Hirschfurt hat {held} noch nie gehört. "
               "Gut die Hälfte der Wege ist schlicht erfunden. „Schöne Karte“, sagt {er} trocken. „Schade nur, dass die Hälfte "
               "davon in Eurem Kopf liegt und nicht im Svellttal.“ Der Händler wird blass und senkt die Stimme. „Fünf Dukaten. "
               "Und kein Wort zur Stadtwache, ja?“",
    "gekauft": "Ihr bezahlt den Händler und rollt die Karte zufrieden zusammen. Erst später fällt Euch auf, dass manche Wege "
               "seltsam verlaufen – doch einige stimmen tatsächlich, und die tragt Ihr in Eure eigene Karte ein.",
    "gekauft_billig": "Ihr legt fünf Dukaten auf den Tisch. Gemeinsam mit {held} streicht Ihr die erfundenen Wege durch; was "
                      "übrig bleibt, stimmt mit dem überein, was Ihr selbst gesehen oder gehört habt. Diese Wege tragt Ihr in "
                      "Eure eigene Karte ein.",
    "kein_geld": "Ihr kramt in Euren Taschen, doch so viel Geld habt Ihr nicht. Der Händler zuckt die Schultern und wendet sich "
                 "dem nächsten Vorübergehenden zu.",
}
HAENDLER_HEUTE = "lowangen_food_illusionist_today"
HAENDLER_GEFASST = "lowangen_food_illusionist_arrested"
HAENDLER_AP = 30
HAENDLER = {
    "auftritt": "An einer Straßenecke hat ein feister Händler einen Karren aufgestellt, um den sich die Leute drängen. Darauf "
                "stapeln sich Weidenkörbe, randvoll mit frischem Brot, Krügen voll Bier, Laiben von Hartkäse und dicken Ringen "
                "Hausmacherwurst. „Greift zu, Leute, greift zu!“, ruft er. „Ein Korb für nur einen Dukaten – so billig gibt es in "
                "ganz Lowangen nichts mehr, solange die Orks vor den Toren stehen!“",
    "wie_viele": "Wie viele Körbe wollt Ihr kaufen (je 1 Dukat)?",
    "kein_geld": "„Kein Dukaten, kein Korb“, brummt der Händler und wendet sich dem nächsten Kunden zu.",
    "gekauft": "Der Händler streicht die Münzen ein, drückt Euch die Körbe in die Arme und ruft schon nach dem nächsten Kunden.",
    "bemerkt": "{held} betrachtet die Körbe genauer und runzelt die Stirn. Das Brot duftet nicht, der Käse wirft keinen "
               "Schatten, und über dem Karren liegt ein kaum spürbares Kribbeln. Mit diesen Körben stimmt etwas nicht – hier ist "
               "Magie im Spiel. Wollt Ihr",
    "antwort_zauber": "die Illusion mit Illusionen zerstören bannen?",
    "zur_rede": "„Was verkauft Ihr da eigentlich?“, fragt {held} laut und tritt an den Karren. Der Händler erbleicht, lässt "
                "Karren und Körbe stehen und rennt davon. Ehe Ihr Euch durch die Menge gedrängt habt, ist er in den Gassen "
                "verschwunden. Als Ihr Euch umdreht, sind auch die Körbe fort.",
    "entlarvt": "{held} spricht die Formel. Die Luft über dem Karren flimmert, und mit einem leisen Seufzen fallen Brot, Bier, "
                "Käse und Wurst in sich zusammen. Zurück bleiben leere, staubige Weidenkörbe. Für einen Augenblick ist es "
                "totenstill.",
    "festgenommen": "Dann bricht ein Sturm der Entrüstung los. „Betrüger!“ – „Er hat uns die letzten Münzen abgeknöpft!“ Die "
                    "Kunden umringen den Händler, der vergeblich nach einem Ausweg sucht. Schon drängen sich mehrere Stadtbüttel "
                    "durch die Menge, packen ihn an den Armen und führen ihn ab. Einige Leute klopfen Euch dankbar auf die "
                    "Schultern.",
    "zauber_misslungen": "{held} spricht die Formel, doch die Körbe sehen so prall aus wie zuvor. Der Händler wirft Euch einen "
                         "misstrauischen Blick zu, packt eilig seinen Karren und verschwindet in der Menge.",
    "tagebuch": "In Lowangen haben wir einen Händler entlarvt, der den hungernden Leuten Körbe voller Trugbilder verkaufte. Die "
                "Stadtbüttel haben ihn abgeführt.",
    "trug": "Nach einigen Minuten wollt Ihr Euch an Euren Vorräten stärken. Doch als Ihr in die Körbe greift, fasst Ihr "
            "ins Leere: Brot, Bier, Käse und Wurst flimmern, werden durchscheinend und verfliegen wie Rauch. Zurück bleibt nichts, "
            "nicht einmal die Körbe. Ihr seid auf eine Illusion hereingefallen – und der Händler ist längst über alle Berge.",
    "trug_tagebuch": "In Lowangen hat uns ein Händler Körbe mit Essen verkauft, die sich als Trugbild entpuppten. Das Geld ist fort.",
}
# A97 (T-13, Nutzerentscheidung 18.12.2026): Kartenspiel mit dem Zwerg Gorbosch in Finsterkoppen. Er setzt seine magische
# Streitaxt (eigener Gegenstand 401) oder 100 D, die Gruppe 100 D. Die erste Runde gewinnt er – er spielt meisterhaft,
# betrügt aber nicht. Menschenkenntnis (ein Held genügt, 10 AP) erkennt, dass man ihn ehrlich nicht schlägt; dann
# Falschspielen +5 eines gewählten Helden: gelungen merkt er nichts (Axt bzw. 100 D, 10 AP), sonst fliegt es auf. Ohne
# Menschenkenntnis verliert die Gruppe die 100 D. Einmal im Spiel.
KARTEN_GESPIELT = "finster_card_game_played"
KARTEN_EINSATZ = 10000          # 100 D in Heller
KARTEN_AXT = 401
KARTEN_AP = 10
KARTEN = {
    "auftritt": "Kaum ist der Zwerg um die Ecke getorkelt, ruft Euch jemand von einer Bank vor einer Schenke an. Ein "
                "stämmiger Zwerg mit eisgrauem, zu zwei Zöpfen geflochtenem Bart winkt Euch heran; vor ihm liegen ein Stapel "
                "speckiger Karten und eine prächtige Streitaxt, deren Klinge mit feinen Runen bedeckt ist. „Gorbosch, Sohn des "
                "Gorbalosch“, stellt er sich vor und hebt seinen Krug. „Olbar ist hinüber, und mir fehlt ein Gegner für eine "
                "Runde Boltan. Ihr seht aus, als hättet Ihr Mut und ein paar Münzen. Ich spiele um hundert Dukaten – oder, wenn "
                "Euch der Sinn danach steht, um meine Axt. Hat mein Großvater geschmiedet.“ Wollt Ihr",
    "axt": "um seine Streitaxt spielen (Euer Einsatz: 100 Dukaten)?",
    "geld": "um 100 Dukaten spielen?",
    "nein": "lieber weitergehen?",
    "runde1": "Gorbosch mischt die Karten mit seinen schwieligen Händen erstaunlich geschickt und teilt aus. Die erste Runde "
              "ist schnell vorbei: Er legt Karte um Karte, ohne lange zu überlegen, sticht Eure Trümpfe mit spielerischer "
              "Leichtigkeit und streicht den Stich mit einem zufriedenen Brummen ein. „Eins zu null für Angroschs Kinder“, "
              "grinst er in seinen Bart und nimmt einen tiefen Zug aus dem Krug. „Nächste Runde?“",
    "mk": "{held} beobachtet Gorbosch genau. Er betrügt nicht, ganz gewiss nicht – seine Hände liegen ruhig auf dem Tisch, "
          "jede Karte fällt offen. Aber er spielt so, als könne er durch die Rückseiten hindurchsehen: Er merkt sich jede "
          "gefallene Karte, rechnet blitzschnell, und hinter dem trunkenen Lachen verbirgt sich ein messerscharfer Verstand. "
          "Ehrlich ist dieser Zwerg nicht zu schlagen, das ist {held} nun klar.",
    "wer": "Wenn Ihr hier etwas gewinnen wollt, müsst Ihr dem Glück ein wenig nachhelfen. Wer von Euch soll es versuchen?",
    "gelungen_axt": "In der zweiten Runde lässt {held} beim Austeilen eine Karte im Ärmel verschwinden und spielt sie im "
                    "rechten Augenblick aus. Gorbosch runzelt die Stirn, kratzt sich am Bart, sieht aber nichts. In der dritten "
                    "Runde geht es genauso, und am Ende starrt der Zwerg ungläubig auf den Tisch. „Bei Angroschs Esse“, brummt "
                    "er schließlich und schiebt Euch die Axt hin. „Das ist mir seit dem Krieg nicht mehr passiert. Gut gespielt, "
                    "Menschling – wirklich gut gespielt.“ Er klopft {held} anerkennend auf die Schulter und bestellt sich, "
                    "nachdenklich in seinen Bart murmelnd, einen neuen Krug.",
    "gelungen_geld": "In der zweiten Runde lässt {held} beim Austeilen eine Karte im Ärmel verschwinden und spielt sie im "
                     "rechten Augenblick aus. Gorbosch runzelt die Stirn, kratzt sich am Bart, sieht aber nichts. In der dritten "
                     "Runde geht es genauso, und am Ende starrt der Zwerg ungläubig auf den Tisch. „Bei Angroschs Esse“, brummt "
                     "er schließlich und zählt Euch hundert Dukaten hin. „Das ist mir seit dem Krieg nicht mehr passiert. Gut "
                     "gespielt, Menschling – wirklich gut gespielt.“ Er klopft {held} anerkennend auf die Schulter und bestellt "
                     "sich, nachdenklich in seinen Bart murmelnd, einen neuen Krug.",
    "misslungen": "In der zweiten Runde versucht {held}, eine Karte im Ärmel verschwinden zu lassen – doch Gorbosch ist "
                  "schneller. Seine Pranke schließt sich wie ein Schraubstock um {held}s Handgelenk, und die Karte flattert auf "
                  "den Tisch. „So, so“, sagt er gefährlich leise, und von den umliegenden Tischen drehen sich die ersten Zwerge "
                  "um. „Betrug an einem Sohn Angroschs. Das kostet Euch Euren Einsatz – und sei froh, dass es nur der ist.“ "
                  "Unter den finsteren Blicken der Zwerge zählt Ihr ihm die hundert Dukaten hin und macht, dass Ihr "
                  "davonkommt.",
    "verloren": "Auch die zweite und die dritte Runde gehen an Gorbosch, und das so mühelos, dass es beinahe schon kränkt. "
                "„Nehmt's nicht schwer“, lacht er und streicht die hundert Dukaten ein. „Ich spiele Boltan, seit Euer "
                "Großvater in den Windeln lag. Kommt wieder, wenn Ihr mehr Übung habt!“",
    "tagebuch": "In Finsterkoppen haben wir mit dem Zwerg Gorbosch Karten gespielt. Ehrlich war er nicht zu schlagen – "
                "ehrlich haben wir es aber auch nicht versucht.",
}
# A97 (T-14, Nutzerentscheidung 18.12.2026): Den Spieß umdrehen – dem Taschendieb von Tiefhusen den eigenen Beutel stehlen
TASCHENDIEB_AP = 10
GLUECKSPFENNIG = 407        # FF +1 am Hals, nur beim ersten Mal (Nutzerentscheidung 22.12.2026)
TASCHENDIEB = {
    "pfennig": "Ganz unten im Beutel liegt noch etwas: eine durchbohrte Münze an einer dünnen goldenen Kette. Auf der einen "
               "Seite ist ein Fuchskopf geprägt, die andere ist blank gerieben, als hätten schon viele flinke Finger sie um "
               "Glück gebeten. Heute hat sie wohl den Besitzer gewechselt.",
    "wieder": "Eine Stunde später, auf dem Platz vor dem Rathaus, seht Ihr ihn wieder: denselben schmächtigen Kerl mit der "
              "speckigen Kappe und den flinken Augen. Er lehnt an einem Brunnen, tut, als bewundere er die Tauben, und "
              "schielt dabei nach den Gürteln der Vorübergehenden. An seinem eigenen Gürtel baumelt ein prall gefüllter "
              "Lederbeutel – offenbar war der Tag für ihn bisher erfolgreicher als die Begegnung mit Euch. Ob man dem "
              "Burschen nicht eine Lektion in seinem eigenen Handwerk erteilen sollte? Wollt Ihr",
    "ja": "den Spieß umdrehen und ihm seinen Beutel abnehmen?",
    "nein": "ihn seinem Schicksal überlassen?",
    "wer": "Wer von Euch soll sich an den Dieb heranmachen?",
    "gelungen": "{held} schlendert gemächlich über den Platz, bleibt neben dem Brunnen stehen und fragt den Burschen höflich "
                "nach dem Weg zum Hafen. Während er mit einer ausladenden Geste in die falsche Richtung zeigt, gleitet "
                "{held}s Hand an seinem Gürtel entlang – ein kurzer Ruck am Riemen, und schon wandert der Beutel unter den "
                "eigenen Umhang. „Habt Dank, guter Mann!“ Der Dieb nickt gönnerhaft, und {held} verschwindet in der Menge. "
                "Erst ein ganzes Stück weiter, in einer stillen Gasse, öffnet Ihr den Beutel: Dukaten und Silberstücke, "
                "sicher von mehr als einem ahnungslosen Bürger, und darunter ein feines Bündel Dietriche. Aus der Ferne hört "
                "Ihr einen wütenden Aufschrei – er hat es wohl gerade bemerkt.",
    "misslungen": "{held} schlendert über den Platz und tastet sich an den Dieb heran – doch der Bursche hat Augen im "
                  "Hinterkopf. Als sich {held}s Finger um den Riemen schließen, fährt er herum und packt das Handgelenk. Für "
                  "einen Herzschlag starrt er {held} an, dann breitet sich ein boshaftes Grinsen auf seinem Gesicht aus. "
                  "„Haltet den Dieb!“, kreischt er aus Leibeskräften. „Wache! Wache! Diese Fremden bestehlen ehrbare "
                  "Bürger!“ Köpfe drehen sich, Marktfrauen zeigen mit dem Finger auf Euch, und vom Rathaus her hört Ihr "
                  "bereits genagelte Stiefel auf dem Pflaster.",
    "flucht": "Euch bleibt nur die Flucht. Ihr rennt durch Gassen und Hinterhöfe, über einen Misthaufen und durch eine "
              "Wäscheleine, bis das Geschrei hinter Euch verebbt. Schwer atmend lehnt Ihr Euch schließlich an eine Hauswand. "
              "Den Dieb seht Ihr heute bestimmt nicht wieder – und die Wache hoffentlich auch nicht.",
}
BETTLER_ERSCHWERT = {"LOWANGEN": 3, "TIEFHUS": 3, "TJOLMAR": 3}
# Zauberkundige in Suchreihenfolge (Heldentypen: 7 Hexe, 8 Druide, 9 Magier, 10 Auelf, 11 Firnelf, 12 Waldelf)
ZAUBERER_S13 = [{"classes": [c]} for c in (12, 10, 11, 9, 7, 8)]
ZAUBERER_SF2 = [{"classes": [c]} for c in (9, 8, 7, 12, 11, 10)]


# A97 (T-35): der orkische Offizier in Tiefhusen (S17)
ORK_UND_KIND = ("Der Ork murmelt etwas in seiner Sprache, leise und kehlig. {held} horcht auf. „Er sagt: ‚Nicht weinen, kleine "
                "Kriegerin. Meine Tochter fällt auch immer hin. Und jedes Mal steht sie wieder auf‘“, übersetzt {er} verblüfft.")


def flucht(e, modus):
    """Flucht vor der Stadtgarde: Modus 1 = alle entkommen, Gruppe aufgeteilt; Modus 3 = nur Neuplatzierung."""
    return e.engine("guard_escape", modus)


def kerker(e, tage):
    """Kerker: Gruppe nach (13,28), Haft, Rucksackgegenstände mit 20 % konfisziert (GL412), danach GL411."""
    return e.engine("dungeon_jail", tage)


def gemein():
    d = Datei("stadt_gemein", "static", kuerzel=ORTE, prefix="stadt", doku=DOKU)

    e = d.ereignis("W1", "Ins Wasser gegangen", wo="Feldwechsel auf ein Wasserfeld (Kachelmodell 3); Kvirasim, Gashok, Lowangen, Tiefhusen, Tjolmar",
                   notiz="Mindestens ein Held misslingt Schwimmen ±0 (Ergebnis < 0; 0 gilt als bestanden). Opfer = schlechtester Schwimmer "
                         "(kleinste Summe Eigenschaften + TaW). Der Zauber „In See und Fluss“ schützt die ganze Gruppe. "
                         "Fällt im selben Schritt der Straßenwurf, passiert auf Wasser nichts. Der Text wird vor dem Schaden gewählt.")
    st = e.start()
    # Port (R2): das Efferd-Wunder „Schutz zu Wasser“ (Zeitgeber water_protection) schützt wie In See und Fluss
    schutz = e.wenn(C.zustand("water_breathing"), C.zeitgeber("water_protection"), oder=True)
    st >> schutz
    # A94 modern: eine Hexe mit Hexenbesen fliegt über das Wasser (keine Probe, nie das Opfer)
    p = G.besen(e.probe("skill", 14, wer="all", regel="count", anzahl=("fail", ">=", "1"), knapp=True), "über das Wasser")
    schutz.false >> p
    opfer = e.held("worst", nach=("skill", 14), ohne_auto=p)
    p.success >> opfer
    wurf = e.zaehler("tmp_schaden", "1W20", op="set")
    ueberlebt = e.wenn(C.wert("le", opfer, ">", "tmp_schaden"))
    e.kette(opfer, wurf, ueberlebt)
    schaden = e.le("-tmp_schaden", ziel="ref", ref=opfer)
    ueberlebt.true >> e.text("GL443", args=[opfer.held]) >> schaden
    ueberlebt.false >> e.text("GL442", args=[opfer.held, f"{{hero:{opfer.id}:seine}}", f"{{hero:{opfer.id}:ihn}}", f"{{hero:{opfer.id}:er}}"]) >> schaden
    schaden >> e.zaehler("game_party_check_requested", 1, op="set")

    # W3 (Wohnhaus-Abfuhr): erledigt Godot selbst (DwellingVisit: Animation GETOFF_(v+1), Text GETOFF.LTX 4·v + W4 − 1);
    # die Tipp-Häuser stehen in den Stadtdateien. Entfällt seit 03.11.2026.

    e = d.ereignis("W4", "Traum in der ersten Herbergsnacht", wo="erste Übernachtung in irgendeiner Herberge, beim Durchlaufen von Mitternacht",
                   notiz="Zwischensequenz mit Untertiteln aus ADEPT.LTX (nur volle STAR.DAT der CD): ein Phex-Jünger erteilt den Auftrag, "
                         "die Wurfaxt Sternenschweif zurückzuholen. Rahmen ADFRAME.AIF, Hintergründe ACEBACK.NVF, "
                         "Animationen AD0–AD9_FORE.ACE (docs/regeln/ZWISCHENSEQUENZEN.md). Nicht in einer Nacht mit Gashok-Ritual oder -Überfall (prüft Godot).")
    st = e.start()
    w = e.wenn(C.flag("game_first_inn_dream_seen_2", False))
    st >> w
    # Die Zwischensequenz (CutscenePlayer) zeigt die Sätze AD0–AD17 als Untertitel über die Bildmarken der ACE
    seq = e._neu("media", kind="cutscene", file="first_inn_dream", index=0)
    w.true >> seq
    e.kette(seq, e.tagebuch("AD19"), e.zaehler("game_sleep_quality_modifier", -2), e.setze("game_first_inn_dream_seen_2"), e.setze("game_first_inn_dream_seen"))

    e = d.ereignis("W5", "Hosen-Ereignis", wo="bei jedem 8. Feldwechsel (globaler Zähler `town_step_counter`) mit 50 %; nicht in Finsterkoppen",
                   notiz="Fortschritt `stadt_trousers_event_state` (wird nie zurückgesetzt). Fall 3: jeder verfügbare Held (auch mit Hose) verliert W(min(6, LE − 1)) – der Wurf kann nicht töten.")
    st = e.start()
    # jeder Feldwechsel zählt `town_step_counter` hoch; nur bei jedem achten würfelt es 50 %
    schritt = e.zaehler("town_step_counter", 1)
    achter = e.zaehler("tmp_step_mod", "town_step_counter & 7", op="set")
    jeder8 = e.wenn(C.zaehler("tmp_step_mod", "==", 0))
    z = e.zufall(50)
    e.kette(st, schritt, achter, jeder8)
    jeder8.true >> z
    jemand = e.held("first", leer="legs")
    z.b1 >> jemand
    # G21.1 (Forum B-59, Nutzerentscheidung 09.12.2026, ohne Schalter): erst ein eigener Satz, warum die Leute pöbeln
    fall3 = e.text(eigen=HOSEN_POEBEL.format(held=jemand.held), bild=("FEAT80.NVF", 13))
    r = e.je_held(100)
    fall3 >> e.text("N3") >> r
    s = e.le("-rnd(min(6, le-1))", ziel="ref", ref=r)
    r.hit >> s >> e.text("N4", args=[r.held, f"{{value:{s.id}}}"])

    def fall1(neuer_zustand):
        h = e.held("first", geschlecht="m", leer="legs")
        h >> e.text("N0", args=[h.held], bild=("FEAT80.NVF", 11)) >> e.zaehler("stadt_trousers_event_state", neuer_zustand, op="set")
        return h

    def fall2(neuer_zustand):
        h = e.held("first", geschlecht="f", leer="legs")
        h >> e.text("N1", "N2", args=[h.held, h.held], bild=("FEAT80.NVF", 12)) >> e.zaehler("stadt_trousers_event_state", neuer_zustand, op="set")
        return h

    z0 = e.wenn(C.zaehler("stadt_trousers_event_state", "==", 0))
    jemand >> z0
    h1 = fall1(1)
    z0.true >> h1
    h1.none >> fall2(2)
    z1 = e.wenn(C.zaehler("stadt_trousers_event_state", "==", 1))
    z0.false >> z1
    h2 = fall2(3)
    z1.true >> h2
    h2.none >> fall3
    z2 = e.wenn(C.zaehler("stadt_trousers_event_state", "==", 2))
    z1.false >> z2
    h3 = fall1(3)
    z2.true >> h3
    h3.none >> fall3
    z2.false >> fall3
    return d


def strasse():
    d = Datei("stadt_strasse", "local_random", kuerzel=ORTE, prefix="strasse", doku=DOKU)

    def ev(eid, titel, staedte, tag=False, notiz=""):
        e = d.ereignis(eid, titel, wo=f"Straßenwurf (über den Verteiler); Städte: {', '.join(staedte)}; Zeit: {'Tag (7:00 < Uhrzeit ≤ 19:00)' if tag else 'immer'}", notiz=notiz)
        st = e.start()
        st.d["trigger"] = {"chance": 0, "hidden_check": None, "fire_on": "success"}
        bed = [C.welt("location", *staedte)]
        if tag:
            bed.append(C.uhr(*TAG))
        w = e.wenn(*bed)
        st >> w
        return e, w.true

    # ------------------------------------------------------------------ Verteiler
    e = d.ereignis("Verteiler", "Straßenereignis (Verteiler)", wo="2 % je Feldwechsel in der Stadt, nicht auf Wasserfeldern",
                   notiz="Wurf n = W22; Finsterkoppen hat eine eigene Tabelle (nur n = 1–4 lösen etwas aus). Die Ereignisse der Stadt lösen in diesem Schritt nicht aus.")
    st = e.start()
    st.d["trigger"] = {"chance": 2, "hidden_check": None, "fire_on": "success"}
    fk = e.wenn(C.welt("location", "FINSTER"))
    st >> fk
    z = e.zufall(*([4.55] * 21))
    fk.false >> z
    for n in range(1, 23):
        z.port(f"b{n}" if n < 22 else "else") >> e.sprung(f"S{n}")
    z2 = e.zufall(*([4.55] * 4))
    fk.true >> z2
    for n in range(1, 5):
        z2.port(f"b{n}") >> e.sprung(f"SF{n}")

    # ------------------------------------------------------------------ S1–S22
    e, los = ev("S1", "Prozession", ["GASHOK"])
    los >> e.text("S0", bild=("F_STREET.NVF", 0))

    e, los = ev("S2", "Bettler (Gashok)", ["GASHOK"])
    w = e.wenn(C.flag("strasse_s2_beggar_done", False))
    los >> w
    w.true >> e.text("S1", bild=("F_STREET.NVF", 1), titel="S54") >> e.setze("strasse_s2_beggar_done")

    e, los = ev("S3", "Priester", ["GASHOK"], tag=True, notiz="Kein Schaden, auch nicht beim Stolpern. Abbruch = ①.")
    w = e.wenn(C.flag("strasse_s3_priest_done", False))
    los >> w
    t = e.text("S2", bild=("F_STREET.NVF", 2), titel="S55")
    m = e.mc("S3", "S4")
    w.true >> t >> m
    h = e.held("random")
    m.o1 >> h >> e.text("S5", args=[h.held, f"{{sex:{h.id}:STREET.LTX#6|STREET.LTX#7}}"])
    t8 = e.text("S8")
    m8 = e.mc("S9", "S10")
    m.o2 >> t8 >> m8
    m8.o1 >> e.text("S11")
    m8.o2 >> e.text("S12") >> e.setze("strasse_s3_priest_done")

    e, los = ev("S4", "Alte Frau", STAEDTE5, tag=True)
    h = e.held("random")
    los >> h >> e.text("S35", "S38", args=[h.held, f"{{sex:{h.id}:STREET.LTX#36|STREET.LTX#37}}"], bild=("F_STREET.NVF", 11), titel="S63")

    e, los = ev("S5", "Aushang", STAEDTE5, notiz="Zähler `strasse_s5_notice_read` + 1 (bis 2); ab 2 kein Text.")
    w0 = e.wenn(C.zaehler("strasse_s5_notice_read", "==", 0))
    los >> e.bild("F_STREET.NVF", 12) >> w0
    weiter = e.zaehler("strasse_s5_notice_read", 1, max=2)
    h = e.held("random")
    w0.true >> h >> e.text("S39", args=[h.held]) >> weiter
    w1 = e.wenn(C.zaehler("strasse_s5_notice_read", "==", 1))
    w0.false >> w1
    w1.true >> e.text("S40") >> weiter
    w1.false >> weiter

    e, los = ev("S6", "Reissack", STAEDTE5, tag=True)
    los >> e.text("S42", bild=("F_STREET.NVF", 14))

    e, los = ev("S7", "Bettler / Bettlerin / Krüppel", STAEDTE4,
                notiz="Ja: wenn Gruppengeld ≥ 100 H → alle Götter +1; dann 100 H abziehen. Original-Fehler (behoben, F21): auch bei weniger Geld "
                      "(Geld wird negativ) – hier höchstens, was da ist. Nein: alle Götter −3. "
                      "k = W3 − 1 wählt die Antworttexte (unabhängig von der Variante); bei k = 2 bittet der Bettler nach einem Nein noch einmal (S65).")
    var = e.zufall(33.3, 33.3)
    los >> var
    # A97 (T-09): wer gibt, bekommt bei gelungener Gassenwissen-Probe des Besten einen Ratschlag – je Stadt einer (Tagebuch,
    # 5 AP für den Helden der Probe, einmal je Stadt); die wertvollen Hinweise in Lowangen, Tiefhusen und Tjolmar sind um 3
    # erschwert (Nutzerentscheidung 18.12.2026)
    bettler_tipp = e.notiz("A97: Ratschlag des Bettlers")
    vorher = bettler_tipp
    for stadt, (tipp, tagebuch) in BETTLER_TIPPS.items():
        merker = f"strasse_beggar_tip_{stadt.lower()}"
        w = e.wenn(C.regel(G.MEHR_SCHALTER, False), C.welt("location", stadt), C.flag(merker, False))
        vorher >> w
        pg = e.probe("skill", G.GASSENWISSEN, mod=BETTLER_ERSCHWERT.get(stadt, 0))
        e.kette(w.true >> e.setze(merker), pg)
        e.kette(pg.success >> e.text(eigen=tipp.format(held=pg.held)), e.tagebuch(eigen=tagebuch), e.ap(5, ziel="ref", ref=pg))
        vorher = w.false
    for zweig, bild, titel, code, anrede in ((var.b1, 3, "S54", "S13", "S22"), (var.b2, 4, "S56", "S24", "S23"), (var.port("else"), 5, "S57", "S25", "S22")):
        k = e.zufall(33.3, 33.3)
        # A97 (HB-1): Eine Hexe erkennt in der Bettlerin eine Schwester
        zweig >> (hexe_am_strassenrand(e, k) if bild == 4 else k)
        for kz, (dank, nein) in zip((k.b1, k.b2, k.port("else")), (("S16", "S19"), ("S17", "S20"), ("S18", "S21"))):
            frage, m = e.janein(code, bild=("F_STREET.NVF", bild))
            frage.d["title_ref"] = e.ref(titel)
            kz >> frage
            reich = e.wenn(C.geld(">=", 100))
            m.o1 >> reich
            zahl = e.geld("-min(100, money)")
            reich.true >> e.gott("all", 1) >> zahl
            reich.false >> zahl
            zahl >> e.text(dank) >> bettler_tipp
            geizig = e.gott("all", -3)
            geizig >> e.text(nein, args=[f"{{text:STREET.LTX#{anrede[1:]}}}"])
            if dank == "S18":
                t65, m65 = e.janein("S65")
                m.o2 >> t65
                m65.o1 >> reich
                m65.o2 >> geizig
            else:
                m.o2 >> geizig

    e, los = ev("S8", "Kleiner Junge", STAEDTE4, tag=True,
                notiz="Zahleneingabe 0–99 Silberstücke; Vorgabe 10 (bei weniger als 100 H Geld/10). Ja: Betrag × 10 H abziehen; bei Betrag > 0 alle Götter +1.")
    t, m = e.janein("S26", bild=("F_STREET.NVF", 6))
    t.d["title_ref"] = e.ref("S58")
    los >> t
    nein = e.gott("all", -3)
    nein >> e.text("S27")
    m.o2 >> nein
    z = e.zahl("tmp_gabe", "S28", min=0, max="min(99, money/10)")
    m.o1 >> z
    z.cancelled >> nein
    wenig = e.wenn(C.zaehler("tmp_gabe", "<", 10))
    z >> e.geld("-tmp_gabe*10") >> wenig
    t30 = e.text("S30")
    wenig.true >> e.text("S29") >> t30
    wenig.false >> t30
    gab = e.wenn(C.zaehler("tmp_gabe", ">", 0))
    t30 >> gab
    gab.true >> e.gott("all", 1)

    e, los = ev("S9", "Hure / Stricher", STAEDTE4,
                notiz="Kosten = verfügbare Helden × 100 H müssen kleiner als das Gruppengeld sein, sonst nichts. Danach mit 30 % (W10 ≤ 3): jeder Held mit 30 % Dumpfschädel.")
    w = e.wenn(C.geld(">", "party_size*100"))
    los >> w
    k = e.zufall(50)
    w.true >> k
    for zweig, bild, titel, folge in ((k.b1, 7, "S59", "S14"), (k.port("else"), 8, "S60", "S15")):
        t, m = e.janein("S31", bild=("F_STREET.NVF", bild))
        t.d["title_ref"] = e.ref(titel)
        zweig >> t
        risiko = e.zufall(30)
        m.o1 >> e.text(folge) >> e.geld("-party_size*100") >> e.wirkung("minutes", "+party_size*30") >> risiko
        risiko.b1 >> e.zustand("numbskull", chance=30)

    e, los = ev("S10", "Reiter", ["KVIRASIM", "GASHOK", "TJOLMAR"])
    h = e.held("random")
    los >> h >> e.text("S41", args=[h.held], bild=("F_STREET.NVF", 13), titel="S64")

    e, los = ev("S11", "Salamanderstand", ["KVIRASIM", "GASHOK", "TIEFHUS", "TJOLMAR"], tag=True,
                notiz="Kauf: 1000 H weg, kein Gegenstand (der Salamander entwischt laut Text).")
    t, m = e.janein("S32", bild=("F_STREET.NVF", 9))
    t.d["title_ref"] = e.ref("S61")
    los >> t
    t2, m2 = e.janein("S33")
    m.o1 >> t2
    g = e.wenn(C.geld(">=", 1000))
    m2.o1 >> g
    g.true >> e.text("S66") >> e.geld(-1000)
    g.false >> e.text("S67")

    e, los = ev("S12", "Kleines Mädchen", STAEDTE4, tag=True,
                notiz="Gruppe erhält 10 H (ein NPC-Begleiter nimmt ggf. seinen Anteil, party_income).")
    h = e.held("random")
    los >> h >> e.text("S34", args=[h.held], bild=("F_STREET.NVF", 10), titel="S62") >> e.engine("party_income", 10)

    e, los = ev("S13", "Jongleur und Menge", STAEDTE4, tag=True,
                notiz="Zauberkundiger: Waldelf, Auelf, Firnelf, Magier, Hexe, Druide (je der erste). Nur in Lowangen bei ①-②: Kerker 1 Tag.")
    z = e.held("first", reihe=ZAUBERER_S13)
    los >> z
    z.d["classes"] = [12, 10, 11, 9, 7, 8]
    t = e.text("S43", args=[z.held, f"{{sex:{z.id}:STREET.LTX#44|STREET.LTX#45}}", z.held], bild=("F_STREET.NVF", 15))
    m = e.mc("S46", "S47")
    z >> t >> m
    t48 = e.text("S48", args=[f"{{sex:{z.id}:STREET.LTX#49|STREET.LTX#50}}"])
    m48 = e.mc("S51", "S52")
    m.o1 >> t48 >> m48
    low = e.wenn(C.welt("location", "LOWANGEN"))
    m48.o2 >> low
    low.true >> e.text("S68", args=[z.held]) >> kerker(e, 1)
    low.false >> e.text("S53", args=[z.held, z.held])

    e, los = ev("S14", "Der alte Peridor", ["TIEFHUS"],
                notiz="Held H = niedrigstes Charisma (Grundwert). Prügel bzw. „weiter Eurer Wege“: H wird auf 4 LE geprügelt. "
                      "Zahlung: 1000 H, bei weniger Geld das gesamte Gruppengeld. Abbruch fragt erneut.")
    h = e.held("worst", nach=("attribute", "charisma"))
    t = e.text("S90", bild=("F_STREET.NVF", 22))
    m = e.mc("S91", "S92")
    e.kette(los, h, t, m)
    pruegel = e.text("S97", args=[h.held, f"{{hero:{h.id}:ihn}}", f"{{hero:{h.id}:er}}"])
    pruegel >> e.le("=4", ziel="ref", ref=h)
    m.o2 >> e.text("S104", args=[h.held, h.held, f"{{hero:{h.id}:ihn}}", f"{{hero:{h.id}:er}}"]) >> e.le("=4", ziel="ref", ref=h)
    zahlung = e.wenn(C.geld(">=", 1000))
    zahlung.true >> e.text("S102") >> e.geld(-1000)
    zahlung.false >> e.text("S103") >> e.geld("=0")
    t93 = e.text("S93")
    m93 = e.mc("S94", "S95", "S96")
    m.o1 >> t93 >> m93
    m93.o1 >> pruegel
    for opt, code in ((m93.o2, "S98"), (m93.o3, "S101")):
        tt = e.text(code)
        mm = e.mc("S99", "S100")
        opt >> tt >> mm
        mm.o1 >> zahlung
        mm.o2 >> pruegel

    e, los = ev("S15", "Warnung vor Peridor", ["TIEFHUS"])
    los >> e.text("S105", bild=("F_STREET.NVF", 26))

    e, los = ev("S16", "Taschendieb", ["TIEFHUS"],
                notiz="Die Gruppe erhält den fallengelassenen Dolch (Item 14). Port, A97 (T-14, Nutzerentscheidung 18.12.2026): "
                      "danach „Den Spieß umdrehen“, Taschendieb +2 eines gewählten Helden; gelungen 2W6+2 D und Dietriche (35), "
                      "10 AP; misslungen ruft er die Wache, und die Gruppe flieht (Stadtgarde, stille Flucht).")
    h = e.held("random")
    dolch = e.item(14)
    e.kette(los, h, e.text("S82", "S83", args=[h.held, f"{{hero:{h.id}:ihm}}", h.held, f"{{hero:{h.id}:er}}"], bild=("F_STREET.NVF", 18)), dolch)
    mehr = G.mehr_inhalt(e)
    dolch >> mehr
    m = e.mc("=" + TASCHENDIEB["ja"], "=" + TASCHENDIEB["nein"])
    mehr.true >> e.text(eigen=TASCHENDIEB["wieder"]) >> m
    dieb = e.held("choose")
    probe = e.probe("skill", G.TASCHENDIEB, mod=2, wer="ref", ref=dieb)
    e.kette(m.o1, e.text(eigen=TASCHENDIEB["wer"]), dieb, probe)
    pfennig = e.wenn(C.flag("tiefhusen_lucky_penny_found", False))
    e.kette(probe.success, e.text(eigen=TASCHENDIEB["gelungen"].format(held=dieb.held)), e.geld("+2W6*100+200"), e.item(35),
            e.ap(TASCHENDIEB_AP, ziel="ref", ref=dieb), pfennig)
    e.kette(pfennig.true, e.text(eigen=TASCHENDIEB["pfennig"]), 
            G.fund(e, GLUECKSPFENNIG, held=dieb, danach=[e.setze("tiefhusen_lucky_penny_found")]))
    e.kette(probe.fail, e.text(eigen=TASCHENDIEB["misslungen"].format(held=dieb.held)), e.engine("guard_escape", 3),
            e.text(eigen=TASCHENDIEB["flucht"]))

    e, los = ev("S17", "Ork und Kind", ["TIEFHUS"], tag=True, notiz="Abbruch = ②.")
    t = e.text("S74", "S75", bild=("F_STREET.NVF", 17))
    m = e.mc("S76", "S77")
    # A97 (T-35, Nutzerentscheidung 22.12.2026): Sprachen versteht, was der Ork zu dem Mädchen sagt; wer ihm dann beisteht,
    # bekommt beim ersten Mal 10 AP
    mehr = G.mehr_inhalt(e)
    los >> mehr
    mehr.false >> t >> m
    zuhoerer = e.held("best", nach=("skill", 40))
    p = e.probe("skill", 40, wer="ref", ref=zuhoerer)
    e.kette(mehr.true, e.text("S74", bild=("F_STREET.NVF", 17)), zuhoerer, p)
    frage = e.text("S75", bild=("F_STREET.NVF", 17))
    p.fail >> frage >> m
    m2 = e.mc("S76", "S77")
    e.kette(p.success, e.text(eigen=ORK_UND_KIND.format(held=zuhoerer.held, er=f"{{hero:{zuhoerer.id}:er}}")),
            e.text("S75", bild=("F_STREET.NVF", 17)), m2)
    m2.o2 >> e.text("S80", "S81")
    ap_ein, _ = G.einmal_ap(e, "tiefhusen_orc_officer_understood", 10, ref=zuhoerer)
    m2.o1 >> e.text("S78", "S79") >> ap_ein
    m.o1 >> e.text("S78", "S79")
    m.o2 >> e.text("S80", "S81")

    e, los = ev("S18", "„Das ist doch Bengram!“", ["TJOLMAR"],
                notiz="Mut reicht nicht: alle außer „Bengram“ legen GE+3 ab, die zwei schlechtesten Würfe nehmen Schaden. "
                      "IN-Probe misslungen: Rückzug (Flucht Modus 3). Mut reicht nicht: je W4 + 1 Schaden, dann Flucht Modus 1 (alle entkommen, aufgeteilt).")
    genug = e.wenn(C.helden(">=", 3))
    los >> genug
    zwerg = e.held("first", geschlecht="m", typen=[6])
    genug.true >> zwerg
    t = e.text("S69", args=[zwerg.held], bild=("F_STREET.NVF", 16))
    mut = e.probe("attribute", "courage", wer="all", regel="count", anzahl=("success", ">", "party/2"))
    zwerg >> t >> mut
    k = e.held("best", nach=("attribute", "intuition"))
    mut.success >> k
    pin = e.probe("attribute", "intuition", mod=2, wer="ref", ref=k)
    k >> pin
    pin.fail >> e.text("S71", args=[zwerg.held, zwerg.held]) >> flucht(e, 3)
    pin.success >> e.text("S72", "S73", args=[k.held, k.held, zwerg.held, f"{{hero:{k.id}:ihn}}"])
    ge = e.probe("attribute", "agility", mod=3, wer="all", ohne=zwerg)
    a = e.held("worst", nach_probe=ge, ohne=zwerg)
    # Bugfix-Fassung 206: der zweite Geschlagene ist nie „Bengram“ selbst; gibt es außer ihm nur einen verfügbaren Helden,
    # nimmt der allein Schaden, ohne S70 (das zwei Namen nennt). Im Original nannte der Text dann Unsinnsnamen.
    b = e.held("worst", nach_probe=ge, ohne=[a, zwerg])
    mut.fail >> ge
    ge.success >> a
    ge.fail >> a
    a >> b
    e.kette(b, e.text("S70", args=[zwerg.held, a.held, b.held]), e.le("-(1W4+1)", ziel="ref", ref=a), e.le("-(1W4+1)", ziel="ref", ref=b), flucht(e, 1))
    e.kette(b.none >> e.le("-(1W4+1)", ziel="ref", ref=a), flucht(e, 1))

    e, los = ev("S19", "Alte Frau mit Eimer", ["TJOLMAR"], tag=True)
    t = e.text("S84", bild=("F_STREET.NVF", 19))
    m = e.mc("S85", "S86")
    los >> t >> m
    h = e.held("first")
    m.o1 >> h
    e.kette(h, e.text("S87", "S88", "S89", args=[h.held, f"{{hero:{h.id}:ihn}}", h.held]), e.stunden(1), e.item(126))

    e, los = ev("S20", "Amulettverkäuferin", STAEDTE5, tag=True,
                notiz="Kauf 800 H: Item 188 „Amulett“ (W100 ≤ 50) oder Item 163 „Amulett (blau)“. Abbruch fragt erneut.")
    h = e.held("best", nach=("negative", "superstition"))
    t = e.text("S113", args=[h.held], bild=("F_STREET.NVF", 28))
    # A97 (OA-1, Nutzerentscheidung 22.12.2026): Odem Arcanum zeigt vor dem Kauf, welches Amulett sie in der Hand hält
    m = e.mc("=Ja", "=Nein", ("=das Amulett erst mit Odem Arcanum ansehen", [C.zaehler("tmp_amulet", "==", 0),
             *G.zauber_option("", G.ODEM)[1]]))
    los >> h >> t
    o_ein, ok, o_gut, o_schlecht = G.zauber_ausgang(e, G.ODEM, G.ODEM_AE, m)
    m.o3 >> o_ein
    seher = "{hero:%s}" % ok.id
    o_schlecht >> e.text(eigen=AMULETT_ODEM["misslungen"].format(held=seher)) >> m
    o_ap, o_aus = G.einmal_ap(e, "strasse_amulet_odem_ap", 10, ref=ok)
    wurf = e.zufall(50)
    o_gut >> o_ap
    o_aus >> wurf
    for x, wert, art in ((wurf.b1, 1, "kiesel"), (wurf.port("else"), 2, "blau")):
        e.kette(x >> e.zaehler("tmp_amulet", wert, op="set"), e.text(eigen=AMULETT_ODEM[art].format(held=seher)), m)
    # A97 (T-06): der Beste in Menschenkenntnis durchschaut den Schwindel (Text vor der Frage), 10 AP beim ersten Mal
    mehr = G.mehr_inhalt(e)
    pm = e.probe("skill", G.MENSCHENKENNTNIS)
    t >> mehr
    mehr.true >> pm
    ap_ein, ap_aus = G.einmal_ap(e, "strasse_amulet_seller_seen_through_ap", 10, ref=pm)
    pm.success >> e.text(eigen=AMULETT_DURCHSCHAUT.format(held=pm.held)) >> ap_ein
    for x in (ap_aus, pm.fail, mehr.false):
        x >> m
    m.o2 >> e.text("S114")
    g = e.wenn(C.geld(">=", 800))
    m.o1 >> g
    g.false >> e.text("S116")
    welches = e.zufall(50)
    gewoehnlich, blau = e.item(188), e.item(163)
    w1, w2 = e.wenn(C.zaehler("tmp_amulet", "==", 1)), e.wenn(C.zaehler("tmp_amulet", "==", 2))
    g.true >> e.text("S115") >> e.geld(-800) >> w1
    w1.true >> gewoehnlich
    w1.false >> w2
    w2.true >> blau
    w2.false >> welches
    welches.b1 >> gewoehnlich
    welches.port("else") >> blau

    e, los = ev("S21", "Der verlorene Beutel (Thonnys)", ["LOWANGEN"],
                notiz="② und ③ (auch „einfach weitergehen“): alle Thonnysblüten (Item 131) weg, dann Kerker 1 Tag. Abbruch fragt erneut.")
    t = e.text("S106", bild=("F_STREET.NVF", 27))
    m = e.mc("S107", "S108", "S109")
    los >> t >> m
    m.o1 >> e.text("S110")
    for opt, code in ((m.o2, "S111"), (m.o3, "S112")):
        weg = e.item_weg(131, "all")
        opt >> e.text(code) >> weg
        knast = kerker(e, 1)
        weg >> knast
        weg.not_found >> knast

    e, los = ev("S22", "Predigerin des Lichts", ["GASHOK"], tag=True,
                notiz="Retter = höchste Intuition (ist das das Opfer: erster Held, notfalls zweiter marschfähiger). Misslungen: das Opfer verlässt die Gruppe "
                      "dauerhaft und nimmt seinen Geldanteil (Gruppengeld ÷ Heldenzahl) mit.")
    genug = e.wenn(C.helden(">=", 2))
    los >> genug
    t = e.text("S117", bild=("F_STREET.NVF", 20))
    m = e.mc("S118", "S119")
    genug.true >> t >> m
    opfer = e.held("best", nach=("negative", "superstition"))
    # A97 (T-12, Nutzerentscheidung 18.12.2026): die Predigerin ist eine Laienpredigerin des Bannstrahl-Ordens (eigene Texte
    # statt S120/S123, die Praios zum einzigen Gott machen); dritte Antwort: ein gewählter Held widerspricht ihr mit Praios'
    # eigenem Gesetz – Bekehren +3. Gelungen: das Opfer bleibt, beim ersten Mal schenkt ein alter Tempeldiener das
    # Praios-Amulett (94) und 15 AP; misslungen: weiter wie im Original
    mehr = G.mehr_inhalt(e)
    streit_opt = ("=" + PREDIGERIN["antwort"], [C.regel(G.MEHR_SCHALTER, False), C.zaehler("tmp_preacher_argued", "==", 0)])
    m120 = e.mc("S121", {"code": "S122", "args": [opfer.held]}, streit_opt)
    e.kette(opfer, e.minuten(5), e.zaehler("tmp_preacher_argued", 0, op="set"), mehr)
    mehr.false >> e.text("S120", args=[opfer.held]) >> m120
    mehr.true >> e.text(eigen=PREDIGERIN["s120"].format(opfer=opfer.held)) >> m120
    m.o1 >> opfer
    m123 = e.mc("S124", {"code": "S125", "args": [opfer.held]}, streit_opt)
    mehr123 = G.mehr_inhalt(e)
    m120.o1 >> e.minuten(5) >> mehr123
    mehr123.false >> e.text("S123", args=[opfer.held]) >> m123
    mehr123.true >> e.text(eigen=PREDIGERIN["s123"].format(opfer=opfer.held)) >> m123
    retter = e.held("best", nach=("attribute", "intuition"), ohne=opfer)
    m123.o1 >> retter
    p = e.probe("attribute", "intuition", mod=3, wer="ref", ref=retter)
    e.kette(retter, e.minuten(30), e.text("S126", args=[opfer.held, f"{{hero:{opfer.id}:er}}"]), p)
    p.success >> e.text("S127", args=[retter.held, opfer.held])

    def streit(option, misslungen_weiter):
        wer = e.held("choose", ohne=opfer)
        option >> e.text(eigen=PREDIGERIN["wer"]) >> wer
        wer.none >> misslungen_weiter
        pb = e.probe("skill", G.BEKEHREN, mod=3, wer="ref", ref=wer)
        rede = [e.text(eigen=t.format(held=wer.held, opfer=opfer.held)) for t in PREDIGERIN["rede"]]
        e.kette(wer, e.zaehler("tmp_preacher_argued", 1, op="set"), e.minuten(10), *rede, pb)
        erst = e.wenn(C.flag(PREDIGERIN_AMULETT, False))
        pb.success >> e.text(eigen=PREDIGERIN["gelungen"].format(held=wer.held, opfer=opfer.held)) >> erst
        e.kette(erst.true >> e.text(eigen=PREDIGERIN["amulett"].format(held=wer.held)), e.item(94, held=wer),
                e.ap(15, ziel="ref", ref=wer), e.setze(PREDIGERIN_AMULETT))
        erst.false >> e.text(eigen=PREDIGERIN["wieder"].format(held=wer.held))
        pb.fail >> e.text(eigen=PREDIGERIN["misslungen"].format(held=wer.held)) >> misslungen_weiter

    weiter123 = e.minuten(5)
    weiter123 >> mehr123
    streit(m120.o3, weiter123)
    streit(m123.o3, retter)
    p.fail >> e.npc("hero_leave", ref=opfer, geldanteil=True)

    # ------------------------------------------------------------------ A97: der Nahrungshändler mit den Trugbild-Körben
    e = d.ereignis("Nahrungshaendler", "A97: Der Nahrungshändler mit den leeren Körben",
                   wo="jeder Feldwechsel in der Stadt mit 2 %; Städte: LOWANGEN; Zeit: Tag (7:00–19:00), einmal am Tag",
                   notiz="Port (A97, Nutzerentscheidung 18.12.2026): Ein Händler verkauft in der belagerten Stadt Körbe mit Brot, Bier, "
                         "Hartkäse und Wurst – eine Illusion, die Körbe sind leer. Verdeckte Magiekunde-Probe aller Helden: gelungen "
                         "Illusionen zerstören (Büttel nehmen ihn fest: jeder Held 30 AP, der Zaubernde weitere 30, danach nie wieder) oder "
                         "zur Rede stellen (er flieht); misslungen beliebig viele Körbe zu 1 D, die Helden bekommen nichts "
                         "(Nahrungshaendler-Trug). Er kauft nichts an.")
    st = e.start()
    st.d["trigger"] = {"chance": 2, "hidden_check": None, "fire_on": "success"}
    w = e.wenn(C.regel(G.MEHR_SCHALTER, False), C.welt("location", "LOWANGEN"), C.uhr("07:00", "19:00"),
               C.zeitgeber(HAENDLER_HEUTE, False), C.flag(HAENDLER_GEFASST, False))
    st >> w
    mk = e.probe("skill", G.MAGIEKUNDE, wer="all")
    e.kette(w.true >> e.zeitgeber(HAENDLER_HEUTE, "1440 - now_minutes % 1440"), e.text(eigen=HAENDLER["auftritt"]), mk)
    # misslungen: kaufen oder weitergehen
    m_kauf = e.mc("=Körbe kaufen?", "=weitergehen?")
    mk.fail >> m_kauf
    geld = e.wenn(C.geld(">=", 100))
    m_kauf.o1 >> geld
    geld.false >> e.text(eigen=HAENDLER["kein_geld"])
    zahl = e._neu("input_number", counter="tmp_baskets", min="1", max="money / 100", text=HAENDLER["wie_viele"])
    geld.true >> zahl
    e.kette(zahl, e.geld("-tmp_baskets * 100"), e.text(eigen=HAENDLER["gekauft"]), e.sprung("Nahrungshaendler-Trug"))
    # gelungen: etwas stimmt nicht
    m_mk = e.mc(G.zauber_option(HAENDLER["antwort_zauber"], G.ILLUSION), "=ihn zur Rede stellen?", "=weitergehen?")
    mk.success >> e.text(eigen=HAENDLER["bemerkt"].format(held=mk.held)) >> m_mk
    m_mk.o2 >> e.text(eigen=HAENDLER["zur_rede"].format(held=mk.held))
    ein, kz, ok = G.zauber_versuch(e, G.ILLUSION, G.ILLUSION_AE, m_mk)
    m_mk.o1 >> ein
    e.kette(ok.true >> e.text(eigen=HAENDLER["entlarvt"].format(held=kz.held)), e.text(eigen=HAENDLER["festgenommen"]),
            e.tagebuch(eigen=HAENDLER["tagebuch"]), e.ap(HAENDLER_AP), e.ap(HAENDLER_AP, ziel="ref", ref=kz), e.setze(HAENDLER_GEFASST))
    ok.false >> e.text(eigen=HAENDLER["zauber_misslungen"].format(held=kz.held))

    e = d.ereignis("Nahrungshaendler-Trug", "A97: Die Körbe lösen sich auf", wo="Sprung aus Nahrungshaendler nach dem Kauf")
    e.start() >> e.text(eigen=HAENDLER["trug"]) >> e.tagebuch(eigen=HAENDLER["trug_tagebuch"])

    # ------------------------------------------------------------------ A97 (G-3): der Kartenhändler
    e = d.ereignis("Kartenhaendler", "A97: Der Kartenhändler (Geographie)",
                   wo="jeder Feldwechsel in der Stadt mit 2 %; Städte: LOWANGEN; Zeit: Tag (7:00–19:00), einmal am Tag, bis die Karte gekauft ist",
                   notiz="Port (A97, Nutzerentscheidung 18.12.2026, G-3): „die beste Karte des Svellttals“ für 20 D. Verdeckte Probe "
                         "Geographie +2 des besten Helden: gelungen erkennt er, dass die Hälfte erfunden ist – die Karte kostet dann 5 D. "
                         "Gekauft wird in beiden Fällen dasselbe: die echten Wege um Lowangen werden bekannt.")
    st = e.start()
    st.d["trigger"] = {"chance": 2, "hidden_check": None, "fire_on": "success"}
    w = e.wenn(C.regel(G.MEHR_SCHALTER, False), C.welt("location", "LOWANGEN"), C.uhr("07:00", "19:00"),
               C.zeitgeber(KARTE_HEUTE, False), C.flag(KARTE_GEKAUFT, False))
    st >> w
    geo = e.probe("skill", G.GEOGRAPHIE, mod=2)
    e.kette(w.true >> e.zeitgeber(KARTE_HEUTE, "1440 - now_minutes % 1440"), e.text(eigen=KARTE["auftritt"]), geo)
    karte = e.engine("mark_section_known", *KARTE_ABSCHNITTE)
    karte >> e.setze(KARTE_GEKAUFT)
    for probe, preis, frage, gekauft in ((geo.fail, 2000, "=die Karte für 20 Dukaten kaufen?", KARTE["gekauft"]),
                                         (geo.success, 500, "=die Karte für 5 Dukaten kaufen?", KARTE["gekauft_billig"])):
        m = e.mc(frage, "=weitergehen?")
        if preis == 500:
            probe >> e.text(eigen=KARTE["erkannt"].format(held=geo.held, er=G._p(geo, "er"))) >> m
        else:
            probe >> m
        g = e.wenn(C.geld(">=", preis))
        m.o1 >> g
        g.false >> e.text(eigen=KARTE["kein_geld"])
        e.kette(g.true >> e.geld(-preis), e.text(eigen=gekauft.format(held=geo.held)), karte)

    # ------------------------------------------------------------------ A97 (T-08): Hehler
    e = d.ereignis("Hehler", "A97: Hehler (Gassenwissen)",
                   wo="jeder Feldwechsel in der Stadt mit 2 %; Städte: LOWANGEN, GASHOK; Zeit: immer",
                   notiz="Port (A97, T-08, Nutzerentscheidung 15.12.2026): verdeckte Gassenwissen-Probe aller Helden; gelingt "
                         "sie einem, findet die Gruppe einen Hehler (einmal am Tag). In Lowangen zu 25 % einen Waffenhehler, "
                         "zu 5 % eine Essenshändlerin. 20 AP beim ersten Fund.")
    st = e.start()
    st.d["trigger"] = {"chance": 2, "hidden_check": None, "fire_on": "success"}
    w = e.wenn(C.regel(G.MEHR_SCHALTER, False), C.welt("location", "LOWANGEN", "GASHOK"), C.zeitgeber(HEHLER_HEUTE, False))
    st >> w
    pg = e.probe("skill", G.GASSENWISSEN, wer="all")
    ap_ein, ap_aus = G.einmal_ap(e, "strasse_fence_found_ap", 20, ref=pg)
    wahl = e.notiz("welcher Hehler")
    w.true >> pg
    pg.success >> e.zeitgeber(HEHLER_HEUTE, "1440 - now_minutes % 1440") >> ap_ein
    ap_aus >> wahl
    lw = e.wenn(C.welt("location", "LOWANGEN"))
    wahl >> lw
    z = e.zufall(25, 5)
    lw.true >> z

    def hehler(zweig, art, laden):
        m = e.mc("=mit ihm handeln?" if art != "food" else "=mit ihr handeln?", "=weitergehen?")
        zweig >> e.text(eigen=HEHLER[art].format(held=pg.held)) >> m
        m.o1 >> laden

    hehler(z.b1, "weapons", e.laden_eigen(905, "weapons", 0, 0, 0, hehler="weapons"))
    hehler(z.b2, "food", e.laden_eigen(906, "general", 0, 0, 0, hehler="food", extra_items=[45], prices={"45": 200},
                                          food_price=100))
    waren = e.notiz("Hehler für Waren")
    z.port("else") >> waren
    lw.false >> waren
    hehler(waren, "goods", e.laden_eigen(904, "general", 0, 0, 0, hehler="goods"))

    # ------------------------------------------------------------------ SF1–SF4 Finsterkoppen
    def kartenspiel(e, nach):
        """A97 (T-13): das Kartenspiel mit Gorbosch nach dem Text des betrunkenen Zwergs"""
        mehr = G.mehr_inhalt(e)
        w = e.wenn(C.flag(KARTEN_GESPIELT, False), C.geld(">=", KARTEN_EINSATZ))
        nach >> mehr
        mehr.true >> w
        m = e.mc("=" + KARTEN["axt"], "=" + KARTEN["geld"], "=" + KARTEN["nein"])
        w.true >> e.text(eigen=KARTEN["auftritt"]) >> m
        for port, preis_text in ((m.o1, "gelungen_axt"), (m.o2, "gelungen_geld")):
            mk = e.probe("skill", G.MENSCHENKENNTNIS, wer="all", regel="any")
            e.kette(port >> e.setze(KARTEN_GESPIELT), e.text(eigen=KARTEN["runde1"]), mk)
            e.kette(mk.fail, e.text(eigen=KARTEN["verloren"]), e.geld(-KARTEN_EINSATZ))
            h = e.held("choose")
            fs = e.probe("skill", G.FALSCHSPIELEN, mod=5, wer="ref", ref=h)
            e.kette(mk.success, e.text(eigen=KARTEN["mk"].format(held=mk.held)), e.ap(KARTEN_AP, ziel="ref", ref=mk),
                    e.text(eigen=KARTEN["wer"]), h, fs)
            preis = e.item(KARTEN_AXT, held=h) if preis_text == "gelungen_axt" else e.geld(f"+{KARTEN_EINSATZ}")
            e.kette(fs.success, e.text(eigen=KARTEN[preis_text].format(held=h.held)), preis, e.ap(KARTEN_AP, ziel="ref", ref=h),
                    e.tagebuch(eigen=KARTEN["tagebuch"]))
            e.kette(fs.fail, e.text(eigen=KARTEN["misslungen"].format(held=h.held)), e.geld(-KARTEN_EINSATZ))

    e, los = ev("SF1", "Zwergenkind mit Holzaxt", ["FINSTER"], tag=True, notiz="Held = der größte verfügbare Held (Körpergröße, Gleichstand: der erste).")
    h = e.held("best", nach=("value", "height"))
    pr = lambda f: f"{{hero:{h.id}:{f}}}"
    e.kette(los, h, e.text("S128", "S129", "S130", "S131", args=[h.held, pr("gen"), h.held, pr("er"), pr("gen"), h.held, pr("er"), pr("er"), pr("gen"),
                                                                  h.held, pr("er")], bild=("F_STREET.NVF", 21)), e.le(-1, ziel="ref", ref=h))

    e, los = ev("SF2", "Der Zwerg im Schlamm", ["FINSTER"], tag=True,
                notiz="Zauberkundiger in der Reihenfolge Magier, Druide, Hexe, Waldelf, Firnelf, Auelf (je der erste). Ohne: nichts.")
    z = e.held("first", reihe=ZAUBERER_SF2)
    z.d["classes"] = [9, 8, 7, 12, 11, 10]
    los >> z >> e.text("S132", "S133", args=[z.held, z.held, f"{{hero:{z.id}:er}}", f"{{hero:{z.id}:er}}"], bild=("F_STREET.NVF", 25))

    e, los = ev("SF3", "„Elfenarbeit, was?“", ["FINSTER"],
                notiz="Gesucht wird über alle 31 Plätze die wertvollste Waffe (Waffe, nicht stapelbar, nicht Zauberstab 133/Hexenbesen 140; Wert = Preis × Einheit). Ohne Waffe: nichts.")
    h = e.held("best", nach=("value", "weapon_value"))
    los >> h >> e.text("S134", args=[h.held, f"{{weapon:{h.id}}}"], bild=("F_STREET.NVF", 24))

    e, los = ev("SF4", "Betrunkener Zwerg", ["FINSTER"],
                notiz="Port, A97 (T-13, Nutzerentscheidung 18.12.2026): danach ein Kartenspiel mit einem zweiten Zwerg um seine "
                      "magische Streitaxt (401) oder 100 D gegen 100 D, einmal im Spiel (`finster_card_game_played`).")
    t135 = e.text("S135", bild=("F_STREET.NVF", 23))
    los >> t135
    kartenspiel(e, t135)
    return d
DATEIEN = [gemein, strasse]


# W5 Fall 3 (G21.1, Forum B-59): der Grund für den Pöbel; {held} = erster Held ohne Beinkleid
HOSEN_POEBEL = ("Der Grund ist nicht zu übersehen: {held} läuft ohne Hose durch die Straßen. Die Leute bleiben stehen, "
                "zeigen mit Fingern auf Euch und beschimpfen Euch lauthals; bald fliegen Steine und faules Obst, und ein "
                "paar Kerle krempeln die Ärmel hoch.")
