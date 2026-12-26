extends Rundentest
## Der Weg eines Spielers: Menü, allein spielen, Pause, zurück ins Menü, falsche Adresse.


func test_vom_menue_in_die_runde_und_zurueck() -> void:
	var baum: SceneTree = get_tree()
	baum.change_scene_to_file(Runde.MENUE)
	pruefe(await warte_bis(func() -> bool: return baum.current_scene is Hauptmenue), "Menü öffnet sich")
	_knopf("Allein").pressed.emit()
	pruefe(await warte_bis(func() -> bool: return baum.current_scene is Runde and (baum.current_scene as Runde).laeuft), "Allein startet die Runde")
	var offen: Runde = baum.current_scene as Runde
	if offen != null:
		pruefe(offen.leben == 100 and offen.karte.name == "Testhalle", "mit 100 Leben in der Testhalle")
		druecke(&"ui_cancel", true)
		await takte(3)
		pruefe((offen.get_node("Pause") as Pause).visible and not offen.steuerung.bedienbar, "Escape öffnet die Pause")
		_knopf("Verlassen", offen.get_node("Pause")).pressed.emit()
	pruefe(await warte_bis(func() -> bool: return baum.current_scene is Hauptmenue), "zurück im Menü")
	pruefe(Sitzung.server_pid < 0, "der Server im Hintergrund ist beendet")
	_knopf("MitFreunden").pressed.emit()
	(baum.current_scene.get_node("%Adresse") as LineEdit).text = "das ist keine"
	_knopf("Beitreten").pressed.emit()
	await takte(3)
	var meldung: String = (baum.current_scene.get_node("%Meldung") as Label).text
	pruefe(meldung.contains("ungültig") and not _knopf("Beitreten").disabled, "Fehler steht im Menü: %s" % meldung)
	Einstellungen.letzte_adresse = ""
	Einstellungen.speichere()
	baum.unload_current_scene()
	await takte(2)


func _knopf(name_knopf: String, wo: Node = get_tree().current_scene) -> Button:
	return wo.get_node("%" + name_knopf)
