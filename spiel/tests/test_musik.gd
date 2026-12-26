extends Rundentest
## Wann welche Musik läuft.


func test_welches_bett() -> void:
	pruefe(Musik.bett_fuer(true, false, -1.0) == &"menue", "im Lager")
	pruefe(Musik.bett_fuer(false, true, -1.0) == &"", "Training ist still")
	pruefe(Musik.bett_fuer(false, true, 31.0) == &"", "in der Runde ist es still")
	pruefe(Musik.bett_fuer(false, true, 30.0) == &"finale", "letzte 30 Sekunden")
	pruefe(Musik.bett_fuer(false, false, 8.0) == &"", "die Tabelle hat kein Finale")


func test_im_lager_und_durch_das_portal() -> void:
	var baum: SceneTree = get_tree()
	Titelkarte.faellig = true
	baum.change_scene_to_file("res://oberflaeche/hauptmenue.tscn")
	pruefe(await warte_bis(func() -> bool: return Musik.stich == &"titel"), "die Titelmelodie beginnt")
	pruefe(Musik.bett == &"", "die Menümusik wartet")
	await takte(10)
	druecke(&"ui_accept", true)
	var taste: InputEventKey = InputEventKey.new()
	taste.physical_keycode = KEY_SPACE
	taste.pressed = true
	Input.parse_input_event(taste)
	pruefe(await warte_bis(func() -> bool: return Musik.bett == &"menue", 60), "eine Taste überspringt, dann läuft die Menümusik")
	pruefe(await warte_bis(func() -> bool: return baum.current_scene.find_children("*", "Titelkarte", true, false).is_empty(), 120), "die Title Card ist weg")
	pruefe(baum.current_scene is Hauptmenue and not (baum.current_scene as Hauptmenue).geht, "die Taste löst nichts anderes aus")
	(baum.current_scene.get_node("%Spielen") as Button).pressed.emit()
	await takte(3)
	pruefe(Musik.stich == &"portal" and Musik.bett == &"", "am Portal klingt nur das Portal")
	pruefe(await warte_bis(func() -> bool: return baum.current_scene is Runde and (baum.current_scene as Runde).laeuft), "in der Runde")
	pruefe(Musik.bett == &"", "ist es still")
	(baum.current_scene as Runde).verlasse()
	pruefe(await warte_bis(func() -> bool: return baum.current_scene is Hauptmenue and Musik.bett == &"menue"), "zurück im Lager läuft sie wieder")
	await warte_bis(func() -> bool: return not Weltensprung.visible, 300)
	baum.unload_current_scene()
	await takte(2)


func test_regler() -> void:
	var vorher: float = Einstellungen.musik
	Einstellungen.setze(&"musik", 0.5)
	var bus: int = AudioServer.get_bus_index(&"Musik")
	pruefe(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 0.25), "wirkt auf die Musik")
	Einstellungen.setze(&"musik", 0.0)
	pruefe(AudioServer.get_bus_volume_linear(bus) == 0.0, "ganz links ist sie aus")
	Einstellungen.setze(&"musik", vorher)
