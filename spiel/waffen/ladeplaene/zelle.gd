extends Ladeplan
## Energiegewehr: leere Zelle raus, volle rein, dann laden sich die Spulen auf.


func klaenge() -> Dictionary[float, StringName]:
	return {0.15: &"laden_raus", 0.55: &"laden_rein", 0.62: &"laden_energie"}


func haltung(k: float) -> Transform3D:
	var h: float = _halten(k, 0.15, 0.82)
	return Transform3D(Basis.from_euler(Vector3(0.28 * h, 0.12 * h, -0.6 * h)), Vector3(-0.05 * h, 0.05 * h + 0.016 * _buckel(0.53, 0.62, k), -0.05 * h))


func bewege(m: Waffenmodell, k: float) -> void:
	var weg: float = smoothstep(0.14, 0.27, k) if k < 0.28 else 1.0 - smoothstep(0.28, 0.55, k)
	var an_der_zelle: Transform3D = fuehre_magazin(m, k, weg, 0.15, 0.28)
	m.fuehre_hand([[an_der_zelle, smoothstep(0.0, 0.12, k)], [m.vorn(), smoothstep(0.6, 0.8, k)]])
