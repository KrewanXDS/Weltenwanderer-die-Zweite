extends Rundentest
## Beitreten, Namen, Versionen und das Ende einer Runde.

var _grund: String = ""


func _enter_tree() -> void:
	Sitzung.gescheitert.connect(_merke_grund)


func _exit_tree() -> void:
	Sitzung.gescheitert.disconnect(_merke_grund)


func test_adressen_lesen() -> void:
	pruefe(Sitzung.zerlege(" 192.168.178.20 ") == ["192.168.178.20", Netz.PORT], "ohne Port")
	pruefe(Sitzung.zerlege("100.101.102.103:5000") == ["100.101.102.103", 5000], "mit Port")
	pruefe(Sitzung.zerlege("mein-pc") == ["mein-pc", Netz.PORT], "Name")
	pruefe(Sitzung.zerlege("fe80::1") == ["fe80::1", Netz.PORT], "IPv6")
	pruefe(Sitzung.zerlege("[fe80::1]:5000") == ["fe80::1", 5000], "IPv6 mit Port")
	for unsinn: String in ["", "a b", "1.2.3.4:", "1.2.3.4:x", "1.2.3.4:99999", "http://a"]:
		pruefe(Sitzung.zerlege(unsinn).is_empty(), "'%s' ist keine Adresse" % unsinn)
	pruefe(Sitzung.mit_port("1.2.3.4", Netz.PORT) == "1.2.3.4" and Sitzung.mit_port("1.2.3.4", 5000) == "1.2.3.4:5000", "üblicher Port fällt weg")


func test_welche_adresse_freunde_brauchen() -> void:
	pruefe(Sitzung.art_der_adresse("192.168.178.20", "WLAN") == "Heimnetz", "Heimnetz")
	pruefe(Sitzung.art_der_adresse("100.101.102.103", "Tailscale") == "Tailscale", "Tailscale")
	for fall: Array in [["127.0.0.1", "Loopback"], ["172.20.0.1", "vEthernet (WSL)"], ["8.8.8.8", "LAN"], ["fe80::1", "WLAN"], ["169.254.3.4", "LAN"]]:
		pruefe(Sitzung.art_der_adresse(fall[0], fall[1]).is_empty(), "%s hilft niemandem" % fall[0])


func test_namen_werden_gesaeubert() -> void:
	pruefe(Teilnehmer.saeubere_namen("  Torben \n") == "Torben", "Leerraum")
	pruefe(Teilnehmer.saeubere_namen("Jürgen 🐢") == "Jürgen 🐢", "Umlaute und Bilder bleiben")
	pruefe(Teilnehmer.saeubere_namen("x".repeat(500)).length() == Teilnehmer.NAME_LAENGE, "Länge")
	pruefe(Teilnehmer.saeubere_namen("a\u202Eb\u200B") == "ab", "keine unsichtbaren Zeichen")
	for leer: Variant in [null, 5, "", " \t"]:
		pruefe(Teilnehmer.saeubere_namen(leer) == "Spieler", "nie leer: %s" % [leer])


func test_niemand_da() -> void:
	Sitzung.tritt_bei("a b")
	await takte(3)
	pruefe(_grund.contains("ungültig"), "falsche Adresse: %s" % _grund)
	_grund = ""
	Sitzung.tritt_bei("127.0.0.1:%d" % Sitzung.freier_port())
	pruefe(await warte_bis(func() -> bool: return not _grund.is_empty(), 900), "gibt irgendwann auf")
	pruefe(_grund.contains("antwortet niemand"), "und sagt warum: %s" % _grund)
	pruefe(Sitzung.zustand == Sitzung.Zustand.AUS, "danach ist alles aus")


## Ein fremder Server mit einer anderen Version sagt sie bei der Anmeldung.
func test_andere_version_wird_erklaert() -> void:
	var fremd: SceneMultiplayer = SceneMultiplayer.new()
	fremd.auth_callback = func(kennung: int, _daten: PackedByteArray) -> void: fremd.send_auth(kennung, "999".to_utf8_buffer())
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var port: int = Sitzung.freier_port()
	peer.create_server(port)
	fremd.multiplayer_peer = peer
	Sitzung.tritt_bei("127.0.0.1:%d" % port)
	for i: int in 300:
		fremd.poll()
		if not _grund.is_empty():
			break
		await get_tree().physics_frame
	peer.close()
	fremd.auth_callback = Callable()
	pruefe(_grund == Netz.FALSCHE_VERSION, "sagt es: %s" % _grund)


func test_server_prueft_die_version() -> void:
	var port: int = Sitzung.freier_port()
	var server: int = Sitzung.starte_server(port, "testkarte", [])
	var gleich: SceneMultiplayer = SceneMultiplayer.new()
	var alt: SceneMultiplayer = SceneMultiplayer.new()
	var angenommen: Array[bool] = [false, false]
	gleich.connected_to_server.connect(func() -> void: angenommen[0] = true)
	alt.connected_to_server.connect(func() -> void: angenommen[1] = true)
	await get_tree().create_timer(1.5).timeout
	for fall: Array in [[gleich, Netz.PROTOKOLL], [alt, 1]]:
		var netz: SceneMultiplayer = fall[0]
		netz.root_path = ^"/root"
		netz.auth_callback = func(kennung: int, _daten: PackedByteArray) -> void: netz.complete_auth(kennung)
		netz.peer_authenticating.connect(func(kennung: int) -> void: netz.send_auth(kennung, str(fall[1]).to_utf8_buffer()))
		var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
		peer.create_client(Netz.NUR_HIER, port)
		netz.multiplayer_peer = peer
	for i: int in 120:
		gleich.poll()
		alt.poll()
		await get_tree().physics_frame
	pruefe(angenommen[0], "gleiche Version kommt hinein")
	pruefe(not angenommen[1], "andere Version bleibt draußen")
	alt.multiplayer_peer.close()
	gleich.multiplayer_peer.close()
	OS.kill(server)


func test_gastgeber_beendet_die_runde() -> void:
	var port: int = Sitzung.freier_port()
	# Der Gastgeber ist ein zweites Programm. Er startet, sobald jemand da ist, und geht nach einer Weile
	var gastgeber: int = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tests/gegner.tscn", "--", "--eroeffne=%d" % port])
	await get_tree().create_timer(2.0).timeout
	Sitzung.tritt_bei("127.0.0.1:%d" % port)
	pruefe(await warte_bis(func() -> bool: return Sitzung.leute.size() == 2), "beide stehen im Lager")
	pruefe(Sitzung.name_von(Sitzung.raum.anfuehrer) == "Gegner", "mit Namen: %s" % Sitzung.name_von(Sitzung.raum.anfuehrer))
	pruefe(not Sitzung.fuehrt_an() and Sitzung.phase() == Spielserver.Phase.LAGER, "der Gastgeber führt an")
	# Ein Gast darf nichts bestimmen
	Netz.waehle_raum("testhalle", "frei")
	Netz.starte_runde()
	await takte(20)
	pruefe(Sitzung.phase() == Spielserver.Phase.LAGER and Sitzung.raum.spielart == "duell", "Gäste können weder wählen noch starten")
	pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == Spielserver.Phase.RUNDE), "der Gastgeber startet")
	Netz.beende_runde()
	if await starte(Callable()):
		pruefe(Sitzung.phase() == Spielserver.Phase.RUNDE, "und nur er kann für alle beenden")
		pruefe(Sitzung.leute.size() == 2, "beide stehen in der Tabelle")
		pruefe(await warte_bis(func() -> bool: return not _grund.is_empty(), 900), "die Runde endet")
		pruefe(_grund == "Der Gastgeber hat das Lager verlassen.", "mit Grund: %s" % _grund)
	beende()
	if OS.is_process_running(gastgeber):
		OS.kill(gastgeber)


func _merke_grund(grund: String) -> void:
	_grund = grund
