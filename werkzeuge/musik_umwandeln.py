#!/usr/bin/env python3
"""Wandelt die Musik aus dem alten Weltenwanderer um → spiel/assets/musik/<name>.ogg

Aufruf: python3 -I werkzeuge/musik_umwandeln.py <Ordner klaenge/musik aus dem alten Repo>
Godot spielt kein Opus. Die Menümusik hat dort vorn und hinten 0,1 s Überhang, ohne ihn läuft sie nahtlos im Kreis.
"""
import subprocess
import sys
from pathlib import Path

RATE = 48000
RAND = int(0.1 * RATE)
STUECKE = ("titel", "menue", "portal", "finale", "sieg", "niederlage", "welt_calvarienberg")
ZIEL = Path(__file__).resolve().parent.parent / "spiel/assets/musik"


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    ZIEL.mkdir(parents=True, exist_ok=True)
    for name in STUECKE:
        roh = subprocess.run(
            ["ffmpeg", "-v", "error", "-i", str(Path(sys.argv[1]) / f"{name}.opus"), "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"],
            capture_output=True, check=True).stdout
        if name == "menue":
            roh = roh[RAND * 8:-RAND * 8]
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-",
             "-c:a", "libvorbis", "-q:a", "7", "-bitexact", str(ZIEL / f"{name}.ogg")], input=roh, check=True)
        print(f"{name:12} {len(roh) / 8 / RATE:.2f} s")


if __name__ == "__main__":
    main()
