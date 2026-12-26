class_name Startwahl
extends RefCounted
## Sucht einen Startplatz nach SPIELREGELN.md, Abschnitt 6: weit weg von Gegnern, nicht in deren Sicht, nah am
## eigenen Team, nicht zweimal kurz hintereinander derselbe. Ohne andere gilt die Reihenfolge der Karte.

const ZAEHLT_BIS: float = 45.0
const GESEHEN: float = 40.0
const ZU_NAH: float = 6.0
const BESETZT: float = 100.0
const SPERRE: int = 150
## So viel zählt ein Meter Abstand zum eigenen Team im Vergleich zu einem Meter Abstand zum Gegner.
const FREUND: float = 0.2
const FREUND_BIS: float = 60.0
const FREUND_ZU_NAH: float = 1.2

var _zuletzt: Dictionary[Vector3, int] = {}


## gegner und freunde = Augen der Lebenden. team > 0 nimmt die Startplätze dieses Teams, sonst die freien.
func waehle(karte: Karte, gegner: Array[Vector3], takt: int, freunde: Array[Vector3] = [], team: int = 0) -> Transform3D:
	var bester: int = 0
	var beste_note: float = -INF
	for i: int in karte.anzahl_startplaetze(team):
		var platz: Vector3 = karte.startplatz(i, team).origin
		var auge: Vector3 = platz + Vector3.UP * 1.6
		var note: float = -float(i) if gegner.is_empty() and team == 0 else randf()
		var nah: float = ZAEHLT_BIS
		for g: Vector3 in gegner:
			var weit: float = g.distance_to(auge)
			nah = minf(nah, weit)
			if weit < ZU_NAH:
				note -= BESETZT
			elif karte.freie_sicht(g, auge):
				note -= GESEHEN / gegner.size()
		if not gegner.is_empty():
			note += nah
		var freund: float = FREUND_BIS
		for f: Vector3 in freunde:
			freund = minf(freund, f.distance_to(auge))
		if freund < FREUND_ZU_NAH:
			note -= BESETZT
		note -= freund * FREUND
		if takt - _zuletzt.get(platz, -SPERRE) < SPERRE:
			note -= BESETZT
		if note > beste_note:
			beste_note = note
			bester = i
	_zuletzt[karte.startplatz(bester, team).origin] = takt
	return karte.startplatz(bester, team)

