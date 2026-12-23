#!/usr/bin/env python3
"""exe_ressourcen.py - Symbol und Versionsangaben in die exportierte Sternenschweif.exe schreiben (Nutzerwunsch 19.12.2026)

Godot setzt Symbol und Dateieigenschaften einer Windows-EXE nur mit dem Fremdprogramm rcedit. Dieses Werkzeug macht
dasselbe ohne Zusatzprogramm über die Windows-Funktionen zum Ändern von Ressourcen (BeginUpdateResource …): Es ersetzt
das Godot-Symbol durch `application/icon` und die Versionsangaben (Eigenschaften → Details im Explorer) durch die Werte
der Exportvoreinstellung (`godot/export_presets.cfg`: file_version, product_version, company_name, product_name,
file_description, copyright, trademarks). `tools/auslieferung.py` ruft es nach dem Export für beide EXE auf.

    python tools/exe_ressourcen.py build/spiel/Sternenschweif.exe [weitere.exe ...]

Nur unter Windows; die EXE darf das Spielpaket nicht eingebettet haben (`binary_format/embed_pck=false`).
"""
import configparser
import ctypes
import struct
import sys
from ctypes import wintypes
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from quellen import REPO  # noqa: E402

VOREINSTELLUNG = "Spiel ohne Originaldaten"
RT_ICON, RT_GROUP_ICON, RT_VERSION = 3, 14, 16
## Sprache der vorhandenen Ressourcen in Godots Vorlage (Englisch, USA); dieselbe, damit sie ersetzt statt ergänzt werden
SPRACHE = 1033
## Name der Symbolgruppe in Godots Vorlage
GRUPPE = "GODOT_ICON"


def voreinstellung(name=VOREINSTELLUNG):
    """Optionen der Exportvoreinstellung `name` als Wörterbuch (Werte ohne Anführungszeichen)."""
    cfg = configparser.ConfigParser(interpolation=None, strict=False)
    cfg.optionxform = str
    cfg.read(REPO / "godot" / "export_presets.cfg", encoding="utf-8")
    for abschnitt in cfg.sections():
        if abschnitt.startswith("preset.") and abschnitt.count(".") == 1 \
                and cfg[abschnitt].get("name", "").strip('"') == name:
            return {k: v.strip('"') for k, v in cfg[abschnitt + ".options"].items()}
    raise SystemExit("Exportvoreinstellung %r fehlt" % name)


def ico_lesen(pfad):
    """Bilder einer .ico-Datei: Liste (Kopf 12 Bytes ohne Lage, Bilddaten)."""
    daten = Path(pfad).read_bytes()
    _, typ, anzahl = struct.unpack_from("<HHH", daten, 0)
    if typ != 1:
        raise SystemExit("%s ist keine .ico-Datei" % pfad)
    bilder = []
    for i in range(anzahl):
        kopf = daten[6 + 16 * i: 6 + 16 * i + 16]
        groesse, lage = struct.unpack_from("<II", kopf, 8)
        bilder.append((kopf[:12], daten[lage:lage + groesse]))
    return bilder


def _block(schluessel, wert=b"", kinder=b"", text=False, wert_laenge=None):
    """Ein Block des Versionseintrags (VS_VERSIONINFO, StringFileInfo, String …), auf 4 Bytes ausgerichtet."""
    name = (schluessel + "\0").encode("utf-16-le")
    kopf_laenge = 6 + len(name)
    fuell1 = b"\0" * ((4 - kopf_laenge % 4) % 4)
    rumpf = name + fuell1 + wert
    if kinder:
        rumpf += b"\0" * ((4 - (6 + len(rumpf)) % 4) % 4) + kinder
    if wert_laenge is None:
        wert_laenge = len(wert) // 2 if text else len(wert)
    block = struct.pack("<HHH", 6 + len(rumpf), wert_laenge, 1 if text else 0) + rumpf
    return block + b"\0" * ((4 - len(block) % 4) % 4)


def _zahlen(version):
    teile = [int(t) for t in (version.split(".") + ["0"] * 4)[:4]]
    return (teile[0] << 16 | teile[1]), (teile[2] << 16 | teile[3])


def versionseintrag(werte, dateiname):
    """VS_VERSIONINFO mit festen Zahlen und den Texten der Voreinstellung (Sprache Deutsch, Unicode)."""
    datei_ms, datei_ls = _zahlen(werte.get("application/file_version", "0.0.0.0"))
    produkt_ms, produkt_ls = _zahlen(werte.get("application/product_version", "0.0.0.0"))
    fest = struct.pack("<13I", 0xFEEF04BD, 0x00010000, datei_ms, datei_ls, produkt_ms, produkt_ls, 0x3F, 0,
                       0x00040004, 1, 0, 0, 0)
    texte = {
        "CompanyName": werte.get("application/company_name", ""),
        "FileDescription": werte.get("application/file_description", ""),
        "FileVersion": werte.get("application/file_version", ""),
        "InternalName": Path(dateiname).stem,
        "LegalCopyright": werte.get("application/copyright", ""),
        "LegalTrademarks": werte.get("application/trademarks", ""),
        "OriginalFilename": Path(dateiname).name,
        "ProductName": werte.get("application/product_name", ""),
        "ProductVersion": werte.get("application/product_version", ""),
    }
    eintraege = b"".join(_block(k, (v + "\0").encode("utf-16-le"), text=True) for k, v in texte.items() if v)
    tabelle = _block("040704B0", kinder=eintraege, text=True)
    string_info = _block("StringFileInfo", kinder=tabelle, text=True)
    uebersetzung = _block("Translation", struct.pack("<HH", 0x0407, 1200))
    var_info = _block("VarFileInfo", kinder=uebersetzung, text=True)
    return _block("VS_VERSION_INFO", fest, string_info + var_info)


def schreiben(exe, bilder, version):
    kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel32.BeginUpdateResourceW.restype = wintypes.HANDLE
    kernel32.BeginUpdateResourceW.argtypes = [wintypes.LPCWSTR, wintypes.BOOL]
    kernel32.UpdateResourceW.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, wintypes.WORD,
                                         ctypes.c_void_p, wintypes.DWORD]
    kernel32.EndUpdateResourceW.argtypes = [wintypes.HANDLE, wintypes.BOOL]
    griff = kernel32.BeginUpdateResourceW(str(exe), False)
    if not griff:
        raise OSError("%s lässt sich nicht öffnen (Fehler %d)" % (exe, ctypes.get_last_error()))

    def setzen(typ, name, daten):
        puffer = ctypes.create_string_buffer(daten, len(daten)) if daten else None
        name_arg = ctypes.c_wchar_p(name) if isinstance(name, str) else ctypes.c_void_p(name)
        if not kernel32.UpdateResourceW(griff, ctypes.c_void_p(typ), name_arg, SPRACHE, puffer,
                                        len(daten) if daten else 0):
            raise OSError("Ressource %s/%s: Fehler %d" % (typ, name, ctypes.get_last_error()))

    gruppe = struct.pack("<HHH", 0, 1, len(bilder))
    for nummer, (kopf, daten) in enumerate(bilder, 1):
        setzen(RT_ICON, nummer, daten)
        gruppe += kopf + struct.pack("<H", nummer)
    setzen(RT_GROUP_ICON, GRUPPE, gruppe)
    setzen(RT_VERSION, 1, version)
    if not kernel32.EndUpdateResourceW(griff, False):
        raise OSError("%s: Schreiben fehlgeschlagen (Fehler %d)" % (exe, ctypes.get_last_error()))


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if sys.platform != "win32":
        print("nur unter Windows - übersprungen")
        return 0
    dateien = sys.argv[1:]
    if not dateien:
        print(__doc__)
        return 1
    werte = voreinstellung()
    symbol = werte.get("application/icon", "").replace("res://", "")
    bilder = ico_lesen(REPO / "godot" / symbol)
    for exe in dateien:
        schreiben(Path(exe), bilder, versionseintrag(werte, exe))
        print("%s: Symbol (%d Größen) und Version %s" % (Path(exe).name, len(bilder),
                                                         werte.get("application/file_version")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
