# Notes for whoever works on this next

- **Library:** four scripts and one shader named `DragonBones*` / `shd_dragonbones`. `DragonBones_load` reads files, `DragonBones_pose` works out the pose (a port of the official runtime),
  `DragonBones` is the public API, `DragonBones_draw` draws. The rest of the project is the demo and the self-test.
- **Project files:** `.yy` and `.yyp` are written by `python tools/gen_project.py <project folder> GMDragonBones`. Run it after adding a script, shader or included file.
- **API page:** `python tools/gen_api.py` writes `docs/API.md` from the comments. It stops when a function has no comment.

## The reference

`tools/reference/runtime.mjs` runs the official TypeScript runtime in Node, without drawing. `golden.mjs` plays a file with it (each animation, mixes, tracks, steps of several lengths) and records
bones, corners, colours and events. The self-test plays the same script in GameMaker and compares.

- `probe.mjs` writes a made-up file with every feature: it ships in `datafiles/tests` with its recordings.
- Example files of other people are not ours to share. Put them in `datafiles/ref` (git-ignored) with a `list.json` of names, and the self-test plays them too.
- `golden.mjs` starts with the list of places where we differ on purpose.

    node --no-warnings tools/reference/golden.mjs <DragonBonesJS checkout> <name_ske.json> <name.golden.json> [most scenarios]

## The dragons

    python tools/character/make_dragon.py <output folder>       # 3 to 4 minutes; DRAGON_SS=1 for a quick draft

`art.py` models parts as height maps, `dragon_parts.py` has the parts, `make_dragon.py` packs the pages and writes the skeleton. The depth of the face for the turn is a smooth formula (`face`, `nose`, `chin`):
taken from the height maps, the grids folded over at the edges.

    python tools/character/make_flyer.py <output folder>        # the flying dragon, its knight and the tower

`flyer_parts.py` has the parts, `rig.py` what both dragons share (pages, bones, meshes, animations). In the demo, `scr_flight` is the flight and `scr_demo` the wall, the page and the buttons.

## Running

- `tools/windows/run_windows.ps1 -Run autotest` (or `film`, `quick`, `wallfilm`, `wallquick`, `inside`, `insidequick`: the film from the bones to the game). From SSH use `run_task.ps1`: a window can't open in session 0.
- `DRAGONBONES_FILM=half+grab` (names: `demo_clips()` in `scr_shows`) saves clips of single features as raw 1920x1080 pictures at 60 a second in the save folder, `dragonbones_show`; `-q` after a name: every 30th as PNG. `scr_shows` also has the shows.
- `tools/web/run_web.ps1`, `tools/linux/run_linux.sh`, `tools/mac/run_mac.sh`, `tools/mac/ios_*.sh`, `tools/android/apk.ps1`.
- Igor says "ok" in spite of GML errors: the scripts look for `Error : gml` in the log.
