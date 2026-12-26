extends Rundentest
## Prüft das Messer gegen SPIELREGELN.md, Abschnitt 5: Takt, Treffer, Rücken, Tempo, und einmal in einer echten Runde.

const TAKT: float = 1.0 / 60.0

var _gegner: int = -1
var _server: int = -1


func test_takt_von_hieb_und_stich() -> void:
	for fall: Array in [[Eingabe.Taste.FEUER, 0.5, 0.13, 7], [Eingabe.Taste.ZIELEN, 1.1, 0.26, 4]]:
		var regel: Waffenregel = _gezogen()
		var ausgeholt: PackedInt32Array = []
		var getroffen: PackedInt32Array = []
		for i: int in 200:
			pruefe(not _schritt(regel, fall[0]), "das Messer schießt nicht")
			if regel.klinge == Waffenregel.Klinge.HOLT_AUS:
				ausgeholt.append(i)
			elif regel.klinge == Waffenregel.Klinge.TRIFFT:
				getroffen.append(i)
		pruefe(ausgeholt.size() == fall[3], "%d Angriffe in 3,3 s statt %d" % [ausgeholt.size(), fall[3]])
		pruefe(absf((ausgeholt[1] - ausgeholt[0]) * TAKT - fall[1]) < TAKT * 1.1, "Pause %.3f s" % ((ausgeholt[1] - ausgeholt[0]) * TAKT))
		pruefe(absf((getroffen[0] - ausgeholt[0]) * TAKT - fall[2]) < TAKT * 1.1, "Treffer nach %.3f s" % ((getroffen[0] - ausgeholt[0]) * TAKT))
		pruefe(not regel.laedt() and not regel.zielt, "kein Nachladen, kein Zielen")


func test_ziehen_dauert_und_wechsel_bricht_ab() -> void:
	var regel: Waffenregel = Waffenregel.new()
	_schritt(regel, Eingabe.Taste.PLATZ_3)
	pruefe(regel.nummer() == Waffenregel.MESSER and regel.waffe().kennung == &"messer", "Platz 3 ist das Messer")
	var takte_bis: int = 0
	while regel.klinge != Waffenregel.Klinge.HOLT_AUS and takte_bis < 60:
		_schritt(regel, Eingabe.Taste.FEUER)
		takte_bis += 1
	pruefe(absf(takte_bis * TAKT - 0.35) < TAKT * 1.1, "erster Hieb nach %.3f s" % (takte_bis * TAKT))
	_schritt(regel, Eingabe.Taste.PLATZ_1)
	for i: int in 30:
		_schritt(regel, 0)
		pruefe(regel.klinge == Waffenregel.Klinge.NICHTS, "nach dem Wechsel trifft nichts mehr")


func test_der_stand_reist_mit() -> void:
	var regel: Waffenregel = _gezogen()
	_schritt(regel, Eingabe.Taste.ZIELEN)
	var drueben: Waffenregel = Waffenregel.new()
	drueben.entpacke(regel.packe())
	pruefe(drueben.sticht and is_equal_approx(drueben.treffer_in, 0.26), "mitten im Stich: %s" % [drueben.packe()])


func test_schaden_reichweite_und_ruecken() -> void:
	var ich: Spieler = _stelle_spieler()
	await get_tree().physics_frame
	# Ort des Gegners, Blick des Gegners, Stich?, Schaden
	for fall: Array in [
		[Vector3(0, 0, -1.6), PI, false, 55], [Vector3(0, 0, -1.6), PI, true, 100],
		[Vector3(0, 0, -1.6), 0.0, false, 200], [Vector3(0, 0, -1.6), 0.0, true, 200],
		[Vector3(0, 0, -1.6), 0.9, false, 200], [Vector3(0, 0, -1.6), 1.1, false, 55],
		[Vector3(0, 0, -2.1), PI, false, 55], [Vector3(0, 0, -2.4), PI, false, 0], [Vector3(0, 0, -2.1), PI, true, 0],
		[Vector3(0.8, 0, -1.39), PI, false, 55], [Vector3(0.8, 0, -1.39), PI, true, 0], [Vector3(0, 0, 1.0), PI, false, 0],
	]:
		var treffer: Dictionary = _schlage(ich, _lage(fall[0], fall[1]), fall[2])
		pruefe(treffer.get("schaden", 0) == fall[3], "%s, Blick %.1f, %s: %s statt %d" % [fall[0], fall[1], "Stich" if fall[2] else "Hieb", treffer.get("schaden", 0), fall[3]])
		pruefe(not treffer.get("kopf", false), "am Kopf gibt es keinen Aufschlag")


func test_die_wand_schuetzt() -> void:
	var ich: Spieler = _stelle_spieler()
	var wand: StaticBody3D = StaticBody3D.new()
	var form: CollisionShape3D = CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	(form.shape as BoxShape3D).size = Vector3(4, 4, 0.1)
	wand.add_child(form)
	wand.position = Vector3(0, 1, -0.8)
	add_child(wand)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var lage: Lage = _lage(Vector3(0, 0, -1.4), PI)
	pruefe(_schlage(ich, lage, false).is_empty(), "durch die Wand trifft niemand")
	pruefe(Nahkampf.finde(ich, false, [lage]).get("koerper") == wand, "die Klinge trifft die Wand")


func test_mit_messer_laeuft_man_schneller() -> void:
	var boden: StaticBody3D = StaticBody3D.new()
	var form: CollisionShape3D = CollisionShape3D.new()
	form.shape = WorldBoundaryShape3D.new()
	boden.add_child(form)
	add_child(boden)
	var tempi: Array[float] = []
	for taste: int in [Eingabe.Taste.PLATZ_1, Eingabe.Taste.PLATZ_3]:
		var wer: Spieler = _stelle_spieler()
		await get_tree().physics_frame
		for i: int in 150:
			var e: Eingabe = Eingabe.new()
			e.weg = Vector2(0, 1)
			e.tasten = taste | Eingabe.Taste.SPRINTEN
			wer.rechne(e, TAKT)
		tempi.append(Vector2(wer.bewegung.zustand.tempo.x, wer.bewegung.zustand.tempo.z).length())
		wer.free()
	pruefe(absf(tempi[1] / tempi[0] - 1.2) < 0.01, "Tempo %.2f mit Waffe, %.2f mit Messer" % [tempi[0], tempi[1]])


## Zwei echte Spieler: hinlaufen, Messer ziehen, ausschalten.
func test_ausschalten_in_einer_runde() -> void:
	var port: int = Sitzung.freier_port()
	_server = Sitzung.starte_server(port, "testkarte", [Spielserver.ARG_DAUERHAFT, Spielserver.ARG_SOFORT])
	var adresse: String = "%s:%d" % [Netz.NUR_HIER, port]
	await get_tree().create_timer(1.5).timeout
	if await starte(Sitzung.tritt_bei.bind(adresse)):
		_gegner = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tests/gegner.tscn", "--", "--ziel=" + adresse])
		if await warte_bis(func() -> bool: return not runde.mitspieler.is_empty()):
			await _jage(runde.mitspieler.values()[0])
		else:
			pruefe(false, "der zweite Spieler ist zu sehen")
	beende()
	for pid: int in [_gegner, _server]:
		if pid > 0:
			OS.kill(pid)


func _jage(wer: Mitspieler) -> void:
	await warte_bis(func() -> bool: return wer.lage != null and wer.lage.ort.z < -13.0)
	druecke(&"platz_3", true)
	druecke(&"vor", true)
	druecke(&"sprinten", true)
	var gefallen: Callable = func() -> bool: return schuesse.any(func(s: Dictionary) -> bool: return s.has("umgefallen"))
	for i: int in 900:
		var weit: float = wer.lage.ort.distance_to(runde.spieler.bewegung.zustand.ort)
		ziele_auf(wer.lage.ort + Vector3.UP * 1.1)
		druecke(&"vor", weit > 1.3)
		druecke(&"feuer", weit < 1.9)
		await get_tree().physics_frame
		if gefallen.call():
			break
	for aktion: StringName in [&"vor", &"sprinten", &"feuer", &"platz_3"]:
		druecke(aktion, false)
	pruefe(runde.spieler.waffen.nummer() == Waffenregel.MESSER, "das Messer ist in der Hand")
	pruefe(gefallen.call(), "der Gegner fällt durch das Messer")
	pruefe(not schuesse.is_empty() and schuesse.size() <= 3 and schuesse[0].waffe == Waffenregel.MESSER, "höchstens drei Treffer: %s" % [schuesse])
	pruefe(await warte_bis(func() -> bool: return not wer.lage.hat(Lage.Merkmal.LEBT), 120), "und ist auch hier zu Boden gegangen")


func _gezogen() -> Waffenregel:
	var regel: Waffenregel = Waffenregel.new()
	regel.platz = Waffenregel.PLATZ_MESSER
	return regel


func _schritt(regel: Waffenregel, tasten: int) -> bool:
	var e: Eingabe = Eingabe.new()
	e.tasten = tasten
	var stand: Bewegungszustand = Bewegungszustand.new()
	regel.bereite_vor(e, stand)
	return regel.schritt(e, stand, TAKT)


func _stelle_spieler() -> Spieler:
	var wer: Spieler = (load("res://spieler/spieler.tscn") as PackedScene).instantiate()
	add_child(wer)
	wer.setze_an(Transform3D.IDENTITY)
	wer.waffen.platz = Waffenregel.PLATZ_MESSER
	return wer


func _lage(ort: Vector3, gier: float) -> Lage:
	var l: Lage = Lage.new()
	l.nr = 7
	l.ort = ort
	l.gier = gier
	return l


func _schlage(wer: Spieler, gegner: Lage, stich: bool) -> Dictionary:
	return Nahkampf.werte_aus(wer, stich, Nahkampf.finde(wer, stich, [gegner]))


func test_bot_greift_zum_messer() -> void:
	var ich: Teilnehmer = _teilnehmer(1, Vector3.ZERO)
	var gegner: Teilnehmer = _teilnehmer(2, Vector3(0, 0, -4))
	var werte: Botwerte = Bot.ARTEN[0].duplicate()
	werte.druck = 1.5
	werte.mut = 2.0
	# Magazine, Vorräte, Blick des Gegners, Abstand, Höhe, zieht er?
	for fall: Array in [
		[30, 180, PI, 4.0, 0.0, false], [30, 180, 0.0, 4.0, 0.0, true], [30, 180, 0.0, 7.0, 0.0, false],
		[0, 180, PI, 4.0, 0.0, true], [0, 180, PI, 6.0, 0.0, false], [0, 0, PI, 10.0, 0.0, true], [0, 0, PI, 10.0, 2.0, false],
	]:
		var messer: Botmesser = Botmesser.new(ich, werte)
		ich.spieler.waffen.magazine.assign([fall[0], fall[0], 0])
		ich.spieler.waffen.vorraete.assign([fall[1], fall[1], 0])
		gegner.spieler.gier = fall[2]
		gegner.spieler.bewegung.zustand.ort = Vector3(0, fall[4], -fall[3])
		pruefe(messer.will(100, gegner) == fall[5], "Magazin %d, Vorrat %d, Blick %.1f, %.0f m, %.0f m höher: %s" % [fall[0], fall[1], fall[2], fall[3], fall[4], not fall[5]])
	pruefe(Botmesser.lust(Botmesser.Anlass.LADEN, Bot.ARTEN[0]) > Botmesser.lust(Botmesser.Anlass.LADEN, Bot.ARTEN[2]) * 2.0, "Stürmische ziehen viel öfter als Vorsichtige")


func _teilnehmer(nr: int, ort: Vector3) -> Teilnehmer:
	var t: Teilnehmer = Teilnehmer.new()
	t.nr = nr
	t.leben = Teilnehmer.LEBEN
	t.spieler = (load("res://spieler/spieler.tscn") as PackedScene).instantiate()
	add_child(t.spieler)
	t.spieler.setze_an(Transform3D(Basis.IDENTITY, ort))
	return t
