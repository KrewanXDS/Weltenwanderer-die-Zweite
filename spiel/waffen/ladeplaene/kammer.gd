extends Ladeplan
## Scharfschützengewehr: Die rechte Hand öffnet und schließt den Verschluss, die linke tauscht das Magazin.


func klaenge() -> Dictionary[float, StringName]:
	return {0.08: &"laden_auf", 0.18: &"laden_schlitten", 0.28: &"laden_raus", 0.57: &"laden_rein", 0.76: &"laden_zu"}


func haltung(k: float) -> Transform3D:
	var h: float = _halten(k, 0.12, 0.86)
	return Transform3D(
		Basis.from_euler(Vector3(0.2 * h, 0.2 * h, -0.25 * h - 0.12 * _buckel(0.06, 0.2, k) - 0.12 * _buckel(0.74, 0.88, k))),
		Vector3(-0.05 * h, 0.02 * h + 0.015 * _buckel(0.58, 0.66, k), -0.06 * h + 0.03 * _buckel(0.16, 0.3, k) + 0.03 * _buckel(0.72, 0.84, k))
	)


func bewege(m: Waffenmodell, k: float) -> void:
	m.schiebe_verschluss(smoothstep(0.09, 0.2, k) * (1.0 - smoothstep(0.7, 0.79, k)))
	var weg: Transform3D = magazinweg(smoothstep(0.28, 0.35, k) if k < 0.36 else 1.0 - smoothstep(0.36, 0.6, k))
	m.versetze(&"magazin", weg)
	var am_magazin: Transform3D = m.art.griff(&"magazin")
	am_magazin.origin += weg.origin
	m.fuehre_hand([[am_magazin, smoothstep(0.12, 0.26, k)], [m.vorn(), smoothstep(0.64, 0.84, k)]])
	var auf: float = smoothstep(0.0, 0.085, k) * (1.0 - smoothstep(0.21, 0.3, k))
	m.fuehre_rechts(auf + smoothstep(0.6, 0.69, k) * (1.0 - smoothstep(0.8, 0.92, k)))
