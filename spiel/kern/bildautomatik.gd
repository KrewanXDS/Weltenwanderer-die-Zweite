class_name Bildautomatik
extends RefCounted
## Entscheidet für die Stufe "Auto": Läuft es dauerhaft zu langsam, geht es eine Stufe tiefer, bei viel Luft wieder höher.
## Eine Stufe, die schon einmal zu langsam war, kommt bis zum Neustart nicht wieder. So pendelt nichts.

const REIHE: PackedStringArray = ["niedrig", "mittel", "hoch"]
const RUNTER_NACH: float = 5.0
const HOCH_NACH: float = 20.0
## So wenig der erlaubten Zeit darf ein Bild höchstens kosten, damit die nächste Stufe sicher passt.
const LUFT: float = 0.45

var _langsam: float = 0.0
var _schnell: float = 0.0
var _hoechstens: int = REIHE.size() - 1


## last = Rechenzeit eines Bildes in ms, 0 = unbekannt. Ergibt die Stufe, die jetzt gelten soll.
func pruefe(stufe: String, bildrate: float, last: float, mindestens: float, dt: float) -> String:
	var nr: int = REIHE.find(stufe)
	_langsam = _langsam + dt if bildrate < mindestens else 0.0
	_schnell = _schnell + dt if last > 0.0 and last < LUFT * 1000.0 / mindestens and bildrate >= mindestens else 0.0
	if _langsam >= RUNTER_NACH and nr > 0:
		_hoechstens = nr - 1
		beginne_neu()
		return REIHE[nr - 1]
	if _schnell >= HOCH_NACH and nr < _hoechstens:
		beginne_neu()
		return REIHE[nr + 1]
	return stufe


func beginne_neu() -> void:
	_langsam = 0.0
	_schnell = 0.0


func vergiss() -> void:
	beginne_neu()
	_hoechstens = REIHE.size() - 1
