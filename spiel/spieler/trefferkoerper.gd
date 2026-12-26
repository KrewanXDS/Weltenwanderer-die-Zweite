class_name Trefferkoerper
extends RefCounted
## Kopf und Körper eines Teilnehmers für Schüsse (SPIELREGELN.md, Abschnitt 4). Reine Rechnung aus der Lage,
## damit der Server ohne Umwege jeden früheren Takt prüfen kann.

const RADIUS_KOPF: float = 0.2
const KOPF_UNTER_SCHEITEL: float = 0.15
const RADIUS: float = 0.32
const RADIUS_LIEGEND: float = 0.3
const LIEGT_UNTER: float = 0.9


static func kopf(lage: Lage) -> Vector3:
	if lage.hoehe < LIEGT_UNTER:
		return lage.ort + _vorn(lage.gier) * 0.75 + Vector3.UP * 0.35
	return lage.ort + Vector3.UP * (lage.hoehe - KOPF_UNTER_SCHEITEL)


## Anfang und Ende der Mittellinie des Körpers, dazu der Radius.
static func rumpf(lage: Lage) -> Array:
	if lage.hoehe < LIEGT_UNTER:
		var mitte: Vector3 = lage.ort + Vector3.UP * RADIUS_LIEGEND - _vorn(lage.gier) * 0.1
		return [mitte + _vorn(lage.gier) * 0.5, mitte - _vorn(lage.gier) * 0.5, RADIUS_LIEGEND]
	var oben: float = maxf(lage.hoehe - KOPF_UNTER_SCHEITEL - RADIUS_KOPF - RADIUS, RADIUS)
	return [lage.ort + Vector3.UP * RADIUS, lage.ort + Vector3.UP * oben, RADIUS]


## Trifft die Strecke? Ergebnis: leer oder {weit, kopf, normale}. weit = Meter ab `von`.
static func treffe(lage: Lage, von: Vector3, nach: Vector3) -> Dictionary:
	var weg: Vector3 = nach - von
	var laenge: float = weg.length()
	if laenge < 0.0001:
		return {}
	var richtung: Vector3 = weg / laenge
	var k: Vector3 = kopf(lage)
	var r: Array = rumpf(lage)
	var weit_kopf: float = _kugel(von, richtung, k, RADIUS_KOPF)
	var weit_rumpf: float = _kapsel(von, richtung, r[0], r[1], r[2])
	var weit: float = minf(weit_kopf, weit_rumpf)
	if weit > laenge:
		return {}
	var ort: Vector3 = von + richtung * weit
	var am_kopf: bool = weit_kopf <= weit_rumpf
	var mitte: Vector3 = k if am_kopf else Geometry3D.get_closest_point_to_segment(ort, r[0], r[1])
	var normale: Vector3 = (ort - mitte).normalized() if ort.distance_to(mitte) > 0.001 else -richtung
	return {"weit": weit, "kopf": am_kopf, "normale": normale}


static func _vorn(gier: float) -> Vector3:
	return Vector3(-sin(gier), 0.0, -cos(gier))


## Entfernung bis zur Kugel, INF ohne Treffer. Wer in ihr steckt, trifft sofort.
static func _kugel(von: Vector3, richtung: Vector3, mitte: Vector3, radius: float) -> float:
	var zur: Vector3 = mitte - von
	var entlang: float = zur.dot(richtung)
	var quer: float = zur.length_squared() - entlang * entlang
	if quer > radius * radius:
		return INF
	var halb: float = sqrt(radius * radius - quer)
	if entlang + halb < 0.0:
		return INF
	return maxf(0.0, entlang - halb)


static func _kapsel(von: Vector3, richtung: Vector3, a: Vector3, b: Vector3, radius: float) -> float:
	var weit: float = minf(_kugel(von, richtung, a, radius), _kugel(von, richtung, b, radius))
	var achse: Vector3 = b - a
	var laenge: float = achse.length()
	if laenge < 0.0001:
		return weit
	achse /= laenge
	var ab: Vector3 = von - a
	var d: Vector3 = richtung - achse * richtung.dot(achse)
	var o: Vector3 = ab - achse * ab.dot(achse)
	var p: float = d.length_squared()
	if p < 0.000001:
		return weit
	var q: float = o.dot(d)
	var wurzel: float = q * q - p * (o.length_squared() - radius * radius)
	if wurzel < 0.0:
		return weit
	var t: float = maxf(0.0, (-q - sqrt(wurzel)) / p)
	if (-q + sqrt(wurzel)) / p < 0.0:
		return weit
	var hoch: float = (ab + richtung * t).dot(achse)
	return minf(weit, t) if hoch >= 0.0 and hoch <= laenge else weit
