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
            radius: root.isRevolver ? theme.chatContainerRadius : theme.panelRadius
            visible: false
            layer.enabled: root.isRevolver || (theme.chatBackdropUrl.length > 0 && theme.chatBackdropOpacity > 0.01)
        }

        Rectangle {
            anchors.fill: parent
            radius: root.isRevolver ? theme.chatContainerRadius : theme.panelRadius
            visible: root.isRevolver || theme.chatBackdropOpacity > 0.01
            color: theme.colorWithAlpha(theme.panelColor, root.isRevolver ? 0.34 : 0.08)
            border.color: root.isRevolver ? theme.colorWithAlpha("#FFFFFF", 0.36) : "transparent"
            border.width: root.isRevolver ? 1.2 : 0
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

        // Empty state
        Column {
            anchors.centerIn: parent
            spacing: 10
            visible: tg.activeChatId === 0
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "✦"; color: theme.accentColor; font.pixelSize: 40; opacity: 0.72 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Выбери чат или покрути барабан"; color: theme.textPrimary; font.family: theme.fontFamily; font.pixelSize: 15; opacity: 0.85 }
        }

        // Responsive ColumnLayout so narrow & wide windows NEVER overlap!
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.isRevolver ? 14 : 6
            spacing: 8
            visible: tg.activeChatId !== 0

            // Floating rounded Top Bar
            GlassPanel {
                id: topBar
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 54
                radius: 27
                baseColor: root.isRevolver ? theme.panelColor : "#211C2E"
                glassOpacity: root.isRevolver ? Math.min(0.66, theme.panelOpacity + 0.08) : Math.max(0.46, theme.panelOpacity * 0.92)
                specularAlpha: 0.16

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 10
                    spacing: 8

                    AvatarBadge {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        size: 38
                        avatarPath: root.chat.avatarPath || ""
                        avatarColor: root.chat.avatarColor || "#5E81AC"
                        initials: root.chat.initials || "?"
                        isModUser: root.peerHasModProfile
                        ringStyle: root.peerHasModProfile ? "glow" : "none"
                        ringColor: theme.accentColor
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.profileRequested(root.chat.chatId)
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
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
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: root.peerHasModProfile ? "✦ кастом синхронизирован" : "в сети"
                                color: root.peerHasModProfile ? "#FFFFFF" : theme.colorWithAlpha(theme.textPrimary, 0.72)
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.profileRequested(root.chat.chatId)
                        }
                    }

                    // Compact theme pill (collapses cleanly to icon on narrow width)
                    Rectangle {
                        visible: root.peerHasModProfile || theme.previewingFriendTheme
                        Layout.preferredWidth: topBar.width > 420 ? (themeBtnText.implicitWidth + 18) : 32
                        Layout.preferredHeight: 30
                        radius: 15
                        color: theme.previewingFriendTheme ? theme.accentSecondary : theme.colorWithAlpha(theme.accentColor, 0.34)
                        Text {
                            id: themeBtnText
                            anchors.centerIn: parent
                            text: topBar.width > 420 ? (theme.previewingFriendTheme ? "↺ Моя тема" : "🎨 Его тема") : (theme.previewingFriendTheme ? "↺" : "🎨")
                            color: "#FFFFFF"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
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
                                        tg.showToast("Предпросмотр темы собеседника")
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                        color: modeH.containsMouse ? theme.colorWithAlpha("#FFFFFF", 0.16) : "transparent"
                        Text { anchors.centerIn: parent; text: root.isRevolver ? "☰" : "◎"; color: theme.textPrimary; font.pixelSize: 15 }
                        MouseArea {
                            id: modeH
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { theme.layoutMode = root.isRevolver ? "classic" : "revolver"; theme.save() }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                        color: gearH.containsMouse ? theme.colorWithAlpha("#FFFFFF", 0.16) : "transparent"
                        Text { anchors.centerIn: parent; text: "⚙"; color: theme.textPrimary; font.pixelSize: 16 }
                        MouseArea {
                            id: gearH
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.settingsRequested()
                        }
                    }
                }
            }

            // Floating Pinned Bar (Classic Sakura mode)
            GlassPanel {
                visible: messageModel.pinnedText.length > 0 && !root.isRevolver
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 42
                radius: 21
                baseColor: "#211C2E"
                glassOpacity: Math.max(0.42, theme.panelOpacity * 0.88)
                specularAlpha: 0.12

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 8
                    Text { text: "📌"; font.pixelSize: 13 }
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Закреплённое сообщение"; color: theme.textPrimary; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Text { width: parent.width; text: messageModel.pinnedText; color: theme.colorWithAlpha(theme.textPrimary, 0.78); font.family: theme.fontFamily; font.pixelSize: 11; elide: Text.ElideRight }
                    }
                    Text {
                        text: "✕"; color: theme.colorWithAlpha(theme.textPrimary, 0.72); font.pixelSize: 13
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: messageModel.dismissPinned() }
                    }
                }
            }

            // Virtualized message list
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
                Layout.preferredHeight: 34
                radius: 17
                glassOpacity: 0.55
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: "↩ " + (root.replyToSender || "Ответ") + ": " + root.replyToPreview
                        color: theme.textPrimary
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    Text {
                        text: "✕"; color: theme.textPrimary; font.pixelSize: 12
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.replyToId = 0; root.replyToSender = ""; root.replyToPreview = "" }
                        }
                    }
                }
            }

            // Floating pill Composer Bar using RowLayout so placeholder never clips!
            GlassPanel {
                id: composerBar
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 46
                radius: 23
                baseColor: root.isRevolver ? "#DDE2EA" : "#221E2E"
                glassOpacity: root.isRevolver ? 0.80 : Math.max(0.56, theme.panelOpacity * 0.96)
                specularAlpha: 0.16

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 6
                    spacing: 8

                    Text {
                        text: "📎"
                        color: root.isRevolver ? "#2B3245" : theme.textPrimary
                        font.pixelSize: 17
                        opacity: 0.85
                    }

                    TextInput {
                        id: composerInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: root.isRevolver ? "#1A2033" : theme.textPrimary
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
                            color: root.isRevolver ? "#525D75" : theme.colorWithAlpha(theme.textPrimary, 0.56)
                            font: composerInput.font
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }

                    Text {
                        text: "☺"
                        color: root.isRevolver ? "#4E576B" : theme.textPrimary
                        font.pixelSize: 19
                        opacity: 0.85
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: composerInput.text += " ✦" }
                    }

                    Rectangle {
                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17
                        color: composerInput.text.trim().length > 0
                            ? theme.accentColor
                            : (root.isRevolver ? "transparent" : "#FFFFFF")
                        Text {
                            anchors.centerIn: parent
                            text: composerInput.text.trim().length > 0 ? "➤" : "🎙"
                            color: composerInput.text.trim().length > 0
                                ? "#FFFFFF"
                                : (root.isRevolver ? "#4E576B" : "#221E2E")
                            font.pixelSize: 15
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
