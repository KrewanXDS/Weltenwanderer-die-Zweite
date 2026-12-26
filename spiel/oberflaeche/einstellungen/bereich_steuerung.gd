class_name BereichSteuerung
extends Einstellungsbereich
## Maus und Tasten. Nach src/ui/steuerung.js.

const MAUS: Array[Array] = [
	[&"empfindlichkeit", "Mausempfindlichkeit", ""],
	[&"empfindlichkeit_zielen", "Beim Zielen", "Über Kimme und Korn oder Rotpunkt"],
	[&"empfindlichkeit_fernrohr", "Im Zielfernrohr", "Zusätzlich zur Vergrößerung"],
	[&"senkrecht", "Senkrecht", "Hoch und runter im Verhältnis zu links und rechts"],
]
const ZENTIMETER_JE_ZOLL: float = 2.54

var _tasten: Tastenliste = Tastenliste.new()
var _weg: Label


func _init() -> void:
	super()
	for eintrag: Array in MAUS:
		_feinregler(eintrag[0], eintrag[1], eintrag[2], _zeige_weg)
	var zeile: HBoxContainer = _zeile("DPI deiner Maus", " ")
	_weg = zeile.get_child(0).get_child(1)
	zeile.add_child(_zahlenfeld(&"dpi", "DPI deiner Maus", ganz, _zeige_weg))
	_schalter(&"maus_umkehren", "Mausachse umkehren", "Maus nach vorn blickt nach unten")
	add_child(_tasten)
	_auffrischen.append(_zeige_weg)


func oeffne() -> void:
	super()
	_tasten.oeffne()


func schliesse() -> void:
	_tasten.brich_ab()


func _zeige_weg() -> void:
	_weg.text = ("Eine ganze Drehung braucht %.1f cm Mausweg" % zentimeter_je_drehung(Einstellungen.empfindlichkeit, Einstellungen.dpi)).replace(".", ",")


static func zentimeter_je_drehung(empfindlichkeit: float, dpi: int) -> float:
	return TAU / (Steuerung.MAUS * empfindlichkeit) / dpi * ZENTIMETER_JE_ZOLL
