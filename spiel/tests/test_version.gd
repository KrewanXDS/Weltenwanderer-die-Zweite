extends Testfall


func test_vergleich_nach_zahlen_statt_text() -> void:
	pruefe(Version.ist_neuer("0.1.10", "0.1.9"), "0.1.10 ist neuer als 0.1.9")
	pruefe(Version.ist_neuer("1.0.0", "0.99.99"), "1.0.0 ist neuer als 0.99.99")
	pruefe(not Version.ist_neuer("0.1.9", "0.1.10"), "0.1.9 ist nicht neuer als 0.1.10")
	pruefe(not Version.ist_neuer("0.1.9", "0.1.9"), "gleiche Version ist nicht neuer")


func test_ungueltige_versionen() -> void:
	for text: String in ["", "1", "1.2", "1.2.3.4", "0.1.0-entwicklung", "a.b.c", "1..2", "-1.0.0"]:
		pruefe(not Version.ist_veroeffentlicht(text), "'%s' ist keine Version" % text)
		pruefe(not Version.ist_neuer(text, "0.0.1"), "'%s' ist kein Update" % text)
