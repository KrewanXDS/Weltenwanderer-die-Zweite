extends SceneTree
## Nimmt die Bilder der Waffen für den Shop auf: von der Seite, Mündung links, wie im alten Weltenwanderer.
## Aufruf: godot --path spiel --rendering-method forward_plus -s ../werkzeuge/shopbilder.gd

const BILD: Vector2i = Vector2i(720, 300)
const RAND: float = 1.06


func _initialize() -> void:
	_nimm_auf.call_deferred()


func _nimm_auf() -> void:
	var bild: SubViewport = SubViewport.new()
	bild.size = BILD * 2
	bild.transparent_bg = true
	bild.own_world_3d = true
	bild.msaa_3d = Viewport.MSAA_4X
	bild.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(bild)
	var kamera: Camera3D = Camera3D.new()
	kamera.projection = Camera3D.PROJECTION_ORTHOGONAL
	kamera.rotation.y = -PI / 2.0
	bild.add_child(kamera)
	for licht: Array in [[Vector3(-0.7, -1.0, 0.0), 2.6], [Vector3(-0.2, -2.2, 0.0), 1.4], [Vector3(0.5, -1.7, 0.0), 1.2]]:
		var sonne: DirectionalLight3D = DirectionalLight3D.new()
		sonne.rotation = licht[0]
		sonne.light_energy = licht[1]
		bild.add_child(sonne)
	var umgebung: Environment = Environment.new()
	umgebung.background_mode = Environment.BG_COLOR
	umgebung.background_color = Color(0, 0, 0, 0)
	umgebung.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	umgebung.ambient_light_color = Color(0.85, 0.92, 1.0)
	umgebung.ambient_light_energy = 0.9
	umgebung.tonemap_mode = Environment.TONE_MAPPER_AGX
	umgebung.tonemap_exposure = 0.9
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = umgebung
	bild.add_child(welt)
	# Als Skript der SceneTree gibt es die Klassennamen des Spiels noch nicht
	var modelle: PackedStringArray = DirAccess.get_files_at("res://regeln/waffen")
	for datei: String in modelle:
		if not datei.ends_with(".tres"):
			continue
		var kennung: String = datei.get_basename()
		var waffe: Node3D = (load("res://assets/modelle/waffen/%s.glb" % kennung) as PackedScene).instantiate()
		bild.add_child(waffe)
		var lose: Node = waffe.find_child("patrone", true, false)
		if lose != null:
			(lose as Node3D).hide()
		var kasten: AABB = AABB()
		for teil: Node in waffe.find_children("*", "MeshInstance3D", true, false):
			if (teil as MeshInstance3D).is_visible_in_tree():
				var stueck: AABB = (teil as MeshInstance3D).global_transform * (teil as MeshInstance3D).get_aabb()
				kasten = stueck if kasten.size == Vector3.ZERO else kasten.merge(stueck)
		kamera.size = maxf(kasten.size.y, kasten.size.z * BILD.y / BILD.x) * RAND
		kamera.position = kasten.get_center() + Vector3(-2.0, 0.0, 0.0)
		for i: int in 4:
			await RenderingServer.frame_post_draw
		var fertig: Image = bild.get_texture().get_image()
		fertig.resize(BILD.x, BILD.y, Image.INTERPOLATE_LANCZOS)
		fertig.save_webp("res://assets/shop/%s.webp" % kennung, true, 0.9)
		print(kennung, " ", kasten.size)
		waffe.free()
	quit()
