class_name Trefferrechnung
extends RefCounted
## Rechnet aus, was ein Schuss trifft. Schaden und Ringe zählen nur auf dem Server, beim Spieler
## dient der Strahl allein dem Bild (Leuchtspur und Einschlag ohne Verzögerung).

const EBENE_WELT: int = 1
const EBENE_TREFFER: int = 4


## Strahl des zuletzt abgegebenen Schusses. Enthält von, ort und bei einem Treffer normale und koerper.
static func finde(schuetze: Spieler, startwert: int) -> Dictionary:
	var regel: Waffenregel = schuetze.waffen
	var winkel: float = regel.streuwinkel(schuetze.bewegung.zustand)
	var von: Vector3 = schuetze.auge()
	var nach: Vector3 = von + regel.waffe().reichweite * Waffenregel.schussrichtung(schuetze.blick, winkel, startwert, regel.schussnummer)
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(von, nach, EBENE_WELT | EBENE_TREFFER)
	frage.collide_with_areas = true
	frage.exclude = schuetze.eigene_koerper()
	var treffer: Dictionary = schuetze.get_world_3d().direct_space_state.intersect_ray(frage)
	if treffer.is_empty():
		return {"von": von, "ort": nach}
	return {"von": von, "ort": treffer.position, "normale": treffer.normal, "koerper": treffer.collider}


## Nur auf dem Server. Ergebnis: nummer, waffe, ort und bei einem Ziel zusätzlich ziel, schaden, kopf,
## entfernung, ringe und umgefallen.
static func schiesse(schuetze: Spieler, startwert: int) -> Dictionary:
	var strahl: Dictionary = finde(schuetze, startwert)
	var ergebnis: Dictionary = {"nummer": schuetze.waffen.schussnummer, "waffe": schuetze.waffen.platz, "ort": strahl.ort}
	var ziel: Ziel = Ziel.von_koerper(strahl.get("koerper"))
	if ziel == null:
		return ergebnis
	ergebnis.ziel = ziel.kennung
	ergebnis.entfernung = (strahl.von as Vector3).distance_to(strahl.ort)
	ergebnis.kopf = (strahl.koerper as Node).is_in_group(&"kopf")
	ergebnis.schaden = schuetze.waffen.waffe().schaden_bei(ergebnis.entfernung, ergebnis.kopf)
	ergebnis.merge(ziel.nimm_treffer(strahl.ort, ergebnis.schaden))
	return ergebnis
