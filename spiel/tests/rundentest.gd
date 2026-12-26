class_name Rundentest
extends Testfall
## Grundlage für Tests in einer echten Runde: Server als zweites Programm, Verbindung über ENet, echte Tasten.

const WARTEN: int = 1200

var runde: Runde
var schuesse: Array[Dictionary] = []


func starte(verbinde: Callable) -> bool:
	Netz.schuss_erhalten.connect(_merke_schuss)
	if verbinde.is_valid():
		verbinde.call()
	if not await warte_bis(func() -> bool: return Sitzung.zustand == Sitzung.Zustand.VERBUNDEN):
		pruefe(false, "Der Server im Hintergrund ist nicht erreichbar")
		return false
	runde = (load("res://runde/runde.tscn") as PackedScene).instantiate()
	add_child(runde)
	if not await warte_bis(func() -> bool: return runde.laeuft):
		pruefe(false, "Der Einstieg kommt nicht an")
		return false
	await takte(20)
	return true


func beende() -> void:
	Netz.schuss_erhalten.disconnect(_merke_schuss)
	var pid: int = Sitzung.server_pid
	if runde != null:
		runde.free()
	Sitzung.beende()
	pruefe(pid < 0 or not OS.is_process_running(pid), "Der Server beendet sich mit der Runde")


func warte_bis(bedingung: Callable, hoechstens: int = WARTEN) -> bool:
	for i: int in hoechstens:
		if bedingung.call():
			return true
		await get_tree().physics_frame
	return false


func ziele_auf(punkt: Vector3) -> void:
	var blick: Vector3 = Basis.looking_at(punkt - runde.spieler.auge()).get_euler()
	runde.steuerung.gier = blick.y
	runde.steuerung.nick = blick.x


func druecke(aktion: StringName, an: bool) -> void:
	var ereignis: InputEventAction = InputEventAction.new()
	ereignis.action = aktion
	ereignis.pressed = an
	Input.parse_input_event(ereignis)


func takte(anzahl: int) -> void:
	for takt: int in anzahl:
		await get_tree().physics_frame


func _merke_schuss(schuss: Dictionary) -> void:
	schuesse.append(schuss)
