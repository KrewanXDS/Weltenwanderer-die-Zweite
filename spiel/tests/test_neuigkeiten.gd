extends Rundentest
## Die Patch Notes im Hauptmenü: Datei lesen, Bilder vorhanden, Weg über Karte und Megafon.

const MENUE: String = "res://oberflaeche/hauptmenue.tscn"
const PROBE: String = """# Neuigkeiten

Erklärung.
- kein Punkt

## 02.01.2027: Zwei: Teile
<!-- Version: 0.1.70 · Zeit: 03.01.2027 09:05 -->
<!-- Art: Balance · Von: DerSigi · Bild: shop, karten/calvarienberg -->

- **Fett:** Text [1]
- Ohne Fett

## 26.12.2026: Ohne Angaben

- **A:** B
"""


func test_lesen() -> void:
	var liste: Array[Neuigkeiten.Update] = Neuigkeiten.lies(PROBE)
	pruefe(liste.size() == 2, "zwei Updates")
	var u: Neuigkeiten.Update = liste[0]
	pruefe(u.titel == "Zwei: Teile" and u.tag == "3. Januar 2027" and u.uhr == "09:05" and u.version == "0.1.70", "Kopf: %s, %s, %s, %s" % [u.titel, u.tag, u.uhr, u.version])
	pruefe(u.art == "Balance" and u.von == "DerSigi" and u.bilder == PackedStringArray(["shop", "karten/calvarienberg"]), "Angaben")
	pruefe(u.punkte.size() == 2 and u.bild(1) != null and u.bild(2) == null, "Punkte und Bilder")
	pruefe(liste[1].tag == "26. Dezember 2026" and liste[1].art == "Verbesserung" and liste[1].von == "Krewan" and liste[1].uhr.is_empty(), "ohne Angaben gilt das Übliche")
	pruefe(Neuigkeitenseite.bbcode(u.punkte[0]) == "[b][color=#eef4ef]Fett:[/color][/b] Text [lb]1]", Neuigkeitenseite.bbcode(u.punkte[0]))


func test_echte_datei() -> void:
	pruefe(Neuigkeiten.alle().size() >= 18, "alle bisherigen Updates sind da")
	for u: Neuigkeiten.Update in Neuigkeiten.alle():
		pruefe(not u.titel.is_empty() and not u.tag.is_empty() and not u.punkte.is_empty(), "%s ist vollständig" % u.titel)
		pruefe(u.art in Neuigkeiten.ARTEN, "%s: Art „%s“ gibt es nicht" % [u.titel, u.art])
		for name: String in u.bilder:
			pruefe(ResourceLoader.exists(Neuigkeiten.bildpfad(name)), "%s: Bild %s fehlt" % [u.titel, name])


func test_weg_im_menue() -> void:
	get_tree().change_scene_to_file(MENUE)
	if not await warte_bis(func() -> bool: return get_tree().current_scene is Hauptmenue):
		pruefe(false, "Menü öffnet sich")
		return
	var karte: Button = _teil("NeuesteKarte")
	var seite: Neuigkeitenseite = _teil("Neuigkeitenseite")
	pruefe(karte.visible and not seite.visible, "die Karte steht auf der Seite Spielen")
	pruefe(karte.get_viewport_rect().encloses(karte.get_global_rect()) and karte.size.y > 200.0, "die Karte liegt ganz im Bild: %s" % karte.get_global_rect())
	karte.pressed.emit()
	await takte(2)
	pruefe(seite.visible and not karte.visible and not (_teil("Spielseite") as Control).visible, "ein Klick öffnet die Neuigkeiten")
	pruefe(_ueberschrift(seite) == Neuigkeiten.alle()[0].titel, "zuerst das neueste")
	_druecke_taste(KEY_DOWN)
	pruefe(await warte_bis(func() -> bool: return _ueberschrift(seite) == Neuigkeiten.alle()[1].titel, 60), "Pfeil nach unten zeigt das nächste")
	var gedrueckt: int = seite.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.button_pressed).size()
	pruefe(gedrueckt == 1, "nur eins ist markiert")
	_druecke_taste(KEY_ESCAPE)
	pruefe(await warte_bis(func() -> bool: return karte.visible and not seite.visible, 60), "Escape führt zurück")
	(_teil("Neuigkeiten") as Button).pressed.emit()
	await takte(2)
	pruefe(seite.visible and _ueberschrift(seite) == Neuigkeiten.alle()[0].titel, "das Megafon öffnet wieder beim neuesten")
	get_tree().unload_current_scene()
	await takte(2)


func _teil(name_teil: String) -> Node:
	return get_tree().current_scene.get_node("%" + name_teil)


func _ueberschrift(seite: Neuigkeitenseite) -> String:
	return (seite.find_child("Titel", true, false) as Label).text


func _druecke_taste(taste: Key) -> void:
	for unten: bool in [true, false]:
		var ereignis: InputEventKey = InputEventKey.new()
		ereignis.keycode = taste
		ereignis.physical_keycode = taste
		ereignis.pressed = unten
		Input.parse_input_event(ereignis)
