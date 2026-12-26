extends Testfall
## Speichern, Laden und Begrenzen der Einstellungen.

const PFAD: String = "user://test_einstellungen.cfg"


func test_speichern_und_laden() -> void:
	Einstellungen.empfindlichkeit = 1.75
	Einstellungen.kopfwippen = false
	Einstellungen.speichere(PFAD)
	Einstellungen.empfindlichkeit = 1.0
	Einstellungen.kopfwippen = true
	Einstellungen.lade(PFAD)
	pruefe(is_equal_approx(Einstellungen.empfindlichkeit, 1.75) and not Einstellungen.kopfwippen, "kommt zurück")

	var datei: ConfigFile = ConfigFile.new()
	datei.set_value(Einstellungen.ABSCHNITT, "bildwinkel", 500.0)
	datei.set_value(Einstellungen.ABSCHNITT, "empfindlichkeit", "kaputt")
	datei.save(PFAD)
	Einstellungen.lade(PFAD)
	pruefe(Einstellungen.bildwinkel == 90.0, "Unsinn wird begrenzt")
	pruefe(is_equal_approx(Einstellungen.empfindlichkeit, 1.75), "falsche Art wird übergangen")
	DirAccess.remove_absolute(PFAD)
	Einstellungen.empfindlichkeit = 1.0
	Einstellungen.bildwinkel = 72.0
	Einstellungen.kopfwippen = true
