// Loads a GLB with three.js (the most used web 3D engine) and plays every clip once.
// Usage: node library/tools/test_threejs.mjs <file.glb> <clips.json>
// Node has no image decoder, so textures are removed in memory first; meshes, skins and clips stay as they are.
import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { NodeIO } from '@gltf-transform/core';
import fs from 'fs';
const io = new NodeIO();
const doc = await io.read(process.argv[2]);
const textures = doc.getRoot().listTextures().length;
for (const t of doc.getRoot().listTextures()) t.dispose();
const buf = Buffer.from(await io.writeBinary(doc));
const ab = buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
const clips = JSON.parse(fs.readFileSync(process.argv[3])).clips;
new GLTFLoader().parse(ab, '', (gltf) => {
  const scene = gltf.scene, mixer = new THREE.AnimationMixer(scene);
  let skinned = 0; const bones = new Set();
  scene.traverse(o => { if (o.isSkinnedMesh) { skinned++; o.skeleton.bones.forEach(b => bones.add(b)); } });
  const byName = new Map(gltf.animations.map(a => [a.name, a]));
  let bad = 0;
  for (const c of clips) {
    const a = byName.get(c.name);
    if (!a) { console.log('missing', c.name); bad++; continue; }
    if (Math.abs(a.duration - c.length) > 0.02) { console.log('length', c.name, a.duration, c.length); bad++; }
    const act = mixer.clipAction(a); act.reset().play(); mixer.setTime(a.duration * 0.5); scene.updateMatrixWorld(true);
    for (const b of bones) {
      if (!b.matrixWorld.elements.every(Number.isFinite)) { console.log('NaN', c.name, b.name); bad++; break; }
    }
    act.stop();
  }
  console.log(`three.js r${THREE.REVISION}: ${gltf.animations.length} clips, ${skinned} skinned mesh parts, ${bones.size} bones checked, ${textures} textures left out, problems ${bad}`);
  if (bad) process.exit(1);
}, (e) => { console.error('load error', e); process.exit(1); });
