pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.models
import qs.modules.common.widgets
import qs.services
import qs.modules.common.functions
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

Item {
    id: root
    property var player: Mpris.players.values[root.currentPlayerIndex] ?? Mpris.players.values[0]
    property var artUrl: player?.trackArtUrl ?? ""
    property string artDownloadLocation: Directories.coverArt
    property bool showLyrics: Config.options.sidebar.media.showLyrics ?? true
    // Browsers hand MPRIS a small YouTube thumbnail (336x188 from Zen, so the cover
    // inside it is ~188 px). For YouTube tracks, fetch the 1280x720 thumbnail
    // instead; the square crop below cuts off its side bars. Falls back to artUrl.
    property string youtubeId: {
        const url = player?.metadata?.["xesam:url"] ?? ""
        const m = url.match(/(?:youtube\.com\/(?:watch\?(?:.*&)?v=|shorts\/)|youtu\.be\/)([\w-]{11})/)
        return m ? m[1] : ""
    }
    property string artFileName: Qt.md5(artUrl + youtubeId)
    property string artFilePath: `${artDownloadLocation}/${artFileName}`
    property color artDominantColor: Config.options.sidebar.media.artColors
        ? ColorUtils.mix(
            (colorQuantizer?.colors[0] ?? Appearance.colors.colPrimary),
            Appearance.colors.colPrimaryContainer,
            0.8
          )
        : Appearance.colors.colPrimaryContainer
    property bool downloaded: false
    property list<real> visualizerPoints: []
    property real maxVisualizerValue: 1000
    property int visualizerSmoothing: 2
    property real radius
    property int currentPlayerIndex: 0
    property bool blurredBackground: Config.options.sidebar.media.blurredBackground ?? false
    property bool shapeArt: Config.options.sidebar.media.shapeArt ?? false
    readonly property var artShapeOptions: ["Circle", "Square", "Pill", "Bun", "Cookie12Sided", "Clover4Leaf", "Heart", "Slanted", "Arch", "Arrow", "SemiCircle", "Oval", "Triangle", "Diamond", "ClamShell", "Pentagon", "Gem", "Sunny", "VerySunny", "Cookie4Sided", "Cookie6Sided", "Cookie7Sided", "Cookie9Sided", "Ghostish", "Clover8Leaf", "Burst", "SoftBurst", "Boom", "SoftBoom", "Flower", "Puffy", "PuffyDiamond"]

    property string displayedArtFilePath: root.downloaded ? Qt.resolvedUrl(artFilePath) : ""

    // ── Keyboard shortcuts ──
    // Work whenever this tab has focus: the sidebar focuses it on open (SidebarLeft.qml).
    // Unhandled keys (Esc, Ctrl+…) fall through to the sidebar's own handlers.
    property bool showShortcuts: false
    property real volumeBeforeMute: 1.0
    readonly property var shortcutList: [
        { keys: ["Space", "K"], action: Translation.tr("Play / pause") },
        { keys: ["←", "→"], action: Translation.tr("Seek 5 seconds") },
        { keys: ["J", "L"], action: Translation.tr("Seek 10 seconds") },
        { keys: ["Alt+←", "Alt+→"], action: Translation.tr("Previous / next track") },
        { keys: ["Alt+J", "Alt+L"], action: Translation.tr("Previous / next track") },
        { keys: ["P", "N"], action: Translation.tr("Previous / next track") },
        { keys: ["↑", "↓"], action: Translation.tr("Volume (5%)") },
        { keys: ["Shift+↑", "Shift+↓"], action: Translation.tr("Volume (1%)") },
        { keys: ["Z", "Y"], action: Translation.tr("Lyrics / visualizer") },
        { keys: ["X", "M"], action: Translation.tr("Mute") },
        { keys: ["C", "V"], action: Translation.tr("Volume (10%)") },
        { keys: ["B"], action: Translation.tr("Menu") },
        { keys: ["0", "…", "9"], action: Translation.tr("Jump to 0–90%") },
        { keys: ["S"], action: Translation.tr("Switch player") },
        { keys: ["?"], action: Translation.tr("This list") },
        { keys: ["Esc"], action: Translation.tr("Close") },
    ].concat(mediaExtras.item?.shortcuts ?? [])

    // Extra buttons kept out of the public repo: loaded only if private/MediaExtras.qml exists
    // (they get the Loader's `control` and `baseSize`, and a say in key presses via handleKey)
    FileView {
        id: mediaExtrasFile
        // shellPath, not Qt.resolvedUrl: that gives a qs:@/ URL, which isn't a file path
        path: Quickshell.shellPath("modules/ii/sidebarLeft/private/MediaExtras.qml")
        printErrors: false
    }

    // ── Volume ──
    // Goes through the player's own audio stream (its slider in the volume mixer) when it can be
    // found, because that number is always real. Browsers' MPRIS volume isn't: Firefox/Zen (150+)
    // start it at a made-up 100% that ignores the page's actual volume, so the first "volume up"
    // used to blast the video to full.
    readonly property var playerStreams: root.player
        ? Audio.outputAppNodes.filter(node => root.streamBelongsToPlayer(node, root.player)) : []
    readonly property var volumeStream: playerStreams.find(node => node.ready && node.audio) ?? null
    readonly property bool mprisVolumeUnreliable: /firefox|zen|librewolf|floorp|waterfox|mozilla/i
        .test(`${root.player?.identity ?? ""} ${root.player?.desktopEntry ?? ""}`)
    // Stream volume is shown and stepped on YouTube's scale: the % is the share of the signal
    // kept, so 50% = -6 dB like YouTube's own slider. Quickshell's audio.volume is PipeWire's
    // cubic scale (the volume mixer's numbers), where 50% is already -18 dB, so ordinary-looking
    // settings ended up far quieter than meant and voices got muddy.
    function streamToShown(streamVolume) { return Math.pow(streamVolume, 3) }
    function shownToStream(shown) { return Math.cbrt(shown) }
    readonly property real shownVolume: root.volumeStream ? root.streamToShown(root.volumeStream.audio.volume) : (root.player?.volume ?? 1)
    readonly property bool shownMuted: root.shownVolume <= 0 || (root.volumeStream?.audio.muted ?? false)
    PwObjectTracker { objects: root.playerStreams } // needed to read/write their volume

    function streamBelongsToPlayer(node, player) {
        // MPRIS doesn't give a PID, so match names: Zen's player is desktopEntry "zen" /
        // identity "Mozilla zen", its stream is application.name "Zen" (binary zen-bin)
        const norm = s => (s ?? "").toString().toLowerCase().replace(/[^a-z0-9]/g, "")
        const entry = norm((player.desktopEntry ?? "").replace(/\.desktop$/, ""))
        const ident = norm(player.identity)
        // node.name works before the node is bound; properties[] only fill in once it's tracked
        const names = [node.name, node.properties?.["application.name"], (node.properties?.["application.process.binary"] ?? "").replace(/-bin$/, "")]
            .map(norm).filter(n => n.length > 0)
        return names.some(n => n === entry || ident.endsWith(n) || (entry.length > 0 && entry.endsWith(n)))
    }
    function flashVolume(v) {
        root.flash(v <= 0 ? "volume_off" : v < 0.5 ? "volume_down" : "volume_up", Translation.tr("Volume %1%").arg(Math.round(v * 100)))
    }
    function flashNoAudio() {
        root.flash("music_off", Translation.tr("No audio to adjust"))
    }
    function changeVolume(delta) {
        if (root.volumeStream) {
            const v = Math.max(0, Math.min(1, Math.round((root.shownVolume + delta) * 100) / 100))
            for (const node of root.playerStreams) {
                if (!node.ready || !node.audio) continue
                node.audio.volume = root.shownToStream(v)
                if (delta > 0) node.audio.muted = false
            }
            root.flashVolume(v)
            return
        }
        // No stream (e.g. paused long enough that the app closed it): MPRIS, unless it's a browser
        if (!root.player || root.mprisVolumeUnreliable) return root.flashNoAudio()
        root.player.volume = Math.max(0, Math.min(1, (root.player.volume ?? 1) + delta))
        root.flashVolume(root.player.volume)
    }
    function toggleMute() {
        if (root.volumeStream) {
            const muted = !root.volumeStream.audio.muted
            for (const node of root.playerStreams) {
                if (node.ready && node.audio) node.audio.muted = muted
            }
            if (muted) root.flash("volume_off", Translation.tr("Muted"))
            else root.flashVolume(root.shownVolume)
            return
        }
        if (!root.player || root.mprisVolumeUnreliable) return root.flashNoAudio()
        if (root.player.volume > 0) {
            root.volumeBeforeMute = root.player.volume
            root.player.volume = 0
            root.flash("volume_off", Translation.tr("Muted"))
        } else {
            root.player.volume = root.volumeBeforeMute > 0 ? root.volumeBeforeMute : 1.0
            root.flashVolume(root.player.volume)
        }
    }

    function seekTo(seconds) {
        if (!(root.player?.canSeek ?? false)) return
        const len = root.player.length ?? 0
        root.player.position = Math.max(0, len > 0 ? Math.min(seconds, len) : seconds)
    }
    function seekBy(delta) {
        if (!(root.player?.canSeek ?? false)) return
        root.seekTo((root.player.position ?? 0) + delta)
        root.flash(delta > 0 ? "fast_forward" : "fast_rewind", `${delta > 0 ? "+" : "−"}${Math.abs(delta)} s`)
    }
    function skip(forward) {
        if (!root.player) return
        if (forward) root.player.next()
        else root.player.previous()
        // Sites decide this: a single YouTube video has no next/previous, a playlist does
        if (!(forward ? root.player.canGoNext : root.player.canGoPrevious))
            root.flash("block", forward ? Translation.tr("No next track here") : Translation.tr("No previous track here"))
    }
    function toggleMenu() {
        if (menuPopup.opened) menuPopup.close()
        else menuPopup.open()
    }
    function toggleLyrics() {
        Config.options.sidebar.media.showLyrics = !Config.options.sidebar.media.showLyrics
        root.flash("lyrics", Config.options.sidebar.media.showLyrics ? Translation.tr("Lyrics") : Translation.tr("Visualizer"))
    }
    function switchPlayer() {
        const count = Mpris.players.values.length
        if (count < 2) {
            root.flash("music_note", Translation.tr("Only one player"))
            return
        }
        root.currentPlayerIndex = (root.currentPlayerIndex + 1) % count
        root.flash("swap_horiz", root.player?.identity ?? Translation.tr("Player %1").arg(root.currentPlayerIndex + 1))
    }
    function flash(icon, text) {
        feedbackPill.icon = icon
        feedbackPill.text = text
        feedbackPill.shown = true
        feedbackTimer.restart()
    }
    onCurrentPlayerIndexChanged: playerSelector.currentIndex = root.currentPlayerIndex

    focus: true
    Keys.onPressed: (event) => {
        // One action per press (no repeats while held)
        const once = (action) => {
            if (!event.isAutoRepeat) action()
            event.accepted = true
        }
        const mods = event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier)
        // Alt + either pair of seek keys skips whole tracks instead
        if (mods === Qt.AltModifier && [Qt.Key_Left, Qt.Key_Right, Qt.Key_J, Qt.Key_L].includes(event.key)) {
            once(() => root.skip(event.key === Qt.Key_Right || event.key === Qt.Key_L))
            return
        }
        // Leave other Ctrl/Alt/Super combos to the sidebar (Ctrl+O, Ctrl+P, ...)
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        if (event.key === Qt.Key_Escape) {
            if (menuPopup.opened) {
                menuPopup.close()
                event.accepted = true
            } else if (root.showShortcuts) {
                root.showShortcuts = false
                event.accepted = true
            }
            return // otherwise Esc closes the sidebar
        }
        if (event.key === Qt.Key_Question || event.text === "?") {
            if (!event.isAutoRepeat) root.showShortcuts = !root.showShortcuts
            event.accepted = true
            return
        }
        if (mediaExtras.item?.handleKey(event)) return
        // Keys that make sense held down
        switch (event.key) {
        case Qt.Key_Left:  root.seekBy(-5);  event.accepted = true; return
        case Qt.Key_Right: root.seekBy(5);   event.accepted = true; return
        case Qt.Key_J:     root.seekBy(-10); event.accepted = true; return
        case Qt.Key_L:     root.seekBy(10);  event.accepted = true; return
        case Qt.Key_Up:    root.changeVolume(mods === Qt.ShiftModifier ? 0.01 : 0.05);   event.accepted = true; return
        case Qt.Key_Down:  root.changeVolume(mods === Qt.ShiftModifier ? -0.01 : -0.05); event.accepted = true; return
        // Z X C V B = the button row under the player, left to right
        case Qt.Key_C: volumeDownButton.pulse(); root.changeVolume(-0.1); event.accepted = true; return
        case Qt.Key_V: volumeUpButton.pulse();   root.changeVolume(0.1);  event.accepted = true; return
        }
        if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
            once(() => {
                const pct = (event.key - Qt.Key_0) * 10
                root.seekTo((root.player?.length ?? 0) * pct / 100)
                root.flash("timer", `${pct}%`)
            })
            return
        }
        switch (event.key) {
        case Qt.Key_Space:
        case Qt.Key_K: once(() => root.player?.togglePlaying()); return
        case Qt.Key_N: once(() => root.skip(true)); return
        case Qt.Key_P: once(() => root.skip(false)); return
        case Qt.Key_Z:
        case Qt.Key_Y: once(() => { lyricsButton.pulse(); root.toggleLyrics() }); return
        case Qt.Key_X:
        case Qt.Key_M: once(() => { muteButton.pulse(); root.toggleMute() }); return
        case Qt.Key_B: once(() => { moreButton.pulse(); root.toggleMenu() }); return
        case Qt.Key_S: once(root.switchPlayer); return
        }
    }

    Timer {
        running: root.player?.playbackState == MprisPlaybackState.Playing
        interval: Config.options.resources.updateInterval
        repeat: true
        onTriggered: root.player?.positionChanged()  
    }

    onArtFilePathChanged: {
        if (!root.artUrl || root.artUrl.length == 0) {
            root.artDominantColor = Appearance.m3colors.m3secondaryContainer
            return
        }
        root.downloaded = false
        // Short wait so the art and the URL of a new track have both arrived
        artDownloadDelay.restart()
    }

    Timer {
        id: artDownloadDelay
        interval: 150
        onTriggered: {
            if (coverArtDownloader.running) { restart(); return }
            coverArtDownloader.targetFile = root.artUrl
            coverArtDownloader.youtubeId = root.youtubeId
            coverArtDownloader.artFilePath = root.artFilePath
            coverArtDownloader.running = true
        }
    }

    Process {
        id: coverArtDownloader
        property string targetFile
        property string youtubeId
        property string artFilePath
        // $1 = art url, $2 = where to save it, $3 = YouTube video id or empty
        command: ["bash", "-c", `[ -f "$2" ] && exit
            if [ -n "$3" ] && curl -fsL "https://i.ytimg.com/vi/$3/maxresdefault.jpg" -o "$2.part"; then mv "$2.part" "$2"; exit; fi
            rm -f "$2.part"; curl -sSL "$1" -o "$2"`,
            "bash", targetFile, artFilePath, youtubeId]
        // Only show it if the track didn't change while downloading
        onExited: (exitCode, exitStatus) => { root.downloaded = (artFilePath === root.artFilePath) }
    }

    ColorQuantizer {
        id: colorQuantizer
        source: root.displayedArtFilePath
        depth: 0
        rescaleSize: 1
    }

    property QtObject blendedColors: AdaptedMaterialScheme {
        color: artDominantColor
    }

    Rectangle {
        id: background
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        anchors.topMargin: -1
        anchors.bottomMargin: 4
        color: ColorUtils.transparentize(artDominantColor, 0.9)
        radius: Appearance.rounding.normal
        clip: true

        Image {
            id: blurArtSource
            anchors.fill: parent
            source: root.displayedArtFilePath
            fillMode: Image.PreserveAspectCrop
            cache: false
            asynchronous: true
            visible: false
        }

        FastBlur {
            id: blurArt
            anchors.fill: parent
            source: blurArtSource
            radius: 80
            opacity: 0.5
            visible: root.blurredBackground && root.displayedArtFilePath !== ""

            layer.enabled: blurArt.visible
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: blurArt.width
                    height: blurArt.height
                    radius: background.radius
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: parent.height * 0.04
            spacing: 0

            // ── Album art ──
            Item {
                id: artBackground
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(parent.width * 1, parent.height * 0.45)
                Layout.preferredHeight: Layout.preferredWidth

                property bool useShape: root.shapeArt && (Config.options.sidebar.media.artShape ?? "Rectangle") !== "Rectangle"
                property int materialShape: ShapeUtils.getShape(Config.options.sidebar.media.artShape)

                Rectangle {
                    id: artRect
                    anchors.fill: parent
                    visible: !artBackground.useShape
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colPrimaryContainer

                    layer.enabled: !artBackground.useShape
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: artRect.width
                            height: artRect.height
                            radius: artRect.radius
                        }
                    }

                    StyledImage {
                        anchors.fill: parent
                        source: root.displayedArtFilePath
                        fillMode: Image.PreserveAspectCrop
                        cache: false
                        antialiasing: true
                        sourceSize.width: artBackground.width * 2
                        sourceSize.height: artBackground.height * 2
                    }
                }

                MaterialShape {
                    id: artShapeItem
                    anchors.fill: parent
                    visible: artBackground.useShape
                    shape: artBackground.materialShape
                    color: Appearance.colors.colPrimaryContainer

                    layer.enabled: artBackground.useShape
                    layer.effect: OpacityMask {
                        maskSource: MaterialShape {
                            width: artShapeItem.width
                            height: artShapeItem.height
                            shape: artBackground.materialShape
                        }
                    }

                    StyledImage {
                        anchors.fill: parent
                        source: root.displayedArtFilePath
                        fillMode: Image.PreserveAspectCrop
                        cache: false
                        antialiasing: true
                        sourceSize.width: artBackground.width * 2
                        sourceSize.height: artBackground.height * 2
                    }
                }

                MaterialSymbol {
                    visible: MprisController.activePlayer === null
                    anchors.centerIn: parent 
                    fill: 1
                    text: "music_note"
                    color: Appearance.colors.colPrimary
                    iconSize: Appearance.font.pixelSize.hugeass + 100
                }
            }

            // ── Title & Artist ──
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 20
                spacing: 5

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: titleText.implicitHeight
                    clip: true

                    StyledText {
                        id: titleText
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        font.pixelSize: Appearance.font.pixelSize.huge
                        font.weight: Font.Bold
                        color: blendedColors.colOnLayer0
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || "Play"

                        Behavior on text {
                            SequentialAnimation {
                                NumberAnimation { target: titleText; property: "x"; to: -titleText.width; duration: 150; easing.type: Easing.InQuad }
                                PropertyAction { target: titleText; property: "text" }
                                NumberAnimation { target: titleText; property: "x"; from: titleText.width; to: 0; duration: 150; easing.type: Easing.OutQuad }
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: artistText.implicitHeight
                    clip: true

                    StyledText {
                        id: artistText
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        font.pixelSize: Appearance.font.pixelSize.large 
                        color: blendedColors.colSubtext
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: root.player?.trackArtist || "Something"

                        Behavior on text {
                            SequentialAnimation {
                                NumberAnimation { target: artistText; property: "x"; to: -artistText.width; duration: 150; easing.type: Easing.InQuad }
                                PropertyAction { target: artistText; property: "text" }
                                NumberAnimation { target: artistText; property: "x"; from: artistText.width; to: 0; duration: 150; easing.type: Easing.OutQuad }
                            }
                        }
                    }
                }
            }

            // ── Lyrics ──
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Lyrics {
                    id: lyricsComp
                    anchors.fill: parent
                    opacity: (MprisController.activePlayer !== null && Config.options.sidebar.media.showLyrics) ? 1 : 0
                    textAlignment: Text.AlignHCenter
                    textColor: blendedColors.colOnLayer0
                    activeColor: blendedColors.colPrimary
                    dimColor: blendedColors.colSubtext
                    indicatorColor: {
                        let c = blendedColors.colPrimaryContainer
                        return (c && c != "#000000" && c != "transparent") ? c : root.artDominantColor
                    }
                    indicatorShapeColor: {
                        let c = blendedColors.colOnPrimaryContainer
                        if (c && c != "#000000" && c != "#ffffff" && c != "transparent") return c
                        return blendedColors.colPrimary || Appearance.colors.colPrimary
                    }
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }

                Loader {
                    anchors.fill: parent
                    active: !Config.options.sidebar.media.showLyrics
                    opacity: active ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    sourceComponent: Visualizer {
                        vertical: false
                        mirrored: false
                        barCount: 32
                        dotSize: 5
                        dotSpacing: 6
                        maxBarHeight: parent.height * 0.8
                    }
                }
            }

            // ── Controls ──
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 20
                spacing: 20

                // Private extra button, above the play button on the left (see mediaExtrasFile)
                Loader {
                    id: mediaExtras
                    property var control: root
                    property real baseSize: Math.round(playButton.implicitHeight * 0.9)
                    Layout.alignment: Qt.AlignLeft
                    Layout.bottomMargin: -8 // a bit tighter than the 20 between the other rows
                    active: mediaExtrasFile.loaded
                    visible: active && (item?.wanted ?? false)
                    source: "private/MediaExtras.qml"
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 24

                    RippleButton {
                        id: playButton
                        property real baseSize: Math.max(70, parent.parent.height * 0.1)
                        Layout.fillWidth: true
                        implicitHeight: baseSize
                        buttonRadius: (root.player?.isPlaying ?? false) ? Appearance.rounding.verylarge : baseSize / 2
                        colBackground: (root.player?.isPlaying ?? false) ? blendedColors.colPrimary : blendedColors.colSecondaryContainer
                        colBackgroundHover: (root.player?.isPlaying ?? false) ? blendedColors.colPrimaryHover : blendedColors.colSecondaryContainerHover
                        colRipple: (root.player?.isPlaying ?? false) ? blendedColors.colPrimaryActive : blendedColors.colSecondaryContainerActive
                        downAction: () => root.player?.togglePlaying()
                        contentItem: MaterialSymbol {
                            iconSize: 50
                            fill: 1
                            horizontalAlignment: Text.AlignHCenter
                            color: (root.player?.isPlaying ?? false) ? blendedColors.colOnPrimary : blendedColors.colOnSecondaryContainer
                            text: (root.player?.isPlaying ?? false) ? "pause" : "play_arrow"
                            Behavior on color {
                                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                            }
                        }
                    }

                    RippleButton {
                        property real baseSize: Math.max(60, parent.parent.height * 0.06)
                        implicitWidth: baseSize
                        implicitHeight: baseSize 
                        buttonRadius: Appearance.rounding.verylarge
                        colBackground: "transparent"
                        colBackgroundHover: "transparent"
                        colRipple: "transparent"
                        padding: -10
                        downAction: () => root.player?.next()
                        contentItem: MaterialShapeWrappedMaterialSymbol {
                            wrappedShape: MaterialShape.Shape.Cookie12Sided
                            padding: 0
                            iconSize: 32
                            fill: 1
                            text: "skip_next"
                            color: ColorUtils.transparentize(blendedColors.colSecondaryContainer, 0.7)
                            colSymbol: blendedColors.colOnSecondaryContainer
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 24

                    RippleButton {
                        property real baseSize: Math.max(60, parent.parent.height * 0.06)
                        implicitWidth: baseSize
                        implicitHeight: baseSize 
                        buttonRadius: Appearance.rounding.verylarge
                        colBackground: "transparent"
                        colBackgroundHover: "transparent"
                        colRipple: "transparent"
                        padding: -10
                        downAction: () => root.player?.previous()
                        contentItem: MaterialShapeWrappedMaterialSymbol {
                            wrappedShape: MaterialShape.Shape.Cookie12Sided
                            padding: 0
                            iconSize: 32
                            fill: 1
                            text: "skip_previous"
                            color: ColorUtils.transparentize(blendedColors.colSecondaryContainer, 0.7)
                            colSymbol: blendedColors.colOnSecondaryContainer
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: Math.max(sliderLoader.implicitHeight, progressBarLoader.implicitHeight)

                            Loader {
                                id: sliderLoader
                                anchors.fill: parent
                                active: root.player?.canSeek ?? false
                                sourceComponent: StyledSlider {
                                    focusPolicy: Qt.NoFocus // a focused slider would eat ←/→
                                    configuration: StyledSlider.Configuration.Wavy
                                    highlightColor: blendedColors.colPrimary
                                    trackColor: blendedColors.colSecondaryContainer
                                    handleColor: blendedColors.colPrimary
                                    value: (root.player?.position ?? 0) / (root.player?.length ?? 1)
                                    // lyrics follow the new position by themselves (LyricsService's sync timer)
                                    onMoved: root.player.position = value * root.player.length
                                }
                            }

                            Loader {
                                id: progressBarLoader
                                anchors {
                                    verticalCenter: parent.verticalCenter
                                    left: parent.left
                                    right: parent.right
                                }
                                active: !(root.player?.canSeek ?? false)
                                sourceComponent: StyledProgressBar {
                                    wavy: root.player?.isPlaying ?? false
                                    highlightColor: blendedColors.colPrimary
                                    trackColor: blendedColors.colSecondaryContainer
                                    value: (root.player?.position ?? 0) / (root.player?.length ?? 1)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                font.pixelSize: Appearance.font.pixelSize.normal
                                color: blendedColors.colSubtext
                                font.letterSpacing: -0.4
                                font.features: { "tnum": 1 }
                                text: StringUtils.friendlyTimeForSeconds(root.player?.position ?? 0)
                            }

                            Item { Layout.fillWidth: true }

                            StyledText {
                                font.pixelSize: Appearance.font.pixelSize.normal
                                color: blendedColors.colSubtext
                                font.letterSpacing: -0.4
                                font.features: { "tnum": 1 }
                                text: StringUtils.friendlyTimeForSeconds(root.player?.length ?? 0)
                            }
                        }
                    }
                }
            }

            // ── Lyrics toggle Volume & settings  ──
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 20
                spacing: 8

                RippleButton {
                    id: lyricsButton // Z
                    property real baseSize: Math.max(36, parent.parent.height * 0.05)
                    implicitWidth: baseSize
                    implicitHeight: baseSize
                    buttonRadius: Appearance.rounding.large
                    colBackground: ColorUtils.transparentize(blendedColors.colSecondaryContainer, 0.7)
                    colBackgroundHover: blendedColors.colSecondaryContainerHover
                    colRipple: blendedColors.colSecondaryContainerActive
                    downAction: () => root.toggleLyrics()
                    contentItem: MaterialSymbol {
                        iconSize: 18
                        fill: Config.options.sidebar.media.showLyrics ? 1 : 0
                        horizontalAlignment: Text.AlignHCenter
                        color: blendedColors.colOnSecondaryContainer
                        text: "lyrics"
                    }
                }

                RippleButton {
                    id: muteButton // X
                    property real baseSize: Math.max(36, parent.parent.height * 0.05)
                    implicitWidth: baseSize
                    implicitHeight: baseSize
                    buttonRadius: Appearance.rounding.large
                    colBackground: ColorUtils.transparentize(blendedColors.colSecondaryContainer, 0.7)
                    colBackgroundHover: blendedColors.colSecondaryContainerHover
                    colRipple: blendedColors.colSecondaryContainerActive
                    downAction: () => root.toggleMute()
                    contentItem: MaterialSymbol {
                        iconSize: 18
                        fill: 1
                        horizontalAlignment: Text.AlignHCenter
                        color: blendedColors.colOnSecondaryContainer
                        text: root.shownMuted ? "volume_off"
                            : root.shownVolume < 0.5 ? "volume_down"
                            : "volume_up"
                    }
                }

                RippleButton {
                    id: volumeDownButton // C
                    property real baseSize: Math.max(36, parent.parent.height * 0.05)
                    Layout.fillWidth: true
                    implicitHeight: baseSize
                    buttonRadius: Appearance.rounding.large
                    colBackground: ColorUtils.transparentize(blendedColors.colSecondaryContainer, 0.7)
                    colBackgroundHover: blendedColors.colSecondaryContainerHover
                    colRipple: blendedColors.colSecondaryContainerActive
                    downAction: () => root.changeVolume(-0.1)
                    contentItem: MaterialSymbol {
                        iconSize: 18
                        fill: 1
                        horizontalAlignment: Text.AlignHCenter
                        color: blendedColors.colOnSecondaryContainer
                        text: "volume_down"
                    }
                }

                RippleButton {
                    id: volumeUpButton // V
                    property real baseSize: Math.max(36, parent.parent.height * 0.05)
                    Layout.fillWidth: true
                    implicitHeight: baseSize
                    buttonRadius: Appearance.rounding.large
                    colBackground: ColorUtils.transparentize(blendedColors.colSecondaryContainer, 0.7)
                    colBackgroundHover: blendedColors.colSecondaryContainerHover
                    colRipple: blendedColors.colSecondaryContainerActive
                    downAction: () => root.changeVolume(0.1)
                    contentItem: MaterialSymbol {
                        iconSize: 18
                        fill: 1
                        horizontalAlignment: Text.AlignHCenter
                        color: blendedColors.colOnSecondaryContainer
                        text: "volume_up"
                    }
                }

                RippleButton {
                    id: moreButton
                    property real baseSize: Math.max(36, parent.parent.height * 0.05)
                    implicitWidth: baseSize
                    implicitHeight: baseSize
                    buttonRadius: Appearance.rounding.large
                    colBackground: ColorUtils.transparentize(blendedColors.colSecondaryContainer, 0.7)
                    colBackgroundHover: blendedColors.colSecondaryContainerHover
                    colRipple: blendedColors.colSecondaryContainerActive
                    downAction: () => root.toggleMenu() // B
                    contentItem: MaterialSymbol {
                        iconSize: 18
                        fill: 1
                        horizontalAlignment: Text.AlignHCenter
                        color: blendedColors.colOnSecondaryContainer
                        text: "more_vert"
                    }

                    Popup {
                        id: menuPopup
                        y: -implicitHeight - 8
                        x: moreButton.width - implicitWidth
                        width: 210
                        padding: 16
                        modal: true
                        dim: false
                        closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape
                        onClosed: root.forceActiveFocus() // give the shortcuts their focus back

                        background: Rectangle {
                            color: Appearance.m3colors.m3surfaceContainer
                            radius: Appearance.rounding.verylarge
                            border.width: 2
                            border.color: Appearance.colors.colLayer0Border
                        }

                        contentItem: ColumnLayout {
                            width: menuPopup.width
                            spacing: 10

                            ConfigSwitch {
                                buttonIcon: "shape_line"
                                text: Translation.tr("Shape Art")
                                checked: Config.options.sidebar.media.shapeArt
                                onCheckedChanged: { Config.options.sidebar.media.shapeArt = checked }
                            }

                            ConfigSelectionShapeArray {
                                Layout.fillWidth: true
                                visible: Config.options.sidebar.media.shapeArt
                                currentValue: Config.options.sidebar.media.artShape
                                shapeColor: Appearance.colors.colPrimary
                                backgroundColor: Appearance.colors.colPrimaryContainer
                                options: root.artShapeOptions
                                onSelected: newValue => Config.options.sidebar.media.artShape = newValue
                            }

                            ConfigSwitch {
                                buttonIcon: "radio_button_partial"
                                text: Translation.tr("Art Colors")
                                checked: Config.options.sidebar.media.artColors
                                onCheckedChanged: { Config.options.sidebar.media.artColors = checked }
                            }

                            ConfigSwitch {
                                buttonIcon: "blur_on"
                                text: Translation.tr("Blurred Art")
                                checked: Config.options.sidebar.media.blurredBackground
                                onCheckedChanged: { Config.options.sidebar.media.blurredBackground = checked }
                            }
                        }
                    }
                }
            }

            // ── Player selector ──
            StyledComboBox {
                id: playerSelector
                visible: Mpris.players.values.length > 1
                Layout.fillWidth: true
                Layout.topMargin: 12
                model: Mpris.players.values.map(p => p.identity ?? p.desktopEntry ?? "Unknown")
                currentIndex: 0
                focusPolicy: Qt.NoFocus // a focused combo box would eat ↑/↓
                onActivated: (index) => root.currentPlayerIndex = index
            }
        }

        // ── Shortcut feedback ("+5 s", "Volume 60%", ...) ──
        Rectangle {
            id: feedbackPill
            property string icon
            property string text
            property bool shown: false
            z: 10
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 14
            implicitWidth: feedbackRow.implicitWidth + 28
            implicitHeight: feedbackRow.implicitHeight + 14
            radius: height / 2
            color: blendedColors.colSecondaryContainer
            opacity: shown ? 1 : 0
            scale: shown ? 1 : 0.9
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }

            RowLayout {
                id: feedbackRow
                anchors.centerIn: parent
                spacing: 6
                MaterialSymbol {
                    iconSize: Appearance.font.pixelSize.larger
                    fill: 1
                    color: blendedColors.colOnSecondaryContainer
                    text: feedbackPill.icon
                }
                StyledText {
                    font.pixelSize: Appearance.font.pixelSize.normal
                    font.weight: Font.Medium
                    font.features: { "tnum": 1 }
                    color: blendedColors.colOnSecondaryContainer
                    text: feedbackPill.text
                }
            }

            Timer {
                id: feedbackTimer
                interval: 900
                onTriggered: feedbackPill.shown = false
            }
        }

        // ── Shortcut list (?) ──
        Rectangle {
            id: shortcutSheet
            z: 20
            anchors.fill: parent
            radius: background.radius
            color: ColorUtils.transparentize(Appearance.colors.colLayer0, 0.06)
            opacity: root.showShortcuts ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            MouseArea { // click anywhere to close; also stops clicks reaching the player
                anchors.fill: parent
                onClicked: root.showShortcuts = false
            }

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 48
                spacing: 12

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: 6
                    font.pixelSize: Appearance.font.pixelSize.larger
                    font.weight: Font.Bold
                    color: Appearance.colors.colOnLayer0
                    text: Translation.tr("Keyboard shortcuts")
                }

                Repeater {
                    model: root.shortcutList
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 4

                        Repeater {
                            model: modelData.keys
                            delegate: KeyboardKey {
                                required property string modelData
                                key: modelData
                                pixelSize: Appearance.font.pixelSize.small
                                borderColor: Appearance.colors.colOutline
                                keyColor: Appearance.colors.colLayer2
                            }
                        }
                        Item { Layout.fillWidth: true }
                        StyledText {
                            font.pixelSize: Appearance.font.pixelSize.small
                            color: Appearance.colors.colSubtext
                            text: modelData.action
                        }
                    }
                }
            }
        }
    }
}
