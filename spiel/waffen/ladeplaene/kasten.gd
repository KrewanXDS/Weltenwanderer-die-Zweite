extends Ladeplan
## Leichtes MG: Deckel auf, Gurtkasten samt Gurt tauschen, Deckel zu, leergeschossen dazu durchladen.

const DECKELWINKEL: float = -1.25


func klaenge() -> Dictionary[float, StringName]:
	var liste: Dictionary[float, StringName] = {0.1: &"deckel_auf", 0.23: &"kasten_raus", 0.49: &"kasten_rein", 0.69: &"deckel_zu"}
	if not taktisch:
		liste[0.8] = &"durchladen_kasten"
	return liste


func haltung(k: float) -> Transform3D:
	var h: float = _halten(k, 0.14, 0.88)
	var schlag: float = _buckel(0.68, 0.76, k)
	var zug: float = 0.0 if taktisch else _buckel(0.82, 0.92, k)
	return Transform3D(
		Basis.from_euler(Vector3(0.24 * h - 0.06 * schlag, 0.3 * h, -0.3 * h)),
		Vector3(-0.05 * h, 0.01 * h + 0.02 * schlag, -0.05 * h + 0.03 * zug)
	)


func bewege(m: Waffenmodell, k: float) -> void:
	var auf: float = smoothstep(0.09, 0.14, k) * (1.0 - smoothstep(0.66, 0.7, k))
	m.versetze(&"deckel", Transform3D(Basis(Vector3.RIGHT, DECKELWINKEL * auf), Vector3.ZERO))
	var weg: Transform3D = magazinweg(smoothstep(0.22, 0.33, k) if k < 0.34 else 1.0 - smoothstep(0.34, 0.56, k))
	m.versetze(&"magazin", weg)
	m.schiebe_verschluss(0.0 if taktisch else smoothstep(0.8, 0.838, k) * (1.0 - smoothstep(0.86, 0.875, k)))
	# Die Hand fährt mit dem Deckel hoch, der Arm kommt dabei weiter von unten
	var am_deckel: Transform3D = m.art.griff(&"deckel")
	am_deckel.origin = m.mitnahme(&"deckel") * am_deckel.origin
	var am_kasten: Transform3D = m.art.griff(&"magazin")
	am_kasten.origin += weg.origin
	var ziele: Array[Array] = [[am_deckel, smoothstep(0.0, 0.08, k)], [am_kasten, smoothstep(0.13, 0.21, k)], [am_deckel, smoothstep(0.58, 0.65, k)]]
	if taktisch:
		ziele.append([m.vorn(), smoothstep(0.72, 0.86, k)])
	else:
		ziele.append([m.mitnahme(m.art.verschluss) * m.art.griff(&"verschluss"), smoothstep(0.72, 0.79, k)])
		ziele.append([m.vorn(), smoothstep(0.88, 0.97, k)])
	m.fuehre_hand(ziele)
