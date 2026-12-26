class_name Abschussliste
extends VBoxContainer
## Oben rechts: wer wen womit ausgeschaltet hat. Neues steht oben, eigene Zeilen tragen links einen Streifen.

const DAUER: float = 7.0
const ZEILEN: int = 6


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)


func melde(taeter: int, opfer: int, waffe: Waffendaten, kopf: bool) -> void:
	var zeile: PanelContainer = PanelContainer.new()
	zeile.size_flags_horizontal = Control.SIZE_SHRINK_END
	zeile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zeile.add_theme_stylebox_override(&"panel", _rahmen(taeter == Sitzung.nr, opfer == Sitzung.nr))
	var teile: BoxContainer = Anzeigestil.reihe(10)
	zeile.add_child(teile)
	teile.add_child(_name(taeter))
	var umriss: Texture2D = Waffensymbole.bild(waffe.kennung)
	teile.add_child(Anzeigestil.bild(umriss, Vector2(60, 25)) if umriss != null else Anzeigestil.wort(waffe.anzeigename))
	if kopf:
		teile.add_child(Anzeigestil.bild(Symbole.symbol(&"kopf", Fadenkreuz.FARBEN[Fadenkreuz.Art.KOPF], 24), Vector2(24, 24)))
	teile.add_child(_name(opfer))
	add_child(zeile)
	move_child(zeile, 0)
	while get_child_count() > ZEILEN:
		get_child(-1).free()
	var weg: Tween = zeile.create_tween()
	weg.tween_property(zeile, "modulate:a", 0.0, 0.5).set_delay(DAUER)
	weg.tween_callback(zeile.queue_free)


static func _name(nr: int) -> Label:
	var wort: Label = Anzeigestil.wort(Sitzung.name_von(nr))
	wort.modulate = Anzeige.farbe_von(nr)
	return wort


static func _rahmen(eigener: bool, eigener_tod: bool) -> StyleBoxFlat:
	var beteiligt: bool = eigener or eigener_tod
	var kasten: StyleBoxFlat = Anzeigestil.kasten(Color(Anzeigestil.FLAECHE, 0.88 if beteiligt else 0.55), 4, Vector2(12, 2))
	if beteiligt:
		kasten.border_width_left = 4
		kasten.border_color = Anzeigestil.LEER if eigener_tod else Anzeige.EIGEN
	return kasten
