#!/usr/bin/env python3
"""Klänge für MPK-9, Model 87, .44 Magnum und SxS 12 aus echten Aufnahmen → spiel/assets/klaenge/<name>.wav

Aufruf: python3 -I werkzeuge/klaenge_nahdistanz.py <Ordner mit den Aufnahmen> [Anfang des Namens …]
Ordner, Werkzeuge und Lizenz wie bei klaenge_schneiden.py.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import klaenge_schneiden as ks  # noqa: E402

# Wie laut, siehe LAUTHEIT in klaenge_schneiden.py. Die Doppelflinte ist die lauteste, die MPK-9 die leiseste.
ks.LAUTHEIT |= {
    "wespe": -14.5, "flintbuechse": -12, "donnerhahn": -12.5, "doppelzorn": -11.5,
    "patrone": -21, "durchladen": -18, "auf_": -20, "zu_": -18,
}


def alle(o: Path) -> dict:
    def t(*a, **k):
        return ks.teil(o, *a, **k)

    k: dict = {}
    # Pumpgun: Eine SPAS-12 bekommt drei Patronen und wird durchgeladen
    for i, von in enumerate((0.03, 0.76, 1.52), 1):
        k[f"patrone_schrot_{i}"] = lambda v=von: ks.mische(t(882671, v, 0.24))
    k["durchladen_schrot"] = lambda: ks.mische(t(882671, 2.28, 0.52))
    # Doppelflinte: Kipplauf einer einläufigen Flinte
    k["auf_schrot"] = lambda: ks.mische(t(52202, 0.34, 0.40))
    k["zu_schrot"] = lambda: ks.mische(t(52202, 5.36, 0.36))
    # Revolver: Patronen einzeln in die Trommel, dann zuklappen
    k["auf_revolver"] = lambda: ks.mische(t(677159, 0.26, 0.20), t(881371, 1.10, 0.10, -4, ab=0.05))
    for i, von in enumerate((4.92, 6.44, 8.94), 1):
        k[f"patrone_revolver_{i}"] = lambda v=von: ks.mische(t(881371, v, 0.18))
    k["zu_revolver"] = lambda: ks.mische(t(881371, 16.00, 0.24))
    # Schüsse
    s = o / "schuesse"
    m45, mossberg, sw, model12 = s / "Carl Gustav M45", s / "Mossberg", s / "Smith & Wesson 642", s / "Model 12"
    for i, (nah, fern) in enumerate(((0.31, 0.34), (3.50, 2.26), (6.74, 5.27)), 1):
        k[f"wespe_{i}"] = lambda n=nah, f=fern: ks.schuss((m45 / "G_31P.wav", n), (m45 / "G_20P.wav", f), 0.8)
    for i, (nah, fern) in enumerate(((1.70, 0.78), (4.97, 4.58), (1.70, 7.96)), 1):
        k[f"flintbuechse_{i}"] = lambda n=nah, f=fern: ks.schuss((mossberg / "N_30P.wav", n), (mossberg / "N_26P.wav", f), 1.5)
    # Magnum und Kaliber 12 aus zwei Läufen klingen tiefer als die Aufnahmen
    for i, (nah, fern) in enumerate(((0.80, 0.67), (6.23, 5.51)), 1):
        k[f"donnerhahn_{i}"] = lambda n=nah, f=fern: ks.schuss((sw / "V_27P.wav", n), (sw / "V_22P.wav", f), 1.4, 0.86)
    for i, (nah, fern) in enumerate(((0.84, 0.90), (7.46, 7.07)), 1):
        k[f"doppelzorn_{i}"] = lambda n=nah, f=fern: ks.schuss((model12 / "K_22P.wav", n), (model12 / "K_17P.wav", f), 1.5, 0.93)
    return k


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for name, baue in alle(Path(sys.argv[1])).items():
        if len(sys.argv) == 2 or any(name.startswith(a) for a in sys.argv[2:]):
            ks.speichere(name, baue())
