@abstract
class_name Ladeplan
extends RefCounted
## Ablauf des Nachladens im Bild. k läuft von 0 bis 1 über die ganze Dauer. Je Ladeart eine Datei in
## waffen/ladeplaene/, Zeitpunkte und Haltungen folgen den Plänen des alten Spiels.

## Mit Patronen im Magazin entfällt das Durchladen.
var taktisch: bool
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


static func _halten(k: float, da: float, weg: float) -> float:
	return smoothstep(0.0, da, k) * (1.0 - smoothstep(weg, 1.0, k))


static func _buckel(a: float, b: float, k: float) -> float:
	return 0.0 if k <= a or k >= b else sin((k - a) / (b - a) * PI)
