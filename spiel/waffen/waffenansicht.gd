class_name Waffenansicht
extends Node3D
## Waffe und Hände vor der Kamera: Halten, Zielen, Rückstoß, Nachladen, Wechseln. Nur Bild,
## die Regeln stehen in waffenregel.gd.

signal klang(name: StringName)

## Eigener Bildwinkel der Waffe, damit sie bei jedem Sichtfeld gleich aussieht
const BILDWINKEL: float = 54.0
## Drückt die Waffe im Tiefenpuffer nach vorn, so steckt sie nie in einer Wand.
const TIEFE: float = 0.35
const SENKEN: float = 0.14
const HEBEN: float = 0.34
const BLITZDAUER: float = 0.04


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


class Stueck:
	var art: Bauart
	var wurzel: Node3D
	var teile: Dictionary[StringName, Node3D] = {}
	var ruhe: Dictionary[StringName, Transform3D] = {}
	var links: Node3D


var _stuecke: Array[Stueck] = []
var _gezeigt: int = 0
var _wechsel: float = 1.0
var _plan: Ladeplan
var _plan_k: float = 0.0
var _laden: float = 0.0
var _letzte_haltung: Transform3D = Transform3D.IDENTITY

var _zurueck: Feder = Feder.new(260.0, 24.0)
var _hoch: Feder = Feder.new(210.0, 19.0)
var _seite: Feder = Feder.new(170.0, 17.0)
var _rollen: Feder = Feder.new(190.0, 14.0)
var _traege_x: Feder = Feder.new(120.0, 15.0)
var _traege_y: Feder = Feder.new(120.0, 15.0)
var _hub: Feder = Feder.new(130.0, 15.0)
var _sprint: float = 0.0
var _anschlag: float = 0.0
var _duck: float = 0.0
var _seit_schuss: float = 9.0
var _zeit: float = 0.0
var _gier_alt: float = 0.0
var _nick_alt: float = 0.0
var _blitze: Array[Texture2D] = [
	preload("res://assets/texturen/muendungsfeuer_1.png"), preload("res://assets/texturen/muendungsfeuer_2.png"),
	preload("res://assets/texturen/muendungsfeuer_3.png"),
]

@onready var _traeger: Node3D = $Traeger
@onready var _feuer: MeshInstance3D = $Traeger/Feuer
@onready var _feuerlicht: OmniLight3D = $Traeger/Feuerlicht
@onready var _punkt: MeshInstance3D = $Traeger/Leuchtpunkt


func _ready() -> void:
	_baue(_gewehr())
	_baue(_pistole())
	for knoten: MeshInstance3D in [_feuer, _punkt]:
		_vor_die_kamera(knoten.material_override as BaseMaterial3D)
	_feuer.hide()
	_feuerlicht.hide()
	setze(0)


func _gewehr() -> Bauart:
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


func _pistole() -> Bauart:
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


func _baue(art: Bauart) -> void:
	var s: Stueck = Stueck.new()
	s.art = art
	s.wurzel = Node3D.new()
	_traeger.add_child(s.wurzel)
	var modell: Node3D = (load("res://assets/modelle/waffen/%s.glb" % art.id) as PackedScene).instantiate()
	var haende: Node3D = (load("res://assets/modelle/waffen/haende_%s.glb" % art.id) as PackedScene).instantiate()
	s.wurzel.add_child(modell)
	s.wurzel.add_child(haende)
	for knoten: Node in modell.get_child(0).get_children():
		s.teile[knoten.name] = knoten
		s.ruhe[knoten.name] = (knoten as Node3D).transform
	s.links = haende.get_node("links")
	for netz: Node in s.wurzel.find_children("*", "MeshInstance3D", true, false):
		var bild: MeshInstance3D = netz
		bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i: int in bild.mesh.get_surface_count():
			var stoff: BaseMaterial3D = bild.mesh.surface_get_material(i).duplicate()
			_vor_die_kamera(stoff)
			bild.set_surface_override_material(i, stoff)
	s.wurzel.hide()
	_stuecke.append(s)


static func _vor_die_kamera(stoff: BaseMaterial3D) -> void:
	stoff.use_fov_override = true
	stoff.fov_override = BILDWINKEL
	stoff.use_z_clip_scale = true
	stoff.z_clip_scale = TIEFE


## Zeigt diese Waffe sofort.
func setze(platz: int) -> void:
	_gezeigt = platz
	for i: int in _stuecke.size():
		_stuecke[i].wurzel.visible = i == platz
	_punkt.visible = false
	_plan = null


## Ein Schuss ist gefallen.
func schiesse(zielen: float) -> void:
	var s: Array[float] = _stuecke[_gezeigt].art.stoss
	_zurueck.tempo += s[0] * randf_range(0.9, 1.1)
	_hoch.tempo += s[1] * randf_range(0.85, 1.15)
	_seite.tempo += s[2] * randf_range(-1.0, 1.0)
	_rollen.tempo += s[3] * randf_range(-1.0, 1.0)
	_seit_schuss = 0.0
	_anschlag = maxf(_anschlag, 0.8)
	_sprint *= 0.2
	var groesse: float = _stuecke[_gezeigt].art.blitz * randf_range(0.8, 1.2) * lerpf(1.0, 0.7, zielen)
	(_feuer.material_override as StandardMaterial3D).albedo_texture = _blitze.pick_random()
	_feuer.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.0, randf() * TAU)).scaled(Vector3.ONE * groesse), _marke(&"muendung") + Vector3(0, 0, -0.03))
	_feuerlicht.position = _marke(&"muendung") + Vector3(0, 0.02, -0.12)
	_feuerlicht.light_energy = randf_range(2.2, 3.2)


## Mündung und Auswurf dort in der Welt, wo man sie durch den eigenen Bildwinkel der Waffe sieht.
func ort_in_der_welt(marke: StringName) -> Vector3:
	var kamera: Camera3D = get_parent()
	var p: Vector3 = transform * _traeger.transform * _marke(marke)
	var faktor: float = tan(deg_to_rad(kamera.fov) * 0.5) / tan(deg_to_rad(BILDWINKEL) * 0.5)
	return kamera.global_transform * Vector3(p.x * faktor, p.y * faktor, p.z)


func _marke(name: StringName) -> Vector3:
	return _stuecke[_gezeigt].ruhe[name].origin


func bild(dt: float, wer: Steuerung, anteil: float) -> void:
	var waffen: Waffenregel = wer.spieler.waffen
	var z: Bewegungszustand = wer.spieler.bewegung.zustand
	_zeit += dt
	_seit_schuss += dt
	_fuehre_wechsel(dt, waffen.platz)
	var s: Stueck = _stuecke[_gezeigt]
	var leer: bool = waffen.magazine[_gezeigt] == 0 and waffen.platz == _gezeigt
	_fuehre_nachladen(dt, s, waffen, anteil)
	_lege_traeger(dt, s, wer, z)
	_bewege_teile(s, leer)
	_feuer.visible = _seit_schuss < BLITZDAUER
	_feuerlicht.visible = _feuer.visible
	_setze_leuchtpunkt(s)


func _fuehre_wechsel(dt: float, platz: int) -> void:
	if platz != _gezeigt and _wechsel >= SENKEN:
		_wechsel = 0.0 if _wechsel >= SENKEN + HEBEN else SENKEN - clampf(_wechsel - SENKEN, 0.0, SENKEN)
		klang.emit(&"magazin_raus")
	_wechsel += dt
	if platz != _gezeigt and _wechsel >= SENKEN:
		setze(platz)


func _fuehre_nachladen(dt: float, s: Stueck, waffen: Waffenregel, anteil: float) -> void:
	var laedt: bool = waffen.laedt() and waffen.platz == _gezeigt
	if laedt:
		var takt: float = 1.0 / Engine.physics_ticks_per_second
		var k: float = clampf(1.0 - (waffen.laden_rest - anteil * takt) / waffen.laden_dauer, 0.0, 1.0)
		if _plan == null or k < _plan_k - 0.2:
			_plan = Ladeplan.new(s.art.gewehr, waffen.magazine[_gezeigt] > 0)
			_plan_k = 0.0
		var liste: Dictionary[float, StringName] = _plan.klaenge()
		for punkt: float in liste:
			if punkt > _plan_k and punkt <= k:
				klang.emit(liste[punkt])
		_plan_k = maxf(k, _plan_k)
		_letzte_haltung = _plan.haltung(_plan_k)
	else:
		_plan = null
		_plan_k = 0.0
	_laden += ((1.0 if laedt else 0.0) - _laden) * (1.0 - exp(-16.0 * dt))


func _lege_traeger(dt: float, s: Stueck, wer: Steuerung, z: Bewegungszustand) -> void:
	var ziel: float = smoothstep(0.0, 1.0, wer.sicht.zielen)
	var frei: float = 1.0 - ziel
	var ruhig: float = 1.0 - 0.9 * ziel
	var schwung: float = wer.schwung() if Einstellungen.kopfwippen else 0.0
	_anschlag = maxf(0.0, _anschlag - dt * 1.6) if _seit_schuss > 0.55 else minf(1.0, _anschlag + dt * 9.0)
	var rennt: float = wer.spieler.bewegung.anlauf_anteil() if z.sprintet else 0.0
	rennt *= (1.0 - _anschlag) * frei
	_sprint += (rennt - _sprint) * (1.0 - exp(-11.0 * dt))
	_duck += (clampf((1.8 - z.hoehe) / 0.6, 0.0, 1.0) - _duck) * (1.0 - exp(-10.0 * dt))

	# Beim Umsehen hinkt die Waffe leicht nach
	var gier: float = clampf(angle_difference(_gier_alt, wer.gier) / maxf(dt, 0.001), -7.0, 7.0)
	var nick: float = clampf((wer.nick - _nick_alt) / maxf(dt, 0.001), -5.0, 5.0)
	_gier_alt = wer.gier
	_nick_alt = wer.nick
	var ty: float = _traege_y.schritt(dt, -gier * 0.016)
	var tx: float = _traege_x.schritt(dt, -nick * 0.015)
	var hub: float = _hub.schritt(dt, 0.0 if z.am_boden else clampf(-z.tempo.y, -5.0, 5.0) * 0.004)
	var zurueck: float = _zurueck.schritt(dt)
	var hoch: float = _hoch.schritt(dt)
	var seite: float = _seite.schritt(dt)
	var rollen: float = _rollen.schritt(dt)

	var g: float = schwung * ruhig * (1.0 - 0.45 * _anschlag)
	var lauf: float = 1.0 + _sprint * 1.5
	var ph: float = wer.phase
	var atem: float = _zeit * 1.55
	var still: float = (1.0 - minf(schwung, 1.0) * 0.6) * lerpf(1.0, 0.22, ziel)
	var wechsel: float = smoothstep(0.0, 1.0, _wechsel / SENKEN) if _wechsel < SENKEN else 1.0 - smoothstep(0.0, 1.0, (_wechsel - SENKEN) / HEBEN)

	var dreh: Vector3 = Vector3(
		sin(atem) * 0.0055 * still + cos(ph * 2.0) * 0.007 * g * lauf + tx * (0.35 + 0.65 * frei) + hub * ruhig,
		sin(atem * 0.53 + 1.0) * 0.0045 * still + sin(ph) * 0.012 * g * lauf + ty * (0.35 + 0.65 * frei),
		sin(ph + 0.6) * 0.016 * g * lauf + ty * 0.9 * frei
	)
	dreh += Vector3(hoch * (1.0 - 0.62 * ziel), seite * (1.0 - 0.6 * ziel), rollen * (1.0 - 0.55 * ziel))
	dreh += Vector3(0.02, 0.045 * (1.0 - _sprint), -0.03 + _duck * 0.16) * frei
	# Sprint: Gewehr quer vor den Körper, Pistole nach oben
	dreh += Vector3(-0.34, 0.88, 0.22) * _sprint if s.art.gewehr else Vector3(0.62, 0.22, 0.1) * _sprint
	dreh += Vector3(-0.75, 0.0, 0.25) * wechsel

	var ort: Vector3 = s.art.huefte
	ort += Vector3(sin(ph) * 0.0085 * g * lauf, (0.6 - absf(cos(ph))) * 0.0095 * g * lauf, 0.0)
	ort += Vector3(ty * 0.10 - _duck * 0.03, sin(atem) * 0.0022 * still + _duck * 0.018 - tx * 0.07 + hub * 0.35, 0.0)
	ort += (Vector3(-0.075, -0.045, -0.02) if s.art.gewehr else Vector3(-0.02, -0.03, -0.02)) * _sprint
	ort += Vector3(-0.03, 0.02, 0.03) * _anschlag * frei * (1.0 if s.art.gewehr else 0.6)
	ort.y -= wechsel * 0.16

	var basis_neu: Basis = Basis.from_euler(dreh)
	if _laden > 0.001:
		basis_neu *= Basis.IDENTITY.slerp(_letzte_haltung.basis.orthonormalized(), _laden)
		ort += _letzte_haltung.origin * _laden
	# Im Visier liegt der Visierpunkt genau auf der Blickachse, auch während der Rückstoß dreht
	var im_visier: Vector3 = Vector3(0.0, 0.0, -s.art.auge) - basis_neu * s.ruhe[&"visier"].origin
	ort = ort.lerp(im_visier, ziel)
	ort += basis_neu.z * zurueck * lerpf(1.0, 0.55, ziel)
	_traeger.transform = Transform3D(basis_neu, ort)


func _bewege_teile(s: Stueck, leer: bool) -> void:
	var dauer: float = 0.09 if s.art.gewehr else 0.1
	var offen: float = sin(_seit_schuss / dauer * PI) if _seit_schuss < dauer else 0.0
	if leer and (_seit_schuss >= dauer * 0.5):
		offen = 1.0
	if _plan != null:
		offen = _plan.offen(_plan_k)
	s.teile[s.art.verschluss].position = s.ruhe[s.art.verschluss].origin + Vector3(0, 0, s.art.verschluss_weg * offen)
	s.teile[&"abzug"].rotation.x = 0.28 * (1.0 - smoothstep(0.05, 0.12, _seit_schuss))

	var hand: Transform3D = Transform3D.IDENTITY
	var weg: Transform3D = Transform3D.IDENTITY
	if _plan != null:
		weg = Ladeplan.magazinweg(_plan.magazin(_plan_k))
		var griff: Vector2 = _plan.hand(_plan_k)
		var am_magazin: Transform3D = s.art.hand_magazin
		am_magazin.origin += weg.origin
		var am_fanghebel: Transform3D = s.art.hand_fanghebel
		var vorn: Transform3D = Transform3D(Basis.IDENTITY, s.art.hand)
		var lage: Transform3D = vorn.interpolate_with(am_magazin, griff.x / maxf(1.0 - griff.y, 0.001))
		lage = lage.interpolate_with(am_fanghebel, griff.y)
		hand = lage * Transform3D(Basis.IDENTITY, -s.art.hand)
	s.links.transform = hand
	var magazin: Transform3D = s.ruhe[&"magazin"]
	s.teile[&"magazin"].transform = Transform3D(weg.basis * magazin.basis, magazin.origin + weg.origin)


## Der rote Punkt scheint weit vor der Waffe zu liegen: Er wandert auf dem Glas mit dem Auge.
func _setze_leuchtpunkt(s: Stueck) -> void:
	_punkt.visible = false
	if not s.ruhe.has(&"rotpunkt"):
		return
	var glas: Vector3 = s.ruhe[&"rotpunkt"].origin
	var auge: Vector3 = _traeger.transform.affine_inverse() * Vector3.ZERO
	if Vector2(auge.x - glas.x, auge.y - glas.y).length() < 0.0112 and auge.z > glas.z:
		_punkt.position = Vector3(auge.x, auge.y, glas.z + 0.0005)
		_punkt.visible = true
