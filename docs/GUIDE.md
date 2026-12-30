# Guide

How to use GMDragonBones, from the first character to a crowd. [API.md](API.md) has every function.

## 1. Getting a character into the game

In LoongBones or DragonBones Pro, export the project as **JSON** with a **texture atlas**. You get three files:

| File | What it is |
|---|---|
| `hero_ske.json` | bones, skins, animations |
| `hero_tex.json` | where each picture is on the page |
| `hero_tex.png` | the page |

Add them to the project as *Included Files*, not as a sprite. Keep their names in lower case: GameMaker renames included files on some platforms.

```gml
// Create event of a controller: load each file once
global.hero_data = dragonbones_load("hero_ske.json");
if (global.hero_data == undefined) show_debug_message(dragonbones_get_error());

// Create event of the player
hero = dragonbones_create(global.hero_data, x, y);
dragonbones_play(hero, "idle");

// Step
hero.x = x;
hero.y = y;
dragonbones_update(hero);

// Draw
dragonbones_draw(hero);

// Clean Up
dragonbones_destroy(hero);
```

A hundred enemies share one loaded file: load once, create a hundred characters.

- **Several pages.** `hero_tex_0.json`, `hero_tex_1.json`... are found by themselves. For other names, pass a list: `dragonbones_load("hero_ske.json", ["body_tex.json", "hats_tex.json"])`.
- **A character inside another**, such as a rider or a weapon with moving parts, moves along by itself. `dragonbones_play_inside(ch, "rider", "cheer")` tells the one in slot "rider" what to play.
- **Several characters in one file.** The first armature is used, or name one: `dragonbones_create(data, x, y, "knight")`. `dragonbones_get_armatures(data)` lists them.
- **Files you downloaded or unpacked.** `dragonbones_load_buffer` and `dragonbones_load_string` take the text and the pages as sprites.
- **In a browser** the page arrives a moment later. Drawing before that shows nothing. `dragonbones_is_ready(data)` says when it is there.
- **What was left out** of a file is in `dragonbones_get_warnings(data)`. Look at it once for each new file.

When the game no longer needs a file, call `dragonbones_free(data)`.

## 2. Place, size and colour

```gml
hero.x = 300;        hero.y = 500;      // the origin of the armature, usually between the feet
hero.xscale = -1;    hero.yscale = 1;   // -1 looks the other way
hero.angle = 15;                        // degrees, counter-clockwise
hero.colour = c_red; hero.alpha = 0.5;
```

## 3. Animations

```gml
dragonbones_play(hero, "run");                   // a loop, faded in over 0.15 s
dragonbones_play(hero, "jump", 1);               // one round, stays on its last frame
dragonbones_queue(hero, "idle");                 // then this
dragonbones_play_once(hero, "shoot");            // over the rest, on track 1, then it fades out by itself
```

Call `dragonbones_play(hero, "run")` in every Step if that is easier: asking again for the loop that is playing changes nothing.

**Tracks.** Track 0 moves the whole body. An animation on a higher track changes only what it has keys for, so "shoot" on track 1 works while running.
`dragonbones_set_weight` sets how strongly a track counts. `dragonbones_stop(hero, 1, 0.2)` fades one out.

**Time.** `dragonbones_update(hero)` uses the real time since the last step, so a character moves equally fast at 30, 60 and 120 fps.
Pass your own number of seconds for slow motion or a pause, or use `dragonbones_set_speed`.

## 4. Steering: a head that follows the pointer

An animation can be made of others (an *animation tree*). The game can then hold each of those anywhere between its start (0) and its end (1):

```gml
dragonbones_play(dragon, "look", 0, 0, 1);                // a tree of "turn_x", "turn_y", "mouth" and "blink"

// Step
dragonbones_steer(dragon, "turn_x", clamp(mouse_x / room_width, 0, 1));
dragonbones_steer(dragon, "turn_y", clamp(mouse_y / room_height, 0, 1));
dragonbones_steer(dragon, "mouth", shouting ? 1 : 0);
dragonbones_update(dragon);
```

Their movements add up. With *surfaces* (grids that bend the pictures on them) the head turns as if it were solid: that is how the dragon on the demo's wall works.
`tools/character/make_dragon.py` shows every step of making such a file by code.

An animation that blends others by one value (a *1D blend*, such as walk to run) takes that value from `dragonbones_set_parameter(hero, value)`, or from `dragonbones_steer` when it is inside a tree.

## 5. Events

```gml
dragonbones_on(hero, "event", function(ch, e) {
    if (e.name == "step") audio_play_sound(snd_step, 1, false);
});
dragonbones_on(hero, "complete", function(ch, e) { show_debug_message(e.name + " has ended"); });
```

Kinds: `event` and `sound` (as marked in an animation), `start`, `loop` (a round is over), `complete` (all its rounds), `end` (it left its track).
The function runs inside `dragonbones_update`, after the pose is done. No event is lost on a slow frame. You may play, change or destroy the character in it.

## 6. Changing clothes

```gml
dragonbones_set_skin(hero, "knight");
dragonbones_set_skin(hero, ["armour", "party_hat"]);             // mixed; the later ones win
dragonbones_set_display(hero, "weapon", "axe");                  // one slot, whatever the animation says
dragonbones_clear_display(hero, "weapon");                       // back to the animation
dragonbones_set_slot_colour(hero, "shirt", c_aqua);
```

## 7. Moving bones by code

```gml
dragonbones_bone_look_at(hero, "head", mouse_x, mouse_y);              // a bone points at a place
dragonbones_bone_set_position(hero, "hand_target", mouse_x, mouse_y);  // an IK target: the arm follows
dragonbones_bone_set_angle(hero, "turret", 90);
dragonbones_bone_adjust(hero, "torso", -10);                           // added to the animation
dragonbones_bone_release(hero, "head");                                // back to the animation
```

These stay until you release them, and they work before IK. Call them before `dragonbones_update`.

## 8. Things on bones

```gml
var muzzle = dragonbones_bone_get_position(hero, "gun", 40);       // 40 units along the bone: [x, y]
instance_create_layer(muzzle[0], muzzle[1], "Shots", obj_shot, { direction: dragonbones_bone_get_angle(hero, "gun") });

dragonbones_attach_instance(hero, "hand", shield);                 // an instance follows a bone
flag = dragonbones_attach_sprite(hero, "back", spr_flag);          // a sprite drawn between the slots
flag.angle = 20;
```

## 9. Hits

Draw *bounding boxes* in the editor: simple shapes that follow the bones.

```gml
var where = dragonbones_hit_line(enemy, shot_x1, shot_y1, shot_x2, shot_y2);   // "head", "body", or ""
if (where == "head") damage *= 2;
```

`dragonbones_hit_point` and `dragonbones_hit_circle` do the same for a point and a circle. Without hit areas, `dragonbones_slot_at` and
`dragonbones_point_in_slot` use the drawings themselves, and `dragonbones_get_bounds` gives the rectangle around everything.

## 10. Drawing many

```gml
dragonbones_batch_begin();
with (obj_enemy) dragonbones_batch_add(body);
dragonbones_batch_end();                                           // characters on one page: one draw call
```

For real crowds, record an animation once and draw the recording. It has no events, mixing or moving of bones, and costs almost nothing:

```gml
walk = dragonbones_clip_create(data, "walk");
dragonbones_clip_begin();
for (var i = 0; i < 500; i++) dragonbones_clip_draw(walk, time + offset[i], px[i], py[i]);
dragonbones_clip_end();
```

`dragonbones_update(ch, dt, false)` skips the pose of a character that nobody sees; its events still come.

**Your own shader.** Set it before `dragonbones_draw`, and it gets ordinary sprite vertices (position, colour, texture coordinate). The colours that animations *add* are lost then, as a sprite vertex has no place for them.

## 11. When something looks wrong

- Nothing is drawn: is `dragonbones_load` undefined? Then read `dragonbones_get_error()`. In a browser, wait for `dragonbones_is_ready`.
- A part is missing: `dragonbones_get_warnings(data)`.
- `dragonbones_draw_debug(hero)` shows the bones, grids, hit areas and paths.
- Thin lines round the parts: leave 2 pixels between pictures when you export the atlas.
