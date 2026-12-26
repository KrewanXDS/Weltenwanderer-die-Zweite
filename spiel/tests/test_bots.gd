extends Testfall
## Prüft Zielfehler und Mannschaften gegen SPIELREGELN.md und lässt Bots eine ganze Runde spielen.

const AUFRUF: Array[String] = ["--headless", "--fixed-fps", "60"]


func test_zielfehler_nach_den_spielregeln() -> void:
	var w: Botwerte = Bot.WERTE
	pruefe(is_equal_approx(w.zielfehler(0.0, 1.0, 0.0, false, false), 1.15 + 2.4 + 0.3), "gleich nach dem Anlegen")
	pruefe(absf(w.zielfehler(10.0, 1.0, 0.0, false, false) - 1.45) < 0.001, "nach langem Zielen")
	pruefe(is_equal_approx(w.zielfehler(10.0, 0.0, 4.7, false, true), w.zielfehler(10.0, 0.0, 0.0, false, false) * 1.7 * 1.35), "im Lauf auf ein rennendes Ziel")
	pruefe(w.zielfehler(10.0, 0.0, 0.0, true, false) < w.zielfehler(10.0, 0.0, 0.0, false, false), "geduckt genauer")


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
	pruefe(e.strecke / e.sekunden / 10.0 > 2.0, "alle sind unterwegs, im Mittel %.1f m/s" % (e.strecke / e.sekunden / 10.0))


func _menschen(anzahl: int) -> Array:
	var leute: Array = []
	for i: int in anzahl:
		leute.append(Teilnehmer.new())
	return leute


func _teile_ein(leute: Array, plaetze: int) -> void:
	for t: Teilnehmer in leute:
		t.team = Mannschaft.seite(t, leute, plaetze)
