-- This file will not be overwritten across dots-hyprland updates.

-- Mouse sensitivity + flat accel (ported from old caelestia dots).
--
-- Hardware cursors are ON, unconditionally. They used to be flipped off
-- while a game was opted into tearing (hardware cursors report
-- tearingBlockedBy = HW_CURSOR); the whole tearing setup was removed
-- 2026-08-31, so there is nothing left to flip them for.
hl.config({
	input = {
		sensitivity = -0.09,
		accel_profile = "flat",
		-- Wacom Intuos S (CTL-4100): no tablet settings here on purpose. OpenTabletDriver
		-- drives it (since 2026-11-13) and sets the area itself (16:9 strip, 152 x 85.5 mm);
		-- a Hyprland tablet area would also apply to OTD's virtual tablet and fight it.
	},
	cursor = {
		no_hardware_cursors = false,
	},
})

-- Gaps at end-4 defaults (in=4, out=5, ws=50) so windows align with the bar/dock
hl.config({
	general = {
		gaps_in = 4,
		gaps_out = 5,
		gaps_workspaces = 50,
	},
})
hl.config({
	render = {
		direct_scanout = 1, -- any solitary fullscreen surface, not just content=game.
		-- 2026-10-11: briefly set to 2 (games only) to stop non-game fullscreen
		-- apps black-flashing on alt-tab when their bit depth differs from the
		-- desktop's; set back to 1 by choice, accepting that trade-off.

		-- Hyprland >=0.53 defaults its color-management EOTF to gamma2.2;
		-- apps that don't explicitly negotiate sRGB via wp_color_management
		-- (e.g. rio) render washed out/desaturated next to ones that do
		-- (e.g. kitty). Force sRGB globally to match. 3 = srgb.
		cm_sdr_eotf = 3,
		-- No HDR on this monitor (2026-12-16): switching it into HDR flashes the screen and turns
		-- the picture red. 0 = no app (mpv, games) can put it in HDR mode.
		cm_auto_hdr = 0,
	},
})

-- ============================================================
-- VRR / adaptive sync -- THE ONLY VRR SETTING IN THIS CONFIG.
-- Previously also set in monitors.lua (per-monitor, which silently
-- overrode this one) and in hyprland/general.lua (vendored upstream).
-- Both removed 2026-08-25; this is now the single source of truth.
--
--   0 = off | 1 = always on | 2 = fullscreen apps | 3 = fullscreen game/video
--
-- VRR_DEFAULT is THE setting. To override it for a single game, use the
-- `vrr` command -- it writes a transient override into $XDG_RUNTIME_DIR
-- (wiped on reboot) and reloads Hyprland, which is what actually pushes
-- the change to the display. `vrr --help` for usage.
--
-- In Steam launch options use the ABSOLUTE path -- Steam's runtime
-- rebuilds PATH and drops ~/.local/bin, so a bare `vrr` is not found
-- and the game fails to start:
--   /home/<you>/.local/bin/vrr run %command%
-- ============================================================
local VRR_DEFAULT = 2

local vrr_mode = VRR_DEFAULT
local override = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-vrr-mode", "r")
if override then
	local n = tonumber(override:read("*l") or "")
	override:close()
	if n and n >= 0 and n <= 3 then
		vrr_mode = n
	end
end

hl.config({
	misc = {
		vrr = vrr_mode,
	},
})

-- Window shadows (2026-11-18). end-4's default was barely visible (range 20,
-- render_power 4, offset 0 2, rgba(00000020) = 12.5% black). Softer and a bit
-- deeper here, offset down like light from above, and lighter on unfocused
-- windows so the focused one sits "higher". Revert: delete this block.
hl.config({
	decoration = {
		shadow = {
			enabled = true,
			range = 28,
			render_power = 3,
			offset = { 0, 5 },
			color = "rgba(00000059)",
			color_inactive = "rgba(00000030)",
		},
	},
})
