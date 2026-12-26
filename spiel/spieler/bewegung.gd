class_name Bewegung
extends RefCounted
## Die Bewegung als eigener Baustein: Zustand + Eingabe + Zeitschritt ergeben den neuen Zustand.
## Server und Spieler benutzen genau diesen Code.
##
## Der Körper wird mit move_and_collide geführt, nicht mit move_and_slide. So lassen sich Stufen,
## Kanten und Wände nach SPIELREGELN.md behandeln, und an Wänden geht seitlich kein Tempo verloren.

enum Haltung { LIEGEN, RUTSCHEN, DUCKEN, STEHEN }

const WERTE: Bewegungswerte = preload("res://regeln/bewegung.tres")
## Welt und feste Gegenstände (Ebenen 1 und 5)
const EBENE_FEST: int = 1 | 16
## Ab dieser senkrechten Normale trägt eine Fläche (etwa 45 Grad).
const TRAGEND: float = 0.7
const RAND: float = 0.001
const SCHIEBE_SCHRITTE: int = 5

var zustand: Bewegungszustand = Bewegungszustand.new()

var _koerper: CharacterBody3D
var _form: CollisionShape3D
var _kapsel: CapsuleShape3D
var _probe: CapsuleShape3D = CapsuleShape3D.new()


func _init(koerper: CharacterBody3D, form: CollisionShape3D) -> void:
	_koerper = koerper
	_form = form
	_kapsel = form.shape
	zustand.ort = koerper.global_position


## Setzt den Körper auf einen gespeicherten Zustand.
func setze(werte: Array) -> void:
	zustand.entpacke(werte)
	_passe_form_an()
	_koerper.global_position = zustand.ort


## waffentempo = so viel schneller läuft man mit der Waffe in der Hand
func schritt(e: Eingabe, zielt: bool, laedt: bool, dt: float, waffentempo: float = 1.0) -> void:
	var z: Bewegungszustand = zustand
	_koerper.global_position = z.ort
	var vorn: Vector3 = Vector3(-sin(e.gier), 0.0, -cos(e.gier))
	var rechts: Vector3 = Vector3(-vorn.z, 0.0, vorn.x)
	var wunsch: Vector3 = rechts * e.weg.x + vorn * e.weg.y
	if wunsch.length_squared() > 0.0001:
		wunsch = wunsch.normalized()
	z.laeuft = wunsch != Vector3.ZERO

	if z.klettert:
		_klettere(vorn, dt)
		return

	z.sprung_puffer = WERTE.sprung_puffer if e.hat(Eingabe.Taste.SPRINGEN) else maxf(0.0, z.sprung_puffer - dt)
	_waehle_haltung(e)
	z.sprintet = (
		e.hat(Eingabe.Taste.SPRINTEN) and z.haltung == Haltung.STEHEN and not z.rutscht
		and wunsch.dot(vorn) > 0.3 and not zielt and not laedt
	)

	if not z.am_boden or z.rutscht:
		_halte_anlauf()
	var springt: bool = _springe(vorn, e.hat(Eingabe.Taste.SPRINGEN))
	if z.klettert:
		return
	if z.rutscht:
		_rutsche(wunsch, dt)
	elif z.am_boden and not springt:
		_laufe(wunsch, WERTE.faktor_zielen if zielt else waffentempo, dt)
	else:
		_steuere_in_der_luft(wunsch, dt)

	var waagerecht: Vector2 = Vector2(z.tempo.x, z.tempo.z).limit_length(WERTE.hoechsttempo if not z.rutscht else WERTE.rutsch_hoechsttempo)
	z.tempo = Vector3(waagerecht.x, z.tempo.y, waagerecht.y)

	_aendere_hoehe(dt)
	_bewege_koerper(wunsch, vorn, springt, dt)
	z.ort = _koerper.global_position


# ---------- Haltung ----------
func _waehle_haltung(e: Eingabe) -> void:
	var z: Bewegungszustand = zustand
	if e.hat(Eingabe.Taste.DUCKEN):
		if z.sprintet and z.am_boden and not z.rutscht:
			_beginne_rutsche()
		else:
			_wechsle(Haltung.STEHEN if z.haltung == Haltung.DUCKEN else Haltung.DUCKEN)
	elif e.hat(Eingabe.Taste.LIEGEN):
		_wechsle(Haltung.STEHEN if z.haltung == Haltung.LIEGEN else Haltung.LIEGEN)


func _wechsle(ziel: Haltung) -> void:
	var z: Bewegungszustand = zustand
	if WERTE.hoehen[ziel] > z.hoehe and not _ist_frei(z.ort, WERTE.hoehen[ziel]):
		return
	z.rutscht = false
	z.haltung = ziel


func _aendere_hoehe(dt: float) -> void:
	var z: Bewegungszustand = zustand
	var neu: float = _naechste_hoehe(Haltung.RUTSCHEN if z.rutscht else z.haltung, dt)
	if neu > z.hoehe + 0.00001 and not z.rutscht and not _ist_frei(z.ort, neu):
		# Kein Platz nach oben: in der niedrigeren Haltung bleiben
		if z.am_boden:
			z.haltung = Haltung.LIEGEN if z.hoehe < 1.15 else Haltung.DUCKEN
		return
	z.hoehe = neu
	_passe_form_an()


func _naechste_hoehe(ziel: Haltung, dt: float) -> float:
	var z: Bewegungszustand = zustand
	var ende: float = WERTE.hoehen[ziel]
	if ziel != z.wechsel_ziel:
		z.wechsel_ziel = ziel
		z.wechsel_von = z.hoehe
		z.wechsel_zeit = 0.0
		z.wechsel_dauer = wechseldauer(z.hoehe, ende, ziel)
	z.wechsel_zeit = minf(z.wechsel_dauer, z.wechsel_zeit + dt)
	if z.wechsel_zeit >= z.wechsel_dauer:
		return ende
	return lerpf(z.wechsel_von, ende, smoothstep(0.0, 1.0, z.wechsel_zeit / z.wechsel_dauer))


static func wechseldauer(von: float, nach: float, ziel: Haltung) -> float:
	var hub: float = absf(nach - von)
	if hub < 0.0001:
		return 0.0
	if ziel == Haltung.RUTSCHEN:
		return WERTE.wechsel_rutschen
	var dauer: float
	if minf(von, nach) < 1.0:
		dauer = WERTE.wechsel_liegen_fest + hub * WERTE.wechsel_liegen_je_meter
	else:
		var voll: float = WERTE.hoehen[Haltung.STEHEN] - WERTE.hoehen[Haltung.DUCKEN]
		dauer = hub / voll * WERTE.wechsel_ducken
	return maxf(WERTE.wechsel_mindestens, dauer)


func _passe_form_an() -> void:
	var r: float = minf(WERTE.radius, zustand.hoehe * 0.5)
	if is_equal_approx(_kapsel.height, zustand.hoehe) and is_equal_approx(_kapsel.radius, r):
		return
	_kapsel.radius = r
	_kapsel.height = zustand.hoehe
	_form.position.y = zustand.hoehe * 0.5


## Passt eine Kapsel dieser Höhe an diesen Ort? Leichtes Streifen zählt nicht.
func _ist_frei(ort: Vector3, hoehe: float) -> bool:
	var luft: float = 0.03
	var h: float = hoehe - luft * 2.0
	_probe.radius = minf(WERTE.radius * 0.9, h * 0.5)
	_probe.height = h
	var frage: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	frage.shape = _probe
	frage.transform = Transform3D(Basis.IDENTITY, ort + Vector3.UP * hoehe * 0.5)
	frage.collision_mask = EBENE_FEST
	frage.exclude = [_koerper.get_rid()]
	return _koerper.get_world_3d().direct_space_state.intersect_shape(frage, 1).is_empty()


# ---------- Tempo ----------
func _laufe(wunsch: Vector3, faktor: float, dt: float) -> void:
	var z: Bewegungszustand = zustand
	var grund: Vector2 = WERTE.untergruende.get(z.untergrund, Vector2.ONE)
	var umgebung: float = grund.x * faktor
	var ist: float = Vector2(z.tempo.x, z.tempo.z).length() / maxf(0.05, umgebung) if z.laeuft else 0.0
	_aendere_anlauf(WERTE.tempo_bei(z.hoehe), z.sprintet and z.hoehe > 1.6, ist, dt)
	_reibe(grund.y, dt)
	_beschleunige(wunsch, z.anlauf * umgebung, WERTE.beschleunigung, INF, dt)


func _aendere_anlauf(gehen: float, sprint: bool, ist: float, dt: float) -> void:
	var ziel: float = gehen * (WERTE.sprintfaktor if sprint else 1.0)
	var stehtempo: float = WERTE.tempi[Haltung.STEHEN]
	var sockel: float = minf(gehen, stehtempo) * 0.6
	var v: float = zustand.anlauf
	if ist > v:
		v = minf(ist, maxf(ziel, v))  # Schwung aus Rutschen oder Sprung mitnehmen
	else:
		v = maxf(sockel, minf(v, ist + 2.2))  # nach Stillstand oder Kehrtwende neu anlaufen
	if v > ziel:
		v = maxf(ziel, v - WERTE.anlauf_bremse * dt)
	else:
		var rest: float = dt
		if v < gehen:
			var n: float = minf(rest, (gehen - v) / WERTE.anlauf_gehen)
			v += WERTE.anlauf_gehen * n
			rest -= n
		if rest > 0.0 and v < ziel:
			v = minf(ziel, v + stehtempo * (WERTE.sprintfaktor - 1.0) / WERTE.anlauf_sprint_dauer * rest)
	zustand.anlauf = v


func _halte_anlauf() -> void:
	var z: Bewegungszustand = zustand
	var ist: float = Vector2(z.tempo.x, z.tempo.z).length()
	var hoechstens: float = WERTE.tempi[Haltung.STEHEN] * (WERTE.sprintfaktor if z.sprintet or z.rutscht else 1.0)
	z.anlauf = minf(hoechstens, maxf(minf(z.anlauf, ist + 2.2), ist))


## 0 = Gehen, 1 = volles Sprinttempo
func anlauf_anteil() -> float:
	var gehen: float = WERTE.tempi[Haltung.STEHEN]
	return clampf((zustand.anlauf - gehen) / (gehen * (WERTE.sprintfaktor - 1.0)), 0.0, 1.0)


func _reibe(faktor: float, dt: float) -> void:
	var v: float = Vector2(zustand.tempo.x, zustand.tempo.z).length()
	if v < 0.0001:
		return
	var rest: float = maxf(0.0, v - maxf(v, WERTE.reibung_mindesttempo) * WERTE.reibung * faktor * dt) / v
	zustand.tempo.x *= rest
	zustand.tempo.z *= rest


func _beschleunige(wunsch: Vector3, ziel: float, staerke: float, zugewinn: float, dt: float) -> void:
	var fehlt: float = minf(ziel, zugewinn) - (zustand.tempo.x * wunsch.x + zustand.tempo.z * wunsch.z)
	if fehlt > 0.0:
		zustand.tempo += wunsch * minf(staerke * dt * ziel, fehlt)


func _steuere_in_der_luft(wunsch: Vector3, dt: float) -> void:
	var gehen: float = WERTE.tempi[Haltung.STEHEN]
	_beschleunige(wunsch, gehen * WERTE.sprintfaktor, WERTE.luft_beschleunigung, WERTE.luft_zugewinn, dt)
	if Vector2(zustand.tempo.x, zustand.tempo.z).length() < gehen:
		_beschleunige(wunsch, gehen, WERTE.luft_beschleunigung_langsam, INF, dt)


# ---------- Springen, Rutschen, Klettern ----------
func _springe(vorn: Vector3, gerade_gedrueckt: bool) -> bool:
	var z: Bewegungszustand = zustand
	if z.sprung_puffer <= 0.0:
		return false
	if z.am_boden and _greife_kante(vorn):
		return false
	var darf: bool = z.am_boden or (z.seit_boden < WERTE.sprung_nachfrist and not z.gesprungen)
	if darf and z.tempo.y <= 0.5:
		z.sprung_puffer = 0.0
		if z.haltung == Haltung.LIEGEN:
			_wechsle(Haltung.DUCKEN)
			return false
		if z.haltung == Haltung.DUCKEN and not z.rutscht:
			_wechsle(Haltung.STEHEN)
		if z.rutscht:
			z.rutscht = false
			z.haltung = Haltung.STEHEN
		z.tempo.y = WERTE.absprung
		z.am_boden = false
		z.gesprungen = true
		if Vector2(z.tempo.x, z.tempo.z).length() > WERTE.sprung_verlust_ab:
			z.tempo.x *= 1.0 - WERTE.sprung_verlust
			z.tempo.z *= 1.0 - WERTE.sprung_verlust
		return true
	if not z.am_boden and gerade_gedrueckt:
		_greife_kante(vorn)
	return false


func _beginne_rutsche() -> void:
	var z: Bewegungszustand = zustand
	var v: float = Vector2(z.tempo.x, z.tempo.z).length()
	if v < WERTE.rutsch_ab_tempo or anlauf_anteil() < WERTE.rutsch_ab_anlauf:
		_wechsle(Haltung.DUCKEN)
		return
	var voll: float = maxf(v * WERTE.rutsch_faktor_voll, WERTE.rutsch_start_mindestens)
	var neu: float = lerpf(v * WERTE.rutsch_faktor_halb, voll, minf(1.0, anlauf_anteil() / 0.92))
	z.tempo.x *= neu / v
	z.tempo.z *= neu / v
	z.rutscht = true
	z.rutsch_zeit = 0.0


func _rutsche(wunsch: Vector3, dt: float) -> void:
	var z: Bewegungszustand = zustand
	z.rutsch_zeit += dt
	var flach: Vector3 = Vector3(z.tempo.x, 0.0, z.tempo.z)
	var v: float = flach.length()
	var richtung: Vector3 = flach / v if v > 0.001 else Vector3.ZERO
	var gefaelle: float = _gefaelle(richtung)
	var neu: float = clampf(v + (gefaelle * WERTE.rutsch_gefaelle - WERTE.rutsch_bremse) * dt, 0.0, WERTE.rutsch_hoechsttempo)
	z.tempo.x = richtung.x * neu
	z.tempo.z = richtung.z * neu
	_beschleunige(wunsch, 2.0, 3.0, INF, dt)
	if neu < WERTE.rutsch_ende_tempo or (z.rutsch_zeit > WERTE.rutsch_ende_dauer and gefaelle < 0.15):
		z.rutscht = false
		z.haltung = Haltung.DUCKEN


## Gefälle des Bodens in Laufrichtung (Höhe je Meter, bergab positiv).
func _gefaelle(richtung: Vector3) -> float:
	var treffer: Dictionary = _strahl(zustand.ort + Vector3.UP * 0.3, Vector3.DOWN * 0.8)
	if treffer.is_empty() or treffer.normal.y < 0.3:
		return 0.0
	return treffer.normal.dot(richtung) / treffer.normal.y


func _greife_kante(vorn: Vector3) -> bool:
	var z: Bewegungszustand = zustand
	if z.haltung == Haltung.LIEGEN:
		return false
	var seite: Vector3 = Vector3(-vorn.z, 0.0, vorn.x)
	var weite: float = INF
	for hoch: float in [0.3, 0.55, 0.8, 1.05, 1.3]:
		for quer: float in [-0.25, 0.0, 0.25]:
			var von: Vector3 = z.ort + Vector3.UP * hoch + seite * quer
			var wand: Dictionary = _strahl(von, vorn * WERTE.kante_weite)
			if wand.is_empty() or wand.normal.y > TRAGEND:
				continue
			if (wand.collider as Node).is_in_group(&"tuer"):
				return false
			weite = minf(weite, von.distance_to(wand.position))
	if weite == INF:
		return false
	# Hinter der Kante stehen, bei dünnen Wänden direkt darauf
	for tiefe: float in [0.45, 0.16]:
		var ueber: Vector3 = z.ort + vorn * (weite + tiefe) + Vector3.UP * (WERTE.kante_max + 0.25)
		var oben: Dictionary = _strahl(ueber, Vector3.DOWN * (WERTE.kante_max + 0.25))
		if oben.is_empty() or oben.normal.y < TRAGEND:
			continue
		var hub: float = oben.position.y - z.ort.y
		if hub < WERTE.kante_min or hub > WERTE.kante_max:
			continue
		var ziel: Vector3 = oben.position + Vector3.UP * 0.01
		if not _ist_frei(ziel, WERTE.hoehen[Haltung.DUCKEN]):
			return false
		if z.haltung == Haltung.STEHEN and not _ist_frei(ziel, WERTE.hoehen[Haltung.STEHEN]):
			z.haltung = Haltung.DUCKEN
		z.klettert = true
		z.kletter_von = z.ort
		z.kletter_nach = ziel
		z.kletter_zeit = 0.0
		z.kletter_dauer = WERTE.klettern_fest + hub * WERTE.klettern_je_meter
		z.tempo = Vector3.ZERO
		z.rutscht = false
		z.sprintet = false
		z.sprung_puffer = 0.0
		return true
	return false


func _klettere(vorn: Vector3, dt: float) -> void:
	var z: Bewegungszustand = zustand
	z.kletter_zeit += dt
	var k: float = minf(1.0, z.kletter_zeit / z.kletter_dauer)
	var hoch: float = smoothstep(0.0, 1.0, minf(1.0, k * 1.6))
	var vor: float = smoothstep(0.35, 1.0, k)
	z.hoehe = _naechste_hoehe(z.haltung, dt)
	_passe_form_an()
	z.ort = Vector3(
		lerpf(z.kletter_von.x, z.kletter_nach.x, vor),
		lerpf(z.kletter_von.y, z.kletter_nach.y, hoch),
		lerpf(z.kletter_von.z, z.kletter_nach.z, vor)
	)
	_koerper.global_position = z.ort
	if k >= 1.0:
		z.klettert = false
		z.tempo = vorn * WERTE.klettern_tempo_danach
		z.am_boden = true
		z.gesprungen = false
		z.seit_boden = 0.0


# ---------- Körper führen ----------
func _bewege_koerper(wunsch: Vector3, vorn: Vector3, springt: bool, dt: float) -> void:
	var z: Bewegungszustand = zustand
	var war_am_boden: bool = z.am_boden
	z.am_boden = false
	if war_am_boden:
		z.tempo.y = 0.0
		var wand: bool = _gehe(Vector3(z.tempo.x, 0.0, z.tempo.z) * dt)
		z.am_boden = _setze_auf(WERTE.stufe_runter)
		if wand and not z.am_boden and z.sprung_puffer > 0.0:
			_greife_kante(vorn)
	else:
		z.tempo.y -= WERTE.schwerkraft * dt
		var wand: bool = _schiebe(z.tempo * dt)
		if z.tempo.y <= 0.0 and not springt and not z.am_boden:
			z.am_boden = _setze_auf(0.02)
		if wand and not z.am_boden and wunsch != Vector3.ZERO and z.sprung_puffer > 0.0 and _greife_kante(vorn):
			return
	if z.am_boden:
		z.tempo.y = 0.0
		z.seit_boden = 0.0
		z.gesprungen = false
	else:
		z.seit_boden += dt


## Schiebt den Körper und lässt ihn an Flächen entlanggleiten. Wahr, wenn eine Wand im Weg war.
func _schiebe(weg: Vector3) -> bool:
	var z: Bewegungszustand = zustand
	var wand: bool = false
	var erste: Vector3 = Vector3.ZERO
	for i: int in SCHIEBE_SCHRITTE:
		if weg.length_squared() < 0.0000001:
			break
		var stoss: KinematicCollision3D = _koerper.move_and_collide(weg, false, RAND)
		if stoss == null:
			break
		var n: Vector3 = stoss.get_normal()
		weg = stoss.get_remainder()
		if n.y > TRAGEND:
			if z.tempo.y <= 0.0:
				z.am_boden = true
				z.untergrund = _untergrund_von(stoss.get_collider())
			weg = weg.slide(n)
			z.tempo.y = maxf(z.tempo.y, 0.0)
			continue
		if n.y > -TRAGEND:
			wand = true
		if erste != Vector3.ZERO and weg.slide(n).dot(erste) < 0.0:
			# Ecke aus zwei Wänden: nur entlang der gemeinsamen Kante weiter
			var kante: Vector3 = erste.cross(n).normalized()
			weg = kante * weg.dot(kante)
			z.tempo = kante * z.tempo.dot(kante)
			continue
		erste = n
		weg = weg.slide(n)
		z.tempo = z.tempo.slide(n)
	return wand


## Ein Schritt am Boden: erst gerade, bei einem Hindernis über die Stufe.
func _gehe(weg: Vector3) -> bool:
	if weg.length_squared() < 0.0000001:
		return false
	var z: Bewegungszustand = zustand
	var start: Transform3D = _koerper.global_transform
	var tempo: Vector3 = z.tempo
	if not _schiebe(weg):
		return false
	var ende: Transform3D = _koerper.global_transform
	var ende_tempo: Vector3 = z.tempo
	var weit: float = (ende.origin - start.origin).dot(weg.normalized())

	_koerper.global_transform = start
	z.tempo = tempo
	_koerper.move_and_collide(Vector3.UP * WERTE.stufe_hoch, false, RAND)
	_schiebe(weg)
	var oben_weit: float = (_koerper.global_position - start.origin).dot(weg.normalized())
	if oben_weit > weit + 0.0005:
		var hub: float = _koerper.global_position.y - start.origin.y
		if _setze_auf(hub + 0.02) and _koerper.global_position.y - start.origin.y > 0.0005:
			z.tempo.y = 0.0
			return false
	_koerper.global_transform = ende
	z.tempo = ende_tempo
	z.am_boden = false
	return true


## Senkt den Körper auf den Boden, höchstens um `tiefe`. Steht dort nichts Tragendes, bleibt er, wo er war.
func _setze_auf(tiefe: float) -> bool:
	var start: Vector3 = _koerper.global_position
	var stoss: KinematicCollision3D = _koerper.move_and_collide(Vector3.DOWN * tiefe, false, RAND)
	if stoss == null:
		_koerper.global_position = start
		return false
	if stoss.get_normal().y > TRAGEND or _steht_auf_kante(stoss):
		zustand.untergrund = _untergrund_von(stoss.get_collider())
		return true
	_koerper.global_position = start
	return false


## Die runde Kapsel liegt an Stufenkanten schräg auf. Zählt als Boden, wenn hinter der Kante eine Trittfläche ist.
func _steht_auf_kante(stoss: KinematicCollision3D) -> bool:
	var punkt: Vector3 = stoss.get_position()
	var weg: Vector3 = Vector3(punkt.x - _koerper.global_position.x, 0.0, punkt.z - _koerper.global_position.z)
	if weg.length_squared() < 0.000001 or punkt.y > _koerper.global_position.y + WERTE.radius:
		return false
	var tritt: Dictionary = _strahl(punkt + weg.normalized() * 0.02 + Vector3.UP * 0.05, Vector3.DOWN * 0.08)
	return not tritt.is_empty() and tritt.normal.y > TRAGEND


func _strahl(von: Vector3, weg: Vector3) -> Dictionary:
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(von, von + weg, EBENE_FEST, [_koerper.get_rid()])
	return _koerper.get_world_3d().direct_space_state.intersect_ray(frage)


static func _untergrund_von(kollision: Object) -> StringName:
	return kollision.get_meta(&"untergrund", &"boden") if kollision != null else &"boden"
