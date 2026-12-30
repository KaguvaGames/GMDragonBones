#!/bin/bash
# Runs the demo's unattended autotest on Linux and prints its log.
#   bash tools/linux/run_linux.sh <folder with the Linux build: the program GMDragonBones and assets/> [seconds=300] [autotest|speed|shots]
# Build it in GameMaker (Create Executable, as a zip) or with Igor, and unpack it. It needs a desktop: the game opens a window.
# The log and the pictures are left in ~/.config/GMDragonBones.
D="${1:?folder of the build}"; SAVE="$HOME/.config/GMDragonBones"
rm -f "$SAVE"/dragonbones_*
cd "$D" || exit 2
export DISPLAY="${DISPLAY:-:0}"
DRAGONBONES_RUN="${3:-autotest}" LD_LIBRARY_PATH="$PWD/assets:/opt/gmrunner-libs:$LD_LIBRARY_PATH" timeout -k 5 "${2:-300}" ./GMDragonBones > "$SAVE.runner.log" 2>&1 </dev/null
echo "exit code: $?"
cat "$SAVE/dragonbones_log.txt"
grep -q "RESULT=PASS" "$SAVE/dragonbones_log.txt"
