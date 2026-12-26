extends Rundentest
## Der Ablauf im Lager mit zwei Leuten: bereit melden, wählen, starten, Rundenende, zurück ins Lager.

const LAGER: Spielserver.Phase = Spielserver.Phase.LAGER
const RUNDE: Spielserver.Phase = Spielserver.Phase.RUNDE
const ENDE: Spielserver.Phase = Spielserver.Phase.ENDE

var _server: int = -1
var _gegner: int = -1


func test_vom_lager_in_die_runde_und_zurueck() -> void:
	if not await _beginne("testhalle", []):
		return
	pruefe(Sitzung.fuehrt_an(), "ohne Gastgeber führt an, wer zuerst da war")
	pruefe(Sitzung.phase() == LAGER and Sitzung.raum.spielart == "duell", "im Lager steht Duell zur Wahl")
	pruefe(await warte_bis(func() -> bool: return Sitzung.zeile_von(2)[Teilnehmer.Spalte.BEREIT]), "der andere meldet sich bereit")
	Netz.betrete_runde()
	Netz.waehle_raum("gibtesnicht", "duell")
	Netz.waehle_raum("testhalle", "unsinn")
	Netz.waehle_waffen(3, 0, 1)
	Netz.waehle_waffen(99, 99, 99)
	Netz.waehle_team(2)
	Netz.waehle_team(7)
	await takte(20)
	var ich: Array = Sitzung.zeile_von(Sitzung.nr)
	pruefe(not ich[Teilnehmer.Spalte.DRIN], "vor dem Start kommt niemand in die Runde")
	pruefe(Sitzung.raum.karte == "testhalle" and Sitzung.raum.spielart == "duell", "Unbekanntes wird nicht gewählt")
	pruefe(ich[Teilnehmer.Spalte.WAFFE] == Waffenregel.STANDARD[1], "die Waffe ist gewählt, Unsinn zählt nicht")
	pruefe(ich[Teilnehmer.Spalte.WUNSCH] == 2 and ich[Teilnehmer.Spalte.TEAM] == 0, "das Team ist vorgemerkt")
	Netz.waehle_raum("testhalle", "frei")
	pruefe(await warte_bis(func() -> bool: return Sitzung.raum.spielart == "frei"), "der Anführer wählt die Spielart")
	pruefe(Sitzung.restzeit() < 0.0, "freies Training hat kein Ende")

	for durchgang: int in 2:
		Netz.starte_runde()
		pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == RUNDE), "Start Nummer %d" % (durchgang + 1))
		if not await starte(Callable()):
			break
		pruefe(runde.spieler.waffen.platz == 1, "die gewählte Waffe ist in der Hand")
		pruefe(await warte_bis(func() -> bool: return not runde.mitspieler.is_empty()), "der andere ist auch da")
		var von: Vector3 = runde.spieler.bewegung.zustand.ort
		druecke(&"vor", true)
		await takte(40)
		druecke(&"vor", false)
		pruefe(runde.spieler.bewegung.zustand.ort.distance_to(von) > 1.0, "man kann laufen")
		await takte(20)
		pruefe(runde.steuerung.korrekturen == 0, "ohne Ruckeln, auch beim zweiten Mal: %d" % runde.steuerung.korrekturen)
		var vorbei: Array[String] = []
		runde.zu_ende.connect(func(grund: String) -> void: vorbei.append(grund))
		Netz.beende_runde()
		pruefe(await warte_bis(func() -> bool: return not vorbei.is_empty()), "der Anführer beendet die Runde")
		pruefe(vorbei == [""] and Sitzung.zustand == Sitzung.Zustand.VERBUNDEN, "die Verbindung bleibt")
		_raeume_runde_weg()
		pruefe(await warte_bis(func() -> bool: return Sitzung.leute.size() == 2 and not Sitzung.leute.any(func(t: Array) -> bool: return t[Teilnehmer.Spalte.DRIN])), "alle stehen wieder im Lager")

	# Einer geht allein zurück und kommt wieder dazu
	Netz.starte_runde()
	await warte_bis(func() -> bool: return Sitzung.phase() == RUNDE)
	if await starte(Callable()):
		await warte_bis(func() -> bool: return not runde.mitspieler.is_empty())
		runde.verlasse()
		_raeume_runde_weg()
		pruefe(await warte_bis(func() -> bool: return not Sitzung.zeile_von(Sitzung.nr)[Teilnehmer.Spalte.DRIN]), "allein ins Lager")
		pruefe(Sitzung.phase() == RUNDE, "die Runde läuft weiter")
		pruefe(await starte(Callable()), "und man kann wieder mitspielen")
		OS.kill(_gegner)
		_gegner = -1
		runde.verlasse()
		_raeume_runde_weg()
		pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == LAGER, 2400), "sind alle weg, endet die Runde")
	_schliesse()


func test_duell_endet_mit_dem_ziel() -> void:
	if not await _beginne("testkarte", ["--abschuesse=1", "--dauer=60"], ["--schiesst"]):
		return
	Netz.starte_runde()
	await warte_bis(func() -> bool: return Sitzung.phase() == RUNDE)
	if await starte(Callable()):
		pruefe(Sitzung.restzeit() > 40.0 and Sitzung.restzeit() <= 60.0, "die Uhr läuft: %.0f" % Sitzung.restzeit())
		pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == ENDE, 2400), "ein Abschuss, dann ist Schluss")
		pruefe(Sitzung.raum.sieger == 2, "gewonnen hat der andere: %d" % Sitzung.raum.sieger)
		await takte(3)
		pruefe((runde.anzeige.get_node("%Tabelle") as Control).visible, "die Tabelle steht da")
		pruefe((runde.anzeige.get_node("%Ergebnis") as Label).text == "Gegner hat gewonnen", "mit dem Sieger")
		var b: Dictionary = Auswertung.letzte.get("bilanz", {})
		pruefe(b.get("erlitten") == 100 and b.get("tode") == 1 and b.get("haertester", {}).get("name") == "Gegner", "die Auswertung kommt vom Server: %s" % b)
		pruefe((runde.get_node("Rundenende") as CanvasLayer).visible, "und steht neben der Tabelle")
		druecke(&"ui_text_submit", true)
		pruefe(await warte_bis(func() -> bool: return Sitzung.zeile_von(Sitzung.nr)[Teilnehmer.Spalte.BEREIT], 60), "Enter meldet: zurück ins Lager")
		pruefe(Sitzung.phase() == ENDE, "aber erst, wenn alle wollen")
		pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == LAGER, 900), "danach geht es ins Lager")
		pruefe(not Sitzung.zeile_von(Sitzung.nr)[Teilnehmer.Spalte.BEREIT], "dort ist man nicht schon bereit")
		pruefe(Sitzung.zeile_von(2)[Teilnehmer.Spalte.ABSCHUESSE] == 1, "der Stand bleibt bis zur nächsten Runde")
		_raeume_runde_weg()
	_schliesse()


func test_duell_endet_mit_der_zeit() -> void:
	if not await _beginne("testkarte", ["--dauer=2"]):
		return
	Netz.starte_runde()
	pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == RUNDE), "Start")
	pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == ENDE, 300), "nach zwei Sekunden ist Schluss")
	pruefe(Sitzung.raum.sieger == 0, "ohne Abschüsse gewinnt niemand")
	_schliesse()


func test_wer_gewinnt() -> void:
	pruefe(Spielart.sieger([]) == 0 and Spielart.sieger([[1, "A", 0, 0]]) == 0, "niemand da oder kein Abschuss")
	pruefe(Spielart.sieger([[1, "A", 5, 3], [2, "B", 7, 9]]) == 2, "mehr Abschüsse")
	pruefe(Spielart.sieger([[1, "A", 7, 3], [2, "B", 7, 9]]) == 1, "gleich viele, dann weniger Tode")
	pruefe(Spielart.sieger([[1, "A", 7, 3], [2, "B", 7, 3]]) == 0, "ganz gleich ist unentschieden")
	pruefe(Spielart.finde("gibtesnicht") == null, "unbekannte Spielart")
	pruefe(Anzeige.zeit(0.2) == "0:01" and Anzeige.zeit(600.0) == "10:00", "Uhr")
	for e: Kartenliste.Eintrag in Kartenliste.alle:
		pruefe(e.bild() != null and ResourceLoader.exists(Karte.pfad(e.id)), "%s hat Karte und Bild" % e.anzeigename)


func _beginne(karte: String, argumente: Array, beim_gegner: Array = []) -> bool:
	var port: int = Sitzung.freier_port()
	_server = Sitzung.starte_server(port, karte, [Spielserver.ARG_DAUERHAFT] + argumente)
	await get_tree().create_timer(1.5).timeout
	Sitzung.tritt_bei("127.0.0.1:%d" % port)
	await warte_bis(func() -> bool: return Sitzung.zustand == Sitzung.Zustand.VERBUNDEN)
	var gegner: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tests/gegner.tscn", "--", "--ziel=127.0.0.1:%d" % port]
	gegner.append_array(PackedStringArray(beim_gegner))
	_gegner = OS.create_process(OS.get_executable_path(), gegner)
	var da: bool = await warte_bis(func() -> bool: return Sitzung.leute.size() == 2)
	pruefe(da, "zwei Leute im Lager")
	if not da:
		_schliesse()
	return da


## starte() verbindet das Signal jedes Mal neu
func _raeume_runde_weg() -> void:
	Netz.schuss_erhalten.disconnect(_merke_schuss)
	runde.free()


func _schliesse() -> void:
	Sitzung.beende()
	for pid: int in [_gegner, _server]:
		if pid > 0:
			OS.kill(pid)
