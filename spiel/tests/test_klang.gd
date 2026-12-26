extends Testfall
## Prüft, dass jeder Klang vorhanden ist, den das Spiel abspielt.

const NAMEN: Array[StringName] = [
	&"grenzer", &"stechling", &"schritt", &"schritt_fremd", &"landung", &"schaden", &"stahl", &"klapp_treffer", &"klapp_faellt", &"klapp_steht",
	&"treffer_leben", &"treffer_kopf", &"treffer_kill", &"tuer_auf", &"tuer_zu", &"knopf", &"knopf_gross", &"knopf_drauf",
	&"messer_hieb", &"messer_stich", &"messer_treffer", &"messer_wand", &"messer_ziehen",
]
## Klänge, die sich schnell wiederholen, brauchen mehrere Fassungen
const WECHSELND: Array[StringName] = [&"grenzer", &"stechling", &"schritt", &"schritt_fremd", &"schaden", &"treffer_leben"]


func test_alle_klaenge_sind_da() -> void:
	for name: StringName in NAMEN:
		pruefe(not Klang._suche(name).is_empty(), "%s fehlt" % name)
	for name: StringName in WECHSELND:
		pruefe(Klang._suche(name).size() >= 2, "%s hat nur eine Fassung" % name)


func test_nachladen_klingt_je_waffe_eigen() -> void:
	for nr: int in range(Waffenregel.WAFFEN.size()).filter(Waffenmodell.gibt_es):
		var waffe: Waffendaten = Waffenregel.WAFFEN[nr]
		if waffe.ist_nahkampf():
			continue
		for taktisch: bool in [true, false]:
			var liste: Dictionary[float, StringName] = Ladeplan.fuer(waffe, taktisch).klaenge()
			pruefe(not liste.is_empty(), "%s lädt lautlos" % waffe.anzeigename)
			for punkt: float in liste:
				pruefe(not Klang._suche(liste[punkt]).is_empty(), "%s: %s fehlt" % [waffe.anzeigename, liste[punkt]])
		var durchladen: StringName = Bauart.von(waffe.kennung).verschluss_klang
		pruefe(durchladen.is_empty() or not Klang._suche(durchladen).is_empty(), "%s: %s fehlt" % [waffe.anzeigename, durchladen])
		pruefe(Klang._suche(waffe.kennung).size() >= 2, "%s braucht mehrere Schussklänge" % waffe.anzeigename)
	pruefe(Ladeplan.fuer(Waffenregel.WAFFEN[0], false).klaenge().values() != Ladeplan.fuer(Waffenregel.WAFFEN[3], false).klaenge().values(), "P9 und AR-556 klingen verschieden")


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


func test_nur_stahl_und_klappscheibe_klingen_beim_einschlag() -> void:
	var kamera: Camera3D = Camera3D.new()
	add_child(kamera)
	var wirkung: Wirkung = Wirkung.new()
	add_child(wirkung)
	var karte: Karte = Karte.lade("testhalle")
	add_child(karte)
	for fall: Array in [["Papier10", 0], ["Stahl15", 1], ["Klapp10", 1]]:
		var ziel: Ziel = karte.get_node("Ziele/" + str(fall[0]))
		# Zwei Schrotkörner auf demselben Ziel klingen nur einmal
		var korn: Dictionary = {"ort": Vector3(0, 0, -5), "normale": Vector3.BACK, "koerper": ziel.koerper[0]}
		var strahlen: Array[Dictionary] = [korn, korn]
		wirkung.zeige_schuss(strahlen, Vector3.ZERO)
		var klaenge: Array[Node] = wirkung.find_children("*", "AudioStreamPlayer3D", true, false)
		pruefe(klaenge.size() == fall[1], "%s: %d Klänge" % [fall[0], klaenge.size()])
		for k: Node in klaenge:
			k.free()


func test_entfernung_wie_im_alten_spiel() -> void:
	pruefe(is_equal_approx(Klang.abfall(25.0, Klang.WEITE_SCHUSS), 0.5), "Schuss in 25 m halb so laut")
	pruefe(Klang.abfall(500.0, Klang.WEITE_ENDLOS) == 1.0, "ohne Abfall")
	add_child(Camera3D.new())
	for fall: Array in [[10.0, 1], [80.0, 2], [150.0, 1]]:
		var ort: Node3D = Node3D.new()
		add_child(ort)
		Klang.spiele_am_ort(&"grenzer", Vector3(0, 0, -fall[0]), ort)
		pruefe(ort.get_child_count() == fall[1], "%d m: %d Aufnahmen" % [fall[0], ort.get_child_count()])


func test_kein_nachhall() -> void:
	for bus: StringName in [Klang.SCHUESSE, Klang.UMGEBUNG, Klang.EIGENES]:
		pruefe(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(bus)) == 0, "%s läuft ohne Hall" % bus)


func test_jede_gruppe_hat_ihren_regler() -> void:
	for fall: Array in [[&"laut_schuesse", Klang.SCHUESSE], [&"laut_umgebung", Klang.UMGEBUNG], [&"laut_eigenes", Klang.EIGENES]]:
		var vorher: float = Einstellungen.lies(fall[0])
		Einstellungen.setze(fall[0], 0.5)
		pruefe(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(fall[1])), 0.25), "%s wirkt im Quadrat" % fall[0])
		Einstellungen.setze(fall[0], vorher)
	Einstellungen.wende_an()
	pruefe(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.8), "die Vorgabe klingt so laut wie vorher")


func test_wer_wohin_gehoert() -> void:
	add_child(Camera3D.new())
	var ort: Node3D = Node3D.new()
	add_child(ort)
	Klang.spiele(&"schritt", ort)
	Klang.spiele(&"grenzer", ort, 0.0, 0.0, Klang.SCHUESSE)
	Klang.spiele_am_ort(&"schritt_fremd", Vector3(0, 0, -5), ort)
	Klang.spiele_am_ort(&"grenzer", Vector3(0, 0, -5), ort, 0.0, Klang.WEITE_SCHUSS, Klang.SCHUESSE)
	var busse: Array = ort.get_children().map(func(k: Node) -> StringName: return k.get(&"bus"))
	pruefe(busse == [Klang.EIGENES, Klang.SCHUESSE, Klang.UMGEBUNG, Klang.SCHUESSE], str(busse))
