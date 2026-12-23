"""Wortersetzungen in allen Texten des Originals (Nutzerentscheidungen, z. B. „Alchemie“ statt „Alchimie“, PT16).

Die Tabelle steht unter "woerter" in tools/daten/textkorrekturen.json, je Sprache der Originaldaten:
{"alt": ..., "neu": ..., "grund": ...}. Anders als die einzelnen Korrekturen gilt jede Ersetzung für jede Stelle in
jedem Text (LTX, TLK, Namen und Texte der Gegenstände); Dateinamen bleiben, wie sie sind (sprachunabhängig).
"""
import json
import os

_PFAD = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "tools", "daten",
                     "textkorrekturen.json")
_cache = {}


def woerter(sprache):
    if sprache not in _cache:
        with open(_PFAD, encoding="utf-8") as f:
            tabelle = json.load(f).get("woerter", {})
        _cache[sprache] = [(w["alt"], w["neu"]) for w in tabelle.get(sprache, [])]
    return _cache[sprache]


def ersetze(text, sprache):
    for alt, neu in woerter(sprache):
        text = text.replace(alt, neu)
    return text


def ersetze_liste(liste, sprache):
    return [ersetze(t, sprache) if isinstance(t, str) else t for t in liste]
