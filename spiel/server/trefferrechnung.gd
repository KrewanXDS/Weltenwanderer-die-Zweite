class_name Trefferrechnung
extends RefCounted
## Rechnet aus, was ein Schuss trifft. Schaden und Ringe zählen nur auf dem Server, beim Spieler
## dienen die Strahlen allein dem Bild (Leuchtspur und Einschlag ohne Verzögerung).

const EBENE_WELT: int = 1
const EBENE_TREFFER: int = 4


## Strahlen des zuletzt abgegebenen Schusses, je Kugel einer. gegner = Lagen der anderen, so wie der Schütze
## sie sieht. Jeder enthält von, ort und bei einem Treffer normale, dazu koerper (Welt, Ziel) oder gegner und kopf.
## Durchschlagene Türen stehen in loecher.
static func finde(schuetze: Spieler, startwert: int, gegner: Array[Lage] = []) -> Array[Dictionary]:
	var regel: Waffenregel = schuetze.waffen
	var winkel: float = regel.streuwinkel(schuetze.bewegung.zustand)
	var strahlen: Array[Dictionary] = []
	for kugel: int in regel.waffe().kugeln:
		var richtung: Vector3 = Waffenregel.schussrichtung(schuetze.blick, winkel, startwert, regel.schussnummer, kugel)
		strahlen.append(_finde_kugel(schuetze, richtung, gegner))
	return strahlen


static func _finde_kugel(schuetze: Spieler, richtung: Vector3, gegner: Array[Lage]) -> Dictionary:
	var von: Vector3 = schuetze.auge()
	var nach: Vector3 = von + schuetze.waffen.waffe().reichweite * richtung
	var strahl: Dictionary = verfolge(schuetze.get_world_3d(), von, nach, schuetze.waffen.waffe().durchschlag, [schuetze.get_rid()])
	var loecher: Array[Dictionary] = strahl.loecher
	for lage: Lage in gegner:
		var k: Dictionary = Trefferkoerper.treffe(lage, von, strahl.ort)
		if not k.is_empty():
			strahl = {"von": von, "ort": von + richtung * k.weit, "normale": k.normale, "gegner": lage, "kopf": k.kopf}
	# Hinter dem Getroffenen fliegt die Kugel nicht weiter
	var weit: float = von.distance_squared_to(strahl.ort)
	strahl.loecher = loecher.filter(func(l: Dictionary) -> bool: return von.distance_squared_to(l.ort) < weit)
	return strahl


## Weg einer Kugel bis zu dem, was sie aufhält. Holztüren durchschlägt sie, wenn die Waffe stark genug ist.
## Ergebnis: von, ort, bei einem Hindernis normale und koerper, dazu loecher: Ein- und Austritt an jeder Tür, der Reihe nach.
static func verfolge(welt: World3D, von: Vector3, nach: Vector3, durchschlag: bool, ausser: Array[RID] = []) -> Dictionary:
	var strahl: Dictionary = {"von": von, "ort": nach}
	var loecher: Array[Dictionary] = []
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(von, nach, EBENE_WELT | EBENE_TREFFER, ausser)
	while true:
		var treffer: Dictionary = welt.direct_space_state.intersect_ray(frage)
		if treffer.is_empty():
			break
		if not (durchschlag and Tuer.ist_holz(treffer.collider)):
			strahl.merge({"ort": treffer.position, "normale": treffer.normal, "koerper": treffer.collider}, true)
			break
		loecher.append({"ort": treffer.position, "normale": treffer.normal, "koerper": treffer.collider})
		var austritt: Dictionary = Tuer.austritt(treffer.collider, treffer.position, von.direction_to(nach))
		if von.distance_squared_to(austritt.ort) < von.distance_squared_to(nach):
			loecher.append(austritt)
		ausser = ausser + ([treffer.rid] as Array[RID])
		frage.exclude = ausser
	strahl.loecher = loecher
	return strahl


## Nur auf dem Server. Ergebnis: nummer, waffe, ort und bei einem Treffer zusätzlich schaden, kopf und
## entfernung. Bei Zielen dazu ziel, ringe und umgefallen, bei Spielern opfer.
## Treffen mehrere Kugeln denselben, zählt ihr Schaden zusammen. Trifft Schrot mehrere, steht der am
## schwersten Getroffene vorn und die übrigen in weitere, mit denselben Angaben.
static func schiesse(schuetze: Spieler, startwert: int, gegner: Array[Lage] = []) -> Dictionary:
	return werte_aus(schuetze, finde(schuetze, startwert, gegner))


static func werte_aus(schuetze: Spieler, strahlen: Array[Dictionary]) -> Dictionary:
	var grund: Dictionary = {"nummer": schuetze.waffen.schussnummer, "waffe": schuetze.waffen.nummer()}
	var getroffene: Dictionary[Object, Dictionary] = {}
	for strahl: Dictionary in strahlen:
		var ziel: Ziel = Ziel.von_koerper(strahl.get("koerper"))
		var wer: Object = strahl.get("gegner") if ziel == null else ziel
		if wer == null:
			continue
		var weit: float = (strahl.von as Vector3).distance_to(strahl.ort)
		var kopf: bool = strahl.kopf if ziel == null else (strahl.koerper as Node).is_in_group(&"kopf")
		var schaden: int = schuetze.waffen.waffe().schaden_bei(weit, kopf)
		if not getroffene.has(wer):
			getroffene[wer] = grund.merged({"ort": strahl.ort, "entfernung": weit, "kopf": false, "schaden": 0})
			getroffene[wer].merge({"opfer": (wer as Lage).nr} if ziel == null else {"ziel": ziel.kennung})
		var treffer: Dictionary = getroffene[wer]
		treffer.schaden += schaden
		treffer.kopf = treffer.kopf or kopf
		if ziel != null:
			var folge: Dictionary = ziel.nimm_treffer(strahl.ort, schaden)
			if folge.has("ringe"):
				treffer.ringe = treffer.get("ringe", 0) + folge.ringe
			if folge.has("umgefallen"):
				treffer.umgefallen = true
	if getroffene.is_empty():
		return grund.merged({"ort": strahlen[0].ort})
	var liste: Array[Dictionary] = getroffene.values()
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.schaden > b.schaden)
	var schuss: Dictionary = liste.pop_front()
	if not liste.is_empty():
		schuss.weitere = liste
	return schuss
