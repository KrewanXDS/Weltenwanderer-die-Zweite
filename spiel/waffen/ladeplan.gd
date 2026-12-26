@abstract
class_name Ladeplan
extends RefCounted
## Ablauf des Nachladens im Bild. k läuft von 0 bis 1 über die ganze Dauer. Je Ladeart eine Datei in
## waffen/ladeplaene/, Zeitpunkte und Haltungen folgen den Plänen des alten Spiels.

## Mit Patronen im Magazin entfällt das Durchladen.
var taktisch: bool
## Schließt an das Laden der vorigen Patrone an (Ladeart einzeln)
var folge: bool = false
## Leergeschossen fällt das alte Magazin einfach heraus. Das Bild des fallenden Magazins macht die Ansicht.
var abwurf: bool = false
## Endung der Klänge
var klangart: String

static var _plaene: Dictionary[StringName, GDScript] = {}


static func fuer(waffe: Waffendaten, ist_taktisch: bool) -> Ladeplan:
	if not _plaene.has(waffe.ladeart):
		_plaene[waffe.ladeart] = load("res://waffen/ladeplaene/%s.gd" % waffe.ladeart)
	var plan: Ladeplan = _plaene[waffe.ladeart].new()
	plan.taktisch = ist_taktisch
	plan.klangart = waffe.ladeklang
	return plan


## Klänge als Zeitpunkt -> Name
@abstract func klaenge() -> Dictionary[float, StringName]


## Leere Hülsen, die beim Laden herausfallen, als Zeitpunkt -> Zahl
func auswurf() -> Dictionary[float, int]:
	return {}


## Drehung und Versatz der Waffe gegenüber der Hüfthaltung
@abstract func haltung(k: float) -> Transform3D


## Bewegt die Teile und die linke Hand, mit m.versetze() und m.fuehre_hand(). Beides steht vorher in Ruhe,
## nur der Verschluss steht so, wie ihn der letzte Schuss gelassen hat.
@abstract func bewege(m: Waffenmodell, k: float) -> void


## Erst gerade aus dem Schacht, dann nach links unten zur Tasche.
static func magazinweg(f: float) -> Transform3D:
	var gerade: float = minf(1.0, f / 0.4)
	var weg: float = smoothstep(0.25, 1.0, f)
	return Transform3D(
		Basis.from_euler(Vector3(0.55 * weg, 0.0, -0.5 * weg)),
		Vector3(-0.13 * weg, -0.11 * gerade - 0.2 * weg, 0.02 * gerade + 0.1 * weg)
	)


## Bewegt das Magazin: weg = 0 sitzt, 1 außer Sicht. raus = ab hier ist das alte weg, rein = ab hier kommt das neue.
## Ergebnis: Lage der Hand am Magazin
func fuehre_magazin(m: Waffenmodell, k: float, weg: float, raus: float, rein: float) -> Transform3D:
	var bahn: Transform3D = magazinweg(weg)
	m.versetze(&"magazin", bahn)
	m.zeige(&"magazin", not abwurf or k < raus or k >= rein)
	var hand: Transform3D = m.art.griff(&"magazin")
	hand.origin += bahn.origin
	return hand


## Weg der Hand mit losen Patronen: 1 = an der Tasche, 0 = Patrone steckt, zu den Zeiten in steckt.
static func ladeweg(k: float, steckt: Array[float], anlauf: float) -> float:
	if k <= steckt[0]:
		return 1.0 - smoothstep(steckt[0] - anlauf, steckt[0], k)
	for i: int in range(1, steckt.size()):
		if k <= steckt[i]:
			return 0.55 * sin((k - steckt[i - 1]) / (steckt[i] - steckt[i - 1]) * PI)
	return smoothstep(steckt[-1], steckt[-1] + 0.1, k)


## Ort der losen Patrone vor dem Patronenlager: das letzte Stück gerade hinein, vorher von links unten.
static func einschub(weit: float) -> Vector3:
	var quer: float = smoothstep(0.2, 1.0, weit)
	return Vector3(-0.09 * quer, -0.16 * quer, 0.05 * minf(1.0, weit / 0.25) + 0.08 * quer)


## Auf dem Rückweg zur Tasche ist die Hand leer.
static func haelt_patrone(k: float, steckt: Array[float]) -> bool:
	for i: int in steckt.size():
		if k < steckt[i]:
			return i == 0 or k > (steckt[i - 1] + steckt[i]) * 0.5
	return false


static func _halten(k: float, da: float, weg: float) -> float:
	return smoothstep(0.0, da, k) * (1.0 - smoothstep(weg, 1.0, k))


static func _buckel(a: float, b: float, k: float) -> float:
	return 0.0 if k <= a or k >= b else sin((k - a) / (b - a) * PI)
