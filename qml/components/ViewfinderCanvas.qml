import QtQuick 2.15
import QtQuick.Controls 2.15
import QtGraphicalEffects 1.15
import QtMultimedia 5.15
import CuteCamera 1.0
import CuteTheme 1.0

/*
 * ViewfinderCanvas.qml
 * --------------------
 * The live viewport. Renders either the real QtMultimedia VideoOutput or the
 * simulated capture scene, applies the five looks as a two-stage filter chain,
 * and layers on the rule-of-thirds grid, the portrait bokeh simulation, the
 * guided panorama HUD, the countdown, the capture flash and the frosted status
 * pill.
 *
 * The floating dock is hosted here so it can backdrop-blur the pixels that are
 * genuinely underneath it. Rounded clipping (radius 12) is applied by the
 * caller, which owns the mask source.
 */
Item {
    id: vf

    property bool   showGrid: false
    property bool   mirrored: false
    property real   zoom: 1.0
    property string filter: "Normal"
    property int    mode: 0                 // 0 Photo 1 Video 2 Portrait 3 Panorama
    property int    countdownSeconds: 0

    readonly property bool isVideo:    mode === 1
    readonly property bool isPortrait: mode === 2
    readonly property bool isPanorama: mode === 3
    readonly property bool counting:   countdownSeconds > 0

    /// The filtered picture, exposed so the dock can blur what is behind it.
    readonly property alias filteredSurface: filterContrast

    signal shutterPressed()
    signal thumbnailClicked()

    // ------------------------------------------------------------------
    // 1. base surface (camera or simulated) + filter chain
    // ------------------------------------------------------------------
    Item {
        id: filterContrast
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        layer.effect: BrightnessContrast {
            brightness: vf.filterBrightness
            contrast: vf.filterContrast
        }

        Item {
            id: filterHue
            anchors.fill: parent
            layer.enabled: true
            layer.smooth: true
            layer.effect: HueSaturation {
                hue: vf.filterHue
                saturation: vf.filterSaturation
            }

            // --- the actual picture: digital zoom + mirror live here ---
            Item {
                id: picture
                anchors.fill: parent
                scale: vf.zoom
                transform: Scale {
                    xScale: vf.mirrored ? -picture.scale : picture.scale
                    yScale: picture.scale
                }
                Behavior on scale {
                    SpringAnimation { spring: 2.6; damping: 0.82; mass: 0.9 }
                }

                // Real hardware path
                Loader {
                    anchors.fill: parent
                    active: CameraCtl.hasCamera
                    sourceComponent: videoOutputComp
                }

                // Simulated fallback path (no /dev/video*, CI, headless)
                Image {
                    anchors.fill: parent
                    visible: !CameraCtl.hasCamera
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    asynchronous: true
                    cache: false
                    source: CameraCtl.fallbackSceneUrl()
                }
            }

            // colour-temperature wash (warm / cool)
            Rectangle {
                anchors.fill: parent
                visible: vf.filterTintAlpha > 0.001
                color: vf.filterTint
                opacity: vf.filterTintAlpha
            }
        }
    }

    // ------------------------------------------------------------------
    // 2. portrait bokeh simulation
    // ------------------------------------------------------------------
    ShaderEffectSource {
        id: surfaceSource
        anchors.fill: parent
        sourceItem: filterContrast
        visible: false
        live: true
        hideSource: false
    }

    Item {
        id: bokehLayer
        anchors.fill: parent
        visible: vf.isPortrait
        layer.enabled: true
        layer.effect: OpacityMask { maskSource: bokehMask }

        // Two modest passes avoid the blocky kernel artefacts a single large
        // radius produces, while still reading as shallow depth of field.
        ShaderEffectSource {
            id: bokehPass1Source
            anchors.fill: parent
            visible: false
            live: true
            hideSource: false
            sourceItem: bokehPass1
        }
        GaussianBlur {
            id: bokehPass1
            anchors.fill: parent
            source: surfaceSource
            radius: 8
            deviation: 4
        }
        GaussianBlur {
            anchors.fill: parent
            source: bokehPass1Source
            radius: 8
            deviation: 4
        }
    }

    RadialGradient {
        id: bokehMask
        visible: false
        width: vf.width
        height: vf.height
        horizontalRadius: Math.max(1, vf.width * 0.40)
        verticalRadius: Math.max(1, vf.height * 0.46)
        gradient: Gradient {
            GradientStop { position: 0.00; color: "#00000000" }
            GradientStop { position: 0.60; color: "#00000000" }
            GradientStop { position: 1.00; color: "#ff000000" }
        }
    }

    // ------------------------------------------------------------------
    // 3. rule-of-thirds grid
    // ------------------------------------------------------------------
    Item {
        anchors.fill: parent
        visible: vf.showGrid
        Repeater {
            model: ListModel {
                ListElement { frac: 0.3333; vertical: true }
                ListElement { frac: 0.6666; vertical: true }
                ListElement { frac: 0.3333; vertical: false }
                ListElement { frac: 0.6666; vertical: false }
            }
            delegate: Rectangle {
                x: model.vertical ? vf.width * model.frac - 0.5 : 0
                y: model.vertical ? 0 : vf.height * model.frac - 0.5
                width: model.vertical ? 1 : vf.width
                height: model.vertical ? vf.height : 1
                color: "#40FFFFFF"
            }
        }
    }

    // ------------------------------------------------------------------
    // 4. panorama HUD
    // ------------------------------------------------------------------
    Item {
        anchors.fill: parent
        visible: vf.isPanorama

        Text {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 118
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !CameraCtl.panoramaActive
            text: "Tap the shutter, pan slowly, and the frames stitch themselves"
            color: "#B3FFFFFF"
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        Row {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 118
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            visible: CameraCtl.panoramaActive

            Repeater {
                model: CameraCtl.panoramaTarget
                Rectangle {
                    width: 28
                    height: 4
                    radius: 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: index < CameraCtl.panoramaFrames ? "#FFFFFFFF" : "#4DFFFFFF"
                    Behavior on color { ColorAnimation { duration: 160 } }
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: CameraCtl.panoramaFrames + " / " + CameraCtl.panoramaTarget
                color: "#E6FFFFFF"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }
    }

    // ------------------------------------------------------------------
    // 5. countdown
    // ------------------------------------------------------------------
    Item {
        id: countdown
        anchors.centerIn: parent
        width: 128
        height: 128
        visible: vf.counting
        property real pulse: 1.0
        scale: pulse

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "#59000000"
            border.width: 2
            border.color: "#66FFFFFF"
        }
        Text {
            anchors.centerIn: parent
            text: vf.countdownSeconds
            color: "#FFFFFF"
            font.family: Theme.fontFamily
            font.pixelSize: 62
            font.weight: Font.DemiBold
        }
        SequentialAnimation {
            running: vf.counting
            loops: Animation.Infinite
            NumberAnimation { target: countdown; property: "pulse"; from: 1.0; to: 0.86; duration: 260; easing.type: Easing.OutQuad }
            NumberAnimation { target: countdown; property: "pulse"; from: 0.86; to: 1.0; duration: 260; easing.type: Easing.InQuad }
        }
    }

    // ------------------------------------------------------------------
    // 6. capture flash
    // ------------------------------------------------------------------
    Rectangle {
        id: flash
        anchors.fill: parent
        color: "#FFFFFF"
        opacity: 0
    }
    SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: flash; property: "opacity"; to: 0.92; duration: 70 }
        PauseAnimation { duration: 55 }
        NumberAnimation { target: flash; property: "opacity"; to: 0.0; duration: 330; easing.type: Easing.OutQuad }
    }

    // ------------------------------------------------------------------
    // 7. status pill
    // ------------------------------------------------------------------
    Rectangle {
        id: statusPill
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        height: 26
        width: statusRow.implicitWidth + 20
        radius: Theme.pillRadius
        color: CameraCtl.recording ? "#B3FF3B30" : Theme.statusPillBg
        Behavior on color { ColorAnimation { duration: 180 } }

        Row {
            id: statusRow
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                visible: CameraCtl.recording
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                radius: 3.5
                color: "#FFFFFF"
                SequentialAnimation on opacity {
                    running: CameraCtl.recording
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.15; duration: 520 }
                    NumberAnimation { from: 0.15; to: 1.0; duration: 520 }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: CameraCtl.recording ? "REC " + CameraCtl.recordTime
                                          : CameraCtl.statusText
                color: "#FFFFFF"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }
    }

    // ------------------------------------------------------------------
    // 8. filter strip + floating dock
    // ------------------------------------------------------------------
    FilterStrip {
        id: filterStrip
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: dock.top
        anchors.bottomMargin: 12
        currentFilter: vf.filter
        onFilterPicked: vf.filter = name
    }

    FloatingCaptureDock {
        id: dock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        mode: vf.mode
        zoomLabel: vf.zoomLabel()
        backdrop: filterContrast
        filtersOpen: filterStrip.open
        onShutterClicked: vf.shutterPressed()
        onThumbnailClicked: vf.thumbnailClicked()
        onFilterClicked: filterStrip.toggle()
        onZoomClicked: vf.cycleZoom()
    }

    // ------------------------------------------------------------------
    // filter maths - the live equivalent of CameraManager::applyFilterRgb
    // ------------------------------------------------------------------
    readonly property real filterBrightness: filter === "Warm"  ? 0.03
                                           : filter === "Vivid" ? 0.02
                                           : filter === "Noir"  ? -0.02 : 0.0
    readonly property real filterContrast:   filter === "Noir"  ? 0.20
                                           : filter === "Vivid" ? 0.14
                                           : filter === "Warm"  ? 0.05
                                           : filter === "Cool"  ? 0.05 : 0.0
    readonly property real filterSaturation: filter === "Noir"  ? -1.0
                                           : filter === "Vivid" ? 0.34
                                           : filter === "Warm"  ? 0.08
                                           : filter === "Cool"  ? 0.06 : 0.0
    readonly property real filterHue:        filter === "Warm"  ? -0.06
                                           : filter === "Cool"  ? 0.07 : 0.0
    readonly property color filterTint:      filter === "Warm"  ? "#FFB25E"
                                           : filter === "Cool"  ? "#5EA9FF" : "#000000"
    readonly property real filterTintAlpha:  filter === "Warm"  ? 0.11
                                           : filter === "Cool"  ? 0.10 : 0.0

    function zoomLabel() {
        return Math.abs(zoom - 1.0) < 0.01 ? "1x"
             : (Math.abs(zoom - 1.5) < 0.01 ? "1.5x" : "2x")
    }
    function cycleZoom() {
        if (Math.abs(zoom - 1.0) < 0.01)      zoom = 1.5
        else if (Math.abs(zoom - 1.5) < 0.01) zoom = 2.0
        else                                  zoom = 1.0
    }
    function triggerFlash() { flashAnim.restart() }
    function toggleFilterStrip() { filterStrip.toggle() }

    Component {
        id: videoOutputComp
        VideoOutput {
            anchors.fill: parent
            source: CameraCtl.camera
            fillMode: VideoOutput.PreserveAspectCrop
        }
    }
}
