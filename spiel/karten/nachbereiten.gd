@tool
extends EditorScenePostImport
## Läuft nach jedem Import der Kartenmodelle: Stoffe zuordnen, Sichtweiten setzen, Bodenarten an die Kollision.
## Eingetragen in den .import-Dateien der Modelle (import_script/path). Namen vergibt modelle/skripte/calvarienberg.py.

## Entfernung, ab der die nächste Detailstufe gilt
const STUFEN: PackedFloat32Array = [38.0, 100.0]
## Kleinteile in den Räumen sind weiter weg nicht zu sehen.
const WEITE_KLEIN: float = 60.0
const SCHATTENWEITE_KLEIN: float = 40.0

## Netz -> sein Schattennetz. Was öfter dasteht, teilt sich auch den Schatten.
var _schattennetze: Dictionary[Mesh, Mesh] = {}


func _post_import(szene: Node) -> Object:
	_gehe(szene, get_source_file().get_base_dir() + "/stoffe/")
	return szene


func _gehe(knoten: Node, stoffe: String) -> void:
	for kind: Node in knoten.get_children():
		_gehe(kind, stoffe)
	if knoten is ImporterMeshInstance3D or knoten is MeshInstance3D:
		_richte_ein(knoten as GeometryInstance3D, stoffe)
	elif knoten is StaticBody3D:
		# <bodenart>_<stoff>
		var teile: PackedStringArray = knoten.name.split("_")
		knoten.set_meta(&"untergrund", StringName(teile[0]))
		knoten.set_meta(&"stoff", StringName(teile[1]))


func _richte_ein(knoten: GeometryInstance3D, stoffe: String) -> void:
	var netz: Mesh = (knoten as MeshInstance3D).mesh
	for i: int in netz.get_surface_count():
		var alt: Material = netz.surface_get_material(i)
		if alt.resource_path.begins_with(stoffe):
			# Dasselbe Netz steht öfter auf der Karte
			continue
		var pfad: String = stoffe + alt.resource_name + ".tres"
		if ResourceLoader.exists(pfad):
			netz.surface_set_material(i, load(pfad))
		else:
			push_error("%s: Den Stoff '%s' gibt es nicht." % [knoten.name, pfad])
	var bezeichnung: String = knoten.name
	var stelle: int = bezeichnung.rfind("_stufe")
	if stelle >= 0:
		var von: int = int(bezeichnung[stelle + 6])
		var bis: int = int(bezeichnung[stelle + 7])
		knoten.visibility_range_begin = STUFEN[von - 1] if von > 0 else 0.0
		knoten.visibility_range_end = STUFEN[bis] if bis < 2 else 0.0
	elif bezeichnung.begins_with("klein_"):
		knoten.visibility_range_end = WEITE_KLEIN
	if bezeichnung.begins_with("boden_"):
		knoten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_baue_schatten(knoten as MeshInstance3D, bezeichnung.begins_with("klein_"))


## Für den Schatten zählt nur die Form. Alle Stoffe eines Netzes werden dafür zu einem, das spart die meisten Zeichenaufrufe.
func _baue_schatten(knoten: MeshInstance3D, klein: bool) -> void:
	if knoten.mesh.get_surface_count() < 2 and not klein:
		return
	if not _schattennetze.has(knoten.mesh):
		_schattennetze[knoten.mesh] = _nur_form(knoten.mesh)
	var neu: MeshInstance3D = MeshInstance3D.new()
	neu.name = knoten.name + "_schatten"
	neu.mesh = _schattennetze[knoten.mesh]
	neu.transform = knoten.transform
	neu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	neu.visibility_range_begin = knoten.visibility_range_begin
	neu.visibility_range_end = SCHATTENWEITE_KLEIN if klein else knoten.visibility_range_end
	knoten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	knoten.get_parent().add_child(neu)
	neu.owner = knoten.owner


static func _nur_form(netz: Mesh) -> Mesh:
	var eins: SurfaceTool = SurfaceTool.new()
	var gesammelt: int = 0
	var schatten: ImporterMesh = ImporterMesh.new()
	for i: int in netz.get_surface_count():
		var stoff: Material = netz.surface_get_material(i)
		var felder: Array = netz.surface_get_arrays(i)
		# Laub hat Löcher und bewegt sich, Bilder sind von beiden Seiten zu sehen: Die behalten ihren Stoff.
		if not stoff is ShaderMaterial or (stoff as ShaderMaterial).shader.code.contains("cull_disabled"):
			schatten.add_surface(Mesh.PRIMITIVE_TRIANGLES, felder, [], {}, stoff)
			continue
		var nur_form: Array = []
		nur_form.resize(Mesh.ARRAY_MAX)
		nur_form[Mesh.ARRAY_VERTEX] = felder[Mesh.ARRAY_VERTEX]
		nur_form[Mesh.ARRAY_INDEX] = felder[Mesh.ARRAY_INDEX]
		var teil: ArrayMesh = ArrayMesh.new()
		teil.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, nur_form)
		eins.append_from(teil, 0, Transform3D.IDENTITY)
		gesammelt += 1
	if gesammelt > 0:
		eins.deindex()
		eins.index()
		eins.generate_normals()
		schatten.add_surface(Mesh.PRIMITIVE_TRIANGLES, eins.commit_to_arrays(), [], {}, StandardMaterial3D.new())
	schatten.generate_lods(60.0, 25.0, [])
	return schatten.get_mesh()
