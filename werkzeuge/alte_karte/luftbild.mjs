// Zeichnet das Luftbild einer Karte für die Minikarte mit dem Code des alten Weltenwanderers (src/game/kartenbild.js, MIT).
// Norden ist oben, das Bild zeigt die ganze Welt der Karte. Die Kantenlänge in Metern steht am Ende in der Ausgabe und
// gehört als luftbild_breite in die Szene der Karte.
//
// Aufruf:  node werkzeuge/alte_karte/luftbild.mjs <altes Repo mit npm install> calvarienberg spiel/karten/calvarienberg/luftbild.webp
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const [alt, karte, ziel] = [path.resolve(process.argv[2]), process.argv[3], path.resolve(process.argv[4])];
const esbuild = createRequire(path.join(alt, 'package.json'))('esbuild');
const { chromium } = createRequire(import.meta.url)('playwright');

const einstieg = `
import * as THREE from 'three';
import { buildWorld } from './world/world.js';
import { WORLD_SIZE } from './world/terrain.js';
import { grundrisse, kartenBild } from './game/kartenbild.js';
window.zeichne = (id) => {
  const welt = buildWorld(new THREE.Scene(), { map: id });
  return { breite: WORLD_SIZE, bild: kartenBild(welt.terrain, grundrisse(welt.colliders, welt.grundrisse)).toDataURL('image/webp', 0.85), namen: welt.POIS.map((p) => [p.name, p.x, p.z]) };
};`;
const bund = await esbuild.build({
  stdin: { contents: einstieg, resolveDir: path.join(alt, 'src'), loader: 'js' },
  bundle: true, write: false, format: 'iife',
  loader: { '.webp': 'dataurl', '.mp3': 'dataurl', '.opus': 'dataurl' },
});
const browser = await chromium.launch();
const seite = await browser.newPage();
seite.on('pageerror', (e) => { console.error(e); process.exitCode = 1; });
await seite.setContent('<!doctype html><title>luftbild</title>');
await seite.addScriptTag({ content: bund.outputFiles[0].text });
const { breite, bild, namen } = await seite.evaluate((id) => window.zeichne(id), karte);
await browser.close();
fs.writeFileSync(ziel, Buffer.from(bild.split(',')[1], 'base64'));
console.log(`${ziel}: ${breite} m breit, Orte: ${JSON.stringify(namen)}`);
