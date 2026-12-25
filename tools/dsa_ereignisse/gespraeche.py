"""Gespräche des Originals als Editor-Graphen (.dtlk, Format nlt.dialogs).

Quelle: die Gesprächsdateien in extracted/STAR/TLK (nlt.py unpack der vollen
STAR.DAT), Zuordnung Gesprächsnummer → Rückruf aus tools/daten/gespraeche.json
(XDIALOG2.DAT), Wirkung der Rückrufe aus docs/regeln/GESPRAECHE.md und
ORTE_UND_EREIGNISSE.md („Gespräche und Rückrufe“).

Stichwort-Skripte (Klartext-TLK, docs/formate/TLK_SKRIPTE.md) werden so abgebildet:
  INTRO      → Ausgang „Begrüßung“
  GETOFF     → Ausgang „Abschied“ (und „redet nicht“ bei TOLERANCE 0)
  IGNORANCE  → Ausgang „unbekanntes Stichwort“ der Stichwortliste (und Ziel von NULL)
  übrige     → je Thema ein Eintrag der Stichwortliste
Je Thema: Gruppe nach dem Rückruf (Bedingungsnummer) → „Der Reihe nach“ (erster,
zweiter … Eintrag, der letzte wiederholt sich; negative Aktion = bleibt stehen) →
Text bzw. allgemeine Antwort (LIST, LIST_TRUE, LIST_FALSE, NOTMORE, NULL) →
Wirkung der Aktion (Rückruf). Liefert der Rückruf −1, endet das Gespräch.

Texte nur als Verweis (text_ref auf die TLK bzw. XDS.LTX/TAVERN.LTX), Arbeitsregel 2.

Die Dialogbäume (binäre TLK) baut gespraeche_baeume.py.
"""

import functools
import json
import sys
from pathlib import Path

from bau import ORTE, WURZEL, C, Datei, flag
import gemeinsam as G

sys.path.insert(0, str(WURZEL / "tools"))
import tlk_skript  # noqa: E402

TLK = WURZEL / "extracted" / "STAR" / "TLK"
DOKU = "docs/regeln/GESPRAECHE.md"
_THEMEN = json.load(open(WURZEL / "tools/ereignis_editor/vocab/dsa/topics.json", encoding="utf-8"))["topics"]
T = {t["nr"]: t["id"] for t in _THEMEN}                    # Themennummer → Stichwort-ID
MENU = {t["id"]: t["menu"] for t in _THEMEN}
NR = {t["id"]: t["nr"] for t in _THEMEN}
SCHLUESSEL = {"LIST": "true", "LIST_TRUE": "true", "LIST_FALSE": "false", "NOTMORE": "not_more"}

# Unterindex der Gebäude – für Rückrufe, die danach unterscheiden (Gesprächsnummer − Basis, ORTE_UND_EREIGNISSE.md)
UNTERINDEX = {"LOW10.TLK": 5, "LOW13.TLK": 8, "LOW14.TLK": 9, "LOW37.TLK": 8, "LOW38.TLK": 9, "LOW39.TLK": 10, "LOW40.TLK": 11, "LOW41.TLK": 12}
# Diese Personen verabschieden sich nicht: das Gespräch ist einfach zu Ende (F147)
OHNE_ABSCHIED = {"FST135.TLK", "FST167.TLK"}
# Stadtnummer der Gruppe (Rückruf 27: Thema → Stadt) und Ortskennung der Editor-Wortliste
STADT = {7: "KVIRASIM", 8: "GASHOK", 10: "TIEFHUS", 11: "TJOLMAR"}

# Dateien: Präfix, Titel, TLK-Namen (Reihenfolge = Reihenfolge in der Datei)
GRUPPEN = [
    ("kvirasim", "Kvirasim", ("KVIR",)),
    ("gashok", "Gashok", ("GASINFO", "TAVGAS", "GASH")),
    ("finsterkoppen", "Finsterkoppen", ("FINS",)),
    ("lowangen", "Lowangen", ("TAVLOW", "LOW", "L_STREET")),
    ("tiefhusen", "Tiefhusen", ("TIEF",)),
    ("tjolmar", "Tjolmar", ("TJOL",)),
    ("markt", "Marktstände", ("MARKET",)),
    ("reise", "Reise: Herbergen, Hütten und Begegnungen", ("FST", "FRP")),
    ("suempfe", "Altsvelltsümpfe", ("SWAMP",)),
    ("binge", "Zwergenbinge", ("GOLEM",)),
    ("blutzinnen", "Blutzinnen", ("BLUT",)),
]

# Forum D-01 (Nutzerentscheidung 12.12.2026, fest): Hinweise auf Ingramosch und die Richtung nach Tjolmar.
# ANHANG: (TLK, Textnummer) → eigener Satz, der direkt nach dieser Originalantwort folgt, oder (Satz, Tagebucheintrag)
ANHANG = {
    ("LOW02.TLK", 12): "„Tjolmar liegt weit im Nordwesten, am oberen Svellt. Solange die Orks vor der Stadt stehen, ist der Weg "
                       "dorthin freilich ein Wagnis.“",
    ("LOW15.TLK", 9): "„Er stammt aus Tjolmar, hoch oben im Nordwesten. Wer ihn sucht, sollte wohl dort anfangen.“",
    # Forum D-07 (Nutzerentscheidung 12.12.2026, fest): Richtung nach Finsterkoppen (Binge), in Hiltorp und Nordhag genau
    ("LOW44.TLK", 10): "„Sucht Ihr aber eine Binge, über die man heute noch etwas weiß, dann geht in den Finsterkamm, nach "
                       "Südosten. Hinter Neulowangen liegt Hiltorp, dort fragt weiter.“",
    ("FRP23B.TLK", 8): "„Folgt der Straße nach Osten bis Hiltorp; von dort soll ein Weg nach Süden ins Gebirge führen.“",
    ("FRP24B.TLK", 7): "„Von hier aus liegt jedenfalls alles, was im Finsterkamm von Belang ist, im Südwesten.“",
    ("FRP26B.TLK", 11): "„Finsterkoppen liegt östlich von hier, jenseits der Berge; man kommt über Nordhag oder über Hiltorp "
                        "dorthin.“",
    ("FRP32D.TLK", 10): ("„Den Weg findet Ihr leicht: Verlasst Hiltorp nach Westen, gleich hinter dem Dorf zweigt ein Bergtal "
                         "nach Süden ab. Dem folgt Ihr durch die Schluchten immer weiter südwärts, an zwei Abzweigungen vorbei, "
                         "bis ein steiler Pfad nach Westen den Berg hinaufführt. Oben liegt Finsterkoppen.“",
                         "Der Weg nach Finsterkoppen (Hubbert in Hiltorp): von Hiltorp nach Westen, gleich hinter dem Dorf das "
                         "Bergtal nach Süden, an zwei Abzweigungen vorbei immer südwärts, bis ein steiler Pfad nach Westen den "
                         "Berg hinaufführt."),
    ("FRP25B.TLK", 8): ("„Genauer gesagt: Von Nordhag aus geht es nach Nordwesten in die Berge, bis der Weg in ein Tal nach "
                        "Norden einbiegt. Dem folgt Ihr, bis linker Hand ein steiler Pfad nach Westen den Berg hinaufführt – "
                        "dort oben ist Finsterkoppen.“",
                        "Der Weg nach Finsterkoppen (Zuliana in Nordhag): von Nordhag nach Nordwesten in die Berge, dann im "
                        "Tal nach Norden, bis linker Hand ein steiler Pfad nach Westen den Berg hinaufführt."),
}
# A97 (T-30, Nutzerentscheidung 18.12.2026): Nach dem Hinweis auf Tjolmar den Weg beschreiben lassen: Geographie +2 des
# besten Helden; gelungen zeichnet er den Weg in die Karte (die Abschnitte bis Tjolmar werden bekannt) und bekommt 30 AP,
# misslungen bleibt die Karte leer. Je Ort einmal. (TLK, Textnummer) bzw. (TLK, Thema aus NEU) → (Ort, Abschnitte)
WEG_TJOLMAR = {
    ("LOW02.TLK", 12): ("lowangen", (108, 102, 15, 170, 164, 165, 166, 167, 174, 56, 57, 58, 59, 19, 140, 139, 61, 148, 147,
                                     152, 157, 253, 23, 24)),
    ("TIEF08.TLK", "ingramosch"): ("tiefhusen", (22, 23, 24)),
}
WEG_AP = 30
WEG_FRAGE = "„Könnt Ihr uns den Weg nach Tjolmar genauer beschreiben?“"
WEG_DANKE = "„Danke, das genügt.“"
WEG_GELUNGEN = ("{held} lässt sich den Weg Schritt für Schritt beschreiben, fragt nach Furten, Abzweigungen und "
                "Landmarken und zeichnet ihn mit einem Stück Kohle sorgfältig in Eure Karte ein.")
WEG_MISSLUNGEN = ("{held} hört aufmerksam zu und nickt immer wieder, doch am Ende schwirren {hero_ihm} die Namen von Furten, "
                  "Hügeln und Weilern nur so durch den Kopf. Auf der Karte bleibt der Weg weiß.")


def weg_beschreiben(e, ort, abschnitte):
    """A97 (T-30): Wegbeschreibung nach Tjolmar; liefert (Eingang, Ausgang)."""
    merker = f"{ort}_route_to_tjolmar_asked"
    mehr = G.mehr_inhalt(e, C.flag(merker, False))
    aus = e.notiz("weiter")
    mehr.false >> aus
    m = e.mc("=" + WEG_FRAGE, "=" + WEG_DANKE)
    mehr.true >> m
    m.o2 >> aus
    h = e.held("best", nach=("skill", G.GEOGRAPHIE))
    p = e.probe("skill", G.GEOGRAPHIE, mod=2, wer="ref", ref=h)
    e.kette(m.o1, e.setze(merker), h, p)
    e.kette(p.success, e.text(eigen=WEG_GELUNGEN.format(held=h.held)), e.engine("mark_section_known", *abschnitte),
            e.ap(WEG_AP, ziel="ref", ref=h), aus)
    e.kette(p.fail, e.text(eigen=WEG_MISSLUNGEN.format(held=h.held, hero_ihm=f"{{hero:{h.id}:ihm}}")), aus)
    return mehr, aus


# NEU: TLK → {Thema: eigene Antwort} für Themen, die das Skript nicht kennt (beim zweiten Mal „weiß nicht mehr“)
NEU = {
    "TIEF10.TLK": {"ingramosch": "„Ingramosch? Der ist vor einigen Wochen hier durchgekommen, mit dem Staub der Blutzinnen an den "
                                 "Stiefeln. Hat ein Bier getrunken, kaum ein Wort gesagt und ist dann weiter nach Norden, heim nach "
                                 "Tjolmar. Wer ihn so erlebt hat wie ich, glaubt nicht an das Gerede vom Verrat.“"},
    "TIEF08.TLK": {"ingramosch": "„Ein Zwerg dieses Namens hat einmal eine Nacht bei mir verbracht und im Voraus bezahlt – so etwas "
                                 "vergisst ein Wirt nicht. Er wollte nach Tjolmar, ein gutes Stück nördlich von hier, flussaufwärts "
                                 "am Svellt. Seit man den Tjolmarern Verrat nachsagt, zieht kaum noch jemand dorthin.“"},
    "TIEF13.TLK": {"ingramosch": "„Der Tjolmarer Zwergenprinz? Man munkelt, er sei wieder daheim in Tjolmar, oben im Norden, wo der "
                                 "Svellt aus den Bergen kommt. Bei allem, was man über die Tjolmarer erzählt, würde ich da nicht "
                                 "ohne Not hingehen.“"},
}


def lade_meta():
    """TLK-Name → {name, pic, toleranz, nummern [(nr, rückruf)], gruppe} aus gespraeche.json."""
    return {x["tlk"]: x for x in json.load(open(WURZEL / "tools/daten/gespraeche.json", encoding="utf-8"))}


class Gespraech:
    """Baut ein Stichwort-Gespräch; c.e ist das Ereignis (Gespräch) aus bau.py."""

    def __init__(self, datei, tlk, meta):
        self.tlk, self.meta = tlk, meta
        self.skript = tlk_skript.parse_skript((TLK / tlk).read_bytes().rstrip(b"\x00\x1a").decode("cp437"))
        nummern = meta["xdialog2"]
        self.rr = nummern[0]["rueckruf"] if nummern else 0
        self.sub = UNTERINDEX.get(tlk)
        self.tote = []          # (Thema, Gruppe) im Original unerreichbar
        self.ign = None         # Wurzel des IGNORANCE-Zweigs (Ziel von NULL)
        name = self.skript["name"] or tlk
        notiz = [f"Gesprächsskript {tlk}" + (f", Gesprächsnummer 0x{nummern[0]['nr']:02x}" if nummern else "") +
                 (f", Rückruf {self.rr}" if self.rr else ", ohne Rückruf") + ".",
                 "Antworten und Autorenkommentar: GESPRAECHE.md; Wirkungen der Rückrufe: ORTE_UND_EREIGNISSE.md bzw. GESPRAECHE.md."]
        self.e = datei.ereignis(tlk[:-4], name, notiz=" ".join(notiz))
        self.e.gespraech(name, bild=self.skript["pic"], geduld=self.skript["toleranz"],
                         dsa={"tlk": tlk, **({"number": nummern[0]["nr"], "callback": self.rr} if nummern else {})})

    # ------------------------------------------------------------ Hilfen
    def kette(self, *knoten):
        """Verbindet über „weiter“; liefert den ersten Knoten (None-Einträge werden übersprungen)."""
        k = [x for x in knoten if x is not None]
        if not k:
            return None
        self.e.kette(*k)
        return k[0]

    def ende_aerger(self):
        """Gespräch beenden, Ärger-Zähler := TOLERANCE + 6 (die Person redet eine Weile nicht mehr)."""
        e = self.e
        return self.kette(e.zaehler("dialog_anger", "tolerance+6", op="set"), e.ende())

    def lerne(self, nr):
        return self.e.stichwort(T[nr])

    def ailian_stufe(self):
        """`lowangen_ailian_state` 0 → 1 (Hinweis auf Ailian)."""
        w = self.e.wenn(C.zaehler("lowangen_ailian_state", "==", 0))
        w.true >> self.e.zaehler("lowangen_ailian_state", 1, op="set")
        return w

    def ailian(self):
        """Ailian-Hinweis – `lowangen_ailian_known` ≠ 0xff → `lowangen_ailian_known` := 1, Thema 0x2e, `lowangen_ailian_state` 0 → 1."""
        e = self.e
        w = e.wenn(C.zaehler("lowangen_ailian_known", "!=", 0xFF))
        w.true >> e.zaehler("lowangen_ailian_known", 1, op="set") >> self.lerne(0x2E) >> self.ailian_stufe()
        return w

    def muehle(self):
        """Knoten 0x60 (Gashok): Thema 0x31 Artherion; `game_artherion_hint_2` = 0 → `game_artherion_hint_3`, `game_artherion_hint_1` := 1 (Artherions Hütte, T5).
        Das Gespräch geht weiter (F141)."""
        e = self.e
        w = e.wenn(C.flag("game_artherion_hint_2", False))
        a = self.kette(self.lerne(0x31), w)
        w.true >> e.setze("game_artherion_hint_3") >> e.setze("game_artherion_hint_1")
        return a

    def janein(self, *codes):
        """Text(e) + Ja/Nein (GLOBLTXT 446/447 als eigene Antworttexte, wie in den Ereignissen)."""
        return self.e.janein(*codes) if codes else (None, self.e.mc("=Ja", "=Nein"))

    # ------------------------------------------------------------ Rückruf-Aktionen
    def aktion(self, akt):
        """Wirkung von Aktion akt (> 0) im Rückruf dieses Gesprächs; liefert den ersten Knoten (oder None)."""
        e, rr, k = self.e, self.rr, self.kette
        lern = {(3, 1): 0x48, (3, 2): 0x49, (3, 3): 0x4A, (5, 1): 0x4B, (5, 2): 0x4D, (5, 3): 0x4C, (5, 4): 0x4E, (6, 1): 0x4F,
                (7, 1): 0x50, (7, 3): 0x51, (8, 3): 0x52, (9, 3): 0x53, (9, 4): 0x54, (10, 3): 0x55, (11, 2): 0x56, (11, 3): 0x53,
                (12, 2): 0x57, (12, 3): 0x58, (13, 2): 0x5A, (14, 2): 0x5B, (15, 1): 0x4F, (15, 2): 0x50, (17, 1): 0x50,
                (17, 2): 0x53, (22, 1): 0x5F}
        if (rr, akt) in lern:
            return self.lerne(lern[(rr, akt)])
        if rr in (1, 4) and akt == 1:          # Tempelverbot
            return k(e.engine("ban_from_temple"), self.ende_aerger())
        if rr == 23 and akt == 1:              # Hausverbot in der Schmiede
            return k(e.engine("ban_from_smithy"), self.ende_aerger())
        if rr == 2:                            # FINS01: Rückruf-Aktion n → `finster_mine_key_state` := n (FK7)
            return e.zaehler("finster_mine_key_state", akt, op="set")
        if rr == 3 and akt == 4:               # Stadtplan zeigen (Vollbild aus LOWANGEN.AIF, Vermutung)
            _, m = self.janein()
            m.o1 >> e.bild("LOWANGEN.AIF", 0)
            return m
        if rr == 7 and akt == 2:
            return k(e.setze("lowangen_ingerimm_priest_blutzinnen_hint"), self.lerne(0x13))
        if rr in (8, 9) and akt in (1, 2):     # Herberge: wie Rückruf 24
            return self.inn(akt)
        if (rr, akt) in ((8, 4), (10, 2)):
            return self.ailian()
        if rr in (10, 11, 12, 13, 14) and akt == 1:
            return self.wein()
        if rr == 12 and akt == 4:
            return k(self.lerne(0x59), e.zaehler("lowangen_letzte_stund_pact_told", 1, op="set"))
        if rr == 12 and akt == 5:
            return k(e.setze("kvirasim_intro_topics_2"), self.lerne(0x2C), self.ailian_stufe())
        if rr == 16 and akt in (1, 2, 3):
            w = e.wenn(C.flag("lowangen_roglima_legend_told", False))
            w.true >> self.legende(akt)
            return w
        if rr == 16 and akt == 4:
            w = e.wenn(C.flag("lowangen_roglima_legend_told", False))
            w.true >> self.lerne(0x5C)
            return w
        if rr == 18 and akt == 1:
            w = e.wenn(C.flag("lowangen_zaskia_tip", False))
            w.true >> self.lerne(0x5D) >> e.setze("lowangen_zaskia_tip")
            return w
        if rr == 21 and akt == 1:
            return k(self.lerne(0x60), self.ailian_stufe())
        if rr in (21, 35) and akt == 2:
            return self.ailian_stufe()
        if rr == 24:
            if akt in (1, 2):
                return self.inn(akt)
            if akt == 3 and self.sub == 5:     # Umya Tjolgarn (LOW10) nennt Ailian, LOW13 und LOW14 nennen Ansvell (F139)
                return self.ailian()
            if akt == 3 and self.sub in (8, 9):
                return k(e.setze("game_ansvell_hint"), self.lerne(0x0D))
        if rr in (24, 25) and akt == 96:
            return self.muehle()
        if rr in (24, 25, 42, 43) and akt == 99:
            return self.ende_aerger()
        if rr == 25 and akt == 1:
            return e.engine("tavern_meal")
        if rr == 26 and akt == 1:
            return self.wein()
        if rr == 28:
            if akt == 1:
                return e.engine("tavern_meal")
            return self.bordell(akt + 7)
        if rr == 29:
            if self.sub == 10:                 # Laden 10 (Desdira Falkenbach): jede Aktion
                return k(e.setze("game_first_inn_dream_seen"), self.lerne(0x2D))
            if akt == 3 and self.sub in (8, 11):   # über Rückruf 19 bzw. 20
                return self.lerne(0x5E if self.sub == 8 else 0x5F)
            return None
        if rr == 30 and akt == 1:              # Einsiedlerin bewirtet, Gespräch geht weiter
            return k(e.text("XD13"), e.wirkung("hunger", "=0"), e.wirkung("thirst", "=0"))
        if rr == 31 and akt == 1:              # Iwain erzählt: XD14 … XD19; der Merker gilt dem Geschimpfe danach (A0 E13, F95)
            return k(*[e.text(f"XD{i}") for i in range(14, 20)], e.setze("reise_a0_armed_man_talked_to"), self.ende_aerger())
        if rr == 32 and akt == 1:              # Schäfer und Elfen: nur mit Elf in der Gruppe; das Gespräch geht weiter (F141);
            # das Original spielt kein Lied: XD21, Kräutertrunk (146), `reise_a167_shepherd_gave_healing_potion` := 1, dann Warten auf Klick/Taste (das tut der Textknoten)
            w = e.wenn(C.klasse(10, 11, 12))
            t, m = self.janein("XD20")
            w.true >> t
            m.o1 >> self.kette(e.text("XD21"), e.item(146), e.setze("reise_a167_shepherd_gave_healing_potion"))
            return w
        if rr in (33, 36, 38) and akt in (1, 2):
            return self.inn(akt)
        if rr in (33, 38) and akt == 3 or rr == 34 and akt == 1:
            return k(e.setze("game_finsterkoppen_hint"), self.lerne(0x0C))
        if rr == 36 and akt == 3 or rr == 35 and akt == 1:
            return k(e.setze("game_salamander_stones_hint"), self.lerne(0x0E))
        if rr == 37 and akt == 1:
            return k(e.setze("game_first_inn_dream_seen"), self.lerne(0x2D))
        if rr == 39:
            return self.dragan(akt)
        if rr == 40 and akt == 1:
            return self.brin()
        if rr == 41 and akt == 1:
            return self.unterkunft24()
        if rr == 41 and akt == 2:              # `lowangen_dragan_tip_raisha` |= 2 (Bit 1: Unterkunft 24 nennt Raisha)
            w = e.wenn(C.zaehler("lowangen_dragan_tip_raisha", "<", 2))
            w.true >> e.zaehler("lowangen_dragan_tip_raisha", 2)
            return w
        if rr == 42 and akt == 96:
            return self.muehle()
        if rr == 43 and akt == 98:             # Taverngerücht: `gashok_tavern_rumour_count` zählt über alle drei Gäste; beim 3. Mal das Gerücht (G13),
            return self.geruecht()             # sonst eine Ausweichantwort XD51–XD55 und Gesprächsende mit Ärger
        if rr == 44:
            if akt == 1:
                w = e.wenn(C.zaehler("gashok_valpor_visits", "==", 0))
                w.true >> e.zaehler("gashok_valpor_visits", 1, op="set")
                return k(self.lerne(0x38), w)
            if akt == 2:
                return e.setze("game_artherion_hint_2")
            if akt == 96:
                return self.muehle()
        if rr == 45 and akt == 1:              # Der Säufer (TH8), Gespräch endet
            return k(e.zaehler("dialog_anger", "tolerance+6", op="set"), e.sprung("TH8", datei=("stadt_tiefhusen.devt", "tiefhusen")))
        raise ValueError(f"{self.tlk}: Aktion {akt} im Rückruf {rr} nicht umgesetzt")

    def geruecht(self):
        """Rückruf 43, Aktion 98: `gashok_tavern_rumour_count` ≠ 0xff → +1; = 3 → Gerücht (Ereignis G13, Gespräch endet);
        sonst zufällig XD51–XD55 und Gesprächsende (Ärger := TOLERANCE + 6)."""
        e = self.e
        offen = e.wenn(C.zaehler("gashok_tavern_rumour_count", "!=", 0xFF))
        drei = e.wenn(C.zaehler("gashok_tavern_rumour_count", "==", 3))
        offen.true >> e.zaehler("gashok_tavern_rumour_count", 1) >> drei
        drei.true >> e.sprung("G13", datei=("stadt_gashok.devt", "gashok"))
        z = e.zufall(20, 20, 20, 20)
        offen.false >> z
        drei.false >> z
        fin = self.ende_aerger()
        for port, nr in zip(("b1", "b2", "b3", "b4", "else"), range(51, 56)):
            z.port(port) >> e.text(f"XD{nr}") >> fin
        return offen

    def inn(self, akt):
        """Herberge (auch unterwegs): 1 Zimmer, 2 Verpflegung; danach geht das Gespräch weiter (F140)."""
        return self.e.engine("inn_lodging" if akt == 1 else "inn_meal")

    def wein(self):
        """ (Lowanger Tavernen während der Belagerung): der ganze Ablauf des Icons „Essen und Trinken“ –
        TV125 Ja/Nein, Hunger/Durst gesenkt ((21 − Tavernengüte) × 30), TV126, Zeit +30 Min., Zeche und Zechen-Probe.
        Godot: Engine-Funktion tavern_refresh ruft TavernService.siege_wine(); danach geht das Gespräch weiter (F140)."""
        return self.e.engine("tavern_refresh")

    def bordell(self, xd):
        """XD9 (Zimmer) bzw. XD10 (Gesprächsende) mit Ja/Nein; Ja: 5 D (500 H) je marschfähigem Held –
        zu wenig: XD11, sonst XD12, 8 Std., Bezahlung, Ende des Tavernenbesuchs (Godot: tmp_tavern_leave → TavernService.apply_event); danach GLOBLTXT 377.
        Das Gespräch endet nur nach der bezahlten Nacht (F142)."""
        e = self.e
        t, m = self.janein(f"XD{xd}")
        geld = e.wenn(C.geld(">=", "500*party_size"))
        m.o1 >> geld
        geld.false >> e.text("XD11", "GL377")
        e.kette(geld.true, e.text("XD12"), e.stunden(8), e.geld("-500*party_size"), e.zaehler("tmp_tavern_leave", 1, op="set"),
                e.text("GL377"), e.ende())
        return t

    def legende(self, knoten):
        """ (Roglima): XD(Knoten−1), Ja/Nein; Ja: XD3 … XD8, nach jedem Teil Ja/Nein (Nein bricht ab); immer `lowangen_roglima_legend_told` := 1; das Gespräch geht weiter (F141)."""
        e = self.e
        fin = e.setze("lowangen_roglima_legend_told")
        t, m = self.janein(f"XD{knoten - 1}")
        m.o2 >> fin
        vorher = m.o1
        for i in range(3, 9):
            ti = e.text(f"XD{i}")
            vorher >> ti
            if i == 8:
                ti >> fin
                break
            mi = e.mc("=Ja", "=Nein")
            ti >> mi
            mi.o2 >> fin
            vorher = mi.o1
        return t

    def dragan(self, akt):
        """Rückruf 39 (Dragan, LW18): K1 Auftrag, K2–K5 Auskünfte, K6 Ailian-Hinweis."""
        e = self.e
        if akt == 1:                           # Auftrag nach erledigten Aufträgen `lowangen_dragan_quests_done`; danach will Dragan vorerst nicht mehr reden (F143)
            fin = self.ende_aerger()
            stufen = []
            for n, (frage, ja, merker, tagebuch, item) in enumerate((("XD22", "XD26", "lowangen_dragan_quest_vinsalter_accepted", "XD44", None),
                                                                     ("XD23", "XD27", "lowangen_brooch_state", "XD45", None),
                                                                     ("XD23", "XD28", "lowangen_dragan_quest_parcel_accepted", "XD46", 330))):
                w = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", n))
                t, m = self.janein(frage)
                w.true >> t
                m.o1 >> self.kette(e.text(ja), e.zaehler(merker, 1, op="set"), e.item(item) if item else None, e.tagebuch(tagebuch), fin)
                m.o2 >> e.text("XD25") >> fin
                if stufen:
                    stufen[-1].false >> w
                stufen.append(w)
            drei = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 3))
            stufen[-1].false >> drei
            drei.true >> fin
            drei.false >> e.text("XD24") >> fin
            return stufen[0]
        if akt == 3:                           # `lowangen_dragan_tip_raisha` |= 1 (Bit 0: Dragan nennt Raisha)
            w = e.wenn(C.zaehler("lowangen_dragan_tip_raisha", "==", 0), C.zaehler("lowangen_dragan_tip_raisha", "==", 2), oder=True)
            rest = self.kette(e.tagebuch("XD48"), e.zaehler("lowangen_dragan_owes_information", 0, op="set"))
            w.true >> e.zaehler("lowangen_dragan_tip_raisha", 1) >> rest
            w.false >> rest
            return w
        auskunft = {2: ("lowangen_dragan_tip_brin", "XD47"), 4: ("lowangen_dragan_tip_jandora", "XD49"), 5: ("lowangen_dragan_tip_falkert", "XD50")}
        if akt in auskunft:
            merker, tb = auskunft[akt]
            return self.kette(e.zaehler(merker, 1, op="set"), e.tagebuch(tb), e.zaehler("lowangen_dragan_owes_information", 0, op="set"))
        if akt == 6:                           # Ailian-Hinweis: `lowangen_ailian_state` < 3 und ≠ 0xff → 3, wenn der Salamanderstein bei Gavron ist (`game_salamander_stone_lost` = 1), sonst 1
            w = e.wenn(C.zaehler("lowangen_ailian_state", "<", 3), C.zaehler("lowangen_ailian_state", "!=", 0xFF))
            stein = e.wenn(C.zaehler("game_salamander_stone_lost", "==", 1))
            w.true >> stein
            stein.true >> e.zaehler("lowangen_ailian_state", 3, op="set")
            stein.false >> e.zaehler("lowangen_ailian_state", 1, op="set")
            return self.kette(e.zaehler("lowangen_dragan_owes_information", 0, op="set"), e.zaehler("lowangen_ailian_known", 1, op="set"), self.lerne(0x2E), w)
        raise ValueError(f"Dragan: Aktion {akt}")

    def brin(self):
        """ (LOW63, Brin Vaskendantz): `lowangen_lodging_22_free_today` = 0 → XD33; sonst XD29 Ja/Nein → Ja: 50 H je Held – zu wenig: XD31, XD32;
        sonst XD30, bezahlen, `lowangen_booked_lodging` := 0x3f; Nein: XD32. Das Gespräch endet mit Ärger (F144)."""
        e = self.e
        fin = self.ende_aerger()
        frei = e.wenn(C.zaehler("lowangen_lodging_22_free_today", "!=", 0))
        frei.false >> e.text("XD33") >> fin
        t, m = self.janein("XD29")
        frei.true >> t
        geld = e.wenn(C.geld(">=", "50*party_size"))
        m.o1 >> geld
        m.o2 >> e.text("XD32") >> fin
        geld.false >> e.text("XD31", "XD32") >> fin
        geld.true >> self.kette(e.text("XD30"), e.geld("-50*party_size"), e.zaehler("lowangen_booked_lodging", 0x3F, op="set"), fin)
        return frei

    def unterkunft24(self):
        """ (LOW65, Unterkunft (12,23)): XD34 mit ① XD35 ② XD36 ③ XD37; ①/② → XD38; ③ → `lowangen_lodging_24_free_today` ≠ 0: XD40, XD41, `lowangen_booked_lodging` := 0x41,
        sonst XD39. Das Gespräch endet mit Ärger (F145)."""
        e = self.e
        fin = self.ende_aerger()
        t = e.text("XD34")
        m = e.mc("XD35", "XD36", "XD37")
        t >> m
        nein = e.text("XD38")
        nein >> fin
        m.o1 >> nein
        m.o2 >> nein
        frei = e.wenn(C.zaehler("lowangen_lodging_24_free_today", "!=", 0))
        m.o3 >> frei
        frei.true >> e.text("XD40", "XD41") >> e.zaehler("lowangen_booked_lodging", 0x41, op="set") >> fin
        frei.false >> e.text("XD39") >> fin
        return t

    # ------------------------------------------------------------ Bedingungen (Rückruf-Modus 0: welche Gruppe gilt)
    def gruppe(self, nr, bauer):
        """Wählt die Gruppe (Bedingungsnummer) eines Themas nach dem Rückruf; bauer = {bed: Funktion, die die Kette der Gruppe baut}.
        Gruppen, die der Rückruf nie wählt, werden nicht gebaut (self.tote). Liefert die Wurzel."""
        e, rr = self.e, self.rr
        gebaut = {}

        def g(b):
            if b not in bauer:
                return None
            if b not in gebaut:
                gebaut[b] = bauer[b]()
            return gebaut[b]
        def zwei(bed, wahr=1, falsch=0):
            w = e.wenn(*bed) if isinstance(bed, list) else e.wenn(bed)
            w.true >> g(wahr)
            if g(falsch) is not None:
                w.false >> g(falsch)
            return w
        auswahl = None
        if rr == 2 and nr == 0x2A:             # Variante = `finster_mine_key_state`; bei 2 erhält die Gruppe den Goldschlüssel (Item 195)
            stufen = []
            for b in sorted(x for x in bauer if x):
                w = e.wenn(C.zaehler("finster_mine_key_state", "==", b))
                w.true >> (self.kette(e.item(195), g(b)) if b == 2 else g(b))
                if stufen:
                    stufen[-1].false >> w
                stufen.append(w)
            if g(0) is not None:
                stufen[-1].false >> g(0)
            auswahl = stufen[0]
        elif rr == 12 and nr == 0x2E:
            auswahl = zwei(C.zaehler("lowangen_letzte_stund_pact_told", "==", 1))
        elif rr == 16 and nr == 1:
            auswahl = zwei(C.flag("lowangen_roglima_legend_told"))
        elif rr == 18 and nr == 4:             # Gruppe 1, wenn Tipp gegeben oder Charisma-Probe schon bestanden; danach (solange
            # nicht bestanden) Charisma-Probe +4 des ersten marschfähigen Helden
            def probe(ziel):
                h = e.held("first")
                p = e.probe("attribute", "charisma", mod=4, wer="ref", ref=h)
                h >> p
                p.success >> e.setze("lowangen_kysira_charisma_passed") >> ziel
                p.fail >> ziel
                h.none >> ziel
                return h
            w = e.wenn(C.flag("lowangen_zaskia_tip"), C.flag("lowangen_kysira_charisma_passed"), oder=True)
            offen = e.wenn(C.flag("lowangen_kysira_charisma_passed", False))
            w.true >> offen
            offen.true >> probe(g(1))
            offen.false >> g(1)
            w.false >> probe(g(0))
            auswahl = w
        elif rr == 27 and nr in (0, 1, 2):     # zutreffende oder falsche Aussage je 50 %
            z = e.zufall(50)
            z.b1 >> g(1)
            z.port("else") >> g(0)
            auswahl = z
        elif rr == 27 and nr in STADT:
            auswahl = zwei(C.welt("location", STADT[nr]))
        elif rr == 29 and nr == 5:             # Tageswurf des Ladens = 0
            auswahl = zwei(C.zaehler(f"lowangen_shop_{self.sub}_daily_roll", "==", 0))
        elif rr == 39 and nr in (4, 5, 6, 0x17, 0x2B):
            auswahl = zwei(C.zaehler("lowangen_dragan_owes_information", "!=", 0))
        elif rr == 39 and nr == 0x30:
            w = e.wenn(C.zaehler("lowangen_dragan_variants", "==", 0))
            w.true >> g(2)
            auswahl = w
            w.false >> zwei(C.zaehler("lowangen_dragan_owes_information", "!=", 0))
        elif rr == 39 and nr == 0x2F:
            auswahl = zwei(C.zaehler("lowangen_dragan_variants", "!=", 0), 2, 0)
        elif rr == 41 and nr == 4:
            auswahl = zwei(C.zaehler("lowangen_dragan_tip_brin", "!=", 0))
        elif rr == 43 and nr == 0x38:          # Kuslik: erst ab zwei bezahlten Runden (TavernService.prepare_event)
            auswahl = zwei(C.zaehler("tmp_tavern_rounds_paid", ">=", 2))
        elif rr == 46 and nr in (6, 0x11):
            auswahl = zwei(C.zaehler("lowangen_order_castle_quest_state", "==", 2))
        else:
            auswahl = g(0)
        self.tote += [(nr, b) for b in bauer if b not in gebaut]
        return auswahl

    # ------------------------------------------------------------ Themen
    def eintrag(self, nr, z):
        """Eine Antwortzeile: Text bzw. allgemeine Antwort, danach die Wirkung der Aktion. None = leer (zurück ins Menü)."""
        e = self.e
        anhang = []
        if z["text"]:
            inhalt = e.tlk(self.tlk, z["index"]) if z["inhalt"].strip() else None
            if inhalt is not None and (self.tlk, z["index"]) in ANHANG:
                eigen = ANHANG[self.tlk, z["index"]]
                satz, tagebuch = eigen if isinstance(eigen, tuple) else (eigen, None)
                anhang = [e.text(eigen=satz), e.tagebuch(eigen=tagebuch) if tagebuch else None]
        elif z["inhalt"] == "NULL":
            if self.ign is not None and not z["akt"]:
                return self.ign                # Text des Themas IGNORANCE aus diesem Skript
            inhalt = e.allgemein("ignorance")
        else:
            inhalt = e.allgemein(SCHLUESSEL[z["inhalt"]])
        aktion = self.aktion(abs(z["akt"])) if z["akt"] else None
        if z["text"] and (self.tlk, z["index"]) in WEG_TJOLMAR:
            ein, aus = weg_beschreiben(e, *WEG_TJOLMAR[self.tlk, z["index"]])
            erster = self.kette(inhalt, *anhang, ein)
            if aktion is not None:
                aus >> aktion
            return erster
        return self.kette(inhalt, *anhang, aktion)

    def thema(self, nr, zeilen):
        """Kette eines Themas: Gruppe nach dem Rückruf → der Reihe nach → Einträge."""
        e = self.e
        beds = list(dict.fromkeys(z["bed"] for z in zeilen))

        def baue(b):
            zs = [z for z in zeilen if z["bed"] == b]

            def f():
                if len(zs) == 1:
                    return self.eintrag(nr, zs[0])
                r = e.reihe(len(zs), bleibt=[i for i, z in enumerate(zs, 1) if z["akt"] < 0])
                for i, z in enumerate(zs, 1):
                    k = self.eintrag(nr, z)
                    if k is not None:
                        r.port(f"s{i}") >> k
                return r
            return f
        wurzel = self.gruppe(nr, {b: baue(b) for b in beds})
        if self.rr == 39:                      # Dragan: bei `lowangen_dragan_quests_done` = 3 setzt jede Abfrage `lowangen_dragan_quests_done` := 4 und `lowangen_dragan_owes_information` := 1
            w = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 3))
            w.true >> e.zaehler("lowangen_dragan_quests_done", 4, op="set") >> e.zaehler("lowangen_dragan_owes_information", 1, op="set") >> wurzel
            w.false >> wurzel
            wurzel = w
        return wurzel

    def bauen(self):
        e, st = self.e, self.e.start()
        # Steht ein Thema zweimal im Skript (TJOL06: TJOLMAR), hängt der Parser die Zeilen an dasselbe Thema an (Vermutung)
        nach = {}
        for t, z in self.skript["themen"]:
            if t.lower() in nach:
                e.daten["notes"] += f" Thema {t} steht zweimal im Skript; die Zeilen des zweiten Blocks sind angehängt (Vermutung: sie gehören zum selben Thema)."
            nach.setdefault(t.lower(), []).extend(z)
        themen = list(nach.items())
        if "ignorance" in nach:
            self.ign = self.thema(99, nach["ignorance"])
        if "intro" in nach:
            st.greeting >> self.thema(98, nach["intro"])
        abschied = self.thema(97, nach["getoff"]) if "getoff" in nach else None
        if self.tlk == "TJOL09.TLK":           # Bordell in Tjolmar: statt des Abschieds das Angebot einer Nacht (F146)
            abschied = self.bordell(10)
        elif self.tlk in OHNE_ABSCHIED:
            abschied = e.ende()
        if abschied is not None:
            st.farewell >> abschied
        if self.skript["toleranz"] == 0 and abschied is not None:
            st.refuse >> abschied              # TOLERANCE 0: Abschied mit dem Text von GETOFF
        else:
            st.refuse >> e.allgemein("refuse")   # sonst Sonderliste 102
        eintraege = [(t, z) for t, z in themen if t not in ("intro", "getoff", "ignorance")]
        neu = {t: x for t, x in NEU.get(self.tlk, {}).items() if t not in nach}
        eintraege += [(t, None) for t in neu]
        if eintraege or self.ign is not None:
            hub = e.themen([(t, "known" if MENU[t] == "unlock" else "always") for t, _ in eintraege])
            st.topics >> hub
            for t, z in eintraege:
                if t in neu:
                    r = e.reihe(2)
                    antwort = e.text(eigen=neu[t])
                    r.port("s1") >> antwort
                    if (self.tlk, t) in WEG_TJOLMAR:
                        antwort >> weg_beschreiben(e, *WEG_TJOLMAR[self.tlk, t])[0]
                    r.port("s2") >> e.allgemein("not_more")
                    hub.port(hub.thema[t]) >> r
                    continue
                hub.port(hub.thema[t]) >> self.thema(NR[t], z)
            if self.ign is not None:
                hub.unknown >> self.ign
        if self.tote:
            e.daten["notes"] += " Im Original unerreichbar (der Rückruf wählt diese Gruppe nie, nicht übernommen): " + \
                ", ".join(f"Thema {T.get(nr, nr)} Gruppe {b}" for nr, b in self.tote) + "."
        return self


def datei(prefix):
    """Gesprächsdatei eines Gebiets: Stichwort-Skripte, danach die Dialogbäume (gespraeche_baeume.py)."""
    import gespraeche_baeume
    meta = lade_meta()
    d = Datei(prefix, "dialog", kuerzel=ORTE, doku=DOKU)
    for tlk in meta:
        if praefix(tlk) == prefix:
            Gespraech(d, tlk, meta[tlk]).bauen()
    return gespraeche_baeume.anhaengen(d)


# für erzeuge.py: je Gebiet eine Datei
DATEIEN = [functools.partial(datei, p) for p, _, _ in GRUPPEN]


def praefix(tlk):
    """Datei (Präfix), in die eine TLK-Datei gehört."""
    for prefix, _, praefixe in GRUPPEN:
        if any(tlk.startswith(p) for p in praefixe):
            return prefix
    raise KeyError(f"{tlk}: keine Gesprächsdatei")


def dialog_id(nr):
    """Gesprächsnummer (XDIALOG2), TLK-Name („GASH09.TLK“) oder Dialogbaum mit Partner („LOW48.TLK#1“) → Gesprächs-ID."""
    if isinstance(nr, int):
        for tlk, m in lade_meta().items():
            if any(x["nr"] == nr for x in m["xdialog2"]):
                return f"{praefix(tlk)}.{tlk[:-4]}"
        raise KeyError(f"Gesprächsnummer {nr} unbekannt")
    tlk, _, partner = nr.upper().partition("#")
    daten = (TLK / tlk).read_bytes()
    if tlk_skript.ist_skript(daten):
        return f"{praefix(tlk)}.{tlk[:-4]}"
    mehrere = len(tlk_skript.lade_baum(daten)[0]) > 1
    if mehrere and not partner:
        raise ValueError(f"{nr}: Dialogbaum mit mehreren Partnern – „#Partner“ angeben")
    return f"{praefix(tlk)}.{tlk[:-4]}" + (f"_{partner}" if mehrere else "")


def setze_tlk(ordner):
    """TLK-Quelle beider Erzeuger umstellen (z. B. die TLK der englischen Fassung)"""
    global TLK
    import gespraeche_baeume
    TLK = gespraeche_baeume.TLK = Path(ordner)


def main():
    import argparse
    import subprocess
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--pruefen", action="store_true")
    ap.add_argument("--tlk", help="Ordner der TLK-Dateien (Standard: extracted/STAR/TLK)")
    ap.add_argument("--ziel", help="Ausgabeordner (Standard: godot/data/dsa/dialogs)")
    a = ap.parse_args()
    if a.tlk:
        setze_tlk(Path(a.tlk).resolve())
    ziel = Path(a.ziel).resolve() if a.ziel else None
    pfade = [erzeuger().schreibe(ordner=ziel, force=a.force) for erzeuger in DATEIEN]
    if a.pruefen:
        return subprocess.call(["node", "tools/ereignis_editor/check_cli.mjs", *map(str, pfade)], cwd=str(WURZEL))
    return 0


if __name__ == "__main__":
    sys.exit(main())
