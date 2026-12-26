extends Testfall
## Prüft die Bewegung gegen die Zahlen aus SPIELREGELN.md, Abschnitt 1.

const DT: float = 1.0 / 60.0

var _spieler: Spieler


func _enter_tree() -> void:
	_kiste(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_spieler = (load("res://spieler/spieler.tscn") as PackedScene).instantiate()
	add_child(_spieler)


func test_gehtempo_und_ducken() -> void:
	await _bereit()
	_laufe(90, Vector2(0, 1))
	_nah(_flach(), 4.8 * 1.05, 0.02, "Gehen auf gebautem Boden")
	_laufe(1, Vector2(0, 1), Eingabe.Taste.DUCKEN)
	_laufe(60, Vector2(0, 1))
	_nah(_flach(), 2.4 * 1.05, 0.02, "geduckt")
	_laufe(1, Vector2(0, 1), Eingabe.Taste.LIEGEN)
	_laufe(90, Vector2(0, 1))
	_nah(_flach(), 1.0 * 1.05, 0.02, "liegend")


func test_sprint_baut_sich_auf() -> void:
	await _bereit()
	_laufe(60, Vector2(0, 1))
	_laufe(24, Vector2(0, 1), Eingabe.Taste.SPRINTEN)
	pruefe(_flach() < 7.0, "nach 0,4 s noch nicht voll: %.2f" % _flach())
	_laufe(60, Vector2(0, 1), Eingabe.Taste.SPRINTEN)
	_nah(_flach(), 7.68 * 1.05, 0.03, "voller Sprint")
	_laufe(60, Vector2(0, -1), Eingabe.Taste.SPRINTEN)
	_nah(_flach(), 4.8 * 1.05, 0.02, "rückwärts kein Sprint")
	_laufe(90, Vector2(0, 1), Eingabe.Taste.SPRINTEN | Eingabe.Taste.ZIELEN)
	_nah(_flach(), 4.8 * 1.05 * 0.6, 0.02, "Zielen verhindert Sprint und bremst")


func test_sprunghoehe_und_dauer() -> void:
	await _bereit()
	var hoechste: float = 0.0
	var takte: int = 1
	_laufe(1, Vector2.ZERO, Eingabe.Taste.SPRINGEN)
	while not _zustand().am_boden and takte < 200:
		hoechste = maxf(hoechste, _zustand().ort.y)
		_laufe(1)
		takte += 1
	_nah(hoechste, 1.09, 0.06, "Höhe")
	_nah(takte * DT, 0.66, 0.04, "Zeit in der Luft")


func test_sprung_puffer_und_nachfrist() -> void:
	await _bereit()
	_laufe(1, Vector2.ZERO, Eingabe.Taste.SPRINGEN)
	_laufe(33)
	pruefe(not _zustand().am_boden, "kurz vor der Landung noch in der Luft")
	_laufe(1, Vector2.ZERO, Eingabe.Taste.SPRINGEN)
	_laufe(12)
	pruefe(_zustand().ort.y > 0.3, "zu früh gedrückt, springt trotzdem: %.2f" % _zustand().ort.y)


func test_haltung_dauer_und_auge() -> void:
	await _bereit()
	_laufe(1, Vector2.ZERO, Eingabe.Taste.DUCKEN)
	_laufe(10)
	var h: float = _zustand().hoehe
	pruefe(h > 1.3 and h < 1.7, "nach 0,18 s auf halbem Weg: %.2f" % h)
	_laufe(11)
	_nah(_zustand().hoehe, 1.2, 0.001, "geduckt nach 0,36 s")
	_nah(_spieler.auge().y - _zustand().ort.y, 1.1, 0.001, "Augenhöhe geduckt")
	_nah(Bewegung.WERTE.auge_bei(1.5), 1.375, 0.001, "Augenhöhe dazwischen linear")
	_nah(Bewegung.WERTE.tempo_bei(0.9), 1.7, 0.001, "Tempo zwischen Liegen und Ducken")


func test_kein_platz_zum_aufstehen() -> void:
	_kiste(Vector3(0, 1.8, 0), Vector3(3, 1, 3))
	await _bereit(Vector3(0, 0.01, 3))
	_laufe(1, Vector2.ZERO, Eingabe.Taste.DUCKEN)
	_laufe(80, Vector2(0, 1))
	pruefe(absf(_zustand().ort.z) < 1.0, "geduckt unter der Decke: z %.2f" % _zustand().ort.z)
	_laufe(1, Vector2.ZERO, Eingabe.Taste.DUCKEN)
	_laufe(40)
	_nah(_zustand().hoehe, 1.2, 0.001, "bleibt geduckt")


func test_rutschen() -> void:
	await _bereit()
	_laufe(120, Vector2(0, 1), Eingabe.Taste.SPRINTEN)
	_laufe(1, Vector2(0, 1), Eingabe.Taste.SPRINTEN | Eingabe.Taste.DUCKEN)
	pruefe(_zustand().rutscht, "rutscht")
	_nah(_flach(), 7.68 * 1.05 * 1.3, 0.2, "Starttempo")
	var takte: int = 0
	while _zustand().rutscht and takte < 200:
		_laufe(1, Vector2(0, 1))
		takte += 1
	pruefe(takte * DT > 1.0 and takte * DT < 1.4, "Dauer %.2f s" % (takte * DT))
	pruefe(_zustand().haltung == Bewegung.Haltung.DUCKEN, "danach geduckt")


func test_ohne_anlauf_nur_ducken() -> void:
	await _bereit()
	_laufe(12, Vector2(0, 1), Eingabe.Taste.SPRINTEN)
	_laufe(1, Vector2(0, 1), Eingabe.Taste.SPRINTEN | Eingabe.Taste.DUCKEN)
	pruefe(not _zustand().rutscht, "rutscht nicht")


func test_treppe_hinauf_und_hinunter() -> void:
	for stufe: int in 10:
		_kiste(Vector3(0, 0.1 + stufe * 0.1, -5), Vector3(3, 0.2 + stufe * 0.2, 8.0 - stufe * 0.6))
	# Zehn Stufen von je 20 cm, Auftritt 30 cm, danach dieselbe Treppe hinunter
	await _bereit(Vector3(0, 0.01, 2))
	var hoechste: float = 0.0
	var luft: int = 0
	for takt: int in 200:
		_laufe(1, Vector2(0, 1))
		hoechste = maxf(hoechste, _zustand().ort.y)
		luft += 0 if _zustand().am_boden else 1
	pruefe(hoechste > 1.9, "oben angekommen: %.2f m" % hoechste)
	pruefe(luft == 0, "%d Takte in der Luft" % luft)
	pruefe(_zustand().ort.z < -9.5, "drüben: z %.2f" % _zustand().ort.z)
	_nah(_zustand().ort.y, 0.0, 0.02, "wieder unten")


func test_stufe_45_ja_50_nein() -> void:
	_kiste(Vector3(0, 0.215, -3), Vector3(4, 0.43, 2))
	_kiste(Vector3(20, 0.25, -3), Vector3(4, 0.5, 2))
	await _bereit()
	_laufe(40, Vector2(0, 1))
	_nah(_zustand().ort.y, 0.43, 0.03, "43 cm geht ohne Sprung")
	_versetze(Vector3(20, 0.01, 0))
	_laufe(60, Vector2(0, 1))
	_nah(_zustand().ort.y, 0.0, 0.02, "50 cm nicht")


func test_klettern() -> void:
	_kiste(Vector3(0, 0.95, -3), Vector3(4, 1.9, 2))
	_kiste(Vector3(20, 1.0, -3), Vector3(4, 2.0, 2))
	await _bereit()
	_laufe(60, Vector2(0, 1))
	_laufe(1, Vector2(0, 1), Eingabe.Taste.SPRINGEN)
	pruefe(_zustand().klettert, "greift die Kante bei 1,9 m")
	_nah(_zustand().kletter_dauer, 0.22 + 1.9 * 0.12, 0.01, "Dauer")
	_laufe(30, Vector2(0, 1))
	_nah(_zustand().ort.y, 1.9, 0.02, "steht oben")
	_versetze(Vector3(20, 0.01, 0))
	_laufe(60, Vector2(0, 1))
	_laufe(1, Vector2(0, 1), Eingabe.Taste.SPRINGEN)
	pruefe(not _zustand().klettert, "2,0 m sind vom Boden aus zu hoch")


func test_gleitet_an_der_wand_entlang() -> void:
	_kiste(Vector3(0, 1.5, -1), Vector3(60, 3, 1))
	await _bereit()
	# 45 Grad gegen die Wand: Der Anteil längs der Wand bleibt mindestens erhalten
	var start: float = _zustand().ort.x
	_laufe(60, Vector2(1, 1))
	var weit: float = _zustand().ort.x - start
	pruefe(weit > 3.0, "in 1 s %.2f m längs der Wand" % weit)
	pruefe(_zustand().ort.z > -0.2, "nicht in der Wand: %.2f" % _zustand().ort.z)


func test_ecke_haelt_fest() -> void:
	_kiste(Vector3(0, 1.5, -1), Vector3(60, 3, 1))
	_kiste(Vector3(3, 1.5, 0), Vector3(1, 3, 60))
	await _bereit()
	_laufe(180, Vector2(1, 1), Eingabe.Taste.SPRINTEN)
	var ort: Vector3 = _zustand().ort
	pruefe(ort.x < 2.16 and ort.z > -0.16, "in der Ecke gefangen: %s" % ort)
	_nah(ort.y, 0.0, 0.02, "am Boden")


func test_rampe() -> void:
	var rampe: StaticBody3D = _kiste(Vector3(0, 2.0, -6), Vector3(4, 0.2, 10))
	rampe.rotation.x = deg_to_rad(25)
	await _bereit()
	_laufe(100, Vector2(0, 1))
	pruefe(_zustand().ort.y > 1.0, "Rampe hinauf: %.2f" % _zustand().ort.y)
	pruefe(_zustand().am_boden, "mit Bodenkontakt")
	_laufe(60)
	var ort: Vector3 = _zustand().ort
	_laufe(120)
	pruefe(_zustand().ort.distance_to(ort) < 0.01, "rutscht im Stand nicht ab")


func test_gleiche_eingaben_gleicher_weg() -> void:
	_kiste(Vector3(0, 0.2, -4), Vector3(4, 0.4, 2))
	await _bereit()
	var anfang: Array = _spieler.packe()
	_wilder_lauf()
	var erster: Vector3 = _zustand().ort
	_spieler.entpacke(anfang)
	_wilder_lauf()
	pruefe(_zustand().ort.distance_to(erster) < 0.001, "Abstand %.5f" % _zustand().ort.distance_to(erster))


func _wilder_lauf() -> void:
	var zufall: RandomNumberGenerator = RandomNumberGenerator.new()
	zufall.seed = 5
	for takt: int in 300:
		var tasten: int = Eingabe.Taste.SPRINTEN if takt % 80 > 30 else 0
		tasten |= Eingabe.Taste.SPRINGEN if zufall.randf() < 0.02 else 0
		tasten |= Eingabe.Taste.DUCKEN if zufall.randf() < 0.02 else 0
		_laufe(1, Vector2(sin(takt * 0.05), 1), tasten, takt * 0.01)


func _bereit(ort: Vector3 = Vector3(0, 0.01, 0)) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_versetze(ort)
	_laufe(5)


func _versetze(ort: Vector3) -> void:
	_zustand().ort = ort
	_zustand().tempo = Vector3.ZERO
	_zustand().anlauf = 0.0


func _laufe(takte: int, weg: Vector2 = Vector2.ZERO, tasten: int = 0, gier: float = 0.0) -> void:
	for takt: int in takte:
		var e: Eingabe = Eingabe.new()
		e.weg = weg.limit_length(1.0)
		e.tasten = tasten
		e.gier = gier
		_spieler.rechne(e, DT)


func _zustand() -> Bewegungszustand:
	return _spieler.bewegung.zustand


func _flach() -> float:
	return Vector2(_zustand().tempo.x, _zustand().tempo.z).length()


func _nah(ist: float, soll: float, toleranz: float, text: String) -> void:
	pruefe(absf(ist - soll) <= toleranz, "%s: %.3f statt %.3f" % [text, ist, soll])


func _kiste(mitte: Vector3, groesse: Vector3) -> StaticBody3D:
	var koerper: StaticBody3D = StaticBody3D.new()
	var form: CollisionShape3D = CollisionShape3D.new()
	var kasten: BoxShape3D = BoxShape3D.new()
	kasten.size = groesse
	form.shape = kasten
	koerper.add_child(form)
	koerper.position = mitte
	add_child(koerper)
	return koerper
