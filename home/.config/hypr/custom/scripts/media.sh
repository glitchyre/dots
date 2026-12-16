#!/usr/bin/env bash
# media.sh next|previous|play-pause: a media key for the player you mean.
# Plain `playerctl <cmd>` goes to whichever player is listed first: with Zen paused on a YouTube tab
# and mpd playing, "next" skipped in Zen. Here the target is a player that's playing; if none is,
# the one these keys controlled last (so pausing mpd and pressing play resumes mpd, not the
# browser); and only then playerctl's own first pick.
cmd=$1
state="${XDG_RUNTIME_DIR:-/tmp}/media-last-player"

player=$(playerctl -a status -f '{{playerInstance}} {{status}}' 2>/dev/null | awk '$2 == "Playing" { print $1; exit }')
if [ -z "$player" ] && [ -r "$state" ]; then
    last=$(<"$state")
    playerctl -l 2>/dev/null | grep -qxF "$last" && player=$last
fi
args=()
if [ -n "$player" ]; then
    args=(-p "$player")
    printf '%s\n' "$player" > "$state"
fi

case $cmd in
    next)
        # end-4's fallback: a player that can't skip jumps to the end of the track instead
        playerctl "${args[@]}" next 2>/dev/null || {
            len=$(playerctl "${args[@]}" metadata mpris:length 2>/dev/null)
            [ -n "$len" ] && playerctl "${args[@]}" position "$((len / 1000000))"
        }
        ;;
    previous | play-pause)
        playerctl "${args[@]}" "$cmd"
        ;;
    *)
        echo "usage: media.sh next|previous|play-pause" >&2
        exit 2
        ;;
esac
