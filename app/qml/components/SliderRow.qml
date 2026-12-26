import QtQuick
import QtQuick.Controls

Item {
    id: root
    property string label: ""
    property real value: 0
    property real from: 0
    property real to: 1
    property real stepSize: 0.01
    property string suffix: ""
    property int decimals: 2
    signal moved(real newValue)

    width: parent ? parent.width : 300
    height: 46

    Row {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        Text {
            text: root.label
            color: theme.textPrimary
            font.family: theme.fontFamily
            font.pixelSize: 12
            width: parent.width - valText.implicitWidth
            elide: Text.ElideRight
        }
        Text {
            id: valText
            text: (root.decimals === 0 ? Math.round(slider.value) : slider.value.toFixed(root.decimals)) + root.suffix
            color: theme.accentColor
            font.family: "monospace"
            font.pixelSize: 12
        }
    }

    Slider {
        id: slider
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 22
        from: root.from
        to: root.to
        stepSize: root.stepSize
        value: root.value
        onMoved: root.moved(value)

        background: Rectangle {
            x: slider.leftPadding
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: slider.availableWidth
            height: 4
            radius: 2
            color: theme.colorWithAlpha("#FFFFFF", 0.18)
            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: 2
                color: theme.accentColor
            }
        }
        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: 14; height: 14; radius: 7
            color: slider.pressed ? "#FFFFFF" : theme.accentColor
            border.color: "#FFFFFF"
            border.width: 1.5
        }
    }
}
