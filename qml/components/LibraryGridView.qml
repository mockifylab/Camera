import QtQuick 2.15
import QtQuick.Controls 2.15
import QtGraphicalEffects 1.15
import CuteCamera 1.0
import CuteTheme 1.0

/*
 * LibraryGridView.qml
 * -------------------
 * Responsive thumbnail grid backing All Captures / Favorites / Trash. Each tile
 * reveals its actions on hover; the lightbox is opened from the tile itself.
 */
Item {
    id: lib

    property int view: 0            // 0 all | 1 favorites | 2 trash
    readonly property var db: CameraCtl.library

    signal openMedia(string id)

    onViewChanged: db.view = view

    Component.onCompleted: db.view = view

    // ---- header -----------------------------------------------------------
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 44

        Text {
            id: title
            anchors.left: parent.left
            anchors.leftMargin: Theme.contentMargin
            anchors.verticalCenter: parent.verticalCenter
            text: lib.view === 1 ? "Favorites" : (lib.view === 2 ? "Trash" : "All Captures")
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }
        Text {
            anchors.left: title.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: grid.count + (grid.count === 1 ? " item" : " items")
            color: Theme.textSecondary
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        // right-aligned actions
        Row {
            anchors.right: parent.right
            anchors.rightMargin: Theme.contentMargin
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            visible: lib.view === 2 && lib.db.trashCount > 0

            Rectangle {
                width: emptyLabel.implicitWidth + 22
                height: 28
                radius: Theme.pillRadius
                color: ea.containsMouse ? "#33FF3B30" : "#1FFF3B30"
                Behavior on color { ColorAnimation { duration: 120 } }
                Text {
                    id: emptyLabel
                    anchors.centerIn: parent
                    text: "Empty Trash"
                    color: "#FF453A"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: ea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: lib.db.emptyTrash()
                }
            }
        }
    }

    // ---- grid -------------------------------------------------------------
    readonly property int columns: Math.max(2, Math.floor(availableWidth / 188))
    readonly property real availableWidth: width - Theme.contentMargin * 2

    GridView {
        id: grid
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Theme.contentMargin
        anchors.rightMargin: Theme.contentMargin
        anchors.bottomMargin: Theme.contentMargin
        clip: true
        model: lib.db
        cellWidth: lib.columns > 0 ? lib.availableWidth / lib.columns : lib.availableWidth
        cellHeight: Math.round(cellWidth * 0.72)
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        add: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 }
            NumberAnimation { property: "scale"; from: 0.92; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
        }

        delegate: Item {
            id: tile
            width: grid.cellWidth
            height: grid.cellHeight
            property string mediaKey: mediaId

            Item {
                anchors.fill: parent
                anchors.margins: 5

                Item {
                    id: art
                    anchors.fill: parent
                    layer.enabled: true
                    layer.smooth: true
                    layer.effect: OpacityMask { maskSource: tileMask }

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.dark ? "#2C2C2F" : "#EDEDF0"
                    }
                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        cache: true
                        source: thumbPath.length > 0 ? "file://" + thumbPath : ""
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: isVideo
                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: "#00000000" }
                            GradientStop { position: 1.0; color: "#80000000" }
                        }
                    }
                }

                Rectangle {
                    id: tileMask
                    visible: false
                    width: art.width
                    height: art.height
                    radius: 10
                    color: "#ff000000"
                }

                Rectangle {
                    anchors.fill: art
                    radius: 10
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.dark ? "#22FFFFFF" : "#14000000"
                }

                // favourite marker
                VectorIcon {
                    visible: favorite && !deleted
                    anchors.left: parent.left
                    anchors.leftMargin: 9
                    anchors.top: parent.top
                    anchors.topMargin: 9
                    width: 15
                    height: 15
                    name: "heart"
                    filled: true
                    color: "#FFFF3B30"
                }

                // duration badge
                Text {
                    visible: isVideo && durationText.length > 0
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10
                    text: durationText
                    color: "#FFFFFF"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                // hover action bar
                Row {
                    id: actions
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10
                    spacing: 6
                    opacity: tileArea.containsMouse ? 1.0 : 0.0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 140 } }

                    ActionChip {
                        chipIcon: lib.view === 2 ? "restoreArrow" : "heart"
                        chipTip: lib.view === 2 ? "Restore" : (favorite ? "Unfavorite" : "Favorite")
                        visible: lib.view !== 2
                        onChipClicked: lib.db.toggleFavorite(mediaId)
                    }
                    ActionChip {
                        chipIcon: "expand"
                        chipTip: "Open"
                        onChipClicked: lib.openMedia(mediaId)
                    }
                    ActionChip {
                        chipIcon: "trash"
                        chipTip: lib.view === 2 ? "Delete forever" : "Move to Trash"
                        danger: true
                        onChipClicked: {
                            if (lib.view === 2) lib.db.deletePermanently(mediaId)
                            else lib.db.moveToTrash(mediaId)
                        }
                    }
                    ActionChip {
                        chipIcon: "restoreArrow"
                        chipTip: "Restore"
                        visible: lib.view === 2
                        onChipClicked: lib.db.restore(mediaId)
                    }
                }

                MouseArea {
                    id: tileArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: lib.openMedia(mediaId)
                }
            }
        }
    }

    // ---- empty state ------------------------------------------------------
    Item {
        anchors.centerIn: grid
        visible: grid.count === 0
        Column {
            anchors.centerIn: parent
            spacing: 12
            VectorIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 46
                height: 46
                name: lib.view === 2 ? "trash" : (lib.view === 1 ? "heart" : "gallery")
                color: Theme.dark ? "#3A3A3E" : "#D4D4DA"
                strokeWidth: 1.2
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: lib.view === 2 ? "Trash is empty"
                    : lib.view === 1 ? "No favorites yet"
                    : "No captures yet"
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.Medium
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: lib.view !== 2
                text: "Press the shutter to take your first shot"
                color: Theme.textSecondary
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }
        }
    }

    // ----------------------------------------------------------------------
    component ActionChip: Item {
        id: chip
        property string chipIcon: ""
        property string chipTip: ""
        property bool danger: false
        signal chipClicked()

        width: 28
        height: 28
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: chip.danger ? (ca.pressed ? "#E6FF3B30" : (ca.containsMouse ? "#CCFF3B30" : "#A618181A"))
                               : (ca.pressed ? "#E6FFFFFF" : (ca.containsMouse ? "#CCFFFFFF" : "#A618181A"))
        }
        VectorIcon {
            anchors.centerIn: parent
            width: 14
            height: 14
            name: chip.chipIcon
            color: chip.danger ? "#FFFFFF" : (Theme.dark ? "#FFFFFF" : "#1C1C1E")
            strokeWidth: 1.7
        }
        MouseArea {
            id: ca
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.chipClicked()
        }
    }
}
