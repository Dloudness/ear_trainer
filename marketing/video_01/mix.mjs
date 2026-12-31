// Soundtrack: the song with its highs taken away, a minor chord and two notes.
// Writes out/mix.wav and out/levels.json (what the picture reacts to).
import { spawnSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { T, FPS } from './timeline.mjs';
const root = '../../audio_masters/', SR = 48000;
const load = (f) => {
  const r = spawnSync('ffmpeg', ['-v', 'error', '-i', root + f, '-ac', '2', '-ar', SR, '-f', 'f32le', '-'], { maxBuffer: 1 << 28 });
  const a = new Float32Array(r.stdout.buffer.slice(r.stdout.byteOffset, r.stdout.byteOffset + r.stdout.length));
  return [0, 1].map((c) => Float32Array.from({ length: a.length / 2 }, (_, i) => a[2 * i + c]));
};
const n = Math.round(T.end * SR), mix = [new Float32Array(n), new Float32Array(n)];
const add = (src, at, gain, from = 0, len = 1e9, fadeIn = 0.003, fadeOut = 0.02, shape) => {
  const s0 = Math.round(from * SR), m = Math.min(src[0].length - s0, Math.round(len * SR)), o = Math.round(at * SR);
  for (let c = 0; c < 2; c++) for (let i = 0; i < m && o + i < n; i++) {
    const e = Math.min(1, i / (fadeIn * SR), (m - i) / (fadeOut * SR));
    mix[c][o + i] += src[c][s0 + i] * gain * e * (shape ? shape(i / SR) : 1);
  }
};
const db = (x) => 10 ** (x / 20);
// 24 dB per octave low pass (two Butterworth sections).
const lowpass = (src, f) => src.map((x) => [0.5412, 1.3066].reduce((y, q) => {
  const w = 2 * Math.PI * f / SR, al = Math.sin(w) / (2 * q), c = Math.cos(w), a0 = 1 + al;
  const b0 = (1 - c) / 2 / a0, b1 = (1 - c) / a0, a1 = -2 * c / a0, a2 = (1 - al) / a0;
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0; return y.map((v) => { const r = b0 * v + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = v; y2 = y1; y1 = r; return r; });
}, x));
const song = load('source/music_instrumental_01.wav'), dull = lowpass(song, 1000);
add(song, 0, 1, 0, T.r1, 0.001, 0.05);
add(dull, T.r1 - 0.05, db(2.5), T.r1 - 0.05, T.reveal1 - T.r1 + 0.05, 0.05, 0.012);
add(song, T.reveal1 - 0.005, 1, T.reveal1 - 0.005, T.r2 - T.reveal1 + 0.12, 0.005, 0.12);
const chord = load('musical/chords_min_maj/chord_min_d3_01.wav');
add(chord, T.chord, db(9)); add(chord, T.reveal2, db(8), 0, T.r3 - T.reveal2, 0.003, 0.35);
const notes = load('pitch/pitch_25c_down_g4_01.wav');
add(notes, T.notes, db(8)); add(notes, T.again, db(8));
add(song, T.outro, 1, 2 * T.bar, 2 * T.bar, 0.001, 0.003);
// Synthesized accents: a soft chime on each reveal, a swell into each round.
const tone = (dur, fn) => { const m = Math.round(dur * SR); const x = Float32Array.from({ length: m }, (_, i) => fn(i / SR)); return [x, x]; };
const chime = tone(1.1, (t) => [1318.5, 1975.5, 2637].reduce((s, f, k) => s + (t > k * 0.06 ? Math.sin(2 * Math.PI * f * (t - k * 0.06)) * Math.exp(-(t - k * 0.06) * 6) / (k + 1.5) : 0), 0));
add(chime, T.reveal2 + 0.02, db(-22)); add(chime, T.reveal1 + 0.02, db(-20));
let seed = 7; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647) * 2 - 1;
let lp = 0; const swell = tone(0.6, (t) => { lp += (rnd() - lp) * (0.03 + 0.3 * t); return lp * (t / 0.6) ** 2; });
for (const at of [T.r3 - 0.6, T.outro - 0.6]) add(swell, at, db(-9));
const boom = tone(0.7, (t) => Math.sin(2 * Math.PI * (52 * t + 9 * (1 - Math.exp(-t * 18)))) * Math.exp(-t * 7));
for (const at of [T.r2, T.r3]) add(boom, at, db(-7));

const wav = (name, ch) => {
  const b = Buffer.alloc(44 + n * 6); b.write('RIFF', 0); b.writeUInt32LE(36 + n * 6, 4); b.write('WAVEfmt ', 8);
  b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(2, 22); b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 6, 28); b.writeUInt16LE(6, 32); b.writeUInt16LE(24, 34); b.write('data', 36); b.writeUInt32LE(n * 6, 40);
  for (let i = 0; i < n; i++) for (let c = 0; c < 2; c++) b.writeIntLE(Math.max(-8388608, Math.min(8388607, Math.round(ch[c][i] * 8388607))), 44 + i * 6 + c * 3, 3);
  writeFileSync(name, b);
};
let peak = 0; for (const c of mix) for (const v of c) peak = Math.max(peak, Math.abs(v));
const g = db(-1.6) / peak; mix.forEach((c) => c.forEach((v, i) => (c[i] = v * g)));
wav('out/mix.wav', mix);
// Per frame: loudness and 40 bands from 60 Hz to 14 kHz.
const BANDS = 40, W = 4096, frames = Math.round(T.end * FPS), rms = [], bands = [];
const hann = Float32Array.from({ length: W }, (_, i) => 0.5 - 0.5 * Math.cos(2 * Math.PI * i / W));
const fft = (re, im) => { const N = re.length; for (let i = 1, j = 0; i < N; i++) { let b = N >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) [re[i], re[j]] = [re[j], re[i]]; }
  for (let l = 2; l <= N; l <<= 1) { const a = -2 * Math.PI / l; for (let i = 0; i < N; i += l) for (let k = 0; k < l / 2; k++) { const c = Math.cos(a * k), s = Math.sin(a * k), p = i + k, q = p + l / 2, x = re[q] * c - im[q] * s, y = re[q] * s + im[q] * c; re[q] = re[p] - x; im[q] = im[p] - y; re[p] += x; im[p] += y; } } };
for (let f = 0; f < frames; f++) {
  const o = Math.round((f / FPS) * SR), re = new Float32Array(W), im = new Float32Array(W); let e = 0;
  for (let i = 0; i < W; i++) { const v = ((mix[0][o + i] ?? 0) + (mix[1][o + i] ?? 0)) / 2; re[i] = v * hann[i]; if (i < 1600) e += v * v; }
  fft(re, im); rms.push(+Math.sqrt(e / 1600).toFixed(4));
  bands.push(Array.from({ length: BANDS }, (_, b) => { const lo = 60 * (14000 / 60) ** (b / BANDS), hi = 60 * (14000 / 60) ** ((b + 1) / BANDS); let m = 0;
    for (let k = Math.floor(lo * W / SR); k <= Math.max(Math.floor(lo * W / SR), Math.floor(hi * W / SR)); k++) m = Math.max(m, Math.hypot(re[k], im[k])); return +Math.max(0, Math.min(1, (20 * Math.log10(m / W * 4 + 1e-9) + 62 + b * 0.35) / 56)).toFixed(3); }));
}
writeFileSync('out/levels.json', JSON.stringify({ rms, bands }));
console.log('duración', T.end.toFixed(2), 's, ganancia', (20 * Math.log10(g)).toFixed(1), 'dB');
