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

    property string highlightQuery: ""
    property var reactionList: []
    property bool reactPickerOpen: false

    signal replyRequested(int id, string sender, string preview)
    signal editRequested(int id, string text)
    signal copyRequested(string text)
    signal pinRequested(int id, string preview)
    signal deleteRequested(int id)
    signal reactionToggled(int id, string emoji)

    readonly property real bubbleOpacity: root.outgoing ? theme.bubbleOutOpacity : theme.bubbleInOpacity
    readonly property string bubbleColor: root.outgoing ? theme.bubbleOutColor : theme.bubbleInColor
    readonly property string msgTextColor: root.outgoing ? theme.bubbleTextOutColor : theme.bubbleTextInColor
    readonly property bool isFullyTransparent: bubbleOpacity <= 0.02
    readonly property bool searchMatch: root.highlightQuery.length > 0 && root.text.toLowerCase().indexOf(root.highlightQuery.toLowerCase()) >= 0
    readonly property bool searchDimmed: root.highlightQuery.length > 0 && !searchMatch
    readonly property real maxBubbleWidth: Math.max(180, (ListView.view ? ListView.view.width : 500) * 0.76)

    width: ListView.view ? ListView.view.width : 500
    height: bubbleRect.height + (root.reactionList && root.reactionList.length > 0 ? 28 : 4)
    opacity: root.searchDimmed ? 0.34 : 1.0
    Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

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
        border.width: root.searchMatch ? 1.5 : (root.isFullyTransparent ? (bubbleHover.containsMouse ? 1.0 : 0.0) : theme.bubbleBorderWidth)
        border.color: root.searchMatch
            ? theme.accentColor
            : theme.colorWithAlpha("#ededed", root.isFullyTransparent ? 0.24 : Math.min(0.14, root.bubbleOpacity * 0.16 + 0.04))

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
                width: root.mediaPath.length > 0 ? Math.min(240, root.maxBubbleWidth - 24) : 168
                height: root.mediaPath.length > 0 && (root.mediaType === "photo" || root.mediaType === "image") ? 168 : 36
                radius: 8
                clip: true
                color: Qt.rgba(0, 0, 0, 0.28)

                Image {
                    anchors.fill: parent
                    source: root.mediaPath.length > 0 ? (root.mediaPath.startsWith("file:") ? root.mediaPath : ("file://" + root.mediaPath)) : ""
                    visible: root.mediaPath.length > 0 && (root.mediaType === "photo" || root.mediaType === "image")
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Row {
                    anchors.centerIn: parent
                    visible: root.mediaPath.length === 0 || (root.mediaType !== "photo" && root.mediaType !== "image")
                    spacing: 6
                    Icon {
                        name: (root.mediaType === "photo" || root.mediaType === "image") ? "image" : (root.mediaType === "voice" ? "mic" : "paperclip")
                        size: 14
                        color: root.msgTextColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: (root.mediaType === "photo" || root.mediaType === "image") ? "Фото"
                            : (root.mediaType === "video" ? "Видео"
                            : (root.mediaType === "voice" ? "Аудио" : "Файл"))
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

        // Reaction strip below bubble
        Row {
            visible: root.reactionList && root.reactionList.length > 0
            anchors.top: parent.bottom
            anchors.topMargin: 3
            anchors.right: root.outgoing ? parent.right : undefined
            anchors.left: root.outgoing ? undefined : parent.left
            spacing: 4
            Repeater {
                model: root.reactionList || []
                Rectangle {
                    required property var modelData
                    height: 20
                    width: rRow.implicitWidth + 10
                    radius: Math.min(10, theme.controlRadius)
                    color: modelData.mine
                        ? theme.colorWithAlpha(theme.uiAccentBtnBg, theme.isLight ? 0.16 : 0.22)
                        : theme.colorWithAlpha(theme.uiSurface, 0.78)
                    border.color: modelData.mine
                        ? theme.colorWithAlpha(theme.uiAccentBtnBg, 0.36)
                        : theme.colorWithAlpha(theme.uiBorder, 0.12)
                    border.width: 1
                    Row {
                        id: rRow
                        anchors.centerIn: parent
                        spacing: 3
                        Text { text: modelData.emoji; font.pixelSize: 11 }
                        Text { text: String(modelData.count); color: theme.uiText; font.family: "monospace"; font.pixelSize: 10 }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.reactionToggled(root.msgId, modelData.emoji)
                    }
                }
            }
        }

        // Quick reaction popover on hover button click
        Rectangle {
            visible: root.reactPickerOpen
            opacity: root.reactPickerOpen ? 1.0 : 0.0
            anchors.bottom: actionBar.top
            anchors.bottomMargin: 4
            anchors.right: root.outgoing ? parent.right : undefined
            anchors.left: root.outgoing ? undefined : parent.left
            height: 30
            width: quickReacts.implicitWidth + 8
            radius: Math.min(15, theme.controlRadius)
            color: theme.colorWithAlpha(theme.uiSurface, 0.96)
            border.color: theme.colorWithAlpha(theme.uiBorder, 0.14)
            border.width: 1
            z: 30
            Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

            Row {
                id: quickReacts
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: ["👍", "❤️", "🔥", "😂", "👏", "💯"]
                    Rectangle {
                        required property string modelData
                        width: 26; height: 24
                        radius: Math.min(12, theme.controlRadius)
                        color: rm.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.12) : "transparent"
                        Text { anchors.centerIn: parent; text: modelData; font.pixelSize: 13 }
                        MouseArea {
                            id: rm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.reactionToggled(root.msgId, modelData)
                                root.reactPickerOpen = false
                            }
                        }
                    }
                }
            }
        }

        // Quiet hover actions floating at bubble top edge (never clips past ChatView edges)
        Row {
            id: actionBar
            anchors.bottom: parent.top
            anchors.bottomMargin: 3
            anchors.right: root.outgoing ? parent.right : undefined
            anchors.left: root.outgoing ? undefined : parent.left
            spacing: 2
            z: 25
            opacity: (bubbleHover.containsMouse || actionHover.hovered || root.reactPickerOpen) ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

            HoverHandler { id: actionHover }

            Rectangle {
                width: 22; height: 22; radius: Math.min(11, theme.controlRadius)
                color: theme.colorWithAlpha(theme.uiSurface, 0.88)
                border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                Icon { anchors.centerIn: parent; name: "smile"; size: 12; color: theme.uiText }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.reactPickerOpen = !root.reactPickerOpen }
            }
            Rectangle {
                width: 22; height: 22; radius: Math.min(11, theme.controlRadius)
                color: theme.colorWithAlpha(theme.uiSurface, 0.88)
                border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                Icon { anchors.centerIn: parent; name: "reply"; size: 12; color: theme.uiText }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.replyRequested(root.msgId, root.senderName, root.text.slice(0, 56)) }
            }
            Rectangle {
                visible: root.outgoing
                width: 22; height: 22; radius: Math.min(11, theme.controlRadius)
                color: theme.colorWithAlpha(theme.uiSurface, 0.88)
                border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                Icon { anchors.centerIn: parent; name: "edit"; size: 12; color: theme.uiText }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.editRequested(root.msgId, root.text) }
            }
            Rectangle {
                width: 22; height: 22; radius: Math.min(11, theme.controlRadius)
                color: theme.colorWithAlpha(theme.uiSurface, 0.88)
                border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                Icon { anchors.centerIn: parent; name: "copy"; size: 12; color: theme.uiText }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.copyRequested(root.text) }
            }
            Rectangle {
                width: 22; height: 22; radius: Math.min(11, theme.controlRadius)
                color: theme.colorWithAlpha(theme.uiSurface, 0.88)
                border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                Icon { anchors.centerIn: parent; name: "pin"; size: 12; color: theme.uiText }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pinRequested(root.msgId, root.text.slice(0, 72)) }
            }
            Rectangle {
                width: 22; height: 22; radius: Math.min(11, theme.controlRadius)
                color: theme.colorWithAlpha(theme.uiSurface, 0.88)
                border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                Icon { anchors.centerIn: parent; name: "trash"; size: 12; color: "#e57376" }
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
