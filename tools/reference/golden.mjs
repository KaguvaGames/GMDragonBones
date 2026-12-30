// Reference results for the self-test: plays a file with the official JavaScript runtime and writes down what it did.
//   node golden.mjs <checkout of github.com/DragonBones/DragonBonesJS> <name_ske.json> <out.golden.json> [most animations]
// A few things are done in another way on purpose; they are changed in the runtime before it runs (see `changes`), each with its reason.
import fs from 'node:fs';
import path from 'node:path';
import { load } from './runtime.mjs';

const changes = [
  // The runtime fades alpha and z from 0 (so a slot goes dark while an animation fades in). Here they fade from the setup value.
  ['alphaTarget._alpha += this._result * blendWeight;', 'alphaTarget._alpha += (this._result - blendState._base) * blendWeight;'],
  ['alphaTarget._alpha = this._result * blendWeight;', 'blendState._base = alphaTarget._boneData ? alphaTarget._boneData.alpha : alphaTarget._slotData.alpha; alphaTarget._alpha = this._result * blendWeight + blendState._base * (1 - blendWeight);'],
  ['slot._zIndex += this._result * blendWeight;', 'slot._zIndex += (this._result - slot._slotData.zIndex) * blendWeight;'],
  ['slot._zIndex = this._result * blendWeight;', 'slot._zIndex = this._result * blendWeight + slot._slotData.zIndex * (1 - blendWeight);'],
  // Two ways to name the points of a mesh meant that an animation that moves them and one that does not never knew of each other.
  ['BlendState.SLOT_DEFORM, displayFrame.rawDisplayData!.name, slot)', 'BlendState.SLOT_DEFORM, slot.name + "/" + i, slot)'],
  ['BlendState.SLOT_DEFORM, slot.name, slot)', 'BlendState.SLOT_DEFORM, slot.name + "/" + i, slot)'],
  // At the end of an animation the shape of its meshes jumped back when another one was mixed in.
  [`if (timeline.playState <= 0) {
                        const blendState = timeline.target as BlendState;
                        timeline.update(time);
`, `{
                        const blendState = timeline.target as BlendState;
                        if (timeline.playState <= 0) timeline.update(time);
`],
  // An animation that fades out leaves order and IK to the one that comes.
  ['this._zOrderTimeline !== null && this._zOrderTimeline.playState <= 0', 'this._zOrderTimeline !== null && this._fadeState <= 0 && this._zOrderTimeline.playState <= 0'],
  [`const timeline = this._constraintTimelines[i];
                    if (timeline.playState <= 0) {`, `const timeline = this._constraintTimelines[i];
                    if (this._fadeState <= 0 && timeline.playState <= 0) {`],
  // The colours of an animation that was over stopped fading halfway.
  [`const timeline = this._slotTimelines[i];
                        if (timeline.playState <= 0) {`, `const timeline = this._slotTimelines[i];
                        {`],
  // Animations that actions start hold still while they fade, or not, as those that the game starts.
  ['this.pauseFadeOut = true;', 'this.pauseFadeOut = !!globalThis.held;'],
  ['this.pauseFadeIn = true;', 'this.pauseFadeIn = !!globalThis.held;'],
  // The order of the slots was lost once a z had been changed.
  ['this._slots[i]._setZOrder(i); // ', ''],
  // While nothing moved, an IK or path that counts for less than 1 was added again to its own result at every update, and crept to the end.
  [`this._localDirty = false;

                if (this._transformDirty || (this._parent !== null && this._parent._childrenTransformDirty)) {`, `this._localDirty = false;

                {`],
  ['if (this._root._childrenTransformDirty) {', 'if (true) {'],
  ['if (!isPathVerticeDirty && !this.dirty) {', 'if (false) {'],
  // Only half of the points of a path were taken to the world, and the last piece of a closed one had none.
  ['for (let i = 0, iV = pathVertexOffset; i < pathVertexCount; i += 2)', 'for (let i = 0, iV = pathVertexOffset; i < pathVertexCount * 2; i += 2)'],
  ['for (let i = offset, iW = start; i < count; i += 2)', 'for (let i = offset, iW = start; i < offset + count; i += 2)'],
  // Bones that would be past the end of an open path stay at its end (they kept the place of the bone before, or none).
  [`} else if (p < 0) {
                    continue;
                } else if (p > pathLength) {
                    continue;
                }`, `} else p = Math.min(Math.max(p, 0), pathLength);`],
  [`else if (position < 0) {
                        //TODO
                        continue;
                    }
                    else if (position > pathLength) {
                        //TODO
                        continue;
                    }`, 'else position = Math.min(Math.max(position, 0), pathLength);'],
];

const [, , repo, file, out, most] = process.argv;
const db = await load(repo, changes);
const { DragonBones, BaseFactory, Armature, Slot, TextureAtlasData, TextureData, BaseObject, GeometryData } = db;
console.info = () => {};

class Atlas extends TextureAtlasData {
  static toString() { return '[Atlas]'; }
  createTexture() { return BaseObject.borrowObject(Texture); }
}
class Texture extends TextureData { static toString() { return '[Texture]'; } }
class Proxy {
  dbInit(a) { this.armature = a; }
  dbClear() {}
  dbUpdate() {}
  dispose() {}
  hasDBEventListener() { return true; }
  dispatchDBEvent(type, e) { heard.push([type, e]); }
  addDBEventListener() {}
  removeDBEventListener() {}
}
class MySlot extends Slot {
  static toString() { return '[MySlot]'; }
  _initDisplay() {} _disposeDisplay() {} _onUpdateDisplay() {} _addDisplay() {} _replaceDisplay() {} _removeDisplay() {} _updateZOrder() {}
  _updateVisible() {} _updateBlendMode() {} _updateColor() {} _updateFrame() {} _updateMesh() {} _identityTransform() {}
  _updateTransform() { this.updateGlobalTransform(); }
}
class Factory extends BaseFactory {
  _buildTextureAtlasData(a) { return a || BaseObject.borrowObject(Atlas); }
  _buildArmature(p) {
    const a = BaseObject.borrowObject(Armature), proxy = new Proxy();
    a.init(p.armature, proxy, proxy, this._dragonBones);
    return a;
  }
  _buildSlot(p, data, armature) {
    const s = BaseObject.borrowObject(MySlot);
    s.init(data, armature, { raw: 1 }, { mesh: 1 });
    return s;
  }
}
let heard = [];
const machine = new DragonBones({ dispatchDBEvent() {}, hasDBEventListener() { return false; } });
const factory = new Factory();
factory._dragonBones = machine;

const read = (f) => JSON.parse(fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, ''));
const json = read(file);
const base = file.replace('_ske.json', '');
const data = factory.parseDragonBonesData(json, 'it');
for (const f of [`${base}_tex.json`, ...[0, 1, 2, 3].map((i) => `${base}_tex_${i}.json`)]) if (fs.existsSync(f)) factory.parseTextureAtlasData(read(f), null, 'it');

const r = (v) => Math.round(v * 1e5) / 1e5;

function points(s, d) {
  const geo = s._geometryData, m = s.globalTransformMatrix;
  if (!geo) {
    const t = s._textureData;
    if (!t) return null;
    const k = t.parent.scale, w = (t.rotated ? t.region.height : t.region.width) * k, h = (t.rotated ? t.region.width : t.region.height) * k, px = s._pivotX, py = s._pivotY;
    return [[-px, -py], [w - px, -py], [w - px, h - py], [-px, h - py]].flatMap(([x, y]) => [m.a * x + m.c * y + m.tx, m.b * x + m.d * y + m.ty]);
  }
  const { intArray, floatArray } = geo.data, n = intArray[geo.offset], move = s._displayFrame.deformVertices, moved = move.length > 0 && geo.inheritDeform, res = [];
  const at = (i) => (intArray[i] < 0 ? intArray[i] + 65536 : intArray[i]);
  if (geo.weight) {
    const bones = s._geometryBones;
    let iB = geo.weight.offset + 2 + bones.length, iV = at(geo.weight.offset + 1), iF = 0;
    for (let i = 0; i < n; i++) {
      let gx = 0, gy = 0;
      for (let c = intArray[iB++]; c > 0; c--) {
        const b = bones[intArray[iB++]].globalTransformMatrix, w = floatArray[iV++];
        let x = floatArray[iV++], y = floatArray[iV++];
        if (moved) { x += move[iF++]; y += move[iF++]; }
        gx += (b.a * x + b.c * y + b.tx) * w;
        gy += (b.b * x + b.d * y + b.ty) * w;
      }
      res.push(gx, gy);
    }
    return res;
  }
  const o = at(geo.offset + 2), surface = s._parent._boneData.type !== 0;
  for (let i = 0; i < n * 2; i += 2) {
    let x = floatArray[o + i], y = floatArray[o + i + 1];
    if (moved) { x += move[i]; y += move[i + 1]; }
    const q = surface ? s._parent._getGlobalTransformMatrix(x, y) : m;
    res.push(q.a * x + q.c * y + q.tx, q.b * x + q.d * y + q.ty);
  }
  return res;
}

/// What an armature looks like: bones, and what each slot shows from back to front.
function snap(a, full) {
  const index = new Map(a.armatureData.sortedSlots.map((s, i) => [s.name, i]));
  const bones = a.armatureData.sortedBones.flatMap(({ name }) => { const m = a.getBone(name).globalTransformMatrix; return [m.a, m.b, m.c, m.d, m.tx, m.ty].map(r); });
  const slots = a.getSlots().map((s) => {
    const d = s._displayFrame ? s._displayFrame.rawDisplayData : null, c = s._colorTransform, o = { slot: index.get(s.name), shows: d ? d.name : '' };
    if (!d) return o;
    o.alpha = r(s._globalAlpha);
    o.colour = [c.alphaMultiplier, c.redMultiplier, c.greenMultiplier, c.blueMultiplier, c.alphaOffset, c.redOffset, c.greenOffset, c.blueOffset].map(r);
    if (s.childArmature) o.part = snap(s.childArmature, full);
    else if (full && (d.type === 0 || d.type === 2)) { const p = points(s, d); if (p) o.points = p.map(r); }
    return o;
  });
  return { bones, slots };
}

/// Moves an armature on, and the armatures its slots show (those that have just appeared stand at their start).
function advance(a, dt) {
  const was = new Set(a.getSlots().map((s) => s.childArmature));
  a.advanceTime(dt);
  for (const s of a.getSlots()) if (s.childArmature) advance(s.childArmature, was.has(s.childArmature) ? dt : 0);
}

const names = { start: 'start', loopComplete: 'loop', complete: 'complete', frameEvent: 'event', soundEvent: 'sound', fadeOutComplete: 'end' };
function run(armature, kind, animation, script, steps, every, dt = 1 / 30) {
  const a = factory.buildArmature(armature, 'it'), frames = [];
  heard = [];
  globalThis.held = script.some((x) => x[6]);
  advance(a, 0);
  machine.advanceTime(0);
  heard = [];
  for (let i = 0; i <= steps; i++) {
    for (const [at, op, ...args] of script) {
      if (at !== i) continue;
      const [name, times, mix, track, held] = args;
      if (op === 'play') {
        const c = a.animation.animationConfig;
        c.resetToPose = track === 0;
        c.animation = name;
        c.playTimes = times;
        c.fadeInTime = mix;
        c.layer = track;
        c.fadeOutMode = 1;   // the same layer
        c.pauseFadeIn = c.pauseFadeOut = !!held;
        a.animation.playConfig(c);
      }
      const st = a.animation.getStates().filter((s) => s.layer === (op === 'play' ? track : args[0]) && s._parent === null && s._fadeState <= 0).pop();
      if (op === 'speed') st.timeScale = args[1];
      if (op === 'weight') st.weight = args[1];
      if (op === 'time') st.currentTime = args[1];
      if (op === 'value') st.parameterX = args[1];
      if (op === 'stop' && st) st.fadeOut(args[1], false);
    }
    if (i === 0) continue;
    advance(a, dt);
    const events = [];
    machine.advanceTime(0);
    for (const [type, e] of heard) {
      if (!names[type]) continue;
      const own = type === 'frameEvent' || type === 'soundEvent';
      events.push(`${e.armature.name}:${names[type]}:${own ? e.name : e.animationState.name}${own ? `@${r(e.time)}` : ''}`);
    }
    heard = [];
    if (i % every === 0 || events.length) frames.push({ step: i, events, ...(i % every === 0 ? snap(a, frames.length % 3 === 0) : {}) });
  }
  // Not given back: a slot that is used again keeps the display number it had, and shows nothing.
  return { armature, kind, animation, script, steps, dt, frames };
}

const scenarios = [];
for (const name of data.armatureNames) {
  const arm = data.getArmature(name);
  let list = arm.animationNames;
  scenarios.push(run(name, 'setup', '', [], 1, 1));
  if (most && list.length > most) list = list.filter((_, i) => i % Math.ceil(list.length / most) === 0);
  for (const n of list) {
    const d = arm.getAnimation(n).duration;
    scenarios.push(run(name, 'loop', n, [[0, 'play', n, 0, 0, 0]], Math.max(8, Math.min(75, Math.ceil((d * 1.3 + 0.2) * 30))), 4));
  }
  if (!list.length) continue;
  const [a, b, c] = [list[0], list[1 % list.length], list[2 % list.length]];
  for (const held of [false, true]) scenarios.push(run(name, held ? 'held mix' : 'mix', `${a}>${b}+${c}`, [[0, 'play', a, 0, 0, 0, held], [9, 'play', b, 0, 0.25, 0, held], [12, 'play', c, 2, 0.1, 1, held], [12, 'weight', 1, 0.5], [20, 'play', a, 1, 0.2, 0, held], [40, 'stop', 1, 0.2]], 55, 3));
  scenarios.push(run(name, 'back', a, [[0, 'play', a, 2, 0, 0], [0, 'speed', 0, -0.8]], 50, 5));
  if (arm.getAnimation(b).duration > 0)  scenarios.push(run(name, 'seek', b, [[0, 'play', b, 0, 0, 0], [5, 'time', 0, arm.getAnimation(b).duration * 0.6], [15, 'time', 0, 0.1]], 24, 4, 1 / 47));
}
fs.mkdirSync(path.dirname(path.resolve(out)), { recursive: true });
fs.writeFileSync(out, JSON.stringify({ label: path.basename(file), scenarios }));
console.log(`${out}: ${scenarios.length} scenarios, ${fs.statSync(out).size} bytes`);
