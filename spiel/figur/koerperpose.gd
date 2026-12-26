class_name Koerperpose
extends RefCounted
## Eine Körperhaltung als wenige Zahlen, die sich weich mischen lassen. Alles im Raum der Figur:
## Füße am Ursprung, vorn ist -Z. Die Wirbelsäule wird vom Kopf nach unten gerechnet, weil der Kopf
## genau am Trefferkörper sitzen muss.

## Mitte des Kopfes im Modell
const KOPFMITTE: Vector3 = Vector3(0.0, 1.65, 0.0)
const KOPFGELENK: Vector3 = Vector3(0.0, 1.55, 0.010)
const HANDGELENK: Dictionary[String, Vector3] = {"r": Vector3(0.569, 1.046, -0.030), "l": Vector3(-0.569, 1.046, -0.030)}
## Gelenke der Mitte im Modell: Becken, Bauch, Brust, Hals, Kopf
const GELENKE: Array[Vector3] = [
	Vector3(0, 0.960, 0.010), Vector3(0, 1.080, 0.008), Vector3(0, 1.250, 0.004), Vector3(0, 1.460, 0.012), KOPFGELENK
]
const KNOECHEL: float = 0.09

var kopf: Vector3
## Drehung des Kopfes (Euler)
var kopf_dreh: Vector3
## Neigung nach vorn und Drehung um die Hochachse, je für Becken, Bauch, Brust, Hals
var neigung: PackedFloat32Array = [0, 0, 0, 0]
var gier: PackedFloat32Array = [0, 0, 0, 0]
## Rechts und links
var fuss: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
var fuss_dreh: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
var knie: PackedVector3Array = [Vector3.FORWARD, Vector3.FORWARD]
var ellbogen: PackedVector3Array = [Vector3(0.55, -1.0, 0.25), Vector3(-0.45, -1.0, 0.15)]


func kopie() -> Koerperpose:
	var p: Koerperpose = Koerperpose.new()
	p.kopf = kopf
	p.kopf_dreh = kopf_dreh
	p.neigung = neigung.duplicate()
	p.gier = gier.duplicate()
	p.fuss = fuss.duplicate()
	p.fuss_dreh = fuss_dreh.duplicate()
	p.knie = knie.duplicate()
	p.ellbogen = ellbogen.duplicate()
	return p


func mische(ziel: Koerperpose, anteil: float) -> void:
	kopf = kopf.lerp(ziel.kopf, anteil)
	kopf_dreh = kopf_dreh.lerp(ziel.kopf_dreh, anteil)
	for i: int in neigung.size():
		neigung[i] = lerpf(neigung[i], ziel.neigung[i], anteil)
		gier[i] = lerpf(gier[i], ziel.gier[i], anteil)
	for i: int in 2:
		fuss[i] = fuss[i].lerp(ziel.fuss[i], anteil)
		fuss_dreh[i] = fuss_dreh[i].lerp(ziel.fuss_dreh[i], anteil)
		knie[i] = knie[i].lerp(ziel.knie[i], anteil)
		ellbogen[i] = ellbogen[i].lerp(ziel.ellbogen[i], anteil)


## Lagen von Becken, Bauch, Brust, Hals und Kopf
func kette() -> Array[Transform3D]:
	var lagen: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY, Transform3D.IDENTITY, Transform3D.IDENTITY, Transform3D.IDENTITY]
	var b: Basis = Basis.from_euler(kopf_dreh)
	var ort: Vector3 = kopf - b * (KOPFMITTE - KOPFGELENK)
	lagen[4] = Transform3D(b, ort)
	for i: int in [3, 2, 1, 0]:
		b = Basis(Vector3.RIGHT, -neigung[i]) * Basis(Vector3.UP, gier[i])
		ort -= b * (GELENKE[i + 1] - GELENKE[i])
		lagen[i] = Transform3D(b, ort)
	return lagen


## Punkt, an dem sich Ellbogen oder Knie beugen, auf der Seite des Pols.
static func gelenkpunkt(von: Vector3, nach: Vector3, erstes: float, zweites: float, pol: Vector3) -> Vector3:
	var weg: Vector3 = nach - von
	var d: float = clampf(weg.length(), absf(erstes - zweites) + 0.001, erstes + zweites - 0.0001)
	var achse: Vector3 = weg.normalized() if weg.length_squared() > 0.000001 else Vector3.DOWN
	var entlang: float = (erstes * erstes - zweites * zweites + d * d) / (2.0 * d)
	var quer: Vector3 = pol - achse * pol.dot(achse)
	quer = quer.normalized() if quer.length_squared() > 0.000001 else achse.cross(Vector3.RIGHT).normalized()
	return von + achse * entlang + quer * sqrt(maxf(0.0, erstes * erstes - entlang * entlang))


## Meter je Schrittpaar
static func schrittpaar(hoehe: float, tempo: float) -> float:
	if hoehe < 0.9:
		return 0.9
	if hoehe < 1.5:
		return 1.45
	return lerpf(1.5, 2.35, clampf((tempo - 1.5) / 3.0, 0.0, 1.0)) + 1.05 * clampf((tempo - 5.0) / 2.6, 0.0, 1.0)


# ---------- Haltungen ----------
## Stehen bis Hocken. duck 0 bis 1, beine = Drehung der Beine zum Blick, schraeg = wie weit die Brust seitlich steht.
static func aufrecht(hoehe: float, duck: float, nick: float, beine: float, schraeg: float) -> Koerperpose:
	var p: Koerperpose = Koerperpose.new()
	p.kopf = Vector3(0.0, hoehe - Trefferkoerper.KOPF_UNTER_SCHEITEL, 0.0)
	p.kopf_dreh = Vector3(clampf(nick, -0.9, 0.9), 0.0, -0.10 * schraeg)
	var n: float = clampf(nick, -1.1, 1.1)
	p.neigung = [0.02 + 0.10 * duck - n * 0.05, 0.07 + 0.32 * duck - n * 0.16, 0.13 + 0.45 * duck - n * 0.28, 0.20 + 0.25 * duck - n * 0.35]
	var brust: float = -0.62 * schraeg
	p.gier = [beine * 0.85 - 0.10, lerpf(beine * 0.5, brust, 0.45), brust, brust * 0.4]
	var dreh: Basis = Basis(Vector3.UP, beine)
	# Stehend schulterbreit, linker Fuß vorn. In der Hocke kniet das rechte Bein fast am Boden.
	p.fuss = [
		dreh * Vector3(0.135, KNOECHEL + 0.055 * duck, 0.15 + 0.17 * duck),
		dreh * Vector3(-0.125 - 0.02 * duck, KNOECHEL, -0.13 - 0.16 * duck),
	]
	p.fuss_dreh = [Vector3(-0.75 * duck, beine - 0.45 * (1.0 - duck), 0.0), Vector3(0.0, beine + 0.06, 0.0)]
	p.knie = [dreh * Vector3(0.22, -0.9 * duck, -1.0), dreh * Vector3(-0.12, 0.35 * duck, -1.0)]
	return p


func atme(hub: float) -> void:
	neigung[2] += hub


## Im Stand drehen: erst hebt sich ein Fuß, dann der andere. rest läuft von 1 nach 0.
func tritt_nach(rest: float) -> void:
	fuss[0].y += 0.07 * maxf(0.0, sin((1.0 - rest) * TAU))
	fuss[1].y += 0.07 * maxf(0.0, -sin((1.0 - rest) * TAU))


## Schritte entlang der Laufrichtung. Am Boden wandert der Fuß genau so schnell zurück, wie der Körper vorankommt.
static func laufend(ruhe: Koerperpose, phase: float, richtung: Vector3, tempo: float, duck: float, beine: float) -> Koerperpose:
	var p: Koerperpose = ruhe.kopie()
	var rennt: float = clampf((tempo - 5.0) / 2.6, 0.0, 1.0)
	var eile: float = clampf((tempo - 1.5) / 3.0, 0.0, 1.0)
	var paar: float = schrittpaar(1.8 - 0.6 * duck, tempo)
	var stand: float = lerpf(lerpf(0.58, 0.37, eile), 0.27, rennt)
	if duck > 0.5:
		stand = 0.52
	var schritt: float = stand * paar
	var hub: float = lerpf(0.10, lerpf(0.19, 0.30, rennt), eile) * (1.0 - 0.45 * duck)
	var vorwaerts: float = -richtung.z
	var dreh: Basis = Basis(Vector3.UP, beine)
	var lage: Array[Transform3D] = ruhe.kette()
	var mitte: Vector3 = Vector3(lage[0].origin.x, 0.0, lage[0].origin.z * 0.75) + richtung * 0.05 * eile
	for i: int in 2:
		var u: float = fposmod(phase / TAU + 0.5 * i, 1.0)
		var laengs: float
		var hoch: float = 0.0
		var kipp: float
		if u < stand:
			var t: float = u / stand
			laengs = lerpf(0.5, -0.5, t)
			kipp = lerpf(0.16, 0.0, smoothstep(0.0, 0.2, t)) - 0.62 * smoothstep(0.55, 1.0, t)
		else:
			var t: float = (u - stand) / (1.0 - stand)
			laengs = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, t))
			hoch = sin(PI * pow(t, 0.75))
			kipp = lerpf(-0.62 - 0.5 * eile, 0.16, smoothstep(0.15, 0.85, t))
		var seite: float = 1.0 if i == 0 else -1.0
		var ort: Vector3 = mitte + dreh * Vector3(seite * lerpf(0.105, 0.075, rennt), 0.0, 0.0) + richtung * laengs * schritt
		# Hebt sich die Ferse, steigt der Knöchel mit
		ort.y = KNOECHEL + hoch * hub + 0.13 * sin(maxf(0.0, -kipp) * vorwaerts) * float(vorwaerts > 0.0)
		p.fuss[i] = ort
		p.fuss_dreh[i] = Vector3(kipp * vorwaerts, beine - seite * 0.08, 0.0)
		p.knie[i] = dreh * Vector3(seite * (0.10 + 0.35 * duck), 0.0, -1.0)
	# Oberkörper legt sich in die Bewegung, Schultern gegen die Hüfte
	var vor: float = 0.10 * vorwaerts * eile + 0.16 * rennt
	for i: int in 4:
		p.neigung[i] += vor * [0.5, 0.8, 1.0, 0.7][i]
	var gegen: float = sin(phase) * (0.06 + 0.10 * eile + 0.05 * rennt)
	p.gier[0] += gegen
	p.gier[2] -= gegen * (0.35 + 0.9 * rennt)
	p.kopf.y += (absf(sin(phase + 0.5)) - 0.6) * 0.022 * eile
	return p


static func in_der_luft(ruhe: Koerperpose, steigt: float) -> Koerperpose:
	var p: Koerperpose = ruhe.kopie()
	var becken: Vector3 = ruhe.kette()[0].origin
	var lang: float = 0.72 - 0.10 * steigt
	p.fuss = [Vector3(0.11, maxf(KNOECHEL, becken.y - lang + 0.16), becken.z + 0.20), Vector3(-0.11, maxf(KNOECHEL, becken.y - lang), becken.z - 0.14)]
	p.fuss_dreh = [Vector3(-0.75, -0.1, 0.0), Vector3(-0.35, 0.05, 0.0)]
	p.knie = [Vector3(0.18, 0.0, -1.0), Vector3(-0.14, 0.0, -1.0)]
	p.neigung[0] += 0.10
	p.neigung[1] += 0.12
	p.neigung[2] += 0.10
	return p


static func rutschend(hoehe: float, nick: float) -> Koerperpose:
	var p: Koerperpose = Koerperpose.new()
	p.kopf = Vector3(0.0, hoehe - Trefferkoerper.KOPF_UNTER_SCHEITEL, 0.0)
	p.kopf_dreh = Vector3(clampf(nick, -0.9, 0.9), 0.0, 0.0)
	p.neigung = [-0.95, -0.62, -0.28, 0.05]
	p.gier = [-0.25, -0.3, -0.35, -0.1]
	p.fuss = [Vector3(0.17, KNOECHEL, -0.62), Vector3(-0.10, KNOECHEL + 0.03, -1.12)]
	p.fuss_dreh = [Vector3(0.10, -0.25, 0.0), Vector3(0.75, 0.10, 0.0)]
	p.knie = [Vector3(0.35, 1.0, -0.2), Vector3(-0.15, 1.0, -0.1)]
	return p


static func liegend(nick: float, phase: float, robbt: float) -> Koerperpose:
	var p: Koerperpose = Koerperpose.new()
	p.kopf = Vector3(0.0, 0.35, -0.75)
	p.kopf_dreh = Vector3(clampf(nick, -0.4, 0.7), 0.0, 0.0)
	p.neigung = [1.52, 1.47, 1.22, 0.55]
	p.gier = [0.0, 0.0, -0.08, 0.0]
	for i: int in 2:
		var s: float = 1.0 if i == 0 else -1.0
		var zug: float = robbt * (0.5 + 0.5 * sin(phase + PI * i))
		p.fuss[i] = Vector3(s * (0.21 + 0.10 * zug), 0.085, 0.74 - 0.24 * zug)
		p.fuss_dreh[i] = Vector3(-1.45, -s * 0.55, 0.0)
		p.knie[i] = Vector3(s * (0.5 + 1.2 * zug), -1.0, 0.0)
		p.ellbogen[i] = Vector3(s * 1.0, -0.75, 0.15)
	return p


static func zusammensackend(nach_hinten: bool) -> Koerperpose:
	var p: Koerperpose = aufrecht(1.25, 0.8, -0.5, 0.0, 0.2)
	var weg: float = 0.22 if nach_hinten else -0.12
	p.kopf.z += weg
	p.kopf_dreh = Vector3(-0.5 if not nach_hinten else 0.3, 0.2, 0.25)
	if nach_hinten:
		p.neigung = [-0.15, -0.05, 0.05, 0.2]
	p.fuss[0].z = 0.14
	p.fuss[1].z = -0.12
	return p


static func gefallen(nach_hinten: bool) -> Koerperpose:
	var p: Koerperpose = Koerperpose.new()
	if nach_hinten:
		p.kopf = Vector3(0.05, 0.20, 0.98)
		p.kopf_dreh = Vector3(1.25, 0.35, 0.15)
		p.neigung = [-1.50, -1.32, -1.22, -1.55]
		p.gier = [0.12, 0.05, -0.05, 0.0]
		p.fuss = [Vector3(0.24, 0.10, -0.50), Vector3(-0.20, 0.09, -0.34)]
		p.fuss_dreh = [Vector3(1.2, -0.6, 0.0), Vector3(0.9, 0.5, 0.0)]
		p.knie = [Vector3(0.5, 1.0, 0.0), Vector3(-0.8, 1.0, 0.0)]
	else:
		p.kopf = Vector3(-0.06, 0.14, -0.92)
		p.kopf_dreh = Vector3(-1.15, 0.8, 0.0)
		p.neigung = [1.52, 1.55, 1.50, 1.60]
		p.gier = [-0.10, -0.05, 0.05, 0.0]
		p.fuss = [Vector3(0.22, 0.09, 0.52), Vector3(-0.24, 0.09, 0.44)]
		p.fuss_dreh = [Vector3(-1.5, -0.4, 0.0), Vector3(-1.5, 0.6, 0.0)]
		p.knie = [Vector3(0.6, -1.0, 0.0), Vector3(-1.0, -0.8, 0.0)]
	p.ellbogen = [Vector3(0.5, -0.25, -1.0 if nach_hinten else 1.0), Vector3(-0.5, -0.25, -1.0 if nach_hinten else 1.0)]
	return p


static func hand_am_boden(seite: String, nach_hinten: bool) -> Transform3D:
	var s: float = 1.0 if seite == "r" else -1.0
	if nach_hinten:
		return Transform3D(Basis.from_euler(Vector3(0.0, -s * 1.1, PI)), Vector3(s * 0.66, 0.07, 0.50))
	return Transform3D(Basis.from_euler(Vector3(0.0, -s * 0.5, 0.0)), Vector3(s * 0.50, 0.06, -0.98 if seite == "r" else -0.60))


static func waffe_am_boden(nach_hinten: bool) -> Transform3D:
	var ort: Vector3 = Vector3(0.42, 0.035, -0.10) if nach_hinten else Vector3(0.40, 0.035, -1.05)
	return Transform3D(Basis.from_euler(Vector3(0.0, 0.5 if nach_hinten else -0.7, PI * 0.5)), ort)
