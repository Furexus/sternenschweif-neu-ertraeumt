"""Gemeinsame Ereignisse der Überlandreise (REISE_EREIGNISSE.md 3b) als Bausteine.

Im Original kehren diese Ereignisse mit Varianten wieder (Variante, Preise, Gegnerzahl)
und benutzen teils Texte des aufrufenden Blocks. Hier baut jede Funktion den
Teilgraphen direkt in das aufrufende Ereignis ein.

Rückgabe jeweils (eingang, offen): eingang = erster Knoten, offen = Liste von
Ausgängen, an denen das Ereignis weitergeht (leer = endet dort).
"""

from bau import C

PROVIANT = 45
SEIL = 121
SALAMANDERSTEIN = 279
KLIRREND = [15, 43, 54, 80, 82, 83, 278, 295]   # Liste bei A145
# Vereiste Stellen (Port-Ergänzung, Nutzerentscheidung 27.11.2026, Schalter A48: an = wie im Original, keine Eisflächen).
# Wer nicht über Eis gehen kann (Zauber Über Eis, Zustand ice_walk), legt eine Akrobatik-Probe ab; misslungen stürzt er.
EIS_SCHALTER = "no_ice_surfaces"
AKROBATIK = 9
# Sofort-Tode entschärfen (Forum E-20, Nutzerentscheidung 12.12.2026, Schalter A91): an = wie im Original (der Held
# stirbt), aus = schwerer Schaden, aber der Held überlebt (mindestens 1 LE bzw. was die Stelle sagt)
TOD_SCHALTER = "instant_deaths"


def sofort_tod(e):
    """Weiche für einen Sofort-Tod (A91): true = wie im Original, false = entschärft."""
    return e.wenn(C.regel(TOD_SCHALTER))


# Efferd-Wunder „Schutz zu Wasser“ (Zeitgeber des Tempels; Port: wirkt an allen Wasserstellen, R2)
EFFERD = "water_protection"


# Flug auf dem Hexenbesen (Nutzerwunsch 13.12.2026, Schalter A94): an Gruben, Furten, Wasserfeldern, Eis- und Geröllstrecken
# und Kletterstellen besteht eine Hexe mit Hexenbesen die Probe ohne Würfeln; ein Fenster sagt, dass sie hinüberfliegt.
BESEN_SCHALTER = "no_broom_flight"
HEXE = 7
HEXENBESEN = 140


def besen(p, wohin="hinüber"):
    """Probenknoten p (verdeckte oder offene Probe) für den Hexenbesen markieren: Hexen mit Besen bestehen ohne Würfeln
    (Feld auto_success, A94). wohin ergänzt den Text des Fensters („über die Grube“ …)."""
    p.d["auto_success"] = {"classes": [HEXE], "items": [HEXENBESEN], "rule": BESEN_SCHALTER}
    p.d["auto_success_text"] = f"{{hero:{p.id}}} schwingt sich auf {{hero:{p.id}:seinen}} Hexenbesen und fliegt {wohin}."
    return p


# Zusätzliche Talent- und Zauberproben (Nutzerentscheidung 14.12.2026, Schalter A97, docs/analyse/4_VORSCHLAEGE_ZAUBER.md):
# an = wie im Original, aus = mehr Inhalt
MEHR_SCHALTER = "no_extra_probes"

# Wurfhaken (24, Nutzerentscheidung 22.12.2026, A97): Mit einem Seil (121 oder Magierstab ab Stabzauber-Stufe 3) rettet er
# aus Fallgruben – halber Schaden, kein Zeitverlust, an der Grube B4-10 kein Tod. (Klettern +3: `Hero.carried_bonus`)
WURFHAKEN = 24
HAKEN_GRUPPE = ("Plötzlich gibt der Boden unter Euren Füßen nach! Geistesgegenwärtig schleudert {held} den Wurfhaken über den Rand "
                "der Grube. Er greift, und das Seil bremst Euren Sturz. Mit ein paar Schrammen zieht Ihr Euch wieder herauf.")


def wurfhaken(e):
    """Hat die Gruppe Wurfhaken und Seil (A97)? Liefert (Eingang, Ja-Ausgang, beide Nein-Ausgänge)."""
    haken = mehr_inhalt(e, C.item(WURFHAKEN))
    seil = e.wenn(C.item(121), C.wert("staff_level", "best", ">=", 3), oder=True)
    haken.true >> seil
    return haken, seil.true, (haken.false, seil.false)


def grubensturz(e, held, schaden, sonst):
    """Sturz der ganzen Gruppe in eine Fallgrube: mit Wurfhaken und Seil eigener Text und halber `schaden`, sonst → `sonst`.
    Liefert den Eingang."""
    ein, ja, nein = wurfhaken(e)
    ja >> e.text(eigen=HAKEN_GRUPPE.format(held=held.held)) >> e.le(f"-(({schaden}+1)/2)")
    for aus in nein:
        aus >> sonst
    return ein


KEIN_PLATZ = "Doch Euer Gepäck ist so voll, dass dafür kein Platz mehr bleibt. Schweren Herzens lasst Ihr das Stück zurück."


def fund(e, item_id, weiter=None, held=None, danach=None):
    """Einzelstück bekommen; ohne Platz im Gepäck ein Text statt eines stillen Verlusts. danach = nur mit dem Stück (Kette von
    Knoten), weiter = in beiden Fällen. Liefert den Eingang."""
    k = e.item(item_id, held=held)
    voll = e.text(eigen=KEIN_PLATZ)
    k.port("partial") >> voll
    ende = k
    for n in danach or ():
        ende >> n
        ende = n
    if weiter is not None:
        ende >> weiter
        voll >> weiter
    return k


def mehr_inhalt(e, *bedingungen):
    """Weiche für A97: true = zusätzlicher Inhalt (Schalter aus) und alle weiteren Bedingungen erfüllt."""
    return e.wenn(C.regel(MEHR_SCHALTER, False), *bedingungen)


# A121 (Nutzerwunsch 22.12.2026): Mammut, Spinnendämon, Morfu, Wildschwein, Riesenamöbe, Achaz-Krieger, Haubenotter, Rattenmeute
# und Gruftassel (Gegnerarten 52, 76, 204–210 in godot/combat/enemies/) mit eigenen Ereignissen; an = wie im Original, sie kommen nicht vor
NEUE_TIERE_SCHALTER = "no_new_monsters"


def neue_tiere(e, *bedingungen):
    """Weiche für A121: true = die neuen Gegner kommen vor und alle weiteren Bedingungen sind erfüllt."""
    return e.wenn(C.regel(NEUE_TIERE_SCHALTER, False), *bedingungen)


def gegnerkampf(e, brett, *arten, param=None):
    """Kampf auf dem Brett eines vorhandenen Kampfs gegen andere Gegnerarten (`replace_enemies`), je Art ein Gegner."""
    k = e.kampf(brett, param=param)
    k.d["replace_enemies"] = list(arten)
    return k


# Exposami (Nutzerentscheidung 15.12.2026, Schalter A98, docs/analyse/4_VORSCHLAEGE_ZAUBER.md Z-12): an = ohne Wirkung wie
# im Original, aus = einen Tag lang spürt die Gruppe lebende Wesen (Zeitgeber `exposami`, MagicDSA2) – Hinterhalte sind
# aufgedeckt und bringen 10 AP
EXPOSAMI_SCHALTER = "exposami_without_effect"
EXPOSAMI_ZEITGEBER = "exposami"
EXPOSAMI_AP = 10


def exposami_wirkt(e):
    """Weiche für A98: true = Exposami wirkt gerade (Schalter aus, Zeitgeber läuft)."""
    return e.wenn(C.regel(EXPOSAMI_SCHALTER, False), C.zeitgeber(EXPOSAMI_ZEITGEBER))


def hinterhalt_aufgedeckt(e, text):
    """A98: Exposami deckt einen Hinterhalt auf – Text, jeder Held 10 AP. Gibt (Weiche, Ende des aufgedeckten Zweigs)."""
    w = exposami_wirkt(e)
    ende = e.ap(EXPOSAMI_AP)
    w.true >> e.text(eigen=text) >> ende
    return w, ende


# A97 (Z-09): Sturmgebrüll in Ereignissen – 3 AE; wirkt er schon (Zeitgeber `storm_roar`, MagicDSA2), braucht es keinen
# neuen Spruch
STURMGEBRUELL = 85
STURMGEBRUELL_AE = 3
STURM_ZEITGEBER = "storm_roar"


def sturm_wirkt(e):
    """Weiche: Sturmgebrüll wirkt gerade (A97 modern, Zeitgeber läuft)."""
    return e.wenn(C.regel(MEHR_SCHALTER, False), C.zeitgeber(STURM_ZEITGEBER))


def zauber_kann(nummer, kosten=0):
    """Bedingung: jemand in der Gruppe kann den Zauber jetzt wirken (Engine spell_castable; mit kosten: hat dafür genug AE)."""
    return C.engine("spell_castable", nummer, kosten) if kosten else C.engine("spell_castable", nummer)


# Spruchnamen (wie im Spiel) für die Hinweise der Ereignisse
SPRUCH = {20: "Geister rufen", 59: "Nekropathia", 74: "In See und Fluss", 25: "Nihilatio", 26: "Solidirid", 29: "Motoricus", 30: "Spurlos", 37: "Tiere heilen",
          47: "Harmlos", 60: "Adler, Wolf", 75: "Visibili", 76: "Abvenenum", 77: "Aeolitus", 81: "Erstarre",
          85: "Sturmgebrüll", 4: "Illusionen zerstören", 14: "Respondami", 44: "Sensibar",
          2: "Destructibo", 10: "Große Verwirrung", 13: "Magischer Raub", 23: "Skelettarius", 42: "Odem Arcanum",
          45: "Chamaeleoni", 65: "Fingerfertigkeit steigern", 68: "Körperkraft steigern", 69: "Klugheit steigern",
          70: "Mut steigern", 78: "Brenne toter Stoff", 79: "Claudibus", 80: "Dunkelheit"}
ZU_WENIG_AE = "Für {spruch} braucht es hier {ae} AE – so viel Kraft hat niemand mehr, der den Zauber beherrscht."
ZU_WENIG_AE_HELD = "Für {spruch} braucht es hier {ae} AE – so viel Kraft hat {held} nicht mehr."
ZU_WENIG_KRAFT = "Für {spruch} fehlt jedem, der den Zauber beherrscht, die Kraft."
ZU_WENIG_KRAFT_HELD = "Für {spruch} fehlt {held} die Kraft."


def zauber(e, nummer, kosten=0, mod=0, ref=None):
    """Ein Held, der ihn kann, wirkt den Zauber wie aus dem Magie-Menü (Engine cast_spell; Probe, AE, bei mehreren Wahl).
    kosten > 0 (A97): das Ereignis gibt die Wirkung vor – Probe mit Zuschlag mod, feste Kosten, misslungen die Hälfte.
    ref: nur dieser Held zaubert (Tarnzauber wirken nur auf den Zaubernden). Liefert (Knoten, Weiche): Weiche.true =
    gelungen. Der Zaubernde ist der Held des Knotens ({hero:<Knoten>}, ref=Knoten)."""
    args = [nummer] + ([kosten, mod] if kosten or mod else [])
    k = e.engine("cast_spell", *args, ziel="ref" if ref is not None else "party", ref=ref)
    ok = e.wenn(C.engine("spell_succeeded", k.id))
    k >> ok
    return k, ok


def zauber_versuch(e, nummer, kosten, zurueck, mod=0, ref=None, vorher=None):
    """A97: Die Spruch-Antwort wurde gewählt. Hat niemand (bzw. ref) genug AE für die festen Kosten, sagt das Spiel es und
    es geht zurück (zurueck); sonst wirkt der Zauber (Probe mit mod, Kosten fest, misslungen die Hälfte). Liefert
    (Eingang, Knoten, Weiche): Weiche.true = gelungen; Weiche.false führt der Aufrufer weiter. vorher: Knoten (z. B. ein
    Text), der nach der AE-Prüfung vor dem Zaubern kommt."""
    if ref is None:
        genug = e.wenn(zauber_kann(nummer, kosten))
        hinweis = (ZU_WENIG_AE if kosten else ZU_WENIG_KRAFT).format(spruch=SPRUCH[nummer], ae=kosten)
    else:
        genug = e.wenn(C.engine("spell_known", nummer, kosten, ref.id))
        hinweis = (ZU_WENIG_AE_HELD if kosten else ZU_WENIG_KRAFT_HELD).format(spruch=SPRUCH[nummer], ae=kosten, held=ref.held)
    genug.false >> e.text(eigen=hinweis) >> zurueck
    k, ok = zauber(e, nummer, kosten, mod, ref)
    if vorher is not None:
        genug.true >> vorher >> k
    else:
        genug.true >> k
    return genug, k, ok


def zauber_ausgang(e, nummer, kosten, zurueck, mod=0, ref=None):
    """Wie `zauber_versuch`, unterscheidet aber misslungen und abgebrochen (→ zurueck). Liefert (Eingang, Knoten, Ausgang
    gelungen, Ausgang misslungen)."""
    ein, k, ok = zauber_versuch(e, nummer, kosten, zurueck, mod, ref)
    misslungen = e.wenn(C.engine("spell_failed", k.id))
    ok.false >> misslungen
    misslungen.false >> zurueck
    return ein, k, ok.true, misslungen.true


# A97 (EG-1 bis EG-5, Nutzerentscheidung 22.12.2026): Eigenschaftszauber im richtigen Augenblick, feste 7 AE. Der Spruch
# wirkt nur auf andere: Es zaubert der Beste außer dem Helden, dem geholfen wird
HEXENBLICK = 58
DUNKELHEIT = 80
DUNKELHEIT_AE = 3
BRENNE = 78
CLAUDIBUS = 79
CLAUDIBUS_AE = 7
ODEM = 42
ODEM_AE = 5
FF_STEIGERN, KK_STEIGERN, KL_STEIGERN, MU_STEIGERN = 65, 68, 69, 70
STEIGERN_AE = 7


def steigern_helfen(e, nummer, held, frage, misslungen, weiter, antwort="=Ja", nein="=Nein"):
    """Bietet einen Eigenschaftszauber auf den Helden `held` an, wenn ein anderer ihn mit 7 AE wirken kann. frage: Text
    mit {zauberer} und {held}. misslungen: Text ({zauberer}, {held}), danach weiter; ebenso ohne Zauberer oder bei Nein.
    Liefert (Eingang, Knoten des Zauberers, Ausgang gelungen)."""
    ein = mehr_inhalt(e, zauber_kann(nummer, STEIGERN_AE))
    ein.false >> weiter
    z = e.held("best", nach=("spell", nummer), ohne=held)
    ein.true >> z
    z.none >> weiter
    kann = e.wenn(C.engine("spell_known", nummer, STEIGERN_AE, z.id))
    z >> kann
    kann.false >> weiter
    t = e.text(eigen=frage.format(zauberer=z.held, held=held.held))
    m = e.mc(antwort, nein)
    kann.true >> t >> m
    m.o2 >> weiter
    start, _, gut, schlecht = zauber_ausgang(e, nummer, STEIGERN_AE, t, ref=z)
    m.o1 >> start
    schlecht >> e.text(eigen=misslungen.format(zauberer=z.held, held=held.held)) >> weiter
    return ein, z, gut


def zauber_option(text, nummer, ref=None):
    """Antwort einer Auswahl, die nur erscheint, wenn A97 an ist und jemand (bzw. der Held ref) den Zauber kann."""
    kann = C.engine("spell_known", nummer, 1, ref.id) if ref is not None else zauber_kann(nummer)
    return ("=" + text, [C.regel(MEHR_SCHALTER, False), kann])


# A97 (Z-07): Nihilatio (Schwerelosigkeit) – 15 AE, 20 AP einmalig je Stelle
NIHILATIO = 25
NIHILATIO_AE = 15
NIHILATIO_AP = 20


# A97 (Z-01): Motoricus – Hebel (4 AE) und bekannte Fallen (8 AE) aus der Entfernung; 5 AP je Hebel (einmalig),
# 10 AP je entschärfter Falle (höchstens fünfmal, Zähler)
MOTORICUS = 29
HEBEL_AE = 4
FALLE_AE = 8
HEBEL_AP = 5
FALLE_AP = 10
FALLEN_ZAEHLER = "game_motoricus_traps_disarmed"
FALLEN_HOECHSTENS = 5
HEBEL_FRAGE = "Wie wollt Ihr den Hebel umlegen?"
HEBEL_HAND = "Den Hebel von Hand umlegen"
HEBEL_OPTION = "Mit Motoricus aus der Entfernung umlegen"
HEBEL_ERFOLG = ("{held} streckt die Hand nach dem Hebel aus, ohne ihn zu berühren. Wie von unsichtbarer Hand gepackt, ruckt "
                "er herum und rastet mit einem dumpfen Klacken ein.")
FALLE_OPTION = "Mit Motoricus aus der Entfernung auslösen"


def motoricus_hebel(e, von_hand, merker):
    """A97 (Z-01): Bevor ein Hebel umgelegt wird – kann jemand Motoricus, fragt das Spiel: von Hand oder aus der
    Entfernung (4 AE; zu wenig AE → Hinweis, zurück zur Frage; misslungen → zurück). Von Hand → von_hand; gelungen → Text,
    einmalig 5 AP für den Zaubernden (merker), dann der Ausgang (der Aufrufer schließt dort an, was das Umlegen bewirkt).
    Liefert (Eingang, Ausgang nach dem Zauber)."""
    w = mehr_inhalt(e, zauber_kann(MOTORICUS))
    w.false >> von_hand
    t = e.text(eigen=HEBEL_FRAGE)
    m = e.mc("=" + HEBEL_HAND, "=" + HEBEL_OPTION)
    w.true >> t >> m
    m.o1 >> von_hand
    ein, k, ok = zauber_versuch(e, MOTORICUS, HEBEL_AE, t)
    m.o2 >> ein
    ok.false >> t
    erfolg = e.text(eigen=HEBEL_ERFOLG.format(held="{hero:%s}" % k.id))
    ok.true >> erfolg
    ap_ein, ap_aus = einmal_ap(e, merker, HEBEL_AP, ref=k)
    erfolg >> ap_ein
    return w, ap_aus


def motoricus_falle(e, weiter, frage, erfolg, bekannt=()):
    """A97 (Z-01): Eine Falle, von der die Gruppe weiß (Bedingungen bekannt), mit Motoricus aus der Entfernung auslösen
    (8 AE). Frage → „Mit Motoricus aus der Entfernung auslösen“ / „Weitergehen“ (→ weiter). Gelungen → Text erfolg
    ({held} = Zaubernder), 10 AP für den Zaubernden (höchstens fünf Fallen), Ausgang: der Aufrufer entschärft die Falle.
    Liefert (Eingang, Ausgang nach dem Zauber)."""
    w = mehr_inhalt(e, zauber_kann(MOTORICUS), *bekannt)
    w.false >> weiter
    t = e.text(eigen=frage)
    m = e.mc("=" + FALLE_OPTION, "=Weitergehen")
    w.true >> t >> m
    m.o2 >> weiter
    ein, k, ok = zauber_versuch(e, MOTORICUS, FALLE_AE, t)
    m.o1 >> ein
    ok.false >> t
    text = e.text(eigen=erfolg.format(held="{hero:%s}" % k.id))
    ok.true >> text
    lohn = e.wenn(C.zaehler(FALLEN_ZAEHLER, "<", FALLEN_HOECHSTENS))
    text >> lohn
    aus = e.notiz("Falle entschärft")
    e.kette(lohn.true >> e.ap(FALLE_AP, ziel="ref", ref=k), e.zaehler(FALLEN_ZAEHLER, 1), aus)
    lohn.false >> aus
    return w, aus


# A97 (Z-05/Z-15): Nekropathia (11 AE) – nur dieser Spruch spricht mit den Toten (Geister rufen erreicht nur rastlose
# Seelen); gelungen antwortet die Seele (20 AP für den Zaubernden), misslungen ist sie zornig:
# Totenangst aller Helden, wer ihr unterliegt, MU −2 für eine Stunde
NEKROPATHIA = 59
NEKROPATHIA_AE = 11
NEKROPATHIA_AP = 20
GEIST_ZORNIG = ("Ein eisiger Wind fährt auf, die Fackeln flackern, und aus dem Nichts gellt ein Schrei, der Euch das Blut in "
                "den Adern gefrieren lässt. Was {held} gerufen hat, ist gekommen – doch es ist nicht gewillt zu reden. Zornig "
                "fährt der Geist durch Euch hindurch und ist verschwunden.")


def tote_befragen(e, zurueck, erfolg, merker):
    """A97 (Z-05): Die Antwort „Nekropathia“ wurde gewählt: genug AE? sonst Hinweis, zurück. Gelungen → Text erfolg
    (Liste von Texten, {held} = Zaubernder), merker := 1, 20 AP für den Zaubernden, Ausgang; misslungen → der Geist ist
    zornig (Totenangst aller Helden, wer unterliegt: MU −2 für eine Stunde), merker := 1, Ausgang zornig.
    Liefert (Eingang, Knoten des Zaubers, Ausgang gelungen, Ausgang zornig)."""
    ein, k, ok = zauber_versuch(e, NEKROPATHIA, NEKROPATHIA_AE, zurueck)
    held = "{hero:%s}" % k.id
    texte = [e.text(eigen=t.format(held=held)) for t in (erfolg if isinstance(erfolg, (list, tuple)) else [erfolg])]
    ok.true >> texte[0]
    gut = e.kette(*texte, e.setze(merker), e.ap(NEKROPATHIA_AP, ziel="ref", ref=k))
    zornig = e.wenn(C.engine("spell_failed", k.id))
    ok.false >> zornig
    zornig.false >> zurueck   # abgebrochen
    jeder = e.jeder()
    e.kette(zornig.true >> e.text(eigen=GEIST_ZORNIG.format(held=held)), e.setze(merker), jeder)
    angst = e.probe("negative", "necrophobia", wer="ref", ref=jeder)
    jeder.each >> angst
    angst.port("succumb") >> e.wert_aendern("attribute", "courage", "-2", ziel="ref", ref=jeder, dauer=1)
    return ein, k, gut, jeder.after


# A97 (Z-05, Nutzerentscheidung 15.12.2026): Geister rufen – rastlose Seelen im Sumpf des Vergessens, in Gashok und in den
# Blutzinnen. Aus dem Zaubermenü wirkt der Spruch überall auf der Karte (MagicDSA2 startet das Geisterereignis); in einigen
# Ereignissen steht er als eigene Antwort (11 AE wie der Spruch). Jeder Geist erscheint nur einmal.
GEISTER_RUFEN = 20
GEISTER_RUFEN_AE = 11
GEIST_SCHWEIGT = ("{held} spricht die Formel und lauscht. Ein kalter Hauch streicht vorüber, ein Wispern, kaum mehr als "
                  "das Rascheln von Laub – dann ist es still. Was immer hier umgeht, hat sich Euch nicht gezeigt.")


def geist_rufen(e, zurueck, ziel_eid):
    """A97 (Z-05): Die Antwort „Geister rufen“ wurde gewählt: genug AE? sonst Hinweis, zurück (zurueck). Gelungen → Sprung
    ins Geisterereignis ziel_eid dieser Datei; misslungen → der Geist zeigt sich nicht; abgebrochen → zurück.
    Liefert den Eingang."""
    ein, k, ok = zauber_versuch(e, GEISTER_RUFEN, GEISTER_RUFEN_AE, zurueck)
    ok.true >> e.sprung(ziel_eid)
    still = e.wenn(C.engine("spell_failed", k.id))
    ok.false >> still
    still.true >> e.text(eigen=GEIST_SCHWEIGT.format(held="{hero:%s}" % k.id))
    still.false >> zurueck
    return ein


# A97 (Z-14, Nutzerentscheidung 15.12.2026): Respondami erzwingt wahre Antworten auf Ja-/Nein-Fragen; Sensibar zeigt nur
# Gefühle – was sie bedeuten, muss die Gruppe selbst herausfinden (Probe auf Menschenkenntnis oder Lügen des Besten).
# Beide 5 AE wie der Spruch; jede Stelle einmal (Merker), AP für den Zaubernden bzw. den, der die Probe ablegt.
# A97 (Z-13): Illusionen zerstören außerhalb des Kampfs – feste 5 AE (im Kampf mindestens 5), Zeitgeber der Illusionswände
ILLUSION = 4
ILLUSION_AE = 5
ILLUSION_ZEITGEBER = "illusion_bane"
RESPONDAMI = 14
SENSIBAR = 44
WAHRHEIT_AE = 5
BEKEHREN = 19
BETOEREN = 20
GASSENWISSEN = 22
LUEGEN = 23
MENSCHENKENNTNIS = 24
SCHAETZEN = 25
MAGIEKUNDE = 39
TANZEN = 16
VERSTECKEN = 17
ZECHEN = 18
FALSCHSPIELEN = 43
MUSIZIEREN = 47
TASCHENDIEB = 49
KLETTERN = 10
FAEHRTENSUCHEN = 26
ORIENTIERUNG = 28
GEOGRAPHIE = 34
KLETTERHAKEN = 40
# A97 (T-25): die Spuren beim Rauch am Horizont (A51) verraten die nächste Orkpatrouille
ORKS_AUSWEICHEN = "reise_next_orc_patrol_evaded"
ORKS_AUSGEWICHEN = ("Ihr erkennt die Spuren wieder, die Ihr beim Rauch am Horizont gelesen habt: Hier zieht gleich eine "
                    "Orkpatrouille vorbei. Rechtzeitig schlagt Ihr Euch in die Büsche und lasst die Orks vorüberziehen.")
RESPONDAMI_WIRKT = "{held} spricht die Formel und fixiert {ziel} mit festem Blick. Wer jetzt gefragt wird, kann nicht lügen."
RESPONDAMI_FRAGE = "{frage}\n\n{antwort}"
RESPONDAMI_WIDERSTEHT = "{held} spricht die Formel, doch {ziel} hält dem Blick stand. Der Zauber ist verpufft."
SENSIBAR_WIRKT = "{held} spricht die Formel und öffnet sich den Gefühlen von {ziel}. {gefuehl}"
SENSIBAR_WIDERSTEHT = "{held} spricht die Formel, doch die Gefühle von {ziel} bleiben verschlossen."
SENSIBAR_RAETSEL = "Was diese Gefühle bedeuten, könnt Ihr Euch nicht recht zusammenreimen."


def respondami(e, zurueck, ziel, fragen, merker, ap, tagebuch=None):
    """A97 (Z-14): Antwort „Respondami“ gewählt. Gelungen: je Frage ein Text („Frage“ und wahre Antwort), merker := 1,
    Tagebuch (eigener Text oder None), ap AP für den Zaubernden, dann zurueck. Misslungen: ziel widersteht (merker bleibt,
    ein neuer Versuch geht), abgebrochen: zurueck. Liefert den Eingang."""
    ein, k, ok = zauber_versuch(e, RESPONDAMI, WAHRHEIT_AE, zurueck)
    held = "{hero:%s}" % k.id
    texte = [e.text(eigen=RESPONDAMI_WIRKT.format(held=held, ziel=ziel))]
    texte += [e.text(eigen=RESPONDAMI_FRAGE.format(frage=f, antwort=a)) for f, a in fragen]
    ok.true >> texte[0]
    kette = texte + [e.setze(merker)]
    if tagebuch:
        kette.append(e.tagebuch(eigen=tagebuch))
    kette += [e.ap(ap, ziel="ref", ref=k), zurueck]
    e.kette(*kette)
    fehl = e.wenn(C.engine("spell_failed", k.id))
    ok.false >> fehl
    fehl.true >> e.text(eigen=RESPONDAMI_WIDERSTEHT.format(held=held, ziel=ziel)) >> zurueck
    fehl.false >> zurueck
    return ein


def sensibar(e, zurueck, ziel, gefuehl, deutung, merker, ap, talent=MENSCHENKENNTNIS, mod=0, tagebuch=None, danach=()):
    """A97 (Z-14): Antwort „Sensibar“ gewählt. Gelungen: Text mit den Gefühlen, dann eine Probe des Besten auf talent
    (Menschenkenntnis bzw. Lügen) mit mod; gelungen Text deutung ({held} = wer die Probe ablegt), Tagebuch, Knoten danach,
    ap AP für ihn; misslungen SENSIBAR_RAETSEL. In beiden Fällen merker := 1 (einmal), dann zurueck. Misslungener Spruch:
    ziel bleibt verschlossen (neuer Versuch möglich). Liefert den Eingang."""
    ein, k, ok = zauber_versuch(e, SENSIBAR, WAHRHEIT_AE, zurueck)
    held = "{hero:%s}" % k.id
    t = e.text(eigen=SENSIBAR_WIRKT.format(held=held, ziel=ziel, gefuehl=gefuehl))
    p = e.probe("skill", talent, mod=mod, wer="best")
    e.kette(ok.true >> t, e.setze(merker), p)
    kette = [e.text(eigen=deutung.format(held=p.held))]
    if tagebuch:
        kette.append(e.tagebuch(eigen=tagebuch))
    kette += list(danach) + [e.ap(ap, ziel="ref", ref=p), zurueck]
    p.success >> kette[0]
    e.kette(*kette)
    p.fail >> e.text(eigen=SENSIBAR_RAETSEL) >> zurueck
    fehl = e.wenn(C.engine("spell_failed", k.id))
    ok.false >> fehl
    fehl.true >> e.text(eigen=SENSIBAR_WIDERSTEHT.format(held=held, ziel=ziel)) >> zurueck
    fehl.false >> zurueck
    return ein


def wahrheit_optionen(resp_merker=None, sens_merker=None, resp_text="{ziel} mit Respondami befragen?",
                      sens_text="mit Sensibar die Gefühle von {ziel} erkunden?", ziel=""):
    """Antworten für eine Auswahl (A97 modern, jemand kann den Spruch, Stelle noch offen): Liste der Optionen."""
    opt = []
    if resp_merker:
        opt.append(("=" + resp_text.format(ziel=ziel), [C.regel(MEHR_SCHALTER, False), zauber_kann(RESPONDAMI), C.flag(resp_merker, False)]))
    if sens_merker:
        opt.append(("=" + sens_text.format(ziel=ziel), [C.regel(MEHR_SCHALTER, False), zauber_kann(SENSIBAR), C.flag(sens_merker, False)]))
    return opt


def wahrheit_einschub(e, frage, weiter_text, ziel, resp=None, sens=None):
    """A97 (Z-14): Einschub vor einem Gespräch oder einer Szene: Gibt es etwas zu zaubern (A97 modern, jemand kann
    Respondami bzw. Sensibar, die Stelle ist offen), fragt frage (endet mit „Wollt Ihr“) nach weiter_text / Respondami /
    Sensibar; nach dem Zauber zurück zur Frage. resp = dict(fragen, merker, ap[, tagebuch]), sens = dict(gefuehl, deutung,
    merker, ap[, talent, mod, tagebuch, danach]). Liefert (Eingang, [Ausgänge weiter])."""
    kann = [zauber_kann(n) for n, d in ((RESPONDAMI, resp), (SENSIBAR, sens)) if d]
    offen = [C.flag(d["merker"], False) for d in (resp, sens) if d]
    w = e.wenn(C.regel(MEHR_SCHALTER, False))
    w2 = e.wenn(*kann, oder=True)
    w3 = e.wenn(*offen, oder=True)
    w.true >> w2
    w2.true >> w3
    t = e.text(eigen=frage)
    m = e.mc("=" + weiter_text, *wahrheit_optionen(resp and resp["merker"], sens and sens["merker"], ziel=ziel))
    w3.true >> t >> m
    i = 2
    if resp:
        m.port(f"o{i}") >> respondami(e, t, ziel, resp["fragen"], resp["merker"], resp["ap"], resp.get("tagebuch"))
        i += 1
    if sens:
        m.port(f"o{i}") >> sensibar(e, t, ziel, sens["gefuehl"], sens["deutung"], sens["merker"], sens["ap"],
                                     sens.get("talent", MENSCHENKENNTNIS), sens.get("mod", 0), sens.get("tagebuch"),
                                     sens.get("danach", ()))
    return w, [w.false, w2.false, w3.false, m.port("o1")]


# A97 (Z-19): Tauchstellen – Schwimmen +10 des gewählten Helden; zu tief → In See und Fluss (7 AE: ein Taucher, fünf
# Minuten); Beute und 25 AP für den, der sie heraufholt (einmal je Stelle)
SEE_UND_FLUSS = 74
SEE_UND_FLUSS_AE = 7
TAUCHEN_AP = 25
SCHWIMMEN = 14
TAUCHEN_ZU_TIEF = ("Prustend taucht {held} wieder auf und schnappt nach Luft. <Zu tief! Ich sehe es da unten liegen, aber "
                   "so lange kann ich die Luft nicht anhalten.>")
TAUCHEN_ZAUBER = ("{held} spricht die Formel, und ein seltsames Gefühl breitet sich in der Brust aus, als wäre Wasser "
                  "nichts anderes als dichtere Luft. Ohne Hast gleitet {held} in die Tiefe, atmet ruhig das kalte Wasser "
                  "und kehrt nach wenigen Minuten mit dem Fund zurück.")
TAUCHEN_GLUECK = "Mit kräftigen Zügen taucht {held} hinab und kommt mit letzter Luft und dem Fund wieder herauf."


def tauchstelle(e, grund, merker, beute, weiter, mod=10, ap=TAUCHEN_AP, verletzt=None):
    """A97 (Z-19): Text grund (endet mit „Wollt Ihr“), dann „hinabtauchen?“ / „weiterziehen?“ (→ weiter). Tauchen: ein
    gewählter Held legt Schwimmen +10 ab; gelungen holt er den Fund, sonst ist es zu tief, und wer In See und Fluss kann,
    taucht mit dem Spruch (7 AE). beute(e, ref) liefert (Eingang, Ausgang) der Fundknoten. Liefert den Eingang;
    nach dem Fund geht es nach weiter. mod = Erschwernis, ap = AP des Tauchers; verletzt = Text beim Misslingen statt
    „zu tief“ ({held}, {hero_ihn}): 1W6 SP und der Proviant des Tauchers verdirbt (T-24)."""
    w = mehr_inhalt(e, C.flag(merker, False))
    w.false >> weiter
    t = e.text(eigen=grund)
    m = e.mc("=hinabtauchen?", "=weiterziehen?")
    w.true >> t >> m
    m.o2 >> weiter
    h = e.held("choose")
    m.o1 >> h
    h.port("none") >> t
    p = e.probe("skill", SCHWIMMEN, mod=mod, wer="ref", ref=h)
    h >> p
    ein, aus = beute(e, h)
    e.kette(p.success >> e.text(eigen=TAUCHEN_GLUECK.format(held=h.held)), ein)
    e.kette(aus, e.setze(merker), e.ap(ap, ziel="ref", ref=h), weiter)
    kann = e.wenn(zauber_kann(SEE_UND_FLUSS))
    if verletzt is None:
        e.kette(p.fail, e.text(eigen=TAUCHEN_ZU_TIEF.format(held=h.held)), kann)
    else:
        nass = e.item_weg(PROVIANT, "all", held=h)
        e.kette(p.fail, e.text(eigen=verletzt.format(held=h.held, hero_ihn=_p(h, "ihn"))), e.le("-1W6", ziel="ref", ref=h), nass)
        nass >> kann
        nass.not_found >> kann
    kann.false >> weiter
    frage = e.text(eigen="Wollt Ihr es mit Zauberei versuchen?")
    m2 = e.mc("=mit In See und Fluss hinabtauchen?", "=aufgeben?")
    kann.true >> frage >> m2
    m2.o2 >> weiter
    ein, k, ok = zauber_versuch(e, SEE_UND_FLUSS, SEE_UND_FLUSS_AE, frage)
    m2.o1 >> ein
    ok.false >> frage
    b_ein, b_aus = beute(e, k)
    e.kette(ok.true >> e.text(eigen=TAUCHEN_ZAUBER.format(held="{hero:%s}" % k.id)), b_ein)
    e.kette(b_aus, e.setze(merker), e.ap(ap, ziel="ref", ref=k), weiter)
    return w


def einmal_ap(e, merker, ap, ref=None):
    """AP nur beim ersten Mal (Merker); ref = Knoten, dessen Held sie bekommt (sonst jeder). Liefert (Eingang, Ausgang)."""
    w = e.wenn(C.flag(merker, False))
    aus = e.notiz("weiter")
    a = e.ap(ap, ziel="ref" if ref is not None else "party", ref=ref)
    w.true >> a >> e.setze(merker) >> aus
    w.false >> aus
    return w, aus


def _p(h, form):
    return f"{{hero:{h.id}:{form}}}"


def eis_held(e, h, mod, sicher, gelungen, gestuerzt, schaden="1W6"):
    """Ein Held (Knoten h) über eine vereiste Stelle: mit Über Eis sicher, sonst Akrobatik (mod); misslungen ein Sturz
    (schaden LE, mindestens 1 LE bleibt). Texte als Funktionen f(held, pronomen). Liefert (Eingang, Ausgänge)."""
    w = e.wenn(C.zustand("ice_walk", wer="ref", ref=h.id))
    t_s = e.text(eigen=sicher(h.held, lambda f: _p(h, f)))
    w.true >> t_s
    p = besen(e.probe("skill", AKROBATIK, mod=mod, wer="ref", ref=h), "über das Eis")
    w.false >> p
    t_g = e.text(eigen=gelungen(h.held, lambda f: _p(h, f)))
    p.success >> t_g
    geflogen = e.notiz("auf dem Hexenbesen über das Eis (A94)")
    p.auto >> geflogen
    t_f = e.text(eigen=gestuerzt(h.held, lambda f: _p(h, f)))
    s = e.le(f"-({schaden})", ziel="ref", ref=h, grenze=1)
    p.fail >> t_f >> s
    return w, [t_s, t_g, s, geflogen]


def eis_gruppe(e, mod, einleitung, sicher_alle, gelungen, gestuerzt, schaden="1W6"):
    """Alle verfügbaren Helden über eine vereiste Stelle: Haben alle Über Eis, nur ein Text; sonst die Einleitung und je
    Held ohne Über Eis eine Akrobatik-Probe (mod), misslungen ein Sturz. Liefert (Eingang, Ausgang)."""
    alle = e.wenn(C.zustand("ice_walk", wer="all"))
    t = e.text(eigen=sicher_alle)
    alle.true >> t
    ein = e.text(eigen=einleitung)
    alle.false >> ein
    j = e.jeder(ohne_zustand="ice_walk")
    ein >> j
    p = besen(e.probe("skill", AKROBATIK, mod=mod, wer="ref", ref=j), "über das Eis")
    j.each >> p
    p.auto >> e.notiz("auf dem Hexenbesen über das Eis (A94)")
    p.success >> e.text(eigen=gelungen(j.held, lambda f: _p(j, f)))
    p.fail >> e.text(eigen=gestuerzt(j.held, lambda f: _p(j, f))) >> e.le(f"-({schaden})", ziel="ref", ref=j, grenze=1)
    aus = e.notiz("weiter")
    t >> aus
    j.after >> aus
    return alle, aus


def dumpf(e, h, chance):
    """Dumpfschädel nach einem unfreiwilligen Bad – nicht unter Efferds Schutz zu Wasser (Port, R2). Liefert (Eingang, Ausgang)."""
    w = e.wenn(C.zeitgeber(EFFERD, laeuft=False))
    z = e.zustand("numbskull", ziel="ref", ref=h, chance=chance)
    j = e.notiz("weiter")
    w.true >> z >> j
    w.false >> j
    return w, j


def raus(*knoten):
    """Ausgänge 'out' der Knoten (zum Weiterverbinden)."""
    return [k.port("out") for k in knoten]


# Minuten bis zum nächsten Morgen um 8 Uhr (F153); um Punkt 8 Uhr 0
BIS_ACHT_UHR = "(1920 - now_minutes % 1440) % 1440"


def nachtlager(e, zweimal=False):
    """Nachtlager: jeder lebende Held Hunger und Durst −90, dann ist es 8 Uhr morgens. zweimal: Hunger und Durst am
    Morgen noch einmal −90 (verschütteter Weg)."""
    t = e.text("A133")
    knoten = [t, e.wirkung("hunger", -90), e.wirkung("thirst", -90), e.minuten(BIS_ACHT_UHR)]
    if zweimal:
        knoten += [e.wirkung("hunger", -90), e.wirkung("thirst", -90)]
    e.kette(*knoten)
    return t, knoten[-1]


# A97 (Z-11): Spurlos (3 Tage) – Verfolger finden die Gruppe nicht; je verhindertem Kampf 10 AP für jeden Helden
SPURLOS_AP = 10
SPURLOS_BUETTEL = ("Von einer Anhöhe aus seht Ihr sie: eine Rotte Büttel, die Hunde an kurzen Leinen, die Köpfe zum Boden "
                   "gesenkt. Am Wegrand bleiben sie stehen, die Hunde winseln und drehen sich im Kreis – Eure Spur ist "
                   "einfach verschwunden. Nach langem Hin und Her ziehen die Büttel fluchend in die falsche Richtung weiter.")
SPURLOS_GEBIRGE = ("Hinter Euch klirren Waffen zwischen den Felsen, und eine raue Stimme treibt die Verfolger an. Doch wo Ihr "
                   "gegangen seid, ist kein Stein verrückt, kein Abdruck im Staub. Ratlos verteilen sich die Männer über den "
                   "Hang, und bald verhallen ihre Rufe in einem anderen Tal.")


def spurlos(e, text):
    """A97 (Z-11): Weiche vor einem Verfolgungskampf – wirkt Spurlos (Zeitgeber, MagicDSA2), gibt es statt des Kampfs den
    Text und 10 AP für jeden Helden. Liefert (Weiche, Ausgang): Weiche.false führt der Aufrufer zum Kampf."""
    w = mehr_inhalt(e, C.engine("trackless"))
    aus = e.ap(SPURLOS_AP)
    w.true >> e.text(eigen=text) >> aus
    return w, aus


def patrouille(e, variante):
    """G-Patrouille: Büttel aus Gashok bzw. Garde; Variante 1–4 wählt den Kampf."""
    kampf_nr = {1: 27, 2: 30, 3: 31, 4: 43}[variante]
    a = e.wenn(C.flag("game_murder_pursuit_days"), C.zaehler("game_bailiff_patrol_count", "<=", 4))
    # a) Büttel; A97 (Z-11): Spurlos – die Büttel verlieren die Spur
    sp, sp_aus = spurlos(e, SPURLOS_BUETTEL)
    a.true >> sp
    a1 = e.setze("game_patrol_defeated", False)
    a2 = e.zaehler("game_bailiff_patrol_count", 1)
    wenig_ap = e.wenn(C.wert("ap", "sum", "<", 25))
    z4 = e.zaehler("tmp_buettel", 4, op="set")
    z8 = e.zaehler("tmp_buettel", 8, op="set")
    sp.false >> a1 >> a2 >> wenig_ap
    wenig_ap.true >> z4
    wenig_ap.false >> z8
    t = e.text("A72", args=["{calc:tmp_buettel}"], bild=("FEAT80.NVF", 9))
    z4 >> t
    z8 >> t
    m = e.mc("A73", "A74", "A75")
    t >> m
    m.o1 >> e.umkehren()
    k = e.kampf(kampf_nr, anzahl="tmp_buettel", taktik=True)     # A97 (S-06): Kriegskunst
    m.o2 >> k
    gewonnen = e.setze("game_patrol_defeated", True)
    k.won >> gewonnen
    festnahme_t = e.text("A76")
    m.o3 >> festnahme_t
    festnahme(e, festnahme_t)
    # b) Garde
    b = e.wenn(C.flag("game_document_missing"))
    a.false >> b
    bt = e.text("A127", "A128")
    b.true >> bt
    bm = e.mc("A129", "A130")
    bt >> bm
    ja_t, ja_m = e.janein("A131")
    bm.o1 >> ja_t
    tod_t = e.text("A132")
    ja_m.o1 >> tod_t
    tod = e.le(-50)
    ende = e.ende(spielende=True)
    tod_t >> tod >> ende
    ja_m.o2 >> festnahme_t
    bm.o2 >> festnahme_t
    return a, [gewonnen.port("out"), k.fled, b.false, sp_aus.port("out")]


def festnahme(e, vorher):
    """Festnahme durch Büttel/Garde: jeder Held 2–10 LE, Abtransport nach Gashok."""
    s = e.le("-(1W9+1)")
    f1 = e.zaehler("game_travel_location_state", 0xFF, op="set")
    f2 = e.setze("game_arrested_by_patrol", True)
    r = e.reise(sonder="arrest_gashok")
    e.kette(vorher, s, f1, f2, r)
    r >> e.ende()


# A97 (T-41, Nutzerentscheidung 22.12.2026): selbst übersetzen – das Boot gehört danach der Gruppe und liegt immer da
FAHRZEUGE = 42
BOOT_VERSUCHT = "tmp_ferry_tried"
BOOT = {
    "antwort": "„Wir setzen selbst über. Das Fahrgeld bekommt Ihr für das Boot.“",
    "gelungen": "Der Fährmann kratzt sich am Kinn und sieht zu, wie {held} den Kahn vom Ufer abstößt, das Ruder prüft und ihn "
                "mit zwei Schlägen sauber in die Strömung legt. „Das macht Ihr nicht zum ersten Mal“, brummt er, während er die "
                "Münzen zählt. Dann bindet er seine Schürze ab. „Wisst Ihr was? Behaltet ihn. Dreißig Jahre hin und her, das "
                "reicht mir. Mein Bruder hat eine Schenke in Lowangen, und der braucht jemanden am Zapfhahn.“\n"
                "Kurz darauf seid Ihr am anderen Ufer. Ihr zieht Euer neues Boot an Land und bindet es fest.",
    "misslungen": "{held} greift nach dem Ruder, stößt ab – und dreht sich mit dem Kahn dreimal im Kreis, bis der Fährmann ihn "
                  "mit dem Bootshaken zurückholt. „So ersauft Ihr mir auf halber Strecke“, schnauzt er. „Finger weg von meinem "
                  "Boot! Also, wie wollt Ihr hinüber?“",
    "da": "Der Platz am Svelltufer liegt verlassen da: kein Fährmann, keine wartenden Fahrgäste, nur ein leerer Schemel vor der "
          "Hütte. Euer Boot schaukelt an seinem Strick im seichten Wasser, genau so, wie Ihr es zurückgelassen habt. Wollt Ihr",
    "ja": "mit Eurem Boot übersetzen, oder",
    "nein": "am diesseitigen Ufer bleiben und dort weiterziehen?",
    "fahrt": (
        "{held} nimmt das Ruder, und bald gleitet Ihr durch das braune Wasser. Am anderen Ufer zieht Ihr das Boot auf den Kies "
        "und bindet es fest.",
        "Die Strömung ist heute stärker als sonst, und {held} flucht leise in sich hinein. Dann knirscht Sand unter dem Kiel: "
        "Ihr seid drüben.",
        "Ein Reiher sieht Euch gelangweilt zu, wie Ihr übersetzt. Als Ihr schon fast drüben seid, ruft hinter Euch ein Händler "
        "nach dem Fährmann. Ihr zuckt mit den Schultern und rudert weiter."),
}
BOOT_AP = 10


def eigenes_boot(e, wasser):
    """Überfahrt mit dem eigenen Boot (30 Minuten, kostenlos); danach Wasser auffüllen (`wasser`). Liefert den Eingang."""
    t = e.text(eigen=BOOT["da"], bild=("FEATS64.NVF", 0))
    m = e.mc("=" + BOOT["ja"], "=" + BOOT["nein"])
    t >> m
    m.o2 >> e.umkehren()
    h = e.held("best", nach=("skill", FAHRZEUGE))
    z = e.zufall(34, 33)
    m.o1 >> h >> z
    zeit = e.minuten(30)
    for port, text in zip((z.b1, z.b2, z.port("else")), BOOT["fahrt"]):
        port >> e.text(eigen=text.format(held=h.held)) >> zeit
    zeit >> wasser
    return t


def faehre(e, p, q, intro_codes, boot=None):
    """G-Fähre: Preise p (Warten) und q (sofort) in Silbertalern je Person.
    intro_codes: Liste (Bedingung oder None, Kürzel) nach Startkreuzung. boot = Merker des eigenen Boots (A97, T-41): die
    Gruppe kann selbst übersetzen (Fahrzeuge), danach gehört ihr das Boot, und der Fährmann ist fort."""
    land = e.engine("set_travel_landscape", 7)
    vorab = e.wenn(C.flag("reise_ferry_extra_intro_text"))
    da = e.wenn(C.flag(boot)) if boot else None
    if boot:
        land >> da
        da.false >> vorab
    else:
        land >> vorab
    vt = e.text("E10")
    vorab.true >> vt
    # Einleitung nach Startkreuzung: Kette von Abfragen, letzter Eintrag ohne Bedingung
    m = e.mc("A34", "A35")
    offen = [vt.port("out"), vorab.false]
    for kreuzungen, code in intro_codes:
        t = e.text(code, bild=("FEATS64.NVF", 0))
        t >> m
        if kreuzungen is None:
            for a in offen:
                a >> t
            break
        w = e.wenn(C.von(*kreuzungen))
        for a in offen:
            a >> w
        w.true >> t
        offen = [w.false]
    m.o2 >> e.umkehren()
    preis = e.text("A40", args=[f"{{calc:{p}*party_size}}", f"{{calc:{q}*party_size}}"], bild=("FEATS64.NVF", 2))
    m.o1 >> preis
    reich = e.wenn(C.geld(">=", f"{q * 10}*party_size"))
    preis >> reich
    selbst = [("=" + BOOT["antwort"], [C.regel(MEHR_SCHALTER, False), C.zaehler(BOOT_VERSUCHT, "==", 0)])] if boot else []
    m_sofort = e.mc("A42", "A43", {"code": "A41", "args": [str(q)]}, *selbst)
    reich.true >> m_sofort
    genug_warten = e.wenn(C.geld(">=", f"{p * 10}*party_size"))
    reich.false >> genug_warten
    m_warten = e.mc("A42", "A44", *selbst)
    genug_warten.true >> m_warten
    arm = e.text("A45")
    genug_warten.false >> arm
    arm >> e.umkehren()
    m_sofort.o1 >> e.umkehren()
    m_warten.o1 >> e.umkehren()
    # Warten
    # erst rechnen, dann warten: kommt vor 18 Uhr kein volles Boot zusammen, vergeht noch keine Zeit (F153)
    wartezeit = e.zaehler("tmp_wartezeit", "(1W6+4)/2", op="set")
    m_sofort.o2 >> wartezeit
    m_warten.o2 >> wartezeit
    abfahrt = e.zaehler("tmp_abfahrt", "now_minutes % 1440 + 60*tmp_wartezeit", op="set")
    vor18 = e.wenn(C.zaehler("tmp_abfahrt", "<", 18 * 60))
    wartezeit >> abfahrt >> vor18
    wt = e.text("A46", args=["{calc:tmp_wartezeit}"])
    vor18.true >> wt
    wz = e.wirkung("hours", "+tmp_wartezeit")
    zahl_w = e.geld(f"-{p * 10}*party_size")
    wt >> wz >> zahl_w
    spaet = e.text("A47")
    vor18.false >> spaet
    sm = e.mc("A48", "A49", ("A50", C.geld(">=", f"{q * 10}*party_size")), ("A50", C.geld("<", f"{q * 10}*party_size")))
    spaet >> sm
    nl_t, nl_ende = nachtlager(e)
    sm.o1 >> nl_t
    sm.o2 >> e.umkehren()
    zu_wenig = e.text("A51")
    sm.o4 >> zu_wenig >> nl_t
    nl_zahl = e.geld(f"-{p * 10}*party_size")
    morgen = e.text("A39")
    nl_ende >> nl_zahl >> morgen
    # Sofort
    zahl_s = e.geld(f"-{q * 10}*party_size")
    sofort_z = e.minuten(30)
    m_sofort.o3 >> zahl_s >> sofort_z
    sm.o3 >> zahl_s
    sofort_t = e.text("A52")
    sofort_z >> sofort_t
    # Wasser auffüllen
    wasser = e.wenn(C.engine("water_refillable"))
    zahl_w >> wasser
    morgen >> wasser
    sofort_t >> wasser
    auff = e.engine("refill_water")
    wt2 = e.text("A38")
    wasser.true >> auff >> wt2
    if boot:
        faehrmann = e.held("best", nach=("skill", FAHRZEUGE))
        ruder = e.probe("skill", FAHRZEUGE, wer="ref", ref=faehrmann)
        m_sofort.o4 >> faehrmann
        m_warten.o3 >> faehrmann
        faehrmann >> ruder
        ruder.fail >> e.text(eigen=BOOT["misslungen"].format(held=faehrmann.held)) >> e.zaehler(BOOT_VERSUCHT, 1, op="set") >> reich
        e.kette(ruder.success >> e.geld(f"-{p * 10}*party_size"), e.text(eigen=BOOT["gelungen"].format(held=faehrmann.held)),
                e.setze(boot), e.ap(BOOT_AP, ziel="ref", ref=faehrmann), e.minuten(30), wasser)
        da.true >> eigenes_boot(e, wasser)
    return land, [wasser.false, wt2.port("out")]


def antharon(e):
    """G-Antharon. Voraussetzung (`reise_antharon_met` = 0) prüft der Aufrufer."""
    t = e.text("A86", "A87", bild=("FEATS64.NVF", 26))
    m = e.mc("A88", "A89", "A90")
    s = e.setze("reise_antharon_met", True)
    s >> t >> m
    gern = e.text("A91", bild=("FEATR64.NVF", 2))
    m.o1 >> gern
    mz = e.minuten(30)
    hu = e.wirkung("hunger", -20)
    du = e.wirkung("thirst", -20)
    join = e.npc("join", "antharon")
    e.kette(gern, mz, hu, du, join)
    keine_zeit = e.text("A92")
    m.o2 >> keine_zeit
    m2 = e.mc("A93", "A94")
    keine_zeit >> m2
    mit = e.text("A95")
    m2.o1 >> mit
    join2 = e.npc("join", "antharon")
    mit >> join2
    nein = e.text("A96")
    m2.o2 >> nein
    andere = e.text("A97")
    m.o3 >> andere
    return s, raus(join, join2, nein, andere)


def warner(e):
    """G-Warner: Beginn der Verfolgung, wenn der Salamanderstein dabei ist."""
    w = e.wenn(C.item(SALAMANDERSTEIN), C.flag("reise_warner_met_pursuit_started", False))
    t = e.text("A78", bild=("FEATS64.NVF", 27))
    w.true >> t
    ani = e._neu("media", kind="animation", file="FST52.ACE", index=0)
    t2 = e.text("A79")
    tb = e.tagebuch("A126")
    s = e.setze("reise_warner_met_pursuit_started", True)
    e.kette(t, ani, t2, tb, s)
    return w, [w.false, s.port("out")]


# A97 (Z-04): Erstarre – Wasser zu Eis (10 AE; im Winter Probe −3, im Sommer +3); 10 AP einmalig je Art
ERSTARRE = 81
ERSTARRE_AE = 10
ERSTARRE_AP = 10
FURT_ERSTARRE = ("{held} kniet am Ufer nieder und legt beide Hände ins Wasser. Knisternd breitet sich Eis über den Fluss "
                 "aus, Schicht um Schicht, bis eine weiß schimmernde Bahn das andere Ufer erreicht. Trockenen Fußes geht "
                 "Ihr hinüber; hinter Euch knackt das Eis schon und beginnt zu schmelzen.")
SUMPF_ERSTARRE = ("{held} spricht die Formel über dem schwarzen Wasser. Mit leisem Knirschen erstarrt der Morast, und eine "
                  "Bahn aus gefrorenem Schlamm und Eis zieht sich zwischen den Sumpflöchern hindurch. Vorsichtig, aber "
                  "sicher, kommt Ihr hinüber, ehe das Eis wieder weich wird.")
LECK_ERSTARRE = ("{held} drückt die Hand auf das Leck. Unter den Fingern gefriert das eindringende Wasser zu einem festen "
                 "Pfropfen aus Eis, der hält, bis Ihr das Boot am nächsten Steg flicken könnt. Ihr verliert keine Zeit.")


def erstarre(e, zurueck, erfolg, merker):
    """A97 (Z-04): Die Erstarre-Antwort wurde gewählt: genug AE (10)? sonst Hinweis, zurück; Probe im Winter −3, im Sommer
    +3; gelungen → Text erfolg ({held} = Zaubernder), einmalig 10 AP für den Zaubernden (merker); misslungen → zurück.
    Liefert (Eingang, Ausgang bei Erfolg)."""
    winter = e.wenn(C.welt("season", "winter"))
    sommer = e.wenn(C.welt("season", "summer"))
    winter.false >> sommer
    aus = e.notiz("Wasser gefroren")
    for zweig, mod in ((winter.true, -3), (sommer.true, 3), (sommer.false, 0)):
        ein, k, ok = zauber_versuch(e, ERSTARRE, ERSTARRE_AE, zurueck, mod=mod)
        zweig >> ein
        ok.false >> zurueck
        ap_ein, ap_aus = einmal_ap(e, merker, ERSTARRE_AP, ref=k)
        e.kette(ok.true >> e.text(eigen=erfolg.format(held="{hero:%s}" % k.id)), ap_ein)
        ap_aus >> aus
    return winter, aus


def furt(e, svellt_finster_von=(23, 44)):
    """G-Furt."""
    land = e.engine("set_travel_landscape", 7)
    fin = e.wenn(C.von(*svellt_finster_von))
    land >> fin
    wasser = []
    out = []
    for zweig, fluss in ((fin.true, "A24"), (fin.false, "A25")):
        ww = e.wenn(C.engine("water_refillable"))
        zweig >> ww
        mit = e.text("A23", "A20", args=[f"{{text:ALL_SECT.LTX#{fluss[1:]}}}", ""])
        ohne = e.text("A23", args=[f"{{text:ALL_SECT.LTX#{fluss[1:]}}}", ""])
        auff = e.engine("refill_water")
        ww.true >> auff >> mit
        ww.false >> ohne
        out += [mit, ohne]
    # A97 (Z-04): dritte Antwort Erstarre – trocken hinüber, keine Probe
    m = e.mc("A26", "A27", zauber_option("das Wasser mit Erstarre gefrieren lassen?", ERSTARRE))
    for t in out:
        t >> m
    m.o2 >> e.umkehren()
    frage = e.text(eigen="Das Wasser strömt kalt und schnell an der Furt vorbei. Wollt Ihr")
    frage >> m
    eis, eis_aus = erstarre(e, frage, FURT_ERSTARRE, "reise_erstarre_ford_ap")
    m.o3 >> eis
    # jeder verfügbare Held GE ±0
    r = e.je_held(100)
    m.o1 >> r
    p = besen(e.probe("attribute", "agility", wer="ref", ref=r), "über den Fluss")
    # A97 (T-24, Nutzerentscheidung 18.12.2026): Schwimmen ±0 statt GE
    schwimmen = besen(e.probe("skill", SCHWIMMEN, wer="ref", ref=r), "über den Fluss")
    welche = mehr_inhalt(e)
    welche.false >> p
    welche.true >> schwimmen
    # Efferd-Wunder „Schutz zu Wasser“ (Port, R2): jeder erreicht sicher das andere Ufer
    efferd = e.wenn(C.zeitgeber(EFFERD))
    r.hit >> efferd
    efferd.false >> welche
    sicher = e.text("A28", args=[r.held])
    efferd.true >> sicher
    p.success >> sicher
    schwimmen.success >> sicher
    nass = e.text("A29", args=[r.held])
    p.fail >> nass
    schwimmen.fail >> nass
    weg = e.item_weg(PROVIANT, 1, held=r)
    krank = e.zustand("numbskull", ziel="ref", ref=r, chance=5)
    nass >> weg
    weg >> krank
    weg.not_found >> krank
    return land, [r.after, eis_aus]


# A97 (T-35, Nutzerentscheidung 22.12.2026): bei 15 % der Orkpatrouillen fragen die Orks erst, statt anzugreifen
ORKBOTEN_CHANCE = 15
ORKBOTEN = ("reise_eigene.devt", "eigen")
ORKS_AUSGANG = "tmp_orc_messengers_outcome"       # 0 Kampf, 1 vorbeigelassen, 2 die Gruppe greift zuerst an


# A97 (GV-2, Nutzerentscheidung 22.12.2026): Große Verwirrung vor dem Kampf – bei 20 % der Patrouillen, nur einmal im Spiel
VERWIRRUNG = 10
VERWIRRUNG_AE = 8
ORKS_VERWIRRT_CHANCE = 20
ORKS_VERWIRRT_MERKER = "reise_orc_patrol_confused"
ORKS_VERWIRRT = {
    "frage": "Ein Trupp Orks kommt Euch auf dem Weg entgegen, und diesmal ist etwas anders: Sie marschieren nicht, sie streiten. Der Anführer "
             "dreht ein Stück Rinde in den Pranken, auf das jemand mit Kohle eine Karte gemalt hat, und hält es abwechselnd richtig "
             "und verkehrt herum. Noch hat Euch keiner bemerkt. Ein Kopf, in dem es ohnehin schon so aussieht, wäre für einen Zauber "
             "wie gemacht. Wollt Ihr",
    "gelungen": "{held} tritt auf den Weg, lächelt und fragt freundlich: „Verzeiht, geht es hier nach links oder nach rechts?“\nDer Anführer "
                "hebt die Keule. Dann lässt er sie sinken. „Links“, sagt er. Er sieht auf seine linke Hand. „Rechts“, sagt er zu ihr. Hinter ihm "
                "ruft einer, links sei Gashok, ein zweiter, links gebe es nicht, und ein dritter will wissen, wer von ihnen eigentlich die "
                "Patrouille sei.\nAls Ihr hinter der nächsten Biegung zurückblickt, zieht die eine Hälfte des Trupps nach Norden und die andere "
                "nach Süden. Der Anführer steht dazwischen und dreht sich langsam im Kreis. Er wirkt glücklich.",
    "misslungen": "{held} tritt auf den Weg, lächelt und fragt freundlich: „Verzeiht, geht es hier nach links oder nach rechts?“\nDer Anführer "
                  "mustert erst {held}, dann die Karte, dann wieder {held}. Man kann zusehen, wie sich in seinem Kopf zum ersten Mal an "
                  "diesem Tag etwas ordnet. „Geradeaus“, sagt er und hebt die Keule.",
}


def orkpatrouille(e, variante, anzahl):
    """G-Orkpatrouille: Gegnerzahl N, Variante 1–4. A97 (T-25): nach den Spuren von A51 weicht die Gruppe einmal aus;
    A97 (T-35): mit 15 % halten die Orks die Gruppe für Boten (Ereignis `Orkboten`); A97 (GV-2): einmal im Spiel und nur bei
    20 % der übrigen Patrouillen lässt sich der Anführer mit Große Verwirrung ablenken (um 3 erschwert)."""
    w = e.wenn(C.flag(ORKS_AUSWEICHEN))
    aus = e.kette(w.true, e.text(eigen=ORKS_AUSGEWICHEN), e.setze(ORKS_AUSWEICHEN, False))
    nr = {1: 80, 2: 81, 3: 82, 4: 83}[variante]
    t = e.text("A77")
    k = e.kampf(nr, anzahl=str(anzahl), taktik=True)     # A97 (S-06): Kriegskunst
    mehr = mehr_inhalt(e)
    w.false >> mehr
    mehr.false >> t >> k
    z = e.zufall(ORKBOTEN_CHANCE)
    mehr.true >> z
    wirr = e.wenn(C.flag(ORKS_VERWIRRT_MERKER, False), zauber_kann(VERWIRRUNG, VERWIRRUNG_AE))
    z.port("else") >> wirr
    wirr.false >> t
    wz = e.zufall(ORKS_VERWIRRT_CHANCE)
    wirr.true >> wz
    wz.port("else") >> t
    wt = e.text(eigen=ORKS_VERWIRRT["frage"])
    wm = e.mc("=den Anführer mit Große Verwirrung ansprechen?", "=angreifen?")
    e.kette(wz.b1 >> e.setze(ORKS_VERWIRRT_MERKER), wt, wm)
    wm.o2 >> k
    w_ein, wk, w_gut, w_schlecht = zauber_ausgang(e, VERWIRRUNG, VERWIRRUNG_AE, wt, mod=3)
    wm.o1 >> w_ein
    verwirrt = e.ap(10)
    w_gut >> e.text(eigen=ORKS_VERWIRRT["gelungen"].format(held="{hero:%s}" % wk.id)) >> verwirrt
    w_schlecht >> e.text(eigen=ORKS_VERWIRRT["misslungen"].format(held="{hero:%s}" % wk.id)) >> k
    boten = e.sprung("Orkboten", datei=ORKBOTEN, zurueck=True)
    vorbei = e.wenn(C.zaehler(ORKS_AUSGANG, "==", 1))
    zuerst = e.wenn(C.zaehler(ORKS_AUSGANG, "==", 2))
    z.b1 >> boten >> vorbei
    vorbei.false >> zuerst
    zuerst.false >> k
    k2 = e.kampf(nr, anzahl=str(anzahl), param=2)
    zuerst.true >> k2
    return w, [k.won, k.fled, k2.won, k2.fled, vorbei.true, aus.port("out"), verwirrt.port("out")]


# A97 (CH-2, Nutzerentscheidung 22.12.2026): vor dem Anschleichen mit Chamaeleoni tarnen – Schleichen und Schuss um 5 leichter
CHAMAELEONI = 45
CHAMAELEONI_AE = 5
REH_TARNUNG = "tmp_deer_camouflage"
REH_TARNEN = {
    "frage": "{held} kniet hinter einem Busch nieder. Zwischen {ihm} und dem Reh liegt eine Menge offenes Gras. Soll {er}",
    "gelungen": "{held} murmelt die Formel, und die Umrisse verschwimmen: Arme werden zu Ästen, das Gesicht zu Laub. Ein Eichhörnchen läuft "
                "{ihm} über den Rücken und vergräbt etwas in {seinem} Kragen.",
    "misslungen": "{held} murmelt die Formel. Das Gesicht wird grün, der Rest bleibt, wie er war. Das Reh hat zum Glück gerade weggesehen.",
}


def reh(e):
    """G-Reh. A97 (CH-2): Kann der Jäger Chamaeleoni, darf er sich vorher tarnen (5 AE)."""
    t, m = e.janein("A80", bild=("FEATS64.NVF", 10))
    wer_t = e.text("A84")
    m.o1 >> wer_t
    h = e.held("choose")
    wer_t >> h
    armbrust = e.wenn(C.item(None, alle=[12, 13], held=h), C.item(None, alle=[257, 13], held=h), oder=True)
    bogen = e.wenn(C.item(None, alle=[9, 10], held=h), C.item(None, alle=[19, 10], held=h), C.item(None, alle=[256, 10], held=h), oder=True)
    speer = e.wenn(C.item(5, held=h), C.item(216, held=h), oder=True)
    for_w = {f: _p(h, f) for f in ("er", "ihm", "seinem")} | {"held": h.held}
    offen = e.zaehler(REH_TARNUNG, 0, op="set")
    bewaffnet = e.wenn(C.item(None, alle=[12, 13], held=h), C.item(None, alle=[257, 13], held=h), C.item(None, alle=[9, 10], held=h),
                       C.item(None, alle=[19, 10], held=h), C.item(None, alle=[256, 10], held=h), C.item(5, held=h), C.item(216, held=h), oder=True)
    h >> offen >> bewaffnet
    bewaffnet.false >> armbrust
    tarnen = mehr_inhalt(e, C.engine("spell_known", CHAMAELEONI, CHAMAELEONI_AE, h.id))
    bewaffnet.true >> tarnen
    tarnen.false >> armbrust
    tt = e.text(eigen=REH_TARNEN["frage"].format(**for_w))
    tm = e.mc("=sich vorher mit Chamaeleoni tarnen?", "=gleich losschleichen?")
    tarnen.true >> tt >> tm
    tm.o2 >> armbrust
    c_ein, _, c_gut, c_schlecht = zauber_ausgang(e, CHAMAELEONI, CHAMAELEONI_AE, tt, ref=h)
    tm.o1 >> c_ein
    c_gut >> e.text(eigen=REH_TARNEN["gelungen"].format(**for_w)) >> e.zaehler(REH_TARNUNG, 5, op="set") >> armbrust
    c_schlecht >> e.text(eigen=REH_TARNEN["misslungen"].format(**for_w)) >> armbrust
    armbrust.false >> bogen
    bogen.false >> speer
    keine = e.text("A85", args=[h.held])
    speer.false >> keine
    out = []
    for zweig, art in ((armbrust.true, "bolzen"), (bogen.true, "pfeil"), (speer.true, "speer")):
        z = e.minuten(10)
        zweig >> z
        sch = e.probe("skill", 13, mod_expr=f"8-{REH_TARNUNG}", wer="ref", ref=h)
        z >> sch
        weg = e.text("A81", args=[h.held, f"{{hero:{h.id}:ihm}}"])
        sch.fail >> weg
        if art == "speer":
            wurf = e.probe("combat", "at_thrown", mod_expr=f"10-{REH_TARNUNG}", wer="ref", ref=h)
            sch.success >> wurf
            vorbei = e.text("A83", args=["{text:ALL_SECT.LTX#37}"])
            wurf.fail >> vorbei
            treffer = wurf
        else:
            gesch = e.item_weg(13 if art == "bolzen" else 10, 1, held=h)
            sch.success >> gesch
            schuss = e.probe("combat", "at_bows", mod_expr=f"10-{REH_TARNUNG}", wer="ref", ref=h)
            gesch >> schuss
            gesch.not_found >> schuss
            vorbei = e.text("A83", args=["{text:ALL_SECT.LTX#36}"])
            schuss.fail >> vorbei
            treffer = schuss
        erlegt = e.text("A82", args=[h.held, f"{{hero:{h.id}:er}}", f"{{hero:{h.id}:sein}}"])
        treffer.success >> erlegt
        zeit = e.stunden(2)
        fleisch = e.item(PROVIANT, 20)
        e.kette(erlegt, zeit, fleisch)
        out += [weg.port("out"), vorbei.port("out"), fleisch.port("out")]
    return t, out + [m.o2, keine.port("out")]


def tierangriff(e, wuerfel, zuschlag, mindest, text="E43"):
    """G-Tierangriff: jeder verfügbare Held verliert W(wuerfel)+zuschlag LE, mindestens `mindest` LE bleiben.
    text = Kürzel des Treffertexts im Block des Aufrufers (None = ohne Text)."""
    r = e.je_held(100)
    menge = f"-(1W{wuerfel}+{zuschlag})" if zuschlag else f"-1W{wuerfel}"
    s = e.le(menge, ziel="ref", ref=r, grenze=mindest)
    r.hit >> s
    if text:
        s >> e.text(text, args=[r.held, f"{{value:{s.id}}}"])
    return r, [r.after]


def forellenbach(e):
    """G-Forellenbach."""
    ani = e._neu("media", kind="animation", file="FST67.ACE", index=0)
    t = e.text("A98")
    m = e.mc("A99", "A100", "A101")
    e.kette(ani, t, m)
    out = []

    def wasser():
        a = e.engine("refill_water")
        d = e.wirkung("thirst", "=0")
        a >> d
        return a, d

    def angeln():
        w = e.wenn(C.item(28), C.item(97), oder=True)
        ohne = e.text("A102")
        w.false >> ohne
        p = e.probe("skill", 31)
        w.true >> p
        p.fail >> e.text("A104")
        gut = e.text("A103")
        p.success >> gut
        z = e.zufall(92)
        gut >> z
        viele = e.item(290, "2W6")
        z.b1 >> viele
        einer = e.item(289, 1)
        z.port("else") >> einer
        return w

    a1, d1 = wasser()
    m.o1 >> a1
    m.o2 >> angeln()
    a3, d3 = wasser()
    m.o3 >> a3
    d3 >> angeln()
    return ani, [d1.port("out")]


def sichern(e):
    """G-Sichern im Bergtal."""
    w = e.wenn(C.flag("reise_asked_to_scout_ahead", False), C.flag("reise_scouting_ahead_in_valleys", False))
    t = e.text("A6", bild=("FEATS64.NVF", 14))
    w.true >> t
    m = e.mc("A7", "A8")
    t >> m
    f = e.setze("reise_asked_to_scout_ahead", True)
    m.o1 >> f
    s = e.engine("travel_secure_ahead")
    m.o2 >> s >> f
    sonst = e.text("A21")
    w.false >> sonst
    return w, raus(f, sonst)


def anseilen(e):
    """G-Anseilen im Gebirge."""
    w = e.wenn(C.flag("reise_asked_to_rope_up", False), C.flag("reise_roped_up_in_mountains", False))
    t = e.text("A9", bild=("FEATS64.NVF", 15))
    w.true >> t
    m = e.mc("A10", "A11")
    t >> m
    f = e.setze("reise_asked_to_rope_up", True)
    m.o1 >> f
    seil = e.wenn(C.item(SEIL), C.wert("staff_level", "best", ">=", 3), oder=True)
    m.o2 >> seil
    a = e.engine("travel_rope_up")
    seil.true >> a >> f
    womit = e.text("A12")
    seil.false >> womit >> f
    sonst = e.text("A22")
    w.false >> sonst
    return w, raus(f, sonst)


# A97 (T-23, Nutzerentscheidung 18.12.2026): Wer im Gebirge nicht angeseilt ist, muss an den Anseil-Stellen klettern:
# der schlechteste Kletterer Klettern +2 (mit Kletterhaken oder Seil im eigenen Gepäck −1); misslungen 1W6 SP
KLETTERN_STUFE = ("Der Pfad führt über eine steile Felsstufe, glatt vom Regen und übersät mit losem Geröll. Ohne Seil muss "
                  "jeder selbst sehen, wo er Halt findet – am schwersten tut sich {held}.")
KLETTERN_GESCHAFFT = "Mit zusammengebissenen Zähnen zieht sich {held} über die Kante. Geschafft."
KLETTERN_GERUTSCHT = ("Auf halber Höhe bricht unter {held} ein Stein weg. {hero_er} rutscht ein Stück die Felswand hinab und "
                      "schlägt sich Knie und Hände blutig, bevor ein Vorsprung den Sturz bremst.")


def ohne_seil_klettern(e):
    """A97 (T-23): Kletterprobe, wenn die Gruppe im Gebirge nicht angeseilt ist. Liefert (Eingang, [Ausgänge])."""
    mehr = mehr_inhalt(e, C.flag("reise_roped_up_in_mountains", False))
    h = e.held("worst", nach=("skill", KLETTERN))
    hilfe = e.wenn(C.item(KLETTERHAKEN, held=h), C.item(SEIL, held=h), oder=True)
    e.kette(mehr.true, h, e.text(eigen=KLETTERN_STUFE.format(held=h.held)), hilfe)
    leicht = e.probe("skill", KLETTERN, mod=-1, wer="ref", ref=h)
    schwer = e.probe("skill", KLETTERN, mod=2, wer="ref", ref=h)
    hilfe.true >> leicht
    hilfe.false >> schwer
    gut = e.text(eigen=KLETTERN_GESCHAFFT.format(held=h.held))
    schlecht = e.text(eigen=KLETTERN_GERUTSCHT.format(held=h.held, hero_er=_p(h, "Er")))
    for pr in (leicht, schwer):
        pr.success >> gut
        pr.fail >> schlecht
    weh = e.le("-1W6", ziel="ref", ref=h)
    schlecht >> weh
    return mehr, [mehr.false, gut.port("out"), weh.port("out")]


def waldschrat(e, variante):
    """G-Waldschrat: ein Held mit Axt tritt allein an."""
    s = e.setze("reise_wood_troll_pursuing", True)
    h = e.held("first", waffe={"talents": [4], "items": [11, 16, 33, 258]})
    s >> h
    k = e.kampf(51 if variante in (2, 4) else 52, param=1, allein=h)
    h >> k
    sieg = e.setze("reise_wood_troll_pursuing", False)
    k.won >> sieg
    return s, [h.none, sieg.port("out"), k.fled]


# A97 (SK-2, Nutzerentscheidung 22.12.2026): ein altes Opfer der Steine räumt den Weg frei; Skelettarius kostet hier wie im
# Kampf 7 AE (A119)
SKELETTARIUS = 23
SKELETTARIUS_AE = 7
BORON = 5
KNOCHENARBEIT = {
    "gelungen": [
        "{held} hat zwischen den Steinen etwas entdeckt, das kein Stein ist: eine Hand, blank wie Elfenbein, die seit vielen Jahren nach dem Himmel "
        "greift. {held} spricht die Formel. Die Finger zucken. Dann schiebt sich der erste Brocken zur Seite, von unten.",
        "Eine Stunde später hat sich das Skelett selbst ausgegraben. Es trägt die Reste einer Wegwärterschärpe, sieht sich um, sieht den verschütteten "
        "Weg und tut, was es wohl sein Leben lang getan hat. Stein um Stein fliegt den Hang hinab. Es arbeitet, ohne zu klagen, zu essen oder "
        "nach der Uhrzeit zu fragen. {held} findet das vorbildlich.\nNach drei Stunden ist der Weg frei. Das Skelett klopft sich den Staub von den "
        "Rippen, stellt fest, dass es nichts mehr zu tun gibt, und fällt in sich zusammen. Wollt Ihr",
    ],
    "misslungen": "{held} spricht die Formel über einer Knochenhand, die zwischen den Steinen herausragt. Die Hand hebt sich, winkt ab und fällt "
                  "wieder zurück. Graben müsst Ihr wohl selbst.",
    "worte": "Ihr legt die Knochen neben den Weg, den sie freigeräumt haben, und schichtet ein paar Steine darüber, diesmal ordentlich. {held} "
             "spricht für den Unbekannten ein kurzes Gebet zu Boron und bittet um Nachsicht wegen der Überstunden. Ein Rabe, der die ganze Zeit "
             "auf einem Felsen gesessen hat, faltet die Flügel zusammen. Es sieht nach Vergebung aus.",
    "stocken": "Ihr schichtet ein paar Steine über die Knochen, und {held} sagt etwas Feierliches. Leider ist es ein Tischgebet. Der Rabe auf dem "
               "Felsen schließt die Augen, aber nicht vor Andacht.",
}


def felssturz(e):
    """G-Felssturz, Texte aus SECTION2.LTX. A97 (SK-2): Skelettarius räumt den Weg in 3 Stunden, Boron −50; wer den
    Toten danach mit Götter/Kulte +1 bestattet, bekommt sie zurück."""
    blk = e.block
    e.block = "SECTION2.LTX"
    t = e.text("E46", bild=("FEATR64.NVF", 28))
    m = e.mc("E47", "E48", zauber_option("mit Skelettarius einen Helfer rufen?", SKELETTARIUS))
    t >> m
    m.o1 >> e.umkehren()
    s_ein, sk, s_gut, s_schlecht = zauber_ausgang(e, SKELETTARIUS, SKELETTARIUS_AE, t)
    m.o3 >> s_ein
    knochen = "{hero:%s}" % sk.id
    s_schlecht >> e.text(eigen=KNOCHENARBEIT["misslungen"].format(held=knochen)) >> t
    s_ap, s_aus = einmal_ap(e, "reise_rockfall_skeleton_ap", 15, ref=sk)
    sm = e.mc("=den Toten ordentlich bestatten?", "=weiterziehen?")
    e.kette(s_gut >> e.text(eigen=KNOCHENARBEIT["gelungen"][0].format(held=knochen)), e.stunden(3), e.gott(BORON, -50), s_ap)
    s_aus >> e.text(eigen=KNOCHENARBEIT["gelungen"][1].format(held=knochen)) >> sm
    s_priester = e.held("best", nach=("skill", GOETTER))
    s_probe = e.probe("skill", GOETTER, mod=1, wer="ref", ref=s_priester)
    sm.o1 >> s_priester >> s_probe
    zurueck_boron = e.gott(BORON, 50)
    s_probe.success >> e.text(eigen=KNOCHENARBEIT["worte"].format(held=s_priester.held)) >> zurueck_boron
    s_stocken = e.text(eigen=KNOCHENARBEIT["stocken"].format(held=s_priester.held))
    s_probe.fail >> s_stocken
    werkzeug = e.wenn(C.item(73), C.item(93))
    z14 = e.zaehler("tmp_arbeit", 14, op="set")
    z25 = e.zaehler("tmp_arbeit", 25, op="set")
    m.o2 >> werkzeug
    werkzeug.true >> z14
    werkzeug.false >> z25
    zwei = e.stunden(2)
    z14 >> zwei
    z25 >> zwei
    r = e.zaehler("tmp_arbeit", -2)
    zwei >> r
    frage, fm = e.janein("E45")
    r >> frage
    fm.o2 >> e.umkehren()
    # je Stunde graben, ab 19 Uhr Nachtlager bis 8 Uhr (nach Mitternacht wird gegraben, F153), jeden Tag fragen
    fertig = e.wenn(C.zaehler("tmp_arbeit", "<=", 0))
    fm.o1 >> fertig
    abend = e.wenn(C.uhr("19:00", "00:00"))
    fertig.false >> abend
    std = e.stunden(1)
    weniger = e.zaehler("tmp_arbeit", -1)
    abend.false >> std >> weniger >> fertig
    nl_t, nl_ende = nachtlager(e, zweimal=True)
    abend.true >> nl_t
    weiter_t, weiter_m = e.janein("E49")
    nl_ende >> weiter_t
    weiter_m.o1 >> fertig
    weiter_m.o2 >> e.umkehren()
    frei = e.text("E50", bild=("FEATR64.NVF", 27))
    fertig.true >> frei
    e.block = blk
    return t, [frei.port("out"), sm.o2, zurueck_boron.port("out"), s_stocken.port("out")]


LAWINE_STURM = ("Über Euch hängt der Schnee schwer an den Hängen, und das Klirren Eurer Ausrüstung hallt von den Felsen wider. "
                "Doch kein Windstoß rührt sich: Wo sonst die Böen den Schnee lösen, liegt die Luft still, gebändigt von "
                "Eurem Sturmgebrüll. Unbehelligt zieht Ihr unter den Wächten hindurch.")
LAWINE_STURM_AP = 20


def lawine(e):
    """G-Lawine, Texte aus SECTION3.LTX."""
    blk = e.block
    e.block = "SECTION3.LTX"
    w = e.wenn(C.item_eins(*KLIRREND), C.flag("reise_avalanche_route_avalanche_seen", False))
    t = e.text("E51", bild=("FEATR64.NVF", 27))
    # A97 (Z-09): Sturmgebrüll hält Wind und Schnee am Hang – die Lawine geht nicht ab; das erste Mal 20 AP
    sturm = sturm_wirkt(e)
    w.true >> sturm
    sturm.false >> t
    ap_ein, ap_aus = einmal_ap(e, "reise_storm_roar_avalanche_ap", LAWINE_STURM_AP)
    sturm.true >> e.text(eigen=LAWINE_STURM) >> ap_ein
    mus = e.ton(0x71)
    t2 = e.text("E52", bild=("FEATR64.NVF", 28))
    t >> mus >> t2
    ta, ta_out = tierangriff(e, 3, 0, 4, text=None)
    t2 >> ta
    schon = e.wenn(C.flag("reise_avalanche_route_avalanche_seen"))
    w.false >> schon
    k = e.kampf(153)
    schon.true >> k
    e.block = blk
    return w, ta_out + [schon.false, k.won, k.fled, ap_aus]


SUMPF_WARNUNG_AP = 15
SUMPF_WARNUNG = ("{held} bleibt plötzlich stehen und hebt die Hand. „Wartet! Seht Ihr, wie das Gras dort vorne heller ist "
                 "und wie kleine Blasen aus dem Wasser steigen? Der Boden vor uns sieht trügerisch aus. Ich traue ihm nicht.“")
SUMPF_SICHER = ("Seid Ihr Euch wirklich sicher, dass Ihr voranschreiten wollt? {held} meinte, dass der Boden trügerisch "
                "aussieht. Wollt Ihr")


def sumpf(e, variante):
    """G-Sumpf, Variante 3 oder 4."""
    anf = e.held("first")
    t = e.text("A53" if variante == 3 else "A54", args=[anf.held], bild=("FEAT80.NVF", 1))
    anf >> t
    allein = e.wenn(C.helden("<=", 1))
    # A97 (T-28, Nutzerentscheidung 18.12.2026): verdeckte Probe Orientierung +3 des besten Helden; gelungen warnt er vor
    # dem trügerischen Boden (15 AP beim ersten Mal), und wer trotzdem weitergeht, wird noch einmal gefragt
    warnung = mehr_inhalt(e)
    t >> e.zaehler("tmp_swamp_warned", 0, op="set") >> warnung
    warnung.false >> allein
    kenner = e.held("best", nach=("skill", ORIENTIERUNG))
    gespuert = e.probe("skill", ORIENTIERUNG, mod=3, wer="ref", ref=kenner)
    e.kette(warnung.true, kenner, gespuert)
    gespuert.fail >> allein
    ap_ein, ap_aus = einmal_ap(e, "reise_swamp_warning_ap", SUMPF_WARNUNG_AP, ref=kenner)
    e.kette(gespuert.success, e.text(eigen=SUMPF_WARNUNG.format(held=kenner.held)),
            e.zaehler("tmp_swamp_warned", 1, op="set"), ap_ein)
    ap_aus >> allein
    # A97 (Z-04): dritte Antwort Erstarre – die Sumpfstrecke friert, keine Probe
    eis_option = zauber_option("den Morast mit Erstarre gefrieren lassen?", ERSTARRE)
    m = e.mc("A55", "A56", eis_option)
    m1 = e.mc("A55", "A57", eis_option)
    allein.false >> m
    allein.true >> m1
    m.o1 >> e.umkehren()
    m1.o1 >> e.umkehren()
    frage = e.text(eigen="Zwischen den Sumpflöchern glänzt schwarzes Wasser. Wollt Ihr")
    frage >> allein
    eis, eis_aus = erstarre(e, frage, SUMPF_ERSTARRE, "reise_erstarre_swamp_ap")
    m.o3 >> eis
    m1.o3 >> eis
    p = e.probe("attribute", "agility", mod=2 * variante, wer="ref", ref=anf)
    gewarnt = e.wenn(C.zaehler("tmp_swamp_warned", "==", 1))
    m.o2 >> gewarnt
    m1.o2 >> gewarnt
    gewarnt.false >> p
    sicher = e.mc("=weitergehen?", "=umkehren?")
    e.kette(gewarnt.true, e.text(eigen=SUMPF_SICHER.format(held=kenner.held)), sicher)
    sicher.o1 >> p
    sicher.o2 >> e.umkehren()
    gut = e.text("A71", args=[anf.held])
    p.success >> gut
    # misslungen
    al2 = e.wenn(C.helden("<=", 1))
    p.fail >> al2
    weg_t = e.text("A58", args=[anf.held])
    tod0 = sofort_tod(e)
    al2.true >> tod0
    tod0.true >> weg_t
    weg = e.npc("hero_leave", ref=anf)
    f = e.zaehler("game_travel_location_state", 1, op="set")
    weg_t >> weg >> f
    tod0.false >> sumpf_gerettet(e, anf)
    para = e.zustand("paralysis", ziel="ref", ref=anf, chance="40-strength")
    al2.false >> para
    retter = e.held("first", ohne=anf)
    para >> retter
    tief = e.text("A59", args=[anf.held])
    retter >> tief
    rm = e.mc({"code": "A60", "args": [f"{{hero:{anf.id}:ihn}}"]}, "A61")
    tief >> rm
    # ① Seil
    seil = e.wenn(C.item(SEIL), C.wert("staff_level", "best", ">=", 3), oder=True)
    rm.o1 >> seil
    zu_spaet = e.text("A62", args=[anf.held])
    tod1 = sofort_tod(e)
    seil.false >> tod1
    tod1.true >> zu_spaet
    tod1.false >> sumpf_gerettet(e, anf)
    versinkt = e.npc("hero_leave", ref=anf)
    zu_spaet >> versinkt
    h1 = e.wirkung("item_destroy", ziel="ref", ref=anf, slot="right_hand")
    h2 = e.wirkung("item_destroy", ziel="ref", ref=anf, slot="left_hand")
    seil.true >> h1 >> h2
    kk = e.probe("attribute", "strength", mod=variante, mod_expr="0-(party_size*3-3)", wer="ref", ref=retter, knapp=True)
    h2 >> kk
    zwei = e.wenn(C.helden("<=", 2))
    tod2 = sofort_tod(e)
    kk.fail >> tod2
    tod2.true >> zwei
    tod2.false >> sumpf_gerettet(e, anf)
    zwei.true >> e.text("A63", args=[anf.held]) >> versinkt
    zwei.false >> e.text("A65", args=[anf.held]) >> versinkt
    zwei2 = e.wenn(C.helden("<=", 2))
    kk.success >> zwei2
    ok1 = e.text("A64", args=[anf.held])
    ok2 = e.text("A66", args=[anf.held])
    zwei2.true >> ok1
    zwei2.false >> ok2
    # ② Hand
    g1 = e.wirkung("item_destroy", ziel="ref", ref=anf, slot="right_hand")
    g2 = e.wirkung("item_destroy", ziel="ref", ref=anf, slot="left_hand")
    rm.o2 >> g1 >> g2
    kk2 = e.probe("attribute", "strength", mod=variante, wer="ref", ref=retter, knapp=True)
    g2 >> kk2
    hand = e.text("A70", args=[retter.held, anf.held, f"{{hero:{anf.id}:ihn}}"])
    kk2.success >> hand
    schwer = e.text("A67", args=[retter.held, anf.held, f"{{hero:{anf.id}:er}}", f"{{hero:{anf.id}:ihm}}"])
    kk2.fail >> schwer
    sch = e.le("-1W10", ziel="ref", ref=anf)
    rucks = e.wirkung("item_destroy", ziel="ref", ref=anf, slot="backpack")
    schwer >> sch >> rucks
    kk3 = e.probe("attribute", "strength", mod=variante - 6, wer="ref", ref=retter, knapp=True)
    rucks >> kk3
    tod3 = sofort_tod(e)
    kk3.fail >> tod3
    tod3.true >> e.text("A68", args=[anf.held, f"{{hero:{anf.id}:er}}"]) >> e.npc("hero_leave", ref=anf)
    tod3.false >> sumpf_gerettet(e, anf)
    rett = e.text("A69", args=[anf.held, f"{{hero:{retter.id}:seine}}", f"{{hero:{anf.id}:ihn}}"])
    kk3.success >> rett
    return anf, raus(gut, ok1, ok2, hand, rett, eis_aus)


def sumpf_gerettet(e, anf):
    """A91 modern: Statt zu versinken rettet sich der Held, verliert aber, was er in den Händen und im Gepäck trug, und
    1W10 LE (mindestens 1 bleibt). Liefert den ersten Knoten."""
    t = e.text(eigen=f"Im letzten Augenblick bekommt {anf.held} eine Wurzel zu fassen und zieht sich mit letzter Kraft aus "
                     f"dem Sumpfloch. Doch was {_p(anf, 'er')} in den Händen und im Gepäck trug, hat der Morast verschlungen.")
    e.kette(t, e.wirkung("item_destroy", ziel="ref", ref=anf, slot="right_hand"),
            e.wirkung("item_destroy", ziel="ref", ref=anf, slot="left_hand"),
            e.wirkung("item_destroy", ziel="ref", ref=anf, slot="backpack"), e.le("-1W10", ziel="ref", ref=anf, grenze=1))
    return t


def orks_gepaeck(e):
    """G-Orks nehmen das Gepäck, Texte aus POINT2.LTX."""
    blk = e.block
    e.block = "POINT2.LTX"
    t = e.text("E84")
    # Hat noch jemand etwas Magisches? Das Original übersieht den ersten Helden; im Port berichtigt
    # (docs/regeln/ABWEICHUNGEN.md)
    mag = e.wenn(C.item_art(magisch=True))
    t >> mag
    sch = e.text("E85")
    mag.true >> sch
    # Alles Nichtmagische außer Hose und Schuhen (Heldinnen auch das Hemd)
    weg = e.abnehmen({"magic": "nonmagic", "keep_slots": ["05_LegsSlot", "13_FootSlot"], "keep_slots_female": ["09_TorsoSlot"]},
                     alle_helden=True)
    mag.false >> weg
    sch >> weg
    t3 = e.text("E86")
    f = e.setze("punkt_lowangen_arrival_scene_pending", True)
    weg >> t3 >> f
    e.block = blk
    return t, raus(f)


def wasserfall(e):
    """Wasserfall der Tsa, Texte aus SECTION6.LTX."""
    ani = e._neu("media", kind="animation", file="FST178A.ACE", index=0)
    t = e.text("E0", "E2")
    m = e.mc("E3", "E4")
    e.kette(ani, t, m)
    ani2 = e._neu("media", kind="animation", file="FST178B.ACE", index=0)
    opfer = e.geld("=money/2")
    heil = e.le("=le_max")
    t1 = e.text("E1")
    tb = e.tagebuch("A118")
    m.o1 >> opfer
    e.kette(opfer, ani2, t1, heil, tb)
    return ani, [m.o2, tb.port("out")]


# ---------------------------------------------------------------------------------------------------------------------
# A97, viertes Talentpaket (Nutzerentscheidungen 18.12.2026, docs/analyse/5_ENTWUERFE_TALENTE.md)
KOERPERBEHERRSCHUNG = 11
SCHLEICHEN = 13
SELBSTBEHERRSCHUNG = 15
FESSELN = 27
TIERKUNDE = 30
WILDNISLEBEN = 31
ALTE_SPRACHEN = 33
GOETTER = 36
GIFT_HEILEN = 44
KRANKHEIT_HEILEN = 45
GESCHICHTE = 35
WUNDEN_HEILEN = 46
GEFAHRENSINN = 50
SINNESSCHAERFE = 51
FACKELN = (22, 65)
ANTI_KRANKHEIT = 223
EDELSTEIN = 320
JAEHZORN = "temper"
RONDRA = 2


def seil_da():
    """Bedingungen „Seil oder Stabzauber Seil“ (mit oder=True): Seil (121) in der Gruppe oder ein Magierstab ab Stufe 3."""
    return C.item(SEIL), C.wert("staff_level", "best", ">=", 3)


# SB-8 (Nutzerentscheidung 18.12.2026): Wer eigentlich Wundfieber bekäme, hat zu 20 % stattdessen etwas in der Wunde
# stecken – ein anderer Held holt es heraus (Wunden heilen −2), der Verwundete hält still (Selbstbeherrschung −3, nach einer
# misslungenen Behandlung +5); gelingt das Stillhalten, bleibt das Wundfieber aus. {held} = Verwundeter, {heiler} = Helfer.
FREMDKOERPER_ANTEIL = 20
FREMDKOERPER_EVENT = "Fremdkoerper"
FREMDKOERPER = {
    "auftakt": "Die Wunde von {held} will sich nicht schließen. Die Ränder sind gerötet und heiß, und tief darin schimmert "
               "etwas Dunkles – irgendetwas steckt noch in der Wunde. Ein Splitter, ein Fetzen Stoff, ein Krümel Erde: Bleibt "
               "es dort, wird sich die Wunde entzünden. Wer soll versuchen, es herauszuholen?",
    "allein": "Allein kommt {held} nicht an die Stelle heran. {hero_er} stochert mit den Fingern in der Wunde, doch was "
              "darin steckt, sitzt zu tief. Schon am Abend ist die Wunde geschwollen und heiß – sie hat sich entzündet.",
    "geschickt": "{heiler} wäscht die Wunde aus, setzt die Klinge an und bekommt das Ding mit einem schnellen, sicheren "
                 "Schnitt zu fassen. Doch auch so ist es eine Qual: {held} muss stillhalten, während {heiler} in der Wunde "
                 "sucht.",
    "ungeschickt": "{heiler} stochert mit unsicheren Fingern in der Wunde herum, setzt zweimal neu an, und jedes Mal reißt "
                   "das Fleisch ein wenig weiter auf. {held} beißt auf einen Lederriemen, der Schweiß rinnt {hero_ihm} über "
                   "die Stirn.",
    "still": "{held} hält still, bis alles vorbei ist. Endlich zieht {heiler} einen schwarzen Splitter heraus, und frisches, "
             "sauberes Blut quillt nach. Die Wunde wird gut verheilen.",
    "zuckt": "Im entscheidenden Augenblick zuckt {held} zurück. Der Splitter bricht ab, ein Rest bleibt tief im Fleisch "
             "stecken. Schon am Abend ist die Wunde geschwollen und heiß – sie hat sich entzündet.",
}


def fremdkoerper(e, h):
    """SB-8: der Ablauf am Verwundeten (Knoten h). Liefert (Eingang, Ausgang)."""
    t = e.text(eigen=FREMDKOERPER["auftakt"].format(held=h.held))
    heiler = e.held("choose", ohne=h)
    t >> heiler
    aus = e.notiz("weiter")
    krank = e.zustand("wound_fever", ziel="ref", ref=h)
    krank >> aus
    heiler.none >> e.text(eigen=FREMDKOERPER["allein"].format(held=h.held, hero_er=_p(h, "Er"))) >> krank
    beh = e.probe("skill", WUNDEN_HEILEN, mod=-2, wer="ref", ref=heiler)
    heiler >> beh
    leicht = e.probe("skill", SELBSTBEHERRSCHUNG, mod=-3, wer="ref", ref=h)
    schwer = e.probe("skill", SELBSTBEHERRSCHUNG, mod=5, wer="ref", ref=h)
    beh.success >> e.text(eigen=FREMDKOERPER["geschickt"].format(held=h.held, heiler=heiler.held)) >> leicht
    beh.fail >> e.text(eigen=FREMDKOERPER["ungeschickt"].format(held=h.held, heiler=heiler.held, hero_ihm=_p(h, "ihm"))) >> schwer
    still = e.text(eigen=FREMDKOERPER["still"].format(held=h.held, heiler=heiler.held))
    zuckt = e.text(eigen=FREMDKOERPER["zuckt"].format(held=h.held))
    for pr in (leicht, schwer):
        pr.success >> still
        pr.fail >> zuckt
    still >> aus
    zuckt >> krank
    return t, aus


def wundfieber(e, h, chance):
    """Wundfieber mit chance % für den Helden des Knotens h; A97 modern (SB-8) davon 20 % der Fremdkörper. Liefert (Eingang,
    Ausgang)."""
    mehr = mehr_inhalt(e)
    aus = e.notiz("weiter")
    mehr.false >> e.zustand("wound_fever", ziel="ref", ref=h, chance=chance) >> aus
    z = e.zufall(chance)
    mehr.true >> z
    z.port("else") >> aus
    z2 = e.zufall(FREMDKOERPER_ANTEIL)
    z.b1 >> z2
    z2.port("else") >> e.zustand("wound_fever", ziel="ref", ref=h) >> aus
    ein, raus_ = fremdkoerper(e, h)
    z2.b1 >> ein
    raus_ >> aus
    return mehr, aus


def alle_klettern(e, mod, text_rutscht, schaden="1W6", grenze=1):
    """Jeder Held klettert (Klettern mod); wer scheitert, rutscht ab: text_rutscht(held, pronomen) und schaden LE (mindestens
    grenze LE bleiben). Liefert (Eingang, Ausgang)."""
    r = e.je_held(100)
    pr = e.probe("skill", KLETTERN, mod=mod, wer="ref", ref=r)
    r.hit >> pr
    pr.fail >> e.text(eigen=text_rutscht(r.held, lambda f: _p(r, f))) >> e.le("-" + schaden, ziel="ref", ref=r, grenze=grenze)
    return r, r.port("after")
