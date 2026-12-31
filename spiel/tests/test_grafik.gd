extends Testfall
## Grafikstufen, die Stufe "Auto" und die Bildrate.


func _exit_tree() -> void:
	Einstellungen.eigene_grafik = {}
	Einstellungen.auto_stufe = "hoch"
	Einstellungen.mindestrate = 45
	Einstellungen.bildgrenze = 0
	Einstellungen.setze(&"grafikstufe", Grafik.AUTO)


func test_stufen_sind_vollstaendig() -> void:
	for stufe: String in Grafik.STUFEN:
		var satz: Dictionary = Grafik.STUFEN[stufe]
		pruefe(Grafik.vollstaendig(satz) == satz, "%s liegt in den Grenzen" % stufe)
	pruefe(Grafik.vollstaendig({"gras": 0.0}).gras == Grafik.STUFEN.niedrig.gras, "niemand sieht durch weniger Gras mehr")
	pruefe(Grafik.vollstaendig({"msaa": 3, "weite": "weit"}) == Grafik.STUFEN.hoch, "Unsinn wird zu Hoch")


func test_stufe_wirkt_auf_bild_sonne_und_umgebung() -> void:
	var sonne: DirectionalLight3D = DirectionalLight3D.new()
	sonne.directional_shadow_max_distance = 130.0
	sonne.directional_shadow_split_1 = 0.1
	add_child(sonne)
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = Environment.new()
	welt.environment.ssao_enabled = true
	add_child(welt)
	Grafik.waehle("niedrig")
	pruefe(is_equal_approx(get_viewport().scaling_3d_scale, 0.75) and get_viewport().msaa_3d == Viewport.MSAA_DISABLED, "kleineres Bild")
	pruefe(sonne.directional_shadow_max_distance == 90.0 and not welt.environment.ssao_enabled, "kürzere Schatten, keine in Ecken")
	pruefe(is_equal_approx(sonne.directional_shadow_split_1 * 90.0, 13.0), "der nahe Schatten bleibt gleich scharf")
	Grafik.waehle("hoch")
	pruefe(is_equal_approx(get_viewport().scaling_3d_scale, 1.0) and sonne.directional_shadow_max_distance == 170.0 and welt.environment.ssao_enabled, "und wieder zurück")
	pruefe(not welt.environment.ssr_enabled, "was die Karte nicht hat, kommt nicht dazu")


func test_eigene_stufe() -> void:
	Grafik.waehle("mittel")
	Grafik.setze_wert("gras", 1.5)
	pruefe(Einstellungen.grafikstufe == Grafik.EIGENE and Grafik.werte.gras == 1.5 and Grafik.werte.msaa == 2, "beginnt mit der laufenden Stufe")
	Grafik.waehle("niedrig")
	Grafik.waehle(Grafik.EIGENE)
	pruefe(Grafik.werte.gras == 1.5, "bleibt gespeichert")


func test_automatik() -> void:
	var a: Bildautomatik = Bildautomatik.new()
	pruefe(_laeuft(a, "hoch", 40.0, 25.0, 4.0) == "hoch", "ein kurzer Einbruch zählt nicht")
	pruefe(_laeuft(a, "hoch", 60.0, 16.0, 1.0) == "hoch", "erholt")
	pruefe(_laeuft(a, "hoch", 40.0, 25.0, 5.0) == "mittel", "dauerhaft zu langsam")
	pruefe(_laeuft(a, "mittel", 60.0, 5.0, 60.0) == "mittel", "die zu langsame Stufe kommt nicht wieder")
	pruefe(_laeuft(a, "niedrig", 60.0, 16.0, 60.0) == "niedrig", "ohne Luft bleibt es")
	pruefe(_laeuft(a, "niedrig", 60.0, 5.0, 21.0) == "mittel", "mit viel Luft geht es höher")
	pruefe(_laeuft(a, "niedrig", 10.0, 90.0, 60.0) == "niedrig", "tiefer geht es nicht")
	Einstellungen.bildgrenze = 30
	pruefe(Grafik.mindestens() <= 27.0, "eine Grenze von 30 ist nicht zu langsam")


func test_menue() -> void:
	var seite: Einstellungsseite = Einstellungsseite.new()
	add_child(seite)
	seite.zeige(Einstellungsseite.Bereich.GRAFIK)
	(seite.find_child("stufe_mittel", true, false) as Button).pressed.emit()
	var msaa: OptionButton = seite.find_child("msaa", true, false)
	pruefe(Einstellungen.grafikstufe == "mittel" and msaa.text == "2-fach", "die Stufe zeigt ihre Werte: %s" % msaa.text)
	msaa.item_selected.emit(3)
	pruefe(Grafik.werte.msaa == 8 and (seite.find_child("stufe_eigene", true, false) as Button).button_pressed, "ein Einzelwert führt zu Eigene")
	(seite.find_child("weite", true, false) as HSlider).value = 200.0
	pruefe(Grafik.werte.weite == 200, "der Regler wirkt")
	pruefe(Bildratenanzeige.farbe(29) != Bildratenanzeige.farbe(49) and Bildratenanzeige.farbe(50) == Color.WHITE, "Farben wie früher")


func test_schatten_des_calvarienbergs() -> void:
	var haus: Node = (load("res://karten/calvarienberg/haus.glb") as PackedScene).instantiate()
	var doppelt: int = 0
	var schatten: int = 0
	for n: MeshInstance3D in haus.find_children("*", "MeshInstance3D", true, false):
		if n.name.ends_with("_schatten"):
			schatten += 1
			doppelt += int(n.mesh.get_surface_count() > 2)
			pruefe(n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "%s ist nur Schatten" % n.name)
	pruefe(schatten > 50 and doppelt == 0, "ein Netz je Schatten: %d, %d zu groß" % [schatten, doppelt])
	haus.free()


func _laeuft(a: Bildautomatik, stufe: String, bildrate: float, last: float, sekunden: float) -> String:
	for i: int in roundi(sekunden * 2.0):
		stufe = a.pruefe(stufe, bildrate, last, 45.0, 0.5)
	return stufe
