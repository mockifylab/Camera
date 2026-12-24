import QtQuick 2.15
import QtGraphicalEffects 1.15
import CuteCamera 1.0
import CuteTheme 1.0

/*
 * FloatingCaptureDock.qml
 * -----------------------
 * The 268x68 frosted glass dock floating over the viewfinder: latest capture
 * thumbnail, primary shutter, effects button and zoom pill, evenly spaced.
 *
 * The glass is a real backdrop blur - it samples the exact region of the
 * filtered viewfinder beneath it, blurs it, then composites the translucent
 * Cutefish glass tint and a 1px inner highlight on top.
 */
Item {
    id: dock

    property int    mode: 0
    property string zoomLabel: "1x"
    property bool   filtersOpen: false
    property Item   backdrop: null
    property bool   recording: CameraCtl.recording

    readonly property bool videoMode: mode === 1

    signal shutterClicked()
    signal thumbnailClicked()
    signal filterClicked()
    signal zoomClicked()

    width: 268
    height: 68

    /// Region of `backdrop` covered by the dock, in backdrop coordinates.
    readonly property rect backdropRect: {
        if (!backdrop)
            return Qt.rect(0, 0, 0, 0)
        var tl = mapToItem(backdrop, 0, 0)
        var br = mapToItem(backdrop, width, height)
        return Qt.rect(tl.x, tl.y, br.x - tl.x, br.y - tl.y)
    }

    // ---- mask sources (siblings of the items they clip, to avoid recursion)
    Rectangle {
        id: glassMask
        visible: false
        width: dock.width
        height: dock.height
        radius: 20
        color: "#ff000000"
    }
    Rectangle {
        id: thumbMask
        visible: false
        width: 42
        height: 42
        radius: 9
        color: "#ff000000"
    }

    // ---- frosted glass ----------------------------------------------------
    Item {
        id: glassClip
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        layer.effect: OpacityMask { maskSource: glassMask }

        ShaderEffectSource {
            id: backdropSrc
            anchors.fill: parent
            visible: false
            live: true
            hideSource: false
            sourceItem: dock.backdrop
            sourceRect: dock.backdropRect
        }

        GaussianBlur {
            anchors.fill: parent
            source: backdropSrc
            radius: 24
            deviation: 12
            transparentBorder: true
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.glassBg
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 20
        color: "transparent"
        border.width: 1
        border.color: Theme.glassBorder
    }
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        anchors.topMargin: 1
        height: 1
        color: "#1FFFFFFF"
    }

    // ---- controls ---------------------------------------------------------
    Row {
        anchors.centerIn: parent
        spacing: 22

        // 1 - latest capture thumbnail -------------------------------------
        Item {
            id: thumbSlot
            width: 42
            height: 42

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.smooth: true
                layer.effect: OpacityMask { maskSource: thumbMask }

                Rectangle { anchors.fill: parent; color: "#40000000" }
                Image {
                    id: thumbImage
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    asynchronous: true
                    cache: false
                    // newest capture, otherwise the live view so the slot is never empty
                    source: CameraCtl.library.lastCaptureThumb.length > 0
                            ? "file://" + CameraCtl.library.lastCaptureThumb
                            : CameraCtl.fallbackSceneUrl()
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: 9
                color: "transparent"
                border.width: 1
                border.color: "#59FFFFFF"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.thumbnailClicked()
            }
        }

        // 2 - primary shutter ----------------------------------------------
        Item {
            id: shutter
            width: 48
            height: 48
            anchors.verticalCenter: parent.verticalCenter
            scale: shutterArea.pressed ? 0.88 : 1.0
            Behavior on scale { SpringAnimation { spring: 3.6; damping: 0.62; mass: 0.8 } }

            Rectangle {
                anchors.fill: parent
                radius: 24
                color: "transparent"
                border.width: 2.5
                border.color: Theme.shutterRing
            }

            // photo / portrait / panorama: solid white circle
            Rectangle {
                visible: !dock.videoMode
                width: 38
                height: 38
                anchors.centerIn: parent
                radius: 19
                color: Theme.shutterFill
            }

            // video: red dot that morphs into a rounded stop square
            Rectangle {
                visible: dock.videoMode
                anchors.centerIn: parent
                width:  dock.recording ? 18 : 38
                height: dock.recording ? 18 : 38
                radius: dock.recording ? 5 : 19
                color: Theme.shutterRecord
                Behavior on width  { NumberAnimation { duration: 220; easing.type: Easing.InOutBack } }
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.InOutBack } }
                Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.InOutBack } }
            }

            MouseArea {
                id: shutterArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: dock.shutterClicked()
            }
        }

        // 3 - effects -------------------------------------------------------
        CircleButton {
            width: 36
            height: 36
            anchors.verticalCenter: parent.verticalCenter
            icon: "filter"
            active: dock.filtersOpen
            onTriggered: dock.filterClicked()
        }

        // 4 - zoom ----------------------------------------------------------
        CircleButton {
            width: 36
            height: 36
            anchors.verticalCenter: parent.verticalCenter
            text: dock.zoomLabel
            active: dock.zoomLabel !== "1x"
            onTriggered: dock.zoomClicked()
        }
    }

    // ----------------------------------------------------------------------
    component CircleButton: Item {
        id: btn
        property string icon: ""
        property string text: ""
        property bool active: false
        signal triggered()

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: btn.active ? "#59FFFFFF"
                              : (cArea.pressed ? "#4DFFFFFF"
                                               : (cArea.containsMouse ? "#47FFFFFF" : "#33FFFFFF"))
            Behavior on color { ColorAnimation { duration: 130 } }
        }
        VectorIcon {
            anchors.centerIn: parent
            visible: btn.icon.length > 0
            width: 17
            height: 17
            name: btn.icon
            color: "#FFFFFF"
            strokeWidth: 1.5
        }
        Text {
            anchors.centerIn: parent
            visible: btn.text.length > 0
            text: btn.text
            color: "#FFFFFF"
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        MouseArea {
            id: cArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.triggered()
        }
    }
}
