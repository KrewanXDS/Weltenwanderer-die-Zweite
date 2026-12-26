extends Ladeplan
## Gewehr und Maschinenpistole: altes Magazin raus, neues rein, leergeschossen dazu der Fanghebel.


func klaenge() -> Dictionary[float, StringName]:
	var liste: Dictionary[float, StringName] = {0.15: StringName("magazin_raus_" + klangart), _sitzt() - 0.05: StringName("magazin_rein_" + klangart)}
	if not taktisch:
		liste[_durchladen()] = StringName("schlitten_" + klangart)
	return liste


## Zeitpunkt, an dem das neue Magazin sitzt
func _sitzt() -> float:
	return 0.62 if taktisch else 0.52


func _durchladen() -> float:
	return 0.7


func haltung(k: float) -> Transform3D:
	var h: float = _halten(k, 0.16, 0.75 if taktisch else 0.84)
	var zug: float = 0.0 if taktisch else _buckel(0.68, 0.8, k)
	var ort: Vector3 = Vector3(-0.055 * h, 0.05 * h + 0.018 * _buckel(_sitzt() - 0.02, _sitzt() + 0.08, k) - 0.02 * _buckel(0.14, 0.24, k), -0.05 * h + 0.025 * zug)
	var dreh: Vector3 = Vector3(0.3 * h + 0.06 * zug, 0.16 * h, -0.55 * h + (0.0 if taktisch else 0.22 * smoothstep(0.58, 0.67, k) * h))
	return Transform3D(Basis.from_euler(dreh), ort)


func bewege(m: Waffenmodell, k: float) -> void:
	var weg: Transform3D = magazinweg(_magazin(k))
	m.versetze(&"magazin", weg)
	m.schiebe_verschluss(0.0 if taktisch else _offen(k))
	var am_magazin: Transform3D = m.art.griff(&"magazin")
	am_magazin.origin += weg.origin
	var griff: Vector2 = _hand(k)
	m.fuehre_hand([[am_magazin, griff.x / maxf(1.0 - griff.y, 0.001)], [m.art.griff(&"fanghebel"), griff.y]])


## Weg des Magazins: 0 = sitzt, 1 = außer Sicht. Erst geht das alte, dann kommt das neue.
func _magazin(k: float) -> float:
	return smoothstep(0.15, 0.29, k) if k < 0.3 else 1.0 - smoothstep(0.3, _sitzt(), k)


## 1 = ganz hinten. Leergeschossen steht er offen, bis die linke Hand den Fanghebel drückt.
func _offen(k: float) -> float:
	return 1.0 - smoothstep(0.715, 0.735, k)


## Anteile der linken Hand: x = am Magazin, y = am Fanghebel. Der Rest liegt vorn.
func _hand(k: float) -> Vector2:
	if taktisch:
		return Vector2(smoothstep(0.01, 0.13, k) * (1.0 - smoothstep(0.67, 0.86, k)), 0.0)
	var hebel: float = smoothstep(0.555, 0.66, k)
	return Vector2(smoothstep(0.01, 0.13, k) * (1.0 - hebel), hebel * (1.0 - smoothstep(0.775, 0.93, k)))
