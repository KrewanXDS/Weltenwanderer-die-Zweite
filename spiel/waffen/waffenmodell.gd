class_name Waffenmodell
extends Node3D
## Eine Waffe samt Händen: lädt die Modelle und bewegt Verschluss, Abzug, Magazin und die linke Hand.
## Die eigene Ansicht (waffenansicht.gd) und die Figur anderer Spieler (figur.gd) benutzen es gemeinsam.

const MODELL: String = "res://assets/modelle/waffen/%s.glb"
const HAENDE_ICH: String = "waffen/haende_"
const HAENDE_FIGUR: String = "figur/figurhaende_"
const STRECKUNG: float = 0.45

var nummer: int
var waffe: Waffendaten
var art: Bauart
## Bewegliche Teile und Marken. Nicht jede Waffe hat alle.
var teile: Dictionary[StringName, Node3D] = {}
## Lage der Teile in Ruhe, auch der Marken (muendung, visier, auswurf)
var ruhe: Dictionary[StringName, Transform3D] = {}
var rechts: Node3D
var links: Node3D
## Nur beim Messer ein eigenes Teil, sonst gehört er zur Hand
var aermel: Node3D

static var _szenen: Dictionary[String, PackedScene] = {}


## haende = HAENDE_ICH oder HAENDE_FIGUR
static func baue(nr: int, haende: String) -> Waffenmodell:
	var m: Waffenmodell = Waffenmodell.new()
	m.nummer = nr
	m.waffe = Waffenregel.WAFFEN[nr]
	m.art = Bauart.von(m.waffe.kennung)
	var modell: Node3D = _szene(MODELL % m.waffe.kennung).instantiate()
	var hand: Node3D = _szene("res://assets/modelle/%s%s.glb" % [haende, m.waffe.kennung]).instantiate()
	m.add_child(modell)
	m.add_child(hand)
	for knoten: Node in modell.get_child(0).get_children():
		m.teile[knoten.name] = knoten
		m.ruhe[knoten.name] = (knoten as Node3D).transform
	for knoten: Node in hand.get_children():
		m.ruhe[knoten.name] = (knoten as Node3D).transform
	m.rechts = hand.get_node("rechts")
	# Beim Messer bleibt die eigene linke Hand unten und ist nicht zu sehen
	m.links = hand.get_node_or_null("links")
	m.aermel = hand.get_node_or_null("aermel")
	return m


## Falsch, solange zu einer Waffe nur die Werte da sind, aber noch kein Modell.
static func gibt_es(nr: int) -> bool:
	return nr >= 0 and nr < Waffenregel.WAFFEN.size() and ResourceLoader.exists(MODELL % Waffenregel.WAFFEN[nr].kennung)


## Holt alle Modelle in den Speicher, damit mitten in der Runde nichts stockt.
static func lade_alle() -> void:
	for nr: int in Waffenregel.WAFFEN.size():
		if gibt_es(nr):
			_szene(MODELL % Waffenregel.WAFFEN[nr].kennung)
			for haende: String in [HAENDE_ICH, HAENDE_FIGUR]:
				_szene("res://assets/modelle/%s%s.glb" % [haende, Waffenregel.WAFFEN[nr].kennung])


static func _szene(pfad: String) -> PackedScene:
	if not _szenen.has(pfad):
		_szenen[pfad] = load(pfad)
	return _szenen[pfad]


## Ort einer Marke in der Waffe. Fehlt sie, der Ursprung.
func marke(name: StringName) -> Vector3:
	return ruhe[name].origin if ruhe.has(name) else Vector3.ZERO


## plan = null, wenn nicht nachgeladen wird. leer = kein Schuss mehr im Magazin.
func bewege_teile(plan: Ladeplan, k: float, leer: bool, seit_schuss: float) -> void:
	var offen: float = sin(seit_schuss / art.verschluss_dauer * PI) if seit_schuss < art.verschluss_dauer else 0.0
	if leer and art.faengt and seit_schuss >= art.verschluss_dauer * 0.5:
		offen = 1.0
	schiebe_verschluss(offen)
	if teile.has(&"abzug"):
		teile[&"abzug"].rotation.x = 0.28 * (1.0 - smoothstep(0.05, 0.12, seit_schuss))
	if links != null:
		links.transform = Transform3D.IDENTITY
	versetze(&"magazin", Transform3D.IDENTITY)
	if plan != null:
		plan.bewege(self, k)


## Der lose Ärmel zeigt vom Handgelenk zum Ellbogen, egal wie sich die Hand dreht. ellbogen im Raum der Waffe.
## knick = so weit biegt sich das Handgelenk höchstens
func richte_aermel(ellbogen: Vector3, knick: float) -> void:
	var gelenk: Vector3 = marke(&"gelenk")
	var arm: Vector3 = (marke(&"ellbogen") - gelenk).normalized()
	var bogen: Quaternion = Quaternion(arm, (ellbogen - gelenk).normalized())
	var weit: float = bogen.get_angle()
	var dreh: Basis = Basis(Quaternion.IDENTITY.slerp(bogen, minf(1.0, knick / maxf(weit, 0.001))))
	# Etwas gestreckt, damit das Ende des Ärmels auch im weiten Hieb außerhalb des Bildes bleibt
	var laenger: Vector3 = arm * STRECKUNG * minf(1.0, weit / knick)
	dreh = dreh * Basis(Vector3.RIGHT + laenger * arm.x, Vector3.UP + laenger * arm.y, Vector3.BACK + laenger * arm.z)
	aermel.transform = Transform3D(dreh, gelenk - dreh * gelenk)


## Neigt nur die Waffe, die Hand bleibt stehen.
func kippe_waffe(winkel: float) -> void:
	(get_child(0) as Node3D).rotation.x = winkel


## 0 = zu, 1 = ganz hinten
func schiebe_verschluss(offen: float) -> void:
	if teile.has(art.verschluss):
		teile[art.verschluss].position = ruhe[art.verschluss].origin + Vector3(0, 0, art.verschluss_weg * offen)


## Bewegt ein Teil aus seiner Ruhelage: gedreht um seinen eigenen Drehpunkt, dann verschoben.
func versetze(name: StringName, weg: Transform3D) -> void:
	if teile.has(name):
		teile[name].transform = Transform3D(weg.basis * ruhe[name].basis, ruhe[name].origin + weg.origin)


## Führt die linke Hand von ihrem Platz vorn der Reihe nach zu den Zielen: [Lage der Hand, Anteil 0 bis 1]
func fuehre_hand(ziele: Array[Array]) -> void:
	var lage: Transform3D = Transform3D(Basis.IDENTITY, art.hand)
	for ziel: Array in ziele:
		lage = lage.interpolate_with(ziel[0], ziel[1])
	links.transform = lage * Transform3D(Basis.IDENTITY, -art.hand)
