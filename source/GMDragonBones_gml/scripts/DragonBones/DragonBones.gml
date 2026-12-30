// GMDragonBones: plays 2D characters in the DragonBones format (JSON, 4.0 to 5.6), as DragonBones Pro and LoongBones export them.
// Not made or endorsed by the makers of DragonBones. The maths is a port of their MIT runtime: see LICENSE-THIRD-PARTY.txt.
//
//   data = dragonbones_load("hero_ske.json");       // once: hero_ske.json, hero_tex.json and hero_tex.png are included files
//   hero = dragonbones_create(data, x, y);          // for each character
//   dragonbones_play(hero, "walk");
//   dragonbones_update(hero);                       // Step
//   dragonbones_draw(hero);                         // Draw

// ---- loading ------------------------------------------------------------------------------------

/// Loads a file with its atlas and pictures. Returns the data, or undefined (see dragonbones_get_error). Without a second name the atlas is the file with _tex.json instead of _ske.json.
/// When the pictures are on several pages, pass a list of atlas files.
function dragonbones_load(json_file, atlas_file = undefined) {
    var g = __dragonbones_global(), json = __dragonbones_file(json_file), i, k, list = [], folders = [], t;
    if (json == undefined) return undefined;
    var data = __dragonbones_parse(json);
    if (data == undefined) {
        g.error = filename_name(json_file) + ": " + g.error;
        return undefined;
    }
    if (atlas_file == undefined) {
        t = string_replace(json_file, "_ske.json", "");
        if (t == json_file) t = filename_change_ext(json_file, "");
        atlas_file = [];
        if (file_exists(t + "_tex.json")) array_push(atlas_file, t + "_tex.json");
        k = 0;
        while (file_exists(t + "_tex_" + string(k) + ".json")) array_push(atlas_file, t + "_tex_" + string(k++) + ".json");
        if (array_length(atlas_file) == 0 && array_length(data.embedded) == 0) {
            g.error = "there is no file '" + t + "_tex.json'";
            return undefined;
        }
    }
    if (!is_array(atlas_file)) atlas_file = [atlas_file];
    for (i = 0; i < array_length(atlas_file); i++) {
        t = __dragonbones_file(atlas_file[i]);
        if (t == undefined) return undefined;
        array_push(list, t);
        array_push(folders, __dragonbones_folder(atlas_file[i]));
    }
    if (array_length(list) == 0) folders = __dragonbones_folder(json_file);
    return __dragonbones_with_atlas(data, list, folders);
}

/// Loads from text. `atlas` is the text of the atlas, or a list of them, or undefined when it is inside the file. `pages` is the folder of the pictures, one sprite, or a list with a sprite for each atlas.
function dragonbones_load_string(json, atlas, pages) {
    var data = __dragonbones_parse(json);
    if (data == undefined) return undefined;
    return __dragonbones_with_atlas(data, atlas == undefined ? [] : (is_array(atlas) ? atlas : [atlas]), pages);
}

/// Loads from buffers that hold the two JSON files. The buffers stay yours.
function dragonbones_load_buffer(json_buffer, atlas_buffer, pages) {
    if (!buffer_exists(json_buffer) || !buffer_exists(atlas_buffer)) {
        __dragonbones_global().error = "a buffer does not exist";
        return undefined;
    }
    return dragonbones_load_string(__dragonbones_buffer_text(json_buffer), __dragonbones_buffer_text(atlas_buffer), pages);
}

/// Whether the pictures have arrived. In a browser that takes a moment; elsewhere it is true at once. Drawing before that shows nothing.
function dragonbones_is_ready(data) {
    if (!__dragonbones_is_data(data)) return false;
    return data.textures_done || __dragonbones_textures(data);
}

/// Frees the data and the pictures it loaded (not sprites that you passed in). Its characters and clips can't be used after this.
function dragonbones_free(data) {
    if (!__dragonbones_is_data(data)) return;
    for (var i = 0; i < array_length(data.own); i++) if (sprite_exists(data.own[i])) sprite_delete(data.own[i]);
    data.own = [];
    data.freed = true;
}

/// Things in the file that were left out or are drawn in another way, as a list of sentences.
function dragonbones_get_warnings(data) {
    return __dragonbones_is_data(data) ? data.warnings : [];
}

/// Names of the armatures (characters) in the file.
function dragonbones_get_armatures(data) {
    return __dragonbones_is_data(data) ? __dragonbones_copy(data.armature_names) : [];
}

/// Names of the animations. Without an armature's name: of the first one.
function dragonbones_get_animations(data, armature = undefined) {
    var a = __dragonbones_armature(data, armature);
    return a == undefined ? [] : __dragonbones_copy(a.anim_names);
}

/// Names of the skins.
function dragonbones_get_skins(data, armature = undefined) {
    var a = __dragonbones_armature(data, armature);
    return a == undefined ? [] : __dragonbones_copy(a.skin_names);
}

/// Names of the bones, parents first.
function dragonbones_get_bones(data, armature = undefined) {
    var a = __dragonbones_armature(data, armature);
    return a == undefined ? [] : __dragonbones_copy(a.bone_names);
}

/// Names of the slots, in the order they are drawn at the start.
function dragonbones_get_slots(data, armature = undefined) {
    var a = __dragonbones_armature(data, armature);
    return a == undefined ? [] : __dragonbones_copy(a.slot_names);
}

/// Names of the displays that a slot can show, over all skins.
function dragonbones_get_displays(data, slot, armature = undefined) {
    var a = __dragonbones_armature(data, armature), out = [], i, k, s;
    if (a == undefined) return out;
    s = __dragonbones_find(a.slot_index, slot);
    if (s < 0) return out;
    for (i = 0; i < array_length(a.skins); i++) if (a.skins[i][s] != undefined) for (k = 0; k < array_length(a.skins[i][s]); k++) {
        var d = a.skins[i][s][k];
        if (d != undefined && !array_contains(out, d.name)) array_push(out, d.name);
    }
    return out;
}

/// Length of an animation in seconds, or -1.
function dragonbones_get_duration(data, animation, armature = undefined) {
    var a = __dragonbones_armature(data, armature), i = a == undefined ? -1 : __dragonbones_find(a.anim_index, animation);
    if (i < 0) return -1;
    var n = a.anims[i] == undefined ? __dragonbones_num(a.anim_raw[i], "duration", 0) / a.frame_rate * __dragonbones_num(a.anim_raw[i], "scale", 1) : a.anims[i].duration * a.anims[i].scale;
    return n;
}

/// The format version written in the file, such as "5.5".
function dragonbones_get_format(data) {
    return __dragonbones_is_data(data) ? data.version : "";
}

// ---- characters ---------------------------------------------------------------------------------

/// One character on screen. These fields are yours to change: x, y, xscale, yscale, angle, colour, alpha.
function DragonBonesCharacter(_data, _arm, _x, _y) constructor {
    data = _data;
    x = _x;
    y = _y;
    xscale = 1;
    yscale = 1;
    angle = 0;
    colour = c_white;
    alpha = 1;

    rate = 1;
    part = new DragonBonesPart(_arm, 0);
    held = false;
    skins = [];
    queues = [];
    notes = [];
    calls = {};
    pinned = [];
    tints = undefined;
    extras = undefined;
    room_ok = false;
    room_key = [0, 0, 0, 0, 0];
    room_m = [1, 0, 0, 1, 0, 0];
}

/// Makes a character. Any number can share the same data. Without an armature's name it is the first one in the file.
function dragonbones_create(data, xx, yy, armature = undefined, skin = undefined) {
    var a = __dragonbones_armature(data, armature);
    if (a == undefined) {
        if (!__dragonbones_is_data(data)) __dragonbones_global().error = "dragonbones_create needs loaded data";
        return undefined;
    }
    var ch = new DragonBonesCharacter(data, a, xx, yy);
    __dragonbones_wear(ch, ch.part, []);
    if (skin != undefined) dragonbones_set_skin(ch, skin);
    __dragonbones_room_matrix(ch);
    __dragonbones_step(ch, ch.part, 0, true);
    return ch;
}

/// Plays an animation on a track. Fades from what the track showed over `mix` seconds. `times` is how many rounds, 0 = for ever, -1 = as the file says. Asking again for the loop that is playing does nothing, unless `restart`.
/// Track 0 is the whole body; a higher track is laid over the lower ones and changes only what its animation moves.
function dragonbones_play(ch, animation, times = 0, mix = 0.15, track = 0, restart = false) {
    if (!__dragonbones_is_ch(ch)) return false;
    var now = __dragonbones_track(ch, track);
    ch.queues[track] = [];
    if (!restart && times <= 0 && now != undefined && now.anim.name == animation && now.fade <= 0 && now.leave < 0 && now.times == 0) return true;
    return __dragonbones_go(ch, animation, times, mix, track) != undefined;
}

/// Plays an animation one time over the others, then fades out and frees the track: a shot, a wave, a hit.
function dragonbones_play_once(ch, animation, track = 1, mix = 0.1) {
    if (!__dragonbones_is_ch(ch)) return false;
    ch.queues[track] = [];
    var st = __dragonbones_go(ch, animation, 1, mix, track);
    if (st == undefined) return false;
    st.leave = mix;
    return true;
}

/// Plays an animation of the character that a slot shows (an armature inside another: a rider, a weapon with moving parts). Asking again for the loop that is playing does nothing, unless `restart`.
function dragonbones_play_inside(ch, slot, animation, times = 0, mix = 0.15, restart = false) {
    if (!__dragonbones_is_ch(ch)) return false;
    var p = ch.part, s = __dragonbones_find(p.arm.slot_index, slot), k, st;
    if (s < 0) return __dragonbones_no(ch, "there is no slot '" + string(slot) + "'");
    if (p.has_kids && p.shown[s] == undefined) __dragonbones_show(ch, p, s);
    k = p.shown[s];
    if (k == undefined) return __dragonbones_no(ch, "slot '" + string(slot) + "' shows no armature");
    if (__dragonbones_find(k.arm.anim_index, animation) < 0) return __dragonbones_no(ch, "there is no animation '" + string(animation) + "' in slot '" + string(slot) + "'");
    if (!restart && times <= 0) for (var i = 0; i < array_length(k.states); i++) {
        st = k.states[i];
        if (st.parent == undefined && st.track == 0 && st.anim.name == animation && st.fade <= 0 && st.times == 0) return true;
    }
    return __dragonbones_start(k, animation, mix, times, 0, ch.held) != undefined;
}

/// Plays an animation after the one that is playing: when that ends (a loop: at the end of its round). Several wait in line.
function dragonbones_queue(ch, animation, times = 0, mix = 0.15, track = 0) {
    if (!__dragonbones_is_ch(ch)) return false;
    var st = __dragonbones_track(ch, track);
    if (st == undefined) return dragonbones_play(ch, animation, times, mix, track);
    if (__dragonbones_find(ch.part.arm.anim_index, animation) < 0) return __dragonbones_no(ch, "there is no animation '" + string(animation) + "'");
    if (track >= array_length(ch.queues) || !is_array(ch.queues[track])) ch.queues[track] = [];
    if (array_length(ch.queues[track]) == 0) st.heard = st.rounds;
    array_push(ch.queues[track], [animation, times, mix]);
    return true;
}

/// Stops a track, or every track when none is given. With `mix`, its influence fades out over that many seconds. The character keeps the pose it has when nothing else plays.
function dragonbones_stop(ch, track = undefined, mix = 0) {
    if (!__dragonbones_is_ch(ch)) return;
    var list = ch.part.states;
    for (var i = 0; i < array_length(list); i++) {
        var st = list[i];
        if (st.parent != undefined || (track != undefined && track != st.track)) continue;
        ch.queues[st.track] = [];
        __dragonbones_leave(ch.part, st, mix, false);
    }
}

/// Name of the animation on a track, or "".
function dragonbones_get_animation(ch, track = 0) {
    var st = __dragonbones_track(ch, track);
    return st == undefined ? "" : st.anim.name;
}

/// Seconds into the animation on a track (a loop starts again at 0).
function dragonbones_get_time(ch, track = 0) {
    var st = __dragonbones_track(ch, track);
    return st == undefined ? 0 : min(st.now, st.anim.duration) * st.anim.scale;
}

/// Jumps to a time in the animation, without firing the events on the way.
function dragonbones_set_time(ch, time, track = 0) {
    var st = __dragonbones_track(ch, track);
    if (st != undefined) __dragonbones_seek(ch, ch.part, st, max(0, time) / st.anim.scale);
}

/// Whether an animation that does not loop has reached its end (true as well when the track is empty).
function dragonbones_is_finished(ch, track = 0) {
    var st = __dragonbones_track(ch, track);
    return st == undefined || st.done > 0;
}

/// Speed of everything the character plays, 1 = as drawn. With a track: the speed of that track only, until it plays something else; there a negative speed plays backwards.
function dragonbones_set_speed(ch, factor, track = undefined) {
    if (!__dragonbones_is_ch(ch)) return;
    if (track == undefined) {
        ch.rate = max(0, factor);
        return;
    }
    var st = __dragonbones_track(ch, track);
    if (st == undefined) return;
    st.speed = factor / st.anim.scale;
    if (factor < 0 && st.time == 0) st.time = -0.000001;
}

/// How strongly a track counts, 0 to 1.
function dragonbones_set_weight(ch, track, amount) {
    var st = __dragonbones_track(ch, track);
    if (st != undefined) st.weight = clamp(amount, 0, 1);
}

/// For animations that blend several others by a value, as LoongBones makes them: sets that value.
function dragonbones_set_parameter(ch, value, track = 0) {
    var st = __dragonbones_track(ch, track);
    if (st != undefined) st.param = value;
}

/// Steers one of the animations that an animation is made of (a turn of the head, a blink, a mouth): 0 is its start and 1 its end. For one that blends others by a value, it is that value.
/// It counts whenever an animation that contains it plays, over what the file says. undefined gives it back.
function dragonbones_steer(ch, animation, value) {
    if (!__dragonbones_is_ch(ch)) return;
    if (__dragonbones_find(ch.part.arm.anim_index, animation) < 0) return __dragonbones_no(undefined, "there is no animation '" + string(animation) + "'");
    ch.part.steers ??= {};
    ch.part.steers[$ "k:" + animation] = value;
}

/// With true, animations stand still while they fade from one to the next, as in the official runtime. The normal way is that both go on moving, so a run begins without a pause.
function dragonbones_hold_fades(ch, hold) {
    if (__dragonbones_is_ch(ch)) ch.held = hold;
}

/// Calls func(character, info) when something happens. Kinds: "event" and "sound" (as marked in an animation), "start", "loop" (a round is over), "complete" (played all its rounds), "end" (left its track).
/// info has name, animation, track and armature; for events also time, bone, slot, ints, floats and strings. The pose is up to date when it runs. undefined removes it.
function dragonbones_on(ch, kind, func) {
    if (__dragonbones_is_ch(ch)) ch.calls[$ "k:" + kind] = func;
}

/// Moves a character on by `dt` seconds (the real time since the last step) and works out its pose.
/// With `pose` false the bones are not worked out, which is cheaper: for characters that nobody sees. Their events still come.
function dragonbones_update(ch, dt = delta_time / 1000000, pose = true) {
    if (!__dragonbones_is_ch(ch)) return;
    dt = max(0, dt) * ch.rate;
    if (array_length(ch.queues) > 0) __dragonbones_line(ch);
    __dragonbones_room_matrix(ch);
    __dragonbones_step(ch, ch.part, dt, pose);
    ch.room_ok = false;
    if (array_length(ch.pinned) > 0) __dragonbones_pin(ch);
    if (array_length(ch.notes) > 0) __dragonbones_tell(ch);
}

/// Forgets a character: lets go of what was attached to it. Its memory is freed when nothing refers to it any more.
function dragonbones_destroy(ch) {
    if (!is_struct(ch) || !is_instanceof(ch, DragonBonesCharacter)) return;
    ch.pinned = [];
    ch.extras = undefined;
    ch.calls = {};
    ch.part = undefined;
    ch.data = undefined;
}

// ---- skins, slots -------------------------------------------------------------------------------

/// Puts on a skin, or several at once as a list: the later ones win. Slots that none of them has come from the default skin.
function dragonbones_set_skin(ch, skin) {
    if (!__dragonbones_is_ch(ch)) return false;
    var list = is_array(skin) ? skin : [skin], ok = true;
    for (var i = 0; i < array_length(list); i++) if (__dragonbones_find(ch.part.arm.skin_index, list[i]) < 0) ok = __dragonbones_no(ch, "there is no skin '" + string(list[i]) + "'");
    __dragonbones_wear(ch, ch.part, list);
    return ok;
}

/// Shows a display in a slot whatever the animation says, until dragonbones_clear_display. `display` is its name, or its number; "" or -1 shows nothing.
function dragonbones_set_display(ch, slot, display) {
    var s = __dragonbones_slot_of(ch, slot), i, every;
    if (s < 0) return false;
    every = ch.part.table[s];
    if (is_string(display)) {
        i = -1;
        if (display != "") {
            for (var k = 0; k < (every == undefined ? 0 : array_length(every)); k++) if (i < 0 && every[k] != undefined && every[k].name == display) i = k;
            if (i < 0) return __dragonbones_no(ch, "the slot '" + slot + "' has no display '" + display + "'");
        }
    }
    else i = clamp(floor(display), -1, (every == undefined ? 0 : array_length(every)) - 1);
    ch.part.forced ??= array_create(ch.part.arm.slot_count, undefined);
    ch.part.forced[s] = i;
    ch.part.disp[s] = i;
    __dragonbones_show(ch, ch.part, s);
    return true;
}

/// Gives a slot back to the animations.
function dragonbones_clear_display(ch, slot) {
    var s = __dragonbones_slot_of(ch, slot);
    if (s < 0 || ch.part.forced == undefined || ch.part.forced[s] == undefined) return;
    ch.part.forced[s] = undefined;
    var i = ch.part.asked[s] == -2 ? ch.part.arm.slot_display[s] : ch.part.asked[s];
    ch.part.asked[s] = -2;
    __dragonbones_ask(ch.part, s, i);
}

/// Name of the display a slot shows now, or "".
function dragonbones_get_display(ch, slot) {
    var s = __dragonbones_slot_of(ch, slot), d = s < 0 ? undefined : __dragonbones_shown(ch.part, s);
    return d == undefined ? "" : d.name;
}

/// Tints a slot over what the animation does. White and 1 take the tint away.
function dragonbones_set_slot_colour(ch, slot, colour, alpha = 1) {
    var s = __dragonbones_slot_of(ch, slot);
    if (s < 0) return false;
    ch.tints ??= array_create(ch.part.arm.slot_count, undefined);
    ch.tints[s] = colour == c_white && alpha == 1 ? undefined : [colour_get_red(colour) / 255, colour_get_green(colour) / 255, colour_get_blue(colour) / 255, alpha];
    return true;
}

// ---- bones --------------------------------------------------------------------------------------

/// Where a bone is in the room: [x, y]. `along` and `side` are a point in the bone's own space, in the units of the drawing.
function dragonbones_bone_get_position(ch, bone, along = 0, side = 0) {
    var b = __dragonbones_bone_of(ch, bone) * 6;
    if (b < 0) return [0, 0];
    var m = __dragonbones_room(ch);
    return [m[b] * along + m[b + 2] * side + m[b + 4], m[b + 1] * along + m[b + 3] * side + m[b + 5]];
}

/// Direction of a bone in the room, in GameMaker's degrees (0 right, 90 up).
function dragonbones_bone_get_angle(ch, bone) {
    var b = __dragonbones_bone_of(ch, bone) * 6;
    if (b < 0) return 0;
    var m = __dragonbones_room(ch);
    return point_direction(0, 0, m[b], m[b + 1]);
}

/// Size of a bone in the room: [along it, across it]. The second is negative when it is mirrored.
function dragonbones_bone_get_scale(ch, bone) {
    var b = __dragonbones_bone_of(ch, bone) * 6;
    if (b < 0) return [1, 1];
    var m = __dragonbones_room(ch), mirrored = m[b] * m[b + 3] - m[b + 1] * m[b + 2] < 0;
    return [point_distance(0, 0, m[b], m[b + 1]), point_distance(0, 0, m[b + 2], m[b + 3]) * (mirrored ? -1 : 1)];
}

/// Holds a bone at a place in the room. It works from the next update, before IK, so a foot or hand target pulls its limb along. `mix` 0 to 1 mixes with the animation.
function dragonbones_bone_set_position(ch, bone, xx, yy, mix = 1) {
    var m = __dragonbones_move(ch, bone);
    if (m == undefined) return false;
    m.place = [xx, yy, mix];
    return true;
}

/// Turns a bone to a direction in the room.
function dragonbones_bone_set_angle(ch, bone, direction, mix = 1) {
    var m = __dragonbones_move(ch, bone);
    if (m == undefined) return false;
    m.direction = [direction, mix];
    m.look = undefined;
    return true;
}

/// Points a bone at a place in the room. `offset` is added in degrees, for a bone that does not point where it looks.
function dragonbones_bone_look_at(ch, bone, xx, yy, mix = 1, offset = 0) {
    var m = __dragonbones_move(ch, bone);
    if (m == undefined) return false;
    m.look = [xx, yy, mix, offset];
    m.direction = undefined;
    return true;
}

/// Adds to what the animation does: degrees counter-clockwise (as drawn), and factors for the size.
function dragonbones_bone_adjust(ch, bone, degrees, xscale = 1, yscale = 1) {
    var m = __dragonbones_move(ch, bone);
    if (m == undefined) return false;
    m.adjust = [degrees, xscale, yscale];
    return true;
}

/// Gives a bone back to the animations. Without a bone: all of them.
function dragonbones_bone_release(ch, bone = undefined) {
    if (!__dragonbones_is_ch(ch)) return;
    if (bone == undefined) {
        ch.part.moves = undefined;
        return;
    }
    var b = __dragonbones_bone_of(ch, bone);
    if (b >= 0 && ch.part.moves != undefined) ch.part.moves[b] = undefined;
}

/// Keeps an instance on a bone: after each update its x and y are set, and its image_angle when `turn` is true.
function dragonbones_attach_instance(ch, bone, instance, along = 0, side = 0, turn = true) {
    var b = __dragonbones_bone_of(ch, bone);
    if (b < 0) return false;
    dragonbones_detach_instance(ch, instance);
    array_push(ch.pinned, { bone: b, who: instance, along: along, side: side, turn: turn });
    __dragonbones_pin(ch);
    return true;
}

/// Lets an attached instance go. A destroyed instance is let go by itself.
function dragonbones_detach_instance(ch, instance) {
    if (!__dragonbones_is_ch(ch)) return;
    for (var i = array_length(ch.pinned) - 1; i >= 0; i--) if (ch.pinned[i].who == instance) array_delete(ch.pinned, i, 1);
}

/// Draws a sprite with the character, right after a slot, in the place of that slot's bone. Returns a struct whose fields you can change: sprite, image, x, y, xscale, yscale, angle, colour, alpha.
function dragonbones_attach_sprite(ch, slot, sprite, image = 0, xx = 0, yy = 0, xscale = 1, yscale = 1, angle = 0) {
    var s = __dragonbones_slot_of(ch, slot);
    if (s < 0 || !sprite_exists(sprite)) return undefined;
    ch.extras ??= array_create(ch.part.arm.slot_count, undefined);
    ch.extras[s] ??= [];
    var e = { sprite: sprite, image: image, x: xx, y: yy, xscale: xscale, yscale: yscale, angle: angle, colour: c_white, alpha: 1 };
    array_push(ch.extras[s], e);
    return e;
}

/// Takes an attached sprite away again: pass what dragonbones_attach_sprite returned.
function dragonbones_detach_sprite(ch, attached) {
    if (!__dragonbones_is_ch(ch) || ch.extras == undefined) return;
    for (var i = 0; i < array_length(ch.extras); i++) if (ch.extras[i] != undefined) {
        for (var k = array_length(ch.extras[i]) - 1; k >= 0; k--) if (ch.extras[i][k] == attached) array_delete(ch.extras[i], k, 1);
        if (array_length(ch.extras[i]) == 0) ch.extras[i] = undefined;
    }
}

// ---- shapes -------------------------------------------------------------------------------------

/// Name of the hit area at a place in the room, or "". With `slot`, only that slot's area counts.
function dragonbones_hit_point(ch, xx, yy, slot = undefined) {
    return __dragonbones_hit(ch, slot, function(p, a) { return __dragonbones_inside(p, a[0], a[1]); }, [xx, yy]);
}

/// Name of the hit area that a line from (x1, y1) to (x2, y2) touches, or "": for fast shots.
function dragonbones_hit_line(ch, x1, y1, x2, y2, slot = undefined) {
    return __dragonbones_hit(ch, slot, function(p, a) {
        var n = array_length(p);
        if (__dragonbones_inside(p, a[0], a[1])) return true;
        for (var i = 0; i < n; i += 2) {
            var k = (i + 2) mod n;
            if (__dragonbones_lines_cross(a[0], a[1], a[2], a[3], p[i], p[i + 1], p[k], p[k + 1])) return true;
        }
        return false;
    }, [x1, y1, x2, y2]);
}

/// Name of the hit area that a circle touches, or "".
function dragonbones_hit_circle(ch, xx, yy, radius, slot = undefined) {
    return __dragonbones_hit(ch, slot, function(p, a) {
        var n = array_length(p);
        if (__dragonbones_inside(p, a[0], a[1])) return true;
        for (var i = 0; i < n; i += 2) {
            var k = (i + 2) mod n, dx = p[k] - p[i], dy = p[k + 1] - p[i + 1], d = dx * dx + dy * dy;
            var t = d > 0 ? clamp(((a[0] - p[i]) * dx + (a[1] - p[i + 1]) * dy) / d, 0, 1) : 0;
            if (point_distance(a[0], a[1], p[i] + dx * t, p[i + 1] + dy * t) <= a[2]) return true;
        }
        return false;
    }, [xx, yy, radius]);
}

/// Corners of the hit area or path that a slot shows, in the room: [x, y, x, y, ...], or undefined.
function dragonbones_get_shape(ch, slot) {
    var s = __dragonbones_slot_of(ch, slot);
    if (s < 0) return undefined;
    var d = __dragonbones_shown(ch.part, s), out = [];
    if (d == undefined || (d.kind != __DBO_BOX && d.kind != __DBO_PATH)) return undefined;
    __dragonbones_vertices(ch.part, s, d, out, __dragonbones_room(ch), ch.room_m);
    return out;
}

/// Whether the drawing in a slot covers a place in the room (the shape of its mesh or the rectangle of its picture, not its pixels). In a slot that shows an armature: whether any of its drawings do.
function dragonbones_point_in_slot(ch, slot, xx, yy) {
    var s = __dragonbones_slot_of(ch, slot);
    if (s < 0) return false;
    if (!ch.data.textures_done) __dragonbones_textures(ch.data);
    __dragonbones_room(ch);
    return __dragonbones_covers(ch.part, s, xx, yy, ch.room_m);
}

/// Name of the topmost slot whose drawing covers a place in the room, or "".
function dragonbones_slot_at(ch, xx, yy) {
    if (!__dragonbones_is_ch(ch)) return "";
    if (!ch.data.textures_done) __dragonbones_textures(ch.data);
    __dragonbones_room(ch);
    var p = ch.part;
    for (var i = array_length(p.order) - 1; i >= 0; i--) if (__dragonbones_covers(p, p.order[i], xx, yy, ch.room_m)) return p.arm.slot_names[p.order[i]];
    return "";
}

/// The rectangle around everything that is drawn: { left, top, right, bottom }, or undefined when nothing is.
function dragonbones_get_bounds(ch) {
    if (!__dragonbones_is_ch(ch)) return undefined;
    if (!ch.data.textures_done) __dragonbones_textures(ch.data);
    __dragonbones_room(ch);
    var b = [infinity, infinity, -infinity, -infinity];
    __dragonbones_grow(ch.part, b, ch.room_m);
    return is_infinity(b[0]) ? undefined : { left: b[0], top: b[1], right: b[2], bottom: b[3] };
}

// ---- private: files and pictures ------------------------------------------------------------------

function __dragonbones_is_data(data) {
    return is_struct(data) && is_instanceof(data, DragonBonesData) && !data.freed;
}

function __dragonbones_is_ch(ch) {
    return is_struct(ch) && is_instanceof(ch, DragonBonesCharacter) && ch.data != undefined && !ch.data.freed;
}

/// An armature by name; the first one without a name.
function __dragonbones_armature(data, name) {
    if (!__dragonbones_is_data(data)) return undefined;
    if (name == undefined) return data.armatures[0];
    var i = __dragonbones_find(data.armature_index, name);
    if (i >= 0) return data.armatures[i];
    __dragonbones_global().error = "there is no armature '" + string(name) + "'";
    return undefined;
}

function __dragonbones_folder(file) {
    return string_copy(file, 1, max(string_last_pos("/", file), string_last_pos("\\", file)));
}

function __dragonbones_copy(a) {
    var out = [];
    array_copy(out, 0, a, 0, array_length(a));
    return out;
}

function __dragonbones_no(ch, text) {
    __dragonbones_global().error = text;
    return false;
}

function __dragonbones_buffer_text(b) {
    var size = buffer_get_size(b), keep = buffer_tell(b), start = 0;
    if (size >= 3 && buffer_peek(b, 0, buffer_u8) == 239 && buffer_peek(b, 1, buffer_u8) == 187 && buffer_peek(b, 2, buffer_u8) == 191) start = 3;
    // A copy with room for the closing zero, so the text can't run on past the end.
    var c = buffer_create(size - start + 1, buffer_fixed, 1);
    buffer_seek(c, buffer_seek_start, 0);
    if (size > start) buffer_copy(b, start, size - start, c, 0);
    buffer_poke(c, size - start, buffer_u8, 0);
    buffer_seek(c, buffer_seek_start, 0);
    var t = buffer_read(c, buffer_string);
    buffer_delete(c);
    buffer_seek(b, buffer_seek_start, keep);
    return t;
}

function __dragonbones_file(file) {
    var g = __dragonbones_global();
    g.error = "";
    if (!is_string(file) || !file_exists(file)) {
        g.error = "there is no file '" + string(file) + "'";
        return undefined;
    }
    var b = buffer_load(file);
    if (b < 0) {
        g.error = "the file '" + file + "' can't be read";
        return undefined;
    }
    var t = __dragonbones_buffer_text(b);
    buffer_delete(b);
    return t;
}

/// In browsers json_parse hides fields with the name of a built-in variable (speed, layer, depth...). This stores them again.
function __dragonbones_repair(v) {
    var i, n;
    if (is_array(v)) {
        n = array_length(v);
        if (n > 0 && is_numeric(v[0])) return;
        for (i = 0; i < n; i++) if (!is_numeric(v[i])) __dragonbones_repair(v[i]);
        return;
    }
    if (!is_struct(v)) return;
    var names = struct_get_names(v);
    n = array_length(names);
    for (i = 0; i < n; i++) {
        var f = v[$ names[i]];
        if (f == undefined) {
            var search = { wanted: names[i], found: undefined };
            struct_foreach(v, method(search, function(_n, _v) { if (_n == wanted) found = _v; }));
            f = search.found;
            if (f != undefined) {
                struct_remove(v, names[i]);
                v[$ names[i]] = f;
            }
        }
        if (!is_numeric(f)) __dragonbones_repair(f);
    }
}

function __dragonbones_parse(json) {
    var g = __dragonbones_global(), root = undefined, sk = undefined;
    g.error = "";
    g.warnings = [];
    if (!is_string(json) || string_length(json) < 2) {
        g.error = "the file is empty";
        return undefined;
    }
    try {
        root = json_parse(json);
    }
    catch (e) {
        g.error = "not valid JSON (damaged or cut off?)";
        return undefined;
    }
    if (!is_struct(root)) {
        g.error = "not a DragonBones JSON file";
        return undefined;
    }
    try {
        if (os_browser != browser_not_a_browser) __dragonbones_repair(root);
        sk = __dragonbones_read(root);
    }
    catch (e) {
        g.error = is_struct(e) && struct_exists(e, "dragonbones") ? e.message : "damaged data: " + (is_struct(e) ? string(e.message) : string(e));
        return undefined;
    }
    return sk;
}

function __dragonbones_add_sprite(sk, file) {
    var s = sprite_add(file, 1, false, false, 0, 0);
    if (s >= 0) array_push(sk.own, s);
    return s;
}

/// Reads the atlases and connects their pictures.
function __dragonbones_with_atlas(data, list, pages) {
    var g = __dragonbones_global(), i, k, o, r, page, every, name, scale;
    try {
        if (array_length(list) == 0) list = data.embedded;
        if (array_length(list) == 0) __dragonbones_fail("there is no atlas");
        for (i = 0; i < array_length(list); i++) {
            o = list[i];
            if (is_string(o)) {
                try { o = json_parse(o); } catch (e) { __dragonbones_fail("the atlas is not valid JSON"); }
                if (os_browser != browser_not_a_browser) __dragonbones_repair(o);
            }
            every = __dragonbones_get(o, "SubTexture", undefined);
            if (!is_array(every)) __dragonbones_fail("not an atlas file (_tex.json)");
            scale = __dragonbones_num(o, "scale", 1);
            page = { sprite: -1, width: __dragonbones_num(o, "width", 0), height: __dragonbones_num(o, "height", 0), scale: scale > 0 ? 1 / scale : 1, pma: false, filter: undefined, uvs: undefined, texture: -1 };
            name = __dragonbones_text(o, "imagePath", "");
            if (is_string(pages) || (is_array(pages) && i < array_length(pages) && is_string(pages[i]))) {
                r = (is_string(pages) ? pages : pages[i]) + name;
                if (!file_exists(r)) __dragonbones_fail("there is no picture '" + r + "'");
                page.sprite = __dragonbones_add_sprite(data, r);
            }
            else page.sprite = is_array(pages) ? (i < array_length(pages) ? pages[i] : -1) : pages;
            if (is_undefined(page.sprite) || !sprite_exists(page.sprite)) __dragonbones_fail("there is no picture for atlas " + string(i + 1) + " ('" + name + "')");
            array_push(data.pages, page);
            for (k = 0; k < array_length(every); k++) {
                r = every[k];
                name = __dragonbones_text(r, "name", "");
                if (data.images[$ "k:" + name] != undefined) continue;
                data.images[$ "k:" + name] = { page: i, x: __dragonbones_num(r, "x", 0), y: __dragonbones_num(r, "y", 0), w: __dragonbones_num(r, "width", 0), h: __dragonbones_num(r, "height", 0), turned: __dragonbones_bool(r, "rotated", false),
                    fx: __dragonbones_num(r, "frameX", 0), fy: __dragonbones_num(r, "frameY", 0), fw: __dragonbones_num(r, "frameWidth", -1), fh: __dragonbones_num(r, "frameHeight", -1) };
            }
        }
    }
    catch (e) {
        g.error = is_struct(e) ? string(e.message) : string(e);
        dragonbones_free(data);
        return undefined;
    }
    data.warnings = g.warnings;
    return data;
}

/// Once the pages are there: works out the texture positions of every display. False while they are still loading.
function __dragonbones_textures(data) {
    var i, k, p, d, names = {}, e;
    for (i = 0; i < array_length(data.pages); i++) {
        p = data.pages[i];
        if (!sprite_exists(p.sprite)) return false;
        if (sprite_get_width(p.sprite) < 1 || sprite_get_height(p.sprite) < 1) return false;
        if (os_browser != browser_not_a_browser && p.width > 1 && array_contains(data.own, p.sprite) && sprite_get_width(p.sprite) != p.width) return false;
    }
    for (i = 0; i < array_length(data.pages); i++) {
        p = data.pages[i];
        p.texture = sprite_get_texture(p.sprite, 0);
        if (p.width <= 0) p.width = sprite_get_width(p.sprite);
        if (p.height <= 0) p.height = sprite_get_height(p.sprite);
        // Where the page is on its texture: a sprite of the project may lie on a texture page, with its empty edges cut off.
        var u = sprite_get_uvs(p.sprite, 0), sw = sprite_get_width(p.sprite), sh = sprite_get_height(p.sprite);
        var kx = (u[2] - u[0]) / max(0.000001, u[6]), ky = (u[3] - u[1]) / max(0.000001, u[7]);
        p.uvs = [u[0] - u[4] / sw * kx, u[1] - u[5] / sh * ky, kx, ky];
    }
    for (i = 0; i < array_length(data.displays); i++) {
        d = data.displays[i];
        e = data.images[$ "k:" + d.path];
        if (e == undefined) {
            if (names[$ "k:" + d.path] == undefined) array_push(data.warnings, "the picture '" + d.path + "' is not in the atlas, so it is not shown");
            names[$ "k:" + d.path] = true;
            continue;
        }
        __dragonbones_dress(data, d, e);
    }
    data.textures_done = true;
    return true;
}

/// Texture positions of one display, and the corners of a picture.
function __dragonbones_dress(data, d, e) {
    var p = data.pages[e.page], uv, i, xx, yy, w = e.turned ? e.h : e.w, h = e.turned ? e.w : e.h, out = [];
    d.page = e.page;
    if (d.kind == __DBO_IMAGE) {
        uv = [0, 0, 1, 0, 1, 1, 0, 1];
        var k = p.scale, px = (d.px * (e.fw > 0 ? e.fw : w) + (e.fw > 0 ? e.fx : 0)) * k, py = (d.py * (e.fw > 0 ? e.fh : h) + (e.fw > 0 ? e.fy : 0)) * k, l = -px, t = -py, r = l + w * k, b = t + h * k, c = [l, t, r, t, r, b, l, b];
        d.corners = c;
        d.quad = [];
        for (i = 0; i < 8; i += 2) array_push(d.quad, d.m[0] * c[i] + d.m[2] * c[i + 1] + d.m[4], d.m[1] * c[i] + d.m[3] * c[i + 1] + d.m[5]);
    }
    else {
        if (d.geo == undefined) return;
        uv = d.geo.uv;
    }
    for (i = 0; i + 1 < array_length(uv); i += 2) {
        // It stays inside its picture, so neighbours on the page never show.
        xx = clamp(uv[i], 0, 1);
        yy = clamp(uv[i + 1], 0, 1);
        if (e.turned) {
            var q = xx;
            xx = 1 - yy;
            yy = q;
        }
        array_push(out, p.uvs[0] + (e.x + xx * e.w) / p.width * p.uvs[2], p.uvs[1] + (e.y + yy * e.h) / p.height * p.uvs[3]);
    }
    d.uvs = out;
}

// ---- private: playing -----------------------------------------------------------------------------

function __dragonbones_bone_of(ch, bone) {
    if (!__dragonbones_is_ch(ch)) return -1;
    var b = __dragonbones_find(ch.part.arm.bone_index, bone);
    if (b < 0) __dragonbones_no(ch, "there is no bone '" + string(bone) + "'");
    return b;
}

function __dragonbones_slot_of(ch, slot) {
    if (!__dragonbones_is_ch(ch)) return -1;
    var s = __dragonbones_find(ch.part.arm.slot_index, slot);
    if (s < 0) __dragonbones_no(ch, "there is no slot '" + string(slot) + "'");
    return s;
}

/// The animation that a track plays now (not one that is fading out).
function __dragonbones_track(ch, track) {
    if (!__dragonbones_is_ch(ch)) return undefined;
    var list = ch.part.states;
    for (var i = array_length(list) - 1; i >= 0; i--) if (list[i].track == track && list[i].parent == undefined && list[i].fade <= 0) return list[i];
    return undefined;
}

function __dragonbones_go(ch, animation, times, mix, track) {
    if (__dragonbones_find(ch.part.arm.anim_index, animation) < 0) {
        __dragonbones_no(ch, "there is no animation '" + string(animation) + "'");
        return undefined;
    }
    var st = __dragonbones_start(ch.part, animation, mix, times, track, ch.held);
    if (st != undefined && track != 0 && mix > 0 && st.fade_total == 0) {
        // Nothing else plays: on a higher track it still comes in softly.
        st.fade_total = mix;
        st.progress = 0;
    }
    return st;
}

/// Starts what waits in line.
function __dragonbones_line(ch) {
    for (var t = 0; t < array_length(ch.queues); t++) {
        var q = ch.queues[t];
        if (!is_array(q) || array_length(q) == 0) continue;
        var st = __dragonbones_track(ch, t);
        if (st != undefined && st.done <= 0 && st.rounds <= st.heard) continue;
        var next = q[0];
        array_delete(q, 0, 1);
        st = __dragonbones_go(ch, next[0], next[1], next[2], t);
        if (st != undefined) st.heard = 0;
    }
}

/// The display that a slot shows, or undefined.
function __dragonbones_shown(p, s) {
    var i = p.disp[s];
    return i < 0 || p.table[s] == undefined || i >= array_length(p.table[s]) ? undefined : p.table[s][i];
}

/// Puts skins on a part.
function __dragonbones_wear(ch, p, names) {
    var arm = p.arm, i, k, s, from;
    ch.skins = names;
    for (s = 0; s < arm.slot_count; s++) {
        from = arm.default_skin < 0 ? undefined : arm.skins[arm.default_skin][s];
        for (i = 0; i < array_length(names); i++) {
            k = __dragonbones_find(arm.skin_index, names[i]);
            if (k >= 0 && arm.skins[k][s] != undefined) from = arm.skins[k][s];
        }
        // A place that a skin leaves empty shows what the default skin has there.
        var plain = arm.default_skin < 0 ? undefined : arm.skins[arm.default_skin][s];
        if (from != undefined && plain != undefined && from != plain) for (i = 0; i < min(array_length(from), array_length(plain)); i++) from[@ i] ??= plain[i];
        if (p.table[s] == from && from != undefined) continue;
        p.table[s] = from;
        p.kids[s] = undefined;
        p.shown[s] = undefined;
        p.def[s] = undefined;
        i = p.asked[s] == -2 ? arm.slot_display[s] : p.asked[s];
        p.asked[s] = -2;
        __dragonbones_ask(p, s, i);
        if (from != undefined) for (i = 0; i < array_length(from); i++) if (from[i] != undefined && from[i].kind == __DBO_CHILD) p.has_kids = true;
    }
    for (i = 0; i < array_length(p.states); i++) p.states[i].map = undefined;
}

/// Notices when a slot begins or stops showing an armature.
function __dragonbones_show(ch, p, s) {
    var d = __dragonbones_shown(p, s), k = undefined, i, a;
    if (d != undefined && d.kind == __DBO_CHILD && p.depth_in < 8) {
        p.kids[s] ??= array_create(array_length(p.table[s]), undefined);
        k = p.kids[s][p.disp[s]];
        if (k == undefined) {
            i = __dragonbones_find(ch.data.armature_index, d.path);
            if (i < 0) __dragonbones_no(ch, "there is no armature '" + d.path + "'");
            else {
                k = new DragonBonesPart(ch.data.armatures[i], p.depth_in + 1);
                var keep = ch.skins;
                __dragonbones_wear(ch, k, []);
                ch.skins = keep;
                p.kids[s][@ p.disp[s]] = k;
            }
        }
    }
    if (k == p.shown[s]) return;
    if (p.shown[s] != undefined) p.shown[s].states = [];
    p.shown[s] = k;
    if (k == undefined) return;
    k.fresh = true;
    if (array_length(d.actions) > 0) {
        for (i = array_length(d.actions) - 1; i >= 0; i--) if (d.actions[i].type == 0) {
            a = d.actions[i];
            array_insert(p.actions, 0, { type: 0, name: a.name, bone: -1, slot: s });
        }
    }
    else if (k.arm.default_anim != "") __dragonbones_start(k, k.arm.default_anim, 0, -1, 0, false);
}

/// Moves a part on, with everything that its slots show.
function __dragonbones_step(ch, p, dt, pose) {
    var i, s, k, n = p.arm.slot_count, a, d;
    __dragonbones_advance(ch, p, dt);
    if (p.forced != undefined) for (s = 0; s < n; s++) if (p.forced[s] != undefined) p.disp[s] = p.forced[s];
    if (pose) __dragonbones_solve(ch, p);
    if (p.has_kids) for (s = 0; s < n; s++) __dragonbones_show(ch, p, s);
    if (array_length(p.actions) > 0) {
        var list = p.actions;
        p.actions = [];
        for (i = 0; i < array_length(list); i++) {
            a = list[i];
            if (a.slot >= 0 || a.bone >= 0) {
                for (s = 0; s < n; s++) if ((a.slot >= 0 ? s == a.slot : p.arm.slot_bone[s] == a.bone) && p.shown[s] != undefined) __dragonbones_start(p.shown[s], a.name, -1, -1, 0, ch.held);
            }
            else __dragonbones_start(p, a.name, -1, -1, 0, ch.held);
        }
    }
    if (p.has_kids) for (s = 0; s < n; s++) {
        k = p.shown[s];
        if (k == undefined) continue;
        __dragonbones_step(ch, k, k.fresh ? 0 : dt, pose);
        k.fresh = false;
    }
}

/// Runs the callbacks for what was noted.
function __dragonbones_tell(ch) {
    var list = ch.notes;
    ch.notes = [];
    for (var i = 0; i < array_length(list); i++) {
        var f = ch.calls[$ "k:" + list[i][0]];
        if (f != undefined) f(ch, list[i][1]);
        if (ch.data == undefined) return;   // destroyed by the callback
    }
}

function __dragonbones_move(ch, bone) {
    var b = __dragonbones_bone_of(ch, bone);
    if (b < 0) return undefined;
    ch.part.moves ??= array_create(ch.part.arm.bone_count, undefined);
    ch.part.moves[b] ??= { place: undefined, direction: undefined, look: undefined, adjust: undefined };
    return ch.part.moves[b];
}

function __dragonbones_pin(ch) {
    var m = __dragonbones_room(ch), i, p, w;
    for (i = array_length(ch.pinned) - 1; i >= 0; i--) {
        p = ch.pinned[i];
        if (!instance_exists(p.who)) {
            array_delete(ch.pinned, i, 1);
            continue;
        }
        w = p.bone * 6;
        p.who.x = m[w] * p.along + m[w + 2] * p.side + m[w + 4];
        p.who.y = m[w + 1] * p.along + m[w + 3] * p.side + m[w + 5];
        if (p.turn) p.who.image_angle = point_direction(0, 0, m[w], m[w + 1]);
    }
}

// ---- private: the room ------------------------------------------------------------------------------

/// Works out the matrix from the armature to the room, when the character has moved. True when it has not.
function __dragonbones_room_matrix(ch) {
    var k = ch.room_key, c, s;
    if (k[0] == ch.x && k[1] == ch.y && k[2] == ch.xscale && k[3] == ch.yscale && k[4] == ch.angle) return true;
    ch.room_key = [ch.x, ch.y, ch.xscale, ch.yscale, ch.angle];
    c = cos(ch.angle * __DBO_RAD);
    s = sin(ch.angle * __DBO_RAD);
    ch.room_m = [c * ch.xscale, -s * ch.xscale, s * ch.yscale, c * ch.yscale, ch.x, ch.y];
    return false;
}

/// The bones in the room.
function __dragonbones_room(ch) {
    if (__dragonbones_room_matrix(ch) && ch.room_ok) return ch.part.rm;
    __dragonbones_room_part(ch.part, ch.room_m);
    ch.room_ok = true;
    return ch.part.rm;
}

function __dragonbones_room_part(p, r) {
    var a = r[0], b = r[1], c = r[2], d = r[3], xx = r[4], yy = r[5], wm = p.wm, rm = p.rm, n = p.arm.bone_count * 6, i, px, py;
    for (i = 0; i < n; i += 6) {
        px = wm[i];
        py = wm[i + 1];
        rm[@ i] = a * px + c * py;
        rm[@ i + 1] = b * px + d * py;
        px = wm[i + 2];
        py = wm[i + 3];
        rm[@ i + 2] = a * px + c * py;
        rm[@ i + 3] = b * px + d * py;
        px = wm[i + 4];
        py = wm[i + 5];
        rm[@ i + 4] = a * px + c * py + xx;
        rm[@ i + 5] = b * px + d * py + yy;
    }
}

/// Whether what a slot shows covers a place.
function __dragonbones_covers(p, s, xx, yy, r) {
    var d = __dragonbones_shown(p, s), v = [], i, t, a, b, c, m;
    if (d == undefined || d.kind == __DBO_BOX || d.kind == __DBO_PATH) return false;
    if (d.kind == __DBO_CHILD) {
        if (p.shown[s] == undefined) return false;
        m = __dragonbones_slot_matrix(p, s, d, p.rm, r);
        __dragonbones_room_part(p.shown[s], m);
        for (i = 0; i < p.shown[s].arm.slot_count; i++) if (__dragonbones_covers(p.shown[s], i, xx, yy, m)) return true;
        return false;
    }
    if (d.uvs == undefined) return false;
    __dragonbones_vertices(p, s, d, v, p.rm, r);
    t = d.geo == undefined ? [0, 1, 2, 0, 2, 3] : d.geo.tris;
    for (i = 0; i < array_length(t); i += 3) {
        a = t[i] * 2;
        b = t[i + 1] * 2;
        c = t[i + 2] * 2;
        if (point_in_triangle(xx, yy, v[a], v[a + 1], v[b], v[b + 1], v[c], v[c + 1])) return true;
    }
    return false;
}

/// Makes a rectangle [left, top, right, bottom] big enough for everything that a part draws.
function __dragonbones_grow(p, b, r) {
    var s, d, v, k, m;
    for (s = 0; s < p.arm.slot_count; s++) {
        d = __dragonbones_shown(p, s);
        if (d == undefined || d.kind == __DBO_BOX || d.kind == __DBO_PATH) continue;
        if (d.kind == __DBO_CHILD) {
            if (p.shown[s] == undefined) continue;
            m = __dragonbones_slot_matrix(p, s, d, p.rm, r);
            __dragonbones_room_part(p.shown[s], m);
            __dragonbones_grow(p.shown[s], b, m);
            continue;
        }
        if (d.uvs == undefined) continue;
        v = [];
        __dragonbones_vertices(p, s, d, v, p.rm, r);
        for (k = 0; k < array_length(v); k += 2) {
            b[@ 0] = min(b[0], v[k]);
            b[@ 1] = min(b[1], v[k + 1]);
            b[@ 2] = max(b[2], v[k]);
            b[@ 3] = max(b[3], v[k + 1]);
        }
    }
}

/// The topmost hit area that passes a test, or "".
function __dragonbones_hit(ch, slot, test, args) {
    if (!__dragonbones_is_ch(ch)) return "";
    var only = -1;
    if (slot != undefined) {
        only = __dragonbones_slot_of(ch, slot);
        if (only < 0) return "";
    }
    __dragonbones_room(ch);
    return __dragonbones_hit_part(ch.part, only, test, args, ch.room_m);
}

function __dragonbones_hit_part(p, only, test, args, r) {
    var i, s, d, v, m, name;
    for (i = array_length(p.order) - 1; i >= 0; i--) {
        s = p.order[i];
        if (only >= 0 && s != only) continue;
        d = __dragonbones_shown(p, s);
        if (d == undefined) continue;
        if (d.kind == __DBO_CHILD && p.shown[s] != undefined) {
            m = __dragonbones_slot_matrix(p, s, d, p.rm, r);
            __dragonbones_room_part(p.shown[s], m);
            name = __dragonbones_hit_part(p.shown[s], -1, test, args, m);
            if (name != "") return name;
            continue;
        }
        if (d.kind != __DBO_BOX || d.count < 3) continue;
        v = [];
        __dragonbones_vertices(p, s, d, v, p.rm, r);
        if (test(v, args)) return d.name;
    }
    return "";
}

function __dragonbones_inside(p, xx, yy) {
    var n = array_length(p), inside = false, i, j = n - 2;
    for (i = 0; i < n; i += 2) {
        if ((p[i + 1] > yy) != (p[j + 1] > yy) && xx < (p[j] - p[i]) * (yy - p[i + 1]) / (p[j + 1] - p[i + 1]) + p[i]) inside = !inside;
        j = i;
    }
    return inside;
}

function __dragonbones_lines_cross(ax, ay, bx, by, cx, cy, dx, dy) {
    var d1 = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax), d2 = (bx - ax) * (dy - ay) - (by - ay) * (dx - ax);
    var d3 = (dx - cx) * (ay - cy) - (dy - cy) * (ax - cx), d4 = (dx - cx) * (by - cy) - (dy - cy) * (bx - cx);
    return d1 * d2 <= 0 && d3 * d4 <= 0 && !(d1 == 0 && d2 == 0);
}
