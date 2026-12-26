import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Adaptive Liquid Glass / matte sidebar: rounded controlRadius buttons, Light/Dark theme aware,
// inline folder creation, swap side button, AvatarBadge frames, StatusBadge.
Item {
    id: root
    property bool creatingFolder: false
    signal chatActivated(var chatId)
    signal menuRequested()
    signal profileRequested(var userId)
    signal settingsRequested()

    Item {
        anchors.fill: parent

        GlassPanel {
            anchors.fill: parent
            radius: Math.min(28, theme.panelRadius)
            baseColor: theme.panelColor
            glassOpacity: theme.panelOpacity
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Header: aligned monochrome buttons matching theme.controlRadius
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                spacing: 2

                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28
                    radius: Math.min(14, theme.controlRadius)
                    color: menuH.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.09) : "transparent"
                    scale: menuH.pressed ? 0.94 : 1.0
                    Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                    Icon { anchors.centerIn: parent; name: "menu"; size: 16; color: theme.textPrimary }
                    MouseArea {
                        id: menuH; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.menuRequested()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    text: theme.appTitle
                    color: theme.textPrimary
                    font.family: theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28
                    radius: Math.min(14, theme.controlRadius)
                    color: swapH.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.09) : "transparent"
                    scale: swapH.pressed ? 0.94 : 1.0
                    Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                    Icon { anchors.centerIn: parent; name: "swap"; size: 14; color: theme.textSecondary }
                    MouseArea {
                        id: swapH; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            theme.sidebarSide = theme.sidebarSide === "right" ? "left" : "right"
                            theme.save()
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28
                    radius: Math.min(14, theme.controlRadius)
                    color: revTog.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.09) : "transparent"
                    scale: revTog.pressed ? 0.94 : 1.0
                    Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                    Icon { anchors.centerIn: parent; name: "revolver"; size: 14; color: theme.textSecondary }
                    MouseArea {
                        id: revTog; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { theme.layoutMode = "revolver"; theme.save() }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28
                    radius: Math.min(14, theme.controlRadius)
                    color: setTog.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.09) : "transparent"
                    scale: setTog.pressed ? 0.94 : 1.0
                    Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                    Icon { anchors.centerIn: parent; name: "settings"; size: 14; color: theme.textSecondary }
                    MouseArea {
                        id: setTog; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.settingsRequested()
                    }
                }
            }

            // Search input matching theme.controlRadius with own avatar inside right edge
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: Math.min(18, theme.controlRadius)
                color: theme.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(0.05, 0.05, 0.06, 0.36)
                border.color: searchInput.activeFocus
                    ? theme.colorWithAlpha(theme.uiBorder, 0.24)
                    : theme.colorWithAlpha(theme.uiBorder, 0.10)
                border.width: 1
                Behavior on border.color { enabled: theme.animationsEnabled; ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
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
                            text: "Поиск чатов"
                            color: theme.colorWithAlpha(theme.textPrimary, 0.45)
                            font: searchInput.font
                        }
                    }

                    AvatarBadge {
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        Layout.alignment: Qt.AlignVCenter
                        size: 22
                        avatarPath: tg.me.avatar_path || ""
                        avatarColor: tg.me.avatar_color || "#3a3f4b"
                        initials: tg.me.initials || "ME"
                        framePreset: theme.myAvatarFramePreset
                        frameUrl: theme.myAvatarFrameUrl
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

            // Folder tabs with quiet hairline underline indicator + "+" create folder button
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 32

                RowLayout {
                    anchors.fill: parent
                    spacing: 4

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        orientation: ListView.Horizontal
                        spacing: 14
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
                                color: activeTab ? theme.textPrimary : theme.colorWithAlpha(theme.textPrimary, 0.54)
                                font.family: theme.fontFamily
                                font.pixelSize: 13
                                font.weight: activeTab ? Font.Medium : Font.Normal
                                Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: activeTab ? 1.5 : 0
                                radius: 1
                                color: theme.textPrimary
                                Behavior on height { enabled: theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: chatModel.activeFolderId = modelData.id
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: Math.min(13, theme.controlRadius)
                        color: addFolderM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent"
                        Icon {
                            anchors.centerIn: parent
                            name: root.creatingFolder ? "close" : "plus"
                            size: 14
                            color: theme.textSecondary
                        }
                        MouseArea {
                            id: addFolderM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.creatingFolder = !root.creatingFolder
                                if (root.creatingFolder) {
                                    newFolderInput.text = ""
                                    Qt.callLater(() => newFolderInput.forceActiveFocus())
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: theme.colorWithAlpha(theme.uiBorder, 0.09)
                }
            }

            // Inline new folder creator
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.creatingFolder ? 34 : 0
                visible: Layout.preferredHeight > 1
                opacity: root.creatingFolder ? 1.0 : 0.0
                radius: Math.min(17, theme.controlRadius)
                color: theme.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(0.05, 0.05, 0.06, 0.56)
                border.color: theme.colorWithAlpha(theme.uiBorder, 0.14)
                border.width: 1
                clip: true
                Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 5
                    spacing: 6

                    TextInput {
                        id: newFolderInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: theme.textPrimary
                        font.family: theme.fontFamily
                        font.pixelSize: 12
                        clip: true
                        Keys.onReturnPressed: submitFolder()
                        Keys.onEscapePressed: root.creatingFolder = false
                        Text {
                            visible: newFolderInput.text.length === 0
                            text: "Название папки"
                            color: theme.colorWithAlpha(theme.textPrimary, 0.44)
                            font: newFolderInput.font
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 24; Layout.preferredHeight: 24
                        radius: Math.min(12, theme.controlRadius)
                        color: theme.uiAccentBtnBg
                        Icon { anchors.centerIn: parent; name: "check"; size: 13; color: theme.uiAccentBtnFg }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: submitFolder()
                        }
                    }
                }
            }

            // Virtualized Chat List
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
                    required property string statusImageUrl
                    required property string avatarFramePreset
                    required property string avatarFrameUrl
                    required property string avatarPath
                    required property string avatarColor
                    required property string initials

                    readonly property bool selected: tg.activeChatId === chatId
                    width: listView.width
                    height: 58

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.min(18, Math.max(8, theme.controlRadius * 0.72))
                        color: selected
                            ? theme.colorWithAlpha(theme.uiBorder, theme.isLight ? 0.11 : 0.13)
                            : (rowMouse.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.06) : "transparent")
                        border.color: selected ? theme.colorWithAlpha(theme.uiBorder, 0.12) : "transparent"
                        border.width: 1
                        Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }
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
                            framePreset: rowItem.avatarFramePreset || "none"
                            frameUrl: rowItem.avatarFrameUrl || ""
                            isModUser: rowItem.isModUser
                            ringStyle: "none"
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 18
                                spacing: 6
                                Item {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.preferredHeight: 18
                                    clip: true
                                    Row {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4
                                        Text {
                                            text: rowItem.title
                                            color: theme.textPrimary
                                            font.family: theme.fontFamily
                                            font.pixelSize: 13
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                            width: Math.min(implicitWidth, Math.max(0, parent.width - (stBadge.active ? stBadge.width + 4 : 0) - (rowItem.verified ? 17 : 0)))
                                        }
                                        StatusBadge {
                                            id: stBadge
                                            anchors.verticalCenter: parent.verticalCenter
                                            statusEmoji: rowItem.statusEmoji
                                            statusImageUrl: rowItem.statusImageUrl
                                            size: 14
                                        }
                                        Icon {
                                            visible: rowItem.verified
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: "verified"
                                            size: 13
                                            color: theme.textSecondary
                                        }
                                    }
                                }
                                Text {
                                    Layout.fillWidth: false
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

    function submitFolder() {
        var n = newFolderInput.text.trim()
        if (n.length === 0) return
        chatModel.createCustomFolder(n)
        newFolderInput.text = ""
        root.creatingFolder = false
        tg.showToast("Папка «" + n + "» создана")
    }
}
