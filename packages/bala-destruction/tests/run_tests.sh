#!/bin/bash
# Runs the automated tests and fails on any unexpected engine or script error.
# Usage: tests/run_tests.sh /path/to/godot [extra godot args]   (default: --headless)
set -u
GODOT=${1:-godot}
shift || true
ARGS=("$@")
[ ${#ARGS[@]} -eq 0 ] && ARGS=(--headless)
DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOG=$(mktemp)
"$GODOT" --headless --path "$DIR" --import > /dev/null 2>&1
"$GODOT" "${ARGS[@]}" --path "$DIR" -s res://tests/run_tests.gd > "$LOG" 2>&1
CODE=$?
cat "$LOG"
# Errors we expect: the two bad-input checks, and a Godot 4.3 headless (dummy renderer)
# message printed whenever any mesh is freed.
UNEXPECTED=$(grep -E "ERROR|leaked" "$LOG" \
  | grep -v "BalaFracture: mesh is null" \
  | grep -v "BalaFracture: mesh has no triangles" \
  | grep -v 'Parameter "m" is null' \
  | grep -v "dummy/storage/mesh_storage" || true)
if [ -n "$UNEXPECTED" ]; then
  echo ""
  echo "UNEXPECTED ERRORS:"
  echo "$UNEXPECTED"
  exit 1
fi
exit $CODE
