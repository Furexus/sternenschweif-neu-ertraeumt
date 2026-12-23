"""Zufallsbegegnungen der Überlandreise (REISE_EREIGNISSE.md §1, T5.6).

Auslöser: je Routenpunkt, den die Markierung passiert, W200 = 1 und
SECTION Byte 8 = 0 (Chance 0,5 % am Start-Knoten). Auf welchen Strecken: Start-Knoten `landscapes`
(hier die eine Landschaft), `routes`/`routes_not` (Abschnittsnummern); Godot setzt danach je Strecke einen
Marker auf die Weltkarte (tools/reise_godot.py).
Landschaft → Begegnungsart: Steppe, Wald, Flussaue, Bergtal; in Sumpf, Gebirge
und auf dem Wasser keine Zufallsbegegnungen. W60 wählt ein Band, das Band die
Gegnerzahl und je Quadrant der Marschrichtung den Kampf.
Es kämpfen die ersten N Gegner der FIGHT.LST-Liste. Lücken = keine Begegnung.
Daten: tools/daten/reise.json, „zufallsbegegnungen“ (nachgerechnet).
"""

import json
import re

import gemeinsam as G
from bau import Datei, C, REISE, WURZEL

DOKU = "docs/regeln/REISE_EREIGNISSE.md §1"
_R = json.load(open(WURZEL / "tools" / "daten" / "reise.json", encoding="utf-8"))
LANDSCHAFT = {"Steppe": "steppe", "Wald": "forest", "Flussaue": "river_meadow", "Bergtal": "mountain_valley"}
QUADRANT = {"N/NO": "n", "S/SW": "s", "O/SO": "e", "W/NW": "w"}


# A121 (Nutzerwunsch 22.12.2026): Zufallsbegegnungen mit den gewöhnlichen unter den neuen Gegnern. Ein Viertel der
# Begegnungen je Landschaft kommt aus diesen Listen, der Rest wie bisher; im Sumpf, wo das Original keine kennt, jede.
# (Anteil %, Brett, Gegnerarten in der Reihenfolge ihres Erscheinens, Anzahl als Formel, Text)
ANTEIL_NEU = 25
GOBLIN, ORK = 3, 27
BAERIN, BORKENBAER, MAMMUT, MORFU, WILDSCHWEIN, AMOEBE, ACHAZ, OTTER, NASHORN = 201, 203, 52, 204, 205, 206, 207, 208, 213
NEUE = {
    "Steppe": [
        (30, 120, [OTTER] * 4, "1W3+1", "Das hohe Gras zischt. Gras zischt für gewöhnlich nicht. Haubenottern!"),
        (25, 143, [GOBLIN, WILDSCHWEIN] * 3 + [GOBLIN], "1W4+3", "Eine Horde Goblins kommt über den Hügel, und einige haben Wildschweine an Stricken dabei. Wer dort wen führt, ist nicht zu erkennen."),
        (20, 153, [NASHORN], "1", "Ein Warzennashorn hebt den Kopf aus dem Gras, erkennt Euch nicht und nimmt vorsichtshalber Anlauf."),
        (15, 143, [NASHORN] + [ORK] * 4, "1W3+2", "Trommeln! Ein Trupp Orks treibt ein Warzennashorn vor sich her, mit Kriegsbemalung und schlechter Laune. Das Nashorn, wohlgemerkt."),
        (10, 153, [MAMMUT], "1", "Die Erde bebt. Hinter der nächsten Hügelkuppe kommt ein Mammut hervor, und es hatte offenbar keinen guten Tag.")],
    "Wald": [
        (40, 108, [WILDSCHWEIN] * 4, "1W3+1", "Im Unterholz kracht es, dann bricht eine Rotte Wildschweine zwischen den Bäumen hervor."),
        (25, 147, [GOBLIN, WILDSCHWEIN] * 3 + [GOBLIN], "1W4+3", "Zwischen den Stämmen kichert es. Goblins! Und das Grunzen dazwischen stammt von ihren Wildschweinen. Meistens."),
        (20, 113, [BAERIN], "1", "Ihr steht unversehens zwischen einer Bärin und ihrem Lieblingsstrauch. Sie teilt nicht."),
        (15, 113, [BORKENBAER], "1", "Der Baumstumpf am Wegrand gähnt, steht auf und ist ein Borkenbär.")],
    "Flussaue": [
        (35, 126, [ACHAZ] * 3 + [OTTER], "1W3+1", "Aus dem Schilf treten Achaz mit erhobenen Speeren. Ihr steht offenbar auf ihrem Fischgrund, und sie haben eine sehr klare Meinung dazu."),
        (25, 121, [OTTER] * 3, "1W2+1", "Auf den warmen Ufersteinen heben sich Köpfe und spreizen die Hälse. Haubenottern!"),
        (25, 108, [WILDSCHWEIN] * 4, "1W3+1", "Am Ufer suhlt sich eine Rotte Wildschweine. Beim Baden gestört zu werden, schätzen sie nicht."),
        (15, 126, [MORFU] * 2, "1W2", "Was eben noch wie ein bemooster Findling am Ufer lag, stellt die Stacheln auf. Ein Morfu!")],
    "Bergtal": [
        (35, 124, [BORKENBAER], "1", "Der Baumstumpf am Wegrand gähnt, steht auf und ist ein Borkenbär."),
        (25, 147, [GOBLIN, WILDSCHWEIN] * 3 + [GOBLIN], "1W4+3", "Zwischen den Felsen kichert es. Goblins! Und das Grunzen dazwischen stammt von ihren Wildschweinen. Meistens."),
        (25, 120, [OTTER] * 3, "1W2+1", "Auf den sonnigen Felsplatten heben sich Köpfe und spreizen die Hälse. Haubenottern!"),
        (15, 124, [BAERIN], "1", "Ihr steht unversehens zwischen einer Bärin und ihrem Lieblingsstrauch. Sie teilt nicht.")],
    "Sumpf": [
        (35, 156, [ACHAZ] * 3 + [OTTER], "1W3+1", "Nebelschwaden ziehen über das Moor, und in den Schwaden stehen Speere. Achaz! Sie halten Euch für Wilderer."),
        (30, 156, [MORFU] * 2, "1W2", "Der bemooste Hügel vor Euch stellt die Stacheln auf. Ein Morfu!"),
        (20, 156, [OTTER] * 3, "1W2+1", "Zwischen den Binsen heben sich Köpfe und spreizen die Hälse. Haubenottern!"),
        (15, 156, [AMOEBE] * 2, "1W2", "Die Pfütze vor Euch fließt bergauf. Dann fließt sie auf Euch zu.")],
}


def neue_begegnung(e, liste):
    """Begegnung aus `NEUE`: Text, dann der Kampf mit den ersten N Gegnerarten der Liste. Liefert den Zufallsknoten."""
    z = e.zufall(*[anteil for anteil, *_ in liste])
    for i, (_, brett, arten, anzahl, text) in enumerate(liste, 1):
        k = G.gegnerkampf(e, brett, *arten)
        if anzahl != "1":
            k.d["enemy_count"] = anzahl
        z.port(f"b{i}") >> e.text(eigen=text) >> k
    return z


def sumpf(d):
    """A121 modern: im Sumpf, wo das Original keine Zufallsbegegnungen hat."""
    e = d.ereignis("Sumpf", "A121: Zufallsbegegnung: Sumpf", wo="je Routenpunkt W200 = 1, wenn SECTION Byte 8 = 0",
                   notiz="Ohne Vorbild im Original; nur mit den neuen Gegnern (Schalter A121).")
    st = e.start()
    st.d["trigger"] = {"chance": 0.5, "hidden_check": None, "fire_on": "success"}
    st.d["landscapes"] = ["swamp"]
    st.d["routes"] = []
    st.d["routes_not"] = []
    w = G.neue_tiere(e, C.welt("landscape", "swamp"))
    st >> w
    w.true >> neue_begegnung(e, NEUE["Sumpf"])


def formel(anzahl):
    """Gegnerzahl der Doku in Editor-Formelschreibweise: W4+2 → 1W4+2, |W10−W9|+2 → abs(1W10-1W9)+2,
    max(1, W(Gruppe−1)) → max(1, rnd(party_size-1))."""
    f = anzahl.replace("−", "-").replace(" ", "")
    f = f.replace("W(Gruppe-1)", "rnd(party_size-1)")
    f = re.sub(r"\|([^|]+)\|", r"abs(\1)", f)
    f = re.sub(r"(?<![0-9A-Za-z_])W(\d+)", r"1W\1", f)
    return f


def datei():
    d = Datei("reise_zufall", "overland_random", kuerzel=REISE, prefix="zufall", doku=DOKU)
    for name, baender in _R["zufallsbegegnungen"].items():
        e = d.ereignis(name, f"Zufallsbegegnung: {name}", wo="je Routenpunkt W200 = 1, wenn SECTION Byte 8 = 0",
                       notiz="Die Bänder überlappen sich im Original teilweise; die Tabelle ist nachgerechnet (letztes Band gilt). "
                             "Danach Kampfnachbereitung wie nach jedem Kampf. Die Zweig-Prozente sind W60-Anteile, auf 0,1 % gerundet.")
        st = e.start()
        st.d["trigger"] = {"chance": 0.5, "hidden_check": None, "fire_on": "success"}
        # Zuordnung zu den Strecken (Godot setzt danach die Marker auf die Weltkarte): alle Abschnitte dieser
        # Landschaft mit SECTION Byte 8 = 0; `routes`/`routes_not` leer = keine weitere Auswahl
        st.d["landscapes"] = [LANDSCHAFT[name]]
        st.d["routes"] = []
        st.d["routes_not"] = []
        land = e.wenn(C.welt("landscape", LANDSCHAFT[name]))
        st >> land
        # A121 modern: ein Viertel der Begegnungen mit den neuen Gegnern
        neu, anteil = G.neue_tiere(e), e.zufall(ANTEIL_NEU)
        land.true >> neu
        neu.true >> anteil
        anteil.port("b1") >> neue_begegnung(e, NEUE[name])
        ziele = (neu.false, anteil.port("else"))
        modern = baender_modern(name, baender)
        if modern is None:
            tabelle = begegnung(e, baender)
            for a in ziele:
                a >> tabelle
            continue
        # A111 (Abgleich mit der Bugfix-Fassung 8): in der Steppe fällt im Original jede sechste Begegnung aus (W60 6–15),
        # weil das Orkband die Räuber überdeckt; modern Räuber bei 1–5, Orks bei 6–15 (Quadrant einmal halbiert)
        regel = e.wenn(C.regel("steppe_encounter_gap"))
        for a in ziele:
            a >> regel
        regel.true >> begegnung(e, baender)
        regel.false >> begegnung(e, modern)
    sumpf(d)
    return d


def begegnung(e, baender):
    """W60 als Zufall mit Zweigen je Band (Prozent = Bandbreite / 60, gerundet auf 0,1); Rest (Lücken, z. B. Steppe
    W60 6–15 im Original): keine Begegnung. Liefert den Zufallsknoten."""
    baender = sorted((b for b in baender if b["anzahl"] and b["kaempfe"]), key=lambda b: b["von"])
    z = e.zufall(*[round((b["bis"] - b["von"] + 1) * 100 / 60, 1) for b in baender])
    for i, b in enumerate(baender, 1):
        anzahl = formel(b["anzahl"][0])
        kaempfe = {QUADRANT[q]: k["nr"] for q, k in b["kaempfe"].items()}
        if len(set(kaempfe.values())) == 1:
            z.port(f"b{i}") >> e.kampf(next(iter(kaempfe.values())), anzahl=anzahl)
            continue
        sw = e.verzweige("travel_heading")
        z.port(f"b{i}") >> sw
        for q, nr in kaempfe.items():
            sw.port(q) >> e.kampf(nr, anzahl=anzahl)
    return z


def baender_modern(name, baender):
    """Steppe ohne die Lücke (A111 modern): Räuber W4+1 bei W60 1–5 (Kämpfe des Bands 5), Orks W4+2 bei 6–15, nach
    Norden und Süden Kampf 143, nach Osten und Westen 144. Andere Landschaften: None (keine Lücke)."""
    if name != "Steppe":
        return None
    raeuber = next(b for b in baender if b["von"] == 5)
    orks = {q: {"nr": 143 if q in ("N/NO", "S/SW") else 144} for q in QUADRANT}
    rest = [b for b in baender if b["von"] > 15]
    return [dict(raeuber, von=1, bis=5), {"von": 6, "bis": 15, "anzahl": ["W4+2"], "kaempfe": orks}] + rest
