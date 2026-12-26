class_name Botmesser
extends RefCounted
## Wann ein Bot zum Messer greift und wie er damit angreift, nach botMesser.js im alten Spiel. Es gelten die
## Werte der Menschen. Drei Anlässe: keine Munition mehr, leeres Magazin aus der Nähe, Gegner mit dem Rücken zu ihm.

enum Anlass { KEINER, LEER, LADEN, RUECKEN }

const TAKTE: float = 60.0
## So nah muss der Gegner je Anlass sein.
const WEIT: Dictionary[Anlass, float] = {Anlass.LEER: 12.0, Anlass.LADEN: 4.5, Anlass.RUECKEN: 6.0}
const HOEHE: float = 1.3
## So dicht geht er heran.
const NAH: float = 1.25
## Halbe Breite des Gegners
const KOERPER: float = 0.3
## Entscheidet einmal je Gegner und Anlass, sonst würde er früher oder später immer ziehen.
const WAHL_GILT: float = 5.0
const HOECHSTENS: float = 5.0
## So lange behält er es noch in der Hand, wenn der Anlass vorbei ist.
const NACHLAUF: float = 0.7
## Nach dem Wegstecken braucht er einen Moment, bis er wieder schießt.
const WEGSTECKEN: float = 0.45

var _ich: Teilnehmer
var _werte: Botwerte
var _anlass: Anlass = Anlass.KEINER
var _gegner: Teilnehmer
var _ende: int = 0
var _bis: int = 0
var _naechster_ab: int = 0
var _wahl: Array = []


func _init(ich: Teilnehmer, werte: Botwerte) -> void:
	_ich = ich
	_werte = werte


func vergiss() -> void:
	_anlass = Anlass.KEINER
	_gegner = null
	_wahl = []


## Will er jetzt mit dem Messer an diesen Gegner? ziel = null, wenn er keinen sieht.
func will(takt: int, ziel: Teilnehmer) -> bool:
	if ziel != null and _passt(takt, ziel):
		_bis = takt + roundi(NACHLAUF * TAKTE)
		return true
	if _anlass != Anlass.KEINER and (takt >= _bis or ziel != _gegner):
		_anlass = Anlass.KEINER
		_gegner = null
	return false


func _passt(takt: int, ziel: Teilnehmer) -> bool:
	var weg: Vector3 = ziel.spieler.bewegung.zustand.ort - _ich.spieler.bewegung.zustand.ort
	var weit: float = Vector2(weg.x, weg.z).length()
	if absf(weg.y) > HOEHE or _ich.spieler.bewegung.zustand.klettert:
		return false
	if _anlass != Anlass.KEINER and ziel == _gegner:
		# Angefangen: dranbleiben, außer der Gegner läuft davon oder dreht sich rechtzeitig um
		return takt < _ende and weit < WEIT[_anlass] + 2.0 and not (_anlass == Anlass.RUECKEN and weit > 2.5 and not _im_ruecken(ziel))
	var neu: Anlass = _finde_anlass(ziel)
	if neu == Anlass.KEINER or weit > WEIT[neu]:
		return false
	if _wahl.is_empty() or _wahl[0] != ziel.nr or _wahl[1] != neu or takt - _wahl[2] > WAHL_GILT * TAKTE:
		_wahl = [ziel.nr, neu, takt, randf()]
	if _wahl[3] > lust(neu, _werte) + (0.35 if weit < 2.2 else 0.0):
		return false
	_anlass = neu
	_gegner = ziel
	_ende = takt + roundi(HOECHSTENS * TAKTE)
	_naechster_ab = takt
	return true


func _finde_anlass(ziel: Teilnehmer) -> Anlass:
	var waffen: Waffenregel = _ich.spieler.waffen
	var im_magazin: int = 0
	var uebrig: int = 0
	for i: int in waffen.traegt.size():
		im_magazin += waffen.magazine[i]
		uebrig += waffen.vorraete[i]
	if im_magazin + uebrig == 0:
		return Anlass.LEER
	if waffen.laedt() or im_magazin == 0:
		return Anlass.LADEN
	return Anlass.RUECKEN if _im_ruecken(ziel) else Anlass.KEINER


static func lust(anlass: Anlass, werte: Botwerte) -> float:
	match anlass:
		Anlass.LEER:
			return 0.1 + werte.mut * 0.5
		Anlass.LADEN:
			return 0.2 + werte.druck * 0.6
		Anlass.RUECKEN:
			return 0.1 + werte.druck * 0.5
	return 0.0


func _im_ruecken(ziel: Teilnehmer) -> bool:
	return Nahkampf.von_hinten(_ich.spieler.bewegung.zustand.ort, Lage.von(ziel.spieler, ziel.nr, true, false))


## Tasten für diesen Takt. schaut_hin = der Blick liegt auf dem Gegner
func tasten(takt: int, schaut_hin: bool) -> int:
	var waffen: Waffenregel = _ich.spieler.waffen
	if waffen.platz != Waffenregel.PLATZ_MESSER:
		return Eingabe.Taste.PLATZ_3
	var weg: Vector3 = _gegner.spieler.bewegung.zustand.ort - _ich.spieler.bewegung.zustand.ort
	if not schaut_hin or takt < _naechster_ab or waffen.pausen[waffen.platz] > 0.0 or Vector2(weg.x, weg.z).length() > waffen.waffe().stich.reichweite - 0.15 + KOERPER:
		return 0
	var sticht: bool = _im_ruecken(_gegner) or randf() < 0.25
	# Etwas langsamer als ein Mensch, der die Taste hält
	_naechster_ab = takt + roundi(waffen.waffe().schlag(sticht).pause * randf_range(1.15, 1.75) / minf(1.0, _werte.koennen) * TAKTE)
	return Eingabe.Taste.ZIELEN if sticht else Eingabe.Taste.FEUER_NEU
