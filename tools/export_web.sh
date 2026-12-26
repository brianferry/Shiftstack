#!/usr/bin/env bash
# Exports the Web build to build/web/ and precompresses it for hosting.
#
#   tools/export_web.sh          export, gzip, print sizes
#
# Uses the "Web" preset in export_presets.cfg (no threads, so it runs in any
# iframe without COOP/COEP headers). Needs the 4.7 export templates installed.
# Serve the result locally with: python3 tools/serve_web.py
set -euo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-}"
if [[ -z "$GODOT" ]]; then
	if [[ -x "$HOME/Applications/Godot/GodotStable.app" ]]; then
		GODOT="$HOME/Applications/Godot/GodotStable.app"
	else
		GODOT="godot"
	fi
fi

out=build/web
rm -rf "$out"
mkdir -p build
touch build/.gdignore  # Keep Godot from importing the export (index.png.import files).
mkdir -p "$out"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
if ! "$GODOT" --headless --path . --export-release "Web" "$out/index.html" >"$log" 2>&1; then
	cat "$log" >&2
	echo "export_web.sh: export failed" >&2
	exit 1
fi
if grep -qE "^ERROR|SCRIPT ERROR" "$log"; then
	grep -E "^ERROR|SCRIPT ERROR" "$log" >&2
	echo "export_web.sh: export reported errors" >&2
	exit 1
fi

for f in "$out"/*.wasm "$out"/*.pck "$out"/*.js "$out"/*.html; do
	gzip -9 -k -f "$f"
done

printf '\n%-34s %10s %10s\n' "file" "raw KB" "gzip KB"
raw_total=0
gz_total=0
for f in "$out"/*; do
	[[ "$f" == *.gz ]] && continue
	raw=$(stat -c %s "$f")
	gz=$raw
	[[ -f "$f.gz" ]] && gz=$(stat -c %s "$f.gz")
	raw_total=$((raw_total + raw))
	gz_total=$((gz_total + gz))
	printf '%-34s %10d %10d\n' "$(basename "$f")" $((raw / 1024)) $((gz / 1024))
done
printf '%-34s %10d %10d\n' "TOTAL" $((raw_total / 1024)) $((gz_total / 1024))
echo "export_web.sh: built $out (serve with: python3 tools/serve_web.py)"
