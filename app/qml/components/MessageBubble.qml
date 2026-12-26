import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property int msgId
    required property string text
    required property string timeText
    required property bool outgoing
    required property bool read
    required property bool edited
    required property int replyToId
    required property string replyToSender
    required property string replyToPreview
    required property string mediaType
    required property string mediaPath
    required property string senderName
    signal replyRequested(int id, string sender, string preview)
    signal deleteRequested(int id)

    readonly property real bubbleOpacity: root.outgoing ? theme.bubbleOutOpacity : theme.bubbleInOpacity
    readonly property string bubbleColor: root.outgoing ? theme.bubbleOutColor : theme.bubbleInColor
    readonly property string msgTextColor: root.outgoing ? theme.bubbleTextOutColor : theme.bubbleTextInColor
    readonly property bool isFullyTransparent: bubbleOpacity <= 0.02
    readonly property real maxBubbleWidth: Math.max(180, (ListView.view ? ListView.view.width : 500) * 0.78)

    width: ListView.view ? ListView.view.width : 500
    height: bubbleRect.height + 6

    Rectangle {
        id: bubbleRect
        anchors.right: root.outgoing ? parent.right : undefined
        anchors.left: root.outgoing ? undefined : parent.left
        anchors.rightMargin: root.outgoing ? 12 : 0
        anchors.leftMargin: root.outgoing ? 0 : 12

        width: Math.min(root.maxBubbleWidth, Math.max(contentCol.implicitWidth + 24, 92))
        height: contentCol.implicitHeight + 16
        radius: theme.bubbleRadius

        color: theme.colorWithAlpha(root.bubbleColor, root.bubbleOpacity)
        border.width: root.isFullyTransparent ? (bubbleHover.containsMouse ? 0.8 : 0.0) : theme.bubbleBorderWidth
        border.color: theme.colorWithAlpha(theme.bubbleBorderColor, root.isFullyTransparent ? 0.35 : Math.min(0.42, root.bubbleOpacity * 0.55 + 0.08))

        Column {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 8
            spacing: 4

            // Reply header bar
            Rectangle {
                visible: root.replyToId > 0 && root.replyToPreview.length > 0
                width: parent.width
                height: replyCol.implicitHeight + 8
                radius: 8
                color: theme.colorWithAlpha(theme.replyAccentColor, root.isFullyTransparent ? 0.16 : 0.24)

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 3; radius: 1.5
                    color: theme.replyAccentColor
                }
                Column {
                    id: replyCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 9
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        width: parent.width
                        text: root.replyToSender.length > 0 ? root.replyToSender : "Ответ"
                        color: root.outgoing ? "#FFE5F2" : theme.replyAccentColor
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: root.replyToPreview
                        color: theme.colorWithAlpha(root.msgTextColor, 0.85)
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }

            // Inline media preview
            Rectangle {
                visible: root.mediaType.length > 0
                width: root.mediaPath.length > 0 ? Math.min(240, root.maxBubbleWidth - 24) : 164
                height: root.mediaPath.length > 0 ? 170 : 40
                radius: 12
                clip: true
                color: theme.colorWithAlpha("#000000", 0.24)

                Image {
                    anchors.fill: parent
                    source: root.mediaPath.length > 0 ? ("file://" + root.mediaPath) : ""
                    visible: root.mediaPath.length > 0
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Text {
                    anchors.centerIn: parent
                    visible: root.mediaPath.length === 0
                    text: root.mediaType === "photo" ? "🖼 Загрузить фото"
                        : (root.mediaType === "video" ? "🎬 Загрузить видео"
                        : (root.mediaType === "voice" ? "🎙 Голосовое" : "📎 Файл"))
                    color: root.msgTextColor
                    font.pixelSize: 12
                }
                MouseArea {
                    anchors.fill: parent
                    visible: root.mediaPath.length === 0
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tg.requestMedia(tg.activeChatId, root.msgId)
                }
            }

            // Clean natural-width wrapping message text + bottom-right metadata row
            TextMetrics {
                id: tm
                font.family: theme.fontFamily
                font.pixelSize: theme.baseFontSize
                text: root.text
            }

            Text {
                id: msgTxt
                width: Math.min(root.maxBubbleWidth - 24, Math.max(tm.advanceWidth + 4, metaRow.implicitWidth + 8))
                text: root.text
                color: root.msgTextColor
                font.family: theme.fontFamily
                font.pixelSize: theme.baseFontSize
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                style: root.isFullyTransparent ? Text.Raised : Text.Normal
                styleColor: Qt.rgba(0, 0, 0, 0.78)
            }

            Row {
                id: metaRow
                anchors.right: parent.right
                spacing: 4
                Text {
                    visible: root.edited
                    text: "изм."
                    color: theme.colorWithAlpha(root.msgTextColor, 0.65)
                    font.pixelSize: 10
                }
                Text {
                    text: root.timeText
                    color: theme.colorWithAlpha(root.msgTextColor, 0.72)
                    font.pixelSize: 10
                }
                Text {
                    visible: root.outgoing
                    text: root.read ? "✓✓" : "✓"
                    color: theme.colorWithAlpha(root.msgTextColor, 0.92)
                    font.pixelSize: 10
                    font.weight: Font.Bold
                }
            }
        }

        // Hover Reply / Delete pill
        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: root.outgoing ? parent.left : undefined
            anchors.left: root.outgoing ? undefined : parent.right
            anchors.rightMargin: 6
            anchors.leftMargin: 6
            spacing: 4
            visible: bubbleHover.containsMouse

            Rectangle {
                width: 24; height: 24; radius: 12
                color: theme.colorWithAlpha("#11131E", 0.68)
                Text { anchors.centerIn: parent; text: "↩"; color: "#FFFFFF"; font.pixelSize: 12 }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.replyRequested(root.msgId, root.senderName, root.text.slice(0, 56))
                }
            }
            Rectangle {
                width: 24; height: 24; radius: 12
                color: theme.colorWithAlpha("#451E2E", 0.76)
                Text { anchors.centerIn: parent; text: "×"; color: "#FFD6E0"; font.pixelSize: 14 }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.deleteRequested(root.msgId)
                }
            }
        }

        MouseArea {
            id: bubbleHover
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }
    }
}
