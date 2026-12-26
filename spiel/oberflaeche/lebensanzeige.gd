class_name Lebensanzeige
extends HBoxContainer
## Unten links: Leben als große Zahl, daneben der Balken.

const KNAPP_AB: int = 50
const LEER_AB: int = 25

var _zahl: Label = Anzeigestil.wort("100", Anzeigestil.GROSS, true)
var _balken: ProgressBar = Anzeigestil.balken(Vector2(250, 11))


func _ready() -> void:
	add_theme_constant_override(&"separation", 16)
	_zahl.custom_minimum_size.x = 142
	_zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_zahl)
	add_child(_balken)


func zeige(leben: int) -> void:
	_zahl.text = str(leben)
	_zahl.modulate = farbe_fuer(leben)
	_balken.value = leben / Teilnehmer.LEBEN
	_balken.modulate = _zahl.modulate


static func farbe_fuer(leben: int) -> Color:
	if leben <= LEER_AB:
		return Anzeigestil.LEER
	return Anzeigestil.KNAPP if leben <= KNAPP_AB else Anzeigestil.WEISS
