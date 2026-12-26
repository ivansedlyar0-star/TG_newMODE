import QtQuick
import QtQuick.Effects

Item {
    id: root
    property real size: 46
    property string avatarPath: ""
    property string avatarColor: "#5E81AC"
    property string initials: "?"
    property string ringStyle: "none" // "none" | "solid" | "glow" | "spin"
    property string ringColor: theme.accentColor
    property bool isModUser: false
    property bool showModDot: true

    readonly property bool hasImage: root.avatarPath.length > 0

    width: size
    height: size

    // Halo ring (solid / glow / spinning gradient)
    Rectangle {
        anchors.centerIn: parent
        width: root.size + (root.ringStyle === "none" ? 0 : 6)
        height: width
        radius: width / 2
        visible: root.ringStyle !== "none"
        color: "transparent"
        border.width: root.ringStyle === "solid" ? 2 : (root.ringStyle === "glow" ? 2.5 : 0)
        border.color: theme.colorWithAlpha(root.ringColor, root.ringStyle === "glow" ? 0.88 : 0.82)

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            visible: root.ringStyle === "spin"
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: root.ringColor }
                GradientStop { position: 0.5; color: theme.accentSecondary }
                GradientStop { position: 1.0; color: "#FFFFFF" }
            }
            RotationAnimation on rotation {
                running: parent.visible && theme.animationsEnabled
                from: 0; to: 360; duration: 3200; loops: Animation.Infinite
            }
        }
    }

    // Crisp circular gradient initials (ZERO offscreen FBO texture allocated when no image!)
    Rectangle {
        anchors.centerIn: parent
        width: root.size
        height: root.size
        radius: width / 2
        visible: !root.hasImage
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(root.avatarColor, 1.24) }
            GradientStop { position: 1.0; color: Qt.darker(root.avatarColor, 1.16) }
        }
        Text {
            anchors.centerIn: parent
            text: root.initials
            color: "#FFFFFF"
            font.family: theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(root.size * 0.35))
            font.weight: Font.DemiBold
        }
    }

    // Masked photo loader — ONLY instantiated when an actual avatar image file exists!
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

    // Live mod-user indicator spark dot
    Rectangle {
        width: Math.max(9, Math.round(root.size * 0.21))
        height: width
        radius: width / 2
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: root.isModUser && root.showModDot
        color: theme.accentSecondary
        border.color: "#FFFFFF"
        border.width: 1.5
    }
}
