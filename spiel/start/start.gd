extends Control
## Erste Szene des Spiels: sucht ein Update und öffnet danach das Hauptmenü. Mit --server wird daraus der Server.

const MENUE: String = "res://oberflaeche/hauptmenue.tscn"
const SERVER: String = "res://server/spielserver.tscn"
## Schreibt Version, Szene und Update-Ergebnis in eine Datei und beendet das Spiel. Nur für Tests.
const ARG_PROTOKOLL: String = "--startprotokoll"
const LESEZEIT_FEHLER: float = 3.0

@onready var _status: Label = %Status
@onready var _balken: ProgressBar = %Balken
@onready var _ueberspringen: Button = %Ueberspringen
@onready var _aktualisierer: Aktualisierer = %Aktualisierer


func _ready() -> void:
	(%VersionText as Label).text = "Version " + Version.aktuell()
	_balken.hide()
	_ueberspringen.hide()
	if Startargumente.hat("--server"):
		get_tree().change_scene_to_file.call_deferred(SERVER)
		return

	var bericht: String = "ohne Suche"
	if Aktualisierer.soll_suchen():
		Aktualisierer.raeume_auf()
		var ergebnis: Aktualisierer.Ergebnis = await _aktualisiere()
		if ergebnis == Aktualisierer.Ergebnis.NEUSTART:
			get_tree().quit()
			return
		bericht = "%s %s" % [Aktualisierer.Ergebnis.find_key(ergebnis), _aktualisierer.fehlertext]
	else:
		Aktualisierer.raeume_im_hintergrund_auf(get_tree())
	Einstellungen.lade()
	Einstellungen.wende_an()
	Tastenbelegung.lade()
	Bilanz.lade()
	Knopfklang.schalte_ein(get_tree())
	Titelkarte.faellig = Startargumente.wert(Hauptmenue.ARG_VERBINDE).is_empty()
	_status.text = ""
	await get_tree().process_frame
	_oeffne_menue(get_tree(), bericht)


func _aktualisiere() -> Aktualisierer.Ergebnis:
	_aktualisierer.meldung.connect(func(text: String) -> void: _status.text = text)
	_aktualisierer.fortschritt.connect(_zeige_fortschritt)
	_ueberspringen.pressed.connect(_aktualisierer.brich_ab)
	var ergebnis: Aktualisierer.Ergebnis = await _aktualisierer.fuehre_aus()
	_ueberspringen.hide()
	_balken.hide()
	if ergebnis == Aktualisierer.Ergebnis.FEHLER:
		_status.text = _aktualisierer.fehlertext + "\nDie vorhandene Version startet."
		await get_tree().create_timer(LESEZEIT_FEHLER).timeout
	return ergebnis


func _zeige_fortschritt(anteil: float) -> void:
	_balken.show()
	_ueberspringen.visible = anteil < 1.0
	_balken.value = anteil * 100.0


## Statisch, weil diese Szene beim Wechsel verschwindet und das Protokoll danach entsteht.
static func _oeffne_menue(baum: SceneTree, bericht: String) -> void:
	var fehler: Error = baum.change_scene_to_file(MENUE)
	if fehler != OK:
		push_error("Das Menü lässt sich nicht laden.")
		baum.quit(1)
		return
	var protokoll: String = Startargumente.wert(ARG_PROTOKOLL)
	if protokoll.is_empty():
		return
	await baum.scene_changed
	await baum.physics_frame
	var datei: FileAccess = FileAccess.open(protokoll, FileAccess.WRITE)
	datei.store_string("%s|%s|%s" % [Version.aktuell(), baum.current_scene.name, bericht.strip_edges()])
	datei.close()
	# Sonst endet das Spiel, bevor die alte Version ihre Datei freigibt.
	await Aktualisierer.raeume_im_hintergrund_auf(baum)
	baum.quit()
