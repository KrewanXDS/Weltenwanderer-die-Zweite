extends Testfall
## Läuft mit echten Tastendrücken über die Testkarte.

var _karte: Node3D
var _spieler: Spieler


func _enter_tree() -> void:
	_karte = (load("res://karten/testkarte/testkarte.tscn") as PackedScene).instantiate()
	add_child(_karte)
	_spieler = _karte.get_node("Spieler")


func test_steht_auf_dem_boden() -> void:
	await _takte(60)
	pruefe(_spieler.is_on_floor(), "Figur steht")
	pruefe(absf(_spieler.position.y) < 0.05, "Höhe %f" % _spieler.position.y)


func test_laeuft_in_alle_richtungen() -> void:
	await _takte(30)
	var richtungen: Dictionary[Key, Vector3] = {
		KEY_W: Vector3.FORWARD, KEY_S: Vector3.BACK, KEY_A: Vector3.LEFT, KEY_D: Vector3.RIGHT
	}
	for taste: Key in richtungen:
		var start: Vector3 = _spieler.position
		_druecke(taste, true)
		await _takte(60)
		_druecke(taste, false)
		await _takte(2)
		var weg: float = (_spieler.position - start).dot(richtungen[taste])
		pruefe(weg > 4.5 and weg < 5.5, "%s: %f m" % [OS.get_keycode_string(taste), weg])


func test_springt_und_landet() -> void:
	await _takte(30)
	_druecke(KEY_SPACE, true)
	await _takte(15)
	_druecke(KEY_SPACE, false)
	pruefe(_spieler.position.y > 0.5, "in der Luft: %f" % _spieler.position.y)
	await _takte(60)
	pruefe(_spieler.is_on_floor(), "wieder gelandet")


func test_rand_haelt_auf() -> void:
	_spieler.position = Vector3(0, 0.1, -48)
	_druecke(KEY_W, true)
	await _takte(90)
	_druecke(KEY_W, false)
	pruefe(_spieler.position.z > -50.0, "am Rand: %f" % _spieler.position.z)
	pruefe(_spieler.is_on_floor(), "nicht heruntergefallen")


func _druecke(taste: Key, gedrueckt: bool) -> void:
	var ereignis: InputEventKey = InputEventKey.new()
	ereignis.physical_keycode = taste
	ereignis.pressed = gedrueckt
	Input.parse_input_event(ereignis)


func _takte(anzahl: int) -> void:
	for takt: int in anzahl:
		await get_tree().physics_frame
