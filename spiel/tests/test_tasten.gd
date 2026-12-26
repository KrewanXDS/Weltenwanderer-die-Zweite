extends Rundentest
## Freie Tastenbelegung: Vergeben, Tauschen, Speichern und das Menü dazu.

const PFAD: String = "user://test_tasten.cfg"


func _enter_tree() -> void:
	Tastenbelegung.setze_zurueck()


func _exit_tree() -> void:
	Tastenbelegung.setze_zurueck()


func test_vorgaben_wie_im_alten_spiel() -> void:
	pruefe(Tastenbelegung.tasten_von(&"vor") == PackedStringArray(["t87", "t%d" % KEY_UP]), "W und Pfeil hoch")
	pruefe(Tastenbelegung.name_von(&"sprinten") == "Umschalt" and Tastenbelegung.name_von(&"feuer") == "Linksklick", "deutsche Namen")
	pruefe(Tastenbelegung.name_von(&"platz_wechseln") == "Mausrad", "beide Richtungen zusammen")
	pruefe(Tastenbelegung.beschrifte("{tabelle} und {shop}") == "Tab und B", Tastenbelegung.beschrifte("{tabelle} und {shop}"))
	for aktion: StringName in Tastenbelegung.aktionen():
		pruefe(not Tastenbelegung.ist_leer(aktion), "%s hat eine Taste" % aktion)
	var gesehen: PackedStringArray = []
	for aktion: StringName in Tastenbelegung.aktionen():
		for taste: String in Tastenbelegung.tasten_von(aktion):
			pruefe(taste.is_empty() or not gesehen.has(taste), "%s liegt doppelt" % taste)
			gesehen.append(taste)


func test_belegen_tauscht() -> void:
	var folgen: Array[Tastenbelegung.Folge] = Tastenbelegung.belege(&"nachladen", 0, "t%d" % KEY_E)
	pruefe(folgen.size() == 1 and folgen[0].taste == "t%d" % KEY_R and not folgen[0].leer, "die Tür bekommt die alte Taste")
	pruefe(_loest_aus(KEY_E, &"nachladen") and not _loest_aus(KEY_R, &"nachladen") and _loest_aus(KEY_R, &"benutzen"), "das Spiel hört darauf")
	Tastenbelegung.belege(&"nachladen", 1, "m%d" % MOUSE_BUTTON_XBUTTON1)
	pruefe(Tastenbelegung.tasten_von(&"nachladen") == PackedStringArray(["t%d" % KEY_E, "m8"]), "zweite Taste mit der Maus")
	folgen = Tastenbelegung.belege(&"ansehen" if Tastenbelegung.gibt_es(&"ansehen") else &"liegen", 1, "t%d" % KEY_B)
	pruefe(folgen.size() == 1, "der Shop verliert seine Taste")
	pruefe(Tastenbelegung.belege(&"shop", 0, "t%d" % KEY_ESCAPE).is_empty() and Tastenbelegung.ist_fest("t%d" % KEY_F5), "Esc und F-Tasten sind fest")
	Tastenbelegung.belege(&"springen", 0, "")
	pruefe(Tastenbelegung.ist_leer(&"springen") and not _loest_aus(KEY_SPACE, &"springen"), "leeren geht")


func test_speichern_und_laden() -> void:
	Tastenbelegung.belege(&"ducken", 0, "t%d" % KEY_V)
	Tastenbelegung.speichere(PFAD)
	Tastenbelegung.setze_zurueck()
	Tastenbelegung.lade(PFAD)
	pruefe(_loest_aus(KEY_V, &"ducken") and not _loest_aus(KEY_C, &"ducken"), "kommt zurück")
	var datei: ConfigFile = ConfigFile.new()
	datei.load(PFAD)
	pruefe(datei.get_section_keys(Tastenbelegung.ABSCHNITT) == PackedStringArray(["ducken"]), "nur Abweichungen stehen in der Datei")
	datei.set_value(Tastenbelegung.ABSCHNITT, "vor", PackedStringArray(["quatsch", "t%d" % KEY_B]))
	datei.set_value(Tastenbelegung.ABSCHNITT, "links", 7)
	datei.save(PFAD)
	Tastenbelegung.lade(PFAD)
	pruefe(Tastenbelegung.tasten_von(&"vor") == PackedStringArray(["", "t%d" % KEY_B]) and _loest_aus(KEY_A, &"links"), "Unsinn wird übergangen")
	pruefe(Tastenbelegung.ist_leer(&"shop"), "die eigene Wahl geht vor neuen Vorgaben")
	DirAccess.remove_absolute(PFAD)


func test_umschalt_links_und_rechts() -> void:
	pruefe(_loest_aus(KEY_SHIFT, &"sprinten", KEY_LOCATION_LEFT) and _loest_aus(KEY_SHIFT, &"sprinten", KEY_LOCATION_RIGHT), "beide sprinten")
	Tastenbelegung.belege(&"ducken", 1, "t%d:2" % KEY_SHIFT)
	pruefe(_loest_aus(KEY_SHIFT, &"ducken", KEY_LOCATION_RIGHT) and not _loest_aus(KEY_SHIFT, &"sprinten", KEY_LOCATION_RIGHT), "rechts lässt sich einzeln vergeben")
	pruefe(Tastenbelegung.tastenname("t%d:2" % KEY_SHIFT) == "Umschalt rechts", "und heißt auch so")


func test_menue_nimmt_die_taste_auf() -> void:
	var liste: Tastenliste = Tastenliste.new()
	add_child(liste)
	liste.oeffne()
	(liste.find_child("shop_0", true, false) as Button).pressed.emit()
	pruefe(liste.wartet(), "das Feld wartet")
	await _druecke(KEY_F5)
	pruefe(liste.wartet() and _meldung(liste).contains("fest vergeben"), "eine feste Taste geht nicht")
	await _druecke(KEY_R)
	pruefe(not liste.wartet() and _loest_aus(KEY_R, &"shop"), "R öffnet jetzt den Shop")
	pruefe(_meldung(liste) == "„Shop“ liegt jetzt auf R. „Nachladen“ liegt jetzt auf B.", _meldung(liste))
	(liste.find_child("springen_1", true, false) as Button).pressed.emit()
	var rad: InputEventMouseButton = InputEventMouseButton.new()
	rad.button_index = MOUSE_BUTTON_WHEEL_UP
	rad.pressed = true
	await _schicke(rad)
	pruefe(Tastenbelegung.tasten_von(&"springen")[1] == "m4" and Tastenbelegung.tasten_von(&"platz_wechseln").count("m4") == 0, "das Mausrad auch")
	(liste.find_child("springen_0", true, false) as Button).pressed.emit()
	await _druecke(KEY_ESCAPE)
	pruefe(not liste.wartet() and _loest_aus(KEY_SPACE, &"springen"), "Esc lässt alles, wie es ist")
	(liste.find_child("springen_0", true, false) as Button).pressed.emit()
	await _druecke(KEY_DELETE)
	pruefe(Tastenbelegung.tasten_von(&"springen")[0].is_empty(), "Entf leert das Feld")
	var standard: Button = liste.find_child("TastenStandard", true, false)
	standard.pressed.emit()
	pruefe(_loest_aus(KEY_R, &"shop"), "fragt erst nach")
	standard.pressed.emit()
	pruefe(_loest_aus(KEY_B, &"shop") and _loest_aus(KEY_SPACE, &"springen"), "dann ist alles wieder wie am Anfang")


func _druecke(taste: Key) -> void:
	await _schicke(_ereignis(taste))


## Eingaben kommen erst mit dem nächsten Bild an.
func _schicke(ereignis: InputEvent) -> void:
	Input.parse_input_event(ereignis)
	for i: int in 3:
		await get_tree().process_frame


func _meldung(liste: Tastenliste) -> String:
	return (liste.find_child("TastenMeldung", true, false) as Label).text


static func _loest_aus(taste: Key, aktion: StringName, ort: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> bool:
	return _ereignis(taste, ort).is_action_pressed(aktion)


static func _ereignis(taste: Key, ort: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> InputEventKey:
	var ereignis: InputEventKey = InputEventKey.new()
	ereignis.physical_keycode = taste
	ereignis.location = ort
	ereignis.pressed = true
	return ereignis
