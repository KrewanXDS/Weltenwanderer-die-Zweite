// Wird von auslesen.mjs mit dem Quelltext des alten Spiels gebündelt. Pfade gelten ab dessen Ordner src/.
import * as THREE from 'three';
import { buildWorld } from './world/world.js';
import { extraMap, WORLD_SIZE } from './world/terrain.js';
import { toon, palette, mesh } from './world/materials.js';
import { makeRng } from './world/noise.js';
import { BLATT, baueBlatt } from './buildings/beweglich.js';
import { sonnenRichtung, stimmung } from './render/stimmung.js';
import { createHimmel } from './render/himmel.js';

const felder = []; // alle Zahlenfelder hintereinander, im Verzeichnis stehen nur Anfang und Länge
let stelle = 0;
function lege(feld) {
  const a = new Uint8Array(feld.buffer, feld.byteOffset, feld.byteLength);
  const eintrag = { typ: feld.constructor.name, ab: stelle, zahl: feld.length };
  felder.push(a); stelle += a.length;
  const rest = (8 - stelle % 8) % 8;
  if (rest) { felder.push(new Uint8Array(rest)); stelle += rest; }
  return eintrag;
}
const b64 = (bytes) => { let s = ''; for (let i = 0; i < bytes.length; i += 32768) s += String.fromCharCode(...bytes.subarray(i, i + 32768)); return btoa(s); };

const bilder = new Map();
function bild(karte) {
  const c = karte?.image;
  if (!(c instanceof HTMLCanvasElement)) return undefined;
  if (!bilder.has(c)) { const name = `bild_${bilder.size}`; bilder.set(c, name); window.schreibe(name + '.jpg', c.toDataURL('image/jpeg', 0.92).split(',')[1]); }
  return bilder.get(c);
}
const zahl = (w) => (w?.isColor ? w.getHex() : w);
function netz(o, grundlage) {
  let g = o.geometry; const m = o.material, d = o.userData;
  const lage = grundlage ? new THREE.Matrix4().copy(grundlage).invert().multiply(o.matrixWorld) : o.matrixWorld;
  g = g.index ? g.toNonIndexed() : g.clone();
  if (!lage.equals(new THREE.Matrix4())) g.applyMatrix4(lage);
  const e = { art: d.art, stoff: d.stoff, teile: d.teile && lege(new Uint32Array(d.teile)), laub: m.userData.laubart, bild: bild(m.map), farbe: m.color.getHex(), rauheit: m.roughness, metall: m.metalness, seiten: m.side,
    werte: m.userData.werte && Object.fromEntries(Object.entries(m.userData.werte).map(([k, v]) => [k, zahl(v)])), optik: !!d.optik };
  for (const [name, a] of Object.entries(g.attributes)) {
    const f = new Float32Array(a.count * a.itemSize); // normierte Bytes zurück in Zahlen
    for (let i = 0; i < a.count; i++) for (let k = 0; k < a.itemSize; k++) f[i * a.itemSize + k] = a.getComponent(i, k);
    e[name] = { ...lege(f), je: a.itemSize };
  }
  return e;
}
const netze = (gruppe) => { const l = []; gruppe.updateMatrixWorld(true); gruppe.traverse((o) => { if (o.isMesh && o.visible && !o.userData.kollision) l.push(netz(o)); }); return l; };

window.lies = async (id) => {
  const szene = new THREE.Scene(), welt = buildWorld(szene, { map: id }), plan = extraMap(), I = welt.instanz;
  const ctx = (saat) => ({ THREE, toon, palette, mesh, rng: makeRng(saat), saat, nurKollision: false });
  const typen = {};
  for (const [name, t] of I.typen) {
    const k = t.kol;
    typen[name] = {
      stufen: (t.daten.masse ? [0] : [0, 1, 2]).map((stufe) => netze(I.bauer[name]({ ...ctx(7), stufe }))),
      kollision: k && { pos: lege(k.geo.attributes.position.array), teile: k.teile, glas: k.glas && lege(k.glas.geo.attributes.position.array) },
      daten: JSON.parse(JSON.stringify({ masse: t.daten.masse, beute: t.daten.beute, treppen: t.daten.treppen, durch: t.daten.durch, etagen: t.daten.etagen })),
    };
  }
  // Büsche, Bäume und Steine außerhalb des Plans stehen als Instanzen direkt in der Szene
  const bewuchs = [];
  szene.traverse((o) => { if (o.isInstancedMesh && !o.name && o.instanceMatrix.count && (o.material.userData.laubart || o.material.userData.werte)) bewuchs.push({ ...netz(o), lagen: lege(new Float32Array(o.instanceMatrix.array)) }); });
  const g = welt.terrain.geometry.attributes, n = Math.round(Math.sqrt(g.position.count)), hoehe = new Float32Array(n * n);
  for (let i = 0; i < hoehe.length; i++) hoehe[i] = g.position.getY(i);
  const s = stimmung(id);
  const verzeichnis = {
    karte: id, groesse: WORLD_SIZE, typen, bewuchs,
    objekte: welt.instanzen.map((o) => ({ typ: o.typ.id, x: o.x, y: o.y, z: o.z, rot: o.rot })),
    gelaende: { n, hoehe: lege(hoehe), farbe: lege(new Float32Array(g.color.array)), boden: lege(new Float32Array(g.boden.array)) },
    tueren: welt.tueren.map((t) => ({ x: t.x, y: t.y, z: t.z, ry: t.ry, b: t.b, h: t.h, fluegel: t.fluegel, blatt: t.blatt || t.art })),
    blaetter: Object.fromEntries([...new Set(welt.tueren.map((t) => t.blatt || t.art))].map((a) => [a, { mass: BLATT[a], netze: netze(baueBlatt(ctx(7), a)) }])),
    arena: plan.arena, pois: plan.pois, stimmung: s, sonne: sonnenRichtung(s.sonne),
  };
  const alles = new Uint8Array(stelle); let o = 0; for (const f of felder) { alles.set(f, o); o += f.length; }
  for (let i = 0, k = 0; i < alles.length; i += 3 << 22, k++) await window.schreibe(`felder_${String(k).padStart(2, '0')}.bin`, b64(alles.subarray(i, i + (3 << 22))));
  await window.schreibe('verzeichnis.json', b64(new TextEncoder().encode(JSON.stringify(verzeichnis))));
  console.log(`${id}: ${Object.keys(typen).length} Typen, ${verzeichnis.objekte.length} Objekte, ${verzeichnis.tueren.length} Türen, ${bilder.size} Bilder, ${(stelle / 1e6).toFixed(1)} MB`);
};

/** Himmel der Karte mit Wolken und Hügeln als Rundbild (x = Himmelsrichtung, y = Wurzel der Höhe über dem Horizont, oben = Zenit).
 *  Gespeichert ist die Wurzel aus Helligkeit / 4, so passt der helle Bereich in 8 Bit. */
window.liesHimmel = async (id, breite) => {
  const r = new THREE.WebGLRenderer({ preserveDrawingBuffer: true }), h = createHimmel();
  r.toneMapping = THREE.NoToneMapping; r.outputColorSpace = THREE.LinearSRGBColorSpace; r.setSize(breite, breite / 4, false);
  h.setze(stimmung(id)); h.malen(r, breite);
  const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({ uniforms: { t: h.material.uniforms.tRund }, depthTest: false,
    vertexShader: 'varying vec2 u; void main(){ u=uv; gl_Position=vec4(position.xy,0.0,1.0); }', fragmentShader: 'varying vec2 u; uniform sampler2D t; void main(){ gl_FragColor=vec4(sqrt(clamp(texture2D(t,u).rgb/4.0,0.0,1.0)),1.0); }' }));
  quad.frustumCulled = false; r.render(quad, new THREE.Camera());
  await window.schreibe('himmel.png', r.domElement.toDataURL('image/png').split(',')[1]);
};
