#!/usr/bin/env python3
"""Testet das Selbst-Update mit echten Exe-Dateien von Version A auf Version B.

Nur unter Windows. Ein lokaler Webserver spielt GitHub, samt Umleitung.

Aufruf: python werkzeuge/test_update.py bau/a bau/b
        python werkzeuge/test_update.py bau/a bau/b --echt

Mit --echt aktualisiert sich A über das neueste Release auf GitHub, das B sein muss.
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

EXE = "Weltenwanderer.exe"
SZENE = "Hauptmenue"


class GitHub(BaseHTTPRequestHandler):
    """Liefert version.json und die Exe unter denselben Pfaden wie GitHub-Releases."""

    angaben: dict = {}
    exe: Path
    kappen = False  # bricht den Download nach der Hälfte ab
    abrufe: list = []

    def do_GET(self):
        type(self).abrufe.append(self.path)
        if self.path == "/latest/download/version.json":
            self._antworte(json.dumps(self.angaben).encode())
        elif self.path == f"/download/v{self.angaben['version']}/{EXE}":
            self.send_response(302)
            self.send_header("Location", f"http://127.0.0.1:{self.server.server_port}/ablage")
            self.send_header("Content-Length", "0")
            self.end_headers()
        elif self.path == "/ablage":
            self._antworte(self.exe.read_bytes(), self.kappen)
        else:
            self.send_error(404)

    def _antworte(self, inhalt: bytes, kappen: bool = False):
        self.send_response(200)
        self.send_header("Content-Length", str(len(inhalt)))
        self.end_headers()
        self.wfile.write(inhalt[: len(inhalt) // 2] if kappen else inhalt)
        if kappen:
            self.close_connection = True

    def log_message(self, *_):
        pass


def sha256(pfad: Path) -> str:
    return hashlib.sha256(pfad.read_bytes()).hexdigest()


def fall(name, start: Path, danach: Path, bericht: str, quelle: str | None, geladen=None):
    """Startet das Spiel in einem frischen Ordner und prüft, was am Ende auf der Karte steht.

    `start` und `danach` sind Bauordner mit Exe und version.json, `bericht` ist das Ergebnis der
    Update-Suche, wie es das Spiel selbst meldet.
    """
    GitHub.abrufe = []
    # Leerzeichen und Umlaut im Pfad, wie bei echten Benutzernamen.
    ordner = Path(tempfile.mkdtemp(prefix="Weltenwanderer Prüfung "))
    try:
        exe = ordner / EXE
        shutil.copy(start / EXE, exe)
        protokoll = ordner / "protokoll.txt"
        befehl = [str(exe), "--headless", "--", f"--startprotokoll={protokoll}"]
        if quelle:
            befehl.append(f"--update-quelle={quelle}")
        beginn = time.monotonic()
        code = subprocess.run(befehl, timeout=240).returncode
        # Nach einem Update endet A zuerst, B räumt danach noch auf.
        ende = time.monotonic() + 20
        while True:
            reste = sorted(p.name for p in ordner.iterdir() if p.name.startswith(EXE + "."))
            if (protokoll.exists() and not reste) or time.monotonic() > ende:
                break
            time.sleep(0.2)
        ist = protokoll.read_text(encoding="utf-8") if protokoll.exists() else "nichts"
        soll = f"{version(danach)}|{SZENE}|{bericht}"
        probleme = []
        if ist != soll:
            probleme.append(f"gestartet: {ist}\n        erwartet:  {soll}")
        if sha256(exe) != sha256(danach / EXE):
            probleme.append("im Ordner liegt die falsche Exe")
        if reste:
            probleme.append(f"Reste: {reste}")
        if code != 0:
            probleme.append(f"Exit-Code {code}")
        if geladen is not None and ("/ablage" in GitHub.abrufe) != geladen:
            probleme.append(f"Abrufe: {GitHub.abrufe}")
        dauer = time.monotonic() - beginn
        print(f"{'FEHLER' if probleme else 'ok    '}  {name} ({dauer:.1f} s)", flush=True)
        for problem in probleme:
            print("        " + problem, flush=True)
        return not probleme
    finally:
        shutil.rmtree(ordner, ignore_errors=True)


def version(ordner: Path) -> str:
    return json.loads((ordner / "version.json").read_text(encoding="utf-8"))["version"]


def pruefe_lokal(a: Path, b: Path) -> list[bool]:
    server = ThreadingHTTPServer(("127.0.0.1", 0), GitHub)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    quelle = f"http://127.0.0.1:{server.server_port}"
    angaben_b = json.loads((b / "version.json").read_text(encoding="utf-8"))

    GitHub.exe, GitHub.angaben = b / EXE, angaben_b
    gut = [
        fall("Update von A auf B", a, b, "ohne Suche", quelle, geladen=True),
        fall("B ist aktuell und lädt nichts", b, b, "AKTUELL", quelle, geladen=False),
        fall("Server nicht erreichbar: A startet", a, a, "OFFLINE", "http://127.0.0.1:9"),
        fall("Kein Internet: A startet", a, a, "OFFLINE", "https://gibt-es-nicht.invalid"),
        # Zeigt, dass Verschlüsselung und Umleitung bei GitHub klappen. Die Datei gibt es dort nicht.
        fall("Verbindung zu GitHub", a, a, "FEHLER Der Update-Server meldet Fehler 404.",
             "https://github.com/godotengine/godot/releases"),
    ]
    GitHub.angaben = {**angaben_b, "sha256": "0" * 64}
    gut.append(fall("Falsche Prüfsumme: A bleibt", a, a,
                    "FEHLER Die Prüfsumme des Updates stimmt nicht.", quelle, geladen=True))
    GitHub.angaben, GitHub.kappen = angaben_b, True
    gut.append(fall("Abgebrochener Download: A bleibt", a, a,
                    "FEHLER Der Download wurde unterbrochen.", quelle, geladen=True))
    GitHub.kappen = False

    with tempfile.TemporaryDirectory() as ordner:
        # Richtige Prüfsumme, aber die Datei startet nicht oder endet sofort mit einem Fehler.
        unfug = Path(ordner) / "unfug.exe"
        unfug.write_bytes(b"keine Exe" * 1000)
        absturz = Path(os.environ["SystemRoot"]) / "System32" / "where.exe"
        for name, exe, nummer in [("startet nicht", unfug, "998.0.0"),
                                  ("stürzt sofort ab", absturz, "999.0.0")]:
            GitHub.exe = exe
            GitHub.angaben = {
                "version": nummer, "groesse": exe.stat().st_size, "sha256": sha256(exe)
            }
            gut.append(fall(f"Neue Version {name}: zurück zu A", a, a,
                            f"FEHLER Version {nummer} startet nicht, die vorherige läuft weiter.",
                            quelle, geladen=True))
            gut.append(fall("Sie wird nicht erneut geladen", a, a, "AKTUELL", quelle, geladen=False))
    server.shutdown()
    return gut


def main() -> int:
    a, b = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
    print(f"Version A = {version(a)}, Version B = {version(b)}", flush=True)
    if "--echt" in sys.argv:
        gut = [fall("Update von A auf B über GitHub", a, b, "ohne Suche", None)]
    else:
        gut = pruefe_lokal(a, b)
    print(f"{len(gut)} Fälle, {gut.count(False)} gescheitert")
    return 0 if all(gut) else 1


if __name__ == "__main__":
    if len(sys.argv) < 3 or os.name != "nt":
        sys.exit(__doc__)
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())
