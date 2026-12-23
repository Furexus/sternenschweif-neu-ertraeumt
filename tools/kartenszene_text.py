# -*- coding: utf-8 -*-
"""kartenszene_text.py - Knoten und Ressourcen in eine Kartenszene (.tscn, Textformat) einfügen.

Godot verlangt die Reihenfolge Kopfzeile, externe Ressourcen, Unterressourcen, Knoten. `einfuegen` hält sie ein:
neue `[ext_resource]`-Zeilen kommen hinter die vorhandenen, neue Unterressourcen hinter die vorhandenen, neue Knoten
ans Ende (unter `Fields`, das bei Bedarf angelegt wird). `ordnen` stellt die Reihenfolge einer Szene wieder her.
Genutzt von tools/truhen_godot.py und tools/feldobjekte_godot.py.
"""

FIELDS = '[node name="Fields" type="Node2D" parent="."]'


def _abschnitte(text):
    """[Kopfzeile, [ext_resource-Zeilen], [Unterressourcen-Blöcke], [Knoten-Blöcke]]"""
    bloecke, aktuell = [], []
    for zeile in text.split("\n"):
        if zeile.startswith("[") and aktuell:
            bloecke.append("\n".join(aktuell).rstrip("\n"))
            aktuell = []
        aktuell.append(zeile)
    if aktuell:
        bloecke.append("\n".join(aktuell).rstrip("\n"))
    kopf = bloecke[0]
    extern = [b for b in bloecke[1:] if b.startswith("[ext_resource")]
    unter = [b for b in bloecke[1:] if b.startswith("[sub_resource")]
    knoten = [b for b in bloecke[1:] if b.startswith("[node") or b.startswith("[connection") or b.startswith("[editable")]
    return kopf, extern, unter, knoten


def _zusammen(kopf, extern, unter, knoten):
    teile = [kopf, "\n".join(extern)]
    if unter:
        teile.append("\n\n".join(unter))
    teile.append("\n\n".join(knoten))
    return "\n\n".join(t for t in teile if t) + "\n"


def ordnen(text):
    return _zusammen(*_abschnitte(text))


def einfuegen(text, extern, unter, knoten):
    """Neue externe Ressourcen (Zeilen; schon vorhandene IDs werden übersprungen), Unterressourcen und Knoten
    (Textblöcke) einfügen"""
    kopf, alt_extern, alt_unter, alt_knoten = _abschnitte(text)
    ids = {e.split('id="')[1].split('"')[0] for e in alt_extern}
    for zeile in extern:
        if zeile.split('id="')[1].split('"')[0] not in ids:
            alt_extern.append(zeile)
    alt_unter += [u.rstrip("\n") for u in unter]
    if not any(b.startswith(FIELDS) for b in alt_knoten) and any('parent="Fields"' in k for k in knoten):
        alt_knoten.append(FIELDS)
    alt_knoten += [k.rstrip("\n") for k in knoten]
    return _zusammen(kopf, alt_extern, alt_unter, alt_knoten)
