#!/usr/bin/env python3
"""Schneidet und mischt alle Klänge des Spiels aus echten Aufnahmen → spiel/assets/klaenge/<name>.wav, Schleifen als .ogg

Aufruf: python3 -I werkzeuge/klaenge_schneiden.py <Ordner mit den Aufnahmen> [Anfang des Namens …]
Braucht numpy, scipy und ffmpeg. Der Ordner enthält:
  freesound/<Nummer>.mp3    Vorschau in hoher Qualität (…-hq.mp3) von https://freesound.org/s/<Nummer>/
  schuesse/                 entpackte „Free Firearm Sound Library“ (Ordner „Prepared SFX Library“)
Alle Aufnahmen sind CC0, die Liste mit Urhebern steht in QUELLEN.md.
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
from scipy.ndimage import maximum_filter1d, median_filter, uniform_filter1d
from scipy.signal import butter, sosfilt, sosfiltfilt

RATE = 44100
ZIEL = Path(__file__).resolve().parent.parent / "spiel/assets/klaenge"
# Lautheit der lautesten 80 ms in dB. Schüsse stehen vorn, Schritte und Griffe bleiben darunter.
LAUTHEIT = {
    "grenzer": -13, "stechling": -14, "magazin": -20, "schlitten": -19, "leer": -23, "waffe_ziehen": -25,
    "beton": -17, "stahl": -13, "papier": -21, "koerper": -17, "klapp": -16, "schritt": -24, "landung": -20,
    "lagerfeuer": -27, "waldnacht": -36, "portal": -21, "klick": -29,
}
SCHLEIFEN = ("lagerfeuer", "waldnacht")
_geladen: dict = {}


def lade(datei: Path, spuren: int = 1) -> np.ndarray:
    """Aufnahme als Feld (Spuren, Werte)"""
    if (datei, spuren) not in _geladen:
        if not datei.exists():
            sys.exit(f"{datei} fehlt")
        roh = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", str(datei), "-ac", str(spuren), "-ar", str(RATE), "-f", "f32le", "-"],
            capture_output=True, check=True).stdout
        _geladen[datei, spuren] = np.frombuffer(roh, "<f4").reshape(-1, spuren).T.astype(float)
    return _geladen[datei, spuren]


def filtere(y: np.ndarray, grenze: float, art: str) -> np.ndarray:
    return sosfiltfilt(butter(2, grenze, art, fs=RATE, output="sos"), y)


def ausblenden(y: np.ndarray, anteil: float = 0.5) -> np.ndarray:
    y = y.copy()
    k = int(y.shape[-1] * anteil)
    y[..., -k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    y[..., :40] *= np.linspace(0, 1, 40)
    return y


def teil(ordner: Path, nummer: int, von: float, dauer: float, pegel: float = 0.0, tempo: float = 1.0,
         tief: float = 40.0, hoch: float = 0.0, ab: float = 0.0, einsatz: bool = True) -> tuple[float, np.ndarray]:
    """Ausschnitt aus einer Aufnahme, auf Spitze 1 gebracht und um pegel dB verändert.

    tief/hoch schneiden darunter und darüber ab. ab ist der Beginn in der Mischung. Mit einsatz
    beginnt der Ausschnitt genau am ersten lauten Anschlag, damit Klang und Bild zusammenpassen.
    """
    y = lade(ordner / f"freesound/{nummer}.mp3")[0]
    y = y[int(von * RATE):int((von + dauer * tempo + 0.1) * RATE)]
    y = filtere(y, tief, "high")
    if hoch:
        y = filtere(y, hoch, "low")
    if einsatz:
        y = y[max(0, int(np.argmax(np.abs(y) > 0.12 * np.abs(y).max())) - 60):]
    y = np.interp(np.arange(int(len(y) / tempo)) * tempo, np.arange(len(y)), y)[:int(dauer * RATE)]
    return ab, 10 ** (pegel / 20) * ausblenden(y) / np.abs(y).max()


def mische(*teile: tuple[float, np.ndarray], druck: float = 1.2) -> np.ndarray:
    """Legt die Teile übereinander und begrenzt die Spitze weich."""
    y = np.zeros(max(int(ab * RATE) + len(t) for ab, t in teile))
    for ab, t in teile:
        y[int(ab * RATE):int(ab * RATE) + len(t)] += t
    return np.tanh(druck * y / np.abs(y).max())


def ab_knall(datei: Path, zeit: float, dauer: float, tempo: float) -> np.ndarray:
    """Stereo ab dem Knall nahe zeit, auf Spitze 1 gebracht"""
    y = lade(datei, 2)
    a = int((zeit - 0.03) * RATE)
    spitze = np.abs(y[:, a:a + RATE // 4]).max(0)
    a += max(0, int(np.argmax(spitze > 0.08 * spitze.max())) - 60)
    y = y[:, a:a + int(dauer * tempo * RATE) + 2]
    n = np.arange(int(dauer * RATE)) * tempo
    y = np.array([np.interp(n, np.arange(y.shape[1]), s) for s in y])
    return y / np.abs(y).max()


def glaette(y: np.ndarray, ab: int) -> np.ndarray:
    """Nimmt kurze Klicks aus dem Nachhall (Hülsen, Mechanik, Echo des Kugelfangs)."""
    kurz = maximum_filter1d(np.abs(y).max(0), 130)
    schritt = 32
    ruhig = np.repeat(median_filter(kurz[::schritt], 81), schritt)[:len(kurz)]
    staerke = np.minimum(1, 1.25 * ruhig / np.maximum(kurz, 1e-6)) ** 1.2
    staerke[:ab] = 1
    return y * uniform_filter1d(staerke, 90)


def schuss(nah: tuple[Path, float], fern: tuple[Path, float], dauer: float, tempo: float = 1.0) -> np.ndarray:
    """Ein Schuss in Stereo: der harte Knall aus der Nähe, darunter Druck und Raum aus mittlerer Entfernung.

    Zwischen Knall und Nachhall liegen in der Aufnahme rund 60 dB, das geben Kopfhörer nicht her.
    Der Verlauf wird deshalb an einen gleichmäßig ausklingenden Schuss angeglichen. Das nimmt auch
    das Echo des Kugelfangs heraus, das sonst wie ein zweiter Schuss klingt.
    """
    y = ab_knall(*nah, dauer, tempo) + 0.55 * ab_knall(*fern, dauer, tempo * 0.94)
    y = filtere(y, 38, "high")
    y = y + 0.9 * filtere(y, 150, "low") + 0.3 * filtere(y, 3500, "high")
    y = glaette(ausblenden(y / np.abs(y).max(), 0.45), int(0.085 * RATE))
    huelle = np.maximum(uniform_filter1d(maximum_filter1d(np.abs(y).max(0), 500), 500), 0.0015)
    t = np.arange(y.shape[1]) / RATE
    soll = 10 ** (np.interp(t / dauer, (0, 0.004, 0.02, 0.05, 0.10, 0.20, 0.40, 1.0),
                            (0, 0, -3, -7, -12, -19, -30, -56)) / 20)
    staerke = np.where(t < 0.004, 1, np.minimum((soll / huelle) ** 0.9, 20))
    y = y * uniform_filter1d(staerke, 300)
    return np.tanh(3.2 * y / np.abs(y).max())


def schleife(datei: Path, von: float, dauer: float, spuren: int, blende: float = 2.0) -> np.ndarray:
    """Endlos abspielbar: Der Anfang liegt über dem Ende, so ist die Naht nicht zu hören."""
    y = filtere(lade(datei, spuren), 60, "high")
    a, n, b = int(von * RATE), int(dauer * RATE), int(blende * RATE)
    y = y[:, a:a + n + b].copy()
    k = np.linspace(0, np.pi / 2, b)
    y[:, :b] = y[:, :b] * np.sin(k) + y[:, n:n + b] * np.cos(k)
    return y[:, :n]


def lautheit(y: np.ndarray) -> float:
    y = sosfilt(butter(1, [250, 9000], "band", fs=RATE, output="sos"), y.mean(0))
    n = RATE * 8 // 100
    return 10 * np.log10(np.convolve(y ** 2, np.ones(n) / n).max())


def speichere(name: str, y: np.ndarray) -> None:
    y = np.atleast_2d(y)
    soll = next(wert for anfang, wert in LAUTHEIT.items() if name.startswith(anfang))
    y = y * min(10 ** ((soll - lautheit(y)) / 20), 0.89 / np.abs(y).max())
    if name in SCHLEIFEN:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", str(len(y)), "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "4", "-bitexact", str(ZIEL / f"{name}.ogg")],
                       input=y.T.astype("<f4").tobytes(), check=True)
        print(f"{name:22} {y.shape[1] / RATE:.2f} s  {lautheit(y):.0f} dB  Spitze {np.abs(y).max():.2f}")
        return
    with wave.open(str(ZIEL / f"{name}.wav"), "wb") as datei:
        datei.setnchannels(len(y))
        datei.setsampwidth(2)
        datei.setframerate(RATE)
        datei.writeframes((y.T * 32767).astype("<i2").tobytes())
    print(f"{name:22} {y.shape[1] / RATE:.2f} s  {lautheit(y):.0f} dB  Spitze {np.abs(y).max():.2f}")


def alle(o: Path) -> dict:
    """Name → Funktion, die den Klang baut"""
    def t(*a, **k):
        return teil(o, *a, **k)

    k: dict = {}
    # Magazinwechsel. AR-15: echte Waffe. P9: Glock 17.
    k["magazin_raus_gewehr"] = lambda: mische(t(263513, 0.15, 0.34))
    k["magazin_rein_gewehr"] = lambda: mische(t(263513, 2.80, 0.30))
    k["schlitten_gewehr"] = lambda: mische(t(263513, 4.20, 0.34))
    k["magazin_raus_pistole"] = lambda: mische(t(842729, 16.10, 0.45))
    k["magazin_rein_pistole"] = lambda: mische(t(842729, 23.30, 0.42), t(842729, 18.33, 0.12, -4, ab=0.13), druck=3.0)
    k["schlitten_pistole"] = lambda: mische(t(842731, 16.69, 0.32, einsatz=False), t(442560, 1.22, 0.26, -8, ab=0.02))
    k["leer"] = lambda: mische(t(842748, 0.0, 0.16, einsatz=False), t(725402, 0.0, 0.12, -8))
    k["waffe_ziehen"] = lambda: mische(t(725403, 1.75, 0.42), t(725403, 4.28, 0.30, -5, ab=0.1))
    # Einschläge
    beton = ((702860, 0.0, 1.15), (321478, 0.44, 0.85), (702860, 0.0, 0.9), (321478, 0.44, 1.1))
    for i, (nummer, von, tempo) in enumerate(beton, 1):
        k[f"beton_{i}"] = lambda n=nummer, v=von, p=tempo: mische(
            t(n, v, 0.30, tempo=p), t(789388, 0.24, 0.55, -4, tempo=0.8 + 0.3 * p, tief=250), druck=2.0)
    for i, von in enumerate((2.80, 5.30, 8.40, 29.12), 1):
        k[f"stahl_{i}"] = lambda v=von, i=i: mische(
            t(675951, v, 1.0, tief=150), t(784156, 0.0, 0.6, -5, tempo=0.62 + 0.06 * i, tief=300), druck=1.6)
    for i, von in enumerate((3.38, 13.86, 27.45, 6.38), 1):
        k[f"papier_{i}"] = lambda v=von: mische(t(855035, v, 0.16, tief=150), t(625306, 6.0, 0.06, -9, hoch=1500))
    for i, (von, dumpf) in enumerate(((0.90, 0.88), (2.55, 1.43), (4.12, 3.89)), 1):
        k[f"koerper_{i}"] = lambda v=von, d=dumpf: mische(t(344409, v, 0.22), t(625306, d - 0.03, 0.18, -2, hoch=900), druck=1.6)
    # Klappscheibe: Das Bild fällt 0,32 s und richtet sich in 0,5 s auf (karten/testhalle/ziel.gd), der Anschlag liegt am Ende
    k["klapp_faellt"] = lambda: mische(t(263513, 2.20, 0.25, -14, tempo=0.6), t(784156, 0.0, 0.5, 0, tempo=0.4, ab=0.32),
                                       t(675951, 8.40, 0.6, -3, tempo=0.6, ab=0.32), t(167917, 0.12, 0.35, -9, ab=0.34), druck=1.5)
    k["klapp_steht"] = lambda: mische(t(263513, 3.40, 0.3, -10, tempo=0.6), t(784156, 0.0, 0.35, 0, tempo=0.55, ab=0.44),
                                      t(263513, 4.20, 0.25, -5, tempo=0.7, ab=0.45))
    # Schritte in Stiefeln auf Beton: Körper aus der einen, Reibung der Sohle aus der anderen Aufnahme
    schritte = (1.66, 2.51, 3.36, 3.77, 5.03, 7.55, 9.19, 10.10)
    reibung = (0.38, 3.53, 4.62, 5.69, 0.38, 3.53, 4.62, 5.69)
    for i, (von, sohle) in enumerate(zip(schritte, reibung), 1):
        k[f"schritt_{i}"] = lambda v=von, s=sohle: mische(
            t(465299, v, 0.24, tief=60), t(456428, s, 0.16, -7, tief=500), druck=1.4)
    for i, von in enumerate((0.44, 1.97, 4.93), 1):
        k[f"landung_{i}"] = lambda v=von: mische(t(558477, v, 0.4, tief=45), t(465299, 5.03, 0.24, -4, tempo=0.8), druck=1.5)
    # Schüsse: mehrere echte Schüsse je Waffe, jede Fassung aus einem anderen Paar
    ar, ppq = o / "schuesse/AR-15", o / "schuesse/Walther PPQ"
    for i, (nah, fern, tempo) in enumerate(((0.70, 0.54, 1.0), (5.64, 3.91, 1.0), (0.70, 3.91, 0.97), (5.64, 0.54, 0.97)), 1):
        k[f"grenzer_{i}"] = lambda n=nah, f=fern, p=tempo: schuss((ar / "D_32P.wav", n), (ar / "D_24P.wav", f), 1.2, p)
    for i, (nah, fern) in enumerate(((1.40, 1.08), (6.44, 5.24), (10.66, 1.08)), 1):
        k[f"stechling_{i}"] = lambda n=nah, f=fern: schuss((ppq / "X_39P.wav", n), (ppq / "X_31P.wav", f), 0.95)
    # Lager: Feuer und Wald laufen endlos
    k["lagerfeuer"] = lambda: schleife(o / "freesound/813328.mp3", 1.0, 30.0, 1)
    k["waldnacht"] = lambda: schleife(o / "freesound/532301.mp3", 20.0, 60.0, 2, 4.0)
    k["portal"] = lambda: mische(t(877983, 0.0, 3.2, einsatz=False), t(880777, 0.0, 3.2, -4, tempo=0.9, einsatz=False))
    k["klick"] = lambda: mische(t(528561, 0.0, 0.2))
    return k


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    ZIEL.mkdir(parents=True, exist_ok=True)
    for name, baue in alle(Path(sys.argv[1])).items():
        if len(sys.argv) == 2 or any(name.startswith(a) for a in sys.argv[2:]):
            speichere(name, baue())
