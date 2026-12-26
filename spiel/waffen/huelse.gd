class_name Huelse
extends Node3D
## Leere Patronenhülse: fliegt, springt auf dem Boden auf und bleibt liegen. Nur Bild, ohne Geräusch.

const SCHWERKRAFT: float = 9.81

var _tempo: Vector3
var _drall: Vector3
var _liegt: bool = false
var _alter: float = 0.0


## faellt = sie rutscht beim Nachladen heraus, statt zur Seite wegzufliegen
func wirf(ort: Vector3, kamera: Basis, grundtempo: Vector3, laenge: float, schrot: bool = false, faellt: bool = false) -> void:
	global_transform = Transform3D(kamera, ort)
	var form: Node3D = $Schrot if schrot else $Form
	form.show()
	form.scale = Vector3(1.0, laenge / 0.02, 1.0)
	if faellt:
		_tempo = grundtempo + kamera * Vector3(randf_range(-0.35, 0.35), randf_range(-0.5, 0.1), randf_range(0.3, 0.9))
	else:
		_tempo = grundtempo + kamera * Vector3(randf_range(2.0, 2.9), randf_range(1.1, 1.9), randf_range(0.1, 0.7))
	_drall = Vector3(randf_range(-9, 9), randf_range(14, 26), randf_range(-9, 9))


func _process(dt: float) -> void:
	if _liegt:
		return
	_alter += dt
	_tempo.y -= SCHWERKRAFT * dt
	var weg: Vector3 = _tempo * dt
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, global_position + weg * 1.2, 1)
	var treffer: Dictionary = get_world_3d().direct_space_state.intersect_ray(frage)
	if treffer.is_empty():
		global_position += weg
		rotate_object_local(_drall.normalized(), _drall.length() * dt)
	else:
		global_position = treffer.position + treffer.normal * 0.005
		_tempo = _tempo.bounce(treffer.normal) * 0.38
		if treffer.normal.y > 0.7 and _tempo.length() < 0.8:
			_liegt = true
			rotation = Vector3(0.0, randf() * TAU, PI / 2.0)
	_liegt = _liegt or _alter > 6.0
