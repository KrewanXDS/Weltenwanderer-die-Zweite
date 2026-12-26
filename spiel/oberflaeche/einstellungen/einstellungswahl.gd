class_name Einstellungswahl
extends VBoxContainer
## Knöpfe für die Bereiche einer Einstellungsseite

@export var seite: Einstellungsseite

var _knoepfe: Dictionary[Einstellungsseite.Bereich, Button] = {}


func _ready() -> void:
	var gruppe: ButtonGroup = ButtonGroup.new()
	for bereich: Einstellungsseite.Bereich in Einstellungsseite.NAMEN:
		var knopf: Button = Button.new()
		knopf.name = Einstellungsseite.NAMEN[bereich]
		knopf.text = Einstellungsseite.NAMEN[bereich]
		knopf.theme_type_variation = &"Kachel"
		knopf.alignment = HORIZONTAL_ALIGNMENT_LEFT
		knopf.toggle_mode = true
		knopf.button_group = gruppe
		knopf.pressed.connect(func() -> void: seite.zeige(bereich))
		add_child(knopf)
		_knoepfe[bereich] = knopf
	seite.gewechselt.connect(func() -> void:
		for bereich: Einstellungsseite.Bereich in _knoepfe:
			_knoepfe[bereich].set_pressed_no_signal(bereich == seite.aktiv))
