// Loads the official DragonBones runtime (MIT, https://github.com/DragonBones/DragonBonesJS) from a checkout and makes it usable in Node.
//   import { load } from "./runtime.mjs"; const db = await load("<checkout>");
// The runtime is written as one TypeScript namespace over many files. Here the files are joined into one module, in the order of its tsconfig.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { stripTypeScriptTypes } from "node:module";
import { pathToFileURL } from "node:url";

export async function load(repo, changes = []) {
    const root = path.join(repo, "DragonBones");
    const config = fs.readFileSync(path.join(root, "tsconfig.json"), "utf8");
    const files = [...config.matchAll(/"\.\/(src\/[^"]+\.ts)"/g)].map(m => m[1]);
    let all = "";
    for (const f of files) {
        let t = fs.readFileSync(path.join(root, f), "utf8").replace(/^\uFEFF/, "").replace(/\r/g, "").replace(/\/\*[\s\S]*?\*\//g, "");
        const a = t.indexOf("namespace dragonBones {");
        t = t.slice(a + "namespace dragonBones {".length, t.indexOf("\n}", a));
        all += `// ${f}\n${t}\n`;
    }
    // Node takes the types away, but it can't turn an enum into code.
    all = all.replace(/export (?:const )?enum (\w+) \{([^}]*)\}/g, (_, name, body) => {
        let next = 0;
        const items = body.replace(/\/\*[\s\S]*?\*\/|\/\/.*$/gm, "").split(",").map(s => s.trim()).filter(s => s).map(s => {
            const [k, v] = s.split("=").map(x => x.trim());
            if (v !== undefined) next = Number(v);
            return `${k}: ${next++}`;
        });
        return `export const ${name} = { ${items.join(", ")} };`;
    }).replace(/const enum OutCode/, "enum OutCode").replace(/enum OutCode \{[^}]*\}/, "const OutCode = { InSide: 0, Left: 1, Right: 2, Top: 4, Bottom: 8 };");
    // One fault of the runtime is corrected here, because the editor shows it right: the timeline of an IK constraint took the value
    // of the last key frame that had a curve, and 0 when there was none. Its weight jumped from key to key as well.
    const before = all;
    all = all.replace("ikConstraint._bendPositive = this._currentA > 0.0;", "ikConstraint._bendPositive = (this._isTween ? this._currentA : this._resultA) > 0.0;")
             .replace("ikConstraint._weight = this._currentB;", "ikConstraint._weight = this._resultB;");
    if (all === before) console.warn("runtime.mjs: the IK timeline was not found; has the runtime changed?");
    for (const [from, to] of changes) {
        if (!all.includes(from)) throw new Error("not found in the runtime: " + from);
        all = all.replaceAll(from, to);
    }
    all += "\nexport const dragonBones = { DragonBones, BaseObject };\n";
    const js = stripTypeScriptTypes(all, { mode: "strip" });
    const file = path.join(os.tmpdir(), `dragonbones_${process.pid}.mjs`);
    fs.writeFileSync(file, js);
    try { return await import(pathToFileURL(file).href); }
    finally { fs.rmSync(file, { force: true }); }
}
