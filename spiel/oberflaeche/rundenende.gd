class_name Rundenende
extends CanvasLayer
## Rechts neben der Endtabelle: die eigene Auswertung. Mit Enter geht es ins Lager, sobald alle Menschen das wollen.

const BREITE: float = 420.0
const RAND: float = 40.0
## So viel Breite braucht die Tabelle daneben freizulassen.
const PLATZ: float = BREITE + RAND

var _spalte: VBoxContainer = VBoxContainer.new()
var _feld: PanelContainer = PanelContainer.new()
var _auswertung: Auswertung = Auswertung.new()
var _hinweis: Label = Label.new()
var _gefuellt: bool = false
var _will_zurueck: bool = false


func _ready() -> void:
	hide()
	add_child(_spalte)
	_spalte.anchor_left = 1.0
	_spalte.anchor_right = 1.0
	_spalte.anchor_top = 0.5
	_spalte.anchor_bottom = 0.5
	_spalte.offset_left = -PLATZ
	_spalte.offset_right = -RAND
	_spalte.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_spalte.grow_vertical = Control.GROW_DIRECTION_BOTH
	_spalte.add_theme_constant_override(&"separation", 14)
	_feld.add_child(_auswertung)
	_feld.hide()
	_hinweis.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hinweis.text = "Enter: gleich zurück ins Lager"
	_spalte.add_child(_feld)
	_spalte.add_child(_hinweis)


func fuelle() -> void:
	_auswertung.fuelle(Auswertung.letzte)
	_gefuellt = true
	_feld.show()


## Erst die Ehrung, dann zusammen mit der Tabelle
func _process(_dt: float) -> void:
	var da: bool = Sitzung.phase() == Spielserver.Phase.ENDE and Sitzung.restzeit() <= Sitzung.spielart().tabelle
	if da and not visible and _gefuellt:
		_auswertung.zaehle_hoch()
	visible = da


func _unhandled_input(ereignis: InputEvent) -> void:
	if not visible or _will_zurueck or ereignis.is_echo() or not ereignis.is_action_pressed(&"ui_text_submit"):
		return
	_will_zurueck = true
	_hinweis.text = "Warte auf die anderen"
	Netz.melde_bereit(true)
	get_viewport().set_input_as_handled()
