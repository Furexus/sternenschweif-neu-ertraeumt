"""Dialogbäume des Originals (binäre TLK) als Gespräche (.dtlk) – aufgerufen aus gespraeche.py.

Aufbau der Datei: tools/tlk_skript.py (lade_baum). Ablauf in der Engine:
Zustand → Text mit bis zu drei Antworten (Platzhalter füllt der Formatierer) →
Zustandsskript (mit Archiv, Partner, Zustand), wenn das Bit 0x8000 gesetzt oder kein Text da
ist → Folgezustand: die gewählte Antwort, sonst das Ziel des Skripts, sonst Ziel 1. 0xff = Ende.

Abbildung: je Partner ein Gespräch ohne Stichwörter und Antworten – es endet, wenn der Baum endet;
Begrüßung → Zustand 0. Je Zustand: [vor: Formatierer] → Text → [Skript] → Auswahl bzw. Folgezustand.
Das Skript steht vor der Auswahl (im Original läuft es nach der Wahl; Skripte, die den Folgezustand
bestimmen, haben keine Antworten, bei den übrigen wirkt so nur der Sprecherwechsel einen Text früher).

Skripte: nach docs/regeln/ORTE_UND_EREIGNISSE.md („Dialogbäume“) und docs/regeln/DUNGEONS.md
(SWAMP, BLUT), GOLEM2 nach dem Skript mit Archiv 0x13c.
"""

import sys

from bau import WURZEL, C, Ausgang
import gemeinsam as G

sys.path.insert(0, str(WURZEL / "tools"))
import tlk_skript  # noqa: E402

TLK = WURZEL / "extracted" / "STAR" / "TLK"


def ausgaenge(*x):
    """Knoten → sein Ausgang „weiter“; Ausgänge bleiben."""
    return [a if isinstance(a, Ausgang) else a.port("out") for a in x]


# Forum D-01 (Nutzerentscheidung 12.12.2026, fest): (TLK, absolute Textnummer) → eigener Satz direkt nach diesem Zustandstext
ANHANG = {
    ("LOW59.TLK", 13): "„Von den Blutzinnen aus müsst Ihr Euch nach Norden halten. Tjolmar liegt nordwestlich von hier, noch ein "
                       "gutes Stück hinter Tiefhusen.“",
}


class Baum:
    """Baut einen Partner eines Dialogbaums als Gespräch."""

    def __init__(self, d, tlk, nr, titel, wo, notiz=""):
        self.tlk, self.nr = tlk, nr
        partner, self.texte = tlk_skript.lade_baum((TLK / tlk).read_bytes())
        self.p = partner[nr]
        self.offen = []          # (Ausgang, Zustand): erst nach dem Bau aller Zustände verbinden
        self.ctx = {}            # Knoten, die spätere Zustände brauchen (z. B. ein bestimmter Held)
        eid = f"{tlk[:-4]}_{nr}" if len(partner) > 1 else tlk[:-4]
        self.e = d.ereignis(eid, titel, notiz=f"Dialogbaum {tlk}, Partner {nr} (Ablauf: Kopf von gespraeche_baeume.py). {notiz}".strip())
        st = self.e.gespraech("", bild=self.p["bild"], dsa={"tlk": tlk, "partner": nr}, wo=wo)
        del st.d["name"]
        if self.p["name"] != 0xFFFF:                     # 0xFFFF: Partner ohne Namen (Torwache LOW54)
            st.d["name_ref"] = [{"file": tlk, "index": self.p["name"]}]

    # ------------------------------------------------------------ Hilfen
    def t(self, rel):
        """Text relativ zum ersten Text des Partners → absolute Textnummer der Datei."""
        return self.p["text0"] + rel

    def text(self, *absolut, args=None):
        return self.e.tlk(self.tlk, *absolut, args=args)

    def tagebuch(self, absolut, args=None):
        k = self.e._neu("diary", text_ref=[{"file": self.tlk, "index": absolut}])
        if args:
            k.d["text_args"] = list(args)
        return k

    def zu(self, ausgang, z):
        """Ausgang → Zustand z (0xff = Ende: Ausgang bleibt offen)."""
        if z != 0xFF:
            self.offen.append((ausgang, z))

    def kette(self, *knoten):
        """Kette über „weiter“ → (erster, [Ausgang des letzten])."""
        k = [x for x in knoten if x is not None]
        self.e.kette(*k)
        return k[0], ausgaenge(k[-1])

    def sprecher(self, bild=None, titel=None):
        """Sprecherwechsel: neues Porträt (HEADS.NVF) und/oder Titel (Textnummer der Datei)."""
        d = {}
        if bild is not None:
            d["portrait"] = {"file": "HEADS.NVF", "index": bild}
        if titel is not None:
            d["name_ref"] = [{"file": self.tlk, "index": titel}]
        return self.e._neu("speaker", **d)

    def mc(self, antworten):
        return self.e._neu("mc", options=[{"id": f"o{i}", "text_ref": [{"file": self.tlk, "index": self.t(a)}], "requires": None, "unavailable": "hide"}
                                          for i, a in enumerate(antworten, 1)])

    # ------------------------------------------------------------ Bau
    def bauen(self, skripte=None, vor=None, args=None, mehr=None):
        """Teile eines Zustands liefern (erster Knoten, [Ausgänge]); Ausgänge None: der Teil verbindet seine Folgezustände
        selbst (baum.zu) und muss der letzte sein.
          skripte = {Zustand: f(baum, zustand)}  Zustandsskript
          vor     = {Zustand: f(baum, zustand)}  vor dem Text (Formatierer, z. B. eine Probe oder ein Held für %s)
          args    = {Zustand: f(baum) → [Platzhalter]}  %s/%d des Zustandstexts
          mehr    = {Zustand: [(eigener Text, [Bedingungen], f(baum, Ausgang))]}  zusätzliche Antworten (A97) hinter denen
                    des Originals; f verbindet den Ausgang selbst (baum.zu für einen Zustand)"""
        skripte, vor, args, mehr = skripte or {}, vor or {}, args or {}, mehr or {}
        wurzel = {}
        for zi, z in enumerate(self.p["zustaende"]):
            teile = []
            if zi in vor:
                teile.append(vor[zi](self, zi))
            if z["tt"] != 0xFFFF:
                nr = self.t(z["tt"] & 0x7FFF)
                k = self.text(nr, args=args[zi](self) if zi in args else None)
                if (self.tlk, nr) in ANHANG:
                    teile.append(self.kette(k, self.e.text(eigen=ANHANG[self.tlk, nr])))
                else:
                    teile.append((k, ausgaenge(k)))
            if zi in skripte:
                teile.append(skripte[zi](self, zi))
            antworten = [(k, a) for k, a in enumerate(z["antworten"]) if a]
            if antworten:
                m = self.mc([a for _, a in antworten])
                teile.append((m, None))
                for i, (k, _) in enumerate(antworten, 1):
                    self.zu(m.port(f"o{i}"), z["ziele"][k])
                for i, (text, bed, f) in enumerate(mehr.get(zi, []), len(antworten) + 1):
                    m.d["options"].append({"id": f"o{i}", "text": text, "unavailable": "hide",
                                           "requires": {"combine": "and", "conditions": bed} if bed else None})
                    f(self, m.port(f"o{i}"))
                # Abbruch der Antwortwahl (Esc): Partnerangabe f ≠ 0 beendet das Gespräch, f = 0 geht
                # zum Ziel der ersten Antwort (G15 R47)
                m.d["cancelable"] = True
                if self.p["f"] == 0:
                    self.zu(m.port("cancelled"), z["ziele"][0])
            if not teile:
                raise ValueError(f"{self.tlk} P{self.nr} Z{zi}: leerer Zustand")
            offen = []
            for i, (a, aus) in enumerate(teile):
                for x in offen:
                    x >> a
                if aus is None and i < len(teile) - 1:
                    raise ValueError(f"{self.tlk} P{self.nr} Z{zi}: Teil mit eigenen Folgezuständen ist nicht der letzte")
                offen = aus or []
            for x in offen:
                self.zu(x, z["ziele"][0])
            wurzel[zi] = teile[0][0]
        self.e.start().greeting >> wurzel[0]
        for ausgang, z in self.offen:
            ausgang >> wurzel[z]
        # Zustände, die im Original nie erreicht werden, weglassen (Notiz)
        nodes = self.e.daten["nodes"]
        st, erreicht = ["start"], set()
        while st:
            x = st.pop()
            if x not in erreicht:
                erreicht.add(x)
                st += [t for t in nodes[x].get("next", {}).values() if t]
        tote = sorted(zi for zi, k in wurzel.items() if k.id not in erreicht)
        for nid in [n for n in nodes if n not in erreicht]:
            del nodes[nid]
        if tote:
            self.e.daten["notes"] += " Im Original unerreichbar (weggelassen): " + ", ".join(f"Z{z}" for z in tote) + "."
        return self


# ---------------------------------------------------------------- Bausteine
def wahl(bedingung, z_wahr, z_falsch):
    """Skript, das nur den Folgezustand wählt."""
    def f(b, z):
        w = b.e.wenn(*bedingung) if isinstance(bedingung, list) else b.e.wenn(bedingung)
        b.zu(w.true, z_wahr)
        b.zu(w.false, z_falsch)
        return w, None
    return f


def wahl_oder(bedingungen, z_wahr, z_falsch):
    """Skript, das den Folgezustand wählt: z_wahr, wenn eine der Bedingungen gilt."""
    def f(b, z):
        w = b.e.wenn(*bedingungen, oder=True)
        b.zu(w.true, z_wahr)
        b.zu(w.false, z_falsch)
        return w, None
    return f


def schritte(*bauer):
    """Skript als Kette (bauer = Funktionen baum → Knoten)."""
    return lambda b, z: b.kette(*[x(b) for x in bauer])


def sprecher(bild=None, titel=None):
    return lambda b, z: b.kette(b.sprecher(bild, titel))


def spielende(b, z):
    """Skript: Spielende (Gefangenschaft)."""
    return b.e.ende(spielende=True), None


def text_spielende(nr):
    """Skript: Ausgabe eines Texts der Datei, dann Spielende (Gefangenschaft)."""
    def f(b, z):
        t = b.text(nr)
        t >> b.e.ende(spielende=True)
        return t, None
    return f


def nacheinander(*teile):
    """Teile eines Zustands (f(baum, zustand) → (Eingang, [Ausgänge])) hintereinander als ein Teil."""
    def f(b, z):
        erster, offen = None, []
        for t in teile:
            ein, aus = t(b, z)
            for x in offen:
                x >> ein
            erster = erster or ein
            offen = aus
        return erster, offen
    return f


def einschub(frage, weiter_text, ziel, resp=None, sens=None):
    """A97 (Z-14): Respondami/Sensibar als Teil eines Zustands (gemeinsam.wahrheit_einschub)."""
    return lambda b, z: G.wahrheit_einschub(b.e, frage, weiter_text, ziel, resp, sens)


def erster_held(schluessel):
    """vor: erster marschfähiger Held → ctx[schluessel] (für %s und das Skript desselben Zustands)."""
    def f(b, z):
        h = b.e.held("first")
        b.ctx[schluessel] = h
        return h, ausgaenge(h, h.none)
    return f


def held(schluessel):
    return lambda b: [b.ctx[schluessel].held]


def probe_ch(mod, z_gut, z_schlecht):
    """Charisma-Probe des ersten marschfähigen Helden (kein Held: misslungen)."""
    def f(b, z):
        e = b.e
        h = e.held("first")
        p = e.probe("attribute", "charisma", mod=mod, wer="ref", ref=h)
        h >> p
        b.zu(p.success, z_gut)
        b.zu(p.fail, z_schlecht)
        b.zu(h.none, z_schlecht)
        return h, None
    return f


def kampf(nr, gewonnen=None, anzahl=None, param=None):
    """Kampf; gewonnen = Zustand nach dem Sieg (sonst endet das Gespräch)."""
    def f(b, z):
        k = b.e.kampf(nr, anzahl=anzahl, param=param)
        if gewonnen is not None:
            b.zu(k.won, gewonnen)
        return k, None
    return f


# ---------------------------------------------------------------- L_STREET (LW3, LW4)
def l_street_gassenwissen(b, z):
    """Formatierer P0 Z1: Gassenwissen +12 des ersten marschfähigen Helden; misslungen → Bande `lowangen_beggar_gang_size` := `lowangen_beggar_gang_size`/2 + 1."""
    e = b.e
    h = e.held("first")
    p = e.probe("skill", 22, mod=12, wer="ref", ref=h)
    h >> p
    halb = e.zaehler("lowangen_beggar_gang_size", "lowangen_beggar_gang_size/2+1", op="set")
    p.fail >> halb
    return h, ausgaenge(p.success, halb, h.none)


def waffen_abnehmen(e, prozent):
    """Waffenabnahme der Lowanger Garde (mit Anteil n, L_STREET und LOW53A): n = 0 → jeder Held behält seine erste Waffe samt
    Munition, alle anderen Waffen gehen; n > 0 → aus den Rucksäcken aller Helden geht die erste nicht persönliche Waffe immer,
    jede weitere mit n %, je Platz ein Stück."""
    if prozent == 0:
        return e.abnehmen({"kinds": ["weapon"], "keep_first_weapon": True}, alle_helden=True)
    return e.abnehmen({"kinds": ["weapon"], "slots": "backpack", "keep_personal": True, "chance_after_first": prozent}, alle_helden=True)


def l_street_flucht(b, z):
    """P1 Z3: W(Gardisten) ≤ 2 → Z4, 3–4 → Z5, sonst Z6."""
    e = b.e
    wurf = e.zaehler("tmp_flight_roll", "rnd(lowangen_patrol_guard_count)", op="set")
    w2 = e.wenn(C.zaehler("tmp_flight_roll", "<=", 2))
    w4 = e.wenn(C.zaehler("tmp_flight_roll", "<=", 4))
    wurf >> w2
    b.zu(w2.true, 4)
    w2.false >> w4
    b.zu(w4.true, 5)
    b.zu(w4.false, 6)
    return wurf, None


# A97 (T-01, Nutzerentscheidung 15.12.2026): sich herausreden – jeder Held legt eine Probe auf Lügen ab, erschwert um
# (Waffen − 10) / 3; wer sie schafft, behält seine Waffen (10 AP, nur beim ersten Mal); wer beim Lügen ertappt wird, verliert
# alle Waffen, auch die getragenen (Nutzerentscheidung 18.12.2026)
LUEGEN = 23
LUEGE_ANTWORT = "„Die Waffen sind für den Händler am Markt bestimmt.“"
LUEGE_AP = 10
LUEGE_TEXTE = {
    "frage": "Der Hauptmann hebt die Augenbrauen. „So, so. Und welcher Händler soll das sein?“ Einer nach dem anderen müsst "
             "Ihr Rede und Antwort stehen.",
    "gelungen": "{held} erzählt so überzeugend von einem Krämer am Markt und seinen Lieferschwierigkeiten, dass der Hauptmann "
                "nur abwinkt.",
    "misslungen": "{held} verhaspelt sich. „Händler, ja? Das kannst du dem Magistrat erzählen.“ Die Gardisten nehmen {held} "
                  "alle Waffen ab.",
    "ende": "Der Hauptmann nickt seinen Leuten zu, und die Patrouille zieht weiter.",
}


def l_street_luege(b, ausgang):
    e = b.e
    h = e.jeder()
    e.kette(ausgang >> e.text(eigen=LUEGE_TEXTE["frage"]), e.zaehler("tmp_lie_success", 0, op="set"), h)
    p = e.probe("skill", LUEGEN, mod_expr="max(0, (tmp_weapons-10)/3)", wer="ref", ref=h)
    h.each >> p
    erst = e.wenn(C.flag("lowangen_patrol_lie_ap", False))
    e.kette(p.success >> e.text(eigen=LUEGE_TEXTE["gelungen"].format(held=h.held)), e.zaehler("tmp_lie_success", 1), erst)
    erst.true >> e.ap(LUEGE_AP, ziel="ref", ref=h)
    weg = e.abnehmen({"kinds": ["weapon"]})
    weg.d["hero_ref"] = h.id
    p.fail >> e.text(eigen=LUEGE_TEXTE["misslungen"].format(held=h.held)) >> weg
    gelang = e.wenn(C.zaehler("tmp_lie_success", ">", 0))
    e.kette(h.after, gelang)
    ende = e.text(eigen=LUEGE_TEXTE["ende"])
    gelang.true >> e.setze("lowangen_patrol_lie_ap") >> ende
    gelang.false >> ende


def l_street_kampf158(b, z):
    """P1 Z8: Kampf 158 – gewonnen → Z9; Flucht (Ergebnis 1) → Z3; unterlegen oder unbemerkt (ein einzelner unsichtbarer
    Held) → leise davon (Flucht Modus 3)."""
    e = b.e
    k = e.kampf(158, anzahl="lowangen_patrol_guard_count")
    b.zu(k.won, 9)
    b.zu(k.fled, 3)
    leise = e.engine("guard_escape", 3)
    k.lost >> leise
    k.port("unseen") >> leise
    return k, None


def l_street(d):
    Baum(d, "L_STREET.TLK", 0, "Einige Verfolger", "LW3: 14 Uhr, Bettlerbande").bauen(
        skripte={3: kampf(157, anzahl="lowangen_beggar_gang_size"),
                 4: schritte(lambda b: b.e.item_weg(45, "all"))},
        vor={1: l_street_gassenwissen}, args={1: lambda b: ["{calc:lowangen_beggar_gang_size}"]})
    Baum(d, "L_STREET.TLK", 1, "Eine Patrouille", "LW4: 14 Uhr, Waffenkontrolle",
         notiz="Waffenabnahme (Anteil n) = Item entfernen mit Filter (waffen_abnehmen): bei n = 0 behält jeder Held seine erste Waffe, bei n > 0 geht von "
               "den Rucksackwaffen der Gruppe die erste immer, jede weitere mit n %. Flucht = Engine guard_escape (1 alle entkommen, 2 einige gefasst, 3 still neu platziert).").bauen(
        skripte={3: l_street_flucht,
                 4: schritte(lambda b: b.e.engine("guard_escape", 1)),
                 5: schritte(lambda b: b.e.engine("guard_escape", 2)),
                 6: schritte(lambda b: waffen_abnehmen(b.e, 0), lambda b: waffen_abnehmen(b.e, 30)),
                 7: schritte(lambda b: waffen_abnehmen(b.e, 0)),
                 8: l_street_kampf158,
                 9: schritte(lambda b: b.e.engine("guard_escape", 3))},
        args={0: lambda b: ["{calc:lowangen_patrol_guard_count}"]},
        mehr={2: [("=" + LUEGE_ANTWORT, [C.regel(G.MEHR_SCHALTER, False)], l_street_luege)]})


# ---------------------------------------------------------------- LOW47CD (LW6 Magistrat)
# Die Ehrenbürgerurkunde wurde schon verliehen (Port, Schalter A53, G20.1c)
URKUNDE = "lowangen_honorary_certificate_given"
def magistrat_abgabe(art, grenzen):
    """Waffen bzw. Nahrung abgeben; Wert bzw. Menge → tmp_donation; 0 → Z10, wenig → Z6,
    viel und noch keine Urkunde → Z8, sonst Z7."""
    def f(b, z):
        e = b.e
        if art == "weapons":
            # Waffen: jeder behält seine erste Waffe (mit Munition), alles andere geht ab; Wert in Heller
            abgabe = e.abnehmen({"kinds": ["weapon"], "keep_first_weapon": True})
            letzt = e.zaehler("tmp_donation", abgabe.id, op="set")
            abgabe >> letzt
            abgabe.not_found >> letzt
        else:
            # Nahrung: von den Proviantpaketen jedes Helden bleiben 2 (das Original nimmt nur vom ersten Stapel)
            abgabe = e.zaehler("tmp_donation", 0, op="set")
            jeder = e.jeder()
            abgabe >> jeder
            weg = e.item_weg(45, "hero_items(45) - 2", held=jeder)
            jeder.each >> weg
            weg >> e.zaehler("tmp_donation", weg.id)
            letzt = jeder.port("after")
        null = e.wenn(C.zaehler("tmp_donation", "==", 0))
        wenig = e.wenn(C.zaehler("tmp_donation", "<", grenzen[0]))
        viel = e.wenn(C.zaehler("tmp_donation", ">=", grenzen[1]), C.item(319, vorhanden=False))
        # A53 modern (G20.1c, Forum B-14): die Urkunde nur einmal (Merker URKUNDE, gesetzt in Z9)
        einmal = e.wenn(C.regel("magistrate_certificate_repeat"), C.zaehler(URKUNDE, "==", 0), oder=True)
        letzt >> null
        b.zu(null.true, 10)
        null.false >> wenig
        b.zu(wenig.true, 6)
        wenig.false >> viel
        viel.true >> einmal
        b.zu(einmal.true, 8)
        b.zu(einmal.false, 7)
        b.zu(viel.false, 7)
        return abgabe, None
    return f


def magistrat_urkunde(b, z):
    """Z9: 100 AP je lebendem Held (verteilt), Urkunde (Item 319), Tagebuch T13; CD-Fassung: Zeremonie mit Sprachausgabe,
    im Original nur bei eingeschalteten Untertiteln T16 und T17 – im Port immer (Nutzerentscheidung 03.11.2026, die
    Untertitel-Einstellung gehört zur Oberfläche des Originals). T12 wird nirgends gezeigt."""
    e = b.e
    ap = e.wirkung("ap", "+100*party_size", split=True)
    cd = e.wenn(C.engine("cd_version"))
    e.kette(ap, e.item(319), e.zaehler(URKUNDE, 1, op="set"), b.tagebuch(13), cd)
    # Wie im Original spricht der Magistrat während des ersten Videos: T16 ab Bild 6, T17 ab Bild 58 (7 Bilder je Sekunde),
    # der Text steht unter dem Bild
    rede = e.video("EHRENB_1")
    rede.d["cues"] = [{"at": round(bild / 7, 2), "speech": probe, "text_ref": [{"file": b.tlk, "index": t}]}
                      for bild, probe, t in ((6, 43, 16), (58, 44, 17))]
    urkunde = e.video("EHRENB_2")
    cd.true >> rede >> urkunde
    return ap, ausgaenge(cd.false, urkunde)


def magistrat_ap(normal, bonus, merker, geld=0):
    """Z6/Z7: AP je lebendem Held (verteilt). Das Original hat dazu einen Zweig mit bonus × Helden, der den Merker
    (`lowangen_magistrate_small_bonus_given` bzw. `lowangen_magistrate_large_bonus_given`) voraussetzt, den nur dieser Zweig selbst setzt – tot (G15.4, F30). Gemeint war vermutlich: die
    erste Spende dieser Größe bringt einmal den Bonus. Schalter A36 `magistrate_small_rewards` (an = wie das Original,
    immer normal)."""
    def skript(b, z):
        e = b.e
        regel = e.wenn(C.regel("magistrate_small_rewards"))
        erst = e.wenn(C.flag(merker, False))
        regel.false >> erst
        klein = e.wirkung("ap", f"+{normal}*party_size", split=True)
        gross = e.wirkung("ap", f"+{bonus}*party_size", split=True)
        regel.true >> klein
        erst.false >> klein
        erst.true >> e.setze(merker) >> gross
        if not geld:
            return regel, ausgaenge(klein, gross)
        zahlung = e.geld(f"+{geld}")
        klein >> zahlung
        gross >> zahlung
        return regel, ausgaenge(zahlung)
    return skript


def low47(d):
    kerker = lambda b: b.e.engine("dungeon_jail", 2)
    Baum(d, "LOW47CD.TLK", 0, "Stadtmagister", "LW6: Magistrat (nur CD-Fassung; die Diskettenfassung ruft das leere LOW47.TLK)",
         notiz="Zwei Zweige mit 10 × bzw. 20 × Helden AP setzen `lowangen_magistrate_small_bonus_given`/`lowangen_magistrate_large_bonus_given` voraus, die nur in diesen Zweigen selbst gesetzt werden – im Original "
               "tot (F30). Erreichbar gemacht mit Schalter A36: die erste Spende jeder Größe bringt einmal 10 × bzw. 20 × Helden AP.").bauen(
        skripte={3: magistrat_abgabe("weapons", (2000, 10000)), 4: magistrat_abgabe("food", (50, 200)),
                 5: schritte(kerker), 10: schritte(kerker),
                 6: magistrat_ap(1, 10, "lowangen_magistrate_small_bonus_given"),
                 7: magistrat_ap(2, 20, "lowangen_magistrate_large_bonus_given", geld=25000),
                 8: sprecher(bild=170), 9: magistrat_urkunde})


# ---------------------------------------------------------------- LOW48 (LW7 Ordensburg)
def ordensburg_zwerg(b, z):
    """P1 Z12: Zwerg (Heldentyp 6) verfügbar → Z13 (er fragt nach dem Lohn), sonst Z16."""
    h = b.e.held("first", typen=[6])
    b.ctx["zwerg"] = h
    b.zu(h.port("out"), 13)
    b.zu(h.none, 16)
    return h, None


def ordensburg_geiseln(b, z):
    """P1 Z22: Frage T72 (Ausrüstung umverteilen → Heldenbildschirm), zwei Geiseln wählen (T38/T39, verfügbare eigene Helden);
    sie verlassen die Gruppe vorübergehend (Heldenpool, Namen gemerkt → Knoten hero_away),
    Porträt 172, Tagebuch T67."""
    e = b.e
    frage = b.text(72)
    m = e.mc("=Ja", "=Nein")
    frage >> m
    t38 = b.text(38)
    m.o1 >> e.heldenansicht() >> t38
    m.o2 >> t38
    h1 = e.held("choose", kein_npc=True)
    h2 = e.held("choose", kein_npc=True, ohne=h1)
    b.ctx["geiseln"] = (h1, h2)
    tb = b.tagebuch(67, args=[h1.held, h2.held])
    sp = b.sprecher(bild=172)
    art = e.zaehler(GEISEL_ART, 0, op="set")
    e.kette(t38, h1, e.weg(h1, "hostage_1"), b.text(39), h2, e.weg(h2, "hostage_2"), sp, tb, art)
    h1.none >> sp      # das Original lässt keinen Abbruch zu (es fragt, bis gewählt ist)
    h2.none >> sp
    return frage, ausgaenge(art)


# ---------------------------------------------------------------- A58 (G20.3, Forum C-06): weniger Geiseln
# Nutzerentscheidung 02.12.2026: zwei eigene Helden → eine Geisel, einer → keine, 50 D Pfand (fehlt das Geld, so viel er hat);
# ab drei wie im Original. Zähler GEISEL_ART: 0 = wie im Original (zwei Geiseln), 1 = eine Geisel, 2 = Pfand; PFAND in Heller.
GEISEL_ART = "lowangen_hostage_kind"
PFAND = "lowangen_hostage_pledge"
GEISEL_TEXTE = {
    "angebot_1": "»Ihr seid nur zu zweit – also bleibt einer von Euch hier, während der andere aus der Stadt geht, um einen Vermissten zu suchen. Ist er wieder in Lowangen, steht es Euch beiden frei zu gehen.«",
    "angebot_2": "»Allein, so so. Nun, Euch kann ich schlecht hierbehalten, wenn Ihr den Gesuchten finden sollt. Hinterlegt "
                 "fünfzig Dukaten als Pfand, dann zeige ich Euch den Weg aus der Stadt, um einen Vermissten zu suchen. Ist er wieder hier, bekommt Ihr Euer Geld zurück.«",
    "wahl_1": "»Damit ist alles besprochen. Entscheidet, wer von Euch in unserer Obhut bleibt; kehrt der andere mit Agdan zurück, "
              "könnt Ihr gemeinsam Lowangen verlassen.«",
    "geisel_1": "Während sich ein paar Hinzugekommene um {away:hostage_1} kümmern, begleitet Meister Eolan den anderen hinab in den Keller, ein Gewirr aus engen Gängen.",
    "pfand_ganz": "Ihr zählt Meister Eolan fünfzig Dukaten in die Hand. Er nickt zufrieden und führt Euch hinab in den Keller, ein Gewirr aus engen Gängen.",
    "pfand_teil": "Ihr kratzt alles zusammen, was Ihr bei Euch habt. Meister Eolan runzelt die Stirn, steckt das Geld aber ein: "
                  "»Es muss wohl genügen.« Dann führt er Euch hinab in den Keller, ein Gewirr aus engen Gängen.",
    "tagebuch_1": "Der Weg aus Lowangen ist frei, doch {away:hostage_1} bleibt dafür als Geisel dort. Außerdem sollen wir in den Svelltsümpfen nach einem Agdan Dragenfeld suchen. Ob er dort noch lebt, weiß niemand.",
    "tagebuch_2": "Der Weg aus Lowangen ist frei, doch Meister Eolan verlangt dafür ein Pfand. Außerdem sollen wir in den Svelltsümpfen nach einem Agdan Dragenfeld suchen. Ob er dort noch lebt, weiß niemand.",
    "frei_1": "Meister Eolan hat {away:hostage_1} freigegeben. Jetzt sind wir wieder vollzählig!",
    "frei_2": "Meister Eolan hat uns das Pfand zurückgegeben.",
    "ohne_agdan_1": "Für Dragenfeld kam jede Hilfe zu spät. Unser Gefährte ist dennoch wieder frei, und der Schlüssel bleibt bei uns.",
    "ohne_agdan_2": "Für Dragenfeld kam jede Hilfe zu spät. Meister Eolan hat uns das Pfand dennoch zurückgegeben, und der Schlüssel bleibt bei uns.",
    "geholt_1": "Jemand bringt Euren Gefährten herunter. Meister Eolan zögert kurz und winkt dann ab: »Der Schlüssel gehört Euch. Wir haben noch andere.«",
    "geholt_2": "Meister Eolan legt Euch Euer Pfand hin, zögert kurz und winkt dann ab: »Der Schlüssel gehört Euch. Wir haben noch andere.«",
    "verloren_1": "Euren Gefährten werdet Ihr wohl nicht wiedersehen!",
    "verloren_2": "Euer Pfand seht Ihr wohl nie wieder!",
    "begruessung_1": "Die Wachen bringen Euren Gefährten, und Ihr fallt Euch in die Arme. »Zur Ruine dürft Ihr von nun an, wann immer Ihr wollt«, erklärt Eolan. »Der Schlüssel gehört Euch, wir haben noch andere.«",
    "begruessung_2": "Meister Eolan reicht Euch Euer Pfand zurück. »Zur Ruine dürft Ihr von nun an, wann immer Ihr wollt«, erklärt er. »Der Schlüssel gehört Euch, wir haben noch andere.«",
}


def kleine_gruppe(e):
    """A58 modern und weniger als drei eigene verfügbare Helden: Ausgänge true/false"""
    modern = e.wenn(C.regel("eolan_two_hostages", False))
    klein = e.wenn(C.engine("available_heroes_without_npc_at_least", 3, wahr=False))
    modern.true >> klein
    return modern, klein


def geisel_angebot(b, z):
    """vor P1 Z16 (T27 „Wir behalten zwei von Euch hier“): modern bei weniger als drei eigenen Helden ein eigenes Angebot
    mit den Antworten des Originals (T28 annehmen → Z20, T29 ablehnen → Z17)."""
    e = b.e
    modern, klein = kleine_gruppe(e)
    zwei = e.wenn(C.engine("available_heroes_without_npc_at_least", 2))
    klein.true >> zwei
    m = b.mc([28, 29])
    zwei.true >> e.text(eigen=GEISEL_TEXTE["angebot_1"]) >> m
    zwei.false >> e.text(eigen=GEISEL_TEXTE["angebot_2"]) >> m
    b.zu(m.port("o1"), 20)
    b.zu(m.port("o2"), 17)
    return modern, ausgaenge(modern.false, klein.false)


def geisel_wahl_klein(b, z):
    """vor P1 Z22 (T37 „Wählt zwei“, Geiselwahl, Z23 T40): modern bei weniger als drei eigenen Helden eine Geisel bzw. das
    Pfand, eigene Tagebuchtexte; danach weiter mit Z24 (Schlüssel, Tagebuch T65)."""
    e = b.e
    modern, klein = kleine_gruppe(e)
    zwei = e.wenn(C.engine("available_heroes_without_npc_at_least", 2))
    klein.true >> zwei
    # eine Geisel
    h = e.held("choose", kein_npc=True)
    sp = b.sprecher(bild=172)
    tb1 = e._neu("diary", text=GEISEL_TEXTE["tagebuch_1"])
    e.kette(zwei.true >> e.text(eigen=GEISEL_TEXTE["wahl_1"]), b.text(38), h, e.weg(h, "hostage_1"),
            e.zaehler(GEISEL_ART, 1, op="set"), e.text(eigen=GEISEL_TEXTE["geisel_1"]), sp, tb1)
    h.none >> sp      # wie im Original kein Abbruch
    b.zu(tb1.port("out"), 24)
    # Pfand: 50 D, sonst alles, was die Gruppe hat
    pfand = e.zaehler(PFAND, "min(money, 5000)", op="set")
    zwei.false >> pfand
    ganz = e.wenn(C.zaehler(PFAND, ">=", 5000))
    e.kette(pfand, e.geld("-" + PFAND), e.zaehler(GEISEL_ART, 2, op="set"), ganz)
    tb2 = e._neu("diary", text=GEISEL_TEXTE["tagebuch_2"])
    ganz.true >> e.text(eigen=GEISEL_TEXTE["pfand_ganz"]) >> tb2
    ganz.false >> e.text(eigen=GEISEL_TEXTE["pfand_teil"]) >> tb2
    b.zu(tb2.port("out"), 24)
    return modern, ausgaenge(modern.false, klein.false)


def nach_geisel_art(e):
    """Verzweigung nach GEISEL_ART: (erster Knoten, Ausgang zwei Geiseln, eine Geisel, Pfand)"""
    eine = e.wenn(C.zaehler(GEISEL_ART, "==", 1))
    pfand = e.wenn(C.zaehler(GEISEL_ART, "==", 2))
    eine.false >> pfand
    return eine, pfand.false, eine.true, pfand.true


def geisel_text_ersatz(schluessel, skript=None):
    """vor eines Zustands mit „Eure beiden Freunde“ (T51, T55, T59): bei einer Geisel bzw. dem Pfand eigener Text, danach
    das Skript des Zustands (skript(b) → (erster, Ausgänge)) und sein erstes Ziel; sonst weiter zum Originaltext"""
    def f(b, z):
        e = b.e
        erster, zwei, eine, pfand = nach_geisel_art(e)
        ziel = b.p["zustaende"][z]["ziele"][0]
        for ausgang, art in ((eine, "1"), (pfand, "2")):
            t = e.text(eigen=GEISEL_TEXTE[f"{schluessel}_{art}"])
            ausgang >> t
            if skript is None:
                b.zu(t.port("out"), ziel)
                continue
            anfang, aus = skript(b)
            t >> anfang
            for a in aus or []:
                b.zu(a, ziel)
        return erster, [zwei]
    return f


def geisel_frei(b):
    """Freilassung: Tagebuch T68 mit beiden Namen bzw. eigener Text, beim Pfand das Geld zurück, dann alle zurück
    (Knoten zurueck); liefert (erster, zurueck)"""
    e = b.e
    erster, zwei, eine, pfand = nach_geisel_art(e)
    zurueck = e.zurueck()
    zwei >> b.tagebuch(68, args=["{away:hostage_1}", "{away:hostage_2}"]) >> zurueck
    eine >> e._neu("diary", text=GEISEL_TEXTE["frei_1"]) >> zurueck
    e.kette(pfand >> e.geld("+" + PFAND), e.zaehler(PFAND, 0, op="set"), e._neu("diary", text=GEISEL_TEXTE["frei_2"]), zurueck)
    return erster, zurueck


def ordensburg_rueckkehr(b):
    """Geiseln zurück (Tagebuch T68 mit ihren Namen), Tagebuch T66, `lowangen_order_castle_quest_state` := 3, Stadt verlassen. A58: eigene
    Tagebuchtexte bei einer Geisel bzw. dem Pfand (das Geld kommt zurück)."""
    e = b.e
    erster, zurueck = geisel_frei(b)
    art, zwei, eine, pfand = nach_geisel_art(e)
    zurueck >> art
    rest = e.zaehler("lowangen_order_castle_quest_state", 3, op="set")
    weg = e.engine("leave_town_tunnel", 0)
    rest >> weg
    zwei >> b.tagebuch(66) >> rest
    eine >> e._neu("diary", text=GEISEL_TEXTE["ohne_agdan_1"]) >> rest
    pfand >> e._neu("diary", text=GEISEL_TEXTE["ohne_agdan_2"]) >> rest
    return erster, ausgaenge(weg)


def ordensburg_agdan(b, z, auftrag_erledigt=False):
    """P3/P4 Z0: Agdan verlässt die Gruppe, Tagebuch T69, Geiseln zurück, 120 AP je Held (P4: `lowangen_order_castle_quest_state` := 3). A58: Freilassung
    über geisel_frei."""
    e = b.e
    erster, zurueck = geisel_frei(b)
    kopf = e.npc("leave", "agdan")
    e.kette(kopf, b.tagebuch(69), erster)
    letzt = e.kette(zurueck, e.ap(120))
    if auftrag_erledigt:
        letzt = e.kette(letzt, e.zaehler("lowangen_order_castle_quest_state", 3, op="set"))
    return kopf, ausgaenge(letzt)


# Meister Eolan nach dem Verrat, modern (A37, eigener Inhalt, Nutzerentscheidung 21.11.2026)
FESSELN = 27
EOLAN_TEXTE = {
    "drohung": "„Ihr habt mich belogen und Eure Gefährten ihrem Schicksal überlassen“, sagt Meister Eolan kalt. „Legt die "
               "Waffen nieder, oder meine Männer helfen nach.“ / Wollt Ihr",
    "kaempfen": "Euch den Weg freikämpfen?",
    "ergeben": "Euch ergeben?",
    "abgeben": "oder ihm Euer Geld und Eure Ausrüstung anbieten, wenn er Euch ziehen lässt?",
    "kampf_gewonnen": "Die letzten Wachen weichen zurück. Ihr stürmt über den Innenhof zur Tür des Stollens und taucht in der "
                      "Dunkelheit des Tunnels unter, bevor Verstärkung kommt.",
    "kampf_flucht": "Im Getümmel gelingt es Euch, Euch zur Tür des Stollens durchzuschlagen. Hinter Euch hallen Rufe und "
                    "Schritte, doch in der Dunkelheit des Tunnels verliert man Eure Spur.",
    "abgabe": "Meister Eolan nickt langsam. „Euer Gold und Eure Waffen für Eure Haut – das ist mehr, als Ihr verdient.“ / "
              "Die Wachen nehmen Euch alles ab bis auf das, was Ihr am Leib tragt, und stoßen Euch durch den Stollen hinaus "
              "vor die Stadt.",
    "keller_1": "Die Wachen binden Euch die Hände auf den Rücken und führen Euch eine enge Wendeltreppe hinab. Der Keller "
                "unter der Ordensburg riecht nach Moder und altem Wein. Im Schein einer Fackel seht Ihr feuchte Wände mit "
                "schweren Eisenringen, verstaubte Weinregale und eine einzige, mit Eisen beschlagene Tür.",
    "keller_2": "Man bindet Eure Fesseln an die Ringe in der Wand, dann fällt die Tür ins Schloss. Ein Riegel wird "
                "vorgeschoben, die Schritte entfernen sich, und Ihr bleibt im Dunkeln zurück. Nur unter der Tür dringt ein "
                "schwacher Lichtschein herein. / Ihr zerrt an den Stricken …",
    "frei": "Stunden vergehen. Endlich gelingt es {hero:%s}, die Hände Stück für Stück aus den Stricken zu winden. Mit "
            "tauben Fingern löst {hero:%s:er} auch die Fesseln der anderen.",
    "gang": "Beim Tasten an den Wänden stoßt Ihr hinter einem morschen Weinregal auf eine zugemauerte Öffnung. Der Mörtel "
            "ist bröckelig, und nach einer Weile habt Ihr genug Steine gelockert, um Euch hindurchzuzwängen. Dahinter liegt "
            "ein niedriger, feuchter Gang – ein alter Seitenarm des Stollens, durch den Ihr die Stadt schon einmal "
            "verlassen habt. Leise schleicht Ihr davon.",
    "gefangen": "Die Stricke sitzen zu fest. Die Nacht vergeht, und am Morgen öffnet sich die Tür. Meister Eolan steht mit "
                "zwei Wachen auf der Schwelle. / „Ich habe weder Zeit noch Lust, Euch durchzufüttern“, sagt er. „Euer Gold und "
                "Eure Ausrüstung bleiben hier, dafür dürft Ihr gehen. Eine andere Wahl habt Ihr nicht.“",
    "annehmen": "Ihr nehmt an.",
    "hinaus": "Die Wachen nehmen Euch alles ab bis auf das, was Ihr am Leib tragt, und führen Euch durch den Stollen hinaus "
              "vor die Stadt.",
}


def eolan_verrat_merken(b):
    """Flucht nach „Ihr lügt!“ (Partner 2 Z7, Partner 3 Z5): das Original setzt `lowangen_order_castle_quest_state` nicht auf 4 (F33). Mit A37 ≠ DSA2
    merkt sich die Ordensburg den Verrat."""
    e = b.e
    w = e.wenn(C.regel_stufe("eolan_betrayal", 0))
    merken = e.zaehler("lowangen_order_castle_quest_state", 4, op="set")
    weiter = e.engine("leave_town_tunnel", 0)
    w.true >> weiter
    w.false >> merken
    merken >> weiter
    return w, ausgaenge(weiter)


def eolan_rueckkehr(b, z):
    """Partner 5 Z1 (`lowangen_order_castle_quest_state` = 4, nur mit A37 ≠ DSA2 erreichbar): „DSA2 wie gemeint“ T64 und Spielende (Gefangenschaft);
    modern: Drohung, Wahl zwischen Kampf 158, Ergeben (Keller, jeder Held eine Fesseln-Probe, einer genügt → alter Gang in
    den Tunnel; sonst Eolans Angebot) und gleich Geld und Ausrüstung abgeben."""
    e = b.e
    t = EOLAN_TEXTE
    gemeint = e.wenn(C.regel_stufe("eolan_betrayal", 1))
    t64 = b.text(64)
    gemeint.true >> t64
    t64 >> e.ende(spielende=True)
    raus = e.engine("leave_town_tunnel", 0)
    abnehmen = e.geld("=0")
    e.kette(abnehmen, e.engine("confiscate_gear"), raus)
    drohung = e.text(eigen=t["drohung"])
    m = e.mc("=" + t["kaempfen"], "=" + t["ergeben"], "=" + t["abgeben"])
    gemeint.false >> drohung
    drohung >> m
    # ① Kampf 158 (Lowanger Garde)
    k = e.kampf(158)
    m.o1 >> k
    k.won >> e.text(eigen=t["kampf_gewonnen"]) >> raus
    k.fled >> e.text(eigen=t["kampf_flucht"]) >> raus
    # ③ gleich abgeben
    m.o3 >> e.text(eigen=t["abgabe"]) >> abnehmen
    # ② ergeben: Keller, Fesseln
    keller = e.text(eigen=t["keller_1"])
    m.o2 >> keller
    keller >> e.text(eigen=t["keller_2"]) >> e.zaehler("tmp_eolan_free", 0, op="set") >> (jeder := e.jeder())
    noch = e.wenn(C.zaehler("tmp_eolan_free", "==", 0))
    jeder.each >> noch
    p = e.probe("skill", FESSELN, wer="ref", ref=jeder)
    noch.true >> p
    frei = e.text(eigen=t["frei"] % (jeder.id, jeder.id))
    p.success >> frei
    frei >> e.zaehler("tmp_eolan_free", 1, op="set")
    geschafft = e.wenn(C.zaehler("tmp_eolan_free", "==", 1))
    jeder.after >> geschafft
    geschafft.true >> e.text(eigen=t["gang"]) >> raus
    gefangen = e.text(eigen=t["gefangen"])
    geschafft.false >> gefangen
    annehmen = e.mc("=" + t["annehmen"])
    gefangen >> annehmen
    annehmen.o1 >> e.text(eigen=t["hinaus"]) >> abnehmen
    return gemeint, None


# A97 (Z-14, Nutzerentscheidung 15.12.2026): Meister Eolan, bevor die Gruppe Geiseln bzw. Pfand stellt
EOLAN_FRAGE = "Meister Eolan wartet auf Eure Antwort. Wollt Ihr"
EOLAN_FRAGEN = [("„Haltet Ihr Euer Wort und lasst uns ziehen, wenn wir Agdan zurückbringen?“", "„Ja.“"),
                ("„Lebt Agdan noch?“", "„Ja.“ Eolan zögert. „Das jedenfalls glauben wir.“")]
EOLAN_GEFUEHL = "Ihr spürt kühle Berechnung – keine Wärme, aber auch kein Arg."
EOLAN_DEUTUNG = ("{held} wägt seine Worte gegen das, was Ihr spürt: Eolan rechnet, aber er lügt nicht. Er braucht Agdan "
                 "dringend, und er wird sein Wort halten.")


def low48(d):
    raus = lambda b: b.e.engine("leave_town_tunnel", 0)
    versetzt = lambda b: b.e.engine("exit_dungeon", "0x67")
    Baum(d, "LOW48.TLK", 0, "Ordensburg der grauen Stäbe", "LW7: `lowangen_order_castle_quest_state` = 0").bauen()
    Baum(d, "LOW48.TLK", 1, "Ordensburg der grauen Stäbe (Jandoras Hinweis)", "LW7: `lowangen_order_castle_quest_state` = 1",
         notiz="Platzhalter: Z13/Z14 der Zwerg, Z23 die Geiseln, Z24 der erste marschfähige Held.").bauen(
        skripte={3: sprecher(bild=172), 6: sprecher(titel=14), 9: schritte(lambda b: b.text(19)),
                 11: schritte(lambda b: b.e.geld("+10*party_size")), 12: ordensburg_zwerg,
                 14: schritte(lambda b: b.e.geld("+10*party_size")),
                 # A58 (G20.3): modern führt auch eine kleinere Gruppe weiter (geisel_angebot, geisel_wahl_klein)
                 15: wahl_oder([C.engine("available_heroes_without_npc_at_least", 3), C.regel("eolan_two_hostages", False)], 26, 25),
                 19: spielende, 22: ordensburg_geiseln,
                 24: schritte(lambda b: b.e.item(307, held=b.ctx["erster"]), lambda b: b.e.zaehler("lowangen_order_castle_quest_state", 2, op="set"), lambda b: b.tagebuch(65))},
        vor={16: geisel_angebot, 22: nacheinander(einschub(EOLAN_FRAGE, "seinen Bedingungen zustimmen?", "Meister Eolan",
                                                         resp=dict(fragen=EOLAN_FRAGEN, merker="lowangen_eolan_respondami", ap=15),
                                                         sens=dict(gefuehl=EOLAN_GEFUEHL, deutung=EOLAN_DEUTUNG,
                                                                   merker="lowangen_eolan_sensibar", ap=15)),
                                              geisel_wahl_klein),
             24: erster_held("erster")},
        args={13: held("zwerg"), 14: held("zwerg"), 23: lambda b: [g.held for g in b.ctx["geiseln"]], 24: held("erster")})
    Baum(d, "LOW48.TLK", 2, "Meister Eolan (ohne Agdan)", "LW7: `lowangen_order_castle_quest_state` = 2, Agdan nicht in der Gruppe",
         notiz="Z4: der Formatierer füllt das %s von T50 hier nicht (er prüft Zustand 3 statt 4 – im Original bleibt die Stelle leer); übernommen ist der erste marschfähige Held wie bei Partner 3.").bauen(
        skripte={1: schritte(raus), 3: wahl(C.zaehler("lowangen_honest_report_possible", "!=", 0), 4, 6), 5: lambda b, z: ordensburg_rueckkehr(b),
                 7: lambda b, z: eolan_verrat_merken(b), 8: spielende, 10: schritte(versetzt)},
        vor={0: erster_held("erster"), 4: erster_held("erster4"), 5: geisel_text_ersatz("geholt", ordensburg_rueckkehr),
             7: geisel_text_ersatz("verloren", eolan_verrat_merken)},
        args={0: held("erster"), 4: held("erster4")})
    Baum(d, "LOW48.TLK", 3, "Meister Eolan (Agdan tot)", "LW7: `lowangen_order_castle_quest_state` = 2, Agdan tot in der Gruppe").bauen(
        skripte={0: ordensburg_agdan, 3: lambda b, z: ordensburg_rueckkehr(b), 5: lambda b, z: eolan_verrat_merken(b), 6: spielende,
                 8: schritte(versetzt)},
        vor={2: erster_held("erster"), 3: geisel_text_ersatz("geholt", ordensburg_rueckkehr),
             5: geisel_text_ersatz("verloren", eolan_verrat_merken)}, args={2: held("erster")})
    Baum(d, "LOW48.TLK", 4, "Meister Eolan (Agdan lebt)", "LW7: `lowangen_order_castle_quest_state` = 2, Agdan lebend in der Gruppe").bauen(
        skripte={0: lambda b, z: ordensburg_agdan(b, z, auftrag_erledigt=True), 3: schritte(versetzt)},
        vor={1: geisel_text_ersatz("begruessung")})
    Baum(d, "LOW48.TLK", 5, "Meister Eolan (Rückkehr nach dem Verrat)", "LW7: `lowangen_order_castle_quest_state` = 4 – im Original nie gesetzt (F33); mit A37 nach der Flucht zur Ruine",
         notiz="A37: „DSA2 wie gemeint“ T64 und Spielende; modern eigener Ablauf (eolan_rueckkehr).").bauen(
        skripte={1: eolan_rueckkehr})



# ---------------------------------------------------------------- LOW49–LOW54 (LW8, LW10, LW11)
# A97 (MK-2, Nutzerentscheidung 22.12.2026): das Fachgespräch – dreimal Magiekunde (±0, +3, +6) eines Helden nach Wahl
FACH_ANTWORT = "„Hätte jemand von Euch Zeit für ein Gespräch unter Fachleuten?“"
FACH_ZEITGEBER = "lowangen_academy_talk"
FACH_RABATT = "lowangen_academy_half_price"
FACH_MEISTER = "lowangen_academy_talk_mastered"
FACH_TREFFER = "tmp_academy_answers"
ZAUBERTRANK = 154
FACH = {
    "auftakt": "„Unter Fachleuten?“ Meisterin Usdiane zieht eine Augenbraue hoch und verschwindet im Haus. Kurz darauf tritt ein hagerer Magister auf "
               "die Schwelle, Tinte an den Fingern, Krümel im Bart und einen Schemel unter dem Arm. Den Schemel behält er für sich. "
               "„Hereinbitten darf ich niemanden, seit der letzte Gast als Garderobenständer gegangen ist“, erklärt er. „Aber ich habe "
               "drei Fragen. Drei stelle ich jedem Schüler. Wer von Euch möchte sich blamieren?“",
    "fragen": [
        ("„Nun, {held}. Etwas Leichtes. Ein Adept verwandelt einen Stein in Brot, isst es auf und legt sich zufrieden schlafen. Am Morgen ist er tot. "
         "Woran ist er gestorben?“",
         "„Am Morgen“, antwortet {held}. „Der Zauber ließ nach, und dann hatte er einen Stein im Bauch.“ Der Magister brummt. Es "
         "klingt wie ein Brummen, das man sich verdienen muss.",
         "„Am Hunger?“, versucht es {held}. Der Magister schreibt etwas auf ein Blatt. Es ist ein kurzes Wort."),
        ("„Zweite Frage. Man macht aus einem Menschen einen Hund, das lernt jeder. Warum macht niemand aus einem Hund einen Menschen?“",
         "{held} überlegt. „Weil der Mensch sich erinnert, was er war, und danach zurückwill. Der Hund würde sich fragen, warum er so "
         "unglücklich ist.“ Der Magister hört auf, Krümel aus dem Bart zu zupfen.",
         "„Weil es verboten ist?“, rät {held}. „Verboten ist es auch“, sagt der Magister. „Das war aber nicht die Frage.“"),
        ("„Letzte Frage. Daran sind schon Bessere gescheitert.“ Der Magister beugt sich vor. „Wer zu lange verwandelt bleibt, vergisst nach und nach, wer "
         "er war. Den Namen, das Haus, die Mutter. Was vergisst er zuletzt?“",
         "Lange bleibt es still. „Dass er etwas vergessen hat“, sagt {held} schließlich. Der Magister antwortet nicht. Er steht auf, "
         "und dann bietet er {ihm} den Schemel an.",
         "„Das Atmen?“, fragt {held}. „Dann hätten wir weniger Frösche im Garten“, sagt der Magister und erhebt sich."),
    ],
    0: "„Ihr habt das Buch vermutlich gesehen“, sagt der Magister freundlich. „Von außen.“ Er klemmt sich den Schemel unter den Arm. „Lest es, und kommt in "
       "einer Woche wieder.“",
    1: "„Eine von dreien.“ Der Magister nickt knapp. „Ich habe Schüler im vierten Jahr, die wären stolz darauf. Ich wäre es nicht. In einer Woche habe ich "
       "wieder Zeit.“",
    2: "„Zwei von dreien“, sagt der Magister. „Das ist mehr, als ich heute Morgen von meinen eigenen Leuten gehört habe.“ Er ruft ins Haus: „Usdiane! Diese "
       "Herrschaften zahlen fürs Untersuchen nur noch die Hälfte!“ – „Und wovon heizen wir?“, tönt es zurück. „Mit den Aufsätzen "
       "der Schüler“, ruft er und schließt die Tür.",
    3: "„Drei von dreien.“ Der Magister sagt es leise, als könnte es jemand hören. Er kramt in seinem Ärmel und drückt {held} eine kleine Flasche in die Hand, in "
       "der es blau schimmert. „Den hatte ich für den Tag zurückgelegt, an dem hier jemand mitdenkt. Ich dachte, ich müsste "
       "ihn selbst trinken.“ Dann ruft er ins Haus: „Usdiane! Diese Herrschaften zahlen fürs Untersuchen nur noch die Hälfte! Und "
       "holt einen zweiten Schemel!“",
    "halb": "Sie lächelt. „Aber Ihr wart doch der Besuch des Magisters. Für Euch also nur fünf Silberstücke.“ Wollt Ihr",
}


def akademie_fachgespraech(b, ausgang):
    """Zusätzliche Antwort in Z0/Z1 (A97): drei Fragen; danach Z2 (Abschied)."""
    e = b.e
    if "fach" in b.ctx:
        ausgang >> b.ctx["fach"]
        return
    b.ctx["fach"] = auftakt = e.text(eigen=FACH["auftakt"])
    ausgang >> auftakt
    h = e.held("choose")
    auftakt >> h
    b.zu(h.none, 2)
    namen = dict(held=h.held, ihm=G._p(h, "ihm"))
    vorher = e.kette(h, e.zeitgeber(FACH_ZEITGEBER, 7 * 24 * 60), e.minuten(30), e.zaehler(FACH_TREFFER, 0, op="set")).port("out")
    for (frage, richtig, falsch), mod in zip(FACH["fragen"], (0, 3, 6)):
        pr = e.probe("skill", G.MAGIEKUNDE, mod=mod, wer="ref", ref=h)
        weiter = e.notiz("nächste Frage")
        vorher >> e.text(eigen=frage.format(**namen)) >> pr
        pr.success >> e.text(eigen=richtig.format(**namen)) >> e.zaehler(FACH_TREFFER, 1) >> weiter
        pr.fail >> e.text(eigen=falsch.format(**namen)) >> weiter
        vorher = weiter.port("out")
    for treffer in (3, 2, 1):
        w = e.wenn(C.zaehler(FACH_TREFFER, "==", treffer))
        vorher >> w
        vorher = w.false
        ap_ein, ap_aus = G.einmal_ap(e, "lowangen_academy_talk_ap", 5, ref=h)
        text = e.text(eigen=FACH[treffer].format(**namen))
        w.true >> text >> ap_ein
        if treffer >= 2:
            ap_aus = ap_aus >> e.setze(FACH_RABATT)
        if treffer == 3:
            ap_aus = e.kette(ap_aus, e.setze(FACH_MEISTER), e.ap(40, ziel="ref", ref=h), e.item(ZAUBERTRANK, held=h))
        b.zu(ap_aus.port("out"), 2)
    nichts = e.text(eigen=FACH[0])
    vorher >> nichts
    b.zu(nichts.port("out"), 2)


def akademie_preis(b, z):
    """LOW49 Z3 nach T6: nach einem guten Fachgespräch der halbe Preis."""
    w = G.mehr_inhalt(b.e, C.flag(FACH_RABATT))
    t = b.e.text(eigen=FACH["halb"])
    w.true >> t
    return w, [w.false, t.port("out")]


def akademie_bezahlen(b, z):
    w = G.mehr_inhalt(b.e, C.flag(FACH_RABATT))
    halb, ganz = b.e.geld(-50), b.e.geld(-100)
    w.true >> halb
    w.false >> ganz
    return w, ausgaenge(halb, ganz)


def akademie_untersuchen(b, z):
    """LOW49 Z4: Gruppengeld ≥ 100 H → Held wählen (T10), Gegenstand zeigen und untersuchen lassen → Z5;
    kein Gegenstand → Z2. Weniger Geld: GL4 → Z2. Das Ergebnis zeigt T13 als {identify_result}."""
    e = b.e
    geld = e.wenn(C.geld(">=", 100))
    frage = b.text(10)
    h = e.held("choose")
    zeigen = e.item_geben(held=h, abgeben=False)
    halb = G.mehr_inhalt(e, C.flag(FACH_RABATT), C.geld(">=", 50))
    geld.false >> halb
    halb.true >> frage
    pruefen = e.identifizieren("ref", zeigen)
    geld.true >> frage
    frage >> h
    h >> zeigen
    zeigen.accepted >> pruefen
    b.zu(pruefen.port("out"), 5)
    b.zu(zeigen.rejected, 2)
    b.zu(zeigen.cancelled, 2)
    b.zu(h.none, 2)
    knapp = e.text("GL4")
    halb.false >> knapp
    b.zu(knapp.port("out"), 2)
    return geld, None


def tor_sprecher(b, z):
    """LOW54 Z0: Nordtor (`lowangen_north_gate_state`) – Titel T10, Porträt 177; Südtor – Titel T11, Porträt 178."""
    w = b.e.wenn(C.flag("lowangen_north_gate_state"))
    nord = b.sprecher(bild=177, titel=10)
    sued = b.sprecher(bild=178, titel=11)
    w.true >> nord
    w.false >> sued
    return w, ausgaenge(nord, sued)


def tor_kampf(b, z):
    """LOW54 Z6: Kampf 149 (Nordtor) bzw. 150 (Südtor); gewonnen (0) oder unbemerkt (3) → T13 → Z7;
    Flucht → Z7 ohne T13; verloren (2) beendet das Gespräch (Skriptzustand „Gespräch beenden“; G15 R47)."""
    e = b.e
    w = e.wenn(C.flag("lowangen_north_gate_state"))
    t13 = b.text(13)
    for port, nr in ((w.true, 149), (w.false, 150)):
        k = e.kampf(nr)
        port >> k
        k.won >> t13
        k.unseen >> t13        # Visibili (Rückgabe 3) wie gewonnen
        k.lost >> e.ende()
        b.zu(k.fled, 7)
    b.zu(t13.port("out"), 7)
    return w, None


def lowangen_lw8_lw11(d):
    Baum(d, "LOW49.TLK", 0, "Akademie der Verformungen", "LW8: Sondergebäude 8").bauen(
        skripte={0: sprecher(titel=14), 3: akademie_preis, 4: akademie_untersuchen, 7: akademie_bezahlen},
        args={7: lambda b: ["{identify_result}"]},
        mehr={z: [(FACH_ANTWORT, [C.regel(G.MEHR_SCHALTER, False), C.zeitgeber(FACH_ZEITGEBER, False), C.flag(FACH_MEISTER, False)],
                   akademie_fachgespraech)] for z in (0, 1)})
    Baum(d, "LOW50.TLK", 0, "Halle der Macht", "LW8: Sondergebäude 9").bauen(
        skripte={0: wahl(C.item(330), 4, 1), 4: sprecher(titel=7), 5: schritte(lambda b: b.e.zaehler("lowangen_parcel_state", 1, op="set"))})
    Baum(d, "LOW51.TLK", 0, "Ingerimmschmiede", "LW8: Sondergebäude 10").bauen(skripte={0: sprecher(titel=5)})
    Baum(d, "LOW53A.TLK", 0, "Gardehaus, Eydaler Brücke", "LW10: mindestens 10 Waffen im Gepäck",
         notiz="Z9: der Text nennt zwei Tage Kerker, das Skript des Originals tut nichts (Fehler, behoben F25: zwei Tage Kerker wie im "
               "Magistrat). Waffenabnahme wie in L_STREET (Item entfernen mit Filter).").bauen(
        skripte={0: sprecher(titel=16),
                 2: schritte(lambda b: waffen_abnehmen(b.e, 50), lambda b: b.e.setze("lowangen_guardhouse_follow_up")),
                 4: schritte(lambda b: waffen_abnehmen(b.e, 30), lambda b: b.e.setze("lowangen_guardhouse_follow_up")),
                 5: schritte(lambda b: waffen_abnehmen(b.e, 0)),
                 9: schritte(lambda b: b.e.engine("dungeon_jail", 2)),
                 10: schritte(lambda b: b.e.engine("guard_escape", 0))})
    Baum(d, "LOW54.TLK", 0, "Torwache", "LW11: Nord- und Südtor").bauen(
        skripte={0: tor_sprecher, 1: sprecher(titel=12), 6: tor_kampf})


# ---------------------------------------------------------------- LOW58 (LW14 Vinsalter)
def vinsalter_uebersetzen(b, z):
    """Z8: Gruppengeld ≥ 100 H → Held wählen (T22), Dokument zeigen: Item 331 → T23, Item 332 → T24, jeweils mit T26
    (wer mitschreibt) und Tagebuch T27; −100 H → Z10 (Rückgabe 1). Ein anderes Schriftstück (ITEMS.DAT Byte 5 = 3, dazu Messer und
    Hemd), kein Held oder Abbruch → Z9 (Rückgabe 0). Gar kein Schriftstück → trotzdem −100 H, Z12 (Rückgabe 2). Zu wenig Geld →
    GLOBLTXT 4, Z9 (G15 R47).
    T26 enthält Held und Übersetzung. Original-Fehler nicht übernommen: es nimmt Index 25 (T25 „Der Vinsalter“) als Format statt T26
    und Index 26 statt T27."""
    e = b.e
    geld = e.wenn(C.geld(">=", 100))
    b.zu(geld.false >> e.text("GL4"), 9)
    frage = b.text(22)
    h = e.held("choose")
    zeigen = e.item_geben(331, 332, held=h, abgeben=False)
    geld.true >> frage
    frage >> h
    h >> zeigen
    welches = e.wenn(C.gegeben(zeigen, item=331))
    zeigen.accepted >> welches
    bezahlt = e.geld(-100)
    for port, uebersetzung in ((welches.true, 23), (welches.false, 24)):
        vortrag = b.text(26, args=[h.held, f"{{text:{b.tlk}#{uebersetzung}}}"])
        port >> vortrag
        vortrag >> b.tagebuch(27, args=[f"{{text:{b.tlk}#{uebersetzung}}}"]) >> bezahlt
    b.zu(bezahlt.port("out"), 10)
    schrift = e.wenn(C.gegeben(zeigen, tabelle=3))
    zeigen.rejected >> schrift
    b.zu(schrift.true, 9)
    kassiert = e.geld(-100)
    schrift.false >> kassiert
    b.zu(kassiert.port("out"), 12)
    b.zu(zeigen.cancelled, 9)
    b.zu(h.none, 9)
    return geld, None


def lowangen_lw14(d):
    abgewiesen = schritte(lambda b: b.e.zaehler("lowangen_vinsalter_answered_today", 1, op="set"))
    Baum(d, "LOW58.TLK", 0, "Der Vinsalter", "LW14: Sondergebäude 17").bauen(
        skripte={0: wahl(C.zaehler("lowangen_dragan_quest_vinsalter_accepted", "!=", 0), 1, 2), 3: wahl(C.zaehler("lowangen_dragan_quest_vinsalter_accepted", "!=", 0), 4, 5), 8: vinsalter_uebersetzen,
                 12: abgewiesen, 13: probe_ch(4, 15, 14), 14: abgewiesen, 16: abgewiesen,
                 17: schritte(lambda b: b.e.zaehler("lowangen_vinsalter_answered_today", 0xFF, op="set"), lambda b: b.e.setze("lowangen_vinsalter_joined"), lambda b: b.e.npc("join", "vinsalter"))})


# ---------------------------------------------------------------- LOW59 (LW15 Ailian)
def ailian_kampf(nr):
    """Kampf gegen Ailian: gewonnen → `lowangen_ailian_known`, `lowangen_ailian_state` := 0xff, `lowangen_gavron_pursuit_stage` := 0xfc, Beute SPOIL.DAT Satz 0x37; sonst `lowangen_ailian_state` := 5."""
    def f(b, z):
        e = b.e
        k = e.kampf(nr)
        sieg = e.zaehler("lowangen_ailian_known", 0xFF, op="set")
        k.won >> sieg
        e.kette(sieg, e.zaehler("lowangen_ailian_state", 0xFF, op="set"), e.zaehler("lowangen_gavron_pursuit_stage", 0xFC, op="set"), e.spoil(0x37))
        rest = e.zaehler("lowangen_ailian_state", 5, op="set")
        k.fled >> rest
        k.lost >> rest
        return k, None
    return f


def lowangen_lw15(d):
    Baum(d, "LOW59.TLK", 0, "Ailian Siebenquell (erster Besuch)", "LW15: `lowangen_ailian_state` = 1").bauen()
    Baum(d, "LOW59.TLK", 1, "Ailian Siebenquell (Salamanderstein)", "LW15: `lowangen_ailian_state` = 3").bauen(skripte={7: ailian_kampf(163)})
    Baum(d, "LOW59.TLK", 2, "Ailian Siebenquell (wieder)", "LW15: `lowangen_ailian_state` = 4").bauen(skripte={4: ailian_kampf(164)})


# ---------------------------------------------------------------- LOW60 (LW16 Vindaria)
def vindaria_helden(b, z):
    """Formatierer Z3: erster und zweiter marschfähiger Held (%s und %s brechen die Tür auf)."""
    e = b.e
    h1 = e.held("first")
    h2 = e.held(nr=2)
    h1 >> h2
    b.ctx["h1"], b.ctx["h2"] = h1, h2
    return h1, ausgaenge(h2, h2.none, h1.none)


def vindaria_tuer(b, z):
    """Z3: weiter zu Z(4 + `lowangen_vindaria_knock_count`)."""
    e = b.e
    w0 = e.wenn(C.zaehler("lowangen_vindaria_knock_count", "==", 0))
    w1 = e.wenn(C.zaehler("lowangen_vindaria_knock_count", "==", 1))
    b.zu(w0.true, 4)
    w0.false >> w1
    b.zu(w1.true, 5)
    b.zu(w1.false, 6)
    return w0, None


def vindaria_kampf_haus(b, z):
    """Z4: Porträt 180, Tagebuch T14, Kampf 152; gewonnen → Z7."""
    e = b.e
    s = b.sprecher(bild=180)
    k = e.kampf(152, param=2)
    e.kette(s, b.tagebuch(14), k)
    b.zu(k.won, 7)
    return s, None


def vindaria_beute(b, z):
    """Z8: `lowangen_vindaria_knock_count` = 2 → Beute SPOIL.DAT Satz 0, `kvirasim_elsurion_quest_state` := 0xff; sonst Satz 1, `kvirasim_elsurion_quest_state` := 0xfe."""
    e = b.e
    w = e.wenn(C.zaehler("lowangen_vindaria_knock_count", "==", 2))
    aus = []
    for port, satz, wert in ((w.true, 0, 0xFF), (w.false, 1, 0xFE)):
        beute = e.spoil(satz)
        merker = e.zaehler("kvirasim_elsurion_quest_state", wert, op="set")
        port >> beute
        beute >> merker
        beute.empty >> merker
        aus.append(merker)
    return w, ausgaenge(*aus)


# A97 (Z-14): Vindaria hinter ihrer Tür – Respondami (der Stein ist falsch), Sensibar (sie ist nervös)
VINDARIA_FRAGE = "Hinter der Tür hört Ihr sie hastig atmen. Wollt Ihr"
VINDARIA_FRAGEN = [("„Habt Ihr den Salamanderstein?“", "Eine gepresste Stimme hinter der Tür: „… Ja.“"),
                   ("„Ist dieser Stein der echte Salamanderstein?“", "Stille. Dann, widerwillig: „Nein.“")]
VINDARIA_TAGEBUCH = ("Vindaria Egelbronn musste unter dem Respondami zugeben: Der Salamanderstein in ihrem Haus ist nicht der "
                     "echte. Den echten muss jemand anderes haben.")
VINDARIA_GEFUEHL = "Durch die Tür hindurch spürt Ihr Nervosität, beinahe Panik – und dahinter Hoffnung."
VINDARIA_DEUTUNG = ("{held} kennt solche Leute: Sie hofft, dass Ihr nicht genauer hinseht. Was immer sie Euch anbieten oder "
                    "überlassen würde – es ist nicht das, wofür sie es ausgibt.")


def lowangen_lw16(d):
    Baum(d, "LOW60.TLK", 0, "Vindaria Egelbronn", "LW16: Sondergebäude 19").bauen(
        skripte={0: nacheinander(schritte(lambda b: b.e.zaehler("kvirasim_elsurion_quest_state", 2, op="set"),
                                          lambda b: b.e.zaehler("lowangen_vindaria_knock_count", 0, op="set")),
                                 einschub(VINDARIA_FRAGE, "es anders versuchen?", "Vindaria",
                                          resp=dict(fragen=VINDARIA_FRAGEN, merker="lowangen_vindaria_respondami", ap=15,
                                                    tagebuch=VINDARIA_TAGEBUCH),
                                          sens=dict(gefuehl=VINDARIA_GEFUEHL, deutung=VINDARIA_DEUTUNG,
                                                    merker="lowangen_vindaria_sensibar", ap=15))),
                 1: schritte(lambda b: b.e.zaehler("lowangen_vindaria_knock_count", 1, op="set")),
                 2: schritte(lambda b: b.e.zaehler("lowangen_vindaria_knock_count", 2, op="set")),
                 3: vindaria_tuer, 4: vindaria_kampf_haus, 5: kampf(151, gewonnen=7, param=1), 6: kampf(151, gewonnen=7, param=1), 8: vindaria_beute},
        vor={3: vindaria_helden}, args={3: lambda b: [b.ctx["h1"].held, b.ctx["h2"].held]})


# ---------------------------------------------------------------- LOW61 (LW17 Jandora)
PREIS = "lowangen_jandora_price_level"


def jandora_genug(b, gut, knapp):
    """Bedingung: Gruppengeld ≥ Preisstufe · 100 D."""
    w = b.e.wenn(C.geld(">=", f"{PREIS}*10000"))
    b.zu(w.true, gut)
    b.zu(w.false, knapp)
    return w


def jandora_preis(b, z):
    """P0 Z11: Preisstufe `lowangen_jandora_price_level` := 5 / 4 / 3 bei Gruppengeld ≥ 500 D / ≥ 400 D / sonst; genug Geld → Z17, sonst Z12."""
    e = b.e
    w5 = e.wenn(C.geld(">=", 50000))
    w4 = e.wenn(C.geld(">=", 40000))
    genug = jandora_genug(b, 17, 12)
    w5.false >> w4
    for port, stufe in ((w5.true, 5), (w4.true, 4), (w4.false, 3)):
        port >> e.zaehler("lowangen_jandora_price_level", stufe, op="set") >> genug
    return w5, None


def jandora_rabatt(b, z):
    """P0 Z13: Preisstufe − 2 (Dragans Gefälligkeiten); genug Geld → Z15, sonst Z14."""
    rabatt = b.e.zaehler("lowangen_jandora_price_level", -2)
    rabatt >> jandora_genug(b, 15, 14)
    return rabatt, None


def jandora_wieder(b, z):
    """P1 Z3: genug Geld → Z4, sonst Preisstufe + 1 (höchstens 100) → Z7."""
    e = b.e
    w = e.wenn(C.geld(">=", f"{PREIS}*10000"))
    b.zu(w.true, 4)
    teurer = e.zaehler("lowangen_jandora_price_level", 1, max=100)
    w.false >> teurer
    b.zu(teurer.port("out"), 7)
    return w, None


def jandora_bezahlt(vorher=None, nachher=None):
    """Bezahlen (Preisstufe · 100 D), `lowangen_order_castle_quest_state` := 1 (Ordensburg, LW7), Tagebuch T23; vorher/nachher: weitere Knoten (baum → Knoten)."""
    def f(b, z):
        e = b.e
        return b.kette(vorher(b) if vorher else None, e.geld(f"-{PREIS}*10000"), e.zaehler("lowangen_order_castle_quest_state", 1, op="set"),
                       nachher(b) if nachher else None, b.tagebuch(23))
    return f


def lowangen_lw17(d):
    preis = lambda b: [f"{{calc:{PREIS}*100}}"]
    Baum(d, "LOW61.TLK", 0, "Die schwarze Jandora (erster Besuch)", "LW17: `lowangen_jandora_price_level` = 0").bauen(
        skripte={1: sprecher(bild=182, titel=20), 2: wahl(C.zaehler("lowangen_dragan_tip_jandora", "!=", 0), 7, 3), 10: sprecher(bild=181, titel=21),
                 11: jandora_preis, 13: jandora_rabatt, 16: jandora_bezahlt(vorher=lambda b: b.sprecher(bild=181))},
        args={12: preis, 14: preis, 15: preis, 17: preis})
    Baum(d, "LOW61.TLK", 1, "Die schwarze Jandora (wieder)", "LW17: `lowangen_jandora_price_level` ≠ 0").bauen(
        skripte={3: jandora_wieder, 6: jandora_bezahlt(nachher=lambda b: b.e.zaehler("lowangen_dragan_tip_jandora", 0, op="set"))},
        args={4: preis, 7: preis})


# ---------------------------------------------------------------- LOW64–LOW68 (LW19–LW21)
def raisha_empfehlung(b, z):
    """LOW66 Z5: `lowangen_dragan_tip_raisha` = 1 (von Dragan) → Z6, = 3 (Dragan und Unterkunft) → Z7, sonst Z8."""
    e = b.e
    w1 = e.wenn(C.zaehler("lowangen_dragan_tip_raisha", "==", 1))
    w3 = e.wenn(C.zaehler("lowangen_dragan_tip_raisha", "==", 3))
    b.zu(w1.true, 6)
    w1.false >> w3
    b.zu(w3.true, 7)
    b.zu(w3.false, 8)
    return w1, None


def lowangen_lw19_lw21(d):
    paeckchen = (lambda b: b.e.zaehler("lowangen_parcel_state", 2, op="set"), lambda b: b.e.item_weg(330))
    Baum(d, "LOW64.TLK", 0, "Zaskia Angrond", "LW19: Sondergebäude 23 (Tipp der Heilerin Kysira)").bauen(
        skripte={2: probe_ch(5, 3, 4), 3: schritte(lambda b: b.e.zaehler("lowangen_booked_lodging", 0x40, op="set"))})
    Baum(d, "LOW66.TLK", 0, "Raisha Rotenegger", "LW20: Sondergebäude 25",
         notiz="Z12/Z13 richten den Laden ein (Zähler lowangen_special_shop: 1 = gemischt, Schwelle 5, Aufschlag 200/900 %, 40 Waren; "
               "2 = gemischt, Schwelle 8, 300/1400 %, 34 Waren); das Ereignis LW20 öffnet ihn danach.").bauen(
        skripte={0: wahl(C.zaehler("lowangen_dragan_tip_raisha", "!=", 0), 1, 2), 5: raisha_empfehlung,
                 12: schritte(lambda b: b.e.zaehler("lowangen_special_shop", 1, op="set")), 13: schritte(lambda b: b.e.zaehler("lowangen_special_shop", 2, op="set"))})
    Baum(d, "LOW67.TLK", 0, "Falkert Duberwin", "LW20: Sondergebäude 26",
         notiz="Laden 3 (Zähler lowangen_special_shop = 3: Waffen, Schwelle 7, Aufschlag 150/0 %, 61 Waren); das Ereignis LW20 öffnet ihn danach. "
               "Das Original löscht dabei Dragans Auskunft (`lowangen_dragan_tip_falkert` := 0), danach bleibt die Tür zu; A57 aus (G20.3, Forum C-05): Falkert bleibt bekannt.").bauen(
        skripte={0: falkert_laden})
    Baum(d, "LOW68.TLK", 0, "Meister Deringorn", "LW21: Sondergebäude 27").bauen(
        skripte={3: schritte(*paeckchen), 6: schritte(*paeckchen, lambda b: b.e.le("-1W4"))})


def falkert_laden(b, z):
    """Z0 (LOW67): Laden 3 einrichten; im Original vergisst die Gruppe Dragans Auskunft über Falkert (`lowangen_dragan_tip_falkert` := 0).
    A57 modern (G20.3, Nutzerentscheidung 02.12.2026): sie bleibt, nur die Ladensperre gilt."""
    e = b.e
    laden = e.zaehler("lowangen_special_shop", 3, op="set")
    vergessen = e.wenn(C.regel("falkert_clears_dragan"))
    laden >> vergessen
    weg = e.setze("lowangen_dragan_tip_falkert", False)
    vergessen.true >> weg
    return laden, ausgaenge(weg, vergessen.false)


def lowangen_baeume(d):
    l_street(d)
    low47(d)
    low48(d)
    lowangen_lw8_lw11(d)
    lowangen_lw14(d)
    lowangen_lw15(d)
    lowangen_lw16(d)
    lowangen_lw17(d)
    lowangen_lw19_lw21(d)


# ---------------------------------------------------------------- SWAMP (Altsvelltsümpfe)
def echsen_einstieg(b, z):
    """P0 Z0: beleidigt (`suempfe_lizards_insulted`) oder Hilfe abgelehnt (`suempfe_lizards_help_declined`) → kein Gespräch; Untier tot (`suempfe_monster_killed`) → Z8, sonst Z1.
    A67 modern (G20.3, Forum B-19): nach Ablehnen oder Beleidigen Z8, sobald das Untier tot ist."""
    e = b.e
    nein = e.wenn(C.flag("suempfe_lizards_insulted"), C.flag("suempfe_lizards_help_declined"), oder=True)
    dank = e.wenn(C.flag("suempfe_monster_killed"))
    nein.false >> dank
    verziehen = e.wenn(C.regel("lizards_never_forgive", False), C.flag("suempfe_monster_killed"))
    nein.true >> verziehen
    b.zu(verziehen.true, 8)
    b.zu(dank.true, 8)
    b.zu(dank.false, 1)
    return nein, None


def hexe_einstieg(b, z):
    """P1 Z0: Ordensburg-Auftrag noch nicht (`lowangen_order_castle_quest_state` < 2) → Z7; Hexenauftrag `suempfe_witch_quest_state` = 0 → Z1; −1 (erledigt) → kein Gespräch;
    sonst mit Kristallkugel (Item 337) → Z8, ohne → Z7."""
    e = b.e
    w1 = e.wenn(C.zaehler("lowangen_order_castle_quest_state", "<", 2))
    w2 = e.wenn(C.zaehler("suempfe_witch_quest_state", "==", 0))
    w3 = e.wenn(C.zaehler("suempfe_witch_quest_state", "!=", -1))
    kugel = e.wenn(C.item(337))
    b.zu(w1.true, 7)
    w1.false >> w2
    b.zu(w2.true, 1)
    w2.false >> w3
    w3.true >> kugel
    b.zu(kugel.true, 8)
    b.zu(kugel.false, 7)
    return w1, None


def hexe_kampf(b, z):
    """P1 Z9: Kampf 169; Sieg: `suempfe_witch_quest_state` := −1."""
    k = b.e.kampf(169, param=1)
    k.won >> b.e.zaehler("suempfe_witch_quest_state", -1, op="set")
    return k, None


# A75 (G21.1, Forum B-22, Nutzerentscheidung 09.12.2026): die Hexe warnt beim Auftrag vor dem Töten ihrer Sumpfrantzen;
# wer danach keine tötet (`suempfe_rantzen_killed`, Kampfende), kann ihr die Kugel friedlich übergeben
HEXE_WARNUNG = ("Ehe sie sich abwendet, hebt die Alte noch einmal den knochigen Finger. „Und hört gut zu: Die Sumpfrantzen "
                "sind meine Tiere. Verschont sie, wenn sie Euch begegnen – wer auch nur eine von ihnen erschlägt, der hat es "
                "sich mit mir verscherzt, Kugel hin oder her.“")
HEXE_KUGEL = ("Die Alte erwartet Euch schon vor der Hütte; ihre Augen hängen an der Kristallkugel. „Ihr habt es geschafft, "
              "und meine Tiere habt Ihr verschont, wie ich es Euch geraten habe. Gebt mir die Kugel, und ich halte mein Wort.“")
HEXE_GEBEN = "Ihr übergebt ihr die Kristallkugel."
HEXE_ANGRIFF = "Ihr greift die Alte an."
HEXE_GEHEN = "Ihr behaltet die Kugel und geht."
HEXE_DANK = ("Behutsam nimmt die Alte die Kugel entgegen und streicht über das kühle Glas. „Nun zu meinem Teil. Was Ihr "
             "wissen wolltet:“")
HEXE_AGDAN = ("„Den Mann aus Lowangen hat der Zauberer in eine Sumpfrantze verwandelt, wie so manchen vor ihm. Fangt ihn "
              "mit einem Netz und bringt ihn zum Rantzenfeld im Nordwesten des Sumpfs. Dort wächst das Kraut, das ihn "
              "zurückverwandelt – welches es ist, verrät Euch ein Schriftstück des Zauberers.“")
HEXE_AGDAN_DA = "„Den Mann aus Lowangen habt Ihr ja schon gefunden, wie ich sehe.“"
HEXE_SUEDEN = ("„Nach Süden führen drei Wege aus dem Sumpf: ganz im Westen, in der Mitte und ganz im Osten. Meidet den "
               "Knüppeldamm vor dem östlichen Ausgang – er ist morsch, und bricht er unter Euch ein, ist Euch der Rückweg "
               "abgeschnitten.“")
HEXE_HEILUNG = ("Dann murmelt sie ein paar Worte über Euch, und eine wohlige Wärme durchströmt Eure Glieder. Wunden "
                "schließen sich, Fieber und Gift weichen aus Euren Körpern.")
HEXE_ABSCHIED = ("„Lebt wohl – und lasst meine Tiere in Frieden.“ Die Alte holt einen Besen aus der "
                 "Hütte, setzt ihren Raben auf die Schulter und schwingt sich in die Luft. Bald ist sie über den Wipfeln "
                 "verschwunden.")
HEXE_TAGEBUCH = ("Die Hexe im Sumpf hat ihr Wort gehalten: Für die Kristallkugel des Zauberers hat sie uns geheilt und uns "
                 "den Weg nach Süden gewiesen. Dann ist sie auf ihrem Besen davongeflogen.")
# Krankheiten und Gifte, die die Hexe heilt (`EventStatus`)
HEXE_HEILT = ["wound_fever", "numbskull", "blue_cough", "paralysis", "battlefield_fever", "frostbite", "rabies",
              "shurin_poison", "arax_poison", "fear_poison", "sleep_poison", "gold_glue", "toadstool_poison",
              "lotus_poison", "kukris", "bane_dust"]


def hexe_warnung(b, z):
    """P1 Z5 (nach T22), A75 modern: die Warnung vor dem Töten der Sumpfrantzen; ab hier zählt das Kampfende."""
    e = b.e
    w = e.wenn(C.regel("swamp_witch_always_betrays", False))
    gemerkt = e.setze("suempfe_witch_warned_rantzen")
    w.true >> e.text(eigen=HEXE_WARNUNG) >> gemerkt
    return w, [w.false, gemerkt.port("out")]


def hexe_friedlich(b, z):
    """P1 Z8 (vor T25), A75 modern: gewarnt und keine Sumpfrantze getötet → Übergabe der Kugel statt Verrat. ① Übergabe:
    Hinweise (Agdan, Wege nach Süden), Heilung, je Held +150 AP, Tagebuch, die Hexe fliegt davon (`suempfe_witch_left`);
    ② Angriff wie der Verrat (Z9, Kampf 169); ③ gehen."""
    e = b.e
    w = e.wenn(C.regel("swamp_witch_always_betrays", False), C.flag("suempfe_witch_warned_rantzen"),
               C.flag("suempfe_rantzen_killed", False))
    m = e.mc("=" + HEXE_GEBEN, "=" + HEXE_ANGRIFF, "=" + HEXE_GEHEN)
    w.true >> e.text(eigen=HEXE_KUGEL) >> m
    b.zu(m.port("o2"), 9)
    gefunden = e.wenn(C.item(334), C.item(326), C.zaehler("lowangen_order_castle_quest_state", ">=", 3), oder=True)
    e.kette(m.port("o1") >> e.item_weg(337), e.text(eigen=HEXE_DANK), gefunden)
    sueden = e.text(eigen=HEXE_SUEDEN)
    gefunden.true >> e.text(eigen=HEXE_AGDAN_DA) >> sueden
    gefunden.false >> e.text(eigen=HEXE_AGDAN) >> sueden
    heilen = [e.le("=le_max")] + [e.zustand(x, weg=True) for x in HEXE_HEILT]
    e.kette(sueden, e.text(eigen=HEXE_HEILUNG), *heilen, e.ap(150), e._neu("diary", text=HEXE_TAGEBUCH),
            e.zaehler("suempfe_witch_quest_state", -1, op="set"), e.setze("suempfe_witch_left"), e.text(eigen=HEXE_ABSCHIED))
    return w, [w.false]


# A97 (AS-2): Wer die Stele im Sumpf gelesen hat (`suempfe_dragon_stele_read`), hört vom Häuptling, dass der Drache noch lebt
HAEUPTLING_DRACHE = [
    "Ihr wollt Euch schon verabschieden, da kommt die Rede auf die Säule am Knüppeldamm. Augenblicklich wird es still im Dorf. Sogar die "
    "Kinder hören auf zu planschen. „Ihr habt die Sssteine gelesssen“, sagt der Häuptling nach einer langen Pause, und seine "
    "Zunge schnellt vor und zurück. „Kein Warmblüter liessst die Sssteine. Dann wissst Ihr, wen wir einssst Vater nannten.“",
    "Er führt Euch ein Stück abseits, wo niemand mithört, und spricht sehr leise. „Meine Großmutter brachte ihm noch Fisssche. Dann rief ihn "
    "der, der keinen Namen hat, und er ging. Wir schlugen sssein Zeichen aus dem Ssstein, damit er unsss vergisssst. Vor vielen "
    "Sssommern kamen Menssschen mit Eisssen. Sssie fragten nach dem Weg zu ihm und wollten Helden werden.“ Er gibt ein Geräusch "
    "von sich, das vielleicht ein Lachen ist. „Den Weg zurück hat unsss keiner gefragt.“",
    "Der Häuptling legt seine flache Klaue auf den feuchten Boden und wartet, als lausche er auf etwas. „Er lebt“, sagt er dann. „Auch heute noch, "
    "in diesssem Land, tief unter dem Ssstein, bei sssseinem Herrn. In manchen Nächten issst der Boden warm. Dann essssen wir "
    "keinen Fisssch und sssprechen nicht.“ Er sieht Euch lange an. „Wenn Ihr ihm begegnet, sssagt ihm nicht, dasss wir noch "
    "hier sssind.“",
]
HAEUPTLING_TAGEBUCH = ("Der Häuptling der Echsen in Ansvell hat es bestätigt: Der Drache von der Stele lebt, auch heute noch und in "
                       "diesem Land. Er haust tief unter dem Stein, im Dienst des Gottes ohne Namen. Wo, weiß der Häuptling nicht – oder er will es nicht "
                       "sagen.")


def haeuptling_drache(b, z):
    e = b.e
    w = G.mehr_inhalt(e, C.flag("suempfe_dragon_stele_read"))
    letzter = e.kette(w.true, *[e.text(eigen=t) for t in HAEUPTLING_DRACHE], e._neu("diary", text=HAEUPTLING_TAGEBUCH))
    return w, [w.false, letzter.port("out")]


def suempfe_baeume(d):
    Baum(d, "SWAMP.TLK", 0, "Ein Echsenmensch", "SU-5: Echsendorf Ansvell",
         notiz="Die Aufrufe nach Z2/Z5 sind leer.").bauen(
        skripte={0: echsen_einstieg, 2: schritte(lambda b: b.e.setze("suempfe_lizards_help_declined")), 5: schritte(lambda b: b.e.setze("suempfe_lizards_insulted")),
                 9: nacheinander(schritte(lambda b: b.e.dialog("suempfe.SWAMP2")), haeuptling_drache,
                                 schritte(lambda b: b.e.minuten(30), lambda b: b.e.setze("suempfe_lizards_thanked")))})
    Baum(d, "SWAMP.TLK", 1, "Eine alte Frau", "SU-7: Hexenhaus").bauen(
        vor={8: hexe_friedlich},
        skripte={0: hexe_einstieg, 5: hexe_warnung, 6: schritte(lambda b: b.e.zaehler("suempfe_witch_quest_state", 1, op="set")), 7: schritte(lambda b: b.text(24)), 9: hexe_kampf})


# ---------------------------------------------------------------- BLUT (Blutzinnen), GOLEM2 (Binge 7)
def blutzinnen_baeume(d):
    Baum(d, "BLUT.TLK", 0, "Thurazz", "BZ2-3: Zellentrakt (1,13)/(1,14)").bauen(skripte={3: schritte(lambda b: b.e.npc("join", "thurazz"))})
    Baum(d, "BLUT.TLK", 1, "Praiodan vom Tann", "BZ2-3: Zellentrakt (1,19)/(1,20)",
         notiz="Praiodan ist NPC 3 der Engine (Wortliste: orc_cave_warrior).").bauen(skripte={3: schritte(lambda b: b.e.npc("join", "orc_cave_warrior"))})


def golem_pfand(b, z):
    """Z1/Z5 (Skript mit Archiv 0x13c): Held und Gegenstand wählen (wiederholt, bis etwas gewählt ist); die Pyrit-Medaille
    (Item 316) → `binge7_medallion_given` := 1, Gespräch endet (B7-12 nimmt sie danach an sich); ein anderer Gegenstand → Z4."""
    e = b.e
    zeigen = e.item_geben(316, abgeben=False)
    zeigen.d["ui_text_refs"] = {"hero": [{"file": b.tlk, "index": 4}], "item": [{"file": b.tlk, "index": 5}]}   # Auswahlfragen T4/T5
    zeigen.accepted >> e.setze("binge7_medallion_given")
    b.zu(zeigen.rejected, 4)
    b.zu(zeigen.cancelled, 4)
    return zeigen, None


def binge_baeume(d):
    Baum(d, "GOLEM2.TLK", 0, "Golem", "B7-12: Der Golem (Antwort ③)",
         notiz="Abbruch der Gegenstandswahl fragt erneut (Z4) – im Original wiederholt sich die Wahl, bis etwas gewählt ist.").bauen(
        skripte={1: golem_pfand, 5: golem_pfand})


BAEUME = {"lowangen": lowangen_baeume, "suempfe": suempfe_baeume, "blutzinnen": blutzinnen_baeume, "binge": binge_baeume}


def anhaengen(d):
    """Hängt die Dialogbäume des Gebiets an die Datei d an."""
    if d.prefix in BAEUME:
        BAEUME[d.prefix](d)
    return d
