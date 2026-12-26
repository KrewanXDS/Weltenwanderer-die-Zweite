class_name Funken
extends MultiMeshInstance3D
## Kleine blaue Entladungen, die beim Ansehen über das Energiegewehr laufen. Jede blitzt nur einen Augenblick auf.

const ANZAHL: int = 40

var _rest: PackedFloat32Array = []
var _naechster: int = 0


func _ready() -> void:
	_rest.resize(ANZAHL)
	multimesh.instance_count = ANZAHL
	for i: int in ANZAHL:
		_verstecke(i)


func zuende(ort: Vector3) -> void:
	var lang: float = randf_range(0.6, 1.6)
	var form: Basis = Basis(Vector3.BACK, randf() * TAU).scaled(Vector3.ONE * randf_range(0.014, 0.034)) * Basis.from_scale(Vector3(0.35 / lang, lang, 1.0))
	multimesh.set_instance_transform(_naechster, Transform3D(form, ort))
	_rest[_naechster] = randf_range(0.07, 0.16)
	_naechster = (_naechster + 1) % ANZAHL


func schritt(dt: float) -> void:
	for i: int in ANZAHL:
		if _rest[i] > 0.0:
			_rest[i] -= dt
			if _rest[i] <= 0.0:
				_verstecke(i)


func _verstecke(i: int) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
