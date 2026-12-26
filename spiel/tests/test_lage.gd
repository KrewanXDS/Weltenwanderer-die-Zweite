extends Testfall
## Lagen anderer Spieler: Draht, Zwischenbilder, Trefferkörper und der Eingabepuffer des Servers.


func test_lage_uebersteht_den_draht() -> void:
	var a: Lage = _lage(Vector3(12.345, 1.5, -48.25))
	a.nr = 7
	a.tempo = Vector3(-7.5, 3.25, 0.5)
	a.gier = -2.5
	a.nick = -0.7
	a.hoehe = 1.2
	a.waffe = 1
	a.laden = 0.5
	a.merkmale = Lage.Merkmal.LEBT | Lage.Merkmal.PATRONEN | Lage.Merkmal.SCHUTZ
	var daten: PackedByteArray = Lage.packe_alle([a, a])
	pruefe(daten.size() == Lage.LAENGE * 2, "Länge %d" % daten.size())
	var n: Lage = Lage.lies_alle(daten)[1]
	pruefe(n.nr == 7 and n.merkmale == a.merkmale and n.waffe == 1, "Zahlen und Schalter")
	pruefe(n.ort.distance_to(a.ort) < 0.001 and n.tempo.distance_to(a.tempo) < 0.01, "Ort und Tempo")
	pruefe(absf(angle_difference(n.gier, a.gier)) < 0.0002 and absf(n.nick - a.nick) < 0.0002, "Blick")
	pruefe(absf(n.hoehe - 1.2) < 0.006 and absf(n.laden - 0.5) < 0.005, "Höhe und Nachladen")
	a.laden = Lage.NICHT
	pruefe(Lage.lies_alle(Lage.packe_alle([a]))[0].laden == Lage.NICHT, "lädt nicht")
	pruefe(Lage.lies_alle(daten.slice(0, 40)).size() == 1, "halbe Pakete schaden nicht")


func test_zwischenbilder() -> void:
	var v: Lagenverlauf = Lagenverlauf.new()
	pruefe(v.bei(5.0) == null, "am Anfang leer")
	v.merke(10, _lage(Vector3.ZERO))
	v.merke(14, _lage(Vector3(4, 0, 0)))
	v.merke(12, _lage(Vector3(99, 0, 0)))
	pruefe(v.bei(11.0).ort.is_equal_approx(Vector3(1, 0, 0)), "dazwischen, Verspätetes zählt nicht: %s" % v.bei(11.0).ort)
	pruefe(v.bei(3.0).ort == Vector3.ZERO and v.bei(50.0).ort == Vector3(4, 0, 0), "außerhalb gilt das nächste Bild")
	var tot: Lage = _lage(Vector3(4, 0, 0))
	tot.merkmale = 0
	v.merke(16, tot)
	v.merke(18, _lage(Vector3(40, 0, 0)))
	pruefe(v.bei(17.0).ort == Vector3(4, 0, 0), "beim Wiedereinstieg kein Gleiten durch die Karte")


func test_trefferkoerper() -> void:
	var steht: Lage = _lage(Vector3.ZERO)
	var kopf: Dictionary = _schuss(steht, 1.65)
	pruefe(kopf.get("kopf", false) and absf(kopf.weit - 9.8) < 0.01, "Kopf: %s" % kopf)
	pruefe(not _schuss(steht, 1.0).get("kopf", true), "Körper")
	pruefe(not _schuss(steht, 0.1).is_empty(), "Füße")
	pruefe(_schuss(steht, 1.9).is_empty() and _schuss(steht, 1.0, 0.4).is_empty(), "knapp vorbei")
	pruefe(Trefferkoerper.treffe(steht, Vector3(0, 1, 10), Vector3(0, 1, 5)).is_empty(), "Wand davor")
	pruefe(Trefferkoerper.treffe(steht, Vector3(0, 1, -10), Vector3(0, 1, -20)).is_empty(), "nach hinten")
	var hockt: Lage = _lage(Vector3.ZERO)
	hockt.hoehe = 1.2
	pruefe(_schuss(hockt, 1.05).get("kopf", false) and _schuss(hockt, 1.5).is_empty(), "geduckt")
	var liegt: Lage = _lage(Vector3.ZERO)
	liegt.hoehe = 0.6
	liegt.gier = PI
	pruefe(_schuss(liegt, 0.35).get("kopf", false) and _schuss(liegt, 0.8).is_empty(), "liegend zeigt der Kopf nach vorn")


func test_server_gleicht_schwankungen_aus() -> void:
	var t: Teilnehmer = Teilnehmer.new()
	t.merke([_eingabe(1)])
	pruefe(t.naechste().is_empty(), "wartet auf die zweite")
	t.merke([_eingabe(1), _eingabe(2)])
	var gerechnet: int = 0
	# Danach kommen die Eingaben stoßweise, drei in jedem dritten Takt
	for takt: int in 60:
		if takt % 3 == 0:
			t.merke([_eingabe(takt + 3), _eingabe(takt + 4), _eingabe(takt + 5)])
		var jetzt: int = t.naechste().size()
		pruefe(jetzt == 1 or (takt == 0 and jetzt == 2), "Takt %d rechnet %d" % [takt, jetzt])
		gerechnet += jetzt
	pruefe(t.letzte_nummer == gerechnet, "keine übersprungen")
	# Wer viel mehr schickt, als Zeit vergeht, gewinnt nichts
	var viele: int = 0
	var nummer: int = 1000
	for takt: int in 120:
		for i: int in 8:
			nummer += 1
			t.merke([_eingabe(nummer)])
		viele += t.naechste().size()
	pruefe(viele <= 120 + Teilnehmer.HOECHSTENS_NACHHOLEN, "120 Takte ergeben %d Eingaben" % viele)


func test_startplaetze_der_testhalle() -> void:
	var karte: Karte = Karte.lade("testhalle")
	add_child(karte)
	var spieler: Spieler = (load("res://spieler/spieler.tscn") as PackedScene).instantiate()
	add_child(spieler)
	await get_tree().physics_frame
	await get_tree().physics_frame
	pruefe(karte.anzahl_startplaetze() >= 8, "genug für eine Runde mit Freunden")
	for i: int in karte.anzahl_startplaetze():
		var platz: Transform3D = karte.startplatz(i)
		spieler.setze_an(platz)
		for takt: int in 30:
			spieler.rechne(Eingabe.new(), 1.0 / 60.0)
		var z: Bewegungszustand = spieler.bewegung.zustand
		pruefe(z.am_boden and absf(z.ort.y) < 0.02 and z.ort.distance_to(platz.origin) < 0.05, "Start %d steht frei: %s" % [i + 1, z.ort])
	var wahl: Startwahl = Startwahl.new()
	for i: int in 20:
		var gegner: Vector3 = karte.startplatz(i % karte.anzahl_startplaetze()).origin + Vector3.UP * 1.6
		var weit: float = wahl.waehle(karte, [gegner], i * 200).origin.distance_to(gegner)
		pruefe(weit > 12.0, "Einstieg nur %.1f m neben dem Gegner" % weit)
	karte.free()


func _lage(ort: Vector3) -> Lage:
	var l: Lage = Lage.new()
	l.ort = ort
	l.merkmale = Lage.Merkmal.LEBT | Lage.Merkmal.AM_BODEN
	return l


func _schuss(lage: Lage, hoehe: float, seite: float = 0.0) -> Dictionary:
	return Trefferkoerper.treffe(lage, Vector3(seite, hoehe, 10), Vector3(seite, hoehe, -10))


func _eingabe(nummer: int) -> Eingabe:
	var e: Eingabe = Eingabe.new()
	e.nummer = nummer
	return e
