extends Testfall
## Prüft die Karte Calvarienberg: Startplätze stehen auf dem Boden, zwischen allen führt ein Weg, die Türen gehen.

const TAKT: float = 1.0 / 60.0

var _karte: Karte
var _spieler: Spieler


func _enter_tree() -> void:
	_karte = Karte.lade("calvarienberg")
	add_child(_karte)
	_spieler = (load("res://spieler/spieler.tscn") as PackedScene).instantiate()
	add_child(_spieler)


func test_startplaetze_stehen_frei_auf_dem_boden() -> void:
	await _takte(3)
	pruefe(_karte.anzahl_startplaetze(1) >= 8 and _karte.anzahl_startplaetze(2) >= 8, "je Team mindestens acht Plätze, auch für 16 Leute")
	for team: int in 3:
		for i: int in _karte.anzahl_startplaetze(team):
			var platz: Vector3 = _karte.startplatz(i, team).origin
			_spieler.setze_an(_karte.startplatz(i, team))
			for t: int in 20:
				_spieler.rechne(Eingabe.new(), TAKT)
			var z: Bewegungszustand = _spieler.bewegung.zustand
			pruefe(z.am_boden and z.ort.distance_to(platz) < 0.6, "Team %d, Platz %d bei %s: steht bei %s" % [team, i, platz, z.ort])


func test_zwischen_allen_startplaetzen_fuehrt_ein_weg() -> void:
	var netz: RID = _karte.get_world_3d().navigation_map
	# Das Wegenetz wird im Hintergrund angemeldet
	for i: int in 600:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(netz) > 0 and not NavigationServer3D.map_get_path(netz, _karte.startplatz(0, 1).origin, _karte.startplatz(0, 2).origin, true).is_empty():
			break
	var von: Vector3 = _karte.startplatz(0, 1).origin
	for team: int in 3:
		for i: int in _karte.anzahl_startplaetze(team):
			var nach: Vector3 = _karte.startplatz(i, team).origin
			var weg: PackedVector3Array = NavigationServer3D.map_get_path(netz, von, nach, true)
			pruefe(not weg.is_empty() and weg[-1].distance_to(nach) < 1.0, "kein Weg zu Team %d, Platz %d bei %s" % [team, i, nach])


func test_teams_beginnen_weit_auseinander() -> void:
	await _takte(1)
	var kleinster: float = INF
	for i: int in _karte.anzahl_startplaetze(1):
		for k: int in _karte.anzahl_startplaetze(2):
			kleinster = minf(kleinster, _karte.startplatz(i, 1).origin.distance_to(_karte.startplatz(k, 2).origin))
	pruefe(kleinster > 35.0, "nur %.1f m" % kleinster)


func test_tuer_haelt_auf_und_laesst_offen_durch() -> void:
	await _takte(3)
	pruefe(_karte.tueren.size() == 62, "%d Türen" % _karte.tueren.size())
	for tuer: Tuer in _karte.tueren:
		var vor: Vector3 = tuer.to_global(Vector3(0.2, 1.0, 1.0))
		var hinter: Vector3 = tuer.to_global(Vector3(0.2, 1.0, -1.0))
		pruefe(not _karte.freie_sicht(vor, hinter), "Tür %d ist zu und undurchsichtig" % tuer.kennung)
		tuer.bediene(vor)
		pruefe(tuer.zustand == -1, "geht von einem weg auf")
	await _takte(roundi(Tuer.DAUER * 60.0) + 6)
	for tuer: Tuer in _karte.tueren:
		var vor: Vector3 = tuer.to_global(Vector3(0.2, 1.0, 1.0))
		pruefe(_karte.freie_sicht(vor, tuer.to_global(Vector3(0.2, 1.0, -1.0))), "Tür %d ist offen frei" % tuer.kennung)
		pruefe(_karte.tuer_bei(tuer.global_position) == tuer, "Tür %d lässt sich bedienen" % tuer.kennung)
		pruefe(tuer.versperrt(tuer.global_position) and not tuer.versperrt(vor), "nur wer in der Öffnung steht, sperrt sie")


func test_niemand_verlaesst_die_karte() -> void:
	await _takte(3)
	for richtung: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		_spieler.setze_an(Transform3D(Basis.looking_at(richtung), richtung * 64.0 + Vector3.UP * 15.0))
		var e: Eingabe = Eingabe.new()
		e.gier = _spieler.gier
		e.weg = Vector2(0, 1)
		for t: int in 90:
			_spieler.rechne(e, TAKT)
		pruefe(absf(_spieler.bewegung.zustand.ort.dot(richtung)) < _karte.grenze + 0.01, "endet am Rand: %s" % _spieler.bewegung.zustand.ort)


func test_boden_kennt_seine_art() -> void:
	await _takte(3)
	var arten: Dictionary[StringName, int] = {}
	for i: int in _karte.anzahl_startplaetze():
		_spieler.setze_an(_karte.startplatz(i))
		for t: int in 20:
			_spieler.rechne(Eingabe.new(), TAKT)
		arten[_spieler.bewegung.zustand.untergrund] = 1
	pruefe(arten.has(&"boden") and arten.has(&"wiese"), "Haus und Wiese unterscheiden sich: %s" % arten)


func _takte(anzahl: int) -> void:
	for takt: int in anzahl:
		await get_tree().physics_frame
