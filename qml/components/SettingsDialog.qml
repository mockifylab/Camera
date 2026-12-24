import QtQuick 2.15
import QtQuick.Controls 2.15
import CuteCamera 1.0
import CuteTheme 1.0

/*
 * SettingsDialog.qml
 * ------------------
 * Cutefish-styled modal popover: save location, theme override, shutter sound
 * and container format.
 */
Popup {
    id: dlg

    property string pendingPath: ThemeCtl.picturesLocation

    parent: Overlay.overlay
    modal: true
    focus: true
    closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape
    padding: 0
    width: 380
    height: contentColumn.implicitHeight + 32
    contentWidth: width
    contentHeight: height
    x: parent ? Math.max(12, parent.width - width - Theme.contentMargin) : 0
    y: Theme.toolbarHeight + 6

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 150 }
        NumberAnimation { property: "scale"; from: 0.95; to: 1.0; duration: 170; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 }
    }

    background: Rectangle {
        radius: 12
        color: Theme.menuBg
        border.width: 1
        border.color: Theme.menuBorder
    }

    Column {
        id: contentColumn
        x: 0
        y: 16
        width: dlg.contentWidth
        spacing: 0

            // ---- header ----
            Item {
                width: parent.width
                height: 44
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Settings"
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: "v" + ThemeCtl.appVersion
                    color: Theme.textSecondary
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            Divider {}

            // ---- theme ----
            SettingRow {
                title: "Appearance"
                subtitle: ThemeCtl.overrideMode === 0
                          ? (ThemeCtl.onCutefishOs ? "Following the system"
                                                   : "Built-in theme engine")
                          : "Manual override"
                SegmentedControl {
                    id: themeSeg
                    width: 168
                    height: 30
                    labels: ["System", "Dark", "Light"]
                    currentIndex: ThemeCtl.overrideMode
                    onPicked: ThemeCtl.overrideMode = index
                }
            }

            Divider {}

            // ---- save path ----
            Item {
                width: parent.width
                height: 74
                Column {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.topMargin: 12
                    anchors.bottomMargin: 12
                    spacing: 8
                    Text {
                        text: "Save to"
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }
                    Row {
                        spacing: 6
                        width: parent.width
                        PathField {
                            id: pathField
                            width: parent.width - revealBtn.width - saveBtn.width - 12
                            placeholderText: ThemeCtl.picturesLocation
                            text: dlg.pendingPath
                        }
                        PillButton {
                            id: saveBtn
                            label: "Set"
                            onClicked: {
                                dlg.pendingPath = pathField.text
                                ThemeCtl.picturesLocation = pathField.text
                            }
                        }
                        PillButton {
                            id: revealBtn
                            label: "Open"
                            onClicked: Qt.openUrlExternally("file://" + ThemeCtl.picturesLocation)
                        }
                    }
                }
            }

            Divider {}

            // ---- shutter sound ----
            SettingRow {
                title: "Shutter sound"
                subtitle: ThemeCtl.shutterSound ? "Plays on every capture" : "Muted"
                FlipSwitch {
                    checked: ThemeCtl.shutterSound
                    onToggled: ThemeCtl.shutterSound = !ThemeCtl.shutterSound
                }
            }

            Divider {}

            // ---- video format ----
            SettingRow {
                title: "Video format"
                subtitle: "Container for recordings"
                SegmentedControl {
                    width: 152
                    height: 30
                    labels: ["MP4", "WebM", "MOV"]
                    currentIndex: ThemeCtl.videoFormats.indexOf(ThemeCtl.videoFormat)
                    onPicked: ThemeCtl.videoFormat = ["mp4", "webm", "mov"][index]
                }
            }

            Divider {}

            // ---- footer ----
            Item {
                width: parent.width
                height: 58
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Text {
                        width: parent.width
                        elide: Text.ElideMiddle
                        text: CameraCtl.hasCamera
                              ? CameraCtl.devices.length + " capture device(s) ready"
                              : "No capture device - showing the bundled demo scene"
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                    Text {
                        text: ThemeCtl.onCutefishOs
                              ? "Theme source: " + ThemeCtl.detectedSource
                              : "Theme source: " + ThemeCtl.detectedSource
                              + "  ·  " + CameraCtl.library.totalCount + " captures"
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }
            }
    }

    // ----------------------------------------------------------------------
    component SettingRow: Item {
        id: row
        property string title: ""
        property string subtitle: ""
        default property alias body: slot.data

        height: 60
        width: parent ? parent.width : 0

        Column {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            width: Math.max(90, row.width - 32 - slot.width - 14)
            Text {
                text: row.title
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.Medium
            }
            Text {
                width: parent.width
                text: row.subtitle
                elide: Text.ElideMiddle
                color: Theme.textSecondary
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }
        // childrenRect gives the wrapper the size of whatever control the row
        // declares, so the right anchor positions its right (not left) edge.
        Item {
            id: slot
            width: childrenRect.width
            height: childrenRect.height
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    component PathField: Rectangle {
        id: pf
        property alias text: input.text
        property string placeholderText: ""
        height: 28
        radius: 7
        color: Theme.dark ? "#26262A" : "#F7F7FA"
        border.width: input.activeFocus ? 1 : 0
        border.color: Theme.accent
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.textPrimary
            selectionColor: Theme.accent
            font.family: Theme.fontFamily
            font.pixelSize: 11
            clip: true
            text: ""
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text.length === 0
            text: pf.placeholderText
            color: Theme.textSecondary
            font.family: Theme.fontFamily
            font.pixelSize: 11
            elide: Text.ElideMiddle
        }
    }

    component Divider: Rectangle {
        width: parent ? parent.width : 0
        height: 1
        color: Theme.dark ? "#333336" : "#EDEDF1"
    }

    component PillButton: Rectangle {
        id: pb
        property string label: ""
        signal clicked()
        width: pbLabel.implicitWidth + 22
        height: 28
        radius: 7
        color: pbArea.containsMouse ? Theme.pillHover : Theme.pillBg
        Behavior on color { ColorAnimation { duration: 110 } }
        Text {
            id: pbLabel
            anchors.centerIn: parent
            text: pb.label
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }
        MouseArea {
            id: pbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pb.clicked()
        }
    }

    component SegmentedControl: Rectangle {
        id: seg
        property var labels: []
        property int currentIndex: 0
        signal picked(int index)

        radius: 8
        color: Theme.dark ? "#26262A" : "#EAEAEE"
        border.width: 1
        border.color: Theme.dark ? "#333338" : "#DEDEE4"

        Row {
            anchors.fill: parent
            anchors.margins: 2
            spacing: 2
            Repeater {
                model: seg.labels
                delegate: Rectangle {
                    width: (seg.width - 6 - (seg.labels.length - 1) * 2) / seg.labels.length
                    height: parent.height
                    radius: 6
                    color: seg.currentIndex === index ? Theme.accentSoftBg : "transparent"
                    Behavior on color { ColorAnimation { duration: 130 } }
                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        color: seg.currentIndex === index ? Theme.accent : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: seg.currentIndex === index ? Font.Medium : Font.Normal
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: seg.picked(index)
                    }
                }
            }
        }
    }

    component FlipSwitch: Item {
        id: sw
        property bool checked: false
        signal toggled()

        width: 42
        height: 25
        Rectangle {
            anchors.fill: parent
            radius: 12.5
            color: sw.checked ? Theme.accent : (Theme.dark ? "#3A3A3E" : "#D8D8DE")
            Behavior on color { ColorAnimation { duration: 150 } }
        }
        Rectangle {
            width: 21
            height: 21
            radius: 10.5
            color: "#FFFFFF"
            y: 2
            x: sw.checked ? parent.width - width - 2 : 2
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.toggled()
        }
    }
}
