extends Testfall
## Prüft, dass jeder Klang vorhanden ist, den das Spiel abspielt.

const NAMEN: Array[StringName] = [
	&"grenzer", &"stechling", &"leer", &"waffe_ziehen", &"schritt", &"landung", &"beton", &"papier", &"stahl", &"koerper",
	&"klapp_faellt", &"klapp_steht", &"treffer_leben", &"treffer_kopf", &"treffer_kill", &"knopf", &"knopf_gross", &"knopf_drauf",
]
## Klänge, die sich schnell wiederholen, brauchen mehrere Fassungen
const WECHSELND: Array[StringName] = [&"grenzer", &"stechling", &"schritt", &"beton", &"papier", &"stahl", &"treffer_leben"]


func test_alle_klaenge_sind_da() -> void:
	for name: StringName in NAMEN:
		pruefe(not Klang._suche(name).is_empty(), "%s fehlt" % name)
	for name: StringName in WECHSELND:
		pruefe(Klang._suche(name).size() >= 2, "%s hat nur eine Fassung" % name)


func test_nachladen_klingt_je_waffe_eigen() -> void:
	var namen: Dictionary[StringName, bool] = {}
	for gewehr: bool in [true, false]:
		for taktisch: bool in [true, false]:
			var liste: Dictionary[float, StringName] = Ladeplan.new(gewehr, taktisch).klaenge()
			pruefe(liste.size() == (2 if taktisch else 3), "%d Klänge" % liste.size())
			for punkt: float in liste:
				namen[liste[punkt]] = true
	pruefe(namen.size() == 6, "je Waffe drei eigene Klänge: %s" % [namen.keys()])
	for name: StringName in namen:
		pruefe(not Klang._suche(name).is_empty(), "%s fehlt" % name)


func test_huelsen_fallen_lautlos() -> void:
	var boden: StaticBody3D = StaticBody3D.new()
	var form: CollisionShape3D = CollisionShape3D.new()
	form.shape = WorldBoundaryShape3D.new()
	boden.add_child(form)
	add_child(boden)
	var wirkung: Wirkung = Wirkung.new()
	add_child(wirkung)
	await get_tree().physics_frame
	wirkung.wirf_huelse(Vector3(0, 1.5, 0), Basis.IDENTITY, Vector3.ZERO, 0.045)
	var huelse: Huelse = wirkung._huelsen[0]
	for i: int in 120:
		huelse._process(1.0 / 60.0)
	pruefe(huelse._liegt, "Hülse liegt am Boden")
	pruefe(find_children("*", "AudioStreamPlayer3D", true, false).is_empty(), "kein Geräusch beim Aufprall")


func test_trefferklang() -> void:
	pruefe(Anzeige.trefferklang({"kopf": false}) == &"treffer_leben", "Körper")
	pruefe(Anzeige.trefferklang({"kopf": true}) == &"treffer_kopf", "Kopf")
	pruefe(Anzeige.trefferklang({"kopf": true, "umgefallen": true}) == &"treffer_kill", "ausgeschaltet")
