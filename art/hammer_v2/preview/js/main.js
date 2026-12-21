import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { C, clamp, ss, lerp, back, Trail, Burst } from './fx.js';
import { U, TEAMS, material, backdrop, studio, player } from './stage.js';
import { HAMMERS, READY, SHARED, SHARED_SLAM, HIT, SLAM, EN } from './hammers.js';

const $ = s => document.querySelector(s), calm = matchMedia('(prefers-reduced-motion: reduce)').matches, STATS = await (await fetch('./stats.json')).json();
const S = { h: HAMMERS[0], act: 'show', t: 0, slow: false, old: false, team: 'blue', reel: null, frozen: null, zoom: 1, az: 0, el: 0, spin: 0 };

/* ---------- renderer ---------- */
const canvas = $('canvas'); let renderer;
try { renderer = new THREE.WebGLRenderer({ canvas, powerPreference: 'high-performance' }); } catch (e) { $('#wait').textContent = 'This preview needs WebGL, which this browser has switched off. The still pictures show the same models.'; throw e; }
renderer.toneMapping = THREE.NeutralToneMapping; renderer.toneMappingExposure = 1; renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
const scene = new THREE.Scene(), cam = new THREE.PerspectiveCamera(32, 1, .1, 200), pm = new THREE.PMREMGenerator(renderer), sky = backdrop(); scene.add(sky.g);
const key = new THREE.DirectionalLight('#fff1dc', 1.9); key.position.set(7, 13, -3); key.castShadow = true; key.shadow.mapSize.set(1024, 1024); Object.assign(key.shadow.camera, { left: -11, right: 11, top: 11, bottom: -11, near: 1, far: 40 }); key.shadow.bias = -.0006; key.shadow.normalBias = .03; key.target.position.set(0, 1, -4); scene.add(key, key.target);
const rim = new THREE.DirectionalLight('#fff', .9); rim.position.set(-8, 6, 7); scene.add(rim); const boom = new THREE.PointLight('#fff', 0, 40, 1.6); boom.position.set(1.5, 4, -5); scene.add(boom);
const rt = new THREE.WebGLRenderTarget(4, 4, { type: THREE.HalfFloatType, samples: 4 }), comp = new EffectComposer(renderer, rt), bloom = new UnrealBloomPass(new THREE.Vector2(4, 4), .36, .5, 1.25); comp.addPass(new RenderPass(scene, cam)); comp.addPass(bloom); comp.addPass(new OutputPass());
let W = 0, H = 0, ratio = Math.min(devicePixelRatio, 1.5), dock = 0;
function size() { W = innerWidth; H = innerHeight; dock = $('#dock').offsetHeight; renderer.setPixelRatio(ratio); renderer.setSize(W, H, false); comp.setPixelRatio(ratio); comp.setSize(W, H); bloom.setSize(W * ratio / 2, H * ratio / 2); cam.aspect = W / H; cam.setViewOffset(W, H, 0, (dock - 60) / 2, W, H); cam.updateProjectionMatrix(); }
new ResizeObserver(size).observe($('#dock')); addEventListener('resize', size);

/* ---------- models ---------- */
const loader = new GLTFLoader(), cache = {}, envs = {};
function load(id, old) {
  const k = id + (old ? '_old' : ''); return cache[k] ??= (async () => {
    const r = await fetch(`./models/${k}.glb`); if (!r.ok) throw new Error(k + ' ' + r.status); const g = (await loader.parseAsync(await r.arrayBuffer(), '')).scene, def = HAMMERS.find(h => h.id === id), P = {}, mats = {};
    g.traverse(o => { if (o.name.startsWith('P_')) { P[o.name.slice(2)] = o; o.userData.rest = o.position.clone(); } if (o.isMesh) { o.castShadow = true; if (!old) { const n = o.name.replace(/_\d+$/, '').split('_').pop(); o.material = mats[n] ??= material(n, def.rim); } else if (/FaceGlow|HeadGlow/.test(o.name)) { o.material = material('team'); } else if (/Emissive/.test(o.material.name)) o.material.emissiveIntensity = Math.min(o.material.emissiveIntensity, 1.6); } });
    if (P.core) for (const n in P) if (n.startsWith('plate')) P[n].userData.dir = P[n].userData.rest.clone().sub(P.core.userData.rest).normalize();
    const root = new THREE.Group(); root.add(g); root.userData = { P, mats, old }; return root; })();
}
const paintTeam = r => r.traverse(o => { if (o.isMesh && o.material.userData.team) o.material.color.set(TEAMS[S.team][0]).multiplyScalar(o.material.userData.team); });
let ham = null; const holder = new THREE.Group(); scene.add(holder);

/* ---------- players and poses ---------- */
const me = player(TEAMS.blue[1], '#232a5c'), foe = player(TEAMS.orange[1], '#5c2323'); scene.add(me.g, foe.g);
const EASE = { l: x => x, o: x => 1 - (1 - x) ** 3, i: x => x ** 3, io: x => x * x * (3 - 2 * x) };
function pose(keys, t) { let a = { ...READY, t: 0 }; for (const k of keys) { const b = { ...a, ...k }; if (t <= k.t && k.t > a.t) { const x = EASE[k.e || 'l'](clamp((t - a.t) / (k.t - a.t))), o = {}; for (const n in READY) o[n] = lerp(a[n], b[n], x); return o; } a = b; } return a; }
const R = Math.PI / 180, m4 = () => new THREE.Matrix4(), ARM = 1.75, SH = 3.7, E = new THREE.Euler();
function hammerAt(q) {   // hammer matrix from a pose; the hand holds the shaft at y = -1.2
  const M = m4().makeTranslation(0, q.y, q.z); M.multiply(m4().makeRotationFromEuler(E.set(-q.lean * R, q.yaw * R, 0, 'YXZ'))); M.multiply(m4().makeTranslation(.1, SH, 0)); M.multiply(m4().makeRotationZ(q.tilt * R)); M.multiply(m4().makeTranslation(0, -ARM * Math.cos(q.a * R), -ARM * Math.sin(q.a * R))); M.multiply(m4().makeRotationX(-q.p * R)); M.multiply(m4().makeRotationY(q.spin * R)); return M.multiply(m4().makeTranslation(0, 1.2, 0));
}
const v1 = new THREE.Vector3(), v2 = new THREE.Vector3(), qx = new THREE.Quaternion();
function dress(q, M, t) {  // body, legs, and both hands on the shaft
  me.g.position.set(0, q.y, q.z); me.g.rotation.set(-q.lean * R * .8, q.yaw * R, 0, 'YXZ'); me.g.updateMatrixWorld(true); const step = Math.sin(clamp(q.lean / 24) * 1.57) * .5; me.L[0].rotation.x = step + q.lean * R * .8; me.L[1].rotation.x = -step * .8 + q.lean * R * .8; if (q.y > .3) { me.L[0].rotation.x += .7; me.L[1].rotation.x -= .5; }
  me.A.forEach((a, i) => { v1.set(0, i ? -1.2 : -1.85, 0).applyMatrix4(M); me.body.worldToLocal(v1); v2.copy(v1).sub(a.position); const l = v2.length(); a.quaternion.copy(qx.setFromUnitVectors(v1.set(0, -1, 0), v2.normalize())); a.scale.set(1, clamp(l / 1.7, .75, 1.45), 1); });
}

/* ---------- one action's effects ---------- */
let F = null; const fxG = new THREE.Group(); scene.add(fxG);
const once = new THREE.Vector3();
class Fx {
  constructor() { this.items = []; this.fns = []; this.sh = []; this.li = []; this.hid = []; this.enemy = foe; this.trails = []; }
  put(...o) { fxG.add(...o); } add(...o) { for (const i of o) { this.items.push(i); fxG.add(i.m); } } on(f) { this.fns.push(f); }
  shake(t, a) { this.sh.push([t, a]); } light(t, c, i) { this.li.push([t, C(c), i]); } hide(n, a, b) { this.hid.push([n, a, b]); } dim(x) { sky.u.dim.value = x; } heat(x) { U.heat.value = x; } freeze(a, b) { this.fr = [a, b]; }
  clone(n) { const s = ham.userData.P[n], g = new THREE.Group(); s.children.forEach(c => { if (c.isMesh) g.add(new THREE.Mesh(c.geometry, c.material)); }); g.children.forEach(c => c.castShadow = true); g.userData.dir = s.userData.dir; return g; }
  head(out, i, t) { const p = ham.userData.P['plate' + i]; return out.copy(p.userData.rest).applyMatrix4(hammerAt(pose(S.h.swing, t))); } headStar(out, t) { return out.copy(ham.userData.P.star.userData.rest).applyMatrix4(hammerAt(pose(S.h.swing, t))); }
  face(o) { o.quaternion.copy(cam.quaternion); }
}
const own = new WeakSet(); function clearFx() { const keep = new Set(); if (ham) ham.traverse(o => { if (o.isMesh) { keep.add(o.geometry); keep.add(o.material); } }); fxG.traverse(o => { if (o.isMesh) { if (!keep.has(o.geometry)) o.geometry.dispose(); if (!keep.has(o.material)) o.material.dispose(); o.dispose?.(); } }); fxG.clear(); F = null; sky.u.dim.value = 0; U.heat.value = 0; boom.intensity = 0; }
const LEAD = .55, OUT = .45, keysOf = a => S.old ? (a === 'slam' ? SHARED_SLAM : SHARED) : a === 'slam' ? S.h.slam : S.h.swing, durOf = a => a === 'ko' ? S.h.koDur : a === 'slam' ? 2.3 : 1.7;
function start(act) {
  if (!ham) return; clearFx(); S.act = act; S.t = act === 'show' ? 0 : -LEAD; ui(); if (act === 'show') { S.reel = null; return; }
  F = new Fx(); if (S.old) return; const h = S.h, hits = act === 'slam' ? SLAM : HIT;
  for (const [a, b, p0, p1] of h.trail.bands) { const tr = new Trail(h.trail.style, a, b); F.trails.push([tr, new THREE.Vector3(...p0), new THREE.Vector3(...p1)]); F.put(tr.m); }
  if (h.trail.jets) { const M = hammerAt(pose(keysOf(act), hits - .06)); for (const x of [.3, -.26, 0]) for (const d of [.0, .03, .06]) { const p = new THREE.Vector3(x, 3.6 + (x ? .15 : -.3), 1.7).applyMatrix4(hammerAt(pose(keysOf(act), hits - .1 + d))); F.add(new Burst({ at: p.toArray(), t: hits - .1 + d, over: .02, n: 12, cols: ['#ffd34a', '#ff8a1f', '#fff6cf'], shape: 'puff', speed: [2, 6], g: 0, drag: 4, size: [.4, 1], life: [.18, .4], glow: 1.6 })); } }
  if (act === 'slam') h.slamFx(F); else { h.hit(F, [0, act === 'swing' && h.id === 'skipper' ? 3.2 : 4.7, -5.9], HIT); if (act === 'ko') h.ko(F); } F.shake(hits, act === 'slam' ? .5 : .28); F.light(hits, h.accent, act === 'slam' ? 220 : 120);
  renderer.compile(scene, cam);
}

/* ---------- frame ---------- */
const camP = new THREE.Vector3(8, 6, -10), camT = new THREE.Vector3(0, 5, 0), goP = new THREE.Vector3(), goT = new THREE.Vector3(), sph = new THREE.Spherical(); let snap = true;
function frame(dt, wall) {
  U.t.value = wall; const act = S.act, t = S.t, live = act !== 'show', P = ham.userData.P;
  // moving parts
  for (const n in P) { const p = P[n]; p.position.copy(p.userData.rest); if (p.parent.userData.rest && p.parent.name.startsWith('P_')) p.position.copy(p.userData.rest); p.rotation.set(0, 0, 0); p.scale.setScalar(1); p.visible = true; }
  const hits = act === 'slam' ? SLAM : HIT, raise = act === 'slam' ? .25 : .2; let c = live ? ss(0, raise, t) * (1 - ss(hits - .05, hits + .02, t)) : 0, k = live && t > hits ? Math.exp(-(t - hits) * 4.5) : 0; if (live && t > 0) c = c; if (!S.old) S.h.parts(P, wall, c, k);
  if (act !== 'ko' && !S.old) U.heat.value = c * .8 + k * .6;
  let M = null; const grow = live ? back((t + LEAD) / .35) * (1 - ss(durOf(act) + .1, durOf(act) + OUT, t)) : 0;
  me.g.visible = foe.g.visible = live; me.g.scale.setScalar(Math.max(.001, grow)); foe.g.scale.setScalar(Math.max(.001, grow)); foe.g.position.set(0, 0, EN[2]); foe.g.rotation.set(0, Math.PI, 0); foe.tint('#fff', 0);
  if (live) {
    const keys = keysOf(act), tp = F.fr ? t < F.fr[0] ? t : t < F.fr[1] ? F.fr[0] : t : t, q = pose(keys, t < 0 ? 0 : tp); if (t < 0 || t > 1.1) q.y += .03 * Math.sin(wall * 3); M = hammerAt(q); dress(q, M, t); me.g.scale.setScalar(Math.max(.001, grow)); const gs = Math.max(.001, grow); holder.matrixAutoUpdate = false; holder.matrix.copy(M); if (grow < .999) holder.matrix.premultiply(m4().makeScale(gs, gs, gs)); holder.matrixWorldNeedsUpdate = true;
    const h = t - hits; if (act === 'swing' && h > 0) { const s = S.h.id === 'skipper' ? 1 : 0, back_ = Math.exp(-h * 2.2) - Math.exp(-h * 9); foe.g.scale.y *= 1 - .45 * Math.exp(-h * 8) * Math.cos(h * 26); foe.g.position.z -= 3.4 * back_; foe.g.rotation.x = -.9 * back_; foe.g.position.y = 1.1 * Math.abs(Math.sin(Math.min(1, h / .5) * 3.14)) * (h < .5 ? 1 : 0); foe.g.rotation.y += s * 6.283 * ss(0, .7, h); }
    if (act === 'slam' && h > 0) { const u = clamp(h / .85); foe.g.position.y = 4.4 * 4 * u * (1 - u); foe.g.position.z -= 2.2 * ss(0, 1, u) * (1 - ss(1.1, 1.4, h)); foe.g.rotation.x = -6.283 * ss(0, 1, u); foe.g.scale.y *= 1 - .3 * Math.exp(-Math.max(0, h - .85) * 10) * Math.cos((h - .85) * 24) * (h > .85 ? 1 : 0); }
    for (const [tr, a, b] of F.trails) tr.update(tp, x => hammerAt(pose(keys, Math.max(0, x))), a, b, S.h.trail.span, ss(hits - .13, hits - .06, tp) * (1 - ss(hits + .03, hits + .26, tp))); for (const i of F.items) { i.update(t); if (i.bill) i.m.quaternion.copy(cam.quaternion); } for (const f of F.fns) f(t); for (const [n, a, b] of F.hid) if (t > a && t < b) for (const x in P) if (x.startsWith(n)) P[x].visible = false;
    boom.intensity = 0; for (const [a, col, i] of F.li) if (t > a) { const x = i * .3 * Math.exp(-(t - a) * 7); if (x > boom.intensity) { boom.intensity = x; boom.color.copy(col); } }
  } else { holder.matrixAutoUpdate = true; holder.position.set(0, 3.5 + .1 * Math.sin(wall * 1.1), 0); holder.rotation.set(0, S.spin, .16, 'ZYX'); const s = back(clamp(S.t / .4)); holder.scale.setScalar(Math.max(.01, s)); }
  // camera
  const wide = Math.max(1, Math.min(2.1, 1.25 / cam.aspect)); if (live) { goT.set(0, act === 'ko' ? 4.9 : 4.2, act === 'ko' ? -4.4 : -2.4); goP.set(14.5, act === 'ko' ? 4 : 3.2, act === 'ko' ? 6.5 : 5.2).multiplyScalar((act === 'ko' ? 1.36 : 1.3) * wide); } else { goT.set(0, 6.8 + (S.h.lift || 0) + (cam.aspect < .8 ? .9 : 0), 0); goP.set(6.2, 1.5, -8.6).multiplyScalar(.98 * Math.max(1, Math.min(1.9, .98 / cam.aspect))); }
  sph.setFromVector3(goP); sph.theta += S.az; sph.phi = clamp(sph.phi + S.el + (act === 'swing' && !S.old && S.h.sweep || 0), .25, 1.62); sph.radius *= S.zoom; goP.setFromSpherical(sph).add(goT); goP.y = Math.max(.35, goP.y); const e = snap ? 1 : 1 - Math.exp(-dt * 7); snap = false; camP.lerp(goP, e); camT.lerp(goT, e); cam.position.copy(camP); once.copy(camT);
  if (live && !calm) for (const [a, i] of F.sh) if (t > a && t < a + .5) { const x = i * .5 * Math.exp(-(t - a) * 8), y = (t - a) * 70; once.x += x * Math.sin(y); once.y += x * Math.cos(y * 1.3); } cam.lookAt(once);
  comp.render(dt);
}
let last = performance.now(), wall = 0, slowN = 0, busy = false;
function loop(now) {
  requestAnimationFrame(loop); let dt = Math.min(.05, (now - last) / 1000); const raw = now - last; last = now; if (!ham || busy || document.hidden) return; if (S.frozen != null) { if (S.frozen >= 0) { S.t = S.frozen; wall = 3 + S.frozen; } frame(1, wall); return; }
  slowN = raw > 34 && raw < 200 ? slowN + 1 : Math.max(0, slowN - 1); if (slowN > 45 && ratio > .75) { ratio *= .8; slowN = 0; size(); }
  const live = S.act !== 'show', rate = S.slow && live && S.t > 0 ? .2 : 1; dt *= rate; S.t += dt; wall += dt; if (!live && !calm && !drag) S.spin += dt * .35;
  if (live && S.t > durOf(S.act) + OUT) { const q = S.reel; if (q?.length) { start(q.shift()); } else start('show'); } frame(dt, wall);
}

/* ---------- controls ---------- */
const TITLE = { show: '', swing: 'Swing', slam: 'Slam', ko: 'K.O.' }, num = n => n.toLocaleString('en-US');
function ui() { const h = S.h, st = STATS[h.id], so = STATS[h.id + '_old']; $('h1').textContent = h.name; $('#tier').textContent = h.tier + (S.old ? ', current version' : ''); $('#say').textContent = S.old ? 'The hammer as it is in the game now, with the swing all seven share. Its in-game effects aren’t shown.' : h.say[S.act]; $('#cost').textContent = S.old ? `${num(so.tris)} triangles, ${so.meshes} meshes` : `${num(st.tris)} triangles, ${st.meshes} meshes (now: ${num(so.tris)}, ${so.meshes})`; document.documentElement.style.setProperty('--hot', h.accent); document.querySelectorAll('[data-act]').forEach(b => b.setAttribute('aria-pressed', b.dataset.act === S.act)); $('[data-act=ko]').disabled = S.old; $('#reel').disabled = S.old; document.querySelectorAll('#pick button').forEach(b => b.setAttribute('aria-pressed', b.dataset.id === h.id)); $('#old').setAttribute('aria-pressed', S.old); $('#slow').setAttribute('aria-pressed', S.slow); $('#team').textContent = S.team === 'blue' ? 'Blue team' : 'Orange team'; }
let token = 0; async function show(id, act = 'show') {
  const h = HAMMERS.find(x => x.id === id), my = ++token; busy = !ham; $('#wait').hidden = false; $('#wait').textContent = `Loading ${h.name}`; let r; try { r = await load(id, S.old); } catch (e) { $('#wait').textContent = `${h.name} didn’t load. Pick it again to retry.`; delete cache[id + (S.old ? '_old' : '')]; console.error(e); return; } if (my !== token) return;
  clearFx(); holder.clear(); S.h = h; ham = r; holder.add(r); paintTeam(r); scene.environment = envs[id] ??= studio(pm, h.sky); scene.environmentIntensity = .34; const [a, b, c] = h.bg; sky.u.a.value.set(a); sky.u.b.value.set(b); sky.u.c.value.set(c); sky.u.s.value = h.sky[3]; rim.color.set(h.rim); $('#wait').hidden = true; busy = false; start(act); const pb = $(`#pick [data-id=${id}]`), pk = $('#pick'); pk.scrollLeft = pb.offsetLeft - pk.offsetLeft - (pk.clientWidth - pb.offsetWidth) / 2; if (location.hash.slice(1) !== id) history.replaceState(null, '', '#' + id);
}
$('#pick').innerHTML = HAMMERS.map(h => `<button data-id="${h.id}"><img src="./thumbs/${h.id}.jpg" alt="" width="86" height="80"><span>${h.name}</span></button>`).join('');
$('#pick').onclick = e => { const b = e.target.closest('button'); if (b) { S.az = S.el = 0; S.zoom = 1; show(b.dataset.id); } };
document.querySelectorAll('[data-act]').forEach(b => b.onclick = () => { S.reel = null; start(b.dataset.act); }); $('#reel').onclick = () => { S.reel = ['slam', 'ko']; start('swing'); };
$('#slow').onclick = () => { S.slow = !S.slow; ui(); }; $('#old').onclick = () => { S.old = !S.old; show(S.h.id, S.act === 'ko' ? 'show' : S.act); }; $('#team').onclick = () => { S.team = S.team === 'blue' ? 'orange' : 'blue'; teams(); ui(); };
function teams() { const o = S.team === 'blue' ? 'orange' : 'blue'; me.shirt(TEAMS[S.team][1]); foe.shirt(TEAMS[o][1]); if (ham) paintTeam(ham); } 
let drag = null; const pts = new Map(); canvas.onpointerdown = e => { canvas.setPointerCapture(e.pointerId); pts.set(e.pointerId, [e.clientX, e.clientY]); drag = 1; }; canvas.onpointermove = e => { const p = pts.get(e.pointerId); if (!p) return; if (pts.size === 2) { const o = [...pts].find(x => x[0] !== e.pointerId)[1], d0 = Math.hypot(p[0] - o[0], p[1] - o[1]), d1 = Math.hypot(e.clientX - o[0], e.clientY - o[1]); S.zoom = clamp(S.zoom * d0 / d1, .45, 1.8); } else { S.az -= (e.clientX - p[0]) * .007; S.el -= (e.clientY - p[1]) * .005; S.el = clamp(S.el, -1.1, .5); } p[0] = e.clientX; p[1] = e.clientY; }; canvas.onpointerup = canvas.onpointercancel = e => { pts.delete(e.pointerId); if (!pts.size) drag = null; };
canvas.addEventListener('wheel', e => { e.preventDefault(); S.zoom = clamp(S.zoom * Math.exp(e.deltaY * .001), .45, 1.8); }, { passive: false });
addEventListener('keydown', e => { if (e.target.closest?.('button') && (e.key === ' ' || e.key === 'Enter')) return; const k = { 1: 'show', 2: 'swing', 3: 'slam', 4: 'ko' }[e.key]; if (k && !(k === 'ko' && S.old)) { S.reel = null; start(k); } if (/^Arrow(Left|Right)$/.test(e.key)) { const i = HAMMERS.indexOf(S.h), n = HAMMERS[(i + (e.key === 'ArrowRight' ? 1 : HAMMERS.length - 1)) % HAMMERS.length]; show(n.id); } });
addEventListener('hashchange', () => { const h = HAMMERS.find(x => x.id === location.hash.slice(1)); if (h && h !== S.h) show(h.id); });
// For checking a moment: preview.at('kiln', 'ko', 2.1)
self.preview = { S, async at(id, act, t) { S.frozen = null; await show(id, act); snap = true; S.frozen = t ?? null; }, play() { S.frozen = null; }, info: renderer.info,
  // Contact sheet of moments: preview.sheet('kiln', [['swing', .2], ['ko', 2.1]])
  async sheet(id, list, cols = 4) { S.frozen = -1; await show(id); const w = 1280 / cols, hh = w * .625, c = document.createElement('canvas'), x = c.getContext('2d'); c.width = 1280; c.height = hh * Math.ceil(list.length / cols); let i = 0, on = ''; for (const [act, t] of list) { if (on !== act) start(on = act); S.t = t; snap = true; frame(1, 3 + t); snap = true; frame(.016, 3 + t); x.drawImage(canvas, 0, 0, canvas.width, canvas.height * .74, (i % cols) * w, Math.floor(i / cols) * hh, w, hh); x.fillStyle = '#fff'; x.font = '15px sans-serif'; x.fillText(act + ' ' + t, (i % cols) * w + 6, Math.floor(i / cols) * hh + 18); i++; } $('#sheet')?.remove(); c.id = 'sheet'; c.style.cssText = 'position:fixed;inset:0;height:auto;width:100%;z-index:9;touch-action:auto'; document.body.append(c); return 'ok'; } };
teams(); size(); requestAnimationFrame(loop); show(HAMMERS.find(x => x.id === location.hash.slice(1))?.id ?? 'binary');
