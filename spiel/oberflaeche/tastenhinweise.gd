class_name Tastenhinweise
extends HBoxContainer
## Kurze Hinweise für Neue unten in der Mitte, immer nur einer und passend zur Lage. Wer die Taste einmal benutzt hat,
## sieht ihren Hinweis nie wieder, sonst höchstens dreimal. Nach src/ui/hinweise.js.

const PFAD: String = "user://tipps.cfg"
const ABSCHNITT: String = "tipps"
const DAUER: float = 6.0
const PAUSE: float = 9.0
const HOECHSTENS: int = 3


## Was der Spieler gerade tut
class Moment:
	var laeuft: bool = false
	var sprintet: bool = false
	var geduckt: bool = false
	var waffen: int = 0
	## Sekunden am Stück in der Runde
	var zeit: float = 0.0


class Tipp:
	var kennung: StringName
	## Diese Tasten bringen ihn bei.
	var aktionen: Array[StringName]
	## Aktionen erscheinen als Taste, alles andere als Text.
	var teile: Array
	var passt: Callable

	func _init(neue_kennung: StringName, neue_aktionen: Array[StringName], neue_teile: Array, neues_passt: Callable) -> void:
		kennung = neue_kennung
		aktionen = neue_aktionen
		teile = neue_teile
		passt = neues_passt


## Wie oft jeder Hinweis schon zu sehen war
static var _stand: Dictionary[StringName, int] = {}
static var _geladen: bool = false

var _tipps: Array[Tipp] = [
	Tipp.new(&"sprint", [&"sprinten"], [&"sprinten", "gedrückt halten zum Sprinten"], func(l: Moment) -> bool: return l.laeuft and not l.sprintet and not l.geduckt and l.zeit > 5.0),
	Tipp.new(&"wechsel", [&"platz_1", &"platz_2", &"platz_wechseln"], [&"platz_1", "oder", &"platz_2", "Waffe wechseln, reihum mit", &"platz_wechseln"], func(l: Moment) -> bool: return l.waffen > 1 and l.zeit > 12.0),
	Tipp.new(&"liste", [&"tabelle"], [&"tabelle", "halten für den Punktestand"], func(l: Moment) -> bool: return l.zeit > 25.0),
	Tipp.new(&"shop", [&"shop"], [&"shop", "Shop öffnen und andere Waffen nehmen"], func(l: Moment) -> bool: return l.zeit > 40.0),
	Tipp.new(&"ducken", [&"ducken"], [&"ducken", "Ducken, im Sprint rutschen"], func(l: Moment) -> bool: return l.zeit > 55.0),
	Tipp.new(&"ansehen", [&"ansehen"], [&"ansehen", "Waffe oder Messer ansehen"], func(l: Moment) -> bool: return l.zeit > 90.0),
]
var _jetzt: Tipp
var _rest: float = 0.0
var _pause: float = 4.0
var _zeit: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override(&"separation", 9)
	modulate.a = 0.0
	_tipps = _tipps.filter(func(t: Tipp) -> bool: return Tastenbelegung.gibt_es(t.aktionen[0]))
	_lade()


## Gelernt ist gelernt, auch ohne Hinweis.
func merke(ereignis: InputEvent) -> void:
	for tipp: Tipp in _tipps:
		if _stand.get(tipp.kennung, 0) >= HOECHSTENS or not tipp.aktionen.any(func(a: StringName) -> bool: return ereignis.is_action_pressed(a)):
			continue
		_stand[tipp.kennung] = HOECHSTENS
		_speichere()
		if _jetzt == tipp:
			_verschwinde()


## lage = null, solange gerade nicht gespielt wird
func bild(dt: float, lage: Moment) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if _jetzt != null else 0.0, dt / 0.3)
	if lage == null or not Einstellungen.tastenhinweise:
		_zeit = 0.0
		_verschwinde()
		return
	_zeit += dt
	if _jetzt != null:
		_rest -= dt
		if _rest <= 0.0:
			_verschwinde()
		return
	_pause -= dt
	if _pause > 0.0:
		return
	lage.zeit = _zeit
	for tipp: Tipp in _tipps:
		if _stand.get(tipp.kennung, 0) < HOECHSTENS and tipp.passt.call(lage):
			_zeige(tipp)
			return
	_pause = 1.0


## Kennung des Hinweises, der gerade zu sehen ist, sonst leer
func zu_sehen() -> StringName:
	return _jetzt.kennung if _jetzt != null else &""


static func beginne_neu() -> void:
	_stand.clear()
	_geladen = true
	_speichere()


func _zeige(tipp: Tipp) -> void:
	_jetzt = tipp
	_rest = DAUER
	_stand[tipp.kennung] = _stand.get(tipp.kennung, 0) + 1
	_speichere()
	for kind: Node in get_children():
		kind.free()
	for teil: Variant in tipp.teile:
		if teil is StringName:
			add_child(_baue_taste(Tastenbelegung.name_von(teil)))
		else:
			add_child(Anzeigestil.wort(teil, Anzeigestil.NORMAL))


func _verschwinde() -> void:
	if _jetzt != null:
		_jetzt = null
		_pause = PAUSE


static func _baue_taste(text: String) -> Control:
	var taste: PanelContainer = PanelContainer.new()
	var kasten: StyleBoxFlat = Anzeigestil.kasten(Anzeigestil.WEISS, 4, Vector2(9, 1))
	taste.add_theme_stylebox_override(&"panel", kasten)
	taste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override(&"font", Anzeigestil.FETT)
	l.add_theme_color_override(&"font_color", Color("08141a"))
	taste.add_child(l)
	return taste


static func _lade() -> void:
	if _geladen:
		return
	_geladen = true
	var datei: ConfigFile = ConfigFile.new()
	datei.load(PFAD)
	if datei.has_section(ABSCHNITT):
		for kennung: String in datei.get_section_keys(ABSCHNITT):
			var wert: Variant = datei.get_value(ABSCHNITT, kennung)
			_stand[StringName(kennung)] = wert if wert is int else 0


static func _speichere() -> void:
	var datei: ConfigFile = ConfigFile.new()
	for kennung: StringName in _stand:
		datei.set_value(ABSCHNITT, kennung, _stand[kennung])
	datei.save(PFAD)
