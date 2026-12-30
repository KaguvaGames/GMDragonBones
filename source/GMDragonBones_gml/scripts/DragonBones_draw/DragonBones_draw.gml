// GMDragonBones: drawing. Characters are written into one vertex buffer, which is sent when the picture page or the blend mode changes.

/// Draws one character at its place in the room.
function dragonbones_draw(ch) {
    var b = __dragonbones_batch();
    if (b.open) {
        dragonbones_batch_add(ch);
        return;
    }
    dragonbones_batch_begin();
    dragonbones_batch_add(ch);
    dragonbones_batch_end();
}

/// Starts a batch: characters added until dragonbones_batch_end go out together, in as few draw calls as their pictures allow.
/// If a shader is set, it is used: it gets ordinary sprite vertices. Without one, the player's own shader draws all blend modes and the colours that animations add.
function dragonbones_batch_begin() {
    var b = __dragonbones_batch();
    if (b.open) return;
    b.open = true;
    b.sent = 0;
    b.own = shader_current() == -1;
    b.blend = gpu_get_blendmode_ext();
    b.filter = gpu_get_texfilter();
    b.now_filter = b.filter;
    b.texture = undefined;
    b.mode = -1;
    if (b.own) {
        shader_set(shd_dragonbones);
        shader_set_uniform_f(b.u_tint, 1, 1, 1, 1);
        gpu_set_blendmode_ext(bm_one, bm_inv_src_alpha);
    }
}

/// Adds a character to the batch.
function dragonbones_batch_add(ch) {
    if (!__dragonbones_is_ch(ch)) return;
    var b = __dragonbones_batch();
    if (!b.open) {
        dragonbones_draw(ch);
        return;
    }
    if (!ch.data.textures_done && !__dragonbones_textures(ch.data)) return;
    __dragonbones_emit(b, ch);
}

/// Sends what is left and puts the drawing settings back. Returns the number of draw calls the batch took.
function dragonbones_batch_end() {
    var b = __dragonbones_batch();
    if (!b.open) return 0;
    __dragonbones_send(b);
    if (b.own) shader_reset();
    gpu_set_blendmode_ext(b.blend[0], b.blend[1]);
    if (b.now_filter != b.filter) gpu_set_texfilter(b.filter);
    b.open = false;
    b.texture = undefined;
    return b.sent;
}

/// Draws the bones, surfaces, hit areas and paths of a character, to see what it is made of.
function dragonbones_draw_debug(ch, colour = c_lime) {
    if (!__dragonbones_is_ch(ch)) return;
    var was = draw_get_colour(), a = draw_get_alpha();
    __dragonbones_room(ch);
    draw_set_alpha(1);
    __dragonbones_debug(ch.part, colour, ch.room_m);
    draw_set_colour(was);
    draw_set_alpha(a);
}

function __dragonbones_debug(p, colour, r) {
    var i, k, w, v, n, d, m = p.rm;
    for (i = 0; i < p.arm.slot_count; i++) {
        d = __dragonbones_shown(p, i);
        if (d == undefined || d.kind == __DBO_IMAGE || d.kind == __DBO_MESH) continue;
        if (d.kind == __DBO_CHILD) {
            if (p.shown[i] == undefined) continue;
            v = __dragonbones_slot_matrix(p, i, d, m, r);
            __dragonbones_room_part(p.shown[i], v);
            __dragonbones_debug(p.shown[i], colour, v);
            continue;
        }
        v = [];
        __dragonbones_vertices(p, i, d, v, m, r);
        n = array_length(v);
        draw_set_colour(d.kind == __DBO_BOX ? c_yellow : c_fuchsia);
        for (k = 0; k < n; k += 2) draw_line_width(v[k], v[k + 1], v[(k + 2) mod n], v[(k + 3) mod n], 2);
    }
    draw_set_colour(colour);
    for (i = 0; i < p.arm.bone_count; i++) {
        if (p.surf != undefined && p.surf[i] != undefined) {
            // The grid of a surface
            v = p.surf[i].pts;
            w = p.surf[i].sx * 2 + 2;
            for (k = 0; k < array_length(v); k += 2) {
                var xx = r[0] * v[k] + r[2] * v[k + 1] + r[4], yy = r[1] * v[k] + r[3] * v[k + 1] + r[5];
                if ((k + 2) mod w != 0) draw_line(xx, yy, r[0] * v[k + 2] + r[2] * v[k + 3] + r[4], r[1] * v[k + 2] + r[3] * v[k + 3] + r[5]);
                if (k + w < array_length(v)) draw_line(xx, yy, r[0] * v[k + w] + r[2] * v[k + w + 1] + r[4], r[1] * v[k + w] + r[3] * v[k + w + 1] + r[5]);
            }
            continue;
        }
        w = i * 6;
        n = p.arm.bone_length[i];
        if (n > 0) draw_line_width(m[w + 4], m[w + 5], m[w + 4] + m[w] * n, m[w + 5] + m[w + 1] * n, 2);
        draw_circle(m[w + 4], m[w + 5], 3, false);
    }
}

// ---- recorded clips -------------------------------------------------------------------------------

/// Records an animation as ready-made frames, for crowds: drawing a recorded character costs almost nothing, however many bones it has.
/// A recorded clip has no events, no mixing and no moving of bones. Returns the clip, or undefined. Free it with dragonbones_clip_free.
/// With `own_shader` true the clip is for a shader of the game, which must then be set when it is drawn.
function dragonbones_clip_create(data, animation, armature = undefined, skin = undefined, fps = 30, own_shader = false) {
    if (!dragonbones_is_ready(data)) {
        __dragonbones_no(undefined, "the pictures are not loaded yet");
        return undefined;
    }
    var d = dragonbones_get_duration(data, animation, armature);
    if (d < 0) {
        __dragonbones_no(undefined, "there is no animation '" + string(animation) + "'");
        return undefined;
    }
    var n = clamp(round(d * fps), 1, 2000), ch = dragonbones_create(data, 0, 0, armature, skin), i, b = __dragonbones_batch();
    if (b.open) {
        __dragonbones_no(undefined, "a clip can't be recorded inside a batch");
        return undefined;
    }
    var clip = {  buffer: vertex_create_buffer(), frames: [], count: n, duration: d, rate: d > 0 ? n / d : 1, own: !own_shader, freed: false };
    dragonbones_play(ch, animation, 0, 0);
    dragonbones_update(ch, 0);
    vertex_begin(clip.buffer, own_shader ? b.plain : b.format);
    var rec = { open: true, own: !own_shader, recording: true, vb: clip.buffer, format: b.format, texture: undefined, mode: -1, count: 0, first: 0, pieces: [], filter: false, now_filter: false, sent: 0, page: undefined, verts: [], colour: [1, 1, 1, 1] };
    for (i = 0; i < n; i++) {
        rec.pieces = [];
        rec.texture = undefined;
        rec.mode = -1;
        __dragonbones_emit(rec, ch);
        __dragonbones_send(rec);
        array_push(clip.frames, rec.pieces);
        dragonbones_update(ch, d / n);
    }
    vertex_end(clip.buffer);
    if (rec.first > 0) vertex_freeze(clip.buffer);
    dragonbones_destroy(ch);
    return clip;
}

/// Call before drawing many clips, and dragonbones_clip_end after them: the shader is then set once for all of them.
function dragonbones_clip_begin() {
    dragonbones_batch_begin();
}

/// Ends what dragonbones_clip_begin started.
function dragonbones_clip_end() {
    dragonbones_batch_end();
    matrix_set(matrix_world, matrix_build_identity());
}

/// Draws a recorded clip as it is `time` seconds after its start.
function dragonbones_clip_draw(clip, time, xx, yy, xscale = 1, yscale = 1, angle = 0, colour = c_white, alpha = 1, loop = true) {
    static m = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
    if (clip == undefined || clip.freed) return;
    var b = __dragonbones_batch(), alone = !b.open, f = floor(time * clip.rate), pieces, i, p, c = 1, s = 0;
    if (alone) dragonbones_clip_begin();
    if (clip.own != b.own) {
        // The corners of the two kinds differ: drawn with the wrong shader they would be garbage.
        __dragonbones_no(undefined, clip.own ? "this clip was recorded without own_shader, but a shader of the game is set" : "this clip was recorded with own_shader, but no shader of the game is set");
        if (alone) dragonbones_clip_end();
        return;
    }
    f = loop ? f - clip.count * floor(f / clip.count) : clamp(f, 0, clip.count - 1);
    if (angle != 0) {
        c = cos(angle * __DBO_RAD);
        s = sin(angle * __DBO_RAD);
    }
    m[0] = c * xscale;
    m[1] = -s * xscale;
    m[4] = s * yscale;
    m[5] = c * yscale;
    m[12] = xx;
    m[13] = yy;
    matrix_set(matrix_world, m);
    if (b.own) shader_set_uniform_f(b.u_tint, colour_get_red(colour) / 255, colour_get_green(colour) / 255, colour_get_blue(colour) / 255, alpha);
    pieces = clip.frames[f];
    for (i = 0; i < array_length(pieces); i++) {
        p = pieces[i];   // [page, mode, first vertex, number of vertices]
        __dragonbones_state(b, p[0], p[1]);
        vertex_submit_ext(clip.buffer, pr_trianglelist, p[0].texture, p[2], p[3]);
        b.sent++;
    }
    if (b.own) shader_set_uniform_f(b.u_tint, 1, 1, 1, 1);
    if (alone) dragonbones_clip_end();
}

/// Frees the memory of a recorded clip.
function dragonbones_clip_free(clip) {
    if (clip == undefined || clip.freed) return;
    vertex_delete_buffer(clip.buffer);
    clip.freed = true;
    clip.frames = [];
}

// ---- private ----------------------------------------------------------------------------------------

/// The one batch of the library, made when it is first used.
function __dragonbones_batch() {
    static b = undefined;
    if (b == undefined) {
        // For the player's own shader: x, y, u, v together, then colour, dark colour and alpha as three numbers. Two calls for a corner
        // instead of four: the calls are what drawing costs. For other shaders: the ordinary vertices of a sprite.
        vertex_format_begin();
        vertex_format_add_custom(vertex_type_float4, vertex_usage_position);
        vertex_format_add_custom(vertex_type_float3, vertex_usage_texcoord);
        var both = vertex_format_end();
        vertex_format_begin();
        vertex_format_add_position();
        vertex_format_add_colour();
        vertex_format_add_texcoord();
        var plain = vertex_format_end();
        b = { open: false, own: true, recording: false, vb: vertex_create_buffer(), format: both, plain: plain, texture: undefined, page: undefined, mode: -1, count: 0, first: 0, pieces: [], sent: 0, filter: false, now_filter: false, blend: 0,
            verts: [], u_tint: shader_get_uniform(shd_dragonbones, "u_tint"), u_page: shader_get_uniform(shd_dragonbones, "u_page"), sprite_page: { sprite: -1, texture: -1, pma: false, filter: undefined } };
    }
    return b;
}

/// Blend mode, filter and kind of page for the next draw call.
function __dragonbones_state(b, page, mode) {
    if (b.own) {
        // The shader multiplies by alpha itself, so every mode is right, also on surfaces.
        switch (mode) {
            case 0: gpu_set_blendmode_ext(bm_one, bm_inv_src_alpha); break;
            case 1: gpu_set_blendmode_ext(bm_one, bm_one); break;
            case 2: gpu_set_blendmode_ext(bm_dest_colour, bm_inv_src_alpha); break;
            case 3: gpu_set_blendmode_ext(bm_one, bm_inv_src_colour); break;
            case 4: gpu_set_blendmode_ext(bm_zero, bm_inv_src_alpha); break;
        }
        shader_set_uniform_f(b.u_page, page.pma ? 1 : 0);
    }
    else {
        switch (mode) {
            case 0: gpu_set_blendmode_ext(page.pma ? bm_one : bm_src_alpha, bm_inv_src_alpha); break;
            case 1: gpu_set_blendmode_ext(page.pma ? bm_one : bm_src_alpha, bm_one); break;
            case 2: gpu_set_blendmode_ext(bm_dest_colour, bm_inv_src_alpha); break;
            case 3: gpu_set_blendmode_ext(bm_one, bm_inv_src_colour); break;
            case 4: gpu_set_blendmode_ext(bm_zero, bm_inv_src_alpha); break;
        }
    }
    var f = page.filter ?? b.filter;
    if (f != b.now_filter) {
        gpu_set_texfilter(f);
        b.now_filter = f;
    }
}

/// Sends the vertices written so far.
function __dragonbones_send(b) {
    if (b.count == 0) return;
    if (b.recording) {
        array_push(b.pieces, [b.page, b.mode, b.first, b.count]);
        b.first += b.count;
        b.count = 0;
        return;
    }
    vertex_end(b.vb);
    __dragonbones_state(b, b.page, b.mode);
    vertex_submit(b.vb, pr_trianglelist, b.texture);
    b.sent++;
    b.count = 0;
}

/// Makes the batch ready for a page and blend mode.
function __dragonbones_batch_open(b, page, mode) {
    if (b.count > 0 && (b.mode != mode || b.texture != page.texture || b.page.pma != page.pma)) __dragonbones_send(b);
    b.page = page;
    b.texture = page.texture;
    b.mode = mode;
    if (b.count == 0 && !b.recording) vertex_begin(b.vb, b.own ? b.format : b.plain);
}

/// Writes a character into a batch.
function __dragonbones_emit(b, ch) {
    if (ch.alpha <= 0) return;
    __dragonbones_room(ch);
    __dragonbones_emit_part(b, ch, ch.part, ch.room_m, colour_get_red(ch.colour) / 255, colour_get_green(ch.colour) / 255, colour_get_blue(ch.colour) / 255, ch.alpha);
}

function __dragonbones_emit_part(b, ch, p, room, cr, cg, cb, ca) {
    static modes = [0, 1, 0, 0, 0, 4, 0, 0, 0, 0, 2, 0, 3, 0];
    static square = [0, 1, 2, 0, 2, 3];
    var arm = p.arm, order = p.order, n = array_length(order), pages = arm.data.pages, si, s, d, i, k, o, w, v, uv, c, al, more, page, mode, tris, count, m = p.rm, col = p.col, vb = b.vb, own = b.own, verts = b.verts, mine = p == ch.part, tints = mine ? ch.tints : undefined, extras = mine ? ch.extras : undefined;
    for (si = 0; si < n; si++) {
        s = order[si];
        i = p.disp[s];
        d = i < 0 || p.table[s] == undefined ? undefined : p.table[s][i];
        if (d != undefined && d.kind <= __DBO_MESH) {
            o = s * 8;
            al = col[o] * ca * p.all_alphas[s];
            var r = col[o + 1] * cr, g = col[o + 2] * cg, bl = col[o + 3] * cb;
            if (tints != undefined && tints[s] != undefined) {
                r *= tints[s][0];
                g *= tints[s][1];
                bl *= tints[s][2];
                al *= tints[s][3];
            }
            if (al > 1) al = 1;
            if (al > 0 && d.kind == __DBO_CHILD) {
                if (p.shown[s] != undefined) {
                    v = __dragonbones_slot_matrix(p, s, d, m, room);
                    __dragonbones_room_part(p.shown[s], v);
                    __dragonbones_emit_part(b, ch, p.shown[s], v, r, g, bl, al);
                }
            }
            else if (al > 0 && d.uvs != undefined) {
                c = r >= 1 && g >= 1 && bl >= 1 ? c_white : make_colour_rgb(round(clamp(r, 0, 1) * 255), round(clamp(g, 0, 1) * 255), round(clamp(bl, 0, 1) * 255));
                // What is added to each colour, -255 to 255, as three bytes around 128.
                more = 8421504;
                if (col[o + 5] != 0 || col[o + 6] != 0 || col[o + 7] != 0) more = make_colour_rgb(clamp(round(col[o + 5] / 2) + 128, 0, 255), clamp(round(col[o + 6] / 2) + 128, 0, 255), clamp(round(col[o + 7] / 2) + 128, 0, 255));
                page = pages[d.page];
                mode = modes[arm.slot_blend[s]];
                if (b.count == 0 || b.mode != mode || b.texture != page.texture) __dragonbones_batch_open(b, page, mode);
                uv = d.uvs;
                if (d.kind == __DBO_IMAGE && (p.surf == undefined || p.surf[arm.slot_bone[s]] == undefined)) {
                    // A picture: four corners on one bone.
                    v = d.quad;
                    w = arm.slot_bone[s] * 6;
                    var ma = m[w], mb = m[w + 1], mc = m[w + 2], md = m[w + 3], mx = m[w + 4], my = m[w + 5];
                    var x0 = ma * v[0] + mc * v[1] + mx, y0 = mb * v[0] + md * v[1] + my, x2 = ma * v[4] + mc * v[5] + mx, y2 = mb * v[4] + md * v[5] + my;
                    var x1 = ma * v[2] + mc * v[3] + mx, y1 = mb * v[2] + md * v[3] + my, x3 = ma * v[6] + mc * v[7] + mx, y3 = mb * v[6] + md * v[7] + my;
                    if (own) {
                        vertex_float4(vb, x0, y0, uv[0], uv[1]); vertex_float3(vb, c, more, al);
                        vertex_float4(vb, x1, y1, uv[2], uv[3]); vertex_float3(vb, c, more, al);
                        vertex_float4(vb, x2, y2, uv[4], uv[5]); vertex_float3(vb, c, more, al);
                        vertex_float4(vb, x0, y0, uv[0], uv[1]); vertex_float3(vb, c, more, al);
                        vertex_float4(vb, x2, y2, uv[4], uv[5]); vertex_float3(vb, c, more, al);
                        vertex_float4(vb, x3, y3, uv[6], uv[7]); vertex_float3(vb, c, more, al);
                    }
                    else {
                        vertex_position(vb, x0, y0); vertex_colour(vb, c, al); vertex_texcoord(vb, uv[0], uv[1]);
                        vertex_position(vb, x1, y1); vertex_colour(vb, c, al); vertex_texcoord(vb, uv[2], uv[3]);
                        vertex_position(vb, x2, y2); vertex_colour(vb, c, al); vertex_texcoord(vb, uv[4], uv[5]);
                        vertex_position(vb, x0, y0); vertex_colour(vb, c, al); vertex_texcoord(vb, uv[0], uv[1]);
                        vertex_position(vb, x2, y2); vertex_colour(vb, c, al); vertex_texcoord(vb, uv[4], uv[5]);
                        vertex_position(vb, x3, y3); vertex_colour(vb, c, al); vertex_texcoord(vb, uv[6], uv[7]);
                    }
                    b.count += 6;
                }
                else {
                    __dragonbones_vertices(p, s, d, verts, m, room);
                    tris = d.geo == undefined ? square : d.geo.tris;
                    count = array_length(tris);
                    if (own) {
                        for (i = 0; i < count; i++) {
                            k = tris[i] * 2;
                            vertex_float4(vb, verts[k], verts[k + 1], uv[k], uv[k + 1]);
                            vertex_float3(vb, c, more, al);
                        }
                    }
                    else {
                        for (i = 0; i < count; i++) {
                            k = tris[i] * 2;
                            vertex_position(vb, verts[k], verts[k + 1]);
                            vertex_colour(vb, c, al);
                            vertex_texcoord(vb, uv[k], uv[k + 1]);
                        }
                    }
                    b.count += count;
                }
            }
        }
        if (extras != undefined && extras[s] != undefined) for (i = 0; i < array_length(extras[s]); i++) __dragonbones_emit_sprite(b, extras[s][i], arm.slot_bone[s] * 6, m, ca);
    }
}

/// One corner.
function __dragonbones_corner(b, xx, yy, u, v, c, al) {
    if (b.own) {
        vertex_float4(b.vb, xx, yy, u, v);
        vertex_float3(b.vb, c, 8421504, al);
        return;
    }
    vertex_position(b.vb, xx, yy);
    vertex_colour(b.vb, c, al);
    vertex_texcoord(b.vb, u, v);
}

/// A sprite of the game on a bone.
function __dragonbones_emit_sprite(b, e, w, m, alpha) {
    if (b.recording || !sprite_exists(e.sprite) || e.alpha * alpha <= 0) return;
    var u = sprite_get_uvs(e.sprite, e.image), sw = sprite_get_width(e.sprite), sh = sprite_get_height(e.sprite), page = b.sprite_page, tex = sprite_get_texture(e.sprite, e.image);
    if (b.count > 0) __dragonbones_send(b);
    page.texture = tex;
    __dragonbones_batch_open(b, page, 0);
    var l = u[4] - sprite_get_xoffset(e.sprite), t = u[5] - sprite_get_yoffset(e.sprite), r = l + sw * u[6], d = t + sh * u[7], xs = [l, r, r, l, r, l], ys = [t, t, d, t, d, d], us = [u[0], u[2], u[2], u[0], u[2], u[0]], vs = [u[1], u[1], u[3], u[1], u[3], u[3]];
    var c = cos(e.angle * __DBO_RAD), s = sin(e.angle * __DBO_RAD), i, xx, yy, p, q;
    for (i = 0; i < 6; i++) {
        p = xs[i] * e.xscale;
        q = ys[i] * e.yscale;
        xx = p * c + q * s + e.x;
        yy = q * c - p * s + e.y;
        p = m[w] * xx + m[w + 2] * yy + m[w + 4];
        q = m[w + 1] * xx + m[w + 3] * yy + m[w + 5];
        __dragonbones_corner(b, p, q, us[i], vs[i], e.colour, e.alpha * alpha);
    }
    b.count += 6;
    __dragonbones_send(b);
}
