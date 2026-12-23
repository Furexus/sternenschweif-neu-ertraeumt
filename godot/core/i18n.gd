class_name I18n
## Eigene Texte übersetzen (gettext, docs/LOKALISIERUNG.md §2–3), auch in statischen Funktionen und Klassen, die kein
## Node sind: `I18n.t(TEXT_…)` statt `tr(TEXT_…)`. Ohne Abhängigkeiten zu anderen Klassen des Projekts (sonst entstehen
## Ladezyklen). Originaltexte laufen über NltTexts, nicht hierüber.


## Übersetzung von `text` (msgid = deutscher Text) in die eingestellte Sprache; ohne Übersetzung der Text selbst
static func t(text: String, context := "") -> String:
	return String(TranslationServer.translate(text, context))
