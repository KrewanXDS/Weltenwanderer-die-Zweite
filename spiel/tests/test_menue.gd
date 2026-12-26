extends Rundentest
## Der Weg eines Spielers über die Knöpfe: Lager, Training, zurück, eigenes Lager mit Runde, falsche Adresse.

const MENUE: String = "res://oberflaeche/hauptmenue.tscn"


func test_training_und_zurueck() -> void:
	var baum: SceneTree = get_tree()
	if not await _oeffne():
		return
	_taste(KEY_E)
	pruefe(await warte_bis(func() -> bool: return (_teil("Ausruestung") as Control).visible, 60) and not (_teil("Spielseite") as Control).visible, "E blättert zur Ausrüstung")
	var waffe: int = Einstellungen.startwaffe
	var vorher: Array[String] = [Einstellungen.hauptwaffe, Einstellungen.pistole]
	_taste(KEY_B)
	pruefe(await warte_bis(func() -> bool: return (_shopteil("Shopfenster") as Control).visible, 60), "B öffnet den Shop")
	(_shopteil("Dreischlag") as Button).pressed.emit()
	(_shopteil("Donnerhahn") as Button).pressed.emit()
	pruefe((_shopteil("Dreischlag") as Button).disabled and not (_shopteil("Grenzer") as Button).disabled, "die gewählte Ware ist dabei, die alte wieder zu haben")
	_taste(KEY_B)
	pruefe(await warte_bis(func() -> bool: return not (_shopteil("Shopfenster") as Control).visible, 60), "B schließt ihn wieder")
	(_teil("Ausruestung") as Ausruestung).waehle_waffe(1)
	_taste(KEY_E)
	pruefe(await warte_bis(func() -> bool: return (_teil("Karriere") as Control).visible, 60), "noch einmal zur Karriere")
	_knopf("ReiterSpielen").pressed.emit()
	pruefe(not (_teil("Lagerliste") as Control).visible, "allein gibt es keine Liste")
	_knopf("Spielen").pressed.emit()
	pruefe(await warte_bis(_in_der_runde), "durch das Portal in die Runde")
	var offen: Runde = baum.current_scene as Runde
	if offen != null:
		pruefe(offen.leben == 100 and offen.karte.name == "Calvarienberg", "mit 100 Leben auf der ersten Karte")
		pruefe(offen.spieler.waffen.platz == 1 and offen.spieler.waffen.traegt == [4, 5, Waffenregel.MESSER], "mit den Waffen aus dem Shop, die Pistole in der Hand")
		pruefe(await warte_bis(func() -> bool: return not Weltensprung.visible, 300), "der Ladebildschirm öffnet sich")
		var pause: Pause = offen.get_node("Pause")
		_taste(KEY_F3)
		pruefe(await warte_bis(func() -> bool: return pause.visible, 60) and (pause.get_node("%Seite") as Einstellungsseite).aktiv == Einstellungsseite.Bereich.TON, "F3 öffnet den Ton")
		_taste(KEY_F3)
		pruefe(await warte_bis(func() -> bool: return not pause.visible, 60) and offen.steuerung.bedienbar, "noch einmal F3 schließt ihn")
		druecke(&"ui_cancel", true)
		await takte(3)
		pruefe((offen.get_node("Pause") as Pause).visible and not offen.steuerung.bedienbar, "Escape öffnet die Pause")
		pruefe(not _knopf("FuerAlle", offen.get_node("Pause")).visible, "allein gibt es niemanden, für den man beenden könnte")
		_knopf("Verlassen", offen.get_node("Pause")).pressed.emit()
	pruefe(await warte_bis(_im_lager), "zurück im Lager")
	pruefe(Sitzung.server_pid < 0, "der Server im Hintergrund ist beendet")
	Einstellungen.startwaffe = waffe
	Einstellungen.hauptwaffe = vorher[0]
	Einstellungen.pistole = vorher[1]
	Einstellungen.speichere()
	await _raeume_auf()


func test_eigenes_lager_mit_runde() -> void:
	var baum: SceneTree = get_tree()
	if not await _oeffne():
		return
	_knopf("MitFreunden").pressed.emit()
	pruefe((_teil("Freunde") as Control).visible, "Mit Freunden zeigt beide Wege")
	(_teil("Adresse") as LineEdit).text = "das ist keine"
	_knopf("Beitreten").pressed.emit()
	await takte(3)
	var meldung: String = (_teil("Meldung") as Label).text
	pruefe(meldung.contains("ungültig") and not _knopf("Beitreten").disabled, "Fehler steht im Menü: %s" % meldung)
	(_teil("Adresse") as LineEdit).text = ""
	(_teil("Port") as SpinBox).value = Sitzung.freier_port()
	_knopf("Eroeffnen").pressed.emit()
	pruefe(await warte_bis(func() -> bool: return (_teil("Lagerliste") as Control).visible), "das Lager ist offen")
	pruefe(_titel() == "Starten", "der große Knopf startet: %s" % _titel())
	_knopf("Spielen").pressed.emit()
	pruefe(await warte_bis(_in_der_runde), "Runde läuft")
	var offen: Runde = baum.current_scene as Runde
	if offen != null:
		druecke(&"ui_cancel", true)
		await takte(3)
		_knopf("FuerAlle", offen.get_node("Pause")).pressed.emit()
	pruefe(await warte_bis(_im_lager), "danach wieder im Lager")
	pruefe(Sitzung.zustand == Sitzung.Zustand.VERBUNDEN and _titel() == "Starten", "die Gruppe bleibt zusammen")
	_knopf("LagerVerlassen").pressed.emit()
	pruefe(Sitzung.server_pid < 0 and _titel() == "Spielen", "Lager verlassen beendet den Server")
	Einstellungen.port = Netz.PORT
	Einstellungen.speichere()
	await _raeume_auf()


func test_was_hinter_dem_namen_steht() -> void:
	pruefe(Lagerliste.status([1, "A", 0, 0, 0, false, false, 0], 1) == "wählt und startet", "Anführer")
	pruefe(Lagerliste.status([2, "B", 0, 0, 0, true, false, 0], 1) == "bereit", "bereit")
	pruefe(Lagerliste.status([2, "B", 0, 0, 0, false, false, 0], 1) == "noch nicht bereit", "nicht bereit")
	pruefe(Lagerliste.status([1, "A", 0, 0, 0, false, true, 0], 1) == "in der Runde", "in der Runde")


func test_bilanz() -> void:
	var pfad: String = "user://test_bilanz.cfg"
	var vorher: Dictionary[StringName, int] = Bilanz.werte.duplicate()
	Bilanz.werte.clear()
	Bilanz.zaehle_schuss({"kopf": false})
	Bilanz.zaehle_schuss({"kopf": true, "ziel": 3, "umgefallen": true})
	Bilanz.zaehle_schuss({"kopf": true, "opfer": 2, "umgefallen": true, "weitere": [{"opfer": 3, "umgefallen": true}, {"ziel": 1, "umgefallen": true}, {"opfer": 4}]})
	Bilanz.zaehle_schuss({"kopf": false, "opfer": 2, "geschuetzt": true})
	Bilanz.zaehle(&"sekunden", 3720)
	Bilanz.speichere(pfad)
	Bilanz.werte.clear()
	Bilanz.lade(pfad)
	DirAccess.remove_absolute(pfad)
	pruefe(Bilanz.werte.schuesse == 4 and Bilanz.werte.treffer == 1, "nur echte Gegner zählen als Treffer")
	pruefe(Bilanz.werte.abschuesse == 2 and Bilanz.werte.kopftreffer == 1 and Bilanz.werte.runden == 0, "gespeichert und gelesen")
	pruefe(is_equal_approx(Bilanz.anteil(&"treffer", &"schuesse"), 0.25) and Bilanz.anteil(&"siege", &"runden") == 0.0, "Anteile ohne Teilen durch null")
	pruefe(Bilanz.spielzeit() == "1 h 02 min", Bilanz.spielzeit())
	Bilanz.werte = vorher


func _oeffne() -> bool:
	get_tree().change_scene_to_file(MENUE)
	var offen: bool = await warte_bis(func() -> bool: return get_tree().current_scene is Hauptmenue)
	pruefe(offen, "Menü öffnet sich")
	return offen


func _raeume_auf() -> void:
	await warte_bis(func() -> bool: return not Weltensprung.visible, 300)
	get_tree().unload_current_scene()
	await takte(2)


func _im_lager() -> bool:
	return get_tree().current_scene is Hauptmenue


func _in_der_runde() -> bool:
	return get_tree().current_scene is Runde and (get_tree().current_scene as Runde).laeuft


func _titel() -> String:
	return (_teil("SpielenTitel") as Label).text


func _teil(name_teil: String) -> Node:
	return get_tree().current_scene.get_node("%" + name_teil)


func _knopf(name_knopf: String, wo: Node = get_tree().current_scene) -> Button:
	return wo.get_node("%" + name_knopf)


func _shopteil(name_teil: String) -> Node:
	return get_tree().current_scene.find_child(name_teil, true, false)


func _taste(taste: Key) -> void:
	var ereignis: InputEventKey = InputEventKey.new()
	ereignis.physical_keycode = taste
	ereignis.pressed = true
	Input.parse_input_event(ereignis)
