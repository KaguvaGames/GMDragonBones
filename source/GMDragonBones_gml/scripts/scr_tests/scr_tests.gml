// The self-test of GMDragonBones. It runs with DRAGONBONES_RUN=autotest, the argument -autotest, or ?autotest=1 in a browser.
// The log (dragonbones_log.txt) and pictures are left in the save folder; in a browser they are sent to the test server.

function test_web() {
    return os_browser != browser_not_a_browser;
}

function test_log(line) {
    array_push(global.test.lines, line);
    show_debug_message("[dragonbones] " + line);
    if (test_web()) return;
    var f = file_text_open_append("dragonbones_log.txt");   // at once: a crash must not take the log with it
    file_text_write_string(f, line);
    file_text_writeln(f);
    file_text_close(f);
}

function test_ok(good, what) {
    if (good) {
        global.test.pass++;
        return true;
    }
    global.test.fail++;
    global.test.here++;
    if (global.test.here <= 30) test_log("FAIL " + what);
    return false;
}

function test_near(a, b, what, room_for = 0.001) {
    return test_ok(is_numeric(a) && is_numeric(b) && abs(a - b) <= room_for, what + ": " + string(a) + ", expected " + string(b));
}

function test_save_text(file, text) {
    if (test_web()) {
        http_request("/save?name=" + file, "POST", ds_map_create(), text);
        return;
    }
    var b = buffer_create(string_byte_length(text) + 1, buffer_grow, 1);
    buffer_write(b, buffer_text, text);
    buffer_save(b, file);
    buffer_delete(b);
}

function test_save_surface(s, name) {
    if (!test_web()) {
        surface_save(s, "dragonbones_" + name + ".png");
        return;
    }
    var w = surface_get_width(s), h = surface_get_height(s), b = buffer_create(w * h * 4, buffer_fixed, 1);
    buffer_get_surface(b, s, 0);
    test_save_text("dragonbones_" + name + "_" + string(w) + "x" + string(h) + ".rgba.b64", buffer_base64_encode(b, 0, w * h * 4));
    buffer_delete(b);
}

/// A number small enough that string() would show 0.
function test_small(v) {
    if (v == 0) return "0";
    var e = 0;
    while (v < 1 && e < 20 && v * 1000000 * 1000000 * 1000000 > 0.000001) {
        v *= 10;
        e++;
    }
    return string(v) + (e ? "e-" + string(e) : "");
}

function test_read_json(file) {
    var t = __dragonbones_file(file);
    if (t == undefined) return undefined;
    var v = json_parse(t);
    if (test_web()) __dragonbones_repair(v);
    return v;
}

// ---- the queue ------------------------------------------------------------------------------------

function test_begin() {
    global.test = { lines: [], pass: 0, fail: 0, jobs: [], done: false, quit_in: 30, name: "", wait: 0, here: 0, spent: 0, steps: 0 };
    if (!test_web() && file_exists("dragonbones_log.txt")) file_delete("dragonbones_log.txt");
    test_log("GMDragonBones " + DRAGONBONES_VERSION + ", GameMaker " + GM_runtime_version + (test_web() ? ", browser" : ", os " + string(os_type)) + (code_is_compiled() ? ", compiled" : ""));
    var add = function(name, f, arg = undefined) { array_push(global.test.jobs, { name: name, f: f, arg: arg }); };
    add("shaders", test_shaders);
    add("loading", test_loading);
    add("playing", test_playing);
    add("skins and displays", test_dressing);
    add("bones", test_bones);
    add("hit areas", test_shapes);
    add("drawing", test_drawing);
    add("recorded clips", test_clips);
    add("dragon", test_dragon);
    add("flight", test_flight);
    add("probe", test_golden, "tests/probe");
    add("probe, old format", test_golden, "tests/probe_old");
    if (file_exists("ref/list.json")) {
        var list = test_read_json("ref/list.json");
        for (var i = 0; i < array_length(list); i++) if (string_pos("probe", list[i]) == 0) add(list[i], test_golden, "ref/" + list[i]);
    }
    else test_log("(the official runtime's own files are not in this build)");
}

/// A phone's graphics driver can refuse what a computer's takes: the picture is then wrong without any other error.
function test_shaders() {
    var list = [shd_demo_blur, shd_demo_fire, shd_demo_grey, shd_demo_land, shd_demo_lit, shd_demo_post, shd_demo_sky, shd_dragonbones];
    for (var i = 0; i < array_length(list); i++) test_ok(shader_is_compiled(list[i]), "the shader " + string(list[i]) + " compiles");
}

/// One test in each Draw event.
function test_draw() {
    var t = global.test;
    if (t.done) {
        t.quit_in--;
        if (t.quit_in == 0 && !test_web()) game_end();
        return;
    }
    var scene = global.demo.scene;
    if (scene.problem == "" && t.wait < 1200 && (!dragonbones_is_ready(scene.data) || sprite_get_width(scene.lean) < 2 || !dragonbones_is_ready(global.demo.flight.data) || sprite_get_width(global.demo.flight.lean) < 2)) {   // browsers fetch the pictures
        t.wait++;
        return;
    }
    if (array_length(t.jobs)) {
        var j = array_shift(t.jobs);
        t.name = j.name;
        t.here = 0;
        var fails = t.fail, t0 = get_timer();
        try {
            j.f(j.arg);
        }
        catch (e) {
            test_ok(false, j.name + " stopped: " + (is_struct(e) ? string(e.message) + " " + string(e[$ "stacktrace"]) : string(e)));
        }
        test_log((t.fail == fails ? "ok   " : "BAD  ") + j.name + " (" + string((get_timer() - t0) / 1000) + " ms)");
        return;
    }
    t.done = true;
    test_log("passed " + string(t.pass) + ", failed " + string(t.fail));
    test_log("RESULT=" + (t.fail == 0 && t.pass > 0 ? "PASS" : "FAIL"));
    show_debug_message("[dragonbones] autotest done pass=" + string(t.pass) + " fail=" + string(t.fail));
    if (test_web()) test_save_text("dragonbones_log.txt", string_join_ext("\n", t.lines) + "\n");
}

// ---- against the official runtime -----------------------------------------------------------------

/// The difference between two numbers, relative to their size when that is over 1.
function test_gap(a, b) {
    if (!is_numeric(b)) return 1000;
    var e = abs(a - b) / max(1, abs(a), abs(b));
    return is_nan(e) ? 1000 : e;
}

/// Compares a part with one recorded frame. Worst differences go into `w`: [bones, corners, colours, where, where].
function test_frame(p, want, w, at) {
    var arm = p.arm, i, k, e, n = array_length(want.bones), unit = [1, 0, 0, 1, 0, 0];
    if (n != arm.bone_count * 6) return test_ok(false, at + ": " + string(n) + " bone values, got " + string(arm.bone_count * 6));
    for (i = 0; i < n; i++) {
        e = test_gap(p.wm[i], want.bones[i]);
        if (e > w[0]) {
            w[0] = e;
            w[3] = at + " bone " + arm.bone_names[i div 6] + "[" + string(i mod 6) + "] " + string(p.wm[i]) + " expected " + string(want.bones[i]);
        }
    }
    n = array_length(want.slots);
    if (n != array_length(p.order)) return test_ok(false, at + ": number of slots");
    for (i = 0; i < n; i++) {
        var d = want.slots[i], s = p.order[i], sh = __dragonbones_shown(p, s), name = sh == undefined ? "" : sh.name;
        if (s != d.slot) return test_ok(false, at + ": place " + string(i) + " has slot " + arm.slot_names[s] + ", expected " + arm.slot_names[d.slot]);
        if (name != d.shows) return test_ok(false, at + ": slot " + arm.slot_names[s] + " shows '" + name + "', expected '" + d.shows + "'");
        if (sh == undefined) continue;
        e = test_gap(p.all_alphas[s], d.alpha);
        for (k = 0; k < 8; k++) e = max(e, test_gap(p.col[s * 8 + k], d.colour[k]));
        if (e > w[2]) {
            w[2] = e;
            w[5] = at + " slot " + arm.slot_names[s] + " alpha " + string(p.all_alphas[s]) + " has " + string([p.col[s * 8], p.col[s * 8 + 1], p.col[s * 8 + 2], p.col[s * 8 + 3]]) + " " + string(d);
        }
        if (struct_exists(d, "part")) {
            if (!test_ok(p.shown[s] != undefined, at + ": slot " + arm.slot_names[s] + " has no part")) continue;
            test_frame(p.shown[s], d.part, w, at + " in " + arm.slot_names[s]);
        }
        if (struct_exists(d, "points")) {
            var v = [];
            __dragonbones_vertices(p, s, sh, v, p.wm, unit);
            if (!test_ok(array_length(v) == array_length(d.points), at + ": points of " + name)) continue;
            for (k = 0; k < array_length(v); k++) {
                e = test_gap(v[k], d.points[k]);
                if (e > w[1]) {
                    w[1] = e;
                    w[4] = at + " slot " + arm.slot_names[s] + " " + name + "[" + string(k) + "] " + string(v[k]) + " expected " + string(d.points[k]);
                }
            }
        }
    }
    return test_ok(true, at);
}

/// Compares two lists of events "armature:kind:name@time".
function test_events(got, want, at) {
    var good = array_length(got) == array_length(want);
    for (var i = 0; i < array_length(got) && good; i++) {
        var a = string_split(got[i], "@"), b = string_split(want[i], "@");
        good = a[0] == b[0] && array_length(a) == array_length(b) && (array_length(a) < 2 || abs(real(a[1]) - real(b[1])) < 0.001);
    }
    test_ok(good, at + ": events " + string(got) + ", expected " + string(want));
}

function test_data(name) {
    var t = surface_create(4, 4), sp, atlas = [], k, data;
    sp = sprite_create_from_surface(t, 0, 0, 4, 4, false, false, 0, 0);
    surface_free(t);
    if (file_exists(name + "_tex.json")) array_push(atlas, __dragonbones_file(name + "_tex.json"));
    for (k = 0; k < 4; k++) if (file_exists(name + "_tex_" + string(k) + ".json")) array_push(atlas, __dragonbones_file(name + "_tex_" + string(k) + ".json"));
    data = dragonbones_load_string(__dragonbones_file(name + "_ske.json"), array_length(atlas) ? atlas : undefined, array_create(8, sp));
    if (data != undefined) {
        dragonbones_is_ready(data);
        for (k = 0; k < min(5, array_length(data.warnings)); k++) test_log("     " + data.warnings[k]);
    }
    return data;
}

function test_golden(name) {
    var g = test_read_json(name + ".golden.json"), i, w = [0, 0, 0, "", "", ""], t0;
    if (!test_ok(g != undefined, name + " is missing")) return;
    var data = test_data(name);
    if (!test_ok(data != undefined, name + ": " + dragonbones_get_error())) return;
    global.test.spent = 0;
    global.test.steps = 0;
    var most = [0, 0, 0], k, sc;
    for (i = 0; i < array_length(g.scenarios); i++) {
        sc = g.scenarios[i];
        w = [0, 0, 0, "", "", ""];
        test_scenario(data, sc, w);
        test_ok(w[0] < 0.0002, "bones: " + w[3]);
        test_ok(w[1] < 0.0002, "corners: " + w[4]);
        test_ok(w[2] < 0.0002, "colours: " + w[5]);
        for (k = 0; k < 3; k++) most[k] = max(most[k], w[k]);
    }
    test_log("     " + string(global.test.spent / global.test.steps) + " microseconds an update; largest difference: bones " + test_small(most[0]) + ", corners " + test_small(most[1]) + ", colours " + test_small(most[2]));
    dragonbones_free(data);
}

function test_scenario(data, sc, worst) {
    var ch = dragonbones_create(data, 0, 0, sc.armature), f = 0, i, k, o, at, kinds = ["start", "loop", "complete", "event", "sound", "end"];
    if (!test_ok(ch != undefined, "no armature " + sc.armature)) return;
    ch.heard = [];
    ch.notes = [];
    for (i = 0; i < 6; i++) dragonbones_on(ch, kinds[i], method({ kind: kinds[i] }, function(c, e) { array_push(c.heard, e.armature + ":" + kind + ":" + e.name + (kind == "event" || kind == "sound" ? "@" + string_format(e.time, 1, 6) : "")); }));
    for (i = 0; i <= sc.steps; i++) {
        for (k = 0; k < array_length(sc.script); k++) {
            o = sc.script[k];
            if (o[0] != i) continue;
            switch (o[1]) {
                case "play":
                    ch.held = array_length(o) > 6 && o[6];
                    __dragonbones_start(ch.part, o[2], o[4], o[3], o[5], ch.held);
                    break;
                case "speed": __dragonbones_track(ch, o[2]).speed = o[3]; break;
                case "weight": dragonbones_set_weight(ch, o[2], o[3]); break;
                case "time": __dragonbones_seek(ch, ch.part, __dragonbones_track(ch, o[2]), o[3]); break;
                case "value": dragonbones_set_parameter(ch, o[3], o[2]); break;
                case "stop": if (__dragonbones_track(ch, o[2]) != undefined) __dragonbones_leave(ch.part, __dragonbones_track(ch, o[2]), o[3], false); break;
            }
        }
        if (i == 0) continue;
        var t0 = get_timer();
        dragonbones_update(ch, sc.dt);
        global.test.spent += get_timer() - t0;
        global.test.steps++;
        if (f >= array_length(sc.frames) || sc.frames[f].step != i) {
            if (array_length(ch.heard)) test_ok(false, sc.armature + " " + sc.kind + " " + sc.animation + " step " + string(i) + ": unexpected events " + string(ch.heard));
            ch.heard = [];
            continue;
        }
        at = sc.armature + " " + sc.kind + " " + sc.animation + " step " + string(i);
        if (struct_exists(sc.frames[f], "bones")) test_frame(ch.part, sc.frames[f], worst, at);
        test_events(ch.heard, sc.frames[f].events, at);
        ch.heard = [];
        f++;
    }
}
