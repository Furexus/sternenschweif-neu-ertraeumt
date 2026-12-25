"""Abschnittsereignisse der Überlandreise (REISE_EREIGNISSE.md §2, A0–A187).

Godot ruft das Ereignis A<n> auf, wenn auf Abschnitt n der Auslöser nach
SECTION Byte 8 greift (REISE.md §2/§5). Phase und Startkreuzung prüft das
Ereignis selbst (Bedingungen travel_phase/travel_from), genau wie das
Original. Byte 8 eines Abschnitts ist der Zähler sect8_<n>.
"""

import json

from bau import Datei, C, REISE, WURZEL
import gemeinsam as G

DOKU = "docs/regeln/REISE_EREIGNISSE.md §2"
_R = json.load(open(WURZEL / "tools" / "daten" / "reise.json", encoding="utf-8"))
BLOCK = {a["abschnitt"]: a["block"] for a in _R["abschnittsereignisse"]}


def b8(n):
    return f"sect8_{n}"


# Abschnitte, deren Ereignis im Original nie läuft, weil Byte 8 von Anfang an 0 ist und nichts es setzt: hier mit
# Startwert 1, also erreichbar (Nutzerentscheidung 27.11.2026, ABWEICHUNGEN_DSA2.md F72). erzeuge.py schreibt die
# Startwerte aller Abschnitte nach godot/data/dsa/travel_section_states.json (WorldState.section_start_states).
START_ERREICHBAR = {34: 1, 221: 1, 244: 1, 247: 1, 254: 1}


def startwerte():
    """Startwerte von SECTION Byte 8 je Abschnitt (≠ 0) als Zählername → Wert."""
    werte = {k["index"]: k["ereignis"] for k in _R["kanten"] if k["ereignis"]}
    werte.update(START_ERREICHBAR)
    return {f"reise_a{n}_event_state": v for n, v in sorted(werte.items())}


def kraut(e, n, anzahl, obergrenze=None, item=61, text="A3"):
    """Wirselkraut am Wegesrand: bester in Pflanzenkunde, erschwert um Byte 8 × 3 + 5, danach Byte 8 +1."""
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(n)}*3+5")
    st >> p
    it = e.item(item, anzahl)
    p.success >> it
    p.crit >> it
    t = e.text(text, args=[p.held, it.anzahl, "{plural:" + it.id + ":|en}"])
    it >> t
    erh = e.zaehler(b8(n), 1, max=obergrenze)
    t >> erh
    p.fail >> erh


def orkpatrouille_abschnitt(e, n, von, var_von, var_sonst):
    """Orkpatrouille: Byte 8 = 1 beim ersten Mal (W6 + 4 Orks), danach 2 (bei W10 ≤ 5: W6 + 2 Orks)."""
    st = e.start()
    erst = e.wenn(C.zaehler(b8(n), "==", 1))
    st >> erst
    z = e.zaehler(b8(n), 2, op="set")
    erst.true >> z
    zf = e.zufall(50)
    erst.false >> zf
    for zweig, anzahl in ((z.port("out"), "1W6+4"), (zf.b1, "1W6+2")):
        r = e.wenn(C.von(von))
        zweig >> r
        for z2, var in ((r.true, var_von), (r.false, var_sonst)):
            ein, _ = G.orkpatrouille(e, var, anzahl)
            z2 >> ein


def patrouille_abschnitt(e, n, von, var_von, var_sonst):
    """Patrouille je nach Startkreuzung; besiegt → Byte 8 := 0."""
    st = e.start()
    r = e.wenn(C.von(von))
    st >> r
    for zweig, var in ((r.true, var_von), (r.false, var_sonst)):
        ein, offen = G.patrouille(e, var)
        zweig >> ein
        besiegt = e.wenn(C.flag("game_patrol_defeated"))
        for a in offen:
            a >> besiegt
        besiegt.true >> e.zaehler(b8(n), 0, op="set")


def gespraech_am_weg(e, n, code, dialog, bild=None):
    """Kurze Begegnung: Text, Gespräch (30 Minuten), Byte 8 −1."""
    st = e.start()
    t = e.text(code, bild=bild)
    return e.kette(st, t, e.dialog(dialog), e.minuten(30), e.zaehler(b8(n), -1))


# A97 (T-42, Nutzerentscheidung 22.12.2026): Fremde behandeln. Susann Heder (A39) hat wunde Füße und Fieber, Korima von
# Attica (A135) eine vergiftete Wunde. Lohn: das Rezept fürs CH-Elixier (eigener Gegenstand 405) und zwei Wirselkraut (61)
# bzw. ein Schwert (199) und das Rezept für Miasthmaticum (244, im Original ohne Fundort).
WIRSELKRAUT = 61
SCHWERT = 199
REZEPT_CHARISMA = 405
REZEPT_MIASTHMATICUM = 244
SOCKEN_MOD = 2
SOCKEN_AP = 20
SOCKEN = {
    "auftakt": "Beim Aufstehen verzieht Susann Heder das Gesicht und lässt sich gleich wieder ins Gras sinken. Ihre Füße sind voller "
               "Blasen, eine davon ist aufgegangen und nässt, und auf ihrer Stirn steht der Schweiß, obwohl hier ein kühler Wind "
               "weht. „Ist nichts“, murmelt sie. „Nur die Socken. Und ein bisschen Fieber.“ Wollt Ihr",
    "ja": "das Fieber der Frau behandeln?",
    "nein": "ihr gute Besserung wünschen und weiterziehen?",
    "wer": "Wer von Euch kümmert sich um die Frau?",
    "gelungen": "{held} wäscht die Füße der Frau, legt einen Umschlag auf die offene Stelle und lässt sie einen bitteren Sud "
                "trinken. Eine Weile sitzt sie nur da und schwitzt, dann kommt die Farbe in ihr Gesicht zurück. „Ich kann wieder "
                "geradeaus denken“, stellt sie verwundert fest.",
    "rezept": "Susann Heder kramt in ihrem Beutel und gibt Euch zwei Büschel Wirselkraut und einen speckigen, oft gefalteten Zettel. "
              "„Von meiner Großmutter. Die war so hässlich wie die Nacht, und trotzdem hat ihr das halbe Dorf die Tür "
              "eingerannt. Ich hab’s nie gebraut – mir fehlt die Geduld dafür. Vielleicht habt Ihr mehr davon.“ Dann zieht sie "
              "vorsichtig die Socken wieder an.",
    "misslungen": "{held} fühlt der Frau die Stirn, schaut ihr in den Hals und auf die Füße und muss schließlich zugeben, mit diesem "
                  "Fieber nichts anfangen zu können. „Ist lieb gemeint“, sagt Susann Heder und zieht die Socken wieder an. „Es geht "
                  "schon von allein weg. Ist es bisher immer.“",
    "tagebuch": "Am Wegesrand haben wir Susann Heder von ihrem Fieber geheilt. Zum Dank gab sie uns ein altes Rezept ihrer Großmutter.",
}
SOELDNERIN_WUNDE_MOD = 1
SOELDNERIN_GIFT_MOD = 2
SOELDNERIN_AP = 20
SOELDNERIN = {
    "auftakt": "Während Korima von Attica spricht, sickert frisches Blut durch den Verband an ihrer Seite. Sie presst die Hand darauf und "
               "tut, als wäre nichts. Der Lappen ist schmutzig und sitzt schief; angelegt hat sie ihn wohl allein und im Dunkeln. "
               "Wollt Ihr",
    "ja": "ihr anbieten, die Wunde zu versorgen?",
    "nein": "nichts dazu sagen?",
    "wer": "Wer von Euch versorgt die Wunde?",
    "misslungen": "{held} löst den Verband, doch kaum ist die Wunde frei, blutet sie nur stärker. Korima stößt einen Fluch aus, den "
                  "Ihr noch nie gehört habt, und wickelt den Lappen selbst wieder fest. „Nichts für ungut. Aber das macht der "
                  "Feldscher in der nächsten Stadt.“",
    "gelungen": "{held} löst den schmutzigen Verband, wäscht die Wunde aus und legt einen neuen an, der auch hält. Korima bewegt "
                "vorsichtig den Arm und nickt anerkennend. „Beim Blute Kors, Ihr versteht Euch darauf.“ Sie zieht ein Schwert aus "
                "ihrer Sammlung und hält es Euch mit dem Griff voran hin. „Nehmt. Der Vorbesitzer braucht es nicht mehr.“",
    "gift": "Etwas gefällt {held} nicht: Die Ränder der Wunde sind schwärzlich verfärbt, und ein süßlicher, fauliger Geruch "
            "steigt auf. Das war keine saubere Klinge – Korima ist vergiftet, und sie weiß es nicht.",
    "gift_geheilt": "{Er} drückt das verdorbene Blut heraus, bestreicht die Wunde und flößt der Söldnerin ein Gegenmittel ein. Es dauert, "
                    "bis das Zittern in ihren Händen nachlässt. „Dieser Hund“, sagt Korima leise. „Fläschchen hatte er dabei, "
                    "lauter kleine Fläschchen, die sind im Fallen zerbrochen. Und das hier.“ Sie reicht Euch ein fleckiges Pergament: "
                    "„Miasthmaticum“ steht darüber, darunter eine Liste von Zutaten. „Ihr könnt damit mehr anfangen als ich.“",
    "gift_bleibt": "{Er} versucht es mit Kräutern und einem festeren Verband, doch der Geruch bleibt, und Korimas Hände zittern weiter. „Ich "
                   "hab’ schon Schlimmeres überstanden“, sagt sie. „In der nächsten Stadt gibt es Leute, die sich damit auskennen.“",
    "tagebuch": "Unterwegs haben wir die Söldnerin Korima von Attica versorgt. Ihre Wunde war vergiftet; bei ihrem Gegner fand sie das "
                "Rezept für Miasthmaticum, das nun uns gehört.",
}


def socken_behandeln(e, davor):
    """A97 (T-42): das Fieber der Susann Heder nach dem Gespräch behandeln (Krankheit heilen +2, ein Versuch)."""
    mi = G.mehr_inhalt(e)
    davor >> mi
    m = e.mc("=" + SOCKEN["ja"], "=" + SOCKEN["nein"])
    mi.true >> e.text(eigen=SOCKEN["auftakt"]) >> m
    h = e.held("choose")
    m.o1 >> e.text(eigen=SOCKEN["wer"]) >> h
    pr = e.probe("skill", G.KRANKHEIT_HEILEN, mod=SOCKEN_MOD, wer="ref", ref=h)
    h >> pr
    pr.fail >> e.text(eigen=SOCKEN["misslungen"].format(held=h.held))
    e.kette(pr.success >> e.text(eigen=SOCKEN["gelungen"].format(held=h.held)), e.minuten(30), e.text(eigen=SOCKEN["rezept"]),
            e.item(REZEPT_CHARISMA, held=h), e.item(WIRSELKRAUT, 2), e.ap(SOCKEN_AP, ziel="ref", ref=h), e.tagebuch(eigen=SOCKEN["tagebuch"]))


def soeldnerin_versorgen(e, danach):
    """A97 (T-42): Korimas Wunde versorgen (Wunden heilen +1: Schwert), danach das Gift erkennen (bester Held in Gift heilen, +2: Rezept
    für Miasthmaticum). Liefert den Eingang; alle Wege → danach."""
    mi = G.mehr_inhalt(e)
    mi.false >> danach
    m = e.mc("=" + SOELDNERIN["ja"], "=" + SOELDNERIN["nein"])
    mi.true >> e.text(eigen=SOELDNERIN["auftakt"]) >> m
    m.o2 >> danach
    h = e.held("choose")
    m.o1 >> e.text(eigen=SOELDNERIN["wer"]) >> h
    h.none >> danach
    wunde = e.probe("skill", G.WUNDEN_HEILEN, mod=SOELDNERIN_WUNDE_MOD, wer="ref", ref=h)
    h >> wunde
    wunde.fail >> e.text(eigen=SOELDNERIN["misslungen"].format(held=h.held)) >> danach
    gift = e.probe("skill", G.GIFT_HEILEN, mod=SOELDNERIN_GIFT_MOD)
    e.kette(wunde.success >> e.text(eigen=SOELDNERIN["gelungen"].format(held=h.held)), e.item(SCHWERT, held=h), e.minuten(30),
            e.ap(SOELDNERIN_AP, ziel="ref", ref=h), gift)
    er = G._p(gift, "Er")
    e.kette(gift.success >> e.text(eigen=SOELDNERIN["gift"].format(held=gift.held)), e.text(eigen=SOELDNERIN["gift_geheilt"].format(Er=er)),
            e.item(REZEPT_MIASTHMATICUM, held=gift), e.ap(SOELDNERIN_AP, ziel="ref", ref=gift), e.tagebuch(eigen=SOELDNERIN["tagebuch"]), danach)
    e.kette(gift.fail >> e.text(eigen=SOELDNERIN["gift"].format(held=gift.held)), e.text(eigen=SOELDNERIN["gift_bleibt"].format(Er=er)), danach)
    return mi


# A97 (T-18, Nutzerentscheidung 18.12.2026): Nach dem Gespräch bietet der Zwerg einen Schluck aus seinem Fässchen an. Ein
# gewählter Held legt Zechen +2 ab: gelungen Kletterhaken (40) und 2 Proviantpakete (45), 10 AP; misslungen KL −2 für 6 Stunden.
ZWERGENFASS_AP = 10
ZWERGENFASS = {
    "angebot": "Schon im Gehen hält der Zwerg noch einmal inne und klopft auf ein kleines, eisenbeschlagenes Fässchen, das "
               "er an einem Riemen über der Schulter trägt. „Ehe ich's vergesse – Ihr seht aus, als hättet Ihr einen langen "
               "Weg hinter Euch. Ein Schluck Zwergenbräu? Hab es selbst gebraut, nach dem Rezept meines Urgroßvaters. "
               "Hat noch keinem geschadet …“ Er überlegt kurz. „… der ein richtiger Zwerg war.“ Wollt Ihr",
    "ja": "einen kräftigen Schluck nehmen?",
    "nein": "dankend ablehnen?",
    "wer": "Wer von Euch nimmt den Becher?",
    "zapfen": "Der Zwerg zapft mit geübter Hand einen hölzernen Becher voll. Das Gebräu ist schwarz wie eine Mondnacht, "
              "dick wie Honig und riecht nach Rauch, Malz und etwas, das Ihr lieber nicht genauer wissen wollt. "
              "„Auf Angrosch und gegen das Orkvolk!“ Erwartungsvoll sieht er {held} an.",
    "gelungen": "{held} leert den Becher in einem langen Zug, setzt ihn ab und wischt sich den Mund. Ein Augenblick der "
                "Stille – dann bricht der Zwerg in dröhnendes Gelächter aus und schlägt {held} so heftig auf den Rücken, dass "
                "es wie ein Hammerschlag klingt. „Bei meinem Bart! Du hast ja einen Magen aus Eisen! So einen Trinker habe ich "
                "unter euch Langbeinen noch nicht gesehen.“ Er kramt in seinem Rucksack und drückt {held} einen schweren "
                "Kletterhaken und zwei Bündel Proviant in die Arme. „Hier. Wer so trinkt, der soll auch gut essen. Und den "
                "Haken braucht man in diesen Bergen öfter, als einem lieb ist.“ Pfeifend verschwindet er im Gebüsch.",
    "misslungen": "{held} nimmt einen tiefen Schluck – und erstarrt. Das Gebräu brennt sich den Hals hinunter, schlägt im "
                  "Magen auf wie ein Steinschlag und steigt von dort aus unaufhaltsam in den Kopf. Die Bäume beginnen "
                  "sacht zu schwanken, und die Gedanken werden zäh wie Teer. Der Zwerg mustert {held} mitleidig, nimmt den "
                  "Becher zurück und leert den Rest selbst. „Tja. Wie gesagt – ein richtiger Zwerg muss man sein.“ Kopfschüttelnd "
                  "stapft er davon. Ihr braucht eine ganze Weile, bis {held} wieder geradeaus denken kann.",
}


def zwergenfass(e, nach):
    """A97 (T-18): der Schluck aus dem Fässchen nach dem Gespräch mit dem Zwerg (A44)"""
    mehr = G.mehr_inhalt(e)
    nach >> mehr
    m = e.mc("=" + ZWERGENFASS["ja"], "=" + ZWERGENFASS["nein"])
    mehr.true >> e.text(eigen=ZWERGENFASS["angebot"]) >> m
    h = e.held("choose")
    p = e.probe("skill", G.ZECHEN, mod=2, wer="ref", ref=h)
    e.kette(m.o1, e.text(eigen=ZWERGENFASS["wer"]), h, e.text(eigen=ZWERGENFASS["zapfen"].format(held=h.held)), p)
    e.kette(p.success, e.text(eigen=ZWERGENFASS["gelungen"].format(held=h.held)), e.item(40, held=h), e.item(45, 2, held=h),
            e.ap(ZWERGENFASS_AP, ziel="ref", ref=h))
    e.kette(p.fail, e.text(eigen=ZWERGENFASS["misslungen"].format(held=h.held)),
            e.wert_aendern("attribute", "cleverness", "-2", ziel="ref", ref=h, dauer=6))


# A97 (T-19, Nutzerentscheidung 18.12.2026): Verstecken – Beobachtet (A75) und die Verfolger (A193, A225). Gruppenprobe
# (alle müssen bestehen); 10 AP je Held, je Ort einmal. Die Verfolger ziehen vorbei, ohne Kampf; die Grenze von A95 zählt nur
# Kämpfe, sie kommen also wieder.
VERSTECKEN_AP = 10
VERSTECKEN = {
    "spaeher": "Ihr schlagt Euch leise ins Unterholz, duckt Euch hinter einen umgestürzten Stamm und wartet. Lange geschieht "
               "nichts. Dann, kaum zwanzig Schritt entfernt, bewegt sich ein Farnbüschel gegen den Wind: Ein Goblin, "
               "rotpelzig und mager, mit einem Bogen über der Schulter und einem Köcher voller Pfeile ohne Spitzen, späht "
               "mit gerecktem Hals den Weg hinunter, auf dem Ihr eben noch gegangen seid. Er wirkt verwirrt, kratzt sich "
               "am Kopf, schnüffelt – und huscht schließlich davon, ohne Euch bemerkt zu haben. Ihr folgt ihm in sicherem "
               "Abstand.",
    "versteck": "Der Späher führt Euch, ohne es zu ahnen, zu einer Felsspalte unter den Wurzeln einer alten Eiche. Dort "
                "kniet er nieder, legt einen glänzenden Knopf zu seinen übrigen Schätzen und verschwindet dann im Wald. "
                "Sobald er fort ist, seht Ihr Euch sein Versteck genauer an: Zwischen Glasscherben, bunten Federn und einer "
                "zerbrochenen Gürtelschnalle liegen ein paar Münzen und ein kleines, sorgfältig verkorktes Fläschchen. Der "
                "Goblin wird sich wundern.",
    "entdeckt": "Ein Ast knackt unter {held}s Fuß. Das Gelächter am Feuer verstummt schlagartig. „Da war was!“, ruft einer, "
                "und schon greifen die Männer nach ihren Waffen. {held} hastet zu Euch zurück. Ihr habt nur wenige "
                "Augenblicke, bevor sie hier sind. Wollt Ihr",
    "kampf193": "Euch ihnen stellen?",
    "antwort225": "Euch am Wegrand verstecken und sie vorbeiziehen lassen?",
    "frage225": "Ihr verlasst den Weg und sucht Euch Deckung zwischen Felsbrocken und Gestrüpp. Die Waffen griffbereit, haltet "
                "Ihr den Atem an, als die ersten Schritte hinter der Biegung näher kommen.",
    "verstecken": "Euch am Wegrand verstecken?",
    "gelungen": "Ihr presst Euch flach auf den Boden, kaum eine Armlänge vom Weg entfernt. Stiefel stapfen vorbei, Waffen "
                "klirren, jemand flucht über die Berge, die Kälte und den Auftraggeber, der nie selbst mitkommt. Einer bleibt "
                "stehen, genau neben Euch, und erleichtert sich an einem Busch – dann trottet er den anderen hinterher. Erst "
                "als das letzte Geräusch verklungen ist, wagt Ihr Euch wieder hervor. Diesmal seid Ihr ihnen entwischt.",
    "misslungen": "Ihr presst Euch flach auf den Boden – doch einer von Euch ist nicht schnell genug. Ein Stück Stoff, ein "
                  "blinkender Helm, ein ungeschicktes Rascheln: „Da sind sie! Im Gebüsch!“ Mit Gebrüll stürmen die Verfolger "
                  "heran.",
}


def am_wegrand(e, n, nach, kampf, kampf_antwort=None):
    """A97 (T-19): Gruppenprobe Verstecken +2 gegen die Verfolger. kampf_antwort: erst fragen (sonst sofort verstecken);
    misslungen → kampf; gelungen ziehen sie vorbei (10 AP je Held, einmal je Abschnitt)"""
    p = e.probe("skill", G.VERSTECKEN, mod=2, wer="all", regel="all")
    if kampf_antwort:
        m = e.mc("=" + VERSTECKEN["verstecken"], "=" + kampf_antwort)
        nach >> m
        m.o1 >> p
        m.o2 >> kampf
    else:
        nach >> p
    e.kette(p.fail, e.text(eigen=VERSTECKEN["misslungen"]), kampf)
    ap_merker = f"reise_hid_from_pursuers_{n}"
    w = e.wenn(C.flag(ap_merker, False))
    e.kette(p.success, e.text(eigen=VERSTECKEN["gelungen"]), w)
    e.kette(w.true, e.setze(ap_merker), e.ap(VERSTECKEN_AP))


# A91 modern (Forum E-20): Texte der Bärin, wenn niemand stirbt
BAERIN_ALLEIN = ("Mit einem Mal bricht eine gewaltige Bärin aus dem Gebüsch, wutentbrannt und zum Angriff bereit. Allein habt Ihr keine Chance – "
                 "mit knapper Not und blutenden Wunden entkommt Ihr ihren Pranken.")


def baerin_eingeholt(o):
    return (f"Die Bärin holt {o.held} ein und reißt {{hero:{o.id}:ihn}} zu Boden. Erst als die übrigen schreiend und mit "
            f"Steinen auf sie losgehen, lässt sie von {{hero:{o.id}:ihm}} ab und trottet davon. Schwer verletzt bleibt {o.held} liegen.")


# A97 (Z-02b): die Jägerin in grünem Leder (A204) ist eine Hexe
JAEGERIN_SCHWESTER = ("Noch ehe jemand die Hand an die Waffe legt, spürt {held} das vertraute Kribbeln hinter der Stirn. "
                      "Ganz von selbst tastet der Hexenblick nach der Frau hinter dem Felsen – und ihre Augen leuchten für "
                      "einen Herzschlag in jenem rötlichen Schimmer auf, den nur eine Tochter Satuarias sehen kann. Auch die "
                      "Jägerin hat es gespürt. Langsam senkt sie den Bogen. <Eine Schwester>, sagt sie leise. <Dann ist "
                      "hier niemand mein Wild.>")
JAEGERIN_GERLANJE = ("{held} nennt Gerlanjes Namen, und das Gesicht der Jägerin hellt sich auf. <Die Alte aus Gashok lebt "
                     "also noch! Grüßt sie von mir, wenn Ihr sie seht.> Sie schultert den Bogen und führt Euch ein Stück "
                     "auf einem Wildpfad, den kein Fremder finden würde – bis zur nächsten Wegkreuzung spart Ihr ein "
                     "gutes Viertel des Weges. Zum Abschied drückt sie {held} zwei Bündel Wirselkraut und eine "
                     "vierblättrige Einbeere in die Hand. <Für die Wunden, die die Orks Euch schlagen werden.>")
JAEGERIN_WARNUNG = ("<Geht Eurer Wege, Schwester>, sagt die Jägerin und deutet mit dem Bogen talabwärts. <Aber seht Euch "
                    "vor: Die Orks ziehen in kleinen Trupps die Pässe entlang, und sie lauern gern dort, wo der Weg eng "
                    "wird. Bleibt nicht zu lange an einem Fleck.> Dann ist sie zwischen den Felsen verschwunden, als wäre "
                    "sie nie dort gewesen.")


# A97 (T-07, Nutzerentscheidung 15.12.2026): der Bauer mit dem gebrochenen Rad (Abschnitt 97)
BAUER = {
    "durchschaut": "{held} mustert den Bauern genauer: Seine Hände sind zu weich für einen Bauern, die Stiefel zu gut, und "
                   "immer wieder huscht sein Blick zur Plane des Wagens. Das ist kein Bauer – das ist ein Köder!",
    "antwort": "ihn zur Rede stellen?",
    "zur_rede": "„Ein Bauer, so? Dann zeig uns doch mal, was unter deiner Plane liegt!“ Der Mann erbleicht und weicht zurück. "
                "Mit einem Fluch reißen seine Kumpane die Plane beiseite – doch Ihr habt die Waffen längst in der Hand, und die "
                "Wegelagerer stolpern überrumpelt vom Wagen.",
}


# A98 (Z-12): Exposami deckt Hinterhalte auf
EXPOSAMI_A97 = ("Schon von Weitem spürt Ihr durch den Exposami, was mit dem Wagen am Wegrand nicht stimmt: Unter der Plane "
                "liegen mehrere Menschen dicht beieinander, still und angespannt wie Jäger auf dem Ansitz. Der Bauer mit dem "
                "gebrochenen Rad ist ein Lockvogel! Ihr behaltet die Waffen in der Hand und geht auf den Wagen zu – als die "
                "Wegelagerer unter der Plane hervorspringen, erwartet Ihr sie schon.")
EXPOSAMI_A99 = ("Der Exposami zeigt Euch oben am Hang, hinter den Felsbrocken, eine Handvoll Menschen, die reglos warten. "
                "Wer so lauert, hat nichts Gutes im Sinn – Ihr seid gewarnt, bevor der erste Stein rollt.")
SCHWARZ = {
    "frage": "Hinter den Felsen über dem Weg knarrt etwas. Es knarrt viermal, kurz nacheinander, und Ihr kennt das Geräusch: So klingen Kurzbögen, wenn "
             "man sie spannt. Einen Atemzug habt Ihr noch, vielleicht zwei. Wollt Ihr",
    "gelungen": "{held} klatscht in die Hände, und das Licht geht aus, als hätte jemand die Praiosscheibe ausgepustet. Vier Sehnen schnalzen. Vier Pfeile "
                "fliegen irgendwohin.\nEiner der Orks heult auf. „Das war mein Fuß!“, brüllt er. „Das war mein Pfeil!“, brüllt ein anderer zurück, "
                "und er klingt nicht einmal besonders zerknirscht. Als es wieder hell wird, seid Ihr schon zwischen ihnen.",
    "misslungen": "{held} klatscht in die Hände. Ein kleines Stück Schatten erscheint, ungefähr so groß wie ein Hut, schwebt über den Weg und verweht. "
                  "Oben hinter den Felsen lacht jemand. Dann wird in aller Ruhe gezielt.",
}
EXPOSAMI_A250 = ("Hinter den Felsen vor Euch glimmen im Exposami die Lebensfunken einer Orkbande, die Bögen gespannt, die "
                 "Augen auf den Weg gerichtet. Ihr kommt ihnen zuvor und stürmt los, ehe der erste Pfeil von der Sehne "
                 "schnellt.")


# A97 (Z-06): Tiere heilen (im Original „Tiere besprechen“) – 9 AE
TIERE_HEILEN = 37
TIERE_AE = 9
OTTER_HEILEN = ("Behutsam öffnet Ihr die Falle. Das Bein des Otters ist böse zerquetscht, doch {held} legt die Hände darauf "
                "und spricht leise die Formel. Unter den Fingern richten sich die Knochen, die Wunde schließt sich. Einen "
                "Augenblick lang sieht Euch das Tier aus dunklen Augen an, dann huscht es flink zum Bach und ist verschwunden. "
                "Ihr habt das Gefühl, dass Tsa Euch heute wohlgesonnen ist.")
STEINBOCK_LEBT = ("Mitten auf dem Weg liegt ein riesiger, grauer Steinbock, abgemagert bis auf die Knochen. Erst glaubt Ihr, "
                  "er sei verendet – doch dann hebt sich seine Flanke, ganz schwach. Noch lebt das Tier. Wollt Ihr")
STEINBOCK_HEILEN = ("{held} kniet neben dem Steinbock nieder und legt ihm die Hände auf den knochigen Hals. Leise spricht "
                    "{held} die Formel, und Wärme strömt in den ausgezehrten Leib. Das Tier schnaubt, stemmt die Läufe in den "
                    "Boden und kommt schwankend auf die Beine. Ein letzter Blick, dann klettert es mit sicheren Sprüngen "
                    "den Hang hinauf, dorthin, wo noch Gras wächst.")
STEINBOCK_WEITER = "Ihr lasst das Tier liegen und zieht weiter. Hinter Euch kreisen schon die ersten Geier."
JUNGES_VERLETZT = ("Zwischen den Blumen einer Wiese entdeckt Ihr ein Bärenjunges. Es tollt nicht herum wie andere Junge, sondern humpelt: "
                   "Eine Vorderpfote blutet, ein Dorn oder eine Scherbe steckt tief darin. Die Mutter lässt sich nicht blicken. Wollt Ihr")
JUNGES_HEILEN = ("{held} nähert sich dem Jungen langsam und mit leiser Stimme. Es faucht, lässt sich aber berühren. Vorsichtig "
                 "zieht {held} einen langen Splitter aus der Pfote, legt die Hand darauf und spricht die Formel. Die Wunde "
                 "schließt sich; das Junge leckt verwundert die Pfote, dann tollt es auf drei, schließlich auf vier Beinen "
                 "über die Wiese davon.")
BAERIN_FRIEDLICH = ("Mit einem Mal ragt eine gewaltige Bärin vor Euch auf, auf den Hinterpfoten aufgerichtet, fast drei Schritt hoch. "
                    "Ihr erstarrt. Doch hinter ihr tollt das Junge, dessen Pfote Ihr geheilt habt. Lange sieht die "
                    "Bärin Euch an, schnuppert, brummt tief – dann lässt sie sich auf alle viere fallen, wendet sich ab und "
                    "trottet mit ihrem Jungen in den Wald. Erleichtert setzt Ihr Euren Weg fort.")


# A97 (T-39, Nutzerentscheidung 22.12.2026): Tiere mit Abrichten beruhigen, je 10 AP
ABRICHTEN = 41
SPRACHEN = 40
ABRICHTEN_ANTWORT = "das Tier beruhigen?"
BAERIN_BESAENFTIGT = (
    "{held} lässt die Waffe sinken, senkt den Blick und beginnt zu sprechen. Es sind keine Worte, eher ein tiefes, "
    "gleichmäßiges Brummen. Die Bärin reißt das Maul so weit auf, dass Ihr ihren Atem auf der Haut spürt – und lässt sich dann "
    "schwer auf alle viere fallen. Einen langen Augenblick schnuppert sie an {held}. Schließlich wendet sie sich ab und trottet "
    "ins Unterholz, wo ein leises Fiepen auf sie wartet. Erst jetzt merkt Ihr, dass Ihr die ganze Zeit die Luft angehalten habt.")
BAERIN_GEREIZT = (
    "{held} redet leise auf die Bärin ein und streckt langsam eine Hand aus. Es ist die falsche Bewegung zur falschen Zeit: Ein "
    "Prankenhieb wischt {ihn} beiseite wie einen lästigen Ast, und schon ist das Tier über Euch.")
LUCHS = {
    "ruhig": "{held} bleibt stehen, sieht dem Luchs nicht in die Augen und schnalzt leise mit der Zunge. Die Ohrpinsel zucken. "
             "Im Unterholz raschelt es: Da ist noch ein zweiter! Langsam, ganz langsam zieht {held} ein Stück Dörrfleisch aus dem "
             "Beutel und wirft es zwischen die Wurzeln. Die beiden Katzen fauchen einander an, dann haben sie nur noch Augen für "
             "das Fleisch, und Ihr geht unbehelligt unter ihrem Baum vorbei.",
    "gereizt": "{held} schnalzt leise und macht einen Schritt auf den Baum zu. Der Luchs legt die Ohren an, und seine Krallen "
               "graben sich in die Rinde. Ihr hättet es als Warnung verstehen sollen.",
}
# A97 (T-41): Merker der eigenen Boote an den beiden Fähren
EIGENES_BOOT = {242: "reise_a242_own_boat", 258: "reise_a258_own_boat"}
# A97 (T-43): die Falle der Wegelagerer (A99) gespürt
STEINSCHLAG_GESPUERT = (
    "{held} bleibt so plötzlich stehen, dass Ihr beinahe aufeinanderprallt. Kein Vogel singt. Nur weit oben am Hang rieselt etwas "
    "Sand herab, obwohl kein Lüftchen weht. „Da oben ist jemand“, flüstert {held}. „Und er wartet auf uns.“")
# A97 (T-35): das Orklager belauschen (A246)
ORKLAGER = {
    "belauscht": "Zwischen den Zelten streiten zwei Orks so laut, dass der Wind jedes Wort herüberträgt. {held} legt den Finger an "
                 "die Lippen und lauscht. „Der eine schimpft, weil er schon wieder die Wache am Bach hat“, flüstert {er}. „Und der "
                 "andere lacht ihn aus: Der Posten beim Steinhaufen schläft seit einer Stunde, und niemand hat es gemerkt.“ Ihr "
                 "schlagt einen weiten Bogen um den Bach und haltet auf den Steinhaufen zu.",
    "nichts": "Vom Lager wehen raue Stimmen herüber. {held} lauscht angestrengt, doch mehr als ein paar Flüche versteht {er} "
              "nicht. Wo die Wachen stehen, müsst Ihr raten.",
    "bemerkt": "Unter den Füßen von {held} bricht ein Ast, laut wie ein Peitschenknall. Im Lager verstummen die Stimmen. Dann "
               "bricht es durch das Unterholz: Ein paar Wachen stürmen mit gezogenen Klingen auf Euch zu!",
    "danach": "Hinter Euch wird das Lager wach, Hörner blasen, Hunde schlagen an. Doch bis der große Haufen begriffen hat, was "
              "geschehen ist, hat Euch der Wald längst verschluckt.",
}


# A120 (Nutzerwunsch 22.12.2026): Bärin und Borkenbär als echte Kämpfe (Gegnerarten godot/combat/enemies/201–203)
TIERKAMPF_SCHALTER = "animal_fights_as_text"
BAERIN, BAERIN_RASEND, BORKENBAER = 201, 202, 203
BAERIN_BRETT = 61            # FST126_1: offenes Bergbrett (Berglöwe)
BORKENBAER_BRETT = 63        # FST128_1: offenes Bergbrett (Harpyien)
BAERENFLEISCH = 8            # Proviantpakete, wie beim Jungen
BAERIN_ERLEGT = ("Noch einmal richtet sich die Bärin auf, dann knicken ihr die Hinterbeine weg, und sie bleibt liegen. Es wird still. "
                 "Nur drüben im Gebüsch fiept es leise. Keiner von Euch sieht lange hin. Ihr nehmt so viel Fleisch mit, wie Ihr tragen "
                 "könnt, und beeilt Euch, von hier fortzukommen.")
BAERIN_ABGEHAENGT = ("Ihr rennt, bis Euch die Lungen brennen. Erst hinter der nächsten Kuppe wagt Ihr einen Blick zurück: Die Bärin steht noch "
                     "immer auf der Wiese, hoch aufgerichtet, und brüllt Euch hinterher. Weiter folgt sie Euch nicht.")
BORKENBAER_ANGRIFF = ("Ihr zieht Eure Waffen. Der Borkenbär legt den Kopf schief, als müsse er darüber nachdenken. Dann richtet er sich auf, und "
                      "sein Fell, rau und rissig wie alte Rinde, scheint gar kein Ende zu nehmen. Mit einem Brüllen, das von den "
                      "Talwänden widerhallt, stürzt er sich auf Euch!")
BORKENBAER_VERTRIEBEN = ("Der Borkenbär hat genug. Schnaubend lässt er sich auf alle viere fallen, wirft Euch einen beleidigten Blick zu und trottet "
                         "hinkend zwischen die Bäume. Nach zehn Schritten könnt Ihr ihn von den Stämmen nicht mehr unterscheiden.")
BORKENBAER_ERLEGT = ("Mit einem letzten Schnaufen sinkt der Borkenbär in sich zusammen. Wie er so daliegt, könnte man ihn für einen umgestürzten "
                     "Baum halten. Ihr schneidet so viel Fleisch heraus, wie Ihr tragen könnt.")
BORKENBAER_ABGEHAENGT = ("Ihr stolpert den Hang hinauf und seht Euch erst oben wieder um. Der Borkenbär sitzt mitten im Tal und kratzt sich am Rücken. "
                         "Er scheint sehr zufrieden mit sich zu sein.")


# A121: das Warzennashorn von Abschnitt 31 (Gegnerart 213, 2 × 2 Felder, Ansturm)
NASHORN = 213
NASHORN_BRETT = 153          # FST149: offenes Steppenbrett
NASHORN_FLEISCH = 12
NASHORN_TEXT = {
    "angriff": "Ihr rückt mit gezogenen Waffen vor. Das Warzennashorn hört auf zu grasen, zählt Euch und scharrt mit dem Vorderfuß. Nashörner sehen schlecht. Bei dieser Masse ist das vor allem Euer Problem.",
    "stoss": "Ihr bleibt stehen, breitbeinig und unerschrocken. Das Nashorn ist beeindruckt. Es wird trotzdem nicht langsamer.",
    "sieg": "Das Warzennashorn bricht in die Knie, rutscht noch ein gutes Stück auf Euch zu und bleibt liegen. An Proviant wird es Euch die nächste Zeit nicht fehlen. An Abwechslung schon.",
    "vertrieben": "Das Nashorn schnaubt, dreht ab und trampelt davon, mitten durch ein Gebüsch, das ihm nicht aus dem Weg geht. Danach gibt es das Gebüsch nicht mehr.",
    "flucht": "Ihr rennt im Zickzack, was gegen Nashörner helfen soll. Es hilft. Nach einer Weile verliert das Tier Euch aus den Augen und rammt zur Sicherheit noch einen Ameisenhügel.",
}


def tierkampf(e, brett, tier):
    """A120 modern: Kampf gegen ein Tier auf dem Brett eines vorhandenen Kampfs. Ausgänge won (erlegt), driven_off, fled."""
    k = e.kampf(brett)
    k.d["replace_enemies"] = [tier]
    return k


def baeren(e):
    """Bärenjunges und Bärin, Abschnitte 66 und 69 – gemeinsamer Zustand über Byte 8 von 66."""
    st = e.start()
    junges = e.wenn(C.zaehler(b8(66), "==", 2))
    st >> junges
    # --- das Junge
    t26 = e.text("E26", bild=("FEATS64.NVF", 29))
    verletzt = G.mehr_inhalt(e, G.zauber_kann(TIERE_HEILEN), C.flag("reise_bear_cub_healed", False))
    junges.true >> e.zaehler(b8(66), 1, op="set") >> verletzt
    verletzt.false >> t26
    m26 = e.mc("E27", "E28", "E29")
    t26 >> m26
    # A97 (Z-06): Junges mit verletzter Pfote – vierte Antwort Tiere heilen; danach lässt die Bärin die Gruppe ziehen
    tv = e.text(eigen=JUNGES_VERLETZT, bild=("FEATS64.NVF", 29))
    verletzt.true >> tv
    mv = e.mc("E27", "E28", "E29", "=die Pfote mit Tiere heilen versorgen?")
    tv >> mv
    stark = e.held("best", nach=("attribute", "strength"))
    m26.o1 >> stark
    e.kette(stark, e.text("E30", args=[stark.held]), e.minuten(30), e.item(45, 8), e.setze("reise_bear_cub_killed"))
    tolp = e.held("worst", nach=("skill", 30))
    m26.o2 >> tolp
    mv.o1 >> stark
    mv.o2 >> tolp
    ein, k, ok = G.zauber_versuch(e, TIERE_HEILEN, TIERE_AE, tv)
    mv.o4 >> ein
    ok.false >> tv
    e.kette(ok.true >> e.text(eigen=JUNGES_HEILEN.format(held="{hero:%s}" % k.id)), e.setze("reise_bear_cub_healed"),
            e.ap(60, ziel="ref", ref=k))
    wf_ein, wf_aus = G.wundfieber(e, tolp, 45)
    e.kette(tolp, e.text("E31", args=[tolp.held, f"{{hero:{tolp.id}:er}}", f"{{hero:{tolp.id}:ihn}}"]),
            e.le(-2, ziel="ref", ref=tolp), e.zustand("rabies", ziel="ref", ref=tolp, chance=5), wf_ein)
    e.kette(wf_aus, e.wert_aendern("skill", 30, "+2", ziel="ref", ref=tolp))
    # --- die Bärin; danach Tagebuch, Gruppe tot?, Byte 8 beider := 0
    schluss = e.tagebuch("A121")
    leer = e.wenn(C.helden("<=", 0))
    schluss >> leer
    null66 = e.zaehler(b8(66), 0, op="set")
    leer.true >> e.zaehler("game_travel_location_state", 1, op="set") >> null66
    leer.false >> null66
    null66 >> e.zaehler(b8(69), 0, op="set")
    allein = e.wenn(C.helden("<=", 1))
    # A97 (Z-06): Das Junge wurde geheilt – die Bärin lässt die Gruppe ziehen
    friedlich = e.wenn(C.flag("reise_bear_cub_healed"), C.flag("reise_bear_cub_killed", False))
    bild = e.bild("FEAT80.NVF", 6)
    junges.false >> bild >> friedlich
    friedlich.false >> allein
    friedlich.true >> e.text(eigen=BAERIN_FRIEDLICH) >> schluss
    tod_allein = G.sofort_tod(e)
    allein.true >> tod_allein
    tod_allein.true >> e.text("E34") >> e.le("=0") >> schluss
    # A91 modern (Forum E-20): allein reisend entkommt der Held schwer verletzt
    biss, offen = G.tierangriff(e, 20, 5, 1)
    tod_allein.false >> e.text(eigen=BAERIN_ALLEIN) >> biss
    for a in offen:
        a >> schluss
    t35 = e.text("E35")
    allein.false >> t35
    # A97 (T-39): Abrichten +6 besänftigt die Bärin, solange ihr Junges lebt; misslungen trifft ein Prankenhieb
    m35 = e.mc("E36", "E37", ("=" + ABRICHTEN_ANTWORT, [C.regel(G.MEHR_SCHALTER, False), C.flag("reise_bear_cub_killed", False)]))
    t35 >> m35
    ruhig = e.held("best", nach=("skill", ABRICHTEN))
    zaehmt = e.probe("skill", ABRICHTEN, mod=6, wer="ref", ref=ruhig)
    m35.o3 >> ruhig >> zaehmt
    e.kette(zaehmt.success, e.text(eigen=BAERIN_BESAENFTIGT.format(held=ruhig.held)), e.ap(10, ziel="ref", ref=ruhig), null66)
    hieb = e.text(eigen=BAERIN_GEREIZT.format(held=ruhig.held, ihn=G._p(ruhig, "ihn")))
    kampfwahl = e.notiz("Kampf")
    zaehmt.fail >> hieb >> e.le("-1W6", ziel="ref", ref=ruhig, grenze=1) >> kampfwahl

    def e38(o):
        return e.text("E38", args=[o.held, f"{{hero:{o.id}:seine}}", f"{{hero:{o.id}:ihn}}", f"{{hero:{o.id}:er}}", f"{{hero:{o.id}:ihn}}"])

    def angriff(wuerfel, zuschlag, mindest, nach, lohn, rasend=False):
        """Der Kampf: im Original nur erzählt (jeder Held verliert LE), A120 modern auf dem Kampfbrett."""
        erzaehlt = e.wenn(C.regel(TIERKAMPF_SCHALTER))
        ein, offen = G.tierangriff(e, wuerfel, zuschlag, mindest)
        erzaehlt.true >> ein
        for a in offen:
            a >> nach
        k = tierkampf(e, BAERIN_BRETT, BAERIN_RASEND if rasend else BAERIN)
        erzaehlt.false >> k
        if rasend:                        # sie flieht nie: „… könnt das Tier niederstrecken“
            k.won >> nach
        else:                             # das Junge schreit, sie läuft davon – oder sie ist gefallen
            k.port("driven_off") >> nach
            e.kette(k.won >> e.text(eigen=BAERIN_ERLEGT), e.item(45, BAERENFLEISCH), lohn)
        k.fled >> e.text(eigen=BAERIN_ABGEHAENGT) >> schluss
        return erzaehlt

    for flucht, wahl in ((True, m35.o1), (False, m35.o2)):
        opfer = e.held("best", nach=("value", "be"))
        wahl >> opfer
        if not flucht:
            kampfwahl >> opfer
        getoetet = e.wenn(C.flag("reise_bear_cub_killed"))
        opfer >> getoetet
        # Junges wurde getötet: die Bärin ist rasend
        ap40 = e.ap(40, verteilt=True)
        ap40 >> schluss
        t44 = e.text("E44")
        t44 >> ap40
        if flucht:
            t = e38(opfer)
            getoetet.true >> t
            m = e.mc("E39", "E40")
            t >> m
            tod = G.sofort_tod(e)
            m.o1 >> tod
            tod.true >> e.text("E41", args=[opfer.held, opfer.held]) >> e.le("=0", ziel="ref", ref=opfer) >> ap40
            tod.false >> e.text(eigen=baerin_eingeholt(opfer)) >> e.le("-(1W20+10)", ziel="ref", ref=opfer, grenze=1) >> ap40
            m.o2 >> e.text("E52", args=[opfer.held, f"{{hero:{opfer.id}:er}}"]) >> e.le("=1", ziel="ref", ref=opfer) >> angriff(20, -5, 5, t44, ap40, rasend=True)
        else:
            t = e.text("E45", args=[opfer.held])
            getoetet.true >> e.le(-4, ziel="ref", ref=opfer) >> t
            m = e.mc("E46", "E47")
            t >> m
            tod = G.sofort_tod(e)
            m.o1 >> tod
            tod.true >> e.text("E48", args=[opfer.held]) >> e.le("=0", ziel="ref", ref=opfer) >> ap40
            tod.false >> e.text(eigen=baerin_eingeholt(opfer)) >> e.le("-(1W20+10)", ziel="ref", ref=opfer, grenze=1) >> ap40
            m.o2 >> e.text("E49", args=[opfer.held]) >> angriff(20, -5, 5, t44, ap40, rasend=True)
        # Junges lebt: die Bärin läuft zu ihrem Jungen oder kämpft
        ap20 = e.ap(20, verteilt=True)
        ap20 >> schluss
        t54 = e.text("E54")
        t54 >> ap20
        if flucht:
            t = e38(opfer)
            getoetet.false >> t
            m = e.mc("E39", "E40")
            t >> m
            m.o1 >> e.text("E50", args=[opfer.held]) >> ap20
            m.o2 >> e.text("E51", args=[opfer.held]) >> angriff(12, -4, 7, t54, ap20)
        else:
            getoetet.false >> e.text("E53") >> angriff(12, -4, 7, t54, ap20)


def zureiten(e, weiter):
    """G21.1 (Forum B-64, Nutzerentscheidung 09.12.2026, A71 modern): der beste Reiter (Talent 12) reitet ein Rind ohne
    Sattel, bis es erschöpft zusammenbricht – Fleisch ohne Kampf (je Held ein Proviantpaket); misslungen: abgeworfen,
    1W6 LE. Liefert den ersten Knoten."""
    h = e.held("best", nach=("skill", 12))
    p = e.probe("skill", 12, mod=3, wer="ref", ref=h)
    h >> p
    p.success >> e.text(eigen=RIND_GERITTEN.format(held=h.held)) >> e.item(45, jeder=True) >> weiter
    p.fail >> e.text(eigen=RIND_ABGEWORFEN.format(held=h.held)) >> e.le("-1W6", ziel="ref", ref=h) >> weiter
    return h


def rinder(e, n):
    """Steppenrinder im Schatten (A83, A136): Byte 8 läuft 1 → 5 → 1, Ereignis bei 2. Modern (A71 aus) zusätzlich
    „ein Tier zureiten“ (`zureiten`)."""
    st = e.start()
    w = e.wenn(C.zaehler(b8(n), "==", 2))
    st >> w
    t = e.text("E13", bild=("FEATS64.NVF", 4))
    w.true >> t
    m = e.mc("E14", "E15", ("=" + RIND_ZUREITEN, C.regel("riding_without_use", False)), "E16")
    t >> m
    weiter = e.wenn(C.zaehler(b8(n), ">=", 5))
    weiter.true >> e.zaehler(b8(n), 1, op="set")
    weiter.false >> e.zaehler(b8(n), 1)
    w.false >> weiter
    m.o4 >> weiter
    m.o3 >> zureiten(e, weiter)
    fern = e.wenn(C.item(None, alle=[9, 10]), C.item(None, alle=[19, 10]), C.item(None, alle=[12, 13]), oder=True)
    m.o1 >> fern
    schuetze = e.held("best", nach=("skill", 7))
    fern.true >> schuetze
    schuetze >> e.text("E18", args=[schuetze.held]) >> weiter
    t17 = e.text("E17")
    fern.false >> t17
    m17 = e.mc("E15", "E16")
    t17 >> m17
    m17.o2 >> weiter
    sturm = e.text("E19", "E20")
    m.o2 >> sturm
    m17.o1 >> sturm
    e.kette(sturm, e.le("-(1W20-rs)"), e.ap(30, verteilt=True), weiter)


# A97 (Z-08): Solidirid – eine Regenbogenbrücke von zehn Schritt (2 AE je Schritt, also 20 AE); Z-07: Nihilatio (15 AE) –
# alle schweben, stoßen sich an der Kante ab und treiben hinüber
SOLIDIRID = 26
BRUECKE_AE = 20
NIHILATIO = 25
NIHILATIO_AE = 15


def bruecken_zauber(e, nummer, zurueck, erfolg, merker, vorher=None):
    """Über Schlucht oder Geröll mit Solidirid (20 AE) bzw. Nihilatio (15 AE): reicht die AE von niemandem, sagt das Spiel
    es und es geht zurück (zurueck); gelungen → Text erfolg (Zaubernder als %s), einmalig 20 AP für den Zaubernden
    (merker gilt für beide Sprüche), Ausgang ans Ereignis; misslungen → zurueck (die Meldung des Spruchs kam schon).
    Liefert (Eingang, Ausgang bei Erfolg)."""
    ein, k, ok = G.zauber_versuch(e, nummer, BRUECKE_AE if nummer == SOLIDIRID else NIHILATIO_AE, zurueck, vorher=vorher)
    t = e.text(eigen=erfolg % ("{hero:%s}" % k.id))
    ok.true >> t
    ap_ein, ap_aus = G.einmal_ap(e, merker, 20, ref=k)
    t >> ap_ein
    ok.false >> zurueck
    return ein, ap_aus


GEROELL_SOLIDIRID = ("%s breitet die Arme aus, und aus dem Nichts wächst eine schimmernde Brücke in allen Farben des "
                     "Regenbogens über die Geröllmassen. Vorsichtig, Schritt für Schritt, steigt Ihr hinüber; hinter Euch "
                     "verblasst das Leuchten, kaum dass der Letzte wieder festen Boden unter den Füßen hat. Der Weg durch die "
                     "Schlucht liegt frei vor Euch.")
GEROELL_NIHILATIO = ("%s spricht die Formel, und alle Schwere fällt von Euch ab. Lenken lässt sich ein solches Schweben "
                     "nicht – kein Wind trägt Euch, und kein Wille allein bewegt einen Körper, der nichts mehr wiegt. Also stoßt "
                     "Ihr Euch einer nach dem anderen kräftig vom festen Boden ab und treibt dicht über das lose Geröll hinweg; "
                     "wer zu zaghaft abgestoßen hat und auf der Stelle hängen bleibt, zieht sich an den größeren Brocken weiter. "
                     "Am anderen Ende kehrt die Schwere zurück, und Ihr steht wieder auf festem Grund. Der Weg durch die "
                     "Schlucht liegt frei vor Euch.")
SCHLUCHT_SOLIDIRID = ("%s murmelt die Formel und zieht mit beiden Händen einen Bogen in die Luft. Wo eben noch der Abgrund "
                      "gähnte, spannt sich eine schimmernde Brücke in allen Farben des Regenbogens über die Schlucht. Leise, "
                      "einer nach dem anderen, huscht Ihr hinüber. Als die Orks auf ihrem Posten das Glitzern bemerken, "
                      "verblasst die Brücke schon, und Ihr seid längst im Unterholz verschwunden.")
SCHLUCHT_NIHILATIO = ("%s spricht die Formel, und alle Schwere fällt von Euch ab. Doch steuern lässt sich ein solches Schweben "
                      "nicht: Es gibt keinen Wind, gegen den man sich stemmen, keinen Flügel, mit dem man lenken könnte – wer "
                      "keinen Halt hat, hängt hilflos in der Luft. Also stoßt Ihr Euch einer nach dem anderen kräftig von der "
                      "Felskante ab und treibt langsam und lautlos in gerader Linie über den Abgrund. Am anderen Rand bekommt "
                      "Ihr Wurzeln und Felsen zu fassen und zieht Euch hinüber, noch bevor die Wachen auf der Hängebrücke etwas "
                      "bemerken.")
SCHLUCHT_STELLE = ("Ein Stück abseits der Hängebrücke rücken die Felswände näher zusammen, kaum mehr als zehn Schritt von "
                   "Rand zu Rand, und ein Vorsprung verbirgt die Stelle vor den Blicken der Wachen.")


def schlucht_bruecke(e):
    """A111 (A97, Z-08/Z-07): Vor dem Umkehren über das Geröll der verschütteten Schlucht – mit Solidirid oder Nihilatio,
    nur wenn jemand einen der beiden kann. Liefert den Eingang (statt des Umkehrens)."""
    w = e.wenn(G.zauber_kann(SOLIDIRID), G.zauber_kann(NIHILATIO), oder=True)
    um = e.umkehren()
    mehr = G.mehr_inhalt(e)
    mehr.true >> w
    mehr.false >> um
    w.false >> um
    t = e.text(eigen="Die Geröllmassen türmen sich gut zehn Schritt weit vor Euch auf, lose und rutschig – kein Weg für "
                     "Fuß noch Huf. Doch wer die Kraft hat, eine Brücke aus Licht zu wirken oder die Schwere aufzuheben, "
                     "käme darüber hinweg.")
    m = e.mc(G.zauber_option("Mit Solidirid eine Brücke über das Geröll schlagen", SOLIDIRID),
             G.zauber_option("Mit Nihilatio über das Geröll schweben", NIHILATIO), "=Umkehren")
    w.true >> t >> m
    m.o3 >> um
    ein, _ = bruecken_zauber(e, SOLIDIRID, t, GEROELL_SOLIDIRID, "reise_a111_rainbow_bridge_ap")
    m.o1 >> ein
    ein, _ = bruecken_zauber(e, NIHILATIO, t, GEROELL_NIHILATIO, "reise_a111_rainbow_bridge_ap")
    m.o2 >> ein
    return mehr


def schlucht(e, bekannt):
    """Die Schlucht und die Lawine (A111, auch aus A110): Gefahrensinn +2 des ersten Helden; verschüttet für immer (`reise_a111_gorge_buried`)."""
    marke = e.engine("mark_section_known", bekannt)
    zu = e.wenn(C.flag("reise_a111_gorge_buried"))
    if bekannt == 111:
        e.kette(marke, e.engine("mark_point_known", 104), zu)
    else:
        marke >> zu
    # A97 (Z-08): statt umzukehren mit Solidirid über das Geröll
    bruecke = schlucht_bruecke(e)
    zu.true >> e.text("E8", bild=("FEATR64.NVF", 27)) >> e.text("E9", bild=("FEATR64.NVF", 28)) >> bruecke
    t8 = e.text("E8", bild=("FEATR64.NVF", 27))
    zu.false >> t8
    musik = e.ton(0x71)
    h = e.held("first")
    p = e.probe("skill", 50, mod=2, wer="ref", ref=h)
    e.kette(t8, e.bild("FEATR64.NVF", 28), musik, h, p)
    # Port-Ergänzung (Schalter A48): im Winter ist der Grund der Schlucht vereist – die Flucht über das Eis
    flucht = e.text("E11", args=[h.held])
    p.success >> flucht
    eis = e.wenn(C.regel(G.EIS_SCHALTER, False), C.welt("season", "winter"))
    weg = e.setze("reise_a111_gorge_buried")
    flucht >> eis
    eis.false >> weg
    eis_ein, eis_aus = G.eis_gruppe(
        e, 1, 'Doch der Grund der Schlucht ist von blankem Eis überzogen, auf dem Eure Stiefel kaum Halt finden. Hinter Euch donnert und poltert es – jetzt zählt jeder Schritt!', 'Der Grund der Schlucht ist von blankem Eis überzogen, doch Euer Zauber trägt Euch darüber hinweg wie über festen Fels. Ihr erreicht sicheren Boden, lange bevor die Steine heran sind.',
        lambda h, p: f"{h} hetzt in langen, federnden Sätzen über das Eis und bringt sich in Sicherheit.",
        lambda h, p: f"{h} rutscht aus und schlägt der Länge nach hin. Gerade noch rechtzeitig rappelt {p('er')} sich auf und "
                     f"entkommt den heranrollenden Steinen – nicht ohne ein paar schmerzhafte Treffer.")
    eis.true >> eis_ein
    eis_aus >> weg
    weg >> bruecke
    t12 = e.text("E12", "E13", args=[h.held, h.held, f"{{sex:{h.id}:SECTION3.LTX#14|SECTION3.LTX#15}}"])
    p.fail >> t12
    e.kette(t12, e.le("=1", ziel="ref", ref=h), e.setze("reise_a111_gorge_buried"), e.text("E16", args=[h.held]), bruecke)
    return marke, []


def ueberfall(e, n, von, kampf_von, kampf_sonst):
    """Überfall ohne Text: Kampf je nach Startkreuzung, Sieg → Byte 8 := 0."""
    st = e.start()
    r = e.wenn(C.von(von))
    st >> r
    k1, k2 = e.kampf(kampf_von), e.kampf(kampf_sonst)
    r.true >> k1
    r.false >> k2
    z = e.zaehler(b8(n), 0, op="set")
    k1.won >> z
    k2.won >> z


def gestalt_auf_dem_felsen(e, n):
    """Die Gestalt auf dem Felsen (A123; aus A122 ohne Byte-8-Änderung): nur mit Salamanderstein und `reise_figure_on_rock_appeared` = 0."""
    w = e.wenn(C.item(279), C.flag("reise_figure_on_rock_appeared", False))
    t = e.text("E27", bild=("FEATS64.NVF", 17))
    w.true >> t
    tb = e.tagebuch("A122")
    t >> tb
    if n is not None:
        tb >> e.zaehler(b8(n), 0, op="set")
    return w


def klirren(e):
    """Klirrende Rüstungen (A145, auch Vorspann der Lawinenstrecken): Text E49 des Blocks, Byte 8 von 145 := 0."""
    w = e.wenn(C.item_eins(*G.KLIRREND))
    w.true >> e.text("E49", bild=("FEATS64.NVF", 14)) >> e.zaehler(b8(145), 0, op="set")
    return w


def reh_abschnitt(e, n, alle=4):
    """Das Reh (G-Reh) bei jedem `alle`-ten Durchgang: Byte 8 läuft 1 … alle → 1, Ereignis bei 1."""
    st = e.start()
    w = e.wenn(C.zaehler(b8(n), "==", 1))
    st >> w
    ein, offen = G.reh(e)
    w.true >> ein
    rum = e.wenn(C.zaehler(b8(n), ">=", alle))
    for a in offen + [w.false]:
        a >> rum
    rum.true >> e.zaehler(b8(n), 1, op="set")
    rum.false >> e.zaehler(b8(n), 1)


def winterueberfall(e, n, von, kampf_von, kampf_sonst, anzahl=None):
    """Überfall im Winter: bei Byte 8 = 2 Kampf, sonst läuft der Zähler 1 → 2 → 3 → 4 → 1 weiter. Im Original bleibt
    Byte 8 nach dem Kampf stehen (Kampf bei jedem Winter-Durchgang, Schalter A47); modern läuft er weiter (2 → 3)."""
    st = e.start()
    winter = e.wenn(C.welt("season", "winter"))
    st >> winter
    zwei = e.wenn(C.zaehler(b8(n), "==", 2))
    winter.true >> zwei
    weiter = e.wenn(C.regel("winter_ambush_every_pass", False))
    weiter.true >> e.zaehler(b8(n), 1)
    r = e.wenn(C.von(von))
    zwei.true >> r
    for zweig, nr in ((r.true, kampf_von), (r.false, kampf_sonst)):
        k = e.kampf(nr, anzahl=anzahl)
        zweig >> k
        k.won >> weiter
        k.lost >> weiter
        k.fled >> weiter
    vier = e.wenn(C.zaehler(b8(n), ">=", 4))
    zwei.false >> vier
    vier.true >> e.zaehler(b8(n), 1, op="set")
    vier.false >> e.zaehler(b8(n), 1)


AEOLITUS = 77


def riesenbremsen(e, ein, modern):
    """A78: Animation, „nachsehen“ oder ausweichen; „Abwehrmaßnahmen“ = Heldenansicht (Original) bzw. Fackel anzünden
    (modern). Mit brennender Fackel (22) jeder Held 1–3 LE, sonst 2–6 LE und CH −2 für 48 Stunden."""
    ani = e._neu("media", kind="animation", file="FST78A.ACE", index=0)
    t = e.text("E1")
    m = e.mc("E2", "E3")
    e.kette(ein, ani, t, m)
    ani_b = e._neu("media", kind="animation", file="FST78B.ACE", index=0)
    t4 = e.text("E4")
    # A97 (Z-10): ein Windstoß mit Aeolitus bläst die Bremsen fort
    m4 = e.mc("E5", "E6", ("=einen Windstoß mit Aeolitus herbeirufen?", [C.regel(G.MEHR_SCHALTER, False), G.zauber_kann(AEOLITUS)]))
    m.o1 >> ani_b >> t4 >> m4
    ani_e = e._neu("media", kind="animation", file="FST78E.ACE", index=0)
    k, ok = G.zauber(e, AEOLITUS)
    m4.o3 >> k
    ok.false >> ani_e
    wind = e.text(eigen=f"{{hero:{k.id}}} reckt die Arme in die Höhe und ruft den Wind. Eine heulende Bö fegt über den Teich, "
                        "packt die summende Wolke und reißt sie mit sich fort, weit über das Schilf hinaus. Ehe sich die "
                        "Biester wieder gesammelt haben, seid Ihr längst vorüber.")
    ok.true >> wind
    ap_ein, _ = G.einmal_ap(e, "reise_a78_aeolitus_ap", 10, ref=k)
    wind >> ap_ein
    if modern:
        brennt = e.wenn(C.item(22))
        m4.o1 >> brennt
        brennt.true >> ani_e
        fackel = e.wenn(C.item(65))
        brennt.false >> fackel
        fackel.false >> ani_e
        frage = e.text(eigen="Ihr habt eine Fackel dabei. Mit ihrem Rauch ließen sich die Bremsen vielleicht vertreiben.")
        wahl = e.mc("=Die Fackel anzünden", "=Nichts tun")
        fackel.true >> frage >> wahl
        an = e.item_benutzen(65)
        wahl.o1 >> an >> ani_e
        an.not_found >> ani_e
        wahl.o2 >> ani_e
    else:
        m4.o1 >> e.heldenansicht() >> ani_e
    m4.o2 >> ani_e
    fackel = e.wenn(C.item(22))
    ani_e >> fackel
    fackel.true >> e.text("E7") >> e.le("-1W3")
    fackel.false >> e.text("E8") >> e.le("-(1W5+1)") >> e.wert_aendern("attribute", "charisma", -2, dauer=48)


# A97 (Z-09): Sturmgebrüll an den Schneewehen
SCHNEEWEHEN_FRAGE = "Ohne Schneeschuhe kommt Ihr durch die Wehen nicht weiter. Wollt Ihr"
SCHNEEWEHEN_ZAUBER = ("{held} reckt die Arme in den Wind und spricht die Formel. Ein tiefes Grollen antwortet aus den "
                      "Wolken, dann dreht der Wind und fährt wie ein Besen durch die Wehen.")
SCHNEEWEHEN_WIRKT = "Der Wind, den Euer Sturmgebrüll gebändigt hat, gehorcht noch immer und fährt wie ein Besen durch die Wehen."
SCHNEEWEHEN_GASSE = "Vor Euch tut sich eine Gasse im Schnee auf, gerade breit genug für die Gruppe. Ihr kommt ohne Schneeschuhe hindurch."
SCHNEEWEHEN_AP = 15


# A97 (T-27, Nutzerentscheidung 18.12.2026): In den Schneewehen sucht der beste Held den Weg, mit und ohne Schneeschuhe:
# Orientierung +2. Gelungen geht die Gruppe weiter (auch ohne Schneeschuhe), 30 AP beim ersten Mal je Abschnitt; misslungen
# verirrt sie sich: 1W6 Stunden, je Held 1W3 SP, mit 2 % Frostschäden, danach wie im Original.
SCHNEEWEHEN_PFAD = "Wer soll vorangehen und in diesem weißen Einerlei den Weg suchen?"
SCHNEEWEHEN_GEFUNDEN = ("{held} kneift die Augen gegen den Schnee zusammen, sucht die Felsnasen und Kuppen ab, die noch aus den "
                        "Wehen ragen, und findet schließlich den Verlauf des Pfades: dort, wo der Schnee etwas tiefer liegt, "
                        "weil darunter der Weg verläuft. Schritt für Schritt führt {hero_er} Euch hindurch.")
SCHNEEWEHEN_VERIRRT = ("{held} führt Euch tapfer voran, doch irgendwann stellt Ihr fest, dass Ihr im Kreis gelaufen seid – "
                       "Eure eigenen Spuren kreuzen den Weg. Stunden irrt Ihr durch die Wehen, bis Ihr den Pfad wiederfindet. "
                       "Die Kälte ist Euch bis in die Knochen gekrochen.")
SCHNEEWEHEN_ORIENTIERUNG_AP = 30


# A97 (T-25, Nutzerentscheidung 18.12.2026): Spuren lesen (Fährtensuchen +3, bester Held, 1 Stunde), je Ereignis einmal
SPUREN_AP_RAUCH = 30
SPUREN_AP_ADLER = 25
RAUCH_FRAGE = ("Im Gras am Wegesrand entdeckt Ihr frische Spuren: Abdrücke schwerer, genagelter Stiefel, viele Dutzend, "
               "die alle in dieselbe Richtung laufen – dem Rauch entgegen. Wollt Ihr")
RAUCH_GELUNGEN = ("{held} folgt den Spuren eine gute Stunde lang, kniet immer wieder nieder, zerreibt Erde zwischen den Fingern und "
                  "zählt die Abdrücke. Schließlich ist es klar: Hier ist ein Teil des Orkheeres entlanggezogen, und {hero_er} "
                  "weiß nun, auf welchen Wegen ihre Trupps marschieren. Der nächsten Orkpatrouille werdet Ihr ausweichen können.")
RAUCH_MISSLUNGEN = ("Eine Stunde lang folgt Ihr den Spuren, doch auf dem harten, steinigen Boden verlieren sie sich bald. Was "
                    "Ihr gefunden habt, verrät Euch nicht mehr, als dass hier sehr viele Orks entlanggezogen sind.")
ADLER_FRAGE = ("Der Adler kreist noch immer über derselben Stelle. Unterhalb der Felsen meint Ihr ein paar umgeknickte "
               "Sträucher zu erkennen. Wollt Ihr")
ADLER_GELUNGEN = ("{held} findet die Stelle, an der jemand vom Pfad abgekommen ist: abgerissene Zweige, eine Schleifspur im "
                  "Geröll, schließlich ein zerfetzter Mantel. Unter dem Adlerhorst liegt, was von einem abgestürzten Wanderer "
                  "geblieben ist. Seine Knochen haben die Tiere längst verstreut, doch sein Seil und ein Beutel mit Münzen "
                  "liegen noch zwischen den Steinen. Möge Boron seiner Seele gnädig sein.")
ADLER_MISSLUNGEN = ("Eine Stunde lang sucht Ihr zwischen den Felsen, doch außer ein paar Federn und den Knochen eines Murmeltiers "
                    "findet Ihr nichts. Der Adler kreist weiter, als wolle er Euch verspotten.")


def spuren_folgen(e, frage, merker, gelungen, misslungen, beute, weiter=None, antwort="den Spuren folgen?"):
    """A97 (T-25): Frage (endet mit „Wollt Ihr“) → „den Spuren folgen?“ / „weiterziehen?“, einmal je Ereignis (merker);
    Fährtensuchen +3 des besten Helden, 1 Stunde; gelungen beute(h) (Knotenliste). Liefert den Eingang."""
    mehr = G.mehr_inhalt(e, C.flag(merker, False))
    m = e.mc("=" + antwort, "=weiterziehen?")
    e.kette(mehr.true, e.text(eigen=frage), m)
    h = e.held("best", nach=("skill", G.FAEHRTENSUCHEN))
    p = e.probe("skill", G.FAEHRTENSUCHEN, mod=3, wer="ref", ref=h)
    e.kette(m.o1, e.setze(merker), e.stunden(1), h, p)
    ende = [e.kette(p.success, e.text(eigen=gelungen.format(held=h.held, hero_er=f"{{hero:{h.id}:er}}")), *beute(h)),
            e.kette(p.fail, e.text(eigen=misslungen))]
    if weiter is not None:
        for k in [mehr.false, m.o2] + ende:
            k >> weiter
    return mehr


def rauch_spuren(e):
    return spuren_folgen(e, RAUCH_FRAGE, "reise_a51_tracks_followed", RAUCH_GELUNGEN, RAUCH_MISSLUNGEN,
                         lambda h: [e.setze(G.ORKS_AUSWEICHEN), e.ap(SPUREN_AP_RAUCH, ziel="ref", ref=h)])


def anseilen_klettern(e):
    """G-Anseilen, danach A97 (T-23) die Kletterprobe ohne Seil. Liefert die offenen Ausgänge."""
    ein, offen = G.anseilen(e)
    e.start() >> ein
    k_ein, k_aus = G.ohne_seil_klettern(e)
    for a in offen:
        a >> k_ein
    return k_aus


# A97 (T-23, Nutzerentscheidung 18.12.2026): Beim Absturz (A142) stürzt nicht der Schlechteste in Gefahrensinn, sondern jeder
# Held klettert: Klettern +2, angeseilt −1; wer scheitert, stürzt (angeseilt 2W6 SP, sonst 3W6+4 wie im Original)
ABSTURZ_FLANKE = ("Der Pfad endet an einer schmalen, bröckeligen Felsflanke. Darunter gähnt ein Abgrund, so tief, dass Ihr den "
                  "Grund nur ahnen könnt. Es hilft nichts: Ihr müsst Euch einer nach dem anderen an Rissen und Vorsprüngen "
                  "entlanghangeln.")
ABSTURZ_SEIL = "Immerhin seid Ihr angeseilt – das Seil gibt Euch Halt, auch wenn jeder selbst klettern muss."
ABSTURZ_HEIL = "Schweißgebadet, aber unversehrt erreicht Ihr das Ende der Felsflanke."


ABSTURZ_GEWARNT = "{held} bleibt stehen und klopft mit dem Stiefel gegen den Fels. „Brüchig. Hier hält nichts, was nicht festgewachsen ist.“"


def absturz_klettern(e, weiter):
    """A97 (T-23): jeder Held klettert an der Felsflanke; liefert den Eingang, danach → weiter."""
    seil = e.wenn(C.flag("reise_roped_up_in_mountains"))
    t = e.text(eigen=ABSTURZ_FLANKE, bild=("FEATS64.NVF", 25))
    # 2a (Nutzerentscheidung 18.12.2026): verdeckte Probe Gefahrensinn +2 des Besten – gewarnt ist jede Kletterprobe um 2 leichter
    gefahr = e.probe("skill", G.GEFAHRENSINN, mod=2)
    e.kette(t, e.zaehler("tmp_fallen", 0, op="set"), e.zaehler("tmp_danger_warned", 0, op="set"), gefahr)
    gefahr.fail >> seil
    e.kette(gefahr.success >> e.text(eigen=ABSTURZ_GEWARNT.format(held=gefahr.held)), e.zaehler("tmp_danger_warned", 1, op="set"),
            seil)
    r = e.je_held(100)
    seil.true >> e.text(eigen=ABSTURZ_SEIL) >> r
    seil.false >> r
    angeseilt = e.wenn(C.flag("reise_roped_up_in_mountains"))
    r.hit >> angeseilt
    t35 = e.text("E35", args=[r.held, f"{{hero:{r.id}:er}}"])
    for weiche, mods in ((angeseilt.true, (-1, -3)), (angeseilt.false, (2, 0))):
        gewarnt = e.wenn(C.zaehler("tmp_danger_warned", "==", 1))
        weiche >> gewarnt
        for port, mod in ((gewarnt.false, mods[0]), (gewarnt.true, mods[1])):
            pr = e.probe("skill", G.KLETTERN, mod=mod, wer="ref", ref=r)
            port >> pr
            pr.fail >> t35
    tb = e.tagebuch("A123", args=[r.held])
    gestuerzt = e.wenn(C.flag("reise_roped_up_in_mountains"))
    e.kette(t35, e.zaehler("tmp_fallen", 1), gestuerzt)
    gestuerzt.true >> e.text("E36", args=[f"{{hero:{r.id}:seinen}}", r.held]) >> e.le("-2W6", ziel="ref", ref=r, grenze=3) >> tb
    fall = e.le("-(3W6+4)", ziel="ref", ref=r)
    gestuerzt.false >> fall
    lebt = e.wenn(C.wert("le", r, ">", 0))
    fall >> lebt
    lebt.true >> e.text("E37", args=[r.held, "{text:SECTION3.LTX#38}"]) >> tb
    lebt.false >> e.text("E37", args=[r.held, "{text:SECTION3.LTX#39|" + f"{{hero:{r.id}:ihn}}" + "}"]) >> tb
    keiner = e.wenn(C.zaehler("tmp_fallen", "==", 0))
    r.after >> keiner
    keiner.true >> e.text(eigen=ABSTURZ_HEIL) >> weiter
    keiner.false >> weiter
    return t


# A97 (AS-1, Nutzerentscheidung 22.12.2026): der Wegstein vor dem Zwergenstollen (A110) – Alte Sprachen +2, je Zwerg 1 leichter
ALTE_SPRACHEN = 33

WEGSTEIN = "reise_dwarf_tunnel_stone_read"      # 0 nicht versucht, 1 nicht verstanden, 2 gelesen
WEGSTEIN_AP = 30
WEGSTEIN_TEXT = {
    "auftakt": "Neben dem Eingang lehnt ein Stein an der Bergwand, hüfthoch und so dick mit Moos bewachsen, dass Ihr ihn beinahe für ein "
               "Stück Fels gehalten hättet. {held} kratzt mit dem Messer eine Ecke frei. Darunter kommen Zeichen zum Vorschein: "
               "gerade, tief eingeschlagene Kerben ohne eine einzige Rundung, wie sie nur jemand macht, der sein Leben lang mit "
               "Hammer und Meißel gearbeitet hat. „Angram“, murmelt {held}. „Die alte Schrift der Zwerge. Hier wollte "
               "jemand, dass man es liest, bevor man hineingeht – und nicht danach.“",
    "gelesen": "Bedächtig fährt {held} mit dem Finger die Kerben entlang, Zeile um Zeile, und liest stockend vor:\n„Wanderer, der du "
               "Beine hast und Verstand: Dieser Stollen gehörte Garbosch, Sohn des Gandrim. Vierzig Winter grub er nach Silber. "
               "Er fand Kies. Beim zwölften Stempel links steht der Berg auf einem einzigen Balken, denn Garbosch war geizig mit "
               "dem Holz. Tritt ihn nicht. Garboschs Schwager hat ihn getreten.“\nDarunter steht, in kleinerer Schrift und "
               "sichtlich von anderer Hand: „Es war ein guter Schwager.“",
    "nicht": "{held} fährt mit dem Finger die Kerben entlang, runzelt die Stirn, setzt noch einmal von vorn an und tritt schließlich "
             "einen Schritt zurück, als würde der Stein aus der Ferne verständlicher. „Es geht um einen Balken“, verkündet {er}. "
             "„Oder um einen Schwager. Und hier, dieses Wort, das heißt ‚sicher‘.“ {Er} zögert. „Oder ‚nicht sicher‘. Eines von "
             "beiden.“",
    "vorbei": "Im Schein Eures Lichts zählt {held} halblaut die Stempel mit. „… zehn, elf …“ Vor dem zwölften hebt {er} die Hand. "
              "Links ragt ein Balken schräg in den Gang, dünn wie ein Handgelenk, und über ihm hängt der Fels in Platten, die "
              "leise knirschen, wenn man zu laut atmet. Niemand atmet laut. Einer nach dem anderen schiebt Ihr Euch seitwärts "
              "an Garboschs Sparsamkeit vorbei.\nDahinter endet der Stollen schon nach zwanzig Schritt vor einer glatten Wand. "
              "An ihr lehnt eine Spitzhacke, der Stiel längst zerfallen, und in den Fels ist ein letztes Wort geschlagen, das "
              "auch ohne Kenntnis des Angram verständlich ist. Es ist kein schönes Wort. Ihr macht kehrt und seid froh, als Ihr "
              "wieder den Himmel seht.",
    "getreten": "Im Schein Eures Lichts zählt {held} halblaut die Stempel mit. „… neun, zehn …“ – „War das nicht schon der elfte?“, fragt "
                "jemand von hinten.",
}


def wegstein(e, weiter):
    """Vor dem Stollen: einmal lesen; alle Wege → weiter. Liefert den Eingang."""
    neu = G.mehr_inhalt(e, C.zaehler(WEGSTEIN, "==", 0))
    neu.false >> weiter
    h = e.held("best", nach=("skill", ALTE_SPRACHEN))
    neu.true >> h
    h.none >> weiter
    namen = dict(held=h.held, er=G._p(h, "er"), Er=G._p(h, "Er"))
    pr = e.probe("skill", ALTE_SPRACHEN, mod_expr="2-count_class(6)", wer="ref", ref=h)
    h >> e.text(eigen=WEGSTEIN_TEXT["auftakt"].format(**namen)) >> pr
    e.kette(pr.success >> e.text(eigen=WEGSTEIN_TEXT["gelesen"].format(**namen)), e.zaehler(WEGSTEIN, 2, op="set"),
            e.ap(WEGSTEIN_AP, ziel="ref", ref=h), weiter)
    e.kette(pr.fail >> e.text(eigen=WEGSTEIN_TEXT["nicht"].format(**namen)), e.zaehler(WEGSTEIN, 1, op="set"), weiter)
    return neu


def stollen_gewarnt(e, einsturz):
    """Im Stollen: wer die Warnung gelesen hat, umgeht den brüchigen Stempel mit Gefahrensinn −4; sonst → einsturz."""
    weiss = G.mehr_inhalt(e, C.zaehler(WEGSTEIN, "==", 2))
    weiss.false >> einsturz
    pr = e.probe("skill", G.GEFAHRENSINN, mod=-4)
    weiss.true >> pr
    e.kette(pr.success >> e.text(eigen=WEGSTEIN_TEXT["vorbei"].format(held=pr.held, er=G._p(pr, "er"))), e.minuten(30),
            e.zaehler(b8(110), 70, op="set"))
    pr.fail >> e.text(eigen=WEGSTEIN_TEXT["getreten"].format(held=pr.held)) >> einsturz
    return weiss


# A97 (MK-1, Nutzerentscheidung 22.12.2026): die fahle Stille (A248) mit Magiekunde verstehen
STILLE_MERKER = "reise_pale_silence_understood"
STILLE_AP = 10
STILLE = {
    "erkannt": "{held} bleibt stehen, geht in die Hocke und hält die flache Hand dicht über den Boden, ohne ihn zu berühren. Als {er} "
               "wieder aufsteht, ist {er} blass. Weil kein Laut über die Lippen dringt, kratzt {er} die Worte mit einem Zweig in "
               "den Staub: HIER IST VOR LANGER ZEIT ETWAS GEWIRKT WORDEN, DAS MAN BESSER GELASSEN HÄTTE. Und darunter: GEHT "
               "LANGSAM. FASST NICHTS AN.\nIhr geht langsam. Ihr fasst nichts an. Schritt für Schritt setzt Ihr die Füße genau in "
               "{seine} Spuren, bis irgendwo vor Euch ein Vogel ruft. Noch nie hat Euch ein so gewöhnliches Geräusch so gefreut.",
    "bekannt": "Wieder verschluckt die Stille jeden Laut. Doch diesmal wisst Ihr, was sie ist. Hintereinander, mit angelegten Armen und "
               "ohne etwas zu berühren, geht Ihr hindurch, bis Ihr Eure eigenen Schritte wieder hört.",
    "kraft": "Ganz umsonst war der stumme Weg nicht: Wer unter Euch die Astralkraft zu lenken weiß, spürt noch eine Weile ein "
             "Kribbeln in den Fingerspitzen. Was hier seit Menschengedenken ungenutzt in der Luft hing, hat sich ein neues Zuhause "
             "gesucht.",
}
STILLE_AE = "+1W6"
ZAUBERKUNDIGE = [7, 8, 9, 10, 11, 12]


def stille_verstehen(e, wahl):
    """Magiekunde +3 des Besten: gefahrlos hindurch, beim ersten Mal 10 AP je Held und 1W6 AE je Zauberkundigem; sonst → wahl (wie im Original)."""
    mehr = G.mehr_inhalt(e)
    mehr.false >> wahl
    kennt = e.wenn(C.flag(STILLE_MERKER))
    mehr.true >> kennt
    kennt.true >> e.text(eigen=STILLE["bekannt"])
    pr = e.probe("skill", G.MAGIEKUNDE, mod=3)
    kennt.false >> pr
    e.kette(pr.success >> e.text(eigen=STILLE["erkannt"].format(held=pr.held, er=G._p(pr, "er"), seine=G._p(pr, "seine"))),
            e.setze(STILLE_MERKER), e.ap(STILLE_AP), e.held("first", typen=ZAUBERKUNDIGE), e.text(eigen=STILLE["kraft"]),
            jeder := e.jeder(typen=ZAUBERKUNDIGE))
    jeder.each >> e.ae(STILLE_AE, ziel="ref", ref=jeder)
    pr.fail >> wahl
    return mehr


# A97 (FZ-5): mit dem Hundeschlitten (reise_eigene.py, Zeitgeber `dog_sled`) durch die Schneewehen
SCHLITTEN_WEHEN = ("Vor Euch türmen sich die Schneewehen mannshoch über den Weg. Die Hunde sehen das anders: Für sie ist das kein Hindernis, "
                   "sondern der Grund, aus dem es Hunde gibt. Mit hängenden Zungen und wehenden Ruten pflügen sie hinauf, der "
                   "Schlitten schwebt einen Herzschlag lang über dem Kamm, jemand schreit, und dann saust Ihr auf der anderen "
                   "Seite wieder hinunter.")


def schneewehen_weg(e, n, weiter):
    """A97 (T-27): Orientierung +2 des besten Helden; liefert den Eingang (gelungen: Ende des Ereignisses, sonst → weiter)."""
    mehr = G.mehr_inhalt(e)
    mehr.false >> weiter
    h = e.held("best", nach=("skill", G.ORIENTIERUNG))
    p = e.probe("skill", G.ORIENTIERUNG, mod=2, wer="ref", ref=h)
    e.kette(mehr.true, h, p)
    ap_ein, _ = G.einmal_ap(e, f"reise_snowdrift_{n}_orientation_ap", SCHNEEWEHEN_ORIENTIERUNG_AP, ref=h)
    e.kette(p.success, e.text(eigen=SCHNEEWEHEN_GEFUNDEN.format(held=h.held, hero_er=f"{{hero:{h.id}:er}}")), ap_ein)
    e.kette(p.fail, e.text(eigen=SCHNEEWEHEN_VERIRRT.format(held=h.held)), e.stunden("1W6"), e.le("-1W3"),
            e.zustand("frostbite", chance=2), weiter)
    return mehr


def schneewehen(e, n):
    """Schneewehen (A181, A209): nur im Winter; ohne Schneeschuhe an allen Füßen dreht die Gruppe um."""
    st = e.start()
    winter = e.wenn(C.welt("season", "winter"))
    st >> winter
    t = e.text("E5", bild=("FEATS64.NVF", 21))
    # Jeder Held trägt Schneeschuhe (52) an den Füßen? Ein Held ohne sie: umkehren. Port (D4): Über Eis wirkt wie
    # Schneeschuhe
    ohne = e.held("first", traegt={"items": [52], "slot": "body", "negate": True}, ohne_zustand="ice_walk")
    schlitten = G.mehr_inhalt(e, C.zeitgeber("dog_sled"))
    winter.true >> schlitten
    schlitten.true >> e.text(eigen=SCHLITTEN_WEHEN)
    schlitten.false >> t >> e.heldenleiste() >> schneewehen_weg(e, n, ohne)
    # A97 (Z-09): Sturmgebrüll dreht den Wind und bläst eine Gasse durch die Wehen (3 AE; wirkt er schon, ohne Spruch);
    # 15 AP beim ersten Mal
    wirkt = G.sturm_wirkt(e)
    ohne >> wirkt
    gasse = e.text(eigen=SCHNEEWEHEN_GASSE)
    ap_ein, _ = G.einmal_ap(e, "reise_storm_roar_snowdrift_ap", SCHNEEWEHEN_AP)
    gasse >> ap_ein
    wirkt.true >> e.text(eigen=SCHNEEWEHEN_WIRKT) >> gasse
    kann = G.mehr_inhalt(e, G.zauber_kann(G.STURMGEBRUELL))
    wirkt.false >> kann
    umkehr = e.umkehren()
    kann.false >> umkehr
    frage = e.text(eigen=SCHNEEWEHEN_FRAGE)
    m = e.mc("=umkehren?", "=den Wind mit Sturmgebrüll drehen?")
    kann.true >> frage >> m
    m.o1 >> umkehr
    ein, k, ok = G.zauber_versuch(e, G.STURMGEBRUELL, G.STURMGEBRUELL_AE, frage)
    m.o2 >> ein
    ok.true >> e.text(eigen=SCHNEEWEHEN_ZAUBER.format(held="{hero:%s}" % k.id)) >> gasse
    ok.false >> umkehr


def ueberfall_einmalig(e, n, von, kampf_von, kampf_sonst, anzahl=None, param=None):
    """Überfall, einmalig (Byte 8 := 0 vorab, auch bei Niederlage)."""
    st = e.start()
    r = e.wenn(C.von(von))
    e.kette(st, e.zaehler(b8(n), 0, op="set"), r)
    r.true >> e.kampf(kampf_von, anzahl=anzahl, param=param)
    r.false >> e.kampf(kampf_sonst, anzahl=anzahl, param=param)


def kraut_fest(e, n, anzahl):
    """Wirselkraut mit fester Anzahl, Erschwernis aus Byte 8 des eigenen Abschnitts (× 3 + 5)."""
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(n)}*3+5")
    st >> p
    it = e.item(61, anzahl)
    p.success >> it
    p.crit >> it
    t = e.text("A3", args=[p.held, it.anzahl, "{plural:" + it.id + ":|en}"])
    it >> t
    erh = e.zaehler(b8(n), 1, max=41)
    t >> erh
    p.fail >> erh


# A97 (3a, Nutzerentscheidung 18.12.2026): der Wilderer an A55 (statt des Luchses aus T-25). {held} = Spurenleser, Springer
# bzw. wer ihn fesselt
WILDERER_AP_SPUR = 30
WILDERER_AP_SPRUNG = 20
WILDERER_AP_FESSELN = 15
WILDERER_LOHN = 100        # zehn Silbertaler
WILDERER = {
    "schlinge": "Neben dem Kadaver entdeckt Ihr etwas, das nicht in den Wald gehört: eine Schlinge aus dünnem Draht, geschickt "
                "zwischen zwei Wurzeln gespannt. Der Steinbock hat sich darin verfangen und ist elend verhungert. Vom Baum daneben "
                "führen frische Stiefelspuren ins Unterholz. Wollt Ihr",
    "zerstoert": "Ihr reißt die Schlinge aus dem Boden und biegt den Draht zu einem nutzlosen Knäuel zusammen. Hier wird sich "
                 "kein Tier mehr verfangen.",
    "verloren": "Eine Weile folgt {held} den Abdrücken durch Farn und Unterholz, doch auf einem Teppich aus trockenem Laub "
                "verliert sich die Spur. Nach einer Stunde gebt Ihr auf und kehrt zum Weg zurück.",
    "lager": "{held} führt Euch eine gute Stunde lang durch das Unterholz, immer den Abdrücken nach: hier ein geknickter Zweig, "
             "dort ein Stiefelabdruck im Moos. Schließlich riecht Ihr Rauch. Auf einer kleinen Lichtung sitzt ein verwahrloster "
             "Kerl an einem Feuer und zieht einem Hasen das Fell ab. Neben ihm liegen zwei erlegte Rehe und ein Bündel "
             "Drahtschlingen. Er hat Euch noch nicht bemerkt. Wollt Ihr",
    "gepackt": "Mit einem Satz ist {held} über dem Feuer und reißt den Wilderer zu Boden. Der Kerl zappelt, flucht und schlägt "
               "um sich, doch {held} hält ihn eisern fest.",
    "entkommen": "{held} springt – doch eine Wurzel hakt sich um {seinen} Stiefel, und {er} landet der Länge nach im Farn. Der "
                 "Wilderer ist auf und davon, ehe Ihr ihm nachsetzen könnt. Zurück bleiben nur seine Beute und das Feuer.",
    "gefesselt": "{held} schlingt dem Wilderer einen Strick um die Handgelenke und zieht den Knoten fest. Ihr seid kaum ein paar "
                 "Schritte mit ihm gegangen, da tritt ein Mann in grünem Wams zwischen den Bäumen hervor, einen Bogen über der "
                 "Schulter: der Förster, der diesem Kerl schon seit Wochen nachstellt. Erfreut nimmt er Euch den Gefangenen ab "
                 "und drückt Euch zehn Silbertaler in die Hand. „Die Belohnung – Ihr habt sie Euch redlich verdient.“",
    "entwischt": "{held} schnürt dem Wilderer die Hände zusammen, so gut es eben geht. Ihr nehmt ihn in die Mitte und macht Euch "
                 "auf den Rückweg. Doch nach wenigen Minuten, in einer unbeobachteten Sekunde, hat der Kerl die Handgelenke aus "
                 "dem lockeren Knoten gewunden – und ist mit einem Satz im Unterholz verschwunden.",
    "laufen": "Ihr lasst den Mann bei seinem Feuer sitzen und schleicht Euch davon. Soll sich der Förster um ihn kümmern.",
}


def wilderer(e, weiter):
    """3a: Schlinge am toten Steinbock, einmal (`reise_a55_poacher_met`); Fährtensuchen +3, Körperbeherrschung des gewählten
    Helden, verdeckt Fesseln des Besten. Liefert den Eingang; danach → weiter."""
    w = G.mehr_inhalt(e, C.flag("reise_a55_poacher_met", False))
    w.false >> weiter
    m = e.mc("=den Spuren folgen?", "=die Schlinge zerstören und weiterziehen?")
    e.kette(w.true >> e.setze("reise_a55_poacher_met"), e.text(eigen=WILDERER["schlinge"]), m)
    m.o2 >> e.text(eigen=WILDERER["zerstoert"]) >> weiter
    spur = e.probe("skill", G.FAEHRTENSUCHEN, mod=3)
    m.o1 >> e.stunden(1) >> spur
    spur.fail >> e.text(eigen=WILDERER["verloren"].format(held=spur.held)) >> weiter
    m2 = e.mc("=Euch auf ihn stürzen?", "=ihn laufen lassen und zum Weg zurückkehren?")
    e.kette(spur.success >> e.ap(WILDERER_AP_SPUR, ziel="ref", ref=spur), e.text(eigen=WILDERER["lager"].format(held=spur.held)), m2)
    m2.o2 >> e.text(eigen=WILDERER["laufen"]) >> weiter
    h = e.held("choose")
    m2.o1 >> h
    h.none >> weiter
    sprung = e.probe("skill", G.KOERPERBEHERRSCHUNG, mod=0, wer="ref", ref=h)
    h >> sprung
    sprung.fail >> e.text(eigen=WILDERER["entkommen"].format(held=h.held, seinen=G._p(h, "seinen"), er=G._p(h, "er"))) >> weiter
    fessel = e.probe("skill", G.FESSELN, mod=0)
    e.kette(sprung.success >> e.text(eigen=WILDERER["gepackt"].format(held=h.held)), e.ap(WILDERER_AP_SPRUNG, ziel="ref", ref=h), fessel)
    fessel.fail >> e.text(eigen=WILDERER["entwischt"].format(held=fessel.held)) >> weiter
    e.kette(fessel.success >> e.text(eigen=WILDERER["gefesselt"].format(held=fessel.held)), e.geld(f"+{WILDERER_LOHN}"),
            e.ap(WILDERER_AP_FESSELN, ziel="ref", ref=fessel), weiter)
    return w


def datei():
    d = Datei("reise_abschnitte", "static", kuerzel=REISE, prefix="reise", doku=DOKU)

    def ev(n, titel, wo, notiz=""):
        return d.ereignis(f"A{n}", titel, block=BLOCK.get(n), wo=wo, notiz=notiz)

    # ------------------------------------------------------------------ A0
    e = ev(0, "Rondra-Geweihte gegen fünf Orks / der Waffenbehängte", "Abschnitt 0 (Kvirasim 1 – 92), nur aus Richtung 1 (Kvirasim)",
           "Doku sagt „+300 AP für die Gruppe“; das Original gibt jedem Helden 300 AP.")
    st = e.start()
    von = e.wenn(C.von(1))
    st >> von
    pa = e.wenn(C.phase("start"), C.flag("reise_a0_rondra_priestess_met", False))
    von.true >> pa
    s1 = e.setze("reise_a0_rondra_priestess_met")
    pa.true >> s1
    neu = e.wenn(C.wert("ap", "average", "<", 101))
    s1 >> neu

    def rondra_kampf(erfahren):
        """Begegnung bis zum Sieg über die Orks. erfahren (A73 modern, G21.1 Forum B-18): nur Dank, keine Leihgabe."""
        t0 = e.text("E0")
        m0 = e.mc("E2", "E1")
        t0 >> m0
        t3 = e.text("E3", bild=("FEATS64.NVF", 28))
        m0.o1 >> t3
        m1 = e.mc("E4", "E5")
        t3 >> m1
        k = e.kampf(131)
        m1.o1 >> k
        if erfahren:
            k.won >> e.text(eigen=RONDRA_DANK, bild=("FEATS64.NVF", 30))
            return t0
        # A72 modern (G21.1, Forum B-17): die Göttin warnt vor Gift und Hieben gegen Fliehende; wer gewarnt ist, trägt
        # den Zustand `rondra_loan`, ehrloses Kämpfen setzt `dishonourable` (Kampfregeln)
        warnt = e.wenn(C.regel("rondra_loan_unconditional", False))
        k.won >> warnt
        gabe = e.ap(300)
        warnt.false >> e.text("E7", "E8", "E9", bild=("FEATS64.NVF", 30)) >> gabe
        rede = e.text("E7", "E8", bild=("FEATS64.NVF", 30))
        warnt.true >> rede
        e.kette(rede, e.text(eigen=RONDRA_WARNUNG, bild=("FEATS64.NVF", 30)), e.zustand("rondra_loan"),
                e.text("E9", bild=("FEATS64.NVF", 30)), gabe)
        e.kette(gabe, e.setze("reise_rondra_blessing_active"), e.tagebuch("A117"))
        return t0

    neu.true >> rondra_kampf(False)
    erfahren = e.wenn(C.regel("rondra_fight_beginners_only", False))
    neu.false >> erfahren
    erfahren.true >> rondra_kampf(True)
    pb = e.wenn(C.phase("end"), C.zaehler(b8(0), "==", 50))
    pa.false >> pb
    z = e.zaehler(b8(0), 0, op="set")
    pb.true >> z
    t10 = e.text("E10", bild=("FEAT80.NVF", 0))
    z >> t10
    m2 = e.mc("E11", "E12")
    t10 >> m2
    dl = e.dialog(130)
    m2.o1 >> dl
    w = e.wenn(C.flag("reise_a0_armed_man_talked_to"))
    e.kette(dl, e.minuten(30), w)
    w.true >> e.text("E13")

    # ------------------------------------------------------------------ A1/A2 Kesselhändler
    for n, von_a, eigen, andere in ((1, 92, 1, 2), (2, 33, 2, 1)):
        e = ev(n, "Der Kesselhändler / der tote Kesselschmied" + (" (Gegenrichtung)" if n == 2 else ""),
               f"Abschnitt {n} ({'22 – 92' if n == 1 else '22 – 33'})")
        st = e.start()
        a = e.wenn(C.von(von_a), C.flag("reise_a1_kettle_seller_met", False))
        st >> a
        t = e.text("E14", bild=("FEATS64.NVF", 47))
        a.true >> t
        frage, jm = e.janein("E15")
        e.kette(t, e.setze("reise_a1_kettle_seller_met"), e.dialog(131), e.minuten(30), e.zaehler(b8(eigen), -2), e.zaehler(b8(andere), -1), frage)
        geld = e.wenn(C.geld(">=", 120))
        jm.o1 >> geld
        geld.true >> e.geld(-120) >> e.item(295)
        geld.false >> e.text("E16")
        # b) toter Kesselschmied
        b = e.wenn(C.flag("reise_a1_kettle_seller_met"))
        a.false >> b
        h = e.held("first")
        b.true >> h
        tb, jb = e.janein("E17", args=[h.held], bild=("FEATS64.NVF", 48))
        h >> tb
        leiche = e.text("E18")
        ja = e.setze("reise_a1_kettle_seller_met", False)
        jb.o1 >> ja
        e.kette(ja, e.zaehler(b8(eigen), -1), e.stunden(1), leiche)
        mb = e.mc("E51", "E52")
        leiche >> mb
        mb.o1 >> e.stunden(2) >> e.gott(5, 40) >> e.text("E53")
        mb.o2 >> e.gott(5, -100) >> e.gott(2, -40) >> e.text("E54")

    # ------------------------------------------------------------------ A3 Wirselkraut
    e = ev(3, "Wirselkraut am Wegesrand", "Abschnitt 3 (33 – 34), auf halber Strecke (Byte 8 = 1–40), jede Richtung, bei jedem Durchgang")
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(3)}*3+5")
    st >> p
    it = e.item(61, "1W6")
    p.success >> it
    t = e.text("A3", args=[p.held, it.anzahl, "{plural:" + it.id + ":|en}"])
    it >> t
    erh = e.zaehler(b8(3), 1, max=40)
    t >> erh
    p.fail >> erh
    p.crit >> it

    # ------------------------------------------------------------------ A4/A5 Orküberfall
    for n, von_a, kampf in ((4, 34, 2), (5, 36, 1)):
        e = ev(n, "Orküberfall (wachsend)" + (", Gegenrichtung" if n == 5 else ""), f"Abschnitt {n} ({'34 – 35' if n == 4 else '35 – 36'}), aus Richtung {von_a}, Phase Ende", "Gegnerzahl = Byte 8 × 2 − 100, ab Byte 8 = 56 fest 12 (2, 4, 6 … 12). Byte 8 der Abschnitte 4, 5, 30 zählen gemeinsam hoch.")
        st = e.start()
        w = e.wenn(C.von(von_a), C.phase("end"))
        st >> w
        z4, z5, z30 = e.zaehler(b8(4), 1), e.zaehler(b8(5), 1), e.zaehler(b8(30), 1)
        w.true >> z4
        e.kette(z4, z5, z30, e.kampf(kampf, anzahl=f"min({b8(n)}*2-100, 12)"))

    # ------------------------------------------------------------------ A6 Antilope
    e = ev(6, "Die Halmar-Antilope", "Abschnitt 6 (36 – 37), auf halber Strecke, einmalig (Byte 8 1 → 0)",
           "Kampf gegen 2 Waldlöwen (Gruppe unter 4 Helden) bzw. 3.")
    st = e.start()
    z = e.zaehler(b8(6), -1)
    st >> z
    t, m = e.janein("E19", bild=("FEATS64.NVF", 41))
    z >> t
    richt = e.wenn(C.von(36))
    m.o1 >> richt
    wenige = "2+min(party_size/4, 1)"
    k45 = e.kampf(45, anzahl=wenige)
    k44 = e.kampf(44, anzahl=wenige)
    richt.true >> k45
    richt.false >> k44
    beute = e.stunden(2)
    k45.won >> beute
    k44.won >> beute
    beute >> e.item(45, 15)

    # ------------------------------------------------------------------ A7 Elfen
    e = ev(7, "Zwei Elfen am Baum", "Abschnitt 7 (37 – 38), aus Richtung 37, auf halber Strecke, einmalig (Byte 8 1 → 0)")
    st = e.start()
    w = e.wenn(C.von(37))
    st >> w
    z = e.zaehler(b8(7), -1)
    w.true >> z
    h = e.held("best", nach=("skill", 51))
    z >> h
    t = e.text("E20", args=[h.held], bild=("FEATS64.NVF", 42))
    h >> t
    h.none >> t
    m = e.mc("E21", "E22", "E23")
    t >> m
    k = e.kampf(46)
    m.o3 >> k
    gr = e.text("E24")
    m.o2 >> gr
    m2 = e.mc("E25", "E26", "E27")
    gr >> m2
    m2.o3 >> k
    erst = e.held("first")
    m2.o2 >> erst
    erst >> e.text("E28", args=[erst.held])

    # ------------------------------------------------------------------ A8/A9 Patrouille
    for n, var_von in ((8, {38: 4, 2: 3}), (9, {3: 1, 39: 2})):
        e = ev(n, "Patrouille (Büttel aus Gashok / Garde)", f"Abschnitt {n} ({'2 – 38' if n == 8 else '3 – 39'}), auf halber Strecke (Byte 8 = 1)")
        st = e.start()
        (k1, v1), (k2, v2) = var_von.items()
        w = e.wenn(C.von(k1))
        st >> w
        for zweig, var in ((w.true, v1), (w.false, v2)):
            ein, offen = G.patrouille(e, var)
            zweig >> ein
            fertig = e.wenn(C.flag("game_patrol_defeated"))
            for a in offen:
                a >> fertig
            fertig.true >> e.zaehler(b8(n), 0, op="set")

    # ------------------------------------------------------------------ A10 Fähre über den Svellt
    e = ev(10, "Die verlassene Fähre über den Svellt", "Abschnitt 10 (39 – 40, Landschaft Fähre), aus Richtung 39 oder 40, auf halber Strecke",
           "Byte 8: 1 = erster Besuch, 2 = Fährmann bekannt; `reise_a10_ferry_sunk` = Fähre gesunken.")
    st = e.start()
    w = e.wenn(C.von(39, 40))
    st >> w
    gesunken = e.wenn(C.flag("reise_a10_ferry_sunk"))
    w.true >> gesunken
    t48 = e.text("E48", bild=("FEATS64.NVF", 2))
    gesunken.true >> t48 >> e.umkehren()
    bek = e.wenn(C.zaehler(b8(10), "==", 2))
    gesunken.false >> bek
    fe, fe_out = G.faehre(e, 1, 4, [((39, 40), "A30"), ((15,), "A31"), ((30,), "A32"), (None, "A33")])
    bek.true >> fe
    erst = e.wenn(C.zaehler(b8(10), "==", 1))
    bek.false >> erst
    t29 = e.text("E29", bild=("FEATS64.NVF", 0))
    erst.true >> t29
    m = e.mc("E30", "E31", "E32")
    t29 >> m
    m.o2 >> e.umkehren()
    # ① warten (höchstens dreimal fragen)
    wz = e.zaehler("tmp_warten", 0, op="set")
    m.o1 >> wz
    std = e.stunden(1)
    zz = e.zaehler("tmp_warten", 1)
    wz >> std >> zz
    genug = e.wenn(C.zaehler("tmp_warten", ">=", 3))
    zz >> genug
    t33 = e.text("E33")
    genug.false >> t33
    m33 = e.mc("E30", "E31", "E32")
    t33 >> m33
    m33.o1 >> std
    m33.o2 >> e.umkehren()
    t34 = e.text("E34", bild=("FEATS64.NVF", 1))
    genug.true >> t34
    gm = e.wenn(C.geld(">=", "30*party_size"))
    t34 >> gm
    arm = e.text("E35")
    gm.false >> arm >> e.umkehren()
    bez = e.geld("-30*party_size")
    fm = e.zaehler(b8(10), 2, op="set")
    t36 = e.text("E36", args=["{calc:3*party_size}"])
    gm.true >> fm >> bez >> t36
    m36 = e.mc("E37", "E38")
    t36 >> m36
    t39 = e.text("E39")
    dl = e.dialog(132)
    m36.o1 >> dl >> e.minuten(30) >> t39
    m36.o2 >> t39
    # ③ selbst übersetzen: bester in Fahrzeuge (A) und ein zufälliger zweiter (B), beide ±0
    allein = e.wenn(C.helden("<=", 1))
    m.o3 >> allein
    m33.o3 >> allein
    h0 = e.held("first")
    allein.true >> h0
    h0 >> e.text("E40", args=[h0.held]) >> e.umkehren()
    a = e.probe("skill", 42)
    allein.false >> a

    def missgeschick(b):
        """Erstes Missgeschick, zweiter Versuch +3, sonst kentern."""
        pech = e.text("E42", args=[b.held])
        prov = e.item_weg(45, "all", held=b)
        r1 = e.wirkung("item_destroy", ziel="ref", ref=b, slot="random_backpack")
        r2 = e.wirkung("item_destroy", ziel="ref", ref=a, slot="random_backpack")
        pech >> prov
        prov >> r1
        prov.not_found >> r1
        r1 >> r2
        a2 = e.probe("skill", 42, mod=3, wer="ref", ref=a)
        r2 >> a2
        b2 = e.probe("skill", 42, mod=3, wer="ref", ref=b)
        a2.success >> b2
        rett = e.text("E43")
        b2.success >> rett
        kentern = e.text("E46", "E47", args=["{text:SECTION.LTX#45|" + a.held + "|" + b.held + "}", ""])
        a2.fail >> kentern
        b2.fail >> kentern
        alle = e.item_weg(45, "all")
        k1 = e.wirkung("item_destroy", ziel="ref", ref=a, slot="random_backpack")
        e.kette(kentern, e.zaehler(b8(10), 2, op="set"), alle)
        alle >> k1
        alle.not_found >> k1
        e.kette(k1, e.wirkung("item_destroy", ziel="ref", ref=b, slot="random_backpack"), e.setze("reise_a10_ferry_sunk"))
        return pech

    b_gut = e.held("random", ohne=a)
    a.success >> b_gut
    pb = e.probe("skill", 42, wer="ref", ref=b_gut)
    b_gut >> pb
    pb.success >> e.text("E41")
    pb.fail >> missgeschick(b_gut)
    b_schlecht = e.held("random", ohne=a)
    a.fail >> b_schlecht
    pb2 = e.probe("skill", 42, wer="ref", ref=b_schlecht)
    b_schlecht >> pb2
    pb2.success >> missgeschick(b_schlecht)
    pb2.fail >> missgeschick(b_schlecht)
    e.notiz("E44 „%s, %s und %s“ (drei Namen) ist in den Texten vorhanden; wann statt E45 benutzt, ist offen (Doku: „mit E44/E45 (Namen)“).")

    # ------------------------------------------------------------------ A12–A14 Antharon / Warner
    e = ev(12, "Antharon", "Abschnitt 12 (23 – 41), aus Richtung 23, auf halber Strecke (Byte 8 = 2)")
    st = e.start()
    w = e.wenn(C.von(23), C.flag("reise_antharon_met", False))
    st >> w
    ein, _ = G.antharon(e)
    w.true >> ein

    e = ev(13, "Der Warner am Wegrand", "Abschnitt 13 (7 – 41), auf halber Strecke, jede Richtung")
    st = e.start()
    ein, _ = G.warner(e)
    st >> ein

    e = ev(14, "Antharon / der Warner", "Abschnitt 14 (7 – 42), aus Richtung 42, auf halber Strecke (Byte 8 = 2)")
    st = e.start()
    w = e.wenn(C.von(42))
    st >> w
    neu = e.wenn(C.flag("reise_antharon_met", False))
    w.true >> neu
    ein, _ = G.antharon(e)
    neu.true >> ein
    ein2, _ = G.warner(e)
    neu.false >> ein2

    # ------------------------------------------------------------------ A16 Wirselkraut und Belmart
    e = ev(16, "Wirselkraut und Belmart am Wegesrand", "Abschnitt 16 (26 – 43), auf halber Strecke, jede Richtung, bei jedem Durchgang",
           "Original-Fehler, hier behoben (F64): Byte 8 +1 ohne Obergrenze – nach 49 Durchgängen wechselt der Auslöser auf "
           "Anfang/Ende (Byte 8 ≥ 50); hier höchstens 41 wie bei den übrigen Kräuterstellen.")
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(16)}*3+5")
    st >> p
    w = e.item(61, "1W3")
    b = e.item(123, "1W2")
    p.success >> w
    p.crit >> w
    w >> b
    t = e.text("E49", args=[p.held, w.anzahl, "{plural:" + w.id + ":|en}", b.anzahl, "{plural:" + b.id + ":|en}"])
    b >> t
    erh = e.zaehler(b8(16), 1, max=41)
    t >> erh
    p.fail >> erh

    # ------------------------------------------------------------------ A17 Antharon
    e = ev(17, "Antharon", "Abschnitt 17 (9 – 44), aus Richtung 44, auf halber Strecke (Byte 8 = 2)",
           "Aus Richtung 44 gibt es keinen Warner.")
    st = e.start()
    w = e.wenn(C.von(44), C.flag("reise_antharon_met", False))
    st >> w
    ein, _ = G.antharon(e)
    w.true >> ein

    # ------------------------------------------------------------------ A19 Patrouille / Furt
    e = ev(19, "Patrouille / Furt", "Abschnitt 19 (28 – 46), auf halber Strecke",
           "Patrouille nur, solange Byte 8 ≠ 20; besiegt → Byte 8 := 20 (bleibt Auslöser, aber ohne Patrouille).")
    st = e.start()
    furt, _ = G.furt(e)
    pat = e.wenn(C.zaehler(b8(19), "!=", 20))
    st >> pat
    pat.false >> furt
    richt = e.wenn(C.von(28))
    pat.true >> richt
    for zweig, var in ((richt.true, 3), (richt.false, 4)):
        ein, offen = G.patrouille(e, var)
        zweig >> ein
        besiegt = e.wenn(C.flag("game_patrol_defeated"))
        for a in offen:
            a >> besiegt
        z = e.zaehler(b8(19), 20, op="set")
        besiegt.true >> z >> furt
        besiegt.false >> furt

    # ------------------------------------------------------------------ A20 Orkpatrouille
    e = ev(20, "Orkpatrouille an der Flussaue", "Abschnitt 20 (46 – 47), auf halber Strecke, jede Richtung",
           "Byte 8 = 1 beim ersten Mal (W6 + 4 Orks), danach 2 (bei W10 ≤ 5: W6 + 2 Orks).")
    st = e.start()
    erst = e.wenn(C.zaehler(b8(20), "==", 1))
    st >> erst
    z = e.zaehler(b8(20), 2, op="set")
    erst.true >> z
    zf = e.zufall(50)
    erst.false >> zf
    for zweig, anzahl in ((z.port("out"), "1W6+4"), (zf.b1, "1W6+2")):
        r = e.wenn(C.von(46))
        zweig >> r
        for z2, var in ((r.true, 3), (r.false, 4)):
            ein, _ = G.orkpatrouille(e, var, anzahl)
            z2 >> ein

    # ------------------------------------------------------------------ A22 Goblins
    e = ev(22, "Goblin-Überfall", "Abschnitt 22 (13 – 30), auf halber Strecke (Byte 8 = 2), jede Richtung")
    st = e.start()
    r = e.wenn(C.von(13))
    st >> r
    k47, k48 = e.kampf(47), e.kampf(48)
    r.true >> k47
    r.false >> k48
    z = e.zaehler(b8(22), 0, op="set")
    k47.won >> z
    k48.won >> z

    # ------------------------------------------------------------------ A23 Patrouille
    e = ev(23, "Patrouille", "Abschnitt 23 (30 – 31), auf halber Strecke")
    st = e.start()
    r = e.wenn(C.von(30))
    st >> r
    for zweig, var in ((r.true, 3), (r.false, 4)):
        ein, offen = G.patrouille(e, var)
        zweig >> ein
        besiegt = e.wenn(C.flag("game_patrol_defeated"))
        for a in offen:
            a >> besiegt
        besiegt.true >> e.zaehler(b8(23), 0, op="set")

    # ------------------------------------------------------------------ A24 leer
    e = ev(24, "(leer)", "Abschnitt 24 (19 – 31), Byte 8 = 1",
           "Es gibt kein Ereignis; wegen Byte 8 ≠ 0 gibt es hier keine Zufallsbegegnungen.")
    e.start() >> e.notiz("Original: leere Ereignisfunktion.")

    # ------------------------------------------------------------------ A25 Wasserfall
    e = ev(25, "Der Wasserfall (Tsa)", "Eintrag für Abschnitt 25 (Bootsstrecke 28 – 196), dort nie ausgelöst; erreichbar über einen SECTION6-Abschnitt",
           "Texte aus SECTION6.LTX (Block des aufrufenden Abschnitts).")
    e.block = "SECTION6.LTX"
    ein, _ = G.wasserfall(e)
    e.start() >> ein

    # ------------------------------------------------------------------ A30 Orküberfall
    e = ev(30, "Orküberfall (wachsend, dritter Zweig)", "Abschnitt 30 (35 – 49, Boot), aus Richtung 49, Phase Ende",
           "Gemeinsamer Zähler mit A4/A5; Gegnerzahl = Byte 8 (Abschnitt 30) × 2 − 100, ab 56 fest 12.")
    st = e.start()
    w = e.wenn(C.von(49), C.phase("end"))
    st >> w
    z4 = e.zaehler(b8(4), 1)
    w.true >> z4
    e.kette(z4, e.zaehler(b8(5), 1), e.zaehler(b8(30), 1), e.kampf(130, anzahl=f"min({b8(30)}*2-100, 12)"))

    # ------------------------------------------------------------------ A31 Warzennashorn
    e = ev(31, "Das Warzennashorn", "Abschnitt 31 (49 – 50, Boot), auf halber Strecke, einmalig (Byte 8 := 0)",
           "Schaden: 3W6 + 2 − RS; ist das kleiner als 6, gilt 5 – sonst wird neu gewürfelt (3W6 + 2 − RS, kann dann kleiner sein). "
           "Zähler mit den Heldenwerten des Opfers (rs).")
    st = e.start()
    z = e.zaehler(b8(31), 0, op="set")
    st >> z
    opfer = e.held("worst", nach=("skill", 9))
    z >> opfer
    t = e.text("E0", bild=("FEATS64.NVF", 3))
    opfer >> t
    opfer.none >> t
    m = e.mc("E1", "E2", "E3")
    t >> m
    um = e.text("E4", args=[opfer.held])
    # A121 modern (Nutzerwunsch 22.12.2026): ein echter Kampf statt des erzählten Stoßes; stehen bleiben heißt, es beginnt
    neu, neu5 = G.neue_tiere(e), G.neue_tiere(e)
    m.o1 >> neu
    neu.false >> um
    neu5.false >> um
    jagd, stoss = G.gegnerkampf(e, NASHORN_BRETT, NASHORN), G.gegnerkampf(e, NASHORN_BRETT, NASHORN, param=1)
    neu.true >> e.text(eigen=NASHORN_TEXT["angriff"]) >> jagd
    neu5.true >> e.text(eigen=NASHORN_TEXT["stoss"]) >> stoss
    n_sieg, n_weg, n_flucht = (e.text(eigen=NASHORN_TEXT[k]) for k in ("sieg", "vertrieben", "flucht"))
    n_sieg >> e.item(G.PROVIANT, NASHORN_FLEISCH)
    for k in (jagd, stoss):
        k.won >> n_sieg
        k.port("driven_off") >> n_weg
        k.fled >> n_flucht
    # 3W6 + 2 − RS; unter 6 gilt 5, sonst ein neuer Wurf. A109 modern: der neue Wurf zählt mindestens 5
    wurf = e.zaehler("tmp_schaden", "3W6+2-rs", op="set", held=opfer)
    klein = e.wenn(C.zaehler("tmp_schaden", "<", 6))
    e.kette(um, wurf, klein)
    klein.true >> e.le(-5, ziel="ref", ref=opfer)
    original = e.wenn(C.regel("rhino_damage_below_minimum"))
    e.kette(klein.false >> e.zaehler("tmp_schaden", "3W6+2-rs", op="set", held=opfer), original)
    original.true >> e.le("-max(tmp_schaden,0)", ziel="ref", ref=opfer)
    original.false >> e.le("-max(tmp_schaden,5)", ziel="ref", ref=opfer)
    t5 = e.text("E5")
    m.o3 >> t5
    m5 = e.mc("E6", "E7")
    t5 >> m5
    m5.o1 >> neu5
    m5.o2 >> e.text("E8")

    # ------------------------------------------------------------------ A32 Steppenrinder
    e = ev(32, "Steppenrinder", "Abschnitt 32 (50 – 51, Boot), auf halber Strecke; nur jeder vierte Durchgang (Byte 8 1 → 2 → 3 → 4 → 1, Ereignis bei 2)")
    st = e.start()
    w = e.wenn(C.zaehler(b8(32), "==", 2), C.welt("season", "spring", "summer", "autumn"))
    st >> w
    t = e.text("E9", bild=("FEATS64.NVF", 4))
    w.true >> t
    m = e.mc("E10", "E11", "E12", "E13")
    t >> m
    weg = e.text("E14")
    m.o1 >> weg
    # G21.1 (Forum B-64): modern (A71 aus) gelingt das Zureiten mit einer Reiten-Probe
    reiten = e.wenn(C.regel("riding_without_use", False))
    m.o2 >> reiten
    reiten.false >> weg
    schau = e.text("E15")
    m.o3 >> schau
    vier = e.wenn(C.zaehler(b8(32), ">=", 4))
    for a in (w.false, weg.port("out"), schau.port("out"), m.o4):
        a >> vier
    vier.true >> e.zaehler(b8(32), 1, op="set")
    vier.false >> e.zaehler(b8(32), 1)
    reiten.true >> zureiten(e, vier)

    # ------------------------------------------------------------------ A34 Patrouille (tot)
    e = ev(34, "Patrouille", "Abschnitt 34 (52 – 53), auf halber Strecke, bis die Patrouille besiegt ist",
           "Im Original toter Eintrag (Byte 8 = 0, und nichts ändert es); hier mit Startwert 1 erreichbar (F72, START_ERREICHBAR).")
    patrouille_abschnitt(e, 34, 52, 3, 4)

    e = ev(35, "Orkpatrouille", "Abschnitt 35 (53 – 54), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 35, 53, 1, 2)

    e = ev(36, "Wirselkraut am Wegesrand", "Abschnitt 36 (31 – 54), auf halber Strecke, jede Richtung, bei jedem Durchgang")
    kraut(e, 36, "1W3", obergrenze=41)

    # ------------------------------------------------------------------ A37 Baron von Meresfeld
    e = ev(37, "Der Baron von Meresfeld", "Abschnitt 37 (4 – 55), auf halber Strecke, einmalig: beim ersten Durchgang (Byte 8 = 2), danach Byte 8 := 0",
           "Der Baron spricht die Helden in der dritten Person an („Er/Sie“) – Platzhalter mit großgeschriebenem Pronomen. "
           "E37 „%s führt ein loses Maul“: Pronomen des Herausforderers (Vermutung). Zweikampf: `game_next_fight_mode` := 5 (Vermutung: Zweikampfmodus). E36 „Genug jetzt. Antraben!“ wird im Original nie verwendet; hier die Antwort auf „Nein.“ (F70, statt E26).")
    st = e.start()
    z = e.zaehler(b8(37), 0, op="set")
    st >> z
    sp = e.held("first")
    hf = e.held("first", reihe=[{"classes": [3]}, {"wielding": {"talents": [3]}}, {"wielding": {"talents": [6]}},
                                 {"wielding": {"talents": [4]}}, {"wielding": {"talents": [1]}}])
    mus = e.musik(0x19)          # Musikstück 25 (nicht Geräusch 25; G15.1)
    b5 = e.bild("FEATS64.NVF", 5)
    e.kette(z, sp, hf, mus, b5)
    t16, m16 = e.janein("E16", bild=("FEATS64.NVF", 6))
    b5 >> t16
    m16.o1 >> e.text("E17")
    t18, m18 = e.janein("E18")
    m16.o2 >> t18
    m18.o1 >> e.text("E19")
    t20 = e.text("E20", args=[sp.held, f"{{hero:{sp.id}:Er}}"])
    m18.o2 >> t20
    m20 = e.mc("E21", "E22", "E23")
    t20 >> m20
    danke = e.text("E26")
    m20.o3 >> danke
    t24 = e.text("E24", args=[f"{{hero:{sp.id}:Er}}", f"{{hero:{sp.id}:Er}}", f"{{hero:{sp.id}:Seine}}", f"{{hero:{sp.id}:Er}}"])
    m20.o1 >> t24
    m24 = e.mc("E23", "E27", "E28")
    t24 >> m24
    m24.o1 >> danke
    m24.o3 >> e.text("E36")
    zk = e.text("E37", args=[f"{{hero:{hf.id}:Er}}"])
    m24.o2 >> zk
    t25 = e.text("E25", args=[f"{{hero:{hf.id}:Er}}", f"{{hero:{hf.id}:Er}}", f"{{hero:{hf.id}:Seines}}"])
    m20.o2 >> t25
    m25 = e.mc("E27", "E29", {"code": "E30", "args": [hf.held]})
    t25 >> m25
    m25.o1 >> zk
    m25.o2 >> zk
    t31 = e.text("E31", args=[f"{{hero:{hf.id}:Er}}", f"{{hero:{hf.id}:er}}"])
    m25.o3 >> t31
    m31 = e.mc("E32", "E33", "E34")
    t31 >> m31
    m31.o1 >> danke
    m31.o3 >> danke
    t35 = e.text("E35", args=[f"{{hero:{hf.id}:Er}}", f"{{hero:{hf.id}:er}}"])
    m31.o2 >> t35
    e.kette(t35, e.dialog(133), e.minuten(30), e.tagebuch("A120"))
    zm = e.zaehler("game_next_fight_mode", 5, op="set")
    k = e.kampf(32, allein=hf)
    e.kette(zk, zm, k)
    tb = e.tagebuch("A119", args=[hf.held, f"{{hero:{hf.id}:ihn}}"])
    k.won >> tb
    k.fled >> tb
    k.lost >> tb

    e = ev(38, "Patrouille", "Abschnitt 38 (24 – 55), auf halber Strecke")
    patrouille_abschnitt(e, 38, 55, 4, 3)

    e = ev(39, "Die Frau mit den Socken", "Abschnitt 39 (24 – 56), auf halber Strecke, einmalig (Byte 8 1 → 0)")
    socken_behandeln(e, gespraech_am_weg(e, 39, "E62", 134, bild=("FEATS64.NVF", 31)))

    e = ev(41, "Wirselkraut am Wegesrand", "Abschnitt 41 (57 – 58), auf halber Strecke, jede Richtung, bei jedem Durchgang",
           "Anzahl fest 1. Original-Fehler, hier behoben (F64): Byte 8 +1 ohne Obergrenze; hier höchstens 41.")
    kraut(e, 41, 1, obergrenze=41)

    e = ev(42, "Orkpatrouille", "Abschnitt 42 (25 – 58), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 42, 58, 1, 2)

    e = ev(43, "Orküberfall", "Abschnitt 43 (26 – 190), auf halber Strecke (Byte 8 = 2), jede Richtung",
           "Doku-Titel „Orküberfall“, der Kampf ist aber ein Säbelzahntiger (FST043).")
    st = e.start()
    k = e.kampf(3)
    st >> k
    k.won >> e.zaehler(b8(43), 0, op="set")

    e = ev(44, "Der Zwerg mit der Armbrust", "Abschnitt 44 (59 – 60), auf halber Strecke, einmalig (Byte 8 1 → 0)")
    zwergenfass(e, gespraech_am_weg(e, 44, "E38", 135))

    e = ev(45, "Der zerfallene Stiefel", "Abschnitt 45 (60 – 61), auf halber Strecke, bis es einmal passiert ist")
    st = e.start()
    h = e.held("first", traegt={"items": [51], "slot": "feet"})
    st >> h
    t = e.text("E39", args=[h.held, f"{{hero:{h.id}:er}}"], bild=("FEAT80.NVF", 10))
    h >> t
    e.kette(t, e.wirkung("item_destroy", ziel="ref", ref=h, slot="feet"), e.zaehler(b8(45), -1))

    e = ev(46, "Patrouille", "Abschnitt 46 (25 – 61), auf halber Strecke")
    patrouille_abschnitt(e, 46, 61, 4, 3)

    # ------------------------------------------------------------------ A48 Dreißig Orks
    e = ev(48, "Dreißig Orks im Bergtal", "Abschnitt 48 (62 – 63, Bergtal), auf halber Strecke, einmalig (Byte 8 1 → 0)",
           "Ergebnis 2 des zweiten Kampfes (Vermutung: Flucht) → E69. Das Bild vor E43 nennt die Doku nicht genau; hier wie bei E41 Nr. 43.")
    st = e.start()
    z = e.zaehler(b8(48), -1)
    st >> z
    h = e.held("best", nach=("skill", 51))
    z >> h
    t40, m40 = e.janein("E40", args=[h.held])
    h >> t40
    h.none >> t40
    m40.o1 >> e.text("E41", bild=("FEATS64.NVF", 43))
    t42, m42 = e.janein("E42")
    m40.o2 >> t42
    m42.o1 >> e.text("E43", bild=("FEATS64.NVF", 43))
    r = e.wenn(C.von(62))
    m42.o2 >> r
    k50, k49 = e.kampf(50, param=1), e.kampf(49, param=1)
    r.true >> k50
    r.false >> k49
    t68 = e.text("E68")
    k50.won >> t68
    k49.won >> t68
    k2 = e.kampf(159, param=1)
    t68 >> k2
    k2.fled >> e.text("E69")

    # ------------------------------------------------------------------ A49 Holzfällerlager
    e = ev(49, "Das verlassene Holzfällerlager", "Abschnitt 49 (63 – 64, Bergtal), auf halber Strecke, bei jedem Durchgang",
           "Vorrat aus FEAT049.DAT (STAR 0xAA), bleibt über das ganze Spiel geplündert.")
    st = e.start()
    t, m = e.janein("E44", bild=("FEATS64.NVF", 7))
    st >> t
    m.o1 >> e.beute("feat049", [(72, 2), (8, 3), (45, 10), (51, 1), (50, 2), (121, 1)],
                    texte={"found": "E45", "nothing": "E46", "one": "E47", "some": "E48", "usable": "E49", "choose": "E59",
                           "how_many": "E60", "too_many": "E61", "take_nothing": "E67"})

    # ------------------------------------------------------------------ A50 Steinbock
    e = ev(50, "Der Steinbock", "Abschnitt 50 (64 – 65, Bergtal), auf halber Strecke", "Byte 8 = 2: erste Begegnung; 1: Nachspiel.")
    st = e.start()
    w = e.wenn(C.zaehler(b8(50), "==", 2))
    st >> w
    ani = e._neu("media", kind="animation", file="FST50.ACE", index=0)
    w.true >> ani
    e.kette(ani, e.text("E0"), e.zaehler(b8(50), 1, op="set"))
    w1 = e.wenn(C.zaehler(b8(50), "==", 1))
    w.false >> w1
    w1.true >> e.text("E1", bild=("FEATS64.NVF", 32)) >> e.zaehler(b8(50), 0, op="set")

    e = ev(51, "Rauch am Horizont", "Abschnitt 51 (65 – 66, Bergtal), aus Richtung 65, auf halber Strecke, bei jedem Durchgang",
           "Vorbote des Orkheers.")
    st = e.start()
    w = e.wenn(C.von(65))
    st >> w
    w.true >> e.text("E2", bild=("FEATS64.NVF", 8)) >> rauch_spuren(e)

    e = ev(52, "Der Warner", "Abschnitt 52 (9 – 67), auf halber Strecke, jede Richtung")
    ein, _ = G.warner(e)
    e.start() >> ein

    # ------------------------------------------------------------------ A53 Orkpatrouille (mit Originalfehler)
    e = ev(53, "Orkpatrouille", "Abschnitt 53 (67 – 68, Bergtal), auf halber Strecke, jede Richtung",
           "Original-Fehler, hier behoben (F65): ab dem zweiten Durchgang vergleicht das Original mit Kreuzung 53 statt 67 – immer Variante 4.")
    st = e.start()
    erst = e.wenn(C.zaehler(b8(53), "==", 1))
    st >> erst
    z = e.zaehler(b8(53), 2, op="set")
    erst.true >> z
    r = e.wenn(C.von(67))
    z >> r
    for z2, var in ((r.true, 3), (r.false, 4)):
        ein, _ = G.orkpatrouille(e, var, "1W6+4")
        z2 >> ein
    zf = e.zufall(50)
    erst.false >> zf
    r2 = e.wenn(C.von(67))
    zf.b1 >> r2
    for z2, var in ((r2.true, 3), (r2.false, 4)):
        ein, _ = G.orkpatrouille(e, var, "1W6+2")
        z2 >> ein

    e = ev(54, "Patrouille", "Abschnitt 54 (68 – 69), auf halber Strecke")
    patrouille_abschnitt(e, 54, 68, 3, 4)

    e = ev(55, "Der verhungerte Steinbock", "Abschnitt 55 (27 – 69), auf halber Strecke (Byte 8 = 2), zweimal (2 → 1 → 0)")
    st = e.start()
    weiter = e.zaehler(b8(55), -1)
    lebt = G.mehr_inhalt(e, G.zauber_kann(TIERE_HEILEN), C.flag("reise_ibex_healed", False))
    st >> lebt
    tot = wilderer(e, weiter)
    e.kette(lebt.false, e.text("E3", bild=("FEATS64.NVF", 33)), tot)
    # A97 (Z-06): Der Steinbock lebt noch – mit Tiere heilen retten (60 AP für den Zaubernden, einmal)
    t = e.text(eigen=STEINBOCK_LEBT, bild=("FEATS64.NVF", 33))
    m = e.mc("=ihn mit Tiere heilen retten?", "=weiterziehen?")
    lebt.true >> t >> m
    m.o2 >> e.text(eigen=STEINBOCK_WEITER) >> tot
    ein, k, ok = G.zauber_versuch(e, TIERE_HEILEN, TIERE_AE, t)
    m.o1 >> ein
    ok.false >> t
    e.kette(ok.true >> e.text(eigen=STEINBOCK_HEILEN.format(held="{hero:%s}" % k.id)), e.setze("reise_ibex_healed"),
            e.ap(60, ziel="ref", ref=k), weiter)

    e = ev(59, "Patrouille", "Abschnitt 59 (28 – 72), auf halber Strecke")
    patrouille_abschnitt(e, 59, 72, 3, 4)

    e = ev(61, "Patrouille", "Abschnitt 61 (73 – 74), auf halber Strecke")
    patrouille_abschnitt(e, 61, 73, 4, 3)

    # ------------------------------------------------------------------ A62 Mann hinter dem Felsen
    e = ev(62, "Der Mann hinter dem Felsen", "Abschnitt 62 (74 – 75), auf halber Strecke, einmalig (Byte 8 := 0)")
    st = e.start()
    z = e.zaehler(b8(62), 0, op="set")
    h = e.held("first")
    e.kette(st, z, h)
    t4 = e.text("E4", args=[h.held], bild=("FEATS64.NVF", 9))
    h >> t4
    m4 = e.mc("E5", "E6", "E7")
    t4 >> m4
    beg = e.text("E25")
    e.kette(beg, e.dialog(136), e.minuten(30))
    t8 = e.text("E8")
    m4.o2 >> t8
    m8 = e.mc("E10", "E11", "E12")
    t8 >> m8
    m8.o3 >> beg
    t16 = e.text("E16")
    m8.o2 >> t16
    m16 = e.mc("E19", "E20", "E21")
    t16 >> m16
    m16.o1 >> beg
    t9 = e.text("E9")
    m4.o3 >> t9
    m9 = e.mc("E13", "E14", "E15")
    t9 >> m9
    m9.o3 >> beg
    t18 = e.text("E18")
    m9.o1 >> t18
    m18 = e.mc("E22", "E23", "E24")
    t18 >> m18
    m18.o2 >> beg
    m18.o3 >> beg

    e = ev(63, "Wirselkraut am Wegesrand", "Abschnitt 63 (17 – 75), auf halber Strecke, bei jedem Durchgang",
           "Original-Fehler, hier behoben (F63): die Erschwernis kommt aus Byte 8 von Abschnitt 3 statt aus dem eigenen (× 3 + 5). Byte 8 von 63 +1, höchstens 41.")
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(63)}*3+5")
    st >> p
    it = e.item(61, 1)
    p.success >> it
    p.crit >> it
    t = e.text("A3", args=[p.held, it.anzahl, "{plural:" + it.id + ":|en}"])
    it >> t
    erh = e.zaehler(b8(63), 1, max=41)
    t >> erh
    p.fail >> erh

    e = ev(64, "Das Reh", "Abschnitt 64 (92 – 195), auf halber Strecke, jeder dritte Durchgang (Byte 8 1 → 2 → 3 → 1, Ereignis bei 1)")
    st = e.start()
    w = e.wenn(C.zaehler(b8(64), "==", 1))
    st >> w
    ein, offen = G.reh(e)
    w.true >> ein
    drei = e.wenn(C.zaehler(b8(64), ">=", 3))
    for a in offen + [w.false]:
        a >> drei
    drei.true >> e.zaehler(b8(64), 1, op="set")
    drei.false >> e.zaehler(b8(64), 1)

    e = ev(66, "Das Bärenjunge und die Bärin", "Abschnitt 66 (77 – 78, Bergtal) und 69 (gleiches Ereignis), auf halber Strecke",
           "Erste Begegnung (Byte 8 von 66 = 2): das Junge; die nächste auf einem der beiden Abschnitte: die Bärin. Danach Byte 8 beider := 0. "
           "„AP verteilt“ = gleichmäßig auf die lebenden Helden.")
    baeren(e)

    e = ev(67, "Der Forellenbach", "Abschnitt 67 (78 – 79), auf halber Strecke, bei jedem Durchgang")
    ein, _ = G.forellenbach(e)
    e.start() >> ein

    e = ev(69, "Das Bärenjunge und die Bärin (zweiter Abschnitt)", "Abschnitt 69 (77 – 80), auf halber Strecke – dasselbe Ereignis wie 66")
    baeren(e)

    for n in ((70), (71)):
        e = ev(n, "Die Elchreiterin" + (" (zweiter Abschnitt)" if n == 71 else ""), f"Abschnitt {n} ({'21 – 80' if n == 70 else '21 – 81'}), auf halber Strecke",
               "Gemeinsamer Zähler: Byte 8 von 70 und 71 (anfangs 3) – jeweils beide −1 (3 → 2 → 1; danach nur noch Auslöser ohne Text).")
        st = e.start()
        w3 = e.wenn(C.zaehler(b8(n), "==", 3))
        st >> w3
        runter = e.zaehler(b8(70), -1)
        runter >> e.zaehler(b8(71), -1)
        w3.true >> e.text("E55", bild=("FEATS64.NVF", 34)) >> runter
        w2 = e.wenn(C.zaehler(b8(n), "==", 2))
        w3.false >> w2
        w2.true >> e.text("E56", bild=("FEATS64.NVF", 38)) >> runter

    e = ev(72, "Goblin-Überfall", "Abschnitt 72 (37 – 79), auf halber Strecke, jede Richtung")
    st = e.start()
    r = e.wenn(C.von(79))
    st >> r
    k47, k48 = e.kampf(47), e.kampf(48)
    r.true >> k47
    r.false >> k48
    z = e.zaehler(b8(72), 0, op="set")
    k47.won >> z
    k48.won >> z

    e = ev(73, "Der Erdrutsch", "Abschnitt 73 (79 – 82), aus Richtung 79, Phase Anfang, bei jedem Durchgang",
           "Schaden W3 einmal gewürfelt, für alle Gestürzten gleich.")
    st = e.start()
    w = e.wenn(C.von(79), C.phase("start"))
    st >> w
    t, m = e.janein("E57", bild=("FEATS64.NVF", 12))
    w.true >> t
    m.o2 >> e.umkehren()
    wurf = e.zaehler("tmp_schaden", "1W3", op="set")
    m.o1 >> wurf
    r = e.je_held(100)
    wurf >> r
    p = G.besen(e.probe("attribute", "agility", wer="ref", ref=r), "über das Geröll")
    r.hit >> p
    p.success >> e.text("E67", args=[r.held])
    p.fail >> e.text("E58", args=[r.held]) >> e.le("-tmp_schaden", ziel="ref", ref=r)
    r.after >> e.minuten(30)

    e = ev(75, "Beobachtet", "Abschnitt 75 (81 – 83), aus Richtung 81, Phase Ende; einmalig (Byte 8 := 0)",
           "Die spitzenlosen Pfeile bleiben folgenlos.")
    st = e.start()
    w = e.wenn(C.von(81), C.phase("end"))
    st >> w
    t = e.text("E59")
    w.true >> e.zaehler(b8(75), 0, op="set") >> t
    m = e.mc("E60", "E61", "E62")
    t >> m
    h = e.held("random")
    # A97 (T-19, Nutzerentscheidung 18.12.2026): Verstecken aller Helden; gelingt es, folgt die Gruppe einem Goblin-Späher
    mehr = G.mehr_inhalt(e)
    m.o1 >> mehr
    mehr.false >> h
    p = e.probe("skill", G.VERSTECKEN, wer="all", regel="all")
    mehr.true >> p
    p.fail >> h
    e.kette(p.success, e.text(eigen=VERSTECKEN["spaeher"]), e.text(eigen=VERSTECKEN["versteck"]), e.geld("+2W20"), e.item(145),
            e.ap(VERSTECKEN_AP))
    t63 = e.text("E63", args=[h.held])
    h >> t63
    m63 = e.mc("E61", "E64", "E62")
    t63 >> m63
    m63.o1 >> e.text("E65")
    m63.o2 >> e.umkehren()
    t65 = e.text("E65")
    m.o2 >> t65
    m65 = e.mc("E64", "E62")
    t65 >> m65
    m65.o1 >> e.umkehren()

    e = ev(76, "Nasse Füße", "Abschnitt 76 (36 – 78), auf halber Strecke, bei jedem Durchgang")
    st = e.start()
    e.kette(st, e.text("E0", bild=("FEATS64.NVF", 13)), e.zustand("numbskull", chance=2))

    e = ev(77, "Der angenehme Weg", "Abschnitt 77 (36 – 49, Boot), Phase Anfang, einmalig (Byte 8 = 50 → 0)",
           "Vorher ein Schuhverschleißwurf, dessen Bedingung immer gilt. Ja: Eilmarsch an ohne die übliche Prüfung, `game_sleep_quality_modifier` +2 (Schlafmodifikator).")
    st = e.start()
    w = e.wenn(C.phase("start"), C.zaehler(b8(77), "==", 50))
    st >> w
    t, m = e.janein("E66")
    w.true >> e.zaehler(b8(77), 0, op="set") >> e.engine("shoe_wear", 0) >> t
    m.o1 >> e.engine("forced_march_on") >> e.zaehler("game_sleep_quality_modifier", 2)

    e = ev(78, "Die Riesenbremsen", "Abschnitt 78 (82 – 84), auf halber Strecke, bei jedem Durchgang",
           "„Abwehrmaßnahmen ergreifen“ öffnet die Heldenansicht: Schutz bringt nur eine brennende Fackel (Item 22), "
           "der Spieler muss also dort eine Fackel (65) anzünden. Regelvariante A28 (horseflies_hero_screen) an = so; aus "
           "(Voreinstellung) = A78B, das direkt nach der Fackel fragt.")
    st = e.start()
    original = e.wenn(C.regel("horseflies_hero_screen"))
    st >> original
    original.false >> e.sprung("A78B")
    riesenbremsen(e, original.true, modern=False)

    e = d.ereignis("A78B", "Die Riesenbremsen (Fackel anzünden)", block=BLOCK.get(78),
                   wo="Sprung aus A78, wenn die Regelvariante A28 aus ist (Voreinstellung)",
                   notiz="Moderne Fassung (Nutzerentscheidung 03.11.2026): statt der Heldenansicht fragt das Ereignis, ob eine "
                         "mitgebrachte Fackel angezündet wird; sie brennt danach (Item 65 → 22). Eigene Texte.")
    riesenbremsen(e, e.start(), modern=True)

    e = ev(81, "Blick auf Gashok", "Abschnitt 81 (4 – 86), aus Richtung 86, auf halber Strecke, einmalig (Byte 8 := 0)",
           "Nur wenn ein Hinweis auf Artherions Hütte vorliegt (`game_artherion_hint_1`/`game_artherion_hint_2`/`game_artherion_met`, G13 in ORTE_UND_EREIGNISSE.md).")
    st = e.start()
    w = e.wenn(C.von(86))
    st >> w
    hinweis = e.wenn(C.flag("game_artherion_hint_1"), C.flag("game_artherion_hint_2"), C.flag("game_artherion_met"), oder=True)
    w.true >> hinweis
    hinweis.true >> e.text("E9", bild=("FEATR64.NVF", 26)) >> e.zaehler(b8(81), 0, op="set")

    e = ev(82, "Der verborgene Pfad (Orientierung)", "Abschnitt 82 (86 – 87, Fähre/Flussweg), aus Richtung 86, auf halber Strecke",
           "Misslungen heißt hier Ergebnis < 0 (nicht ≤ 0). Verirrt: `game_travel_location_state` := 0xF9 – die Reise setzt die Gruppe auf Kreuzung 86 zurück und löscht die Route (REISE.md §7).")
    st = e.start()
    w = e.wenn(C.von(86), C.flag("game_artherion_met", False))
    st >> w
    t = e.text("E10", bild=("FEATS64.NVF", 50))
    w.true >> t
    m = e.mc("E11", "E12")
    t >> m
    m.o2 >> e.umkehren()
    probe_ok = e.wenn(C.helden(">", 1), C.flag("reise_a82_hidden_path_attempted", False))
    m.o1 >> probe_ok
    a = e.held("first")
    probe_ok.true >> a
    pa = e.probe("skill", 28, mod=6, wer="ref", ref=a, knapp=True)
    e.kette(a, e.setze("reise_a82_hidden_path_attempted"), pa)
    verirrt = e.stunden(12)
    verirrt >> e.zaehler("game_travel_location_state", 0xF9, op="set")
    # Wer widerspricht: der beste bzw. schlechteste Orientierer; ist das der erste Held selbst, irgendein anderer
    for ausgang, art, texte, weiter in ((pa.fail, "best", ("E51", "E52"), verirrt), (pa.success, "worst", ("E51",), None)):
        b = e.held(art, nach=("skill", 28))
        selbst = e.wenn(C.engine("same_hero", b.id, a.id))
        e.kette(ausgang, b, selbst)
        selbst.false >> e.text(*texte, args=[b.held, a.held]) >> weiter
        anderer = e.held("random", ohne=a)
        selbst.true >> anderer >> e.text(*texte, args=[anderer.held, a.held]) >> weiter

    e = ev(83, "Steppenrinder im Schatten", "Abschnitt 83 (55 – 85), auf halber Strecke; jeder vierte Durchgang (Byte 8 1 → 2 → 3 → 4 → 5 → 1, Ereignis bei 2)",
           "Die Abfrage der Fernwaffe ist im Original verschachtelt; Vermutung nach den Texten.")
    rinder(e, 83)

    e = ev(84, "Wirselkraut am Wegesrand", "Abschnitt 84 (55 – 88), auf halber Strecke, bei jedem Durchgang",
           "Original-Fehler, hier behoben (F63): die Erschwernis kommt aus Byte 8 von Abschnitt 3 statt aus dem eigenen; 3 Portionen fest.")
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(84)}*3+5")
    st >> p
    it = e.item(61, 3)
    p.success >> it
    p.crit >> it
    t = e.text("A3", args=[p.held, it.anzahl, "{plural:" + it.id + ":|en}"])
    it >> t
    erh = e.zaehler(b8(84), 1, max=41)
    t >> erh
    p.fail >> erh

    e = ev(85, "Bergtal: nach vorne sichern?", "Abschnitt 85 (88 – 89, Gebirge), auf halber Strecke")
    ein, _ = G.sichern(e)
    e.start() >> ein

    e = ev(86, "Gebirge: anseilen?", "Abschnitt 86 (89 – 90, Gebirge), auf halber Strecke")
    anseilen_klettern(e)

    e = ev(87, "Das Reh", "Abschnitt 87 (24 – 91), auf halber Strecke, jeder vierte Durchgang (Byte 8 1 → 2 → 3 → 4 → 1, Ereignis bei 1)")
    st = e.start()
    w = e.wenn(C.zaehler(b8(87), "==", 1))
    st >> w
    ein, offen = G.reh(e)
    w.true >> ein
    vier = e.wenn(C.zaehler(b8(87), ">=", 4))
    for a in offen + [w.false]:
        a >> vier
    vier.true >> e.zaehler(b8(87), 1, op="set")
    vier.false >> e.zaehler(b8(87), 1)

    e = ev(88, "Patrouille", "Abschnitt 88 (88 – 91), auf halber Strecke")
    patrouille_abschnitt(e, 88, 91, 3, 4)

    e = ev(89, "Der Waldschrat", "Abschnitt 89 (88 – 93), auf halber Strecke, jede Richtung")
    st = e.start()
    r = e.wenn(C.von(88))
    st >> r
    for zweig, var in ((r.true, 1), (r.false, 2)):
        ein, _ = G.waldschrat(e, var)
        zweig >> ein

    e = ev(92, "Die Stille", "Abschnitt 92 (94 – 95, Bergtal), auf halber Strecke, bei jedem Durchgang")
    e.start() >> e.text("E21")

    e = ev(93, "Das Schlagloch", "Abschnitt 93 (95 – 191, Bergtal), auf halber Strecke, einmalig (Byte 8 1 → 0)")
    st = e.start()
    h = e.held("first")
    e.kette(st, h, e.text("E22", args=[h.held]), e.zaehler(b8(93), -1),
            e.zeitgeber("reise_pothole", 3 * 24 * 60))   # A97 (FZ-4): frühestens nach drei Tagen steckt dort ein Karren fest

    e = ev(94, "Der Otter in der Falle", "Abschnitt 94 (93 – 96, Bergtal), auf halber Strecke, einmalig (Byte 8 := 0)",
           "Befreien: Götterstimmung Gott 8 (laut Doku Tsa – Vermutung) +50.")
    st = e.start()
    ani = e._neu("media", kind="animation", file="FST94A.ACE", index=0)
    t = e.text("E23")
    m = e.mc("E24", "E25", "E26", G.zauber_option("Den Otter befreien und mit Tiere heilen versorgen", TIERE_HEILEN))
    e.kette(st, e.zaehler(b8(94), 0, op="set"), ani, t, m)
    m.o2 >> e.gott(8, 50) >> e.minuten(15)
    # A97 (Z-06): befreien und heilen – jeder Held 25 AP
    ein, k, ok = G.zauber_versuch(e, TIERE_HEILEN, TIERE_AE, t)
    m.o4 >> ein
    ok.false >> t
    e.kette(ok.true >> e.text(eigen=OTTER_HEILEN.format(held="{hero:%s}" % k.id)), e.gott(8, 50), e.ap(25), e.minuten(15))
    fell = e.item(291)
    m.o3 >> fell
    e.kette(fell, e.stunden(1), e.item(45, 3))

    e = ev(96, "Der Warner", "Abschnitt 96 (39 – 97), auf halber Strecke, jede Richtung")
    ein, _ = G.warner(e)
    e.start() >> ein

    e = ev(97, "Der Bauer mit dem gebrochenen Rad (Hinterhalt)", "Abschnitt 97 (95 – 192), auf halber Strecke, bis man hilft",
           "Jeder Held steckt Waffe (rechte Hand) und linke Hand in freie Rucksackplätze – „Item entfernen“ mit Filter „in den Händen“, Ziel Rucksack. Kampf mit Parameter 1 (Vermutung: Überraschung).")
    st = e.start()
    t = e.text("E27", bild=("FEATS64.NVF", 44))
    # A97 (T-07): der Beste in Menschenkenntnis durchschaut den Bauern (+2) – neue Antwort „ihn zur Rede stellen“: Kampf,
    # die Helden beginnen, die Wegelagerer haben in der ersten Runde AT −2 (Kampfparameter 3); 15 AP beim ersten Mal
    m = e.mc("E28", "E29", ("=" + BAUER["antwort"], [C.zaehler("tmp_farmer_seen_through", "!=", 0)]))
    # A98 (Z-12): Exposami verrät die Wegelagerer im Wagen – die Gruppe legt die Waffen nicht ab
    exp, aufgedeckt = G.hinterhalt_aufgedeckt(e, EXPOSAMI_A97)
    st >> exp
    aufgedeckt >> e.zaehler(b8(97), 0, op="set") >> e.kampf(42, param=2)
    mehr = G.mehr_inhalt(e)
    e.kette(exp.false, t, e.zaehler("tmp_farmer_seen_through", 0, op="set"), mehr)
    pm = e.probe("skill", G.MENSCHENKENNTNIS, mod=2)
    mehr.true >> pm
    ap_ein, ap_aus = G.einmal_ap(e, "reise_a97_farmer_seen_through_ap", 15, ref=pm)
    e.kette(pm.success >> e.text(eigen=BAUER["durchschaut"].format(held=pm.held)), e.zaehler("tmp_farmer_seen_through", 1, op="set"), ap_ein)
    for x in (ap_aus, pm.fail, mehr.false):
        x >> m
    e.kette(m.o3 >> e.text(eigen=BAUER["zur_rede"]), e.zaehler(b8(97), 0, op="set"), e.kampf(42, param=3))
    m.o1 >> e.text("E30")
    null = e.zaehler(b8(97), 0, op="set")
    m.o2 >> null
    h1, h2, h3 = e.held(nr=1), e.held(nr=2), e.held(nr=3)
    zahl = e.wenn(C.helden("<=", 1))
    e.kette(null, h1, h2, h3, zahl)
    h1.none >> zahl
    h2.none >> zahl
    h3.none >> zahl
    verstauen = e.abnehmen({"slots": "hands"}, "backpack", alle_helden=True)
    zahl.true >> e.text("E31", "E37", args=[h1.held, f"{{hero:{h1.id}:er}}", f"{{hero:{h1.id}:seine}}"]) >> verstauen
    zwei = e.wenn(C.helden("==", 2))
    zahl.false >> zwei
    zwei.true >> e.text("E32", "E34", "E36", "E37", args=[h1.held, h2.held]) >> verstauen
    zwei.false >> e.text("E33", "E34", "E35", "E36", "E37", args=[h1.held, h2.held, h3.held]) >> verstauen
    verstauen >> e.kampf(42, param=1)

    e = ev(98, "Bergtal: nach vorne sichern?", "Abschnitt 98 (192 – 193, Bergtal), auf halber Strecke")
    ein, _ = G.sichern(e)
    e.start() >> ein

    e = ev(99, "Steinschlag der Wegelagerer / die Steinlawine", "Abschnitt 99 (98 – 193, Bergtal), auf halber Strecke (Byte 8 = 2)",
           "Später: `reise_a99_rockfall_trap_passed` := Ergebnis von G-Felssturz; ist der Weg frei (0), Byte 8 := 0.")
    st = e.start()
    erst = e.wenn(C.flag("reise_a99_rockfall_trap_passed", False))
    st >> erst
    gesichert = e.wenn(C.flag("reise_scouting_ahead_in_valleys"))
    # A98 (Z-12): Exposami verrät die Wegelagerer oben am Hang – wie mit Kundschaftern
    exp, aufgedeckt = G.hinterhalt_aufgedeckt(e, EXPOSAMI_A99)
    erst.true >> exp
    t38 = e.text("E38", bild=("FEATS64.NVF", 45))
    aufgedeckt >> t38
    # A97 (T-43, Nutzerentscheidung 22.12.2026): Gefahrensinn +3 sieht die Falle auch ohne Sichern
    exp.false >> gesichert
    gesichert.true >> t38
    m38 = e.mc("E39", "E40")
    t38 >> m38
    m38.o1 >> e.umkehren()
    t41 = e.text("E41", bild=("FEATR64.NVF", 27))
    spuert = G.mehr_inhalt(e)
    gesichert.false >> spuert
    spuert.false >> t41
    wach = e.held("best", nach=("skill", G.GEFAHRENSINN))
    ahnt = e.probe("skill", G.GEFAHRENSINN, mod=3, wer="ref", ref=wach)
    spuert.true >> wach >> ahnt
    ahnt.fail >> t41
    ahnt.success >> e.text(eigen=STEINSCHLAG_GESPUERT.format(held=wach.held)) >> e.ap(10, ziel="ref", ref=wach) >> t38
    m38.o2 >> t41
    m41 = e.mc("E42", "E43")
    t41 >> m41
    m41.o2 >> e.text("E44", bild=("FEATR64.NVF", 28)) >> e.umkehren()
    r = e.wenn(C.von(193))
    gemerkt = e.setze("reise_a99_rockfall_trap_passed")
    m41.o1 >> gemerkt >> r
    r.true >> e.kampf(54, param=1)
    r.false >> e.kampf(53, param=1)
    ein, offen = G.felssturz(e)
    erst.false >> ein
    for a in offen:
        a >> e.setze("reise_a99_rockfall_trap_passed", False) >> e.zaehler(b8(99), 0, op="set")

    e = ev(100, "Überfall", "Abschnitt 100 (98 – 99), auf halber Strecke, jede Richtung")
    st = e.start()
    r = e.wenn(C.von(98))
    st >> r
    k55, k56 = e.kampf(55), e.kampf(56)
    r.true >> k55
    r.false >> k56
    z = e.zaehler(b8(100), 0, op="set")
    k55.won >> z
    k56.won >> z

    for n in ((101), (104), (106)):
        e = ev(n, "Bergtal: nach vorne sichern?", f"Abschnitt {n}, Bergtal, auf halber Strecke")
        ein, _ = G.sichern(e)
        e.start() >> ein

    e = ev(103, "Orkpatrouille", "Abschnitt 103 (100 – 101), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 103, 100, 4, 3)

    e = ev(105, "Orkpatrouille", "Abschnitt 105 (99 – 102, Bergtal), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 105, 99, 4, 3)

    e = ev(108, "Antharon", "Abschnitt 108 (100 – 103), aus Richtung 100, auf halber Strecke")
    st = e.start()
    w = e.wenn(C.von(100), C.flag("reise_antharon_met", False))
    st >> w
    ein, _ = G.antharon(e)
    w.true >> ein

    e = ev(109, "„Tunnel“ (Leereintrag)", "Abschnitt 109 – Dummy ohne Route (alle Felder 0 außer Byte 8 = 1); nur über Sonderwege (Vermutung: Ordensburg-Tunnel, T4)")
    e.start() >> e.text("E0")

    e = ev(110, "Der alte Zwergenstollen", "Abschnitt 110 (104 – 192, Bergtal), Byte 8 = 50 → Auslöser bei 1/30, 29/30 und am Ende",
           "Die Stollen- und Spinnen-Zweige prüfen Phase Mitte, die bei Byte 8 ≥ 50 nie eintritt – im Original nicht erreichbar "
           "(Vermutung: Entwurfsfehler); hier erreichbar (F71: der Marker läuft zusätzlich auf halber Strecke, reise_godot.py AUCH_MITTE). Byte 8: 50 = unentdeckt, 60 = eingestürzt, 70 = erledigt. "
           "Der Text E7 endet mit dem Freigraben; wie es danach im Stollen weitergeht, ist nicht dokumentiert.")
    st = e.start()
    ende192 = e.wenn(C.von(192), C.phase("end"))
    st >> ende192
    ein, _ = schlucht(e, bekannt=110)
    ende192.true >> ein
    mitte = e.wenn(C.phase("middle"))
    ende192.false >> mitte
    w50 = e.wenn(C.zaehler(b8(110), "==", 50))
    mitte.true >> w50
    entd = e.held("best", nach=("skill", 51))
    w50.true >> entd
    t1 = e.text("E1", args=[entd.held], bild=("FEATS64.NVF", 16))
    entd >> t1
    m1 = e.mc("E2", "E3")
    t1 >> m1
    t4 = e.text("E4", bild=("FEATS64.NVF", 39))
    m1.o1 >> wegstein(e, t4)
    m4 = e.mc("E5", "E6")
    t4 >> m4
    pech = e.held("worst", nach=("skill", 11))
    m4.o1 >> stollen_gewarnt(e, pech)
    t7 = e.text("E7", args=[pech.held])
    pech >> t7
    werkzeug = e.wenn(C.item(73), C.item(93))
    t7 >> werkzeug
    eingest = e.zaehler(b8(110), 60, op="set")
    werkzeug.true >> e.stunden(1) >> eingest
    werkzeug.false >> e.stunden(3) >> eingest
    w60 = e.wenn(C.zaehler(b8(110), "==", 60))
    w50.false >> w60
    spinnen = e.text("E48")
    w60.true >> spinnen
    eingest >> spinnen
    k = e.kampf(9)
    spinnen >> k
    k.won >> e.zaehler(b8(110), 70, op="set")

    e = ev(111, "Die Schlucht und die Lawine", "Abschnitt 111 (104 – 105, Bergtal), Phase Ende, aus Richtung 105 oder 192 (über A110)")
    st = e.start()
    w = e.wenn(C.von(105), C.phase("end"))
    st >> w
    ein, _ = schlucht(e, bekannt=111)
    w.true >> ein

    for n in ((112), (113)):
        e = ev(n, "Gebirge: anseilen?", f"Abschnitt {n}, Gebirge, auf halber Strecke")
        anseilen_klettern(e)

    e = ev(114, "Der Steinbock am Abgrund", "Abschnitt 114 (107 – 108, Gebirge), auf halber Strecke, bis der Steinbock weg ist",
           "Bei Gegenständen mit Bit 6 erscheint E25 nicht (Original).")
    st = e.start()
    t = e.text("E17", bild=("FEATS64.NVF", 35))
    m = e.mc("E18", "E19", "E20")
    e.kette(st, t, m)
    m.o1 >> e.umkehren()
    erst = e.held("first")
    m.o2 >> erst
    e.kette(erst, e.zaehler(b8(114), 0, op="set"), e.text("E23", args=[erst.held]), e.le("-(1W6+4)", ziel="ref", ref=erst))
    wer = e.text("E21")
    m.o3 >> wer
    werfer = e.held("choose")
    was = e.text("E22", args=[werfer.held])
    gabe = e.item_geben(89, 90, held=werfer, auch_abgelehnt=True)
    e.kette(wer, werfer, was, gabe)
    ani = e._neu("media", kind="animation", file="FST114A.ACE", index=0)
    gabe.accepted >> ani >> e.text("E24") >> e.zaehler(b8(114), 0, op="set")
    nochmal = e.text("E26")
    gabe.rejected >> e.text("E25") >> nochmal >> m
    gabe.cancelled >> nochmal

    e = ev(116, "Bergtal: nach vorne sichern?", "Abschnitt 116 (109 – 110, Bergtal), auf halber Strecke")
    ein, _ = G.sichern(e)
    e.start() >> ein

    e = ev(117, "Der Waldschrat", "Abschnitt 117 (110 – 111), auf halber Strecke, jede Richtung")
    st = e.start()
    r = e.wenn(C.von(110))
    st >> r
    for zweig, var in ((r.true, 4), (r.false, 3)):
        ein, _ = G.waldschrat(e, var)
        zweig >> ein

    e = ev(119, "Überfall", "Abschnitt 119 (58 – 112), auf halber Strecke, jede Richtung")
    ueberfall(e, 119, 58, 59, 60)

    e = ev(121, "Bergtal: nach vorne sichern?", "Abschnitt 121 (102 – 113, Bergtal), auf halber Strecke")
    ein, _ = G.sichern(e)
    e.start() >> ein

    e = ev(122, "Gebirge: anseilen? / die Gestalt auf dem Felsen", "Abschnitt 122 (113 – 114, Gebirge), auf halber Strecke",
           "Wie A123, aber Byte 8 von 122 bleibt unverändert – die Gestalt erscheint bei jedem Durchgang, solange `reise_figure_on_rock_appeared` = 0 (setzt kein Reiseereignis).")
    offen = anseilen_klettern(e)
    gestalt = gestalt_auf_dem_felsen(e, None)
    for a in offen:
        a >> gestalt

    e = ev(123, "Die Gestalt auf dem Felsen", "Abschnitt 123 (109 – 114, Bergtal), auf halber Strecke, einmalig")
    e.start() >> gestalt_auf_dem_felsen(e, 123)

    e = ev(125, "Bergtal: nach vorne sichern?", "Abschnitt 125 (90 – 91, Bergtal), auf halber Strecke")
    ein, _ = G.sichern(e)
    e.start() >> ein

    e = ev(126, "Überfall", "Abschnitt 126 (90 – 115, Bergtal), auf halber Strecke, einmalig (Byte 8 := 0, auch bei Niederlage)")
    st = e.start()
    r = e.wenn(C.von(90))
    e.kette(st, e.zaehler(b8(126), 0, op="set"), r)
    r.true >> e.kampf(61)
    r.false >> e.kampf(62)

    e = ev(127, "Wirselkraut am Wegesrand", "Abschnitt 127 (115 – 116), auf halber Strecke, bei jedem Durchgang",
           "Original-Fehler, hier behoben (F63): die Erschwernis kommt aus Byte 8 von Abschnitt 3 statt aus dem eigenen; 3 Portionen fest.")
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(127)}*3+5")
    st >> p
    it = e.item(61, 3)
    p.success >> it
    p.crit >> it
    t = e.text("A3", args=[p.held, it.anzahl, "{plural:" + it.id + ":|en}"])
    it >> t
    erh = e.zaehler(b8(127), 1, max=41)
    t >> erh
    p.fail >> erh

    e = ev(128, "Überfall (3 Gegner)", "Abschnitt 128 (116 – 117), auf halber Strecke, einmalig (Byte 8 := 0)")
    st = e.start()
    r = e.wenn(C.von(116))
    e.kette(st, e.zaehler(b8(128), 0, op="set"), r)
    r.true >> e.kampf(66, anzahl="3")
    r.false >> e.kampf(65, anzahl="3")

    e = ev(129, "Überfall (3 Gegner)", "Abschnitt 129 (110 – 117, Gebirge), auf halber Strecke, einmalig (Byte 8 := 0)")
    st = e.start()
    r = e.wenn(C.von(117))
    e.kette(st, e.zaehler(b8(129), 0, op="set"), r)
    r.true >> e.kampf(63, anzahl="3")
    r.false >> e.kampf(64, anzahl="3")

    e = ev(131, "Bergtal: nach vorne sichern?", "Abschnitt 131 (57 – 118, Bergtal), auf halber Strecke")
    ein, _ = G.sichern(e)
    e.start() >> ein

    e = ev(132, "Der Forellenbach", "Abschnitt 132 (115 – 118), auf halber Strecke, bei jedem Durchgang")
    ein, _ = G.forellenbach(e)
    e.start() >> ein

    e = ev(133, "Überfall (3 Gegner)", "Abschnitt 133 (117 – 118, Gebirge), auf halber Strecke, einmalig (Byte 8 := 0)")
    st = e.start()
    r = e.wenn(C.von(118))
    e.kette(st, e.zaehler(b8(133), 0, op="set"), r)
    r.true >> e.kampf(65, anzahl="3")
    r.false >> e.kampf(66, anzahl="3")

    e = ev(134, "Patrouille / der Warner", "Abschnitt 134 (119 – 120), Phase Anfang/Ende (Byte 8 = 50)",
           "Patrouille nur aus Richtung 119, Phase Ende, solange Byte 8 ≠ 60; besiegt → Byte 8 := 60 (Auslöser bleibt für den Warner).")
    st = e.start()
    warner, _ = G.warner(e)
    pat = e.wenn(C.von(119), C.phase("end"), C.zaehler(b8(134), "!=", 60))
    st >> pat
    pat.false >> warner
    ein, offen = G.patrouille(e, 3)
    pat.true >> ein
    besiegt = e.wenn(C.flag("game_patrol_defeated"))
    for a in offen:
        a >> besiegt
    besiegt.true >> e.zaehler(b8(134), 60, op="set") >> warner
    besiegt.false >> warner

    e = ev(135, "Die verwundete Söldnerin", "Abschnitt 135 (120 – 121), Phase Anfang/Ende (Byte 8 = 50), einmalig (danach Byte 8 := 60)",
           "Patrouille vorab aus Richtung 121, Phase Ende.")
    st = e.start()
    pat = e.wenn(C.von(121), C.phase("end"))
    st >> pat
    soeldnerin = e.wenn(C.zaehler(b8(135), "==", 50))
    ein, offen = G.patrouille(e, 4)
    pat.true >> ein
    for a in offen:
        a >> soeldnerin
    pat.false >> soeldnerin
    t28 = e.text("E28", bild=("FEATS64.NVF", 19))
    soeldnerin.true >> e.zaehler(b8(135), 60, op="set") >> t28
    t30 = e.text("E30", bild=("FEATS64.NVF", 18))
    e.kette(t28, e.text("E29", bild=("FEATS64.NVF", 18)), e.dialog(137), e.minuten(30), soeldnerin_versorgen(e, t30))
    t10 = e.text("E10")
    m = e.mc("E31", "E32", "E33")
    e.kette(t30, t10, m)
    zu_wenig = e.text("GL4")
    g1 = e.wenn(C.geld(">=", 1500))
    m.o2 >> g1
    g1.true >> e.geld(-1500) >> e.item(18)
    g1.false >> zu_wenig
    g2 = e.wenn(C.geld(">=", 10))
    m.o3 >> g2
    g2.true >> e.geld(-10) >> e.npc("join", "mercenary")
    g2.false >> zu_wenig

    e = ev(136, "Steppenrinder im Schatten", "Abschnitt 136 (50 – 121, Textblock SECTION2), auf halber Strecke; jeder vierte Durchgang (Byte 8 1 → … → 5 → 1, Ereignis bei 2)")
    rinder(e, 136)

    e = ev(137, "Patrouille", "Abschnitt 137 (38 – 120, Boot), aus Richtung 38, Phase Ende, solange Byte 8 ≠ 60")
    st = e.start()
    w = e.wenn(C.von(38), C.phase("end"), C.zaehler(b8(137), "!=", 60))
    st >> w
    ein, offen = G.patrouille(e, 1)
    w.true >> ein
    besiegt = e.wenn(C.flag("game_patrol_defeated"))
    for a in offen:
        a >> besiegt
    besiegt.true >> e.zaehler(b8(137), 60, op="set")

    e = ev(138, "Patrouille / Orkpatrouille", "Abschnitt 138 (120 – 122, Boot), Byte 8 = 50",
           "Der Orkteil prüft Phase Mitte – im normalen Reiseschritt bei Byte 8 = 50 nicht erreichbar; denkbar nur über die Bootsfahrt (Vermutung). "
           "Hier erreichbar (F71: der Marker läuft zusätzlich auf halber Strecke, reise_godot.py AUCH_MITTE).")
    st = e.start()
    pat = e.wenn(C.von(122), C.phase("end"))
    st >> pat
    ein, _ = G.patrouille(e, 2)
    pat.true >> ein
    mitte = e.wenn(C.phase("middle"))
    pat.false >> mitte
    erst = e.wenn(C.zaehler(b8(138), "==", 50))
    mitte.true >> erst
    z = e.zaehler(b8(138), 1)
    erst.true >> z
    zf = e.zufall(50)
    erst.false >> zf
    for zweig, anzahl in ((z.port("out"), "1W6+4"), (zf.b1, "1W6+2")):
        r = e.wenn(C.von(120))
        zweig >> r
        for z2, var in ((r.true, 1), (r.false, 2)):
            ein, _ = G.orkpatrouille(e, var, anzahl)
            z2 >> ein

    e = ev(140, "Einbeeren am Wegesrand", "Abschnitt 140 (46 – 122), auf halber Strecke, bei jedem Durchgang",
           "Original-Fehler, hier behoben (F63): die Erschwernis kommt aus Byte 8 von Abschnitt 3 statt aus dem eigenen.")
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(140)}*3+5")
    st >> p
    it = e.item(60, 2)
    p.success >> it
    p.crit >> it
    t = e.text("E34", args=[p.held, it.anzahl])
    it >> t
    erh = e.zaehler(b8(140), 1, max=41)
    t >> erh
    p.fail >> erh

    e = ev(141, "Das Reh", "Abschnitt 141 (121 – 123), auf halber Strecke, jeder vierte Durchgang (Byte 8 1 → 2 → 3 → 4 → 1, Ereignis bei 1)")
    st = e.start()
    w = e.wenn(C.zaehler(b8(141), "==", 1))
    st >> w
    ein, offen = G.reh(e)
    w.true >> ein
    vier = e.wenn(C.zaehler(b8(141), ">=", 4))
    for a in offen + [w.false]:
        a >> vier
    vier.true >> e.zaehler(b8(141), 1, op="set")
    vier.false >> e.zaehler(b8(141), 1)

    e = ev(142, "Der Absturz", "Abschnitt 142 (123 – 124, Gebirge), auf halber Strecke: bei W10 ≤ 3 oder solange Byte 8 = 1, danach Byte 8 := 2",
           "Original-Fehler, hier nicht übernommen: ist der Held tot, setzt das Original statt E39 nur ein Pronomen ein (E39 ungenutzt); "
           "der Tagebucheintrag wird auch geschrieben, wenn niemand gestürzt ist.")
    st = e.start()
    sicher = e.wenn(C.zaehler(b8(142), "==", 1))
    st >> sicher
    zf = e.zufall(30)
    sicher.false >> zf
    genug = e.wenn(C.helden(">", 1))
    sicher.true >> genug
    zf.b1 >> genug
    z2 = e.zaehler(b8(142), 2, op="set")
    zf.port("else") >> z2
    opfer = e.held("worst", nach=("skill", 50))
    klettern = G.mehr_inhalt(e)
    genug.true >> klettern
    klettern.false >> opfer
    klettern.true >> absturz_klettern(e, z2)
    genug.false >> z2
    t35 = e.text("E35", args=[opfer.held, f"{{hero:{opfer.id}:er}}"], bild=("FEATS64.NVF", 25))
    opfer >> t35
    seil = e.wenn(C.flag("reise_roped_up_in_mountains"))
    t35 >> seil
    tb = e.tagebuch("A123", args=[opfer.held])
    tb >> z2
    seil.true >> e.text("E36", args=[f"{{hero:{opfer.id}:seinen}}", opfer.held]) >> e.le("-2W6", ziel="ref", ref=opfer, grenze=3) >> tb
    fall = e.le("-(3W6+4)", ziel="ref", ref=opfer)
    seil.false >> fall
    lebt = e.wenn(C.wert("le", opfer, ">", 0))
    fall >> lebt
    lebt.true >> e.text("E37", args=[opfer.held, "{text:SECTION3.LTX#38}"]) >> tb
    lebt.false >> e.text("E37", args=[opfer.held, "{text:SECTION3.LTX#39|" + f"{{hero:{opfer.id}:ihn}}" + "}"]) >> tb

    e = ev(143, "Der Luchs", "Abschnitt 143 (17 – 123), auf halber Strecke (Byte 8 = 2), bis man vorsichtig weitergeht",
           "Tierkunde +1 (im Original ein Steigerungsversuch – Vermutung: hier als feste Erhöhung).")
    st = e.start()
    opfer = e.held("worst", nach=("skill", 30))
    ani = e._neu("media", kind="animation", file="FST182.ACE", index=0)
    t = e.text("E40")
    m = e.mc("E41", "E42", "E43", ("=" + ABRICHTEN_ANTWORT, [C.regel(G.MEHR_SCHALTER, False)]))
    e.kette(st, opfer, ani, t, m)
    m.o1 >> e.text("E44")
    m.o2 >> e.text("E45")
    t46 = e.text("E46", "E47", args=[opfer.held, f"{{hero:{opfer.id}:ihn}}", opfer.held])
    m.o3 >> e.zaehler(b8(143), 0, op="set") >> t46
    # A97 (T-39, Nutzerentscheidung 22.12.2026): Abrichten +3 beruhigt die beiden Luchse
    ruhig = e.held("best", nach=("skill", ABRICHTEN))
    zaehmt = e.probe("skill", ABRICHTEN, mod=3, wer="ref", ref=ruhig)
    e.kette(m.o4, e.zaehler(b8(143), 0, op="set"), ruhig, zaehmt)
    zaehmt.success >> e.text(eigen=LUCHS["ruhig"].format(held=ruhig.held)) >> e.ap(10, ziel="ref", ref=ruhig)
    zaehmt.fail >> e.text(eigen=LUCHS["gereizt"].format(held=ruhig.held)) >> t46
    wenig = e.wenn(C.wert("le", opfer, "<", 11))
    e.kette(t46, e.wert_aendern("attribute", "charisma", -3, ziel="ref", ref=opfer, dauer=48), wenig)
    rest = e.ap(10, ziel="ref", ref=opfer)
    wenig.true >> e.le(-4, ziel="ref", ref=opfer) >> rest
    wenig.false >> e.le("=1W10+8", ziel="ref", ref=opfer) >> rest
    rest >> e.wert_aendern("skill", 30, "+1", ziel="ref", ref=opfer)

    e = ev(144, "Überfall", "Abschnitt 144 (123 – 125), auf halber Strecke, jede Richtung")
    ueberfall(e, 144, 123, 67, 68)

    e = ev(145, "Klirrende Rüstungen", "Abschnitt 145 (51 – 125, Bergtal), auf halber Strecke (Byte 8 = 2)")
    e.start() >> klirren(e)

    e = ev(146, "Der kreisende Adler", "Abschnitt 146 (125 – 126, Gebirge), auf halber Strecke",
           "Byte 8 läuft 2 → 3 → 1; bei 1 erscheint der Text und Byte 8 bleibt 1 – danach bei jedem Durchgang.")
    st = e.start()
    eins = e.wenn(C.zaehler(b8(146), "==", 1))
    st >> eins
    mus = e.ton(0xA1)
    eins.true >> mus >> e.text("E50", bild=("FEATS64.NVF", 36)) >> spuren_folgen(
        e, ADLER_FRAGE, "reise_a146_eagle_searched", ADLER_GELUNGEN, ADLER_MISSLUNGEN,
        lambda h: [e.item(G.SEIL, held=h), e.geld("+1W6*100"), e.ap(SPUREN_AP_ADLER, ziel="ref", ref=h)],
        antwort="nachsehen, worüber er kreist?")
    drei = e.wenn(C.zaehler(b8(146), "==", 3))
    eins.false >> drei
    drei.true >> e.zaehler(b8(146), 1, op="set")
    drei.false >> e.zaehler(b8(146), 1)

    for n, merker in ((147, "reise_a147_avalanche_passed"), (148, "reise_a148_avalanche_passed"), (149, "reise_a149_avalanche_passed"), (151, "reise_a151_avalanche_passed")):
        e = ev(n, "Lawinenstrecke", f"Abschnitt {n}, auf halber Strecke",
               f"Gemeinsamer Ablauf der Abschnitte 147, 148, 149, 151 mit eigenem Merker `{merker}` und dem gemeinsamen Merker `reise_avalanche_route_avalanche_seen`. "
               f"Port-Ergänzung (Schalter A48): Ist der Weg frei, bleibt Byte 8 stehen und reise_lawine_{n}_cleared merkt es; im Winter "
               f"ist der Hang dann bei jedem Durchgang vereist (Akrobatik +2 je Held ohne Über Eis, misslungen 1W6 LE).")
        frei = f"reise_lawine_{n}_cleared"

        def weg_frei(n=n, frei=frei):
            """Weg frei: im Original Byte 8 := 0 (das Ereignis kommt nie wieder), mit Eisflächen merkt es ein eigener Zähler."""
            r = e.wenn(C.regel(G.EIS_SCHALTER))
            z0, z1 = e.zaehler(b8(n), 0, op="set"), e.zaehler(frei, 1, op="set")
            r.true >> z0
            r.false >> z1
            return r, [z0, z1]
        st = e.start()
        vorher = e.wenn(C.zaehler(b8(145), "!=", 0))
        st >> vorher
        vorher.true >> klirren(e)
        erst = e.wenn(C.flag(merker, False))
        vorher.false >> erst
        ein, offen = G.lawine(e)
        erst.true >> ein
        schon = e.wenn(C.flag("reise_avalanche_route_avalanche_seen"))
        for a in offen:
            a >> schon
        eigen = e.setze(merker)
        wf, wf_aus = weg_frei()
        schon.true >> wf
        for z in wf_aus:
            z >> eigen
        schon.false >> e.setze("reise_avalanche_route_avalanche_seen") >> eigen
        ist_frei = e.wenn(C.zaehler(frei, "==", 1))
        erst.false >> ist_frei
        fs, fs_offen = G.felssturz(e)
        ist_frei.false >> fs
        for a in fs_offen:
            a >> weg_frei()[0]
        eis = e.wenn(C.regel(G.EIS_SCHALTER, False), C.welt("season", "winter"))
        ist_frei.true >> eis
        eis_ein, _ = G.eis_gruppe(
            e, 2, 'Wo die Lawine niedergegangen ist, hat der Frost den Hang in einen gläsernen Panzer verwandelt. Der Pfad ist kaum mehr als eine schräge, spiegelglatte Rinne über dem Abgrund, und ein eisiger Wind pfeift Euch um die Ohren. Einer nach dem anderen tastet Ihr Euch hinüber.', 'Wo die Lawine niedergegangen ist, hat der Frost den Hang in einen gläsernen Panzer verwandelt. Doch Euer Zauber trägt Euch: Bei jedem Schritt knirscht das Eis unter Euren Füßen wie Pulverschnee, und Ihr überquert die tückische Stelle, ohne auch nur einmal zu straucheln.',
            lambda h, p: f"{h} setzt die Füße mit Bedacht, balanciert mit ausgebreiteten Armen und erreicht wohlbehalten das andere Ende.",
            lambda h, p: f"Mitten auf dem Eis verliert {h} den Halt. {p('Er')} rutscht den Hang hinab, bis {p('ihn')} ein Felsbrocken "
                         f"unsanft bremst. Mit Schrammen und Prellungen klettert {p('er')} zu Euch zurück.")
        eis.true >> eis_ein

    e = ev(152, "Die Hängebrücke der Orks", "Abschnitt 152 (126 – 128), auf halber Strecke, bei jedem Durchgang")
    st = e.start()
    t = e.text("E53", bild=("FEATS64.NVF", 37))
    # A97 (Z-08, Z-07): mit Solidirid oder Nihilatio abseits der bewachten Brücke über die Schlucht – kein Kampf
    m = e.mc("E54", "E55", G.zauber_option("mit Solidirid eine eigene Brücke über die Schlucht schlagen?", SOLIDIRID),
             G.zauber_option("mit Nihilatio über die Schlucht schweben?", NIHILATIO))
    e.kette(st, t, m)
    m.o1 >> e.umkehren()
    for port, nummer, erfolg in ((m.o3, SOLIDIRID, SCHLUCHT_SOLIDIRID), (m.o4, NIHILATIO, SCHLUCHT_NIHILATIO)):
        ein, _ = bruecken_zauber(e, nummer, t, erfolg, "reise_a152_rainbow_bridge_ap", vorher=e.text(eigen=SCHLUCHT_STELLE))
        port >> ein
    r = e.wenn(C.von(126))
    m.o2 >> r
    r.true >> e.kampf(69, param=1)
    r.false >> e.kampf(70, param=1)

    e = ev(153, "Tarnelen am Wegesrand", "Abschnitt 153 (128 – 129, Boot), auf halber Strecke, bei jedem Durchgang")
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(153)}*3+5")
    st >> p
    it = e.item(64, 3)
    p.success >> it
    p.crit >> it
    t = e.text("E56", args=[p.held, it.anzahl])
    it >> t
    erh = e.zaehler(b8(153), 1, max=41)
    t >> erh
    p.fail >> erh

    e = ev(154, "Orkpatrouille", "Abschnitt 154 (54 – 129), auf halber Strecke, jede Richtung",
           "Original-Fehler, hier behoben (F65): ab dem zweiten Durchgang vergleicht das Original mit Kreuzung 46 statt 129 – immer Variante 4.")
    st = e.start()
    erst = e.wenn(C.zaehler(b8(154), "==", 1))
    st >> erst
    z = e.zaehler(b8(154), 2, op="set")
    erst.true >> z
    r = e.wenn(C.von(129))
    z >> r
    for z2, var in ((r.true, 3), (r.false, 4)):
        ein, _ = G.orkpatrouille(e, var, "1W6+4")
        z2 >> ein
    zf = e.zufall(50)
    erst.false >> zf
    r2 = e.wenn(C.von(129))
    zf.b1 >> r2
    for z2, var in ((r2.true, 3), (r2.false, 4)):
        ein, _ = G.orkpatrouille(e, var, "1W6+2")
        z2 >> ein

    e = ev(157, "Das Reh", "Abschnitt 157 (128 – 194), auf halber Strecke, jeder vierte Durchgang (Byte 8 1 → 2 → 3 → 4 → 1, Ereignis bei 1)")
    st = e.start()
    w = e.wenn(C.zaehler(b8(157), "==", 1))
    st >> w
    ein, offen = G.reh(e)
    w.true >> ein
    vier = e.wenn(C.zaehler(b8(157), ">=", 4))
    for a in offen + [w.false]:
        a >> vier
    vier.true >> e.zaehler(b8(157), 1, op="set")
    vier.false >> e.zaehler(b8(157), 1)

    e = ev(158, "Der Sumpf / die alten Fußstapfen", "Abschnitt 158 (53 – 131), auf halber Strecke, bei jedem Durchgang")
    st = e.start()
    r = e.wenn(C.von(53))
    st >> r
    ein, _ = G.sumpf(e, 4)
    r.true >> ein
    r.false >> e.text("E57")

    e = ev(159, "Die einzelne Sumpfrantze", "Abschnitt 159 (67 – 132), auf halber Strecke (Byte 8 = 2), einmalig")
    st = e.start()
    ani = e._neu("media", kind="animation", file="FST159.ACE", index=0)
    e.kette(st, ani, e.text("E58"), e.zaehler(b8(159), 0, op="set"))

    e = ev(160, "Die einzelne Sumpfrantze", "Abschnitt 160 (69 – 133), auf halber Strecke (Byte 8 = 2), einmalig")
    st = e.start()
    ani = e._neu("media", kind="animation", file="FST159.ACE", index=0)
    e.kette(st, ani, e.text("E58"), e.zaehler(b8(160), 0, op="set"))

    e = ev(161, "Der Warner", "Abschnitt 161 (71 – 134), auf halber Strecke")
    ein, _ = G.warner(e)
    e.start() >> ein

    e = ev(162, "Das Reh", "Abschnitt 162 (62 – 135), auf halber Strecke, jeder vierte Durchgang")
    reh_abschnitt(e, 162)

    e = ev(163, "Überfall", "Abschnitt 163 (135 – 136), auf halber Strecke, jede Richtung")
    ueberfall(e, 163, 135, 78, 79)

    e = ev(164, "(leer)", "Abschnitt 164 (136 – 137), Byte 8 = 1",
           " hat kein Ereignis; wegen Byte 8 ≠ 0 auch keine Zufallsbegegnung.")
    e.start() >> e.notiz("Original: leere Ereignisfunktion.")

    e = ev(165, "Kräuterfund", "Abschnitt 165 (137 – 138), auf halber Strecke, bei jedem Durchgang",
           "Original-Fehler, hier behoben (F63): die Erschwernis kommt aus Byte 8 von Abschnitt 153 statt aus dem eigenen.")
    st = e.start()
    p = e.probe("skill", 29, mod_expr=f"{b8(165)}*3+5")
    st >> p
    i1 = e.item(61, 2)
    p.success >> i1
    p.crit >> i1
    erh = e.zaehler(b8(165), 1, max=41)
    e.kette(i1, e.item(60, 3), e.item(126, 1), e.text("E59", args=[p.held]), erh)
    p.fail >> erh

    e = ev(166, "Überfall", "Abschnitt 166 (138 – 139), auf halber Strecke, jede Richtung")
    ueberfall(e, 166, 138, 71, 72)

    e = ev(167, "Der strickende Schäfer", "Abschnitt 167 (139 – 140), auf halber Strecke (Byte 8 = 2), einmalig",
           "Tausch nur, wenn `reise_a167_shepherd_gave_healing_potion` = 0 (noch kein Heiltrank vom Schäfer – Rückruf 32 im Gespräch setzt es, wenn ein Elf mitreist).")
    st = e.start()
    t = e.text("E60", bild=("FEATS64.NVF", 20))
    tausch = e.wenn(C.flag("reise_a167_shepherd_gave_healing_potion", False), C.item(291))
    e.kette(st, e.zaehler(b8(167), 0, op="set"), t, e.dialog(138), e.minuten(30), e.text("E61"), tausch)
    frage, m = e.janein("E62")
    tausch.true >> frage
    weg = e.item_weg(291)
    m.o1 >> weg
    weg >> e.item(146) >> e.text("E63")

    e = ev(168, "Überfall", "Abschnitt 168 (139 – 141), auf halber Strecke, einmalig (Byte 8 := 0, auch bei Niederlage)")
    st = e.start()
    r = e.wenn(C.von(139))
    e.kette(st, e.zaehler(b8(168), 0, op="set"), r)
    r.true >> e.kampf(55)
    r.false >> e.kampf(56)

    e = ev(170, "Orkpatrouille", "Abschnitt 170 (43 – 136), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 170, 43, 1, 2)

    e = ev(171, "Großartiges Gefühl", "Abschnitt 171 (68 – 143), auf halber Strecke, bei jedem Durchgang",
           "Eilmarsch an ohne Rückfrage: Tempo × 13/10.")
    st = e.start()
    w = e.wenn(C.eilmarsch(False))
    st >> w
    w.true >> e.text("E64") >> e.engine("forced_march_on")

    e = ev(172, "Das Reh", "Abschnitt 172 (137 – 143), auf halber Strecke, jeder vierte Durchgang")
    reh_abschnitt(e, 172)

    e = ev(174, "Patrouille", "Abschnitt 174 (27 – 140), auf halber Strecke, jede Richtung")
    patrouille_abschnitt(e, 174, 27, 4, 3)

    e = ev(175, "Der Forellenbach", "Abschnitt 175 (140 – 144), auf halber Strecke, bei jedem Durchgang")
    ein, _ = G.forellenbach(e)
    e.start() >> ein

    e = ev(177, "Orkpatrouille", "Abschnitt 177 (145 – 146), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 177, 145, 1, 2)

    e = ev(178, "Der Wasserfall der Tsa", "Abschnitt 178 (146 – 147), auf halber Strecke, bei jedem Durchgang",
           "Beliebig oft wiederholbar.")
    ein, _ = G.wasserfall(e)
    e.start() >> ein

    e = ev(179, "Überfall", "Abschnitt 179 (147 – 148), auf halber Strecke, einmalig (Byte 8 := 0, auch bei Niederlage)")
    ueberfall_einmalig(e, 179, 147, 132, 133)

    e = ev(181, "Schneewehen", "Abschnitt 181 (149 – 150, Gebirge), auf halber Strecke, bei jedem Durchgang – nur im Winter",
           "Jeder Held muss Schneeschuhe (Item 52) an den Füßen tragen.")
    schneewehen(e, 181)

    e = ev(182, "Luchs und Bergziegen", "Abschnitt 182 (146 – 149, Gebirge), auf halber Strecke, einmalig (Byte 8 := 0)")
    st = e.start()
    ani = e._neu("media", kind="animation", file="FST182.ACE", index=0)
    t = e.text("E6")
    m = e.mc("E7", "E8")
    e.kette(st, e.zaehler(b8(182), 0, op="set"), ani, t, m)
    m.o1 >> e.text("E9")
    m.o2 >> e.text("E10")

    e = ev(183, "Das Reh", "Abschnitt 183 (64 – 150), auf halber Strecke, jeder vierte Durchgang")
    reh_abschnitt(e, 183)

    e = ev(185, "Wirselkraut am Wegesrand", "Abschnitt 185 (141 – 151), auf halber Strecke, bei jedem Durchgang", "2 Portionen fest.")
    kraut_fest(e, 185, 2)

    e = ev(186, "Überfall im Winter", "Abschnitt 186 (141 – 144), auf halber Strecke, nur im Winter; Byte 8 startet mit 2",
           "Byte 8 wird nach dem Kampf nicht geändert – der Kampf kommt bei jedem Winter-Durchgang wieder (Schalter A47, modern: der Zähler läuft weiter).")
    winterueberfall(e, 186, 141, 73, 74)

    e = ev(187, "Überfall im Winter", "Abschnitt 187 (63 – 151), auf halber Strecke, nur im Winter; Byte 8 startet mit 1",
           "Original-Fehler, wie im Original (F65): das Original vergleicht mit Kreuzung 141 (aus A186 übernommen), die hier nicht "
           "liegt – immer Kampf 74, Kampf 73 nie. Welche Kreuzung gemeint war, ist nicht zu erkennen. Kampf bei jedem "
           "Winter-Durchgang: Schalter A47.")
    winterueberfall(e, 187, 141, 73, 74)

    e = ev(188, "Der Sumpf", "Abschnitt 188 (28 – 152, Sumpf), auf halber Strecke, bei jedem Durchgang")
    ein, _ = G.sumpf(e, 3)
    e.start() >> ein

    e = ev(190, "Orkpatrouille", "Abschnitt 190 (152 – 153), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 190, 152, 1, 2)

    e = ev(191, "Patrouille", "Abschnitt 191 (72 – 153), auf halber Strecke, jede Richtung")
    patrouille_abschnitt(e, 191, 72, 3, 4)

    e = ev(192, "Das Reh", "Abschnitt 192 (153 – 154), auf halber Strecke, jeder vierte Durchgang")
    reh_abschnitt(e, 192)

    e = ev(193, "Die Verfolger im Gebirge", "Abschnitt 193 (29 – 154), auf halber Strecke, einmalig (Byte 8 := 0)",
           "① Der Spieler wählt einen Helden (A84), vorausgewählt ist der beste in Schleichen. Abbruch der Auswahl = ③.")
    st = e.start()
    t = e.text("E11")
    m = e.mc("E12", "E13", "E14")
    # A97 (Z-11): Spurlos – die Verfolger verlieren die Spur
    sp, _ = G.spurlos(e, G.SPURLOS_GEBIRGE)
    e.kette(st, e.zaehler(b8(193), 0, op="set"), sp)
    sp.false >> t >> m
    k = e.kampf(77)
    m.o3 >> k
    wer = e.text("A84")
    m.o1 >> wer
    h = e.held("choose")
    p = e.probe("skill", 13, mod_expr="rs*2+5", wer="ref", ref=h, knapp=True)
    e.kette(wer, h, p)
    # A97 (T-19, Nutzerentscheidung 18.12.2026): entdeckt, kann sich die Gruppe noch am Wegrand verstecken
    mehr = G.mehr_inhalt(e)
    p.fail >> mehr
    mehr.false >> k
    entdeckt = e.text(eigen=VERSTECKEN["entdeckt"].format(held=h.held))
    mehr.true >> entdeckt
    am_wegrand(e, 193, entdeckt, k, VERSTECKEN["kampf193"])
    gut = e.text("E15", bild=("FEATS64.NVF", 46))
    p.success >> gut
    m15 = e.mc("E16", "E17")
    gut >> m15
    m15.o1 >> e.kampf(77, param=2)

    e = ev(195, "Orkpatrouille", "Abschnitt 195 (70 – 157), auf halber Strecke, jede Richtung",
           "Original-Fehler, wie im Original (F65): das Original vergleicht beide Male mit Kreuzung 46, die hier nicht liegt – "
           "immer Variante 2. Welche Kreuzung gemeint war, ist nicht zu erkennen.")
    orkpatrouille_abschnitt(e, 195, 46, 1, 2)

    e = ev(198, "Der Borkenbär", "Abschnitt 198 (157 – 158), auf halber Strecke, einmalig (Byte 8 := 0)",
           "① Original-Fehler, hier behoben (F68): Schaden W10 + 6; wäre das ≥ LE + 5, stattdessen LE − 4 – zwischen LE und LE + 4 stirbt der "
           "Held, ein härterer Hieb lässt ihn leben. Hier bleiben immer mindestens 4 LE (gemeint war wohl das). ③ ohne Süßigkeiten: W20 + 8; kleiner als LE + 2 → LE := 2, sonst voller Schaden (tödlich) → ebenso. "
           "Ohne Wahl wird erneut gefragt.")
    st = e.start()
    t = e.text("E18", bild=("FEAT80.NVF", 7))
    m = e.mc("E19", "E20", "E21")
    e.kette(st, e.zaehler(b8(198), 0, op="set"), t, m)
    k1 = e.held("worst", nach=("skill", 11))
    # A120 modern: echter Kampf statt des Prankenhiebs
    erzaehlt = e.wenn(C.regel(TIERKAMPF_SCHALTER))
    m.o1 >> erzaehlt
    erzaehlt.true >> k1
    kampf = tierkampf(e, BORKENBAER_BRETT, BORKENBAER)
    erzaehlt.false >> e.text(eigen=BORKENBAER_ANGRIFF) >> kampf
    kampf.port("driven_off") >> e.text(eigen=BORKENBAER_VERTRIEBEN)
    e.kette(kampf.won >> e.text(eigen=BORKENBAER_ERLEGT), e.item(45, BAERENFLEISCH))
    kampf.fled >> e.text(eigen=BORKENBAER_ABGEHAENGT)
    schreier = e.held("worst", nach=("attribute", "courage"))
    # W10 + 6, mindestens 4 LE bleiben (F68; das Original lässt zwischen LE und LE + 4 sterben)
    e.kette(k1, schreier, e.text("E22", args=[k1.held, schreier.held]), e.le("-(1W10+6)", ziel="ref", ref=k1, grenze=4))
    k2 = e.held("worst", nach=("skill", 11))
    m.o2 >> k2
    k2 >> e.text("E23", args=[k2.held]) >> e.le(-4, ziel="ref", ref=k2)
    suess = e.wenn(C.item_eins(89, 90))
    m.o3 >> suess
    s24 = e.text("E24")
    suess.true >> s24
    w89 = e.item_weg(89, "all")
    w90 = e.item_weg(90, "all")
    s24 >> w89
    w89 >> w90
    w89.not_found >> w90
    k3 = e.held("worst", nach=("attribute", "cleverness"))
    suess.false >> k3
    # W20 + 8; kleiner als LE + 2 → LE := 2, sonst der volle (tödliche) Schaden
    biss = e.zaehler("tmp_schaden", "1W20+8", op="set")
    grenze3 = e.zaehler("tmp_grenze", "le+2", op="set", held=k3)
    knapp = e.wenn(C.zaehler("tmp_schaden", "<", "tmp_grenze"))
    e.kette(k3, e.text("E25", args=[k3.held, k3.held]), biss, grenze3, knapp)
    knapp.true >> e.le("=2", ziel="ref", ref=k3)
    tod3 = G.sofort_tod(e)
    knapp.false >> tod3
    tod3.true >> e.le("-tmp_schaden", ziel="ref", ref=k3)
    tod3.false >> e.le("-tmp_schaden", ziel="ref", ref=k3, grenze=4)    # A91 modern (Forum E-20): wie ①, mindestens 4 LE

    e = ev(200, "Überfall", "Abschnitt 200 (159 – 160), auf halber Strecke, einmalig (Byte 8 := 0, auch bei Niederlage)")
    ueberfall_einmalig(e, 200, 159, 85, 84, param=1)

    e = ev(201, "Wirselkraut am Wegesrand", "Abschnitt 201 (156 – 161), auf halber Strecke, bei jedem Durchgang",
           "Original-Fehler, hier behoben (F63): die Erschwernis kommt aus Byte 8 von Abschnitt 3 statt aus dem eigenen; 1 Portion fest.")
    kraut_fest(e, 201, 1)

    e = ev(202, "Überfall (1 Gegner)", "Abschnitt 202 (158 – 162), auf halber Strecke, einmalig (Byte 8 := 0, auch bei Niederlage)")
    ueberfall_einmalig(e, 202, 158, 55, 56, anzahl="1")

    e = ev(204, "Die Jägerin in grünem Leder", "Abschnitt 204 (147 – 164), auf halber Strecke, einmalig (Byte 8 := 0)",
           "Getroffen wird der Held mit dem niedrigsten RS. Gespräch: 30 Minuten, wenn es zustande kam.")
    st = e.start()
    t = e.text("E42", bild=("FEATS64.NVF", 22))
    m = e.mc("E43", "E44")
    # A97 (Z-02b): Eine Hexe mit Hexenblick erkennt die Jägerin als Schwester (verdeckt, 1 AE, 15 AP), bevor jemand zur
    # Waffe greift; mit Gerlanjes Hinweis führt sie die Gruppe auf einem Wildpfad und schenkt Kräuter
    hexe = G.mehr_inhalt(e)
    e.kette(st, e.zaehler(b8(204), 0, op="set"), t, hexe)
    hexe.false >> m
    h = e.held("best", nach=("spell", 58), typen=[G.HEXE])
    hexe.true >> h
    h.port("none") >> m
    kann = e.wenn(C.engine("spell_known", 58, 1, h.id))
    h >> kann
    kann.false >> m
    hinweis = e.wenn(C.flag("gashok_gerlanje_sister"))
    e.kette(kann.true >> e.ae("-1", ziel="ref", ref=h), e.text(eigen=JAEGERIN_SCHWESTER.format(held=h.held)),
            e.ap(15, ziel="ref", ref=h), hinweis)
    e.kette(hinweis.true >> e.text(eigen=JAEGERIN_GERLANJE.format(held=h.held)), e.item(61, 2), e.item(60, 1),
            e.setze("reise_huntress_shortcut"), e.minuten(30))
    e.kette(hinweis.false >> e.text(eigen=JAEGERIN_WARNUNG.format(held=h.held)), e.minuten(15))
    m.o2 >> e.dialog(139) >> e.minuten(30)
    opfer = e.held("worst", nach=("value", "rs"))
    m.o1 >> opfer
    e.kette(opfer, e.text("E45", args=[opfer.held, opfer.held]), e.le("-(1W6+4)", ziel="ref", ref=opfer), e.stunden(1))

    e = ev(205, "Orkpatrouille", "Abschnitt 205 (164 – 165), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 205, 164, 3, 4)

    e = ev(209, "Schneewehen", "Abschnitt 209 (167 – 168, Gebirge), auf halber Strecke, bei jedem Durchgang – nur im Winter")
    schneewehen(e, 209)

    e = ev(211, "Orkpatrouille", "Abschnitt 211 (164 – 169), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 211, 169, 3, 4)

    e = ev(213, "Überfall (1 Gegner)", "Abschnitt 213 (161 – 169), auf halber Strecke, einmalig (Byte 8 := 0, auch bei Niederlage)")
    ueberfall_einmalig(e, 213, 169, 55, 56, anzahl="1")

    e = ev(214, "Das Reh", "Abschnitt 214 (161 – 172), auf halber Strecke, jeder vierte Durchgang")
    reh_abschnitt(e, 214)

    e = ev(217, "Überfall im Winter (5 Gegner)", "Abschnitt 217 (162 – 166), auf halber Strecke, nur im Winter; Byte 8 startet mit 1")
    winterueberfall(e, 217, 162, 86, 87, anzahl="5")

    e = ev(218, "Patrouille", "Abschnitt 218 (29 – 155), auf halber Strecke, jede Richtung")
    patrouille_abschnitt(e, 218, 29, 1, 2)

    e = ev(221, "Überfall (1 Gegner)", "Abschnitt 221 (163 – 173, Flussaue), auf halber Strecke, einmalig",
           "Im Original nie erreicht (Byte 8 ist von Anfang an 0 und wird nie gesetzt); hier mit Startwert 1 einmal erreichbar (F72, START_ERREICHBAR).")
    ueberfall_einmalig(e, 221, 173, 55, 56, anzahl="1")

    e = ev(225, "Die Verfolger hinter der Biegung", "Abschnitt 225 (174 – 175), auf halber Strecke, bei jedem Durchgang (Byte 8 wird nie geändert)",
           "Nur wenn nach vorne gesichert wird (`reise_scouting_ahead_in_valleys`), gibt es eine Warnung; Abbruch der Auswahl = Kampf.")
    st = e.start()
    r = e.wenn(C.von(174))
    k90, k92 = e.kampf(90), e.kampf(92)
    r.true >> k90
    r.false >> k92
    ges = e.wenn(C.flag("reise_scouting_ahead_in_valleys"))
    st >> ges
    ges.false >> r
    sp = e.held("first")
    ges.true >> sp
    t = e.text("E28", args=[sp.held], bild=("FEATS64.NVF", 45))
    # A97 (T-19, Nutzerentscheidung 18.12.2026): sich am Wegrand verstecken und die Verfolger vorbeiziehen lassen
    m = e.mc("E29", "E30", ("=" + VERSTECKEN["antwort225"], [C.regel(G.MEHR_SCHALTER, False)]))
    e.kette(sp, t, m)
    m.o1 >> e.umkehren()
    m.o2 >> r
    am_wegrand(e, 225, m.o3 >> e.text(eigen=VERSTECKEN["frage225"]), r)

    e = ev(228, "Patrouille", "Abschnitt 228 (29 – 177), auf halber Strecke, jede Richtung")
    patrouille_abschnitt(e, 228, 29, 3, 4)

    e = ev(229, "Orkpatrouille", "Abschnitt 229 (177 – 178), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 229, 177, 3, 4)

    e = ev(230, "Überfall (2 Gegner)", "Abschnitt 230 (178 – 179), auf halber Strecke, einmalig (Byte 8 := 0, auch bei Niederlage)")
    ueberfall_einmalig(e, 230, 178, 57, 58, anzahl="2")

    e = ev(234, "Das Kräuterbeutelchen", "Abschnitt 234 (181 – 182), auf halber Strecke, einmalig (Byte 8 := 0)")
    st = e.start()
    e.kette(st, e.zaehler(b8(234), 0, op="set"), e.text("E32"), e.item(267, 3), e.item(310, 2))

    e = ev(238, "Das Reh", "Abschnitt 238 (48 – 177), auf halber Strecke, jeder vierte Durchgang")
    reh_abschnitt(e, 238)

    e = ev(239, "Patrouille", "Abschnitt 239 (183 – 198), auf halber Strecke, jede Richtung")
    patrouille_abschnitt(e, 239, 198, 1, 2)

    for n, q in ((242, 4), (258, 2)):
        e = ev(n, "Fähre mit Fährmann", f"Abschnitt {n} ({'30 – 185' if n == 242 else '15 – 198'}, Wasser), Phase Mitte, bei jedem Durchgang",
               f"G-Fähre mit 1 Silbertaler (Warten) bzw. {q} Silbertalern (sofort) je Person.")
        st = e.start()
        w = e.wenn(C.phase("middle"))
        st >> w
        # A97 (T-41): selbst übersetzen – das Boot gehört danach der Gruppe
        ein, _ = G.faehre(e, 1, q, [((39, 40), "A30"), ((15,), "A31"), ((30,), "A32"), (None, "A33")], boot=EIGENES_BOOT[n])
        w.true >> ein

    e = ev(244, "Überfall (1 Gegner)", "Abschnitt 244 (184 – 186), auf halber Strecke, einmalig",
           "Im Original nie erreicht (Byte 8 ist von Anfang an 0 und wird nie gesetzt); hier mit Startwert 1 einmal erreichbar (F72, START_ERREICHBAR).")
    ueberfall_einmalig(e, 244, 184, 55, 56, anzahl="1")

    e = ev(245, "Überfall im Winter (8 Gegner)", "Abschnitt 245 (182 – 186), auf halber Strecke, nur im Winter; Byte 8 startet mit 1")
    winterueberfall(e, 245, 186, 86, 87, anzahl="8")

    e = ev(246, "Das Orklager", "Abschnitt 246 (182 – 187), nur aus Richtung 182, auf halber Strecke, bei jedem Durchgang (Byte 8 bleibt)",
           "Der schlechteste in Schleichen wird nur genannt – ohne Probe; man kommt immer unbemerkt vorbei. A97 (T-35): modern "
           "Sprachen +3 (die Wachen belauschen), dann eine echte Schleichprobe.")
    st = e.start()
    w = e.wenn(C.von(182))
    st >> w
    t = e.text("E33", bild=("FEATS64.NVF", 23))
    m = e.mc("E34", "E35")
    w.true >> t >> m
    m.o1 >> e.umkehren()
    h = e.held("worst", nach=("skill", 13))
    leise = e.text("E36", args=[h.held])
    # A97 (T-35, Nutzerentscheidung 22.12.2026): Sprachen +3 belauscht die Wachen; danach muss der schlechteste Schleicher
    # bestehen (belauscht um 3 leichter), sonst Kampf mit ein paar Wachen
    mehr = G.mehr_inhalt(e)
    m.o2 >> mehr
    mehr.false >> h >> leise
    lauscher = e.held("best", nach=("skill", SPRACHEN))
    horcht = e.probe("skill", SPRACHEN, mod=3, wer="ref", ref=lauscher)
    mehr.true >> lauscher >> horcht
    er = G._p(lauscher, "er")
    ap_ein, ap_aus = G.einmal_ap(e, "reise_orc_camp_overheard", 10, ref=lauscher)
    horcht.success >> e.text(eigen=ORKLAGER["belauscht"].format(held=lauscher.held, er=er)) >> ap_ein
    kampf = e.kampf(81, anzahl="1W6")
    kampf.won >> e.text(eigen=ORKLAGER["danach"])
    for vorher, mod in ((ap_aus, -3), (e.text(eigen=ORKLAGER["nichts"].format(held=lauscher.held, er=er)), 0)):
        wer = e.held("worst", nach=("skill", 13))
        p = e.probe("skill", 13, mod=mod, wer="ref", ref=wer)
        vorher >> wer >> p
        if mod == 0:
            horcht.fail >> vorher
        p.success >> e.text("E36", args=[wer.held])
        p.fail >> e.text(eigen=ORKLAGER["bemerkt"].format(held=wer.held)) >> kampf

    e = ev(247, "Überfall (1 Gegner)", "Abschnitt 247 (186 – 188), auf halber Strecke, einmalig",
           "Im Original nie erreicht (Byte 8 ist von Anfang an 0 und wird nie gesetzt); hier mit Startwert 1 einmal erreichbar (F72, START_ERREICHBAR).")
    ueberfall_einmalig(e, 247, 186, 57, 58, anzahl="1")

    e = ev(248, "Die fahle Stille", "Abschnitt 248 (188 – 189), Byte 8 = 50 → Auslöser bei 1/30, 29/30 und am Ende; wirksam nur aus Richtung 188 in Phase Ende",
           "Das Bild wird bei jedem Auslöser geladen.")
    st = e.start()
    b = e.bild("FEATS64.NVF", 24)
    w = e.wenn(C.von(188), C.phase("end"))
    e.kette(st, b, w)
    t = e.text("E46")
    m = e.mc("E47", "E48")
    w.true >> t >> stille_verstehen(e, m)
    m.o1 >> e.zustand("paralysis", chance=2)
    m.o2 >> e.umkehren()

    e = ev(250, "Orks mit Kurzbögen", "Abschnitt 250 (59 – 190), auf halber Strecke, bis die Orks besiegt sind",
           "Original-Fehler, wie im Original (F65): das Original vergleicht beide Male mit Kreuzung 159, die hier nicht liegt – "
           "immer Kampf 89, Kampf 88 nie. Welche Kreuzung gemeint war, ist nicht zu erkennen.")
    st = e.start()
    ges = e.wenn(C.flag("reise_scouting_ahead_in_valleys"))
    # A98 (Z-12): Exposami verrät die Orks hinter den Felsen – kein Pfeilhagel, die Helden beginnen
    exp, aufgedeckt = G.hinterhalt_aufgedeckt(e, EXPOSAMI_A250)
    st >> exp
    exp.false >> ges
    sieg = e.zaehler(b8(250), 0, op="set")

    def kampf_250(param):
        r = e.wenn(C.von(159))
        for zweig, nr in ((r.true, 88), (r.false, 89)):
            k = e.kampf(nr, param=param)
            zweig >> k
            k.won >> sieg
        return r
    ges.true >> kampf_250(2)
    aufgedeckt >> kampf_250(2)
    t = e.text("E37")
    # A97 (DU-1, Nutzerentscheidung 22.12.2026): Dunkelheit – die Pfeile treffen niemanden von uns, Kampf wie gesichert, 15 AP
    dunkel = G.mehr_inhalt(e, G.zauber_kann(G.DUNKELHEIT, G.DUNKELHEIT_AE))
    ges.false >> dunkel
    dunkel.false >> t
    dt = e.text(eigen=SCHWARZ["frage"])
    dm = e.mc("=das Licht über dem Weg mit Dunkelheit löschen?", "=in Deckung gehen?")
    dunkel.true >> dt >> dm
    dm.o2 >> t
    d_ein, dk, d_gut, d_schlecht = G.zauber_ausgang(e, G.DUNKELHEIT, G.DUNKELHEIT_AE, dt)
    dm.o1 >> d_ein
    d_held = "{hero:%s}" % dk.id
    d_ap, d_aus = G.einmal_ap(e, "reise_a250_darkness_ap", 15, ref=dk)
    d_gut >> e.text(eigen=SCHWARZ["gelungen"].format(held=d_held)) >> d_ap
    d_aus >> kampf_250(2)
    d_schlecht >> e.text(eigen=SCHWARZ["misslungen"].format(held=d_held)) >> t
    k1 = kampf_250(1)
    vorher = t
    for nr in (1, 2, 3, 4):
        h = e.held(nr=nr)
        vorher >> h
        s = e.le("-(1W6+4-rs)", ziel="ref", ref=h)
        h >> s
        h.none >> k1
        vorher = s
    vorher >> k1

    e = ev(251, "Patrouille", "Abschnitt 251 (23 – 191), auf halber Strecke, jede Richtung")
    patrouille_abschnitt(e, 251, 191, 3, 4)

    e = ev(253, "Orkpatrouille", "Abschnitt 253 (30 – 194), auf halber Strecke, jede Richtung")
    orkpatrouille_abschnitt(e, 253, 194, 1, 2)

    e = ev(254, "Überfall (1 Gegner)", "Abschnitt 254 (76 – 195), auf halber Strecke, einmalig",
           "Im Original nie erreicht (Byte 8 ist von Anfang an 0 und wird nie gesetzt); hier mit Startwert 1 einmal erreichbar (F72, START_ERREICHBAR).")
    ueberfall_einmalig(e, 254, 195, 55, 56, anzahl="1")

    e = ev(257, "Der Absturz beim Klettern", "Abschnitt 257 (107 – 89, Gebirge), auf halber Strecke, bei jedem Durchgang",
           "Erschwernis W20 − 5 × Byte 8 (je öfter jemand stürzte, desto leichter). Angeseilt: Verlust linke Hand (Platz 12), mit 40 % rechte Hand (Platz 3), "
           "Wasserschlauch und zwei Gegenstände aus Plätzen W16 + 15 (Vermutung: gemeint ist der Rucksack).")
    st = e.start()
    h = e.held("worst", nach=("skill", 10))
    p = G.besen(e.probe("skill", 10, mod_expr=f"1W20-5*{b8(257)}", wer="ref", ref=h), "über die Felswand")
    e.kette(st, e.bild("FEATS64.NVF", 25), h, p)
    t39 = e.text("E39", args=[h.held])
    p.fail >> t39
    seil = e.wenn(C.flag("reise_roped_up_in_mountains"))
    erh = e.zaehler(b8(257), 1, max=40)
    t39 >> erh >> seil
    t40 = e.text("E40", args=[h.held])
    seil.true >> t40
    links = e.wirkung("item_destroy", ziel="ref", ref=h, slot="left_hand")
    rechts = e.wirkung("item_destroy", ziel="ref", ref=h, slot="right_hand", chance=40)
    schlauch = e.item_weg(30, 1, held=h)
    r1 = e.wirkung("item_destroy", ziel="ref", ref=h, slot="random_backpack")
    e.kette(t40, links, rechts, schlauch)
    schlauch >> r1
    schlauch.not_found >> r1
    e.kette(r1, e.wirkung("item_destroy", ziel="ref", ref=h, slot="random_backpack"), e.tagebuch("A123", args=[h.held]))
    seil.false >> e.text("E41", args=[h.held]) >> e.tagebuch("A134", args=[h.held]) >> e.npc("hero_leave", ref=h)

    e = ev(259, "Die Furt", "Abschnitt 259 (23 – 44, Sumpf), auf halber Strecke, bei jedem Durchgang")
    ein, _ = G.furt(e)
    e.start() >> ein

    return d


# G21.1 (Forum B-64): Reiten bei den Steppenrindern (A32, A83, A136); {held} = bester Reiter
RIND_ZUREITEN = "eines der Tiere einfangen und zureiten,"
RIND_GERITTEN = ("{held} schwingt sich auf den Rücken eines Rindes und hält sich mit Mühe, während das Tier bockend über "
                 "die Steppe jagt – so lange, bis es erschöpft zusammenbricht. Das Fleisch reicht für alle.")
RIND_ABGEWORFEN = ("{held} schwingt sich auf den Rücken eines Rindes, doch schon nach wenigen Sprüngen fliegt der "
                   "Reiter in hohem Bogen ins Gras. Die Herde trabt davon.")


# G21.1: Rondra-Geweihte in A0 (Forum B-18: erfahrene Gruppen, Forum B-17: Warnung vor ehrlosem Kampf)
RONDRA_DANK = ("Noch ehe Ihr nach ihren Wunden sehen könnt, schlägt die Geweihte die Augen auf. „Ohne Euch läge ich jetzt tot hier“, sagt sie nüchtern. „Um Hilfe gerufen habe ich nicht, aber ich stehe in Eurer Schuld. "
               "Ihr kämpft wie Leute, die wissen, was sie tun – Rondra sei mit Euch.“ Dann nickt sie Euch knapp zu und "
               "verschwindet im Wald.")
RONDRA_WARNUNG = ("„Doch hört wohl: Unsere Gabe ist den Ehrenhaften vorbehalten. Streicht kein Gift an Eure Waffen, und "
                  "schlagt keinen Feind nieder, der vor Euch flieht und Euch den Rücken kehrt. Wer es dennoch tut, dem "
                  "nehmen wir wieder, was wir ihm geliehen haben.“")
