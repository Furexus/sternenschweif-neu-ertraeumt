"""Eigene Ereignisse der Überlandreise (A97, Nutzerentscheidung 18.12.2026, docs/analyse/5_ENTWUERFE_TALENTE.md).

Feste Ereignisse auf bestimmten Strecken: Start-Knoten `routes` (Abschnittsnummern) und `fraction` (Anteil der Strecke
von der Anfangskreuzung aus). tools/reise_godot.py setzt je Strecke einen festen Marker (`TravelEventMarker.fixed`), der
bei jedem Durchgang läuft, unabhängig vom Auslöser des Abschnitts (SECTION Byte 8) – ob etwas geschieht, entscheidet
das Ereignis (Merker, Schalter A97). Dazu ohne Strecke: die Verfolger (T-26, aus der Reise gestartet) und die Räuber
der Herberge in Nordhag (F-2, aus dem Dorfmenü von Nordhag).
Alles nur mit A97 „modern“ (Schalter `no_extra_probes` aus); Mammut, Wildschweine und Haubenottern mit A121.
"""

from bau import Datei, C, REISE
import gemeinsam as G

DOKU = "docs/analyse/5_ENTWUERFE_TALENTE.md"
KUERZEL = {**REISE, "RC": "RCHEATXT.LTX"}

KLETTERHAKEN = 40
PROVIANT = 45
FAEHRTENSUCHEN = 26
VERSTECKEN = 17
BEKEHREN = 19
ORIENTIERUNG = 28
SCHLEICHEN = 13
ARMREIF = 404
ARMREIF_ROT = 323           # HA −3, im Original ohne Fundort
SKELETT = 6
HOEHLENSPINNEN = 9          # FST110, sieben Höhlenspinnen (hier zwei)
HARPYIEN_BERG = 63          # FST128_1: Brett im Gebirge mit drei Gegnern (für die Skelette)
RAEUBER = 53                # FST099_3: fünf Räuber
VERFOLGER_TEXT = "RC14"     # „Eure Verfolger haben Euch eingeholt“ (wie die Reise)


def p(h):
    """Fürwörter des Helden aus Knoten h"""
    return lambda form: G._p(h, form)


def fest(e, routen, anteil=0.5):
    """Start-Knoten eines festen Reiseereignisses; liefert den Start."""
    st = e.start()
    st.d["routes"] = list(routen)
    st.d["fraction"] = anteil
    return st


# ====================================================================== K-1 Der Kamin
KAMIN_ROUTEN = {44: (59, 60), 49: (63, 64), 224: (168, 174)}
KAMIN_AP = 10
KAMIN = {
    44: "Ein Felssturz hat den Pfad verschüttet. Wo vorher der Weg am Hang entlangführte, türmen sich nun Felsbrocken, so "
        "groß wie Ochsenkarren, aufeinander. Links steigt die Wand senkrecht empor, rechts fällt sie ab in eine Schlucht, aus "
        "der das Rauschen eines Wildbachs heraufdringt. Nur an einer Stelle hat der Fels einen schmalen Kamin gebildet – eine "
        "Spalte, gerade breit genug für einen Menschen, die etwa zehn Schritt hinauf zu einem Absatz führt. Dahinter, so "
        "scheint es, geht der Pfad weiter. Wollt Ihr",
    49: "Hinter einer Wegbiegung endet der Pfad jäh vor einer Wand aus Geröll und zersplittertem Fels. Im letzten Winter muss "
        "hier der halbe Berg heruntergekommen sein: Zwischen den Brocken stecken entwurzelte Latschenkiefern, und noch immer "
        "rieselt hin und wieder ein Steinchen den Hang hinab. Kalter Wind pfeift durch einen engen Kamin, der sich zwischen "
        "zwei Felsplatten bis zu einem schmalen Sims hinaufzieht – zehn Schritt, vielleicht zwölf. Von dort oben aus könnte "
        "man den Pfad jenseits des Bergsturzes erreichen. Wollt Ihr",
    224: "Dichter Nebel kriecht über den Pass, und beinahe lauft Ihr gegen die Felswand, die plötzlich vor Euch aufragt. Ein "
         "Steinschlag hat den Weg unter sich begraben; die Brocken sind von Flechten überzogen, nass und glitschig vom Dunst. "
         "Irgendwo unter Euch kollert ein Stein in die Tiefe – Ihr hört ihn lange fallen. Nur ein schmaler Kamin, kaum "
         "schulterbreit, führt durch den Fels hinauf ins Graue. Dort oben, verborgen im Nebel, muss der Pfad weitergehen. "
         "Wollt Ihr",
}
KAMIN_KURZ = ("Wieder steht Ihr vor dem Felssturz und dem engen Kamin. Diesmal kennt Ihr die Griffe und Tritte; Stück für "
              "Stück stemmt Ihr Euch hinauf, und bald liegt das Geröll hinter Euch.")
KAMIN_SEIL = ("Ihr beratet Euch kurz. {held}, der beste Kletterer unter Euch, soll als Erster hinauf und das Seil oben "
              "festmachen.")
KAMIN_OHNE = "Ein Seil habt Ihr nicht – jeder muss sich aus eigener Kraft hinaufarbeiten."
KAMIN_HOCH = ("Mit Rücken und Füßen gegen die Wände gestemmt, schiebt sich {held} Stück für Stück nach oben. Oben angekommen, "
              "schlingt {er} das Seil um einen Felszacken und lässt das Ende zu Euch hinab.")
KAMIN_RUTSCHT = ("Auf halber Höhe rutscht {held} ab und schlittert mit aufgeschürften Händen zurück auf den Grund. {Er} "
                 "flucht, reibt sich die Handflächen und setzt erneut an – diesmal weiß {er}, welcher Griff nicht hält.")
KAMIN_AM_SEIL = ("Am Seil ist es leichter: Griff um Griff zieht sich {held} hinauf, bis {ihn} die Hände von oben packen und "
                 "über die Kante ziehen.")
KAMIN_HAENGT = ("{held} verliert den Halt und hängt plötzlich frei im Seil, pendelt gegen den Fels und schrammt sich das "
                "Knie auf. Mit vereinten Kräften zieht Ihr {ihn} hinauf.")
KAMIN_ALLEIN = "Mit Rücken und Füßen gegen die Wände gestemmt, schiebt sich {held} Stück für Stück nach oben."
KAMIN_ALLE_OBEN = ("Schließlich steht Ihr alle auf dem Absatz, keuchend und mit zerschundenen Händen. Jenseits des Felssturzes "
                   "setzt sich der Pfad fort, als wäre nichts gewesen.")
KAMIN_RUCKSACK = ("Auf halber Höhe stößt {held} gegen etwas Weiches: Im Kamin klemmt ein alter, verwitterter Rucksack. Wem er "
                  "gehört hat, wisst Ihr nicht – vielleicht einem Wanderer, der hier weniger Glück hatte als Ihr. Darin "
                  "findet Ihr einen Kletterhaken und zwei Proviantpakete.")
KAMIN_UMWEG = "{held} entdeckt einen Wildwechsel, der in weitem Bogen um den Felssturz herumführt. Nach drei Stunden seid Ihr auf der anderen Seite."
KAMIN_SACKGASSE = "Der Wildwechsel endet an einer Felskante. Ihr müsst zurück – drei Stunden sind verloren."
KAMIN_UMKEHREN = "Ihr seht ein, dass hier kein Durchkommen ist, und kehrt um."


def kamin(d):
    e = d.ereignis("Kamin", "A97: Der Kamin (Klettern)",
                   wo="Abschnitte 44, 49 und 224 (Gebirge), auf halber Strecke, bei jedem Durchgang, bis der Kamin bezwungen ist",
                   notiz="K-1 (Nutzerentscheidung 18.12.2026). Mit Seil (oder Seilzauber des Magierstabs) klettert der beste "
                         "Kletterer zuerst (Klettern +3, bis es gelingt), die übrigen am Seil (Klettern +1, misslungen 1 SP). "
                         "Ohne Seil klettert jeder, bis es gelingt (Klettern +3, jeder weitere Versuch 1 leichter, je Fehlschlag "
                         "1W6 SP). Umweg: Orientierung +2 (3 Stunden). Umkehren: der Kamin kommt beim nächsten Durchgang wieder.")
    st = fest(e, KAMIN_ROUTEN)
    mi = G.mehr_inhalt(e)
    st >> mi
    for nr, kreuzungen in KAMIN_ROUTEN.items():
        merker = f"reise_chimney_{nr}_climbed"
        hier = e.wenn(C.von(*kreuzungen))
        (mi.true if nr == 44 else mi.false) >> hier
        mi = hier
        offen = e.wenn(C.flag(merker, False))
        hier.true >> offen
        offen.false >> e.text(eigen=KAMIN_KURZ) >> e.minuten(30)
        intro = e.text(eigen=KAMIN[nr], bild=("FEATS64.NVF", 25))
        m = e.mc("=durch den Kamin hinaufklettern?", "=einen Umweg über den Hang suchen?", "=umkehren?")
        m_ohne = e.mc("=durch den Kamin hinaufklettern?", "=umkehren?")
        offen.true >> intro >> m
        geschafft = e.notiz("oben")
        e.kette(geschafft, e.text(eigen=KAMIN_ALLE_OBEN), e.ap(KAMIN_AP), e.setze(merker), e.minuten(45))
        for menue in (m, m_ohne):
            menue.o1 >> kamin_klettern(e, geschafft)
        m.o3 >> e.text(eigen=KAMIN_UMKEHREN) >> e.umkehren()
        m_ohne.o2 >> e.text(eigen=KAMIN_UMKEHREN) >> e.umkehren()
        o = e.probe("skill", ORIENTIERUNG, mod=2)
        m.o2 >> o
        e.kette(o.success >> e.text(eigen=KAMIN_UMWEG.format(held=o.held)), e.stunden(3), e.setze(merker))
        e.kette(o.fail >> e.text(eigen=KAMIN_SACKGASSE), e.stunden(3), m_ohne)


def kamin_klettern(e, geschafft):
    """Den Kamin hinauf; danach → geschafft. Liefert den Eingang."""
    seil = e.wenn(*G.seil_da(), oder=True)
    # mit Seil: der beste Kletterer zuerst, bis es gelingt; dann die übrigen am Seil
    erst = e.held("best", nach=("skill", G.KLETTERN))
    seil.true >> erst
    erst.none >> geschafft
    t = e.text(eigen=KAMIN_SEIL.format(held=erst.held))
    erst >> t
    versuch = e.probe("skill", G.KLETTERN, mod_expr="3-tmp_climb_tries", wer="ref", ref=erst)
    e.kette(t, e.zaehler("tmp_climb_tries", 0, op="set"), versuch)
    rutscht = e.text(eigen=KAMIN_RUTSCHT.format(held=erst.held, Er=p(erst)("Er"), er=p(erst)("er")))
    e.kette(versuch.fail >> rutscht, e.le("-1W6", ziel="ref", ref=erst, grenze=1), e.zaehler("tmp_climb_tries", 1), versuch)
    sinne = e.probe("skill", G.SINNESSCHAERFE, mod=4, wer="ref", ref=erst)
    versuch.success >> e.text(eigen=KAMIN_HOCH.format(held=erst.held, er=p(erst)("er"))) >> sinne
    andere = e.jeder(ohne=erst)
    sinne.fail >> andere
    e.kette(sinne.success >> e.text(eigen=KAMIN_RUCKSACK.format(held=erst.held)), e.item(KLETTERHAKEN), e.item(PROVIANT, 2), andere)
    am_seil = e.probe("skill", G.KLETTERN, mod=1, wer="ref", ref=andere)
    andere.each >> am_seil
    am_seil.success >> e.text(eigen=KAMIN_AM_SEIL.format(held=andere.held, ihn=p(andere)("ihn")))
    e.kette(am_seil.fail >> e.text(eigen=KAMIN_HAENGT.format(held=andere.held, ihn=p(andere)("ihn"))),
            e.le(-1, ziel="ref", ref=andere, grenze=1), e.minuten(15))
    andere.port("after") >> geschafft
    # ohne Seil: jeder klettert, bis es gelingt (jeder weitere Versuch 1 leichter)
    r = e.jeder()
    seil.false >> e.text(eigen=KAMIN_OHNE) >> r
    allein = e.probe("skill", G.KLETTERN, mod_expr="3-tmp_climb_tries", wer="ref", ref=r)
    e.kette(r.each >> e.zaehler("tmp_climb_tries", 0, op="set"), allein)
    allein.success >> e.text(eigen=KAMIN_ALLEIN.format(held=r.held))
    e.kette(allein.fail >> e.text(eigen=KAMIN_RUTSCHT.format(held=r.held, Er=p(r)("Er"), er=p(r)("er"))),
            e.le("-1W6", ziel="ref", ref=r, grenze=1), e.zaehler("tmp_climb_tries", 1), allein)
    r.port("after") >> geschafft
    return seil


# ====================================================================== K-2 Der Zwerg am Seil
ZWERG_ROUTE = 133
ZWERG_MERKER = "reise_dwarf_on_rope_met"
ZWERG = {
    "auftakt": "Hilferufe hallen von den Felswänden wider. Unterhalb des Pfades, vielleicht fünfzehn Schritt tiefer, klammert "
               "sich ein Zwerg an einen schmalen Felsvorsprung. Neben ihm baumelt ein gerissenes Seil im Wind. „Bei Angroschs "
               "Bart, endlich! Mein Seil ist gerissen, und ich hab mir den Knöchel verdreht! Holt mich hier rauf, und Ihr sollt "
               "es nicht bereuen!“ Wollt Ihr",
    "hinab": "{held} steigt über die Kante und tastet sich Griff um Griff zu dem Zwerg hinab. Unten angekommen, packt {er} ihn "
             "am Gürtel, und gemeinsam arbeiten sich die beiden wieder hinauf, der Zwerg schnaufend und fluchend, {held} mit "
             "zusammengebissenen Zähnen.",
    "abgerutscht": "Auf halbem Weg bricht ein Stück Fels unter {held} weg. {Er} rutscht ein paar Schritt tiefer, bekommt einen "
                   "Wurzelstock zu fassen und zieht sich mit blutigen Händen wieder zum Pfad hinauf. Der Zwerg klammert sich "
                   "noch immer an seinen Vorsprung.",
    "seil_gut": "{held} knüpft eine feste Schlinge und lässt sie hinab. Der Zwerg legt sie sich unter die Arme. Der Knoten hält; "
                "zu dritt zieht Ihr ihn herauf.",
    "seil_schlecht": "Die Schlinge rutscht dem Zwerg unter den Achseln durch – im letzten Augenblick bekommt er den Vorsprung "
                     "wieder zu fassen. „Bei allen Hämmern! Einen richtigen Knoten, wenn ich bitten darf!“",
    "zureden": "{held} kniet sich an die Kante und redet ruhig auf den Zwerg ein: wo der nächste Griff ist, wohin er den "
               "gesunden Fuß setzen soll, dass er es schaffen kann.",
    "zureden_gut": "Der Zwerg holt tief Luft, beißt die Zähne zusammen und klettert, Griff um Griff, bis Ihr ihn am Kragen "
                   "packen und über die Kante ziehen könnt.",
    "zureden_schlecht": "Der Zwerg setzt den verletzten Fuß auf, schreit auf – und verliert den Halt. Ohne einen Laut stürzt er "
                        "in die Tiefe. Lange starrt Ihr in den Abgrund, doch dort unten regt sich nichts mehr.",
    "lohn": "Oben lässt sich der Zwerg schwer atmend auf einen Stein fallen. „Barbosch, Sohn des Bargrom, Erzsucher aus "
            "Finsterkoppen“, stellt er sich vor und reibt sich den Knöchel. „Ohne Euch wäre ich da unten verhungert – oder die "
            "Geier hätten mich geholt.“ Er kramt in seinem Bündel und drückt Euch einen Beutel mit Münzen und ein kleines "
            "versiegeltes Fläschchen in die Hand. „Ein Elixier gegen Krankheiten, vom besten Alchimisten in Finsterkoppen. Ich "
            "hab’s für schlechte Zeiten aufgehoben – aber Ihr habt es Euch verdient.“ Dann humpelt er, auf einen Stock gestützt, "
            "davon.",
    "armreif": "Nach ein paar Schritten bleibt er stehen und humpelt noch einmal zurück. „Und Ihr“, brummt er und zieht {held} "
               "einen schmalen roten Reif über die Hand, „Ihr seid zu mir heruntergekommen. Den hat mein Oheim getragen, der "
               "konnt’ keinen Schacht hinunterschauen, ohne dass ihm die Knie schlotterten. Ich brauch ihn nicht – mir reicht "
               "ein besseres Seil.“",
    "weiter": "Ihr wendet Euch ab. Die Rufe des Zwergs folgen Euch noch lange den Pfad entlang, bis der Wind sie verschluckt.",
    "tagebuch_gerettet": "Im Gebirge haben wir den Zwerg Barbosch aus Finsterkoppen gerettet, der an einer Felswand festsaß.",
    "tagebuch_tot": "Im Gebirge stürzte ein Zwerg vor unseren Augen in die Tiefe. Wir konnten ihn nicht retten.",
}
ZWERG_AP_KLETTERN = 20
ZWERG_AP_SEIL = 15


def zwerg(d):
    e = d.ereignis("Zwerg", "A97: Der Zwerg am Seil (Klettern, Fesseln, Bekehren)",
                   wo="Abschnitt 133 (Gebirge, bei Finsterkoppen), auf halber Strecke, einmalig",
                   notiz="K-2 (Nutzerentscheidung 18.12.2026): Hinabklettern Klettern +4 (20 AP), Seil (nur mit Seil oder "
                         "Seilzauber) Fesseln +2, zweiter Versuch ±0 (15 AP), Zureden Bekehren +3 (misslungen stürzt er ab), "
                         "Weiterziehen Rondra −20. Lohn: 1W20 Dukaten und ein Anti-Krankheitselixier; wer selbst "
                         "hinabklettert, dazu den Armreif (rot, 323; Nutzerentscheidung 22.12.2026).")
    st = fest(e, (ZWERG_ROUTE,))
    mi = G.mehr_inhalt(e, C.flag(ZWERG_MERKER, False))
    st >> mi
    m = e.mc("=zu ihm hinabklettern?", ("=ihm ein Seil hinunterlassen?", list(G.seil_da()), "disable"),
             "=ihm gut zureden und ihn selbst klettern lassen?", "=weiterziehen?")
    m.d["options"][1]["requires"]["combine"] = "or"
    e.kette(mi.true >> e.setze(ZWERG_MERKER), e.text(eigen=ZWERG["auftakt"]), m)

    def lohn_kette():
        text = e.text(eigen=ZWERG["lohn"])
        return text, e.kette(text, e.geld("+1W20*100"), e.item(G.ANTI_KRANKHEIT), e.tagebuch(eigen=ZWERG["tagebuch_gerettet"]))

    lohn, _ = lohn_kette()
    lohn_hinab, ende_hinab = lohn_kette()
    # ① hinab
    h = e.held("choose")
    m.o1 >> h
    h.none >> m
    k = e.probe("skill", G.KLETTERN, mod=4, wer="ref", ref=h)
    h >> k
    e.kette(k.success >> e.text(eigen=ZWERG["hinab"].format(held=h.held, er=p(h)("er"))), e.ap(ZWERG_AP_KLETTERN, ziel="ref", ref=h), lohn_hinab)
    e.kette(ende_hinab, e.text(eigen=ZWERG["armreif"].format(held=h.held)), e.item(ARMREIF_ROT, held=h))
    e.kette(k.fail >> e.text(eigen=ZWERG["abgerutscht"].format(held=h.held, Er=p(h)("Er"))), e.le("-2W6", ziel="ref", ref=h, grenze=1), m)
    # ② Seil
    s = e.held("choose")
    m.o2 >> s
    s.none >> m
    f1 = e.probe("skill", G.FESSELN, mod=2, wer="ref", ref=s)
    f2 = e.probe("skill", G.FESSELN, mod=0, wer="ref", ref=s)
    s >> f1
    gut = e.text(eigen=ZWERG["seil_gut"].format(held=s.held))
    e.kette(gut, e.ap(ZWERG_AP_SEIL, ziel="ref", ref=s), lohn)
    f1.success >> gut
    f2.success >> gut
    f1.fail >> e.text(eigen=ZWERG["seil_schlecht"]) >> f2
    f2.fail >> e.text(eigen=ZWERG["seil_schlecht"]) >> m
    # ③ zureden
    b = e.probe("skill", BEKEHREN, mod=3)
    m.o3 >> b
    e.kette(b.success >> e.text(eigen=ZWERG["zureden"].format(held=b.held)), e.text(eigen=ZWERG["zureden_gut"]), lohn)
    e.kette(b.fail >> e.text(eigen=ZWERG["zureden"].format(held=b.held)), e.text(eigen=ZWERG["zureden_schlecht"]),
            e.tagebuch(eigen=ZWERG["tagebuch_tot"]))
    # ④ weiter
    m.o4 >> e.text(eigen=ZWERG["weiter"]) >> e.gott(G.RONDRA, -20)


# ====================================================================== K-3 Die Kristallhöhle
HOEHLE_ROUTE = 50
HOEHLE_MERKER = "reise_crystal_cave_found"
HOEHLE_AP = 25
HOEHLE_KRISTALLE = 10
HOEHLE_SPLITTER = 408        # IN +1 am Hals, nur mit gelungenem Gefahrensinn (Nutzerentscheidung 22.12.2026)
HOEHLE = {
    "auftakt": "Hoch oben in der Felswand, gut zwanzig Schritt über dem Pfad, bricht das Sonnenlicht sich in etwas, das wie "
               "tausend kleine Spiegel funkelt. Eine Höhlenöffnung, kaum größer als ein Fenster, und davor eine Kante aus "
               "glitzerndem Gestein. Der Weg hinauf führt über Risse und schmale Bänder, die wie von Riesenhand in den Fels "
               "gekratzt sind. Wollt Ihr",
    "haken": "{held} schlägt Kletterhaken in die Risse und sichert sich Stück für Stück.",
    "sturz": "Zwei Mannslängen unter der Öffnung bricht ein Felsband unter {held} weg. {Er} stürzt, prallt gegen die Wand und "
             "landet hart auf dem Geröll am Fuß des Felsens. Für heute ist an einen zweiten Versuch nicht zu denken – und als "
             "Ihr am nächsten Morgen hinaufseht, liegt die Wand im Schatten, und das Funkeln ist verschwunden.",
    "oben": "Schwer atmend zieht sich {held} über die Kante. Vor {ihm} öffnet sich eine niedrige Höhle, deren Wände über und "
            "über mit Kristallen besetzt sind – milchig weiße, rauchgraue und einige von tiefem Violett.",
    "warnung": "Kurz vor der Öffnung hält {held} inne. Ein fauliger Geruch weht aus der Höhle, und auf dem Sims liegen "
               "abgenagte Knochen. Irgendetwas lebt dort drinnen. Will {er}",
    "zurueck": "{held} tastet sich so leise, wie {er} gekommen ist, wieder hinab. Was auch immer in der Höhle haust – heute "
               "soll es schlafen.",
    "angriff": "Aus der Dunkelheit hinter den Kristallen schießen zwei Höhlenspinnen hervor, groß wie Hunde, die Kieferzangen "
               "weit gespreizt. Ihr könnt von unten nur hilflos zusehen – {held} ist auf sich allein gestellt.",
    "hinterhalt": "{held} zieht leise die Waffe und wartet im Schatten neben dem Eingang. Als zwei Höhlenspinnen, groß wie "
                  "Hunde, aus der Dunkelheit hervorkriechen, schlägt {er} zu, ehe sie {ihn} bemerken.",
    "sieg": "Die Spinnen zucken ein letztes Mal und bleiben reglos liegen. {held} bricht die schönsten Kristalle aus der Wand, "
            "wickelt sie in ein Tuch und klettert vorsichtig wieder zu Euch hinab. Im Licht der Sonne funkeln sie wie "
            "gefrorenes Feuer.",
    "splitter": "Mit geschärften Sinnen sieht sich {held} in der Höhle um. Zwischen den Kristallen fällt {ihm} einer auf, der "
                "anders ist als die übrigen: grün, glatt geschliffen und in eine uralte Fassung geschlagen. Er ist warm. Und "
                "während {held} ihn noch betrachtet, weiß {er} plötzlich, dass gleich ein Stein aus der Decke brechen wird – "
                "und tritt zur Seite, einen Herzschlag, bevor er aufschlägt.",
    "weiter": "Ihr werft einen letzten Blick hinauf zu dem Funkeln und zieht weiter.",
}


def kristallhoehle(d):
    e = d.ereignis("Kristallhoehle", "A97: Die Kristallhöhle (Klettern, Gefahrensinn)",
                   wo="Abschnitt 50 (Gebirge), auf halber Strecke, einmalig",
                   notiz="K-3 (Nutzerentscheidung 18.12.2026): ein gewählter Held klettert (Klettern +5, mit Kletterhaken "
                         "−2; misslungen 2W6 SP); verdeckt Gefahrensinn: gewarnt kann er umkehren oder den Kampf beginnen. "
                         "Zwei Höhlenspinnen, nur er kämpft. Lohn: 10 Edelsteine, 25 AP; wer gewarnt "
                         "war und auflauert, findet dazu den Splitter der Tiefe (408, IN +1).")
    st = fest(e, (HOEHLE_ROUTE,))
    mi = G.mehr_inhalt(e, C.flag(HOEHLE_MERKER, False))
    st >> mi
    m = e.mc("=hinaufklettern?", "=weiterziehen?")
    e.kette(mi.true >> e.setze(HOEHLE_MERKER), e.text(eigen=HOEHLE["auftakt"]), m)
    m.o2 >> e.text(eigen=HOEHLE["weiter"])
    h = e.held("choose")
    m.o1 >> h
    h.none >> e.text(eigen=HOEHLE["weiter"])
    haken = e.wenn(C.item(KLETTERHAKEN))
    h >> haken
    mit = e.probe("skill", G.KLETTERN, mod=3, wer="ref", ref=h)
    ohne = e.probe("skill", G.KLETTERN, mod=5, wer="ref", ref=h)
    haken.true >> e.text(eigen=HOEHLE["haken"].format(held=h.held)) >> mit
    haken.false >> ohne
    sturz = e.text(eigen=HOEHLE["sturz"].format(held=h.held, Er=p(h)("Er")))
    sturz >> e.le("-2W6", ziel="ref", ref=h, grenze=1)
    oben = e.text(eigen=HOEHLE["oben"].format(held=h.held, ihm=p(h)("ihm")))
    for pr in (mit, ohne):
        pr.fail >> sturz
        pr.success >> oben
    gefahr = e.probe("skill", G.GEFAHRENSINN, mod=0, wer="ref", ref=h)
    oben >> gefahr
    sieg = e.notiz("Sieg")
    e.kette(sieg, e.text(eigen=HOEHLE["sieg"].format(held=h.held)), e.item(G.EDELSTEIN, HOEHLE_KRISTALLE, held=h),
            e.ap(HOEHLE_AP, ziel="ref", ref=h))
    # ohne Warnung greifen die Spinnen zuerst an
    k1 = e.kampf(HOEHLENSPINNEN, anzahl="2", allein=h, param=1)
    gefahr.fail >> e.text(eigen=HOEHLE["angriff"].format(held=h.held)) >> k1
    k1.won >> sieg
    # gewarnt: leise zurück oder selbst zuerst zuschlagen
    w = e.mc("=leise wieder hinabsteigen?", "=sich auf die Lauer legen?")
    gefahr.success >> e.text(eigen=HOEHLE["warnung"].format(held=h.held, er=p(h)("er"))) >> w
    w.o1 >> e.text(eigen=HOEHLE["zurueck"].format(held=h.held, er=p(h)("er")))
    k2 = e.kampf(HOEHLENSPINNEN, anzahl="2", allein=h, param=2)
    w.o2 >> e.text(eigen=HOEHLE["hinterhalt"].format(held=h.held, er=p(h)("er"), ihn=p(h)("ihn"))) >> k2
    e.kette(k2.won, e.text(eigen=HOEHLE["splitter"].format(held=h.held, er=p(h)("er"), ihm=p(h)("ihm"))),
            G.fund(e, HOEHLE_SPLITTER, sieg, held=h))


# ====================================================================== SB-7 Der Bienenbaum
BIENEN_ROUTE = 165
BIENEN_MERKER = "reise_bee_tree_found"
BIENEN_AP = 20
BIENEN_HONIG = 3            # Proviantpakete
BIENEN = {
    "auftakt": "Ein tiefes, gleichmäßiges Summen erfüllt die Luft. Am Wegrand steht eine uralte, vom Blitz gespaltene Eiche, "
               "und aus einem Astloch in Mannshöhe quellen Bienen hervor, ein dunkler, wimmelnder Strom. Süßer Duft liegt in "
               "der Luft: Der hohle Stamm muss voller Waben sein, schwer von wildem Honig. Wollt Ihr",
    "rauch_hinweis": "{held} betrachtet den Baum mit kundigem Blick. „Mit Rauch geht es leichter“, meint {er}. „Rauch macht "
                     "die Bienen schläfrig – dann stechen sie nicht.“",
    "rauch": "{held} hält die brennende Fackel an das Astloch und fächelt den Qualm hinein. Das Summen wird leiser, träger, "
             "und schließlich kriechen die Bienen nur noch benommen über die Rinde. In aller Ruhe bricht {held} die Waben aus "
             "dem Stamm – triefend vor goldenem Honig.",
    "greift": "{held} krempelt den Ärmel hoch und schiebt den Arm vorsichtig in das Astloch. Sofort laufen Dutzende Bienen "
              "über {seine} Haut, kitzelnd und summend.",
    "geschickt": "Langsam, ohne hastige Bewegung, tastet sich {held} zu den Waben vor und bricht sie Stück für Stück heraus. "
                 "Die Bienen krabbeln über {seine} Hand, doch keine sticht. Als {er} den Arm schließlich herauszieht, hält {er} "
                 "eine triefende Wabe voll goldenem Honig.",
    "gestochen": "Da sticht die erste Biene zu, mitten in den Handrücken. Dann die zweite, die dritte. Der Schmerz ist "
                 "scharf und brennend, und überall auf {seinem} Arm summt es.",
    "still": "{held} beißt die Zähne zusammen und zieht den Arm ganz langsam heraus, ohne zu zucken, ohne zu schlagen. Nur ein "
             "paar Stiche hat {er} abbekommen – und in der Hand hält {er} eine dicke Wabe voller Honig.",
    "zappelt": "{held} reißt den Arm aus dem Stamm und schlägt wild um sich. Das ist ein Fehler: Wie eine dunkle Wolke stürzt "
               "sich das ganze Volk auf {ihn}. Schreiend rennt {held} davon, bis {er} sich in einen Bach werfen kann. Den Honig "
               "hat {er} irgendwo im Gras verloren.",
    "weiter": "Ihr lasst die Bienen in Ruhe und zieht weiter. Das Summen begleitet Euch noch ein paar Schritte.",
    "honig": "Ihr teilt den Honig auf. Eingewickelt in Blätter wird er sich eine Weile halten.",
}


def bienenbaum(d):
    e = d.ereignis("Bienenbaum", "A97: Der Bienenbaum (Wildnisleben, Tierkunde, Selbstbeherrschung)",
                   wo="Abschnitt 165 (Wald), auf halber Strecke, einmalig",
                   notiz="SB-7 (Nutzerentscheidung 18.12.2026): verdeckte Probe Tierkunde des Besten – gelungen gibt es die "
                         "Antwort „ausräuchern“ (nur mit Fackel wählbar, dann ohne Probe). Sonst holt ein gewählter Held den "
                         "Honig: Wildnisleben ±0; misslungen wird er gestochen und legt Selbstbeherrschung ±0 ab – gelungen "
                         "1 SP und 20 AP (mit Honig), misslungen 1W6+2 SP (ohne Honig). Honig: 3 Proviantpakete.")
    st = fest(e, (BIENEN_ROUTE,))
    mi = G.mehr_inhalt(e, C.flag(BIENEN_MERKER, False))
    st >> mi
    tk = e.probe("skill", G.TIERKUNDE, mod=0)
    e.kette(mi.true >> e.setze(BIENEN_MERKER), e.text(eigen=BIENEN["auftakt"]), tk)
    fackel = [C.item(G.FACKELN[0]), C.item(G.FACKELN[1])]
    m_rauch = e.mc("=den Honig holen?", ("=die Bienen mit einer Fackel ausräuchern?", fackel, "disable"), "=weiterziehen?")
    m_rauch.d["options"][1]["requires"]["combine"] = "or"
    m = e.mc("=den Honig holen?", "=weiterziehen?")
    tk.success >> e.text(eigen=BIENEN["rauch_hinweis"].format(held=tk.held, er=p(tk)("er"))) >> m_rauch
    tk.fail >> m
    honig = e.text(eigen=BIENEN["honig"])
    honig >> e.item(PROVIANT, BIENEN_HONIG)
    m_rauch.o3 >> e.text(eigen=BIENEN["weiter"])
    m.o2 >> e.text(eigen=BIENEN["weiter"])
    # ausräuchern
    f = e.held("first", traegt={"items": list(G.FACKELN)})
    m_rauch.o2 >> f
    f >> e.text(eigen=BIENEN["rauch"].format(held=f.held)) >> honig
    f.none >> honig
    # mit der Hand
    h = e.held("choose")
    m.o1 >> h
    m_rauch.o1 >> h
    h.none >> e.text(eigen=BIENEN["weiter"])
    wl = e.probe("skill", G.WILDNISLEBEN, mod=0, wer="ref", ref=h)
    h >> e.text(eigen=BIENEN["greift"].format(held=h.held, seine=p(h)("seine"))) >> wl
    wl.success >> e.text(eigen=BIENEN["geschickt"].format(held=h.held, seine=p(h)("seine"), er=p(h)("er"))) >> honig
    sb = e.probe("skill", G.SELBSTBEHERRSCHUNG, mod=0, wer="ref", ref=h)
    wl.fail >> e.text(eigen=BIENEN["gestochen"].format(seinem=p(h)("seinem"))) >> sb
    e.kette(sb.success >> e.text(eigen=BIENEN["still"].format(held=h.held, er=p(h)("er"))), e.le(-1, ziel="ref", ref=h, grenze=1),
            e.ap(BIENEN_AP, ziel="ref", ref=h), honig)
    e.kette(sb.fail >> e.text(eigen=BIENEN["zappelt"].format(held=h.held, ihn=p(h)("ihn"), er=p(h)("er"))),
            e.le("-1W6-2", ziel="ref", ref=h, grenze=1))


# ====================================================================== Der Turm des Sterndeuters
TURM_ROUTE = 184
TURM_MERKER = "reise_stargazer_tower_found"
TURM_AP_RUNEN = 30
TURM_AP = 40
TURM_SKELETTE = 3
TURM = {
    "auftakt": "Seit einer Weile ist es still geworden – zu still. Kein Vogel singt, kein Insekt summt, selbst der Wind scheint "
               "den Atem anzuhalten. {held} bleibt stehen und blickt zum Himmel. „Die Sonne“, murmelt {er}. „Sie steht falsch. "
               "Wir gehen schon seit einer Stunde nach Süden, und trotzdem …“ {Er} schüttelt den Kopf und deutet auf eine "
               "Felsrinne, die Ihr glatt übersehen hättet. Dahinter öffnet sich ein schmales Seitental, auf keiner Karte "
               "verzeichnet, in dem kein einziges Blatt sich regt. Wollt Ihr",
    "tal": "Lautlos schreitet Ihr durch das Tal. Eure Schritte klingen gedämpft, als liefet Ihr auf Wolle, und selbst Eure "
           "Stimmen wirken seltsam fern. Am Ende des Tals, auf einem Felssporn, erhebt sich ein schlanker Turm aus grauem "
           "Stein. Das Dach ist eingestürzt, doch die Mauern stehen noch, und auf der Spitze ragt das verbogene Gestänge eines "
           "großen Messinginstruments in den Himmel. Über der Tür sind Zeichen in den Stein gemeißelt, fremde, eckige Runen.",
    "runen": "{held} tritt näher und fährt die Zeichen mit dem Finger nach. „Zhayad“, flüstert {er}. „Die Schrift der "
             "Beschwörer. Hier steht: ,Wer ungebeten kommt, den halten die Wächter. Wer das Wort kennt, dem sind sie Staub.‘ "
             "Und darunter … ein einzelnes Wort.“ {Er} bewegt lautlos die Lippen, als präge {er} es sich ein.",
    "runen_unklar": "Ihr betrachtet die Runen lange, doch keiner von Euch kann sie entziffern. Sie sind eckig und fremd und "
                    "scheinen im Augenwinkel zu flackern, wenn man nicht direkt hinsieht.",
    "wächter": "Als Ihr den Turm betretet, regt sich etwas in den Schatten. Aus Nischen in der Wand lösen sich drei Gestalten: "
               "Skelette in den Fetzen alter Gewänder, die leeren Augenhöhlen auf Euch gerichtet. Knochen knirschen, als sie "
               "rostige Klingen heben.",
    "wort": "Noch ehe Ihr die Waffen ziehen könnt, ruft {held} das Wort von der Tür – es kommt {ihm} wie von selbst über die "
            "Lippen, und in der Stille klingt es wie ein Glockenschlag. Die Skelette erstarren mitten in der Bewegung. Dann "
            "fallen sie in sich zusammen, und nur ein Häufchen bleicher Knochen bleibt zurück.",
    "flucht": "Ihr flieht aus dem Turm und lauft, bis das Tal hinter Euch liegt. Als Ihr Euch umdreht, ist die Felsrinne "
              "verschwunden – als hätte es das Tal nie gegeben.",
    "innen": "Im Inneren führt eine Wendeltreppe hinauf in die Turmstube. Hier muss der Sterndeuter gearbeitet haben: An den "
             "Wänden hängen vergilbte Himmelskarten, übersät mit Linien, Zahlen und Zeichen, die keiner von Euch versteht. "
             "Auf dem Boden liegen zerbrochene Linsen, ein Astrolabium aus Messing und Stapel von Pergamenten, die zu Staub "
             "zerfallen, sobald Ihr sie berührt. Auf einer Tafel steht mit Kreide ein Datum, das Jahrzehnte zurückliegt, "
             "darunter ein Zeichen, das wie ein Stern mit langem Schweif aussieht – und daneben, dreimal unterstrichen, ein "
             "einziges Wort: „Bald.“",
    "armreif": "Auf dem Arbeitstisch, zwischen Federkielen und eingetrockneten Tintenfässern, liegt ein silberner Armreif mit "
               "eingravierten Sternbildern. Er ist kühl, und als Ihr ihn ins Licht haltet, scheinen die Sterne darauf ganz "
               "schwach zu glimmen. Von seinem Besitzer findet Ihr keine Spur – kein Grab, keine Gebeine, keinen Namen. Wer "
               "er war und wonach er am Himmel suchte, wird wohl für immer sein Geheimnis bleiben.",
    "stille": "Als Ihr den Turm verlasst, ist die Stille noch immer da. Doch während Ihr durch das Tal zurückgeht, wird sie "
              "dünner, wie Nebel in der Morgensonne. Erst raschelt ein Blatt, dann zirpt irgendwo eine Grille, und als Ihr "
              "die Felsrinne erreicht, singt hinter Euch zum ersten Mal ein Vogel.",
    "weiter": "Ihr schüttelt das seltsame Gefühl ab und zieht weiter. Bald darauf singen die Vögel wieder.",
    "tagebuch": "In einem verborgenen Seitental im Süden haben wir den verlassenen Turm eines Sterndeuters gefunden. Wer er "
                "war, wissen wir nicht. Auf seinem Tisch lag ein silberner Armreif mit eingravierten Sternbildern.",
}


def sterndeuter(d):
    e = d.ereignis("Sterndeuter", "A97: Der Turm des Sterndeuters (Orientierung, Alte Sprachen)",
                   wo="Abschnitt 184 (Bergtal, Südwesten), auf halber Strecke, einmalig",
                   notiz="Nutzerentscheidung 18.12.2026: verdeckte Probe Orientierung −3, irgendein Held; nur gelungen findet "
                         "die Gruppe das Tal (sonst geschieht nichts, beim nächsten Durchgang wieder). Runen in Zhayad: Alte "
                         "Sprachen ±0 des Besten (30 AP) – dann spricht er das Wort, und die drei Skelette zerfallen; sonst "
                         "Kampf (Brett der Harpyien im Gebirge). Lohn: Armreif des Sterndeuters (404, KL +1), 40 AP für alle.")
    st = fest(e, (TURM_ROUTE,))
    mi = G.mehr_inhalt(e, C.flag(TURM_MERKER, False))
    st >> mi
    o = e.probe("skill", ORIENTIERUNG, mod=-3, wer="all")
    mi.true >> o
    m = e.mc("=dem Seitental folgen?", "=weiterziehen?")
    o.success >> e.text(eigen=TURM["auftakt"].format(held=o.held, er=p(o)("er"), Er=p(o)("Er"))) >> m
    m.o2 >> e.text(eigen=TURM["weiter"])
    al = e.probe("skill", G.ALTE_SPRACHEN, mod=0)
    e.kette(m.o1 >> e.setze(TURM_MERKER), e.stunden(1), e.text(eigen=TURM["tal"]), al)
    innen = e.notiz("innen")
    e.kette(innen, e.text(eigen=TURM["innen"]), e.text(eigen=TURM["armreif"]), e.item(ARMREIF), e.ap(TURM_AP),
            e.tagebuch(eigen=TURM["tagebuch"]), e.stunden(1), e.text(eigen=TURM["stille"]))
    e.kette(al.success >> e.text(eigen=TURM["runen"].format(held=al.held, er=p(al)("er"), Er=p(al)("Er"))),
            e.ap(TURM_AP_RUNEN, ziel="ref", ref=al), e.text(eigen=TURM["wächter"]),
            e.text(eigen=TURM["wort"].format(held=al.held, ihm=p(al)("ihm"))), innen)
    k = e.kampf171((SKELETT, TURM_SKELETTE))
    k.d["outside_fight"] = HARPYIEN_BERG
    k.d["can_flee"] = True
    e.kette(al.fail >> e.text(eigen=TURM["runen_unklar"]), e.text(eigen=TURM["wächter"]), k)
    k.won >> innen
    k.port("fled") >> e.text(eigen=TURM["flucht"])


# ====================================================================== T-26 Die Verfolger
VERFOLGER_SPUREN = [
    "{held} hält mitten im Schritt inne und hebt die Hand. Auf dem Weg hinter Euch, keine Stunde alt, zeichnen sich Abdrücke "
    "ab, die nicht von Euch stammen: schwere Stiefel, die genau in Eure Spur treten, als wolle jemand verbergen, wie viele es "
    "sind. „Wir werden verfolgt“, flüstert {er}. „Und sie sind nah.“",
    "Ein Vogelschwarm stiebt weit hinter Euch auf, kreischend und durcheinander. {held} kneift die Augen zusammen. „Da kommt "
    "jemand. Seht Ihr die Krähen? So fliegen sie nur auf, wenn Menschen durchs Unterholz brechen.“ Wenig später findet {er} an "
    "einer Wegbiegung frische Spuren und einen zertretenen Pilz, an dem der Saft noch nicht getrocknet ist.",
    "Am Morgen hat {held} ein Stück Garn über den Pfad gespannt, knöchelhoch, kaum zu sehen. Als {er} jetzt zurückschleicht, um "
    "nachzusehen, ist es gerissen – und daneben im weichen Boden: der Abdruck eines Stiefels mit eisenbeschlagener Spitze. "
    "„Sie folgen uns seit Stunden. Bald werden sie zuschlagen.“",
    "Ein Hauch von Rauch liegt in der Luft, und {held} schnuppert wie ein Jagdhund. Hinter einem Felsen findet {er} die Reste "
    "eines Lagerfeuers, notdürftig mit Erde bedeckt, die Asche noch warm. Daneben: Brotkrumen, eine zerbrochene Pfeilspitze, "
    "die Spuren von mindestens einem halben Dutzend Leuten. „Sie haben hier gerastet – heute früh. Sie sind uns auf den Fersen.“",
    "Den ganzen Tag schon ist es zu still. {held} lässt die Gruppe vorgehen, bleibt zurück und legt das Ohr auf den Boden. Als "
    "{er} wieder zu Euch aufschließt, ist {sein} Gesicht ernst. „Schritte. Viele. Sie halten Abstand, aber sie kommen näher. "
    "Es sind die, die den Stein wollen.“",
]
VERFOLGER_WAHL = "Ihr habt noch etwas Zeit, bis sie Euch einholen. Wollt Ihr"
VERFOLGER_HINTERHALT = ("Ihr sucht Euch eine Stelle, an der der Weg eng wird, verteilt Euch hinter Bäumen und Felsen und wartet "
                        "mit gezogenen Waffen. Als die Verfolger heran sind, brecht Ihr hervor.")
VERFOLGER_VORBEI = ("Die Verfolger ziehen vorbei, keine zehn Schritt entfernt. Einer bleibt stehen, schnuppert, flucht und folgt "
                    "den anderen. Erst als ihre Stimmen verhallt sind, wagt Ihr Euch wieder hervor.")
VERFOLGER_ENTDECKT = ("Ein Ast knackt, ein Stein rollt – und schon zeigt einer der Verfolger mit dem Schwert auf Euer Versteck. "
                      "Es gibt kein Zurück mehr.")
VERFOLGER_VERSTECKE = {
    "forest": [
        "Ihr schlagt Euch ins Unterholz, kriecht unter die tief hängenden Zweige einer alten Tanne und drückt Euch in das weiche "
        "Nadelbett. Harz klebt an Euren Händen, und irgendwo über Euch beginnt ein Eichelhäher zu zetern.",
        "Ein umgestürzter Baumriese liegt quer im Farn, seine Wurzeln ragen wie Finger in den Himmel. In der Höhlung darunter "
        "findet Ihr gerade genug Platz – wenn alle die Knie bis ans Kinn ziehen.",
        "Ihr watet in ein dichtes Brombeergestrüpp, Dornen reißen an Kleidern und Haut. Doch wer hier hineinsehen will, muss "
        "schon genau wissen, wonach er sucht.",
    ],
    "mountains": [
        "Ein Felsband führt um einen Vorsprung herum, kaum breiter als ein Stiefel. Dahinter öffnet sich eine flache Nische, "
        "gerade groß genug für Euch alle. Ihr presst den Rücken an den kalten Stein und wagt nicht hinabzusehen.",
        "Zwischen gewaltigen Felsbrocken, die irgendein Bergsturz vor Urzeiten hier aufgetürmt hat, verkriecht Ihr Euch in die "
        "Spalten. Der Wind pfeift durch die Ritzen und trägt jedes Geräusch weit fort.",
        "Eine Schneewächte hängt über einer Mulde neben dem Pfad. Ihr gleitet hinein, schiebt Schnee über Mäntel und Gepäck und "
        "liegt still, während die Kälte langsam durch die Kleider kriecht.",
    ],
    "mountain_valley": [
        "Am Talgrund rauscht ein Bach durch dichtes Erlengebüsch. Ihr duckt Euch ins Ufergras, wo das Wasser laut genug ist, um "
        "jedes Atmen zu übertönen.",
        "Eine verlassene Schäferhütte aus Feldsteinen steht am Hang, das Dach halb eingestürzt. Ihr drängt Euch in den Winkel "
        "hinter der Wand, zwischen alten Schafsdung und zerbrochene Hürden.",
    ],
    "steppe": [
        "Weit und breit kein Baum, kein Busch – nur das hohe, gelbe Gras, das sich im Wind wiegt. Ihr legt Euch flach auf den "
        "Boden, zieht die Mäntel über Euch und hofft, dass das Gras Euch verschluckt.",
        "Eine flache Senke, kaum mannstief, zieht sich wie eine Narbe durch die Ebene. Ihr gleitet hinein und liegt Schulter an "
        "Schulter im trockenen Lehm, während die Grashalme über Euren Köpfen rascheln.",
        "Ein einzelner Hügel mit einem Kranz verwitterter Steine – ein altes Grab vielleicht. Ihr verbergt Euch hinter den "
        "Steinen auf der abgewandten Seite und hofft, dass die Verfolger die Toten nicht stören wollen.",
    ],
    "river_meadow": [
        "Das Schilf am Ufer steht höher als ein Mann. Ihr watet hinein, bis Euch das Wasser an die Knie reicht, und verharrt "
        "reglos zwischen den Halmen, während Mücken um Eure Köpfe sirren.",
        "Unter einer alten Weide, deren Äste bis ins Wasser hängen, ist es dunkel wie in einer Höhle. Ihr drückt Euch an den "
        "knorrigen Stamm und lauscht dem Glucksen des Flusses.",
    ],
    "swamp": [
        "Zwischen zwei Tümpeln wächst ein Dickicht aus Binsen und krüppligen Birken. Ihr sinkt bis zu den Knöcheln in den "
        "Morast, doch hier sieht Euch niemand – und wer Euch folgen will, muss erst durch den Schlamm.",
        "Nebel steigt aus dem Moor auf, dicht und milchig. Ihr bleibt einfach stehen, wo Ihr seid, und wartet, bis der graue "
        "Schleier Euch verschluckt hat.",
    ],
}


def verfolger(d):
    e = d.ereignis("Verfolger", "A97: Die Verfolger (Fährtensuchen, Verstecken)",
                   wo="aus der Reise, wenn die Verfolger mit dem Salamanderstein angreifen (TravelUnderway, A97 modern)",
                   notiz="T-26 (Nutzerentscheidung 18.12.2026): Fährtensuchen +4 des Besten; misslungen greifen die Verfolger an "
                         "wie im Original. Gelungen: Hinterhalt (Kampfparameter 4: die Helden beginnen, in der ersten Runde AT +2) "
                         "oder Verstecken +3 aller Helden (alle müssen bestehen; misslungen Kampf ohne Vorteil). Auf dem Wasser "
                         "kein Verstecken. Der Kampf ist der, den die Reise ausgewürfelt hat (Kampfknoten `pursuers`).")
    st = e.start()
    fs = e.probe("skill", FAEHRTENSUCHEN, mod=4)
    st >> fs
    angriff = e.kampf("pursuers", param=1)
    fs.fail >> e.text(VERFOLGER_TEXT) >> angriff
    z = e.zufall(20, 20, 20, 20)
    fs.success >> z
    land = e.notiz("Landschaft")
    for i, text in enumerate(VERFOLGER_SPUREN, 1):
        port = z.port(f"b{i}") if i < 5 else z.port("else")
        port >> e.text(eigen=text.format(held=fs.held, er=p(fs)("er"), sein=p(fs)("sein"))) >> land
    m = e.mc("=ihnen einen Hinterhalt legen?", "=Euch verstecken und sie vorbeiziehen lassen?")
    m_wasser = e.mc("=ihnen einen Hinterhalt legen?")
    wasser = e.wenn(C.welt("landscape", *VERFOLGER_VERSTECKE.keys()))
    land >> e.text(eigen=VERFOLGER_WAHL) >> wasser
    wasser.true >> m
    wasser.false >> m_wasser
    hinterhalt = e.text(eigen=VERFOLGER_HINTERHALT)
    hinterhalt >> e.kampf("pursuers", param=4)
    m.o1 >> hinterhalt
    m_wasser.o1 >> hinterhalt
    versteck = e.probe("skill", VERSTECKEN, mod=3, wer="all", regel="all")
    versteck.success >> e.text(eigen=VERFOLGER_VORBEI)
    versteck.fail >> e.text(eigen=VERFOLGER_ENTDECKT) >> angriff
    vorher = m.o2
    for i, (landschaft, texte) in enumerate(VERFOLGER_VERSTECKE.items()):
        w = e.wenn(C.welt("landscape", landschaft))
        vorher >> w
        vorher = w.false
        zt = e.zufall(*([round(100 / len(texte), 1)] * (len(texte) - 1)))
        w.true >> zt
        for j, text in enumerate(texte, 1):
            port = zt.port(f"b{j}") if j < len(texte) else zt.port("else")
            port >> e.text(eigen=text) >> versteck
    vorher >> versteck


# ====================================================================== F-2 Gefesselt erwacht (Herberge Nordhag)
NORDHAG_MERKER = "reise_nordhag_inn_robbed"
NORDHAG_WAFFEN = "reise_nordhag_weapons_left"
NORDHAG_VORRAT = "nordhag_robbers"
NORDHAG_AP = 25
NORDHAG = {
    "auftakt": "Die Herberge von Nordhag ist ein niedriger Bau aus dunklem Holz, ein gutes Stück abseits der übrigen Häuser. "
               "Der Wirt, ein breitschultriger Mann mit gewinnendem Lächeln, begrüßt Euch wie alte Freunde. „Reisende, bei "
               "diesem Wetter! Setzt Euch, setzt Euch – der erste Krug geht aufs Haus.“ Er verschwindet im Keller und kehrt mit "
               "einem Krug dunklen Weins zurück, den er Euch eigenhändig einschenkt. Außer Euch sitzen nur drei Männer in der "
               "Gaststube, die Euch über ihre Becher hinweg mustern.",
    "bemerkt": "{held} hebt den Becher an die Lippen und hält inne. Der Wein riecht seltsam – süßlich, mit einem bitteren "
               "Unterton, der nicht in einen Wein gehört. Und hat der Wirt nicht eben, als er dachte, niemand sähe hin, etwas "
               "aus einem Fläschchen in den Krug geträufelt?",
    "schlafmohn": "{held} schnuppert noch einmal und verzieht das Gesicht. „Schlafmohn“, raunt {er} Euch zu. „Genug, um einen "
                  "Ochsen umzuwerfen. Trinkt das bloß nicht.“",
    "wahl": "Was wollt Ihr tun?",
    "zur_rede": "Ihr knallt die Becher auf den Tisch. „Was ist in diesem Wein, Wirt?“ Das gewinnende Lächeln verschwindet "
                "schlagartig. Der Wirt greift unter den Tresen, und die drei Männer in der Ecke springen auf, Messer und "
                "Knüppel in den Händen. Aus der Küche stürmt ein vierter heran.",
    "gehen": "Ihr schiebt die Becher beiseite, legt ein paar Münzen auf den Tisch und verlasst die Herberge. Die Blicke des "
             "Wirts folgen Euch bis zur Tür.",
    "trinken": "Der Wein ist schwer und süß, und eine angenehme Wärme breitet sich in Euren Gliedern aus. Die Stimmen in der "
               "Gaststube werden leiser, die Kerzen verschwimmen zu goldenen Flecken … Ihr merkt nicht einmal mehr, wie Euch "
               "die Köpfe auf den Tisch sinken.",
    "erwacht": "Ihr erwacht mit dröhnendem Schädel in völliger Dunkelheit. Es riecht nach Erde, Rüben und altem Wein – ein "
               "Keller. Hände und Füße sind Euch mit groben Stricken gefesselt, und Eure Waffen sind fort. Von oben dringen "
               "Stimmen und Gelächter herab: „… gute Klingen, die bringen in Lowangen ein hübsches Sümmchen …“ – „Und die "
               "Leute?“ – „Die schaffen wir heute Nacht in den Wald. Wer fragt schon nach ein paar Reisenden?“",
    "frei": "{held} windet und dreht die Handgelenke, bis die Haut brennt – und endlich gibt der Knoten nach. Rasch löst {er} "
            "auch die Stricke der anderen.",
    "nochmal": "Die Knoten sitzen fest. Ihr zerrt und windet Euch, doch die Stricke schneiden nur tiefer ins Fleisch. Oben "
               "klirren Becher. Ihr müsst es noch einmal versuchen.",
    "kante": "Schließlich ertastet {held} hinter sich eine zerbrochene Weinflasche. Mit unendlicher Geduld reibt {er} die "
             "Stricke an der scharfen Kante, bis sie reißen, und befreit dann die anderen.",
    "plan": "Ihr seid frei. Im schwachen Licht, das durch die Ritzen der Falltür fällt, seht Ihr ein schmales Kellerfenster, "
            "gerade groß genug, um hindurchzukriechen. Wollt Ihr",
    "schleichen": "Stufe um Stufe schleicht Ihr die Kellertreppe hinauf und hebt die Falltür einen Spalt. Die Räuber sitzen um "
                  "den Tisch und teilen Eure Habe auf; Eure Waffen liegen auf einem Haufen neben dem Kamin.",
    "leise": "Niemand bemerkt Euch. Lautlos huscht Ihr durch die Stube, greift nach Euren Waffen – und als der Wirt endlich "
             "aufblickt, steht Ihr schon mit gezogenen Klingen hinter seinen Kumpanen.",
    "laut": "Eine Stufe knarrt. „Was war das?“ Die Räuber fahren herum. Ihr stürzt zu Euren Waffen, und im nächsten Augenblick "
            "ist die Stube voller Klingen.",
    "fenster": "Einer nach dem anderen zwängt Ihr Euch durch das enge Kellerfenster ins Freie und schleicht in die Nacht davon. "
               "Eure Waffen bleiben bei den Räubern – aber Ihr wisst jetzt, wo sie zu finden sind.",
    "sieg": "Der letzte Räuber geht zu Boden. In einer Truhe hinter dem Tresen findet Ihr, was der Wirt und seine Bande "
            "anderen Reisenden abgenommen haben – und was Ihr Euch zurückholt, gehört wieder Euch.",
    "zurueck": "Der Wirt erbleicht, als Ihr die Gaststube betretet. „Ihr …!“ Er greift nach dem Knüppel unter dem Tresen, und "
               "aus der Küche stürmen seine Kumpane herbei. Diesmal trinkt Ihr keinen Wein.",
    "waffen": "Ihr findet Eure Waffen in einer Kammer hinter der Küche, sorgfältig in Decken gewickelt.",
    "tagebuch": "In der Herberge von Nordhag hat uns der Wirt Schlafmohn in den Wein gemischt. Er und seine Kumpane sind Räuber.",
}


def waffen_zurueck(e):
    """Die abgenommenen Waffen aus dem Vorrat (im Spiel gefüllt)"""
    k = e.beute(NORDHAG_VORRAT, [])
    k.d["dynamic"] = True
    return k


def nordhag(d):
    e = d.ereignis("Nordhag", "A97: Gefesselt erwacht – die Räuber der Herberge in Nordhag (Sinnesschärfe, Fesseln, Schleichen)",
                   wo="Nordhag (Kreuzung 25), beim Betreten der Herberge: einmal; danach, solange die Waffen dort liegen",
                   notiz="F-2 (Nutzerentscheidung 18.12.2026): verdeckt Sinnesschärfe +5 des Besten bemerkt das Gift, Gift heilen "
                         "erkennt Schlafmohn. Wer trinkt, erwacht gefesselt (Waffen in den Vorrat `nordhag_robbers`): Fesseln +2 "
                         "aller Helden, ein zweites Mal, dann eine Scherbe. Hinaufschleichen (Schleichen ±0 des Schlechtesten: "
                         "gelungen Kampf mit Hinterhalt) oder durchs Kellerfenster fliehen – dann bleiben die Waffen bis zur "
                         "Rückkehr (Kampf). Lohn: Waffen, die Beute der Räuber, 25 AP.")
    st = e.start()
    zurueck = e.wenn(C.flag(NORDHAG_WAFFEN))
    st >> zurueck
    sieg = e.notiz("Sieg")
    e.kette(sieg, e.text(eigen=NORDHAG["sieg"]), e.geld("+3W20*100"), e.ap(NORDHAG_AP))
    # Rückkehr: die Waffen holen
    k0 = e.kampf(RAEUBER, param=2)
    zurueck.true >> e.text(eigen=NORDHAG["zurueck"]) >> k0
    e.kette(k0.won, e.setze(NORDHAG_WAFFEN, False), e.text(eigen=NORDHAG["waffen"]), waffen_zurueck(e), sieg)
    # erster Besuch
    sinne = e.probe("skill", G.SINNESSCHAERFE, mod=5)
    e.kette(zurueck.false >> e.setze(NORDHAG_MERKER), e.text(eigen=NORDHAG["auftakt"]), sinne)
    trinken = e.text(eigen=NORDHAG["trinken"])
    sinne.fail >> trinken
    gift = e.probe("skill", G.GIFT_HEILEN, mod=0)
    sinne.success >> e.text(eigen=NORDHAG["bemerkt"].format(held=sinne.held)) >> gift
    m = e.mc("=den Wirt zur Rede stellen?", "=trotzdem trinken?", "=die Herberge verlassen?")
    gift.success >> e.text(eigen=NORDHAG["schlafmohn"].format(held=gift.held, er=p(gift)("er"))) >> m
    gift.fail >> e.text(eigen=NORDHAG["wahl"]) >> m
    k1 = e.kampf(RAEUBER, param=2)
    e.kette(m.o1 >> e.text(eigen=NORDHAG["zur_rede"]), e.tagebuch(eigen=NORDHAG["tagebuch"]), k1)
    k1.won >> sieg
    m.o2 >> trinken
    m.o3 >> e.text(eigen=NORDHAG["gehen"])
    # betäubt und gefesselt
    f1 = e.probe("skill", G.FESSELN, mod=2, wer="all")
    e.kette(trinken, e.abnehmen({"kinds": ["weapon"]}, "stock", NORDHAG_VORRAT, alle_helden=True), e.stunden(6),
            e.text(eigen=NORDHAG["erwacht"]), e.tagebuch(eigen=NORDHAG["tagebuch"]), f1)
    plan = e.text(eigen=NORDHAG["plan"])
    f2 = e.probe("skill", G.FESSELN, mod=2, wer="all")
    f1.success >> e.text(eigen=NORDHAG["frei"].format(held=f1.held, er=p(f1)("er"))) >> plan
    f1.fail >> e.text(eigen=NORDHAG["nochmal"]) >> f2
    f2.success >> e.text(eigen=NORDHAG["frei"].format(held=f2.held, er=p(f2)("er"))) >> plan
    kante = e.held("best", nach=("skill", G.FESSELN))
    f2.fail >> kante
    kante >> e.text(eigen=NORDHAG["kante"].format(held=kante.held, er=p(kante)("er"))) >> plan
    kante.none >> plan
    m2 = e.mc("=die Treppe hinaufschleichen und die Räuber überraschen?", "=durch das Kellerfenster fliehen?")
    plan >> m2
    sch = e.probe("skill", SCHLEICHEN, mod=0, wer="worst")
    m2.o1 >> e.text(eigen=NORDHAG["schleichen"]) >> sch
    k2 = e.kampf(RAEUBER, param=4)
    e.kette(sch.success >> e.text(eigen=NORDHAG["leise"]), waffen_zurueck(e), k2)
    k3 = e.kampf(RAEUBER)
    e.kette(sch.fail >> e.text(eigen=NORDHAG["laut"]), waffen_zurueck(e), k3)
    k2.won >> sieg
    k3.won >> sieg
    m2.o2 >> e.text(eigen=NORDHAG["fenster"]) >> e.setze(NORDHAG_WAFFEN)


# ====================================================================== T-35 Boten des Häuptlings
SPRACHEN = 40
LUEGEN = 23
ORKBOTEN_AP = 10
# je Begegnung: Einleitung, verstanden, nicht verstanden, Lüge geglaubt, Lüge durchschaut
ORKBOTEN = (
    ("Hinter der nächsten Wegbiegung prallt Ihr fast mit einer Orkpatrouille zusammen. Klingen fahren aus den Scheiden, gelbe "
     "Hauer blitzen – doch der Anführer, ein narbiger Hüne mit einem Halsband aus Zähnen, hebt die Faust, und niemand rührt sich. "
     "Er mustert Euch von den Stiefeln bis zum Scheitel. Dann bellt er eine Frage, kurz und rau wie ein Hustenanfall, und wartet.",
     "„Er hält uns für Boten“, raunt {held} aus dem Mundwinkel. „Er will wissen, warum der Häuptling neuerdings Glatthäute "
     "schickt – und warum wir so spät kommen.“ Die Orks werden unruhig. Wollt Ihr",
     "Ihr seht einander an. Niemand von Euch versteht auch nur ein Wort. {held} versucht es mit einem Lächeln und einem "
     "Schulterzucken. Der Hüne lächelt zurück, und seine Faust geht nach unten. Das war offenbar die falsche Antwort.",
     "{held} richtet sich auf, spuckt aus und knurrt den Hünen an, wie es nur jemand wagt, der einen Häuptling im Rücken hat. Was "
     "{er} gesagt hat, verrät {er} Euch erst später: dass der Häuptling jeden, der seine Boten aufhält, die Latrinen des Lagers "
     "ausheben lässt – mit den Händen. Der Anführer tritt einen Schritt zurück, dann noch einen. Schweigend macht die Patrouille "
     "Euch den Weg frei.",
     "{held} beginnt mit fester Stimme, doch dann fragt der Hüne nach dem Namen des Häuptlings. Einen Augenblick zu lang bleibt es "
     "still. Einer der Krieger kichert, ein anderer zieht die Axt vom Rücken. „Boten“, sagt der Anführer in gebrochenem Garethi "
     "und grinst. „Tote Boten.“"),
    ("Der Geruch von verbranntem Fell warnt Euch zu spät: Am Wegrand hockt eine Orkpatrouille um ein rauchiges Feuer, über dem ein "
     "Dachs schmort. Die Krieger springen auf und greifen nach ihren Waffen, nur einer bleibt sitzen – ein alter Ork mit grauem "
     "Fell und einem einzigen Auge. Er nagt in aller Ruhe seinen Knochen ab, zeigt damit auf Euch und sagt etwas, worauf die "
     "anderen verstummen.",
     "„Er fragt, ob wir die Boten aus dem großen Lager sind“, flüstert {held}. „Seit drei Tagen warten sie hier auf Befehle, und "
     "langsam geht ihnen das Essen aus.“ Das eine Auge des Alten lässt Euch nicht los. Wollt Ihr",
     "{held} nickt aufs Geratewohl. Der Alte legt den Kopf schief und sagt noch etwas, und {held} nickt noch einmal. Da fangen die "
     "Orks an zu grinsen und heben ihre Waffen auf. Was auch immer die Frage war: Nicken war die falsche Antwort.",
     "{held} verschränkt die Arme und erklärt dem Alten in holprigem, aber lautem Orkisch, der Häuptling sei mit ihnen zufrieden. "
     "Sie sollen hier weiter warten und die Augen offen halten. Ein Murren geht durch die Runde. Der Einäugige seufzt, wie alte "
     "Krieger überall seufzen, wenn von oben ein Befehl kommt, und winkt Euch müde vorbei. Einer bietet Euch sogar ein Stück "
     "Dachs an.",
     "{held} redet und redet, und der Alte nickt dazu. Dann wirft er seinen Knochen ins Feuer und steht auf. Ihr braucht keine "
     "Übersetzung für das, was er ruft. Dieses Wort kennt jeder, der im Svellttal schon einmal um sein Leben gelaufen ist."),
    ("Schon von weitem hört Ihr Gebrüll. Mitten auf dem Weg stehen sich zwei Orks Stirn an Stirn gegenüber und schreien einander "
     "an, ringsum johlt der Rest der Patrouille und schließt Wetten ab. Dann entdeckt Euch einer. Schlagartig wird es still. Die "
     "beiden Streithähne fahren herum und reden gleichzeitig auf Euch ein.",
     "„Jeder von ihnen behauptet, er sei der neue Anführer“, übersetzt {held} leise. „Und jetzt glauben sie, wir bringen die "
     "Entscheidung des Häuptlings.“ Alle Augen hängen an Euren Lippen. Wollt Ihr",
     "Das kehlige Durcheinander könnte alles bedeuten. {held} hebt beschwichtigend die Hände und sagt das einzige orkische Wort, "
     "das {er} kennt. Es ist, wie sich zeigt, kein freundliches. Wenigstens sind sich die beiden Streithähne jetzt einig.",
     "{held} blickt lange von einem zum anderen, lässt sich Zeit und zeigt schließlich auf den kleineren. „Der da!“ Der Rest geht "
     "in Gebrüll unter: Der eine reißt die Arme hoch, der andere geht ihm an die Kehle, und im Nu wälzt sich die halbe Patrouille "
     "im Staub. Niemand bemerkt, wie Ihr Euch an den Raufenden vorbeidrückt und hinter der nächsten Biegung verschwindet.",
     "{held} zeigt auf den größeren der beiden und verkündet den Willen des Häuptlings. Stille. Dann fangen beide an zu lachen, "
     "erst leise, dann dröhnend. Der Häuptling, so viel versteht Ihr noch, ist seit gestern tot. Und Fremde, die Lügen erzählen, "
     "schlichten jeden Streit."),
)
ORKBOTEN_ANGRIFF = "Die Orks warten noch auf eine Antwort. Ihr gebt sie ihnen mit blankem Stahl."


def orkboten(d):
    e = d.ereignis("Orkboten", "A97: Boten des Häuptlings (Sprachen, Lügen)",
                   wo=f"mit {G.ORKBOTEN_CHANCE} % statt des sofortigen Kampfs bei jeder Orkpatrouille der Reise (G-Orkpatrouille, A97 modern)",
                   notiz="T-35 (Nutzerentscheidung 22.12.2026): Die Orks fragen erst. Sprachen +5 des Besten versteht sie; dann als "
                         "Boten des Häuptlings ausgeben (Lügen ±0 desselben Helden: kein Kampf, beim ersten Mal 10 AP) oder "
                         "angreifen (die Helden beginnen). Nicht verstanden oder durchschaut: Kampf wie sonst. Drei Begegnungen. "
                         f"Der Ausgang steht in {G.ORKS_AUSGANG}, der Kampf läuft im aufrufenden Ereignis.")
    st = e.start()
    null = e.zaehler(G.ORKS_AUSGANG, 0, op="set")
    z = e.zufall(34, 33)
    st >> null >> z
    vorbei = e.zaehler(G.ORKS_AUSGANG, 1, op="set")
    zuerst = e.zaehler(G.ORKS_AUSGANG, 2, op="set")
    for port, (einleitung, verstanden, nichts, geglaubt, durchschaut) in zip((z.b1, z.b2, z.port("else")), ORKBOTEN):
        h = e.held("best", nach=("skill", SPRACHEN))
        namen = {"held": h.held, "er": p(h)("er")}
        spricht = e.probe("skill", SPRACHEN, mod=5, wer="ref", ref=h)
        port >> e.text(eigen=einleitung) >> h >> spricht
        spricht.fail >> e.text(eigen=nichts.format(**namen))
        m = e.mc("=Euch als Boten des Häuptlings ausgeben, oder", "=die Überraschung nutzen und angreifen?")
        spricht.success >> e.text(eigen=verstanden.format(**namen)) >> m
        luege = e.probe("skill", LUEGEN, wer="ref", ref=h)
        m.o1 >> luege
        luege.fail >> e.text(eigen=durchschaut.format(**namen))
        ap_ein, ap_aus = G.einmal_ap(e, "reise_orc_messengers_believed", ORKBOTEN_AP, ref=h)
        luege.success >> e.text(eigen=geglaubt.format(**namen)) >> ap_ein
        ap_aus >> vorbei
        m.o2 >> e.text(eigen=ORKBOTEN_ANGRIFF) >> zuerst


# ====================================================================== AS-4 Der kaiserliche Grenzstein
ALTE_SPRACHEN = 33
LESEN = 38
SCHAUFEL = 73
GRENZSTEIN_ROUTEN = (11, 189, 241)
GRENZSTEIN_MERKER = "reise_boundary_stone_seen"
GRENZSTEIN = {
    "auftakt": "Halb im Gras versunken liegt ein umgestürzter Stein am Wegrand, so lang wie ein ausgewachsener Mann. Auf der einen Seite "
               "blickt ein abgewetzter Greif in den Himmel, dem irgendein Hirtenjunge vor langer Zeit einen Schnurrbart geritzt "
               "hat. Bis hierher reichte einmal das Kaiserreich, oder wenigstens seine Zolleinnehmer. Unter dem Greifen stehen "
               "Zeilen in verschnörkeltem Bosparano, und ganz unten, viel kleiner und hastig hineingekratzt, noch eine: Sie sieht "
               "aus, als hätte ihr Verfasser wenig Zeit gehabt.",
    "deutung": "{held} kniet sich neben den Stein, zupft Flechten aus den Buchstaben und liest mit bewegten Lippen. „Oben steht nur, was der "
               "Kaiser für zwei Ochsen verlangt“, erklärt {er}. „Aber die letzte Zeile hat der Zöllner selbst geschrieben. Die Orks "
               "kamen, und er hat die Kasse vergraben. ‚Siebzehn Schritt vom Greifen, wohin er blickt, wenn er steht.‘“ {Er} "
               "schaut den Stein an, der liegt, denkt nach, geht siebzehn Schritte ins Gras und bleibt stehen. „Hier. Ziemlich "
               "sicher hier.“ Wollt Ihr",
    "gefunden": "Die Erde ist hart und voller Wurzeln. Gerade als die ersten Zweifel laut werden, klingt es unter Euren Händen hohl. Ihr "
                "zieht einen eisenbeschlagenen Kasten ans Licht, dessen Boden beim Anheben nachgibt, und alte Dukaten mit dem Kopf "
                "eines längst vergessenen Kaisers regnen Euch auf die Stiefel. Zuunterst liegt ein Zettel. „Fehlbetrag: 3 Heller“, "
                "steht darauf. „Habe ich mir nur geliehen.“",
    "nichts": "Ihr grabt. Ihr grabt tiefer. Dann grabt Ihr ein Stück weiter links. Außer Steinen, Wurzeln und einem sehr alten Schuh kommt "
              "nichts zum Vorschein.",
    "biss": "Gerade als {held} den Schuh beiseitelegt, zischt es darin. Der Schuh war vermietet: Eine kleine, dunkle Schlange schießt "
            "heraus, beißt {ihn} in die Hand und verschwindet beleidigt im Gras. Die Stelle wird heiß und schwillt an. Kein gutes "
            "Zeichen.",
    "weiter": "Siebzehn Schritte ins Ungewisse sind Euch zu viel. Ihr lasst den Greifen mit seinem Schnurrbart liegen.",
}


def grenzstein(d):
    e = d.ereignis("Grenzstein", "A97: Der kaiserliche Grenzstein (Alte Sprachen)",
                   wo="Abschnitte 11, 189 und 241, auf halber Strecke, einmalig",
                   notiz="AS-4 (Nutzerentscheidung 22.12.2026): Alte Sprachen +3 des Besten, geheim (Feld `secret`: kein Würfelfenster, kein "
                         "Eintrag im Würfelprotokoll) – der Text ist gelungen wie misslungen derselbe. Graben 30 Minuten, mit Schaufel "
                         "10. Richtig: 3W6 Dukaten. Falsch: nichts, und einer wird von einer Schlange gebissen (1W3 SP und vergiftet).")
    st = fest(e, GRENZSTEIN_ROUTEN)
    mi = G.mehr_inhalt(e, C.flag(GRENZSTEIN_MERKER, False))
    st >> mi
    h = e.held("best", nach=("skill", ALTE_SPRACHEN))
    e.kette(mi.true >> e.setze(GRENZSTEIN_MERKER), e.text(eigen=GRENZSTEIN["auftakt"]), h)
    pr = e.probe("skill", ALTE_SPRACHEN, mod=3, wer="ref", ref=h)
    pr.d["secret"] = True
    h >> pr
    texte = dict(held=h.held, er=p(h)("er"), Er=p(h)("Er"))
    for port, richtig in ((pr.success, True), (pr.fail, False)):
        m = e.mc("=an dieser Stelle graben?", "=weiterziehen?")
        port >> e.text(eigen=GRENZSTEIN["deutung"].format(**texte)) >> m
        m.o2 >> e.text(eigen=GRENZSTEIN["weiter"])
        schaufel = e.wenn(C.item(SCHAUFEL))
        fertig = e.text(eigen=GRENZSTEIN["gefunden" if richtig else "nichts"])
        m.o1 >> schaufel
        schaufel.true >> e.minuten(10) >> fertig
        schaufel.false >> e.minuten(30) >> fertig
        if richtig:
            fertig >> e.geld("+3W6*100")
        else:
            opfer = e.held("random")
            fertig >> opfer
            e.kette(opfer, e.text(eigen=GRENZSTEIN["biss"].format(held=opfer.held, ihn=p(opfer)("ihn"))),
                    e.le("-1W3", ziel="ref", ref=opfer), e.zustand("lotus_poison", ziel="ref", ref=opfer))


# ====================================================================== LE-3 Die Brücke mit der Warntafel
STEG_ROUTEN = (115, 206, 252)
STEG_MERKER = "reise_plank_bridge_crossed"
STEG = {
    "auftakt": "Der Pfad führt an eine Klamm, kaum zehn Schritt breit, aber so tief, dass Ihr den Bach unten nur als weißen Streifen seht. Dafür "
               "hört Ihr ihn: Das Wasser brüllt zwischen den Felsen, dass man sein eigenes Wort nicht versteht. Hinüber führt ein "
               "schmaler Steg aus grauen Bohlen, der nur einen von Euch auf einmal trägt. Das andere Ende verschwindet in "
               "aufstiebender Gischt. Am Pfosten hängt, vom Wetter gebleicht, eine Tafel mit krakeligen Buchstaben. Einer nach "
               "dem anderen macht Ihr Euch auf den Weg.",
    "gelesen": "{held} wischt die Tropfen von der Tafel und liest: „Dritte Bohle morsch!“ {Er} macht einen großen Schritt über die dritte "
               "Bohle, dreht sich um und ruft den anderen eine Warnung zu. Das Wasser ist lauter.",
    "raetselt": "{held} betrachtet die Tafel, nickt ihr freundlich zu und geht los. Eins, zwei …",
    "gefangen": "Unter {seinem} Fuß knackt es, und die dritte Bohle sackt weg. {held} wirft sich nach vorn, landet bäuchlings auf der "
                "vierten und kriecht auf allen vieren weiter. Drüben angekommen, tut {er}, als wäre das so gedacht gewesen.",
    "bricht": "Unter {seinem} Fuß knackt es, und dann ist da kein Holz mehr. Bis zur Hüfte steckt {held} im Steg und strampelt über dem "
              "Abgrund, während sich hinter {ihm} der Rucksack öffnet. Etwas fällt heraus, blinkt noch einmal auf und "
              "verschwindet in der Gischt. Mit blauen Flecken und einem Gepäckstück weniger zieht {er} sich hinüber.",
    "ende": "Am anderen Ufer zählt Ihr durch. Niemand fehlt. An diesem Ende des Stegs hängt übrigens auch eine Tafel. „Erste Bohle auch!“, "
            "steht darauf.",
}


def steg(d):
    e = d.ereignis("Steg", "A97: Die Brücke mit der Warntafel (Lesen)",
                   wo="Abschnitte 115, 206 und 252 (Gebirge und Bergtal), auf halber Strecke, einmalig",
                   notiz="LE-3 (Nutzerentscheidung 22.12.2026): jeder Held einzeln Lesen −2; misslungen Körperbeherrschung ±0, sonst 1W6 SP und "
                         "ein zufälliger Rucksackgegenstand weg (nichts Persönliches, nichts Questrelevantes).")
    st = fest(e, STEG_ROUTEN)
    mi = G.mehr_inhalt(e, C.flag(STEG_MERKER, False))
    st >> mi
    r = e.jeder()
    e.kette(mi.true >> e.setze(STEG_MERKER), e.text(eigen=STEG["auftakt"]), r)
    namen = {f: p(r)(f) for f in ("er", "Er", "ihm", "seinem")} | {"held": r.held}
    lesen = e.probe("skill", LESEN, mod=-2, wer="ref", ref=r)
    r.each >> lesen
    lesen.success >> e.text(eigen=STEG["gelesen"].format(**namen))
    kb = e.probe("skill", G.KOERPERBEHERRSCHUNG, wer="ref", ref=r)
    lesen.fail >> e.text(eigen=STEG["raetselt"].format(**namen)) >> kb
    kb.success >> e.text(eigen=STEG["gefangen"].format(**namen))
    e.kette(kb.fail >> e.text(eigen=STEG["bricht"].format(**namen)), e.le("-1W6", ziel="ref", ref=r, grenze=1), rucksack_verlust(e, r))
    r.after >> e.text(eigen=STEG["ende"])


def rucksack_verlust(e, h):
    """Ein zufälliger Rucksackgegenstand des Helden ist weg (nichts Persönliches, nichts Questrelevantes)."""
    return e.wirkung("item_destroy", ziel="ref", ref=h, slot="random_backpack", keep_personal=True, keep_quest=True)


# ====================================================================== GK-4 Der Tote am Weg
GOETTER_KULTE = 36
BORON = 5
TOTER_ROUTEN = (40, 47, 102, 120)
TOTER_MERKER = "reise_dead_traveller_seen"
TOTER_AP = 10
TOTER = {
    "auftakt": "Zuerst seht Ihr nur die Krähen. Dann seht Ihr, worauf sie sitzen: Im Graben neben der Straße liegt ein Mann, das Gesicht im Gras, "
               "den Mantel über den Kopf geschlagen. Er ist seit ein, zwei Tagen tot. Seine Taschen sind nach außen gekehrt, die "
               "Stiefel fehlen, und in der einen Hand hält er noch immer einen kleinen Strauß Feldblumen, für wen auch immer. Von "
               "den Reisenden, die hier vorübergekommen sind, hat sich niemand die Mühe gemacht. Wollt Ihr",
    "graben": "Ihr hebt am Rand des Feldes eine Grube aus. Die Krähen ziehen sich auf einen Baum zurück und sehen zu. Als der Fremde unter der "
              "Erde liegt, wird es still, und alle Blicke wandern zu {held}. Irgendjemand muss jetzt etwas sagen.",
    "worte": "{held} nimmt die Kopfbedeckung ab, zeichnet das gebrochene Rad auf den Hügel und spricht leise, ohne zu stocken: „Boron, Herr des "
             "Schweigens, hier kommt einer, dessen Namen wir nicht kennen. Du kennst ihn. Nimm ihm die Last von den Schultern, "
             "und lass Golgari sanft fliegen, denn er hat Blumen dabei.“\nEine Weile sagt niemand etwas. Dann erheben sich die Krähen, "
             "alle zugleich und ohne einen Laut, und nur ein einzelner Rabe bleibt sitzen. Er sieht Euch lange an, ehe auch er "
             "davonfliegt.",
    "stocken": "{held} räuspert sich. „Boron, Herr des … also, Herr der Toten. Wir haben hier einen.“ {Er} überlegt. „Er liegt jetzt.“ Es "
               "folgt eine lange Pause, dann etwas über Praios, das eher zu einer Hochzeit passt. Auf dem Baum schüttelt eine Krähe "
               "den Kopf, da seid Ihr Euch sicher. Ihr geht schnell weiter, doch das Gefühl, dass Euch jemand mit einem Strauß "
               "Blumen folgt, werdet Ihr den ganzen Tag nicht los. Die nächste Nacht wird unruhig werden.",
    "weiter": "Ihr habt es eilig. Die Krähen auch: Kaum seid Ihr vorüber, lassen sie sich wieder nieder.",
    # NE-1 (Nutzerentscheidung 22.12.2026): der Bote Jost
    "noch_da": "Der Tote liegt noch immer im Graben, die Blumen in der Hand. Wollt Ihr",
    "wieder_da": "Die Krähen sitzen noch immer am Straßenrand, und der Mann liegt noch immer im Graben. Beim ersten Mal seid Ihr weitergegangen. Der Strauß in "
                 "seiner Hand ist inzwischen verwelkt.",
    "erkannt": "Ein Strauß Feldblumen. Ihr kniet nieder und tastet nach dem Futter seines Mantels, so wie Alma es Euch beschrieben hat. Es knistert. In "
               "sauberen Stichen eingenäht steckt ein Brief, und darauf steht: {gelb}„Für Alma. Tiefhusen.“{/rot}\nIhr habt Jost gefunden.",
    "gerufen": "{held} spricht die Formel. Die Krähen verstummen. Der Tote setzt sich nicht auf, aber eine Stimme ist da, etwas heiser, als hätte sie lange "
               "nicht geredet oder sich gerade erst geräuspert.\n„Jost“, sagt sie. „Bote. Lowangen, Yrramis, Nordhag, bei jedem Wetter. Drei Überfälle, "
               "zwei Winter, einmal ein Bär.“ Es folgt eine Pause. „Es war eine Wurst“, sagt sie dann. „Ich bin gegangen und habe dabei gegessen. Schreibt "
               "das nicht auf den Stein.“",
    "brief": "„Meine Schwester Alma in Tiefhusen sagt immer: Kau, Jost, kau!“, fährt die Stimme fort. „Sie wohnt gleich nordöstlich vom Phex-Tempel. Im "
             "Mantelfutter ist ein Brief für sie. Den haben die Kerle nicht gefunden, die mir die Stiefel genommen haben. Gute Stiefel. Sie drücken "
             "links. Ich hoffe, sie drücken links.“ Die Stimme wird leiser. „Und sagt ihr … sagt ihr irgendetwas Schönes.“ Dann krächzt wieder eine Krähe.",
    "tagebuch": "Der Tote am Weg hieß Jost und war Bote. In seinem Mantelfutter steckte ein Brief an seine Schwester Alma, die in Tiefhusen nordöstlich vom Phex-Tempel "
                "wohnt.",
    "worte_jost": "{held} nimmt die Kopfbedeckung ab, zeichnet das gebrochene Rad auf den Hügel und spricht leise, ohne zu stocken: „Boron, Herr des Schweigens, "
                  "hier kommt Jost. Er war Bote und hat nie einen Brief verloren. Nimm ihm die Last von den Schultern, und lass Golgari sanft fliegen, denn er "
                  "hat Blumen dabei.“\nEine Weile sagt niemand etwas. Dann erheben sich die Krähen, alle zugleich und ohne einen Laut, und nur ein einzelner "
                  "Rabe bleibt sitzen. Er sieht Euch lange an, ehe auch er davonfliegt.",
}
# Wo er liegt: der Abschnitt der ersten Begegnung (Kreuzungen der vier Abschnitte), nur dort trifft man ihn wieder
TOTER_ORT = "reise_dead_traveller_place"
TOTER_KREUZUNGEN = {40: (56, 57), 47: (26, 62), 102: (42, 100), 120: (61, 112)}
TOTER_BESTATTET = "reise_dead_traveller_buried"
TOTER_ERKANNT = "reise_dead_traveller_known"
TOTER_BEFRAGT = "reise_dead_traveller_questioned"
TOTER_BRIEF = 411
ALMA_AUFTRAG = "tiefhusen_alma_brother_asked"


def toter(d):
    e = d.ereignis("Toter", "A97: Der Tote am Weg (Götter/Kulte)", wo="Abschnitte 40, 47, 102 und 120, auf halber Strecke, einmalig",
                   notiz="GK-4 (Nutzerentscheidung 22.12.2026): Bestatten kostet eine Stunde; Götter/Kulte +1 des Besten: Boron +100, 10 AP je "
                         "Held. Misslungen: In der nächsten Nacht erholt sich die Gruppe nur halb (Zustand `restless`). "
                         "NE-1 (Nutzerentscheidung 22.12.2026): Nekropathia (11 AE) nennt den Namen, die Todesursache und den Brief (Item 411) für seine "
                         "Schwester Alma in Tiefhusen. Wer schon bei ihr war, erkennt ihn ohne Zauber. Wer weitergezogen ist und erst danach von Alma "
                         "hört, findet ihn auf demselben Abschnitt wieder.")
    st = fest(e, TOTER_ROUTEN)
    mi = G.mehr_inhalt(e, C.flag(TOTER_BESTATTET, False))
    st >> mi
    hier = mi.true
    for wert, (a, b) in enumerate(TOTER_KREUZUNGEN.values(), 1):
        w = e.wenn(C.von(a), C.von(b), oder=True)
        hier >> w
        setzen = e.zaehler("tmp_dead_place", wert, op="set")
        w.true >> setzen
        if wert == 1:
            neu = e.wenn(C.flag(TOTER_MERKER, False))
        setzen >> neu
        hier = w.false
    m = e.mc("=den Toten bestatten?", "=weiterziehen?",
             ("=ihn mit Nekropathia nach seinem Namen fragen?", [*G.zauber_option("", G.NEKROPATHIA)[1], C.flag(TOTER_BEFRAGT, False)]))
    auftakt = e.text(eigen=TOTER["auftakt"])
    e.kette(neu.true >> e.setze(TOTER_MERKER), e.zaehler(TOTER_ORT, "tmp_dead_place", op="set"), auftakt)
    # Zurück an derselben Stelle: nur, wer von Alma nach ihm gefragt wurde und ihn noch nicht erkannt hat
    wieder = e.wenn(C.flag(ALMA_AUFTRAG), C.zaehler(TOTER_ORT, "==", "tmp_dead_place"))
    neu.false >> wieder
    bekannt = e.wenn(C.flag(ALMA_AUFTRAG), C.flag(TOTER_ERKANNT, False))
    wieder.true >> e.text(eigen=TOTER["wieder_da"]) >> bekannt
    auftakt >> bekannt
    noch_da = e.text(eigen=TOTER["noch_da"])
    bekannt.false >> m
    e.kette(bekannt.true >> e.text(eigen=TOTER["erkannt"]), e.item(TOTER_BRIEF), e.setze(TOTER_ERKANNT), noch_da, m)
    n_ein, _, n_gut, n_zornig = G.tote_befragen(e, noch_da, [TOTER["gerufen"], TOTER["brief"]], TOTER_BEFRAGT)
    m.o3 >> n_ein
    hat_brief = e.wenn(C.flag(TOTER_ERKANNT))
    n_gut >> hat_brief
    hat_brief.true >> noch_da
    e.kette(hat_brief.false >> e.item(TOTER_BRIEF), e.setze(TOTER_ERKANNT), e.tagebuch(eigen=TOTER["tagebuch"]), noch_da)
    n_zornig >> noch_da
    m.o2 >> e.text(eigen=TOTER["weiter"])
    h = e.held("best", nach=("skill", GOETTER_KULTE))
    pr = e.probe("skill", GOETTER_KULTE, mod=1, wer="ref", ref=h)
    e.kette(m.o1 >> e.setze(TOTER_BESTATTET), e.stunden(1), h, e.text(eigen=TOTER["graben"].format(held=h.held)), pr)
    name = e.wenn(C.flag(TOTER_ERKANNT))
    pr.success >> name
    segen = e.gott(BORON, 100)
    name.true >> e.text(eigen=TOTER["worte_jost"].format(held=h.held)) >> segen
    name.false >> e.text(eigen=TOTER["worte"].format(held=h.held)) >> segen
    segen >> e.ap(TOTER_AP)
    pr.fail >> e.text(eigen=TOTER["stocken"].format(held=h.held, Er=p(h)("Er"))) >> e.zustand("restless")


# ====================================================================== FZ-2 Die Postkutsche ohne Kutscher
KUTSCHE_ROUTEN = (21, 60, 139)
KUTSCHE_MERKER = "reise_mail_coach_seen"
KUTSCHE_FAHRT = "reise_coach_ride"      # doppeltes Tempo bis zum Ende des Abschnitts (TravelController)
KUTSCHE = {
    "auftakt": "Quer über der Straße steht eine Postkutsche, die gelbe Farbe unter dem Schlamm gerade noch zu erahnen. Die vier Pferde nutzen den "
               "Aufenthalt und fressen den Wegrand. Der Kutscher sitzt am Hinterrad, das Gesicht grau, und hält sich den rechten "
               "Arm, der an einer Stelle abknickt, an der Arme das nicht tun.\nUm ihn herum stehen die Fahrgäste und helfen auf ihre "
               "Weise: Ein beleibter Tuchhändler verlangt sein Fahrgeld zurück. Eine alte Dame mit einem Huhn im Korb erklärt, "
               "ihr seliger Gatte sei mit gebrochenem Arm bis nach Festum gefahren. Ein blasser Schreiber sieht abwechselnd auf die "
               "Straße und in den Himmel und rechnet halblaut aus, wann er seine Stellung verloren haben wird.",
    "frage": "„Kann einer von Euch fahren?“, ächzt der Kutscher, als er Euch bemerkt. „An der nächsten Kreuzung ist die Poststation, dort "
             "steht ein Ersatzmann. Fünf Dukaten zahlt die Post, und Ihr sitzt umsonst auf dem Dach.“ Hinter ihm gackert das Huhn. "
             "Wollt Ihr",
    "arzt": "{held} kniet neben dem Kutscher nieder. „Erzählt mir von Euren Pferden“, sagt {er} freundlich. „Das linke vorne heißt Alrik, das "
            "ist ein –“ Weiter kommt er nicht. Es knackt, der Kutscher sagt etwas, bei dem die alte Dame dem Huhn die Ohren "
            "zuhält, und der Arm ist wieder gerade. Mit zwei Speichen vom Ersatzrad und dem Halstuch des Tuchhändlers wird er "
            "geschient. „Das war Seide!“, klagt der Tuchhändler. „Jetzt ist es Medizin“, sagt {held}.",
    "arzt_nicht": "{held} tastet den Arm ab, nickt wissend und zieht. Es ist, wie sich zeigt, die falsche Richtung. Der Kutscher bittet mit "
                  "bemerkenswerter Höflichkeit darum, dass ihn heute niemand mehr anfasst.",
    "fahrt": "{held} steigt auf den Bock, sortiert die Zügel zwischen den Fingern und schnalzt mit der Zunge. Vier Paar Ohren drehen sich nach "
             "hinten. Die Pferde kennen diesen Ton: Der da oben weiß, was er tut. Mit einem Ruck setzt sich die Kutsche in Bewegung, "
             "erst holpernd, dann rollend, dann fliegend.\nIhr klammert Euch zwischen Postsäcken und Hutschachteln fest, während die "
             "Landschaft vorbeirauscht. Unten singt die alte Dame. Der Schreiber rechnet noch einmal und beginnt zu lächeln. In "
             "der halben Zeit werdet Ihr an der Kreuzung sein, und die fünf Dukaten drückt Euch der Kutscher schon jetzt in die "
             "Hand, solange er noch an das Gute glaubt.",
    "achse": "{held} steigt auf den Bock und schnalzt mit der Zunge. Nichts geschieht. {Er} schnalzt lauter. Da knallt irgendwo ein Zweig, und "
             "nun geschieht alles auf einmal: Die Pferde rennen los, die Kutsche rennt hinterher, und {held} zieht an sämtlichen "
             "Zügeln gleichzeitig. Die Kurve kommt schnell, der Graben kommt schneller.\nAls sich das letzte Rad ausgedreht hat, liegt "
             "die Kutsche auf der Seite und Ihr daneben. Die Achse ist in der Mitte durch. Es dauert drei Stunden, bis Ihr alle "
             "Fahrgäste, alle Briefe und zuletzt auch das Huhn wieder eingesammelt habt. „Mein seliger Gatte“, beginnt die alte "
             "Dame, doch dann sieht sie Eure Gesichter und lässt es sein.",
    "weiter": "Ihr wünscht den Reisenden Glück und geht um die Kutsche herum. „Unerhört!“, ruft Euch der Tuchhändler nach. Das Huhn sagt nichts, "
              "aber Ihr spürt seinen Blick noch lange im Rücken.",
}


def kutsche(d):
    e = d.ereignis("Kutsche", "A97: Die Postkutsche ohne Kutscher (Fahrzeuge, Wunden heilen)",
                   wo="Abschnitte 21, 60 und 139, nach einem Viertel der Strecke, einmalig",
                   notiz="FZ-2 (Nutzerentscheidung 22.12.2026): Fahrzeuge +2 des Besten – 5 Dukaten, 20 AP für den Fahrer, doppeltes Tempo bis zur "
                         "nächsten Kreuzung (Merker `reise_coach_ride`, TravelController); misslungen Achsbruch: 1W6 SP je Held, drei "
                         "Stunden. Vorher oder stattdessen den Kutscher verarzten: Wunden heilen ±0, 10 AP, ein Versuch.")
    st = fest(e, KUTSCHE_ROUTEN, 0.25)
    mi = G.mehr_inhalt(e, C.flag(KUTSCHE_MERKER, False))
    st >> mi
    m = e.mc("=die Kutsche fahren?", ("=zuerst den Arm des Kutschers versorgen?", C.zaehler("tmp_coachman_treated", "==", 0)),
             "=weiterziehen?")
    e.kette(mi.true >> e.setze(KUTSCHE_MERKER), e.text(eigen=KUTSCHE["auftakt"]), e.text(eigen=KUTSCHE["frage"]), m)
    w = e.probe("skill", G.WUNDEN_HEILEN)
    e.kette(m.o2 >> e.zaehler("tmp_coachman_treated", 1, op="set"), e.minuten(15), w)
    m2 = e.text(eigen="Der Kutscher sieht Euch fragend an und nickt zum leeren Bock hinauf. Wollt Ihr")
    m2 >> m
    e.kette(w.success >> e.text(eigen=KUTSCHE["arzt"].format(held=w.held, er=p(w)("er"))), e.ap(10, ziel="ref", ref=w), m2)
    w.fail >> e.text(eigen=KUTSCHE["arzt_nicht"].format(held=w.held)) >> m2
    f = e.probe("skill", G.FAHRZEUGE, mod=2)
    m.o1 >> f
    e.kette(f.success >> e.text(eigen=KUTSCHE["fahrt"].format(held=f.held)), e.geld("+500"), e.ap(20, ziel="ref", ref=f),
            e.setze(KUTSCHE_FAHRT))
    e.kette(f.fail >> e.text(eigen=KUTSCHE["achse"].format(held=f.held, Er=p(f)("Er"))), e.le("-1W6", grenze=1), e.stunden(3))
    m.o3 >> e.text(eigen=KUTSCHE["weiter"])


# ====================================================================== FZ-4 Der Händler im Schlagloch
KARREN_MERKER = "reise_a93_trader_seen"
KARREN = {
    "auftakt": "Ihr erkennt die Stelle sofort wieder: Hier war das Schlagloch. Es ist noch da. Allerdings steckt jetzt ein Karren darin, bis zur "
               "Achse im Schlamm, und auf dem Karren sitzt ein Händler und führt ein ernstes Gespräch mit seinem Esel. „Du ziehst, "
               "oder ich ziehe andere Saiten auf“, sagt er gerade. Der Esel denkt darüber nach. Wollt Ihr",
    "geschickt": "{held} läuft einmal um den Karren, legt zwei flache Steine unter das Rad, dreht die Deichsel eine Handbreit nach links und "
                 "klopft dem Esel auf den Hals. „Jetzt.“ Der Esel zieht, der Karren schmatzt, wackelt und steht auf der Straße. "
                 "„So einfach?“, fragt der Händler. „So einfach“, sagt {held}.",
    "kraeftig": "{held} spuckt in die Hände, geht hinten in die Knie und hebt. Der Karren kommt hoch, mit ihm die Ladung, der Händler und "
                "beinahe auch der Esel, und landet mit einem Krachen auf der festen Straße. „Bei Ingerimm“, haucht der Händler und "
                "prüft unauffällig, ob noch alle Räder dran sind.",
    "laden": "„Ich stehe in Eurer Schuld“, sagt der Händler und schlägt die Plane zurück. „Sucht Euch etwas aus. Für Euch alles zum halben Preis. "
             "Und verratet bloß niemandem, wie es zu dem Preis gekommen ist.“",
    "schlamm": "Ihr schiebt. Ihr zieht. Ihr schiebt in die andere Richtung. Nach einer Stunde seid Ihr von oben bis unten voller Schlamm, und der "
               "Karren steckt tiefer als vorher. „Wisst Ihr was“, sagt der Händler, „ich warte einfach auf den Sommer.“ Der Esel "
               "nickt.",
    "weiter": "„Ihr könnt auch einfach vorbeigehen!“, ruft Euch der Händler nach. „Das haben die letzten acht auch getan!“",
}


def karren(d):
    from reise_abschnitte import b8
    e = d.ereignis("Karren", "A97: Der Händler im Schlagloch (Fahrzeuge oder Körperkraft)",
                   wo="Abschnitt 93 (Bergtal), auf halber Strecke, einmalig, frühestens drei Tage nach dem Schlagloch (A93)",
                   notiz="FZ-4 (Nutzerentscheidung 22.12.2026): Fahrzeuge +1 oder KK +4 des Besten – 10 AP je Held, Vorräte zum halben Preis; "
                         "misslungen eine Stunde im Schlamm.")
    st = fest(e, (93,))
    mi = G.mehr_inhalt(e, C.flag(KARREN_MERKER, False), C.zaehler(b8(93), "==", 0), C.zeitgeber("reise_pothole", False))
    st >> mi
    m = e.mc("=den Karren mit Geschick herausfahren?", "=den Karren mit Kraft herausheben?", "=weiterziehen?")
    e.kette(mi.true >> e.setze(KARREN_MERKER), e.text(eigen=KARREN["auftakt"]), m)
    lohn = e.text(eigen=KARREN["laden"])
    e.kette(lohn, e.ap(10), e.laden_eigen(907, "general", 0, -50, -50))
    schlamm = e.text(eigen=KARREN["schlamm"])
    schlamm >> e.stunden(1)
    f = e.probe("skill", G.FAHRZEUGE, mod=1)
    m.o1 >> f
    f.success >> e.text(eigen=KARREN["geschickt"].format(held=f.held)) >> lohn
    f.fail >> schlamm
    kk = e.probe("attribute", "strength", mod=4)
    m.o2 >> kk
    kk.success >> e.text(eigen=KARREN["kraeftig"].format(held=kk.held)) >> lohn
    kk.fail >> schlamm
    m.o3 >> e.text(eigen=KARREN["weiter"])


# ====================================================================== FZ-5 Der Hundeschlitten
ABRICHTEN = 41
SCHLITTEN_ROUTEN = (180, 207, 208)
SCHLITTEN_KAPUTT = "reise_dog_sled_wrecked"
SCHLITTEN_ZEITGEBER = "dog_sled"        # zwei Tage doppeltes Tempo im Winter (TravelController), Schneewehen A181/A209
SCHLITTEN = {
    "auftakt": "Vor einer eingeschneiten Hütte liegen acht zottige Hunde im Schnee und springen auf, sobald sie Euch wittern. Im nächsten "
               "Augenblick reden alle acht gleichzeitig. Ein Mann, der von einem Bären nur durch die Pfeife zu unterscheiden ist, "
               "tritt vor die Tür. „Pelze oder Schlitten?“, fragt er. „Pelze sind aus. Der Schlitten kostet fünf Dukaten. Zwei Tage "
               "bringt er Euch, wohin Ihr wollt, dann laufen die Hunde von allein nach Hause. Bisher sind sie immer "
               "zurückgekommen. Die Gäste nicht immer.“ Wollt Ihr",
    "geschirr": "{held} geht vor der Leithündin in die Hocke, lässt sie an der Hand schnuppern und flüstert ihr etwas zu. Daraufhin setzen sich "
                "alle acht. Der Pelzjäger nimmt die Pfeife aus dem Mund.",
    "fahrt": "{held} stellt sich auf die Kufen, ruft etwas, das wie ein Niesen klingt, und die Welt macht einen Satz. Schnee stiebt, Kufen singen, "
             "Bäume werden zu Strichen. Nach der ersten Kurve lacht jemand laut auf, und nach der dritten merkt Ihr, dass Ihr es alle "
             "seid. Zwei Tage lang werdet Ihr doppelt so schnell sein, und keine Schneewehe hält Euch auf.",
    "kippt": "{held} stellt sich auf die Kufen und ruft das Wort, das der Pelzjäger {ihm} beigebracht hat. Es heißt offenbar nicht „langsam“. "
             "Der Schlitten schießt den Hang hinunter, nimmt eine Bodenwelle, dann einen Baumstumpf und danach nichts mehr, denn "
             "nun liegt er auf dem Rücken. Ihr grabt Euch aus dem Schnee, aber ein Gepäckstück bleibt verschwunden. Die Hunde sind "
             "schon auf dem Heimweg. Auf ihren Gesichtern liegt etwas, das bei Menschen Verachtung hieße.",
    "arm": "„Ohne Dukaten kein Schlitten“, brummt der Pelzjäger. „Die Hunde fressen auch nicht auf Pump.“",
}


def hundeschlitten(d):
    e = d.ereignis("Hundeschlitten", "A97: Der Hundeschlitten (Fahrzeuge, Abrichten)",
                   wo="Abschnitte 180, 207 und 208 (Gebirge), auf halber Strecke, nur im Winter, solange der Schlitten heil ist",
                   notiz="FZ-5 (Nutzerentscheidung 22.12.2026): 5 Dukaten; Fahrzeuge +3 des Besten, mit einem Helden mit Abrichten ab 5 um 2 "
                         "erleichtert. Gelungen: zwei Tage doppeltes Reisetempo (Zeitgeber `dog_sled`), Schneewehen halten nicht auf. "
                         "Misslungen: ein Rucksackgegenstand verloren, Schlitten kaputt, kein weiterer Verleih.")
    st = fest(e, SCHLITTEN_ROUTEN)
    mi = G.mehr_inhalt(e, C.welt("season", "winter"), C.flag(SCHLITTEN_KAPUTT, False), C.zeitgeber(SCHLITTEN_ZEITGEBER, False))
    st >> mi
    m = e.mc("=den Schlitten für fünf Dukaten mieten?", "=zu Fuß weiterziehen?")
    mi.true >> e.text(eigen=SCHLITTEN["auftakt"]) >> m
    geld = e.wenn(C.geld(">=", 500))
    m.o1 >> geld
    geld.false >> e.text(eigen=SCHLITTEN["arm"])
    kann = e.wenn(C.wert(ABRICHTEN, "best", ">=", 5, art="skill"))
    geld.true >> e.geld(-500) >> kann
    tier = e.held("best", nach=("skill", ABRICHTEN))
    leicht = e.probe("skill", G.FAHRZEUGE, mod=1)
    schwer = e.probe("skill", G.FAHRZEUGE, mod=3)
    e.kette(kann.true >> tier, e.text(eigen=SCHLITTEN["geschirr"].format(held=tier.held)), leicht)
    kann.false >> schwer
    for pr in (leicht, schwer):
        pr.success >> e.text(eigen=SCHLITTEN["fahrt"].format(held=pr.held)) >> e.zeitgeber(SCHLITTEN_ZEITGEBER, 2 * 24 * 60)
        e.kette(pr.fail >> e.text(eigen=SCHLITTEN["kippt"].format(held=pr.held, ihm=p(pr)("ihm"))), rucksack_verlust(e, pr),
                e.setze(SCHLITTEN_KAPUTT))


# ====================================================================== Entwürfe für die schwachen Zauber
# (docs/analyse/10_IDEEN_ZAUBER.md, Nutzerentscheidung 22.12.2026)
def nur_wenn(e, routen, anteil, *bedingungen):
    """Start eines festen Ereignisses mit A97 und den Bedingungen; liefert die Weiche."""
    w = G.mehr_inhalt(e, *bedingungen)
    fest(e, routen, anteil) >> w
    return w


# IL-1 Das Wirtshaus „Zum letzten Weg“
WIRTSHAUS_ROUTEN = (57, 65, 90)
WIRTSHAUS_MERKER = "reise_last_way_inn_seen"
SINNESSCHAERFE = 51
HEILTRANK = 145
WIRTSHAUS = {
    "auftakt": "Der Tag war lang, die Stiefel sind nass, und der Himmel zieht sich zu, bis man kaum noch die Straße sieht. Da leuchtet es zwischen den Bäumen: warme, "
               "gelbe Fenster. Es riecht nach Braten. Jemand lacht, jemand stimmt eine Laute. Über der Tür hängt ein Schild mit einem Wanderer darauf, "
               "der die Füße hochlegt: {gelb}„Zum letzten Weg“{/rot}. Auf Eurer Karte steht hier nichts als Wald.",
    "stutzt": "{held} bleibt stehen. „Der Wind geht“, sagt {held} langsam. „Aber das Schild schaukelt nicht.“",
    "frage": "Drinnen lässt jemand eine Pfanne zischen. Wollt Ihr",
    "abend": "Es ist der schönste Abend seit Wochen. Der Braten zergeht auf der Zunge, das Bier hat genau die richtige Temperatur, und die Wirtin lacht über jeden "
             "Eurer Scherze, auch über die von Alrik dem Schmied, die noch nie jemand verstanden hat. Die Betten sind so weich, dass Ihr nicht einmal mehr hört, "
             "wie leise unten jemand Münzen zählt.",
    "morgen": "Ihr erwacht, weil es Euch ins Ohr regnet. Es gibt kein Bett. Es gibt kein Dach. Ihr liegt nebeneinander im nassen Gras, sorgfältig mit Farn zugedeckt, "
              "und der Braten von gestern schmeckt heute deutlich nach Rinde. Vor Euch steckt ein Zettel an einem Ast: {gelb}„Vielen Dank für Euren Besuch. "
              "Beehrt uns bald wieder.“{/rot} Den Geldbeutel hat man Euch dagelassen. Er ist nur leichter geworden.",
    "gelungen": "{held} spricht die Formel. Das Gasthaus flackert. Erst fehlt der Schornstein, dann der erste Stock, dann hört mitten im Takt die Laute auf. Übrig bleibt "
                "eine Lichtung, und auf der Lichtung ein Stein, und auf dem Stein ein sehr kleiner, sehr verlegener Kobold mit einer Kochmütze.\n„Das Schild“, "
                "murmelt er. „Es ist immer das Schild.“",
    "lohn": "„Man gibt sich solche Mühe“, klagt der Kobold. „Zweiundsiebzig verschiedene Bratendüfte! Und dann schaukelt das Schild nicht.“ Er seufzt, greift hinter den "
            "Stein und schiebt Euch hin, was frühere Gäste liegen gelassen haben, manche davon sogar aus Versehen: ein Häufchen Münzen und einen Heiltrank. „Nehmt, "
            "nehmt. Aber sagt es nicht weiter. Man hat ja einen Ruf.“ Als Ihr Euch an der Biegung umdreht, brennt zwischen den Bäumen schon wieder Licht. Das "
            "Schild schaukelt jetzt. Allerdings im Kreis.",
    "misslungen": "{held} spricht die Formel. Das Gasthaus flackert, fängt sich wieder, und in der Tür erscheint die Wirtin. „Hat da jemand gezaubert?“, fragt sie freundlich. "
                  "„Zauberer zahlen bei uns das Doppelte.“",
    "weiter": "Ihr zieht die Kapuzen tiefer ins Gesicht und geht weiter. Der Bratenduft folgt Euch noch eine halbe Meile. Dann, ganz plötzlich, hört er auf, als hätte "
              "ihn jemand eingerollt und weggeräumt.",
}


def wirtshaus(d):
    e = d.ereignis("Wirtshaus", "A97: Das Wirtshaus „Zum letzten Weg“ (Illusionen zerstören)", wo="Abschnitte 57, 65 und 90, auf halber Strecke, einmalig",
                   notiz="IL-1: Sinnesschärfe +4 (nur ein Hinweis). Einkehren: am Morgen fehlen 2W6 Dukaten, keine Erholung. Illusionen zerstören (5 AE): "
                         "2W6 Dukaten, ein Heiltrank, 25 AP für den Zaubernden.")
    w = nur_wenn(e, WIRTSHAUS_ROUTEN, 0.5, C.flag(WIRTSHAUS_MERKER, False))
    sinn = e.probe("skill", SINNESSCHAERFE, mod=4)
    e.kette(w.true >> e.setze(WIRTSHAUS_MERKER), e.text(eigen=WIRTSHAUS["auftakt"]), sinn)
    frage = e.text(eigen=WIRTSHAUS["frage"])
    m = e.mc("=einkehren?", "=weitergehen?", G.zauber_option("das Haus mit Illusionen zerstören prüfen?", G.ILLUSION))
    sinn.success >> e.text(eigen=WIRTSHAUS["stutzt"].format(held=sinn.held)) >> frage
    sinn.fail >> frage
    frage >> m
    e.kette(m.o1 >> e.text(eigen=WIRTSHAUS["abend"]), e.engine("advance_clock_to", "07:00"), e.wirkung("hunger", "+20"),
            e.geld("-min((2W6)*100, money)"), e.text(eigen=WIRTSHAUS["morgen"]))
    m.o2 >> e.text(eigen=WIRTSHAUS["weiter"])
    ein, k, gut, schlecht = G.zauber_ausgang(e, G.ILLUSION, G.ILLUSION_AE, frage)
    m.o3 >> ein
    held = "{hero:%s}" % k.id
    e.kette(gut >> e.text(eigen=WIRTSHAUS["gelungen"].format(held=held)), e.text(eigen=WIRTSHAUS["lohn"]), e.geld("+(2W6)*100"), e.item(HEILTRANK),
            e.ap(25, ziel="ref", ref=k))
    schlecht >> e.text(eigen=WIRTSHAUS["misslungen"].format(held=held)) >> frage


# IL-2 Der Troll unter der Brücke
TROLL_ROUTEN = (150, 169, 124)
TROLL_MERKER = "reise_bridge_troll_done"
TROLL = {
    "auftakt": "Eine Brücke, und davor ein Troll.\nEr ist größer als alles, was Ihr je habt stehen sehen, ohne dass Fenster darin gewesen wären. In der rechten Faust hält er "
               "einen Baum. Keinen Ast: einen Baum, mit Wurzeln. Mit der linken hebt er beiläufig einen Felsen auf, so groß wie ein Heuwagen, sieht ihn an und zerdrückt "
               "ihn zu Kies. Dann hebt er den Kopf und BRÜLLT, dass Euch die Zähne klappern.",
    "orks": "Und er ist nicht allein. Hinter ihm erheben sich Orks aus dem Gras, zwei, vier, zehn, in schwarzem Eisen, die Säbel blank. Keiner sagt ein Wort. Sie stehen einfach da "
            "und sehen Euch an, alle zehn, und lächeln.\n„BRÜCKE KOSTET“, donnert der Troll. „FÜNF DUKATEN. ODER ARME. ARME AUCH GUT.“",
    "frage": "Der Troll hebt den Baum. Wollt Ihr",
    "durchschaut": "{held} sieht genauer hin und runzelt die Stirn. Es ist heller Tag, und die Orks werfen keinen Schatten. Der Troll schon, aber er fällt in die "
                   "falsche Richtung. Und er hat jetzt zum dritten Mal gebrüllt, Ton für Ton genau gleich, samt dem kleinen Schluckauf am Ende.",
    "sicher": "Ihr zieht die Waffen. Die zehn Orks heben die Säbel, alle im selben Augenblick. Der Troll schlägt den Baum in den Boden, und irgendwo tief in Euch meldet sich eine "
              "vernünftige Stimme und bittet um das Wort. Wollt Ihr wirklich",
    "luft": "Mit einem Schrei stürzt Ihr Euch auf den Feind. Der erste Hieb trifft den Troll am Knie und geht hindurch. Der zweite geht auch hindurch. Der dritte hätte beinahe einen "
            "von Euch getroffen. Ihr rennt durch zehn Orks wie durch Nebel, sie lächeln weiter, und der Troll brüllt noch einmal dasselbe. Dann flackert er und geht aus wie "
            "eine Kerze, und die Orks gehen mit.\nIhr steht schwer atmend auf einer leeren Brücke und habt gerade zehn Minuten lang gegen Luft gekämpft. Es stand "
            "lange unentschieden.",
    "rest": "Hinter dem Brückenpfeiler ist das Gras niedergedrückt. Eine angebissene Birne liegt dort, noch ganz frisch, und ein Heft mit Eselsohren: {gelb}„Trugbilder III, "
            "zweite Wiederholungsprüfung“{/rot}. Am Rand hat jemand notiert: {gelb}„Schatten!!!“{/rot} Zu sehen ist weit und breit niemand.",
    "zahlen": "Ihr legt die Münzen auf den Brückenpfosten und tretet sehr langsam zurück. „GUT“, brüllt der Troll. „VIELEN DANK“, brüllt er nach kurzer Pause, was Euch für einen Troll "
              "ungewöhnlich höflich vorkommt. Während Ihr über die Brücke geht, seht Ihr nicht nach links und nicht nach rechts. Als Ihr es doch tut, sind Troll und Orks fort und "
              "die Münzen auch.",
    "gelungen": "{held} spricht die Formel. Die zehn Orks gehen aus, einer nach dem anderen, wie Lichter in einem langen Flur. Der Troll hebt noch einmal den Baum, sagt „BRÜ“ und "
                "zerplatzt wie eine Seifenblase.",
    "hindurch": "Ihr geht einfach los. Durch den ersten Ork, durch den zweiten. Durch den Troll. Es kitzelt ein wenig. Hinter dem Brückenpfeiler bleibt Ihr stehen und seht hinunter.",
    "schueler": "Hinter dem Pfeiler kauert ein Schüler der Akademie zu Lowangen, die Robe voller Gras, eine angebissene Birne in der Hand. „Die Prüfungsgebühr“, stammelt er. „Sie "
                "haben sie schon wieder erhöht. Und Trugbilder kann ich doch am besten.“ Er sieht zu Boden. „Bis auf die Schatten.“\nDann, sehr leise: „Ihr sagt es doch nicht meinem "
                "Magister?“",
    "beutel": "Er schüttet Euch fünf Dukaten in die Hand, die Einnahmen des Vormittags, und rennt davon. Nach zwanzig Schritten erscheint hinter ihm ein Troll, brüllt pflichtbewusst "
              "und rennt mit.",
    "laeuft": "Ihr lasst ihm die Birne und einen Rat: Die Sonne steht im Süden. Er schreibt es sich auf.",
    "misslungen": "{held} spricht die Formel. Einem der Orks fehlt jetzt der Kopf. Er lächelt trotzdem weiter, was die Sache nicht besser macht.",
}


def troll(d):
    e = d.ereignis("Bruecke", "A97: Der Troll unter der Brücke (Illusionen zerstören, Magiekunde)", wo="Abschnitte 124, 150 und 169, auf halber Strecke, bis es gelöst ist",
                   notiz="IL-2: Der Troll und seine zehn Orks sind Trugbilder, es gibt keinen Kampf. Zahlen 5 Dukaten. Angreifen: Schläge in die Luft, der Schüler ist unbemerkt fort, "
                         "keine AP. Illusionen zerstören (5 AE) 5 Dukaten und 20 AP; Magiekunde +4 (verdeckt) 10 AP.")
    w = nur_wenn(e, TROLL_ROUTEN, 0.5, C.flag(TROLL_MERKER, False))
    kunde = e.probe("skill", G.MAGIEKUNDE, mod=4)
    e.kette(w.true >> e.text(eigen=TROLL["auftakt"]), e.text(eigen=TROLL["orks"]), kunde)
    frage = e.text(eigen=TROLL["frage"])
    m = e.mc("=die fünf Dukaten zahlen?", "=angreifen?", "=umkehren?", G.zauber_option("Illusionen zerstören wirken?", G.ILLUSION),
             ("=einfach hindurchgehen?", [C.zaehler("tmp_troll_seen_through", "==", 1)]))
    e.kette(kunde.success >> e.text(eigen=TROLL["durchschaut"].format(held=kunde.held)), e.zaehler("tmp_troll_seen_through", 1, op="set"), frage, m)
    kunde.fail >> frage
    zahlen = e.setze(TROLL_MERKER)
    m.o1 >> zahlen >> e.geld("-min(500, money)") >> e.text(eigen=TROLL["zahlen"])
    sicher = e.mc("=angreifen?", "=lieber doch zahlen?")
    m.o2 >> e.text(eigen=TROLL["sicher"]) >> sicher
    sicher.o2 >> zahlen
    e.kette(sicher.o1 >> e.setze(TROLL_MERKER), e.text(eigen=TROLL["luft"]), e.minuten(10), e.text(eigen=TROLL["rest"]))
    m.o3 >> e.umkehren()
    ein, k, gut, schlecht = G.zauber_ausgang(e, G.ILLUSION, G.ILLUSION_AE, frage)
    m.o4 >> ein
    held = "{hero:%s}" % k.id
    schlecht >> e.text(eigen=TROLL["misslungen"].format(held=held)) >> frage
    e.kette(gut >> e.setze(TROLL_MERKER), e.text(eigen=TROLL["gelungen"].format(held=held)), e.text(eigen=TROLL["schueler"]), e.text(eigen=TROLL["beutel"]),
            e.geld("+500"), e.ap(20, ziel="ref", ref=k))
    e.kette(m.o5 >> e.setze(TROLL_MERKER), e.text(eigen=TROLL["hindurch"]), e.text(eigen=TROLL["schueler"]), e.text(eigen=TROLL["laeuft"]),
            e.ap(10, ziel="ref", ref=kunde))


# OA-2 Fünf Ringe, ein Wunder
RINGE_ROUTEN = (80, 118, 199)
RINGE_MERKER = "reise_ring_trader_done"
SCHULRING = 410
RINGE = {
    "auftakt": "Am Wegrand hat ein Mann mit gewichstem Schnurrbart einen Koffer aufgeklappt. Auf rotem Samt liegen fünf Ringe. „Zauberringe!“, ruft er, sobald er Euch sieht. „Echt, "
               "geprüft, garantiert! Jeder nur fünfzehn Dukaten!“ Einer der Ringe hat einen grünen Rand, wo er abfärbt.",
    "herkunft": "„Woher ich sie habe?“ Er legt die Hand aufs Herz. „Aus dem Nachlass der Magistra Selwine Tannhaus! Vierzig Jahre Lehrerin an der Akademie zu Lowangen, die Götter haben sie "
                "selig, und ihre Neffen haben den Hausrat kistenweise verkauft. Diese hier lagen in der Schublade mit den Vorhangringen.“ Er stutzt. „In der Schublade mit "
                "den Zauberringen“, verbessert er sich. Wollt Ihr",
    "odem": "{held} blinzelt, und die Welt wird grau. Vier der Ringe werden mit ihr grau: Es sind Vorhangringe. Der fünfte, der unscheinbarste, viel zu groß für jeden Finger und mit "
            "einer Tintenspur daran, glimmt in einem ruhigen, geduldigen Licht. Ungefähr so, denkt {held}, sieht es aus, wenn jemand eine Sache zum fünften Mal erklärt, ohne "
            "laut zu werden.",
    "odem_nicht": "{held} blinzelt, und die Welt wird grau. Der Händler glimmt ein wenig, aber das kommt vom Schnurrbartwachs. Über die Ringe weiß {held} danach so viel wie vorher.",
    "frage": "Der Händler dreht den Koffer einladend ins Licht. Wollt Ihr",
    "den_da": "„Den da?“, fragt der Händler verblüfft. „Den wollte ich eigentlich wegwerfen.“ Dann besinnt er sich. „Ein Kennerblick! Fünfzehn Dukaten.“",
    "treffer": "Ihr zeigt auf irgendeinen. „Den da?“, fragt der Händler verblüfft. „Den wollte ich eigentlich wegwerfen.“ Zu Hause wäre das kein gutes Zeichen gewesen. Doch als "
               "Ihr den Ring in die Hand nehmt, fällt einem von Euch plötzlich ein, wie viel sieben mal acht ist.",
    "gravur": "Innen im Ring ist etwas eingeritzt, winzig klein und sehr ordentlich: {gelb}„Für Ugo, damit er es diesmal begreift. S. T.“{/rot} Jetzt versteht Ihr. Die alte Magistra hat ihn "
              "nicht für den Verkauf gemacht. Sie hat ihn ihren schwächsten Schülern umgehängt, einem nach dem anderen, vierzig Jahre lang, und jeder von ihnen hat die Prüfung bestanden. "
              "An dem Ring hängt noch die Schnur dafür.",
    "niete": "Ihr zeigt auf irgendeinen, und fünfzehn Dukaten wechseln den Besitzer. Der Ring ist wunderschön. Nach einer Meile ist der Finger darunter grün, nach zweien fällt Euch auf, dass sich "
             "an der Innenseite ein kleiner Haken befindet. Für den Vorhang.",
    "zu": "Der Koffer schnappt zu. „Es war mir ein Vergnügen!“, ruft der Händler und hat es auf einmal sehr eilig.",
    "arm": "„Fünfzehn“, wiederholt der Händler freundlich und sieht in Euren Geldbeutel. „Das da sind keine fünfzehn.“",
    "weiter": "„Ihr werdet noch an mich denken!“, ruft Euch der Händler nach. Das ist gut möglich.",
}


def ringe(d):
    e = d.ereignis("Ringe", "A97: Fünf Ringe, ein Wunder (Odem Arcanum)", wo="Abschnitte 80, 118 und 199, auf halber Strecke, bis zum Kauf oder Weitergehen",
                   notiz="OA-2: jeder Ring 15 Dukaten, einer von fünf ist der Schulring (eigenes Item 410, am Hals KL +1). Odem Arcanum (5 AE) zeigt ihn, 15 AP für den Zaubernden. "
                         "Nur ein Kauf.")
    w = nur_wenn(e, RINGE_ROUTEN, 0.5, C.flag(RINGE_MERKER, False))
    m = e.mc("=auf gut Glück einen Ring kaufen?", "=weitergehen?", G.zauber_option("die Ringe mit Odem Arcanum ansehen?", G.ODEM))
    e.kette(w.true >> e.text(eigen=RINGE["auftakt"]), e.text(eigen=RINGE["herkunft"]), m)
    frage = e.text(eigen=RINGE["frage"])
    frage >> m
    gehen = e.setze(RINGE_MERKER)
    gehen >> e.text(eigen=RINGE["weiter"])
    m.o2 >> gehen
    geld = e.wenn(C.geld(">=", 1500))
    m.o1 >> geld
    arm = e.text(eigen=RINGE["arm"])
    geld.false >> arm >> frage
    glueck = e.zufall(20)
    e.kette(geld.true >> e.setze(RINGE_MERKER), e.geld(-1500), glueck)
    zu = e.text(eigen=RINGE["zu"])
    glueck.port("else") >> e.text(eigen=RINGE["niete"]) >> zu
    gravur = e.text(eigen=RINGE["gravur"])
    glueck.b1 >> e.text(eigen=RINGE["treffer"]) >> gravur
    gravur >> e.item(SCHULRING) >> zu
    ein, k, gut, schlecht = G.zauber_ausgang(e, G.ODEM, G.ODEM_AE, frage)
    m.o3 >> ein
    held = "{hero:%s}" % k.id
    schlecht >> e.text(eigen=RINGE["odem_nicht"].format(held=held)) >> frage
    ap_ein, ap_aus = G.einmal_ap(e, "reise_ring_trader_odem_ap", 15, ref=k)
    m2 = e.mc("=diesen einen Ring kaufen?", "=weitergehen?")
    gut >> e.text(eigen=RINGE["odem"].format(held=held)) >> ap_ein
    gezeigt = e.text(eigen=RINGE["frage"])
    ap_aus >> gezeigt >> m2
    m2.o2 >> gehen
    geld2 = e.wenn(C.geld(">=", 1500))
    m2.o1 >> geld2
    geld2.false >> e.text(eigen=RINGE["arm"]) >> gezeigt
    e.kette(geld2.true >> e.setze(RINGE_MERKER), e.geld(-1500), e.text(eigen=RINGE["den_da"]), gravur)


# DE-1 Der Ring, der redet
REDERING_ROUTEN = (68, 107, 226)
REDERING_MERKER = "reise_talking_ring_done"
DESTRUCTIBO = 2
DESTRUCTIBO_AE = 20
HESINDE = 6
SPECK_MOD = 8
REDERING = {
    "auftakt": "Auf einem Meilenstein sitzt ein Kaufmann und schläft mit offenen Augen. Als Ihr näher kommt, zuckt er zusammen und hält Euch die rechte Hand entgegen, als wollte er sie "
               "verschenken. Am Mittelfinger steckt ein protziger Goldring, und der Finger darum ist rot und geschwollen.\n„Er geht nicht ab“, flüstert der Mann. „Und er redet.“",
    "steuern": "Ihr lauscht. Der Ring schweigt. „Nur nachts“, sagt der Kaufmann. „Über Steuern.“ Er lacht, aber es ist kein schönes Lachen. „Elf Nächte! Letzte Nacht waren es die "
               "Brückenzölle des Herzogtums Weiden, in der Reihenfolge ihrer Einführung. Und das Schlimmste ist: Er hört auf, kurz bevor es zum Ende kommt.“",
    "tags": "„… womit wir bei den Ausnahmen wären“, sagt der Ring. Der Kaufmann gibt ein Geräusch von sich wie ein sehr müder Teekessel.",
    "frage": "„Zehn Dukaten“, sagt der Kaufmann heiser. „Und den Ring. Und den Finger, wenn es sein muss.“ Wollt Ihr",
    "gelungen": "{held} legt zwei Finger auf den Ring und spricht die Formel. „Ich weise darauf hin“, sagt der Ring, „dass die Zerstörung magischer Gegenstände nach dem Garether Edikt mit "
                "einer Abgabe von“, und dann rieselt er als roter Rost zu Boden.\nStille. Ein Vogel singt. Dem Kaufmann laufen die Tränen über die Wangen. „Hört Ihr das?“, haucht er. "
                "„Nichts!“ Er drückt {held} zehn Dukaten in die Hand, rollt sich um den Meilenstein und schläft, bevor sein Kopf den Boden berührt. Er lächelt dabei.",
    "misslungen": "{held} legt zwei Finger auf den Ring und spricht die Formel. Es knistert. „Oh“, sagt der Ring. „Es ist ja Tag! Wie praktisch. Dann fangen wir noch einmal von vorn an.“ "
                  "Der Kaufmann sieht {held} an. Es ist kein böser Blick. Es ist der Blick eines Menschen, der sich den Rest seines Lebens vorstellt.",
    "misslungen_wieder": "{held} spricht die Formel noch einmal. Es knistert noch einmal. „Eine Zwischenfrage?“, erkundigt sich der Ring. „Nein? Dann weiter mit der Salzsteuer.“",
    "fett": "{held} bittet um ein Stück Speck aus dem Proviant, reibt den Finger des Kaufmanns damit ein und dreht, zieht und dreht. „Rohe Gewalt“, sagt der Ring beleidigt, „ist "
            "übrigens nicht absetzbar!“ Mit einem Schmatzen fliegt er vom Finger, in hohem Bogen über den Graben und ins Gebüsch. Dort redet er weiter. Der Kaufmann bezahlt "
            "zehn Dukaten, ohne hinzusehen, und geht schnell, sehr schnell davon. Hinter Euch erfahren die Brombeeren alles über den Zehnten.",
    "fett_nicht": "{held} bittet um ein Stück Speck aus dem Proviant, reibt den Finger des Kaufmanns damit ein und dreht, zieht und dreht. Der Ring sitzt fest wie zuvor. Dafür riecht der Kaufmann "
                  "jetzt nach Frühstück und wird von zwei Hunden begleitet, die vorher nicht da waren. Er bittet Euch höflich, es nicht noch einmal zu versuchen.",
    "weiter": "„Schon gut“, sagt der Kaufmann tonlos. „Geht nur. Es wird ja bald dunkel.“",
}


def redering(d):
    e = d.ereignis("Redering", "A97: Der Ring, der redet (Destructibo, Fingerfertigkeit)", wo="Abschnitte 68, 107 und 226, auf halber Strecke, einmalig",
                   notiz="DE-1: Destructibo (feste 20 AE): 10 Dukaten, 40 AP, Hesinde +50; misslungen redet der Ring auch am Tag, weitere Versuche möglich. Mit Proviant: "
                         "Fingerfertigkeit +8 des Besten, 10 Dukaten, 10 AP, ein Versuch.")
    w = nur_wenn(e, REDERING_ROUTEN, 0.5, C.flag(REDERING_MERKER, False))
    frage = e.text(eigen=REDERING["frage"])
    m = e.mc(("=es mit Speck und Geduld versuchen?", [C.item(PROVIANT), C.zaehler("tmp_ring_greased", "==", 0)]), "=weitergehen?",
             G.zauber_option("den Ring mit Destructibo vernichten?", DESTRUCTIBO))
    e.kette(w.true >> e.setze(REDERING_MERKER), e.text(eigen=REDERING["auftakt"]), e.text(eigen=REDERING["steuern"]), frage, m)
    m.o2 >> e.text(eigen=REDERING["weiter"])
    h = e.held("best", nach=("attribute", "dexterity"))
    pr = e.probe("attribute", "dexterity", mod=SPECK_MOD, wer="ref", ref=h)
    e.kette(m.o1 >> e.zaehler("tmp_ring_greased", 1, op="set"), h, pr)
    e.kette(pr.success >> e.text(eigen=REDERING["fett"].format(held=h.held)), e.geld("+1000"), e.ap(10, ziel="ref", ref=h))
    pr.fail >> e.text(eigen=REDERING["fett_nicht"].format(held=h.held)) >> frage
    ein, k, gut, schlecht = G.zauber_ausgang(e, DESTRUCTIBO, DESTRUCTIBO_AE, frage)
    m.o3 >> ein
    held = "{hero:%s}" % k.id
    e.kette(gut >> e.text(eigen=REDERING["gelungen"].format(held=held)), e.geld("+1000"), e.ap(40, ziel="ref", ref=k), e.gott(HESINDE, 50))
    schon = e.wenn(C.zaehler("tmp_ring_talks", "==", 1))
    schlecht >> schon
    schon.true >> e.text(eigen=REDERING["misslungen_wieder"].format(held=held)) >> frage
    e.kette(schon.false >> e.zaehler("tmp_ring_talks", 1, op="set"), e.text(eigen=REDERING["misslungen"].format(held=held)), e.text(eigen=REDERING["tags"]), frage)


# MR-1 Der summende Stein
MENHIR_ROUTEN = (15,)
MENHIR_BEKANNT = "reise_menhir_recognized"
MENHIR_STILL = "reise_menhir_silent"
MAGISCHER_RAUB = 13
MAGISCHER_RAUB_AE = 6
MENHIR = {
    "stein": "Ein Stück abseits des Weges steht ein alter Menhir im Gras, schief wie ein Betrunkener und von Flechten überzogen. Schafe grasen um ihn herum, aber keines näher als zehn Schritt.",
    "nichts": "Ihr geht einmal um ihn herum. Es ist ein Stein. Zwei von Euch bekommen Zahnweh, aber das kann auch am Zwieback liegen.",
    "erkannt": "{held} legt die Hand auf den Stein und zieht sie sofort wieder zurück. „Er summt“, sagt {held}. „Ganz tief. Hört Ihr es nicht?“ Ihr hört es nicht. Ihr habt nur Zahnweh.\nUnter dem Hügel "
               "kreuzen sich zwei Kraftlinien, erklärt {held}, und der Menhir steckt darin wie ein Zapfhahn in einem Fass. Wer wüsste, wie man ihn aufdreht, könnte sich bedienen.",
    "wieder": "Der Menhir steht schief im Gras wie immer, und die Schafe halten Abstand. Er summt wieder.",
    "still": "Der Menhir steht schief im Gras. Er summt nicht. Ein Schaf lehnt sich an ihn und kaut. In ein paar Tagen wird er sich wohl erholt haben, das Schaf nicht.",
    "frage": "Wollt Ihr",
    "gelungen": "{held} legt beide Hände auf den Stein und zieht. Erst kommt nichts, dann kommt alles auf einmal: Kraft strömt durch die Arme, die Haare stellen sich auf, und für einen Augenblick kann "
                "{held} hören, was die Schafe denken. Es ist nicht viel. Dann lässt das Summen nach und verstummt, und der Menhir sieht noch ein wenig schiefer aus als vorher.",
    "misslungen": "{held} legt beide Hände auf den Stein und zieht. Der Stein zieht zurück. Einen Augenblick lang weiß {held} nicht, wer hier wen beraubt. Dann weiß {held} es. Als Ihr "
                  "{ihn} endlich losgerissen habt, summt der Menhir satt und zufrieden, eine halbe Note höher.",
    "weiter": "Ihr lasst den Stein summen und geht Eurer Wege. Nach hundert Schritten hört das Zahnweh auf.",
}


def menhir(d):
    e = d.ereignis("Menhir", "A97: Der summende Stein (Magiekunde, Magischer Raub)", wo="Abschnitt 15 (42 – 43), auf halber Strecke, bei jedem Durchgang",
                   notiz="MR-1: Erst Magiekunde des Besten (je Durchgang ein Versuch) erkennt den Stein. Danach Magischer Raub (6 AE): gelungen 5W6 AE, beim ersten Mal 20 AP, eine Woche "
                         "Ruhe (Zeitgeber); misslungen weitere 1W6 AE.")
    w = nur_wenn(e, MENHIR_ROUTEN, 0.5)
    bekannt = e.wenn(C.flag(MENHIR_BEKANNT))
    w.true >> bekannt
    kunde = e.probe("skill", G.MAGIEKUNDE)
    bekannt.false >> e.text(eigen=MENHIR["stein"]) >> kunde
    kunde.fail >> e.text(eigen=MENHIR["nichts"])
    kann = e.wenn(G.zauber_kann(MAGISCHER_RAUB))
    e.kette(kunde.success >> e.text(eigen=MENHIR["erkannt"].format(held=kunde.held)), e.setze(MENHIR_BEKANNT), kann)
    still = e.wenn(C.zeitgeber(MENHIR_STILL))
    bekannt.true >> still
    still.true >> e.text(eigen=MENHIR["still"])
    still.false >> e.text(eigen=MENHIR["wieder"]) >> kann
    frage = e.text(eigen=MENHIR["frage"])
    m = e.mc("=den Stein mit Magischem Raub anzapfen?", "=weitergehen?")
    kann.true >> frage >> m
    weiter = e.text(eigen=MENHIR["weiter"])
    kann.false >> weiter
    m.o2 >> weiter
    ein, k, gut, schlecht = G.zauber_ausgang(e, MAGISCHER_RAUB, MAGISCHER_RAUB_AE, frage)
    m.o1 >> ein
    held = "{hero:%s}" % k.id
    ap_ein, _ = G.einmal_ap(e, "reise_menhir_ap", 20, ref=k)
    e.kette(gut >> e.text(eigen=MENHIR["gelungen"].format(held=held)), e.ae("+5W6", ziel="ref", ref=k), e.zeitgeber(MENHIR_STILL, 7 * 24 * 60), ap_ein)
    schlecht >> e.text(eigen=MENHIR["misslungen"].format(held=held, ihn="{hero:%s:ihn}" % k.id)) >> e.ae("-1W6", ziel="ref", ref=k)


# ====================================================================== Mammut und Wildschweine (A121)
PROVIANT = 45
MAMMUT = 52
MAMMUT_BRETT = 153           # FST149: offenes Steppenbrett (Säbelzahntiger)
MAMMUT_ROUTEN = (31, 33, 158)
MAMMUT_MERKER = "reise_mammoth_met"
MAMMUT_FLEISCH = 20
MAMMUT_TEXT = {
    "auftakt": "Erst haltet Ihr es für einen Hügel. Dann hebt der Hügel den Kopf.\nMitten auf dem Weg steht ein Mammut, zottig und rostbraun, so hoch wie ein "
               "Bauernhaus. Bedächtig schaufelt es mit den Stoßzähnen Gras frei, rupft ein Büschel aus und kaut. Dann hat es Euch bemerkt. Es hört auf zu kauen.",
    "frage": "Das Mammut stellt die Ohren auf. Wollt Ihr",
    "gelungen": "„Ein alter Bulle“, flüstert {held}. „Er will nur wissen, ob wir Ärger machen.“ {Er} senkt den Kopf, lässt die Arme hängen und geht ganz langsam seitwärts "
                "weiter, und Ihr tut es {ihm} nach. Es sieht vermutlich sehr albern aus. Das Mammut betrachtet Euch lange. Dann schnaubt es, so wie jemand schnaubt, "
                "der sich ein Lachen verkneift, und kaut weiter.",
    "misslungen": "{held} streckt dem Tier zur Begrüßung ein Büschel Gras entgegen. Das Mammut besitzt bereits ungefähr eine Meile Gras. Es legt die Ohren an, hebt den "
                  "Rüssel und trompetet, dass Euch die Zähne klappern. Dann rennt es los, und die Erde rennt mit.",
    "umweg": "Ihr macht einen sehr weiten und sehr höflichen Bogen. Das kostet Euch zwei Stunden. Jedes Mal, wenn Ihr Euch umdreht, sieht das Mammut Euch noch nach.",
    "angriff": "Ihr zieht die Waffen. Das Mammut sieht erst Eure Klingen an und dann Euch, als wollte es fragen, ob Ihr Euch das gut überlegt habt. Dann senkt es die "
               "Stoßzähne.",
    "sieg": "Das Mammut geht in die Knie, und als es fällt, bebt der Boden. Danach ist es sehr still in der Steppe. Von dem Fleisch könnte ein ganzes Dorf überwintern; "
            "Ihr nehmt, was Ihr tragen könnt.",
    "flucht": "Ihr rennt, bis Euch die Lungen brennen. Das Mammut trabt noch ein Stück hinter Euch her, eher aus Prinzip, bleibt dann stehen und trompetet. Es "
              "klingt zufrieden.",
}


def mammut(d):
    e = d.ereignis("Mammut", "A121: Das Mammut auf dem Weg (Tierkunde)", wo="Abschnitte 31, 33 und 158, nach 70 % der Strecke, einmalig",
                   notiz="Tierkunde des Besten gelungen: vorbei, 15 AP; misslungen: Kampf, das Mammut beginnt. Umweg: zwei Stunden. Kampf gegen Gegnerart 52 "
                         "(3 × 3 Felder); Sieg: 20 Proviantpakete.")
    w = G.neue_tiere(e, C.flag(MAMMUT_MERKER, False))
    fest(e, MAMMUT_ROUTEN, 0.7) >> w
    m = e.mc("=dem Tier zeigen, dass Ihr harmlos seid?", "=einen weiten Bogen machen?", "=es angreifen?")
    e.kette(w.true >> e.setze(MAMMUT_MERKER), e.text(eigen=MAMMUT_TEXT["auftakt"]), e.text(eigen=MAMMUT_TEXT["frage"]), m)
    kunde = e.probe("skill", G.TIERKUNDE)
    m.o1 >> kunde
    i = kunde.id
    kunde.success >> e.text(eigen=MAMMUT_TEXT["gelungen"].format(held=kunde.held, Er="{hero:%s:Er}" % i, ihm="{hero:%s:ihm}" % i)) >> e.ap(15)
    m.o2 >> e.text(eigen=MAMMUT_TEXT["umweg"]) >> e.stunden(2)
    sieg = e.text(eigen=MAMMUT_TEXT["sieg"])
    sieg >> e.item(PROVIANT, MAMMUT_FLEISCH)
    flucht = e.text(eigen=MAMMUT_TEXT["flucht"])
    stuermt = G.gegnerkampf(e, MAMMUT_BRETT, MAMMUT, param=1)
    kunde.fail >> e.text(eigen=MAMMUT_TEXT["misslungen"].format(held=kunde.held)) >> stuermt
    kampf = G.gegnerkampf(e, MAMMUT_BRETT, MAMMUT)
    m.o3 >> e.text(eigen=MAMMUT_TEXT["angriff"]) >> kampf
    for k in (stuermt, kampf):
        k.won >> sieg
        k.fled >> flucht


WILDSCHWEIN = 205
WILDSCHWEIN_BRETT = 5        # RFIGHT01: Waldbrett (Waldschrate)
WILDSCHWEIN_ROUTEN = (34, 89, 201, 249)
WILDSCHWEIN_MERKER = "reise_wild_boars_met"
WILDSCHWEIN_FLEISCH = 12
WILDSCHWEIN_TEXT = {
    "auftakt": "Neben dem Weg sieht der Wald aus, als hätte ihn jemand umgegraben, der sehr wütend war. Dann hört Ihr es: ein Schmatzen und Grunzen, keine zwanzig "
               "Schritt entfernt. Drei Wildschweine wühlen unter einer Eiche nach Eicheln, und zwischen ihren Beinen wuselt ein halbes Dutzend gestreifter "
               "Frischlinge.",
    "frage": "Noch haben sie Euch nicht bemerkt. Wollt Ihr",
    "leise": "Ihr setzt Fuß vor Fuß, haltet den Atem an und tretet auf keinen einzigen Ast. Nur ein Frischling hebt den Kopf, sieht Euch an und niest. Dann widmet er "
             "sich wieder einer Eichel, die größer ist als sein Rüssel.",
    "ast": "Es ist ein kleiner Ast. {held} tritt trotzdem darauf. Es knackt, und das Schmatzen hört auf. Alle drei Köpfe fahren herum. Die Frischlinge verschwinden "
           "quiekend im Farn, und ihre Verwandtschaft nimmt Anlauf.",
    "jagd": "Ihr pirscht Euch gegen den Wind heran. Die Frischlinge riechen Euch zuerst und verschwinden im Farn. Die Großen bleiben. Sie halten Euch offenbar nicht für "
            "gefährlich, sondern für unverschämt.",
    "sieg": "Es wird still unter der Eiche. Heute Abend gibt es Braten, morgen Abend auch und übermorgen vermutlich ebenfalls.",
    "vertrieben": "Die Wildschweine haben genug und brechen krachend durchs Unterholz davon. Unter der Eiche bleiben ein zertrampelter Farn und sehr viele Eicheln zurück. "
                  "Ihr lasst sie liegen.",
    "flucht": "Ihr lauft, bis das Grunzen hinter Euch leiser wird. Wildschweine haben ein gutes Gedächtnis, sagt man. Ihr nehmt Euch vor, diese Eiche zu meiden.",
}


def wildschweine(d):
    e = d.ereignis("Wildschweine", "A121: Die Wildschweine unter der Eiche (Schleichen)", wo="Abschnitte 34, 89, 201 und 249, nach 30 % der Strecke, einmalig",
                   notiz="Schleichen des Schlechtesten gelungen: vorbei, 5 AP; misslungen: Kampf, die Tiere beginnen. Jagen: Kampf, die Helden beginnen (Kampfparameter 2). "
                         "Drei Wildschweine (205, zwei Felder); Sieg: 12 Proviantpakete, alle vertrieben: nichts.")
    w = G.neue_tiere(e, C.flag(WILDSCHWEIN_MERKER, False))
    fest(e, WILDSCHWEIN_ROUTEN, 0.3) >> w
    m = e.mc("=leise vorbeischleichen?", "=Jagd auf sie machen?")
    e.kette(w.true >> e.setze(WILDSCHWEIN_MERKER), e.text(eigen=WILDSCHWEIN_TEXT["auftakt"]), e.text(eigen=WILDSCHWEIN_TEXT["frage"]), m)
    leise = e.probe("skill", SCHLEICHEN, wer="worst")
    m.o1 >> leise
    leise.success >> e.text(eigen=WILDSCHWEIN_TEXT["leise"]) >> e.ap(5)
    sieg = e.text(eigen=WILDSCHWEIN_TEXT["sieg"])
    sieg >> e.item(PROVIANT, WILDSCHWEIN_FLEISCH)
    vertrieben = e.text(eigen=WILDSCHWEIN_TEXT["vertrieben"])
    flucht = e.text(eigen=WILDSCHWEIN_TEXT["flucht"])
    ueberrascht = G.gegnerkampf(e, WILDSCHWEIN_BRETT, *[WILDSCHWEIN] * 3, param=1)
    leise.fail >> e.text(eigen=WILDSCHWEIN_TEXT["ast"].format(held=leise.held)) >> ueberrascht
    jagd = G.gegnerkampf(e, WILDSCHWEIN_BRETT, *[WILDSCHWEIN] * 3, param=2)
    m.o2 >> e.text(eigen=WILDSCHWEIN_TEXT["jagd"]) >> jagd
    for k in (ueberrascht, jagd):
        k.won >> sieg
        k.port("driven_off") >> vertrieben
        k.fled >> flucht


# A121 (Nutzerwunsch 22.12.2026): die Haubenottern auf den warmen Steinen
OTTER = 208
OTTER_ROUTEN = (36, 79, 156)
OTTER_MERKER = "reise_hooded_vipers_met"
MUSIZIEREN = 47
TIERKUNDE = 30
INSTRUMENTE = (37, 46, 95)            # Harfe, Flöte, Laute
OTTER_TEXT = {
    "auftakt": "Neben dem Weg liegen flache Felsplatten, noch warm von der Sonne. Auf der größten steht ein herrenloser Rucksack. Darum herum liegen zwei Schlangen, armdick und sandbraun "
               "gebändert. Als Ihr näherkommt, richten sie sich auf und spreizen den Hals zu einem breiten Schild. Haubenottern! Damit ist auch geklärt, warum der Rucksack herrenlos ist.",
    "frage": "Wollt Ihr",
    "geangelt": "„Sie hören nicht, sie spüren nur Schritte“, flüstert {held}, legt sich flach auf den Bauch und schiebt einen langen Ast unter den Trageriemen. Die Ottern züngeln den Ast an, "
                "finden ihn langweilig und legen sich wieder hin. Der Rucksack gehört Euch.",
    "biss": "„Sie hören nicht, sie spüren nur Schritte“, flüstert {held} und macht einen Schritt.",
    "tanz": "{held} spielt eine langsame Weise und wiegt sich dabei hin und her. Die Ottern wiegen sich mit. Ob es an der Musik liegt oder am Wiegen, ist unter Gelehrten umstritten; "
            "Euch ist es gleich, denn währenddessen holt sich jemand den Rucksack. Beim letzten Ton rollen sich die Schlangen zusammen. Ihr geht, ohne auf Beifall zu warten.",
    "misston": "{held} spielt eine langsame Weise. Die Ottern hören bis zum dritten Takt zu. Dann äußern sie Kritik.",
    "angriff": "Zwei Schlangen gegen Euch alle: Das klingt nach einem guten Plan, bis die erste Otter schneller ist als der Plan. Immerhin habt Ihr angefangen.",
    "rucksack": "Im Rucksack findet Ihr einen Heiltrank, ein paar Münzen und Proviant. Der Vorbesitzer hat alles ordentlich verschnürt. Er hatte es offenbar nicht eilig, bis er es sehr eilig hatte.",
    "sieg": "Die Haubenottern rühren sich nicht mehr. Ihr stoßt sie zur Sicherheit noch zweimal mit dem Stiefel an. Dann nochmal.",
    "vertrieben": "Die Ottern haben genug und gleiten in eine Felsspalte. Den Rucksack lassen sie da.",
    "flucht": "Ihr macht, dass Ihr fortkommt. Zurück bleibt ein Rucksack, um den sich nun wieder zwei Schlangen legen. Der Nächste wird sich wundern.",
    "weiter": "Ihr schlagt einen Bogen um die Felsplatten. Die Ottern sehen Euch nach, bis Ihr außer Sicht seid. Der Rucksack auch, wie es scheint.",
}


def haubenottern(d):
    e = d.ereignis("Haubenottern", "A121: Die Haubenottern auf den Felsplatten (Tierkunde, Musizieren)", wo="Abschnitte 36, 79 und 156, nach 60 % der Strecke, einmalig",
                   notiz="Rucksack angeln: Tierkunde +2 des Besten, 15 AP; vorspielen (nur mit Harfe, Flöte oder Laute): Musizieren +3 des Besten, 20 AP; misslungen: Kampf, die Schlangen "
                         "beginnen. Angreifen: Kampf, die Helden beginnen (Kampfparameter 2). Zwei Haubenottern (208, zwei Felder, Giftbiss 1W6+1 LE). Im Rucksack: Heiltrank, "
                         "3 Dukaten 50 Heller, 3 Proviantpakete.")
    w = G.neue_tiere(e, C.flag(OTTER_MERKER, False))
    fest(e, OTTER_ROUTEN, 0.6) >> w
    instrument = e.wenn(*[C.item(i) for i in INSTRUMENTE], oder=True)
    e.kette(w.true >> e.setze(OTTER_MERKER), e.text(eigen=OTTER_TEXT["auftakt"]), e.text(eigen=OTTER_TEXT["frage"]), instrument)
    angeln, spielen, drauf, weiter = "=den Rucksack mit einem Ast angeln?", "=den Schlangen etwas vorspielen?", "=die Schlangen angreifen?", "=einen Bogen um sie machen?"
    mit = e.mc(angeln, drauf, weiter, spielen)
    ohne = e.mc(angeln, drauf, weiter)
    instrument.true >> mit
    instrument.false >> ohne
    rucksack = e.text(eigen=OTTER_TEXT["rucksack"])
    e.kette(rucksack, e.item(HEILTRANK), e.geld("+350"), e.item(PROVIANT, 3))
    ueberrascht = G.gegnerkampf(e, MAMMUT_BRETT, OTTER, OTTER, param=1)
    angriff = G.gegnerkampf(e, MAMMUT_BRETT, OTTER, OTTER, param=2)
    tier = e.probe("skill", TIERKUNDE, mod=2)
    tier.success >> e.text(eigen=OTTER_TEXT["geangelt"].format(held=tier.held)) >> e.ap(15) >> rucksack
    tier.fail >> e.text(eigen=OTTER_TEXT["biss"].format(held=tier.held)) >> ueberrascht
    lied = e.probe("skill", MUSIZIEREN, mod=3)
    lied.success >> e.text(eigen=OTTER_TEXT["tanz"].format(held=lied.held)) >> e.ap(20) >> rucksack
    lied.fail >> e.text(eigen=OTTER_TEXT["misston"].format(held=lied.held)) >> ueberrascht
    mit.o4 >> lied
    vorbei = e.text(eigen=OTTER_TEXT["weiter"])
    los = e.text(eigen=OTTER_TEXT["angriff"])
    los >> angriff
    for m in (mit, ohne):
        m.o1 >> tier
        m.o2 >> los
        m.o3 >> vorbei
    for k in (ueberrascht, angriff):
        k.won >> e.text(eigen=OTTER_TEXT["sieg"]) >> rucksack
        k.port("driven_off") >> e.text(eigen=OTTER_TEXT["vertrieben"]) >> rucksack
        k.fled >> e.text(eigen=OTTER_TEXT["flucht"])


# ====================================================================== Gargyl, Tatzelwurm und Bergtroll (A121)
# (Nutzerwunsch 22.12.2026; eigene Figuren, Gegnerarten 211, 212 und 214)
BERG_BRETT = 61              # FST126_1: offenes Bergbrett (Berglöwe)
EDELSTEINE = 250
SUPERHEILTRANK = 296

GARGYL = 211
GARGYL_ROUTEN = (104, 141, 187)
GARGYL_MERKER = "reise_gargyle_met"
GARGYL_TEXT = {
    "auftakt": "Über dem Weg steht die Ruine eines Zollturms. Das Dach fehlt, die Tür auch, aber auf der Mauerkrone hockt noch ein steinerner Wasserspeier: Fledermausflügel, Hörner und "
               "ein Gesicht, als hätte er gerade die Steuern erhöht. Unter ihm, halb im Schutt, steht eine eisenbeschlagene Truhe.\nIhr seht zur Truhe. Ihr seht wieder hinauf. Hatte der "
               "Wasserspeier den Kopf vorhin auch schon zu Euch gedreht?",
    "frage": "Seit Tagen hat es nicht geregnet. Trotzdem tropft es dem Wasserspeier vom Kinn. Wollt Ihr",
    "erkannt": "„Das ist kein Wasserspeier“, flüstert {held}, ohne die Lippen zu bewegen. „Das ist ein Gargyl. Solange ihn jemand ansieht, bleibt er Stein.“ Also seht Ihr ihn an. "
               "Reihum, immer zwei von Euch, und niemand blinzelt. Der Dritte räumt derweil die Truhe aus, der Vierte beschreibt laut, wo der Boden aufhört.\nRückwärts verlasst Ihr den Turm. Erst "
               "als Ihr hinter der nächsten Biegung seid, hört Ihr ihn schreien. Es klingt gekränkt.",
    "irrtum": "„Granit“, erklärt {held}. „Spätes Bosparanisches Reich, reine Zierde.“ Die Zierde breitet die Flügel aus.",
    "truhe": "Ihr zerrt die Truhe aus dem Schutt. Als der Deckel aufspringt, rieselt Euch von oben Steinstaub in den Nacken. Dann landet etwas Schweres hinter Euch, und es landet auf zwei Füßen.",
    "weiter": "Ihr geht weiter und dreht Euch noch dreimal um. Jedes Mal hockt der Wasserspeier auf der Mauerkrone. Jedes Mal hockt er ein kleines Stück weiter links.",
    "sieg": "Ein Riss läuft dem Gargyl quer über die Brust. Er sieht an sich hinunter, eher verwundert als wütend, und zerfällt zu Schutt. Für einen Zollturm war er ein ausgesprochen treuer Beamter.",
    "beute": "In der Truhe liegen die Zolleinnahmen von mindestens hundert Jahren: Münzen mit den Köpfen längst vergessener Kaiser und ein Beutel Edelsteine. Eine Quittung liegt auch dabei. Ihr lasst "
             "sie liegen.",
    "flucht": "Ihr rennt den Hang hinunter. Über Euch schlagen Flügel, zweimal, dreimal, dann hört es auf. Als Ihr zurückblickt, hockt er wieder auf seiner Mauer und ist aus Stein. Nur die Truhe "
              "steht jetzt zwischen seinen Füßen.",
}


def gargyl(d):
    e = d.ereignis("Gargyl", "A121: Der Wasserspeier auf dem Zollturm (Magiekunde)", wo="Abschnitte 104, 141 und 187, nach 60 % der Strecke, einmalig",
                   notiz="Magiekunde +3 des Besten: Beute ohne Kampf, 30 AP; misslungen: Kampf, der Gargyl beginnt. Die Truhe öffnen: Kampf, der Gargyl beginnt. Gegnerart 211 (ein Feld, RS 6, "
                         "Lebensraub 1W3). In der Truhe 2W6 + 6 Dukaten und Edelsteine.")
    w = G.neue_tiere(e, C.flag(GARGYL_MERKER, False))
    fest(e, GARGYL_ROUTEN, 0.6) >> w
    m = e.mc("=den Wasserspeier genauer betrachten?", "=die Truhe öffnen?", "=weitergehen?")
    e.kette(w.true >> e.setze(GARGYL_MERKER), e.text(eigen=GARGYL_TEXT["auftakt"]), e.text(eigen=GARGYL_TEXT["frage"]), m)
    beute = e.text(eigen=GARGYL_TEXT["beute"])
    e.kette(beute, e.geld("+(2W6+6)*100"), e.item(EDELSTEINE))
    kampf = G.gegnerkampf(e, BERG_BRETT, GARGYL, param=1)
    kunde = e.probe("skill", G.MAGIEKUNDE, mod=3)
    m.o1 >> kunde
    kunde.success >> e.text(eigen=GARGYL_TEXT["erkannt"].format(held=kunde.held)) >> e.ap(30) >> beute
    kunde.fail >> e.text(eigen=GARGYL_TEXT["irrtum"].format(held=kunde.held)) >> kampf
    m.o2 >> e.text(eigen=GARGYL_TEXT["truhe"]) >> kampf
    m.o3 >> e.text(eigen=GARGYL_TEXT["weiter"])
    kampf.won >> e.text(eigen=GARGYL_TEXT["sieg"]) >> beute
    kampf.fled >> e.text(eigen=GARGYL_TEXT["flucht"])


TATZELWURM = 212
TATZELWURM_ROUTEN = (101, 132, 183)
TATZELWURM_MERKER = "reise_tatzelwurm_met"
TATZELWURM_TEXT = {
    "auftakt": "Zuerst ist da der Geruch. Stellt Euch ein Fass Heringe vor, das jemand im Praiosmond vergessen hat, und in dem Fass einen Goblin. {held} wird grün im Gesicht.\nDann seht Ihr, woher er "
               "kommt. Vor einer Höhle liegt ein grüner Wurm in der Sonne, lang wie ein Heuwagen, mit sechs krummen Beinen und einer struppigen roten Mähne. Ein Tatzelwurm! Er schläft auf dem "
               "Rücken, und seine Beine zucken im Traum.",
    "frage": "Hinter ihm im Höhleneingang glitzert etwas. Wollt Ihr",
    "leise": "Ihr bindet Euch nasse Tücher vor das Gesicht. Es hilft ein wenig. Auf Zehenspitzen schleicht Ihr an sechs Beinen vorbei und füllt Euch in der Höhle die Taschen. Der Tatzelwurm schmatzt "
             "im Schlaf und wälzt sich auf Euren Rückweg. Ihr steigt einzeln über seinen Schwanz, und niemand holt Luft.",
    "niesen": "Es geht beinahe gut. Dann verrutscht {held} das Tuch. {Er} holt tief Luft, was ein Fehler ist, und würgt so laut, dass in der Höhle das Echo mitwürgt. Der Tatzelwurm öffnet ein Auge.",
    "angriff": "Ihr greift an, solange er schläft. Der Plan ist gut. Er übersieht nur, dass man dafür ganz nahe heran muss.",
    "umweg": "Ihr macht einen Bogen, einen sehr großen, gegen den Wind. Er kostet Euch zwei Stunden. Den Geruch nehmt Ihr trotzdem mit; er reist noch bis zum Abend in Euren Kleidern.",
    "sieg": "Der Tatzelwurm streckt alle sechs Beine von sich und rührt sich nicht mehr. Erstaunlicherweise riecht er jetzt schlimmer.",
    "vertrieben": "Der Tatzelwurm hat genug von Euch. Beleidigt zischend windet er sich in eine Felsspalte, die viel zu eng für ihn aussieht. Eine Weile schaut noch der Schwanz heraus, dann ist auch der fort.",
    "beute": "In der Höhle liegt, was Reisende so fallen lassen, wenn sie plötzlich rennen: Geldbeutel, ein Säckchen Edelsteine und eine Phiole mit dickem, rotem Trank. Die Phiole ist dicht verkorkt. "
             "Zum Glück.",
    "flucht": "Ihr rennt, bis Ihr wieder atmen könnt. Hinter Euch rollt sich der Tatzelwurm vor seiner Höhle zusammen. Verfolgen muss er niemanden: Sein Geruch läuft Euch noch eine ganze Meile nach.",
}


def tatzelwurm(d):
    e = d.ereignis("Tatzelwurm", "A121: Der Tatzelwurm vor der Höhle (Schleichen)", wo="Abschnitte 101, 132 und 183, nach 40 % der Strecke, einmalig",
                   notiz="Schleichen +2 des Schlechtesten: Beute ohne Kampf, 30 AP; misslungen: Kampf, der Tatzelwurm beginnt. Angreifen: die Helden beginnen (Kampfparameter 2). Umweg: zwei Stunden. "
                         "Gegnerart 212 (3 × 3 Felder; Gestank: AT und PA der Helden neben ihm −2). In der Höhle 3W6 + 5 Dukaten, Edelsteine und ein Superheiltrank.")
    w = G.neue_tiere(e, C.flag(TATZELWURM_MERKER, False))
    fest(e, TATZELWURM_ROUTEN, 0.4) >> w
    nase = e.held("random")
    m = e.mc("=an ihm vorbei in die Höhle schleichen?", "=ihn im Schlaf angreifen?", "=einen weiten Bogen machen?")
    e.kette(w.true >> e.setze(TATZELWURM_MERKER), nase, e.text(eigen=TATZELWURM_TEXT["auftakt"].format(held=nase.held)), e.text(eigen=TATZELWURM_TEXT["frage"]), m)
    beute = e.text(eigen=TATZELWURM_TEXT["beute"])
    e.kette(beute, e.geld("+(3W6+5)*100"), e.item(EDELSTEINE), e.item(SUPERHEILTRANK))
    leise = e.probe("skill", SCHLEICHEN, mod=2, wer="worst")
    m.o1 >> leise
    leise.success >> e.text(eigen=TATZELWURM_TEXT["leise"]) >> e.ap(30) >> beute
    wach = G.gegnerkampf(e, BERG_BRETT, TATZELWURM, param=1)
    leise.fail >> e.text(eigen=TATZELWURM_TEXT["niesen"].format(held=leise.held, Er="{hero:%s:Er}" % leise.id)) >> wach
    schlaf = G.gegnerkampf(e, BERG_BRETT, TATZELWURM, param=2)
    m.o2 >> e.text(eigen=TATZELWURM_TEXT["angriff"]) >> schlaf
    m.o3 >> e.text(eigen=TATZELWURM_TEXT["umweg"]) >> e.stunden(2)
    sieg, vertrieben, flucht = (e.text(eigen=TATZELWURM_TEXT[t]) for t in ("sieg", "vertrieben", "flucht"))
    sieg >> beute
    vertrieben >> beute
    for k in (wach, schlaf):
        k.won >> sieg
        k.port("driven_off") >> vertrieben
        k.fled >> flucht


BERGTROLL = 214
BERGTROLL_ROUTEN = (116, 142, 211)
BERGTROLL_MERKER = "reise_mountain_troll_met"
BERGTROLL_PROVIANT = 5
BERGTROLL_TEXT = {
    "auftakt": "Quer über den Pass zieht sich eine Mauer, die auf keiner Karte steht. Sie ist auch noch nicht fertig. Davor sitzt ein Troll, doppelt so groß wie jeder von Euch, und betrachtet mit "
               "zusammengekniffenen Augen einen Felsblock.\n„KRUMM“, stellt er fest. Er dreht den Block. „AUCH KRUMM.“ Dann sieht er Euch. „IHR DA. HIER BAUSTELLE.“",
    "echt": "{held} hat so etwas schon einmal erlebt, geht grinsend auf den Troll zu und steckt die Hand durch seinen Bauch. Jedenfalls ist das der Plan. Der Bauch ist warm, behaart und vollkommen echt. "
            "„KITZELT“, sagt der Troll.",
    "frage": "Der Troll legt den Kopf schief. Wollt Ihr",
    "gehoben": "{held} spuckt in die Hände und packt mit an. Gemeinsam wuchtet Ihr den Block auf die Mauer, der Troll auf der einen Seite, Ihr alle auf der anderen. Er tritt zurück, kneift ein Auge zu und "
               "strahlt. „GERADE!“\nVor lauter Freude hebt er ein Stück der Mauer heraus, damit Ihr hindurchkönnt. Danach sieht er das Loch an. Als Ihr geht, sucht er bereits nach einem passenden Stein.",
    "fallen": "{held} spuckt in die Hände und packt mit an. Der Block hebt sich, schwankt und fällt. Er fällt auf den Fuß des Trolls. Es wird sehr still auf dem Pass.",
    "essen": "Ihr breitet Euren Proviant aus. Der Troll isst das Brot, den Käse, das Dörrfleisch und das Tuch, in das es eingewickelt war. „GUT“, sagt er, „VOR ALLEM DAS LETZTE.“ Dann hebt er Euch "
             "einen nach dem anderen über die Mauer, sehr vorsichtig, wie rohe Eier.",
    "umkehr": "Ihr wünscht noch viel Erfolg und kehrt um. „MAUER HÄLT“, hört Ihr den Troll zufrieden brummen.",
    "angriff": "Ihr zieht die Waffen. Der Troll seufzt, steht auf, steht noch ein Stück weiter auf und greift nach dem Baumstamm, mit dem er bisher den Mörtel gerührt hat.",
    "sieg": "Der Troll setzt sich hin, lehnt sich an seine Mauer und rührt sich nicht mehr. Die Mauer hält. Ihr findet, dass sie eigentlich ganz gerade ist, aber jetzt ist niemand mehr da, dem Ihr das "
            "sagen könntet. In seinem Beutel liegen glänzende Steine, die ihm wohl zu schade zum Bauen waren.",
    "vertrieben": "„IHR SEID SCHLECHTE GÄSTE“, brüllt der Troll und humpelt den Hang hinauf. Von oben wirft er noch einen Stein nach Euch. Er verfehlt Euch, trifft die Mauer und reißt ein Loch hinein, gerade "
                  "groß genug zum Durchgehen.",
    "flucht": "Ihr rennt ein gutes Stück den Weg zurück. Der Troll folgt Euch nicht, er hat ja zu tun. Als es dunkel wird und er endlich schnarcht, klettert Ihr leise über seine Mauer.",
}


def bergtroll(d):
    e = d.ereignis("Bergtroll", "A121: Der Troll baut eine Mauer (Körperkraft, Proviant)", wo="Abschnitte 116, 142 und 211, auf halber Strecke, bis es gelöst ist",
                   notiz=f"Anpacken: KK-Probe +3 des Stärksten, 25 AP; misslungen: Kampf, der Troll beginnt. {BERGTROLL_PROVIANT} Proviantpakete: vorbei, 10 AP. Gegnerart 214 (ein Feld). Wer den Troll unter der "
                         "Brücke (eigen.Bruecke) kennt, hält auch diesen für ein Trugbild. Beute: Edelsteine. Umkehren: er baut weiter.")
    w = G.neue_tiere(e, C.flag(BERGTROLL_MERKER, False))
    fest(e, BERGTROLL_ROUTEN, 0.5) >> w
    kennt = e.wenn(C.flag(TROLL_MERKER))
    w.true >> e.text(eigen=BERGTROLL_TEXT["auftakt"]) >> kennt
    frage = e.text(eigen=BERGTROLL_TEXT["frage"])
    mutig = e.held("best", nach=("attribute", "courage"))
    kennt.true >> mutig >> e.text(eigen=BERGTROLL_TEXT["echt"].format(held=mutig.held)) >> frage
    kennt.false >> frage
    m = e.mc("=ihm mit dem Felsblock helfen?", ("=ihm etwas zu essen anbieten?", [C.item(PROVIANT, BERGTROLL_PROVIANT)]), "=ihn angreifen?", "=umkehren?")
    frage >> m
    stark = e.probe("attribute", "strength", mod=3)
    m.o1 >> e.setze(BERGTROLL_MERKER) >> stark
    stark.success >> e.text(eigen=BERGTROLL_TEXT["gehoben"].format(held=stark.held)) >> e.ap(25)
    fuss = G.gegnerkampf(e, BERG_BRETT, BERGTROLL, param=1)
    stark.fail >> e.text(eigen=BERGTROLL_TEXT["fallen"].format(held=stark.held)) >> fuss
    e.kette(m.o2 >> e.setze(BERGTROLL_MERKER), e.item_weg(PROVIANT, BERGTROLL_PROVIANT), e.text(eigen=BERGTROLL_TEXT["essen"]), e.ap(10))
    angriff = G.gegnerkampf(e, BERG_BRETT, BERGTROLL)
    e.kette(m.o3 >> e.setze(BERGTROLL_MERKER), e.text(eigen=BERGTROLL_TEXT["angriff"]), angriff)
    m.o4 >> e.text(eigen=BERGTROLL_TEXT["umkehr"]) >> e.umkehren()
    sieg, vertrieben, flucht = (e.text(eigen=BERGTROLL_TEXT[t]) for t in ("sieg", "vertrieben", "flucht"))
    sieg >> e.item(EDELSTEINE)
    for k in (fuss, angriff):
        k.won >> sieg
        k.port("driven_off") >> vertrieben
        k.fled >> flucht


def datei():
    d = Datei("reise_eigene", "static", kuerzel=KUERZEL, prefix="eigen", doku=DOKU)
    kamin(d)
    zwerg(d)
    kristallhoehle(d)
    bienenbaum(d)
    sterndeuter(d)
    verfolger(d)
    nordhag(d)
    orkboten(d)
    grenzstein(d)
    steg(d)
    toter(d)
    kutsche(d)
    karren(d)
    hundeschlitten(d)
    wirtshaus(d)
    troll(d)
    ringe(d)
    redering(d)
    menhir(d)
    mammut(d)
    haubenottern(d)
    wildschweine(d)
    gargyl(d)
    tatzelwurm(d)
    bergtroll(d)
    return d
