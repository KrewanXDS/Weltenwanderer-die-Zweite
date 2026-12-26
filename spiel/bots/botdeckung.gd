class_name Botdeckung
extends RefCounted
## Ein Platz, der geduckt vor einem Gegner schützt. Gesucht wird auf dem Wegenetz mit Sichtstrahlen,
## deshalb taugt jede Mauer, jedes Möbel und jede Ecke, ohne dass die Karte etwas davon wissen muss.

const VERSUCHE: int = 12
const AUGE: float = 1.6
const GEDUCKT: float = 1.1
const SEITE: float = 1.1

var ort: Vector3
## Von hier sieht er den Gegner. Gleicher Ort, wenn er nur aufstehen muss, sonst ein Schritt um die Ecke.
var auslug: Vector3
## Auch wer aufsteht, bleibt verdeckt.
var ganz: bool


func um_die_ecke() -> bool:
	return auslug != ort


## Bester Platz im Umkreis, sonst null. verstecken = lieber ganz verdeckt als mit Schussfeld
static func suche(karte: Karte, von: Vector3, gefahr: Vector3, weite: float, verstecken: bool) -> Botdeckung:
	var netz: RID = karte.get_world_3d().navigation_map
	var auge: Vector3 = gefahr + Vector3.UP * AUGE
	var start: float = randf() * TAU
	var fort: Vector3 = _flach(von - gefahr).normalized()
	var liste: Array = []
	for i: int in VERSUCHE:
		# Goldener Winkel verteilt die Punkte gleichmäßig im Kreis
		var hin: Vector3 = Vector3(sin(start + i * 2.4), 0.0, cos(start + i * 2.4)) * (1.0 + (weite - 1.0) * sqrt((i + 0.5) / VERSUCHE))
		var platz: Vector3 = NavigationServer3D.map_get_closest_point(netz, von + hin)
		if _flach(platz - von - hin).length() > 1.5 or absf(platz.y - von.y) > 2.0 or karte.freie_sicht(auge, platz + Vector3.UP * GEDUCKT):
			continue
		var d: Botdeckung = Botdeckung.new()
		d.ort = platz
		d.auslug = platz
		d.ganz = not karte.freie_sicht(auge, platz + Vector3.UP * AUGE)
		var schussfeld: bool = not d.ganz or d._finde_ecke(karte, netz, auge)
		var wert: float = -_flach(platz - von).length() * 0.45 + _flach(platz - von).normalized().dot(fort) * 1.5
		wert += minf(6.0, _flach(platz - gefahr).length() * 0.15)
		wert += (3.0 if d.ganz else -6.0) if verstecken else (4.0 if schussfeld else -2.0)
		liste.append([wert, d])
	liste.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for eintrag: Array in liste.slice(0, 3):
		if _wegweite(netz, von, eintrag[1].ort) < weite * 1.6:
			return eintrag[1]
	return null


func _finde_ecke(karte: Karte, netz: RID, auge: Vector3) -> bool:
	var hin: Vector3 = _flach(auge - ort).normalized()
	for seite: float in [SEITE, -SEITE]:
		var punkt: Vector3 = ort + Vector3(-hin.z, 0.0, hin.x) * seite
		var platz: Vector3 = NavigationServer3D.map_get_closest_point(netz, punkt)
		if _flach(platz - punkt).length() < 0.2 and absf(platz.y - ort.y) < 0.4 and karte.freie_sicht(auge, platz + Vector3.UP * AUGE):
			auslug = platz
			return true
	return false


static func _wegweite(netz: RID, von: Vector3, nach: Vector3) -> float:
	var punkte: PackedVector3Array = NavigationServer3D.map_get_path(netz, von, nach, true)
	if punkte.is_empty() or punkte[-1].distance_to(nach) > 1.0:
		return INF
	var weit: float = 0.0
	for i: int in range(1, punkte.size()):
		weit += punkte[i - 1].distance_to(punkte[i])
	return weit


static func _flach(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
