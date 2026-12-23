#!/usr/bin/env python3
"""Eigene Klänge (keine Originaldaten) nach godot/assets/eigen/audio/ (Nutzerwunsch 19.12.2026).

Die Quelldateien des Nutzers (WAV, einige Ogg) liegen außerhalb des Repos; das Werkzeug sucht sie nach Dateinamen in
den angegebenen Ordnern, wandelt sie mit ffmpeg nach Ogg Vorbis, schreibt den Namen der Originaldatei in die
Metadaten (ORIGINAL_FILENAME und COMMENT) und legt sie unter sprechenden Namen ab. Danach trägt es die Klänge in den
Klangkatalog godot/audio/sounds.tres ein (vorhandene Lautstärken eigener Klänge bleiben) und schreibt die Namen der
Urheber nach godot/data/credits_sounds.json (Credits des Ports).

Die Ergebnisse liegen im Repo; das Werkzeug läuft nur, wenn neue Klänge dazukommen:

    python tools/eigene_klaenge.py <Quellordner> [<Quellordner> ...]
    python tools/eigene_klaenge.py --nur-katalog      # nur Katalog und Credits neu schreiben

Dateinamen von freesound.org beginnen mit „<Nummer>__<Urheber>__“; der Urheber kommt in die Credits.
"""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ZIEL = os.path.join(REPO, "godot", "assets", "eigen", "audio")
KATALOG = os.path.join(REPO, "godot", "audio", "sounds.tres")
CREDITS = os.path.join(REPO, "godot", "data", "credits_sounds.json")
RES = "res://assets/eigen/audio/"

# Urheber, die zusätzlich genannt werden (Nutzerwunsch 19.12.2026)
WEITERE_URHEBER = ["Benjamin Kirk"]

# Kategorie (Klangtest, erweitertes Tonmenü), Bus („SFX“ bzw. „Ambience“), Name im Katalog, Datei unter ZIEL,
# Quelldatei. Mehrere Namen dürfen auf dieselbe Datei zeigen (z. B. Stadt und Dorf).
KLAENGE = []


def _reihe(kategorie, bus, name, datei, quellen):
    for i, quelle in enumerate(quellen, 1):
        KLAENGE.append((kategorie, bus, "%s_%d" % (name, i), "%s_%d.ogg" % (datei, i), quelle))


def _einzeln(kategorie, bus, name, datei, quelle):
    KLAENGE.append((kategorie, bus, name, datei + ".ogg", quelle))


# Schritte: Straße, Gras, Dungeon, Schnee, Matsch, Schwimmen
_reihe("Schritte", "SFX", "footstep_road", "footsteps/footstep_road", [
    "OneShot_Footsteps_On_Gravel_26.ogg", "OneShot_Footsteps_On_Gravel_29.ogg", "OneShot_Footsteps_On_Gravel_30.ogg",
    "OneShot_Footsteps_On_Gravel_17.ogg"])
_reihe("Schritte", "SFX", "footstep_grass", "footsteps/footstep_grass", [
    "OneShot_Footsteps_On_Leaf_Path_0%d.ogg" % i for i in range(1, 5)])
_reihe("Schritte", "SFX", "footstep_dungeon", "footsteps/footstep_dungeon", [
    "249808__spookymodem__footsteps_dungeon%d.wav" % i for i in range(1, 5)])
_reihe("Schritte", "SFX", "footstep_snow", "footsteps/footstep_snow", [
    "614137__jrwentertainment__snow-footsteps-crunch-1-mono_step%d.wav" % i for i in range(1, 5)])
_reihe("Schritte", "SFX", "footstep_mud", "footsteps/footstep_mud", [
    "488068__bendrain__footsteps_mud_01_step%d.wav" % i for i in range(1, 5)])
_reihe("Schritte", "SFX", "footstep_swim", "footsteps/swim", [
    "530158__tbsounddesigns__pool-swimming-r-l_step%d.wav" % i for i in range(1, 5)])

# Erkundung: Gebäude betreten und verlassen, Truhe öffnen
_einzeln("Erkundung", "SFX", "explore_building_enter", "explore/door_open",
         "673462__mcdrok_the_rhythmdoc__big-medieval-door-open-and-close_open.wav")
_einzeln("Erkundung", "SFX", "explore_building_leave", "explore/door_close",
         "673462__mcdrok_the_rhythmdoc__big-medieval-door-open-and-close_close.wav")
_einzeln("Erkundung", "SFX", "explore_chest_open", "explore/chest_open", "527580__lartti__opening-and-closing-box.wav")

# Oberfläche: Klick, Tagebuch
_reihe("Oberfläche", "SFX", "ui_menu_click", "ui/menu_click", [
    "Menu3.wav", "PineBlock_8x22x100cm_FaceDropped100cmOntoMDF_BeyerdynamicTG137c_Medium_menu2.wav",
    "BeechPlank_3x27x100cm_EndDropped30cmOntoMDF_SureSM57_Close_menu1.wav"])
_einzeln("Oberfläche", "SFX", "ui_journal_open", "ui/journal_open", "393844__enviromaniac2__book_open.wav")
_einzeln("Oberfläche", "SFX", "ui_journal_close", "ui/journal_close", "862315__qubodup__close-book-1.wav")
_einzeln("Oberfläche", "SFX", "ui_page_forward", "ui/page_forward", "397548__lilmati__page-turn-01.wav")
_einzeln("Oberfläche", "SFX", "ui_page_back", "ui/page_back", "397549__lilmati__page-turn-02.wav")

# Wetter (Schleifen, Donner)
_reihe("Wetter", "Ambience", "weather_rain_heavy", "ambient/weather/rain_heavy", [
    "400988__techienanna__rain-with-thunder_rainonly.wav", "571245__titi2__heavy_rain_210511_0081.wav",
    "669487__xkeril__rain-on-roofs_cc0.wav", "378052__bajko__sfx_rain_heavy_thunder-01_bakedin.wav"])
_einzeln("Wetter", "Ambience", "weather_rain_light", "ambient/weather/rain_light", "96729__ryding__light-rain.wav")
_reihe("Wetter", "Ambience", "weather_snow_wind", "ambient/weather/snow_wind", [
    "35480__martypinso__dmp013016-heavy-snow-storm-ms.wav", "505999__dblover__howling-winter-storm-ambient-sounds.wav"])
_reihe("Wetter", "Ambience", "weather_thunder", "ambient/weather/thunder", [
    "194364__dave-welsh__thunder-clap-owb-ky-441x16.wav", "400988__techienanna__rain-with-thunder_thunderonly.wav"])
_reihe("Wetter", "Ambience", "weather_wind", "ambient/weather/wind", [
    "201898__gutek__windy-forest-without-windscreen-01_cc0.wav",
    "405140__mjeno__autumn-leaves-falling-on-forest-floor-moderate-wind-loopable_cc0.wav"])
_einzeln("Wetter", "Ambience", "weather_sunny", "ambient/weather/sunny", "474342__pborel__forest-birds3a_cc0.wav")

# Orte: Dungeons, Sumpf, Städte und Dörfer
_reihe("Umgebung", "Ambience", "ambience_swamp", "ambient/places/swamp", [
    "634711__delasunto__frogs-and-birds.wav", "798984__raluben__frog-concert.wav"])
_reihe("Umgebung", "Ambience", "ambience_dungeon_binge", "ambient/places/dungeon_binge", [
    "337526__vegapomme27__caveatmosphere.wav", "565143__blackatomproductions__cavemixa_best.wav"])
_einzeln("Umgebung", "Ambience", "ambience_dungeon_blutzinnen", "ambient/places/dungeon_blutzinnen",
         "514149__szegvari__cavefantasy20200419-091759_01.wav")
_einzeln("Umgebung", "Ambience", "ambience_dungeon_phex_temple", "ambient/places/dungeon_temple",
         "575657__szegvari__old-ghost-abandoned-house-atmo.wav")
_einzeln("Umgebung", "Ambience", "ambience_dungeon_nameless_temple", "ambient/places/dungeon_temple",
         "575657__szegvari__old-ghost-abandoned-house-atmo.wav")
_reihe("Umgebung", "Ambience", "ambience_village_day", "ambient/places/village_day", [
    "503840__felixblume__close-to-a-small-village-in-romania-light-rain-and-dogs-far-away.wav",
    "617585__thursiandreams__old-village.wav", "361034__samwd__trevi-noon.wav"])
_reihe("Umgebung", "Ambience", "ambience_village_night", "ambient/places/village_night", [
    "Clip_Crickets_In_Garden_Grass_01.ogg", "745208__patrick_corra__tawny-owl-hooting.wav"])
_einzeln("Umgebung", "Ambience", "ambience_city_day_1", "ambient/places/city_day_1",
         "578072__ramonmineiro__medieval_village_atmosphere.wav")
_einzeln("Umgebung", "Ambience", "ambience_city_day_2", "ambient/places/village_day_2",
         "617585__thursiandreams__old-village.wav")
_reihe("Umgebung", "Ambience", "ambience_wolves", "ambient/oneshots/wolves", [
    "378334__kingcornz__howling-wolves.wav", "737879__babadeda__jackals-howling-in-the-mountains.wav"])

# Gebäude
_reihe("Gebäude", "Ambience", "ambience_weapon_shop", "ambient/buildings/weapon_shop", [
    "593434__1368aa__weaponstools-taken-off-rack.wav", "797655__securesubset__metal-chain-moving.wav"])
_einzeln("Gebäude", "Ambience", "ambience_merchant", "ambient/buildings/merchant",
         "438147__craigsmith__g17-01-bank-ambience.wav")
_einzeln("Gebäude", "Ambience", "ambience_smith", "ambient/buildings/smith",
         "254371__emmaproductions__by-the-blacksmith-001.wav")
_reihe("Gebäude", "Ambience", "ambience_tavern", "ambient/buildings/tavern", [
    "212096__conleec__small_town_bar_004.wav", "326313__ivolipa__tavern_ambience_inside_laughter.wav",
    "690595__talitha5__irish-pub-ambiance.wav"])
_einzeln("Gebäude", "Ambience", "ambience_inn", "ambient/buildings/inn", "695295__brunoboselli__pirate-tavern.wav")
_einzeln("Gebäude", "Ambience", "ambience_market_stall", "ambient/buildings/market_stall",
         "455258__gis_sweden__snutt-in-small-shop-1.wav")
_einzeln("Gebäude", "Ambience", "ambience_temple", "ambient/buildings/temple",
         "331335__golovlevsound__churchambience.wav")


# Vorgabe der Lautstärke (dB) neuer Katalogeinträge (19.12.2026, nach Messung der Lautheit): Ausreißer der Umgebungs-
# geräusche auf etwa −38 LUFS, die Schritte auf Kies und Laub (nicht vorgemastert) auf die Höhe der übrigen Schritte
VORGABE_DB = {"footstep_road_%d" % i: -12.0 for i in range(1, 5)}
VORGABE_DB.update({"footstep_grass_%d" % i: -14.0 for i in range(1, 5)})
VORGABE_DB.update({"footstep_mud_1": -6.0, "explore_building_enter": 6.0, "ambience_village_night_1": -12.0,
                   "ambience_village_night_2": -12.0, "ambience_tavern_2": -10.0, "ambience_merchant": 9.0,
                   "ambience_temple": 8.0, "weather_wind_1": 10.0, "ambience_dungeon_binge_2": -6.0,
                   "weather_snow_wind_1": -6.0, "weather_thunder_1": -6.0})


def urheber(quelle):
    """Urheber einer Datei von freesound.org („<Nummer>__<Urheber>__…“), sonst None"""
    teile = quelle.split("__")
    return teile[1] if len(teile) >= 3 and teile[0].isdigit() else None


def suche(ordner):
    gefunden = {}
    for basis in ordner:
        for wurzel, _, dateien in os.walk(basis):
            for datei in dateien:
                gefunden.setdefault(datei.lower(), os.path.join(wurzel, datei))
    return gefunden


def wandeln(ffmpeg, quelle, ziel):
    os.makedirs(os.path.dirname(ziel), exist_ok=True)
    name = os.path.basename(quelle)
    subprocess.run([ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-i", quelle, "-map_metadata", "-1",
                    "-c:a", "libvorbis", "-q:a", "6", "-metadata", "ORIGINAL_FILENAME=" + name,
                    "-metadata", "COMMENT=Originaldatei: " + name, ziel], check=True)


def katalog_schreiben():
    """Eigene Klänge im Katalog ersetzen: Originalklänge (Nummer > 0) und der Würfel bleiben, die übrigen eigenen
    Einträge kommen aus KLAENGE (Lautstärke eines gleichnamigen Eintrags bleibt)"""
    text = open(KATALOG, encoding="utf-8").read()
    kopf, _, rest = text.partition("\n[sub_resource")
    bloecke = re.findall(r"\[sub_resource[^\]]*\]\n(.*?)(?=\n\[|\Z)", "[sub_resource" + rest, re.S)
    alte = []
    lautstaerke = {}
    for block in bloecke:
        werte = dict(re.findall(r'^(\w+) = (.*)$', block, re.M))
        name = werte.get("name", '""').strip('"')
        lautstaerke[name] = werte.get("volume_db", "0.0")
        if int(werte.get("id", "0")) > 0 or name == "fight_dice_throw":
            alte.append(werte)
    neue = []
    for kategorie, bus, name, datei, _ in KLAENGE:
        neue.append({"id": "0", "name": '"%s"' % name, "category": '"%s"' % kategorie,
                     "path": '"%s%s"' % (RES, datei), "volume_db": lautstaerke.get(name, str(VORGABE_DB.get(name, 0.0))), "bus": '&"%s"' % bus})
    eintraege = alte + neue
    zeilen = ['[gd_resource type="Resource" script_class="SoundLibrary" load_steps=%d format=3]' % (len(eintraege) + 3),
              "", '[ext_resource type="Script" path="res://audio/sound_library.gd" id="1_library"]',
              '[ext_resource type="Script" path="res://audio/sound_entry.gd" id="2_entry"]', ""]
    for i, werte in enumerate(eintraege):
        zeilen += ['[sub_resource type="Resource" id="s%d"]' % i, 'script = ExtResource("2_entry")']
        for schluessel in ["id", "name", "category", "path", "volume_db", "bus"]:
            if schluessel in werte:
                zeilen.append("%s = %s" % (schluessel, werte[schluessel]))
        zeilen.append("")
    zeilen += ["[resource]", 'script = ExtResource("1_library")',
               "entries = Array[ExtResource(\"2_entry\")]([%s])" % ", ".join('SubResource("s%d")' % i
                                                                             for i in range(len(eintraege))), ""]
    open(KATALOG, "w", encoding="utf-8", newline="\n").write("\n".join(zeilen))
    print("Katalog: %d Einträge, davon %d eigene aus diesem Werkzeug" % (len(eintraege), len(neue)))


def credits_schreiben():
    namen = []
    for *_, quelle in KLAENGE:
        name = urheber(quelle)
        if name and name not in namen:
            namen.append(name)
    namen = sorted(namen, key=str.lower) + WEITERE_URHEBER
    daten = {"_quelle": "Urheber der eigenen Klänge (tools/eigene_klaenge.py); erscheinen in den Credits des Ports",
             "authors": namen}
    open(CREDITS, "w", encoding="utf-8", newline="\n").write(json.dumps(daten, ensure_ascii=False, indent=1) + "\n")
    print("Credits: %d Urheber" % len(namen))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("ordner", nargs="*", help="Ordner mit den Quelldateien (rekursiv durchsucht)")
    parser.add_argument("--nur-katalog", action="store_true", help="nur Katalog und Credits schreiben")
    args = parser.parse_args()
    if not args.nur_katalog:
        ffmpeg = shutil.which("ffmpeg")
        if ffmpeg is None:
            sys.exit("ffmpeg fehlt im PATH")
        gefunden = suche(args.ordner)
        fehlt = sorted({q for *_, q in KLAENGE if q.lower() not in gefunden})
        if fehlt:
            sys.exit("Nicht gefunden:\n  " + "\n  ".join(fehlt))
        erledigt = set()
        for *_, datei, quelle in KLAENGE:
            if datei in erledigt:
                continue
            erledigt.add(datei)
            wandeln(ffmpeg, gefunden[quelle.lower()], os.path.join(ZIEL, datei))
        print("%d Dateien nach %s" % (len(erledigt), ZIEL))
    katalog_schreiben()
    credits_schreiben()


if __name__ == "__main__":
    main()
