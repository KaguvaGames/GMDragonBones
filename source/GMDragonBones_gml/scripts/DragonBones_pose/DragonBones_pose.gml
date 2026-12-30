// GMDragonBones: working out the pose. A port of the official runtime (https://github.com/DragonBones/DragonBonesJS, MIT): see LICENSE-THIRD-PARTY.txt.
//
// A character is made of parts: its own armature, and one more for each armature that a slot shows.
// All positions here are in the armature's own space, with Y down, angles in radians.

/// One armature that is playing.
function DragonBonesPart(_arm, _depth) constructor {
    arm = _arm;
    depth_in = _depth;
    var n = _arm.bone_count, s = _arm.slot_count, i;
    pose = __dragonbones_copy(_arm.zero);     // what the animations add to each bone: x, y, rotation, skew, scale, scale
    gl = __dragonbones_copy(_arm.zero);       // each bone in the armature, as numbers
    wm = array_create(n * 6, 0);              // and as a matrix
    rm = array_create(n * 6, 0);              // and as a matrix in the room
    stale = array_create(n, false);           // gl has to be worked out again from wm
    ready = array_create(n, false);
    surf = undefined;
    moves = undefined;
    steers = undefined;                       // animations inside others that the game steers

    table = array_create(s, undefined);       // displays of each slot with the skins that are on
    disp = array_create(s, -1);               // the display that is shown
    asked = array_create(s, -2);              // the display that the animations last asked for
    forced = undefined;
    col = __dragonbones_copy(_arm.slot_colour);
    def = array_create(s, undefined);         // for each display of a slot: how its points are moved
    kids = array_create(s, undefined);        // for each display of a slot: the part it shows
    shown = array_create(s, undefined);
    has_kids = false;

    places = 0;                               // the order of the slots that the animation set, or 0
    order = [];
    for (i = 0; i < s; i++) order[i] = i;
    base = order;
    alphas = __dragonbones_copy(_arm.bone_alpha);
    slot_alphas = __dragonbones_copy(_arm.slot_alpha);
    all_alphas = array_create(s, 1);
    zs = __dragonbones_copy(_arm.slot_z);

    bends = [];
    weights = [];
    for (i = 0; i < array_length(_arm.cons); i++) {
        bends[i] = _arm.cons[i].bend;
        weights[i] = _arm.cons[i].weight;
    }

    states = [];
    last = "";
    actions = [];
    fresh = false;
    first = true;       // answer of __dragonbones_share
    shares = [undefined, undefined, undefined, undefined, undefined, undefined];

    if (_arm.has_surface) {
        surf = array_create(n, undefined);
        for (i = 0; i < n; i++) if (_arm.bone_surface[i] != undefined) surf[i] = __dragonbones_surface_space(_arm, i);
    }
}

/// One animation that is playing on a part.
function DragonBonesState(_anim, _rate) constructor {
    anim = _anim;
    rate = _rate;
    track = 0;
    weight = 1;
    w = 0;              // weight with the fade in it
    speed = 1;
    times = 0;          // rounds to play, 0 = without end
    fade = -1;          // -1 coming, 0 there, 1 leaving
    sub = -1;           // -1 fade not begun, 0 going on, 1 just over
    fade_time = 0;
    fade_total = 0;
    progress = 0;
    moving = 3;         // bit 1: not held by a fade, bit 2: not stopped
    control = true;     // sets displays, colours
    active = true;      // sends events
    reset = true;       // what the animation does not move goes back to the setup
    posing = true;
    done = -1;          // -1 not begun, 0 playing, 1 at its end
    finished = false;
    time = 0;
    now = 0;
    frame = 0;
    rounds = 0;
    act = -1;
    wrap = -1;          // the frame where it began to fade out: while it stays there, turns count from -180 to 180 degrees
    wrap_keys = undefined;   // the same for bones that hold still at a key
    leave = -1;         // seconds of fading out once it has ended, -1 = stay
    parent = undefined;
    kids = undefined;
    param = 0;
    place = 0;
    heard = 0;
    left = undefined;
    right = undefined;
    order_key = -1;
    disp_key = array_create(array_length(_anim.displays), -1);
    col_key = array_create(array_length(_anim.colours), -1);
    con_key = array_create(array_length(_anim.cons), -1);
    con_frame = -1;
    free_done = false;
    map = undefined;    // which display each deform timeline belongs to
}

// ---- time ---------------------------------------------------------------------------------------

/// Number of the key at a frame: the last one that is not later.
function __dragonbones_key(pos, frame) {
    var lo = 0, hi = array_length(pos) - 1, mid;
    while (lo < hi) {
        mid = (lo + hi + 1) >> 1;
        if (pos[mid] <= frame) lo = mid;
        else hi = mid - 1;
    }
    return lo;
}

/// Finds where a timeline is: puts the key, the key after it (or -1) and how far between them into places 11, 12 and 13 of the timeline.
function __dragonbones_at(tl, st) {
    var n = tl[1], k = 0, nx = -1, t = 0;
    if (n > 1) {
        var f = st.frame, pos = tl[2], i, kind;
        if (tl[7] != 1 || tl[8] != 0) f = __dragonbones_own_time(tl, st);
        i = floor(f);
        k = tl[10];
        if (pos[k] > i) k = __dragonbones_key(pos, i);
        else if (k + 1 < n && pos[k + 1] <= i) k = k + 2 < n && pos[k + 2] <= i ? __dragonbones_key(pos, i) : k + 1;
        tl[@ 10] = k;
        kind = tl[3][k];
        if (kind != 0) {
            if (k + 1 < n) {
                nx = k + 1;
                t = (f - pos[k]) / (pos[nx] - pos[k]);
            }
            else if (st.times == 0 || st.rounds < st.times - 1) {
                // The last key of a loop leads back to the first.
                nx = 0;
                t = (f - pos[k]) / (st.anim.frames - pos[k]);
            }
            if (nx >= 0 && kind != 1) t = __dragonbones_ease(kind, tl[4][k], t);
        }
    }
    tl[@ 11] = k;
    tl[@ 12] = nx;
    tl[@ 13] = t;
}

function __dragonbones_ease(kind, c, t) {
    var v;
    switch (kind) {
        case 3: v = t * t; break;
        case 4: v = 1 - (1 - t) * (1 - t); break;
        case 5: v = 0.5 * (1 - cos(t * __DBO_PI)); break;
        default:
            var n = array_length(c) + 1, i;
            if (t <= 0) return 0;
            if (t >= 1) return 1;
            i = floor(t * n);
            v = i == 0 ? 0 : c[i - 1];
            return v + ((i >= n - 1 ? 1 : c[i]) - v) * (t * n - i);
    }
    return (v - t) * c + t;
}

/// Frame of a timeline that runs at its own speed or starts later than its animation.
function __dragonbones_own_time(tl, st) {
    var d = st.anim.duration, t = st.time * tl[7] + tl[8] * d, total = st.times * d;
    if (d <= 0) return 0;
    if (st.times > 0 && ((t - total) * __DBO_EXACT >= 0 || (t + total) * __DBO_EXACT <= 0)) t = t < 0 ? 0 : d;
    else t = t < 0 ? d - ((-t) mod d) : t mod d;
    return t * st.rate;
}

/// Works out where in its animation a state is, and sends the events on the way. With `jump` nothing is sent.
function __dragonbones_clock(ch, p, st, jump) {
    var was = st.done, was_rounds = st.rounds, was_now = st.now, a = st.anim, d = a.duration, t = st.time, total = st.times * d;
    if (st.times > 0 && ((t - total) * __DBO_EXACT >= 0 || (t + total) * __DBO_EXACT <= 0)) {
        if (st.done <= 0 && st.moving == 3) st.done = 1;
        st.rounds = st.times;
        st.now = t < 0 ? 0 : (st.done == 1 ? d + 0.000001 : d);
    }
    else {
        if (st.done != 0 && st.moving == 3) st.done = 0;
        if (t * __DBO_EXACT < 0) {
            st.rounds = floor(-t / d);
            st.now = d - ((-t) mod d);
        }
        else {
            st.rounds = floor(t / d);
            st.now = t mod d;
        }
    }
    st.frame = st.now * st.rate;
    if (jump) {
        st.act = -1;
        __dragonbones_forget_keys(st, true);
        return;
    }
    if (st.rounds == was_rounds && (st.now - was_now) * __DBO_EXACT == 0) return;
    if ((was < 0 && st.done != was) || (st.done <= 0 && st.rounds != was_rounds)) {
        st.act = -1;
        __dragonbones_forget_keys(st, was < 0);
    }
    if (was < 0) {
        if (st.done == was) return;
        if (st.control && st.reset) p.places = 0;
        if (st.active) __dragonbones_note(ch, p, "start", st);
    }
    if (!st.active) return;
    var loop = st.rounds != was_rounds, over = loop && st.done > 0, acts = a.acts, n = acts == undefined ? 0 : array_length(acts[0]), guard = 0, k, c, frames, rate = st.rate;
    if (n > 1) {
        frames = acts[0];
        k = __dragonbones_key(frames, floor(st.frame));
        if (k != st.act) {
            c = st.act;
            st.act = k;
            if (st.speed < 0) {
                if (c < 0) {
                    c = __dragonbones_key(frames, floor(was_now * rate));
                    if (!loop && c == k) c = -1;
                }
                while (c >= 0 && guard++ <= n) {
                    __dragonbones_cross(ch, p, st, frames[c], acts[1][c]);
                    if (loop && c == 0) {
                        __dragonbones_note(ch, p, "loop", st);
                        loop = false;
                    }
                    c = c > 0 ? c - 1 : n - 1;
                    if (c == k) break;
                }
            }
            else {
                if (c < 0) {
                    c = __dragonbones_key(frames, floor(was_now * rate));
                    if (!loop) {
                        if ((was_now - frames[c] / rate) * __DBO_EXACT <= 0) c = c > 0 ? c - 1 : n - 1;
                        else if (c == k) c = -1;
                    }
                }
                while (c >= 0 && guard++ <= n) {
                    c = c < n - 1 ? c + 1 : 0;
                    __dragonbones_cross(ch, p, st, frames[c], acts[1][c]);
                    if (loop && c == 0) {
                        __dragonbones_note(ch, p, "loop", st);
                        loop = false;
                    }
                    if (c == k) break;
                }
            }
        }
    }
    else if (st.act < 0) {
        st.act = 0;
        if (n == 1) {
            if (!loop) {
                if ((was_now - acts[0][0] / rate) * __DBO_EXACT <= 0) __dragonbones_cross(ch, p, st, acts[0][0], acts[1][0]);
            }
            else {
                if (st.speed >= 0) {
                    __dragonbones_note(ch, p, "loop", st);
                    loop = false;
                }
                __dragonbones_cross(ch, p, st, acts[0][0], acts[1][0]);
            }
        }
    }
    if (loop) __dragonbones_note(ch, p, "loop", st);
    if (over) __dragonbones_note(ch, p, "complete", st);
}

function __dragonbones_forget_keys(st, whole) {
    // Timelines with one key speak only once, unless the time is set.
    var i, a = st.anim;
    st.finished = false;
    if (a.order != undefined && (whole || a.order[1] > 1)) st.order_key = -1;
    if (whole) st.free_done = false;
    for (i = array_length(st.disp_key) - 1; i >= 0; i--) if (whole || a.displays[i][1] > 1) st.disp_key[i] = -1;
    for (i = array_length(st.col_key) - 1; i >= 0; i--) if (whole || a.colours[i][1] > 1) st.col_key[i] = -1;
    for (i = array_length(st.con_key) - 1; i >= 0; i--) if (whole || a.cons[i][1] > 1) st.con_key[i] = -1;
}

/// Sends the actions of a key: animations to start wait until the pose is done.
function __dragonbones_cross(ch, p, st, frame, list) {
    if (frame > st.anim.frames) return;
    for (var i = 0; i < array_length(list); i++) {
        var e = list[i];
        if (e.type == 0) array_push(p.actions, e);
        else __dragonbones_note(ch, p, e.type == 11 ? "sound" : "event", st, e, frame / st.rate);
    }
}

/// Keeps something to tell the game once the pose is ready.
function __dragonbones_note(ch, p, kind, st, e = undefined, time = 0) {
    if (ch.calls[$ "k:" + kind] == undefined) return;
    var info = { name: st.anim.name, animation: st.anim.name, track: st.track, armature: p.arm.name };
    if (e != undefined) {
        info.name = e.name;
        info.time = time;
        info.bone = e.bone < 0 ? "" : p.arm.bone_names[e.bone];
        info.slot = e.slot < 0 ? "" : p.arm.slot_names[e.slot];
        info.ints = e.ints;
        info.floats = e.floats;
        info.strings = e.strings;
    }
    array_push(ch.notes, [kind, info]);
}

// ---- playing ------------------------------------------------------------------------------------

/// Starts an animation on a part. `times` -1 = as the file says. `held`: both animations stand still while they fade, as the official runtime does.
function __dragonbones_start(p, name, fade, times, track, held, parent = undefined) {
    var a = __dragonbones_anim(p.arm, name), st, i, j, n, k;
    if (a == undefined) return undefined;
    n = array_length(p.states);
    if (fade < 0) fade = a.fade;
    if (n == 0) fade = 0;
    if (parent == undefined) for (i = 0; i < n; i++) if (p.states[i].parent == undefined && p.states[i].track == track) __dragonbones_leave(p, p.states[i], fade, held);
    st = new DragonBonesState(a, p.arm.frame_rate);
    st.track = track;
    st.speed = 1 / a.scale;
    st.times = a.frames > 0 ? (times < 0 ? a.times : times) : 1;
    st.fade_total = fade;
    st.moving = held ? 2 : 3;
    st.parent = parent;
    if (fade <= 0) st.progress = 0.999999;
    if (track != 0 || parent != undefined) st.reset = false;
    i = 0;
    while (i < n && p.states[i].track >= track) i++;
    array_insert(p.states, i, st);
    if (p.has_kids) __dragonbones_start_inside(p, a.name, held);
    n = array_length(a.anims);
    if (n > 0) {
        st.kids = [];
        for (i = 0; i < n; i++) {
            if (a.anims[i].name == a.name || (parent != undefined && parent.anim.name == a.anims[i].name)) continue;
            // Two animations may steer the same one, each in its own way (one its time, one its value).
            k = undefined;
            for (j = 0; j < array_length(p.states); j++) if (p.states[j].fade <= 0 && p.states[j].track == track && p.states[j] != st && p.states[j].anim.name == a.anims[i].name) {
                k = p.states[j];
                break;
            }
            if (k == undefined) {
                k = __dragonbones_start(p, a.anims[i].name, 0, 1, track, false, st);
                if (k == undefined) continue;
            }
            else {
                var from = array_get_index(p.states, st);
                if (j < from) {
                    array_delete(p.states, from, 1);
                    array_insert(p.states, j, st);
                }
            }
            k.active = false;
            k.moving = 0;
            k.reset = false;
            array_push(st.kids, [k, a.anims[i].list]);
            for (var j = 0; j < array_length(a.anims[i].list); j++) if (a.anims[i].list[j].tl[0] == 40) {
                st.reset = false;
                k.parent = st;
                if (a.blend == 1) {
                    k.place = a.anims[i].list[j].x;
                    k.weight = 0;
                }
            }
        }
    }
    if (parent == undefined) p.last = a.name;
    return st;
}

/// A part that is shown in a slot and has an animation of the same name plays it along.
function __dragonbones_start_inside(p, name, held) {
    for (var s = 0; s < p.arm.slot_count; s++) {
        var k = p.shown[s];
        if (k == undefined || __dragonbones_find(k.arm.anim_index, name) < 0) continue;
        var on = false;
        for (var i = 0; i < array_length(k.states); i++) if (k.states[i].anim.name == name) on = true;
        if (!on) __dragonbones_start(k, name, -1, -1, 0, held);
    }
}

/// Lets a state fade out.
function __dragonbones_leave(p, st, seconds, held) {
    if (seconds < 0) seconds = 0;
    if (held) st.moving &= 2;
    if (st.fade > 0) {
        if (seconds > st.fade_total - st.fade_time) return;
    }
    else {
        st.fade = 1;
        st.sub = -1;
        st.wrap = st.frame;
        var list = st.anim.bones, tl;
        st.wrap_keys = array_create(array_length(list) div 2, -1);
        for (var i = 0; i < array_length(list); i += 2) for (var j = 0; j < array_length(list[i + 1]); j++) {
            tl = list[i + 1][j];
            if (tl[0] == __DBO_BONE_MOVE || tl[0] == __DBO_BONE_SIZE) continue;
            __dragonbones_at(tl, st);
            if (tl[12] < 0) st.wrap_keys[i div 2] = tl[11];
        }
        if (seconds <= 0 || st.progress <= 0) st.progress = 0.000001;
        if (st.kids != undefined) for (var i = 0; i < array_length(st.kids); i++) __dragonbones_leave(p, st.kids[i][0], 999999, true);
    }
    st.control = false;
    st.fade_total = (st.progress - 0.000001) * __DBO_EXACT > 0 ? seconds / st.progress : 0;
    st.fade_time = st.fade_total * (1 - st.progress);
}

/// Sets the time of a state. Rounds that are over stay counted.
function __dragonbones_seek(ch, p, st, value) {
    var d = st.anim.duration, rounds = st.rounds - (st.done > 0 ? 1 : 0);
    if (d <= 0) return;
    if (value * __DBO_EXACT < 0 || (d - value) * __DBO_EXACT < 0) {
        value = (value < 0 ? -((-value) mod d) : value mod d) + rounds * d;
        if (value < 0) value += d;
    }
    if (st.times > 0 && rounds == st.times - 1 && (value - d) * __DBO_EXACT == 0 && st.parent == undefined) value = d - 0.000001;
    if ((st.time - value) * __DBO_EXACT == 0) return;
    st.time = value;
    __dragonbones_clock(ch, p, st, true);
}

/// Moves every animation of a part on, and lets them set the pose of the bones, the displays, colours and everything else.
function __dragonbones_advance(ch, p, dt) {
    var states = p.states, n = array_length(states), i, st, gone = false, many;
    for (i = 0; i < n; i++) {
        st = states[i];
        if ((st.fade > 0 && st.sub > 0) || (st.parent != undefined && st.parent.sub == 2)) {
            st.sub = 2;   // out
            gone = true;
        }
    }
    if (gone) {
        var left = [];
        for (i = 0; i < n; i++) if (states[i].sub != 2) array_push(left, states[i]);
        p.states = left;
        states = left;
        n = array_length(left);
    }
    many = n > 1;
    if (many) __dragonbones_share_reset(p);
    if (p.arm.alpha_used) {
        array_copy(p.alphas, 0, p.arm.bone_alpha, 0, p.arm.bone_count);
        array_copy(p.slot_alphas, 0, p.arm.slot_alpha, 0, p.arm.slot_count);
    }
    if (p.arm.z_used) array_copy(p.zs, 0, p.arm.slot_z, 0, p.arm.slot_count);
    for (i = 0; i < n; i++) __dragonbones_advance_state(ch, p, states[i], dt, many);
}

function __dragonbones_advance_state(ch, p, st, dt, many) {
    var a = st.anim, i, n, tl, v, w, k, o, s, t, nx, away;
    if (st.fade != 0 || st.sub != 0) {
        away = st.fade > 0;
        if (st.sub < 0) st.sub = 0;
        st.fade_time += dt;
        if ((st.fade_time - st.fade_total) * __DBO_EXACT >= 0) {
            st.sub = 1;
            st.progress = away ? 0 : 1;
        }
        else if (st.fade_time > 0) st.progress = away ? 1 - st.fade_time / st.fade_total : st.fade_time / st.fade_total;
        else st.progress = away ? 1 : 0;
        if (st.sub > 0 && away && st.parent == undefined) __dragonbones_note(ch, p, "end", st);
        if (st.sub > 0 && !away) {
            st.moving |= 1;
            st.fade = 0;
        }
    }
    if (st.moving == 3) st.time += dt * st.speed;
    st.w = st.weight * st.progress;
    if (st.parent != undefined) st.w *= st.parent.w;
    if (st.done <= 0) __dragonbones_clock(ch, p, st, false);
    if (st.wrap >= 0 && st.frame != st.wrap) st.wrap = -1;
    if (st.weight == 0) return;
    w = st.w;

    // Order of the slots
    if (a.order != undefined && st.fade <= 0 && !st.finished && st.done >= 0) {
        __dragonbones_at(a.order, st);
        k = a.order[11];
        if (k != st.order_key) {
            st.order_key = k;
            p.places = a.order[5][k];
        }
    }

    __dragonbones_apply_bones(p, st, a, w, many);

    // Surfaces and how visible bones are
    n = array_length(a.surfaces);
    for (i = 0; i < n; i++) __dragonbones_apply_points(p, st, a.surfaces[i], p.surf[a.surfaces[i][9]].move, 1, a.surfaces[i][9], w, many);
    if (st.reset && st.posing && p.surf != undefined) for (i = 0; i < array_length(a.bone_free); i++) {
        s = a.bone_free[i];
        if (p.surf[s] == undefined) continue;
        if (many && __dragonbones_share(p, 1, s, st.track, w) < 0) continue;
        if (!many || p.first) {
            v = p.surf[s].move;
            for (k = array_length(v) - 1; k >= 0; k--) v[@ k] = 0;
        }
    }
    n = array_length(a.balpha);
    for (i = 0; i < n; i++) __dragonbones_apply_one(p, st, a.balpha[i], p.alphas, 2, w, many, 1);

    // Displays and colours
    if (st.control) {
        away = st.fade != 0 || st.sub != 0;
        n = array_length(a.displays);
        if (st.done >= 0 && !st.finished) {
            for (i = 0; i < n; i++) {
                tl = a.displays[i];
                __dragonbones_at(tl, st);
                k = tl[11];
                if (k == st.disp_key[i]) continue;
                st.disp_key[i] = k;
                __dragonbones_ask(p, tl[9], tl[5][k]);
            }
            if (st.reset && st.posing && !st.free_done) {
                for (i = 0; i < array_length(a.display_free); i++) __dragonbones_ask(p, a.display_free[i], p.arm.slot_display[a.display_free[i]]);
                st.free_done = true;
            }
        }
        n = array_length(a.colours);
        for (i = 0; i < n; i++) {
            tl = a.colours[i];
            __dragonbones_at(tl, st);
            k = tl[11];
            nx = tl[12];
            if (nx < 0 && k == st.col_key[i]) continue;
            st.col_key[i] = away ? -1 : k;   // while fading it has to come again
            t = tl[13];
            v = tl[5];
            o = tl[9] * 8;
            k *= 8;
            nx *= 8;
            var mix = away ? st.progress * st.progress * st.progress * st.progress : 1, c = p.col, j, xx;
            for (j = 0; j < 8; j++) {
                xx = v[k + j];
                if (nx >= 0) xx += (v[nx + j] - xx) * t;
                c[@ o + j] += (xx - c[o + j]) * mix;
            }
        }
        if (st.reset && st.posing) {
            var mix = away ? st.progress * st.progress * st.progress * st.progress : 1, c = p.col, setup = p.arm.slot_colour, j;
            for (i = 0; i < array_length(a.colour_free); i++) {
                o = a.colour_free[i] * 8;
                for (j = 0; j < 8; j++) c[@ o + j] += (setup[o + j] - c[o + j]) * mix;
            }
        }
    }

    // Meshes that bend, how visible slots are, their order
    __dragonbones_apply_deforms(p, st, a, w, many);
    n = array_length(a.zindex);
    for (i = 0; i < n; i++) __dragonbones_apply_one(p, st, a.zindex[i], p.zs, 5, w, many, infinity);
    n = array_length(a.salpha);
    for (i = 0; i < n; i++) __dragonbones_apply_one(p, st, a.salpha[i], p.slot_alphas, 4, w, many, 1);

    // IK
    if (st.fade <= 0) {
        n = array_length(a.cons);
        if (!st.finished) for (i = 0; i < n; i++) {
            tl = a.cons[i];
            __dragonbones_at(tl, st);
            k = tl[11];
            nx = tl[12];
            if (k == st.con_key[i] && (nx < 0 || st.frame == st.con_frame)) continue;
            st.con_key[i] = k;
            v = tl[5];
            t = tl[13];
            p.bends[tl[9]] = v[k * 2] > 0;
            p.weights[tl[9]] = nx < 0 ? v[k * 2 + 1] : v[k * 2 + 1] + (v[nx * 2 + 1] - v[k * 2 + 1]) * t;
        }
        st.con_frame = st.frame;
        if (st.reset && st.posing) for (i = 0; i < array_length(a.con_free); i++) {
            k = a.con_free[i];
            p.bends[k] = p.arm.cons[k].bend;
            p.weights[k] = p.arm.cons[k].weight;
        }
    }

    if (st.kids != undefined) __dragonbones_steer(ch, p, st);
    if (st.done > 0) st.finished = true;
    if (st.fade == 0) {
        if (st.sub > 0) {
            st.sub = 0;
            st.posing = false;
        }
        if (st.done > 0 && st.leave >= 0) __dragonbones_leave(p, st, st.leave, false);
    }
}

/// An animation made of others: sets their time and how much each counts.
function __dragonbones_steer(ch, p, st) {
    var i, j, k, tl, v, xx, nx, dl = 100, dr = 100, left = undefined, right = undefined, d, steered;
    for (i = 0; i < array_length(st.kids); i++) {
        k = st.kids[i][0];
        steered = undefined;
        if (p.steers != undefined) steered = p.steers[$ "k:" + k.anim.name];
        if (steered != undefined) {
            // The game holds it: see dragonbones_steer.
            if (k.anim.blend == 1) k.param = steered;
            else __dragonbones_seek(ch, p, k, clamp(steered, 0, 1) * k.anim.duration);
        }
        for (j = 0; j < array_length(st.kids[i][1]); j++) {
            tl = st.kids[i][1][j].tl;
            if (steered != undefined && tl[0] == (k.anim.blend == 1 ? 42 : 40)) continue;
            __dragonbones_at(tl, st);
            v = tl[5];
            xx = v[tl[11] * tl[6]];
            nx = tl[12];
            if (nx >= 0) xx += (v[nx * tl[6]] - xx) * tl[13];
            switch (tl[0]) {
                case 40: __dragonbones_seek(ch, p, k, xx * k.anim.duration); break;
                case 41: k.weight = xx; break;
                case 42: k.param = xx; break;
            }
            if (st.anim.blend != 1) continue;
            d = st.param - k.place;
            if (d >= 0) {
                if (d < dl) {
                    dl = d;
                    left = k;
                }
            }
            else if (-d < dr) {
                dr = -d;
                right = k;
            }
        }
    }
    if (left == undefined) return;
    if (st.left != left) {
        if (st.left != undefined) st.left.weight = 0;
        st.left = left;
        __dragonbones_forget_keys(left, true);
    }
    if (st.right != right) {
        if (st.right != undefined) st.right.weight = 0;
        st.right = right;
    }
    left.weight = dr / (dl + dr);
    if (right != undefined) right.weight = 1 - left.weight;
}

// ---- sharing between animations -----------------------------------------------------------------

// Animations on a higher track come first and take their share; what they leave goes to the tracks below.
// Kinds: 0 bones, 1 surfaces, 2 alpha of bones, 3 points of meshes, 4 alpha of slots, 5 z of slots.

function __dragonbones_share_reset(p) {
    for (var i = 0; i < 6; i++) p.shares[i] = undefined;
}

/// How much an animation may change something, or -1 for not at all. p.first tells whether it is the first to do so.
function __dragonbones_share(p, kind, i, track, w) {
    var every = p.shares[kind], b;
    if (every == undefined) {
        every = [];
        p.shares[kind] = every;
    }
    b = i < array_length(every) ? every[i] : 0;
    if (!is_array(b)) {
        every[@ i] = [track, 1, w];   // track, what is left, what this track has taken
        p.first = true;
        return w;
    }
    p.first = false;
    if (b[1] <= 0) return -1;
    if (b[0] != track) {
        b[@ 0] = track;
        if (b[2] >= b[1]) {
            b[@ 1] = 0;
            return -1;
        }
        b[@ 1] -= b[2];
        b[@ 2] = 0;
    }
    w *= b[1];
    b[@ 2] += w;
    return w;
}

function __dragonbones_apply_bones(p, st, a, w, many) {
    var list = a.bones, n = array_length(list), pose = p.pose, i, j, b, o, tls, tl, k, nx, t, v, first = true, xx, yy, r, q, share = w, d;
    for (i = 0; i < n; i += 2) {
        b = list[i];
        if (many) {
            share = __dragonbones_share(p, 0, b, st.track, w);
            if (share < 0) continue;
            first = p.first;
        }
        o = b * 6;
        if (first) {
            pose[@ o] = 0;
            pose[@ o + 1] = 0;
            pose[@ o + 2] = 0;
            pose[@ o + 3] = 0;
            pose[@ o + 4] = 1;
            pose[@ o + 5] = 1;
        }
        tls = list[i + 1];
        for (j = array_length(tls) - 1; j >= 0; j--) {
            tl = tls[j];
            __dragonbones_at(tl, st);
            k = tl[11];
            nx = tl[12];
            t = tl[13];
            v = tl[5];
            switch (tl[0]) {
                case __DBO_BONE_MOVE:
                    k *= 2;
                    xx = v[k];
                    yy = v[k + 1];
                    if (nx >= 0) {
                        nx *= 2;
                        xx += (v[nx] - xx) * t;
                        yy += (v[nx + 1] - yy) * t;
                    }
                    pose[@ o] += xx * share;
                    pose[@ o + 1] += yy * share;
                    break;
                case __DBO_BONE_TURN:
                    k *= 2;
                    r = v[k];
                    q = v[k + 1];
                    if (nx > 0) {
                        nx *= 2;
                        r += (v[nx] - r) * t;
                        q += (v[nx + 1] - q) * t;
                    }
                    else if (nx == 0) {
                        r += __dragonbones_turn(v[0] - r) * t;
                        q += __dragonbones_turn(v[1] - q) * t;
                    }
                    if (st.wrap >= 0 || (st.wrap_keys != undefined && nx < 0 && st.wrap_keys[i >> 1] * 2 == k)) {
                        r = __dragonbones_turn(r);
                        q = __dragonbones_turn(q);
                    }
                    pose[@ o + 2] += r * share;
                    pose[@ o + 3] += q * share;
                    break;
                case __DBO_BONE_SIZE:
                    k *= 2;
                    xx = v[k];
                    yy = v[k + 1];
                    if (nx >= 0) {
                        nx *= 2;
                        xx += (v[nx] - xx) * t;
                        yy += (v[nx + 1] - yy) * t;
                    }
                    pose[@ o + 4] += (xx - 1) * share;
                    pose[@ o + 5] += (yy - 1) * share;
                    break;
                default:
                    k *= 6;
                    nx *= 6;
                    xx = v[k];
                    yy = v[k + 1];
                    r = v[k + 2];
                    q = v[k + 3];
                    if (nx >= 0) {
                        xx += (v[nx] - xx) * t;
                        yy += (v[nx + 1] - yy) * t;
                        if (nx == 0) {
                            // Only the last key of a loop leads to key 0.
                            r += __dragonbones_turn(v[2] - r) * t;
                            q += __dragonbones_turn(v[3] - q) * t;
                        }
                        else {
                            r += (v[nx + 2] - r) * t;
                            q += (v[nx + 3] - q) * t;
                        }
                    }
                    if (st.wrap >= 0 || (st.wrap_keys != undefined && nx < 0 && st.wrap_keys[i >> 1] * 6 == k)) {
                        r = __dragonbones_turn(r);
                        q = __dragonbones_turn(q);
                    }
                    pose[@ o] += xx * share;
                    pose[@ o + 1] += yy * share;
                    pose[@ o + 2] += r * share;
                    pose[@ o + 3] += q * share;
                    xx = v[k + 4];
                    yy = v[k + 5];
                    if (nx >= 0) {
                        xx += (v[nx + 4] - xx) * t;
                        yy += (v[nx + 5] - yy) * t;
                    }
                    pose[@ o + 4] += (xx - 1) * share;
                    pose[@ o + 5] += (yy - 1) * share;
            }
        }
    }
    if (!st.reset || !st.posing) return;
    // Bones that this animation does not move go to the setup while it fades in.
    list = a.bone_free;
    n = array_length(list);
    for (i = 0; i < n; i++) {
        b = list[i];
        if (many) {
            if (__dragonbones_share(p, 0, b, st.track, w) < 0 || !p.first) continue;
        }
        o = b * 6;
        pose[@ o] = 0;
        pose[@ o + 1] = 0;
        pose[@ o + 2] = 0;
        pose[@ o + 3] = 0;
        pose[@ o + 4] = 1;
        pose[@ o + 5] = 1;
    }
}

/// A timeline with one number, mixed with the setup that is in `out` already.
function __dragonbones_apply_one(p, st, tl, out, kind, w, many, most) {
    var i = tl[9], v = tl[5], xx, now;
    if (many) {
        w = __dragonbones_share(p, kind, i, st.track, w);
        if (w < 0) return;
    }
    __dragonbones_at(tl, st);
    xx = v[tl[11]];
    if (tl[12] >= 0) xx += (v[tl[12]] - xx) * tl[13];
    var setup = kind == 2 ? p.arm.bone_alpha[i] : (kind == 4 ? p.arm.slot_alpha[i] : p.arm.slot_z[i]);
    out[@ i] = min(most, out[i] + (xx - setup) * w);
}

/// A timeline that moves points.
function __dragonbones_apply_points(p, st, tl, out, kind, i, w, many) {
    var n = tl[6], v = tl[5], k, nx, t, j, first = true;
    if (many) {
        w = __dragonbones_share(p, kind, i, st.track, w);
        if (w < 0) return;
        first = p.first;
    }
    __dragonbones_at(tl, st);
    k = tl[11] * n;
    nx = tl[12] * n;
    t = tl[13] * w;
    if (first) {
        if (nx < 0) for (j = 0; j < n; j++) out[@ j] = v[k + j] * w;
        else for (j = 0; j < n; j++) out[@ j] = v[k + j] * (w - t) + v[nx + j] * t;
    }
    else if (nx < 0) for (j = 0; j < n; j++) out[@ j] += v[k + j] * w;
    else for (j = 0; j < n; j++) out[@ j] += v[k + j] * (w - t) + v[nx + j] * t;
}

function __dragonbones_apply_deforms(p, st, a, w, many) {
    var i, j, s, n = array_length(a.deforms), e, every, k;
    if (n > 0) {
        if (st.map == undefined) {
            // Which display of the slot has the mesh, with the skins that are on now.
            st.map = array_create(n, -1);
            for (i = 0; i < n; i++) {
                every = p.table[a.deforms[i][0]];
                if (all != undefined) for (j = 0; j < array_length(every); j++) if (every[j] != undefined && every[j].geo == a.deforms[i][1]) {
                    st.map[i] = j;
                    break;
                }
            }
        }
        for (i = 0; i < n; i++) {
            j = st.map[i];
            if (j < 0) continue;
            e = a.deforms[i];
            s = e[0];
            if (p.def[s] == undefined) p.def[s] = array_create(array_length(p.table[s]), undefined);
            if (p.def[s][j] == undefined) p.def[s][@ j] = array_create(e[2][6], 0);
            __dragonbones_apply_points(p, st, e[2], p.def[s][j], 3, s * 64 + j, w, many);
        }
    }
    if (!st.reset || !st.posing) return;
    for (s = 0; s < p.arm.slot_count; s++) {
        if (p.def[s] == undefined) continue;
        for (j = 0; j < array_length(p.def[s]); j++) {
            e = p.def[s][j];
            if (e == undefined) continue;
            k = false;
            for (i = 0; i < n; i++) if (st.map[i] == j && a.deforms[i][0] == s) k = true;
            if (k) continue;
            if (many && (__dragonbones_share(p, 3, s * 64 + j, st.track, w) < 0 || !p.first)) continue;
            for (i = array_length(e) - 1; i >= 0; i--) e[@ i] = 0;
        }
    }
}

/// An animation asks for a display. What the game has set itself stays until the animation asks for another one.
function __dragonbones_ask(p, s, i) {
    if (p.asked[s] == i) return;
    p.asked[s] = i;
    p.disp[s] = min(i, (p.table[s] == undefined ? 0 : array_length(p.table[s])) - 1);
}

// ---- bones --------------------------------------------------------------------------------------

/// Works out all bones, slots and the order of a part.
function __dragonbones_solve(ch, p) {
    var arm = p.arm, n = arm.bone_count, i, j, cons = arm.con_of, c, ready = p.ready, s;
    for (i = 0; i < n; i++) ready[@ i] = false;
    for (i = 0; i < n; i++) {
        c = cons[i];
        if (c != undefined) for (j = 0; j < array_length(c); j++) {
            if (arm.cons[c[j]].kind == 0) __dragonbones_ik(ch, p, arm.cons[c[j]], p.bends[c[j]], p.weights[c[j]]);
            else __dragonbones_path(ch, p, arm.cons[c[j]]);
        }
        if (!ready[i]) __dragonbones_bone(ch, p, i);
        if (p.surf != undefined && p.surf[i] != undefined) __dragonbones_surface_done(p, i);
    }

    // Order of the slots
    if (arm.z_used) {
        var list = [], from = p.places == 0 ? p.base : p.places;
        for (i = 0; i < arm.slot_count; i++) list[i] = [from[i], p.zs[from[i]] * 1000 + i];
        array_sort(list, function(a, b) { return sign(a[1] - b[1]); });
        p.order = [];
        for (i = 0; i < arm.slot_count; i++) p.order[i] = list[i][0];
    }
    else p.order = p.places == 0 ? p.base : p.places;

    // How visible everything is
    if (arm.alpha_used) {
        var al = p.alphas, parent = arm.bone_parent;
        for (i = 0; i < n; i++) if (parent[i] >= 0) al[@ i] *= al[parent[i]];
        for (s = 0; s < arm.slot_count; s++) p.all_alphas[s] = p.slot_alphas[s] * al[arm.slot_bone[s]];
    }
}

/// Works out one bone from its parent.
function __dragonbones_bone(ch, p, b) {
    var arm = p.arm, o = b * 6, setup = arm.bone_setup, pose = p.pose, gl = p.gl, wm = p.wm, parent = arm.bone_parent[b], flags = arm.bone_flags[b], move = p.moves == undefined ? undefined : p.moves[b];
    p.ready[@ b] = true;
    if (p.surf != undefined && p.surf[b] != undefined) {
        __dragonbones_surface_bone(p, b);
        return;
    }
    var xx = setup[o] + pose[o], yy = setup[o + 1] + pose[o + 1], r = setup[o + 2] + pose[o + 2], k = setup[o + 3] + pose[o + 3], sx = setup[o + 4] * pose[o + 4], sy = setup[o + 5] * pose[o + 5];
    var a, c, d, e, q, pa, pb, pc, pd, m;
    if (move != undefined && move.adjust != undefined) {
        r -= move.adjust[0] * __DBO_RAD;
        sx *= move.adjust[1];
        sy *= move.adjust[2];
    }
    p.stale[@ b] = false;
    if (parent < 0) {
        a = cos(r);
        e = sin(r);
        wm[@ o] = a * sx;
        wm[@ o + 1] = e * sx;
        if (k != 0) {
            a = cos(r + k);
            e = sin(r + k);
        }
        wm[@ o + 2] = -e * sy;
        wm[@ o + 3] = a * sy;
        wm[@ o + 4] = xx;
        wm[@ o + 5] = yy;
    }
    else {
        q = parent * 6;
        var on_surface = p.surf != undefined && p.surf[parent] != undefined;
        if (on_surface) {
            m = __dragonbones_surface_at(p, parent, xx, yy);
            pa = m[0];
            pb = m[1];
            pc = m[2];
            pd = m[3];
            c = m[4];
            d = m[5];
        }
        else {
            pa = wm[q];
            pb = wm[q + 1];
            pc = wm[q + 2];
            pd = wm[q + 3];
            c = wm[q + 4];
            d = wm[q + 5];
        }
        if ((flags & 4) && on_surface && p.surf[parent].bone >= 0) {
            if (flags & 2) {
                __dragonbones_open(p, parent);
                r += gl[q + 2];
            }
            m = p.surf[parent].bone;
            __dragonbones_open(p, m);
            sx *= gl[m * 6 + 4];
            sy *= gl[m * 6 + 5];
            // The place is taken through the surface also when the bone does not follow its parent's place.
            a = pa * xx + pc * yy + c;
            yy = pb * xx + pd * yy + d;
            xx = a;
            __dragonbones_write(wm, o, xx, yy, r, k, sx, sy);
        }
        else if ((flags & 4) && !on_surface) {
            if (!(flags & 2)) {
                __dragonbones_open(p, parent);
                r -= gl[q + 2];
            }
            a = cos(r) * sx;
            e = sin(r) * sx;
            wm[@ o] = a * pa + e * pc;
            wm[@ o + 1] = a * pb + e * pd;
            if (k != 0) {
                a = -sin(r + k) * sy;
                e = cos(r + k) * sy;
            }
            else {
                a = -sin(r) * sy;
                e = cos(r) * sy;
            }
            wm[@ o + 2] = a * pa + e * pc;
            wm[@ o + 3] = a * pb + e * pd;
            if (flags & 1) {
                a = pa * xx + pc * yy + c;
                yy = pb * xx + pd * yy + d;
                xx = a;
            }
            wm[@ o + 4] = xx;
            wm[@ o + 5] = yy;
            p.stale[@ b] = true;
        }
        else {
            if (flags & 1) {
                a = pa * xx + pc * yy + c;
                yy = pb * xx + pd * yy + d;
                xx = a;
            }
            if (flags & 2) {
                __dragonbones_open(p, parent);
                a = r + gl[q + 2] + (gl[q + 4] < 0 ? __DBO_PI : 0);
                if (pa * pd - pb * pc < 0) {
                    a -= r * 2;
                    if (flags & 8) k += __DBO_PI;
                }
                r = a;
            }
            __dragonbones_write(wm, o, xx, yy, r, k, sx, sy);
        }
    }
    gl[@ o] = xx;
    gl[@ o + 1] = yy;
    gl[@ o + 2] = r;
    gl[@ o + 3] = k;
    gl[@ o + 4] = sx;
    gl[@ o + 5] = sy;
    if (move != undefined && (move.place != undefined || move.direction != undefined || move.look != undefined)) __dragonbones_move_bone(ch, p, b, move);
}

/// Writes a transform as a matrix into an array.
function __dragonbones_write(m, o, xx, yy, r, k, sx, sy) {
    var a = cos(r), e = sin(r);
    m[@ o] = a * sx;
    m[@ o + 1] = e * sx;
    if (k != 0) {
        a = cos(r + k);
        e = sin(r + k);
    }
    m[@ o + 2] = -e * sy;
    m[@ o + 3] = a * sy;
    m[@ o + 4] = xx;
    m[@ o + 5] = yy;
}

/// Angle of a line, between -90 and 90 degrees.
function __dragonbones_slope(yy, xx) {
    if (xx == 0 && xx * __DBO_EXACT * __DBO_EXACT == 0) return yy > 0 ? __DBO_PI / 2 : (yy < 0 ? -__DBO_PI / 2 : 0);
    return arctan(yy / xx);
}

/// Makes the numbers of a bone (gl) fit its matrix, when they do not.
function __dragonbones_open(p, b) {
    if (!p.stale[b]) return;
    p.stale[@ b] = false;
    var o = b * 6, wm = p.wm, gl = p.gl, a = wm[o], e = wm[o + 1], c = wm[o + 2], d = wm[o + 3], was_x = gl[o + 4], was_y = gl[o + 5], quarter = __DBO_PI / 4, r = __dragonbones_slope(e, a), k = __dragonbones_slope(-c, d), sx, sy;
    sx = r > -quarter && r < quarter ? a / cos(r) : e / sin(r);
    sy = k > -quarter && k < quarter ? d / cos(k) : -c / sin(k);
    if (was_x >= 0 && sx < 0) {
        sx = -sx;
        r -= __DBO_PI;
    }
    if (was_y >= 0 && sy < 0) {
        sy = -sy;
        k -= __DBO_PI;
    }
    gl[@ o] = wm[o + 4];
    gl[@ o + 1] = wm[o + 5];
    gl[@ o + 2] = r;
    gl[@ o + 3] = k - r;
    gl[@ o + 4] = sx;
    gl[@ o + 5] = sy;
}

/// Puts a bone where the game wants it: a place, a direction or a point to look at, in the room.
function __dragonbones_move_bone(ch, p, b, move) {
    var r = ch.room_m, det = r[0] * r[3] - r[1] * r[2], o = b * 6, wm = p.wm, gl = p.gl, dx, dy, xx, yy, mix, more = 0, t, c, s, a, e;
    if (abs(det) * __DBO_EXACT < 1) return;
    __dragonbones_open(p, b);
    if (move.place != undefined) {
        dx = move.place[0] - r[4];
        dy = move.place[1] - r[5];
        xx = (r[3] * dx - r[2] * dy) / det;
        yy = (r[0] * dy - r[1] * dx) / det;
        wm[@ o + 4] += (xx - wm[o + 4]) * move.place[2];
        wm[@ o + 5] += (yy - wm[o + 5]) * move.place[2];
        gl[@ o] = wm[o + 4];
        gl[@ o + 1] = wm[o + 5];
    }
    if (move.look != undefined) {
        dx = move.look[0] - (r[0] * wm[o + 4] + r[2] * wm[o + 5] + r[4]);
        dy = move.look[1] - (r[1] * wm[o + 4] + r[3] * wm[o + 5] + r[5]);
        mix = move.look[2];
        more = move.look[3] * __DBO_RAD;
        if (dx == 0 && dy == 0) return;
    }
    else if (move.direction != undefined) {
        dx = cos(move.direction[0] * __DBO_RAD);
        dy = -sin(move.direction[0] * __DBO_RAD);
        mix = move.direction[1];
    }
    else return;
    if (more != 0) {
        c = cos(-more);
        s = sin(-more);
        xx = dx * c - dy * s;
        dy = dx * s + dy * c;
        dx = xx;
    }
    xx = (r[3] * dx - r[2] * dy) / det;
    yy = (r[0] * dy - r[1] * dx) / det;
    t = __dragonbones_turn(arctan2(yy, xx) - arctan2(wm[o + 1], wm[o])) * mix;
    c = cos(t);
    s = sin(t);
    for (e = 0; e < 4; e += 2) {
        a = wm[o + e];
        wm[@ o + e] = a * c - wm[o + e + 1] * s;
        wm[@ o + e + 1] = a * s + wm[o + e + 1] * c;
    }
    gl[@ o + 2] += t;
}

// ---- IK -----------------------------------------------------------------------------------------

function __dragonbones_ik(ch, p, con, bend, weight) {
    var gl = p.gl, wm = p.wm, root = con.root * 6, target = con.target * 6, r, d;
    if (!p.ready[con.target]) __dragonbones_bone(ch, p, con.target);
    if (!p.ready[con.root]) __dragonbones_bone(ch, p, con.root);
    __dragonbones_open(p, con.root);
    if (con.bone < 0) {
        r = arctan2(gl[target + 1] - gl[root + 1], gl[target] - gl[root]);
        if (gl[root + 4] < 0) r += __DBO_PI;
        gl[@ root + 2] += __dragonbones_turn(r - gl[root + 2]) * weight;
        __dragonbones_write(wm, root, gl[root], gl[root + 1], gl[root + 2], gl[root + 3], gl[root + 4], gl[root + 5]);
        return;
    }
    if (!p.ready[con.bone]) __dragonbones_bone(ch, p, con.bone);
    __dragonbones_open(p, con.bone);
    var b = con.bone * 6, long = p.arm.bone_length[con.bone], xx = wm[b] * long, yy = wm[b + 1] * long, ll = xx * xx + yy * yy, l = sqrt(ll), dx = gl[b] - gl[root], dy = gl[b + 1] - gl[root + 1], pp = dx * dx + dy * dy, q = sqrt(pp);
    var raw = gl[b + 2], raw_root = gl[root + 2], raw_a = arctan2(dy, dx), tt, t, a, h, hx, hy, rx, ry, flip = false, up;
    dx = gl[target] - gl[root];
    dy = gl[target + 1] - gl[root + 1];
    tt = dx * dx + dy * dy;
    t = sqrt(tt);
    if (l + q <= t || t + l <= q || t + q <= l) {
        a = arctan2(dy, dx);
        if (l + q > t && q < l) a += __DBO_PI;
    }
    else {
        h = (pp - ll + tt) / (2 * tt);
        d = sqrt(max(0, pp - h * h * tt)) / t;
        hx = gl[root] + dx * h;
        hy = gl[root + 1] + dy * h;
        rx = -dy * d;
        ry = dx * d;
        up = p.arm.bone_parent[con.root] * 6;
        if (up >= 0) flip = wm[up] * wm[up + 3] - wm[up + 1] * wm[up + 2] < 0;
        if (flip != bend) {
            hx -= rx;
            hy -= ry;
        }
        else {
            hx += rx;
            hy += ry;
        }
        a = arctan2(hy - gl[root + 1], hx - gl[root]);
    }
    d = __dragonbones_turn(a - raw_a);
    gl[@ root + 2] = raw_root + d * weight;
    __dragonbones_write(wm, root, gl[root], gl[root + 1], gl[root + 2], gl[root + 3], gl[root + 4], gl[root + 5]);
    a = raw_a + d * weight;
    gl[@ b] = gl[root] + cos(a) * q;
    gl[@ b + 1] = gl[root + 1] + sin(a) * q;
    r = arctan2(gl[target + 1] - gl[b + 1], gl[target] - gl[b]);
    if (gl[b + 4] < 0) r += __DBO_PI;
    gl[@ b + 2] = gl[root + 2] + raw - raw_root + __dragonbones_turn(r - d - raw) * weight;
    __dragonbones_write(wm, b, gl[b], gl[b + 1], gl[b + 2], gl[b + 3], gl[b + 4], gl[b + 5]);
}

// ---- bones along a path ---------------------------------------------------------------------------

function __dragonbones_path(ch, p, con) {
    var s = con.slot, arm = p.arm, d = p.disp[s] < 0 || p.table[s] == undefined ? undefined : p.table[s][p.disp[s]], bones = con.bones, n = array_length(bones), i, b, o, wm = p.wm, geo, v = [], k, xx, yy, len;
    if (d == undefined || d.geo != con.display.geo) return;
    geo = d.geo;
    if (!p.ready[arm.slot_bone[s]]) __dragonbones_bone(ch, p, arm.slot_bone[s]);
    for (i = 0; i < array_length(geo.bones); i++) if (!p.ready[geo.bones[i]]) __dragonbones_bone(ch, p, geo.bones[i]);
    for (i = 0; i < n; i++) if (!p.ready[bones[i]]) __dragonbones_bone(ch, p, bones[i]);
    if (geo.weighted) __dragonbones_skin(p, geo, undefined, wm, v);
    else {
        o = arm.slot_bone[s] * 6;
        for (i = 0; i < geo.count * 2; i += 2) {
            v[i] = wm[o] * geo.v[i] + wm[o + 2] * geo.v[i + 1] + wm[o + 4];
            v[i + 1] = wm[o + 1] * geo.v[i] + wm[o + 3] * geo.v[i + 1] + wm[o + 5];
        }
    }
    if (geo.count < 6) return;

    // How far apart the bones are
    var tangent = con.rotate_mode == 0, scale = con.rotate_mode == 2, count = tangent ? n : n + 1, spaces = array_create(count, con.spacing), lengths = [];
    if (scale || con.spacing_mode == 0) {
        spaces[0] = 0;
        for (i = 0; i < count - 1; i++) {
            len = arm.bone_length[bones[i]];
            o = bones[i] * 6;
            xx = len * wm[o];
            yy = len * wm[o + 1];
            k = sqrt(xx * xx + yy * yy);
            lengths[i] = k;
            spaces[i + 1] = len == 0 ? con.spacing : (len + con.spacing) * k / len;
        }
    }
    var at = __dragonbones_along(v, d, spaces, count, con.position, tangent, con.by_percent, con.spacing_mode == 1);

    // Turn and place the bones
    var turn = con.turn, tip = false, bx = at[0], by = at[1], q, dx, dy, z, a, e, c, f, r, cs, sn, l;
    if (turn == 0) tip = con.rotate_mode == 1;
    else {
        o = arm.slot_bone[s] * 6;
        turn *= wm[o] * wm[o + 3] - wm[o + 1] * wm[o + 2] > 0 ? __DBO_RAD : -__DBO_RAD;
    }
    q = 3;
    for (i = 0; i < n; i++) {
        o = bones[i] * 6;
        wm[@ o + 4] += (bx - wm[o + 4]) * con.move_mix;
        wm[@ o + 5] += (by - wm[o + 5]) * con.move_mix;
        xx = q < array_length(at) ? at[q] : bx;
        yy = q < array_length(at) ? at[q + 1] : by;
        dx = xx - bx;
        dy = yy - by;
        if (scale && i < array_length(lengths) && lengths[i] > 0) {
            z = (sqrt(dx * dx + dy * dy) / lengths[i] - 1) * con.rotate_mix + 1;
            wm[@ o] *= z;
            wm[@ o + 1] *= z;
        }
        bx = xx;
        by = yy;
        if (con.rotate_mix > 0) {
            a = wm[o];
            e = wm[o + 1];
            c = wm[o + 2];
            f = wm[o + 3];
            r = (tangent ? at[q - 1] : arctan2(dy, dx)) - arctan2(e, a);
            if (tip) {
                cs = cos(r);
                sn = sin(r);
                l = arm.bone_length[bones[i]];
                bx += (l * (cs * a - sn * e) - dx) * con.rotate_mix;
                by += (l * (sn * a + cs * e) - dy) * con.rotate_mix;
            }
            else r += turn;
            if (r > __DBO_PI) r -= 2 * __DBO_PI;
            else if (r < -__DBO_PI) r += 2 * __DBO_PI;
            r *= con.rotate_mix;
            cs = cos(r);
            sn = sin(r);
            wm[@ o] = cs * a - sn * e;
            wm[@ o + 1] = sn * a + cs * e;
            wm[@ o + 2] = cs * c - sn * f;
            wm[@ o + 3] = sn * c + cs * f;
        }
        p.stale[@ bones[i]] = true;
        q += 3;
    }
}

/// Places along a path: x, y and direction for each of the distances in `spaces`.
function __dragonbones_along(v, d, spaces, count, position, tangent, by_percent, space_percent) {
    var n = array_length(v), closed = d.closed, curves = n div 6 - (closed ? 0 : 1), pts = [], i, k, w, total = 0, sums = [], out = [], seg = array_create(10, 0), now = -1, len = 0, j, q, x1, y1, x2, y2, x3, y3, x4, y4, tx, ty, ax, ay, bx, by, cx, cy;
    // The points without the handle before the first one and the one after the last.
    for (i = 0; i < curves * 6 + 2; i++) pts[i] = v[(i + 2) mod n];
    if (d.even) {
        for (i = 0; i < curves; i++) {
            w = i * 6;
            x1 = pts[w]; y1 = pts[w + 1]; x2 = pts[w + 2]; y2 = pts[w + 3]; x3 = pts[w + 4]; y3 = pts[w + 5]; x4 = pts[w + 6]; y4 = pts[w + 7];
            tx = (x1 - x2 * 2 + x3) * 0.1875;
            ty = (y1 - y2 * 2 + y3) * 0.1875;
            ax = ((x2 - x3) * 3 - x1 + x4) * 0.09375;
            ay = ((y2 - y3) * 3 - y1 + y4) * 0.09375;
            bx = tx * 2 + ax;
            by = ty * 2 + ay;
            cx = (x2 - x1) * 0.75 + tx + ax * 0.16666667;
            cy = (y2 - y1) * 0.75 + ty + ay * 0.16666667;
            total += sqrt(cx * cx + cy * cy);
            cx += bx;
            cy += by;
            bx += ax;
            by += ay;
            total += sqrt(cx * cx + cy * cy);
            cx += bx;
            cy += by;
            total += sqrt(cx * cx + cy * cy);
            cx += bx + ax;
            cy += by + ay;
            total += sqrt(cx * cx + cy * cy);
            sums[i] = total;
        }
    }
    else {
        sums = d.lengths;
        curves = min(curves, array_length(sums));
        total = curves > 0 ? sums[curves - 1] : 0;
    }
    if (by_percent) position *= total;
    k = 0;
    for (i = 0; i < count; i++) {
        position += space_percent ? spaces[i] * total : spaces[i];
        q = position;
        if (curves < 1 || total <= 0) {
            array_push(out, pts[0], pts[1], 0);
            continue;
        }
        if (closed) {
            q = q - total * floor(q / total);
            k = 0;
        }
        else q = clamp(q, 0, total);
        while (k < curves - 1 && q > sums[k]) k++;
        while (k > 0 && q < sums[k - 1]) k--;
        len = sums[k] - (k > 0 ? sums[k - 1] : 0);
        q = len > 0 ? (q - (k > 0 ? sums[k - 1] : 0)) / len : 0;
        w = k * 6;
        x1 = pts[w]; y1 = pts[w + 1]; x2 = pts[w + 2]; y2 = pts[w + 3]; x3 = pts[w + 4]; y3 = pts[w + 5]; x4 = pts[w + 6]; y4 = pts[w + 7];
        if (d.even) {
            // Ten pieces of the curve, so that equal distances stay equal.
            if (now != k) {
                now = k;
                tx = (x1 - x2 * 2 + x3) * 0.03;
                ty = (y1 - y2 * 2 + y3) * 0.03;
                ax = ((x2 - x3) * 3 - x1 + x4) * 0.006;
                ay = ((y2 - y3) * 3 - y1 + y4) * 0.006;
                bx = tx * 2 + ax;
                by = ty * 2 + ay;
                cx = (x2 - x1) * 0.3 + tx + ax * 0.16666667;
                cy = (y2 - y1) * 0.3 + ty + ay * 0.16666667;
                len = sqrt(cx * cx + cy * cy);
                seg[0] = len;
                for (j = 1; j < 10; j++) {
                    cx += bx;
                    cy += by;
                    if (j < 8) {
                        bx += ax;
                        by += ay;
                    }
                    else if (j == 9) {
                        cx += ax;
                        cy += ay;
                    }
                    len += sqrt(cx * cx + cy * cy);
                    seg[j] = len;
                }
            }
            q *= seg[9];
            j = 0;
            while (j < 9 && q > seg[j]) j++;
            q = j == 0 ? (seg[0] > 0 ? q / seg[0] : 0) : j + (seg[j] > seg[j - 1] ? (q - seg[j - 1]) / (seg[j] - seg[j - 1]) : 0);
            q *= 0.1;
        }
        __dragonbones_curve_point(out, q, x1, y1, x2, y2, x3, y3, x4, y4, tangent);
    }
    return out;
}

function __dragonbones_curve_point(out, t, x1, y1, x2, y2, x3, y3, x4, y4, tangent) {
    var u = 1 - t, a = u * u * u, b = u * u * t * 3, c = u * t * t * 3, d = t * t * t, xx = a * x1 + b * x2 + c * x3, yy = a * y1 + b * y2 + c * y3;
    if (t * __DBO_EXACT == 0) array_push(out, x1, y1, tangent ? arctan2(y2 - y1, x2 - x1) : 0);
    else if (u * __DBO_EXACT == 0) array_push(out, x4, y4, tangent ? arctan2(y4 - y3, x4 - x3) : 0);
    else array_push(out, xx + d * x4, yy + d * y4, tangent ? arctan2(yy + d * y4 - yy, xx + d * x4 - xx) : 0);
}

// ---- surfaces -----------------------------------------------------------------------------------

// A surface is a grid of points from -200 to 200 that bends what lies on it. Outside the grid, up to 1000, its edges go on.

function __dragonbones_surface_space(arm, b) {
    var t = arm.bone_surface[b], up = arm.bone_parent[b], guard = 0;
    while (up >= 0 && arm.bone_surface[up] != undefined && guard++ < arm.bone_count) up = arm.bone_parent[up];
    var s = { sx: t.sx, sy: t.sy, v: t.v, n: array_length(t.v), move: array_create(array_length(t.v), 0), pts: array_create(array_length(t.v), 0), bone: up, dx: 400 / t.sx, dy: 400 / t.sy, k: 0, kx: 0, ky: 0, hull: array_create(12, 0), cells: [], unit: [1, 0, 0, 1, 0, 0] };
    s.k = -s.dy / s.dx;
    s.kx = -s.dy / 800;
    s.ky = -800 / s.dx;
    return s;
}

/// The matrix that takes a triangle of the grid to where its corners are now.
function __dragonbones_affine(xx, yy, lx, ly, ax, ay, bx, by, cx, cy, down) {
    if (down) {
        lx = -lx;
        ly = -ly;
    }
    var a = (bx - ax) / lx, b = (by - ay) / lx, c = (cx - ax) / ly, d = (cy - ay) / ly;
    return [a, b, c, d, ax - a * xx - c * yy, ay - b * xx - d * yy];
}

/// Takes points from a surface to the armature. `mv` moves them first, unless it is undefined.
function __dragonbones_surface_points(p, b, v, mv, n, out) {
    var s = p.surf[b], pts = s.pts, w = s.sx * 2 + 2, kx = s.sx / 400, ky = s.sy / 400, i, xx, yy, fx, fy, k, q, m;
    for (i = 0; i < n; i += 2) {
        xx = v[i];
        yy = v[i + 1];
        if (mv != undefined) {
            xx += mv[i];
            yy += mv[i + 1];
        }
        if (xx > -200 && xx < 200 && yy > -200 && yy < 200) {
            // Inside the grid: between three of its points.
            fx = (xx + 200) * kx;
            fy = (yy + 200) * ky;
            k = floor(fy) * w + floor(fx) * 2;
            fx = frac(fx);
            fy = frac(fy);
            q = k + w;
            if (fx + fy < 1) {
                xx = pts[k];
                yy = pts[k + 1];
                out[@ i] = xx + (pts[k + 2] - xx) * fx + (pts[q] - xx) * fy;
                out[@ i + 1] = yy + (pts[k + 3] - yy) * fx + (pts[q + 1] - yy) * fy;
            }
            else {
                xx = pts[q + 2];
                yy = pts[q + 3];
                fx = 1 - fx;
                fy = 1 - fy;
                out[@ i] = xx + (pts[q] - xx) * fx + (pts[k + 2] - xx) * fy;
                out[@ i + 1] = yy + (pts[q + 1] - yy) * fx + (pts[k + 3] - yy) * fy;
            }
        }
        else {
            m = __dragonbones_surface_at(p, b, xx, yy);
            out[@ i] = m[0] * xx + m[2] * yy + m[4];
            out[@ i + 1] = m[1] * xx + m[3] * yy + m[5];
        }
    }
}

/// Moves the points of a surface with what it lies on, and works out its middle.
function __dragonbones_surface_bone(p, b) {
    var s = p.surf[b], n = s.n, v = s.v, mv = s.move, pts = s.pts, parent = p.arm.bone_parent[b], i, xx, yy, m = [1, 0, 0, 1, 0, 0], wm = p.wm, o = 0;
    if (parent >= 0 && p.surf[parent] != undefined) __dragonbones_surface_points(p, parent, v, mv, n, pts);
    else {
        if (parent >= 0) {
            m = wm;
            o = parent * 6;
        }
        for (i = 0; i < n; i += 2) {
            xx = v[i] + mv[i];
            yy = v[i + 1] + mv[i + 1];
            pts[@ i] = m[o] * xx + m[o + 2] * yy + m[o + 4];
            pts[@ i + 1] = m[o + 1] * xx + m[o + 3] * yy + m[o + 5];
        }
    }
    s.cells = [];
    var w = s.sx * 2, l = n - 2, ax = pts[0], ay = pts[1], bx = pts[w], by = pts[w + 1], cx = pts[l], cy = pts[l + 1], dx = pts[l - w], dy = pts[l - w + 1], gl = p.gl;
    m = __dragonbones_affine(0, 0, 200, 200, (ax + bx + cx + dx) / 4, (ay + by + cy + dy) / 4, (bx + cx) / 2, (by + cy) / 2, (dx + cx) / 2, (dy + cy) / 2, false);
    o = b * 6;
    for (i = 0; i < 6; i++) wm[@ o + i] = m[i];
    // Its numbers are worked out when a bone on it needs them.
    gl[@ o + 4] = 1;
    gl[@ o + 5] = 1;
    p.stale[@ b] = true;
}

/// How the edges of a surface go on outside it.
function __dragonbones_surface_done(p, b) {
    var s = p.surf[b], h = s.hull, m = p.wm, o = b * 6, x2 = 2 * m[o + 4], y2 = 2 * m[o + 5];
    h[@ 0] = m[o] * 1000 - m[o + 2] * 200 + m[o + 4];
    h[@ 1] = m[o + 1] * 1000 - m[o + 3] * 200 + m[o + 5];
    h[@ 2] = x2 - h[0];
    h[@ 3] = y2 - h[1];
    h[@ 4] = m[o + 2] * s.dy;
    h[@ 5] = m[o + 3] * s.dy;
    h[@ 6] = m[o] * 200 + m[o + 2] * 1000 + m[o + 4];
    h[@ 7] = m[o + 1] * 200 + m[o + 3] * 1000 + m[o + 5];
    h[@ 8] = x2 - h[6];
    h[@ 9] = y2 - h[7];
    h[@ 10] = m[o] * s.dx;
    h[@ 11] = m[o + 1] * s.dx;
    s.unit = [m[o], m[o + 1], m[o + 2], m[o + 3], m[o + 4], m[o + 5]];
}

/// The matrix of a surface at a place on it.
function __dragonbones_surface_at(p, b, xx, yy) {
    var s = p.surf[b], a = 200, z = 1000, v = s.pts, sx = s.sx, sy = s.sy, w = sx * 2, dx = s.dx, dy = s.dy, h = s.hull, ix, iy, px, py, down, i, k, hx, hy, ex, ey, m;
    if (xx < -z || z < xx || yy < -z || z < yy) return s.unit;
    ix = floor((xx + a) / dx);
    iy = floor((yy + a) / dy);
    px = ix * dx - a;
    py = iy * dy - a;
    if (xx < -a) {
        if (yy < -a || yy >= a) return s.unit;
        down = yy > s.kx * (xx + a) + py;
        i = (sx * sy + sx + sy + sy + iy) * 2 + (down ? 1 : 0);
        if (i < array_length(s.cells) && is_array(s.cells[i])) return s.cells[i];
        k = iy * (w + 2);
        ex = h[4];
        ey = h[5];
        hx = h[2] - (sy - iy) * ex;
        hy = h[3] - (sy - iy) * ey;
        if (down) m = __dragonbones_affine(-a, py + dy, z - a, dy, v[k + w + 2], v[k + w + 3], hx + ex, hy + ey, v[k], v[k + 1], true);
        else m = __dragonbones_affine(-z, py, z - a, dy, hx, hy, v[k], v[k + 1], hx + ex, hy + ey, false);
    }
    else if (xx >= a) {
        if (yy < -a || yy >= a) return s.unit;
        down = yy > s.kx * (xx - z) + py;
        i = (sx * sy + sx + iy) * 2 + (down ? 1 : 0);
        if (i < array_length(s.cells) && is_array(s.cells[i])) return s.cells[i];
        k = (iy + 1) * (w + 2) - 2;
        ex = h[4];
        ey = h[5];
        hx = h[0] + iy * ex;
        hy = h[1] + iy * ey;
        if (down) m = __dragonbones_affine(z, py + dy, z - a, dy, hx + ex, hy + ey, v[k + w + 2], v[k + w + 3], hx, hy, true);
        else m = __dragonbones_affine(a, py, z - a, dy, v[k], v[k + 1], hx, hy, v[k + w + 2], v[k + w + 3], false);
    }
    else if (yy < -a) {
        down = yy > s.ky * (xx - px - dx) - z;
        i = (sx * sy + ix) * 2 + (down ? 1 : 0);
        if (i < array_length(s.cells) && is_array(s.cells[i])) return s.cells[i];
        k = ix * 2;
        ex = h[10];
        ey = h[11];
        hx = h[8] + ix * ex;
        hy = h[9] + ix * ey;
        if (down) m = __dragonbones_affine(px + dx, -a, dx, z - a, v[k + 2], v[k + 3], v[k], v[k + 1], hx + ex, hy + ey, true);
        else m = __dragonbones_affine(px, -z, dx, z - a, hx, hy, hx + ex, hy + ey, v[k], v[k + 1], false);
    }
    else if (yy >= a) {
        down = yy > s.ky * (xx - px - dx) + a;
        i = (sx * sy + sx + sy + ix) * 2 + (down ? 1 : 0);
        if (i < array_length(s.cells) && is_array(s.cells[i])) return s.cells[i];
        k = sy * (w + 2) + ix * 2;
        ex = h[10];
        ey = h[11];
        hx = h[6] - (sx - ix) * ex;
        hy = h[7] - (sx - ix) * ey;
        if (down) m = __dragonbones_affine(px + dx, z, dx, z - a, hx + ex, hy + ey, hx, hy, v[k + 2], v[k + 3], true);
        else m = __dragonbones_affine(px, a, dx, z - a, v[k], v[k + 1], v[k + 2], v[k + 3], hx, hy, false);
    }
    else {
        down = yy > s.k * (xx - px - dx) + py;
        i = (sx * iy + ix) * 2 + (down ? 1 : 0);
        if (i < array_length(s.cells) && is_array(s.cells[i])) return s.cells[i];
        k = ix * 2 + iy * (w + 2);
        if (down) m = __dragonbones_affine(px + dx, py + dy, dx, dy, v[k + w + 4], v[k + w + 5], v[k + w + 2], v[k + w + 3], v[k + 2], v[k + 3], true);
        else m = __dragonbones_affine(px, py, dx, dy, v[k], v[k + 1], v[k + 2], v[k + 3], v[k + w + 2], v[k + w + 3], false);
    }
    s.cells[i] = m;
    return m;
}

// ---- points -------------------------------------------------------------------------------------

/// Points that hang on several bones. `m` holds the matrices of the bones.
function __dragonbones_skin(p, geo, move, m, out) {
    var f = geo.flat, bones = geo.bones, n = geo.count, i, k, o, q = 0, d = 0, w, xx, yy, gx, gy, t = 0;
    for (i = 0; i < n; i++) {
        k = f[q++];
        gx = 0;
        gy = 0;
        repeat (k) {
            o = bones[f[q]] * 6;
            w = f[q + 1];
            xx = f[q + 2];
            yy = f[q + 3];
            q += 4;
            if (move != undefined) {
                xx += move[d];
                yy += move[d + 1];
                d += 2;
            }
            gx += (m[o] * xx + m[o + 2] * yy + m[o + 4]) * w;
            gy += (m[o + 1] * xx + m[o + 3] * yy + m[o + 5]) * w;
        }
        out[@ t] = gx;
        out[@ t + 1] = gy;
        t += 2;
    }
}

/// Where a slot is: its display's place on its bone, on `m` (the bones in the armature or in the room). `r` is the matrix from the armature to where m is.
function __dragonbones_slot_matrix(p, s, d, m, r) {
    var b = p.arm.slot_bone[s], o = b * 6, l = d.m, a, e, c, f, xx, yy;
    if (p.surf != undefined && p.surf[b] != undefined) {
        m = __dragonbones_joined(r, __dragonbones_surface_at(p, b, l[4], l[5]));
        o = 0;
    }
    a = m[o];
    e = m[o + 1];
    c = m[o + 2];
    f = m[o + 3];
    xx = l[4];
    yy = l[5];
    return [a * l[0] + c * l[1], e * l[0] + f * l[1], a * l[2] + c * l[3], e * l[2] + f * l[3], a * xx + c * yy + m[o + 4], e * xx + f * yy + m[o + 5]];
}

/// One matrix after another: first b, then a.
function __dragonbones_joined(a, b) {
    return [a[0] * b[0] + a[2] * b[1], a[1] * b[0] + a[3] * b[1], a[0] * b[2] + a[2] * b[3], a[1] * b[2] + a[3] * b[3], a[0] * b[4] + a[2] * b[5] + a[4], a[1] * b[4] + a[3] * b[5] + a[5]];
}

/// The points of a display in the room (or in the armature, with p.wm and the unit matrix).
function __dragonbones_vertices(p, s, d, out, m, r) {
    var i, n, v, a, xx, yy, move = undefined, geo = d.geo, b = p.arm.slot_bone[s];
    if (geo != undefined) {
        v = geo.v;
        n = geo.count * 2;
        if (d.inherit_deform && p.def[s] != undefined && p.disp[s] >= 0 && p.disp[s] < array_length(p.def[s])) move = p.def[s][p.disp[s]];
        if (geo.weighted) {
            __dragonbones_skin(p, geo, move, m, out);
            return;
        }
        if (p.surf != undefined && p.surf[b] != undefined) {
            __dragonbones_surface_points(p, b, v, move, n, out);
            if (m == p.wm) return;
            for (i = 0; i < n; i += 2) {
                xx = out[i];
                yy = out[i + 1];
                out[@ i] = r[0] * xx + r[2] * yy + r[4];
                out[@ i + 1] = r[1] * xx + r[3] * yy + r[5];
            }
            return;
        }
    }
    else {
        v = d.kind == __DBO_BOX ? d.shape : d.corners;
        if (v == undefined) v = [0, 0, 0, 0, 0, 0, 0, 0];
        n = array_length(v);
    }
    a = __dragonbones_slot_matrix(p, s, d, m, r);
    if (move == undefined) for (i = 0; i < n; i += 2) {
        xx = v[i];
        yy = v[i + 1];
        out[@ i] = a[0] * xx + a[2] * yy + a[4];
        out[@ i + 1] = a[1] * xx + a[3] * yy + a[5];
    }
    else for (i = 0; i < n; i += 2) {
        xx = v[i] + move[i];
        yy = v[i + 1] + move[i + 1];
        out[@ i] = a[0] * xx + a[2] * yy + a[4];
        out[@ i + 1] = a[1] * xx + a[3] * yy + a[5];
    }
}
