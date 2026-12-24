#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""audio_godot.py - Musik und Geräusche des Originals für Godot (G3.8, docs/formate/AUDIO.md).

Musik: Das Original spielt Musikstück n (Eintrag n in FX.DAT, 1-47 sind XMI-Dateien) als MIDI oder in
der CD-Fassung als CD-Spur. Welche Spur, steht in SONGTABL.DAT (je Stück ein Wort: Low-Byte Spur,
High-Byte CD, 0 = auf beiden CDs). Mehrere Stücke teilen sich eine Spur (Tempel und Schmiede ...).
Dieses Skript schneidet jede benutzte Spur aus den CD-Abbildern (CD/iso/*.cue/.bin, 16 Bit Stereo
44,1 kHz) und wandelt sie mit ffmpeg nach MP3:
    godot/assets/nlt/music/cd<CD>_track<NN>.mp3          (nicht im Repo)
Liegen statt der Abbilder die Spuren als OGG vor (GOG-Ausgabe, von der Einrichtung nach CD/ogg/cd<CD>/TrackNN.ogg
gelegt, gleiche Nummern und Längen), übernimmt es sie ohne Umwandlung:
    godot/assets/nlt/music/cd<CD>_track<NN>.ogg          (nicht im Repo)
Die MIDIs bindet Godot nicht ein; sie sind die Vorlage für eigene Neukompositionen.

Je Stück legt es ausserdem eine MusicTrack-Ressource an (im Repo, ohne Originaldaten; vorhandene
bleiben unverändert, damit eigene Einträge erhalten bleiben):
    godot/audio/music/dsa/<NNN>_<NAME>.tres
mit Nummer, Name, CD-Spur, MIDI-Vorlage und dem Pfad der künftigen eigenen Fassung
(res://assets/eigen/music/<NAME>.mp3).

Geräusche: Die VOC-Dateien in FX.DAT (Einträge ab 71) werden WAV mit sprechendem Namen (`GERAEUSCHE`:
Bereich und Zweck, z. B. hero_hurt_male, fight_dog_hit; was sich keinem Einsatz zuordnen liess,
heisst unknown_fxNNN):
    godot/assets/nlt/sfx/<name>.wav                     (nicht im Repo)
Dazu der Klangkatalog godot/audio/sounds.tres (SoundLibrary, im Repo): je Geräusch Nummer, Name,
Kategorie, Datei und Lautstärke, ausserdem die eigenen Klänge (Würfel, Wetter, Schritte). Ein
vorhandener Katalog bleibt unverändert (er trägt die abgestimmten Lautstärken).

    python tools/audio_godot.py
    python tools/audio_godot.py --nur sfx
"""

import argparse
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import wave
from concurrent.futures import ThreadPoolExecutor

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
sys.path.insert(0, HIER)
import nlt  # noqa: E402

import quellen  # noqa: E402

FX = str(quellen.FX_DAT)
SONGTABL = os.path.join(REPO, "extracted", "STAR", "DAT", "SONGTABL.DAT")
CUES = {1: os.path.join(REPO, "CD", "iso", "DSA2_CD1.cue"), 2: os.path.join(REPO, "CD", "iso", "DSA2_CD2.cue")}
## Musik als OGG (GOG-Ausgabe, `tools/einrichtung.py`): CD -> Spur -> Datei
OGG = os.path.join(REPO, "CD", "ogg", "cd%d", "Track%02d.ogg")
NLT = os.path.join(REPO, "godot", "assets", "nlt")
TRACKS_DIR = os.path.join(REPO, "godot", "audio", "music", "dsa")
KATALOG = os.path.join(REPO, "godot", "audio", "sounds.tres")

# Nummer in FX.DAT -> (Kategorie, Name). Herkunft: die Verwendung im Original und
# die Ereignistabellen in docs/regeln (AUDIO.md 4)
GERAEUSCHE = {
    71: ("Erkundung", "explore_money"), 72: ("Oberfläche", "ui_dialog"), 73: ("Oberfläche", "ui_click"),
    74: ("Oberfläche", "ui_goodbye"),
    75: ("Held", "hero_death_female"), 76: ("Held", "hero_death_male"),
    77: ("Ereignisse", "event_poltergeist_laugh"),
    80: ("Held", "hero_hurt_hard_female"), 81: ("Held", "hero_hurt_hard_male"),
    83: ("Kampf", "fight_animal_hit"), 85: ("Ereignisse", "event_lock_opened"),
    91: ("Ereignisse", "event_puzzle_solved"), 94: ("Held", "hero_drunk"), 96: ("Ereignisse", "event_reward"),
    97: ("Erkundung", "explore_door_open"), 98: ("Held", "hero_faint_male"), 99: ("Held", "hero_faint_female"),
    101: ("Zauber", "spell_fright"), 102: ("Kampf", "fight_big_cat_hit"), 109: ("Held", "hero_wake_male"),
    111: ("Zauber", "spell_lightning_copy"), 112: ("Ereignisse", "event_party_moved"),
    113: ("Reise", "travel_landslide"), 116: ("Erkundung", "item_whetstone"), 117: ("Kampf", "fight_monster_hit"),
    123: ("Kampf", "fight_grunt_2"), 124: ("Kampf", "fight_grunt_1"), 127: ("Kampf", "fight_dog_hit"),
    135: ("Ereignisse", "event_rumble"),
    143: ("Zauber", "spell_lightning"), 144: ("Zauber", "spell_antimagic"), 145: ("Zauber", "spell_movement"),
    146: ("Zauber", "spell_control"), 147: ("Zauber", "spell_demonology"), 148: ("Zauber", "spell_transformation"),
    149: ("Zauber", "spell_clairvoyance"), 150: ("Zauber", "spell_salander_gong"), 151: ("Zauber", "spell_default"),
    152: ("Zauber", "spell_communication"),
    159: ("Ereignisse", "event_mechanism"), 160: ("Ereignisse", "event_poltergeist_appears"),
    161: ("Reise", "travel_event_fx085"), 162: ("Erkundung", "explore_door_force"),
    163: ("Ereignisse", "event_blood_peaks_fx076"), 165: ("Ereignisse", "event_grate_falls"),
    166: ("Held", "hero_hurt_female"), 169: ("Held", "hero_hurt_male"), 170: ("Ereignisse", "event_temple_fx013"),
    171: ("Ereignisse", "event_gashok_bolt"), 172: ("Ereignisse", "event_vortex"), 173: ("Reise", "travel_thunder"),
    174: ("Reise", "travel_event_fx045"),
    175: ("Taverne", "tavern_harp_good"), 176: ("Taverne", "tavern_harp_bad"),
    177: ("Taverne", "tavern_flute_good"), 178: ("Taverne", "tavern_flute_bad"),
    179: ("Taverne", "tavern_lute_good"), 180: ("Taverne", "tavern_lute_bad"),
    105: ("Ereignisse", "event_lowangen_tunnel"),
}
# Eigene Klänge (keine Originaldaten, assets/eigen/audio/): Kategorie, Name, Pfad; die übrigen trägt
# tools/eigene_klaenge.py ein (danach dort --nur-katalog aufrufen)
EIGENE = [("Kampf", "fight_dice_throw", "res://assets/eigen/audio/dice_throw.mp3")]

SEKTOR = 2352
MP3_BITRATE = "192k"


def cue(pfad):
    """Datei und Spuren (Nummer, Typ, Startsektor) eines bin/cue-Abbilds"""
    datei, spuren = None, []
    for zeile in open(pfad, encoding="latin-1"):
        zeile = zeile.strip()
        m = re.match(r'FILE "(.+)" BINARY', zeile)
        if m:
            datei = os.path.join(os.path.dirname(pfad), m.group(1))
        m = re.match(r"TRACK (\d+) (\S+)", zeile)
        if m:
            spuren.append({"nr": int(m.group(1)), "typ": m.group(2)})
        m = re.match(r"INDEX 01 (\d+):(\d+):(\d+)", zeile)
        if m:
            mm, ss, ff = map(int, m.groups())
            spuren[-1]["start"] = (mm * 60 + ss) * 75 + ff
    return datei, spuren


def spur_pcm(cd, nr):
    datei, spuren = cue(CUES[cd])
    sektoren = os.path.getsize(datei) // SEKTOR
    for i, s in enumerate(spuren):
        if s["nr"] == nr:
            ende = spuren[i + 1]["start"] if i + 1 < len(spuren) else sektoren
            with open(datei, "rb") as f:
                f.seek(s["start"] * SEKTOR)
                return f.read((ende - s["start"]) * SEKTOR)
    raise SystemExit("Spur %d fehlt auf CD %d" % (nr, cd))


def voc_pcm(blob):
    """Creative Voice File -> (Abtastrate, 8-Bit-PCM). Blöcke 1 (Daten), 2 (Fortsetzung), 3 (Stille),
    8 (Erweiterung: Zeitkonstante); andere kommen in den Spieldaten nicht vor"""
    o = struct.unpack_from("<H", blob, 20)[0]
    rate, daten, erweitert = 11111, bytearray(), None
    while o < len(blob):
        typ = blob[o]
        if typ == 0:
            break
        laenge = blob[o + 1] | blob[o + 2] << 8 | blob[o + 3] << 16
        inhalt = blob[o + 4:o + 4 + laenge]
        if typ == 8:
            erweitert = 256000000 // (65536 - struct.unpack_from("<H", inhalt, 0)[0])
        elif typ == 1:
            rate = erweitert or 1000000 // (256 - inhalt[0])
            erweitert = None
            daten += inhalt[2:]
        elif typ == 2:
            daten += inhalt
        elif typ == 3:
            daten += b"\x80" * (struct.unpack_from("<H", inhalt, 0)[0] + 1)
        o += 4 + laenge
    return rate, bytes(daten)


def geraeusch_name(i, datei):
    return GERAEUSCHE.get(i, ("Unbekannt", "unknown_" + datei[:-4].lower()))


def export_sfx(eintraege):
    ziel = os.path.join(NLT, "sfx")
    os.makedirs(ziel, exist_ok=True)
    for alt in os.listdir(ziel):
        if alt.endswith(".wav") or alt.endswith(".wav.import"):
            os.remove(os.path.join(ziel, alt))
    n = 0
    for i, (name, _, blob) in enumerate(eintraege):
        if not name.upper().endswith(".VOC") or not blob:
            continue
        rate, pcm = voc_pcm(blob)
        with wave.open(os.path.join(ziel, geraeusch_name(i, name)[1] + ".wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(1)
            w.setframerate(rate)
            w.writeframes(pcm)
        n += 1
    print("%d Geräusche -> %s" % (n, os.path.relpath(ziel, REPO)))


def export_speech():
    """Sprache der CD-Fassung: SPEECH.DAT und SPEECHCD.DAT (aus quellen.py, gleicher Aufbau wie FX.DAT, VOC) als WAV nach
    godot/assets/nlt/speech/<name>.wav plus index.json (Eintragsnummer -> Name je Datei, die das Spiel nennt)"""
    ziel = os.path.join(NLT, "speech")
    os.makedirs(ziel, exist_ok=True)
    index = {}
    n = 0
    for datei in ("SPEECH.DAT", "SPEECHCD.DAT"):
        pfad = quellen.datei(datei)   # deutsch auf CD 1 und CD 2 byte-gleich, englisch nur eine CD
        namen = {}
        for i, (name, _, blob) in enumerate(nlt.read_container(pfad)):
            if not name.upper().endswith(".VOC") or not blob:
                continue
            rate, pcm = voc_pcm(blob)
            stamm = name[:-4].lower()
            with wave.open(os.path.join(ziel, stamm + ".wav"), "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(1)
                w.setframerate(rate)
                w.writeframes(pcm)
            namen[str(i)] = stamm
            n += 1
        index[datei[:-4].lower()] = namen
    with open(os.path.join(ziel, "index.json"), "w", encoding="utf-8") as f:
        json.dump(index, f, indent=1)
    print("%d Sprachdateien -> %s" % (n, os.path.relpath(ziel, REPO)))


def write_library(eintraege):
    """Klangkatalog godot/audio/sounds.tres, nur wenn er noch fehlt"""
    if os.path.exists(KATALOG):
        print("Klangkatalog vorhanden, unverändert: %s" % os.path.relpath(KATALOG, REPO))
        return
    zeilen = []
    for i, (name, _, blob) in enumerate(eintraege):
        if name.upper().endswith(".VOC") and blob:
            kategorie, eintrag = geraeusch_name(i, name)
            zeilen.append((i, kategorie, eintrag, "res://assets/nlt/sfx/%s.wav" % eintrag))
    zeilen += [(0, k, n, p) for k, n, p in EIGENE]
    teile = ['[gd_resource type="Resource" script_class="SoundLibrary" load_steps=%d format=3]\n' % (len(zeilen) + 3),
             '[ext_resource type="Script" path="res://audio/sound_library.gd" id="1_library"]',
             '[ext_resource type="Script" path="res://audio/sound_entry.gd" id="2_entry"]\n']
    for nr, (i, kategorie, eintrag, pfad) in enumerate(zeilen):
        teile.append('[sub_resource type="Resource" id="s%d"]\nscript = ExtResource("2_entry")\nid = %d\n'
                     'name = "%s"\ncategory = "%s"\npath = "%s"\n' % (nr, i, eintrag, kategorie, pfad))
    teile.append('[resource]\nscript = ExtResource("1_library")\nentries = Array[ExtResource("2_entry")]([%s])\n'
                 % ", ".join('SubResource("s%d")' % nr for nr in range(len(zeilen))))
    with open(KATALOG, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(teile))
    print("Klangkatalog mit %d Klängen -> %s" % (len(zeilen), os.path.relpath(KATALOG, REPO)))
    subprocess.run([sys.executable, os.path.join(REPO, "tools", "eigene_klaenge.py"), "--nur-katalog"], check=True)


def songtabl():
    """Wort je Musiknummer (Low-Byte Spur, High-Byte CD). Ohne SONGTABL.DAT (englische Fassung: sie hat keine
    CD-Musik, LOKALISIERUNG.md 5f) aus den Musikstück-Ressourcen im Repo, die einmal daraus erzeugt wurden"""
    if os.path.exists(SONGTABL):
        daten = open(SONGTABL, "rb").read()
        return [struct.unpack_from("<H", daten, 2 * i)[0] for i in range(len(daten) // 2)]
    tabelle = {}
    for name in os.listdir(TRACKS_DIR):
        if name.endswith(".tres") and name[:3].isdigit():
            text = open(os.path.join(TRACKS_DIR, name), encoding="utf-8").read()
            cd = re.search(r"^cd = (\d+)", text, re.M)
            spur = re.search(r"^cd_track = (\d+)", text, re.M)
            if cd and spur:
                tabelle[int(name[:3])] = int(cd.group(1)) << 8 | int(spur.group(1))
    return [tabelle.get(i, 0) for i in range(max(tabelle, default=-1) + 1)]


def export_music(eintraege):
    ziel = os.path.join(NLT, "music")
    os.makedirs(ziel, exist_ok=True)
    spuren = sorted({((w >> 8) or 1, w & 0xFF) for w in songtabl() if w})
    if all(os.path.exists(OGG % s) for s in spuren):
        for cd, nr in spuren:
            shutil.copyfile(OGG % (cd, nr), os.path.join(ziel, "cd%d_track%02d.ogg" % (cd, nr)))
        print("%d Spuren als OGG übernommen -> %s" % (len(spuren), os.path.relpath(ziel, REPO)))
        return
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None:
        raise SystemExit("ffmpeg fehlt im PATH (MP3-Umwandlung der CD-Spuren).")
    fehlen = sorted({cd for cd, _ in spuren if not os.path.exists(CUES[cd])})
    if fehlen:
        # z. B. die englische Fassung (spielt nur MIDI) oder Daten ohne CD-Abbilder: keine CD-Musik
        print("keine CD-Abbilder (%s) - keine CD-Musik" % ", ".join(os.path.relpath(CUES[cd], REPO) for cd in fehlen))
        return

    def umwandeln(spur):
        cd, nr = spur
        datei = os.path.join(ziel, "cd%d_track%02d.mp3" % (cd, nr))
        if os.path.exists(datei):
            return
        subprocess.run([ffmpeg, "-loglevel", "error", "-y", "-f", "s16le", "-ar", "44100", "-ac", "2", "-i", "pipe:",
                        "-b:a", MP3_BITRATE, datei], input=spur_pcm(cd, nr), check=True)

    # ein ffmpeg je Spur nutzt nur einen Kern: mehrere gleichzeitig
    with ThreadPoolExecutor(quellen.gleichzeitig()) as gruppe:
        list(gruppe.map(umwandeln, spuren))
    print("%d CD-Spuren -> %s" % (len(spuren), os.path.relpath(ziel, REPO)))


def xmi_songs(blob):
    """Zahl der Stücke einer XMI-Datei (FORM XDIR, INFO: Anzahl)"""
    i = blob.find(b"INFO")
    return struct.unpack_from("<H", blob, i + 8)[0] if i >= 0 else 1


TRES = """[gd_resource type="Resource" script_class="MusicTrack" load_steps=2 format=3]

[ext_resource type="Script" path="res://audio/music_track.gd" id="1_track"]

[resource]
script = ExtResource("1_track")
id = {id}
title = "{name}"
stream_path = "res://assets/eigen/music/{name}.mp3"
cd = {cd}
cd_track = {track}
midi = "{midi}"
midi_songs = {songs}
{variants}"""


def write_tracks(eintraege):
    os.makedirs(TRACKS_DIR, exist_ok=True)
    tabelle = songtabl()
    neu = 0
    for i, (name, _, blob) in enumerate(eintraege):
        if not name.upper().endswith(".XMI") or not blob:
            continue
        stem = name[:-4].upper()
        pfad = os.path.join(TRACKS_DIR, "%03d_%s.tres" % (i, stem))
        if os.path.exists(pfad):
            continue
        w = tabelle[i] if i < len(tabelle) else 0
        songs = xmi_songs(blob)
        # mehrere Sequenzen (STATUS, TAVERN): Plätze für die eigenen Fassungen der Sequenzen 1–7 (AUDIO.md §1)
        variants = ""
        if songs > 1:
            variants = "variant_paths = PackedStringArray(%s)\n" % ", ".join(
                '"%s"' % ("" if n == 0 else "res://assets/eigen/music/%s_%d.mp3" % (stem, n)) for n in range(songs))
        with open(pfad, "w", encoding="utf-8", newline="\n") as f:
            f.write(TRES.format(id=i, name=stem, cd=(w >> 8) if w else 0, track=w & 0xFF, midi=name.upper(),
                                songs=songs, variants=variants))
        neu += 1
    print("%d Musikstücke neu angelegt -> %s" % (neu, os.path.relpath(TRACKS_DIR, REPO)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--nur", choices=["musik", "sfx", "stuecke", "sprache"], help="nur diesen Teil")
    a = ap.parse_args()
    eintraege = list(nlt.read_container(FX))
    if a.nur in (None, "stuecke"):
        write_tracks(eintraege)
    if a.nur in (None, "sfx"):
        export_sfx(eintraege)
        write_library(eintraege)
    if a.nur in (None, "musik"):
        export_music(eintraege)
    if a.nur in (None, "sprache"):
        export_speech()


if __name__ == "__main__":
    main()
