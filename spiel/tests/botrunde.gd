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
## Je Charakter: Abschüsse, Tode, Sekunden in Deckung, Rückzüge
var _arten: Dictionary[String, Array] = {}
var _taktik: Dictionary[int, Bottaktik.Art] = {}
## Abschüsse mit dem Messer, Treffer damit und wie oft jemand es gezogen hat
var _messer: Array[int] = [0, 0, 0]
var _haelt_messer: Dictionary[int, bool] = {}
var _seit_ms: int = Time.get_ticks_msec()


func _physics_process(dt: float) -> void:
	super(dt)
	if _phase == Phase.RUNDE:
		for b: Teilnehmer in _bots:
			_beobachte(b)
	elif _phase == Phase.ENDE and not _gemeldet:
		_gemeldet = true
		_melde()


func _verletze(opfer: Teilnehmer, taeter: Teilnehmer, schuss: Dictionary) -> void:
	super(opfer, taeter, schuss)
	if schuss.has("ruecken"):
		_messer[0] += int(schuss.has("umgefallen"))
		_messer[1] += int(schuss.has("opfer"))


func _beobachte(b: Teilnehmer) -> void:
	var haelt: bool = b.lebt() and b.spieler.waffen.platz == Waffenregel.PLATZ_MESSER
	_messer[2] += int(haelt and not _haelt_messer.get(b.nr, false))
	_haelt_messer[b.nr] = haelt
	var ort: Vector3 = b.spieler.bewegung.zustand.ort
	if _zuletzt.has(b.nr) and ort.distance_to(_zuletzt[b.nr]) < 1.0:
		_strecke += ort.distance_to(_zuletzt[b.nr])
	_zuletzt[b.nr] = ort
	var a: Array = _arten.get_or_add(b.bot.werte.anzeigename, [0, 0, 0.0, 0])
	if b.lebt() and b.bot.taktik.in_deckung() and b.bot.taktik.ist_da:
		a[2] += 1.0 / 60.0
	if b.bot.taktik.art != _taktik.get(b.nr) and b.bot.taktik.art == Bottaktik.Art.RUECKZUG:
		a[3] += 1
	_taktik[b.nr] = b.bot.taktik.art
	if ort.y < -20.0:
		_unten += 1
	if not b.lebt() or not _laeuft() or b.bot.ziel != null or b.bot.wartet or not _anker.has(b.nr) or ort.distance_to(_anker[b.nr][0]) > 1.0:
		_anker[b.nr] = [ort, _takt]
	elif _takt - _anker[b.nr][1] == roundi(HAENGT_NACH * 60.0):
		_haenger.append([b.name, ort.snapped(Vector3.ONE * 0.1)])


func _melde() -> void:
	for b: Teilnehmer in _bots:
		_festgesessen += b.bot.weg.festgesessen
		_arten[b.bot.werte.anzeigename][0] += b.abschuesse
		_arten[b.bot.werte.anzeigename][1] += b.tode
	print("BOTRUNDE ", JSON.stringify({
		"punkte": _punkte, "sieger": _sieger, "sekunden": (_takt - _start) / 60, "haenger": _haenger, "festgesessen": _festgesessen,
		"strecke": roundi(_strecke), "gefallen": _unten, "bots": _bots.size(), "arten": _arten, "messer": _messer,
		"abschuesse": _bots.map(func(b: Teilnehmer) -> int: return b.abschuesse), "rechenzeit": (Time.get_ticks_msec() - _seit_ms) / 1000.0,
	}))
	get_tree().quit()
