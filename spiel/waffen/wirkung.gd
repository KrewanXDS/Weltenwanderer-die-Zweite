class_name Wirkung
extends Node3D
## Sichtbare Folgen eines Schusses in der Welt: Leuchtspur, Einschussloch, Splitter, Rauch, Hülse.

const LOECHER: int = 160
const HUELSEN: int = 24
const SPUREN: int = 3
const SPLITTER_JE_STOFF: int = 4
const SPUR_TEMPO: float = 420.0
const SPUR_LAENGE: float = 7.0
## Nur jede dritte Kugel leuchtet hell, die anderen so viel schwächer.
const SPUR_HELL_JEDE: int = 3
const SPUR_SCHWACH: float = 0.28
const HUELSE: PackedScene = preload("res://waffen/huelse.tscn")
const SPLITTER: PackedScene = preload("res://waffen/splitter.tscn")
const PULVERRAUCH: PackedScene = preload("res://waffen/pulverrauch.tscn")

enum Stoff { BETON, PAPIER, STAHL, KOERPER, HOLZ, ERDE }

## Meta "stoff" an den Körpern der Karte. Alles andere ist Stein.
const STOFFE: Dictionary[StringName, Stoff] = {&"holz": Stoff.HOLZ, &"erde": Stoff.ERDE, &"metall": Stoff.STAHL}

const BILDER: Dictionary[Stoff, Texture2D] = {
	Stoff.BETON: preload("res://assets/texturen/einschuss_beton.png"),
	Stoff.PAPIER: preload("res://assets/texturen/einschuss_papier.png"),
	Stoff.STAHL: preload("res://assets/texturen/einschuss_stahl.png"),
	Stoff.HOLZ: preload("res://assets/texturen/einschuss_papier.png"),
}
const RELIEFS: Dictionary[Stoff, Texture2D] = {
	Stoff.BETON: preload("res://assets/texturen/einschuss_beton_normal.png"),
	Stoff.STAHL: preload("res://assets/texturen/einschuss_stahl_normal.png"),
}
const GROESSEN: Dictionary[Stoff, float] = {Stoff.BETON: 0.15, Stoff.PAPIER: 0.024, Stoff.STAHL: 0.09, Stoff.HOLZ: 0.05}
## Wie im alten Spiel klingen nur die festen Ziele am Schießstand. Papier, Wände und Körper bleiben stumm.
const KLAENGE: Dictionary[Ziel.Art, StringName] = {Ziel.Art.STAHL: &"stahl", Ziel.Art.KLAPP: &"klapp_treffer"}

var _loecher: Array[Decal] = []
var _huelsen: Array[Huelse] = []
var _spuren: int = 0
var _spur_hell: StandardMaterial3D = preload("res://waffen/leuchtspur.tres")
var _spur_schwach: StandardMaterial3D = _spur_hell.duplicate()


## Hält alle Einschussbilder von Anfang an im gemeinsamen Bildspeicher der Decals. Kommt dort mitten
## im Spiel ein neues Bild dazu, bleiben Löcher sonst unsichtbar.
func _ready() -> void:
	_spur_schwach.albedo_color.a *= SPUR_SCHWACH
	for stoff: Stoff in BILDER:
		var probe: Decal = Decal.new()
		probe.texture_albedo = BILDER[stoff]
		probe.texture_normal = RELIEFS.get(stoff)
		probe.size = Vector3.ONE * 0.01
		probe.position = Vector3(0.0, -50.0, 0.0)
		add_child(probe)


## strahlen kommen aus Trefferrechnung.finde(), muendung ist der sichtbare Ort der Mündung.
## Durchschlagene Türen splittern auf beiden Seiten. Bei Schrot hinterlässt jedes Korn ein Loch, Leuchtspuren und Splitter aber nur die ersten.
func zeige_schuss(strahlen: Array[Dictionary], muendung: Vector3) -> void:
	var stoffe: Dictionary[Stoff, int] = {}
	var geklungen: Array[Ziel.Art] = []
	for i: int in strahlen.size():
		var strahl: Dictionary = strahlen[i]
		if i < SPUREN:
			_zeige_spur(muendung, strahl.ort)
		var einschlaege: Array = strahl.get("loecher", [])
		if strahl.has("normale"):
			einschlaege = einschlaege + [strahl]
		for einschlag: Dictionary in einschlaege:
			var stoff: Stoff = _zeige_einschlag(einschlag)
			var bisher: int = stoffe.get(stoff, 0)
			stoffe[stoff] = bisher + 1
			if bisher < SPLITTER_JE_STOFF:
				_zeige_splitter(einschlag.ort, einschlag.normale, stoff)
		var ziel: Ziel = Ziel.von_koerper(strahl.get("koerper"))
		if ziel != null and KLAENGE.has(ziel.art) and not geklungen.has(ziel.art):
			geklungen.append(ziel.art)
			Klang.spiele_am_ort(KLAENGE[ziel.art], strahl.ort, self, 0.0, Klang.WEITE_ENDLOS)


## Pulverrauch und Funken vor der Mündung. menge kommt aus der Bauart der Waffe.
func zeige_rauch(muendung: Vector3, richtung: Vector3, menge: float) -> void:
	if menge <= 0.0 or richtung.is_zero_approx():
		return
	var wolke: Node3D = PULVERRAUCH.instantiate()
	add_child(wolke)
	var oben: Vector3 = Vector3.UP if absf(richtung.normalized().y) < 0.99 else Vector3.RIGHT
	wolke.global_transform = Transform3D(Basis.looking_at(richtung, oben), muendung + richtung.normalized() * 0.06)
	var rauch: GPUParticles3D = wolke.get_node("Rauch")
	rauch.amount = roundi(2.0 + 2.0 * menge)
	rauch.emitting = true
	(wolke.get_node("Funken") as GPUParticles3D).emitting = true
	get_tree().create_timer(1.8).timeout.connect(wolke.queue_free)


## Loch und Bewegung des Getroffenen
func _zeige_einschlag(strahl: Dictionary) -> Stoff:
	if strahl.has("gegner"):
		return Stoff.KOERPER
	var ziel: Ziel = Ziel.von_koerper(strahl.get("koerper"))
	var stoff: Stoff = Stoff.BETON
	if ziel != null:
		stoff = Stoff.PAPIER if ziel.art == Ziel.Art.PAPIER else Stoff.STAHL
		ziel.zeige_treffer(strahl.ort, 1.0)
	elif strahl.get("koerper") != null:
		stoff = STOFFE.get(StringName((strahl.koerper as Node).get_meta(&"stoff", &"")), Stoff.BETON)
	if BILDER.has(stoff):
		_setze_loch(strahl.ort, strahl.normale, stoff, ziel.teil if ziel != null else strahl.koerper if stoff == Stoff.HOLZ and (strahl.koerper as Node).is_in_group(&"tuer") else self)
	return stoff


## Die Klinge trifft. strahl kommt aus Nahkampf.finde().
func zeige_hieb(strahl: Dictionary, weite: float, bus: StringName = Klang.UMGEBUNG) -> void:
	if not strahl.has("normale"):
		return
	var ziel: Ziel = Ziel.von_koerper(strahl.get("koerper"))
	var stoff: Stoff = Stoff.KOERPER if strahl.has("gegner") else Stoff.BETON
	if ziel != null:
		stoff = Stoff.PAPIER if ziel.art == Ziel.Art.PAPIER else Stoff.STAHL
		ziel.zeige_treffer(strahl.ort, 1.0)
	elif strahl.get("koerper") != null:
		stoff = STOFFE.get(StringName((strahl.koerper as Node).get_meta(&"stoff", &"")), Stoff.BETON)
	_zeige_splitter(strahl.ort, strahl.normale, stoff)
	Klang.spiele_am_ort(&"messer_treffer" if strahl.has("gegner") else &"messer_wand", strahl.ort, self, 0.0, weite, bus)


func wirf_huelse(ort: Vector3, basis_kamera: Basis, tempo: Vector3, laenge: float, schrot: bool = false, faellt: bool = false) -> void:
	var huelse: Huelse = HUELSE.instantiate()
	add_child(huelse)
	huelse.wirf(ort, basis_kamera, tempo, laenge, schrot, faellt)
	_huelsen.append(huelse)
	if _huelsen.size() > HUELSEN:
		_huelsen.pop_front().queue_free()


func _zeige_spur(von: Vector3, nach: Vector3) -> void:
	var weit: float = von.distance_to(nach)
	if weit < 4.0:
		return
	var spur: MeshInstance3D = MeshInstance3D.new()
	var form: BoxMesh = BoxMesh.new()
	form.size = Vector3(0.012, 0.012, 1.0)
	spur.mesh = form
	spur.material_override = _spur_hell if _spuren % SPUR_HELL_JEDE == 0 else _spur_schwach
	_spuren += 1
	spur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spur)
	var richtung: Vector3 = (nach - von) / weit
	var oben: Vector3 = Vector3.UP if absf(richtung.y) < 0.99 else Vector3.RIGHT
	var setze: Callable = func(spitze: float) -> void:
		var ende: float = maxf(0.0, spitze - SPUR_LAENGE)
		var laenge: float = maxf(0.01, minf(spitze, weit) - ende)
		spur.global_transform = Transform3D(Basis.looking_at(richtung, oben).scaled_local(Vector3(1, 1, laenge)), von + richtung * (ende + laenge * 0.5))
	setze.call(1.5)
	var bewegung: Tween = spur.create_tween()
	bewegung.tween_method(setze, 1.5, weit + SPUR_LAENGE, (weit + SPUR_LAENGE) / SPUR_TEMPO)
	bewegung.tween_callback(spur.queue_free)


func _setze_loch(ort: Vector3, normale: Vector3, stoff: Stoff, traeger: Node3D) -> void:
	var loch: Decal = Decal.new()
	var g: float = GROESSEN[stoff] * randf_range(0.85, 1.15)
	loch.size = Vector3(g, 0.05, g)
	loch.texture_albedo = BILDER[stoff]
	loch.texture_normal = RELIEFS.get(stoff)
	loch.upper_fade = 0.01
	loch.lower_fade = 0.01
	loch.distance_fade_enabled = true
	loch.distance_fade_begin = 45.0
	loch.distance_fade_length = 15.0
	traeger.add_child(loch)
	var quer: Vector3 = normale.cross(Vector3.UP if absf(normale.y) < 0.9 else Vector3.RIGHT).normalized()
	loch.global_transform = Transform3D(Basis(quer, normale, quer.cross(normale)).rotated(normale, randf() * TAU), ort)
	_loecher.append(loch)
	if _loecher.size() > LOECHER:
		_loecher.pop_front().queue_free()


func _zeige_splitter(ort: Vector3, normale: Vector3, stoff: Stoff) -> void:
	if stoff == Stoff.PAPIER:
		return
	var splitter: Node3D = SPLITTER.instantiate()
	add_child(splitter)
	var oben: Vector3 = Vector3.UP if absf(normale.y) < 0.99 else Vector3.RIGHT
	splitter.global_transform = Transform3D(Basis.looking_at(normale, oben), ort + normale * 0.01)
	(splitter.get_node("Staub") as GPUParticles3D).emitting = stoff in [Stoff.BETON, Stoff.HOLZ, Stoff.ERDE]
	(splitter.get_node("Brocken") as GPUParticles3D).emitting = stoff in [Stoff.BETON, Stoff.ERDE]
	(splitter.get_node("Funken") as GPUParticles3D).emitting = stoff == Stoff.STAHL
	(splitter.get_node("Blut") as GPUParticles3D).emitting = stoff == Stoff.KOERPER
	(splitter.get_node("Tropfen") as GPUParticles3D).emitting = stoff == Stoff.KOERPER
	get_tree().create_timer(1.6).timeout.connect(splitter.queue_free)
