class_name Knopfklang
extends RefCounted
## Leise Klicks für alle Knöpfe des Spiels, wie im alten Weltenwanderer.


static func schalte_ein(baum: SceneTree) -> void:
	if not baum.node_added.is_connected(_verbinde):
		baum.node_added.connect(_verbinde)


static func _verbinde(knoten: Node) -> void:
	var knopf: BaseButton = knoten as BaseButton
	if knopf == null:
		return
	knopf.pressed.connect(func() -> void: _spiele(knopf, &"knopf_gross" if knopf.theme_type_variation == &"KnopfGross" else &"knopf"))
	knopf.mouse_entered.connect(func() -> void:
		if not knopf.disabled:
			_spiele(knopf, &"knopf_drauf"))


## Hängt am Fenster, damit der Klick auch einen Szenenwechsel übersteht.
static func _spiele(knopf: BaseButton, name: StringName) -> void:
	if knopf.is_inside_tree():
		Klang.spiele(name, knopf.get_tree().root, 0.0, 0.0, Klang.BUS_TROCKEN)
