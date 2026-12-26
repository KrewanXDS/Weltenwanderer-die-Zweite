extends Rundentest
## Das Einstellungsmenü mit seinen Bereichen und was die Regler im Spiel bewirken.


func _exit_tree() -> void:
	for einstellung: StringName in Einstellungen.ANZEIGE_VORGABE:
		Einstellungen.setze(einstellung, Einstellungen.ANZEIGE_VORGABE[einstellung])
	Einstellungen.empfindlichkeit = 1.0
	Einstellungen.empfindlichkeit_zielen = 1.0
	Einstellungen.empfindlichkeit_fernrohr = 1.0
	Einstellungen.dpi = 800
	Einstellungen.speichere()


func test_jeder_bereich_zeigt_seine_werte() -> void:
	var seite: Einstellungsseite = Einstellungsseite.new()
	add_child(seite)
	for bereich: Einstellungsseite.Bereich in Einstellungsseite.NAMEN:
		seite.zeige(bereich)
		var offen: Array = seite.find_children("*", "Einstellungsbereich", true, false).filter(func(b: Control) -> bool: return b.visible)
		pruefe(offen.size() == 1 and offen[0].name == Einstellungsseite.NAMEN[bereich], "nur %s ist offen" % Einstellungsseite.NAMEN[bereich])
	var regler: HSlider = seite.find_child("empfindlichkeit", true, false)
	var feld: LineEdit = seite.find_child("empfindlichkeit_genau", true, false)
	regler.value = 1.5
	pruefe(is_equal_approx(Einstellungen.empfindlichkeit, 1.5) and feld.text == "1,50", "der Regler schreibt in das Feld")
	feld.text_changed.emit("0,37")
	pruefe(is_equal_approx(Einstellungen.empfindlichkeit, 0.37) and is_equal_approx(regler.value, 0.37), "und das Feld bewegt den Regler")
	feld.text_changed.emit("x")
	pruefe(is_equal_approx(Einstellungen.empfindlichkeit, 0.37), "Unsinn zählt nicht")
	(seite.find_child("kreuz_laenge", true, false) as HSlider).value = 12
	pruefe(Einstellungen.kreuz_laenge == 12, "ganze Zahlen bleiben ganz")


func test_mausweg() -> void:
	pruefe(is_equal_approx(snappedf(BereichSteuerung.zentimeter_je_drehung(1.0, 800), 0.1), 9.1), "9,1 cm bei 800 DPI")
	Einstellungen.empfindlichkeit = 2.0
	Einstellungen.empfindlichkeit_zielen = 0.5
	pruefe(is_equal_approx(Steuerung.blickfaktor(1.3, 0.0, false), 0.0044), "aus der Hüfte zählt nur die Empfindlichkeit")
	pruefe(is_equal_approx(Steuerung.blickfaktor(1.3, 1.0, false), 0.0022 / 1.3), "im Visier Zoom und Faktor")
	pruefe(is_equal_approx(Steuerung.blickfaktor(4.0, 1.0, true), 0.0011), "das Fernrohr hat seinen eigenen")


func test_fadenkreuz() -> void:
	var kreuz: Fadenkreuz = Fadenkreuz.new()
	add_child(kreuz)
	kreuz.abstand = 20.0
	pruefe(kreuz.luecke() == 20.0, "zeigt die Streuung")
	Einstellungen.setze(&"kreuz_abstand", -4)
	pruefe(kreuz.luecke() == 16.0, "näher an die Mitte")
	Einstellungen.setze(&"kreuz_dynamisch", false)
	pruefe(kreuz.luecke() == 2.0, "fest steht es still")


func test_tastenhinweise() -> void:
	var tipps: Tastenhinweise = Tastenhinweise.new()
	Tastenhinweise.beginne_neu()
	add_child(tipps)
	var moment: Tastenhinweise.Moment = Tastenhinweise.Moment.new()
	moment.laeuft = true
	moment.waffen = 3
	_vergeht(tipps, moment, 4.5)
	pruefe(tipps.zu_sehen() == &"", "erst einmal ankommen")
	_vergeht(tipps, moment, 2.0)
	pruefe(tipps.zu_sehen() == &"sprint", "wer nur geht, erfährt vom Sprinten: %s" % tipps.zu_sehen())
	tipps.merke(_aktion(&"sprinten"))
	pruefe(tipps.zu_sehen() == &"", "gelernt")
	_vergeht(tipps, moment, 15.0)
	pruefe(tipps.zu_sehen() == &"wechsel", "danach der Waffenwechsel: %s" % tipps.zu_sehen())
	tipps.bild(0.1, null)
	pruefe(tipps.zu_sehen() == &"", "in der Pause verschwindet er")
	Einstellungen.setze(&"tastenhinweise", false)
	_vergeht(tipps, moment, 60.0)
	pruefe(tipps.zu_sehen() == &"", "abgeschaltet bleibt es leer")
	Tastenhinweise.beginne_neu()


func test_geraeuschanzeige() -> void:
	var blick: Transform3D = Transform3D(Basis.from_euler(Vector3(0, PI / 2.0, 0)), Vector3(10, 1, 0))
	pruefe(absf(Geraeuschanzeige.richtung(blick, Vector3(0, 1, 0))) < 0.001, "vorn")
	pruefe(is_equal_approx(Geraeuschanzeige.richtung(blick, Vector3(10, 1, -8)), PI / 2.0), "rechts")
	pruefe(is_equal_approx(Geraeuschanzeige.richtung(blick, Vector3(10, 1, 8)), -PI / 2.0), "links")
	var ring: Geraeuschanzeige = Geraeuschanzeige.new()
	add_child(ring)
	ring.melde(Geraeuschanzeige.Art.SCHRITT, Vector3.ZERO, 0.6, "3")
	ring.melde(Geraeuschanzeige.Art.SCHRITT, Vector3.ONE, 0.2, "3")
	ring.melde(Geraeuschanzeige.Art.SCHUSS, Vector3.ONE, 0.9, "3")
	pruefe(ring.zeichen.size() == 2, "Schritte eines Gegners sind ein Zeichen")
	ring.bild(1.0, blick, true)
	pruefe(ring.zeichen.size() == 1, "Schritte verblassen vor dem Schuss")
	ring.schalte_um()
	ring.bild(0.1, blick, true)
	ring.melde(Geraeuschanzeige.Art.SCHUSS, Vector3.ONE, 0.9, "4")
	pruefe(ring.zeichen.is_empty(), "F2 schaltet sie ab")
	ring.schalte_um()


func _vergeht(tipps: Tastenhinweise, moment: Tastenhinweise.Moment, sekunden: float) -> void:
	for i: int in roundi(sekunden * 10.0):
		if tipps.zu_sehen() == &"" or sekunden < 3.0:
			tipps.bild(0.1, moment)


static func _aktion(name_aktion: StringName) -> InputEventAction:
	var ereignis: InputEventAction = InputEventAction.new()
	ereignis.action = name_aktion
	ereignis.pressed = true
	return ereignis
