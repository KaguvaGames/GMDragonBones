// The self-test, second part: the library itself, with small skeletons made here and the dragon of the demo.

/// A page of 64 by 32: the left half is red, the right half white.
function test_page() {
    static s = -1;
    if (s >= 0 && sprite_exists(s)) return s;
    var t = surface_create(64, 32);
    surface_set_target(t);
    draw_clear(c_white);
    draw_set_alpha(1);
    draw_set_colour(c_red);
    draw_rectangle(0, 0, 31, 31, false);
    draw_set_colour(c_white);
    surface_reset_target();
    s = sprite_create_from_surface(t, 0, 0, 64, 32, false, false, 0, 0);
    surface_free(t);
    return s;
}

function test_block_json() {
    var sq = function(name, path = "") { return { name: name, path: path == "" ? name : path }; };
    var turn = [{ duration: 24, tweenEasing: 0, rotate: 0 }, { duration: 0, rotate: 90 }];
    return {
        frameRate: 24, name: "block", version: "5.5", compatibleVersion: "5.5",
        armature: [{
            type: "Armature", name: "block", frameRate: 24,
            bone: [{ name: "root" }, { name: "arm", parent: "root", length: 40, transform: { x: 20 } }, { name: "tip", parent: "arm", transform: { x: 40 } }],
            slot: [{ name: "body", parent: "root" }, { name: "hand", parent: "tip" }, { name: "area", parent: "root" }],
            skin: [{ name: "", slot: [{ name: "body", display: [sq("red"), sq("white")] }, { name: "hand", display: [sq("white")] }, { name: "area", display: [{ type: "boundingBox", name: "zone", subType: "rectangle", width: 40, height: 20 }] }] },
                { name: "other", slot: [{ name: "hand", display: [sq("white", "red")] }] }],
            animation: [
                { name: "turn", duration: 24, playTimes: 0, bone: [{ name: "arm", rotateFrame: turn }] },
                { name: "slide", duration: 12, playTimes: 1, frame: [{ duration: 6 }, { duration: 6, events: [{ name: "step", bone: "arm", slot: "body", ints: [7], floats: [0.5], strings: ["left"] }], sound: "thud" }], bone: [{ name: "root", translateFrame: [{ duration: 12, tweenEasing: 0 }, { duration: 0, x: 60 }] }] },
                { name: "flash", duration: 12, playTimes: 0, slot: [{ name: "body", displayFrame: [{ duration: 6, value: 0 }, { duration: 6, value: 1 }] }] },
                { name: "lift", duration: 10, playTimes: 0, bone: [{ name: "tip", translateFrame: [{ duration: 10, tweenEasing: 0 }, { duration: 0, y: 100 }] }] },
                { name: "both", type: "tree", duration: 10, playTimes: 0, timeline: [{ name: "turn", type: 40, frame: [{ duration: 10, value: 0 }] }, { name: "lift", type: 40, frame: [{ duration: 10, value: 0 }] }] }],
            defaultActions: [{ gotoAndPlay: "turn" }]
        }]
    };
}

function test_block_atlas(name = "block") {
    return json_stringify({ name: name, imagePath: "none.png", width: 64, height: 32, SubTexture: [{ name: "red", x: 0, y: 0, width: 32, height: 32 }, { name: "white", x: 32, y: 0, width: 32, height: 32 }] });
}

function test_block(change = undefined) {
    var o = test_block_json();
    if (change != undefined) change(o);
    return dragonbones_load_string(json_stringify(o), test_block_atlas(), [test_page()]);
}

/// A file that must be refused with a reason, without stopping the game.
function test_refused(json, what, atlas = undefined) {
    var d = undefined;
    try {
        d = dragonbones_load_string(json, atlas ?? test_block_atlas(), [test_page()]);
        // Animations are read when they are first used.
        if (d != undefined) {
            var c = dragonbones_create(d, 0, 0), a = dragonbones_get_animations(d);
            for (var i = 0; i < array_length(a); i++) {
                dragonbones_play(c, a[i], 0, 0);
                dragonbones_update(c, 0.1);
            }
        }
    }
    catch (e) {
        test_ok(false, what + ": stopped with " + string(e.message));
        return undefined;
    }
    return d;
}

function test_loading(unused) {
    var d = test_block(), i;
    if (!test_ok(d != undefined, "the block: " + dragonbones_get_error())) return;
    test_ok(dragonbones_is_ready(d), "ready");
    test_ok(array_equals(dragonbones_get_armatures(d), ["block"]), "armatures");
    test_ok(array_equals(dragonbones_get_animations(d), ["turn", "slide", "flash", "lift", "both"]), "animations " + string(dragonbones_get_animations(d)));
    test_ok(array_equals(dragonbones_get_bones(d), ["root", "arm", "tip"]), "bones");
    test_ok(array_equals(dragonbones_get_slots(d), ["body", "hand", "area"]), "slots");
    test_ok(array_equals(dragonbones_get_displays(d, "body"), ["red", "white"]), "displays");
    test_ok(array_length(dragonbones_get_skins(d)) == 2, "skins " + string(dragonbones_get_skins(d)));
    test_near(dragonbones_get_duration(d, "turn"), 1, "duration");
    test_near(dragonbones_get_duration(d, "nothing"), -1, "duration of nothing");
    test_ok(dragonbones_get_format(d) == "5.5", "format");
    test_ok(array_length(dragonbones_get_warnings(d)) == 0, "warnings " + string(dragonbones_get_warnings(d)));
    test_ok(dragonbones_create(d, 0, 0, "nobody") == undefined && dragonbones_get_error() != "", "an armature that does not exist");
    var c = dragonbones_create(d, 0, 0);
    dragonbones_free(d);
    test_ok(!dragonbones_is_ready(d) && sprite_exists(test_page()), "freed; the game's own sprite stays");
    dragonbones_update(c, 0.1);
    dragonbones_draw(c);
    test_ok(dragonbones_create(d, 0, 0) == undefined && !dragonbones_play(c, "turn"), "a freed file is not used");
    dragonbones_free(d);
    // from memory
    var t = json_stringify(test_block_json()), at = test_block_atlas(), b = buffer_create(string_byte_length(t), buffer_fixed, 1), b2 = buffer_create(string_byte_length(at), buffer_fixed, 1);
    buffer_write(b, buffer_text, t);
    buffer_write(b2, buffer_text, at);
    d = dragonbones_load_buffer(b, b2, [test_page()]);
    test_ok(d != undefined && array_length(dragonbones_get_bones(d)) == 3, "from buffers: " + dragonbones_get_error());
    buffer_delete(b);
    buffer_delete(b2);
    dragonbones_free(d);
    // files that are no good
    test_ok(dragonbones_load("missing_ske.json") == undefined && dragonbones_get_error() != "", "a missing file");
    var bad = ["", "x", "{", "[]", "{}", "[1,2]", "{\"armature\":[]}", "{\"armature\":5}", "{\"armature\":[5]}", "null", string_copy(t, 1, string_length(t) div 2)];
    for (i = 0; i < array_length(bad); i++) {
        d = test_refused(bad[i], "bad file " + string(i));
        test_ok(d == undefined && dragonbones_get_error() != "", "bad file " + string(i) + " is refused");
    }
    test_ok(test_refused(t, "a bad atlas", "{") == undefined && dragonbones_get_error() != "", "a bad atlas is refused");
    // damaged in one place: refused or repaired, but it never stops the game
    var hurt = [
        function(o) { o.armature[0].bone[1].parent = "nobody"; },
        function(o) { o.armature[0].bone[1].parent = "arm"; },
        function(o) { o.armature[0].bone[0].parent = "tip"; },
        function(o) { o.armature[0].slot[0].parent = "nobody"; },
        function(o) { o.armature[0].skin[0].slot[0].display[0].path = "nothing"; },
        function(o) { o.armature[0].skin = "none"; },
        function(o) { o.armature[0].bone = []; },
        function(o) { o.armature[0].slot = 3; },
        function(o) { o.armature[0].animation[0].bone[0].name = "nobody"; },
        function(o) { o.armature[0].animation[0].duration = -5; },
        function(o) { o.armature[0].animation[0].duration = 0; },
        function(o) { o.armature[0].animation[0].bone[0].rotateFrame = [{ duration: "x" }]; },
        function(o) { o.armature[0].animation[0].bone[0].rotateFrame = []; },
        function(o) { o.armature[0].frameRate = 0; },
        function(o) { o.armature[0].animation[4].timeline[0].name = "both"; },
        function(o) { o.armature[0].skin[0].slot[0].display[0] = { type: "mesh", name: "red", width: 32, height: 32, vertices: [0, 0, 1, 0, 1, 1], uvs: [0, 0, 1, 0, 1, 1], triangles: [0, 1, 9] }; },
        function(o) { o.armature[0].skin[0].slot[0].display[0] = { type: "mesh", name: "red", width: 32, height: 32, vertices: [0, 0, 1, 0, 1, 1], uvs: [0, 0], triangles: [0, 1, 2] }; },
        function(o) { o.armature[0].skin[0].slot[0].display[0] = { type: "armature", name: "block" }; },
        function(o) { o.armature[0].ik = [{ name: "k", bone: "arm", target: "nobody", chain: 1 }]; }];
    for (i = 0; i < array_length(hurt); i++) {
        var o = test_block_json();
        hurt[i](o);
        d = test_refused(json_stringify(o), "damaged file " + string(i));
        test_ok(d != undefined || dragonbones_get_error() != "", "damaged file " + string(i) + " says what is wrong");
        if (d != undefined) dragonbones_free(d);
    }
}

function test_playing(unused) {
    var d = test_block(), c = dragonbones_create(d, 100, 100), i;
    test_ok(dragonbones_play(c, "turn"), "play");
    test_ok(!dragonbones_play(c, "nothing") && dragonbones_get_error() != "", "play what is not there");
    test_ok(dragonbones_get_animation(c) == "turn" && dragonbones_get_animation(c, 3) == "", "name");
    repeat (15) dragonbones_update(c, 1 / 60);
    test_near(dragonbones_get_time(c), 0.25, "time");
    test_near(dragonbones_bone_get_angle(c, "arm"), 337.5, "angle after a quarter", 0.01);
    dragonbones_play(c, "turn");
    test_near(dragonbones_get_time(c), 0.25, "asking again does nothing");
    dragonbones_play(c, "turn", 0, 0, 0, true);
    test_near(dragonbones_get_time(c), 0, "restart");
    dragonbones_set_time(c, 0.5);
    dragonbones_update(c, 0);
    test_near(dragonbones_bone_get_angle(c, "arm"), 315, "after a jump", 0.01);
    dragonbones_set_speed(c, 2);
    dragonbones_update(c, 0.125);
    test_near(dragonbones_get_time(c), 0.75, "twice as fast");
    dragonbones_set_speed(c, 1);
    dragonbones_set_speed(c, -1, 0);
    dragonbones_update(c, 0.25);
    test_near(dragonbones_get_time(c), 0.5, "backwards");
    // the same after 1 second in steps of 1/30 and 1/120
    var a = dragonbones_create(d, 0, 0), b = dragonbones_create(d, 0, 0);
    dragonbones_play(a, "turn", 0, 0);
    dragonbones_play(b, "turn", 0, 0);
    repeat (20) dragonbones_update(a, 1 / 30);
    repeat (80) dragonbones_update(b, 1 / 120);
    test_near(dragonbones_bone_get_angle(a, "arm"), dragonbones_bone_get_angle(b, "arm"), "any frame rate", 0.01);
    // an animation that ends, with what it tells
    c = dragonbones_create(d, 0, 0);
    c.heard = [];
    var kinds = ["start", "loop", "complete", "end", "event", "sound"];
    for (i = 0; i < 6; i++) dragonbones_on(c, kinds[i], method({ kind: kinds[i] }, function(who, e) { array_push(who.heard, [kind, e]); }));
    dragonbones_play(c, "slide", 1, 0);
    repeat (40) dragonbones_update(c, 1 / 60);
    var names = "";
    for (i = 0; i < array_length(c.heard); i++) names += c.heard[i][0] + ":" + c.heard[i][1].name + " ";
    test_ok(names == "start:slide event:step sound:thud loop:slide complete:slide " || names == "start:slide sound:thud event:step loop:slide complete:slide ", "told: " + names);
    test_ok(dragonbones_is_finished(c), "finished");
    test_near(dragonbones_bone_get_position(c, "root")[0], 60, "it stays at its end");
    for (i = 0; i < array_length(c.heard); i++) if (c.heard[i][0] == "event") {
        var e = c.heard[i][1];
        test_ok(e.bone == "arm" && e.slot == "body" && e.ints[0] == 7 && e.floats[0] == 0.5 && e.strings[0] == "left", "what the event carries");
        test_near(e.time, 0.25, "when the event is");
    }
    dragonbones_on(c, "start", undefined);
    // one after the other
    c.heard = [];
    dragonbones_play(c, "slide", 1, 0);
    dragonbones_queue(c, "flash", 1, 0);
    dragonbones_queue(c, "turn", 0, 0);
    test_ok(!dragonbones_queue(c, "nothing"), "queue what is not there");
    repeat (33) dragonbones_update(c, 1 / 60);
    test_ok(dragonbones_get_animation(c) == "flash", "the second in line: " + dragonbones_get_animation(c));
    repeat (33) dragonbones_update(c, 1 / 60);
    test_ok(dragonbones_get_animation(c) == "turn", "the third in line: " + dragonbones_get_animation(c));
    // one time over the others
    dragonbones_play(c, "turn", 0, 0);
    test_ok(dragonbones_play_once(c, "lift", 2, 0.05), "play once");
    repeat (6) dragonbones_update(c, 1 / 60);
    test_ok(dragonbones_get_animation(c, 2) == "lift" && dragonbones_get_animation(c) == "turn", "both play");
    repeat (60) dragonbones_update(c, 1 / 60);
    test_ok(dragonbones_get_animation(c, 2) == "", "it left its track");
    // tracks, weight, stop
    c = dragonbones_create(d, 0, 0);
    dragonbones_play(c, "slide", 0, 0);
    dragonbones_play(c, "lift", 0, 0, 1);
    dragonbones_set_weight(c, 1, 0.5);
    dragonbones_set_time(c, 0.25, 0);
    dragonbones_set_time(c, 0.25 * 10 / 24 * 2, 1);
    dragonbones_update(c, 0);
    var p = dragonbones_bone_get_position(c, "tip");
    test_near(p[0], 90, "track 0 moves the root", 0.01);
    test_near(p[1], 25, "track 1 at half weight", 0.01);
    dragonbones_stop(c, 1);
    dragonbones_update(c, 0);
    test_ok(dragonbones_get_animation(c, 1) == "", "stopped");
    dragonbones_stop(c);
    dragonbones_update(c, 0.1);
    test_ok(dragonbones_get_animation(c) == "" && dragonbones_is_finished(c), "all stopped");
    // a soft change: in the middle of it the arm is between the two
    c = dragonbones_create(d, 0, 0);
    dragonbones_play(c, "turn", 0, 0);
    dragonbones_set_time(c, 0.5);
    dragonbones_update(c, 0);
    dragonbones_play(c, "flash", 0, 0.2);
    var last = 45, good = true, jump = 0, now;
    repeat (30) {
        dragonbones_update(c, 1 / 60);
        now = (360 - dragonbones_bone_get_angle(c, "arm")) mod 360;
        jump = max(jump, abs(now - last));
        last = now;
    }
    test_ok(last < 0.01 || last > 359.99, "the arm is back: " + string(last));
    test_ok(jump < 8, "no jump: " + string(jump));
    // the game steers
    c = dragonbones_create(d, 0, 0);
    dragonbones_play(c, "both", 0, 0);
    dragonbones_steer(c, "turn", 0.5);
    dragonbones_steer(c, "lift", 0.3);
    dragonbones_update(c, 0.3);
    test_near(dragonbones_bone_get_angle(c, "arm"), 315, "steered to the half", 0.01);
    p = dragonbones_bone_get_position(c, "tip");
    test_near(p[0], 20 + (40 - 30) * sqrt(0.5), "and the other as well", 0.01);
    test_near(p[1], (40 + 30) * sqrt(0.5), "in both directions", 0.01);
    dragonbones_steer(c, "turn", undefined);
    dragonbones_update(c, 0.01);
    test_near((dragonbones_bone_get_angle(c, "arm") + 1) mod 360, 1, "given back", 0.01);
    dragonbones_steer(c, "turn", 9);
    dragonbones_steer(c, "nothing", 1);
    dragonbones_update(c, 0.01);
    // strange numbers
    dragonbones_update(c, 0);
    dragonbones_update(c, -1);
    dragonbones_update(c, 100000);
    dragonbones_update(c, 0.1, false);
    test_ok(!is_nan(dragonbones_bone_get_position(c, "tip")[0]), "still numbers");
    dragonbones_destroy(c);
    dragonbones_destroy(c);
    dragonbones_update(c, 0.1);
    dragonbones_draw(c);
    test_ok(!dragonbones_play(c, "turn") && dragonbones_get_animation(c) == "", "a destroyed one does nothing");
    dragonbones_free(d);
}

function test_dressing(unused) {
    var d = test_block(), c = dragonbones_create(d, 0, 0);
    dragonbones_play(c, "flash", 0, 0);
    dragonbones_update(c, 0.1);
    test_ok(dragonbones_get_display(c, "body") == "red", "the first display");
    dragonbones_update(c, 0.2);
    test_ok(dragonbones_get_display(c, "body") == "white", "the animation changes it");
    test_ok(dragonbones_set_display(c, "body", "red"), "set");
    dragonbones_update(c, 0.5);
    dragonbones_update(c, 0.01);
    test_ok(dragonbones_get_display(c, "body") == "red", "the game holds it");
    test_ok(dragonbones_set_display(c, "body", "") && dragonbones_get_display(c, "body") == "", "nothing");
    test_ok(dragonbones_set_display(c, "body", 1) && dragonbones_get_display(c, "body") == "white", "by number");
    test_ok(!dragonbones_set_display(c, "body", "hat") && !dragonbones_set_display(c, "tail", "red"), "what is not there");
    dragonbones_clear_display(c, "body");
    dragonbones_set_time(c, 0.1);
    dragonbones_update(c, 0);
    test_ok(dragonbones_get_display(c, "body") == "red", "given back");
    test_ok(dragonbones_set_skin(c, "other") && dragonbones_get_display(c, "hand") == "white" && dragonbones_get_display(c, "body") == "red", "a skin");
    test_ok(!dragonbones_set_skin(c, "nobody"), "no such skin");
    test_ok(dragonbones_set_skin(c, []), "back to the default");
    dragonbones_free(d);
}

function test_bones(unused) {
    var d = test_block(), c = dragonbones_create(d, 200, 100), p;
    dragonbones_play(c, "turn", 0, 0);
    dragonbones_set_time(c, 0);
    dragonbones_update(c, 0);
    p = dragonbones_bone_get_position(c, "tip", 5, 3);
    test_near(p[0], 265, "place of a point");
    test_near(p[1], 103, "and its height");
    c.xscale = -2;
    c.yscale = 3;
    c.x = 10;
    p = dragonbones_bone_get_position(c, "tip", 5, 3);
    test_near(p[0], 10 - 130, "turned over");
    test_near(p[1], 109, "and taller");
    test_near(dragonbones_bone_get_angle(c, "arm"), 180, "it points left");
    p = dragonbones_bone_get_scale(c, "arm");
    test_ok(abs(p[0] - 2) < 0.001 && abs(p[1] + 3) < 0.001, "size " + string(p));
    c.xscale = 1;
    c.yscale = 1;
    c.angle = 90;
    p = dragonbones_bone_get_position(c, "tip");
    test_ok(abs(p[0] - 10) < 0.001 && abs(p[1] - 40) < 0.001, "turned as a whole " + string(p));
    c.angle = 0;
    test_ok(dragonbones_bone_set_angle(c, "arm", 90), "set an angle");
    dragonbones_update(c, 0);
    test_near(dragonbones_bone_get_angle(c, "arm"), 90, "it points up", 0.01);
    dragonbones_bone_look_at(c, "arm", 30, 400);
    dragonbones_update(c, 0);
    test_near(dragonbones_bone_get_angle(c, "arm"), 270, "it looks down", 0.01);
    dragonbones_bone_release(c, "arm");
    dragonbones_bone_adjust(c, "arm", 30, 2, 1);
    dragonbones_update(c, 0);
    test_near(dragonbones_bone_get_angle(c, "arm"), 30, "added to the animation", 0.01);
    test_near(dragonbones_bone_get_scale(c, "arm")[0], 2, "made longer");
    dragonbones_bone_release(c);
    dragonbones_bone_set_position(c, "tip", 77, 33);
    dragonbones_update(c, 0);
    p = dragonbones_bone_get_position(c, "tip");
    test_ok(abs(p[0] - 77) < 0.001 && abs(p[1] - 33) < 0.001, "held in the room " + string(p));
    dragonbones_bone_release(c);
    dragonbones_update(c, 0);
    test_near(dragonbones_bone_get_position(c, "tip")[0], 70, "let go");
    test_ok(!dragonbones_bone_set_angle(c, "tail", 3) && dragonbones_bone_get_position(c, "tail")[0] == 0 && dragonbones_bone_get_angle(c, "tail") == 0, "no such bone");
    // an instance on a bone
    var who = instance_create_depth(0, 0, 0, obj_follower);
    test_ok(dragonbones_attach_instance(c, "tip", who, 10), "attach");
    dragonbones_set_time(c, 0.5);
    dragonbones_update(c, 0);
    p = dragonbones_bone_get_position(c, "tip", 10);
    test_ok(abs(who.x - p[0]) < 0.001 && abs(who.y - p[1]) < 0.001 && abs(who.image_angle - 315) < 0.01, "it follows");
    dragonbones_detach_instance(c, who);
    who.x = 5;
    dragonbones_update(c, 0.1);
    test_ok(who.x == 5, "it is free again");
    dragonbones_attach_instance(c, "tip", who);
    instance_destroy(who);
    dragonbones_update(c, 0.1);
    dragonbones_update(c, 0.1);
    test_ok(true, "a destroyed one is let go");
    dragonbones_free(d);
}

function test_shapes(unused) {
    var d = test_block(), c = dragonbones_create(d, 100, 100);
    dragonbones_stop(c);
    dragonbones_update(c, 0);
    test_ok(dragonbones_hit_point(c, 100, 100) == "zone" && dragonbones_hit_point(c, 119, 109) == "zone", "a point in it: " + dragonbones_hit_point(c, 100, 100));
    test_ok(dragonbones_hit_point(c, 121, 100) == "" && dragonbones_hit_point(c, 100, 111) == "", "a point outside");
    test_ok(dragonbones_hit_line(c, 0, 100, 300, 100) == "zone" && dragonbones_hit_line(c, 0, 80, 300, 80) == "", "a line");
    test_ok(dragonbones_hit_circle(c, 130, 100, 11) == "zone" && dragonbones_hit_circle(c, 130, 100, 9) == "", "a circle");
    test_ok(dragonbones_hit_point(c, 100, 100, "body") == "" && dragonbones_hit_point(c, 100, 100, "area") == "zone", "one slot only");
    var s = dragonbones_get_shape(c, "area");
    test_ok(is_array(s) && array_length(s) == 8, "corners");
    test_ok(dragonbones_get_shape(c, "body") == undefined, "a picture has none");
    test_ok(dragonbones_point_in_slot(c, "hand", 160, 100) && !dragonbones_point_in_slot(c, "hand", 100, 100), "the hand");
    test_ok(dragonbones_slot_at(c, 160, 100) == "hand" && dragonbones_slot_at(c, 100, 100) == "body" && dragonbones_slot_at(c, 0, 0) == "", "what is there");
    var b = dragonbones_get_bounds(c);
    test_ok(abs(b.left - 84) < 0.01 && abs(b.right - 176) < 0.01 && abs(b.top - 84) < 0.01 && abs(b.bottom - 116) < 0.01, "bounds " + string(b));
    c.xscale = 2;
    test_ok(dragonbones_hit_point(c, 135, 100) == "zone", "it grows with the character");
    dragonbones_free(d);
}

/// A colour of a surface as text, rounded, so that one step of difference does not matter.
function test_colour(s, xx, yy) {
    var c = surface_getpixel(s, xx, yy);
    return string(round(colour_get_red(c) / 16) * 16) + "," + string(round(colour_get_green(c) / 16) * 16) + "," + string(round(colour_get_blue(c) / 16) * 16);
}

function test_canvas(c, back = c_black) {
    static s = -1;
    if (!surface_exists(s)) s = surface_create(200, 200);
    surface_set_target(s);
    draw_clear(back);
    if (c != undefined) dragonbones_draw(c);
    surface_reset_target();
    return s;
}

function test_drawing(unused) {
    var d = test_block(), c = dragonbones_create(d, 100, 100), s, b0 = string(gpu_get_blendmode_ext());
    dragonbones_stop(c);
    dragonbones_update(c, 0);
    s = test_canvas(c);
    test_ok(test_colour(s, 100, 100) == "256,0,0" && test_colour(s, 160, 100) == "256,256,256" && test_colour(s, 130, 100) == "0,0,0", "two pictures: " + test_colour(s, 100, 100) + " " + test_colour(s, 160, 100) + " " + test_colour(s, 130, 100));
    test_ok(test_colour(s, 100, 86) == "256,0,0" && test_colour(s, 100, 82) == "0,0,0", "their edges");
    test_ok(string(gpu_get_blendmode_ext()) == b0 && shader_current() == -1, "the drawing settings are as before");
    c.colour = c_lime;
    c.alpha = 0.5;
    s = test_canvas(c);
    test_ok(test_colour(s, 160, 100) == "0,128,0" && test_colour(s, 100, 100) == "0,0,0", "colour and alpha " + test_colour(s, 160, 100));
    c.colour = c_white;
    c.alpha = 1;
    dragonbones_set_slot_colour(c, "hand", c_blue, 0.5);
    s = test_canvas(c, c_red);
    test_ok(test_colour(s, 160, 100) == "128,0,128" || test_colour(s, 160, 100) == "112,0,128", "one slot tinted " + test_colour(s, 160, 100));
    dragonbones_set_slot_colour(c, "hand", c_white);
    dragonbones_set_skin(c, "other");
    s = test_canvas(c);
    test_ok(test_colour(s, 160, 100) == "256,0,0", "another skin");
    dragonbones_set_skin(c, []);
    // a sprite of the game in its hand
    var e = dragonbones_attach_sprite(c, "hand", test_page(), 0, 0, 30);
    s = test_canvas(c);
    test_ok(test_colour(s, 170, 140) == "256,0,0" && test_colour(s, 198, 140) == "256,256,256", "a sprite attached " + test_colour(s, 170, 140));
    e.y = -60;
    s = test_canvas(c);
    test_ok(test_colour(s, 170, 140) == "0,0,0" && test_colour(s, 170, 50) == "256,0,0", "and moved");
    dragonbones_detach_sprite(c, e);
    s = test_canvas(c);
    test_ok(test_colour(s, 170, 50) == "0,0,0", "and taken away");
    test_ok(dragonbones_attach_sprite(c, "tail", test_page()) == undefined, "no such slot");
    // many in one go
    var many = array_create(20), i, calls;
    for (i = 0; i < 20; i++) many[i] = dragonbones_create(d, 10 * i, 100);
    surface_set_target(s);
    dragonbones_batch_begin();
    for (i = 0; i < 20; i++) dragonbones_batch_add(many[i]);
    calls = dragonbones_batch_end();
    surface_reset_target();
    test_ok(calls == 1, "20 characters in one draw call: " + string(calls));
    dragonbones_draw_debug(c);
    // a shader of the game
    c.x = 100;
    surface_set_target(s);
    draw_clear(c_black);
    shader_set(shd_demo_grey);
    dragonbones_draw(c);
    shader_reset();
    surface_reset_target();
    test_ok(test_colour(s, 100, 100) == "80,80,80" || test_colour(s, 100, 100) == "96,96,96", "through the game's own shader: " + test_colour(s, 100, 100));
    dragonbones_free(d);
    // how pictures mix: a white square with each mode over a middle red
    var kinds = ["normal", "add", "multiply", "screen", "erase"], want = ["128,128,128", "256,128,128", "64,0,0", "192,128,128", "0,0,0"], k;
    for (k = 0; k < 5; k++) {
        global.test_mode = kinds[k];
        d = test_block(function(o) { o.armature[0].slot[1].blendMode = global.test_mode; o.armature[0].slot[1].color = { rM: 50, gM: 50, bM: 50 }; });
        c = dragonbones_create(d, 100, 100);
        dragonbones_stop(c);
        dragonbones_update(c, 0);
        s = test_canvas(c, make_colour_rgb(128, 0, 0));
        test_ok(test_colour(s, 160, 100) == want[k], kinds[k] + ": " + test_colour(s, 160, 100));
        dragonbones_free(d);
    }
}

function test_clips(unused) {
    var d = test_block(), clip = dragonbones_clip_create(d, "turn", undefined, undefined, 24), c = dragonbones_create(d, 100, 100), s, a, b, i;
    if (!test_ok(clip != undefined, "a clip: " + dragonbones_get_error())) return;
    dragonbones_play(c, "turn", 0, 0);
    for (i = 0; i < 4; i++) {
        dragonbones_set_time(c, i / 4);
        dragonbones_update(c, 0);
        s = test_canvas(c);
        var p = dragonbones_bone_get_position(c, "tip");
        a = test_colour(s, p[0], p[1]);
        s = test_canvas(undefined);
        surface_set_target(s);
        dragonbones_clip_draw(clip, i / 4 + 0.001, 100, 100);
        surface_reset_target();
        b = test_colour(s, p[0], p[1]);
        test_ok(a == "256,256,256" && a == b, "frame " + string(i) + ": " + a + " and " + b);
    }
    surface_set_target(s);
    draw_clear(c_black);
    dragonbones_clip_begin();
    dragonbones_clip_draw(clip, 0, 50, 50, 1, 1, 90);
    dragonbones_clip_draw(clip, 0, 100, 150, -1, 1, 0, c_aqua);
    dragonbones_clip_end();
    surface_reset_target();
    test_ok(test_colour(s, 50, 50) == "256,0,0" && test_colour(s, 40, 150) == "0,256,256", "turned, and turned over with a colour: " + test_colour(s, 50, 50) + " " + test_colour(s, 40, 150));
    test_ok(dragonbones_clip_create(d, "nothing") == undefined, "no such animation");
    dragonbones_clip_free(clip);
    dragonbones_clip_free(clip);
    dragonbones_clip_draw(clip, 0, 0, 0);
    dragonbones_free(d);
}

/// The dragon of the demo: its files, its grids, and pictures to look at.
function test_dragon(unused) {
    var s = global.demo.scene, d = s.data, c, i, a, worst = 0, k, t0, n = 200, x0, x1;
    if (!test_ok(d != undefined, "the dragon: " + s.problem)) return;
    test_ok(array_length(dragonbones_get_warnings(d)) == 0, "warnings " + string(dragonbones_get_warnings(d)));
    test_ok(array_length(dragonbones_get_skins(d, "dragon")) == 3, "three skins");
    c = dragonbones_create(d, 0, 0);
    dragonbones_play(c, "look", 0, 0, 1);
    dragonbones_steer(c, "turn_x", 0.5);
    dragonbones_steer(c, "turn_y", 0.5);
    dragonbones_update(c, 0.01);
    x0 = dragonbones_bone_get_position(c, "pupil_r")[0] - dragonbones_bone_get_position(c, "pupil_l")[0];
    dragonbones_steer(c, "turn_x", 1);
    dragonbones_update(c, 0.01);
    x1 = dragonbones_bone_get_position(c, "pupil_r")[0] - dragonbones_bone_get_position(c, "pupil_l")[0];
    test_ok(x0 > 140 && x1 < x0 - 10, "its eyes come closer as it turns: " + string(x0) + ", " + string(x1));
    test_ok(dragonbones_hit_point(c, 0, -500) == "head", "its head is hit: " + dragonbones_hit_point(c, 0, -500));
    a = dragonbones_get_animations(d);
    for (i = 0; i < array_length(a); i++) {
        dragonbones_play(c, a[i], 0, 0.1);
        repeat (10) dragonbones_update(c, 1 / 30);
        for (k = 0; k < array_length(c.part.wm); k++) if (is_nan(c.part.wm[k])) worst++;
    }
    test_ok(worst == 0, "every number is one");
    dragonbones_play(c, "idle", 0, 0);
    t0 = get_timer();
    repeat (n) dragonbones_update(c, 1 / 60);
    var t1 = get_timer();
    surface_set_target(test_canvas(undefined));
    repeat (n) dragonbones_draw(c);
    surface_reset_target();
    test_log("     the dragon (47 bones, 5 grids, 1010 mesh points): " + string((t1 - t0) / n) + " microseconds to update, " + string((get_timer() - t1) / n) + " to draw");
    test_scene(s, demo_film, [150, 225, 410, 480, 580], "shot");
}

/// The flying dragon: three characters in one file, one of them inside another.
function test_flight(unused) {
    var s = global.demo.flight, d = s.data, c, t0, t1, n = 200, p, q;
    if (!test_ok(d != undefined, "the flight: " + s.problem)) return;
    test_ok(array_length(dragonbones_get_warnings(d)) == 0, "warnings " + string(dragonbones_get_warnings(d)));
    c = dragonbones_create(d, 0, 0, "flyer");
    test_ok(dragonbones_play_inside(c, "knight", "cheer", 0, 0), "the knight cheers before the first step: " + dragonbones_get_error());
    dragonbones_play(c, "glide", 0, 0);
    repeat (2) dragonbones_update(c, 0.1);
    p = c.part.shown[__dragonbones_find(c.part.arm.slot_index, "knight")];
    test_ok(p != undefined && p.states[0].anim.name == "cheer", "it plays what the game asked for");
    q = p.states[0];
    test_ok(dragonbones_play_inside(c, "knight", "cheer") && p.states[0] == q, "asking again changes nothing");
    test_ok(dragonbones_play_inside(c, "knight", "ride", 0, 0), "and then rides");
    dragonbones_update(c, 0.1);
    test_ok(array_last(p.states).anim.name == "ride", "it rides: " + array_last(p.states).anim.name);
    test_ok(!dragonbones_play_inside(c, "knight", "nothing") && !dragonbones_play_inside(c, "head", "ride") && !dragonbones_play_inside(c, "nothing", "ride"), "names that are not there");
    test_ok(!dragonbones_play_inside(undefined, "knight", "ride"), "no character");
    dragonbones_play(c, "fly", 0, 0);
    t0 = get_timer();
    repeat (n) dragonbones_update(c, 1 / 60);
    t1 = get_timer();
    surface_set_target(test_canvas(undefined));
    repeat (n) dragonbones_draw(c);
    surface_reset_target();
    test_log("     the flying dragon with its knight (58 bones, 583 mesh points): " + string((t1 - t0) / n) + " microseconds to update, " + string((get_timer() - t1) / n) + " to draw");
    test_scene(s, demo_film_flight, [70, 160, 300, 450, 550], "flight");
    test_ok(s.lit >= 4, "beacons lit: " + string(s.lit));
}

/// Pictures of a scene at a few moments of its film.
function test_scene(s, film, shots, name) {
    var f = 0, out, i, k;
    for (i = 0; i < array_length(shots); i++) {
        while (f < shots[i]) {
            film(s, f / 30, 1 / 30);
            f++;
        }
        out = surface_create(640, 360);
        surface_set_target(out);
        draw_clear(c_black);
        s.draw(640, 360, 1);
        surface_reset_target();
        var seen = {};
        for (k = 0; k < 60; k++) seen[$ test_colour(out, (k * 97) mod 640, (k * 53) mod 360)] = true;
        test_ok(struct_names_count(seen) > 8, name + " " + string(i) + " has " + string(struct_names_count(seen)) + " colours");
        test_save_surface(out, name + string(i));
        surface_free(out);
    }
}
