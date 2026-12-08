import QtQuick
import QtQuick.Layouts
import qs

// Round icon button like end-4's IconToolbarButton
Rectangle {
    id: root
    property string icon
    property int iconSize: 22
    property real fill: 0
    property color iconColor: Theme.onSurfaceVariant
    property color baseColor: "transparent"
    property color hoverColor: Theme.alpha(Theme.onSurfaceVariant, 0.1)
    property color pressColor: Theme.alpha(Theme.onSurfaceVariant, 0.18)
    property bool interactive: true
    property bool spinning: false
    signal clicked

    Layout.fillHeight: true
    implicitWidth: height
    implicitHeight: 40
    radius: height / 2
    color: !interactive ? baseColor : mouse.pressed ? pressColor : mouse.containsMouse ? hoverColor : baseColor
    Behavior on color {
        ColorAnimation {
            duration: 150
        }
    }

    Text {
        id: iconText
        anchors.centerIn: parent
        text: root.icon
        RotationAnimator on rotation {
            running: root.spinning
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
        }
        Connections {
            target: root
            function onSpinningChanged() {
                if (!root.spinning)
                    iconText.rotation = 0;
            }
        }
        color: root.iconColor
        renderType: Text.NativeRendering
        font {
            family: Theme.iconFont
            pixelSize: root.iconSize
            hintingPreference: Font.PreferNoHinting
            weight: root.fill > 0.5 ? Font.DemiBold : Font.Normal
            variableAxes: ({ "FILL": root.fill > 0.5 ? 1 : 0, "opsz": root.iconSize })
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
