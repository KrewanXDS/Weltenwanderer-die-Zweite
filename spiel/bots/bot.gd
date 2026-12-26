class_name Bot
extends RefCounted
## Spielt auf dem Server einen Teilnehmer. Aus Wegenetz, Sicht und Gehör entsteht eine Eingabe wie von einem
## Menschen. Bewegung, Waffe und Treffer rechnet danach derselbe Code wie für alle anderen.

const WERTE: Botwerte = preload("res://regeln/bots/einfach.tres")
## Wie im alten Weltenwanderer heißen Bots wie ihre Outfits.
const NAMEN: Array[String] = [
	"Kaktuskumpel", "Nebelfuchs", "Lichtritter", "Herr Docht", "Frau Raureif", "Magnet-Manni", "Kurt Pfeilfein",
	"Leerenläufer", "Fuchsgeist", "Ritter Rostfrei", "Magier Murmel", "König Kurt", "Paladin Pius", "Klapper-Klaus",
	"Doktor Schnabel", "Panda Paula", "Wolfgang Wolf", "Hai Herbert", "Mieze Moni", "Eisbär Edda", "Donut-Doris",
	"Ananas-Anke", "Rentier Ronny", "Glühwein-Gerd", "Boxer Bodo", "Lasso-Lara",
]
const TAKTE: float = 60.0
## Alle so viele Takte schaut er sich um. Jeder Bot in einem anderen Takt.
const SICHT_ALLE: int = 6
const GEFECHT_BIS: float = 32.0
const ZIELEN_AB: float = 6.0
const VERGISST_NACH: float = 5.0
const NEUER_FEHLER: float = 0.28
const STEIGT_NACH: float = 0.35

var weg: Botweg
## Gegner, den er gerade sieht, sonst null
var ziel: Teilnehmer

var _ich: Teilnehmer
var _karte: Karte
var _takt: int = 0
var _gier: float = 0.0
var _nick: float = 0.0
var _sichtpunkt: Vector3
var _bemerkt_ab: int = 0
var _feuer_ab: int = 0
var _zuletzt_gesehen: int = -10000
var _getroffen_von: Teilnehmer
var _getroffen_um: int = -10000
var _fehler: Vector2 = Vector2.ZERO
var _fehler_soll: Vector2 = Vector2.ZERO
var _fehler_neu_ab: int = 0
var _stoss: int = 0
var _pause_bis: int = 0
var _letzte_schussnummer: int = 0
var _plant_ab: int = 0
var _verdacht: Vector3 = Vector3.INF
var _seite: float = 1.0
var _seite_bis: int = 0
var _tuer_ab: int = 0
var _duckt: bool = false
var _drueckte: bool = false


func _init(ich: Teilnehmer, karte: Karte) -> void:
	_ich = ich
	_karte = karte
	weg = Botweg.new(karte)


## Neues Leben
func beginne() -> void:
	_gier = _ich.spieler.gier
	_nick = 0.0
	ziel = null
	_getroffen_von = null
	_zuletzt_gesehen = -10000
	_verdacht = Vector3.INF
	_plant_ab = 0
	_pause_bis = 0
	_stoss = 0
	_duckt = false
	_letzte_schussnummer = _ich.spieler.waffen.schussnummer
	weg.leere()


## Ein Schuss ist gefallen.
func hoere(ort: Vector3) -> void:
	if ziel == null and ort.distance_to(_ort()) < WERTE.hoerweite and _verdacht == Vector3.INF and randf() < 0.3:
		_verdacht = ort
		_plant_ab = mini(_plant_ab, _takt + 20)


func spuere(taeter: Teilnehmer) -> void:
	_getroffen_von = taeter
	_getroffen_um = _takt
	_verdacht = taeter.spieler.bewegung.zustand.ort


## gegner = lebende Gegner in der Runde
func denke(takt: int, dt: float, gegner: Array[Teilnehmer]) -> Eingabe:
	_takt = takt
	var e: Eingabe = Eingabe.new()
	if (takt + _ich.nr) % SICHT_ALLE == 0 or (ziel != null and not ziel.lebt()):
		_schaue(gegner)
	_laufe(e, dt, gegner)
	if ziel != null and takt >= _bemerkt_ab:
		_kaempfe(e, dt)
	else:
		_drehe_zu(_blick_ohne_ziel(e), dt)
		_lade_nach(e)
	e.gier = _gier
	e.nick = _nick
	e.gesehen = takt
	e.runde()
	return e


# ---------- Sehen ----------
func _schaue(gegner: Array[Teilnehmer]) -> void:
	var auge: Vector3 = _ich.spieler.auge()
	var vorn: Vector3 = Vector3(-sin(_gier), 0.0, -cos(_gier))
	var liste: Array = []
	for g: Teilnehmer in gegner:
		var hin: Vector3 = g.spieler.auge() - auge
		var weit: float = hin.length()
		var getroffen: bool = g == _getroffen_von and _takt - _getroffen_um < 1.5 * TAKTE
		var hinten: bool = Vector3(hin.x, 0.0, hin.z).normalized().dot(vorn) < -0.1
		if weit > WERTE.sichtweite or (hinten and weit > WERTE.rueckenweite and not getroffen):
			continue
		liste.append([weit - (6.0 if g == ziel else 0.0), g])
	liste.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var vorher: Teilnehmer = ziel
	ziel = null
	for eintrag: Array in liste:
		var g: Teilnehmer = eintrag[1]
		var z: Bewegungszustand = g.spieler.bewegung.zustand
		for punkt: Vector3 in [z.ort + Vector3.UP * z.hoehe * 0.7, g.spieler.auge()]:
			if _karte.freie_sicht(auge, punkt):
				ziel = g
				_sichtpunkt = punkt - z.ort
				break
		if ziel != null:
			break
	if ziel == null:
		return
	if ziel != vorher:
		_bemerke(auge.distance_to(ziel.spieler.auge()))
	_zuletzt_gesehen = _takt
	_verdacht = ziel.spieler.bewegung.zustand.ort


## Erst bemerken, dann anlegen, dann schießen.
func _bemerke(weit: float) -> void:
	var warten: float = WERTE.reaktion * randf_range(0.7, 1.2)
	if _takt - _zuletzt_gesehen < 1.5 * TAKTE or _takt - _getroffen_um < 1.5 * TAKTE:
		warten *= WERTE.reaktion_im_gefecht
	_bemerkt_ab = _takt + roundi(warten * TAKTE)
	var anlegen: float = (WERTE.anlegen + WERTE.anlegen_je_meter * minf(weit, 60.0)) / WERTE.koennen * randf_range(0.8, 1.3)
	_feuer_ab = _bemerkt_ab + roundi(anlegen * TAKTE)
	_stoss = Botwerte.stoss(weit)


# ---------- Schießen ----------
func _kaempfe(e: Eingabe, dt: float) -> void:
	var waffen: Waffenregel = _ich.spieler.waffen
	var zustand: Bewegungszustand = _ich.spieler.bewegung.zustand
	var auge: Vector3 = _ich.spieler.auge()
	var punkt: Vector3 = ziel.spieler.bewegung.zustand.ort + _sichtpunkt
	var weit: float = auge.distance_to(punkt)
	var tempo: float = Vector2(zustand.tempo.x, zustand.tempo.z).length()
	if _takt >= _fehler_neu_ab:
		_fehler_neu_ab = _takt + roundi(NEUER_FEHLER * TAKTE)
		var grad: float = WERTE.zielfehler(maxf(0.0, (_takt - _feuer_ab) / TAKTE), waffen.waffe().streuung, tempo, zustand.hoehe < 1.5, ziel.spieler.bewegung.zustand.sprintet)
		_fehler_soll = Vector2.from_angle(randf() * TAU) * absf(randfn(0.0, 0.8)) * deg_to_rad(grad)
	_fehler = _fehler.lerp(_fehler_soll, 1.0 - exp(-10.0 * dt))
	var blick: Vector3 = Basis.looking_at(punkt - auge).get_euler()
	_drehe_zu(Vector2(blick.y + _fehler.x, blick.x + _fehler.y), dt)
	if weit > ZIELEN_AB and not waffen.laedt():
		e.tasten |= Eingabe.Taste.ZIELEN
	if waffen.schussnummer != _letzte_schussnummer:
		_stoss -= waffen.schussnummer - _letzte_schussnummer
		_letzte_schussnummer = waffen.schussnummer
		_nick = minf(_nick + waffen.rueckstoss(zustand), Eingabe.NICK_MAX)
		if _stoss <= 0:
			_stoss = Botwerte.stoss(weit)
			_pause_bis = _takt + roundi(randf_range(0.2, 0.5) * TAKTE)
	if waffen.magazine[waffen.platz] == 0 and not waffen.laedt():
		# In der Nähe zieht er die zweite Waffe, statt nachzuladen
		if waffen.platz == 0 and weit < 15.0 and waffen.magazine[1] > 0:
			e.tasten |= Eingabe.Taste.PLATZ_2
		else:
			e.tasten |= Eingabe.Taste.NACHLADEN
		return
	if waffen.laedt() or _takt < _feuer_ab or _takt < _pause_bis:
		_drueckte = false
		return
	if Vector2(angle_difference(_gier, blick.y), _nick - blick.x).length() > WERTE.feuer_ab_winkel:
		return
	e.tasten |= Eingabe.Taste.FEUER
	if not _drueckte:
		e.tasten |= Eingabe.Taste.FEUER_NEU
	_drueckte = not _drueckte or waffen.waffe().dauerfeuer


## Ruhige Minute: zurück zur ersten Waffe, Magazin füllen
func _lade_nach(e: Eingabe) -> void:
	_drueckte = false
	var waffen: Waffenregel = _ich.spieler.waffen
	if waffen.laedt() or _takt - _zuletzt_gesehen < 1.2 * TAKTE:
		return
	if waffen.platz != _ich.waffe and waffen.magazine[_ich.waffe] + waffen.vorraete[_ich.waffe] > 0:
		e.tasten |= Eingabe.Taste.PLATZ_1 if _ich.waffe == 0 else Eingabe.Taste.PLATZ_2
	elif waffen.magazine[waffen.platz] < waffen.waffe().magazin * 0.6:
		e.tasten |= Eingabe.Taste.NACHLADEN


func _drehe_zu(soll: Vector2, dt: float) -> void:
	var weit: float = angle_difference(_gier, soll.x)
	var schritt: float = WERTE.drehtempo * WERTE.koennen * dt
	# Zum Schluss sanft, sonst zittert der Blick
	_gier = wrapf(_gier + clampf(weit * (1.0 - exp(-14.0 * dt)), -schritt, schritt), -PI, PI)
	_nick = clampf(_nick + clampf((soll.y - _nick) * (1.0 - exp(-14.0 * dt)), -schritt, schritt), Eingabe.NICK_MIN, Eingabe.NICK_MAX)


# ---------- Laufen ----------
func _laufe(e: Eingabe, dt: float, gegner: Array[Teilnehmer]) -> void:
	var ort: Vector3 = _ort()
	var angst: bool = _ich.leben < WERTE.flucht
	var weit: float = ort.distance_to(ziel.spieler.bewegung.zustand.ort) if ziel != null else INF
	if _takt >= _plant_ab or (weg.fertig() and ziel == null):
		_plane(gegner, angst)
	var wohin: Vector3
	var gefecht: bool = ziel != null and _takt >= _bemerkt_ab and weit < GEFECHT_BIS
	if gefecht and (angst or weit < WERTE.wunschabstand or _seite_bis > _takt):
		wohin = _weiche_aus(ort, angst)
	else:
		wohin = weg.richtung(ort)
		if gefecht and _takt >= _seite_bis and randf() < dt * 0.8:
			_seite_bis = _takt + randi_range(40, 100)
	_folge_haltung(e, gefecht and weit > 18.0)
	var ausweg: Botweg.Ausweg = weg.pruefe(ort, wohin, dt)
	match ausweg:
		Botweg.Ausweg.SPRINGEN:
			e.tasten |= Eingabe.Taste.SPRINGEN
		Botweg.Ausweg.TUER:
			e.tasten |= Eingabe.Taste.BENUTZEN
		Botweg.Ausweg.AUFGEBEN:
			_verdacht = Vector3.INF
			_plane([], false)
	if wohin == Vector3.ZERO:
		return
	if _takt >= _tuer_ab and weg.tuer_voraus(ort, wohin) != null:
		_tuer_ab = _takt + 40
		e.tasten |= Eingabe.Taste.BENUTZEN
	# In Blickrichtung umrechnen: x = rechts, y = vorn
	var vorn: Vector3 = Vector3(-sin(_gier), 0.0, -cos(_gier))
	e.weg = Vector2(wohin.dot(Vector3(-vorn.z, 0.0, vorn.x)), wohin.dot(vorn)).limit_length(1.0)
	if ziel == null and _takt - _zuletzt_gesehen > 3.0 * TAKTE and weg.rest(ort) > 12.0 and e.weg.y > 0.9:
		e.tasten |= Eingabe.Taste.SPRINTEN


## Im Gefecht seitlich laufen, bei wenig Leben rückwärts. Nie gegen Wände und nie von Kanten.
func _weiche_aus(ort: Vector3, angst: bool) -> Vector3:
	var hin: Vector3 = ziel.spieler.bewegung.zustand.ort - ort
	hin = Vector3(hin.x, 0.0, hin.z).normalized()
	if _takt >= _seite_bis:
		_seite_bis = _takt + randi_range(40, 95)
		if randf() < 0.5:
			_seite = -_seite
	var quer: Vector3 = Vector3(-hin.z, 0.0, hin.x) * _seite
	for wohin: Vector3 in [(quer - hin * (1.0 if angst else 0.2)).normalized(), (-quer - hin * 0.2).normalized()]:
		if weg.ist_frei(ort, wohin):
			return wohin
		_seite = -_seite
	return Vector3.ZERO


## Aus der Entfernung geht er manchmal in die Hocke. Zum Laufen steht er wieder auf.
func _folge_haltung(e: Eingabe, fern: bool) -> void:
	if fern and not _duckt and randf() < 0.004:
		_duckt = true
	elif not fern:
		_duckt = false
	var geduckt: bool = _ich.spieler.bewegung.zustand.haltung == Bewegung.Haltung.DUCKEN
	if geduckt != _duckt and not _ich.spieler.bewegung.zustand.rutscht and _takt % 30 == 0:
		e.tasten |= Eingabe.Taste.DUCKEN


func _plane(gegner: Array[Teilnehmer], angst: bool) -> void:
	_plant_ab = _takt + randi_range(270, 390)
	var ort: Vector3 = _ort()
	for versuch: int in 4:
		if weg.plane(ort, _vorhaben(ort, gegner, angst, versuch)) and weg.rest(ort) > 1.5:
			break
	_verdacht = Vector3.INF


## Wohin? Dem letzten Hinweis nach, sonst zu einem der näheren Gegner, manchmal ein Rundgang.
func _vorhaben(ort: Vector3, gegner: Array[Teilnehmer], angst: bool, versuch: int) -> Vector3:
	if angst and versuch < 3:
		return _startwahl_weit_weg(ort)
	if _verdacht != Vector3.INF and versuch == 0:
		return _verdacht
	if not gegner.is_empty() and versuch < 2 and randf() < 0.8:
		var liste: Array[Teilnehmer] = gegner.duplicate()
		liste.sort_custom(func(a: Teilnehmer, b: Teilnehmer) -> bool:
			return a.spieler.position.distance_squared_to(ort) < b.spieler.position.distance_squared_to(ort))
		var g: Teilnehmer = liste[randi() % mini(3, liste.size())]
		return g.spieler.bewegung.zustand.ort + Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
	return _karte.startplatz(randi() % _karte.anzahl_startplaetze()).origin


## Der entfernteste von einigen zufälligen Plätzen, gemessen am letzten Gegner
func _startwahl_weit_weg(ort: Vector3) -> Vector3:
	var gefahr: Vector3 = _verdacht if _verdacht != Vector3.INF else ort
	var bester: Vector3 = ort
	for i: int in 5:
		var platz: Vector3 = _karte.startplatz(randi() % _karte.anzahl_startplaetze()).origin
		if platz.distance_to(ort) < 35.0 and platz.distance_to(gefahr) > bester.distance_to(gefahr):
			bester = platz
	return bester


## Ohne Gegner schaut er dorthin, wo er ihn zuletzt sah, sonst in Laufrichtung.
func _blick_ohne_ziel(_e: Eingabe) -> Vector2:
	if _takt - _zuletzt_gesehen < STEIGT_NACH * TAKTE or _takt - _getroffen_um < TAKTE:
		var hin: Vector3 = (_getroffen_von.spieler.auge() if _getroffen_von != null and _takt - _getroffen_um < TAKTE and _getroffen_von.ist_drin() else _verdacht) - _ich.spieler.auge()
		if hin.length() > 1.0 and hin.is_finite():
			var blick: Vector3 = Basis.looking_at(hin).get_euler() if absf(hin.normalized().y) < 0.98 else Vector3(_nick, _gier, 0.0)
			return Vector2(blick.y, clampf(blick.x, -0.6, 0.6))
	var wohin: Vector3 = weg.richtung(_ort())
	return Vector2(atan2(-wohin.x, -wohin.z), 0.0) if wohin != Vector3.ZERO else Vector2(_gier, 0.0)


func _ort() -> Vector3:
	return _ich.spieler.bewegung.zustand.ort
