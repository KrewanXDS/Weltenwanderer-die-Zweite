class_name Trefferrechnung
extends RefCounted
## Rechnet auf dem Server aus, was ein Schuss trifft und wie viel Schaden er macht.

const EBENE_WELT: int = 1
const EBENE_TREFFER: int = 4


## Ergebnis: ort, normale, und bei einem Ziel zusätzlich ziel, schaden, kopf, entfernung,
## ringe und steht. Ohne Treffer fehlt "normale".
static func schiesse(schuetze: Spieler, startwert: int) -> Dictionary:
	var regel: Waffenregel = schuetze.waffen
	var waffe: Waffendaten = regel.waffe()
	var winkel: float = regel.streuwinkel(schuetze.bewegung.zustand)
	var richtung: Vector3 = Waffenregel.schussrichtung(schuetze.blick, winkel, startwert, regel.schussnummer)
	var von: Vector3 = schuetze.auge()
	var ergebnis: Dictionary = {
		"nummer": regel.schussnummer, "waffe": regel.platz, "ort": von + richtung * waffe.reichweite
	}
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		von, von + richtung * waffe.reichweite, EBENE_WELT | EBENE_TREFFER
	)
	frage.collide_with_areas = true
	frage.exclude = schuetze.eigene_koerper()
	var treffer: Dictionary = schuetze.get_world_3d().direct_space_state.intersect_ray(frage)
	if treffer.is_empty():
		return ergebnis
	ergebnis.ort = treffer.position
	ergebnis.normale = treffer.normal
	var ziel: Ziel = Ziel.von_koerper(treffer.collider)
	if ziel != null:
		var entfernung: float = von.distance_to(treffer.position)
		var kopf: bool = (treffer.collider as Node).is_in_group(&"kopf")
		ergebnis.ziel = ziel.kennung
		ergebnis.entfernung = entfernung
		ergebnis.kopf = kopf
		ergebnis.schaden = waffe.schaden_bei(entfernung, kopf)
		ergebnis.merge(ziel.nimm_treffer(treffer.position, ergebnis.schaden))
	return ergebnis
