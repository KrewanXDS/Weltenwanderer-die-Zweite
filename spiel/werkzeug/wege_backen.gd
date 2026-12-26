extends SceneTree
## Rechnet das Wegenetz der Bots aus der Kollision einer Karte und speichert es als karten/<id>/wege.res.
## Aufruf: godot --headless --path spiel -s res://werkzeug/wege_backen.gd -- calvarienberg


func _initialize() -> void:
	_backe.call_deferred(OS.get_cmdline_user_args()[0])


func _backe(id: String) -> void:
	var ordner: String = "res://karten/%s/" % id
	var kollision: Node = (load(ordner + "kollision.glb") as PackedScene).instantiate()
	root.add_child(kollision)
	var netz: NavigationMesh = NavigationMesh.new()
	netz.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	netz.cell_size = 0.15
	netz.cell_height = 0.1
	netz.agent_radius = 0.45
	netz.agent_height = 1.8
	netz.agent_max_climb = 0.4
	netz.agent_max_slope = 44.0
	netz.region_min_size = 12.0
	netz.edge_max_length = 9.0
	netz.filter_baking_aabb = AABB(Vector3(-65.5, 2.0, -65.5), Vector3(131, 17, 131))
	var quelle: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(netz, quelle, kollision)
	NavigationServer3D.bake_from_source_geometry_data(netz, quelle)
	print("%d Flächen, %d Ecken" % [netz.get_polygon_count(), netz.vertices.size()])
	var fehler: Error = ResourceSaver.save(netz, ordner + "wege.res", ResourceSaver.FLAG_COMPRESS)
	kollision.free()
	quit(1 if fehler != OK or netz.get_polygon_count() == 0 else 0)
