class_name Ladeplan
extends RefCounted
## Ablauf des Nachladens im Bild. k läuft von 0 bis 1 über die ganze Dauer.
## Zeitpunkte und Haltungen folgen den Plänen des alten Spiels.

var gewehr: bool
## Mit Patronen im Magazin entfällt das Durchladen.
var taktisch: bool
## Zeitpunkt, an dem das neue Magazin sitzt
var sitzt: float


func _init(ist_gewehr: bool, ist_taktisch: bool) -> void:
	gewehr = ist_gewehr
	taktisch = ist_taktisch
	sitzt = 0.6 if not gewehr else (0.62 if taktisch else 0.52)


## Klänge als Zeitpunkt -> Name
func klaenge() -> Dictionary[float, StringName]:
	var art: String = "gewehr" if gewehr else "pistole"
	var liste: Dictionary[float, StringName] = {0.15: StringName("magazin_raus_" + art), sitzt - 0.05: StringName("magazin_rein_" + art)}
	if not taktisch:
		liste[0.7 if gewehr else 0.77] = StringName("schlitten_" + art)
	return liste


## Drehung und Versatz der Waffe gegenüber der Hüfthaltung
func haltung(k: float) -> Transform3D:
	var ort: Vector3
	var dreh: Vector3
	if gewehr:
		var h: float = _halten(k, 0.16, 0.75 if taktisch else 0.84)
		var zug: float = 0.0 if taktisch else _buckel(0.68, 0.8, k)
		ort = Vector3(-0.055 * h, 0.05 * h + 0.018 * _buckel(sitzt - 0.02, sitzt + 0.08, k) - 0.02 * _buckel(0.14, 0.24, k), -0.05 * h + 0.025 * zug)
		dreh = Vector3(0.3 * h + 0.06 * zug, 0.16 * h, -0.55 * h + (0.0 if taktisch else 0.22 * smoothstep(0.58, 0.67, k) * h))
	else:
		var h: float = _halten(k, 0.18, 0.72 if taktisch else 0.86)
		var zug: float = 0.0 if taktisch else _buckel(0.76, 0.86, k)
		ort = Vector3(-0.035 * h, 0.055 * h + 0.015 * _buckel(0.58, 0.68, k), -0.02 * h + 0.03 * zug)
		dreh = Vector3(0.45 * h, 0.12 * h, -0.5 * h + 0.15 * zug)
	return Transform3D(Basis.from_euler(dreh), ort)


## Weg des Magazins: 0 = sitzt, 1 = außer Sicht. Erst geht das alte, dann kommt das neue.
func magazin(k: float) -> float:
	return smoothstep(0.15, 0.29, k) if k < 0.3 else 1.0 - smoothstep(0.3, sitzt, k)


## Erst gerade aus dem Schacht, dann nach links unten zur Tasche.
static func magazinweg(f: float) -> Transform3D:
	var gerade: float = minf(1.0, f / 0.4)
	var weg: float = smoothstep(0.25, 1.0, f)
	return Transform3D(
		Basis.from_euler(Vector3(0.55 * weg, 0.0, -0.5 * weg)),
		Vector3(-0.13 * weg, -0.11 * gerade - 0.2 * weg, 0.02 * gerade + 0.1 * weg)
	)


## Verschluss oder Schlitten: 1 = ganz hinten. Leergeschossen steht er offen, bis die linke Hand
## den Fanghebel drückt.
func offen(k: float) -> float:
	if taktisch:
		return 0.0
	return 1.0 - (smoothstep(0.715, 0.735, k) if gewehr else smoothstep(0.775, 0.795, k))


## Anteile der linken Hand: x = am Magazin, y = am Fanghebel. Der Rest liegt vorn.
func hand(k: float) -> Vector2:
	if gewehr:
		if taktisch:
			return Vector2(smoothstep(0.01, 0.13, k) * (1.0 - smoothstep(0.67, 0.86, k)), 0.0)
		var hebel: float = smoothstep(0.555, 0.66, k)
		return Vector2(smoothstep(0.01, 0.13, k) * (1.0 - hebel), hebel * (1.0 - smoothstep(0.775, 0.93, k)))
	if taktisch:
		return Vector2(smoothstep(0.0, 0.15, k) * (1.0 - smoothstep(0.65, 0.84, k)), 0.0)
	var schlitten: float = smoothstep(0.62, 0.73, k)
	return Vector2(smoothstep(0.0, 0.15, k) * (1.0 - schlitten), schlitten * (1.0 - smoothstep(0.8, 0.94, k)))


static func _halten(k: float, da: float, weg: float) -> float:
	return smoothstep(0.0, da, k) * (1.0 - smoothstep(weg, 1.0, k))


static func _buckel(a: float, b: float, k: float) -> float:
	return 0.0 if k <= a or k >= b else sin((k - a) / (b - a) * PI)
