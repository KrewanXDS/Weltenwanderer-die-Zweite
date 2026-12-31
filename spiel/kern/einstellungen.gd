class_name Einstellungen
extends RefCounted
## Persönliche Einstellungen. Liegen in user://einstellungen.cfg.

const PFAD: String = "user://einstellungen.cfg"
const ABSCHNITT: String = "spiel"
const NAMEN: Array[StringName] = [
	&"empfindlichkeit", &"empfindlichkeit_zielen", &"empfindlichkeit_fernrohr", &"senkrecht", &"dpi", &"maus_umkehren",
	&"bildwinkel", &"kopfwippen", &"tempoeffekt", &"vollbild",
	&"lautstaerke", &"laut_schuesse", &"laut_umgebung", &"laut_eigenes", &"musik", &"geraeuschanzeige",
	&"kreuz_form", &"kreuz_farbe", &"kreuz_laenge", &"kreuz_dicke", &"kreuz_abstand", &"kreuz_dynamisch", &"kreuz_kontur",
	&"anzeigegroesse", &"schadenszahlen", &"magazinhinweis", &"tastenhinweise",
	&"grafikstufe", &"auto_stufe", &"eigene_grafik", &"bildgrenze", &"mindestrate", &"vsync", &"bildrate_zeigen",
	&"spielername", &"hauptwaffe", &"pistole", &"startwaffe", &"letzte_adresse", &"port"
]
const FORMEN: Dictionary[String, String] = {"kreuzpunkt": "Kreuz mit Punkt", "kreuz": "Kreuz", "punkt": "Punkt", "kreis": "Kreis mit Punkt"}
const FARBEN: Dictionary[String, String] = {"ffffff": "Weiß", "7dff6b": "Grün", "4fe8ff": "Türkis", "ffe14d": "Gelb", "ff6bd6": "Pink", "ff5a45": "Rot"}
## Kleinster und größter Wert, wie im alten Weltenwanderer
const GRENZEN: Dictionary[StringName, Vector2] = {
	&"empfindlichkeit": Vector2(0.01, 10.0), &"empfindlichkeit_zielen": Vector2(0.01, 10.0), &"empfindlichkeit_fernrohr": Vector2(0.01, 10.0),
	&"senkrecht": Vector2(0.01, 10.0), &"dpi": Vector2(100, 32000), &"bildwinkel": Vector2(55.0, 90.0),
	&"lautstaerke": Vector2(0.0, 1.0), &"laut_schuesse": Vector2(0.0, 1.0), &"laut_umgebung": Vector2(0.0, 1.0), &"laut_eigenes": Vector2(0.0, 1.0),
	&"musik": Vector2(0.0, 1.0), &"kreuz_laenge": Vector2(2, 16), &"kreuz_dicke": Vector2(1, 4), &"kreuz_abstand": Vector2(-4, 12),
	&"anzeigegroesse": Vector2(80, 130), &"startwaffe": Vector2(0, 1), &"port": Vector2(1024, 65535),
	&"bildgrenze": Vector2(0, 240), &"mindestrate": Vector2(30, 75),
}
## Der Bereich Anzeige lässt sich für sich zurücksetzen.
const ANZEIGE_VORGABE: Dictionary[StringName, Variant] = {
	&"kreuz_form": "kreuzpunkt", &"kreuz_farbe": "ffffff", &"kreuz_laenge": 6, &"kreuz_dicke": 1, &"kreuz_abstand": 0,
	&"kreuz_dynamisch": true, &"kreuz_kontur": true, &"anzeigegroesse": 100, &"schadenszahlen": true, &"magazinhinweis": true, &"tastenhinweise": true,
}
## Der Regler für alles wirkt im Quadrat wie die anderen. Damit klingt die Vorgabe von 80 % so laut wie vor den Gruppen.
const GESAMT: float = 1.25

static var empfindlichkeit: float = 1.0
## Zusätzlicher Faktor beim Zielen
static var empfindlichkeit_zielen: float = 1.0
## Dasselbe im Zielfernrohr
static var empfindlichkeit_fernrohr: float = 1.0
## Hoch und runter im Verhältnis zu links und rechts
static var senkrecht: float = 1.0
## Nur für die Anzeige des Mauswegs
static var dpi: int = 800
## Maus nach vorn blickt nach unten
static var maus_umkehren: bool = false
## Senkrechter Bildwinkel in Grad
static var bildwinkel: float = 72.0
## Alle Lautstärken wirken im Quadrat, so sind die Regler gleichmäßiger. 0 ist stumm.
static var lautstaerke: float = 0.8
static var laut_schuesse: float = 1.0
static var laut_umgebung: float = 1.0
static var laut_eigenes: float = 0.8
static var musik: float = 0.7
## Ring um das Fadenkreuz, der Schüsse, Schritte und Türen zeigt
static var geraeuschanzeige: bool = true
## Aussehen des Fadenkreuzes, siehe FORMEN und FARBEN
static var kreuz_form: String = "kreuzpunkt"
static var kreuz_farbe: String = "ffffff"
static var kreuz_laenge: int = 6
static var kreuz_dicke: int = 1
static var kreuz_abstand: int = 0
## Zeigt die Streuung
static var kreuz_dynamisch: bool = true
static var kreuz_kontur: bool = true
## Prozent
static var anzeigegroesse: int = 100
static var schadenszahlen: bool = true
static var magazinhinweis: bool = true
static var tastenhinweise: bool = true
static var kopfwippen: bool = true
static var tempoeffekt: bool = true
static var vollbild: bool = false
## Siehe kern/grafik.gd
static var grafikstufe: String = "auto"
## Bei welcher Stufe "Auto" gerade steht
static var auto_stufe: String = "hoch"
static var eigene_grafik: Dictionary = {}
## Bilder je Sekunde, 0 = keine Grenze
static var bildgrenze: int = 0
static var mindestrate: int = 45
static var vsync: bool = true
static var bildrate_zeigen: bool = true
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
	for name: StringName in GRENZEN:
		_schreibe(name, clampf(lies(name), GRENZEN[name].x, GRENZEN[name].y))
	if not FORMEN.has(kreuz_form):
		kreuz_form = ANZEIGE_VORGABE.kreuz_form
	if not FARBEN.has(kreuz_farbe):
		kreuz_farbe = ANZEIGE_VORGABE.kreuz_farbe
	if not Grafik.NAMEN.has(grafikstufe):
		grafikstufe = Grafik.AUTO
	if not Bildautomatik.REIHE.has(auto_stufe):
		auto_stufe = "hoch"


static func speichere(pfad: String = PFAD) -> void:
	var datei: ConfigFile = ConfigFile.new()
	for name: StringName in NAMEN:
		datei.set_value(ABSCHNITT, name, lies(name))
	datei.save(pfad)


static func wende_an() -> void:
	AudioServer.set_bus_volume_linear(0, GESAMT * lautstaerke * lautstaerke)
	var gruppen: Dictionary[StringName, float] = {Klang.SCHUESSE: laut_schuesse, Klang.UMGEBUNG: laut_umgebung, Klang.EIGENES: laut_eigenes, &"Musik": musik}
	for bus: StringName in gruppen:
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), gruppen[bus] * gruppen[bus])
	if DisplayServer.get_name() != "headless":
		var ziel: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if vollbild else DisplayServer.WINDOW_MODE_WINDOWED
		if vollbild != (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(ziel)
	Grafik.wende_an()


# get() und set() gibt es für statische Werte nur über das Skript selbst.
static func lies(name: StringName) -> Variant:
	return (Einstellungen as GDScript).get(name)


static func setze(name: StringName, wert: Variant) -> void:
	_schreibe(name, wert)
	wende_an()


## Regler liefern Kommazahlen, ganze Werte bleiben hier trotzdem ganz.
static func _schreibe(name: StringName, wert: Variant) -> void:
	(Einstellungen as GDScript).set(name, roundi(wert) if lies(name) is int else wert)
