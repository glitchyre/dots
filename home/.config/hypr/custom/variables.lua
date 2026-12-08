-- This file will not be overwritten across dots-hyprland updates.

-- Make rio the default terminal, falling back to ghostty then kitty (end-4 defaults to foot first)
terminal = "~/.config/hypr/hyprland/scripts/launch_first_available.sh 'rio' 'ghostty' 'kitty -1' 'foot' 'alacritty' 'wezterm' 'konsole' 'kgx' 'uxterm' 'xterm'"

-- Pin the quickshell config to end4-pC so it survives dots-hyprland reverting hyprland/variables.lua
hl.env("qsConfig", "end4-pC")
