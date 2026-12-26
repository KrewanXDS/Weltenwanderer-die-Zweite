class_name Einstellungen
extends RefCounted
## Persönliche Einstellungen. Liegen in user://einstellungen.cfg.

const PFAD: String = "user://einstellungen.cfg"
const ABSCHNITT: String = "spiel"
const NAMEN: Array[StringName] = [
	&"empfindlichkeit", &"empfindlichkeit_zielen", &"empfindlichkeit_fernrohr", &"bildwinkel", &"lautstaerke", &"musik", &"kopfwippen", &"tempoeffekt", &"vollbild",
	&"spielername", &"hauptwaffe", &"pistole", &"startwaffe", &"letzte_adresse", &"port"
]

static var empfindlichkeit: float = 1.0
## Zusätzlicher Faktor beim Zielen
static var empfindlichkeit_zielen: float = 1.0
## Dasselbe im Zielfernrohr
static var empfindlichkeit_fernrohr: float = 1.0
## Senkrechter Bildwinkel in Grad
static var bildwinkel: float = 72.0
static var lautstaerke: float = 0.8
## 0 schaltet sie aus. Wirkt im Quadrat, so ist der Regler gleichmäßiger.
static var musik: float = 0.7
static var kopfwippen: bool = true
static var tempoeffekt: bool = true
static var vollbild: bool = false
## So heißt man bei den anderen.
static var spielername: String = ""
## Im Shop gewählte Waffen, siehe waffen/warenliste.gd
static var hauptwaffe: String = "grenzer"
static var pistole: String = "stechling"
## Platz der Waffe, die man beim Einstieg in der Hand hält
static var startwaffe: int = 0
## Adresse des Servers, dem man zuletzt beigetreten ist, auch mit Port
static var letzte_adresse: String = ""
## Port für eine selbst eröffnete Runde
static var port: int = 27420


static func lade(pfad: String = PFAD) -> void:
	var datei: ConfigFile = ConfigFile.new()
	if datei.load(pfad) == OK:
		for name: StringName in NAMEN:
			var wert: Variant = datei.get_value(ABSCHNITT, name, lies(name))
			if typeof(wert) == typeof(lies(name)):
				(Einstellungen as GDScript).set(name, wert)
	empfindlichkeit = clampf(empfindlichkeit, 0.05, 10.0)
	empfindlichkeit_zielen = clampf(empfindlichkeit_zielen, 0.05, 10.0)
	empfindlichkeit_fernrohr = clampf(empfindlichkeit_fernrohr, 0.05, 10.0)
	bildwinkel = clampf(bildwinkel, 55.0, 90.0)
	lautstaerke = clampf(lautstaerke, 0.0, 1.0)
	musik = clampf(musik, 0.0, 1.0)
	startwaffe = clampi(startwaffe, 0, 1)
	port = clampi(port, 1024, 65535)


static func speichere(pfad: String = PFAD) -> void:
	var datei: ConfigFile = ConfigFile.new()
	for name: StringName in NAMEN:
		datei.set_value(ABSCHNITT, name, lies(name))
	datei.save(pfad)


static func wende_an() -> void:
	AudioServer.set_bus_volume_linear(0, lautstaerke)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(&"Musik"), musik * musik)
	if DisplayServer.get_name() != "headless":
		var ziel: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if vollbild else DisplayServer.WINDOW_MODE_WINDOWED
		if vollbild != (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(ziel)


# get() und set() gibt es für statische Werte nur über das Skript selbst.
static func lies(name: StringName) -> Variant:
	return (Einstellungen as GDScript).get(name)


static func setze(name: StringName, wert: Variant) -> void:
	(Einstellungen as GDScript).set(name, wert)
	wende_an()
