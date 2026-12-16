// Checks a GLB against the official glTF 2.0 validator (Khronos). Exit code 1 on errors.
// Usage: node library/tools/validate.mjs <file.glb>
import { createRequire } from 'module';
const require = createRequire(import.meta.url);
const validator = require('gltf-validator');
import fs from 'fs';
const data = new Uint8Array(fs.readFileSync(process.argv[2]));
const r = await validator.validateBytes(data, { maxIssues: 50 });
console.log('errors', r.issues.numErrors, 'warnings', r.issues.numWarnings, 'infos', r.issues.numInfos);
for (const m of r.issues.messages.filter(m=>m.severity<=1).slice(0,15)) console.log(m.severity, m.code, m.message, m.pointer);
console.log('animations', r.info.animationCount, 'nodes', r.info.nodeCount);
if (r.issues.numErrors) process.exit(1);
