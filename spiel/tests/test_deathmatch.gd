extends Rundentest
## Deathmatch: jeder gegen jeden, Bots füllen auf zehn auf. Das Duell bleibt ohne Bots.


func test_bots_fuellen_ohne_teams_auf() -> void:
	var leute: Array = []
	for i: int in 4:
		leute.append(Teilnehmer.new())
	leute[0].eingeteilt = true
	leute[1].eingeteilt = true
	leute[2].eingeteilt = true
	pruefe(Mannschaft.fehlende_bots_ohne_teams(leute, 10) == 7, "wer im Lager bleibt, nimmt keinen Platz weg")
	pruefe(Mannschaft.fehlende_bots_ohne_teams(leute, 0) == 0, "ein Duell hat keine Bots")
	pruefe(Spielart.finde("duell").plaetze == 0 and Spielart.finde("dm").plaetze == 10, "beide Spielarten")


func test_allein_gegen_neun_bots() -> void:
	if not await starte(Sitzung.spiele_allein.bind("calvarienberg", Spielart.DM, ["--abschuesse=2"])):
		return
	pruefe(await warte_bis(func() -> bool: return Sitzung.leute.size() == 10), "zehn spielen mit, waren %d" % Sitzung.leute.size())
	pruefe(Sitzung.leute.all(func(t: Array) -> bool: return t[Teilnehmer.Spalte.TEAM] == 0), "niemand hat ein Team")
	pruefe(Sitzung.startsignal() > 0.0, "erst zählt das Startsignal herunter")
	pruefe(await warte_bis(func() -> bool: return Sitzung.startsignal() == 0.0 and runde.mitspieler.size() == 9, 900), "neun andere sind zu sehen")
	pruefe(not runde.mitspieler.keys().any(Sitzung.ist_freund), "alle sind Gegner")
	pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == Spielserver.Phase.ENDE, 7200), "zwei Abschüsse beenden die Runde")
	await takte(5)
	var bester: Array = Sitzung.zeile_von(Sitzung.raum.sieger)
	pruefe(not bester.is_empty() and bester[Teilnehmer.Spalte.ABSCHUESSE] == 2, "wer zuerst zwei hat, gewinnt: %s" % [bester])
	beende()


## Im Zeitraffer, nur Bots. Bis acht Abschüsse, damit die Tests kurz bleiben.
func test_runde_im_zeitraffer() -> void:
	var ausgabe: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "res://tests/botrunde.tscn", "--",
		"--karte=calvarienberg", "--spielart=dm", "--abschuesse=8", "--sofort", "--dauerhaft", "--port=%d" % Sitzung.freier_port()], ausgabe)
	var text: String = ausgabe[0]
	var ab: int = text.find("BOTRUNDE ")
	pruefe(ab >= 0, "die Runde endet: %s" % text.right(800))
	if ab < 0:
		return
	var e: Dictionary = JSON.parse_string(text.substr(ab + 9).get_slice("\n", 0))
	print("        Botrunde: ", e)
	pruefe(e.bots == 10 and e.sieger > 0 and (e.abschuesse as Array).max() == 8.0, "einer kommt auf acht")
	pruefe(e.haenger.is_empty() and e.gefallen == 0, "niemand bleibt hängen: %s" % [e.haenger])
