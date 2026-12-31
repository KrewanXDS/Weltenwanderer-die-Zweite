extends Node
## Grafikstufen, Bildrate und die Stufe "Auto". Als "Grafik" überall erreichbar.
## Werte nach src/render/grafikWerte.js im alten Weltenwanderer. Abweichungen stehen in PLAN.md, Abschnitt 10.
## Sonne und Umgebung jeder Karte stellt sich hier von selbst ein, sobald sie geladen ist. Gras hört auf "geaendert".

signal geaendert

const AUTO: String = "auto"
const EIGENE: String = "eigene"
const NAMEN: Dictionary[String, String] = {AUTO: "Auto", "niedrig": "Niedrig", "mittel": "Mittel", "hoch": "Hoch", "ultra": "Ultra", EIGENE: "Eigene"}
## skala = Auflösung, schatten = Kantenlänge der Schattenkarte, weite = Schatten bis m, ao = Umgebungsschatten,
## gras und grasweite = Dichte und m, detail = ab wie vielen Bildpunkten Abweichung ein Modell einfacher wird,
## spiegelung = nur wo eine Karte sie hat
const STUFEN: Dictionary[String, Dictionary] = {
	"niedrig": {"skala": 0.75, "msaa": 0, "fxaa": 1, "filter": 8, "schatten": 2048, "weite": 90, "ao": 0, "spiegelung": 0, "gras": 0.25, "grasweite": 55, "detail": 2.0},
	"mittel": {"skala": 1.0, "msaa": 2, "fxaa": 0, "filter": 8, "schatten": 3072, "weite": 130, "ao": 1, "spiegelung": 1, "gras": 0.55, "grasweite": 75, "detail": 1.0},
	"hoch": {"skala": 1.0, "msaa": 4, "fxaa": 0, "filter": 8, "schatten": 4096, "weite": 170, "ao": 2, "spiegelung": 2, "gras": 1.0, "grasweite": 96, "detail": 1.0},
	"ultra": {"skala": 1.25, "msaa": 4, "fxaa": 0, "filter": 16, "schatten": 8192, "weite": 230, "ao": 3, "spiegelung": 3, "gras": 1.6, "grasweite": 96, "detail": 0.7},
}
## Kleinster und größter Wert. Weniger Gras als auf "Niedrig" geht nicht: Niemand soll durch Abschalten mehr sehen.
const GRENZEN: Dictionary[String, Vector2] = {
	"skala": Vector2(0.5, 2.0), "msaa": Vector2(0, 8), "fxaa": Vector2(0, 1), "filter": Vector2(1, 16), "schatten": Vector2(1024, 8192), "weite": Vector2(60, 300),
	"ao": Vector2(0, 3), "spiegelung": Vector2(0, 3), "gras": Vector2(0.25, 2.0), "grasweite": Vector2(55, 130), "detail": Vector2(0.5, 3.0),
}
const MSAA: Dictionary[int, Viewport.MSAA] = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}
const FILTER: Dictionary[int, Viewport.AnisotropicFiltering] = {
	1: Viewport.ANISOTROPY_DISABLED, 2: Viewport.ANISOTROPY_2X, 4: Viewport.ANISOTROPY_4X, 8: Viewport.ANISOTROPY_8X, 16: Viewport.ANISOTROPY_16X}
## Kürzere Schatten hat eine Karte nur mit Absicht, etwa ein Innenraum. Dort bleibt ihre eigene Weite.
const WEITE_AUSSEN: float = 100.0
const TAKT: float = 0.5

## Was gerade gilt, siehe STUFEN
var werte: Dictionary = {}
## Bilder je Sekunde, alle halbe Sekunde neu
var bildrate: int = 0

var _automatik: Bildautomatik = Bildautomatik.new()
var _bilder: int = 0
var _seit_us: int = 0
var _anzeige: Bildratenanzeige


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	werte = werte_der_stufe()
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	get_tree().node_added.connect(_richte_ein)
	_anzeige = Bildratenanzeige.new()
	add_child(_anzeige)


func _process(_dt: float) -> void:
	_bilder += 1
	var jetzt: int = Time.get_ticks_usec()
	var vergangen: float = (jetzt - _seit_us) / 1e6
	if vergangen < TAKT:
		return
	bildrate = roundi(_bilder / vergangen)
	_bilder = 0
	_seit_us = jetzt
	_anzeige.zeige(bildrate)
	# Nach dem Laden oder in einem anderen Fenster sagt die Bildrate nichts aus.
	var zaehlt: bool = vergangen < TAKT * 4.0 and Einstellungen.grafikstufe == AUTO and _in_der_runde() and get_window().has_focus()
	if not zaehlt:
		_automatik.beginne_neu()
		return
	var bild: RID = get_viewport().get_viewport_rid()
	var last: float = maxf(RenderingServer.viewport_get_measured_render_time_gpu(bild), RenderingServer.viewport_get_measured_render_time_cpu(bild) + RenderingServer.get_frame_setup_time_cpu())
	var neu: String = _automatik.pruefe(Einstellungen.auto_stufe, bildrate, last, mindestens(), vergangen)
	if neu != Einstellungen.auto_stufe:
		Einstellungen.setze(&"auto_stufe", neu)
		Einstellungen.speichere()


## Unter dieser Bildrate greift "Auto". Mehr, als Grenze und Bildschirm hergeben, kann es nicht verlangen.
func mindestens() -> float:
	var ziel: float = Einstellungen.mindestrate
	if Einstellungen.bildgrenze > 0:
		ziel = minf(ziel, Einstellungen.bildgrenze * 0.9)
	var takt: float = DisplayServer.screen_get_refresh_rate()
	if Einstellungen.vsync and takt > 0.0:
		ziel = minf(ziel, takt * 0.9)
	return ziel


## Die Stufe, die wirklich läuft, bei "Auto" also die gefundene
static func stufe() -> String:
	return Einstellungen.auto_stufe if Einstellungen.grafikstufe == AUTO else Einstellungen.grafikstufe


static func werte_der_stufe() -> Dictionary:
	return vollstaendig(Einstellungen.eigene_grafik) if stufe() == EIGENE else STUFEN[stufe()]


## Was fehlt oder unbrauchbar ist, kommt von "Hoch".
static func vollstaendig(roh: Dictionary) -> Dictionary:
	var satz: Dictionary = {}
	for name_wert: String in STUFEN.hoch:
		var vorgabe: Variant = STUFEN.hoch[name_wert]
		var wert: Variant = roh.get(name_wert, vorgabe)
		if not (wert is float or wert is int):
			wert = vorgabe
		wert = clampf(wert, GRENZEN[name_wert].x, GRENZEN[name_wert].y)
		satz[name_wert] = roundi(wert) if vorgabe is int else wert
	if not MSAA.has(satz.msaa):
		satz.msaa = STUFEN.hoch.msaa
	if not FILTER.has(satz.filter):
		satz.filter = STUFEN.hoch.filter
	return satz


## Wer einen Wert ändert, spielt mit der Stufe "Eigene". Sie beginnt mit dem, was gerade läuft.
func setze_wert(name_wert: String, wert: float) -> void:
	var eigene: Dictionary = werte.duplicate()
	eigene[name_wert] = wert
	Einstellungen.eigene_grafik = vollstaendig(eigene)
	Einstellungen.setze(&"grafikstufe", EIGENE)


## Beim ersten Mal übernimmt "Eigene" die laufende Stufe.
func waehle(neu: String) -> void:
	if neu == EIGENE and Einstellungen.eigene_grafik.is_empty():
		Einstellungen.eigene_grafik = werte.duplicate()
	_automatik.vergiss()
	Einstellungen.setze(&"grafikstufe", neu)


## Läuft nach jeder Änderung einer Einstellung, tut aber nur etwas, wenn sich an der Grafik etwas geändert hat.
func wende_an() -> void:
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = Einstellungen.bildgrenze
		var vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED if Einstellungen.vsync else DisplayServer.VSYNC_DISABLED
		if DisplayServer.window_get_vsync_mode() != vsync:
			DisplayServer.window_set_vsync_mode(vsync)
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), Einstellungen.grafikstufe == AUTO)
		_anzeige.visible = Einstellungen.bildrate_zeigen
	var neu: Dictionary = werte_der_stufe()
	if neu == werte and is_equal_approx(get_viewport().scaling_3d_scale, neu.skala):
		return
	werte = neu
	var bild: Viewport = get_viewport()
	bild.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if werte.skala < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	bild.scaling_3d_scale = werte.skala
	bild.msaa_3d = MSAA[werte.msaa]
	bild.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if werte.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	bild.anisotropic_filtering_level = FILTER[werte.filter]
	bild.mesh_lod_threshold = werte.detail
	RenderingServer.directional_shadow_atlas_set_size(werte.schatten, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if werte.schatten <= 2048 else RenderingServer.SHADOW_QUALITY_SOFT_LOW if werte.schatten <= 4096 else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	if werte.ao > 0:
		RenderingServer.environment_set_ssao_quality(
			[RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][werte.ao - 1], werte.ao < 3, 0.5, 2, 50.0, 300.0)
	for art: String in ["DirectionalLight3D", "WorldEnvironment"]:
		for knoten: Node in get_tree().root.find_children("*", art, true, false):
			_richte_ein(knoten)
	geaendert.emit()


func _in_der_runde() -> bool:
	var szene: Node = get_tree().current_scene
	return szene is Runde and (szene as Runde).laeuft


func _richte_ein(knoten: Node) -> void:
	if knoten is DirectionalLight3D:
		stelle_sonne_ein(knoten)
	elif knoten is WorldEnvironment and (knoten as WorldEnvironment).environment != null:
		stelle_umgebung_ein((knoten as WorldEnvironment).environment)


func stelle_sonne_ein(sonne: DirectionalLight3D) -> void:
	if not sonne.has_meta(&"grafik"):
		sonne.set_meta(&"grafik", [sonne.directional_shadow_max_distance, sonne.directional_shadow_split_1, sonne.directional_shadow_split_2, sonne.directional_shadow_split_3])
	var eigen: Array = sonne.get_meta(&"grafik")
	var weite: float = werte.weite if eigen[0] >= WEITE_AUSSEN else minf(werte.weite, eigen[0])
	sonne.directional_shadow_max_distance = weite
	# Die nahen Abschnitte behalten ihre Länge in Metern und damit ihre Schärfe.
	sonne.directional_shadow_split_1 = eigen[1] * eigen[0] / weite
	sonne.directional_shadow_split_2 = eigen[2] * eigen[0] / weite
	sonne.directional_shadow_split_3 = eigen[3] * eigen[0] / weite


func stelle_umgebung_ein(umgebung: Environment) -> void:
	if not umgebung.has_meta(&"grafik"):
		umgebung.set_meta(&"grafik", [umgebung.ssao_enabled, umgebung.ssil_enabled, umgebung.ssr_enabled, umgebung.ssr_max_steps])
	var eigen: Array = umgebung.get_meta(&"grafik")
	umgebung.ssao_enabled = eigen[0] and werte.ao > 0
	umgebung.ssil_enabled = eigen[1] and werte.ao > 1
	umgebung.ssr_enabled = eigen[2] and werte.spiegelung > 0
	umgebung.ssr_max_steps = roundi(eigen[3] * [0.3, 0.3, 1.0, 1.5][werte.spiegelung])
