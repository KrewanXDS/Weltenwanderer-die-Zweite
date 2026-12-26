// Liest eine Karte aus dem alten Weltenwanderer (DerSigi/weltenwanderer-spiel, MIT) aus: Formen, Farben, Kollision, Gelände,
// Türen, Startplätze und gemalte Bilder. Daraus baut modelle/skripte/calvarienberg.py die Karte für Godot.
//
// Aufruf:  node werkzeuge/alte_karte/auslesen.mjs <altes Repo mit npm install> calvarienberg <Zielordner>
// Läuft in Chromium (Playwright), weil das alte Spiel seine Bilder auf Zeichenflächen malt. Am alten Repo ändert sich nichts.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const [alt, karte, ziel] = [path.resolve(process.argv[2]), process.argv[3], path.resolve(process.argv[4])];
const von = createRequire(path.join(alt, 'package.json'));
const esbuild = von('esbuild');
const { chromium } = createRequire(import.meta.url)('playwright');

// Kleine Zusätze beim Bündeln: Jedes Netz merkt sich Oberfläche, Bauteile und Materialwerte.
const ZUSATZ = {
  'src/buildings/baukasten.js': [
    ['const b = mesh(geo, ctx.toon(0xffffff, { vertexColors: true, ...STOFFE[art] }));',
      'const b = mesh(geo, ctx.toon(0xffffff, { vertexColors: true, ...STOFFE[art] })); b.userData.art = art; b.userData.stoff = STOFFE[art]; b.userData.teile = l.map(e => e[0].length / 3);'],
  ],
  'src/world/materials.js': [['cache.set(key, m);', 'm.userData.werte = { color, ...opts }; cache.set(key, m);']],
  'src/nature/laub.js': [['cache.set(art, m); return m;', 'm.userData.laubart = art; cache.set(art, m); return m;']],
};
const quelltext = {
  name: 'zusatz',
  setup(bau) {
    bau.onLoad({ filter: /\.js$/ }, (a) => {
      const l = ZUSATZ[path.relative(alt, a.path)];
      if (!l) return undefined;
      let text = fs.readFileSync(a.path, 'utf8');
      for (const [suche, neu] of l) {
        if (!text.includes(suche)) throw new Error(`${a.path}: Stelle nicht gefunden, hat sich das alte Repo geändert?`);
        text = text.replace(suche, () => neu);
      }
      return { contents: text, loader: 'js', resolveDir: path.dirname(a.path) };
    });
  },
};
const einstieg = fs.readFileSync(new URL('./im_browser.js', import.meta.url), 'utf8');
const bund = await esbuild.build({
  stdin: { contents: einstieg, resolveDir: path.join(alt, 'src'), loader: 'js' },
  bundle: true, write: false, format: 'iife', plugins: [quelltext],
  loader: { '.webp': 'dataurl', '.mp3': 'dataurl', '.opus': 'dataurl' },
});

fs.mkdirSync(ziel, { recursive: true });
const browser = await chromium.launch();
const seite = await browser.newPage();
seite.on('console', (m) => console.log(m.text()));
seite.on('pageerror', (e) => { console.error(e); process.exitCode = 1; });
await seite.exposeFunction('schreibe', (name, b64) => fs.writeFileSync(path.join(ziel, name), Buffer.from(b64, 'base64')));
await seite.setContent('<!doctype html><title>auslesen</title>');
await seite.addScriptTag({ content: bund.outputFiles[0].text });
if (process.argv[5] !== 'nur-himmel') await seite.evaluate((id) => window.lies(id), karte);
await seite.evaluate((id) => window.liesHimmel(id, 4096), karte);
await browser.close();
