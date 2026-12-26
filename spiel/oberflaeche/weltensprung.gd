extends CanvasLayer
## Rundenstart durch das Portal, zugleich der Ladebildschirm (Autoload "Weltensprung"). Das Bild der Karte
## wächst aus dem Portal, dahinter wird geladen. Die neue Szene ruft raus(), sobald sie zu sehen ist.
## Vorlage: src/ui/weltensprung.js im alten Weltenwanderer.

const RUNDE: String = "res://runde/runde.tscn"
const MENUE: String = "res://oberflaeche/hauptmenue.tscn"
const REIN: float = 0.62
const RAUS: float = 0.7
## Kürzer stehen zu bleiben sähe wie ein Fehler aus.
const MINDESTENS_MS: int = 1250
## Nie hängen bleiben
const HOECHSTENS: float = 30.0
const GANZ: float = 2.4
const TIPPS: Array[String] = [
	"Zielen macht die Waffe ruhig, Hocken noch ruhiger.",
	"Wer rennt und dann duckt, rutscht ein Stück.",
	"Fünf Sekunden ohne Treffer, dann heilst du von selbst.",
	"Nach dem Einstieg bist du zweieinhalb Sekunden geschützt, bis du schießt.",
	"Mit Q und E blätterst du im Lager durch die Reiter.",
	"Halte {tabelle} gedrückt, um zu sehen, wer vorn liegt.",
	"Ein Treffer am Kopf zählt doppelt.",
]

var aktiv: bool = false

var _lauf: Tween
var _seit_ms: int = 0
var _tipp: int = randi() % TIPPS.size()
var _wartet: Array[String] = []
var _szene: String = ""

@onready var _bild: ColorRect = %Bild
@onready var _stoff: ShaderMaterial = _bild.material
@onready var _text: Control = %Text
@onready var _zeile: Label = %Zeile
@onready var _name: Label = %Name
@onready var _hinweis: Label = %Hinweis


func _ready() -> void:
	hide()
	set_process(false)


## Lädt schon einmal im Hintergrund, während die Figuren noch zum Portal gehen.
func bereite_runde_vor(karte: String) -> void:
	for pfad: String in _pfade(karte):
		ResourceLoader.load_threaded_request(pfad)


## von = Mitte des Portals, 0 bis 1 über den Bildschirm
func in_die_runde(karte: Kartenliste.Eintrag, zeile: String, von: Vector2) -> void:
	bereite_runde_vor(karte.id)
	_stoff.set_shader_parameter(&"bild", karte.bild())
	_hinweis.text = Tastenbelegung.beschrifte(TIPPS[_tipp % TIPPS.size()])
	_tipp += 1
	_reise(RUNDE, _pfade(karte.id), zeile, karte.anzeigename, karte.farbe, von, true)


func ins_lager(farbe: Color) -> void:
	ResourceLoader.load_threaded_request(MENUE)
	_hinweis.text = ""
	_reise(MENUE, [MENUE], "Zurück ins", "Lager", farbe, Vector2(0.5, 0.5), false)


## Die neue Szene ist zu sehen: öffnen.
func raus() -> void:
	if not aktiv:
		return
	aktiv = false
	set_process(false)
	var warten: float = maxf(0.0, MINDESTENS_MS - (Time.get_ticks_msec() - _seit_ms)) / 1000.0
	_beginne_lauf()
	_lauf.tween_interval(warten + 0.01)
	_lauf.tween_callback(_stoff.set_shader_parameter.bind(&"mitte", Vector2(0.5, 0.5)))
	_lauf.tween_property(_text, "modulate:a", 0.0, 0.2)
	_lauf.tween_property(_stoff, "shader_parameter/innen", 1.3, RAUS).from(0.001).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_lauf.tween_callback(hide)


func _reise(szene: String, pfade: Array[String], zeile: String, titel: String, farbe: Color, von: Vector2, mit_bild: bool) -> void:
	aktiv = true
	_seit_ms = Time.get_ticks_msec()
	_szene = szene
	_wartet = pfade
	_zeile.text = zeile
	_zeile.add_theme_color_override(&"font_color", farbe)
	_name.text = titel
	_text.modulate.a = 0.0
	_stoff.set_shader_parameter(&"licht", farbe)
	_stoff.set_shader_parameter(&"mitte", von)
	_stoff.set_shader_parameter(&"seiten", _bild.size.aspect())
	_stoff.set_shader_parameter(&"mit_bild", 1.0 if mit_bild else 0.0)
	_stoff.set_shader_parameter(&"innen", 0.0)
	_stoff.set_shader_parameter(&"aussen", 0.001)
	show()
	_beginne_lauf()
	_lauf.tween_property(_stoff, "shader_parameter/aussen", GANZ, REIN).from(0.001).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_lauf.parallel().tween_property(_text, "modulate:a", 1.0, 0.35).set_delay(0.28)
	_lauf.tween_callback(set_process.bind(true))


func _beginne_lauf() -> void:
	if _lauf != null:
		_lauf.kill()
	_lauf = create_tween()


## Läuft erst, wenn das Bild alles verdeckt.
func _process(_dt: float) -> void:
	if _szene.is_empty():
		if Time.get_ticks_msec() - _seit_ms > HOECHSTENS * 1000.0:
			raus()
		return
	for pfad: String in _wartet:
		if ResourceLoader.load_threaded_get_status(pfad) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	var szene: PackedScene = ResourceLoader.load_threaded_get(_szene) if ResourceLoader.load_threaded_get_status(_szene) == ResourceLoader.THREAD_LOAD_LOADED else load(_szene)
	_szene = ""
	get_tree().change_scene_to_packed(szene)


static func _pfade(karte: String) -> Array[String]:
	return [RUNDE, Karte.pfad(karte)]
