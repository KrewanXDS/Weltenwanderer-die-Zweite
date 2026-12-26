class_name Ansehen
extends RefCounted
## Waffe ansehen: spielt die Bewegung aus ansehablaeufe.gd ab, nach ansehen.js im alten Spiel. Nur Bild, der Server
## erfährt davon nichts. Schießen, Zielen, Nachladen und Wechseln brechen ab, dann gleitet alles schnell in die Ruhe.

signal klang(name: StringName)
## Ein Funke an dieser Stelle der Waffe: magazin oder lauf
signal funke(ort: StringName)

## Die Waffe kommt dabei etwas näher ans Auge, das Messer weiter.
const NAEHER: Vector3 = Vector3(-0.02, 0.025, 0.05)
const NAEHER_MESSER: Vector3 = Vector3(-0.045, 0.05, 0.12)
const ABBRUCH: float = 20.0
## Ab hier zeigt die rechte Hand ihre geöffnete Form.
const OFFEN_AB: float = 0.5
## Handgelenk der linken Hand, wenn sie loslässt: unten links aus dem Bild. Ort und Drehung vor dem Auge.
const WEG_ORT: Vector3 = Vector3(-0.2, -0.46, -0.24)
const WEG_FINGER: Vector3 = Vector3(0.25, 0.35, -0.9)
const WEG_FLAECHE: Vector3 = Vector3(0.5, 0.8, 0.2)


## Stützpunkte mit Steigungen, die nirgends überschwingen (monoton kubisch)
class Spur:
	var zeiten: PackedFloat32Array = []
	var werte: Array[PackedFloat32Array] = []
	var steigungen: Array[PackedFloat32Array] = []

	func _init(punkte: Array) -> void:
		for p: Array in punkte:
			zeiten.append(p[0])
			werte.append(PackedFloat32Array(p.slice(1)))
			var flach: PackedFloat32Array = []
			flach.resize(p.size() - 1)
			steigungen.append(flach)
		for i: int in range(1, zeiten.size() - 1):
			var vor: float = zeiten[i] - zeiten[i - 1]
			var nach: float = zeiten[i + 1] - zeiten[i]
			for j: int in werte[i].size():
				var a: float = (werte[i][j] - werte[i - 1][j]) / vor
				var b: float = (werte[i + 1][j] - werte[i][j]) / nach
				if a * b > 0.0:
					var w: float = 2.0 * nach + vor
					var v: float = nach + 2.0 * vor
					steigungen[i][j] = (w + v) / (w / a + v / b)

	func bei(t: float) -> PackedFloat32Array:
		if t <= zeiten[0]:
			return werte[0]
		if t >= zeiten[-1]:
			return werte[-1]
		var i: int = 1
		while t > zeiten[i]:
			i += 1
		var h: float = zeiten[i] - zeiten[i - 1]
		var x: float = (t - zeiten[i - 1]) / h
		var ergebnis: PackedFloat32Array = []
		for j: int in werte[i].size():
			ergebnis.append(_hermite(x, werte[i - 1][j], h * steigungen[i - 1][j], werte[i][j], h * steigungen[i][j]))
		return ergebnis

	static func _hermite(x: float, a: float, sa: float, b: float, sb: float) -> float:
		var x2: float = x * x
		var x3: float = x2 * x
		return (2.0 * x3 - 3.0 * x2 + 1.0) * a + (x3 - 2.0 * x2 + x) * sa + (3.0 * x2 - 2.0 * x3) * b + (x3 - x2) * sb


## Zu sehen, auch noch während des Abbruchs
var laeuft: bool = false
## Bricht gerade ab
var bricht_ab: bool = false
## Gewicht, 1 bis zum Abbruch, dann gegen 0
var anteil: float = 0.0
## Drehung und Ort gegenüber der Hüfthaltung
var dreh: Vector3 = Vector3.ZERO
var ort: Vector3 = Vector3.ZERO

var _t: float = 0.0
var _messer: bool = false
var _ablauf: Dictionary
## Name -> Spur, die Teile mit ihrem eigenen Namen
var _spuren: Dictionary[StringName, Spur] = {}
var _frei: Transform3D = Transform3D.IDENTITY
var _auf: float = 0.0
var _teile: Dictionary[StringName, float] = {}
var _funkenrest: float = 0.0


func beginne(waffe: Waffendaten) -> void:
	_ablauf = Ansehablaeufe.ABLAEUFE[waffe.kennung]
	_messer = waffe.ist_nahkampf()
	_spuren.clear()
	for name: String in ["lage", "frei", "auf"]:
		if _ablauf.has(name):
			_spuren[name] = Spur.new(_ablauf[name])
	_teile.clear()
	for name: StringName in _ablauf.get("teile", {}):
		_spuren[name] = Spur.new(_ablauf.teile[name])
		_teile[name] = 0.0
	laeuft = true
	bricht_ab = false
	anteil = 1.0
	_t = 0.0
	_funkenrest = 0.0


func brich_ab() -> void:
	bricht_ab = laeuft


## Ohne Übergang, wenn die Waffe aus der Hand ist
func beende() -> void:
	laeuft = false
	bricht_ab = false
	anteil = 0.0
	dreh = Vector3.ZERO
	ort = Vector3.ZERO


func schritt(dt: float) -> void:
	if not laeuft:
		return
	var vorher: float = _t
	if bricht_ab:
		anteil *= exp(-ABBRUCH * dt)
	else:
		_t += dt
	if anteil < 0.01 or _t >= _ablauf.dauer:
		beende()
		return
	var lage: PackedFloat32Array = _spuren[&"lage"].bei(_t)
	var nah: float = smoothstep(0.0, 1.0, minf(_t / 0.55, (_ablauf.dauer - _t) / 0.6))
	dreh = Vector3(lage[0], lage[1], lage[2]) * anteil
	ort = (Vector3(lage[3], lage[4], lage[5]) + (NAEHER_MESSER if _messer else NAEHER) * nah) * anteil
	_auf = _spuren[&"auf"].bei(_t)[0] * anteil if _spuren.has(&"auf") else 0.0
	_frei = _lies_frei() if _spuren.has(&"frei") else Transform3D.IDENTITY
	for name: StringName in _teile:
		var wert: float = _spuren[name].bei(_t)[0]
		_teile[name] = (_kurz(wert) if name == &"dreh" else wert) * anteil
	if not bricht_ab:
		_melde(vorher, dt)


## Beim Abbruch dreht die Waffe auf dem kürzesten Weg zurück.
func _kurz(winkel: float) -> float:
	return angle_difference(0.0, winkel) if bricht_ab else winkel


func _lies_frei() -> Transform3D:
	var f: PackedFloat32Array = _spuren[&"frei"].bei(_t)
	var winkel: Vector3 = Vector3(_kurz(f[0]), _kurz(f[1]), _kurz(f[2])) * anteil
	return Transform3D(Basis.from_euler(winkel), Vector3(f[3], f[4], f[5]) * anteil)


func _melde(vorher: float, dt: float) -> void:
	for punkt: Array in _ablauf.get("klaenge", []):
		if punkt[0] > vorher and punkt[0] <= _t:
			klang.emit(punkt[1])
	for quelle: Array in _ablauf.get("funken", []):
		if _t >= quelle[0] and _t <= quelle[1]:
			_funkenrest += quelle[2] * dt
			while _funkenrest >= 1.0:
				_funkenrest -= 1.0
				funke.emit(quelle[3])


## Bewegt Teile und Hände. Kommt nach Waffenmodell.bewege_teile(). zur_waffe führt vom Auge in den Raum der Waffe.
func bewege(m: Waffenmodell, zur_waffe: Transform3D) -> void:
	if not laeuft:
		return
	if _teile.has(&"offen"):
		m.spanne(maxf(_teile.offen, m.offen_durch_schuss))
	if _teile.has(&"pumpe"):
		m.versetze(&"pumpe", Transform3D(Basis.IDENTITY, Vector3(0, 0, Waffenmodell.PUMPWEG * maxf(_teile.pumpe, m.offen_durch_schuss))))
	if _teile.has(&"mag"):
		m.versetze(&"magazin", Ladeplan.magazinweg(_teile.mag))
	if _teile.has(&"trommel"):
		m.klappe_trommel(_teile.trommel, _teile.get(&"dreh", 0.0))
	if _teile.has(&"knick"):
		m.knicke_laeufe(_teile.knick)
	if m.links != null:
		_fuehre_links(m, zur_waffe)
	if _ablauf.has("rechts"):
		_fuehre_rechts(m)
	if _spuren.has(&"frei"):
		var um: Vector3 = m.marke(&"abzug") if _ablauf.um is StringName else _ablauf.um
		m.bewege_waffe(Transform3D(_frei.basis, um + _frei.origin - _frei.basis * um))
		m.oeffne_rechts(_auf > OFFEN_AB)


func _fuehre_links(m: Waffenmodell, zur_waffe: Transform3D) -> void:
	var ziele: Array[Array] = []
	var bogen: float = 0.0
	for weg: Array in _ablauf.get("links", []):
		if _t < weg[0]:
			break
		var k: float = smoothstep(weg[0], weg[1], _t)
		ziele.append([_ziel(m, weg[2], zur_waffe), k])
		bogen = sin(k * PI) * 0.03
	var ruhe: Transform3D = m.links.transform
	m.fuehre_hand(ziele)
	m.links.position.y -= bogen
	m.links.transform = ruhe.interpolate_with(m.links.transform, anteil)


func _ziel(m: Waffenmodell, name: StringName, zur_waffe: Transform3D) -> Transform3D:
	match name:
		&"weg":
			return m.lose_hand(zur_waffe, WEG_ORT, WEG_FINGER, WEG_FLAECHE)
		&"verschluss":
			return m.am_verschluss()
		&"magazin", &"trommel":
			var griff: Transform3D = m.art.griff(name)
			griff.origin += m.mitnahme(name).origin if name == &"trommel" else Ladeplan.magazinweg(_teile.get(&"mag", 0.0)).origin
			return griff
	return m.vorn()


func _fuehre_rechts(m: Waffenmodell) -> void:
	var k: float = 0.0
	for weg: Array in _ablauf.rechts:
		k = lerpf(k, 1.0 if weg[2] == &"verschluss" else 0.0, smoothstep(weg[0], weg[1], _t))
	m.fuehre_rechts(k * anteil)
