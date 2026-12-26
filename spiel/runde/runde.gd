class_name Runde
extends Node3D
## Eine laufende Runde beim Spieler. Setzt voraus, dass die Sitzung schon mit einem Server verbunden ist.
## Danach geht es zurück ins Lager, die Verbindung bleibt dabei bestehen.

## Für einen selbst ist hier Schluss. grund ist leer, wenn alles in Ordnung ist.
signal zu_ende(grund: String)

const SPIELER: PackedScene = preload("res://spieler/spieler.tscn")
const RUCK: float = 0.034
## In dieser Entfernung zeigt die Geräusch-Anzeige einen Schuss halb so kräftig.
const WEITE_SCHUSSZEICHEN: float = 60.0
## Leiser zeigt sie nichts.
const ZEICHEN_AB: float = 0.05
## Erst ab diesem Falltempo in m/s ist die Landung zu hören
const LANDUNG_AB: float = 3.0
## Weiter trägt eine Holztür nicht, beim Öffnen nur drei Viertel davon.
const HOERWEITE_TUER: float = 30.0
const TUER_OEFFNEN: float = 0.75
## Bewegt sich so kurz nach dem eigenen Tastendruck die Tür vor einem, war man es selbst.
const EIGENE_TUER_MS: int = 600

var laeuft: bool = false
var karte: Karte
var spieler: Spieler
var leben: int = 0
var mitspieler: Dictionary[int, Mitspieler] = {}

var _beendet: bool = false
## Training allein geht nicht in die Bilanz ein.
var _zaehlt: bool = not Sitzung.ist_allein
var _gezaehlt: bool = false
var _benutzt_ms: int = -EIGENE_TUER_MS
var _seit_ms: int = Time.get_ticks_msec()

@onready var steuerung: Steuerung = $Steuerung
@onready var wirkung: Wirkung = $Wirkung
@onready var anzeige: Anzeige = $Anzeige
@onready var zuschauer: Zuschauer = $Zuschauer
@onready var _rundenende: Rundenende = $Rundenende
@onready var _pause: Pause = $Pause

var _shopebene: CanvasLayer = CanvasLayer.new()
var _shop: Shopfenster = Shopfenster.new()


func _ready() -> void:
	Netz.willkommen.connect(_beginne)
	Netz.eingestiegen.connect(_steige_ein)
	Netz.stand_erhalten.connect(_merke_stand)
	Netz.schuss_erhalten.connect(_melde_schuss)
	Netz.fremdschuss_erhalten.connect(_merke_fremdschuss)
	Netz.fremdhieb_erhalten.connect(_merke_fremdhieb)
	Netz.schaden_erhalten.connect(_nimm_schaden)
	Netz.ausgeschaltet.connect(_melde_ausgeschaltet)
	Netz.ziel_erhalten.connect(_stelle_ziel)
	Netz.auswertung_erhalten.connect(_werte_aus)
	Netz.tuer_erhalten.connect(_stelle_tuer)
	Sitzung.gescheitert.connect(_beende)
	Sitzung.raum_geaendert.connect(_merke_raum)
	Sitzung.leute_geaendert.connect(_merke_leute)
	steuerung.geschossen.connect(_zeige_schuss)
	steuerung.ansicht.huelsen_fallen.connect(_lass_huelsen_fallen)
	steuerung.geschlagen.connect(_zeige_hieb)
	steuerung.schritt_getan.connect(func(staerke: float) -> void: Klang.spiele(&"schritt", self, linear_to_db(staerke), 0.0))
	steuerung.gelandet.connect(func(tempo: float) -> void:
		if tempo > LANDUNG_AB:
			Klang.spiele(&"landung", self, 0.0, 0.0))
	steuerung.ansicht.klang.connect(_spiele_waffenklang)
	_pause.geschlossen.connect(func() -> void: steuerung.bedienbar = true)
	_pause.verlassen.connect(verlasse)
	_pause.will_in_den_shop.connect(func() -> void:
		_pause.hide()
		_oeffne_shop())
	_shopebene.name = "Shop"
	_shop.name = "Shopfenster"
	_shopebene.layer = _pause.layer
	add_child(_shopebene)
	_shopebene.add_child(_shop)
	_shop.gewaehlt.connect(Ausruestung.schicke)
	_shop.geschlossen.connect(_schliesse_shop)
	_pause.runde_beenden.connect(Netz.beende_runde)
	Waffenmodell.lade_alle()
	karte = Karte.lade(Sitzung.raum.get("karte", ""))
	if karte == null:
		_beende("Diese Karte gibt es hier nicht. Bitte das Spiel aktualisieren.")
		return
	add_child(karte)
	anzeige.richte_ein(karte)
	if not Netz.ist_verbunden():
		_beende("Die Verbindung ist abgebrochen.")
	elif Sitzung.phase() == Spielserver.Phase.LAGER:
		# Die Runde war schneller vorbei, als die Karte geladen war
		_beende("")
	else:
		Netz.betrete_runde()


func _process(dt: float) -> void:
	if not laeuft:
		return
	steuerung.gesperrt = Sitzung.startsignal() != 0.0
	var takt: float = steuerung.uhr.ruecke_vor(Taktuhr.eigene_zeit())
	for m: Mitspieler in mitspieler.values():
		m.zeige(takt, dt)
	zuschauer.bild(dt)
	if Sitzung.phase() == Spielserver.Phase.ENDE:
		_shop.schliesse()
	anzeige.bild(dt, self)


func _beginne(startwert: int, ziele: PackedByteArray, tueren: PackedByteArray) -> void:
	if spieler != null:
		return
	spieler = SPIELER.instantiate()
	add_child(spieler)
	spieler.waffen.vorrat_endlos = karte.vorrat_endlos
	for i: int in mini(ziele.size(), karte.ziele.size()):
		karte.ziele[i].setze_stand(ziele[i] == 1)
	for i: int in mini(tueren.size(), karte.tueren.size()):
		karte.tueren[i].setze_zustand(tueren[i] - 1, true)
	steuerung.beginne(spieler, startwert, sichtbare_lagen)


func _steige_ein(einstieg: int, stand: Array, gier: float) -> void:
	zuschauer.beende()
	steuerung.steige_ein(einstieg, stand, gier)
	leben = roundi(Teilnehmer.LEBEN)
	anzeige.steige_ein()
	if not laeuft:
		laeuft = true
		_seit_ms = Time.get_ticks_msec()
		Weltensprung.raus()
		Musik.ankunft(Sitzung.raum.karte)
		if not _pause.visible:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Lagen der lebenden Gegner, so wie sie gerade gezeichnet sind. Durch Freunde gehen Schüsse hindurch.
func sichtbare_lagen() -> Array[Lage]:
	var lagen: Array[Lage] = []
	for m: Mitspieler in mitspieler.values():
		if m.lage != null and m.lage.hat(Lage.Merkmal.LEBT) and not Sitzung.ist_freund(m.nr):
			lagen.append(m.lage)
	return lagen


## Für Kompass und Minikarte. Wem man gerade zusieht, der steht dort selbst in der Mitte.
func lagen_der_freunde() -> Array[Lage]:
	var lagen: Array[Lage] = []
	for m: Mitspieler in mitspieler.values():
		if not m.aus_den_augen and m.lage != null and m.lage.hat(Lage.Merkmal.LEBT) and Sitzung.ist_freund(m.nr):
			lagen.append(m.lage)
	return lagen


func _merke_stand(takt: int, _nummer: int, _einstieg: int, neues_leben: int, _stand: Array, andere: PackedByteArray) -> void:
	if steuerung.lebt:
		leben = neues_leben
	for lage: Lage in Lage.lies_alle(andere):
		var m: Mitspieler = mitspieler.get(lage.nr)
		if m == null:
			m = Mitspieler.new()
			m.nr = lage.nr
			m.hat_geschossen.connect(_zeige_fremdschuss)
			m.zu_hoeren.connect(_melde_geraeusch)
			mitspieler[lage.nr] = m
			add_child(m)
			_kennzeichne(m)
		m.merke(takt, lage)


## Freunde tragen Blau und ihren Namen über dem Kopf, Gegner Rot.
func _kennzeichne(m: Mitspieler) -> void:
	m.kennzeichne(Sitzung.name_von(m.nr), Sitzung.team() > 0, Sitzung.ist_freund(m.nr))


## Wer gegangen ist, verschwindet.
func _merke_leute() -> void:
	var da: Array = Sitzung.leute.map(func(t: Array) -> int: return t[0])
	for nr: int in mitspieler.keys():
		if not da.has(nr):
			mitspieler[nr].queue_free()
			mitspieler.erase(nr)
		else:
			_kennzeichne(mitspieler[nr])


## Nur für einen selbst. Die anderen spielen weiter.
func verlasse() -> void:
	if not Sitzung.ist_allein:
		Netz.verlasse_runde()
	_beende("")


func _merke_raum() -> void:
	if Sitzung.phase() == Spielserver.Phase.LAGER:
		_beende("")
	elif Sitzung.phase() == Spielserver.Phase.ENDE and laeuft and _zaehlt and not _gezaehlt:
		_gezaehlt = true
		Bilanz.zaehle(&"runden")
		Bilanz.zaehle(&"siege", int(Sitzung.hat_gewonnen()))


## Die Zahlen kommen mit dem Rundenende vom Server.
func _werte_aus(bilanz: Dictionary) -> void:
	if not Auswertung.lohnt_sich(bilanz):
		return
	var art: String = Sitzung.raum.get("spielart", "")
	Auswertung.letzte = {"bilanz": bilanz, "rekorde": Rekorde.pruefe(art, bilanz), "spielart": art, "karte": Sitzung.raum.get("karte", "")}
	_rundenende.fuelle()


func _exit_tree() -> void:
	if spieler != null and _zaehlt:
		Bilanz.zaehle(&"sekunden", roundi((Time.get_ticks_msec() - _seit_ms) / 1000.0))
		Bilanz.speichere()


func _unhandled_input(ereignis: InputEvent) -> void:
	if steuerung.lebt and steuerung.bedienbar:
		anzeige.merke_taste(ereignis)
		if ereignis.is_action_pressed(&"benutzen"):
			_benutzt_ms = Time.get_ticks_msec()
	var bereich: int = Einstellungsseite.bereich_fuer(ereignis)
	if ereignis.is_action_pressed(&"ui_cancel"):
		if laeuft and not _pause.visible:
			steuerung.bedienbar = false
			_pause.oeffne()
		elif _pause.visible:
			_pause.schliesse()
		get_viewport().set_input_as_handled()
	elif bereich >= 0 and laeuft and not _shop.visible:
		steuerung.bedienbar = false
		_pause.springe(bereich as Einstellungsseite.Bereich)
		get_viewport().set_input_as_handled()
	elif ereignis is InputEventKey and (ereignis as InputEventKey).physical_keycode == KEY_F2 and ereignis.is_pressed() and not ereignis.is_echo() and laeuft:
		anzeige.geraeusche.schalte_um()
	elif ereignis.is_action_pressed(&"shop") and laeuft and not _pause.visible and Sitzung.phase() == Spielserver.Phase.RUNDE:
		_oeffne_shop()
		get_viewport().set_input_as_handled()


func _oeffne_shop() -> void:
	steuerung.bedienbar = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shop.oeffne("Du bekommst sie sofort" if karte.vorrat_endlos else "Gilt ab dem nächsten Einstieg")


func _schliesse_shop() -> void:
	steuerung.bedienbar = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(was: int) -> void:
	# Wer aus dem Fenster wechselt, soll nicht blind weiterschießen
	if was == NOTIFICATION_APPLICATION_FOCUS_OUT and laeuft and not _pause.visible and not _shop.visible:
		steuerung.bedienbar = false
		_pause.oeffne()


# ---------- Schüsse und Treffer ----------
func _zeige_schuss(strahlen: Array[Dictionary]) -> void:
	var ansicht: Waffenansicht = steuerung.ansicht
	var waffe: Waffendaten = spieler.waffen.waffe()
	ansicht.schiesse(steuerung.sicht.zielen)
	Klang.spiele(waffe.kennung, self, 0.0, 0.03, Klang.SCHUESSE)
	var art: Bauart = ansicht.art()
	var muendung: Vector3 = ansicht.ort_in_der_welt(&"muendung")
	wirkung.zeige_schuss(strahlen, muendung)
	wirkung.zeige_rauch(muendung, -steuerung.kamera.global_basis.z, art.rauch)
	if art.verschluss_nach > 0.0:
		_lade_durch(art)
	elif art.huelse > 0.0:
		_wirf_huelse(art.huelse)


## Von Hand durchladen: Erst dabei fällt die Hülse heraus. Wechselt man vorher die Waffe, entfällt es.
func _lade_durch(art: Bauart) -> void:
	await get_tree().create_timer(art.verschluss_nach, false).timeout
	if not laeuft or not steuerung.lebt or steuerung.ansicht.art() != art:
		return
	Klang.spiele(art.verschluss_klang, self, 0.0, 0.0)
	await get_tree().create_timer(art.verschluss_dauer * 0.35, false).timeout
	if art.huelse > 0.0 and laeuft and steuerung.ansicht.art() == art:
		_wirf_huelse(art.huelse)


func _wirf_huelse(laenge: float, faellt: bool = false) -> void:
	var ansicht: Waffenansicht = steuerung.ansicht
	wirkung.wirf_huelse(ansicht.ort_in_der_welt(&"auswurf"), steuerung.kamera.global_basis, spieler.bewegung.zustand.tempo, laenge, ansicht.art().huelse_schrot, faellt)


func _lass_huelsen_fallen(anzahl: int) -> void:
	for i: int in anzahl:
		_wirf_huelse(steuerung.ansicht.art().huelse_laden, true)


## Das eigene Messer holt aus (strahl ist leer) oder trifft.
func _zeige_hieb(strahl: Dictionary) -> void:
	if not strahl.is_empty():
		wirkung.zeige_hieb(strahl, Klang.WEITE_ENDLOS, Klang.EIGENES)
		return
	var bahn: int = Messerbahn.von(spieler.waffen)
	steuerung.ansicht.schlage(bahn)
	Klang.spiele(&"messer_stich" if bahn == Messerbahn.STICH else &"messer_hieb", self, 0.0, 0.0, Klang.SCHUESSE)


func _merke_fremdhieb(nr: int, takt: int, was: int, ort: Vector3) -> void:
	if mitspieler.has(nr):
		mitspieler[nr].merke_schuss({"takt": takt, "hieb": was, "ort": ort})


func _zeige_fremdhieb(wer: Mitspieler, hieb: Dictionary) -> void:
	if hieb.hieb <= Messerbahn.STICH:
		if wer.aus_den_augen:
			steuerung.ansicht.schlage(hieb.hieb)
		Klang.spiele_am_ort(&"messer_stich" if hieb.hieb == Messerbahn.STICH else &"messer_hieb", hieb.ort, self, 0.0, Klang.WEITE_MESSER, Klang.SCHUESSE)
		_melde_geraeusch(wer, Geraeuschanzeige.Art.SCHRITT, 0.6 * Klang.abfall(_ohr().distance_to(hieb.ort), Klang.WEITE_MESSER))
	else:
		wirkung.zeige_hieb(_finde_einschlag(wer.lage, hieb.ort, hieb.hieb == Messerbahn.TREFFER), Klang.WEITE_MESSER)


func _melde_schuss(schuss: Dictionary) -> void:
	if _zaehlt:
		Bilanz.zaehle_schuss(schuss)
	# Der wichtigste Treffer kommt zuletzt, damit seine Anzeige stehen bleibt
	for treffer: Dictionary in schuss.get("weitere", []) + [schuss]:
		var ort: Vector3 = treffer.ort
		if treffer.has("opfer") and mitspieler.has(treffer.opfer) and mitspieler[treffer.opfer].lage != null:
			# Die Zahl soll am sichtbaren Gegner stehen
			ort = Trefferkoerper.kopf(mitspieler[treffer.opfer].lage)
		anzeige.zeige_schuss(treffer, ort)


func _merke_fremdschuss(nr: int, takt: int, waffe: int, orte: PackedVector3Array, am_koerper: int) -> void:
	if mitspieler.has(nr):
		mitspieler[nr].merke_schuss({"takt": takt, "waffe": waffe, "orte": orte, "am_koerper": am_koerper})


func _zeige_fremdschuss(wer: Mitspieler, schuss: Dictionary) -> void:
	if schuss.has("hieb"):
		_zeige_fremdhieb(wer, schuss)
		return
	var muendung: Vector3 = wer.figur.muendung()
	if wer.aus_den_augen:
		steuerung.ansicht.schiesse(steuerung.sicht.zielen)
		muendung = steuerung.ansicht.ort_in_der_welt(&"muendung")
	var waffe: Waffendaten = Waffenregel.WAFFEN[clampi(schuss.waffe, 0, Waffenregel.WAFFEN.size() - 1)]
	Klang.spiele_am_ort(waffe.kennung, muendung, self, 0.0, Klang.WEITE_SCHUSS, Klang.SCHUESSE)
	_melde_geraeusch(wer, Geraeuschanzeige.Art.ENERGIE if waffe.kennung == &"sternbrecher" else Geraeuschanzeige.Art.SCHUSS, Klang.LAUT[waffe.kennung] * Klang.abfall(_ohr().distance_to(muendung), WEITE_SCHUSSZEICHEN))
	var strahlen: Array[Dictionary] = []
	for i: int in schuss.orte.size():
		strahlen.append(_finde_einschlag(wer.lage, schuss.orte[i], schuss.am_koerper & (1 << i) != 0))
		if waffe.durchschlag:
			# Durch welche Türen die Kugel ging, steht nicht in der Nachricht
			strahlen[i].loecher = Trefferrechnung.verfolge(get_world_3d(), strahlen[i].von, strahlen[i].ort, true).loecher
	wirkung.zeige_schuss(strahlen, muendung)
	if not strahlen.is_empty():
		wirkung.zeige_rauch(muendung, (strahlen[0].ort as Vector3) - muendung, Bauart.von(waffe.kennung).rauch)


## Der Server schickt je Kugel nur den Ort. Woran die Kugel dort hängen blieb, sucht das Bild selbst.
func _finde_einschlag(lage: Lage, ort: Vector3, am_koerper: bool) -> Dictionary:
	var auge: Vector3 = lage.ort + Vector3.UP * Bewegung.WERTE.auge_bei(lage.hoehe)
	var strahl: Dictionary = {"von": auge, "ort": ort}
	var weg: Vector3 = ort - auge
	if weg.length_squared() < 0.01:
		return strahl
	var richtung: Vector3 = weg.normalized()
	if am_koerper:
		strahl.normale = -richtung
		strahl.gegner = lage
		return strahl
	var ebenen: int = Trefferrechnung.EBENE_WELT | Trefferrechnung.EBENE_TREFFER
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ort - richtung * 0.3, ort + richtung * 0.2, ebenen)
	var treffer: Dictionary = get_world_3d().direct_space_state.intersect_ray(frage)
	if not treffer.is_empty():
		strahl.normale = treffer.normal
		strahl.koerper = treffer.collider
	return strahl


func _nimm_schaden(neues_leben: int, schaden: int, von: Vector3) -> void:
	leben = neues_leben
	anzeige.zeige_schaden(schaden, von)
	# Aus der Richtung des Schützen, gleich laut aus jeder Entfernung
	var ohr: Vector3 = steuerung.kamera.global_position
	Klang.spiele_am_ort(&"schaden", ohr + ohr.direction_to(von) * 2.0, self, linear_to_db(0.6 + 0.4 * minf(1.0, schaden / 40.0)), Klang.WEITE_ENDLOS, Klang.EIGENES)
	var seite: float = signf(steuerung.kamera.global_basis.x.dot(von - steuerung.kamera.global_position))
	steuerung.rucke(-seite * RUCK * clampf(0.35 + schaden / 55.0, 0.0, 1.0))


func _melde_ausgeschaltet(taeter: int, opfer: int, kopf: bool, waffe: int) -> void:
	anzeige.melde_ausgeschaltet(taeter, opfer, kopf, waffe)
	if opfer == Sitzung.nr:
		leben = 0
		if _zaehlt:
			Bilanz.zaehle(&"tode")
		steuerung.scheide_aus()
		anzeige.scheide_aus(Sitzung.name_von(taeter))
		zuschauer.beginne()
	elif mitspieler.has(opfer):
		var von: Vector3 = spieler.auge() if taeter == Sitzung.nr else Vector3.ZERO
		if mitspieler.has(taeter) and mitspieler[taeter].lage != null:
			von = mitspieler[taeter].lage.ort
		mitspieler[opfer].figur.falle(von)


func _spiele_waffenklang(name: StringName) -> void:
	if zuschauer.ziel != 0:
		# Das Nachladen des Beobachteten spielt schon seine Figur
		return
	Klang.spiele(name, self, 0.0, 0.0)


func _stelle_ziel(kennung: int, steht: bool) -> void:
	if kennung < 0 or kennung >= karte.ziele.size():
		return
	var ziel: Ziel = karte.ziele[kennung]
	if ziel.steht != steht:
		Klang.spiele_am_ort(&"klapp_steht" if steht else &"klapp_faellt", ziel.global_position + Vector3.UP * 0.3, self, 0.0, Klang.WEITE_ENDLOS)
	ziel.setze_stand(steht)


func _stelle_tuer(kennung: int, zustand: int) -> void:
	if kennung < 0 or kennung >= karte.tueren.size():
		return
	var tuer: Tuer = karte.tueren[kennung]
	var ort: Vector3 = tuer.global_position + Vector3.UP
	var selbst: bool = Time.get_ticks_msec() - _benutzt_ms < EIGENE_TUER_MS and karte.tuer_bei(spieler.bewegung.zustand.ort) == tuer
	var weit: float = _ohr().distance_to(ort)
	var laut: float = maxf(0.0, 1.0 - weit / (HOERWEITE_TUER * (1.0 if zustand == 0 else TUER_OEFFNEN))) * Klang.abfall(weit, Klang.WEITE_TUER)
	if laut > 0.0 and not selbst:
		anzeige.geraeusche.melde(Geraeuschanzeige.Art.TUER, ort, laut, "tuer%d" % kennung)
	Klang.spiele_am_ort(&"tuer_zu" if zustand == 0 else &"tuer_auf", ort, self, 0.0, Klang.WEITE_TUER)
	tuer.setze_zustand(clampi(zustand, -1, 1))


## Was ein anderer hören lässt. Freunde zeigt der Ring nur, wenn sie schießen, den Beobachteten gar nicht.
func _melde_geraeusch(wer: Mitspieler, art: Geraeuschanzeige.Art, laut: float) -> void:
	var schiesst: bool = art == Geraeuschanzeige.Art.SCHUSS or art == Geraeuschanzeige.Art.ENERGIE
	if wer.aus_den_augen or (not schiesst and (Sitzung.ist_freund(wer.nr) or laut < ZEICHEN_AB)):
		return
	anzeige.geraeusche.melde(art, wer.lage.ort + Vector3.UP, minf(1.0, laut), str(wer.nr))


func _ohr() -> Vector3:
	return steuerung.kamera.global_position


func _beende(grund: String) -> void:
	if _beendet:
		return
	_beendet = true
	var kartenname: String = Sitzung.raum.get("karte", "")
	laeuft = false
	steuerung.bedienbar = false
	steuerung.set_physics_process(false)
	_pause.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Sitzung.ist_allein:
		# Eine Runde allein ist hier vorbei, der eigene Server wird nicht mehr gebraucht
		Sitzung.beende()
	zu_ende.emit(grund)
	if get_tree().current_scene == self:
		Hauptmenue.nachricht = grund
		var karte_jetzt: Kartenliste.Eintrag = Kartenliste.finde(kartenname)
		Weltensprung.ins_lager(karte_jetzt.farbe if karte_jetzt != null else Kartenliste.alle[0].farbe)
