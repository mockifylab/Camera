import QtQuick 2.15
import QtQuick.Controls 2.15
import QtMultimedia 5.15
import QtGraphicalEffects 1.15
import CuteCamera 1.0
import CuteTheme 1.0

/*
 * MediaLightbox.qml
 * -----------------
 * Full-size viewer over the library. Arrow keys / on-screen chevrons step
 * through the current view, Esc closes, and the action row mirrors the hover
 * actions on the grid tiles.
 */
Item {
    id: box

    property bool   open: false
    property int    row: 0
    readonly property var db: CameraCtl.library
    readonly property int count: db.visibleCount
    property string currentId: ""
    property string currentPath: ""
    property string currentName: ""
    property string currentMeta: ""
    property bool   currentFav: false
    property bool   currentVideo: false

    // keep the sidebar (and the window controls) visible while browsing
    property int    leftInset: 0

    anchors.fill: parent
    anchors.leftMargin: leftInset
    visible: open
    z: 60

    onCountChanged: if (row >= count) row = Math.max(0, count - 1)

    opacity: open ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

    function show(id) {
        var r = db.rowForId(id)
        if (r < 0)
            return
        row = r
        loadRow()
        open = true
        canvas.forceActiveFocus()
    }
    function close() {
        open = false
        player.stop()
    }
    function step(delta) {
        if (count === 0)
            return
        row = (row + delta + count) % count
        loadRow()
    }
    // Only hand a file to the media backend if it really is a container it can
    // decode. A clip recorded without a capture device is stored as a poster
    // JPEG, and feeding that to QMediaPlayer spins up an audio backend that
    // can only fail.
    readonly property var videoExt: /(\.mp4|\.webm|\.mov|\.m4v|\.mkv|\.avi|\.3gp)$/i

    function loadRow() {
        currentId   = db.idFor(row)
        currentPath = db.pathFor(row)
        var info = db.infoFor(currentId)
        currentName  = info.name
        currentMeta  = info.meta
        currentFav   = info.favorite
        currentVideo = info.isVideo && videoExt.test(info.path)
        if (currentVideo && info.path.length > 0)
            player.source = "file://" + info.path
        else
            player.source = ""
    }

    // ---- scrim ------------------------------------------------------------
    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        MouseArea { anchors.fill: parent; onClicked: box.close() }
    }

    // ---- canvas -----------------------------------------------------------
    Item {
        id: canvas
        anchors.fill: parent
        anchors.margins: 26
        focus: true
        clip: true

        Keys.onEscapePressed: box.close()
        Keys.onLeftPressed:   box.step(-1)
        Keys.onRightPressed:  box.step(1)
        Keys.onDownPressed:   box.step(1)
        Keys.onUpPressed:     box.step(-1)
        Keys.onSpacePressed:  player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()

        Image {
            id: photo
            anchors.centerIn: parent
            width: Math.min(parent.width, sourceSize.width > 0 ? sourceSize.width : parent.width)
            height: Math.min(parent.height, sourceSize.height > 0 ? sourceSize.height : parent.height)
            visible: !box.currentVideo
            fillMode: Image.PreserveAspectFit
            smooth: true
            cache: true
            source: box.currentPath.length > 0 ? "file://" + box.currentPath : ""
            asynchronous: true
        }

        Loader {
            anchors.centerIn: parent
            active: box.currentVideo
            width: parent.width
            height: parent.height
            sourceComponent: videoComp
        }
    }

    Component {
        id: videoComp
        Item {
            VideoOutput {
                anchors.fill: parent
                anchors.margins: 26
                source: player
                fillMode: VideoOutput.PreserveAspectFit
            }
            Rectangle {
                anchors.centerIn: parent
                width: 62
                height: 62
                radius: 31
                visible: player.playbackState !== MediaPlayer.PlayingState
                color: "#80000000"
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: player.play()
                }
                VectorIcon {
                    anchors.centerIn: parent
                    anchors.leftMargin: 3
                    width: 24
                    height: 24
                    name: "play"
                    color: "#FFFFFF"
                }
            }
        }
    }

    MediaPlayer {
        id: player
        autoPlay: false
    }

    // ---- header -----------------------------------------------------------
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 56
        visible: box.open
        color: "#00000000"
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: "#99000000" }
            GradientStop { position: 1.0; color: "#00000000" }
        }

        Column {
            anchors.left: parent.left
            anchors.leftMargin: 22
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                text: box.currentName
                color: "#FFFFFF"
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.Medium
                elide: Text.ElideMiddle
                width: Math.min(implicitWidth, box.width * 0.5)
            }
            Text {
                text: box.currentMeta
                color: "#B3FFFFFF"
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            HeadChip {
                icon: "heart"
                activeIcon: box.currentFav
                active: box.currentFav
                tip: "Favorite"
                onClicked: { db.toggleFavorite(box.currentId); loadRow() }
            }
            HeadChip {
                icon: box.db.view === 2 ? "restoreArrow" : "trash"
                tip: box.db.view === 2 ? "Restore" : "Trash"
                danger: box.db.view !== 2
                onClicked: {
                    if (box.db.view === 2) { db.restore(box.currentId) }
                    else { db.moveToTrash(box.currentId) }
                    box.close()
                }
            }
            HeadChip {
                icon: "close"
                tip: "Close"
                onClicked: box.close()
            }
        }
    }

    // ---- navigation chevrons ---------------------------------------------
    Repeater {
        model: ListModel {
            ListElement { dir: -1 }
            ListElement { dir: 1 }
        }
        delegate: Rectangle {
            readonly property int which: index
            width: 38
            height: 38
            radius: 19
            visible: box.count > 1
            color: navArea.pressed ? "#80FFFFFF" : "#4018181A"
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: which === 0 ? parent.left : undefined
            anchors.right: which === 1 ? parent.right : undefined
            anchors.leftMargin: 14
            anchors.rightMargin: 14

            VectorIcon {
                anchors.centerIn: parent
                width: 18
                height: 18
                name: which === 0 ? "chevronRight" : "chevronRight"
                color: "#FFFFFF"
                strokeWidth: 2.0
                transform: Rotation { origin: Qt.vector3d(9, 9, 0); angle: which === 0 ? 180 : 0 }
            }
            MouseArea {
                id: navArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: box.step(which === 0 ? -1 : 1)
            }
        }
    }

    // ----------------------------------------------------------------------
    component HeadChip: Item {
        id: chip
        property string icon: ""
        property string tip: ""
        property bool active: false
        property bool danger: false
        property bool activeIcon: false
        signal clicked()

        width: 34
        height: 34
        Rectangle {
            anchors.fill: parent
            radius: 9
            color: chip.danger ? (hArea.containsMouse ? "#66FF3B30" : "#4018181A")
                               : (hArea.containsMouse ? "#80FFFFFF" : "#4018181A")
        }
        VectorIcon {
            anchors.centerIn: parent
            width: 16
            height: 16
            name: chip.icon
            filled: chip.activeIcon
            color: chip.activeIcon ? "#FFFF3B30" : "#FFFFFF"
            strokeWidth: 1.7
        }
        MouseArea {
            id: hArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }
}
