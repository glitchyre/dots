pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Greeter theme + data. Everything comes from the assets dir, which
 * `qs-greeter-sync` fills from the user's end-4 setup (the greeter runs as the
 * `greeter` user and can't read the user's home):
 *   user.json    username, displayName, wallpaper, avatar, optional session overrides
 *   colors.json  end-4's generated lock-screen palette (colors-lock.json)
 *   fonts/       Google Sans Flex (a user font, so not visible system-wide)
 */
Singleton {
    id: root

    // QS_GREETER_TEST=1   normal window, fake auth (password "test"), launches nothing
    // QS_GREETER_DRYRUN=1 real greetd + PAM, but cancels instead of starting the session
    readonly property bool testMode: Quickshell.env("QS_GREETER_TEST") === "1"
    readonly property bool dryRun: Quickshell.env("QS_GREETER_DRYRUN") === "1"
    readonly property string assetsDir: Quickshell.env("QS_GREETER_ASSETS") || "/var/lib/qs-greeter"

    property var user: ({})
    property var colors: ({})

    function parse(text) {
        try {
            return JSON.parse(text);
        } catch (e) {
            console.warn("[greeter] could not parse json:", e);
            return {};
        }
    }

    FileView {
        path: `${root.assetsDir}/user.json`
        blockLoading: true
        onLoaded: root.user = root.parse(text())
        onLoadFailed: console.warn("[greeter] no user.json in", root.assetsDir)
    }
    FileView {
        path: `${root.assetsDir}/colors.json`
        blockLoading: true
        onLoaded: root.colors = root.parse(text())
        onLoadFailed: console.warn("[greeter] no colors.json in", root.assetsDir)
    }

    // ---- user / session ----
    readonly property string username: user.username ?? ""
    readonly property string displayName: (user.displayName ?? "").trim() || username
    readonly property string wallpaper: user.wallpaper ? `file://${assetsDir}/${user.wallpaper}` : ""
    readonly property string avatar: user.avatar ? `file://${assetsDir}/${user.avatar}` : ""
    // greetd runs the session as: /bin/sh -c "[ -f /etc/profile ] && . /etc/profile;
    // [ -f $HOME/.profile ] && . $HOME/.profile; exec <cmd joined with spaces>"
    // so the parts are NOT quoted: pass a plain shell command line. Sourcing /etc/profile
    // is what Ly's setup.sh did too, so this matches the Ly session exactly.
    readonly property var sessionCommand: user.sessionCommand ?? ["/usr/bin/start-hyprland"]
    readonly property var sessionEnv: user.sessionEnv ?? ["XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=Hyprland", "XDG_SESSION_DESKTOP=Hyprland"]

    // ---- end-4 "centered wallpaper" lock look ----
    readonly property var centered: user.centered ?? ({ "enabled": false })
    readonly property bool centeredEnabled: centered.enabled === true
    readonly property int centeredSize: centered.size ?? 400
    readonly property int centeredShape: shapeIndex(centered.shape ?? "Cookie12Sided")
    readonly property color centeredColor: colorFromName(centered.color ?? "secondaryContainer")
    // Same order as the Shape enum in MaterialShape.qml
    readonly property var shapeNames: ["Circle", "Square", "Slanted", "Arch", "Fan", "Arrow", "SemiCircle", "Oval", "Pill", "Triangle", "Diamond", "ClamShell", "Pentagon", "Gem", "Sunny", "VerySunny", "Cookie4Sided", "Cookie6Sided", "Cookie7Sided", "Cookie9Sided", "Cookie12Sided", "Ghostish", "Clover4Leaf", "Clover8Leaf", "Burst", "SoftBurst", "Boom", "SoftBoom", "Flower", "Puffy", "PuffyDiamond", "PixelCircle", "PixelTriangle", "Bun", "Heart"]
    function shapeIndex(name) {
        const i = shapeNames.indexOf(name);
        return i >= 0 ? i : shapeNames.indexOf("Cookie12Sided");
    }
    // end-4 color names are Material 3 roles in camelCase ("secondaryContainer");
    // the palette file uses snake_case ("secondary_container")
    function colorFromName(name) {
        return col(name.replace(/[A-Z]/g, m => "_" + m.toLowerCase()), secondaryContainer);
    }

    // ---- colors (end-4 lock palette; fallbacks = its current monochrome scheme) ----
    function col(key, fallback) {
        return root.colors[key] ?? fallback;
    }
    readonly property color background: col("background", "#131313")
    readonly property color primary: col("primary", "#ffffff")
    readonly property color onPrimary: col("on_primary", "#1b1b1b")
    readonly property color surfaceContainer: col("surface_container", "#1f1f1f")
    readonly property color surfaceContainerLow: col("surface_container_low", "#1b1b1b")
    readonly property color onSurface: col("on_surface", "#e2e2e2")
    readonly property color onSurfaceVariant: col("on_surface_variant", "#c6c6c6")
    readonly property color outline: col("outline", "#919191")
    readonly property color secondaryContainer: col("secondary_container", "#474747")
    readonly property color onSecondaryContainer: col("on_secondary_container", "#e2e2e2")
    readonly property color error: col("error", "#ffb4ab")

    // end-4's derived colors (Appearance.qml / ColorUtils.qml)
    function mix(a, b, p) {
        return Qt.rgba(a.r * p + b.r * (1 - p), a.g * p + b.g * (1 - p), a.b * p + b.b * (1 - p), a.a * p + b.a * (1 - p));
    }
    function clamp01(x) {
        return Math.min(1, Math.max(0, x));
    }
    function solveOverlay(base, target, opacity) {
        const inv = 1 - opacity;
        return Qt.rgba(clamp01((target.r - base.r * inv) / opacity), clamp01((target.g - base.g * inv) / opacity), clamp01((target.b - base.b * inv) / opacity), opacity);
    }
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
    readonly property color layer0Base: mix(background, primary, 0.99) // extraBackgroundTint
    readonly property color layer1: solveOverlay(layer0Base, surfaceContainerLow, 0.1) // contentTransparency 0.9
    readonly property color subtext: outline
    readonly property color shadow: Qt.rgba(0, 0, 0, 0.3)

    // ---- fonts ----
    FontLoader {
        id: mainFontLoader
        source: `file://${root.assetsDir}/fonts/GoogleSansFlex.ttf`
    }
    readonly property string mainFont: mainFontLoader.status === FontLoader.Ready ? mainFontLoader.name : "sans-serif"
    readonly property var mainAxes: ({ "wght": 450, "wdth": 100 })
    readonly property string iconFont: "Material Symbols Rounded"

    // ---- motion (end-4 Material 3 expressive curves) ----
    readonly property var expressiveDefaultSpatial: [0.38, 1.21, 0.22, 1.00, 1, 1] // 500ms
    readonly property var expressiveFastSpatial: [0.42, 1.67, 0.21, 0.90, 1, 1] // 350ms
    readonly property var expressiveEffects: [0.34, 0.80, 0.34, 1.00, 1, 1] // 200ms
}
