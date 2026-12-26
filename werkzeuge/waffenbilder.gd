extends SceneTree
## Bildfolgen der Waffe in der eigenen Hand, zum Vergleich mit tools/bewegung-bilder.mjs im alten Spiel.
## Aufruf: godot --path spiel --rendering-method forward_plus -s ../werkzeuge/waffenbilder.gd -- <Ordner> <Szene> <Kennung …>
## Szenen: huefte (Schüsse im Takt der Waffe), zielen (dasselbe im Visier), sprint (Schuss aus dem Lauf), laden,
## ansehen, hinlegen (vom Hocken ins Liegen), rutschen, landen, haende (Haltung von allen Seiten, ohne Schuss)

const BILD: Vector2i = Vector2i(600, 384)
const SPALTEN: int = 4
const TAKT: float = 1.0 / 120.0
## Blickrichtungen für "haende": Drehung um die Waffe
const SEITEN: Array[Vector3] = [Vector3(0, 0, 0), Vector3(-0.2, -1.57, 0), Vector3(-0.2, 1.57, 0), Vector3(-0.15, 3.0, 0), Vector3(-1.2, 0, 0), Vector3(1.1, 0, 0), Vector3(-0.5, 0.7, 0), Vector3(-0.5, -0.7, 0)]

var _bild: SubViewport
var _wer: Node3D
var _kamera: Camera3D


func _initialize() -> void:
	_nimm_auf.call_deferred()


func _nimm_auf() -> void:
	var worte: PackedStringArray = OS.get_cmdline_user_args()
	_bild = SubViewport.new()
	_bild.size = BILD
	_bild.own_world_3d = true
	_bild.msaa_3d = Viewport.MSAA_4X
	_bild.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_bild)
	var sonne: DirectionalLight3D = DirectionalLight3D.new()
	sonne.rotation = Vector3(-0.9, -0.5, 0)
	sonne.light_energy = 2.0
	_bild.add_child(sonne)
	var umgebung: Environment = Environment.new()
	umgebung.background_mode = Environment.BG_COLOR
	umgebung.background_color = Color(0.33, 0.38, 0.42)
	umgebung.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	umgebung.ambient_light_color = Color(0.86, 0.9, 1.0)
	umgebung.ambient_light_energy = 0.8
	umgebung.tonemap_mode = Environment.TONE_MAPPER_AGX
	umgebung.tonemap_exposure = 1.2
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = umgebung
	_bild.add_child(welt)
	for kennung: String in worte.slice(2):
		await _folge(kennung, worte[1], "%s/%s-%s.jpg" % [worte[0], worte[1], kennung])
	quit()


func _folge(kennung: String, szene: String, datei: String) -> void:
	# Als Skript der SceneTree gibt es die Klassennamen des Spiels noch nicht
	_wer = (load("res://spieler/steuerung.tscn") as PackedScene).instantiate()
	_bild.add_child(_wer)
	var spieler: Node = (load("res://spieler/spieler.tscn") as PackedScene).instantiate()
	_bild.add_child(spieler)
	spieler.waffen = spieler.waffen.get_script().new([spieler.waffen.nummer_von(StringName(kennung)), 0] as Array[int])
	_wer.spieler = spieler
	_kamera = _wer.kamera
	var ansicht: Node3D = _wer.ansicht
	var z: Object = spieler.bewegung.zustand
	var waffen: Object = spieler.waffen
	z.am_boden = true
	ansicht.ruest_aus(waffen.traegt, 0)
	z.sprintet = szene == "sprint"
	z.anlauf = 7.6 if z.sprintet else 0.0
	waffen.zielt = szene == "zielen"
	for i: int in 240:
		_schritt(z)
	var pause: float = 1.0 / waffen.waffe().schuss_je_sekunde
	var zahl: int = {"huefte": 8 if waffen.waffe().dauerfeuer else 2, "zielen": 3, "sprint": 1}.get(szene, 0)
	var dauer: float = waffen.waffe().nachladen if szene == "laden" else 0.0 if szene == "haende" else 1.6
	if szene == "ansehen":
		ansicht.sieh_an(waffen)
		dauer = ansicht._ansehen._ablauf.dauer
	elif szene in ["hinlegen", "rutschen", "landen"]:
		dauer = 0.7
		z.hoehe = 1.2 if szene == "hinlegen" else 1.8
		z.am_boden = szene != "landen"
		for i: int in 60:
			_schritt(z)
	var bilder: int = 12 if szene in ["laden", "ansehen"] else 8
	var bogen: Image = Image.create_empty(BILD.x * SPALTEN, BILD.y * ceili(bilder / float(SPALTEN)), false, Image.FORMAT_RGB8)
	var t: float = 0.0
	var naechster: float = 0.05
	if szene == "laden":
		waffen.magazine[0] = 0
		waffen.beginne_nachladen()
	for i: int in bilder:
		while t < dauer * i / (bilder - 1) - 0.0001:
			if zahl > 0 and t >= naechster:
				ansicht.schiesse(1.0 if waffen.zielt else 0.0)
				naechster += pause
				zahl -= 1
			match szene:
				"hinlegen":
					z.hoehe = maxf(0.6, 1.2 - t * 1.2)
				"rutschen":
					z.rutscht = true
					z.hoehe = maxf(0.9, 1.8 - t * 6.0)
				"landen":
					z.am_boden = t > 0.1
			_schritt(z)
			if waffen.laden_rest > 0.0:
				waffen.laden_rest = maxf(0.0, waffen.laden_rest - TAKT)
			t += TAKT
		if szene == "haende":
			_umkreise(ansicht, SEITEN[i])
		for n: int in 3:
			await RenderingServer.frame_post_draw
		var fertig: Image = _bild.get_texture().get_image()
		fertig.convert(Image.FORMAT_RGB8)
		bogen.blit_rect(fertig, Rect2i(Vector2i.ZERO, BILD), Vector2i(i % SPALTEN * BILD.x, i / SPALTEN * BILD.y))
	bogen.save_jpg(datei, 0.88)
	print(datei)
	_wer.free()
	spieler.free()


func _schritt(z: Object) -> void:
	_kamera.fov = _wer.sicht.bild(TAKT, z, _wer.spieler.waffen.zielt, _wer.spieler.waffen.waffe().zoom, 72.0, false)
	_wer.ansicht.bild(TAKT, _wer, 0.0)


## Dreht die Waffe samt Händen vor der Kamera, statt die Kamera zu bewegen: Ihr Bildwinkel ist fest eingestellt.
func _umkreise(ansicht: Node3D, winkel: Vector3) -> void:
	var traeger: Node3D = ansicht.get_node("Traeger")
	var mitte: Vector3 = Vector3(0, -0.03, 0.01)
	var dreh: Basis = Basis.from_euler(winkel)
	traeger.transform = Transform3D(dreh, Vector3(0, 0, -0.42) - dreh * mitte)
