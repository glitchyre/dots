import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

DialogListItem {
    id: root
    required property var device
    property bool expanded: false
    readonly property bool halfPaired: BluetoothStatus.halfPaired(device)
    readonly property bool pairing: !!device && (device.pairing || BluetoothStatus.pairingDevice === device)
    readonly property bool pairFailed: !!device && !pairing && !device.paired && BluetoothStatus.failedAddress === device.address
    pointingHandCursor: !expanded

    onClicked: expanded = !expanded
    altAction: () => expanded = !expanded
    
    component ActionButton: DialogButton {
        colBackground: Appearance.colors.colPrimary
        colBackgroundHover: Appearance.colors.colPrimaryHover
        colRipple: Appearance.colors.colPrimaryActive
        colText: Appearance.colors.colOnPrimary
    }

    contentItem: ColumnLayout {
        anchors {
            fill: parent
            topMargin: root.verticalPadding
            leftMargin: root.horizontalPadding
            rightMargin: root.horizontalPadding
        }
        spacing: 0

        RowLayout {
            // Name
            spacing: 10

            MaterialSymbol {
                iconSize: Appearance.font.pixelSize.larger
                text: Icons.getBluetoothDeviceMaterialSymbol(root.device?.icon || "")
                color: Appearance.colors.colOnSurfaceVariant
            }

            ColumnLayout {
                spacing: 2
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    color: Appearance.colors.colOnSurfaceVariant
                    elide: Text.ElideRight
                    text: root.device?.name || Translation.tr("Unknown device")
                    textFormat: Text.PlainText
                }
                StyledText {
                    visible: text.length > 0
                    Layout.fillWidth: true
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                    elide: Text.ElideRight
                    text: {
                        if (root.pairing) return Translation.tr("Pairing…");
                        if (root.halfPaired) return Translation.tr("Pairing didn't finish");
                        if (root.pairFailed) return Translation.tr("Couldn't pair. Is it in pairing mode?");
                        if (!root.device?.paired) return "";
                        let statusText = root.device?.connected ? Translation.tr("Connected") : Translation.tr("Paired");
                        if (!root.device?.batteryAvailable) return statusText;
                        statusText += ` • ${Math.round(root.device?.battery * 100)}%`;
                        return statusText;
                    }
                }
            }

            MaterialSymbol {
                text: "keyboard_arrow_down"
                iconSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colOnLayer3
                rotation: root.expanded ? 180 : 0
                Behavior on rotation {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }
        }

        RowLayout {
            visible: root.expanded && (root.device?.bonded ?? false)
            Layout.topMargin: 8
            spacing: 10
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    color: Appearance.colors.colOnSurfaceVariant
                    text: Translation.tr("Always connect")
                }
                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                    text: Translation.tr("Reconnects by itself, without asking")
                }
            }
            StyledSwitch { // BlueZ's "trusted"
                checked: root.device?.trusted ?? false
                onClicked: {
                    if (root.device) root.device.trusted = !root.device.trusted;
                    checked = Qt.binding(() => root.device?.trusted ?? false);
                }
            }
        }

        RowLayout {
            visible: root.expanded
            Layout.topMargin: 8
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                visible: root.device?.paired ?? false
                colBackground: Appearance.colors.colError
                colBackgroundHover: Appearance.colors.colErrorHover
                colRipple: Appearance.colors.colErrorActive
                colText: Appearance.colors.colOnError
                buttonText: Translation.tr("Forget")
                onClicked: root.device?.forget()
            }
            ActionButton {
                readonly property bool disconnects: !root.halfPaired && (root.device?.bonded ?? false) && root.device.connected
                enabled: !root.pairing
                buttonText: root.halfPaired ? Translation.tr("Pair again") : disconnects ? Translation.tr("Disconnect") : Translation.tr("Connect")
                onClicked: {
                    if (disconnects) root.device.disconnect();
                    else BluetoothStatus.connectDevice(root.device);
                }
            }
        }
        Item {
            Layout.fillHeight: true
        }
    }
}
