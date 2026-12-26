class_name Rekorde
extends RefCounted
## Eigene Bestwerte je Spielart. Liegen in user://rekorde.cfg, nur auf diesem Rechner.

const PFAD: String = "user://rekorde.cfg"
const NAMEN: Array[StringName] = [&"abschuesse", &"schaden", &"weitester"]


## Vergleicht eine Runde mit den bisherigen Bestwerten und merkt sich neue. Ergebnis: neuer Rekord -> alter Wert.
## In der ersten Runde einer Spielart gilt nichts als neuer Rekord.
static func pruefe(spielart: StringName, bilanz: Dictionary, pfad: String = PFAD) -> Dictionary[StringName, int]:
	var datei: ConfigFile = ConfigFile.new()
	datei.load(pfad)
	var kannte: bool = datei.has_section(spielart)
	var neu: Dictionary[StringName, int] = {}
	for name: StringName in NAMEN:
		var roh: Variant = datei.get_value(spielart, name, 0)
		var alt: int = roh if roh is int else 0
		if kannte and bilanz[name] > alt:
			neu[name] = alt
		datei.set_value(spielart, name, maxi(alt, bilanz[name]))
	datei.save(pfad)
	return neu
