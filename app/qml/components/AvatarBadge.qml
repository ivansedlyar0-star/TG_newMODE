import QtQuick
import QtQuick.Effects

Item {
    id: root
    property real size: 40
    property string avatarPath: ""
    property string avatarColor: "#3a3f4b"
    property string initials: "?"
    property string ringStyle: "none" // "none" | "solid" | "glow" | "spin"
    property string ringColor: theme.accentColor
    property bool isModUser: false
    property bool showModDot: true

    readonly property bool hasImage: root.avatarPath.length > 0

    width: size
    height: size

    // Restrained ring (only when user explicitly enables ringStyle in profile settings)
    Rectangle {
        anchors.centerIn: parent
        width: root.size + (root.ringStyle === "none" ? 0 : 4)
        height: width
        radius: width / 2
        visible: root.ringStyle !== "none"
        color: "transparent"
        border.width: root.ringStyle === "none" ? 0 : 1.5
        border.color: theme.colorWithAlpha(root.ringColor, root.ringStyle === "glow" ? 0.72 : 0.55)
    }

    // Matte solid initials circle (no gradient orbs, no offscreen mask FBO)
    Rectangle {
        anchors.centerIn: parent
        width: root.size
        height: root.size
        radius: width / 2
        visible: !root.hasImage
        color: root.avatarColor
        Text {
            anchors.centerIn: parent
            text: root.initials
            color: "#ededed"
            font.family: theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(root.size * 0.34))
            font.weight: Font.Medium
        }
    }

    Loader {
        anchors.centerIn: parent
        width: root.size
        height: root.size
        active: root.hasImage
        sourceComponent: Item {
            anchors.fill: parent
            Rectangle {
                id: maskRect
                anchors.fill: parent
                radius: width / 2
                visible: false
                layer.enabled: true
            }
            Image {
                id: img
                anchors.fill: parent
                source: (root.avatarPath.startsWith("http") || root.avatarPath.startsWith("qrc:") || root.avatarPath.startsWith("file:"))
                    ? root.avatarPath
                    : "file://" + root.avatarPath
                visible: false
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
            }
            MultiEffect {
                source: img
                anchors.fill: parent
                visible: img.status === Image.Ready
                maskEnabled: true
                maskSource: maskRect
            }
        }
    }

    // Signature quiet sync indicator dot for mod users (no glow)
    Rectangle {
        width: 8
        height: 8
        radius: 4
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: root.isModUser && root.showModDot
        color: theme.accentColor
        border.color: "#141415"
        border.width: 1.5
    }
}
