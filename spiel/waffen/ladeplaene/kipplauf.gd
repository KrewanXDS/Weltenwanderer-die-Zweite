extends Ladeplan
## Doppelflinte: Läufe abkippen, beide Hülsen herausfallen lassen, zwei Patronen einstecken, zuklappen.

const KNICK: float = -0.62
const STECKT: Array[float] = [0.5, 0.64]
const LAEUFE: Array[StringName] = [&"patrone_r", &"patrone_l"]
## Abstand der beiden Läufe
const NACH_LINKS: Vector3 = Vector3(-0.0268, 0.0, 0.0)
const FAELLT: float = 0.26


func klaenge() -> Dictionary[float, StringName]:
	return {
		0.07: StringName("auf_" + klangart), STECKT[0] - 0.02: StringName("patrone_" + klangart),
		STECKT[1] - 0.02: StringName("patrone_" + klangart), 0.77: StringName("zu_" + klangart),
	}


func auswurf() -> Dictionary[float, int]:
	return {FAELLT: 2}


func haltung(k: float) -> Transform3D:
	var offen: float = smoothstep(0.04, 0.16, k) * (1.0 - smoothstep(0.76, 0.82, k))
	var hoch: float = smoothstep(0.18, 0.24, k) * (1.0 - smoothstep(0.32, 0.4, k))
	var schwung: float = _buckel(0.78, 0.86, k)
	return Transform3D(
		Basis.from_euler(Vector3(0.02 * offen + 0.5 * hoch + 0.25 * schwung, 0.25 * offen, 0.2 * offen)),
		Vector3(-0.07 * offen, 0.055 * offen + 0.04 * hoch + 0.02 * schwung, -0.05 * offen)
	)


func bewege(m: Waffenmodell, k: float) -> void:
	var knick: Basis = Basis(Vector3.RIGHT, KNICK * smoothstep(0.07, 0.15, k) * (1.0 - smoothstep(0.75, 0.8, k)))
	m.versetze(&"laeufe", Transform3D(knick, Vector3.ZERO))
	m.versetze(&"hebel", Transform3D(Basis(Vector3.UP, -0.5 * _buckel(0.02, 0.16, k)), Vector3.ZERO))
	for i: int in LAEUFE.size():
		# Der Auszieher hebt die Hülsen ein Stück an, dann fallen sie
		var heraus: float = 0.014 * smoothstep(0.1, 0.16, k) if k < FAELLT else 0.0
		m.versetze(LAEUFE[i], Transform3D(knick, knick * Vector3(0, 0, heraus)))
		m.zeige(LAEUFE[i], k < FAELLT or k >= STECKT[i])
	var links: float = smoothstep(STECKT[0], STECKT[1], k)
	var weg: Vector3 = NACH_LINKS * links + einschub(ladeweg(k, STECKT, 0.13))
	var an_der_patrone: float = smoothstep(0.27, 0.37, k)
	m.versetze(Waffenmodell.LOSE, Transform3D(knick, knick * weg))
	m.zeige(Waffenmodell.LOSE, an_der_patrone > 0.5 and haelt_patrone(k, STECKT))
	var hand: Transform3D = m.mitnahme(Waffenmodell.LOSE) * m.art.griff(&"patrone")
	m.greife_patrone(an_der_patrone > 0.5 and k < 0.7)
	m.fuehre_hand([[hand, an_der_patrone], [m.vorn(), smoothstep(0.66, 0.74, k)]])
