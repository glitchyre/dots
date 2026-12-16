//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QS_NO_RELOAD_POPUP=1
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Services.Greetd
import qs

/**
 * greetd greeter styled after the end-4 (illogical-impulse) lock screen:
 * full wallpaper + three Material 3 toolbars at the bottom.
 * Runs under cage as the `greeter` user; see install notes in README.md.
 */
ShellRoot {
    id: root

    property bool busy: false // waiting on PAM / greetd
    property bool leaving: false // exit animation before handing over to the session
    property bool failed: false
    property string message: "" // replaces the placeholder (errors, extra PAM prompts)
    property string pendingResponse: ""
    property bool hasPending: false
    property bool awaitingPrompt: false // PAM asked something beyond the password
    property bool createWhenIdle: false
    // The last attempt ended in a wrong password. greetd ends that attempt itself, so cleaning it up
    // afterwards can come back as an error ("unable to send message: ..."), which used to replace
    // "Incorrect password" on screen. Until the next submit, such errors only go to the log.
    property bool authFailed: false

    function submit() {
        if (root.busy || root.leaving)
            return;
        const text = field.text;
        if (root.awaitingPrompt) {
            root.awaitingPrompt = false;
            root.busy = true;
            field.text = "";
            Greetd.respond(text);
            return;
        }
        root.failed = false;
        root.authFailed = false;
        root.message = "";
        root.busy = true;

        if (Theme.testMode) {
            testAuth.password = text;
            testAuth.restart();
            return;
        }
        if (!Greetd.available) {
            root.fail("greetd is not running");
            return;
        }
        root.pendingResponse = text;
        root.hasPending = true;
        if (Greetd.state === GreetdState.Inactive) {
            Greetd.createSession(Theme.username);
        } else {
            // A stale session is still open: cancel it, create once greetd is idle
            root.createWhenIdle = true;
            Greetd.cancelSession();
        }
    }

    function fail(text) {
        root.busy = false;
        root.hasPending = false;
        root.pendingResponse = "";
        root.awaitingPrompt = false;
        root.failed = true;
        root.message = text;
        field.text = "";
        shake.restart();
        field.forceActiveFocus();
    }

    // Play the exit animation first: greetd wants the greeter gone right after launch()
    function leave() {
        root.leaving = true;
        exitTimer.restart();
    }

    function launchSession() {
        if (Theme.testMode || Theme.dryRun) {
            console.log(`[greeter] ${Theme.testMode ? "test mode" : "dry run"}: authenticated, would launch ${JSON.stringify(Theme.sessionCommand)}`);
            if (!Theme.testMode)
                Greetd.cancelSession();
            root.busy = false;
            root.leaving = false;
            root.message = `Password OK (${Theme.testMode ? "test mode" : "dry run"})`;
            field.text = "";
            field.forceActiveFocus();
            return;
        }
        Greetd.launch(Theme.sessionCommand, Theme.sessionEnv, true);
    }

    function power(action) {
        if (Theme.testMode) {
            console.log(`[greeter] test mode: would run systemctl ${action}`);
            return;
        }
        Quickshell.execDetached(["systemctl", action]);
    }

    // ---- Night light: follow the desktop's end-4 schedule with hyprsunset ----
    // (not in test mode: the desktop session runs its own night light then)
    QtObject {
        id: nightLight
        readonly property var cfg: Theme.user.nightLight ?? ({})
        property bool on: false
        property bool started: false
        function minutes(s) {
            const p = (s ?? "0:0").split(":");
            return Number(p[0]) * 60 + Number(p[1]);
        }
        function inBetween(t, from, to) {
            return from < to ? (t >= from && t <= to) : (t >= from || t <= to);
        }
        function evaluate() {
            if (Theme.testMode || !cfg.automatic)
                return;
            const now = new Date();
            const shouldBeOn = inBetween(now.getHours() * 60 + now.getMinutes(), minutes(cfg.from), minutes(cfg.to));
            if (shouldBeOn === on)
                return;
            on = shouldBeOn;
            const temp = `${cfg.temperature ?? 5000}`;
            if (on && !started) {
                started = true;
                Quickshell.execDetached(["hyprsunset", "-t", temp]); // exits with the greeter's Hyprland
            } else if (started) {
                Quickshell.execDetached(on ? ["hyprctl", "hyprsunset", "temperature", temp] : ["hyprctl", "hyprsunset", "identity"]);
            }
        }
    }
    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: nightLight.evaluate()
    }

    Timer {
        id: testAuth
        property string password
        interval: 500
        onTriggered: password === "test" ? root.leave() : root.fail("Incorrect password")
    }

    Timer {
        id: exitTimer
        interval: 380
        onTriggered: root.launchSession()
    }

    Connections {
        target: Greetd
        enabled: !Theme.testMode

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) {
                if (root.hasPending) {
                    Greetd.respond(root.pendingResponse);
                    root.pendingResponse = "";
                    root.hasPending = false;
                } else {
                    root.busy = false;
                    root.awaitingPrompt = true;
                    root.message = message.trim();
                    field.forceActiveFocus();
                }
            } else if (error) {
                root.message = message.trim();
            }
        }
        function onAuthFailure(message) {
            console.log("[greeter] auth failure:", message);
            root.authFailed = true;
            root.fail("Incorrect password");
        }
        function onError(error) {
            console.warn("[greeter] greetd error:", error);
            if (root.authFailed) {
                root.busy = false;   // keep "Incorrect password" on screen; this is the failed attempt's cleanup
            } else {
                root.fail(error);
            }
            if (Greetd.state !== GreetdState.Inactive)
                Greetd.cancelSession();
        }
        function onReadyToLaunch() {
            root.leave();
        }
        function onStateChanged() {
            if (root.createWhenIdle && Greetd.state === GreetdState.Inactive) {
                root.createWhenIdle = false;
                Greetd.createSession(Theme.username);
            }
        }
    }

    FloatingWindow {
        id: window
        visible: true
        title: "Greeter"
        color: "black"
        // cage makes it fullscreen; the size only matters in test mode
        implicitWidth: Theme.testMode ? 1600 : 2560
        implicitHeight: Theme.testMode ? 900 : 1440

        Item {
            id: stage
            anchors.fill: parent

            property real toolbarScale: 0.9
            property real toolbarOpacity: 0
            Behavior on toolbarScale {
                NumberAnimation {
                    duration: 500
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.expressiveFastSpatial
                }
            }
            Behavior on toolbarOpacity {
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.expressiveEffects
                }
            }

            // Fade in once the wallpaper is decoded (or after a short timeout)
            property bool revealed: false
            function reveal() {
                if (stage.revealed)
                    return;
                stage.revealed = true;
                veilOut.start();
                stage.toolbarScale = 1;
                stage.toolbarOpacity = 1;
                field.forceActiveFocus();
            }
            Timer {
                interval: 800
                running: true
                onTriggered: stage.reveal()
            }

            Connections {
                target: root
                function onLeavingChanged() {
                    if (root.leaving) {
                        stage.toolbarScale = 0.95;
                        stage.toolbarOpacity = 0;
                        veilIn.start();
                    } else {
                        veilIn.stop();
                        veil.opacity = 0;
                        stage.toolbarScale = 1;
                        stage.toolbarOpacity = 1;
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onPressed: field.forceActiveFocus()
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.background
            }

            Image {
                id: wallpaper
                anchors.fill: parent
                source: Theme.wallpaper
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                visible: !Theme.centeredEnabled
                sourceSize: Qt.size(window.width, window.height)
                onStatusChanged: if (status === Image.Ready || status === Image.Error) stage.reveal()
            }

            // ---- end-4 "centered wallpaper" lock look (CenteredWallpaper.qml, locked state):
            // solid color everywhere, the wallpaper shown inside a Material shape ----
            Rectangle {
                anchors.fill: parent
                visible: Theme.centeredEnabled
                color: Theme.centeredColor
            }
            MaterialShape {
                id: centeredShape
                visible: Theme.centeredEnabled
                anchors.centerIn: parent
                implicitSize: Theme.centeredSize
                shape: Theme.centeredShape
                color: Theme.centeredColor
                property real zoom: 1
                scale: zoom

                layer.enabled: visible
                layer.effect: OpacityMask {
                    maskSource: MaterialShape {
                        width: centeredShape.width
                        height: centeredShape.height
                        shape: Theme.centeredShape
                    }
                }

                Image {
                    id: centeredImage
                    anchors.centerIn: parent
                    // end-4: the screen-shaped image at 1.08 * size / min(screen dimension)
                    readonly property real k: 1.08 * Theme.centeredSize / Math.max(Theme.centeredSize, Math.min(window.width, window.height))
                    width: window.width * k
                    height: window.height * k
                    source: Theme.centeredEnabled ? Theme.wallpaper : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    mipmap: true
                    sourceSize: Qt.size(window.width, window.height)
                    property real zoom: 1
                    scale: zoom / centeredShape.zoom
                }

                // Click = the lock screen's "thump"
                SequentialAnimation {
                    id: thumpShape
                    NumberAnimation { target: centeredShape; property: "zoom"; to: 1.06; duration: 300; easing.type: Easing.OutQuad }
                    NumberAnimation { target: centeredShape; property: "zoom"; to: 1.0; duration: 500; easing.type: Easing.InOutQuad }
                }
                SequentialAnimation {
                    id: thumpImage
                    PauseAnimation { duration: 200 }
                    NumberAnimation { target: centeredImage; property: "zoom"; to: 1.08; duration: 250; easing.type: Easing.OutQuad }
                    NumberAnimation { target: centeredImage; property: "zoom"; to: 1.0; duration: 350; easing.type: Easing.InOutQuad }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        field.forceActiveFocus();
                        if (!thumpShape.running && !thumpImage.running) {
                            thumpShape.restart();
                            thumpImage.restart();
                        }
                    }
                }
            }

            // ---- Main toolbar: password ----
            Island {
                id: mainIsland
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: 20
                }
                scale: stage.toolbarScale
                opacity: stage.toolbarOpacity

                TextField {
                    id: field
                    Layout.fillHeight: true
                    Layout.rightMargin: -Layout.leftMargin
                    implicitWidth: 200
                    padding: 10
                    clip: true

                    echoMode: TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    readOnly: root.busy || root.leaving // keeps focus, unlike enabled: false
                    placeholderText: root.message !== "" ? root.message : root.awaitingPrompt ? "" : Theme.testMode ? "Test mode: type test" : "Enter password"
                    placeholderTextColor: Theme.subtext

                    // The characters are drawn as Material shapes below
                    color: "transparent"
                    selectedTextColor: "transparent"
                    selectionColor: "transparent"
                    cursorDelegate: Item {}
                    renderType: Text.NativeRendering
                    font {
                        family: Theme.mainFont
                        pixelSize: 15
                        variableAxes: Theme.mainAxes
                        hintingPreference: Font.PreferFullHinting
                    }
                    background: Rectangle {
                        color: Theme.layer1
                        radius: height / 2
                    }

                    onAccepted: root.submit()
                    Keys.onEscapePressed: text = ""

                    PasswordChars {
                        anchors {
                            fill: parent
                            leftMargin: field.padding
                            rightMargin: field.padding
                        }
                        length: field.text.length
                        selectionStart: field.selectionStart
                        selectionEnd: field.selectionEnd
                        cursorPosition: field.cursorPosition
                    }

                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: field.width - 8
                            height: field.height
                            radius: height / 2
                        }
                    }

                    SequentialAnimation {
                        id: shake
                        NumberAnimation { target: field; property: "Layout.leftMargin"; to: -30; duration: 50 }
                        NumberAnimation { target: field; property: "Layout.leftMargin"; to: 30; duration: 50 }
                        NumberAnimation { target: field; property: "Layout.leftMargin"; to: -15; duration: 40 }
                        NumberAnimation { target: field; property: "Layout.leftMargin"; to: 15; duration: 40 }
                        NumberAnimation { target: field; property: "Layout.leftMargin"; to: 0; duration: 30 }
                    }
                }

                IconButton {
                    id: confirm
                    icon: root.busy ? "progress_activity" : "arrow_right_alt"
                    spinning: root.busy
                    iconSize: 24
                    baseColor: Theme.primary
                    iconColor: Theme.onPrimary
                    hoverColor: Theme.mix(Theme.onPrimary, Theme.primary, 0.08)
                    pressColor: Theme.mix(Theme.onPrimary, Theme.primary, 0.16)
                    onClicked: root.submit()
                }
            }

            // ---- Left toolbar: who is logging in ----
            Island {
                id: leftIsland
                anchors {
                    right: mainIsland.left
                    top: mainIsland.top
                    bottom: mainIsland.bottom
                    rightMargin: 10
                }
                scale: stage.toolbarScale
                opacity: stage.toolbarOpacity

                Item {
                    implicitWidth: 40
                    implicitHeight: 40
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theme.secondaryContainer
                        visible: avatar.status !== Image.Ready
                        Text {
                            anchors.centerIn: parent
                            text: "person"
                            color: Theme.onSecondaryContainer
                            font.family: Theme.iconFont
                            font.pixelSize: 22
                            font.variableAxes: ({ "FILL": 1, "opsz": 22 })
                        }
                    }
                    Image {
                        id: avatar
                        anchors.fill: parent
                        source: Theme.avatar
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(80, 80)
                        asynchronous: true
                        visible: false
                    }
                    OpacityMask {
                        anchors.fill: parent
                        source: avatar
                        visible: avatar.status === Image.Ready
                        maskSource: Rectangle {
                            width: 40
                            height: 40
                            radius: 20
                        }
                    }
                }

                Text {
                    Layout.leftMargin: 4
                    Layout.rightMargin: 12
                    Layout.alignment: Qt.AlignVCenter
                    text: Theme.displayName
                    color: Theme.onSurfaceVariant
                    renderType: Text.NativeRendering
                    font {
                        family: Theme.mainFont
                        pixelSize: 15
                        variableAxes: Theme.mainAxes
                    }
                }
            }

            // ---- Right toolbar: sleep / power off / restart ----
            Island {
                id: rightIsland
                anchors {
                    left: mainIsland.right
                    top: mainIsland.top
                    bottom: mainIsland.bottom
                    leftMargin: 10
                }
                scale: stage.toolbarScale
                opacity: stage.toolbarOpacity

                IconButton {
                    icon: "dark_mode"
                    onClicked: root.power("suspend")
                }
                IconButton {
                    icon: "power_settings_new"
                    onClicked: root.power("poweroff")
                }
                IconButton {
                    icon: "restart_alt"
                    onClicked: root.power("reboot")
                }
            }

            // Black veil: fades out on start, back in before handing over to the session
            Rectangle {
                id: veil
                anchors.fill: parent
                color: "black"
                opacity: 1
                NumberAnimation {
                    id: veilOut
                    target: veil
                    property: "opacity"
                    to: 0
                    duration: 700
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    id: veilIn
                    target: veil
                    property: "opacity"
                    to: 1
                    duration: 350
                    easing.type: Easing.InCubic
                }
            }
        }
    }
}
