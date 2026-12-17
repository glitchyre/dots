pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property bool available: Bluetooth.adapters.values.length > 0
    readonly property bool enabled: Bluetooth.defaultAdapter?.enabled ?? false
    readonly property BluetoothDevice firstActiveDevice: Bluetooth.devices.values.find(device => device.connected) ?? null
    readonly property int activeDeviceCount: Bluetooth.devices.values.filter(device => device.connected).length
    readonly property bool connected: Bluetooth.devices.values.some(d => d.connected)

    function sortFunction(a, b) {
        // Ones with meaningful names before MAC addresses
        const macRegex = /^([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}$/;
        const aIsMac = macRegex.test(a.name);
        const bIsMac = macRegex.test(b.name);
        if (aIsMac !== bIsMac)
            return aIsMac ? 1 : -1;

        // Alphabetical by name
        return a.name.localeCompare(b.name);
    }
    property list<var> connectedDevices: Bluetooth.devices.values.filter(d => d.connected).sort(sortFunction)
    property list<var> pairedButNotConnectedDevices: Bluetooth.devices.values.filter(d => d.paired && !d.connected).sort(sortFunction)
    property list<var> unpairedDevices: Bluetooth.devices.values.filter(d => !d.paired && !d.connected).sort(sortFunction)
    readonly property list<var> connectedBatteryDevices: connectedDevices.filter(device => device.batteryAvailable && Number.isFinite(Number(device.battery)))
    readonly property var primaryConnectedDevice: firstActiveDevice ?? connectedDevices[0] ?? null
    readonly property var primaryBatteryDevice: hasBattery(primaryConnectedDevice)
        ? primaryConnectedDevice
        : connectedBatteryDevices[0] ?? null
    property list<var> friendlyDeviceList: [
        ...connectedDevices,
        ...pairedButNotConnectedDevices,
        ...unpairedDevices
    ]

    function hasBattery(device): bool {
        return !!device && device.batteryAvailable && Number.isFinite(Number(device.battery));
    }

    function togglePower() {
        const adapter = Bluetooth.defaultAdapter;
        if (!adapter) return;
        adapter.enabled = !adapter.enabled;
    }

    // ── Connecting and pairing ──
    // BlueZ only saves a pairing's key ("bonded") while the adapter is pairable, and it isn't by
    // default. Pairing without that looks fine (paired, connected), but bluetoothd then drops
    // everything a controller, mouse or keyboard sends ("Rejected connection from !bonded device").
    // So one click does it all: pairable on, pair, connect, pairable off. Trust (the device may
    // reconnect by itself) is the "Always connect" switch in its row.
    property BluetoothDevice pairingDevice: null
    property string failedAddress: "" // last device that didn't pair, for the hint in its row
    // A half-paired device can only be fixed by forgetting it and pairing again, and it has to be
    // back in pairing mode for that: wait for it to show up
    property string repairAddress: ""
    property string repairName: ""
    readonly property BluetoothDevice repairDevice: root.repairAddress === "" ? null
        : Bluetooth.devices.values.find(d => d.address === root.repairAddress && !d.paired) ?? null

    function halfPaired(device): bool {
        return !!device && device.paired && !device.bonded;
    }

    function connectDevice(device) {
        if (!device || root.pairingDevice) return;
        root.failedAddress = "";
        if (device.bonded) {
            device.connect();
        } else if (device.paired) {
            root.repairName = device.name;
            root.repairAddress = device.address;
            giveUpTimer.restart();
            device.forget();
        } else {
            root.startPairing(device);
        }
    }

    function startPairing(device) {
        root.repairAddress = "";
        root.pairingDevice = device;
        Bluetooth.defaultAdapter.pairable = true;
        giveUpTimer.restart();
        pairTimer.restart();
    }

    function endPairing() {
        pairTimer.stop();
        pairedTimer.stop();
        giveUpTimer.stop();
        root.pairingDevice = null;
        root.repairAddress = "";
        if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.pairable = false;
    }

    onRepairDeviceChanged: if (root.repairDevice) repairTimer.restart()

    Timer { // the forgotten device lingers for a moment before it's really gone
        id: repairTimer
        interval: 1000
        onTriggered: if (root.repairDevice) root.startPairing(root.repairDevice)
    }
    Timer { // let "pairable" reach the adapter first
        id: pairTimer
        interval: 300
        onTriggered: root.pairingDevice?.pair()
    }
    Connections {
        target: root.pairingDevice
        function onPairingChanged() {
            if (root.pairingDevice && !root.pairingDevice.pairing) pairedTimer.restart();
        }
    }
    Timer {
        id: pairedTimer
        interval: 300
        onTriggered: {
            const device = root.pairingDevice;
            if (device?.bonded) {
                // Not device.connect(): that refuses when the radio link is already up, which it is
                // right after pairing, while the controller/mouse part still has to be connected
                Quickshell.execDetached(["dbus-send", "--system", "--print-reply", "--dest=org.bluez",
                    device.dbusPath, "org.bluez.Device1.Connect"]);
            } else {
                root.failedAddress = device?.address ?? "";
            }
            root.endPairing();
        }
    }
    Timer {
        id: giveUpTimer
        interval: 60000
        onTriggered: {
            root.failedAddress = root.pairingDevice?.address ?? "";
            if (root.pairingDevice?.pairing) root.pairingDevice.cancelPair();
            root.endPairing();
        }
    }
}
