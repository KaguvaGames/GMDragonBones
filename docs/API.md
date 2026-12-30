# Every function

Written from the comments in the source by `tools/gen_api.py`. `name = value` is what you get when you leave that argument out.
The [guide](GUIDE.md) shows how they work together.

Functions that can fail return `false` or `undefined` and never stop the game; `dragonbones_get_error()` then gives the reason as a sentence.

## Loading

### `dragonbones_load(json_file, atlas_file = undefined)`

Loads a file with its atlas and pictures. Returns the data, or undefined (see dragonbones_get_error). Without a second name the atlas is the file with _tex.json instead of _ske.json.
When the pictures are on several pages, pass a list of atlas files.

### `dragonbones_load_string(json, atlas, pages)`

Loads from text. `atlas` is the text of the atlas, or a list of them, or undefined when it is inside the file. `pages` is the folder of the pictures, one sprite, or a list with a sprite for each atlas.

### `dragonbones_load_buffer(json_buffer, atlas_buffer, pages)`

Loads from buffers that hold the two JSON files. The buffers stay yours.

### `dragonbones_is_ready(data)`

Whether the pictures have arrived. In a browser that takes a moment; elsewhere it is true at once. Drawing before that shows nothing.

### `dragonbones_free(data)`

Frees the data and the pictures it loaded (not sprites that you passed in). Its characters and clips can't be used after this.

### `dragonbones_get_warnings(data)`

Things in the file that were left out or are drawn in another way, as a list of sentences.

### `dragonbones_get_armatures(data)`

Names of the armatures (characters) in the file.

### `dragonbones_get_animations(data, armature = undefined)`

Names of the animations. Without an armature's name: of the first one.

### `dragonbones_get_skins(data, armature = undefined)`

Names of the skins.

### `dragonbones_get_bones(data, armature = undefined)`

Names of the bones, parents first.

### `dragonbones_get_slots(data, armature = undefined)`

Names of the slots, in the order they are drawn at the start.

### `dragonbones_get_displays(data, slot, armature = undefined)`

Names of the displays that a slot can show, over all skins.

### `dragonbones_get_duration(data, animation, armature = undefined)`

Length of an animation in seconds, or -1.

### `dragonbones_get_format(data)`

The format version written in the file, such as "5.5".

## Characters and animations

### `dragonbones_create(data, x, y, armature = undefined, skin = undefined)`

Makes a character. Any number can share the same data. Without an armature's name it is the first one in the file.

### `dragonbones_play(ch, animation, times = 0, mix = 0.15, track = 0, restart = false)`

Plays an animation on a track. Fades from what the track showed over `mix` seconds. `times` is how many rounds, 0 = for ever, -1 = as the file says. Asking again for the loop that is playing does nothing, unless `restart`.
Track 0 is the whole body; a higher track is laid over the lower ones and changes only what its animation moves.

### `dragonbones_play_once(ch, animation, track = 1, mix = 0.1)`

Plays an animation one time over the others, then fades out and frees the track: a shot, a wave, a hit.

### `dragonbones_play_inside(ch, slot, animation, times = 0, mix = 0.15, restart = false)`

Plays an animation of the character that a slot shows (an armature inside another: a rider, a weapon with moving parts). Asking again for the loop that is playing does nothing, unless `restart`.

### `dragonbones_queue(ch, animation, times = 0, mix = 0.15, track = 0)`

Plays an animation after the one that is playing: when that ends (a loop: at the end of its round). Several wait in line.

### `dragonbones_stop(ch, track = undefined, mix = 0)`

Stops a track, or every track when none is given. With `mix`, its influence fades out over that many seconds. The character keeps the pose it has when nothing else plays.

### `dragonbones_get_animation(ch, track = 0)`

Name of the animation on a track, or "".

### `dragonbones_get_time(ch, track = 0)`

Seconds into the animation on a track (a loop starts again at 0).

### `dragonbones_set_time(ch, time, track = 0)`

Jumps to a time in the animation, without firing the events on the way.

### `dragonbones_is_finished(ch, track = 0)`

Whether an animation that does not loop has reached its end (true as well when the track is empty).

### `dragonbones_set_speed(ch, factor, track = undefined)`

Speed of everything the character plays, 1 = as drawn. With a track: the speed of that track only, until it plays something else; there a negative speed plays backwards.

### `dragonbones_set_weight(ch, track, amount)`

How strongly a track counts, 0 to 1.

### `dragonbones_set_parameter(ch, value, track = 0)`

For animations that blend several others by a value, as LoongBones makes them: sets that value.

### `dragonbones_steer(ch, animation, value)`

Steers one of the animations that an animation is made of (a turn of the head, a blink, a mouth): 0 is its start and 1 its end. For one that blends others by a value, it is that value.
It counts whenever an animation that contains it plays, over what the file says. undefined gives it back.

### `dragonbones_hold_fades(ch, hold)`

With true, animations stand still while they fade from one to the next, as in the official runtime. The normal way is that both go on moving, so a run begins without a pause.

### `dragonbones_on(ch, kind, func)`

Calls func(character, info) when something happens. Kinds: "event" and "sound" (as marked in an animation), "start", "loop" (a round is over), "complete" (played all its rounds), "end" (left its track).
info has name, animation, track and armature; for events also time, bone, slot, ints, floats and strings. The pose is up to date when it runs. undefined removes it.

### `dragonbones_update(ch, dt = real time, pose = true)`

Moves a character on by `dt` seconds (the real time since the last step) and works out its pose.
With `pose` false the bones are not worked out, which is cheaper: for characters that nobody sees. Their events still come.

### `dragonbones_destroy(ch)`

Forgets a character: lets go of what was attached to it. Its memory is freed when nothing refers to it any more.

## Skins and slots

### `dragonbones_set_skin(ch, skin)`

Puts on a skin, or several at once as a list: the later ones win. Slots that none of them has come from the default skin.

### `dragonbones_set_display(ch, slot, display)`

Shows a display in a slot whatever the animation says, until dragonbones_clear_display. `display` is its name, or its number; "" or -1 shows nothing.

### `dragonbones_clear_display(ch, slot)`

Gives a slot back to the animations.

### `dragonbones_get_display(ch, slot)`

Name of the display a slot shows now, or "".

### `dragonbones_set_slot_colour(ch, slot, colour, alpha = 1)`

Tints a slot over what the animation does. White and 1 take the tint away.

## Bones

### `dragonbones_bone_get_position(ch, bone, along = 0, side = 0)`

Where a bone is in the room: [x, y]. `along` and `side` are a point in the bone's own space, in the units of the drawing.

### `dragonbones_bone_get_angle(ch, bone)`

Direction of a bone in the room, in GameMaker's degrees (0 right, 90 up).

### `dragonbones_bone_get_scale(ch, bone)`

Size of a bone in the room: [along it, across it]. The second is negative when it is mirrored.

### `dragonbones_bone_set_position(ch, bone, x, y, mix = 1)`

Holds a bone at a place in the room. It works from the next update, before IK, so a foot or hand target pulls its limb along. `mix` 0 to 1 mixes with the animation.

### `dragonbones_bone_set_angle(ch, bone, direction, mix = 1)`

Turns a bone to a direction in the room.

### `dragonbones_bone_look_at(ch, bone, x, y, mix = 1, offset = 0)`

Points a bone at a place in the room. `offset` is added in degrees, for a bone that does not point where it looks.

### `dragonbones_bone_adjust(ch, bone, degrees, xscale = 1, yscale = 1)`

Adds to what the animation does: degrees counter-clockwise (as drawn), and factors for the size.

### `dragonbones_bone_release(ch, bone = undefined)`

Gives a bone back to the animations. Without a bone: all of them.

### `dragonbones_attach_instance(ch, bone, instance, along = 0, side = 0, turn = true)`

Keeps an instance on a bone: after each update its x and y are set, and its image_angle when `turn` is true.

### `dragonbones_detach_instance(ch, instance)`

Lets an attached instance go. A destroyed instance is let go by itself.

### `dragonbones_attach_sprite(ch, slot, sprite, image = 0, x = 0, y = 0, xscale = 1, yscale = 1, angle = 0)`

Draws a sprite with the character, right after a slot, in the place of that slot's bone. Returns a struct whose fields you can change: sprite, image, x, y, xscale, yscale, angle, colour, alpha.

### `dragonbones_detach_sprite(ch, attached)`

Takes an attached sprite away again: pass what dragonbones_attach_sprite returned.

## Shapes and hits

### `dragonbones_hit_point(ch, x, y, slot = undefined)`

Name of the hit area at a place in the room, or "". With `slot`, only that slot's area counts.

### `dragonbones_hit_line(ch, x1, y1, x2, y2, slot = undefined)`

Name of the hit area that a line from (x1, y1) to (x2, y2) touches, or "": for fast shots.

### `dragonbones_hit_circle(ch, x, y, radius, slot = undefined)`

Name of the hit area that a circle touches, or "".

### `dragonbones_get_shape(ch, slot)`

Corners of the hit area or path that a slot shows, in the room: [x, y, x, y, ...], or undefined.

### `dragonbones_point_in_slot(ch, slot, x, y)`

Whether the drawing in a slot covers a place in the room (the shape of its mesh or the rectangle of its picture, not its pixels). In a slot that shows an armature: whether any of its drawings do.

### `dragonbones_slot_at(ch, x, y)`

Name of the topmost slot whose drawing covers a place in the room, or "".

### `dragonbones_get_bounds(ch)`

The rectangle around everything that is drawn: { left, top, right, bottom }, or undefined when nothing is.

## Drawing

### `dragonbones_draw(ch)`

Draws one character at its place in the room.

### `dragonbones_batch_begin()`

Starts a batch: characters added until dragonbones_batch_end go out together, in as few draw calls as their pictures allow.
If a shader is set, it is used: it gets ordinary sprite vertices. Without one, the player's own shader draws all blend modes and the colours that animations add.

### `dragonbones_batch_add(ch)`

Adds a character to the batch.

### `dragonbones_batch_end()`

Sends what is left and puts the drawing settings back. Returns the number of draw calls the batch took.

### `dragonbones_draw_debug(ch, colour = c_lime)`

Draws the bones, surfaces, hit areas and paths of a character, to see what it is made of.

## Recorded clips, for crowds

### `dragonbones_clip_create(data, animation, armature = undefined, skin = undefined, fps = 30, own_shader = false)`

Records an animation as ready-made frames, for crowds: drawing a recorded character costs almost nothing, however many bones it has.
A recorded clip has no events, no mixing and no moving of bones. Returns the clip, or undefined. Free it with dragonbones_clip_free.
With `own_shader` true the clip is for a shader of the game, which must then be set when it is drawn.

### `dragonbones_clip_begin()`

Call before drawing many clips, and dragonbones_clip_end after them: the shader is then set once for all of them.

### `dragonbones_clip_end()`

Ends what dragonbones_clip_begin started.

### `dragonbones_clip_draw(clip, time, x, y, xscale = 1, yscale = 1, angle = 0, colour = c_white, alpha = 1, loop = true)`

Draws a recorded clip as it is `time` seconds after its start.

### `dragonbones_clip_free(clip)`

Frees the memory of a recorded clip.
