class_name Botweg
extends RefCounted
## Führt einen Bot über das Wegenetz der Karte, auch durch Türen und Treppenhäuser. Merkt, wenn er nicht
## vorankommt, und befreit ihn: Tür zuklappen, springen, zur Seite, neuer Weg.

enum Ausweg { NICHTS, SPRINGEN, TUER, AUFGEBEN }

const ERREICHT: float = 0.4
## Steht er so lange auf der Stelle, obwohl er laufen will, versucht er etwas.
const GEDULD: float = 0.45
const AUFGEBEN_NACH: float = 2.2
const SEITE_DAUER: float = 0.4
const TUER_WEITE: float = 1.7

## So oft kam er länger als AUFGEBEN_NACH nicht vom Fleck. Für Tests.
var festgesessen: int = 0

var _karte: Karte
var _punkte: PackedVector3Array = []
var _naechster: int = 0
var _anker: Vector3
var _steht_seit: float = 0.0
var _versuche: int = 0
var _seite: Vector3 = Vector3.ZERO
var _seite_rest: float = 0.0


func _init(karte: Karte) -> void:
	_karte = karte


func leere() -> void:
	_punkte = []
	_naechster = 0
	_steht_seit = 0.0
	_versuche = 0
	_seite_rest = 0.0


func fertig() -> bool:
	return _naechster >= _punkte.size()


## Meter bis zum Ziel, entlang des Weges
func rest(ort: Vector3) -> float:
	var weit: float = 0.0
	var von: Vector3 = ort
	for i: int in range(_naechster, _punkte.size()):
		weit += von.distance_to(_punkte[i])
		von = _punkte[i]
	return weit


## Falsch, wenn dorthin kein Weg führt.
func plane(von: Vector3, nach: Vector3) -> bool:
	var netz: RID = _karte.get_world_3d().navigation_map
	_punkte = NavigationServer3D.map_get_path(netz, von, nach, true)
	_naechster = 1
	if _punkte.size() < 2:
		_punkte = []
		_naechster = 0
		return false
	return _punkte[-1].distance_to(nach) < 3.0


## Laufrichtung in der Waagerechten, null am Ziel.
func richtung(ort: Vector3) -> Vector3:
	while not fertig():
		var weg: Vector3 = _punkte[_naechster] - ort
		var flach: Vector3 = Vector3(weg.x, 0.0, weg.z)
		if flach.length() > ERREICHT or absf(weg.y) > 1.5:
			if _seite_rest > 0.0:
				return _seite
			return flach.normalized()
		_naechster += 1
	return Vector3.ZERO


## Eine geschlossene Tür auf dem Weg, kurz bevor er dagegenläuft. Sonst null.
func tuer_voraus(ort: Vector3, wohin: Vector3) -> Tuer:
	var tuer: Tuer = _karte.tuer_bei(ort)
	if tuer == null or tuer.zustand != 0 or tuer.abstand(ort) > TUER_WEITE:
		return null
	var hin: Vector3 = tuer.global_position - ort
	return tuer if Vector3(hin.x, 0.0, hin.z).normalized().dot(wohin) > 0.35 else null


## Jeden Takt, solange er laufen will.
func pruefe(ort: Vector3, wohin: Vector3, dt: float) -> Ausweg:
	_seite_rest = maxf(0.0, _seite_rest - dt)
	if wohin == Vector3.ZERO or ort.distance_to(_anker) > 0.35:
		_anker = ort
		_steht_seit = 0.0
		_versuche = 0
		return Ausweg.NICHTS
	_steht_seit += dt
	if _steht_seit > AUFGEBEN_NACH:
		_steht_seit = 0.0
		_versuche = 0
		festgesessen += 1
		return Ausweg.AUFGEBEN
	if _steht_seit < GEDULD * (_versuche + 1):
		return Ausweg.NICHTS
	_versuche += 1
	var tuer: Tuer = _karte.tuer_bei(ort)
	if tuer != null and _versuche % 2 == 1:
		return Ausweg.TUER
	_seite = wohin.rotated(Vector3.UP, PI * 0.5 * (1.0 if randf() < 0.5 else -1.0))
	_seite_rest = SEITE_DAUER
	return Ausweg.SPRINGEN


## Kann er in diese Richtung einen Schritt machen, ohne gegen eine Wand oder von einer Kante zu laufen?
func ist_frei(ort: Vector3, wohin: Vector3) -> bool:
	var punkt: Vector3 = ort + wohin * 0.9
	var auf_netz: Vector3 = NavigationServer3D.map_get_closest_point(_karte.get_world_3d().navigation_map, punkt)
	return Vector2(auf_netz.x - punkt.x, auf_netz.z - punkt.z).length() < 0.2 and absf(auf_netz.y - punkt.y) < 0.7
