extends Rundentest
## Zwei echte Spieler auf einem Server, beide über eine Leitung mit 100 ms Laufzeit hin und zurück,
## dazu 8 ms Schwankung und 1 % Verlust je Richtung.

const JE_RICHTUNG: float = 50.0
const SCHWANKUNG: float = 8.0
const VERLUST: float = 0.01
const NACHLAUF_MS: int = 500

var _leitung: Leitung
var _server: int = -1
var _gegner: int = -1
## Schussnummer -> Zeitpunkt, wenn beim Schützen ein Treffer zu sehen war
var _gemeint: Dictionary[int, int] = {}
var _messen: bool = false
var _spruenge: PackedFloat32Array = []
var _letzte: Lage
var _letzte_zeit: float = 0.0


func test_treffen_sich_sauber() -> void:
	if not await _beginne([]):
		await _schliesse()
		return
	var s: Steuerung = runde.steuerung
	s.geschossen.connect(func(strahlen: Array[Dictionary]) -> void:
		if strahlen[0].has("gegner"):
			_gemeint[runde.spieler.waffen.schussnummer] = Time.get_ticks_msec())
	var wer: Mitspieler = runde.mitspieler.values()[0]
	pruefe(await warte_bis(func() -> bool: return wer.lage != null and wer.lage.ort.z < -13.0), "Gegner läuft auf seinen Platz")
	# Der Startschutz endet nach 2,5 s
	await takte(60)
	var korrekturen: int = s.korrekturen
	_messen = true
	var alte_folge: int = _abschuesse()
	druecke(&"zielen", true)
	await takte(20)
	# Einzelne Schüsse auf den Körper, immer auf das, was man gerade sieht
	for i: int in 900:
		var da: bool = wer.lage.hat(Lage.Merkmal.LEBT) and wer.lage.ort.z < -13.0
		druecke(&"feuer", da)
		if da:
			ziele_auf(wer.lage.ort + Vector3.UP * 1.1)
		await get_tree().physics_frame
	druecke(&"feuer", false)
	druecke(&"zielen", false)
	_messen = false
	await takte(30)

	var gemeint: int = 0
	var bestaetigt: int = 0
	var umgefallen: int = -NACHLAUF_MS
	for schuss: Dictionary in schuesse:
		# Bis der Umgefallene auch hier fällt, gehen noch ein, zwei Schüsse auf ihn. Die zählen zu Recht nicht.
		if not _gemeint.has(schuss.nummer) or _gemeint[schuss.nummer] - umgefallen < NACHLAUF_MS:
			continue
		gemeint += 1
		bestaetigt += int(schuss.has("opfer"))
		if schuss.has("umgefallen"):
			umgefallen = _gemeint[schuss.nummer]
	print("        %d von %d gezielten Treffern bestätigt, %d Abschüsse, %d Korrekturen, größter Bildsprung %.3f m" % [bestaetigt, gemeint, _abschuesse(), s.korrekturen - korrekturen, _groesster()])
	pruefe(gemeint >= 12, "es wird getroffen: %d" % gemeint)
	pruefe(bestaetigt >= gemeint * 0.95, "Server bestätigt %d von %d gesehenen Treffern" % [bestaetigt, gemeint])
	pruefe(_abschuesse() > alte_folge, "wer fünfmal getroffen wird, scheidet aus")
	pruefe(s.korrekturen - korrekturen <= 3, "die eigene Figur ruckelt nicht: %d Korrekturen" % (s.korrekturen - korrekturen))
	pruefe(_groesster() < 0.12, "der andere läuft weich, größter Sprung %.3f m" % _groesster())
	pruefe(await warte_bis(func() -> bool: return wer.lage.hat(Lage.Merkmal.LEBT), 400), "und er steigt wieder ein")
	await _schliesse()


func test_ausscheiden_und_wieder_einsteigen() -> void:
	if not await _beginne(["--schiesst"]):
		await _schliesse()
		return
	var s: Steuerung = runde.steuerung
	pruefe(await warte_bis(func() -> bool: return runde.leben < 100, 1200), "wird getroffen")
	# Der Schaden kommt sofort an, sein Schuss ist erst 100 ms später zu sehen und zu hören
	var hoert_schuss: Callable = func() -> bool: return runde.anzeige.geraeusche.zeichen.values().any(func(z: Geraeuschanzeige.Zeichen) -> bool: return z.art == Geraeuschanzeige.Art.SCHUSS)
	pruefe(await warte_bis(hoert_schuss, 60), "die Geräusch-Anzeige zeigt seine Schüsse")
	pruefe(await warte_bis(func() -> bool: return not s.lebt, 600), "scheidet aus")
	pruefe(runde.leben == 0, "kein Leben mehr: %d" % runde.leben)
	var ab: int = Time.get_ticks_msec()
	pruefe((runde.anzeige.get_node("%Aus") as Control).visible, "die Anzeige sagt es")
	pruefe(runde.zuschauer.ziel == 0, "erst sieht man den eigenen Sturz")
	pruefe(await warte_bis(func() -> bool: return runde.zuschauer.ziel != 0, 150), "dann sieht man dem anderen zu")
	await takte(5)
	var wer: Mitspieler = runde.mitspieler[runde.zuschauer.ziel]
	pruefe(not wer.figur.visible and s.ansicht.visible, "durch seine Augen, mit seiner Waffe in der Hand")
	pruefe(s.kamera.global_position.distance_to(wer.lage.ort + Vector3.UP * Bewegung.WERTE.auge_bei(wer.lage.hoehe)) < 0.7, "die Kamera steht bei ihm")
	pruefe(runde.zuschauer.leben.get(wer.nr) == 100, "sein Leben ist bekannt: %s" % runde.zuschauer.leben)
	pruefe((runde.get_node("Zuschauer/Leiste") as CanvasLayer).visible and not (runde.anzeige.get_node("%Aus") as Control).visible, "die Leiste zeigt ihn")
	pruefe(await warte_bis(func() -> bool: return s.lebt, 600), "steigt wieder ein")
	pruefe(runde.zuschauer.ziel == 0 and wer.figur.visible and s.kamera.global_position.distance_to(wer.lage.ort) > 2.0, "und ist wieder man selbst")
	var dauer: float = (Time.get_ticks_msec() - ab) / 1000.0
	pruefe(dauer > 3.7 and dauer < 4.4, "nach 4 Sekunden, waren %.2f" % dauer)
	pruefe(runde.leben == 100 and runde.spieler.waffen.magazine[0] == 30, "voll ausgerüstet")
	var tode: int = Sitzung.leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.NR] == Sitzung.nr)[0][Teilnehmer.Spalte.TODE]
	pruefe(tode == 1, "die Tabelle zählt es: %d" % tode)
	OS.kill(_gegner)
	_gegner = -1
	pruefe(await warte_bis(func() -> bool: return runde.mitspieler.is_empty(), 2400), "wer weg ist, verschwindet")
	await _schliesse()


func _beginne(weitere: Array) -> bool:
	var port: int = Sitzung.freier_port()
	_server = Sitzung.starte_server(port, "testkarte", [Spielserver.ARG_DAUERHAFT, Spielserver.ARG_SOFORT])
	_leitung = Leitung.new(port, JE_RICHTUNG, SCHWANKUNG, VERLUST)
	var adresse: String = "%s:%d" % [Netz.NUR_HIER, _leitung.port]
	await get_tree().create_timer(1.5).timeout
	if not await starte(Sitzung.tritt_bei.bind(adresse)):
		return false
	var argumente: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tests/gegner.tscn", "--", "--ziel=" + adresse]
	argumente.append_array(PackedStringArray(weitere))
	_gegner = OS.create_process(OS.get_executable_path(), argumente)
	var da: bool = await warte_bis(func() -> bool: return not runde.mitspieler.is_empty())
	pruefe(da, "der zweite Spieler ist zu sehen")
	return da


func _schliesse() -> void:
	beende()
	for pid: int in [_gegner, _server]:
		if pid > 0:
			OS.kill(pid)
	if _leitung != null:
		_leitung.beende()


func _abschuesse() -> int:
	return schuesse.filter(func(s: Dictionary) -> bool: return s.has("umgefallen")).size()


## Misst je Bild, wie weit der andere von seinem eigenen Tempo abweicht.
func _process(_dt: float) -> void:
	if not _messen or runde.mitspieler.is_empty():
		return
	var lage: Lage = (runde.mitspieler.values()[0] as Mitspieler).lage
	var jetzt: float = runde.steuerung.uhr.gezeigt
	if _letzte != null and lage.hat(Lage.Merkmal.LEBT) and _letzte.hat(Lage.Merkmal.LEBT):
		var erwartet: Vector3 = _letzte.ort + (lage.tempo + _letzte.tempo) * 0.5 * (jetzt - _letzte_zeit) / 60.0
		_spruenge.append(lage.ort.distance_to(erwartet))
	_letzte = lage
	_letzte_zeit = jetzt


func _groesster() -> float:
	var groesster: float = 0.0
	for weit: float in _spruenge:
		groesster = maxf(groesster, weit)
	return groesster
