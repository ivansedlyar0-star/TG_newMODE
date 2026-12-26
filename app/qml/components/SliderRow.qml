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
    height: 44

    Row {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 8
        Text {
            text: root.label
            color: theme.uiTextMuted
            font.family: theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.Normal
            width: parent.width - valText.implicitWidth - 8
            elide: Text.ElideRight
        }
        Text {
            id: valText
            text: (root.decimals === 0 ? Math.round(slider.value) : slider.value.toFixed(root.decimals)) + root.suffix
            color: theme.uiText
            font.family: "monospace"
            font.pixelSize: 12
        }
    }

    Slider {
        id: slider
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 20
        from: root.from
        to: root.to
        stepSize: root.stepSize
        value: root.value
        onMoved: root.moved(value)

        background: Rectangle {
            x: slider.leftPadding
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: slider.availableWidth
            height: 3
            radius: 1.5
            color: theme.colorWithAlpha(theme.uiBorder, theme.isLight ? 0.16 : 0.14)
            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: 1.5
                color: theme.uiAccentBtnBg
            }
        }
        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: 14
            height: 14
            radius: 7
            color: theme.isLight ? "#ffffff" : (slider.pressed ? "#ffffff" : "#ededed")
            border.color: theme.isLight ? Qt.rgba(0, 0, 0, 0.22) : "#141415"
            border.width: 1.5
        }
    }
}
