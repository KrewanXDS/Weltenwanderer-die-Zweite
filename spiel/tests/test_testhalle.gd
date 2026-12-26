extends Testfall
## Prüft die Testhalle: Startplatz, freie Bahnen, Entfernungen, Ringe und Klappscheiben.

const BAHNEN: Dictionary[String, float] = {
	"Papier10": 10.0, "Papier25": 25.0, "Papier50": 50.0, "Stahl15": 15.0, "Stahl35": 35.0,
	"Klapp10": 10.0, "Klapp25": 25.0, "Klapp50": 50.0,
}

var _karte: Karte
var _spieler: Spieler


func _enter_tree() -> void:
	_karte = Karte.lade("testhalle")
	add_child(_karte)
	_spieler = (load("res://spieler/spieler.tscn") as PackedScene).instantiate()
	add_child(_spieler)


func test_startplatz_steht_auf_dem_boden() -> void:
	_spieler.setze_an(_karte.startplatz(0))
	await _takte(2)
	for i: int in 60:
		_spieler.rechne(Eingabe.new(), 1.0 / 60.0)
	pruefe(_spieler.bewegung.zustand.am_boden, "steht")
	pruefe(absf(_spieler.bewegung.zustand.ort.y) < 0.02, "Höhe %f" % _spieler.bewegung.zustand.ort.y)


func test_jede_scheibe_ist_vom_schiessstand_frei_zu_treffen() -> void:
	await _takte(2)
	pruefe(_karte.ziele.size() == BAHNEN.size(), "%d Ziele" % _karte.ziele.size())
	for name: String in BAHNEN:
		var ziel: Ziel = _karte.get_node("Ziele/" + name)
		pruefe(absf(-ziel.position.z - BAHNEN[name]) < 0.01, "%s steht bei %f m" % [name, -ziel.position.z])
		_stelle_vor(ziel, _mitte(ziel))
		var schuss: Dictionary = _schiesse_genau()
		pruefe(schuss.get("ziel", -1) == ziel.kennung, "%s wird getroffen, war %s" % [name, schuss])


func test_ringe() -> void:
	await _takte(2)
	var ziel: Ziel = _karte.get_node("Ziele/Papier10")
	for fall: Array in [[0.0, 10], [0.024, 10], [0.026, 9], [0.12, 6], [0.24, 1], [0.26, 0]]:
		_stelle_vor(ziel, _mitte(ziel) + Vector3(fall[0], 0, 0))
		var schuss: Dictionary = _schiesse_genau()
		pruefe(schuss.get("ringe", -1) == fall[1], "%.3f m daneben: %s statt %d" % [fall[0], schuss.get("ringe"), fall[1]])


func test_klappscheibe_faellt_nach_fuenf_treffern_und_steht_wieder_auf() -> void:
	await _takte(2)
	var ziel: Ziel = _karte.get_node("Ziele/Klapp10")
	_stelle_vor(ziel, _mitte(ziel))
	for i: int in 4:
		pruefe(_schiesse_genau().schaden == 24, "Körper: 24 Schaden")
	pruefe(ziel.steht, "steht nach vier Treffern noch")
	pruefe(_schiesse_genau().has("umgefallen") and not ziel.steht, "fällt beim fünften")
	await _takte(2)
	pruefe(_schiesse_genau().get("ziel", -1) != ziel.kennung, "liegend nicht zu treffen")
	await _takte(roundi(Ziel.LIEGT * 60.0) + 5)
	pruefe(ziel.steht and ziel.leben == Ziel.LEBEN, "steht nach drei Sekunden wieder")
	_stelle_vor(ziel, ziel.global_position + Vector3(0, 1.55, 0))
	var kopf: Dictionary = _schiesse_genau()
	pruefe(kopf.get("kopf", false) and kopf.schaden == 48, "Kopf zählt doppelt: %s" % kopf)


func test_unbekannte_karte() -> void:
	pruefe(Karte.lade("../start/start") == null, "fremde Pfade sind keine Karten")


func _mitte(ziel: Ziel) -> Vector3:
	return ziel.global_position + Vector3(0, {Ziel.Art.PAPIER: 1.46, Ziel.Art.STAHL: 1.35, Ziel.Art.KLAPP: 1.0}[ziel.art], 0)


## Stellt den Spieler hinter den Tresen und richtet den Blick genau auf den Punkt.
func _stelle_vor(ziel: Ziel, punkt: Vector3) -> void:
	_spieler.setze_an(Transform3D(Basis.IDENTITY, Vector3(ziel.global_position.x, 0.0, -0.05)))
	_spieler.bewegung.zustand.am_boden = true
	_spieler.blick = Basis.looking_at(punkt - _spieler.auge())


## Ein Schuss ohne Streuung: Der Blick wird um genau die Abweichung zurückgedreht.
func _schiesse_genau() -> Dictionary:
	var regel: Waffenregel = _spieler.waffen
	regel.schussnummer += 1
	var blick: Basis = _spieler.blick
	var ab: Vector3 = Waffenregel.schussrichtung(blick, regel.streuwinkel(_spieler.bewegung.zustand), 1, regel.schussnummer)
	_spieler.blick = Basis(Quaternion(ab, -blick.z)) * blick
	var schuss: Dictionary = Trefferrechnung.schiesse(_spieler, 1)
	_spieler.blick = blick
	return schuss


func _takte(anzahl: int) -> void:
	for takt: int in anzahl:
		await get_tree().physics_frame
