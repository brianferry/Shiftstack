#!/usr/bin/env bash
# Imports the project twice, as a fresh checkout needs, and fails on any
# import, script or resource error. For CI.
#
# The first import of a fresh checkout loads the project theme and font before
# the clay pictures and Fredoka are imported, so Godot logs that those, and so
# the theme and font, failed to load. Only those lines are allowed, and only on the first
# pass; the second pass must be clean. Anything else on either pass fails,
# including "Error importing" for a broken asset, which only the first pass
# can report. Set GODOT to choose the engine binary.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
first="$(mktemp)"
second="$(mktemp)"
trap 'rm -f "$first" "$second"' EXIT

errors_in() {
	grep -E "^ERROR|SCRIPT ERROR|Parse Error|Error importing|handle_crash" "$1" || true
}

status=0
"$GODOT" --headless --path . --import >"$first" 2>&1 || status=$?
"$GODOT" --headless --path . --import >"$second" 2>&1 || status=$?

theme_file='res://assets/(sprites/original/clay/ui/[a-z_]+\.png|fonts/Fredoka\.ttf|fonts/fredoka\.tres)'
imported='res://\.godot/imported/[A-Za-z0-9_-]+\.(png-[0-9a-f]+\.ctex|ttf-[0-9a-f]+\.fontdata)'
bad=$(
	{
		errors_in "$first" |
			grep -vE "^ERROR: (Unable to open file|Failed loading resource): $imported\.$" |
			grep -vE "^ERROR: Cannot open file '$imported'\.$" |
			grep -vE "^ERROR: Failed loading resource: $theme_file\.$" |
			grep -vE "^ERROR: res://(ui/theme|assets/fonts/fredoka)\.tres:[0-9]+ - Parse Error: \[ext_resource\] referenced non-existent resource at: $theme_file\.$" |
			grep -vE "^ERROR: Failed loading resource: res://ui/theme\.tres\.$" |
			grep -vE "^ERROR: Error loading custom project (theme 'res://ui/theme|font 'res://assets/fonts/fredoka)\.tres'$" || true
		errors_in "$second"
	} | awk '!seen[$0]++'
)
if [[ -n "$bad" ]]; then
	echo "$bad"
	echo "import_check.sh: import, script or resource errors (above)" >&2
	exit 1
fi
if [[ $status -ne 0 ]]; then
	tail -30 "$second" >&2
	echo "import_check.sh: Godot exited with $status" >&2
	exit 1
fi
echo "import_check.sh: imported with no errors"
