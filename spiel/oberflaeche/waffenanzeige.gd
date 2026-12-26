class_name Waffenanzeige
extends VBoxContainer
## Unten rechts: die Waffe in der Hand groß mit Umriss, Magazin und Vorrat, darüber klein die übrigen.

const PLAETZE: Array[StringName] = [&"platz_1", &"platz_2", &"platz_3"]

var _uebrige: Array[Control] = []
var _hand_bild: TextureRect = Anzeigestil.bild(null, Vector2(146, 62))
var _hand_name: Label = Anzeigestil.wort("")
var _hand_munition: Label = Anzeigestil.wort("")
var _magazin: Label = Anzeigestil.wort("", Anzeigestil.GROSS, true)
var _vorrat: Label = Anzeigestil.wort("", 25)


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 8)
	var hand: BoxContainer = Anzeigestil.reihe(16)
	hand.alignment = BoxContainer.ALIGNMENT_END
	var links: BoxContainer = Anzeigestil.reihe(0, true)
	links.alignment = BoxContainer.ALIGNMENT_END
	_hand_bild.size_flags_horizontal = Control.SIZE_SHRINK_END
	links.add_child(_hand_bild)
	var zeile: BoxContainer = Anzeigestil.reihe(8)
	zeile.alignment = BoxContainer.ALIGNMENT_END
	_hand_munition.modulate = Color(Anzeigestil.LEISE, 0.75)
	zeile.add_child(_hand_name)
	zeile.add_child(_hand_munition)
	links.add_child(zeile)
	hand.add_child(links)
	var rechts: BoxContainer = Anzeigestil.reihe(-10, true)
	rechts.alignment = BoxContainer.ALIGNMENT_END
	# Feste Breite, damit beim Schießen nichts hin und her rutscht
	rechts.custom_minimum_size.x = 118
	for l: Label in [_magazin, _vorrat]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rechts.add_child(l)
	_vorrat.modulate = Anzeigestil.LEISE
	hand.add_child(rechts)
	add_child(hand)


func zeige(waffen: Waffenregel) -> void:
	while _uebrige.size() < waffen.traegt.size():
		_uebrige.append(_baue_zeile(_uebrige.size()))
	for i: int in _uebrige.size():
		_uebrige[i].visible = i != waffen.platz and i < waffen.traegt.size()
		if not _uebrige[i].visible:
			continue
		(_uebrige[i].get_child(0) as Label).text = Tastenbelegung.name_von(PLAETZE[i]) if i < PLAETZE.size() else ""
		(_uebrige[i].get_child(1) as TextureRect).texture = Waffensymbole.bild(Waffenregel.WAFFEN[waffen.traegt[i]].kennung)
		var anzahl: Label = _uebrige[i].get_child(2)
		anzahl.text = "" if Waffenregel.WAFFEN[waffen.traegt[i]].ist_nahkampf() else str(waffen.magazine[i])
		anzahl.modulate = Anzeigestil.LEER if waffen.magazine[i] == 0 else Color.WHITE
	var waffe: Waffendaten = waffen.waffe()
	_hand_bild.texture = Waffensymbole.bild(waffe.kennung)
	_hand_name.text = waffe.anzeigename
	_hand_munition.text = waffe.munition
	_magazin.text = str(waffen.magazine[waffen.platz])
	_magazin.modulate = farbe_fuer(waffen.magazine[waffen.platz], waffe.magazin)
	_vorrat.text = "∞" if waffen.vorrat_endlos else str(waffen.vorraete[waffen.platz])
	if waffe.ist_nahkampf():
		_magazin.text = ""
		_vorrat.text = ""


## Höchstens ein Viertel im Magazin ist knapp
static func farbe_fuer(rest: int, voll: int) -> Color:
	if rest <= 0:
		return Anzeigestil.LEER
	return Anzeigestil.KNAPP if rest * 4 <= voll else Anzeigestil.WEISS


func _baue_zeile(platz: int) -> Control:
	var zeile: BoxContainer = Anzeigestil.reihe(10)
	zeile.alignment = BoxContainer.ALIGNMENT_END
	zeile.modulate.a = 0.78
	zeile.add_child(Anzeigestil.wort(""))
	(zeile.get_child(0) as Label).modulate = Color(Anzeigestil.LEISE, 0.75)
	zeile.add_child(Anzeigestil.bild(null, Vector2(72, 30)))
	var anzahl: Label = Anzeigestil.wort("", Anzeigestil.NORMAL)
	anzahl.custom_minimum_size.x = 34
	anzahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	zeile.add_child(anzahl)
	add_child(zeile)
	move_child(zeile, platz)
	return zeile
