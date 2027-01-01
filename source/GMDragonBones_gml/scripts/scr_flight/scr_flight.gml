// The first scene of the demo: the dragon flies to the right with a knight on its back and lights the beacons on the towers. The files are made by
// tools/character/make_flyer.py. Dragon, knight and tower are three characters of one file; the knight is an armature inside the dragon.

#macro FL_SIZE 0.60        // the dragon
#macro FL_TOWER 0.78       // the towers
#macro FL_SPEED 300        // units a second

function FlightScene() : DragonScene("flyer") constructor
{
    p_land = uniform(shd_demo_land, ["time", "row", "tint", "glow", "glow_tint"]);
    towers = []; way = 0; lit = 0; alone = true;
    show = undefined;           // one of the shows of scr_shows, or undefined: the flight from beacon to beacon
    horizon = [[0.23, 0.32, 0.72], [0.86, 0.34, 0.13], [0.56, 0.23, 0.70]];       // a cold night for the red dragon, a warm evening for the blue one

    static start = function()
    {
        dragon = dragonbones_create(data, -500, 300, "flyer");
        dragon.xscale = FL_SIZE;
        dragon.yscale = FL_SIZE;
        dragonbones_play(dragon, "steer", 0, 0, 2);
        dragonbones_play(dragon, "glide", 0, 0);
        dragonbones_on(dragon, "event", method(self, function(_ch, _e)
        {
            if (_e.name == "roar") { ring = 0.001; shake = 1; bolt = 1; }
        }));
        state = "fly"; clock = 0; roar_left = 0;
        skin = 0; new_skin = -1; cut = 0;
        place = [-500, 250]; speed = [0, 0]; aim = [760, 330]; tilt = 0; nod = 0; mouth = 0; blink = 0; next_blink = 2; climb = 0;
        puffs = []; sparks = []; heat = 0; burn = false; owed = 0; pace = 1;
        ring = -1; shake = 0; bolt = 0; next_bolt = 6; see = 0; grid_view = false; sweep = [-400, 1700];
        way = 0; lit = 0; towers = []; next_tower = 1180; number = 0;
        repeat (40) array_push(sparks, [random(1500), random(760), random_range(-20, 20), random_range(-30, -6), random_range(0.8, 2), 0, 9]);
        ready = true;
    };

    static say = function(_what)
    {
        if (_what != "roar" || roar_left > 0) return;
        roar_left = 2.2;
        dragonbones_play(dragon, "roar", 1, 0.15, 0, true);
        dragonbones_queue(dragon, "fly", 0, 0.35);
        knight("cheer");
    };

    /// What the knight inside the dragon plays.
    static knight = function(_what) { dragonbones_play_inside(dragon, "knight", _what, 0, 0.3); };

    static mouth_at = function() { return dragonbones_bone_get_position(dragon, "head", 205, 46); };
    static light_at = function() { return dragonbones_bone_get_position(dragon, "head", 300, 60); };

    static tower_add = function(_x, _top)
    {
        var _c = dragonbones_create(data, 0, _top, "tower");
        _c.xscale = FL_TOWER;
        _c.yscale = FL_TOWER;
        dragonbones_play(_c, "wind", 0, 0);
        dragonbones_update(_c, random(3));
        array_push(towers, { x: _x, top: _top, lit: 0, on: false, touch: 0, ch: _c, owed: 0 });
    };

    /// The next beacon that still waits, or undefined.
    static target = function()
    {
        for (var _i = 0; _i < array_length(towers); _i++) if (!towers[_i].on && towers[_i].x - way > dragon.x + 250) return towers[_i];
        return undefined;
    };

    /// It finds its own way: over the forest, down to each beacon, and lights it.
    static pilot = function()
    {
        var _t = target();
        burn = false;
        if (_t == undefined || _t.x - way > 1350) { aim = [900, 300 + 110 * sin(time * 0.7)]; return; }
        var _p = mouth_at(), _x = _t.x - way, _y = _t.top - 56, _far = _x - _p[0];
        burn = _far < 520 && _far > 40 && roar_left <= 0;
        // the tower comes nearer while the fire flies
        aim = [_x > 1100 ? 1000 : max(_x - max(0, _far) * 0.26, _p[0] + 40), _y];
    };

    static update = function(_dt)
    {
        var _i, _s, _k, _p, _t, _a;
        time += _dt;
        clock += _dt;
        roar_left = max(0, roar_left - _dt);
        way += FL_SPEED * pace * _dt;
        shake *= exp(-_dt * 1.8);
        bolt *= exp(-_dt * 6);
        next_bolt -= _dt;
        if (next_bolt < 0) { next_bolt = 5 + random(7); bolt = 0.7; }
        if (ring > 0) { ring += _dt * 0.95; if (ring > 1.6) ring = -1; }
        // towers come from the right, and leave
        if (next_tower - way < 1900)
        {
            tower_add(next_tower, [470, 540, 430, 510, 580, 450][number mod 6]);
            next_tower += [760, 620, 820, 560, 700, 900][number mod 6];
            number++;
        }
        while (array_length(towers) && towers[0].x - way < -700) { dragonbones_destroy(towers[0].ch); array_delete(towers, 0, 1); }
        // it flies to a place from where it can reach what the pointer shows
        _t = [clamp(aim[0] - 470, 230, 640), clamp(aim[1] - 120, 205, 420)];
        for (_i = 0; _i < 2; _i++)
        {
            speed[_i] += ((_t[_i] - place[_i]) * 7 - speed[_i] * 4.4) * _dt;
            place[_i] += speed[_i] * _dt;
        }
        climb += (speed[1] - climb) * (1 - exp(-_dt * 5));
        tilt += (clamp(climb * 0.085, -24, 26) - tilt) * (1 - exp(-_dt * 6));
        dragon.x = place[0];
        dragon.y = place[1];
        dragon.angle = -tilt;
        if (roar_left <= 0)
        {
            var _now = dragonbones_get_animation(dragon), _want = climb > 55 ? "glide" : (climb < 25 ? "fly" : _now);
            if (_want != _now) dragonbones_play(dragon, _want, 0, _want == "glide" ? 0.45 : 0.3);
            dragonbones_set_speed(dragon, _want == "fly" ? clamp(1 - climb * 0.004, 0.9, 1.7) : 1, 0);
            knight(burn || see > 0 ? "cheer" : "ride");
        }
        // the head looks along the way to the pointer
        _p = dragonbones_bone_get_position(dragon, "head");
        _a = clamp(-angle_difference(point_direction(_p[0], _p[1], aim[0], aim[1]), 0), -46, 46);
        nod += (clamp((_a - tilt) / 44, -1, 1) - nod) * (1 - exp(-_dt * 8));
        next_blink -= _dt;
        if (next_blink < 0) { next_blink = 1.8 + random(3); blink = 1; }
        blink = max(0, blink - _dt * 5);
        var _open = 0.06 + 0.05 * sin(time * 2.2);
        if (roar_left > 0 && roar_left < 1.6 && roar_left > 0.35) _open = 1 - 0.08 * sin(time * 50);
        if (burn) _open = 0.82 + 0.08 * sin(time * 37);
        mouth += (_open - mouth) * (1 - exp(-_dt * 14));
        dragonbones_steer(dragon, "look", nod * 0.5 + 0.5);
        dragonbones_steer(dragon, "bend", clamp(climb * 0.0022, -0.5, 0.5) + 0.5);
        dragonbones_steer(dragon, "eye", clamp(_a / 40, -1, 1) * 0.5 + 0.5);
        dragonbones_steer(dragon, "mouth", mouth);
        dragonbones_steer(dragon, "blink", max(sin(blink * pi), burn ? 0.30 : 0));
        if (show != undefined) show.before(_dt);
        dragonbones_update(dragon, _dt);
        if (show != undefined) show.after(_dt);
        // fire
        heat += ((burn ? 1 : 0) - heat) * (1 - exp(-_dt * (burn ? 9 : 5)));
        if (burn && mouth > 0.4)
        {
            _p = mouth_at();
            _a = dragonbones_bone_get_angle(dragon, "head") - 13 * mouth;
            _a += clamp(angle_difference(point_direction(_p[0], _p[1], aim[0], aim[1]), _a), -34, 34);      // the tongue steers it a little
            owed += _dt * 105;
            while (owed >= 1)
            {
                owed--;
                _k = _a + random_range(-9, 9);
                _s = random_range(640, 980);
                array_push(puffs, [_p[0] + random_range(-8, 8), _p[1] + random_range(-6, 6), lengthdir_x(_s, _k), lengthdir_y(_s, _k), 0, random_range(0.46, 0.76), random(1), random_range(-160, 160), random(360), 0.78]);
            }
            if (random(1) < _dt * 60) array_push(sparks, [_p[0], _p[1], lengthdir_x(700, _a) * random_range(0.5, 1.2), lengthdir_y(700, _a) + random_range(-160, 160), random_range(1.2, 3), 0, random_range(0.5, 1.2)]);
        }
        for (_i = array_length(towers) - 1; _i >= 0; _i--)
        {
            _t = towers[_i];
            dragonbones_update(_t.ch, _dt);
            _t.lit += ((_t.on ? 1 : 0) - _t.lit) * (1 - exp(-_dt * 4));
            _t.ch.x = _t.x - way;
            if (!_t.on) continue;
            _t.owed += _dt * 26;
            while (_t.owed >= 1)
            {
                _t.owed--;
                array_push(puffs, [_t.x - way + random_range(-24, 24), _t.top - 44 + random_range(-6, 6), -FL_SPEED * pace, random_range(-190, -110), 0, random_range(0.5, 0.95), random(1), random_range(-90, 90), random(360), 0.36]);
            }
            if (random(1) < _dt * 9) array_push(sparks, [_t.x - way + random_range(-24, 24), _t.top - 60, -FL_SPEED * pace + random_range(-40, 40), random_range(-330, -160), random_range(1.2, 2.6), 0, random_range(0.8, 1.8)]);
        }
        for (_i = array_length(puffs) - 1; _i >= 0; _i--)
        {
            _s = puffs[_i];
            _s[4] += _dt / _s[5];
            if (_s[4] >= 1) { array_delete(puffs, _i, 1); continue; }
            _s[0] += _s[2] * _dt * (_s[2] > 0 ? 1.25 - 0.6 * _s[4] : 1);
            _s[1] += (_s[3] * (1.25 - 0.6 * _s[4]) - 150 * _s[4] * _s[4]) * _dt;
            _s[8] += _s[7] * _dt;
            if (_s[2] < 0 || _s[4] < 0.2) continue;
            // the fire of the dragon lights what it touches
            for (_k = 0; _k < array_length(towers); _k++)
            {
                _t = towers[_k];
                if (_t.on || point_distance(_s[0], _s[1], _t.x - way, _t.top - 50) > 66) continue;
                _t.touch++;
                if (_t.touch < 5) continue;
                _t.on = true;
                lit++;
                shake = max(shake, 0.35);
                repeat (26) array_push(sparks, [_t.x - way, _t.top - 60, -FL_SPEED * pace + random_range(-260, 260), random_range(-420, -60), random_range(1.4, 3.4), 0, random_range(0.6, 1.5)]);
            }
        }
        for (_i = array_length(sparks) - 1; _i >= 0; _i--)
        {
            _s = sparks[_i];
            _s[1] += _s[3] * _dt;
            if (_s[6] < 9)
            {
                _s[0] += _s[2] * _dt;
                _s[3] += 260 * _dt;
                _s[6] -= _dt;
                if (_s[6] <= 0) array_delete(sparks, _i, 1);
                continue;
            }
            _s[0] -= FL_SPEED * pace * _dt * (0.5 + _s[4] * 0.5);
            if (_s[0] < -160) { _s[0] = 1450 + random(100); _s[1] = random(760); }
        }
        if (new_skin >= 0)
        {
            cut += _dt * 1050;
            if (cut > 1340) { skin = new_skin; new_skin = -1; dragonbones_set_skin(dragon, skins[skin]); }
        }
        if (!hold_see) see = clamp(see + (grid_view ? _dt : -_dt) * 1.6, 0, 1);
    };

    /// A row of forest. _by: how fast it passes, 1 is as fast as the towers.
    static land = function(_by, _ground, _size, _near)
    {
        var _g = [0, 0, 300, 0], _i, _t;
        for (_i = 0; _i < array_length(towers); _i++) if (towers[_i].lit > _g[3] * 0.98) { _t = towers[_i]; _g = [_t.x - way, _t.top + 60, 260, _t.lit]; }
        shader_set(shd_demo_land);
        shader_set_uniform_f(p_land.time, time);
        shader_set_uniform_f(p_land.row, way * _by, _ground, _size, _near);
        shader_set_uniform_f_array(p_land.tint, tint(horizon));
        shader_set_uniform_f(p_land.glow, _g[0], _g[1], _g[2], _g[3] * (0.85 + 0.15 * sin(time * 23)));
        shader_set_uniform_f_array(p_land.glow_tint, hot[0]);
        quad(-500, _ground - 330 * _size, 1900, 1200);
        shader_reset();
    };

    static draw_towers = function()
    {
        shader_set(shd_demo_lit);
        texture_set_stage(p_lit.lean, sprite_get_texture(lean, 0));
        shader_set_uniform_f_array(p_lit.fire_tint, hot[0]);
        shader_set_uniform_f_array(p_lit.tint, tint(horizon));
        shader_set_uniform_f(p_lit.cut, 0, 0, 0, 0);
        shader_set_uniform_f(p_lit.sweep, -9000, -8000, 0, 0);
        for (var _i = 0; _i < array_length(towers); _i++)
        {
            var _t = towers[_i];
            shader_set_uniform_f(p_lit.set, 0, bolt, 1.0 + 0.25 * sin(time * 9 + _i * 2) * _t.lit, 0.86);
            shader_set_uniform_f(p_lit.fire, _t.x - way, _t.top - 70, 170, _t.lit * (2.4 + 0.35 * sin(time * 29 + _i) + 0.2 * sin(time * 47)));
            dragonbones_draw(_t.ch);
        }
        shader_reset();
    };

    static paint = function()
    {
        var _t = tint(horizon);
        draw_set_colour(c_white);
        draw_set_alpha(1);
        gpu_set_blendenable(false);
        shader_set(shd_demo_sky);
        shader_set_uniform_f(p_sky.time, time);
        shader_set_uniform_f(p_sky.moon, 850, 235, 190, bolt);
        shader_set_uniform_f_array(p_sky.tint, _t);
        shader_set_uniform_f(p_sky.scroll, way + 1);
        quad(-500, -700, 1900, 1200);
        shader_reset();
        gpu_set_blendenable(true);
        gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha);
        land(0.42, 655, 0.62, 0.25);
        draw_towers();
        land(1, 745, 1.05, 0.62);
        if (see > 0) land(1.7, 850, 1.7, 1);       // behind the sheet; the one in front fades
        if (see > 0) draw_sheet(way);
        if (show != undefined) show.paint_behind();
        draw_dragon(new_skin >= 0 ? 1 : 0);
        if (new_skin >= 0)
        {
            dragonbones_set_skin(dragon, skins[new_skin]);
            draw_dragon(-1);
            dragonbones_set_skin(dragon, skins[skin]);
        }
        if (see > 0) draw_grids();
        draw_set_alpha(1 - see);
        if (see < 1) land(1.7, 850, 1.7, 1);
        draw_set_alpha(1);
        if (show != undefined) show.paint();
        draw_sparks();
        draw_fire();
    };

    static play = function(_dt, _mx, _my, _held)
    {
        if (show != undefined) show.pilot(alone, _mx, _my, _held);
        else if (alone) pilot();
        else
        {
            aim = [_mx, _my];
            burn = _held && roar_left <= 0;
        }
        if (alone && clock > 17) { clock = 0; say("roar"); }
        update(_dt);
    };
}

/// The film of the flight: 24 seconds in steps of 1/30.
function demo_film_flight(s, t, dt) {
    var now = function(t, a) { return t >= a - 1 / 60 && t < a + 1 / 60; }, i, k;
    var ease = function(a, b, t) { var k = clamp((t - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
    if (now(t, 0)) {
        random_set_seed(5);
        s.start();
        s.next_bolt = 99;
        s.next_tower = 1250;
    }
    s.pilot();
    if (t < 0.6) s.place = [-520, 330];
    if (now(t, 9.0)) s.say("roar");
    s.grid_view = t > 13.2 && t < 17.0;
    s.sweep = [-400 + 2000 * ease(16.0, 17.0, t), -400 + 2100 * ease(13.3, 14.4, t)];
    if (now(t, 17.0)) s.change(1);
    if (now(t, 18.6)) s.change(2);
    if (now(t, 20.2)) s.change(0);
    if (t > 22.3) {
        s.burn = false;
        s.aim = [1100, 60];
        s.place[0] += dt * 1500 * ease(22.3, 24, t);
        s.place[1] -= dt * 420 * ease(22.3, 24, t);
    }
    var c = [[0, 640, 380, 0.94], [2.2, 640, 380, 0.94], [4.2, 560, 330, 1.16], [6.4, 640, 380, 0.96], [8.2, 640, 330, 1.05], [9.4, 640, 270, 1.5], [10.8, 640, 270, 1.5], [12.4, 640, 370, 0.98], [14.0, 540, 330, 1.22], [16.6, 540, 330, 1.22], [18.2, 640, 370, 0.98], [24, 640, 370, 0.98]];
    for (i = 0; i < array_length(c) - 2 && t > c[i + 1][0]; i++) {}
    k = ease(c[i][0], c[i + 1][0], t);
    s.cam = [lerp(c[i][1], c[i + 1][1], k), lerp(c[i][2], c[i + 1][2], k), lerp(c[i][3], c[i + 1][3], k)];
    s.update(dt);
}

/// The film of what is inside: 30 seconds. First the skeleton, then the lines, then the drawing; half and half, and the game. The flight for 15 seconds, then the wall.
function demo_film_inside(s, t, dt) {
    var now = function(t, a) { return t >= a - 1 / 60 && t < a + 1 / 60; }, i, k, c, fly = s == global.demo.flight;
    var ease = function(a, b, t) { var k = clamp((t - a) / (b - a), 0, 1); return k * k * (3 - 2 * k); };
    s.hold_see = true;
    if (fly) {
        if (now(t, 0)) {
            random_set_seed(5);
            s.start();
            s.next_bolt = 99;
            s.next_tower = 3560;
            s.place = [440, 300];
        }
        s.see = 1;
        s.grow = ease(-0.4, 2.8, t) * 0.999;
        s.web = -300 + 1700 * ease(3.0, 5.0, t);
        s.flesh = ease(4.4, 5.4, t);
        // the light line: everything inside, the game comes from the left; half and half; the game
        if (t < 9.6) s.sweep = [-400 + 2000 * ease(6.0, 7.6, t), 1700];
        else s.sweep = [-400, -400 + 960 * ease(9.4, 10.6, t) + 210 * sin((t - 10.6) * 2.0) * ease(10.6, 11.2, t) * (1 - ease(12.9, 13.5, t)) - 960 * ease(13.5, 14.4, t)];
        if (s.sweep[0] >= 1590 || s.sweep[1] <= -390) s.see = 0;
        if (now(t, 8.5)) s.next_tower = 99999;
        s.pilot();
        if (t < 7.6) { s.burn = false; s.aim = [940, 400 + 60 * sin(t * 1.5)]; }
        if (now(t, 11.9)) s.say("roar");
        c = [[0, 480, 300, 1.32], [3.0, 480, 300, 1.32], [5.2, 560, 320, 1.16], [7.2, 640, 370, 0.98], [9.6, 640, 370, 0.98], [11.0, 600, 320, 1.16], [13.2, 600, 320, 1.16], [14.6, 640, 370, 0.98], [15, 640, 370, 0.98]];
    }
    else {
        if (now(t, 15)) {
            random_set_seed(8);
            s.start();
            s.next_bolt = 99;
            s.say("rise");
            repeat (120) s.update(dt);
            s.say("calm");
            repeat (30) s.update(dt);
        }
        s.see = 1;
        s.grow = ease(14.9, 16.4, t) * 0.999;
        s.web = -300 + 1900 * ease(16.0, 17.8, t);
        s.flesh = ease(17.6, 18.8, t);
        if (t < 23.0) s.sweep = [-400, 1700 - 2100 * ease(20.6, 22.2, t)];
        else s.sweep = [-400, -400 + 1040 * ease(23.0, 24.0, t) + 260 * sin((t - 24.0) * 1.9) * ease(24.0, 24.8, t) * (1 - ease(26.2, 26.8, t)) - 1040 * ease(26.8, 27.6, t)];
        if (s.sweep[1] <= -390) s.see = 0;
        var look = [[15, 640, 320], [16.8, 640, 320], [17.6, 1100, 300], [18.6, 1100, 420], [19.6, 180, 420], [20.6, 180, 220], [21.6, 640, 320], [23.4, 640, 320], [24.4, 1080, 300], [25.6, 200, 330], [26.6, 640, 320], [30, 640, 320]];
        for (i = 0; i < array_length(look) - 2 && t > look[i + 1][0]; i++) {}
        k = ease(look[i][0], look[i + 1][0], t);
        s.aim = [lerp(look[i][1], look[i + 1][1], k), lerp(look[i][2], look[i + 1][2], k)];
        if (now(t, 27.4)) s.say("roar");
        if (now(t, 22.4)) s.blink = 1;
        c = [[15, 640, 330, 1.22], [17, 640, 320, 1.30], [19, 640, 300, 1.55], [21, 640, 300, 1.55], [22.6, 640, 330, 1.25], [23.8, 640, 330, 1.25], [27, 640, 330, 1.25], [28.4, 640, 366, 1.0], [30, 640, 366, 1.0]];
    }
    for (i = 0; i < array_length(c) - 2 && t > c[i + 1][0]; i++) {}
    k = ease(c[i][0], c[i + 1][0], t);
    s.cam = [lerp(c[i][1], c[i + 1][1], k), lerp(c[i][2], c[i + 1][2], k), lerp(c[i][3], c[i + 1][3], k)];
    s.update(dt);
}
