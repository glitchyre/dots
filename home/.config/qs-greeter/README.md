# qs-greeter: Quickshell login screen for greetd

A greetd greeter styled after the end-4 lock screen (wallpaper + three Material 3
toolbars). Built 2026-11-18 to replace Ly.

## How it fits together

| Piece | Where | Owner |
|---|---|---|
| Greeter code (this folder, installed copy) | `/etc/greetd/qs-greeter/` | root |
| Greeter code (editable source) | `~/.config/qs-greeter/` | you |
| Look: wallpaper, colors, avatar, font, name | `/var/lib/qs-greeter/` | you |
| Greeter's own cache/home | `/var/cache/qs-greeter/` | greeter |
| greetd config | `/etc/greetd/config.toml` | root |
| PAM (adds gnome-keyring unlock like Ly) | `/etc/pam.d/greetd` | root |

- greetd starts Hyprland as the unprivileged `greeter` user with `hyprland.lua` (your
  flat accel + sensitivity, no animations/gaps); it runs `qs -p /etc/greetd/qs-greeter` and
  exits when the greeter does. Cursor: your XCursor theme, copied by the sync to
  `/var/lib/qs-greeter/icons/qs-greeter-cursor` (XCURSOR_* set in greetd's command).
  cage was used first, but it has no input settings (default acceleration, default cursor).
- After a correct password the greeter plays a short fade and asks greetd to run
  `/usr/bin/start-hyprland` (greetd sources /etc/profile first, like Ly) with `XDG_SESSION_TYPE=wayland`
  and `XDG_CURRENT_DESKTOP=XDG_SESSION_DESKTOP=Hyprland`, the same as Ly did.
  Override with `sessionCommand` / `sessionEnv` keys in `/var/lib/qs-greeter/user.json`
  (greetd joins `sessionCommand` with spaces into one unquoted shell line).
- `~/.local/bin/qs-greeter-sync` copies your current look into `/var/lib/qs-greeter`.
  It runs automatically (`systemctl --user status qs-greeter-sync.path`) when end-4
  regenerates colors or your end-4 config changes.

## Testing

- `QS_GREETER_TEST=1 QS_GREETER_ASSETS=<dir> qs -p ~/.config/qs-greeter`: normal window,
  fake login (the password is the word `test`), never launches or powers off anything.
- `QS_GREETER_DRYRUN=1` (set in greetd's command): real greetd + PAM password check,
  but cancels instead of starting a session.

## Updating the installed greeter

    sudo cp -rT ~/.config/qs-greeter /etc/greetd/qs-greeter

`system/` holds the system files: `config.toml.final` / `config.toml.dryrun` for
`/etc/greetd/config.toml` and `pam.d-greetd` for `/etc/pam.d/greetd`, e.g.

    sudo install -m 644 ~/.config/qs-greeter/system/config.toml.final /etc/greetd/config.toml

## If the login screen ever breaks

Ly was uninstalled on 2026-11-18 (greetd replaced it). Recovery:

1. Ctrl+Alt+F2 for a text console, log in there.
2. Quick fallback without Hyprland: in /etc/greetd/config.toml swap the `command =`
   line for the commented cage line (no input settings, but no Hyprland involved),
   then `sudo systemctl restart greetd`.
3. Or bring Ly back: `sudo pacman -S ly`, `sudo systemctl disable greetd`,
   `sudo systemctl enable ly@tty1`, reboot.
