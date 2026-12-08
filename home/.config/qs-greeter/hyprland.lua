-- Hyprland config for the Quickshell greeter. greetd runs it as the `greeter` user:
--   Hyprland --config /etc/greetd/qs-greeter/hyprland.lua
-- Same compositor as the desktop so the mouse feel and cursor match (cage has no
-- input settings: it always used libinput's default acceleration).
-- Cursor env (XCURSOR_PATH/THEME/SIZE) is set in greetd's command, before Hyprland starts.

hl.monitor({ output = "DP-1", mode = "2560x1440@299.99", position = "0x0", scale = 1.0 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.0 })

hl.config({
	input = {
		kb_layout = "us",
		-- Same as ~/.config/hypr/custom/general.lua
		sensitivity = -0.09,
		accel_profile = "flat",
	},
	cursor = {
		no_hardware_cursors = false,
	},
	general = {
		gaps_in = 0,
		gaps_out = 0,
		border_size = 0,
	},
	decoration = {
		rounding = 0,
		shadow = { enabled = false },
		blur = { enabled = false },
	},
	-- The greeter fades itself in/out; no Hyprland window animation on top of that
	animations = {
		enabled = false,
	},
	misc = {
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
		force_default_wallpaper = 0,
		background_color = 0x000000,
		disable_watchdog_warning = true,
		enable_anr_dialog = false,
	},
	ecosystem = {
		no_update_news = true,
		no_donation_nag = true,
	},
	-- Nothing X11 runs at the login screen
	xwayland = {
		enabled = false,
	},
})

hl.window_rule({ match = { class = "org.quickshell" }, fullscreen = true })

-- When the greeter exits (after starting the session, or if it crashes), exit Hyprland
-- so greetd can start the session / restart the greeter.
hl.on("hyprland.start", function()
	hl.exec_cmd("qs -p /etc/greetd/qs-greeter; hyprctl dispatch 'hl.dsp.exit()'")
	-- Same idle timings as the desktop: screen off after 10 min, suspend after 15
	hl.exec_cmd("hypridle -c /etc/greetd/qs-greeter/hypridle.conf")
end)
