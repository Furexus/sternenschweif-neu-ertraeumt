"""Dungeon-Ereignisse (DUNGEONS.md §5–§9).

Je Dungeon eine Datei dungeon_<name>.devt. Godot ruft die Ereignisse beim
Blick auf ein Objekt (Objektcode des 3D-Modells) bzw. beim Feldwechsel auf
die in „wo“ genannten Felder auf. Truhen (CHEST.DAT) und Türen (DOOR.DAT)
sind Systeme der Engine (Engine-Funktionen chest/door); die Ereignisse
rufen sie mit der Nummer auf. Kartenänderungen: Knoten „Karte ändern“
(Kachelwerte = MAD-Bytes, KACHELTABELLEN.md).
"""

from bau import Datei, C, DUNGEON
import gemeinsam as G
import merker_namen

DOKU = "docs/regeln/DUNGEONS.md"


def tuer(e, nr, kachel=None, x=None, y=None):
    """Türsystem (DOOR.DAT): Engine-Funktion door(n); geöffnet → Kachel setzen (falls angegeben)."""
    t = e.engine("door", nr)
    if kachel is not None:
        offen = e.wenn(C.engine("door_is_open", nr))
        t >> offen
        offen.true >> e.karte(x, y, "tile", hex(kachel))
    return t


def truhe(e, nr):
    """Truhensystem (CHEST.DAT): Engine-Funktion chest(n)."""
    return e.engine("chest", nr)


def geheimtuer(d, eid, feld, zuschlag, kachel, ap, text, bedingung=None, fehl_merker=None, text_nach_fehl=None, wo_extra=""):
    """Geheimtür: Sinnesschärfe des ersten marschfähigen Helden mit Zuschlag; gefunden → Kachel, Geräusch, AP."""
    e = d.ereignis(eid, f"Geheimtür {feld}", wo=f"Blick auf das Geheimtür-Objekt auf {feld}{wo_extra}",
                   notiz="Sinnesschärfe des ersten marschfähigen Helden; Erfolg bei Ergebnis ≥ 0.")
    st = e.start()
    h = e.held("first")
    p = e.probe("skill", 51, mod=zuschlag, wer="ref", ref=h, knapp=True)
    st >> h
    h >> p
    anz = {"PT51": 2, "PT56": 0}
    args = lambda code: [h.held, P(h, "er")] if code == "PT51" else [h.held] * anz.get(code, 1)
    offen = e.karte(feld[0], feld[1], "tile", hex(kachel))
    e.kette(offen, e.ton(0x60), e.ap(ap, ziel="ref", ref=h))
    if bedingung is None:
        p.success >> e.text(text, args=args(text)) >> offen
        return e
    geht = e.wenn(C.flag(bedingung))
    p.success >> geht
    geht.false >> e.text("PT40", args=[h.held]) >> e.setze(fehl_merker)
    if text_nach_fehl:
        vorher = e.wenn(C.flag(fehl_merker))
        geht.true >> vorher
        vorher.true >> e.text(text_nach_fehl, args=args(text_nach_fehl)) >> offen
        vorher.false >> e.text(text, args=args(text)) >> offen
    else:
        geht.true >> e.text(text, args=args(text)) >> offen
    return e


def kampffeld(d, eid, felder, merker, gruppen, nachher=None, beute=None):
    """Kampf beim Betreten: dynamischer Kampf 171, nur bis zum Sieg (Merker). beute = Gegenstände,
    die der Kampf beim Sieg anbietet."""
    e = d.ereignis(eid, f"Kampf beim Betreten {felder}", wo=f"Feldwechsel auf {felder}; nur bis zum Sieg")
    st = e.start()
    w = e.wenn(C.flag(merker, False))
    st >> w
    k = e.kampf171(*gruppen)
    if beute:
        k.d["loot"] = list(beute)
    w.true >> k
    sieg = e.setze(merker)
    k.won >> sieg
    if nachher:
        sieg >> nachher(e)
    return e


# A97 (Z-14): Hensger mit Respondami (PT10)
# A121 (Nutzerwunsch 22.12.2026): Morfu und Achaz-Krieger im Sumpf, Ratten in der Binge, Gruftasseln im Phextempel, Riesenamöbe in der Zisterne der Binge, Spinnendämon im Tempel des Namenlosen
MORFU = {
    "auftakt": "Hier riecht es nach altem Fisch, sehr altem Fisch. Aus dem Nebel ragen zwei braune, warzige Hügel, die auf keiner Karte stehen. Über die Halme zieht sich "
               "eine breite Schleimspur, und sie endet genau dort.",
    "gesehen": "„Der linke Hügel hat gerade geblinzelt“, sagt {held}. Zwei Fühler mit roten Spitzen schieben sich aus dem Nebel. Darunter klappt ein Maul auf, rund wie ein "
               "Brunnen und ringsum voller Zähne. Morfus! Immerhin: Ihr habt sie zuerst gesehen.",
    "ueberrascht": "Praktisch, so ein trockener Hügel mitten im Sumpf, findet {held} und stellt schon einen Fuß darauf. Der Hügel dreht sich um. Er hat zwei Fühler mit roten "
                   "Spitzen und ein Maul, rund wie ein Brunnen und ringsum voller Zähne. Dann fliegen die ersten Hornsplitter. Morfus!",
    "sieg": "Die Morfus sinken in sich zusammen wie undichte Schläuche. Aus einem Baumstumpf hinter Euch ragt ein Dutzend Hornsplitter, fingerlang und tief im Holz. Ihr "
            "beschließt, in diesem Sumpf auf nichts mehr zu treten, was warm ist.",
    "flucht": "Morfus sind nicht schnell. Ihr schon. Noch eine ganze Weile hört Ihr hinter Euch das Schmatzen, mit dem sie Eurer Spur folgen, dann verschluckt es der Nebel.",
}
ACHAZ = 207
RATTENMEUTE = 209
GRUFTASSEL = 210
SCHLINGER = 114
HELFER = ("Aus dem Schilf treten zwei Achaz-Krieger mit Dreizack und Schildkrötenschild. „Ihr geht zzzu dem Untier“, stellt der eine fest. „Allein. Dasss issst "
          "tapfer.“ Der andere betrachtet Euch von oben bis unten. „Oder dumm“, ergänzt er. „Wir kommen mit.“")
HELFER_SIEG = ("Die beiden Achaz stehen noch lange vor dem toten Untier und schweigen. Dann schlägt der eine dem anderen auf den Schild, und das klingt sehr nach Lachen. "
               "„Doch tapfer“, sagt er zu Euch, und beide verschwinden im Schilf.")
SCHREIN = {
    "auftakt": "Aus dem Morast ragt ein Steinbau, schief und bis zu den Knien versunken. Über dem Eingang windet sich eine steinerne Schlange, und davor steht eine Schale voller "
               "Opfergaben. Solange das Untier hier hauste, kam niemand mehr zum Beten. Nun halten drei Achaz-Krieger wieder Wache und senken die Dreizacke, höflich, aber "
               "genau auf Bauchhöhe.",
    "frage": "Wollt Ihr",
    "gruss": "{held} kramt in {seinem} Gedächtnis und bringt einen Gruß in der alten Sprache der Echsen zustande. Er klingt, als hätte {er} sich an einer Gräte verschluckt. Die Krieger "
             "heben die Dreizacke. Offenbar gehört das so. Ihr dürft nähertreten und die Bilder an den Wänden ansehen: H'Szint, die Schlange, die ihr Wissen verschenkt, solange "
             "man höflich fragt.",
    "missverstanden": "{held} versucht einen Gruß in der alten Sprache der Echsen. Die Krieger sehen einander an. Einer fragt {ihn} freundlich, warum {er} einen Topf Fisch heiraten "
                      "möchte. Weiter kommt Ihr nicht, aber böse ist Euch niemand.",
    "opfer": "Ihr legt zehn Silbertaler in die Schale. Der älteste der drei Krieger summt etwas, das tief im Bauch beginnt und sehr lange dauert. Der Boden wird warm, und Eure "
             "Wunden schließen sich. Selbst der Geruch des Sumpfs stört Euch einen Augenblick lang nicht mehr.",
    "raub": "Eure Hand liegt noch nicht ganz auf der Schale, da liegen drei Dreizacke schon auf Eurer Hand.",
    "feinde": "„Ihr ssseid dasss“, zischt einer der Krieger. In Ansvell hat man offenbar von Euch erzählt, und nichts Gutes. Die Dreizacke senken sich, diesmal ohne jede Höflichkeit.",
    "sieg": "Die Krieger liegen im Schilf, und die Schale gehört Euch: Edelsteine und ein paar Münzen, grün vom Moor. Die steinerne Schlange über dem Eingang sieht Euch an. Das hat "
            "sie vorher auch schon getan, aber nicht so.",
    "sieg_feinde": "Die Krieger liegen im Schilf. Die Schale lasst Ihr stehen; für heute habt Ihr hier genug angerichtet.",
    "flucht": "Ihr rennt, dass das Wasser spritzt. Die Achaz folgen Euch nicht. Sie bewachen einen Schrein, keine Dummköpfe.",
    "gehen": "Ihr zieht Euch zurück, rückwärts und mit offenen Händen. Die Dreizacke folgen Euch bis zum Rand der Lichtung.",
}
SCHREIN_AP = 20
RATTEN = {
    "auftakt": "Aus dem Quieken wird ein Kreischen. Euch fällt auf, dass dieses Loch vermutlich mehr als einen Ausgang hat. Den Ratten fällt es auch auf. Sie quellen aus der Wand, "
               "angesengt, hungrig und ausgesprochen schlecht gelaunt.",
    "sieg": "Die letzten Ratten verschwinden in einer Ritze, durch die eigentlich keine Ratte passt. Aus dem Loch riecht es nach verbranntem Fell. Ihr steckt die Fackel ein.",
    "flucht": "Ihr überlasst den Ratten das Feld. Als Ihr später zurückblickt, sind sie wieder in ihrem Loch, und eine von ihnen sieht Euch nach.",
}
ASSELN = {
    "auftakt": "Dann klappert einer der Brustkörbe. Eine Assel schiebt sich zwischen den Rippen hervor, so groß wie ein Hund und so blass wie die Knochen, in denen sie wohnt. "
               "Hinter ihr kommen noch mehr. Gruftasseln fressen, was tot ist. Bei Euch sind sie bereit nachzuhelfen.",
    "sieg": "Die letzte Gruftassel rollt sich zusammen, kullert gegen die Wand und bleibt liegen. Auf den Gerippen sitzen jetzt nur noch Spinnweben. Die Toten haben ihre Ruhe wieder.",
    "flucht": "Ihr lauft davon. Hinter Euch klackern viele kleine Beine über den Stein, dann ist es still. Gruftasseln haben Zeit. Früher oder später kommt jeder zu ihnen.",
}
AMOEBE = {
    "auftakt": "Das Gitter ist weg, und das Wasser liegt still. Zu still: Es spiegelt nicht. Dann wölbt es sich, schwappt über den Rand und schwappt nicht wieder zurück. "
               "Grünlicher Schleim quillt über die Steine, mit einem dunklen Kern darin, groß wie ein Kopf. Aus dem Schleim ragt ein Unterarmknochen und zeigt zufällig genau auf Euch.",
    "sieg": "Der letzte Klumpen zerfließt und tropft durch die Ritzen im Boden. Übrig bleibt, was die Riesenamöben nicht verdauen konnten: ein paar Knochen, eine "
            "Gürtelschnalle und eine Handvoll blitzblanker Münzen. Das Wasser in der Zisterne ist jetzt ganz klar. Ihr trinkt trotzdem erst einmal nichts davon.",
    "flucht": "Ihr stürzt davon, und hinter Euch schwappt es enttäuscht. Als Ihr Euch umdreht, zieht sich der Schleim langsam in die Zisterne zurück.",
}
SPINNENDAEMON = {
    "auftakt": "Die Säulen dieser Halle sind mit schwarzen Fäden verhangen, so dick wie Schiffstaue. Etwas klickt. Erst hält man es für Tropfen, dann für Schritte, und dann zählt "
               "man mit: acht.\nVon der Decke lässt sich eine Spinne herab, so groß wie ein Ochsenkarren, mit Dornen auf dem Rücken. Zwischen ihren Panzerplatten glimmt es rot wie in "
               "einem Ofen. Zwei kleinere folgen ihr.",
    "warnung": "„Das ist keine Spinne“, flüstert {held}. „Das hat nur jemand beschworen, der Spinnen mochte. Gewöhnlicher Stahl kratzt so etwas nicht. Nehmt, was verzaubert ist, "
               "oder sprecht Formeln!“",
    "sieg": "Der Spinnendämon rollt die Beine ein, und die Glut unter seinem Panzer verlischt. Einen Augenblick später liegt dort nur noch Asche, sauber zu einem Netz geformt. "
            "Keiner von Euch tritt hinein.",
    "flucht": "Ihr hört das Klicken noch lange hinter Euch. Schnell ist es nicht. Aber es hat Zeit.",
}


def spinnendaemon(d):
    e = d.ereignis("FN2-Spinnendaemon", "A121: Der Spinnendämon", wo="Feldwechsel auf (11–17,25), bis zum Sieg (`final2_spider_demon_defeated`)",
                   notiz="Magiekunde +2 des Besten: gelungen Warnung vor gewöhnlichem Stahl, 10 AP je Held beim ersten Mal. Spinnendämon (76, 2 × 2 Felder, immun gegen gewöhnliche "
                         "Waffen) und zwei Höhlenspinnen (39) auf dem Brett des Altarkampfs.")
    w = G.neue_tiere(e, C.flag("final2_spider_demon_defeated", False))
    e.start() >> w
    kunde = e.probe("skill", G.MAGIEKUNDE, mod=2)
    w.true >> e.text(eigen=SPINNENDAEMON["auftakt"]) >> kunde
    k = G.gegnerkampf(e, 165, 76, 39, 39)
    ein, aus = G.einmal_ap(e, "final2_spider_demon_ap", 10)
    kunde.success >> e.text(eigen=SPINNENDAEMON["warnung"].format(held=kunde.held)) >> ein
    aus >> k
    kunde.fail >> k
    k.won >> e.setze("final2_spider_demon_defeated") >> e.text(eigen=SPINNENDAEMON["sieg"])
    k.fled >> e.text(eigen=SPINNENDAEMON["flucht"])


HENSGER_WARTET = "Hensger sieht Euch abwartend an."
HENSGER_FRAGEN = [("„Hast du uns verraten?“", "„Nein.“ Hensger hebt die Augenbrauen. „Ich habe Euch nur hergeführt.“"),
                  ("„Ist das alles hier eine Prüfung?“", "„Ja.“ Ein feines Lächeln. „Allerdings nicht für Euch.“")]


# ====================================================================== Phex-Tempel
def phextempel():
    d = Datei("dungeon_phextempel", "static", kuerzel=DUNGEON, prefix="phextempel", doku=DOKU + " §5")

    e = d.ereignis("PT1", "Ankunft", wo="Hensger führt die Gruppe in den Keller (Tiefhusen TH11): Dungeon 5, Feld (16,27)",
                   notiz="Die Treppe zurück (16,28) ist verriegelt (PT25); einziger Ausgang ist die Luke (30,3). Kein eigener Ablauf – siehe stadt_tiefhusen TH11.")
    e.start() >> e.notiz("Ankunft über TH11 (stadt_tiefhusen.devt).")

    e = d.ereignis("PT2", "Vorräte", wo="Blick auf Objekt 0x64 (Vorratslager (12,26))",
                   notiz="`phextempel_supplies_taken` := 1 nur, wenn die 10 Proviantpakete ganz untergebracht werden können (Ausgang „nicht alles untergebracht“ des Knotens „Item erhalten“).")
    st = e.start()
    w = e.wenn(C.flag("phextempel_supplies_taken", False))
    st >> w
    t, m = e.janein("PT0")
    w.true >> t
    pakete = e.item(45, 10)
    m.o1 >> pakete
    # A97 (Z-21): vergiftete Fässer, die Abvenenum reinigt
    faesser = vergiftete_faesser(e)
    w.false >> e.text("PT1") >> faesser
    pakete >> e.setze("phextempel_supplies_taken") >> faesser
    m.o2 >> faesser
    pakete.port("partial") >> e.ende()

    e = d.ereignis("PT3", "Hensgers Geheimtür", wo="Blick auf Objekt 0x65 (Geheimtür (8,30))", notiz="Die Tür öffnet sich ohne Probe.")
    st = e.start()
    h = e.held("random")
    e.kette(st, h, e.text("PT28", args=[h.held]), e.karte(8, 30, "tile", "0x31"), e.ton(0x60))

    e = d.ereignis("PT4", "Fallgrube", wo="Feldwechsel auf (2,20), einmalig (`phextempel_pit_triggered`)")
    st = e.start()
    w = e.wenn(C.flag("phextempel_pit_triggered", False))
    st >> w
    h = e.held("first")
    p = e.probe("skill", 51, mod=7, wer="ref", ref=h, knapp=True)
    w.true >> e.setze("phextempel_pit_triggered") >> h
    h >> p
    p.success >> e.text("PT3", args=[h.held, h.held])
    p.fail >> e.text("PT4", args=[h.held, f"{{hero:{h.id}:sein}}", f"{{hero:{h.id}:ihm}}", f"{{hero:{h.id}:ihm}}"]) >> e.le("-1W6", ziel="ref", ref=h)

    e = d.ereignis("PT5", "Die alte Schriftrolle", wo="Feldwechsel auf (12,24), bis sie genommen ist (`phextempel_scroll_taken`)")
    st = e.start()
    w = e.wenn(C.flag("phextempel_scroll_taken", False))
    st >> w
    t, m = e.janein("PT47")
    w.true >> t
    h = e.held("random")
    m.o1 >> h
    genommen = e.setze("phextempel_scroll_taken")
    e.kette(h, e.text("PT48", "PT49", args=[h.held, P(h, "er"), h.held]), e.item(206), e.karte(8, 22, "tile", "0x30"), e.ton(0x61), genommen)
    # A97 (T-33, Nutzerentscheidung 22.12.2026): Alte Sprachen +3 liest den Rand der Rolle – Spenden am Opferstock (PT21)
    # zählen doppelt
    mehr = G.mehr_inhalt(e)
    liest = e.held("best", nach=("skill", G.ALTE_SPRACHEN))
    versteht = e.probe("skill", G.ALTE_SPRACHEN, mod=3, wer="ref", ref=liest)
    genommen >> mehr
    mehr.true >> liest >> versteht
    e.kette(versteht.success, e.text(eigen=PHEX_ROLLE["gelesen"].format(held=liest.held)), e.setze("phextempel_scroll_deciphered"),
            e.tagebuch(eigen=PHEX_ROLLE["tagebuch"]), e.ap(15, ziel="ref", ref=liest))
    versteht.fail >> e.text(eigen=PHEX_ROLLE["unlesbar"].format(held=liest.held))
    h2 = e.held("random")
    m.o2 >> h2
    h2 >> e.text("PT50", args=[h2.held])

    e = d.ereignis("PT6", "Das Rezept und die Skelettkrieger", wo="Feldwechsel auf (11,18), einmalig (`phextempel_recipe_taken`)",
                   notiz="Kampf wiederholt bis Sieg oder Niederlage (Flucht startet den Kampf neu). Sieg: Steintür (11,22) offen.")
    st = e.start()
    w = e.wenn(C.flag("phextempel_recipe_taken", False))
    st >> w
    t, m = e.janein("PT2")
    w.true >> t
    h = e.held("random")
    m.o1 >> h
    k = e.kampf171((93, 4))
    e.kette(h, e.text("PT42", "PT43", args=[h.held]), e.item(338), e.setze("phextempel_recipe_taken"), e.karte(8, 22, "tile", "0x21"), e.ton(0xA5), e.ton(0x60), k)
    k.fled >> k
    k.won >> e.karte(11, 22, "tile", "0x33")

    richtungsmerker(d, "PT7", "phextempel_bolt_trap_armed", [(23, 11)], [(21, 11)])
    e = d.ereignis("PT7", "Bolzenfalle", wo="Feldwechsel auf (22,11), wenn die Gruppe von Osten kommt: (23,11) setzt `phextempel_bolt_trap_armed` := 1, (21,11) setzt 0 (PT7-Richtung)",
                   notiz="Jeder lebende Held wird zweimal getroffen, je W6 + 6 (Zähler tmp_bolt_sum). Original-Fehler (behoben, F34): dort ist der Schaden je "
                         "Treffer die laufende Summe aller bisherigen Würfe. Ist der Gesamtschaden > 19 × Heldenzahl, zusätzlich PT30.")
    st = e.start()
    w = e.wenn(C.flag("phextempel_bolt_trap_armed"), C.flag("phextempel_bolt_trap_disabled_by_donation", False),
               C.flag("phextempel_bolt_trap_motoricus", False))
    st >> w
    # Zwei Treffer je Held, je W6 + 6 (das Original summiert die Würfe auf, F34)
    summe = e.zaehler("tmp_bolt_sum", 0, op="set")
    gesamt = e.zaehler("tmp_bolt_total", 0, op="set")
    jeder = e.jeder()
    treffer_t = e.text("PT29")
    # A97 (Z-01): kennt die Gruppe die Falle, kann Motoricus sie aus der Entfernung auslösen und entschärfen
    frage, aus = G.motoricus_falle(e, treffer_t, BOLZEN_BEKANNT, BOLZEN_ENTSCHAERFT,
                                   bekannt=(C.flag("phextempel_bolt_trap_known"),))
    w.true >> frage
    aus >> e.setze("phextempel_bolt_trap_motoricus")
    e.kette(treffer_t, e.setze("phextempel_bolt_trap_known"), summe, gesamt, jeder)
    treffer = jeder.each
    for _ in range(2):
        treffer = e.kette(treffer >> e.zaehler("tmp_bolt_sum", "1W6+6", op="set"), e.zaehler("tmp_bolt_total", "tmp_bolt_sum"),
                          e.le("-tmp_bolt_sum", ziel="ref", ref=jeder))
    schwer = e.wenn(C.zaehler("tmp_bolt_total", ">", "19*party_size"))
    jeder.after >> schwer
    schwer.true >> e.text("PT30")

    e = d.ereignis("PT8", "Umkehrfelder", wo="Feldwechsel auf (31,29), (33,29) oder (35,26)")
    e.start() >> e.blick("turn", 2)

    e = d.ereignis("PT9", "Wirbel", wo="Feldwechsel auf (21,28), außer mit Blick nach Norden")
    # Wirbel: Geräusch 0x95, Drehung der Ansicht, noch einmal 0x95, Blick W4 − 1, Sprung
    e.kette(e.start(), e.ton(0x95), e.drehen(), e.ton(0x95), e.reise("PHEXTEMP", 23, 30), e.blick("random"))

    e = d.ereignis("PT10", "Die Statue: Hensger und die Geweihten", wo="Feldwechsel auf (26,3), einmalig (`phextempel_statue_scene_seen`)",
                   notiz="Zwischensequenz mit Sprachausgabe. Kampf: `game_next_fight_mode` := 4, Kampf 165; danach unabhängig vom Ausgang `tiefhusen_hensger_hostile` := 1 (Hensger feindlich → TH12). "
                         "③: Götterstimmung aller Götter −20, Phex zusätzlich −15. Immer: `tiefhusen_hensger_trigger_disabled` := 1, `phextempel_statue_scene_seen` := 1.")
    st = e.start()
    w = e.wenn(C.flag("phextempel_statue_scene_seen", False))
    st >> w
    # Drei Sätze nacheinander, erst der letzte mit Sprache
    erste = e.text("PT5")
    t = e.text("PT7", stimme=("SPEECHCD", 1028 - 1000))
    e.kette(erste, e.text("PT6"), t)
    # A97 (Z-14): Hensger mit Respondami befragen – er hat die Gruppe nicht verraten, es war eine Prüfung
    m = e.mc("PT8", "PT9", "PT10", *G.wahrheit_optionen(resp_merker="phextempel_hensger_respondami", ziel="Hensger"))
    hensger = e.text(eigen=HENSGER_WARTET)
    hensger >> m
    m.o4 >> G.respondami(e, hensger, "Hensger", HENSGER_FRAGEN, "phextempel_hensger_respondami", 15)
    immer = e.setze("tiefhusen_hensger_trigger_disabled")
    immer >> e.setze("phextempel_statue_scene_seen")
    # Zu Beginn der Szene startet die Musik 0x0e (SEQUENCE); sie läuft bis zum nächsten Kartenwechsel
    # Bildfüllend mit den drei Geweihten (PHEXFIN.BOB), die Texte darunter
    w.true >> e.musik(0x0E) >> e.grosses_bild("PHEXFIN.BOB") >> erste
    t >> m
    kampf = e.zaehler("game_next_fight_mode", 4, op="set")
    k = e.kampf(165, param=1)
    e.kette(kampf, k)
    for port in ("won", "fled", "lost"):
        k.port(port) >> e.setze("tiefhusen_hensger_hostile") >> immer
    m.o1 >> kampf
    # Jeder Satz der Auflösung ist ein eigenes Bild mit seiner Sprachprobe (PHEXFI02–15 = SPEECHCD 29–42)
    sätze = [e.text(f"PT{i}", stimme=("SPEECHCD", 29 + i - 12)) for i in range(12, 26)]
    e.kette(*sätze)
    aufloesung = sätze[0]
    m2 = e.mc("PT26", "PT27")
    sätze[-1] >> m2
    m2.o1 >> immer
    m2.o2 >> kampf
    m.o2 >> aufloesung
    m.o3 >> e.text("PT11") >> e.gott("all", -20) >> e.gott(9, -15) >> aufloesung

    e = d.ereignis("PT11", "Verborgener Durchgang (29–31,11)", wo="Feldwechsel auf (37,12) oder (37,13)")
    e.kette(e.start(), *[e.karte(x, 11, "tile", "0x33") for x in (29, 30, 31)])

    vier = lambda e: e.wenn(C.flag("phextempel_fight_26_29_won"), C.flag("phextempel_fight_27_30_won"), C.flag("phextempel_fight_28_29_won"), C.flag("phextempel_fight_27_28_won"))

    def durchgang(e):
        w = vier(e)
        w.true >> e.karte(27, 26, "tile", "0x12") >> e.ton(0x9F) >> e.setze("phextempel_passage_27_26_open")
        return w

    for nr, (felder, merker, gruppen) in enumerate((
            ("(14,29)", "phextempel_fight_14_29_won", [(8, 2), (45, 3, 1, 5)]), ("(9,31)", "phextempel_fight_9_31_won", [(45, 2)]), ("(2,30)", "phextempel_fight_2_30_won", [(8, 2), (45, 1), (45, 3, 0, 5)]),
            ("(10,14)", "phextempel_fight_10_14_won", [(57, 2)]), ("(10,10)", "phextempel_fight_10_10_won", [(57, 2)]), ("(2,14)", "phextempel_fight_2_14_won", [(33, 2), (45, 2)]),
            ("(28,13)", "phextempel_fight_28_13_won", [(57, 3), (58, 1)]), ("(21,1)", "phextempel_fight_21_1_won", [(57, 3), (58, 3), (59, 1, 1)]), ("(18,20)", "phextempel_fight_18_20_won", [(116, 2), (45, 2)]),
            ("(26,29)", "phextempel_fight_26_29_won", [(116, 2), (93, 1)]), ("(27,30)", "phextempel_fight_27_30_won", [(116, 2), (93, 1)]), ("(28,29)", "phextempel_fight_28_29_won", [(116, 2), (93, 1)]),
            ("(27,28)", "phextempel_fight_27_28_won", [(116, 2), (93, 1)])), 1):
        kampffeld(d, f"PT12-{nr}", felder, merker, gruppen, nachher=durchgang if merker in ("phextempel_fight_26_29_won", "phextempel_fight_27_30_won", "phextempel_fight_28_29_won", "phextempel_fight_27_28_won") else None)

    e = d.ereignis("PT14", "Türen", wo="Blick auf eine Tür (Objektcode 1): (3,30) Tür 13, (14,28) Tür 12, (7,3) Tür 17, (18,12) Tür 16, (20,13) Tür 15 – Godot übergibt die Nummer (tmp_tuer)", notiz="Tür 16 nur mit Schlüssel (blau), Item 308 (PT18). Geöffnet: Kachel := 0x2d (13), 0x2c (12), 0x2f (17 und 16), 0x2e (15).")
    st = e.start()
    vorige = None
    for nr, (x, y), kachel in ((13, (3, 30), 0x2D), (12, (14, 28), 0x2C), (17, (7, 3), 0x2F), (16, (18, 12), 0x2F), (15, (20, 13), 0x2E)):
        w = e.wenn(C.zaehler("tmp_tuer", "==", nr))
        if vorige is None:
            st >> w
        else:
            vorige.false >> w
        w.true >> tuer(e, nr, kachel, x, y)
        vorige = w

    e = d.ereignis("PT15", "Truhe 8 bei der Statue", wo="Blick auf die Truhe (8,25) (Objektcode 2); den Kampf löst auch PT15-Statue aus")
    st = e.start()
    w = e.wenn(C.flag("phextempel_priests_at_chest_8_defeated", False))
    st >> w
    k = e.kampf171((58, 4), (58, 2, 1), (59, 1, 1, 5))
    w.true >> k
    t8 = truhe(e, 8)
    k.won >> e.setze("phextempel_priests_at_chest_8_defeated") >> t8
    w.false >> t8

    # auch wer an der Truhe vorbeigeht, trifft auf die Priester (ohne die Truhe zu öffnen)
    e = d.ereignis("PT15-Statue", "Priester an der Statue", wo="Feldwechsel auf (7,25), (8,25) oder (9,25), bis zum Sieg (`phextempel_priests_at_chest_8_defeated`)")
    st = e.start()
    w = e.wenn(C.flag("phextempel_priests_at_chest_8_defeated", False))
    st >> w
    k = e.kampf171((58, 4), (58, 2, 1), (59, 1, 2, 5))
    w.true >> k
    k.won >> e.setze("phextempel_priests_at_chest_8_defeated")

    e = d.ereignis("PT16", "Truhe 48: Phexenhelm und Phexenschild", wo="Blick auf die Truhe (26,19), solange `phextempel_poltergeist_state` = 0",
                   notiz="Truhe 48 ist unverschlossen. Fehlt danach eines der Stücke: `phextempel_poltergeist_state` := 1, Poltergeist auf (26,17), Geräusch 0xa0, Zähler `phextempel_poltergeist_timer` := 0. "
                         "„Geister bannen“ (Zauber 19) bei `phextempel_poltergeist_state` = 1 → 3 → vertrieben (2, PT16-Bann). Transversalis (31) blockiert (SPL292). Nach 2000 Takten (≈ 110 s, nur im Phex-Tempel) "
                         "holt der Poltergeist Helm (350) und Schild (351) zurück in Truhe 48, `phextempel_poltergeist_state` := 0 (PT16-Rückholung).")
    st = e.start()
    w = e.wenn(C.zaehler("phextempel_poltergeist_state", "==", 0))
    st >> w
    t48 = truhe(e, 48)
    w.true >> t48
    fehlt = e.wenn(C.behaelter("chest", 48, [350, 351], op="any_missing"))
    t48 >> fehlt
    a = e.held("random")
    b = e.held("first")
    fehlt.true >> a
    a >> b
    # `phextempel_poltergeist_state` := 1 lässt den Poltergeist auf (26,17) erscheinen (Feldobjekt Figure, tools/feldobjekte_godot.py)
    # Eingesperrte Gruppe: (Transversalis gesperrt, nur sie lässt die Uhr des Poltergeists laufen)
    e.kette(b, e.text("PT61", args=[a.held, b.held]), e.zaehler("phextempel_poltergeist_state", 1, op="set"), e.gruppenmerkmal("poltergeist"),
            e.ton(0xA0), e.zaehler("phextempel_poltergeist_timer", 0, op="set"))

    e = d.ereignis("PT16-Bann", "Poltergeist gebannt", wo="Zeitgeber, sobald `phextempel_poltergeist_state` = 3 (nach „Geister bannen“)",
                   notiz="Godot: Merkerauslöser auf `phextempel_poltergeist_state` = 3 (das Original prüft in jedem Takt).")
    st = e.start()
    st.d["clock"] = {"flag": "phextempel_poltergeist_state", "op": "==", "value": 3}
    # nur für die eingesperrte Gruppe im Phex-Tempel
    w = e.wenn(C.zaehler("phextempel_poltergeist_state", "==", 3), C.welt("location", "PHEXTEMP"), C.gruppenmerkmal("poltergeist"))
    st >> w
    # das Lachen des Poltergeists (Geräusch 0x4d) vor der Meldung
    w.true >> e.ton(0x4D) >> e.text("PT69", args=["{caster}"]) >> e.zaehler("phextempel_poltergeist_state", 2, op="set") >> e.gruppenmerkmal("poltergeist", False)

    e = d.ereignis("PT16-Rückholung", "Der Poltergeist holt Helm und Schild zurück", wo="Zeitgeber: `phextempel_poltergeist_timer` erreicht 2000 Takte, solange `phextempel_poltergeist_state` = 1 und die eingesperrte Gruppe im Phex-Tempel ist",
                   notiz="Godot: Zeitauslöser jede Spielminute; eine Minute sind 90 Takte (1 Takt = 2/3 s), also `phextempel_poltergeist_timer` + 90, ab 2000 die Rückholung "
                         "(≈ 22 Spielminuten). Original-Fehler (behoben, F55; Forum B-29): das Original nimmt die Stücke nur der "
                         "aktiven Gruppe ab, legt aber immer einen neuen Helm und Schild in Truhe 48 – über eine geteilte Gruppe "
                         "lassen sie sich so vervielfachen. Im Port kommt nur in die Truhe, was der Poltergeist wirklich abnimmt.")
    st = e.start()
    st.d["clock"] = {"every_minutes": 1}
    aktiv = e.wenn(C.zaehler("phextempel_poltergeist_state", "==", 1), C.welt("location", "PHEXTEMP"), C.gruppenmerkmal("poltergeist"))
    takte = e.zaehler("phextempel_poltergeist_timer", 90)
    voll = e.wenn(C.zaehler("phextempel_poltergeist_timer", ">=", 2000))
    e.kette(st, aktiv)
    aktiv.true >> takte >> voll
    helm = e.wenn(C.item(350))
    # Grollen (Geräusch 0x87) zur Meldung, wenn der Poltergeist die Stücke holt
    voll.true >> e.ton(0x87) >> helm
    schild_a = e.wenn(C.item(351))
    schild_b = e.wenn(C.item(351))
    helm.true >> schild_a
    helm.false >> schild_b
    zurueck = e.zuruecklegen(350, "chest", 48)
    zurueck >> e.zuruecklegen(351, "chest", 48) >> e.zaehler("phextempel_poltergeist_state", 0, op="set") >> e.gruppenmerkmal("poltergeist", False)
    # Trägt derselbe Held beide? Der erste Held mit dem Helm, dann der Schild bei ihm
    helmtraeger = e.held("first", traegt={"items": [350]})
    beide = e.wenn(C.item(351, held=helmtraeger))
    schild_a.true >> helmtraeger
    helmtraeger >> beide
    helmtraeger.none >> beide
    beide.true >> e.text("PT63", args=["{holder:350}"]) >> zurueck
    beide.false >> e.text("PT62", args=["{holder:350}", "{holder:351}"]) >> zurueck
    schild_a.false >> e.text("PT64", args=["{holder:350}"]) >> zurueck
    schild_b.true >> e.text("PT65", args=["{holder:351}"]) >> zurueck
    schild_b.false >> e.text("PT66") >> zurueck

    e = d.ereignis("PT17", "Skelette", wo="Blick auf Objekt 0x66 (Skelette (1,9) und (5,9))")
    st = e.start()
    t = e.text("PT31")
    z = e.zufall(30)
    st >> t
    h = e.held("best", nach=("negative", "necrophobia"))
    z.b1 >> h
    h >> e.text("PT32", args=[h.held, P(h, "er"), P(h, "er")]) >> e.le("-1W6", ziel="ref", ref=h)
    # A121: beim ersten Blick kriechen Gruftasseln aus den Gerippen, bis zum Sieg; der Schreck (30 %) kommt danach wie gewohnt
    neu = G.neue_tiere(e, C.flag("phextempel_crypt_lice_defeated", False))
    t >> neu
    neu.false >> z
    k = e.kampf171((GRUFTASSEL, 3))
    neu.true >> e.text(eigen=ASSELN["auftakt"]) >> k
    k.won >> e.setze("phextempel_crypt_lice_defeated") >> e.text(eigen=ASSELN["sieg"])
    k.fled >> e.text(eigen=ASSELN["flucht"])

    e = d.ereignis("PT18", "Hinterhalt der Skelettkrieger", wo="Blick auf Objekt 0x67 (Boron-Statue (3,10)), bis zum Sieg (`phextempel_ambush_defeated`)")
    st = e.start()
    w = e.wenn(C.flag("phextempel_ambush_defeated", False))
    st >> w
    h = e.held("first")
    k = e.kampf171((93, 4))
    w.true >> h
    h >> e.text("PT33", args=[h.held]) >> k
    k.won >> e.text("PT41") >> e.setze("phextempel_ambush_defeated") >> e.item(308)

    for feld, zuschlag, kachel, ap, text, bed, fehl, nachfehl in (
            ((6, 26), 15, 0x33, 1, "PT28", None, None, None), ((4, 2), 20, 0x32, 2, "PT52", "phextempel_memory_game_solved", "phextempel_secret_door_4_2_found_locked", "PT56"),
            ((4, 24), 10, 0x33, 1, "PT52", None, None, None), ((7, 13), 15, 0x32, 1, "PT52", "phextempel_riddle_plate_solved", "phextempel_secret_door_7_13_found_locked", "PT56"),
            ((21, 2), 15, 0x32, 1, "PT52", None, None, None), ((26, 8), 20, 0x32, 2, "PT52", None, None, None),
            ((12, 23), 20, 0x32, 2, "PT51", None, None, None)):
        geheimtuer(d, f"PT19-{feld[0]}-{feld[1]}", feld, zuschlag, kachel, ap, text, bed, fehl, nachfehl)
    e = d.ereignis("PT19-17-6", "Geheimtür (17,6)", wo="Blick auf das Geheimtür-Objekt auf (17,6)",
                   notiz="Lässt sich nie durch Suchen öffnen – nur über den Opferstock (PT21).")
    st = e.start()
    h = e.held("first")
    p = e.probe("skill", 51, mod=10, wer="ref", ref=h, knapp=True)
    st >> h
    h >> p
    p.success >> e.text("PT40", args=[h.held]) >> e.setze("phextempel_secret_door_17_6_found_locked")

    e = d.ereignis("PT20", "Kohlebecken", wo="Blick auf Objekt 0x69",
                   notiz="A97 (Z-10): Aeolitus bläst die Glut aus; darunter ein Opfer an Phex (3W6 Silbertaler), einmalig.")
    st = e.start()
    kalt = G.mehr_inhalt(e, C.flag("phextempel_brazier_emptied"))
    st >> kalt
    kalt.true >> e.text(eigen="Das Kohlebecken ist erkaltet. Nur noch graue Asche liegt darin.")
    t = e.text("PT44")
    kalt.false >> t
    kann = G.mehr_inhalt(e, G.zauber_kann(AEOLITUS))
    t >> kann
    m = e.mc("=Die Glut mit Aeolitus ausblasen", "=Weitergehen")
    kann.true >> m
    k, ok = G.zauber(e, AEOLITUS)
    m.o1 >> k
    silber = e.zaehler("tmp_silver_coins", "3W6", op="set")
    ok.true >> silber
    e.kette(silber, e.text(eigen=f"Ein Windstoß fährt in das Becken. Funken stieben auf, die Glut erlischt, und graue Asche "
                                 f"wirbelt durch den Raum. Als sie sich gelegt hat, schimmert es unter dem Rost: In einer "
                                 f"Vertiefung am Boden des Beckens liegt ein Lederbeutel mit Silbermünzen – ein Opfer an Phex, "
                                 f"das die Hitze vor gierigen Fingern schützen sollte. {{hero:{k.id}}} findet darin "
                                 f"{{calc:tmp_silver_coins}} Silbertaler."),
            e.geld("+tmp_silver_coins*10"), e.setze("phextempel_brazier_emptied"), e.ap(10, ziel="ref", ref=k))

    e = d.ereignis("PT21", "Opferstock des Phex", wo="Blick auf Objekt 0x6a (Opferstock (29,14))",
                   notiz="Jede Spende (n > 0) schaltet die Bolzenfalle ab (`phextempel_bolt_trap_disabled_by_donation` := 1). Summe aller Spenden `phextempel_donation_sum_ducats` > 50 D: Geheimtür (17,6) öffnet sich. "
                         "A54 aus (G20.3, Forum C-01): solange die Summe nicht reicht, nennt eine Inschrift am Rand der Schale die Schwelle.")
    st = e.start()
    t = e.text("PT34")
    m = e.mc("PT35", "PT36")
    st >> t
    # A54 (G20.3, Nutzerentscheidung 02.12.2026): modern ein Hinweis auf die Schwelle, solange die Tür zu ist
    hinweis = e.wenn(C.regel("phex_offering_no_hint", False), C.zaehler("phextempel_donation_sum_ducats", "<=", 50))
    t >> hinweis
    hinweis.true >> e.text(eigen=PT21_HINWEIS) >> m
    hinweis.false >> m
    z = e.zahl("tmp_spende", "PT45", min=0, max="money/100")
    m.o1 >> z
    null = e.wenn(C.zaehler("tmp_spende", ">", 0))
    z >> null
    summe = e.wenn(C.zaehler("phextempel_donation_sum_ducats", ">", 50))
    # A97: kennt die Gruppe die Worte der Schriftrolle (T-33), zählt die Spende doppelt; weiß der Beste in Götter/Kulte, wie
    # man Phex opfert (T-36), anderthalbfach
    gibt = e.zaehler("phextempel_donation_sum_ducats", "tmp_spende")
    klang = e.ton(0x47)
    null.true >> e.geld("-tmp_spende*100") >> klang
    phex_opfer(e, "tmp_spende", klang, gibt)
    e.kette(gibt, e.setze("phextempel_bolt_trap_disabled_by_donation"), summe)
    viel = e.held("random")
    summe.true >> viel
    e.kette(viel, e.text("PT39", args=[viel.held]), e.karte(17, 6, "tile", "0x13"), e.ton(0x9F))
    summe.false >> e.text("PT46")
    h = e.held("random")
    m.o2 >> h
    # danach der Wirbel (Feld 29 → (27,29)): Geräusch, Drehung, Geräusch, Sprung, Blick zufällig
    e.kette(h, e.text("PT37", "PT38", args=[h.held]), e.ton(0x47), e.zaehler("tmp_schaden", "2W6+2", op="set"), e.le("-tmp_schaden"),
            e.ton(0x95), e.drehen(), e.ton(0x95), e.reise("PHEXTEMP", 27, 29), e.blick("random"))

    e = d.ereignis("PT22", "Die Rätselplatte", wo="Blick auf Objekt 0x6b auf (16,14), solange `phextempel_riddle_plate_solved` = 0",
                   notiz="Richtig sind genau „NACHTS“, „BEI NACHT“ oder „NACHT“. Eingabe höchstens 9 Zeichen.")
    st = e.start()
    w = e.wenn(C.flag("phextempel_riddle_plate_solved", False))
    st >> w
    r = e.raetsel("PT53", antworten=["NACHT", "NACHTS", "BEI NACHT"], laenge=9)
    # A97 (EG-3, Nutzerentscheidung 22.12.2026): Klugheit steigern – der Klügste kommt auf den ersten Buchstaben und die Länge
    kopf = e.held("best", nach=("attribute", "cleverness"))
    offen = G.mehr_inhalt(e, C.flag("phextempel_riddle_plate_hint", False))
    w.true >> offen
    offen.false >> r
    offen.true >> kopf
    k_ein, kz, k_gut = G.steigern_helfen(e, G.KL_STEIGERN, kopf, KLUGHEIT["frage"], KLUGHEIT["misslungen"], r,
                                         antwort="=mit Klugheit steigern nachhelfen?", nein="=gleich antworten?")
    kopf >> k_ein
    kopf.none >> r
    e.kette(k_gut >> e.text(eigen=KLUGHEIT["gelungen"].format(held=kopf.held, zauberer=kz.held)), e.setze("phextempel_riddle_plate_hint"),
            e.ap(10, ziel="ref", ref=kz), r)
    r.correct >> e.text("PT54") >> e.setze("phextempel_riddle_plate_solved")
    falsch = e.text("PT55")
    r.wrong >> falsch
    r.cancelled >> falsch
    falsch >> e.kampf171((98, 4))

    e = d.ereignis("PT23", "Das Aufdeckspiel", wo="Blick auf Objekt 0x6b auf (3,11), solange `phextempel_memory_game_solved` = 0",
                   notiz="Bildschirmspiel (Godot-Szene locations/minigames/MemoryGame.tscn): 15 verdeckte Karten 5 × 3, zwölf Motive (3–14) je einmal und dreimal Motiv 2; "
                         "höchstens drei offen, eine vierte dreht die älteste um. Gelöst, sobald drei offene Karten Motiv 2 zeigen. ESC/Rechtsklick = aufgegeben (beliebig oft wiederholbar).")
    st = e.start()
    w = e.wenn(C.flag("phextempel_memory_game_solved", False))
    st >> w
    spiel = e.szene("res://locations/minigames/MemoryGame.tscn", "tmp_solved")
    w.true >> spiel
    geloest = e.wenn(C.zaehler("tmp_solved", "==", 1))
    spiel >> geloest
    h = e.held("first")
    geloest.true >> h
    e.kette(h, e.text("PT57", args=[h.held]), e.ton(0x5B), e.setze("phextempel_memory_game_solved"))
    h2 = e.held("first")
    geloest.false >> h2
    h2 >> e.text("PT58", args=[h2.held])

    e = d.ereignis("PT24", "Der Poltergeist versperrt den Weg", wo="Blick auf Objekt 0x6c (Modell PH_GHOST, Poltergeist auf (26,17))",
                   notiz="Nur „Geister bannen“ hilft (PT16).")
    st = e.start()
    h = e.held("first", typen=[7, 8, 9, 10, 11, 12])
    st >> h
    h >> e.text("PT67", args=[h.held])
    h.none >> e.text("PT68")

    e = d.ereignis("PT25", "Luken", wo="Blick auf Objekt 0x78: (30,3) Ausgang, jede andere Luke (Treppe (16,28)) verriegelt")
    st = e.start()
    w = e.wenn(C.feld("30,3"))
    st >> w
    e.kette(w.true >> e.reise("TIEFHUS", 20, 28, blick=2), e.ap(170))
    w.false >> e.text("PT59")

    e = d.ereignis("PT26", "Die Tafel", wo="Blick auf Objekt 0x79 (Tafeln (16,1), (19,15), (21,15), (10,19), (0,22))",
                   notiz="Anspielung auf Teil 1.")
    st = e.start()
    h = e.held("first")
    st >> h
    h >> e.text("PT60", args=[h.held])

    e = d.ereignis("PT27", "Schalterfeld (1,20)", wo="Feldwechsel auf (1,20)",
                   notiz="`phextempel_switch_field_toggle` wechselt 0 ↔ 1 – wird im Original nirgends gelesen (tot, F52). Mit A41 aus (Ergänzung, Nutzerentscheidung 21.11.2026) "
                         "entschärft das Feld die Fallgrube nebenan (PT4 (2,20)), solange sie noch nicht ausgelöst hat.")
    st = e.start()
    w = e.wenn(C.flag("phextempel_switch_field_toggle", False))
    st >> w
    entschaerfen = e.wenn(C.regel("phextempel_switch_inert", False), C.flag("phextempel_pit_triggered", False))
    w.true >> e.setze("phextempel_switch_field_toggle") >> entschaerfen
    w.false >> e.setze("phextempel_switch_field_toggle", False) >> entschaerfen
    e.kette(entschaerfen.true >> e.text(eigen=PT27_KLICK), e.setze("phextempel_pit_triggered"))
    return d


# ====================================================================== Sümpfe des Vergessens
GEMEIN = ("stadt_gemein.devt", "stadt")


def rantzen_feld(d, eid, feld, merker, band):
    """Sumpfrantzen-Kampf: n = min(6, Rest); der Rest (`suempfe_rantzen_remaining`) sinkt schon vor dem Kampf, auch bei Flucht."""
    e = d.ereignis(eid, f"Sumpfrantzen {feld}", wo=f"Feldwechsel auf {feld}; nur bis zum Sieg",
                   notiz="Gegnerzahl = min(6, Rest der Sumpfrantzen `suempfe_rantzen_remaining`, zu Spielbeginn 20); der Rest wird vor dem Kampf abgezogen – auch bei Flucht. "
                         "Rest 0: kein Kampf, das Feld bleibt offen.")
    st = e.start()
    w = e.wenn(C.flag(merker, False))
    st >> w
    n = e.zaehler("tmp_rantzen", "min(6, suempfe_rantzen_remaining)", op="set")
    w.true >> n
    gibt = e.wenn(C.zaehler("tmp_rantzen", ">", 0))
    e.kette(n, e.zaehler("suempfe_rantzen_remaining", "-tmp_rantzen", min=0), gibt)
    k = e.kampf171((81, "tmp_rantzen", band))
    gibt.true >> k
    k.won >> e.setze(merker)
    return e


# A97 (Z-05): Geister rufen im Sumpf des Vergessens
GEIST_FORT = "Ein kalter Hauch streicht vorüber, doch die Seele, die hier umging, hat Euch schon alles gesagt. Nichts zeigt sich mehr."
# A97 (SB-1): Selbstbeherrschung gegen die Totenangst an den Leichen; {held} = der Held mit der höchsten Totenangst
SU2_ANBLICK = ("Das Gesicht des Toten ist aufgedunsen und grau, Entengrütze klebt in seinem Haar, und aus dem halb offenen "
               "Mund kriecht ein schwarzer Käfer. {held} starrt auf die Leiche, und Ihr seht, wie alle Farbe aus {seinem} "
               "Gesicht weicht. {Seine} Hände beginnen zu zittern, {sein} Atem geht flach und schnell.")
SU2_STANDHAFT = ("Eine eisige Totenangst greift nach {held}. Für einen Herzschlag will {er} nur noch fort, fort von diesem "
                 "Ort, ganz gleich wohin. Doch {held} ballt die Fäuste, atmet tief durch und zwingt sich, den Blick nicht "
                 "abzuwenden. „Er ist tot“, murmelt {er}. „Er kann niemandem mehr etwas tun.“ Mit festem Schritt geht {er} weiter "
                 "über den Knüppeldamm.")
SU2_STANDHAFT_AP = 10
SU2_NACH_GEIST = ("Seit Ihr mit dem Geist des Ertrunkenen gesprochen habt, graut Euch nicht mehr vor den Toten im Moor. "
                  "Ihr murmelt ein kurzes Gebet an Boron und geht vorsichtig weiter.")
SU_GEIST_1 = ("Nebel steigt aus dem schwarzen Wasser und ballt sich zu einer Gestalt: ein Mann in triefendem Wams, das Haar "
              "voller Entengrütze, die Augen leer und weiß. „Vergessen … der Sumpf vergisst uns alle. Ihr seid die ersten, die "
              "nach mir rufen, seit das Moor mich nahm.“")
SU_GEIST_2 = ("„Hört mich an. Im Südosten liegt eine Truhe, beim alten Steg – ich wollte sie holen, als mich der Sumpf nahm. "
              "Doch traut dem Knüppeldamm dorthin nicht: Die Bohlen sind morsch, sie tragen Euch nur ein einziges Mal. Wer "
              "über sie geht, findet den Weg zurück zum Ausgang abgeschnitten. Sucht Euch vorher einen anderen Weg hinaus.“")
SU_GEIST_3 = ("„Nun hat mich doch jemand gehört … nun kann ich gehen.“ Die Gestalt lächelt, zum ersten Mal, und zerfließt im "
              "Nebel. Fortan fürchtet Ihr die Toten im Moor nicht mehr. (Jeder Held erhält 20 AP.)")
SU_GEIST_TAGEBUCH = ("Im Sumpf des Vergessens rief ich den Geist eines Ertrunkenen. Er warnte uns vor dem morschen Knüppeldamm "
                     "im Südosten, der nur einmal trägt und den Rückweg zum Ausgang abschneidet, und nannte uns eine Truhe "
                     "beim alten Steg dahinter.")
IRRLICHTER = ("Über dem Moor tanzen mit einem Mal bleiche Lichter, ein Dutzend oder mehr. Sie schweben über den Wasserlöchern, "
              "sammeln sich, zerstreuen sich wieder – und manche scheinen Euch zu winken. Wollt Ihr")
IRRLICHTER_ANSEHEN = ("Gebannt seht Ihr den Lichtern zu. Sie flackern blassgrün und bläulich, wie Kerzen hinter Nebelschleiern, "
                      "und locken immer tiefer ins Moor hinein, wo das Wasser schwarz und tief ist. Ihr bleibt besser auf dem "
                      "Pfad. Nach einer Weile verlöschen sie eines nach dem anderen.")
IRRLICHTER_WEITER = "Ihr wendet Euch ab. Hinter Euch flackern die Lichter noch eine Weile, dann sind sie verschwunden."


# A97 (Z-14): Sensibar bei den Echsenmenschen (SU-5) und der Hexe (SU-7)
ECHSEN_FRAGE = "Die Echsenmenschen mustern Euch schweigend, die gelben Augen unbewegt. Wollt Ihr"
ECHSEN_GEFUEHL = "Hinter den starren Gesichtern liegt Angst – große Angst. Doch sie gilt nicht Euch."
ECHSEN_DEUTUNG = ("{held} folgt den Blicken der Echsen: Immer wieder gehen sie nach Osten, über das Moor, und jedes Mal "
                  "wächst die Angst. Dort draußen lauert etwas, das dieses Dorf in Atem hält – etwas Großes.")
ECHSEN_TAGEBUCH = ("Die Echsenmenschen von Ansvell fürchten sich vor etwas im Osten des Sumpfes. Was immer dort lauert, es muss "
                   "groß und gefährlich sein.")
HEXE_FRAGE = "Hinter dem Fenster der Hütte bewegt sich ein Schatten. Wollt Ihr"
HEXE_GEFUEHL = ("Hinter der Tür spürt Ihr Freundlichkeit, ja Neugier auf Euch – doch darunter lauert Zorn, ein alter, "
                "brennender Zorn.")
HEXE_DEUTUNG = ("{held} lauscht in die Gefühle hinein: Der Zorn wird heiß, sobald Ihr an die Tiere des Sumpfes denkt, an die "
                "Rantzen und Kröten. Wer ihren Tieren schadet, den trifft ihr Zorn – das sollte man sich merken.")
HEXE_TAGEBUCH = ("Die Alte im Sumpf hängt an ihren Tieren, vor allem an den Sumpfrantzen. Wer ihnen schadet, bekommt ihren "
                 "Zorn zu spüren. Besser keine Rantzen töten!")


# A97 (FZ-1): die Lore bremsen (B4-4)
LORE_GEBREMST = ("{held} packt den rostigen Hebel mit beiden Händen, stemmt die Füße gegen die Wand und zieht. Funken sprühen, die Räder "
                 "schreien auf, und ein Geruch nach verbranntem Fett zieht durch den Stollen. Die Lore wird langsamer, noch "
                 "langsamer und bleibt schließlich stehen, als hätte sie nie etwas anderes vorgehabt.\n{held} steigt aus, klopft "
                 "sich den Staub von den Ärmeln und will gerade etwas sagen, da knackt der Hebel. Führerlos setzt die Lore ihre "
                 "Reise fort.")
LORE_HEBEL = ("{held} packt den rostigen Hebel und zieht mit aller Kraft. Es gibt einen Ruck, und der Hebel ist da, wo {er} ihn haben wollte: "
              "in der Hand. Der Rest der Bremse ist noch in der Lore. Beide sind jetzt schneller als vorher.")

# A97 (AS-2, Nutzerentscheidung 22.12.2026): die Stele der Echsen – der Drache, den sie einst verehrten (Arkandor, ungenannt)
STELE_FELD = [15, 18]
STELE_GESEHEN = "suempfe_dragon_stele_seen"
STELE_GELESEN = "suempfe_dragon_stele_read"
STELE_AP = 30
STELE = {
    "auftakt": "Neben dem Knüppeldamm ragt ein Stein aus dem schwarzen Wasser, doppelt mannshoch und so schief, als wäre er müde. Zuerst haltet "
               "Ihr ihn für einen toten Baum. Doch Bäume haben keine Schuppen. Unter Algen und Schlick ist jede Handbreit "
               "der Säule behauen: Zeichen wie Krallenspuren, dicht an dicht, dazwischen Bilder. Ihr schabt den Schlamm "
               "herunter, und mit jedem Stück, das zum Vorschein kommt, werdet Ihr leiser.",
    "bilder": "Ganz unten knien Echsenmenschen, Hunderte, die Stirn im Wasser. Sie tragen Körbe voller Fische, Schmuck und Dinge, von denen "
              "Ihr hofft, dass es auch Fische sind. Weiter oben öffnet sich im Stein ein Spalt, und aus dem Spalt schiebt sich "
              "ein Kopf, größer als alle Hütten, die der Bildhauer danebengesetzt hat: gehörnt, geschuppt, mit Augen, in denen noch "
              "Splitter von gelbem Glas stecken. Dahinter windet sich ein Leib um die ganze Säule, dreimal herum, mit "
              "verkümmerten Schwingen und Klauen, die sich in den Fels graben.\nEin Drache. Was auch immer hier geschrieben steht, "
              "das Bild braucht keine Übersetzung: In dieser Gegend hat einmal einer gehaust, und die Echsen haben ihn gekannt. "
              "Seltsam ist nur eines. An jeder Stelle, an der dasselbe Zeichen gestanden haben muss, ist der Stein tief "
              "ausgemeißelt. Jemand hat sich große Mühe gegeben, ein bestimmtes Wort loszuwerden.",
    "gelesen": "{held} geht langsam um die Säule herum, watet dabei bis zu den Knien ins Wasser und bemerkt es nicht einmal. „Es ist ein sehr altes "
               "Rssahh“, flüstert {er}. „Vieles verstehe ich nicht. Aber manches …“ Dann liest {er} vor, Bruchstück für "
               "Bruchstück:\n„… ehe die Warmblüter kamen, ehe das Wasser schwarz war, lag er unter dem Stein, und der Stein war warm … "
               "Erster der Geschuppten, Vater der Tiefe … wir brachten ihm das Gold der Berge, und er gab uns die Jahre …“",
    "gelesen_2": "Weiter oben werden die Zeichen flacher und hastiger, als hätte eine andere Klaue sie gesetzt.\n„… da kam eine Stimme aus dem "
                 "Dunkel, die hatte keinen Namen. Sie sprach zu ihm in der Nacht, und er hörte ihr zu … nahm unsere Gaben nicht "
                 "mehr. Er nahm uns … Er dient. Er, dem gedient wurde, dient … Darum schlagen wir seinen Namen aus dem Stein, auf dass er "
                 "sei wie sein Herr …“\nDie letzte Zeile steht dicht unter dem gehörnten Kopf. {held} liest sie zweimal, ehe {er} "
                 "sie ausspricht: „Er ist nicht tot. Er schläft nur dort, wo es tiefer ist.“\nIrgendwo im Moor steigt eine Blase auf "
                 "und zerplatzt. Ihr beschließt, dass das nur Sumpfgas war.",
    "nicht": "{held} geht um die Säule herum, erst links, dann rechts, und legt schließlich den Kopf so schief, wie der Stein steht. Es hilft nicht. "
             "„Das hier könnte ‚Vater‘ heißen“, sagt {er}. „Oder ‚Fisch‘. Im Echsischen liegt das offenbar nah beieinander.“ Mehr "
             "geben die Zeichen nicht preis. Aber das Bild habt Ihr alle gesehen, und auf dem Weg weiter schaut Ihr öfter als nötig "
             "auf den Boden unter Euren Füßen.",
    "tagebuch": "Im Sumpf, neben dem Knüppeldamm, steht eine alte Säule der Echsen. Sie zeigt einen gewaltigen Drachen, vor dem die Echsen knien. "
                "Es muss hier einmal einer gehaust haben, vielleicht haust er noch.",
    "tagebuch_gelesen": "Die Stele der Echsen im Sumpf erzählt von einem Drachen, den sie einst als „Erster der Geschuppten“ verehrten. Dann "
                        "folgte er einer Stimme ohne Namen, und die Echsen schlugen seinen Namen aus dem Stein. „Er ist nicht tot. Er "
                        "schläft nur dort, wo es tiefer ist.“ Vielleicht wissen die Echsen, die heute hier leben, mehr darüber.",
}


def stele(d):
    e = d.ereignis("SU-Stele", "A97: Die Stele der Echsen (Alte Sprachen)",
                   wo="Feldwechsel auf (15,18), am Knüppeldamm südlich von Ansvell, einmalig (`suempfe_dragon_stele_seen`)",
                   notiz="AS-2 (Nutzerentscheidung 22.12.2026): Auch ohne Probe ist klar, dass hier ein Drache gehaust hat. Alte Sprachen +4 des "
                         "Besten: die Geschichte in Bruchstücken, 30 AP für den Leser, Merker `suempfe_dragon_stele_read` – dann "
                         "bestätigt der Häuptling im Dankgespräch (SWAMP Z9), dass der Drache noch lebt. Gemeint ist Arkandor (FN3-4); "
                         "sein Name steht nirgends, weil er die Lösung der Namensstatue ist.")
    st = e.start()
    mi = G.mehr_inhalt(e, C.flag(STELE_GESEHEN, False))
    st >> mi
    h = e.held("best", nach=("skill", 33))
    pr = e.probe("skill", 33, mod=4, wer="ref", ref=h)
    e.kette(mi.true >> e.setze(STELE_GESEHEN), e.text(eigen=STELE["auftakt"]), e.text(eigen=STELE["bilder"]), h, pr)
    namen = dict(held=h.held, er=P(h, "er"))
    e.kette(pr.success >> e.text(eigen=STELE["gelesen"].format(**namen)), e.text(eigen=STELE["gelesen_2"].format(**namen)),
            e.setze(STELE_GELESEN), e.ap(STELE_AP, ziel="ref", ref=h), e.tagebuch(eigen=STELE["tagebuch_gelesen"]), e.minuten(20))
    e.kette(pr.fail >> e.text(eigen=STELE["nicht"].format(**namen)), e.tagebuch(eigen=STELE["tagebuch"]), e.minuten(20))


def suempfe():
    d = Datei("dungeon_suempfe", "static", kuerzel=DUNGEON, prefix="suempfe", doku=DOKU + " §6")

    e = d.ereignis("SU-0", "NPC-Begleiter bleiben zurück", wo="Betreten des Sumpfs (Dungeon 4 wird aufgebaut)",
                   notiz="Jeder NPC-Begleiter außer Agdan Dragenfeld (NPC 5, Sumpfrantze) verlässt die Gruppe.")
    st = e.start()
    npc = e.held("first", nur_npc=True, ohne_npc=["agdan"])
    st >> npc
    npc >> e.text("NA19", args=[npc.held, f"{{hero:{npc.id}:er}}", f"{{hero:{npc.id}:er}}"]) >> e.npc("hero_leave", ref=npc)
    unfit = e.wenn(C.npc("any", zustand="unavailable", ausser=["agdan"]))
    npc.none >> unfit
    unfit.true >> e.text("NA22", args=["{npc_first}", "{npc_first}"]) >> e.npc("leave", "any", ausser=["agdan"])

    for feld, punkt in (((41, 31), 0x2C), ((0, 6), 0x2D), ((47, 6), 0x61), ((35, 0), 0x77), ((24, 31), 0x84), ((3, 31), 0x85), ((0, 16), 0x86)):
        e = d.ereignis(f"SU-1-{feld[0]}-{feld[1]}", f"Ausgang {feld}", wo=f"Blick auf den Ausgang {feld} (Objektcode 0x69, N_EXIT1–3)",
                       notiz=f"Ja: Sumpf verlassen, die Gruppe steht im Reiseteil am Ortspunkt 0x{punkt:02x}. Nein: umdrehen.")
        t, m = e.janein("NA21")
        e.start() >> t
        m.o1 >> e.engine("exit_dungeon", punkt)
        m.o2 >> e.blick("turn", 2)

    e = d.ereignis("SU-2", "Leichen im Wasser", wo="Blick auf eine Leiche (Objektcode 0x64, N_CORPSE): (46,2), (32,21), (10,30)",
                   notiz="Die linke Hand verliert den ganzen Stapel – außer persönlichen Gegenständen und Item 255/256. "
                         "A97 (Z-05): Nach dem Geist des Ertrunkenen (SU-Geist) graut niemandem mehr vor den Leichen – keine Totenangst, kein Verlust.")
    st = e.start()
    h = e.held("random")
    z = e.zufall(50)
    geist = G.mehr_inhalt(e, C.flag("suempfe_ghost_met"))
    e.kette(st, h, e.text("NA2", args=[h.held]), geist)
    geist.false >> z
    geist.true >> e.text(eigen=SU2_NACH_GEIST)
    opfer = e.held("best", nach=("negative", "necrophobia"))
    z.b1 >> opfer
    weg = e.wirkung("item_destroy", ziel="ref", ref=opfer, slot="left_hand", chance=20, keep_personal=True, keep_items=[255, 256])
    sturz = e.text("NA3", args=[opfer.held, P(opfer, "er"), P(opfer, "ihn")])
    e.kette(sturz, e.le("-1W6", ziel="ref", ref=opfer), weg)
    # A97 (SB-1, Nutzerentscheidung 18.12.2026): Selbstbeherrschung +2 gegen die Totenangst; gelungen kein Sturz, 10 AP (einmal)
    beherrscht = G.mehr_inhalt(e)
    opfer >> beherrscht
    beherrscht.false >> sturz
    sb = e.probe("skill", G.SELBSTBEHERRSCHUNG, mod=2, wer="ref", ref=opfer)
    beherrscht.true >> e.text(eigen=SU2_ANBLICK.format(held=opfer.held, sein=P(opfer, "sein"), seinem=P(opfer, "seinem"),
                                                     Seine=P(opfer, "Seine"))) >> sb
    sb.fail >> sturz
    ap_ein, _ = G.einmal_ap(e, "suempfe_corpse_composure_ap", SU2_STANDHAFT_AP, ref=opfer)
    sb.success >> e.text(eigen=SU2_STANDHAFT.format(held=opfer.held, er=P(opfer, "er"))) >> ap_ein

    e = d.ereignis("SU-3-45-29", "Einbeeren", wo="Feldwechsel auf (45,29), einmalig (`suempfe_einbeeren_harvested`)")
    st = e.start()
    w = e.wenn(C.flag("suempfe_einbeeren_harvested", False))
    st >> w
    h = e.held("best", nach=("skill", 29))
    e.kette(w.true >> e.setze("suempfe_einbeeren_harvested"), h, e.text("NA0", args=[h.held]), e.item(60, 5))

    e = d.ereignis("SU-3-20-9", "Belmart", wo="Feldwechsel auf (20,9), bis gefunden (`suempfe_belmart_found`)")
    st = e.start()
    w = e.wenn(C.flag("suempfe_belmart_found", False))
    st >> w
    p = e.probe("skill", 29, mod=5, knapp=True)
    w.true >> p
    e.kette(p.success >> e.text("NA1", args=[p.held]), e.item(123), e.setze("suempfe_belmart_found"))

    e = d.ereignis("SU-3-2-15", "Gulmond", wo="Feldwechsel auf (2,15), einmalig (`suempfe_gulmond_harvested`)")
    st = e.start()
    w = e.wenn(C.flag("suempfe_gulmond_harvested", False))
    st >> w
    e.kette(w.true >> e.setze("suempfe_gulmond_harvested"), e.text("NA6"), e.item(63))

    for feld, merker in (((12, 25), "suempfe_snake_field_12_25_entered"), ((24, 23), "suempfe_snake_field_24_23_entered"), ((33, 26), "suempfe_snake_field_33_26_entered"), ((36, 25), "suempfe_snake_field_36_25_entered")):
        e = d.ereignis(f"SU-4-{feld[0]}-{feld[1]}", f"Kvillottern {feld}", wo=f"Feldwechsel auf {feld}",
                       notiz="Beim ersten Betreten immer, danach mit 15 %. Biss: W100 > 50 → Gift 7 (Lotos), sonst W4 LE.")
        st = e.start()
        erst = e.wenn(C.flag(merker, False))
        st >> erst
        h = e.held("first")
        erst.true >> e.setze(merker) >> h
        z = e.zufall(15)
        erst.false >> z
        z.b1 >> h
        p = e.probe("skill", 51, mod=3, wer="ref", ref=h, knapp=True)
        h >> p
        p.success >> e.text("NA4", args=[h.held])
        biss = e.zufall(50)
        p.fail >> e.text("NA5", args=[h.held]) >> biss
        biss.b1 >> e.le("-1W4", ziel="ref", ref=h)
        biss.port("else") >> e.zustand("lotus_poison", ziel="ref", ref=h)

    stele(d)
    e = d.ereignis("SU-5", "Das Echsendorf Ansvell", wo="Feldwechsel auf (15,16)",
                   notiz="Gespräch SWAMP.TLK Partner 0 (Echsenmensch, Bild HEADS 168). Zustandsskripte (Gesprächskomponente): Z2 `suempfe_lizards_help_declined` := 1 (Hilfe abgelehnt), "
                         "Z5 `suempfe_lizards_insulted` := 1 (beleidigt), Z9 Themengespräch SWAMP2.TLK (Rückruf 46: Themen 6 und 0x11 Variante 1 nur bei `lowangen_order_castle_quest_state` = 2), danach +30 Min. und `suempfe_lizards_thanked` := 1. "
                         "Erster Besuch: Bild DIALOG.NVF 4 und NA7. Nach dem Sieg über das Untier erneut, bis das Dankgespräch geführt ist (`suempfe_lizards_thanked`). "
                         "A67 aus (G20.3, Forum B-19): auch nach Ablehnen oder Beleidigen, sobald das Untier tot ist.")
    st = e.start()
    gespraech = e.dialog("SWAMP.TLK#0")
    erst = e.wenn(C.flag("suempfe_lizard_village_visited", False))
    st >> erst
    na7 = e.text("NA7", bild=("DIALOG.NVF", 4))
    erst.true >> e.setze("suempfe_lizard_village_visited") >> na7
    # A97 (Z-14): vor dem ersten Gespräch Sensibar – die Echsen fürchten etwas im Osten (Hinweis auf das Untier)
    ein, aus = G.wahrheit_einschub(e, ECHSEN_FRAGE, "mit ihnen reden?", "den Echsenmenschen", sens=dict(
        gefuehl=ECHSEN_GEFUEHL, deutung=ECHSEN_DEUTUNG, merker="suempfe_lizards_sensibar", ap=15, tagebuch=ECHSEN_TAGEBUCH))
    na7 >> ein
    for x in aus:
        x >> gespraech
    nein = e.wenn(C.flag("suempfe_lizards_insulted"), C.flag("suempfe_lizards_help_declined"), oder=True)
    erst.false >> nein
    dank = e.wenn(C.flag("suempfe_monster_killed"), C.flag("suempfe_lizards_thanked", False))
    nein.false >> dank
    dank.true >> gespraech
    # A67 (G20.3, Nutzerentscheidung 02.12.2026): modern verzeiht das Dorf, sobald das Untier tot ist
    verziehen = e.wenn(C.regel("lizards_never_forgive", False), C.flag("suempfe_monster_killed"), C.flag("suempfe_lizards_thanked", False))
    nein.true >> verziehen
    verziehen.true >> gespraech

    e = d.ereignis("SU-6", "Das Untier", wo="Feldwechsel auf (28,16) oder (28,17)")
    st = e.start()
    w = e.wenn(C.flag("suempfe_lizard_village_visited"), C.flag("suempfe_monster_fight_won", False))
    st >> w
    k = e.kampf171((SCHLINGER, 1))
    # A121: wer dem Dorf Hilfe versprochen hat, bekommt selbst welche – zwei Achaz-Krieger kämpfen mit (`allies`)
    hilfe = G.neue_tiere(e, C.flag("suempfe_lizards_insulted", False), C.flag("suempfe_lizards_help_declined", False))
    w.true >> hilfe
    hilfe.false >> k
    k.won >> e.setze("suempfe_monster_killed") >> e.setze("suempfe_monster_fight_won")
    mit = e.kampf171((SCHLINGER, 1))
    mit.d["allies"] = [ACHAZ, ACHAZ]
    hilfe.true >> e.text(eigen=HELFER) >> mit
    mit.won >> e.setze("suempfe_monster_killed") >> e.setze("suempfe_monster_fight_won") >> e.text(eigen=HELFER_SIEG)

    # A121: der Schrein der Echsen in der Höhle des Untiers
    e = d.ereignis("SU-Schrein", "A121: Der versunkene Schrein", wo="Feldwechsel auf (24,15–17), sobald das Untier tot ist, bis es ein Ende gefunden hat (`suempfe_shrine_done`)",
                   notiz="Drei Achaz-Krieger (207). Grüßen: Alte Sprachen +3 des Besten, 20 AP, misslungen nichts (später erneut). Opfern: 10 Silbertaler, jeder Held 3W6 LE. "
                         "Schale nehmen: Kampf, die Achaz beginnen; Sieg 2 Edelsteine und 8 Dukaten, die Echsen gelten als beleidigt. Schon beleidigt: gleich Kampf oder Rückzug.")
    w = G.neue_tiere(e, C.flag("suempfe_monster_killed"), C.flag("suempfe_shrine_done", False))
    e.start() >> w
    boese = e.wenn(C.flag("suempfe_lizards_insulted"))
    frage = e.text(eigen=SCHREIN["frage"])
    m = e.mc("=sie in der Sprache der Echsen grüßen?", ("=zehn Silbertaler in die Schale legen?", C.geld(">=", 100)), "=die Schale an Euch nehmen?", "=weitergehen?")
    auftakt = e.text(eigen=SCHREIN["auftakt"])
    e.kette(w.true >> auftakt, boese)
    boese.false >> frage >> m
    gruss = e.probe("skill", 33, mod=3)
    m.o1 >> gruss
    gruss.success >> e.text(eigen=SCHREIN["gruss"].format(held=gruss.held, seinen=P(gruss, "seinen"), seinem=P(gruss, "seinem"), er=P(gruss, "er"))) >> e.ap(SCHREIN_AP) >> e.setze("suempfe_shrine_done")
    gruss.fail >> e.text(eigen=SCHREIN["missverstanden"].format(held=gruss.held, ihn=P(gruss, "ihn"), er=P(gruss, "er")))
    m.o2 >> e.geld("-100") >> e.text(eigen=SCHREIN["opfer"]) >> e.le("3W6") >> e.setze("suempfe_shrine_done")
    m.o4 >> e.text(eigen=SCHREIN["gehen"])
    raub = e.kampf171((ACHAZ, 3), param=1)
    m.o3 >> e.text(eigen=SCHREIN["raub"]) >> raub
    e.kette(raub.won >> e.setze("suempfe_shrine_done"), e.setze("suempfe_lizards_insulted"), e.text(eigen=SCHREIN["sieg"]), e.item(320, 2), e.geld("+800"))
    rache = e.kampf171((ACHAZ, 3))
    mb = e.mc("=Euch zurückziehen?", "=kämpfen?")
    boese.true >> e.text(eigen=SCHREIN["feinde"]) >> mb
    mb.o1 >> e.text(eigen=SCHREIN["gehen"])
    mb.o2 >> rache
    rache.won >> e.setze("suempfe_shrine_done") >> e.text(eigen=SCHREIN["sieg_feinde"])
    for k in (raub, rache):
        k.fled >> e.text(eigen=SCHREIN["flucht"])

    e = d.ereignis("SU-7", "Das Hexenhaus", wo="Blick auf das Haus (1,27) (Objektcode 0x67, N_WITCH)",
                   notiz="Gespräch SWAMP.TLK Partner 1 (alte Frau, Bild HEADS 215). Einstieg: `lowangen_order_castle_quest_state` < 2 → Z7 (keine Reaktion, T24); `suempfe_witch_quest_state` = 0 → Z1; `suempfe_witch_quest_state` = −1 → kein Gespräch; "
                         "sonst mit Item 337 Kristallkugel Z8, ohne Z7. Skripte (Gesprächskomponente): Z6 `suempfe_witch_quest_state` := 1; Z9 Kampf 169, Sieg `suempfe_witch_quest_state` := −1.")
    st = e.start()
    w = e.wenn(C.zaehler("suempfe_witch_quest_state", "!=", -1))
    st >> w
    hexe = e.dialog("SWAMP.TLK#1")
    # A97 (Z-14): vor dem Gespräch Sensibar (erst wenn sie mit der Gruppe redet: Ordensburg-Auftrag) – Zorn auf jeden,
    # der ihren Tieren schadet; Warnung vor dem Töten der Sumpfrantzen auch mit A75 DSA2
    redet = e.wenn(C.zaehler("lowangen_order_castle_quest_state", ">=", 2))
    w.true >> hexentee(e, redet)
    redet.false >> hexe
    ein, aus = G.wahrheit_einschub(e, HEXE_FRAGE, "an die Tür klopfen?", "der alten Frau", sens=dict(
        gefuehl=HEXE_GEFUEHL, deutung=HEXE_DEUTUNG, merker="suempfe_witch_sensibar", ap=15, tagebuch=HEXE_TAGEBUCH))
    redet.true >> ein
    for x in aus:
        x >> hexe
    # A75 modern (G21.1, Forum B-22): nach der friedlichen Übergabe ist die Hexe davongeflogen
    fort = e.wenn(C.flag("suempfe_witch_left"))
    w.false >> fort
    fort.true >> e.text(eigen=HUETTE_VERLASSEN)

    e = d.ereignis("SU-8", "Der Zaubererturm", wo="Blick auf den Turm (41,7) (Objektcode 0x68, N_TOWER)",
                   notiz="Kampf 0x495 ist ein Sonderkampf (≥ 0x493): die Wortwahl des Feuerelementars (KAMPF.md 16.5, Szene fight_1173). "
                         "Die Kristallkugel (Item 337) und das Noctrux-Dokument (336) sind Kampfbeute. "
                         "G20.3 (Forum C-12, Nutzerentscheidung 02.12.2026, ohne Schalter): vor dem Kampf eine Warnung mit der Wahl umzukehren; "
                         "die Hinweise auf die besänftigenden Worte stehen im Notizbuch (eigener Gegenstand 402) in Truhe 7 (godot/items/own/, tools/truhen_godot.py).")
    st = e.start()
    sieg = e.wenn(C.flag("suempfe_tower_fight_won"))
    st >> sieg
    sieg.true >> e.text("NA20")
    auftrag = e.wenn(C.zaehler("suempfe_witch_quest_state", "==", 0))
    sieg.false >> auftrag
    auftrag.true >> e.text("NA23")
    k = e.kampf(0x495, flucht=False)
    # G20.3 (C-12): die Gruppe ahnt, dass sie ohne Wissen über den Magier nicht lebend herauskommt
    warnung = e.text(eigen=TURM_WARNUNG)
    wahl = e.mc("=Ja", "=Nein")
    auftrag.false >> warnung
    warnung >> wahl
    wahl.o1 >> k
    # Kampfende: Beute (Kristallkugel 337, Noctrux-Dokument 336, kein Geld), 300 AP (aufgerundet verteilt),
    # Tagebuch FIGHT.LTX 100; Niederlage: die Helden verlieren ihre LE, das Spiel endet
    # (früher `k.won >> (a >> b >> c >> d)`: die Klammer liefert d, Beute, AP und Tagebuch hingen an nichts; G15.12)
    e.kette(k.won >> e.beute("suempfe_turm", [(337, 1), (336, 1)], dauerhaft=False), e.ap(300, verteilt="auf"),
            e._neu("diary", text_ref=[{"file": "FIGHT.LTX", "index": 100}]), e.setze("suempfe_tower_fight_won"))
    k.lost >> e.ende(spielende=True)

    e = d.ereignis("SU-9-1-29", "Kräutergarten", wo="Feldwechsel auf (1,29), solange der Beutesatz nicht leer ist")
    st = e.start()
    h = e.held("best", nach=("skill", 29))
    e.kette(st, h, e.text("NA8", args=[h.held]), e.spoil(3))
    e = d.ereignis("SU-9-11-30", "Karren", wo="Feldwechsel auf (11,30), solange der Beutesatz nicht leer ist")
    e.kette(e.start(), e.text("NA17"), e.spoil(2))

    # SU-10: Truhe 7 auf (43,28) ist ein Feldobjekt `Chest` (tools/truhen_godot.py); sie enthält u. a. das
    # Sumpfrantzendokument (Item 333, schaltet SU-13 frei).

    e = d.ereignis("SU-11", "Das verlassene Haus", wo="Blick auf das Haus (42,23) (Objektcode 0x66, N_HOUSE) – bei jedem Blick",
                   notiz="Port, A93 modern (Forum Teil F, beliebig oft 2 Zombies für AP): nur einmal; danach stürzt die Tür ein "
                         "(`suempfe_zombie_house_collapsed`) und es gibt keinen Kampf mehr.")
    st = e.start()
    oft = e.wenn(C.regel("zombie_house_repeatable"))
    st >> oft
    oft.true >> e.kampf171((115, 2))
    zu = e.wenn(C.flag("suempfe_zombie_house_collapsed"))
    oft.false >> zu
    zu.true >> e.text(eigen=SU11_EINGESTUERZT)
    kampf = e.kampf171((115, 2))
    zu.false >> kampf
    einsturz = e.setze("suempfe_zombie_house_collapsed")
    kampf.won >> einsturz
    kampf.fled >> einsturz
    einsturz >> e.text(eigen=SU11_EINSTURZ)

    e = d.ereignis("SU-12", "Die Hecke", wo="Feldwechsel auf (1,22), solange `suempfe_hedge_cut_through` = 0")
    st = e.start()
    w = e.wenn(C.flag("suempfe_hedge_cut_through", False))
    st >> w
    h = e.held("first")
    p = e.probe("skill", 51, mod=5, wer="ref", ref=h, knapp=True)
    w.true >> h
    h >> p
    e.kette(p.success >> e.text("NA18", args=[h.held]), e.karte(1, 23, "tile", "0xa"), e.setze("suempfe_hedge_cut_through"), e.stunden(1))

    e = d.ereignis("SU-13", "Das Rantzenfeld", wo="Feldwechsel auf (11,4)",
                   notiz="Nur mit Ordensburg-Auftrag (`lowangen_order_castle_quest_state` = 2) und gelesenem Sumpfrantzendokument (`suempfe_rantzen_field_unlocked`, Benutzen von Item 333 zeigt SCROLL1.AIF). "
                         "Pflanze 18 ist die gesuchte (Item 334), jede andere Item 335.")
    st = e.start()
    w = e.wenn(C.zaehler("lowangen_order_castle_quest_state", "==", 2), C.flag("suempfe_rantzen_field_unlocked"))
    st >> w
    t = e.text("NA9")
    m = e.mc("NA10", "NA11", "NA12")
    w.true >> t
    t >> m
    z1 = e.zahl("tmp_pflanze", "NA13", min=1, max=20)
    m.o1 >> z1
    z1 >> e.text("NA14")
    z2 = e.zahl("tmp_pflanze", "NA13", min=1, max=20)
    m.o2 >> z2
    echt = e.wenn(C.zaehler("tmp_pflanze", "==", 18))
    z2 >> e.text("NA15") >> echt
    rantze = e.wenn(C.item(326))
    echt.true >> rantze
    gefunden = e.item(334)
    rantze.true >> e.text("NA16") >> gefunden
    rantze.false >> gefunden
    echt.false >> e.item(335)

    for feld, merker, damm in (((39, 28), "suempfe_causeway_41_29_collapsed", (41, 29)), ((40, 29), "suempfe_causeway_41_30_collapsed", (41, 30))):
        e = d.ereignis(f"SU-14-{feld[0]}-{feld[1]}", f"Der Knüppeldamm bricht ein {damm}", wo=f"Feldwechsel auf {feld}, einmalig",
                       notiz="Das Dammstück wird Sumpfboden (Kachel 0x0f, Feldobjekt 4 = N_FLOOR5 ohne Bodenfläche) und ist nicht mehr betretbar – "
                             "der Rückweg zum Ausgang (41,31) ist damit dauerhaft abgeschnitten.")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        e.kette(w.true >> e.setze(merker), e.karte(damm[0], damm[1], "tile", "0xf"), e.karte(damm[0], damm[1], "blocked"))

    e = d.ereignis("SU-15", "Ins Wasser getreten", wo="Jeder Feldwechsel auf ein Wasserfeld (Kacheltyp 10), nach allen anderen Prüfungen",
                   notiz="Wie W1 in den Städten; Opfer verliert 1W20 LE.")
    e.start() >> e.sprung("W1", datei=GEMEIN)

    for feld, merker, gruppen in (
            ((1, 9), "suempfe_goblins_1_9_defeated", [(25, "1W6+2")]), ((4, 13), "suempfe_goblins_4_13_defeated", [(25, "1W6+2")]), ((18, 25), "suempfe_zombies_18_25_defeated", [(16, "1W6+2")]), ((45, 14), "suempfe_zombies_45_14_defeated", [(115, 2)]),
            ((9, 25), "suempfe_zombies_9_25_defeated", [(16, "1W6+2")]), ((32, 12), "suempfe_orcs_32_12_defeated", [(27, "1W4+2", 1)]), ((37, 16), "suempfe_orcs_37_16_defeated", [(72, 2)]), ((4, 19), "suempfe_orcs_4_19_defeated", [(27, "1W4+2", 1)]),
            ((6, 1), "suempfe_orcs_6_1_defeated", [(27, "1W4+2")]), ((20, 2), "suempfe_orcs_goblins_20_2_defeated", [(27, "1W6+2", 1), (25, "1W6+2")]), ((28, 2), "suempfe_orcs_zombies_28_2_defeated", [(27, "1W6+2", 1), (16, "1W6+2")])):
        kampffeld(d, f"SU-16-{feld[0]}-{feld[1]}", str(feld), merker, gruppen)
    for feld, merker, band in (((39, 27), "suempfe_rantzen_39_27_defeated", 1), ((20, 19), "suempfe_rantzen_20_19_defeated", 0), ((39, 1), "suempfe_rantzen_39_1_defeated", 1), ((4, 5), "suempfe_rantzen_4_5_defeated", 0), ((14, 22), "suempfe_rantzen_14_22_defeated", 1)):
        rantzen_feld(d, f"SU-17-{feld[0]}-{feld[1]}", str(feld), merker, band)

    # A97 (Z-05, Nutzerentscheidung 15.12.2026): der Geist eines Ertrunkenen
    e = d.ereignis("SU-Geist", "Der Geist des Ertrunkenen", wo="Geister rufen irgendwo im Sumpf (Zaubermenü, MagicDSA2) oder aus den Irrlichtern (SU-Irrlichter); einmalig",
                   notiz="Port, A97 modern (Z-05): Der Geist warnt vor dem Knüppeldamm (SU-14) und nennt die Truhe im Südosten "
                         "(SU-10); Tagebuch, jeder Held 20 AP. Danach entfällt die Totenangst an den Leichen (SU-2).")
    st = e.start()
    w = e.wenn(C.flag("suempfe_ghost_met", False))
    st >> w
    w.false >> e.text(eigen=GEIST_FORT)
    e.kette(w.true >> e.setze("suempfe_ghost_met"), e.text(eigen=SU_GEIST_1), e.text(eigen=SU_GEIST_2), e.text(eigen=SU_GEIST_3),
            e.tagebuch(eigen=SU_GEIST_TAGEBUCH), e.ap(G.NEKROPATHIA_AP))

    e = d.ereignis("SU-Irrlichter", "Irrlichter über dem Moor", wo="jeder Feldwechsel im Sumpf mit 2 %, einmalig",
                   notiz="Port, A97 modern (Z-05, Nutzerentscheidung 15.12.2026): Ansehen (nur Text), Weiterziehen oder – wer den Spruch "
                         "kann – Geister rufen (11 AE): dann erscheint der Geist des Ertrunkenen (SU-Geist), wenn er nicht schon erschienen ist.")
    st = e.start()
    w = G.mehr_inhalt(e, C.flag("suempfe_will_o_wisps_seen", False))
    st >> w
    z = e.zufall(2)
    w.true >> z
    t = e.text(eigen=IRRLICHTER)
    m = e.mc("=sie betrachten?", "=weiterziehen?",
             ("=die Seelen mit Geister rufen ansprechen?", [C.regel(G.MEHR_SCHALTER, False), G.zauber_kann(G.GEISTER_RUFEN),
                                                            C.flag("suempfe_ghost_met", False)]))
    z.b1 >> e.setze("suempfe_will_o_wisps_seen") >> t >> m
    m.o1 >> e.text(eigen=IRRLICHTER_ANSEHEN)
    m.o2 >> e.text(eigen=IRRLICHTER_WEITER)
    m.o3 >> G.geist_rufen(e, t, "SU-Geist")

    # A121: die Morfus
    e = d.ereignis("SU-Morfu", "A121: Die Hügel im Nebel (Morfus)", wo="Feldwechsel auf (11,7–10), bis zum Sieg (`suempfe_morfus_defeated`)",
                   notiz="Zwei Morfus (Gegnerart 204, zwei Felder, verschießen Hornsplitter) auf dem Brett der Sumpfrantzen. Beim ersten Mal Sinnesschärfe +2 des Besten: "
                         "gelungen beginnen die Helden, sonst die Morfus.")
    w = G.neue_tiere(e, C.flag("suempfe_morfus_defeated", False))
    e.start() >> w
    sinn = e.probe("skill", 51, mod=2)
    w.true >> e.text(eigen=MORFU["auftakt"]) >> sinn
    sieg = e.setze("suempfe_morfus_defeated")
    sieg >> e.text(eigen=MORFU["sieg"])
    flucht = e.text(eigen=MORFU["flucht"])
    for port, text, param in ((sinn.success, "gesehen", 2), (sinn.fail, "ueberrascht", 1)):
        k = G.gegnerkampf(e, 156, 204, 204, param=param)
        port >> e.text(eigen=MORFU[text].format(held=sinn.held)) >> k
        k.won >> sieg
        k.fled >> flucht

    e = d.ereignis("SU-18", "Kampf (30,8)", wo="Feldwechsel auf (30,8) oder (29,8), nur mit Ordensburg-Auftrag (`lowangen_order_castle_quest_state` = 2), bis zum Sieg (`suempfe_fight_30_8_won`)")
    st = e.start()
    w = e.wenn(C.zaehler("lowangen_order_castle_quest_state", "==", 2), C.flag("suempfe_fight_30_8_won", False))
    st >> w
    k = e.kampf(155, param=1)
    e.kette(w.true >> e.zaehler("game_next_fight_mode", 3, op="set"), k)
    k.won >> e.setze("suempfe_fight_30_8_won")
    return d


# ====================================================================== Finsterkoppen-Binge
BINGE = ("dungeon_binge_gemein.devt", "binge")
NPCS = ["thurazz", "ingramosch", "orc_cave_warrior", "helen", "agdan", "antharon", "mercenary", "vinsalter"]
ZAUBERKUNDIGE = [7, 8, 9, 10, 11, 12]


def P(h, form):
    """Pronomen des Helden aus Knoten h (z. B. 'er', 'seine', 'Er')."""
    return f"{{hero:{h.id}:{form}}}"


def traegt(*items):
    return {"items": list(items), "slot": None}


def tueren(d, eid, wo, liste, notiz=""):
    """Türsystem: liste = [((x, y), Tür, Schlosstyp, Kachel offen)]; Godot übergibt die Türnummer in tmp_tuer."""
    tabelle = "; ".join(f"({x},{y}): Tür {t}, Schlosstyp {s}, offen 0x{k:02x}" for (x, y), t, s, k in liste)
    e = d.ereignis(eid, "Türen", wo=f"{wo} – Godot übergibt die Türnummer (tmp_tuer)",
                   notiz=f"Türsystem (DUNGEONS.md §3). {tabelle}. {notiz}".strip())
    st = e.start()
    vorige = None
    for (x, y), nr, _typ, kachel in liste:
        w = e.wenn(C.zaehler("tmp_tuer", "==", nr))
        (st if vorige is None else vorige.false) >> w
        w.true >> tuer(e, nr, kachel, x, y)
        vorige = w
    return e


def truhen(d, eid, wo, liste):
    """Truhensystem: liste = [((x, y), Truhe)]. Truhen sind seit 30.10.2026 Feldobjekte `Chest` der Kartenszenen
    (tools/truhen_godot.py, Nutzerentscheidung); hier entsteht kein Ereignis mehr, die Liste bleibt als Beleg."""


def outro(e):
    """Das Spielende nach dem Sieg (Haustür FN1-2, Treppe FN3-9-31-3); liefert den ersten Knoten.

    Outro (INTRO_OUTRO.md 3): bei mehreren Gruppen erst OUTRO.LTX 9, dann Musik 0x28 (OUTRO); neun Videos der CD-Fassung
    (ohne Video zeigt Ui.video das Bild OUTRO1–9.AIF der Diskettenfassung) mit den Sprachproben (SPEECHCD 45–52) und als
    Untertitel OUTRO.LTX 0–8; danach `game_completed` := 1 und OUTRO.LTX 10. Ende „gewonnen“: der Port fragt nach dem
    Endstand, dann Weiterspielen oder Hauptmenü (G19.4, GameOver.won)."""
    SPRACHE = {1: (45, 49), 2: (46, 51), 3: (47,), 6: (50,), 7: (48,), 8: (52,)}
    abspann = [e.video(f"OUTRO0{i}", sprache=SPRACHE.get(i, ()), untertitel=f"OU{i - 1}") for i in range(1, 10)]
    gruppen = e.wenn(C.engine("several_groups"))
    musik = e.musik(0x28)
    gruppen.true >> e.text("OU9") >> musik
    gruppen.false >> musik
    # Port: der Tageszähler von Lowangen (`game_days_since_stone_lost`) bleibt nach dem Sieg stehen, sonst könnte das Weiterspielen am
    # zwölften Tag mit „Salamanderstein verloren“ enden (LW24-Spielende; GameOver verwirft diesen Grund ohnehin)
    e.kette(musik >> abspann[0], *abspann[1:], e.setze("game_completed"), e.zaehler("game_days_since_stone_lost", 0, op="set"), e.text("OU10"),
            e.ende(gewonnen=True))
    return gruppen


def richtungsmerker(d, eid, merker, setzen, loeschen):
    """Stilles Ereignis `<eid>-Richtung`: Feldwechsel auf eines der Felder `setzen` setzt `merker` := 1, auf `loeschen`
    := 0 – so merkt sich der Dungeon, aus welcher Richtung die Gruppe an ein Feld kommt (Raumtexte, Fallen)"""
    felder = setzen + loeschen
    e = d.ereignis(eid + "-Richtung", "Richtungsmerker", wo="Feldwechsel auf " + " und ".join("(%d,%d)" % f for f in felder),
                   notiz="Setzt `%s` für %s: %s := 1%s." % (merker, eid, ", ".join("(%d,%d)" % f for f in setzen),
                                                           ("; " + ", ".join("(%d,%d)" % f for f in loeschen) + " := 0") if loeschen else ""))
    st = e.start()
    if not loeschen or not setzen:
        st >> e.setze(merker, bool(setzen))
        return
    w = e.wenn(C.feld(*("%d,%d" % f for f in setzen)))
    st >> w
    w.true >> e.setze(merker)
    w.false >> e.setze(merker, False)


def treppe(d, eid, wo, ort, x, y, blick, titel="Treppe"):
    e = d.ereignis(eid, titel, wo=wo)
    e.start() >> e.reise(ort, x, y, blick=blick)


def kamin(d, eid, ebene):
    e = d.ereignis(eid, "Der Kamin", wo="Blick auf den Kamin (1,1)", notiz="Gemeinsames Ereignis BA-1 (dungeon_binge_gemein).")
    e.kette(e.start(), e.zaehler("tmp_ebene", ebene, op="set"), e.sprung("BA-1", datei=BINGE))


def rattenloch(d, eid, feld, loch):
    e = d.ereignis(eid, f"Rattenloch {loch}", wo=f"Blick auf das Rattenloch {feld}", notiz="Gemeinsames Ereignis BA-2 (dungeon_binge_gemein).")
    e.kette(e.start(), e.zaehler("tmp_loch", loch, op="set"), e.sprung("BA-2", datei=BINGE))


def biss(e, h, weiter):
    """Rattenbiss: 2 LE, 5 % Tollwut."""
    k = e.le(-2, ziel="ref", ref=h)
    e.kette(k, e.zustand("rabies", ziel="ref", ref=h, chance=5), weiter)
    return k


# A97 (Nutzerentscheidung 18.12.2026, 2c): im Kaminschacht klettert jeder Held über die Eisenkrampen (Klettern −2); wer
# abrutscht, nimmt 1W6 SP (mindestens 1 LE bleibt)
SCHACHT_KLETTERN = ("Die Eisenkrampen sind rostig und glitschig vom Ruß, manche sitzen locker im Gestein. Jeder muss selbst sehen, "
                    "wo er Halt findet.")
SCHACHT_RUTSCHT = ("Eine Krampe gibt unter {held} nach. {Er} rutscht ab, schrammt mit Knien und Ellbogen an der Schachtwand "
                   "entlang und bekommt erst zwei Stiegen tiefer wieder Halt.")


def schacht_klettern(e, weiter):
    """Kaminschacht der Binge (A97): jeder Held klettert, danach → weiter. Liefert den Eingang."""
    w = G.mehr_inhalt(e)
    w.false >> weiter
    ein, aus = G.alle_klettern(e, -2, lambda held, p: SCHACHT_RUTSCHT.format(held=held, Er=p("Er")))
    w.true >> e.text(eigen=SCHACHT_KLETTERN) >> ein
    aus >> weiter
    return w


def binge_gemein():
    d = Datei("dungeon_binge_gemein", "static", kuerzel=DUNGEON, prefix="binge", doku=DOKU + " §7")

    e = d.ereignis("BA-1", "Der Kaminschacht", wo="Blick auf den Kamin (1,1) einer Binge-Ebene; die Ebene ruft dieses Ereignis mit tmp_ebene = Dungeonnummer "
                   "(10 = BINGE2, 11 = BINGE3, 12 = BINGE4, 13 = BINGE5, 14/15 = BINGE6A/B, 16 = BINGE7)",
                   notiz="Hinauf aus Dungeon 10: Sackgasse unter der Steinplatte; nach dem Abstieg wird jeder verfügbare, noch nicht verrußte Held verrußt "
                         "(Zustand „verrußt“, CH −2 auf den aktuellen Wert); Waschen hebt das auf (B5-5, B6-2, B7-10). Hinauf/hinab: Feld (2,1), Blick 3. "
                         "Dungeon 14/15 werden über den Kamin nie erreicht. Abseilen: Seil (Item 121) oder ein Magier mit Stabzauber-Stufe ≥ 3; "
                         "die dritte Stufe ist ein Absturz – der Held verlässt die Gruppe mit seinem Geldanteil.")
    st = e.start()
    unten = e.wenn(C.zaehler("tmp_ebene", "==", 16))
    st >> unten
    t1 = e.text("BA34")
    m1 = e.mc("BA35", "BA36")
    unten.false >> t1
    t1 >> m1
    t2 = e.text("BA44")
    m2 = e.mc("BA35", "BA45")
    unten.true >> t2
    t2 >> m2
    # --- hinauf
    hinauf = e.minuten(15)
    m1.o1 >> schacht_klettern(e, hinauf)
    m2.o1 >> schacht_klettern(e, hinauf)
    aus10 = e.wenn(C.zaehler("tmp_ebene", "==", 10))
    hinauf >> aus10
    t37 = e.text("BA37")
    m37 = e.mc("BA38", "BA39")
    aus10.true >> t37
    t37 >> m37
    abstieg = e.minuten(10)
    russ = e.held("first", ohne_zustand="sooty")
    e.kette(abstieg, e.text("BA41"), russ)
    e.kette(russ, e.zustand("sooty", ziel="ref", ref=russ), e.wert_aendern("attribute", "charisma", "-2", ziel="ref", ref=russ), russ)
    m37.o1 >> abstieg
    platte = e.minuten(5)
    m37.o2 >> platte
    h = e.held("first")
    erst = e.wenn(C.flag("binge_chimney_plate_examined", False))
    e.kette(platte, h, erst)
    beute = e.wenn(C.engine("stock_empty", "spoil_35", wahr=False))
    erst.true >> e.ap(5, ziel="ref", ref=h) >> e.setze("binge_chimney_plate_examined") >> beute
    erst.false >> beute
    e.kette(beute.true >> e.text("BA40", args=[h.held, P(h, "er")]), e.spoil(0x23), abstieg)
    beute.false >> abstieg
    rauf = e.text("BA42")
    aus10.false >> rauf
    vorige = None
    for nr, ort in ((11, "BINGE2"), (12, "BINGE3"), (13, "BINGE4"), (14, "BINGE5"), (15, "BINGE5"), (16, "BINGE5")):
        w = e.wenn(C.zaehler("tmp_ebene", "==", nr))
        (rauf if vorige is None else vorige.false) >> w
        w.true >> e.reise(ort, 2, 1, blick=3)
        vorige = w
    # --- hinab (Dungeon 10–13)
    hinab = e.minuten(15)
    m1.o2 >> schacht_klettern(e, hinab)
    vorige = None
    for nr, ort in ((10, "BINGE3"), (11, "BINGE4"), (12, "BINGE5"), (13, "BINGE7")):
        w = e.wenn(C.zaehler("tmp_ebene", "==", nr))
        (hinab if vorige is None else vorige.false) >> w
        w.true >> e.text("BA43") >> e.reise(ort, 2, 1, blick=3)
        vorige = w
    # --- abseilen (Dungeon 16)
    seil = e.wenn(C.item(121))
    m2.o2 >> seil
    los = e.held("first")
    seil.true >> e.minuten(15) >> los
    mag = e.held("first", typen=[9])
    seil.false >> mag
    stab = e.wenn(C.wert("staff_level", mag, ">=", 3))
    mag >> stab
    stab.true >> e.text("BA54", args=[mag.held, P(mag, "seinen")]) >> e.minuten(15) >> los
    kein = e.text("BA53")
    stab.false >> kein
    mag.none >> kein
    stufe = e.text("BA46", args=[los.held])
    los >> stufe
    hoch = e.text("BA52", args=[los.held])
    for code in ("BA49", "BA50", "BA51"):
        m = e.mc({"code": "BA47", "args": [los.held]}, {"code": "BA48", "args": [P(los, "ihn")]})
        stufe >> m
        m.o2 >> hoch
        stufe = e.text(code, args=[los.held])
        m.o1 >> stufe
    stufe >> e.npc("hero_leave", ref=los, geldanteil=True)

    e = d.ereignis("BA-2", "Rattenlöcher", wo="Blick auf ein Rattenloch; die Ebene ruft dieses Ereignis mit tmp_loch = 1–3 "
                   "(Ebene 3: (0,3) = 1, (9,10) = 2; weitere in den Ebenen 5 und 7)",
                   notiz="Menü wiederholt sich bis zum Abbruch. Geholt: Loch 1 `binge_rat_hole_1_emptied`, 2 `binge_rat_hole_2_emptied`, 3 `binge_rat_hole_3_emptied` – danach ein leeres Loch. Jede Aktion ②/③: +5 Min.")
    st = e.start()
    h = e.held("first")
    t = e.text("BA3")
    menue = e.text("BA19")
    m = e.mc("BA4", "BA5", "BA6", abbruch=True)
    e.kette(st, h, t, menue, m)
    m.o1 >> e.text("BA7") >> menue
    greifen = e.minuten(5)
    m.o2 >> greifen
    l1 = e.wenn(C.zaehler("tmp_loch", "==", 1), C.flag("binge_rat_hole_1_emptied", False))
    l2 = e.wenn(C.zaehler("tmp_loch", "==", 2), C.flag("binge_rat_hole_2_emptied", False))
    l3 = e.wenn(C.zaehler("tmp_loch", "==", 3), C.flag("binge_rat_hole_3_emptied", False))
    greifen >> l1
    l1.false >> l2
    l2.false >> l3
    w3 = e.zaehler("tmp_w3", "1W3", op="set")
    l3.false >> w3
    eins = e.wenn(C.zaehler("tmp_w3", "==", 1))
    w3 >> eins
    eins.true >> e.text("BA8", args=[h.held, P(h, "er"), P(h, "ihn")]) >> biss(e, h, menue)
    eins.false >> e.text("BA9", args=[h.held, P(h, "sein")]) >> menue
    p1 = e.probe("attribute", "dexterity", mod=3, wer="ref", ref=h)
    l1.true >> p1
    e.kette(p1.success >> e.text("BA10", args=[h.held, P(h, "ihm")]), e.item(250, held=h), e.geld("+573"), e.setze("binge_rat_hole_1_emptied"), menue)
    p1.fail >> e.text("BA11", args=[h.held, P(h, "ihm"), P(h, "er"), P(h, "ihn")]) >> biss(e, h, menue)
    p2 = e.probe("attribute", "dexterity", mod=4, wer="ref", ref=h)
    l2.true >> p2
    # der zweite marschierende Held biegt die Falle auf (BA14: Helfer,
    # Gefangener); gibt es keinen, der Gefangene selbst (BA13)
    helfer = e.held("first", nr=2)
    falle = e.le("-(1W4+2)", ziel="ref", ref=h)
    wf_ein, wf_aus = G.wundfieber(e, h, 50)
    falle >> wf_ein
    e.kette(wf_aus, e.setze("binge_rat_hole_2_emptied"), menue)
    e.kette(p2.success >> e.text("BA12", args=[h.held, P(h, "er"), h.held]), helfer)
    helfer >> e.text("BA14", args=[helfer.held, h.held]) >> falle
    helfer.none >> e.text("BA13", args=[h.held]) >> falle
    p2.fail >> e.text("BA15", args=[h.held, P(h, "ihm"), P(h, "er"), P(h, "ihn")]) >> biss(e, h, menue)
    e.kette(l3.true >> e.text("BA16", args=[h.held]), e.item(145, held=h), e.setze("binge_rat_hole_3_emptied"), menue)
    fackel = e.minuten(5)
    m.o3 >> fackel
    f22 = e.wenn(C.item(22))
    fackel >> f22
    w3b = e.zaehler("tmp_w3", "1W3", op="set")
    f22.true >> w3b
    eins_b = e.wenn(C.zaehler("tmp_w3", "==", 1))
    w3b >> eins_b
    eins_b.true >> e.text("BA17") >> menue
    # A121: einmal kommen die Ratten heraus, wenn das Quieken zu hören war
    neu = G.neue_tiere(e, C.flag("binge_rats_defeated", False))
    eins_b.false >> e.text("BA18") >> neu
    neu.false >> menue
    k = e.kampf171((RATTENMEUTE, 4))
    neu.true >> e.text(eigen=RATTEN["auftakt"]) >> k
    k.won >> e.setze("binge_rats_defeated") >> e.text(eigen=RATTEN["sieg"])
    k.fled >> e.text(eigen=RATTEN["flucht"])
    f65 = e.wenn(C.item(65))
    f22.false >> f65
    f65.true >> e.item_benutzen(65) >> menue
    f65.false >> e.text("BA20") >> menue

    e = d.ereignis("BA-3", "Der brennende Pelz an den Händen (Verlauf)", wo="Zeitgeber stündlich je lebendem Held mit brennendem Pelz (Zustand „Pelz an den Händen“ 1–5; Ansteckung B5-6)",
                   notiz="Zustand 1–5 = brennender Pelz (rechte Wand), 6 = harmlos (linke Wand, verläuft nicht), 0xff = geheilt und immun. Engine-Funktion fur_progress: "
                         "Zustand 1–4 FF −1 und 1 LE, Zustand +1 (von 4 auf 5 erst bei FF 0); Zustand 5: 1 LE je Stunde. Geheilte erhalten stündlich FF +1 zurück bis zum "
                         "Grundwert (dann Zustand 0) – Engine. Heilung auch durch Berühren der linken Wand (B5-6). "
                         "Godot: Zeitauslöser stündlich je verfügbarem Helden.")
    st = e.start()
    st.d["clock"] = {"every_minutes": 60, "per_hero": True}
    h = e.held("trigger")
    st >> h
    weiter = e.engine("fur_progress", ziel="ref", ref=h)
    vorige = None
    for zustand, code, args in ((1, "BA22", lambda: [h.held, P(h, "seine")]), (2, "BA23", lambda: [P(h, "gen")]), (3, "BA24", lambda: [P(h, "gen")]),
                                (4, "BA25", lambda: [h.held, P(h, "seine")]), (5, "BA26", lambda: [h.held, P(h, "er")])):
        w = e.wenn(C.engine("fur_state", h.id, zustand))
        (h if vorige is None else vorige.false) >> w
        w.true >> e.text(code, args=args()) >> weiter
        vorige = w
    menue = e.text("BA19")
    m = e.mc("BA27", "BA28", "BA29")
    e.kette(weiter, menue, m)
    m.o1 >> e.text("BA30") >> e.le(-1, ziel="ref", ref=h)
    wasser = e.wenn(C.engine("water_available"))
    m.o2 >> wasser
    e.kette(wasser.true >> e.text("BA31"), e.le(-1, ziel="ref", ref=h), e.engine("use_water", 1))
    wasser.false >> e.text("BA21")
    feuer = e.wenn(C.item(22), C.item(65), oder=True)
    m.o3 >> feuer
    # Wer die Fackel hält: in einer Gruppe mit mehr als einem Helden der erste Held, ist
    # das der Brennende selbst, der zweite marschierende - „Als <Helfer> die Fackel … schreit <Brennender>“;
    # allein der Held selbst mit Pronomen
    helfer = e.held("first", ohne=h)
    fackel = e.text("BA32", args=[helfer.held, h.held])
    allein = e.text("BA32", args=[h.held, P(h, "er")])
    feuer.true >> helfer
    helfer >> fackel
    helfer.port("none") >> allein
    folge = e.le("-(1W4+4)", ziel="ref", ref=h)
    fackel >> folge
    allein >> folge
    e.kette(folge, e.engine("fur_heal", ziel="ref", ref=h), e.zustand("fur", ziel="ref", ref=h, weg=True))
    feuer.false >> e.text("BA20")

    e = d.ereignis("BA-4", "Der Hammer schlägt elfmal", wo="Zeitgeber stündlich, solange die Fackeln am Relief brennen (`binge2_relief_torches_burning`, B2-11)",
                   notiz="Stundentakt: erst prüfen, dann `binge_relief_torch_hours` + 1. Bei 11 der Text der Ebene (Dungeon 10 = BINGE2 BA0, 11 = BINGE3 BA1), "
                         "bei 12 in BINGE3 BA2, die Fackeln sind aus, der Zähler beginnt wieder bei 0. Weitere Wirkung nicht bekannt.")
    st = e.start()
    st.d["clock"] = {"every_minutes": 60}
    brennt = e.wenn(C.flag("binge2_relief_torches_burning"))
    st >> brennt
    z = e.zaehler("binge_relief_torch_hours", 1)
    elf = e.wenn(C.zaehler("binge_relief_torch_hours", "==", 11))
    brennt.true >> elf
    e2 = e.wenn(C.welt("location", "BINGE2"))
    elf.true >> e2
    e2.true >> e.text("BA0") >> z
    e3 = e.wenn(C.welt("location", "BINGE3"))
    e2.false >> e3
    e3.true >> e.text("BA1") >> z
    e3.false >> z
    zwoelf = e.wenn(C.zaehler("binge_relief_torch_hours", ">=", 12))
    elf.false >> zwoelf
    zwoelf.false >> z
    aus = e.setze("binge2_relief_torches_burning", False)
    aus >> e.zaehler("binge_relief_torch_hours", 0, op="set")
    e3b = e.wenn(C.welt("location", "BINGE3"))
    zwoelf.true >> e3b
    e3b.true >> e.text("BA2") >> aus
    e3b.false >> aus
    return d


def muenzen_nehmen(e, genommen, leer):
    """Altarmulde leeren (B2-9): Betrag an die Gruppe, Ingerimm −1000, Hausverbot in Finsterkoppen."""
    los = e.minuten(5)
    voll = e.wenn(C.zaehler("binge2_altar_coins_heller", ">", 0))
    los >> voll
    e.kette(voll.true >> e.text("BB2", args=["{money:binge2_altar_coins_heller}"]), e.geld("+binge2_altar_coins_heller"), e.zaehler("binge2_altar_coins_heller", 0, op="set"), e.gott(11, -1000), e.setze("finster_banned_dwarves_angry"),
            e.text("BB1"), genommen)
    voll.false >> e.text("BB3") >> leer
    return los


def muenzen_opfern(e, weiter):
    """Silberstücke opfern (B2-9): n × 10 H in die Mulde, Ingerimm +n."""
    los = e.minuten(5)
    hat = e.wenn(C.geld(">", 0))
    los >> hat
    z = e.zahl("tmp_opfer", "BB4", min=0, max="money/10")
    hat.true >> z
    gab = e.wenn(C.zaehler("tmp_opfer", ">", 0))
    z >> gab
    e.kette(gab.true >> e.geld("-tmp_opfer*10"), e.ton(0x47), e.zaehler("binge2_altar_coins_heller", "tmp_opfer*10"), e.gott(11, "+tmp_opfer"), weiter)
    gab.false >> weiter
    z.cancelled >> weiter
    hat.false >> e.text("BB5") >> weiter
    return los


def ohne_schluessel(e):
    """Hauptportal ohne passenden Schlüssel (B2-3/B2-4)."""
    t = e.text("BB7")
    dietrich = e.wenn(C.item(35))
    t >> dietrich
    zauber = e.wenn(C.klasse(*ZAUBERKUNDIGE))
    dietrich.true >> e.text("BB8") >> zauber
    dietrich.false >> zauber
    schluss = e.text("BB10")
    zauber.true >> e.text("BB9") >> schluss
    zauber.false >> schluss
    return t


def ringprobe(e, h, fehl, erfolg):
    """Den Ring aus der glühenden Kohle ziehen (B2-7): KB ±0, MU +4, GE +4."""
    kb = e.probe("skill", 11, mod=0, wer="ref", ref=h)
    mu = e.probe("attribute", "courage", mod=4, wer="ref", ref=h)
    ge = e.probe("attribute", "agility", mod=4, wer="ref", ref=h)
    kb.success >> mu
    mu.success >> ge
    e.kette(kb.fail >> e.text("BB41", "BB45", args=[h.held, P(h, "seine")]), e.le("-(1W2+2)", ziel="ref", ref=h), e.minuten(5), fehl)
    e.kette(mu.fail >> e.text("BB42", "BB45", args=[h.held, P(h, "seine")]), e.le(-1, ziel="ref", ref=h), e.minuten(5), fehl)
    e.kette(ge.fail >> e.text("BB43", "BB45", args=[h.held, P(h, "er")]), e.le("-(1W3+3)", ziel="ref", ref=h),
            e.wert_aendern("attribute", "dexterity", "-10", ziel="ref", ref=h, dauer=24), e.minuten(5), fehl)
    e.kette(ge.success >> e.text("BB44", "BB45", args=[h.held, P(h, "seine")]), e.item(286, held=h), e.setze("binge2_asthenil_ring_taken"), e.ap(10, ziel="ref", ref=h),
            e.le("-(1W3+3)", ziel="ref", ref=h), e.wert_aendern("attribute", "dexterity", "-10", ziel="ref", ref=h, dauer=24), e.minuten(5), erfolg)
    return kb


def becken_verschieben(e):
    """Kohlebecken verschieben (B2-8 ①, auch B2-7 ①)."""
    los = e.minuten(5)
    t, m = e.janein("BB34")
    los >> t
    alle = e.probe("attribute", "agility", mod=0, wer="all", regel="all")
    m.o1 >> alle
    erster = e.held("first")
    schieben = e.minuten(5)
    e.kette(schieben, erster, e.text("BB36", args=[erster.held]))
    alle.success >> schieben
    # Regelvariante A49 (Nutzerentscheidung 28.11.2026): modern kostet das Einklemmen den Helden 2 LE, im Original nichts
    klemmt = e.wenn(C.regel("basin_pinch_harmless", False))
    alle.fail >> e.text("BB35", args=[alle.held]) >> klemmt
    # A97 (SB-2, Nutzerentscheidung 18.12.2026): Selbstbeherrschung ±0 – wer stillhält, bis die anderen das Becken anheben,
    # nimmt nur den halben Schaden (keine AP)
    sb_w = G.mehr_inhalt(e)
    klemmt.true >> sb_w
    sb_w.false >> e.le("-2", ziel="ref", ref=alle) >> schieben
    sb = e.probe("skill", G.SELBSTBEHERRSCHUNG, mod=0, wer="ref", ref=alle)
    sb_w.true >> sb
    sb.fail >> e.le("-2", ziel="ref", ref=alle) >> schieben
    sb.success >> e.text(eigen=BECKEN_STILL.format(held=alle.held, er=P(alle, "er"))) >> e.le("-1", ziel="ref", ref=alle) >> schieben
    klemmt.false >> schieben
    return los


BECKEN_STILL = ("{held} beißt die Zähne zusammen und rührt sich nicht, bis die anderen das schwere Becken ein Stück anheben. "
                "Vorsichtig zieht {er} die Finger heraus – gequetscht, aber nicht gebrochen.")


def morsche_truhe(e, h):
    """B2-15 nach dem Öffnen: Lumpen, Tellereisen, weiterwühlen."""
    los = e.minuten(5)
    wf_ein, wf_aus = G.wundfieber(e, h, 10)
    e.kette(los, e.text("BB90", args=[h.held, P(h, "seine")]), e.le("-(1W2+2)", ziel="ref", ref=h), wf_ein)
    e.kette(wf_aus,
            e.wert_aendern("attribute", "dexterity", "-4", ziel="ref", ref=h, dauer=6), e.setze("binge2_rotten_chest_opened"), e.minuten(5), e.text("BB91", args=[h.held]))
    return los


def binge2():
    d = Datei("dungeon_binge2", "static", kuerzel=DUNGEON, prefix="binge2", doku=DOKU + " §7 Ebene 2")
    treppe(d, "B2-1", "Blick auf die Treppe (9,0) (Objektcode 0x64, K2STAIR1)", "FINSTER", 2, 1, 0, "Treppe hinauf zur Halle")
    treppe(d, "B2-2", "Blick auf die Treppe (0,14) (Objektcode 0x65, K2STAIR2)", "BINGE3", 1, 14, 3, "Treppe hinab")

    e = d.ereignis("B2-3", "Das Hauptportal, linker Flügel (hinein)", wo="Blick auf (12,4) (Objektcode 0x67, K2PORTAL) von außen, die Gruppe steht auf (12,3)",
                   notiz="Der Goldschlüssel (Item 195) bleibt im Schloss stecken (`binge2_gold_key_in_left_gate`); der Silberschlüssel (Item 201) steckt ggf. im rechten Flügel (`binge2_silver_key_in_right_gate`) und kommt zurück. "
                         "Nein: jede andere Teilgruppe dieser Ebene innen auf (12,5)/(13,5) wird nach außen auf y = 3 gesetzt (Knoten „Gruppen versetzen“).")
    st = e.start()
    steckt = e.wenn(C.flag("binge2_gold_key_in_left_gate"))
    st >> steckt
    hat = e.wenn(C.item(195))
    steckt.true >> e.item(195) >> e.setze("binge2_gold_key_in_left_gate", False) >> hat
    steckt.false >> hat
    hat.false >> ohne_schluessel(e)
    t, m = e.janein("BB11", "BB12", "BB13")
    hat.true >> t
    silber = e.wenn(C.flag("binge2_silver_key_in_right_gate"))
    e.kette(m.o1 >> e.text("BB14"), e.reise("BINGE2", 12, 5), e.item_weg(195), e.setze("binge2_gold_key_in_left_gate"), silber)
    silber.true >> e.item(201) >> e.setze("binge2_silver_key_in_right_gate", False)
    m.o2 >> e.versetzen("12,5", 12, 3) >> e.versetzen("13,5", 13, 3)

    e = d.ereignis("B2-4", "Das Hauptportal, rechter Flügel (hinaus)", wo="Blick auf (13,4) (Objektcode 0x67) von innen, Gruppe auf (13,5)",
                   notiz="Item 201 bleibt im Schloss (`binge2_silver_key_in_right_gate`); steckt Item 195 im linken Flügel, kommt es zurück. Nein: andere Teilgruppen außen auf (12,3)/(13,3) "
                         "werden nach innen auf y = 5 gesetzt.")
    st = e.start()
    steckt = e.wenn(C.flag("binge2_silver_key_in_right_gate"))
    st >> steckt
    hat = e.wenn(C.item(201))
    steckt.true >> e.item(201) >> e.setze("binge2_silver_key_in_right_gate", False) >> hat
    steckt.false >> hat
    hat.false >> ohne_schluessel(e)
    t, m = e.janein("BB15")
    hat.true >> t
    gold = e.wenn(C.flag("binge2_gold_key_in_left_gate"))
    e.kette(m.o1 >> e.text("BB16"), e.reise("BINGE2", 13, 3), e.item_weg(201), e.setze("binge2_silver_key_in_right_gate"), gold)
    gold.true >> e.item(195) >> e.setze("binge2_gold_key_in_left_gate", False)
    m.o2 >> e.versetzen("12,3", 12, 5) >> e.versetzen("13,3", 13, 5)

    e = d.ereignis("B2-5", "Das Skelett vor dem Hauptportal", wo="Blick auf das Skelett (12,7) (Objektcode 0x68, K2SKELET)",
                   notiz="Das Runendokument bekommt im Inventar Flagbit 0x10 (in DSA1 unbenutzt) – Bedeutung offen.")
    st = e.start()
    menue = e.text("BB0")
    m = e.mc("BB18", "BB19", "BB20", abbruch=True)
    e.kette(st, e.text("BB17"), menue, m)
    m.o1 >> e.minuten(5) >> e.text("BB21") >> menue
    tasche = e.minuten(5)
    m.o2 >> tasche
    flasche = e.minuten(5)
    t28, m28 = e.janein("BB28")
    flasche >> t28
    m28.o1 >> e.item(31) >> e.setze("binge2_skeleton_flask_taken") >> menue
    m28.o2 >> menue
    pergament = e.item(299)
    pergament >> e.setze("binge2_skeleton_parchment_taken") >> menue
    beides = e.wenn(C.flag("binge2_skeleton_parchment_taken", False), C.flag("binge2_skeleton_flask_taken", False))
    tasche >> beides
    t22 = e.text("BB22", "BB0")
    m22 = e.mc("BB26", "BB27")
    beides.true >> t22
    t22 >> m22
    m22.o1 >> flasche
    m22.o2 >> pergament
    nur_p = e.wenn(C.flag("binge2_skeleton_parchment_taken", False))
    beides.false >> nur_p
    t23, m23 = e.janein("BB23", "BB0", "BB27")
    nur_p.true >> t23
    m23.o1 >> pergament
    m23.o2 >> menue
    nur_f = e.wenn(C.flag("binge2_skeleton_flask_taken", False))
    nur_p.false >> nur_f
    t24, m24 = e.janein("BB24", "BB0", "BB26")
    nur_f.true >> t24
    m24.o1 >> flasche
    m24.o2 >> menue
    nur_f.false >> e.text("BB25") >> menue

    e = d.ereignis("B2-6", "Das Ingerimmbildnis", wo="Blick auf (17,8) (Objektcode 0x69, K2RELIEF)")
    t, m = e.janein("BB29")
    e.start() >> t
    m.o1 >> e.minuten(5) >> e.text("BB30")

    e = d.ereignis("B2-7", "Das Kohlebecken mit dem Ring", wo="Blick auf das Kohlebecken (17,1) (Objektcode 0x66, K2FPAN)",
                   notiz="Ringprobe: Körperbeherrschung ±0, MU +4, GE +4 nacheinander; FF −10 für 24 Std.. Misslingt sie, darf ein anderer Held es "
                         "versuchen, solange der Ring nicht genommen ist.")
    st = e.start()
    t = e.text("BB31")
    m = e.mc("BB32", "BB33")
    e.kette(st, t, m)
    m.o1 >> becken_verschieben(e)
    such = e.minuten(5)
    m.o2 >> such
    h = e.held("best", nach=("skill", 51))
    p = e.probe("skill", 51, mod=0, wer="ref", ref=h)
    e.kette(such, h, p)
    da = e.wenn(C.flag("binge2_asthenil_ring_taken", False))
    p.success >> da
    gewoehnlich = e.text("BB37")
    p.fail >> gewoehnlich
    da.false >> gewoehnlich
    t38, m38 = e.janein("BB38", "BB39", args=[h.held, P(h, "er"), P(h, "er")])
    da.true >> t38
    genommen = e.text("BB46")
    nochmal_t, nochmal_m = e.janein("BB39")
    wer = e.text("BB40")
    nochmal_m.o1 >> wer
    andere = e.held("choose")
    wer >> andere
    andere >> ringprobe(e, andere, nochmal_t, genommen)
    m38.o1 >> ringprobe(e, h, nochmal_t, genommen)

    e = d.ereignis("B2-8", "Die übrigen Kohlebecken", wo="Blick auf eines der anderen 15 Kohlebecken (Objektcode 0x66)",
                   notiz="Im Original kostet auch der Fehlschlag beim Verschieben nichts (Schalter A49: modern 2 LE für den Helden "
                         "mit den eingeklemmten Fingern); das Becken wird laut Text zurückgeschoben. "
                         "Die Probe GE ±0 legt jeder verfügbare Held ab; BB35 nennt den ersten, dem sie misslingt.")
    st = e.start()
    t = e.text("BB31")
    m = e.mc("BB32", "BB33")
    e.kette(st, t, m)
    m.o1 >> becken_verschieben(e)
    m.o2 >> e.minuten(5) >> e.text("BB37")

    e = d.ereignis("B2-9", "Der Altar", wo="Blick auf (14,9) oder (15,9) (Objektcode 0x6a, K2ALTAR1/2)",
                   notiz="Münzen in der Altarmulde `binge2_altar_coins_heller` (32 Bit, Start 3530 H). Nehmen: Ingerimm −1000 und Hausverbot in Finsterkoppen (`finster_banned_dwarves_angry`, FK3). "
                         "Opfern: n Silberstücke (höchstens Gruppengeld/10), Ingerimm +n. Vision nur, wenn der Ringträger verfügbar und kein NPC ist (sonst passiert nach BB47 nichts): "
                         "der Träger wird abgespalten (eigene Gruppe, wenn die Gruppe größer ist – Knoten „Gruppe teilen“). Die Übrigen können von der ersten Runde an eingreifen, "
                         "und die Vision läuft, bis es jemand tut; allein endet sie nach drei Runden. "
                         "Ohne Unterbrechung: +30 Std. wie Schlaf. Danach werden die Teilgruppen vereint (Knoten „Gruppen vereinen“); beim ersten Mal (`binge2_altar_vision_seen`) +10 AP.")
    st = e.start()
    t47 = e.text("BB47")
    ring = e.wenn(C.item(286))
    e.kette(st, t47, ring)
    menue = e.text("BB0")
    m = e.mc("BB48", "BB49")
    ring.false >> menue
    menue >> m
    m.o1 >> muenzen_nehmen(e, None, None)
    m.o2 >> muenzen_opfern(e, None)
    tr = e.held("first", traegt=traegt(286), kein_npc=True)
    ring.true >> tr
    vereint = e.vereinen()
    erst = e.wenn(C.flag("binge2_altar_vision_seen", False))
    erst.true >> e.setze("binge2_altar_vision_seen") >> e.ap(10, ziel="ref", ref=tr) >> vereint
    erst.false >> vereint
    vision = e.text("BB50", "BB51", "BB52", args=[tr.held, P(tr, "er"), P(tr, "ihn"), tr.held, P(tr, "er"), P(tr, "er")])
    anim = [e._neu("media", kind="animation", file=f, index=0) for f in ("GOLEM01.ACE", "GOLEM02.ACE", "GOLEM03.ACE", "GOLEM04.ACE", "GOLEM02.ACE")]
    runde = e.text("BB53", "BB54", "BB55", "BB56", args=[P(tr, "ihm"), tr.held])
    e.kette(tr, e.teilen(tr), *anim, vision, e.zaehler("tmp_runde", 0, op="set"), runde)
    andere = e.wenn(C.engine("other_groups_here"))
    e.kette(runde, andere)
    alptraum = e.text("BB57", args=[tr.held, tr.held, P(tr, "ihm")])
    e.kette(alptraum, e.stunden(30), e.text("BB58", args=[tr.held, P(tr, "er")]), erst)
    naechste = e.wenn(C.zaehler("tmp_runde", "<", 3))
    e.kette(andere.false, e.zaehler("tmp_runde", 1), naechste)
    naechste.true >> runde
    naechste.false >> alptraum
    eins = e.wenn(C.zaehler("tmp_runde", "==", 0))
    andere.true >> eins
    m65 = e.mc({"code": "BB66", "args": [tr.held]}, {"code": "BB67", "args": [tr.held]}, "BB48", "BB49")
    e.kette(eins.true >> e.text("BB64", args=[tr.held]), e.zaehler("tmp_runde", 1, op="set"), m65)
    eins.false >> e.text("BB65", args=[tr.held]) >> m65
    e.kette(m65.o1 >> e.text("BB68", args=[tr.held]), e.text("BB59", "BB60", args=[tr.held, P(tr, "er"), P(tr, "er"), P(tr, "er")]), erst)
    e.kette(m65.o2 >> e.text("BB68", args=[tr.held]), e.text("BB61", "BB62", args=[tr.held, P(tr, "er"), P(tr, "er")]), erst)
    jaeh = e.text("BB63", args=[tr.held, P(tr, "seinen")])
    jaeh >> erst
    m65.o3 >> muenzen_nehmen(e, jaeh, jaeh)
    m65.o4 >> muenzen_opfern(e, runde)

    e = d.ereignis("B2-10", "Hammer und Amboss", wo="Blick auf (16,18) (Objektcode 0x6b, K2DAYWOR)")
    t = e.text("BB0")
    m = e.mc("BB69", "BB70")
    e.kette(e.start(), t, m)
    m.o1 >> e.minuten(5) >> e.text("BB71")
    m.o2 >> e.minuten(5) >> e.text("BB72")

    e = d.ereignis("B2-11", "Das Ingerimm-Relief", wo="Blick auf (13,19) (Objektcode 0x69, K2RELIEF)",
                   notiz="Brennen die Fackeln (`binge2_relief_torches_burning`), schlägt der Hammer nach 11 Stunden (BA-4). Alte Sprachen: der beste Held wird nur genannt, keine Probe.")
    st = e.start()
    menue = e.text("BB73")
    m = e.mc("BB74", "BB75", "BB76", abbruch=True)
    e.kette(st, menue, m)
    m.o1 >> e.minuten(5) >> e.text("BB77") >> menue
    runen = e.minuten(5)
    m.o2 >> runen
    perg = e.wenn(C.item(299))
    runen >> perg
    tr = e.held("first", traegt=traegt(299), sonst_erster=True)
    perg.true >> tr
    tr >> e.text("BB79", args=[tr.held]) >> menue
    gel = e.held("best", nach=("skill", 33))
    perg.false >> gel
    gel >> e.text("BB78", args=[gel.held, P(gel, "der")]) >> menue
    anz = e.minuten(5)
    m.o3 >> anz
    aus = e.wenn(C.flag("binge2_relief_torches_burning", False))
    anz >> aus
    feuer = e.wenn(C.item(22), C.item(249), C.item(85), oder=True)
    aus.true >> feuer
    feuer.true >> e.text("BB81") >> e.setze("binge2_relief_torches_burning") >> menue
    feuer.false >> e.text("BB80") >> menue
    aus.false >> e.text("BB82") >> menue

    e = d.ereignis("B2-12", "Spitze Gegenstände", wo="Feldwechsel auf (3,14), (3,15), (4,14), (4,15), (5,15), (6,14), (6,15), (7,14) oder (7,15)",
                   notiz="Jeder verfügbare Held legt GE ±0 ab; misslingt sie keinem, passiert nichts. Opfer = schlechtestes Ergebnis (Godot: Held des Probenknotens), "
                         "es legt GE −3 ab. Helfer = erster marschfähiger Held, ist das das Opfer, der zweite.")
    st = e.start()
    alle = e.probe("attribute", "agility", mod=0, wer="all", regel="all")
    st >> alle
    p = e.probe("attribute", "agility", mod=-3, wer="ref", ref=alle)
    alle.fail >> p
    helfer = e.held("first", ohne=alle)
    e.kette(p.fail >> e.text("BB83", args=[alle.held, P(alle, "Sein")]), e.le(-2, ziel="ref", ref=alle), e.minuten(5), helfer, e.text("BB84", args=[helfer.held]))

    for eid, feld, merker, code, satz, titel in (("B2-13", "(3,12)", "binge2_tool_corner_opened", "BB85", 0x24, "Die Werkzeugecke"), ("B2-14", "(7,12)", "binge2_junk_opened", "BB86", 0x25, "Das Gerümpel")):
        e = d.ereignis(eid, titel, wo=f"Feldwechsel auf {feld}",
                       notiz=f"Erschlossen: bei jedem Betreten Beutesatz 0x{satz:02x}, solange er nicht leer ist.")
        st = e.start()
        offen = e.wenn(C.flag(merker))
        st >> offen
        beute = e.spoil(satz)
        offen.true >> beute
        t, m = e.janein(code)
        offen.false >> t
        m.o1 >> e.minuten(5) >> e.setze(merker) >> beute

    e = d.ereignis("B2-15", "Die morsche Truhe", wo="Blick auf die Truhe (1,7) (Objektcode 0x6c, K2CHEST)",
                   notiz="Held = erster marschfähiger; trägt ein verfügbarer Held Dietriche (Item 35), ist es dieser – ein Dietrich geht verloren. "
                         "Tellereisen: W2 LE, 10 % Wundfieber, FF −4 für 6 Std. Offen: Beutesatz 0x26 bei jedem Blick.")
    st = e.start()
    offen = e.wenn(C.flag("binge2_rotten_chest_opened"))
    st >> offen
    offen.true >> e.spoil(0x26)
    t, m = e.janein("BB87")
    offen.false >> t
    dieb = e.held("first", traegt=traegt(35))
    m.o1 >> dieb
    jeder = e.held("first")
    dieb.none >> jeder
    e.kette(dieb, e.text("BB89", args=[dieb.held, P(dieb, "er")]), e.item_weg(35, held=dieb), morsche_truhe(e, dieb))
    e.kette(jeder, e.text("BB88", args=[jeder.held, P(jeder, "er")]), morsche_truhe(e, jeder))

    truhen(d, "B2-16", "Blick auf die Truhe (Objektcode 0x6c)", [((1, 3), 33), ((1, 4), 34), ((1, 6), 35)])

    e = d.ereignis("B2-17", "Die einstürzende Wand", wo="Blick auf die Wand (9,5) (Objektcode 0x6e, K3WALL3)",
                   notiz="Zähler `binge2_collapsing_wall_countdown`: beim ersten Blick := W4, dann je Blick −1; bei 0 stürzt die Wand ein (`binge2_collapsing_wall_countdown` := 0xff), 3 AP je lebendem Held gleichmäßig verteilt.")
    st = e.start()
    weg = e.wenn(C.zaehler("binge2_collapsing_wall_countdown", "==", 0xFF))
    st >> weg
    neu = e.wenn(C.zaehler("binge2_collapsing_wall_countdown", "==", 0))
    weg.false >> neu
    runter = e.zaehler("binge2_collapsing_wall_countdown", -1)
    neu.true >> e.zaehler("binge2_collapsing_wall_countdown", "1W4", op="set") >> runter
    neu.false >> runter
    null = e.wenn(C.zaehler("binge2_collapsing_wall_countdown", "==", 0))
    runter >> null
    e.kette(null.true >> e.zaehler("binge2_collapsing_wall_countdown", 0xFF, op="set"), e.wirkung("ap", "+3*party_size", split=True), e.karte(9, 5, "remove"), e.karte(9, 5, "tile", "0x2"),
            e.karte(9, 6, "tile", "0x5"))

    kamin(d, "B2-18", 10)
    tueren(d, "B2-19", "Blick auf eine Tür (Objektcode 1)", [
        ((10, 2), 108, 3, 0x2B), ((10, 6), 109, 4, 0x2B), ((8, 6), 110, 4, 0x2B), ((10, 13), 111, 8, 0x2B), ((5, 17), 112, 0, 0x2C), ((7, 5), 113, 2, 0x2C),
        ((4, 4), 114, 7, 0x2B), ((4, 6), 115, 7, 0x2B), ((6, 7), 116, 5, 0x2B), ((1, 11), 117, 3, 0x2C), ((1, 17), 118, 3, 0x2C)])
    return d


# A97 (Z-19): Tauchstelle im Becken der Binge (B6-2)
B6_2_GRUND = ("Am tiefsten Punkt des Beckens, weit unter Euch, glänzt im Licht der Fackeln etwas Goldenes zwischen den "
              "Steinen – der Griff einer Axt, wie es aussieht. Wollt Ihr")


def b6_beute(e, ref):
    t = e.text(eigen="Es ist eine kleine Wurfaxt, kunstvoll mit Gold beschlagen – Zwergenarbeit, kein Rost hat sie angegriffen.")
    aus = e.notiz("Fund")
    e.kette(t, e.item(258), aus)
    return t, aus


# A97 (Z-07): Nihilatio über die Grube (B4-10) und die glühenden Platten (B7-4)
NIHILATIO_SCHWEBEN = ("Steuern lässt sich ein solches Schweben nicht, denn es gibt keine Luft, gegen die man sich stemmen "
                      "könnte: Wer schwebt, treibt nur dorthin, wohin er sich abgestoßen hat, und ohne Halt hängt er "
                      "hilflos auf der Stelle.")
B4_10_NIHILATIO = ("{held} spricht die Formel, und die Schwere fällt von Euch ab wie ein nasser Mantel. " + NIHILATIO_SCHWEBEN
                   + " Also stoßt Ihr Euch einer nach dem anderen kräftig von der Kante ab und treibt langsam über die "
                   "Grube hinweg, bis die Hände die andere Seite zu fassen bekommen.")
B7_4_FRAGE = ("Die Platten unter Euren Füßen beginnen zu glühen. Wollt Ihr der Hitze mit Nihilatio entgehen und über den "
              "Boden schweben?")
B7_4_NIHILATIO = ("{held} spricht die Formel, und kein Fuß berührt mehr die Platten. " + NIHILATIO_SCHWEBEN
                  + " So stoßt Ihr Euch an den Wänden und aneinander ab und gleitet, Stück für Stück, über den glühenden "
                  "Boden hinweg.")
B7_4_SCHWEBEN = "Unter Euch glühen die Platten auf, doch die Hitze erreicht Euch nicht – Ihr schwebt darüber hinweg."


# A97 (Z-01): Motoricus an Bolzenfallen
BOLZEN_FRAGE = ("Ihr kennt die Stelle jetzt: zwei kleine Öffnungen in der Wand, und davor eine Bodenplatte, die ein wenig "
                "anders aussieht als die übrigen.")
BOLZEN_LEER = ("{held} richtet den Blick auf die verdächtige Bodenplatte und drückt sie mit der Kraft des Geistes nieder. "
               "Klackend schnellen von beiden Seiten Bolzen durch den leeren Gang und prallen gegen die Wand. Die Falle ist leer.")
BOLZEN_BEKANNT = "Ihr kennt diese Stelle: Hier sitzt eine Bolzenfalle in der Wand, die Euch schon einmal erwischt hat."
BOLZEN_ENTSCHAERFT = ("{held} lässt die Gruppe zurücktreten und tastet mit der Kraft des Geistes nach dem Auslöser. Ein "
                      "Klicken – und die Bolzen prasseln in den leeren Gang. Mit derselben unsichtbaren Kraft verbiegt {held} "
                      "danach den Spannhebel tief in der Wand: Diese Falle wird niemanden mehr treffen.")


# A97 (Z-05): Nekropathia an den Zwergengräbern (B4-11) und am Zwergenskelett (BZ1-23)
B4_11_GEIST = [
    "{held} spricht die Formel über dem Steinhaufen. Ein fahles Licht sammelt sich über den Steinen und wird zur Gestalt "
    "eines alten Zwerges im Gewand eines Ingerimm-Geweihten, den Bart zu Zöpfen geflochten, die Augen hell wie Glut.",
    "<Lange hat keiner mehr nach uns gefragt>, grollt der Geist. <Wir hielten die Binge, bis der Berg uns nahm. Tief unten, "
    "wo der Boden glüht, liegt der Hort unseres Volkes. Hört gut zu: Er gehört Ingerimm. Wer ihn anrührt, den richtet der "
    "Gott selbst, und die Glut kennt keine Gnade für Diebe. Doch unsere Äxte nehmt, wenn Ihr sie gegen Orks und Finsternis "
    "führt – sie sollen nicht im Grab verrosten.> Dann verblasst das Licht, und die Steine sind wieder nur Steine.",
]
# A97 (T-31, Nutzerentscheidung 22.12.2026): die Gräber erkennen (Geschichte, mit Zwerg in der Gruppe −3), dann beten
B4_11_ERKANNT = ("{held} kniet vor dem Steinhaufen nieder und wischt den Staub von einer der Platten. Hammer und Amboss sind "
                 "darauf eingemeißelt. „Das waren keine einfachen Krieger“, sagt {er} leise. „Hier liegen Geweihte des "
                 "Ingerimm. Wer ihre Ruhe stört, bekommt es mit dem Gott selbst zu tun.“")
B4_11_GEBET = ("Ihr legt die Waffen ab, kniet vor den Gräbern nieder und sprecht ein Gebet für die Toten. Eine Weile ist es "
               "still. Dann spürt Ihr Wärme wie von einer fernen Esse, und als Ihr aufblickt, liegt auf den Steinen vor Euch "
               "eine schwere Kette. An ihr hängt ein kleiner eiserner Hammer, in dessen Kopf ein roter Stein glimmt.")
HAMMERKETTE = 409
B4_11_FREI = ("Ihr nehmt die Axt mit Bedacht vom Steinhaufen. Diesmal bleibt die Erde still – der Geweihte hat sie Euch "
              "gegeben.")
BZ1_23_GEIST = [
    "Kaum hat {held} die Formel gesprochen, da hebt sich ein Schatten aus den Knochen: ein Zwerg in zerbeulter Rüstung, der "
    "sich verwundert umsieht, als suche er noch immer den Ausgang.",
    "<Der Berg hat mich erwischt, nicht die Orks>, brummt er. <Das wenigstens bleibt mir. Hört zu, ihr Lebenden: Östlich "
    "von hier gibt es zwei Wände, die keine sind – Ihr erkennt sie an einem Schlüsselloch im Fels. Ein Knochenschlüssel öffnet "
    "sie, wie ihn die Orks tragen. Und tretet nicht auf die Platte vor der Schrötergrube im Südosten, wenn Ihr den "
    "Schlüssel nicht bei Euch habt. Mein Gold nehmt ruhig mit – wo ich jetzt bin, gibt es nichts zu kaufen.> Lachend "
    "verweht der Schatten.",
]
BZ1_23_TAGEBUCH = ("Der Geist eines Zwerges in den Blutzinnen verriet uns zwei Geheimwände mit Schlüsselloch östlich seines "
                   "Grabes, die ein Knochenschlüssel der Orks öffnet, und warnte vor der Schrötergrube im Südosten.")


def bolzenfalle3(d, nr, feld, sicht, merker, ausloesen=None):
    """Bolzenfalle der Ebene 3 (B3-4): entdecken beim Betreten; Falle 2/3 lösen je einmal aus (ausloesen = (Bedingung, Merker))."""
    e = d.ereignis(f"B3-4-{nr}", f"Bolzenfalle {nr}", wo=f"Feldwechsel auf {feld}",
                   notiz="Entdecken: Sinnesschärfe mit Zuschlag 8 − 3·[Falle 1 entdeckt] − 2·[Falle 2] − 2·[Falle 3]; gelungen: Falle sichtbar (Kachel 0x1f auf "
                         f"{sicht}), AP in Höhe des Zuschlags." + (" Falle 1 hat im Original keinen Auslöseaufruf (F44); mit A39 aus löst sie einmal aus."
                                                                   if nr == 1 else ""))
    st = e.start()
    h = e.held("first")
    st >> h
    neu = e.wenn(C.flag(merker, False))
    h >> neu
    zuschlag = e.zaehler("tmp_zuschlag", "8-3*binge3_bolt_trap_1_discovered-2*binge3_bolt_trap_2_discovered-2*binge3_bolt_trap_3_discovered", op="set")
    neu.true >> zuschlag
    p = e.probe("skill", 51, mod_expr="tmp_zuschlag", wer="ref", ref=h)
    zuschlag >> p
    scharf = None
    if ausloesen:
        bedingung, ausgeloest = ausloesen
        scharf = e.wenn(bedingung, C.flag(ausgeloest, False) if ausgeloest in merker_namen.MERKER else C.zaehler(ausgeloest, "==", 0))
    e.kette(p.success >> e.text("BC2", args=[h.held, P(h, "er")]), e.setze(merker), e.karte(sicht[0], sicht[1], "tile", "0x1f"),
            e.wirkung("ap", "+tmp_zuschlag", ziel="ref", ref=h), scharf)
    if scharf is None:
        return
    p.fail >> scharf
    neu.false >> scharf
    fertig = e.setze(ausgeloest) if ausgeloest in merker_namen.MERKER else e.zaehler(ausgeloest, 1, op="set")
    fertig >> e.setze(merker)
    entdeckt = e.wenn(C.flag(merker))
    scharf.true >> entdeckt
    vorbei = e.text("BC4", args=[h.held, P(h, "er"), P(h, "ihn"), P(h, "er")])
    vorbei >> fertig
    # A97 (Z-01): die entdeckte Falle mit Motoricus aus der Entfernung auslösen
    frage, leer = G.motoricus_falle(e, vorbei, BOLZEN_FRAGE, BOLZEN_LEER)
    entdeckt.true >> frage
    leer >> fertig
    ge = e.probe("attribute", "agility", mod=4, wer="ref", ref=h)
    entdeckt.false >> ge
    ge.success >> e.text("BC5", args=[h.held, P(h, "er")]) >> fertig
    ge.fail >> e.text("BC6", args=[h.held, P(h, "er"), P(h, "er")]) >> e.le("-(1W6+6)", ziel="ref", ref=h) >> fertig


def binge3():
    d = Datei("dungeon_binge3", "static", kuerzel=DUNGEON, prefix="binge3", doku=DOKU + " §7 Ebene 3")
    treppe(d, "B3-1-0-14", "Blick auf die Treppe (0,14) (Objektcode 0x64)", "BINGE2", 1, 14, 3, "Treppe hinauf")
    treppe(d, "B3-1-12-12", "Blick auf die Treppe (12,12) (Objektcode 0x65)", "BINGE4", 12, 11, 2, "Treppe hinab")

    e = d.ereignis("B3-2", "Die Druckplatte", wo="Feldwechsel auf (5,10)", notiz="Schaltet `binge3_pressure_plate_5_10_state` um; bei 1 ist die Bolzenfalle 3 scharf.")
    st = e.start()
    h = e.held("first")
    an = e.wenn(C.flag("binge3_pressure_plate_5_10_state"))
    e.kette(st, h, e.text("BC1", args=[h.held, P(h, "ihm")]), an)
    an.true >> e.setze("binge3_pressure_plate_5_10_state", False)
    an.false >> e.setze("binge3_pressure_plate_5_10_state")

    e = d.ereignis("B3-3", "Der Hebel (6,13)", wo="Blick auf den Hebel (6,13) (Objektcode 0x66 oder 0x6f)",
                   notiz="Schaltet `binge3_lever_6_13_state` um und stellt die Hebelgrafik um (Objekt 0x66 ↔ 0x6f). Bei 0 ist die Bolzenfalle 2 scharf.")
    st = e.start()
    an = e.wenn(C.flag("binge3_lever_6_13_state"))
    st >> an
    an.true >> e.setze("binge3_lever_6_13_state", False) >> e.engine("toggle_lever", 6, 13)
    an.false >> e.setze("binge3_lever_6_13_state") >> e.engine("toggle_lever", 6, 13)

    # Falle 1 hat im Original keinen Auslöseaufruf (F44); Schalter A39 `binge3_first_trap_inactive` – sonst löst sie einmal aus
    bolzenfalle3(d, 1, "(3,18)", (3, 18), "binge3_bolt_trap_1_discovered", (C.regel("binge3_first_trap_inactive", False), "binge3_trap1_fired"))
    bolzenfalle3(d, 2, "(9,16)", (9, 16), "binge3_bolt_trap_2_discovered", (C.flag("binge3_lever_6_13_state", False), "binge3_bolt_trap_2_triggered"))
    bolzenfalle3(d, 3, "(14,18)", (15, 18), "binge3_bolt_trap_3_discovered", (C.flag("binge3_pressure_plate_5_10_state"), "binge3_bolt_trap_3_triggered"))
    e = d.ereignis("B3-4-Blick", "Entdeckte Bolzenfalle", wo="Blick auf eine entdeckte Falle (Objekt 0x6a, K3BOLTRP) auf (3,18), (9,16) oder (15,18)")
    st = e.start()
    h = e.held("first")
    st >> h
    h >> e.text("BC3", args=[h.held])

    e = d.ereignis("B3-5", "Der Fallblock", wo="Feldwechsel auf (18,11), einmalig (`binge3_falling_block_down`)",
                   notiz="Der Block (K3WALL3) senkt sich auf (18,12): die Gruppe sitzt im Raum (16–18, 9–11) fest. Andere Teilgruppen auf (18,11…13) werden auf (18,10) gesetzt "
                         "(Knoten „Gruppen versetzen“).")
    st = e.start()
    w = e.wenn(C.flag("binge3_falling_block_down", False))
    st >> w
    e.kette(w.true >> e.text("BC7"), e.karte(18, 12, "tile", "0x6"), e.karte(18, 13, "tile", "0x4"), e.versetzen("18,11-13", 18, 10), e.setze("binge3_falling_block_down"))
    e = d.ereignis("B3-5-Blick", "Der Block", wo="Blick auf den Block (18,12) (Objektcode 0x6e)")
    e.start() >> e.text("BC8")

    e = d.ereignis("B3-6", "Die Kurbelmechanik", wo="Blick auf die Mechanik (19,10) (Objektcode 0x6b, K3MECHAN)",
                   notiz="Zustand `binge3_crank_state`: 0 ohne Kurbel, 1 Kurbel steckt, 2 gelöst. Ohne Kurbel bzw. am Ende ohne Kette und Seil startet der Luftzähler (`binge3_air_counter` := 1, B3-7). "
                         "Kette: der zweite Block (16,8) hebt sich. Seil: die Gruppe kriecht unter dem Block durch auf (16,7). Schlösser knacken: bester Held nur genannt.")
    st = e.start()
    luft = e.zaehler("binge3_air_counter", 1, op="set")
    z0 = e.wenn(C.zaehler("binge3_crank_state", "==", 0))
    st >> z0
    t0 = e.text("BC0")
    m0 = e.mc("BC9", "BC10")
    z0.true >> t0
    t0 >> m0
    m0.o1 >> e.text("BC11")
    kurbel = e.wenn(C.item(343))
    m0.o2 >> kurbel
    kurbel.false >> e.text("BC24") >> luft
    k = e.held("first", traegt=traegt(343), sonst_erster=True)
    kurbel.true >> k
    e.kette(k, e.text("BC12", args=[k.held, P(k, "er")]), e.item_weg(343, held=k), e.zaehler("binge3_crank_state", 1, op="set"))
    z1 = e.wenn(C.zaehler("binge3_crank_state", "==", 1))
    z0.false >> z1
    t1 = e.text("BC0")
    m1 = e.mc("BC13", "BC14")
    z1.true >> t1
    t1 >> m1
    kurbler = e.held("first")
    m1.o1 >> kurbler
    kurbler >> e.text("BC15", args=[kurbler.held])
    sl = e.held("best", nach=("skill", 48))
    m1.o2 >> sl
    kette = e.wenn(C.item(344))
    e.kette(sl, e.text("BC16", args=[sl.held]), e.text("BC17"), kette)
    kt = e.held("first", traegt=traegt(344), sonst_erster=True)
    kette.true >> kt
    e.kette(kt, e.text("BC18", args=[kt.held]), e.item_weg(344, held=kt), e.stunden(2), e.text("BC19", args=[kt.held]), e.karte(16, 8, "tile", "0x2"),
            e.karte(16, 9, "tile", "0x2"), e.zaehler("binge3_crank_state", 2, op="set"), e.zaehler("binge3_air_counter", 0, op="set"))
    seil = e.wenn(C.item(121))
    kette.false >> seil
    seil.false >> luft
    st_ = e.held("first", traegt=traegt(121), sonst_erster=True)
    seil.true >> st_
    mehr = e.wenn(C.helden(">", 1))
    e.kette(st_, e.text("BC20", args=[st_.held, P(st_, "er")]), e.item_weg(121, held=st_), e.stunden(5), mehr)
    durch = e.reise("BINGE3", 16, 7)
    e.kette(durch, e.zaehler("binge3_crank_state", 2, op="set"), e.zaehler("binge3_air_counter", 0, op="set"))
    mehr.true >> e.text("BC21", args=[st_.held, P(st_, "er"), "{text:BINGE3.LTX#22}", st_.held]) >> durch
    mehr.false >> e.text("BC21", args=[st_.held, P(st_, "er"), "{text:BINGE3.LTX#23}", st_.held]) >> durch

    e = d.ereignis("B3-7", "Stickige Luft", wo="Feldwechsel auf (16,9), (16,10), (16,11), (17,9), (17,10), (17,11), (18,9) oder (18,10), solange `binge3_air_counter` ≠ 0", notiz="Jeder Held 10–20 LE bei 5, 12 und ab 18 bei jedem Schritt. Ohne Kette oder Seil endet das tödlich.")
    st = e.start()
    an = e.wenn(C.zaehler("binge3_air_counter", "!=", 0))
    st >> an
    z = e.zaehler("binge3_air_counter", 1)
    an.true >> z
    vorige = None
    for op, wert, code in (("==", 5, "BC59"), ("==", 12, "BC60"), (">=", 18, "BC61")):
        w = e.wenn(C.zaehler("binge3_air_counter", op, wert))
        (z if vorige is None else vorige.false) >> w
        w.true >> e.text(code) >> e.le("-(1W11+9)")
        vorige = w

    e = d.ereignis("B3-8", "Der Hebel (11,7) – die Fallgrube", wo="Blick auf den Hebel (11,7) (Objektcode 0x66)",
                   notiz="Die Felder x 9–12, y 3–6 werden zur Grube (Objekte K3FLOOR2, Kacheln 0x26–0x29), (9,6) wird die Rampe (0x2c), der Hebel (11,7) wird Wand "
                         "(Kachel 0x2a, also einmalig) – Knoten „Karte ändern“ mit Bereichen. Kampf 168: fünf kleine Gestalten.")
    fall = e.text("BC56", "BC57")
    hebel, gezogen = G.motoricus_hebel(e, fall, "binge3_pit_lever_motoricus_ap")   # A97 (Z-01)
    e.start() >> hebel
    gezogen >> fall
    e.kette(fall, e.setze("binge3_pit_open"), e.karte(9, 3, "tile", "0x29"),
            e.karte("10-12", 3, "tile", "0x28"), e.karte(9, "4-5", "tile", "0x27"), e.karte("10-12", "4-6", "tile", "0x26"),
            e.karte(9, 6, "tile", "0x2c"), e.karte(11, 7, "tile", "0x2a"), e.le("-(1W2+1)"), e.kampf(168))

    e = d.ereignis("B3-9", "Die Rampe aus der Grube", wo="Feldwechsel von (9,5) nach (9,6) (Godot merkt den Schritt auf (9,5))",
                   notiz="Nach 4 Fehlversuchen (`binge3_ramp_failed_attempts`) gibt es keine Probe mehr. Fehlschlag: der Held wird (bei mehreren Helden) abgespalten und auf (9,5) zurückgesetzt.")
    st = e.start()
    w = e.wenn(C.flag("binge3_pit_open"), C.zaehler("binge3_ramp_failed_attempts", "<", 4))
    st >> w
    h = e.held("worst", nach=("attribute", "agility"))
    p = G.besen(e.probe("attribute", "agility", mod_expr="2-binge3_ramp_failed_attempts", wer="ref", ref=h, knapp=True), "aus der Grube")
    w.true >> h
    h >> p
    e.kette(p.fail >> e.text("BC58", args=[h.held]), e.zaehler("binge3_ramp_failed_attempts", 1), e.le("-(1W2+2)", ziel="ref", ref=h), e.teilen(h),
            e.reise("BINGE3", 9, 5, wer="ref", ref=h))

    for eid, wo, merker, code, titel in (("B3-10", "Feldwechsel auf (16,3)", "binge3_plate_16_3_seen", "BC25", "Die Platte bei (16,3)"),
                                               ("B3-11", "Blick auf den Schrank (16,1) (Objektcode 0x6c, K3LOCKER)", "binge3_wardrobe_seen", "BC26", "Der Kleiderschrank")):
        e = d.ereignis(eid, titel, wo=wo + ", einmalig")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        w.true >> e.text(code) >> e.setze(merker)

    e = d.ereignis("B3-12", "Die Truhe des Kobolds Mumpitz", wo="Blick auf die Truhe (14,1) (Objektcode 0x67)",
                   notiz="Unhöflichkeit (tmp_unhoeflich): Angriff +2 (jede Waffe aller Helden Bruchfaktor +1 bis 20, unzerbrechliche ausgenommen – Auswirkung Bruchzähler), "
                         "kein Geschenk oder Wert (Preis × Einheit) ≤ 500 H +1. Abschied (Engine kobold_scatter): 0 → Gruppe nach (18,13); 1 bzw. 2 → Gruppe halbiert, "
                         "auf (18,13) und (11,6) bzw. (9,4) in Ebene 2 und (18,5) in Ebene 4; ≥ 3 → jeder Held einzeln nacheinander auf (10,1), (18,13), (11,6) (Ebene 3), "
                         "(9,4) (Ebene 2), (18,5), (2,1) (Ebene 4) – ein siebter Held läse über das Tabellenende hinaus (Original-Fehler). "
                         "(9,4) in Ebene 2 ist eine geschlossene Kammer (ein Feld); A66 aus (G20.3, Forum C-18): statt dorthin auf (11,6) in Ebene 3. "
                         "Rätsel: 3 Versuche, richtig, wenn die Eingabe mit „ELCH“ beginnt.")
    st = e.start()
    erst = e.wenn(C.flag("binge3_kobold_met", False))
    st >> erst
    geloest = e.wenn(C.flag("binge3_kobold_riddle_solved"))
    erst.false >> geloest
    geloest.true >> e.text("BC28")
    geloest.false >> e.spoil(0x27)
    t, m = e.janein("BC27")
    erst.true >> t
    unh = e.zaehler("tmp_unhoeflich", 0, op="set")
    m.o1 >> unh
    t29 = e.text("BC29", "BC30", bild=("BINGEACT.NVF", 0))
    m1 = e.mc("BC31", "BC32", "BC33")
    e.kette(unh, t29, e.text("BC0"), m1)
    s2 = e.text("BC36", "BC0")

    def angriff(weiter):
        k = e.text("BC35")
        e.kette(k, e.wirkung("weapon_break", "+1", slots="all"), e.zaehler("tmp_unhoeflich", 2), weiter)
        return k

    m1.o1 >> s2
    m1.o2 >> e.text("BC34") >> s2
    m1.o3 >> angriff(s2)
    m2 = e.mc("BC37", "BC38", "BC33")
    s2 >> m2
    s3 = e.text("BC43", "BC0")
    m2.o1 >> e.text("BC39") >> e.zaehler("tmp_unhoeflich", 1) >> s3
    m2.o3 >> angriff(s3)
    wer = e.text("BC40")
    g = e.held("choose")
    m2.o2 >> wer
    wer >> g
    geben = e.item_geben(held=g)
    puff = e.text("BC42", args=[g.held])
    puff >> s3
    e.kette(g, e.text("BC41", args=[g.held]), geben)
    wert = e.wenn(C.gegeben(geben, preis=500))
    geben.accepted >> wert
    wert.true >> puff
    knauser = e.zaehler("tmp_unhoeflich", 1)
    knauser >> puff
    wert.false >> knauser
    geben.cancelled >> knauser
    m3 = e.mc("BC44", "BC37", "BC45")
    s3 >> m3
    s4 = e.text("BC49")
    m3.o1 >> e.text("BC46") >> s4
    m3.o2 >> e.text("BC47") >> s4
    m3.o3 >> e.text("BC48") >> s4
    r = e.raetsel("BC53", antworten=["ELCH"], anfang=True, versuche=3)
    e.kette(s4, e.text("BC52"), r)
    abschied = e.text("BC50")
    zerstreuen = e.ausblenden()
    e.kette(zerstreuen, e.text("BC51"), e.setze("binge3_kobold_met"), e.engine("kobold_scatter", "tmp_unhoeflich"), e.einblenden())
    # A97 (Z-13, Nutzerentscheidung 15.12.2026): Illusionen zerstören bricht den Abschiedszauber – der Kobold ist
    # beeindruckt, gibt einen Heiltrank aus seiner Truhe und lässt die Gruppe zu Fuß gehen (25 AP, keine Strafe)
    m_ab = e.mc("=die Augen schließen?", G.zauber_option("den Zauber des Kobolds mit Illusionen zerstören brechen?", G.ILLUSION))
    abschied >> m_ab
    m_ab.o1 >> zerstreuen
    ein, k, ok = G.zauber_versuch(e, G.ILLUSION, G.ILLUSION_AE, zerstreuen)
    m_ab.o2 >> ein
    e.kette(ok.true >> e.text(eigen=KOBOLD_GEBROCHEN.format(held="{hero:%s}" % k.id)), e.item(145),
            e.setze("binge3_kobold_met"), e.setze("binge3_kobold_spell_broken"), e.ap(25, ziel="ref", ref=k))
    ok.false >> e.text(eigen=KOBOLD_LACHT) >> zerstreuen
    e.kette(r.correct >> e.text("BC54"), e.item(201), e.setze("binge3_kobold_riddle_solved"), abschied)
    falsch = e.text("BC55")
    r.wrong >> falsch
    r.cancelled >> falsch
    falsch >> abschied

    truhen(d, "B3-13", "Blick auf die Truhe (Objektcode 0x67)", [((3, 10), 36), ((1, 5), 37), ((3, 5), 38), ((14, 6), 39)])
    rattenloch(d, "B3-14-0-3", "(0,3)", 1)
    rattenloch(d, "B3-14-9-10", "(9,10)", 2)
    kamin(d, "B3-14-Kamin", 11)
    tueren(d, "B3-15", "Blick auf eine Tür (Objektcode 1)", [
        ((4, 1), 119, 2, 0x2D), ((4, 3), 120, 2, 0x2D), ((2, 7), 121, 3, 0x2E), ((6, 8), 122, 5, 0x2D), ((2, 14), 123, 4, 0x2D), ((1, 15), 136, 5, 0x2E),
        ((8, 8), 137, 3, 0x2D), ((9, 7), 138, 2, 0x2E), ((12, 9), 139, 1, 0x2E), ((8, 12), 140, 5, 0x2D), ((18, 15), 141, 7, 0x2E), ((16, 5), 142, 7, 0x2E),
        ((11, 1), 143, 13, 0x2D)], notiz="Tür 143: Schlüssel 1000 (ungültige Item-Nummer). Das Bett (18,1) (Objekt 0x6d) reagiert nicht.")
    return d


KOBOLD_GEBROCHEN = ("{held} spricht die Formel. Die Müdigkeit verfliegt, und Ihr steht hellwach vor dem Kobold, dessen Arme "
                    "mitten in der Bewegung erstarren. „Iiih! Das… das gilt nicht!“ Mumpitz stampft mit dem Fuß auf, dann "
                    "kichert er widerwillig. „Na schön, wer Mumpitz die Schau stiehlt, verdient ein Geschenk.“ Er kramt in der "
                    "Truhe, drückt Euch eine Phiole in die Hand und weist zur Tür. „Und jetzt raus – zu Fuß, wie gewöhnliche "
                    "Leute!“")
KOBOLD_LACHT = "„Hihiii, das kitzelt!“ Der Kobold kreist weiter mit den Armen, und die Müdigkeit kehrt zurück."
NICHT_ZWERGE = [1, 2, 3, 4, 5, 7, 8, 9, 10, 11, 12]


B4_10_HAKEN = ("Kurz vor dem Grubenrand strauchelt {held}. Doch der Wurfhaken greift am Rand, und das Seil strafft sich: Statt in die "
               "Tiefe zu stürzen, prallt {er} nur gegen die Grubenwand und kommt am Seil wieder herauf.")


def seil_da():
    """Seil = Item 121 in der Gruppe oder ein Magier mit Stabzauber-Stufe ≥ 3."""
    return [C.item(121), C.wert("staff_level", "best", ">=", 3)]


def binge4():
    d = Datei("dungeon_binge4", "static", kuerzel=DUNGEON, prefix="binge4", doku=DOKU + " §7 Ebene 4")
    treppe(d, "B4-1-12-12", "Blick auf die Treppe (12,12) (Objektcode 0x66)", "BINGE3", 11, 12, 1, "Treppe hinauf")
    treppe(d, "B4-1-0-18", "Blick auf die Treppe (0,18) (Objektcode 0x67)", "BINGE5", 1, 18, 3, "Treppe hinab")

    e = d.ereignis("B4-2", "Die Latrine", wo="Feldwechsel auf (11,7)")
    st = e.start()
    zwerg_da = e.wenn(C.klasse(6))
    e.kette(st, e.text("BD3"), zwerg_da)
    zw = e.held("first", typen=[6])
    zwerg_da.true >> zw
    nz = e.held("first", typen=NICHT_ZWERGE)
    zw >> nz
    nz >> e.text("BD4", args=[nz.held, zw.held, P(nz, "er")])

    e = d.ereignis("B4-3", "Das Skelett mit dem Beutel", wo="Blick auf das Skelett (17,5) (Objektcode 0x69, K4SKELET), bis zum Sieg (`binge4_skeleton_defeated`)",
                   notiz="Tagebuch BD38 mit BD36 als eingesetztem Text.")
    st = e.start()
    w = e.wenn(C.flag("binge4_skeleton_defeated", False))
    st >> w
    k = e.kampf171((116, 1))
    w.true >> k
    h = e.held("first")
    k.won >> h
    e.kette(h, e.text("BD35", "BD36", "BD37", args=[h.held, h.held]), e.tagebuch("BD38", args=["{text:BINGE4.LTX#36}"]), e.setze("binge4_skeleton_defeated"))

    e = d.ereignis("B4-4", "Die Lore", wo="Blick auf die Lore (2,10) (Objektcode 0x6b, K4LORRY)",
                   notiz="Fahrer = Träger der Wagenschmiere (Item 342), sonst erster marschfähiger Held. Bei mehreren Helden fährt er als eigene Gruppe; die Lore verschwindet "
                         "(Kachel (2,10) := 0x2c). Fahrt nach Osten (`binge4_lorry_position` = x-Position, 0xff = vorbei): bei x = 6, 9, 13 Absprung möglich, GE mit Zuschlag x/3, "
                         "misslungen x/3 LE, in jedem Fall +x AP, der Fahrer landet auf (x,9). Bis zum Ende (x = 16): der Fahrer fällt auf 4 LE (nur wenn er mehr hat), "
                         "+30 AP, landet auf (16,9); der Prellbock (16,10) ist danach zerstört.")
    st = e.start()
    h = e.held("first", traegt=traegt(342), sonst_erster=True)
    erst = e.wenn(C.zaehler("binge4_lorry_seen", "==", 0))
    e.kette(st, h, erst)
    schmiere = e.wenn(C.item(342))
    erst.true >> e.text("BD8") >> e.setze("binge4_lorry_seen") >> schmiere
    erst.false >> schmiere
    t9, m9 = e.janein("BD9")
    schmiere.true >> t9
    t11, m11 = e.janein("BD11")
    e.kette(m9.o1 >> e.text("BD10", args=[h.held]), e.item_weg(342, held=h), t11)
    fahrt = e.text("BD12", args=[h.held])
    m11.o1 >> fahrt
    stufe = e.kette(fahrt, e.teilen(h), e.karte(2, 10, "tile", "0x2c"))
    crash = e.text("BD16")
    vorbei = e.zaehler("binge4_lorry_position", 0xFF, op="set")
    crash >> vorbei
    for x in (6, 9, 13):
        pos = e.zaehler("binge4_lorry_position", x, op="set")
        t13, m13 = e.janein("BD13", args=[h.held])
        # A97 (FZ-1, Nutzerentscheidung 22.12.2026): die Bremse ziehen, solange der Hebel heil ist
        heil = G.mehr_inhalt(e, C.zaehler("tmp_lorry_brake_broken", "==", 0))
        e.kette(stufe, pos, heil)
        heil.false >> t13
        m_br = e.mc("=Ja", "=Nein, an der Bremse ziehen!", "=Nein, weiterfahren!")
        heil.true >> e.text("BD13", args=[h.held]) >> m_br
        br = e.probe("skill", G.FAHRZEUGE, mod=x // 3, wer="ref", ref=h)
        m_br.o2 >> br
        e.kette(br.success >> e.text(eigen=LORE_GEBREMST.format(held=h.held, er=P(h, "er"), Er=P(h, "Er"))),
                e.wirkung("ap", "+30", ziel="ref", ref=h), e.reise("BINGE4", x, 9, wer="ref", ref=h), crash)
        br.fail >> e.text(eigen=LORE_HEBEL.format(held=h.held, er=P(h, "er"))) >> e.zaehler("tmp_lorry_brake_broken", 1, op="set") >> t13
        p = G.besen(e.probe("attribute", "agility", mod=x // 3, wer="ref", ref=h), "von der Lore")
        m13.o1 >> p
        m_br.o1 >> p
        landen = e.wirkung("ap", f"+{x}", ziel="ref", ref=h)
        e.kette(landen, e.reise("BINGE4", x, 9, wer="ref", ref=h), crash)
        p.auto >> landen
        p.success >> e.text("BD14") >> landen
        p.fail >> e.text("BD15") >> e.le(-(x // 3), ziel="ref", ref=h) >> landen
        stufe = e.notiz("weiter rollt die Lore")
        m13.o2 >> stufe
        m_br.o3 >> stufe
    ende = e.zaehler("binge4_lorry_position", 16, op="set")
    stufe >> ende
    e.kette(ende, e.text("BD16", "BD17", args=[h.held, P(h, "er"), P(h, "er")]), e.le("-max(0, le-4)", ziel="ref", ref=h), e.ap(30, ziel="ref", ref=h),
            e.reise("BINGE4", 16, 9, wer="ref", ref=h), e.zaehler("binge4_lorry_position", 0xFF, op="set"))

    e = d.ereignis("B4-5-1-10", "Der Prellbock (1,10)", wo="Blick auf (1,10) (Objektcode 0x6a, K4BUFFER)")
    e.start() >> e.text("BD5")
    e = d.ereignis("B4-5-16-10", "Der Prellbock (16,10)", wo="Blick auf (16,10) (Objektcode 0x6a, K4BUFFER)")
    st = e.start()
    gefahren = e.wenn(C.zaehler("binge4_lorry_position", "!=", 0))
    st >> gefahren
    gefahren.true >> e.text("BD6")
    gefahren.false >> e.text("BD7")

    e = d.ereignis("B4-6", "Die Erzrutsche", wo="Blick auf die Rutsche (14,11) (Objektcode 0x72, K4SLIDE)",
                   notiz="Nur mit mindestens zwei verfügbaren Helden (ein NPC zählt nicht mit). Der Held mit der höchsten Neugier landet als eigene Gruppe auf (14,13).")
    st = e.start()
    zwei = e.wenn(C.engine("available_heroes_without_npc_at_least", 2))
    st >> zwei
    t, m = e.janein("BD18")
    zwei.true >> t
    h = e.held("best", nach=("negative", "curiosity"))
    m.o1 >> h
    e.kette(h, e.text("BD19", args=[h.held, P(h, "er"), P(h, "gen")]), e.teilen(h), e.reise("BINGE4", 14, 13, wer="ref", ref=h))

    e = d.ereignis("B4-7", "Der Erzhaufen", wo="Blick auf (14,12) (Objektcode 0x71, K4ORE)", notiz="Erzklumpen beliebig oft.")
    menue = e.text("BD0")
    m = e.mc("BD20", "BD21", abbruch=True)
    e.kette(e.start(), menue, m)
    m.o1 >> e.text("BD22") >> e.item(181) >> menue
    m.o2 >> e.minuten(10) >> e.text("BD23") >> menue

    e = d.ereignis("B4-8", "Die Werkzeugwand", wo="Feldwechsel auf (18,17)")
    menue = e.text("BD24")
    m = e.mc("BD25", "BD26", abbruch=True)
    e.kette(e.start(), menue, m)
    m.o1 >> e.text("BD27") >> menue
    m.o2 >> e.text("BD28") >> menue

    e = d.ereignis("B4-9", "Die Schmiede", wo="Blick auf die Esse (16,18) (Objektcode 0x6c, K4FORGE)",
                   notiz="W2: 1 = der beste Musikant hämmert, bis ihm der erste (ist das der Musikant: der zweite) marschfähige Held die Zange entreißt; "
                         "2 = der Neugierigste steckt im Abzug fest.")
    st = e.start()
    w2 = e.zaehler("tmp_w2", "1W2", op="set")
    eins = e.wenn(C.zaehler("tmp_w2", "==", 1))
    e.kette(st, w2, eins)
    mus = e.held("best", nach=("skill", 47))
    eins.true >> mus
    mehr = e.wenn(C.helden(">", 1))
    e.kette(mus, e.text("BD29", args=[mus.held]), e.minuten(5), mehr)
    andrer = e.held("first", nr=2)    # zweiter marschierender Held
    mehr.true >> andrer
    andrer >> e.text("BD30", args=[andrer.held, P(andrer, "er"), mus.held])
    neug = e.held("best", nach=("negative", "curiosity"))
    eins.false >> neug
    mehr2 = e.wenn(C.helden(">", 1))
    e.kette(neug, e.text("BD31", args=[neug.held]), mehr2)
    mehr2.true >> e.minuten(5) >> e.text("BD32", args=[neug.held])
    mehr2.false >> e.minuten(30) >> e.text("BD33", args=[neug.held])

    e = d.ereignis("B4-10-Hebel", "Der Hebel der Grube", wo="Blick auf den Hebel (10,13) (Objektcode 0x6e, K4LEVER)",
                   notiz="Abdecken geht nur, wenn niemand in der Grube (11,14) steht.")
    st = e.start()
    zu = e.wenn(C.flag("binge4_pit_covered"))
    st >> zu
    # A97 (Z-01): von Hand oder mit Motoricus – nur dort, wo sich der Hebel bewegt
    auf = e.karte(11, 14, "tile", "0x34")
    hebel, gezogen = G.motoricus_hebel(e, auf, "binge4_pit_lever_motoricus_ap")
    zu.true >> hebel
    gezogen >> auf
    auf >> e.setze("binge4_pit_covered", False)
    besetzt = e.wenn(C.engine("group_on_field", 11, 14))
    zu.false >> besetzt
    besetzt.true >> e.text("BD34")
    decken = e.karte(11, 14, "tile", "0x3")
    hebel, gezogen = G.motoricus_hebel(e, decken, "binge4_pit_lever_motoricus_ap")
    besetzt.false >> hebel
    gezogen >> decken
    decken >> e.setze("binge4_pit_covered")

    e = d.ereignis("B4-10-Grube", "Die Grube", wo="Blick auf die Grube (11,14) (Objektcode 0x6f, K4PIT); (9,14)/(10,14) bzw. (12,14)/(13,14) merken die Anlaufseite (10 bzw. 12)",
                   notiz="Liegt eine Gruppe in der Grube und ist ein Seil da, zuerst die Bergung ({pit_hero} = Held in der Grube, Genitiv im Text). Sprung gelungen: der Springer "
                         "(angeseilt die ganze Gruppe) landet auf der anderen Seite (x = 12 bzw. 10, Engine pit_cross). Ohne Seil misslungen: der Held stirbt (Schaden = LE) und "
                         "liegt als eigene Gruppe in der Grube (Engine pit_fall). Seil auch durch einen Magier mit Stabzauber-Stufe ≥ 3.")
    st = e.start()
    seil = e.wenn(*seil_da(), oder=True)
    st >> seil
    bergen = e.wenn(C.engine("group_on_field", 11, 14))
    seil.true >> bergen
    t39 = e.text("BD39")
    # A97 (Z-07): dritte Antwort Nihilatio – die ganze Gruppe schwebt hinüber
    m39 = e.mc("=Ja", "=Nein", G.zauber_option("Mit Nihilatio über die Grube schweben", G.NIHILATIO))
    t39 >> m39
    ein, k, ok = G.zauber_versuch(e, G.NIHILATIO, G.NIHILATIO_AE, t39)
    m39.o3 >> ein
    ok.false >> t39
    ap_ein, ap_aus = G.einmal_ap(e, "binge4_pit_nihilatio_ap", G.NIHILATIO_AP, ref=k)
    e.kette(ok.true >> e.text(eigen=B4_10_NIHILATIO.format(held="{hero:%s}" % k.id)), ap_ein)
    ap_aus >> e.engine("pit_cross", "party")
    t48, m48 = e.janein("BD48", args=["{pit_hero:gen}"])
    bergen.true >> t48
    bergen.false >> t39
    holer = e.held("first")
    m48.o1 >> holer
    e.kette(holer, e.text("BD49", args=[holer.held, "{pit_hero:gen}"]), e.vereinen((11, 14)), t39)
    m48.o2 >> t39
    seil.false >> t39
    mehr = e.wenn(C.helden(">", 1))
    m39.o1 >> mehr
    sp = e.held("choose")
    mehr.true >> e.text("BD40") >> sp
    mehr.false >> sp
    mit = e.wenn(*seil_da(), oder=True)
    sp >> mit
    t41, m41 = e.janein("BD41", args=[sp.held])
    mit.true >> t41
    pa = G.besen(e.probe("attribute", "agility", mod=3, wer="ref", ref=sp), "über die Grube")
    m41.o1 >> e.text("BD42", args=[sp.held, P(sp, "er")]) >> pa
    quer = e.engine("pit_cross", "party")
    e.kette(pa.success >> e.text("BD44", "BD45", args=[sp.held, sp.held, P(sp, "ihm")]), quer)
    pa.auto >> e.text("BD45", args=[sp.held, P(sp, "ihm")]) >> quer   # auf dem Besen: kein Sprung, gleich das Seil
    pa.fail >> e.text("BD46", args=[sp.held, P(sp, "er"), P(sp, "ihn")]) >> e.le("-(1W2+1)", ziel="ref", ref=sp)
    po = G.besen(e.probe("attribute", "agility", mod=5, wer="ref", ref=sp), "über die Grube")
    m41.o2 >> e.text("BD43", args=[sp.held]) >> po
    mit.false >> po
    allein = e.engine("pit_cross", "hero", ziel="ref", ref=sp)
    po.success >> e.text("BD44", args=[sp.held]) >> allein
    po.auto >> allein
    sturz = G.sofort_tod(e)
    # A97: Wurfhaken und Seil retten den Springer (auch mit A91 DSA2)
    haken, ja, nein = G.wurfhaken(e)
    po.fail >> haken
    ja >> e.text(eigen=B4_10_HAKEN.format(held=sp.held, er=P(sp, "er"))) >> e.le("-1W6", ziel="ref", ref=sp, grenze=1)
    t47 = e.text("BD47", args=[sp.held])
    for aus in nein:
        aus >> t47
    t47 >> sturz
    e.kette(sturz.true >> e.le("-le", ziel="ref", ref=sp), e.engine("pit_fall", ziel="ref", ref=sp))
    # A91 modern: der Sturz verletzt schwer, der Held klettert auf seiner Seite wieder heraus
    sturz.false >> e.text(eigen=f"Mit zerschundenen Gliedern klettert {sp.held} mühsam wieder aus der Grube.") \
        >> e.le("-3W6", ziel="ref", ref=sp, grenze=1)

    e = d.ereignis("B4-11", "Ein Zwergengrab mit Axt", wo="Blick auf ein Grab mit Objektcode 0x70 (K4GRAVE): (1,13), (4,12), (5,12), (6,12), (4,14), (5,14), (6,14)",
                   notiz="Jedes der sieben Gräber hat eine Axt. Ingerimm −100 und Hausverbot gelten im Original auch ohne Platz für die Axt; "
                         "A108 modern erst, wenn die Axt genommen ist (ohne Platz bleibt sie liegen, ohne Folgen). Danach wird das Grab umgebaut "
                         "(Kachel 0x3c–0x3f, Objektcode 0x73 – „Karte ändern“ auf dem auslösenden Feld, gleiche Drehung).")
    st = e.start()
    t = e.text("BD50", "BD51")
    # A97 (Z-05): mit Nekropathia den toten Zwerg befragen; er gibt die Äxte frei (kein Frevel beim Nehmen)
    m = e.mc("=Ja", "=Nein", G.zauber_option("Mit Nekropathia den Toten befragen", G.NEKROPATHIA),
             ("=Ein Gebet für die Toten sprechen", [C.regel(G.MEHR_SCHALTER, False), C.flag("binge4_dwarf_graves_recognised"),
                                                    C.flag("binge4_dwarf_graves_prayed", False),
                                                    C.flag("finster_banned_dwarves_angry", False)]))
    m.d["options"][2]["requires"]["conditions"].append(C.flag("binge4_dwarf_ghost_called", False))
    # A97 (T-31): beim ersten Blick auf ein Grab Geschichte des Besten; ein Zwerg in der Gruppe erleichtert um 3
    mehr = G.mehr_inhalt(e, C.flag("binge4_dwarf_graves_examined", False))
    st >> mehr
    mehr.false >> t
    ges = e.probe("skill", G.GESCHICHTE, mod_expr="-min(3*count_class(6),3)")
    mehr.true >> e.setze("binge4_dwarf_graves_examined") >> ges
    ges.fail >> t
    e.kette(ges.success, e.text(eigen=B4_11_ERKANNT.format(held=ges.held, er=P(ges, "er"))), e.setze("binge4_dwarf_graves_recognised"),
            e.ap(20, ziel="ref", ref=ges), t)
    e.kette(m.o4, e.text(eigen=B4_11_GEBET), 
            G.fund(e, HAMMERKETTE, danach=[e.setze("binge4_dwarf_graves_prayed"), e.gott(11, 50)]))
    t >> m
    frei = e.wenn(C.flag("binge4_dwarf_ghost_blessing"))
    nehmen = e.item(135)
    e.kette(m.o1 >> frei)
    frei.true >> e.text(eigen=B4_11_FREI) >> nehmen
    umbau = e.karte("trigger", 0, "tile", "0x3c", ab="0x36")
    original = e.wenn(C.regel("dwarf_grave_sacrilege_without_axe"))
    frei.false >> original
    e.kette(original.true >> e.text("BD53"), e.gott(11, -100), e.setze("finster_banned_dwarves_angry"), nehmen)
    # A108 modern: Frevel erst mit der Axt im Gepäck; passt sie nicht, bleibt sie ohne Folgen liegen
    frevel = e.item(135)
    original.false >> frevel
    e.kette(frevel >> e.text("BD53"), e.gott(11, -100), e.setze("finster_banned_dwarves_angry"), umbau)
    nehmen >> umbau
    ein, _, gut, zornig = G.tote_befragen(e, t, B4_11_GEIST, "binge4_dwarf_ghost_called")
    m.o3 >> ein
    gut >> e.setze("binge4_dwarf_ghost_blessing") >> t
    zornig >> t
    e = d.ereignis("B4-11-leer", "Ein Zwergengrab ohne Axt", wo="Blick auf ein Grab mit Objektcode 0x73",
                   notiz="Das Grab verschwindet (Kachel 1–4 – „Karte ändern“ auf dem auslösenden Feld, gleiche Drehung), dann Kampf gegen einen untoten Zwerg (95).")
    st = e.start()
    t, m = e.janein("BD52")
    st >> t
    e.kette(m.o1 >> e.text("BD54"), e.gott(11, -300), e.setze("finster_banned_dwarves_angry"), e.karte("trigger", 0, "tile", "0x1", ab="0x3c"), e.kampf171((95, 1)))

    e = d.ereignis("B4-12", "Der Altar Tordols", wo="Blick auf (1,16) (Objektcode 0x74, K4ALTAR)",
                   notiz="Leser = bester Held in Alte Sprachen; jeder verfügbare Zwerg in der Gruppe erleichtert die Probe um 1 (Formel count_class(6)).")
    st = e.start()
    t, m = e.janein("BD55")
    st >> t
    h = e.held("best", nach=("skill", 33))
    p = e.probe("skill", 33, mod_expr="4-count_class(6)", wer="ref", ref=h)
    m.o1 >> h
    h >> p
    p.success >> e.text("BD57", args=[h.held])
    p.fail >> e.text("BD56")

    for eid, titel, wo, frage, zeit1, zeit2 in (
            ("B4-13-Geröll", "Geröll", "Blick auf Geröll (Objektcode 0x64, K4RUBBLE; 10 Felder)", "BD58", 90, 45),
            ("B4-13-Gang", "Ein verschütteter Gang", "Blick auf einen verschütteten Gang (Objektcode 0x65, K4WALL2), außer (3,4) und (3,6)", "BD63", 180, 90)):
        e = d.ereignis(eid, titel, wo=wo,
                       notiz="Danach ist das Feld frei (Kachel und Objekt auf Boden – Engine clear_rubble für das Feld des Blicks). Eine Schaufel (Item 73): "
                             f"+{zeit1} Min., +3 AP; zwei oder mehr: +{zeit2} Min., beide +2 AP.")
        st = e.start()
        t, m = e.janein(frage)
        st >> t
        zwei = e.wenn(C.item(73, 2))
        m.o1 >> zwei
        a = e.held("first")
        zwei.true >> a
        b2 = e.held("first", ohne=a)
        a >> b2
        e.kette(b2, e.text("BD61", "BD62", args=[a.held, b2.held]), e.minuten(zeit2), e.ap(2, ziel="ref", ref=a), e.ap(2, ziel="ref", ref=b2), e.engine("clear_rubble"))
        eine = e.wenn(C.item(73))
        zwei.false >> eine
        a1 = e.held("first")
        eine.true >> a1
        e.kette(a1, e.text("BD60", "BD62", args=[a1.held]), e.minuten(zeit1), e.ap(3, ziel="ref", ref=a1), e.engine("clear_rubble"))
        eine.false >> e.text("BD59") >> e.minuten(10)

    e = d.ereignis("B4-14", "Der völlig eingestürzte Stollen", wo="Blick auf (3,4) oder (3,6) (Objektcode 0x65)",
                   notiz="Die ersten drei Versuche (`binge4_collapsed_tunnel_attempts`) bringen AP: gelungen +5, misslungen +10. Der Stollen bleibt unpassierbar.")
    st = e.start()
    t, m = e.janein("BD64")
    st >> t
    h = e.held("first")
    p = e.probe("attribute", "agility", mod=0, wer="ref", ref=h)
    e.kette(m.o1 >> e.minuten(20), h, p)
    for port, code, ap, schaden in ((p.success, "BD66", 5, None), (p.fail, "BD67", 10, "-(1W3+3)")):
        k = port >> e.text("BD65", code, args=[h.held])
        if schaden:
            k = k >> e.le(schaden, ziel="ref", ref=h)
        w = e.wenn(C.zaehler("binge4_collapsed_tunnel_attempts", "<", 3))
        k >> w
        w.true >> e.ap(ap, ziel="ref", ref=h) >> e.zaehler("binge4_collapsed_tunnel_attempts", 1)

    e = d.ereignis("B4-15", "Der morsche Deckenbalken", wo="Feldwechsel auf (7,7), bis der Balken gefallen ist (`binge4_beam_fallen`)",
                   notiz="Solange niemand gewarnt hat (`binge4_party_warned_of_beam`), legen die Helden der Reihe nach Sinnesschärfe +6 ab; der erste Erfolg warnt (+10 AP). "
                         "Dann je Held W100 ≤ 10 (gewarnt: ≤ 5): der Balken fällt (einmalig), GE −2: misslungen W5 LE; in jedem Fall +10 AP.")
    st = e.start()
    w = e.wenn(C.flag("binge4_beam_fallen", False))
    st >> w
    gewarnt = e.wenn(C.flag("binge4_party_warned_of_beam"))
    w.true >> gewarnt
    p = e.probe("skill", 51, mod=6, wer="all", regel="any")
    gewarnt.false >> p
    z5 = e.je_held(5)
    z10 = e.je_held(10)
    gewarnt.true >> z5
    e.kette(p.success >> e.text("BD68", args=[p.held]), e.ap(10, ziel="ref", ref=p), e.setze("binge4_party_warned_of_beam"), z5)
    p.fail >> z10
    for z in (z5, z10):
        noch = e.wenn(C.flag("binge4_beam_fallen", False))
        z.hit >> noch
        g = e.probe("attribute", "agility", mod=-2, wer="ref", ref=z)
        noch.true >> e.setze("binge4_beam_fallen") >> g
        e.kette(g.fail >> e.text("BD69", "BD70", args=[z.held, z.held, P(z, "er")]), e.le("-(1W5+3)", ziel="ref", ref=z), e.ap(10, ziel="ref", ref=z))
        g.success >> e.text("BD71", args=[z.held]) >> e.ap(10, ziel="ref", ref=z)

    e = d.ereignis("B4-16", "Beute (1,7)", wo="Feldwechsel auf (1,7), bis der Beutesatz leer ist (`binge4_loot_1_7_empty`)")
    st = e.start()
    w = e.wenn(C.flag("binge4_loot_1_7_empty", False))
    st >> w
    leer = e.wenn(C.engine("stock_empty", "spoil_40"))
    e.kette(w.true >> e.spoil(0x28), leer)
    leer.true >> e.setze("binge4_loot_1_7_empty")
    truhen(d, "B4-16", "Blick auf die Truhe (Objektcode 0x6d)", [((14, 18), 40), ((12, 16), 41), ((12, 18), 42)])
    kamin(d, "B4-17", 12)
    tueren(d, "B4-18", "Blick auf eine Tür (Objektcode 1)", [
        ((18, 10), 144, 10, 0x3B), ((16, 15), 145, 3, 0x3B), ((14, 15), 146, 3, 0x3B), ((13, 14), 147, 5, 0x3A), ((9, 14), 148, 5, 0x3A), ((9, 17), 149, 3, 0x3A),
        ((8, 13), 150, 4, 0x3B), ((7, 16), 151, 7, 0x3A), ((7, 18), 152, 6, 0x3A), ((3, 13), 153, 8, 0x3A), ((2, 15), 154, 9, 0x3B)])
    return d


def binge5():
    d = Datei("dungeon_binge5", "static", kuerzel=DUNGEON, prefix="binge5", doku=DOKU + " §7 Ebene 5")
    treppe(d, "B5-1-0-18", "Blick auf die Treppe (0,18) (Objektcode 0x66)", "BINGE4", 1, 18, 3, "Treppe hinauf")
    e = d.ereignis("B5-1-11-18", "Treppe hinab in den Schacht", wo="Blick auf die Treppe (11,18) (Objektcode 0x66)",
                   notiz="Wasserrad gedreht (`binge5_water_wheel_turned`): BINGE6A (Dungeon 14, Becken leer), sonst BINGE6B (Dungeon 15, voll).")
    st = e.start()
    rad = e.wenn(C.flag("binge5_water_wheel_turned"))
    st >> rad
    rad.true >> e.reise("BINGE6A", 1, 18, blick=3)
    rad.false >> e.reise("BINGE6B", 1, 18, blick=3)

    e = d.ereignis("B5-2", "Der Hinterhalt", wo="Feldwechsel auf (6,3)",
                   notiz="Bis zum Sieg (`binge5_ambush_defeated`). Danach bei jedem Betreten erneut Beutesatz 0x29, bis er leer ist (`binge5_ambush_loot_empty`).")
    st = e.start()
    sieg = e.wenn(C.flag("binge5_ambush_defeated"))
    st >> sieg
    k = e.kampf171((115, 1), (95, 5, 1))
    sieg.false >> e.text("BE12") >> k
    beute = e.spoil(0x29)
    leer = e.wenn(C.engine("stock_empty", "spoil_41"))
    beute >> leer
    leer.true >> e.setze("binge5_ambush_loot_empty")
    k.won >> e.setze("binge5_ambush_defeated") >> beute
    rest = e.wenn(C.flag("binge5_ambush_loot_empty", False))
    sieg.true >> rest
    rest.true >> beute

    e = d.ereignis("B5-3", "Der Feuerschlund", wo="Blick auf (2,3) (Objektcode 0x64, K5ABYSS)",
                   notiz="Jeder geworfene Gegenstand (1 Stück) ist weg und bringt Ingerimm +10. Lässt er sich nicht ablegen (persönlich): BE10. Feuerpulver (Item 315): "
                         "① die Gruppe flieht auf (4,4), ② jeder Held W11 LE.")
    st = e.start()
    seil = e.wenn(*seil_da(), oder=True)
    st >> seil
    t1 = e.text("BE0")
    m1 = e.mc("BE1", "BE2")
    seil.true >> t1
    t1 >> m1
    t2, m2 = e.janein("BE0", "BE1")
    seil.false >> t2
    wer = e.text("BE3")
    m1.o1 >> wer
    m2.o1 >> wer
    w = e.held("choose")
    wer >> w
    g = e.item_geben(held=w)
    e.kette(w, e.text("BE4", args=[w.held]), g)
    g.rejected >> e.text("BE10")
    pulver = e.wenn(C.gegeben(g, item=315))
    g.accepted >> e.gott(11, 10) >> pulver
    t5 = e.text("BE5", "BE0")
    m5 = e.mc("BE6", "BE7")
    pulver.true >> t5
    t5 >> m5
    m5.o1 >> e.text("BE8") >> e.reise("BINGE5", 4, 4)
    m5.o2 >> e.text("BE9") >> e.le("-(1W11+4)")
    ab = e.held("first", traegt=traegt(121), sonst_erster=True)
    m1.o2 >> ab
    ab >> e.text("BE11", args=[ab.held, P(ab, "er"), P(ab, "er")])

    e = d.ereignis("B5-4", "Das Wasserrad", wo="Blick auf das Rad (10,3) (Objektcode 0x6b, K5WHEEL)",
                   notiz="Gedreht (`binge5_water_wheel_turned` := 1, nicht umkehrbar): Wasser fließt durch die Rinnen (x 2–8 auf y 8, x 10 auf y 9–17); "
                         "Teilgruppen in BINGE6B werden nach BINGE6A versetzt.")
    st = e.start()
    h = e.held("first")
    t, m = e.janein("BE13", args=[h.held, P(h, "seine")])
    schon = e.wenn(C.flag("binge5_water_wheel_turned"))
    e.kette(st, h, schon)
    schon.false >> t
    schon.true >> e.text("BE15", args=[h.held])
    e.kette(m.o1 >> e.text("BE14", args=[h.held]), e.setze("binge5_water_wheel_turned"), e.karte(1, 8, "tile", "0x16"),
            e.karte(9, 8, "tile", "0x17"), e.karte(10, 18, "tile", "0x18"), e.karte(10, 8, "tile", "0x19"), e.karte("2-8", 8, "tile", "0x14"),
            e.karte(10, "9-17", "tile", "0x15"), e.engine("relocate_map_groups", "BINGE6B", "BINGE6A"), e.minuten(5))

    e = d.ereignis("B5-5", "Ruß abwaschen", wo="Feldwechsel auf ein Feld der Wasserrinnen (x 2–8 auf y 8, x 10 auf y 9–17), sobald das Rad gedreht ist (`binge5_water_wheel_turned`)")
    st = e.start()
    rad = e.wenn(C.flag("binge5_water_wheel_turned"))
    st >> rad
    h = e.held("first", mit_zustand="sooty")
    rad.true >> h
    e.kette(h, e.text("BE29", args=[h.held]), e.wert_aendern("attribute", "charisma", "+2", ziel="ref", ref=h), e.zustand("sooty", ziel="ref", ref=h, weg=True), h)

    for seite, felder, objekt, anderer, eigener in (("links", "(6,6)/(7,6)", "0x67, K5SPONG1", "1–5", 6), ("rechts", "(9,6)/(10,6)", "0x69, K5SPONG2", "6", 1)):
        e = d.ereignis(f"B5-6-{seite}", f"Die schimmernde Wand ({seite})", wo=f"Blick auf die {seite}e Wand {felder} (Objektcode {objekt})",
                       notiz=f"Pelzzustand je Held (siehe BA-3; Zustand „Pelz an den Händen“, Art und Stufe Engine fur_state/fur_set). 1. Jeder verfügbare Held mit dem anderen Pelz (Zustand {anderer}) wird "
                             "geheilt (Zustand 0xff, immun). 2. Wurde niemand geheilt und brennt nichts (`binge5_smoke_hours` = 0): Berührer = erster verfügbarer Held ohne Pelz – "
                             "gibt es keinen und trägt jemand schon diesen Pelz, nur das Abfackel-Angebot. GE +2. "
                             + ("Misslungen: harmloser Pelz (6); das Waschen kostet eine Wasserschlauch-Füllung und hilft nicht. Abfackeln: die Flamme erlischt."
                                if seite == "links" else
                                "Misslungen: brennender Pelz (1). Abfackeln: die Wand verschwindet (Kacheln (9,6), (10,6) := 6), `binge5_smoke_hours` := 6 Rauchstunden (B5-7)."))
        st = e.start()
        heil = e.jeder(mit_zustand="fur")
        st >> e.zaehler("tmp_geheilt", 0, op="set") >> heil
        andere_art = e.wenn(C.engine("fur_kind_is", heil.id, "burning" if seite == "links" else "harmless"))
        heil.each >> andere_art
        e.kette(andere_art.true >> e.text("BE16", args=[heil.held, P(heil, "seinen")]), e.engine("fur_heal", ziel="ref", ref=heil),
                e.zustand("fur", ziel="ref", ref=heil, weg=True), e.zaehler("tmp_geheilt", 1))
        geheilt = e.wenn(C.zaehler("tmp_geheilt", ">", 0))
        heil.after >> geheilt
        frei = e.wenn(C.zaehler("binge5_smoke_hours", "==", 0))
        geheilt.false >> frei
        r = e.held("first", ohne_zustand="fur")
        frei.true >> r
        fackel_t, fackel_m = e.janein("BE17")
        p = e.probe("attribute", "agility", mod=2, wer="ref", ref=r)
        r >> p
        r.none >> fackel_t
        p.success >> e.text("BE19") >> fackel_t
        pelz = e.text("BE19", "BE20", "BE21" if seite == "links" else "BE26", args=[r.held, P(r, "er"), P(r, "gen")])
        p.fail >> pelz
        setzen = e.engine("fur_set", eigener, ziel="ref", ref=r)
        pelz >> e.zustand("fur", ziel="ref", ref=r) >> setzen
        if seite == "links":
            wasser = e.wenn(C.engine("water_available"))
            setzen >> wasser
            t22, m22 = e.janein("BE22")
            wasser.true >> t22
            m22.o1 >> e.text("BE23", args=[r.held]) >> e.engine("use_water", 1)
        feuer = e.wenn(C.item(22), C.item(249), C.item(85), oder=True)
        fackel_m.o1 >> feuer
        feuer.false >> e.text("BE28")
        if seite == "links":
            feuer.true >> e.text("BE18")
        else:
            e.kette(feuer.true >> e.text("BE25"), e.karte(9, 6, "tile", "0x6"), e.karte(10, 6, "tile", "0x6"), e.zaehler("binge5_smoke_hours", 6, op="set"))

    e = d.ereignis("B5-7", "Beißender Qualm", wo="Zeitgeber alle 5 Spielminuten, solange `binge5_smoke_hours` ≠ 0 (stündlich −1, also 6 Stunden), Gruppe in BINGE5 auf x ≥ 6 und y ≤ 5", notiz="`binge5_smoke_hours` zählt der Stundentakt (gemein.Stundentakt) herunter.")
    st = e.start()
    st.d["clock"] = {"every_minutes": 5}
    qualm = e.wenn(C.zaehler("binge5_smoke_hours", "!=", 0), C.welt("location", "BINGE5"))
    lage = e.zaehler("tmp_pos_x", "party_x", op="set")
    drin = e.wenn(C.zaehler("tmp_pos_x", ">=", 6), C.zaehler("tmp_pos_y", "<=", 5))
    e.kette(st, qualm)
    e.kette(qualm.true >> lage, e.zaehler("tmp_pos_y", "party_y", op="set"), drin)
    e.kette(drin.true >> e.text("BA33"), e.le("-(1W3+3)"))

    e = d.ereignis("B5-8", "Die Salzschicht", wo="Blick auf (8,6) (Objektcode 0x68, K5SPONG3)")
    e.start() >> e.text("BE24")

    e = d.ereignis("B5-9", "Die Wasserspeier", wo="Blick auf eine der vier Brunnenstatuen (3,12), (5,12), (3,14), (5,14) (Objektcode 0x6c, K5FOUNT1)",
                   notiz="Sieg: die Statuen verschwinden (Kacheln 0x2b–0x2e). Ohne Sieg wiederholbar.")
    k = e.kampf171((97, 1), (96, 3))
    e.kette(e.start(), e.text("BE27"), k)
    e.kette(k.won >> e.karte(3, 12, "tile", "0x2b"), e.karte(5, 12, "tile", "0x2c"), e.karte(5, 14, "tile", "0x2d"), e.karte(3, 14, "tile", "0x2e"))

    rattenloch(d, "B5-10-8-0", "(8,0)", 3)
    kamin(d, "B5-10-Kamin", 13)
    tueren(d, "B5-11", "Blick auf eine Tür (Objektcode 1)", [((5, 3), 155, 11, 0x28), ((4, 6), 156, 7, 0x29), ((1, 9), 157, 3, 0x29), ((7, 17), 158, 3, 0x29)],
           notiz="Tür 155 braucht den Kupferschlüssel (groß), Item 209.")
    return d


EIS_HACKEN_WAHL = "Nein – lieber den Eisblock mit Hacken aufschlagen"
OHNE_HACKE = {"items": [93], "slot": None, "all": False, "negate": True}    # keine Hacke dabei
EIS_HACKEN_LOS = ("Ihr nehmt Eure Hacken und schlagt gemeinsam auf den Eisblock ein. Splitter fliegen, die Schläge hallen durch "
                  "das Gewölbe, und eine grimmige Kälte kriecht Euch die Stiele hinauf in die Arme.")
EIS_HACKEN_GESCHAFFT = ("Mit einem letzten Schlag zerspringt der Block. Krachend brechen die Eisbrocken auseinander, Wasser "
                        "sprudelt aus dem Brunnen, und die Kriegerin sinkt aus ihrem Gefängnis.")
EIS_HACKEN_MISSLUNGEN = ("Ihr schlagt, bis Euch die Arme schmerzen, doch das Eis gibt kaum nach. Die Kälte hat sich in Eure "
                         "Finger gefressen; durchgefroren lasst Ihr die Hacken sinken.")


def frevel_warnung(e, weiter, text):
    """A91 modern (Forum B-27, Nutzerentscheidung 14.12.2026): vor einem Frevel in Ingerimms Schmiede eine deutliche Warnung
    mit Rückfrage; Ja führt nach `weiter`, Nein beendet das Ereignis. Original: ohne Warnung. Liefert den Einstieg."""
    w = G.sofort_tod(e)
    w.true >> weiter
    t = e.text(eigen=text + " Wollt Ihr es wirklich tun?")
    m = e.mc("=Ja", "=Nein")
    w.false >> t
    t >> m
    m.o1 >> weiter
    return w


FREVEL_SCHATZ = ("Dies ist Ingerimms Hort. Wer ihn plündert, frevelt am Gott selbst – und Ingerimms Zorn ist tödlich: Die "
                 "Glutplatten auf dem Rückweg werden keinen von Euch verschonen.")
FREVEL_STEIN = ("Der Stein gehört Ingerimm. Wer ihn ohne Gegengabe nimmt, frevelt am Gott – und Ingerimms Zorn ist tödlich: "
                "Die Glutplatten auf dem Rückweg werden keinen von Euch verschonen.")
FREVEL_SCHWERT = ("Das Schwert habt Ihr gegen den Stein gegeben; es gehört nun Ingerimm. Wer es sich zurückholt, frevelt am "
                  "Gott – und Ingerimms Zorn ist tödlich: Die Glutplatten auf dem Rückweg werden keinen von Euch verschonen.")
FREVEL_GOLEM = ("Der Golem ist Ingerimms Diener. Wer ihn angreift, frevelt am Gott – und Ingerimms Zorn ist tödlich: Die "
                "Glutplatten auf dem Rückweg werden keinen von Euch verschonen.")


def leder_frei(e):
    """A65 modern (G20.3): Treppe (15,2) verschlossen (`binge7_stairs_15_2_locked`) und die Gruppe trägt kein Teil des Lederzeugs (311–313) mehr"""
    return e.wenn(C.regel("leather_lost_locks_stairs", False), C.flag("binge7_stairs_15_2_locked"), C.item_eins(311, 312, 313, vorhanden=False))


LEDER_TREPPE_FREI = ("Von der Treppe her hört Ihr ein dumpfes Knirschen: Was immer sie verschlossen hielt, gibt den Weg wieder frei – "
                     "offenbar genügt es, dass Ihr nichts mehr vom Lederzeug bei Euch tragt.")
TURM_WARNUNG = ("Vor der Tür des Turms beschleicht Euch ein ungutes Gefühl. Wer hier haust, gebietet über Mächte, denen "
                "Waffen wenig anhaben – und Ihr wisst kaum etwas über ihn und seine Künste. Ob Ihr hier lebend wieder herauskommt, "
                "wenn Ihr nicht mehr über ihn in Erfahrung bringt? / Wollt Ihr den Turm trotzdem betreten?")
LEDER_FEHLT = {"items": [311, 312, 313], "slot": "body", "all": True, "negate": True}      # nicht das ganze Lederzeug am Körper
LEDER_VOLL = {"items": [311, 312, 313], "slot": "body", "all": True, "negate": False}      # das ganze Lederzeug am Körper
OHNE_SCHUTZ = {"items": [316, 286], "slot": "effect", "all": False, "negate": True}            # weder Steinmedaillon noch Asthenilring


def binge6():
    d = Datei("dungeon_binge6", "static", kuerzel=DUNGEON, prefix="binge6", doku=DOKU + " §7 Ebene 6")
    treppe(d, "B6-1", "BINGE6A und BINGE6B: Blick auf die Treppe (0,18) (Objektcode 0x67)", "BINGE5", 10, 18, 1, "Treppe hinauf")

    richtungsmerker(d, "B6-2", "binge6_pool_entry_handled", [], [(1, 6), (1, 13)])
    e = d.ereignis("B6-2", "Ins Becken steigen", wo="BINGE6B (Becken voll): Feldwechsel auf (1,7) oder (1,12), einmal je Annäherung (`binge6_pool_entry_handled`; B6-2-Richtung setzt es auf (1,6) und (1,13) zurück)",
                   notiz="Nicht handlungsfähige Helden (tot, bewusstlos u. a.) bleiben zurück ({unfit_hero} = der eine, Engine unfit_heroes). Zwerge verweigern immer, "
                         "alle anderen legen Schwimmen ±0 ab. Wer zurückbleibt bzw. verweigert, wird – solange noch mehr als ein Held marschiert – als eigene Gruppe am "
                         "Beckenrand abgespalten (Knoten „Gruppe teilen“, nur solange danach noch jemand handeln kann).")
    st = e.start()
    w = e.wenn(C.flag("binge6_pool_entry_handled", False))
    st >> w
    russ = e.jeder(mit_zustand="sooty")
    w.true >> e.setze("binge6_pool_entry_handled") >> russ
    e.kette(russ.each >> e.text("BF15", args=[russ.held]), e.wert_aendern("attribute", "charisma", "+2", ziel="ref", ref=russ),
            e.zustand("sooty", ziel="ref", ref=russ, weg=True))
    einer = e.wenn(C.engine("unfit_heroes", "==", 1))
    russ.after >> einer
    zwerge = e.jeder(typen=[6])
    einer.true >> e.text("BF16", args=["{unfit_hero}", "{unfit_hero:seinem}", "{unfit_hero}"]) >> e.teilen("unfit", nur_handlungsfaehig=True) >> zwerge
    mehrere = e.wenn(C.engine("unfit_heroes", ">", 1))
    einer.false >> mehrere
    mehrere.true >> e.text("BF17") >> e.teilen("unfit", nur_handlungsfaehig=True) >> zwerge
    mehrere.false >> zwerge
    zwerge.each >> e.text("BF1", args=[zwerge.held]) >> e.teilen(zwerge, nur_handlungsfaehig=True)
    andere = e.jeder(typen=NICHT_ZWERGE)
    zwerge.after >> andere
    p = e.probe("skill", 14, mod=0, wer="ref", ref=andere)
    efferd = e.wenn(C.zeitgeber(G.EFFERD))   # Efferds Schutz zu Wasser (Port, R2): niemand muss zurück
    andere.each >> efferd
    efferd.false >> p
    p.fail >> e.text("BF2", args=[andere.held, P(andere, "er")]) >> e.teilen(andere, nur_handlungsfaehig=True)
    # A97 (Z-19): am Grund des Beckens liegt eine goldene Wurfaxt
    ende = e.notiz("weiter")
    andere.after >> G.tauchstelle(e, B6_2_GRUND, "binge6_golden_axe_found", b6_beute, ende)

    e = d.ereignis("B6-3", "Tauchen im Becken", wo="BINGE6B: jeder Feldwechsel im Becken (nicht auf den Randfeldern x = 1 / 7, y = 1 / 18)",
                   notiz="Mit W100 ≤ 10; Taucher = zufälliger marschfähiger Held, derselbe Wurf entscheidet (ist der Schlauch schon geborgen, gilt 10 als 8). "
                         "9: alle Gruppen im Becken (x 2–6, y 2–17 bzw. x 1, y 8–11) landen auf (1,13).")
    st = e.start()
    w = e.zaehler("tmp_w100", "1W100", op="set")
    zehn = e.wenn(C.zaehler("tmp_w100", "<=", 10))
    e.kette(st, w, zehn)
    h = e.held("random")
    zehn.true >> h
    fuenf = e.wenn(C.zaehler("tmp_w100", "<=", 5))
    h >> fuenf
    fuenf.true >> e.text("BF3", args=[h.held, P(h, "er"), P(h, "er")])
    geborgen = e.wenn(C.flag("binge6_magic_waterskin_found"), C.zaehler("tmp_w100", "==", 10))
    fuenf.false >> e.text("BF4", args=[h.held, P(h, "er"), h.held, P(h, "seinen")]) >> geborgen
    acht = e.wenn(C.zaehler("tmp_w100", "<=", 8))
    geborgen.true >> e.zaehler("tmp_w100", 8, op="set") >> acht
    geborgen.false >> acht
    acht.true >> e.text("BF5", args=[h.held])
    neun = e.wenn(C.zaehler("tmp_w100", "==", 9))
    acht.false >> neun
    e.kette(neun.true >> e.text("BF6", "BF7", args=[h.held, P(h, "ihn"), h.held, P(h, "ihm"), P(h, "er")]), e.versetzen("2-6,2-17; 1,8-11", 1, 13, alle=True))
    t8, m8 = e.janein("BF8", args=[h.held, P(h, "er"), h.held, P(h, "er"), h.held])
    neun.false >> t8
    m8.o1 >> e.item(185, held=h) >> e.setze("binge6_magic_waterskin_found")

    e = d.ereignis("B6-4", "Die Steinplatte", wo="BINGE6A (Becken leer): Feldwechsel auf (4,2), bis sie geöffnet ist (`binge6_stone_plate_opened`)",
                   notiz="Restversuche `binge6_stone_plate_attempts_left` (beim ersten Versuch := W3). Bei 1: der beste Held in Schlösser knacken (nur genannt) schlägt ein Werkzeug vor. "
                         "Brecheisen (Item 26): die Platte gibt eine Treppe frei (Kachel (4,2) := 0x1b, Objektcode 0x65), die Gruppe steht auf (4,3).")
    st = e.start()
    w = e.wenn(C.flag("binge6_stone_plate_opened", False))
    st >> w
    erst = e.wenn(C.flag("binge6_stone_plate_tried", False))
    w.true >> erst
    t9, m9 = e.janein("BF9")
    erst.true >> t9
    frage = e.wenn(C.zaehler("binge6_stone_plate_attempts_left", ">", 0))
    e.kette(m9.o1 >> e.text("BF10"), e.setze("binge6_stone_plate_tried"), e.zaehler("binge6_stone_plate_attempts_left", "1W3", op="set"), frage)
    erst.false >> frage
    t11, m11 = e.janein("BF0", "BF11")
    frage.true >> t11
    eins = e.wenn(C.zaehler("binge6_stone_plate_attempts_left", "==", 1))
    e.kette(m11.o1 >> e.text("BF10"), e.zaehler("binge6_stone_plate_attempts_left", -1), eins)
    sl = e.held("best", nach=("skill", 48))
    eins.true >> sl
    sl >> e.text("BF13", args=[sl.held]) >> frage
    eins.false >> frage
    brech = e.wenn(C.item(26))
    frage.false >> brech
    tb = e.text("BF0")
    mb = e.mc("BF11", "BF12")
    brech.true >> tb
    tb >> mb
    mb.o1 >> e.text("BF10") >> frage
    e.kette(mb.o2 >> e.text("BF14"), e.setze("binge6_stone_plate_opened"), e.karte(4, 2, "tile", "0x1b"), e.reise("BINGE6A", 4, 3))
    t0, m0 = e.janein("BF0", "BF11")
    brech.false >> t0
    m0.o1 >> e.text("BF10") >> frage

    e = d.ereignis("B6-5", "Die Treppe unter der Platte", wo="BINGE6A: Blick auf die freigelegte Treppe (4,2) (Objektcode 0x65)",
                   notiz="`binge7_stairs_15_2_locked` setzt Ebene 7, wenn das Lederzeug genommen wird (B7-7). Der Auslöser liegt "
                         "im Port fest auf (4,2), daher die Bedingung „Platte geöffnet“.")
    st = e.start()
    frei = e.wenn(C.flag("binge6_stone_plate_opened"))   # die Treppe (Objekt 0x65) entsteht erst beim Öffnen (B6-4)
    zu = e.wenn(C.flag("binge7_stairs_15_2_locked"))
    st >> frei
    frei.true >> zu
    zu.true >> e.text("BF20")
    zu.false >> e.reise("BINGE7", 15, 1, blick=2)
    return d


def binge7():
    d = Datei("dungeon_binge7", "static", kuerzel=DUNGEON, prefix="binge7", doku=DOKU + " §7 Ebene 7")

    e = d.ereignis("B7-1", "Treppe hinauf", wo="Blick auf die Treppe (15,2) (Objektcode 0x64)",
                   notiz="Nur bei gedrehtem Wasserrad (`binge5_water_wheel_turned`) und offener Treppe (`binge7_stairs_15_2_locked` = 0, siehe B7-7). A65 aus (G20.3, Forum C-16): "
                         "trägt die Gruppe kein Teil des Lederzeugs mehr, öffnet sich die verschlossene Treppe (auch wenn Teile verloren sind).")
    st = e.start()
    w = e.wenn(C.flag("binge5_water_wheel_turned"), C.flag("binge7_stairs_15_2_locked", False))
    # A65 (G20.3, Nutzerentscheidung 02.12.2026): verlorene Teile zählen nicht
    frei = leder_frei(e)
    st >> frei
    frei.true >> e.text(eigen=LEDER_TREPPE_FREI) >> e.karte(15, 2, "tile", "0xe") >> e.setze("binge7_stairs_15_2_locked", False) >> w
    frei.false >> w
    w.true >> e.reise("BINGE6A", 4, 3, blick=0)
    kamin(d, "B7-1-Kamin", 16)
    rattenloch(d, "B7-1-17-6", "(17,6)", 0)

    e = d.ereignis("B7-2-Ankunft", "Ankunft von außen", wo="Betreten von BINGE7 mit `punkt_mine_entrance_from_outside` = 1 (beim Reisen von außen gesetzt)")
    e.kette(e.start(), e.text("BG28"), e.zaehler("punkt_mine_entrance_from_outside", 2, op="set"), e.karte(0, 3, "tile", "0x31"))
    e = d.ereignis("B7-2-Ausgang", "Der Ausgang", wo="Blick auf den Ausgang (0,3) (Objektcode 0x6e, K7EXIT)",
                   notiz="Die Gruppe verlässt die Binge (Ziel im Reiseteil).")
    e.start() >> e.engine("exit_dungeon", "binge7")
    e = d.ereignis("B7-2-Schutt", "Der verschüttete Zugang", wo="Blick auf (0,3) mit Objektcode 0x6f")
    e.start() >> e.text("BG29")

    e = d.ereignis("B7-3", "Die Steinplatte im Schutt", wo="Feldwechsel auf (6,3)",
                   notiz="Finden: jeder verfügbare Held der Reihe nach Sinnesschärfe +5. Heben: der erste und zweite marschfähige Held, KK beider + W5 − 1 ≥ 32 "
                         "(Summe der Werte zweier Helden). Schatulle: GE +8 des ersten Helden, der zweite hält ihn; allein nicht möglich.")
    st = e.start()
    gehoben = e.wenn(C.flag("binge7_stone_plate_lifted"))
    st >> gehoben
    schatulle = e.wenn(C.flag("binge7_casket_recovered", False), C.flag("binge7_casket_trap_triggered", False))
    gehoben.true >> schatulle
    gefunden = e.wenn(C.flag("binge7_stone_plate_found"))
    gehoben.false >> gefunden
    heben = e.wenn(C.helden(">=", 2))
    t3, m3 = e.janein("BG3")
    gefunden.true >> t3
    m3.o1 >> heben
    such = e.probe("skill", 51, mod=5, wer="all", regel="any")
    gefunden.false >> such
    t2, m2 = e.janein("BG2", args=[such.held])
    e.kette(such.success >> e.minuten(5), e.setze("binge7_stone_plate_found"), t2)
    m2.o1 >> heben
    allein = e.held("first")
    heben.false >> allein
    allein >> e.text("BG4", args=[allein.held])
    a = e.held("first")
    heben.true >> a
    b2 = e.held("first", ohne=a)
    # KK beider + W5 − 1 ≥ 32  ⇔  KK beider ≥ 33 − W5
    kk = e.wenn(C.wert_summe("strength", [a, b2], ">=", "33-1W5"))
    e.kette(a, b2, kk)
    platte = e.text("BG6", args=[a.held, b2.held])
    e.kette(kk.true >> platte, e.minuten(5), e.setze("binge7_stone_plate_lifted"), schatulle)
    # A97 (EG-1): Körperkraft steigern – der Versuch läuft sofort noch einmal, einer der beiden mit KK +2
    zu_schwer = e.text("BG5", args=[a.held, b2.held])
    kk.false >> zu_schwer
    kk2 = e.wenn(C.wert_summe("strength", [a, b2], ">=", "31-1W5"))
    zu_schwer >> noch_einmal(e, G.KK_STEIGERN, a, "die Platte", "binge7_stone_plate_strength_ap", kk2, e.notiz("aufgegeben"))
    kk2.true >> platte
    kk2.false >> e.text(eigen=NOCH_EINMAL["wieder_nicht"].format(held=a.held))
    t7, m7 = e.janein("BG7")
    schatulle.true >> t7
    s1 = e.held("first")
    m7.o1 >> s1
    s2 = e.held("first", ohne=s1)
    s1 >> s2
    p = s2 >> e.probe("attribute", "agility", mod=8, wer="ref", ref=s1)
    e.kette(p.success >> e.text("BG8", args=[s1.held, s2.held, P(s1, "ihn")]), e.ap(10, ziel="ref", ref=s1), e.ap(10, ziel="ref", ref=s2), e.setze("binge7_casket_recovered"),
            e.spoil(0x38), e.minuten(10))
    e.kette(p.fail >> e.text("BG9", args=[s1.held, s2.held, P(s1, "ihn"), P(s1, "er"), P(s1, "seine"), P(s1, "ihm")]), e.le("-(1W4+4)", ziel="ref", ref=s1),
            e.ap(5, ziel="ref", ref=s1), e.setze("binge7_casket_trap_triggered"), e.minuten(10))

    e = d.ereignis("B7-4", "Der Plattenkorridor", wo="Feldwechsel auf (12–14, 11–14); (12,11) und (14,11) merken die Eintrittsseite; "
                   "Godot übergibt die Spalte in tmp_x",
                   notiz="Lederzeug = Item 311, 312, 313 alle am Körper; oder Asthenilring (286, mit A116 modern nur am Finger). Frevel: `binge7_sacrilege`, auch sobald Ingerimm unter −2000 fällt. "
                         "Mitte (x = 13): bei Frevel sterben alle (LE := 0), sonst jeder ohne Lederzeug und Ring (Schaden = LE). "
                         "Port: der Frevel-Merker tötet auch mit A91 modern (Forum B-27); Ingerimm unter −2000 allein (Zorn, Forum C-17) "
                         "mit A91 modern: Lederzeug oder Ring 1W20, ohne Schutz 2W6 + 10, mindestens 1 LE. Seite: jeder ohne "
                         "Steinmedaillon (316) und ohne Ring legt MU mit Zuschlag 9 − betretene Platten ab; wer scheitert, macht kehrt (eigene Gruppe auf y = 11, "
                         "Knoten „Gruppe teilen“ mit Ziel (party_x, 11)). Jeder Schritt zählt `binge7_glow_plates_stepped` +1.")
    st = e.start()
    mitte = e.wenn(C.zaehler("tmp_x", "==", 13))
    # Frevel (Schatz, Stein, Golem): tödlich auch mit A91 modern (Forum B-27, Nutzerentscheidung 14.12.2026)
    fr = e.wenn(C.flag("binge7_sacrilege"))
    mitte.true >> fr
    fr.true >> e.text("BG10") >> e.le("=0")
    # Ingerimms Zorn (Götterstimmung unter −2000): A91 modern (Forum C-17) – das Lederzeug schützt nicht mehr ganz
    zorn = e.wenn(C.gott(11, "<", -2000))
    fr.false >> zorn
    tod_alle = G.sofort_tod(e)
    zorn.true >> tod_alle
    tod_alle.true >> e.text("BG10") >> e.le("=0")
    voll = e.jeder(traegt=LEDER_VOLL)
    tod_alle.false >> e.text(eigen=B7_4_ZORN) >> voll
    voll.each >> e.text(eigen=f"Das Lederzeug schützt {voll.held} nur halb – die Glut frisst sich hindurch.") \
        >> e.le("-1W20", ziel="ref", ref=voll, grenze=1)
    zorn_heiss = e.jeder(traegt=LEDER_FEHLT)
    voll.after >> zorn_heiss
    zorn_ring = e.wenn(C.item(286, held=zorn_heiss, wirkt=True))
    zorn_heiss.each >> zorn_ring
    zorn_ring.true >> e.text(eigen=f"Auch der Asthenilring schützt {zorn_heiss.held} nur halb.") \
        >> e.le("-1W20", ziel="ref", ref=zorn_heiss, grenze=1)
    zorn_ring.false >> e.text(eigen=f"{zorn_heiss.held} verbrennt sich schwer an den glühenden Platten.") \
        >> e.le("-(2W6+10)", ziel="ref", ref=zorn_heiss, grenze=1)
    heiss = e.jeder(traegt=LEDER_FEHLT)
    zorn.false >> heiss
    ring = e.wenn(C.item(286, held=heiss, wirkt=True))
    heiss.each >> ring
    tod = G.sofort_tod(e)
    ring.false >> tod
    tod.true >> e.le("-le", ziel="ref", ref=heiss)
    tod.false >> e.text(eigen=f"{heiss.held} verbrennt sich schwer an den glühenden Platten.") \
        >> e.le("-(2W6+10)", ziel="ref", ref=heiss, grenze=1)
    schritt = e.zaehler("binge7_glow_plates_stepped", 1)
    mitte.false >> schritt
    # A97 (Z-07): Nihilatio – die Gruppe schwebt über die Platten (Zeitgeber), nur der Frevel tötet weiterhin
    schwebt = e.wenn(C.zeitgeber("binge7_floating"))
    st >> schwebt
    frevel = e.wenn(C.flag("binge7_sacrilege"), C.zaehler("tmp_x", "==", 13))
    schwebt.true >> frevel
    frevel.true >> fr
    frevel.false >> e.text(eigen=B7_4_SCHWEBEN)
    frage = G.mehr_inhalt(e, G.zauber_kann(G.NIHILATIO), C.zeitgeber("binge7_nihilatio_declined", False))
    schwebt.false >> frage
    frage.false >> mitte
    tf = e.text(eigen=B7_4_FRAGE)
    mf = e.mc("=Mit Nihilatio über die Platten schweben", "=Weitergehen")
    frage.true >> tf >> mf
    mf.o2 >> e.zeitgeber("binge7_nihilatio_declined", 5) >> mitte
    ein, k, ok = G.zauber_versuch(e, G.NIHILATIO, G.NIHILATIO_AE, tf)
    mf.o1 >> ein
    ok.false >> tf
    ap_ein, ap_aus = G.einmal_ap(e, "binge7_nihilatio_ap", G.NIHILATIO_AP, ref=k)
    e.kette(ok.true >> e.text(eigen=B7_4_NIHILATIO.format(held="{hero:%s}" % k.id)), e.zeitgeber("binge7_floating", 10), ap_ein)
    ap_aus >> frevel
    erst = e.wenn(C.zaehler("binge7_glow_plates_stepped", "==", 1))
    schritt >> erst
    mut = e.jeder(traegt=OHNE_SCHUTZ)
    erst.true >> e.text("BG11") >> mut
    erst.false >> e.text("BG12") >> mut
    p = e.probe("attribute", "courage", mod_expr="9-binge7_glow_plates_stepped", wer="ref", ref=mut)
    mut.each >> p
    kehrt = e.text("BG13", args=[mut.held])
    kehrt >> e.teilen(mut, nach=("party_x", 11))
    # A97 (EG-2, Nutzerentscheidung 22.12.2026): Mut steigern – ein zweiter Wurf mit MU +2
    m_ein, mz, m_gut = G.steigern_helfen(e, G.MU_STEIGERN, mut, MUT["platten"], MUT["misslungen"], kehrt)
    p.fail >> m_ein
    p2 = e.probe("attribute", "courage", mod_expr="7-binge7_glow_plates_stepped", wer="ref", ref=mut)
    ma_ein, ma_aus = G.einmal_ap(e, "binge7_courage_ap", 15, ref=mz)
    m_gut >> p2
    p2.success >> e.text(eigen=MUT["platten_gut"].format(held=mut.held, zauberer=mz.held)) >> ma_ein
    p2.fail >> kehrt

    e = d.ereignis("B7-5", "Die vermauerte Stelle", wo="Blick auf (5,1) (Objektcode 0x66, K7WALL4)")
    e.start() >> e.text("BG14", "BG15")

    for eid, feld, nr, kachel, wo in (("B7-6-Tür", (13, 2), 165, 0x35, "Blick auf die Tür (13,2) (Objektcode 1)"),
                                       ("B7-6-Block", (13, 3), 166, 0x2, "Blick auf den Block (13,3) (Objektcode 0x67)")):
        e = d.ereignis(eid, "Die Doppeltür und der Block", wo=wo,
                       notiz="Mit dem Doppelbartschlüssel (Item 208): die Tür öffnet sich (Animation in drei Stufen – im Port die Türflügel der Tür (13,2) über „Karte ändern: öffnen“), danach verschwindet "
                             f"der Block (13,3). Ohne: Türsystem mit Tür {nr}.")
        st = e.start()
        sch = e.wenn(C.item(208))
        st >> sch
        h = e.held("first", traegt=traegt(208), sonst_erster=True)
        sch.true >> h
        # der Block verschwindet: im Port die Tür 166 auf dem Block öffnen (Kachel 2, Boden wie nach dem Türsystem)
        e.kette(h, e.text("BG16", args=[h.held]), e.karte(13, 2, "open"), e.karte(13, 3, "open"))
        sch.false >> tuer(e, nr, kachel, *feld)

    e = d.ereignis("B7-7", "Die Truhe mit dem Lederzeug", wo="Blick auf die Truhe (18,9) (Objektcode 0x68)",
                   notiz="Beutesatz 0x39 (Lederhose, -stiefel, -wams). Nehmen verschließt die Treppe (15,2) (Kachel 0xb, `binge7_stairs_15_2_locked` := 1; in Ebene 6 dann BF20). "
                         "Zurücklegen aller drei öffnet sie wieder (Kachel 0xe). A65 aus (G20.3, Forum C-16): es genügt, dass die Gruppe "
                         "kein Teil mehr trägt (verlorene Teile zählen nicht).")
    st = e.start()
    hat = e.wenn(C.item_eins(311, 312, 313))
    st >> hat
    t18, m18 = e.janein("BG18")
    hat.true >> t18
    voll = e.wenn(C.behaelter("stock", "spoil_57", [311, 312, 313]), C.flag("binge7_stairs_15_2_locked"))
    e.kette(m18.o1 >> e.zuruecklegen(311, "stock", "spoil_57"), e.zuruecklegen(312, "stock", "spoil_57"),
            e.zuruecklegen(313, "stock", "spoil_57"), voll)
    oeffnen = e.text("BG73")
    e.kette(voll.true >> oeffnen, e.karte(15, 2, "tile", "0xe"), e.setze("binge7_stairs_15_2_locked", False))
    # A65 (G20.3, Nutzerentscheidung 02.12.2026): modern genügt es, dass die Gruppe nichts mehr davon trägt
    nachher = leder_frei(e)
    voll.false >> nachher
    nachher.true >> oeffnen
    ohne = leder_frei(e)
    hat.false >> ohne
    ohne.true >> oeffnen
    da = e.wenn(C.engine("stock_empty", "spoil_57", wahr=False))
    ohne.false >> da
    erst = e.wenn(C.flag("binge7_leather_sign_read", False))
    da.true >> erst
    beute = e.spoil(0x39)
    erst.true >> e.text("BG17") >> e.setze("binge7_leather_sign_read") >> beute
    erst.false >> beute
    genommen = e.wenn(C.item_eins(311, 312, 313), C.flag("binge7_stairs_15_2_locked", False))
    beute >> genommen
    e.kette(genommen.true >> e.text("BG74"), e.karte(15, 2, "tile", "0xb"), e.setze("binge7_stairs_15_2_locked"))

    e = d.ereignis("B7-8", "Die Schatztruhe", wo="Blick auf die Truhe (18,16) (Objektcode 0x68)",
                   notiz="Münzen `binge7_treasure_coins_heller` (Start 500000 H). Plündern ist Frevel (`binge7_sacrilege`); ist der Satz danach leer, `binge7_treasure_plundered` := 1 und es bleibt nur der Beutesatz. "
                         "Abbruch des Menüs: Ingerimm −100.")
    st = e.start()
    leer = e.wenn(C.flag("binge7_treasure_plundered"))
    st >> leer
    beute_rest = e.spoil(0x3A)
    leer.true >> beute_rest
    t = e.text("BG19")
    m = e.mc("BG20", "BG21", abbruch=True)
    leer.false >> t
    t >> m
    beute = e.spoil(0x3A)
    m.o1 >> frevel_warnung(e, beute, FREVEL_SCHATZ)
    nahm = e.wenn(C.engine("stock_taken_any", "spoil_58"))
    beute >> nahm
    ganz = e.wenn(C.engine("stock_empty", "spoil_58"))
    e.kette(nahm.true >> e.text("BG78", args=["{money:binge7_treasure_coins_heller}"]), e.geld("+binge7_treasure_coins_heller"), e.zaehler("binge7_treasure_coins_heller", 0, op="set"), e.setze("binge7_sacrilege"), ganz)
    ganz.true >> e.setze("binge7_treasure_plundered")
    geld = e.wenn(C.geld(">", 0))
    m.o2 >> geld
    geld.false >> e.text("BG1")
    z = e.zahl("tmp_opfer", "BG22", min=0, max="money/10")
    geld.true >> z
    gab = e.wenn(C.zaehler("tmp_opfer", ">", 0))
    z >> gab
    e.kette(gab.true >> e.geld("-tmp_opfer*10"), e.gott(11, "+tmp_opfer"), e.zaehler("binge7_treasure_coins_heller", "tmp_opfer*10"))
    m.cancelled >> e.gott(11, -100)

    e = d.ereignis("B7-9", "Der Salamanderstein", wo="Blick auf die Truhe (18,18) (Objektcode 0x68)",
                   notiz="Tauschen: ein Asthenilschwert (Item 235) der Gruppe wird abgegeben (hat sie keins, gilt es trotzdem als Tausch), `binge7_stone_traded_for_sword` := 1. "
                         "Mitnehmen: Frevel. Danach: getauscht und Schwert geschmiedet → Beutesatz 0x3e (das Schwert; Nehmen gilt laut Original als Frevel).")
    # erst die Frage, dann die Beuteauswahl; erst wenn der Stein genommen ist, gilt die Wahl (Tausch: ein
    # Asthenilschwert weg, falls da, `binge7_stone_traded_for_sword` := 1; Mitnehmen: BG27, Frevel), danach `binge7_salamander_stone_taken` := 1 und Tagebuch. Golem tot
    # (`binge7_golem_dead`): nur die Beute. Nicht genommen: nichts geschieht, der Blick geht von vorn.
    # Port-Abweichungen (F60, Forum B-26): Bisher bekam die Gruppe ohne Schwert beim Tausch den Stein gar nicht, und wer
    # die Beuteauswahl abbrach, hatte Schwert und Stein verloren. Den ESC-Trick des Originals (Frage abbrechen, Stein
    # trotzdem nehmen: weder Tausch noch Frevel, der Golem schmiedet das Schwert für die Gruppe – Stein und Schwert)
    # gibt es im Port nicht: Abbrechen der Frage beendet das Ereignis.
    st = e.start()
    erst = e.wenn(C.flag("binge7_salamander_stone_taken", False), C.flag("binge7_stone_traded_for_sword", False))
    st >> erst
    tot = e.wenn(C.flag("binge7_golem_dead"))
    erst.true >> tot
    stein_tot = e.spoil(0x3B)
    tot.true >> stein_tot
    genommen_tot = e.wenn(C.engine("stock_taken_any", "spoil_59"))
    stein_tot >> genommen_tot
    genommen_tot.true >> e.setze("binge7_salamander_stone_taken")
    t23, m23 = e.janein("BG23")
    tot.false >> t23
    t24 = e.text("BG24")
    m24 = e.mc("BG25", "BG26")
    m23.o1 >> t24
    t24 >> m24
    fertig = e.tagebuch("BG75")
    fertig >> e.setze("binge7_salamander_stone_taken")
    # ① Tauschen
    stein1 = e.spoil(0x3B)
    m24.o1 >> stein1
    genommen1 = e.wenn(C.engine("stock_taken_any", "spoil_59"))
    stein1 >> genommen1
    tausch = e.item_weg(235)
    genommen1.true >> tausch
    getauscht = e.setze("binge7_stone_traded_for_sword")
    tausch >> getauscht
    tausch.not_found >> getauscht
    getauscht >> fertig
    # ② Mitnehmen
    stein2 = e.spoil(0x3B)
    m24.o2 >> frevel_warnung(e, stein2, FREVEL_STEIN)
    weg = e.wenn(C.engine("stock_taken_any", "spoil_59"))
    stein2 >> weg
    weg.true >> e.text("BG27") >> e.setze("binge7_sacrilege") >> fertig
    danach = e.wenn(C.flag("binge7_stone_traded_for_sword"), C.flag("binge7_sword_forged"))
    erst.false >> danach
    schwert = e.spoil(0x3E)
    danach.true >> frevel_warnung(e, schwert, FREVEL_SCHWERT)
    nahm = e.wenn(C.engine("stock_taken_any", "spoil_62"))
    schwert >> nahm
    nahm.true >> e.setze("binge7_sacrilege")
    danach.false >> e.text("BG79")

    e = d.ereignis("B7-10", "Die Zisterne", wo="Blick auf (6,7) (Objektcode 0x6a, K7CISTER)",
                   notiz="Gitter weg: `binge7_cistern_grate_removed`, jemand nass: `binge7_someone_wet`. Nass werden: 10 % Dumpfschädel, beim Untersuchen der Öffnung 20 %. "
                         "Zurückschieben mit zweitem Helden (BG43/BG44): der erste überlässt es dem zweiten, der GE +2 ablegt – Deutung der Textreihenfolge.")
    st = e.start()
    weg = e.wenn(C.flag("binge7_cistern_grate_removed"))
    st >> weg
    t0 = e.text("BG0")
    m0 = e.mc("BG31", "BG32")
    weg.false >> t0
    t0 >> m0
    russ = e.jeder(mit_zustand="sooty")
    e.kette(m0.o1 >> e.minuten(5), e.text("BG33"), e.wirkung("thirst", "=0"), e.engine("refill_water"), russ)
    e.kette(russ.each >> e.text("BG30", args=[russ.held]), e.wert_aendern("attribute", "charisma", "+2", ziel="ref", ref=russ),
            e.zustand("sooty", ziel="ref", ref=russ, weg=True))
    h = e.held("first")
    p = e.probe("attribute", "agility", mod=2, wer="ref", ref=h)
    e.kette(m0.o2 >> e.minuten(5), h, p)
    t36, m36 = e.janein("BG36")
    d1, j1 = G.dumpf(e, h, 10)   # Efferds Schutz zu Wasser (Port, R2): kein Dumpfschädel
    e.kette(p.fail >> e.text("BG34", args=[h.held]), e.setze("binge7_someone_wet"), d1)
    # A121: unter dem Gitter warten Riesenamöben (206), einmalig
    amoeben = G.neue_tiere(e, C.flag("binge7_giant_amoebas_defeated", False))
    e.kette(j1, e.setze("binge7_cistern_grate_removed"), amoeben)
    e.kette(p.success >> e.text("BG35", args=[h.held]), e.setze("binge7_cistern_grate_removed"), amoeben)
    amoeben.false >> t36
    k206 = G.gegnerkampf(e, 166, 206, 206, 206)
    amoeben.true >> e.text(eigen=AMOEBE["auftakt"]) >> k206
    e.kette(k206.won >> e.setze("binge7_giant_amoebas_defeated"), e.text(eigen=AMOEBE["sieg"]), e.geld("+(2W6)*100"), t36)
    k206.fled >> e.text(eigen=AMOEBE["flucht"]) >> e.setze("binge7_cistern_grate_removed", False)
    nass = e.wenn(C.flag("binge7_someone_wet"))
    m36.o1 >> nass
    loch = e.text("BG38")
    nass.true >> loch
    d2, j2 = G.dumpf(e, h, 20)
    e.kette(nass.false >> e.text("BG37", args=[h.held]), e.setze("binge7_someone_wet"), d2)
    j2 >> loch
    t39, m39 = e.janein("BG39")
    weg.true >> t39
    m39.o2 >> e.gott(11, -10)
    zurueck = e.minuten(5)
    m39.o1 >> zurueck
    zu = e.setze("binge7_cistern_grate_removed", False)
    zu >> e.setze("binge7_someone_wet", False)
    zweiter = e.wenn(C.helden(">", 1))
    zurueck >> zweiter
    schon_nass = e.wenn(C.flag("binge7_someone_wet"))
    zweiter.false >> schon_nass
    n = e.held("first")
    schon_nass.true >> n
    n >> e.text("BG40", args=[n.held, P(n, "er")]) >> zu
    a = e.held("first")
    schon_nass.false >> a
    pa = e.probe("attribute", "agility", mod=2, wer="ref", ref=a)
    a >> pa
    d3, j3 = G.dumpf(e, a, 10)
    e.kette(pa.fail >> e.text("BG41", args=[a.held, P(a, "er"), P(a, "er")]), d3)
    j3 >> zu
    pa.success >> e.text("BG42", args=[a.held]) >> zu
    x1 = e.held("first")
    zweiter.true >> x1
    x2 = e.held("first", ohne=x1)
    pb = e.probe("attribute", "agility", mod=2, wer="ref", ref=x2)
    e.kette(x1, x2, pb)
    d4, j4 = G.dumpf(e, x2, 10)
    e.kette(pb.fail >> e.text("BG43", args=[x1.held, x2.held, x2.held]), d4)
    j4 >> zu
    pb.success >> e.text("BG44", args=[x2.held, x1.held, P(x2, "er")]) >> zu

    e = d.ereignis("B7-11", "Die Steintür (Vorderseite)", wo="Blick auf (11,10) (Objektcode 0x6b, K7DOOR3)",
                   notiz="`binge7_parchment_read` setzt das Benutzen des Pergaments. Fackel (Item 22): die Tür verschwindet (Kacheln (11,10) := 3, (12,10) := 5).")
    st = e.start()
    perg = e.wenn(C.flag("binge7_parchment_read"))
    st >> perg
    t46, m46 = e.janein("BG46")
    perg.true >> e.text("BG45") >> t46
    perg.false >> t46
    w = e.held("choose")
    m46.o1 >> e.text("BG47") >> w
    g = e.item_geben(22, held=w, abgeben=False)
    e.kette(w, e.text("BG48", args=[w.held]), g)
    e.kette(g.accepted >> e.text("BG49", args=[w.held]), e.karte(11, 10, "tile", "0x3"), e.karte(12, 10, "tile", "0x5"))
    g.rejected >> e.text("BG50")

    e = d.ereignis("B7-11-Rückseite", "Die Steintür (Rückseite)", wo="Blick auf (11,10) mit Objektcode 0x70 (nach dem Schließen)",
                   notiz="Von innen lässt sie sich nicht öffnen – der Weg hinaus ist der Ausgang (B7-2). Bis zu drei Runden.")
    st = e.start()
    runde = e.text("BG51")
    m = e.mc("BG52", "BG53")
    e.kette(st, e.zaehler("tmp_runde", 0, op="set"), runde, m)
    weiter = e.zaehler("tmp_runde", 1)
    m.o1 >> e.text("BG54") >> weiter
    z = e.held("choose", typen=ZAUBERKUNDIGE)
    m.o2 >> e.text("BG55") >> z
    z >> e.text("BG56") >> weiter
    z.none >> weiter
    noch = e.wenn(C.zaehler("tmp_runde", "<", 3))
    weiter >> noch
    noch.true >> runde
    noch.false >> e.text("BG57")

    e = d.ereignis("B7-11-Zeit", "Die Steintür schließt sich", wo="Zeitgeber alle 5 Spielminuten, solange `binge7_stone_door_close_countdown` > 0 (nach dem Schwert, B7-13)",
                   notiz="Etwa 10 Minuten nach dem Schwert schließt sich die Tür (Kachel 0x23), sofern die Gruppe in Ebene 7 ist.")
    st = e.start()
    st.d["clock"] = {"every_minutes": 5}
    # bei 1 schließt sich die Tür erst, wenn die Gruppe in Ebene 7 ist (dann 0); sonst −1
    eins = e.wenn(C.zaehler("binge7_stone_door_close_countdown", "==", 1))
    st >> eins
    hier = e.wenn(C.welt("location", "BINGE7"))
    eins.true >> hier
    hier.true >> e.karte(11, 10, "tile", "0x23") >> e.zaehler("binge7_stone_door_close_countdown", 0, op="set")
    eins.false >> e.zaehler("binge7_stone_door_close_countdown", -1, min=0)

    e = d.ereignis("B7-12", "Der Golem", wo="Feldwechsel auf (8,16), (9,16), (8,17), (9,17) oder Blick auf den Amboss (7,13) (Objektcode 0x6d), solange weder geschmiedet "
                   "(`binge7_sword_forged`) noch begonnen (`binge7_forging_started`) noch der Golem tot ist (`binge7_golem_dead`)",
                   notiz="Auftritt: CD-Fassung Video GOLEM_1, Medaillon GOLEM_2, Schmieden GOLEM_3. ③ Gespräch mit dem Golem (Gesprächskomponente); hat die Gruppe danach "
                         "das Steinmedaillon (Item 316), wird es verbraucht (`binge7_medallion_given`), sonst Angriff. Hitze: jeder Held ohne das Lederzeug am Körper stirbt "
                         "(Schaden = LE). Schmiedezeit `binge7_forging_time_left` := 5 (5-Minuten-Takte).")
    st = e.start()
    w = e.wenn(C.flag("binge7_sword_forged", False), C.flag("binge7_forging_started", False), C.flag("binge7_golem_dead", False))
    st >> w
    t = e.text("BG58")
    m = e.mc("BG59", "BG60", "BG61")
    cd = e.wenn(C.engine("cd_version"))
    w.true >> cd
    # vor GOLEM_1 die Klangliste (SPEECHCD 1053–1056, 1058, 1059 = ATMO01–04, 06, 07), nacheinander
    cd.true >> e.video("GOLEM_1", sprache=(53, 54, 55, 56, 58, 59)) >> t
    cd.false >> t
    t >> m
    k = e.kampf171((98, 1))
    m.o1 >> frevel_warnung(e, k, FREVEL_GOLEM)
    k.won >> e.setze("binge7_golem_dead") >> e.setze("binge7_sword_forged") >> e.setze("binge7_sacrilege")
    m.o2 >> e.reise("BINGE7", 12, 10)
    med = e.wenn(C.item(316))
    m.o3 >> e.dialog("GOLEM2.TLK", partner="Golem") >> med
    med.false >> k
    v1 = e.held("first", traegt=LEDER_FEHLT)
    # CD-Fassung: Video GOLEM_2 statt der Texte BG62–64; der Port zeigt die Texte danach trotzdem (das FLI hat keinen Ton)
    e.kette(med.true >> e.video("GOLEM_2"), e.text("BG62", "BG63", "BG64"), e.item_weg(316), e.setze("binge7_medallion_given"), v1)
    schmieden = e.setze("binge7_forging_started")
    schmieden >> e.zaehler("binge7_forging_time_left", 5, op="set")
    v1.none >> e.video("GOLEM_3") >> e.text("BG67", "BG68") >> schmieden
    tod1 = e.jeder(traegt=LEDER_FEHLT)
    tod1.each >> e.le("-le", ziel="ref", ref=tod1)
    tod1.after >> schmieden
    hitze = G.sofort_tod(e)
    v1 >> hitze
    v2 = e.held("first", traegt=LEDER_FEHLT, ohne=v1)
    hitze.true >> v2
    v2.none >> e.text("BG65", args=[v1.held, P(v1, "seine"), P(v1, "er"), P(v1, "ihm"), P(v1, "er"), P(v1, "seinem")]) >> tod1
    tod2 = e.jeder(traegt=LEDER_FEHLT)
    v2 >> e.text("BG66", args=[f"{{heroes:{tod2.id}}}"]) >> tod2
    tod2.each >> e.le("-le", ziel="ref", ref=tod2)
    tod2.after >> schmieden
    # A91 modern: schwere Verbrennungen statt Tod
    verbrannt = e.jeder(traegt=LEDER_FEHLT)
    hitze.false >> e.text(eigen=B7_12_HITZE, args=None) >> verbrannt
    verbrannt.each >> e.text(eigen=f"{verbrannt.held} erleidet schwere Verbrennungen.") \
        >> e.le("-(3W6+5)", ziel="ref", ref=verbrannt, grenze=1)
    verbrannt.after >> schmieden

    e = d.ereignis("B7-13", "Das Schwert des Ingerimm", wo="Blick auf den Amboss (7,13) (Objektcode 0x6d) nach Schmiedebeginn (`binge7_forging_started`), bis es fertig ist (`binge7_sword_forged`)", notiz="Ohne Tausch erhält die Gruppe das Asthenilschwert (Item 235); mit Tausch liegt es in der Steintruhe (B7-9, Beutesatz 0x3e).")
    st = e.start()
    w = e.wenn(C.flag("binge7_forging_started"), C.flag("binge7_sword_forged", False))
    st >> w
    noch = e.wenn(C.zaehler("binge7_forging_time_left", ">", 0))
    w.true >> noch
    e.kette(noch.true >> e.text("BG69"), e.dialog("GOLEM.TLK"), e.minuten(10))
    tausch = e.wenn(C.flag("binge7_stone_traded_for_sword"))
    noch.false >> tausch
    ende = e.text("BG72")
    e.kette(ende, e.setze("binge7_sword_forged"), e.zaehler("binge7_stone_door_close_countdown", 3, op="set"))
    tausch.true >> e.text("BG70") >> ende
    tausch.false >> e.text("BG71") >> e.item(235) >> ende

    e = d.ereignis("B7-13-Zeit", "Schmiedezeit", wo="Zeitgeber alle 5 Spielminuten, solange `binge7_forging_time_left` > 0")
    st = e.start()
    st.d["clock"] = {"every_minutes": 5}
    st >> e.zaehler("binge7_forging_time_left", -1, min=0)

    truhen(d, "B7-14", "Blick auf die Truhe (Objektcode 0x68)", [((17, 3), 43), ((11, 4), 44), ((10, 5), 45)])
    tueren(d, "B7-15", "Blick auf eine Tür (Objektcode 1), außer (13,2)/(13,3) (B7-6)", [
        ((9, 2), 159, 8, 0x34), ((14, 4), 160, 4, 0x33), ((12, 7), 161, 6, 0x33), ((16, 8), 162, 5, 0x34), ((15, 9), 163, 7, 0x33), ((17, 15), 164, 4, 0x34)])
    return d


# ====================================================================== Blutzinnen
ALARM = "blut1_alarm_counter"
# Phextempel, Schalterfeld (1,20) mit A41 aus: entschärft die Fallgrube (2,20) (eigener Text)
# A97 (T-33, T-36, Nutzerentscheidung 22.12.2026): Schriftrolle und Opferstock im Tempel des Phex
PHEX_ROLLE = {
    "gelesen": "Doch {held} lässt die Rolle nicht aus den Augen. Um das Rezept herum zieht sich eine zweite Schrift, so blass, dass "
               "man sie für Schmutz halten könnte. „Wo der Listige die Schale offen hält und kein Auge wacht, da lege nieder, was dir "
               "lieb ist“, übersetzt {held} stockend. „Sprich dabei die Worte des Fuchses, und er zählt dir jede Münze zweifach.“ "
               "Darunter ist mit wenigen Strichen ein Gang skizziert, der weit im Osten des Tempels an einem Opferstock endet.",
    "tagebuch": "Am Rand der Schriftrolle aus dem Tempel des Phex standen die Worte des Fuchses. Wer sie am Opferstock im Osten des "
                "Tempels spricht, dem zählt Phex jede Münze zweifach.",
    "unlesbar": "Am Rand des Rezepts entdeckt {held} noch eine zweite, blasse Schrift. Doch die Zeichen sind so alt und verschlungen, "
                "dass sie ihr Geheimnis für sich behalten.",
}
PHEX_WORTE = ("Ihr murmelt die Worte aus der Schriftrolle, während die Münzen in die Schale gleiten. Für einen Wimpernschlag scheinen "
              "es doppelt so viele zu sein.")
PHEX_KENNER = ("{held} weiß, wie man Phex opfert: nicht mit Kniefall und Gebet, sondern beiläufig, mit einem Augenzwinkern, als "
               "wäre es ein gutes Geschäft für beide Seiten.")


def phex_opfer(e, zaehler, vorher, nachher):
    """A97: verändert die Spende im Zähler zwischen `vorher` und `nachher` (Worte der Rolle ×2, Götter/Kulte ×1,5)."""
    worte = G.mehr_inhalt(e, C.flag("phextempel_scroll_deciphered"))
    kenner = G.mehr_inhalt(e)
    vorher >> worte
    worte.true >> e.text(eigen=PHEX_WORTE) >> e.zaehler(zaehler, f"{zaehler}*2", op="set") >> kenner
    worte.false >> kenner
    kenner.false >> nachher
    h = e.held("best", nach=("skill", G.GOETTER))
    p = e.probe("skill", G.GOETTER, wer="ref", ref=h)
    kenner.true >> h >> p
    p.success >> e.text(eigen=PHEX_KENNER.format(held=h.held)) >> e.zaehler(zaehler, f"{zaehler}*3/2", op="set") >> nachher
    p.fail >> nachher


PT21_HINWEIS = ("In den Rand der Schale sind kleine Zeichen geritzt: »Wer dem Fuchs mehr als fünfzig Dukaten anvertraut, "
                "dem öffnet er seine verborgene Pforte.«")
# A91 modern (Forum E-20): eigene Texte statt der Todestexte
# A93 modern (Forum Teil F): das verlassene Haus im Sumpf nur einmal
SU11_EINSTURZ = "Hinter Euch kracht die morsche Tür des Hauses aus den Angeln, und das Vordach stürzt über dem Eingang zusammen."
SU11_EINGESTUERZT = "Der Eingang des verlassenen Hauses ist unter dem eingestürzten Vordach verschüttet. Hier kommt niemand mehr hinein."
B7_4_ZORN = ("Die Platten glühen grell auf, heißer als je zuvor – Ingerimm zürnt Euch. Die Glut schlägt durch Sohlen und "
             "Kleidung, und Ihr hastet mit zusammengebissenen Zähnen über die Platte.")
B7_12_HITZE = ("Aus der Esse schlägt eine Welle glühender Hitze. Wer kein schützendes Leder trägt, bekommt kaum noch Luft "
               "und schleppt sich mit letzter Kraft aus dem Bereich der Glut.")
PT27_KLICK = "Unter Euren Füßen klickt es leise. Ganz in der Nähe rastet etwas mit einem dumpfen Laut ein."
TAG = C.uhr("07:00", "19:00")       # Original: 7:00 < Uhrzeit ≤ 19:00
FEUER = [C.item(22), C.item(249), C.item(85)]


# ====================================================================== A97: Entwürfe für die schwachen Zauber
# (docs/analyse/10_IDEEN_ZAUBER.md, Nutzerentscheidung 22.12.2026)
# EG-1: noch ein Versuch mit Körperkraft bzw. Fingerfertigkeit steigern
NOCH_EINMAL = {
    "frage": "{{held}} lässt los, tritt zurück und betrachtet {was}, als wäre da noch eine alte Rechnung offen. Schweiß tropft zu Boden. „Lasst gut sein“, will "
             "schon jemand sagen, da räuspert sich {{zauberer}} und krempelt die Ärmel hoch. „Darf ich?“ Wollt Ihr",
    "gelungen": "{{zauberer}} legt {{held}} eine Hand auf die Schulter und murmelt die Formel. „Noch einmal“, sagt {{held}}. Die Adern am Hals treten hervor. "
                "„Und diesmal geht es nicht um {was}. Diesmal ist es persönlich.“",
    "misslungen": "{zauberer} legt {held} eine Hand auf die Schulter und murmelt die Formel. {held} fühlt sich danach wunderbar erfrischt. Stärker nicht. "
                  "Geschickter auch nicht. Aber erfrischt.",
    "wieder_nicht": "Selbst mit vereinten Kräften und einem Zauber obendrauf reicht es nicht. {held} murmelt etwas, das Praios besser nicht gehört hat, "
                    "und Ihr beschließt, dass es ohnehin nicht so wichtig war.",
}


def noch_einmal(e, nummer, held, was, merker, versuch, schluss):
    """A97 (EG-1): Nach einem misslungenen Versuch bietet ein Zauberkundiger Hilfe an; gelungen → 10 AP (einmal je Stelle)
    für den Zaubernden, dann der zweite Versuch (Knoten versuch, um 2 leichter). was = Gegenstand im Akkusativ."""
    ein, z, gut = G.steigern_helfen(e, nummer, held, NOCH_EINMAL["frage"].format(was=was), NOCH_EINMAL["misslungen"], schluss,
                                    antwort="=es mit einem Zauber noch einmal versuchen?", nein="=es gut sein lassen?")
    ap_ein, ap_aus = G.einmal_ap(e, merker, 10, ref=z)
    gut >> e.text(eigen=NOCH_EINMAL["gelungen"].format(was=was).format(held=held.held, zauberer=z.held)) >> ap_ein
    ap_aus >> versuch
    return ein


# EG-2: Mut steigern hält einen Helden, der sonst wegliefe
MUT = {
    "ghule": "{held} ist kreidebleich geworden und geht rückwärts, einen Schritt, noch einen. Beim nächsten wird es ein Laufen sein. Soll {zauberer} "
             "mit Mut steigern eingreifen?",
    "ghule_gut": "{zauberer} erwischt {held} gerade noch am Ärmel und zischt die Formel. {held} bleibt stehen. Atmet ein. Dreht sich um.\nDie Ghule sehen "
                 "plötzlich aus, als hätten sie sich das anders vorgestellt.",
    "platten": "{held} starrt auf die glühenden Platten und schüttelt den Kopf. Erst ein bisschen, dann sehr. Soll {zauberer} mit Mut steigern "
               "nachhelfen?",
    "platten_gut": "{zauberer} murmelt die Formel. {held} blickt auf die Platten, die Platten glühen zurück. „Ihr wart auch nur einmal Steine“, sagt {held} "
                   "verächtlich und geht weiter.",
    "misslungen": "{zauberer} murmelt die Formel. {held} hört aufmerksam zu, nickt und hat danach genauso viel Angst wie vorher, nur jetzt mit einem "
                  "Lied im Ohr.",
}

# EG-3: Klugheit steigern vor der Rätselplatte im Phextempel
KLUGHEIT = {
    "frage": "Bevor Ihr auf die Platte seht, sieht {zauberer} erst einmal {held} an, nachdenklich, wie ein Schmied ein Messer ansieht, das noch schärfer "
             "sein könnte. Wollt Ihr",
    "gelungen": "{zauberer} tippt {held} mit zwei Fingern an die Stirn. {held} liest die Platte, runzelt die Stirn, liest sie rückwärts und hebt langsam "
                "den Zeigefinger. „Es ist ein Wort mit fünf Buchstaben“, sagt {held} triumphierend. „Und es fängt mit N an!“\nAlle warten.\n„Mehr "
                "habe ich nicht“, sagt {held}.",
    "misslungen": "{zauberer} tippt {held} mit zwei Fingern an die Stirn. {held} liest die Platte und nickt wissend. „Es geht um Käse“, sagt {held}. "
                  "Es geht nicht um Käse.",
}

# SK-1: der tote Ork in der Latrine (Blutzinnen 1)
FREIWILLIGER = {
    "gelungen": "{held} spricht die Formel. Der tote Ork setzt sich auf, sieht an sich hinab und steht auf, mit der Miene von einem, der gerade noch "
                "Feierabend hatte. Dann marschiert er los, die Waffe geschultert, scheppernd und in genau die falsche Richtung.\n„He!“, brüllt "
                "es irgendwo. „Wo willst du hin?“ Stiefel trampeln hinterher, erst zwei Paar, dann sechs. Der Lärm entfernt sich, wird leiser "
                "und endet mit einem fernen Platschen. In Eurem Teil der Festung sucht jetzt niemand mehr nach irgendwem.",
    "misslungen": "{held} spricht die Formel. Der tote Ork hebt den Kopf, sieht {held} an, sieht die Latrine an und legt sich wieder hin. Man kann es ihm "
                  "nicht verdenken.",
}

# BR-2: das Spinnennest anzünden (Blutzinnen 2); feste Kosten
NEST_AE = 10
NEST = {
    "gelungen": "{held} schnippt mit den Fingern. Ein Funke segelt durch die Luft, setzt sich auf einen Faden und denkt kurz nach. Dann brennt alles. Das "
                "trockene Gespinst fängt mit einem Fauchen Feuer, die Eier platzen wie Kastanien, und mitten aus den Flammen kommt die Königin, "
                "rauchend, auf nur noch sechs Beinen und sehr, sehr wütend.\nIhr weicht dem ersten Biss aus, dem zweiten nicht. Aber sie ist langsam geworden, "
                "und das Feuer ist schneller als sie. Nach wenigen Augenblicken rollt sie sich zusammen und ist nur noch ein knisterndes "
                "Knäuel.",
    "gift": "{held} hat einen Biss abbekommen, und niemand hat {held} vor Spinnengift geschützt. Um die Wunde herum wird es dunkel, dann taub. Das muss "
            "behandelt werden, und zwar bald.",
    "ende": "Es riecht nach verbranntem Haar. Von dem Nest ist nur ein schwarzer Fleck an der Wand geblieben. Er hat acht Ecken.",
    "misslungen": "{held} schnippt mit den Fingern. Ein Funke segelt durch die Luft, setzt sich auf einen Faden und geht aus. Der Faden zittert. Dann "
                  "zittern alle Fäden. Hinter dem Gespinst öffnen sich Augen, eines nach dem anderen, und es sind mehr, als man braucht. Noch "
                  "kommt niemand heraus. Noch könnt Ihr gehen.",
}

# HB-2: Tee im Hexenhaus (Sümpfe des Vergessens)
HEXENTEE = {
    "auftakt": "Ihr habt noch nicht geklopft, da legt {held} schon den Kopf schief. Der Hexenblick tastet durch die Tür, und von drinnen tastet einer "
               "zurück. Sie begegnen sich etwa in der Mitte.\n„Sag das doch gleich!“, ruft eine Stimme. Die Tür geht auf, und die alte Frau zieht "
               "{held} am Ärmel in die Stube. Den Übrigen hält sie die Tür so lange auf, wie es die Höflichkeit eben noch verlangt.",
    "tee": "Es gibt Tee. Er ist grün, dann blau, dann wieder grün, und er schmeckt nach dem besten Tag, an den Ihr Euch erinnern könnt. Die Müdigkeit "
           "fällt von Euch ab wie ein nasser Mantel. {held} bekommt die gute Tasse.\n„Trinkt aus“, sagt die Alte zu den anderen. „Euch habe ich nichts "
           "hineingetan.“ Sie überlegt. „Dir auch nicht“, sagt sie dann zu dem, der schon ausgetrunken hat.",
    "garten": "Zum Abschied nickt sie {held} zu. „Wenn du etwas brauchst, das wächst: Mein Garten liegt gleich hier am Westrand, ein paar Schritte nach Süden. "
              "Nimm dir, was du willst. Aber sag den Beeten, von wem du kommst. Sie sind nachtragend.“",
    "tagebuch": "Die alte Frau im Sumpf ist eine Hexe. Ihr Kräutergarten liegt am Westrand des Sumpfes, ein paar Schritte südlich von ihrem Haus.",
}


def hexentee(e, weiter):
    """A97 (HB-2): Die alte Frau erkennt in einer Hexe der Gruppe eine Schwester (Hexenblick, 1 AE, von selbst), solange
    sie nicht zerstritten sind: Alle erholen sich wie in einer guten Nacht. Einmalig; danach geht es weiter wie immer."""
    ein = G.mehr_inhalt(e, C.flag("suempfe_witch_tea", False), C.flag("suempfe_rantzen_killed", False))
    ein.false >> weiter
    h = e.held("best", nach=("spell", G.HEXENBLICK), typen=[G.HEXE])
    ein.true >> h
    h.none >> weiter
    kann = e.wenn(C.engine("spell_known", G.HEXENBLICK, 1, h.id))
    h >> kann
    kann.false >> weiter
    e.kette(kann.true >> e.setze("suempfe_witch_tea"), e.ae("-1", ziel="ref", ref=h),
            *[e.text(eigen=HEXENTEE[x].format(held=h.held), bild=("HEADS.NVF", 215)) for x in ("auftakt", "tee")],
            e.le("+(1W10+1)"), e.ae("+(1W6+1)"), e.stunden(1), e.text(eigen=HEXENTEE["garten"].format(held=h.held), bild=("HEADS.NVF", 215)),
            e.tagebuch(eigen=HEXENTEE["tagebuch"]), e.ap(15, ziel="ref", ref=h), weiter)
    return ein


def alarm(e, n):
    """Alarmzähler `blut1_alarm_counter` erhöhen – im Original wirkungslos (Auswertung leer, Vollalarm `blut1_full_alarm` nie gesetzt); mit A40 aus
    wertet ihn das Ereignis BZ1-Alarm aus."""
    return e.zaehler(ALARM, n, max=100)


# Alarm der Blutzinnen Ebene 1 und 2 (A40 `blutzinnen_alarm_inert`, eigene Auswertung, Nutzerentscheidung 21.11.2026)
ALARM_REGEL = C.regel("blutzinnen_alarm_inert", False)
ALARM_RUHE = "In den Gängen ist es wieder ruhiger geworden."
ALARM_DRAHT = "Ein feiner Draht spannt sich um Euren Knöchel – irgendwo in der Nähe scheppert es laut!"


def alarm_auswertung(d, ebene, karte, zaehler, merker, seit):
    """Auswertung, die im Original fehlt (A40 aus): erreicht der Lärmzähler 100, gilt Alarm („Vollalarm!“, BLA10); die
    Wachposten kommen dann in der Alarmstärke, die Fallgruben sind scharf. Neuer Lärm während des Alarms verlängert ihn,
    nach 24 Stunden ohne Lärm endet er."""
    e = d.ereignis(f"BZ{ebene}-Alarm", f"Alarm in Ebene {ebene} (Ergänzung)", wo=f"jeder Feldwechsel in {karte}",
                   notiz=f"Nur mit A40 aus. Zähler `{zaehler}` ≥ 100 → Alarm `{merker}` := 1, Text BLA10, Zähler 0, Zeit {seit}. "
                         "Während des Alarms: Zähler > 0 (neuer Lärm) → Zeit neu; 24 Stunden ohne Lärm → Alarm vorbei.")
    st = e.start()
    regel = e.wenn(ALARM_REGEL)
    st >> regel
    an = e.wenn(C.flag(merker))
    regel.true >> an
    voll = e.wenn(C.zaehler(zaehler, ">=", 100))
    an.false >> voll
    e.kette(voll.true >> e.text("BLA10"), e.setze(merker), e.zaehler(zaehler, 0, op="set"), e.zaehler(seit, "now_minutes", op="set"))
    laerm = e.wenn(C.zaehler(zaehler, ">", 0))
    an.true >> laerm
    e.kette(laerm.true >> e.zaehler(zaehler, 0, op="set"), e.zaehler(seit, "now_minutes", op="set"))
    ruhe = e.wenn(C.zaehler(seit, "<=", "now_minutes - 1440"))
    laerm.false >> ruhe
    ruhe.true >> e.setze(merker, False) >> e.text(eigen=ALARM_RUHE)


def schleichfeld(d, eid, felder, mod, gewicht, kampf_merker=None):
    """Schleichfeld (Blutzinnen 1): jeder Held legt Schleichen ab, je Misslingen Alarm + Gewicht; ggf. Wachkampf (1 Ork, Nr. 27)."""
    e = d.ereignis(eid, f"Schleichfeld {felder}", wo=f"Feldwechsel auf {felder}, jedes Mal",
                   notiz="Im Original legen auch nicht marschfähige Helden die Probe ab. Der Alarmzähler ist wirkungslos (siehe Dateikopf)."
                         + (f" Misslingt mindestens eine Probe: Kampf gegen 1 Ork (Nr. 27), solange `{kampf_merker}` = 0." if kampf_merker else ""))
    st = e.start()
    jeder = e.jeder()
    e.kette(st, e.zaehler("tmp_laut", 0, op="set"), jeder)
    p = e.probe("skill", 13, mod=mod, wer="ref", ref=jeder, knapp=True)
    jeder.each >> p
    if gewicht:
        p.fail >> alarm(e, gewicht) >> e.zaehler("tmp_laut", 1)
    else:
        p.fail >> e.zaehler("tmp_laut", 1)
    if kampf_merker:
        w = e.wenn(C.zaehler("tmp_laut", ">", 0), C.flag(kampf_merker, False))
        jeder.after >> w
        k = e.kampf171((27, 1))
        w.true >> (alarm(e, 5 if kampf_merker == "blut1_guard_fight_27_4_won" else 3)) >> k
        k.won >> e.setze(kampf_merker)
    return e


def wachposten(d, eid, feld, merker, staerke, runde=5):
    """Wachposten: staerke = (Vollalarm, Tag, Nacht) als (Ork 2, Ork 27, Ork 27); die dritte Gruppe erscheint ab Runde
    `runde`."""
    e = d.ereignis(eid, f"Wachposten {feld}", wo=f"Feldwechsel auf {feld} (Prüfung nach jedem Feldwechsel), bis zum Sieg",
                   notiz="Tag = 7:00 < Uhrzeit ≤ 19:00. Die Vollalarm-Stärke (`blut1_full_alarm`) tritt im Original nie ein; mit A40 aus setzt sie BZ1-Alarm.")
    st = e.start()
    w = e.wenn(C.flag(merker, False))
    st >> w
    voll = e.wenn(C.flag("blut1_full_alarm"))
    w.true >> voll
    tag = e.wenn(TAG)
    voll.false >> tag
    for port, (a, b, c) in ((voll.true, staerke[0]), (tag.true, staerke[1]), (tag.false, staerke[2])):
        k = e.kampf171((2, a), (27, b), (27, c, 0, runde))
        port >> k
        k.won >> e.setze(merker)
    return e


def blut1():
    d = Datei("dungeon_blutzinnen1", "static", kuerzel=DUNGEON, prefix="blut1", doku=DOKU + " §8 Ebene 1")
    for feld, ziel, blick in (((1, 1), (20, 2), 0), ((9, 18), (29, 18), 3)):
        e = d.ereignis(f"BZ1-1-{feld[0]}-{feld[1]}", "Treppe nach oben", wo=f"Blick auf die Treppe {feld} (Objektcode 0x66, Z1STAIR)")
        e.kette(e.start(), e.text("BLA5"), e.reise("BLUT2", ziel[0], ziel[1], blick=blick))

    e = d.ereignis("BZ1-2", "Die Ausgänge ins Tal", wo="Blick auf (31,4) oder (31,25) (Objektcode 0x6a, Z1EXIT)",
                   notiz="Die Gruppe verlässt die Blutzinnen (Ortspunkt 0xab Modus 1). Ist der erste NPC-Begleiter NPC 1 (Thurazz), `game_npc_farewell_pending` := 0x63; danach die "
                         "NPC-Abschiedsprüfung (gemeinsames Ereignis gemein.NPC-Abschied, Sprung mit Rückkehr).")
    st = e.start()
    tag = e.wenn(TAG)
    st >> tag
    raus = e.engine("exit_dungeon", 0xAB)
    thurazz = e.wenn(C.npc("thurazz"))
    raus >> thurazz
    abschied = e.sprung("NPC-Abschied", datei=("gemeinsam.devt", "gemein"), zurueck=True)
    thurazz.true >> e.zaehler("game_npc_farewell_pending", 0x63, op="set") >> abschied
    thurazz.false >> abschied
    tag.true >> e.text("BLA14", args=["{text:BLUT1.LTX#16}"]) >> raus
    tag.false >> e.text("BLA14", args=["{text:BLUT1.LTX#15}"]) >> raus

    e = d.ereignis("BZ1-3", "Strohlager", wo="Blick auf ein Strohlager (Objektcode 0x64, Z1STRAW; 34 Felder) – Godot übergibt das Feld in tmp_x/tmp_y",
                   notiz="Eingesaut: der genannte Held CH −1 für einen Tag, höchstens einmal am Tag für die ganze Gruppe (24 Stunden, "
                         "Zeitgeber blut1_dirtied).")
    st = e.start()
    h = e.held("first")
    t1 = e.text("BLA1")
    e.kette(st, e.minuten(5), h, t1)
    nichts = e.text("BLA2")

    def eingesaut(e, held, code, args):
        k = e.text(code, args=args)
        frei = e.wenn(C.zeitgeber("blut1_dirtied", laeuft=False))
        k >> frei
        frei.true >> e.zeitgeber("blut1_dirtied", 1440) >> e.wert_aendern("attribute", "charisma", "-1", ziel="ref", ref=held, dauer=24)
        return k

    vorige = None
    for (x, y), merker, code, effekt in (((21, 2), "blut1_straw_21_2_coins_found", "BLA3", ("geld", "+110")), ((13, 2), "blut1_straw_13_2_coins_found", "BLA44", ("geld", "+180")),
                                         ((10, 8), "blut1_straw_10_8_orc_sabre_found", "BLA45", ("item", 274)), ((11, 8), "blut1_straw_11_8_jewellery_found", "BLA46", ("item", 275)),
                                         ((15, 10), "blut1_straw_15_10_potion_found", "BLA49", ("item", 145)), ((16, 11), "blut1_straw_16_11_sabre_taken", "BLA71", ("frage", 3))):
        w = e.wenn(C.zaehler("tmp_x", "==", x), C.zaehler("tmp_y", "==", y))
        (t1 if vorige is None else vorige.false) >> w
        vorige = w
        neu = e.wenn(C.flag(merker, False))
        w.true >> neu
        neu.false >> nichts
        if effekt[0] == "frage":
            t, m = e.janein(code)
            neu.true >> t
            e.kette(m.o1 >> e.text("BLA72", args=[h.held]), e.item(3), e.setze(merker))
            continue
        k = e.geld(effekt[1]) if effekt[0] == "geld" else e.item(effekt[1])
        e.kette(neu.true >> e.text(code), k, e.setze(merker))
    sau = eingesaut(e, h, "BLA4", [h.held])
    for x, y in ((23, 2), (16, 7), (14, 26)):
        w = e.wenn(C.zaehler("tmp_x", "==", x), C.zaehler("tmp_y", "==", y))
        vorige.false >> w
        vorige = w
        w.true >> sau
    w = e.wenn(C.zaehler("tmp_x", "==", 15), C.zaehler("tmp_y", "==", 7))
    vorige.false >> w
    r = e.held("random")
    w.true >> r
    r >> eingesaut(e, r, "BLA70", [r.held, P(r, "seine")])
    w.false >> nichts

    truhen(d, "BZ1-4", "Blick auf die Truhe (Objektcode 0x67, Z1CHEST)", [((5, 2), 9), ((9, 4), 10), ((27, 14), 11), ((5, 23), 12), ((10, 13), 13)])

    for felder, code, saetze, titel in ((((6, 26), (6, 27), (6, 28)), "BLA11", (5, 6, 7), "Nahrung"), (((2, 26), (2, 27), (2, 28)), "BLA12", (8, 9, 10), "Bier"),
                                        (((3, 29), (4, 29), (5, 29)), "BLA13", (11, 12, 13), "Wein"),
                                        (((12, 13), (13, 13), (14, 13), (15, 13)), "BLA122", (16, 17, 18, 19), "Rüstkammer")):
        for (x, y), satz in zip(felder, saetze):
            e = d.ereignis(f"BZ1-5-{x}-{y}", f"Regal: {titel}", wo=f"Blick auf das Regal ({x},{y}) (Objektcode {'0x69, Z1SHELF2' if titel == 'Rüstkammer' else '0x68, Z1SHELF1'})", notiz=f"Beutesatz {satz}; ein leerer Satz zeigt gleich die (leere) Auswahl.")
            st = e.start()
            leer = e.wenn(C.engine("stock_empty", f"spoil_{satz}"))
            st >> leer
            beute = e.spoil(satz)
            leer.true >> beute
            t, m = e.janein(code)
            leer.false >> t
            m.o1 >> beute

    e = d.ereignis("BZ1-6", "Der Waffenständer (29,2)", wo="Blick auf das Regal (29,2) (Objektcode 0x69, Z1SHELF2), solange `blut1_weapon_rack_29_2_done` = 0")
    st = e.start()
    w = e.wenn(C.flag("blut1_weapon_rack_29_2_done", False))
    st >> w
    t = e.text("BLA6")
    m = e.mc("BLA7", "BLA8")
    w.true >> t
    t >> m
    beute = e.spoil(4)
    leer = e.wenn(C.engine("stock_empty", "spoil_4"))
    e.kette(m.o1 >> e.minuten(5), beute, leer)
    leer.true >> e.setze("blut1_weapon_rack_29_2_done")
    e.kette(m.o2 >> e.minuten(5), e.text("BLA9"), alarm(e, 2), e.setze("blut1_weapon_rack_29_2_done"))

    e = d.ereignis("BZ1-7", "Die Brazoragh-Statue", wo="Blick auf die Statue (Objektcode 0x6b; Modell Z1STATUE auf (22,7) und (25,8))",
                   notiz="Geopferte Dukaten `blut1_statue_offered_ducats` liegen außerhalb des Spielstandsblocks (Vermutung: nicht gespeichert). ④ oder Abbruch nur beim ersten Mal (`blut1_statue_ignored`): "
                         "Praios −10. Opfern: alle Götter −50 unabhängig vom Betrag.")
    st = e.start()
    kaputt = e.wenn(C.flag("blut1_statue_destroyed"))
    st >> kaputt
    kaputt.true >> e.text("BLA25")
    t = e.text("BLA18")
    m = e.mc("BLA19", "BLA20", "BLA21", "BLA22", abbruch=True)
    e.kette(kaputt.false >> e.minuten(5), t, m)
    erst = e.wenn(C.flag("blut1_statue_plundered", False))
    m.o1 >> erst
    opfer1 = e.wenn(C.zaehler("blut1_statue_offered_ducats", ">", 0))
    e.kette(erst.true >> alarm(e, 1), e.text("BLA24"), e.item(275), e.setze("blut1_statue_plundered"), opfer1)
    e.kette(opfer1.true >> e.text("BLA123", args=["{calc:blut1_statue_offered_ducats}"]), e.geld("+blut1_statue_offered_ducats*100"), e.zaehler("blut1_statue_offered_ducats", 0, op="set"))
    opfer2 = e.wenn(C.zaehler("blut1_statue_offered_ducats", ">", 0))
    erst.false >> opfer2
    e.kette(opfer2.true >> e.text("BLA124", args=["{calc:blut1_statue_offered_ducats}"]), e.geld("+blut1_statue_offered_ducats*100"), e.zaehler("blut1_statue_offered_ducats", 0, op="set"))
    opfer2.false >> e.text("BLA23")
    e.kette(m.o2 >> e.text("BLA26"), e.setze("blut1_statue_destroyed"), alarm(e, 3), e.gott("all", 20))
    z = e.zahl("tmp_opfer", "BLA27", min=0, max="min(999, money/100)")
    m.o3 >> z
    gab = e.wenn(C.zaehler("tmp_opfer", ">", 0))
    z >> gab
    e.kette(gab.true >> e.geld("-tmp_opfer*100"), e.zaehler("blut1_statue_offered_ducats", "tmp_opfer"), e.gott("all", -50))
    ignor = e.wenn(C.flag("blut1_statue_ignored", False))
    m.o4 >> ignor
    m.cancelled >> ignor
    ignor.true >> e.setze("blut1_statue_ignored") >> e.gott(1, -10)

    e = d.ereignis("BZ1-8", "Der Gravesh-Schrein", wo="Blick auf den Schrein (Objektcode 0x71, Modell Z1STATUE)")
    st = e.start()
    da = e.wenn(C.flag("blut1_gravesh_dagger_taken", False))
    st >> da
    t, m = e.janein("BLA56")
    da.true >> t
    e.kette(m.o1 >> e.text("BLA57"), e.item(110), e.setze("blut1_gravesh_dagger_taken"), e.gott(11, -50))
    da.false >> e.text("BLA58")

    for eid, titel, wo, code in (("BZ1-9-Esse", "Die Esse", "Blick auf die Esse (28,10) (Objektcode 0x6c, Z1HEARTH)", "BLA48"),
                                 ("BZ1-9-Box", "Pferdebox", "Blick auf eine Pferdebox (30,24), (30,26), (28,30), (29,30) (Objektcode 0x73, Z1BOX3)", "BLA77"),
                                 ("BZ1-9-Schacht", "Schacht in der Wand", "Blick auf einen Schacht (12,28), (22,28), (23,28), (24,29), (24,30), (22,31), (23,31) (Objektcode 0x74, Z1WALL1)", "BLA91"),
                                 ("BZ1-9-Tisch", "Der Tisch", "Blick auf den Tisch (10,26) (Objektcode 0x77)", "BLA110"),
                                 ("BZ1-9-Altar", "Der Altar", "Blick auf den Altar (19,15) (Objektcode 0x78)", "BLA113")):
        e = d.ereignis(eid, titel, wo=wo, notiz="Nicht erreichbar im Original (Code 0x6d/0x6e ohne Modell): Feuerstelle BLA47, Wasserfass BLA50."
                       if eid == "BZ1-9-Esse" else "")
        e.start() >> e.text(code)

    for feld, code in (((23, 11), "BLA51"), ((27, 25), "BLA76"), ((9, 28), "BLA109")):
        e = d.ereignis(f"BZ1-10-{feld[0]}-{feld[1]}", "Brunnen und Tränke", wo=f"Blick auf {feld} (Objektcode 0x6f, Z1WELL)",
                       notiz="Heilung (+1 LE je Held, MU +1 für ¼ Stunde) nur einmal am Tag (24 Stunden, Zeitgeber blut1_well).")
        st = e.start()
        t, m = e.janein(code)
        st >> t
        frei = e.wenn(C.zeitgeber("blut1_well", laeuft=False))
        e.kette(m.o1 >> e.minuten(5), e.ton(0x5D), e.engine("refill_water"), e.wirkung("thirst", "=0"), e.text("BLA52"), frei)
        e.kette(frei.true >> e.le("+1"), e.wert_aendern("attribute", "courage", "+1", dauer=0.25), e.zeitgeber("blut1_well", 1440))

    e = d.ereignis("BZ1-11-Bier", "Das Bierfass", wo="Blick auf das Bierfass (15,21) (Objektcode 0x75, Z1CASK1–3)",
                   notiz="`blut1_beer_drunk_today` := 1 (vom Tageswechsel zurückgesetzt, sonst nie gelesen).")
    st = e.start()
    leer = e.wenn(C.flag("blut1_beer_barrel_empty"))
    st >> leer
    leer.true >> e.text("BLA95")
    t, m = e.janein("BLA94")
    leer.false >> t
    h = e.held("first")
    r = e.held("random")
    e.kette(m.o1 >> e.minuten(5), e.ton(0x5D), h, e.text("BLA96", args=[h.held, P(h, "er")]), r,
            e.text("BLA97", "BLA98", "BLA99", args=[r.held, P(r, "er"), P(r, "er"), r.held, P(r, "er")]), e.setze("blut1_beer_barrel_empty"), alarm(e, 15),
            e.zustand("drunk", ziel="ref", ref=r), e.wert_aendern("attribute", "charisma", "-1", ziel="ref", ref=r, dauer=24), e.setze("blut1_beer_drunk_today"))
    e = d.ereignis("BZ1-11-Fass", "Die übrigen Fässer", wo="Blick auf ein Fass (25,2), (26,9), (8,26), (30,28) (Objektcode 0x75)")
    st = e.start()
    probiert = e.wenn(C.flag("blut1_other_barrel_tasted"))
    st >> probiert
    probiert.true >> e.text("BLA111")
    t, m = e.janein("BLA94")
    probiert.false >> t
    h = e.held("first")
    e.kette(m.o1 >> e.minuten(5), e.ton(0x5D), h, e.text("BLA112", args=[h.held]), e.setze("blut1_other_barrel_tasted"))

    for feld, code, essen, untersuchen, schaden in (((10, 23), "BLA100", "BLA104", "BLA103", None), ((9, 23), "BLA106", "BLA108", "BLA107", -1)):
        e = d.ereignis(f"BZ1-12-{feld[0]}-{feld[1]}", "Die Küche: " + ("Eintopf" if code == "BLA100" else "Gulasch"), wo=f"Blick auf den Kessel {feld} (Objektcode 0x76, Z1FIRE2)", notiz="Schon gegessen (`blut1_kitchen_eaten`) gilt für beide Kessel. Die Feuerstelle Z1FIRE1 (24,20) trägt denselben Code, hat aber keinen Zweig.")
        st = e.start()
        t = e.text(code)
        m = e.mc("BLA101", "BLA102")
        st >> t
        t >> m
        m.o1 >> e.minuten(7) >> e.text(untersuchen)
        satt = e.wenn(C.flag("blut1_kitchen_eaten"))
        m.o2 >> satt
        satt.true >> e.text("BLA105")
        k = e.kette(satt.false >> e.minuten(5), e.setze("blut1_kitchen_eaten"), e.wirkung("hunger", "=0"), e.text(essen))
        if schaden:
            k >> e.le(schaden)

    e = d.ereignis("BZ1-13", "Die Hornissen", wo="Blick auf die Kiste (24,7) (Objektcode 0x70, Z1BOX2), solange `blut1_hornets_destroyed` = 0",
                   notiz="Danach gilt die Kiste als Materialkiste (BZ1-14).")
    st = e.start()
    w = e.wenn(C.flag("blut1_hornets_destroyed", False))
    st >> w
    t = e.text("BLA28")
    m = e.mc("BLA29", "BLA30")
    w.true >> t
    t >> m
    m.o1 >> e.text("BLA31")
    e.kette(m.o2 >> e.minuten(5), e.text("BLA32"), e.setze("blut1_hornets_destroyed"), alarm(e, 1))
    tk, mk = e.janein("BLA53")
    w.false >> tk
    mk.o1 >> e.text("BLA54")
    e = d.ereignis("BZ1-14", "Materialkiste", wo="Blick auf die Kiste (20,9) (Objektcode 0x70, Z1BOX2)")
    t, m = e.janein("BLA53")
    e.start() >> t
    m.o1 >> e.text("BLA54")

    e = d.ereignis("BZ1-15", "Der Hundekäfig", wo="Blick auf den Käfig (25,17)/(26,17) (Objektcode 0x72, Z1BOX1)",
                   notiz="`blut1_dog_cage_state`: 0 Hunde drin, 1 geöffnet und Kampf gewonnen, 2 Hunde getötet. Bei 1 oder 2 zeigt das Spiel eine andere Käfig-Variante (Modelltabelle "
                         "Eintrag 19).")
    st = e.start()
    z0 = e.wenn(C.zaehler("blut1_dog_cage_state", "==", 0))
    st >> z0
    t = e.text("BLA60")
    m = e.mc("BLA61", "BLA62", abbruch=True)
    e.kette(z0.true >> e.ton(0x7F), t, m)
    k = e.kampf171((94, 4))
    m.o1 >> k
    k.won >> e.zaehler("blut1_dog_cage_state", 1, op="set")
    e.kette(m.o2 >> e.text("BLA66"), e.ton(0xA3), e.zaehler("blut1_dog_cage_state", 2, op="set"))
    r = e.held("random")
    m.cancelled >> r
    r >> e.text("BLA65", args=[r.held]) >> e.le("-(1W6+2)", ziel="ref", ref=r)
    z1 = e.wenn(C.zaehler("blut1_dog_cage_state", "==", 1))
    z0.false >> z1
    z1.true >> e.text("BLA63")
    z1.false >> e.text("BLA64")

    for feld in ((10, 20), (11, 14)):
        e = d.ereignis(f"BZ1-16-{feld[0]}-{feld[1]}", f"Geheimwand mit Schlüsselloch {feld}", wo=f"Blick auf {feld} (Objektcode 0x79, Z1SEC)",
                       notiz="Schlüssel: Item 266 Knochenschlüssel oder 273 Gußeisenschlüssel. "
                             + ("Original-Fehler: x und y vertauscht, die Kachel 8 landet auf (20,10); nach dem Neuladen steht die Wand wieder da. Hier das gemeinte Verhalten."
                                if feld == (10, 20) else ""))
        st = e.start()
        h = e.held("first")
        p = e.probe("skill", 51, mod=10, wer="ref", ref=h, knapp=True)
        e.kette(st, h, p)
        sch = e.wenn(C.item(266), C.item(273), oder=True)
        p.success >> e.text("BLA119", args=[h.held, P(h, "er")]) >> sch
        e.kette(sch.true >> e.text("BLA121", args=[h.held, P(h, "er")]), e.karte(feld[0], feld[1], "remove"), e.karte(feld[0], feld[1], "tile", "0x8"))
        sch.false >> e.text("BLA120")

    e = d.ereignis("BZ1-17", "Der Topfhelm", wo="Feldwechsel auf (9,10), solange `blut1_pot_helmet_taken` = 0")
    st = e.start()
    w = e.wenn(C.flag("blut1_pot_helmet_taken", False))
    st >> w
    t, m = e.janein("BLA17")
    w.true >> t
    m.o1 >> e.item(77) >> e.setze("blut1_pot_helmet_taken")

    for feld, merker in (((19, 5), "blut1_pit_19_5_state"), ((21, 25), "blut1_pit_21_25_state")):
        e = d.ereignis(f"BZ1-18-{feld[0]}-{feld[1]}", f"Fallgrube {feld}", wo=f"Feldwechsel auf {feld}",
                       notiz="Zustand 0 verdeckt, 1 scharf, 2 ausgelöst. Nichts setzt den Zustand auf 1 – die Gruben lösen im Original nie aus. Mit A40 aus "
                             "sind sie scharf, solange Vollalarm herrscht (`blut1_full_alarm`).")
        st = e.start()
        h = e.held("first")
        p = e.probe("skill", 51, mod=4, wer="ref", ref=h, knapp=True)
        z = e.wenn(C.zaehler(merker, "==", 2))
        st >> z
        z.true >> e.text("BLA36") >> e.minuten(5)
        z.false >> h
        h >> p
        scharf = e.wenn(C.zaehler(merker, "==", 1), C.flag("blut1_full_alarm"), oder=True)
        p.success >> scharf
        scharf.false >> e.text("BLA33")
        scharf.true >> e.text("BLA35", args=[h.held, P(h, "er")])
        scharf2 = e.wenn(C.zaehler(merker, "==", 1), C.flag("blut1_full_alarm"), oder=True)
        p.fail >> scharf2
        grube = e.zaehler(merker, 2, op="set")
        ausgeloest = e.text("BLA34")
        grube >> G.grubensturz(e, h, "1W5+1", ausgeloest)
        scharf2.true >> grube
        e.kette(ausgeloest, e.le("-(1W5+1)"), e.minuten(10))

    for satz, felder, schwelle, mod, hart, leicht, merker in (("A", "(3,7), (7,9), (3,12)", 3, -5, "-(1W6+4)", "-1W3", "blut1_rockfall_a_triggered"),
                                                             ("B", "(3,10), (6,12)", 1, -1, "-(1W5+7)", "-(1W4+1)", "blut1_rockfall_b_triggered")):
        e = d.ereignis(f"BZ1-19-{satz}", f"Steinschlag ({satz})", wo=f"Feldwechsel auf {felder}, bis er ausgelöst hat",
                       notiz=f"Nur bei mehr als {schwelle} Helden und wenn mindestens einer Schleichen {mod:+d} misslingt. Dann GE für jeden: misslingt sie einem, "
                             f"jeder Held {hart[1:]} LE, sonst {leicht[1:]} LE. `{merker}` := 1. Original-Fehler (behoben, F50): der Merker wird nie "
                             "gelesen, der Steinschlag kam bei jedem Betreten wieder.")
        st = e.start()
        gross = e.wenn(C.helden(">", schwelle), C.flag(merker, False))
        st >> gross
        s = e.probe("skill", 13, mod=mod, wer="all", regel="all", knapp=True)
        gross.true >> s
        g = e.probe("attribute", "agility", mod=0, wer="all", regel="all")
        s.fail >> e.text("BLA37") >> g
        g.fail >> e.le(hart) >> e.setze(merker)
        g.success >> e.le(leicht) >> e.setze(merker)

    richtungsmerker(d, "BZ1-20", "blut1_bolt_trap_from_north", [(7, 15)], [(7, 17)])
    e = d.ereignis("BZ1-20", "Die Bolzenfalle (7,16)", wo="Feldwechsel auf (7,16); (7,15) setzt `blut1_bolt_trap_from_north` := 1, (7,17) := 0 (BZ1-20-Richtung) – die Falle zielt auf Gruppen von Norden")
    st = e.start()
    nord = e.wenn(C.flag("blut1_bolt_trap_from_north"), C.flag("blut1_bolt_trap_motoricus", False))
    e.kette(st, e.text("BLA114"), nord)
    treffer_t = e.text("BLA115")
    # A97 (Z-01): kennt die Gruppe die Falle, kann Motoricus sie aus der Entfernung auslösen und entschärfen
    frage, aus = G.motoricus_falle(e, treffer_t, BOLZEN_BEKANNT, BOLZEN_ENTSCHAERFT,
                                   bekannt=(C.flag("blut1_bolt_trap_known"),))
    nord.true >> frage
    aus >> e.setze("blut1_bolt_trap_motoricus")
    e.kette(treffer_t, e.setze("blut1_bolt_trap_known"), e.le("-(1W17+7)"))

    richtungsmerker(d, "BZ1-21", "blut1_beetle_pit_from_east", [(9, 20)], [(7, 20)])
    e = d.ereignis("BZ1-21", "Die Schrötergrube (8,20)", wo="Feldwechsel auf (8,20); (9,20) setzt `blut1_beetle_pit_from_east` := 1, (7,20) := 0 (BZ1-21-Richtung) – nur von Osten",
                   notiz="Kein Auslösen, wenn jemand den Knochenschlüssel (266) oder Kupferschlüssel (281) trägt.")
    st = e.start()
    weg = e.wenn(C.flag("blut1_beetle_pit_triggered"))
    st >> weg
    weg.true >> e.text("BLA118")
    w = e.wenn(C.flag("blut1_beetle_pit_from_east"), C.item(266, vorhanden=False), C.item(281, vorhanden=False))
    weg.false >> w
    h = e.held("first")
    p = e.probe("skill", 51, mod=6, wer="ref", ref=h, knapp=True)
    e.kette(w.true >> h, p)
    p.success >> e.text("BLA116", args=[h.held])
    e.kette(p.fail >> e.text("BLA117"), e.le("-(1W8+7)"), e.setze("blut1_beetle_pit_triggered"), e.kampf171((11, 2)))

    e = d.ereignis("BZ1-22", "Der Stolperdraht (24,25)", wo="Feldwechsel auf (24,25), solange `blut1_tripwire_found` = 0",
                   notiz="Misslungen: `blut1_tripwire_missed` := 1 (nie gelesen) – der Draht hat im Original keine Wirkung. Mit A40 aus löst er sofort Alarm aus "
                         "(Zähler 100, BZ1-Alarm beim nächsten Schritt).")
    st = e.start()
    w = e.wenn(C.flag("blut1_tripwire_found", False))
    st >> w
    h = e.held("first")
    p = e.probe("skill", 51, mod=4, wer="ref", ref=h, knapp=True)
    e.kette(w.true >> h, p)
    p.success >> e.text("BLA75", args=[h.held]) >> e.setze("blut1_tripwire_found")
    draht = e.wenn(ALARM_REGEL)
    p.fail >> e.setze("blut1_tripwire_missed") >> draht
    e.kette(draht.true >> e.text(eigen=ALARM_DRAHT), e.setze("blut1_tripwire_found"), e.zaehler(ALARM, 100, op="set"))

    e = d.ereignis("BZ1-23", "Das Zwergenskelett (4,16)", wo="Feldwechsel auf (4,16), solange `blut1_dwarf_skeleton_plundered` = 0",
                   notiz="Totenangst +4: Original-Fehler (behoben, F35): das Original prüft „≠ 0“ statt „> 0“ – die Angst greift dort auch bei misslungener Probe. "
                         "Hier nur bei „unterliegt“ (gelungene Probe auf die schlechte Eigenschaft). Beruhiger = bester in CH (ist er der Verängstigte: "
                         "der erste, sonst der zweite marschfähige).")
    st = e.start()
    w = e.wenn(C.flag("blut1_dwarf_skeleton_plundered", False))
    st >> w
    t38, m38 = e.janein("BLA38")
    w.true >> t38
    t39 = e.text("BLA39")
    # A97 (Z-05): mit Nekropathia den toten Zwerg befragen – Hinweis auf die Geheimwände und die Schrötergrube
    geist = G.zauber_option("Mit Nekropathia den Toten befragen", G.NEKROPATHIA)
    geist[1].append(C.flag("blut1_dwarf_ghost_called", False))
    m39 = e.mc("=Ja", "=Nein", geist)
    t39 >> m39
    angst = e.wenn(C.helden(">", 1))
    m38.o1 >> t39
    nehmen = e.text("BLA40")
    e.kette(m39.o1 >> nehmen, e.geld("+520"), e.item(8), e.setze("blut1_dwarf_skeleton_plundered"), e.minuten(25), angst)
    m39.o2 >> angst
    frage = e.text(eigen="Wollt Ihr die Habe des Zwerges an Euch nehmen?")
    m_nach = e.mc("=Ja", "=Nein")
    frage >> m_nach
    m_nach.o1 >> nehmen
    m_nach.o2 >> angst
    ein, _, gut, zornig = G.tote_befragen(e, t39, BZ1_23_GEIST, "blut1_dwarf_ghost_called")
    m39.o3 >> ein
    e.kette(gut, e.tagebuch(eigen=BZ1_23_TAGEBUCH), frage)
    zornig >> frage
    a = e.held("best", nach=("negative", "necrophobia"))
    angst.true >> a
    pa = e.probe("negative", "necrophobia", mod=4, wer="ref", ref=a)
    a >> pa
    b2 = e.held("best", nach=("attribute", "charisma"), ohne=a)
    pa.port("succumb") >> e.text("BLA41", args=[a.held, P(a, "er")]) >> b2
    pc = e.probe("attribute", "charisma", mod=0, wer="ref", ref=b2, knapp=True)
    b2 >> pc
    pc.success >> e.text("BLA43", args=[b2.held, a.held, P(b2, "ihm"), P(a, "ihn")]) >> e.minuten(5)
    e.kette(pc.fail >> e.text("BLA42", args=[b2.held, P(a, "ihm"), a.held, P(a, "ihn")]), e.ton(0x7C), e.le("-1W6", ziel="ref", ref=a), e.minuten(5))

    for feld, satz, code in (((26, 12), 14, "BLA55"), ((16, 18), 15, "BLA92")):
        e = d.ereignis(f"BZ1-24-{feld[0]}-{feld[1]}", "Die Waffenkammer der Wachen", wo=f"Feldwechsel auf {feld}", notiz=f"Beutesatz {satz}.")
        st = e.start()
        voll = e.wenn(C.engine("stock_empty", f"spoil_{satz}", wahr=False))
        st >> voll
        t, m = e.janein(code)
        voll.true >> t
        m.o1 >> e.spoil(satz)

    e = d.ereignis("BZ1-25-23-15", "Hundezwinger", wo="Feldwechsel auf (23,15), solange die Hunde im Käfig sind (`blut1_dog_cage_state` = 0)")
    st = e.start()
    w = e.wenn(C.zaehler("blut1_dog_cage_state", "==", 0))
    st >> w
    w.true >> e.ton(0x7F) >> e.text("BLA59")
    e = d.ereignis("BZ1-25-24-14", "Hundefutter", wo="Feldwechsel auf (24,14)")
    t, m = e.janein("BLA67")
    e.start() >> t
    m.o1 >> e.minuten(2) >> e.text("BLA68")
    e = d.ereignis("BZ1-25-26-14", "Lederharnische der Hunde", wo="Feldwechsel auf (26,14)")
    e.start() >> e.text("BLA69")

    e = d.ereignis("BZ1-26", "Die Waffen der Oger", wo="Feldwechsel auf (23,21), solange `blut1_ogre_weapons_destroyed` = 0")
    st = e.start()
    w = e.wenn(C.flag("blut1_ogre_weapons_destroyed", False))
    st >> w
    t, m = e.janein("BLA73")
    w.true >> t
    e.kette(m.o1 >> e.text("BLA74"), e.minuten(25), alarm(e, 5), e.setze("blut1_ogre_weapons_destroyed"))

    e = d.ereignis("BZ1-27", "Die Latrine und der tote Ork", wo="Feldwechsel auf (22,29)",
                   notiz="Jedes Mal 10 %: Kampf gegen 1 Ork (Nr. 27). Sieg: Alarm + ein Wert aus dem Kampf ( Vermutung: Rundenzahl – hier nicht nachgebildet), "
                         "`blut1_unused_timer` := 1800 (nie gelesen). ①: `blut1_unused_timer` := 0, Gruppe auf (22,30).")
    st = e.start()
    erst = e.wenn(C.flag("blut1_latrine_entered", False))
    st >> erst
    z = e.zufall(10)
    erst.true >> e.text("BLA86") >> e.setze("blut1_latrine_entered") >> z
    erst.false >> z
    k = e.kampf171((27, 1))
    z.b1 >> k
    t = e.text("BLA87")
    m = e.mc("BLA88", "BLA89", G.zauber_option("ihn mit Skelettarius noch einmal losschicken?", G.SKELETTARIUS))
    e.kette(k.won >> e.zaehler("blut1_unused_timer", 1800, op="set"), t, m)
    # A97 (SK-1, Nutzerentscheidung 22.12.2026): Der tote Ork führt die Wachen in die Irre – Alarm vorbei, Lärmzähler −50, Boron −50
    s_ein, sk, s_gut, s_schlecht = G.zauber_ausgang(e, G.SKELETTARIUS, G.SKELETTARIUS_AE, t)
    m.o3 >> s_ein
    s_held = "{hero:%s}" % sk.id
    s_schlecht >> e.text(eigen=FREIWILLIGER["misslungen"].format(held=s_held)) >> t
    e.kette(s_gut >> e.text(eigen=FREIWILLIGER["gelungen"].format(held=s_held)), e.setze("blut1_full_alarm", False),
            e.zaehler(ALARM, -50, min=0), e.gott(5, -50))
    e.kette(m.o1 >> e.text("BLA90"), e.ton(0x70), e.zaehler("blut1_unused_timer", 0, op="set"), e.reise("BLUT1", 22, 30))

    e = d.ereignis("BZ1-28", "Die große Halle", wo="Feldwechsel auf (17,23), einmalig (`blut1_great_hall_entered`)")
    st = e.start()
    w = e.wenn(C.flag("blut1_great_hall_entered", False))
    st >> w
    w.true >> e.text("BLA93") >> e.setze("blut1_great_hall_entered")

    e = d.ereignis("BZ1-29", "Heu im Pferdestall (im Original nicht erreichbar)", wo="Objektcode 0x65 auf (30,28) – kein Modell der Ebene trägt 0x65; dort steht das Fass Z1CASK2 "
                   "(0x75). Für eigene Karten erhalten.",
                   notiz="Feuer: `blut1_hay_burning` := 1, `blut1_unused_timer` := 450, Gruppe auf (24,25). Später BLA84 – was `blut1_hay_burning` weiterzählt, ist offen (hier: Wert ≥ 2).")
    st = e.start()
    brennt = e.wenn(C.zaehler("blut1_hay_burning", "==", 1))
    st >> brennt
    brennt.true >> e.text("BLA85")
    gebrannt = e.wenn(C.zaehler("blut1_hay_burning", ">=", 2))
    brennt.false >> gebrannt
    gebrannt.true >> e.text("BLA84")
    t = e.text("BLA78")
    m = e.mc("BLA79", "BLA80", "BLA81")
    gebrannt.false >> t
    t >> m
    feuer = e.wenn(*FEUER, oder=True)
    m.o1 >> feuer
    m.o2 >> feuer
    e.kette(feuer.true >> e.text("BLA83"), e.zaehler("blut1_hay_burning", 1, op="set"), e.zaehler("blut1_unused_timer", 450, op="set"), e.reise("BLUT1", 24, 25))
    feuer.false >> e.text("BLA82")

    e = d.ereignis("BZ1-29-Fass", "Fass mit zähflüssigem Inhalt (im Original nicht erreichbar)", wo="Objektcode 0x65 auf einem anderen Feld als (30,28)")
    e.start() >> e.text("BLA0")

    for felder, mod, gewicht, merker in (("(27,4), (28,4), (27,5), (28,5)", 2, 1, "blut1_guard_fight_27_4_won"), ("(21,5)", 0, 1, None), ("(4,4)", 1, 1, None), ("(11,5)", 0, 2, None),
                                         ("(15,5)", 1, 2, None), ("(18,9)", 2, 3, None), ("(19,23)", 2, 3, None), ("(22,25)", 2, 1, None), ("(20,27)", 0, 2, None),
                                         ("(24,26), (24,27), (25,25), (25,26)", 1, 1, None), ("(11,20)", 0, 5, None), ("(14,17)", 2, 0, "blut1_guard_fight_14_16_won")):
        schleichfeld(d, "BZ1-S-" + felder.split(")")[0].strip("(").replace(",", "-"), felder, mod, gewicht, merker)
    e = d.ereignis("BZ1-S-14-16", "Wache (14,16)", wo="Feldwechsel auf (14,16), solange `blut1_guard_fight_14_16_won` = 0 (ohne Probe)")
    st = e.start()
    w = e.wenn(C.flag("blut1_guard_fight_14_16_won", False))
    st >> w
    k = e.kampf171((27, 1))
    w.true >> k
    k.won >> e.setze("blut1_guard_fight_14_16_won")

    e = d.ereignis("BZ1-W-29-2", "Wachposten (29,2)", wo="Feldwechsel auf (29,2) (Prüfung nach jedem Feldwechsel), bis zum Sieg",
                   notiz="Ein Orkveteran im Abstandsband 2 (13+ Felder); Vollalarm (4 Veteranen) tritt im Original nie ein, mit A40 aus schon.")
    st = e.start()
    w = e.wenn(C.flag("blut1_guard_post_29_2_defeated", False))
    st >> w
    voll = e.wenn(C.flag("blut1_full_alarm"))
    w.true >> voll
    for port, n in ((voll.true, 4), (voll.false, 1)):
        k = e.kampf171((120, n, 2))
        port >> k
        k.won >> e.setze("blut1_guard_post_29_2_defeated")
    for feld, merker, voll, tag, nacht, runde in (((21, 3), "blut1_guard_post_21_3_defeated", (6, 2, 5), (2, 2, 4), (1, 1, 5), 5), ((15, 3), "blut1_guard_post_15_3_defeated", (5, 3, 6), (1, 3, 4), (2, 1, 5), 5),
                                                  ((4, 2), "blut1_guard_post_4_2_defeated", (1, 4, 5), (1, 1, 3), (1, 1, 3), 5), ((16, 9), "blut1_guard_post_16_9_defeated", (5, 2, 5), (2, 2, 3), (1, 1, 4), 4)):
        wachposten(d, f"BZ1-W-{feld[0]}-{feld[1]}", f"({feld[0]},{feld[1]})", merker, (voll, tag, nacht), runde)
    alarm_auswertung(d, 1, "BLUT1", ALARM, "blut1_full_alarm", "blut1_alarm_noise_at")

    tueren(d, "BZ1-T", "Blick auf eine Tür (Objektcode 1)", [
        ((26, 5), 18, 0, 0x71), ((21, 4), 20, 0, 0x70), ((15, 4), 21, 3, 0x70), ((11, 6), 22, 3, 0x70), ((6, 5), 23, 9, 0x70), ((4, 3), 24, 3, 0x70),
        ((17, 9), 25, 3, 0x71), ((22, 12), 26, 3, 0x71), ((22, 15), 27, 6, 0x71), ((28, 21), 28, 0, 0x70), ((22, 24), 29, 0, 0x70), ((21, 29), 31, 0, 0x71),
        ((19, 27), 32, 15, 0x71), ((18, 23), 33, 2, 0x71), ((17, 17), 34, 11, 0x70), ((14, 18), 35, 11, 0x70), ((14, 15), 36, 11, 0x70), ((8, 14), 37, 11, 0x71),
        ((11, 24), 38, 9, 0x71), ((7, 25), 39, 10, 0x71)],
        notiz="Schlüssel: Tür 36 Gußeisenschlüssel (273), 37 Kupferschlüssel (281), 38 und 39 Goldschlüssel (211). Das Original kennt auch (20,5) → Tür 19 und "
              "(23,25) → Tür 30, dort steht keine Tür. Beim Öffnen Geräusch 0x61.")
    return d


ALARM23 = "blut_sneak_alarm_counter"          # Alarmzähler Ebene 2/3 – wird nie ausgewertet
SCHNEIDEWAFFEN = [2, 3, 4, 6]


def schleichfeld23(d, eid, felder, mod, gewicht, ebene):
    e = d.ereignis(eid, f"Schleichfeld {felder}", wo=f"Feldwechsel auf {felder}, jedes Mal",
                   notiz="Alarmzähler `blut_sneak_alarm_counter` (Ebene 2 und 3) – wird nie ausgewertet. Im Original legen auch nicht marschfähige Helden die Probe ab.")
    jeder = e.jeder()
    e.start() >> jeder
    p = e.probe("skill", 13, mod=mod, wer="ref", ref=jeder, knapp=True)
    jeder.each >> p
    p.fail >> e.zaehler(ALARM23, gewicht, max=100)
    return e


def wache23(d, eid, felder, merker, tag, nacht, sieg=None, notiz="", alarm_g=None):
    """Wachposten/Kampffeld (Feldwechsel): tag/nacht = Gruppenlisten [(monster, anzahl, band, runde, chance)] oder None (kein Kampf);
    alarm_g = Gruppen bei Alarm (`blut2_alarm`, im Original nie gesetzt, mit A40 aus von BZ2-Alarm)."""
    e = d.ereignis(eid, f"Wachposten {felder}", wo=f"Feldwechsel auf {felder} (Prüfung nach jedem Feldwechsel)" + (", bis zum Sieg" if merker else ""),
                   notiz=("Jede Chance wird einzeln gewürfelt; kommt keine Gruppe zustande, gibt es keinen Kampf. Die Alarm-Variante (`blut2_alarm`) tritt im Original nie ein, "
                          "mit A40 aus schon. " + notiz).strip())
    st = e.start()
    weiter = st
    if merker:
        w = e.wenn(C.flag(merker, False))
        st >> w
        weiter = w.true
    kaempfe = []
    if alarm_g:
        al = e.wenn(C.flag("blut2_alarm"))
        weiter >> al
        k = e.kampf171(*alarm_g)
        al.true >> k
        kaempfe.append(k)
        weiter = al.false
    if tag == nacht:
        k = e.kampf171(*tag)
        weiter >> k
        kaempfe.append(k)
    else:
        zeit = e.wenn(TAG)
        weiter >> zeit
        for port, gruppen in ((zeit.true, tag), (zeit.false, nacht)):
            if gruppen:
                k = e.kampf171(*gruppen)
                port >> k
                kaempfe.append(k)
    for k in kaempfe:
        ende = k.won
        if merker:
            ende = ende >> e.setze(merker)
        if sieg:
            sieg(e, ende)
    return e


AEOLITUS = 77
ABVENENUM = 76


def vergiftete_faesser(e):
    """PT2 (A97, Z-21): hinter den Vorräten vergiftete Fässer; Abvenenum macht fünf Proviantpakete daraus (einmalig, 10 AP
    für den Zaubernden). Liefert den Eingang."""
    w = G.mehr_inhalt(e, C.flag("phextempel_poisoned_casks_cleaned", False))
    t = e.text(eigen="Hinter den Vorräten stehen noch einige Fässer mit Pökelfleisch und Zwieback. Doch ein scharfer, "
                     "bitterer Geruch steigt aus ihnen auf – wer immer sich hier vor Dieben schützen wollte, hat den Inhalt "
                     "vergiftet.")
    w.true >> t
    kann = e.wenn(G.zauber_kann(ABVENENUM))
    t >> kann
    m = e.mc("=Das Gift mit Abvenenum aus den Vorräten ziehen", "=Die Fässer stehen lassen")
    kann.true >> m
    k, ok = G.zauber(e, ABVENENUM)
    m.o1 >> k
    e.kette(ok.true >> e.text(eigen=f"{{hero:{k.id}}} legt die Hände auf die Fässer und spricht die Formel. Ein grünlicher "
                                     "Dunst steigt aus dem Holz und verweht – zurück bleibt nur der Duft von Salz und Rauch. "
                                     "Aus den gereinigten Vorräten lassen sich fünf Proviantpakete packen."),
            e.setze("phextempel_poisoned_casks_cleaned"), e.ap(10, ziel="ref", ref=k), e.item(45, 5))
    return w


def netz_aeolitus(e, frage, weiter, geschafft):
    """Spinnennetz (A97, Z-10): Aeolitus zerreißt das Netz, ohne dass jemand es berühren muss – auch allein und ohne
    passende Waffen. Liefert den Eingang; weiter = wie im Original, geschafft = Netz zerrissen (einmalig 10 AP)."""
    w = G.mehr_inhalt(e, G.zauber_kann(AEOLITUS))
    w.false >> weiter
    m = e.mc("=Das Netz mit einem Windstoß zerreißen (Aeolitus)", "=Das Netz zerschneiden")
    w.true >> e.text(eigen=frage) >> m
    m.o2 >> weiter
    k, ok = G.zauber(e, AEOLITUS)
    m.o1 >> k
    ok.false >> weiter
    t = e.text(eigen=f"{{hero:{k.id}}} ruft einen Windstoß herbei. Heulend fährt er in das Netz; die klebrigen Stränge reißen, "
                     "flattern auf und wehen in Fetzen davon – ohne dass einer von Euch sie berühren musste.")
    ok.true >> t
    ap_ein, ap_aus = G.einmal_ap(e, "blut2_web_aeolitus_ap", 10, ref=k)
    t >> ap_ein
    ap_aus >> geschafft
    return w


def netz_allein(e, h):
    """Allein im Netz: im Original stirbt der Held; A91 modern (Forum E-20) kommt er nach langem Ringen frei (2W6 LE,
    mindestens 1 bleibt, eine Stunde), das Netz bleibt."""
    tod = G.sofort_tod(e)
    h >> tod
    tod.true >> e.text("BLB85", args=[h.held, P(h, "er"), P(h, "er"), h.held]) >> e.le("-le", ziel="ref", ref=h)
    e.kette(tod.false >> e.text(eigen=f"{h.held} verheddert sich in den klebrigen Fäden. Erst nach langem, verzweifeltem Ringen "
                                     f"kommt {P(h, 'er')} frei – zerschunden, aber am Leben."),
            e.minuten(60), e.le("-2W6", ziel="ref", ref=h, grenze=1))


def netz(d, feld, merker, kampf_merker, spinnen):
    e = d.ereignis(f"BZ2-17-{feld[0]}-{feld[1]}", f"Spinnennetz {feld}", wo=f"Blick auf das Netz {feld} (Objektcode 0x78, Z2WEB1)",
                   notiz="Erster und zweiter marschfähiger Held müssen eine Stichwaffe, ein Schwert, eine Axt oder einen Zweihänder führen (Kampftalent 2, 3, 4, 6 – Engine "
                         "first_two_wield). Zeit + 50 − (KK₁ + KK₂ + 1) Minuten (Engine web_cut_time), Netz entfernt (Feldobjekt 15, Kachel 0x74/0x75 – Engine web_removed). "
                         "Allein: der Held stirbt.")
    st = e.start()
    allein = e.wenn(C.helden("==", 1))
    weg = e.engine("web_removed")
    schnitt = e.setze(merker)
    weg >> schnitt
    st >> netz_aeolitus(e, "Ein dickes, klebriges Spinnennetz versperrt den Gang.", allein, weg)
    h = e.held("first")
    allein.true >> h
    netz_allein(e, h)
    waffen = e.wenn(C.engine("first_two_wield", *SCHNEIDEWAFFEN))
    allein.false >> waffen
    a = e.held("first")
    waffen.false >> a
    b2 = e.held("first", ohne=a)
    e.kette(a, b2, e.text("BLB86", args=[a.held, b2.held]))
    e.kette(waffen.true >> e.text("BLB84"), e.engine("web_cut_time"), weg)
    if spinnen:
        w = e.wenn(C.flag(kampf_merker, False))
        schnitt >> w
        k = e.kampf171(*spinnen)
        w.true >> netz_stillhalten(e, k, e.setze(kampf_merker))
        k.won >> e.setze(kampf_merker)
    return e


# A97 (SB-4, Nutzerentscheidung 18.12.2026): beim Zerschneiden bleibt ein Held im Netz hängen; wer stillhält (Selbstbeherrschung
# +2), bleibt von den Spinnen unbemerkt – kein Kampf. {held} = der Held im Netz
NETZ_HAENGT = ("Mit jedem Hieb lösen sich die Fäden ein Stück weiter – doch dann schnellt ein abgetrennter Strang zurück und "
               "wickelt sich um den Arm von {held}. Im Nu klebt {er} mit Schulter und Hüfte im Netz fest. Das ganze Gespinst "
               "erzittert, und aus der Dunkelheit dahinter dringt ein leises, hohes Pfeifen. Etwas Großes regt sich dort und tastet "
               "sich auf vielen Beinen über die Fäden heran. „Nicht bewegen!“, zischt jemand. „Sie spüren jedes Zittern!“")
NETZ_STILL = ("{held} hält den Atem an. Ein haariges Bein streift {seinen} Nacken, tastet über {seine} Wange und verharrt. Jeder "
              "Muskel schreit danach, sich loszureißen – doch {held} rührt sich nicht. Nach einer endlos scheinenden Weile zieht "
              "sich das Wesen zurück, das Pfeifen verhallt in der Tiefe der Höhle. Vorsichtig schneidet Ihr {ihn} frei.")
NETZ_ZAPPELT = ("Als das erste haarige Bein {held} berührt, ist es um {seine} Beherrschung geschehen. {Er} schreit auf und "
                "reißt wild an den Fäden – das ganze Netz bebt. Ein schrilles Pfeifen antwortet aus der Dunkelheit, dann noch eines "
                "und noch eines …")


def netz_stillhalten(e, kampf, unbemerkt):
    """SB-4: vor dem Spinnenkampf (Knoten kampf) bleibt ein zufälliger Held im Netz hängen; Selbstbeherrschung +2 gelungen →
    unbemerkt (Knoten unbemerkt, kein Kampf), sonst der Kampf. Liefert den Eingang."""
    w = G.mehr_inhalt(e)
    w.false >> kampf
    h = e.held("random")
    w.true >> h
    sb = e.probe("skill", G.SELBSTBEHERRSCHUNG, mod=2, wer="ref", ref=h)
    h >> e.text(eigen=NETZ_HAENGT.format(held=h.held, er=P(h, "er"))) >> sb
    sb.success >> e.text(eigen=NETZ_STILL.format(held=h.held, seinen=P(h, "seinen"), seine=P(h, "seine"), ihn=P(h, "ihn"))) >> unbemerkt
    sb.fail >> e.text(eigen=NETZ_ZAPPELT.format(held=h.held, seine=P(h, "seine"), Er=P(h, "Er"))) >> kampf
    h.none >> kampf
    return w


STEIN_INGRAMOSCH = ("„Und nun?“ fragt %s. „Der Elf in Kvirasim hat gesagt, den Stein müsse der Zwerg Ingramosch bekommen. Zuletzt hieß es, er halte sich in Lowangen auf. Wenn er dort nicht mehr ist, weiß vielleicht jemand in "
                    "der Stadt, wohin er gezogen ist – oder man kennt ihn anderswo. Ein Zwergenprinz reist nicht, ohne dass es sich "
                    "herumspricht.“")
STEIN_INGRAMOSCH_TAGEBUCH = ("Wir haben den Salamanderstein wieder! Er gehört in die Hände des Zwergen Ingramosch, doch wo steckt er? "
                             "Zuletzt soll er in Lowangen gewesen sein. Wir sollten uns dort und in den anderen Städten nach ihm umhören.")
# Forum D-05 (Nutzerentscheidung 12.12.2026, fest): nach dem Fund des Steins beim toten Schwarzmagier
MAGIER_UEBERWAELTIGT = "Die Orks müssen ihn und seine Gefährten überwältigt haben. Von den anderen Magiern fehlt jede Spur."
# Forum D-06 (Nutzerentscheidung 12.12.2026, fest): verdeckte Magiekunde-Probe vor dem Gespräch mit Praiodan
PRAIODAN_FREMD = ("Während Praiodan spricht, wird %s stutzig. Sechs Wochen in diesem Loch – und doch wirkt der Ritter kaum "
                  "geschwächt. Seine Haut ist bleich, aber nicht ausgezehrt, und in seinen Augen liegt ein seltsamer Glanz. Als er "
                  "die Hand durch das Gitter streckt, glaubt %s, einen Hauch von etwas Fremdem zu spüren: kalt, alt und ganz sicher "
                  "nicht menschlich. Doch der Eindruck verfliegt so schnell, wie er gekommen ist.")
PRAIODAN_FREMD_TAGEBUCH = ("In den Kerkern der Blutzinnen trafen wir Praiodan vom Tann. %s hat an ihm etwas Fremdes gespürt, eine "
                           "kalte, unmenschliche Kraft. Wir sollten ihn im Auge behalten.")


# A97 (Nutzerentscheidung 18.12.2026): Praiodan ist ein Vampir – mit Illusionen zerstören entlarvt ({held} = wer es merkt
# bzw. zaubert). Eigene Gegnerart 200 „Vampir“ (eigene Figur seit 22.12.2026, godot/combat/enemies/200_vampire.tres)
PRAIODAN_VAMPIR_AP_ZAUBER = 70
PRAIODAN_VAMPIR_AP_SIEG = 60
PRAIODAN_VAMPIR_MONSTER = 200
PRAIODAN_VAMPIR_WALDKAMPF = 3        # Brett des Waldkampfs FST043 außerhalb eines Dungeons
PRAIODAN_ENTLARVT = "blut2_praiodan_unmasked"
PRAIODAN_KETTENHEMD = 197
PRAIODAN_VAMPIR = {
    "menschenkenntnis": "{held} beobachtet Praiodan genau, während er spricht. Seine Worte sind höflich und wohlgesetzt, "
                        "doch sein Blick wandert immer wieder zu Euren Hälsen, und einmal fährt seine Zunge rasch über die "
                        "Lippen. Ein Mann, der sechs Wochen in diesem Loch gehungert hat, müsste anders aussehen – und anders "
                        "reden. {held} ist sicher: Dieser Ritter verbirgt etwas.",
    "menschenkenntnis_tagebuch": "In den Kerkern der Blutzinnen trafen wir Praiodan vom Tann. {held} traut ihm nicht – er "
                                 "verbirgt etwas.",
    "antwort": "Illusionen zerstören auf ihn sprechen?",
    "entlarvt": "{held} spricht die Formel und deutet auf den Ritter. Die Luft um Praiodan flimmert, und sein Gesicht "
                "verschwimmt wie ein Bild im Wasser. Darunter kommt etwas anderes zum Vorschein: Haut, so bleich und "
                "dünn wie Pergament, eingesunkene Augen, in denen ein rotes Glimmen liegt, und lange, spitze Eckzähne. "
                "„Du hättest mich nicht stören sollen“, zischt die Kreatur. Mit einem Ruck reißt sie das Gitter aus "
                "dem Stein und stürzt sich auf Euch!",
    "misslungen": "{held} spricht die Formel, doch nichts geschieht. Praiodan sieht Euch verwundert an. „Ist Euch nicht "
                  "wohl?“",
    "inventar": "{held} spricht die Formel, und plötzlich flimmert die Luft um Praiodan. Sein Gesicht verschwimmt, und "
                "darunter kommt eine bleiche, ausgezehrte Fratze mit glühenden Augen und langen Eckzähnen zum Vorschein. "
                "„So viele Tage an Eurer Seite“, faucht die Kreatur, „und jede Nacht habe ich überlegt, wen von Euch ich "
                "mir zuerst hole. Jetzt nehme ich mir alle!“",
    "sieg": "Mit einem markerschütternden Schrei bricht der Vampir zusammen. Seine bleiche Haut wird grau, zerfällt zu "
            "Staub, und ein kalter Hauch weht durch die Luft. Zurück bleiben nur ein rostiges Kettenhemd und ein Häufchen "
            "Asche.",
    "flucht": "Ihr flieht, so schnell Ihr könnt. Hinter Euch hallt ein kaltes Lachen – dann ist es still. Den Vampir seht "
              "Ihr nicht wieder.",
    "tagebuch": "Praiodan vom Tann war kein Ritter, sondern ein Vampir! Wir haben ihn entlarvt und vernichtet.",
}


def praiodan_kampf(e, vorher, zaubernd):
    """A97: Praiodan ist entlarvt – AP für den Zaubernden, Kampf gegen den Vampir (in einem Dungeon auf der Karte, sonst
    im Wald), Sieg: AP für alle und Tagebuch."""
    k = e.kampf171((PRAIODAN_VAMPIR_MONSTER, 1))
    k.d["outside_fight"] = PRAIODAN_VAMPIR_WALDKAMPF
    k.d["can_flee"] = True
    k.d["loot"] = [PRAIODAN_KETTENHEMD]      # das rostige Kettenhemd aus dem Siegtext
    e.kette(vorher, e.ap(PRAIODAN_VAMPIR_AP_ZAUBER, ziel="ref", ref=zaubernd), e.setze(PRAIODAN_ENTLARVT), k)
    e.kette(k.won, e.text(eigen=PRAIODAN_VAMPIR["sieg"]), e.ap(PRAIODAN_VAMPIR_AP_SIEG), e.tagebuch(eigen=PRAIODAN_VAMPIR["tagebuch"]))
    k.fled >> e.text(eigen=PRAIODAN_VAMPIR["flucht"])


def blut2():
    d = Datei("dungeon_blutzinnen2", "static", kuerzel=DUNGEON, prefix="blut2", doku=DOKU + " §8 Ebene 2")

    e = d.ereignis("BZ2-1", "Gefängnistage", wo="Bei jedem Bildaufbau, solange `blut2_imprisonment_running` = 1 (gesetzt nach der Gefangennahme: POINT.LTX 9–22 „ergeben“ → `game_travel_location_state` := −2, "
                   "Ankunft: `blut2_was_imprisoned` := 1, `blut2_imprisonment_running` := 1, Gruppe in BLUT2 (6,23), Blick Ost)",
                   notiz="Tag 1 vorher: die Ausrüstung wird abgenommen (Knoten „Item entfernen“ mit Filter und Vorrat als Ziel): je verfügbarem Held und Inventarplatz Gift/Kraut/Trank/Magisches → "
                         "Beutesatz 0x34, Nahrung vernichtet, Rüstungen → 0x35, Waffen → 0x36, übriges → 0x33; ausgenommen Zauberstab (133) und Hexenbesen (140). "
                         "Dann jeder Held Hose (49, Beine) und Schuhe (50, Füße), Heldinnen zusätzlich Hemd (48, Rumpf). Tagebucheintrag. "
                         "Je Tag: Hunger und Durst aller Helden aller Gruppen zurückgesetzt, +1 Tag (wie Schlaf).")
    st = e.start()
    w = e.wenn(C.flag("blut2_imprisonment_running"))
    st >> w
    tag = e.zaehler("blut2_imprisonment_days", 1)
    w.true >> tag
    vorige = None
    for n, code in enumerate(("BLB99", "BLB100", "BLB101", "BLB102", "BLB103", "BLB104"), 1):
        c = e.wenn(C.zaehler("blut2_imprisonment_days", "==", n))
        (tag if vorige is None else vorige.false) >> c
        vorige = c
        k = c.true
        if n == 1:
            # Ausrüstung abnehmen (das Original sperrt dabei kurz das Tagebuch, damit das
            # Umverteilen keine „hat … erhalten“-Einträge schreibt – im Port entfällt das): Magisches und Gift/Kraut/Trank → 0x34, Nahrung weg, Rüstungen → 0x35, Waffen → 0x36,
            # Übriges → 0x33; Zauberstab und Hexenbesen bleiben. Dann Gefängniskleidung.
            stab = [133, 140]
            k = e.kette(k >> e.abnehmen({"magic": "magic", "except_items": stab}, "stock", "spoil_52"),
                        e.abnehmen({"kinds": ["consumable"], "except_items": stab}, "stock", "spoil_52"),
                        e.abnehmen({"kinds": ["food"]}),
                        e.abnehmen({"kinds": ["armour"], "except_items": stab}, "stock", "spoil_53"),
                        e.abnehmen({"kinds": ["weapon"], "except_items": stab}, "stock", "spoil_54"),
                        e.abnehmen({"kinds": ["other"], "except_items": stab}, "stock", "spoil_51"),
                        e.item(49, platz="05_LegsSlot"), e.item(50, platz="13_FootSlot"),
                        e.item(48, platz="09_TorsoSlot", geschlecht="female"))
        k = e.kette(k >> e.wirkung("hunger", "=0"), e.wirkung("thirst", "=0"), e.stunden(24), e.text(code))
        if n == 6:
            e.kette(k, e.item(134), e.item(110), e.item(219), e.item(22), e.zaehler("blut2_imprisonment_days", 0, op="set"), e.setze("blut2_imprisonment_running", False))

    for felder, code in (("(1,7), (1,10), (1,16)", "BLB49"), ("(5,7), (5,17)", "BLB58"), ("(5,11)", "BLB50")):
        e = d.ereignis("BZ2-2-" + felder.split(")")[0].strip("(").replace(",", "-"), "Zelle", wo=f"Feldwechsel auf {felder}")
        e.start() >> e.text(code)
    e = d.ereignis("BZ2-2-5-21", "Die eigene Zelle", wo="Feldwechsel auf (5,21)")
    st = e.start()
    g = e.wenn(C.flag("blut2_was_imprisoned"))
    st >> g
    g.true >> e.text("BLB51")
    g.false >> e.text("BLB50")

    for feld, merker, partner, wer in (("(1,13)/(1,14)", "blut2_thurazz_talked", 0, "Thurazz"), ("(1,19)/(1,20)", "blut2_praiodan_talked", 1, "Praiodan vom Tann")):
        e = d.ereignis(f"BZ2-3-{partner}", wer, wo=f"Feldwechsel auf {feld}, einmalig",
                       notiz=f"Gespräch BLUT.TLK Partner {partner} (Dialogbaum DUNGEONS.md §8); Zustand Z3 („mitkommen“): {wer} tritt als NPC {1 if partner == 0 else 3} bei.")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        gespraech = e.dialog(f"BLUT.TLK#{partner}")
        if partner == 1:
            # Forum D-06 (Nutzerentscheidung 12.12.2026, fest): verdeckte Magiekunde-Probe aller Helden vor dem Gespräch.
            # A97 (Nutzerentscheidung 18.12.2026): misslingt sie, genügt auch Menschenkenntnis; danach lässt sich Praiodan
            # mit Illusionen zerstören entlarven (70 AP für den Zaubernden) – er ist ein Vampir, Kampf (60 AP für alle)
            p = e.probe("skill", 39, wer="all", regel="any")
            e.kette(w.true >> e.setze(merker), p)
            mehr = G.mehr_inhalt(e)
            e.kette(p.success, e.text(eigen=PRAIODAN_FREMD % (p.held, p.held)),
                    e.tagebuch(eigen=PRAIODAN_FREMD_TAGEBUCH % p.held), mehr)
            mehr.false >> gespraech
            m = e.mc(G.zauber_option(PRAIODAN_VAMPIR["antwort"], G.ILLUSION), "=mit ihm reden?")
            mehr.true >> m
            m.o2 >> gespraech
            mehr2 = G.mehr_inhalt(e)
            p.fail >> mehr2
            mehr2.false >> gespraech
            pm = e.probe("skill", G.MENSCHENKENNTNIS, wer="all", regel="any")
            mehr2.true >> pm
            pm.fail >> gespraech
            e.kette(pm.success, e.text(eigen=PRAIODAN_VAMPIR["menschenkenntnis"].format(held=pm.held)),
                    e.tagebuch(eigen=PRAIODAN_VAMPIR["menschenkenntnis_tagebuch"].format(held=pm.held)), m)
            ein, kz, ok = G.zauber_versuch(e, G.ILLUSION, G.ILLUSION_AE, m)
            m.o1 >> ein
            ok.false >> e.text(eigen=PRAIODAN_VAMPIR["misslungen"].format(held=kz.held)) >> gespraech
            praiodan_kampf(e, ok.true >> e.text(eigen=PRAIODAN_VAMPIR["entlarvt"].format(held=kz.held)), kz)
        else:
            w.true >> e.setze(merker) >> gespraech

    e = d.ereignis("BZ2-Praiodan-Zauber", "A97: Praiodan entlarvt (Illusionen zerstören aus dem Inventar)",
                   wo="Illusionen zerstören aus dem Inventar, während Praiodan in der aktiven Gruppe ist (MagicDSA2, überall)",
                   notiz="Port (A97, Nutzerentscheidung 18.12.2026): Praiodan verlässt die Gruppe als Vampir; der Zaubernde erhält 70 AP, "
                         "Sieg 60 AP für alle. In einem Dungeon Kampf auf der Karte, sonst auf dem Waldbrett von Kampf 3.")
    h = e.held("trigger")
    weg = e.kette(e.start(), h, e.text(eigen=PRAIODAN_VAMPIR["inventar"].format(held=h.held)), e.npc("leave", "orc_cave_warrior"))
    praiodan_kampf(e, weg, h)
    e = d.ereignis("BZ2-4", "Das Spiegelamulett im Stroh (1,17)", wo="Feldwechsel auf (1,17), einmalig (`blut2_field_amulet_taken`)",
                   notiz="Original-Fehler (behoben, F36): Feldwechsel und Strohlager (BZ2-13) haben getrennte Merker – das Amulett gab es zweimal. Hier ist "
                         "es an beiden Stellen zu finden, wer es an einer gefunden hat, findet es an der anderen nicht mehr (beide Merker).")
    st = e.start()
    w = e.wenn(C.flag("blut2_field_amulet_taken", False), C.flag("blut2_straw_amulet_taken", False))
    st >> w
    e.kette(w.true >> e.text("BLB59"), e.item(321), e.setze("blut2_field_amulet_taken"), e.setze("blut2_straw_amulet_taken"))

    e = d.ereignis("BZ2-5", "Der tote Schwarzmagier", wo="Feldwechsel auf (1,22) oder (1,23)",
                   notiz="Nur wenn der Salamanderstein der Gruppe vor Lowangen von den Schwarzmagiern abgenommen wurde (`game_salamander_stone_with_black_mages` = 1).")
    st = e.start()
    w = e.wenn(C.zaehler("game_salamander_stone_with_black_mages", "==", 1))
    st >> w
    w.false >> e.text("BLB58")
    t105, m105 = e.janein("BLB105")
    w.true >> t105
    h = e.held("first")
    t106, m106 = e.janein("BLB106", args=[h.held])
    m105.o1 >> h
    h >> t106
    # Forum D-01 (Nutzerentscheidung 12.12.2026, fest): Hinweis, Ingramosch zu suchen, ohne Tjolmar zu nennen
    h2 = e.held("first")
    # Forum D-05 (fest): was aus den übrigen Magiern wurde
    e.kette(m106.o1 >> e.text("BLB107"), e.text(eigen=MAGIER_UEBERWAELTIGT), e.item(279), e.zaehler("game_salamander_stone_with_black_mages", 2, op="set"), h2,
            e.text(eigen=STEIN_INGRAMOSCH % h2.held), e.tagebuch(eigen=STEIN_INGRAMOSCH_TAGEBUCH))

    for feld, satz in (((27, 2), 0x34), ((10, 18), 0x35)):
        e = d.ereignis(f"BZ2-6-{feld[0]}-{feld[1]}", "Ablage der Ausrüstung", wo=f"Blick auf die Truhe {feld} (Objektcode 0x67)",
                       notiz="0x34: Tränke, Kräuter, Magisches; 0x35: Rüstungen. Waffen (0x36) und Rest (0x33) liegen in Ebene 3.")
        e.start() >> e.spoil(satz)
    truhen(d, "BZ2-7", "Blick auf die Truhe (Objektcode 0x67)", [((17, 11), 15), ((19, 16), 16), ((5, 3), 18)])
    e = d.ereignis("BZ2-7-16-19", "Truhe mit Plunder", wo="Blick auf die Truhe (16,19) (Objektcode 0x67)")
    e.start() >> e.text("BLB115")

    for feld, ziel, ort, blick, code in (((20, 1), (1, 2), "BLUT1", 0, "BLB109"), ((28, 18), (8, 18), "BLUT1", 1, "BLB109"),
                                         ((27, 6), (25, 2), "BLUT3", 2, "BLB108"), ((28, 16), (22, 13), "BLUT3", 1, "BLB108")):
        e = d.ereignis(f"BZ2-8-{feld[0]}-{feld[1]}", "Treppe", wo=f"Blick auf die Treppe {feld} (Objektcode 0x66)")
        e.kette(e.start(), e.text(code), e.reise(ort, ziel[0], ziel[1], blick=blick))

    e = d.ereignis("BZ2-9", "Grubenfallen", wo="Feldwechsel auf (13,24), (3,18) oder (3,12)",
                   notiz="Die Gruben werden nur bei Alarm (`blut2_alarm`) scharf – den setzt im Original nichts (mit A40 aus BZ2-Alarm). "
                         "Mit Alarm: offene Grube BLB23 (+5 Min.), sonst BLB24, Sturz 1–6 LE je Held, +15 Min., Grube offen (`blut2_pit_13_24_open`, `blut2_pit_3_18_open`, `blut2_pit_3_12_open`).")
    st = e.start()
    al = e.wenn(C.flag("blut2_alarm"))
    st >> al
    h = e.held("first")
    p = e.probe("skill", 51, mod=4, wer="ref", ref=h)
    e.kette(al.false >> h, p)
    p.success >> e.text("BLB22")
    # Mit Alarm (im Original nie, mit A40 aus von BZ2-Alarm): offene Grube BLB23, sonst Sturz BLB24
    h2 = e.held("first")
    al.true >> h2
    vorige = h2
    for feld, merker in (("13,24", "blut2_pit_13_24_open"), ("3,18", "blut2_pit_3_18_open"), ("3,12", "blut2_pit_3_12_open")):
        hier = e.wenn(C.feld(feld))
        vorige >> hier
        offen = e.wenn(C.flag(merker))
        hier.true >> offen
        offen.true >> e.text("BLB23") >> e.minuten(5)
        # A97: Wurfhaken und Seil bremsen den Sturz
        grube = e.setze(merker)
        offen.false >> grube
        sturz = e.text("BLB24")
        grube >> G.grubensturz(e, h2, "1W6", sturz)
        e.kette(sturz, e.le("-1W6"), e.minuten(15))
        vorige = hier.false

    for satz, felder, mod, hart, leicht, merker in (("A", "(22,22)", -4, "-(1W6+4)", "-1W3", "blut2_rockfall_a_triggered"), ("B", "(26,26), (28,29)", -2, "-(1W7+5)", "-(1W3+1)", "blut2_rockfall_b_triggered"),
                                                   ("C", "(14,34)", -4, "-(1W4+4)", "-1W4", "blut2_rockfall_c_triggered"), ("D", "(10,39), (11,39)", -4, "-(1W8+7)", "-8", "blut2_rockfall_d_triggered")):
        e = d.ereignis(f"BZ2-10-{satz}", f"Steinschlag ({satz})", wo=f"Feldwechsel auf {felder}, bis er ausgelöst hat",
                       notiz=f"Nur bei mehr als 3 Helden und wenn mindestens einer Schleichen {mod:+d} misslingt. GE aller verfügbaren Helden: misslingt sie einem, "
                             f"jeder Held {hart[1:]} LE, sonst {leicht[1:]} LE. `{merker}` := 1. Original-Fehler (behoben, F50): der Merker wird nie "
                             "gelesen, der Steinschlag kam bei jedem Betreten wieder.")
        st = e.start()
        gross = e.wenn(C.helden(">", 3), C.flag(merker, False))
        st >> gross
        s = e.probe("skill", 13, mod=mod, wer="all", regel="all", knapp=True)
        gross.true >> s
        g = e.probe("attribute", "agility", mod=0, wer="all", regel="all")
        s.fail >> e.text("BLB26") >> g
        g.fail >> e.le(hart) >> e.setze(merker)
        g.success >> e.le(leicht) >> e.setze(merker)

    for feld, merker in (((10, 7), "blut2_kennel_10_7_searched"), ((16, 7), "blut2_kennel_ring_taken")):
        e = d.ereignis(f"BZ2-11-{feld[0]}-{feld[1]}", "Hundezwinger", wo=f"Feldwechsel auf {feld}, solange `{merker}` = 0",
                       notiz="Gestank: alle Helden CH −2 für einen Tag, höchstens einmal am Tag (24 Stunden, Zeitgeber blut2_kennel_stench).")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        t, m = e.janein("BLB6")
        w.true >> t
        stinkt = e.wenn(C.zeitgeber("blut2_kennel_stench", laeuft=False))
        if feld == (10, 7):
            e.kette(m.o1 >> e.minuten(10), e.text("BLB7"), e.setze(merker), stinkt)
            stinkt.true >> e.zeitgeber("blut2_kennel_stench", 1440) >> e.wert_aendern("attribute", "charisma", "-2", dauer=24)
        else:
            t8, m8 = e.janein("BLB8")
            e.kette(m.o1 >> e.minuten(10), stinkt)
            e.kette(stinkt.true >> e.zeitgeber("blut2_kennel_stench", 1440), e.wert_aendern("attribute", "charisma", "-2", dauer=24), t8)
            stinkt.false >> t8
            m8.o1 >> e.item(165) >> e.setze(merker)

    for tuer_nr, feld, merker in ((44, (10, 6), "blut2_war_dogs_door_44_defeated"), (46, (16, 6), "blut2_war_dogs_door_46_defeated")):
        e = d.ereignis(f"BZ2-12-{tuer_nr}", f"Die Kampfhunde hinter Tür {tuer_nr}", wo=f"Beim Öffnen der Tür {tuer_nr} {feld}, solange `{merker}` = 0",
                       notiz="Kampfhunde (Nr. 108): 4 am Tag, 8 nachts.")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        zeit = e.wenn(TAG)
        w.true >> e.text("BLB9") >> zeit
        for port, n in ((zeit.true, 4), (zeit.false, 8)):
            k = e.kampf171((108, n))
            port >> k
            k.won >> e.setze(merker)

    e = d.ereignis("BZ2-13", "Strohlager", wo="Blick auf ein Strohlager (Objektcode 0x64, Z2STRAW) – Godot übergibt das Feld in tmp_x/tmp_y",
                   notiz="Eingesaut (19,10)/(19,15): CH −1 für einen Tag, einmal am Tag (24 Stunden, Zeitgeber blut2_dirtied). (1,17): siehe BZ2-4 "
                         "(eigener Merker `blut2_straw_amulet_taken`; gefunden wird es nur einmal, F36).")
    st = e.start()
    h = e.held("first")
    t = e.text("BLB11")
    e.kette(st, e.minuten(5), h, t)
    sau = e.text("BLB12", args=[h.held])
    frei = e.wenn(C.zeitgeber("blut2_dirtied", laeuft=False))
    sau >> frei
    frei.true >> e.zeitgeber("blut2_dirtied", 1440) >> e.wert_aendern("attribute", "charisma", "-1", ziel="ref", ref=h, dauer=24)
    vorige = None
    for x, y in ((19, 10), (19, 15)):
        w = e.wenn(C.zaehler("tmp_x", "==", x), C.zaehler("tmp_y", "==", y))
        (t if vorige is None else vorige.false) >> w
        w.true >> sau
        vorige = w
    schnaps = e.wenn(C.zaehler("tmp_x", "==", 21), C.zaehler("tmp_y", "==", 10), C.flag("blut2_brandy_bottle_taken", False))
    vorige.false >> schnaps
    t112, m112 = e.janein("BLB112")
    schnaps.true >> t112
    m112.o1 >> e.item(92) >> e.setze("blut2_brandy_bottle_taken")
    amulett = e.wenn(C.zaehler("tmp_x", "==", 1), C.zaehler("tmp_y", "==", 17), C.flag("blut2_straw_amulet_taken", False), C.flag("blut2_field_amulet_taken", False))
    schnaps.false >> amulett
    e.kette(amulett.true >> e.text("BLB59"), e.item(321), e.setze("blut2_straw_amulet_taken"), e.setze("blut2_field_amulet_taken"))

    e = d.ereignis("BZ2-14", "Das Regal (16,21) und der Weg dahinter", wo="Blick auf das Regal (16,21) (Objektcode 0x65, Z2SHELF1)",
                   notiz="Sinnesschärfe +6 (entfällt, wenn `blut2_shelf_16_21_suspicious` schon gesetzt), dann +4 (`blut2_shelf_16_21_hole_found`). Werkzeug: Speer (5), Pike (44) oder Kampfstab (69); "
                         "FF −4 des Fingerfertigsten. Gelungen: Durchgang nach Süden (Feldobjekte (16,21)/(16,22) entfernt, Kacheln 7 bzw. 3).")
    st = e.start()
    h = e.held("first")
    bekannt = e.wenn(C.flag("blut2_shelf_16_21_suspicious"))
    e.kette(st, h, bekannt)
    p6 = e.probe("skill", 51, mod=6, wer="ref", ref=h)
    bekannt.false >> p6
    p6.fail >> e.text("BLB13")
    t14, m14 = e.janein("BLB14")
    bekannt.true >> t14
    p6.success >> e.setze("blut2_shelf_16_21_suspicious") >> t14
    loch = e.wenn(C.flag("blut2_shelf_16_21_hole_found"))
    m14.o1 >> e.text("BLB15") >> loch
    p4 = e.probe("skill", 51, mod=4, wer="ref", ref=h)
    loch.false >> p4
    p4.fail >> e.text("BLB17")
    werkzeug = e.hat_item(5, 44, 69)
    loch.true >> werkzeug
    p4.success >> e.text("BLB16") >> e.setze("blut2_shelf_16_21_hole_found") >> werkzeug
    werkzeug.false >> e.text("BLB20")
    ff = e.held("best", nach=("attribute", "dexterity"))
    werkzeug.true >> ff
    pf = e.probe("attribute", "dexterity", mod=-4, wer="ref", ref=ff)
    ff >> pf
    regal_auf = e.text("BLB18", args=[ff.held, werkzeug.item])
    e.kette(pf.success >> regal_auf, e.ton(0x61), e.karte(16, 21, "remove"), e.karte(16, 22, "remove"),
            e.karte(16, 21, "tile", "0x7"), e.karte(16, 22, "tile", "0x3"), e.minuten(5))
    # A97 (EG-1): Fingerfertigkeit steigern – der Versuch läuft sofort noch einmal, FF +2
    daneben = e.text("BLB19", args=[ff.held, werkzeug.item])
    pf.fail >> daneben
    pf2 = e.probe("attribute", "dexterity", mod=-6, wer="ref", ref=ff)
    daneben >> noch_einmal(e, G.FF_STEIGERN, ff, "das Regal", "blut2_shelf_16_21_dexterity_ap", pf2, e.notiz("aufgegeben"))
    pf2.success >> regal_auf
    pf2.fail >> e.text(eigen=NOCH_EINMAL["wieder_nicht"].format(held=ff.held))
    for (x, y), satz, code in ((((22, 2), 20, "BLB1")), (((24, 1), 21, "BLB1")), (((26, 3), 22, "BLB1")), (((15, 21), 24, "BLB1")), (((10, 17), 25, "BLB1")),
                               (((10, 19), 26, "BLB1")), (((9, 23), 27, "BLB113")), (((9, 24), 28, "BLB114")), (((9, 25), 29, "BLB1"))):
        e = d.ereignis(f"BZ2-14-{x}-{y}", "Regal", wo=f"Blick auf das Regal ({x},{y}) (Objektcode 0x65, Z2SHELF1)", notiz=f"Beutesatz {satz}.")
        st = e.start()
        voll = e.wenn(C.engine("stock_empty", f"spoil_{satz}", wahr=False))
        st >> voll
        t, m = e.janein(code)
        voll.true >> t
        m.o1 >> e.spoil(satz)

    e = d.ereignis("BZ2-15", "Die vergoldete Brazoragh-Statue", wo="Blick auf die Statue (Objektcode 0x6c, Z2STATUE)")
    st = e.start()
    t = e.text("BLB3")
    erst = e.wenn(C.flag("blut2_statue_gold_scraped", False))
    e.kette(st, t, erst)
    g = e.held("best", nach=("negative", "avarice"))
    erst.true >> g
    e.kette(g, e.text("BLB4", args=[g.held, P(g, "er"), P(g, "ihn"), P(g, "seine"), P(g, "er")]), e.minuten(10), e.item(74, 3), e.setze("blut2_statue_gold_scraped"))

    e = d.ereignis("BZ2-16", "Kritzeleien an den Zellenwänden", wo="Blick auf eine Wand Z2WALL1 (Objektcode 0x79)",
                   notiz="Eine zufällige (W21) Inschrift BLB60–BLB80.")
    st = e.start()
    w = e.zaehler("tmp_w21", "1W21", op="set")
    st >> w
    vorige = None
    for i in range(21):
        c = e.wenn(C.zaehler("tmp_w21", "==", i + 1))
        (w if vorige is None else vorige.false) >> c
        c.true >> e.text("BLB81", args=[f"{{text:BLUT2.LTX#{60 + i}}}"])
        vorige = c

    for feld, merker, kampf_merker, spinnen in (((19, 26), "blut2_web_19_26_cut", None, None), ((19, 33), "blut2_web_19_33_cut", "blut2_spiders_19_33_defeated", [(38, 2), (39, 2)]),
                                                ((16, 34), "blut2_web_16_34_cut", "blut2_spiders_16_34_defeated", [(38, 2), (39, 1)]), ((16, 36), "blut2_web_16_36_cut", None, None),
                                                ((14, 37), "blut2_web_14_37_cut", "blut2_spiders_14_37_defeated", [(39, 3)]), ((9, 34), "blut2_web_9_34_cut", "blut2_spiders_9_34_defeated", [(38, 2), (39, 1)]), ((7, 32), "blut2_web_7_32_cut", None, None),
                                                ((3, 32), "blut2_web_3_32_cut", "blut2_spiders_3_32_defeated", [(38, 2), (39, 3)]), ((3, 35), "blut2_web_3_32_cut", "blut2_spiders_3_32_defeated", [(38, 2), (39, 3)]),
                                                ((9, 39), "blut2_web_9_39_cut", "blut2_spiders_9_39_defeated", [(38, 2)]), ((3, 43), "blut2_web_3_43_cut", "blut2_spiders_3_43_defeated", [(38, 2), (39, 3)])):
        netz(d, feld, merker, kampf_merker, spinnen)

    e = d.ereignis("BZ2-18", "Das Skelett im Netz", wo="Blick auf das Netz mit Skelett (Objektcode 0x7a, Z2WEB3), solange `blut2_web_skeleton_plundered` = 0",
                   notiz="Jeder verfügbare Held legt Totenangst +4 ab; widerstehen (Probe misslungen) weniger als die Hälfte der Gruppe (abgerundet) → Abbruch "
                         "(Probe „nach Anzahl“: weniger als party/2 Fehlschläge = „unterliegt“ → Abbruch). Waffen wie BZ2-17. Erfolg: Kampf, `blut2_web_skeleton_plundered` := 1 auch ohne Sieg. Allein: der Held stirbt.")
    st = e.start()
    w = e.wenn(C.flag("blut2_web_skeleton_plundered", False))
    st >> w
    t, m = e.janein("BLB87")
    w.true >> t
    angst = e.probe("negative", "necrophobia", mod=4, wer="all", regel="count", anzahl=("fail", "<", "party/2"))
    m.o1 >> angst
    angst.port("succumb") >> e.text("BLB88")
    allein = e.wenn(C.helden("==", 1))
    beute = e.text("BLB89")
    angst.port("resist") >> netz_aeolitus(e, "Das Netz hält den Leichnam fest umsponnen.", allein, beute)
    h = e.held("first")
    allein.true >> h
    netz_allein(e, h)
    waffen = e.wenn(C.engine("first_two_wield", *SCHNEIDEWAFFEN))
    allein.false >> waffen
    a = e.held("first")
    waffen.false >> a
    b2 = e.held("first", ohne=a)
    e.kette(a, b2, e.text("BLB86", args=[a.held, b2.held]))
    gepluendert = e.setze("blut2_web_skeleton_plundered")
    e.kette(waffen.true >> beute, e.item(340), e.karte(1, 27, "remove"), gepluendert)
    gepluendert >> netz_stillhalten(e, e.kampf171((38, 3), (39, 4)), e.notiz("unbemerkt"))

    e = d.ereignis("BZ2-19", "Das Spinnennest und die Königin", wo="Feldwechsel auf (2,37), solange `blut2_spider_nest_destroyed` = 0",
                   notiz="Giftschutz = Zustand „Schutz vor Spinnengift“, gesetzt durch den Trank Phiole (Item 341). Niemand geschützt: alle "
                         "sterben. Sonst: jeder Held −50 LE, höchstens bis auf 10; Ungeschützte sterben; jeder +50 AP. Nest (1,38) entfernt (Kachel 3).")
    st = e.start()
    w = e.wenn(C.flag("blut2_spider_nest_destroyed", False))
    st >> w
    t = e.text("BLB91")
    # A97 (BR-2, Nutzerentscheidung 22.12.2026): Brenne toter Stoff – das Nest brennt, die Königin kommt halb verbrannt heraus
    m = e.mc("=Ja", "=Nein", G.zauber_option("Das Nest mit Brenne toter Stoff anzünden", G.BRENNE))
    t >> m
    w.true >> t
    b_ein, bk, b_gut, b_schlecht = G.zauber_ausgang(e, G.BRENNE, NEST_AE, t)
    m.o3 >> b_ein
    b_held = "{hero:%s}" % bk.id
    b_schlecht >> e.text(eigen=NEST["misslungen"].format(held=b_held)) >> t
    vergiftet = e.jeder(ohne_zustand="spider_ward")
    # Die Königin (SPIDER.BOB) steht im Fenster der 3D-Ansicht, bis das Ereignis endet
    e.kette(b_gut >> e.gebaeudebild("SPIDER.BOB", 2) >> e.text(eigen=NEST["gelungen"].format(held=b_held)), e.setze("blut2_spider_nest_destroyed"), e.karte(1, 38, "tile", "0x3"),
            e.le(-25, grenze=10), vergiftet)
    e.kette(vergiftet.each >> e.text(eigen=NEST["gift"].format(held=vergiftet.held)), e.zustand("arax_poison", ziel="ref", ref=vergiftet))
    vergiftet.after >> e.text(eigen=NEST["ende"]) >> e.ap(50) >> e.ap(20, ziel="ref", ref=bk)
    h = e.held("first")
    keiner = e.wenn(C.zustand("spider_ward", "any", hat=False))
    e.kette(m.o1 >> e.text("BLB92"), e.setze("blut2_spider_nest_destroyed"), e.karte(1, 38, "tile", "0x3"), h, e.gebaeudebild("SPIDER.BOB", 2), e.text("BLB93", args=[h.held]), keiner)
    keiner.true >> e.text("BLB94") >> e.le("=0")
    alle = e.wenn(C.zustand("spider_ward", "all"))
    keiner.false >> alle
    folgen = e.le(-50, grenze=10)
    tod = e.jeder(ohne_zustand="spider_ward")
    e.kette(folgen, tod)
    tod.each >> e.le("-le", ziel="ref", ref=tod)
    tod.after >> e.ap(50)
    alle.true >> e.text("BLB96", "BLB97") >> folgen
    alle.false >> e.text("BLB95") >> folgen

    e = d.ereignis("BZ2-20", "Die Nische der Königin (1,38)", wo="Feldwechsel auf (1,38), einmalig (`blut2_queen_niche_plundered`)")
    st = e.start()
    w = e.wenn(C.flag("blut2_queen_niche_plundered", False))
    st >> w
    e.kette(w.true >> e.text("BLB98"), e.item(74), e.item(212), e.setze("blut2_queen_niche_plundered"))

    e = d.ereignis("BZ2-21", "Höhlenspinnen-Geruch (17,24)", wo="Feldwechsel auf (17,24)",
                   notiz="Alle Helden Tierkunde +6; die Warnung (BLB83, der beste in Tierkunde) kommt, wenn sie mindestens einem gelingt. Original-Fehler "
                         "(behoben, F37): dort kam sie, wenn sie mindestens einem misslang (vertauscht).")
    st = e.start()
    p = e.probe("skill", 30, mod=6, wer="all", regel="any")
    e.kette(st, e.text("BLB82"), p)
    best = e.held("best", nach=("skill", 30))
    p.success >> best
    best >> e.text("BLB83", args=[best.held])

    e = d.ereignis("BZ2-22", "Der Schacht in der Decke (30,24)", wo="Feldwechsel auf (30,24)")
    st = e.start()
    t = e.text("BLB31")
    m = e.mc("BLB32", "BLB33")
    e.kette(st, t, m)
    p8 = e.probe("skill", 10, mod=8, wer="all", regel="all")
    m.o1 >> p8
    e.kette(p8.success >> e.text("BLB110"), e.reise("BLUT3", 22, 29), e.wert_aendern("attribute", "charisma", "-4", dauer=48))
    p2 = e.probe("skill", 10, mod=2, wer="all", regel="all")
    p8.fail >> p2
    h = e.held("first")
    e.kette(p2.success >> h, e.text("BLB36", args=[h.held]), e.le(-2, ziel="ref", ref=h), e.le("-1W3"))
    p2.fail >> e.text("BLB35") >> e.le("-1W3")
    m.o2 >> e.minuten(5) >> e.text("BLB34")

    e = d.ereignis("BZ2-23-24-23", "Madenhaufen (24,23)", wo="Feldwechsel auf (24,23), bis zum Sieg (`blut2_maggot_fight_won`)")
    st = e.start()
    w = e.wenn(C.flag("blut2_maggot_fight_won", False))
    st >> w
    t, m = e.janein("BLB27")
    w.true >> t
    k = e.kampf171((11, 2))
    m.o1 >> e.text("BLB28", "BLB29") >> k
    k.won >> e.setze("blut2_maggot_fight_won")
    e = d.ereignis("BZ2-23", "Madenhaufen", wo="Feldwechsel auf (26,21) oder (23,29)",
                   notiz="Fund (5 %) der Reihe nach: Dolch (14), Orkschmuck (275), Goldschlüssel (211), Bronzeflasche (42), der Text nennt den Fund (BLB40–43). "
                         "Original-Fehler (behoben, F38): der Text nannte immer „einen Dolch“, und nach dem vierten Fund las das Original nie gesetzte "
                         "Werte (laut Komplettlösung jedes Mal ein Schild); hier gibt es danach nichts mehr (BLB38).")
    st = e.start()
    t, m = e.janein("BLB37")
    st >> t
    z = e.zufall(95)
    m.o1 >> z
    nichts = e.text("BLB38")
    z.b1 >> nichts
    vorige = None
    for n, item in enumerate((14, 275, 211, 42)):
        c = e.wenn(C.zaehler("blut2_maggot_finds", "==", n))
        (z.port("else") if vorige is None else vorige.false) >> c
        e.kette(c.true >> e.text("BLB39", args=[f"{{text:BLUT2.LTX#{40 + n}}}"]), e.item(item), e.zaehler("blut2_maggot_finds", 1))
        vorige = c
    vorige.false >> nichts

    for eid, feld, code, wo_extra in (("BZ2-24-23-7", "(23,7)", "BLB0", ""), ("BZ2-24-15-2", "(15,2)", "BLB21", "")):
        e = d.ereignis(eid, "Raum", wo=f"Feldwechsel auf {feld}{wo_extra}")
        e.start() >> e.text(code)
    e = d.ereignis("BZ2-24-13-1", "Waffen der Arenakämpfer", wo="Feldwechsel auf (13,1)", notiz="Beutesatz 23.")
    st = e.start()
    voll = e.wenn(C.engine("stock_empty", "spoil_23", wahr=False))
    st >> voll
    t, m = e.janein("BLB5")
    voll.true >> t
    m.o1 >> e.spoil(23)
    voll.false >> e.text("BLB111")
    e = d.ereignis("BZ2-24-13-7", "Stimmen hinter der Tür", wo="Feldwechsel auf (13,7), solange `blut2_guard_post_13_5_defeated` = 0")
    st = e.start()
    w = e.wenn(C.flag("blut2_guard_post_13_5_defeated", False))
    st >> w
    w.true >> e.text("BLB10")
    for eid, feld, von, merker, code in (("BZ2-24-15-20", "(15,20)", "(13,20)", "blut2_room_15_20_from_west", "BLB25"), ("BZ2-24-24-26", "(24,26)", "(23,26)", "blut2_room_24_26_from_west", "BLB30"),
                                         ("BZ2-24-11-10", "(11,10)", "(12,10)", "blut2_room_11_10_from_east", "BLB44")):
        richtungsmerker(d, eid, merker, [tuple(int(z) for z in von.strip("()").split(","))], [])
        e = d.ereignis(eid, "Raum", wo=f"Feldwechsel auf {feld} von {von} aus; {eid}-Richtung setzt `{merker}` := 1 auf {von}",
                       notiz="Vermutung: der Raumtext löscht den Merker wieder (wie die Latrine BZ3-16); Setzer und Löschen dieser "
                             "Merker sind nicht belegt.")
        st = e.start()
        w = e.wenn(C.flag(merker))
        st >> w
        if code == "BLB44":
            t, m = e.janein(code)
            w.true >> e.setze(merker, False) >> t
            m.o1 >> e.text("BLB45")
        elif code == "BLB30":
            z = e.zufall(20)
            w.true >> e.setze(merker, False) >> e.text(code) >> z
            z.b1 >> e.kampf171((11, 2))
        else:
            w.true >> e.setze(merker, False) >> e.text(code)
    e = d.ereignis("BZ2-24-13-29", "Latrine", wo="Feldwechsel auf (13,29) von (13,28) aus",
                   notiz="Einmalig (`blut2_latrine_seen`). Original-Fehler (behoben, F39): das Original setzt seinen Merker wieder auf 0 statt 1 – der Text kam jedes Mal.")
    st = e.start()
    w = e.wenn(C.flag("blut2_latrine_seen", False))
    st >> w
    w.true >> e.setze("blut2_latrine_seen") >> e.text("BLB47")

    e = d.ereignis("BZ2-25-Brunnen", "Der Brunnen", wo="Blick auf den Brunnen (1,26) (Objektcode 0x6f)",
                   notiz="Wie BZ1-10; Heilung einmal am Tag (24 Stunden, Zeitgeber blut2_well).")
    t, m = e.janein("BLB52")
    e.start() >> t
    frei = e.wenn(C.zeitgeber("blut2_well", laeuft=False))
    e.kette(m.o1 >> e.minuten(5), e.ton(0x5D), e.engine("refill_water"), e.wirkung("thirst", "=0"), e.text("BLB53"), frei)
    e.kette(frei.true >> e.le("+1"), e.wert_aendern("attribute", "courage", "+1", dauer=0.25), e.zeitgeber("blut2_well", 1440))
    e = d.ereignis("BZ2-25-Kessel", "Der Kessel", wo="Blick auf einen Kessel (Objektcode 0x76)")
    st = e.start()
    leer = e.wenn(C.flag("blut2_kettle_eaten"))
    st >> leer
    leer.true >> e.text("BLB56")
    t, m = e.janein("BLB54")
    leer.false >> t
    e.kette(m.o1 >> e.text("BLB55"), e.wirkung("hunger", "=0"), e.setze("blut2_kettle_eaten"))
    e = d.ereignis("BZ2-25-Tisch", "Der Tisch", wo="Blick auf den Tisch (Objektcode 0x77), solange `blut2_table_plundered` = 0")
    st = e.start()
    w = e.wenn(C.flag("blut2_table_plundered", False))
    st >> w
    t, m = e.janein("BLB57")
    w.true >> t
    e.kette(m.o1 >> e.item(45), e.item(64), e.item(4, 2), e.item(14), e.setze("blut2_table_plundered"))

    for felder, mod, gewicht in (("(16,13), (18,13), (20,13), (3,7), (3,23)", 0, 1), ("(7,27)", -2, 2), ("(11,15), (9,15)", 2, 3), ("(10,15)", 4, 10)):
        schleichfeld23(d, "BZ2-S-" + felder.split(")")[0].strip("(").replace(",", "-"), felder, mod, gewicht, 2)

    wache23(d, "BZ2-W-22-6", "(22,6)", "blut2_guard_post_22_6_defeated", [(2, 1, 0, 0, 5), (27, 2, 0, 0, 5)], [(2, 1, 0, 0, 5), (27, 2, 0, 0, 10), (72, 2, 0, 0, 5)],
            alarm_g=[(2, 2, 0, 0, 30, "a"), (27, 1, 0, 0, 30, "a"), (72, 1, 0, 0, 5)])
    wache23(d, "BZ2-W-13-5", "(13,5)", "blut2_guard_post_13_5_defeated", [(26, 2)], [(2, 6), (27, 3), (94, 2)], alarm_g=[(2, 1), (27, 1), (94, 2)])
    wache23(d, "BZ2-W-13-8", "(13,8), (13,13), (13,15), (13,25)", "blut2_guard_post_13_8_defeated", [(2, 1, 0, 0, 20, "a"), (26, 1, 0, 0, 20, "a"), (1, 2, 0, 0, 5)],
            [(2, 1, 0, 0, 10), (26, 1, 0, 0, 10), (1, 1, 0, 0, 5)], alarm_g=[(2, 2, 0, 0, 50, "a"), (26, 1, 0, 0, 50, "a"), (1, 2, 0, 0, 10)])

    def zangenschluessel(e, ende):
        ende >> e.text("BLB48") >> e.item(302)

    def brillenschluessel(e, ende):
        ende >> e.text("BLB46") >> e.item(222)

    wache23(d, "BZ2-W-16-11", "(16,11)", "blut2_guard_post_16_11_defeated", [(2, 2), (72, 1), (27, 2, 1, 3)], [(72, 1), (26, 3, 0, 4), (2, 2, 1, 6)], sieg=zangenschluessel,
            alarm_g=[(72, 2), (26, 2), (27, 2, 1, 3)])
    for feld, merker in (("(20,11)", "blut2_guard_post_20_11_defeated"), ("(18,15)", "blut2_guard_post_18_15_defeated")):
        wache23(d, "BZ2-W-" + feld.strip("()").replace(",", "-"), feld, merker, [(2, 2), (26, 1), (27, 2, 1, 3)], [(27, 2), (26, 2, 0, 4), (2, 2, 1, 6)],
                notiz="Bei (18,15) fällt das Original nach der Alarm-Variante in die Tag-/Nacht-Prüfung durch (dort ohne Wirkung, da Alarm nie); "
                      "hier wie (20,11) (F51)." if merker == "blut2_guard_post_18_15_defeated" else "",
                alarm_g=[(2, 2), (26, 2), (27, 3, 1, 3)])
    wache23(d, "BZ2-W-10-13", "(10,13)", "blut2_guard_post_10_13_defeated", [(26, 2), (27, 2)], [(26, 2), (27, 2)], sieg=brillenschluessel, alarm_g=[(26, 2), (27, 2), (72, 1)])
    wache23(d, "BZ2-W-5-15", "(5,15), (12,15)", "blut2_guard_post_5_15_defeated", [(26, 1, 0, 0, 5), (27, 2, 0, 0, 5)], [(27, 1, 0, 0, 50)],
            alarm_g=[(26, 2, 0, 0, 50, "a"), (27, 1, 0, 0, 50, "a"), (1, 2, 0, 0, 10)])
    alarm_auswertung(d, 2, "BLUT2", ALARM23, "blut2_alarm", "blut2_alarm_noise_at")

    e = d.ereignis("BZ2-W-3-14", "Patrouille (3,14)", wo="Feldwechsel auf (3,14), (3,16) oder (3,23), solange der Zeitgeber der Patrouille abgelaufen ist",
                   notiz="Sieg setzt nur den Zeitgeber auf 2 Stunden (Knoten „Zeitgeber“ bz2_patrol) – die Patrouille kommt danach wieder.")
    st = e.start()
    frei = e.wenn(C.zeitgeber("bz2_patrol", laeuft=False))
    st >> frei
    zeit = e.wenn(TAG)
    al = e.wenn(C.flag("blut2_alarm"))
    frei.true >> al
    k = e.kampf171((2, 3, 0, 0, 50, "a"), (27, 1, 0, 0, 50, "a"), (27, 2, 0, 0, 10))
    al.true >> k
    al.false >> zeit
    k.won >> e.zeitgeber("bz2_patrol", 120)
    for port, gruppen in ((zeit.true, [(2, 1, 0, 0, 20, "a"), (26, 1, 0, 0, 20, "a"), (27, 2, 0, 0, 5)]), (zeit.false, [(2, 1, 0, 0, 10), (26, 1, 0, 0, 10), (27, 1, 0, 0, 5)])):
        k = e.kampf171(*gruppen)
        port >> k
        k.won >> e.zeitgeber("bz2_patrol", 120)
    wache23(d, "BZ2-W-3-5", "(3,5)", "blut2_guard_post_3_5_defeated", [(26, 2), (72, 1)], [(26, 2), (72, 1)], alarm_g=[(26, 2), (72, 1)])
    wache23(d, "BZ2-W-3-25", "(3,25), (5,27)", "blut2_guard_post_3_25_defeated", [(2, 2), (26, 1)], None, notiz="Nachts kein Kampf.", alarm_g=[(2, 2), (26, 1)])
    for felder, merker in (("(27,20), (27,21), (27,22)", "blut2_beetles_27_20_defeated"), ("(29,23), (30,23), (29,24), (29,25)", "blut2_beetles_29_23_defeated"), ("(23,28), (24,28), (24,29)", "blut2_beetles_23_28_defeated")):
        wache23(d, "BZ2-W-" + felder.split(")")[0].strip("(").replace(",", "-"), felder, merker, [(11, 2)], [(11, 2)])
    e = d.ereignis("BZ2-W-1-36", "Höhlenspinnen (1,36)", wo="Feldwechsel auf (1,36), solange das Nest nicht zerstört ist (`blut2_spider_nest_destroyed` = 0)",
                   notiz="Kein Merker – die Spinnen greifen bei jedem Betreten an.")
    st = e.start()
    w = e.wenn(C.flag("blut2_spider_nest_destroyed", False))
    st >> w
    w.true >> e.kampf171((38, 2), (39, 3))

    tueren(d, "BZ2-T", "Blick auf eine Tür (Objektcode 1)", [
        ((26, 16), 40, 13, 0x70), ((24, 5), 41, 7, 0x70), ((23, 6), 42, 13, 0x71), ((19, 3), 43, 9, 0x71), ((10, 6), 44, 6, 0x70), ((13, 6), 45, 9, 0x70),
        ((16, 6), 46, 6, 0x70), ((16, 12), 47, 3, 0x70), ((20, 12), 48, 3, 0x70), ((18, 14), 49, 3, 0x70), ((14, 13), 50, 1, 0x71), ((12, 10), 51, 1, 0x71),
        ((10, 14), 52, 1, 0x70), ((12, 15), 53, 10, 0x71), ((12, 19), 54, 7, 0x71), ((14, 20), 55, 7, 0x71), ((23, 24), 56, 1, 0x70), ((12, 25), 57, 10, 0x71),
        ((13, 28), 58, 0, 0x70), ((7, 26), 59, 3, 0x70), ((6, 27), 60, 6, 0x71), ((3, 24), 61, 9, 0x72), ((2, 22), 62, 9, 0x73), ((2, 19), 63, 9, 0x73),
        ((2, 16), 64, 9, 0x73), ((2, 13), 65, 9, 0x73), ((2, 10), 66, 9, 0x73), ((2, 7), 67, 9, 0x73), ((3, 6), 68, 6, 0x72), ((4, 7), 69, 9, 0x73),
        ((4, 11), 70, 9, 0x73), ((4, 15), 71, 10, 0x71), ((4, 17), 72, 9, 0x73), ((4, 21), 73, 9, 0x73)],
        notiz="Schlüssel: Tür 40 Gußeisenschlüssel (273), 42 Pfeilschlüssel (rot, 212), 71 Brillenschlüssel (golden, 222), Zellentüren 62–67, 69, 70, 72, 73 "
              "Bogenschlüssel (rot, 219). Tür 44 und 46: Kampfhunde (BZ2-12).")
    return d


# Eisenschlüssel (306) für Truhe 26: im Original nirgends zu bekommen (E3). Ergänzung (Nutzerentscheidung 21.11.2026): unter dem
# Kriegsbanner (BZ3-5) oder beim Orkveteranen (25,7)/(25,10) – wo zuerst, dort; danach nicht mehr (Port-Merker)
EISENSCHLUESSEL = 306
EISEN_MERKER = "blut3_iron_key_found"
# Port-Merker (F54): die +20 AP der Hesinde-Statue (FN1-10) gab es schon
HESINDE_AP_MERKER = "final1_hesinde_ap_given"
EISEN_BANNER = "Unter dem Banner liegt ein schwerer, rostiger Eisenschlüssel."
EISEN_VETERAN = "Am Gürtel des Orkveteranen hängt ein schwerer, rostiger Eisenschlüssel."


def eisenschluessel(e, ende, text):
    """Nach `ende`: der Eisenschlüssel, falls er noch nicht gefunden ist."""
    noch = e.wenn(C.zaehler(EISEN_MERKER, "==", 0))
    ende >> noch
    e.kette(noch.true >> e.text(eigen=text), e.item(EISENSCHLUESSEL), e.zaehler(EISEN_MERKER, 1, op="set"))


def wache3(d, eid, felder, merker, alarm_g, tag, nacht, notiz="", sieg=None):
    """Wachposten Ebene 3: Alarm (`blut3_alarm`) / Tag / Nacht; Gruppen [(monster, anzahl, band, runde, chance[, wurf])], None = kein Kampf."""
    e = d.ereignis(eid, f"Wachposten {felder}", wo=f"Feldwechsel auf {felder} (Prüfung nach jedem Feldwechsel), bis zum Sieg",
                   notiz=("Chancen werden einzeln gewürfelt (gleiche Wurfkennung = ein Wurf), ohne Gruppe kein Kampf. Alarm = `blut3_alarm`. " + notiz).strip())
    st = e.start()
    w = e.wenn(C.flag(merker, False))
    st >> w
    al = e.wenn(C.flag("blut3_alarm"))
    w.true >> al
    zeit = e.wenn(TAG)
    al.false >> zeit
    for port, gruppen in ((al.true, alarm_g), (zeit.true, tag), (zeit.false, nacht)):
        if gruppen:
            k = e.kampf171(*gruppen)
            port >> k
            ende = k.won >> e.setze(merker)
            if sieg:
                sieg(e, ende)
    return e


# A97 (Z-05): Geister rufen in den Blutzinnen – die Seele des Zwerges Brogar
BZ_GEIST_FORT = "Ein kalter Hauch weht durch die Gänge, doch die Seele des Zwerges zeigt sich nicht mehr."
BZ_GEIST_1 = ("Der Fels selbst scheint zu seufzen. Vor Euch formt sich aus Staub und Schatten die Gestalt eines Zwerges, "
              "breit und grau, den Bart in Zöpfe geflochten, ein Hammer am Gürtel. „Brogar bin ich, Sohn des Brodax, Diener "
              "des Ingerimm aus Finsterkoppen. Die Orks fingen mich, als ich ihre Schmieden ausspähte.“")
BZ_GEIST_BITTE = ("„Ihre Schamanen haben meinen Leib in einen Sarkophag gesperrt und mit ihren Zeichen gebunden, tief unten in "
                  "dieser Feste. Nun wandelt er als Mumie, und meine Seele kann nicht zu Ingerimms Esse. Zerschlagt den Leib, "
                  "dann bin ich frei.“ Die Gestalt verblasst, und der Staub rieselt zu Boden.")
BZ_GEIST_TAGEBUCH = ("In den Blutzinnen erschien uns die Seele des Zwerges Brogar, Sohn des Brodax, eines Ingerimm-Dieners aus "
                     "Finsterkoppen. Die Orks haben seinen Leib als Mumie in einen Sarkophag gebannt. Er bat uns, die Mumie zu "
                     "zerschlagen, damit seine Seele frei wird.")
BZ_GEIST_DANK = ("Als der Leib der Mumie zerfällt, steht für einen Atemzug Brogars Gestalt vor Euch, aufrecht und ohne Fesseln. "
                 "„Habt Dank. Ingerimms Esse ruft mich. Sagt meinen Brüdern in Finsterkoppen, dass Brogar heimgekehrt ist.“ Ein "
                 "Funkenregen, wie von einem Amboss – dann ist er fort. (Jeder Held erhält 50 AP.)")
BZ_GEIST_DANK_TAGEBUCH = ("Die Seele des Zwerges Brogar ist frei. Er bat uns, seinen Brüdern im Ingerimm-Tempel von Finsterkoppen "
                          "zu sagen, dass er heimgekehrt ist.")


def erloesung(e):
    """A97 (Z-05): Brogars Dank – 50 AP für jeden Helden, Tagebuch; liefert den Eingang."""
    ein = e.text(eigen=BZ_GEIST_DANK)
    e.kette(ein, e.setze("blut3_dwarf_soul_released"), e.tagebuch(eigen=BZ_GEIST_DANK_TAGEBUCH), e.ap(50))
    return ein


def blut3():
    d = Datei("dungeon_blutzinnen3", "static", kuerzel=DUNGEON, prefix="blut3", doku=DOKU + " §8 Ebene 3")
    for feld, ziel in (((26, 2), (26, 6)), ((22, 14), (29, 16))):
        e = d.ereignis(f"BZ3-1-{feld[0]}-{feld[1]}", "Treppe hinab", wo=f"Blick auf die Treppe {feld} (Objektcode 0x66, Z3STAIR)")
        e.kette(e.start(), e.text("BLC87"), e.reise("BLUT2", ziel[0], ziel[1], blick=1))
    e = d.ereignis("BZ3-1-Ausgang", "Der Ausgang", wo="Blick auf den Ausgang (1,16) (Objektcode 0x6a, Z1EXIT)",
                   notiz="Wie BZ1-2, aber Ortspunkt 0xaa (Kreuzung 170 – die Höhle, durch die man hereinkam), Abschied von NPC 1 Thurazz.")
    st = e.start()
    tag = e.wenn(TAG)
    st >> tag
    raus = e.engine("exit_dungeon", 0xAA)
    thurazz = e.wenn(C.npc("thurazz"))
    raus >> thurazz
    abschied = e.sprung("NPC-Abschied", datei=("gemeinsam.devt", "gemein"), zurueck=True)
    thurazz.true >> e.zaehler("game_npc_farewell_pending", 0x63, op="set") >> abschied
    thurazz.false >> abschied
    tag.true >> e.text("BLC75", args=["{text:BLUT3.LTX#77}"]) >> raus
    tag.false >> e.text("BLC75", args=["{text:BLUT3.LTX#76}"]) >> raus

    for feld, merker in (((12, 21), "blut3_hall_entrance_12_21_entered"), ((4, 21), "blut3_hall_entrance_4_21_entered")):
        e = d.ereignis(f"BZ3-2-{feld[0]}-{feld[1]}", "Eingang der großen Halle", wo=f"Feldwechsel auf {feld}, einmalig",
                       notiz="Alle Helden Schleichen +0, Alarmzähler +10 je Misslingen. Misslingt mindestens eine Probe: +100 Min.; mit 5 % Alarm (`blut3_alarm`) und Kampf. "
                             "BLC51 (mit einem zufälligen Helden) bereitet das Original vor, zeigt ihn aber nie (F40); hier wird er gezeigt, sobald jemand "
                             "auffällt (Nutzerentscheidung 21.11.2026).")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        jeder = e.jeder()
        e.kette(w.true >> e.setze(merker), e.text("BLC50"), e.zaehler("tmp_laut", 0, op="set"), jeder)
        p = e.probe("skill", 13, mod=0, wer="ref", ref=jeder, knapp=True)
        jeder.each >> p
        p.fail >> e.zaehler(ALARM23, 10, max=100) >> e.zaehler("tmp_laut", 1)
        laut = e.wenn(C.zaehler("tmp_laut", ">", 0))
        jeder.after >> laut
        z = e.zufall(5)
        trampel = e.held("random")
        e.kette(laut.true >> trampel, e.text("BLC51", args=[trampel.held]), e.minuten(100), z)
        e.kette(z.b1 >> e.text("BLC53"), e.setze("blut3_alarm"), e.kampf171((27, 5), (27, 3, 0, 2), (72, 3, 0, 4)))
        z.port("else") >> e.text("BLC52")

    e = d.ereignis("BZ3-3", "Die Ablage der übrigen Ausrüstung", wo="Blick auf die Truhe (3,29) (Objektcode 0x67)",
                   notiz="Beutesatz 0x33, dann der Waffensatz 0x36. Original-Fehler (behoben, F41): den Waffensatz öffnet dort nichts – die "
                         "abgenommenen Waffen blieben verloren.")
    e.start() >> e.spoil(0x33) >> e.spoil(0x36)
    truhen(d, "BZ3-4", "Blick auf die Truhe (Objektcode 0x67)", [((21, 17), 19), ((24, 17), 20), ((17, 29), 22), ((13, 19), 23), ((18, 20), 24), ((17, 17), 25),
                                                                   ((15, 10), 26), ((2, 28), 27), ((18, 1), 28), ((29, 3), 29), ((28, 6), 30), ((27, 9), 31), ((9, 1), 32)])
    e = d.ereignis("BZ3-4-24-14", "Kiste mit Plunder", wo="Blick auf die Truhe (24,14) (Objektcode 0x67)", notiz="Truhe 21 (für (21,21)) ist nicht platziert.")
    e.start() >> e.text("BLC44")

    e = d.ereignis("BZ3-5", "Das Kriegsbanner", wo="Blick auf die Truhe (18,3), solange `blut3_war_banner_torn` = 0",
                   notiz="Im Original ohne weitere Wirkung. Ergänzung: darunter der Eisenschlüssel (306, E3), falls er nicht schon beim Orkveteranen lag.")
    st = e.start()
    w = e.wenn(C.flag("blut3_war_banner_torn", False))
    st >> w
    t, m = e.janein("BLC13")
    w.true >> t
    eisenschluessel(e, m.o1 >> e.text("BLC14") >> e.setze("blut3_war_banner_torn"), EISEN_BANNER)

    for (x, y), satz, code in ((((2, 24), 42, "BLC67")), (((3, 23), 43, "BLC68")), (((3, 25), 44, "BLC69")), (((4, 30), 45, "BLC70")), (((5, 30), 46, "BLC71")),
                               (((7, 30), 47, "BLC72")), (((3, 27), 48, "BLC73")), (((4, 27), 49, "BLC74")), (((28, 1), 30, "BLC18")), (((31, 1), 31, "BLC18")),
                               (((31, 4), 32, "BLC19")), (((31, 5), 33, "BLC19")), (((29, 7), 34, "BLC20"))):
        e = d.ereignis(f"BZ3-6-{x}-{y}", "Regal", wo=f"Blick auf das Regal ({x},{y}) (Objektcode 0x65, Z2SHELF1)", notiz=f"Beutesatz {satz}.")
        st = e.start()
        voll = e.wenn(C.engine("stock_empty", f"spoil_{satz}", wahr=False))
        st >> voll
        t, m = e.janein(code)
        voll.true >> t
        m.o1 >> e.spoil(satz)
        voll.false >> e.text("BLC17")
    for n, y in enumerate((13, 14, 15, 16)):
        merker = f"blut3_grain_sacks_30_{y}_slit"
        e = d.ereignis(f"BZ3-6-30-{y}", "Kornsäcke", wo=f"Blick auf das Regal (30,{y})")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        t, m = e.janein("BLC30")
        w.true >> t
        m.o1 >> e.text("BLC31") >> e.setze(merker)
        w.false >> e.text("BLC32")
    e = d.ereignis("BZ3-6-29-24", "Regal mit Fackeln", wo="Blick auf das Regal (29,24)")
    e.start() >> e.text("BLC49")
    e = d.ereignis("BZ3-6-26-14", "Regal mit Plunder", wo="Blick auf das Regal (26,14)")
    e.start() >> e.text("BLC45") >> e.minuten(10)

    e = d.ereignis("BZ3-7", "Strohlager", wo="Blick auf ein Strohlager (Objektcode 0x64) – Godot übergibt das Feld in tmp_x/tmp_y",
                   notiz="(20,19): CH −1 für einen Tag – hier ohne Tageszähler, also bei jedem Blick erneut (übernommen). 25 weitere Felder und nach einem Fund BLC46; "
                         "die übrigen Strohlager BLC28 (Godot: tmp_lager = 1 für die „Haufen Stroh mit Decken“).")
    st = e.start()
    vorige = None

    def feld(x, y):
        nonlocal vorige
        w = e.wenn(C.zaehler("tmp_x", "==", x), C.zaehler("tmp_y", "==", y))
        (st if vorige is None else vorige.false) >> w
        vorige = w
        return w

    nichts = e.text("BLC46")
    # Schlafstelle des Schamanen; dahinter der Text des Schamanenlagers (Objekt 0x84 – im Original nicht erreichbar, F53)
    feld(26, 10).true >> e.text("BLC29") >> e.text("BLC27")
    for (x, y), merker, code, items in (((24, 19), "blut3_straw_24_19_herb_found", "BLC48", (61,)), ((6, 18), "blut3_straw_6_18_sword_found", "BLC66", (1, 92)), ((19, 28), "blut3_straw_19_28_jewellery_found", "BLC58", (74,)),
                                        ((13, 16), "blut3_straw_13_16_jewellery_found", "BLC58", (74,))):
        neu = e.wenn(C.flag(merker, False))
        feld(x, y).true >> neu
        neu.false >> nichts
        e.kette(neu.true >> e.text(code), *[e.item(i) for i in items], e.setze(merker))
    r = e.held("random")
    feld(20, 19).true >> r
    r >> e.text("BLC47", args=[r.held]) >> e.wert_aendern("attribute", "charisma", "-1", ziel="ref", ref=r, dauer=24)
    decken = e.wenn(C.zaehler("tmp_lager", "==", 1))
    vorige.false >> decken
    decken.true >> e.text("BLC28")
    decken.false >> nichts

    e = d.ereignis("BZ3-13-Feuerstelle", "Die Feuerstelle (12,25)", wo="Blick auf die Feuerstelle (12,25) (Modell Z1FIRE1)",
                   notiz="Text der Feuerstelle (Objekt 0x6d) – im Original nicht erreichbar, kein Modell trägt den Code (F53); hier an der zweiten "
                         "Kochstelle, die sonst nichts auslöst (Nutzerentscheidung 21.11.2026).")
    e.start() >> e.text("BLC59")

    e = d.ereignis("BZ3-8", "Das Kupferkästchen", wo="Blick auf den Schrein (27,8) (Objektcode 0x83, Z3SHRINE)",
                   notiz="Die Hand gibt es nie; der erste marschfähige Held verliert W10 LE.")
    st = e.start()
    h = e.held("first")
    da = e.wenn(C.flag("blut3_copper_disc_taken", False))
    e.kette(st, h, da)
    t = e.text("BLC21")
    m = e.mc("BLC22", "BLC23")
    da.true >> t
    t >> m
    hand = e.text("BLC24", args=[h.held, P(h, "er")])
    hand >> e.le("-1W10", ziel="ref", ref=h)
    m.o1 >> hand
    e.kette(m.o2 >> e.text("BLC25"), e.item(120), e.setze("blut3_copper_disc_taken"))
    t89, m89 = e.janein("BLC89")
    da.false >> t89
    m89.o1 >> hand

    # A97 (Z-05, Nutzerentscheidung 15.12.2026): die an die Mumie gebundene Seele
    e = d.ereignis("BZ3-Geist", "Die Seele des Zwerges", wo="Geister rufen irgendwo in den Blutzinnen (Zaubermenü, MagicDSA2) oder am Sarkophag (BZ3-9); einmalig",
                   notiz="Port, A97 modern (Z-05): Die Seele des Zwerges Brogar nennt ihren Namen und bittet um Erlösung (Tagebuch). Wer "
                         "danach die Mumie besiegt (BZ3-9), bekommt ihren Dank: jeder Held 50 AP, Tagebuch; der Ingerimm-Geweihte in "
                         "Finsterkoppen lohnt die Nachricht (FK-Brogar). Ist die Mumie schon besiegt, dankt die Seele gleich.")
    st = e.start()
    w = e.wenn(C.flag("blut3_dwarf_ghost_met", False))
    st >> w
    w.false >> e.text(eigen=BZ_GEIST_FORT)
    schon = e.wenn(C.flag("blut3_mummy_defeated"))
    e.kette(w.true >> e.setze("blut3_dwarf_ghost_met"), e.text(eigen=BZ_GEIST_1), schon)
    e.kette(schon.false >> e.text(eigen=BZ_GEIST_BITTE), e.tagebuch(eigen=BZ_GEIST_TAGEBUCH))
    schon.true >> erloesung(e)

    e = d.ereignis("BZ3-9", "Der Sarkophag und die Zwergenmumie", wo="Blick auf (31,11) (Objektcode 0x85, Z3SARC)",
                   notiz="Öffnen: erster und zweiter marschfähiger Held zusammen KK ≥ 38 (aktueller Wert + Modifikator, Summe zweier Helden). "
                         "Bis zum Sieg greift die Mumie auf den Feldern vor dem Sarkophag an (BZ3-W-Mumie).")
    st = e.start()
    sieg = e.wenn(C.flag("blut3_mummy_defeated"))
    st >> sieg
    sieg.true >> e.text("BLC43")
    t = e.text("BLC33")
    # A97 (Z-05): dritte Antwort Geister rufen, solange der Zwergengeist nicht erschienen ist
    m = e.mc("BLC34", "BLC35", ("=die Seele des Toten mit Geister rufen herbeirufen?",
                                [C.regel(G.MEHR_SCHALTER, False), G.zauber_kann(G.GEISTER_RUFEN), C.flag("blut3_dwarf_ghost_met", False)]))
    sieg.false >> t
    t >> m
    m.o3 >> G.geist_rufen(e, t, "BZ3-Geist")
    m.o1 >> e.minuten(20) >> e.text("BLC36")
    a = e.held("first")
    b2 = e.held("first", ohne=a)
    m.o2 >> a
    a >> b2
    stark = e.wenn(C.wert_summe("strength", [a, b2], ">=", 38))
    b2 >> stark
    schwach = e.text("BLC37")
    b2.none >> schwach
    a.none >> schwach
    k = e.kampf171((95, 1))
    # A97 (EG-1): Körperkraft steigern – der Versuch läuft sofort noch einmal, einer der beiden mit KK +2
    zu_schwer = e.text("BLC37")
    stark.false >> zu_schwer
    stark2 = e.wenn(C.wert_summe("strength", [a, b2], ">=", 36))
    zu_schwer >> noch_einmal(e, G.KK_STEIGERN, a, "den Sarkophag", "blut3_sarcophagus_strength_ap", stark2, e.notiz("aufgegeben"))
    stark2.false >> e.text(eigen=NOCH_EINMAL["wieder_nicht"].format(held=a.held))
    auf = e.notiz("der Deckel gibt nach")
    stark2.true >> auf
    stark.true >> auf
    e.kette(auf >> e.text("BLC38", "BLC39", "BLC40", "BLC41", "BLC42", args=[a.held, b2.held]), e.setze("blut3_sarcophagus_opened"), k)
    sieg_m = e.setze("blut3_mummy_defeated")
    k.won >> sieg_m
    # A97 (Z-05): kannte die Gruppe die Seele, dankt sie nach dem Sieg
    erloest = e.wenn(C.flag("blut3_dwarf_ghost_met"), C.flag("blut3_dwarf_soul_released", False))
    sieg_m >> erloest
    erloest.true >> erloesung(e)

    for feld, merker, mod, was in (((21, 0), "blut3_door_trap_0_disarmed", 3, "Türfalle 0 (Türsystem)"), ((2, 18), "blut3_bolt_trap_2_19_disarmed", 5, "die Bolzenfalle (2,19) (BZ3-11)")):
        e = d.ereignis(f"BZ3-10-{feld[0]}-{feld[1]}", "Bolzenfallen-Mechanismus", wo=f"Blick auf {feld} (Objektcode 0x87, Z3WALL1), solange `{merker}` = 0", notiz=f"Gelungen entschärft {was}. Misslungen: 8–15 LE, Bolzenzähler `blut3_bolt_hits_counter` +2 (nie ausgewertet).")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        t, m = e.janein("BLC79")
        w.true >> t
        wer = e.held("choose")
        m.o1 >> e.text("BLC80") >> wer
        p = e.probe("skill", 48, mod=mod, wer="ref", ref=wer, knapp=True)
        wer >> p
        p.success >> e.text("BLC82", args=[wer.held]) >> e.setze(merker)
        e.kette(p.fail >> e.text("BLC81", args=[wer.held, P(wer, "er")]), e.le("-(1W8+7)", ziel="ref", ref=wer), e.zaehler("blut3_bolt_hits_counter", 2))

    e = d.ereignis("BZ3-11", "Die Bolzenfalle (2,19)", wo="Feldwechsel auf (2,19), jedes Mal, solange `blut3_bolt_trap_2_19_disarmed` = 0 und `blut3_bolt_trap_lever_off` = 0")
    st = e.start()
    w = e.wenn(C.flag("blut3_bolt_trap_2_19_disarmed", False), C.flag("blut3_bolt_trap_lever_off", False))
    st >> w
    r = e.held("random")
    # A97 (Z-01): kennt die Gruppe die Falle (schon getroffen), kann Motoricus sie aus der Entfernung entschärfen
    frage, aus = G.motoricus_falle(e, r, BOLZEN_BEKANNT, BOLZEN_ENTSCHAERFT,
                                   bekannt=(C.zaehler("blut3_bolt_hits_counter", ">", 0),))
    w.true >> frage
    aus >> e.setze("blut3_bolt_trap_2_19_disarmed")
    e.kette(r, e.text("BLC78", args=[r.held]), e.le("-(1W8+7)", ziel="ref", ref=r), e.zaehler("blut3_bolt_hits_counter", 10))
    e = d.ereignis("BZ3-11-Hebel", "Der Hebel", wo="Blick auf eine Wand Z1WALL1 (Objektcode 0x88; (1,12), (9,26), (10,26), (21,28), (21,29), (22,27), (22,30), (23,30))", notiz="`blut3_bolt_trap_lever_off` wird umgeschaltet – trotz der Texte schaltet der Hebel die Falle tatsächlich ab bzw. wieder an.")
    t = e.text("BLC83")
    # A97 (Z-01): dritte Antwort Motoricus – ohne den Scherz BLC84/85
    m = e.mc("=Ja", "=Nein", G.zauber_option(G.HEBEL_OPTION, G.MOTORICUS))
    e.start() >> t >> m
    t85, m85 = e.janein("BLC84", "BLC85")
    m.o1 >> t85
    an = e.wenn(C.flag("blut3_bolt_trap_lever_off"))
    m85.o1 >> e.text("BLC86") >> an
    ein, k, ok = G.zauber_versuch(e, G.MOTORICUS, G.HEBEL_AE, t)
    m.o3 >> ein
    ok.false >> t
    ap_ein, ap_aus = G.einmal_ap(e, "blut3_bolt_lever_motoricus_ap", G.HEBEL_AP, ref=k)
    e.kette(ok.true >> e.text(eigen=G.HEBEL_ERFOLG.format(held="{hero:%s}" % k.id)), ap_ein)
    ap_aus >> an
    an.true >> e.setze("blut3_bolt_trap_lever_off", False)
    an.false >> e.setze("blut3_bolt_trap_lever_off")

    e = d.ereignis("BZ3-12", "Die Geheimwand (25,11)", wo="Blick auf (25,11) oder (21,12) (Objektcode 0x79, Z1SEC)",
                   notiz="Fester Text „Wow!“. Original-Fehler (F42, Schalter A38 `blut3_secret_wall_original`): auch beim Blick auf "
                         "(21,12) öffnet sich (25,11); (21,12) bleibt stehen. Korrektur: es öffnet sich die Wand, die man ansieht.")
    st = e.start()
    wow = e.text(eigen="Wow!")
    st >> wow
    original = e.wenn(C.regel("blut3_secret_wall_original"))
    wow >> original
    e.kette(original.true >> e.karte(25, 11, "remove"), e.karte(25, 11, "tile", "0x9"))
    e.kette(original.false >> e.karte("trigger", None, "remove"), e.karte("trigger", None, "tile", "0x9"))

    e = d.ereignis("BZ3-13", "Die Küche", wo="Blick auf den Kessel (8,16) (Objektcode 0x76)",
                   notiz="Im Original nicht erreichbar (kein Modell trägt den Code, F53): Wasserfass 0x6e (BLC2/BLC3/BLC4, wie BZ1-10, einmal am Tag), "
                         "Esse 0x6c (BLC1), Feuerstelle 0x6d (BLC59), Schamanenlager 0x84 (BLC27). Im Port: Feuerstelle und Schamanenlager an vorhandenen "
                         "Objekten, Esse, Fässer und Gravesh-Schrein als Figuren mit Modellen aus Ebene 1 in der Schmiede (12–16, 1–4; feldobjekte_godot.py).")
    st = e.start()
    t = e.text("BLC60")
    m = e.mc("BLC61", "BLC62")
    st >> t
    t >> m
    m.o1 >> e.minuten(7) >> e.text("BLC63")
    satt = e.wenn(C.flag("blut3_goulash_eaten"))
    m.o2 >> satt
    satt.true >> e.text("BLC65")
    e.kette(satt.false >> e.minuten(5), e.setze("blut3_goulash_eaten"), e.wirkung("hunger", "=0"), e.text("BLC64"), e.le(-1))

    e = d.ereignis("BZ3-13-Esse", "Die Esse (12,1)", wo="Blick auf die Esse (12,1) (Figur Z1HEARTH)",
                   notiz="Text der Esse (Objekt 0x6c) – im Original nicht erreichbar (F53).")
    e.start() >> e.text("BLC1")

    e = d.ereignis("BZ3-13-Fass", "Die Wasserfässer", wo="Blick auf ein Wasserfass: (15,1) Abschreckfass, (12,4) Trinkwasser (Figuren Z1CASK1/2)", notiz="Wasserfass (Objekt 0x6e) – im Original nicht erreichbar (F53). (15,1): BLC2; sonst BLC3 Ja/Nein → wie BZ1-10, Heilung "
                                  "einmal am Tag (hier Zeitgeber bz3_barrel).")
    st = e.start()
    abschrecken = e.wenn(C.feld("15,1"))
    st >> abschrecken
    abschrecken.true >> e.text("BLC2")
    t, m = e.janein("BLC3")
    abschrecken.false >> t
    frei = e.wenn(C.zeitgeber("bz3_barrel", laeuft=False))
    e.kette(m.o1 >> e.minuten(5), e.ton(0x5D), e.engine("refill_water"), e.wirkung("thirst", "=0"), e.text("BLC4"), frei)
    e.kette(frei.true >> e.le("+1"), e.wert_aendern("attribute", "courage", "+1", dauer=0.25), e.zeitgeber("bz3_barrel", 1440))

    richtungsmerker(d, "BZ3-14", "blut3_pit_14_21_from_west", [(13, 21)], [(15, 21)])
    e = d.ereignis("BZ3-14", "Die Fallgrube (14,21)", wo="Feldwechsel auf (14,21) von Westen; (13,21) setzt `blut3_pit_14_21_from_west` := 1, (15,21) := 0 (BZ3-14-Richtung)",
                   notiz="Nur nach dem Alarm (`blut3_alarm`): dann bei jedem Betreten scharf (`blut3_pit_14_21_armed` := 1). Zustand 0 (BLC54) und 2 (BLC57) treten nicht auf.")
    st = e.start()
    w = e.wenn(C.flag("blut3_pit_14_21_from_west"), C.flag("blut3_alarm"))
    st >> w
    h = e.held("first")
    p = e.probe("skill", 51, mod=4, wer="ref", ref=h, knapp=True)
    e.kette(w.true >> e.setze("blut3_pit_14_21_armed"), h, p)
    p.success >> e.text("BLC55", args=[h.held, P(h, "er")])
    gestuerzt = e.text("BLC56")
    p.fail >> G.grubensturz(e, h, "1W10+2", gestuerzt)
    e.kette(gestuerzt, e.le("-(1W10+2)"), e.minuten(10))

    e = d.ereignis("BZ3-15", "Der Gravesh-Schrein", wo="Blick auf den Schrein (16,2) in der Schmiede (Figur Z1STATUE)", notiz="Götter/Kulte +4 des ersten marschfähigen Helden. ② setzt die Götterstimmung des Ingerimm auf −1 000 000 (Gravesh = Ingerimm). "
                                  "Im Original nicht erreichbar (Objektcode 0x82, kein Modell trägt ihn, F53); hier als Figur in der Schmiede.")
    st = e.start()
    h = e.held("first")
    p = e.probe("skill", 36, mod=4, wer="ref", ref=h)
    e.kette(st, h, p)
    m = e.mc("BLC6", "BLC7")
    p.fail >> e.text("BLC5") >> m
    p.success >> e.text("BLC5", "BLC10") >> m
    e.kette(m.o1 >> e.text("BLC8"), e.item(298), e.gott(11, -50))
    m.o2 >> e.text("BLC9") >> e.gott(11, "=-1000000")

    e = d.ereignis("BZ3-16-13-6", "Die Schmiede", wo="Feldwechsel auf (13,6), einmalig (`blut3_smithy_entered`)")
    st = e.start()
    w = e.wenn(C.flag("blut3_smithy_entered", False))
    st >> w
    w.true >> e.text("BLC0") >> e.setze("blut3_smithy_entered")
    richtungsmerker(d, "BZ3-16-10-2", "blut3_material_room_seen", [], [(11, 2)])
    e = d.ereignis("BZ3-16-10-2", "Materialraum", wo="Feldwechsel auf (10,2), solange `blut3_material_room_seen` = 0; (11,2) setzt ihn auf 0 (BZ3-16-10-2-Richtung)")
    st = e.start()
    w = e.wenn(C.flag("blut3_material_room_seen", False))
    st >> w
    t, m = e.janein("BLC11")
    w.true >> e.setze("blut3_material_room_seen") >> t
    m.o1 >> e.minuten(25) >> e.text("BLC12")
    e = d.ereignis("BZ3-16-21-3", "Etwas stimmt nicht", wo="Feldwechsel auf (21,3)")
    e.start() >> e.text("BLC15")
    e = d.ereignis("BZ3-16-22-2", "Das Handbeil des Ogers", wo="Feldwechsel auf (22,2), bis genommen (`blut3_battleaxe_taken`)",
                   notiz="Der Text spricht vom Handbeil eines Ogers, es gibt aber eine Streitaxt (Item 11) – übernommen.")
    st = e.start()
    w = e.wenn(C.flag("blut3_battleaxe_taken", False))
    st >> w
    t, m = e.janein("BLC16")
    w.true >> t
    m.o1 >> e.item(11) >> e.setze("blut3_battleaxe_taken")
    richtungsmerker(d, "BZ3-16-25-7", "blut3_torch_room_seen", [], [(24, 6)])
    e = d.ereignis("BZ3-16-25-7", "Der Fackelraum", wo="Feldwechsel auf (25,7), solange `blut3_torch_room_seen` = 0; (24,6) setzt ihn auf 0 (BZ3-16-25-7-Richtung)")
    st = e.start()
    w = e.wenn(C.flag("blut3_torch_room_seen", False))
    st >> w
    w.true >> e.setze("blut3_torch_room_seen") >> e.text("BLC26")
    richtungsmerker(d, "BZ3-16-Latrine", "blut3_latrine_from_north", [(24, 27), (8, 24)], [])
    e = d.ereignis("BZ3-16-Latrine", "Latrine", wo="Feldwechsel auf (24,28) oder (9,24) von (24,27) bzw. (8,24) aus; BZ3-16-Latrine-Richtung setzt `blut3_latrine_from_north` := 1, der Text löscht ihn")
    st = e.start()
    w = e.wenn(C.flag("blut3_latrine_from_north"))
    st >> w
    w.true >> e.setze("blut3_latrine_from_north", False) >> e.text("BLC88")

    for felder, mod, gewicht in (("(28,17), (21,24), (16,27)", 0, 2), ("(7,10), (9,10), (7,24)", -2, 2), ("(19,8), (2,17)", 0, 4), ("(24,3)", 2, 2), ("(2,15)", 2, 6),
                                 ("(15,14)", 3, 1), ("(15,15), (15,16), (15,19)", 0, 1), ("(25,5)", 3, 3), ("(16,25)", 1, 2),
                                 ("(10,21), (6,21), (10,13), (6,13)", 6, 4), ("(6,22), (7,22), (9,22), (10,22), (6,12), (7,12), (9,12), (10,12)", 3, 5),
                                 ("(8,22), (8,12)", 0, 2)):
        schleichfeld23(d, "BZ3-S-" + felder.split(")")[0].strip("(").replace(",", "-"), felder, mod, gewicht, 3)

    ogerposten = ([(2, 2, 0, 0, 50, "a"), (27, 1, 0, 0, 50, "a"), (92, 2, 0, 0, 10)], [(2, 2, 0, 0, 20, "a"), (27, 1, 0, 0, 20, "a"), (92, 1, 0, 0, 5)],
                  [(2, 1, 0, 0, 10), (27, 1, 0, 0, 10), (92, 1, 0, 0, 5)])
    for feld, merker in (("(30,25)", "blut3_guard_post_30_25_defeated"), ("(30,21)", "blut3_guard_post_30_21_defeated")):
        wache3(d, "BZ3-W-" + feld.strip("()").replace(",", "-"), feld, merker, *ogerposten)
    wache3(d, "BZ3-W-26-17", "(26,17)", "blut3_guard_post_26_17_defeated", [(2, 3), (27, 5), (92, 1)], [(2, 2), (27, 2), (92, 1)], [(2, 1), (27, 1), (92, 1)])
    wache3(d, "BZ3-W-21-22", "(21,22), (22,21)", "blut3_guard_post_21_22_defeated", [(72, 4)], [(72, 2), (72, 1, 0, 5)], [(72, 2), (72, 2, 0, 5)])
    wache3(d, "BZ3-W-18-27", "(18,27)", "blut3_guard_post_18_27_defeated", [(2, 2), (27, 4), (92, 2, 0, 4)], [(2, 2), (27, 2), (92, 4, 0, 4)], [(2, 1), (27, 1), (92, 3, 0, 4)])
    wache3(d, "BZ3-W-14-25", "(14,25)", "blut3_guard_post_14_25_defeated", [(1, 4), (2, 3)], [(1, 3), (92, 1, 0, 5)], [(1, 2), (2, 1), (92, 4, 0, 5)])
    for feld, merker in (("(17,19)", "blut3_guard_post_17_19_defeated"), ("(17,16)", "blut3_guard_post_17_16_defeated"), ("(13,15)", "blut3_guard_post_13_15_defeated")):
        wache3(d, "BZ3-W-" + feld.strip("()").replace(",", "-"), feld, merker, [(27, 3), (2, 1)], [(27, 2), (27, 1, 0, 5)], [(27, 1), (2, 1), (27, 2, 0, 5)])
    wache3(d, "BZ3-W-15-12", "(15,12)", "blut3_guard_post_15_12_defeated", [(27, 2), (2, 2)], [(27, 2), (2, 1), (27, 1, 0, 5)], [(27, 1), (2, 2), (27, 2, 0, 5)])
    e = d.ereignis("BZ3-W-Halle", "Die große Halle", wo="Feldwechsel auf (7,13), (9,13), (6,14), (7,14), (9,14), (10,14), (6,17), (6,20), (7,20), (7,21), (9,20), (10,20) "
                   "oder (9,21), bis zum Sieg (`blut3_great_hall_defeated`)", notiz="Immer Alarm (`blut3_alarm` := 1).")
    st = e.start()
    w = e.wenn(C.flag("blut3_great_hall_defeated", False))
    st >> w
    k = e.kampf171((27, 7), (72, 7), (91, 5))
    w.true >> e.setze("blut3_alarm") >> k
    k.won >> e.setze("blut3_great_hall_defeated")
    wache3(d, "BZ3-W-5-17", "(5,17), (5,21)", "blut3_guard_post_5_17_defeated", [(2, 2, 0, 0, 50, "a"), (27, 2, 0, 0, 50, "a"), (92, 2, 0, 0, 10)],
           [(2, 2, 0, 0, 20, "a"), (27, 1, 0, 0, 20, "a"), (92, 1, 0, 0, 5)], [(2, 1, 0, 0, 10), (27, 1, 0, 0, 10), (92, 1, 0, 0, 5)])
    wache3(d, "BZ3-W-2-13", "(2,13), (4,13), (2,12)", "blut3_guard_post_2_13_defeated", [(2, 2), (27, 2), (27, 5, 0, 10)], [(2, 2), (27, 2), (27, 5, 0, 10)], [(2, 2), (27, 2), (27, 5, 0, 10)])
    wache3(d, "BZ3-W-3-9", "(3,9), (4,9), (8,4), (8,5)", "blut3_guard_post_3_9_defeated", [(2, 2), (27, 1), (92, 1)], [(2, 2), (27, 2), (92, 1)], [(2, 1), (27, 1)])
    wache3(d, "BZ3-W-14-6", "(14,6)", "blut3_guard_post_14_6_defeated", [(2, 2, 0, 0, 50, "a"), (27, 1, 0, 0, 50, "a"), (72, 1, 0, 0, 10)],
           [(2, 1, 0, 0, 20, "a"), (27, 1, 0, 0, 20, "a"), (72, 1, 0, 0, 5)], [(2, 1, 0, 0, 10), (27, 2, 0, 0, 10), (72, 2, 0, 0, 5)])
    wache3(d, "BZ3-W-10-6", "(10,6), (10,10)", "blut3_guard_post_10_6_defeated", [(2, 2, 0, 0, 50, "a"), (27, 1, 0, 0, 50, "a"), (72, 1, 0, 0, 10)],
           [(2, 1, 0, 0, 20, "a"), (27, 1, 0, 0, 20, "a"), (72, 1, 0, 0, 5)], [(2, 1, 0, 0, 10), (27, 2, 0, 0, 10), (72, 2, 0, 0, 5)])
    wache3(d, "BZ3-W-13-4", "(13,4)", "blut3_guard_post_13_4_defeated", [(27, 2), (72, 1)], [(27, 2), (72, 1)], None, notiz="Nachts kein Kampf.")
    wache3(d, "BZ3-W-22-3", "(22,3)", "blut3_guard_post_22_3_defeated", [(1, 1), (92, 2)], [(1, 1), (92, 1)], [(1, 2)])
    wache3(d, "BZ3-W-25-7", "(25,7), (25,10)", "blut3_guard_post_25_7_defeated", [(91, 1), (1, 2)], [(91, 1), (1, 2)], [(91, 1), (1, 2)],
           notiz="Ergänzung: der Orkveteran trägt den Eisenschlüssel (306, E3), falls er nicht schon unter dem Kriegsbanner lag.",
           sieg=lambda e, ende: eisenschluessel(e, ende, EISEN_VETERAN))
    e = d.ereignis("BZ3-W-Mumie", "Die Mumie vor dem Sarkophag", wo="Feldwechsel auf eines der 11 Felder vor dem Sarkophag (28–31, 9–15), nach dem Öffnen (`blut3_sarcophagus_opened`), "
                   "solange die Mumie lebt (`blut3_mummy_defeated` = 0)")
    st = e.start()
    w = e.wenn(C.flag("blut3_sarcophagus_opened"), C.flag("blut3_mummy_defeated", False))
    st >> w
    k = e.kampf171((95, 1))
    w.true >> k
    sieg_m = e.setze("blut3_mummy_defeated")
    k.won >> sieg_m
    # A97 (Z-05): kannte die Gruppe die Seele, dankt sie nach dem Sieg
    erloest = e.wenn(C.flag("blut3_dwarf_ghost_met"), C.flag("blut3_dwarf_soul_released", False))
    sieg_m >> erloest
    erloest.true >> erloesung(e)

    tueren(d, "BZ3-T", "Blick auf eine Tür (Objektcode 1)", [
        ((30, 22), 74, 15, 0x70), ((30, 18), 75, 6, 0x71), ((28, 12), 76, 6, 0x70), ((27, 15), 77, 3, 0x71), ((27, 17), 78, 3, 0x71), ((22, 20), 79, 0, 0x70),
        ((21, 23), 80, 3, 0x70), ((24, 27), 81, 0, 0x70), ((17, 22), 82, 15, 0x71), ((17, 27), 83, 4, 0x71), ((15, 25), 84, 3, 0x71), ((16, 19), 85, 4, 0x71),
        ((16, 16), 86, 4, 0x71), ((15, 13), 87, 4, 0x70), ((14, 15), 88, 4, 0x71), ((12, 20), 89, 4, 0x70), ((11, 21), 90, 15, 0x71), ((7, 23), 91, 15, 0x70),
        ((5, 24), 92, 6, 0x71), ((8, 24), 93, 0, 0x71), ((7, 26), 94, 11, 0x70), ((5, 21), 95, 0, 0x71), ((5, 13), 96, 0, 0x71), ((3, 11), 97, 0, 0x70),
        ((8, 11), 98, 15, 0x70), ((10, 5), 99, 0, 0x70), ((13, 5), 100, 3, 0x70), ((11, 2), 101, 0, 0x71), ((19, 9), 102, 7, 0x70), ((25, 6), 103, 10, 0x70),
        ((20, 3), 104, 11, 0x71), ((23, 3), 105, 4, 0x71), ((26, 5), 106, 9, 0x71), ((17, 7), 107, 0, 0x71)],
        notiz="Tür 104 braucht den Kupferschlüssel (281). Ohne Türmodell mit Code 1 (im Original nicht zu öffnen): (30,22), (17,22), (11,21), (7,23), (5,21), (5,13); "
              "auf (8,11) steht Z3DOOR ohne Objektcode.")
    return d


# ====================================================================== Tempel des Namenlosen
FN_BANN = ("Kaum ist die Formel gesprochen, flimmert die Luft. An zwei Stellen verblasst das Mauerwerk zu einem durchscheinenden "
           "Schleier – Illusionen, nichts weiter. Lange wird der Zauber sie nicht bannen.")


# A97 (Nutzerentscheidung 18.12.2026): Illusionswände mit Magiekunde erkennen und mit Illusionen zerstören auflösen;
# {held} = wer es merkt bzw. zaubert, {richtung} = Himmelsrichtung vom Standfeld aus
ILLUSIONSWAND_AP = 10
ILLUSIONSWAND = {
    "bemerkt": "{held} stutzt und kneift die Augen zusammen. Mit der Wand im {richtung} stimmt etwas nicht: Die Fugen "
               "flimmern kaum merklich, als läge ein feiner Schleier über dem Stein, und ein leises Kribbeln liegt in der Luft. "
               "„Das ist keine Wand“, murmelt {held}, „das ist ein Trugbild!“",
    "wieder": "Wieder flimmert die Wand vor Euch kaum merklich. Ihr wisst längst: Das ist kein Stein, sondern ein Trugbild.",
    "antwort": "die Illusion mit Illusionen zerstören auflösen?",
    "aufgeloest": "{held} spricht die Formel und zeichnet die Zeichen in die Luft. Das Mauerwerk flackert, wird durchscheinend "
                  "und zerfließt wie Nebel in der Morgensonne. Wo eben noch eine Wand stand, liegt nun ein offener Durchgang.",
    "misslungen": "{held} spricht die Formel, doch das Trugbild flackert nur kurz und steht dann so fest wie zuvor.",
}


def final1():
    d = Datei("dungeon_namenloser1", "static", kuerzel=DUNGEON, prefix="final1", doku=DOKU + " §9 Ebene 1")

    e = d.ereignis("FN1-1", "Der Hinterhalt am Eingang", wo="Gleich nach dem Betreten (`tjolmar_vault_entered` = 1, gesetzt von TJ1; im Bildaufbau)")
    st = e.start()
    w = e.wenn(C.zaehler("tjolmar_vault_entered", "==", 1))
    st >> w
    k = e.kampf171((64, 2), (119, 3, 2))
    w.true >> e.zaehler("tjolmar_vault_entered", 2, op="set") >> k
    k.won >> e.text("FN85") >> e.item(346)

    e = d.ereignis("FN1-2", "Die Haustür (28,0)", wo="Öffnen der Tür (28,0)",
                   notiz="Ja vor dem Endkampf: zurück ins Haus (Ortstyp 6 Wohnhaus in Tjolmar, Feld (5,12), Blick Nord; das Original räumt vorher Grafik- und Ansichtswerte auf – im Port nichts nötig). Ja nach dem Endkampf (`final1_final_fight_won`): "
                         "danach startet das Spiel das Outro (INTRO_OUTRO.md). Nein: ein Feld zurück (y := 1).")
    t, m = e.janein("FN116")
    e.start() >> t
    # Port (G19.4, Nutzerwunsch 02.12.2026): nach dem Outro lässt sich weiterspielen; ist das Spiel schon gewonnen
    # (`game_completed`), führt „Ja“ ohne zweites Outro zurück ins Haus
    gewonnen = e.wenn(C.flag("game_completed"))
    m.o1 >> gewonnen
    gewonnen.true >> e.reise("TJOLMAR", 5, 12, blick=0)
    sieg = e.wenn(C.flag("final1_final_fight_won"))
    gewonnen.false >> sieg
    sieg.true >> outro(e)
    sieg.false >> e.reise("TJOLMAR", 5, 12, blick=0)
    m.o2 >> e.reise("FINAL1", 28, 1)

    for feld in ((30, 10), (23, 17)):
        treppe(d, f"FN1-3-{feld[0]}-{feld[1]}", f"Blick auf die Treppe {feld} (Objektcode 0x64, F1STAIRS)", "FINAL2", 29, 11, 1)
    e = d.ereignis("FN1-3-30-20", "Die Fallen-Treppe (30,20)", wo="Blick auf die Treppe (30,20) (Objektcode 0x64)",
                   notiz="Jeder Held wird zu einer eigenen Gruppe; jede landet auf einem zufälligen Feld der Liste (6,1), (18,3), (13,2), (29,7), (6,7), (9,8), "
                         "(13,8), (6,17), (7,19), (17,17) – Engine scatter_groups.")
    e.start() >> e.engine("scatter_groups", "6,1", "18,3", "13,2", "29,7", "6,7", "9,8", "13,8", "6,17", "7,19", "17,17")

    e = d.ereignis("FN1-4", "Der Troll auf der Truhe (1,6)", wo="Feldwechsel auf (1,6), bis zum Sieg (`final1_troll_defeated`)")
    st = e.start()
    w = e.wenn(C.flag("final1_troll_defeated", False))
    st >> w
    n = e.held("best", nach=("negative", "curiosity"))
    k = e.kampf(170, param=1)
    e.kette(w.true >> n, e.text("FN103", args=[P(n, "gen"), P(n, "seine"), P(n, "er")]), k)
    k.won >> e.setze("final1_troll_defeated")

    e = d.ereignis("FN1-5", "Das Totenkopf-Ornament", wo="Blick auf (15,1) oder (15,3) (Objektcode 0x66)",
                   notiz="Stufe `final1_skull_ornament_stage`. Haken gezogen: `final1_hooks_state` := 1, der gewählte Held hält die Haken (Engine hook_holder). Bei Nein oder nach Stufe 2 → Stufe 3. "
                         "+10 Min.")
    st = e.start()
    r = e.held("random")
    e.kette(st, e.minuten(10), r)
    s0 = e.wenn(C.zaehler("final1_skull_ornament_stage", "==", 0))
    r >> s0
    p0 = e.probe("skill", 51, mod=8, wer="ref", ref=r)
    s0.true >> p0
    p0.fail >> e.text("FN75", args=[r.held])
    p0.success >> e.text("FN76", args=[r.held]) >> e.zaehler("final1_skull_ornament_stage", 1, op="set")
    stufe3 = e.zaehler("final1_skull_ornament_stage", 3, op="set")

    def haken(code, args_fn, frage_codes):
        """Frage → Heldenwahl → Haken ziehen."""
        t, m = e.janein(*frage_codes)
        wer = e.held("choose")
        m.o1 >> e.text("FN83") >> wer
        e.kette(wer, e.text(code, args=args_fn(wer)), e.setze("final1_hooks_state"), e.engine("hook_holder", wer.id), stufe3)
        m.o2 >> stufe3
        return t

    s1 = e.wenn(C.zaehler("final1_skull_ornament_stage", "==", 1))
    s0.false >> s1
    p1 = e.probe("skill", 51, mod=12, wer="ref", ref=r)
    s1.true >> p1
    p1.fail >> e.text("FN77", args=[r.held])
    p1.success >> e.text("FN78", args=[r.held, P(r, "ihn"), P(r, "er"), P(r, "er")]) >> e.zaehler("final1_skull_ornament_stage", 2, op="set") >> haken(
        "FN80", lambda w: [P(w, "er"), w.held], ("FN79",))
    s2 = e.wenn(C.zaehler("final1_skull_ornament_stage", "==", 2))
    s1.false >> s2
    s2.true >> haken("FN82", lambda w: [w.held, P(w, "er")], ("FN81",))
    s2.false >> haken("FN80", lambda w: [P(w, "er"), w.held], ("FN79",))

    e = d.ereignis("FN1-5-Weiter", "Die Haken schnappen zurück", wo="Die Gruppe des Hakenhalters betritt (16,2), (17,1), (17,2) oder (17,3)",
                   notiz="{hook_holder} = Held, der die Haken hält.")
    st = e.start()
    w = e.wenn(C.zaehler("final1_hooks_state", "==", 1), C.engine("hook_holder_in_moving_group"))
    st >> w
    e.kette(w.true >> e.text("FN84", args=["{hook_holder}", "{hook_holder:seine}"]), e.zaehler("final1_hooks_state", 0, op="set"), e.engine("hook_holder", "none"))

    e = d.ereignis("FN1-6-Fallen", "Das Gitter fällt", wo="Feldwechsel auf (18,1)/(19,2) (einmal) bzw. (20,2)/(21,1) (sooft das Gitter danach hochgeschoben wurde)", notiz="Gitter (19,1) unten (Feldobjekt 22, Kachel 0x3e), Geräusch 0xa5, `final1_hooks_state` := 2. Wer dann noch die Haken hält: W4 LE.")
    st = e.start()
    vorn = e.wenn(C.feld("18,1", "19,2"))
    st >> vorn
    erst = e.wenn(C.flag("final1_grate_fallen_once", False))
    vorn.true >> erst
    wieder = e.wenn(C.flag("final1_grate_fallen_once"), C.zaehler("final1_hooks_state", "==", 0))
    vorn.false >> wieder
    halter = e.wenn(C.engine("hook_holder_on", 15, 2))
    gitter = e.karte(19, 1, "tile", "0x3e")
    e.kette(gitter, e.ton(0xA5), e.zaehler("final1_hooks_state", 2, op="set"), halter)
    erst.true >> e.text("FN65") >> e.setze("final1_grate_fallen_once") >> gitter
    wieder.true >> e.text("FN66") >> gitter
    e.kette(halter.true >> e.text("FN123", args=["{hook_holder}", "{hook_holder:er}", "{hook_holder:ihn}"]), e.engine("hook_holder_damage", "1W4"),
            e.engine("hook_holder", "none"))

    e = d.ereignis("FN1-6", "Das Gitter (19,1)", wo="Blick auf das Gitter (19,1) (Objektcode 0x65)",
                   notiz="Hochschieben gelingt nur, wenn der Hakenhalter in einer anderen Gruppe auf (15,2) steht (die Gruppe muss sich teilen), oder wenn es keine zweite Gruppe gibt: Gitter oben "
                         "(Feldobjekt 13, Kachel 0x41), `final1_hooks_state` := 0. Jede Wahl: +10 Min.")
    st = e.start()
    t = e.text("FN67")
    m = e.mc("FN68", "FN69", "FN70")
    e.kette(st, t, m)
    geht = e.wenn(C.zaehler("final1_hooks_state", "==", 1), C.engine("hook_holder_on", 15, 2), C.engine("hook_holder_other_group"))
    m.o1 >> e.minuten(10) >> geht
    # Sind alle Helden eingesperrt, könnte niemand mehr die Haken ziehen: dann geht es auch so (im Original eine Sackgasse)
    allein = e.wenn(C.zaehler("final1_hooks_state", "==", 2), C.engine("several_groups", wahr=False))
    hoch = e.text("FN74")
    e.kette(geht.true >> hoch, e.karte(19, 1, "tile", "0x41"), e.zaehler("final1_hooks_state", 0, op="set"))
    geht.false >> allein
    allein.true >> hoch
    allein.false >> e.text("FN73")
    m.o2 >> e.minuten(10) >> e.text("FN71")
    m.o3 >> e.minuten(10) >> e.text("FN72")

    e = d.ereignis("FN1-7", "Der Dornenbaum", wo="Blick auf (17,2) (Objektcode 0x67, F1BUSH)",
                   notiz="`final1_thorn_tree_state`: 0 unberührt, 1 untersucht, 2 Schlüssel genommen. Gift 2 = Araxgift (DSA-Giftliste, Index 2).")
    st = e.start()
    z = e.wenn(C.zaehler("final1_thorn_tree_state", "==", 0))
    st >> z
    t, m = e.janein("FN86", "FN87")
    z.true >> t
    h = e.held("first")
    schl_t, schl_m = e.janein("FN89")
    e.kette(m.o1 >> h, e.text("FN88", args=[h.held, P(h, "seinem"), P(h, "er")]), e.zustand("arax_poison", ziel="ref", ref=h), e.le(-4, ziel="ref", ref=h),
            e.minuten(5), e.zaehler("final1_thorn_tree_state", 1, op="set"), schl_t)
    eins = e.wenn(C.zaehler("final1_thorn_tree_state", "==", 1))
    z.false >> eins
    eins.true >> schl_t
    wer = e.held("choose")
    schl_m.o1 >> e.text("FN90") >> wer
    p = e.probe("skill", 11, mod=10, wer="ref", ref=wer)
    wer >> p
    schluessel = e.item(347)
    e.kette(schluessel, e.zaehler("final1_thorn_tree_state", 2, op="set"), e.minuten(10))
    p.success >> e.text("FN92", args=[wer.held]) >> schluessel
    e.kette(p.fail >> e.text("FN91", args=[wer.held, P(wer, "ihm")]), e.zustand("arax_poison", ziel="ref", ref=wer), e.le(-3, ziel="ref", ref=wer), schluessel)

    # Die Wand (27,2) ist keine Tür: offen trägt sie den Boden ihres Nachbarfelds (26,2) (F1FLOOR6), geschlossen wieder die
    # Kachel der Kartenszene
    AST_WAND_OFFEN = "0x3A"
    e = d.ereignis("FN1-8-Wand", "Die Ast-Wände", wo="Blick auf eine Wand F1WALL6 (Objektcode 0x69) in (26–31, 0–4) – Godot übergibt das Feld in tmp_x/tmp_y", notiz="Richtige Reihenfolge (30,0) → (29,3) → (31,2) öffnet die Wand (27,2) (Stufe 3); falsche Wand: Stufe 0. +10 Min.")
    st = e.start()
    zeit = e.minuten(10)
    st >> zeit
    vorige = None
    for (x, y), stufen, code, neu in (((30, 0), (0, 4), "FN93", 1), ((29, 3), (1,), "FN93", 2), ((31, 2), (2,), "FN95", 3)):
        w = e.wenn(C.zaehler("tmp_x", "==", x), C.zaehler("tmp_y", "==", y), *([C.zaehler("final1_branch_walls_stage", "==", stufen[0])] if len(stufen) == 1 else []))
        (zeit if vorige is None else vorige.false) >> w
        vorige = w
        if len(stufen) == 2:
            s = e.wenn(C.zaehler("final1_branch_walls_stage", "==", 0), C.zaehler("final1_branch_walls_stage", "==", 4), oder=True)
            w.true >> s
            k = s.true >> e.text(code) >> e.zaehler("final1_branch_walls_stage", neu, op="set")
            s.false >> e.zaehler("final1_branch_walls_stage", 0, op="set")
        else:
            k = w.true >> e.text(code) >> e.zaehler("final1_branch_walls_stage", neu, op="set")
            if neu == 3:
                k >> e.karte(27, 2, "tile", AST_WAND_OFFEN)
    ecke = e.wenn(C.zaehler("tmp_x", ">=", 28), C.zaehler("tmp_y", "<=", 2))
    vorige.false >> ecke
    ecke.true >> e.text("FN94") >> e.zaehler("final1_branch_walls_stage", 0, op="set")
    ecke.false >> e.zaehler("final1_branch_walls_stage", 0, op="set")
    e = d.ereignis("FN1-8-Feld", "Die Ast-Wand schließt sich / öffnet sich", wo="Feldwechsel auf (25,1), (25,3), (26,1), (26,3), (26,4), (26,2), (28,1), (29,1), (29,2) – "
                   "Godot übergibt das Feld in tmp_x/tmp_y",
                   notiz="Ab Stufe 3: (25,1)/(25,3)/(26,1)/(26,3)/(26,4) und niemand auf (26,2)/(27,2) → Wand zu (Stufe 4, Geräusch 0x7c). Stufe 4: von (26,2) aus wieder "
                         "offen (Stufe 5). Stufe 5: (28,1)/(29,1)/(29,2) → zu (Stufe 0).")
    st = e.start()
    s3 = e.wenn(C.zaehler("final1_branch_walls_stage", "==", 3), C.zaehler("tmp_x", "<=", 26), C.zaehler("tmp_y", "!=", 2), C.engine("no_group_on", "26,2", "27,2"))
    st >> s3
    e.kette(s3.true >> e.text("FN96"), e.ton(0x7C), e.karte(27, 2, "restore"), e.zaehler("final1_branch_walls_stage", 4, op="set"))
    s4 = e.wenn(C.zaehler("final1_branch_walls_stage", "==", 4), C.zaehler("tmp_x", "==", 26), C.zaehler("tmp_y", "==", 2))
    s3.false >> s4
    e.kette(s4.true >> e.text("FN97"), e.karte(27, 2, "tile", AST_WAND_OFFEN), e.zaehler("final1_branch_walls_stage", 5, op="set"))
    s5 = e.wenn(C.zaehler("final1_branch_walls_stage", "==", 5), C.zaehler("tmp_x", ">=", 28))
    s4.false >> s5
    e.kette(s5.true >> e.text("FN96"), e.ton(0x7C), e.karte(27, 2, "restore"), e.zaehler("final1_branch_walls_stage", 0, op="set"))

    e = d.ereignis("FN1-9", "Der blaue Gong", wo="Blick auf eine Wand F1WALL7 (Objektcode 0x68) – Godot übergibt das Feld in tmp_x/tmp_y")
    st = e.start()
    t, m = e.janein("FN98")
    st >> t
    leise = e.wenn(C.zaehler("tmp_x", "==", 13), C.zaehler("tmp_y", "==", 0))
    m.o1 >> leise
    t99, m99 = e.janein("FN99")
    leise.true >> t99
    m99.o1 >> e.text("FN100")
    waechter = e.wenn(C.feld("10,0", "10,3", "12,3"), C.flag("final1_guards_8_6_defeated", False), C.flag("final1_guards_14_6_defeated", False))
    leise.false >> waechter
    k = e.kampf171((100, 4), (119, 2, 2))
    e.kette(waechter.true >> e.text("FN101"), e.ton(0x96), k)
    k.won >> e.setze("final1_guards_8_6_defeated") >> e.setze("final1_guards_14_6_defeated")
    waechter.false >> e.text("FN102")

    e = d.ereignis("FN1-10", "Die Hesinde-Statue (5,13)", wo="Blick auf die Statue (5,13) (Objektcode 0x6a) aus Spalte 5, solange `final1_hesinde_offering_made` = 0",
                   notiz="Nur bei Hesinde ≥ 100. Hat ein verfügbarer Magiebegabter ≥ 4 AE: AE-Opfer (AE-Maximum −4 dauerhaft, Schmelze auf 15 bzw. +2, Aberglaube −1 "
                         "wenn > 2, +50 AP), sonst LE-Opfer (LE-Maximum −7, KL +1 wenn < 17, sonst Aberglaube −1, +50 AP). "
                         "Zu wenig AE/LE: der Held fällt auf 1 LE (AE-Fall auch AE −4), Aberglaube +1. Jede Gruppe +20 AP – auch nach Nein, im Original bei jedem Herantreten (im Port einmal, F54). +15 Min. "
                         "Andere Statuen (Code 0x6a): nur +10 Min.")
    st = e.start()
    w = e.wenn(C.flag("final1_hesinde_offering_made", False))
    st >> w
    gunst = e.wenn(C.gott(6, ">=", 100))
    w.true >> gunst
    gunst.false >> e.text("FN115")
    # Original-Fehler (behoben, F54; Forum B-16): die +20 AP kommen auch nach „Nein“, `final1_hesinde_offering_made` bleibt dann 0 – die
    # Statue gibt sie bei jedem Herantreten wieder. Im Port nur einmal (Port-Merker HESINDE_AP_MERKER).
    ende = e.wenn(C.zaehler(HESINDE_AP_MERKER, "==", 0))
    minuten = e.minuten(15)
    e.kette(ende.true >> e.zaehler(HESINDE_AP_MERKER, 1, op="set"), e.ap(20), minuten)
    ende.false >> minuten
    ae = e.wenn(C.wert("ae", "best", ">=", 4))
    gunst.true >> ae
    for port, frage, kosten, gabe, gabe_args, art in ((ae.true, "FN104", 4, "FN108", lambda h: [h.held, P(h, "seinen"), P(h, "er")], "ae"),
                                                      (ae.false, "FN106", 7, "FN109", lambda h: [h.held, P(h, "seinen"), P(h, "er"), P(h, "sein")], "le")):
        t, m = e.janein(frage)
        port >> t
        m.o2 >> ende
        h = e.held("choose", typen=ZAUBERKUNDIGE if art == "ae" else ())
        m.o1 >> e.text("FN105") >> h
        genug = e.wenn(C.wert(art, h, ">=", kosten))
        h >> genug
        fertig = e.setze("final1_hesinde_offering_made")
        fertig >> ende
        ap = e.ap(50, ziel="ref", ref=h)
        ap >> fertig
        ag_weniger = e.wenn(C.wert("superstition", h, ">", 2, art="negative"))
        ag_weniger.true >> e.wert_aendern("negative", "superstition", "-1", ziel="ref", ref=h) >> ap
        ag_weniger.false >> ap
        if art == "ae":
            # AE-Opfer: AE-Höchstwert −4, Schmelze unter 13 auf 15, unter 17 +2, Aberglaube −1 ab 3, +50 AP
            schmelze = e.wenn(C.wert(83, h, "<", 13, art="spell"))
            schmelze2 = e.wenn(C.wert(83, h, "<", 17, art="spell"))
            e.kette(genug.true >> e.text(gabe, args=gabe_args(h)), e.wert_aendern("value", "ae_max", "-4", ziel="ref", ref=h), schmelze)
            schmelze.true >> e.wert_aendern("spell", 83, "=15", ziel="ref", ref=h) >> ag_weniger
            schmelze.false >> schmelze2
            schmelze2.true >> e.wert_aendern("spell", 83, "+2", ziel="ref", ref=h) >> ag_weniger
            schmelze2.false >> ag_weniger
        else:
            # LE-Opfer: LE-Höchstwert −7, KL +1 unter 17, sonst Aberglaube −1 ab 3, +50 AP
            kl = e.wenn(C.wert("cleverness", h, "<", 17, art="attribute"))
            e.kette(genug.true >> e.text(gabe, args=gabe_args(h)), e.wert_aendern("value", "le_max", "-7", ziel="ref", ref=h), kl)
            kl.true >> e.wert_aendern("attribute", "cleverness", "+1", ziel="ref", ref=h) >> ap
            kl.false >> ag_weniger
        # Zu wenig: der Held fällt auf 1 LE (beim AE-Opfer auch AE-Höchstwert −4), Aberglaube +1, +50 AP
        zorn = e.text("FN107", args=[h.held])
        genug.false >> zorn
        h.none >> zorn
        zorn_ap = e.ap(50, ziel="ref", ref=h)
        zorn_ap >> fertig
        zorn_ag = e.wert_aendern("negative", "superstition", "+1", ziel="ref", ref=h)
        zorn_ag >> zorn_ap
        if art == "ae":
            e.kette(zorn, e.le("=1", ziel="ref", ref=h), e.wert_aendern("value", "ae_max", "-4", ziel="ref", ref=h), zorn_ag)
        else:
            e.kette(zorn, e.le("=1", ziel="ref", ref=h), zorn_ag)

    e = d.ereignis("FN1-11", "Der Eisbrunnen und die Kriegerin", wo="Blick auf den Brunnen (1,12)/(1,13) (Objektcode 0x6b); nach dem Schmelzen auch Feldwechsel auf (1–3,12–14)",
                   notiz="`final1_ice_well_state`: 0 gefroren; 1 geschmolzen durch den Zauber Schmelze auf (3,13), (4,13), (2,14) oder (2,15) (Engine/Zauberwirkung: Feldobjekt (1,12) := 13, "
                         "Kachel 0x45, +10 Min.); die Uhr zählt alle 5 Min. bis 3 weiter (FN1-11-Zeit); 4 Schlüssel genommen. Nach 10 Minuten ist die Kriegerin nicht mehr "
                         "zu erreichen. Original-Fehler (behoben, F43): bei Zustand 3 ließ sich der Schlüssel beliebig oft nehmen – hier danach Zustand 4. "
                         "Bild CHEADS.NVF (Nummer je nach Kriegerin).")
    st = e.start()
    z0 = e.wenn(C.zaehler("final1_ice_well_state", "==", 0))
    st >> z0
    # Port-Ergänzung (Forum C-23, Nutzerentscheidung 14.12.2026): dritte Wahl – den Eisblock mit Hacken aufschlagen
    t = e.text("FN110")
    m = e.mc("=Ja", "=Nein", "=" + EIS_HACKEN_WAHL)
    t >> m
    # Port-Ergänzung (Schalter A48): Eisboden rund um das Becken – wer hinübergeht, braucht Über Eis oder Akrobatik
    eis = e.wenn(C.regel(G.EIS_SCHALTER, False))
    z0.true >> eis
    eis.true >> e.text(eigen='Rund um das Becken ist das übergelaufene Wasser zu einer spiegelglatten Fläche gefroren. Kälte steigt von ihr auf, und im Schein Eurer Lichter schimmert sie wie schwarzes Glas, in dem sich Eure Gesichter verzerrt spiegeln.') >> t
    eis.false >> t
    h = e.held("first")
    fn113 = e.text("FN113", args=[h.held, P(h, "er"), P(h, "seine"), h.held, P(h, "seine")])
    eis2 = e.wenn(C.regel(G.EIS_SCHALTER, False))
    m.o1 >> h >> eis2
    eis2.false >> fn113
    eis_ein, eis_aus = G.eis_held(
        e, h, 0,
        lambda n, p: f"Das Eis knirscht unter den Sohlen von {n} wie frisch gefallener Schnee. Sicheren Schrittes geht {p('er')} hinüber zum Becken.",
        lambda n, p: f"{n} tastet sich mit ausgebreiteten Armen Schritt für Schritt über das Eis. Einmal gerät {p('er')} ins Rutschen, "
                     f"fängt sich aber mit einer geschmeidigen Drehung und erreicht den Rand des Beckens.",
        lambda n, p: f"{n} wagt zwei vorsichtige Schritte – dann gleiten {p('seine')} Füße einfach davon. Hart schlägt {p('er')} auf das Eis "
                     f"und schlittert gegen die steinerne Einfassung des Brunnens.")
    eis2.true >> eis_ein
    for a in eis_aus:
        a >> fn113
    e.kette(fn113, e.zustand("frostbite", ziel="ref", ref=h, chance=20),
            e.wert_aendern("attribute", "dexterity", "-2", ziel="ref", ref=h, dauer=1), e.minuten(10))
    m.o2 >> e.minuten(10)
    z12 = e.wenn(C.zaehler("final1_ice_well_state", "<=", 2))
    z0.false >> z12
    t114, m114 = e.janein("FN114")
    z12.true >> t114
    # Hacken: jeder Held braucht eine Hacke (Item 93); alle legen KK ab – gelingt es allen, ist der Block offen wie mit
    # Schmelze (Zustand 1), sonst je Held 1 LE und 2 % Frostschäden
    ohne_hacke = e.held("first", traegt=OHNE_HACKE)
    m.o3 >> ohne_hacke
    ohne_hacke >> e.text(eigen=f"{ohne_hacke.held} sieht sich ratlos um: Ohne eine eigene Hacke kann {P(ohne_hacke, 'er')} nicht "
                                 "mitschlagen, und allein sind die anderen dem Eis nicht gewachsen. Jeder von Euch bräuchte eine Hacke.")
    hacken = e.probe("attribute", "strength", wer="all", regel="all")
    ohne_hacke.none >> e.text(eigen=EIS_HACKEN_LOS) >> e.minuten(30) >> hacken
    e.kette(hacken.success >> e.text(eigen=EIS_HACKEN_GESCHAFFT), e.zaehler("final1_ice_well_state", 1, op="set"), t114)
    e.kette(hacken.fail >> e.text(eigen=EIS_HACKEN_MISSLUNGEN), e.le("-1"), e.zustand("frostbite", chance=2))
    t112, m112 = e.janein("FN112")
    m114.o1 >> e.npc("join", "helen") >> t112
    m114.o2 >> t112
    e.kette(m112.o1 >> e.item(347), e.zaehler("final1_ice_well_state", 4, op="set"), e.minuten(15))
    m112.o2 >> e.zaehler("final1_ice_well_state", 3, op="set") >> e.minuten(15)
    z3 = e.wenn(C.zaehler("final1_ice_well_state", "==", 3))
    z12.false >> z3
    t3, m3 = e.janein("FN112")
    z3.true >> t3
    e.kette(m3.o1 >> e.item(347), e.zaehler("final1_ice_well_state", 4, op="set"), e.minuten(5))
    z3.false >> e.text("FN111")
    e = d.ereignis("FN1-11-Zeit", "Die Kriegerin erstarrt wieder", wo="Zeitgeber alle 5 Spielminuten, solange `final1_ice_well_state` = 1 oder 2")
    st = e.start()
    st.d["clock"] = {"every_minutes": 5}
    w = e.wenn(C.zaehler("final1_ice_well_state", ">=", 1), C.zaehler("final1_ice_well_state", "<=", 2))
    st >> w
    w.true >> e.zaehler("final1_ice_well_state", 1)

    e = d.ereignis("FN1-12", "Die Ghule (17,17–19)", wo="Feldwechsel auf (17,17), (17,18) oder (17,19), bis zum Sieg (`final1_ghouls_defeated`)",
                   notiz="Jeder verfügbare Held Totenangst −2; der erste mit Ergebnis > 0 (sonst bei mehr als einem Helden der mit der höchsten Totenangst) wird eigene "
                         "Gruppe und flieht auf (21,17).")
    st = e.start()
    w = e.wenn(C.flag("final1_ghouls_defeated", False))
    st >> w
    k = e.kampf171((79, 3))
    angst = e.probe("negative", "necrophobia", mod=-2, wer="all", regel="any")
    w.true >> angst
    a = e.held("best", nach=("negative", "necrophobia"))
    mehr = e.wenn(C.helden(">", 1))
    angst.port("resist") >> mehr
    mehr.true >> a
    mehr.false >> k
    for wer, port in ((angst, angst.port("succumb")), (a, a.port("out"))):
        t = e.text("FN117", args=[wer.held, P(wer, "er"), P(wer, "er")])
        # A97 (EG-2): Mut steigern hält den Ängstlichsten in der Gruppe
        g_ein, gz, g_gut = G.steigern_helfen(e, G.MU_STEIGERN, wer, MUT["ghule"], MUT["misslungen"], t)
        port >> g_ein
        ga_ein, ga_aus = G.einmal_ap(e, "final1_ghouls_courage_ap", 15, ref=gz)
        g_gut >> e.text(eigen=MUT["ghule_gut"].format(held=wer.held, zauberer=gz.held)) >> ga_ein
        ga_aus >> k
        e.kette(t, e.teilen(wer), e.reise("FINAL1", 21, 17, wer="ref", ref=wer), k)
    k.won >> e.setze("final1_ghouls_defeated")

    # A97 (Nutzerentscheidung 18.12.2026): vor dem „Nanu“ eine verdeckte Magiekunde-Probe aller Helden. Gelingt sie, merkt
    # ein Held, dass mit der Wand etwas nicht stimmt (Richtung nach dem Standfeld), die Wand wird durchlässig wie im Original,
    # und Illusionen zerstören löst sie dauerhaft auf (Kachel wie nach der Statuette, 10 AP für den Zaubernden). Misslingt
    # sie, wie im Original. (24,17) ist der einzige Weg zur Treppe nach Ebene 2 – jede Gruppe kommt durch.
    for feld, merker, extra, kachel, seiten in (((28, 15), "final1_illusion_wall_28_15_open", None, "0x22",
                                               {"27,15": "Osten", "29,15": "Westen"}),
                                              ((24, 17), "final1_illusion_wall_24_17_state", "FN124", "0x23",
                                               {"25,17": "Westen"})):
        aufgeloest = f"final1_illusion_wall_{feld[0]}_{feld[1]}_dissolved"
        erkannt = f"final1_illusion_wall_{feld[0]}_{feld[1]}_recognized"
        e = d.ereignis(f"FN1-13-{feld[0]}-{feld[1]}", f"Illusionswand {feld}", wo=f"Blick auf {feld} (Objektcode 0x6e, F1WALLB)",
                       notiz="Die Wand wird durchlässig (Feldobjekt 7). Verlässt man sie wieder ((26,15), (27,14), (27,16), (29,14) bzw. (26,17)), schließt sie sich "
                             "(Geräusch 0x7c; wer darin stand, wird beiseitegeschoben – FN1-13-Zu). (24,17) bleibt nach dem Nehmen der Statuette dauerhaft offen. "
                             f"Port (A97): Magiekunde, Illusionen zerstören löst sie auf (`{aufgeloest}`).")
        st = e.start()
        weg = e.wenn(C.flag(aufgeloest, False))
        st >> weg
        h = e.held("first")
        oeffnen = e.karte(feld[0], feld[1], "walkable")
        k = e.kette(h, e.text("FN120", args=[h.held]), oeffnen)
        if extra:
            k = k >> e.text(extra)
        k >> e.zaehler(merker, 1, op="set")
        mehr = G.mehr_inhalt(e)
        weg.true >> mehr
        mehr.false >> h
        # Schon einmal erkannt: ohne Probe gleich die Frage (kurzer Text); sonst verdeckte Magiekunde-Probe
        schon = e.wenn(C.flag(erkannt))
        mehr.true >> schon
        mk = e.probe("skill", G.MAGIEKUNDE, wer="all")
        schon.false >> mk
        mk.fail >> h
        oeffnen_mk = e.karte(feld[0], feld[1], "walkable")
        schon.true >> e.text(eigen=ILLUSIONSWAND["wieder"]) >> oeffnen_mk
        # Text je Standfeld (Himmelsrichtung der Wand), dann gemeinsam weiter
        vorige = mk.success
        for i, (standfeld, seite) in enumerate(seiten.items()):
            t = e.text(eigen=ILLUSIONSWAND["bemerkt"].format(held=mk.held, richtung=seite))
            if i < len(seiten) - 1:
                w = e.wenn(C.feld(standfeld))
                vorige >> w
                w.true >> t
                vorige = w.false
            else:
                vorige >> t
            t >> e.setze(erkannt) >> oeffnen_mk
        nach = oeffnen_mk
        if extra:
            nach = nach >> e.text(extra)
        m = e.mc(G.zauber_option(ILLUSIONSWAND["antwort"], G.ILLUSION), "=weitergehen?")
        e.kette(nach, e.zaehler(merker, 1, op="set"), m)
        ein, kz, ok = G.zauber_versuch(e, G.ILLUSION, G.ILLUSION_AE, m)
        m.o1 >> ein
        e.kette(ok.true >> e.text(eigen=ILLUSIONSWAND["aufgeloest"].format(held=kz.held)), e.karte(feld[0], feld[1], "tile", kachel),
                e.setze(aufgeloest), e.ap(ILLUSIONSWAND_AP, ziel="ref", ref=kz))
        ok.false >> e.text(eigen=ILLUSIONSWAND["misslungen"].format(held=kz.held))
    e = d.ereignis("FN1-13-Zu", "Die Illusionswand schließt sich", wo="Feldwechsel auf (26,15), (27,14), (27,16), (29,14) (Wand (28,15)) bzw. (26,17) (Wand (24,17)) – "
                   "Godot übergibt die Wand in tmp_wand (1 = (28,15), 2 = (24,17))")
    st = e.start()
    # A97 (Z-13): solange Illusionen zerstören wirkt (FN1-13-Bann), bleiben beide Wände offen; aufgelöste Wände schließen sich nie
    bann = e.wenn(C.zeitgeber(G.ILLUSION_ZEITGEBER, False))
    w1 = e.wenn(C.zaehler("tmp_wand", "==", 1), C.flag("final1_illusion_wall_28_15_open"), C.flag("final1_illusion_wall_28_15_dissolved", False))
    st >> bann
    bann.true >> w1
    e.kette(w1.true >> e.ton(0x7C), e.engine("push_groups_out_of", 28, 15), e.karte(28, 15, "blocked"), e.zaehler("final1_illusion_wall_28_15_open", 0, op="set"))
    w2 = e.wenn(C.zaehler("tmp_wand", "==", 2), C.zaehler("final1_illusion_wall_24_17_state", "==", 1), C.flag("final1_illusion_wall_24_17_dissolved", False))
    w1.false >> w2
    e.kette(w2.true >> e.ton(0x7C), e.engine("push_groups_out_of", 24, 17), e.karte(24, 17, "blocked"), e.zaehler("final1_illusion_wall_24_17_state", 0, op="set"))
    e = d.ereignis("FN1-13-Bann", "Illusionen zerstören auf Ebene 1",
                   wo="Port (A97, Z-13): Spruch Illusionen zerstören in Ebene 1 (Godot `MagicDSA2.ILLUSION_EVENTS`)",
                   notiz="Beide Illusionswände werden zehn Minuten lang durchlässig (Zeitgeber `illusion_bane`); danach schließen sie "
                         "sich wie gewohnt, sobald die Gruppe ein Nachbarfeld betritt (FN1-13-Zu). 15 AP beim ersten Mal.")
    st = e.start()
    h = e.held("first")
    ap_ein, ap_aus = G.einmal_ap(e, "final1_illusion_bane_ap", 15)
    e.kette(st, h, e.text(eigen=FN_BANN), e.zeitgeber(G.ILLUSION_ZEITGEBER, 10),
            e.karte(28, 15, "walkable"), e.zaehler("final1_illusion_wall_28_15_open", 1, op="set"), ap_ein)
    offen = e.wenn(C.zaehler("final1_illusion_wall_24_17_state", "==", 0))
    ap_aus >> offen
    offen.true >> e.karte(24, 17, "walkable") >> e.zaehler("final1_illusion_wall_24_17_state", 1, op="set")

    e = d.ereignis("FN1-13-Statue", "Die schwarze Statue", wo="Blick auf die Statue (Objektcode 0x6f)",
                   notiz="Ja: Statuette, die Wand (24,17) bleibt dauerhaft offen (Kacheln 0x23/0x22).")
    st = e.start()
    da = e.wenn(C.zaehler("final1_illusion_wall_24_17_state", "!=", 2))
    st >> da
    t, m = e.janein("FN121")
    da.true >> t
    e.kette(m.o1 >> e.item(248), e.minuten(10), e.zaehler("final1_illusion_wall_24_17_state", 2, op="set"), e.karte(24, 17, "tile", "0x23"))

    e = d.ereignis("FN1-14-Schrank", "Schränke", wo="Blick auf einen Schrank (Objektcode 0x6d F1LOCKER, 0x6e F1WALLB) – Godot übergibt das Feld in tmp_x/tmp_y",
                   notiz="(7,2), (7,3), (6,2): Beutesatz 60; übrige Schränke Satz 61. +10 Min.; leer: FN119.")
    st = e.start()
    erste = e.wenn(C.feld("7,2", "7,3", "6,2"))
    e.kette(st, e.minuten(10), erste)
    for port, satz in ((erste.true, 60), (erste.false, 61)):
        leer = e.wenn(C.engine("stock_empty", f"spoil_{satz}"))
        port >> leer
        leer.true >> e.text("FN119")
        leer.false >> e.spoil(satz)
    truhen(d, "FN1-14", "Blick auf die Truhe (Objektcode 0x6c)", [((2, 8), 46), ((17, 20), 47)])

    for feld, merker, gruppen in (("(8,6)/(8,7)", "final1_guards_8_6_defeated", [(54, 1), (100, 1, 2, 3), (119, 1, 2, 1)]), ("(14,6)/(14,7)", "final1_guards_14_6_defeated", [(54, 1), (100, 1, 2, 3), (119, 1, 2, 1)]),
                                  ("(24,8)/(25,8)/(26,8)/(25,7)", "final1_spiders_24_8_defeated", [(38, 4), (39, 3), (39, 4, 2, 5)]), ("(1,1)/(1,2)/(2,1)", "final1_spiders_1_1_defeated", [(37, 3), (39, 2)])):
        kampffeld(d, "FN1-15-" + feld.split("/")[0].strip("()").replace(",", "-"), feld, merker, gruppen)

    tueren(d, "FN1-T", "Blick auf eine Tür (Objektcode 1)", [
        ((4, 9), 168, 3, 0x0C), ((11, 6), 169, 3, 0x0C), ((18, 9), 170, 3, 0x0C), ((27, 11), 171, 8, 0x0C), ((19, 11), 172, 8, 0x0C), ((11, 11), 173, 8, 0x0C),
        ((19, 17), 174, 13, 0x0D), ((29, 11), 175, 13, 0x0C)],
        notiz="Tür 174 braucht den Flammenschlüssel (347) – er bleibt stecken und wird entfernt (FN118, siehe FN1-T-174); Tür 175 die Schwarze Statuette (248).")
    e = d.ereignis("FN1-T-174", "Der Flammenschlüssel bleibt stecken", wo="Nach dem Öffnen der Tür 174 (19,17)")
    e.kette(e.start(), e.text("FN118"), e.item_weg(347))
    return d


def final2():
    d = Datei("dungeon_namenloser2", "static", kuerzel=DUNGEON, prefix="final2", doku=DOKU + " §9 Ebene 2")
    treppe(d, "FN2-1-30-11", "Blick auf die Treppe (30,11) (Objektcode 2)", "FINAL1", 29, 10, 1, "Treppe hinauf")
    e = d.ereignis("FN2-1-19-27", "Treppe hinab", wo="Blick auf die Treppe (19,27) (Objektcode 2)", notiz="`final2_level3_just_entered` := 1 (→ FN3-1).")
    e.kette(e.start(), e.setze("final2_level3_just_entered"), e.reise("FINAL3", 19, 29, blick=0))

    e = d.ereignis("FN2-2", "Die Bolzenfalle (4–8,23)", wo="Feldwechsel auf (4,23) … (8,23), jedes Mal",
                   notiz="Jeder Held 1–6 LE, wenn die Gruppe rückwärts auf das Feld gegangen ist (Pfeiltaste zurück), "
                         "sonst 3–18 LE.")
    st = e.start()
    leicht = e.wenn(C.bewegung("backward"))
    an = e.wenn(C.flag("final2_bolt_trap_motoricus", False))
    treffer_t = e.text("FN125")
    # A97 (Z-01): kennt die Gruppe die Falle, kann Motoricus sie aus der Entfernung auslösen und entschärfen (ganzer Gang)
    frage, aus = G.motoricus_falle(e, treffer_t, BOLZEN_BEKANNT, BOLZEN_ENTSCHAERFT,
                                   bekannt=(C.flag("final2_bolt_trap_known"),))
    st >> an
    an.true >> frage
    aus >> e.setze("final2_bolt_trap_motoricus")
    e.kette(treffer_t, e.setze("final2_bolt_trap_known"), leicht)
    leicht.true >> e.le("-1W6")
    leicht.false >> e.le("-3W6")

    # Der Sieg öffnet einen Durchgang in der Wand zum nächsten Raum (offene Geheimtür, Geräusch 0x9f); der dritte
    # Skelettkrieger (22,23) öffnet nichts (Geräusch 0x5b). Verfällt das Teil, bleibt der Durchgang offen.
    for feld, merker, item, durchgang in (((19, 14), "final2_amulet_part_269_timer", 269, (25, 16, "0x3b")),
                                          ((30, 13), "final2_amulet_part_270_timer", 270, (29, 20, "0x3c")),
                                          ((22, 23), "final2_amulet_part_271_timer", 271, None),
                                          ((30, 23), "final2_amulet_part_272_timer", 272, (25, 23, "0x3b"))):
        auf = f" und öffnet den Durchgang ({durchgang[0]},{durchgang[1]})" if durchgang else ""
        e = d.ereignis(f"FN2-3-{feld[0]}-{feld[1]}", f"Skelettkrieger mit Amuletteil {item}", wo=f"Feldwechsel auf {feld}, solange `{merker}` = 0",
                       notiz=f"Sieg: Zähler := 1, Amuletteil{auf} (Verfall siehe FN2-3-Zeit).")
        st = e.start()
        w = e.wenn(C.zaehler(merker, "==", 0))
        st >> w
        k = e.kampf171((93, 1))
        # Kampfart 6 (`game_next_fight_mode` := 6): Bannbaladin auf das Skelett beendet den Kampf
        e.kette(w.true >> e.zaehler("game_next_fight_mode", 6, op="set"), k)
        oeffnen = [e.ton(0x9F), e.karte(durchgang[0], durchgang[1], "tile", durchgang[2])] if durchgang else [e.ton(0x5B)]
        # Hinweis (Forum C-22b, Nutzerentscheidung 12.12.2026): das Teil will zurück – es verfällt (FN2-3-Zeit, A80)
        e.kette(k.won >> e.zaehler(merker, 1, op="set"), *oeffnen, e.text("FN64"), e.item(item),
                e.text(eigen=AMULETTTEIL_KALT))
    e = d.ereignis("FN2-3-Zeit", "Die Amuletteile verfallen", wo="Jeder Feldwechsel in FINAL2, solange das Sonnenschloss nicht geöffnet ist (`final2_sun_lock_open` = 0)",
                   notiz="Bei jedem zweiten Feldwechsel (Wechselschalter `final2_step_toggle`) steigt jeder laufende Zähler um 1; bei 75 wird das Teil der Gruppe weggenommen "
                         "(Geräusch 0x97) und der Zähler auf 0 gesetzt – der Skelettkrieger kämpft dann wieder; der Durchgang bleibt offen.")
    st = e.start()
    w = e.wenn(C.flag("final2_sun_lock_open", False))
    st >> w
    schalter = e.wenn(C.flag("final2_step_toggle"))
    # A80 modern (Forum C-22b): die Teile verfallen nicht, der Zähler bleibt stehen
    verfaellt = e.wenn(C.regel("amulet_pieces_decay", True))
    w.true >> verfaellt
    verfaellt.true >> schalter
    schalter.true >> e.setze("final2_step_toggle", False)
    teile = (("final2_amulet_part_269_timer", 269), ("final2_amulet_part_270_timer", 270), ("final2_amulet_part_271_timer", 271), ("final2_amulet_part_272_timer", 272))
    laeuft = [e.wenn(C.zaehler(merker, ">", 0)) for merker, _ in teile]
    schalter.false >> e.setze("final2_step_toggle") >> laeuft[0]
    for i, (merker, item) in enumerate(teile):
        naechstes = laeuft[i + 1] if i + 1 < len(teile) else None
        weiter = e.zaehler(merker, 1)
        laeuft[i].true >> weiter
        # Hinweis bei Zählerstand 50 (von 75): das Teil wird kälter
        warnung = e.wenn(C.zaehler(merker, "==", 50))
        weiter >> warnung
        verfall = e.wenn(C.zaehler(merker, ">=", 75))
        warnung.true >> e.text(eigen=AMULETTTEIL_WARNUNG) >> verfall
        warnung.false >> verfall
        e.kette(verfall.true >> e.item_weg(item, "all"), e.ton(0x97), e.zaehler(merker, 0, op="set"), naechstes)
        verfall.false >> naechstes
        laeuft[i].false >> naechstes

    for feld, merker, mod, schluessel, code_ok, kachel in (((5, 2), "final2_secret_door_5_2_open", 20, None, "FN11", 0x3B), ((18, 17), "final2_secret_door_18_17_open", 10, 194, "FN19", 0x3B)):
        e = d.ereignis(f"FN2-4-{feld[0]}-{feld[1]}", f"Geheimtür {feld}", wo=f"Blick auf {feld} (Objektcode 0x6a, F2SEC1), solange `{merker}` = 0",
                       notiz=f"Schlösser knacken +{mod} des ersten marschfähigen Helden." + (" Dazu der Bronzeschlüssel (Item 194)." if schluessel else ""))
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        h = e.held("first")
        p = e.probe("skill", 48, mod=mod, wer="ref", ref=h, knapp=True)
        e.kette(w.true >> h, p)
        p.fail >> e.text("FN17", args=[h.held, P(h, "ihm")])
        auf = e.text(code_ok, args=[h.held] if schluessel else [h.held, P(h, "ihm")])
        e.kette(auf, e.karte(feld[0], feld[1], "tile", hex(kachel)), e.ton(0xAC), e.setze(merker))
        if schluessel:
            sch = e.wenn(C.item(schluessel))
            p.success >> sch
            sch.true >> auf
            sch.false >> e.text("FN18", args=[h.held])
        else:
            p.success >> auf
    e = d.ereignis("FN2-4-28-26", "Das Sonnenschloss (28,26)", wo="Blick auf (28,26) (Objektcode 0x6a, F2SEC1), solange `final2_sun_lock_open` = 0",
                   notiz="Alle vier Amuletteile 269–272 nötig; sie werden weggenommen.")
    st = e.start()
    w = e.wenn(C.flag("final2_sun_lock_open", False))
    st >> w
    h = e.held("first")
    alle = e.wenn(C.item(269), C.item(270), C.item(271), C.item(272))
    e.kette(w.true >> h, alle)
    alle.false >> e.text("FN20", args=[h.held])
    e.kette(alle.true >> e.text("FN21", args=[h.held, h.held]), *[e.item_weg(i) for i in (269, 270, 271, 272)], e.karte(28, 26, "tile", "0x3c"), e.ton(0xAC),
            e.setze("final2_sun_lock_open"))

    e = d.ereignis("FN2-5-30-3", "Gartengeräte", wo="Blick auf das Regal (30,3) (Objektcode 0x65/0x66)",
                   notiz="`final2_garden_tools_key_found`: 0 Frage, bei Ja Beutesatz 50 (→ 1); 1 beim nächsten Nachsehen Sinnesschärfe +5 des ersten marschfähigen Helden: Bronzeschlüssel (Item 194, → 2); 2 nur noch FN2.")
    st = e.start()
    t, m = e.janein("FN0")
    erst = e.wenn(C.zaehler("final2_garden_tools_key_found", "==", 0))
    st >> erst
    erst.true >> t
    m.o1 >> e.zaehler("final2_garden_tools_key_found", 1, op="set") >> e.spoil(50)
    h = e.held("first")
    neu = e.wenn(C.zaehler("final2_garden_tools_key_found", "==", 1))
    e.kette(erst.false, h, neu)
    p = e.probe("skill", 51, mod=5, wer="ref", ref=h, knapp=True)
    neu.true >> p
    p.success >> e.text("FN1", args=[h.held]) >> e.item(194) >> e.zaehler("final2_garden_tools_key_found", 2, op="set")
    p.fail >> e.text("FN2")
    neu.false >> e.text("FN2")
    e = d.ereignis("FN2-5-Lebensmittel", "Lebensmittel", wo="Blick auf das Regal (20,5) oder (20,7)")
    e.start() >> e.text("FN4")
    e = d.ereignis("FN2-5-Krüge", "Krüge", wo="Blick auf die Krüge (6,4), (8,8), (12,5)")
    e.start() >> e.text("FN6")
    e = d.ereignis("FN2-5-9-7", "Krüge (9,7)", wo="Blick auf die Krüge (9,7)",
                   notiz="`final2_jugs_herb_found`: 0 erster Blick (→ 1); 1 Sinnesschärfe +5, gelungen → 2; 2 Trockenwirselkraut (Item 267) gesehen, noch nicht genommen (keine Probe mehr); 3 genommen.")
    st = e.start()
    t = e.text("FN6")
    erst = e.wenn(C.zaehler("final2_jugs_herb_found", "==", 0))
    st >> erst
    erst.true >> e.zaehler("final2_jugs_herb_found", 1, op="set") >> t
    zweit = e.wenn(C.zaehler("final2_jugs_herb_found", "==", 1))
    erst.false >> zweit
    gesehen = e.wenn(C.zaehler("final2_jugs_herb_found", "==", 2))
    zweit.false >> gesehen
    gesehen.false >> t
    h = e.held("first")
    p = e.probe("skill", 51, mod=5, wer="ref", ref=h, knapp=True)
    zweit.true >> h
    h >> p
    t7, m7 = e.janein("FN7")
    p.fail >> t
    p.success >> e.zaehler("final2_jugs_herb_found", 2, op="set") >> t7
    gesehen.true >> t7
    m7.o1 >> e.item(267) >> e.zaehler("final2_jugs_herb_found", 3, op="set")
    for feld, merker, code, item in (((5, 11), "final2_fishhook_taken", "FN14", 28), ((8, 21), "final2_otter_pelt_taken", "FN15", 291)):
        e = d.ereignis(f"FN2-5-{feld[0]}-{feld[1]}", "Bett", wo=f"Blick auf das Bett {feld} (Objektcode 0x67)")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        t, m = e.janein(code)
        w.true >> t
        m.o1 >> e.item(item) >> e.setze(merker)
        w.false >> e.text("FN8")
    e = d.ereignis("FN2-5-Bett", "Betten", wo="Blick auf ein anderes Bett (Objektcode 0x67) – Godot übergibt tmp_gepflegt (1 = in Gebrauch)")
    st = e.start()
    w = e.wenn(C.zaehler("tmp_gepflegt", "==", 1))
    st >> w
    w.true >> e.text("FN8")
    w.false >> e.text("FN13")
    e = d.ereignis("FN2-5-9-27", "Tisch mit Würfeln", wo="Blick auf den Tisch (9,27) (Objektcode 0x68)", notiz="200 H, einmalig (`final2_small_change_taken`).")
    st = e.start()
    w = e.wenn(C.flag("final2_small_change_taken", False))
    e.kette(st, e.text("FN9"), w)
    w.true >> e.geld("+200") >> e.setze("final2_small_change_taken")
    e = d.ereignis("FN2-5-5-27", "Tisch mit Papieren", wo="Blick auf den Tisch (5,27) (Objektcode 0x68)",
                   notiz="Sinnesschärfe +5: Rezept für Schlaftrunk (Item 242), einmalig (`final2_recipe_taken`).")
    st = e.start()
    h = e.held("first")
    neu = e.wenn(C.flag("final2_recipe_taken", False))
    e.kette(st, h, neu)
    p = e.probe("skill", 51, mod=5, wer="ref", ref=h, knapp=True)
    neu.true >> p
    t16, m16 = e.janein("FN16", args=[h.held])
    p.success >> t16
    m16.o1 >> e.item(242) >> e.setze("final2_recipe_taken")
    p.fail >> e.text("FN10")
    neu.false >> e.text("FN10")
    e = d.ereignis("FN2-5-Tisch", "Tische", wo="Blick auf einen anderen Tisch (Objektcode 0x68)")
    e.start() >> e.text("FN5")

    e = d.ereignis("FN2-6", "Der Brunnen", wo="Blick auf den Brunnen (25,7) (Objektcode 0x64)")
    t, m = e.janein("FN3")
    e.start() >> t
    m.o1 >> e.engine("refill_water") >> e.wirkung("thirst", "=0")
    truhen(d, "FN2-6", "Blick auf die Truhe (Objektcode 0x69)", [((5, 30), 1), ((11, 14), 2), ((11, 17), 3), ((11, 26), 4), ((17, 20), 5), ((17, 23), 6)])
    # Truhe 0 („eine andere Truhe“, Code 0x69): kein Modell der Karte trägt den Code, sie liegt auf keinem Feld.

    for feld, merker, gruppen in (((28, 5), "final2_fight_28_5_won", [(18, 2)]), ((8, 2), "final2_fight_8_2_won", [(55, 1, 1), (94, 2)]), ((4, 2), "final2_fight_4_2_won", [(54, 2), (19, 1, 2)]), ((2, 11), "final2_fight_2_11_won", [(54, 2)]),
                                  ((7, 13), "final2_fight_7_13_won", [(53, 2), (55, 1), (19, 1, 2, 3)]), ((4, 28), "final2_fight_4_28_won", [(55, 6), (56, 3), (87, 1, 2)]), ((11, 23), "final2_fight_11_23_won", [(5, 2)]),
                                  ((15, 12), "final2_fight_15_12_won", [(5, 1)]), ((15, 28), "final2_fight_15_28_won", [(5, 1)]), ((21, 12), "final2_fight_21_12_won", [(39, 5)]), ((23, 29), "final2_fight_23_29_won", [(55, 2, 1), (94, 4)]),
                                  ((28, 27), "final2_fight_28_27_won", [(55, 3), (56, 2), (87, 1, 2)])):
        kampffeld(d, f"FN2-K-{feld[0]}-{feld[1]}", str(feld), merker, gruppen)
    spinnendaemon(d)

    tueren(d, "FN2-T", "Blick auf eine Tür (Objektcode 1)", [
        ((25, 2), 124, 1, 0x0E), ((28, 6), 125, 0, 0x0D), ((22, 3), 126, 2, 0x0D), ((16, 3), 127, 1, 0x0D), ((10, 3), 128, 3, 0x0D), ((2, 9), 129, 0, 0x0D),
        ((3, 13), 130, 0, 0x0E), ((3, 19), 131, 0, 0x0E), ((3, 28), 132, 0, 0x0E), ((21, 13), 133, 3, 0x0D), ((21, 20), 134, 15, 0x0D), ((24, 29), 135, 3, 0x0E)])
    return d


# A97 (GK-1, GK-2, Nutzerentscheidung 22.12.2026): die Reihenfolge der Silben; das Zeichen der Zwölf
GOETTER_KULTE = 36
SILBEN = {"AR": "final3_syllable_ar_read", "OR": "final3_syllable_or_read", "KA": "final3_syllable_ka_read",
          "ND": "final3_syllable_nd_read"}
SILBEN_GEDEUTET = "final3_syllable_order_tried"
SILBEN_HINWEIS = ("Vier Statuen, vier Silben. {held} sieht von einer zur anderen und wird sehr nachdenklich. „Die Diener des Namenlosen verdrehen "
                  "alles, was den Zwölfen heilig ist“, sagt {er} langsam. „Auch den Lauf der Sonne. Ihre Anrufung beginnt im Osten, wo das "
                  "Licht geboren wird, und stürzt dann geradewegs nach Westen, wo es stirbt. Dort schreiten sie von Norden nach "
                  "Süden. Und enden müssen sie vor dem südlichsten aller Bilder, denn im Süden steht die Sonne am höchsten, und "
                  "genau dort wollen sie ihr den Rücken kehren.“ {Er} schüttelt sich. „Ich wünschte, ich wüsste das nicht.“")
SILBEN_TAGEBUCH = ("Die Diener des Namenlosen beginnen ihre Anrufung im Osten, wenden sich nach Westen, schreiten dort von Norden nach Süden und "
                   "enden vor dem südlichsten Bild. Vielleicht gehören die vier Silben der Statuen in dieser Folge gelesen.")
SILBEN_NICHT = ("Vier Statuen, vier Silben. {held} murmelt sie vor sich hin, vorwärts, rückwärts und einmal gesungen. Eine Ordnung will "
                "sich nicht zeigen.")
ZWOELF_MERKER = "final3_sign_of_the_twelve_tried"
ZWOELF_AP = 20
ZWOELF = {
    "auftakt": "Kaum habt Ihr den Fuß auf den schwarzen Boden dieser Halle gesetzt, da ist es, als hielte der Tempel den Atem an. Es wird nicht "
               "kälter. Es wird nicht dunkler. Aber irgendetwas hat bemerkt, dass Ihr da seid, und es ist nicht erschrocken. Es "
               "ist neugierig. {held} spürt es zuerst und tastet nach einem Stück Kreide.",
    "gelungen": "Strich um Strich zieht {held} das Zeichen auf den Boden: zwölf Linien, die sich in einem Punkt treffen, und bei jeder nennt {er} "
                "einen Namen, laut und ohne zu zittern. Praios. Rondra. Efferd. Die Dunkelheit weicht vor den Worten zurück wie "
                "ein Hund vor einem Stock. Als der zwölfte Name verklungen ist, atmet der Tempel wieder aus, und es klingt verärgert. "
                "Zwölf Stunden lang, für jeden Namen eine, wird dieses Zeichen Euren Geist beschirmen.",
    "zerfaellt": "Strich um Strich zieht {held} das Zeichen auf den Boden, zwölf Linien, zwölf Namen. Beim elften stockt {er}. Nur einen Herzschlag "
                 "lang, doch in diese Lücke hinein sagt jemand einen dreizehnten, sehr leise und sehr freundlich. Die Kreide zerfällt zu "
                 "Staub, und {held} krümmt sich, als hätte {ihn} eine Faust in den Magen getroffen. Ein zweites Mal wird {er} es "
                 "hier nicht versuchen.",
}


def zeichen_der_zwoelf(d):
    e = d.ereignis("FN3-Zwoelf", "A97: Das Zeichen der Zwölf (Götter/Kulte)", wo="Beim ersten Betreten von FINAL3",
                   notiz="GK-2 (Nutzerentscheidung 22.12.2026): Götter/Kulte +3 des Besten; gelungen zwölf Stunden Selbstbeherrschung um 3 "
                         "erleichtert und MR +1 für alle (Engine `sign_of_the_twelve`), 20 AP; misslungen 1W6 LE. Ein Versuch.")
    st = e.start()
    mi = G.mehr_inhalt(e, C.flag(ZWOELF_MERKER, False))
    st >> mi
    h = e.held("best", nach=("skill", GOETTER_KULTE))
    pr = e.probe("skill", GOETTER_KULTE, mod=3, wer="ref", ref=h)
    e.kette(mi.true >> e.setze(ZWOELF_MERKER), h, e.text(eigen=ZWOELF["auftakt"].format(held=h.held)), pr)
    namen = dict(held=h.held, er=P(h, "er"), ihn=P(h, "ihn"))
    e.kette(pr.success >> e.text(eigen=ZWOELF["gelungen"].format(**namen)), e.engine("sign_of_the_twelve"),
            e.ap(ZWOELF_AP, ziel="ref", ref=h))
    pr.fail >> e.text(eigen=ZWOELF["zerfaellt"].format(**namen)) >> e.le("-1W6", ziel="ref", ref=h, grenze=1)


def silben_deuten(e):
    """Sind alle vier Silben gelesen: einmal Götter/Kulte +4 des Besten – Hinweis auf die Reihenfolge. Liefert den Eingang."""
    alle = G.mehr_inhalt(e, *[C.flag(m) for m in SILBEN.values()], C.flag(SILBEN_GEDEUTET, False),
                         C.flag("final3_name_riddle_solved", False))
    pr = e.probe("skill", GOETTER_KULTE, mod=4)
    alle.true >> e.setze(SILBEN_GEDEUTET) >> pr
    pr.success >> e.text(eigen=SILBEN_HINWEIS.format(held=pr.held, er=P(pr, "er"), Er=P(pr, "Er"))) >> e.tagebuch(eigen=SILBEN_TAGEBUCH)
    pr.fail >> e.text(eigen=SILBEN_NICHT.format(held=pr.held))
    return alle


def final3():
    d = Datei("dungeon_namenloser3", "static", kuerzel=DUNGEON, prefix="final3", doku=DOKU + " §9 Ebene 3")
    zeichen_der_zwoelf(d)

    e = d.ereignis("FN3-1", "Der Mann in Schwarz", wo="Gleich nach dem Betreten von FINAL3 (`final2_level3_just_entered` = 1; im Bildaufbau)",
                   notiz="Nur wenn `final3_man_in_black_appeared` = 0 und ein Held den Salamanderstein (Item 279) trägt. Animation F3MAGIC.ACE.")
    st = e.start()
    w = e.wenn(C.flag("final2_level3_just_entered"), C.flag("final3_man_in_black_appeared", False), C.item(279))
    st >> w
    w.false >> e.setze("final2_level3_just_entered", False)
    r = e.held("random")
    tr = e.held("first", traegt=traegt(279))
    e.kette(w.true >> e._neu("media", kind="animation", file="F3MAGIC.ACE", index=0), r, tr,
            e.text("FN126", "FN127", args=[r.held, tr.held, P(tr, "er"), P(tr, "sein")]), e.item_weg(279), e.setze("final3_salamander_stone_taken_by_man_in_black"), e.setze("final3_man_in_black_appeared"), e.setze("final2_level3_just_entered", False))

    e = d.ereignis("FN3-2", "Die Gefährten bleiben zurück", wo="Beim Betreten von FINAL3 (Dungeon wird aufgebaut)",
                   notiz="Der erste NPC-Begleiter außer Ingramosch (NPC 2) verlässt die Gruppe.")
    st = e.start()
    npc = e.held("first", nur_npc=True, ohne_npc=["ingramosch"])
    st >> npc
    npc >> e.text("FN63", args=[npc.held, P(npc, "er"), P(npc, "seine")]) >> e.npc("hero_leave", ref=npc)
    unfit = e.wenn(C.npc("any", zustand="unavailable", ausser=["ingramosch"]))
    npc.none >> unfit
    unfit.true >> e.text("FN128", args=["{npc_first}", "{npc_first}"]) >> e.npc("leave", "any", ausser=["ingramosch"])

    e = d.ereignis("FN3-3", "Das Zahlenschloss (21,29)", wo="Feldwechsel auf (21,29), solange `final3_number_lock_open` = 0",
                   notiz="Die Zahl ist 1945. Hinweistexte nur mit der Spieloption für Hinweise. Falsch: Fehlversuche `final3_number_lock_failures` +1, Geräusch bzw. Musik. "
                         "(19,29) startet beim ersten Betreten eine Musik (`final3_music_played`, FN3-3-Musik).")
    st = e.start()
    w = e.wenn(C.flag("final3_number_lock_open", False))
    st >> w
    h = e.held("best", nach=("skill", 51))
    z = e.zahl("tmp_zahl", "FN55", min=0, max=9999, args=[h.held, P(h, "er")])
    e.kette(w.true >> h, z)
    richtig = e.wenn(C.zaehler("tmp_zahl", "==", 1945))
    z >> richtig
    e.kette(richtig.true >> e.text("FN56"), e.karte(22, 29, "tile", "0x1a"), e.ton(0x55), e.setze("final3_number_lock_open"))
    fehl = e.zaehler("final3_number_lock_failures", 1)
    richtig.false >> fehl
    wenig = e.wenn(C.zaehler("final3_number_lock_failures", "<=", 4))
    fehl >> wenig
    # Geräusch 0xaa bei jedem der ersten vier Fehlversuche, ab dem fünften die Stimme
    wenig.true >> e.ton(0xAA) >> e.text("FN57")
    wenig.false >> e.text("FN58", stimme=("SPEECH", 0x10))
    e = d.ereignis("FN3-3-Musik", "Stimme (19,29)", wo="Feldwechsel auf (19,29), einmalig (`final3_music_played`)",
                   notiz="Die Sprachprobe SP_F3_01 (SPEECH.DAT 15) spielt einmal; das Original nennt sie Nummer 0xF am Sprecher, nicht am Musikspieler.")
    st = e.start()
    w = e.wenn(C.flag("final3_music_played", False))
    st >> w
    w.true >> e.sprache(0x0F) >> e.setze("final3_music_played")

    e = d.ereignis("FN3-4", "Die Namensstatue (6,23)", wo="Blick auf die Statue (6,23) (Objektcode 0x6b), solange `final3_name_riddle_solved` = 0",
                   notiz="Die Antwort ist ARKANDOR, 8 Zeichen. Richtig: Feldobjekt (4,28) entfernt, Kachel 2.")
    st = e.start()
    w = e.wenn(C.flag("final3_name_riddle_solved", False))
    st >> w
    r = e.raetsel("FN32", antworten=["ARKANDOR"], laenge=8)
    w.true >> r
    e.kette(r.correct >> e.text("FN34"), e.karte(4, 28, "remove"), e.karte(4, 28, "tile", "0x2"), e.setze("final3_name_riddle_solved"))
    falsch = e.text("FN35", stimme=("SPEECH", 0x11))
    r.wrong >> falsch
    r.cancelled >> falsch
    falsch >> e.kampf171((82, 2))
    for feld, silbe in (((6, 21), "AR"), ((6, 25), "OR"), ((3, 20), "KA"), ((3, 22), "ND")):
        e = d.ereignis(f"FN3-4-{feld[0]}-{feld[1]}", f"Inschrift {feld}", wo=f"Blick auf die Statue {feld} (Objektcode 0x6b)",
                       notiz="Ungelöst: Sinnesschärfe +10 des ersten marschfähigen Helden zeigt die Silbe; gelöst: FN27.")
        st = e.start()
        geloest = e.wenn(C.flag("final3_name_riddle_solved"))
        st >> geloest
        geloest.true >> e.text("FN27")
        h = e.held("first")
        p = e.probe("skill", 51, mod=10, wer="ref", ref=h, knapp=True)
        e.kette(geloest.false >> h, p)
        p.success >> e.text("FN33", args=[h.held, silbe]) >> e.setze(SILBEN[silbe]) >> silben_deuten(e)

    e = d.ereignis("FN3-5", "Die Säule mit der Drachenklaue (1,30)", wo="Blick auf (1,30) (Objektcode 0x6b), solange `final3_dragon_claw_column_plundered` = 0",
                   notiz="Bei mehr als einem Lebenden verweigert der Held mit dem geringsten MU das Weitergehen; das Menü wiederholt sich, bis eine Lösung gelingt. "
                         "② je Versuch +1 Std., CH-Probe des Gewählten mit wachsendem Zuschlag (4, 6, 8 …, Zähler tmp_zureden); ab 8 der Helfer W6 LE, und gelingt dem "
                         "Verängstigten eine Jähzorn-Probe, schlägt er zurück (Helfer W10 LE). ③ Original-Fehler: AE ≥ 5 und Zauberprobe prüft das Original beim ersten "
                         "marschfähigen Helden, die 6 AE zahlt der gewählte Magier – hier das gemeinte Verhalten (alles beim Gewählten). "
                         "④ der Held bleibt als eigene Gruppe zurück.")
    st = e.start()
    w = e.wenn(C.flag("final3_dragon_claw_column_plundered", False))
    st >> w
    h = e.held("first")
    tier = e.held("best", nach=("skill", 30))
    mehr = e.wenn(C.helden(">", 1))
    e.kette(w.true >> h, e.text("FN36", args=[h.held, P(h, "er")]), tier, e.text("FN37", args=[tier.held]), e.item(327), e.item(328), e.setze("final3_dragon_claw_column_plundered"), mehr)
    a = e.held("worst", nach=("attribute", "courage"))
    t38 = e.text("FN38", args=[a.held, P(a, "er"), P(a, "ihm"), P(a, "er"), a.held])
    m = e.mc("FN39", "FN40", "FN41", "FN42")
    e.kette(mehr.true >> a, e.zaehler("tmp_zureden", 4, op="set"), t38, m)
    m.o1 >> e.text("FN43", args=[a.held]) >> e.le("-1W6", ziel="ref", ref=a)
    helfer = e.held("choose", ohne=a)
    m.o2 >> e.text("FN49", args=[a.held]) >> helfer
    helfer.none >> e.text("FN50") >> m
    pc = e.probe("attribute", "charisma", mod_expr="tmp_zureden", wer="ref", ref=helfer, knapp=True)
    e.kette(helfer, e.stunden(1), pc)
    pc.success >> e.text("FN51", args=[helfer.held, a.held])
    hart = e.wenn(C.zaehler("tmp_zureden", ">=", 8))
    pc.fail >> hart
    hart.false >> e.text("FN52", args=[a.held, P(a, "er")]) >> e.zaehler("tmp_zureden", 2) >> m
    j = e.probe("negative", "temper", mod=0, wer="ref", ref=a)
    e.kette(hart.true >> e.text("FN53", args=[a.held, P(a, "er"), helfer.held]), e.le("-1W6", ziel="ref", ref=helfer), j)
    nochmal = e.zaehler("tmp_zureden", 2)
    nochmal >> m
    j.port("succumb") >> e.text("FN54", args=[a.held, helfer.held]) >> e.le("-1W10", ziel="ref", ref=helfer) >> nochmal
    j.port("resist") >> nochmal
    wahl = e.held("choose")
    m.o3 >> e.text("FN44") >> wahl
    mag = e.held("ref", ref=wahl, typen=ZAUBERKUNDIGE)
    wahl >> mag
    mag.none >> e.text("FN47", args=[wahl.held]) >> m
    # Gewählter Magier: mindestens 5 AE, Zauberprobe Sanftmut, 6 AE (gelungen oder nicht)
    genug_ae = e.wenn(C.wert("ae", mag, ">=", 5))
    mag >> genug_ae
    zauber = e.probe("spell", 15, wer="ref", ref=mag)
    genug_ae.true >> zauber
    misslungen = e.text("FN46", args=[a.held])
    misslungen >> m
    genug_ae.false >> misslungen
    zauber.success >> e.ae("-6", ziel="ref", ref=mag, zauberkosten=True) >> e.text("FN45", args=[a.held])
    zauber.fail >> e.ae("-6", ziel="ref", ref=mag, zauberkosten=True) >> misslungen
    e.kette(m.o4 >> e.text("FN48", args=[a.held, P(a, "ihn")]), e.teilen(a, nur_handlungsfaehig=True))

    for feld, merker, kachel in (((17, 14), "final3_secret_door_17_14_open", 0x38), ((12, 11), "final3_secret_door_12_11_open", 0x37)):
        e = d.ereignis(f"FN3-6-{feld[0]}-{feld[1]}", f"Geheimtür {feld}", wo=f"Blick auf {feld} (Objektcode 0x6a, F3SEC1), solange `{merker}` = 0",
                       notiz="Schlösser knacken +12 des ersten marschfähigen Helden.")
        st = e.start()
        w = e.wenn(C.flag(merker, False))
        st >> w
        h = e.held("first")
        t, m = e.janein("FN22", args=[h.held])
        e.kette(w.true >> h, t)
        p = e.probe("skill", 48, mod=12, wer="ref", ref=h, knapp=True)
        m.o1 >> p
        e.kette(p.success >> e.text("FN24", args=[h.held]), e.karte(feld[0], feld[1], "tile", hex(kachel)), e.ton(0xAC), e.setze(merker))
        p.fail >> e.text("FN23", args=[h.held, P(h, "er")])
    e = d.ereignis("FN3-6-Wirbel", "Wirbel", wo="Feldwechsel auf (30,25), (11,19) oder (18,22)",
                   notiz="Zufällig (je 50 %) zu einem der beiden anderen Wirbelfelder (Engine vortex_teleport).")
    e.start() >> e.engine("vortex_teleport", "30,25", "11,19", "18,22")
    e = d.ereignis("FN3-6-Täuschung", "Eine vermeintliche Geheimtür", wo="Jedes neue Feld in FINAL3 ohne anderes Ereignis (zuletzt geprüftes Feld)",
                   notiz="2 %; Ja kostet 30 Min. und ist immer eine Täuschung.")
    st = e.start()
    z = e.zufall(2)
    st >> z
    h = e.held("first")
    t, m = e.janein("FN22", args=[h.held])
    e.kette(z.b1 >> h, t)
    m.o1 >> e.minuten(30) >> e.text("FN23", args=[h.held, P(h, "er")])

    for eid, wo, code in (("FN3-7-9-1", "Blick auf die Statue (9,1) oder (8,6) (Objektcode 0x6b)", "FN30"), ("FN3-7-14-6", "Blick auf die Statue (14,6)", "FN25"),
                          ("FN3-7-Statue", "Blick auf eine andere Statue (Objektcode 0x6b)", "FN27"), ("FN3-7-Loch", "Blick auf das Loch (9,29) (Objektcode 0x6c)", "FN31")):
        e = d.ereignis(eid, "Statue" if "Statue" in wo else "Das Loch", wo=wo)
        e.start() >> e.text(code)
    e = d.ereignis("FN3-7-Tür", "Die Doppeltür", wo="Blick auf die Doppeltür (17,3)/(17,4) (Objektcode 0x6d)", notiz="Beide Flügel offen (Kacheln 0x18/0x19).")
    e.kette(e.start(), e.karte(17, 3, "tile", "0x18"), e.karte(17, 4, "tile", "0x19"))
    e = d.ereignis("FN3-7-Wand", "Wände F3WALL9", wo="Blick auf eine Wand F3WALL9 (Objektcode 0x78)",
                   notiz="Kachel je nach Objektzustand 0x36 oder 0x37, ohne Text („Karte ändern“ auf dem auslösenden Feld: wechseln).")
    e.start() >> e.karte("trigger", 0, "toggle", "0x36/0x37")

    e = d.ereignis("FN3-8", "Der Endkampf", wo="Feldwechsel auf (22,8), (24,8), (23,7) oder (23,9), solange `final1_final_fight_won` = 0",
                   notiz="Sonderkampf 0x493 (Kämpfe ab 0x493 werden gesondert behandelt, T6). Sieg: Salamanderstein zurück (falls genommen, `final3_salamander_stone_taken_by_man_in_black`), Ingramosch tritt "
                         "als NPC 2 bei; Boden auf (21,4) (Wand weg), (21,5) und (23,8) (Zwergenstatue weg). Stirbt Ingramosch später, endet das Spiel.")
    st = e.start()
    w = e.wenn(C.flag("final1_final_fight_won", False))
    st >> w
    k = e.kampf(0x493, param=1)
    w.true >> k
    stein = e.wenn(C.flag("final3_salamander_stone_taken_by_man_in_black"))
    k.won >> e.setze("final1_final_fight_won") >> stein
    beitritt = e.npc("join", "ingramosch")
    stein.true >> e.item(279) >> beitritt
    stein.false >> beitritt
    e.kette(beitritt, e.karte(21, 4, "tile", "0x5"), e.karte(21, 5, "tile", "0x1"), e.karte(23, 8, "tile", "0x1"))

    treppe(d, "FN3-9-19-27", "Blick auf die Treppe (19,27) (Objektcode 2)", "FINAL2", 19, 28, 2, "Treppe hinauf")
    e = d.ereignis("FN3-9-31-3", "Die Treppe hinaus", wo="Blick auf die Treppe (31,3) (Objektcode 2)",
                   notiz="Erreichbar erst nach dem Endkampf (die Wand (21,4) ist dann Boden). Wie die Haustür nach dem Sieg (FN1-2): das Outro. "
                         "Port: ist das Spiel schon gewonnen (`game_completed`), führt die Treppe ohne zweites Outro ins Haus.")
    gewonnen = e.wenn(C.flag("game_completed"))
    e.start() >> gewonnen
    gewonnen.true >> e.reise("TJOLMAR", 5, 12, blick=0)
    gewonnen.false >> outro(e)

    e = d.ereignis("FN3-10", "Schreibtische", wo="Blick auf einen Schreibtisch (Modell F3TABLE); Godot übergibt das Feld in tmp_x/tmp_y",
                   notiz="(1,5): Sinnesschärfe +5, Schlösser knacken +15, Giftnadel W6 LE; Geheimfach einmalig (`final3_desk_secret_compartment_opened`). Im Original nicht erreichbar "
                         "(F45): das Original erwartet Objektcode 0x68, die Tische tragen 0x67. Hier lösen die Tische selbst aus (Nutzerentscheidung 21.11.2026).")
    st = e.start()
    abh = e.wenn(C.zaehler("tmp_x", "==", 1), C.zaehler("tmp_y", "==", 11))
    st >> abh
    abh.true >> e.text("FN28")
    fach = e.wenn(C.zaehler("tmp_x", "==", 1), C.zaehler("tmp_y", "==", 5))
    abh.false >> fach
    fach.false >> e.text("FN29")
    offen = e.wenn(C.flag("final3_desk_secret_compartment_opened"))
    fach.true >> offen
    s = e.held("worst", nach=("skill", 13))
    offen.true >> s
    s >> e.text("FN59", args=[s.held])
    h = e.held("first")
    ps = e.probe("skill", 51, mod=5, wer="ref", ref=h, knapp=True)
    e.kette(offen.false >> h, ps)
    ps.fail >> e.text("FN29")
    pk = e.probe("skill", 48, mod=15, wer="ref", ref=h, knapp=True)
    ps.success >> e.text("FN60", args=[h.held, P(h, "er")]) >> pk
    t62, m62 = e.janein("FN62")
    pk.fail >> e.text("FN61", args=[h.held, P(h, "ihn")]) >> e.le("-1W6", ziel="ref", ref=h) >> t62
    pk.success >> t62
    m62.o1 >> e.item(146) >> e.setze("final3_desk_secret_compartment_opened")

    for feld, merker, gruppen in (((23, 29), "final3_fight_23_29_won", [(93, 3, 1)]), ((25, 28), "final3_fight_25_28_won", [(116, 6)]), ((21, 25), "final3_fight_21_25_won", [(115, 2, 1)]), ((4, 29), "final3_fight_4_29_won", [(93, 2)]),
                                  ((27, 21), "final3_fight_27_21_won", [(115, 3, 2), (116, 2)]), ((11, 23), "final3_fight_11_23_won", [(93, 2), (116, 4)]), ((19, 19), "final3_fight_19_19_won", [(115, 2), (16, 2)]),
                                  ((19, 14), "final3_fight_19_14_won", [(17, 1)]), ((8, 12), "final3_fight_8_12_won", [(49, 1)]), ((14, 12), "final3_fight_14_12_won", [(49, 1)]), ((7, 2), "final3_fight_7_2_won", [(46, 1, 2), (57, 2)]),
                                  ((7, 4), "final3_fight_7_4_won", [(46, 1, 2), (57, 2)]), ((13, 1), "final3_fight_13_1_won", [(58, 4), (56, 2, 2)]), ((14, 29), "final3_fight_14_29_won", [(103, 1)])):
        # (14,29): vor dem Kampf wird 0x149 der erste Beuteplatz – das Kult-Dokument (329)
        kampffeld(d, f"FN3-K-{feld[0]}-{feld[1]}", str(feld), merker, gruppen, beute=[329] if feld == (14, 29) else None)

    tueren(d, "FN3-T", "Blick auf eine Tür (Objektcode 1)", [
        ((15, 29), 1, 4, 0x0A), ((19, 24), 2, 4, 0x09), ((23, 23), 3, 4, 0x09), ((10, 23), 4, 6, 0x0A), ((9, 13), 5, 7, 0x09), ((13, 20), 6, 4, 0x0A),
        ((15, 19), 7, 5, 0x09), ((22, 19), 8, 13, 0x0A), ((21, 18), 9, 5, 0x09), ((25, 17), 10, 8, 0x0A), ((12, 1), 11, 1, 0x0A)],
        notiz="Tür 8 braucht die Drachenklaue (328). Kampffeld (14,29): Beute Kult-Dokument (329).")
    return d


DATEIEN = [phextempel, suempfe, binge_gemein, binge2, binge3, binge4, binge5, binge6, binge7, blut1, blut2, blut3, final1, final2, final3]


# SU-7 nach der friedlichen Übergabe der Kugel (A75 modern, G21.1)
HUETTE_VERLASSEN = "Die Hütte ist verlassen. Nur ein paar getrocknete Kräuter hängen noch unter dem Dach."


# Forum C-22b (Nutzerentscheidung 12.12.2026): Hinweise, dass die Amulettteile im Tempel des Namenlosen verfallen
AMULETTTEIL_KALT = "Das Bruchstück ist eiskalt; es scheint an seinen Ort zurückzuwollen."
AMULETTTEIL_WARNUNG = ("Eines der Amulettteile in Eurem Gepäck wird spürbar kälter. Lange werdet Ihr es nicht mehr "
                       "halten können.")
