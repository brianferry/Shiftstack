#!/usr/bin/env bash
# Runs the main scene headless for 300 frames and fails on any runtime error
# or leak. Written for CI, where user:// is throwaway; on your own machine use
# `gd smoke .`, which runs in a mirror with its own user://.
#
# Quitting mid-song leaves the music's Ogg playback with the audio thread for
# a moment, so Godot reports those objects at exit even though Sound stops
# all audio when it leaves the tree. Only those are allowed; any other leak
# or error fails. Set GODOT to choose the engine binary.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
log="$(mktemp)"
trap 'rm -f "$log"' EXIT

status=0
"$GODOT" --headless --verbose --path . --quit-after 300 >"$log" 2>&1 || status=$?
bad=$(
	grep -E "SCRIPT ERROR|^ERROR|handle_crash|Leaked instance:|Resource still in use:" "$log" |
		grep -vE "resources still in use at exit" |
		grep -vE "Leaked instance: (OggPacketSequence|OggPacketSequencePlayback|AudioStreamOggVorbis|AudioStreamPlaybackOggVorbis):" |
		grep -vE "Resource still in use: res://assets/audio/[^ ]*\.ogg" || true
)
if [[ -n "$bad" ]]; then
	echo "$bad"
	echo "smoke.sh: runtime errors or leaks in the main scene" >&2
	exit 1
fi
if [[ $status -ne 0 ]]; then
	tail -30 "$log" >&2
	echo "smoke.sh: Godot exited with $status (crashed or killed?)" >&2
	exit 1
fi
echo "smoke.sh: ran the main scene for 300 frames with no errors"
