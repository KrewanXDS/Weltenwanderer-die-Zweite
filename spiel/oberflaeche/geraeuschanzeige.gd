class_name Geraeuschanzeige
extends Control
## Ring um das Fadenkreuz, der zeigt, aus welcher Richtung Geräusche kommen (src/game/soundViz.js im alten Weltenwanderer).
## Je Geräusch ein Bogen mit Zeichen: Farbe nach Art, Deckkraft nach Lautstärke, ein Pfeil, wenn es deutlich höher oder tiefer ist.

enum Art { SCHUSS, ENERGIE, SCHRITT, NACHLADEN, TUER }

const FARBEN: Dictionary[Art, Color] = {
	Art.SCHUSS: Color("e8715a"), Art.ENERGIE: Color("b996e8"), Art.SCHRITT: Color("dfe4e6"), Art.NACHLADEN: Color("8fb7d1"), Art.TUER: Color("c9a97c"),
}
## So viele Sekunden bleibt ein Zeichen.
const DAUER: Dictionary[Art, float] = {Art.SCHUSS: 1.6, Art.ENERGIE: 1.6, Art.SCHRITT: 0.9, Art.NACHLADEN: 1.4, Art.TUER: 1.8}
const RADIUS: float = 128.0
const HOECHSTENS: int = 40
## Ab so vielen Zeichen kommen leise Geräusche nicht mehr dazu.
const VIEL: int = 14
const LEISE: float = 0.35
## Mindestens so viele Meter höher oder tiefer, dann erscheint der Pfeil.
const STOCKWERK: float = 3.5
const HINWEISDAUER: float = 1.6
const SCHATTEN: Color = Color(0, 0, 0, 0.5)


class Zeichen:
	var art: Art
	var ort: Vector3
	var alter: float = 0.0
	var laut: float
	## Springt bei jedem neuen Geräusch auf 1, der Bogen wird kurz dicker.
	var puls: float = 1.0


## Quelle und Art → Zeichen. So bleiben die Schritte eines Gegners ein Zeichen.
var zeichen: Dictionary[String, Zeichen] = {}

var _kamera: Transform3D
var _hinweis: Label = Anzeigestil.wort("")
var _hinweis_rest: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hinweis.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hinweis.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hinweis.position.y += RADIUS + 32.0
	add_child(_hinweis)


## laut = 0 bis 1 am Ohr
func melde(art: Art, ort: Vector3, laut: float, quelle: String) -> void:
	if not Einstellungen.geraeuschanzeige:
		return
	var schluessel: String = "%s %d" % [quelle, art]
	var z: Zeichen = zeichen.get(schluessel)
	if z == null:
		if laut < LEISE and zeichen.size() > VIEL:
			return
		if zeichen.size() >= HOECHSTENS:
			zeichen.erase(zeichen.keys()[0])
		z = Zeichen.new()
		z.art = art
		zeichen[schluessel] = z
	z.laut = maxf(clampf(laut, 0.15, 1.0), z.laut * 0.7)
	z.ort = ort
	z.alter = 0.0
	z.puls = 1.0


func schalte_um() -> void:
	Einstellungen.setze(&"geraeuschanzeige", not Einstellungen.geraeuschanzeige)
	Einstellungen.speichere()
	_hinweis.text = "Geräusch-Anzeige %s (F2)" % ("an" if Einstellungen.geraeuschanzeige else "aus")
	_hinweis_rest = HINWEISDAUER


func bild(dt: float, kamera: Transform3D, sichtbar: bool) -> void:
	_kamera = kamera
	_hinweis_rest = maxf(0.0, _hinweis_rest - dt)
	_hinweis.modulate.a = clampf(_hinweis_rest * 3.0, 0.0, 1.0)
	if not Einstellungen.geraeuschanzeige:
		zeichen.clear()
	for schluessel: String in zeichen.keys():
		var z: Zeichen = zeichen[schluessel]
		z.alter += dt
		z.puls = maxf(0.0, z.puls - dt * 3.0)
		if z.alter > DAUER[z.art]:
			zeichen.erase(schluessel)
	visible = sichtbar
	queue_redraw()


## Winkel zur Blickrichtung in rad: 0 = vorn, positiv = rechts
static func richtung(kamera: Transform3D, ort: Vector3) -> float:
	var weg: Vector3 = ort - kamera.origin
	if Vector2(weg.x, weg.z).length() < 0.5:
		return 0.0
	var vorn: Vector3 = -kamera.basis.z
	return wrapf(atan2(weg.x, -weg.z) - atan2(vorn.x, -vorn.z), -PI, PI)


func _draw() -> void:
	if zeichen.is_empty():
		return
	var mitte: Vector2 = size * 0.5
	# Der feine Ring macht die Anzeige als Kreis lesbar.
	draw_arc(mitte, RADIUS, 0.0, TAU, 96, Color(1, 1, 1, 0.14), 1.0, true)
	var liste: Array[Zeichen] = zeichen.values()
	liste.sort_custom(func(a: Zeichen, b: Zeichen) -> bool: return a.laut < b.laut)
	for z: Zeichen in liste:
		_zeichne(z, mitte)


func _zeichne(z: Zeichen, mitte: Vector2) -> void:
	var rest: float = minf(1.0, (DAUER[z.art] - z.alter) / (DAUER[z.art] * 0.45))
	var deckt: float = maxf(0.0, rest) * (0.35 + 0.65 * z.laut)
	var farbe: Color = Color(FARBEN[z.art], deckt)
	var schatten: Color = Color(SCHATTEN, SCHATTEN.a * deckt)
	var winkel: float = richtung(_kamera, z.ort) - PI / 2.0
	var breit: float = 0.13 + 0.22 * z.laut
	var dicke: float = 1.5 + 3.0 * z.laut + z.puls * 2.0
	var aussen: Vector2 = Vector2.from_angle(winkel)
	draw_arc(mitte, RADIUS, winkel - breit, winkel + breit, 24, schatten, dicke + 2.0, true)
	draw_arc(mitte, RADIUS, winkel - breit, winkel + breit, 24, farbe, dicke, true)
	for lage: Array in [[Vector2(1, 1), schatten], [Vector2.ZERO, farbe]]:
		_zeichne_symbol(z.art, mitte + aussen * (RADIUS + 14.0) + lage[0], lage[1])
	var hoehe: float = z.ort.y - _kamera.origin.y
	var weit: float = Vector2(z.ort.x - _kamera.origin.x, z.ort.z - _kamera.origin.z).length()
	if absf(hoehe) > STOCKWERK and absf(hoehe) > weit * 0.35:
		var spitze: float = -signf(hoehe)
		var ort: Vector2 = mitte + aussen * (RADIUS - 14.0)
		draw_colored_polygon([ort + Vector2(0, 5 * spitze), ort + Vector2(5, -3 * spitze), ort + Vector2(-5, -3 * spitze)], farbe)


func _zeichne_symbol(art: Art, ort: Vector2, farbe: Color) -> void:
	match art:
		Art.SCHUSS, Art.ENERGIE:
			var stern: PackedVector2Array = []
			for i: int in 8:
				stern.append(ort + Vector2.from_angle(i * PI / 4.0) * (4.0 if i % 2 == 1 else 9.0))
			draw_colored_polygon(stern, farbe)
		Art.SCHRITT:
			for fuss: Array in [[Vector2(-3, 2), -0.2], [Vector2(3.5, -3), 0.2]]:
				draw_set_transform(ort + fuss[0], fuss[1], Vector2(2.6, 4.2))
				draw_circle(Vector2.ZERO, 1.0, farbe)
			draw_set_transform(Vector2.ZERO)
		Art.NACHLADEN:
			draw_colored_polygon([ort + Vector2(-3, -8), ort + Vector2(3, -8), ort + Vector2(5, 7), ort + Vector2(-1, 7)], farbe)
		Art.TUER:
			draw_rect(Rect2(ort - Vector2(5, 8), Vector2(10, 16)), farbe)
			draw_rect(Rect2(ort + Vector2(1.5, -1), Vector2(2, 2)), Color(0, 0, 0, 0.66 * farbe.a))
