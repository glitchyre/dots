# Start Hyprland when logging in on tty1. For machines without a login screen: install.sh
# links this into ~/.config/fish/conf.d on runit systems (the greeter needs systemd).
if status is-login; and test -z "$WAYLAND_DISPLAY$DISPLAY"; and test "$XDG_VTNR" = 1
    mkdir -p ~/.cache
    if test -d /run/systemd/system
        exec start-hyprland > ~/.cache/hyprland.log 2>&1
    else
        # Without systemd nothing starts a D-Bus session bus or PipeWire for us. The session
        # gets its own bus, and PipeWire starts before Hyprland so the shell finds it.
        # "restart" clears a PipeWire left over from the last session (it was on the old bus).
        exec dbus-run-session sh -c 'command -v artix-pipewire-launcher >/dev/null && artix-pipewire-launcher restart >/dev/null 2>&1; exec start-hyprland' > ~/.cache/hyprland.log 2>&1
    end
end
