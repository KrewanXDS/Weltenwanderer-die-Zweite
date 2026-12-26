class_name Startwahl
extends RefCounted
## Sucht einen Startplatz nach SPIELREGELN.md, Abschnitt 6: weit weg von Gegnern, nicht in deren Sicht,
## nicht zweimal kurz hintereinander derselbe. Ohne Gegner gilt die Reihenfolge der Karte.

const ZAEHLT_BIS: float = 45.0
const GESEHEN: float = 40.0
const ZU_NAH: float = 6.0
const BESETZT: float = 100.0
const SPERRE: int = 150

var _zuletzt: Dictionary[int, int] = {}


## gegner = Augen der lebenden Gegner
func waehle(karte: Karte, gegner: Array[Vector3], takt: int) -> Transform3D:
	var bester: int = 0
	var beste_note: float = -INF
	for i: int in karte.anzahl_startplaetze():
		var auge: Vector3 = karte.startplatz(i).origin + Vector3.UP * 1.6
		var note: float = -float(i) if gegner.is_empty() else randf()
		var nah: float = ZAEHLT_BIS
		for g: Vector3 in gegner:
			var weit: float = g.distance_to(auge)
			nah = minf(nah, weit)
			if weit < ZU_NAH:
				note -= BESETZT
			elif _sieht(karte, g, auge):
				note -= GESEHEN / gegner.size()
		if not gegner.is_empty():
			note += nah
		if takt - _zuletzt.get(i, -SPERRE) < SPERRE:
			note -= BESETZT
		if note > beste_note:
			beste_note = note
			bester = i
	_zuletzt[bester] = takt
	return karte.startplatz(bester)


static func _sieht(karte: Karte, von: Vector3, nach: Vector3) -> bool:
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(von, nach, Trefferrechnung.EBENE_WELT)
	return karte.get_world_3d().direct_space_state.intersect_ray(frage).is_empty()
