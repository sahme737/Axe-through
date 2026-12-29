#!/bin/bash
# MENU_WORK=/some/dir bash tools/blender/menu/run.sh script.py [args]      (pip: bpy numpy scipy scikit-image opencv-python-headless pillow)
# Order: textures.py, posters.py storm|duck|bones|battle 28 .7, paint.py, scene_a.py 26 100, scene_b.py 26 100, compose.py a|b.
# Extra: honest.py parts|mesh 14 50 (what Roblox could show), budget.py (triangle counts). *.blend in MENU_WORK is a cache: delete it after changing jet.py or nightmanta.py.
export PYTHONDONTWRITEBYTECODE=1 MENU_WORK=${MENU_WORK:-/tmp/menu3}; D=$MENU_WORK/fonts; mkdir -p "$D"
font() { [ -f "$D/$2" ] || curl -sfL -o "$D/$2" "https://raw.githubusercontent.com/google/fonts/main/ofl/$1"; }
font michroma/Michroma-Regular.ttf Michroma.ttf; font oswald/Oswald%5Bwght%5D.ttf Oswald.ttf; font rajdhani/Rajdhani-Bold.ttf Rajdhani-Bold.ttf; font sairastencilone/SairaStencilOne-Regular.ttf SairaStencil.ttf
cd "$(dirname "$0")" && exec python3 "$@" 2>&1 | grep -vE '^(Fra:|Saved|Time|$| Time)'
