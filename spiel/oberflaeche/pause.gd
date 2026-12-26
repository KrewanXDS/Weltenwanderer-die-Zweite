class_name Pause
extends CanvasLayer
## Pausenmenü mit den Einstellungen. Das Spiel läuft auf dem Server weiter.

signal geschlossen
## Zurück ins Lager
signal verlassen
## Für alle, nur vom Anführer
signal runde_beenden


func _ready() -> void:
	hide()
	(%Weiter as Button).pressed.connect(schliesse)
	(%Verlassen as Button).pressed.connect(func() -> void:
		Einstellungen.speichere()
		verlassen.emit())
	(%FuerAlle as Button).pressed.connect(func() -> void: runde_beenden.emit())
	(%Beenden as Button).pressed.connect(func() -> void: get_tree().quit())


func oeffne() -> void:
	var einladung: PackedStringArray = Sitzung.einladung()
	(%Einladung as Label).visible = not einladung.is_empty()
	(%Einladung as Label).text = "Freunde treten bei mit:  " + "   ".join(einladung)
	(%FuerAlle as Button).visible = Sitzung.fuehrt_an() and not Sitzung.ist_allein
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(%Weiter as Button).grab_focus()


func schliesse() -> void:
	Einstellungen.speichere()
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	geschlossen.emit()
