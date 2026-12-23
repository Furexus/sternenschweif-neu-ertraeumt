"""Audiotracks aus bin/cue-CD-Images als WAV exportieren.

Aufruf: python tools/cd_audio.py CD/iso/DSA2_CD1.cue -o extracted/cd_audio/cd1
Die .bin enthaelt rohe 2352-Byte-Sektoren; Audiospuren sind 16-Bit-Stereo-PCM, 44,1 kHz.
"""
import argparse
import re
import wave
from pathlib import Path

SEKTOR = 2352


def lies_cue(pfad: Path):
    datei, spuren = None, []
    for zeile in pfad.read_text(errors="replace").splitlines():
        zeile = zeile.strip()
        if m := re.match(r'FILE "(.+)" BINARY', zeile):
            datei = pfad.parent / m.group(1)
        elif m := re.match(r"TRACK (\d+) (\S+)", zeile):
            spuren.append({"nr": int(m.group(1)), "typ": m.group(2)})
        elif m := re.match(r"INDEX 01 (\d+):(\d+):(\d+)", zeile):
            mm, ss, ff = map(int, m.groups())
            spuren[-1]["start"] = (mm * 60 + ss) * 75 + ff
    return datei, spuren


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cue", type=Path)
    ap.add_argument("-o", "--out", type=Path, required=True)
    a = ap.parse_args()
    datei, spuren = lies_cue(a.cue)
    gesamt = datei.stat().st_size // SEKTOR
    a.out.mkdir(parents=True, exist_ok=True)
    with open(datei, "rb") as f:
        for i, sp in enumerate(spuren):
            if sp["typ"] != "AUDIO":
                continue
            ende = spuren[i + 1]["start"] if i + 1 < len(spuren) else gesamt
            f.seek(sp["start"] * SEKTOR)
            daten = f.read((ende - sp["start"]) * SEKTOR)
            ziel = a.out / f"track{sp['nr']:02d}.wav"
            with wave.open(str(ziel), "wb") as w:
                w.setnchannels(2)
                w.setsampwidth(2)
                w.setframerate(44100)
                w.writeframes(daten)
            print(f"{ziel}  {len(daten) / SEKTOR / 75:.0f} s")


if __name__ == "__main__":
    main()
