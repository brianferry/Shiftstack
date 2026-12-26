#!/usr/bin/env bash
# Runs the visual e2e scenarios in tests/drive/ with the godot skill's `gd drive`
# tool and saves screenshots to tests/drive/out/<scenario>/ (git-ignored).
# Look at the screenshots after a visual change; the checks inside each
# scenario fail the run if the game reaches the wrong state.
#
#   tools/drive.sh               all scenarios
#   tools/drive.sh play_boss_fail one scenario
#
# Requires the godot skill (~/.claude/skills/godot/scripts/gd), which runs the
# game in a private mirror so your saves and editor are untouched.
set -euo pipefail
cd "$(dirname "$0")/.."
GD="${GD:-$HOME/.claude/skills/godot/scripts/gd}"
if [[ ! -x "$GD" ]]; then
	echo "drive.sh: gd tool not found at $GD (set GD=...)" >&2
	exit 2
fi
names=("$@")
if [[ ${#names[@]} -eq 0 ]]; then
	for f in tests/drive/*.json; do names+=("$(basename "$f" .json)"); done
fi
# gd drive keeps user:// in its mirror between runs, so a run or profile left by one
# scenario would change the menu (Continue) for the next. Start every
# scenario from a first launch by clearing the game's files there. This
# follows the gd tool's mirror layout: $CACHE/mirror/<sha1 of path>/home.
GD_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/godot-skill"
mirror_id=$(printf '%s' "$(pwd)" | sha1sum | cut -c1-12)
app_name=$(sed -n 's/^config\/name="\(.*\)"$/\1/p' project.godot)
user_dir="$GD_CACHE/mirror/$mirror_id/home/data/godot/app_userdata/$app_name"

status=0
for n in "${names[@]}"; do
	echo "== $n"
	rm -f "$user_dir/run.save" "$user_dir/run_dual.save" "$user_dir/quest.save" "$user_dir/settings.cfg" "$user_dir/profile.save"
	mkdir -p tests/drive/out && touch tests/drive/out/.gdignore  # Don't import screenshots.
	set +e
	out="$("$GD" drive . "tests/drive/$n.json" --out "tests/drive/out/$n" 2>&1)"
	code=$?
	set -e
	grep -E "DRIVE (ok|FAIL|done)|FAIL|PASS|ERROR" <<<"$out" || true
	if [[ $code -ne 0 ]]; then
		status=1
	fi
done
exit $status
