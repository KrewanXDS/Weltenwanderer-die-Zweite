extends Testfall
## Prüft Zielfehler, Charaktere, Deckung und Mannschaften gegen SPIELREGELN.md und lässt Bots eine ganze Runde spielen.

const AUFRUF: Array[String] = ["--headless", "--fixed-fps", "60"]


func test_zielfehler_nach_den_spielregeln() -> void:
	var w: Botwerte = Botwerte.new()
	pruefe(is_equal_approx(w.zielfehler(0.0, 1.0, 0.0, false, false), 1.15 + 2.4 + 0.3), "gleich nach dem Anlegen")
	pruefe(absf(w.zielfehler(10.0, 1.0, 0.0, false, false) - 1.45) < 0.001, "nach langem Zielen")
	pruefe(is_equal_approx(w.zielfehler(10.0, 0.0, 4.7, false, true), w.zielfehler(10.0, 0.0, 0.0, false, false) * 1.7 * 1.35), "im Lauf auf ein rennendes Ziel")
	pruefe(w.zielfehler(10.0, 0.0, 0.0, true, false) < w.zielfehler(10.0, 0.0, 0.0, false, false), "geduckt genauer")


func test_charaktere_nach_den_spielregeln() -> void:
	# mut, druck, flucht, weite, deckung, lauer, neugier, koennen, reaktion, hilfe
	var tabelle: Dictionary[String, Array] = {
		"stürmisch": [0.8, 0.95, 22.0, 0.55, 0.25, 0.05, 0.8, 0.98, 0.45, 0.7],
		"taktisch": [0.6, 0.45, 45.0, 1.0, 0.75, 0.3, 0.4, 1.08, 0.47, 0.85],
		"vorsichtig": [0.15, 0.05, 70.0, 1.35, 0.95, 0.7, 0.02, 0.85, 0.65, 0.5],
	}
	pruefe(Bot.ARTEN.size() == 3, "drei Charaktere")
	for w: Botwerte in Bot.ARTEN:
		var ist: Array = [w.mut, w.druck, w.flucht, w.weite, w.deckung, w.lauer, w.neugier, w.koennen, w.reaktion, w.hilfe]
		pruefe(ist == tabelle.get(w.anzeigename), "%s: %s" % [w.anzeigename, ist])
		var eigen: Botwerte = w.abgewandelt()
		pruefe(eigen != w and absf(eigen.mut - w.mut) <= 0.1 and absf(eigen.koennen / w.koennen - 1.0) <= 0.121, "%s weicht nur leicht ab" % w.anzeigename)


func test_jedes_team_ist_gemischt() -> void:
	for runde: int in 20:
		var team: Array[Teilnehmer] = []
		for i: int in 10:
			var t: Teilnehmer = Teilnehmer.new()
			t.name = Bot.neuer_name(team)
			pruefe(not team.any(func(a: Teilnehmer) -> bool: return a.name == t.name), "kein Name doppelt: %s" % t.name)
			t.bot = Bot.new(t, null, Bot.art_von(t.name))
			team.append(t)
			if i == 4:
				for w: Botwerte in Bot.ARTEN:
					pruefe(team.any(func(a: Teilnehmer) -> bool: return a.bot.werte.anzeigename == w.anzeigename), "zu fünft ist jeder Charakter dabei")


func test_charakter_bestimmt_die_taktik() -> void:
	var stuermisch: Botwerte = Bot.ARTEN[0]
	var vorsichtig: Botwerte = Bot.ARTEN[2]
	var stand: float = Bottaktik.lage(60.0, 1, 1, false, false)
	pruefe(Bottaktik.will_weg(vorsichtig, 60.0, stand, 20.0), "Vorsichtige gehen mit 60 Leben")
	pruefe(not Bottaktik.will_weg(stuermisch, 60.0, stand, 20.0), "Stürmische bleiben mit 60 Leben")
	pruefe(Bottaktik.will_weg(stuermisch, 15.0, Bottaktik.lage(15.0, 0, 0, false, false), 20.0), "mit 15 Leben gehen auch sie")
	var vor: int = 0
	var gedeckt: int = 0
	for i: int in 200:
		vor += 1 if Bottaktik.waehle(stuermisch, 0.1, 20.0, false) == Bottaktik.Art.VORRUECKEN else 0
		gedeckt += 1 if Bottaktik.waehle(vorsichtig, 0.1, 20.0, false) == Bottaktik.Art.DECKUNG else 0
	pruefe(vor > 150, "Stürmische rücken meistens vor: %d von 200" % vor)
	pruefe(gedeckt > 130, "Vorsichtige gehen meistens in Deckung: %d von 200" % gedeckt)


func test_schritte_hoert_er_nur_in_der_naehe() -> void:
	var z: Bewegungszustand = Bewegungszustand.new()
	z.am_boden = true
	pruefe(Botsinne.schrittweite(z, Bot.ARTEN[0]) == 0.0, "wer steht, ist still")
	z.tempo = Vector3(4.8, 0.0, 0.0)
	var gehen: float = Botsinne.schrittweite(z, Bot.ARTEN[0])
	z.tempo.x = 7.6
	pruefe(gehen > 0.0 and Botsinne.schrittweite(z, Bot.ARTEN[0]) > gehen, "Sprinten ist lauter als Gehen")
	z.hoehe = 1.2
	z.tempo.x = 2.4
	pruefe(Botsinne.schrittweite(z, Bot.ARTEN[0]) == 0.0, "wer schleicht, ist still")


func test_deckung_schuetzt_wirklich() -> void:
	var karte: Karte = Karte.lade("calvarienberg")
	add_child(karte)
	# Das Wegenetz wird im Hintergrund angemeldet und ist zuerst leer
	var netz: RID = karte.get_world_3d().navigation_map
	for i: int in 600:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(netz) > 0 and not NavigationServer3D.map_get_path(netz, karte.startplatz(0, 1).origin, karte.startplatz(0, 2).origin, true).is_empty():
			break
	var gefunden: int = 0
	var gesucht: int = 0
	for i: int in 60:
		var von: Vector3 = karte.startplatz(randi() % karte.anzahl_startplaetze()).origin
		var feind: Vector3 = karte.startplatz(randi() % karte.anzahl_startplaetze()).origin
		if von.distance_to(feind) < 5.0:
			continue
		gesucht += 1
		var d: Botdeckung = Botdeckung.suche(karte, von, feind, 11.0, i % 2 == 0)
		if d == null:
			continue
		gefunden += 1
		var auge: Vector3 = feind + Vector3.UP * Botdeckung.AUGE
		pruefe(not karte.freie_sicht(auge, d.ort + Vector3.UP * Botdeckung.GEDUCKT), "geduckt verdeckt bei %s vor %s" % [d.ort, feind])
		if not d.ganz or d.um_die_ecke():
			pruefe(karte.freie_sicht(auge, d.auslug + Vector3.UP * Botdeckung.AUGE), "von %s aus hat er Schussfeld" % d.auslug)
		pruefe(d.ort.distance_to(von) < 14.0, "der Platz liegt in der Nähe")
	pruefe(gefunden > gesucht / 2, "findet meistens Deckung: %d von %d" % [gefunden, gesucht])


func test_feuerstoesse() -> void:
	for fall: Array in [[5.0, 7, 13], [20.0, 4, 7], [50.0, 2, 4]]:
		for i: int in 40:
			var n: int = Botwerte.stoss(fall[0])
			pruefe(n >= fall[1] and n <= fall[2], "%d Schuss auf %d m" % [n, fall[0]])


func test_menschen_kommen_zusammen_und_bots_fuellen_auf() -> void:
	var leute: Array = _menschen(3)
	_teile_ein(leute, 10)
	pruefe(leute.all(func(t: Teilnehmer) -> bool: return t.team == 1), "drei Menschen in einem Team")
	pruefe(Mannschaft.fehlende_bots(1, leute, 10) == 2 and Mannschaft.fehlende_bots(2, leute, 10) == 5, "fünf gegen fünf")
	leute = _menschen(4)
	leute[1].teamwunsch = 2
	leute[2].teamwunsch = 2
	leute[3].teamwunsch = 1
	_teile_ein(leute, 10)
	pruefe(leute[1].team == 2 and leute[2].team == 2 and leute[3].team == 1, "die eigene Wahl gilt")
	leute = _menschen(7)
	_teile_ein(leute, 10)
	pruefe(leute.filter(func(t: Teilnehmer) -> bool: return t.team == 1).size() == 5, "mehr als fünf passen nicht in ein Team")
	leute = _menschen(14)
	_teile_ein(leute, 10)
	pruefe(leute.filter(func(t: Teilnehmer) -> bool: return t.team == 1).size() == 7 and Mannschaft.fehlende_bots(1, leute, 10) == 0, "bei 14 Menschen sieben gegen sieben ohne Bots")


func test_siegerteam() -> void:
	pruefe(Spielart.siegerteam([60, 41]) == 1 and Spielart.siegerteam([3, 9]) == 2 and Spielart.siegerteam([7, 7]) == 0, "mehr Punkte gewinnen, sonst unentschieden")


## Läuft im Zeitraffer als eigenes Programm. Die ganze Runde bis 60 Abschüsse, ohne dass jemand hängen bleibt.
func test_ganze_runde_ohne_haenger() -> void:
	var ausgabe: Array = []
	var argumente: PackedStringArray = AUFRUF + ["--path", ProjectSettings.globalize_path("res://"), "res://tests/botrunde.tscn", "--",
		"--karte=calvarienberg", "--spielart=tdm", "--sofort", "--dauerhaft", "--port=%d" % Sitzung.freier_port()]
	OS.execute(OS.get_executable_path(), argumente, ausgabe)
	var text: String = ausgabe[0]
	var ab: int = text.find("BOTRUNDE ")
	pruefe(ab >= 0, "die Runde endet: %s" % text.right(800))
	if ab < 0:
		return
	var e: Dictionary = JSON.parse_string(text.substr(ab + 9).get_slice("\n", 0))
	print("        Botrunde: ", e)
	pruefe(e.bots == 10, "zehn Bots")
	pruefe(maxf(e.punkte[0], e.punkte[1]) == 60.0 and e.sekunden < 600, "ein Team kommt auf 60")
	pruefe(e.haenger.is_empty() and e.festgesessen == 0, "niemand bleibt hängen: %s, %d" % [e.haenger, e.festgesessen])
	pruefe(e.gefallen == 0, "niemand fällt aus der Karte")
	# Charaktere: Abschüsse, Tode, Sekunden in Deckung, Rückzüge
	pruefe(e.arten.size() == 3 and e.arten["vorsichtig"][2] > e.arten["stürmisch"][2], "Vorsichtige sind länger in Deckung: %s" % e.arten)
	pruefe(e.arten.values().all(func(a: Array) -> bool: return a[0] > 0 and a[3] > 0), "jeder Charakter trifft und zieht sich auch zurück: %s" % e.arten)
	pruefe(e.strecke / e.sekunden / 10.0 > 2.0, "alle sind unterwegs, im Mittel %.1f m/s" % (e.strecke / e.sekunden / 10.0))


func _menschen(anzahl: int) -> Array:
	var leute: Array = []
	for i: int in anzahl:
		leute.append(Teilnehmer.new())
	return leute


func _teile_ein(leute: Array, plaetze: int) -> void:
	for t: Teilnehmer in leute:
		t.team = Mannschaft.seite(t, leute, plaetze)
