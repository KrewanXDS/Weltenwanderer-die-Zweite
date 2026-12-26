class_name Waffenmodell
extends Node3D
## Eine Waffe samt Händen: lädt die Modelle und bewegt Verschluss, Abzug, Magazin und die linke Hand.
## Die eigene Ansicht (waffenansicht.gd) und die Figur anderer Spieler (figur.gd) benutzen es gemeinsam.


class Bauart:
	var id: String
	var gewehr: bool
	var huefte: Vector3
	## Abstand vom Auge zum Visier beim Zielen
	var auge: float
	## Stoß je Schuss: zurück, hoch, seitlich, rollen
	var stoss: Array[float]
	var blitz: float
	## Mitte der linken Hand und wohin sie beim Nachladen greift
	var hand: Vector3
	var hand_magazin: Transform3D
	var hand_fanghebel: Transform3D
	var verschluss: StringName
	var verschluss_weg: float


var art: Bauart
var teile: Dictionary[StringName, Node3D] = {}
## Lage der Teile in Ruhe, auch der Marken (muendung, visier, auswurf)
var ruhe: Dictionary[StringName, Transform3D] = {}
var rechts: Node3D
var links: Node3D


## ordner und vorsatz wählen die Hände: "waffen/haende_" oder "figur/figurhaende_".
static func baue(platz: int, haende: String) -> Waffenmodell:
	var m: Waffenmodell = Waffenmodell.new()
	m.art = _gewehr() if platz == 0 else _pistole()
	var modell: Node3D = (load("res://assets/modelle/waffen/%s.glb" % m.art.id) as PackedScene).instantiate()
	var hand: Node3D = (load("res://assets/modelle/%s%s.glb" % [haende, m.art.id]) as PackedScene).instantiate()
	m.add_child(modell)
	m.add_child(hand)
	for knoten: Node in modell.get_child(0).get_children():
		m.teile[knoten.name] = knoten
		m.ruhe[knoten.name] = (knoten as Node3D).transform
	for knoten: Node in hand.get_children():
		m.ruhe[knoten.name] = (knoten as Node3D).transform
	m.rechts = hand.get_node("rechts")
	m.links = hand.get_node("links")
	return m


static func _gewehr() -> Bauart:
	var a: Bauart = Bauart.new()
	a.id = "grenzer"
	a.gewehr = true
	a.huefte = Vector3(0.10, -0.165, -0.30)
	a.auge = 0.115
	a.stoss = [1.05, 1.7, 0.8, 1.4]
	a.blitz = 0.2
	a.hand = Vector3(-0.01, 0.02, -0.33)
	a.hand_magazin = Transform3D(Basis.from_euler(Vector3(0.35, 0.0, 0.0)), Vector3(-0.005, -0.10, -0.11))
	a.hand_fanghebel = Transform3D(Basis.from_euler(Vector3(0.3, -0.25, -0.75)), Vector3(-0.05, -0.012, -0.06))
	a.verschluss = &"verschluss"
	a.verschluss_weg = 0.062
	return a


static func _pistole() -> Bauart:
	var a: Bauart = Bauart.new()
	a.id = "stechling"
	a.gewehr = false
	a.huefte = Vector3(0.088, -0.128, -0.38)
	a.auge = 0.46
	a.stoss = [1.0, 4.6, 0.9, 1.6]
	a.blitz = 0.15
	a.hand = Vector3(-0.025, -0.05, -0.01)
	a.hand_magazin = Transform3D(Basis.from_euler(Vector3(-0.2, 0.2, 0.1)), Vector3(-0.02, -0.15, 0.03))
	a.hand_fanghebel = Transform3D(Basis.from_euler(Vector3(0.06, 0.05, 0.05)), a.hand + Vector3(-0.006, 0.01, 0.004))
	a.verschluss = &"schlitten"
	a.verschluss_weg = 0.038
	return a


## plan = null, wenn nicht nachgeladen wird. leer = kein Schuss mehr im Magazin.
func bewege_teile(plan: Ladeplan, k: float, leer: bool, seit_schuss: float) -> void:
	var dauer: float = 0.09 if art.gewehr else 0.1
	var offen: float = sin(seit_schuss / dauer * PI) if seit_schuss < dauer else 0.0
	if leer and seit_schuss >= dauer * 0.5:
		offen = 1.0
	if plan != null:
		offen = plan.offen(k)
	teile[art.verschluss].position = ruhe[art.verschluss].origin + Vector3(0, 0, art.verschluss_weg * offen)
	teile[&"abzug"].rotation.x = 0.28 * (1.0 - smoothstep(0.05, 0.12, seit_schuss))

	var hand: Transform3D = Transform3D.IDENTITY
	var weg: Transform3D = Transform3D.IDENTITY
	if plan != null:
		weg = Ladeplan.magazinweg(plan.magazin(k))
		var griff: Vector2 = plan.hand(k)
		var am_magazin: Transform3D = art.hand_magazin
		am_magazin.origin += weg.origin
		var vorn: Transform3D = Transform3D(Basis.IDENTITY, art.hand)
		var lage: Transform3D = vorn.interpolate_with(am_magazin, griff.x / maxf(1.0 - griff.y, 0.001))
		lage = lage.interpolate_with(art.hand_fanghebel, griff.y)
		hand = lage * Transform3D(Basis.IDENTITY, -art.hand)
	links.transform = hand
	var magazin: Transform3D = ruhe[&"magazin"]
	teile[&"magazin"].transform = Transform3D(weg.basis * magazin.basis, magazin.origin + weg.origin)
