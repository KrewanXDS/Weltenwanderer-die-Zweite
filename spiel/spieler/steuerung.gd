class_name Steuerung
extends Node3D
## Der eigene Spieler: sammelt Tasten und Maus, rechnet sofort selbst (Vorhersage), schickt die
## Eingaben an den Server und gleicht sich mit dessen Stand ab. Führt außerdem die Kamera.

## strahl kommt aus Trefferrechnung.finde()
signal geschossen(strahl: Dictionary)
signal schritt_getan(staerke: float)
signal gelandet(tempo: float)

const MAUS: float = 0.0022
## Größere Abweichungen zum Server werden neu gerechnet, kleinere sind Rundung.
const ABWEICHUNG: float = 0.05
const GEDAECHTNIS: int = 120
const EINGABEN_JE_PAKET: int = 3
const ANGLEICHEN: float = 14.0
const WIPPEN: Vector2 = Vector2(0.014, 0.016)
## Tasten, die nur im Moment des Drückens zählen
const EINMAL: Dictionary[StringName, Eingabe.Taste] = {
	&"springen": Eingabe.Taste.SPRINGEN, &"ducken": Eingabe.Taste.DUCKEN, &"liegen": Eingabe.Taste.LIEGEN,
	&"feuer": Eingabe.Taste.FEUER_NEU, &"nachladen": Eingabe.Taste.NACHLADEN,
	&"platz_1": Eingabe.Taste.PLATZ_1, &"platz_2": Eingabe.Taste.PLATZ_2,
}
const GEHALTEN: Dictionary[StringName, Eingabe.Taste] = {
	&"sprinten": Eingabe.Taste.SPRINTEN, &"feuer": Eingabe.Taste.FEUER, &"zielen": Eingabe.Taste.ZIELEN
}


class Takt:
	var eingabe: Eingabe
	var ort: Vector3
	var waffen: Array


## Solange falsch, zählen weder Maus noch Tasten (Pause). Der Körper läuft weiter.
var bedienbar: bool = true
var spieler: Spieler
var startwert: int = 0
var gier: float = 0.0
var nick: float = 0.0
## Schrittlage in rad, je Schritt PI
var phase: float = 0.0
var sicht: Sichtfeld = Sichtfeld.new()
## So oft musste neu gerechnet werden. Für Tests.
var korrekturen: int = 0

var _nummer: int = 0
var _gedrueckt: int = 0
var _verlauf: Array[Takt] = []
var _neuer_stand: Array = []
var _neue_nummer: int = 0
var _ruhe: Blickruhe = Blickruhe.new()
var _auge_alt: Vector3
var _auge_neu: Vector3
var _versatz: Vector3 = Vector3.ZERO
var _schwung: float = 0.0

@onready var kamera: Camera3D = $Kamera
@onready var ansicht: Waffenansicht = $Kamera/Waffenansicht


func _ready() -> void:
	set_physics_process(false)
	set_process(false)
	Netz.stand_erhalten.connect(_merke_stand)


## Ab hier läuft das Spiel. Der Stand kommt vom Server.
func beginne(neuer_spieler: Spieler, stand: Array, neuer_startwert: int, blick: Basis) -> void:
	spieler = neuer_spieler
	startwert = neuer_startwert
	spieler.entpacke(stand)
	gier = blick.get_euler().y
	_auge_neu = spieler.auge()
	_auge_alt = _auge_neu
	ansicht.setze(spieler.waffen.platz)
	set_physics_process(true)
	set_process(true)


func _unhandled_input(ereignis: InputEvent) -> void:
	if spieler == null or not bedienbar:
		return
	if ereignis is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_drehe((ereignis as InputEventMouseMotion).screen_relative)
		return
	if ereignis.is_echo() or not ereignis.is_pressed():
		return
	for name: StringName in EINMAL:
		if ereignis.is_action_pressed(name):
			_gedrueckt |= EINMAL[name]
	if ereignis.is_action_pressed(&"platz_wechseln"):
		_gedrueckt |= Eingabe.Taste.PLATZ_2 if spieler.waffen.platz == 0 else Eingabe.Taste.PLATZ_1


func _drehe(maus: Vector2) -> void:
	var je_punkt: float = MAUS * Einstellungen.empfindlichkeit
	if spieler.waffen.zielt:
		je_punkt *= Einstellungen.empfindlichkeit_zielen / spieler.waffen.waffe().zoom
	gier = wrapf(gier - maus.x * je_punkt, -PI, PI)
	nick = clampf(nick - maus.y * je_punkt, Eingabe.NICK_MIN, Eingabe.NICK_MAX)


func _physics_process(dt: float) -> void:
	if not _neuer_stand.is_empty():
		_gleiche_ab(dt)
	var e: Eingabe = _sammle()
	var zustand: Bewegungszustand = spieler.bewegung.zustand
	var ort_alt: Vector3 = zustand.ort
	var war_am_boden: bool = zustand.am_boden
	var fall: float = -zustand.tempo.y
	var schoss: bool = spieler.rechne(e, dt)
	if schoss:
		geschossen.emit(Trefferrechnung.finde(spieler, startwert))
		nick = minf(nick + spieler.waffen.rueckstoss(zustand), Eingabe.NICK_MAX)
	_merke(e)

	_ruhe.takt(dt, zustand.ort.y - ort_alt.y, zustand.am_boden, spieler.auge().y - zustand.ort.y)
	_auge_alt = _auge_neu
	_auge_neu = spieler.auge() + Vector3.UP * _ruhe.abstand
	if zustand.am_boden and not war_am_boden and fall > 1.5:
		gelandet.emit(fall)
	_gehe_weiter(dt)


func _sammle() -> Eingabe:
	var e: Eingabe = Eingabe.new()
	_nummer += 1
	e.nummer = _nummer
	e.gier = gier
	e.nick = nick
	if bedienbar:
		e.weg = Input.get_vector(&"links", &"rechts", &"zurueck", &"vor")
		e.tasten = _gedrueckt
		for name: StringName in GEHALTEN:
			if Input.is_action_pressed(name):
				e.tasten |= GEHALTEN[name]
	_gedrueckt = 0
	e.runde()
	return e


func _merke(e: Eingabe) -> void:
	var takt: Takt = Takt.new()
	takt.eingabe = e
	takt.ort = spieler.bewegung.zustand.ort
	takt.waffen = _waffenstand(spieler.waffen.packe())
	_verlauf.append(takt)
	if _verlauf.size() > GEDAECHTNIS:
		_verlauf.pop_front()
	var letzte: Array[Eingabe] = []
	for t: Takt in _verlauf.slice(-EINGABEN_JE_PAKET):
		letzte.append(t.eingabe)
	Netz.sende_eingaben(letzte)


## Bob und Schritte hängen am zurückgelegten Weg, nicht an der Zeit.
func _gehe_weiter(dt: float) -> void:
	var z: Bewegungszustand = spieler.bewegung.zustand
	var tempo: float = Vector2(z.tempo.x, z.tempo.z).length()
	var geht: bool = z.am_boden and not z.rutscht and not z.klettert and tempo > 0.4
	_schwung += ((clampf(tempo / 6.0, 0.0, 1.25) if geht else 0.0) - _schwung) * (1.0 - exp(-9.0 * dt))
	if not geht:
		return
	var schrittpaar: float = 2.9 + 1.7 * spieler.bewegung.anlauf_anteil() if z.haltung == Bewegung.Haltung.STEHEN else 1.85
	var alt: int = floori(phase / PI)
	phase += tempo * dt / schrittpaar * TAU
	if floori(phase / PI) != alt:
		schritt_getan.emit(clampf(tempo / 7.7, 0.15, 1.0) * (1.0 if z.hoehe > 1.5 else 0.45))


# ---------- Abgleich mit dem Server ----------
func _merke_stand(nummer: int, stand: Array) -> void:
	if spieler != null and nummer > _neue_nummer:
		_neue_nummer = nummer
		_neuer_stand = stand


func _gleiche_ab(dt: float) -> void:
	var stand: Array = _neuer_stand
	_neuer_stand = []
	while not _verlauf.is_empty() and _verlauf[0].eingabe.nummer < _neue_nummer:
		_verlauf.pop_front()
	if _verlauf.is_empty() or _verlauf[0].eingabe.nummer != _neue_nummer:
		return
	var damals: Takt = _verlauf[0]
	if damals.ort.distance_to(stand[0][0]) < ABWEICHUNG and damals.waffen == _waffenstand(stand[1]):
		return
	korrekturen += 1
	var auge: Vector3 = spieler.auge()
	spieler.entpacke(stand)
	for takt: Takt in _verlauf:
		if takt != damals:
			spieler.rechne(takt.eingabe, dt)
		takt.ort = spieler.bewegung.zustand.ort
		takt.waffen = _waffenstand(spieler.waffen.packe())
	var sprung: Vector3 = auge - spieler.auge()
	if sprung.length() < 2.0:
		_versatz += sprung
	_auge_neu -= sprung
	_auge_alt -= sprung


## Nur ganze Zahlen: Waffe, Magazine, Vorräte, Schussnummer.
static func _waffenstand(gepackt: Array) -> Array:
	return [gepackt[0], gepackt[1], gepackt[2], gepackt[6]]


# ---------- Bild ----------
func _process(dt: float) -> void:
	var z: Bewegungszustand = spieler.bewegung.zustand
	var waffen: Waffenregel = spieler.waffen
	kamera.fov = sicht.bild(dt, z, waffen.zielt, waffen.waffe().zoom, Einstellungen.bildwinkel, Einstellungen.tempoeffekt)
	_versatz *= exp(-ANGLEICHEN * dt)
	var anteil: float = Engine.get_physics_interpolation_fraction()
	var ort: Vector3 = _auge_alt.lerp(_auge_neu, anteil) + _versatz
	var blick: Basis = Basis.from_euler(Vector3(nick, gier, 0.0))
	if Einstellungen.kopfwippen:
		var staerke: float = _schwung * (1.0 - 0.9 * sicht.zielen)
		ort += blick.x * sin(phase) * WIPPEN.x * staerke + Vector3.UP * (absf(cos(phase)) - 0.6) * -WIPPEN.y * staerke
	kamera.global_transform = Transform3D(blick, ort)
	ansicht.bild(dt, self, anteil)


func schwung() -> float:
	return _schwung
