extends Testfall
## Prüft, wie die Waffen in der eigenen Hand liegen und sich beim Schießen bewegen. Vorbild ist das alte Spiel.

const TAKT: float = 1.0 / 60.0
## Höchste Lage der Mündung im Dauerfeuer der AR-556, gemessen in hueftschuss.js des alten Spiels (rad)
const HOCH_ALT: float = 0.0342
const STEUERUNG: PackedScene = preload("res://spieler/steuerung.tscn")
const SPIELER: PackedScene = preload("res://spieler/spieler.tscn")

var _wer: Steuerung


## Eigener Spieler mit dieser Waffe in der Hand, ohne Runde und Server
func _nimm(kennung: StringName) -> void:
	_leere()
	_wer = STEUERUNG.instantiate()
	add_child(_wer)
	_wer.spieler = SPIELER.instantiate()
	add_child(_wer.spieler)
	_wer.spieler.waffen = Waffenregel.new([Waffenregel.nummer_von(kennung), 0])
	_wer.spieler.bewegung.zustand.am_boden = true
	_wer.ansicht.ruest_aus(_wer.spieler.waffen.traegt, 0)
	_laufe(1.0)


func _leere() -> void:
	if _wer != null:
		_wer.spieler.free()
		_wer.free()
		_wer = null


func _laufe(dauer: float) -> void:
	for i: int in roundi(dauer / TAKT):
		var waffen: Waffenregel = _wer.spieler.waffen
		_wer.sicht.bild(TAKT, _wer.spieler.bewegung.zustand, waffen.zielt, waffen.waffe().zoom, 72.0, false)
		_wer.ansicht.bild(TAKT, _wer, 0.0)


func _traeger() -> Transform3D:
	return (_wer.ansicht.get_node("Traeger") as Node3D).transform


func _schusswaffen() -> Array[StringName]:
	var liste: Array[StringName] = []
	for w: Waffendaten in Waffenregel.WAFFEN:
		if not w.ist_nahkampf():
			liste.append(w.kennung)
	return liste


func test_jede_waffe_hebt_sich_und_kommt_zur_ruhe() -> void:
	for kennung: StringName in _schusswaffen():
		var art: Bauart = Bauart.von(kennung)
		var h: Hueftschuss = Hueftschuss.new()
		h.schiesse(art, 0.5)
		var hoch: float = 0.0
		for i: int in 30:
			h.schritt(TAKT, art, false)
			hoch = maxf(hoch, h.dreh.x)
		pruefe(h.anschlag > 0.8, "%s geht in den Anschlag: %f" % [kennung, h.anschlag])
		pruefe(hoch > 0.003, "%s: Die Mündung steigt: %f" % [kennung, hoch])
		for i: int in 240:
			h.schritt(TAKT, art, false)
		pruefe(h.dreh.length() < 0.002 and h.ort.length() < 0.002, "%s kommt zur Ruhe: %s %s" % [kennung, h.dreh, h.ort])


func test_dauerfeuer_der_ar_bleibt_unter_kontrolle() -> void:
	var art: Bauart = Bauart.von(&"grenzer")
	var h: Hueftschuss = Hueftschuss.new()
	var hoch: float = 0.0
	for i: int in 240:
		if i % 8 == 0:
			h.schiesse(art, 0.5)
		h.schritt(TAKT, art, false)
		if i > 120:
			hoch = maxf(hoch, h.dreh.x)
		pruefe(absf(h.dreh.y) < 0.12 and absf(h.ort.z) < 0.08, "wandert nicht davon: %s %s" % [h.dreh, h.ort])
	pruefe(absf(hoch - HOCH_ALT) < 0.004, "Mündung im Dauerfeuer %f statt %f" % [hoch, HOCH_ALT])


func test_nachladen_loest_den_anschlag() -> void:
	var art: Bauart = Bauart.von(&"donnerhahn")
	var h: Hueftschuss = Hueftschuss.new()
	h.schiesse(art, 0.5)
	for i: int in 10:
		h.schritt(TAKT, art, false)
	for i: int in 60:
		h.schritt(TAKT, art, true)
	pruefe(h.anschlag < 0.01, "sofort zurück: %f" % h.anschlag)


func test_im_visier_bleibt_die_waffe_auf_der_blickachse() -> void:
	for kennung: StringName in [&"grenzer", &"stechling", &"donnerhahn"]:
		_nimm(kennung)
		_wer.spieler.waffen.zielt = true
		_laufe(1.0)
		var visier: Vector3 = _wer.ansicht._marke(&"visier")
		for i: int in 5:
			_wer.ansicht.schiesse(1.0)
			for j: int in 8:
				_laufe(TAKT)
				var p: Vector3 = _traeger() * visier
				pruefe(Vector2(p.x, p.y).length() < 0.002, "%s: Visier %s neben der Achse" % [kennung, p])
	_leere()


func test_schuss_aus_dem_lauf_kommt_nach_vorn() -> void:
	_nimm(&"grenzer")
	var z: Bewegungszustand = _wer.spieler.bewegung.zustand
	z.sprintet = true
	z.anlauf = 7.6
	_laufe(1.0)
	pruefe(_traeger().basis.get_euler().y > 0.6, "Im Sprint quer vor dem Körper")
	_wer.ansicht.schiesse(0.0)
	_laufe(TAKT * 2)
	pruefe(_traeger().basis.get_euler().y < 0.35, "Beim Schuss zeigt sie nach vorn: %f" % _traeger().basis.get_euler().y)
	_leere()


func test_unterarme_bleiben_an_den_haenden() -> void:
	for kennung: StringName in [&"stechling", &"donnerhahn"]:
		_nimm(kennung)
		var m: Waffenmodell = _wer.ansicht._stuecke[0]
		pruefe(m.aermel.size() == 2, "%s hat zwei lose Ärmel" % kennung)
		for zielt: bool in [false, true]:
			_wer.spieler.waffen.zielt = zielt
			_laufe(0.6)
			_wer.ansicht.schiesse(1.0 if zielt else 0.0)
			for i: int in 20:
				_laufe(TAKT)
				for seite: StringName in m.aermel:
					var gelenk: Vector3 = m.marke("gelenk_" + seite)
					var hand: Node3D = m.rechts if seite == &"rechts" else m.links
					pruefe((m.aermel[seite].transform * gelenk).distance_to(hand.transform * gelenk) < 0.001, "%s: Ärmel %s sitzt am Handgelenk" % [kennung, seite])
					var ellbogen: Vector3 = _traeger() * (m.aermel[seite].transform * m.marke("ellbogen_" + seite))
					pruefe(ellbogen.y < -0.35, "%s: Ellbogen %s bleibt unten: %s" % [kennung, seite, ellbogen])
	_leere()
