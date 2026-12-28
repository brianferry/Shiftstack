#!/usr/bin/env bash
# Behavior oracle for refactors: the working tree must play exactly like
# <base-ref> (default main). Both trees are copied to a scratch folder and run
# side by side:
#   1. tests/golden (a per-stage hash of board and battle state, every class)
#      and the balance sims (the Knight campaign on fixed seeds, every class,
#      the Dual pairs). Their printed results must match line for line.
#   2. Every drive scenario in the working tree must pass its own checks, and
#      the scenarios in tools/quality/golden_stable.txt (the ones that repeat
#      exactly; the rest run in real time) must match the base pixel for pixel.
# Exits 0 if all match. Diffs go to $GOLDEN_DIR (default /tmp/shiftstack-golden).
#   tools/golden.sh [base-ref] [--no-drive]
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
BASE="main"
DRIVE=1
for a in "$@"; do
	case "$a" in
		--no-drive) DRIVE=0 ;;
		*) BASE="$a" ;;
	esac
done
GODOT="${GODOT:-$HOME/Applications/Godot/GodotStable.app}"
WORK="${GOLDEN_DIR:-${TMPDIR:-/tmp}/shiftstack-golden}"
SEEDS="3003,4004,5005,11,22,33,44,55"

cleanup() { git -C "$ROOT" worktree remove --force "$WORK/base" >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup
rm -rf "$WORK"
mkdir -p "$WORK"
git worktree add --detach -q "$WORK/base" "$BASE"
rsync -a --exclude .godot --exclude build --exclude tests/drive/out --exclude .git ./ "$WORK/head/"
# The same trace test in both trees (the base may predate it).
mkdir -p "$WORK/base/tests/golden"
cp tests/golden/test_golden_trace.gd "$WORK/base/tests/golden/"

## Runs the sims in tree $1 and keeps their printed results in $1.trace.
## Each tree gets its own user:// (XDG_DATA_HOME), since both run at once and
## the tests write their saves there.
trace() {
	local tree="$WORK/$1"
	export XDG_DATA_HOME="$WORK/$1.data"
	mkdir -p "$XDG_DATA_HOME"
	"$GODOT" --headless --path "$tree" --import >/dev/null 2>&1 || true
	{
		for t in res://tests/golden/test_golden_trace.gd res://tests/slow/test_balance_slow.gd \
			res://tests/slow/test_dual_slow.gd; do
			SHIFTSTACK_SEEDS="$SEEDS" "$GODOT" --headless --path "$tree" -s addons/gut/gut_cmdln.gd \
				-gtest="$t" -glog=1 -gdisable_colors -gexit 2>&1 || true
		done
	} | grep -E '^    ' | grep -vE 'frame cost|^    at line|Orphans|\* \[@' > "$WORK/$1.trace"
}

## Runs drive scenarios in tree $1 (all of them, or the names after it).
## Writes the exit code to $1.drive.code.
drives() {
	local tree="$1"
	shift
	local code=0
	(cd "$WORK/$tree" && GODOT="$GODOT" tools/drive.sh "$@" >"$WORK/$tree.drive.log" 2>&1) || code=$?
	echo "$code" >"$WORK/$tree.drive.code"
}

trace base & pb=$!
trace head & ph=$!
wait $pb $ph
status=0
if diff -u "$WORK/base.trace" "$WORK/head.trace" > "$WORK/trace.diff"; then
	echo "golden: sims match ($(grep -c . "$WORK/head.trace") lines)"
else
	echo "golden: SIMS DIFFER from $BASE; see $WORK/trace.diff:" >&2
	head -20 "$WORK/trace.diff" >&2
	status=1
fi
if [[ "$(grep -c TRACE "$WORK/head.trace")" -eq 0 ]]; then
	echo "golden: the trace test printed nothing; see $WORK/head.trace" >&2
	status=1
fi

if [[ $DRIVE -eq 1 ]]; then
	stable=()
	while read -r name _; do
		[[ -z "$name" || "$name" == \#* ]] || stable+=("$name")
	done < tools/quality/golden_stable.txt
	have=()  # Stable scenarios the base also has.
	for n in "${stable[@]}"; do
		[[ -f "$WORK/base/tests/drive/$n.json" ]] && have+=("$n")
	done
	# One tree at a time: drive.sh keeps a mirror per tree, but both use the GPU.
	[[ ${#have[@]} -gt 0 ]] && drives base "${have[@]}"
	drives head
	if [[ "$(cat "$WORK/head.drive.code")" != "0" ]]; then
		echo "golden: a drive scenario failed its checks; see $WORK/head.drive.log" >&2
		status=1
	fi
	compared=0
	for n in "${have[@]}"; do
		while IFS= read -r -d '' a; do
			rel="${a#"$WORK/base/tests/drive/out/"}"
			b="$WORK/head/tests/drive/out/$rel"
			compared=$((compared + 1))
			if [[ ! -f "$b" ]]; then
				echo "golden: $rel is missing from the working tree's run" >&2
				status=1
				continue
			fi
			diffpx=$(compare -metric AE "$a" "$b" null: 2>&1 || true)
			if [[ "${diffpx%% *}" != "0" ]]; then
				echo "golden: $rel differs by ${diffpx} px" >&2
				compare "$a" "$b" "$WORK/diff_${rel//\//_}" >/dev/null 2>&1 || true
				status=1
			fi
		done < <(find "$WORK/base/tests/drive/out/$n" -name '*.png' -print0 | sort -z)
	done
	echo "golden: drives pass; compared $compared screenshots of ${#have[@]} stable scenarios"
	[[ $compared -gt 0 ]] || { echo "golden: no screenshots to compare" >&2; status=1; }
fi
[[ $status -eq 0 ]] && echo "golden: the working tree plays exactly like $BASE"
exit $status
