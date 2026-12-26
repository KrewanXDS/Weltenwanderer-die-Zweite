extends Testfall
## Läuft mit Eingaben über die Testkarte.

const TAKT: float = 1.0 / 60.0

var _karte: Karte
var _spieler: Spieler


func _enter_tree() -> void:
	_karte = Karte.lade("testkarte")
	add_child(_karte)
	_spieler = (load("res://spieler/spieler.tscn") as PackedScene).instantiate()
	add_child(_spieler)


func test_steht_auf_dem_boden() -> void:
	await _bereit()
	pruefe(_spieler.bewegung.zustand.am_boden, "Figur steht")
	pruefe(absf(_spieler.position.y) < 0.05, "Höhe %f" % _spieler.position.y)


func test_laeuft_in_alle_richtungen() -> void:
	await _bereit()
	for weg: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]:
		var start: Vector3 = _spieler.position
		_rechne(60, weg)
		_rechne(30)
		var weit: float = (_spieler.position - start).dot(Vector3(weg.x, 0, -weg.y))
		pruefe(weit > 4.5 and weit < 6.0, "%s: %f m" % [weg, weit])


func test_rand_haelt_auf() -> void:
	await _bereit()
	_spieler.setze_an(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, -48)))
	_rechne(90, Vector2(0, 1))
	pruefe(_spieler.position.z > -50.0, "am Rand: %f" % _spieler.position.z)
	pruefe(_spieler.bewegung.zustand.am_boden, "nicht heruntergefallen")


func _bereit() -> void:
	_spieler.setze_an(_karte.startplatz(0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_rechne(30)


func _rechne(takte: int, weg: Vector2 = Vector2.ZERO) -> void:
	for i: int in takte:
		var e: Eingabe = Eingabe.new()
		e.weg = weg
		_spieler.rechne(e, TAKT)
