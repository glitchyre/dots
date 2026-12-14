pragma Singleton
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

/**
 * A nice wrapper for date and time strings.
 */
Singleton {
    id: root

    property alias inhibit: idleInhibitor.enabled
    inhibit: false

    // Hyprland 0.57 ignores the Wayland inhibitor below (its surface is 0x0, so it has no visible region), and hypridle
    // locked anyway. hypridle also honors logind idle inhibitors, so hold one of those while Keep awake is on
    // (systemd-inhibit, or elogind-inhibit on systems without systemd; the outer sh execs into whichever exists, so the
    // process tree is unchanged). The inner loop ends (releasing the lock) within 5 s if the inhibitor or Quickshell
    // itself goes away, so a crash or restart never leaves a stale lock behind.
    onInhibitChanged: inhibitProc.running = root.inhibit

    Process {
        id: inhibitProc
        command: ["sh", "-c", "for i in systemd-inhibit elogind-inhibit; do command -v $i >/dev/null && exec $i \"$@\"; done; exit 1", "sh",
            "--what=idle", "--mode=block", "--who=Quickshell", "--why=Keep awake is on",
            "sh", "-c", "qs=$(ps -o ppid= -p $PPID | tr -d ' '); while kill -0 $PPID 2>/dev/null && kill -0 \"$qs\" 2>/dev/null; do sleep 5; done"]
        onExited: if (root.inhibit) inhibitRetry.start()
    }

    Timer {
        id: inhibitRetry
        interval: 2000
        onTriggered: if (root.inhibit && !inhibitProc.running) inhibitProc.running = true
    }

    Connections {
        target: Persistent
        function onReadyChanged() {
            root.inhibit = Persistent.states.idle.inhibit;
        }
    }

    function toggleInhibit(active = null) {
        if (active !== null) {
            root.inhibit = active;
        } else {
            root.inhibit = !root.inhibit;
        }
        Persistent.states.idle.inhibit = root.inhibit;
    }

    IdleInhibitor {
        id: idleInhibitor
        window: PanelWindow {
            // Inhibitor requires a "visible" surface
            // Actually not lol
            implicitWidth: 0
            implicitHeight: 0
            color: "transparent"
            // Just in case...
            anchors {
                right: true
                bottom: true
            }
            // Make it not interactable
            mask: Region {
                item: null
            }
        }
    }
}