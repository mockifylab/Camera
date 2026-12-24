import QtQuick 2.15
import CuteCamera 1.0
import CuteTheme 1.0

/*
 * FilterStrip.qml
 * ---------------
 * Floating strip of realtime looks shown directly above the capture dock.
 */
Row {
    id: strip

    property string currentFilter: "Normal"
    property bool   open: false
    property var    names: ["Normal", "Warm", "Cool", "Vivid", "Noir"]

    signal filterPicked(string name)

    spacing: 6
    visible: open
    opacity: open ? 1.0 : 0.0
    scale: open ? 1.0 : 0.94
    transformOrigin: Item.Bottom
    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on scale   { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

    function toggle() { open = !open }
    function dismiss() { open = false }

    Repeater {
        model: strip.names
        delegate: Item {
            id: cell
            width: label.implicitWidth + 24
            height: 30

            Rectangle {
                anchors.fill: parent
                radius: Theme.pillRadius
                color: strip.currentFilter === modelData ? Theme.accentSoftBg
                     : (fArea.pressed ? "#66000000"
                                      : (fArea.containsMouse ? "#4D000000" : "#33000000"))
                Behavior on color { ColorAnimation { duration: 130 } }
            }
            Rectangle {
                anchors.fill: parent
                radius: Theme.pillRadius
                color: "transparent"
                border.width: 1
                border.color: strip.currentFilter === modelData ? "#4D34C759" : "#1FFFFFFF"
            }
            Text {
                id: label
                anchors.centerIn: parent
                text: modelData
                color: strip.currentFilter === modelData ? "#FFFFFF" : "#E0FFFFFF"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: strip.currentFilter === modelData ? Font.Medium : Font.Normal
            }
            MouseArea {
                id: fArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    strip.currentFilter = modelData
                    strip.filterPicked(modelData)
                }
            }
        }
    }
}
