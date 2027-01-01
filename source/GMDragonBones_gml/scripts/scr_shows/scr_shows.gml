// The demo's clips without words, one for each thing the extension does: DRAGONBONES_FILM=half+skeleton saves 60 raw pictures (1920x1080, four bytes
// a pixel) for each second in the folder "dragonbones_show", <name>_0001.raw and on; -q after a name: every 30th as PNG. Each picture is one step of 1/60 s.

/// name: [scene, seconds, function(scene, time, step)]
function demo_clips() {
    return {
        half: ["flight", 10, clip_half], skeleton: ["flight", 10, clip_skeleton], skins: ["flight", 9, clip_skins], parts: ["flight", 9, clip_parts],
        blend: ["flight", 10, clip_blend], rider: ["flight", 9, clip_rider], look: ["wall", 10, clip_look], grab: ["flight", 10, clip_grab],
        hits: ["flight", 9, clip_hits], flock: ["flight", 10, clip_flock]
    };
}

function clip_ease(a, b, t) { var k = clamp((t - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); }

/// A list of [time, value, value, ...]: the values at a time, with soft moves between
function clip_track(list, t) {
    var n = array_length(list), i, r = [];
    for (i = 0; i < n - 2 && t > list[i + 1][0]; i++) {}
    var a = list[i], b = list[min(i + 1, n - 1)], k = clip_ease(a[0], max(a[0] + 0.001, b[0]), t);
    for (i = 1; i < array_length(a); i++) array_push(r, lerp(a[i], b[i], k));
    return r;
}

function clip_value(list, t) { var r = clip_track(list, t); return r[0]; }

/// Saves the clips of the list, one after the other. True while it does
function clip_draw() {
    static list = undefined;
    static name = "";
    static quick = false;
    static f = 0;
    static out = -1;
    if (list == undefined) list = string_split(environment_get_variable("DRAGONBONES_FILM"), "+");
    if (name == "") {
        if (array_length(list) == 0) { game_end(); return; }
        name = array_shift(list);
        quick = string_ends_with(name, "-q");
        name = string_replace(name, "-q", "");
        f = 0;
    }
    var clips = demo_clips(), c = clips[$ name], s = demo_scene(c[0]);
    if (s.problem != "") { show_debug_message("ERROR in the film: " + s.problem); game_end(); return; }
    if (!dragonbones_is_ready(s.data) || sprite_get_width(s.lean) < 2) return;
    var doing = c[2];
    repeat (quick ? 30 : 1) {
        doing(s, f / 60, 1 / 60, f == 0);
        f++;
    }
    if (!surface_exists(out)) out = surface_create(1920, 1080);
    surface_set_target(out);
    draw_clear(c_black);
    s.draw(1920, 1080, 1);
    surface_reset_target();
    var file = "dragonbones_show/" + name + "_" + string_replace_all(string_format(f, 4, 0), " ", "0");
    if (quick) surface_save(out, file + ".png");
    else {
        var raw = buffer_create(1920 * 1080 * 4, buffer_fixed, 1);
        buffer_get_surface(raw, out, 0);
        buffer_save(raw, file + ".raw");
        buffer_delete(raw);
    }
    draw_surface_stretched(out, 0, 0, display_get_gui_width(), display_get_gui_height());
    if (f >= c[1] * 60) name = "";
}

/// A flight that is already on its way: the next tower comes after `tower` units
function clip_flight(s, tower) {
    random_set_seed(5);
    s.start();
    s.show = undefined;
    s.hold_see = true;
    s.see = 0;
    s.grow = 1;
    s.web = 9999;
    s.flesh = 1;
    s.next_bolt = 99;
    s.next_tower = 1000000000;
    s.place = [430, 300];
    s.aim = [900, 380];
    repeat (90) s.update(1 / 60);
    s.way = 0;
    s.next_tower = tower;
}

/// Half and half: behind the line the bones, the mesh and the lines of the drawing, in front of it the game. The line goes over the dragon and back
function clip_half(s, t, dt, first) {
    if (first) clip_flight(s, 1620);
    s.see = 1;
    s.sweep = [-400, clip_value([[0, 560], [2.6, 380], [5.2, 690], [7.2, 470], [8.4, 470], [9.7, -420], [10, -420]], t)];
    if (s.sweep[1] <= -390) s.see = 0;
    s.pilot();
    if (t < 1.5) { s.burn = false; s.aim = [940, 400]; }
    s.cam = clip_track([[0, 560, 315, 1.22], [3.4, 590, 330, 1.14], [6, 640, 360, 1.02], [10, 640, 360, 1.0]], t);
    s.update(dt);
}

/// First the bones, then the mesh, then the drawing on it, then the game
function clip_skeleton(s, t, dt, first) {
    if (first) clip_flight(s, 3000);
    s.see = 1;
    s.grow = clip_ease(-0.5, 2.3, t) * 0.999;
    s.web = -300 + 1700 * clip_ease(2.4, 4.4, t);
    s.flesh = clip_ease(4.6, 6.0, t);
    s.sweep = [-400 + 2000 * clip_ease(6.8, 8.6, t), 1700];
    if (s.sweep[0] >= 1590) s.see = 0;
    s.pilot();
    if (t < 7) { s.burn = false; s.aim = [920, 380 + 70 * sin(t * 1.4)]; }
    s.cam = clip_track([[0, 540, 285, 1.46], [2.4, 540, 285, 1.46], [6.4, 560, 310, 1.3], [8.6, 640, 360, 1.0], [10, 640, 360, 1.0]], t);
    s.update(dt);
}

// ---- the shows: what the extension does, one by one, around the dragon in flight. Alone they run by themselves; the pointer takes over -----------------------

/// A show, by number: its name and what the page says about it
function demo_show_names() { return [["", ""], ["grab", "The claws reach for the pointer (IK)"], ["parts", "Tap wings, head or body for another colour"], ["hits", "Tap to throw a light at it: hit areas"], ["flock", "300 dragons, each a recorded clip"]]; }

function demo_show(s, name) {
    if (s.show != undefined) s.show.leave();
    switch (name) {
        case "grab": s.show = new ShowGrab(s); break;
        case "parts": s.show = new ShowParts(s); break;
        case "hits": s.show = new ShowHits(s); break;
        case "flock": s.show = new ShowFlock(s); break;
        default: s.show = undefined;
    }
    return s.show;
}

/// A soft round light
function show_glow(_x, _y, _r, _c, _a) {
    draw_set_alpha(1);
    draw_primitive_begin(pr_trianglefan);
    draw_vertex_colour(_x, _y, _c, _a);
    for (var _i = 0; _i <= 28; _i++) draw_vertex_colour(_x + lengthdir_x(_r, _i * 360 / 28), _y + lengthdir_y(_r, _i * 360 / 28), _c, 0);
    draw_primitive_end();
}

function Show(_s) constructor {
    s = _s;
    static pilot = function(_alone, _mx, _my, _held) { s.burn = false; s.aim = [940, 360 + 40 * sin(s.time * 0.9)]; };
    static before = function(_dt) {};
    static after = function(_dt) {};
    static paint_behind = function() {};
    static paint = function() {};
    static leave = function() {};
}

/// Lanterns drift by, and a front foot reaches for each: IK with two bones, whose target the game moves
function ShowGrab(_s) : Show(_s) constructor {
    lanterns = [];
    next = 0.2;
    number = 0;
    feet = [{ name: "near", k: 0, x: 0, y: 0, goal: undefined }, { name: "far", k: 0, x: 0, y: 0, goal: undefined }];
    hand = undefined;         // where the pointer is

    static pilot = function(_alone, _mx, _my, _held) {
        hand = _alone ? undefined : [_mx, _my];
        s.burn = false;
        s.aim = [960, 335 + 26 * sin(s.time * 0.8)];
    };
    static palm = function(_f) { return dragonbones_bone_get_position(s.dragon, "fore_" + _f.name + "_foot", 118, -18); };
    static before = function(_dt) {
        var _i, _f, _l, _p, _d, _want;
        next -= _dt;
        if (next <= 0 && hand == undefined) {
            next = 1.0;
            array_push(lanterns, { x: 1420, y: s.dragon.y + [118, 92, 128, 104][number mod 4], lit: 0, foot: number mod 2, state: 0, clock: 0, vx: -FL_SPEED * 1.15, vy: 0, turn: random(6) });
            number++;
        }
        for (_i = array_length(lanterns) - 1; _i >= 0; _i--) {
            _l = lanterns[_i];
            _l.clock += _dt;
            _f = feet[_l.foot];
            if (_l.state == 0) {
                _l.x += _l.vx * _dt;
                _l.y += (8 * cos(s.time * 2 + _l.turn)) * _dt;
                _p = dragonbones_bone_get_position(s.dragon, "fore_" + _f.name);
                if (_l.x < _p[0] + 250 && _f.goal == undefined && _l.x > _p[0]) _f.goal = _l;
                if (_f.goal == _l && point_distance(_l.x - 40, _l.y - 4, _p[0], _p[1]) < 108) { _l.state = 1; _l.clock = 0; }
                if (_f.goal == _l && _l.x < _p[0] - 60) _f.goal = undefined;
            }
            else if (_l.state == 1) {
                // caught: it is pulled in, then let go
                _p = dragonbones_bone_get_position(s.dragon, "fore_" + _f.name);
                _d = clip_ease(0, 0.55, _l.clock);
                _l.x = lerp(_l.x, _p[0] + 98, 1 - exp(-_dt * 7));
                _l.y = lerp(_l.y, _p[1] + 74, 1 - exp(-_dt * 7));
                _l.lit = max(_l.lit, _d);
                if (_l.clock > 0.75) { _l.state = 2; _f.goal = undefined; _l.vx = 60; _l.vy = 40; }
            }
            else {
                _l.vx += (-FL_SPEED - _l.vx) * (1 - exp(-_dt * 2.4));
                _l.vy += (-105 - _l.vy) * (1 - exp(-_dt * 1.6));
                _l.x += _l.vx * _dt;
                _l.y += _l.vy * _dt;
            }
            if (_l.x < -200) array_delete(lanterns, _i, 1);
        }
        for (_i = 0; _i < 2; _i++) {
            _f = feet[_i];
            _p = palm(_f);
            _want = _f.goal != undefined || hand != undefined;
            if (_want) {
                _d = hand != undefined ? [hand[0] - 40 - _i * 30, hand[1]] : [_f.goal.x - 40, _f.goal.y - 4];
                if (_f.k < 0.02) { _f.x = _d[0]; _f.y = _d[1]; }
                _f.x = lerp(_f.x, _d[0], 1 - exp(-_dt * 30));
                _f.y = lerp(_f.y, _d[1], 1 - exp(-_dt * 30));
            }
            _f.k = clamp(_f.k + (_want ? _dt : -_dt) * 3.2, 0, 1);
            dragonbones_bone_set_position(s.dragon, "grab_" + _f.name, _f.x, _f.y);
            dragonbones_steer(s.dragon, "grab_" + _f.name, _f.k * _f.k * (3 - 2 * _f.k));
        }
    };
    static leave = function() {
        for (var _i = 0; _i < 2; _i++) {
            dragonbones_bone_release(s.dragon, "grab_" + feet[_i].name);
            dragonbones_steer(s.dragon, "grab_" + feet[_i].name, 0);
        }
    };
    static lantern = function(_l) {
        var _k = _l.lit, _c1 = merge_colour(make_colour_rgb(70, 90, 150), make_colour_rgb(255, 214, 120), _k), _c2 = merge_colour(make_colour_rgb(34, 44, 86), make_colour_rgb(255, 96, 26), _k), _i, _w, _y, _a = 4 * sin(s.time * 2.3 + _l.turn);
        draw_set_alpha(1);
        // paper: wide in the middle, darker at the ribs
        for (var _r = 0; _r < 6; _r++) {
            draw_primitive_begin(pr_trianglestrip);
            for (_i = 0; _i <= 1; _i++) {
                _y = (_r + _i) / 6;
                _w = 13 + 9 * sin(pi * (0.12 + 0.76 * _y));
                draw_vertex_colour(_l.x - _w + _a * _y, _l.y - 24 + 46 * _y, _c2, 1);
                draw_vertex_colour(_l.x + _a * _y, _l.y - 24 + 46 * _y, _c1, 1);
            }
            draw_primitive_end();
            draw_primitive_begin(pr_trianglestrip);
            for (_i = 0; _i <= 1; _i++) {
                _y = (_r + _i) / 6;
                _w = 13 + 9 * sin(pi * (0.12 + 0.76 * _y));
                draw_vertex_colour(_l.x + _a * _y, _l.y - 24 + 46 * _y, _c1, 1);
                draw_vertex_colour(_l.x + _w + _a * _y, _l.y - 24 + 46 * _y, _c2, 1);
            }
            draw_primitive_end();
            _y = _r / 6;
            _w = 13 + 9 * sin(pi * (0.12 + 0.76 * _y));
            draw_set_alpha(0.28);
            draw_line_width_colour(_l.x - _w + _a * _y, _l.y - 24 + 46 * _y, _l.x + _w + _a * _y, _l.y - 24 + 46 * _y, 1.2, c_black, c_black);
            draw_set_alpha(1);
        }
        draw_set_colour(merge_colour(make_colour_rgb(26, 24, 44), make_colour_rgb(110, 44, 20), _k));
        draw_rectangle(_l.x - 12, _l.y - 29, _l.x + 12, _l.y - 24, false);
        draw_rectangle(_l.x - 11 + _a, _l.y + 21, _l.x + 11 + _a, _l.y + 25, false);
        draw_line_width(_l.x, _l.y - 29, _l.x, _l.y - 40, 2);
        draw_line_width(_l.x + _a, _l.y + 25, _l.x + _a * 2.2, _l.y + 42, 2.4);
        gpu_set_blendmode(bm_add);
        show_glow(_l.x, _l.y, 60 + 70 * _k, merge_colour(make_colour_rgb(40, 70, 150), make_colour_rgb(255, 130, 40), _k), 0.22 + 0.5 * _k + 0.05 * _k * sin(s.time * 19 + _l.turn));
        gpu_set_blendmode(bm_normal);
        gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha);
        draw_set_colour(c_white);
    };
    static paint_behind = function() { for (var _i = 0; _i < array_length(lanterns); _i++) if (lanterns[_i].foot == 1 || lanterns[_i].state > 0) lantern(lanterns[_i]); };
    static paint = function() { for (var _i = 0; _i < array_length(lanterns); _i++) if (lanterns[_i].foot == 0 && lanterns[_i].state == 0) lantern(lanterns[_i]); };
}

/// Wings, head and body each in a skin of their own
function ShowParts(_s) : Show(_s) constructor {
    parts = { wings: 0, head: 0, body: 0 };
    flash = [];
    clock = 0;
    auto = true;
    names = ["ember", "frost", "venom"];
    colours = [make_colour_rgb(255, 110, 40), make_colour_rgb(70, 170, 255), make_colour_rgb(130, 255, 60)];
    pressed = false;

    static wear = function() { dragonbones_set_skin(s.dragon, [s.skins[s.skin], names[parts.wings] + " wings", names[parts.head] + " head", names[parts.body] + " body"]); };
    static change = function(_part, _to) {
        if (parts[$ _part] == _to) return;
        parts[$ _part] = _to;
        wear();
        var _bones = _part == "wings" ? ["arm_near", "tip0_near", "tip1_near", "tip2_near", "tip3_near", "tip4_near"] : (_part == "head" ? ["head", "jaw", "ear"] : ["body", "chest", "tail1", "tail3", "tail5"]), _i, _p;
        for (_i = 0; _i < array_length(_bones); _i++) {
            _p = dragonbones_bone_get_position(s.dragon, _bones[_i], _part == "head" ? 40 : 20);
            array_push(flash, [_bones[_i], 0, colours[_to], _part == "head" ? 90 : 120]);
            repeat (7) array_push(s.sparks, [_p[0] + random_range(-30, 30), _p[1] + random_range(-30, 30), random_range(-240, 120), random_range(-220, 120), random_range(1.2, 2.8), 0, random_range(0.4, 1)]);
        }
    };
    static pilot = function(_alone, _mx, _my, _held) {
        s.burn = false;
        s.aim = [950, 350 + 60 * sin(s.time * 0.9)];
        auto = _alone;
        if (_held && !pressed) {
            var _slot = dragonbones_slot_at(s.dragon, _mx, _my), _part;
            if (_slot != "") {
                _part = string_starts_with(_slot, "wing") ? "wings" : (array_contains(["torso", "saddle", "knight"], _slot) || string_pos("fore", _slot) || string_pos("hind", _slot) ? "body" : "head");
                change(_part, (parts[$ _part] + 1) mod 3);
            }
        }
        pressed = _held;
    };
    static after = function(_dt) {
        static _plan = [["wings", 1], ["head", 2], ["body", 1], ["wings", 2], ["head", 0], ["body", 0], ["wings", 1], ["body", 2], ["head", 1], ["wings", 0], ["head", 0], ["body", 0]];
        var _was = clock, _i;
        clock += _dt;
        if (auto && floor(_was / 0.8) != floor(clock / 0.8)) {
            _i = (floor(clock / 0.8) - 1) mod array_length(_plan);
            change(_plan[_i][0], _plan[_i][1]);
        }
        for (_i = array_length(flash) - 1; _i >= 0; _i--) { flash[_i][1] += _dt * 2.6; if (flash[_i][1] >= 1) array_delete(flash, _i, 1); }
    };
    static paint = function() {
        gpu_set_blendmode(bm_add);
        for (var _i = 0; _i < array_length(flash); _i++) {
            var _f = flash[_i], _p = dragonbones_bone_get_position(s.dragon, _f[0], 30);
            show_glow(_p[0], _p[1], _f[3] * (0.7 + 0.5 * _f[1]), _f[2], 0.75 * power(1 - _f[1], 2));
        }
        gpu_set_blendmode(bm_normal);
    };
    static leave = function() { dragonbones_set_skin(s.dragon, s.skins[s.skin]); };
}

/// Lights fly at the dragon: the areas of head and body say where each one lands
function ShowHits(_s) : Show(_s) constructor {
    shots = [];
    marks = [];
    areas = { head: 0, body: 0 };
    next = 0.1;
    number = 0;
    pressed = false;
    count = 0;

    static shoot = function(_x, _y) {
        var _d = point_direction(1420, 200 + (number * 170) mod 420, _x, _y);
        array_push(shots, { x: 1420, y: 200 + (number * 170) mod 420, vx: lengthdir_x(980, _d), vy: lengthdir_y(980, _d), on: true, past: [] });
        number++;
    };
    static pilot = function(_alone, _mx, _my, _held) {
        s.burn = false;
        s.aim = [950, 350 + 50 * sin(s.time * 1.1)];
        if (!_alone) next = 0.4;
        if (_held && !pressed) shoot(_mx, _my);
        pressed = _held;
    };
    static after = function(_dt) {
        var _i, _o, _x, _y, _hit, _p, _k;
        next -= _dt;
        if (next <= 0) {
            next = 0.42;
            _k = number mod 4;
            _p = _k == 1 || _k == 3 ? dragonbones_bone_get_position(s.dragon, "body", 60, _k == 1 ? -10 : 20) : dragonbones_bone_get_position(s.dragon, "head", 90, 10);
            if (number mod 7 == 5) _p = [_p[0], _p[1] + 260];                           // one goes by
            shoot(_p[0], _p[1]);
        }
        for (_i = array_length(shots) - 1; _i >= 0; _i--) {
            _o = shots[_i];
            _x = _o.x + _o.vx * _dt;
            _y = _o.y + _o.vy * _dt;
            _hit = dragonbones_hit_line(s.dragon, _o.x, _o.y, _x, _y);
            array_push(_o.past, _o.x, _o.y);
            if (array_length(_o.past) > 24) array_delete(_o.past, 0, 2);
            _o.x = _x;
            _o.y = _y;
            if (_hit != "") {
                _k = string_pos("head", _hit) > 0;
                areas[$ _k ? "head" : "body"] = 1;
                array_push(marks, [_x, _y, 0]);
                s.shake = max(s.shake, 0.3);
                count++;
                if (_k) { s.nod -= 0.5; s.blink = 1; }
                else { s.speed[0] -= 150; s.speed[1] -= 90; }
                repeat (22) array_push(s.sparks, [_x, _y, random_range(-420, 160), random_range(-360, 260), random_range(1.2, 3), 0, random_range(0.3, 0.9)]);
                array_delete(shots, _i, 1);
            }
            else if (_x < -300 || _y > 1100 || _y < -500) array_delete(shots, _i, 1);
        }
        for (_i = array_length(marks) - 1; _i >= 0; _i--) { marks[_i][2] += _dt * 2.4; if (marks[_i][2] >= 1) array_delete(marks, _i, 1); }
        areas.head = max(0, areas.head - _dt * 2.2);
        areas.body = max(0, areas.body - _dt * 2.2);
    };
    static area = function(_slot, _c, _a) {
        var _v = dragonbones_get_shape(s.dragon, _slot), _n, _i, _mx = 0, _my = 0;
        if (_v == undefined) return;
        _n = array_length(_v) div 2;
        for (_i = 0; _i < _n; _i++) { _mx += _v[_i * 2] / _n; _my += _v[_i * 2 + 1] / _n; }
        draw_primitive_begin(pr_trianglefan);
        draw_vertex_colour(_mx, _my, _c, 0.02 + 0.10 * _a);
        for (_i = 0; _i <= _n; _i++) draw_vertex_colour(_v[(_i mod _n) * 2], _v[(_i mod _n) * 2 + 1], _c, 0.10 + 0.55 * _a);
        draw_primitive_end();
        draw_set_colour(_c);
        for (var _w = 0; _w < 2; _w++) {
            draw_set_alpha(_w ? 0.75 + 0.25 * _a : 0.14 + 0.3 * _a);
            for (_i = 0; _i < _n; _i++) draw_line_width(_v[_i * 2], _v[_i * 2 + 1], _v[((_i + 1) mod _n) * 2], _v[((_i + 1) mod _n) * 2 + 1], _w ? 2 : 8);
        }
        draw_set_alpha(1);
        draw_set_colour(c_white);
    };
    static paint = function() {
        var _i, _k, _o, _n, _c = make_colour_rgb(120, 210, 255);
        // under the light a blue one, seen in front of the moon too
        for (_i = 0; _i < array_length(shots); _i++) {
            _o = shots[_i];
            _n = array_length(_o.past) div 2;
            for (_k = 0; _k < _n; _k++) show_glow(_o.past[_k * 2], _o.past[_k * 2 + 1], 6 + 16 * _k / _n, make_colour_rgb(10, 70, 210), 0.5 * _k / _n);
            show_glow(_o.x, _o.y, 40, make_colour_rgb(6, 50, 190), 0.95);
        }
        gpu_set_blendmode(bm_add);
        area("hit_body", merge_colour(make_colour_rgb(90, 160, 255), c_white, areas.body * 0.5), areas.body);
        area("hit_head", merge_colour(make_colour_rgb(255, 170, 70), c_white, areas.head * 0.5), areas.head);
        for (_i = 0; _i < array_length(shots); _i++) {
            _o = shots[_i];
            _n = array_length(_o.past) div 2;
            for (_k = 0; _k < _n; _k++) show_glow(_o.past[_k * 2], _o.past[_k * 2 + 1], 6 + 20 * _k / _n, _c, 0.30 * _k / _n);
            show_glow(_o.x, _o.y, 34, _c, 0.5);
            show_glow(_o.x, _o.y, 15, c_white, 1);
        }
        for (_i = 0; _i < array_length(marks); _i++) {
            _o = marks[_i];
            show_glow(_o[0], _o[1], 40 + 150 * _o[2], _c, 0.8 * power(1 - _o[2], 2));
            draw_set_colour(c_white);
            draw_set_alpha(0.8 * (1 - _o[2]));
            draw_circle(_o[0], _o[1], 10 + 90 * _o[2], true);
        }
        draw_set_alpha(1);
        gpu_set_blendmode(bm_normal);
    };
}

/// Hundreds of dragons around the one: recorded clips, one for each skin
function ShowFlock(_s, _count = 300) : Show(_s) constructor {
    clips = [];
    list = [];
    for (var _i = 0; _i < 3; _i++) array_push(clips, dragonbones_clip_create(s.data, "fly", "flyer", s.skins[_i], 30, true));
    for (var _i = 0; _i < _count; _i++) {
        var _far = 1 - power((_i + 0.5) / _count, 3.2);        // most of them far away. 1 far away, 0 near: sorted, the far ones are drawn first
        array_push(list, { far: _far, size: lerp(0.40, 0.045, power(_far, 0.55)), x: random_range(-700, 2000), y: random(1), fast: random_range(-26, 46), phase: random(2), skin: irandom(2), wave: random(6), beat: random_range(0.92, 1.14) });
    }
    static pilot = function(_alone, _mx, _my, _held) {
        s.burn = _held && !_alone;
        s.aim = _alone ? [940, 370 + 70 * sin(s.time * 0.8)] : [_mx, _my];
    };
    static after = function(_dt) {
        for (var _i = 0; _i < array_length(list); _i++) {
            var _d = list[_i];
            _d.x += _d.fast * (1.3 - _d.far) * _dt;
            if (_d.x > 2100) _d.x -= 2800;
            if (_d.x < -700) _d.x += 2800;
        }
    };
    static paint_behind = function() {
        var _w = matrix_get(matrix_world), _i, _d, _z = _w[0], _y, _p = s.p_lit;
        shader_set(shd_demo_lit);
        texture_set_stage(_p.lean, sprite_get_texture(s.lean, 0));
        shader_set_uniform_f(_p.fire, 0, 0, 185, 0);
        shader_set_uniform_f_array(_p.fire_tint, s.hot[0]);
        shader_set_uniform_f_array(_p.tint, s.tint(s.horizon));
        shader_set_uniform_f(_p.cut, 0, 0, 0, 0);
        shader_set_uniform_f(_p.sweep, -9000, -8000, 0, 0);
        dragonbones_clip_begin();
        for (_i = 0; _i < array_length(list); _i++) {
            _d = list[_i];
            _y = lerp(60 + 560 * _d.y, 130 + 380 * _d.y, _d.far) + 14 * (1.2 - _d.far) * sin(s.time * 0.9 + _d.wave);
            shader_set_uniform_f(_p.set, 0, s.bolt, 0.95, 0.94 - 0.5 * _d.far);
            dragonbones_clip_draw(clips[_d.skin], s.time * _d.beat + _d.phase, _d.x * _z + _w[12], _y * _z + _w[13], _d.size * _z, _d.size * _z, 3 * sin(s.time * 0.7 + _d.wave));
        }
        dragonbones_clip_end();
        shader_reset();
        matrix_set(matrix_world, _w);
    };
    static leave = function() { for (var _i = 0; _i < 3; _i++) dragonbones_clip_free(clips[_i]); };
}

// ---- their clips -------------------------------------------------------------------------------------------------------------------------------------------------

/// A new skin runs over the dragon, and the light of the land changes with it
function clip_skins(s, t, dt, first) {
    static at = [0.7, 2.9, 5.1], to = [1, 2, 0];
    if (first) clip_flight(s, 2600);
    for (var i = 0; i < 3; i++) if (t >= at[i] && t < at[i] + dt - 0.0001) s.change(to[i]);
    s.pilot();
    if (t < 6.6) { s.burn = false; s.aim = [940, 370 + 60 * sin(t * 1.3)]; }
    s.cam = clip_track([[0, 600, 340, 1.12], [9, 640, 360, 1.0]], t);
    s.update(dt);
}

function clip_parts(s, t, dt, first) {
    if (first) { clip_flight(s, 1000000000); demo_show(s, "parts"); }
    s.show.pilot(true, 0, 0, false);
    s.cam = clip_track([[0, 500, 310, 1.36], [9, 560, 325, 1.22]], t);
    s.update(dt);
}

/// Down with still wings, up with strong beats, a roar, on again: every change flows
function clip_blend(s, t, dt, first) {
    if (first) { clip_flight(s, 1000000000); s.place = [430, 200]; }
    var high = clip_value([[0, 180], [0.3, 180], [2.0, 640], [2.6, 640], [4.3, 200], [5.0, 230], [7.4, 560], [8.4, 560], [10, 260]], t);
    s.burn = false;
    s.aim = [930, high];
    if (t >= 5.0 && t < 5.0 + dt - 0.0001) s.say("roar");
    s.cam = clip_track([[0, 560, 330, 1.12], [2.4, 580, 390, 1.12], [4.8, 560, 300, 1.2], [5.6, 590, 290, 1.42], [7.0, 590, 290, 1.42], [10, 620, 360, 1.05]], t);
    s.update(dt);
}

/// Close to the knight: a character of its own inside the dragon
function clip_rider(s, t, dt, first) {
    static at = [0, 0];
    if (first) clip_flight(s, 1700);
    s.pilot();
    s.update(dt);
    var p = dragonbones_bone_get_position(s.dragon, "seat", 6, -40), k = clip_ease(5.0, 7.4, t);
    if (first) at = p;
    at = [lerp(at[0], p[0], 0.12), lerp(at[1], p[1], 0.12)];
    if (t < 3.2) { s.burn = false; }
    s.see = 1;
    s.sweep = [-400, clip_value([[0, at[0] - 260], [1.4, at[0] - 260], [2.6, at[0] + 10], [4.0, at[0] + 10], [5.2, at[0] - 330], [6.4, -420], [9, -420]], t)];
    if (s.sweep[1] <= -390) s.see = 0;
    s.cam = [lerp(at[0] + 20, 640, k), lerp(at[1], 360, k), lerp(2.7, 1.0, k)];
}

/// The dragon on the wall follows a light: five grids bend its face
function clip_look(s, t, dt, first) {
    static light = [0, 0];
    if (first) {
        random_set_seed(8);
        s.start();
        s.hold_see = true;
        s.grow = 1;
        s.web = 9999;
        s.flesh = 1;
        s.next_bolt = 99;
        s.say("rise");
        repeat (200) s.update(1 / 60);
        s.say("calm");
        repeat (90) { s.aim = [1080, 250]; s.update(1 / 60); }
    }
    light = clip_track([[0, 1080, 250], [0.5, 1080, 250], [1.6, 980, 470], [2.9, 210, 400], [3.9, 180, 170], [5.0, 420, 130], [6.3, 1090, 330], [7.2, 1060, 480], [8.6, 230, 300], [10, 230, 240]], t);
    s.aim = light;
    s.see = 1;
    s.sweep = [-400, clip_value([[0, 640], [3.6, 640], [4.8, 1700], [6.0, 1700], [7.6, -420], [10, -420]], t)];
    if (s.sweep[1] <= -390) s.see = 0;
    s.cam = clip_track([[0, 640, 330, 1.18], [5, 640, 320, 1.26], [10, 640, 345, 1.1]], t);
    s.lamp = light;
    s.update(dt);
}

function clip_grab(s, t, dt, first) {
    if (first) { clip_flight(s, 1000000000); demo_show(s, "grab"); s.show.pilot(true, 0, 0, false); repeat (150) s.update(1 / 60); }
    s.show.pilot(true, 0, 0, false);
    s.see = 1;
    s.sweep = [-400, clip_value([[0, 1700], [2.8, 1700], [4.6, -420], [10, -420]], t)];
    if (s.sweep[1] <= -390) s.see = 0;
    s.cam = clip_track([[0, 560, 285, 1.55], [4, 560, 285, 1.55], [10, 610, 325, 1.2]], t);
    s.update(dt);
}

function clip_hits(s, t, dt, first) {
    if (first) { clip_flight(s, 1000000000); demo_show(s, "hits"); }
    s.show.pilot(true, 0, 0, false);
    s.cam = clip_track([[0, 560, 320, 1.2], [9, 610, 345, 1.08]], t);
    s.update(dt);
}

function clip_flock(s, t, dt, first) {
    if (first) { clip_flight(s, 1000000000); demo_show(s, "flock"); }
    s.show.pilot(true, 0, 0, false);
    s.cam = clip_track([[0, 480, 300, 1.9], [0.8, 480, 300, 1.9], [4.5, 640, 350, 0.92], [10, 660, 350, 0.86]], t);
    s.update(dt);
}
