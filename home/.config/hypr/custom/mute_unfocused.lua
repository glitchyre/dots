-- Games that mute themselves when they lose focus, and unmute when they get it back.
-- Add a game by its window class (hyprctl clients shows it). Its audio is found by the
-- window's PID, so the stream's own name doesn't matter.
local games = {
	["fortniteclient-win64-shipping.exe"] = true,
}

local script = os.getenv("HOME") .. "/.config/hypr/custom/scripts/mute-pid.sh"

hl.on("window.active", function()
	local active = hl.get_active_window()
	local active_pid = active and active.pid
	for _, w in ipairs(hl.get_windows()) do
		if games[w.class] then
			-- re-applied on every focus change, so a stream the game opens while tabbed out
			-- gets muted at the next switch
			hl.exec_cmd(("%s %d %d"):format(script, w.pid, w.pid == active_pid and 0 or 1))
		end
	end
end)
