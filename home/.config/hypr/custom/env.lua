-- This file will not be overwritten across dots-hyprland updates.

-- Cursor theme (hyprcursor + xcursor): Osage when installed, else Bibata-Modern-Ice (custom/theme.lua)
local theme = require("custom.theme")
hl.env("HYPRCURSOR_THEME", theme.cursor)
hl.env("HYPRCURSOR_SIZE", tostring(theme.cursor_size))
hl.env("XCURSOR_THEME", theme.cursor)
hl.env("XCURSOR_SIZE", tostring(theme.cursor_size))
