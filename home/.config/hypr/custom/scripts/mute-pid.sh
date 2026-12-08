#!/bin/sh
# mute-pid.sh PID 1|0 — mute (1) or unmute (0) every audio output stream of process PID.
# Used by custom/mute_unfocused.lua: games listed there go quiet when they lose focus.
# (Wine games' streams carry the same PID as their window.)
[ $# -eq 2 ] || { echo "usage: mute-pid.sh PID 1|0" >&2; exit 2; }
pactl -f json list sink-inputs \
	| jq -r --arg pid "$1" '.[] | select(.properties["application.process.id"] == $pid) | .index' \
	| while read -r i; do pactl set-sink-input-mute "$i" "$2"; done
