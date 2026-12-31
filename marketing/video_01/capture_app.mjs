// Real screens of the published app, phone size.
import { writeFileSync, mkdirSync } from 'node:fs';
import { openChrome, sleep } from './cdp.mjs';
const out = new URL('./screens/', import.meta.url); mkdirSync(out, { recursive: true });
const site = 'https://lawful-mediumorchid-octopus-39.hostingersite.com/';
const c = await openChrome(9333);
try {
  const p = await c.page(400, 860, 2.5, true);
  await p.goto(site); await sleep(4000);
  await p.evaluate(`(()=>{const k='flutter.progress.';const s=(a,b)=>localStorage.setItem(k+a,b);
    s('isLoggedIn','true');s('isGuest','false');s('listeningDevice','"headphones"');s('hasPremium','true');s('userName','"Diego"');
    ['seenEqContext','seenIntervalContext','seenChordContext','seenTuningContext','seenToneContext'].forEach(x=>s(x,'true'));
    const now=Date.now();const ids=[['interval_x',9,1],['chord_x',7,2],['PCTX_x',6,3],['SD_AMB_x',8,1],['EQ_x',6,3]];const l=[];let n=0;
    for(const [id,r,w] of ids)for(let i=0;i<r+w;i++)l.push(JSON.stringify({id:id+i,correct:i>=w,attempts:1,completedAt:new Date(now-(++n)*3600e3).toISOString().slice(0,-1)}));
    s('exercises',JSON.stringify(l));})()`);
  const save = async (name) => writeFileSync(new URL(name + '.png', out), await p.shot());
  // The app always opens on the home: from there, tap like a person.
  const home = async () => { await p.goto('about:blank'); await p.goto(site); await sleep(6500); };
  const tap = async (x, y, wait = 2500) => { await p.click(x, y); await sleep(wait); };
  await home(); await save('home');
  await tap(200, 610); await save('musical');
  await home(); await tap(200, 795); await save('diseno');
  await home(); await tap(200, 430); await save('frecuencias');
} finally { c.close(); }
