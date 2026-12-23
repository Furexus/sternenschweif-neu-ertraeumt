"""Nächtliche Besucher im Wildnislager (REISE.md §8 „Nächtliche Besucher“) und die
Folgen am Morgen (am Ende der Nachtruhe).

Ereignisart `camp_night`: Godot (`CampMode`) nimmt bei einem nächtlichen Vorfall ohne Lagergefecht das
erste noch nicht erlebte Ereignis der Phase `night`, dessen Strecken (`routes`) den Lagerabschnitt
enthalten; nachts (vor 8 bzw. ab 20 Uhr) und nur, wenn die ganze Gruppe schläft oder W100 < 70. Sonst
CAMP 113 bzw. 49. Nach dem Aufwachen laufen die Ereignisse der Phase `morning`.

Der Ausgang eines Besuchs steht wie im Original im Zähler `camp_visitor_outcome`:
1 davongejagt, 99 Suppe des Druiden, −1/−2/−3 Diebstahl des Streuners.
"""

from bau import Datei, C
import gemeinsam as G  # noqa: F401  (gleiche Bausteine wie die übrigen Reiseereignisse)

DOKU = "docs/regeln/REISE.md §8"
KUERZEL = {"C": "CAMP.LTX", "GL": "GLOBLTXT.LTX"}
FOLGE = "camp_visitor_outcome"
DAVONGEJAGT, SUPPE = 1, 99
STREUNER_FLAG, DRUIDE_FLAG, GAUKLER_FLAG, JAEGER_FLAG = "reise_camp_vagabond_visited", "reise_camp_druid_visited", "reise_camp_minstrel_visited", "reise_camp_hunter_visited"
LAKRITZE, BONBONS = 89, 90

# Beschriebene Wege (gelesen 26.10.2026): Abschnitte, Kreuzungen (alle Richtungen) und einzelne
# Richtungen (Kreuzung, Richtung 0 = N … 7 = NW); dazu immer der Lagerabschnitt
WEGE = {
    "Streuner": ([*range(30, 37), *range(60, 64), *range(135, 142), 143, 144, 146, 152, 153, 154],
                 [14, 17, 31, 38, 46, 49, 50, 52, 73, 121, 122, 129],
                 [(35, 6), (51, 3), (51, 7), (53, 3), (53, 6), (74, 2), (74, 6), (75, 1), (75, 5), (125, 4), (125, 6),
                  (126, 1), (126, 7), (128, 2), (128, 6), (54, 6), (54, 2), (54, 4), (120, 0), (120, 2), (120, 6),
                  (123, 0), (123, 2), (123, 4)]),
    "Druide": ([*range(37, 47), *range(87, 94), *range(97, 102), *range(114, 121)],
               [23, 24, 25, 32, 56, 58, 59, 61, 88, 91, 95, 111, 112, 190, 191],
               [(4, 3), (26, 3), (57, 0), (57, 4), (60, 2), (60, 6), (89, 0), (89, 6), (93, 1), (93, 4), (94, 2),
                (94, 6), (98, 0), (98, 4), (99, 0), (99, 5), (107, 2), (107, 5), (108, 1), (108, 5), (109, 3),
                (109, 7), (110, 3), (110, 7), (192, 0), (192, 6), (193, 0), (193, 4), (55, 7), (55, 4), (55, 3)]),
    "Gaukler": ([*range(30, 37), *range(64, 75), *range(78, 82)],
                [21, 31, 33, 35, 37, 52, 76, 77, 79, 80, 82, 84, 92, 195],
                [(4, 1), (49, 2), (49, 6), (50, 2), (50, 7), (51, 3), (51, 7), (53, 3), (53, 6), (54, 2), (54, 6),
                 (78, 1), (78, 4), (81, 0), (81, 6), (85, 1), (85, 5), (86, 1), (86, 5)]),
    "Jaeger": ([47, 48, 49, *range(52, 60), *range(164, 168), *range(183, 187)],
               [9, 43, 64, 140],
               [(26, 1), (26, 6), (62, 2), (62, 5), (63, 1), (63, 5), (67, 3), (67, 6), (68, 2), (68, 6), (69, 2),
                (69, 6), (70, 1), (70, 5), (71, 0), (71, 4), (72, 0), (72, 4), (136, 2), (136, 7), (137, 2), (137, 6),
                (138, 2), (138, 6), (139, 2), (139, 7), (141, 3), (141, 7), (144, 1), (144, 4), (150, 4), (150, 1),
                (151, 0), (151, 5), (27, 0), (27, 2), (27, 4), (28, 0), (28, 5), (28, 3)]),
}
# Lagerabschnitte je Besucher
LAGER = {"Streuner": list(range(134, 159)), "Druide": list(range(84, 134)), "Gaukler": list(range(64, 83)),
         "Jaeger": [*range(162, 188), *range(47, 60)]}


def wege(e, wer):
    """Die beschriebenen Wege bekannt machen, beginnend mit dem Lagerabschnitt."""
    abschnitte, kreuzungen, richtungen = WEGE[wer]
    knoten = [e.engine("mark_section_known"), e.engine("mark_section_known", *abschnitte),
              e.engine("mark_point_known", *kreuzungen)]
    knoten += [e.engine("mark_direction_known", k, r) for k, r in richtungen]
    e.kette(*knoten)
    return knoten[0], knoten[-1]


def besuch(e, wer, beruf, beschreibung, merker):
    """Gemeinsamer Anfang: wer geweckt wird, Gruß, Beschreibung, Frage CAMP 59.
    Liefert (Start, Platz anbieten, davonjagen, fragen)."""
    st = e.start(repeat="once")
    st.d["camp_phase"] = "night"
    st.d["routes"] = LAGER[wer]
    st.d["routes_not"] = []
    w = e.wenn(C.flag(merker, False))
    st >> w
    m = e.setze(merker)
    w.true >> m
    wache = e.wenn(C.engine("camp_guard_awake"))
    m >> wache
    geweckt = e.held("worst", nach=("attribute", "intuition"))
    wache.false >> geweckt
    t50 = e.text("C50", args=[geweckt.held, "{hero:%s:seinen}" % geweckt.id, "{hero:%s:seine}" % geweckt.id,
                              "{hero:%s:ihn}" % geweckt.id])
    geweckt >> t50
    t60 = e.text("C60")
    wache.true >> t60
    gruss = e.text("C51")
    t50 >> gruss
    t60 >> gruss
    mehr = e.wenn(C.helden(">", 1))
    gruss >> mehr
    a = e.text("C52", "C54", beruf, beschreibung)
    b = e.text("C53", "C54", beruf, beschreibung)
    mehr.true >> a
    mehr.false >> b
    frage = e.text("C59")
    a >> frage
    b >> frage
    wahl = e.mc("C63", "C61", "C62")
    frage >> wahl
    return wahl.o1, wahl.o2, wahl.o3


def davon(e, folge=DAVONGEJAGT):
    """Davongejagt: `camp_visitor_outcome` := 1 → CAMP 64 (beim Streuner der Diebstahl −1, ohne CAMP 64)."""
    z = e.zaehler(FOLGE, folge, op="set")
    if folge == DAVONGEJAGT:
        z >> e.text("C64")
    return z


def geschichte(e, code, platz):
    """Nach der Frage zur späten Stunde: seine Geschichte, dann ① Platz ② davonjagen."""
    t = e.text(code)
    m = e.mc("C71", "C72")
    t >> m
    m.o1 >> platz
    return t, m.o2


def gast_isst(e, gefunden, nicht):
    """Essen suchen: der Gast isst vom ersten Essbaren der Gruppe (Lakritze 5, Bonbons 10, sonst 1)."""
    w = e.wenn(C.engine("party_has_food"))
    w.true >> e.engine("camp_guest_eats") >> gefunden
    w.false >> nicht
    return w


def streuner(d):
    e = d.ereignis("Streuner", "Der Streuner", block=None, wo="Nachts im Wildnislager, Lagerabschnitte 134–158, einmal im Spiel",
                   notiz="Stiehlt immer: davongejagt −1 (die Hälfte des Gelds, höchstens 50 D), „nicht übertreiben“ −2 "
                         "(ein Drittel, höchstens 30 D), nach dem Essen −3 (ein Viertel, höchstens 20 D); am Morgen "
                         "(lager.Morgen). CAMP 64 erscheint bei ihm nie (der Diebstahlwert überschreibt das Lagerfeld).")
    platz_o, jagen_o, fragen_o = besuch(e, "Streuner", "C55", "C101", STREUNER_FLAG)
    platz = e.text("C66")
    # A97 (T-13, Nutzerentscheidung 18.12.2026): Würfelspiel um seinen magischen Rapier gegen 50 D
    m = e.mc("C67", "C68", "C69", (WUERFEL_ANTWORT, [C.regel(G.MEHR_SCHALTER, False), C.geld(">=", WUERFEL_EINSATZ)]))
    platz >> m
    platz_o >> platz
    wuerfelspiel(e, m.o4)
    t, jagen2 = geschichte(e, "C65", platz)
    fragen_o >> t
    jagen_o >> davon(e, -1)
    jagen2 >> davon(e, -1)
    m.o3 >> davon(e, -1)
    m.o2 >> e.text("C70", args=["{text:CAMP.LTX#55}"]) >> e.zaehler(FOLGE, -2, op="set")
    beschreibt = e.text("C75")
    ende = e.zaehler(FOLGE, -3, op="set")
    gefunden, nichts = e.text("C73"), e.text("C74")
    m.o1 >> gast_isst(e, gefunden, nichts)
    gefunden >> beschreibt
    nichts >> beschreibt
    w_anf, w_end = wege(e, "Streuner")
    beschreibt >> w_anf
    w_end >> e.tagebuch("C105") >> ende


# A97 (T-13, Nutzerentscheidung 18.12.2026): Würfelspiel mit dem Streuner. Er setzt einen magischen Rapier (eigener
# Gegenstand 400), die Gruppe 50 D. Die erste Runde gewinnt er (gezinkte Würfel); Menschenkenntnis (ein Held genügt, 10 AP)
# durchschaut ihn, dann Falschspielen +5 eines gewählten Helden: gelungen der Rapier (10 AP), sonst 50 D weg. Ohne
# Menschenkenntnis verliert die Gruppe die 50 D. Danach zieht er weiter – kein Diebstahl am Morgen.
WUERFEL_EINSATZ = 5000          # 50 D in Heller
WUERFEL_RAPIER = 400
WUERFEL_AP = 10
WUERFEL_ANTWORT = "=ihm ein Würfelspiel vorschlagen"
WUERFEL = {
    "einsatz": "Bei dem Wort „Würfel“ leuchten die Augen des Streuners auf. „Ein Spielchen? Da sage ich nicht nein!“ Dann "
               "kratzt er sich verlegen am Kinn. „Nur … Münzen hab ich keine. Aber wartet.“ Er wickelt ein langes Bündel aus "
               "seinem Mantel, schlägt das fleckige Tuch zurück – und im Feuerschein schimmert die Klinge eines Rapiers, schlank "
               "und fein gearbeitet, mit einem bläulichen Glanz, der nicht vom Feuer stammt. „Hab ich einem toten Söldner in "
               "den Bergen abgenommen. Der brauchte ihn nicht mehr. Ein Zauberding, sag ich Euch: Er schneidet tiefer als jeder "
               "andere.“ Er grinst breit. „Den setze ich. Und Ihr? Fünfzig Dukaten, würde ich meinen – das ist er allemal wert.“",
    "runde1": "Ihr einigt Euch auf drei Runden, und der Streuner zieht zwei abgegriffene Knochenwürfel aus der Tasche. Er "
              "bläst in die hohle Hand, schüttelt die Würfel lange und mit theatralischem Gemurmel, und seine Finger "
              "tanzen dabei so flink, dass Ihr ihnen kaum folgen könnt. Klack – zwei Sechsen. Ihr würfelt eine Acht. Noch "
              "einmal klappern die Würfel in seiner Hand, wandern blitzschnell von links nach rechts und zurück: zwölf Augen. "
              "„Phex liebt mich heute Nacht!“, lacht er und reibt sich die Hände.",
    "mk": "{held} lässt die Hände des Streuners nicht aus den Augen. Zweimal zwölf, das mag Glück sein – doch beim dritten "
          "Wurf sieht {held} es: Bevor die Würfel aus seiner Hand rollen, verschwindet ein Paar im Ärmel, und ein anderes, "
          "auffällig schweres Paar fällt auf den Boden. Gezinkte Würfel! Der Kerl betrügt, und das nicht einmal schlecht.",
    "wer": "Ihn offen anzuklagen, wäre wenig klug – er würde alles abstreiten. Aber zwei können dieses Spiel spielen. Wer von "
           "Euch soll es seinerseits mit ein paar Kniffen versuchen?",
    "gelungen": "{held} lächelt freundlich, greift nach den Würfeln und tauscht sie mit einer beiläufigen Bewegung gegen die "
                "gezinkten aus dem Ärmel des Streuners, die bei einem vertraulichen Schulterklopfen den Besitzer gewechselt "
                "haben. Zwölf. Und noch einmal zwölf. Der Streuner starrt auf die Würfel, dann auf {held} – und plötzlich "
                "bricht er in schallendes Gelächter aus. „Beim listigen Phex! Mit meinen eigenen Würfeln! Das habe ich noch "
                "keinen machen sehen.“ Er schüttelt den Kopf, wickelt den Rapier wieder in sein Tuch und drückt ihn {held} in "
                "die Hand. „Gewonnen ist gewonnen. Aber zeigt mir noch einmal, wie Ihr das mit der Schulter gemacht habt …“ Den "
                "Rest der Nacht sitzt er murmelnd am Feuer und lässt die Würfel immer wieder durch die Finger gleiten. Am Morgen "
                "ist er fort – und Ihr ahnt, dass der nächste, der mit ihm würfelt, es noch schwerer haben wird.",
    "misslungen": "{held} versucht, die Würfel unauffällig zu vertauschen, und streckt dabei den Arm etwas zu weit vor. Ein "
                  "leises Klappern – und ein Würfel kullert aus dem Ärmel ins Gras, mitten in den Feuerschein. Der Streuner hebt "
                  "ihn auf, wiegt ihn in der Hand und grinst. „Na sieh mal einer an. Und ich dachte, ich sei hier der Gauner.“ "
                  "Kleinlaut zählt Ihr ihm die fünfzig Dukaten in die Hand. Er beißt auf jede Münze, verbeugt sich spöttisch "
                  "und verschwindet mit seinem Rapier in der Dunkelheit.",
    "verloren": "Die dritte Runde verläuft wie die ersten beiden: Die Würfel des Streuners zeigen zwölf, Eure eine klägliche "
                "Fünf. „Pech im Spiel, Glück in der Liebe!“, ruft er fröhlich und hält die Hand auf. Zähneknirschend zählt Ihr "
                "ihm die fünfzig Dukaten hin. Er verstaut sie sorgfältig, nickt Euch zu und verschwindet in der Dunkelheit, "
                "ehe Ihr Euch über Euer Pech recht ärgern könnt.",
    "tagebuch": "Ein Streuner hat im Lager mit uns um einen magischen Rapier gewürfelt – mit gezinkten Würfeln. Wir haben ihn "
                "mit seinen eigenen Mitteln geschlagen, und der Rapier gehört nun uns.",
}


def wuerfelspiel(e, eingang):
    """A97 (T-13): das Würfelspiel mit dem Streuner, ab der gewählten Antwort"""
    mk = e.probe("skill", G.MENSCHENKENNTNIS, wer="all", regel="any")
    e.kette(eingang >> e.text(eigen=WUERFEL["einsatz"]), e.text(eigen=WUERFEL["runde1"]), mk)
    verloren = e.text(eigen=WUERFEL["verloren"])
    mk.fail >> verloren
    verloren >> e.geld(-WUERFEL_EINSATZ)
    h = e.held("choose")
    fs = e.probe("skill", G.FALSCHSPIELEN, mod=5, wer="ref", ref=h)
    e.kette(mk.success, e.text(eigen=WUERFEL["mk"].format(held=mk.held)), e.ap(WUERFEL_AP, ziel="ref", ref=mk),
            e.text(eigen=WUERFEL["wer"]), h, fs)
    e.kette(fs.success, e.text(eigen=WUERFEL["gelungen"].format(held=h.held)), e.item(WUERFEL_RAPIER, held=h),
            e.ap(WUERFEL_AP, ziel="ref", ref=h), e.tagebuch(eigen=WUERFEL["tagebuch"]))
    e.kette(fs.fail, e.text(eigen=WUERFEL["misslungen"].format(held=h.held)), e.geld(-WUERFEL_EINSATZ))


def druide(d):
    e = d.ereignis("Druide", "Der Druide", block=None, wo="Nachts im Wildnislager, Lagerabschnitte 84–133, einmal im Spiel", notiz="Suppe gegessen: am Morgen CAMP 83 und KK −2 für 72 Stunden (lager.Morgen).")
    platz_o, jagen_o, fragen_o = besuch(e, "Druide", "C56", "C102", DRUIDE_FLAG)
    platz = e.text("C77")
    m = e.mc("C78", "C68", "C69")
    platz >> m
    platz_o >> platz
    t, jagen2 = geschichte(e, "C76", platz)
    fragen_o >> t
    for p in (jagen_o, jagen2, m.o3):
        p >> davon(e)
    m.o2 >> e.text("C70", args=["{text:CAMP.LTX#56}"])
    suppe = e.text("C79")
    m.o1 >> suppe
    s = e.mc("C80", "C81")
    suppe >> s
    gegessen = e.text("C82")
    s.o1 >> gegessen
    w_anf, w_end = wege(e, "Druide")
    gegessen >> w_anf
    w_end >> e.tagebuch("C107") >> e.zaehler(FOLGE, SUPPE, op="set")
    s.o2 >> e.text("C99")


def gaukler(d):
    e = d.ereignis("Gaukler", "Der Gaukler", block=None, wo="Nachts im Wildnislager, Lagerabschnitte 64–82, einmal im Spiel",
                   notiz="Original-Fehler, hier behoben (ABWEICHUNGEN_DSA2.md E5): „Ja“ mit genug Geld zeigt die Karte, "
                         "der Dukaten wird aber nicht abgezogen (die Bezahlung fehlt). Hier wird er bezahlt.")
    platz_o, jagen_o, fragen_o = besuch(e, "Gaukler", "C58", "C104", GAUKLER_FLAG)
    platz = e.text("C66")
    m = e.mc("C67", "C68", "C69")
    platz >> m
    platz_o >> platz
    t, jagen2 = geschichte(e, "C84", platz)
    fragen_o >> t
    for p in (jagen_o, jagen2, m.o3):
        p >> davon(e)
    m.o2 >> e.text("C70", args=["{text:CAMP.LTX#58}"])
    karte = e.text("C90")
    w_anf, w_end = wege(e, "Gaukler")
    karte >> w_anf
    w_end >> e.tagebuch("C108")
    gratis = e.text("C87", args=["{text:CAMP.LTX#88}"])
    gratis >> karte
    nichts = e.text("C86")
    bezahlt = e.text("C87", args=["{text:CAMP.LTX#89}"])
    nichts >> bezahlt
    frage = e.text("C91")
    bezahlt >> frage
    jn = e.mc("C92", "C93")
    frage >> jn
    geld = e.wenn(C.geld("<", 100))
    jn.o1 >> geld
    geld.true >> e.text("C95")
    geld.false >> e.geld("-100") >> karte
    jn.o2 >> e.text("C94")
    w = e.wenn(C.engine("party_has_food"))
    m.o1 >> w
    gefunden = e.text("C85")
    w.true >> e.engine("camp_guest_eats") >> gefunden >> gratis
    w.false >> nichts


def jaeger(d):
    e = d.ereignis("Jaeger", "Der Jäger", block=None,
                   wo="Nachts im Wildnislager, Lagerabschnitte 162–187 und 47–59, einmal im Spiel")
    platz_o, jagen_o, fragen_o = besuch(e, "Jaeger", "C57", "C103", JAEGER_FLAG)
    platz = e.text("C97")
    m = e.mc("C67", "C68", "C69")
    platz >> m
    platz_o >> platz
    t, jagen2 = geschichte(e, "C96", platz)
    fragen_o >> t
    for p in (jagen_o, jagen2, m.o3):
        p >> davon(e)
    m.o2 >> e.text("C70", args=["{text:CAMP.LTX#57}"])
    w_anf, w_end = wege(e, "Jaeger")
    gefunden, nichts = e.text("C100"), e.text("C74")
    m.o1 >> gast_isst(e, gefunden, nichts)
    gefunden >> w_anf
    nichts >> w_anf
    w_end >> e.tagebuch("C106")


def morgen(d):
    e = d.ereignis("Morgen", "Am Morgen nach dem Besuch", block=None, wo="Nach dem Aufwachen im Wildnislager (am Ende der Nachtruhe)",
                   notiz="`camp_visitor_outcome`: 99 Suppe des Druiden (CAMP 83, KK −2 für 72 Stunden, "
                         "alle lebenden Helden); −1/−2/−3 Diebstahl des Streuners (½ bis 50 D, ⅓ bis 30 D, ¼ bis 20 D), "
                         "ab mehr als 2 Dukaten CAMP 98. Danach 0.")
    st = e.start()
    st.d["camp_phase"] = "morning"
    st.d["routes"] = []
    st.d["routes_not"] = []
    zurueck = e.zaehler(FOLGE, 0, op="set")
    suppe = e.wenn(C.zaehler(FOLGE, "==", SUPPE))
    st >> suppe
    e.kette(suppe.port("true"), e.text("C83"),
            e.wert_aendern("attribute", "strength", "-2", dauer=72), zurueck)
    dieb = e.wenn(C.zaehler(FOLGE, "<", 0))
    suppe.false >> dieb
    dieb.false >> zurueck
    anteile = []
    for folge, teiler, hoechst in ((-1, 2, 5000), (-2, 3, 3000), (-3, 4, 2000)):
        w = e.wenn(C.zaehler(FOLGE, "==", folge))
        z = e.zaehler("tmp_stolen_heller", f"min(money/{teiler},{hoechst})", op="set")
        w.true >> z
        anteile.append((w, z))
    dieb.true >> anteile[0][0]
    anteile[0][0].false >> anteile[1][0]
    anteile[1][0].false >> anteile[2][0]
    anteile[2][0].false >> zurueck
    weg = e.geld("-tmp_stolen_heller")
    for _, z in anteile:
        z >> weg
    viel = e.wenn(C.zaehler("tmp_stolen_heller", ">", 200))
    weg >> viel
    viel.true >> e.text("C98", args=["{calc:tmp_stolen_heller/100}"]) >> zurueck
    viel.false >> zurueck


# G16.1 (Schalter A50, Nutzerentscheidung 28.11.2026): Überfälle auf ein Lager in der Stadt. Kein Vorbild im Original –
# eigene Texte; nach der Einleitung greifen die Gegner sofort an. Brett und Startplätze aus Kampf 157 (HOLDUP, STADT1),
# Gegner je Gruppe (Monster aus MONSTER.DAT, Anzahl min–max); den Kampf startet `CampMode._town_raid`.
STADTBRETT = 157
# Gegner nach der Stufe der Gruppe (Durchschnitt der Helden): ab Stufe 1, 4 und 8 je eine Aufstellung (Monster, min, max;
# Varianten der Originalgegner, z. B. Krieger 40/109/44 = Stufe 1/5/10); weniger als sechs Helden – anteilig weniger
# Gegner (`CampDSA2.town_raid_fight`). Beute (Gegenstand, Chance %) und Geld (Heller, min–max) beim Sieg; AP wie in jedem
# Kampf je besiegtem Gegner (MONSTER.DAT, beim ersten Sieg über eine Art voll, sonst ein Zehntel)
STUFEN_AB = [1, 4, 8]
STUFEN = {'Bettler': ([[(89, 3, 5)], [(89, 3, 4), (90, 1, 2)], [(90, 3, 5)]], [(4, 40), (2, 40), (14, 10)], (5, 40)), 'Hunde': ([[(71, 4, 6)], [(71, 3, 4), (111, 1, 2)], [(111, 2, 3), (108, 2, 3)]], [], (0, 0)), 'Soeldner': ([[(40, 2, 3)], [(109, 1, 1), (40, 2, 2)], [(109, 2, 2), (44, 1, 1)]], [(1, 40), (3, 40), (91, 60), (92, 40)], (50, 250)), 'Diebe': ([[(15, 2, 3)], [(15, 2, 2), (67, 1, 2)], [(15, 1, 2), (68, 2, 2)]], [(14, 60), (35, 40), (39, 25), (98, 25)], (30, 200)), 'Ehemann': ([[(106, 1, 1), (40, 2, 2)], [(107, 1, 1), (40, 2, 2)], [(107, 1, 1), (109, 2, 2)]], [(2, 70), (2, 50)], (20, 100)), 'Stadtwache': ([[(104, 2, 3)], [(104, 2, 2), (41, 1, 1)], [(41, 2, 2), (43, 1, 1)]], [(103, 50), (5, 30)], (10, 60)), 'Grabraeuber': ([[(15, 1, 1), (47, 1, 1)], [(15, 2, 2), (47, 1, 1)], [(15, 1, 2), (68, 1, 1), (47, 1, 1)]], [(73, 70), (93, 50), (39, 60), (74, 40), (188, 15), (75, 50)], (50, 300))}
UEBERFAELLE = [('Bettler', 'Die Bettlerbande', [(89, 3, 5)], 'Ein heiseres Flüstern, dann das Scharren nackter Füße auf dem Pflaster: Aus den Hauseingängen ringsum lösen sich zerlumpte Gestalten. Ausgemergelte Gesichter, Knüppel und rostige Messer in den Händen – die Bettler des Viertels haben beschlossen, dass Fremde, die auf der Straße schlafen, nicht mehr verdienen als sie selbst. Und das, was Ihr bei Euch tragt, schon gar nicht.'), ('Hunde', 'Streunende Hunde', [(71, 4, 6)], 'Ein tiefes Knurren reißt Euch aus dem Schlaf. Zwischen den Mauern glimmen Augenpaare im Dunkeln, dann noch mehr. Ein Rudel räudiger Straßenköter, hungrig und mit gesträubtem Fell, hat den Geruch Eures Proviants aufgenommen – und mit Euch teilen wollen sie nicht.'), ('Soeldner', 'Betrunkene Söldner', [(40, 3, 3)], 'Grölender Gesang hallt durch die Gasse, dann stolpern drei Gestalten um die Ecke, die Weinschläuche noch in der Hand. Söldner, so viel ist an Kettenhemden und Narben zu sehen – und so betrunken, dass sie Euch für die Bande halten, die ihnen vorhin in der Taverne den Sold abgenommen hat. „Da sind sie ja, die Halsabschneider!“ Mit gezogenen Schwertern torkeln sie auf Euch zu.'), ('Diebe', 'Diebe', [(15, 2, 3)], 'Ein leises Klirren, ein unterdrückter Fluch: Über Euer Gepäck gebeugt hockt eine schmale Gestalt, eine zweite steht Schmiere. Als sie merken, dass Ihr wach seid, fliegen keine Füße davon, sondern Klingen aus den Ärmeln. Mit leeren Händen wollen sie heute nicht nach Hause gehen.'), ('Ehemann', 'Der eifersüchtige Ehemann', [(106, 1, 1), (40, 2, 2)], '„Der da! Der war es!“ Ein breitschultriger Mann mit hochrotem Kopf deutet mit zitterndem Finger auf Euer Lager, hinter ihm zwei Freunde mit Knüppeln. „Den ganzen Abend hat er meiner Frau schöne Augen gemacht!“ Ob er Euch verwechselt oder ob am Ende doch etwas dran ist – zum Erklären bleibt keine Zeit, denn die drei stürzen sich schon auf Euch.'), ('Stadtwache', 'Die Stadtwache', [(104, 2, 3)], 'Fackelschein, schwere Schritte, das Klirren von Hellebarden: Eine Streife der Stadtwache baut sich vor Euch auf. „Herumtreiber, Gesindel! Genau so hat man uns die Kerle beschrieben, die heute am Markt die Stände geplündert haben.“ Der Hauptmann der Streife ist offensichtlich nicht in der Stimmung für lange Erklärungen – er gibt seinen Leuten einen Wink, und sie gehen mit gesenkten Waffen auf Euch los.'), ('Grabraeuber', 'Grabräuber auf dem Rückweg', [(15, 2, 2), (47, 1, 1)], 'Kurz nach Mitternacht schleichen gebückte Gestalten an Eurem Lager vorbei, schwere Säcke auf dem Rücken, an den Stiefeln frische Erde. Ein modriger Geruch weht herüber – Boronsanger-Erde. Einer der Männer erstarrt, als er Euch sieht, und ein hagerer Kerl in dunkler Robe zischt: „Zeugen! Keine Zeugen!“ Schon beginnt er, mit den Fingern seltsame Zeichen in die Luft zu malen.')]


def ueberfaelle(d):
    for kennung, titel, gruppen, text in UEBERFAELLE:
        e = d.ereignis("Ueberfall-" + kennung, titel, block=None,
                       wo="Nachts im Lager in einer Stadt, wenn ein Vorfall ein Überfall wird (Schalter A50, modern)",
                       notiz="Ergänzung ohne Vorbild im Original. Gegner nach der Stufe der Gruppe (ab 1, 4, 8): " + " | ".join(
                           ", ".join(f"{a}–{b} × Monster {m}" if a != b else f"{a} × Monster {m}" for m, a, b in g)
                           for g in STUFEN[kennung][0])
                       + f"; Brett und Startplätze aus Kampf {STADTBRETT}; Beute und Geld in camp_battle. Den Kampf startet "
                         "CampMode._town_raid (Angabe camp_battle am Start).")
        stufen, beute, geld = STUFEN[kennung]
        st = e.start(repeat="always")
        st.d["camp_phase"] = "town_raid"
        st.d["camp_battle"] = {
            "board": STADTBRETT,
            "tiers": [{"from_level": ab, "groups": [{"monster": m, "min": a, "max": b} for m, a, b in g]}
                      for ab, g in zip(STUFEN_AB, stufen)],
            "loot": [{"item": i, "chance": c} for i, c in beute],
            "money": list(geld)}
        t = e.text(eigen=text)
        st >> t
        if kennung == "Hunde":
            hunde_beruhigen(e, t)


# A121 (Nutzerwunsch 22.12.2026): der Nachtalp, nur nachts im Lager in der Wildnis. Den Kampf startet CampMode
# (`_nightmare`), das Brett richtet sich nach der Landschaft (RFIGHT01 Wald, FST149 Steppe, FST126_1 Berge)
NACHTALP = 215
NACHTALP_BRETTER = {"steppe": 153, "forest": 5, "river_meadow": 5, "swamp": 5, "mountains": 61, "mountain_valley": 61}
NACHTALP_TEXT = ("Das Feuer ist heruntergebrannt, und es ist kälter, als es sein dürfte. {held} träumt schlecht, wälzt sich herum und stöhnt. Auf der Brust sitzt etwas. Es ist blass und blau und hat kein "
                 "Gewicht, und durch seine Kapuze hindurch kann man die Sterne sehen. Es hat sich tief hinabgebeugt, als wollte es {ihm} etwas ins Ohr flüstern. Doch es flüstert nicht. Es trinkt.\n"
                 "Ein Nachtalp! Langsam hebt er den Kopf. Wo die Augen sein sollten, glimmt es violett.")


def nachtalp(d):
    e = d.ereignis("Nachtalp", "A121: Der Nachtalp", block=None, wo="Nachts im Lager in der Wildnis: 12 % der Vorfälle, danach zwei Wochen Ruhe",
                   notiz="Gegnerart 215 (halb durchsichtig, nur magische Waffen und Zauber treffen, Lebensraub 1W6 + 2 durch jede Rüstung). Hat er 25 LE getrunken, verschwindet er; "
                         "„Geister bannen“ vertreibt ihn im Kampf. Den Kampf startet CampMode._nightmare (Angabe camp_battle am Start).")
    st = e.start(repeat="always")
    st.d["camp_phase"] = "nightmare"
    st.d["camp_battle"] = {"board": 5, "boards": NACHTALP_BRETTER, "groups": [{"monster": NACHTALP, "min": 1, "max": 1}], "loot": [], "money": [0, 0]}
    h = e.held("random")
    st >> h >> e.text(eigen=NACHTALP_TEXT.format(held=h.held, ihm="{hero:%s:ihm}" % h.id))


# A97 (T-39, Nutzerentscheidung 22.12.2026): streunende Hunde beruhigen (Abrichten +2). Den Ausgang liest CampMode
# (`_raid_fight`): 1 = kein Kampf, 2 = die Hunde haben in der ersten Runde AT +2
UEBERFALL_AUSGANG = "camp_raid_outcome"
HUNDE = {
    "frage": "Noch springt keiner von ihnen. Wollt Ihr",
    "ruhig": "{held} geht in die Hocke, bis {er} kleiner ist als der Leitrüde, und knurrt – nicht lauter als er, nur tiefer. Das "
             "Tier stutzt. Dann fliegt ein Kanten Brot in die Gasse, weit weg von Eurem Gepäck, und das Rudel stiebt hinterher. "
             "Nur ein struppiger Welpe bleibt noch einen Moment sitzen und legt den Kopf schief, bevor er den anderen nachläuft.",
    "wild": "{held} spricht beruhigend auf den Leitrüden ein. Der hört sogar zu. Dann springt er, und das ganze Rudel mit ihm, "
            "wilder als zuvor.",
}


def hunde_beruhigen(e, vorher):
    mehr = G.mehr_inhalt(e)
    vorher >> mehr
    m = e.mc("=zu den Waffen greifen, oder", "=die Hunde beruhigen?")
    mehr.true >> e.text(eigen=HUNDE["frage"]) >> m
    h = e.held("best", nach=("skill", 41))
    p = e.probe("skill", 41, mod=2, wer="ref", ref=h)
    m.o2 >> h >> p
    ap_ein, _ = G.einmal_ap(e, "camp_stray_dogs_calmed", 10, ref=h)
    p.success >> e.text(eigen=HUNDE["ruhig"].format(held=h.held, er=G._p(h, "er"))) >> e.zaehler(UEBERFALL_AUSGANG, 1, op="set") >> ap_ein
    p.fail >> e.text(eigen=HUNDE["wild"].format(held=h.held)) >> e.zaehler(UEBERFALL_AUSGANG, 2, op="set")


def datei():
    d = Datei("reise_lager", "camp_night", kuerzel=KUERZEL, prefix="lager", doku=DOKU)
    streuner(d)
    druide(d)
    gaukler(d)
    jaeger(d)
    morgen(d)
    ueberfaelle(d)
    nachtalp(d)
    return d
