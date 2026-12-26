class_name Figur
extends Node3D
## Sichtbarer Körper eines anderen Teilnehmers. Alle Bewegungen werden aus seiner Lage berechnet: Schritte
## aus dem zurückgelegten Weg, Haltung aus der Körperhöhe, Arme aus der Waffe. So passt das Bild immer zu
## dem, was der Server rechnet, und der Kopf sitzt genau dort, wo der Trefferkörper ist.

const MODELL: PackedScene = preload("res://assets/modelle/figur/figur.glb")
## So weit reicht der Handschuh hinter das Handgelenk in den Ärmel.
const BUND: float = 0.034
## So weit kommt das Schlüsselbein der Hand entgegen, in Metern
const ARMZUGABE: float = 0.05
const FALLDAUER: float = 0.75
const FEUERDAUER: float = 0.045
const WECHSELDAUER: float = 0.3
const SEITEN: Array[String] = ["r", "l"]
## Halbmesser und Höhe der Teambinde am Oberarm
const BINDE: Vector2 = Vector2(0.071, 0.075)

## Knochen der Mitte von unten nach oben
const KETTE: Array[StringName] = [&"becken", &"bauch", &"brust", &"hals", &"kopf"]

## Schrittlage in rad, ein Schrittpaar ist TAU
var schrittphase: float = 0.0
## 1 = steht locker da, die Waffe quer vor dem Körper und nach unten. Nur im Lager.
var gelassen: float = 0.0

var _skelett: Skeleton3D
var _nr: Dictionary[StringName, int] = {}
var _ruhe: Dictionary[StringName, Transform3D] = {}
## Schon einmal getragene Waffen, nach ihrer Nummer
var _waffen: Dictionary[int, Waffenmodell] = {}
var _gezeigt: Waffenmodell
var _wechsel: float = 1.0
var _waffe: Transform3D = Transform3D.IDENTITY

var _pose: Koerperpose
var _todespose: Koerperpose
var _tod: float = 0.0
var _faellt_nach_hinten: bool = false
var _sturzwaffe: Transform3D

var _gehen: float = 0.0
var _sprint: float = 0.0
var _luft: float = 0.0
var _rutsch: float = 0.0
var _zielen: float = 0.0
var _anschlag: float = 0.0
var _laden: float = 0.0
var _laden_k: float = Lage.NICHT
var _laden_folge: bool = false
var _haltung_laden: Transform3D = Transform3D.IDENTITY
var _huefte: float = 0.0
var _richtung: Vector3 = Vector3.FORWARD
var _beine_gier: float = 0.0
var _dreht: float = 0.0
var _seit_schuss: float = 9.0
## Laufende Bewegung des Messers, siehe Messerbahn
var _bahn: int = 0
var _seit_hieb: float = 9.0
var _zeit: float = randf() * 10.0
var _neu: bool = true
var _binden: Array[MeshInstance3D] = []

@onready var _feuer: MeshInstance3D = $Feuer
@onready var _licht: OmniLight3D = $Feuerlicht


func _ready() -> void:
	var modell: Node3D = MODELL.instantiate()
	add_child(modell)
	_skelett = modell.find_children("*", "Skeleton3D", true, false)[0]
	for i: int in _skelett.get_bone_count():
		_nr[_skelett.get_bone_name(i)] = i
		_ruhe[_skelett.get_bone_name(i)] = _skelett.get_bone_global_rest(i)
	_feuer.hide()
	_licht.hide()


## Farbige Binden um die Oberarme. Durchsichtig = keine.
func trage_binde(farbe: Color) -> void:
	if _binden.is_empty():
		if farbe.a == 0.0:
			return
		for seite: String in SEITEN:
			_binden.append(_baue_binde(seite))
	for binde: MeshInstance3D in _binden:
		binde.visible = farbe.a > 0.0
		(binde.material_override as StandardMaterial3D).albedo_color = farbe
		(binde.material_override as StandardMaterial3D).emission = farbe


func _baue_binde(seite: String) -> MeshInstance3D:
	var arm: StringName = StringName("oberarm_" + seite)
	var halter: BoneAttachment3D = BoneAttachment3D.new()
	halter.bone_name = arm
	_skelett.add_child(halter)
	var binde: MeshInstance3D = MeshInstance3D.new()
	var form: CylinderMesh = CylinderMesh.new()
	form.top_radius = BINDE.x
	form.bottom_radius = BINDE.x
	form.height = BINDE.y
	form.cap_top = false
	form.cap_bottom = false
	form.radial_segments = 20
	form.rings = 1
	binde.mesh = form
	var stoff: StandardMaterial3D = StandardMaterial3D.new()
	stoff.roughness = 0.85
	stoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Etwas eigenes Licht, damit man sie auch in dunklen Gängen erkennt
	stoff.emission_enabled = true
	stoff.emission_energy_multiplier = 0.08
	binde.material_override = stoff
	# Der Oberarm reicht von der Schulter zum Ellbogen, die Binde sitzt in seiner oberen Hälfte
	var schulter: Vector3 = _ruhe[arm].origin
	var weg: Vector3 = _ruhe[StringName("unterarm_" + seite)].origin - schulter
	var hoch: Vector3 = weg.normalized()
	var quer: Vector3 = hoch.cross(Vector3.FORWARD).normalized()
	binde.transform = _ruhe[arm].affine_inverse() * Transform3D(Basis(quer, hoch, quer.cross(hoch)), schulter + weg * 0.45)
	halter.add_child(binde)
	return binde


## Ein Schuss dieses Spielers ist zu sehen.
func schiesse() -> void:
	_seit_schuss = 0.0
	_anschlag = 1.0
	var groesse: float = _gezeigt.art.blitz * randf_range(1.2, 1.7)
	_feuer.scale = Vector3.ONE * groesse
	_feuer.rotation.z = randf() * TAU


## Das Messer dieses Spielers holt aus. bahn = HIEB_1, HIEB_2 oder STICH
func schlage(bahn: int) -> void:
	_bahn = bahn
	_seit_hieb = 0.0


## von = Ort des Schützen in der Welt. Danach fällt die Figur, statt nur zu verschwinden.
func falle(von: Vector3) -> void:
	_faellt_nach_hinten = to_local(von).z < 0.0


func bauart() -> Bauart:
	return _gezeigt.art


## Mündung in der Welt
func muendung() -> Vector3:
	return global_transform * _waffe * _gezeigt.marke(&"muendung")


func kopf_in_der_welt() -> Vector3:
	return _skelett.global_transform * _skelett.get_bone_global_pose(_nr[&"kopf"]) * _skelett.get_bone_global_rest(_nr[&"kopf"]).affine_inverse() * Koerperpose.KOPFMITTE


## Abstand zwischen Ärmel und Hand in Metern. Für Tests.
func luecke(seite: String) -> float:
	var arm: Transform3D = _skelett.get_bone_global_pose(_nr[StringName("unterarm_" + seite)])
	var ende: Vector3 = arm * _ruhe[StringName("unterarm_" + seite)].affine_inverse() * Koerperpose.HANDGELENK[seite]
	return ende.distance_to(_handgelenk(seite).origin)


func bild(dt: float, lage: Lage) -> void:
	_zeit += dt
	_seit_schuss += dt
	_seit_hieb += dt
	global_transform = Transform3D(Basis(Vector3.UP, lage.gier), lage.ort)
	var lebt: bool = lage.hat(Lage.Merkmal.LEBT)
	_nimm(lage.waffe)
	if lebt:
		_tod = 0.0
		_todespose = null
		_fuehre_werte(dt, lage)
		_pose = _baue_pose(lage)
	else:
		_stirb(dt)
	_fuehre_waffe(dt, lage)
	_zeichne(_pose)
	_feuer.visible = _seit_schuss < FEUERDAUER and lebt
	_licht.visible = _feuer.visible
	if _feuer.visible:
		_feuer.position = _waffe * (_gezeigt.marke(&"muendung") + Vector3(0, 0, -0.06))
		_licht.position = _feuer.position
	_neu = false


# ---------- Weiche Übergänge ----------
func _fuehre_werte(dt: float, lage: Lage) -> void:
	var tempo: Vector3 = Basis(Vector3.UP, -lage.gier) * Vector3(lage.tempo.x, 0.0, lage.tempo.z)
	var v: float = tempo.length()
	var am_boden: bool = lage.hat(Lage.Merkmal.AM_BODEN) and not lage.hat(Lage.Merkmal.KLETTERT)
	var rutscht: bool = lage.hat(Lage.Merkmal.RUTSCHT)
	_gehen = _folge(_gehen, clampf(v / 1.2, 0.0, 1.0) if am_boden and not rutscht else 0.0, 12.0, dt)
	_sprint = _folge(_sprint, clampf((v - 5.2) / 2.0, 0.0, 1.0) if lage.hat(Lage.Merkmal.SPRINTET) else 0.0, 9.0, dt)
	_luft = _folge(_luft, 0.0 if am_boden else 1.0, 11.0, dt)
	_rutsch = _folge(_rutsch, 1.0 if rutscht else 0.0, 12.0, dt)
	_zielen = _folge(_zielen, 1.0 if lage.hat(Lage.Merkmal.ZIELT) else 0.0, 14.0, dt)
	_anschlag = maxf(0.0, _anschlag - dt * 1.2) if _seit_schuss > 0.6 else 1.0
	_laden = _folge(_laden, 1.0 if lage.laden >= 0.0 else 0.0, 14.0, dt)

	if v > 0.3:
		var neu: Vector3 = tempo / v
		_richtung = neu if _neu or _gehen < 0.2 else _richtung.slerp(neu, 1.0 - exp(-12.0 * dt)).normalized() if _richtung.dot(neu) > -0.95 else neu
	schrittphase = fposmod(schrittphase + v * dt / Koerperpose.schrittpaar(lage.hoehe, v) * TAU, TAU) if am_boden and not rutscht else schrittphase

	# Die Hüfte dreht sich in Laufrichtung, rückwärts entsprechend gespiegelt
	var quer: float = atan2(-_richtung.x, -_richtung.z)
	if absf(quer) > PI * 0.5 + 0.1:
		quer = wrapf(quer + PI, -PI, PI)
	var ziel: float = clampf(quer * 0.65, -0.9, 0.9) if v > 0.3 and am_boden else 0.0
	_huefte = _folge(_huefte, ziel, 9.0, dt)
	_drehe_beine(dt, lage, v)


## Im Stand bleiben die Füße stehen, bis der Blick weit genug weg ist. Dann treten sie nach.
func _drehe_beine(dt: float, lage: Lage, v: float) -> void:
	var weit: float = angle_difference(_beine_gier, lage.gier)
	if _neu or absf(weit) > 1.4:
		_beine_gier = lage.gier - (0.0 if _neu else signf(weit) * 1.2)
		weit = angle_difference(_beine_gier, lage.gier)
	if v > 0.4 or not lage.hat(Lage.Merkmal.AM_BODEN) or lage.hoehe < 1.0:
		_beine_gier = lerp_angle(_beine_gier, lage.gier, 1.0 - exp(-14.0 * dt))
		_dreht = 0.0
		return
	if _dreht <= 0.0 and absf(weit) > 0.65:
		_dreht = 1.0
	if _dreht > 0.0:
		_dreht = maxf(0.0, _dreht - dt / 0.32)
		_beine_gier = lerp_angle(_beine_gier, lage.gier, 1.0 - exp(-11.0 * dt))


static func _folge(ist: float, soll: float, tempo: float, dt: float) -> float:
	return soll + (ist - soll) * exp(-tempo * dt)


# ---------- Haltung ----------
func _baue_pose(lage: Lage) -> Koerperpose:
	var beine: float = angle_difference(lage.gier, _beine_gier)
	var duck: float = clampf((1.8 - lage.hoehe) / 0.6, 0.0, 1.0)
	var liegt: float = clampf((1.2 - lage.hoehe) / 0.6, 0.0, 1.0) * (1.0 - _rutsch)
	var gewehr: float = 1.0 if _gezeigt.art.gewehr else 0.35
	var p: Koerperpose = Koerperpose.aufrecht(lage.hoehe, duck, lage.nick, beine + _huefte, gewehr * (1.0 - 0.6 * _sprint))
	if _dreht > 0.0:
		p.tritt_nach(_dreht)
	p.atme(sin(_zeit * 1.6) * 0.004 * (1.0 - _gehen))
	if _gehen > 0.001:
		p.mische(Koerperpose.laufend(p, schrittphase, _richtung, Vector2(lage.tempo.x, lage.tempo.z).length(), duck, beine + _huefte), _gehen)
	if _luft > 0.001:
		p.mische(Koerperpose.in_der_luft(p, clampf(lage.tempo.y / 6.0, -1.0, 1.0)), _luft)
	if liegt > 0.001:
		var weit: float = Vector2(lage.tempo.x, lage.tempo.z).length()
		p.mische(Koerperpose.liegend(lage.nick, schrittphase, clampf(weit, 0.0, 1.0)), smoothstep(0.0, 1.0, liegt))
	if _rutsch > 0.001:
		p.mische(Koerperpose.rutschend(lage.hoehe, lage.nick), _rutsch)
	return p


func _stirb(dt: float) -> void:
	if _todespose == null:
		_todespose = _pose if _pose != null else Koerperpose.aufrecht(1.8, 0.0, 0.0, 0.0, 1.0)
		_sturzwaffe = _waffe
		# Wer erst jetzt dazukommt, sieht den Gefallenen schon liegen
		_tod = 1.0 if _neu else 0.0
	_tod = minf(1.0, _tod + dt / FALLDAUER)
	_pose = _todespose.kopie()
	_pose.mische(Koerperpose.zusammensackend(_faellt_nach_hinten), smoothstep(0.0, 0.45, _tod))
	_pose.mische(Koerperpose.gefallen(_faellt_nach_hinten), pow(smoothstep(0.1, 1.0, _tod), 1.6))


# ---------- Waffe ----------
func _nimm(nr: int) -> void:
	if _gezeigt != null and (nr == _gezeigt.nummer or not Waffenmodell.gibt_es(nr)):
		return
	if not _waffen.has(nr):
		_waffen[nr] = Waffenmodell.baue(nr, Waffenmodell.HAENDE_FIGUR)
		add_child(_waffen[nr])
	if _gezeigt != null:
		_gezeigt.hide()
	_gezeigt = _waffen[nr]
	_gezeigt.show()
	_wechsel = 1.0 if _neu else 0.0


func _fuehre_waffe(dt: float, lage: Lage) -> void:
	_wechsel = minf(1.0, _wechsel + dt / WECHSELDAUER)
	var w: Waffenmodell = _gezeigt
	var plan: Ladeplan = null
	if lage.laden >= 0.0:
		plan = Ladeplan.fuer(w.waffe, lage.hat(Lage.Merkmal.PATRONEN))
		# Fängt es von vorn an, ohne aufzuhören, kommt die nächste einzelne Patrone
		_laden_folge = _laden_k >= 0.0 and (_laden_folge or lage.laden < _laden_k - 0.2)
		plan.folge = _laden_folge
		_haltung_laden = plan.haltung(lage.laden)
	_laden_k = lage.laden
	w.bewege_teile(plan, lage.laden, not lage.hat(Lage.Merkmal.PATRONEN), _seit_schuss)
	if plan == null:
		w.loese_hand(_laden)
	if lage.hat(Lage.Merkmal.LEBT):
		_waffe = _messerlage(w, lage) if w.waffe.ist_nahkampf() else _waffenlage(w, lage)
	else:
		var boden: Transform3D = Koerperpose.waffe_am_boden(_faellt_nach_hinten)
		_waffe = _sturzwaffe.interpolate_with(boden, pow(smoothstep(0.0, 0.8, _tod), 1.5))
	w.transform = _waffe
	for seite: String in SEITEN:
		var hand: Node3D = w.rechts if seite == "r" else w.links
		var gelenk: Transform3D = w.ruhe[&"gelenk_rechts" if seite == "r" else &"gelenk_links"]
		if _tod > 0.0:
			var am_griff: Transform3D = _sturzwaffe * gelenk
			var schlaff: Transform3D = Koerperpose.hand_am_boden(seite, _faellt_nach_hinten)
			hand.transform = _waffe.affine_inverse() * am_griff.interpolate_with(schlaff, smoothstep(0.0, 0.75, _tod)) * gelenk.affine_inverse()
		elif seite == "r":
			hand.transform = Transform3D.IDENTITY
		elif w.waffe.ist_nahkampf():
			# Die linke Hand bleibt als Deckung stehen und macht den Hieb nicht mit
			var deckung: Transform3D = _deckung(lage)
			hand.transform = _waffe.affine_inverse() * deckung * Transform3D(Basis.IDENTITY, -gelenk.origin)
	if _tod <= 0.0 and not w.waffe.ist_nahkampf():
		_waffe.origin -= _zu_weit_vorn() * (1.0 - _laden)
		w.transform = _waffe


## Lange Waffen kommen so weit zum Körper, dass der linke Arm den Vorderschaft noch erreicht
func _zu_weit_vorn() -> Vector3:
	var brust: Transform3D = _pose.kette()[2] * _ruhe[&"brust"].affine_inverse()
	var arm: Vector3 = _ruhe[&"oberarm_l"].origin
	var ellbogen: Vector3 = _ruhe[&"unterarm_l"].origin
	var weg: Vector3 = _handgelenk("l").origin - brust * arm
	return weg - weg.limit_length(arm.distance_to(ellbogen) + ellbogen.distance_to(Koerperpose.HANDGELENK["l"]) + ARMZUGABE)


func _waffenlage(w: Waffenmodell, lage: Lage) -> Transform3D:
	var gewehr: bool = w.art.gewehr
	var blick: Basis = Basis.from_euler(Vector3(lage.nick, 0.0, 0.0))
	var auge: Vector3 = _pose.kopf + Vector3(0.0, 0.012, -0.075)
	var bereit: float = maxf(_zielen, _anschlag * 0.75) * (1.0 - _laden)
	var liegt: float = clampf((1.0 - lage.hoehe) / 0.4, 0.0, 1.0) * (1.0 - _rutsch)
	# Im Anschlag liegt das Visier vor dem Auge, sonst ist die Waffe gesenkt und zeigt weiter nach vorn
	var im_visier: Vector3 = Vector3(0.022, -0.030, -0.235 if gewehr else -0.47)
	var gesenkt: Vector3 = Vector3(0.060, -0.165, -0.235) if gewehr else Vector3(0.045, -0.20, -0.36)
	gesenkt = gesenkt.lerp(Vector3(0.03, -0.06, -0.26 if gewehr else -0.46), liegt)
	var ort: Vector3 = gesenkt.lerp(im_visier, bereit)
	var dreh: Basis = Basis.from_euler(Vector3(-0.10, 0.10, 0.0) * (1.0 - bereit) * (1.0 - liegt))
	var kette: Transform3D = Transform3D(blick, auge) * Transform3D(dreh, ort)
	kette *= Transform3D(Basis.IDENTITY, -w.marke(&"visier"))

	var schwung: float = sin(schrittphase) * _gehen
	if _sprint > 0.001:
		var quer: Transform3D
		if gewehr:
			quer = Transform3D(Basis.from_euler(Vector3(-0.42, 0.95 + 0.10 * schwung, 0.25)), _pose.kopf + Vector3(0.10 + 0.03 * schwung, -0.44, -0.30))
		else:
			quer = Transform3D(Basis.from_euler(Vector3(0.55, 0.25, 0.0)), _pose.kopf + Vector3(0.08 + 0.03 * schwung, -0.38, -0.34))
		kette = kette.interpolate_with(quer, _sprint * (1.0 - bereit))
	if gelassen > 0.001:
		var locker: Transform3D
		if gewehr:
			locker = Transform3D(Basis.from_euler(Vector3(-0.78, 0.62, 0.30)), _pose.kopf + Vector3(0.11, -0.47, -0.24))
		else:
			locker = Transform3D(Basis.from_euler(Vector3(-0.95, 0.30, 0.0)), _pose.kopf + Vector3(0.05, -0.56, -0.27))
		kette = kette.interpolate_with(locker, gelassen)
	kette.origin += Vector3(schwung * 0.008, absf(cos(schrittphase)) * 0.010 * _gehen, 0.0) * (1.0 - _zielen)
	if _laden > 0.001:
		var h: Transform3D = Transform3D(Basis.IDENTITY.slerp(_haltung_laden.basis.orthonormalized(), _laden), _haltung_laden.origin * _laden)
		kette = kette * h
	if lage.hat(Lage.Merkmal.KLETTERT) or _wechsel < 1.0:
		var unten: float = 1.0 if lage.hat(Lage.Merkmal.KLETTERT) else sin(_wechsel * PI)
		kette = kette * Transform3D(Basis.from_euler(Vector3(-0.7, 0.2, 0.2) * unten), Vector3(0.0, -0.14, 0.05) * unten)
	var stoss: float = exp(-_seit_schuss * 16.0)
	return kette * Transform3D(Basis.from_euler(Vector3(0.035 if gewehr else 0.12, 0.0, 0.0) * stoss), Vector3(0.0, 0.0, 0.028 * stoss))


## Das Messer vor der rechten Schulter, nach player.js im alten Spiel. Im Hieb schwingt es quer, beim Stich nach vorn.
func _messerlage(w: Waffenmodell, lage: Lage) -> Transform3D:
	var stich: bool = _bahn == Messerbahn.STICH
	var k: float = _seit_hieb / (0.7 if stich else 0.42)
	var aus: float = 0.0
	var zug: float = 0.0
	var quer: float = 0.0
	if k < 1.0:
		aus = sin(minf(1.0, k / 0.3) * PI * 0.5) * (1.0 - maxf(0.0, (k - 0.55) / 0.45))
		if stich:
			zug = sin(minf(1.0, k / 0.5) * PI)
		else:
			quer = sin((minf(1.0, k / 0.6) - 0.25) * PI * 0.9) * aus * (1.0 if _bahn == Messerbahn.HIEB_1 else -1.0)
	var dreh: Vector3 = Vector3(lage.nick * 0.6 - 0.55 - aus * (0.75 if stich else 0.55), 0.25 + quer * 0.9, 0.2 - quer * 0.5)
	# Weiter nach unten kippt nur das Messer in der Faust, sonst knickt das Handgelenk
	var hand: float = maxf(dreh.x, -0.45)
	w.kippe_waffe(dreh.x - hand)
	dreh.x = hand
	var ort: Vector3 = Vector3(-0.02 - quer * 0.2, -0.16 + aus * 0.05, -0.33 + (zug * 0.06 - aus * 0.2 if stich else -aus * 0.17))
	ort = ort.lerp(Vector3(-0.06, 0.02 + aus * 0.05, -0.38 - aus * 0.08), clampf((1.0 - lage.hoehe) / 0.4, 0.0, 1.0) * (1.0 - _rutsch))
	var schwung: float = sin(schrittphase) * _gehen
	ort += Vector3(schwung * 0.02, absf(cos(schrittphase)) * 0.012 * _gehen, 0.0)
	var kette: Transform3D = Transform3D(Basis.from_euler(dreh), _schulter("r") + ort)
	if lage.hat(Lage.Merkmal.KLETTERT) or _wechsel < 1.0:
		var unten: float = 1.0 if lage.hat(Lage.Merkmal.KLETTERT) else sin(_wechsel * PI)
		kette = kette * Transform3D(Basis.from_euler(Vector3(-0.5, 0.2, 0.2) * unten), Vector3(0.0, -0.14, 0.05) * unten)
	return kette


func _schulter(seite: String) -> Vector3:
	return _pose.kette()[2] * _ruhe[&"brust"].affine_inverse() * _ruhe[StringName("oberarm_" + seite)].origin


## Handgelenk der freien linken Hand, wenn die rechte das Messer führt
func _deckung(lage: Lage) -> Transform3D:
	var schwung: float = sin(schrittphase) * _gehen
	return Transform3D(Basis.from_euler(Vector3(0.15 + lage.nick * 0.4, -0.25, 0.1)), _schulter("l") + Vector3(0.05, -0.10, -0.32) + Vector3(-schwung * 0.02, 0.0, 0.0))


## Lage der Hand am Ärmelende, -Z zeigt zu den Fingern
func _handgelenk(seite: String) -> Transform3D:
	var w: Waffenmodell = _gezeigt
	var hand: Node3D = w.rechts if seite == "r" else w.links
	return _waffe * hand.transform * w.ruhe[&"gelenk_rechts" if seite == "r" else &"gelenk_links"] * Transform3D(Basis.IDENTITY, Vector3(0, 0, BUND))


# ---------- Skelett ----------
func _zeichne(p: Koerperpose) -> void:
	var lagen: Array[Transform3D] = p.kette()
	for i: int in KETTE.size():
		_setze(KETTE[i], lagen[i])
	for i: int in SEITEN.size():
		_zeichne_arm(SEITEN[i], lagen[2] * _ruhe[&"brust"].affine_inverse(), p.ellbogen[i])
		_zeichne_bein(SEITEN[i], lagen[0] * _ruhe[&"becken"].affine_inverse(), p.fuss[i], p.fuss_dreh[i], p.knie[i])


func _setze(name: StringName, lage: Transform3D) -> void:
	_skelett.set_bone_global_pose(_nr[name], lage)


func _zeichne_arm(seite: String, brust: Transform3D, pol: Vector3) -> void:
	var schluessel: StringName = StringName("schulter_" + seite)
	var oben: StringName = StringName("oberarm_" + seite)
	var unten: StringName = StringName("unterarm_" + seite)
	var ziel: Vector3 = _handgelenk(seite).origin
	# Das Schlüsselbein kommt der Hand ein Stück entgegen
	var wurzel: Transform3D = brust * _ruhe[schluessel]
	var gelenk: Vector3 = brust * _ruhe[oben].origin
	var arm: float = _ruhe[oben].origin.distance_to(_ruhe[unten].origin)
	var unterarm: float = _ruhe[unten].origin.distance_to(Koerperpose.HANDGELENK[seite])
	var fehlt: float = gelenk.distance_to(ziel) - (arm + unterarm) * 0.93
	var schub: float = clampf(0.018 + maxf(0.0, fehlt), 0.0, 0.095)
	var neu: Vector3 = gelenk + (ziel - gelenk).normalized() * schub
	var alt_richtung: Vector3 = (gelenk - wurzel.origin).normalized()
	var neu_richtung: Vector3 = (neu - wurzel.origin).normalized()
	_setze(schluessel, Transform3D(Basis(Quaternion(alt_richtung, neu_richtung)) * wurzel.basis, wurzel.origin))
	var ellbogen: Vector3 = Koerperpose.gelenkpunkt(neu, ziel, arm, unterarm, pol)
	_setze(oben, _strecke(oben, _ruhe[unten].origin, Vector3.BACK, neu, ellbogen, -pol))
	_setze(unten, _strecke(unten, Koerperpose.HANDGELENK[seite], Vector3.BACK, ellbogen, ziel, -pol))


func _zeichne_bein(seite: String, becken: Transform3D, fuss: Vector3, dreh: Vector3, pol: Vector3) -> void:
	var oben: StringName = StringName("oberschenkel_" + seite)
	var unten: StringName = StringName("unterschenkel_" + seite)
	var knoechel: StringName = StringName("fuss_" + seite)
	var zehen: StringName = StringName("zehen_" + seite)
	var huefte: Vector3 = becken * _ruhe[oben].origin
	var schenkel: float = _ruhe[oben].origin.distance_to(_ruhe[unten].origin)
	var wade: float = _ruhe[unten].origin.distance_to(_ruhe[knoechel].origin)
	var weg: Vector3 = fuss - huefte
	var ziel: Vector3 = huefte + weg.limit_length((schenkel + wade) * 0.998)
	var knie: Vector3 = Koerperpose.gelenkpunkt(huefte, ziel, schenkel, wade, pol)
	_setze(oben, _strecke(oben, _ruhe[unten].origin, Vector3.FORWARD, huefte, knie, pol))
	_setze(unten, _strecke(unten, _ruhe[knoechel].origin, Vector3.FORWARD, knie, ziel, pol))
	var sohle: Basis = Basis.from_euler(Vector3(dreh.x, dreh.y, dreh.z))
	_setze(knoechel, Transform3D(sohle * _ruhe[knoechel].basis, ziel))
	# Beim Abrollen bleiben die Zehen flach
	var ballen: Vector3 = ziel + sohle * (_ruhe[zehen].origin - _ruhe[knoechel].origin)
	var spitze: Basis = Basis.from_euler(Vector3(dreh.x - clampf(dreh.x, -0.7, 0.0), dreh.y, dreh.z))
	_setze(zehen, Transform3D(spitze * _ruhe[zehen].basis, ballen))


## Dreht einen Knochen aus der Ruhelage so, dass er von a nach b zeigt und seine Beugeseite zum Pol.
func _strecke(name: StringName, ruhe_ende: Vector3, ruhe_pol: Vector3, a: Vector3, b: Vector3, pol: Vector3) -> Transform3D:
	var alt: Basis = _rahmen(ruhe_ende - _ruhe[name].origin, ruhe_pol)
	var neu: Basis = _rahmen(b - a, pol)
	return Transform3D(neu * alt.transposed() * _ruhe[name].basis, a)


static func _rahmen(achse: Vector3, pol: Vector3) -> Basis:
	var y: Vector3 = achse.normalized()
	var z: Vector3 = pol - y * pol.dot(y)
	z = z.normalized() if z.length_squared() > 0.00001 else y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	return Basis(y.cross(z), y, z)
