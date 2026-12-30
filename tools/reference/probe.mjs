// Makes the file of the self-test: armatures with made-up numbers that use everything the format has (what the usual examples leave out as well).
// node probe.mjs <out folder>   writes probe_ske.json and probe_tex.json. The numbers are the same every time.
import fs from 'node:fs';
import path from 'node:path';

let seed = 12345;
const rnd = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; };
const num = (a, b, d = 2) => Number((a + rnd() * (b - a)).toFixed(d));
const pick = (list) => list[Math.floor(rnd() * list.length)];
const some = (p) => rnd() < p;
const turn = (o) => { const r = num(-170, 170); return { ...o, skX: r, skY: some(0.3) ? r + num(-30, 30) : r }; };
const at = (x, y, s = 1) => turn({ x: num(-x, x), y: num(-y, y), scX: num(0.6, 1.4) * s, scY: num(0.6, 1.4) });

/// The way from one key to the next.
const ease = () => pick([{}, { tweenEasing: 0 }, { tweenEasing: 0 }, { tweenEasing: num(-1, -0.1) }, { tweenEasing: num(0.1, 1) }, { tweenEasing: num(1.1, 2) }, { curve: [num(0, 0.6), num(0, 1), num(0.4, 1), num(0, 1)] }, { curve: [num(0, 1), 0, num(0, 1), 1.3] }]);
const keys = (frames, make) => {
  const list = [];
  let left = frames;
  while (left > 0) {
    const d = Math.min(left, 2 + Math.floor(rnd() * 9));
    list.push({ duration: d, ...ease(), ...make(list.length) });
    left -= d;
  }
  list.push({ duration: 0, ...(some(0.5) ? list[0] : make(9)), ...{ duration: 0 } });
  return list;
};
const colour = () => ({ aM: Math.round(num(20, 100)), rM: Math.round(num(0, 100)), gM: Math.round(num(0, 100)), bM: Math.round(num(0, 100)), rO: Math.round(num(-90, 90)), gO: Math.round(num(-90, 90)), bO: Math.round(num(-90, 90)) });
const boneKeys = (name, frames) => ({
  name,
  ...(some(0.7) && { translateFrame: keys(frames, () => ({ x: num(-30, 30), y: num(-30, 30) })) }),
  ...(some(0.9) && { rotateFrame: keys(frames, () => ({ rotate: num(-170, 170), ...(some(0.3) && { skew: num(-20, 20) }), ...(some(0.3) && { clockwise: pick([1, -1, 2]) }) })) }),
  ...(some(0.6) && { scaleFrame: keys(frames, () => ({ x: num(0.4, 1.6), y: num(some(0.1) ? -1.2 : 0.4, 1.6) })) }),
});
const image = (name) => ({ name, transform: at(20, 10), ...(some(0.5) && { pivot: { x: num(0, 1), y: num(0, 1) } }) });
const names = ['a', 'b', 'c', 'd'];

const inv = (m) => { const d = m[0] * m[3] - m[1] * m[2]; return [m[3] / d, -m[1] / d, -m[2] / d, m[0] / d, (m[2] * m[5] - m[3] * m[4]) / d, (m[1] * m[4] - m[0] * m[5]) / d]; };
/// A sheet of w by h pictures of squares; with `on` its points hang on those bones.
function mesh(name, nx, ny, w, h, on, count) {
  const vertices = [], uvs = [], triangles = [], weights = [];
  for (let y = 0; y <= ny; y++) for (let x = 0; x <= nx; x++) {
    vertices.push(num(0, 6) + x / nx * w - w / 2, num(0, 6) + y / ny * h - h / 2);
    uvs.push(Number((x / nx).toFixed(4)), Number((y / ny).toFixed(4)));
    if (on) {
      const k = 1 + Math.floor(rnd() * Math.min(3, on.length)), start = Math.floor(rnd() * on.length);
      weights.push(k);
      for (let i = 0; i < k; i++) weights.push(on[(start + i) % on.length], Number((1 / k).toFixed(4)));
    }
  }
  for (let y = 0; y < ny; y++) for (let x = 0; x < nx; x++) { const i = y * (nx + 1) + x; triangles.push(i, i + 1, i + nx + 1, i + 1, i + nx + 2, i + nx + 1); }
  const m = { type: 'mesh', name, width: w, height: h, vertices, uvs, triangles, edges: [], userEdges: [], path: pick(names) };
  if (on) {
    m.weights = weights;
    m.slotPose = [1, 0, 0, 1, num(-9, 9), num(-9, 9)];
    m.bonePose = on.flatMap((b) => { const r = num(-3, 3); return [b, Math.cos(r), Math.sin(r), -Math.sin(r), Math.cos(r), num(-60, 60), num(-60, 60)].map((v) => Number(v.toFixed(4))); });
  }
  return m;
}
const moves = (n) => () => { const offset = Math.floor(rnd() * n); return some(0.2) ? {} : { offset, vertices: Array.from({ length: Math.ceil(rnd() * (n - offset)) }, () => num(-25, 25)) }; };

const armatures = [];

// Bones of every kind, IK, meshes, order, events, a part inside
{
  const bone = [{ name: 'root', length: 40, transform: { x: 5, y: -8 } }], n = 14;
  for (let i = 1; i < n; i++) {
    const b = { name: `b${i}`, parent: i < 3 ? 'root' : `b${Math.floor(rnd() * i / 1.3) || 1}`, length: num(20, 60), transform: at(50, 50, some(0.25) ? -1 : 1) };
    if (some(0.25)) b.inheritRotation = false;
    if (some(0.25)) b.inheritScale = false;
    if (some(0.15)) b.inheritTranslation = false;
    if (some(0.3)) b.inheritReflection = false;
    bone.push(b);
  }
  bone.push({ name: 'arm', parent: 'b1', length: 60, transform: { x: 20, y: 10, skX: 30, skY: 30 } }, { name: 'hand', parent: 'arm', length: 50, transform: { x: 60, skX: 40, skY: 40 } }, { name: 'goal', parent: 'root', transform: { x: 70, y: 60 } }, { name: 'eye', parent: 'b2', length: 20, transform: { x: 5, y: 9, scX: -1 } });
  const ik = [{ name: 'reach', bone: 'hand', target: 'goal', chain: 1, bendPositive: false, weight: 0.8 }, { name: 'look', bone: 'eye', target: 'goal', weight: 0.6 }];
  const slot = [], first = [], second = [];
  for (let i = 1; i < n; i++) {
    const name = `s${i}`;
    slot.push({ name, parent: `b${i}`, ...(some(0.3) && { color: colour() }), ...(some(0.4) && { blendMode: pick(['add', 'multiply', 'screen', 'erase', 'overlay']) }) });
    first.push({ name, display: [image(pick(names)), i % 4 === 1 ? mesh(`m${i}`, 2, 3, 60, 80) : image(pick(names)), i % 5 === 2 ? mesh(`w${i}`, 3, 2, 70, 50, [1, 3, 5, i]) : null].filter((d, k) => d || k === 1) });
    if (i % 3 === 0) second.push({ name, display: [null, image('d')] });
  }
  slot.push({ name: 'part', parent: 'hand', displayIndex: 0 }, { name: 'box', parent: 'eye' });
  first.push({ name: 'part', display: [{ type: 'armature', name: 'wheel', transform: at(10, 10) }, { type: 'armature', name: 'wheel2', path: 'wheel', transform: at(10, 10), actions: [{ gotoAndPlay: 'fast' }] }] }, { name: 'box', display: [{ type: 'boundingBox', name: 'box', subType: 'rectangle', width: 50, height: 20, transform: { x: 9 } }] });
  const animation = ['one', 'two', 'three'].map((name, k) => {
    const duration = [30, 24, 40][k], a = { name, duration, playTimes: [0, 1, 3][k], fadeInTime: 0.2, bone: [], slot: [], ffd: [], ik: [] };
    if (k === 2) a.scale = 1.5;
    for (const b of bone) if (some(0.7)) a.bone.push({ ...boneKeys(b.name, duration), ...(some(0.2) && { scale: 1.5 }), ...(some(0.2) && { offset: 0.25 }) });
    for (const s of slot) if (some(0.5)) a.slot.push({ name: s.name, ...(some(0.6) && { displayFrame: keys(duration, () => ({ value: pick([0, 1, 1, 2, -1]), ...(some(0.3) && { actions: [{ gotoAndPlay: 'fast' }] }) })) }), ...(some(0.6) && { colorFrame: keys(duration, () => ({ value: colour() })) }) });
    for (const s of first) for (const d of s.display) if (d && d.type === 'mesh' && some(0.7)) a.ffd.push({ name: d.name, slot: s.name, frame: keys(duration, moves(d.vertices.length)) });
    a.ik.push({ name: 'reach', frame: keys(duration, () => ({ bendPositive: some(0.5), weight: num(0, 1) })) });
    a.zOrder = { frame: keys(duration, () => (some(0.3) ? {} : { zOrder: [1, 3, 4, -2, 9, 1] })) };
    a.frame = [{ duration: 4, events: [{ name: 'begin' }] }, { duration: 7, sound: 'bang' }, { duration: 13, events: [{ name: 'step', bone: 'b3', ints: [k, 7], floats: [1.5], strings: ['left'] }, { name: 'again', slot: 's2' }] }, { duration: 0, events: [{ name: 'last' }] }];
    return a;
  });
  armatures.push({ type: 'Armature', name: 'bones', frameRate: 30, bone, ik, slot, skin: [{ name: '', slot: first }, { name: 'winter', slot: second }], animation, defaultActions: [{ gotoAndPlay: 'one' }] });
}
armatures.push({
  type: 'Armature', name: 'wheel', frameRate: 24, bone: [{ name: 'hub' }, { name: 'rim', parent: 'hub', transform: { x: 12 } }], slot: [{ name: 'hub', parent: 'hub' }, { name: 'rim', parent: 'rim' }],
  skin: [{ name: '', slot: [{ name: 'hub', display: [image('a')] }, { name: 'rim', display: [image('b'), image('c')] }] }],
  animation: [{ name: 'slow', duration: 24, playTimes: 0, bone: [boneKeys('hub', 24)] }, { name: 'fast', duration: 6, playTimes: 2, bone: [{ name: 'hub', rotateFrame: [{ duration: 6, tweenEasing: 0, clockwise: 1 }, { duration: 0 }] }], slot: [{ name: 'rim', displayFrame: [{ duration: 3 }, { duration: 3, value: 1 }] }] }],
  defaultActions: [{ gotoAndPlay: 'slow' }],
});

// Paths
const curveLength = (p) => { let l = 0, x = p[0], y = p[1]; for (let i = 1; i <= 400; i++) { const t = i / 400, u = 1 - t, f = (k) => u * u * u * p[k] + 3 * u * u * t * p[2 + k] + 3 * u * t * t * p[4 + k] + t * t * t * p[6 + k]; l += Math.hypot(f(0) - x, f(1) - y); x = f(0); y = f(1); } return l; };
let count = 0;
for (const rotateMode of ['tangent', 'chain', 'chainScale']) for (const spacingMode of ['length', 'percent', 'fixed']) {
  const closed = count % 2 === 1, constantSpeed = count % 3 !== 2, points = 4, vertices = [], onBones = count === 4 || count === 7;
  for (let i = 0; i < points; i++) {
    const a = i / points * (closed ? 2 : 1.4) * Math.PI, r = num(80, 130), x = Math.cos(a) * r, y = Math.sin(a) * r, hx = -Math.sin(a) * 45, hy = Math.cos(a) * 45;
    vertices.push(x - hx, y - hy, x, y, x + hx, y + hy);
  }
  const v = vertices.map((k) => Number(k.toFixed(2))), lengths = [];
  for (let i = 0, l = 0; i < points - (closed ? 0 : 1); i++) { const p = [2, 3, 4, 5, 6, 7, 8, 9].map((k) => v[(i * 6 + k) % v.length]); l += curveLength(p); lengths.push(Number(l.toFixed(2))); }
  const bone = [{ name: 'root' }, { name: 'way', parent: 'root', transform: at(30, 30, count === 5 ? -1 : 1) }, { name: 'way2', parent: 'root', transform: at(30, 30) }];
  for (let i = 0; i < 5; i++) bone.push({ name: `c${i}`, parent: i ? `c${i - 1}` : 'root', length: num(25, 40), transform: { x: i ? 32 : 0, skX: 12, skY: 12 } });
  const d = { type: 'path', name: 'track', closed, constantSpeed, vertices: v, lengths };
  if (onBones) {
    const m = mesh('x', 1, 1, 1, 1, [1, 2]);
    d.slotPose = m.slotPose;
    d.bonePose = m.bonePose;
    d.weights = Array.from({ length: v.length / 2 }, (_, i) => (i % 3 ? [1, 1 + i % 2, 1] : [2, 1, 0.5, 2, 0.5])).flat();
  }
  const duration = 24;
  armatures.push({
    type: 'Armature', name: `path${count}`, frameRate: 24, bone, slot: [{ name: 'track', parent: 'way' }, ...[0, 1, 2, 3, 4].map((i) => ({ name: `c${i}`, parent: `c${i}` }))],
    path: [{ name: 'follow', target: 'track', bones: ['c0', 'c1', 'c2', 'c3', 'c4'], rotateMode, spacingMode, positionMode: count % 2 ? 'fixed' : 'percent', position: count % 2 ? 40 : 0.15, spacing: spacingMode === 'percent' ? 0.1 : spacingMode === 'fixed' ? 30 : 4, rotateOffset: count % 4 === 3 ? 25 : 0, rotateMix: count === 6 ? 0.5 : 1, translateMix: count === 8 ? 0.7 : 1 }],
    skin: [{ name: '', slot: [{ name: 'track', display: [d] }, ...[0, 1, 2, 3, 4].map((i) => ({ name: `c${i}`, display: [{ name: 'b', transform: { x: 14 } }] }))] }],
    animation: [{ name: 'go', duration, playTimes: 0, bone: [boneKeys('way', duration), { name: 'way2', rotateFrame: keys(duration, () => ({ rotate: num(-60, 60) })) }] }],
  });
  count++;
}

// Surfaces, how visible things are, z, animations made of others
{
  const grid = (nx, ny, w, h) => { const v = []; for (let y = 0; y <= ny; y++) for (let x = 0; x <= nx; x++) v.push(num(-9, 9) + (x / nx - 0.5) * w, num(-9, 9) + (y / ny - 0.5) * h); return v; };
  const bone = [
    { name: 'root', transform: { x: 10, y: 5, skX: 8, skY: 8 } },
    { name: 'sheet', type: 'surface', parent: 'root', segmentX: 3, segmentY: 2, vertices: grid(3, 2, 300, 260), alpha: 0.9 },
    { name: 'inner', type: 'surface', parent: 'sheet', segmentX: 2, segmentY: 2, vertices: grid(2, 2, 520, 300) },
    { name: 'on', parent: 'sheet', length: 30, transform: at(120, 120), alpha: 0.5 },
    { name: 'far', parent: 'inner', length: 30, transform: { x: 520, y: 40, skX: 20, skY: 20 } },
    { name: 'left', parent: 'inner', transform: { x: -480, y: -60, skX: 50, skY: 50, scX: 1.2 } },
    { name: 'up', parent: 'inner', transform: { x: 30, y: -610 }, inheritRotation: false },
    { name: 'down', parent: 'sheet', transform: { x: -70, y: 420 }, inheritScale: false },
    { name: 'out', parent: 'sheet', transform: { x: 1400, y: 10, skX: 10, skY: 10 } },
    { name: 'tip', parent: 'far', transform: at(20, 20) },
  ];
  const slot = bone.map((b, i) => ({ name: `z${i}`, parent: b.name, ...(i % 3 === 0 && { alpha: 0.8 }), ...(i % 4 === 2 && { zIndex: 3 }) }));
  const displays = slot.map((s, i) => ({ name: s.name, display: [i === 1 || i === 2 ? mesh(`k${i}`, 3, 3, i === 1 ? 380 : 900, 380) : image(pick(names))] }));
  const value = (a, b) => (f) => keys(f, () => ({ value: num(a, b) }));
  const curveOf = (name, type, make, x) => ({ name, type, ...(x !== undefined && { x }), frame: make });
  const animation = [
    { name: 'bend', duration: 24, playTimes: 0, timeline: [
      { name: 'sheet', type: 50, frame: keys(24, () => { const m = moves(24)(); return { offset: m.offset || 0, value: m.vertices || [] }; }) },
      { name: 'inner', type: 50, frame: keys(24, () => ({ value: Array.from({ length: 18 }, () => num(-20, 20)) })) },
      curveOf('sheet', 60, value(0.2, 1)(24)), curveOf('tip', 60, value(0, 1)(24)), curveOf('z1', 24, value(0, 1)(24)), curveOf('z4', 24, value(0, 1)(24)),
      { name: 'z2', type: 23, frame: keys(24, () => ({ value: Math.round(num(-3, 6)) })) }, { name: 'z5', type: 23, frame: keys(24, () => ({ value: Math.round(num(-3, 6)) })) },
      { name: 'k1', type: 22, frame: keys(24, () => ({ value: Array.from({ length: 32 }, () => num(-9, 9)) })) },
      { name: 'on', type: 11, frame: keys(24, () => ({ x: num(-40, 40), y: num(-40, 40) })) }, { name: 'on', type: 12, frame: keys(24, () => ({ x: num(-90, 90), y: num(-9, 9) })) }, { name: 'far', type: 13, frame: keys(24, () => ({ x: num(0.5, 2), y: num(0.5, 2) })) },
      { name: 'z3', type: 21, frame: keys(24, () => ({ value: colour() })) },
    ] },
    { name: 'mix', type: 'tree', duration: 30, playTimes: 0, timeline: [curveOf('leaning', 40, value(0, 1)(30)), { name: 'leaning', type: 42, frame: keys(30, () => ({ x: num(-1, 1), y: 0 })) }, curveOf('bend', 40, value(0, 1)(30)), curveOf('bend', 41, value(0, 1)(30))] },
    { name: 'leaning', type: 'tree', blendType: '1D', duration: 10, playTimes: 0, timeline: [curveOf('lean_a', 40, value(0, 1)(10), -1), curveOf('lean_b', 40, value(0, 1)(10), 0), curveOf('lean_c', 40, value(0, 1)(10), 1)] },
    ...['lean_a', 'lean_b', 'lean_c'].map((name) => ({ name, duration: 10, playTimes: 0, timeline: [{ name: 'root', type: 12, frame: keys(10, () => ({ x: num(-40, 40), y: 0 })) }, { name: 'inner', type: 50, frame: keys(10, () => ({ value: Array.from({ length: 18 }, () => num(-30, 30)) })) }] })),
  ];
  armatures.push({ type: 'Armature', name: 'sheets', frameRate: 24, bone, slot, skin: [{ name: '', slot: displays }], animation });
}
const file = { frameRate: 24, name: 'probe', version: '5.6', compatibleVersion: '5.5', armature: armatures };

// The older way to write animations
const old = { frameRate: 24, name: 'probe_old', version: '4.0', armature: [{ type: 'Armature', name: 'old', frameRate: 24,
  bone: [{ name: 'root' }, { name: 'a', parent: 'root', length: 40, transform: at(40, 40) }, { name: 'b', parent: 'a', length: 40, transform: at(40, 40) }, { name: 'c', parent: 'b', transform: at(40, 40), inheritScale: 0 }],
  slot: [{ name: 'a', parent: 'a', displayIndex: 0 }, { name: 'b', parent: 'b', displayIndex: 0, blendMode: 'add' }, { name: 'c', parent: 'c', displayIndex: 0 }],
  skin: [{ name: '', slot: [{ name: 'a', display: [image('a'), image('b')] }, { name: 'b', display: [image('c')] }, { name: 'c', display: [image('d')] }] }],
  animation: ['walk', 'hit'].map((name, k) => ({ name, duration: 20, playTimes: k, fadeInTime: 0.1,
    frame: [{ duration: 5 }, { duration: 15, event: 'step', sound: 'tap' }],
    bone: ['a', 'b', 'c'].map((b) => ({ name: b, frame: keys(20, (i) => ({ transform: at(20, 20), ...(some(0.3) && { tweenRotate: pick([1, -1]) }), ...(i === 1 && b === 'a' && { event: 'hinge' }) })) })),
    slot: [{ name: 'a', frame: keys(20, () => ({ displayIndex: pick([0, 1, -1]), color: colour() })) }],
  })),
}] };

const tex = (name) => ({ name, imagePath: 'probe_tex.png', width: 128, height: 64, SubTexture: [{ name: 'a', x: 0, y: 0, width: 30, height: 20 }, { name: 'b', x: 32, y: 0, width: 20, height: 40, rotated: true }, { name: 'c', x: 60, y: 0, width: 24, height: 24, frameX: -3, frameY: -4, frameWidth: 32, frameHeight: 34 }, { name: 'd', x: 90, y: 0, width: 16, height: 30, rotated: true, frameX: -1, frameY: -2, frameWidth: 20, frameHeight: 34 }] });
const out = process.argv[2];
fs.mkdirSync(out, { recursive: true });
for (const f of [file, old]) {
  fs.writeFileSync(path.join(out, `${f.name}_ske.json`), JSON.stringify(f));
  fs.writeFileSync(path.join(out, `${f.name}_tex.json`), JSON.stringify(tex(f.name)));
}
