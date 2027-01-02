# GMDragonBones

Plays 2D skeleton characters in GameMaker: the JSON files of [LoongBones](https://loongbones.app) and DragonBones Pro, with their bones, meshes, IK, surfaces, skins,
events and animation trees. Written in GML: nothing to install, the same on every platform.

GMDragonBones is compatible with DragonBones. It is not made or endorsed by the DragonBones team.

```gml
// Create
data = dragonbones_load("hero_ske.json");          // hero_ske.json, hero_tex.json and hero_tex.png are included files
hero = dragonbones_create(data, x, y);
dragonbones_play(hero, "walk");

// Step
dragonbones_update(hero);

// Draw
dragonbones_draw(hero);
```

## When to use it

**A good choice for:**

- Characters you already have in DragonBones format, or that you draw in LoongBones.
- Heads that turn in a fake 3D: grids bend the drawing, and the game steers them. The dragon on the demo's wall follows the mouse that way.
- Characters that change clothes, aim at the mouse or react to hits on the head or body.
- Crowds of the same character, recorded once.

**Better with something else:**

- Characters made in Spine: GameMaker opens Spine files itself, with no extension.
- Small characters with a few frames: normal sprites are much lighter.
- If you have no editor yet, look at the prices first. LoongBones is a paid subscription after a 7-day trial. The old free DragonBones Pro is no longer offered by its makers.
  [Rigby2D](https://github.com/jaisurya-dev-art/rigby2d) is free, and GMSkelPlayer plays its files.

## Quick start

1. Copy the scripts `DragonBones`, `DragonBones_load`, `DragonBones_pose` and `DragonBones_draw` and the shader `shd_dragonbones` from
   `source/GMDragonBones_gml` into your project.
2. Export from the editor as JSON with a texture atlas, and add the files as Included Files, with lower-case names.
3. Use the code above.

[docs/GUIDE.md](docs/GUIDE.md) goes through everything with examples. [docs/API.md](docs/API.md) has every function.

## What it plays

JSON files of the formats **4.0 to 5.6**.

| In the file | Supported | Notes |
|---|---|---|
| Bones, with every way to inherit | yes | |
| Surfaces (grids that bend what is on them) | yes | also bones and other surfaces on a surface |
| Slots, draw order, z-index | yes | |
| Skins | yes | several at once |
| Pictures, meshes, weights, shared meshes | yes | |
| Mesh animation | yes | |
| Colours, multiplied and added | yes | |
| Blend modes: normal, add, multiply, screen, erase | yes | the others are drawn as normal, with a warning |
| Characters inside characters | yes | |
| Bounding boxes: rectangle, ellipse, polygon | yes | as hit areas |
| Paths and path constraints | yes | all modes |
| IK with one and two bones | yes | also animated |
| Animation trees and 1D blends | yes | the game can steer each part |
| Curves, steps and straight keys | yes | |
| Events, sounds and actions | yes | your game plays the sound |
| Atlas: several pages, rotated, trimmed | yes | |
| Binary `.dbbin` files | **no** | export as JSON |
| Masks | **no** | |

### Where it differs from the official runtime on purpose

Every bone, corner and colour is compared with what the official JavaScript runtime gives. In a few places that runtime has faults, so GMDragonBones does it another way
(`tools/reference/golden.mjs` has each change with its reason):

- A slot does not go dark while an animation with transparency or z-index fades in.
- Meshes don't jump back at the end of an animation while another one is mixed in, and colours finish their fade.
- An animation that fades out leaves the draw order and IK to the one that comes.
- IK and paths that count for less than 1 don't creep towards their target while nothing else moves.
- The second half of a path's points and the last piece of a closed path are used; bones past the end of an open path stay at its end.
- Both animations go on moving while one fades into the other. `dragonbones_hold_fades(ch, true)` gives the official way, where they stand still.

## Tested on

29 December 2026, GameMaker runtime 2024.14.4.268. The self-test plays 17 files (15 example characters of the DragonBones project and two made for this test, with every feature) and compares every bone,
corner, colour and event with what the official runtime gives. It also loads 11 broken and 19 damaged files, and checks playing, skins, bones, hit areas, drawing and recorded clips.

| Platform | Result | Where |
|---|---|---|
| Windows | 32835 passed, 0 failed | Windows 10 PC (31 December 2026) |
| macOS | 32835 passed, 0 failed | Mac mini (Apple chip) (31 December 2026) |
| Linux | 32835 passed, 0 failed | Ubuntu 24.04, virtual machine |
| HTML5 | 32835 passed, 0 failed | Microsoft Edge |
| Android | 32835 passed, 0 failed | real Pixel 9 (29 December 2026) |
| Android | 32835 passed, 0 failed | emulator, Android 15 |
| iOS | 32835 passed, 0 failed | real iPhone 13 (29 December 2026) |
| iOS | 32835 passed, 0 failed | simulator, iOS 27.2 |

The largest difference from the official runtime was 0.00015 of a value.

The demo's shows (key N) were added on 31 December 2026: since then the self-test ran again on Windows, macOS, Linux and HTML5 (the last two with the two free characters, 4582 checks), and the shows themselves were looked at on Linux and in Edge.

On 1 January 2027 the light shader of the demo was changed, because the Android emulator refused it and drew the flight without its relief, and 8 checks were added: every shader of the demo compiles. With the two free characters, Windows, macOS, HTML5 and the Android emulator passed 4590 checks, with 0 failed, and the flight shows right on the emulator. Linux was not run again; the code that desktops draw with is the same as before.

On 2 January 2027 the demo's pages were opened on a real iPhone 13 for the first time, by the test itself and not by hand. The skies showed wrong there, as phones count with fewer digits in a shader unless it asks for more; now the demo's shaders ask. The iPhone and macOS passed 4590 checks, with 0 failed, and every page shows right.

On phones the demo draws its scene at 0.6 of the screen's width and height, and the text and buttons at full size. On the iPhone 13 that gives 60 frames a second instead of 31 to 40, and 42 instead of 24 on the page with the whole flock. The Pixel 9 passed the same 4590 checks on that day, shows every page right and runs at 58 to 60. It looks a little softer. Desktops and browsers draw at full size.

**Not tried:** other phones and tablets, playing the demo by hand on a phone, Safari and Firefox, consoles, compiled builds (YYC), and files exported by LoongBones itself: the examples come from the DragonBones project. The example characters are not ours to share, so the
copy you download runs only the two made for this test: 4590 checks in all.

## Speed

Milliseconds for one frame, interpreted builds (VM).

| | Windows PC | Mac mini | Pixel 9 | iPhone 13 |
|---|---|---|---|---|
| The flying dragon with its knight: 60 bones (58 when timed), 583 mesh points: pose | 1.0 to 1.1 | 0.46 | 0.53 | 0.44 |
| The same, drawn | 4.3 to 6.1 | 2.0 | 2.3 | 2.0 |
| The dragon on the wall: 47 bones, 5 surfaces, 1,010 mesh points: pose | 2.6 to 2.8 | 1.2 | 1.4 | 1.1 |
| The same, drawn | 7.5 to 8.1 | 3.3 | 3.9 | 3.3 |

The dragons are big characters for the middle of the screen. The 15 example characters took 0.07 to 1.4 ms to pose on the Windows PC, except one with 135 bones and 117 surfaces: 27 ms. Surfaces and large
meshes cost the most. For crowds, record the animation with `dragonbones_clip_create`.

The Windows PC is a laptop chip from 2017 (Core i7-7700HQ). In a browser at 1280 by 720 the demo ran at 59 fps on our test laptop.

## Demo

`source/GMDragonBones_gml/GMDragonBones.yyp`, for GameMaker LTS 2026 / 2024.14.

A dragon flies over a forest at night with a knight on its back and lights the beacons on the towers. It finds its own way; move the pointer to steer it and hold the button for fire. Buttons show its bones and meshes,
sweep a new skin over it and make it roar. "Close up" goes to a second scene, where a dragon on a castle wall turns its head to the pointer.

- **The flight:** one file with three characters. The dragon has 53 bones; tail, body and neck are one mesh, and so is each wing. The knight is a character inside the dragon and plays its own animations
  (`dragonbones_play_inside`). The towers are characters too, with a flag in the wind.
- **The shows:** "Next show" goes through four of them; each runs by itself until you touch the screen. The claws reach for the pointer (IK); tap the wings, head or body for another colour (skins for parts);
  throw lights at the dragon (hit areas); 300 dragons at once (recorded clips).
- **Keys:** B bones, S skin, R roar, C the other scene, N next show, W wings (on the wall).
- **The close up:** 47 bones, 5 surfaces and 1,010 mesh points. The head turns because each layer of the face lies on a grid that moves as a solid would.

The sky, the forest, the light and the fire are ordinary GameMaker shaders of the demo, given to `dragonbones_draw` with `shader_set`.

Every picture was made by code for this project: `tools/character/make_flyer.py` and `make_dragon.py` draw and rig the dragons and write the DragonBones files.

## Support

GMDragonBones is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

Free, also in games you sell, with one line in the credits: *Uses GMDragonBones by Kaguva*. See [LICENSE](LICENSE).
The maths follows the source of the DragonBones runtime (MIT): see [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt), which goes with your game too.
