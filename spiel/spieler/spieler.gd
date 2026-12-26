class_name Spieler
extends CharacterBody3D
## Einfache Lauffigur für die Testkarte. Die richtige Bewegung mit Waffen kommt später.

const TEMPO: float = 5.0
const SPRUNGKRAFT: float = 4.5
const MAUS_GRAD_PRO_PIXEL: float = 0.12

@onready var _kamera: Camera3D = $Kamera


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(ereignis: InputEvent) -> void:
	if ereignis is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var bewegung: Vector2 = (ereignis as InputEventMouseMotion).screen_relative
		rotate_y(deg_to_rad(-bewegung.x * MAUS_GRAD_PRO_PIXEL))
		_kamera.rotation_degrees.x = clampf(
			_kamera.rotation_degrees.x - bewegung.y * MAUS_GRAD_PRO_PIXEL, -89.0, 89.0
		)
	elif ereignis.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif ereignis is InputEventMouseButton and ereignis.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("springen"):
		velocity.y = SPRUNGKRAFT

	var eingabe: Vector2 = Input.get_vector("links", "rechts", "vor", "zurueck")
	var richtung: Vector3 = global_basis * Vector3(eingabe.x, 0.0, eingabe.y)
	velocity.x = richtung.x * TEMPO
	velocity.z = richtung.z * TEMPO
	move_and_slide()
