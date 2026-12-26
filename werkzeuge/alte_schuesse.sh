#!/bin/sh
# Übernimmt Schüsse aus dem alten Weltenwanderer. MP3 beginnt mit etwas Stille, WAV knallt sofort.
# Aufruf: sh werkzeuge/alte_schuesse.sh <Ordner klaenge des alten Spiels>
set -e
ziel="$(dirname "$0")/../spiel/assets/klaenge"
for paar in smg:wespe shotgun:flintbuechse revolver:donnerhahn doppel:doppelzorn battle:dreischlag lmg:hornisse sniper:falkenauge; do
	for datei in "$1/${paar%%:*}"_[0-9].mp3; do
		nummer="${datei##*_}"
		ffmpeg -v error -y -i "$datei" -c:a pcm_s16le -map_metadata -1 -fflags +bitexact "$ziel/${paar##*:}_${nummer%.mp3}.wav"
	done
done
