class_name Steuerung
extends Node3D
## Der eigene Spieler: sammelt Tasten und Maus, rechnet sofort selbst (Vorhersage), schickt die
## Eingaben an den Server und gleicht sich mit dessen Stand ab. Führt außerdem die Kamera.

## strahlen kommen aus Trefferrechnung.finde()
signal geschossen(strahlen: Array[Dictionary])
## Das Messer holt aus. strahl ist beim Treffer das, was Nahkampf.finde() liefert, vorher leer.
signal geschlagen(strahl: Dictionary)
signal schritt_getan(staerke: float)
signal gelandet(tempo: float)

const MAUS: float = 0.0022
## Größere Abweichungen zum Server werden neu gerechnet, kleinere sind Rundung.
const ABWEICHUNG: float = 0.05
const GEDAECHTNIS: int = 120
const EINGABEN_JE_PAKET: int = 3
const ANGLEICHEN: float = 14.0
const FALLDAUER: float = 0.7
const WIPPEN: Vector2 = Vector2(0.014, 0.016)
## Tasten, die nur im Moment des Drückens zählen
const EINMAL: Dictionary[StringName, Eingabe.Taste] = {
	&"springen": Eingabe.Taste.SPRINGEN, &"ducken": Eingabe.Taste.DUCKEN, &"liegen": Eingabe.Taste.LIEGEN,
	&"feuer": Eingabe.Taste.FEUER_NEU, &"nachladen": Eingabe.Taste.NACHLADEN,
	&"platz_1": Eingabe.Taste.PLATZ_1, &"platz_2": Eingabe.Taste.PLATZ_2, &"platz_3": Eingabe.Taste.PLATZ_3, &"benutzen": Eingabe.Taste.BENUTZEN,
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
## Vor dem Startsignal: Umsehen geht, laufen und schießen nicht. Der Server hält sich ebenso daran.
var gesperrt: bool = false
var spieler: Spieler
var startwert: int = 0
var gier: float = 0.0
var nick: float = 0.0
## Schrittlage in rad, je Schritt PI
var phase: float = 0.0
var sicht: Sichtfeld = Sichtfeld.new()
## So oft musste neu gerechnet werden. Für Tests.
var korrekturen: int = 0
## Ausgeschieden: Der Körper steht still, bis der Server einen neuen Einstieg schickt.
var lebt: bool = false
var uhr: Taktuhr = Taktuhr.new()
## Liefert die Lagen der anderen, wie sie gerade zu sehen sind: func() -> Array[Lage]
var sichtbare: Callable

## Ihm sieht man nach dem Ausscheiden zu, sonst null
var _beobachtet: Mitspieler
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
var _einstieg: int = 0
var _fall: float = 0.0
var _ruck: float = 0.0

@onready var kamera: Camera3D = $Kamera
@onready var ansicht: Waffenansicht = $Kamera/Waffenansicht


func _ready() -> void:
	set_physics_process(false)
	set_process(false)
	Netz.stand_erhalten.connect(_merke_stand)


## Ab hier gehört dieser Körper dem Spieler. Los geht es mit dem ersten Einstieg.
func beginne(neuer_spieler: Spieler, neuer_startwert: int, wer_ist_zu_sehen: Callable) -> void:
	spieler = neuer_spieler
	startwert = neuer_startwert
	sichtbare = wer_ist_zu_sehen


## Neues Leben. Stand und Blick kommen vom Server.
func steige_ein(einstieg: int, stand: Array, blick: float) -> void:
	_beobachtet = null
	_einstieg = einstieg
	_verlauf.clear()
	_neuer_stand = []
	_neue_nummer = _nummer
	spieler.entpacke(stand)
	gier = blick
	nick = 0.0
	_gedrueckt = 0
	_ruhe = Blickruhe.new()
	_versatz = Vector3.ZERO
	_fall = 0.0
	_ruck = 0.0
	_auge_neu = spieler.auge()
	_auge_alt = _auge_neu
	ansicht.ruest_aus(spieler.waffen.traegt, spieler.waffen.platz)
	ansicht.show()
	lebt = true
	set_physics_process(true)
	set_process(true)


func scheide_aus() -> void:
	lebt = false
	set_physics_process(false)
	ansicht.hide()


## Nach dem Ausscheiden durch die Augen eines anderen sehen. null = zurück zum eigenen Sturz.
func schaue_durch(wer: Mitspieler) -> void:
	if wer == null and _beobachtet != null:
		_auge_neu = spieler.auge()
		_auge_alt = _auge_neu
	_beobachtet = wer
	ansicht.visible = wer != null or lebt
	if wer != null:
		_ruhe = Blickruhe.new()
		_ruck = 0.0
		_auge_neu = wer.lage.ort
		_uebernimm(wer.lage)
		ansicht.setze(spieler.waffen.platz)


## Ein Treffer neigt den Blick kurz um die Blickachse. Das Ziel bleibt in der Bildmitte.
func rucke(staerke: float) -> void:
	_ruck = staerke


func _unhandled_input(ereignis: InputEvent) -> void:
	if spieler == null or not bedienbar or not lebt:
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
	# Mit vollem Magazin und mit dem Messer gibt es nichts zu laden, dann sieht man sich die Waffe an
	var hat_voll: bool = spieler.waffen.magazine[spieler.waffen.platz] >= spieler.waffen.waffe().magazin
	if ereignis.is_action_pressed(&"ansehen") or (hat_voll and ereignis.is_action_pressed(&"nachladen")):
		ansicht.sieh_an(spieler.waffen)
	if ereignis.is_action_pressed(&"platz_wechseln"):
		var rad: InputEventMouseButton = ereignis as InputEventMouseButton
		var weiter: int = -1 if rad != null and rad.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_gedrueckt |= Waffenregel.TASTEN[posmod(spieler.waffen.platz + weiter, spieler.waffen.traegt.size())]


func _drehe(maus: Vector2) -> void:
	var waffe: Waffendaten = spieler.waffen.waffe()
	var je_punkt: float = blickfaktor(waffe.zoom, sicht.zielen, waffe.fernrohr)
	gier = wrapf(gier - maus.x * je_punkt, -PI, PI)
	var hoch: float = je_punkt * Einstellungen.senkrecht * (-1.0 if Einstellungen.maus_umkehren else 1.0)
	nick = clampf(nick - maus.y * hoch, Eingabe.NICK_MIN, Eingabe.NICK_MAX)


## Drehung in rad je Mausschritt. Gleitet beim Anlegen (zielen 0 bis 1) hinüber, statt zu springen.
static func blickfaktor(zoom: float, zielen: float, fernrohr: bool) -> float:
	var faktor: float = Einstellungen.empfindlichkeit_fernrohr if fernrohr else Einstellungen.empfindlichkeit_zielen
	return MAUS * Einstellungen.empfindlichkeit / lerpf(1.0, zoom, zielen) * lerpf(1.0, faktor, zielen)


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
		geschossen.emit(Trefferrechnung.finde(spieler, startwert, sichtbare.call()))
		nick = minf(nick + spieler.waffen.rueckstoss(zustand), Eingabe.NICK_MAX)
	elif spieler.waffen.klinge != Waffenregel.Klinge.NICHTS:
		var trifft: bool = spieler.waffen.klinge == Waffenregel.Klinge.TRIFFT
		geschlagen.emit(Nahkampf.finde(spieler, spieler.waffen.sticht, sichtbare.call()) if trifft else {})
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
	e.gesehen = uhr.gezeigt
	if bedienbar and not gesperrt:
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
func _merke_stand(takt: int, nummer: int, einstieg: int, _leben: int, stand: Array, _andere: PackedByteArray) -> void:
	uhr.melde(takt, Taktuhr.eigene_zeit())
	if lebt and einstieg == _einstieg and not stand.is_empty() and nummer > _neue_nummer:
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
	if _beobachtet != null:
		_zeige_beobachteten(dt)
		return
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
	_ruck *= exp(-9.0 * dt)
	blick = blick * Basis(Vector3.BACK, _ruck + ansicht.haltung.neigung)
	if not lebt:
		# Umgefallen: Der Blick sinkt zu Boden und kippt zur Seite
		_fall = minf(1.0, _fall + dt / FALLDAUER)
		var k: float = pow(smoothstep(0.0, 1.0, _fall), 1.5)
		ort.y = lerpf(ort.y, z.ort.y + 0.22, k)
		blick = blick * Basis(Vector3.BACK, 0.9 * k)
	kamera.global_transform = Transform3D(blick, ort)
	ansicht.bild(dt, self, anteil)


func _zeige_beobachteten(dt: float) -> void:
	var lage: Lage = _beobachtet.lage
	ansicht.visible = lage.hat(Lage.Merkmal.LEBT)
	if not ansicht.visible:
		# Auch er ist ausgeschieden: Das Bild bleibt stehen
		return
	_uebernimm(lage)
	var hoehe: float = Bewegung.WERTE.auge_bei(lage.hoehe)
	_ruhe.takt(dt, lage.ort.y - _auge_neu.y, lage.hat(Lage.Merkmal.AM_BODEN), hoehe)
	_auge_neu = lage.ort
	var waffen: Waffenregel = spieler.waffen
	kamera.fov = sicht.bild(dt, spieler.bewegung.zustand, waffen.zielt, waffen.waffe().zoom, Einstellungen.bildwinkel, Einstellungen.tempoeffekt)
	phase = _beobachtet.figur.schrittphase
	var tempo: float = Vector2(lage.tempo.x, lage.tempo.z).length()
	var geht: bool = lage.hat(Lage.Merkmal.AM_BODEN) and not lage.hat(Lage.Merkmal.RUTSCHT) and tempo > 0.4
	_schwung += ((clampf(tempo / 6.0, 0.0, 1.25) if geht else 0.0) - _schwung) * (1.0 - exp(-9.0 * dt))
	kamera.global_transform = Transform3D(Basis.from_euler(Vector3(nick, gier, 0.0)), lage.ort + Vector3.UP * (hoehe + _ruhe.abstand))
	ansicht.bild(dt, self, 0.0)


## Der eigene Körper ist ausgeschieden und leiht dem Beobachteten Haltung und Waffe. So zeigt die Waffenansicht
## ihn wie einen selbst. Beim Einstieg überschreibt der Stand des Servers alles.
func _uebernimm(lage: Lage) -> void:
	var z: Bewegungszustand = spieler.bewegung.zustand
	z.ort = lage.ort
	z.tempo = lage.tempo
	z.hoehe = lage.hoehe
	z.am_boden = lage.hat(Lage.Merkmal.AM_BODEN)
	z.rutscht = lage.hat(Lage.Merkmal.RUTSCHT)
	z.klettert = lage.hat(Lage.Merkmal.KLETTERT)
	z.sprintet = lage.hat(Lage.Merkmal.SPRINTET)
	z.anlauf = Bewegung.WERTE.tempi[Bewegung.Haltung.STEHEN] * (Bewegung.WERTE.sprintfaktor if z.sprintet else 1.0)
	gier = lage.gier
	nick = lage.nick
	var w: Waffenregel = spieler.waffen
	_nimm_in_die_hand(lage.waffe)
	w.zielt = lage.hat(Lage.Merkmal.ZIELT)
	w.magazine[w.platz] = w.waffe().magazin if lage.hat(Lage.Merkmal.PATRONEN) else 0
	w.laden_dauer = w.waffe().nachladen * (Waffenregel.TAKTISCH if lage.hat(Lage.Merkmal.PATRONEN) else 1.0)
	w.laden_rest = (1.0 - lage.laden) * w.laden_dauer if lage.laden >= 0.0 else 0.0


## Was der Beobachtete dabei hat, zeigt sich erst, wenn er es zieht.
func _nimm_in_die_hand(nummer: int) -> void:
	var w: Waffenregel = spieler.waffen
	if not w.traegt.has(nummer):
		w.traegt.append(nummer)
		w.magazine.append(0)
		w.vorraete.append(0)
		w.pausen.append(0.0)
		ansicht.ruest_aus(w.traegt, w.platz)
	w.platz = w.traegt.find(nummer)


func schwung() -> float:
	return _schwung
