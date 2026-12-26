#!/usr/bin/env python3
"""Gibt den obersten Abschnitt aus NEUIGKEITEN.md aus. Er wird zum Text des Releases.

bauen.py holt sich hier außerdem alle Abschnitte mit Version und Uhrzeit für das Hauptmenü.
"""
import json
import re
import subprocess
import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

ORDNER = Path(__file__).resolve().parent.parent
DATEI = ORDNER / "NEUIGKEITEN.md"
BERLIN = ZoneInfo("Europe/Berlin")


def abschnitte() -> list[str]:
    teile = re.split(r"(?m)^## ", DATEI.read_text(encoding="utf-8"))[1:]
    if not teile or "\n- " not in teile[0]:
        sys.exit("In NEUIGKEITEN.md fehlt oben ein Abschnitt mit Überschrift und Punkten.")
    return teile


def releases() -> dict[str, tuple[str, datetime]] | None:
    """Überschrift -> Version und Zeitpunkt aller Releases. None, wenn GitHub nicht zu erreichen ist."""
    fund = {}
    for seite in range(1, 1000):
        try:
            lauf = subprocess.run(
                ["gh", "api", f"repos/{{owner}}/{{repo}}/releases?per_page=100&page={seite}"],
                cwd=ORDNER, capture_output=True, text=True, encoding="utf-8", check=True,
            )
        except (OSError, subprocess.CalledProcessError):
            return None
        liste = json.loads(lauf.stdout)
        for r in liste:
            if not r["draft"]:
                kopf = (r["body"] or "").split("\n")[0].removeprefix("### ").strip()
                fund[kopf] = (r["tag_name"].removeprefix("v"), datetime.fromisoformat(r["published_at"]))
        if len(liste) < 100:
            return fund
    return fund


def mit_versionen(version: str, fund: dict[str, tuple[str, datetime]] | None, jetzt: datetime) -> str:
    """Alle Abschnitte, jeder mit Version und Uhrzeit. Ein Abschnitt ohne eigenes Release kam mit dem nächsten darüber."""
    stand, aus = (version, jetzt), []
    for teil in abschnitte():
        kopf, rest = teil.split("\n", 1)
        if fund is not None:
            stand = fund.get(kopf.strip(), stand)
            zeit = stand[1].astimezone(BERLIN).strftime("%d.%m.%Y %H:%M")
            kopf += f"\n<!-- Version: {stand[0]} · Zeit: {zeit} -->"
        aus.append(f"## {kopf}\n{rest}")
    return "".join(aus)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    print("### " + abschnitte()[0].strip())
