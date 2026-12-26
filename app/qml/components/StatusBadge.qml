import QtQuick

// Compact Telegram Premium-style status badge next to display names:
// renders either a custom image/GIF/WebP/APNG or a text/emoji status.
Item {
    id: root
    property string statusEmoji: ""
    property string statusImageUrl: ""
    property real size: 18

    readonly property string resolvedUrl: root.statusImageUrl.length > 0 ? syncClient.resolveMediaUrl(root.statusImageUrl) : ""
    readonly property bool hasImage: resolvedUrl.length > 0
    readonly property bool hasEmoji: !hasImage && root.statusEmoji.trim().length > 0
    readonly property bool active: hasImage || hasEmoji

    visible: active
    width: active ? (hasImage ? size : emojiTxt.implicitWidth) : 0
    height: active ? size : 0
    implicitWidth: width
    implicitHeight: height

    AnimatedImage {
        anchors.fill: parent
        visible: root.hasImage
        source: root.hasImage ? root.resolvedUrl : ""
        fillMode: Image.PreserveAspectFit
        playing: theme.animationsEnabled
        asynchronous: true
        cache: true
        smooth: true
    }

    Text {
        id: emojiTxt
        anchors.centerIn: parent
        visible: root.hasEmoji
        text: root.statusEmoji
        color: theme.textPrimary
        font.family: theme.fontFamily
        font.pixelSize: Math.max(11, Math.round(root.size * 0.88))
    }
}
