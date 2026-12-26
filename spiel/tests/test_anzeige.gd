extends Testfall
## Anzeige in der Runde und Punktetabelle, ohne Server.

const TABELLE: PackedScene = preload("res://oberflaeche/anzeige.tscn")


func _exit_tree() -> void:
	Sitzung.leute = []
	Sitzung.raum = {}
	Sitzung.nr = 0


static func _zeile(nr: int, abschuesse: int, tode: int, team: int = 0, drin: bool = true) -> Array:
	return [nr, "Spieler %d" % nr, abschuesse, tode, 20, false, drin, 0, team, 0, nr > 1]


func test_farben_warnen() -> void:
	pruefe(Lebensanzeige.farbe_fuer(51) == Anzeigestil.WEISS, "über 50 ist alles gut")
	pruefe(Lebensanzeige.farbe_fuer(50) == Anzeigestil.KNAPP and Lebensanzeige.farbe_fuer(25) == Anzeigestil.LEER, "ab 50 gelb, ab 25 rot")
	pruefe(Waffenanzeige.farbe_fuer(8, 30) == Anzeigestil.WEISS and Waffenanzeige.farbe_fuer(7, 30) == Anzeigestil.KNAPP, "ab einem Viertel gelb")
	pruefe(Waffenanzeige.farbe_fuer(0, 30) == Anzeigestil.LEER, "leer ist rot")


func test_hinweis_unter_dem_fadenkreuz() -> void:
	var w: Waffenregel = Waffenregel.new()
	pruefe(Ladeanzeige.hinweis(w).is_empty(), "volles Magazin: nichts im Bild")
	w.magazine[0] = 3
	pruefe(Ladeanzeige.hinweis(w).contains("Nachladen"), "knapp: Taste zum Nachladen")
	w.beginne_nachladen()
	pruefe(Ladeanzeige.hinweis(w) == "Nachladen", "lädt nach")
	w.laden_rest = 0.0
	w.vorraete[0] = 0
	pruefe(Ladeanzeige.hinweis(w).is_empty(), "ohne Vorrat hilft Nachladen nicht")
	w.magazine[0] = 0
	pruefe(Ladeanzeige.hinweis(w) == "Keine Munition mehr", "alles leer")
	w = Waffenregel.new([1, 0])
	w.magazine[0] = 3
	w.beginne_nachladen()
	w.laden_rest *= 0.5
	pruefe(Ladeanzeige.hinweis(w) == "Lädt nach 3/5", "Pumpgun zählt mit: %s" % Ladeanzeige.hinweis(w))
	pruefe(is_equal_approx(Ladeanzeige.anteil(w), 0.7), "und der Balken zeigt das Rohr: %f" % Ladeanzeige.anteil(w))


func test_stand_ohne_teams() -> void:
	var leute: Array = [_zeile(1, 4, 2), _zeile(2, 7, 1), _zeile(3, 4, 2), _zeile(4, 9, 0, 0, false)]
	pruefe(Rundenstand.einzelstand(leute, 1) == [4, 7], "eigene Abschüsse gegen den Besten, wer im Lager steht zählt nicht")
	pruefe(Rundenstand.lage(leute, 1).begins_with("Platz 2 von 3") and Rundenstand.lage(leute, 1).ends_with("Spitze: Spieler 2"), Rundenstand.lage(leute, 1))
	pruefe(Rundenstand.lage(leute, 2).contains("Platz 1 von 3") and Rundenstand.lage(leute, 2).contains("Verfolger"), "vorn steht der Verfolger da")
	pruefe(Rundenstand.lage(leute, 3).begins_with("Platz 2"), "gleich gut ist derselbe Platz")
	pruefe(Rundenstand.lage([_zeile(1, 0, 0)], 1).is_empty(), "allein gibt es keinen Platz")


func test_tabelle_teilt_auf() -> void:
	var leute: Array = [_zeile(1, 2, 0, 2), _zeile(2, 5, 0, 1), _zeile(3, 6, 0, 2), _zeile(4, 5, 3, 1)]
	var nummern: Callable = func(block: Array) -> Array: return block.map(func(t: Array) -> int: return t[0])
	var bloecke: Array = Punktetabelle.teile_auf(leute, 2)
	pruefe(nummern.call(bloecke[0]) == [3, 1] and nummern.call(bloecke[1]) == [2, 4], "eigenes Team links, je Team nach Abschüssen")
	var viele: Array = range(1, 12).map(func(i: int) -> Array: return _zeile(i, i, 0))
	pruefe(Punktetabelle.teile_auf(viele.slice(0, 10), 0).size() == 1, "zehn passen in eine Spalte")
	bloecke = Punktetabelle.teile_auf(viele, 0)
	pruefe(bloecke.size() == 2 and bloecke[0].size() == 6 and bloecke[0][0][0] == 11, "elf stehen in zwei Spalten")


func test_team_und_punkte_im_bild() -> void:
	var anzeige: Anzeige = TABELLE.instantiate()
	add_child(anzeige)
	Sitzung.nr = 1
	Sitzung.raum = {"karte": "calvarienberg", "spielart": "tdm", "phase": Spielserver.Phase.RUNDE, "punkte": [12, 30]}
	Sitzung.leute = range(1, 11).map(func(i: int) -> Array: return _zeile(i, i, 1, 2 if i <= 5 else 1))
	Sitzung.leute_geaendert.emit()
	var texte: Array = anzeige.get_node("%Stand").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	pruefe(texte.find("30") >= 0 and texte.find("30") < texte.find("12"), "eigene Punkte stehen links: %s" % [texte])
	pruefe(texte.has("Team-Deathmatch"), "die Spielart steht dabei")
	var zellen: Array = anzeige.get_node("%Liste").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	pruefe(range(1, 11).all(func(i: int) -> bool: return zellen.has("Spieler %d" % i)), "alle zehn stehen in der Tabelle")
	pruefe(zellen.count("Bot") == 9 and zellen.has("20 ms"), "Bots haben keinen Ping")
	pruefe(zellen.find("Dein Team") < zellen.find("Spieler 1") and zellen.find("Spieler 1") < zellen.find("Gegner"), "man selbst steht links im eigenen Team")
	for i: int in 9:
		anzeige.melde_ausgeschaltet(1, 6, i % 2 == 0, i % 2)
	pruefe(anzeige.get_node("%Verlauf").get_child_count() == Abschussliste.ZEILEN, "die Abschussliste bleibt kurz")
	anzeige.free()


func test_jede_waffe_hat_einen_umriss() -> void:
	for waffe: Waffendaten in Waffenregel.WAFFEN:
		pruefe(Waffensymbole.bild(waffe.kennung) != null, "%s hat einen Umriss" % waffe.anzeigename)


func test_zeigt_die_getragenen_waffen() -> void:
	var anzeige: Waffenanzeige = Waffenanzeige.new()
	add_child(anzeige)
	var w: Waffenregel = Waffenregel.new([2, 5] as Array[int])
	w.platz = 1
	anzeige.zeige(w)
	pruefe((anzeige.get_child(0).get_child(1) as TextureRect).texture == Waffensymbole.bild(Waffenregel.WAFFEN[2].kennung), "die andere Waffe steht klein darüber")
	pruefe(anzeige.get_child(0).visible and not anzeige.get_child(1).visible, "die Waffe in der Hand steht nur groß da")
	pruefe(anzeige.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == Waffenregel.WAFFEN[5].anzeigename), "mit ihrem Namen")
	anzeige.free()
