import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

Item {
    id: root
    property int replyToId: 0
    property string replyToSender: ""
    property string replyToPreview: ""
    signal profileRequested(var userId)
    signal settingsRequested()

    readonly property var chat: tg.activeChat
    readonly property bool isRevolver: theme.layoutMode === "revolver"
    readonly property bool peerHasModProfile: Boolean(chat && chat.chatId && syncClient.hasProfile(chat.chatId))

    Item {
        id: chatShell
        anchors.fill: parent

        Rectangle {
            id: shellMask
            anchors.fill: parent
            radius: root.isRevolver ? theme.chatContainerRadius : 16
            visible: false
            layer.enabled: root.isRevolver || (theme.chatBackdropUrl.length > 0 && theme.chatBackdropOpacity > 0.01)
        }

        Rectangle {
            anchors.fill: parent
            radius: root.isRevolver ? theme.chatContainerRadius : 16
            visible: root.isRevolver || theme.chatBackdropOpacity > 0.01
            color: theme.colorWithAlpha(theme.panelColor, root.isRevolver ? 0.28 : 0.06)
            border.color: root.isRevolver ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
            border.width: root.isRevolver ? 1 : 0
            clip: true

            Loader {
                anchors.fill: parent
                active: theme.chatBackdropUrl.length > 0 && theme.chatBackdropOpacity > 0.01
                sourceComponent: Item {
                    anchors.fill: parent
                    Image {
                        id: backdropImg
                        anchors.fill: parent
                        source: theme.chatBackdropUrl
                        visible: false
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }
                    MultiEffect {
                        source: backdropImg
                        anchors.fill: parent
                        opacity: theme.chatBackdropOpacity
                        visible: backdropImg.status === Image.Ready
                        maskEnabled: true
                        maskSource: shellMask
                    }
                }
            }
        }

        // Quiet empty state (no sparkle emoji)
        Column {
            anchors.centerIn: parent
            spacing: 8
            visible: tg.activeChatId === 0
            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "revolver"; size: 28; color: theme.textSecondary; opacity: 0.65 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Выбери чат"; color: theme.textPrimary; font.family: theme.fontFamily; font.pixelSize: 14; opacity: 0.72 }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.isRevolver ? 16 : 4
            spacing: 8
            visible: tg.activeChatId !== 0

            // Top bar (52px, radius 12)
            GlassPanel {
                id: topBar
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 52
                radius: 12
                baseColor: root.isRevolver ? theme.panelColor : "#19191b"
                glassOpacity: root.isRevolver ? Math.min(0.72, theme.panelOpacity + 0.08) : Math.max(0.56, theme.panelOpacity)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 10

                    AvatarBadge {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        size: 34
                        avatarPath: root.chat.avatarPath || ""
                        avatarColor: root.chat.avatarColor || "#3a3f4b"
                        initials: root.chat.initials || "?"
                        isModUser: root.peerHasModProfile
                        ringStyle: "none"
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.profileRequested(root.chat.chatId) }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                width: parent.width
                                text: root.chat.title || "Чат"
                                color: theme.textPrimary
                                font.family: theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: root.peerHasModProfile ? "тема синхронизирована" : "в сети"
                                color: theme.colorWithAlpha(theme.textPrimary, 0.56)
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.profileRequested(root.chat.chatId) }
                    }

                    // Quiet hairline button to preview friend's chat theme
                    Rectangle {
                        visible: root.peerHasModProfile || theme.previewingFriendTheme
                        Layout.preferredWidth: topBar.width > 420 ? (themeBtnRow.implicitWidth + 16) : 32
                        Layout.preferredHeight: 30
                        radius: 8
                        color: theme.previewingFriendTheme ? "#ededed" : Qt.rgba(1, 1, 1, 0.08)
                        border.color: Qt.rgba(1, 1, 1, 0.10)
                        border.width: 1
                        Row {
                            id: themeBtnRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon {
                                name: theme.previewingFriendTheme ? "rotate" : "swatch"
                                size: 14
                                color: theme.previewingFriendTheme ? "#141415" : theme.textPrimary
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                visible: topBar.width > 420
                                text: theme.previewingFriendTheme ? "Моя тема" : "Его тема"
                                color: theme.previewingFriendTheme ? "#141415" : theme.textPrimary
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (theme.previewingFriendTheme) {
                                    theme.restoreOwnTheme()
                                } else {
                                    var prof = syncClient.getCachedProfile(root.chat.chatId)
                                    if (prof && prof.theme_json) {
                                        theme.applyFriendThemeTemporary(prof.theme_json)
                                        tg.showToast("Применена тема собеседника")
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8
                        color: modeH.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        Icon { anchors.centerIn: parent; name: root.isRevolver ? "list" : "revolver"; size: 16; color: theme.textSecondary }
                        MouseArea {
                            id: modeH; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { theme.layoutMode = root.isRevolver ? "classic" : "revolver"; theme.save() }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8
                        color: gearH.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        Icon { anchors.centerIn: parent; name: "settings"; size: 16; color: theme.textSecondary }
                        MouseArea {
                            id: gearH; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.settingsRequested()
                        }
                    }
                }
            }

            // Pinned bar (quiet hairline strip)
            GlassPanel {
                visible: messageModel.pinnedText.length > 0 && !root.isRevolver
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 40
                radius: 10
                baseColor: "#19191b"
                glassOpacity: Math.max(0.52, theme.panelOpacity * 0.92)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    Icon { name: "pin"; size: 14; color: theme.textSecondary }
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Закреплено"; color: theme.colorWithAlpha(theme.textPrimary, 0.90); font.family: theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium }
                        Text { width: parent.width; text: messageModel.pinnedText; color: theme.colorWithAlpha(theme.textPrimary, 0.62); font.family: theme.fontFamily; font.pixelSize: 11; elide: Text.ElideRight }
                    }
                    Icon {
                        name: "close"; size: 14; color: theme.textSecondary
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: messageModel.dismissPinned() }
                    }
                }
            }

            // Virtualized messages
            ListView {
                id: msgList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                cacheBuffer: 420
                model: messageModel
                onCountChanged: Qt.callLater(() => msgList.positionViewAtEnd())
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: MessageBubble {
                    onReplyRequested: (id, sender, preview) => {
                        root.replyToId = id
                        root.replyToSender = sender
                        root.replyToPreview = preview
                        composerInput.forceActiveFocus()
                    }
                    onDeleteRequested: (id) => tg.deleteMessage(id)
                }
            }

            // Reply bar
            GlassPanel {
                visible: root.replyToId > 0
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 32
                radius: 8
                baseColor: "#19191b"
                glassOpacity: 0.72
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8
                    Icon { name: "reply"; size: 13; color: theme.textSecondary }
                    Text {
                        Layout.fillWidth: true
                        text: (root.replyToSender || "Ответ") + ": " + root.replyToPreview
                        color: theme.textPrimary
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    Icon {
                        name: "close"; size: 13; color: theme.textSecondary
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.replyToId = 0; root.replyToSender = ""; root.replyToPreview = "" }
                        }
                    }
                }
            }

            // Composer bar (44px, radius 12)
            GlassPanel {
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 44
                radius: 12
                baseColor: root.isRevolver ? "#e8eaee" : "#19191b"
                glassOpacity: root.isRevolver ? 0.84 : Math.max(0.68, theme.panelOpacity)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    spacing: 10

                    Icon {
                        name: "paperclip"
                        size: 16
                        color: root.isRevolver ? "#3b4252" : theme.textSecondary
                    }

                    TextInput {
                        id: composerInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: root.isRevolver ? "#141415" : theme.textPrimary
                        font.family: theme.fontFamily
                        font.pixelSize: 14
                        clip: true
                        selectByMouse: true
                        Keys.onReturnPressed: (ev) => {
                            if (!(ev.modifiers & Qt.ShiftModifier)) {
                                sendCurrent()
                                ev.accepted = true
                            }
                        }
                        Text {
                            visible: composerInput.text.length === 0
                            text: "Сообщение"
                            color: root.isRevolver ? "#5a6275" : theme.colorWithAlpha(theme.textPrimary, 0.45)
                            font: composerInput.font
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }

                    Icon {
                        name: "smile"
                        size: 17
                        color: root.isRevolver ? "#4b5565" : theme.textSecondary
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: composerInput.text += " :)" }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8
                        color: composerInput.text.trim().length > 0
                            ? (root.isRevolver ? "#141415" : "#ededed")
                            : "transparent"
                        Icon {
                            anchors.centerIn: parent
                            name: composerInput.text.trim().length > 0 ? "send" : "mic"
                            size: 15
                            color: composerInput.text.trim().length > 0
                                ? (root.isRevolver ? "#ededed" : "#141415")
                                : (root.isRevolver ? "#3b4252" : theme.textSecondary)
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sendCurrent() }
                    }
                }
            }
        }
    }

    function sendCurrent() {
        var t = composerInput.text.trim()
        if (t.length === 0) return
        tg.sendMessage(t, root.replyToId)
        composerInput.text = ""
        root.replyToId = 0
        root.replyToSender = ""
        root.replyToPreview = ""
    }
}
