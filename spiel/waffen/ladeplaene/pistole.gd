extends "res://waffen/ladeplaene/magazin.gd"
## Pistole: wie beim Gewehr, nur dichter vor dem Gesicht, und die linke Hand zieht den Schlitten.


func _sitzt() -> float:
	return 0.6


func _durchladen() -> float:
	return 0.78


func _durchladeklang() -> StringName:
	return &"laden_schlitten"


func haltung(k: float) -> Transform3D:
	var h: float = _halten(k, 0.18, 0.72 if taktisch else 0.86)
	var zug: float = 0.0 if taktisch else _buckel(0.76, 0.86, k)
	var ort: Vector3 = Vector3(-0.035 * h, 0.055 * h + 0.015 * _buckel(0.58, 0.68, k), -0.02 * h + 0.03 * zug)
	return Transform3D(Basis.from_euler(Vector3(0.45 * h, 0.12 * h, -0.5 * h + 0.15 * zug)), ort)


func _offen(k: float) -> float:
	return 1.0 - smoothstep(0.775, 0.795, k)


func _hand(k: float) -> Vector2:
	if taktisch:
		return Vector2(smoothstep(0.0, 0.15, k) * (1.0 - smoothstep(0.65, 0.84, k)), 0.0)
	var schlitten: float = smoothstep(0.62, 0.73, k)
	return Vector2(smoothstep(0.0, 0.15, k) * (1.0 - schlitten), schlitten * (1.0 - smoothstep(0.8, 0.94, k)))
