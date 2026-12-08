import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs

// end-4's Material 3 expressive toolbar (modules/common/widgets/Toolbar.qml)
Item {
    id: root
    property real padding: 8
    property alias spacing: row.spacing
    default property alias content: row.data

    implicitWidth: background.implicitWidth
    implicitHeight: background.implicitHeight

    RectangularShadow {
        anchors.fill: background
        radius: background.radius
        blur: 9 // 0.9 * elevationMargin
        offset: Qt.vector2d(0, 1)
        spread: 1
        color: Theme.shadow
        cached: true
    }

    Rectangle {
        id: background
        anchors.fill: parent
        color: Theme.surfaceContainer
        implicitHeight: 56
        implicitWidth: row.implicitWidth + root.padding * 2
        radius: height / 2

        RowLayout {
            id: row
            spacing: 4
            anchors {
                fill: parent
                margins: root.padding
            }
        }
    }
}
