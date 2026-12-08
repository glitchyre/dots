-- This file will not be overwritten across dots-hyprland updates.

-- ===== Special-workspace app assignments (caelestia-style) =====
-- Music -> special:music
hl.window_rule({ match = { class = "^([Ss]potify|feishin|Supersonic|Cider|Plexamp)$" }, workspace = "special:music silent" })
hl.window_rule({ match = { initial_title = "^Spotify" }, workspace = "special:music silent" })
-- Discord / Vesktop (flatpak class dev.vencord.Vesktop) -> special:communication
hl.window_rule({ match = { class = "^(vesktop|dev\\.vencord\\.Vesktop|[Dd]iscord|equibop|legcord|WebCord)$" }, workspace = "special:communication silent" })
-- Steam -> special:steam
hl.window_rule({ match = { class = "^([Ss]team)$" }, workspace = "special:steam silent" })

-- ===== Workspace rules =====
-- Base rules give special:special (Super+W) gaps_out = 30, so it sits visibly
-- inset while music/steam/communication use the global gaps_out = 5. Match them.
hl.workspace_rule({ workspace = "special:special", gaps_out = 5 })

-- ===== Centered dialogs / floating apps =====
-- KDE portal file chooser (browser download "Save As" etc.): base rules float and
-- resize it but never center it, so it lands bottom-right. Center it.
hl.window_rule({ match = { class = "org.freedesktop.impl.portal.desktop.kde" }, center = true })
-- Same treatment for the GTK portal, in case an app uses it instead
hl.window_rule({ match = { class = "^(xdg-desktop-portal-gtk)$" }, float = true })
hl.window_rule({ match = { class = "^(xdg-desktop-portal-gtk)$" }, center = true })

-- Base rules float these but never center them; center everything that has no
-- deliberate position (PiP, screen-share banner, etc. are excluded on purpose)
hl.window_rule({ match = { class = "^(Zotero)$" }, center = true })
hl.window_rule({ match = { class = "^(blueberry\\.py)$" }, center = true })
hl.window_rule({ match = { class = "^(guifetch)$" }, center = true })
hl.window_rule({ match = { class = ".*plasmawindowed.*" }, center = true })
hl.window_rule({ match = { class = "kcm_.*" }, center = true })
hl.window_rule({ match = { class = ".*bluedevilwizard" }, center = true })
hl.window_rule({ match = { title = ".*Welcome" }, center = true })
hl.window_rule({ match = { title = "^(illogical-impulse Settings)$" }, center = true })
hl.window_rule({ match = { title = ".*Shell conflicts.*" }, center = true })

-- Loupe (image viewer): floating, centered
hl.window_rule({ match = { class = "^(org\\.gnome\\.Loupe)$" }, float = true })
hl.window_rule({
	match = { class = "^(org\\.gnome\\.Loupe)$" },
	size = { "(monitor_w*0.60)", "(monitor_h*0.70)" },
})
hl.window_rule({ match = { class = "^(org\\.gnome\\.Loupe)$" }, center = true })

-- ============================================================
-- Direct scanout for fullscreen games.
-- render.direct_scanout = 2 (custom/general.lua) means "only for content
-- type game", and Hyprland also needs the window to be the monitor's
-- SOLITARY surface. Three things were blocking it:
--   CONTENT  -- the surface never advertised content type game  -> tagged below
--   OPAQUE   -- the surface was not marked opaque                -> set below
--   SURFACES -- quickshell's bar + dock stayed mapped on the top
--               layer even while hidden -> fixed in quickshell's
--               VerticalBar.qml / Dock.qml (they now unmap on fullscreen)
-- Check with: hyprctl monitors -j | jq '.[0].directScanoutBlockedBy'
-- ============================================================
hl.window_rule({ match = { class = "^steam_app_.*" }, content = "game" })
hl.window_rule({ match = { class = "^steam_app_.*" }, opaque = true })

-- osu!lazer isn't launched via Steam (class is literally "osu!"), so it never
-- matched the steam_app_ rule above and direct scanout stayed blocked on CONTENT.
hl.window_rule({ match = { class = "^osu!$" }, content = "game" })
hl.window_rule({ match = { class = "^osu!$" }, opaque = true })

-- 2026-09-02: Marvel Rivals (NetEase, steam_app_2767030) still showed
-- solitaryBlockedBy = ["OPAQUE","SURFACES"] even with the rules above.
-- Cause: NetEase's anti-cheat spawns a second window, "NetEase Game Security",
-- same class as the game (steam_app_2767030), mapped + invisible + no input,
-- but left sitting on the SAME active workspace as the game -- a second
-- surface, which fails the solitary check regardless of the opaque rule.
-- Same class as the game itself, so match on title and hide it like
-- Steam/Discord/Spotify above.
hl.window_rule({ match = { title = "^(NetEase Game Security)$" }, workspace = "special:hidden silent" })

-- Login fade-in cover (end4-pC modules/ii/loginFade): it does its own fade, and a Hyprland
-- layer open animation would briefly show the desktop before the black cover appears.
hl.layer_rule({ match = { namespace = "quickshell:loginFade" }, no_anim = true })
