class_name Schadensanzeige
extends Control
## Zeigt eigenen Schaden: Bögen um die Bildmitte weisen zum Schützen, der Bildrand färbt sich rot.

const DAUER: float = 1.9
const RADIUS: float = 170.0
const BREITE: float = 0.42
const HOECHSTENS: int = 5

## Je Treffer: ort des Schützen, staerke 0 bis 1, rest in Sekunden
var treffer: Array[Dictionary] = []

var _rand: float = 0.0
var _kamera: Transform3D

@onready var _rot: TextureRect = $Rand


func zeige(schaden: int, von: Vector3) -> void:
	var staerke: float = clampf(0.35 + schaden / 60.0, 0.0, 1.0)
	_rand = minf(1.0, _rand + staerke * 0.6)
	# Derselbe Schütze bekommt keinen zweiten Bogen, der alte leuchtet neu auf
	for t: Dictionary in treffer:
		if (t.ort as Vector3).distance_to(von) < 3.0:
			t.ort = von
			t.staerke = staerke
			t.rest = DAUER
			return
	treffer.append({"ort": von, "staerke": staerke, "rest": DAUER})
	if treffer.size() > HOECHSTENS:
		treffer.pop_front()


func leere() -> void:
	treffer.clear()
	_rand = 0.0


## wund = fehlendes Leben von 0 bis 1
func bild(dt: float, kamera: Transform3D, wund: float) -> void:
	_kamera = kamera
	_rand *= exp(-2.6 * dt)
	for t: Dictionary in treffer:
		t.rest -= dt
	treffer = treffer.filter(func(t: Dictionary) -> bool: return t.rest > 0.0)
	_rot.modulate.a = clampf(_rand * 0.75 + smoothstep(0.55, 1.0, wund) * 0.45, 0.0, 1.0)
	queue_redraw()


## Winkel auf dem Bildschirm, 0 = oben, im Uhrzeigersinn. Oben heißt: Der Schütze steht vor mir.
static func winkel_zu(kamera: Transform3D, von: Vector3) -> float:
	var hin: Vector3 = von - kamera.origin
	var vorn: Vector3 = -kamera.basis.z
	return wrapf(atan2(hin.x, -hin.z) - atan2(vorn.x, -vorn.z), -PI, PI)


func _draw() -> void:
	for t: Dictionary in treffer:
		var alpha: float = clampf(t.rest / 0.7, 0.0, 1.0) * lerpf(0.55, 0.95, t.staerke)
		var mitte: float = winkel_zu(_kamera, t.ort) - PI * 0.5
		var dick: float = lerpf(9.0, 16.0, t.staerke)
		var aussen: PackedVector2Array = []
		var innen: PackedVector2Array = []
		for i: int in 17:
			var s: float = i / 8.0 - 1.0
			var strahl: Vector2 = Vector2.from_angle(mitte + s * BREITE)
			aussen.append(size * 0.5 + strahl * (RADIUS + 1.0 + dick * (1.0 - s * s)))
			innen.append(size * 0.5 + strahl * RADIUS)
		innen.reverse()
		draw_colored_polygon(aussen + innen, Color(0.92, 0.13, 0.08, alpha))
