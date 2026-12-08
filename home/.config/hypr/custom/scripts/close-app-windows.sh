#!/usr/bin/env bash
# Close every window belonging to the focused window's app (matched by class).
# Graceful close (same as Super+V on each), not kill -9, so apps can save state.

class=$(hyprctl activewindow -j | jq -r '.class // empty')
[ -z "$class" ] && exit 0

hyprctl clients -j | jq -r --arg c "$class" '.[] | select(.class == $c) | .address' |
	while read -r addr; do
		hyprctl dispatch "hl.dsp.window.close({window=\"address:$addr\"})" >/dev/null
	done
