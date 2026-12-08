-- put former exec-once commands inside the func and former exec commands outside
hl.on("hyprland.start", function()
	-- Bar, wallpaper
	hl.exec_cmd("$HOME/.config/hypr/hyprland/scripts/start_geoclue_agent.sh")
	-- stderr kept: if the shell dies, Qt/Wayland's fatal message only ever goes there
	hl.exec_cmd('qs -c $qsConfig 2>>"$XDG_RUNTIME_DIR/qs-stderr.log"')
	hl.exec_cmd("$HOME/.config/hypr/custom/scripts/__restore_video_wallpaper.sh")

	-- Core components (authentication, lock screen, notification daemon)
	hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
	hl.exec_cmd("hypridle")
	hl.exec_cmd("dbus-update-activation-environment --all")
	hl.exec_cmd("sleep 1 && dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP") -- Some fix idk

	-- Audio
	hl.exec_cmd("easyeffects --hide-window --service-mode")

	-- Clipboard: history
	--hl.exec_cmd("wl-paste --watch cliphist store")
	hl.exec_cmd(
		"wl-paste --type text --watch bash -c 'cliphist store && qs -c $qsConfig ipc call cliphistService update'"
	)
	hl.exec_cmd(
		"wl-paste --type image --watch bash -c 'cliphist store && qs -c $qsConfig ipc call cliphistService update'"
	)

	-- Cursor: set in custom/execs.lua (custom/theme.lua picks it per machine)
end)
