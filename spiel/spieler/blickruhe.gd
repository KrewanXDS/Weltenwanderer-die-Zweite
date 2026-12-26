class_name Blickruhe
extends RefCounted
## Der Körper folgt Stufen hart, der Blick gleitet nach (SPIELREGELN.md, Abschnitt 2).
## Die Feder kennt das mittlere Steigtempo, deshalb hängt der Blick auf Treppen nicht nach.

const FEDER: float = 17.0
const STEIGEN: float = 0.11
const LUFT: float = 12.0
const TIEF: float = 0.46
const HOCH: float = 0.6
## Ab so vielen Metern in einem Takt war es ein Ortswechsel.
const SPRUNG: float = 1.2

## Abstand des Blicks vom Körper in Metern, senkrecht
var abstand: float = 0.0

var _tempo: float = 0.0
var _steigen: float = 0.0
var _am_boden: bool = false


func takt(dt: float, hub: float, boden: bool, auge: float) -> void:
	var war: bool = _am_boden
	_am_boden = boden
	if absf(hub) > SPRUNG:
		abstand = 0.0
		_tempo = 0.0
		_steigen = 0.0
		return
	var steigtempo: float = hub / dt
	if boden and war:
		_steigen += (steigtempo - _steigen) * (1.0 - exp(-dt / STEIGEN))
		_tempo += (-FEDER * FEDER * abstand + 2.0 * FEDER * (_steigen - _tempo)) * dt
		abstand += _tempo * dt - hub
	elif boden:
		# Landung: kurz in die Knie
		_tempo = clampf(_tempo * 0.25, -1.6, 0.0)
		_steigen = 0.0
		abstand += _tempo * dt
	else:
		abstand *= exp(-LUFT * dt)
		_tempo = steigtempo
		_steigen = steigtempo
	var begrenzt: float = clampf(abstand, -minf(TIEF, auge * 0.6), HOCH)
	if begrenzt != abstand:
		abstand = begrenzt
		_tempo = steigtempo
