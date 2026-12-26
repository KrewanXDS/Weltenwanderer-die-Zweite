class_name Nahkampf
extends RefCounted
## Rechnet aus, was Hieb und Stich treffen (SPIELREGELN.md, Abschnitt 5). Schaden zählt nur auf dem Server,
## beim Spieler dient der Strahl allein dem Bild.

## So weit muss der Angriff von hinten kommen: Kosinus zwischen seiner Richtung und dem Blick des Opfers
const VON_HINTEN: float = 0.55


## Der erste Strahl des Fächers, der jemanden trifft. Sonst der mittlere, er kann eine Wand treffen.
## Aufbau wie in Trefferrechnung: von, ort, dazu normale und koerper oder gegner.
static func finde(wer: Spieler, stich: bool, gegner: Array[Lage] = []) -> Dictionary:
	var schlag: Schlag = wer.waffen.waffe().schlag(stich)
	var mitte: Dictionary = {}
	for grad: float in schlag.faecher:
		var strahl: Dictionary = _strahl(wer, (-wer.blick.z).rotated(Vector3.UP, deg_to_rad(grad)) * schlag.reichweite, gegner)
		if strahl.has("gegner"):
			return strahl
		if mitte.is_empty():
			mitte = strahl
	return mitte


static func _strahl(wer: Spieler, weg: Vector3, gegner: Array[Lage]) -> Dictionary:
	var von: Vector3 = wer.auge()
	var ebenen: int = Trefferrechnung.EBENE_WELT | Trefferrechnung.EBENE_TREFFER
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(von, von + weg, ebenen)
	frage.exclude = [wer.get_rid()]
	var treffer: Dictionary = wer.get_world_3d().direct_space_state.intersect_ray(frage)
	var strahl: Dictionary = {"von": von, "ort": von + weg}
	if not treffer.is_empty():
		strahl = {"von": von, "ort": treffer.position, "normale": treffer.normal, "koerper": treffer.collider}
	for lage: Lage in gegner:
		var k: Dictionary = Trefferkoerper.treffe(lage, von, strahl.ort)
		if not k.is_empty():
			strahl = {"von": von, "ort": von + weg.normalized() * k.weit, "normale": k.normale, "gegner": lage}
	return strahl


## Nur auf dem Server. Aufbau wie beim Schuss, dazu ruecken. Leer, wenn der Angriff niemanden trifft.
static func werte_aus(wer: Spieler, stich: bool, strahl: Dictionary) -> Dictionary:
	var ziel: Ziel = Ziel.von_koerper(strahl.get("koerper"))
	if ziel == null and not strahl.has("gegner"):
		return {}
	var schlag: Schlag = wer.waffen.waffe().schlag(stich)
	var ergebnis: Dictionary = {
		"nummer": wer.waffen.schussnummer, "waffe": wer.waffen.nummer(), "ort": strahl.ort, "kopf": false,
		"entfernung": (strahl.von as Vector3).distance_to(strahl.ort), "ruecken": false, "schaden": schlag.schaden,
	}
	if ziel != null:
		ergebnis.ziel = ziel.kennung
		ergebnis.merge(ziel.nimm_treffer(strahl.ort, ergebnis.schaden))
		return ergebnis
	var opfer: Lage = strahl.gegner
	ergebnis.opfer = opfer.nr
	ergebnis.ruecken = von_hinten(wer.bewegung.zustand.ort, opfer)
	if ergebnis.ruecken:
		ergebnis.schaden = schlag.schaden_ruecken
	return ergebnis


static func von_hinten(von: Vector3, opfer: Lage) -> bool:
	var weg: Vector2 = Vector2(opfer.ort.x - von.x, opfer.ort.z - von.z).normalized()
	return weg.dot(Vector2(-sin(opfer.gier), -cos(opfer.gier))) > VON_HINTEN
