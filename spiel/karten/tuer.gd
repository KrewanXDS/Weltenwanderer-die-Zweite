class_name Tuer
extends Node3D
## Tür mit einem oder zwei Flügeln. Den Zustand bestimmt der Server, beim Spieler wird er gezeigt.
## Die Wand läuft entlang der X-Achse. Regeln nach src/world/tueren.js im alten Weltenwanderer.

signal zustand_geaendert

const DAUER: float = 0.4
const WINKEL: float = 1.5
const REICHWEITE: float = 1.9
const DICKE: float = 0.1
## Maße des Modells
const BLATT: Vector2 = Vector2(1.08, 2.18)

@export var breite: float = 1.26
@export var hoehe: float = 2.23
@export_range(1, 2) var fluegel: int = 1
@export var blatt: PackedScene

var kennung: int = -1
## 0 zu, 1 offen zur +Z-Seite, -1 offen zur anderen Seite
var zustand: int = 0

var _blaetter: Array[StaticBody3D] = []
var _bewegung: Tween


func _ready() -> void:
	for i: int in fluegel:
		var koerper: StaticBody3D = StaticBody3D.new()
		koerper.position.x = -breite * 0.5 if i == 0 else breite * 0.5
		koerper.rotation.y = 0.0 if i == 0 else PI
		koerper.add_to_group(&"tuer")
		koerper.set_meta(&"stoff", &"holz")
		var weit: float = breite / fluegel - 0.02
		var form: CollisionShape3D = CollisionShape3D.new()
		var quader: BoxShape3D = BoxShape3D.new()
		quader.size = Vector3(weit, hoehe, DICKE)
		form.shape = quader
		form.position = Vector3(weit * 0.5, hoehe * 0.5, 0.0)
		koerper.add_child(form)
		var modell: Node3D = blatt.instantiate()
		modell.scale = Vector3(weit / BLATT.x, hoehe / BLATT.y, 1.0)
		koerper.add_child(modell)
		add_child(koerper)
		_blaetter.append(koerper)


## Ist das ein Türflügel aus Holz? Durch ihn gehen die Kugeln fast aller Waffen.
static func ist_holz(koerper: Object) -> bool:
	return koerper is StaticBody3D and (koerper as Node).is_in_group(&"tuer") and (koerper as Node).get_meta(&"stoff", &"") == &"holz"


## Wo eine Kugel, die bei ort in den Flügel dringt, wieder herauskommt: ort, normale und koerper
static func austritt(koerper: StaticBody3D, ort: Vector3, richtung: Vector3) -> Dictionary:
	var form: CollisionShape3D = koerper.get_child(0)
	var halb: Vector3 = (form.shape as BoxShape3D).size * 0.5
	var p: Vector3 = form.global_transform.affine_inverse() * ort
	var r: Vector3 = form.global_basis.inverse() * richtung
	var weit: float = INF
	var normale: Vector3 = Vector3.ZERO
	for achse: int in 3:
		if absf(r[achse]) < 0.0001:
			continue
		var t: float = (halb[achse] * signf(r[achse]) - p[achse]) / r[achse]
		if t < weit:
			weit = t
			normale = Vector3.ZERO
			normale[achse] = signf(r[achse])
	return {"ort": ort + richtung * maxf(weit, 0.0), "normale": (form.global_basis * normale).normalized(), "koerper": koerper}


## Wie weit ist jemand von der Tür weg? INF, wenn die Höhe nicht passt.
func abstand(ort: Vector3) -> float:
	if ort.y < global_position.y - 1.3 or ort.y > global_position.y + hoehe:
		return INF
	return Vector2(ort.x - global_position.x, ort.z - global_position.z).length()


## Steht jemand so in der Öffnung, dass sie nicht zugehen kann?
func versperrt(ort: Vector3) -> bool:
	var hier: Vector3 = to_local(ort)
	return hier.y > -1.3 and hier.y < hoehe and absf(hier.x) < breite * 0.5 + 0.2 and absf(hier.z) < 0.42


## Nur auf dem Server: Offene Türen gehen zu, geschlossene von der Person weg auf.
func bediene(ort: Vector3) -> void:
	setze_zustand(0 if zustand != 0 else -1 if to_local(ort).z >= 0.0 else 1)


## Während sich die Flügel drehen, kann man hindurchgehen. So klemmt sie niemanden ein.
func setze_zustand(neu: int, sofort: bool = false) -> void:
	if neu == zustand:
		return
	zustand = neu
	if _bewegung != null:
		_bewegung.kill()
	if sofort:
		for i: int in _blaetter.size():
			_blaetter[i].rotation.y = _drehung(i)
	else:
		_setze_fest(false)
		_bewegung = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		for i: int in _blaetter.size():
			_bewegung.tween_property(_blaetter[i], "rotation:y", _drehung(i), DAUER).set_trans(Tween.TRANS_SINE)
		_bewegung.chain().tween_callback(_setze_fest.bind(true))
	zustand_geaendert.emit()


func _drehung(nummer: int) -> float:
	return -zustand * WINKEL if nummer == 0 else PI + zustand * WINKEL


func _setze_fest(an: bool) -> void:
	for koerper: StaticBody3D in _blaetter:
		koerper.collision_layer = 1 if an else 0
