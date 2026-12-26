extends Rundentest
## Startet das Spiel wie ein echter Spieler: eigener Server als zweites Programm, Verbindung über
## ENet, echte Tasten. Prüft, dass der Server Treffer und Schaden bestimmt.


func test_schiessen_ueber_den_server() -> void:
	if not await starte(Sitzung.spiele_allein):
		return
	var s: Steuerung = runde.steuerung
	var ziel: Ziel = runde.karte.get_node("Ziele/Klapp10")
	var start: Vector3 = runde.spieler.bewegung.zustand.ort

	# Nach vorn an den Tresen laufen
	druecke(&"vor", true)
	await takte(35)
	druecke(&"vor", false)
	await takte(30)
	pruefe(start.z - runde.spieler.bewegung.zustand.ort.z > 1.5, "Figur läuft")

	druecke(&"zielen", true)
	await takte(20)
	pruefe(runde.spieler.waffen.zielt, "zielt")
	druecke(&"feuer", true)
	for i: int in 60:
		ziele_auf(ziel.global_position + Vector3(0, 1.0, 0))
		await get_tree().physics_frame
	druecke(&"feuer", false)
	druecke(&"zielen", false)
	await takte(20)

	var verschossen: int = 30 - runde.spieler.waffen.magazine[0]
	pruefe(verschossen >= 7 and verschossen <= 9, "7,5 Schuss in einer Sekunde, waren %d" % verschossen)
	pruefe(schuesse.size() == verschossen, "Server meldet jeden Schuss: %d von %d" % [schuesse.size(), verschossen])
	var treffer: Array[Dictionary] = schuesse.filter(func(t: Dictionary) -> bool: return t.get("ziel", -1) == ziel.kennung)
	pruefe(treffer.size() == 5, "fünf Treffer, dann liegt die Scheibe: %d" % treffer.size())
	pruefe(treffer.all(func(t: Dictionary) -> bool: return t.schaden == 24), "je 24 Schaden")
	pruefe(not treffer.is_empty() and treffer[-1].has("umgefallen"), "die letzte wirft sie um")
	pruefe(not ziel.steht, "auch beim Spieler liegt sie")
	pruefe(s.korrekturen == 0, "Vorhersage und Server rechnen gleich, %d Korrekturen" % s.korrekturen)

	# Wer sich selbst Munition gibt, verliert sie beim nächsten Stand des Servers
	runde.spieler.waffen.magazine[0] = 999
	await takte(30)
	pruefe(runde.spieler.waffen.magazine[0] == 30 - verschossen, "Magazin kommt vom Server: %d" % runde.spieler.waffen.magazine[0])
	# Und wer sich versetzt, wird zurückgesetzt
	var ort: Vector3 = runde.spieler.bewegung.zustand.ort
	runde.spieler.bewegung.zustand.ort += Vector3(3, 0, 3)
	await takte(30)
	pruefe(runde.spieler.bewegung.zustand.ort.distance_to(ort) < 0.05, "Ort kommt vom Server")
	pruefe(s.korrekturen >= 2, "beides wurde korrigiert")
	beende()


func test_zu_viele_eingaben_machen_nicht_schneller() -> void:
	if not await starte(Sitzung.spiele_allein):
		return
	var s: Steuerung = runde.steuerung
	s.set_physics_process(false)
	var staende: Array = []
	var merke: Callable = func(_takt: int, nummer: int, _einstieg: int, _leben: int, stand: Array, _andere: PackedByteArray) -> void: staende.append([nummer, stand[0][0]])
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
	beende()
