class_name Rundenwerte
extends RefCounted
## Was ein Teilnehmer in einer Runde geschafft hat. Der Server zählt mit und schickt am Ende die Bilanz.

## Weiter kommt niemand in einem Takt zu Fuß. Größere Sprünge sind Einstiege.
const SCHRITT_HOECHSTENS: float = 1.0


class Gegner:
	var name: String
	## Schaden an ihm und von ihm
	var an: float = 0.0
	var von: float = 0.0
	var abschuesse: int = 0
	var tode: int = 0


class Waffe:
	## Nummer nach Waffenregel.WAFFEN
	var nummer: int
	var schuesse: int = 0
	var treffer: int = 0
	var abschuesse: int = 0


var abschuesse: int = 0
var tode: int = 0
var schuesse: int = 0
var treffer: int = 0
var kopftreffer: int = 0
var schaden: float = 0.0
var erlitten: float = 0.0
var geheilt: float = 0.0
## Weitester Abschuss in Metern
var weitester: float = 0.0
var weg: float = 0.0

var _waffen: Dictionary[int, Waffe] = {}
## Nach Namen, denn Platznummern werden neu vergeben, wenn jemand geht
var _gegner: Dictionary[String, Gegner] = {}
var _letzter_ort: Vector3 = Vector3.INF


## Ein Schuss zählt einmal, auch wenn er aus mehreren Kugeln besteht.
func zaehle_schuss(waffe: int, getroffen: bool, kopf: bool) -> void:
	schuesse += 1
	_waffe(waffe).schuesse += 1
	if getroffen:
		treffer += 1
		_waffe(waffe).treffer += 1
		kopftreffer += int(kopf)


## menge = so viel Leben hat das Opfer wirklich verloren
func zaehle_schaden(opfer: String, menge: float) -> void:
	schaden += menge
	_person(opfer).an += menge


func erleide(taeter: String, menge: float) -> void:
	erlitten += menge
	_person(taeter).von += menge


func zaehle_abschuss(opfer: String, waffe: int, entfernung: float) -> void:
	abschuesse += 1
	_person(opfer).abschuesse += 1
	_waffe(waffe).abschuesse += 1
	weitester = maxf(weitester, entfernung)


func zaehle_tod(taeter: String) -> void:
	tode += 1
	_person(taeter).tode += 1


func gehe(ort: Vector3) -> void:
	var schritt: float = Vector2(ort.x - _letzter_ort.x, ort.z - _letzter_ort.z).length() if _letzter_ort.is_finite() else 0.0
	if schritt < SCHRITT_HOECHSTENS:
		weg += schritt
	_letzter_ort = ort


## Fertige Zahlen. waffe, liebling und haertester sind leer, wenn es sie nicht gibt.
func bilanz() -> Dictionary:
	return {
		"abschuesse": abschuesse, "tode": tode, "schuesse": schuesse, "treffer": treffer, "kopftreffer": kopftreffer,
		"schaden": roundi(schaden), "erlitten": roundi(erlitten), "geheilt": roundi(geheilt), "weitester": roundi(weitester),
		"weg": roundi(weg), "waffe": _beste_waffe(), "liebling": _liebling(), "haertester": _haertester(),
	}


func _beste_waffe() -> Dictionary:
	var beste: Waffe = null
	for w: Waffe in _waffen.values():
		if (w.abschuesse > 0 or w.treffer > 0) and (beste == null or Vector2i(w.abschuesse, w.treffer) > Vector2i(beste.abschuesse, beste.treffer)):
			beste = w
	return {"nummer": beste.nummer, "schuesse": beste.schuesse, "treffer": beste.treffer, "abschuesse": beste.abschuesse} if beste != null else {}


## Wen man am öftesten ausgeschaltet hat, bei Gleichstand der mit dem meisten Schaden
func _liebling() -> Dictionary:
	var g: Gegner = null
	for k: Gegner in _gegner.values():
		if k.an > 0.0 and (g == null or Vector2(k.abschuesse, k.an) > Vector2(g.abschuesse, g.an)):
			g = k
	return {"name": g.name, "anzahl": g.abschuesse, "schaden": roundi(g.an)} if g != null else {}


func _haertester() -> Dictionary:
	var g: Gegner = null
	for k: Gegner in _gegner.values():
		if k.von > 0.0 and (g == null or Vector2(k.tode, k.von) > Vector2(g.tode, g.von)):
			g = k
	return {"name": g.name, "anzahl": g.tode, "schaden": roundi(g.von)} if g != null else {}


func _waffe(waffe: int) -> Waffe:
	if not _waffen.has(waffe):
		_waffen[waffe] = Waffe.new()
		_waffen[waffe].nummer = waffe
	return _waffen[waffe]


func _person(name: String) -> Gegner:
	if not _gegner.has(name):
		_gegner[name] = Gegner.new()
		_gegner[name].name = name
	return _gegner[name]
