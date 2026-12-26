import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Effects
import QtQuick.Layouts

Item {
    id: root
    property int replyToId: 0
    property string replyToSender: ""
    property string replyToPreview: ""
    property int editMsgId: 0
    property string editOriginalText: ""
    property bool searchOpen: false
    property string chatSearchQuery: ""
    property bool emojiOpen: false
    property var msgReactions: ({})
    property int reactionRev: 0

    signal profileRequested(var userId)
    signal settingsRequested()

    readonly property var chat: tg.activeChat
    readonly property bool isRevolver: theme.layoutMode === "revolver"
    readonly property bool peerHasModProfile: Boolean(chat && chat.chatId && syncClient.hasProfile(chat.chatId))

    function getReactionsFor(mid) {
        var _ = root.reactionRev
        var k = String(tg.activeChatId) + ":" + String(mid)
        return root.msgReactions[k] || []
    }

    function toggleReaction(mid, emoji) {
        var k = String(tg.activeChatId) + ":" + String(mid)
        var nextMap = {}
        for (var p in root.msgReactions) nextMap[p] = root.msgReactions[p]
        var list = nextMap[k] ? nextMap[k].slice() : []
        var found = -1
        for (var i = 0; i < list.length; ++i) {
            if (list[i].emoji === emoji) { found = i; break }
        }
        if (found >= 0) {
            var item = { emoji: list[found].emoji, count: list[found].count, mine: list[found].mine }
            if (item.mine) {
                item.count -= 1
                item.mine = false
                if (item.count <= 0) list.splice(found, 1)
                else list[found] = item
            } else {
                item.count += 1
                item.mine = true
                list[found] = item
            }
        } else {
            list.push({ emoji: emoji, count: 1, mine: true })
        }
        nextMap[k] = list
        root.msgReactions = nextMap
        root.reactionRev++
    }

    function toggleSearch() {
        root.searchOpen = !root.searchOpen
        if (root.searchOpen) {
            Qt.callLater(() => inChatSearchInput.forceActiveFocus())
        } else {
            root.chatSearchQuery = ""
            inChatSearchInput.text = ""
        }
    }

    Connections {
        target: tg
        function onActiveChatIdChanged() {
            root.replyToId = 0
            root.replyToSender = ""
            root.replyToPreview = ""
            root.editMsgId = 0
            root.editOriginalText = ""
            root.emojiOpen = false
            if (theme.animationsEnabled) {
                chatSwitchAnim.restart()
            }
        }
    }

    FileDialog {
        id: attachDialog
        title: "Прикрепить файл"
        nameFilters: ["Все файлы (*)", "Изображения (*.png *.jpg *.jpeg *.webp *.gif)", "Видео (*.mp4 *.webm *.mkv)"]
        onAccepted: tg.sendAttachment(selectedFile.toString())
    }

    Item {
        id: chatShell
        anchors.fill: parent

        Rectangle {
            id: shellMask
            anchors.fill: parent
            radius: root.isRevolver ? theme.chatContainerRadius : Math.min(24, theme.panelRadius)
            visible: false
            layer.enabled: root.isRevolver || (theme.chatBackdropUrl.length > 0 && theme.chatBackdropOpacity > 0.01)
        }

        Rectangle {
            anchors.fill: parent
            radius: root.isRevolver ? theme.chatContainerRadius : Math.min(24, theme.panelRadius)
            visible: root.isRevolver || theme.chatBackdropOpacity > 0.01
            color: theme.colorWithAlpha(theme.panelColor, root.isRevolver ? (theme.isLight ? 0.20 : 0.24) : 0.06)
            border.color: root.isRevolver ? theme.colorWithAlpha(theme.uiBorder, theme.isLight ? 0.24 : 0.16) : "transparent"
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

        // Quiet empty state
        Column {
            anchors.centerIn: parent
            spacing: 8
            visible: tg.activeChatId === 0
            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "revolver"; size: 28; color: theme.textSecondary; opacity: 0.65 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Выбери чат"; color: theme.textPrimary; font.family: theme.fontFamily; font.pixelSize: 14; opacity: 0.72 }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.isRevolver ? 14 : 4
            spacing: 8
            visible: tg.activeChatId !== 0

            // Top bar (52px, concentric radius with inner circular/pill buttons!)
            Item {
                id: topBarWrap
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 52

                GlassPanel {
                    id: topBar
                    anchors.fill: parent
                    radius: Math.min(height / 2, theme.panelRadius)
                    baseColor: theme.panelColor
                    glassTrack: root.x
                    glassOpacity: Math.max(0.28, theme.panelOpacity + (root.isRevolver ? 0.06 : 0.04))
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    AvatarBadge {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        size: 32
                        avatarPath: root.chat.avatarPath || ""
                        avatarColor: root.chat.avatarColor || "#3a3f4b"
                        initials: root.chat.initials || "?"
                        framePreset: root.chat.avatarFramePreset || "none"
                        frameUrl: root.chat.avatarFrameUrl || ""
                        isModUser: root.peerHasModProfile
                        ringStyle: "none"
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.profileRequested(root.chat.chatId) }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 64
                        Layout.preferredHeight: 36
                        clip: true
                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Row {
                                width: parent.width
                                spacing: 4
                                Text {
                                    text: root.chat.title || "Чат"
                                    color: theme.textPrimary
                                    font.family: theme.fontFamily
                                    font.pixelSize: 14
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, Math.max(0, parent.width - (hdrStatus.active ? hdrStatus.width + 4 : 0)))
                                }
                                StatusBadge {
                                    id: hdrStatus
                                    anchors.verticalCenter: parent.verticalCenter
                                    statusEmoji: root.chat.statusEmoji || ""
                                    statusImageUrl: root.chat.statusImageUrl || ""
                                    size: 14
                                }
                            }
                            Text {
                                width: parent.width
                                text: root.peerHasModProfile ? "тема синхронизирована" : "в сети"
                                color: theme.colorWithAlpha(theme.textPrimary, 0.58)
                                font.family: theme.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.profileRequested(root.chat.chatId) }
                    }

                    Row {
                        Layout.fillWidth: false
                        spacing: 3

                        // Rounded capsule/controlRadius button to preview friend's chat theme
                        Rectangle {
                            visible: root.peerHasModProfile || theme.previewingFriendTheme
                            width: topBarWrap.width > 540 ? (themeBtnRow.implicitWidth + 18) : 28
                            height: 28
                            radius: Math.min(height / 2, theme.controlRadius)
                            color: theme.previewingFriendTheme
                                ? theme.uiAccentBtnBg
                                : theme.colorWithAlpha(theme.uiBorder, theme.isLight ? 0.08 : 0.11)
                            border.color: theme.colorWithAlpha(theme.uiBorder, 0.14)
                            border.width: 1
                            scale: fThemeM.pressed ? 0.94 : 1.0
                            Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Row {
                                id: themeBtnRow
                                anchors.centerIn: parent
                                spacing: 5
                                Icon {
                                    name: theme.previewingFriendTheme ? "rotate" : "swatch"
                                    size: 13
                                    color: theme.previewingFriendTheme ? theme.uiAccentBtnFg : theme.textPrimary
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    visible: topBarWrap.width > 540
                                    text: theme.previewingFriendTheme ? "Моя тема" : "Его тема"
                                    color: theme.previewingFriendTheme ? theme.uiAccentBtnFg : theme.textPrimary
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea {
                                id: fThemeM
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

                        // 1-click Dark / Light theme toggle
                        Rectangle {
                            width: 28; height: 28
                            radius: Math.min(height / 2, theme.controlRadius)
                            color: sunM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.11) : "transparent"
                            scale: sunM.pressed ? 0.92 : 1.0
                            Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            Icon { anchors.centerIn: parent; name: theme.isLight ? "moon" : "sun"; size: 14; color: theme.textSecondary }
                            MouseArea {
                                id: sunM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    theme.toggleColorScheme()
                                    tg.showToast(theme.isLight ? "Светлая тема" : "Тёмная тема")
                                }
                            }
                        }

                        // In-chat search toggle
                        Rectangle {
                            width: 28; height: 28
                            radius: Math.min(height / 2, theme.controlRadius)
                            color: root.searchOpen
                                ? theme.colorWithAlpha(theme.uiBorder, 0.16)
                                : (srchH.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent")
                            scale: srchH.pressed ? 0.92 : 1.0
                            Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            Icon { anchors.centerIn: parent; name: "search"; size: 14; color: root.searchOpen ? theme.textPrimary : theme.textSecondary }
                            MouseArea {
                                id: srchH; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleSearch()
                            }
                        }

                        Rectangle {
                            width: 28; height: 28
                            radius: Math.min(height / 2, theme.controlRadius)
                            color: modeH.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent"
                            scale: modeH.pressed ? 0.92 : 1.0
                            Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            Icon { anchors.centerIn: parent; name: root.isRevolver ? "list" : "revolver"; size: 14; color: theme.textSecondary }
                            MouseArea {
                                id: modeH; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { theme.layoutMode = root.isRevolver ? "classic" : "revolver"; theme.save() }
                            }
                        }

                        Rectangle {
                            width: 28; height: 28
                            radius: Math.min(height / 2, theme.controlRadius)
                            color: gearH.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent"
                            scale: gearH.pressed ? 0.92 : 1.0
                            Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            Icon { anchors.centerIn: parent; name: "settings"; size: 14; color: theme.textSecondary }
                            MouseArea {
                                id: gearH; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.settingsRequested()
                            }
                        }
                    }
                }
            }

            // In-chat search bar (collapsible)
            Item {
                visible: root.searchOpen
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 34

                GlassPanel {
                    anchors.fill: parent
                    radius: Math.min(height / 2, theme.panelRadius)
                    baseColor: theme.panelColor
                    glassTrack: root.x
                    glassOpacity: Math.max(0.34, theme.panelOpacity + 0.08)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8
                    Icon { name: "search"; size: 14; color: theme.textSecondary }
                    TextInput {
                        id: inChatSearchInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: theme.textPrimary
                        font.family: theme.fontFamily
                        font.pixelSize: 13
                        clip: true
                        onTextEdited: root.chatSearchQuery = text
                        Keys.onEscapePressed: root.toggleSearch()
                        Text {
                            visible: inChatSearchInput.text.length === 0
                            text: "Поиск по переписке"
                            color: theme.colorWithAlpha(theme.textPrimary, 0.48)
                            font: inChatSearchInput.font
                        }
                    }
                    Icon {
                        name: "close"; size: 14; color: theme.textSecondary
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleSearch() }
                    }
                }
            }

            // Pinned bar
            Item {
                visible: messageModel.pinnedText.length > 0 && !root.searchOpen
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 36

                GlassPanel {
                    anchors.fill: parent
                    radius: Math.min(height / 2, theme.panelRadius)
                    baseColor: theme.panelColor
                    glassTrack: root.x
                    glassOpacity: Math.max(0.30, theme.panelOpacity)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 10
                    spacing: 10
                    Icon { name: "pin"; size: 14; color: theme.textSecondary }
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Закреплено"; color: theme.colorWithAlpha(theme.textPrimary, 0.92); font.family: theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium }
                        Text { width: parent.width; text: messageModel.pinnedText; color: theme.colorWithAlpha(theme.textPrimary, 0.62); font.family: theme.fontFamily; font.pixelSize: 11; elide: Text.ElideRight }
                    }
                    Rectangle {
                        Layout.preferredWidth: 24; Layout.preferredHeight: 24
                        radius: Math.min(12, theme.controlRadius)
                        color: unpinM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent"
                        Icon { anchors.centerIn: parent; name: "close"; size: 13; color: theme.textSecondary }
                        MouseArea { id: unpinM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: messageModel.dismissPinned() }
                    }
                }
            }

            // Virtualized messages with smooth transitions
            Item {
                id: msgArea
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ParallelAnimation {
                    id: chatSwitchAnim
                    NumberAnimation { target: msgList; property: "opacity"; from: 0.22; to: 1.0; duration: 190; easing.type: Easing.OutCubic }
                    NumberAnimation { target: msgShift; property: "y"; from: 10; to: 0; duration: 190; easing.type: Easing.OutCubic }
                }

                ListView {
                    id: msgList
                    anchors.fill: parent
                    clip: true
                    spacing: 4
                    cacheBuffer: 420
                    model: messageModel
                    transform: Translate { id: msgShift; y: 0 }
                    onCountChanged: Qt.callLater(() => msgList.positionViewAtEnd())
                    onHeightChanged: Qt.callLater(() => msgList.positionViewAtEnd())
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    add: Transition {
                        enabled: theme.animationsEnabled
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                            NumberAnimation { property: "scale"; from: 0.96; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
                        }
                    }
                    remove: Transition {
                        enabled: theme.animationsEnabled
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; to: 0.0; duration: 150; easing.type: Easing.OutCubic }
                            NumberAnimation { property: "scale"; to: 0.96; duration: 150; easing.type: Easing.OutCubic }
                        }
                    }
                    displaced: Transition {
                        enabled: theme.animationsEnabled
                        NumberAnimation { property: "y"; duration: 180; easing.type: Easing.OutCubic }
                    }

                    delegate: MessageBubble {
                        highlightQuery: root.chatSearchQuery
                        reactionList: root.getReactionsFor(msgId)
                        onReplyRequested: (id, sender, preview) => {
                            root.editMsgId = 0
                            root.editOriginalText = ""
                            root.replyToId = id
                            root.replyToSender = sender
                            root.replyToPreview = preview
                            composerInput.forceActiveFocus()
                        }
                        onEditRequested: (id, txt) => {
                            root.replyToId = 0
                            root.replyToSender = ""
                            root.replyToPreview = ""
                            root.editMsgId = id
                            root.editOriginalText = txt
                            composerInput.text = txt
                            composerInput.forceActiveFocus()
                            composerInput.cursorPosition = txt.length
                        }
                        onCopyRequested: (txt) => tg.copyText(txt)
                        onPinRequested: (id, preview) => tg.pinMessage(id, preview)
                        onDeleteRequested: (id) => tg.deleteMessage(id)
                        onReactionToggled: (id, emoji) => root.toggleReaction(id, emoji)
                    }
                }

                // Quiet Emoji picker popover anchored above composer right edge
                Item {
                    id: emojiPopover
                    visible: root.emojiOpen
                    opacity: root.emojiOpen ? 1.0 : 0.0
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 8
                    anchors.bottomMargin: 4
                    width: 244
                    height: 172
                    z: 30
                    Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    GlassPanel {
                        anchors.fill: parent
                        radius: Math.min(20, theme.panelRadius)
                        baseColor: theme.uiSurface
                        glassOpacity: 0.92
                    }

                    Grid {
                        anchors.centerIn: parent
                        columns: 6
                        spacing: 4
                        Repeater {
                            model: [
                                "😀","😂","🥹","😍","😎","🤔",
                                "😭","😡","🤯","🥺","😴","🤝",
                                "👍","👎","❤️","🔥","✨","💯",
                                "🎉","🙏","👀","💀","🤡","⚡",
                                "🌸","🌙","🎧","☕","🎵","🚀"
                            ]
                            Rectangle {
                                required property string modelData
                                width: 34; height: 28
                                radius: Math.min(14, theme.controlRadius)
                                color: emM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.12) : "transparent"
                                Text { anchors.centerIn: parent; text: modelData; font.pixelSize: 16 }
                                MouseArea {
                                    id: emM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var pos = composerInput.cursorPosition
                                        composerInput.insert(pos, modelData)
                                        composerInput.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Reply OR Edit bar
            Item {
                visible: root.replyToId > 0 || root.editMsgId > 0
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 34

                GlassPanel {
                    anchors.fill: parent
                    radius: Math.min(height / 2, theme.panelRadius)
                    baseColor: theme.panelColor
                    glassTrack: root.x
                    glassOpacity: Math.max(0.40, theme.panelOpacity + 0.08)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 10
                    spacing: 8
                    Icon { name: root.editMsgId > 0 ? "edit" : "reply"; size: 13; color: theme.accentColor }
                    Text {
                        Layout.fillWidth: true
                        text: root.editMsgId > 0
                            ? ("Редактирование: " + root.editOriginalText)
                            : ((root.replyToSender || "Ответ") + ": " + root.replyToPreview)
                        color: theme.textPrimary
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        Layout.preferredWidth: 24; Layout.preferredHeight: 24
                        radius: Math.min(12, theme.controlRadius)
                        color: cancelEM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent"
                        Icon { anchors.centerIn: parent; name: "close"; size: 13; color: theme.textSecondary }
                        MouseArea {
                            id: cancelEM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: cancelReplyOrEdit()
                        }
                    }
                }
            }

            // Composer bar (46px, concentric with circular/capsule buttons!)
            Item {
                Layout.fillWidth: true
                Layout.maximumWidth: 760
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 46

                GlassPanel {
                    anchors.fill: parent
                    radius: Math.min(height / 2, theme.panelRadius)
                    baseColor: theme.panelColor
                    glassTrack: root.x
                    glassOpacity: Math.max(0.32, theme.panelOpacity + 0.08)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    spacing: 6

                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32
                        radius: Math.min(height / 2, theme.controlRadius)
                        color: attM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent"
                        Icon { anchors.centerIn: parent; name: "paperclip"; size: 16; color: theme.textSecondary }
                        MouseArea {
                            id: attM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: attachDialog.open()
                        }
                    }

                    TextInput {
                        id: composerInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: theme.textPrimary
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
                        Keys.onEscapePressed: (ev) => {
                            if (root.emojiOpen) { root.emojiOpen = false; ev.accepted = true }
                            else if (root.editMsgId > 0 || root.replyToId > 0) { cancelReplyOrEdit(); ev.accepted = true }
                        }
                        Keys.onUpPressed: (ev) => {
                            if (composerInput.text.length === 0 && root.editMsgId === 0) {
                                var last = tg.lastOutgoingInfo()
                                if (last && last.id > 0) {
                                    root.editMsgId = last.id
                                    root.editOriginalText = last.text || ""
                                    composerInput.text = root.editOriginalText
                                    composerInput.cursorPosition = composerInput.text.length
                                    ev.accepted = true
                                }
                            }
                        }
                        Text {
                            visible: composerInput.text.length === 0
                            text: root.editMsgId > 0 ? "Изменить сообщение" : "Сообщение"
                            color: theme.colorWithAlpha(theme.textPrimary, 0.48)
                            font: composerInput.font
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32
                        radius: Math.min(height / 2, theme.controlRadius)
                        color: root.emojiOpen
                            ? theme.colorWithAlpha(theme.uiBorder, 0.14)
                            : (emBtnM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent")
                        Icon { anchors.centerIn: parent; name: "smile"; size: 17; color: theme.textSecondary }
                        MouseArea {
                            id: emBtnM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.emojiOpen = !root.emojiOpen
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32
                        radius: Math.min(height / 2, theme.controlRadius)
                        readonly property bool hasText: composerInput.text.trim().length > 0
                        color: hasText ? theme.uiAccentBtnBg : "transparent"
                        scale: sendM.pressed ? 0.90 : 1.0
                        Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        Icon {
                            anchors.centerIn: parent
                            name: root.editMsgId > 0 ? "check" : (composerInput.text.trim().length > 0 ? "send" : "mic")
                            size: 15
                            color: composerInput.text.trim().length > 0 ? theme.uiAccentBtnFg : theme.textSecondary
                        }
                        MouseArea {
                            id: sendM; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: sendCurrent()
                        }
                    }
                }
            }
        }
    }

    function cancelReplyOrEdit() {
        if (root.editMsgId > 0) composerInput.text = ""
        root.replyToId = 0
        root.replyToSender = ""
        root.replyToPreview = ""
        root.editMsgId = 0
        root.editOriginalText = ""
    }

    function sendCurrent() {
        var t = composerInput.text.trim()
        if (t.length === 0) return
        root.emojiOpen = false
        if (root.editMsgId > 0) {
            tg.editMessage(root.editMsgId, t)
            composerInput.text = ""
            root.editMsgId = 0
            root.editOriginalText = ""
            return
        }
        tg.sendMessage(t, root.replyToId)
        composerInput.text = ""
        root.replyToId = 0
        root.replyToSender = ""
        root.replyToPreview = ""
    }
}
