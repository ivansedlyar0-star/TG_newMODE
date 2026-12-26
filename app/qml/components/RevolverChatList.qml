import QtQuick
import QtQuick.Controls

// TRUE O(1) VIRTUALIZED 3D REVOLVER CHAT LIST:
// Regardless of whether Telegram has 10 or 50,000 chats, ONLY 7 GPU card items exist!
Item {
    id: root
    property real currentIndexFloat: 0.0
    property int selectedIndex: 0
    property int modelVersion: 0 // bumped on model resets/changes so fixed slots refresh cleanly
    signal chatActivated(var chatId)
    signal menuRequested()
    signal profileRequested(var userId)

    readonly property int itemCount: chatModel.count
    readonly property real slotStep: theme.revolverCardHeight + theme.revolverSpacing
    readonly property int centerSlot: Math.round(currentIndexFloat)

    Behavior on currentIndexFloat {
        enabled: theme.animationsEnabled
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    function stepBy(delta) {
        if (itemCount <= 0) return
        var next = Math.max(0, Math.min(itemCount - 1, Math.round(currentIndexFloat) + delta))
        currentIndexFloat = next
        selectedIndex = next
        var info = chatModel.getAt(next)
        if (info && info.chatId) root.chatActivated(info.chatId)
    }

    function snapTo(idx) {
        if (itemCount <= 0) return
        idx = Math.max(0, Math.min(itemCount - 1, idx))
        currentIndexFloat = idx
        selectedIndex = idx
        var info = chatModel.getAt(idx)
        if (info && info.chatId) root.chatActivated(info.chatId)
    }

    Connections {
        target: chatModel
        function onCountChanged() {
            root.modelVersion++
            if (root.itemCount > 0 && root.selectedIndex >= root.itemCount) {
                root.selectedIndex = root.itemCount - 1
                root.currentIndexFloat = root.selectedIndex
            }
        }
        function onModelReset() { root.modelVersion++ }
        function onDataChanged() { root.modelVersion++ }
    }

    // Top-left hamburger menu icon (matches Reference 1!)
    Rectangle {
        id: menuBtn
        x: 12; y: 12
        width: 44; height: 44
        radius: 15
        z: 50
        color: menuMouse.containsMouse ? theme.colorWithAlpha("#FFFFFF", 0.24) : theme.colorWithAlpha("#FFFFFF", 0.10)
        border.color: theme.colorWithAlpha("#FFFFFF", 0.28)
        border.width: 1

        Column {
            anchors.centerIn: parent
            spacing: 5
            Repeater {
                model: 3
                Rectangle {
                    width: 22; height: 3; radius: 1.5
                    color: "#FFFFFF"
                    opacity: 0.94
                }
            }
        }
        MouseArea {
            id: menuMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.menuRequested()
        }
    }

    // Subtle drag & wheel area covering barrel background
    MouseArea {
        anchors.fill: parent
        z: 0
        property real startY: 0
        property real startIndex: 0
        onPressed: (mouse) => {
            startY = mouse.y
            startIndex = root.currentIndexFloat
        }
        onPositionChanged: (mouse) => {
            if (!pressed || root.itemCount <= 0) return
            var dy = mouse.y - startY
            var next = startIndex - dy / root.slotStep
            root.currentIndexFloat = Math.max(-0.3, Math.min(root.itemCount - 0.7, next))
        }
        onReleased: root.snapTo(Math.round(root.currentIndexFloat))
        onWheel: (wheel) => root.stepBy(wheel.angleDelta.y > 0 ? -1 : 1)
    }

    // Drum stage cleanly framed below menu button and above search bar
    Item {
        id: drumStage
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: searchPill.top
        anchors.topMargin: 52
        anchors.bottomMargin: 10
        clip: true

        // Top & bottom faded decorative revolver stubs (exact Reference 1 motif!)
        GlassPanel {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: -Math.min(55, theme.revolverCurve * 0.72)
            y: -18
            width: Math.min(parent.width * 0.56, 220)
            height: 54
            radius: 27
            opacity: 0.36
            glassOpacity: theme.panelOpacity * 0.65
            specularAlpha: 0.10
            z: 1
        }
        GlassPanel {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: -Math.min(55, theme.revolverCurve * 0.72)
            y: parent.height - 36
            width: Math.min(parent.width * 0.56, 220)
            height: 54
            radius: 27
            opacity: 0.36
            glassOpacity: theme.panelOpacity * 0.65
            specularAlpha: 0.10
            z: 1
        }

        // Fixed O(1) pool of EXACTLY 7 slots: offsets -3, -2, -1, 0, +1, +2, +3
        Repeater {
            model: 7
            delegate: Item {
                id: cardWrapper
                required property int index
                readonly property int offset: index - 3
                readonly property int rowIdx: root.centerSlot + offset
                readonly property bool inRange: rowIdx >= 0 && rowIdx < root.itemCount
                readonly property var chat: (root.modelVersion >= 0 && inRange) ? chatModel.getAt(rowIdx) : ({})
                readonly property bool valid: inRange && Boolean(chat && chat.chatId)

                readonly property real dist: rowIdx - root.currentIndexFloat
                readonly property real absDist: Math.abs(dist)
                readonly property bool isCenter: absDist < 0.45

                visible: valid && absDist < 3.25
                z: Math.round(100 - absDist * 20)

                width: Math.min(drumStage.width - 30, 368)
                height: theme.revolverCardHeight

                // Smooth cylinder arc: center pops right/forward, edges tuck left & fade!
                x: (drumStage.width - width) * 0.5 + 14 - Math.min(2.4, dist * dist) * (theme.revolverCurve * 0.38)
                y: drumStage.height * 0.5 - height * 0.5 + dist * (root.slotStep - absDist * 8)
                scale: Math.max(0.58, 1.0 - absDist * theme.revolverScaleTaper)
                opacity: Math.max(0.0, 1.0 - Math.pow(absDist / 2.95, 1.75))

                transform: Rotation {
                    origin.x: cardWrapper.width * 0.5
                    origin.y: cardWrapper.height * 0.5
                    axis { x: 1; y: 0; z: 0 }
                    angle: Math.max(-36, Math.min(36, dist * theme.revolverTilt))
                }

                GlassPanel {
                    anchors.fill: parent
                    radius: Math.min(height / 2, theme.revolverRadius)
                    baseColor: isCenter ? Qt.lighter(theme.panelColor, 1.08) : theme.panelColor
                    glassOpacity: isCenter ? Math.min(0.92, theme.panelOpacity + 0.14) : theme.panelOpacity * 0.86
                    edgeWidth: isCenter ? Math.max(1.2, theme.panelBorderWidth) : theme.panelBorderWidth
                    specularAlpha: isCenter ? 0.24 : 0.12

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 22
                        spacing: 14

                        AvatarBadge {
                            anchors.verticalCenter: parent.verticalCenter
                            size: isCenter ? 68 : 58
                            avatarPath: cardWrapper.chat.avatarPath || ""
                            avatarColor: cardWrapper.chat.avatarColor || "#5E81AC"
                            initials: cardWrapper.chat.initials || "?"
                            isModUser: Boolean(cardWrapper.chat.isModUser)
                            ringStyle: cardWrapper.chat.isModUser ? "glow" : "none"
                            ringColor: theme.accentColor
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.profileRequested(cardWrapper.chat.chatId)
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - (isCenter ? 82 : 72) - 10
                            spacing: 4

                            Row {
                                width: parent.width
                                spacing: 5
                                Text {
                                    text: cardWrapper.chat.title || ""
                                    color: theme.textPrimary
                                    font.family: theme.fontFamily
                                    font.pixelSize: isCenter ? 17 : 15
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - 28)
                                }
                                Text {
                                    visible: Boolean(cardWrapper.chat.pinned) || ((cardWrapper.chat.statusEmoji || "").length > 0)
                                    text: (cardWrapper.chat.statusEmoji || "").length > 0 ? cardWrapper.chat.statusEmoji : "🔖"
                                    font.pixelSize: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 6
                                Text {
                                    property string msg: cardWrapper.chat.lastMessage || ""
                                    text: msg
                                    color: (msg.indexOf("http") === 0) ? "#1F3060" : theme.textSecondary
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    font.underline: msg.indexOf("http") === 0
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                    width: parent.width - ((cardWrapper.chat.readStatus || 0) > 0 ? 22 : 0) - ((cardWrapper.chat.unreadCount || 0) > 0 ? 26 : 0)
                                }
                                Text {
                                    visible: (cardWrapper.chat.readStatus || 0) > 0
                                    text: (cardWrapper.chat.readStatus || 0) === 2 ? "✓✓" : "✓"
                                    color: theme.textSecondary
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Rectangle {
                                    visible: (cardWrapper.chat.unreadCount || 0) > 0
                                    width: Math.max(20, rUnr.implicitWidth + 10)
                                    height: 20; radius: 10
                                    color: theme.accentColor
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text {
                                        id: rUnr
                                        anchors.centerIn: parent
                                        text: cardWrapper.chat.unreadCount || 0
                                        color: "#1B2238"
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onWheel: (wheel) => root.stepBy(wheel.angleDelta.y > 0 ? -1 : 1)
                        onClicked: root.snapTo(cardWrapper.rowIdx)
                    }
                }
            }
        }
    }

    // Search pill cleanly anchored at bottom-left
    GlassPanel {
        id: searchPill
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 12
        width: Math.min(parent.width - 24, 260)
        height: 38
        radius: 19
        z: 40
        baseColor: theme.panelColor
        glassOpacity: Math.max(0.32, theme.panelOpacity * 0.82)
        specularAlpha: 0.12

        Row {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "⌕"
                color: theme.textPrimary
                font.pixelSize: 16
                opacity: 0.85
            }
            TextInput {
                id: revSearchInput
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 44
                color: theme.textPrimary
                font.family: theme.fontFamily
                font.pixelSize: 13
                clip: true
                text: chatModel.searchQuery
                onTextEdited: {
                    chatModel.searchQuery = text
                    root.currentIndexFloat = 0
                }
                Text {
                    visible: revSearchInput.text.length === 0
                    text: "Поиск чатов..."
                    color: theme.colorWithAlpha(theme.textPrimary, 0.62)
                    font: revSearchInput.font
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: revSearchInput.text.length > 0
                text: "✕"
                color: theme.textPrimary
                font.pixelSize: 12
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        revSearchInput.text = ""
                        chatModel.searchQuery = ""
                    }
                }
            }
        }
    }

    // Subtle drum slot progress pills on far left
    Column {
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        visible: root.itemCount > 1
        Repeater {
            model: Math.min(root.itemCount, 7)
            Rectangle {
                property bool activeDot: index === Math.round((root.selectedIndex / Math.max(1, root.itemCount - 1)) * (Math.min(root.itemCount, 7) - 1))
                width: 4
                height: activeDot ? 18 : 6
                radius: 2
                color: activeDot ? "#FFFFFF" : theme.colorWithAlpha("#FFFFFF", 0.34)
                Behavior on height { NumberAnimation { duration: 160 } }
            }
        }
    }
}
