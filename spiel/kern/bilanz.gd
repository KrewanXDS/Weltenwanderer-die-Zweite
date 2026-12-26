class_name Bilanz
extends RefCounted
## Zählt mit, was man in Runden mit anderen geschafft hat. Liegt in user://bilanz.cfg, nur auf diesem Rechner.

const PFAD: String = "user://bilanz.cfg"
const ABSCHNITT: String = "bilanz"
const NAMEN: Array[StringName] = [&"runden", &"siege", &"abschuesse", &"tode", &"schuesse", &"treffer", &"kopftreffer", &"sekunden"]

static var werte: Dictionary[StringName, int] = {}


static func lade(pfad: String = PFAD) -> void:
	var datei: ConfigFile = ConfigFile.new()
	datei.load(pfad)
	for name: StringName in NAMEN:
		var wert: Variant = datei.get_value(ABSCHNITT, name, 0)
		werte[name] = maxi(0, wert) if wert is int else 0


static func speichere(pfad: String = PFAD) -> void:
	var datei: ConfigFile = ConfigFile.new()
	for name: StringName in NAMEN:
		datei.set_value(ABSCHNITT, name, werte.get(name, 0))
	datei.save(pfad)


static func zaehle(name: StringName, um: int = 1) -> void:
	werte[name] = werte.get(name, 0) + um


## Ergebnis eines eigenen Schusses, wie ihn der Server meldet. Scheiben zählen nicht als Treffer.
## Mit dem Messer zählen nur die Abschüsse, die Trefferquote gehört den Schusswaffen.
static func zaehle_schuss(schuss: Dictionary) -> void:
	if schuss.has("ruecken"):
		zaehle(&"abschuesse", int(schuss.has("opfer") and schuss.has("umgefallen")))
		return
	zaehle(&"schuesse")
	if schuss.has("opfer") and not schuss.has("geschuetzt"):
		zaehle(&"treffer")
		zaehle(&"kopftreffer", int(schuss.kopf))
		zaehle(&"abschuesse", int(schuss.has("umgefallen")))
	# Schrot kann mehrere auf einmal ausschalten
	for treffer: Dictionary in schuss.get("weitere", []):
		zaehle(&"abschuesse", int(treffer.has("opfer") and treffer.has("umgefallen")))


static func anteil(teil: StringName, ganzes: StringName) -> float:
	return werte.get(teil, 0) / float(maxi(1, werte.get(ganzes, 0)))


static func spielzeit() -> String:
	var minuten: int = floori(werte.get(&"sekunden", 0) / 60.0)
	return "%d h %02d min" % [floori(minuten / 60.0), minuten % 60] if minuten >= 60 else "%d min" % minuten
