// node render.mjs            -> out/lupa_sonora_01.mp4
// node render.mjs 1.2 5 9    -> stills at those seconds, out/stills.jpg
import { createServer } from 'node:http';
import { readFile, writeFile, mkdir, rm } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import { openChrome, sleep } from './cdp.mjs';
import { T, FPS } from './timeline.mjs';
const mime = { html: 'text/html', mjs: 'text/javascript', json: 'application/json', png: 'image/png', ttf: 'font/ttf' };
const server = createServer(async (q, r) => { try { const f = decodeURIComponent(q.url.slice(1)); const b = await readFile(new URL(f, import.meta.url)); r.setHeader('content-type', mime[f.split('.').pop()] ?? 'application/octet-stream'); r.end(b); } catch { r.statusCode = 404; r.end(); } }).listen(8123, '127.0.0.1');
const stills = process.argv.slice(2).map(Number), total = Math.round(T.end * FPS);
const list = stills.length ? stills.map((s) => Math.round(s * FPS)) : Array.from({ length: total }, (_, i) => i);
const dir = new URL('./out/frames/', import.meta.url); await rm(dir, { recursive: true, force: true }); await mkdir(dir, { recursive: true });
const workers = stills.length ? 1 : 4;
await Promise.all(Array.from({ length: workers }, async (_, w) => {
  const c = await openChrome(9340 + w);
  try {
    const p = await c.page(1080, 1920, 1, false); await p.goto('http://127.0.0.1:8123/scene.html');
    for (let i = 0; i < 80 && !(await p.evaluate('window.READY||0')); i++) await sleep(150);
    for (let i = w; i < list.length; i += workers) { await p.evaluate(`render(${list[i]})`); await writeFile(new URL(String(i).padStart(4, '0') + '.jpg', dir), await p.shot('jpeg', 95)); }
  } finally { c.close(); }
}));
server.close();
const ff = (...a) => { const r = spawnSync('ffmpeg', ['-v', 'error', '-y', ...a], { stdio: 'inherit' }); if (r.status) process.exit(1); };
if (stills.length) ff('-i', 'out/frames/%04d.jpg', '-vf', `scale=400:-1,tile=${Math.min(5, stills.length)}x${Math.ceil(stills.length / 5)}`, '-frames:v', '1', 'out/stills.jpg');
else ff('-framerate', FPS, '-i', 'out/frames/%04d.jpg', '-i', 'out/mix.wav', '-vf', 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p', '-af', 'volume=3.5dB,alimiter=limit=0.84:level=false:attack=3:release=60', '-ar', '48000', '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-c:a', 'aac', '-b:a', '256k', '-shortest', '-movflags', '+faststart', 'out/lupa_sonora_01.mp4');
