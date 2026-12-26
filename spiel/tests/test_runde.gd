extends Testfall
## Startet das Spiel wie ein echter Spieler: eigener Server als zweites Programm, Verbindung über
## ENet, echte Tasten. Prüft, dass der Server Treffer und Schaden bestimmt.

const WARTEN: int = 1200

var _runde: Runde
var _schuesse: Array[Dictionary] = []


func test_schiessen_ueber_den_server() -> void:
	if not await _starte():
		return
	var s: Steuerung = _runde.steuerung
	var ziel: Ziel = _runde.karte.get_node("Ziele/Klapp10")
	var start: Vector3 = _runde.spieler.bewegung.zustand.ort

	# Nach vorn an den Tresen laufen
	_druecke(&"vor", true)
	await _takte(35)
	_druecke(&"vor", false)
	await _takte(30)
	pruefe(start.z - _runde.spieler.bewegung.zustand.ort.z > 1.5, "Figur läuft")

	_druecke(&"zielen", true)
	await _takte(20)
	pruefe(_runde.spieler.waffen.zielt, "zielt")
	_druecke(&"feuer", true)
	for i: int in 60:
		_ziele_auf(ziel.global_position + Vector3(0, 1.0, 0))
		await get_tree().physics_frame
	_druecke(&"feuer", false)
	_druecke(&"zielen", false)
	await _takte(20)

	var verschossen: int = 30 - _runde.spieler.waffen.magazine[0]
	pruefe(verschossen >= 7 and verschossen <= 9, "7,5 Schuss in einer Sekunde, waren %d" % verschossen)
	pruefe(_schuesse.size() == verschossen, "Server meldet jeden Schuss: %d von %d" % [_schuesse.size(), verschossen])
	var treffer: Array[Dictionary] = _schuesse.filter(func(t: Dictionary) -> bool: return t.get("ziel", -1) == ziel.kennung)
	pruefe(treffer.size() == 5, "fünf Treffer, dann liegt die Scheibe: %d" % treffer.size())
	pruefe(treffer.all(func(t: Dictionary) -> bool: return t.schaden == 24), "je 24 Schaden")
	pruefe(not treffer.is_empty() and treffer[-1].has("umgefallen"), "die letzte wirft sie um")
	pruefe(not ziel.steht, "auch beim Spieler liegt sie")
	pruefe(s.korrekturen == 0, "Vorhersage und Server rechnen gleich, %d Korrekturen" % s.korrekturen)

	# Wer sich selbst Munition gibt, verliert sie beim nächsten Stand des Servers
	_runde.spieler.waffen.magazine[0] = 999
	await _takte(30)
	pruefe(_runde.spieler.waffen.magazine[0] == 30 - verschossen, "Magazin kommt vom Server: %d" % _runde.spieler.waffen.magazine[0])
	# Und wer sich versetzt, wird zurückgesetzt
	var ort: Vector3 = _runde.spieler.bewegung.zustand.ort
	_runde.spieler.bewegung.zustand.ort += Vector3(3, 0, 3)
	await _takte(30)
	pruefe(_runde.spieler.bewegung.zustand.ort.distance_to(ort) < 0.05, "Ort kommt vom Server")
	pruefe(s.korrekturen >= 2, "beides wurde korrigiert")
	await _beende()


func test_zu_viele_eingaben_machen_nicht_schneller() -> void:
	if not await _starte():
		return
	var s: Steuerung = _runde.steuerung
	s.set_physics_process(false)
	var staende: Array = []
	var merke: Callable = func(nummer: int, stand: Array) -> void: staende.append([nummer, stand[0][0]])
	Netz.stand_erhalten.connect(merke)
	var nummer: int = 100000
	for takt: int in 60:
		var paket: Array[Eingabe] = []
		for i: int in Netz.HOECHSTENS_EINGABEN:
			var e: Eingabe = Eingabe.new()
			nummer += 1
			e.nummer = nummer
			e.weg = Vector2(0, -1)
			paket.append(e)
		Netz.sende_eingaben(paket)
		await get_tree().physics_frame
	Netz.stand_erhalten.disconnect(merke)
	pruefe(staende.size() > 10, "Server antwortet")
	if staende.size() > 1:
		var weit: float = (staende[-1][1] as Vector3).distance_to(staende[0][1])
		pruefe(weit > 1.0 and weit < 6.5, "achtfache Eingaben: %f m in einer Sekunde" % weit)
	await _beende()


func _starte() -> bool:
	_runde = (load("res://runde/runde.tscn") as PackedScene).instantiate()
	add_child(_runde)
	Netz.schuss_erhalten.connect(_merke_schuss)
	for i: int in WARTEN:
		if _runde.laeuft:
			await _takte(20)
			return true
		await get_tree().physics_frame
	pruefe(false, "Der Server im Hintergrund ist nicht erreichbar")
	await _beende()
	return false


func _beende() -> void:
	Netz.schuss_erhalten.disconnect(_merke_schuss)
	var pid: int = _runde.server_pid
	_runde.queue_free()
	for i: int in 300:
		if not OS.is_process_running(pid):
			break
		await get_tree().physics_frame
	pruefe(not OS.is_process_running(pid), "Der Server beendet sich mit dem Spiel")


func _merke_schuss(schuss: Dictionary) -> void:
	_schuesse.append(schuss)


func _ziele_auf(punkt: Vector3) -> void:
	var blick: Vector3 = Basis.looking_at(punkt - _runde.spieler.auge()).get_euler()
	_runde.steuerung.gier = blick.y
	_runde.steuerung.nick = blick.x


func _druecke(aktion: StringName, an: bool) -> void:
	var ereignis: InputEventAction = InputEventAction.new()
	ereignis.action = aktion
	ereignis.pressed = an
	Input.parse_input_event(ereignis)


func _takte(anzahl: int) -> void:
	for takt: int in anzahl:
		await get_tree().physics_frame
