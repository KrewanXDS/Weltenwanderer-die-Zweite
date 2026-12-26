extends Ladeplan
## Gewehr und Maschinenpistole: altes Magazin raus, neues rein, leergeschossen dazu durchladen.


func klaenge() -> Dictionary[float, StringName]:
	var liste: Dictionary[float, StringName] = {0.16: &"laden_raus", _sitzt(): &"laden_rein"}
	if not taktisch:
		liste[_durchladen()] = _durchladeklang()
	return liste


## Zeitpunkt, an dem das neue Magazin sitzt
func _sitzt() -> float:
	return 0.62 if taktisch else 0.52


func _durchladen() -> float:
	return 0.72


func _durchladeklang() -> StringName:
	return &"laden_durchladen"


func haltung(k: float) -> Transform3D:
	var h: float = _halten(k, 0.16, 0.75 if taktisch else 0.84)
	var zug: float = 0.0 if taktisch else _buckel(0.68, 0.8, k)
	var ort: Vector3 = Vector3(-0.055 * h, 0.05 * h + 0.018 * _buckel(_sitzt() - 0.02, _sitzt() + 0.08, k) - 0.02 * _buckel(0.14, 0.24, k), -0.05 * h + 0.025 * zug)
	var dreh: Vector3 = Vector3(0.3 * h + 0.06 * zug, 0.16 * h, -0.55 * h + (0.0 if taktisch else 0.5 * smoothstep(0.58, 0.67, k) * h))
	return Transform3D(Basis.from_euler(dreh), ort)


func bewege(m: Waffenmodell, k: float) -> void:
	var am_magazin: Transform3D = fuehre_magazin(m, k, _magazin(k), _raus(), 0.3)
	if not taktisch:
		m.spanne(_offen(k))
	m.fuehre_hand(_hand(m, k, am_magazin))


## Zeitpunkt, an dem das alte Magazin aus dem Schacht ist
func _raus() -> float:
	return 0.16


## Weg des Magazins: 0 = sitzt, 1 = außer Sicht. Erst geht das alte, dann kommt das neue.
func _magazin(k: float) -> float:
	return smoothstep(0.15, 0.29, k) if k < 0.3 else 1.0 - smoothstep(0.3, _sitzt(), k)


## Verschluss: 1 = ganz hinten
func _offen(k: float) -> float:
	return smoothstep(0.665, 0.715, k) * (1.0 - smoothstep(0.745, 0.765, k))


## Ziele der linken Hand, siehe Waffenmodell.fuehre_hand()
func _hand(m: Waffenmodell, k: float, am_magazin: Transform3D) -> Array[Array]:
	var ziele: Array[Array] = [[am_magazin, smoothstep(0.01, 0.13, k)]]
	if taktisch:
		ziele.append([m.vorn(), smoothstep(0.67, 0.86, k)])
	else:
		ziele.append([m.am_verschluss(), smoothstep(0.555, 0.66, k)])
		ziele.append([m.vorn(), smoothstep(0.775, 0.93, k)])
	return ziele
