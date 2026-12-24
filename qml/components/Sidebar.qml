import QtQuick 2.15
import CuteCamera 1.0
import CuteTheme 1.0

/*
 * Sidebar.qml
 * -----------
 * The 196px navigation column: window controls, the Modes group and the
 * Library group. Selected entries use the Cutefish green pill; unselected rows
 * reveal a subtle hover fill.
 */
Item {
    id: root

    property int activeMode: 0            // 0 Photo | 1 Video | 2 Portrait | 3 Panorama
    property int activeLibrary: -1        // 0 All | 1 Favorites | 2 Trash | -1 none

    readonly property int captureCount:  CameraCtl.library.totalCount
    readonly property int favoriteCount: CameraCtl.library.favoriteCount
    readonly property int trashCount:    CameraCtl.library.trashCount

    signal modePicked(int index)
    signal libraryPicked(int index)
    signal closeRequested()
    signal minimizeRequested()
    signal maximizeRequested()

    property var modeSpecs: [
        { "key": "Photo",    "icon": "photo"    },
        { "key": "Video",    "icon": "video"    },
        { "key": "Portrait", "icon": "portrait" },
        { "key": "Panorama", "icon": "panorama" }
    ]
    property var librarySpecs: [
        { "key": "All Captures", "icon": "gallery", "badge": captureCount },
        { "key": "Favorites",    "icon": "heart",   "badge": favoriteCount },
        { "key": "Trash",        "icon": "trash",   "badge": trashCount }
    ]

    implicitWidth: Theme.sidebarWidth
    width: Theme.sidebarWidth

    // ---- surface + 1px right separator ------------------------------------
    Rectangle { anchors.fill: parent; color: Theme.sidebarBg }
    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.sidebarSeparator
    }

    // ---- window controls --------------------------------------------------
    Row {
        id: windowControls
        x: 16
        y: 16
        spacing: 8
        z: 2

        Repeater {
            model: ListModel {
                ListElement { icon: "close";    kind: 0 }
                ListElement { icon: "minimize"; kind: 1 }
                ListElement { icon: "maximize"; kind: 2 }
            }
            delegate: Item {
                width: 20
                height: 20

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: wArea.pressed ? Theme.windowBtnPressed
                                         : (wArea.containsMouse ? Theme.windowBtnHover : Theme.windowBtnBg)
                    Behavior on color { ColorAnimation { duration: 110 } }
                }
                VectorIcon {
                    anchors.centerIn: parent
                    width: 11
                    height: 11
                    name: model.icon
                    color: Theme.windowBtnIcon
                    strokeWidth: model.kind === 0 ? 2.2 : 2.0
                }
                MouseArea {
                    id: wArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (model.kind === 0) root.closeRequested()
                        else if (model.kind === 1) root.minimizeRequested()
                        else root.maximizeRequested()
                    }
                }
            }
        }
    }

    // ---- navigation groups ------------------------------------------------
    Column {
        id: navRoot
        x: 0
        width: parent.width
        y: windowControls.y + windowControls.height + 22
        spacing: 0

        // "Modes" header
        Item {
            width: parent.width
            height: 16
            Text {
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                text: "Modes"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontCaption
                font.weight: Font.Medium
                color: Theme.textHeader
            }
        }

        Item {
            width: parent.width
            height: modesColumn.height
            Column {
                id: modesColumn
                x: 10
                width: parent.width - 20
                spacing: 4
                Repeater {
                    model: root.modeSpecs
                    delegate: modeDelegate
                }
            }
        }

        // "Library" header, 18px below the modes list
        Item {
            width: parent.width
            height: 18 + 16
            Text {
                x: 20
                y: 18
                text: "Library"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontCaption
                font.weight: Font.Medium
                color: Theme.textHeader
            }
        }

        Item {
            width: parent.width
            height: libraryColumn.height
            Column {
                id: libraryColumn
                x: 10
                width: parent.width - 20
                spacing: 4
                Repeater {
                    model: root.librarySpecs
                    delegate: libraryDelegate
                }
            }
        }
    }

    // ---- delegates --------------------------------------------------------
    Component {
        id: modeDelegate
        NavRow {
            width: modesColumn.width
            active: root.activeMode === index && root.activeLibrary < 0
            icon: modelData.icon
            label: modelData.key
            badge: 0
            onClicked: root.modePicked(index)
        }
    }

    Component {
        id: libraryDelegate
        NavRow {
            width: libraryColumn.width
            active: root.activeLibrary === index
            icon: modelData.icon
            label: modelData.key
            badge: modelData.badge
            onClicked: root.libraryPicked(index)
        }
    }

    // ----------------------------------------------------------------------
    component NavRow: Item {
        id: row
        property bool active: false
        property string icon: ""
        property string label: ""
        property int badge: 0
        signal clicked()

        height: Theme.itemHeight

        Rectangle {
            anchors.fill: parent
            radius: Theme.pillRadius
            color: row.active ? Theme.accentSoftBg
                              : (ma.pressed ? Theme.itemPressed
                                            : (ma.containsMouse ? Theme.itemHover : "transparent"))
            Behavior on color { ColorAnimation { duration: 130 } }
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9

            VectorIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.iconSize
                height: Theme.iconSize
                name: row.icon
                color: row.active ? Theme.accent : Theme.textPrimary
                strokeWidth: 1.5
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: row.label
                color: row.active ? Theme.accent : Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBody
                font.weight: row.active ? Font.Medium : Font.Normal
            }
        }

        Rectangle {
            visible: row.badge > 0
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 17
            width: Math.max(20, badgeText.implicitWidth + 12)
            radius: 8.5
            color: row.active ? Theme.accent : (Theme.dark ? "#333337" : "#E4E4E9")
            Behavior on color { ColorAnimation { duration: 130 } }
            Text {
                id: badgeText
                anchors.centerIn: parent
                text: row.badge
                color: row.active ? (Theme.dark ? "#0F1F14" : "#FFFFFF") : Theme.textSecondary
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
    }
}
