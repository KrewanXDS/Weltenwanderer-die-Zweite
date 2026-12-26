class_name Pause
extends CanvasLayer
## Pausenmenü mit den Einstellungen. Das Spiel läuft auf dem Server weiter.

signal geschlossen
## Zurück ins Lager
signal verlassen
## Für alle, nur vom Anführer
signal runde_beenden
signal will_in_den_shop


func _ready() -> void:
	hide()
	(%Shop as Button).pressed.connect(func() -> void: will_in_den_shop.emit())
	(%Weiter as Button).pressed.connect(schliesse)
	(%Verlassen as Button).pressed.connect(func() -> void:
		(%Seite as Einstellungsseite).schliesse()
		verlassen.emit())
	(%FuerAlle as Button).pressed.connect(func() -> void: runde_beenden.emit())
	(%Beenden as Button).pressed.connect(func() -> void: get_tree().quit())


func oeffne(bereich: Einstellungsseite.Bereich = Einstellungsseite.Bereich.GRAFIK) -> void:
	var einladung: PackedStringArray = Sitzung.einladung()
	(%Einladung as Label).visible = not einladung.is_empty()
	(%Einladung as Label).text = "Freunde treten bei mit\n" + "\n".join(einladung)
	(%FuerAlle as Button).visible = Sitzung.fuehrt_an() and not Sitzung.ist_allein
	show()
	(%Seite as Einstellungsseite).zeige(bereich)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(%Weiter as Button).grab_focus()


func schliesse() -> void:
	(%Seite as Einstellungsseite).schliesse()
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	geschlossen.emit()


## F1, F3, F4 und F7 springen in ihren Bereich. Noch einmal dieselbe Taste schließt.
func springe(bereich: Einstellungsseite.Bereich) -> void:
	if not visible:
		oeffne(bereich)
	elif (%Seite as Einstellungsseite).aktiv == bereich:
		schliesse()
	else:
		(%Seite as Einstellungsseite).zeige(bereich)
