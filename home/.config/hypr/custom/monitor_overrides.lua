-- ============================================================
-- Monitor overrides -- bit depth and VRR. nwg-displays can't touch this.
--
-- nwg-displays regenerates ~/.config/hypr/monitors.lua on every apply and
-- writes its own `bitdepth` and `vrr` into it. This file wraps hl.monitor()
-- before monitors.lua runs, so every monitor rule nwg-displays writes gets:
--   * bitdepth = 10 (back to 10-bit on 2026-12-16; it was 8 while 8<->10 bit
--     switches caused a modeset). Since aquamarine 0.16 the link's max bpc no
--     longer follows a fullscreen app's buffer, so 8- and 10-bit games and
--     videos scan out with no black screen on alt-tab. HDR is still off on the
--     desktop: Hyprland only switches the monitor to HDR for a fullscreen app
--     that asks for it (render:cm_auto_hdr, e.g. mpv playing an HDR video).
--   * no vrr key: a per-monitor vrr silently overrides misc:vrr in
--     custom/general.lua, which stays in control.
-- Mode, position and scale still come from nwg-displays.
-- ============================================================
local DESKTOP_BITDEPTH = 10

local monitor = hl.monitor
hl.monitor = function(rule, ...)
	if type(rule) == "table" then
		rule.bitdepth = DESKTOP_BITDEPTH
		rule.vrr = nil
	end
	return monitor(rule, ...)
end
