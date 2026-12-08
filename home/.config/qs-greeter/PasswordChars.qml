pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs

// end-4's lock-screen password characters: each typed char pops in as a Material shape
Flickable {
    id: root
    required property int length
    property int selectionStart
    property int selectionEnd
    property int cursorPosition
    property int charSize: 20

    interactive: false
    clip: true
    contentWidth: dotsRow.implicitWidth
    contentHeight: height
    contentX: Math.max(contentWidth - width, 0)
    Behavior on contentX {
        NumberAnimation {
            duration: 350
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveFastSpatial
        }
    }

    Rectangle {
        id: cursor
        anchors {
            verticalCenter: parent.verticalCenter
            left: parent.left
            leftMargin: root.charSize * root.cursorPosition
        }
        color: Theme.primary
        implicitWidth: 2
        implicitHeight: root.charSize
        Behavior on anchors.leftMargin {
            NumberAnimation {
                duration: 350
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveFastSpatial
            }
        }
    }

    Row {
        id: dotsRow
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
            leftMargin: -1
        }
        spacing: 0
        Repeater {
            model: ScriptModel {
                values: Array(root.length)
            }
            delegate: Rectangle {
                id: charItem
                required property int index
                implicitWidth: root.charSize
                implicitHeight: root.charSize
                property bool selected: index >= root.selectionStart && index < root.selectionEnd
                color: selected ? Theme.secondaryContainer : "transparent"

                MaterialShape {
                    id: shape
                    anchors.centerIn: parent
                    property list<var> charShapes: [MaterialShape.Shape.Clover4Leaf, MaterialShape.Shape.Arrow, MaterialShape.Shape.Pill, MaterialShape.Shape.SoftBurst, MaterialShape.Shape.Diamond, MaterialShape.Shape.ClamShell, MaterialShape.Shape.Pentagon]
                    shape: charShapes[charItem.index % charShapes.length]
                    color: charItem.selected ? Theme.onSecondaryContainer : Theme.primary
                    implicitSize: 0
                    opacity: 0
                    scale: 0.5
                    Component.onCompleted: appear.start()

                    ParallelAnimation {
                        id: appear
                        NumberAnimation {
                            target: shape
                            property: "opacity"
                            to: 1
                            duration: 50
                        }
                        NumberAnimation {
                            target: shape
                            property: "scale"
                            to: 1
                            duration: 200
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveFastSpatial
                        }
                        NumberAnimation {
                            target: shape
                            property: "implicitSize"
                            to: 18
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveFastSpatial
                        }
                        ColorAnimation {
                            target: shape
                            property: "color"
                            from: Theme.primary
                            to: Theme.onSurfaceVariant
                            duration: 1000
                        }
                    }
                }
            }
        }
    }
}
