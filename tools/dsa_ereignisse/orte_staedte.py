"""Feste Ereignisse der sechs Städte (ORTE_UND_EREIGNISSE.md §5–§10).

Je Stadt eine Datei stadt_<name>.devt. Godot ruft die Ereignisse an den in
„wo“ genannten Feldern auf (Feldwechsel bzw. Blick auf ein Feld/Objekt) –
die Koordinaten stehen nicht in den MAD-Dateien.
Gebäude (Objektcode 1) betritt Godot selbst über die Gebäudetabelle der
Stadt (SUBLOCS); die Gebäudeliste steht jeweils in den Notizen von „Gebäude“.
"""

from bau import Datei, C, ORTE, haus_pfad
from orte_strasse import flucht, kerker
import gemeinsam as G

DOKU = "docs/regeln/ORTE_UND_EREIGNISSE.md"
# Erster SUBLOCS-Eintrag der Städte (Gebäudecode 0x80 + n -> SUBLOCS[Basis + n - 1], ORTE_UND_EREIGNISSE.md 1)
KVIRASIM_SUBLOCS, GASHOK_SUBLOCS, FINSTER_SUBLOCS = 0, 9, 31
# Forum D-07 (Nutzerentscheidung 12.12.2026, fest): ungefähre Richtung zur Binge
ELSURION_FINSTERKAMM = ("Im Hinausgehen wendet er sich noch einmal um: „Sucht im Finsterkamm, südöstlich von Lowangen. Die Zwerge "
                        "dort werden Euch mehr sagen können.“")
ELSURION_FINSTERKAMM_TAGEBUCH = "Die Binge soll im Finsterkamm liegen, südöstlich von Lowangen."



# A97 (Z-02, Nutzerentscheidung 14.12.2026): Gerlanje ist eine Hexe
HEXENBLICK = 58
GERLANJE_WAREN = [126, 131, 132]          # Alraune, Thonnysblüte, Lotosblüte
GERLANJE_PREISE = {"223": 1000}           # Anti-Krankheitselixier 10 D (in Heller)
GERLANJE_NACHLASS = 20


def gerlanje_laden(e):
    k = e.laden("SHOP6")
    k.d.update(extra_items=GERLANJE_WAREN, discount=GERLANJE_NACHLASS, prices=GERLANJE_PREISE)
    return k


def gerlanje(e):
    """G7: Laden; mit A97 erkennt eine Hexe in der Gruppe Gerlanje (verdeckter Hexenblick, 1 AE, 15 AP) und bekommt
    seltene Kräuter und Nachlass – auch bei jedem späteren Besuch (`gashok_gerlanje_sister`)."""
    st = e.start()
    schwester = G.mehr_inhalt(e, C.flag("gashok_gerlanje_sister"))
    st >> schwester
    schwester.true >> e.text(eigen="Gerlanje nickt Euch wissend zu und zieht, ohne ein Wort zu verlieren, die Truhe mit den "
                                   "besonderen Kräutern unter dem Tisch hervor.") >> gerlanje_laden(e)
    laden = e.laden("SHOP6")
    neu = G.mehr_inhalt(e)
    schwester.false >> neu
    neu.false >> laden
    h = e.held("best", nach=("spell", HEXENBLICK), typen=[G.HEXE])
    neu.true >> h
    h.port("none") >> laden
    kann = e.wenn(C.engine("spell_known", HEXENBLICK, 1, h.id))
    h >> kann
    kann.false >> laden
    w = h.held
    t = e.text(eigen=f"Kaum steht Ihr im Zelt, da spürt {w} ein vertrautes Kribbeln hinter der Stirn. Ganz von selbst tastet "
                     "der Hexenblick nach der Kraft, die in dieser Frau wohnt – und für einen Herzschlag leuchten Gerlanjes "
                     "Augen in jenem rötlichen Schimmer auf, den nur eine Tochter Satuarias sehen kann. Den anderen entgeht "
                     "es; für sie ist Gerlanje nur eine alte Kräuterfrau zwischen Bündeln von Salbei und Wacholder.\n"
                     f"Auch Gerlanje hat es bemerkt. Lange mustert sie {w}, dann lächelt sie schief. <Sieh an, eine "
                     "Schwester. Selten genug, dass sich eine von uns nach Gashok verirrt. Die guten Sachen verkaufe ich "
                     "nicht an die Städter – aber für Euch hole ich sie aus der Truhe. Und zahlen sollt Ihr auch nicht, was "
                     "die Bürger zahlen.>")
    m = e.mc("=Nach dem Hexenzirkel fragen", "=Ihre Waren ansehen")
    e.kette(kann.true >> e.ae("-1", ziel="ref", ref=h), t, e.setze("gashok_gerlanje_sister"),
            e.ap(15, ziel="ref", ref=h), m)
    bonus = gerlanje_laden(e)
    m.o2 >> bonus
    e.kette(m.o1 >> e.text(eigen="<Ein Zirkel? Hier im Svellttal?> Gerlanje lacht leise und rührt in einem dampfenden "
                                 "Kessel. <Die Orks und die Bannstrahler haben uns in alle Winde verstreut. Aber ganz allein "
                                 "sind wir nicht. Draußen in den Wäldern westlich von Arsingen jagt eine Frau in grünem Leder "
                                 "– sie schießt schneller, als die meisten Männer ziehen können. Sie ist eine von uns, auch "
                                 "wenn sie es keinem Fremden verrät. Begegnet Ihr ihr, dann lasst die Waffen stecken.>"),
            e.tagebuch(eigen="Gerlanje, die Kräuterfrau in Gashok, ist eine Hexe. Sie hat uns von einer Jägerin in grünem "
                             "Leder erzählt, die in den Wäldern westlich von Arsingen jagt – auch sie soll eine Tochter "
                             "Satuarias sein."),
            bonus)


def haus(e, basis, code):
    """Gebäude betreten (Knoten „Gebäude betreten“) über den Gebäudecode einer Stadt."""
    return e.haus(haus_pfad(basis + (code & 0x7F) - 1))
# Sonderläden in Lowangen (LW20, LOW66/LOW67): 1 und 2 gemischt bei Raisha, 3 Waffen bei Falkert
SONDERLADEN = "lowangen_special_shop"
SONDERLAEDEN = [dict(number=1, kind="general", threshold=5, markup=200, food_markup=900, limit=15),
                dict(number=2, kind="general", threshold=8, markup=300, food_markup=1400, limit=10),
                dict(number=3, kind="weapons", threshold=7, markup=150, food_markup=0, limit=10)]
# Lowangen, Ankunft durch den Tunnel der Ordensburg (LW1 Modus 1): Das Original zeigt NAKED-Text 37, den es nicht gibt (E4);
# eigener Satz (Nutzerentscheidung 21.11.2026)
TUNNEL_ANKUNFT = "Als Ihr aus dem dunklen Stollen ins Licht tretet, drängen sich schon wieder Neugierige um Euch."
# Finsterkoppen: Die Gruppe ist in der unterirdischen Halle (zwischen den Portalwachen FK1 und FK5; für H68 in FK3)
IN_HALLE = "finster_in_hall"

# A97 (Z-19): Tauchstelle am Anleger von Tiefhusen (TH3)
TH3_GRUND = ("Neben dem Anleger ragt der Bug eines versenkten Orkboots aus dem Schlick, ein paar Schritt unter der "
             "Wasseroberfläche. Zwischen den zersplitterten Planken hängt ein prall gefüllter Lederbeutel. Wollt Ihr")


def th3_beute(e, ref):
    t = e.text(eigen="Im Lederbeutel klimpern Silbertaler – die Beute eines Raubzugs, die mit dem Boot unterging.")
    aus = e.notiz("Fund")
    e.kette(t, e.geld("+3W20*10"), aus)
    return t, aus


# A97 (Z-18): Tarnzauber (Harmlos, Adler/Wolf, Visibili) – wirken nur auf den Zaubernden; 40 AP je Stelle (einmal)
TARNUNG_AP = 40
TARNUNG_OPTIONEN = ((47, "{held} nimmt mit Harmlos die Gestalt eines Kindes an"),
                    (60, "{held} verwandelt sich mit Adler, Wolf in einen Hund"),
                    (75, "{held} wird mit Visibili unsichtbar"))
FK_TARNEN = ("Die Wachen lassen {held} nicht aus den Augen. Doch vielleicht erkennen sie nicht, was sie nicht sehen – oder "
             "was ihnen harmlos erscheint.")
FK_GETARNT = ("Die Wachen blinzeln verwirrt: Wo eben noch {held} stand, ist nichts Verdächtiges mehr zu sehen. Brummend "
              "wenden sie sich wieder der Gruppe zu.")
LW4_GETARNT = ("Die Gardisten durchwühlen Eure Rucksäcke – doch um {held} kümmert sich keiner. Wer achtet schon auf das, was "
               "er nicht sieht oder für harmlos hält?")
TH5_OPTIONEN = ("Mit Harmlos als Kind vorbeischlüpfen", "Mit Adler, Wolf als Hund vorbeitrotten",
                "Mit Visibili unsichtbar vorbeigehen")
# A97 (T-04): Betören am Wachposten vor der Burg
WACHE_BETOERT = "tiefhusen_castle_guard_charmed"
WACHE = {
    "frage": "Der Gardist mustert Euch noch einen Augenblick länger, als nötig wäre – vor allem die Frauen unter Euch. Wollt Ihr",
    "gelungen": "{held} tritt lächelnd näher und lobt die Rüstung des Gardisten. Nach ein paar Augenblicken senkt er die Lanze "
                "und beginnt zu plaudern: Der Burgherr sei seit Wochen nicht mehr im Hof gewesen, die Vorräte würden knapp, "
                "und nachts höre man aus dem Keller merkwürdige Geräusche – „Ratten, sagt der Hauptmann. Groß wie Hunde, "
                "sage ich.“ Dann räuspert er sich: „Aber hinein darf ich Euch trotzdem nicht lassen.“",
    "misslungen": "{held} lächelt den Gardisten an, doch der verzieht keine Miene. „Spart Euch die Mühe. Weiter!“",
    "tagebuch": "Der Wachposten vor Burg Tiefhusen hat geplaudert: Der Burgherr zeigt sich nicht mehr, die Vorräte werden "
                "knapp, und nachts soll es aus dem Keller merkwürdige Geräusche geben.",
}
TH5_FRAGE = "Wollt Ihr versuchen, Euch getarnt an der Wache vorbei in die Burg zu schleichen?"
TH5_HUND = ("Ein struppiger Hund trottet schnuppernd an der Wache vorbei, die ihm nur einen gelangweilten Blick schenkt. "
            "Im Hof der Burg ist niemand zu sehen. In einer Kammer neben dem Stall findet {held} eine unverschlossene Truhe "
            "und schleppt, so gut es mit den Zähnen geht, heraus, was darin liegt: einen Beutel Münzen und ein "
            "Fläschchen. Unbemerkt trottet {held} zurück.")
TH5_KIND = ("Ein kleines Kind schlüpft an der Wache vorbei, die nur grinsend den Kopf schüttelt. In einer Kammer neben dem "
            "Stall findet {held} eine unverschlossene Truhe mit einem Beutel Münzen und einem Fläschchen und schleicht "
            "damit wieder hinaus.")
TH5_UNSICHTBAR = ("Unsichtbar geht {held} an der Wache vorbei in den Burghof. In einer Kammer neben dem Stall steht eine "
                  "unverschlossene Truhe; {held} nimmt einen Beutel Münzen und ein Fläschchen heraus und verlässt die Burg "
                  "so lautlos, wie {held} gekommen ist.")
# Seit wann der Zorn der Zwerge zählt (Spielminuten, Formel now_minutes; FK2-Zeit)
ZORN_SEIT = "finster_wrath_since"
# A91 modern (Forum E-20): Warnung und Vertreibung statt des Todes der ganzen Gruppe
FK2_WARNUNG = "Die Zwerge werden Euch das nicht durchgehen lassen. Ihr solltet Finsterkoppen schleunigst über den Wegweiser verlassen!"
# Port (Forum Teil F): Süßigkeiten werden nach der Rückkehr durch den Tunnel beschlagnahmt (LW7)
LAKRITZE, BONBONS = 89, 90
LW7_SUESSES = ("Am Ende des Geheimgangs erwarten Euch die Wachen der Grauen Stäbe. „Zuckerwerk ist in der belagerten Stadt "
               "für die Kranken und Kinder bestimmt“, sagt einer und nimmt Euch alle Bonbons und Lakritze ab.")
# Port (Forum Teil F): kein Tunnel, solange eine andere Gruppe den Salamanderstein hat (LW7)
LW7_STEIN_ZURUECK = ("Ihr wollt den Tunnel betreten, doch ohne Eure Gefährten, die den Salamanderstein bei sich tragen, mögt Ihr "
                     "Lowangen nicht verlassen. Holt sie zuerst zu Euch.")
FK2_VERTRIEBEN = ("Unvermittelt seht Ihr Euch einer großen Schar erboster Zwerge gegenüber. Mit Axtstielen und Fäusten treiben sie "
                  "Euch unter Flüchen bis vor die Stadt und lassen Euch dort zerschlagen liegen. In Finsterkoppen seid Ihr nicht mehr willkommen.")
GEMEIN = ("stadt_gemein.devt", "stadt")


# Wasser, Wegweiser und Marktstände sind keine Ereignisse der Editor-Dateien (Nutzerentscheidung 30.10.2026): Godot
# löst sie selbst aus – Wasserkachel → W1 bzw. SU-15 (MapLoader.water_event), Wegweiser und Marktstände über
# BuildingEntrance. Die früheren Stadtereignisse K2/K3/K4, G4-x/G5/G8, TH2-x/TH6, TJ2-x/TJ3 und LW27 entfallen.


def gebaeude(d, eid, wo, tabelle):
    """Gebäude betreten (Objektcode 1): Ortscode → SUBLOCS → Gebäudetyp; jede andere Front = Wohnhaus (W3).
    Entfällt seit 03.11.2026 (Nutzerentscheidung): Godot erledigt das selbst (BuildingEntrance, DwellingVisit mit Abfuhr,
    Tipp-Häusern und den Zwergenhäusern FK3); die Gebäudetabellen stehen in ORTE_UND_EREIGNISSE.md."""
    return
    e = d.ereignis(eid, "Gebäude betreten", wo=wo,
                   notiz="Godot betritt das Gebäude über die SUBLOCS-Tabelle der Stadt; Öffnungszeiten usw. regeln die Gebäudetypen selbst (GEBAEUDE.md). "
                         "Gebäude (Feld: Ortscode, SUBLOCS, Art, Name):\n" + "\n".join(tabelle))
    st = e.start()
    hausfront = e.wenn(C.engine("facing_building"))
    st >> hausfront
    hausfront.true >> e.engine("enter_building_at_front")
    hausfront.false >> e.sprung("W3", datei=GEMEIN)


def tipp_merker(i):
    """Merker „Wohnhaus mit Ratschlag i besucht“ (0–7 Kvirasim, 8–15 Gashok)"""
    return f"{'kvirasim' if i < 8 else 'gashok'}_advice_house_{i}_visited"


def tipp_haeuser(d, eid, karte, liste):
    """Wohnhäuser mit Ratschlag (W3): liste = [(i, (x, y)), …] – Tipp-Haus i, Standfeld der Gruppe. Den Ort trägt die
    Auslöser-Ebene der Kartenszene („Schritt gegen“, Bezug Standfeld; tools/dsa_ereignisse/ausloeser.py); Godot
    (DwellingVisit) startet das Ereignis, wenn die Gruppe von dort in ein Wohnhaus gehen will."""
    for i, feld in liste:
        e = d.ereignis(f"{eid}-{i}", f"Wohnhaus mit Ratschlag {i}", wo=f"Schritt in eine nicht belegte Hausfront, Gruppe steht auf {feld}",
                       notiz="Die Koordinate ist die Standposition der Gruppe, nicht das Hausfeld. Erster Besuch: Ratschlag, danach H49.")
        st = e.start()
        neu = e.wenn(C.flag(tipp_merker(i), False))
        st >> neu
        neu.true >> e.text(f"H{16 + 2 * i}", bild=("HEADS.NVF", 199 + i), titel=f"H{17 + 2 * i}") >> e.setze(tipp_merker(i))
        neu.false >> e.text("H49", bild=("HEADS.NVF", 199 + i), titel=f"H{17 + 2 * i}")


# ====================================================================== Kvirasim
def kvirasim():
    d = Datei("stadt_kvirasim", "static", kuerzel=ORTE, prefix="kvirasim", doku=DOKU + " §5")

    e = d.ereignis("K1", "Ankunft: Elsurion und Sudran", wo="Feldwechsel auf (14,7) (15,7) (15,8) (16,7) (14,8) (14,9) (15,9) (13,8) (15,6) (15,10) – rund um den Marktplatz; einmalig",
                   notiz="Im selben Schritt kein Straßenereignis (sonst beim nächsten Feldwechsel). Die Taverne „Liebliche Au“ (0x83) wird betreten; "
                         "die Uhr wird bis zum nächsten 20:00 vorgestellt.")
    st = e.start()
    w = e.wenn(C.flag("kvirasim_intro_seen", False))
    st >> w
    t1 = e.text("K1", bild=("DIALOG.NVF", 2), titel="K0")
    w.true >> t1
    # Zwischensequenzen (CutscenePlayer): Elsurion nach K2, der Alatzer
    # zwischen K6 und K7; Musik 39 (ELSURION)
    szene = e._neu("media", kind="cutscene", file="kvirasim_elsurion", index=0)
    alatzer = e._neu("media", kind="cutscene", file="kvirasim_alatzer", index=0)
    # `kvirasim_elsurion_quest_state` teilt sich den Merker mit Vindaria in Lowangen (LW16): Das Setzen hier öffnet ihr später die Tür, ohne
    # dass die Gruppe Gavron befragt hat (Original-Fehler, Schalter A35 `vindaria_after_intro`; in Kvirasim liest
    # den Merker niemand)
    vindaria = e.wenn(C.regel("vindaria_after_intro"))
    weiter = e.setze("kvirasim_intro_topics_3")
    vindaria.true >> e.setze("kvirasim_elsurion_quest_state") >> weiter
    vindaria.false >> weiter
    merker = [e.setze(f) for f in ("kvirasim_intro_flag_2", "kvirasim_intro_topics_1", "kvirasim_intro_flag_1", "kvirasim_intro_topics_2", "kvirasim_tavern_no_greeting_after_intro")]
    # Das Original setzt das Gebäude (0x83 „Liebliche Au“) vor K3, die Gruppe steht danach in der Taverne; hier
    # betritt sie sie am Ende, nachdem sie vor die Tür gesetzt ist (der Knoten wartet, bis sie wieder draußen ist)
    # Musik 39 (ELSURION) startet einmal vor der ersten Szene und läuft bis in die Taverne weiter
    e.kette(t1, e.text("K2", bild=("DIALOG.NVF", 2), titel="K0"), e.musik(0x27), szene,
            e.text("K3", bild=("DIALOG.NVF", 2), titel="K0"),
            # Forum D-07 (Nutzerentscheidung 12.12.2026, fest): die Binge liegt im Finsterkamm, nicht „allzuweit im Süden“
            e.text(eigen=ELSURION_FINSTERKAMM, bild=("DIALOG.NVF", 2), titel="K0"),
            e.text("K6", bild=("DIALOG.NVF", 3)), alatzer, e.text("K7", bild=("DIALOG.NVF", 3), titel="K5"),
            e.tagebuch("K4"), e.tagebuch(eigen=ELSURION_FINSTERKAMM_TAGEBUCH), e.tagebuch("K8"), e.setze("kvirasim_intro_seen"), vindaria)
    e.kette(weiter, *merker,
            e.wirkung("hunger", "=0"), e.wirkung("thirst", "=0"), e.engine("advance_clock_to", "20:00"),
            e.wirkung("hunger", "=0"), e.wirkung("thirst", "=0"), e.reise("KVIRASIM", 11, 9, blick=3),
            haus(e, KVIRASIM_SUBLOCS, 0x83))

    gebaeude(d, "K5", "Blick auf eine Gebäudefront (Objektcode 1)", [
        "(16,8): 0x81, 0, Tempel (TEMPLE 1), Peraine-Tempel", "(14,16): 0x82, 1, Herberge (INN 1), Einkehr",
        "(10,9): 0x83, 2, Taverne (TAVERN 1), Liebliche Au", "(16,9): 0x84, 3, Taverne (TAVERN 2), Peraines Tisch",
        "(20,11): 0x85, 4, Heiler (HEALER 1), Daleone Morgentau", "(12,13): 0x86, 5, Laden Gemischtwaren (SHOP 1), Jadwina Grünsten",
        "(5,13): 0x87, 6, Laden Kräuter (SHOP 2), Ancoron", "(16,17): 0x89, 8, Wegweiser",
        "SUBLOCS 7 (Typ 11, Markt 1) hat kein Gebäudefeld. Der erste Zweig ist im Original unerreichbar."])
    tipp_haeuser(d, "K6", "KVIRASIM", [(0, (15, 14)), (1, (9, 10)), (2, (6, 3)), (3, (5, 5)), (4, (19, 5)), (5, (10, 4)), (6, (18, 13)), (7, (4, 5))])
    return d



# ====================================================================== Gashok
ZAUBER_G1 = [{"classes": [c]} for c in (7, 12, 10, 11, 9, 8)]


# A97 (Z-05): Geister rufen in Gashok
G2_WISPERN = ("Als der Wind die Asche aufwirbelt, meint Ihr ein Wispern zu hören, leise und klagend, als riefen viele Stimmen "
              "zugleich nach etwas, das sie nie bekamen. Wer hier verbrannt wurde, hat kein Grab gefunden – und keine Ruhe.")
G2_FRAGE = "Die Asche liegt still, doch das Wispern bleibt. Wollt Ihr"
G2_WEITER = "Ihr geht weiter. Das Wispern verliert sich im Lärm der Stadt."
G_GEIST_FORT = "Ein kalter Hauch streicht über die Dächer, doch die Toten von Gashok haben Euch gesagt, was sie zu sagen hatten."
G_GEIST_1 = ("Fahle Gestalten erheben sich aus dem Nichts: Männer und Frauen, die Kleider versengt, die Gesichter rußgeschwärzt. "
             "Sie sprechen nicht, doch ihr Wispern füllt die Luft: Brand … Unschuld … Verrat.")
G_GEIST_HAUS = ("Wie auf ein Zeichen heben die Geister die Arme und zeigen alle in dieselbe Richtung: auf das Haus direkt am "
                "Markt, neben dem Praiostempel – das Haus des Deregorn von Donnerbach. Dann verblassen sie, einer nach dem "
                "anderen. (Jeder Held erhält 20 AP.)")
G_GEIST_HAUS_TAGEBUCH = ("In Gashok erschienen uns die Geister der Verbrannten. Sie zeigten auf das Haus des Deregorn von Donnerbach "
                         "am Markt, neben dem Praiostempel. Er muss es sein, der die Bannstrahler zu den Morden angestiftet hat.")
G_GEIST_RUHE = ("Die Geister wenden sich dem Haus am Markt neben dem Praiostempel zu, in dem Deregorn von Donnerbach wohnte. Dann "
                "senken sie die Köpfe, als nickten sie Euch zu. Der Mann, der sie in den Tod schickte, ist gerichtet – leise, "
                "fast erleichtert, verwehen sie wie Asche im Wind. (Jeder Held erhält 20 AP.)")
G_GEIST_RUHE_TAGEBUCH = ("In Gashok erschienen uns die Geister der Verbrannten. Ihr Mörder Deregorn von Donnerbach ist tot – nun "
                         "haben sie ihre Ruhe gefunden.")


G1_GESPUERT = ("„Runter!“ {held} reißt die anderen mit sich zu Boden. Im selben Augenblick zischt ein Bolzen über Eure Köpfe hinweg "
               "und bohrt sich zitternd in einen Türbalken. Auf dem Dach gegenüber huscht ein Schatten davon, dann ist die Straße "
               "wieder still, als wäre nichts geschehen.")
LW22_KENNER = ("{held} weiß, was der jungen Göttin gefällt: Nicht auf die Münze kommt es an, sondern darauf, dass man dabei an etwas "
               "denkt, das gerade erst beginnt. Ihr schließt für einen Moment die Augen, und das Rauschen des Wassers unter der "
               "Brücke klingt plötzlich wie leises Lachen.")


def gashok():
    d = Datei("stadt_gashok", "static", kuerzel=ORTE, prefix="gashok", doku=DOKU + " §6")

    e = d.ereignis("G1", "Bolzen aus dem Hinterhalt", wo="erster Feldwechsel in Gashok (jeder Feldwechsel ruft es zuerst auf, es feuert nur einmal)",
                   notiz="Opfer: erster verfügbarer Held der Klasse Hexe, sonst Waldelf, Auelf, Firnelf, Magier, Druide; ohne Zauberkundige ein zufälliger lebender Held "
                         "(auch NPC). 15 LE fest, keine Probe, kein Rüstungsschutz. Toneffekt 0xab (Vermutung).")
    st = e.start()
    w = e.wenn(C.flag("gashok_bolt_received", False))
    st >> w
    ton = e.ton(0xAB)
    # A97 (T-43, Nutzerentscheidung 22.12.2026): Gefahrensinn +2 des Besten – der Bolzen verfehlt alle
    spuert = G.mehr_inhalt(e)
    w.true >> spuert
    spuert.false >> ton
    wach = e.held("best", nach=("skill", G.GEFAHRENSINN))
    ahnt = e.probe("skill", G.GEFAHRENSINN, mod=2, wer="ref", ref=wach)
    spuert.true >> wach >> ahnt
    ahnt.fail >> ton
    e.kette(ahnt.success, e.ton(0xAB), e.text(eigen=G1_GESPUERT.format(held=wach.held)), e.ap(10, ziel="ref", ref=wach),
            e.setze("gashok_bolt_received"))
    z = e.held("first", reihe=ZAUBER_G1, typen=[7, 12, 10, 11, 9, 8])
    ton >> z
    merk = e.setze("gashok_bolt_received")
    z >> e.text("G0", args=[z.held]) >> e.le(-15, ziel="ref", ref=z) >> merk
    r = e.held("random")
    z.none >> r
    r >> e.text("G0", args=[r.held]) >> e.le(-15, ziel="ref", ref=r) >> merk

    e = d.ereignis("G2", "Asche auf dem Marktplatz", wo="Feldwechsel auf (10,11) (14,11) (15,12) (15,14) (14,16) (11,16) (10,14) (12,13); einmalig",
                   notiz="Schaltet das Mitternachtsritual frei (G16, über das Mieten eines Zimmers). "
                         "A97 (Z-05): Danach ein Wispern über der Asche – wer Geister rufen kann, darf die Toten gleich ansprechen (G-Geist); "
                         "der Spruch wirkt aber auch später überall in Gashok.")
    st = e.start()
    w = e.wenn(C.flag("gashok_ashes_seen", False))
    st >> w
    asche = e.setze("gashok_ashes_seen")
    w.true >> e.text("G1") >> asche
    # A97 (Z-05, Nutzerentscheidung 15.12.2026): die Opfer der Bannstrahler sind rastlos
    mehr = G.mehr_inhalt(e, C.flag("gashok_ghosts_met", False))
    asche >> mehr
    wisper = e.text(eigen=G2_WISPERN)
    mehr.true >> wisper
    kann = e.wenn(G.zauber_kann(G.GEISTER_RUFEN))
    wisper >> kann
    frage = e.text(eigen=G2_FRAGE)
    m = e.mc("=die Toten mit Geister rufen ansprechen?", "=weitergehen?")
    kann.true >> frage >> m
    m.o2 >> e.text(eigen=G2_WEITER)
    m.o1 >> G.geist_rufen(e, frage, "G-Geist")

    e = d.ereignis("G-Geist", "Die Geister der Verbrannten", wo="Geister rufen irgendwo in Gashok (Zaubermenü, MagicDSA2) oder über der Asche (G2); einmalig",
                   notiz="Port, A97 modern (Z-05, Nutzerentscheidung 15.12.2026): Die Opfer der Bannstrahler zeigen auf das Haus des Deregorn "
                         "von Donnerbach (`gashok_deregorn_house_unlocked`, wie Valpors Hinweis), Tagebuch, jeder Held 20 AP. Ist Deregorn "
                         "schon tot (`gashok_deregorn_state` = 0xff), finden die Geister Ruhe – ebenfalls Tagebuch und 20 AP.")
    st = e.start()
    w = e.wenn(C.flag("gashok_ghosts_met", False))
    st >> w
    w.false >> e.text(eigen=G_GEIST_FORT)
    tot = e.wenn(C.zaehler("gashok_deregorn_state", "==", 0xFF))
    e.kette(w.true >> e.setze("gashok_ghosts_met"), e.text(eigen=G_GEIST_1), tot)
    e.kette(tot.true >> e.text(eigen=G_GEIST_RUHE), e.tagebuch(eigen=G_GEIST_RUHE_TAGEBUCH), e.ap(20))
    e.kette(tot.false >> e.text(eigen=G_GEIST_HAUS), e.setze("gashok_deregorn_house_unlocked"), e.tagebuch(eigen=G_GEIST_HAUS_TAGEBUCH), e.ap(20))

    e = d.ereignis("G3", "Nächtlicher Passant", wo="bei jedem Feldwechsel in der Nacht mit 30 % (W100 ≤ 30); einmalig; unabhängig von G1/G2/G4 im selben Schritt",
                   notiz="`gashok_passer_by_questioned` := 1 nur, wenn in der ersten Auswahl ② gewählt wurde (Gesprächsthemen, Wirkung offen).")
    st = e.start()
    bed = e.wenn(C.uhr("19:00", "07:00"), C.flag("game_artherion_met"), C.flag("gashok_night_passer_by_met", False))
    st >> bed
    z = e.zufall(30)
    bed.true >> z
    t = e.text("G23", "G24", bild=("HEADS.NVF", 194))
    m = e.mc("G25", "G26", "G27")
    z.b1 >> e.setze("gashok_night_passer_by_met") >> t >> m
    t28 = e.text("G28")
    m28 = e.mc("G29", "G30", "G31")
    m.o2 >> e.setze("gashok_passer_by_questioned") >> t28 >> m28
    t33 = e.text("G33")
    m33 = e.mc("G34", "G35", "G36")
    m28.o2 >> t33 >> m33
    m33.o1 >> e.text("G37")
    m33.o2 >> e.text("G38")
    m33.o3 >> e.text("G39")
    m28.o3 >> e.text("G32")

    gebaeude(d, "G6", "Blick auf eine Gebäudefront (Objektcode 1)", [
        "(8,13): 0x81, 9, Tempel (TEMPLE 2), Praios-Tempel", "(6,2): 0x82, 10, Tempel (TEMPLE 3), Boron-Tempel",
        "(13,20): 0x83, 11, Tempel (TEMPLE 4), Phex-Tempel", "(14,10): 0x84, 12, Herberge (INN 2), Dach und Fach",
        "(16,14): 0x85, 13, Herberge (INN 3), Alle Wege", "(10,17): 0x86, 14, Taverne (TAVERN 3), Svellt-Taler",
        "(11,24): 0x87, 15, Taverne (TAVERN 4), Tag und Nacht", "(15,4): 0x88, 16, Taverne (TAVERN 5), Zweite Heimat",
        "(4,23): 0x89, 17, Schmiede (SMITH 1), Rowena Pauspiarken", "(16,13): 0x8a, 18, Heiler (HEALER 2), Ernbrecht Tralloper",
        "(9,8): 0x8b, 19, Laden Gemischtwaren (SHOP 3), Raul Zumendick", "(5,6): 0x8c, 20, Laden Gemischtwaren (SHOP 4), Praiadne Oldenstein",
        "(18,29): 0x8d, 21, Laden Kräuter (SHOP 5), Ginya Ingborn", "(4,29): 0x90, 24, Sondergebäude 1, Mühlenruine → G9",
        "(8,15): 0x91, 25, Sondergebäude 2, Haus Deregorn → G10", "(15,26): 0x92, 26, Sondergebäude 3, Haus Valpor → G11",
        "(16,7): 0x93, 27, Sondergebäude 4, Haus Erholt → G12", "(13,1)/(9,30)/(18,18): 0x94–0x96, 28–30, Wegweiser 2–4",
        "Objektcode 100: (14,15) → 0x8e Kräuterfrau Gerlanje (G7); Marktstände (G8). SUBLOCS 23 (Typ 11, Markt 2) hat kein Gebäudefeld."])

    e = d.ereignis("G7", "Kräuterfrau Gerlanje", wo="Blick auf das Zelt auf (14,15) (Objektcode 100)",
                   notiz="Dieses Zelt steht fest in der Karte und wird nicht abgebaut. Ortscode 0x8e → SUBLOCS 22 = Laden SHOP 6 (Kräuter). "
                         "A97 (Z-02): Eine Hexe erkennt Gerlanje mit einem unwillkürlichen Hexenblick (1 AE) als Schwester; "
                         "danach führt der Laden Alraune, Thonnys- und Lotosblüte, das Anti-Krankheitselixier für 10 D und "
                         "alles andere 20 % billiger.")
    gerlanje(e)

    e = d.ereignis("G9", "Mühlenruine (Sondergebäude 1)", wo="Blick auf (4,29)",
                   notiz="Beliebig oft wiederholbar. Original-Fehler (hier nicht übernommen): G93 erscheint bei „Ergebnis ≠ 0“, also bei Erfolg und Misserfolg, nur nicht bei genau 0.")
    st = e.start()
    t = e.text("G82")
    m = e.mc("G83", "G84")
    st >> t >> m
    a = e.held("best", nach=("negative", "curiosity"))
    b = e.held("best", nach=("attribute", "cleverness"))
    p = e.probe("attribute", "cleverness", mod=2, wer="ref", ref=b)
    m.o1 >> a >> b >> p
    rest = e.stunden(3)
    rest >> e.setze("gashok_mill_ruin_searched")
    p.success >> e.text("G85", "G93", args=[a.held, b.held]) >> rest
    p.fail >> e.text("G85", args=[a.held]) >> rest

    deregorn(d)
    valpor(d)
    erholt(d)
    gerucht(d)

    e = d.ereignis("G16", "Mitternachtsritual der Bannstrahler", wo="Übernachten in „Dach und Fach“ (14,10) oder „Alle Wege“ (16,14) – beim Durchlaufen von Mitternacht",
                   notiz="Scharf geschaltet beim Zimmermieten in einer der beiden Herbergen, wenn `gashok_ashes_seen` ≠ 0 und `gashok_ritual_state` = 0 → `gashok_ritual_state` := 1 (Godot); der Tageswechsel setzt 1 wieder auf 0. "
                         "Ritual nur, wenn die Nachtruhe ab 8:00 beginnt (sonst verfällt es); kein Überfall (G17) in derselben Nacht. Held B = bester in Götter/Kulte (Eigenschaften + TaW).")
    st = e.start()
    w = e.wenn(C.zaehler("gashok_ritual_state", ">", 0), C.zaehler("gashok_deregorn_state", "!=", 0xFF))
    st >> w
    frueh = e.wenn(C.zaehler("rest_start_hour", ">=", 8))     # Merker setzt der Herbergsdienst beim Schlafen
    w.true >> e.zaehler("gashok_ritual_state", 0, op="set") >> frueh
    a = e.held("best", nach=("attribute", "intuition"))
    b = e.held("best", nach=("skill", 36))
    p = e.probe("skill", 36, mod=3, wer="ref", ref=b)
    e.kette(a, e.text("G2", args=[a.held, f"{{hero:{a.id}:er}}"]), b, p)
    frueh.true >> a
    schluss = e._neu("media", kind="animation", file="BSTR_NO.BOB", index=0)
    feuer = e.text("G5", bild=("BSTR_FIR.BOB", 2))
    e.kette(schluss, feuer, e.text("G87"), e.zaehler("game_sleep_quality_modifier", -2), e.zaehler("gashok_ritual_state", 0xFF, op="set"))
    # A97 (T-12, Nutzerentscheidung 18.12.2026): ein gewählter Held geht hinunter und redet den Bannstrahlern ins Gewissen –
    # Bekehren +7; gelungen brechen sie das Ritual ab (kein Feuer, ruhige Nacht, Orden erkannt, 15 AP), misslungen wie im
    # Original
    stoeren = G.mehr_inhalt(e)
    p.success >> e.text("G86", "G3", args=[b.held]) >> e.setze("gashok_ritual_inquisitors_recognized") >> stoeren
    p.fail >> e.text("G86", "G4") >> e.setze("gashok_ritual_inquisitors_not_recognized") >> stoeren
    stoeren.false >> schluss
    m_rit = e.mc("=hinuntergehen und ihnen ins Gewissen reden?", "=weiter vom Fenster aus zusehen?")
    stoeren.true >> e.text(eigen=RITUAL["frage"]) >> m_rit
    m_rit.o2 >> schluss
    wer_rit = e.held("choose")
    m_rit.o1 >> e.text(eigen=RITUAL["wer"]) >> wer_rit
    wer_rit.none >> schluss
    pr = e.probe("skill", G.BEKEHREN, mod=7, wer="ref", ref=wer_rit)
    e.kette(wer_rit, e.text(eigen=RITUAL["gang"].format(held=wer_rit.held)), e.text(eigen=RITUAL["rede"].format(held=wer_rit.held)), pr)
    e.kette(pr.success >> e.text(eigen=RITUAL["gelungen"].format(held=wer_rit.held)), e.tagebuch(eigen=RITUAL["tagebuch"]),
            e.setze("gashok_ritual_inquisitors_recognized"), e.setze("gashok_ritual_inquisitors_not_recognized", False),
            e.ap(15, ziel="ref", ref=wer_rit), e.zaehler("gashok_ritual_state", 0xFF, op="set"))
    pr.fail >> e.text(eigen=RITUAL["misslungen"].format(held=wer_rit.held)) >> schluss

    e = d.ereignis("G17", "Lynchmob in der Herberge", wo="Übernachten in „Dach und Fach“ oder „Alle Wege“ (je durchlaufener Mitternacht)",
                   notiz="Mit `game_arrested_by_patrol` ≠ 0 zwingt Godot die Gruppe beim Betreten der Herberge sofort zur Übernachtung. Zwischensequenz "
                         "(GASBACK.NVF mit GASHOK1.ACE … GASHOK10.ACE) mit Untertiteln SEQ20–SEQ29; SEQ29 nur mit Dokument. "
                         "A64 aus (G20.3, Forum C-15): ohne Dokument keine Hinrichtung – Prügel, alles Geld weg, Hausverbot in Gashoks "
                         "Herbergen und Läden (Merker GASHOK_HAUSVERBOT, BuildingScreen), bis die Gruppe das Dokument vorzeigt.")
    st = e.start()
    w = e.wenn(C.zaehler("game_murder_pursuit_days", "==", 1), C.flag("game_arrested_by_patrol"), oder=True)
    st >> w
    # Die Zwischensequenz (CutscenePlayer) zeigt die Untertitel SEQ20–SEQ29 selbst; ohne Dokument (`game_document_missing`) endet sie mit
    # SEQ27 und GASHOK9/10, mit Dokument mit SEQ28, GASHOK8 und SEQ29
    dok = e.wenn(C.item(297))
    # A97 (T-11, Nutzerentscheidung 15.12.2026): zu den Leuten sprechen – Bekehren +5 des Besten; gelungen zieht der Mob ab,
    # die Verfolgung endet, 65 AP für den Redner (einmal); misslungen wie im Original
    mehr = G.mehr_inhalt(e)
    w.true >> mehr
    mehr.false >> dok
    t_mob = e.text(eigen=MOB["frage"])
    m_mob = e.mc("=zu den Leuten sprechen?", "=abwarten?")
    # A97 (CL-2, Nutzerentscheidung 22.12.2026): Der Wirt hat gewarnt – Claudibus versiegelt die Zimmertür (7 AE, 20 AP). Der
    # Mob kommt dann durch das Fenster, alles Weitere wie sonst. Mit Deregorns Dokument in der Tasche fragt das Spiel nicht
    warnung = e.wenn(C.item(297, vorhanden=False), G.zauber_kann(G.CLAUDIBUS, G.CLAUDIBUS_AE))
    mehr.true >> warnung
    warnung.false >> t_mob >> m_mob
    t_wirt = e.text(eigen=ZIMMERTUER["warnung"])
    m_wirt = e.mc("=die Tür mit Claudibus versiegeln?", "=Euch schlafen legen?")
    warnung.true >> t_wirt >> m_wirt
    m_wirt.o2 >> t_mob
    c_ein, ck, c_gut, c_schlecht = G.zauber_ausgang(e, G.CLAUDIBUS, G.CLAUDIBUS_AE, t_wirt)
    m_wirt.o1 >> c_ein
    c_schlecht >> e.text(eigen=ZIMMERTUER["misslungen"].format(held="{hero:%s}" % ck.id)) >> t_mob
    c_ap, c_aus = G.einmal_ap(e, "gashok_inn_door_sealed_ap", 20, ref=ck)
    e.kette(c_gut >> e.text(eigen=ZIMMERTUER["gelungen"].format(held="{hero:%s}" % ck.id)), e.zaehler("tmp_door_sealed", 1, op="set"), c_ap)
    c_aus >> t_mob
    versiegelt = e.wenn(C.zaehler("tmp_door_sealed", "==", 1))
    versiegelt.true >> e.text(eigen=ZIMMERTUER["fenster"]) >> dok
    versiegelt.false >> dok
    m_mob.o2 >> versiegelt
    pb = e.probe("skill", G.BEKEHREN, mod=5)
    m_mob.o1 >> pb
    ap_ein, ap_aus = G.einmal_ap(e, "gashok_lynch_mob_calmed_ap", 65, ref=pb)
    rede = [e.text(eigen=t.format(held=pb.held)) for t in MOB["gelungen"]]
    e.kette(pb.success >> rede[0], *rede[1:], e.tagebuch(eigen=MOB["tagebuch"]),
            e.zaehler("game_murder_pursuit_days", 0, op="set"), e.setze("game_arrested_by_patrol", False),
            e.setze("game_patrol_defeated", False), ap_ein)
    pb.fail >> e.text(eigen=MOB["misslungen"].format(held=pb.held)) >> versiegelt
    # A64 (G20.3, Nutzerentscheidung 02.12.2026): modern Prügel, Geld weg und Hausverbot statt der Hinrichtung
    tod = e.wenn(C.regel("gashok_lynch_execution"))
    dok.false >> tod
    tod.true >> e._neu("media", kind="cutscene", file="gashok_lynch_mob", index=0) >> e.le(-50)         >> e.zaehler("game_party_check_requested", 1, op="set") >> e.ende(spielende=True)
    e.kette(tod.false >> e.text(eigen=LYNCH_PRUEGEL), e.le("-(1W3+2)"), e.geld("=0"), e.setze(GASHOK_HAUSVERBOT),
            e._neu("diary", text=LYNCH_TAGEBUCH), e.zaehler("game_murder_pursuit_days", 0, op="set"), e.setze("game_arrested_by_patrol", False), e.setze("game_patrol_defeated", False))
    gut = e._neu("media", kind="cutscene", file="gashok_lynch_mob", index=1)
    dok.true >> gut
    e.kette(gut, e.tagebuch("I75"), e.zaehler("game_murder_pursuit_days", 0, op="set"), e.setze("game_arrested_by_patrol", False), e.setze("game_patrol_defeated", False))

    tipp_haeuser(d, "G18", "GASHOK", [(8, (16, 3)), (9, (6, 7)), (10, (6, 17)), (11, (12, 25)), (12, (15, 8)), (13, (9, 3)), (14, (17, 24)), (15, (8, 24))])

    e = d.ereignis("G19", "Folgen außerhalb der Stadt (Verweis)", wo="Überlandreise",
                   notiz="`game_murder_pursuit_days` = 1 und weniger als 5 Begegnungen (`game_bailiff_patrol_count`): Patrouille der Büttel aus Gashok – umgesetzt in reise_abschnitte (G-Patrouille). "
                         "Artherions Hütte: reise_punkte P87.")
    e.start() >> e.notiz("Verweis: siehe reise_abschnitte.devt (G-Patrouille) und reise_punkte.devt (P87).")
    return d


# A97 (T-12): das Mitternachtsritual der Bannstrahler stören (G16); {held} = wer hinuntergeht
RITUAL = {
    "frage": "Wollt Ihr",
    "wer": "Wer von Euch soll hinuntergehen?",
    "gang": "{held} wirft sich den Umhang über, schleicht die knarrende Treppe hinab und tritt hinaus in die kalte Nachtluft. "
            "Auf dem Platz stehen die Gestalten im Kreis, weiße Roben mit goldenem Saum, und vor ihnen türmen sich Reisigbündel. "
            "Einer hält eine Fackel, ein anderer liest mit schneidender Stimme aus einem Buch. Als sie {held} bemerken, "
            "verstummen sie. Ihr Anführer, ein hagerer Mann mit der flammenden Sonne auf der Brust, hebt die Hand. „Geh zurück in "
            "dein Bett, Fremder. Dies ist eine Sache des Lichts.“",
    "rede": "„Eine Sache des Lichts?“, erwidert {held} ruhig. „Ihr schleicht um Mitternacht durch eine schlafende Stadt und "
            "zündet Feuer, damit sich die Leute fürchten. Praios’ Licht scheint am Tag, für alle sichtbar. Was Ihr tut, tut Ihr "
            "im Dunkeln – wie Diebe. Und wen wollt Ihr heute Nacht richten? Ohne Anklage, ohne Urteil, ohne einen Geweihten, der "
            "Recht spricht?“",
    "gelungen": "Ein Murmeln geht durch den Kreis. Ein junger Bannstrahler senkt die Fackel und sieht unsicher zu seinem "
                "Anführer. „Vielleicht ist das nicht der rechte Weg, Bruder“, murmelt er. Eine Frau nickt und tritt einen Schritt "
                "zurück. Der Anführer starrt {held} lange an, dann zischt er: „Wir sehen uns wieder.“ Er tritt die Fackel aus. "
                "Einer nach dem anderen verschwinden die weißen Roben in den Gassen, die Reisigbündel bleiben unberührt zurück. "
                "{held} kehrt ins Zimmer zurück, und der Rest der Nacht bleibt ruhig.",
    "misslungen": "„Hört ihr den Fremden?“, höhnt der Anführer. „So spricht, wer das Licht scheut.“ Zwei der Gestalten treten "
                  "mit erhobenen Knüppeln vor, und {held} zieht sich hastig ins Haus zurück. Vom Fenster aus seht Ihr, wie der Mann "
                  "die Fackel senkt.",
    "tagebuch": "In Gashok haben wir nachts Bannstrahler des Praios dabei gestört, auf dem Platz ein Feuer zu entzünden. Sie sind "
                "abgezogen – aber ihr Anführer will uns wiedersehen.",
}


# A97 (CL-2): die Zimmertür versiegeln
ZIMMERTUER = {
    "warnung": "Schon als Ihr das Zimmer genommen habt, wollte Euch der Wirt den Schlüssel nicht recht aushändigen. „Ich würde heute abschließen“, "
               "murmelte er und polierte dabei einen Krug, der längst sauber war. „Zweimal. Ich sage ja nichts. Ich sage nur: Meine Frau schläft "
               "heute bei ihrer Mutter.“\nNun steht Ihr vor der Tür Eures Zimmers. Das Schloss ist so alt, dass man es mit einem strengen Blick "
               "öffnen könnte. Wollt Ihr",
    "gelungen": "{held} legt die Hand auf das Holz. Es knackt, die Bretter rücken zusammen wie frierende Schafe, und wo eben noch ein Schlüsselloch war, "
                "ist jetzt Tür. Durch die kommt heute niemand. Sehr zufrieden legt Ihr Euch schlafen. Das Fenster steht offen, der frischen "
                "Luft wegen.",
    "misslungen": "{held} legt die Hand auf das Holz. Es knackt vielversprechend, dann fällt innen die Klinke ab. Ihr stellt einen Stuhl davor. Er hat "
                  "drei Beine.",
    "fenster": "Fäuste hämmern gegen die Tür, dann Knüppel, dann etwas Schweres, das vor Schmerz aufschreit. Die Tür bewegt sich nicht einen Fingerbreit. "
               "Draußen wird beraten. Es wird still, und Ihr nickt Euch schon zu, da schlägt unter dem Fenster eine Leiter an die Hauswand.\n„Die "
               "haben ja gar nicht zugemacht!“, ruft eine Stimme, ehrlich empört. Einer nach dem anderen klettern die Leute von Gashok ins Zimmer. "
               "Der Letzte schließt das Fenster hinter sich, weil es zieht.",
}


# A97 (T-11): den Lynchmob mit Worten aufhalten
MOB = {
    "frage": "Mitten in der Nacht schreckt Ihr hoch: Unten poltert es, Stiefel trampeln über die Dielen, und Fackelschein flackert "
             "durch die Ritzen der Tür. Auf der Treppe drängen sich Leute aus Gashok – Fischer, Gerber, Mägde, manche noch im "
             "Nachthemd, alle mit Knüppeln, Mistgabeln oder Fackeln in den Fäusten. „Da drin sind sie, die Mörder!“, kreischt eine "
             "Frau. „Holt sie raus!“ Wollt Ihr",
    # gelungen: drei Fenster nacheinander (Nutzerwunsch 18.12.2026: mehr Text)
    "gelungen": [
        "{held} reißt die Tür auf und tritt den Leuten mit erhobenen, leeren Händen entgegen. Für einen Herzschlag ist es "
        "still – mit so viel Kühnheit hat niemand gerechnet. „Bürger von Gashok!“, ruft {held} mit fester Stimme. „Ihr sucht "
        "einen Mörder. Das ist recht und billig, denn vergossenes Blut schreit nach Gerechtigkeit. Doch sagt mir: Wer von Euch "
        "hat gesehen, wie wir die Tat begingen? Wer von Euch kann vor Praios’ Antlitz schwören, dass wir es waren?“",
        "Ein Murmeln geht durch die Menge. Ein bulliger Gerber mit fleckiger Lederschürze schiebt sich nach vorn. „Alle sagen "
        "es!“, brüllt er. {held} hält seinem Blick stand. „Alle sagen es – und morgen sagen alle, dass Gashok Unschuldige "
        "erschlagen hat, während der wahre Mörder in seinem Bett lag und lachte. Wollt Ihr ihm diesen Gefallen tun? Wollt Ihr "
        "vor Boron treten, mit Blut an den Händen, von dem Ihr nicht wisst, ob es schuldiges ist? Die Zwölfe sehen alles – "
        "auch das, was Ihr in dieser Nacht tut.“",
        "Der Gerber öffnet den Mund und schließt ihn wieder. Weiter hinten lässt eine alte Frau ihre Mistgabel sinken und "
        "schlägt das Zeichen der Zwölfe. „Das ist wahr“, sagt jemand leise, „gesehen hat es keiner.“ Einer nach dem anderen "
        "senken die Leute ihre Knüppel, und die Fackeln wandern die Treppe hinab, bis zuletzt nur noch der Gerber dasteht. "
        "„Wir behalten Euch im Auge“, knurrt er – dann schlurft auch er murrend davon. Unten fällt die Tür ins Schloss, und es "
        "wird still in der Herberge.",
    ],
    "misslungen": "{held} tritt den Leuten entgegen und hebt beschwichtigend die Hände. „Bürger von Gashok, hört mich an! Wir "
                  "sind keine …“ Weiter kommt {held} nicht. Ein fauliger Kohlkopf fliegt knapp am Ohr vorbei, und das Gebrüll "
                  "der Menge verschluckt jedes weitere Wort. „Lügner!“ – „Mörderpack!“ – „Schlagt sie tot!“ Die Ersten drängen "
                  "schon durch die Tür.",
    "tagebuch": "In Gashok stand nachts ein Mob vor unserer Tür. Mit klugen Worten haben wir die Leute zur Vernunft gebracht – "
                "sie sind abgezogen, und niemand jagt uns mehr.",
}


# Port (A64, G20.3): Hausverbot in Gashoks Herbergen und Läden nach dem Lynchmob, bis das Dokument vorgezeigt wird
# (godot/locations/buildings/building_screen.gd, LYNCH_BAN)
GASHOK_HAUSVERBOT = "gashok_lynch_banned"
LYNCH_PRUEGEL = ("Mitten in der Nacht wird die Tür aufgerissen. Eine aufgebrachte Menge stürmt herein, zerrt Euch aus den Betten "
                 "und prügelt mit Knüppeln und Fäusten auf Euch ein. »Mörderpack!« Als die Leute endlich von Euch ablassen, nehmen "
                 "sie Euch jede Münze ab und werfen Euch auf die Straße. »Lasst Euch in keiner Herberge und keinem Laden dieser Stadt "
                 "mehr blicken – es sei denn, Ihr könnt Eure Unschuld beweisen!«")
LYNCH_TAGEBUCH = ("In Gashok hält man uns für Mörder. Man hat uns verprügelt und ausgeraubt; keine Herberge und kein Laden der "
                  "Stadt nimmt uns mehr auf, solange wir unsere Unschuld nicht beweisen können.")


def kampf_167(e, param=None):
    """Kampf 167 in den Gashoker Häusern: Ergebnis 2 (unterlegen) → `game_party_check_requested` := 1 (Zustandsprüfung, ggf. Spielende)."""
    k = e.kampf(167, param=param)
    k.lost >> e.zaehler("game_party_check_requested", 1, op="set")
    return k


def durchsuchen(e, mit_dokument):
    """G44 (Haus durchsuchen?) – Ja: G80 (Dokument) bzw. G45 (nichts), +5 Stunden."""
    t, m = e.janein("G44")
    if mit_dokument:
        m.o1 >> e.text("G80") >> e.stunden(5) >> e.setze("gashok_deregorn_document_taken") >> e.item(297)
    else:
        m.o1 >> e.text("G45") >> e.stunden(5)
    return t


# A97 (Z-14, Nutzerentscheidung 15.12.2026): die drei Verdächtigen in Gashok – Respondami „Habt Ihr die Bannstrahler zu den
# Morden angestiftet?“ (je Verdächtigem einmal, 20 AP nur beim ersten Mal), Sensibar mit Menschenkenntnis bzw. bei Deregorn
# mit einem Bluff (Lügen), 15 AP je Verdächtigem
VERDACHT_RESP = "gashok_suspect_respondami"
VERDACHT_RESP_AP = 20
VERDACHT_SENS_AP = 15
VERDACHT_FRAGE = "„Habt Ihr die Bannstrahler zu den Morden angestiftet?“"
DEREGORN_JA = ("Deregorn erbleicht. Seine Lippen zittern, als wollten sie etwas anderes sagen, doch heraus kommt nur: "
               "„… Ja.“ Im nächsten Augenblick hat er sich wieder gefasst und mustert Euch kalt.")
VALPOR_NEIN = "„Nein.“ Valpor blinzelt verwirrt. „Was fragt Ihr mich so etwas? Ich verkaufe Auskünfte, keine Morde.“"
ERHOLT_NEIN = "„Nein!“ Der kleine Mann ringt die Hände. „Bei allen Zwölfen, nein! Was wollt Ihr von mir?“"
DEREGORN_WARTET = "„Nun? Ich habe nicht den ganzen Abend Zeit.“"
VALPOR_WARTET = "„Sonst noch etwas?“"
ERHOLT_WARTET = "„Ist… ist noch etwas?“"
DEREGORN_GEFUEHL = "Ihr spürt kalte Verachtung, sonst nichts – er gibt nichts preis. Ihr müsst ihn aus der Reserve locken."
DEREGORN_DEUTUNG = ("{held} behauptet kühl, bei den Bannstrahlern habe man Briefe mit seinem Siegel gefunden. Für einen "
                    "Herzschlag lodert Angst in ihm auf, dann ist da wieder kalte Verachtung – und kein Funken Reue. Dieser "
                    "Mann weiß genau, wovon Ihr sprecht.")
VALPOR_GEFUEHL = "Ihr spürt Gier – er überlegt, was Ihr ihm wohl zahlen werdet."
VALPOR_DEUTUNG = ("{held} sieht ihm in die Augen und fragt nach den Morden. Die Gier bleibt, doch keine Spur von Schuld oder Angst "
                  "regt sich. Valpor ist ein Krämer, kein Mörder.")
ERHOLT_GEFUEHL = "Ihr spürt Verwirrung und Angst – nichts als Verwirrung und Angst."
ERHOLT_DEUTUNG = ("{held} spricht ihn beruhigend auf die Morde an. Die Angst wird nicht schuldiger, nur ratloser: Dieser Mann "
                  "fürchtet Euch, weil Ihr bewaffnet vor seiner Tür steht – nicht, weil er etwas zu verbergen hätte.")


def verdacht_respondami(e, zurueck, ziel, antwort):
    """Respondami an einem der Verdächtigen: einmal je Verdächtigem, 20 AP nur beim ersten Mal (VERDACHT_RESP)."""
    merker = f"gashok_{ziel.lower()}_respondami"
    ein, k, ok = G.zauber_versuch(e, G.RESPONDAMI, G.WAHRHEIT_AE, zurueck)
    held = "{hero:%s}" % k.id
    ap_ein, ap_aus = G.einmal_ap(e, VERDACHT_RESP, VERDACHT_RESP_AP, ref=k)
    e.kette(ok.true >> e.text(eigen=G.RESPONDAMI_WIRKT.format(held=held, ziel=ziel)),
            e.text(eigen=G.RESPONDAMI_FRAGE.format(frage=VERDACHT_FRAGE, antwort=antwort)), e.setze(merker), ap_ein)
    ap_aus >> zurueck
    fehl = e.wenn(C.engine("spell_failed", k.id))
    ok.false >> fehl
    fehl.true >> e.text(eigen=G.RESPONDAMI_WIDERSTEHT.format(held=held, ziel=ziel)) >> zurueck
    fehl.false >> zurueck
    return ein


def deregorn(d):
    e = d.ereignis("G10", "Haus Deregorn von Donnerbach (Sondergebäude 2)", wo="Blick auf (8,15)",
                   notiz="Gespräch an der Tür nur einmal, zwischen 18:00 und 22:00, solange `gashok_deregorn_state` = 0. Kampf 167 als einziger mit Kampfparameter 1; "
                         "Ergebnis 1 (Vermutung: Flucht) → `gashok_deregorn_state` := 0xfe (danach Variante b, erneuter Kampf möglich). Abbruch fragt erneut.")
    st = e.start()
    w = e.wenn(C.flag("gashok_deregorn_house_unlocked"))
    st >> w
    w.false >> e.text("G69")
    # Eindringen
    rein = e.wenn(C.zaehler("gashok_deregorn_state", "==", 0xFF))
    dok = e.wenn(C.flag("gashok_deregorn_document_taken", False))
    rein.true >> dok
    dok.true >> e.text("G80") >> e.stunden(5) >> e.setze("gashok_deregorn_document_taken") >> e.item(297)
    dok.false >> e.text("G92")
    k = kampf_167(e, param=1)
    rein.false >> k
    k.won >> e.zaehler("game_murder_pursuit_days", 3, op="set") >> e.zaehler("gashok_deregorn_state", 0xFF, op="set") >> durchsuchen(e, True)
    k.fled >> e.zaehler("gashok_deregorn_state", 0xFE, op="set")
    # a) Gespräch an der Tür
    tuer = e.wenn(C.uhr("18:00", "22:00"), C.zaehler("gashok_deregorn_state", "==", 0))
    w.true >> tuer
    t70 = e.text("G70", bild=("HEADS.NVF", 191))
    # A97 (Z-14): Respondami und Sensibar an der Tür; danach zurück zu den Antworten
    m70 = e.mc("G71", "G72", "G73", *G.wahrheit_optionen("gashok_deregorn_respondami", "gashok_deregorn_sensibar", ziel="Deregorn"))
    tuer.true >> e.zaehler("gashok_deregorn_state", 1, op="set") >> t70 >> m70
    wartet = e.text(eigen=DEREGORN_WARTET, bild=("HEADS.NVF", 191))
    wartet >> m70
    m70.o4 >> verdacht_respondami(e, wartet, "Deregorn", DEREGORN_JA)
    m70.o5 >> G.sensibar(e, wartet, "Deregorn", DEREGORN_GEFUEHL, DEREGORN_DEUTUNG, "gashok_deregorn_sensibar",
                         VERDACHT_SENS_AP, talent=G.LUEGEN)
    flieht, mf = e.janein("G79")
    mf.o1 >> rein
    m70.o1 >> flieht
    t74 = e.text("G74")
    m74 = e.mc("G75", "G76", "G77")
    m70.o2 >> t74 >> m74
    m74.o2 >> flieht
    m74.o3 >> flieht
    # b) niemand öffnet
    t78, m78 = e.janein("G78")
    tuer.false >> t78
    m78.o1 >> rein


def valpor(d):
    e = d.ereignis("G11", "Haus Valpor von Kuslik (Sondergebäude 3)", wo="Blick auf (15,26)",
                   notiz="`gashok_valpor_visits` wird im Gespräch GASINFO2 auf 1 gesetzt (G14); jeder Besuch zählt hoch – nach 4 Besuchen ohne Ergebnis öffnet niemand mehr. "
                         "Preis = `gashok_valpor_visits` × 200 − 200 Heller nach dem Hochzählen (2, 4, 6, 8 D); bezahlt wird min(Preis, Gruppengeld), G54 nennt den vollen Preis. "
                         "G62 ist im Original toter Text (Bedingung `gashok_valpor_visits` = 1 gilt nach dem Hochzählen nie, F31). Hier wie vermutlich gemeint: beim "
                         "ersten Besuch (Zähler nach dem Hochzählen 2) gibt Valpor den Hinweis umsonst (G62), ab dem zweiten kostet er (Nutzerentscheidung "
                         "21.11.2026). Abbruch fragt erneut. A63 aus (G20.3, Forum C-14): keine Besuchsgrenze – ab dem fünften Besuch "
                         "bleibt der Zähler bei 5 (Preis 6 D).")
    st = e.start()
    w = e.wenn(C.zaehler("gashok_valpor_visits", ">=", 1), C.zaehler("gashok_valpor_visits", "<=", 4))
    st >> w
    # A63 (G20.3, Nutzerentscheidung 02.12.2026): modern öffnet Valpor auch nach dem vierten Besuch, der Preis bleibt 6 D
    weiter = e.wenn(C.regel("valpor_four_visits", False), C.zaehler("gashok_valpor_visits", "==", 5))
    w.false >> weiter
    weiter.false >> e.text("G69")
    erst = e.wenn(C.zaehler("gashok_valpor_visits", "==", 2))
    w.true >> e.zaehler("gashok_valpor_visits", 1) >> e.bild("HEADS.NVF", 157) >> erst
    weiter.true >> e.bild("HEADS.NVF", 157) >> erst
    m = e.mc("G41", "G42", "G43", *G.wahrheit_optionen("gashok_valpor_respondami", "gashok_valpor_sensibar", ziel="Valpor"))
    erst.true >> e.text("G40") >> m
    erst.false >> e.text("G91") >> m
    # A97 (Z-14): Respondami und Sensibar an der Tür
    wartet = e.text(eigen=VALPOR_WARTET, bild=("HEADS.NVF", 157))
    wartet >> m
    m.o4 >> verdacht_respondami(e, wartet, "Valpor", VALPOR_NEIN)
    m.o5 >> G.sensibar(e, wartet, "Valpor", VALPOR_GEFUEHL, VALPOR_DEUTUNG, "gashok_valpor_sensibar", VERDACHT_SENS_AP)
    # Kampf
    k = kampf_167(e)
    m.o1 >> k
    k.won >> e.zaehler("gashok_valpor_visits", 0xFF, op="set") >> e.zaehler("game_murder_pursuit_days", 3, op="set") >> durchsuchen(e, False)
    k.fled >> e.zaehler("gashok_valpor_visits", 0xFF, op="set")
    # Gespräch
    # Erster Besuch (Zähler nach dem Hochzählen 2): Hinweis umsonst (G62); danach 2, 4, 6 D (G54)
    hinweis = e.setze("gashok_erholt_state")
    e.kette(hinweis, e.setze("gashok_deregorn_house_unlocked"), e.zaehler("gashok_valpor_visits", 0xFF, op="set"))
    zahlung = e.wenn(C.zaehler("gashok_valpor_visits", "==", 2))
    zahlung.true >> e.text("G62") >> hinweis
    bezahlt = e.text("G54", args=["{calc:gashok_valpor_visits*2-4}"])
    zahlung.false >> bezahlt
    e.kette(bezahlt, e.geld("-min(gashok_valpor_visits*200-400, money)"), hinweis)
    t46 = e.text("G46")
    m46 = e.mc("G47", "G48", "G49")
    m.o2 >> t46
    m.o3 >> t46
    t46 >> m46
    t50 = e.text("G50")
    m50 = e.mc("G51", "G52", "G53")
    m46.o1 >> t50 >> m50
    m50.o1 >> zahlung
    m50.o2 >> e.text("G55")
    m46.o2 >> e.text("G56")
    t57 = e.text("G57")
    m57 = e.mc("G58", "G59", "G60")
    m46.o3 >> t57 >> m57
    m57.o1 >> e.text("G61")
    m57.o3 >> zahlung


def erholt(d):
    e = d.ereignis("G12", "Haus Erholt von Tiefhusen (Sondergebäude 4)", wo="Blick auf (16,7)",
                   notiz="`gashok_erholt_state`: 1 = Hinweis von Valpor, 0xff = schon besucht, 0xfe = Erholt tot. Abbruch fragt erneut.")
    st = e.start()
    w = e.wenn(C.zaehler("gashok_erholt_state", "!=", 0))
    st >> w
    w.false >> e.text("G69")
    angriff = e.wenn(C.zaehler("gashok_erholt_state", "==", 0xFE))
    angriff.true >> e.text("G92")
    k = kampf_167(e)
    angriff.false >> k
    k.won >> e.zaehler("game_murder_pursuit_days", 3, op="set") >> e.zaehler("gashok_erholt_state", 0xFE, op="set") >> durchsuchen(e, False)
    erst = e.wenn(C.zaehler("gashok_erholt_state", "==", 1))
    w.true >> erst
    t63 = e.text("G63", bild=("HEADS.NVF", 190))
    m63 = e.mc("G64", "G65", "G66", *G.wahrheit_optionen("gashok_erholt_respondami", "gashok_erholt_sensibar", ziel="Erholt"))
    erst.true >> e.zaehler("gashok_erholt_state", 0xFF, op="set") >> t63 >> m63
    # A97 (Z-14): Respondami und Sensibar an der Tür
    wartet = e.text(eigen=ERHOLT_WARTET, bild=("HEADS.NVF", 190))
    wartet >> m63
    m63.o4 >> verdacht_respondami(e, wartet, "Erholt", ERHOLT_NEIN)
    m63.o5 >> G.sensibar(e, wartet, "Erholt", ERHOLT_GEFUEHL, ERHOLT_DEUTUNG, "gashok_erholt_sensibar", VERDACHT_SENS_AP)
    m63.o1 >> angriff
    t67 = e.text("G67")
    m63.o3 >> t67
    t67b = e.text("G67")
    t68, m68 = e.janein("G68")
    m63.o2 >> t67b >> t68
    m68.o1 >> angriff
    tot = e.wenn(C.zaehler("gashok_deregorn_state", "==", 0xFF))
    erst.false >> tot
    tot.true >> e.text("G94", bild=("HEADS.NVF", 190))
    t78, m78 = e.janein("G78")
    tot.false >> t78
    m78.o1 >> angriff


def gerucht(d):
    e = d.ereignis("G13", "Gerücht in der Taverne", wo="Rückruf 43 aus den Tavernengesprächen TAVGAS01–03 beim dritten Erreichen von Aktion 98 (0x62)",
                   notiz="Das Zählen (`gashok_tavern_rumour_count` über alle drei Gäste; vorher eine Ausweichantwort XD51–XD55 und Gesprächsende) steht im Gespräch "
                         "(gashok.dtlk, TAVGAS01–03); dieses Ereignis ist nur das Gerücht. Abbruch fragt erneut.")
    st = e.start()
    hinweis = e.wenn(C.flag("game_artherion_hint_2", False))
    hinweis.true >> e.setze("game_artherion_hint_2") >> e.setze("game_artherion_hint_3") >> e.setze("game_artherion_hint_1")
    t6 = e.text("G6")
    m6 = e.mc("G7", "G8", "G9")
    st >> e.zaehler("gashok_tavern_rumour_count", 0xFF, op="set") >> t6 >> m6
    m6.o1 >> e.text("G10")
    # Mühle (der Hinweis gilt ab hier)
    muehle = e.text("G16")
    m16 = e.mc("G17", "G18", "G19")
    muehle >> m16
    vor_muehle = e.wenn(C.flag("game_artherion_hint_2", False))
    vor_muehle.true >> e.setze("game_artherion_hint_2") >> e.setze("game_artherion_hint_3") >> e.setze("game_artherion_hint_1") >> muehle
    vor_muehle.false >> muehle
    m6.o2 >> vor_muehle
    t11 = e.text("G11")
    m11 = e.mc("G12", "G13", "G14")
    m6.o3 >> t11 >> m11
    m11.o2 >> vor_muehle
    m11.o3 >> e.text("G21") >> hinweis
    t22 = e.text("G22")
    t15 = e.text("G15")
    t20 = e.text("G81", "G20")
    m20 = e.mc("G89", "G90", "G19")
    m16.o1 >> t20 >> m20
    m20.o2 >> t15
    m20.o3 >> t22
    m16.o2 >> t15
    m16.o3 >> t22


# ====================================================================== Finsterkoppen
FK_BROGAR = ("Ihr berichtet dem Geweihten von Brogar, Sohn des Brodax. Lange schweigt der alte Zwerg, dann legt er die Hand "
             "auf den Amboss vor dem Altar. „Brogar … wir hielten ihn für verschollen, seit vielen Wintern. Dass die Orks ihm "
             "nicht einmal den Tod gönnten! Ihr habt ihn heimgeschickt zu Ingerimms Esse. Das wird der Herr des Feuers Euch "
             "nicht vergessen.“ Er stimmt einen tiefen, dröhnenden Gesang an, und die Glut im Becken lodert hell auf.")


def finsterkoppen():
    d = Datei("stadt_finsterkoppen", "static", kuerzel=ORTE, prefix="finster", doku=DOKU + " §7")

    # A97 (Z-05, Nutzerentscheidung 15.12.2026): die Nachricht von Brogar (BZ3-Geist)
    e = d.ereignis("FK-Brogar", "Nachricht für den Ingerimm-Tempel", wo="Betreten des Ingerimm-Tempels in der Halle (TempleService), einmalig",
                   notiz="Port, A97 modern (Z-05): Hat die Gruppe Brogars Seele erlöst (`blut3_dwarf_soul_released`), dankt der Geweihte: Ingerimm +50.")
    st = e.start()
    w = G.mehr_inhalt(e, C.flag("blut3_dwarf_soul_released"), C.flag("finster_brogar_news_told", False))
    st >> w
    e.kette(w.true >> e.setze("finster_brogar_news_told"), e.text(eigen=FK_BROGAR), e.gott(11, 50))

    e = d.ereignis("FK1", "Die Portalwachen (Eingang zur Halle)", wo="Außenort: Blick auf das Portal (20,11) (Objektcode 0x64, Modell B1PORTAL)",
                   notiz="Die Wachen prüfen die verfügbaren, nicht getarnten Helden in Gruppenreihenfolge; der erste Elf (10–12), die erste Hexe (7) oder der erste Druide (8) "
                         "beendet die Suche. Ohne verfügbaren Helden wird die Gruppe ohne Text eingelassen. FINSTER.LTX 12 wird nicht benutzt.")
    st = e.start()
    # getarnte Helden (Visibili, Harmlose Gestalt, Adler/Wolf) erkennen die Wachen nicht (G15.1)
    h = e.held("first", typen=[10, 11, 12, 7, 8], ohne_zustand="disguised")
    st >> h
    elf = e.wenn(C.wert("class", h, ">=", 10))
    t8 = e.text("FK8")
    h >> t8 >> elf
    abgewiesen = [e.text("FK9", args=[h.held])]
    elf.true >> abgewiesen[0]
    hexe = e.wenn(C.wert("class", h, "==", 7))
    elf.false >> hexe
    abgewiesen += [e.text("FK10", args=[h.held]), e.text("FK11", args=[h.held])]
    hexe.true >> abgewiesen[1]
    hexe.false >> abgewiesen[2]
    # A97 (Z-18): der Abgewiesene tarnt sich selbst (die Sprüche wirken nur auf den Zaubernden) – dann prüfen die Wachen
    # die Gruppe erneut; 40 AP für den Zaubernden (einmal)
    tarn_t = e.text(eigen=FK_TARNEN.format(held=h.held))
    tarn_m = e.mc(*[G.zauber_option(text.format(held=h.held), nr, ref=h) for nr, text in TARNUNG_OPTIONEN], "=Umkehren")
    tarn_w = e.wenn(*[C.engine("spell_known", nr, 1, h.id) for nr, _ in TARNUNG_OPTIONEN], oder=True)
    tarn = G.mehr_inhalt(e)
    for t in abgewiesen:
        t >> tarn
    tarn.true >> tarn_w
    tarn_w.true >> tarn_t >> tarn_m
    for i, (nr, _) in enumerate(TARNUNG_OPTIONEN):
        ein, k, ok = G.zauber_versuch(e, nr, 0, tarn_t, ref=h)
        tarn_m.port(f"o{i + 1}") >> ein
        ok.false >> tarn_t
        ap_ein, ap_aus = G.einmal_ap(e, "finster_portal_disguise_ap", TARNUNG_AP, ref=k)
        e.kette(ok.true >> e.text(eigen=FK_GETARNT.format(held=h.held)), ap_ein)
        ap_aus >> h
    rein = e.zaehler(IN_HALLE, 1, op="set")
    rein >> e.reise("FINSTER", 20, 12, blick=0)
    leer = e.wenn(C.helden("<=", 0))
    h.none >> leer
    leer.true >> rein
    leer.false >> e.text("FK8", "FK17") >> rein

    e = d.ereignis("FK2", "Der Zorn der Zwerge", wo="jeder Feldwechsel im Außenort und in der Halle",
                   notiz="Zähler `finster_wrath_counter` wird durch FK5 (Lüge) oder FK3 (bewaffneter Zwerg) auf 1 gesetzt und dann alle 5 Spielminuten um 1 erhöht (bis 10) – "
                         "nur, solange die Gruppe im Außenort ist (Godot). Merker `finster_wrath_warning_shown` = Warnung gezeigt. Wer nach der Warnung über den Wegweiser geht, entkommt.")
    st = e.start()
    tod = e.wenn(C.zaehler("finster_wrath_counter", ">", 4), C.flag("finster_wrath_warning_shown"))
    st >> tod
    original = G.sofort_tod(e)
    tod.true >> original
    original.true >> e.text("FK14") >> e.le(-20) >> e.zaehler("finster_wrath_counter", 0, op="set") >> e.setze("finster_wrath_warning_shown", False) >> e.ende(spielende=True)
    # A91 modern (Forum E-20): die Zwerge prügeln die Gruppe aus der Stadt, statt sie zu erschlagen
    e.kette(original.false >> e.text(eigen=FK2_VERTRIEBEN), e.le("-2W6", grenze=1), e.zaehler("finster_wrath_counter", 0, op="set"),
            e.setze("finster_wrath_warning_shown", False), e.zaehler(IN_HALLE, 0, op="set"), e.engine("leave_town"))
    warn = e.wenn(C.zaehler("finster_wrath_counter", ">", 2), C.flag("finster_wrath_warning_shown", False))
    tod.false >> warn
    gewarnt = e.setze("finster_wrath_warning_shown")
    deutlich = G.sofort_tod(e)
    warn.true >> e.text("FK13") >> deutlich
    deutlich.true >> gewarnt
    deutlich.false >> e.text(eigen=FK2_WARNUNG) >> gewarnt

    e = d.ereignis("FK2-Zeit", "Der Zorn der Zwerge wächst", wo="jeder Feldwechsel im Außenort (Felder vom Portal nach Norden erreichbar)",
                   notiz="Das Original zählt `finster_wrath_counter` alle 5 Spielminuten um 1 hoch (bis 10), solange die Gruppe im Außenort ist (Stadt 3). "
                         "Hier rechnet das Ereignis bei jedem Schritt im Außenort die verstrichenen 5-Minuten-Takte seit finster_wrath_since nach; "
                         "das Verlassen der Halle (FK5) setzt finster_wrath_since neu, so zählt die Zeit in der Halle nicht.")
    st = e.start()
    laeuft = e.wenn(C.zaehler("finster_wrath_counter", ">=", 1), C.zaehler("finster_wrath_counter", "<", 10))
    st >> laeuft
    takte = e.zaehler("tmp_ticks", f"(now_minutes - {ZORN_SEIT}) / 5", op="set")
    laeuft.true >> takte
    e.kette(takte, e.zaehler("finster_wrath_counter", "tmp_ticks", max=10), e.zaehler(ZORN_SEIT, "tmp_ticks * 5"))

    e = d.ereignis("FK3", "Zwergenhäuser", wo="Blick auf eine Hausfront (Objektcode 1) ohne eigenen Ortscode – im Außenort und in der Halle",
                   notiz="`finster_banned_dwarves_angry` = Hausverbot („Ingra zürnt“, gilt für jedes Gebäude außer dem Wegweiser). (x, y) = Gruppenposition: "
                         "Prüfungen (x + y) mod 4 = 0 und (x + y) & 8 = 0 als Zähler tmp_position_sum mit Formeln. "
                         "H63: Rast im Schuppen (Lager Modus 1, Schlafbonus +2 für jeden Helden). H68 ist im Original unerreichbar (`finster_house_in_wrath_branch` "
                         "nur mit Hausverbot gesetzt, das nie endet; F32); hier wie vermutlich gemeint: In der unterirdischen Halle (Merker "
                         "finster_in_hall, gesetzt von FK1, gelöscht von FK5/FK4) antwortet ein Zwerg mit H68 statt mit dem Angebot des Schuppens "
                         "(Nutzerentscheidung 21.11.2026; nur ein Text, kein Fortschritt hängt daran). FINSTER.LTX 2–7 sind ungenutzte Kopien.")
    st = e.start()
    verbot = e.wenn(C.flag("finster_banned_dwarves_angry"))
    st >> verbot
    # ohne Hausverbot
    t0, m0 = e.janein("FK0")
    verbot.false >> t0
    summe = e.zaehler("tmp_position_sum", "(party_x + party_y) % 4", op="set")
    m0.o1 >> summe
    da = e.wenn(C.zaehler("tmp_position_sum", "==", 0))
    summe >> da
    da.false >> e.text("FK1")
    wohn = e.wenn(C.flag("finster_house_in_wrath_branch", False))
    halle = e.wenn(C.zaehler(IN_HALLE, "==", 1))
    # A97 (SB-6, Nutzerentscheidung 18.12.2026): einmal verspottet ein Zwerg die Gruppe; der Held mit dem höchsten Jähzorn
    # legt Selbstbeherrschung +4 ab (gelungen 15 AP, misslungen nur ein Wortgefecht)
    spott = G.mehr_inhalt(e, C.flag("finster_dwarf_mockery_met", False))
    da.true >> e._neu("media", kind="animation", file="GETOFF_3.BOB", index=0) >> spott
    spott.false >> halle
    hz = e.held("best", nach=("negative", G.JAEHZORN))
    spott.true >> e.setze("finster_dwarf_mockery_met") >> hz
    hz.none >> halle
    sb = e.probe("skill", G.SELBSTBEHERRSCHUNG, mod=4, wer="ref", ref=hz)
    hz >> e.text(eigen=FK_SPOTT["auftakt"].format(held=hz.held)) >> sb
    e.kette(sb.success >> e.text(eigen=FK_SPOTT["ruhig"].format(held=hz.held, ihm=G._p(hz, "ihm"), er=G._p(hz, "er"))),
            e.ap(FK_SPOTT_AP, ziel="ref", ref=hz), halle)
    sb.fail >> e.text(eigen=FK_SPOTT["wuetend"].format(held=hz.held, er=G._p(hz, "er"))) >> halle
    halle.true >> e.text("H68")
    halle.false >> wohn
    t62, m62 = e.janein("H62")
    wohn.true >> t62
    bit = e.zaehler("tmp_position_sum", "(party_x + party_y) & 8", op="set")
    platz = e.wenn(C.zaehler("tmp_position_sum", "==", 0))
    bit >> platz
    m62.o1 >> bit
    platz.true >> e.text("H64")
    platz.false >> e.text("H63") >> e.zaehler("camp_sleep_bonus", 2, op="set") >> e.lager()
    m62.o2 >> e.text("H65")
    wohn.false >> e.text("H68") >> e.setze("finster_house_in_wrath_branch", False)
    # mit Hausverbot
    cd = e.wenn(C.engine("cd_version"))
    verbot.true >> e.minuten(3) >> cd
    cd.false >> e.text("FK1")
    zorn = e.zufall(70)
    cd.true >> e.setze("finster_house_in_wrath_branch") >> zorn
    zorn.b1 >> e.text("H66")
    beginn = e.wenn(C.zaehler("finster_wrath_counter", "==", 0))
    zorn.port("else") >> e._neu("media", kind="animation", file="FK_GETOF.BOB", index=0) >> e.text("H67") >> beginn
    beginn.true >> e.zaehler("finster_wrath_counter", 1, op="set") >> e.zaehler(ZORN_SEIT, "now_minutes", op="set")

    e = d.ereignis("FK4", "Wegweiser (Ortsausgang)", wo="Außenort: Feldwechsel auf oder Blick auf (30,12) (Modell TRAVEL)",
                   notiz="Ortscode 0x8a → Wegweiser (SUBLOCS 40), auch mit Hausverbot. Blickrichtung danach 1.")
    t, m = e.janein("GL448")
    e.start() >> e.zaehler(IN_HALLE, 0, op="set") >> t
    m.o1 >> e.engine("leave_town")

    e = d.ereignis("FK5", "Die Portalwachen (Ausgang)", wo="Halle: Blick auf das Portal (20,11) von innen (Objektcode 0x64)",
                   notiz="„Ja“ trotz Schlüssel ist eine Lüge: war `finster_wrath_counter` = 0, dann Hausverbot (`finster_banned_dwarves_angry`, dauerhaft) und `finster_wrath_counter` := 1 (FK2 läuft an, sobald die Gruppe draußen ist).")
    st = e.start()
    schl = e.wenn(C.item(195))
    st >> schl
    raus = e.zaehler(IN_HALLE, 0, op="set")
    raus >> e.reise("FINSTER", 20, 10, blick=2) >> e.zaehler(ZORN_SEIT, "now_minutes", op="set")      # die Zeit in der Halle zählt nicht (FK2-Zeit)
    schl.false >> raus
    t, m = e.janein("FK15")
    schl.true >> t
    m.o2 >> e.text("FK16")
    luege = e.wenn(C.zaehler("finster_wrath_counter", "==", 0))
    m.o1 >> luege
    luege.true >> e.setze("finster_banned_dwarves_angry") >> e.zaehler("finster_wrath_counter", 1, op="set") >> raus
    luege.false >> raus

    e = d.ereignis("FK6", "Die Treppe in die Binge", wo="Halle: Blick auf die Treppe (2,0) (Objektcode 0x65, Modell B1STAIR2)",
                   notiz="Der Schlüssel wird hier nicht geprüft.")
    t, m = e.janein("FK18")
    e.start() >> t
    binge = e.reise("BINGE2", 9, 1, blick=0)
    m.o1 >> binge
    e.kette(binge, e.tagebuch("GL386"), e.minuten(15))
    m.o2 >> e.reise("FINSTER", 2, 1, blick=0)

    e = d.ereignis("FK7", "Den Schlüssel zurückgeben", wo="Halle: Blick auf den Tempel (20,17) (Ortscode 0x81)",
                   notiz="Nur bei `finster_mine_key_state` = 3 und Schlüssel (Item 195); sonst wird der Tempel normal betreten (FK8). Abgabe beim ersten Träger, sonst vom Schlüsselbund (Item 325). "
                         "`finster_mine_key_state` bleibt 3. Der Tempel wird in diesem Fall nicht betreten.")
    st = e.start()
    w = e.wenn(C.zaehler("finster_mine_key_state", "==", 3), C.item(195))
    st >> w
    w.false >> haus(e, FINSTER_SUBLOCS, 0x81)
    t, m = e.janein("FK19")
    w.true >> t
    m.o1 >> e.text("FK20") >> e.item_weg(195, 1)
    m.o2 >> e.text("FK21")

    gebaeude(d, "Gebäude", "Blick auf eine Gebäudefront (Objektcode 1) – Außenort und Halle", [
        "(18,8): 0x82, 32, Taverne (TAVERN 6), Rote Erde (außen)", "(21,21): 0x83, 33, Taverne (TAVERN 7), Bei Schwarzbart (außen)",
        "(18,29): 0x87, 37, Schmiede (SMITH 4), Ogrim, Sohn des Olgosch (außen)", "(30,12): 0x8a, 40, Wegweiser → FK4",
        "(20,17): 0x81, 31, Tempel (TEMPLE 5), Ingerimm-Tempel (Halle) → FK7/FK8", "(5,6): 0x84, 34, Taverne (TAVERN 8), Hammer und Amboß (Halle)",
        "(10,28): 0x85, 35, Schmiede (SMITH 2), Xagula, Tochter der Xebrima (Halle)", "(14,9): 0x86, 36, Schmiede (SMITH 3), Arombolosch Eisenarm (Halle)",
        "(24,18): 0x88, 38, Heiler (HEALER 3), Thoram, Sohn der Cadrima (Halle)", "(6,23): 0x89, 39, Laden (SHOP 7), Gundgrima (Halle)",
        "Hausfronten ohne Ortscode: FK3 (statt W3). Mit Hausverbot (`finster_banned_dwarves_angry`) gilt FK3 für jedes Gebäude außer dem Wegweiser."])
    return d


# ====================================================================== Lowangen
def schauhaus_laerm(e, zuschlag):
    """Lärmprobe im Schauhaus: je verfügbarer Held Schleichen + Zuschlag. Original-Fehler (behoben, F24): dort
    zählt nur Ergebnis genau 0 (Lärm +1) und genau −1 (Lärm 99). Hier: jede misslungene Probe Lärm +1, ein Patzer (−99)
    Lärm 99. Für jeden Helden eine verdeckte Probe, ihr Ergebnis im Zähler tmp_noise_roll; Lärm in tmp_laerm. Liefert
    den Knoten „Für jeden Helden“ (weiter über .after)."""
    jeder = e.jeder()
    p = e.probe("skill", 13, mod=zuschlag, wer="ref", ref=jeder)
    jeder.each >> p
    wurf = e.zaehler("tmp_noise_roll", p.id, op="set")
    p.success >> wurf
    p.fail >> wurf
    patzer = e.wenn(C.zaehler("tmp_noise_roll", "<=", -99))
    wurf >> patzer
    patzer.true >> e.zaehler("tmp_laerm", 99, op="set")
    misslungen = e.wenn(C.zaehler("tmp_noise_roll", "<", 0))
    patzer.false >> misslungen
    misslungen.true >> e.zaehler("tmp_laerm", 1)
    return jeder


def lowangen_1(d):
    e = d.ereignis("LW1", "Ankunft: Antharon, Gavron und der Salamanderstein",
                   wo="Feldwechsel auf eines der Torfelder, solange `punkt_lowangen_arrival_scene_pending` ≠ 0: Modus 0 (6,5) (5,6) (5,5) (6,6) (7,6) (6,7) innen am Nordtor, (12,42) (11,42) (10,42) (9,42) "
                      "innen am Südtor; Modus 1 (28,4) (29,5) (30,4) vor der Ordensburg (Godot übergibt tmp_modus)",
                   notiz="`punkt_lowangen_arrival_scene_pending` setzt das Reiseereignis der Ankunft vor Lowangen oder die Ordensburg (LW7, Rückkehr durch den Tunnel mit Salamanderstein). "
                         "Modus 1 zeigt im Original NAKED-Text 37, den es nicht gibt (Bug, E4) – hier ein eigener Einleitungssatz (Nutzerentscheidung "
                         "21.11.2026). Bild A = HEADS.NVF 216 (Gavron), Bild B = CHEADS.NVF 129 (Antharon).")
    st = e.start()
    w = e.wenn(C.flag("punkt_lowangen_arrival_scene_pending"))
    st >> w
    m0 = e.wenn(C.zaehler("tmp_modus", "==", 0))
    w.true >> e.setze("punkt_lowangen_arrival_scene_pending", False) >> m0
    stein = e.wenn(C.item(279), C.flag("game_salamander_stone_lost", False))
    m0.true >> e.text("N5") >> stein
    m0.false >> e.text(eigen=TUNNEL_ANKUNFT) >> stein
    # a) Stein dabei
    a_ende = e.text("N11")
    weg279 = e.item_weg(279, "all")
    weg252 = e.item_weg(252, "all")
    e.kette(a_ende, e.setze("lowangen_stone_lost_to_gavron"), e.setze("lowangen_dragan_variants"), e.setze("game_salamander_stone_lost"), e.zaehler("game_days_since_stone_lost", 1, op="set"), weg279)
    weg279 >> weg252
    weg279.not_found >> weg252
    ant = e.wenn(C.npc("antharon"))
    stein.true >> ant
    fit = e.wenn(C.npc("antharon", zustand="available"))
    ant.true >> fit
    abschied = e.text("N6", "GL449", "N7", "N8", "GL423", "N9", bild=("CHEADS.NVF", 129))
    fit.true >> abschied >> e.text("N10", bild=("HEADS.NVF", 216)) >> e.npc("leave", "antharon") >> a_ende
    t13 = e.text("N13", "N14", bild=("HEADS.NVF", 216))
    m14 = e.mc("N16", "N17")
    t15 = e.text("N15")
    fit.false >> t13 >> m14
    m14.o1 >> t15
    m14.o2 >> t15
    e.kette(t15, e.npc("leave", "antharon"), e.zaehler("game_salamander_stone_lost", 0xFE, op="set"), e.zaehler("reise_antharon_met", 0xFF, op="set"), a_ende)
    # ohne Antharon nach `reise_antharon_met`
    frage_f = e.mc("N19", "N20", "N21")
    t22a, t22b, t22c = e.text("N23", "N22"), e.text("N24", "N22"), e.text("N25", "N22")
    frage_f.o1 >> t22a >> a_ende
    frage_f.o2 >> t22b >> a_ende
    frage_f.o3 >> t22c >> a_ende
    v0 = e.wenn(C.zaehler("reise_antharon_met", "==", 0))
    ant.false >> v0
    t30, m30 = e.janein("N13", "N30", bild=("HEADS.NVF", 216))
    v0.true >> t30
    m30.o1 >> e.text("N31") >> frage_f
    m30.o2 >> e.text("N32", "N33") >> a_ende
    v1 = e.wenn(C.zaehler("reise_antharon_met", "==", 1))
    v0.false >> v1
    v1.true >> e.text("N13", "N18", bild=("HEADS.NVF", 216)) >> frage_f
    vff = e.wenn(C.zaehler("reise_antharon_met", "==", 0xFF))
    v1.false >> vff
    vff.true >> e.text("N26", "N27", "N28", bild=("HEADS.NVF", 216)) >> a_ende
    zufall = e.held("random")
    vff.false >> zufall
    zufall >> e.text("N29", args=[zufall.held]) >> a_ende
    # b) kein Stein (oder schon bei Gavron): nur mit Antharon
    ant_b = e.wenn(C.npc("antharon"))
    stein.false >> ant_b
    fit_b = e.wenn(C.npc("antharon", zustand="available"))
    ant_b.true >> fit_b
    fit_b.true >> e.text("N6", "GL449", "N12", "GL423", "N9", bild=("CHEADS.NVF", 129)) >> e.npc("leave", "antharon") >> e.zaehler("reise_antharon_met", 0xFF, op="set")
    tb13 = e.text("N13", "N14", bild=("HEADS.NVF", 216))
    mb14 = e.mc("N16", "N17")
    tb15 = e.text("N15")
    fit_b.false >> tb13 >> mb14
    mb14.o1 >> tb15
    mb14.o2 >> tb15
    tb15 >> e.npc("leave", "antharon") >> e.zaehler("reise_antharon_met", 0xFE, op="set")

    e = d.ereignis("LW2", "Brunnen", wo="Blick auf das Brunnenobjekt (Objektcode 0x6f)",
                   notiz="Heileffekt nur bei `lowangen_well_healing_timer` = 0: +1 LE je lebendem Held und MU +1 für ¼ Stunde (1350 Ticks); danach `lowangen_well_healing_timer` := 129600 (24 Std. Sperre, Godot zählt herunter).")
    t, m = e.janein("TJ28")
    e.start() >> t
    heil = e.wenn(C.zaehler("lowangen_well_healing_timer", "==", 0))
    t29 = e.text("TJ29")
    m.o1 >> t29
    e.kette(t29, e.minuten(5), e.ton(0x5D), e.wirkung("thirst", "=0"), e.engine("refill_water"), heil)
    heil.true >> e.le("+1") >> e.wert_aendern("attribute", "courage", "+1", dauer=0.25) >> e.zaehler("lowangen_well_healing_timer", 129600, op="set")


def lowangen_2(d):
    e = d.ereignis("LW3", "14 Uhr: Bettlerbande will Proviant", wo="Uhrsignal `lowangen_signal_14` (um 14:00) beim nächsten Feldwechsel auf der Straße in Lowangen; verfällt um 8:00, wenn die Gruppe die Stadt verlassen hat",
                   notiz="N = Heldenzahl, P = Proviantpakete (Item 45) in den Rucksäcken: P ≥ 5N immer; P ≥ 4N 75 %; ≥ 3N 50 %; ≥ 2N 25 % (Original-Fehler, behoben F23: dort nur bei genau 4N, 3N, 2N) "
                         "– Zähler tmp_beggar_food und Bedingungen. Kommt LW3 nicht zustande, prüft Godot im selben Schritt LW4. "
                         "Kampf 157 oder Abgabe aller Proviantpakete regelt der Dialogbaum L_STREET.TLK Partner 0 (Dialog-Komponente).")
    st = e.start()
    anzahl = e.zaehler("lowangen_beggar_gang_size", "1W15+5", op="set")
    proviant = e.zaehler("tmp_beggar_food", "backpack_items(45)", op="set")
    st >> proviant
    reich = e.wenn(C.zaehler("tmp_beggar_food", ">=", "5*party_size"))
    proviant >> reich
    reich.true >> anzahl
    zuvor = reich.false
    for faktor, prozent in ((4, 75), (3, 50), (2, 25)):
        gleich = e.wenn(C.zaehler("tmp_beggar_food", ">=", f"{faktor}*party_size"))
        zuvor >> gleich
        z = e.zufall(prozent)
        gleich.true >> z
        z.b1 >> anzahl
        zuvor = gleich.false
    # für LW-Schritt: LW3 kam zustande (sonst prüft der Schritt LW4)
    anzahl >> e.zaehler("tmp_lw3_done", 1, op="set") >> e.dialog("L_STREET.TLK#0")

    e = d.ereignis("LW4", "14 Uhr: Patrouille kontrolliert Waffen", wo="wie LW3, wenn LW3 nicht ausgelöst wurde",
                   notiz="W = Waffen in den Rucksäcken: W ≥ 25 immer; sonst nacheinander W ≥ 20 → 75 %, ≥ 15 → 50 %, ≥ 10 → 25 % (effektiv 90,6 / 62,5 / 25 %) "
                         "– Zähler tmp_weapons und Bedingungen. Flucht, Waffenabnahme oder Kampf 158 regelt der Dialogbaum L_STREET.TLK Partner 1.")
    st = e.start()
    m1 = e.setze("lowangen_patrol_flag_1", False)
    waffen = e.zaehler("tmp_weapons", "backpack_weapons()", op="set")
    st >> waffen
    viele = e.wenn(C.zaehler("tmp_weapons", ">=", 25))
    # A97 (Z-18): Waffen getarnter Helden sieht die Patrouille nicht (40 AP für die Getarnten, einmal)
    versteckt = e.zaehler("tmp_hidden_weapons", "backpack_weapons()-visible_backpack_weapons()", op="set")
    mehr = G.mehr_inhalt(e)
    waffen >> mehr
    mehr.false >> viele
    mehr.true >> versteckt
    hat = e.wenn(C.zaehler("tmp_hidden_weapons", ">", 0))
    versteckt >> hat
    hat.false >> viele
    getarnt = e.jeder(mit_zustand="disguised")
    hat.true >> getarnt
    erstes = e.wenn(C.flag("lowangen_patrol_disguise_ap", False))
    getarnt.each >> e.text(eigen=LW4_GETARNT.format(held=getarnt.held)) >> erstes
    erstes.true >> e.ap(TARNUNG_AP, ziel="ref", ref=getarnt)
    e.kette(getarnt.after, e.setze("lowangen_patrol_disguise_ap"),
            e.zaehler("tmp_weapons", "visible_backpack_weapons()", op="set"), viele)
    # A97 (T-20, Nutzerentscheidung 18.12.2026): die Patrouille rechtzeitig sehen und sich in einem Torbogen verstecken
    kontrolle = patrouille_verstecken(e, m1)
    viele.true >> kontrolle
    zuvor = viele.false
    for grenze, prozent in ((20, 75), (15, 50), (10, 25)):
        genug = e.wenn(C.zaehler("tmp_weapons", ">=", grenze))
        zuvor >> genug
        z = e.zufall(prozent)
        genug.true >> z
        z.b1 >> kontrolle
        zuvor = z.port("else")
    e.kette(m1, e.setze("lowangen_patrol_flag_2", False), e.zaehler("lowangen_patrol_guard_count", "1W4+3", op="set"), e.dialog("L_STREET.TLK#1"))

    e = d.ereignis("LW-14Uhr", "Lowangen: das 14-Uhr-Signal", wo="täglich um 14:00 (Zeitauslöser), überall",
                   notiz="Setzt das Signal `lowangen_signal_14`; der nächste Feldwechsel auf der Straße Lowangens wertet es aus (LW-Schritt). Der 5-Minuten-Takt "
                         " löscht es, sobald die Gruppe nicht in Lowangen ist (LW-Signal).")
    st = e.start()
    st.d["clock"] = {"at": "14:00"}
    st >> e.setze("lowangen_signal_14")

    e = d.ereignis("LW-Signal", "Lowangen: das 14-Uhr-Signal verfällt", wo="Zeitgeber alle 5 Spielminuten")
    st = e.start()
    st.d["clock"] = {"every_minutes": 5}
    steht = e.wenn(C.flag("lowangen_signal_14"))
    st >> steht
    hier = e.wenn(C.welt("location", "LOWANGEN"))
    steht.true >> hier
    hier.false >> e.setze("lowangen_signal_14", False)

    e = d.ereignis("LW-Schritt", "Lowangen: Feldwechsel nach 14 Uhr", wo="jeder Feldwechsel in Lowangen (Straße)",
                   notiz="Steht das 14-Uhr-Signal: löschen, LW3 (Bettlerbande); kam die nicht zustande, LW4 (Patrouille).")
    st = e.start()
    signal = e.wenn(C.flag("lowangen_signal_14"))
    st >> signal
    lw3 = e.sprung("LW3", zurueck=True)
    ohne = e.wenn(C.zaehler("tmp_lw3_done", "==", 0))
    e.kette(signal.true >> e.setze("lowangen_signal_14", False), e.zaehler("tmp_lw3_done", 0, op="set"), lw3, ohne)
    ohne.true >> e.sprung("LW4", zurueck=True)

    e = d.ereignis("LW5", "Markthalle (Sondergebäude 5)", wo="Blick auf (12,13)",
                   notiz="Abgabe: bis zu 3 Proviantpakete; für jedes fehlende Paket 10 H (dreimal Item entfernen, sonst −10 H). Kampf 160 mit `game_next_fight_mode` := 2. Immer `lowangen_market_hall_visited` := 1.")
    st = e.start()
    erst = e.wenn(C.flag("lowangen_market_hall_visited", False))
    st >> erst
    zf = e.zufall(20)
    erst.false >> zf
    bettler = e.text("LW1")
    erst.true >> bettler
    zf.b1 >> bettler
    ruhig = e.text("LW12")
    zf.port("else") >> ruhig
    ruhig >> e.setze("lowangen_market_hall_visited")
    m = e.mc("LW2", "LW3")
    bettler >> m
    m.o1 >> e.setze("lowangen_market_hall_visited")
    t4 = e.text("LW4")
    m4 = e.mc("LW5", "LW6")
    m.o2 >> t4
    t4 >> m4
    kampf = e.text("LW10")
    k = e.kampf(160)
    m395 = e.zaehler("game_next_fight_mode", 2, op="set")
    e.kette(kampf, m395, k)
    k.won >> e.text("LW11") >> e.setze("lowangen_market_hall_visited")
    # bis zu 3 Proviantpakete; für jedes fehlende 10 H
    t7 = e.text("LW7")
    m7 = e.mc("LW8", "LW9")
    zuvor = m4.o1
    for _ in range(3):
        paket = e.item_weg(45, 1)
        zuvor >> paket
        geld = e.geld("-min(10, money)")
        paket.not_found >> geld
        weiter = e.notiz("nächstes Paket")
        paket >> weiter
        geld >> weiter
        zuvor = weiter
    zuvor >> t7
    t7 >> m7
    m7.o1 >> e.setze("lowangen_market_hall_visited")
    m7.o2 >> kampf
    m4.o2 >> kampf

    e = d.ereignis("LW6", "Magistrat (Sondergebäude 6)", wo="Blick auf (13,11) oder (13,12)",
                   notiz="Dialog LOW47CD.TLK (nur CD-Fassung; die Diskettenfassung ruft LOW47.TLK, 0 Byte – kein Gespräch). Danach Blickrichtung 3. "
                         "Waffen-/Nahrungsabgabe und Belohnungen regelt der Dialogbaum.")
    st = e.start()
    gelesen = e.wenn(C.flag("lowangen_magistrate_notices_read"))
    st >> gelesen
    gespraech = e.dialog("LOW47CD.TLK")
    gespraech >> e.blick("set", 3)
    gelesen.true >> gespraech
    t13 = e.text("LW13")
    m13 = e.mc("LW14", "LW15")
    gelesen.false >> t13
    t13 >> m13
    anschlaege = e.text("LW16", "LW17", "LW18", "LW19")
    m13.o1 >> anschlaege
    m20 = e.mc("LW21", "LW22")
    e.kette(anschlaege, e.setze("lowangen_magistrate_notices_read"), e.text("LW20"), m20)
    m20.o1 >> gespraech
    m20.o2 >> e.blick("set", 3)
    t24 = e.text("LW24", bild=("HEADS.NVF", 169), titel="LW23")
    m24 = e.mc("LW25")
    m13.o2 >> t24
    t24 >> m24
    m24.o1 >> e.text("LW26") >> e.blick("set", 3)

    e = d.ereignis("LW7", "Ordensburg der Grauen Stäbe (Sondergebäude 7)", wo="Blick auf (29,3)",
                   notiz="`lowangen_order_castle_quest_state`: 1 gesetzt von Jandora (LW17), 2 durch LOW48, 3 nach der Rückkehr; 4 wird nirgends gesetzt (Partner 5 unerreichbar). "
                         "Tunnel verlassen: Grafik FEATS64.NVF 39, Geräusch 0x69, `game_left_through_order_castle_tunnel` := 1. Rückkehr durch den Tunnel: Stadt 4, Feld (29,4), Blick Süd, "
                         "`lowangen_returned_through_tunnel` := 1; ab `lowangen_order_castle_quest_state` ≥ 3 steht die Gruppe gleich im Sondergebäude.")
    st = e.start()
    # Port (Forum Teil F): Durch den Tunnel geht es nicht, solange eine andere Gruppe den echten Salamanderstein in
    # Lowangen behält – sonst umginge die Gruppe die Schwarzmagier (P41/P100) und holte den Stein später ab
    tunnel = e.wenn(C.engine("item_with_other_group", 279))
    tunnel.true >> e.text(eigen=LW7_STEIN_ZURUECK)
    durch = e.text("LW86", "LW87", bild=("FEATS64.NVF", 39))
    tunnel.false >> durch
    e.kette(durch, e.ton(0x69), e.setze("game_left_through_order_castle_tunnel"), e.engine("leave_town_tunnel"))
    z0 = e.wenn(C.zaehler("lowangen_order_castle_quest_state", "==", 0))
    st >> z0
    d0 = e.dialog("LOW48.TLK#0")
    z1 = e.wenn(C.zaehler("lowangen_order_castle_quest_state", "==", 1))
    z0.false >> z1
    d1 = e.dialog("LOW48.TLK#1")
    z1.true >> d1
    # A97 (T-15, Nutzerentscheidung 18.12.2026): der Bote der Grauen Stäbe und die Poterne
    z0.true >> ordensbote(e, d0, d1)
    danach = e.wenn(C.zaehler("lowangen_order_castle_quest_state", "==", 2))
    d1 >> danach
    danach.true >> tunnel
    z2 = e.wenn(C.zaehler("lowangen_order_castle_quest_state", "==", 2))
    z1.false >> z2
    agdan = e.wenn(C.npc("agdan"))
    z2.true >> agdan
    agdan.false >> e.dialog("LOW48.TLK#2")
    lebt = e.wenn(C.npc("agdan", zustand="alive"))
    agdan.true >> lebt
    lebt.false >> e.zaehler("lowangen_returned_through_tunnel", 0, op="set") >> e.dialog("LOW48.TLK#3")
    lebt.true >> e.zaehler("lowangen_returned_through_tunnel", 0, op="set") >> e.dialog("LOW48.TLK#4")
    z3 = e.wenn(C.zaehler("lowangen_order_castle_quest_state", "==", 3))
    z2.false >> z3
    zurueck = e.wenn(C.flag("lowangen_returned_through_tunnel"))
    z3.true >> zurueck
    strasse = e.zaehler("lowangen_returned_through_tunnel", 0, op="set")
    # Port (Forum Teil F, Schmuggel): Wer durch den Geheimgang zurückkommt, dem nehmen die Grauen Stäbe Bonbons und
    # Lakritze ab – wie die Orks am Heerlager, die alles Nichtmagische nehmen; sonst kauft man sie billig in Gashok und
    # verkauft sie in der belagerten Stadt mit zwölffachem Gewinn
    suess = e.wenn(C.item(LAKRITZE), C.item(BONBONS), oder=True)
    zurueck.true >> suess
    abgabe = e.text(eigen=LW7_SUESSES)
    suess.true >> abgabe
    e.kette(abgabe, e.item_weg(LAKRITZE, "all"), e.item_weg(BONBONS, "all"), strasse)
    suess.false >> strasse
    stein = e.wenn(C.item(279), C.flag("game_salamander_stone_lost", False))
    # „Auf die Straße treten“ ist das allgemeine Verlassen eines Gebäudes; im Port steht die Gruppe nach dem Tunnel
    # schon auf (29,4) mit Blick nach Süden
    strasse >> stein
    stein.true >> e.setze("punkt_lowangen_arrival_scene_pending")
    zurueck.false >> tunnel
    z3.false >> e.dialog("LOW48.TLK#5")

    for nr, wo, tlk, blick in ((8, "(7,10)/(8,10) – Akademie der Verformungen", "LOW49.TLK", 2), (9, "(24,1)/(24,2) – Halle der Macht", "LOW50.TLK", 3),
                               (10, "(21,37) – Ingerimmschmiede", "LOW51.TLK", None)):
        e = d.ereignis(f"LW8-{nr}", f"Sondergebäude {nr}", wo=f"Blick auf {wo}",
                       notiz="Identifizieren (LOW49), Deringorn-Auskunft (LOW50, `lowangen_parcel_state` := 1) – siehe Dialogbäume.")
        gespraech = e.dialog(tlk)
        e.start() >> gespraech
        if blick is not None:
            gespraech >> e.blick("set", blick)

    schauhaus(d)

    e = d.ereignis("LW10", "Gardehaus an der Eydaler Brücke (Sondergebäude 12)", wo="Blick auf (13,28)",
                   notiz="W = Waffen (Rucksack 15–30), P = Proviantpakete aller Helden. Zuerst wird der Ärger-Zähler von Gespräch 0x47 (LOW53) zurückgesetzt. "
                         "W ≥ 10: Dialogbaum LOW53A (setzt `lowangen_guardhouse_follow_up`, wenn Waffen abgegeben werden); sonst bei P > 2 · Heldenzahl der Offizier (LW63), `lowangen_guardhouse_follow_up` := 1. "
                         "Bei `lowangen_guardhouse_follow_up` ≠ 0: `lowangen_guardhouse_follow_up` := 0, Thema Waffen (0x17) lernen, Gespräch 0x47 (LOW53), Zeit +30 Min., Thema Waffen vergessen. "
                         "Blickrichtung 3.")
    st = e.start()
    viele = e.wenn({"kind": "item", "query": {"op": "any", "terms": [{"type": "weapon", "where": "backpack", "count": 10}]}, "value": True})
    e.kette(st, e.setze("lowangen_guardhouse_follow_up", False), e.wirkung("dialog_anger", "=0", dialog=e.dialog_id("LOW53.TLK")), viele)
    nachher = e.wenn(C.flag("lowangen_guardhouse_follow_up"))
    viele.true >> e.dialog("LOW53A.TLK") >> nachher
    vorrat = e.wenn(C.item(45, anzahl="2*party_size+1"))
    viele.false >> vorrat
    gemeldet = e.setze("lowangen_guardhouse_follow_up")
    vorrat.true >> e.text("LW63", bild=("HEADS.NVF", 176), titel="LW62") >> gemeldet
    vorrat.false >> gemeldet
    gemeldet >> nachher
    blick = e.blick("set", 3)
    nachher.false >> blick
    e.kette(nachher.true >> e.setze("lowangen_guardhouse_follow_up", False), e.stichwort("weapons"), e.dialog("LOW53.TLK"), e.minuten(30), e.stichwort("weapons", False), blick)

    for eid, name, feld, merker, ziel, blick in (("LW11-N", "Nordtor", (6, 4), "lowangen_north_gate_state", (6, 5), 0),
                                                        ("LW11-S", "Südtor", (12, 43), "lowangen_south_gate_dialog_active", (12, 42), 2)):
        e = d.ereignis(eid, f"{name} (Sondergebäude {13 if name == 'Nordtor' else 14})", wo=f"Blick auf oder Betreten von {feld}",
                       notiz="Dialog LOW54.TLK (Torwache). Das Tor führt nicht aus der Stadt (Belagerung).")
        m = e.setze(merker)
        e.start() >> m
        e.kette(m, e.dialog("LOW54.TLK"), e.setze(merker, False), e.reise("LOWANGEN", ziel[0], ziel[1], blick=blick))

    e = d.ereignis("LW12", "Torhaus der Feste Lowangen (Sondergebäude 15)", wo="Blick auf oder Betreten von (4,6)")
    st = e.start()
    t = e.text("LW65")
    m = e.mc("LW66", "LW67")
    st >> t
    t >> m
    zurueck = e.reise("LOWANGEN", 5, 6, blick=3)
    k = e.kampf(154)
    m.o1 >> k
    k.won >> e.text("LW68", "LW69") >> kerker(e, 2)
    k.fled >> zurueck
    k.lost >> zurueck
    m.o2 >> zurueck


def schauhaus(d):
    e = d.ereignis("LW9", "Schauhaus der handwerklichen Künste (Sondergebäude 11)", wo="Blick auf (27,8)",
                   notiz="Einbruch nur mit Dragans Auftrag (`lowangen_brooch_state` > 0) und Brosche noch nicht geholt (`lowangen_brooch_taken_from_showhouse` = 0). Lärm (Zähler tmp_laerm) ≥ 5 → entdeckt. "
                         "Original-Fehler (behoben, F24): `lowangen_showhouse_aftermath` := 3 (voller Erfolg, LW83) auch bei Abbruch – hier endet ein Abbruch ohne Folgen. "
                         "Das Nachspiel (Patrouille/Umzingelt) läuft beim Verlassen "
                         "laufend: Ereignis LW9-Nachspiel.")
    st = e.start()
    auftrag = e.wenn(C.zaehler("lowangen_brooch_state", ">", 0), C.flag("lowangen_brooch_taken_from_showhouse", False))
    st >> auftrag
    auftrag.false >> e.text("LW27")
    t = e.text("LW27", "LW28")
    m = e.mc("LW29", "LW30")
    auftrag.true >> t
    t >> m
    erfolg = e.zaehler("lowangen_showhouse_aftermath", 3, op="set")
    erfolg >> e.tagebuch("LW83")
    abbruch = e.notiz("Abbruch: keine Folgen (Original: voller Erfolg, F24)")
    entdeckt = e.zaehler("lowangen_showhouse_aftermath", 2, op="set")
    entdeckt >> e.tagebuch("LW82")
    m.o2 >> abbruch
    tag = e.wenn(C.uhr("07:00", "19:00"))
    m.o1 >> tag
    tag.true >> e.zaehler("lowangen_showhouse_aftermath", 1, op="set") >> e.tagebuch("LW81")
    null = e.zaehler("tmp_laerm", 0, op="set")
    tag.false >> null
    h = e.held("first")
    p = e.probe("skill", 48, mod=10, wer="ref", ref=h)
    null >> h
    h >> p
    drin = e.text("LW33")
    m33 = e.mc("LW34", "LW35")
    drin >> m33
    p.success >> e.text("LW31", args=[h.held]) >> drin
    t32 = e.text("LW32", args=[h.held])
    m32 = e.mc("LW29", "LW30")
    p.fail >> t32
    t32 >> m32
    m32.o1 >> e.zaehler("tmp_laerm", 1) >> drin
    m32.o2 >> abbruch
    m33.o2 >> abbruch

    def laut(nach):
        """Ist der Lärm jetzt ≥ 5 → entdeckt, sonst weiter."""
        w = e.wenn(C.zaehler("tmp_laerm", ">=", 5))
        w.true >> entdeckt
        w.false >> nach
        return w

    t37 = e.text("LW37")
    m37 = e.mc("LW38", "LW39")
    t37 >> m37
    l1 = schauhaus_laerm(e, 0)
    m33.o1 >> l1
    w1 = e.wenn(C.zaehler("tmp_laerm", ">", 0))
    l1.after >> w1
    w1.true >> e.text("LW36") >> laut(t37)
    w1.false >> t37
    m37.o2 >> abbruch
    t41 = e.text("LW41")
    m41 = e.mc("LW42", "LW43")
    t41 >> m41
    l2 = schauhaus_laerm(e, 4)
    m37.o1 >> l2
    w2 = e.wenn(C.zaehler("tmp_laerm", ">", 0))
    l2.after >> w2
    w2.true >> e.text("LW40") >> laut(t41)
    w2.false >> t41
    m41.o2 >> abbruch
    t44 = e.text("LW44")
    m44 = e.mc("LW45", "LW46")
    m41.o1 >> t44
    t44 >> m44
    brosche = e.text("LW48")
    m44.o1 >> brosche
    e.kette(brosche, e.item(253), e.setze("lowangen_brooch_taken_from_showhouse"), laut(erfolg))
    m44.o2 >> e.text("LW47") >> e.zaehler("tmp_laerm", 5, op="set") >> entdeckt

    e = d.ereignis("LW9-Nachspiel", "Schauhaus: Nachspiel beim Verlassen", wo="laufend (jedes Bild), sobald `lowangen_showhouse_aftermath` ≠ 0",
                   notiz="Flucht vor der Garde: Engine-Funktion guard_escape(Modus); gefasst (Rückgabe 0) = Engine-Prüfung escape_caught. "
                         "Godot: Merkerauslöser auf `lowangen_showhouse_aftermath` ≠ 0, sobald die Gruppe draußen ist.")
    st = e.start()
    st.d["clock"] = {"flag": "lowangen_showhouse_aftermath", "op": "!=", "value": 0, "outside": True}
    n1 = e.wenn(C.zaehler("lowangen_showhouse_aftermath", "==", 1))
    st >> n1
    reset = e.zaehler("lowangen_showhouse_aftermath", 0, op="set")
    t49 = e.text("LW49")
    m49 = e.mc("LW50", "LW51", "LW52")
    n1.true >> t49
    t49 >> m49
    m49.o1 >> e.text("LW55") >> kerker(e, 3) >> reset
    f1 = flucht(e, 0)
    g1 = e.wenn(C.engine("escape_caught"))
    m49.o2 >> f1
    f1 >> g1
    g1.true >> kerker(e, 4) >> reset
    g1.false >> reset
    k1 = e.kampf(161)
    m49.o3 >> k1
    k1.won >> e.text("LW54") >> flucht(e, 3) >> reset
    f1b = flucht(e, 0)
    g1b = e.wenn(C.engine("escape_caught"))
    k1.fled >> e.text("LW53") >> f1b
    f1b >> g1b
    g1b.true >> kerker(e, 5) >> reset
    g1b.false >> reset
    n2 = e.wenn(C.zaehler("lowangen_showhouse_aftermath", "==", 2))
    n1.false >> n2
    t56 = e.text("LW56")
    m56 = e.mc("LW57", "LW58")
    n2.true >> t56
    t56 >> m56
    m56.o1 >> e.text("LW59") >> kerker(e, 5) >> reset
    k2 = e.kampf(162)
    m56.o2 >> k2
    k2.won >> e.text("LW61") >> flucht(e, 3) >> reset
    f2 = flucht(e, 0)
    g2 = e.wenn(C.engine("escape_caught"))
    k2.fled >> e.text("LW60") >> f2
    f2 >> g2
    g2.true >> kerker(e, 5) >> reset
    g2.false >> reset
    n3 = e.wenn(C.zaehler("lowangen_showhouse_aftermath", "==", 3))
    n2.false >> n3
    n3.true >> flucht(e, 3) >> reset


def lowangen_3(d):
    e = d.ereignis("LW13", "Markt- und Handelssekretariat (Sondergebäude 16)", wo="Blick auf (11,11)", notiz="Markt geschlossen (Belagerung).")
    e.start() >> e.text("LW64")

    e = d.ereignis("LW14", "Der Vinsalter (Sondergebäude 17)", wo="Blick auf (22,19)",
                   notiz="Übersetzung und Mitnahme als NPC 8 (Dragans Auftrag 1) regelt der Dialogbaum LOW58. `lowangen_vinsalter_answered_today` wird täglich von > 0 auf 0 zurückgesetzt.")
    st = e.start()
    w = e.wenn(C.zaehler("lowangen_vinsalter_answered_today", "!=", 0))
    st >> w
    w.true >> e.text("LW70")
    w.false >> e.dialog("LOW58.TLK")

    e = d.ereignis("LW15", "Ailian Siebenquell (Sondergebäude 18)", wo="Blick auf (25,11)",
                   notiz="`lowangen_ailian_state`: 1 = Ailian bekannt (Gesprächsthema 0x2e), 3 = Gavron-Verfolgung endete hier (LW24). Danach: Salamanderstein in der Gruppe → `game_days_since_stone_lost` := 0 "
                         "(Tageszähler gestoppt, LW24). Fall 5: `lowangen_ailian_known` := 0xff nach Ja und Nein. "
                         "F78 (G20.3): Das Original wertet den Kampf 164 nicht aus (Sieg ohne Beute, Zustand bleibt 5, der Einbruch "
                         "wiederholt sich); im Port führt der Sieg wie im Gespräch LOW59 Partner 2 Z4 zur Beute (`lowangen_ailian_state` := 0xff, "
                         "`lowangen_gavron_pursuit_stage` := 0xfc, SPOIL.DAT 0x37 mit dem Salamanderstein). A62 aus (Forum C-11): nach dem ersten Besuch "
                         "(`lowangen_ailian_state` = 2) bietet die Tür den Einbruch an wie Fall 5.")
    st = e.start()
    schluss = e.wenn(C.item(279))
    schluss.true >> e.zaehler("game_days_since_stone_lost", 0, op="set")
    niemand = e.text("LW70")
    niemand >> schluss
    z1 = e.wenn(C.zaehler("lowangen_ailian_state", "==", 1))
    st >> z1
    hinweis = e.wenn(C.zaehler("lowangen_ailian_known", "!=", 0))
    z1.true >> hinweis
    hinweis.false >> niemand
    g1 = e.dialog("LOW59.TLK#0")
    hinweis.true >> g1
    e.kette(g1, e.tagebuch("LW84"), e.zaehler("lowangen_ailian_state", 2, op="set"), schluss)
    z3 = e.wenn(C.zaehler("lowangen_ailian_state", "==", 3))
    z1.false >> z3
    g3 = e.dialog("LOW59.TLK#1")
    z3.true >> g3
    e.kette(g3, e.zaehler("lowangen_ailian_state", 4, op="set"), schluss)
    z4 = e.wenn(C.zaehler("lowangen_ailian_state", "==", 4))
    z3.false >> z4
    g4 = e.dialog("LOW59.TLK#2")
    z4.true >> g4
    e.kette(g4, e.zaehler("lowangen_ailian_state", 5, op="set"), schluss)
    z5 = e.wenn(C.zaehler("lowangen_ailian_state", "==", 5))
    z4.false >> z5
    t0, m0 = e.janein("LW0")
    z5.true >> t0
    m0.o2 >> e.zaehler("lowangen_ailian_known", 0xFF, op="set") >> schluss
    k = e.kampf(164)
    m0.o1 >> e.zaehler("lowangen_ailian_known", 0xFF, op="set") >> k
    # F78 (G20.3, Nutzerentscheidung 02.12.2026): der gewonnene Einbruch führt immer zur Beute mit dem Stein – das
    # Original ruft den Kampf auf, wertet ihn aber nicht aus (Fehler; das Gespräch LOW59 tut es)
    beute = e.spoil(0x37)
    e.kette(k.won >> e.zaehler("lowangen_ailian_state", 0xFF, op="set"), e.zaehler("lowangen_gavron_pursuit_stage", 0xFC, op="set"), beute)
    k.fled >> schluss
    zff = e.wenn(C.zaehler("lowangen_ailian_state", "==", 0xFF))
    z5.false >> zff
    zff.true >> beute
    # A62: nach dem ersten Besuch nur auf einen Hinweis (`lowangen_ailian_state` = 2) modern ebenfalls der Einbruch
    z2 = e.wenn(C.regel("ailian_single_visit", False), C.zaehler("lowangen_ailian_state", "==", 2))
    zff.false >> z2
    z2.true >> e.text("LW70") >> t0
    z2.false >> niemand
    beute >> e.zaehler("lowangen_gavron_pursuit_stage", 0xFC, op="set") >> schluss
    beute.empty >> schluss

    e = d.ereignis("LW16", "Vindaria Egelbronn (Sondergebäude 19)", wo="Blick auf (24,41)",
                   notiz="`kvirasim_elsurion_quest_state` teilt sich den Merker mit dem Elsurion-Merker aus K1 (dort := 1) und wird von der Gavron-Befragung (LW24) auf 1 gesetzt; "
                         "nach einem Abweisen (2) setzt der Tageswechsel 2 → 3 → 1. "
                         "A59 aus (G20.3, Forum C-08): wer den falschen Salamanderstein (252) aus der Beute nimmt, dem gelingt "
                         "vielleicht eine verdeckte Magiekunde-Probe des Besten (einmal) – dann wirkt der Stein „seltsam leblos“.")
    st = e.start()
    w = e.wenn(C.flag("lowangen_stone_lost_to_gavron"))
    st >> w
    w.false >> e.text("LW70")
    z1 = e.wenn(C.zaehler("kvirasim_elsurion_quest_state", "==", 1))
    w.true >> z1
    z1.true >> e.dialog("LOW60.TLK")
    zfe = e.wenn(C.zaehler("kvirasim_elsurion_quest_state", "==", 0xFE))
    z1.false >> zfe
    beute = e.spoil(1)
    zfe.true >> beute
    # A59 (G20.3, Nutzerentscheidung 02.12.2026): die Fälschung kann ein kundiger Held erkennen, ein Versuch
    pruefen = e.wenn(C.regel("fake_stone_undetectable", False), C.item(252), C.zaehler(STEIN_GEPRUEFT, "==", 0))
    beute >> pruefen
    probe = e.probe("skill", 39, mod=0, wer="best")
    e.kette(pruefen.true >> e.setze(STEIN_GEPRUEFT), probe)
    e.kette(probe.success >> e.text(eigen=STEIN_LEBLOS), e._neu("diary", text=STEIN_TAGEBUCH))
    zff = e.wenn(C.zaehler("kvirasim_elsurion_quest_state", "==", 0xFF))
    zfe.false >> zff
    zff.true >> e.spoil(0)
    zff.false >> e.text("LW70")

    e = d.ereignis("LW17", "Die schwarze Jandora (Sondergebäude 20)", wo="Blick auf (30,21)",
                   notiz="Geheimausgang gegen Bezahlung → `lowangen_order_castle_quest_state` := 1 (Ordensburg, LW7) – im Dialogbaum LOW61.")
    st = e.start()
    w = e.wenn(C.flag("lowangen_jandora_price_level", False))
    st >> w
    w.true >> e.dialog("LOW61.TLK#0")
    w.false >> e.dialog("LOW61.TLK#1")

    dragan(d)
    unterkuenfte(d)

    for nr, name, feld, sperre, bed, tlk in ((25, "Raisha Rotenegger", (21, 48), "lowangen_raisha_shop_locked", None, "LOW66.TLK"),
                                                    (26, "Falkert Duberwin", (17, 5), "lowangen_falkert_days", "lowangen_dragan_tip_falkert", "LOW67.TLK")):
        e = d.ereignis(f"LW20-{nr}", f"{name} (Sondergebäude {nr})", wo=f"Blick auf {feld}",
                       notiz="Danach der konfigurierte Laden: Zeit +30 Min.; gekauft → Sperre 3 Tage, sonst 1 Tag (um 8:00 täglich −1).")
        st = e.start()
        bedingungen = [C.zaehler(sperre, "==", 0)] + ([C.flag(bed)] if bed else [])
        w = e.wenn(*bedingungen)
        st >> w
        w.false >> e.text("LW70")
        g = e.dialog(tlk)
        w.true >> g
        # Das Gespräch richtet den Laden ein (Zähler lowangen_special_shop 1–3); Laden:
        # Zeit +30 Min., gekauft → Sperre 3 Tage, sonst 1 (das 8-Uhr-Signal LW-8Uhr zählt herunter)
        zuvor = g
        for laden in (SONDERLAEDEN if nr == 25 else SONDERLAEDEN[2:]):
            welcher = e.wenn(C.zaehler(SONDERLADEN, "==", laden["number"]))
            zuvor >> welcher
            k = e.laden_eigen(**laden)
            welcher.true >> k
            k.bought >> e.minuten(30) >> e.zaehler(sperre, 3, op="set")
            k >> e.minuten(30) >> e.zaehler(sperre, 1, op="set")
            zuvor = welcher.false

    e = d.ereignis("LW-8Uhr", "Lowangen: das 8-Uhr-Signal", wo="täglich um 8:00 (Zeitauslöser), überall",
                   notiz="Die Sperren der Sonderläden (`lowangen_raisha_shop_locked` Raisha, `lowangen_falkert_days` Falkert) zählen um 8 Uhr einen Tag herunter.")
    st = e.start()
    st.d["clock"] = {"at": "08:00"}
    e.kette(st, e.zaehler("lowangen_raisha_shop_locked", -1, min=0), e.zaehler("lowangen_falkert_days", -1, min=0))

    e = d.ereignis("LW21", "Meister Deringorn (Sondergebäude 27)", wo="Blick auf (12,1)",
                   notiz="Päckchen abgeben (`lowangen_parcel_state` := 2, Item 330 entfernt, ggf. 1–4 LE je Held) regelt der Dialogbaum LOW68.")
    st = e.start()
    w = e.wenn(C.zaehler("lowangen_parcel_state", "==", 1))
    st >> w
    w.false >> e.text("LW70")
    w.true >> e.dialog("LOW68.TLK") >> e.tagebuch("LW85")

    e = d.ereignis("LW22", "Opferschale an der Brücke (Sondergebäude 28)", wo="Betreten von (19,9) oder Blick auf (20,9)",
                   notiz="Original-Fehler (behoben, F21/F22): Die Bezahlung prüft das Geld nicht (hier höchstens so viel, wie da ist), und nur bei Hellern steigt "
                         "die Götterstimmung von Gott 8 (n · 10) – hier jede Münzart nach ihrem Wert in Hellern · 10, höchstens 990 (so viel wie 99 Heller). "
                         "Gott 8 in der Engine-Reihenfolge (Vermutung nach DSA1: Tsa).")
    st = e.start()
    t, m = e.janein("LW72")
    st >> t
    geizig = e.gott(8, -10)
    m.o2 >> geizig
    t73 = e.text("LW73")
    m73 = e.mc("LW74", "LW75", "LW76")
    m.o1 >> t73
    t73 >> m73
    for opt, faktor in ((m73.o1, 100), (m73.o2, 10), (m73.o3, 1)):
        z = e.zahl("tmp_opfer", "LW77", min=0, max=f"min(99, money/{faktor})")
        opt >> z
        z.cancelled >> geizig
        null = e.wenn(C.zaehler("tmp_opfer", "==", 0))
        z >> null
        null.true >> geizig
        zahl = e.geld(f"-tmp_opfer*{faktor}")
        null.false >> zahl
        # A97 (T-36, Nutzerentscheidung 22.12.2026): Götter/Kulte – die Spende zählt anderthalbfach
        gabe = e.gott(8, f"+min(990, tmp_opfer*{faktor}*10)")
        mehr = G.mehr_inhalt(e)
        kenner = e.held("best", nach=("skill", G.GOETTER))
        weiss = e.probe("skill", G.GOETTER, wer="ref", ref=kenner)
        zahl >> mehr
        mehr.false >> gabe
        mehr.true >> kenner >> weiss
        weiss.fail >> gabe
        weiss.success >> e.text(eigen=LW22_KENNER.format(held=kenner.held)) >> e.gott(8, f"+min(990, tmp_opfer*{faktor}*10)*3/2")

    e = d.ereignis("LW23", "Brückenzoll an der Eydaler Brücke", wo="Feldwechsel auf (12,29); die Felder (12,27), (12,28), (12,30), (12,31) merken sich ihre y-Koordinate in `lowangen_bridge_last_y`")
    st = e.start()
    t = e.text("LW111")
    # A97 (T-02): ein gewählter Held gibt sich als Bote des Magistrats aus – Lügen +2; gelungen: heute freier Weg (Zeitgeber
    # bis Mitternacht), 10 AP beim ersten Mal; misslungen: zwei Silberstücke oder umdrehen, heute kein zweiter Versuch
    frei = e.wenn(C.regel(G.MEHR_SCHALTER, False), C.zeitgeber(BRUECKE_FREI))
    st >> frei
    frei.true >> e.text(eigen=BRUECKE["wieder"])
    frei.false >> t
    m = e.mc("LW112", "LW113", ("=" + BRUECKE["antwort"], [C.regel(G.MEHR_SCHALTER, False), C.zeitgeber(BRUECKE_ERTAPPT, False)]),
             ("=den Wachhabenden mit Große Verwirrung grüßen?", [*G.zauber_option("", G.VERWIRRUNG)[1], C.zeitgeber(BRUECKE_ERTAPPT, False)]))
    t >> m
    zurueck = e.reise("LOWANGEN", 12, "lowangen_bridge_last_y")
    # A97 (GV-1, Nutzerentscheidung 22.12.2026): Große Verwirrung – freier Weg bis Mitternacht, ein Silberstück, beim ersten Mal
    # 10 AP, Phex +10; misslungen fünf Silberstücke Strafe oder umdrehen
    v_ein, vk, v_gut, v_schlecht = G.zauber_ausgang(e, G.VERWIRRUNG, G.VERWIRRUNG_AE, t)
    m.o4 >> v_ein
    v_ap, v_aus = G.einmal_ap(e, "lowangen_bridge_confused_ap", 10, ref=vk)
    e.kette(v_gut >> e.text(eigen=ZOELLNER["gelungen"].format(held="{hero:%s}" % vk.id)), e.geld("+10"), e.gott(9, 10),
            e.zeitgeber(BRUECKE_FREI, BIS_MITTERNACHT), v_ap)
    vm = e.mc("=umdrehen?", "=oder zahlen?")
    e.kette(v_schlecht >> e.text(eigen=ZOELLNER["misslungen"].format(held="{hero:%s}" % vk.id)), e.zeitgeber(BRUECKE_ERTAPPT, BIS_MITTERNACHT), vm)
    vm.o1 >> zurueck
    vg = e.wenn(C.geld(">=", 50))
    vm.o2 >> vg
    vg.false >> e.text("LW114") >> zurueck
    vg.true >> e.text(eigen=ZOELLNER["strafe"]) >> e.geld(-50)
    zurueck >> e.blick("turn", 2)
    m.o1 >> zurueck
    g = e.wenn(C.geld(">=", 10))
    m.o2 >> g
    g.false >> e.text("LW114") >> zurueck
    g.true >> e.text("LW115") >> e.geld(-10)
    wer = e.held("choose")
    m.o3 >> e.text(eigen=BRUECKE["wer"]) >> wer
    wer.none >> t
    p = e.probe("skill", G.LUEGEN, mod=2, wer="ref", ref=wer)
    wer >> p
    ap_ein, ap_aus = G.einmal_ap(e, "lowangen_bridge_lie_ap", 10, ref=wer)
    e.kette(p.success >> e.text(eigen=BRUECKE["gelungen"].format(held=wer.held)), e.zeitgeber(BRUECKE_FREI, BIS_MITTERNACHT), ap_ein)
    m2 = e.mc("=umdrehen?", "=oder zahlen?")
    e.kette(p.fail >> e.text(eigen=BRUECKE["misslungen"]), e.zeitgeber(BRUECKE_ERTAPPT, BIS_MITTERNACHT), m2)
    m2.o1 >> zurueck
    g2 = e.wenn(C.geld(">=", 20))
    m2.o2 >> g2
    g2.false >> e.text("LW114") >> zurueck
    g2.true >> e.text(eigen=BRUECKE["doppelt"]) >> e.geld(-20)
    # Die Felder vor und hinter dem Zoll merken sich ihre y-Koordinate: wer umdreht, kommt dorthin zurück
    e = d.ereignis("LW23-Brueckenfeld", "Eydaler Brücke: zuletzt betretenes Feld", wo="Feldwechsel auf (12,27), (12,28), (12,30), (12,31): `lowangen_bridge_last_y` := y des Feldes (Rückweg von LW23)")
    e.start() >> e.zaehler("lowangen_bridge_last_y", "party_y", op="set")

    spieldose(d)
    gavron(d)
    # herbergen(d): LW25 (Betten, Diebe) erledigt die Herbergsregel selbst (InnDSA2, G7.4) – entfällt seit 03.11.2026

    gebaeude(d, "LW28", "Blick auf eine Gebäudefront (Objektcode 1)", [
        "Ortscodes 0x81–0xc6 → SUBLOCS 42–111 (Basis 42); vollständige Liste: ORTE_UND_EREIGNISSE.md §8 „Gebäude“.",
        "Sondergebäude: Dragan (1,23) LW18, Torhaus (4,6) LW12, Nordtor (6,4)/Südtor (12,43) LW11, Akademie (7,10)/(8,10) LW8, Sekretariat (11,11) LW13, "
        "Deringorn (12,1) LW21, Markthalle (12,13) LW5, Unterkunft (12,23) LW19, Magistrat (13,11)/(13,12) LW6, Gardehaus (13,28) LW10, Falkert (17,5) LW20, "
        "Opferschale (20,9) LW22, Ingerimmschmiede (21,37) LW8, Brin (21,44) LW19, Raisha (21,48) LW20, Vinsalter (22,19) LW14, Zaskia (22,26) LW19, "
        "Halle der Macht (24,1)/(24,2) LW8, Vindaria (24,41) LW16, Ailian (25,11) LW15, Schauhaus (27,8) LW9, Ordensburg (29,3) LW7, Jandora (30,21) LW17.",
        "Wohnhäuser eigens festgelegt: (13,13) (13,14) (13,16)–(13,18) (21,39)–(21,43) (21,45)–(21,47). Lowangen hat keine Tipp-Häuser und keine Wegweiser "
        "(SUBLOCS 112–114 unerreichbar) – die Stadt wird nur über die Tore (LW11), den Tunnel (LW7) oder Jandoras Geheimgang (LW17) verlassen."])


# A97 (GV-1): der verwirrte Zöllner
ZOELLNER = {
    "gelungen": "„Guten Abend“, sagt {held}.\n„Guten Morgen“, sagt der Wachhabende und stutzt. Er sieht seinen Spieß an, dann die Brücke, dann den Fluss "
                "darunter, als hätte ihm den gerade jemand hingelegt. Schließlich hellt sich seine Miene auf. Er greift in die Zollkasse, drückt {held} "
                "ein Silberstück in die Hand und salutiert. „Euer Sold, Hauptmann. Ich wünsche eine gute Schicht.“ Bis Mitternacht wird er Euch für "
                "seine Ablösung halten. Danach bekommt die Ablösung ein Problem.",
    "misslungen": "„Guten Abend“, sagt {held}, vielleicht etwas zu bedeutungsvoll.\nDer Wachhabende kneift ein Auge zu. „War das gerade ein Zauber?“, fragt "
                  "er. „Mein Schwager zaubert. Da kribbelt es auch immer so.“ Er schlägt in einem Heft nach. „Zaubern auf der Brücke: fünf "
                  "Silberstücke. Zaubern unter der Brücke wäre umsonst.“ Wollt Ihr",
    "strafe": "Ihr zahlt fünf Silberstücke. Der Wachhabende stellt Euch eine Quittung aus und hat „Zauber“ mit h geschrieben.",
}


# A97 (T-02, Nutzerentscheidung 15.12.2026): Brückenzoll mit einer Lüge umgehen
BRUECKE_FREI = "lowangen_bridge_free_pass"
BRUECKE_ERTAPPT = "lowangen_bridge_lie_caught"
BIS_MITTERNACHT = "1440 - now_minutes % 1440"
BRUECKE = {
    "antwort": "„Wir stehen im Dienst des Magistrats.“",
    "wer": "Wer von Euch soll reden?",
    "gelungen": "{held} spricht mit gesenkter Stimme von dringenden Aufträgen des Magistrats, von Vorräten und "
                "Verteidigungsplänen. Der Wachhabende wird blass und nimmt Haltung an. „Verzeihung! Für heute habt Ihr freien "
                "Weg – hin und zurück.“",
    "misslungen": "„Im Dienst des Magistrats? Und ich bin der Markgraf!“ Der Wachhabende lacht laut. „Für Lügner kostet es "
                  "das Doppelte: zwei Silberstücke!“ Wollt Ihr",
    "doppelt": "Zähneknirschend zahlt Ihr zwei Silberstücke und dürft passieren.",
    "wieder": "Der Wachhabende erkennt Euch, nimmt Haltung an und winkt Euch durch.",
}


# Port (A56, G20.3): Dragan hat die Jandora-Auskunft schon umsonst gegeben
DRAGAN_JANDORA_FREI = "lowangen_dragan_jandora_free"


# Port (A59, G20.3): der falsche Salamanderstein (252) wurde schon einmal geprüft; Texte bei gelungener Probe
STEIN_GEPRUEFT = "lowangen_fake_stone_examined"
STEIN_LEBLOS = ("Als Ihr den Salamanderstein an Euch nehmt, stutzt Ihr: Er liegt kalt und schwer in der Hand. Von der Kraft, "
                "die einem Salamanderstein innewohnen soll, ist nichts zu spüren – er wirkt seltsam leblos.")
STEIN_TAGEBUCH = "Der Salamanderstein aus Vindarias Haus wirkt seltsam leblos. Ob er überhaupt echt ist?"


def dragan(d):
    e = d.ereignis("LW18", "Dragan (Sondergebäude 21)", wo="Blick auf (1,23)",
                   notiz="`lowangen_dragan_quests_done` = erledigte Aufträge; `lowangen_dragan_owes_information` = „Dragan schuldet eine Auskunft“. Auftrag angenommen, aber nicht erfüllt (`lowangen_dragan_quest_vinsalter_accepted` > 0 bei `lowangen_dragan_quests_done` = 0, "
                         "`lowangen_brooch_state` > 0 bei 1, `lowangen_dragan_quest_parcel_accepted` > 0 bei 2) → LW116. Sonst Gespräch 0x48 (LOW62, Rückruf 39), danach +30 Min. "
                         "A56 aus (G20.3, Forum C-04): nach dem ersten erledigten Auftrag nennt Dragan Jandora einmal von selbst "
                         "(LOW62 Text 7, `lowangen_dragan_tip_jandora` := 1, Tagebuch XD49), ohne die geschuldete Auskunft `lowangen_dragan_owes_information` zu verbrauchen.")
    st = e.start()
    gespraech = e.dialog("LOW62.TLK")
    gespraech >> e.minuten(30)
    # A56 (G20.3, Nutzerentscheidung 02.12.2026): die Jandora-Auskunft umsonst, einmal (eigener Merker DRAGAN_JANDORA_FREI)
    jandora = e.wenn(C.regel("dragan_jandora_costs_answer", False), C.zaehler("lowangen_dragan_quests_done", ">=", 1),
                     C.zaehler("lowangen_dragan_tip_jandora", "==", 0), C.zaehler(DRAGAN_JANDORA_FREI, "==", 0))
    auskunft = e._neu("text", text_ref=[{"file": "LOW62.TLK", "index": 7}])
    jandora.true >> auskunft
    e.kette(auskunft, e.zaehler("lowangen_dragan_tip_jandora", 1, op="set"), e.tagebuch("XD49"), e.setze(DRAGAN_JANDORA_FREI), gespraech)
    jandora.false >> gespraech
    offen = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 0), C.zaehler("lowangen_dragan_quest_vinsalter_accepted", ">", 0))
    offen1 = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 1), C.zaehler("lowangen_brooch_state", ">", 0))
    offen2 = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 2), C.zaehler("lowangen_dragan_quest_parcel_accepted", ">", 0))
    offen.true >> e.text("LW116")
    offen.false >> offen1
    offen1.true >> e.text("LW116")
    offen1.false >> offen2
    offen2.true >> e.text("LW116")
    offen2.false >> jandora
    z0 = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 0))
    st >> z0
    vins = e.wenn(C.npc("vinsalter"))
    z0.true >> vins
    vins.false >> offen
    fit = e.wenn(C.npc("vinsalter", zustand="available"))
    vins.true >> fit
    dragan_aerger = e.dialog_id("LOW62.TLK")
    abschluss0 = e.wirkung("dialog_anger", "=0", dialog=dragan_aerger)
    e.kette(abschluss0, e.npc("leave", "vinsalter"), e.zaehler("lowangen_dragan_quests_done", 1, op="set"), offen)
    fit.false >> e.text("LW88") >> abschluss0
    fit.true >> e.text("LW71") >> e.setze("lowangen_dragan_owes_information") >> abschluss0
    z1 = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 1))
    z0.false >> z1
    brosche = e.wenn(C.item(253))
    z1.true >> brosche
    brosche.false >> offen
    weg = e.item_weg(253, 1)
    brosche.true >> e.text("LW71") >> e.wirkung("dialog_anger", "=0", dialog=dragan_aerger) >> weg
    e.kette(weg, e.zaehler("lowangen_brooch_state", 0xFF, op="set"), e.zaehler("lowangen_dragan_quests_done", 2, op="set"), e.setze("lowangen_dragan_owes_information"), offen)
    z2 = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 2))
    z1.false >> z2
    paeckchen = e.wenn(C.zaehler("lowangen_parcel_state", "==", 2))
    z2.true >> paeckchen
    paeckchen.false >> offen
    t71 = e.text("LW71")
    paeckchen.true >> t71
    e.kette(t71, e.wirkung("dialog_anger", "=0", dialog=dragan_aerger), e.zaehler("lowangen_parcel_state", 0xFF, op="set"), e.zaehler("lowangen_dragan_quests_done", 3, op="set"), e.setze("lowangen_dragan_owes_information"), offen)
    # Der Ärger verfällt nur bei genau drei erledigten Aufträgen; nach der ersten Frage danach steht der Merker auf 4
    z3 = e.wenn(C.zaehler("lowangen_dragan_quests_done", "==", 3))
    z2.false >> z3
    z3.true >> e.wirkung("dialog_anger", "=0", dialog=dragan_aerger) >> offen
    z3.false >> offen


def unterkuenfte(d):
    for nr, feld, code in ((22, (21, 44), 0x3F), (23, (22, 26), 0x40), (24, (12, 23), 0x41)):
        e = d.ereignis(f"LW19-{nr}", f"Unterkunft über Dragan (Sondergebäude {nr})", wo=f"Blick auf {feld}",
                       notiz="`lowangen_booked_lodging` = gebuchte Unterkunft (0 keine, 0x3f bei 22, 0x40 bei 23, 0x41 bei 24). Tageswürfe: `lowangen_lodging_22_free_today` (60 % frei bei 22), `lowangen_lodging_24_free_today` (50 % bei 24). "
                             "Übernachtung bis 8 Uhr, Schlaf Qualität 0 (Knoten Rasten), eine Nacht je Buchung.")
        st = e.start()
        gebucht = e.wenn(C.zaehler("lowangen_booked_lodging", "==", code))
        st >> gebucht
        t78 = e.text("LW78")
        m78 = e.mc("LW79", "LW80")
        gebucht.true >> t78
        t78 >> m78
        m78.o1 >> e.minuten(G.BIS_ACHT_UHR) >> e.schlafen(0, 0) >> e.zaehler("lowangen_booked_lodging", 0, op="set")
        frei = e.wenn(C.zaehler("lowangen_booked_lodging", "==", 0))
        gebucht.false >> frei
        frei.false >> e.text("LW70")
        if nr == 22:
            platz = e.wenn(C.flag("lowangen_lodging_22_free_today"))
            frei.true >> platz
            danach = e.minuten(30)
            platz.false >> e.text("XD33") >> danach
            t29, m29 = e.janein("XD29")
            platz.true >> t29
            m29.o2 >> e.text("XD32") >> danach
            g = e.wenn(C.geld(">=", "50*party_size"))
            m29.o1 >> g
            g.false >> e.text("XD31", "XD32") >> danach
            g.true >> e.text("XD30") >> e.geld("-50*party_size") >> e.zaehler("lowangen_booked_lodging", code, op="set") >> danach
        elif nr == 23:
            tipp = e.wenn(C.flag("lowangen_zaskia_tip"))
            frei.true >> tipp
            tipp.true >> e.dialog("LOW64.TLK")
            tipp.false >> e.text("LW70")
        else:
            danach = e.minuten(30)
            t34 = e.text("XD34")
            m34 = e.mc("XD35", "XD36", "XD37")
            frei.true >> t34
            t34 >> m34
            m34.o1 >> e.text("XD38") >> danach
            m34.o2 >> e.text("XD38") >> danach
            platz = e.wenn(C.flag("lowangen_lodging_24_free_today"))
            m34.o3 >> platz
            platz.true >> e.text("XD40", "XD41") >> e.zaehler("lowangen_booked_lodging", code, op="set") >> danach
            platz.false >> e.text("XD39") >> danach


def gavron(d):
    e = d.ereignis("LW24-Taverne", "Gavron in der Taverne „Orkentod“", wo="Aufenthalt in der Taverne „Orkentod“ (Unterindex 14) ab 20:00",
                   notiz="Voraussetzungen: Tavernenbesuch nicht beendet, `game_salamander_stone_lost` = 1 (Stein bei Gavron), `lowangen_gavron_pursuit_stage` = 0, Uhr ≥ 20:00 (prüft Godot mit). "
                         "Reicht bei ① das Geld für die Zeche nicht: Prügel 2–4 LE je Held, Hausverbot, alles Geld weg, Gavron entkommt (Knoten; der Tavernendienst setzt das Hausverbot).")
    st = e.start()
    w = e.wenn(C.zaehler("game_salamander_stone_lost", "==", 1), C.zaehler("lowangen_gavron_pursuit_stage", "==", 0), C.uhr("20:00", "23:59"))
    st >> w
    t = e.text("TV144", bild=("HEADS.NVF", 216))
    m = e.mc("TV145", "TV146")
    w.true >> t
    t >> m
    m.o2 >> e.zaehler("lowangen_gavron_pursuit_stage", 0xFE, op="set")
    # Die Zeche liefert der Tavernendienst als Formelwert tavern_bill; er wertet tmp_tavern_paid/tmp_tavern_banned aus
    zeche = e.wenn(C.geld(">=", "tavern_bill"))
    m.o1 >> zeche
    e.kette(zeche.false >> e.text("TV147"), e.le("-(1W3+1)"), e.geld("=0"), e.zaehler("tmp_tavern_banned", 1, op="set"))
    e.kette(zeche.true >> e.geld("-tavern_bill"), e.zaehler("tmp_tavern_paid", 1, op="set"), e.zaehler("lowangen_gavron_pursuit_stage", 1, op="set"))

    e = d.ereignis("LW24-Verfolgung", "Gavrons Verfolgung durch Lowangen", wo="jedes Bild der Stadtansicht, solange 1 ≤ `lowangen_gavron_pursuit_stage` ≤ 0x7f – Stufe = `lowangen_gavron_pursuit_stage`",
                   notiz="Probe Stufe 2/3/4/6: letzter verfügbarer Held (ohne NPC) Gassenwissen +5; misslungen bei ≤ 2 Helden → verloren (`lowangen_gavron_pursuit_stage` := 0), sonst bleiben dieser Held "
                         "(und ein NPC) als eigene Gruppe zurück. Stufe 7: jeder verfügbare Held Schleichen +2; misslingen alle oder mehr als 2 → verloren. "
                         "Stufe 8: `lowangen_gavron_pursuit_stage` := 0xfc, `lowangen_ailian_state` := 3 (→ LW15). Godot: Merkerauslöser auf `lowangen_gavron_pursuit_stage` (jede neue Stufe), sobald die Gruppe "
                         "draußen ist.")
    st = e.start()
    st.d["clock"] = {"flag": "lowangen_gavron_pursuit_stage", "op": ">=", "value": 1, "outside": True}
    weg = e.text("LW93")
    weg >> e.zaehler("lowangen_gavron_pursuit_stage", 0, op="set")

    def stufe(n):
        return C.zaehler("lowangen_gavron_pursuit_stage", "==", n)

    def befragung():
        t92 = e.text("LW92", "LW96")
        m96 = e.mc("LW97", "LW98")
        t92 >> m96
        ende = e.zaehler("lowangen_gavron_pursuit_stage", 0xFF, op="set")
        for opt, code in ((m96.o1, "LW99"), (m96.o2, "LW107")):
            tt = e.text(code)
            mm = e.mc("LW100", "LW101")
            opt >> tt
            tt >> mm
            t102 = e.text("LW102", "LW103")
            m103 = e.mc("LW104", "LW101")
            mm.o1 >> t102
            e.kette(t102, e.setze("kvirasim_elsurion_quest_state"), m103)
            m103.o1 >> e.text("LW105", "LW106") >> ende
            m103.o2 >> ende
            mm.o2 >> ende
        return t92

    vorige = None
    for n, (x, y) in ((1, (8, 25)), (2, (11, 20)), (3, (8, 16)), (4, (12, 12)), (5, (13, 6)), (6, (17, 9)), (7, (23, 13)), (8, (26, 11))):
        w = e.wenn(stufe(n))
        if vorige is None:
            st >> w
        else:
            vorige.false >> w
        tp = e.reise("LOWANGEN", x, y)
        w.true >> tp
        weiter = e.zaehler("lowangen_gavron_pursuit_stage", n + 1, op="set") if n < 8 else None
        if n in (1, 5):
            t = e.text("LW89" if n == 1 else "LW94")
            m = e.mc("LW90", "LW91")
            tp >> t
            t >> m
            m.o1 >> befragung()
            m.o2 >> weiter
        elif n in (2, 3, 4, 6):
            h = e.held("last")
            p = e.probe("skill", 22, mod=5, wer="ref", ref=h)
            tp >> h
            h >> p
            p.success >> e.text("LW108") >> weiter
            wenige = e.wenn(C.helden("<=", 2))
            p.fail >> wenige
            wenige.true >> weg
            npc = e.wenn(C.npc("any"))
            wenige.false >> npc
            npc.true >> e.text("LW110", args=[h.held, "{npc_first}"]) >> e.teilen(h, mit_gast=True) >> weiter
            npc.false >> e.text("LW109", args=[h.held]) >> e.teilen(h) >> weiter
        elif n == 7:
            p = e.probe("skill", 13, mod=2, wer="all", regel="count", anzahl=("fail", "<=", "2"))
            tp >> p
            alle_weg = e.wenn(C.probe_ergebnis(p, "all_failed"))
            p.success >> alle_weg
            alle_weg.true >> weg
            alle_weg.false >> e.text("LW108") >> weiter
            p.fail >> weg
        else:
            tp >> e.text("LW95") >> e.zaehler("lowangen_gavron_pursuit_stage", 0xFC, op="set") >> e.zaehler("lowangen_ailian_state", 3, op="set")
        vorige = w

    e = d.ereignis("LW24-Tag8", "Warnung am achten Tag", wo="um 8:00, wenn `game_days_since_stone_lost` = 8 und die Gruppe in Lowangen ist",
                   notiz="Tageszähler `game_days_since_stone_lost`: ab LW1 = 1, Tageswechsel +1 solange die Gruppe in Lowangen ist (gemein.Tageswechsel); ≥ 12 → Spielende "
                         "(LW24-Spielende). Um 8 Uhr.")
    st = e.start()
    st.d["clock"] = {"at": "08:00"}
    tag8 = e.wenn(C.zaehler("game_days_since_stone_lost", "==", 8), C.welt("location", "LOWANGEN"))
    h = e.held("first")
    st >> tag8
    tag8.true >> h
    h >> e.text("LW117", args=[h.held])

    e = d.ereignis("LW24-Spielende", "Der Salamanderstein ist verloren (Spielende)", wo="Tageswechsel mit `game_days_since_stone_lost` ≥ 12",
                   notiz="Item 252 (Imitat) in der Gruppe → SEQ45, sonst SEQ48; dann SEQ46. Aufgerufen vom Tageswechsel (gemein.Tageswechsel).")
    st = e.start()
    imitat = e.wenn(C.item(252))
    zwoelf = e.wenn(C.zaehler("game_days_since_stone_lost", ">=", 12))
    st >> zwoelf
    zwoelf.true >> imitat
    schluss = e.text("SEQ46")
    imitat.true >> e.text("SEQ45") >> schluss
    imitat.false >> e.text("SEQ48") >> schluss
    schluss >> e.ende(spielende=True)


def herbergen(d):
    e = d.ereignis("LW25-Mieten", "Herbergen in Lowangen: Zimmer mieten (Belagerung)", wo="Zimmer mieten in einer der neun Herbergen (INN 4–12)",
                   notiz="Betten frei: täglich neu mit INN.DAT Byte 4 (INN 4 10 %, 5 10 %, 6 20 %, 7 20 %, 8 20 %, 9 30 %, 10 10 %, 11 50 %, 12 40 %) – "
                         "Engine-Prüfung inn_beds_free. Nur Schlafsaal, eine Nacht: 2 H je lebendem Held, Zeit +10 Min.")
    st = e.start()
    schon = e.wenn(C.flag("lowangen_inn_room_rented"))
    st >> schon
    schon.true >> e.text("I74")
    betten = e.wenn(C.engine("inn_beds_free"))
    schon.false >> betten
    betten.false >> e.text("I49")
    t, m = e.janein("I48")
    betten.true >> t
    g = e.wenn(C.geld(">=", "2*party_size"))
    m.o1 >> g
    g.false >> e.text("GL4")
    wirt = e.engine("innkeeper")
    g.true >> wirt
    t56 = e.text("I56", "I24", args=["{innkeeper_title}"])
    e.kette(wirt, t56, e.geld("-2*party_size"), e.minuten(10), e.setze("lowangen_inn_room_rented"))

    e = d.ereignis("LW25-Nacht", "Herbergen in Lowangen: Diebstahl in der Nacht", wo="Übernachtung im Schlafsaal einer Lowanger Herberge",
                   notiz="W100 ≤ 20: um Mitternacht wacht jeder verfügbare Held mit 20 % auf (erster Treffer) → nichts gestohlen; sonst jeder Rucksackgegenstand (ohne Bit 6) mit 10 % weg, "
                         "2 × Heldenzahl mal ein Proviantpaket, Geld (W180 + 20) · 10 H. W100 21–50: morgens ein Proviantpaket weg; ohne Pakete Geld (W90 + 10) · 10 H; "
                         "ohne Geld ein zufälliger Rucksackgegenstand eines zufälligen Helden (Engine-Funktionen inn_theft_night / inn_theft_morning).")
    st = e.start()
    z = e.zufall(20, 30)
    st >> z
    nachts = e.engine("inn_theft_night")
    z.b1 >> nachts
    erwischt = e.wenn(C.engine("someone_woke_up"))
    nachts >> erwischt
    erwischt.true >> e.text("I50", args=["{woke_hero}", "{woke_hero:er}"])
    erwischt.false >> e.text("I51")
    z.b2 >> e.text("I52") >> e.engine("inn_theft_morning")


# A97 (LE-2, Nutzerentscheidung 22.12.2026): das Kleingedruckte
LESEN = 38
GAESTEBLATT_FREIKAUF = 50       # Heller = 5 Silberstücke
GAESTEBLATT = {
    "auftakt": "Doch bevor der Wirt den Schlüssel herausrückt, legt er jedem von Euch ein eigenes Blatt hin, dazu eine Feder, die schon bessere Tage "
               "gesehen hat. „Das Gästeblatt“, sagt er. „Wegen der Belagerung. Verordnung vom Rat. Oder von mir, eins von beiden. "
               "Jeder für sich, bitte, und nicht abschreiben!“ Das Blatt ist eng beschrieben, und nach unten hin wird die Schrift "
               "immer kleiner, als schäme sie sich.",
    "gelesen": "{held} liest bis zum Ende, liest das Ende noch einmal und streicht den letzten Absatz mit einem dicken Strich durch. Der Wirt sieht "
               "zu und seufzt. „Einer liest es immer.“",
    "unterschrieben": "{held} überfliegt das Blatt, nickt an den Stellen, an denen es viel Text gibt, und unterschreibt schwungvoll. Der Wirt nimmt es "
                      "entgegen, pustet die Tinte trocken und liest den letzten Absatz laut vor: „‚Der Gast verpflichtet sich, in der "
                      "Küche zu helfen, solange es not tut.‘“ Er strahlt. „Es tut not.“ Soll {held}",
    "kueche": "Bis Mitternacht steht {held} vor einem Berg von Töpfen, der auf der einen Seite kleiner und auf der anderen wieder größer wird. Als {er} "
              "endlich ins Bett fällt, riechen {seine} Träume nach Seifenlauge. Viel Erholung wird diese Nacht nicht bringen.",
    "bezahlt": "Mit spitzen Fingern zählt der Wirt die fünf Silberstücke und zerreißt das Blatt. „Es war mir eine Freude, mit Euch Verträge zu "
               "schließen.“",
    "arm": "„Fünf Silberstücke habt Ihr nicht?“ Der Wirt legt {held} mitfühlend eine Schürze in die Hand. „Na, dann.“",
}


def gaesteblatt(d):
    e = d.ereignis("LW-Gaesteblatt", "A97: Das Kleingedruckte (Lesen)", wo="Zimmer mieten in einer Herberge von Lowangen, einmalig",
                   notiz="LE-2 (Nutzerentscheidung 22.12.2026): jeder Held Lesen ±0; gelungen 5 AP, misslungen Küchendienst (die nächste Nacht "
                         "erholt nur halb, Zustand `restless`) oder 5 Silber.")
    r = e.jeder()
    e.kette(e.start(), e.setze("lowangen_guest_form_signed"), e.text(eigen=GAESTEBLATT["auftakt"]), r)
    namen = dict(held=r.held, er=G._p(r, "er"), seine=G._p(r, "seine"))
    pr = e.probe("skill", LESEN, wer="ref", ref=r)
    r.each >> pr
    pr.success >> e.text(eigen=GAESTEBLATT["gelesen"].format(**namen)) >> e.ap(5, ziel="ref", ref=r)
    m = e.mc("=in der Küche helfen?", "=sich für fünf Silberstücke freikaufen?")
    pr.fail >> e.text(eigen=GAESTEBLATT["unterschrieben"].format(**namen)) >> m
    kueche = e.text(eigen=GAESTEBLATT["kueche"].format(**namen))
    kueche >> e.zustand("restless", ziel="ref", ref=r)
    m.o1 >> kueche
    geld = e.wenn(C.geld(">=", GAESTEBLATT_FREIKAUF))
    m.o2 >> geld
    geld.true >> e.geld(-GAESTEBLATT_FREIKAUF) >> e.text(eigen=GAESTEBLATT["bezahlt"])
    geld.false >> e.text(eigen=GAESTEBLATT["arm"].format(**namen)) >> kueche


def lowangen():
    d = Datei("stadt_lowangen", "static", kuerzel=ORTE, prefix="lowangen", doku=DOKU + " §8")
    gaesteblatt(d)
    lowangen_1(d)
    lowangen_2(d)
    lowangen_3(d)
    return d


# A97 (EG-5, Nutzerentscheidung 22.12.2026): die stumme Spieldose
SPIELDOSE_MERKER = "lowangen_music_box_done"
SPIELDOSE = {
    "auftakt": "Vor der Markthalle sitzt ein älterer Mann an einem Klapptisch und weint beinahe. Auf dem Tisch liegen, säuberlich der Größe nach geordnet, "
               "einundvierzig Einzelteile. Das zweiundvierzigste hält er in der Pinzette: ein Rädchen, kaum größer als ein Mohnkorn. Seine Finger "
               "sind dafür so geeignet wie Weißwürste.\n„Sie hat früher gespielt“, sagt er, ohne aufzusehen. „Dann habe ich sie repariert.“ Er heißt "
               "Meister Fredo, ist Mechanikus, und fünf Dukaten wären ihm eine ruhigere Hand wert. Wollt Ihr",
    "wer": "Wer von Euch soll das Rädchen einsetzen?",
    "zauber": "{held} setzt sich an den Tisch und dehnt die Finger. Es knackt. Meister Fredo schließt die Augen.\n„Einen Moment“, sagt {zauberer} und "
              "krempelt die Ärmel hoch. „Diese Hände kann man noch verbessern.“ Soll {zauberer} {held} mit Fingerfertigkeit steigern helfen?",
    "zauber_nicht": "{zauberer} murmelt die Formel, und in {held}s Finger fährt ein Kribbeln, dann ein Zucken, dann ein ausgewachsener Tanz. Das Rädchen "
                    "fliegt in hohem Bogen über den Markt. Irgendwo gurrt eine Taube und schluckt.\nMeister Fredo sieht der Taube nach, die sich auf das "
                    "Dach der Markthalle setzt und dort leise zu ticken beginnt. „Nun ja“, sagt er. Er kehrt die einundvierzig Teile in eine "
                    "Schachtel, klappt den Tisch zusammen und zieht mit hängenden Schultern davon.",
    "gelungen": "{held} hält den Atem an. Der ganze Tisch hält den Atem an. Dann macht es klick, so leise, dass man es eher ahnt.\nDie Spieldose räuspert sich "
                "und spielt. Es ist ein Lied, das jeder von Euch kennt, und doch jeder ein anderes: das, mit dem man Euch als Kind in den Schlaf "
                "gesungen hat. Auf dem Markt wird es still. Ein Büttel setzt den Helm ab. Als der letzte Ton verklungen ist, schnäuzt sich "
                "Meister Fredo in sein Poliertuch und zahlt Euch fünf Dukaten. Heute Nacht, das wisst Ihr jetzt schon, werdet Ihr schlafen "
                "wie die Kinder.",
    "misslungen": "{held} hält den Atem an, drückt, und es macht klick. Die Spieldose spielt! Allerdings rückwärts. Es klingt, als würde ein Zwerg eine Treppe "
                  "hinaufgezogen.\nMeister Fredo hört höflich bis zum Ende zu, das heißt bis zum Anfang. „Es hat Charakter“, sagt er dann. Bezahlen möchte "
                  "er dafür nichts, aber er winkt Euch noch lange nach. Hinter Euch beginnt das Lied von vorn. Von hinten.",
    "weiter": "„Schon gut“, sagt der Mann. „Es war ja auch nur mein Lebenswerk.“",
}


def spieldose(d):
    e = d.ereignis("Spieldose", "A97: Die stumme Spieldose (Fingerfertigkeit steigern)", wo="Feldwechsel vor der Markthalle von Lowangen, am Tag, einmalig",
                   notiz="EG-5 (Nutzerentscheidung 22.12.2026): Fingerfertigkeit +4 eines gewählten Helden, mit dem Zauber eines anderen (7 AE) +2. "
                         "Gelungen 5 Dukaten, 20 AP für den Helden und eine erholsame nächste Nacht für alle; misslingt der Zauber, ist das Rädchen "
                         "weg und der Mechanikus geht.")
    st = e.start()
    w = G.mehr_inhalt(e, C.flag(SPIELDOSE_MERKER, False), C.uhr("08:00", "19:00"))
    st >> w
    t = e.text(eigen=SPIELDOSE["auftakt"])
    m = e.mc("=ihm helfen?", "=weitergehen?")
    w.true >> t >> m
    m.o2 >> e.text(eigen=SPIELDOSE["weiter"]) >> e.setze(SPIELDOSE_MERKER)
    wer = e.held("choose")
    m.o1 >> e.text(eigen=SPIELDOSE["wer"]) >> wer
    wer.none >> t
    schwer = e.probe("attribute", "dexterity", mod=4, wer="ref", ref=wer)
    leicht = e.probe("attribute", "dexterity", mod=2, wer="ref", ref=wer)
    # Misslingt der Zauber, geht der Mechanikus: `steigern_helfen` führt nach dem Text zum Ende
    hilfe = G.mehr_inhalt(e, G.zauber_kann(G.FF_STEIGERN, G.STEIGERN_AE))
    wer >> e.setze(SPIELDOSE_MERKER) >> hilfe
    hilfe.false >> schwer
    z = e.held("best", nach=("spell", G.FF_STEIGERN), ohne=wer)
    hilfe.true >> z
    z.none >> schwer
    kann = e.wenn(C.engine("spell_known", G.FF_STEIGERN, G.STEIGERN_AE, z.id))
    z >> kann
    kann.false >> schwer
    tz = e.text(eigen=SPIELDOSE["zauber"].format(held=wer.held, zauberer=z.held))
    mz = e.mc("=Ja", "=Nein, es geht auch so")
    kann.true >> tz >> mz
    mz.o2 >> schwer
    ein, _, gut, schlecht = G.zauber_ausgang(e, G.FF_STEIGERN, G.STEIGERN_AE, tz, ref=z)
    mz.o1 >> ein
    gut >> leicht
    schlecht >> e.text(eigen=SPIELDOSE["zauber_nicht"].format(held=wer.held, zauberer=z.held))
    erfolg = e.text(eigen=SPIELDOSE["gelungen"].format(held=wer.held))
    fehlschlag = e.text(eigen=SPIELDOSE["misslungen"].format(held=wer.held))
    for p in (schwer, leicht):
        p.success >> erfolg
        p.fail >> fehlschlag
    e.kette(erfolg, e.geld("+500"), e.ap(20, ziel="ref", ref=wer), e.engine("restful_night"))


# A97 (NE-1, Nutzerentscheidung 22.12.2026): Alma, die Schwester des toten Boten Jost (reise_eigene.Toter), wohnt in Tiefhusen
JOST_GESEHEN = "reise_dead_traveller_seen"
JOST_BESTATTET = "reise_dead_traveller_buried"
JOST_ERKANNT = "reise_dead_traveller_known"
JOST_BEFRAGT = "reise_dead_traveller_questioned"
JOST_BRIEF = 411
ALMA_AUFTRAG = "tiefhusen_alma_brother_asked"
ALMA_FERTIG = "tiefhusen_alma_told"
ALMA_AP = 20
ALMA = {
    "auftrag": "Noch ehe Ihr klopft, fliegt die Tür auf. „Jost?“, ruft eine Frau mit mehligen Händen. Dann sieht sie Euch, und das Strahlen verschwindet aus "
               "ihrem Gesicht. „Ach. Verzeiht.“\nSie heißt Alma und backt für das halbe Viertel. Ihr Bruder Jost ist Bote, und seit einer Woche "
               "überfällig. „Er trödelt nie. Er trödelt nur bei Blumen“, sagt sie. „Er bringt mir jedes Mal einen Strauß vom Wegrand mit und behauptet, "
               "er hätte ihn gekauft.“",
    "richtung": "„Er trägt die Post zwischen Lowangen, Yrramis, Reichsend und Nordhag. Südlich von Lowangen also, immer an der Straße entlang, denn quer durch die "
                "Wiesen geht er nur für Blumen. Wenn Ihr dort unten vorbeikommt, seht Ihr dann nach ihm?“ Sie wischt sich die Hände an der Schürze ab, obwohl sie "
                "schon sauber sind. „Seine Briefe hat er immer ins Mantelfutter eingenäht. Daran erkennt Ihr ihn. Und an den Blumen.“",
    "ahnung": "Ein Strauß Feldblumen. Ihr seht einander an und sagt nichts. Ihr seid an ihm vorübergegangen.",
    "tagebuch": "Alma aus Tiefhusen vermisst ihren Bruder Jost, einen Boten. Er trägt die Post zwischen Lowangen, Yrramis, Reichsend und Nordhag, also auf den Straßen "
                "südlich von Lowangen. Er pflückt ihr Blumen, und seine Briefe näht er ins Mantelfutter ein.",
    "warten": "Alma öffnet, noch bevor Ihr klopfen könnt. Sie sieht Euch an, dann an Euch vorbei auf die leere Gasse. „Noch nichts?“, fragt sie. „Südlich von "
              "Lowangen, immer an der Straße.“ Hinter ihr auf dem Tisch stehen zwei Teller.",
    "brief": "„Jost?“, ruft eine Frau und reißt die Tür auf. Sie hat Mehl an den Händen. Dann sieht sie den Brief in den Euren, und ihr Blick bleibt an der "
             "Handschrift hängen. Sie liest ihn im Stehen. Sie liest ihn zweimal. „Er schreibt, er bringt Blumen mit“, sagt sie schließlich.\nNach einer Weile faltet "
             "Alma das Blatt sehr sorgfältig zusammen. „Wie ist er gestorben?“, fragt sie. Antwortet Ihr",
    "held": "„Er stand allein auf der Straße“, sagt Ihr. „Er hat nicht aufgegeben, bis zuletzt.“ Das ist, genau genommen, nicht einmal gelogen.\nAlma nickt langsam und "
            "richtet sich auf, und auf einmal sieht sie ein wenig größer aus. „Das hätte ich ihm gar nicht zugetraut“, sagt sie. „Als Kind hat er sich vor "
            "Gänsen versteckt.“ Sie drückt Euch fünf Dukaten in die Hand, das Botengeld, das er nicht mehr abholen wird, und lässt sich nicht davon "
            "abbringen.",
    "wurst": "„An einer Wurst“, sagt Ihr.\nEs wird sehr still. Almas Mundwinkel zucken. Sie presst die Hand auf den Mund, aber es hilft nichts, es bricht aus ihr heraus: Sie "
             "lacht, bis ihr die Tränen über das mehlige Gesicht laufen. „Ich habe es ihm gesagt!“, japst sie. „Jeden Tag! Kau, Jost, habe ich gesagt, kau!“ Sie lacht zum ersten Mal seit "
             "Wochen, und irgendwann ist es Weinen und dann wieder Lachen.\nBeim Abschied gibt sie jedem von Euch ein Stück Kuchen mit. „Kleine Bissen“, sagt sie streng.",
    "grab": "Alma beschreibt Euch ihren Bruder: den Mantel, die Stiefel, die Blumen. Bei den Blumen seht Ihr zu Boden. Ihr erzählt ihr von dem Mann im Graben, dem jemand die "
            "Stiefel genommen hatte, aber nicht den Strauß, und von dem Hügel am Feldrand, unter dem er jetzt liegt.\nSie sagt lange nichts. „Dann hat ihn wenigstens jemand zugedeckt“, "
            "sagt sie schließlich. „Er hat immer so leicht gefroren.“",
    "danach": "Alma winkt Euch mit einem mehligen Handtuch herein, ohne vom Teig aufzusehen. Auf dem Fensterbrett steht ein kleiner, vertrockneter Strauß Feldblumen. Daneben steht ein frischer.",
}


def alma(d):
    e = d.ereignis("Alma", "A97: Alma, die Schwester des Boten", wo="Schritt in eine nicht belegte Hausfront, Gruppe steht auf (22,26): das Wohnhaus (22,27) nordöstlich des Phex-Tempels",
                   notiz="NE-1 (Nutzerentscheidung 22.12.2026): Solange der Bote Jost (reise_eigene.Toter) nicht gefunden ist, bittet sie die Gruppe, ihn "
                         "südlich von Lowangen zu suchen. Mit dem Brief (Item 411): „Wie ein Held“ 5 Dukaten, „An einer Wurst“ (nur nach Nekropathia) Tsa +50; "
                         "je Held 20 AP. Unerkannt bestattet: 10 AP je Held.")
    st = e.start()
    an = G.mehr_inhalt(e)
    st >> an
    # A97 aus: ein gewöhnliches Wohnhaus (niemand öffnet)
    an.false >> e.text(eigen="Niemand öffnet.")
    fertig = e.wenn(C.flag(ALMA_FERTIG))
    an.true >> fertig
    fertig.true >> e.text(eigen=ALMA["danach"])
    kennt = e.wenn(C.flag(JOST_ERKANNT))
    fertig.false >> kennt
    m = e.mc("=„Wie ein Held.“", ("=„An einer Wurst.“", [C.flag(JOST_BEFRAGT)]))
    kennt.true >> e.text(eigen=ALMA["brief"]) >> m
    schluss = e.setze(ALMA_FERTIG)
    schluss >> e.ap(ALMA_AP)
    for zweig, text, lohn in ((m.o1, ALMA["held"], e.geld("+500")), (m.o2, ALMA["wurst"], e.gott(8, 50))):
        weg = e.item_weg(JOST_BRIEF, "all")
        zweig >> e.text(eigen=text) >> weg
        weg >> lohn >> schluss
        weg.not_found >> lohn
    begraben = e.wenn(C.flag(JOST_BESTATTET))
    kennt.false >> begraben
    e.kette(begraben.true >> e.text(eigen=ALMA["grab"]), e.setze(ALMA_FERTIG), e.ap(10))
    gefragt = e.wenn(C.flag(ALMA_AUFTRAG))
    begraben.false >> gefragt
    gefragt.true >> e.text(eigen=ALMA["warten"])
    gesehen = e.wenn(C.flag(JOST_GESEHEN))
    e.kette(gefragt.false >> e.text(eigen=ALMA["auftrag"]), e.text(eigen=ALMA["richtung"]), e.setze(ALMA_AUFTRAG), e.tagebuch(eigen=ALMA["tagebuch"]), gesehen)
    gesehen.true >> e.text(eigen=ALMA["ahnung"])


# ====================================================================== Tiefhusen
def tiefhusen():
    d = Datei("stadt_tiefhusen", "static", kuerzel=ORTE, prefix="tiefhusen", doku=DOKU + " §9")

    e = d.ereignis("TH1", "Stadtausgang Süd", wo="Feldwechsel auf oder Blick auf (23,36) oder (23,37)",
                   notiz="Wegweiser 7; unabhängig von der Antwort wird die Gruppe vorher auf (23,35) zurückgesetzt und die Ansicht neu aufgebaut.")
    st = e.start()
    zurueck = e.reise("TIEFHUS", 23, 35)
    t, m = e.janein("GL448")
    st >> zurueck
    zurueck >> t
    m.o1 >> e.engine("leave_town")


    e = d.ereignis("TH3", "Bootsverbot", wo="Feldwechsel auf oder Blick auf (14,9) (Anleger)")
    # A97 (Z-19): vor dem Anleger liegt ein versenktes Orkboot
    ende = e.notiz("weiter")
    e.start() >> e.text("TH73") >> G.tauchstelle(e, TH3_GRUND, "tiefhusen_orc_boat_dived", th3_beute, ende)
    alma(d)
    e = d.ereignis("TH4", "Geschlossener Phex-Tempel", wo="Blick auf (20,29)", notiz="Der Tempel (SUBLOCS 121) ist nicht betretbar.")
    e.start() >> e.text("TH72")
    e = d.ereignis("TH5", "Wache vor Burg Tiefhusen", wo="Blick auf das Objekt mit Code 100 (vor der Burg, INF-Beschriftung (12,15))",
                   notiz="Die Burg ist nicht betretbar.")
    t70 = e.text("TH70")
    e.start() >> t70
    # A97 (T-04, Nutzerentscheidung 15.12.2026): eine Heldin (oder ein diverser Held) betört den Wachposten – Betören des
    # Besten unter ihnen; gelungen: er plaudert über die Burg, 15 AP; einmal, gelungen oder nicht
    betoeren = G.mehr_inhalt(e, C.flag(WACHE_BETOERT, False))
    t70 >> betoeren
    heldin = e.held("best", nach=("skill", 20), geschlecht="female")
    frage_b = e.text(eigen=WACHE["frage"])
    mb = e.mc("=mit dem Wachposten anbändeln?", "=weitergehen?")
    e.kette(betoeren.true >> heldin, frage_b, mb)
    pb = e.probe("skill", 20, wer="ref", ref=heldin)
    e.kette(mb.o1 >> e.setze(WACHE_BETOERT), pb)
    tb = e.tagebuch(eigen=WACHE["tagebuch"])
    ap_b = e.ap(15, ziel="ref", ref=heldin)
    e.kette(pb.success >> e.text(eigen=WACHE["gelungen"].format(held=heldin.held)), tb, ap_b)
    nein_b = e.text(eigen=WACHE["misslungen"].format(held=heldin.held))
    pb.fail >> nein_b
    # Z-18
    t70 = e.notiz("weiter: Tarnung (Z-18)")
    for x in (betoeren.false, mb.o2, heldin.none, ap_b, nein_b):
        x >> t70
    # A97 (Z-18): getarnt in die Burg – Truhe mit einem Starken Heiltrank (146) und 1W6 Dukaten, 40 AP (einmal)
    kann = G.mehr_inhalt(e, C.flag("tiefhusen_castle_chest_taken", False))
    zauber = e.wenn(*[G.zauber_kann(nr) for nr, _ in TARNUNG_OPTIONEN], oder=True)
    t70 >> kann
    kann.true >> zauber
    frage = e.text(eigen=TH5_FRAGE)
    m = e.mc(*[G.zauber_option(text, nr) for (nr, _), text in zip(TARNUNG_OPTIONEN, TH5_OPTIONEN)], "=Weitergehen")
    zauber.true >> frage >> m
    for i, ((nr, _), erfolg) in enumerate(zip(TARNUNG_OPTIONEN, (TH5_KIND, TH5_HUND, TH5_UNSICHTBAR))):
        ein, k, ok = G.zauber_versuch(e, nr, 0, frage)
        m.port(f"o{i + 1}") >> ein
        ok.false >> frage
        e.kette(ok.true >> e.text(eigen=erfolg.format(held="{hero:%s}" % k.id)), e.item(146), e.geld("+1W6*100"),
                e.setze("tiefhusen_castle_chest_taken"), e.ap(TARNUNG_AP, ziel="ref", ref=k))
    gebaeude(d, "TH7", "Blick auf eine Gebäudefront (Objektcode 1)", [
        "(25,17): 0x81, 115, Tempel (TEMPLE 14), Hesinde-Tempel", "(6,19): 0x82, 116, Tempel (TEMPLE 15), Firun-Tempel",
        "(32,27): 0x83, 117, Tempel (TEMPLE 16), Boron-Tempel", "(18,24): 0x84, 118, Tempel (TEMPLE 17), Rondra-Tempel",
        "(22,34): 0x85, 119, Tempel (TEMPLE 18), Travia-Tempel", "(26,27): 0x86, 120, Tempel (TEMPLE 19), Rahja-Tempel",
        "(20,29): –, 121, Phex-Tempel – geschlossen → TH4", "(28,15): 0x88, 122, Herberge (INN 13), Nordlicht",
        "(25,22): 0x89, 123, Herberge (INN 14), Firuns Gruß", "(27,27): 0x8a, 124, Taverne (TAVERN 19), Der Dolch und das Schwert",
        "(16,16): 0x8b, 125, Taverne (TAVERN 20), Goldschatz", "(12,22): 0x8c, 126, Taverne (TAVERN 21), Zum Entenschnabel",
        "(16,31): 0x8d, 127, Taverne (TAVERN 22), Weite Welt", "(23,18): 0x8e, 128, Schmiede (SMITH 8), Tjall Hövensson",
        "(31,18): 0x8f, 129, Heiler (HEALER 7), Jasper Elkensiepen", "(29,23): 0x90, 130, Laden (SHOP 17), Meldavia Gosht",
        "(25,29): 0x91, 131, Laden (SHOP 18), Rogard Gernebsen", "(15,27): 0x92, 132, Laden Waffen (SHOP 19), Runhild Hermertal",
        "(17,35): 0x93, 133, Laden Kräuter (SHOP 20), Ariona Silbertau", "(23,36)/(23,37): 0x96, 136, Wegweiser 7 → TH1",
        "(23,6)/(33,7)/(9,6): 0x97–0x99, 137–139, Wegweiser 8–10 (auch beim Betreten)", "(19,20): 0x9b, 141, Lagerhaus (DEPOT 2), Zur verstimmten Laute",
        "Nicht erreichbar: SUBLOCS 121 (Phex-Tempel), 134/135 (Sondergebäude, Subdatei 255), 140 (Wegweiser 11), 142 (Typ 11, Markt 3)."])

    e = d.ereignis("TH8", "Der Säufer in der Taverne", wo="„Mit jemandem reden“ in einer der vier Tiefhusener Tavernen: Gesprächspartner 0x94, Rückruf Knoten 1",
                   notiz="`tiefhusen_drunkard_state` = 0 (nach einem Abbruch 1 – der Tageswechsel setzt 1 wieder auf 0). Den Abklingzähler `tiefhusen_tavern_talk_cooldown` (W5 + 5 "
                         "zählt herunter) prüft und setzt die Taverne beim Auswählen des Gastes (Godot: BuildingTalk.table_guest). "
                         "Jede ①-Antwort bezahlt ein Bier (1 H, nur wenn mindestens 1 H da ist).")
    st = e.start()
    w = e.wenn(C.zaehler("tiefhusen_drunkard_state", "==", 0))
    st >> w
    t0 = e.text("TH0", bild=("HEADS.NVF", 196))
    # A97 (T-17, Nutzerentscheidung 18.12.2026): ihn unter den Tisch trinken
    m0 = e.mc("TH1", "TH2", ("=" + SAEUFER["option"], [C.regel(G.MEHR_SCHALTER, False), C.geld(">=", SAEUFER_RUNDE * 3)]))
    w.true >> t0
    t0 >> m0
    abbruch = e.zaehler("tiefhusen_drunkard_state", 1, op="set")
    wetttrinken(e, m0.o3, abbruch)

    def bier():
        g = e.wenn(C.geld(">=", 1))
        z = e.geld(-1)
        g.true >> z
        return g, z

    m0.o2 >> e.text("TH3") >> abbruch
    g1, z1 = bier()
    m0.o1 >> g1
    t4 = e.text("TH4", "TH5", "TH6")
    g1.false >> t4
    z1 >> t4
    m6 = e.mc("TH17", "TH18")
    t4 >> m6
    m6.o2 >> abbruch
    g2, z2 = bier()
    m6.o1 >> g2
    t7 = e.text("TH7", "TH8", "TH9")
    g2.false >> t7
    z2 >> t7
    m9 = e.mc("TH19", "TH20")
    t7 >> m9
    m9.o2 >> abbruch
    g3, z3 = bier()
    m9.o1 >> g3
    t10 = e.text("TH10", "TH11", "TH12")
    g3.false >> t10
    z3 >> t10
    m12 = e.mc("TH21", "TH22")
    t10 >> m12
    m12.o2 >> abbruch
    g4, z4 = bier()
    m12.o1 >> g4
    t13 = e.text("TH13", "TH14", "TH15", "TH16")
    g4.false >> t13
    z4 >> t13
    e.kette(t13, e.setze("tiefhusen_drunkard_recommended_hensger"), e.zaehler("tiefhusen_drunkard_state", 2, op="set"))

    hensger(d)

    e = d.ereignis("TH12", "Verhaftung / Hinrichtung in der Herberge", wo="Betreten einer Tiefhusener Herberge mit bereits gemietetem Zimmer oder sofort nach dem Mieten",
                   notiz="`tiefhusen_hensger_hostile` setzt der Bruch mit Hensger (TH9) oder die Statuenszene im Phex-Tempel (DUNGEONS.md PT10). Der `game_document_missing`-Zweig ist im normalen Spiel praktisch unerreichbar. "
                         "A55 aus (G20.3, Forum C-02/B-33): beim ersten Mal nur Drohung und Rauswurf (Merker TH12_GEWARNT), erst danach wie im Original.")
    st = e.start()
    w = e.wenn(C.flag("tiefhusen_hensger_hostile"))
    st >> w
    # A55 (G20.3, Nutzerentscheidung 02.12.2026): modern einmal warnen; die Gruppe geht danach (InnService, „leave“)
    warnen = e.wenn(C.regel("tiefhusen_execution_no_warning", False), C.zaehler(TH12_GEWARNT, "==", 0))
    w.true >> warnen
    e.kette(warnen.true >> e.text(eigen=TH12_WARNUNG), e.setze(TH12_GEWARNT), e.ende())
    gashok = e.wenn(C.flag("game_document_missing"))
    warnen.false >> gashok
    t62 = e.text("TH62", "TH63", "TH64", "TH65", bild=("FEATR64.NVF", 33))
    gashok.true >> t62
    e.kette(t62, e.setze("game_arrested_by_patrol"), e.reise("GASHOK", 14, 11), haus(e, GASHOK_SUBLOCS, 0x84))
    tot = e.text("TH66", "TH67", bild=("FEATR64.NVF", 34))
    gashok.false >> tot
    e.kette(tot, e.le(-100), e.ende(spielende=True))
    return d


# Port (A55, G20.3): die Gruppe wurde nach dem Angriff auf Hensger schon einmal aus einer Tiefhusener Herberge geworfen
TH12_GEWARNT = "tiefhusen_inn_warned"
TH12_WARNUNG = ("Kaum seid Ihr eingetreten, baut sich der Wirt mit zwei kräftigen Knechten vor Euch auf. »Ihr seid das Gesindel, "
                "das unseren ehrbaren Hensger angegriffen hat! Schert Euch hinaus – und lasst Euch in keiner Herberge dieser Stadt "
                "wieder blicken, sonst holen wir die Büttel, und dann baumelt Ihr am Galgen!« Unter den feindseligen Blicken der Gäste "
                "verlasst Ihr das Haus.")


def hensger_bezahlung(e):
    """Bezahlung bei Hensger: Preis = `tiefhusen_hensger_price_ducats` × 100 H."""
    b = e.bild("HEADS.NVF", 124)
    genug = e.wenn(C.geld(">=", "tiefhusen_hensger_price_ducats*100"))
    b >> genug
    t54 = e.text("TH54")
    genug.true >> t54
    e.kette(t54, e.geld("-tiefhusen_hensger_price_ducats*100"), e.setze("tiefhusen_hensger_paid"))
    erst = e.wenn(C.flag("tiefhusen_hensger_too_little_money_once", False))
    genug.false >> erst
    erst.true >> e.text("TH53") >> e.setze("tiefhusen_hensger_too_little_money_once")
    erst.false >> e.text("TH71") >> e.setze("tiefhusen_drunkard_recommended_hensger", False)
    return b


# A97 (T-17, Nutzerentscheidung 18.12.2026): Der beste Zecher trinkt den Säufer unter den Tisch. Drei Proben Zechen (+0, +3,
# +6), jede Runde kostet zwei Bier (2 H). Alle gelungen: Er verrät Hensger (wie nach dem ganzen Gespräch), zahlt die Zeche
# (6 H zurück), 20 AP. Eine misslungen: Der Held ist betrunken, und der Säufer redet heute nicht mehr.
SAEUFER_RUNDE = 2
SAEUFER_AP = 20
SAEUFER = {
    "option": "„Ich wette, ich vertrage mehr als Du! Wer zuerst unter dem Tisch liegt, zahlt die Zeche.“",
    "start": "Der Säufer reißt die trüben Augen auf, als hättet Ihr ihm einen Sack Dukaten angeboten. „Eine Wette? Mit mir? "
             "Hahaha!“ Er klatscht so kräftig auf den Tisch, dass die Krüge hüpfen. „Wirt! Zwei Große! Mein junger Freund "
             "hier will mir das Trinken beibringen!“ {held} setzt sich ihm gegenüber. Die Gäste an den Nachbartischen "
             "rücken neugierig näher, und irgendwo werden schon die ersten Wetten abgeschlossen – nicht auf {held}.",
    "runde1": "Die erste Runde: zwei Krüge dunkles Tiefhusener Bier, schäumend und kalt. Der Säufer leert den seinen in "
              "einem Zug, wischt sich den Schaum aus dem Bart und rülpst zufrieden. {held} hält tapfer mit.",
    "runde1_ok": "{held} stellt den leeren Krug ab, ohne mit der Wimper zu zucken. Der Säufer zieht anerkennend die "
                 "Augenbrauen hoch. „Nicht schlecht. Aber das war ja nur zum Anwärmen. Wirt! Den Selbstgebrannten!“",
    "runde2": "Die zweite Runde: Der Wirt stellt zwei Becher mit einer klaren Flüssigkeit auf den Tisch, die verdächtig "
              "nach Lampenöl riecht. „Rübenschnaps“, erklärt der Säufer liebevoll. „Den brennt der Wirt selbst, im Keller. "
              "Auf Ex!“ Ihr seht, wie ihm Tränen in die Augen schießen – vor Rührung, behauptet er.",
    "runde2_ok": "Der Schnaps brennt wie flüssiges Feuer, aber {held} bleibt aufrecht sitzen. Der Säufer dagegen beginnt "
                 "ganz leicht hin und her zu schwanken, und seine Zunge wird merklich schwerer. „Isch … isch bin beeindruckt. "
                 "Aber jetz … jetz wird's ernst.“",
    "runde3": "Die dritte Runde: Auf ein Zeichen des Säufers holt der Wirt eine verstaubte, bauchige Flasche ohne Etikett "
              "unter der Theke hervor. Ein Raunen geht durch die Gaststube. „Thorwaler Premer Feuer“, flüstert jemand "
              "ehrfürchtig. „Davon ist schon ein Ochse umgefallen.“ Zwei winzige Gläser werden gefüllt. Der Säufer hebt "
              "seins mit zitternder Hand.",
    "sieg": "{held} kippt das Premer Feuer hinunter, und für einen Augenblick dreht sich die ganze Gaststube. Doch dann "
            "klärt sich der Blick wieder – gerade rechtzeitig, um zu sehen, wie der Säufer mit einem seligen Lächeln "
            "langsam zur Seite kippt und unter den Tisch rutscht. Die Gäste johlen. Von unten dringt eine schwere Stimme "
            "herauf: „Gewonnen … ihr habt gewonnen. Isch zahl … Wirt, schreib's an.“ Dann, nach einer Weile: „Ihr wollt "
            "wissen wegen dem Sternenschweif, ja? Da müsst ihr den ollen Hensger fragen. Unten am Fluss, rote Haare, "
            "schmuddeliger Kerl. Sagt ihm, ich schick euch. Aber passt auf … der Hensger issn Lump. Da sind schon Leute "
            "im Fluss gefunden worn …“ Der Rest geht in lautem Schnarchen unter.",
    "verloren": "Das war zu viel. {held} will den Becher noch abstellen, verfehlt aber den Tisch, und die Gaststube "
                "beginnt sich gemächlich im Kreis zu drehen. Der Säufer lacht dröhnend, klopft {held} gönnerhaft auf die "
                "Schulter – was beinahe ausreicht, um {held} vom Stuhl zu stoßen – und streicht die gewonnenen Wetten "
                "seiner Zechkumpane ein. „Kommt wieder, wenn ihr groß seid!“ Aus ihm ist heute nichts mehr herauszubekommen, "
                "und Ihr müsst Euren Zecher stützen, als Ihr die Taverne verlasst.",
}


def wetttrinken(e, eingang, abbruch):
    """A97 (T-17): das Wetttrinken mit dem Säufer von Tiefhusen"""
    h = e.held("best", nach=("skill", G.ZECHEN))
    eingang >> h
    verloren = e.text(eigen=SAEUFER["verloren"].format(held=h.held))
    e.kette(verloren, e.zustand("drunk", ziel="ref", ref=h), abbruch)
    weiter = e.kette(h, e.text(eigen=SAEUFER["start"].format(held=h.held)))
    for nr, mod in ((1, 0), (2, 3), (3, 6)):
        p = e.probe("skill", G.ZECHEN, mod=mod, wer="ref", ref=h)
        weiter = e.kette(weiter, e.text(eigen=SAEUFER[f"runde{nr}"].format(held=h.held)), e.geld(f"-{SAEUFER_RUNDE}"), p)
        p.fail >> verloren
        if nr < 3:
            weiter = p.success >> e.text(eigen=SAEUFER[f"runde{nr}_ok"].format(held=h.held))
        else:
            e.kette(p.success >> e.text(eigen=SAEUFER["sieg"].format(held=h.held)), e.geld(f"+{SAEUFER_RUNDE * 3}"),
                    e.ap(SAEUFER_AP, ziel="ref", ref=h), e.setze("tiefhusen_drunkard_recommended_hensger"),
                    e.zaehler("tiefhusen_drunkard_state", 2, op="set"))


# A97 (T-15, Nutzerentscheidung 18.12.2026): Vor der Ordensburg streitet ein Bote der Grauen Stäbe mit dem Torwart (einmal im
# Spiel, tagsüber, solange niemand von Jandora weiß). Taschendieb +6 eines gewählten Helden: gelungen der Plan der Ordensburg
# (eigener Gegenstand 403), 20 AP, Quest wie nach Jandoras Tipp (`lowangen_order_castle_quest_state` := 1) – die Gruppe
# geht gleich durch die unbewachte Poterne hinein und steht vor Meister Eolans Tür (LOW48 Partner 1). Misslungen: ein
# Tag Kerker der Stadtgarde.
ORDENSBOTE_ERLEDIGT = "lowangen_order_messenger_met"
ORDENSBOTE_PLAN = 403
ORDENSBOTE_AP = 20
ORDENSBOTE = {
    "szene": "Vor dem Tor der Ordensburg ist es heute laut. Ein junger Bote in grauem Umhang, die Ledertasche mit dem "
             "Siegel der Grauen Stäbe über der Schulter, streitet sich mit dem Torwart durch das Guckloch. „Ich bin seit "
             "Sonnenaufgang unterwegs, und nun soll ich am Haupttor warten wie ein Bittsteller? Ich habe den Plan für die "
             "neuen Kellergänge dabei, Meister Eolan wartet darauf!“ Der Torwart lässt sich nicht erweichen. Der Bote "
             "flucht, stellt seine Tasche neben sich auf die Stufen und lehnt sich schnaufend an die Mauer. Die Tasche "
             "steht offen, und obenauf liegt ein gefalteter Bogen Papier. Wollt Ihr",
    "stehlen": "Euch den Plan aus der Tasche holen?",
    "klopfen": "selbst an die Tür klopfen?",
    "weiter": "weitergehen?",
    "wer": "Wer von Euch soll sich an die Tasche heranmachen?",
    "gelungen": "{held} schlendert gemächlich an der Mauer entlang, tut, als lese {hero_er} die Inschrift über dem Tor, und "
                "bleibt neben dem Boten stehen. „Ein Ärgernis mit diesen Torwärtern, nicht wahr?“ Der Bote nickt heftig und "
                "beginnt, sich zu beklagen – über die Wache, über die Gelehrten, über das Wetter. Während er redet, gleitet "
                "{held}s Hand in die Tasche und wieder heraus, und der Bogen Papier verschwindet unter dem eigenen Umhang. "
                "Wenig später, in einer stillen Seitengasse, faltet Ihr ihn auf: ein Plan der ganzen Ordensburg, sauber "
                "gezeichnet, mit allen Gängen und Türen.",
    "poterne": "Auf dem Plan entdeckt Ihr etwas Bemerkenswertes: An der Rückseite der Burg, zwischen Nordturm und alter "
               "Stallung, ist eine Poterne eingezeichnet – eine kleine Pforte in der Mauer, durch die in Kriegszeiten Boten "
               "und Späher ungesehen ein und aus gingen. Ihr umrundet die Burg und findet sie tatsächlich: eine niedrige, "
               "eisenbeschlagene Tür, halb verborgen hinter Efeu. Sie ist nicht verschlossen, und weit und breit ist keine "
               "Wache zu sehen – wer immer hier stehen sollte, steht wohl gerade beim Torwart und hört dem Boten zu. Ihr "
               "schlüpft hinein, folgt dem Plan durch dunkle Kellergänge und steigt eine enge Wendeltreppe hinauf, bis Ihr "
               "vor einer schweren Eichentür steht. Dahinter, so steht es auf dem Plan, liegt das Studierzimmer von Meister "
               "Eolan. Am Rand des Plans hat jemand in Eile vermerkt: „Wer den Hof kehren will, frage nach Meister Eolan.“",
    "misslungen": "{held} schlendert an der Mauer entlang und tastet sich an die Tasche heran – doch genau in diesem Augenblick "
                  "öffnet der Torwart das Tor einen Spalt. „Heda! Finger weg von der Tasche!“ Der Bote fährt herum, packt "
                  "{held} am Ärmel und brüllt nach der Wache. Ehe Ihr Euch verseht, seid Ihr von Gardisten umringt. „Diebe "
                  "an der Ordensburg der Grauen Stäbe!“, schnauzt ihr Anführer. „Das wird Euch eine Nacht im Kerker lehren.“",
    "tagebuch": "Wir haben einem Boten der Grauen Stäbe einen Plan ihrer Ordensburg abgenommen. Darauf ist eine Poterne an "
                "der Rückseite eingezeichnet – und eine Notiz: Wer den Hof kehren will, soll nach Meister Eolan fragen.",
}


def ordensbote(e, klopfen, eolan):
    """A97 (T-15): der Bote vor der Ordensburg; sonst `klopfen` (LOW48 Partner 0), nach dem Diebstahl `eolan` (Partner 1)"""
    mehr = G.mehr_inhalt(e, C.flag(ORDENSBOTE_ERLEDIGT, False), C.uhr("07:00", "19:00"))
    mehr.false >> klopfen
    m = e.mc("=" + ORDENSBOTE["stehlen"], "=" + ORDENSBOTE["klopfen"], "=" + ORDENSBOTE["weiter"])
    mehr.true >> e.text(eigen=ORDENSBOTE["szene"]) >> m
    m.o2 >> klopfen
    h = e.held("choose")
    p = e.probe("skill", G.TASCHENDIEB, mod=6, wer="ref", ref=h)
    e.kette(m.o1, e.setze(ORDENSBOTE_ERLEDIGT), e.text(eigen=ORDENSBOTE["wer"]), h, p)
    e.kette(p.success, e.text(eigen=ORDENSBOTE["gelungen"].format(held=h.held, hero_er=f"{{hero:{h.id}:er}}")),
            e.item(ORDENSBOTE_PLAN, held=h), e.ap(ORDENSBOTE_AP, ziel="ref", ref=h), e.tagebuch(eigen=ORDENSBOTE["tagebuch"]),
            e.zaehler("lowangen_order_castle_quest_state", 1, op="set"), e.text(eigen=ORDENSBOTE["poterne"]), eolan)
    e.kette(p.fail, e.text(eigen=ORDENSBOTE["misslungen"].format(held=h.held)), kerker(e, 1))
    return mehr


# A97 (T-20, Nutzerentscheidung 18.12.2026): Bevor die Waffenpatrouille (LW4) die Gruppe erreicht, kann sie sich in einem
# Torbogen verstecken: Verstecken −4 (erleichtert), alle müssen bestehen; dann zieht die Patrouille vorbei (5 AP je Held beim
# ersten Mal). Sonst wird sie entdeckt, und die Kontrolle läuft wie im Original.
PATROUILLE_AP = 5
PATROUILLE = {
    "sicht": "Am Ende der Gasse blitzen Helme in der Sonne: eine Patrouille der Stadtwache, eine Handvoll Gardisten mit "
             "Hellebarden, die jeden Passanten mit Waffen mustern. Noch haben sie Euch nicht bemerkt – und mit Euren "
             "Rucksäcken voller Klingen gäbe es sicher eine Menge unangenehmer Fragen. Gleich neben Euch öffnet sich ein "
             "tiefer, schattiger Torbogen. Wollt Ihr",
    "verstecken": "Euch rasch im Torbogen verstecken?",
    "weiter": "einfach weitergehen?",
    "gelungen": "Ihr drückt Euch in den Schatten des Torbogens, eng an die kalten Steine, und haltet den Atem an. Die "
                "Patrouille marschiert im Gleichschritt vorbei, so nah, dass Ihr das Leder ihrer Rüstungen knarren hört. "
                "Einer der Gardisten bleibt kurz stehen, blinzelt in den Torbogen – und geht dann achselzuckend weiter. "
                "Erst als die Schritte verhallt sind, tretet Ihr wieder auf die Gasse.",
    "misslungen": "Ihr drückt Euch in den Schatten des Torbogens – doch nicht alle von Euch finden darin Platz. Ein "
                  "Rucksack ragt hervor, eine Schwertscheide klirrt gegen die Mauer. „Heda! Ihr da im Tor! Herauskommen, "
                  "aber langsam!“ Die Patrouille hat Euch entdeckt.",
}


def patrouille_verstecken(e, kontrolle):
    """A97 (T-20): Verstecken vor der Waffenpatrouille in Lowangen; liefert den Eingangsknoten, sonst geht es zu `kontrolle`"""
    mehr = G.mehr_inhalt(e)
    mehr.false >> kontrolle
    m = e.mc("=" + PATROUILLE["verstecken"], "=" + PATROUILLE["weiter"])
    mehr.true >> e.text(eigen=PATROUILLE["sicht"]) >> m
    m.o2 >> kontrolle
    p = e.probe("skill", G.VERSTECKEN, mod=-4, wer="all", regel="all")
    m.o1 >> p
    e.kette(p.fail, e.text(eigen=PATROUILLE["misslungen"]), kontrolle)
    erstes = e.wenn(C.flag("lowangen_patrol_hidden_ap", False))
    e.kette(p.success, e.text(eigen=PATROUILLE["gelungen"]), erstes)
    e.kette(erstes.true, e.setze("lowangen_patrol_hidden_ap"), e.ap(PATROUILLE_AP))
    return mehr


def hensger(d):
    e = d.ereignis("TH9", "Hensger am Fluss – erstes Treffen", wo="Blick auf Hensgers Figur (Objektcode 0x78); im Speichersparmodus (im Port aus) auch beim Betreten von (28,7)",
                   notiz="P = Preis in Dukaten (Zähler tmp_preis), startet bei 0; jede Antwort ändert ihn. Immer `tiefhusen_hensger_met` := 1, `tiefhusen_drunkard_recommended_hensger` := 0 (Treffen verbraucht). "
                         "Original-Fehler (behoben, F26): bei „Nein“ wird P nicht gespeichert (`tiefhusen_hensger_price_ducats` bleibt 0) – abends kostete Hensger dann 0 D, obwohl TH78 "
                         "einen Preis nennt; hier gilt der genannte Preis. "
                         "Abbruch fragt erneut.")
    st = e.start()
    feind = e.wenn(C.flag("tiefhusen_hensger_hostile"))
    st >> feind
    feind.true >> e.text("TH77")
    empfohlen = e.wenn(C.flag("tiefhusen_hensger_met", False), C.flag("tiefhusen_drunkard_recommended_hensger"))
    feind.false >> empfohlen
    empfohlen.false >> e.text("TH76")
    p0 = e.zaehler("tmp_preis", 0, op="set")
    empfohlen.true >> p0
    t23 = e.text("TH23", "TH24", bild=("HEADS.NVF", 124))
    m24 = e.mc("TH25", "TH26", "TH27")
    e.kette(p0, e.setze("tiefhusen_hensger_met"), e.setze("tiefhusen_drunkard_recommended_hensger", False), t23, m24)

    def plus(n, ziel):
        """Preis um n Dukaten ändern und weiter zu ziel."""
        z = e.zaehler("tmp_preis", n)
        z >> ziel
        return z

    # Preis und Angebot
    t52 = e.text("TH52", args=["{calc:tmp_preis}"])
    angebot = e.wenn(C.zaehler("tmp_preis", "<", 0))
    angebot.true >> e.zaehler("tmp_preis", 1, op="set") >> t52
    angebot.false >> t52
    m52 = e.mc("TH68", "TH69")
    t52 >> m52
    ja = e.zaehler("tiefhusen_hensger_price_ducats", "tmp_preis", op="set")
    m52.o1 >> ja
    ja >> hensger_bezahlung(e)
    nein = e.text("TH78", args=["{calc:tmp_preis}"])
    nein >> e.zaehler("tiefhusen_hensger_price_ducats", "tmp_preis", op="set")
    m52.o2 >> plus(20, nein)
    t43 = e.text("TH43")
    m43 = e.mc("TH49", "TH50", "TH51")
    t43 >> m43
    m43.o1 >> plus(10, angebot)
    m43.o2 >> angebot
    # Bruch
    bruch = e.text("TH48")
    bruch >> e.setze("tiefhusen_hensger_hostile")
    # A, C, D
    tA = e.text("TH40")
    mA = e.mc("TH44", "TH45", "TH46")
    tA >> mA
    mA.o2 >> bruch
    mA.o3 >> plus(10, t43)
    knoten_cd = []
    for code in ("TH41", "TH42"):
        t = e.text(code)
        m = e.mc("TH45", "TH46", "TH47")
        t >> m
        m.o1 >> bruch
        m.o2 >> plus(10, t43)
        m.o3 >> t43
        knoten_cd.append(t)
    tC, tD = knoten_cd
    # erste Auswahl
    t28 = e.text("TH28")
    m28 = e.mc("TH29", "TH30", "TH31")
    m24.o1 >> plus(20, t28)
    t28 >> m28
    m28.o1 >> plus(30, tA)
    m28.o2 >> t43
    m28.o3 >> plus(-15, tC)
    t32 = e.text("TH32")
    m32 = e.mc("TH34", "TH35", "TH36")
    m24.o2 >> plus(10, t32)
    t32 >> m32
    m32.o1 >> tD
    m32.o2 >> plus(20, tA)
    m32.o3 >> t43
    t33 = e.text("TH33")
    m33 = e.mc("TH37", "TH38", "TH39")
    m24.o3 >> plus(30, t33)
    t33 >> m33
    m33.o1 >> plus(35, t43)
    m33.o2 >> plus(-10, tC)
    m33.o3 >> plus(30, tA)

    e = d.ereignis("TH10", "Hensger – Bezahlung", wo="Hensger später ansprechen (Objektcode 0x78 bzw. (28,7) wie TH9)",
                   notiz="Direkt nach „Ja“ in TH9 läuft die Bezahlung dort sofort. Später nur zwischen 20:00 und 22:00, sonst TH74.")
    st = e.start()
    w = e.wenn(C.flag("tiefhusen_hensger_met"), C.flag("tiefhusen_hensger_paid", False), C.flag("tiefhusen_hensger_hostile", False))
    st >> w
    abends = e.wenn(C.uhr("20:00", "22:00"))
    w.true >> abends
    abends.false >> e.text("TH74")
    abends.true >> hensger_bezahlung(e)

    e = d.ereignis("TH11", "Hensger – Führung zum Keller", wo="Hensger ansprechen (Objektcode 0x78 bzw. (28,7))",
                   notiz="Nur zwischen 6:00 und 9:00, sonst TH75. Keller: Dungeon 5 (Phextempel), Feld (16,27), Blick Süd; `tiefhusen_led_into_phex_temple` := 1. Abbruch fragt erneut.")
    st = e.start()
    w = e.wenn(C.flag("tiefhusen_hensger_met"), C.flag("tiefhusen_hensger_paid"), C.flag("tiefhusen_hensger_hostile", False))
    st >> w
    morgens = e.wenn(C.uhr("06:00", "09:00"))
    w.true >> morgens
    morgens.false >> e.text("TH75")
    t55 = e.text("TH55", bild=("HEADS.NVF", 124))
    m55 = e.mc("TH56", "TH57")
    morgens.true >> t55
    t55 >> m55
    # TH79 kommt im Original erst im ersten Bild des Phex-Tempels (Puffer, `tiefhusen_led_into_phex_temple` := 1: Klang 0xa5), TH11-Keller
    keller = e.text("TH58")
    e.kette(keller, e.tagebuch("GL384"), e.reise("PHEXTEMP", 16, 27, blick=2), e.setze("tiefhusen_led_into_phex_temple"))
    m55.o1 >> keller
    t59 = e.text("TH59")
    m59 = e.mc("TH60", "TH61")
    m55.o2 >> t59
    t59 >> m59
    m59.o1 >> keller
    weg = e.setze("tiefhusen_hensger_paid", False)
    m59.o2 >> weg
    e.kette(weg, e.setze("tiefhusen_drunkard_recommended_hensger", False), e.reise("TIEFHUS", 20, 28, blick=2))


    e = d.ereignis("TH11-Keller", "Allein im Phex-Tempel", wo="Merkerauslöser: `tiefhusen_led_into_phex_temple` = 1 (nach TH11, erstes Bild im Phex-Tempel)",
                   notiz="Der Bildaufbau zeigt den vorgemerkten Text TH79 mit dem Klang 0xa5 und löscht `tiefhusen_led_into_phex_temple` (G15.1 R18).")
    st = e.start()
    st.d["clock"] = {"flag": "tiefhusen_led_into_phex_temple", "op": "==", "value": 1}
    w = e.wenn(C.flag("tiefhusen_led_into_phex_temple"))
    st >> w
    e.kette(w.true, e.ton(0xA5), e.text("TH79"), e.setze("tiefhusen_led_into_phex_temple", False))


# ====================================================================== Tjolmar

# Forum D-01 (Nutzerentscheidung 12.12.2026, Variante B): Ingramoschs Tür ohne Salamanderstein
TUER_OHNE_STEIN_MERKER = "tjolmar_dwarf_without_stone_met"
TUER_ZWERG = ("Ihr klopft. Nach einer Weile hört Ihr schwere Schritte, ein Riegel wird zurückgeschoben, und ein stämmiger Zwerg "
              "mit graumeliertem Bart öffnet die Tür einen Spalt. Kühl mustert er Euch. „Ingramosch ist nicht zu sprechen. Was wollt Ihr?“")
TUER_ABGEWIESEN = ("Der Zwerg hebt eine buschige Braue. „So, so. In diesen Zeiten klopfen viele an diese Tür – Händler, Neugierige "
                   "und solche, die uns Tjolmarer für Verräter halten. Habt Ihr etwas Wichtiges zu sagen, dann kommt wieder, wenn "
                   "Ihr es auch aussprechen könnt.“ Er tritt einen Schritt vor, sodass Ihr unwillkürlich zurückweicht, nickt Euch "
                   "höflich, aber bestimmt zu und schließt die Tür. Ihr hört, wie der Riegel wieder vorgeschoben wird.")
TUER_GEIRRT = "„Das kommt vor.“ Ohne ein weiteres Wort schließt der Zwerg die Tür."
TUER_WIEDER = ("Der Zwerg öffnet erneut und seufzt, als er Euch erkennt. „Ihr schon wieder? Habt Ihr inzwischen etwas zu sagen?“ "
               "Als Ihr schweigt, schließt er kopfschüttelnd die Tür.")
TUER_TAGEBUCH = ("In Tjolmar hat uns an Ingramoschs Tür ein wortkarger Zwerg abgewiesen: Ingramosch sei nicht zu sprechen. Ohne "
                 "guten Grund lässt er niemanden herein.")


def tjolmar():
    d = Datei("stadt_tjolmar", "static", kuerzel=ORTE, prefix="tjolmar", doku=DOKU + " §10")

    e = d.ereignis("TJ1", "Ingramoschs Tür", wo="Blick auf das Feld (5,13); außerdem Blick auf (5,10) (dort zuerst Wohnhaus-Ortscode, danach trotzdem dieses Ereignis – Doppelauslösung, vermutlich Versehen)",
                   notiz="Analüs: −10 AE (Magier mit Stab ab Stufe 4 zahlen 2 weniger, AE wie Zauberkosten); Foramen: die gesamte AE. Beide öffnen die Tür nicht (reine Auskunft). "
                         "Eindringen: erster NPC-Begleiter (marschfähig, Kennung ≠ 4) verlässt die Gruppe – nur in b/c (`game_npc_farewell_pending` := 0x7f bei Kennung 3, sonst 0x63). Abbruch fragt erneut.")
    st = e.start()
    rein = e.reise("FINAL1", 28, 1, blick=0)
    e.kette(rein, e.tagebuch("GL385"), e.setze("tjolmar_vault_entered"))
    # d) Gewölbe schon betreten: sofort hinein
    schon = e.wenn(C.flag("tjolmar_vault_entered"))
    st >> schon
    schon.true >> rein
    stein = e.wenn(C.item(279))
    schon.false >> stein
    # Eindringen aus b/c: ein NPC verabschiedet sich zuvor
    npc = e.held("first", nur_npc=True, ohne_npc=["helen"])
    eindringen = npc
    npc >> e.text("TJ27", args=[npc.held]) >> e.npc("hero_leave", ref=npc) >> rein
    npc.none >> rein
    t11 = e.text("TJ11")
    m11 = e.mc("TJ12", "TJ13")
    t11 >> m11
    m11.o1 >> eindringen
    # b) erster Besuch mit Stein
    erst = e.wenn(C.flag("tjolmar_dwarf_at_ingramosch_door_talked", False))
    stein.true >> erst
    erst.false >> t11
    t0 = e.text("TJ0", bild=("HEADS.NVF", 99))
    m0 = e.mc("TJ1", "TJ2", "TJ3")
    erst.true >> e.setze("tjolmar_dwarf_at_ingramosch_door_talked") >> t0
    t0 >> m0
    m0.o1 >> e.text("TJ10") >> t11
    t4 = e.text("TJ4")
    m4 = e.mc("TJ5", "TJ6", "TJ7")
    m0.o2 >> t4
    t4 >> m4
    m4.o1 >> e.text("TJ10") >> t11
    m4.o3 >> e.text("TJ8") >> t11
    m0.o3 >> e.text("TJ9") >> t11
    # a) ohne Stein. Original: TJ14 „Auf Euer Klopfen rührt sich nichts …“, dann Aufbrechen gegen den Verschlusszauber.
    # Forum D-01 (Nutzerentscheidung 12.12.2026, fest, Variante B): Der kühle Zwerg der Steinszene öffnet, Ingramosch sei nicht
    # zu sprechen, und geleitet die Helden hinaus; danach wie im Original Aufbrechen oder gehen (Zauber gegen den Verschluss).
    zauber = e.wenn(C.klasse(7, 8, 9, 10, 11, 12))
    t11a = e.text("TJ11")
    m11a = e.mc("TJ12", "TJ13")
    t11a >> m11a
    m11a.o1 >> zauber
    vorher = e.wenn(C.flag(TUER_OHNE_STEIN_MERKER))
    stein.false >> vorher
    vorher.true >> e.text(eigen=TUER_WIEDER, bild=("HEADS.NVF", 99)) >> t11a
    t_a = e.text(eigen=TUER_ZWERG, bild=("HEADS.NVF", 99))
    m_a = e.mc("=Man hat uns viel von Ingramosch erzählt.", "=Wir wollten ihn nur kennenlernen.",
               "=Verzeihung, falsche Tür.")
    vorher.false >> e.setze(TUER_OHNE_STEIN_MERKER) >> t_a
    t_a >> m_a
    tb = e.tagebuch(eigen=TUER_TAGEBUCH)
    tb >> t11a
    m_a.o1 >> e.text(eigen=TUER_ABGEWIESEN) >> tb
    m_a.o2 >> e.text(eigen=TUER_ABGEWIESEN) >> tb
    m_a.o3 >> e.text(eigen=TUER_GEIRRT) >> tb
    zauber_frage = e.text("TJ15", "TJ16")
    zauber.false >> zauber_frage
    t17 = e.text("TJ15", "TJ17")
    m17 = e.mc("TJ18", "TJ19", "TJ20")
    zauber.true >> t17
    t17 >> m17
    for opt, kosten, folge, menge in ((m17.o1, 10, "TJ24", "-10"), (m17.o2, 2, "TJ25", "=0")):
        wer = e.text("TJ21")
        h = e.held("choose", typen=[7, 8, 9, 10, 11, 12])
        opt >> wer
        wer >> h
        genug = e.wenn(C.wert("ae", h, ">=", kosten))
        h >> genug
        genug.false >> e.text("TJ23", args=[h.held]) >> m17
        args = [h.held, f"{{hero:{h.id}:er}}"] if folge == "TJ24" else [h.held, f"{{hero:{h.id}:seine}}"]
        zahlen = e.ae("-10", ziel="ref", ref=h, zauberkosten=True) if folge == "TJ24" else e.ae("=0", ziel="ref", ref=h)
        genug.true >> e.text(folge, args=args) >> zahlen
        zahlen >> m17

    gebaeude(d, "TJ4", "Blick auf eine Gebäudefront (Objektcode 1)", [
        "(4,18): 0x81, 143, Tempel (TEMPLE 20), Firun-Tempel", "(13,15): 0x82, 144, Tempel (TEMPLE 21), Ingerimm-Tempel",
        "(6,4): 0x83, 145, Tempel (TEMPLE 22), Ifirn-Tempel", "(20,10): 0x84, 146, Tempel (TEMPLE 23), Rahja-Tempel",
        "(12,12): 0x85, 147, Herberge (INN 15), Warme Stube", "(18,5): 0x86, 148, Herberge (INN 16), Fuhrmannshof",
        "(21,16): 0x87, 149, Taverne (TAVERN 23), Bierbart", "(8,9): 0x88, 150, Taverne (TAVERN 24), Brückenwacht",
        "(20,21): 0x89, 151, Taverne (TAVERN 25), Roter Lotos", "(25,7): 0x8a, 152, Schmiede (SMITH 9), Dugobalosch",
        "(16,17): 0x8b, 153, Schmiede (SMITH 10), Halrima, Tochter der Jorma", "(13,7): 0x8c, 154, Heiler (HEALER 8), Irion",
        "(18,12): 0x8d, 155, Laden (SHOP 21), Roglom, Sohn des Radresch", "(12,9): 0x8e, 156, Laden (SHOP 22), Halina Druffin",
        "(24,13): 0x8f, 157, Laden Kräuter (SHOP 23), Ugdalf Abelmin", "(13,21)/(18,4): 0x92/0x93, 160/161, Wegweiser 12/13 (auch beim Betreten)",
        "(16,13): 0x94, 162, Lagerhaus (DEPOT 3), Zur träumenden Mumie",
        "Nicht erreichbar: SUBLOCS 158/159 (Sondergebäude, Subdatei 255), 163 (Typ 11, Markt 4). (5,13) und (5,10) führen zu TJ1."])
    return d


DATEIEN = [kvirasim, gashok, finsterkoppen, lowangen, tiefhusen, tjolmar]


# A97 (SB-6): der Zwerg, der die Gruppe verspottet; {held} = der Held mit dem höchsten Jähzorn
FK_SPOTT_AP = 15
FK_SPOTT = {
    "auftakt": "Kaum hat sich die Tür einen Spalt geöffnet, mustert Euch ein grauhaariger Zwerg mit buschigen Brauen von oben "
               "bis unten – vor allem von unten. Dann spuckt er aus. „Langbeine“, knurrt er. „Stolpert durch unsere Hallen, "
               "stoßt Euch die Köpfe an unseren Türstürzen und glaubt, die Welt gehöre Euch, nur weil Ihr sie von weiter oben "
               "seht. Und Ihr da“ – sein dicker Finger zeigt auf {held} – „Ihr seht mir aus wie jemand, der seine Axt am falschen "
               "Ende hält.“",
    "ruhig": "{held} spürt, wie {ihm} das Blut in die Wangen steigt. Die Hand zuckt zum Gürtel – und bleibt dort liegen. Ruhig "
             "erwidert {er} den Blick des Zwergs, bis der als Erster die Augen niederschlägt. Dann bricht der Alte in ein "
             "dröhnendes Lachen aus. „Ha! Nicht schlecht, Langbein. Die meisten von Euch hätten jetzt nach der Waffe gegriffen. "
             "Ihr habt mehr Zwerg in Euch, als man meinen sollte.“ Er nickt Euch anerkennend zu.",
    "wuetend": "Das ist zu viel für {held}. „Hüte deine Zunge, du Bartwisch!“, fährt {er} den Zwerg an. „Sonst stutze ich dir "
               "den Bart, bis du darüber stolperst!“ Der Alte läuft rot an, und eine Weile fliegen Worte hin und her, die in "
               "keinem Tempel ausgesprochen werden sollten. Schließlich winkt der Zwerg verächtlich ab. „Pah. Hitzköpfe, "
               "allesamt.“ Immerhin – zu den Waffen greift keiner.",
}
