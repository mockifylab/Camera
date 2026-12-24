import QtQuick 2.15
import QtQuick.Controls 2.15
import CuteCamera 1.0
import CuteTheme 1.0

/*
 * TopToolbar.qml
 * --------------
 * 52px command bar. Left group: camera device picker + resolution/FPS badge.
 * Right group: grid, timer, mirror and settings pills.
 */
Item {
    id: root

    property bool gridOn: false
    property bool mirrorOn: false
    property int  timerSeconds: 0        // 0 = off, otherwise 3 or 10
    property bool filtersOpen: false

    signal gridToggled()
    signal mirrorToggled()
    signal timerCycled()
    signal settingsRequested()

    implicitHeight: Theme.toolbarHeight
    height: Theme.toolbarHeight

    // ------------------------------------------------------------------
    // left group
    // ------------------------------------------------------------------
    Row {
        id: leftGroup
        anchors.left: parent.left
        anchors.leftMargin: Theme.contentMargin
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // camera device pill
        Item {
            id: devicePill
            width: deviceLabel.implicitWidth + 24 + chevron.width + 6
            height: Theme.pillHeight

            Rectangle {
                anchors.fill: parent
                radius: Theme.pillRadius
                color: dArea.containsMouse ? Theme.pillHover : Theme.pillBg
                Behavior on color { ColorAnimation { duration: 110 } }
            }
            Text {
                id: deviceLabel
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: CameraCtl.deviceName
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontControl
                font.weight: Font.Normal
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 220)
            }
            VectorIcon {
                id: chevron
                anchors.left: deviceLabel.right
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 13
                height: 13
                name: "chevronDown"
                color: Theme.textSecondary
                strokeWidth: 1.8
            }
            MouseArea {
                id: dArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: deviceMenu.opened ? deviceMenu.close() : deviceMenu.open(devicePill)
            }
        }

        // resolution / fps pill
        Item {
            id: modePill
            width: modeLabel.implicitWidth + 24
            height: Theme.pillHeight

            Rectangle {
                anchors.fill: parent
                radius: Theme.pillRadius
                color: mArea.containsMouse ? Theme.pillHover : Theme.pillBg
                Behavior on color { ColorAnimation { duration: 110 } }
            }
            Text {
                id: modeLabel
                anchors.centerIn: parent
                text: CameraCtl.modeLabel
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontControl
            }
            MouseArea {
                id: mArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: modeMenu.opened ? modeMenu.close() : modeMenu.open(modePill)
            }
        }
    }

    // ------------------------------------------------------------------
    // right group
    // ------------------------------------------------------------------
    Row {
        id: rightGroup
        anchors.right: parent.right
        anchors.rightMargin: Theme.contentMargin
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        ToolPill {
            icon: "grid"
            active: root.gridOn
            tip: "Rule-of-thirds grid"
            onTriggered: root.gridToggled()
        }
        ToolPill {
            icon: "timer"
            active: root.timerSeconds > 0
            tip: "Shutter delay"
            trailingText: root.timerSeconds > 0 ? root.timerSeconds + "s" : ""
            onTriggered: root.timerCycled()
        }
        ToolPill {
            icon: "mirror"
            active: root.mirrorOn
            tip: "Mirror view"
            onTriggered: root.mirrorToggled()
        }
        ToolPill {
            icon: "settings"
            active: false
            tip: "Settings"
            onTriggered: root.settingsRequested()
        }
    }

    // ------------------------------------------------------------------
    // popups
    // ------------------------------------------------------------------
    Popup {
        id: deviceMenu
        parent: Overlay.overlay
        padding: 6
        modal: true
        focus: true
        closePolicy: Popup.CloseOnPressOutside
        x: 0
        y: root.height + 6
        width: 240
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 130 }
                            NumberAnimation { property: "scale"; from: 0.96; to: 1.0; duration: 130; easing.type: Easing.OutCubic } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 90 } }

        background: Rectangle {
            radius: 10
            color: Theme.menuBg
            border.width: 1
            border.color: Theme.menuBorder
        }

        contentItem: Column {
            id: deviceList
            spacing: 2
            Repeater {
                model: CameraCtl.devices
                delegate: MenuItemRow {
                    width: deviceList.width
                    text: modelData.name
                    checked: index === CameraCtl.deviceIndex
                    onTriggered: { CameraCtl.deviceIndex = index; deviceMenu.close() }
                }
            }
        }
    }

    Popup {
        id: modeMenu
        parent: Overlay.overlay
        padding: 6
        modal: true
        focus: true
        closePolicy: Popup.CloseOnPressOutside
        x: 0
        y: root.height + 6
        width: 176
        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 130 }
                            NumberAnimation { property: "scale"; from: 0.96; to: 1.0; duration: 130; easing.type: Easing.OutCubic } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 90 } }

        background: Rectangle {
            radius: 10
            color: Theme.menuBg
            border.width: 1
            border.color: Theme.menuBorder
        }

        contentItem: Column {
            id: modeList
            spacing: 2
            Repeater {
                model: CameraCtl.videoModes
                delegate: MenuItemRow {
                    width: modeList.width
                    text: modelData.label
                    checked: index === CameraCtl.modeIndex
                    onTriggered: { CameraCtl.modeIndex = index; modeMenu.close() }
                }
            }
        }
    }

    // ----------------------------------------------------------------------
    component ToolPill: Item {
        id: pill
        property string icon: ""
        property bool active: false
        property string tip: ""
        property string trailingText: ""
        signal triggered()

        readonly property bool labelled: trailingText.length > 0
        width: labelled ? implicitContentWidth : Theme.pillHeight
        height: Theme.pillHeight
        implicitWidth: width
        readonly property real implicitContentWidth:
            11 + 18 + (labelled ? 4 + tText.implicitWidth : 0) + 11

        Rectangle {
            anchors.fill: parent
            radius: Theme.pillRadius
            color: ta.pressed ? Theme.pillPressed
                 : (ta.containsMouse ? Theme.pillHover
                    : (pill.active ? Theme.pillActive : Theme.pillBg))
            Behavior on color { ColorAnimation { duration: 130 } }
        }
        Row {
            anchors.centerIn: parent
            spacing: 5
            VectorIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                name: pill.icon
                color: Theme.textPrimary
                strokeWidth: 1.5
            }
            Text {
                id: tText
                visible: pill.trailingText.length > 0
                anchors.verticalCenter: parent.verticalCenter
                text: pill.trailingText
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }
        MouseArea {
            id: ta
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.triggered()
        }
    }

    // ----------------------------------------------------------------------
    component MenuItemRow: Item {
        id: item
        property string text: ""
        property bool checked: false
        signal triggered()

        height: 30
        Rectangle {
            anchors.fill: parent
            radius: 6
            color: ia.containsMouse ? Theme.menuHover : "transparent"
        }
        Row {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: item.text
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: 13
                elide: Text.ElideRight
                width: parent.width - (item.checked ? 18 : 0)
            }
            VectorIcon {
                visible: item.checked
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                name: "check"
                color: Theme.accent
                strokeWidth: 2.0
            }
        }
        MouseArea {
            id: ia
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: item.triggered()
        }
    }
}
