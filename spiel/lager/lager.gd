class_name Lager
extends Node3D
## Das nächtliche Lager hinter dem Hauptmenü: Portal, Werkbank und Tisch am Feuer liegen im Kreis um die
## Figur. Zu jedem Reiter fährt die Kamera in einem Bogen dorthin. Freunde stehen neben einem.
## Maße und Kamerafahrt nach dem Basislager aus dem alten Weltenwanderer (basislager.js, lagerKamera.js).

## Alle sind durch das Portal, der Bildschirm kann überblenden.
signal am_portal

## winkel: Richtung von der Mitte aus, 0 = vorn (-Z), im Uhrzeigersinn. abstand: Mitte bis Ort. Wie in modelle/skripte/lager.py.
## ziel: Blickpunkt auf der Linie zum Ort (0 = Figur), weit: Abstand der Kamera davon, hoch und blick: Höhen,
## seite: Kamera nach rechts, versatz: Bild nach rechts geschoben (Anteil der Breite), damit das Menü Platz hat.
const ORTE: Dictionary[StringName, Dictionary] = {
	&"portal": {"winkel": 0.0, "abstand": 9.4, "ziel": 0.0, "weit": 6.5, "hoch": 1.2, "blick": 1.16, "seite": 0.95, "versatz": 0.14},
	&"werkbank": {"winkel": deg_to_rad(-72.0), "abstand": 6.6, "ziel": 5.9, "weit": 3.0, "hoch": 1.62, "blick": 1.28, "seite": 0.0, "versatz": -0.2},
	&"tisch": {"winkel": deg_to_rad(144.0), "abstand": 6.6, "ziel": 5.2, "weit": 5.6, "hoch": 1.75, "blick": 0.95, "seite": -0.35, "versatz": -0.2},
}
const WERTE: Array[String] = ["winkel", "ziel", "weit", "hoch", "blick", "seite", "versatz"]
const FAHRT: float = 1.05
## Stehen mehrere da, rückt die Kamera zurück und zur Seite, damit alle zwischen Menü und Liste passen.
const WEIT_GRUPPE: float = 8.4
const VERSATZ_GRUPPE: float = 0.19
## Plätze der Freunde: nach rechts und nach hinten. Mehr stehen nur in der Liste.
const PLAETZE: Array[Vector2] = [
	Vector2(1.05, 0.5), Vector2(-1.05, 0.5), Vector2(0.55, 1.7), Vector2(-0.55, 1.7), Vector2(1.75, 2.3), Vector2(-1.75, 2.3), Vector2(0.0, 3.0)
]
## Auf der Werkbank wird die Pistole größer gezeigt, sonst geht sie neben dem Gewehr unter.
const GROSS_PISTOLE: float = 1.7
const NAEHE: float = 0.05
const FIGUR: PackedScene = preload("res://figur/figur.tscn")
const GEHTEMPO: float = 3.4
const PORTAL_ZU: float = 0.22
const PORTAL_AUF: float = 0.7
const MATERIALIEN: Dictionary[StringName, Material] = {
	&"nadeln": preload("res://lager/laub.tres"), &"gras": preload("res://lager/gras.tres"), &"berg": preload("res://lager/berg.tres")
}


## Eine Figur im Lager. Ihre Lage wird hier gesetzt wie sonst vom Server.
class Bewohner:
	var figur: Figur
	var lage: Lage
	var platz: Vector3
	var saat: float


var ort: StringName = &"portal"

var _jetzt: Dictionary = {}
var _von: Dictionary = {}
var _fortschritt: float = 1.0
var _gruppe: float = 0.0
var _zeit: float = 0.0
var _da: Dictionary[int, Bewohner] = {}
var _welt: Texture2D
var _farbe: Color
var _neue_welt: bool = false
var _offen: float = 0.0
var _gang: float = -1.0
var _gangfahrt: Tween
var _waffen: Array[Waffenmodell] = []
var _drehung: float = 0.0

@onready var kamera: Camera3D = $Kamera
@onready var _portal: MeshInstance3D = $Portal
@onready var _portalstoff: ShaderMaterial = _portal.material_override
@onready var _tiefe: ShaderMaterial = ($Portal/Tiefe as MeshInstance3D).material_override
@onready var _portallicht: OmniLight3D = $Portallicht
@onready var _kante: SpotLight3D = $Drehlicht/Kante
@onready var _drehlicht: Node3D = $Drehlicht
@onready var _feuer: OmniLight3D = $Feuer/Licht
@onready var _werkbank: Marker3D = $Waffenplatz
@onready var _funken: GPUParticles3D = $Portal/Funken


func _ready() -> void:
	for name_netz: StringName in MATERIALIEN:
		($Modell.get_node(NodePath(name_netz)) as MeshInstance3D).material_override = MATERIALIEN[name_netz]
	($Modell/berg as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	($Modell/gras as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jetzt = ORTE[ort].duplicate()
	for platz: int in Waffenregel.WAFFEN.size():
		var w: Waffenmodell = Waffenmodell.baue(platz, "waffen/haende_")
		w.rechts.hide()
		w.links.hide()
		w.hide()
		if not w.art.gewehr:
			w.scale = Vector3.ONE * GROSS_PISTOLE
		_werkbank.add_child(w)
		_waffen.append(w)
	zeige_waffe(0)
	for klang: Node in [$Feuer/Klang, $Nacht]:
		(klang.get(&"stream") as AudioStreamOggVorbis).loop = true
		klang.call(&"play")


func _process(dt: float) -> void:
	_zeit += dt
	_bewege_portal(dt)
	_bewege_leute(dt)
	_fahre(dt)
	_feuer.light_energy = 5.0 * (0.86 + 0.09 * sin(_zeit * 11.3) + 0.05 * sin(_zeit * 23.7 + 1.0))
	_drehung += dt * 0.35
	_werkbank.rotation.y = -ORTE.werkbank.winkel + PI * 0.5 + sin(_drehung) * 0.5
	_werkbank.position.y = 1.30 + sin(_zeit * 1.2) * 0.008


# ---------- Kamera ----------
func fahre_zu(neu: StringName, sofort: bool = false) -> void:
	if neu == ort and not sofort:
		return
	ort = neu
	_von = _jetzt.duplicate()
	# Immer den kurzen Weg herum
	_von.winkel = ORTE[neu].winkel - angle_difference(_von.winkel, ORTE[neu].winkel)
	_fortschritt = 1.0 if sofort else 0.0


func _fahre(dt: float) -> void:
	var ziel: Dictionary = ORTE[ort].duplicate()
	var viele: float = 1.0 if ort == &"portal" and _da.size() > 1 else 0.0
	_gruppe = lerpf(_gruppe, viele, 1.0 - exp(-4.0 * dt))
	if ort == &"portal":
		ziel.weit = lerpf(ziel.weit, WEIT_GRUPPE, _gruppe)
		ziel.versatz = lerpf(ziel.versatz, VERSATZ_GRUPPE, _gruppe)
	_fortschritt = minf(1.0, _fortschritt + dt / FAHRT)
	var k: float = _fortschritt
	k = 4.0 * k * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 3.0) / 2.0
	for wert: String in WERTE:
		_jetzt[wert] = lerpf(_von[wert], ziel[wert], k) if _fortschritt < 1.0 else ziel[wert]
	if _fortschritt < 1.0:
		var bogen: float = sin(PI * k) * minf(1.0, absf(ziel.winkel - _von.winkel))
		_jetzt.hoch += bogen * 0.35
		_jetzt.weit += bogen * 0.5
	# Ruhige Handkamera
	var hx: float = sin(_zeit * 0.31) * 0.022 + sin(_zeit * 0.83) * 0.007
	var hy: float = sin(_zeit * 0.43 + 1.0) * 0.013
	var seite: float = _jetzt.seite * _jetzt.weit / 6.5
	var von: Vector3 = punkt(_jetzt.winkel, _jetzt.ziel - _jetzt.weit, seite + hx, _jetzt.hoch + hy)
	var nach: Vector3 = punkt(_jetzt.winkel, _jetzt.ziel, seite + hx * 0.4, _jetzt.blick + hy * 0.4)
	if _gang >= 0.0:
		# Durch das Portal: hinter den anderen her, am Ende füllt der Spiegel das Bild
		var g: float = smoothstep(0.0, 1.0, _gang)
		von = von.lerp(Vector3(0.0, 2.2, -ORTE.portal.abstand + 1.5), g * g)
		nach = nach.lerp(Vector3(0.0, 2.45, -ORTE.portal.abstand - 1.0), minf(1.0, g * 1.4))
	kamera.global_position = von
	kamera.look_at(nach)
	var breite: float = kamera.size * get_viewport().get_visible_rect().size.aspect()
	kamera.frustum_offset.x = -_jetzt.versatz * breite * (1.0 - maxf(0.0, _gang))
	_drehlicht.rotation.y = -_jetzt.winkel


## Punkt auf der Linie zu einem Ort: a Meter von der Mitte, s Meter nach rechts, von der Kamera aus gesehen.
static func punkt(winkel: float, a: float, s: float = 0.0, h: float = 0.0) -> Vector3:
	return Vector3(sin(winkel) * a + cos(winkel) * s, h, -cos(winkel) * a + sin(winkel) * s)


# ---------- Leute ----------
## leute: [nr, waffe] in der Reihenfolge der Plätze, der eigene Eintrag zuerst.
func zeige_leute(leute: Array) -> void:
	var gewollt: Array = leute.slice(0, PLAETZE.size() + 1)
	var nummern: Array = gewollt.map(func(t: Array) -> int: return t[0])
	for nr: int in _da.keys():
		if not nummern.has(nr):
			_da[nr].figur.queue_free()
			_da.erase(nr)
	for i: int in gewollt.size():
		var nr: int = gewollt[i][0]
		var stelle: Vector2 = PLAETZE[i - 1] if i > 0 else Vector2.ZERO
		var platz: Vector3 = Vector3(stelle.x, 0.0, -stelle.y)
		var b: Bewohner = _da.get(nr)
		if b == null:
			b = Bewohner.new()
			b.saat = nr * 2.3 + 0.7
			b.lage = Lage.new()
			b.lage.merkmale = Lage.Merkmal.LEBT | Lage.Merkmal.AM_BODEN | Lage.Merkmal.PATRONEN
			b.lage.gier = PI
			# Neue kommen von der Seite dazu
			b.lage.ort = platz if i == 0 else platz + Vector3(signf(stelle.x) * 2.6, 0.0, 0.4)
			b.figur = FIGUR.instantiate()
			b.figur.gelassen = 1.0
			add_child(b.figur)
			_da[nr] = b
		b.platz = platz
		b.lage.nr = nr
		b.lage.platz = clampi(gewollt[i][1], 0, Waffenregel.WAFFEN.size() - 1)


## Wo das Namensschild einer Figur steht, in Bildpunkten. Vector2.INF, wenn sie nicht zu sehen ist.
func schildort(nr: int) -> Vector2:
	var b: Bewohner = _da.get(nr)
	if b == null or ort != &"portal" or _fortschritt < 0.9 or _gang >= 0.0:
		return Vector2.INF
	return kamera.unproject_position(b.lage.ort + Vector3(0.0, -0.06, 0.0))


func _bewege_leute(dt: float) -> void:
	for b: Bewohner in _da.values():
		b.figur.visible = _jetzt.ziel - _jetzt.weit < -2.2 and _jetzt.ziel < 3.0
		var ziel: Vector3 = b.platz
		if _gang >= 0.0:
			ziel = Vector3(b.platz.x * 0.3, 0.0, -ORTE.portal.abstand - 0.6)
		var weg: Vector3 = ziel - b.lage.ort
		weg.y = 0.0
		var weit: float = weg.length()
		if weit > NAEHE:
			var tempo: float = minf(GEHTEMPO if _gang >= 0.0 else 2.2, weit * 5.0)
			b.lage.tempo = weg / weit * tempo
			b.lage.ort = b.lage.ort.move_toward(ziel, tempo * dt)
			b.lage.gier = lerp_angle(b.lage.gier, atan2(-weg.x, -weg.z), 1.0 - exp(-9.0 * dt))
			b.lage.nick = lerpf(b.lage.nick, 0.0, 1.0 - exp(-6.0 * dt))
		else:
			b.lage.tempo = Vector3.ZERO
			# Umsehen: meist zur Kamera, ab und zu zur Seite
			var t: float = _zeit * 0.23 + b.saat
			var zur_seite: float = pow(maxf(0.0, sin(t * 1.7)), 6.0) * signf(sin(t * 0.61))
			b.lage.gier = lerp_angle(b.lage.gier, PI - b.platz.x * 0.10 - 0.14 + 0.35 * zur_seite, 1.0 - exp(-3.0 * dt))
			b.lage.nick = lerpf(b.lage.nick, 0.03 * sin(t * 2.1), 1.0 - exp(-3.0 * dt))
		if _gang >= 0.0 and b.lage.ort.z < -ORTE.portal.abstand + 0.3:
			b.figur.hide()
		b.figur.bild(dt, b.lage)


# ---------- Portal ----------
## Zeigt eine andere Karte. Das Portal schließt sich kurz und öffnet sich mit dem neuen Bild.
func zeige_welt(bild: Texture2D, farbe: Color) -> void:
	if bild == _welt and farbe == _farbe:
		return
	_neue_welt = true
	_welt = bild
	_farbe = farbe


## Alle gehen durch das Portal. Danach kommt am_portal.
func gehe_hindurch() -> void:
	if _gang >= 0.0:
		return
	fahre_zu(&"portal", ort != &"portal")
	_gang = 0.0
	Klang.spiele(&"portal", self, 0.0, 0.02, Klang.BUS_TROCKEN)
	_gangfahrt = create_tween()
	_gangfahrt.tween_property(self, "_gang", 1.0, 1.9).set_delay(0.35)
	_gangfahrt.tween_callback(am_portal.emit)


## Doch nicht: alle zurück auf ihre Plätze.
func bleibe_da() -> void:
	if _gangfahrt != null:
		_gangfahrt.kill()
	_gang = -1.0


func portalmitte() -> Vector2:
	return kamera.unproject_position(_portal.global_position)


func _bewege_portal(dt: float) -> void:
	if _neue_welt:
		_offen = maxf(0.0, _offen - dt / PORTAL_ZU)
		if _offen <= 0.0:
			_neue_welt = false
			_portalstoff.set_shader_parameter(&"bild", _welt)
			_portalstoff.set_shader_parameter(&"farbe", _farbe)
			(_funken.draw_pass_1.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(_farbe * 2.2, 1.0)
			_portallicht.light_color = _farbe
			_kante.light_color = _farbe
	elif _welt != null:
		_offen = minf(1.0, _offen + dt / PORTAL_AUF)
	var auf: float = 1.0 - pow(1.0 - _offen, 3.0)
	_portalstoff.set_shader_parameter(&"offen", auf)
	_tiefe.set_shader_parameter(&"offen", auf)
	_portallicht.light_energy = 3.2 * auf * (0.95 + 0.05 * sin(_zeit * 2.3))
	_kante.light_energy = 5.0 * (0.3 + 0.7 * auf)
	_funken.emitting = auf > 0.5


# ---------- Werkbank ----------
func zeige_waffe(platz: int) -> void:
	for i: int in _waffen.size():
		_waffen[i].visible = i == platz
	_drehung = 0.0
