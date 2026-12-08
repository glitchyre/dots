-- ============================================================
-- Monitor overrides -- bit depth and VRR. nwg-displays can't touch this.
--
-- nwg-displays regenerates ~/.config/hypr/monitors.lua on every apply and
-- writes its own `bitdepth` and `vrr` into it. This file wraps hl.monitor()
-- before monitors.lua runs, so every monitor rule nwg-displays writes gets:
--   * bitdepth = 8: the desktop stays 8-bit (the user's choice). 10-bit games
--     still scan out fine: since aquamarine 0.16 the link's max bpc no longer
--     follows the game's buffer, so there's no modeset (black screen) on
--     alt-tab, and no per-game `bitdepth run` script any more (removed
--     2026-12-06).
--   * no vrr key: a per-monitor vrr silently overrides misc:vrr in
--     custom/general.lua, which stays in control.
-- Mode, position and scale still come from nwg-displays.
-- ============================================================
local DESKTOP_BITDEPTH = 8

local monitor = hl.monitor
hl.monitor = function(rule, ...)
	if type(rule) == "table" then
		rule.bitdepth = DESKTOP_BITDEPTH
		rule.vrr = nil
	end
	return monitor(rule, ...)
end
