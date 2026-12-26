extends Testfall
## Zahlen der Runde, eigene Rekorde und wem man zusehen darf.

const PFAD: String = "user://test_rekorde.cfg"


func test_bilanz() -> void:
	var w: Rundenwerte = Rundenwerte.new()
	w.zaehle_schuss(0, true, false)
	w.zaehle_schuss(0, true, true)
	w.zaehle_schuss(0, false, false)
	w.zaehle_schuss(1, true, false)
	w.zaehle_schaden("Anna", 24.0)
	w.zaehle_schaden("Anna", 40.0)
	w.zaehle_schaden("Ben", 90.0)
	w.zaehle_abschuss("Anna", 0, 41.6)
	w.erleide("Ben", 60.0)
	w.erleide("Anna", 40.0)
	w.zaehle_tod("Anna")
	var b: Dictionary = w.bilanz()
	pruefe(b.schuesse == 4 and b.treffer == 3 and b.kopftreffer == 1, "Schüsse und Treffer: %s" % b)
	pruefe(b.schaden == 154 and b.erlitten == 100 and b.weitester == 42, "Schaden und Entfernung")
	pruefe(b.waffe == {"nummer": 0, "schuesse": 3, "treffer": 2, "abschuesse": 1}, "stärkste Waffe: %s" % b.waffe)
	pruefe(b.liebling == {"name": "Anna", "anzahl": 1, "schaden": 64}, "ein Abschuss zählt mehr als Schaden: %s" % b.liebling)
	pruefe(b.haertester.name == "Anna", "ebenso beim härtesten Gegner")
	pruefe(Auswertung.lohnt_sich(b) and not Auswertung.lohnt_sich(Rundenwerte.new().bilanz()), "ohne Taten keine Auswertung")


func test_weg_ohne_einstiege() -> void:
	var w: Rundenwerte = Rundenwerte.new()
	for i: int in 11:
		w.gehe(Vector3(i * 0.1, i, 0.0))
	w.gehe(Vector3(80.0, 0.0, 0.0))
	w.gehe(Vector3(80.5, 0.0, 0.0))
	pruefe(absf(w.weg - 1.5) < 0.001, "Einstiege zählen nicht als Weg: %.2f" % w.weg)


func test_rekorde() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PFAD))
	pruefe(Rekorde.pruefe(&"tdm", {"abschuesse": 5, "schaden": 400, "weitester": 30}, PFAD).is_empty(), "die erste Runde hat keine Rekorde")
	pruefe(Rekorde.pruefe(&"tdm", {"abschuesse": 5, "schaden": 500, "weitester": 10}, PFAD) == {&"schaden": 400}, "nur wer mehr schafft, bricht ihn")
	pruefe(Rekorde.pruefe(&"duell", {"abschuesse": 9, "schaden": 900, "weitester": 90}, PFAD).is_empty(), "jede Spielart zählt für sich")
	pruefe(Rekorde.pruefe(&"tdm", {"abschuesse": 6, "schaden": 0, "weitester": 31}, PFAD) == {&"abschuesse": 5, &"weitester": 30}, "alte Bestwerte bleiben")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PFAD))


func test_anzeige_der_zahlen() -> void:
	pruefe(Auswertung.zahl(7) == "7" and Auswertung.zahl(1234) == "1.234" and Auswertung.zahl(1234567) == "1.234.567", "deutsche Schreibweise")
	var a: Auswertung = Auswertung.new()
	add_child(a)
	a.fuelle({"bilanz": Rundenwerte.new().bilanz(), "rekorde": {}, "spielart": "tdm", "karte": "calvarienberg"})
	pruefe(a.find_children("*", "Label", true, false).size() > 6, "auch eine leere Runde lässt sich zeigen")


func test_wechseln() -> void:
	var liste: Array[int] = [2, 5, 9]
	pruefe(Zuschauer.naechster(liste, 0, 1) == 2, "zuerst der erste")
	pruefe(Zuschauer.naechster(liste, 9, 1) == 2 and Zuschauer.naechster(liste, 2, -1) == 9, "im Kreis")
	pruefe(Zuschauer.naechster(liste, 4, 1) == 2, "ist er weg, wieder der erste")
	pruefe(Zuschauer.naechster([] as Array[int], 5, 1) == 0, "niemand da")
