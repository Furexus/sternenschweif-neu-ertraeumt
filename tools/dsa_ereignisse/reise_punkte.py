"""Punktereignisse der Überlandreise (REISE_EREIGNISSE.md §3, Kreuzungen) und
das Sonderereignis aus dem Zeitgeber (G-Rondra-Priesterin, §3b).

Godot ruft P<n> bei jeder Ankunft an Kreuzung n auf (Verteiler) und,
bei den Dörfern, nach jeder Rückkehr aus einem Gebäude erneut (`game_travel_location_state` = 4).
Ortszustand der Reise: `game_travel_location_state`: 0 unterwegs bzw. neu
angekommen, 4 in einem Gebäude, 6 Ort verlassen; Sonderwerte siehe REISE.md §7.
"""

import json

from bau import Datei, C, REISE, WURZEL, haus_pfad
import gemeinsam as G

DOKU = "docs/regeln/REISE_EREIGNISSE.md §3"
_R = json.load(open(WURZEL / "tools" / "daten" / "reise.json", encoding="utf-8"))
BLOCK = {p["kreuzung"]: p["block"] for p in _R["punktereignisse"]}
ORT = "game_travel_location_state"          # Ortszustand der Reise
BOOT = "game_on_board"         # Bootsfahrt: 0 nein, 1 ja, 0xFF Hafen besucht ohne Abfahrt
HERBERGE, TEMPEL, SCHMIEDE = 0x81, 0x82, 0x83
# Gebäudecode 0x80 + n eines Dorfs (Ort 9–19) -> SUBLOCS[Basis + n - 1] wie in den Städten (ORTE_UND_EREIGNISSE.md 2).
# Die Dörfer belegen SUBLOCS 164–179 der Reihe nach; die Basis je Dorf folgt aus der Zahl seiner Gebäude
# (abgeleitet 28.10.2026, stimmt mit allen 16 Gebäudecodes der Dorfereignisse überein, u. a. Sibra 0x81 = Tempel)
DORF_SUBLOCS = {9: 164, 10: 165, 11: 167, 12: 169, 13: 170, 14: 172, 15: 173, 16: 174, 17: 175, 18: 176, 19: 177}
STEIN, FAELSCHUNG = 279, 252
# Forum D-05 (Nutzerentscheidung 12.12.2026, fest): Spuren des Kampfs der Schwarzmagier mit den Orks an Kreuzung 42
KAMPFSPUREN = ("Am Ufer des Svellt ist das Gras auf einer weiten Fläche niedergetrampelt. Dazwischen liegen verkohlte Flecken, "
               "als hätte hier Feuer aus dem Nichts gebrannt, abgebrochene Pfeile mit groben, schwarzen Federn, wie sie die Orks "
               "benutzen, und ein zersplitterter Stab mit silbernen Beschlägen. An einem Dornbusch flattert ein Fetzen schwarzen "
               "Tuchs, mit seltsamen Schriftzeichen bestickt.")
KAMPFSPUREN_ERKANNT = ("„Das ist Zhayad“, sagt %s und betrachtet die Zeichen genauer, „die Schrift der Schwarzmagier! Solche Roben "
                       "trugen die Magier, die uns den Salamanderstein abgenommen haben. Hier hat es einen Kampf gegeben – und die "
                       "Spuren der Orks führen nach Westen.“")
KAMPFSPUREN_UNBEKANNT = "Was die Zeichen bedeuten, kann keiner von Euch sagen. Die Spuren der Orks führen jedenfalls nach Westen."
KAMPFSPUREN_TAGEBUCH = ("Westlich von Lowangen fanden wir die Spuren eines Kampfes: Orkpfeile, verbrannte Erde und Fetzen schwarzer "
                        "Roben. Die Schwarzmagier, die uns den Salamanderstein abgenommen haben, sind wohl den Orks in die Hände "
                        "gefallen. Die Spuren führen nach Westen.")
# A97 (T-32, Nutzerentscheidung 22.12.2026): der Fluchtkeller der Burgruine an Kreuzung 103, mit dem Armreif (grün, 324, CH +2;
# im Original ohne Fundort)
KELLER_MERKER = "punkt_p103_escape_cellar_found"
KELLER_MOD = 2
KELLER_AP = 15
ARMREIF_GRUEN = 324
KELLER = {
    "erkannt": "{held} geht an den bemoosten Mauern entlang und zählt leise die Schritte. „Solche Burgen hat man hier vor "
               "dreihundert Jahren gebaut“, erklärt {er}, „und jede hatte einen Fluchtkeller, gleich unter der Küche. Die Burgherren "
               "trauten ihren eigenen Leuten nicht.“ Unter Efeu und einer dicken Schicht Laub findet Ihr tatsächlich eine "
               "Steinplatte mit einem rostigen Ring.",
    "truhe": "Zu zweit hebt Ihr die Platte an. Darunter liegt ein niedriges Gewölbe, trocken und kalt, und an der Wand steht eine "
             "kleine Truhe, deren Schloss längst durchgerostet ist. Wer sie hier versteckt hat, ist nie zurückgekommen: Zwischen "
             "zerfallenem Tuch findet Ihr eine Handvoll Dukaten und den Schmuck der letzten Burgherrin. Das meiste ist blind und "
             "zerbrochen, nur ein grüner Armreif schimmert, als hätte sie ihn gestern erst abgelegt.",
    "tagebuch": "In der Burgruine bei Lowangen haben wir den alten Fluchtkeller gefunden. In einer Truhe lagen Dukaten und ein grüner "
                "Armreif der letzten Burgherrin.",
}


def fluchtkeller(e, danach=None):
    """A97 (T-32): solange der Keller nicht gefunden ist, je Ankunft eine Probe Geschichte +2. Liefert den Eingang; alle Wege → danach."""
    mi = G.mehr_inhalt(e, C.flag(KELLER_MERKER, False))
    pr = e.probe("skill", G.GESCHICHTE, mod=KELLER_MOD)
    mi.true >> pr
    ende = e.kette(pr.success >> e.text(eigen=KELLER["erkannt"].format(held=pr.held, er=G._p(pr, "er"))), e.setze(KELLER_MERKER),
                   e.text(eigen=KELLER["truhe"]), e.geld("+2W6*100"), e.item(ARMREIF_GRUEN, held=pr),
                   e.ap(KELLER_AP, ziel="ref", ref=pr), e.minuten(45), e.tagebuch(eigen=KELLER["tagebuch"]))
    if danach is not None:
        for ausgang in (mi.false, pr.fail, ende):
            ausgang >> danach
    return mi


KAMPFSPUREN_MERKER = "punkt_p42_battle_traces_seen"
# A97 (AS-3, Nutzerentscheidung 22.12.2026): wer das Zhayad erkannt hat, kann den Fetzen lesen (Alte Sprachen +4)
ZHAYAD_AP = 15
ZHAYAD_GELESEN = ("{held} löst den Fetzen vom Dornbusch, streicht ihn auf dem Knie glatt und beugt sich darüber. „Das ist kein "
                  "Zierrat“, sagt {er} nach einer Weile. „Das ist eine Anweisung. Sie haben sich ihre Befehle in die Ärmel "
                  "gestickt, damit niemand sie verliert.“ Das meiste ist verbrannt. Nur eine Zeile lässt sich noch entziffern: "
                  "„… bringt den Stein nicht zum Tempel, ehe die Orks …“\nDer Rest ist Asche.")
ZHAYAD_NICHT = ("{held} löst den Fetzen vom Dornbusch und dreht ihn in den Händen, erst richtig herum, dann verkehrt herum. Die Zeichen "
                "zu erkennen ist das eine, sie zu lesen das andere. „Es könnte ein Fluch sein“, meint {er} schließlich. „Oder "
                "eine Waschanleitung.“ Vorsichtshalber hängt {er} den Fetzen zurück an seinen Dornbusch.")
ZHAYAD_TAGEBUCH = ("Auf einem Fetzen Robe der Schwarzmagier stand in Zhayad: „… bringt den Stein nicht zum Tempel, ehe die Orks …“ Mehr war "
                   "nicht zu entziffern. Sie wollen den Salamanderstein also zu einem Tempel bringen.")
# A97 (Z-05): der Geist eines gefallenen Söldners der Schwarzmagier
KAMPFSPUREN_GEIST = [
    "{held} spricht die Formel. Über dem Toten flimmert die Luft, und ein bleicher Mann in zerrissenem Waffenrock richtet "
    "sich auf – ein Söldner, wie die Schwarzmagier sie in ihren Dienst nahmen.",
    "<Wir sollten sie nur bis an den Svellt bringen>, flüstert er. <Die Meister und ihren roten Stein. Dann kamen die Orks, "
    "Dutzende, aus dem Nebel. Die Meister haben Feuer geworfen, aber es waren zu viele. Lebend haben sie sie fortgeschleppt, "
    "nach Westen, in die Berge – und den Stein mit ihnen.> Der Geist deutet auf einen Wurzelstock. <Mein Sold liegt dort. "
    "Nehmt ihn. Ich hätte ihn ohnehin nicht mehr ausgegeben.> Dann ist er fort.",
]
KAMPFSPUREN_GEIST_TAGEBUCH = ("Der Geist eines Söldners am Svellt erzählte uns: Die Orks haben die Schwarzmagier mitsamt dem "
                              "Salamanderstein lebend nach Westen in die Berge verschleppt.")


# A97 (Z-09): Sturm auf dem Svellt
SVELLT_STURM = ("Schwarze Wolken türmen sich über dem Svellt, und mit einem Mal fährt der Sturm über das Wasser. Böen peitschen "
                "die Wellen hoch, das Boot tanzt und schlingert, Gischt schlägt über die Bordwand. Wollt Ihr")
SVELLT_UEBER_BORD = "{held} verliert für einen Augenblick den Halt – und ein Teil des Gepäcks geht über Bord."
SVELLT_VORBEI = "So plötzlich, wie er gekommen ist, zieht der Sturm weiter. Durchnässt und erschöpft rudert Ihr weiter."
SVELLT_ZAUBER = ("{held} stemmt sich gegen den Wind und ruft die Formel in den Sturm. Ein Grollen antwortet aus den Wolken, "
                 "dann legen sich die Böen, als hätte jemand eine Tür geschlossen. Der Svellt glättet sich, und das Boot "
                 "gleitet ruhig dahin.")
SVELLT_AP = 20


# A97 (Z-19): Tauchstelle am morschen Bootssteg (P48)
STEG_GRUND = ("Durch das klare Wasser unter dem Steg seht Ihr einen gesunkenen Kahn auf dem Grund liegen. Unter seiner "
              "Ruderbank klemmt eine kleine, eisenbeschlagene Kiste. Wollt Ihr")


# A97 (T-24, Nutzerentscheidung 18.12.2026): Schwimmen +5, in der Kiste Goldschmuck statt der Laterne, 30 AP für den
# Taucher; misslungen verletzt er sich am Kahn, und sein Proviant verdirbt
STEG_SCHWIMMEN_MOD = 5
STEG_AP = 30
GOLDSCHMUCK = 74
STEG_VERLETZT = ("Mit kräftigen Zügen taucht {held} hinab, doch die Strömung drückt {hero_ihn} gegen den morschen Rumpf des "
                 "Kahns. Splitter reißen die Haut auf, und mit brennenden Lungen kehrt {held} ohne die Kiste an die "
                 "Oberfläche zurück. Beim Herausklettern schwappt Wasser in den Rucksack – der Proviant ist verdorben.")


def steg_beute(e, ref):
    t = e.text(eigen="In der Kiste liegen ein goldenes Schmuckstück und ein Beutel Silbertaler.")
    aus = e.notiz("Fund")
    e.kette(t, e.item(GOLDSCHMUCK, held=ref), e.geld("+3W20*10"), aus)
    return t, aus


def ortsname(gl):
    return "{text:GLOBLTXT.LTX#%d}" % gl


def ankunft(e, ort, gl, bild):
    """(Bild,) Tagebuch beim ersten Erreichen (`game_travel_location_state` = 0). Liefert (eingang, letzter). Das Original setzt danach den
    Ort der Gruppe (Ortsnummer für die Gebäude); im Port nennen die Gebäudeknoten ihr Gebäude selbst, das entfällt."""
    neu = e.wenn(C.zaehler(ORT, "==", 0))
    platz = e.notiz("Dorf %d erreicht" % ort)
    neu.true >> e.tagebuch("A112", args=[ortsname(gl)]) >> platz
    neu.false >> platz
    if bild is None:
        return neu, platz
    b = e.bild("FEATR64.NVF", bild)
    b >> neu
    return b, platz


# A97 (T-16, Nutzerentscheidung 18.12.2026): Beim ersten Besuch feiern die Elfen von Aumond ein Fest. Alle tanzen mit (Tanzen,
# ein Held genügt: Wirselkraut und 10 Pfeile, 5 AP). Wer ein Instrument dabeihat, darf nach einer Warnung in die Zaubermusik
# einstimmen: Musizieren +8; gelingt es, CH +1 auf Dauer und 15 AP. Das Fest dauert zwei Stunden.
AUMOND_FEST = "aumond_festival_attended"
REIGENKETTE = 406                # GE +1 am Hals (Nutzerentscheidung 22.12.2026)
INSTRUMENTE = [37, 46, 95]       # Harfe, Flöte, Laute
AUMOND = {
    "fest": "Schon von Weitem hört Ihr Musik zwischen den Bäumen: helle Flöten, das Zupfen von Saiten und Stimmen, die in "
            "einer fremden, fließenden Sprache singen. Auf einer Lichtung inmitten des Dorfes brennt ein Feuer, und um "
            "es herum tanzen die Elfen von Aumond – barfuß, mit Blüten im Haar, so leicht, als berührten sie kaum den "
            "Boden. Kaum habt Ihr den Rand der Lichtung erreicht, lösen sich zwei junge Elfen aus dem Reigen, nehmen Euch "
            "lachend an den Händen und ziehen Euch mitten hinein. Hier, so scheint es, schaut niemand nur zu.",
    "tanz_gut": "Anfangs stolpert Ihr mehr, als Ihr tanzt, doch {held} findet schnell in den Rhythmus. Bald dreht sich "
                "{held} mit den Elfen im Kreis, als hätte {hero_er} nie etwas anderes getan, und die Tänzer weichen "
                "anerkennend zurück, um Platz zu machen. Als die Musik verklingt, tritt eine ältere Elfin zu {held}, "
                "lächelt und drückt {hero_ihm} ein Bündel Pfeile und ein Sträußchen Wirselkraut in die Hand. „Wer so "
                "tanzt, ist bei uns kein Fremder mehr.“",
    "kette": "Eine der beiden jungen Elfen, die Euch in den Kreis gezogen haben, streift sich eine feine silberne Kette vom "
             "Hals und legt sie {held} um. „Trag sie, solange deine Füße den Reigen kennen“, sagt sie und lacht. „Sie "
             "vergisst keinen Schritt.“",
    "tanz_schlecht": "Ihr gebt Euch redlich Mühe, aber Eure Füße wollen einfach nicht so, wie die Musik es verlangt. "
                     "Ihr tretet Euren Tanzpartnern auf die Zehen, verliert den Takt und landet einmal beinahe im Feuer. "
                     "Die Elfen nehmen es mit freundlichem Gelächter – und Ihr seid insgeheim froh, als der Tanz vorüber ist.",
    "musik": "Dann wird es still auf der Lichtung. Ein alter Elf mit silbernem Haar setzt sich ans Feuer, legt eine "
             "schlanke Harfe auf seine Knie und beginnt zu spielen. Es ist eine Musik, wie Ihr sie nie gehört habt: "
             "Töne, die sich umeinander winden wie Ranken, die einander folgen und wieder verlieren, Harmonien, die "
             "eigentlich nicht zusammenpassen dürften und es doch tun. Die Luft über dem Feuer scheint zu flimmern, und "
             "für einen Augenblick meint Ihr, die Bäume ringsum lauschten mit. Nacheinander stimmen andere Elfen ein. "
             "Der Alte blickt auf, sieht Euch an und nickt Euch einladend zu. Wollt Ihr",
    "mitspielen": "mit Eurem Instrument in das Lied einstimmen?",
    "zuhoeren": "lieber nur zuhören?",
    "warnung": "Eine junge Elfin neben Euch legt Euch die Hand auf den Arm. „Überlegt es Euch gut“, flüstert sie. „Das ist "
               "kein Tanzlied. Es ist ein altes Lied, eines aus der Zeit, als unser Volk noch die Sterne besang. Selbst "
               "viele von uns wagen nicht, darin mitzuspielen – die Melodie ändert sich mit jedem Atemzug, und wer nur einen "
               "falschen Ton spielt, zerreißt es.“ Wollt Ihr es wirklich wagen?",
    "wer": "Wer von Euch soll spielen?",
    "musik_gut": "{held} schließt die Augen und lauscht. Erst zögernd, dann immer sicherer fügen sich die eigenen Töne "
                 "in das Geflecht der Elfenmusik, folgen ihren Windungen, finden einen Platz zwischen den fremden "
                 "Harmonien. Irgendwann weiß {held} nicht mehr, wer eigentlich spielt – das Lied scheint sich selbst "
                 "zu spielen, und {held} ist nur ein Teil davon. Als der letzte Ton verklingt, ist es lange still. Dann "
                 "steht der alte Elf auf, verneigt sich tief vor {held} und berührt {hero_ihn} sacht an der Stirn. Etwas von "
                 "dem Lied bleibt in {held} zurück: ein Leuchten in den Augen, eine neue Leichtigkeit in Stimme und "
                 "Haltung, die auch andere spüren werden.",
    "musik_schlecht": "{held} setzt an und spielt – doch schon nach wenigen Takten verliert {hero_er} den Faden. Die "
                      "Melodie springt, wo {held} sie nicht erwartet, ein Ton fällt quer, und das zarte Gewebe der Musik "
                      "reißt. Der alte Elf hält inne, sieht {held} einen Augenblick lang ernst an und beginnt dann, ohne ein "
                      "Wort, das Lied von Neuem. Niemand macht Euch einen Vorwurf, doch {held} legt das Instrument beschämt "
                      "beiseite und hört lieber zu.",
    "ende": "Noch lange sitzt Ihr mit den Elfen am Feuer, trinkt süßen Beerenwein und lauscht ihren Liedern. Als "
            "Ihr Euch am Ende verabschiedet, ist Euch, als wäret Ihr viel länger hier gewesen als nur zwei Stunden.",
    "tagebuch": "In Aumond haben wir mit den Elfen gefeiert und getanzt. Ihre Musik war das Seltsamste und Schönste, das wir "
                "je gehört haben.",
}


def aumond_fest(e, nach, weiter):
    """A97 (T-16): das Fest beim ersten Besuch in Aumond zwischen Ankunft und Begrüßungstext (E16)"""
    mehr = G.mehr_inhalt(e, C.flag(AUMOND_FEST, False))
    nach >> mehr
    mehr.false >> weiter
    tanz = e.probe("skill", G.TANZEN, wer="all", regel="any")
    e.kette(mehr.true, e.setze(AUMOND_FEST), e.text(eigen=AUMOND["fest"]), tanz)
    h = tanz.held
    er, ihm = f"{{hero:{tanz.id}:er}}", f"{{hero:{tanz.id}:ihm}}"
    musik = e.text(eigen=AUMOND["musik"])
    tanz_ap = e.ap(5, ziel="ref", ref=tanz)
    e.kette(tanz.success, e.text(eigen=AUMOND["tanz_gut"].format(held=h, hero_er=er, hero_ihm=ihm)), e.item(61, held=tanz),
            e.item(10, 10, held=tanz), e.text(eigen=AUMOND["kette"].format(held=h)), G.fund(e, REIGENKETTE, tanz_ap, held=tanz))
    tanz_ap >> musik
    e.kette(tanz.fail, e.text(eigen=AUMOND["tanz_schlecht"]), musik)
    ende = e.text(eigen=AUMOND["ende"])
    e.kette(ende, e.minuten(120), e.tagebuch(eigen=AUMOND["tagebuch"]), weiter)
    m = e.mc(("=" + AUMOND["mitspielen"], [C.item_eins(*INSTRUMENTE)]), "=" + AUMOND["zuhoeren"])
    musik >> m
    m.o2 >> ende
    ja = e.mc("=Ja", "=Nein")
    m.o1 >> e.text(eigen=AUMOND["warnung"]) >> ja
    ja.o2 >> ende
    s = e.held("choose", traegt={"items": INSTRUMENTE})
    p = e.probe("skill", G.MUSIZIEREN, mod=8, wer="ref", ref=s)
    e.kette(ja.o1, e.text(eigen=AUMOND["wer"]), s, p)
    er, ihn = f"{{hero:{s.id}:er}}", f"{{hero:{s.id}:ihn}}"
    e.kette(p.success, e.text(eigen=AUMOND["musik_gut"].format(held=s.held, hero_ihn=ihn)),
            e.wert_aendern("attribute", "charisma", "+1", ziel="ref", ref=s), e.ap(15, ziel="ref", ref=s), ende)
    e.kette(p.fail, e.text(eigen=AUMOND["musik_schlecht"].format(held=s.held, hero_er=er)), ende)


def verlassen(e, ort):
    """Ort verlassen: `game_travel_location_state` := 6, vorigen Ort merken, aktuellen löschen."""
    z = e.zaehler(ORT, 6, op="set")
    z >> e.engine("leave_place", ort)
    return z


def gebaeude_pfad(ort, code):
    """Gebäude-Ressource zum Gebäudecode eines Dorfs."""
    return haus_pfad(DORF_SUBLOCS[ort] + (code & 0x7F) - 1)


def gebaeude(e, ort, code):
    """Gebäude betreten: `game_travel_location_state` := 4, das Spiel wechselt ins Gebäude; danach ruft die Reise das Ereignis erneut auf."""
    z = e.zaehler(ORT, 4, op="set")
    z >> e.haus(gebaeude_pfad(ort, code))
    return z


def dorf(e, ort, gl, bild, intro, rueck, optionen, herberge_vorher=None):
    """Dorf mit Gebäuden. optionen = [(kürzel, Gebäudecode oder None = Ort verlassen), …]. herberge_vorher(e, hinein, zurueck)
    liefert den Eingang eines Zwischenschritts vor der Herberge (hinein = Herberge betreten, zurueck = Ortsmenü)."""
    st = e.start()
    ein, platz = ankunft(e, ort, gl, bild)
    st >> ein
    zurueck = e.wenn(C.zaehler(ORT, "==", 4))
    platz >> zurueck
    m = e.mc(*[c for c, _ in optionen])
    t_rueck = e.text(rueck)
    zurueck.true >> t_rueck >> m
    zurueck.false >> e.text(intro) >> m
    for i, (_, code) in enumerate(optionen, 1):
        ziel = gebaeude(e, ort, code) if code is not None else verlassen(e, ort)
        if code == HERBERGE and herberge_vorher is not None:
            ziel = herberge_vorher(e, ziel, t_rueck)
        m.port(f"o{i}") >> ziel


def nordhag_raeuber(e, hinein, zurueck):
    """A97 (F-2, Nutzerentscheidung 18.12.2026): beim ersten Betreten der Herberge von Nordhag (und solange die Waffen
    dort liegen) die Räuber des Wirts (`eigen.Nordhag`), danach zurück ins Ortsmenü."""
    mi = G.mehr_inhalt(e)
    mi.false >> hinein
    w = e.wenn(C.flag("reise_nordhag_inn_robbed", False), C.flag("reise_nordhag_weapons_left"), oder=True)
    mi.true >> w
    w.false >> hinein
    w.true >> e.sprung("Nordhag", datei=("reise_eigene.devt", "eigen"), zurueck=True) >> zurueck
    return mi


def hafen(e, ort, gl, intro, rueck, opts, hafen_bild, hafen_text, ziele, zurueck_opt, wartezeit=0, immer=False):
    """Ort mit Herberge und Bootsanleger (Svellmia, Hilvalla, Norhus).
    opts = (Herberge, Hafen, zu Fuß weiter); ziele = [(kürzel, preis_heller, route), …].
    Nach „zurück“ oder zu wenig Geld fällt der Anleger weg, nicht aber nach der Herberge; immer = er bleibt stets zur Wahl."""
    st = e.start()
    ein, platz = ankunft(e, ort, gl, None)
    st >> ein
    b = e.bild("FEATR64.NVF", 0)
    besucht = e.wenn(C.zaehler(ORT, "==", 4), C.zaehler(BOOT, "==", 0xFF), oder=True)
    e.kette(platz, b, besucht)
    m_voll = e.mc(*opts)
    m_kurz = None if immer else e.mc(opts[0], opts[2])
    t_rueck = e.text(rueck)
    if immer:
        besucht.true >> t_rueck >> m_voll
    else:
        ohne = e.wenn(C.zaehler(BOOT, "==", 0xFF))
        besucht.true >> t_rueck >> ohne
        ohne.true >> m_kurz
        ohne.false >> m_voll
    besucht.false >> e.text(intro) >> m_voll
    for m in ((m_voll,) if immer else (m_voll, m_kurz)):
        m.o1 >> gebaeude(e, ort, HERBERGE)
    weg = e.zaehler(ORT, 0, op="set")
    e.kette(weg, e.zaehler(BOOT, 0, op="set"), verlassen(e, ort))
    m_voll.o3 >> weg
    if m_kurz:
        m_kurz.o2 >> weg
    t = e.text(hafen_text, bild=hafen_bild)
    m_voll.o2 >> t
    mh = e.mc(*[z[0] for z in ziele], zurueck_opt)
    t >> mh
    nicht = e.zaehler(BOOT, 0xFF, op="set")
    nicht >> t_rueck
    mh.port(f"o{len(ziele) + 1}") >> nicht
    for i, (code, preis, route) in enumerate(ziele, 1):
        g = e.wenn(C.geld(">=", preis))
        mh.port(f"o{i}") >> g
        g.false >> e.text("E55") >> nicht
        kette = [e.engine("boat_route", *route), e.geld(-preis), e.zaehler(BOOT, 1, op="set")]
        if wartezeit:
            kette.append(e.stunden(wartezeit))
        kette += [e.zaehler(ORT, 4, op="set"), e.tagebuch("A116", args=[ortsname(gl)])]
        g.true >> kette[0]
        e.kette(*kette)


def umkehr(e, *route):
    """Umkehr mit neuer Route (Route gelöscht, neue Route)."""
    r = e.engine("set_route", *route)
    r >> e.umkehren()
    return r


def gefangennahme(e, hauptmann, erster_marsch, bild_hauptmann):
    """Von Orks umzingelt (P66, P187): beide Wahlen enden in der Gefangennahme (Blutzinnen Ebene 2)."""
    st = e.start()
    t11 = e.text("E11")
    m = e.mc("E12", "E13")
    e.kette(st, e.text("E9", bild=("FEAT80.NVF", 8)), e.text("E10", args=[f"{{text:POINT.LTX#{hauptmann}}}"], bild=("FEATR64.NVF", bild_hauptmann)), t11, m)
    marsch = e.text(f"E{erster_marsch}", "E20", "E21", "E22")
    m.o2 >> e.text("E14") >> marsch
    m.o1 >> e.text("E15", "E16", "E17", "E18") >> marsch
    e.kette(marsch, e.tagebuch("A108"), e.zaehler(ORT, 0xFE, op="set"))


def altsvellt(e):
    """Die Altsvelltsümpfe – dasselbe Ereignis für die Kreuzungen 44, 45, 97, 119, 132, 133, 134."""
    e.block = "POINT1.LTX"
    st = e.start()
    drin = e.wenn(C.flag("punkt_in_altsvellt_swamp"))
    st >> drin

    def spenden(frage, danach):
        """Spendenschleife: Held wählen, Silberstücke eingeben, Geburtsgott +s (bzw. ganzes Geld). Ende → danach."""
        t, m = e.janein(frage)
        m.o2 >> danach
        wer = e.text("E37")
        m.o1 >> wer
        h = e.held("choose")
        wer >> h
        noch = e.text("E39")
        m2 = e.mc("=Ja", "=Nein")
        noch >> m2
        m2.o1 >> wer
        m2.o2 >> danach
        pleite = e.wenn(C.geld("<=", 0))
        h >> pleite
        pleite.true >> e.text("E36") >> noch
        z = e.zahl("tmp_spende", "E38", min=0, args=[h.held, f"{{god:{h.id}}}", "{money}"])
        pleite.false >> z
        z.cancelled >> noch
        alles = e.wenn(C.zaehler("tmp_spende", ">=", "money/10"))
        z >> alles
        alles.true >> e.text("A135") >> e.gott("birth", "+money/10*2", ziel="ref", ref=h) >> e.geld("=0") >> danach
        alles.false >> e.gott("birth", "+tmp_spende", ziel="ref", ref=h) >> e.geld("-tmp_spende*10") >> noch
        return t

    # Betreten
    t28 = e.text("E28", bild=("FEATR64.NVF", 3))
    drin.false >> t28
    m = e.mc("E34", "E35")
    t28 >> m
    tb = e.tagebuch("A124")
    opfer = e.wenn(C.flag("punkt_altsvellt_swamp_crossed_once", False))
    m.o1 >> e.setze("punkt_in_altsvellt_swamp") >> opfer
    opfer.false >> tb
    opfer.true >> spenden("E33", tb)
    # Verlassen
    t29 = e.text("E29", bild=("FEATR64.NVF", 4))
    drin.true >> t29
    ende = e.zustand("paralysis", chance=2)
    e.kette(ende, e.setze("punkt_altsvellt_swamp_crossed_once"), e.setze("punkt_in_altsvellt_swamp", False), e.tagebuch("A125"))
    opfer2 = e.wenn(C.flag("punkt_altsvellt_swamp_crossed_once", False))
    t29 >> opfer2
    opfer2.false >> ende
    opfer2.true >> spenden("E40", ende)


def schwarzmagier(e, flucht_route, verloren_merkt):
    """Die Schwarzmagier fordern den Salamanderstein (P41 b, P100). Zwischensequenz (SEQUENCE.LTX 30–37)."""
    # Zwischensequenz (CutscenePlayer, SMAGIER.BOB): die Schwarzmagier sprechen SMAG1–3 (SPEECH 218–220) zu SEQ30–32;
    # nach der Wahl antwortet der erste Held mit SMAGRM/RF (224–227), die Magier mit SMAG4/5 (221/222) zu SEQ36/37
    # (Varianten 1 und 2, Abspielliste 1 bzw. 2 der BOB)
    seq = e._neu("media", kind="cutscene", file="black_mages", index=0)
    m = e.mc("SEQ34", "SEQ35")
    # Hinweis (Forum B-47, Nutzerentscheidung 12.12.2026): wer verweigert, kämpft gegen zwanzig Gegner
    e.kette(seq, e.text(eigen=SCHWARZMAGIER_WARNUNG), e.tagebuch(eigen=SCHWARZMAGIER_TAGEBUCH), m)

    def beide_weg(danach=None):
        w1 = e.item_weg(STEIN, "all")
        w2 = e.item_weg(FAELSCHUNG, "all")
        w1 >> w2
        w1.not_found >> w2
        if danach is not None:
            w2 >> danach
            w2.not_found >> danach
        return w1

    # verweigert: Kampf
    k = e.kampf(41, param=1)
    m.o2 >> e._neu("media", kind="cutscene", file="black_mages", index=2) >> k
    k.fled >> umkehr(e, *flucht_route)
    k.lost >> beide_weg(e.setze("game_salamander_stone_with_black_mages") if verloren_merkt else None)
    # herausgegeben
    echt = e.wenn(C.item(STEIN))
    m.o1 >> e._neu("media", kind="cutscene", file="black_mages", index=1) >> echt
    echt.false >> e.text("E60") >> e.item_weg(FAELSCHUNG, 1)
    echt.true >> e.text("E59") >> beide_weg(e.setze("game_salamander_stone_with_black_mages"))
    return seq


def datei():
    d = Datei("reise_punkte", "static", kuerzel=REISE, prefix="punkt", doku=DOKU)

    def ev(n, titel, wo, notiz=""):
        return d.ereignis(f"P{n}", titel, block=BLOCK.get(n), wo=wo, notiz=notiz)

    # ------------------------------------------------------------------ P7/P9 Heerlager
    for n in (7, 9):
        e = ev(n, "Das orkische Heerlager vor Lowangen", f"Kreuzung {n} (gleiches Ereignis für 7 und 9), bei jeder Ankunft",
               "NPC-Begleiter = erster NPC der Gruppe, marschfähig, nicht Kennung 5 oder 6. "
               "Umkehren: neue Route zurück (Engine-Funktion route_back). "
               "Kampf: jeder Held 50 LE, bis keiner mehr lebt – Spielende.")
        st = e.start()
        t0 = e.text("E0", bild=("FEAT80.NVF", 2))
        m0 = e.mc("E1", "E2")
        e.kette(st, t0, m0)
        zurueck = e.tagebuch("A105")
        zurueck >> e.engine("route_back") >> e.umkehren()
        m0.o1 >> zurueck
        npc = e.held("first", nur_npc=True)
        # A77 modern (Forum B-03, Nutzerentscheidung 12.12.2026): vor dem Weitergehen sagen, was die Orks nehmen werden
        warnen = e.wenn(C.regel("orc_camp_no_warning", False))
        m0.o2 >> warnen
        warnen.false >> npc
        tw = e.text(eigen=ORKS_WARNUNG)
        mw = e.mc("=Umdrehen", "=Weitergehen")
        e.kette(warnen.true, tw, mw)
        mw.o1 >> zurueck
        mw.o2 >> npc
        t3 = e.text("E3")
        npc.none >> t3
        t87, m87 = e.janein("E87", args=[npc.held, f"{{hero:{npc.id}:seinem}}"])
        npc >> t87
        m87.o1 >> zurueck
        m87.o2 >> e.npc("hero_leave", ref=npc) >> t3
        m3 = e.mc("E4", "E5", "E6")
        t3 >> m3
        m3.o3 >> zurueck
        t8 = e.text("E8", bild=("FEAT80.NVF", 3))
        m3.o1 >> t8
        m3.o2 >> e.text("E7") >> t8
        m8 = e.mc("E9", "E10")
        t8 >> m8
        gepaeck, gep_offen = G.orks_gepaeck(e)
        m8.o1 >> gepaeck
        t11 = e.text("E11")
        m8.o2 >> t11
        m11 = e.mc("E12", "E13", "E14")
        t11 >> m11
        m11.o1 >> e.text("E15") >> e.le(-50) >> e.zaehler(ORT, 1, op="set") >> e.ende(spielende=True)
        abnehmen_zurueck, ab_offen = G.orks_gepaeck(e)
        m11.o2 >> abnehmen_zurueck
        for a in ab_offen:
            a >> zurueck
        m11.o3 >> gepaeck
        for a in gep_offen:
            a >> e.tagebuch("A106") >> e.engine("route_ends_here")

    # ------------------------------------------------------------------ P17/P18 Rorkvell
    for n in ((17), (18)):
        e = ev(n, "Rorkvell ist besetzt", f"Kreuzung {n}, bei jeder Ankunft",
               "Original-Fehler, hier behoben (F69): der Text sagt „nur der Weg zurück“, eine geplante Route läuft aber durch Rorkvell "
               "weiter. Hier endet sie in Rorkvell, die Weiterreise ist in jede Richtung frei.")
        e.kette(e.start(), e.text("E56", bild=("FEATR64.NVF", 32)), e.tagebuch("A107"), e.engine("route_ends_here"))

    # ------------------------------------------------------------------ P21 Aumond
    e = ev(21, "Das Elfendorf Aumond", "Kreuzung 21, bei jeder Ankunft",
           "Ort 8 wird beim Verlassen nicht zurückgesetzt (anders als die übrigen Orte).")
    st = e.start()
    ein, platz = ankunft(e, 8, 363, 29)
    st >> ein
    m = e.mc("E17", "E18")
    t16 = e.text("E16")
    e.kette(t16, m)
    m.o1 >> e.dialog(110) >> e.minuten(30)
    aumond_fest(e, platz, t16)

    # ------------------------------------------------------------------ Dörfer
    dorf(ev(22, "Hillhaus", "Kreuzung 22, bei jeder Ankunft und nach jeder Rückkehr aus einem Gebäude"),
         9, 364, 0, "E19", "E22", [("E20", HERBERGE), ("E21", None)])
    dorf(ev(23, "Neulowangen", "Kreuzung 23, bei jeder Ankunft und nach jeder Rückkehr aus einem Gebäude"),
         10, 365, 0, "E23", "E27", [("E24", TEMPEL), ("E25", HERBERGE), ("E26", None)])
    dorf(ev(24, "Reichsend", "Kreuzung 24, bei jeder Ankunft und nach jeder Rückkehr aus einem Gebäude"),
         11, 366, 0, "E28", "E32", [("E29", TEMPEL), ("E30", HERBERGE), ("E31", None)])
    dorf(ev(25, "Nordhag", "Kreuzung 25, bei jeder Ankunft und nach jeder Rückkehr aus einem Gebäude"),
         12, 367, 0, "E33", "E36", [("E34", HERBERGE), ("E35", None)], herberge_vorher=nordhag_raeuber)
    dorf(ev(26, "Yrramis", "Kreuzung 26, bei jeder Ankunft und nach jeder Rückkehr aus einem Gebäude"),
         13, 368, 0, "E37", "E41", [("E38", TEMPEL), ("E39", HERBERGE), ("E40", None)])
    dorf(ev(27, "Arsingen", "Kreuzung 27, bei jeder Ankunft und nach jeder Rückkehr aus einem Gebäude"),
         14, 369, 0, "E42", "E45", [("E43", HERBERGE), ("E44", None)])
    dorf(ev(29, "Sibra – der Tsatempel", "Kreuzung 29, bei jeder Ankunft und nach jeder Rückkehr aus einem Gebäude",
            "„den Tempel betreten“ setzt Gebäudecode 0x81 – in Sibra ist das der Tempel (SUBLOCS 174, ortsabhängige Belegung)."),
         16, 371, 31, "E57", "E60", [("E58", 0x81), ("E59", None)])
    dorf(ev(32, "Hiltorp", "Kreuzung 32, bei jeder Ankunft und nach jeder Rückkehr aus einem Gebäude"),
         19, 374, 30, "E78", "E83", [("E79", TEMPEL), ("E80", HERBERGE), ("E81", SCHMIEDE), ("E82", None)])

    # ------------------------------------------------------------------ Häfen
    hafen(ev(28, "Svellmia – Herberge und Flusshafen", "Kreuzung 28, bei jeder Ankunft und nach jeder Rückkehr aus der Herberge",
             "Zu wenig Geld oder „zurück“: `game_on_board` := 0xFF, zurück ins Ortsmenü (die gelöschte Route bleibt leer)."),
          15, 370, "E46", "E56", ("E47", "E48", "E49"), ("FEAT80.NVF", 4), "E50",
          [("E51", 900, (28, 196, 197, 16)), ("E52", 1200, (28, 196, 197, 16, 30)), ("E53", 1500, (28, 196, 197, 16, 30, 31))], "E54", wartezeit=4)
    hafen(ev(30, "Hilvalla – Herberge und Fährstation", "Kreuzung 30, bei jeder Ankunft und nach jeder Rückkehr aus der Herberge"),
          17, 372, "E61", "E69", ("E62", "E63", "E64"), ("FEATR64.NVF", 1), "E65",
          [("E66", 500, (30, 31)), ("E67", 300, (30, 16))], "E68", immer=True)
    hafen(ev(31, "Norhus – Herberge und Schiffer", "Kreuzung 31, bei jeder Ankunft und nach jeder Rückkehr aus der Herberge",
             "Die Bootsfahrt führt an Hilvalla vorbei bis Tiefhusen."),
          18, 373, "E70", "E77", ("E71", "E72", "E73"), ("FEAT80.NVF", 5), "E74",
          [("E75", 600, (31, 30, 16))], "E76")

    # ------------------------------------------------------------------ leere Kreuzungen
    for n in ((39), (40), (104), (117), (128), (185), (198)):
        e = ev(n, "(leer)", f"Kreuzung {n}", "Für diese Kreuzung gibt es kein Ereignis.")
        e.start() >> e.notiz("Original: leere Ereignisfunktion.")

    # ------------------------------------------------------------------ P41 / P100 Salamanderstein
    e = ev(41, "Antharons Rat / die Schwarzmagier fordern den Salamanderstein", "Kreuzung 41, bei jeder Ankunft",
           "a) Antharon = erster NPC-Begleiter, der Antharon ist (Vermutung). Die Zwischensequenz (SMAGIER.BOB, SEQUENCE.LTX 30–37, Sprache SPEECH 218–227) läuft im "
           "CutscenePlayer: Forderung (SEQ30–32), Wahl SEQ34/35, Antwort und SEQ36 bzw. SEQ37 (docs/regeln/ZWISCHENSEQUENZEN.md).")
    st = e.start()
    stein = e.wenn(C.item_eins(STEIN, FAELSCHUNG), C.flag("game_left_through_order_castle_tunnel"), C.flag("game_salamander_stone_with_black_mages", False), C.flag("game_salamander_stone_lost"))
    st >> stein
    stein.true >> schwarzmagier(e, (41, 103), verloren_merkt=True)
    rat = e.wenn(C.npc("antharon"))
    stein.false >> rat
    rat.true >> e.text("E3", bild=("FEATR64.NVF", 2))

    e = ev(100, "Die Schwarzmagier fordern den Salamanderstein", "Kreuzung 100, bei jeder Ankunft",
           "Wie P41 b). Original-Fehler, hier behoben (F67): verloren → beide Steine weg, `game_salamander_stone_with_black_mages` bleibt aber 0 (anders als P41); hier wie P41.")
    st = e.start()
    stein = e.wenn(C.item_eins(STEIN, FAELSCHUNG), C.flag("game_left_through_order_castle_tunnel"), C.flag("game_salamander_stone_with_black_mages", False), C.flag("game_salamander_stone_lost"))
    st >> stein
    stein.true >> schwarzmagier(e, (100, 103), verloren_merkt=True)

    e = ev(42, "Spuren eines Kampfes am Svellt", "Kreuzung 42, einmalig (Port)",
           "Eigenes Ereignis (Forum D-05, Nutzerentscheidung 12.12.2026, ohne Schalter): nur wenn die Schwarzmagier den Stein haben "
           "(`game_salamander_stone_with_black_mages` = 1). Verdeckte Magiekunde-Probe aller Helden: wer sie besteht, erkennt die "
           "Zhayad-Schrift; Tagebuch nur dann.")
    st = e.start()
    w = e.wenn(C.zaehler("game_salamander_stone_with_black_mages", "==", 1), C.flag(KAMPFSPUREN_MERKER, False))
    st >> w
    p = e.probe("skill", 39, wer="all", regel="any")
    e.kette(w.true, e.setze(KAMPFSPUREN_MERKER), e.text(eigen=KAMPFSPUREN), p)
    # A97 (Z-05): danach mit Nekropathia einen der Gefallenen befragen
    geist = G.mehr_inhalt(e, G.zauber_kann(G.NEKROPATHIA))
    lesen = G.mehr_inhalt(e)
    e.kette(p.success, e.text(eigen=KAMPFSPUREN_ERKANNT % p.held), e.tagebuch(eigen=KAMPFSPUREN_TAGEBUCH), lesen)
    lesen.false >> geist
    zh = e.probe("skill", 33, mod=4)
    namen = dict(held=zh.held, er=G._p(zh, "er"))
    lesen.true >> zh
    e.kette(zh.success, e.text(eigen=ZHAYAD_GELESEN.format(**namen)), e.tagebuch(eigen=ZHAYAD_TAGEBUCH),
            e.ap(ZHAYAD_AP, ziel="ref", ref=zh), geist)
    zh.fail >> e.text(eigen=ZHAYAD_NICHT.format(**namen)) >> geist
    p.fail >> e.text(eigen=KAMPFSPUREN_UNBEKANNT) >> geist
    frage = e.text(eigen="Zwischen den Büschen liegt ein Gefallener, halb von Erde bedeckt. Wollt Ihr")
    m = e.mc("=mit Nekropathia den Toten befragen?", "=weiterziehen?")
    geist.true >> frage >> m
    ein, _, gut, _ = G.tote_befragen(e, frage, KAMPFSPUREN_GEIST, "punkt_p42_ghost_called")
    m.o1 >> ein
    e.kette(gut, e.tagebuch(eigen=KAMPFSPUREN_GEIST_TAGEBUCH), e.geld("+1W6*100"))

    # ------------------------------------------------------------------ Altsvelltsümpfe
    for n in (44, 45, 97, 119, 132, 133, 134):
        e = ev(n, "Die Altsvelltsümpfe", f"Kreuzung {n} (dasselbe Ereignis für 44, 45, 97, 119, 132, 133, 134; Texte aus POINT1.LTX)",
               "Auch vom Routenlauf aufgerufen, wenn eine geplante Route durch die Kreuzung führt. `punkt_in_altsvellt_swamp`: 0 vor, 1 im Sumpf; `punkt_altsvellt_swamp_crossed_once` = schon einmal durchquert. "
               "Beim Verlassen erscheint A135 im Original bei einer Spende unter dem Gesamtgeld (vertauscht, Fehler) – hier wie beim Betreten.")
        altsvellt(e)

    # ------------------------------------------------------------------ einzelne Kreuzungen
    e = ev(48, "Der morsche Bootssteg am Svelltufer", "Kreuzung 48, bei jeder Ankunft zu Fuß (`game_on_board` = 0)")
    st = e.start()
    w = e.wenn(C.zaehler(BOOT, "==", 0))
    st >> w
    um = umkehr(e, 48, 177)
    # A97 (Z-19): unter dem Steg liegt ein gesunkener Kahn mit einer Kiste
    w.true >> e.text("E6", bild=("FEATR64.NVF", 5)) >> G.tauchstelle(e, STEG_GRUND, "punkt_p48_dive_done", steg_beute, um,
                                                                             mod=STEG_SCHWIMMEN_MOD, ap=STEG_AP, verletzt=STEG_VERLETZT)

    e = ev(65, "Etwas bewegt sich in der Ferne", "Kreuzung 65, bei jeder Ankunft")
    e.start() >> e.text("E8", bild=("FEATR64.NVF", 7))

    e = ev(66, "Von Orks umzingelt", "Kreuzung 66, bei jeder Ankunft",
           "Beide Wahlen enden gleich, es gibt keinen echten Kampf: Gefangennahme (`game_travel_location_state` := 0xFE), die Reise bringt die Gruppe ins Gefängnis der Blutzinnen (Ebene 2).")
    gefangennahme(e, 57, 19, 8)

    e = ev(187, "Von Orks umzingelt (zweite Stelle)", "Kreuzung 187, bei jeder Ankunft (Textblock POINT.LTX)",
           "Eigene Kopie von P66: Hauptmann E58 statt E57, erster Marschtext E1 statt E19.")
    gefangennahme(e, 58, 1, 23)

    pfeile(ev(83, "Die Pfeile der Elfen", "Kreuzung 83, bei jeder Ankunft – läuft in Echtzeit (alle 80 Takte ≈ 4,4 s die nächste Stufe)",
              "Bild↑ oder Mausklick öffnet zwischen den Stufen das Menü. Opfer: Stufen 2–4 der Held mit dem niedrigsten CH (nicht marschfähig: zufällig), Stufe 5 der schlechteste in Verstecken."))

    artherion(ev(87, "Artherion, der Elf", "Kreuzung 87, bei jeder Ankunft; Erstbegegnung nur mit Hinweis aus Gashok",
                 "Original-Fehler, hier behoben (F66): ① Artherion verbrennt sich, das Original setzt dabei auch `gashok_deregorn_state` := 0xFF (Deregorn in Gashok tot: "
                 "kein Bannstrahler-Ritual, sein Haus ohne Kampf zu durchsuchen). Danach erscheint E54 statt des Aschetexts E56. Hier bleibt Deregorn "
                 "unberührt, die Lichtung zeigt den Aschehaufen E56."))

    e = ev(103, "Die Burgruine am Ende des Geheimgangs", "Kreuzung 103, bei jeder Ankunft",
           "Mit Schlüssel: `game_travel_location_state` := 0xFB – durch den Geheimgang zurück nach Lowangen, Feld (29,4), Blick Süd (REISE.md §7).")
    st = e.start()
    b = e.bild("FEATR64.NVF", 11)
    schon = e.wenn(C.flag("game_left_through_order_castle_tunnel"))
    erst = e.wenn(C.flag("punkt_p103_ruin_diary_written", False), C.item(307))
    e.kette(st, b, erst)
    erst.true >> e.tagebuch("A113") >> e.setze("punkt_p103_ruin_diary_written") >> schon
    erst.false >> schon
    t57 = e.text("E57")
    schon.false >> t57 >> fluchtkeller(e)
    t52 = e.text("E52")
    m = e.mc("E53", "E54")
    schon.true >> fluchtkeller(e, t52)
    t52 >> m
    schl = e.wenn(C.item(307))
    m.o1 >> schl
    schl.false >> e.text("E59")
    schl.true >> e.engine("route_ends_here") >> e.zaehler(ORT, 0xFB, op="set")

    e = ev(106, "Die Höhle am Ende des Pfades", "Kreuzung 106, bei jeder Ankunft",
           "① `game_travel_location_state` := 0xFA – Höhle betreten, Finsterkoppen-Binge Ebene 7, Feld (1,3) (REISE.md §7).")
    st = e.start()
    offen = e.wenn(C.flag("punkt_mine_entrance_from_outside", False))
    st >> offen
    t = e.text("E58", bild=("FEATR64.NVF", 12))
    m = e.mc("E49", "E50")
    offen.true >> t >> m
    m.o1 >> e.setze("punkt_mine_entrance_from_outside") >> e.zaehler(ORT, 0xFA, op="set")
    offen.false >> e.text("E51", bild=("FEATR64.NVF", 13)) >> umkehr(e, 106, 193)

    e = ev(114, "Der Pfad zu den Höhlen", "Kreuzung 114, bei jeder Ankunft")
    e.start() >> e.text("E0", bild=("FEATR64.NVF", 14))

    e = ev(131, "Die Brinasker Marschen", "Kreuzung 131, bei jeder Ankunft",
           "Umkehr: Route 131 → 53 (ohne vorheriges Löschen, nur die ersten drei Einträge überschrieben).")
    e.kette(e.start(), e.text("E3", bild=("FEATR64.NVF", 17)), umkehr(e, 131, 53))

    e = ev(142, "Das Felsmassiv", "Kreuzung 142, bei jeder Ankunft")
    e.kette(e.start(), e.text("E4", bild=("FEATR64.NVF", 28)), umkehr(e, 142, 135))

    e = ev(170, "Die Höhle in der Steilwand", "Kreuzung 170, bei jeder Ankunft",
           "Route wird immer gelöscht. ① `game_travel_location_state` := 0xFC – Blutzinnen Ebene 3, Feld (2,16) (REISE.md §7). ② Umkehr.")
    st = e.start()
    t = e.text("E5", bild=("FEATR64.NVF", 19))
    m = e.mc("E43", "E44")
    e.kette(st, e.engine("set_route"), t, m)
    m.o1 >> e.zaehler(ORT, 0xFC, op="set")
    m.o2 >> umkehr(e, 170, 164)

    e = ev(171, "Der Höhleneingang am Berg", "Kreuzung 171, bei jeder Ankunft",
           "① `game_travel_location_state` := 0xFD – Blutzinnen Ebene 1, Feld (30,4) (REISE.md §7).")
    st = e.start()
    t = e.text("E6", bild=("FEATR64.NVF", 20))
    m = e.mc("E45", "E46")
    e.kette(st, t, m)
    m.o1 >> e.engine("set_route") >> e.engine("route_ends_here") >> e.zaehler(ORT, 0xFD, op="set")

    e = ev(183, "Die Hütte am Waldsee", "Kreuzung 183, bei jeder Ankunft")
    st = e.start()
    t = e.text("E7", bild=("FEATR64.NVF", 21))
    m = e.mc("E8", "E9")
    e.kette(st, t, m)
    m.o1 >> e.dialog(129) >> e.minuten(30)

    e = ev(189, "Die Einöde des Basilisken", "Kreuzung 189, bei jeder Ankunft",
           "① beim Basilisken zeigt das Original A114 statt A115 (Fehler im Original) – hier A115.")
    st = e.start()
    t = e.text("E15", bild=("FEATS64.NVF", 24))
    m = e.mc("E16", "E18")
    e.kette(st, t, e.le("-1W3"), e.zustand("paralysis", chance=5), m)
    zurueck = umkehr(e, 189, 188)
    m.o2 >> zurueck
    zecher = e.held("worst", nach=("skill", 18))
    m.o1 >> zecher
    t19 = e.text("E19", args=[zecher.held, f"{{hero:{zecher.id}:er}}"], bild=("FEATR64.NVF", 24))
    m19 = e.mc("E20", "E21")
    e.kette(zecher, e.le(-2, ziel="ref", ref=zecher), e.le("-(1W3+2)"), e.zustand("paralysis", chance=10), t19, m19)
    m19.o2 >> e.tagebuch("A114") >> zurueck
    ani = e._neu("media", kind="animation", file="FRP189.ACE", index=0)
    # Geräusch 0xae zur Animation des Basilisken
    m19.o1 >> e.ton(0xAE) >> ani
    e.kette(ani, e.text("E17"), e.tagebuch("A115"), e.le(-20), e.zaehler(ORT, 1, op="set"), e.ende(spielende=True))

    e = ev(196, "Leck im Boot", "Kreuzung 196, nur als Wegpunkt einer Bootsfahrt und nur, solange `punkt_boat_robbed_at_197` = 0")
    st = e.start()
    w = e.wenn(C.flag("punkt_boat_robbed_at_197", False))
    st >> w
    leck = e.text("E22", bild=("FEATR64.NVF", 25))
    w.true >> leck
    # A97 (Z-04): mit Erstarre das Leck zufrieren lassen – kein Zeitverlust
    m = e.mc("=Das Leck flicken", "=Das Leck mit Erstarre zufrieren lassen")
    flicken = e.stunden(2)
    kann = G.mehr_inhalt(e, G.zauber_kann(G.ERSTARRE))
    leck >> kann
    kann.true >> m
    kann.false >> flicken
    m.o1 >> flicken
    frage = e.text(eigen="Durch das Leck sickert unaufhörlich Wasser ins Boot.")
    frage >> m
    eis, _ = G.erstarre(e, frage, G.LECK_ERSTARRE, "punkt_erstarre_leak_ap")
    m.o2 >> eis

    e = ev(197, "Räuber am Svelltufer", "Kreuzung 197, Wegpunkt einer Bootsfahrt, solange `punkt_boat_robbed_at_197` = 0",
           "Setzt `punkt_boat_robbed_at_197` := 1; danach bricht die Bootsfahrt ab: die Gruppe steht an Kreuzung 48 (als bekannt markiert), Route gelöscht.")
    st = e.start()
    w = e.wenn(C.flag("punkt_boat_robbed_at_197", False))
    st >> w
    k = e.kampf(94, param=1)
    w.true >> e.setze("punkt_boat_robbed_at_197") >> e.text("E23", "E26", bild=("FEATR64.NVF", 25)) >> k
    k.won >> e.text("E27") >> e.engine("boat_end_at", 48)

    # ------------------------------------------------------------------ Sonderereignis aus dem Zeitgeber
    e = d.ereignis("G-Rondra", "Die Rondra-Priesterin", block=None, wo="Zeitgeber der Reise bei 1/3 der Strecke (REISE.md §5)",
                   notiz="Godot löst aus, wenn `reise_rondra_blessing_active` = 1, `reise_a0_rondra_priestess_met` = 1 und der Salamanderstein dabei ist; vorher `reise_rondra_blessing_active` := 0 (einmalig).")
    st = e.start()
    w = e.wenn(C.flag("reise_rondra_blessing_active"), C.flag("reise_a0_rondra_priestess_met"), C.item(STEIN))
    st >> w
    aus = e.setze("reise_rondra_blessing_active", False)
    w.true >> aus
    # A72 modern (G21.1, Forum B-17): wer nach der Warnung in A0 (Zustand `rondra_loan`) Waffengift benutzt oder einen
    # fliehenden Gegner angegriffen hat (`dishonourable`, Kampfregeln), verliert hier die Leihgabe (300 AP, Stufe bleibt)
    streng = e.wenn(C.regel("rondra_loan_unconditional", False))
    aus >> streng
    streng.false >> e.text("A13", "A14", "A15", "A16", bild=("FEATS64.NVF", 49))
    rede = e.text("A13", "A14", "A15", bild=("FEATS64.NVF", 49))
    streng.true >> rede
    j = e.jeder(mit_zustand="dishonourable")
    rede >> j
    j.port("each") >> e.text(eigen=RONDRA_ZURUECK.format(held=j.held)) >> e.ap(-300, ziel="ref", ref=j)
    e.kette(j.port("after"), e.text("A16", bild=("FEATS64.NVF", 49)), e.zustand("dishonourable", weg=True),
            e.zustand("rondra_loan", weg=True))

    # ------------------------------------------------------------------ A97 (Z-09): Sturm auf dem Svellt
    e = d.ereignis("G-Svelltsturm", "Sturm auf dem Svellt", block=None,
                   wo="Bootsfahrt bei Wetterstufe 4 (gespürt, Sturmgebrüll schützt), bei 1/3 eines Abschnitts, einmal je Fahrt mit 30 % (TravelUnderway)",
                   notiz="Port, A97 modern (Z-09, Nutzerentscheidung 15.12.2026): Böen werfen das Boot herum. Festhalten: jeder Held "
                         "GE ±0, misslungen fällt ein zufälliger Gegenstand aus dem Rucksack über Bord. Sturmgebrüll (3 AE) beruhigt den "
                         "Fluss: keine Probe, 20 AP für jeden Helden.")
    st = e.start()
    t = e.text(eigen=SVELLT_STURM)
    m = e.mc("=Euch festhalten und durchhalten?", G.zauber_option("den Sturm mit Sturmgebrüll beruhigen?", G.STURMGEBRUELL))
    st >> t >> m
    jeder = e.jeder()
    m.o1 >> jeder
    p = e.probe("attribute", "agility", wer="ref", ref=jeder)
    jeder.each >> p
    p.fail >> e.text(eigen=SVELLT_UEBER_BORD.format(held=jeder.held)) >> e.wirkung("item_destroy", ziel="ref", ref=jeder, slot="random_backpack", keep_personal=True)
    jeder.after >> e.text(eigen=SVELLT_VORBEI)
    ein, k, ok = G.zauber_versuch(e, G.STURMGEBRUELL, G.STURMGEBRUELL_AE, t)
    m.o2 >> ein
    ok.true >> e.text(eigen=SVELLT_ZAUBER.format(held="{hero:%s}" % k.id)) >> e.ap(SVELLT_AP)
    ok.false >> jeder

    # ------------------------------------------------------------------ wiederkehrender Waldschrat
    e = d.ereignis("G-Waldschrat", "Der Waldschrat kehrt wieder", block=None,
                   wo="Waldabschnitt ab 1/4 der Strecke, einmal je Abschnitt, solange `reise_wood_troll_pursuing` = 1 (REISE.md §5 Punkt 7)",
                   notiz="Godot löst aus (TravelUnderway), wenn der Waldschrat begegnet und nicht besiegt ist und der "
                         "Reisezustand 0 ist. Variante = Quadrant der Marschrichtung: N/NO 1, S/SW 2, O/SO 3, "
                         "W/NW 4 – Kampf 51 bei 2 und 4, sonst 52.")
    st = e.start()
    w = e.wenn(C.flag("reise_wood_troll_pursuing"))
    st >> w
    sw = e.verzweige("travel_heading")
    w.true >> sw
    for richtung, variante in (("n", 1), ("s", 2), ("e", 3), ("w", 4)):
        ein, _ = G.waldschrat(e, variante)
        sw.port(richtung) >> ein
    return d


# A97 (CH-1, Nutzerentscheidung 22.12.2026): Wer vor den Augen der Elfen mit dem Wald verschmilzt, darf passieren – auch später
ELFEN_FREUND = "punkt_p83_elves_impressed"
ELFEN = {
    "frage": "Der Pfeil zittert noch. Wer immer ihn geschossen hat, steht irgendwo zwischen den Blättern, und Ihr steht mitten auf dem Weg, bunt wie ein Jahrmarkt. "
             "So betritt man wohl keinen Elfenwald. Wollt Ihr",
    "gelungen": "{held} tritt an den Wegrand, lehnt sich an eine Buche und ist fort. Zurück bleibt Buche.\nEine Weile geschieht nichts, dann raschelt es im "
                "Laub, erst auf der einen Seite, dann auf der anderen. Es klingt anerkennend. „Endlich“, sagt eine Stimme, „jemand, der weiß, wie man "
                "einen Wald betritt.“ Ein Pfeil bohrt sich neben Euch in den Weg, aber behutsam, und er zeigt voraus. Ihr dürft weiter. {held} löst "
                "sich von der Buche und behält noch eine Stunde lang ein Blatt hinter dem Ohr.",
    "misslungen": "{held} tritt an den Wegrand, breitet die Arme aus und wird grün. Sehr grün. So grün, dass man es vom anderen Ende des Tals aus sehen "
                  "kann, und mitten auf dem Weg. Im Laub kichert jemand. Dann knarrt eine Sehne.",
}


def pfeile(e):
    """Die Pfeile der Elfen: Stufen in Echtzeit, dazwischen kann der Spieler das Menü öffnen."""
    st = e.start()
    freund = e.wenn(C.regel(G.MEHR_SCHALTER, False), C.flag(ELFEN_FREUND))
    st >> freund
    st = freund.false
    k = e.wenn(C.wert("ap", "average", "<=", 600))
    k.true >> e.kampf(128, param=1)
    k.false >> e.kampf(129, param=1)
    angriff = e.setze("punkt_p83_elves_attacked")
    angriff >> k
    schon = e.wenn(C.flag("punkt_p83_elves_attacked"))
    st >> schon
    schon.true >> angriff
    opfer = e.held("worst", nach=("attribute", "charisma"))
    versteck = e.held("worst", nach=("skill", 17))
    schon.false >> opfer >> versteck
    # Stufen 0–7: Text und Schaden
    stufen = []
    for code, args, schaden in (("E23", None, None), ("E24", None, None), ("E25", [opfer.held], None),
                                ("E26", [opfer.held], e.le("-(1W6+5-rs)", ziel="ref", ref=opfer)),
                                ("E27", [opfer.held], e.le("-6W6", ziel="ref", ref=opfer)),
                                ("E28", [versteck.held], e.le("-2W6", ziel="ref", ref=versteck)),
                                ("E29", None, e.le("-(1W11+4)")), ("E30", None, None)):
        t = e.text(code, args=args)
        stufen.append((t, t >> schaden if schaden is not None else t))
    versteck >> stufen[0][0]
    letzte_t, _ = stufen[7]
    e.kette(letzte_t, e.le(-30), e.zaehler(ORT, 1, op="set"), e.ende(spielende=True))
    # zwischen den Stufen: warten oder Menü
    for i in range(7):
        _, letzter = stufen[i]
        naechste = stufen[i + 1][0]
        w = e.warten(4.4)
        if i == 0:
            # gleich nach der ersten Warnung fragt das Spiel, nicht erst im Menü; misslungen kommt der erste Treffer sofort
            tarnen = G.mehr_inhalt(e, G.zauber_kann(G.CHAMAELEONI, G.CHAMAELEONI_AE))
            letzter >> tarnen
            tarnen.false >> w
            c_text = e.text(eigen=ELFEN["frage"])
            c_wahl = e.mc("=mit Chamaeleoni im Wald verschwinden?", "=weitergehen?")
            tarnen.true >> c_text >> c_wahl
            c_wahl.o2 >> naechste
            c_ein, ck, c_gut, c_schlecht = G.zauber_ausgang(e, G.CHAMAELEONI, G.CHAMAELEONI_AE, naechste)
            c_wahl.o1 >> c_ein
            tarnung = "{hero:%s}" % ck.id
            e.kette(c_gut >> e.text(eigen=ELFEN["gelungen"].format(held=tarnung)), e.setze(ELFEN_FREUND), e.ap(25, ziel="ref", ref=ck))
            c_schlecht >> e.text(eigen=ELFEN["misslungen"].format(held=tarnung)) >> stufen[3][0]
        else:
            letzter >> w
        w.timeout >> naechste
        menue = e.text("E11")
        m = e.mc("E31", "E32", "E33")
        w.interrupt >> menue >> m
        m.o2 >> umkehr(e, 83, 81)
        m.o3 >> naechste
        if i < 3:
            m.o1 >> e.text("E34") >> naechste
        else:
            m.o1 >> angriff


def artherion(e):
    """Artherion, der Elf."""
    st = e.start()
    erst = e.wenn(C.flag("game_artherion_hint_2"), C.flag("game_artherion_met", False))
    st >> erst
    t35 = e.text("E35", bild=("FEATR64.NVF", 9))
    m = e.mc("E36", "E37", "E38")
    erst.true >> e.setze("game_artherion_met") >> t35 >> m
    # ① „Wir kommen aus Gashok!“ → er verbrennt sich
    # verbrannt: `punkt_p87_artherion_burned_or_gifted` := 2 (Original 1 wie beim Geschenk, dazu `gashok_deregorn_state` := 0xFF; F66) – so bleibt Deregorn unberührt und
    # die Lichtung zeigt später den Aschehaufen
    m.o1 >> e.text("E39") >> e.zaehler("punkt_p87_artherion_burned_or_gifted", 2, op="set") >> e.tagebuch("A110")
    geschichte = e.text("E49", "E50", "E51", "E52", "E53")
    e.kette(geschichte, e.tagebuch("A109"), e.setze("gashok_passer_by_questioned"))
    weg = e.text("E48")
    t40 = e.text("E40")
    m.o2 >> t40
    m40 = e.mc("E42", "E43", "E44")
    t40 >> m40
    m40.o1 >> geschichte
    m40.o2 >> geschichte
    m40.o3 >> weg
    t41 = e.text("E41")
    m.o3 >> t41
    m41 = e.mc("E45", "E46", "E47")
    t41 >> m41
    m41.o1 >> geschichte
    m41.o2 >> geschichte
    m41.o3 >> weg
    # spätere Besuche
    # Original: E54 bei (nicht verbrannt/beschenkt und Deregorn nie gesprochen) oder (verbrannt/beschenkt und Deregorn tot),
    # E56 bei (verbrannt/beschenkt und Deregorn nie gesprochen) – nach F66 heißt `punkt_p87_artherion_burned_or_gifted` = 2 verbrannt, 1 beschenkt
    leer = e.text("E54", bild=("FEATR64.NVF", 10))
    a3 = e.wenn(C.zaehler("punkt_p87_artherion_burned_or_gifted", "==", 2))
    erst.false >> a3
    a3.true >> e.text("E56", bild=("FEATR64.NVF", 10))
    a2 = e.wenn(C.zaehler("punkt_p87_artherion_burned_or_gifted", "==", 1))
    a3.false >> a2
    a2.true >> leer
    a1 = e.wenn(C.zaehler("gashok_deregorn_state", "==", 0))
    a2.false >> a1
    a1.true >> leer
    a4 = e.wenn(C.zaehler("gashok_deregorn_state", "==", 0xFF))
    a1.false >> a4
    t55 = e.text("E55", bild=("FEATR64.NVF", 9))
    a4.true >> t55
    e.kette(t55, e.dialog(128), e.minuten(30), e.item(255), e.item(256), e.setze("punkt_p87_artherion_burned_or_gifted"), e.tagebuch("A111"))


# Forum B-47: Hinweis auf die Übermacht der Schwarzmagier vor der Wahl
SCHWARZMAGIER_WARNUNG = ("Hinter den Magiern tauchen weitere Gestalten in dunklen Roben auf, dazu einige zerlumpte "
                         "Söldner – es sind viele, und zwischen den Bäumen bewegen sich noch mehr.")
SCHWARZMAGIER_TAGEBUCH = ("Schwarzmagier haben uns aufgelauert und fordern den Salamanderstein. Es sind sehr viele, "
                          "ein Kampf gegen sie wäre kaum zu gewinnen.")


# A77 (Forum B-03): Warnung vor dem Heerlager; {orc_loot} = je Held, was die Orks nähmen
ORKS_WARNUNG = ("Zwischen den Bäumen seht Ihr, was Euch erwartet: An den Feuern türmen sich Waffen, Rüstungen und "
                "Bündel, die die Orks Reisenden abgenommen haben. Wer hier weitergeht, wird alles hergeben müssen, was "
                "nicht magisch ist. Lassen dürften sie Euch nur Euer Geld, magische Gegenstände sowie Hose und Schuhe "
                "(Heldinnen auch das Hemd).\n\nVerlieren würdet Ihr:\n{orc_loot}\n\nWer seine Habe behalten will, "
                "kehrt besser um und bringt sie vorher in Sicherheit, etwa in einem Lagerhaus.")


# G21.1 (Forum B-17): die Göttin fordert die Leihgabe zurück; {held} = Held, der ehrlos gekämpft hat
RONDRA_ZURUECK = ("Der Blick der Priesterin bleibt an {held} hängen, und ihre Stimme wird hart: „Du aber hast ehrlos "
                  "gekämpft – mit Gift oder gegen einen Feind, der Dir den Rücken kehrte. Was die Göttin Dir geliehen "
                  "hat, nimmt sie zurück.“ {held} spürt, wie ein Teil der eigenen Erfahrung verblasst.")
