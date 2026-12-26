class_name Botsinne
extends RefCounted
## Was ein Bot weiß: wen er sieht, was er hört, wer ihn getroffen hat und wo ein Gegner zuletzt war.
## Gehörtes ist ungenau, je weiter weg, desto mehr. Durch Wände sieht er nichts.

enum Art { SCHUSS, SCHRITTE, HILFE, TREFFER }


class Hinweis:
	var art: Art
	var ort: Vector3
	var weit: float


const TAKTE: float = 60.0
## Alle so viele Takte schaut er sich um. Jeder Bot in einem anderen Takt.
const SICHT_ALLE: int = 6
## Auf ein Geräusch achtet er höchstens so oft, sonst käme er vor lauter Schüssen zu nichts.
const HINWEIS_PAUSE: float = 2.5
const UNSCHARF: float = 0.12
const RUFWEITE: float = 35.0

## Gegner, den er gerade sieht, sonst null
var ziel: Teilnehmer
## Sichtbare Stelle am Gegner, vom Boden unter ihm aus
var sichtpunkt: Vector3
## Takt, ab dem er auf ihn reagiert, und Takt, ab dem er schießen darf
var bemerkt_ab: int = 0
var feuer_ab: int = 0
## Letzter Gegner. Gilt, solange er sich an ihn erinnert.
var feind_ort: Vector3 = Vector3.INF
var gesehen_um: int = -10000
var getroffen_von: Teilnehmer
var getroffen_um: int = -10000

var _ich: Teilnehmer
var _karte: Karte
var _werte: Botwerte
var _takt: int = 0
var _letzter: Teilnehmer
var _hinweis: Hinweis
var _hinweis_ab: int = 0
## Nummer eines Gegners -> Takt, in dem er ihn zuletzt sah oder schießen hörte
var _bekannt: Dictionary[int, int] = {}


func _init(ich: Teilnehmer, karte: Karte, werte: Botwerte) -> void:
	_ich = ich
	_karte = karte
	_werte = werte


func vergiss() -> void:
	ziel = null
	feind_ort = Vector3.INF
	gesehen_um = -10000
	getroffen_von = null
	getroffen_um = -10000
	_letzter = null
	_hinweis = null
	_bekannt.clear()


## Jeden Takt. gegner = lebende Gegner in der Runde
func nimm_wahr(takt: int, gier: float, gegner: Array[Teilnehmer], freunde: Array[Teilnehmer]) -> void:
	_takt = takt
	if (takt + _ich.nr) % SICHT_ALLE == 0 or (ziel != null and not ziel.lebt()):
		_schaue(gier, gegner, freunde)
		if ziel == null:
			_lausche(gegner)


func kaempft() -> bool:
	return ziel != null and _takt >= bemerkt_ab


func seit_gesehen() -> float:
	return (_takt - gesehen_um) / TAKTE


func seit_getroffen() -> float:
	return (_takt - getroffen_um) / TAKTE


## So viele andere Gegner weiß er in der Nähe. Ohne Teams halten sie nicht zusammen und zählen deshalb nicht.
func weitere_gegner() -> int:
	if _ich.team == 0:
		return 0
	var anzahl: int = 0
	for nr: int in _bekannt:
		if _takt - _bekannt[nr] < 4.0 * TAKTE and (_letzter == null or nr != _letzter.nr):
			anzahl += 1
	return anzahl


## Das neueste Geräusch, genau einmal. Sonst null.
func nimm_hinweis() -> Hinweis:
	var h: Hinweis = _hinweis
	_hinweis = null
	return h


# ---------- Sehen ----------
func _schaue(gier: float, gegner: Array[Teilnehmer], freunde: Array[Teilnehmer]) -> void:
	var auge: Vector3 = _ich.spieler.auge()
	var vorn: Vector3 = Vector3(-sin(gier), 0.0, -cos(gier))
	var liste: Array = []
	for g: Teilnehmer in gegner:
		var hin: Vector3 = g.spieler.auge() - auge
		var weit: float = hin.length()
		var getroffen: bool = g == getroffen_von and seit_getroffen() < 1.5
		var hinten: bool = Vector3(hin.x, 0.0, hin.z).normalized().dot(vorn) < -0.1
		if weit > _werte.sichtweite or (hinten and weit > _werte.rueckenweite and not getroffen):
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
				sichtpunkt = punkt - z.ort
				break
		if ziel != null:
			break
	if ziel == null:
		return
	if ziel != vorher:
		_bemerke(auge.distance_to(ziel.spieler.auge()))
		_rufe(freunde)
	_letzter = ziel
	gesehen_um = _takt
	feind_ort = ziel.spieler.bewegung.zustand.ort
	_bekannt[ziel.nr] = _takt


## Erst bemerken, dann anlegen, dann schießen. Taucht derselbe Gegner gleich wieder auf, geht das Anlegen schneller.
func _bemerke(weit: float) -> void:
	var warten: float = _werte.reaktion * randf_range(0.7, 1.2)
	if seit_gesehen() < 1.5 or seit_getroffen() < 1.5:
		warten *= _werte.reaktion_im_gefecht
	bemerkt_ab = _takt + roundi(warten * TAKTE)
	var anlegen: float = (_werte.anlegen + _werte.anlegen_je_meter * minf(weit, 60.0)) / _werte.koennen * randf_range(0.8, 1.3)
	if ziel == _letzter and seit_gesehen() < 5.0:
		anlegen *= 0.6
	feuer_ab = bemerkt_ab + roundi(anlegen * TAKTE)


## Sagt Bots im eigenen Team in der Nähe, wo der Gegner steht.
func _rufe(freunde: Array[Teilnehmer]) -> void:
	var ort: Vector3 = _ich.spieler.bewegung.zustand.ort
	for f: Teilnehmer in freunde:
		if f.bot != null and f.spieler.bewegung.zustand.ort.distance_to(ort) < RUFWEITE:
			f.bot.sinne.melde(Art.HILFE, ziel.spieler.bewegung.zustand.ort)


# ---------- Hören ----------
## Ein Schuss ist gefallen, von einem Gegner oder aus dem eigenen Team.
func hoere_schuss(schuetze: Teilnehmer, gegner: bool) -> void:
	var ort: Vector3 = schuetze.spieler.bewegung.zustand.ort
	if ort.distance_to(_ich.spieler.bewegung.zustand.ort) > _werte.hoerweite:
		return
	if gegner:
		_bekannt[schuetze.nr] = _takt
	melde(Art.SCHUSS if gegner else Art.HILFE, ort)


func spuere(taeter: Teilnehmer) -> void:
	getroffen_von = taeter
	getroffen_um = _takt
	_bekannt[taeter.nr] = _takt
	_hinweis_ab = 0
	melde(Art.TREFFER, taeter.spieler.bewegung.zustand.ort)
	if ziel == null and _hinweis != null:
		feind_ort = _hinweis.ort


func melde(art: Art, ort: Vector3) -> void:
	if ziel != null or _takt < _hinweis_ab:
		return
	_hinweis_ab = _takt + roundi(HINWEIS_PAUSE * TAKTE)
	_hinweis = Hinweis.new()
	_hinweis.art = art
	_hinweis.weit = ort.distance_to(_ich.spieler.bewegung.zustand.ort)
	var daneben: float = _hinweis.weit * UNSCHARF
	_hinweis.ort = ort + Vector3(randf_range(-daneben, daneben), 0.0, randf_range(-daneben, daneben))


## Schritte in der Nähe. Wer geduckt schleicht oder steht, ist nicht zu hören.
func _lausche(gegner: Array[Teilnehmer]) -> void:
	if _takt < _hinweis_ab:
		return
	for g: Teilnehmer in gegner:
		var weit: float = schrittweite(g.spieler.bewegung.zustand, _werte)
		var abstand: float = g.spieler.position.distance_to(_ich.spieler.position)
		if abstand > weit:
			continue
		if abstand < weit * _werte.hoerweite_hinter_wand or _karte.freie_sicht(_ich.spieler.auge(), g.spieler.auge()):
			melde(Art.SCHRITTE, g.spieler.bewegung.zustand.ort)
			return


static func schrittweite(z: Bewegungszustand, werte: Botwerte) -> float:
	var tempo: float = Vector2(z.tempo.x, z.tempo.z).length()
	if not z.am_boden or z.hoehe < 1.5 or tempo < 2.0:
		return 0.0
	return werte.hoerweite_sprint if tempo > 5.5 else werte.hoerweite_gehen
