import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

/**
 * Login fade-in (added 2026-11-18): after logging in through the greeter (which fades to
 * black), the desktop fades in from black instead of popping in.
 * Only on the first shell start of a Hyprland session: a marker in this Hyprland instance's
 * runtime dir makes shell restarts skip it, and every new login gets a new instance dir.
 * Click-through, and it removes itself after a hard timeout no matter what.
 */
Scope {
    id: root

    readonly property string marker: `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr/${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")}/qs-login-fade-done`
    property bool active: false // decided once the marker check finishes
    property bool decided: false
    property real coverOpacity: 1

    FileView {
        path: root.marker
        blockLoading: true
        onLoaded: root.decided = true // marker exists: shell restart, skip
        onLoadFailed: {
            root.active = true;
            root.decided = true;
            Quickshell.execDetached(["touch", root.marker]);
        }
    }

    // Start fading shortly after the panels are created, so they have drawn underneath
    Timer {
        id: startFade
        interval: 250
        running: root.active && Config.ready
        onTriggered: fade.start()
    }
    NumberAnimation {
        id: fade
        target: root
        property: "coverOpacity"
        to: 0
        duration: 650
        easing.type: Easing.OutCubic
        onFinished: root.active = false
    }
    Timer { // Never stay on screen, whatever happens
        interval: 4000
        running: root.active
        onTriggered: root.active = false
    }

    Variants {
        model: root.active ? Quickshell.screens : []

        PanelWindow {
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:loginFade"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "transparent"
            mask: Region {} // click-through

            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: root.coverOpacity
            }
        }
    }
}
