// The demo of GMDragonBones: a dragon on a castle wall. It looks at the pointer; hold the button and it breathes fire.
// The dragon is one character of GMDragonBones; the sky, the light and the fire are the demo's own shaders. Its files are made by tools/character/make_dragon.py.
// The scene is 1280 by 720 units, Y down.

#macro DR_X 640            // where the dragon stands
#macro DR_Y 628            // the top of the wall
#macro DR_SIZE 0.72

/// _file: which dragon, the first part of its files' names
function DragonScene(_file = "dragon") constructor
{
    static uniform = function(_shader, _names)
    {
        var _r = { shader: _shader };
        for (var _i = 0; _i < array_length(_names); _i++) variable_struct_set(_r, _names[_i], shader_get_uniform(_shader, "u_" + _names[_i]));
        return _r;
    };
    data = dragonbones_load(_file + "_ske.json", [_file + "_ember_tex.json", _file + "_frost_tex.json", _file + "_venom_tex.json"]);
    problem = data == undefined ? dragonbones_get_error() : "";
    lean = sprite_add(_file + "_n.png", 1, false, false, 0, 0);
    ready = false;
    p_sky = uniform(shd_demo_sky, ["time", "moon", "tint", "scroll"]);
    p_lit = uniform(shd_demo_lit, ["set", "fire", "fire_tint", "tint", "cut", "sweep"]);
    p_lit.lean = shader_get_sampler_index(shd_demo_lit, "u_lean");
    p_fire = uniform(shd_demo_fire, ["hot", "cold"]);
    p_blur = uniform(shd_demo_blur, ["step"]);
    p_post = uniform(shd_demo_post, ["ring", "look"]);
    p_post.soft = shader_get_sampler_index(shd_demo_post, "u_soft");
    scene = -1; soft = -1; soft2 = -1;
    skins = ["", "frost", "venom"];
    hot = [[1.0, 0.50, 0.12], [0.20, 0.72, 1.0], [0.55, 1.0, 0.16]];
    cold = [[0.55, 0.05, 0.02], [0.05, 0.12, 0.62], [0.05, 0.36, 0.10]];
    horizon = [[1.0, 0.36, 0.14], [0.62, 0.36, 0.92], [0.98, 0.62, 0.16]];
    time = 0; lamp = undefined;       // a small light in the air: [x, y]
    cam = [640, 360, 1]; view = [1280, 720];
    grow = 1; web = 9999; flesh = 1; hold_see = false; unit = [1, 0, 0]; edges = {};     // the look inside: how much of the skeleton is there, to which x the lines reach, how much of the drawing is left

    static start = function()
    {
        dragon = dragonbones_create(data, DR_X, DR_Y);
        dragon.xscale = DR_SIZE;
        dragon.yscale = DR_SIZE;
        dragonbones_play(dragon, "look", 0, 0, 1);
        dragonbones_on(dragon, "event", method(self, function(_ch, _e)
        {
            if (_e.name == "roar") { ring = 0.001; shake = 1; bolt = 1; }
            if (_e.name == "slam") { shake = max(shake, 0.6); dust(-1); dust(1); }
        }));
        state = "away"; clock = 0; next = 0.8;
        skin = 0; new_skin = -1; cut = 0;
        face = [0, 0]; speed = [0, 0]; gaze = [0, 0]; aim = [640, 300]; mouth = 0; want_mouth = 0; blink = 0; next_blink = 2;
        puffs = []; sparks = []; heat = 0; burn = false; owed = 0;
        ring = -1; shake = 0; bolt = 0; next_bolt = 5; see = 0; grid_view = false; sweep = [-400, 1700];
        repeat (46) array_push(sparks, [random(1280), random(720), random_range(-14, 14), random_range(-46, -14), random_range(0.8, 2.2), random(6), 9]);
        dragonbones_play(dragon, "rise", 1, 0, 0, true);
        ready = true;
    };

    static dust = function(_side)
    {
        repeat (16) array_push(sparks, [DR_X + _side * 170 + random_range(-50, 50), DR_Y + 4, random_range(-90, 90), random_range(-170, -20), random_range(1.5, 3.5), 0, random_range(0.5, 1.1)]);
    };

    static say = function(_what)
    {
        state = _what;
        clock = 0;
        if (_what == "rise") { dragonbones_play(dragon, "rise", 1, 0, 0, true); dragonbones_queue(dragon, "idle", 0, 0.3); }
        if (_what == "sink") dragonbones_play(dragon, "sink", 1, 0.2, 0, true);
        if (_what == "roar") { dragonbones_play(dragon, "roar", 1, 0.15, 0, true); dragonbones_queue(dragon, "idle", 0, 0.35); }
        if (_what == "calm") dragonbones_play(dragon, "idle", 0, 0.4);
        if (_what == "flap") dragonbones_play(dragon, "flap", 0, 0.3);
    };

    static change = function(_skin)
    {
        if (new_skin >= 0 || _skin == skin) return;
        new_skin = _skin;
        cut = 60;
    };

    /// The middle of the open mouth.
    static mouth_at = function()
    {
        var _p = dragonbones_bone_get_position(dragon, "head", 0, 0);
        return [_p[0] + face[0] * 62, _p[1] + 128 + face[1] * 46];
    };

    static update = function(_dt)
    {
        var _i, _s, _k, _p;
        time += _dt;
        clock += _dt;
        shake *= exp(-_dt * 1.8);
        bolt *= exp(-_dt * 6);
        next_bolt -= _dt;
        if (next_bolt < 0) { next_bolt = 4 + random(6); bolt = 0.8; }
        if (ring > 0) { ring += _dt * 0.95; if (ring > 1.6) ring = -1; }
        // the head follows as a heavy thing does, the eyes are quicker
        _p = dragonbones_bone_get_position(dragon, "head");
        var _to = [clamp((aim[0] - DR_X) / 430, -1, 1), clamp((aim[1] - DR_Y + 330) / 260, -1, 1)];
        if (state == "roar") _to = [_to[0] * 0.4, clock < 0.5 ? 0.35 : -0.55];
        for (_i = 0; _i < 2; _i++)
        {
            speed[_i] += ((_to[_i] - face[_i]) * 60 - speed[_i] * 12) * _dt;
            face[_i] = clamp(face[_i] + speed[_i] * _dt, -1.15, 1.15);
            gaze[_i] += (clamp((_to[_i] - face[_i]) * 2.2 + _to[_i] * 0.45, -1, 1) - gaze[_i]) * (1 - exp(-_dt * 16));
        }
        next_blink -= _dt;
        if (next_blink < 0) { next_blink = 1.8 + random(3); blink = 1; }
        blink = max(0, blink - _dt * 5);
        want_mouth = 0.04 + 0.03 * sin(time * 1.6);
        if (state == "roar" && clock > 0.5 && clock < 1.8) want_mouth = 1 - 0.10 * sin(time * 50);
        if (burn) want_mouth = 0.86 + 0.08 * sin(time * 37);
        mouth += (want_mouth - mouth) * (1 - exp(-_dt * 14));
        dragonbones_steer(dragon, "turn_x", clamp(face[0] * 0.5 + 0.5, 0, 1));
        dragonbones_steer(dragon, "turn_y", clamp(face[1] * 0.5 + 0.5, 0, 1));
        dragonbones_steer(dragon, "eye_x", gaze[0] * 0.5 + 0.5);
        dragonbones_steer(dragon, "eye_y", gaze[1] * 0.5 + 0.5);
        dragonbones_steer(dragon, "mouth", mouth);
        dragonbones_steer(dragon, "blink", max(sin(blink * pi), burn ? 0.30 : 0, state == "roar" ? 0.25 : 0));
        dragonbones_update(dragon, state == "away" ? 0 : _dt);
        if ((state == "rise" && clock > 3.0) || (state == "roar" && clock > 2.3)) { state = "calm"; clock = 0; }
        // fire: it comes out of the mouth to where the head points, and grows, for it flies towards us
        heat += ((burn ? 1 : 0) - heat) * (1 - exp(-_dt * (burn ? 9 : 5)));
        if (burn && mouth > 0.4)
        {
            _p = mouth_at();
            owed += _dt * 95;
            while (owed >= 1)
            {
                owed--;
                _k = random(360);
                array_push(puffs, [_p[0] + lengthdir_x(random(12), _k), _p[1] + lengthdir_y(random(9), _k), (face[0] * 900 + random_range(-170, 170)), (face[1] * 420 + 130 + random_range(-120, 120)), 0, random_range(0.62, 0.98), random(1), random_range(-60, 60), random(360), 1]);
            }
            if (random(1) < _dt * 60) array_push(sparks, [_p[0], _p[1], face[0] * 500 + random_range(-240, 240), random_range(-260, 240), random_range(1.2, 3), 0, random_range(0.5, 1.4)]);
        }
        for (_i = array_length(puffs) - 1; _i >= 0; _i--)
        {
            _s = puffs[_i];
            _s[4] += _dt / _s[5];
            if (_s[4] >= 1) { array_delete(puffs, _i, 1); continue; }
            _s[0] += _s[2] * _dt * (0.35 + _s[4] * 1.1);
            _s[1] += (_s[3] * (0.35 + _s[4]) - 190 * _s[4] * _s[4]) * _dt;
            _s[8] += _s[7] * _dt;
        }
        for (_i = array_length(sparks) - 1; _i >= 0; _i--)
        {
            _s = sparks[_i];
            _s[0] += (_s[2] + 16 * sin(time * 1.7 + _i)) * _dt;
            _s[1] += _s[3] * _dt;
            if (_s[6] < 9)
            {
                _s[3] += 190 * _dt;
                _s[6] -= _dt;
                if (_s[6] <= 0) array_delete(sparks, _i, 1);
            }
            else if (_s[1] < -120) { _s[1] = 760; _s[0] = random_range(-100, 1380); }
        }
        if (new_skin >= 0)
        {
            cut += _dt * 1050;
            if (cut > 1240) { skin = new_skin; new_skin = -1; dragonbones_set_skin(dragon, skins[skin]); }
        }
        if (!hold_see) see = clamp(see + (grid_view ? _dt : -_dt) * 1.6, 0, 1);
    };

    // ---- drawing

    static quad = function(_x0, _y0, _x1, _y1)
    {
        draw_primitive_begin(pr_trianglestrip);
        draw_vertex_texture(_x0, _y0, 0, 0);
        draw_vertex_texture(_x1, _y0, 1, 0);
        draw_vertex_texture(_x0, _y1, 0, 1);
        draw_vertex_texture(_x1, _y1, 1, 1);
        draw_primitive_end();
    };

    /// Colours of the skin, or of both while one takes the place of the other.
    static tint = function(_list)
    {
        if (new_skin < 0) return _list[skin];
        var _k = clamp((cut - 100) / 1080, 0, 1), _a = _list[skin], _b = _list[new_skin];
        return [lerp(_a[0], _b[0], _k), lerp(_a[1], _b[1], _k), lerp(_a[2], _b[2], _k)];
    };

    /// Where the fire shines from.
    static light_at = function()
    {
        var _p = mouth_at();
        return [_p[0] + face[0] * 60, _p[1] + 26];
    };

    static draw_dragon = function(_keep)
    {
        var _p = light_at();
        shader_set(shd_demo_lit);
        texture_set_stage(p_lit.lean, sprite_get_texture(lean, 0));
        shader_set_uniform_f(p_lit.set, see, bolt, 0.95 + 0.3 * sin(time * 2.2) + 1.3 * heat + 0.7 * shake, 1);
        if (lamp != undefined && heat < 0.05) shader_set_uniform_f(p_lit.fire, lamp[0], lamp[1], 210, 1.5 + 0.1 * sin(time * 9));
        else shader_set_uniform_f(p_lit.fire, _p[0], _p[1], 185, heat * (1.5 + 0.35 * sin(time * 31) + 0.2 * sin(time * 53)));
        shader_set_uniform_f_array(p_lit.fire_tint, _keep < 0 ? hot[new_skin] : hot[skin]);
        shader_set_uniform_f_array(p_lit.tint, tint(horizon));
        shader_set_uniform_f(p_lit.cut, cut, _keep, 0, 0);
        shader_set_uniform_f(p_lit.sweep, sweep[0], sweep[1], flesh, 0);
        dragonbones_draw(dragon);
        shader_reset();
    };

    /// The sheet of a plan behind the character, where one looks inside.
    static draw_sheet = function(_move)
    {
        var _a = max(sweep[0], -500), _b = min(sweep[1], 1900), _i;
        if (_b <= _a) return;
        draw_set_alpha(0.96 * see);
        draw_rectangle_colour(_a, -700, _b, 1300, make_colour_rgb(9, 20, 44), make_colour_rgb(9, 20, 44), make_colour_rgb(4, 8, 20), make_colour_rgb(4, 8, 20), false);
        draw_set_colour(make_colour_rgb(70, 130, 220));
        for (_i = 0; _i < 62; _i++)
        {
            var _x = -500 + _i * 40 - _move mod 200;
            draw_set_alpha(see * (_i mod 5 == 0 ? 0.24 : 0.09));
            if (_x > _a && _x < _b) draw_line_width(_x, -700, _x, 1300, 1);
            if (_i < 50) draw_line_width(_a, -700 + _i * 40, _b, -700 + _i * 40, 1);
        }
        draw_set_alpha(1);
        draw_set_colour(c_white);
    };

    /// The lines of every mesh and the frames of the flat pictures. _p: a part, the character itself or one inside it.
    static draw_lines = function(_p, _name)
    {
        var _s, _d, _v = [], _e, _i, _k, _a, _b, _x, _y, _x2, _y2, _l, _nx, _ny, _n = 0, _mesh, _c, _t1, _t2;
        draw_primitive_begin(pr_trianglelist);
        for (_s = 0; _s < _p.arm.slot_count; _s++)
        {
            _k = _p.disp[_s];
            _d = _k < 0 || _p.table[_s] == undefined ? undefined : _p.table[_s][_k];
            if (_d == undefined || _p.all_alphas[_s] <= 0) continue;
            if (_d.kind == __DBO_CHILD)
            {
                if (_p.shown[_s] == undefined) continue;
                draw_primitive_end();
                draw_lines(_p.shown[_s], _name + string(_s) + "/");
                draw_primitive_begin(pr_trianglelist);
                _n = 0;
                continue;
            }
            if (_d.kind > __DBO_MESH || _d.uvs == undefined) continue;
            _mesh = _d.geo != undefined;
            __dragonbones_vertices(_p, _s, _d, _v, _p.rm, dragon.room_m);
            _e = variable_struct_get(edges, _name + string(_s) + "_" + string(_k));
            if (_e == undefined)
            {
                _e = edges_of(_mesh ? _d.geo.tris : [0, 1, 3, 1, 2, 3], !_mesh);
                variable_struct_set(edges, _name + string(_s) + "_" + string(_k), _e);
            }
            _c = _mesh ? make_colour_rgb(60, 205, 255) : make_colour_rgb(150, 130, 255);
            for (_i = 0; _i < array_length(_e); _i += 2)
            {
                _a = _e[_i] * 2;
                _b = _e[_i + 1] * 2;
                _x = _v[_a]; _y = _v[_a + 1]; _x2 = _v[_b]; _y2 = _v[_b + 1];
                if (min(_x, _x2) > web) continue;
                _l = max(0.001, point_distance(_x, _y, _x2, _y2));
                _nx = (_y2 - _y) / _l * 0.62;
                _ny = (_x - _x2) / _l * 0.62;
                _t1 = clamp((web - _x) / 70, 0, 1);
                _t2 = clamp((web - _x2) / 70, 0, 1);
                _t1 = see * (_mesh ? 0.25 : 0.20) * _t1 * (1 + 3 * (1 - _t1));       // brighter where they are being drawn
                _t2 = see * (_mesh ? 0.25 : 0.20) * _t2 * (1 + 3 * (1 - _t2));
                draw_vertex_colour(_x + _nx, _y + _ny, _c, _t1);
                draw_vertex_colour(_x - _nx, _y - _ny, _c, _t1);
                draw_vertex_colour(_x2 + _nx, _y2 + _ny, _c, _t2);
                draw_vertex_colour(_x - _nx, _y - _ny, _c, _t1);
                draw_vertex_colour(_x2 + _nx, _y2 + _ny, _c, _t2);
                draw_vertex_colour(_x2 - _nx, _y2 - _ny, _c, _t2);
                _n += 6;
                if (_n > 900)
                {
                    draw_primitive_end();
                    draw_primitive_begin(pr_trianglelist);
                    _n = 0;
                }
            }
        }
        draw_primitive_end();
    };

    /// Each line of the triangles once: pairs of corners.
    static edges_of = function(_tris, _frame)
    {
        var _seen = {}, _out = [], _i, _k, _a, _b, _key;
        for (_i = 0; _i < array_length(_tris); _i += 3) for (_k = 0; _k < 3; _k++)
        {
            _a = min(_tris[_i + _k], _tris[_i + (_k + 1) mod 3]);
            _b = max(_tris[_i + _k], _tris[_i + (_k + 1) mod 3]);
            _key = "e" + string(_a) + "_" + string(_b);
            if (variable_struct_exists(_seen, _key) || (_frame && _a == 1 && _b == 3)) continue;
            variable_struct_set(_seen, _key, true);
            array_push(_out, _a, _b);
        }
        return _out;
    };

    /// The bones of a part as light.
    static draw_bones = function(_p)
    {
        var _arm = _p.arm, _m = _p.rm, _i, _o, _a, _g, _x, _y, _x2, _y2, _d, _l, _mx, _my, _dx, _dy;
        for (_i = 0; _i < _arm.bone_count; _i++)
        {
            _a = _arm.bone_length[_i];
            _g = clamp((grow * (_arm.bone_count + 9) - _i) / 9, 0, 1);
            if (_a <= 0 || _g <= 0 || (_p.surf != undefined && _p.surf[_i] != undefined)) continue;
            _o = _i * 6;
            _x = _m[_o + 4];
            _y = _m[_o + 5];
            _x2 = _x + _m[_o] * _a * _g;
            _y2 = _y + _m[_o + 1] * _a * _g;
            _d = point_direction(_x, _y, _x2, _y2);
            _l = min(9, point_distance(_x, _y, _x2, _y2) * 0.14);
            _mx = lerp(_x, _x2, 0.18);
            _my = lerp(_y, _y2, 0.18);
            _dx = lengthdir_x(_l, _d + 90);
            _dy = lengthdir_y(_l, _d + 90);
            draw_set_colour(merge_colour(make_colour_rgb(255, 245, 210), make_colour_rgb(255, 150, 50), _g));
            draw_set_alpha(0.62 * see);
            draw_triangle(_x, _y, _mx + _dx, _my + _dy, _mx - _dx, _my - _dy, false);
            draw_triangle(_x2, _y2, _mx + _dx, _my + _dy, _mx - _dx, _my - _dy, false);
            draw_set_alpha(0.9 * see);
            draw_circle(_x, _y, 3.4, false);
        }
        for (_i = 0; _i < _arm.slot_count; _i++) if (_p.shown[_i] != undefined) draw_bones(_p.shown[_i]);
    };

    /// The lines of the meshes, the grids and the bones as light, only between the two ends of the sweep.
    static draw_grids = function()
    {
        var _p = dragon.part, _r = dragon.room_m, _i, _k, _v, _w, _x, _y, _a, _n = 0, _part = sweep[0] > -390 || sweep[1] < 1690, _was;
        static _colours = [make_colour_rgb(90, 120, 255), make_colour_rgb(255, 90, 90), make_colour_rgb(255, 200, 70), make_colour_rgb(70, 235, 255), make_colour_rgb(255, 110, 230)];
        if (_part)
        {
            _was = gpu_get_scissor();
            _x = clamp(sweep[0] * unit[0] + unit[1], 0, unit[2]);
            gpu_set_scissor(_x, 0, max(1, clamp(sweep[1] * unit[0] + unit[1], 0, unit[2]) - _x), 4000);
        }
        gpu_set_blendmode(bm_add);
        draw_lines(_p, "");
        for (_i = 0; _i < _p.arm.bone_count; _i++)
        {
            if (_p.surf == undefined || _p.surf[_i] == undefined) continue;
            _v = _p.surf[_i].pts;
            _w = _p.surf[_i].sx * 2 + 2;
            draw_set_colour(_colours[_n mod 5]);
            for (_k = 0; _k < array_length(_v); _k += 2)
            {
                _x = _r[0] * _v[_k] + _r[2] * _v[_k + 1] + _r[4];
                _y = _r[1] * _v[_k] + _r[3] * _v[_k + 1] + _r[5];
                _a = clamp((web - _x) / 70, 0, 1);
                if (_a <= 0) continue;
                draw_set_alpha(see * _a * (_n == 0 ? 0.30 : 0.62));
                if ((_k + 2) mod _w != 0) draw_line_width(_x, _y, _r[0] * _v[_k + 2] + _r[4], _r[3] * _v[_k + 3] + _r[5], 1.7);
                if (_k + _w < array_length(_v)) draw_line_width(_x, _y, _r[0] * _v[_k + _w] + _r[4], _r[3] * _v[_k + _w + 1] + _r[5], 1.7);
            }
            _n++;
        }
        draw_bones(_p);
        if (_part)
        {
            gpu_set_scissor(_was);
            for (_i = 0; _i < 2; _i++) if (sweep[_i] > -390 && sweep[_i] < 1690) for (_k = 0; _k < 4; _k++)
            {
                draw_set_colour(_k == 0 ? c_white : make_colour_rgb(255, 170, 90));
                draw_set_alpha([0.95, 0.40, 0.16, 0.07][_k]);
                _w = [1.5, 5, 14, 34][_k];
                draw_rectangle(sweep[_i] - _w, -700, sweep[_i] + _w, 1300, false);
            }
        }
        gpu_set_blendmode(bm_normal);
        draw_set_alpha(1);
        draw_set_colour(c_white);
    };

    static draw_fire = function()
    {
        var _i, _s, _r, _c, _sn, _a, _b, _col;
        if (array_length(puffs) == 0) return;
        gpu_set_blendmode(bm_add);
        shader_set(shd_demo_fire);
        shader_set_uniform_f_array(p_fire.hot, hot[skin]);
        shader_set_uniform_f_array(p_fire.cold, cold[skin]);
        draw_primitive_begin_texture(pr_trianglelist, sprite_get_texture(lean, 0));
        for (_i = 0; _i < array_length(puffs); _i++)
        {
            _s = puffs[_i];
            if (see >= 1 && _s[2] < 0 && _s[0] > sweep[0] && _s[0] < sweep[1]) continue;     // the beacons are behind the sheet
            if (_i mod 150 == 149) { draw_primitive_end(); draw_primitive_begin_texture(pr_trianglelist, sprite_get_texture(lean, 0)); }
            _r = (16 + 175 * power(_s[4], 1.15)) * _s[9];
            _c = lengthdir_x(_r, _s[8]);
            _sn = lengthdir_y(_r, _s[8]);
            _a = 0.55;
            _col = make_colour_rgb(_s[4] * 255, _s[6] * 255, 0);
            draw_vertex_texture_colour(_s[0] - _c + _sn, _s[1] - _sn - _c, 0, 0, _col, _a);
            draw_vertex_texture_colour(_s[0] + _c + _sn, _s[1] + _sn - _c, 1, 0, _col, _a);
            draw_vertex_texture_colour(_s[0] - _c - _sn, _s[1] - _sn + _c, 0, 1, _col, _a);
            draw_vertex_texture_colour(_s[0] + _c + _sn, _s[1] + _sn - _c, 1, 0, _col, _a);
            draw_vertex_texture_colour(_s[0] - _c - _sn, _s[1] - _sn + _c, 0, 1, _col, _a);
            draw_vertex_texture_colour(_s[0] + _c - _sn, _s[1] + _sn + _c, 1, 1, _col, _a);
        }
        draw_primitive_end();
        shader_reset();
        gpu_set_blendmode(bm_normal);
    };

    static draw_sparks = function()
    {
        var _i, _s, _h = tint(hot);
        gpu_set_blendmode(bm_add);
        draw_set_colour(make_colour_rgb(255 * _h[0], 255 * _h[1], 255 * _h[2]));
        for (_i = 0; _i < array_length(sparks); _i++)
        {
            _s = sparks[_i];
            draw_set_alpha(_s[6] < 9 ? min(1, _s[6] * 2.2) : 0.45 + 0.4 * sin(time * 3 + _i * 1.7));
            draw_circle(_s[0], _s[1], _s[4], false);
        }
        gpu_set_blendmode(bm_normal);
        draw_set_alpha(1);
        draw_set_colour(c_white);
    };

    static surfaces = function(_w, _h)
    {
        var _n = 4 * demo_sharp(), _q = [[scene, _w, _h], [soft, floor(_w / _n), floor(_h / _n)], [soft2, floor(_w / _n), floor(_h / _n)]];
        for (var _i = 0; _i < 3; _i++)
        {
            var _s = _q[_i][0];
            if (surface_exists(_s) && (surface_get_width(_s) != _q[_i][1] || surface_get_height(_s) != _q[_i][2])) surface_free(_s);
            if (!surface_exists(_s)) _s = surface_create(max(1, _q[_i][1]), max(1, _q[_i][2]));
            _q[_i][0] = _s;
        }
        scene = _q[0][0]; soft = _q[1][0]; soft2 = _q[2][0];
    };

    static draw_lamp = function()
    {
        if (lamp == undefined) return;
        gpu_set_blendmode(bm_add);
        show_glow(lamp[0], lamp[1], 150 + 6 * sin(time * 7), make_colour_rgb(255, 170, 70), 0.42);
        show_glow(lamp[0], lamp[1], 44, make_colour_rgb(255, 205, 120), 0.85);
        show_glow(lamp[0], lamp[1], 17, c_white, 1);
        gpu_set_blendmode(bm_normal);
    };

    /// Everything there is to see, in units of the scene.
    static paint = function()
    {
        draw_set_colour(c_white);
        draw_set_alpha(1);
        gpu_set_blendenable(false);
        var _t;
        shader_set(shd_demo_sky);
        shader_set_uniform_f(p_sky.time, time);
        shader_set_uniform_f(p_sky.moon, DR_X, 250, 215, bolt);
        _t = tint(horizon);
        shader_set_uniform_f_array(p_sky.tint, _t);
        shader_set_uniform_f(p_sky.scroll, 0);
        quad(-500, -700, 1780, 1100);
        shader_reset();
        gpu_set_blendenable(true);
        gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha);
        draw_rectangle_colour(-500, DR_Y + 60, 1780, 1100, make_colour_rgb(34, 22, 40), make_colour_rgb(34, 22, 40), make_colour_rgb(8, 5, 12), make_colour_rgb(8, 5, 12), false);
        if (see > 0) draw_sheet(0);
        draw_dragon(new_skin >= 0 ? 1 : 0);
        if (new_skin >= 0)
        {
            dragonbones_set_skin(dragon, skins[new_skin]);
            draw_dragon(-1);
            dragonbones_set_skin(dragon, skins[skin]);
        }
        if (see > 0) draw_grids();
        draw_lamp();
        draw_sparks();
        draw_fire();
    };

    /// Draws the scene on _w by _h units of the GUI, with _k points for each.
    static draw = function(_w, _h, _k)
    {
        var _pw = max(16, round(_w * _k)), _ph = max(16, round(_h * _k)), _i;
        view = [_w / _h * 720, 720];
        surfaces(_pw, _ph);
        var _z = cam[2] * _ph / 720, _old = matrix_get(matrix_world), _j = shake * 9 + heat * 1.6;
        var _m = matrix_build(_pw / 2 - (cam[0] + _j * sin(time * 61)) * _z, _ph / 2 - (cam[1] + _j * sin(time * 47)) * _z, 0, 0, 0, 0, _z, _z, 1);
        var _filter = gpu_get_texfilter();
        gpu_set_texfilter(true);
        unit = [_z, _m[12], _pw];
        surface_set_target(scene);
        draw_clear(c_black);
        matrix_set(matrix_world, _m);
        paint();
        matrix_set(matrix_world, _old);
        surface_reset_target();
        // the bright parts, blurred twice
        gpu_set_blendenable(false);
        for (_i = 0; _i < 4; _i++)
        {
            surface_set_target(_i mod 2 ? soft : soft2);
            shader_set(shd_demo_blur);
            var _r = _i < 2 ? 1.2 : 3.2, _sw = surface_get_width(soft), _sh = surface_get_height(soft);
            shader_set_uniform_f(p_blur.step, _i mod 2 ? 0 : _r / _sw, _i mod 2 ? _r / _sh : 0, _i == 0 ? 0.70 : 0);
            draw_surface_stretched(_i == 0 ? scene : (_i mod 2 ? soft2 : soft), 0, 0, _sw, _sh);
            shader_reset();
            surface_reset_target();
        }
        shader_set(shd_demo_post);
        texture_set_stage(p_post.soft, surface_get_texture(soft));
        var _p = mouth_at(), _cx = (_p[0] - cam[0]) * cam[2] / view[0] + 0.5, _cy = (_p[1] - cam[1]) * cam[2] / view[1] + 0.5;
        shader_set_uniform_f(p_post.ring, _cx, _cy, max(0, ring), ring > 0 ? max(0, 1 - ring / 1.5) : 0);
        shader_set_uniform_f(p_post.look, _w / _h, 0.42, 0.50, 1);
        draw_surface_stretched(scene, 0, 0, _w, _h);
        shader_reset();
        gpu_set_blendenable(true);
        gpu_set_texfilter(_filter);
    };

    static play = function(_dt, _mx, _my, _held)
    {
        if (state == "away" && clock > next) say("rise");
        else if (state == "calm" && clock > 14) say("roar");
        aim = [_mx, _my];
        lamp = _held ? undefined : [_mx, _my];
        burn = _held && (state == "calm" || state == "flap");
        if (burn) clock = min(clock, 8);
        update(_dt);
    };
}

// ---- the page -------------------------------------------------------------------------------------

/// How sharp the scene is drawn: 1 is every point of the screen. Phones have small, fine screens, so they draw fewer points and run
/// faster. Texts and buttons stay sharp.
function demo_sharp()
{
    return os_browser == browser_not_a_browser && (os_type == os_android || os_type == os_ios) ? 0.6 : 1;
}

function demo_text(xx, yy, text, colour = c_white, scale = 1.25, align = fa_left) {
    draw_set_halign(align);
    draw_set_valign(fa_middle);
    draw_set_colour(c_black);
    draw_set_alpha(0.6);
    draw_text_transformed(xx + 1, yy + 2, text, scale, scale, 0);
    draw_set_colour(colour);
    draw_set_alpha(1);
    draw_text_transformed(xx, yy, text, scale, scale, 0);
}

/// A button. True in the step it is pressed; key: the letter that presses it too.
function demo_button(xx, yy, w, h, label, on = false, key = "") {
    var d = global.demo, inside = point_in_rectangle(d.mx, d.my, xx, yy, xx + w, yy + h);
    array_push(d.buttons, [xx, yy, w, h]);
    draw_set_alpha(on ? 0.95 : 0.6);
    draw_set_colour(on ? make_colour_rgb(217, 22, 28) : make_colour_rgb(20, 12, 26));
    draw_roundrect_ext(xx, yy, xx + w, yy + h, 14, 14, false);
    draw_set_alpha(1);
    draw_set_colour(inside ? c_white : make_colour_rgb(190, 160, 170));
    draw_roundrect_ext(xx, yy, xx + w, yy + h, 14, 14, true);
    demo_text(xx + w / 2, yy + h / 2, label, c_white, min(1.25, (w - 10) / max(1, string_width(label))), fa_center);
    return (inside && d.pressed) || (key != "" && keyboard_check_pressed(ord(key)));
}

function demo_begin() {
    global.demo = { w: 1280, h: 720, mx: 0, my: 0, pressed: false, held: false, moved: 99, buttons: [], scene: undefined, flight: undefined, wall: undefined };
    demo_scene("flight");
}

/// One of the two scenes, "flight" or "wall". It loads its files the first time.
function demo_scene(name) {
    var d = global.demo;
    if (name == "flight" && d.flight == undefined) d.flight = new FlightScene();
    if (name == "wall" && d.wall == undefined) d.wall = new DragonScene();
    d.scene = name == "wall" ? d.wall : d.flight;
    return d.scene;
}

/// The GUI gets the shape of the window: 720 high, or 540 wide when it stands upright.
function demo_screen() {
    var d = global.demo, w = window_get_width(), h = window_get_height();
    if (os_browser != browser_not_a_browser) {
        w = browser_width;
        h = browser_height;
        if (w != window_get_width() || h != window_get_height()) window_set_size(w, h);
    }
    if (w < 1 || h < 1) return;
    // the GUI is fitted to the application surface's shape, so that has to follow the window
    if (surface_exists(application_surface) && (surface_get_width(application_surface) != w || surface_get_height(application_surface) != h)) surface_resize(application_surface, w, h);
    if (w >= h) {
        d.h = 720;
        d.w = round(720 * w / h);
    }
    else {
        d.w = 540;
        d.h = round(540 * h / w);
    }
    display_set_gui_size(d.w, d.h);
    var x0 = d.mx, y0 = d.my;
    d.mx = device_mouse_x_to_gui(0);
    d.my = device_mouse_y_to_gui(0);
    d.moved = point_distance(x0, y0, d.mx, d.my) > 1 || device_mouse_check_button(0, mb_left) ? 0 : d.moved + delta_time / 1000000;
    d.pressed = device_mouse_check_button_pressed(0, mb_left);
    d.held = device_mouse_check_button(0, mb_left);
}

function demo_draw() {
    var d = global.demo, s = d.scene, dt = min(0.1, delta_time / 1000000), over = false, i;
    if (s.problem != "") {
        demo_text(20, 40, "The dragon did not load: " + s.problem, c_red);
        return;
    }
    if (!s.ready) {
        if (!dragonbones_is_ready(s.data) || sprite_get_width(s.lean) < 2) {
            demo_text(d.w / 2, d.h / 2, "Loading...", c_white, 2, fa_center);
            return;
        }
        s.start();
    }
    for (i = 0; i < array_length(d.buttons); i++) if (point_in_rectangle(d.mx, d.my, d.buttons[i][0], d.buttons[i][1], d.buttons[i][0] + d.buttons[i][2], d.buttons[i][1] + d.buttons[i][3])) over = true;
    var u = d.h / 720, z = clamp(d.w / u / 860, 0.42, 1);
    if (s == d.flight) z = clamp(d.w / u / 1180, 0.42, 1);
    s.cam = [640, 360 + 60 * (1 - z), z];
    if (s == d.flight) s.alone = d.moved > 6;
    s.play(dt, (d.mx - d.w / 2) / u / z + s.cam[0], (d.my - d.h / 2) / u / z + s.cam[1], d.held && !over);
    s.draw(d.w, d.h, window_get_height() / d.h * demo_sharp());
    d.buttons = [];
    var fly = s == d.flight, w = min(120, (d.w - 54) / (fly ? 6 : 5)), y0 = d.h - 60, free = fly || s.state == "calm" || s.state == "flap";
    if (demo_button(12, y0, w, 46, fly ? "bones" : "grids", s.grid_view, "B")) s.grid_view = !s.grid_view;
    if (demo_button(18 + w, y0, w, 46, "skin", false, "S")) s.change((s.skin + 1) mod 3);
    if (demo_button(24 + w * 2, y0, w, 46, "roar", false, "R") && free) s.say("roar");
    if (!fly && demo_button(30 + w * 3, y0, w, 46, "wings", s.state == "flap", "W") && free) s.say(s.state == "flap" ? "calm" : "flap");
    if (demo_button(fly ? 30 + w * 3 : 36 + w * 4, y0, w, 46, fly ? "close up" : "fly", false, "C")) demo_scene(fly ? "wall" : "flight");
    static shown = 0;           // which of the shows
    if (fly && demo_button(36 + w * 4, y0, w, 46, "next show", shown > 0, "N")) {
        shown = (shown + 1) mod array_length(demo_show_names());
        demo_show(s, demo_show_names()[shown][0]);
    }
    var tip = fly ? (d.moved > 6 ? "It flies by itself. Move to steer, hold for fire." : "Beacons lit: " + string(s.lit)) : "Move: it looks at you.  Hold: fire.";
    if (fly && shown > 0) tip = demo_show_names()[shown][1];
    if (s.see > 0) tip = fly ? string(s.data.armatures[0].bone_count) + " bones, one mesh for tail, body and neck" : string(s.data.armatures[0].bone_count - 5) + " bones, 5 surfaces";
    var wide = d.w > d.h, space = wide ? d.w - (fly ? 6 : 5) * (w + 6) - 40 : d.w - 28;
    demo_text(d.w - 14, wide ? y0 + 23 : y0 - 28, tip, c_white, min(1.25, space / (string_length(tip) * 9)), fa_right);
    demo_text(d.w - 12, 26, string(round(fps)) + " fps", c_white, 1.1, fa_right);
}

// ---- the film -------------------------------------------------------------------------------------

/// Unattended: writes the film's pictures, or with `quick` one in 15.
function demo_film_draw(quick) {
    static f = 0;
    static out = -1;
    static inside = environment_get_variable("DRAGONBONES_RUN") == "inside" || environment_get_variable("DRAGONBONES_RUN") == "insidequick";
    if (inside) demo_scene(f < 450 ? "flight" : "wall");
    var s = global.demo.scene;      // the flight, or with DRAGONBONES_RUN=wallfilm the wall
    if (s.problem != "") {
        show_debug_message("ERROR in the film: " + s.problem);
        game_end();
        return;
    }
    if (!dragonbones_is_ready(s.data)) return;
    if (f >= (inside ? 900 : 720)) {
        game_end();
        return;
    }
    repeat (quick ? 15 : 1) {
        if (inside) {
            s = demo_scene(f < 450 ? "flight" : "wall");
            if (!dragonbones_is_ready(s.data)) return;
            demo_film_inside(s, f / 30, 1 / 30);
        }
        else if (s == global.demo.flight) demo_film_flight(s, f / 30, 1 / 30);
        else demo_film(s, f / 30, 1 / 30);
        f++;
    }
    var h = quick ? 720 : 1080, w = h * 16 / 9;
    if (!surface_exists(out)) out = surface_create(w, h);
    surface_set_target(out);
    draw_clear(c_black);
    s.draw(w, h, 1);
    surface_reset_target();
    surface_save(out, "dragonbones_film" + string_replace_all(string_format(f, 4, 0), " ", "0") + ".png");
    draw_surface_stretched(out, 0, 0, display_get_gui_width(), display_get_gui_height());
}

/// The film of the wall: 24 seconds in steps of 1/30. It ends as it begins, with the wall alone.
function demo_film(s, t, dt) {
    var now = function(t, a) { return t >= a - 1 / 60 && t < a + 1 / 60; }, i, k;
    var ease = function(a, b, t) { var k = clamp((t - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
    if (now(t, 0)) {
        random_set_seed(5);
        s.start();
        s.next_bolt = 99;
    }
    if (now(t, 0.6)) s.say("rise");
    if (now(t, 4.0)) s.say("roar");
    // where it looks: [time, x, y]
    var look = [[0, 640, 300], [3.4, 640, 320], [6.4, 640, 300], [7.0, 1120, 330], [8.0, 1120, 330], [8.7, 150, 300], [9.6, 150, 300], [10.3, 420, 560], [10.9, 900, 90], [11.7, 640, 330], [12.2, 240, 420], [13.6, 1060, 420], [14.6, 640, 300], [15.4, 1100, 200], [16.4, 170, 200], [17.4, 900, 520], [18.4, 640, 320], [24, 640, 320]];
    for (i = 0; i < array_length(look) - 2 && t > look[i + 1][0]; i++) {}
    k = ease(look[i][0], look[i + 1][0], t);
    s.aim = [lerp(look[i][1], look[i + 1][1], k), lerp(look[i][2], look[i + 1][2], k)];
    s.burn = t > 12.0 && t < 14.3;
    if (now(t, 8.2)) s.bolt = 0.8;
    s.grid_view = t > 14.6 && t < 18.6;
    s.sweep = [-400 + 2000 * ease(17.6, 18.5, t), -400 + 2100 * ease(14.7, 15.8, t)];
    if (now(t, 18.4)) s.change(1);
    if (now(t, 19.7)) s.change(2);
    if (now(t, 21.0)) s.change(0);
    if (now(t, 22.2)) s.say("sink");
    // the camera: place and size at some moments, with soft moves between
    var c = [[0, 640, 420, 1.12], [1.4, 640, 420, 1.12], [3.6, 640, 372, 0.98], [6.0, 640, 366, 0.98], [7.0, 640, 300, 1.55], [11.6, 640, 300, 1.55], [12.6, 640, 380, 1.0], [14.4, 640, 372, 1.0], [15.6, 640, 310, 1.40], [17.6, 640, 310, 1.40], [18.8, 640, 366, 0.98], [22.3, 640, 366, 0.98], [23.6, 640, 420, 1.12], [24, 640, 420, 1.12]];
    for (i = 0; i < array_length(c) - 2 && t > c[i + 1][0]; i++) {}
    k = ease(c[i][0], c[i + 1][0], t);
    s.cam = [lerp(c[i][1], c[i + 1][1], k), lerp(c[i][2], c[i + 1][2], k), lerp(c[i][3], c[i + 1][3], k)];
    s.update(dt);
}
