extends Spielserver
## Eine ganze Runde nur mit Bots, so schnell der Rechner kann. Beobachtet, ob jemand hängen bleibt.
## godot --headless --fixed-fps 60 --path spiel res://tests/botrunde.tscn -- --karte=calvarienberg --spielart=tdm --sofort --dauerhaft --port=…
## Schreibt am Ende eine Zeile "BOTRUNDE {…}" mit dem Ergebnis.

## So lange darf ein Bot höchstens auf demselben Fleck bleiben, wenn er keinen Gegner sieht.
const HAENGT_NACH: float = 8.0

var _anker: Dictionary[int, Array] = {}
var _haenger: Array = []
var _festgesessen: int = 0
var _strecke: float = 0.0
var _zuletzt: Dictionary[int, Vector3] = {}
var _gemeldet: bool = false
var _unten: int = 0
var _seit_ms: int = Time.get_ticks_msec()


func _physics_process(dt: float) -> void:
	super(dt)
	if _phase == Phase.RUNDE:
		for b: Teilnehmer in _bots:
			_beobachte(b)
	elif _phase == Phase.ENDE and not _gemeldet:
		_gemeldet = true
		_melde()


func _beobachte(b: Teilnehmer) -> void:
	var ort: Vector3 = b.spieler.bewegung.zustand.ort
	if _zuletzt.has(b.nr) and ort.distance_to(_zuletzt[b.nr]) < 1.0:
		_strecke += ort.distance_to(_zuletzt[b.nr])
	_zuletzt[b.nr] = ort
	if ort.y < -20.0:
		_unten += 1
	if not b.lebt() or not _laeuft() or b.bot.ziel != null or not _anker.has(b.nr) or ort.distance_to(_anker[b.nr][0]) > 1.0:
		_anker[b.nr] = [ort, _takt]
	elif _takt - _anker[b.nr][1] == roundi(HAENGT_NACH * 60.0):
		_haenger.append([b.name, ort.snapped(Vector3.ONE * 0.1)])


func _melde() -> void:
	for b: Teilnehmer in _bots:
		_festgesessen += b.bot.weg.festgesessen
	print("BOTRUNDE ", JSON.stringify({
		"punkte": _punkte, "sieger": _sieger, "sekunden": (_takt - _start) / 60, "haenger": _haenger, "festgesessen": _festgesessen,
		"strecke": roundi(_strecke), "gefallen": _unten, "bots": _bots.size(),
		"abschuesse": _bots.map(func(b: Teilnehmer) -> int: return b.abschuesse), "rechenzeit": (Time.get_ticks_msec() - _seit_ms) / 1000.0,
	}))
	get_tree().quit()
