class_name Kartenliste
extends RefCounted
## Was im Menü zur Wahl steht. Neue Karte: hier eintragen und ein Bild (16:9) in ihren Ordner legen.


class Eintrag:
	var id: String
	var anzeigename: String
	var beschreibung: String
	## Licht der Karte im Portal und im Menü. Hell genug für dunkle Schrift darauf.
	var farbe: Color
	var spielarten: Array[StringName]

	func bild() -> Texture2D:
		return load("res://karten/%s/bild.jpg" % id)


static var alle: Array[Eintrag] = [
	_eintrag("calvarienberg", "Calvarienberg", "Klosterberg über der Ahr in Ahrweiler. Kreuzgang, Kirche mit Krypta, Weinkeller und Bibliotheksturm, draußen Kreuzweg und Weinberg am Hang. Kartendaten © OpenStreetMap-Mitwirkende, Overture Maps.", Color("f4b98d"), [Spielart.TDM, Spielart.DM, Spielart.DUELL]),
	_eintrag("testhalle", "Testhalle", "Fünf Schießbahnen bis 50 Meter und ein Parcours zum Klettern.", Color("6fe0cf"), [Spielart.FREI, Spielart.DUELL]),
]


static func finde(id: String) -> Eintrag:
	for e: Eintrag in alle:
		if e.id == id:
			return e
	return null


static func _eintrag(id: String, name: String, text: String, farbe: Color, arten: Array[StringName]) -> Eintrag:
	var e: Eintrag = Eintrag.new()
	e.id = id
	e.anzeigename = name
	e.beschreibung = text
	e.farbe = farbe
	e.spielarten = arten
	return e
