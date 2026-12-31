extends Node3D
## Gras aus echten Halmen rund um die Kamera: nahe Rasenstücke dicht, ferne dünner und mit breiteren Halmen.
## Höhe, Dichte und Farbe liest der Shader aus den Bodenbildern der Karte.

@export var stoff: ShaderMaterial

const STUECK: float = 3.0
const DICHTE: float = 420.0
## Bis zu dieser Entfernung gilt die jeweilige Stufe, die letzte bis zum Rand. Viele Stufen sparen Halme, die der Shader sonst wegwirft.
const GRENZEN: PackedFloat32Array = [7.0, 11.0, 16.0, 22.0, 36.0, 1000.0]
const ABSCHNITTE: PackedInt32Array = [3, 2, 2, 2, 1, 1]
## Halbe Seite des Geländes in m
const RAND: float = 190.0

var _stufen: Array[MultiMesh] = []
var _weite: float = 60.0
## Eckorte der Stücke, auf denen nichts wächst
var _kahl: Dictionary[Vector2i, bool] = {}
var _letzter_ort: Vector3 = Vector3.INF
var _letzter_blick: Vector3 = Vector3.ZERO


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_suche_kahle()
	Grafik.geaendert.connect(_baue)
	_baue()


## Neu bei jeder Änderung von Grasdichte oder Grasweite
func _baue() -> void:
	for kind: Node in get_children():
		kind.queue_free()
	_stufen.clear()
	_weite = Grafik.werte.grasweite
	var gesamt: float = DICHTE * STUECK * STUECK * Grafik.werte.gras
	var ab: float = 0.0
	for i: int in GRENZEN.size():
		var anteil: float = minf(1.0, pow(3.2 / maxf(ab - STUECK * 0.71, 0.01), 1.55))
		var bis: float = minf(GRENZEN[i], _weite) + STUECK
		var viele: MultiMesh = MultiMesh.new()
		viele.transform_format = MultiMesh.TRANSFORM_3D
		viele.mesh = _rasenstueck(roundi(gesamt * anteil), gesamt, ABSCHNITTE[i])
		viele.instance_count = ceili(PI * (bis * bis - pow(maxf(ab - STUECK, 0.0), 2.0)) / (STUECK * STUECK)) + 8
		viele.visible_instance_count = 0
		var knoten: MultiMeshInstance3D = MultiMeshInstance3D.new()
		knoten.multimesh = viele
		knoten.material_override = stoff
		knoten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		knoten.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
		add_child(knoten)
		_stufen.append(viele)
		ab = GRENZEN[i]
	stoff.set_shader_parameter(&"weite", _weite)
	_letzter_ort = Vector3.INF


## Wege, Hof und Gebäude: Dort steht im Bodenbild kein Wuchs.
func _suche_kahle() -> void:
	var bild: Image = (stoff.get_shader_parameter(&"arten") as Texture2D).get_image()
	var punkte: float = bild.get_width() / 400.0
	var weit: int = ceili(RAND / STUECK)
	for j: int in range(-weit, weit + 1):
		for i: int in range(-weit, weit + 1):
			# Ein Punkt Rand, weil der Shader zwischen den Punkten mischt
			var von: Vector2i = Vector2i(((Vector2(i, j) * STUECK + Vector2.ONE * 200.0) * punkte).floor()) - Vector2i.ONE
			var flaeche: Rect2i = Rect2i(von, Vector2i.ONE * (ceili(STUECK * punkte) + 3)).intersection(Rect2i(Vector2i.ZERO, bild.get_size()))
			if not flaeche.has_area() or not _waechst(bild, flaeche):
				_kahl[Vector2i(i, j)] = true


static func _waechst(bild: Image, flaeche: Rect2i) -> bool:
	for y: int in range(flaeche.position.y, flaeche.end.y):
		for x: int in range(flaeche.position.x, flaeche.end.x):
			if bild.get_pixel(x, y).a > 0.0:
				return true
	return false


func _process(_dt: float) -> void:
	var kamera: Camera3D = get_viewport().get_camera_3d()
	if kamera == null:
		return
	var ort: Vector3 = kamera.global_position
	stoff.set_shader_parameter(&"mitte", ort)
	var blick: Vector3 = -kamera.global_basis.z
	if ort.distance_squared_to(_letzter_ort) > 1.0 or blick.dot(_letzter_blick) < 0.985:
		_letzter_ort = ort
		_letzter_blick = blick
		_verteile(ort, Vector2(blick.x, blick.z).normalized(), absf(blick.y) > 0.75)


## Nur Stücke im Blickfeld, mit Reserve für die Drehung bis zum nächsten Verteilen.
func _verteile(ort: Vector3, blick: Vector2, steil: bool) -> void:
	var zahl: PackedInt32Array = []
	zahl.resize(GRENZEN.size())
	var hier: Vector2 = Vector2(ort.x, ort.z)
	var mitte: Vector2i = Vector2i((hier / STUECK).floor())
	var weit: int = ceili(_weite / STUECK)
	for j: int in range(-weit, weit + 1):
		for i: int in range(-weit, weit + 1):
			var stueck: Vector2i = mitte + Vector2i(i, j)
			if _kahl.has(stueck):
				continue
			var ecke: Vector2 = Vector2(stueck) * STUECK
			var weg: Vector2 = ecke + Vector2.ONE * STUECK * 0.5 - hier
			var d: float = weg.length()
			if d > _weite or absf(ecke.x) > RAND or absf(ecke.y) > RAND:
				continue
			if not steil and d > 5.0 and weg.dot(blick) < d * 0.42:
				continue
			var stufe: int = GRENZEN.bsearch(d, false)
			_stufen[stufe].set_instance_transform(zahl[stufe], Transform3D(Basis.IDENTITY, Vector3(ecke.x, 0.0, ecke.y)))
			zahl[stufe] += 1
	for s: int in _stufen.size():
		_stufen[s].visible_instance_count = zahl[s]


func _rasenstueck(anzahl: int, gesamt: float, abschnitte: int) -> ArrayMesh:
	var zufall: RandomNumberGenerator = RandomNumberGenerator.new()
	zufall.seed = 4711
	var orte: PackedVector3Array = []
	var uv: PackedVector2Array = []
	var farben: PackedColorArray = []
	var reihe: PackedInt32Array = []
	var horst: Vector2
	for i: int in anzahl:
		# Halme stehen zu dritt in Horsten
		var wurzel: Vector2 = Vector2(zufall.randf(), zufall.randf()) * STUECK
		if i % 3 == 0:
			horst = wurzel
		else:
			wurzel = horst + (wurzel / STUECK - Vector2(0.5, 0.5)) * 0.1
		var art: Color = Color(zufall.randf(), zufall.randf(), zufall.randf(), zufall.randf())
		var ab: int = orte.size()
		for k: int in abschnitte * 2 + 1:
			orte.append(Vector3(wurzel.x, i / gesamt, wurzel.y))
			uv.append(Vector2(0.0 if k == abschnitte * 2 else 1.0 if k % 2 == 1 else -1.0, floorf(k / 2.0) / abschnitte))
			farben.append(art)
		for k: int in abschnitte - 1:
			var b: int = ab + k * 2
			reihe.append_array([b, b + 1, b + 3, b, b + 3, b + 2])
		var spitze: int = ab + abschnitte * 2
		reihe.append_array([spitze - 2, spitze - 1, spitze])
	var felder: Array = []
	felder.resize(Mesh.ARRAY_MAX)
	felder[Mesh.ARRAY_VERTEX] = orte
	felder[Mesh.ARRAY_TEX_UV] = uv
	felder[Mesh.ARRAY_COLOR] = farben
	felder[Mesh.ARRAY_INDEX] = reihe
	var netz: ArrayMesh = ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
	return netz
