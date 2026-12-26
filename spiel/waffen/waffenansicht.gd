class_name Waffenansicht
extends Node3D
## Waffe und Hände vor der Kamera: Halten, Zielen, Rückstoß, Nachladen, Wechseln. Nur Bild,
## die Regeln stehen in waffenregel.gd.

signal klang(name: StringName)
## Beim Nachladen fallen leere Hülsen heraus.
signal huelsen_fallen(anzahl: int)

## Eigener Bildwinkel der Waffe, damit sie bei jedem Sichtfeld gleich aussieht
const BILDWINKEL: float = 54.0
## Drückt die Waffe im Tiefenpuffer nach vorn, so steckt sie nie in einer Wand.
const TIEFE: float = 0.35
const SENKEN: float = 0.14
const HEBEN: float = 0.34
const BLITZDAUER: float = 0.04
## Zum Hinlegen und Aufstehen stützt sich die linke Hand am Boden ab: Handgelenk vor dem Auge, Richtung der Finger und der Handfläche.
const STUETZ_ORT: Vector3 = Vector3(-0.14, -0.21, -0.42)
const STUETZ_FINGER: Vector3 = Vector3(0.0, 0.1, -1.0)
const STUETZ_FLAECHE: Vector3 = Vector3(0.15, -0.94, 0.3)
## So lange ist ein leeres Magazin beim Fallen zu sehen.
const FALLDAUER: float = 0.9
## Ellbogen vor dem Auge, aus der Hüfte und beim Zielen
const ELLBOGEN_RECHTS: Vector3 = Vector3(0.26, -0.56, 0.00)
const ELLBOGEN_RECHTS_ZIELEN: Vector3 = Vector3(0.25, -0.60, -0.08)
const ELLBOGEN_LINKS: Vector3 = Vector3(-0.20, -0.56, -0.02)
const ELLBOGEN_LINKS_ZIELEN: Vector3 = Vector3(-0.25, -0.57, -0.10)
## Weiter knickt das Handgelenk nicht.
const KNICK: float = 0.6


## Je Platz eine
var _stuecke: Array[Waffenmodell] = []
var _gezeigt: int = 0
var _wechsel: float = 1.0
var _plan: Ladeplan
var _im_fernrohr: bool = false
var _plan_k: float = 0.0
var _laden: float = 0.0
var _letzte_haltung: Transform3D = Transform3D.IDENTITY

var _zurueck: Feder = Feder.new(260.0, 24.0)
var _hoch: Feder = Feder.new(210.0, 19.0)
var _seite: Feder = Feder.new(170.0, 17.0)
var _rollen: Feder = Feder.new(190.0, 14.0)
var _traege_x: Feder = Feder.new(120.0, 15.0)
var _traege_y: Feder = Feder.new(120.0, 15.0)
## Absprung und Landung: Höhe und Neigung
var _landung: Feder = Feder.new(130.0, 15.0)
var _landung_dreh: Feder = Feder.new(110.0, 13.0)
var _luft: float = 0.0
var _am_boden: bool = true
## Die Waffe hinkt der Körperhöhe federnd nach.
var _hub: Feder = Feder.new(150.0, 13.0)
## Haltungswechsel, daraus liest auch die Kamera ihre Neigung.
var haltung: Haltungsbild = Haltungsbild.new()
var _eile: float = 0.0
var _ansehen: Ansehen = Ansehen.new()
var _fallende: Array[Node3D] = []
var _sprint: float = 0.0
var _hueftschuss: Hueftschuss = Hueftschuss.new()
var _duck: float = 0.0
var _seit_schuss: float = 9.0
## Laufende Bewegung des Messers, siehe Messerbahn
var _bahn: int = 0
var _seit_hieb: float = 9.0
var _zeit: float = 0.0
var _gier_alt: float = 0.0
var _nick_alt: float = 0.0
var _blitze: Array[Texture2D] = [
	preload("res://assets/texturen/muendungsfeuer_1.png"), preload("res://assets/texturen/muendungsfeuer_2.png"),
	preload("res://assets/texturen/muendungsfeuer_3.png"),
]

@onready var _traeger: Node3D = $Traeger
@onready var _feuer: MeshInstance3D = $Traeger/Feuer
@onready var _feuerlicht: OmniLight3D = $Traeger/Feuerlicht
@onready var _punkt: MeshInstance3D = $Traeger/Leuchtpunkt
@onready var _funken: Funken = $Traeger/Funken


func _ready() -> void:
	for knoten: GeometryInstance3D in [_feuer, _punkt, _funken]:
		_vor_die_kamera(knoten.material_override as BaseMaterial3D)
	_feuer.hide()
	_feuerlicht.hide()
	_punkt.hide()
	_ansehen.klang.connect(klang.emit)
	_ansehen.funke.connect(_zeige_funke)


## Holt die getragenen Waffen hervor und zeigt die am genannten Platz. Kommt vor allem anderen.
func ruest_aus(traegt: Array[int], platz: int) -> void:
	if _stuecke.map(func(s: Waffenmodell) -> int: return s.nummer) != traegt:
		for s: Waffenmodell in _stuecke:
			s.queue_free()
		_stuecke.clear()
		for nr: int in traegt:
			_baue(nr)
	setze(platz)


## Der Blick geht durch das Fernrohr. Beim Absetzen bleibt es noch einen Moment vor dem Auge.
func durchs_fernrohr() -> bool:
	return _im_fernrohr


## Bauart der Waffe, die gerade zu sehen ist
func art() -> Bauart:
	return _stuecke[_gezeigt].art


func _baue(nr: int) -> void:
	var s: Waffenmodell = Waffenmodell.baue(nr, Waffenmodell.HAENDE_ICH)
	_traeger.add_child(s)
	for netz: Node in s.find_children("*", "MeshInstance3D", true, false):
		var bild: MeshInstance3D = netz
		bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i: int in bild.mesh.get_surface_count():
			var stoff: BaseMaterial3D = bild.mesh.surface_get_material(i).duplicate()
			_vor_die_kamera(stoff)
			bild.set_surface_override_material(i, stoff)
	s.hide()
	_stuecke.append(s)


static func _vor_die_kamera(stoff: BaseMaterial3D) -> void:
	stoff.use_fov_override = true
	stoff.fov_override = BILDWINKEL
	stoff.use_z_clip_scale = true
	stoff.z_clip_scale = TIEFE


## Zeigt diese Waffe sofort.
func setze(platz: int) -> void:
	_gezeigt = platz
	_hueftschuss = Hueftschuss.new()
	for i: int in _stuecke.size():
		_stuecke[i].visible = i == platz
	_punkt.visible = false
	_plan = null
	_ansehen.beende()
	for magazin: Node3D in _fallende:
		magazin.queue_free()
	_fallende.clear()


## Waffe oder Messer ansehen. Falsch, wenn gerade etwas anderes läuft.
func sieh_an(waffen: Waffenregel) -> bool:
	if _ansehen.laeuft or waffen.laedt() or waffen.zielt or waffen.platz != _gezeigt or _wechsel < SENKEN + HEBEN or _seit_hieb < Messerbahn.DAUER[_bahn]:
		return false
	_ansehen.beginne(_stuecke[_gezeigt].waffe)
	return true


func sieht_an() -> bool:
	return _ansehen.laeuft and not _ansehen.bricht_ab


## Ein Schuss ist gefallen.
func schiesse(zielen: float) -> void:
	_ansehen.brich_ab()
	var s: Vector4 = art().stoss
	_zurueck.tempo += s[0] * randf_range(0.9, 1.1)
	_hoch.tempo += s[1] * randf_range(0.85, 1.15)
	_seite.tempo += s[2] * randf_range(-1.0, 1.0)
	_rollen.tempo += s[3] * randf_range(-1.0, 1.0)
	_seit_schuss = 0.0
	if _sprint > 0.08:
		_hueftschuss.lege_an()
		_sprint *= 0.2
	_hueftschuss.schiesse(art(), randf())
	var groesse: float = art().blitz * randf_range(0.8, 1.2) * lerpf(1.0, 0.7, zielen)
	(_feuer.material_override as StandardMaterial3D).albedo_texture = _blitze.pick_random()
	_feuer.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.0, randf() * TAU)).scaled(Vector3.ONE * groesse), _marke(&"muendung") + Vector3(0, 0, -0.03))
	_feuerlicht.position = _marke(&"muendung") + Vector3(0, 0.02, -0.12)
	_feuerlicht.light_energy = randf_range(2.2, 3.2)


## Das Messer holt aus. bahn = HIEB_1, HIEB_2 oder STICH
func schlage(bahn: int) -> void:
	_ansehen.brich_ab()
	_bahn = bahn
	_seit_hieb = 0.0
	_sprint *= 0.2


## Mündung und Auswurf dort in der Welt, wo man sie durch den eigenen Bildwinkel der Waffe sieht.
func ort_in_der_welt(marke: StringName) -> Vector3:
	var kamera: Camera3D = get_parent()
	var p: Vector3 = transform * _traeger.transform * _marke(marke)
	var faktor: float = tan(deg_to_rad(kamera.fov) * 0.5) / tan(deg_to_rad(BILDWINKEL) * 0.5)
	return kamera.global_transform * Vector3(p.x * faktor, p.y * faktor, p.z)


func _marke(name: StringName) -> Vector3:
	return _stuecke[_gezeigt].marke(name)


func bild(dt: float, wer: Steuerung, anteil: float) -> void:
	var waffen: Waffenregel = wer.spieler.waffen
	var z: Bewegungszustand = wer.spieler.bewegung.zustand
	_zeit += dt
	_seit_schuss += dt
	_seit_hieb += dt
	_fuehre_wechsel(dt, waffen.platz)
	var s: Waffenmodell = _stuecke[_gezeigt]
	var leer: bool = waffen.magazine[_gezeigt] == 0 and waffen.platz == _gezeigt
	_fuehre_nachladen(dt, s, waffen, anteil)
	if _plan != null or waffen.zielt or wer.sicht.zielen > 0.02 or waffen.platz != _gezeigt:
		_ansehen.brich_ab()
	_ansehen.schritt(dt)
	haltung.schritt(dt, z.hoehe, z.rutscht)
	_lege_traeger(dt, s, wer, z)
	s.bewege_teile(_plan, _plan_k, leer, _seit_schuss)
	if _plan == null:
		s.loese_hand(_laden)
	var zur_waffe: Transform3D = _traeger.transform.affine_inverse()
	_ansehen.bewege(s, zur_waffe)
	_stuetze_ab(s, zur_waffe, smoothstep(0.0, 1.0, wer.sicht.zielen))
	_lass_fallen(dt)
	_funken.schritt(dt)
	_richte_aermel(s, wer.sicht.zielen)
	_feuer.visible = _seit_schuss < BLITZDAUER
	_feuerlicht.visible = _feuer.visible
	_setze_leuchtpunkt(s)
	_im_fernrohr = s.waffe.fernrohr and waffen.platz == _gezeigt and (waffen.zielt or (_im_fernrohr and wer.sicht.zielen > 0.04))
	_traeger.visible = not _im_fernrohr


func _fuehre_wechsel(dt: float, platz: int) -> void:
	if platz != _gezeigt and _wechsel >= SENKEN:
		_wechsel = 0.0 if _wechsel >= SENKEN + HEBEN else SENKEN - clampf(_wechsel - SENKEN, 0.0, SENKEN)
		_seit_hieb = 9.0
		if _stuecke[platz].waffe.ist_nahkampf():
			klang.emit(&"messer_ziehen")
	_wechsel += dt
	if platz != _gezeigt and _wechsel >= SENKEN:
		setze(platz)


func _fuehre_nachladen(dt: float, s: Waffenmodell, waffen: Waffenregel, anteil: float) -> void:
	var laedt: bool = waffen.laedt() and waffen.platz == _gezeigt
	if laedt:
		var takt: float = 1.0 / Engine.physics_ticks_per_second
		var k: float = clampf(1.0 - (waffen.laden_rest - anteil * takt) / waffen.laden_dauer, 0.0, 1.0)
		if _plan == null or k < _plan_k - 0.2:
			var folge: bool = _plan != null
			_plan = Ladeplan.fuer(s.waffe, waffen.magazine[_gezeigt] > 0)
			_plan.folge = folge
			_plan.abwurf = waffen.magazine[_gezeigt] == 0 and s.waffe.ladeart != &"kasten"
			_plan_k = 0.0
		var liste: Dictionary[float, StringName] = _plan.klaenge()
		for punkt: float in liste:
			if punkt > _plan_k and punkt <= k:
				klang.emit(liste[punkt])
				if liste[punkt] == &"laden_raus" and _plan.abwurf:
					_wirf_magazin(s)
		var huelsen: Dictionary[float, int] = _plan.auswurf()
		for punkt: float in huelsen:
			if punkt > _plan_k and punkt <= k:
				huelsen_fallen.emit(huelsen[punkt])
		_plan_k = maxf(k, _plan_k)
		_letzte_haltung = _plan.haltung(_plan_k)
	else:
		_plan = null
		_plan_k = 0.0
	_laden += ((1.0 if laedt else 0.0) - _laden) * (1.0 - exp(-16.0 * dt))


func _lege_traeger(dt: float, s: Waffenmodell, wer: Steuerung, z: Bewegungszustand) -> void:
	var ziel: float = smoothstep(0.0, 1.0, wer.sicht.zielen)
	var frei: float = 1.0 - ziel
	var ruhig: float = 1.0 - 0.9 * ziel
	var schwung: float = wer.schwung() if Einstellungen.kopfwippen else 0.0
	_hueftschuss.schritt(dt, s.art, _plan != null)
	var anschlag: float = _hueftschuss.anschlag
	var rennt: float = wer.spieler.bewegung.anlauf_anteil() if z.sprintet else 0.0
	rennt *= frei
	_eile += (rennt - _eile) * (1.0 - exp(-9.0 * dt))
	rennt *= (1.0 - anschlag) * (1.0 - _laden) * (1.0 - haltung.rutsch)
	# Zum Ansehen kommt die Waffe auch im Lauf nach vorn
	if sieht_an():
		_sprint *= exp(-8.0 * dt)
	else:
		_sprint += (rennt - _sprint) * (1.0 - exp(-(22.0 if anschlag > 0.5 else 11.0) * dt))
	_duck += (haltung.ducken - _duck) * (1.0 - exp(-10.0 * dt))

	# Beim Umsehen hinkt die Waffe leicht nach
	var gier: float = clampf(angle_difference(_gier_alt, wer.gier) / maxf(dt, 0.001), -7.0, 7.0)
	var nick: float = clampf((wer.nick - _nick_alt) / maxf(dt, 0.001), -5.0, 5.0)
	_gier_alt = wer.gier
	_nick_alt = wer.nick
	var ty: float = _traege_y.schritt(dt, -gier * 0.016)
	var tx: float = _traege_x.schritt(dt, -nick * 0.015)
	_federe_landung(dt, z.am_boden)
	var hub: float = _hub.schritt(dt, -clampf(haltung.hub, -4.0, 4.0) * 0.011) * frei
	var zurueck: float = _zurueck.schritt(dt)
	var hoch: float = _hoch.schritt(dt)
	var seite: float = _seite.schritt(dt)
	var rollen: float = _rollen.schritt(dt)

	var g: float = schwung * ruhig * (1.0 - 0.45 * anschlag * frei)
	var lauf: float = 1.0 + maxf(_sprint, _eile * 0.45) * 1.5
	var ph: float = wer.phase
	var atem: float = _zeit * 1.55
	var still: float = (1.0 - minf(schwung, 1.0) * 0.6) * lerpf(1.0, 0.22, ziel)
	var wechsel: float = smoothstep(0.0, 1.0, _wechsel / SENKEN) if _wechsel < SENKEN else 1.0 - smoothstep(0.0, 1.0, (_wechsel - SENKEN) / HEBEN)

	var dreh: Vector3 = Vector3(
		sin(atem) * 0.0055 * still + cos(ph * 2.0) * 0.007 * g * lauf + tx * (0.35 + 0.65 * frei) + _landung_dreh.wert * ruhig,
		sin(atem * 0.53 + 1.0) * 0.0045 * still + sin(ph) * 0.012 * g * lauf + ty * (0.35 + 0.65 * frei),
		sin(ph + 0.6) * 0.016 * g * lauf + ty * 0.9 * frei
	)
	dreh += Vector3(hoch * (1.0 - 0.62 * ziel), seite * (1.0 - 0.6 * ziel), rollen * (1.0 - 0.55 * ziel))
	dreh += Vector3(0.02, 0.045 * (1.0 - _sprint), -0.03 + _duck * 0.16) * frei
	dreh += _hueftschuss.dreh * frei
	# Sprint: Gewehr quer vor den Körper, Pistole nach oben
	dreh += Vector3(-0.34, 0.88, 0.22) * _sprint if s.art.gewehr else Vector3(0.62, 0.22, 0.1) * _sprint
	dreh += Vector3(-0.75, 0.0, 0.25) * wechsel
	# Haltungswechsel: Zum Liegen zieht die rechte Hand die Waffe an die Brust, beim Robben schaukelt sie von Ellbogen zu Ellbogen
	var kurz: bool = not s.art.gewehr
	var weg: float = (1.0 - _laden) * (1.0 - _ansehen.anteil) * frei
	var nieder: float = haltung.stuetz * (1.0 - 0.8 * anschlag) * weg
	var rutsch: float = haltung.rutsch * (1.0 - 0.6 * anschlag) * weg
	var robbt: float = haltung.liegen * clampf(Vector2(z.tempo.x, z.tempo.z).length() / 0.9, 0.0, 1.0) * frei * (1.0 - anschlag) if z.am_boden else 0.0
	var messer: bool = s.waffe.ist_nahkampf()
	dreh += Vector3(hub * 1.5 + nieder * (0.1 if messer else 0.2), nieder * (0.12 if kurz else 0.34) + rutsch * 0.08, nieder * (0.2 if kurz else 0.3) + rutsch * (0.12 if messer else 0.24))
	dreh += Vector3(-0.05 * absf(sin(ph)), 0.05 * cos(ph), 0.13 * sin(ph)) * robbt
	dreh += _ansehen.dreh

	var ort: Vector3 = s.art.huefte
	ort += Vector3(sin(ph) * 0.0085 * g * lauf, (0.6 - absf(cos(ph))) * 0.0095 * g * lauf, 0.0)
	ort += Vector3(ty * 0.10 - _duck * 0.03, sin(atem) * 0.0022 * still + _duck * 0.018 - tx * 0.07 + hub, 0.0)
	ort += (Vector3(-0.075, -0.045, -0.02) if s.art.gewehr else Vector3(-0.02, -0.03, -0.02)) * _sprint
	ort += Vector3(-0.035, -0.045, 0.03 if kurz else 0.07) * nieder + Vector3(-0.03, -0.012, 0.02) * rutsch
	ort += Vector3(sin(ph) * 0.022, -0.016 * (1.0 - absf(cos(ph))), 0.0) * robbt
	ort += _hueftschuss.ort + _ansehen.ort
	ort.y -= wechsel * 0.16

	if messer:
		var hieb: PackedVector3Array = Messerbahn.bei(_bahn, _seit_hieb)
		dreh += Messerbahn.RUHE + hieb[0]
		ort += hieb[1]
		var hand: float = maxf(dreh.x, Messerbahn.HAND_HOECHSTENS)
		s.kippe_waffe(dreh.x - hand)
		dreh.x = hand

	var basis_neu: Basis = Basis.from_euler(dreh)
	if _laden > 0.001:
		basis_neu *= Basis.IDENTITY.slerp(_letzte_haltung.basis.orthonormalized(), _laden)
		ort += _letzte_haltung.origin * _laden
	# Im Visier liegt der Visierpunkt genau auf der Blickachse, auch während der Rückstoß dreht
	var im_visier: Vector3 = Vector3(0.0, 0.0, -s.art.auge) - basis_neu * s.marke(&"visier")
	ort = ort.lerp(im_visier, ziel)
	ort.z += zurueck * lerpf(1.0, 0.65, ziel)
	ort.y += _landung.wert * lerpf(1.0, 0.3, ziel)
	_traeger.transform = Transform3D(basis_neu, ort)


## Beim Absprung hebt sich die Waffe, bei der Landung sackt sie durch, nach langem Fall stärker.
func _federe_landung(dt: float, am_boden: bool) -> void:
	if am_boden and not _am_boden:
		var wucht: float = clampf(_luft * 1.6, 0.15, 1.0)
		_landung.tempo -= 0.75 * wucht
		_landung_dreh.tempo -= 2.2 * wucht
	elif _am_boden and not am_boden:
		_landung.tempo += 0.16
		_landung_dreh.tempo += 0.5
	_luft = 0.0 if am_boden else _luft + dt
	_am_boden = am_boden
	_landung.schritt(dt)
	_landung_dreh.schritt(dt, 0.0 if am_boden else 0.05)


func _stuetze_ab(s: Waffenmodell, zur_waffe: Transform3D, ziel: float) -> void:
	var nieder: float = haltung.stuetz * (1.0 - _laden) * (1.0 - 0.8 * _hueftschuss.anschlag) * (1.0 - _ansehen.anteil) * (1.0 - ziel)
	if s.links == null or nieder < 0.02:
		return
	var hand: Transform3D = s.lose_hand(zur_waffe, STUETZ_ORT, STUETZ_FINGER, STUETZ_FLAECHE) * Transform3D(Basis.IDENTITY, -s.art.hand)
	s.links.transform = s.links.transform.interpolate_with(hand, smoothstep(0.0, 1.0, nieder * 1.5))


## Das leere Magazin fällt aus dem Schacht, die Hand holt schon das neue.
func _wirf_magazin(s: Waffenmodell) -> void:
	if not s.teile.has(&"magazin"):
		return
	var magazin: Node3D = s.teile[&"magazin"].duplicate()
	add_child(magazin)
	magazin.transform = _traeger.transform * s.ruhe[&"magazin"]
	magazin.show()
	magazin.set_meta(&"tempo", _traeger.basis * Vector3(0.0, -0.7, 0.05))
	magazin.set_meta(&"zeit", 0.0)
	_fallende.append(magazin)


func _lass_fallen(dt: float) -> void:
	for magazin: Node3D in _fallende.duplicate():
		var tempo: Vector3 = magazin.get_meta(&"tempo") + Vector3.DOWN * 9.0 * dt
		var zeit: float = magazin.get_meta(&"zeit") + dt
		magazin.set_meta(&"tempo", tempo)
		magazin.set_meta(&"zeit", zeit)
		magazin.position += tempo * dt
		magazin.rotate_object_local(Vector3.RIGHT, 1.6 * dt)
		if zeit > FALLDAUER:
			_fallende.erase(magazin)
			magazin.queue_free()


## Entladung am Energiegewehr: an der Zelle in der Hand oder von hinten nach vorn über den Lauf
func _zeige_funke(stelle: StringName) -> void:
	var s: Waffenmodell = _stuecke[_gezeigt]
	var ort: Vector3 = Vector3(randf_range(-0.03, 0.03), 0.03, randf_range(-0.45, 0.05))
	if stelle == &"magazin":
		ort = s.teile[&"magazin"].position + Vector3(randf_range(-0.02, 0.02), randf_range(-0.09, -0.02), randf_range(-0.03, 0.03))
	_funken.zuende(ort)


## Die Ellbogen bleiben am Körper und geben beim Rückstoß nur etwas nach, die Unterarme folgen den Händen.
func _richte_aermel(s: Waffenmodell, zielen: float) -> void:
	var zur_waffe: Transform3D = _traeger.transform.affine_inverse()
	if s.waffe.ist_nahkampf():
		var ellbogen: Vector3 = Transform3D(Basis.from_euler(Messerbahn.HANDRUHE), s.art.huefte) * s.marke(&"ellbogen_rechts")
		s.richte_aermel(&"rechts", zur_waffe * ellbogen, Messerbahn.KNICK_HOECHSTENS)
		return
	var ziel: float = smoothstep(0.0, 1.0, zielen)
	var stoss: float = clampf(_zurueck.wert + _hueftschuss.ort.z, 0.0, 0.12) * (1.0 - ziel)
	s.richte_aermel(&"rechts", zur_waffe * (ELLBOGEN_RECHTS.lerp(ELLBOGEN_RECHTS_ZIELEN, ziel) + Vector3(0.4, 0.0, 0.8) * stoss), KNICK)
	s.richte_aermel(&"links", zur_waffe * ELLBOGEN_LINKS.lerp(ELLBOGEN_LINKS_ZIELEN, ziel), KNICK)


## Der rote Punkt scheint weit vor der Waffe zu liegen: Er wandert auf dem Glas mit dem Auge.
func _setze_leuchtpunkt(s: Waffenmodell) -> void:
	_punkt.visible = false
	if not s.ruhe.has(&"rotpunkt"):
		return
	var glas: Vector3 = s.ruhe[&"rotpunkt"].origin
	var auge: Vector3 = _traeger.transform.affine_inverse() * Vector3.ZERO
	if Vector2(auge.x - glas.x, auge.y - glas.y).length() < 0.0112 and auge.z > glas.z:
		_punkt.position = Vector3(auge.x, auge.y, glas.z + 0.0005)
		_punkt.visible = true
