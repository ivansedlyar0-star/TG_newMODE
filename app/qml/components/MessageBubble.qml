import QtQuick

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
    readonly property real maxBubbleWidth: Math.max(180, (ListView.view ? ListView.view.width : 500) * 0.76)

    width: ListView.view ? ListView.view.width : 500
    height: bubbleRect.height + 4

    Rectangle {
        id: bubbleRect
        anchors.right: root.outgoing ? parent.right : undefined
        anchors.left: root.outgoing ? undefined : parent.left
        anchors.rightMargin: root.outgoing ? 12 : 0
        anchors.leftMargin: root.outgoing ? 0 : 12

        width: Math.min(root.maxBubbleWidth, Math.max(contentCol.implicitWidth + 24, 88))
        height: contentCol.implicitHeight + 16
        radius: Math.min(20, theme.bubbleRadius)

        color: theme.colorWithAlpha(root.bubbleColor, root.bubbleOpacity)
        border.width: root.isFullyTransparent ? (bubbleHover.containsMouse ? 1.0 : 0.0) : theme.bubbleBorderWidth
        border.color: theme.colorWithAlpha("#ededed", root.isFullyTransparent ? 0.24 : Math.min(0.14, root.bubbleOpacity * 0.16 + 0.04))

        Column {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 8
            spacing: 4

            // Quiet reply header
            Rectangle {
                visible: root.replyToId > 0 && root.replyToPreview.length > 0
                width: parent.width
                height: replyCol.implicitHeight + 8
                radius: 6
                color: Qt.rgba(0.08, 0.08, 0.10, root.isFullyTransparent ? 0.28 : 0.20)

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 2; radius: 1
                    color: theme.replyAccentColor
                }
                Column {
                    id: replyCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 8
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        width: parent.width
                        text: root.replyToSender.length > 0 ? root.replyToSender : "Ответ"
                        color: theme.colorWithAlpha(root.msgTextColor, 0.92)
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: root.replyToPreview
                        color: theme.colorWithAlpha(root.msgTextColor, 0.68)
                        font.family: theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }

            // Inline media slot
            Rectangle {
                visible: root.mediaType.length > 0
                width: root.mediaPath.length > 0 ? Math.min(240, root.maxBubbleWidth - 24) : 156
                height: root.mediaPath.length > 0 ? 168 : 36
                radius: 8
                clip: true
                color: Qt.rgba(0, 0, 0, 0.28)

                Image {
                    anchors.fill: parent
                    source: root.mediaPath.length > 0 ? ("file://" + root.mediaPath) : ""
                    visible: root.mediaPath.length > 0
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Row {
                    anchors.centerIn: parent
                    visible: root.mediaPath.length === 0
                    spacing: 6
                    Icon { name: root.mediaType === "photo" ? "image" : (root.mediaType === "voice" ? "mic" : "paperclip"); size: 14; color: root.msgTextColor; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: root.mediaType === "photo" ? "Фото" : (root.mediaType === "video" ? "Видео" : (root.mediaType === "voice" ? "Аудио" : "Файл"))
                        color: root.msgTextColor
                        font.pixelSize: 12
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    visible: root.mediaPath.length === 0
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tg.requestMedia(tg.activeChatId, root.msgId)
                }
            }

            TextMetrics {
                id: tm
                font.family: theme.fontFamily
                font.pixelSize: theme.baseFontSize
                text: root.text
            }

            Text {
                width: Math.min(root.maxBubbleWidth - 24, Math.max(tm.advanceWidth + 4, metaRow.implicitWidth + 8))
                text: root.text
                color: root.msgTextColor
                font.family: theme.fontFamily
                font.pixelSize: theme.baseFontSize
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                style: root.isFullyTransparent ? Text.Raised : Text.Normal
                styleColor: Qt.rgba(0, 0, 0, 0.72)
            }

            Row {
                id: metaRow
                anchors.right: parent.right
                spacing: 4
                Text {
                    visible: root.edited
                    text: "изм"
                    color: theme.colorWithAlpha(root.msgTextColor, 0.52)
                    font.pixelSize: 10
                }
                Text {
                    text: root.timeText
                    color: theme.colorWithAlpha(root.msgTextColor, 0.58)
                    font.family: "monospace"
                    font.pixelSize: 10
                }
                Icon {
                    visible: root.outgoing
                    name: root.read ? "check-double" : "check"
                    size: 12
                    color: theme.colorWithAlpha(root.msgTextColor, 0.78)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // Quiet hover actions (reply / trash line icons)
        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: root.outgoing ? parent.left : undefined
            anchors.left: root.outgoing ? undefined : parent.right
            anchors.rightMargin: 6
            anchors.leftMargin: 6
            spacing: 4
            visible: bubbleHover.containsMouse

            Rectangle {
                width: 24; height: 24; radius: 6
                color: Qt.rgba(0.08, 0.08, 0.09, 0.80)
                border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                Icon { anchors.centerIn: parent; name: "reply"; size: 13; color: "#ededed" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.replyRequested(root.msgId, root.senderName, root.text.slice(0, 56)) }
            }
            Rectangle {
                width: 24; height: 24; radius: 6
                color: Qt.rgba(0.08, 0.08, 0.09, 0.80)
                border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                Icon { anchors.centerIn: parent; name: "trash"; size: 13; color: "#e57376" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.deleteRequested(root.msgId) }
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
