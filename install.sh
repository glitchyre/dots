#!/usr/bin/env bash
# install.sh: put this rice on top of end-4's dots (install those first). Anything it
# would replace is moved to a backup folder first, never deleted. Safe to re-run.
#
#   ./install.sh                 packages, links, services, themes
#   ./install.sh --dry-run       show what would happen, change nothing
#   ./install.sh links themes    run only some steps
#   ./install.sh greeter         the login screen (replaces your display manager; opt-in)
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
BACKUP="$HOME/.local/share/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
DEFAULT_STEPS=(packages links services themes)
ALL_STEPS=(packages links services themes greeter)

DRY=0
STEPS=()
for a in "$@"; do
    case "$a" in
        --dry-run) DRY=1 ;;
        -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
        *) STEPS+=("$a") ;;
    esac
done
[ ${#STEPS[@]} -gt 0 ] || STEPS=("${DEFAULT_STEPS[@]}")

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
say()  { printf '  %s\n' "$*"; }
W() { [ $DRY = 1 ] && printf 'would '; true; }
run()  { if [ $DRY = 1 ]; then printf '  would run: %s\n' "$*"; else "$@"; fi; }
has_step() { local s; for s in "${STEPS[@]}"; do [ "$s" = "$1" ] && return 0; done; return 1; }
entries() { [ -f "$1" ] && sed 's/#.*//' "$1" | awk 'NF' || true; }
aur() { if command -v paru >/dev/null; then echo paru; elif command -v yay >/dev/null; then echo yay; fi; }

[ -d "$HOME/.config/quickshell/ii" ] || [ -d "$HOME/.config/hypr" ] \
    || say "note: end-4's dots don't seem to be installed; this rice is built on them (see README)"

do_packages() {
    step "Packages"
    local helper; helper="$(aur)"
    [ -n "$helper" ] || { say "needs paru or yay for the AUR packages; skipped"; return 0; }
    # shellcheck disable=SC2046
    run "$helper" -S --needed $(entries "$REPO/packages.txt")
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
    done < <(entries "$REPO/links.txt")
    step "Copying files apps like to rewrite (only if missing)"
    local f
    while read -r f; do
        if [ -e "$HOME/$f" ]; then say "ok       ~/$f (already there, left alone)"
        else run install -D -m 644 "$REPO/home/$f" "$HOME/$f"; say "$(W)copy   ~/$f"; fi
    done < <(entries "$REPO/copy-once.txt")
}

do_services() {
    step "Services"
    run systemctl --user daemon-reload
    # The shell is the polkit agent; end-4's installer enables hyprpolkitagent, which would steal it.
    run systemctl --user mask hyprpolkitagent.service || true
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
say "Log out and back in (or reboot) to load everything."
