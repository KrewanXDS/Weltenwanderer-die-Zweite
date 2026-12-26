extends Karte
## Der Calvarienberg liest sein Umgebungslicht aus Raumgittern (stoffe/licht.gdshaderinc). Figuren und die Waffe
## in der Hand kennen die nicht, deshalb folgt ihnen hier das Umgebungslicht der Szene: hell im Hof, gedämpft im Keller.

const VON: Vector3 = Vector3(-33.0, 5.0, -33.5)
const ZELLE: float = 0.5
const HOECHSTENS: float = 2.5
const DRAUSSEN: Color = Color(0.50, 0.55, 0.62)

@onready var _umgebung: Environment = ($Umgebung as WorldEnvironment).environment

var _schichten: Array[Image] = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_schichten = (load("res://karten/calvarienberg/licht/innen_hell.webp") as Texture3D).get_data()


func _process(dt: float) -> void:
	var kamera: Camera3D = get_viewport().get_camera_3d()
	if kamera == null:
		return
	var ziel: Color = licht_bei(kamera.global_position)
	var jetzt: Color = _umgebung.ambient_light_color.lerp(ziel, 1.0 - exp(-6.0 * dt))
	_umgebung.ambient_light_color = jetzt
	_umgebung.ambient_light_energy = 1.0


func licht_bei(ort: Vector3) -> Color:
	var p: Vector3i = Vector3i(((ort - VON) / ZELLE).floor())
	if _schichten.is_empty() or p.z < 0 or p.z >= 132 or p.x < 0 or p.y < 0 or p.x >= _schichten[0].get_width() or p.y >= _schichten[0].get_height():
		return DRAUSSEN
	# Unter freiem Himmel gilt das Licht von draußen
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ort, ort + Vector3.UP * 25.0, 1)
	if get_world_3d().direct_space_state.intersect_ray(frage).is_empty():
		return DRAUSSEN
	var c: Color = _schichten[p.z].get_pixel(p.x, p.y)
	return Color(c.r * c.r, c.g * c.g, c.b * c.b) * HOECHSTENS
