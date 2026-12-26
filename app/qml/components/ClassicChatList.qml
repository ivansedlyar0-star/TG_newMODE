import QtQuick
import QtQuick.Controls

// Hero feature from Reference 2 (Sakura Glass Classic mockup):
// Floating rounded glass sidebar with header, pill search bar, folder tabs, and virtualized chat rows!
Item {
    id: root
    signal chatActivated(var chatId)
    signal menuRequested()
    signal profileRequested(var userId)
    signal settingsRequested()

    GlassPanel {
        id: sidebar
        anchors.fill: parent
        radius: theme.panelRadius
        baseColor: theme.panelColor
        glassOpacity: theme.panelOpacity
        specularAlpha: 0.16

        Column {
            anchors.fill: parent
            anchors.topMargin: 12
            anchors.bottomMargin: 8
            spacing: 10

            // Top bar: hamburger menu + "Telegram" title + quick layout toggle button
            Item {
                width: parent.width
                height: 36

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34; height: 34; radius: 17
                    color: menuH.containsMouse ? theme.colorWithAlpha("#FFFFFF", 0.14) : "transparent"
                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Repeater {
                            model: 3
                            Rectangle { width: 16; height: 2; radius: 1; color: theme.textPrimary }
                        }
                    }
                    MouseArea {
                        id: menuH
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.menuRequested()
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 56
                    anchors.verticalCenter: parent.verticalCenter
                    text: theme.appTitle
                    color: theme.textPrimary
                    font.family: theme.fontFamily
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }

                // 1-click Revolver mode switch badge
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34; height: 34; radius: 17
                    color: revTog.containsMouse ? theme.colorWithAlpha("#FFFFFF", 0.18) : theme.colorWithAlpha("#FFFFFF", 0.08)
                    Text {
                        anchors.centerIn: parent
                        text: "◎"
                        color: theme.accentColor
                        font.pixelSize: 16
                    }
                    MouseArea {
                        id: revTog
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            theme.layoutMode = "revolver"
                            theme.save()
                        }
                    }
                }
            }

            // Pill search bar with user avatar inside (exact Sakura layout!)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 20
                height: 38
                radius: 19
                color: theme.colorWithAlpha("#0D0F18", 0.36)
                border.color: theme.colorWithAlpha("#FFFFFF", 0.16)
                border.width: 1

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 4
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "⌕"
                        color: theme.colorWithAlpha(theme.textPrimary, 0.72)
                        font.pixelSize: 16
                    }
                    TextInput {
                        id: searchInput
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 70
                        color: theme.textPrimary
                        font.family: theme.fontFamily
                        font.pixelSize: 14
                        clip: true
                        text: chatModel.searchQuery
                        onTextEdited: {
                            chatModel.searchQuery = text
                            if (text.length >= 3) tg.searchRemote(text)
                        }
                        Text {
                            visible: searchInput.text.length === 0
                            text: "Поиск"
                            color: theme.colorWithAlpha(theme.textPrimary, 0.50)
                            font: searchInput.font
                        }
                    }
                    AvatarBadge {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 30
                        avatarPath: tg.me.avatar_path || ""
                        avatarColor: tg.me.avatar_color || "#5E81AC"
                        initials: tg.me.initials || "ME"
                        ringStyle: theme.myAvatarRingStyle
                        ringColor: theme.myAvatarRingColor
                        showModDot: false
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.profileRequested(tg.me.id || 0)
                        }
                    }
                }
            }

            // Folder Tabs ("Все", "WW", "Каналы", etc.)
            Item {
                width: parent.width
                height: 34

                ListView {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    orientation: ListView.Horizontal
                    spacing: 6
                    clip: true
                    model: chatModel.folders
                    delegate: Item {
                        required property var modelData
                        readonly property bool activeTab: chatModel.activeFolderId === modelData.id
                        width: Math.max(76, tabText.implicitWidth + 28)
                        height: 32

                        Rectangle {
                            anchors.fill: parent
                            radius: 16
                            color: activeTab ? theme.colorWithAlpha(theme.accentColor, 0.34) : "transparent"
                        }
                        Text {
                            id: tabText
                            anchors.centerIn: parent
                            text: modelData.title
                            color: activeTab ? theme.textPrimary : theme.colorWithAlpha(theme.textPrimary, 0.65)
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: activeTab ? Font.DemiBold : Font.Normal
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: activeTab ? parent.width * 0.56 : 0
                            height: 2.5; radius: 1.5
                            color: theme.accentColor
                            Behavior on width { NumberAnimation { duration: 160 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: chatModel.activeFolderId = modelData.id
                        }
                    }
                }
            }

            // Virtualized Chat List (handles 10,000+ chats smoothly!)
            ListView {
                id: listView
                width: parent.width
                height: parent.height - 134
                clip: true
                cacheBuffer: 400
                model: chatModel

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                }

                delegate: Item {
                    id: rowItem
                    required property var chatId
                    required property string title
                    required property string lastMessage
                    required property string timeText
                    required property int unreadCount
                    required property int readStatus
                    required property bool pinned
                    required property bool muted
                    required property bool verified
                    required property bool isModUser
                    required property string statusEmoji
                    required property string avatarPath
                    required property string avatarColor
                    required property string initials

                    readonly property bool selected: tg.activeChatId === chatId
                    width: listView.width
                    height: 64

                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: 16
                        color: selected
                            ? theme.colorWithAlpha(theme.accentColor, 0.34)
                            : (rowMouse.containsMouse ? theme.colorWithAlpha("#FFFFFF", 0.10) : "transparent")
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 11

                        AvatarBadge {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 46
                            avatarPath: rowItem.avatarPath
                            avatarColor: rowItem.avatarColor
                            initials: rowItem.initials
                            isModUser: rowItem.isModUser
                            ringStyle: rowItem.isModUser ? "solid" : "none"
                            ringColor: theme.accentSecondary
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 57
                            spacing: 4

                            Row {
                                width: parent.width
                                spacing: 4
                                Text {
                                    text: rowItem.title
                                    color: theme.textPrimary
                                    font.family: theme.fontFamily
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    width: parent.width - timeTxt.implicitWidth - (rowItem.verified ? 18 : 0) - (rowItem.statusEmoji.length > 0 ? 18 : 0) - 10
                                }
                                Text {
                                    visible: rowItem.verified
                                    text: "✓"
                                    color: theme.accentColor
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                                Text {
                                    visible: rowItem.statusEmoji.length > 0
                                    text: rowItem.statusEmoji
                                    font.pixelSize: 11
                                }
                                Text {
                                    id: timeTxt
                                    text: rowItem.timeText
                                    color: theme.colorWithAlpha(theme.textPrimary, 0.56)
                                    font.family: theme.fontFamily
                                    font.pixelSize: 11
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 6
                                Text {
                                    text: rowItem.lastMessage
                                    color: theme.colorWithAlpha(theme.textPrimary, 0.72)
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    width: parent.width - (rowItem.unreadCount > 0 ? 28 : 0) - (rowItem.readStatus > 0 ? 18 : 0)
                                }
                                Text {
                                    visible: rowItem.readStatus > 0
                                    text: rowItem.readStatus === 2 ? "✓✓" : "✓"
                                    color: theme.accentColor
                                    font.pixelSize: 11
                                }
                                Rectangle {
                                    visible: rowItem.unreadCount > 0
                                    width: Math.max(20, uTxt.implicitWidth + 10)
                                    height: 19; radius: 9.5
                                    color: rowItem.muted ? theme.colorWithAlpha("#FFFFFF", 0.30) : theme.accentColor
                                    Text {
                                        id: uTxt
                                        anchors.centerIn: parent
                                        text: rowItem.unreadCount
                                        color: "#FFFFFF"
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.chatActivated(rowItem.chatId)
                    }
                }
            }
        }

        // Floating circular settings/compose button at bottom-right (exact Sakura screenshot!)
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 14
            width: 48; height: 48; radius: 24
            color: fabMouse.containsMouse ? Qt.lighter(theme.accentColor, 1.12) : "#FFFFFF"
            Text {
                anchors.centerIn: parent
                text: "⚙"
                color: "#221E2E"
                font.pixelSize: 21
            }
            MouseArea {
                id: fabMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.settingsRequested()
            }
        }
    }
}
