import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Quiet architectural sidebar (unslop 4px grid, 260px width, 8px control radius, monochrome line icons).
Item {
    id: root
    signal chatActivated(var chatId)
    signal menuRequested()
    signal profileRequested(var userId)
    signal settingsRequested()

    GlassPanel {
        anchors.fill: parent
        radius: Math.min(20, theme.panelRadius)
        baseColor: theme.panelColor
        glassOpacity: theme.panelOpacity

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            // Header: 36px row, aligned icons
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8
                    color: menuH.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                    Icon { anchors.centerIn: parent; name: "menu"; size: 17; color: theme.textPrimary }
                    MouseArea {
                        id: menuH; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.menuRequested()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: theme.appTitle
                    color: theme.textPrimary
                    font.family: theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Medium
                }

                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8
                    color: revTog.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                    Icon { anchors.centerIn: parent; name: "revolver"; size: 16; color: theme.textSecondary }
                    MouseArea {
                        id: revTog; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { theme.layoutMode = "revolver"; theme.save() }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8
                    color: setTog.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                    Icon { anchors.centerIn: parent; name: "settings"; size: 16; color: theme.textSecondary }
                    MouseArea {
                        id: setTog; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.settingsRequested()
                    }
                }
            }

            // Search input (36px, radius 8) with own avatar inside right edge
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: 8
                color: Qt.rgba(0.05, 0.05, 0.06, 0.42)
                border.color: Qt.rgba(1, 1, 1, 0.09)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 4
                    spacing: 8

                    Icon { name: "search"; size: 15; color: theme.textSecondary }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: theme.textPrimary
                        font.family: theme.fontFamily
                        font.pixelSize: 13
                        clip: true
                        text: chatModel.searchQuery
                        onTextEdited: {
                            chatModel.searchQuery = text
                            if (text.length >= 3) tg.searchRemote(text)
                        }
                        Text {
                            visible: searchInput.text.length === 0
                            text: "Поиск"
                            color: theme.colorWithAlpha(theme.textPrimary, 0.45)
                            font: searchInput.font
                        }
                    }

                    AvatarBadge {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        size: 26
                        avatarPath: tg.me.avatar_path || ""
                        avatarColor: tg.me.avatar_color || "#3a3f4b"
                        initials: tg.me.initials || "ME"
                        ringStyle: "none"
                        showModDot: false
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.profileRequested(tg.me.id || 0)
                        }
                    }
                }
            }

            // Folder tabs: quiet hairline underline indicator, no bloated pill tabs
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 32

                ListView {
                    anchors.fill: parent
                    orientation: ListView.Horizontal
                    spacing: 16
                    clip: true
                    model: chatModel.folders
                    delegate: Item {
                        required property var modelData
                        readonly property bool activeTab: chatModel.activeFolderId === modelData.id
                        width: tabText.implicitWidth + 4
                        height: 32

                        Text {
                            id: tabText
                            anchors.centerIn: parent
                            text: modelData.title
                            color: activeTab ? theme.textPrimary : theme.colorWithAlpha(theme.textPrimary, 0.56)
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: activeTab ? Font.Medium : Font.Normal
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: activeTab ? 1.5 : 0
                            color: theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: chatModel.activeFolderId = modelData.id
                        }
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.08)
                }
            }

            // Virtualized Chat List (uniform 56px rows, 4px spacing, radius 8 active surface step)
            ListView {
                id: listView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                cacheBuffer: 400
                model: chatModel
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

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
                    height: 56

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: selected
                            ? Qt.rgba(1, 1, 1, 0.12)
                            : (rowMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                        border.color: selected ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                        border.width: 1
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 10

                        AvatarBadge {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            size: 40
                            avatarPath: rowItem.avatarPath
                            avatarColor: rowItem.avatarColor
                            initials: rowItem.initials
                            isModUser: rowItem.isModUser
                            ringStyle: "none"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.title
                                    color: theme.textPrimary
                                    font.family: theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                                Icon {
                                    visible: rowItem.verified
                                    name: "verified"
                                    size: 13
                                    color: theme.textSecondary
                                }
                                Text {
                                    text: rowItem.timeText
                                    color: theme.colorWithAlpha(theme.textPrimary, 0.48)
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.lastMessage
                                    color: theme.colorWithAlpha(theme.textPrimary, 0.62)
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                                Icon {
                                    visible: rowItem.readStatus > 0
                                    name: rowItem.readStatus === 2 ? "check-double" : "check"
                                    size: 13
                                    color: theme.colorWithAlpha(theme.textPrimary, 0.56)
                                }
                                Text {
                                    visible: rowItem.unreadCount > 0
                                    text: String(rowItem.unreadCount)
                                    color: rowItem.muted ? theme.colorWithAlpha(theme.textPrimary, 0.48) : theme.textPrimary
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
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
    }
}
