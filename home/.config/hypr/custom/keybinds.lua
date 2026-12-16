hl.bind(
	"CTRL+SUPER+ALT+Slash",
	hl.dsp.exec_cmd("xdg-open ~/.config/hypr/custom/keybinds.lua"),
	{ description = "Edit user keybinds" }
)

-- ============================================================
-- Custom keybind layout (caelestia-style muscle memory).
-- Lives in custom/ so it SURVIVES dots-hyprland updates.
-- hl.unbind() removes end-4 defaults first => no overlaps.
-- ============================================================

local qsIsAlive = "qs -c $qsConfig ipc call TEST_ALIVE"

-- ===== Apps / window actions =====
-- Super+V = close window            (end-4 default: clipboard)
hl.unbind("SUPER + V")
hl.bind("SUPER + V", hl.dsp.window.close(), { description = "Window: Close" })
hl.bind("SUPER + escape", hl.dsp.global("quickshell:settingsToggle"), { description = "Toggle settings" })
-- Super+Shift+V = close all windows of the focused app (e.g. every Thunar window)
hl.bind(
	"SUPER + SHIFT + V",
	hl.dsp.exec_cmd("~/.config/hypr/custom/scripts/close-app-windows.sh"),
	{ description = "Window: Close all windows of focused app" }
)

-- Super+Q = browser                 (end-4 default: close)
hl.unbind("SUPER + Q")
hl.bind("SUPER + Q", hl.dsp.exec_cmd(browser), { description = "App: Browser" })

-- Super+X = terminal                (end-4 default: text editor)
hl.unbind("SUPER + X")
hl.bind("SUPER + X", hl.dsp.exec_cmd(terminal), { description = "App: Terminal" })

-- Super+Z = file manager (caelestia); Super+E unbound as redundant
hl.unbind("SUPER + E")
hl.bind("SUPER + Z", hl.dsp.exec_cmd(fileManager), { description = "App: File manager (caelestia)" })

-- Super+F = search                  (end-4 default: fullscreen -> Super+Shift+F)
hl.unbind("SUPER + F")
hl.bind("SUPER + F", hl.dsp.global("quickshell:searchToggleRelease"), { description = "Shell: Toggle search" })

-- Super+R = fuzzel, the emergency launcher used when quickshell is dead.
-- Moved off Super+F: it was stacking on top of the quickshell search and
-- popping up on key-hold, since the qsIsAlive guard currently always fails.
hl.bind(
	"SUPER + R",
	hl.dsp.exec_cmd(qsIsAlive .. " || pkill fuzzel || fuzzel"),
	{ description = "App: Fuzzel (fallback launcher)" }
)

-- Stop tapping Super alone from opening search (Super+F does that now)
hl.unbind("SUPER + SUPER_L")
hl.unbind("SUPER + SUPER_R")
hl.bind(
	"SUPER + SHIFT + F",
	hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }),
	{ description = "Window: Fullscreen" }
)

-- Clipboard moved off Super+V -> Super+B   (end-4 default Super+B: dup left-sidebar)
hl.unbind("SUPER + B")
hl.bind(
	"SUPER + B",
	hl.dsp.global("quickshell:overviewClipboardToggle"),
	{ description = "Utilities: Clipboard history" }
)
hl.bind(
	"SUPER + B",
	hl.dsp.exec_cmd(
		qsIsAlive .. " || pkill fuzzel || cliphist list | fuzzel --match-mode fzf --dmenu | cliphist decode | wl-copy"
	)
)

-- OCR relocated to Super+Shift+O (end-4 default was Super+Shift+X)
hl.unbind("SUPER + SHIFT + X")
hl.bind("SUPER + SHIFT + O", hl.dsp.global("quickshell:regionOcr"), { description = "Utilities: OCR >> clipboard" })

-- Super+Shift+D = maximize window (re-homed; Super+D is now the Discord workspace)
hl.bind(
	"SUPER + SHIFT + D",
	hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }),
	{ description = "Window: Maximize" }
)

-- ===== Sidebars (caelestia-style) =====
-- Super+Shift+A = left sidebar  (end-4 default Super+Shift+A: Google Lens -> orphaned)
-- Super+Shift+D = right sidebar (was end-4 maximize on Super+D / nothing on Shift+D)
hl.unbind("SUPER + SHIFT + A")
hl.bind(
	"SUPER + SHIFT + A",
	hl.dsp.global("quickshell:sidebarLeftToggle"),
	{ description = "Shell: Toggle left sidebar" }
)
hl.bind(
	"SUPER + SHIFT + S",
	hl.dsp.global("quickshell:sidebarRightToggle"),
	{ description = "Shell: Toggle right sidebar" }
)

-- ===== Special workspaces (caelestia-style overlays) =====
-- Super+A=Music | Super+S=Steam | Super+D=Discord/Vesktop | Super+N=scratchpad
hl.unbind("SUPER + A") -- was left sidebar (still available on Super+O)
hl.unbind("SUPER + S") -- was scratchpad (now on Super+N)
hl.unbind("SUPER + D") -- was maximize (now orphaned)
hl.unbind("SUPER + N") -- was right sidebar (now on Super+Shift+D)
hl.bind("SUPER + A", hl.dsp.workspace.toggle_special("music"), { description = "Workspace: Music" })
hl.bind("SUPER + S", hl.dsp.workspace.toggle_special("steam"), { description = "Workspace: Steam" })
hl.bind("SUPER + D", hl.dsp.workspace.toggle_special("communication"), { description = "Workspace: Discord/Vesktop" })
hl.unbind("SUPER + W")
hl.bind(
	"SUPER + W",
	hl.dsp.workspace.toggle_special("special"),
	{ description = "Workspace: Toggle scratchpad (moved from Super+N)" }
)

-- Fix the Alt+F4 "wrong keybind" hint to point at the new close key
hl.unbind("ALT + F4")
hl.bind("ALT + F4", function()
	hl.exec_cmd('notify-send "Wrong close keybind" "Super+V to close. Use Alt+F4 for Windows VMs" -a Hyprland')
end, { non_consuming = true })

-- ===== Ported from old caelestia dots (muscle memory) =====
-- Send active window to workspace N — caelestia used Super+Shift+number (end-4 default is Super+Alt+number)
for i = 1, 10 do
	hl.bind("SUPER + SHIFT + " .. (i % 10), function()
		hl.dispatch(hl.dsp.window.move({ workspace = workspace_in_group(i), follow = true }))
	end, { description = "Window: Send to workspace " .. i .. " (caelestia, follows)" })
end
-- Toggle floating — caelestia used Super+Space (end-4 default is Super+Alt+Space)
hl.bind("SUPER + Space", hl.dsp.window.float({ action = "toggle" }), { description = "Window: Float/Tile (caelestia)" })

-- Media keys go to the player that's playing (custom/scripts/media.sh). end-4's plain `playerctl`
-- went to whichever player was listed first, so with a paused Zen tab and mpd playing, next/prev/
-- play-pause hit Zen.
local media = "~/.config/hypr/custom/scripts/media.sh "
for _, key in ipairs({ "XF86AudioNext", "XF86AudioPrev", "XF86AudioPlay", "XF86AudioPause",
	"SUPER + SHIFT + N", "SUPER + SHIFT + B", "SUPER + SHIFT + P", "SUPER + SHIFT + ALT + mouse:275", "SUPER + SHIFT + ALT + mouse:276" }) do
	hl.unbind(key)
end
hl.bind("XF86AudioNext", hl.dsp.exec_cmd(media .. "next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(media .. "previous"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd(media .. "play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(media .. "play-pause"), { locked = true })
hl.bind("SUPER + SHIFT + N", hl.dsp.exec_cmd(media .. "next"), { locked = true, description = "Media: Next track" })
hl.bind("SUPER + SHIFT + B", hl.dsp.exec_cmd(media .. "previous"), { locked = true, description = "Media: Previous track" })
hl.bind("SUPER + SHIFT + P", hl.dsp.exec_cmd(media .. "play-pause"), { locked = true, description = "Media: Play/pause media" })
hl.bind("SUPER + SHIFT + ALT + mouse:275", hl.dsp.exec_cmd(media .. "previous"))
hl.bind("SUPER + SHIFT + ALT + mouse:276", hl.dsp.exec_cmd(media .. "next"))
