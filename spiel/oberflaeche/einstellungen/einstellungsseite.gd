class_name Einstellungsseite
extends ScrollContainer
## Rechte Seite im Menü und in der Pause: zeigt einen Bereich der Einstellungen. Die Knöpfe dazu hat Einstellungswahl.

signal gewechselt

enum Bereich { GRAFIK, ANZEIGE, TON, STEUERUNG }

const NAMEN: Dictionary[Bereich, String] = {Bereich.GRAFIK: "Grafik", Bereich.ANZEIGE: "Anzeige", Bereich.TON: "Ton", Bereich.STEUERUNG: "Steuerung"}
## Führen direkt in ihren Bereich, wie im alten Weltenwanderer
const TASTEN: Dictionary[Key, Bereich] = {KEY_F1: Bereich.STEUERUNG, KEY_F3: Bereich.TON, KEY_F4: Bereich.GRAFIK, KEY_F7: Bereich.ANZEIGE}
const RAND_RECHTS: int = 22

var aktiv: Bereich = Bereich.GRAFIK

var _bereiche: Dictionary[Bereich, Einstellungsbereich] = {}


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	_bereiche = {Bereich.GRAFIK: BereichGrafik.new(), Bereich.ANZEIGE: BereichAnzeige.new(), Bereich.TON: BereichTon.new(), Bereich.STEUERUNG: BereichSteuerung.new()}
	var rand: MarginContainer = MarginContainer.new()
	rand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rand.add_theme_constant_override(&"margin_right", RAND_RECHTS)
	add_child(rand)
	for bereich: Bereich in _bereiche:
		_bereiche[bereich].name = NAMEN[bereich]
		_bereiche[bereich].hide()
		rand.add_child(_bereiche[bereich])


func zeige(bereich: Bereich = aktiv) -> void:
	schliesse()
	aktiv = bereich
	_bereiche[aktiv].oeffne()
	_bereiche[aktiv].show()
	scroll_vertical = 0
	gewechselt.emit()


## Beim Schließen des Fensters: Was noch wartet, bricht ab, alles wird gespeichert.
func schliesse() -> void:
	_bereiche[aktiv].schliesse()
	_bereiche[aktiv].hide()
	Einstellungen.speichere()
	Tastenbelegung.speichere()


## F1, F3, F4 oder F7, sonst -1
static func bereich_fuer(ereignis: InputEvent) -> int:
	var k: InputEventKey = ereignis as InputEventKey
	return TASTEN.get(k.physical_keycode, -1) if k != null and k.pressed and not k.echo else -1
