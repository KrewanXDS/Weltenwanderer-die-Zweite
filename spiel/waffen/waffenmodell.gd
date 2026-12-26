class_name Waffenmodell
extends Node3D
## Eine Waffe samt Händen: lädt die Modelle und bewegt Verschluss, Abzug, Magazin und die linke Hand.
## Die eigene Ansicht (waffenansicht.gd) und die Figur anderer Spieler (figur.gd) benutzen es gemeinsam.

const MODELL: String = "res://assets/modelle/waffen/%s.glb"
const HAENDE_ICH: String = "waffen/haende_"
const HAENDE_FIGUR: String = "figur/figurhaende_"
const STRECKUNG: float = 0.45

const PUMPWEG: float = 0.075
## Drehung der Trommel je Schuss und ihre Dauer
const TROMMELSCHRITT: float = PI / 3.0
const TROMMELDAUER: float = 0.12
## Diese Teile bewegt nur das Nachladen. Zu Beginn jedes Bildes stehen sie in Ruhe.
const LADETEILE: Array[StringName] = [&"magazin", &"deckel", &"trommel", &"laeufe", &"hebel", &"patronen_1", &"patronen_2", &"patronen_3", &"patrone_l", &"patrone_r", &"patrone"]
## Anteil der Bewegung, in dem sich ein Kammerverschluss nur dreht
const DREHTEIL: float = 0.3
## Die rechte Hand greift so viele Sekunden vor dem Durchladen zum Verschluss und ist so lange danach zurück.
const GREIFEN: float = 0.15
## Lose Patrone in der Hand, sonst unsichtbar
const LOSE: StringName = &"patrone"

var nummer: int
var waffe: Waffendaten
var art: Bauart
## Bewegliche Teile und Marken. Nicht jede Waffe hat alle.
var teile: Dictionary[StringName, Node3D] = {}
## Lage der Teile in Ruhe, auch der Marken (muendung, visier, auswurf)
var ruhe: Dictionary[StringName, Transform3D] = {}
var rechts: Node3D
var links: Node3D
## Eigene Teile beim Messer und bei Pistolen, sonst gehören sie zur Hand: rechts, links
var aermel: Dictionary[StringName, Node3D] = {}

## Dieselbe Hand, die Finger halten eine lose Patrone. Hat nicht jede Waffe, die Figur nie.
var _links_patrone: Node3D
## Wo die linke Hand beim Nachladen zuletzt war
var _hand_zuletzt: Transform3D = Transform3D.IDENTITY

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
	for seite: StringName in [&"rechts", &"links"]:
		var stoff: Node3D = hand.get_node_or_null("aermel_" + seite)
		if stoff != null:
			m.aermel[seite] = stoff
	m._links_patrone = hand.get_node_or_null("links_patrone")
	m.greife_patrone(false)
	m.zeige(LOSE, false)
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
	var k_schuss: float = (seit_schuss - art.verschluss_nach) / art.verschluss_dauer
	if art.verschluss_nach > 0.0:
		k_schuss = smoothstep(0.0, 1.0, k_schuss)
	var offen: float = sin(k_schuss * PI) if k_schuss > 0.0 and k_schuss < 1.0 and (plan == null or art.verschluss_nach == 0.0) else 0.0
	if leer and art.faengt and k_schuss >= 0.5:
		offen = 1.0
	schiebe_verschluss(offen)
	for name: StringName in LADETEILE:
		versetze(name, Transform3D.IDENTITY)
		zeige(name, name != LOSE)
	versetze(&"pumpe", Transform3D(Basis.IDENTITY, Vector3(0, 0, PUMPWEG * offen)))
	if seit_schuss < TROMMELDAUER:
		drehe_trommel(TROMMELSCHRITT * smoothstep(0.0, TROMMELDAUER, seit_schuss))
	versetze(&"hahn", Transform3D(Basis.from_euler(Vector3(0.55 * sin(minf(seit_schuss / TROMMELDAUER, 1.0) * PI), 0, 0)), Vector3.ZERO))
	if teile.has(&"abzug"):
		teile[&"abzug"].rotation.x = 0.28 * (1.0 - smoothstep(0.05, 0.12, seit_schuss))
	if links != null:
		links.transform = mitnahme(art.hand_teil)
	var am_verschluss: float = 0.0
	if art.verschluss_dreh > 0.0 and plan == null and not leer:
		var ende: float = art.verschluss_nach + art.verschluss_dauer + GREIFEN
		am_verschluss = smoothstep(art.verschluss_nach - GREIFEN, art.verschluss_nach, seit_schuss) * (1.0 - smoothstep(ende - 0.2, ende, seit_schuss))
	fuehre_rechts(am_verschluss)
	greife_patrone(false)
	if plan != null:
		plan.bewege(self, k)
		_hand_zuletzt = links.transform


## Nach dem Nachladen kehrt die linke Hand weich zurück. anteil = wie viel davon noch fehlt, 1 bis 0
func loese_hand(anteil: float) -> void:
	if links == null:
		return
	if anteil > 0.01:
		links.transform = links.transform.interpolate_with(_hand_zuletzt, anteil)
	else:
		_hand_zuletzt = links.transform


## Der lose Ärmel hängt an der Hand dieser Seite und zeigt vom Handgelenk zum Ellbogen, egal wie sich die Hand dreht. ellbogen im Raum der Waffe.
## knick = so weit biegt sich das Handgelenk höchstens
func richte_aermel(seite: StringName, ellbogen: Vector3, knick: float) -> void:
	if not aermel.has(seite):
		return
	var hand: Transform3D = rechts.transform if seite == &"rechts" else links.transform
	ellbogen = hand.affine_inverse() * ellbogen
	var gelenk: Vector3 = marke("gelenk_" + seite)
	var arm: Vector3 = (marke("ellbogen_" + seite) - gelenk).normalized()
	var bogen: Quaternion = Quaternion(arm, (ellbogen - gelenk).normalized())
	var weit: float = bogen.get_angle()
	var dreh: Basis = Basis(Quaternion.IDENTITY.slerp(bogen, minf(1.0, knick / maxf(weit, 0.001))))
	# Etwas gestreckt, damit das Ende des Ärmels auch im weiten Hieb außerhalb des Bildes bleibt
	var laenger: Vector3 = arm * STRECKUNG * minf(1.0, weit / knick)
	dreh = dreh * Basis(Vector3.RIGHT + laenger * arm.x, Vector3.UP + laenger * arm.y, Vector3.BACK + laenger * arm.z)
	aermel[seite].transform = hand * Transform3D(dreh, gelenk - dreh * gelenk)


## Neigt nur die Waffe, die Hand bleibt stehen.
func kippe_waffe(winkel: float) -> void:
	(get_child(0) as Node3D).rotation.x = winkel


## 0 = zu, 1 = ganz hinten
func schiebe_verschluss(offen: float) -> void:
	if teile.has(art.verschluss):
		var weg: float = smoothstep(DREHTEIL, 1.0, offen) if art.verschluss_dreh > 0.0 else offen
		var dreh: Basis = Basis(Vector3.BACK, art.verschluss_dreh * smoothstep(0.0, DREHTEIL, offen))
		versetze(art.verschluss, Transform3D(dreh, Vector3(0, 0, art.verschluss_weg * weg)))


## Bewegt ein Teil aus seiner Ruhelage: gedreht um seinen eigenen Drehpunkt, dann verschoben.
func versetze(name: StringName, weg: Transform3D) -> void:
	if teile.has(name):
		teile[name].transform = Transform3D(weg.basis * ruhe[name].basis, ruhe[name].origin + weg.origin)


## Tauscht die linke Hand gegen die mit der Patrone. Vor fuehre_hand() aufrufen.
func greife_patrone(an: bool) -> void:
	if _links_patrone != null:
		_links_patrone.visible = an
		links.visible = not an


func zeige(name: StringName, an: bool) -> void:
	if teile.has(name):
		teile[name].visible = an


## Dreht die Trommel samt Patronen um ihre Achse.
func drehe_trommel(winkel: float) -> void:
	for name: StringName in [&"trommel", &"patronen_1", &"patronen_2", &"patronen_3"]:
		versetze(name, Transform3D(Basis(Vector3.BACK, winkel), Vector3.ZERO))


## Wie weit sich ein Teil gerade aus seiner Ruhelage bewegt hat. Hängt die Hand daran, macht sie dasselbe.
func mitnahme(name: StringName) -> Transform3D:
	return teile[name].transform * ruhe[name].affine_inverse() if teile.has(name) else Transform3D.IDENTITY


## Platz der linken Hand vorn an der Waffe, als Ziel für fuehre_hand()
func vorn() -> Transform3D:
	return mitnahme(art.hand_teil) * Transform3D(Basis.IDENTITY, art.hand)


## Legt die rechte Hand vom Griff an den Verschluss. Sie wandert mit dem Hebel, dreht sich aber kaum.
func fuehre_rechts(anteil: float) -> void:
	if art.verschluss_dreh <= 0.0:
		return
	var ziel: Transform3D = art.griff(&"verschluss")
	ziel.origin = mitnahme(art.verschluss) * ziel.origin
	var bogen: Vector3 = Vector3(0.03, 0.01, 0.0) * sin(anteil * PI)
	var lage: Transform3D = Transform3D(Basis.IDENTITY, art.hand_rechts).interpolate_with(ziel, anteil)
	rechts.transform = Transform3D(Basis.IDENTITY, bogen) * lage * Transform3D(Basis.IDENTITY, -art.hand_rechts)


## Führt die linke Hand von ihrem Platz vorn der Reihe nach zu den Zielen: [Lage der Hand, Anteil 0 bis 1]
func fuehre_hand(ziele: Array[Array]) -> void:
	var lage: Transform3D = vorn()
	for ziel: Array in ziele:
		lage = lage.interpolate_with(ziel[0], ziel[1])
	links.transform = lage * Transform3D(Basis.IDENTITY, -art.hand)
	if _links_patrone != null:
		_links_patrone.transform = links.transform
