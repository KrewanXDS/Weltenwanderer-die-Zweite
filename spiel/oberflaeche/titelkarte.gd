class_name Titelkarte
extends Control
## Einmal je Spielstart über dem Lager: Ein Ring aus Licht zieht sich zum Zeichen zusammen, dazu die Titelmelodie.
## Der Einschlag der Musik sitzt auf dem Logo. Jede Taste und jeder Klick überspringt.

const ENDE: float = 5.3
const WEG: float = 0.55
const LICHT: Color = Color("6fe0cf")
const NACHT: Color = Color("07141a")
const GROSS: float = 0.34

## Der Start stellt das ein, damit Tests und die Rückkehr aus einer Runde ohne Title Card auskommen.
static var faellig: bool = false

var _zeit: float = 0.0
var _seit_ms: int = 0
var _zu: bool = false
var _zeichen: Texture2D
var _name: Label = Label.new()
var _hinweis: Label = Label.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_zeichen = Symbole.zeichen(LICHT, 400)
	_name.text = "Weltenwanderer"
	_name.theme_type_variation = &"Titel"
	_name.add_theme_font_size_override(&"font_size", 78)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_name)
	_name.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_name.modulate.a = 0.0
	_hinweis.text = "Beliebige Taste zum Überspringen"
	_hinweis.theme_type_variation = &"Leise"
	add_child(_hinweis)
	_hinweis.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 60)
	set_process(false)
	Musik.warte_auf_titel()
	# Die ersten Bilder des Lagers brauchen lange. Erst danach laufen Bild und Musik zusammen los.
	for i: int in 4:
		await get_tree().process_frame
	if not _zu:
		_seit_ms = Time.get_ticks_msec()
		set_process(true)
		Musik.titel()


func _process(_dt: float) -> void:
	_zeit = (Time.get_ticks_msec() - _seit_ms) / 1000.0
	var da: float = smoothstep(Musik.LOGO + 0.25, Musik.LOGO + 0.8, _zeit)
	_name.modulate.a = da
	_name.position.y = size.y * 0.72 + 14.0 * (1.0 - da)
	queue_redraw()
	if _zeit >= ENDE:
		_schliesse()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NACHT)
	var mitte: Vector2 = size * Vector2(0.5, 0.42)
	var h: float = size.y
	var k: float = clampf(_zeit / Musik.LOGO, 0.0, 1.0)
	var ziel: float = h * GROSS * 0.43
	var radius: float = lerpf(h * 1.25, ziel, k * k * k)
	var hell: float = smoothstep(0.1, 1.2, _zeit) * (0.55 + 0.45 * k)
	var schlag: float = exp(-maxf(0.0, _zeit - Musik.LOGO) * 3.0) if _zeit >= Musik.LOGO else 0.0
	for i: int in 48:
		var weit: float = h * (0.012 + 0.0053 * i) * (1.0 + schlag)
		draw_circle(mitte, radius, Color(LICHT, hell * (0.034 + 0.03 * schlag) * (1.0 - i / 48.0)), false, weit, true)
	if _zeit < Musik.LOGO:
		draw_circle(mitte, radius, Color(LICHT.lerp(Color.WHITE, 0.5), hell), false, h * 0.012, true)
		return
	var kante: float = h * GROSS
	draw_texture_rect(_zeichen, Rect2(mitte - Vector2.ONE * kante * 0.5, Vector2.ONE * kante), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(LICHT.lerp(Color.WHITE, 0.6), 0.35 * schlag))


func _input(ereignis: InputEvent) -> void:
	var taste: bool = (ereignis is InputEventKey or ereignis is InputEventMouseButton or ereignis is InputEventJoypadButton) and ereignis.is_pressed() and not ereignis.is_echo()
	if not taste or _zu:
		return
	get_viewport().set_input_as_handled()
	if _zeit < Musik.LOGO + 1.3:
		Musik.ueberspringe_titel()
	_schliesse()


func _schliesse() -> void:
	if _zu:
		return
	_zu = true
	mouse_filter = MOUSE_FILTER_IGNORE
	var weg: Tween = create_tween()
	weg.tween_property(self, "modulate:a", 0.0, WEG)
	weg.tween_callback(queue_free)
