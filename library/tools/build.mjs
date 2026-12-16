// Bala Kod animation library builder.
// Bala Kod анимация кітапханасын жинайтын құрал.
//
// Reads one spec.json and writes, next to it:
//   <name>.glb     model + skeleton + every clip (opens in Blender, Unity, Unreal, Godot, three.js ...)
//   bvh/<clip>.bvh one motion-capture file per clip (Blender, MotionBuilder, Maya, Cascadeur ...)
//   clips.json     machine-readable list of clips (name, length, loop, source, license)
//   CLIPS.md       the same list for people
// FBX is made from the GLB by blender_fbx.py (Blender has the only free FBX writer).
//
// Usage (from the repository root):
//   npm install --prefix library/tools
//   node library/tools/build.mjs library/humans/ual_mannequin/spec.json
//
// Pipeline rules (keep them for every new set, see library/CONTRIBUTING.md):
//   * all sources must share one rest pose with the base skeleton (checked, build fails otherwise);
//   * a source rig with other bone names gets a "bone_map" (source name -> base name);
//   * every clip gets a key for every joint, so switching clips never leaves a bone stuck;
//   * clips copied as they are keep their original keys; trimmed and joined clips are resampled at spec.fps.

import { NodeIO } from '@gltf-transform/core';
import fs from 'node:fs';
import path from 'node:path';

const specPath = process.argv[2];
if (!specPath) {
  console.error('usage: node library/tools/build.mjs <spec.json>');
  process.exit(2);
}
const ROOT = process.cwd();
const outDir = path.dirname(path.resolve(specPath));
const spec = JSON.parse(fs.readFileSync(specPath, 'utf8'));
const FPS = spec.fps || 30;
const BVH_SCALE = (spec.bvh && spec.bvh.scale) || 100; // metres -> centimetres
const io = new NodeIO();

// ---------- small math helpers ----------
const lerp = (a, b, u) => a.map((v, i) => v + (b[i] - v) * u);
function slerp(a, b, u) {
  let d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3];
  let bb = b;
  if (d < 0) { d = -d; bb = b.map((v) => -v); }
  if (d > 0.9995) return normq(lerp(a, bb, u));
  const th = Math.acos(d), s = Math.sin(th);
  const wa = Math.sin((1 - u) * th) / s, wb = Math.sin(u * th) / s;
  return a.map((v, i) => v * wa + bb[i] * wb);
}
const normq = (q) => { const l = Math.hypot(...q) || 1; return q.map((v) => v / l); };
const close = (a, b, eps) => a.every((v, i) => Math.abs(v - b[i]) <= eps);

// ---------- load base skeleton ----------
const baseDoc = await io.read(path.join(ROOT, spec.base));
const baseRoot = baseDoc.getRoot();
const baseSkin = baseRoot.listSkins()[0];
if (!baseSkin) throw new Error('base file has no skin');
const joints = baseSkin.listJoints();
const jointByName = new Map(joints.map((n) => [n.getName(), n]));
const rest = new Map(joints.map((n) => [n.getName(), {
  translation: n.getTranslation(), rotation: n.getRotation(), scale: n.getScale(),
}]));
const COMPONENTS = { translation: 3, rotation: 4, scale: 3 };

// A track = { times: number[], values: number[][] }. A clip = { length, tracks: Map(joint -> {translation, rotation, scale}) }.
function sampleTrack(track, t, pathName) {
  const { times, values } = track;
  if (t <= times[0]) return values[0];
  const last = times.length - 1;
  if (t >= times[last]) return values[last];
  let lo = 0, hi = last;
  while (hi - lo > 1) { const mid = (lo + hi) >> 1; if (times[mid] <= t) lo = mid; else hi = mid; }
  const u = (t - times[lo]) / (times[hi] - times[lo]);
  return pathName === 'rotation' ? slerp(values[lo], values[hi], u) : lerp(values[lo], values[hi], u);
}
function sampleClip(clip, joint, pathName, t) {
  const tr = clip.tracks.get(joint);
  if (tr && tr[pathName]) return sampleTrack(tr[pathName], t, pathName);
  return rest.get(joint)[pathName];
}

// ---------- read sources ----------
const sourceClips = {}; // source id -> Map(anim name -> clip)
const sourceInfo = {};
for (const [id, src] of Object.entries(spec.sources)) {
  const doc = src.file === spec.base ? baseDoc : await io.read(path.join(ROOT, src.file));
  const map = src.bone_map || null;
  const target = (name) => (map ? map[name] : name);
  // rest pose check: a lossless rename only works when the rests are equal
  for (const n of doc.getRoot().listSkins()[0].listJoints()) {
    const tn = target(n.getName());
    if (!tn) continue;
    const r = rest.get(tn);
    if (!r) throw new Error(`${id}: bone ${n.getName()} maps to ${tn}, which the base skeleton does not have`);
    const q = n.getRotation(), qr = r.rotation;
    const sameRot = close(q, qr, 1e-3) || close(q.map((v) => -v), qr, 1e-3);
    if (!close(n.getTranslation(), r.translation, 1e-3) || !sameRot) {
      throw new Error(`${id}: rest pose of ${n.getName()} differs from base ${tn}; retarget it in Blender first`);
    }
  }
  const clips = new Map();
  for (const anim of doc.getRoot().listAnimations()) {
    const tracks = new Map();
    let length = 0;
    for (const ch of anim.listChannels()) {
      const node = ch.getTargetNode();
      const p = ch.getTargetPath();
      if (!node || !COMPONENTS[p]) continue;
      const tn = target(node.getName());
      if (!tn || !rest.has(tn)) continue; // not a skeleton bone (or dropped on purpose)
      const s = ch.getSampler();
      if (s.getInterpolation() !== 'LINEAR' && s.getInterpolation() !== 'STEP') {
        throw new Error(`${id}/${anim.getName()}: ${s.getInterpolation()} keys are not supported yet`);
      }
      const times = Array.from(s.getInput().getArray());
      const flat = Array.from(s.getOutput().getArray());
      const k = COMPONENTS[p];
      const values = [];
      for (let i = 0; i < times.length; i++) values.push(flat.slice(i * k, i * k + k));
      if (!tracks.has(tn)) tracks.set(tn, {});
      tracks.get(tn)[p] = { times, values };
      length = Math.max(length, times[times.length - 1]);
    }
    clips.set(anim.getName(), { length, tracks });
  }
  sourceClips[id] = clips;
  sourceInfo[id] = src;
}

// ---------- assemble output clips ----------
const out = new Map(); // name -> { clip, meta }
const loopOf = (name) => /_Loop$/.test(name);

function resample(parts, fps) {
  // parts: [{clip, from, to, dur}]. Each part is stretched to a whole number of frames, so every
  // key lands on a frame and FBX/BVH bakes match the GLB exactly (at most half a frame of timing change).
  parts = parts.map((p) => ({ ...p, dur: Math.max(1, Math.round(p.dur * fps)) / fps }));
  const total = parts.reduce((a, p) => a + p.dur, 0);
  const tracks = new Map();
  for (const j of joints.map((n) => n.getName())) {
    const jt = {};
    for (const p of Object.keys(COMPONENTS)) {
      const times = [], values = [];
      let offset = 0;
      parts.forEach((part, pi) => {
        const n = Math.round(part.dur * fps);
        const lastPart = pi === parts.length - 1;
        for (let f = 0; f < (lastPart ? n + 1 : n); f++) {
          const u = f / n;
          let v = sampleClip(part.clip, j, p, part.from + (part.to - part.from) * u);
          if (p === 'rotation' && values.length) {
            const prev = values[values.length - 1];
            if (prev[0] * v[0] + prev[1] * v[1] + prev[2] * v[2] + prev[3] * v[3] < 0) v = v.map((x) => -x);
          }
          times.push(+(offset + part.dur * u).toFixed(6));
          values.push(v);
        }
        offset += part.dur;
      });
      jt[p] = { times, values };
    }
    tracks.set(j, jt);
  }
  return { length: total, tracks };
}

function holdInPlace(clip) {
  const r = rest.get('root');
  const tracks = new Map(clip.tracks);
  const t = { ...(tracks.get('root') || {}) };
  t.translation = { times: [0, clip.length], values: [r.translation, r.translation] };
  tracks.set('root', t);
  return { length: clip.length, tracks };
}

for (const id of spec.import_all || []) {
  for (const [name, clip] of sourceClips[id]) {
    if (out.has(name)) continue; // first source wins (e.g. A_TPose exists in both UAL sets)
    out.set(name, { clip, meta: { source: id, from: name, loop: loopOf(name), kind: 'original' } });
  }
}
for (const [name, c] of Object.entries(spec.clips || {})) {
  let clip = sourceClips[c.source].get(c.anim);
  if (!clip) throw new Error(`clip ${name}: ${c.source} has no animation ${c.anim}`);
  if (c.in_place) clip = holdInPlace(clip);
  if (c.reverse) clip = resample([{ clip, from: clip.length, to: 0, dur: clip.length }], FPS);
  if (c.trim) clip = resample([{ clip, from: c.trim[0], to: c.trim[1], dur: c.trim[1] - c.trim[0] }], FPS);
  out.set(name, { clip, meta: { source: c.source, from: c.anim, loop: !!c.loop, kind: 'edited', note: c.note || '' } });
}
for (const [name, c] of Object.entries(spec.composites || {})) {
  const parts = c.parts.map(([ref, from, to, dur]) => {
    const o = out.get(ref);
    if (!o) throw new Error(`composite ${name}: unknown clip ${ref}`);
    return { clip: o.clip, from, to, dur: dur ?? Math.abs(to - from) };
  });
  const srcs = [...new Set(c.parts.map(([ref]) => out.get(ref).meta.source))];
  out.set(name, { clip: resample(parts, FPS), meta: { source: srcs.join('+'), from: c.parts.map((p) => p[0]).join(' + '), loop: false, kind: 'composite', note: c.note || '' } });
}

// ---------- write GLB ----------
for (const a of baseRoot.listAnimations()) {
  for (const s of a.listSamplers()) { s.getInput()?.dispose(); s.getOutput()?.dispose(); }
  a.dispose();
}
const buffer = baseRoot.listBuffers()[0];
const accCache = new Map();
function timesAccessor(times) {
  const key = times.join(',');
  if (accCache.has(key)) return accCache.get(key);
  const acc = baseDoc.createAccessor().setType('SCALAR').setArray(new Float32Array(times)).setBuffer(buffer);
  accCache.set(key, acc);
  return acc;
}
const TYPES = { translation: 'VEC3', rotation: 'VEC4', scale: 'VEC3' };
for (const [name, { clip }] of out) {
  const anim = baseDoc.createAnimation(name);
  for (const j of joints) {
    const jn = j.getName();
    for (const p of Object.keys(COMPONENTS)) {
      const tr = clip.tracks.get(jn)?.[p];
      // a joint the source never animates is written at rest, so clips can be switched safely
      const times = tr ? tr.times : [0];
      const values = tr ? tr.values : [rest.get(jn)[p]];
      const sampler = baseDoc.createAnimationSampler()
        .setInput(timesAccessor(times))
        .setOutput(baseDoc.createAccessor().setType(TYPES[p]).setArray(new Float32Array(values.flat())).setBuffer(buffer))
        .setInterpolation('LINEAR');
      anim.addSampler(sampler).addChannel(baseDoc.createAnimationChannel().setTargetNode(j).setTargetPath(p).setSampler(sampler));
    }
  }
}
baseRoot.getAsset().generator = 'Bala Kod animation library builder';
const glbPath = path.join(outDir, `${spec.name}.glb`);
await io.write(glbPath, baseDoc);

// ---------- write BVH ----------
// BVH rule: child = parent * T(offset) * Rz * Rx * Ry. Offsets are the rest translations, so the
// rotations written are the glTF local rotations themselves and world poses match the GLB exactly.
// Only bones whose translation moves (root, pelvis) get position channels.
function quatToZXY(q) {
  const [x, y, z, w] = q;
  const m = [
    [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
    [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
    [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
  ];
  const ex = Math.asin(Math.max(-1, Math.min(1, m[2][1])));
  const ey = Math.atan2(-m[2][0], m[2][2]);
  const ez = Math.atan2(-m[0][1], m[1][1]);
  const d = 180 / Math.PI;
  return [ez * d, ex * d, ey * d];
}
const unwrap = (prev, v) => (prev === undefined ? v : v.map((a, i) => { let b = a; while (b - prev[i] > 180) b -= 360; while (b - prev[i] < -180) b += 360; return b; }));
const movers = new Set();
for (const { clip } of out.values()) {
  for (const [j, tr] of clip.tracks) {
    if (tr.translation && tr.translation.values.some((v) => !close(v, rest.get(j).translation, 1e-5))) movers.add(j);
  }
}
movers.add(joints[0].getName());
const skelRoot = joints.find((n) => !joints.includes(n.getParentNode()));
const order = [];
let hier = 'HIERARCHY\n';
function emit(node, depth) {
  const pad = '  '.repeat(depth);
  const name = node.getName();
  const off = (depth === 0 ? rest.get(name).translation : rest.get(name).translation).map((v) => (v * BVH_SCALE).toFixed(6));
  const pos = movers.has(name);
  order.push({ name, pos });
  hier += `${pad}${depth === 0 ? 'ROOT' : 'JOINT'} ${name}\n${pad}{\n${pad}  OFFSET ${off.join(' ')}\n`;
  hier += `${pad}  CHANNELS ${pos ? '6 Xposition Yposition Zposition ' : '3 '}Zrotation Xrotation Yrotation\n`;
  const kids = node.listChildren().filter((c) => joints.includes(c));
  if (kids.length) kids.forEach((k) => emit(k, depth + 1));
  else {
    const t = rest.get(name).translation;
    const len = Math.max(Math.hypot(...t) * 0.5, 0.01) * BVH_SCALE;
    hier += `${pad}  End Site\n${pad}  {\n${pad}    OFFSET 0.000000 ${len.toFixed(6)} 0.000000\n${pad}  }\n`;
  }
  hier += `${pad}}\n`;
}
emit(skelRoot, 0);
const bvhDir = path.join(outDir, 'bvh');
fs.rmSync(bvhDir, { recursive: true, force: true });
fs.mkdirSync(bvhDir, { recursive: true });
for (const [name, { clip }] of out) {
  const frames = Math.max(1, Math.round(clip.length * FPS)) + 1;
  const prevE = {};
  let body = `MOTION\nFrames: ${frames}\nFrame Time: ${(1 / FPS).toFixed(6)}\n`;
  for (let f = 0; f < frames; f++) {
    const t = Math.min(f / FPS, clip.length);
    const row = [];
    for (const { name: j, pos } of order) {
      if (pos) row.push(...sampleClip(clip, j, 'translation', t).map((v) => (v * BVH_SCALE).toFixed(5)));
      const e = unwrap(prevE[j], quatToZXY(normq(sampleClip(clip, j, 'rotation', t))));
      prevE[j] = e;
      row.push(...e.map((v) => v.toFixed(5)));
    }
    body += row.join(' ') + '\n';
  }
  fs.writeFileSync(path.join(bvhDir, `${name}.bvh`), hier + body);
}

// ---------- manifest ----------
// BVH has no scale channel, so a clip that scales bones (a grow-in or pop effect) plays at full size there.
const scalesBones = (clip) => [...clip.tracks.values()].some((t) => t.scale && t.scale.values.some((v) => v.some((x) => Math.abs(x - 1) > 1e-3)));
const list = [...out].map(([name, { clip, meta }]) => {
  const src = meta.source.split('+').map((s) => sourceInfo[s]);
  return {
    name, length: +clip.length.toFixed(3), loop: meta.loop, kind: meta.kind, source: meta.source,
    from: meta.from, author: [...new Set(src.map((s) => s.author))].join(', '),
    license: [...new Set(src.map((s) => s.license))].join(', '), note: meta.note || undefined,
    scales_bones: scalesBones(clip) || undefined,
  };
}).sort((a, b) => a.name.localeCompare(b.name));
fs.writeFileSync(path.join(outDir, 'clips.json'), JSON.stringify({
  set: spec.name, title: spec.title, category: spec.category, fps: FPS, units: 'metres (GLB/FBX), centimetres (BVH)',
  up_axis: 'Y (GLB, BVH)', joints: joints.length, clips: list,
}, null, 2) + '\n');
let md = `# ${spec.title}: clips\n\nGenerated by \`library/tools/build.mjs\`. ${list.length} clips, ${joints.length} joints.\n\n`;
md += '| Clip | Seconds | Loop | Made from | Author | License |\n|---|---|---|---|---|---|\n';
for (const c of list) md += `| ${c.name} | ${c.length.toFixed(2)} | ${c.loop ? 'yes' : ''} | ${c.kind === 'original' ? 'original' : c.from} | ${c.author} | ${c.license} |\n`;
const scaled = list.filter((c) => c.scales_bones).map((c) => c.name);
if (scaled.length) md += `\nThese clips scale bones, which BVH cannot store, so their BVH copies play at full size: ${scaled.join(', ')}. GLB and FBX keep the scale.\n`;
fs.writeFileSync(path.join(outDir, 'CLIPS.md'), md);

console.log(`${spec.name}: ${out.size} clips, ${joints.length} joints -> ${path.relative(ROOT, glbPath)}, ${out.size} BVH files`);
