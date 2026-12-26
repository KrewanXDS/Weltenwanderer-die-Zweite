extends Testfall
## Nachladen und Durchladen im Bild: Die Teile bewegen sich, die Hand springt nicht, am Ende steht alles in Ruhe.

const TAKT: float = 1.0 / 60.0


func test_jede_waffe_laedt_ohne_spruenge() -> void:
	for nr: int in range(Waffenregel.WAFFEN.size()).filter(Waffenmodell.gibt_es):
		if Waffenregel.WAFFEN[nr].ist_nahkampf():
			continue
		var m: Waffenmodell = _baue(nr)
		for taktisch: bool in [true, false]:
			var plan: Ladeplan = Ladeplan.fuer(m.waffe, taktisch)
			var alt: Vector3 = Vector3.INF
			var groesster: float = 0.0
			for i: int in roundi(m.waffe.nachladen / TAKT) + 1:
				m.bewege_teile(plan, minf(1.0, i * TAKT / m.waffe.nachladen), not taktisch, 9.0)
				var hand: Vector3 = m.links.transform * m.art.hand
				if alt.is_finite():
					groesster = maxf(groesster, alt.distance_to(hand))
				alt = hand
			pruefe(groesster < 0.12, "%s: Die Hand springt um %.3f m" % [m.waffe.anzeigename, groesster])
		m.bewege_teile(null, 0.0, false, 9.0)
		for name: StringName in Waffenmodell.LADETEILE:
			if m.teile.has(name):
				pruefe(m.teile[name].transform.is_equal_approx(m.ruhe[name]), "%s: %s bleibt verschoben" % [m.waffe.anzeigename, name])
				pruefe(m.teile[name].visible == (name != Waffenmodell.LOSE), "%s: %s ist falsch zu sehen" % [m.waffe.anzeigename, name])
		m.free()


func test_revolver_steckt_drei_paare() -> void:
	var m: Waffenmodell = _baue(5)
	var plan: Ladeplan = Ladeplan.fuer(m.waffe, false)
	for fall: Array in [[0.2, 3, false], [0.4, 0, true], [0.5, 1, false], [0.6, 2, false], [0.7, 3, false]]:
		m.bewege_teile(plan, fall[0], true, 9.0)
		var paare: int = [&"patronen_1", &"patronen_2", &"patronen_3"].filter(func(n: StringName) -> bool: return m.teile[n].visible).size()
		pruefe(paare == fall[1], "Bei %.1f stecken %d Paare statt %d" % [fall[0], paare, fall[1]])
		pruefe(m.teile[Waffenmodell.LOSE].visible == fall[2], "Bei %.1f: Patronen in der Hand" % fall[0])
		pruefe(m.teile[&"trommel"].position.x < m.ruhe[&"trommel"].origin.x - 0.03, "Bei %.1f ist die Trommel heraus" % fall[0])
	pruefe(plan.auswurf().values() == [6], "sechs Hülsen fallen heraus")
	m.free()


func test_doppelflinte_kippt() -> void:
	var m: Waffenmodell = _baue(8)
	var plan: Ladeplan = Ladeplan.fuer(m.waffe, false)
	m.bewege_teile(plan, 0.4, true, 9.0)
	pruefe(m.teile[&"laeufe"].rotation.x < -0.6 and not m.teile[&"patrone_r"].visible, "Läufe unten und leer")
	m.bewege_teile(plan, 0.55, true, 9.0)
	pruefe(m.teile[&"patrone_r"].visible and not m.teile[&"patrone_l"].visible, "Erst steckt die rechte Patrone")
	pruefe(plan.auswurf().values() == [2], "zwei Hülsen fallen heraus")
	m.free()


func test_pumpgun_repetiert_nach_dem_schuss() -> void:
	var m: Waffenmodell = _baue(1)
	m.bewege_teile(null, 0.0, false, 0.1)
	pruefe(m.teile[&"pumpe"].transform.is_equal_approx(m.ruhe[&"pumpe"]), "Beim Knall steht der Vorderschaft noch")
	m.bewege_teile(null, 0.0, false, 0.41)
	var weg: float = m.teile[&"pumpe"].position.z - m.ruhe[&"pumpe"].origin.z
	pruefe(weg > 0.07, "Danach geht er zurück: %.3f m" % weg)
	pruefe(is_equal_approx(m.links.position.z, weg), "Die linke Hand zieht ihn")
	m.bewege_teile(null, 0.0, false, 0.7)
	pruefe(m.teile[&"pumpe"].transform.is_equal_approx(m.ruhe[&"pumpe"]), "und ist vor dem nächsten Schuss wieder vorn")
	pruefe(m.art.verschluss_nach + m.art.verschluss_dauer < m.waffe.pause(), "Durchladen passt in die Schusspause")
	m.free()


func test_trommel_dreht_eine_kammer_weiter() -> void:
	var m: Waffenmodell = _baue(5)
	m.bewege_teile(null, 0.0, false, 0.06)
	pruefe(absf(absf(m.teile[&"trommel"].rotation.z) - PI / 6.0) < 0.01, "auf halbem Weg: %f" % m.teile[&"trommel"].rotation.z)
	m.free()


func _baue(nr: int) -> Waffenmodell:
	var m: Waffenmodell = Waffenmodell.baue(nr, Waffenmodell.HAENDE_ICH)
	add_child(m)
	return m


func test_maschinengewehr_tauscht_unter_offenem_deckel() -> void:
	var m: Waffenmodell = _baue(_nummer(&"hornisse"))
	var plan: Ladeplan = Ladeplan.fuer(m.waffe, false)
	m.bewege_teile(plan, 0.34, true, 9.0)
	pruefe(absf(m.teile[&"deckel"].rotation.x) > 1.0, "Der Deckel steht offen")
	pruefe(m.teile[&"magazin"].position.distance_to(m.ruhe[&"magazin"].origin) > 0.15, "Der Kasten ist weg")
	m.bewege_teile(plan, 0.75, true, 9.0)
	pruefe(is_zero_approx(m.teile[&"deckel"].rotation.x), "Danach ist der Deckel zu")
	m.free()


func test_scharfschuetzengewehr_repetiert_mit_rechts() -> void:
	var m: Waffenmodell = _baue(_nummer(&"falkenauge"))
	var ruhe: Transform3D = m.ruhe[&"verschluss"]
	m.bewege_teile(null, 0.0, false, 0.1)
	pruefe(m.teile[&"verschluss"].transform.is_equal_approx(ruhe), "Beim Knall ist die Kammer zu")
	var weg: float = 0.0
	var hand: float = 0.0
	for i: int in 90:
		m.bewege_teile(null, 0.0, false, i * TAKT)
		weg = maxf(weg, m.teile[&"verschluss"].position.z - ruhe.origin.z)
		hand = maxf(hand, m.rechts.position.length())
	pruefe(weg > 0.07, "Danach gleitet sie zurück: %.3f m" % weg)
	pruefe(hand > 0.05, "Die rechte Hand greift zum Kammerstängel")
	pruefe(m.teile[&"verschluss"].transform.is_equal_approx(ruhe) and m.rechts.position.length() < 0.001, "Am Ende liegt alles wieder in Ruhe")
	m.free()


func _nummer(kennung: StringName) -> int:
	for nr: int in Waffenregel.WAFFEN.size():
		if Waffenregel.WAFFEN[nr].kennung == kennung:
			return nr
	return -1
