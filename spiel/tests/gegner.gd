extends Node
## Zweiter Spieler für Tests, als eigenes Programm: tritt bei, läuft auf seinen Platz und dort hin und her.
## godot --headless --path spiel res://tests/gegner.tscn -- --ziel=127.0.0.1:27420 [--schiesst]
## Im Lager meldet er sich bereit. Mit --eroeffne=Port ist er der Gastgeber, startet und geht nach einer Weile.

const ABSTAND: float = 14.0
const BREITE: float = 4.0
const HOECHSTENS: float = 90.0
const GASTGEBER_BLEIBT: float = 6.0

var _runde: Runde
var _rechts: bool = true
var _schiesst: bool = false
var _tasten: Dictionary[StringName, bool] = {}


func _ready() -> void:
	_schiesst = Startargumente.hat("--schiesst")
	Einstellungen.spielername = "Gegner"
	Sitzung.gescheitert.connect(func(grund: String) -> void:
		print("Gegner: ", grund)
		get_tree().quit(3))
	if Startargumente.wert("--eroeffne").is_empty():
		Sitzung.tritt_bei(Startargumente.wert("--ziel"))
	else:
		Sitzung.eroeffne(Startargumente.wert("--eroeffne").to_int(), "testkarte")
	get_tree().create_timer(HOECHSTENS).timeout.connect(get_tree().quit)
	await Sitzung.bereit
	get_tree().physics_frame.connect(_handle)
	if Sitzung.ist_gastgeber:
		while Sitzung.leute.size() < 2:
			await Sitzung.leute_geaendert
		await get_tree().create_timer(1.0).timeout
		Netz.starte_runde()
		get_tree().create_timer(GASTGEBER_BLEIBT).timeout.connect(get_tree().quit)
	while true:
		if Sitzung.phase() == Spielserver.Phase.LAGER:
			Netz.melde_bereit(true)
		while Sitzung.phase() != Spielserver.Phase.RUNDE:
			await Sitzung.raum_geaendert
		_runde = (load("res://runde/runde.tscn") as PackedScene).instantiate()
		add_child(_runde)
		await _runde.zu_ende
		_runde.queue_free()
		_runde = null


func _handle() -> void:
	if _runde == null or not _runde.laeuft or not _runde.steuerung.lebt:
		return
	var ort: Vector3 = _runde.spieler.bewegung.zustand.ort
	var s: Steuerung = _runde.steuerung
	var am_platz: bool = ort.z < -ABSTAND
	_halte(&"vor", not am_platz)
	_halte(&"sprinten", not am_platz)
	if am_platz and absf(ort.x) > BREITE:
		_rechts = ort.x < 0.0
	_halte(&"rechts", am_platz and _rechts)
	_halte(&"links", am_platz and not _rechts)
	s.nick = 0.0
	s.gier = 0.0
	var gegner: Array[Lage] = _runde.sichtbare_lagen()
	if _schiesst and am_platz and not gegner.is_empty():
		var blick: Vector3 = Basis.looking_at(gegner[0].ort + Vector3.UP - _runde.spieler.auge()).get_euler()
		# Zum Schützen hin schaut er nach hinten, darum sind die Seiten vertauscht. Das stört nicht.
		s.gier = blick.y
		s.nick = blick.x
		_halte(&"zielen", true)
		_halte(&"feuer", true)
	else:
		_halte(&"feuer", false)


func _halte(aktion: StringName, an: bool) -> void:
	if _tasten.get(aktion, false) == an:
		return
	_tasten[aktion] = an
	var ereignis: InputEventAction = InputEventAction.new()
	ereignis.action = aktion
	ereignis.pressed = an
	Input.parse_input_event(ereignis)
