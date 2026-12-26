#!/usr/bin/env python3
"""Holt die Klänge des alten Weltenwanderers ins Spiel → spiel/assets/klaenge/<name>.wav

Aufruf: python3 -I werkzeuge/alte_klaenge.py <Ordner des alten Repos> [Anfang des Namens …]   Braucht numpy, scipy und ffmpeg.
Aufnahmen (Schüsse, eigene Treffer) werden aus klaenge/*.mp3 umgewandelt und ohne die Stille am Anfang gespeichert.
Alles andere hat das alte Spiel mit WebAudio gerechnet. click(), beep() und schaden() rechnen genauso, Zahlen und
Rechenweg stehen dort in src/game/sound.js, schadenklang.js und schiessstand.js. Die Dateien enthalten die rohen
Lautstärken von dort, Regler und Entfernung rechnet kern/klang.gd.
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
from scipy.signal import lfilter

RATE = 44100
ZIEL = Path(__file__).resolve().parent.parent / "spiel/assets/klaenge"
# Kennung der Waffe → Name der Aufnahme (WEAPONS in src/game/weapons.js). Das Energiegewehr hat dort keine.
SCHUESSE = {
    "stechling": "pistol", "flintbuechse": "shotgun", "wespe": "smg", "grenzer": "rifle", "dreischlag": "battle",
    "donnerhahn": "revolver", "hornisse": "lmg", "falkenauge": "sniper", "doppelzorn": "doppel",
}
FASSUNGEN = 8
RADIUS_STAHL = 0.2

zufall = np.random.default_rng(3)


def zeit(dauer: float) -> np.ndarray:
    return np.arange(int(dauer * RATE)) / RATE


def huelle(t: np.ndarray, anstieg: float, dauer: float, laut: float) -> np.ndarray:
    """Sound.env: exponentiell von 0,0001 hinauf und wieder hinab"""
    tief = 0.0001
    y = np.where(t < anstieg, tief * (laut / tief) ** np.minimum(1, t / anstieg), laut * (tief / laut) ** ((t - anstieg) / (dauer - anstieg)))
    return np.where(t < dauer, y, 0)


def huelle_schaden(t: np.ndarray, anstieg: float, dauer: float, laut: float) -> np.ndarray:
    """huelle() aus schadenklang.js: klingt weicher aus"""
    y = np.where(t < anstieg, laut * t / anstieg, laut * 0.03 ** ((t - anstieg) / (dauer - anstieg)))
    return np.where(t < dauer, y, np.maximum(0, laut * 0.03 * (1 - (t - dauer) / 0.025)))


def filtere(x: np.ndarray, art: str, von: float, bis: float, guete: float, dauer: float) -> np.ndarray:
    """BiquadFilterNode. Gleitet die Frequenz, wird sie wie dort alle 128 Werte neu gesetzt."""
    y, rest, block = np.zeros_like(x), np.zeros(2), 128 if von != bis else len(x)
    for a in range(0, len(x), block):
        f = von * (bis / von) ** min(1, a / RATE / dauer)
        w = 2 * np.pi * f / RATE
        # Bandpass: Güte linear, Tief- und Hochpass: in dB
        alpha = np.sin(w) / (2 * (guete if art == "bandpass" else 10 ** (guete / 20)))
        c = np.cos(w)
        b = {"bandpass": (alpha, 0, -alpha), "lowpass": ((1 - c) / 2, 1 - c, (1 - c) / 2), "highpass": ((1 + c) / 2, -1 - c, (1 + c) / 2)}[art]
        y[a:a + block], rest = lfilter(b, (1 + alpha, -2 * c, 1 - alpha), x[a:a + block], zi=rest)
    return y


def welle(t: np.ndarray, form: str, von: float, bis: float, dauer: float) -> np.ndarray:
    """OscillatorNode mit gleitender Tonhöhe, Obertöne nur bis zur halben Abtastrate"""
    f = von * (bis / von) ** np.minimum(1, t / dauer)
    phase = 2 * np.pi * np.cumsum(f) / RATE
    if form == "sine":
        return np.sin(phase)
    n = np.arange(1, int(RATE / 2 / max(von, bis)) + 1)
    if form == "sawtooth":
        return sum(2 / np.pi * (-1) ** (k + 1) / k * np.sin(k * phase) for k in n)
    n = n[::2]
    if form == "square":
        return sum(4 / np.pi / k * np.sin(k * phase) for k in n)
    return sum(8 / np.pi ** 2 * (-1) ** ((k - 1) // 2) / k ** 2 * np.sin(k * phase) for k in n)


def click(f: float, dauer: float, laut: float, art: str = "bandpass", guete: float = 1.2, ab: float = 0) -> tuple[float, np.ndarray]:
    t = zeit(dauer + 0.05)
    return ab, filtere(zufall.uniform(-1, 1, len(t)), art, f, f, guete, dauer) * huelle(t, 0.002, dauer, laut)


def beep(f: float, dauer: float, form: str = "sine", laut: float = 0.2, gleiten: float = 1, ab: float = 0) -> tuple[float, np.ndarray]:
    t = zeit(dauer + 0.05)
    return ab, welle(t, form, f, f * gleiten, dauer) * huelle(t, 0.005, dauer, laut)


def schaden() -> list:
    """Schlag in den eigenen Körper, treffer() mit leben > 0 bei voller Stärke"""
    def rauschen(art: str, von: float, bis: float, guete: float, dauer: float, laut: float) -> tuple[float, np.ndarray]:
        t = zeit(dauer + 0.03)
        return 0, filtere(zufall.uniform(-1, 1, len(t)), art, von, bis, guete, dauer) * huelle_schaden(t, 0.002, dauer, laut)
    t = zeit(0.23)
    ton = welle(t, "sine", zufall.uniform(150, 175), 46, 0.2) * huelle_schaden(t, 0.003, 0.2, 0.75)
    return [(0, ton), rauschen("lowpass", 900, 160, 0.6, 0.13, 0.85), rauschen("bandpass", 2100, 1200, 0.8, 0.06, 0.5)]


def stahl(radius: float) -> list:
    """Stahlscheibe am Schießstand, je kleiner, desto höher"""
    f = 340 + 150 / radius
    return [beep(f, 0.9, "sine", 0.3, 0.995), beep(f * 2.76, 0.45, "sine", 0.14, 0.99), beep(f * 5.4, 0.12, "triangle", 0.1, 0.98)]


def mische(teile: list) -> np.ndarray:
    y = np.zeros(max(int(ab * RATE) + len(t) for ab, t in teile))
    for ab, t in teile:
        y[int(ab * RATE):int(ab * RATE) + len(t)] += t
    return y[None]


def aufnahme(datei: Path, schwelle: float) -> np.ndarray:
    """Wie ladeKlaenge() und lade(): MP3 beginnt mit etwas Stille, also ab dem Einsatz des Klangs"""
    spuren = int(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", str(datei)], capture_output=True, check=True).stdout)
    roh = subprocess.run(["ffmpeg", "-v", "error", "-i", str(datei), "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    y = np.frombuffer(roh, "<f4").reshape(-1, spuren).T
    laut = np.abs(y[0])
    return y[:, max(0, int(np.argmax(laut >= schwelle * laut.max())) - RATE // 1000):]


def alle(alt: Path) -> dict:
    """Name → Funktion, die den Klang baut"""
    k: dict = {}
    for kennung, art in SCHUESSE.items():
        for datei in sorted((alt / "klaenge").glob(f"{art}_*.mp3")):
            k[f"{kennung}_{datei.stem.split('_')[1]}"] = lambda d=datei: aufnahme(d, 0.05)
    for name in ("leben_1", "leben_2", "leben_3", "kopf", "kill"):
        k[f"treffer_{name}"] = lambda n=name: aufnahme(alt / f"klaenge/treffer_{n}.mp3", 0.08)
    for i in range(1, FASSUNGEN + 1):
        # Eigener Schritt im Lauf, Gehen und Ducken sind dort 0,6 und 0,3 davon
        k[f"schritt_{i}"] = lambda: mische([click(zufall.uniform(150, 200), 0.08, 0.1, "lowpass", 0.7), click(zufall.uniform(1100, 1500), 0.035, 0.04)])
        # Schritt eines anderen Spielers, die Lautstärke schwankt um 15 %
        def fremd() -> np.ndarray:
            v = 0.32 * zufall.uniform(0.85, 1.15)
            return mische([click(zufall.uniform(140, 200), 0.09, v, "lowpass", 0.7), click(zufall.uniform(900, 1400), 0.04, v * 0.45, "bandpass", 1.5, 0.01)])
        k[f"schritt_fremd_{i}"] = fremd
    k["landung"] = lambda: mische([beep(84, 0.09, "sine", 0.09, 0.55)])
    for i in range(1, 4):
        k[f"schaden_{i}"] = lambda: mische(schaden())
    k["stahl"] = lambda: mische(stahl(RADIUS_STAHL))
    k["klapp_treffer"] = lambda: mische([click(900, 0.05, 0.35, "bandpass", 1.5)])
    k["klapp_faellt"] = lambda: mische([click(260, 0.14, 0.5, "bandpass", 0.9)])
    k["klapp_steht"] = lambda: mische([click(380, 0.14, 0.5, "bandpass", 0.9)])
    return k


def speichere(name: str, y: np.ndarray) -> None:
    y = np.clip(y, -1, 1)
    with wave.open(str(ZIEL / f"{name}.wav"), "wb") as datei:
        datei.setnchannels(len(y))
        datei.setsampwidth(2)
        datei.setframerate(RATE)
        datei.writeframes((y.T * 32767).astype("<i2").tobytes())
    print(f"{name:20} {y.shape[1] / RATE:.2f} s  Spitze {np.abs(y).max():.2f}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for name, baue in alle(Path(sys.argv[1])).items():
        if len(sys.argv) == 2 or name.startswith(tuple(sys.argv[2:])):
            speichere(name, baue())
