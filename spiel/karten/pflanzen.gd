extends Node3D
## Stellt Bäume, Büsche, Reben und Steine auf. Gleiche Pflanzen einer Gegend werden mit einem Aufruf gezeichnet.

## Ein Netz je Pflanze und Detailstufe, Namen <pflanze>_stufe<von><bis>
@export var modelle: PackedScene
@export var orte: Pflanzenorte

## Seite einer Gegend in m
const GEGEND: float = 28.0
const STUFEN: PackedFloat32Array = [34.0, 90.0]
const SCHATTEN_BIS: float = 95.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vorlagen: Node = modelle.instantiate()
	for vorlage: Node in vorlagen.get_children():
		var netz: Mesh = (vorlage as MeshInstance3D).mesh
		var bezeichnung: String = vorlage.name
		var stelle: int = bezeichnung.rfind("_stufe")
		_stelle_auf(netz, orte.orte[bezeichnung.left(stelle)], int(bezeichnung[stelle + 6]), int(bezeichnung[stelle + 7]))
	vorlagen.free()


func _stelle_auf(netz: Mesh, zahlen: PackedFloat32Array, von: int, bis: int) -> void:
	var gegenden: Dictionary[Vector2i, Array] = {}
	for i: int in range(0, zahlen.size(), 5):
		var ort: Vector3 = Vector3(zahlen[i], zahlen[i + 1], zahlen[i + 2])
		var lage: Transform3D = Transform3D(Basis(Vector3.UP, zahlen[i + 3]).scaled(Vector3.ONE * zahlen[i + 4]), ort)
		var gegend: Vector2i = Vector2i((Vector2(ort.x, ort.z) / GEGEND).floor())
		if not gegenden.has(gegend):
			gegenden[gegend] = []
		gegenden[gegend].append(lage)
	for gegend: Vector2i in gegenden:
		var lagen: Array = gegenden[gegend]
		var mitte: Vector3 = Vector3((gegend.x + 0.5) * GEGEND, lagen[0].origin.y, (gegend.y + 0.5) * GEGEND)
		var viele: MultiMesh = MultiMesh.new()
		viele.transform_format = MultiMesh.TRANSFORM_3D
		viele.mesh = netz
		viele.instance_count = lagen.size()
		for i: int in lagen.size():
			viele.set_instance_transform(i, (lagen[i] as Transform3D).translated(-mitte))
		var knoten: MultiMeshInstance3D = MultiMeshInstance3D.new()
		knoten.multimesh = viele
		knoten.position = mitte
		# Gemessen wird bis zur Mitte der Gegend
		var rand: float = GEGEND * 0.5
		knoten.visibility_range_begin = STUFEN[von - 1] + rand if von > 0 else 0.0
		knoten.visibility_range_end = STUFEN[bis] + rand if bis < 2 else 0.0
		if maxf(absf(mitte.x), absf(mitte.z)) > SCHATTEN_BIS:
			knoten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(knoten)
