#!/usr/bin/env python3
"""Baut die Windows-Exe samt version.json.

Aufruf: python3 werkzeuge/bauen.py 0.1.7 bau/
Braucht Godot im Pfad (oder GODOT=...) und die passenden Exportvorlagen.
"""
import hashlib
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

import neuigkeiten

PROJEKT = Path(__file__).resolve().parent.parent / "spiel"
NEUIGKEITEN = PROJEKT / "neuigkeiten.md"  # nur während des Baus da
EXE = "Weltenwanderer.exe"
MINDESTGROESSE = 50_000_000  # Die leere Exportvorlage ist schon größer.


def baue(version: str, ziel: Path) -> None:
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        sys.exit(f"Ungültige Version: {version}")
    ziel.mkdir(parents=True, exist_ok=True)
    exe = ziel.resolve() / EXE
    exe.unlink(missing_ok=True)
    godot = os.environ.get("GODOT", "godot")

    einstellungen = PROJEKT / "project.godot"
    vorher = einstellungen.read_bytes()
    text, treffer = re.subn(
        r'(?m)^config/version=.*$', f'config/version="{version}"', vorher.decode("utf-8")
    )
    if treffer != 1:
        sys.exit("config/version fehlt in project.godot")
    fund = neuigkeiten.releases()
    if fund is None:
        print("::warning::GitHub ist nicht zu erreichen, die Neuigkeiten im Menü zeigen keine Versionen.")
    try:
        NEUIGKEITEN.write_text(neuigkeiten.mit_versionen(version, fund, datetime.now(timezone.utc)), encoding="utf-8")
        einstellungen.write_bytes(text.encode("utf-8"))
        lauf = subprocess.run(
            [godot, "--headless", "--path", str(PROJEKT), "--export-release", "Windows", str(exe)],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8",
        )
    finally:
        einstellungen.write_bytes(vorher)
        NEUIGKEITEN.unlink(missing_ok=True)

    # Godot meldet manche Exportfehler nur im Text und endet trotzdem mit Code 0.
    fehler = [z for z in lauf.stdout.splitlines() if re.match(r"\s*(SCRIPT )?ERROR:", z)]
    if lauf.returncode or fehler or not exe.is_file() or exe.stat().st_size < MINDESTGROESSE:
        sys.exit(f"Export gescheitert (Code {lauf.returncode}):\n{lauf.stdout}")

    with exe.open("rb") as datei:
        sha256 = hashlib.file_digest(datei, "sha256").hexdigest()
    angaben = {"version": version, "groesse": exe.stat().st_size, "sha256": sha256}
    (ziel / "version.json").write_text(json.dumps(angaben, indent=2) + "\n", encoding="utf-8")
    print(f"{exe}: {angaben}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    baue(sys.argv[1], Path(sys.argv[2]))
