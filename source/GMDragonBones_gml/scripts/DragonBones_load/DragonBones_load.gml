// GMDragonBones: reading skeleton files (_ske.json, formats 4.0 to 5.6), atlases (_tex.json) and pictures.
// Names that start with __dragonbones are private.
//
// The data is turned into flat arrays once, so playing does not touch the names in the file. An animation is read when it is first played.

#macro DRAGONBONES_VERSION "1.0.0"

// Kinds of display
#macro __DBO_IMAGE 0
#macro __DBO_CHILD 1
#macro __DBO_MESH 2
#macro __DBO_BOX 3
#macro __DBO_PATH 4

// Kinds of timeline, numbered as in the files
#macro __DBO_BONE_ALL 10
#macro __DBO_BONE_MOVE 11
#macro __DBO_BONE_TURN 12
#macro __DBO_BONE_SIZE 13

// GameMaker's comparisons take numbers closer than 0.00001 as equal. Times are compared as (a - b) * __DBO_EXACT with 0 instead:
// otherwise events and changes that fall together with a frame come a frame earlier than in the official runtime.
#macro __DBO_EXACT 1000000000000
#macro __DBO_RAD 0.017453292519943295
#macro __DBO_DEG 57.295779513082323
#macro __DBO_PI 3.141592653589793

/// The last error and the warnings, shared by the whole library.
function __dragonbones_global() {
    static g = { error: "", warnings: [] };
    return g;
}

/// The reason the last call failed ("" when it worked).
function dragonbones_get_error() {
    return __dragonbones_global().error;
}

// ---- small helpers ------------------------------------------------------------------------------

/// A field of a parsed JSON object, or `def` when it is missing or null.
function __dragonbones_get(s, key, def) {
    if (!is_struct(s)) return def;
    var v = s[$ key];
    if (v == undefined || is_ptr(v)) return def;
    return v;
}

function __dragonbones_num(s, key, def) {
    var v = __dragonbones_get(s, key, def);
    if (is_string(v)) {   // some old exporters write numbers as text
        try { return real(v); } catch (e) { return v == "" ? 0 : def; }
    }
    return (is_numeric(v) && !is_nan(v) && !is_infinity(v)) ? real(v) : def;
}

function __dragonbones_bool(s, key, def) {
    var v = __dragonbones_get(s, key, def);
    if (is_string(v)) return !(v == "0" || v == "NaN" || v == "" || v == "false" || v == "null" || v == "undefined");
    return is_numeric(v) || is_bool(v) ? bool(v) : def;
}

function __dragonbones_text(s, key, def) {
    var v = __dragonbones_get(s, key, def);
    return is_string(v) ? v : string(v);
}

function __dragonbones_arr(s, key) {
    var v = __dragonbones_get(s, key, undefined);
    return is_array(v) ? v : [];
}

/// A word of the file, or an old number, as its place in a list of words.
function __dragonbones_word(s, key, words, def) {
    var v = __dragonbones_get(s, key, def);
    if (is_numeric(v)) return floor(v);
    v = string_lower(string(v));
    for (var i = 0; i < array_length(words); i++) if (words[i] == v) return i;
    return def;
}

/// Name -> number tables. The prefix keeps names such as "x" or "speed" apart from built-in names.
function __dragonbones_find(table, name) {
    var v = table[$ "k:" + string(name)];
    return v == undefined ? -1 : v;
}

function __dragonbones_fail(text) {
    throw { dragonbones: true, message: text };
}

function __dragonbones_warn(text) {
    var w = __dragonbones_global().warnings;
    if (array_length(w) < 100 && !array_contains(w, text)) array_push(w, text);
}

/// Rounds halves up, as the official runtime does (GameMaker's round goes to the even number).
function __dragonbones_round(v) {
    return floor(v + 0.5);
}

/// An angle in radians between -pi and pi.
function __dragonbones_turn(r) {
    r = (r + __DBO_PI) mod (2 * __DBO_PI);
    return r * __DBO_EXACT > 0 ? r - __DBO_PI : r + __DBO_PI;
}

/// [x, y, rotation, skew, scale along, scale across] of a "transform" in the file.
function __dragonbones_transform(o) {
    if (!is_struct(o)) return [0, 0, 0, 0, 1, 1];
    var r = 0, k = 0;
    if (struct_exists(o, "rotate") || struct_exists(o, "skew")) {
        r = __dragonbones_turn(__dragonbones_num(o, "rotate", 0) * __DBO_RAD);
        k = __dragonbones_turn(__dragonbones_num(o, "skew", 0) * __DBO_RAD);
    }
    else if (struct_exists(o, "skX") || struct_exists(o, "skY")) {
        r = __dragonbones_turn(__dragonbones_num(o, "skY", 0) * __DBO_RAD);
        k = __dragonbones_turn(__dragonbones_num(o, "skX", 0) * __DBO_RAD) - r;
    }
    return [__dragonbones_num(o, "x", 0), __dragonbones_num(o, "y", 0), r, k, __dragonbones_num(o, "scX", 1), __dragonbones_num(o, "scY", 1)];
}

/// The matrix [a, b, c, d, x, y] of a transform.
function __dragonbones_matrix(t) {
    var r = t[2], k = t[2] + t[3];
    return [cos(r) * t[4], sin(r) * t[4], -sin(k) * t[5], cos(k) * t[5], t[0], t[1]];
}

/// The matrix that undoes another. One that can't be undone gives the unit matrix, as in the official runtime.
function __dragonbones_invert(m, first = 0) {
    var a = m[first], b = m[first + 1], c = m[first + 2], d = m[first + 3], xx = m[first + 4], yy = m[first + 5], e = a * d - b * c;
    if (abs(e) * __DBO_EXACT * __DBO_EXACT < 1) return [1, 0, 0, 1, 0, 0];
    return [d / e, -b / e, -c / e, a / e, (c * yy - d * xx) / e, (b * xx - a * yy) / e];
}

/// [alpha, red, green, blue, and what is added to each]: 0 to 1, the added ones -255 to 255.
function __dragonbones_colour(o) {
    return [__dragonbones_num(o, "aM", 100) * 0.01, __dragonbones_num(o, "rM", 100) * 0.01, __dragonbones_num(o, "gM", 100) * 0.01, __dragonbones_num(o, "bM", 100) * 0.01,
        __dragonbones_num(o, "aO", 0), __dragonbones_num(o, "rO", 0), __dragonbones_num(o, "gO", 0), __dragonbones_num(o, "bO", 0)];
}

// ---- the file -----------------------------------------------------------------------------------

/// Everything that characters of one file share. Made by the dragonbones_load functions.
function DragonBonesData() constructor {
    name = "";
    version = "";
    frame_rate = 24;
    warnings = [];
    freed = false;
    armatures = [];
    armature_names = [];
    armature_index = {};
    displays = [];      // every picture and mesh, to connect them with the atlas
    own = [];
    pages = [];
    images = {};
    textures_done = false;
}

function __dragonbones_read(root) {
    var ver = __dragonbones_text(root, "version", ""), also = __dragonbones_text(root, "compatibleVersion", ""), known = ["4.0", "4.5", "5.0", "5.5", "5.6"], i, list, arm;
    list = __dragonbones_get(root, "armature", undefined);
    if (!is_array(list)) __dragonbones_fail(struct_exists(root, "SubTexture") ? "this is an atlas file (_tex.json); load the _ske.json file" : "not a DragonBones skeleton file");
    if (!array_contains(known, ver) && !array_contains(known, also)) __dragonbones_fail("format version '" + ver + "' is not supported (this player reads 4.0 to 5.6)");
    if (array_length(list) == 0) __dragonbones_fail("the file has no armature");
    var data = new DragonBonesData();
    data.name = __dragonbones_text(root, "name", "");
    data.version = ver;
    data.frame_rate = __dragonbones_num(root, "frameRate", 24);
    if (data.frame_rate <= 0) data.frame_rate = 24;
    for (i = 0; i < array_length(list); i++) {
        arm = __dragonbones_read_armature(data, list[i], i);
        array_push(data.armatures, arm);
        array_push(data.armature_names, arm.name);
        if (__dragonbones_find(data.armature_index, arm.name) < 0) data.armature_index[$ "k:" + arm.name] = i;
    }
    data.embedded = __dragonbones_arr(root, "textureAtlas");
    return data;
}

function __dragonbones_read_armature(data, o, number) {
    var i, j, k, n, r, t, list, name, parents = [], raw = [], sorted = [], left, done, guard, ok, arm;
    if (!is_struct(o)) __dragonbones_fail("armature " + string(number) + " is not an object");
    arm = { data: data, name: __dragonbones_text(o, "name", ""), number: number, frame_rate: __dragonbones_num(o, "frameRate", data.frame_rate), bounds: undefined,
        bone_count: 0, bone_names: [], bone_index: {}, bone_parent: [], bone_length: [], bone_setup: [], bone_flags: [], bone_alpha: [], bone_surface: [], has_surface: false, zero: [], raw_bone: [],
        cons: [], con_names: [], con_index: {}, con_of: [],
        slot_count: 0, slot_names: [], slot_index: {}, slot_bone: [], slot_display: [], slot_blend: [], slot_colour: [], slot_alpha: [], slot_z: [], alpha_used: false, z_used: false,
        skins: [], skin_names: [], skin_index: {}, default_skin: -1,
        anims: [], anim_raw: [], anim_names: [], anim_index: {}, default_anim: "", default_actions: [], geos: 0 };
    if (arm.frame_rate <= 0) arm.frame_rate = 24;
    t = __dragonbones_get(o, "aabb", undefined);
    arm.bounds = { x: __dragonbones_num(t, "x", 0), y: __dragonbones_num(t, "y", 0), width: __dragonbones_num(t, "width", 0), height: __dragonbones_num(t, "height", 0) };

    // Bones: parents first, and the target of an IK before the bones it moves.
    list = __dragonbones_arr(o, "bone");
    n = array_length(list);
    if (n == 0) __dragonbones_fail("armature '" + arm.name + "' has no bones");
    var by_name = {}, places = array_create(n, -1), roots = array_create(n, undefined);
    for (i = 0; i < n; i++) {
        name = __dragonbones_text(list[i], "name", "");
        if (__dragonbones_find(by_name, name) < 0) by_name[$ "k:" + name] = i;
    }
    for (i = 0; i < n; i++) {
        name = __dragonbones_text(list[i], "parent", "");
        k = name == "" ? -1 : __dragonbones_find(by_name, name);
        if (name != "" && k < 0) __dragonbones_warn("bone '" + __dragonbones_text(list[i], "name", "") + "' has an unknown parent '" + name + "'");
        array_push(parents, k);
    }
    var iks = __dragonbones_arr(o, "ik");
    for (i = 0; i < array_length(iks); i++) {
        r = iks[i];
        j = __dragonbones_find(by_name, __dragonbones_text(r, "bone", ""));
        k = __dragonbones_find(by_name, __dragonbones_text(r, "target", ""));
        name = __dragonbones_text(r, "name", "");
        if (j < 0 || k < 0) {
            __dragonbones_warn("the IK '" + name + "' was left out: its bone or target is missing");
            continue;
        }
        var two = __dragonbones_num(r, "chain", 0) > 0 && parents[j] >= 0;
        t = { kind: 0, name: name, root: two ? parents[j] : j, bone: two ? j : -1, target: k, bend: __dragonbones_bool(r, "bendPositive", true), weight: __dragonbones_num(r, "weight", 1) };
        if (__dragonbones_find(arm.con_index, name) >= 0) continue;
        arm.con_index[$ "k:" + name] = array_length(arm.cons);
        array_push(arm.cons, t);
        roots[t.root] ??= [];
        array_push(roots[t.root], k);
    }
    i = 0;
    done = 0;
    guard = n * n + n + 10;
    while (done < n && guard > 0) {
        guard--;
        j = i;
        i = i + 1 < n ? i + 1 : 0;
        if (places[j] >= 0) continue;
        ok = parents[j] < 0 || places[parents[j]] >= 0;
        if (roots[j] != undefined) for (k = 0; k < array_length(roots[j]); k++) if (places[roots[j][k]] < 0) ok = false;
        if (!ok) continue;
        places[j] = done++;
        array_push(sorted, j);
    }
    if (done < n) __dragonbones_fail("the bones of armature '" + arm.name + "' go round in a circle");
    arm.bone_count = n;
    arm.raw_bone = places;
    for (i = 0; i < n; i++) {
        r = list[sorted[i]];
        name = __dragonbones_text(r, "name", "");
        array_push(arm.bone_names, name);
        if (__dragonbones_find(arm.bone_index, name) < 0) arm.bone_index[$ "k:" + name] = i;
        k = parents[sorted[i]];
        array_push(arm.bone_parent, k < 0 ? -1 : places[k]);
        array_push(arm.bone_length, __dragonbones_num(r, "length", 0));
        array_push(arm.bone_alpha, __dragonbones_num(r, "alpha", 1));
        if (arm.bone_alpha[i] != 1) arm.alpha_used = true;
        array_push(arm.bone_flags, (__dragonbones_bool(r, "inheritTranslation", true) ? 1 : 0) | (__dragonbones_bool(r, "inheritRotation", true) ? 2 : 0) | (__dragonbones_bool(r, "inheritScale", true) ? 4 : 0) | (__dragonbones_bool(r, "inheritReflection", true) ? 8 : 0));
        array_push(arm.con_of, undefined);
        array_push(arm.zero, 0, 0, 0, 0, 1, 1);
        if (__dragonbones_word(r, "type", ["bone", "surface"], 0) == 1) {
            array_push(arm.bone_setup, 0, 0, 0, 0, 1, 1);
            t = { sx: max(1, __dragonbones_num(r, "segmentX", 1)), sy: max(1, __dragonbones_num(r, "segmentY", 1)), v: __dragonbones_numbers(r, "vertices") };
            if (array_length(t.v) < (t.sx + 1) * (t.sy + 1) * 2) __dragonbones_fail("the surface '" + name + "' has too few points");
            array_push(arm.bone_surface, t);
            arm.has_surface = true;
        }
        else {
            t = __dragonbones_transform(__dragonbones_get(r, "transform", undefined));
            array_push(arm.bone_setup, t[0], t[1], t[2], t[3], t[4], t[5]);
            array_push(arm.bone_surface, undefined);
        }
    }

    // Slots
    list = __dragonbones_arr(o, "slot");
    var blends = ["normal", "add", "alpha", "darken", "difference", "erase", "hardlight", "invert", "layer", "lighten", "multiply", "overlay", "screen", "subtract"], slot_actions = [];
    for (i = 0; i < array_length(list); i++) {
        r = list[i];
        name = __dragonbones_text(r, "name", "");
        k = __dragonbones_find(arm.bone_index, __dragonbones_text(r, "parent", ""));
        if (k < 0) {
            __dragonbones_warn("slot '" + name + "' has an unknown bone, so it hangs on the first one");
            k = 0;
        }
        array_push(arm.slot_names, name);
        if (__dragonbones_find(arm.slot_index, name) < 0) arm.slot_index[$ "k:" + name] = i;
        array_push(arm.slot_bone, k);
        array_push(arm.slot_display, __dragonbones_num(r, "displayIndex", 0));
        array_push(arm.slot_alpha, __dragonbones_num(r, "alpha", 1));
        if (arm.slot_alpha[i] != 1) arm.alpha_used = true;
        array_push(arm.slot_z, __dragonbones_num(r, "zIndex", 0));
        if (arm.slot_z[i] != 0) arm.z_used = true;
        k = __dragonbones_word(r, "blendMode", blends, 0);
        if (k != 0 && k != 1 && k != 5 && k != 10 && k != 12) {
            __dragonbones_warn("the blend mode '" + (k > 0 && k < 14 ? blends[k] : string(k)) + "' of slot '" + name + "' is drawn as normal");
            k = 0;
        }
        array_push(arm.slot_blend, k);
        t = __dragonbones_colour(__dragonbones_get(r, "color", undefined));
        for (j = 0; j < 8; j++) array_push(arm.slot_colour, t[j]);
        array_push(slot_actions, struct_exists(r, "actions") ? __dragonbones_actions(arm, r[$ "actions"], 0, -1, -1) : undefined);
    }
    arm.slot_count = array_length(list);

    // Skins
    list = __dragonbones_arr(o, "skin");
    var shares = [];
    for (i = 0; i < array_length(list); i++) {
        r = list[i];
        name = __dragonbones_text(r, "name", "default");
        if (name == "") name = "default";
        if (__dragonbones_find(arm.skin_index, name) >= 0) continue;
        var skin = array_create(arm.slot_count, undefined), slots = __dragonbones_arr(r, "slot");
        for (j = 0; j < array_length(slots); j++) {
            k = __dragonbones_find(arm.slot_index, __dragonbones_text(slots[j], "name", ""));
            if (k < 0) continue;
            t = __dragonbones_get(slots[j], "display", undefined);
            if (!is_array(t)) continue;
            skin[k] ??= [];
            for (n = 0; n < array_length(t); n++) array_push(skin[k], __dragonbones_read_display(arm, name, k, t[n], slot_actions, array_length(skin[k]), shares));
        }
        arm.skin_index[$ "k:" + name] = array_length(arm.skins);
        if (arm.default_skin < 0 || name == "default") arm.default_skin = array_length(arm.skins);
        array_push(arm.skins, skin);
        array_push(arm.skin_names, name);
    }
    for (i = 0; i < array_length(shares); i++) {
        t = shares[i];   // [display, skin, name of the mesh it shares]
        k = __dragonbones_find(arm.skin_index, t[1]);
        ok = false;
        if (k >= 0) for (j = 0; j < arm.slot_count && !ok; j++) if (arm.skins[k][j] != undefined) for (n = 0; n < array_length(arm.skins[k][j]) && !ok; n++) {
            r = arm.skins[k][j][n];
            if (r == undefined || r.kind != __DBO_MESH || r.name != t[2] || r.geo == undefined) continue;
            t[0].geo = r.geo;
            ok = true;
        }
        if (!ok) __dragonbones_warn("the mesh '" + t[0].name + "' shares '" + t[2] + "', which is missing");
    }

    // Path constraints
    list = __dragonbones_arr(o, "path");
    for (i = 0; i < array_length(list); i++) __dragonbones_read_path(arm, list[i]);
    for (i = 0; i < array_length(arm.cons); i++) {
        t = arm.cons[i];
        if (t.kind == 0) {
            t.root = places[t.root];
            t.target = places[t.target];
            if (t.bone >= 0) t.bone = places[t.bone];
        }
        arm.con_of[t.root] ??= [];
        array_push(arm.con_of[t.root], i);
        array_push(arm.con_names, t.name);
    }

    // Animations are only listed here.
    list = __dragonbones_arr(o, "animation");
    for (i = 0; i < array_length(list); i++) {
        name = __dragonbones_text(list[i], "name", "default");
        if (name == "") name = "default";
        if (__dragonbones_find(arm.anim_index, name) >= 0) continue;
        arm.anim_index[$ "k:" + name] = array_length(arm.anims);
        array_push(arm.anims, undefined);
        array_push(arm.anim_raw, list[i]);
        array_push(arm.anim_names, name);
        if (arm.default_anim == "") arm.default_anim = name;
    }
    arm.default_actions = __dragonbones_actions(arm, __dragonbones_get(o, "defaultActions", undefined), 0, -1, -1);
    for (i = 0; i < array_length(arm.default_actions); i++) if (arm.default_actions[i].type == 0 && __dragonbones_find(arm.anim_index, arm.default_actions[i].name) >= 0) arm.default_anim = arm.default_actions[i].name;
    return arm;
}

/// A list of numbers, checked.
function __dragonbones_numbers(o, key) {
    var a = __dragonbones_arr(o, key), i;
    for (i = 0; i < array_length(a); i++) if (!is_numeric(a[i])) __dragonbones_fail("'" + key + "' holds something that is not a number");
    return a;
}

/// Actions, events and sounds: a name, or a list of { type, name, bone, slot, ints, floats, strings }. type 0 = play an animation, 10 = event, 11 = sound.
function __dragonbones_actions(arm, o, type, bone, slot) {
    var out = [], i, a, k;
    if (is_string(o)) array_push(out, { type: type, name: o, bone: bone, slot: slot, ints: [], floats: [], strings: [] });
    if (!is_array(o)) return out;
    for (i = 0; i < array_length(o); i++) {
        a = o[i];
        if (!is_struct(a)) continue;
        var e = { type: type, name: "", bone: bone, slot: slot, ints: __dragonbones_arr(a, "ints"), floats: __dragonbones_arr(a, "floats"), strings: __dragonbones_arr(a, "strings") };
        if (struct_exists(a, "gotoAndPlay")) {
            e.type = 0;
            e.name = __dragonbones_text(a, "gotoAndPlay", "");
        }
        else {
            k = __dragonbones_get(a, "type", type);
            if (is_string(k)) {
                k = string_lower(k);
                e.type = 0;
                if (k == "frame") e.type = 10;
                if (k == "sound") e.type = 11;
            }
            else e.type = k;
            e.name = __dragonbones_text(a, "name", "");
        }
        if (struct_exists(a, "bone")) e.bone = __dragonbones_find(arm.bone_index, __dragonbones_text(a, "bone", ""));
        if (struct_exists(a, "slot")) e.slot = __dragonbones_find(arm.slot_index, __dragonbones_text(a, "slot", ""));
        array_push(out, e);
    }
    return out;
}

/// Points, triangles and weights of a mesh or path.
function __dragonbones_geometry(arm, o, what) {
    var v = __dragonbones_numbers(o, "vertices"), n = array_length(v) div 2, tris = __dragonbones_numbers(o, "triangles"), i, j, k, w = __dragonbones_get(o, "weights", undefined);
    var geo = { id: arm.geos, count: n, v: v, uv: __dragonbones_numbers(o, "uvs"), tris: tris, weighted: false, bones: [], names: [], flat: [], total: 0, slot_pose: undefined, bone_poses: undefined };
    arm.geos++;
    array_resize(tris, (array_length(tris) div 3) * 3);
    for (i = 0; i < array_length(tris); i++) if (tris[i] < 0 || tris[i] >= n) __dragonbones_fail(what + " has a triangle with a point that does not exist");
    if (!is_array(w) || array_length(w) == 0) return geo;

    // For each point: how many bones, then bone (its place in geo.bones), weight and position on that bone for each.
    var poses = __dragonbones_numbers(o, "bonePose"), sp = __dragonbones_numbers(o, "slotPose"), raws = [], inv = [], p = 0, m, q = 0, xx, yy, wt;
    geo.weighted = true;
    if (array_length(poses) >= 7) {
        for (i = 0; i + 6 < array_length(poses); i += 7) {
            array_push(raws, poses[i]);
            array_push(inv, __dragonbones_invert(poses, i + 1));
        }
        if (array_length(sp) < 6) __dragonbones_fail(what + " has no slot pose");
        geo.slot_pose = sp;
        geo.bone_poses = inv;
    }
    else raws = __dragonbones_numbers(o, "bones");
    for (i = 0; i < array_length(raws); i++) {
        if (raws[i] < 0 || raws[i] >= arm.bone_count) __dragonbones_fail(what + " hangs on a bone that does not exist");
        array_push(geo.bones, arm.raw_bone[raws[i]]);
        array_push(geo.names, arm.bone_names[arm.raw_bone[raws[i]]]);
    }
    if (geo.slot_pose == undefined) n = array_length(v);
    for (i = 0; i < n && p < array_length(w); i++) {
        k = w[p++];
        array_push(geo.flat, k);
        geo.total += k;
        if (geo.slot_pose != undefined) {
            xx = sp[0] * v[i * 2] + sp[2] * v[i * 2 + 1] + sp[4];
            yy = sp[1] * v[i * 2] + sp[3] * v[i * 2 + 1] + sp[5];
        }
        for (j = 0; j < k; j++) {
            if (p + 1 >= array_length(w)) __dragonbones_fail(what + " has too few weights");
            m = array_get_index(raws, w[p]);
            wt = w[p + 1];
            p += 2;
            if (m < 0) __dragonbones_fail(what + " has a weight for a bone that is not in its list");
            if (geo.slot_pose != undefined) array_push(geo.flat, m, wt, inv[m][0] * xx + inv[m][2] * yy + inv[m][4], inv[m][1] * xx + inv[m][3] * yy + inv[m][5]);
            else {
                array_push(geo.flat, m, wt, v[q], v[q + 1]);
                q += 2;
            }
        }
        if (geo.slot_pose == undefined && p >= array_length(w)) {
            geo.count = i + 1;
            break;
        }
    }
    return geo;
}

function __dragonbones_read_display(arm, skin_name, slot, o, slot_actions, place, shares) {
    if (!is_struct(o)) return undefined;
    var kind = __dragonbones_word(o, "type", ["image", "armature", "mesh", "boundingbox", "path"], __DBO_IMAGE), name = __dragonbones_text(o, "name", ""), path = __dragonbones_text(o, "path", ""), i, t, p, what = "'" + name + "' in slot '" + arm.slot_names[slot] + "'";
    var d = { data: arm.data, kind: kind, name: name, path: path == "" ? name : path, tr: __dragonbones_transform(__dragonbones_get(o, "transform", undefined)), m: undefined,
        px: 0.5, py: 0.5, geo: undefined, inherit_deform: true, corners: undefined, page: undefined, uvs: undefined, actions: [], shape: undefined, count: 4, closed: false, even: false, lengths: [] };
    d.m = __dragonbones_matrix(d.tr);
    switch (kind) {
        case __DBO_IMAGE:
            t = __dragonbones_get(o, "pivot", undefined);
            if (t != undefined) {
                d.px = __dragonbones_num(t, "x", 0);
                d.py = __dragonbones_num(t, "y", 0);
            }
            array_push(arm.data.displays, d);
            break;
        case __DBO_CHILD:
            if (struct_exists(o, "actions")) d.actions = __dragonbones_actions(arm, o[$ "actions"], 0, -1, -1);
            else if (slot_actions[slot] != undefined && arm.slot_display[slot] == place) d.actions = slot_actions[slot];
            break;
        case __DBO_MESH:
            d.inherit_deform = __dragonbones_bool(o, "inheritDeform", true);
            t = __dragonbones_text(o, "share", "");
            if (t != "") {
                p = __dragonbones_text(o, "skin", "default");
                array_push(shares, [d, p == "" ? "default" : p, t]);
            }
            else {
                d.geo = __dragonbones_geometry(arm, o, "the mesh " + what);
                if (array_length(d.geo.uv) < d.geo.count * 2) __dragonbones_fail("the mesh " + what + " has too few texture positions");
            }
            array_push(arm.data.displays, d);
            break;
        case __DBO_BOX:
            t = __dragonbones_word(o, "subType", ["rectangle", "ellipse", "polygon"], 0);
            var w = __dragonbones_num(o, "width", 0) / 2, h = __dragonbones_num(o, "height", 0) / 2;
            if (t == 2) d.shape = __dragonbones_numbers(o, "vertices");
            else if (t == 1) {
                d.shape = [];
                for (i = 0; i < 24; i++) array_push(d.shape, w * cos(i * __DBO_PI / 12), h * sin(i * __DBO_PI / 12));
            }
            else d.shape = [-w, -h, w, -h, w, h, -w, h];
            d.count = array_length(d.shape) div 2;
            break;
        case __DBO_PATH:
            d.closed = __dragonbones_bool(o, "closed", false);
            d.even = __dragonbones_bool(o, "constantSpeed", false);
            d.lengths = __dragonbones_numbers(o, "lengths");
            d.geo = __dragonbones_geometry(arm, o, "the path " + what);
            break;
        default:
            __dragonbones_warn(what + " is of an unknown kind and was left out");
            return undefined;
    }
    return d;
}

function __dragonbones_read_path(arm, o) {
    var name = __dragonbones_text(o, "name", ""), s = __dragonbones_find(arm.slot_index, __dragonbones_text(o, "target", "")), i, k, d = undefined, list = [], names = __dragonbones_arr(o, "bones");
    if (s >= 0 && arm.default_skin >= 0 && arm.skins[arm.default_skin][s] != undefined) {
        var want = __dragonbones_text(o, "targetDisplay", arm.slot_names[s]), every = arm.skins[arm.default_skin][s];
        for (i = 0; i < array_length(every) && d == undefined; i++) if (every[i] != undefined && every[i].kind == __DBO_PATH && every[i].name == want) d = every[i];
    }
    for (i = 0; i < array_length(names); i++) {
        k = __dragonbones_find(arm.bone_index, names[i]);
        if (k >= 0) array_push(list, k);
    }
    if (d == undefined || array_length(list) == 0) {
        __dragonbones_warn("the path constraint '" + name + "' was left out: its path or its bones are missing");
        return;
    }
    if (__dragonbones_find(arm.con_index, name) >= 0) return;
    arm.con_index[$ "k:" + name] = array_length(arm.cons);
    array_push(arm.cons, { kind: 1, name: name, root: list[0], bone: -1, target: arm.slot_bone[s], bend: true, weight: 1, slot: s, display: d, bones: list,
        by_percent: __dragonbones_word(o, "positionMode", ["percent", "fixed"], 0) == 0, spacing_mode: __dragonbones_word(o, "spacingMode", ["length", "percent", "fixed"], 0), rotate_mode: __dragonbones_word(o, "rotateMode", ["tangent", "chain", "chainscale"], 0),
        position: __dragonbones_num(o, "position", 0), spacing: __dragonbones_num(o, "spacing", 0), turn: __dragonbones_num(o, "rotateOffset", 0), rotate_mix: __dragonbones_num(o, "rotateMix", 1), move_mix: __dragonbones_num(o, "translateMix", 1) });
}

// ---- animations ---------------------------------------------------------------------------------

// A timeline is a list, for speed:
//   0 kind   1 number of keys   2 frame of each key   3 way to the next key (0 none, 1 straight, 2 curve, 3 in, 4 out, 5 in and out)   4 strength, or the samples of the curve
//   5 values, one key after the other   6 values per key   7 speed   8 offset in rounds   9 what it moves   10 last key found (a hint)
//   and the answer of __dragonbones_at: 11 key   12 key after it, or -1   13 how far between them

/// Heights of a curve, as many as there are frames plus one, rounded to 0.0001 as the official runtime stores them.
function __dragonbones_samples(curve, count) {
    var out = [], n = array_length(curve), open = n mod 3 == 1, at = open ? -2 : 0, i, t, lo, hi, p, u, x1, y1, x2, y2, x3, y3, x4, y4, inside;
    for (i = 0; i < count; i++) {
        t = (i + 1) / (count + 1);
        while (at + 6 < n && curve[at + 6] < t) at += 6;
        if (at + 5 >= n) at = open ? n - 6 : max(0, n - 8);   // a list that is too short
        inside = !open || (at >= 0 && at + 6 < n);
        x1 = inside ? curve[at] : 0;
        y1 = inside ? curve[at + 1] : 0;
        // The first piece starts at (0, 0) and the last one ends at (1, 1); a piece between them has both ends in the list.
        x2 = curve[at + 2];
        y2 = curve[at + 3];
        x3 = curve[at + 4];
        y3 = curve[at + 5];
        x4 = inside && at + 6 < n ? curve[at + 6] : 1;
        y4 = inside && at + 7 < n ? curve[at + 7] : 1;
        lo = 0;
        hi = 1;
        repeat (14) {
            p = (hi + lo) * 0.5;
            u = 1 - p;
            if ((t - (u * u * u * x1 + 3 * p * u * u * x2 + 3 * u * p * p * x3 + p * p * p * x4)) * __DBO_EXACT > 0) lo = p;
            else hi = p;
        }
        u = 1 - p;
        array_push(out, __dragonbones_round((u * u * u * y1 + 3 * p * u * u * y2 + 3 * u * p * p * y3 + p * p * p * y4) * 10000) * 0.0001);
    }
    return out;
}

/// Makes a timeline of a list of keys. `read(key, frame, values, context)` appends the values of one key.
function __dragonbones_timeline(kind, target, keys, anim, stride, read, ctx, owner = undefined) {
    var n = array_length(keys), pos = [], tw = [], td = [], vals = [], i, frame = 0, long, key, e, c, total = anim.frames;
    if (n == 0) return undefined;
    for (i = 0; i < n; i++) {
        if (frame > total && i > 0) break;   // keys after the end are not used
        key = keys[i];
        if (n == 1) long = 0;
        else if (i == n - 1) long = total - frame;
        else long = __dragonbones_num(key, "duration", 1);
        array_push(pos, frame);
        read(key, frame, vals, ctx);
        e = 0;
        c = 0;
        if (long > 0) {
            var curve = __dragonbones_get(key, "curve", undefined);
            if (is_array(curve) && array_length(curve) >= 4) {
                e = 2;
                c = __dragonbones_samples(curve, long + 1);
            }
            else {
                var ease = __dragonbones_num(key, "tweenEasing", -2);
                if (ease == -2) e = 0;
                else if (ease == 0) e = 1;
                else if (ease < 0) {
                    e = 3;
                    c = __dragonbones_round(-ease * 100) * 0.01;
                }
                else if (ease <= 1) {
                    e = 4;
                    c = __dragonbones_round(ease * 100) * 0.01;
                }
                else {
                    e = 5;
                    c = __dragonbones_round(ease * 100 - 100) * 0.01;
                }
            }
        }
        array_push(tw, e);
        array_push(td, c);
        frame += max(1, ceil(long));
    }
    var pace = __dragonbones_round(__dragonbones_num(owner, "scale", 1) * 100);
    return [kind, array_length(pos), pos, tw, td, vals, stride, pace > 0 ? 100 / pace : 1, __dragonbones_round(__dragonbones_num(owner, "offset", 0) * 100) * 0.01, target, 0, 0, -1, 0];
}

function __dragonbones_anim(arm, name) {
    var i = __dragonbones_find(arm.anim_index, name);
    if (i < 0) return undefined;
    if (arm.anims[i] == undefined) {
        try {
            arm.anims[i] = __dragonbones_read_animation(arm, arm.anim_names[i], arm.anim_raw[i]);
        }
        catch (e) {
            var g = __dragonbones_global();
            g.error = "the animation '" + string(name) + "' is damaged: " + (is_struct(e) ? string(e.message) : string(e));
            array_push(arm.data.warnings, g.error);
            return undefined;
        }
        arm.anim_raw[i] = undefined;
    }
    return arm.anims[i];
}

/// Notes the actions, events and sounds of a key.
function __dragonbones_note_actions(ctx, key, frame, bone, slot) {
    static names = ["event", "sound", "action", "events", "actions"];
    static types = [10, 11, 0, 10, 0];
    for (var i = 0; i < 5; i++) {
        var o = __dragonbones_get(key, names[i], undefined);
        if (o == undefined) continue;
        var list = __dragonbones_actions(ctx.arm, o, types[i], bone, slot), at = ctx.acts, k = 0;
        if (array_length(at) == 0) array_push(at, { frame: 0, list: [] });
        while (k < array_length(at) && at[k].frame < frame) k++;
        if (k >= array_length(at) || at[k].frame != frame) array_insert(at, k, { frame: frame, list: [] });
        for (var j = 0; j < array_length(list); j++) array_push(at[k].list, list[j]);
    }
}

/// The angle of a key, continued from the key before: the short way round, or as many full turns as the file asks for.
function __dragonbones_continue(ctx, r, frame, turns) {
    if (frame != 0) {
        if (ctx.turns == 0) r = ctx.last + __dragonbones_turn(r - ctx.last);
        else {
            if (ctx.turns > 0 ? r >= ctx.last : r <= ctx.last) ctx.turns += ctx.turns > 0 ? -1 : 1;
            r += 2 * __DBO_PI * ctx.turns;
        }
    }
    ctx.turns = turns;
    ctx.last = r;
    return r;
}

function __dragonbones_read_animation(arm, name, o) {
    var anim = { name: name, frames: __dragonbones_num(o, "duration", 0), times: __dragonbones_num(o, "playTimes", 1), duration: 0, fade: __dragonbones_num(o, "fadeInTime", 0), scale: __dragonbones_num(o, "scale", 1), blend: __dragonbones_word(o, "blendType", ["none", "1d"], 0),
        bones: [], bone_free: [], displays: [], display_free: [], colours: [], colour_free: [], deforms: [], surfaces: [], balpha: [], salpha: [], zindex: [], cons: [], con_free: [], order: undefined, acts: undefined, anims: [], sounds: false };
    var i, j, k, t, s, b, list, tl, ctx = { arm: arm, acts: [], bone: -1, slot: -1, turns: 0, last: 0, geo: undefined, n: 0, def: 0, scale: 1 };
    anim.duration = anim.frames / arm.frame_rate;
    if (anim.scale <= 0) anim.scale = 1;

    // Events of the whole animation
    list = __dragonbones_arr(o, "frame");
    k = 0;
    for (i = 0; i < array_length(list); i++) {
        __dragonbones_note_actions(ctx, list[i], k, -1, -1);
        k += __dragonbones_num(list[i], "duration", 1);
    }

    // Order of the slots
    t = __dragonbones_get(o, "zOrder", undefined);
    if (is_struct(t)) anim.order = __dragonbones_timeline(1, 0, __dragonbones_arr(t, "frame"), anim, 1, function(key, frame, vals, ctx) { array_push(vals, __dragonbones_order(ctx.arm.slot_count, __dragonbones_arr(key, "zOrder"))); }, ctx, t);

    // Bones
    var bone_tl = array_create(arm.bone_count, undefined), bone_seen = array_create(arm.bone_count, false), has_display = array_create(arm.slot_count, false), has_colour = array_create(arm.slot_count, false), con_seen = array_create(array_length(arm.cons), false);
    list = __dragonbones_arr(o, "bone");
    for (i = 0; i < array_length(list); i++) {
        t = list[i];
        b = __dragonbones_find(arm.bone_index, __dragonbones_text(t, "name", ""));
        if (b < 0) continue;
        bone_tl[b] ??= [];
        ctx.bone = b;
        ctx.slot = __dragonbones_find(arm.slot_index, arm.bone_names[b]);
        tl = __dragonbones_timeline(__DBO_BONE_MOVE, b, __dragonbones_arr(t, "translateFrame"), anim, 2, function(key, frame, vals, ctx) { array_push(vals, __dragonbones_num(key, "x", 0), __dragonbones_num(key, "y", 0)); }, ctx, t);
        if (tl != undefined) array_push(bone_tl[b], tl);
        tl = __dragonbones_timeline(__DBO_BONE_TURN, b, __dragonbones_arr(t, "rotateFrame"), anim, 2, function(key, frame, vals, ctx) {
            var r = __dragonbones_continue(ctx, __dragonbones_num(key, "rotate", 0) * __DBO_RAD, frame, __dragonbones_num(key, "clockwise", 0));
            array_push(vals, r, __dragonbones_num(key, "skew", 0) * __DBO_RAD);
        }, ctx, t);
        if (tl != undefined) array_push(bone_tl[b], tl);
        tl = __dragonbones_timeline(__DBO_BONE_SIZE, b, __dragonbones_arr(t, "scaleFrame"), anim, 2, function(key, frame, vals, ctx) { array_push(vals, __dragonbones_num(key, "x", 1), __dragonbones_num(key, "y", 1)); }, ctx, t);
        if (tl != undefined) array_push(bone_tl[b], tl);
        tl = __dragonbones_timeline(__DBO_BONE_ALL, b, __dragonbones_arr(t, "frame"), anim, 6, function(key, frame, vals, ctx) {
            var m = __dragonbones_transform(__dragonbones_get(key, "transform", undefined));
            m[2] = __dragonbones_continue(ctx, m[2], frame, __dragonbones_num(key, "tweenRotate", 0));
            array_push(vals, m[0], m[1], m[2], m[3], m[4], m[5]);
            __dragonbones_note_actions(ctx, key, frame, ctx.bone, ctx.slot);
        }, ctx, t);
        if (tl != undefined) array_push(bone_tl[b], tl);
        if (array_length(bone_tl[b]) > 0) bone_seen[b] = true;
    }

    // Slots
    var read_display = function(key, frame, vals, ctx) {
        array_push(vals, struct_exists(key, "value") ? __dragonbones_num(key, "value", 0) : __dragonbones_num(key, "displayIndex", 0));
        __dragonbones_note_actions(ctx, key, frame, ctx.arm.slot_bone[ctx.slot], ctx.slot);
    };
    var read_colour = function(key, frame, vals, ctx) {
        var c = __dragonbones_get(key, "value", undefined) ?? __dragonbones_get(key, "color", undefined), v = __dragonbones_colour(c), i;
        for (i = 0; i < 4; i++) array_push(vals, __dragonbones_round(v[i] * 100) * 0.01);
        for (i = 4; i < 8; i++) array_push(vals, __dragonbones_round(v[i]));
    };
    list = __dragonbones_arr(o, "slot");
    for (i = 0; i < array_length(list); i++) {
        t = list[i];
        s = __dragonbones_find(arm.slot_index, __dragonbones_text(t, "name", ""));
        if (s < 0) continue;
        ctx.slot = s;
        tl = __dragonbones_timeline(20, s, __dragonbones_arr(t, struct_exists(t, "displayFrame") ? "displayFrame" : "frame"), anim, 1, read_display, ctx, t);
        if (tl != undefined) {
            array_push(anim.displays, tl);
            has_display[s] = true;
        }
        tl = __dragonbones_timeline(21, s, __dragonbones_arr(t, struct_exists(t, "colorFrame") ? "colorFrame" : "frame"), anim, 8, read_colour, ctx, t);
        if (tl != undefined) {
            array_push(anim.colours, tl);
            has_colour[s] = true;
        }
    }

    // Meshes that bend
    var read_deform = function(key, frame, vals, ctx) { __dragonbones_read_deform(key, vals, ctx); };
    list = __dragonbones_arr(o, "ffd");
    for (i = 0; i < array_length(list); i++) {
        t = list[i];
        s = __dragonbones_find(arm.slot_index, __dragonbones_text(t, "slot", ""));
        var skin = __dragonbones_text(t, "skin", "default"), want = __dragonbones_text(t, "name", "");
        k = __dragonbones_find(arm.skin_index, skin == "" ? "default" : skin);
        if (s < 0 || k < 0 || arm.skins[k][s] == undefined) continue;
        ctx.geo = undefined;
        for (j = 0; j < array_length(arm.skins[k][s]); j++) {
            b = arm.skins[k][s][j];
            if (b != undefined && b.name == want && b.geo != undefined) {
                ctx.geo = b.geo;
                break;
            }
        }
        if (ctx.geo == undefined) continue;
        ctx.n = (ctx.geo.weighted ? ctx.geo.total : ctx.geo.count) * 2;
        tl = __dragonbones_timeline(22, s, __dragonbones_arr(t, "frame"), anim, ctx.n, read_deform, ctx, t);
        if (tl != undefined) array_push(anim.deforms, [s, ctx.geo, tl]);
    }

    // IK
    list = __dragonbones_arr(o, "ik");
    for (i = 0; i < array_length(list); i++) {
        t = list[i];
        k = __dragonbones_find(arm.con_index, __dragonbones_text(t, "name", ""));
        if (k < 0) continue;
        tl = __dragonbones_timeline(30, k, __dragonbones_arr(t, "frame"), anim, 2, function(key, frame, vals, ctx) { array_push(vals, __dragonbones_bool(key, "bendPositive", true) ? 1 : 0, __dragonbones_round(__dragonbones_num(key, "weight", 1) * 100) * 0.01); }, ctx, t);
        if (tl != undefined) {
            array_push(anim.cons, tl);
            con_seen[k] = true;
        }
    }

    // The newer list of timelines (5.6)
    var one = function(key, frame, vals, ctx) { array_push(vals, __dragonbones_round(__dragonbones_num(key, "value", ctx.def) * ctx.scale) / ctx.scale); };
    var both = function(key, frame, vals, ctx) {
        if (ctx.scale == 0) array_push(vals, __dragonbones_num(key, "x", ctx.def), __dragonbones_num(key, "y", ctx.def));
        else if (ctx.scale < 0) array_push(vals, __dragonbones_num(key, "x", ctx.def) * __DBO_RAD, __dragonbones_num(key, "y", ctx.def) * __DBO_RAD);
        else array_push(vals, __dragonbones_round(__dragonbones_num(key, "x", ctx.def) * ctx.scale) / ctx.scale, __dragonbones_round(__dragonbones_num(key, "y", ctx.def) * ctx.scale) / ctx.scale);
    };
    list = __dragonbones_arr(o, "timeline");
    for (i = 0; i < array_length(list); i++) {
        t = list[i];
        var kind = __dragonbones_num(t, "type", 0), target = __dragonbones_text(t, "name", ""), keys = __dragonbones_arr(t, "frame");
        b = __dragonbones_find(arm.bone_index, target);
        s = __dragonbones_find(arm.slot_index, target);
        k = __dragonbones_find(arm.con_index, target);
        ctx.def = 0;
        ctx.scale = 0;
        switch (kind) {
            case 11: case 12: case 13:
                if (b < 0) break;
                ctx.def = kind == 13 ? 1 : 0;
                ctx.scale = kind == 12 ? -1 : 0;
                tl = __dragonbones_timeline(kind, b, keys, anim, 2, both, ctx, t);
                if (tl == undefined) break;
                bone_tl[b] ??= [];
                array_push(bone_tl[b], tl);
                bone_seen[b] = true;
                break;
            case 50:
                if (b < 0 || arm.bone_surface[b] == undefined) break;
                ctx.geo = undefined;
                ctx.n = array_length(arm.bone_surface[b].v);
                tl = __dragonbones_timeline(50, b, keys, anim, ctx.n, read_deform, ctx, t);
                if (tl == undefined) break;
                array_push(anim.surfaces, tl);
                bone_seen[b] = true;
                break;
            case 60:
                if (b < 0) break;
                ctx.def = 1;
                ctx.scale = 100;
                tl = __dragonbones_timeline(60, b, keys, anim, 1, one, ctx, t);
                if (tl == undefined) break;
                array_push(anim.balpha, tl);
                bone_seen[b] = true;
                arm.alpha_used = true;
                break;
            case 20:
                if (s < 0) break;
                ctx.slot = s;
                tl = __dragonbones_timeline(20, s, keys, anim, 1, function(key, frame, vals, ctx) { array_push(vals, __dragonbones_num(key, "value", 0)); }, ctx, t);
                if (tl == undefined) break;
                array_push(anim.displays, tl);
                has_display[s] = true;
                break;
            case 21:
                if (s < 0) break;
                tl = __dragonbones_timeline(21, s, keys, anim, 8, read_colour, ctx, t);
                if (tl == undefined) break;
                array_push(anim.colours, tl);
                has_colour[s] = true;
                break;
            case 22:
                if (s < 0) break;
                ctx.geo = undefined;
                for (j = 0; j < array_length(arm.skins); j++) for (k = 0; k < arm.slot_count; k++) if (arm.skins[j][k] != undefined) for (b = 0; b < array_length(arm.skins[j][k]); b++) {
                    var d = arm.skins[j][k][b];
                    if (d != undefined && d.name == target && d.geo != undefined) ctx.geo = d.geo;
                }
                if (ctx.geo == undefined || (ctx.geo.weighted && ctx.geo.slot_pose == undefined)) break;
                ctx.n = (ctx.geo.weighted ? ctx.geo.total : ctx.geo.count) * 2;
                tl = __dragonbones_timeline(22, s, keys, anim, ctx.n, read_deform, ctx, t);
                if (tl != undefined) array_push(anim.deforms, [s, ctx.geo, tl]);
                break;
            case 23:
                if (s < 0) break;
                ctx.scale = 1;
                tl = __dragonbones_timeline(23, s, keys, anim, 1, one, ctx, t);
                if (tl == undefined) break;
                array_push(anim.zindex, tl);
                arm.z_used = true;
                break;
            case 24:
                if (s < 0) break;
                ctx.def = 1;
                ctx.scale = 100;
                tl = __dragonbones_timeline(24, s, keys, anim, 1, one, ctx, t);
                if (tl == undefined) break;
                array_push(anim.salpha, tl);
                arm.alpha_used = true;
                break;
            case 30:
                if (k < 0) break;
                ctx.def = 1;
                ctx.scale = 100;
                tl = __dragonbones_timeline(30, k, keys, anim, 2, both, ctx, t);
                if (tl == undefined) break;
                array_push(anim.cons, tl);
                con_seen[k] = true;
                break;
            case 40: case 41: case 42:
                if (__dragonbones_find(arm.anim_index, target) < 0) break;
                ctx.def = kind == 41 ? 1 : 0;
                ctx.scale = 10000;
                tl = __dragonbones_timeline(kind, target, keys, anim, kind == 42 ? 2 : 1, kind == 42 ? both : one, ctx, t);
                if (tl == undefined) break;
                j = 0;
                while (j < array_length(anim.anims) && anim.anims[j].name != target) j++;
                if (j == array_length(anim.anims)) array_push(anim.anims, { name: target, list: [] });
                array_push(anim.anims[j].list, { tl: tl, x: __dragonbones_num(t, "x", 0), y: __dragonbones_num(t, "y", 0) });
                break;
            default: __dragonbones_warn("a timeline of kind " + string(kind) + " in '" + name + "' was left out");
        }
    }

    for (i = 0; i < arm.bone_count; i++) {
        if (bone_tl[i] != undefined && array_length(bone_tl[i]) > 0) array_push(anim.bones, i, bone_tl[i]);
        else if (!bone_seen[i]) array_push(anim.bone_free, i);
    }
    for (i = 0; i < arm.slot_count; i++) {
        if (!has_display[i]) array_push(anim.display_free, i);
        if (!has_colour[i]) array_push(anim.colour_free, i);
    }
    for (i = 0; i < array_length(arm.cons); i++) if (!con_seen[i]) array_push(anim.con_free, i);

    // Events: [frames, list of actions for each]
    if (array_length(ctx.acts) > 0) {
        var frames = [], acts = [];
        for (i = 0; i < array_length(ctx.acts); i++) {
            if (ctx.acts[i].frame > anim.frames && i > 0) break;
            array_push(frames, ctx.acts[i].frame);
            array_push(acts, ctx.acts[i].list);
        }
        anim.acts = [frames, acts];
    }
    return anim;
}

/// What a key moves the points of a mesh or surface by. On a mesh with weights that becomes one movement for each of the bones of a point.
function __dragonbones_read_deform(key, vals, ctx) {
    var v = __dragonbones_get(key, "vertices", undefined) ?? __dragonbones_get(key, "value", undefined), off = __dragonbones_num(key, "offset", 0), geo = ctx.geo, n, i, j, k, p, xx, yy, dx, dy, m, sp, inv;
    if (!is_array(v)) v = [];
    n = array_length(v);
    if (geo == undefined || !geo.weighted) {
        for (i = 0; i < ctx.n; i++) array_push(vals, i >= off && i - off < n ? v[i - off] : 0);
        return;
    }
    sp = geo.slot_pose;
    inv = geo.bone_poses;
    p = 0;
    if (sp == undefined) {
        repeat (ctx.n) array_push(vals, 0);
        return;
    }
    for (i = 0; i < geo.count; i++) {
        k = i * 2;
        xx = k >= off && k - off < n ? v[k - off] : 0;
        k++;
        yy = k >= off && k - off < n ? v[k - off] : 0;
        dx = sp[0] * xx + sp[2] * yy;
        dy = sp[1] * xx + sp[3] * yy;
        k = geo.flat[p++];
        for (j = 0; j < k; j++) {
            m = inv[geo.flat[p]];
            array_push(vals, m[0] * dx + m[2] * dy, m[1] * dx + m[3] * dy);
            p += 4;
        }
    }
}

/// The order in which the slots are drawn: a list of slots, or 0 for the order of the file. `list` holds slot, places to move, slot, places to move...
function __dragonbones_order(count, list) {
    var n = array_length(list), rest = [], out = array_create(count, -1), at = 0, i, place;
    if (n < 2) return 0;
    for (i = 0; i + 1 < n; i += 2) {
        while (at < count && at != list[i]) array_push(rest, at++);
        if (at >= count) break;
        place = at + list[i + 1];
        if (place >= 0 && place < count) out[place] = at;
        else array_push(rest, at);
        at++;
    }
    while (at < count) array_push(rest, at++);
    for (i = count - 1; i >= 0; i--) if (out[i] == -1) out[i] = array_length(rest) > 0 ? array_pop(rest) : 0;
    return out;
}
