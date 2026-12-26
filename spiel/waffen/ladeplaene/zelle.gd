extends Ladeplan
## Energiegewehr: leere Zelle raus, volle rein, dann laden sich die Spulen auf.


func klaenge() -> Dictionary[float, StringName]:
	return {0.13: &"laden_raus", 0.51: &"laden_rein", 0.62: &"laden_energie"}


func haltung(k: float) -> Transform3D:
	var h: float = _halten(k, 0.15, 0.82)
	return Transform3D(Basis.from_euler(Vector3(0.28 * h, 0.12 * h, -0.6 * h)), Vector3(-0.05 * h, 0.05 * h + 0.016 * _buckel(0.53, 0.62, k), -0.05 * h))


func bewege(m: Waffenmodell, k: float) -> void:
	var weg: Transform3D = magazinweg(smoothstep(0.14, 0.27, k) if k < 0.28 else 1.0 - smoothstep(0.28, 0.55, k))
	m.versetze(&"magazin", weg)
	var an_der_zelle: Transform3D = m.art.griff(&"magazin")
	an_der_zelle.origin += weg.origin
	m.fuehre_hand([[an_der_zelle, smoothstep(0.0, 0.12, k)], [m.vorn(), smoothstep(0.6, 0.8, k)]])
