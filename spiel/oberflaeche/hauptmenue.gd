class_name Hauptmenue
extends Control
## Einfaches Menü: allein oder mit Freunden spielen. Die Verbindung selbst hält die Sitzung.

const RUNDE: String = "res://runde/runde.tscn"
## Tritt gleich nach dem Start bei: --verbinde=Adresse[:Port]
const ARG_VERBINDE: String = "--verbinde"
const FEHLERFARBE: Color = Color(1.0, 0.55, 0.42)

static var _argument_benutzt: bool = false

@onready var _start: Control = %Startseite
@onready var _freunde: Control = %Freunde
@onready var _name: LineEdit = %Name
@onready var _adresse: LineEdit = %Adresse
@onready var _port: SpinBox = %Port
@onready var _meldung: Label = %Meldung
@onready var _abbrechen: Button = %Abbrechen


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(%VersionText as Label).text = "Version " + Version.aktuell()
	_name.text = Einstellungen.spielername
	_name.max_length = Teilnehmer.NAME_LAENGE
	_adresse.text = Einstellungen.letzte_adresse
	_port.value = Einstellungen.port
	_baue_adressen()
	(%Allein as Button).pressed.connect(func() -> void: _beginne("Die Runde startet …", Sitzung.spiele_allein))
	(%MitFreunden as Button).pressed.connect(_zeige.bind(true))
	(%Zurueck as Button).pressed.connect(_zeige.bind(false))
	(%Beenden as Button).pressed.connect(func() -> void: get_tree().quit())
	(%Eroeffnen as Button).pressed.connect(_eroeffne)
	(%Beitreten as Button).pressed.connect(_tritt_bei)
	_adresse.text_submitted.connect(func(_text: String) -> void: _tritt_bei())
	_port.value_changed.connect(func(_wert: float) -> void: _baue_adressen())
	_abbrechen.pressed.connect(_brich_ab)
	Sitzung.bereit.connect(_oeffne_runde)
	Sitzung.gescheitert.connect(_melde_fehler)
	_zeige(false)
	_sperre(false)
	var ziel: String = Startargumente.wert(ARG_VERBINDE)
	if not ziel.is_empty() and not _argument_benutzt:
		_argument_benutzt = true
		_zeige(true)
		_adresse.text = ziel
		_tritt_bei.call_deferred()


func _unhandled_input(ereignis: InputEvent) -> void:
	if ereignis.is_action_pressed(&"ui_cancel"):
		if Sitzung.zustand == Sitzung.Zustand.SUCHT:
			_brich_ab()
		else:
			_zeige(false)


func _zeige(freunde: bool) -> void:
	_start.visible = not freunde
	_freunde.visible = freunde
	_meldung.text = ""
	if not freunde:
		(%Allein as Button).grab_focus()
	elif _name.text.is_empty():
		_name.grab_focus()
	else:
		(%Eroeffnen as Button).grab_focus()


func _eroeffne() -> void:
	_beginne("Die Runde startet …", Sitzung.eroeffne.bind(int(_port.value)))


func _tritt_bei() -> void:
	var ziel: String = _adresse.text.strip_edges()
	if ziel.is_empty():
		_melde_fehler("Bitte zuerst die Adresse eintragen, die dir dein Freund geschickt hat.")
		_adresse.grab_focus()
		return
	_beginne("Suche die Runde …", Sitzung.tritt_bei.bind(ziel))


func _beginne(text: String, was: Callable) -> void:
	Einstellungen.spielername = _name.text.strip_edges()
	Einstellungen.letzte_adresse = _adresse.text.strip_edges()
	Einstellungen.port = int(_port.value)
	Einstellungen.speichere()
	_sperre(true)
	_meldung.modulate = Color.WHITE
	_meldung.text = text
	was.call()


func _brich_ab() -> void:
	Sitzung.beende()
	_sperre(false)
	_meldung.text = ""


func _melde_fehler(grund: String) -> void:
	_sperre(false)
	_meldung.modulate = FEHLERFARBE
	_meldung.text = grund


func _sperre(an: bool) -> void:
	_abbrechen.visible = an
	for knopf: Button in [%Allein, %MitFreunden, %Eroeffnen, %Beitreten, %Zurueck]:
		knopf.disabled = an


func _oeffne_runde() -> void:
	_meldung.text = "Lade Karte …"
	_abbrechen.hide()
	# Ein Bild abwarten, sonst ist die Meldung während des Ladens nicht zu sehen
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(RUNDE)


## Die eigenen Adressen, jede mit einem Knopf zum Kopieren.
func _baue_adressen() -> void:
	var liste: GridContainer = %Adressen
	for kind: Node in liste.get_children():
		kind.queue_free()
	var adressen: Array = Sitzung.eigene_adressen()
	(%KeineAdresse as Label).visible = adressen.is_empty()
	for eintrag: Array in adressen:
		var text: String = Sitzung.mit_port(eintrag[1], int(_port.value))
		var art: Label = Label.new()
		art.text = eintrag[0]
		art.modulate.a = 0.7
		var adresse: Label = Label.new()
		adresse.text = text
		adresse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var knopf: Button = Button.new()
		knopf.text = "Kopieren"
		knopf.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(text)
			knopf.text = "Kopiert")
		liste.add_child(art)
		liste.add_child(adresse)
		liste.add_child(knopf)
