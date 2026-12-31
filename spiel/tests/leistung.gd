extends Node
## Misst, was ein Bild auf einer Karte kostet: Zeichenaufrufe und Dreiecke (sichtbar und Schatten) und die Zeit je Bild.
## godot --path spiel --resolution 640x360 res://tests/leistung.tscn -- --karte=calvarienberg --stufe=hoch
## Mit --teile wird an der ersten Stelle nacheinander je ein Teil weggelassen. So zeigt sich, was wie viel kostet. Mit --bild=/pfad/name entsteht von jeder Stelle ein Bild.
## Mit --kurz nur drei Stellen.
## Ohne Grafikkarte sagen nur die Zahlen und Verhältnisse etwas aus, nicht die Millisekunden.

const EINSCHWINGEN: int = 3
const BILDER: int = 1


func _ready() -> void:
	Engine.max_fps = 0
	if not Startargumente.wert("--stufe").is_empty():
		Einstellungen.grafikstufe = Startargumente.wert("--stufe")
	Einstellungen.vsync = false
	Einstellungen.wende_an()
	var karte: Karte = Karte.lade(Startargumente.wert("--karte"))
	add_child(karte)
	var kamera: Camera3D = Camera3D.new()
	kamera.fov = 72.0
	kamera.far = 1200.0
	add_child(kamera)
	kamera.make_current()
	var bild: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(bild, true)
	var stellen: Array[Transform3D] = _stellen(karte)
	if Startargumente.hat("--kurz"):
		stellen.resize(3)
	print("Stelle | Aufrufe sichtbar | Schatten | Dreiecke sichtbar | Schatten | CPU ms | GPU ms")
	if Startargumente.hat("--teile"):
		kamera.global_transform = stellen[0]
		_schreibe("alles", await _miss(bild))
		for teil: String in ["Gras", "Pflanzen", "Haus", "Dinge", "Gelaende", "Tueren"]:
			karte.get_node(teil).hide()
			_schreibe("ohne " + teil, await _miss(bild))
			karte.get_node(teil).show()
		(karte.get_node("Sonne") as Light3D).shadow_enabled = false
		_schreibe("ohne Schatten", await _miss(bild))
		get_tree().quit()
		return
	var summe: PackedFloat64Array = [0, 0, 0, 0, 0, 0]
	for nr: int in stellen.size():
		kamera.global_transform = stellen[nr]
		var werte: PackedFloat64Array = await _miss(bild)
		for i: int in werte.size():
			summe[i] += werte[i] / stellen.size()
		_schreibe(str(nr), werte)
		if not Startargumente.wert("--bild").is_empty():
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [Startargumente.wert("--bild"), nr])
	_schreibe("Mittel", summe)
	get_tree().quit()


func _miss(bild: RID) -> PackedFloat64Array:
	for i: int in EINSCHWINGEN:
		await RenderingServer.frame_post_draw
	var werte: PackedFloat64Array = [0, 0, 0, 0, 0, 0]
	for i: int in BILDER:
		await RenderingServer.frame_post_draw
		werte[4] += RenderingServer.viewport_get_measured_render_time_cpu(bild) / BILDER
		werte[5] += RenderingServer.viewport_get_measured_render_time_gpu(bild) / BILDER
	var nr: int = 0
	for was: RenderingServer.ViewportRenderInfo in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
		for art: RenderingServer.ViewportRenderInfoType in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			werte[nr] = RenderingServer.viewport_get_render_info(bild, art, was)
			nr += 1
	return werte


## Die ersten Startplätze beider Seiten und Orte, je mit Blick zur Kartenmitte
func _stellen(karte: Karte) -> Array[Transform3D]:
	var orte: Array[Vector3] = []
	for eltern: String in ["Team1", "Team2", "Startplaetze"]:
		if karte.has_node(eltern):
			var kinder: Array[Node] = karte.get_node(eltern).get_children()
			for i: int in [0, kinder.size() / 2]:
				orte.append((kinder[i] as Node3D).global_position)
	var stellen: Array[Transform3D] = []
	for ort: Vector3 in orte:
		var auge: Vector3 = ort + Vector3.UP * 1.65
		stellen.append(Transform3D(Basis.IDENTITY, auge).looking_at(Vector3(0.1, auge.y, 0.1)))
	return stellen


func _schreibe(bezeichnung: String, w: PackedFloat64Array) -> void:
	print("%s | %d | %d | %d | %d | %.1f | %.1f" % [bezeichnung, w[0], w[1], w[2], w[3], w[4], w[5]])
