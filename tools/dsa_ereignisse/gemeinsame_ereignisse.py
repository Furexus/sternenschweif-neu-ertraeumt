"""Gemeinsame Ereignisse, die andere Ereignisse wie ein Unterprogramm anspringen (Knoten `jump` mit `return`).

gemeinsam.devt:
  NPC-Abschied: der Begleiter verlässt die Gruppe, wenn `game_npc_farewell_pending` („Abschied fällig“) es
  verlangt. Aufrufer setzen `game_npc_farewell_pending` (meist 0x63) und springen hierher; das Original prüft das außerdem
  laufend, sobald sich `game_npc_farewell_pending` ändert, und aus Tempel, Lager und NPC-Aufnahme – Godot: Merkerauslöser.
  Tageswechsel: die Merker der Ereignisse, die der Tageswechsel fortschreibt (Lowanger Tage, Gavron, Gashok …).
  Stundentakt: Qualm in Binge 5, Vinsalters Stunden.
  8-Uhr-Sold (mit dem 8-Uhr-Signal): der Sold der Söldnerin Korima.
"""

from bau import REISE, C, Datei
import gemeinsam as G

DOKU = "docs/regeln/ENGINE_FUNKTIONEN.md (NPC-Abschied, Zeitauslöser)"
LOWANGEN_TAGE = "game_days_since_stone_lost"
GAVRON = "lowangen_gavron_pursuit_stage"
FAELLIG = "game_npc_farewell_pending"
VINSALTER_STUNDEN = "lowangen_vinsalter_joined"


def ueber_eis_ende(d):
    e = d.ereignis("UeberEis-Ende", "Der Zauber Über Eis lässt nach", wo="Merkerauslöser: Über Eis ist bei den Helden abgelaufen",
                   notiz="Bewusste Abweichung (Nutzerentscheidung 27.11.2026): Über Eis wirkt einen Tag auf alle Helden wie Schneeschuhe. "
                         "Läuft es ab, setzt ConditionRules den Merker port_ice_walk_fading; dieses Ereignis meldet es und bietet an, den "
                         "Zauber zu erneuern (Engine cast_spell 32, nur wenn ihn jemand wirken kann). Hat schon wieder jemand Über Eis, "
                         "bleibt es still.")
    st = e.start()
    st.d["clock"] = {"flag": "port_ice_walk_fading", "op": "==", "value": 1}
    w = e.wenn(C.zaehler("port_ice_walk_fading", "==", 1))
    st >> w
    zurueck = e.zaehler("port_ice_walk_fading", 0, op="set")
    w.true >> zurueck
    noch = e.wenn(C.zustand("ice_walk"))
    zurueck >> noch
    t1 = e.text(eigen='Bei jedem Schritt kriecht Euch nun eine leise Kälte in die Füße. Was eben noch federnd und sicher war, fühlt sich plötzlich schwer und klamm an, und unter den Sohlen spürt Ihr wieder jeden Stein und jede glatte Stelle des Weges. Das feine Knistern, das Euch seit gestern begleitet hat, ist verstummt.')
    t2 = e.text(eigen='Der Zauber Über Eis lässt langsam nach.')
    noch.false >> t1 >> t2
    kann = e.wenn(C.engine("spell_castable", 32))
    t2 >> kann
    m = e.mc("=Den Zauber erneuern", "=Nichts tun")
    kann.true >> m
    m.o1 >> e.engine("cast_spell", 32)


def npc_abschied(d):
    e = d.ereignis("NPC-Abschied", "Ein Begleiter verabschiedet sich", wo="Sprung mit Rückkehr aus BZ1-2, BZ3-1 (`game_npc_farewell_pending` vorher gesetzt)",
                   notiz="Je NPC ein Zweig, nur wenn er marschfähig ist oder `game_npc_farewell_pending` ≥ 0x63. Ab `game_npc_farewell_pending` ≥ 2 verlässt er die Gruppe; "
                         "den Text gibt es nur, wenn er verfügbar ist. Krieger der Orkhöhle (Praiodan, der Gestaltenwandler) erst ab 0x63 und nur nach "
                         "Rückfrage: er saugt dem Helden mit der meisten LE alles bis auf 6 LE ab. Tagebuch GL379 bzw. die Sondertexte; "
                         "bei `game_npc_farewell_pending` = 0x7F (Gruppenwechsel) schreibt Agdan nichts. Das Original prüft den ersten NPC jeder Gruppe; der Port hat "
                         "einen Begleiter. Die Fledermaus-Animation des Gestaltenwandlers (20 Bilder) fehlt noch.")
    st = e.start()
    st.d["clock"] = {"flag": "game_npc_farewell_pending", "op": ">=", "value": 2}
    faellig = e.wenn(C.zaehler(FAELLIG, ">=", 2))
    st >> faellig
    zuvor = faellig.true
    for npc in ("thurazz", "ingramosch", "orc_cave_warrior", "helen", "agdan", "antharon", "mercenary", "vinsalter"):
        dabei = e.wenn(C.npc(npc))
        zuvor >> dabei
        zuvor = dabei.false
        geht = e.wenn(C.npc(npc, zustand="available"), C.zaehler(FAELLIG, ">=", 0x63), oder=True)
        dabei.true >> geht
        if npc == "orc_cave_warrior":
            _praiodan(e, geht.true)
            continue
        verf = e.wenn(C.npc(npc, zustand="available"))
        geht.true >> verf
        text = {"thurazz": "GL437", "vinsalter": "GL438"}.get(npc, "GL439")
        tagebuch = e.tagebuch("GL380") if npc == "thurazz" else None if npc == "ingramosch" else e.tagebuch("GL379", args=[f"{{companion:{npc}}}"])
        if npc == "agdan":
            gruppenwechsel = e.wenn(C.zaehler(FAELLIG, "==", 0x7F))
            schreiben = tagebuch
            tagebuch = gruppenwechsel
            gruppenwechsel.false >> schreiben
        geh = e.npc("leave", npc)
        if npc == "vinsalter":
            geh >> e.zaehler(VINSALTER_STUNDEN, 0, op="set") >> e.zaehler("lowangen_dragan_quests_done", 1, op="set")
        weiter = tagebuch if tagebuch is not None else geh
        verf.true >> e.text(text, args=[f"{{companion:{npc}}}"] if text == "GL439" else None) >> weiter
        verf.false >> weiter
        if tagebuch is not None:
            if npc == "agdan":
                tagebuch.true >> geh
                schreiben >> geh
            else:
                tagebuch >> geh


def _praiodan(e, ein):
    """Der Gestaltenwandler: ab `game_npc_farewell_pending` = 0x63 Rückfrage (GL452), dann Händedruck (GL453, beim Gruppenwechsel GL387) mit dem
    Helden mit der meisten LE (ohne NPC), der bis auf 6 LE ausgesaugt wird (GL454); Tagebuch GL381."""
    npc = "orc_cave_warrior"
    sofort = e.wenn(C.zaehler(FAELLIG, ">=", 0x63))
    ein >> sofort
    verf = e.wenn(C.npc(npc, zustand="available"))
    sofort.true >> verf
    t, m = e.janein("GL452")
    verf.true >> t
    opfer = e.held("best", nach=("value", "le"), kein_npc=True)
    m.o1 >> opfer
    verf.false >> opfer
    stark = e.wenn(C.wert("le", opfer, ">", 6))
    opfer >> stark
    hand = e.wenn(C.zaehler(FAELLIG, "==", 0x7F))
    stark.true >> hand
    saugen = e.le("=6", ziel="ref", ref=opfer)
    hand.true >> e.text("GL387", args=[opfer.held, f"{{hero:{opfer.id}:seine}}"]) >> saugen
    hand.false >> e.text("GL453", args=[opfer.held, f"{{hero:{opfer.id}:seine}}"]) >> saugen
    tb = e.tagebuch("GL381")
    saugen >> e.text("GL454", args=[f"{{hero:{opfer.id}:gen}}"]) >> tb
    stark.false >> tb
    opfer.none >> tb
    tb >> e.npc("leave", npc)


def tageswechsel(d):
    """Merker, die der Tageswechsel fortschreibt (die Tabellen der Märkte, Betten und Hausverbote macht Godot selbst:
    TradeSystem, InnSystem)."""
    e = d.ereignis("Tageswechsel", "Der Tageswechsel", wo="täglich um 0:00 (Zeitauslöser)",
                   notiz="`kvirasim_elsurion_quest_state` 2 → 3 → 1; Gavron `lowangen_gavron_pursuit_stage` (negativ, außer 0xfc) −1, bei 0xfd wieder 0; Feilschpatzer im Laden := 0; `lowangen_vinsalter_answered_today` > 0 → 0; `game_murder_pursuit_days` > 1 → −1; "
                         "in Lowangen `game_days_since_stone_lost` ≠ 0 → +1, ab 12 Spielende (LW24-Spielende); `tiefhusen_drunkard_state` 1 → 0; `blut1_beer_drunk_today` := 0; `gashok_ritual_state` 1 → 0. Die Hausverbote der "
                         "Tempel, Schmieden und Läden löscht Godot (TradeSystem).")
    st = e.start()
    st.d["clock"] = {"at": "00:00"}
    # `kvirasim_elsurion_quest_state`: 2 → 3, 3 → 1
    zwei = e.wenn(C.zaehler("kvirasim_elsurion_quest_state", "==", 2))
    drei = e.wenn(C.zaehler("kvirasim_elsurion_quest_state", "==", 3))
    gavron = e.wenn(C.zaehler(GAVRON, ">=", 0x80), C.zaehler(GAVRON, "!=", 0xFC))
    st >> zwei
    zwei.true >> e.zaehler("kvirasim_elsurion_quest_state", 3, op="set") >> gavron
    zwei.false >> drei
    drei.true >> e.zaehler("kvirasim_elsurion_quest_state", 1, op="set") >> gavron
    drei.false >> gavron
    rest = e.notiz("Der Feilschpatzer im Laden gehört zum Handel; den Tag regelt Godot (TradeRules.daily).")
    fd = e.wenn(C.zaehler(GAVRON, "==", 0xFD))
    # A61 (G20.3, Forum C-10, Nutzerentscheidung 02.12.2026): modern keine Pause – Gavron ist am nächsten Abend wieder da
    pause = e.wenn(C.regel("gavron_pauses"))
    gavron.true >> pause
    pause.true >> e.zaehler(GAVRON, -1) >> fd
    pause.false >> e.zaehler(GAVRON, 0, op="set") >> rest
    fd.true >> e.zaehler(GAVRON, 0, op="set") >> rest
    fd.false >> rest
    gavron.false >> rest
    cd = e.wenn(C.zaehler("lowangen_vinsalter_answered_today", ">", 0), C.zaehler("lowangen_vinsalter_answered_today", "<", 0x80))
    rest >> cd
    mord = e.wenn(C.zaehler("game_murder_pursuit_days", ">", 1), C.zaehler("game_murder_pursuit_days", "<", 0x80))
    cd.true >> e.zaehler("lowangen_vinsalter_answered_today", 0, op="set") >> mord
    cd.false >> mord
    tage = e.wenn(C.zaehler(LOWANGEN_TAGE, "!=", 0), C.welt("location", "LOWANGEN"))
    mord.true >> e.zaehler("game_murder_pursuit_days", -1) >> tage
    mord.false >> tage
    schluss = e.wenn(C.zaehler("tiefhusen_drunkard_state", "==", 1))
    ende = e.wenn(C.zaehler(LOWANGEN_TAGE, ">", 11))
    tage.true >> e.zaehler(LOWANGEN_TAGE, 1) >> ende
    tage.false >> schluss
    ende.false >> schluss
    rest2 = e.zaehler("blut1_beer_drunk_today", 0, op="set")
    schluss.true >> e.zaehler("tiefhusen_drunkard_state", 0, op="set") >> rest2
    schluss.false >> rest2
    ritual = e.wenn(C.zaehler("gashok_ritual_state", "==", 1))
    rest2 >> ritual
    ritual.true >> e.zaehler("gashok_ritual_state", 0, op="set")
    # ab Tag 12 ist der Salamanderstein verloren (→ Spielende)
    ende.true >> e.sprung("LW24-Spielende", datei=("stadt_lowangen.devt", "lowangen"))


def stundentakt(d):
    """Qualm in Binge 5 −1; Vinsalters Stunden (+1, solange er dabei und nicht in Haft ist; bei 30 geht er)."""
    e = d.ereignis("Stundentakt", "Jede volle Stunde", wo="stündlich (Zeitauslöser)",
                   notiz="Die Abklingzähler der Gesprächspartner in den Tavernen zählt der Gesprächsläufer (G6.6); "
                         "die Fackeln am Relief (`binge2_relief_torches_burning`) das Ereignis binge.BA-4.")
    st = e.start()
    st.d["clock"] = {"every_minutes": 60}
    vinsalter = e.wenn(C.zaehler(VINSALTER_STUNDEN, "!=", 0), C.npc("vinsalter"))
    e.kette(st, e.zaehler("binge5_smoke_hours", -1, min=0), vinsalter)
    dreissig = e.wenn(C.zaehler(VINSALTER_STUNDEN, "==", 30))
    vinsalter.true >> e.zaehler(VINSALTER_STUNDEN, 1) >> dreissig
    dreissig.true >> e.zaehler(FAELLIG, 99, op="set")


def sold(d):
    """um 8 Uhr will die Söldnerin Korima (NPC 7) ihren Sold, 1 Silber (10 H); reicht das Geld nicht, geht sie."""
    e = d.ereignis("8-Uhr-Sold", "Der Sold der Söldnerin", wo="täglich um 8:00 (Zeitauslöser), solange Korima verfügbar ist",
                   notiz="POISON.LTX 43 (Sold gezahlt) bzw. 48 (kein Geld: `game_npc_farewell_pending` := 99, sie verlässt die Gruppe).")
    st = e.start()
    st.d["clock"] = {"at": "08:00"}
    da = e.wenn(C.npc("mercenary", zustand="available"))
    st >> da
    geld = e.wenn(C.geld(">=", 10))
    da.true >> geld
    e.kette(geld.true >> e.geld("-10"), e.text("PO43"))
    e.kette(geld.false >> e.text("PO48"), e.zaehler(FAELLIG, 99, op="set"), e.sprung("NPC-Abschied", zurueck=True))


def fremdkoerper(d):
    e = d.ereignis(G.FREMDKOERPER_EVENT, "A97: Etwas steckt in der Wunde",
                   wo="Code: Wunden heilen misslingt und der Patient bekäme Wundfieber (HealingSkillsDSA2.heal_wounds), A97 modern mit 20 %",
                   notiz="SB-8 (Nutzerentscheidung 18.12.2026): Held des Aufrufs = der Verwundete. Ein anderer Held holt es heraus "
                         "(Wunden heilen −2), der Verwundete hält still (Selbstbeherrschung −3, nach misslungener Behandlung +5); "
                         "gelingt das Stillhalten, bleibt das Wundfieber aus. Dieselbe Folge steht in den Ereignissen mit Wundfieber "
                         "(gemeinsam.wundfieber).")
    st = e.start()
    h = e.held("trigger")
    st >> h
    ein, _ = G.fremdkoerper(e, h)
    h >> ein


def datei():
    d = Datei("gemeinsam", "static", kuerzel=dict(REISE, PO="POISON.LTX"), prefix="gemein", doku=DOKU)
    npc_abschied(d)
    tageswechsel(d)
    stundentakt(d)
    sold(d)
    ueber_eis_ende(d)
    fremdkoerper(d)
    return d
