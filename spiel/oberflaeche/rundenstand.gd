class_name Rundenstand
extends VBoxContainer
## Oben in der Mitte: links die eigenen Punkte, rechts die des Gegners, dazwischen Uhr und Spielart.
## Ohne Teams steht rechts der Beste der anderen, darunter der eigene Platz.

const WARNUNG_AB: float = 30.0

var _zahlen: Array[Label] = []
var _balken: Array[ProgressBar] = []
var _uhr: Label = Anzeigestil.wort("", 28)
var _name: Label = Anzeigestil.wort("")
var _lage: Label = Anzeigestil.wort("")


func _ready() -> void:
	add_theme_constant_override(&"separation", 0)
	var hinten: PanelContainer = PanelContainer.new()
	hinten.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hinten.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hinten.add_theme_stylebox_override(&"panel", _verlauf())
	add_child(hinten)
	var reihe: BoxContainer = Anzeigestil.reihe(20)
	hinten.add_child(reihe)
	reihe.add_child(_baue_seite(true))
	var mitte: BoxContainer = Anzeigestil.reihe(-6, true)
	mitte.custom_minimum_size.x = 130
	for l: Label in [_uhr, _name]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mitte.add_child(l)
	_name.modulate = Anzeigestil.LEISE
	reihe.add_child(mitte)
	reihe.add_child(_baue_seite(false))
	_lage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lage)


func zeige_uhr(rest: float) -> void:
	_uhr.text = Anzeige.zeit(rest)
	_uhr.modulate = Anzeigestil.LEER if rest < WARNUNG_AB else Color.WHITE


func zeige_stand(art: Spielart, leute: Array, ich: int, team_punkte: Array) -> void:
	_name.text = art.anzeigename
	var stand: Array = team_punkte if art.teams > 0 else einzelstand(leute, ich)
	for i: int in 2:
		_zahlen[i].text = str(stand[i])
		_balken[i].visible = art.abschuesse > 0
		_balken[i].value = float(stand[i]) / maxi(1, art.abschuesse)
	_lage.visible = art.teams == 0
	if _lage.visible:
		_lage.text = lage(leute, ich)


## Eigene Abschüsse und die des Besten unter den anderen
static func einzelstand(leute: Array, ich: int) -> Array:
	var stand: Array = [0, 0]
	for t: Array in _drinnen(leute):
		var i: int = 0 if t[Teilnehmer.Spalte.NR] == ich else 1
		stand[i] = maxi(stand[i], t[Teilnehmer.Spalte.ABSCHUESSE])
	return stand


## "Platz 2 von 5     Spitze: Kai". Wer selbst vorn liegt, liest den Verfolger.
static func lage(leute: Array, ich: int) -> String:
	var liste: Array = _drinnen(leute)
	liste.sort_custom(Spielart.vor)
	var eigene: Array = liste.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.NR] == ich)
	var andere: Array = liste.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.NR] != ich)
	if eigene.is_empty() or andere.is_empty():
		return ""
	# Gleichstand ist derselbe Platz
	var platz: int = 1 + andere.filter(func(t: Array) -> bool: return Spielart.vor(t, eigene[0])).size()
	return "Platz %d von %d     %s: %s" % [platz, liste.size(), "Verfolger" if platz == 1 else "Spitze", andere[0][Teilnehmer.Spalte.NAME]]


static func _drinnen(leute: Array) -> Array:
	return leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.DRIN])


func _baue_seite(eigene: bool) -> Control:
	var seite: BoxContainer = Anzeigestil.reihe(14)
	var zahl: Label = Anzeigestil.wort("0", Anzeigestil.MITTE, true)
	zahl.modulate = Anzeigestil.teamfarbe(eigene)
	zahl.custom_minimum_size.x = 66
	zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if eigene else HORIZONTAL_ALIGNMENT_LEFT
	var balken: ProgressBar = Anzeigestil.balken(Vector2(110, 6))
	balken.modulate = zahl.modulate
	if not eigene:
		balken.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	for teil: Control in ([zahl, balken] if eigene else [balken, zahl]):
		seite.add_child(teil)
	_zahlen.append(zahl)
	_balken.append(balken)
	return seite


## Dunkler Streifen, der zu den Seiten ausläuft
static func _verlauf() -> StyleBoxTexture:
	var farben: Gradient = Gradient.new()
	farben.offsets = PackedFloat32Array([0.0, 0.18, 0.82, 1.0])
	var klar: Color = Color(Anzeigestil.FLAECHE, 0.0)
	farben.colors = PackedColorArray([klar, Anzeigestil.FLAECHE, Anzeigestil.FLAECHE, klar])
	var textur: GradientTexture2D = GradientTexture2D.new()
	textur.gradient = farben
	textur.height = 4
	var kasten: StyleBoxTexture = StyleBoxTexture.new()
	kasten.texture = textur
	kasten.content_margin_left = 48
	kasten.content_margin_right = 48
	kasten.content_margin_top = 2
	kasten.content_margin_bottom = 6
	return kasten
