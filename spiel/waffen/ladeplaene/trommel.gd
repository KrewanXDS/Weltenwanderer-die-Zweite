extends Ladeplan
## Revolver: Trommel nach links heraus, alle Hülsen ausstoßen, dreimal zwei Patronen einstecken, zuklappen.

const HERAUS: Vector3 = Vector3(-0.034, -0.012, 0.0)
const PAARE: Array[StringName] = [&"patronen_1", &"patronen_2", &"patronen_3"]
const STECKT: Array[float] = [0.48, 0.58, 0.68]
const FAELLT: float = 0.26


func klaenge() -> Dictionary[float, StringName]:
	var liste: Dictionary[float, StringName] = {0.1: StringName("auf_" + klangart), 0.81: StringName("zu_" + klangart)}
	for k: float in STECKT:
		liste[k - 0.02] = StringName("patrone_" + klangart)
	return liste


func auswurf() -> Dictionary[float, int]:
	return {FAELLT: 6}


func haltung(k: float) -> Transform3D:
	var offen: float = smoothstep(0.02, 0.14, k) * (1.0 - smoothstep(0.8, 0.88, k))
	var hoch: float = smoothstep(0.16, 0.24, k) * (1.0 - smoothstep(0.32, 0.4, k))
	var runter: float = smoothstep(0.36, 0.44, k) * (1.0 - smoothstep(0.76, 0.82, k))
	var stups: float = _buckel(0.46, 0.5, k) + _buckel(0.56, 0.6, k) + _buckel(0.66, 0.7, k)
	return Transform3D(
		Basis.from_euler(Vector3(0.8 * hoch - 0.2 * runter + 0.15 * offen + 0.012 * stups, -0.2 * offen, -0.85 * offen - 0.25 * _buckel(0.82, 0.92, k))),
		Vector3(-0.03 * offen, 0.055 * offen + 0.02 * hoch - 0.05 * runter, -0.03 * offen)
	)


func bewege(m: Waffenmodell, k: float) -> void:
	var heraus: Vector3 = HERAUS * smoothstep(0.09, 0.14, k) * (1.0 - smoothstep(0.8, 0.84, k))
	var stoss: float = _buckel(0.22, 0.31, k)
	m.versetze(&"trommel", Transform3D(Basis.IDENTITY, heraus))
	for i: int in PAARE.size():
		m.versetze(PAARE[i], Transform3D(Basis.IDENTITY, heraus + Vector3(0, 0, 0.02 * stoss)))
		m.zeige(PAARE[i], k < FAELLT or k >= STECKT[i])
	var weg: Vector3 = einschub(ladeweg(k, STECKT, 0.1))
	var zur_patrone: float = smoothstep(0.31, 0.38, k)
	var paar: int = STECKT.find_custom(func(t: float) -> bool: return k < t)
	m.versetze(Waffenmodell.LOSE, Transform3D(Basis(Vector3.BACK, TAU / 3.0 * maxi(paar, 0)), heraus + weg))
	m.zeige(Waffenmodell.LOSE, zur_patrone > 0.5 and haelt_patrone(k, STECKT))
	var an_der_trommel: Transform3D = m.art.griff(&"trommel")
	an_der_trommel.origin += heraus
	var an_der_patrone: Transform3D = m.art.griff(&"patrone")
	an_der_patrone.origin += heraus + weg
	m.greife_patrone(zur_patrone > 0.5 and k < 0.74)
	m.fuehre_hand([
		[an_der_trommel, smoothstep(0.0, 0.09, k)], [an_der_patrone, zur_patrone],
		[an_der_trommel, smoothstep(0.7, 0.78, k)], [m.vorn(), smoothstep(0.85, 0.97, k)],
	])
