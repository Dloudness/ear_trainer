// Joins VCTK sentences (CC BY 4.0) into one continuous take per person, with
// a pause between sentences, so the generators can treat them like any other
// recording. Only gain, a 50 Hz high pass and the pauses are added.
//   node tools/build_vctk_voices.mjs <folder with p294/, p318/, ... flac+txt>
import { spawnSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
const src = process.argv[2], out = 'audio_masters/recordings/', SR = 48000, GAP = 0.6;
const voices = [
  ['voz_en_mujer1_vctk', 'p294', 'mujer, 33 años, San Francisco (EE. UU.)', [6, 7, 8, 9, 10, 11]],
  ['voz_en_mujer2_vctk', 'p318', 'mujer, 32 años, Napa (EE. UU.)', [12, 13, 15, 16]],
  ['voz_en_hombre1_vctk', 'p345', 'hombre, 22 años, Florida (EE. UU.)', [1, 2, 3, 4, 5]],
  ['voz_en_hombre2_vctk', 'p374', 'hombre, 28 años, Australia', [17, 18, 19, 20, 24]],
];
// The files keep up to a second of silence at each end: leave 0.12 s.
const trim = (x) => {
  const F = 480, e = Array.from({ length: Math.floor(x.length / F) }, (_, k) => { let v = 0; for (let j = 0; j < F; j++) v += x[k * F + j] ** 2; return Math.sqrt(v / F); });
  const limit = Math.max(...e) * 0.012, pad = 12;
  return x.subarray(Math.max(0, e.findIndex((v) => v > limit) - pad) * F, Math.min(e.length, e.findLastIndex((v) => v > limit) + pad) * F);
};
let seed = 11; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const clock = (s) => `[${s.toFixed(1).replace('.', ',')}]`;
let notes = '';
for (const [name, id, who, sentences] of voices) {
  const parts = sentences.map((n) => {
    const base = `${src}/${id}/${id}_${String(n).padStart(3, '0')}`;
    const r = spawnSync('ffmpeg', ['-v', 'error', '-i', `${base}_mic2.flac`, '-af', 'highpass=f=50:p=2', '-ac', '1', '-ar', SR, '-f', 'f32le', '-'], { maxBuffer: 1 << 28 }).stdout;
    if (!r?.length) throw new Error(`Falta ${base}`);
    const all = new Float32Array(r.buffer.slice(r.byteOffset, r.byteOffset + r.length));
    return { all, x: trim(all), text: readFileSync(`${base}.txt`, 'utf8').trim().replace(' ,', ',') };
  });
  // Room noise for the pauses, from the quietest 80 ms windows of the same
  // person, overlapped in random order: a digital silence would be heard.
  const W = 3840, quiet = [];
  for (const p of parts) for (let i = 0; i + W < p.all.length; i += W / 2) { let e = 0; for (let j = 0; j < W; j++) e += p.all[i + j] ** 2; quiet.push([e, p.all.subarray(i, i + W)]); }
  quiet.sort((a, b) => a[0] - b[0]); const pool = quiet.slice(0, 12).map((q) => q[1]);
  const fade = Math.round(0.03 * SR), gap = Math.round(GAP * SR), total = parts.reduce((s, p) => s + p.x.length, 0) + gap * (parts.length + 1);
  const y = new Float32Array(total); const cues = []; let o = 0;
  const noise = (at, len) => { const b = new Float32Array(len + W); for (let i = 0; i < len; i += W / 2) { const q = pool[Math.floor(rnd() * pool.length)]; for (let j = 0; j < W && i + j < b.length; j++) b[i + j] += q[j] * Math.sin((Math.PI * (j + 0.5)) / W); }
    for (let i = 0; i < len; i++) if (at + i >= 0 && at + i < total) y[at + i] += b[i] * Math.min(1, i / fade, (len - i) / fade); };
  noise(0, gap + fade); o = gap;
  for (const p of parts) { cues.push(o / SR); for (let i = 0; i < p.x.length; i++) y[o + i] += p.x[i] * Math.min(1, i / fade, (p.x.length - i) / fade); o += p.x.length; noise(o - fade, gap + 2 * fade); o += gap; }
  const raw = Buffer.from(y.buffer), meter = spawnSync('ffmpeg', ['-hide_banner', '-f', 'f32le', '-ar', SR, '-ac', 1, '-i', '-', '-af', 'ebur128=framelog=quiet', '-f', 'null', '-'], { input: raw }).stderr.toString();
  const lufs = +[...meter.matchAll(/I:\s+(-[\d.]+) LUFS/g)].pop()[1]; let peak = 0; for (const v of y) peak = Math.max(peak, Math.abs(v));
  const gain = Math.min(-23 - lufs, -1.5 - 20 * Math.log10(peak));
  spawnSync('ffmpeg', ['-v', 'error', '-y', '-f', 'f32le', '-ar', SR, '-ac', 1, '-i', '-', '-af', `volume=${gain}dB`, '-c:a', 'pcm_s24le', `${out}${name}.wav`], { input: raw });
  console.log(name, id, (total / SR).toFixed(1), 's', (lufs + gain).toFixed(1), 'LUFS, pico', (20 * Math.log10(peak) + gain).toFixed(1));
  notes += `\n${name} (${id}): ${who}\n${parts.map((p, i) => `${clock(cues[i])} ${p.text}`).join('\n')}\n`;
}
writeFileSync(`${out}voz_en_vctk.txt`, `Voces en inglés del corpus VCTK 0.92 (Universidad de Edimburgo). Licencia CC BY 4.0: se pueden usar en la app de pago dando crédito.
CRÉDITO QUE DEBE APARECER EN LA APP (pantalla de créditos):
  Voces en inglés: CSTR VCTK Corpus 0.92, Yamagishi, Veaux y MacDonald, University of Edinburgh. CC BY 4.0 (creativecommons.org/licenses/by/4.0). Modificadas.
Fuente: https://doi.org/10.7488/ds/2645
Micrófono: Sennheiser MKH 800, cámara semianecoica (casi sin sala), 48 kHz / 16 bits. Frases sueltas unidas con pausas de ${GAP} s (tools/build_vctk_voices.mjs).
Sirven para EQ de voz, voz con fondo y ¿Natural o comprimida?. No para distancia, sala, micrófono ni roce.
Entre corchetes, el segundo donde empieza cada frase.
${notes}`);
