class_name BereichAnzeige
extends Einstellungsbereich
## Fadenkreuz mit Vorschau, Größe der Anzeigen, Schadenszahlen und Hinweise. Nach src/ui/anzeige.js.

const VORSCHAU: Vector2 = Vector2(250, 170)
## So weit steht das Kreuz in der Vorschau auseinander.
const VORSCHAU_ABSTAND: float = 6.0

var _wahl: Dictionary[StringName, Dictionary] = {}
var _tipps: Button


func _init() -> void:
	super()
	var kopf: HBoxContainer = HBoxContainer.new()
	kopf.add_theme_constant_override(&"separation", 22)
	kopf.add_child(_baue_vorschau())
	var rechts: VBoxContainer = VBoxContainer.new()
	rechts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rechts.add_theme_constant_override(&"separation", 12)
	var titel: Label = Label.new()
	titel.text = "Fadenkreuz"
	titel.add_theme_font_override(&"font", Anzeigestil.FETT)
	titel.add_theme_font_size_override(&"font_size", 24)
	rechts.add_child(titel)
	rechts.add_child(_baue_formen())
	rechts.add_child(_baue_farben())
	kopf.add_child(rechts)
	add_child(kopf)
	_regler(&"kreuz_laenge", "Länge der Striche", "", 2, 16, 1, ganz)
	_regler(&"kreuz_dicke", "Dicke", "", 1, 4, 1, ganz)
	_regler(&"kreuz_abstand", "Abstand zur Mitte", "", -4, 12, 1, ganz)
	_schalter(&"kreuz_dynamisch", "Bewegt sich mit", "Das Fadenkreuz geht beim Laufen und je nach Waffe auseinander und zeigt so die Streuung.")
	_schalter(&"kreuz_kontur", "Dunkler Rand", "Bleibt auch vor hellem Himmel gut zu sehen.")
	_zwischentitel("Im Spiel")
	_regler(&"anzeigegroesse", "Größe der Anzeigen", "Leben, Munition, Minikarte und Meldungen", 80, 130, 5, func(wert: float) -> String: return "%d %%" % roundi(wert))
	_schalter(&"schadenszahlen", "Schadenszahlen", "Zeigt bei jedem Treffer, wie viel Schaden er gemacht hat.")
	_schalter(&"magazinhinweis", "Hinweis bei fast leerem Magazin", "Erinnert unter dem Fadenkreuz ans Nachladen.")
	_schalter(&"tastenhinweise", "Tastenhinweise", "Kurze Tipps, bis du die Taste einmal benutzt hast.")
	var knoepfe: HBoxContainer = HBoxContainer.new()
	knoepfe.add_theme_constant_override(&"separation", 12)
	_tipps = _knopf("", _zeige_tipps_neu)
	knoepfe.add_child(_tipps)
	knoepfe.add_child(_knopf("Standard wiederherstellen", _setze_zurueck))
	add_child(knoepfe)
	_auffrischen.append(func() -> void:
		_tipps.text = "Tipps wieder von vorn zeigen"
		_markiere())


func _setze_zurueck() -> void:
	for einstellung: StringName in Einstellungen.ANZEIGE_VORGABE:
		Einstellungen.setze(einstellung, Einstellungen.ANZEIGE_VORGABE[einstellung])
	oeffne()


func _zeige_tipps_neu() -> void:
	Einstellungen.setze(&"tastenhinweise", true)
	Tastenhinweise.beginne_neu()
	oeffne()
	_tipps.text = "Tipps erscheinen wieder"


## Halb helles Gelände, halb dunkel, damit man das Kreuz vor beidem sieht
func _baue_vorschau() -> Control:
	var bild: Control = Control.new()
	bild.custom_minimum_size = VORSCHAU
	bild.clip_contents = true
	for flaeche: Array in [[Color("7d93a3"), Rect2(0, 0, 1, 0.44)], [Color("8d8a6c"), Rect2(0, 0.44, 1, 0.14)], [Color("3c4333"), Rect2(0, 0.58, 1, 0.42)], [Color(0.043, 0.098, 0.125, 0.65), Rect2(0.5, 0, 0.5, 1)]]:
		var teil: ColorRect = ColorRect.new()
		teil.color = flaeche[0]
		teil.position = VORSCHAU * (flaeche[1] as Rect2).position
		teil.size = VORSCHAU * (flaeche[1] as Rect2).size
		bild.add_child(teil)
	var kreuz: Fadenkreuz = Fadenkreuz.new()
	kreuz.abstand = VORSCHAU_ABSTAND
	kreuz.size = VORSCHAU
	bild.add_child(kreuz)
	return bild


func _baue_formen() -> Control:
	var gitter: GridContainer = GridContainer.new()
	gitter.columns = 2
	gitter.add_theme_constant_override(&"h_separation", 6)
	gitter.add_theme_constant_override(&"v_separation", 6)
	for form: String in Einstellungen.FORMEN:
		var knopf: Button = _baue_wahl(&"kreuz_form", form)
		knopf.text = Einstellungen.FORMEN[form]
		knopf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gitter.add_child(knopf)
	return gitter


func _baue_farben() -> Control:
	var reihe: HBoxContainer = HBoxContainer.new()
	reihe.add_theme_constant_override(&"separation", 10)
	for farbe: String in Einstellungen.FARBEN:
		var knopf: Button = _baue_wahl(&"kreuz_farbe", farbe)
		knopf.tooltip_text = Einstellungen.FARBEN[farbe]
		knopf.accessibility_name = Einstellungen.FARBEN[farbe]
		knopf.custom_minimum_size = Vector2(46, 32)
		for zustand: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			var kasten: StyleBoxFlat = Anzeigestil.kasten(Color(farbe), 4)
			if zustand.ends_with("pressed"):
				kasten.set_border_width_all(3)
				kasten.border_color = Anzeigestil.WEISS
				kasten.set_expand_margin_all(4)
			knopf.add_theme_stylebox_override(zustand, kasten)
		reihe.add_child(knopf)
	return reihe


func _baue_wahl(einstellung: StringName, wert: String) -> Button:
	var knopf: Button = Button.new()
	knopf.theme_type_variation = &"Kachel"
	knopf.toggle_mode = true
	knopf.pressed.connect(func() -> void:
		Einstellungen.setze(einstellung, wert)
		_markiere())
	_wahl.get_or_add(einstellung, {})[wert] = knopf
	return knopf


func _markiere() -> void:
	for einstellung: StringName in _wahl:
		for wert: String in _wahl[einstellung]:
			var an: bool = Einstellungen.lies(einstellung) == wert
			var knopf: Button = _wahl[einstellung][wert]
			knopf.set_pressed_no_signal(an)
			if einstellung == &"kreuz_farbe":
				knopf.modulate.a = 1.0 if an else 0.55
