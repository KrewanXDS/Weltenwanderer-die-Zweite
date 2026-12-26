class_name Neuigkeiten
extends RefCounted
## Liest die Patch Notes für das Hauptmenü. Es gibt nur eine Quelle: NEUIGKEITEN.md im Hauptordner.
## Beim Bauen legt werkzeuge/neuigkeiten.py eine Kopie mit Version und Uhrzeit ins Spiel, beim Entwickeln gilt die Quelle.

const IM_SPIEL: String = "res://neuigkeiten.md"
const QUELLE: String = "../NEUIGKEITEN.md"
const ARTEN: Array[String] = ["Neu", "Verbesserung", "Balance", "Leistung", "Fehlerbehebung"]
const MONATE: Array[String] = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]


class Update:
	var titel: String
	## "26. Dezember 2026"
	var tag: String
	## "18:26", leer solange das Update nicht veröffentlicht ist
	var uhr: String
	var version: String
	var art: String = "Verbesserung"
	var von: String = "Krewan"
	## Namen in assets/neuigkeiten oder "karten/<id>" für das Bild einer Karte
	var bilder: PackedStringArray = []
	## Je Punkt eine Zeile, **fett** wie in der Datei
	var punkte: PackedStringArray = []

	func bild(nr: int = 0) -> Texture2D:
		return load(Neuigkeiten.bildpfad(bilder[nr])) if nr < bilder.size() else null


static var _alle: Array[Update] = []


## Neueste zuerst. Gelesen wird nur einmal, die Liste ändert sich erst mit dem nächsten Update des Spiels.
static func alle() -> Array[Update]:
	if _alle.is_empty():
		var pfad: String = IM_SPIEL if FileAccess.file_exists(IM_SPIEL) else ProjectSettings.globalize_path("res://").path_join(QUELLE)
		_alle = lies(FileAccess.get_file_as_string(pfad))
	return _alle


static func lies(text: String) -> Array[Update]:
	var liste: Array[Update] = []
	for zeile: String in text.replace("\r", "").split("\n"):
		if zeile.begins_with("## "):
			var u: Update = Update.new()
			var teile: PackedStringArray = zeile.substr(3).split(": ", true, 1)
			u.titel = teile[-1]
			u.tag = _tag(teile[0]) if teile.size() > 1 else ""
			liste.append(u)
		elif liste.is_empty():
			continue
		elif zeile.begins_with("<!--"):
			_nimm_angaben(liste[-1], zeile.trim_prefix("<!--").trim_suffix("-->"))
		elif zeile.begins_with("- "):
			liste[-1].punkte.append(zeile.substr(2))
	return liste


static func bildpfad(name: String) -> String:
	return "res://%s/bild.jpg" % name if name.begins_with("karten/") else "res://assets/neuigkeiten/%s.webp" % name


## "Art: Neu · Bild: shop, awr · Version: 0.1.59 · Zeit: 26.12.2026 18:04"
static func _nimm_angaben(u: Update, text: String) -> void:
	for angabe: String in text.split("·"):
		var teile: PackedStringArray = angabe.split(":", true, 1)
		if teile.size() < 2:
			continue
		var wert: String = teile[1].strip_edges()
		match teile[0].strip_edges():
			"Art": u.art = wert
			"Von": u.von = wert
			"Version": u.version = wert
			"Bild":
				for name: String in wert.split(",", false):
					u.bilder.append(name.strip_edges())
			"Zeit":
				u.tag = _tag(wert.get_slice(" ", 0))
				u.uhr = wert.get_slice(" ", 1)


static func _tag(datum: String) -> String:
	var teile: PackedStringArray = datum.split(".")
	if teile.size() != 3 or teile[1].to_int() < 1 or teile[1].to_int() > 12:
		return datum
	return "%d. %s %s" % [teile[0].to_int(), MONATE[teile[1].to_int() - 1], teile[2]]
