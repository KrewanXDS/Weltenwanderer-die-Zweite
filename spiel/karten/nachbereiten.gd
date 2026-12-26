@tool
extends EditorScenePostImport
## Läuft nach jedem Import der Kartenmodelle: Stoffe zuordnen, Sichtweiten setzen, Bodenarten an die Kollision.
## Eingetragen in den .import-Dateien der Modelle (import_script/path). Namen vergibt modelle/skripte/calvarienberg.py.

## Entfernung, ab der die nächste Detailstufe gilt
const STUFEN: PackedFloat32Array = [38.0, 100.0]
## Kleinteile in den Räumen sind weiter weg nicht zu sehen.
const WEITE_KLEIN: float = 60.0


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
