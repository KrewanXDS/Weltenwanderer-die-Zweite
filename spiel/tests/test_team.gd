extends Rundentest
## Team-Deathmatch allein mit Bots, über den echten Server: Startsignal, Teams, Türen, Punkte, Ende.


func test_runde_mit_bots() -> void:
	if not await starte(Sitzung.spiele_allein.bind("calvarienberg", Spielart.TDM, ["--abschuesse=2"])):
		return
	var s: Steuerung = runde.steuerung
	pruefe(await warte_bis(func() -> bool: return Sitzung.leute.size() == 10), "zehn spielen mit, waren %d" % Sitzung.leute.size())
	pruefe(Sitzung.leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.TEAM] == Sitzung.team()).size() == 5, "fünf im eigenen Team")
	pruefe(Sitzung.leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.BOT]).size() == 9, "neun davon sind Bots")

	pruefe(Sitzung.startsignal() > 0.0 and s.gesperrt, "erst zählt das Startsignal herunter")
	var ort: Vector3 = runde.spieler.bewegung.zustand.ort
	druecke(&"vor", true)
	await takte(30)
	pruefe(runde.spieler.bewegung.zustand.ort.distance_to(ort) < 0.3, "vorher läuft niemand los")
	pruefe(await warte_bis(func() -> bool: return Sitzung.startsignal() == 0.0, 600), "dann geht es los")
	await takte(50)
	druecke(&"vor", false)
	pruefe(runde.spieler.bewegung.zustand.ort.distance_to(ort) > 1.0, "jetzt läuft die Figur")

	pruefe(await warte_bis(func() -> bool: return runde.mitspieler.size() == 9, 120), "alle anderen sind zu sehen")
	var gegner: int = runde.mitspieler.keys().filter(func(nr: int) -> bool: return not Sitzung.ist_freund(nr)).size()
	pruefe(gegner == 5, "fünf Gegner, waren %d" % gegner)
	pruefe(runde.sichtbare_lagen().all(func(l: Lage) -> bool: return not Sitzung.ist_freund(l.nr)), "Schüsse gehen durch Freunde")

	pruefe(await warte_bis(func() -> bool: return Sitzung.phase() == Spielserver.Phase.ENDE, 7200), "zwei Abschüsse beenden die Runde")
	pruefe(maxi(Sitzung.raum.punkte[0], Sitzung.raum.punkte[1]) == 2, "Punkte: %s" % [Sitzung.raum.punkte])
	pruefe(Sitzung.raum.sieger == Spielart.siegerteam(Sitzung.raum.punkte), "das Team mit mehr Punkten gewinnt")
	await takte(5)
	pruefe((runde.anzeige.get_node("%Mitte") as Control).visible and not (runde.anzeige.get_node("%Tabelle") as Control).visible, "erst die Ehrung, dann die Tabelle")
	pruefe(not (runde.get_node("Rundenende") as CanvasLayer).visible, "auch die Auswertung wartet")
	pruefe(await warte_bis(func() -> bool: return (runde.get_node("Rundenende") as CanvasLayer).visible, 720), "nach der Ehrung ist sie dran")
	var vorbei: Array[String] = []
	runde.zu_ende.connect(func(grund: String) -> void: vorbei.append(grund))
	druecke(&"ui_text_submit", true)
	pruefe(await warte_bis(func() -> bool: return not vorbei.is_empty(), 60), "Enter überspringt den Rest, allein sofort")
	beende()


func test_tuer_ueber_den_server() -> void:
	# Ohne Bots und ohne Startsignal: ein Duell allein auf der Karte
	if not await starte(Sitzung.spiele_allein.bind("calvarienberg", Spielart.DUELL)):
		return
	var bewegt: Array = []
	Netz.tuer_erhalten.connect(func(kennung: int, zustand: int) -> void: bewegt.append([kennung, zustand]))
	var karte: Karte = runde.karte
	var spieler: Spieler = runde.spieler
	# Zur nächsten Tür laufen, wie ein Bot auf dem Wegenetz
	var weg: Botweg = Botweg.new(karte)
	var tuer: Tuer = null
	var laenge: float = INF
	for t: Tuer in karte.tueren:
		if weg.plane(spieler.bewegung.zustand.ort, t.to_global(Vector3(0.0, 0.0, 1.0))) and weg.rest(spieler.bewegung.zustand.ort) < laenge:
			laenge = weg.rest(spieler.bewegung.zustand.ort)
			tuer = t
	weg.plane(spieler.bewegung.zustand.ort, tuer.to_global(Vector3(0.0, 0.0, 1.0)))
	druecke(&"vor", true)
	var da: bool = false
	for i: int in 2400:
		var ort: Vector3 = spieler.bewegung.zustand.ort
		if karte.tuer_bei(ort) != null:
			da = true
			break
		var wohin: Vector3 = weg.richtung(ort)
		if wohin != Vector3.ZERO:
			runde.steuerung.gier = atan2(-wohin.x, -wohin.z)
		await get_tree().physics_frame
	druecke(&"vor", false)
	pruefe(da, "eine Tür ist zu Fuß erreichbar")
	if da:
		await takte(20)
		tuer = karte.tuer_bei(spieler.bewegung.zustand.ort)
		pruefe((runde.anzeige.get_node("%Handgriff") as Label).text.contains("öffnen"), "der Hinweis steht da")
		druecke(&"benutzen", true)
		druecke(&"benutzen", false)
		pruefe(await warte_bis(func() -> bool: return not bewegt.is_empty(), 90) and tuer.zustand != 0, "E öffnet sie auf dem Server: %s" % [bewegt])
		await takte(40)
		druecke(&"benutzen", true)
		druecke(&"benutzen", false)
		pruefe(await warte_bis(func() -> bool: return bewegt.size() == 2, 90) and tuer.zustand == 0, "und schließt sie wieder: %s" % [bewegt])
	beende()
