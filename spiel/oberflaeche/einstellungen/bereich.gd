class_name Einstellungsbereich
extends VBoxContainer
## Ein Bereich der Einstellungen, zum Beispiel Ton. Baut seine Zeilen aus Reglern, Schaltern und Knöpfen.
## Alles wirkt sofort. Gespeichert wird beim Schließen des Fensters darum herum.

const HINWEISFARBE: Color = Color(0.64, 0.72, 0.72)
const REGLERBREITE: float = 300.0
const WERTBREITE: float = 92.0

## Bringen Regler und Schalter auf den gültigen Wert, etwa nach dem Zurücksetzen.
var _auffrischen: Array[Callable] = []


func _init() -> void:
	add_theme_constant_override(&"separation", 10)


## Jedes Mal, wenn der Bereich erscheint
func oeffne() -> void:
	for zeige: Callable in _auffrischen:
		zeige.call()


## Wenn er verschwindet
func schliesse() -> void:
	pass


func _zwischentitel(text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override(&"font", Anzeigestil.FETT)
	l.add_theme_font_size_override(&"font_size", 24)
	var abstand: MarginContainer = MarginContainer.new()
	abstand.add_theme_constant_override(&"margin_top", 12)
	abstand.add_child(l)
	add_child(abstand)


## Links Name und Hinweis, rechts Platz für das Bedienteil
func _zeile(titel: String, hinweis: String = "") -> HBoxContainer:
	var zeile: HBoxContainer = HBoxContainer.new()
	zeile.add_theme_constant_override(&"separation", 18)
	var text: VBoxContainer = VBoxContainer.new()
	text.add_theme_constant_override(&"separation", -2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_feld: Label = Label.new()
	name_feld.text = titel
	text.add_child(name_feld)
	if not hinweis.is_empty():
		var klein: Label = Label.new()
		klein.text = hinweis
		klein.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		klein.add_theme_font_size_override(&"font_size", 17)
		klein.add_theme_color_override(&"font_color", HINWEISFARBE)
		text.add_child(klein)
	zeile.add_child(text)
	add_child(zeile)
	return zeile


## zeige wandelt den Wert in Text, zum Beispiel "80 %". danach läuft nach jeder Änderung.
func _regler(einstellung: StringName, titel: String, hinweis: String, von: float, bis: float, schritt: float, zeige: Callable, danach: Callable = Callable()) -> void:
	var zeile: HBoxContainer = _zeile(titel, hinweis)
	var zahl: Label = Label.new()
	zahl.custom_minimum_size.x = WERTBREITE
	zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var regler: HSlider = _schieber(einstellung, titel, von, bis, schritt)
	regler.value_changed.connect(func(wert: float) -> void:
		Einstellungen.setze(einstellung, wert)
		zahl.text = zeige.call(wert)
		if danach.is_valid():
			danach.call())
	zeile.add_child(regler)
	zeile.add_child(zahl)
	_auffrischen.append(func() -> void:
		regler.set_value_no_signal(Einstellungen.lies(einstellung))
		zahl.text = zeige.call(regler.value))


## Regler für den groben Wert, daneben ein Feld für den genauen
func _feinregler(einstellung: StringName, titel: String, hinweis: String, danach: Callable) -> void:
	var zeile: HBoxContainer = _zeile(titel, hinweis)
	var regler: HSlider = _schieber(einstellung, titel, 0.05, 3.0, 0.01)
	var feld: LineEdit = _zahlenfeld(einstellung, titel, func(wert: float) -> String: return ("%.2f" % wert).replace(".", ","), func() -> void:
		regler.set_value_no_signal(Einstellungen.lies(einstellung))
		danach.call())
	regler.value_changed.connect(func(wert: float) -> void:
		Einstellungen.setze(einstellung, wert)
		feld.text = ("%.2f" % wert).replace(".", ",")
		danach.call())
	zeile.add_child(regler)
	zeile.add_child(feld)
	_auffrischen.append(func() -> void: regler.set_value_no_signal(Einstellungen.lies(einstellung)))


func _schieber(einstellung: StringName, titel: String, von: float, bis: float, schritt: float) -> HSlider:
	var regler: HSlider = HSlider.new()
	regler.name = str(einstellung)
	regler.min_value = von
	regler.max_value = bis
	regler.step = schritt
	regler.custom_minimum_size = Vector2(REGLERBREITE, 24)
	regler.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	regler.scrollable = false
	regler.accessibility_name = titel
	return regler


## Unsinn wird übergangen, beim Verlassen steht wieder der gültige Wert da.
func _zahlenfeld(einstellung: StringName, titel: String, zeige: Callable, danach: Callable) -> LineEdit:
	var feld: LineEdit = LineEdit.new()
	feld.name = "%s_genau" % einstellung
	feld.custom_minimum_size.x = WERTBREITE
	feld.max_length = 5
	feld.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	feld.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	feld.accessibility_name = titel + ", genauer Wert"
	var frische_auf: Callable = func() -> void: feld.text = zeige.call(Einstellungen.lies(einstellung))
	feld.text_changed.connect(func(text: String) -> void:
		var wert: float = text.replace(",", ".").to_float()
		if wert > 0.0:
			var grenze: Vector2 = Einstellungen.GRENZEN[einstellung]
			Einstellungen.setze(einstellung, clampf(wert, grenze.x, grenze.y))
			danach.call())
	feld.text_submitted.connect(func(_text: String) -> void: feld.release_focus())
	feld.focus_exited.connect(frische_auf)
	_auffrischen.append(frische_auf)
	return feld


func _schalter(einstellung: StringName, titel: String, hinweis: String = "") -> void:
	var schalter: CheckButton = CheckButton.new()
	schalter.name = str(einstellung)
	schalter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	schalter.accessibility_name = titel
	schalter.toggled.connect(func(an: bool) -> void: Einstellungen.setze(einstellung, an))
	_zeile(titel, hinweis).add_child(schalter)
	_auffrischen.append(func() -> void: schalter.set_pressed_no_signal(Einstellungen.lies(einstellung)))


func _knopf(text: String, tut: Callable) -> Button:
	var knopf: Button = Button.new()
	knopf.text = text
	knopf.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	knopf.pressed.connect(tut)
	return knopf


static func prozent(wert: float) -> String:
	return "%d %%" % roundi(wert * 100.0)


static func ganz(wert: float) -> String:
	return str(roundi(wert)).replace("-", "−")
