class_name Bot
extends RefCounted
## Spielt auf dem Server einen Teilnehmer. Aus Sicht, Gehör und Charakter entsteht eine Eingabe wie von einem
## Menschen. Bewegung, Waffe und Treffer rechnet danach derselbe Code wie für alle anderen.
##
## Aufteilung: Botsinne weiß, was er sieht und hört. Bottaktik wählt, was er im Gefecht tut. Botdeckung sucht
## Plätze, Botweg führt dorthin. Hier wird daraus Laufen, Blicken und Schießen.

const ARTEN: Array[Botwerte] = [
	preload("res://regeln/bots/stuermisch.tres"),
	preload("res://regeln/bots/taktisch.tres"),
	preload("res://regeln/bots/vorsichtig.tres"),
]
## Wie im alten Weltenwanderer heißen Bots wie ihre Outfits. Die Liste geht reihum durch ARTEN: Wer einen Namen
## kennt, kennt auch den Charakter.
const NAMEN: Array[String] = [
	"Boxer Bodo", "Doktor Schnabel", "Frau Raureif", "Ritter Rostfrei", "Nebelfuchs", "Mieze Moni",
	"Hai Herbert", "Kurt Pfeilfein", "Panda Paula", "Lasso-Lara", "Lichtritter", "Herr Docht",
	"Magnet-Manni", "Wolfgang Wolf", "Kaktuskumpel", "König Kurt", "Fuchsgeist", "Donut-Doris",
	"Leerenläufer", "Magier Murmel", "Rentier Ronny", "Klapper-Klaus", "Paladin Pius", "Eisbär Edda",
	"Glühwein-Gerd", "Ananas-Anke",
]
const TAKTE: float = 60.0
const GEFECHT_BIS: float = 32.0
const ZIELEN_AB: float = 6.0
const NEUER_FEHLER: float = 0.28
## Ab so viel Leben kommt er aus dem Versteck zurück.
const WIEDER_FIT: float = 85.0

var weg: Botweg
var sinne: Botsinne
var taktik: Bottaktik = Bottaktik.new()
var messer: Botmesser
var werte: Botwerte
## Gegner, den er gerade sieht, sonst null
var ziel: Teilnehmer:
	get:
		return sinne.ziel
## Bleibt mit Absicht stehen: lauert, versteckt sich oder lugt aus der Deckung
var wartet: bool:
	get:
		return _takt < _lauert_bis or (taktik.in_deckung() and taktik.ist_da)

var _ich: Teilnehmer
var _karte: Karte
var _takt: int = 0
var _gier: float = 0.0
var _nick: float = 0.0
var _fehler: Vector2 = Vector2.ZERO
var _fehler_soll: Vector2 = Vector2.ZERO
var _fehler_neu_ab: int = 0
var _stoss: int = 0
var _pause_bis: int = 0
var _letzte_schussnummer: int = 0
var _drueckte: bool = false
var _plant_ab: int = 0
var _seite: float = 1.0
var _seite_bis: int = 0
var _tuer_ab: int = 0
var _duckt: bool = false
var _duck_ab: int = 0
var _lauert_bis: int = 0
## Dorthin schaut er, ohne jemanden zu sehen
var _blickpunkt: Vector3 = Vector3.INF
var _blick_bis: int = 0
## Schaut beim Gehen nach links und rechts
var _umschau: float = 0.0
var _umschau_ab: int = 0
var _sah_gegner: bool = false


## art = Platz in ARTEN
func _init(ich: Teilnehmer, karte: Karte, art: int = 0) -> void:
	_ich = ich
	_karte = karte
	werte = ARTEN[art].abgewandelt()
	weg = Botweg.new(karte)
	sinne = Botsinne.new(ich, karte, werte)
	messer = Botmesser.new(ich, werte)


## Ein Name, dessen Charakter im Team noch am seltensten ist
static func neuer_name(kameraden: Array[Teilnehmer]) -> String:
	var zahl: Array[int] = []
	zahl.resize(ARTEN.size())
	for k: Teilnehmer in kameraden:
		zahl[ARTEN.find_custom(func(w: Botwerte) -> bool: return w.anzeigename == k.bot.werte.anzeigename)] += 1
	var seltene: Array = range(ARTEN.size()).filter(func(i: int) -> bool: return zahl[i] == zahl.min())
	var art: int = seltene.pick_random()
	var vergeben: Array = kameraden.map(func(k: Teilnehmer) -> String: return k.name)
	var passende: Array = NAMEN.filter(func(n: String) -> bool: return art_von(n) == art and not vergeben.has(n))
	# Bei sehr vielen Bots wiederholen sich Namen, der Server hängt dann eine Zahl an
	return passende.pick_random() if not passende.is_empty() else NAMEN[art]


static func art_von(name: String) -> int:
	return NAMEN.find(name) % ARTEN.size()


## Neues Leben
func beginne() -> void:
	_gier = _ich.spieler.gier
	_nick = 0.0
	sinne.vergiss()
	taktik.ende()
	messer.vergiss()
	_plant_ab = 0
	_pause_bis = 0
	_stoss = 0
	_duckt = false
	_lauert_bis = 0
	_blick_bis = 0
	_sah_gegner = false
	_letzte_schussnummer = _ich.spieler.waffen.schussnummer
	weg.leere()


## gegner, freunde = wer von ihnen gerade lebt. Ohne Teams gibt es keine Freunde.
func denke(takt: int, dt: float, gegner: Array[Teilnehmer], freunde: Array[Teilnehmer]) -> Eingabe:
	_takt = takt
	var e: Eingabe = Eingabe.new()
	var sah: Teilnehmer = ziel
	sinne.nimm_wahr(takt, _gier, gegner, freunde)
	if ziel != null and ziel != sah:
		_stoss = Botwerte.stoss(_ort().distance_to(ziel.spieler.position))
	if sinne.kaempft() and not _rennt_weg() and messer.will(takt, ziel):
		_greife_mit_messer_an(e, dt)
		return _schliesse_ab(e)
	_entscheide(gegner, freunde)
	_laufe(e, dt)
	if _ich.spieler.waffen.platz == Waffenregel.PLATZ_MESSER and not messer.will(takt, null):
		_stecke_messer_weg(e)
	if sinne.kaempft() and not _rennt_weg():
		_kaempfe(e, dt)
	else:
		_drehe_zu(_blick_ohne_ziel(), dt)
		_lade_nach(e)
	return _schliesse_ab(e)


func _schliesse_ab(e: Eingabe) -> Eingabe:
	e.gier = _gier
	e.nick = _nick
	e.gesehen = _takt
	e.runde()
	return e


# ---------- Entscheiden ----------
func _entscheide(gegner: Array[Teilnehmer], freunde: Array[Teilnehmer]) -> void:
	if sinne.kaempft():
		_lauert_bis = 0
		_sah_gegner = true
		if taktik.art == Bottaktik.Art.KEINE or _takt >= taktik.bis or _muss_weg(freunde):
			_waehle_taktik(freunde)
		return
	if taktik.in_deckung():
		sinne.nimm_hinweis()
		if _takt >= taktik.bis or (taktik.art == Bottaktik.Art.RUECKZUG and _ich.leben >= WIEDER_FIT and not _ich.spieler.waffen.laedt()):
			taktik.ende()
			_verliere_gegner()
		return
	taktik.ende()
	if _sah_gegner and ziel == null and sinne.seit_gesehen() > 0.5:
		_verliere_gegner()
	var hinweis: Botsinne.Hinweis = sinne.nimm_hinweis()
	if hinweis != null:
		_folge_hinweis(hinweis)
	if _takt < _lauert_bis:
		return
	if _takt >= _plant_ab or weg.fertig():
		if weg.fertig() and _plant_ab > 0 and randf() < werte.lauer * 0.6:
			_lauere(randf_range(2.5, 6.0), _weiteste_sicht())
			_plant_ab = 0
		else:
			_plane(gegner, freunde)


## Schwer getroffen: nicht erst warten, bis das alte Vorhaben endet
func _muss_weg(freunde: Array[Teilnehmer]) -> bool:
	return taktik.art != Bottaktik.Art.RUECKZUG and sinne.getroffen_um >= _takt - 1 and Bottaktik.will_weg(werte, _ich.leben, _stand(freunde), _abstand())


func _stand(freunde: Array[Teilnehmer]) -> float:
	var nahe: int = 0
	for f: Teilnehmer in freunde:
		if f.spieler.position.distance_to(_ort()) < 45.0:
			nahe += 1
	var gegner_laedt: bool = ziel != null and ziel.spieler.waffen.laedt()
	return Bottaktik.lage(_ich.leben, mini(nahe, 2), sinne.weitere_gegner(), _ich.spieler.waffen.laedt(), gegner_laedt)


func _waehle_taktik(freunde: Array[Teilnehmer]) -> void:
	var stand: float = _stand(freunde)
	var feind: Vector3 = sinne.feind_ort
	if Bottaktik.will_weg(werte, _ich.leben, stand, _abstand()):
		_ziehe_dich_zurueck(feind)
		return
	var art: Bottaktik.Art = Bottaktik.waehle(werte, stand, _abstand(), freunde.is_empty())
	var platz: Botdeckung = null
	match art:
		Bottaktik.Art.DECKUNG:
			platz = Botdeckung.suche(_karte, _ort(), feind, 11.0, false)
			if platz == null or not weg.plane(_ort(), platz.ort):
				art = Bottaktik.Art.HALTEN
		Bottaktik.Art.FLANKE:
			var fort: Vector3 = _flach(_ort() - feind).normalized().rotated(Vector3.UP, randf_range(0.8, 1.3) * (1.0 if randf() < 0.5 else -1.0))
			if not weg.plane(_ort(), feind + fort * maxf(8.0, minf(_abstand() * 0.7, 25.0))) or weg.rest(_ort()) > _abstand() * 2.0:
				art = Bottaktik.Art.VORRUECKEN
	if art == Bottaktik.Art.VORRUECKEN and not weg.plane(_ort(), feind):
		art = Bottaktik.Art.HALTEN
	taktik.beginne(art, _takt, platz)


## Hinter etwas Festes, dort nachladen und warten, bis die Wunden heilen
func _ziehe_dich_zurueck(feind: Vector3) -> void:
	var platz: Botdeckung = Botdeckung.suche(_karte, _ort(), feind, 16.0, true)
	if platz == null or not weg.plane(_ort(), platz.ort):
		platz = null
		weg.plane(_ort(), _startplatz_weit_weg(feind))
	taktik.beginne(Bottaktik.Art.RUECKZUG, _takt, platz)


## Der Gegner ist verschwunden: nachsetzen oder die Stelle im Auge behalten
func _verliere_gegner() -> void:
	_sah_gegner = false
	if not sinne.feind_ort.is_finite() or sinne.seit_gesehen() > 15.0:
		_plant_ab = 0
	elif randf() < werte.druck * 0.7 + werte.mut * 0.3:
		_gehe_nach(sinne.feind_ort)
	else:
		_lauere(randf_range(1.0, 1.5 + werte.lauer * 2.5), sinne.feind_ort + Vector3.UP * 1.4)


func _folge_hinweis(h: Botsinne.Hinweis) -> void:
	if h.art == Botsinne.Art.TREFFER:
		_schaue_nach(h.ort + Vector3.UP * 1.5, 1.2)
		if _ich.leben < werte.flucht or randf() < werte.deckung * 0.7:
			_ziehe_dich_zurueck(h.ort)
		else:
			_gehe_nach(h.ort)
		return
	var lust: float = werte.neugier
	if h.art == Botsinne.Art.HILFE:
		lust = werte.hilfe * 0.8
	elif h.art == Botsinne.Art.SCHRITTE:
		lust = maxf(werte.neugier, werte.druck)
	if h.weit < 25.0:
		_schaue_nach(h.ort + Vector3.UP * 1.5, randf_range(0.7, 1.6))
	if randf() < lust:
		_gehe_nach(h.ort)
	elif h.art == Botsinne.Art.SCHRITTE:
		# Er hört jemanden kommen und wartet mit der Waffe im Anschlag
		_lauere(randf_range(1.5, 2.0 + werte.lauer * 2.5), h.ort + Vector3.UP * 1.4)


func _lauere(sekunden: float, blick: Vector3) -> void:
	_lauert_bis = _takt + roundi(sekunden * TAKTE)
	_schaue_nach(blick, sekunden)
	_duckt = randf() < werte.deckung * 0.6
	_plant_ab = 0


func _schaue_nach(punkt: Vector3, sekunden: float) -> void:
	_blickpunkt = punkt
	_blick_bis = _takt + roundi(sekunden * TAKTE)


## Dorthin, wo er am weitesten sieht. Vor einer Wand zu lauern bringt nichts.
func _weiteste_sicht() -> Vector3:
	var auge: Vector3 = _ich.spieler.auge()
	var bester: Vector3 = auge + Vector3(-sin(_gier), 0.0, -cos(_gier)) * 10.0
	var weit: float = 0.0
	var start: float = randf() * TAU
	for i: int in 8:
		var hin: Vector3 = Vector3(sin(start + i * TAU / 8.0), 0.0, cos(start + i * TAU / 8.0))
		for stueck: float in [6.0, 12.0, 24.0]:
			if stueck <= weit or not _karte.freie_sicht(auge, auge + hin * stueck):
				break
			weit = stueck
			bester = auge + hin * stueck
	return bester


# ---------- Schießen ----------
func _kaempfe(e: Eingabe, dt: float) -> void:
	var waffen: Waffenregel = _ich.spieler.waffen
	var zustand: Bewegungszustand = _ich.spieler.bewegung.zustand
	var auge: Vector3 = _ich.spieler.auge()
	var punkt: Vector3 = ziel.spieler.bewegung.zustand.ort + sinne.sichtpunkt
	var weit: float = auge.distance_to(punkt)
	var tempo: float = Vector2(zustand.tempo.x, zustand.tempo.z).length()
	if _takt >= _fehler_neu_ab:
		_fehler_neu_ab = _takt + roundi(NEUER_FEHLER * TAKTE)
		var grad: float = werte.zielfehler(maxf(0.0, (_takt - sinne.feuer_ab) / TAKTE), waffen.waffe().streuung, tempo, zustand.hoehe < 1.5, ziel.spieler.bewegung.zustand.sprintet)
		_fehler_soll = Vector2.from_angle(randf() * TAU) * absf(randfn(0.0, 0.8)) * deg_to_rad(grad)
	_fehler = _fehler.lerp(_fehler_soll, 1.0 - exp(-10.0 * dt))
	var blick: Vector3 = Basis.looking_at(punkt - auge).get_euler()
	_drehe_zu(Vector2(blick.y + _fehler.x, blick.x + _fehler.y), dt)
	# Wer vorrückt, schießt aus der Nähe aus der Hüfte und bleibt schnell
	if weit > (12.0 if taktik.art == Bottaktik.Art.VORRUECKEN else ZIELEN_AB) and not waffen.laedt():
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
			# Ohne Patronen sucht er sich vielleicht einen besseren Platz
			if not taktik.in_deckung():
				taktik.bis = _takt
		return
	if waffen.laedt() or _takt < sinne.feuer_ab or _takt < _pause_bis:
		_drueckte = false
		return
	if Vector2(angle_difference(_gier, blick.y), _nick - blick.x).length() > werte.feuer_ab_winkel:
		return
	e.tasten |= Eingabe.Taste.FEUER
	if not _drueckte:
		e.tasten |= Eingabe.Taste.FEUER_NEU
	_drueckte = not _drueckte or waffen.waffe().dauerfeuer


# ---------- Messer ----------
## Hinlaufen, den Gegner ansehen, zuschlagen
func _greife_mit_messer_an(e: Eingabe, dt: float) -> void:
	taktik.ende()
	_sah_gegner = true
	_lauert_bis = 0
	_duckt = false
	_drueckte = false
	var ort: Vector3 = _ort()
	var hin: Vector3 = _flach(ziel.spieler.bewegung.zustand.ort - ort)
	var tief: float = _ich.spieler.auge().y - (ziel.spieler.bewegung.zustand.ort + sinne.sichtpunkt).y
	var blick: Vector2 = Vector2(atan2(-hin.x, -hin.z), -atan2(tief, maxf(hin.length(), 0.5)))
	_drehe_zu(blick, dt)
	var wohin: Vector3 = hin.normalized() if hin.length() > Botmesser.NAH else Vector3.ZERO
	if wohin != Vector3.ZERO and not weg.ist_frei(ort, wohin):
		if weg.fertig():
			weg.plane(ort, ziel.spieler.bewegung.zustand.ort)
		wohin = weg.richtung(ort)
	_folge_haltung(e)
	_gehe(e, ort, wohin, dt)
	if e.weg.y > 0.7:
		e.tasten |= Eingabe.Taste.SPRINTEN
	e.tasten |= messer.tasten(_takt, absf(angle_difference(_gier, blick.x)) < 0.2)


func _stecke_messer_weg(e: Eingabe) -> void:
	e.tasten |= Waffenregel.TASTEN[_ich.waffe]
	_pause_bis = _takt + roundi(Botmesser.WEGSTECKEN * TAKTE)
	_plant_ab = 0


## Ruhige Minute oder in Deckung: zurück zur ersten Waffe, Magazin füllen
func _lade_nach(e: Eingabe) -> void:
	_drueckte = false
	var waffen: Waffenregel = _ich.spieler.waffen
	var sicher: bool = taktik.in_deckung() and taktik.ist_da and not taktik.ist_oben
	if waffen.laedt() or _rennt_weg() or (sinne.seit_gesehen() < 1.2 and not sicher):
		return
	if waffen.platz != _ich.waffe and waffen.magazine[_ich.waffe] + waffen.vorraete[_ich.waffe] > 0:
		e.tasten |= Eingabe.Taste.PLATZ_1 if _ich.waffe == 0 else Eingabe.Taste.PLATZ_2
	elif waffen.magazine[waffen.platz] < waffen.waffe().magazin * 0.6:
		e.tasten |= Eingabe.Taste.NACHLADEN
	elif _takt < _lauert_bis or (taktik.in_deckung() and taktik.ist_oben):
		e.tasten |= Eingabe.Taste.ZIELEN


func _drehe_zu(soll: Vector2, dt: float) -> void:
	var weit: float = angle_difference(_gier, soll.x)
	var schritt: float = werte.drehtempo * werte.koennen * dt
	# Zum Schluss sanft, sonst zittert der Blick
	_gier = wrapf(_gier + clampf(weit * (1.0 - exp(-14.0 * dt)), -schritt, schritt), -PI, PI)
	_nick = clampf(_nick + clampf((soll.y - _nick) * (1.0 - exp(-14.0 * dt)), -schritt, schritt), Eingabe.NICK_MIN, Eingabe.NICK_MAX)


# ---------- Laufen ----------
func _laufe(e: Eingabe, dt: float) -> void:
	var ort: Vector3 = _ort()
	var wohin: Vector3 = Vector3.ZERO
	if taktik.in_deckung():
		wohin = _laufe_in_deckung(ort)
	elif sinne.kaempft():
		wohin = _laufe_im_gefecht(ort, dt)
	elif _takt >= _lauert_bis:
		_duckt = false
		wohin = weg.richtung(ort)
	_folge_haltung(e)
	_gehe(e, ort, wohin, dt)
	if e.weg.y > 0.7 and (_rennt_weg() or _hat_es_eilig(ort)):
		e.tasten |= Eingabe.Taste.SPRINTEN


## Einen Schritt in diese Richtung, durch Türen und über kleine Hindernisse
func _gehe(e: Eingabe, ort: Vector3, wohin: Vector3, dt: float) -> void:
	match weg.pruefe(ort, wohin, dt):
		Botweg.Ausweg.SPRINGEN:
			e.tasten |= Eingabe.Taste.SPRINGEN
		Botweg.Ausweg.TUER:
			e.tasten |= Eingabe.Taste.BENUTZEN
		Botweg.Ausweg.AUFGEBEN:
			taktik.ende()
			weg.leere()
			_plant_ab = 0
	if wohin == Vector3.ZERO:
		return
	if _takt >= _tuer_ab and weg.tuer_voraus(ort, wohin) != null:
		_tuer_ab = _takt + 40
		e.tasten |= Eingabe.Taste.BENUTZEN
	# In Blickrichtung umrechnen: x = rechts, y = vorn
	var vorn: Vector3 = Vector3(-sin(_gier), 0.0, -cos(_gier))
	e.weg = Vector2(wohin.dot(Vector3(-vorn.z, 0.0, vorn.x)), wohin.dot(vorn)).limit_length(1.0)


## Auf langen Wegen ohne Gegner. Wer gerade nach einem Geräusch schaut, geht langsamer.
func _hat_es_eilig(ort: Vector3) -> bool:
	return ziel == null and _takt >= _blick_bis and sinne.seit_gesehen() > 3.0 and weg.rest(ort) > 12.0


## Dreht dem Gegner den Rücken zu und sprintet. Aus nächster Nähe weicht er lieber schießend zurück.
func _rennt_weg() -> bool:
	return taktik.art == Bottaktik.Art.RUECKZUG and not taktik.ist_da and weg.rest(_ort()) > 1.5 and (ziel == null or _abstand() > 9.0)


func _laufe_im_gefecht(ort: Vector3, dt: float) -> Vector3:
	var weit: float = _abstand()
	match taktik.art:
		Bottaktik.Art.VORRUECKEN:
			_duckt = false
			if weit > maxf(3.0, werte.wunschabstand() * 0.55) and not weg.fertig():
				return weg.richtung(ort)
		Bottaktik.Art.FLANKE:
			_duckt = false
			if not weg.fertig():
				return weg.richtung(ort)
			taktik.bis = _takt
		_:
			# Aus der Entfernung geht er manchmal in die Hocke
			if weit > 18.0 and not _duckt and randf() < werte.deckung * dt * 0.5:
				_duckt = true
			elif weit <= 18.0:
				_duckt = false
			if weit > GEFECHT_BIS and not weg.fertig():
				return weg.richtung(ort)
	return Vector3.ZERO if _duckt else _weiche_aus(ort, weit < werte.wunschabstand() * 0.6)


func _laufe_in_deckung(ort: Vector3) -> Vector3:
	if not taktik.ist_da:
		_duckt = false
		if taktik.art == Bottaktik.Art.RUECKZUG and ziel != null and sinne.kaempft() and not _rennt_weg():
			return _weiche_aus(ort, true)
		var wohin: Vector3 = weg.richtung(ort)
		if wohin == Vector3.ZERO:
			taktik.komm_an(_takt)
		return wohin
	if taktik.deckung == null:
		_duckt = true
		return Vector3.ZERO
	# Der Gegner ist herumgekommen: Diese Deckung schützt nicht mehr
	if ziel != null and not taktik.ist_oben and sinne.kaempft() and ort.distance_to(taktik.deckung.ort) < 0.5 and _ich.spieler.bewegung.zustand.hoehe < 1.3:
		taktik.bis = _takt
		return Vector3.ZERO
	taktik.wechsle(_takt, taktik.art == Bottaktik.Art.RUECKZUG or _ich.spieler.waffen.laedt())
	_duckt = not taktik.ist_oben
	var platz: Vector3 = taktik.deckung.auslug if taktik.ist_oben else taktik.deckung.ort
	var hin: Vector3 = _flach(platz - ort)
	return hin.normalized() if hin.length() > 0.25 else Vector3.ZERO


## Im Gefecht seitlich laufen, wenn es zu nah ist auch rückwärts. Nie gegen Wände und nie von Kanten.
func _weiche_aus(ort: Vector3, zurueck: bool) -> Vector3:
	var hin: Vector3 = _flach(sinne.feind_ort - ort).normalized()
	if _takt >= _seite_bis:
		_seite_bis = _takt + randi_range(40, 95)
		if randf() < 0.5:
			_seite = -_seite
	var quer: Vector3 = Vector3(-hin.z, 0.0, hin.x) * _seite
	for wohin: Vector3 in [(quer - hin * (1.0 if zurueck else 0.2)).normalized(), (-quer - hin * 0.2).normalized()]:
		if weg.ist_frei(ort, wohin):
			return wohin
		_seite = -_seite
	return Vector3.ZERO


## Die Taste schaltet um, deshalb nur drücken, wenn die Haltung nicht stimmt. Aus vollem Lauf würde er rutschen.
func _folge_haltung(e: Eingabe) -> void:
	var z: Bewegungszustand = _ich.spieler.bewegung.zustand
	if _takt < _duck_ab or z.rutscht or z.sprintet or z.klettert:
		return
	if (z.haltung == Bewegung.Haltung.DUCKEN) != _duckt:
		_duck_ab = _takt + 15
		e.tasten |= Eingabe.Taste.DUCKEN


func _gehe_nach(ort: Vector3) -> void:
	_lauert_bis = 0
	if weg.plane(_ort(), ort):
		_plant_ab = _takt + randi_range(270, 390)


func _plane(gegner: Array[Teilnehmer], freunde: Array[Teilnehmer]) -> void:
	_plant_ab = _takt + randi_range(270, 390)
	var ort: Vector3 = _ort()
	for versuch: int in 4:
		if weg.plane(ort, _vorhaben(ort, gegner, freunde, versuch)) and weg.rest(ort) > 1.5:
			break


## Wohin? Meist zu einem der näheren Gegner, Hilfsbereite auch zum Team, manchmal ein Rundgang.
## Vorsichtige machen öfter einen Rundgang als Stürmische.
func _vorhaben(ort: Vector3, gegner: Array[Teilnehmer], freunde: Array[Teilnehmer], versuch: int) -> Vector3:
	if versuch == 0 and not freunde.is_empty() and randf() < werte.hilfe * 0.3:
		var f: Vector3 = _einer_der_naechsten(ort, freunde)
		if f.distance_to(ort) > 12.0:
			return f
	if versuch < 2 and not gegner.is_empty() and randf() < 0.6 + 0.35 * maxf(werte.druck, werte.neugier):
		return _einer_der_naechsten(ort, gegner) + Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
	return _karte.startplatz(randi() % _karte.anzahl_startplaetze()).origin


func _einer_der_naechsten(ort: Vector3, leute: Array[Teilnehmer]) -> Vector3:
	var liste: Array[Teilnehmer] = leute.duplicate()
	liste.sort_custom(func(a: Teilnehmer, b: Teilnehmer) -> bool:
		return a.spieler.position.distance_squared_to(ort) < b.spieler.position.distance_squared_to(ort))
	return liste[randi() % mini(3, liste.size())].spieler.bewegung.zustand.ort


## Der entfernteste von einigen zufälligen Plätzen, gemessen am Gegner
func _startplatz_weit_weg(gefahr: Vector3) -> Vector3:
	var ort: Vector3 = _ort()
	var bester: Vector3 = ort
	for i: int in 5:
		var platz: Vector3 = _karte.startplatz(randi() % _karte.anzahl_startplaetze()).origin
		if platz.distance_to(ort) < 35.0 and platz.distance_to(gefahr) > bester.distance_to(gefahr):
			bester = platz
	return bester


# ---------- Blicken ----------
## Ohne Gegner im Blick: zu einem Geräusch, zur Stelle, wo er ihn zuletzt sah, sonst in Laufrichtung.
func _blick_ohne_ziel() -> Vector2:
	if _rennt_weg():
		return _laufrichtung(0.0)
	if taktik.in_deckung() and taktik.ist_da and sinne.feind_ort.is_finite():
		return _blick_auf(sinne.feind_ort + Vector3.UP * 1.4)
	if _takt < _blick_bis:
		return _blick_auf(_blickpunkt)
	if sinne.seit_gesehen() < 0.5:
		return _blick_auf(sinne.feind_ort + Vector3.UP * 1.4)
	if _takt >= _umschau_ab:
		_umschau_ab = _takt + randi_range(50, 140)
		_umschau = randf_range(-0.7, 0.7) if randf() < 0.6 else 0.0
	return _laufrichtung(0.0 if _hat_es_eilig(_ort()) else _umschau)


func _blick_auf(punkt: Vector3) -> Vector2:
	var hin: Vector3 = punkt - _ich.spieler.auge()
	if hin.length() < 1.0 or absf(hin.normalized().y) > 0.98:
		return Vector2(_gier, 0.0)
	var blick: Vector3 = Basis.looking_at(hin).get_euler()
	return Vector2(blick.y, clampf(blick.x, -0.6, 0.6))


func _laufrichtung(daneben: float) -> Vector2:
	var wohin: Vector3 = weg.richtung(_ort())
	return Vector2(atan2(-wohin.x, -wohin.z) + daneben, 0.0) if wohin != Vector3.ZERO else Vector2(_gier, 0.0)


func _ort() -> Vector3:
	return _ich.spieler.bewegung.zustand.ort


func _abstand() -> float:
	return _ort().distance_to(sinne.feind_ort)


static func _flach(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
