class_name Taktuhr
extends RefCounted
## Schätzt beim Spieler, in welchem Takt der Server gerade ist, und sagt, welcher Takt der anderen Spieler
## gezeichnet wird. Er liegt 100 ms zurück, so ist fast immer schon das nächste Bild da.

const VERZOEGERUNG: float = 6.0
const ANPASSEN: float = 0.05
## Ab so vielen Takten Abstand wird neu gestellt statt angeglichen.
const SPRUNG: float = 15.0

## Takt, der zuletzt gezeichnet wurde. Geht mit jeder Eingabe an den Server.
var gezeigt: float = 0.0

var _versatz: float = 0.0
var _gestellt: bool = false


func melde(takt: int, jetzt: float) -> void:
	var neu: float = takt - jetzt
	if not _gestellt or absf(neu - _versatz) > SPRUNG:
		_versatz = neu
		_gestellt = true
		gezeigt = jetzt + _versatz - VERZOEGERUNG
	else:
		_versatz += (neu - _versatz) * ANPASSEN


## jetzt = eigene Zeit in Takten. Läuft nie rückwärts.
func ruecke_vor(jetzt: float) -> float:
	if _gestellt:
		gezeigt = maxf(gezeigt, jetzt + _versatz - VERZOEGERUNG)
	return gezeigt


static func eigene_zeit() -> float:
	return Time.get_ticks_usec() * 1.0e-6 * Engine.physics_ticks_per_second
