class_name Ladeanzeige
extends VBoxContainer
## Klein unter dem Fadenkreuz und nur, wenn es nötig ist: Nachladen mit Balken, knappes oder leeres Magazin.

var _text: Label = Anzeigestil.wort("")
var _balken: ProgressBar = Anzeigestil.balken(Vector2(130, 4))


func _ready() -> void:
	add_theme_constant_override(&"separation", 2)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_balken.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(_text)
	add_child(_balken)


func zeige(waffen: Waffenregel) -> void:
	_text.text = hinweis(waffen)
	_text.modulate = Anzeigestil.LEER if _text.text == "Keine Munition mehr" else Color.WHITE
	_balken.visible = waffen.laedt()
	if waffen.laedt():
		_balken.value = 1.0 - waffen.laden_rest / maxf(0.01, waffen.laden_dauer)


static func hinweis(waffen: Waffenregel) -> String:
	if waffen.waffe().ist_nahkampf():
		return ""
	var im_magazin: int = waffen.magazine[waffen.platz]
	var vorrat: int = waffen.vorraete[waffen.platz]
	if waffen.laedt():
		return "Nachladen"
	if vorrat > 0:
		return "R   Nachladen" if im_magazin * 4 <= waffen.waffe().magazin else ""
	return "Keine Munition mehr" if im_magazin == 0 else ""
