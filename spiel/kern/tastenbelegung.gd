class_name Tastenbelegung
extends RefCounted
## Jeder legt seine Tasten selbst fest, wie in src/game/tasten.js des alten Weltenwanderers. Die Vorgaben stehen
## in project.godot, die eigene Wahl in user://tasten.cfg und nur dort, wo sie abweicht.
##
## Neue Taste im Spiel: Aktion in project.godot anlegen und hier unter AKTIONEN eintragen. Texte im Spiel nennen
## Tasten nie fest, sondern mit name_von(&"aktion") oder {aktion} und beschrifte().
##
## Eine Taste steht hier als Text: "t87" (Ort auf der Tastatur), "t4194325:1" (linke Umschalttaste), "m1" (Maus).

const PFAD: String = "user://tasten.cfg"
const ABSCHNITT: String = "tasten"
const PLAETZE: int = 2
## Gruppe → Aktion → Name im Menü
const AKTIONEN: Dictionary[String, Dictionary] = {
	"Bewegung": {
		&"vor": "Vorwärts", &"zurueck": "Rückwärts", &"links": "Links", &"rechts": "Rechts", &"sprinten": "Sprinten",
		&"springen": "Springen, klettern", &"ducken": "Ducken, im Sprint rutschen", &"liegen": "Hinlegen",
	},
	"Kampf": {
		&"feuer": "Schießen, Messerhieb", &"zielen": "Zielen, Messerstich", &"nachladen": "Nachladen, bei vollem Magazin ansehen",
		&"ansehen": "Waffe oder Messer ansehen", &"platz_1": "Erste Waffe", &"platz_2": "Zweite Waffe", &"platz_3": "Messer",
		&"platz_wechseln": "Waffe wechseln",
	},
	"Welt und Team": {&"benutzen": "Türen öffnen und schließen", &"tabelle": "Spielerliste", &"shop": "Shop"},
}
## Tasten des Menüs und des Systems lassen sich nicht vergeben.
const FEST: Array[Key] = [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_META, KEY_MENU, KEY_PRINT, KEY_NONE, KEY_UNKNOWN]
const NAMEN: Dictionary[Key, String] = {
	KEY_SPACE: "Leertaste", KEY_SHIFT: "Umschalt", KEY_CTRL: "Strg", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_CAPSLOCK: "Feststelltaste",
	KEY_BACKSPACE: "Rücktaste", KEY_DELETE: "Entf", KEY_INSERT: "Einfg", KEY_HOME: "Pos1", KEY_END: "Ende", KEY_PAGEUP: "Bild auf",
	KEY_PAGEDOWN: "Bild ab", KEY_UP: "Pfeil hoch", KEY_DOWN: "Pfeil runter", KEY_LEFT: "Pfeil links", KEY_RIGHT: "Pfeil rechts",
	KEY_NUMLOCK: "Num", KEY_SCROLLLOCK: "Rollen", KEY_PAUSE: "Pause", KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num −",
	KEY_KP_MULTIPLY: "Num ×", KEY_KP_DIVIDE: "Num ÷", KEY_KP_PERIOD: "Num ,",
}
const MAUSNAMEN: Dictionary[MouseButton, String] = {
	MOUSE_BUTTON_LEFT: "Linksklick", MOUSE_BUTTON_RIGHT: "Rechtsklick", MOUSE_BUTTON_MIDDLE: "Mittelklick",
	MOUSE_BUTTON_WHEEL_UP: "Mausrad hoch", MOUSE_BUTTON_WHEEL_DOWN: "Mausrad runter", MOUSE_BUTTON_WHEEL_LEFT: "Mausrad links",
	MOUSE_BUTTON_WHEEL_RIGHT: "Mausrad rechts", MOUSE_BUTTON_XBUTTON1: "Maustaste 4", MOUSE_BUTTON_XBUTTON2: "Maustaste 5",
}
## Beschriftung der deutschen Tastatur, falls das System die echte nicht verrät
const DEUTSCH: Dictionary[Key, String] = {
	KEY_Y: "Z", KEY_Z: "Y", KEY_BRACKETLEFT: "Ü", KEY_BRACKETRIGHT: "+", KEY_SEMICOLON: "Ö", KEY_APOSTROPHE: "Ä",
	KEY_BACKSLASH: "#", KEY_MINUS: "ß", KEY_EQUAL: "´", KEY_QUOTELEFT: "^", KEY_SLASH: "-",
}


## Was sich beim Belegen für eine andere Aktion geändert hat
class Folge:
	var name: String
	## Dorthin ist sie gewandert, leer = entfernt
	var taste: String
	## Sie hat jetzt gar keine Taste mehr.
	var leer: bool


static var _belegung: Dictionary[StringName, PackedStringArray] = {}
static var _beschriftung: Dictionary[StringName, String] = {}


# ---------- Laden und Speichern ----------
static func lade(pfad: String = PFAD) -> void:
	var datei: ConfigFile = ConfigFile.new()
	datei.load(pfad)
	var eigene: Dictionary[StringName, PackedStringArray] = {}
	_belegung.clear()
	for aktion: StringName in aktionen():
		var wert: Variant = datei.get_value(ABSCHNITT, aktion, "")
		if wert is PackedStringArray:
			var tasten: PackedStringArray = wert
			tasten.resize(PLAETZE)
			for i: int in PLAETZE:
				if _ereignis(tasten[i]) == null or ist_fest(tasten[i]):
					tasten[i] = ""
			eigene[aktion] = tasten
	# Kommt mit einem Update eine Aktion dazu, deren Taste schon vergeben ist, behält die eigene Wahl Vorrang.
	var vergeben: PackedStringArray = []
	for tasten: PackedStringArray in eigene.values():
		vergeben.append_array(tasten)
	for aktion: StringName in aktionen():
		var tasten: PackedStringArray = eigene.get(aktion, vorgabe(aktion))
		if not eigene.has(aktion):
			for i: int in PLAETZE:
				if vergeben.has(tasten[i]):
					tasten[i] = ""
		_belegung[aktion] = tasten
	_wende_an()


static func speichere(pfad: String = PFAD) -> void:
	var datei: ConfigFile = ConfigFile.new()
	for aktion: StringName in _belegung:
		if _belegung[aktion] != vorgabe(aktion):
			datei.set_value(ABSCHNITT, aktion, _belegung[aktion])
	datei.save(pfad)


static func setze_zurueck() -> void:
	for aktion: StringName in aktionen():
		_belegung[aktion] = vorgabe(aktion)
	_wende_an()


## Alle Aktionen, die es in dieser Version gibt
static func aktionen() -> Array[StringName]:
	var liste: Array[StringName] = []
	for gruppe: String in AKTIONEN:
		for aktion: StringName in AKTIONEN[gruppe]:
			if gibt_es(aktion):
				liste.append(aktion)
	return liste


static func gibt_es(aktion: StringName) -> bool:
	return ProjectSettings.has_setting("input/" + aktion)


static func vorgabe(aktion: StringName) -> PackedStringArray:
	var tasten: PackedStringArray = []
	for ereignis: InputEvent in (ProjectSettings.get_setting("input/" + aktion) as Dictionary).events:
		tasten.append(taste_aus(ereignis))
	tasten.resize(PLAETZE)
	return tasten


static func _wende_an() -> void:
	_beschriftung.clear()
	for aktion: StringName in _belegung:
		InputMap.action_erase_events(aktion)
		for taste: String in _belegung[aktion]:
			if not taste.is_empty():
				InputMap.action_add_event(aktion, _ereignis(taste))


# ---------- Belegen ----------
static func tasten_von(aktion: StringName) -> PackedStringArray:
	return _belegung.get(aktion, vorgabe(aktion))


static func titel(aktion: StringName) -> String:
	for gruppe: String in AKTIONEN:
		if AKTIONEN[gruppe].has(aktion):
			return AKTIONEN[gruppe][aktion]
	return ""


## Vergibt eine Taste, leer = Platz räumen. Lag sie woanders, bekommt jene Aktion die bisherige Taste dieses Platzes.
static func belege(aktion: StringName, platz: int, taste: String) -> Array[Folge]:
	var folgen: Array[Folge] = []
	var meine: PackedStringArray = _belegung[aktion]
	var alt: String = meine[platz]
	if taste == alt or (not taste.is_empty() and ist_fest(taste)):
		return folgen
	if not taste.is_empty() and meine[1 - platz] == taste:
		meine[1 - platz] = alt
	meine[platz] = taste
	_belegung[aktion] = meine
	if not taste.is_empty():
		for andere: StringName in _belegung:
			var platz_dort: int = _belegung[andere].find(taste) if andere != aktion else -1
			if platz_dort < 0:
				continue
			var tauscht: bool = not alt.is_empty() and not meine.has(alt)
			_belegung[andere][platz_dort] = alt if tauscht else ""
			var folge: Folge = Folge.new()
			folge.name = titel(andere)
			folge.taste = alt if tauscht else ""
			folge.leer = ist_leer(andere)
			folgen.append(folge)
	_wende_an()
	return folgen


static func ist_leer(aktion: StringName) -> bool:
	return "".join(_belegung[aktion]).is_empty()


static func ist_fest(taste: String) -> bool:
	var ereignis: InputEventKey = _ereignis(taste) as InputEventKey
	if ereignis == null:
		return false
	var k: Key = ereignis.physical_keycode
	return FEST.has(k) or (k >= KEY_F1 and k <= KEY_F35)


## Gedrückte Taste als Text, leer bei allem anderen
static func taste_aus(ereignis: InputEvent) -> String:
	if ereignis is InputEventMouseButton:
		return "m%d" % (ereignis as InputEventMouseButton).button_index
	if ereignis is InputEventKey:
		var k: InputEventKey = ereignis
		return "t%d" % k.physical_keycode + (":%d" % k.location if k.location != KEY_LOCATION_UNSPECIFIED else "")
	return ""


static func _ereignis(taste: String) -> InputEvent:
	var teile: PackedStringArray = taste.substr(1).split(":")
	if not teile[0].is_valid_int():
		return null
	if taste.begins_with("m") and MAUSNAMEN.has(teile[0].to_int()):
		var maus: InputEventMouseButton = InputEventMouseButton.new()
		maus.button_index = teile[0].to_int() as MouseButton
		return maus
	if taste.begins_with("t"):
		var k: InputEventKey = InputEventKey.new()
		k.physical_keycode = teile[0].to_int() as Key
		k.location = clampi(teile[1].to_int(), 0, 2) as KeyLocation if teile.size() > 1 else KEY_LOCATION_UNSPECIFIED
		return k
	return null


# ---------- Beschriftung ----------
static func tastenname(taste: String) -> String:
	var ereignis: InputEvent = _ereignis(taste)
	if ereignis == null:
		return "nicht belegt"
	if ereignis is InputEventMouseButton:
		return MAUSNAMEN[(ereignis as InputEventMouseButton).button_index]
	var k: InputEventKey = ereignis
	var ort: Key = k.physical_keycode
	if ort >= KEY_KP_0 and ort <= KEY_KP_9:
		return "Num %d" % (ort - KEY_KP_0)
	if NAMEN.has(ort):
		return NAMEN[ort] + (" rechts" if k.location == KEY_LOCATION_RIGHT else "")
	if DisplayServer.get_name() == "headless":
		return DEUTSCH.get(ort, OS.get_keycode_string(ort))
	var schrift: Key = DisplayServer.keyboard_get_label_from_physical(ort)
	return String.chr(schrift).to_upper() if schrift > KEY_SPACE and schrift < KEY_SPECIAL else OS.get_keycode_string(ort)


## Name der Taste, auf der die Aktion gerade liegt
static func name_von(aktion: StringName) -> String:
	if not _beschriftung.has(aktion):
		var tasten: PackedStringArray = tasten_von(aktion)
		var ganzes_rad: bool = tasten.has("m%d" % MOUSE_BUTTON_WHEEL_UP) and tasten.has("m%d" % MOUSE_BUTTON_WHEEL_DOWN)
		_beschriftung[aktion] = "Mausrad" if ganzes_rad else tastenname(tasten[0] if not tasten[0].is_empty() else tasten[1])
	return _beschriftung[aktion]


## Setzt für {aktion} die Taste ein: "Mit {tabelle} siehst du, wer vorn liegt."
static func beschrifte(text: String) -> String:
	for aktion: StringName in aktionen():
		if text.contains("{%s}" % aktion):
			text = text.replace("{%s}" % aktion, name_von(aktion))
	return text
