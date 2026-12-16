#!/bin/bash
# Runs the editor-side check on a throw-away copy of the project.
# usage: tests/run_editor_check.sh /path/to/godot
set -e
GODOT=${1:-godot}
SRC=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
(cd "$SRC" && tar --exclude=./.godot -cf - .) | (cd "$TMP" && tar -xf -)
"$GODOT" --headless --path "$TMP" --import > /dev/null 2>&1 || true
mkdir -p "$TMP/addons/bala_editor_check"
cp "$SRC/tests/editor_check/"* "$TMP/addons/bala_editor_check/"
sed -i 's#enabled=PackedStringArray("res://addons/bala_ragdoll/plugin.cfg")#enabled=PackedStringArray("res://addons/bala_ragdoll/plugin.cfg", "res://addons/bala_editor_check/plugin.cfg")#' "$TMP/project.godot"
sed -i '/^run\/main_scene=/d' "$TMP/project.godot"
set +e
timeout 300 "$GODOT" --headless --editor --path "$TMP" 2>&1 | grep -E -A1 "PASS|FAIL|EDITOR CHECK|ERROR|SCRIPT"
code=${PIPESTATUS[0]}
rm -rf "$TMP"
exit $code
