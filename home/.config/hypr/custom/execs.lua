-- This file will not be overwritten across dots-hyprland updates.

local theme = require("custom.theme")

hl.on("hyprland.start", function()
	-- The shell, through qs-keepalive: it starts the shell again if it crashes (Hyprland drops it
	-- when a window closes mid-capture). Stderr goes to $XDG_RUNTIME_DIR/qs-stderr.log either way;
	-- without the script (a machine that hasn't linked it yet) the shell starts plainly.
	hl.exec_cmd('k="$HOME/.local/bin/qs-keepalive"; if [ -x "$k" ]; then exec "$k" "$qsConfig"; else exec qs -c "$qsConfig" 2>>"$XDG_RUNTIME_DIR/qs-stderr.log"; fi')

	-- Cursor everywhere (hypr/xcursor via setcursor, GNOME via gsettings, KDE via kcminputrc)
	hl.exec_cmd(("hyprctl setcursor %s %d"):format(theme.cursor, theme.cursor_size))
	hl.exec_cmd(("gsettings set org.gnome.desktop.interface cursor-theme '%s'"):format(theme.cursor))
	hl.exec_cmd(("gsettings set org.gnome.desktop.interface cursor-size %d"):format(theme.cursor_size))
	hl.exec_cmd(("kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme '%s'"):format(theme.cursor))
	hl.exec_cmd(("kwriteconfig6 --file kcminputrc --group Mouse --key cursorSize %d"):format(theme.cursor_size))

	-- Icons: only repair a theme that isn't installed here (e.g. the Osage icons on a
	-- machine they weren't copied to). A theme picked in Settings is left alone, and
	-- copied to KDE's setting so Qt apps and the KDE file picker use it too.
	hl.exec_cmd(([[bash -c 't=$(gsettings get org.gnome.desktop.interface icon-theme | tr -d "'\''"); for d in ~/.local/share/icons ~/.icons /usr/share/icons; do [ -f "$d/$t/index.theme" ] && exec kwriteconfig6 --file kdeglobals --group Icons --key Theme "$t"; done; ~/.config/quickshell/end4-pC/scripts/theming/set-icon-theme.sh %s']]):format(theme.icons))

	-- Without systemd there's no user service for ydotool's daemon (clipboard paste, on-screen
	-- keyboard). It needs write access to /dev/uinput (the input group); skipped without it.
	hl.exec_cmd("[ -d /run/systemd/system ] || ! [ -w /dev/uinput ] || ydotoold")

	-- Without systemd there are no user services for music either: start mpd and what its
	-- service would (the last volume, the volume bridge, restarted like Restart=on-failure,
	-- and mpDris2 for the media tab). Skipped where mpd isn't installed, or is still running
	-- from before a logout (so are the others then).
	hl.exec_cmd([[[ -d /run/systemd/system ] || ! command -v mpd >/dev/null || { mpd || exit 0; ~/.local/bin/mpd-volume restore; (while :; do ~/.local/bin/mpd-volume-bridge; sleep 3; done) & command -v mpDris2 >/dev/null && exec mpDris2; }]])
end)

-- Games that mute themselves when they lose focus
require("custom.mute_unfocused")
