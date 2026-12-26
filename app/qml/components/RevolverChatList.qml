import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// TRUE O(1) VIRTUALIZED 9-SLOT REVOLVER BARREL:
// - Search moved cleanly to the TOP bar alongside rounded menu/swap buttons (mirrors left/right)
// - Real chat cards fill the full ribbon height top-to-bottom with zero clipped stubs
// - Live Liquid Glass refraction tracking while spinning via glassTrack
Item {
    id: root
    property real currentIndexFloat: 0.0
    property int selectedIndex: 0
    property int modelVersion: 0
    property bool userMoved: false
    property bool readyAnimated: false
    signal chatActivated(var chatId)
    signal menuRequested()
    signal profileRequested(var userId)

    readonly property int itemCount: chatModel.count
    readonly property real effectiveCardH: Math.min(theme.revolverCardHeight, Math.max(70, Math.round(drumStage.height / 4.5)))
    readonly property real slotStep: Math.max(62, effectiveCardH + Math.min(theme.revolverSpacing * 0.65, 8))
    readonly property int centerSlot: Math.round(currentIndexFloat)
    readonly property bool isRightSide: theme.sidebarSide === "right"
    readonly property real curveSign: isRightSide ? -1.0 : 1.0
    readonly property real btnRadius: Math.min(18, theme.controlRadius)

    Behavior on currentIndexFloat {
        enabled: theme.animationsEnabled && root.readyAnimated
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    function initCenterIfNeeded() {
        if (root.itemCount <= 0 || root.userMoved) return
        var want = drumStage.height > 460 ? 2 : 1
        var initial = Math.min(want, Math.max(0, Math.floor((root.itemCount - 1) / 2)))
        root.currentIndexFloat = initial
        root.selectedIndex = initial
        Qt.callLater(() => { root.readyAnimated = true })
    }

    Component.onCompleted: {
        initCenterIfNeeded()
        if (root.itemCount === 0) root.readyAnimated = true
    }

    function stepBy(delta) {
        if (itemCount <= 0) return
        root.userMoved = true
        root.readyAnimated = true
        var next = Math.max(0, Math.min(itemCount - 1, Math.round(currentIndexFloat) + delta))
        currentIndexFloat = next
        selectedIndex = next
        var info = chatModel.getAt(next)
        if (info && info.chatId) root.chatActivated(info.chatId)
    }

    function snapTo(idx) {
        if (itemCount <= 0) return
        root.userMoved = true
        root.readyAnimated = true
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
            if (!root.userMoved && root.itemCount > 0) {
                root.initCenterIfNeeded()
            } else if (root.itemCount > 0 && root.selectedIndex >= root.itemCount) {
                root.selectedIndex = root.itemCount - 1
                root.currentIndexFloat = root.selectedIndex
            }
        }
        function onModelReset() { root.modelVersion++ }
        function onDataChanged() { root.modelVersion++ }
    }

    // TOP BAR: [menu] [swap] [      Поиск      ]  (mirrored when sidebarSide === "right")
    RowLayout {
        id: topRow
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 4
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        height: 36
        spacing: 6
        z: 60
        layoutDirection: root.isRightSide ? Qt.RightToLeft : Qt.LeftToRight

        Item {
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            scale: menuMouse.pressed ? 0.93 : 1.0
            Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            GlassPanel {
                anchors.fill: parent
                radius: root.btnRadius
                baseColor: theme.panelColor
                glassOpacity: menuMouse.containsMouse ? Math.min(0.86, theme.panelOpacity + 0.16) : Math.max(0.30, theme.panelOpacity * 0.90)
                showShadow: false
            }
            Icon { anchors.centerIn: parent; name: "menu"; size: 16; color: theme.textPrimary }
            MouseArea {
                id: menuMouse
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: root.menuRequested()
            }
        }

        Item {
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            scale: swapMouse.pressed ? 0.93 : 1.0
            Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            GlassPanel {
                anchors.fill: parent
                radius: root.btnRadius
                baseColor: theme.panelColor
                glassOpacity: swapMouse.containsMouse ? Math.min(0.86, theme.panelOpacity + 0.16) : Math.max(0.30, theme.panelOpacity * 0.90)
                showShadow: false
            }
            Icon { anchors.centerIn: parent; name: "swap"; size: 15; color: theme.textSecondary }
            MouseArea {
                id: swapMouse
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: {
                    theme.sidebarSide = root.isRightSide ? "left" : "right"
                    theme.save()
                }
            }
        }

        // Chat search pill moved to the TOP!
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            GlassPanel {
                id: searchBar
                anchors.fill: parent
                radius: root.btnRadius
                baseColor: theme.panelColor
                glassOpacity: revSearchInput.activeFocus ? Math.min(0.88, theme.panelOpacity + 0.18) : Math.max(0.32, theme.panelOpacity * 0.90)
                showShadow: false
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 8
                Icon { name: "search"; size: 15; color: theme.textSecondary }
                TextInput {
                    id: revSearchInput
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    color: theme.textPrimary
                    font.family: theme.fontFamily
                    font.pixelSize: 13
                    clip: true
                    text: chatModel.searchQuery
                    onTextEdited: {
                        chatModel.searchQuery = text
                        root.userMoved = true
                        root.currentIndexFloat = 0
                        root.selectedIndex = 0
                    }
                    Text {
                        visible: revSearchInput.text.length === 0
                        text: "Поиск чатов"
                        color: theme.colorWithAlpha(theme.textPrimary, 0.52)
                        font: revSearchInput.font
                        elide: Text.ElideRight
                        width: parent.width
                    }
                }
                Icon {
                    visible: revSearchInput.text.length > 0
                    name: "close"
                    size: 13
                    color: theme.textPrimary
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { revSearchInput.text = ""; chatModel.searchQuery = "" }
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 0
        property real startY: 0
        property real startIndex: 0
        onPressed: (mouse) => {
            root.userMoved = true
            root.readyAnimated = true
            startY = mouse.y
            startIndex = root.currentIndexFloat
        }
        onPositionChanged: (mouse) => {
            if (!pressed || root.itemCount <= 0) return
            root.currentIndexFloat = Math.max(-0.3, Math.min(root.itemCount - 0.7, startIndex - (mouse.y - startY) / root.slotStep))
        }
        onReleased: root.snapTo(Math.round(root.currentIndexFloat))
        onWheel: (wheel) => root.stepBy(wheel.angleDelta.y > 0 ? -1 : 1)
    }

    Item {
        id: drumStage
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: topRow.bottom
        anchors.bottom: parent.bottom
        anchors.topMargin: 8
        anchors.bottomMargin: 4
        clip: true
        onHeightChanged: {
            if (!root.userMoved && root.itemCount > 0) root.initCenterIfNeeded()
        }

        // Fixed O(1) pool of 9 real virtualized revolver cards (offsets -4..+4)
        Repeater {
            model: 9
            delegate: Item {
                id: cardWrapper
                required property int index
                readonly property int offset: index - 4
                readonly property int rowIdx: root.centerSlot + offset
                readonly property bool inRange: rowIdx >= 0 && rowIdx < root.itemCount
                readonly property var chat: (root.modelVersion >= 0 && inRange) ? chatModel.getAt(rowIdx) : ({})
                readonly property bool valid: inRange && Boolean(chat && chat.chatId)

                readonly property real dist: rowIdx - root.currentIndexFloat
                readonly property real absDist: Math.abs(dist)
                readonly property bool isCenter: absDist < 0.45
                readonly property real effectiveStep: root.slotStep * Math.max(0.76, 1.0 - absDist * 0.065)

                visible: valid && absDist < 4.35
                z: Math.round(100 - absDist * 18)

                width: Math.max(220, Math.min(drumStage.width - 28, 396))
                height: root.effectiveCardH

                x: (drumStage.width - width) * 0.5
                    + root.curveSign * (10 - Math.min(3.4, dist * dist * 0.82) * (theme.revolverCurve * 0.28))
                    + theme.revolverOffsetX
                y: drumStage.height * 0.46 - height * 0.5 + dist * effectiveStep
                scale: Math.max(0.62, 1.0 - absDist * Math.min(0.18, theme.revolverScaleTaper * 0.82)) * (cardMouse.pressed ? 0.985 : 1.0)
                opacity: Math.max(0.0, 1.0 - Math.pow(absDist / 3.95, 1.85))

                Behavior on scale {
                    enabled: theme.animationsEnabled
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }

                transform: Rotation {
                    origin.x: cardWrapper.width * 0.5
                    origin.y: cardWrapper.height * 0.5
                    axis { x: 1; y: 0; z: 0 }
                    angle: Math.max(-28, Math.min(28, dist * theme.revolverTilt * 0.82))
                }

                GlassPanel {
                    anchors.fill: parent
                    radius: Math.min(height / 2, theme.revolverRadius)
                    baseColor: theme.panelColor
                    glassTrack: root.currentIndexFloat + cardWrapper.x + cardWrapper.y
                    glassOpacity: isCenter
                        ? Math.min(0.88, theme.panelOpacity + 0.16)
                        : (cardMouse.containsMouse ? Math.min(0.80, theme.panelOpacity + 0.06) : Math.max(0.22, theme.panelOpacity * 0.82))
                    edgeWidth: isCenter ? 1.0 : 0.8
                    Behavior on glassOpacity {
                        enabled: theme.animationsEnabled
                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 20
                        spacing: 12

                        AvatarBadge {
                            id: revAvatar
                            anchors.verticalCenter: parent.verticalCenter
                            size: isCenter
                                ? Math.min(56, Math.max(40, Math.round(root.effectiveCardH * 0.62)))
                                : Math.min(48, Math.max(36, Math.round(root.effectiveCardH * 0.58)))
                            avatarPath: cardWrapper.chat.avatarPath || ""
                            avatarColor: cardWrapper.chat.avatarColor || "#3a3f4b"
                            initials: cardWrapper.chat.initials || "?"
                            framePreset: cardWrapper.chat.avatarFramePreset || "none"
                            frameUrl: cardWrapper.chat.avatarFrameUrl || ""
                            isModUser: Boolean(cardWrapper.chat.isModUser)
                            ringStyle: "none"
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.profileRequested(cardWrapper.chat.chatId)
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - revAvatar.width - 12
                            spacing: 4

                            Row {
                                width: parent.width
                                spacing: 5
                                Text {
                                    text: cardWrapper.chat.title || ""
                                    color: theme.textPrimary
                                    font.family: theme.fontFamily
                                    font.pixelSize: isCenter ? 16 : 15
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - 42)
                                }
                                StatusBadge {
                                    anchors.verticalCenter: parent.verticalCenter
                                    statusEmoji: cardWrapper.chat.statusEmoji || ""
                                    statusImageUrl: cardWrapper.chat.statusImageUrl || ""
                                    size: 16
                                }
                                Icon {
                                    visible: Boolean(cardWrapper.chat.pinned)
                                    name: "bookmark"
                                    size: 12
                                    color: theme.colorWithAlpha(theme.textPrimary, 0.72)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text {
                                    text: cardWrapper.chat.lastMessage || ""
                                    color: theme.textSecondary
                                    font.family: theme.fontFamily
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                    width: parent.width - ((cardWrapper.chat.readStatus || 0) > 0 ? 22 : 0) - ((cardWrapper.chat.unreadCount || 0) > 0 ? 24 : 0)
                                }
                                Icon {
                                    visible: (cardWrapper.chat.readStatus || 0) > 0
                                    name: (cardWrapper.chat.readStatus || 0) === 2 ? "check-double" : "check"
                                    size: 13
                                    color: theme.textSecondary
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    visible: (cardWrapper.chat.unreadCount || 0) > 0
                                    text: String(cardWrapper.chat.unreadCount || 0)
                                    color: theme.textPrimary
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onWheel: (wheel) => root.stepBy(wheel.angleDelta.y > 0 ? -1 : 1)
                        onClicked: root.snapTo(cardWrapper.rowIdx)
                    }
                }
            }
        }
    }

    // Signature thin vertical 3px drum slot ticks (mirrored for right sidebar)
    Column {
        anchors.left: root.isRightSide ? undefined : parent.left
        anchors.right: root.isRightSide ? parent.right : undefined
        anchors.leftMargin: 2
        anchors.rightMargin: 2
        anchors.verticalCenter: drumStage.verticalCenter
        spacing: 4
        visible: root.itemCount > 1
        Repeater {
            model: Math.min(root.itemCount, 9)
            Rectangle {
                property bool activeDot: index === Math.round((root.selectedIndex / Math.max(1, root.itemCount - 1)) * (Math.min(root.itemCount, 9) - 1))
                width: 3
                height: activeDot ? 16 : 4
                radius: 1.5
                color: activeDot ? theme.textPrimary : theme.colorWithAlpha(theme.textPrimary, 0.28)
                Behavior on height { enabled: theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
        }
    }
}
