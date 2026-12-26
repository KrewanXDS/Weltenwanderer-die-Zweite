class_name Shopfenster
extends Control
## Fenster mit allen Waffen, gebaut wie der Shop aus dem Modus Sprengsatz (src/ui/shop.js im alten Spiel).
## Man stellt sich Hauptwaffe und Pistole einzeln zusammen. Öffnen und schließen mit B.

signal gewaehlt
signal geschlossen

const BILD: String = "res://assets/shop/%s.webp"
const WARE: Vector2 = Vector2(330, 164)
const SPALTEN: Dictionary[String, int] = {Warenliste.PISTOLEN: 1, "Nahkampf": 1, "Gewehre": 2}
const BERNSTEIN: Color = Color("e6a765")
const TINTE: Color = Color("06161b")

var _waren: Dictionary[StringName, Button] = {}
var _fertig: Button = Button.new()
var _hinweis: Label = Label.new()


func _init() -> void:
	hide()
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var grund: ColorRect = ColorRect.new()
	grund.color = Color(0.02, 0.059, 0.078, 0.84)
	grund.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(grund)
	var mitte: CenterContainer = CenterContainer.new()
	mitte.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(mitte)
	var spalte: VBoxContainer = VBoxContainer.new()
	spalte.add_theme_constant_override(&"separation", 22)
	mitte.add_child(spalte)
	spalte.add_child(_baue_kopf())
	var gruppen: HBoxContainer = HBoxContainer.new()
	gruppen.add_theme_constant_override(&"separation", 14)
	for gruppe: String in Warenliste.GRUPPEN:
		gruppen.add_child(_baue_gruppe(gruppe))
	spalte.add_child(gruppen)
	spalte.add_child(_baue_fuss())


func oeffne(hinweis: String) -> void:
	_hinweis.text = hinweis
	_fertig.text = Tastenbelegung.beschrifte("Fertig  ({shop})")
	_zeige()
	show()


func schliesse() -> void:
	if visible:
		hide()
		geschlossen.emit()


func waehle(kennung: StringName) -> void:
	if Warenliste.platz_von(kennung) == 1:
		Einstellungen.pistole = kennung
	else:
		Einstellungen.hauptwaffe = kennung
	Einstellungen.speichere()
	_zeige()
	gewaehlt.emit()


## Liegt der Shop auf einer Maustaste, bekämen sonst die Knöpfe den Klick.
func _input(ereignis: InputEvent) -> void:
	if is_visible_in_tree() and ereignis is InputEventMouseButton and ereignis.is_action_pressed(&"shop"):
		get_viewport().set_input_as_handled()
		schliesse()


func _unhandled_key_input(ereignis: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# Solange er offen ist, blättert und schaltet keine Taste dahinter
	get_viewport().set_input_as_handled()
	if ereignis.is_action_pressed(&"shop") or ereignis.is_action_pressed(&"ui_cancel"):
		schliesse()


func _zeige() -> void:
	for kennung: StringName in _waren:
		var da: bool = kennung in [Einstellungen.hauptwaffe, Einstellungen.pistole]
		var ware: Button = _waren[kennung]
		ware.disabled = da
		var preis: Label = ware.get_node("Preis")
		preis.text = "dabei" if da else "gratis"
		_faerbe(ware, false)


func _baue_kopf() -> Control:
	var kopf: HBoxContainer = HBoxContainer.new()
	kopf.add_theme_constant_override(&"separation", 26)
	var titel: Label = Label.new()
	titel.theme_type_variation = &"Titel"
	titel.text = "Shop"
	kopf.add_child(titel)
	_hinweis.theme_type_variation = &"Leise"
	_hinweis.size_flags_vertical = Control.SIZE_SHRINK_END
	kopf.add_child(_hinweis)
	return kopf


func _baue_gruppe(gruppe: String) -> Control:
	var spalte: VBoxContainer = VBoxContainer.new()
	spalte.add_theme_constant_override(&"separation", 8)
	var name_label: Label = Label.new()
	name_label.text = gruppe
	name_label.add_theme_font_size_override(&"font_size", 22)
	spalte.add_child(name_label)
	var gitter: GridContainer = GridContainer.new()
	gitter.columns = SPALTEN[gruppe]
	gitter.add_theme_constant_override(&"h_separation", 14)
	gitter.add_theme_constant_override(&"v_separation", 8)
	for kennung: StringName in Warenliste.GRUPPEN[gruppe]:
		_waren[kennung] = _baue_ware(Waffenregel.WAFFEN[Waffenregel.nummer_von(kennung)])
		gitter.add_child(_waren[kennung])
	spalte.add_child(gitter)
	return spalte


func _baue_ware(w: Waffendaten) -> Button:
	var ware: Button = Button.new()
	ware.name = str(w.kennung).capitalize()
	ware.custom_minimum_size = WARE
	for fall: Array in [[&"normal", Color(0.9, 0.945, 0.925, 0.09), 0], [&"hover", Anzeigestil.WEISS, 0], [&"pressed", Anzeigestil.WEISS, 0], [&"disabled", Color(BERNSTEIN, 0.2), 4]]:
		var kasten: StyleBoxFlat = StyleBoxFlat.new()
		kasten.bg_color = fall[1]
		kasten.border_width_left = fall[2]
		kasten.border_color = BERNSTEIN
		ware.add_theme_stylebox_override(fall[0], kasten)
	var bild: TextureRect = TextureRect.new()
	bild.texture = load(BILD % w.kennung)
	bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bild.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bild.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bild.position = Vector2(14, 8)
	bild.size = Vector2(WARE.x - 28, 104)
	ware.add_child(bild)
	ware.add_child(_beschrifte("Name", w.anzeigename, 21, Vector2(14, 110)))
	ware.add_child(_beschrifte("Art", "%s, %s" % [w.munition, w.feuerart()], 17, Vector2(14, 135)))
	var preis: Label = _beschrifte("Preis", "", 19, Vector2(14, 133))
	preis.size.x = WARE.x - 28
	preis.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ware.add_child(preis)
	ware.pressed.connect(waehle.bind(w.kennung))
	ware.mouse_entered.connect(_faerbe.bind(ware, true))
	ware.mouse_exited.connect(_faerbe.bind(ware, false))
	return ware


static func _beschrifte(name_neu: String, text: String, groesse: int, ort: Vector2) -> Label:
	var l: Label = Label.new()
	l.name = name_neu
	l.text = text
	l.position = ort
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", groesse)
	return l


## Unter der Maus ist die Ware hell, die Schrift also dunkel.
static func _faerbe(ware: Button, drauf: bool) -> void:
	var hell: bool = drauf and not ware.disabled
	(ware.get_node("Name") as Label).add_theme_color_override(&"font_color", TINTE if hell else Anzeigestil.WEISS)
	(ware.get_node("Art") as Label).add_theme_color_override(&"font_color", Color("1d3a40") if hell else Color("a3b8b8"))
	(ware.get_node("Preis") as Label).add_theme_color_override(&"font_color", BERNSTEIN if ware.disabled else TINTE if hell else Anzeigestil.WEISS)


func _baue_fuss() -> Control:
	var fuss: HBoxContainer = HBoxContainer.new()
	var hinweis: Label = Label.new()
	hinweis.theme_type_variation = &"Leise"
	hinweis.text = "Eine Hauptwaffe und eine Pistole. Hier ist alles frei."
	hinweis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fuss.add_child(hinweis)
	_fertig.name = "Fertig"
	_fertig.focus_mode = Control.FOCUS_NONE
	_fertig.pressed.connect(schliesse)
	fuss.add_child(_fertig)
	return fuss
