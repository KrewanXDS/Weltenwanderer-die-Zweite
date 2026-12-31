class_name Bildratenanzeige
extends CanvasLayer
## Bildrate als kleine Zahl oben links, im Lager und in der Runde. Nach src/ui/fps.js.

const NIEDRIG: int = 30
const MITTEL: int = 50

var _zahl: Label = Label.new()


func _ready() -> void:
	layer = 90
	_zahl.position = Vector2(16, 2)
	_zahl.modulate.a = 0.85
	_zahl.add_theme_font_override(&"font", Anzeigestil.FETT)
	_zahl.add_theme_font_size_override(&"font_size", 17)
	_zahl.add_theme_constant_override(&"outline_size", 5)
	_zahl.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6))
	add_child(_zahl)


func zeige(bildrate: int) -> void:
	_zahl.text = "%d FPS" % bildrate
	_zahl.add_theme_color_override(&"font_color", farbe(bildrate))


static func farbe(bildrate: int) -> Color:
	return Color("ff5a45") if bildrate < NIEDRIG else Color("ffb84d") if bildrate < MITTEL else Color.WHITE
