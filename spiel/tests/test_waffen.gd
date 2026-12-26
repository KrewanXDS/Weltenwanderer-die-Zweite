extends Testfall
## Prüft Waffenwerte und Waffenregel gegen SPIELREGELN.md, Abschnitt 3 und 4.

const TAKT: float = 1.0 / 60.0
const AR: Waffendaten = preload("res://regeln/waffen/grenzer.tres")
const P9: Waffendaten = preload("res://regeln/waffen/stechling.tres")


## Nummer, Schaden, Kugeln, Schuss je Sekunde, Magazin, Vorrat, Nachladen, Streuung, Reichweite, Zoom, Treffer bis null, Treffer am Kopf
const TABELLE: Dictionary[StringName, Array] = {
	&"stechling": [0, 22, 1, 4.5, 15, 90, 1.4, 1.4, 110.0, 1.2, 5, 3],
	&"flintbuechse": [1, 11, 9, 1.1, 5, 40, 0.55, 5.5, 40.0, 1.2, 2, 1],
	&"wespe": [2, 15, 1, 11.0, 30, 180, 1.9, 2.6, 75.0, 1.3, 7, 4],
	&"grenzer": [3, 24, 1, 7.5, 30, 180, 2.3, 1.3, 300.0, 1.6, 5, 3],
	&"dreischlag": [4, 30, 1, 2.2, 24, 144, 2.5, 0.7, 350.0, 2.2, 4, 2],
	&"donnerhahn": [5, 52, 1, 1.5, 6, 48, 2.8, 0.6, 160.0, 1.4, 2, 1],
	&"hornisse": [6, 23, 1, 9.0, 100, 600, 5.0, 2.4, 300.0, 1.6, 5, 3],
	&"falkenauge": [7, 95, 1, 0.55, 5, 40, 3.3, 4.0, 900.0, 5.0, 2, 1],
	&"doppelzorn": [8, 12, 12, 3.0, 2, 16, 2.4, 5.0, 45.0, 1.2, 1, 1],
	&"sternbrecher": [9, 27, 1, 7.0, 40, 240, 2.4, 0.6, 600.0, 2.2, 4, 2],
}


func test_werte_aller_waffen() -> void:
	for kennung: StringName in TABELLE:
		var nr: int = Waffenregel.nummer_von(kennung)
		var w: Waffendaten = Waffenregel.WAFFEN[nr]
		var ist: Array = [nr, w.schaden, w.kugeln, w.schuss_je_sekunde, w.magazin, w.vorrat, w.nachladen, w.streuung, w.reichweite, w.zoom, _schuesse_bis_null(w, false), _schuesse_bis_null(w, true)]
		pruefe(ist == TABELLE[kennung], "%s: %s statt %s" % [w.anzeigename, ist, TABELLE[kennung]])


func test_andere_ausruestung_reist_mit() -> void:
	var regel: Waffenregel = Waffenregel.new([2, 5])
	_schritt(regel, Eingabe.Taste.PLATZ_2)
	_schritt(regel, Eingabe.Taste.FEUER_NEU)
	var drueben: Waffenregel = Waffenregel.new()
	drueben.entpacke(regel.packe())
	pruefe(drueben.waffe().kennung == &"donnerhahn" and drueben.magazine == [30, 5, 0], "Waffen und Magazine: %s %s" % [drueben.traegt, drueben.magazine])
	pruefe(drueben.vorraete == [180, 48, 0], "Vorrat je Platz: %s" % [drueben.vorraete])


func test_treffer_bis_zum_ausschalten() -> void:
	pruefe(_schuesse_bis_null(AR, false) == 5, "AR-556 braucht fünf Körpertreffer")
	pruefe(_schuesse_bis_null(AR, true) == 3, "AR-556 braucht drei Kopftreffer")
	pruefe(_schuesse_bis_null(P9, false) == 5, "P9 braucht fünf Körpertreffer")


func test_schaden_nach_entfernung() -> void:
	for fall: Array in [[AR, 150.0, 24], [AR, 225.0, 18], [AR, 300.0, 12], [AR, 300.5, 0], [P9, 55.0, 22], [P9, 110.0, 11]]:
		var ist: int = (fall[0] as Waffendaten).schaden_bei(fall[1], false)
		pruefe(ist == fall[2], "%s auf %.1f m: %d statt %d" % [fall[0].anzeigename, fall[1], ist, fall[2]])


func test_dauerfeuer_und_einzelfeuer() -> void:
	var regel: Waffenregel = Waffenregel.new()
	pruefe(_halte_feuer(regel, 2.0) == 15, "AR-556: 7,5 Schuss je Sekunde")
	regel = Waffenregel.new()
	_schritt(regel, Eingabe.Taste.PLATZ_2)
	pruefe(_halte_feuer(regel, 2.0) == 1, "P9: gedrückt halten gibt nur einen Schuss")
	var anzahl: int = 0
	for i: int in 120:
		# schneller klicken als erlaubt
		anzahl += int(_schritt(regel, Eingabe.Taste.FEUER_NEU if i % 3 == 0 else 0))
	pruefe(anzahl >= 8 and anzahl <= 9, "P9: höchstens 4,5 Schuss je Sekunde, waren %d in 2 s" % anzahl)


func test_nachladen() -> void:
	for fall: Array in [[0, 0, 2.3], [0, 10, 1.886], [1, 0, 1.4], [1, 5, 1.148]]:
		var regel: Waffenregel = Waffenregel.new()
		regel.platz = fall[0]
		regel.magazine[fall[0]] = fall[1]
		var vorrat: int = regel.vorraete[fall[0]]
		_schritt(regel, Eingabe.Taste.NACHLADEN)
		var zeit: float = TAKT
		while regel.laedt() and zeit < 5.0:
			_schritt(regel, Eingabe.Taste.FEUER)
			zeit += TAKT
		pruefe(absf(zeit - fall[2]) < TAKT * 1.5, "Dauer %.3f statt %.3f s" % [zeit, fall[2]])
		pruefe(regel.magazine[fall[0]] == regel.waffe().magazin, "Magazin voll")
		pruefe(regel.vorraete[fall[0]] == vorrat - regel.waffe().magazin + fall[1], "Vorrat sinkt um die nachgefüllten Patronen")


func test_pumpgun_laedt_patrone_fuer_patrone() -> void:
	var regel: Waffenregel = Waffenregel.new([1, 0])
	regel.magazine[0] = 2
	_schritt(regel, Eingabe.Taste.NACHLADEN)
	pruefe(is_equal_approx(regel.laden_dauer, 0.55), "Jede Patrone dauert 0,55 s, war %f" % regel.laden_dauer)
	_warte(regel, 0.6)
	pruefe(regel.magazine[0] == 3 and regel.laedt(), "Nach der ersten geht es von selbst weiter: %d" % regel.magazine[0])
	_warte(regel, 1.2)
	pruefe(regel.magazine[0] == 5 and not regel.laedt() and regel.vorraete[0] == 37, "Bei fünf ist Schluss: %d, Vorrat %d" % [regel.magazine[0], regel.vorraete[0]])


func test_schuss_bricht_das_einzelladen_ab() -> void:
	var regel: Waffenregel = Waffenregel.new([1, 0])
	regel.magazine[0] = 1
	_schritt(regel, Eingabe.Taste.NACHLADEN)
	_warte(regel, 0.7)
	pruefe(_schritt(regel, Eingabe.Taste.FEUER_NEU), "Der Schuss fällt sofort")
	pruefe(not regel.laedt() and regel.magazine[0] == 1, "Danach lädt nichts mehr: %d" % regel.magazine[0])
	regel.magazine[0] = 0
	_schritt(regel, Eingabe.Taste.NACHLADEN)
	_warte(regel, 0.2)
	pruefe(not _schritt(regel, Eingabe.Taste.FEUER_NEU) and regel.laedt(), "Leer lässt sich nichts abbrechen")


func test_revolver_und_doppelflinte_laden_immer_gleich_lang() -> void:
	for fall: Array in [[5, 3, 2.8], [8, 1, 2.4]]:
		var regel: Waffenregel = Waffenregel.new([fall[0], 0])
		regel.magazine[0] = fall[1]
		_schritt(regel, Eingabe.Taste.NACHLADEN)
		pruefe(is_equal_approx(regel.laden_dauer, fall[2]), "%s: %f" % [regel.waffe().anzeigename, regel.laden_dauer])


func test_schrotkoerner_fliegen_verschieden() -> void:
	var richtungen: Dictionary[Vector3, bool] = {}
	for kugel: int in 9:
		var richtung: Vector3 = Waffenregel.schussrichtung(Basis.IDENTITY, 5.5, 99, 1, kugel)
		richtungen[richtung] = true
		pruefe(rad_to_deg(richtung.angle_to(Vector3.FORWARD)) < 5.51, "Korn %d bleibt im Kegel" % kugel)
	pruefe(richtungen.size() == 9, "neun Körner, neun Richtungen: %d" % richtungen.size())


func test_endloser_vorrat() -> void:
	var regel: Waffenregel = Waffenregel.new()
	regel.vorrat_endlos = true
	regel.magazine[0] = 0
	_halte_feuer(regel, 2.6)
	pruefe(regel.vorraete[0] == 180 and regel.magazine[0] > 20, "lädt nach, ohne den Vorrat zu verkleinern")


func test_leeres_magazin_laedt_von_selbst_und_wechsel_bricht_ab() -> void:
	var regel: Waffenregel = Waffenregel.new()
	regel.magazine[0] = 1
	_halte_feuer(regel, 0.5)
	pruefe(regel.laedt(), "lädt nach dem letzten Schuss nach")
	_schritt(regel, Eingabe.Taste.PLATZ_2)
	pruefe(not regel.laedt() and regel.magazine[0] == 0, "Wechsel bricht das Nachladen ab")


func test_streuung() -> void:
	var regel: Waffenregel = Waffenregel.new()
	var stand: Bewegungszustand = Bewegungszustand.new()
	stand.am_boden = true
	pruefe(is_equal_approx(regel.streuwinkel(stand), 1.3), "stehend aus der Hüfte")
	regel.zielt = true
	pruefe(absf(regel.streuwinkel(stand) - 0.455) < 0.001, "gezielt")
	stand.laeuft = true
	pruefe(absf(regel.streuwinkel(stand) - 0.728) < 0.001, "gezielt im Gehen")
	stand.laeuft = false
	stand.hoehe = 1.2
	pruefe(absf(regel.streuwinkel(stand) - 0.341) < 0.001, "gezielt und geduckt")
	pruefe(is_equal_approx(regel.rueckstoss(stand), 0.009 * 0.75), "Rückstoß geduckt")
	stand.am_boden = false
	regel.zielt = false
	pruefe(absf(regel.streuwinkel(stand) - 1.3 * 0.75 * 2.5) < 0.001, "in der Luft")


func test_feuerstoss() -> void:
	var regel: Waffenregel = Waffenregel.new([4, 0])
	var takte_je_schuss: Array[int] = []
	for i: int in 60:
		# Ein kurzer Druck genügt, danach kommen die übrigen von selbst
		if _schritt(regel, Eingabe.Taste.FEUER_NEU if i == 0 or i == 36 else 0):
			takte_je_schuss.append(i)
	pruefe(takte_je_schuss.size() == 6, "Zweimal drücken gibt sechs Schüsse: %s" % [takte_je_schuss])
	pruefe(takte_je_schuss[2] in [8, 9, 10], "0,07 s zwischen den Schüssen: %s" % [takte_je_schuss])
	regel = Waffenregel.new([4, 0])
	var schuesse: int = 0
	for i: int in 120:
		schuesse += int(_schritt(regel, Eingabe.Taste.FEUER_NEU))
	pruefe(schuesse in [12, 13], "Nach dem Feuerstoß gilt die normale Pause: %d Schüsse in 2 s" % schuesse)


func test_feuerstoss_bricht_ab() -> void:
	var regel: Waffenregel = Waffenregel.new([4, 0])
	_schritt(regel, Eingabe.Taste.FEUER_NEU)
	var drueben: Waffenregel = Waffenregel.new()
	drueben.entpacke(regel.packe())
	pruefe(drueben.salve_rest == 2, "Der Rest des Feuerstoßes reist mit")
	_schritt(regel, Eingabe.Taste.PLATZ_2)
	pruefe(regel.salve_rest == 0 and regel.pausen[0] > 0.4, "Wechseln bricht ab, die volle Pause bleibt: %f" % regel.pausen[0])
	regel = Waffenregel.new([4, 0])
	regel.magazine[0] = 2
	_schritt(regel, Eingabe.Taste.FEUER_NEU)
	_warte(regel, 0.3)
	pruefe(regel.magazine[0] == 0 and regel.laedt(), "Ist das Magazin leer, lädt es nach")


func test_fernrohr_ist_genau() -> void:
	var regel: Waffenregel = Waffenregel.new([7, 0])
	var stand: Bewegungszustand = Bewegungszustand.new()
	stand.am_boden = true
	pruefe(is_equal_approx(regel.streuwinkel(stand), 4.0), "aus der Hüfte 4 Grad")
	regel.zielt = true
	pruefe(absf(regel.streuwinkel(stand) - 0.04) < 0.0001, "durch das Fernrohr 0,04 Grad: %f" % regel.streuwinkel(stand))


func test_jede_waffe_steht_im_shop() -> void:
	for w: Waffendaten in Waffenregel.WAFFEN:
		if w.ist_nahkampf():
			pruefe(Warenliste.platz_von(w.kennung) < 0, "das Messer hat jeder, es steht nicht im Shop")
			continue
		pruefe(Warenliste.platz_von(w.kennung) >= 0, "%s gibt es im Shop" % w.anzeigename)
		pruefe(ResourceLoader.exists(Shopfenster.BILD % w.kennung), "%s hat ein Bild" % w.anzeigename)
	pruefe(Warenliste.GRUPPEN.values().reduce(func(summe: int, g: Dictionary) -> int: return summe + g.size(), 0) == Waffenregel.WAFFEN.size() - 1, "und keine doppelt")
	pruefe(Warenliste.ist_erlaubt(Waffenregel.STANDARD[0], Waffenregel.STANDARD[1]), "auch die übliche Ausrüstung")
	for paar: Array in Warenliste.FUER_BOTS:
		pruefe(Warenliste.ist_erlaubt(Waffenregel.nummer_von(paar[0]), Waffenregel.nummer_von(paar[1])), "Bots halten sich daran: %s" % [paar])


func test_server_nimmt_nur_erlaubte_waffen() -> void:
	var t: Teilnehmer = Teilnehmer.new()
	t.waehle_waffen(6, 5, 1)
	pruefe(t.traegt == [6, 5] and t.waffe == 1, "LMG-249 mit dem Magnum in der Hand: %s" % [t.traegt])
	for unsinn: Array in [[0, 0], [6, 3], [Waffenregel.MESSER, 0], [5, 6], [-1, 0], [99, 0], ["hornisse", "stechling"], [null, null], [2.5, 0]]:
		t.waehle_waffen(unsinn[0], unsinn[1], 7)
		pruefe(t.traegt == [6, 5] and t.waffe == 1, "%s ändert nichts: %s" % [unsinn, t.traegt])


func test_schuesse_verteilen_sich_gleichmaessig_im_kegel() -> void:
	var innen: int = 0
	for i: int in 4000:
		var richtung: Vector3 = Waffenregel.schussrichtung(Basis.IDENTITY, 2.0, 99, i)
		var winkel: float = rad_to_deg(richtung.angle_to(Vector3.FORWARD))
		if winkel > 2.001:
			pruefe(false, "Schuss %d liegt außerhalb: %f" % [i, winkel])
			return
		innen += int(winkel < 1.0)
	pruefe(absf(innen / 4000.0 - 0.25) < 0.03, "ein Viertel liegt im halben Winkel, waren %d" % innen)
	pruefe(Waffenregel.schussrichtung(Basis.IDENTITY, 2.0, 99, 7) == Waffenregel.schussrichtung(Basis.IDENTITY, 2.0, 99, 7), "wiederholbar")


func test_zoom_und_sichtfeld() -> void:
	pruefe(absf(AR.bildwinkel(72.0) - 48.8) < 0.1, "AR-556: %f Grad" % AR.bildwinkel(72.0))
	pruefe(absf(P9.bildwinkel(72.0) - 62.4) < 0.1, "P9: %f Grad" % P9.bildwinkel(72.0))
	var sicht: Sichtfeld = Sichtfeld.new()
	var stand: Bewegungszustand = Bewegungszustand.new()
	stand.am_boden = true
	stand.tempo = Vector3(0, 0, -7.6)
	var winkel: float = 0.0
	for i: int in 120:
		winkel = sicht.bild(TAKT, stand, false, AR.zoom, 72.0, true)
	pruefe(absf(winkel - 81.0) < 0.1, "im Sprint 9 Grad weiter: %f" % winkel)
	for i: int in 60:
		winkel = sicht.bild(TAKT, stand, true, AR.zoom, 72.0, true)
	pruefe(absf(winkel - 48.8) < 0.1, "im Visier fällt der Zusatz weg: %f" % winkel)


func test_blick_gleitet_ueber_stufen() -> void:
	var ruhe: Blickruhe = Blickruhe.new()
	ruhe.takt(TAKT, 0.0, true, 1.65)
	ruhe.takt(TAKT, 0.4, true, 1.65)
	pruefe(ruhe.abstand < -0.25, "Blick bleibt erst zurück: %f" % ruhe.abstand)
	for i: int in 60:
		ruhe.takt(TAKT, 0.0, true, 1.65)
	pruefe(absf(ruhe.abstand) < 0.005, "und kommt nach: %f" % ruhe.abstand)


func test_eingabe_uebersteht_den_draht() -> void:
	var e: Eingabe = Eingabe.new()
	e.nummer = 70000
	e.weg = Vector2(0.7071, -0.7071)
	e.gier = 2.345678901
	e.nick = -0.123456789
	e.tasten = Eingabe.Taste.FEUER | Eingabe.Taste.PLATZ_2
	e.gesehen = 4711.625
	e.runde()
	var puffer: StreamPeerBuffer = StreamPeerBuffer.new()
	e.schreibe(puffer)
	pruefe(puffer.data_array.size() == Eingabe.LAENGE, "Länge %d" % puffer.data_array.size())
	puffer.seek(0)
	var n: Eingabe = Eingabe.lies(puffer)
	pruefe(n.nummer == e.nummer and n.weg == e.weg and n.gier == e.gier and n.nick == e.nick and n.tasten == e.tasten and n.gesehen == e.gesehen, "kommt genau gleich an")
	e.gier = NAN
	puffer = StreamPeerBuffer.new()
	e.schreibe(puffer)
	puffer.seek(0)
	pruefe(Eingabe.lies(puffer) == null, "unsinniger Blick wird verworfen")


func _schuesse_bis_null(waffe: Waffendaten, kopf: bool) -> int:
	return ceili(100.0 / (waffe.kugeln * waffe.schaden_bei(10.0, kopf)))


func _warte(regel: Waffenregel, dauer: float) -> void:
	for i: int in roundi(dauer / TAKT):
		_schritt(regel, 0)


func _halte_feuer(regel: Waffenregel, dauer: float) -> int:
	var anzahl: int = 0
	for i: int in roundi(dauer / TAKT):
		anzahl += int(_schritt(regel, Eingabe.Taste.FEUER | (Eingabe.Taste.FEUER_NEU if i == 0 else 0)))
	return anzahl


func _schritt(regel: Waffenregel, tasten: int) -> bool:
	var e: Eingabe = Eingabe.new()
	e.tasten = tasten
	var stand: Bewegungszustand = Bewegungszustand.new()
	stand.am_boden = true
	regel.bereite_vor(e, stand)
	return regel.schritt(e, stand, TAKT)
