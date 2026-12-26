class_name Bauart
extends Resource
## Wie eine Waffe in der Hand liegt und sich bewegt. Nur Bild. Je Waffe eine Datei in waffen/bauarten/,
## das Modell dazu heißt assets/modelle/waffen/<kennung>.glb.

## Lange Waffe mit beiden Händen. Sonst liegt sie wie eine Pistole vor dem Gesicht.
@export var gewehr: bool = true
## Ort der Waffe vor dem Auge, wenn sie aus der Hüfte schießt
@export var huefte: Vector3 = Vector3(0.10, -0.165, -0.30)
## Abstand vom Auge zum Visier beim Zielen
@export var auge: float = 0.115
## Stoß je Schuss: zurück, hoch, seitlich, rollen
@export var stoss: Vector4 = Vector4(1.0, 1.7, 0.8, 1.4)
## Größe des Mündungsfeuers
@export var blitz: float = 0.2
## Länge der ausgeworfenen Hülse, 0 = beim Schuss fällt keine
@export var huelse: float = 0.045
## Länge der Hülsen, die beim Nachladen herausfallen (Revolver, Doppelflinte)
@export var huelse_laden: float = 0.0
## Rote Schrothülse statt Messing
@export var huelse_schrot: bool = false
## Mitte der linken Hand, wie sie am Modell liegt
@export var hand: Vector3 = Vector3.ZERO
## Mitte der rechten Hand am Griff. Nur nötig, wenn sie den Verschluss führt.
@export var hand_rechts: Vector3 = Vector3.ZERO
## Wohin die linke Hand beim Nachladen greift: Name -> Ort, Drehung (rad)
@export var griffe: Dictionary[StringName, PackedVector3Array] = {}
## Teil, das beim Schuss zurückläuft, und sein Weg. Leer = keines
@export var verschluss: StringName = &""
@export var verschluss_weg: float = 0.0
@export var verschluss_dauer: float = 0.09
## Kammerverschluss: Erst dreht er sich so weit (rad), dann gleitet er zurück. Die rechte Hand führt ihn.
@export var verschluss_dreh: float = 0.0
## Wird nach dem Schuss von Hand durchgeladen: so viel später läuft der Verschluss (Sekunden), 0 = selbsttätig
@export var verschluss_nach: float = 0.0
## Bewegungen der Waffe nach dem Schuss, solange nicht gezielt wird: von, bis (Sekunden), Drehung x, y, z, Ort x, y, z
@export var nach: Array[PackedFloat32Array] = []
## Klang beim Durchladen von Hand
@export var verschluss_klang: StringName = &""
## Teil, das die linke Hand vorn festhält und mitnimmt, zum Beispiel pumpe oder laeufe
@export var hand_teil: StringName = &""
## Bleibt der Verschluss nach dem letzten Schuss offen stehen?
@export var faengt: bool = true

static var _alle: Dictionary[StringName, Bauart] = {}


static func von(kennung: StringName) -> Bauart:
	if not _alle.has(kennung):
		_alle[kennung] = load("res://waffen/bauarten/%s.tres" % kennung)
	return _alle[kennung]


## Haltung aus den Bewegungen nach dem Schuss, weich hin und zurück
func nachhaltung(seit_schuss: float) -> Transform3D:
	var dreh: Vector3 = Vector3.ZERO
	var ort: Vector3 = Vector3.ZERO
	for b: PackedFloat32Array in nach:
		var k: float = (seit_schuss - b[0]) / (b[1] - b[0])
		var wie: float = smoothstep(0.0, 1.0, k * 2.6) * smoothstep(0.0, 1.0, (1.0 - k) * 1.7)
		dreh += Vector3(b[2], b[3], b[4]) * wie
		ort += Vector3(b[5], b[6], b[7]) * wie
	return Transform3D(Basis.from_euler(dreh), ort)


func griff(name: StringName) -> Transform3D:
	var g: PackedVector3Array = griffe[name]
	return Transform3D(Basis.from_euler(g[1]), g[0])
