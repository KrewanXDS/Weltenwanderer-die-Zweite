class_name Neuigkeitenkarte
extends Button
## Das neueste Update als Karte mit Bild unten rechts auf der Seite Spielen. Ein Klick öffnet die Neuigkeiten.

const BREIT: float = 400.0
const RAHMEN: int = 2
const BILD_HOCH: float = 135.0

var _bild: TextureRect = TextureRect.new()
var _text: VBoxContainer = VBoxContainer.new()
var _licht: Color = Color("6fe0cf")


func _ready() -> void:
	theme_type_variation = &"Kachel"
	focus_mode = FOCUS_NONE
	clip_contents = true
	var spalte: VBoxContainer = VBoxContainer.new()
	spalte.mouse_filter = MOUSE_FILTER_IGNORE
	spalte.add_theme_constant_override(&"separation", 0)
	add_child(spalte)
	spalte.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, RAHMEN)
	_bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bild.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bild.custom_minimum_size.y = BILD_HOCH
	_bild.mouse_filter = MOUSE_FILTER_IGNORE
	spalte.add_child(_bild)
	var rand: MarginContainer = MarginContainer.new()
	rand.mouse_filter = MOUSE_FILTER_IGNORE
	for seite: StringName in [&"margin_left", &"margin_right"]:
		rand.add_theme_constant_override(seite, 18)
	for seite: StringName in [&"margin_top", &"margin_bottom"]:
		rand.add_theme_constant_override(seite, 12)
	spalte.add_child(rand)
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	_text.add_theme_constant_override(&"separation", 4)
	rand.add_child(_text)
	spalte.minimum_size_changed.connect(func() -> void: _passe_an(spalte))
	_fuelle()
	_passe_an(spalte)


func faerbe(licht: Color) -> void:
	_licht = licht
	_fuelle()


## Ohne Bild, wenn rechts oben die Liste der Freunde Platz braucht
func zeige_klein(klein: bool) -> void:
	_bild.visible = not klein and _bild.texture != null


func _fuelle() -> void:
	for kind: Node in _text.get_children():
		_text.remove_child(kind)
		kind.queue_free()
	if Neuigkeiten.alle().is_empty():
		return
	var u: Neuigkeiten.Update = Neuigkeiten.alle()[0]
	if _bild.texture == null:
		_bild.texture = u.bild()
		_bild.visible = _bild.texture != null
	var kopf: Label = Neuigkeitenseite.neuestes(_licht)
	kopf.size_flags_horizontal = SIZE_EXPAND_FILL
	var titel: Label = Neuigkeitenseite.wort(u.titel, &"Ueberschrift")
	titel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var alle_updates: Label = Neuigkeitenseite.wort("Alle Updates")
	alle_updates.add_theme_font_override(&"font", Anzeigestil.FETT)
	alle_updates.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
	_text.add_child(_reihe([kopf, Neuigkeitenseite.wort(u.tag, &"Leise")]))
	_text.add_child(titel)
	_text.add_child(_reihe([Neuigkeitenseite.marke(u.art, _licht), Neuigkeitenseite.wort("von " + u.von, &"Leise"), alle_updates]))


static func _reihe(teile: Array[Label]) -> HBoxContainer:
	var reihe: HBoxContainer = HBoxContainer.new()
	reihe.mouse_filter = MOUSE_FILTER_IGNORE
	reihe.add_theme_constant_override(&"separation", 10)
	for teil: Label in teile:
		reihe.add_child(teil)
	return reihe


## Ein Knopf richtet sich nicht nach seinen Kindern. Die Karte wächst nach oben.
func _passe_an(spalte: Control) -> void:
	custom_minimum_size = Vector2(BREIT, spalte.get_combined_minimum_size().y + 2.0 * RAHMEN)
	offset_top = offset_bottom - custom_minimum_size.y
