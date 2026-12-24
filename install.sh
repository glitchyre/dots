#!/usr/bin/env bash
# install.sh: set this rice up on an Arch-based system (Arch, CachyOS, Artix, ...), with
# systemd or runit. Anything it would replace is moved to a backup folder first, never
# deleted. Safe to re-run.
#
#   ./install.sh                 packages, python, fonts, links, services, themes
#   ./install.sh --dry-run       show what would happen, change nothing
#   ./install.sh links themes    run only some steps
#   ./install.sh greeter         the login screen (replaces your display manager; opt-in, systemd only)
#   ./install.sh apps            the apps whose settings are here (mpv, Neovim, Zed, Spotify, Discord, ...)
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
BACKUP="$HOME/.local/share/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
DEFAULT_STEPS=(packages python fonts links services themes)
ALL_STEPS=(packages apps python fonts links services themes greeter)
VENV="$HOME/.local/state/quickshell/.venv"   # ILLOGICAL_IMPULSE_VIRTUAL_ENV in hypr/hyprland/env.lua

DRY=0
STEPS=()
for a in "$@"; do
    case "$a" in
        --dry-run) DRY=1 ;;
        -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
        *) STEPS+=("$a") ;;
    esac
done
[ ${#STEPS[@]} -gt 0 ] || STEPS=("${DEFAULT_STEPS[@]}")

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
say()  { printf '  %s\n' "$*"; }
W() { [ $DRY = 1 ] && printf 'would '; true; }
run()  { if [ $DRY = 1 ]; then printf '  would run: %s\n' "$*"; else "$@"; fi; }
has_step() { local s; for s in "${STEPS[@]}"; do [ "$s" = "$1" ] && return 0; done; return 1; }
entries() { [ -f "$1" ] && sed 's/#.*//' "$1" | awk 'NF' | tr -s ' \t' '\n' || true; }
aur() { if command -v paru >/dev/null; then echo paru; elif command -v yay >/dev/null; then echo yay; fi; }

# The init system decides how services are turned on
if [ -d /run/systemd/system ]; then INIT=systemd
elif [ -d /run/runit ]; then INIT=runit
else INIT=other; fi
RUNSVDIR=/etc/runit/runsvdir/default                  # Artix
[ -d "$RUNSVDIR" ] || RUNSVDIR=/var/service           # Void
say "init: $INIT   $([ $DRY = 1 ] && echo '(dry run: nothing will change)')"

do_packages() {
    step "Packages"
    local helper; helper="$(aur)"
    [ -n "$helper" ] || { say "needs paru or yay for the AUR packages; skipped"; return 0; }
    local pkgs; pkgs=$(entries "$REPO/packages.txt")
    # runit: each service comes in its own small package (the systemd units ship inside the main one)
    [ $INIT = runit ] && pkgs+=$'\n'"networkmanager-runit bluez-runit power-profiles-daemon-runit"
    # shellcheck disable=SC2086
    run "$helper" -S --needed $pkgs \
        || say "some packages didn't install (see above); the other steps still run. Re-run: ./install.sh packages"
}
do_apps() {
    step "Apps"
    local helper; helper="$(aur)"
    [ -n "$helper" ] || { say "needs paru or yay for the AUR packages; skipped"; return 0; }
    # shellcheck disable=SC2046
    run "$helper" -S --needed $(entries "$REPO/apps.txt") \
        || say "some apps didn't install (see above). Re-run: ./install.sh apps"
    say "Vencord isn't a package: install it from vencord.dev, then restart Discord."
}

do_python() {
    step "Python packages for the shell (${VENV/#$HOME/~})"
    command -v uv >/dev/null || [ $DRY = 1 ] || { say "needs uv (in packages.txt); skipped"; return 0; }
    [ -x "$VENV/bin/python" ] || run uv venv --python 3.12 "$VENV"
    run uv pip install --python "$VENV/bin/python" -r "$REPO/requirements.txt"
}

do_fonts() {
    step "Fonts"
    # The shell's main font, Google Sans Flex (SIL Open Font License), isn't packaged
    if fc-list | grep -q 'Google Sans Flex'; then say "ok       Google Sans Flex"; return 0; fi
    local dir="$HOME/.local/share/fonts/google-sans-flex"
    local url=https://raw.githubusercontent.com/google/fonts/main/ofl/googlesansflex
    run mkdir -p "$dir"
    run curl -fL --retry 2 -o "$dir/GoogleSansFlex.ttf" "$url/GoogleSansFlex%5BROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf"
    run curl -fL --retry 2 -o "$dir/OFL.txt" "$url/OFL.txt"
    run fc-cache -f "$dir"
    say "$(W)install Google Sans Flex"
}

link_one() {   # link_one <source in repo> <path under ~>
    local src="$REPO/$1" dst="$HOME/$2"
    [ -e "$src" ] || { say "MISSING in repo: $1 (skipped)"; return; }
    if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
        say "ok       ~/$2"; return
    fi
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        run mkdir -p "$(dirname "$BACKUP/$2")"
        run mv "$dst" "$BACKUP/$2"
        say "$(W)back up the old ~/$2"
    fi
    run mkdir -p "$(dirname "$dst")"
    run ln -s "$src" "$dst"
    say "$(W)link   ~/$2"
}

do_links() {
    step "Linking configs into ~ (old ones go to ${BACKUP/#$HOME/~})"
    local a b
    while read -r a b; do
        if [ -n "$b" ]; then link_one "$a" "$b"; else link_one "home/$a" "$a"; fi
    done < <(sed 's/#.*//' "$REPO/links.txt" | awk 'NF')
    step "Copying files apps like to rewrite (only if missing)"
    local f
    while read -r f; do
        if [ -e "$HOME/$f" ]; then say "ok       ~/$f (already there, left alone)"
        else run install -D -m 644 "$REPO/home/$f" "$HOME/$f"; say "$(W)copy   ~/$f"; fi
    done < <(entries "$REPO/copy-once.txt")
}

do_services() {
    step "Services ($INIT)"
    case $INIT in
    systemd)
        run systemctl --user daemon-reload
        # The shell is the polkit agent; end-4's installer enables hyprpolkitagent, which would steal it.
        run systemctl --user mask hyprpolkitagent.service || true
        # Networking is left as your install set it up; the shell's network menu wants NetworkManager.
        local u
        for u in bluetooth power-profiles-daemon; do
            run sudo systemctl enable --now "$u.service" || say "could not enable $u (is its package installed?)"
        done
        # Music: mpd starts the volume bridge itself (mpd.service.d/volume.conf); mpDris2 puts
        # it on the shell's media tab
        for u in mpd mpDris2; do
            run systemctl --user enable --now "$u.service" || say "could not enable $u (is its package installed?)"
        done
        ;;
    runit)
        # A service is on when its folder in /etc/runit/sv is linked into the runsvdir
        local s
        for s in NetworkManager bluetoothd power-profiles-daemon; do
            if [ -e "$RUNSVDIR/$s" ]; then say "ok       $s"
            elif [ -d "/etc/runit/sv/$s" ]; then run sudo ln -s "/etc/runit/sv/$s" "$RUNSVDIR/"; say "$(W)turn on $s"
            else say "no runit service for $s (install its -runit package)"; fi
        done
        # No display manager without systemd yet: log in on tty1 and Hyprland starts. Sound
        # (artix-pipewire-launcher, fish/auto-Hypr.fish) and music (mpd, hypr/custom/execs.lua)
        # come up with Hyprland.
        link_one home/.config/fish/auto-Hypr.fish .config/fish/conf.d/auto-Hypr.fish
        ;;
    *)
        say "unknown init system: turn on NetworkManager, bluetooth and power-profiles-daemon yourself"
        ;;
    esac
}

do_themes() {
    step "Themes"
    # GTK: adw-gtk3-dark. Icons: Flat-Remix-Blue-Dark. Cursor: Bibata-Modern-Ice, set at login
    # by ~/.config/hypr/custom/theme.lua (it prefers the paid Osage pack if you have it).
    local ini
    for ini in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
        if [ -f "$ini" ] && grep -q '^gtk-theme-name=' "$ini"; then
            say "ok       ${ini/#$HOME/~} already picks a GTK theme"
        elif [ $DRY = 1 ]; then
            say "would add gtk-theme-name=adw-gtk3-dark to ${ini/#$HOME/~}"
        else
            mkdir -p "$(dirname "$ini")"
            [ -f "$ini" ] || echo "[Settings]" > "$ini"
            printf 'gtk-theme-name=adw-gtk3-dark\ngtk-application-prefer-dark-theme=1\n' >> "$ini"
        fi
    done
    local icons=Flat-Remix-Blue-Dark
    [ -f "$HOME/.local/share/icons/osage-icons/index.theme" ] && icons=osage-icons
    run "$HOME/.config/quickshell/end4-pC/scripts/theming/set-icon-theme.sh" "$icons"
    say "colors come from your wallpaper: pick one in the shell after logging in."
}

do_greeter() {
    step "Login screen (greetd + Quickshell greeter)"
    [ $INIT = systemd ] || { say "the greeter needs systemd for now; skipped (log in on tty1 instead)"; return 0; }
    local helper; helper="$(aur)"
    if [ -n "$helper" ]; then run "$helper" -S --needed greetd cage; else run sudo pacman -S --needed greetd cage; fi
    [ -L "$HOME/.config/qs-greeter" ] || link_one home/.config/qs-greeter .config/qs-greeter
    if [ $DRY = 1 ]; then say "would run: NO_RESTART=1 $REPO/scripts/qs-greeter.run"
    else NO_RESTART=1 "$REPO/scripts/qs-greeter.run"; fi
    run "$HOME/.local/bin/qs-greeter-sync" || say "the greeter sync finishes after your first login"
    run systemctl --user enable --now qs-greeter-sync.path
    # replaces whatever display manager you had (sddm, ly, ...)
    run sudo systemctl enable --force greetd.service
}

for s in "${ALL_STEPS[@]}"; do
    has_step "$s" && "do_$s"
done
step "Done"
[ $DRY = 1 ] && say "dry run: nothing was changed."
if [ $INIT = runit ]; then say "Log out, then log in on tty1: Hyprland starts by itself."
else say "Log out and back in (or reboot) to load everything."; fi
