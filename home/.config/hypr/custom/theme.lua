-- Cursor and icon themes, picked per machine.
--
-- The Osage cursor and icon pack were purchased, so they are never in the
-- dotfiles repo. When they're installed on this machine (copied by hand to
-- ~/.local/share/icons) they're used; otherwise the free JaKooLit-style
-- defaults are, which install.sh installs: Bibata-Modern-Ice cursor and
-- Flat-Remix-Blue-Dark icons.
local M = { cursor_size = 32 }

local function installed(name)
	for _, dir in ipairs({ HOME .. "/.local/share/icons", HOME .. "/.icons", "/usr/share/icons" }) do
		if is_file_exists(dir .. "/" .. name .. "/index.theme") then
			return true
		end
	end
	return false
end

M.cursor = installed("osage") and "osage" or "Bibata-Modern-Ice"
M.icons = installed("osage-icons") and "osage-icons" or "Flat-Remix-Blue-Dark"

return M
