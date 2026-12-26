#!/usr/bin/env bash
# Installs the Godot editor and its Web export templates, for CI.
#
#   tools/install_godot.sh <dir>                the editor and the Web templates
#   tools/install_godot.sh <dir> --editor-only  just the editor (for tests)
#
# Puts the editor at <dir>/godot and the two Web templates the "Web" preset
# needs (no threads, debug and release) in <dir>/templates, then copies those
# into Godot's export_templates folder. Downloads come from the official
# godot-builds releases and are checked against its SHA512-SUMS.txt. Files
# already in <dir> are reused, so CI can cache <dir>; the 1.3 GB templates
# archive is deleted once the two small templates are out of it.
# Set GODOT_VERSION to choose the version (default 4.7.2).
set -euo pipefail

version="${GODOT_VERSION:-4.7.2}"
dir="${1:?usage: tools/install_godot.sh <dir> [--editor-only]}"
editor_only=0
case "${2:-}" in
	"") ;;
	--editor-only) editor_only=1 ;;
	*)
		echo "install_godot.sh: unknown option '$2' (only --editor-only)" >&2
		exit 2
		;;
esac
base="https://github.com/godotengine/godot-builds/releases/download/${version}-stable"
editor="Godot_v${version}-stable_linux.x86_64"
archive="Godot_v${version}-stable_export_templates.tpz"
wanted=(version.txt web_nothreads_release.zip web_nothreads_debug.zip)

mkdir -p "$dir/templates"
cd "$dir"

# Downloads one release file and checks it against the release's checksums.
fetch() {
	[[ -f SHA512-SUMS.txt ]] || curl -fsSL --retry 3 -o SHA512-SUMS.txt "$base/SHA512-SUMS.txt"
	curl -fL --retry 3 --progress-bar -o "$1" "$base/$1"
	grep -E "  $1\$" SHA512-SUMS.txt | sha512sum -c -
}

if [[ ! -x godot ]]; then
	fetch "$editor.zip"
	unzip -q -o "$editor.zip" "$editor"
	mv "$editor" godot
	rm "$editor.zip"
fi

if [[ $editor_only -eq 0 ]]; then
	missing=0
	for f in "${wanted[@]}"; do
		[[ -f "templates/$f" ]] || missing=1
	done
	if [[ $missing -eq 1 ]]; then
		fetch "$archive"
		unzip -q -o -j "$archive" "${wanted[@]/#/templates/}" -d templates
		rm "$archive"
	fi
	dest="$HOME/.local/share/godot/export_templates/${version}.stable"
	mkdir -p "$dest"
	cp templates/* "$dest/"
fi
rm -f SHA512-SUMS.txt
./godot --headless --version
