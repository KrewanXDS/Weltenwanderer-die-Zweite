extends Node
## Musik wie im alten Weltenwanderer (Autoload "Musik", Vorlage src/game/musik.js): im Lager, beim Gang durch
## das Portal, in den letzten 30 Sekunden und am Ende einer Runde. Dazwischen bleibt es still, damit man Schritte hört.
## Ein Bett läuft durch, darüber spielt höchstens ein kurzes Stück.

const ORDNER: String = "res://assets/musik/"
const BUS: StringName = &"Musik"
const LAUT: Dictionary[StringName, float] = {
	&"titel": 1.0, &"menue": 0.8, &"portal": 0.8, &"welt": 0.75, &"finale": 0.7, &"sieg": 0.9, &"niederlage": 0.9
}
## Das alte Spiel dämpft alles noch einmal vor dem Ausgang, dort ist die Musik damit abgestimmt.
const AUSGANG: float = 0.62
## So lang ist das Finale, sein Schlussakkord sitzt auf der letzten Sekunde der Runde.
const FINALE: float = 30.0
## Das Logo erscheint 3,2 s nach Beginn der Titelmelodie, danach beginnt die Menümusik.
const LOGO: float = 3.2
const MENUE_AB: float = 5.6
const STILL: float = 0.0001

var bett: StringName = &""
var stich: StringName = &""

var _bett: AudioStreamPlayer
var _stich: AudioStreamPlayer
var _menue_ab_ms: int = 0
var _phase: Spielserver.Phase = Spielserver.Phase.LAGER


func _ready() -> void:
	if Startargumente.hat(Spielserver.ARG_SERVER):
		set_process(false)
		return
	Sitzung.raum_geaendert.connect(_merke_raum)


func _process(_dt: float) -> void:
	var szene: Node = get_tree().current_scene
	var runde: Runde = szene as Runde
	var im_lager: bool = szene is Hauptmenue and not (szene as Hauptmenue).geht and Time.get_ticks_msec() >= _menue_ab_ms and not _ist_versteckt()
	var neu: StringName = bett_fuer(im_lager, runde != null and runde.laeuft and Sitzung.phase() == Spielserver.Phase.RUNDE, Sitzung.restzeit())
	if neu != bett:
		_wechsle_bett(neu)


static func bett_fuer(im_lager: bool, runde_laeuft: bool, rest: float) -> StringName:
	if im_lager:
		return &"menue"
	return &"finale" if runde_laeuft and rest > 0.0 and rest <= FINALE else &""


## Bis dahin schweigt die Menümusik.
func warte_auf_titel() -> void:
	_menue_ab_ms = Time.get_ticks_msec() + 60000


func titel() -> void:
	_menue_ab_ms = Time.get_ticks_msec() + roundi(MENUE_AB * 1000.0)
	_spiele(&"titel", LAUT.titel)


func ueberspringe_titel() -> void:
	_menue_ab_ms = 0
	if stich == &"titel":
		_blende_aus(_stich, 0.6)
		stich = &""


## Alle gehen durch das Portal. Der Höhepunkt nach 3,2 s trifft auf das Bild der Karte.
func portal() -> void:
	_spiele(&"portal", LAUT.portal)


## Ein eigenes Stück für die Karte, wenn es eines gibt
func ankunft(karte: String) -> void:
	if ResourceLoader.exists("%swelt_%s.ogg" % [ORDNER, karte]):
		_spiele(StringName("welt_" + karte), LAUT.welt)


func _merke_raum() -> void:
	var vorher: Spielserver.Phase = _phase
	_phase = Sitzung.phase()
	var runde: Runde = get_tree().current_scene as Runde
	if _phase != Spielserver.Phase.ENDE or vorher == _phase or runde == null or not runde.laeuft or Sitzung.raum.sieger == 0:
		return
	var name_stueck: StringName = &"sieg" if Sitzung.raum.sieger == Sitzung.nr else &"niederlage"
	_spiele(name_stueck, LAUT[name_stueck])


func _wechsle_bett(neu: StringName) -> void:
	if _bett != null:
		_blende_aus(_bett, 1.5 if bett == &"menue" else 0.5)
	_bett = null
	bett = neu
	if neu == &"":
		return
	_bett = _starte(neu, STILL, maxf(0.0, FINALE - Sitzung.restzeit()) if neu == &"finale" else 0.0)
	(_bett.stream as AudioStreamOggVorbis).loop = neu == &"menue"
	create_tween().tween_property(_bett, "volume_linear", LAUT[neu] * AUSGANG, 0.3 if neu == &"finale" else 2.0)


func _spiele(name_stueck: StringName, laut: float) -> void:
	if is_instance_valid(_stich):
		_blende_aus(_stich, 0.5)
	stich = name_stueck
	_stich = _starte(name_stueck, laut * AUSGANG)
	_stich.finished.connect(func() -> void:
		if stich == name_stueck:
			stich = &"")


func _starte(name_stueck: StringName, laut: float, ab: float = 0.0) -> AudioStreamPlayer:
	var spieler: AudioStreamPlayer = AudioStreamPlayer.new()
	spieler.stream = load("%s%s.ogg" % [ORDNER, name_stueck])
	spieler.bus = BUS
	spieler.volume_linear = laut
	spieler.finished.connect(spieler.queue_free)
	add_child(spieler)
	spieler.play(ab)
	return spieler


func _blende_aus(spieler: AudioStreamPlayer, dauer: float) -> void:
	if not is_instance_valid(spieler):
		return
	var weg: Tween = spieler.create_tween()
	weg.tween_property(spieler, "volume_linear", 0.0, dauer)
	weg.tween_callback(spieler.queue_free)


func _ist_versteckt() -> bool:
	return DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED
