#!/usr/bin/env python3
"""Gibt den obersten Abschnitt aus NEUIGKEITEN.md aus. Er wird zum Text des Releases."""
import re
import sys
from pathlib import Path

DATEI = Path(__file__).resolve().parent.parent / "NEUIGKEITEN.md"

abschnitte = re.split(r"(?m)^## ", DATEI.read_text(encoding="utf-8"))
if len(abschnitte) < 2 or "\n- " not in abschnitte[1]:
    sys.exit("In NEUIGKEITEN.md fehlt oben ein Abschnitt mit Überschrift und Punkten.")
sys.stdout.reconfigure(encoding="utf-8")
print("### " + abschnitte[1].strip())
