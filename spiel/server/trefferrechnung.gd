class_name Trefferrechnung
extends RefCounted
## Rechnet aus, was ein Schuss trifft. Schaden und Ringe zählen nur auf dem Server, beim Spieler
## dient der Strahl allein dem Bild (Leuchtspur und Einschlag ohne Verzögerung).

const EBENE_WELT: int = 1
const EBENE_TREFFER: int = 4


## Strahl des zuletzt abgegebenen Schusses. gegner = Lagen der anderen, so wie der Schütze sie sieht.
## Enthält von, ort und bei einem Treffer normale, dazu koerper (Welt, Ziel) oder gegner und kopf.
static func finde(schuetze: Spieler, startwert: int, gegner: Array[Lage] = []) -> Dictionary:
	var regel: Waffenregel = schuetze.waffen
	var winkel: float = regel.streuwinkel(schuetze.bewegung.zustand)
	var von: Vector3 = schuetze.auge()
	var richtung: Vector3 = Waffenregel.schussrichtung(schuetze.blick, winkel, startwert, regel.schussnummer)
	var nach: Vector3 = von + regel.waffe().reichweite * richtung
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(von, nach, EBENE_WELT | EBENE_TREFFER)
	frage.exclude = [schuetze.get_rid()]
	var treffer: Dictionary = schuetze.get_world_3d().direct_space_state.intersect_ray(frage)
	var strahl: Dictionary = {"von": von, "ort": nach}
	if not treffer.is_empty():
		strahl = {"von": von, "ort": treffer.position, "normale": treffer.normal, "koerper": treffer.collider}
	for lage: Lage in gegner:
		var k: Dictionary = Trefferkoerper.treffe(lage, von, strahl.ort)
		if not k.is_empty():
			strahl = {"von": von, "ort": von + richtung * k.weit, "normale": k.normale, "gegner": lage, "kopf": k.kopf}
	return strahl


## Nur auf dem Server. Ergebnis: nummer, waffe, ort und bei einem Treffer zusätzlich schaden, kopf und
## entfernung. Bei Zielen dazu ziel, ringe und umgefallen, bei Spielern opfer.
static func schiesse(schuetze: Spieler, startwert: int, gegner: Array[Lage] = []) -> Dictionary:
	var strahl: Dictionary = finde(schuetze, startwert, gegner)
	var ergebnis: Dictionary = {"nummer": schuetze.waffen.schussnummer, "waffe": schuetze.waffen.nummer(), "ort": strahl.ort}
	var ziel: Ziel = Ziel.von_koerper(strahl.get("koerper"))
	if ziel == null and not strahl.has("gegner"):
		return ergebnis
	ergebnis.entfernung = (strahl.von as Vector3).distance_to(strahl.ort)
	ergebnis.kopf = strahl.kopf if ziel == null else (strahl.koerper as Node).is_in_group(&"kopf")
	ergebnis.schaden = schuetze.waffen.waffe().schaden_bei(ergebnis.entfernung, ergebnis.kopf)
	if ziel == null:
		ergebnis.opfer = (strahl.gegner as Lage).nr
	else:
		ergebnis.ziel = ziel.kennung
		ergebnis.merge(ziel.nimm_treffer(strahl.ort, ergebnis.schaden))
	return ergebnis
