#!/usr/bin/env python3
"""Klänge für BR-7, LMG-249, AWR .300 und XM-E1 aus echten Aufnahmen → spiel/assets/klaenge/<name>.wav

Aufruf: python3 -I werkzeuge/klaenge_lange_waffen.py <Ordner mit den Aufnahmen> [Anfang des Namens …]
Ordner, Werkzeuge und Lizenz wie bei klaenge_schneiden.py.
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import klaenge_schneiden as ks  # noqa: E402

# Wie laut, siehe LAUTHEIT in klaenge_schneiden.py. Das AWR ist die lauteste Waffe.
ks.LAUTHEIT |= {
    "dreischlag": -12.5, "hornisse": -13, "falkenauge": -11, "sternbrecher": -15,
    "deckel": -19, "kasten": -19, "durchladen": -18, "kammer": -19, "zelle": -20,
}


def energie(o: Path, zisch: float, tempo: float) -> np.ndarray:
    """Schuss des XM-E1: Entladung eines Kondensators als Schlag, ein echter Lichtbogen als Zischen, unten der Druck eines Gewehrs."""
    def t(*a, **k):
        return ks.teil(o, *a, **k)

    schlag = t(831913, 0.0, 0.34, tempo=1.15 * tempo, tief=60)
    bogen = t(265247, zisch, 0.15, -5, tempo=1.25 * tempo, tief=700)
    nachhall = t(265247, zisch + 0.08, 0.26, -15, tempo=0.6 * tempo, tief=300, hoch=5000, ab=0.03, einsatz=False)
    y = np.tile(ks.mische(schlag, bogen, nachhall, druck=2.2), (2, 1))
    druck = ks.filtere(ks.ab_knall(o / "schuesse/AR-15/D_24P.wav", 0.54, 0.34, 1.1), 420, "low")
    y[:, :druck.shape[1]] += 0.7 * ks.ausblenden(druck / np.abs(druck).max(), 0.6)[:, :y.shape[1]]
    # Der Bogen steht etwas breiter als der Schlag
    y[1, 12:] = 0.8 * y[1, 12:] + 0.2 * y[0, :-12]
    return np.tanh(1.6 * ks.ausblenden(y, 0.6) / np.abs(y).max())


def alle(o: Path) -> dict:
    def t(*a, **k):
        return ks.teil(o, *a, **k)

    k: dict = {}
    # LMG: Ein M60 wird vollständig nachgeladen
    k["deckel_auf"] = lambda: ks.mische(t(881369, 0.74, 0.36))
    k["kasten_raus"] = lambda: ks.mische(t(881369, 1.26, 0.52))
    k["kasten_rein"] = lambda: ks.mische(t(881369, 2.50, 0.62))
    k["deckel_zu"] = lambda: ks.mische(t(881369, 5.27, 0.32))
    k["durchladen_kasten"] = lambda: ks.mische(t(881369, 6.11, 0.27), t(881369, 6.50, 0.22, ab=0.29))
    # Kammerverschluss: Mosin-Nagant. Auf = Griff hoch und zurück, zu = vor und Griff herunter
    k["kammer_auf"] = lambda: ks.mische(t(267895, 1.08, 0.13), t(267895, 1.55, 0.22, ab=0.14))
    k["kammer_zu"] = lambda: ks.mische(t(267895, 1.90, 0.20), t(267895, 2.26, 0.24, ab=0.17))
    # Nach dem Schuss in einem Zug, passend zur Bewegung in waffen/bauarten/falkenauge.tres
    k["kammer_repetiert"] = lambda: ks.mische(t(267895, 1.08, 0.13), t(267895, 1.55, 0.22, ab=0.26), t(267895, 1.90, 0.20, ab=0.46), t(267895, 2.26, 0.24, ab=0.64))
    k["kammer_magazin_raus"] = lambda: ks.mische(t(263513, 0.15, 0.34, tempo=0.9))
    k["kammer_magazin_rein"] = lambda: ks.mische(t(263513, 2.80, 0.30, tempo=0.88))
    # Energiezelle: Akku einer Kamera, darunter das Einrasten eines echten Magazins
    k["zelle_raus"] = lambda: ks.mische(t(840869, 4.26, 0.30, tief=120), t(263513, 0.15, 0.24, -6, tempo=0.8))
    k["zelle_rein"] = lambda: ks.mische(t(263513, 2.80, 0.26, tempo=0.8), t(840869, 6.86, 0.24, -3, ab=0.05))
    k["zelle_laedt"] = lambda: ks.mische(t(265247, 0.2, 0.36, -10, tempo=0.55, tief=250, hoch=6000), t(831913, 0.0, 0.24, 0, tempo=1.8, ab=0.24))
    # Schüsse
    s = o / "schuesse"
    mosin, ak, tikka = s / "Mosin Nagant", s / "AK-47", s / "Tikka"
    for i, zeit in enumerate((1.03, 5.01, 9.15), 1):
        k[f"dreischlag_{i}"] = lambda z=zeit: ks.schuss((mosin / "M_21P.wav", z), (mosin / "M_26P.wav", 1.13), 1.25)
    for i, zeit in enumerate((3.25, 6.02, 9.15), 1):
        k[f"hornisse_{i}"] = lambda z=zeit: ks.schuss((ak / "C_28P.wav", z), (ak / "C_31P.wav", 0.33), 1.0)
    for i, zeit in enumerate((0.57, 5.66), 1):
        k[f"falkenauge_{i}"] = lambda z=zeit: ks.schuss((tikka / "W_29P.wav", z), (tikka / "W_24P.wav", 0.75), 2.2, 0.95)
    for i, (zisch, tempo) in enumerate(((0.21, 1.0), (1.29, 1.05), (2.21, 0.96)), 1):
        k[f"sternbrecher_{i}"] = lambda z=zisch, p=tempo: energie(o, z, p)
    return k


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for name, baue in alle(Path(sys.argv[1])).items():
        if len(sys.argv) == 2 or any(name.startswith(a) for a in sys.argv[2:]):
            ks.speichere(name, baue())
