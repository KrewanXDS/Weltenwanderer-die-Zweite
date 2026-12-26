class_name Anzeige
extends CanvasLayer
## Anzeige beim Spielen: Fadenkreuz, Munition, Ergebnis des letzten Schusses und Meldungen.

const INFO_DAUER: float = 3.0

var _info_rest: float = 0.0

@onready var fadenkreuz: Fadenkreuz = %Fadenkreuz
@onready var _waffe: Label = %Waffe
@onready var _magazin: Label = %Magazin
@onready var _vorrat: Label = %Vorrat
@onready var _info: Label = %Info
@onready var _meldung: Label = %Meldung
@onready var _meldungsfeld: Control = %Meldungsfeld
@onready var _munition: Control = %Munition


func _ready() -> void:
	_info.text = ""
	_munition.hide()
	fadenkreuz.hide()


func melde(text: String) -> void:
	_meldung.text = text
	_meldungsfeld.visible = not text.is_empty()


## Ergebnis eines Schusses vom Server
func zeige_schuss(schuss: Dictionary) -> void:
	if not schuss.has("ziel"):
		return
	fadenkreuz.zeige_treffer(schuss.kopf, schuss.has("umgefallen"))
	Klang.spiele(trefferklang(schuss), self, -12.0, 0.0, Klang.BUS_TROCKEN)
	_info.text = beschreibe(schuss)
	_info_rest = INFO_DAUER


static func trefferklang(schuss: Dictionary) -> StringName:
	if schuss.has("umgefallen"):
		return &"treffer_kill"
	return &"treffer_kopf" if schuss.kopf else &"treffer_leben"


static func beschreibe(schuss: Dictionary) -> String:
	var teile: PackedStringArray = []
	if schuss.has("ringe"):
		teile.append("%d Ringe" % schuss.ringe if schuss.ringe != 1 else "1 Ring")
	else:
		teile.append("Kopftreffer" if schuss.kopf else "Treffer")
	teile.append("%d Schaden" % schuss.schaden)
	teile.append("%d m" % roundi(schuss.entfernung))
	if schuss.has("umgefallen"):
		teile.append("ausgeschaltet")
	return "   ".join(teile)


func bild(dt: float, wer: Steuerung) -> void:
	var waffen: Waffenregel = wer.spieler.waffen
	_munition.show()
	fadenkreuz.show()
	_waffe.text = waffen.waffe().anzeigename
	_magazin.text = str(waffen.magazine[waffen.platz])
	_magazin.modulate = Color(1.0, 0.42, 0.3) if waffen.magazine[waffen.platz] * 4 <= waffen.waffe().magazin else Color.WHITE
	var vorrat: String = "∞" if waffen.vorrat_endlos else str(waffen.vorraete[waffen.platz])
	_vorrat.text = "lädt nach" if waffen.laedt() else "/ " + vorrat
	_info_rest = maxf(0.0, _info_rest - dt)
	_info.modulate.a = clampf(_info_rest * 2.0, 0.0, 1.0)

	var halb: float = fadenkreuz.size.y * 0.5
	var winkel: float = waffen.streuwinkel(wer.spieler.bewegung.zustand)
	var weit: float = halb * tan(deg_to_rad(winkel)) / tan(deg_to_rad(wer.kamera.fov) * 0.5)
	fadenkreuz.abstand = lerpf(fadenkreuz.abstand, weit, 1.0 - exp(-20.0 * dt))
	fadenkreuz.deckkraft = 1.0 - smoothstep(0.0, 0.6, wer.sicht.zielen)
