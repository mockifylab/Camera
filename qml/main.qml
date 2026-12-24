import QtQuick 2.15
import QtQuick.Window 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtGraphicalEffects 1.15
import QtMultimedia 5.15
import CuteCamera 1.0
import CuteTheme 1.0
import "components"

/*
 * main.qml - CuteCamera window shell
 * ----------------------------------
 * Frameless 980x620 window with true 14px rounded corners, a 1px hairline
 * border, a 196px navigation sidebar and the main capture surface. Everything
 * is drawn by the app; the window manager only moves and resizes it.
 */
ApplicationWindow {
    id: win

    width: 980
    height: 620
    minimumWidth: 780
    minimumHeight: 500
    visible: true
    title: "Camera"

    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    background: Item {}

    // ---- app state --------------------------------------------------------
    property int  mode: 0                     // 0 Photo | 1 Video | 2 Portrait | 3 Panorama
    property int  librarySection: -1          // -1 viewfinder | 0 All | 1 Fav | 2 Trash
    readonly property bool showLibrary: librarySection >= 0

    property bool gridOn: true
    property bool mirrorOn: false
    property int  timerSeconds: 3   // matches the shipped design (3s delay armed)
    property int  countdownLeft: 0

    readonly property string matteColor: CliOptions && CliOptions.matte ? CliOptions.matte : "transparent"

    Component.onCompleted: applyCliView()

    function applyCliView() {
        if (!CliOptions || !CliOptions.view || CliOptions.view.length === 0)
            return
        var v = CliOptions.view.toLowerCase()
        if (v === "photo")        { mode = 0; librarySection = -1 }
        else if (v === "video")   { mode = 1; librarySection = -1 }
        else if (v === "portrait"){ mode = 2; librarySection = -1 }
        else if (v === "panorama"){ mode = 3; librarySection = -1 }
        else if (v === "library" || v === "captures") librarySection = 0
        else if (v === "favorites") librarySection = 1
        else if (v === "trash")     librarySection = 2
    }

    // ---- shutter pipeline -------------------------------------------------
    function requestShutter() {
        if (countdownLeft > 0)
            return
        if (timerSeconds > 0 && mode !== 1) {
            countdownLeft = timerSeconds
            countTimer.restart()
        } else {
            fireShutter()
        }
    }

    function fireShutter() {
        // push the viewfinder state into the capture pipeline so saved frames
        // match exactly what is on screen
        CameraCtl.mirrored = mirrorOn
        CameraCtl.zoom = viewfinder.zoom
        CameraCtl.filter = viewfinder.filter

        if (mode === 1) {
            CameraCtl.toggleRecording()
        } else if (mode === 3) {
            if (!CameraCtl.panoramaActive)
                CameraCtl.beginPanorama()
            CameraCtl.pushPanoramaFrame()
        } else {
            CameraCtl.capturePhoto()
        }

        if (mode !== 1) {
            viewfinder.triggerFlash()
            if (ThemeCtl.shutterSound && CameraCtl.audioOutputAvailable()) {
                shutterFx.active = true
                if (shutterFx.item)
                    shutterFx.item.play()
            }
        }
    }

    Timer {
        id: countTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (win.countdownLeft <= 1) {
                win.countdownLeft = 0
                win.fireShutter()
            } else {
                win.countdownLeft -= 1
                restart()
            }
        }
    }

    // Instantiated on the first shutter press so a machine without an audio
    // server never pays for the backend at startup.
    Component {
        id: shutterFxComp
        SoundEffect {
            source: CameraCtl.shutterSoundUrl()
            volume: 0.5
        }
    }
    Loader {
        id: shutterFx
        active: false
        sourceComponent: shutterFxComp
    }

    // keep the capture pipeline in sync with the viewfinder toggles
    onMirrorOnChanged: CameraCtl.mirrored = mirrorOn

    // ------------------------------------------------------------------
    // window shadow mask + rounded panel
    // ------------------------------------------------------------------
    Rectangle {
        id: panelMask
        visible: false
        width: win.width
        height: win.height
        radius: Theme.windowRadius
        color: "#ff000000"
    }

    // optional matte so headless captures show the rounded corners clearly
    Rectangle {
        anchors.fill: parent
        visible: win.matteColor !== "transparent"
        color: win.matteColor
        z: -2
    }

    Rectangle {
        id: panel
        anchors.fill: parent
        radius: Theme.windowRadius
        color: Theme.mainBg
        border.width: 1
        border.color: Theme.windowBorder
    }

    Item {
        id: clipped
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        layer.effect: OpacityMask { maskSource: panelMask }

        // ---- sidebar ----
        Sidebar {
            id: sidebar
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            activeMode: win.mode
            activeLibrary: win.librarySection

            onCloseRequested: win.close()
            onMinimizeRequested: win.showMinimized()
            onMaximizeRequested: win.visibility = win.visibility === Window.Maximized
                                  ? Window.AutomaticVisibility : Window.Maximized
            onModePicked: {
                win.mode = index
                win.librarySection = -1
                if (index !== 3 && CameraCtl.panoramaActive)
                    CameraCtl.cancelPanorama()
            }
            onLibraryPicked: {
                if (win.librarySection === index) {
                    win.librarySection = -1
                } else {
                    win.librarySection = index
                    CameraCtl.library.refresh()
                }
            }
        }

        // ---- main column ----
        Item {
            id: mainArea
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom

            // drag the window by the toolbar background
            MouseArea {
                anchors.fill: parent
                enabled: !win.showLibrary
                acceptedButtons: Qt.LeftButton
                propagateComposedEvents: false
                onPressed: win.startSystemMove()
                onDoubleClicked: {
                    win.visibility = win.visibility === Window.Maximized
                                    ? Window.AutomaticVisibility : Window.Maximized
                }
            }

            TopToolbar {
                id: toolbar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                gridOn: win.gridOn
                mirrorOn: win.mirrorOn
                timerSeconds: win.timerSeconds
                onGridToggled: win.gridOn = !win.gridOn
                onMirrorToggled: win.mirrorOn = !win.mirrorOn
                onTimerCycled: win.timerSeconds = win.timerSeconds === 0 ? 3
                                  : (win.timerSeconds === 3 ? 10 : 0)
                onSettingsRequested: settingsDialog.open()
            }

            // ---- viewfinder ----
            Item {
                id: viewfinderHost
                anchors.top: toolbar.bottom
                anchors.topMargin: 2
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Theme.contentMargin
                anchors.rightMargin: Theme.contentMargin
                anchors.bottomMargin: Theme.contentMargin
                visible: !win.showLibrary
                opacity: visible ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 160 } }

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: Theme.viewfinderBg
                }

                Rectangle {
                    id: vfMask
                    visible: false
                    width: viewfinder.width
                    height: viewfinder.height
                    radius: 12
                    color: "#ff000000"
                }

                Item {
                    id: vfClip
                    anchors.fill: parent
                    layer.enabled: true
                    layer.smooth: true
                    layer.effect: OpacityMask { maskSource: vfMask }

                    ViewfinderCanvas {
                        id: viewfinder
                        anchors.fill: parent
                        showGrid: win.gridOn
                        mirrored: win.mirrorOn
                        mode: win.mode
                        countdownSeconds: win.countdownLeft
                        onShutterPressed: win.requestShutter()
                        onThumbnailClicked: {
                            var last = CameraCtl.library.lastCapture
                            if (last.length > 0)
                                win.librarySection = 0
                        }
                    }
                }
            }

            // ---- library ----
            LibraryGridView {
                id: libraryView
                anchors.top: toolbar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.topMargin: 2
                view: win.librarySection < 0 ? 0 : win.librarySection
                visible: win.showLibrary
                opacity: visible ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                onOpenMedia: lightbox.show(id)
            }
        }
    }

    // ------------------------------------------------------------------
    // overlays (outside the rounded clip so they cover the whole window)
    // ------------------------------------------------------------------
    SettingsDialog {
        id: settingsDialog
    }

    MediaLightbox {
        id: lightbox
        parent: clipped
        leftInset: sidebar.width
    }

    // ------------------------------------------------------------------
    // edge resize handles
    // ------------------------------------------------------------------
    Repeater {
        model: [
            { ax: 0, ay: 0, h: 6,  v: 0,  edges: Qt.TopEdge },
            { ax: 0, ay: 1, h: 6,  v: 0,  edges: Qt.BottomEdge },
            { ax: 0, ay: 0, h: 0,  v: 6,  edges: Qt.LeftEdge },
            { ax: 1, ay: 0, h: 0,  v: 6,  edges: Qt.RightEdge },
            { ax: 0, ay: 0, h: 14, v: 14, edges: Qt.LeftEdge | Qt.TopEdge },
            { ax: 1, ay: 0, h: 14, v: 14, edges: Qt.RightEdge | Qt.TopEdge },
            { ax: 0, ay: 1, h: 14, v: 14, edges: Qt.LeftEdge | Qt.BottomEdge },
            { ax: 1, ay: 1, h: 14, v: 14, edges: Qt.RightEdge | Qt.BottomEdge }
        ]
        delegate: MouseArea {
            readonly property int side: index
            width: modelData.h > 0 ? modelData.h : parent.width
            height: modelData.v > 0 ? modelData.v : parent.height
            x: modelData.ax === 1 ? parent.width - width : 0
            y: modelData.ay === 1 ? parent.height - height : 0
            enabled: win.visibility !== Window.Maximized
            cursorShape: {
                if (side === 0 || side === 1) return Qt.SizeVerCursor
                if (side === 2 || side === 3) return Qt.SizeHorCursor
                if (side === 4 || side === 5) return Qt.SizeBDiagCursor
                return Qt.SizeFDiagCursor
            }
            onPressed: win.startSystemResize(modelData.edges)
        }
    }

    // ------------------------------------------------------------------
    // keyboard shortcuts
    // ------------------------------------------------------------------
    Shortcut {
        sequence: "Space"
        onActivated: win.requestShutter()
    }
    Shortcut {
        sequence: "G"
        onActivated: win.gridOn = !win.gridOn
    }
    Shortcut {
        sequence: "M"
        onActivated: win.mirrorOn = !win.mirrorOn
    }
    Shortcut {
        sequence: "T"
        onActivated: win.timerSeconds = win.timerSeconds === 0 ? 3
                       : (win.timerSeconds === 3 ? 10 : 0)
    }
    Shortcut {
        sequence: "Z"
        onActivated: viewfinder.cycleZoom()
    }
    Shortcut {
        sequence: "F"
        onActivated: viewfinder.toggleFilterStrip()
    }
    Shortcut {
        sequence: "Ctrl+,"
        onActivated: settingsDialog.open()
    }
    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (lightbox.open) lightbox.close()
            else if (settingsDialog.visible) settingsDialog.close()
            else if (win.showLibrary) win.librarySection = -1
            else if (CameraCtl.panoramaActive) CameraCtl.cancelPanorama()
        }
    }
    Shortcut {
        sequence: "1"; onActivated: { win.mode = 0; win.librarySection = -1 }
    }
    Shortcut {
        sequence: "2"; onActivated: { win.mode = 1; win.librarySection = -1 }
    }
    Shortcut {
        sequence: "3"; onActivated: { win.mode = 2; win.librarySection = -1 }
    }
    Shortcut {
        sequence: "4"; onActivated: { win.mode = 3; win.librarySection = -1 }
    }
}
