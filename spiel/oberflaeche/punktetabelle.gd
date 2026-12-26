class_name Punktetabelle
extends VBoxContainer
## Alle Teilnehmer der Runde. Mit Teams steht das eigene links und das andere rechts, ohne Teams eine Liste,
## ab elf Leuten in zwei Spalten.

const EINE_SPALTE: int = 10
const BREITE_NAME: int = 210
const SPALTEN: Array[String] = ["Abschüsse", "Tode", "Ping"]
const BREITEN: Array[int] = [92, 60, 74]

var _gezeigt: Array = []


func _ready() -> void:
	add_theme_constant_override(&"separation", 18)


## Baut nur neu, wenn sich etwas geändert hat. Der Server schickt die Liste jede Sekunde.
func fuelle() -> void:
	var art: Spielart = Sitzung.spielart()
	if art == null:
		return
	var karte: Kartenliste.Eintrag = Kartenliste.finde(Sitzung.raum.get("karte", ""))
	var bloecke: Array = teile_auf(Sitzung.leute, Sitzung.team() if art.teams > 0 else 0)
	var neu: Array = [art.kennung, karte.id if karte != null else "", Anzeige.punkte(), bloecke]
	if neu == _gezeigt:
		return
	_gezeigt = neu.duplicate(true)
	for kind: Node in get_children():
		kind.free()
	add_child(_baue_kopf(art, karte))
	var nebeneinander: BoxContainer = Anzeigestil.reihe(36)
	nebeneinander.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(nebeneinander)
	for i: int in bloecke.size():
		var titel: String = "" if art.teams == 0 else "Dein Team" if i == 0 else "Gegner"
		nebeneinander.add_child(_baue_block(bloecke[i], titel, Anzeige.punkte()[i], Anzeigestil.teamfarbe(i == 0)))


## Sortierte Zeilen je Block. eigenes = eigenes Team, 0 = ohne Teams
static func teile_auf(leute: Array, eigenes: int) -> Array:
	var drin: Array = leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.DRIN])
	drin.sort_custom(Spielart.vor)
	if eigenes > 0:
		return [
			drin.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.TEAM] == eigenes),
			drin.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.TEAM] != eigenes),
		]
	if drin.size() <= EINE_SPALTE:
		return [drin]
	var halb: int = ceili(drin.size() / 2.0)
	return [drin.slice(0, halb), drin.slice(halb)]


static func _baue_kopf(art: Spielart, karte: Kartenliste.Eintrag) -> Control:
	var kopf: BoxContainer = Anzeigestil.reihe(24)
	var name_art: Label = Label.new()
	name_art.text = art.anzeigename
	name_art.theme_type_variation = &"Ueberschrift"
	name_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(name_art)
	var rest: Label = Label.new()
	rest.theme_type_variation = &"Leise"
	rest.size_flags_vertical = Control.SIZE_SHRINK_END
	var teile: PackedStringArray = []
	if karte != null:
		teile.append(karte.anzeigename)
	if art.abschuesse > 0:
		teile.append("bis %d Abschüsse" % art.abschuesse)
	rest.text = ", ".join(teile)
	kopf.add_child(rest)
	return kopf


static func _baue_block(zeilen: Array, titel: String, punkte: int, farbe: Color) -> Control:
	var block: BoxContainer = Anzeigestil.reihe(2, true)
	if not titel.is_empty():
		var oben: BoxContainer = Anzeigestil.reihe(12)
		for text: String in [titel, str(punkte)]:
			var wort: Label = Label.new()
			wort.text = text
			wort.modulate = farbe
			wort.theme_type_variation = &"Ueberschrift" if text == titel else &"Zahl"
			oben.add_child(wort)
		(oben.get_child(0) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.add_child(oben)
	block.add_child(_baue_zeile(["Spieler"] + SPALTEN, Color(0.64, 0.72, 0.72), Color.TRANSPARENT))
	for t: Array in zeilen:
		var ich: bool = t[Teilnehmer.Spalte.NR] == Sitzung.nr
		var ping: String = "Bot" if t[Teilnehmer.Spalte.BOT] else "%d ms" % t[Teilnehmer.Spalte.LAUFZEIT]
		var werte: Array = [t[Teilnehmer.Spalte.NAME], str(t[Teilnehmer.Spalte.ABSCHUESSE]), str(t[Teilnehmer.Spalte.TODE]), ping]
		block.add_child(_baue_zeile(werte, Anzeige.EIGEN if ich else Anzeigestil.WEISS, Color(1, 1, 1, 0.13 if ich else 0.04)))
	return block


static func _baue_zeile(werte: Array, farbe: Color, grund: Color) -> Control:
	var zeile: PanelContainer = PanelContainer.new()
	zeile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zeile.add_theme_stylebox_override(&"panel", Anzeigestil.kasten(grund, 3, Vector2(10, 3)))
	var reihe: BoxContainer = Anzeigestil.reihe(8)
	zeile.add_child(reihe)
	for i: int in werte.size():
		var zelle: Label = Label.new()
		zelle.text = werte[i]
		zelle.modulate = farbe
		zelle.custom_minimum_size.x = BREITE_NAME if i == 0 else BREITEN[i - 1]
		zelle.clip_text = true
		zelle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if i > 0:
			zelle.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		reihe.add_child(zelle)
	return zeile
