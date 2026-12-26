class_name Messerbahn
extends RefCounted
## Bewegungen des Messers vor dem eigenen Auge, nach egoWaffe.js im alten Spiel. Nur Bild.

const HIEB_1: int = 0
const HIEB_2: int = 1
const STICH: int = 2
## Damit meldet der Server außerdem, was die Klinge eines anderen getroffen hat.
const TREFFER: int = 3
const WAND: int = 4
## Haltung des Messers in Ruhe, zusätzlich zu der aller Waffen
const RUHE: Vector3 = Vector3(-0.42, 0.3, 0.3)
## Weiter nach unten kippt nur das Messer in der Faust, sonst knickt das Handgelenk.
const HAND_HOECHSTENS: float = -0.6
## Haltung der Hand, in der das Handgelenk gerade ist. Von dort kommt der Unterarm auch im Hieb.
const HANDRUHE: Vector3 = Vector3(-0.40, 0.345, 0.27)
## Weiter knickt das Handgelenk nicht.
const KNICK_HOECHSTENS: float = 0.75
const DAUER: Array[float] = [0.44, 0.44, 0.85]
## Je Bewegung: Zeitpunkt 0 bis 1, nicken, gieren, rollen, x, y, z gegenüber der Ruhehaltung. Dazwischen weich.
const BAHNEN: Array[Array] = [
	[[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [0.2, 0.05, -0.5, -0.95, 0.07, 0.07, 0.03], [0.46, -0.4, 0.45, 0.95, -0.24, 0.03, -0.12], [0.6, -0.3, 0.6, 1.15, -0.3, -0.03, -0.07], [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]],
	[[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [0.2, -0.05, 0.5, 0.95, -0.24, 0.07, 0.0], [0.46, -0.05, -0.3, -0.95, 0.03, 0.03, -0.13], [0.6, 0.0, -0.45, -1.15, 0.09, -0.03, -0.08], [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]],
	[[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [0.2, -0.05, -0.1, 0.1, 0.03, 0.02, 0.12], [0.34, -0.42, 0.2, 0.15, -0.12, 0.05, -0.24], [0.5, -0.38, 0.2, 0.15, -0.12, 0.04, -0.2], [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]],
]


## Hiebe kommen abwechselnd von rechts und von links.
static func von(waffen: Waffenregel) -> int:
	return STICH if waffen.sticht else HIEB_1 if waffen.schussnummer % 2 == 1 else HIEB_2


## Drehung und Ort, seit so vielen Sekunden läuft die Bewegung. Danach beides null.
static func bei(art: int, seit: float) -> PackedVector3Array:
	var k: float = seit / DAUER[art]
	if k >= 1.0:
		return [Vector3.ZERO, Vector3.ZERO]
	var bahn: Array = BAHNEN[art]
	var i: int = 1
	while i < bahn.size() - 1 and k > bahn[i][0]:
		i += 1
	var a: Array = bahn[i - 1]
	var b: Array = bahn[i]
	var t: float = smoothstep(a[0], b[0], k)
	return [Vector3(a[1], a[2], a[3]).lerp(Vector3(b[1], b[2], b[3]), t), Vector3(a[4], a[5], a[6]).lerp(Vector3(b[4], b[5], b[6]), t)]
