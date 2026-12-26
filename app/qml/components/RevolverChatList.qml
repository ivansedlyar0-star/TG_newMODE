import QtQuick
import QtQuick.Controls

// TRUE O(1) VIRTUALIZED 7-SLOT REVOLVER BARREL (Hero feature from Reference 1, stripped of slop):
// Matte translucent stadium capsules along a smooth cylinder arc, monochrome line icons,
// calm thin left-edge position ticks, zero neon glow or emoji chrome.
Item {
    id: root
    property real currentIndexFloat: 0.0
    property int selectedIndex: 0
    property int modelVersion: 0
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

    // Quiet top-left menu button (radius 10, monochrome line icon)
    Rectangle {
        x: 12; y: 12
        width: 40; height: 40
        radius: 10
        z: 50
        color: menuMouse.containsMouse ? theme.colorWithAlpha("#141415", 0.56) : theme.colorWithAlpha("#141415", 0.36)
        border.color: Qt.rgba(1, 1, 1, 0.14)
        border.width: 1
        Icon { anchors.centerIn: parent; name: "menu"; size: 18; color: "#ededed" }
        MouseArea {
            id: menuMouse
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: root.menuRequested()
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 0
        property real startY: 0
        property real startIndex: 0
        onPressed: (mouse) => { startY = mouse.y; startIndex = root.currentIndexFloat }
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
        anchors.top: parent.top
        anchors.bottom: searchBar.top
        anchors.topMargin: 56
        anchors.bottomMargin: 12
        clip: true

        // Top & bottom faded decorative stubs (Reference 1 motif)
        GlassPanel {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: -Math.min(52, theme.revolverCurve * 0.7)
            y: -20
            width: Math.min(parent.width * 0.54, 212)
            height: 52
            radius: 26
            opacity: 0.32
            glassOpacity: theme.panelOpacity * 0.65
            z: 1
        }
        GlassPanel {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: -Math.min(52, theme.revolverCurve * 0.7)
            y: parent.height - 32
            width: Math.min(parent.width * 0.54, 212)
            height: 52
            radius: 26
            opacity: 0.32
            glassOpacity: theme.panelOpacity * 0.65
            z: 1
        }

        // Fixed O(1) pool of 7 revolver cards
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

                width: Math.min(drumStage.width - 28, 360)
                height: theme.revolverCardHeight

                x: (drumStage.width - width) * 0.5 + 12 - Math.min(2.4, dist * dist) * (theme.revolverCurve * 0.36)
                y: drumStage.height * 0.5 - height * 0.5 + dist * (root.slotStep - absDist * 8)
                scale: Math.max(0.58, 1.0 - absDist * theme.revolverScaleTaper)
                opacity: Math.max(0.0, 1.0 - Math.pow(absDist / 2.95, 1.75))

                transform: Rotation {
                    origin.x: cardWrapper.width * 0.5
                    origin.y: cardWrapper.height * 0.5
                    axis { x: 1; y: 0; z: 0 }
                    angle: Math.max(-34, Math.min(34, dist * theme.revolverTilt))
                }

                GlassPanel {
                    anchors.fill: parent
                    radius: Math.min(height / 2, theme.revolverRadius)
                    baseColor: theme.panelColor
                    glassOpacity: isCenter ? Math.min(0.88, theme.panelOpacity + 0.14) : theme.panelOpacity * 0.84
                    edgeWidth: isCenter ? 1.0 : 0.8

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 20
                        spacing: 12

                        AvatarBadge {
                            anchors.verticalCenter: parent.verticalCenter
                            size: isCenter ? 64 : 56
                            avatarPath: cardWrapper.chat.avatarPath || ""
                            avatarColor: cardWrapper.chat.avatarColor || "#3a3f4b"
                            initials: cardWrapper.chat.initials || "?"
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
                            width: parent.width - (isCenter ? 76 : 68) - 12
                            spacing: 4

                            Row {
                                width: parent.width
                                spacing: 6
                                Text {
                                    text: cardWrapper.chat.title || ""
                                    color: theme.textPrimary
                                    font.family: theme.fontFamily
                                    font.pixelSize: isCenter ? 16 : 15
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - 24)
                                }
                                Icon {
                                    visible: Boolean(cardWrapper.chat.pinned)
                                    name: "bookmark"
                                    size: 13
                                    color: theme.colorWithAlpha(theme.textPrimary, 0.72)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Text {
                                    property string msg: cardWrapper.chat.lastMessage || ""
                                    text: msg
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
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onWheel: (wheel) => root.stepBy(wheel.angleDelta.y > 0 ? -1 : 1)
                        onClicked: root.snapTo(cardWrapper.rowIdx)
                    }
                }
            }
        }
    }

    // Quiet search input anchored bottom-left (radius 8)
    GlassPanel {
        id: searchBar
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 12
        width: Math.min(parent.width - 24, 240)
        height: 36
        radius: 8
        z: 40
        baseColor: theme.panelColor
        glassOpacity: Math.max(0.32, theme.panelOpacity * 0.85)

        Row {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 15; color: theme.textPrimary; opacity: 0.72 }
            TextInput {
                id: revSearchInput
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 42
                color: theme.textPrimary
                font.family: theme.fontFamily
                font.pixelSize: 13
                clip: true
                text: chatModel.searchQuery
                onTextEdited: { chatModel.searchQuery = text; root.currentIndexFloat = 0 }
                Text {
                    visible: revSearchInput.text.length === 0
                    text: "Поиск"
                    color: theme.colorWithAlpha(theme.textPrimary, 0.56)
                    font: revSearchInput.font
                }
            }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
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

    // Signature detail: thin vertical 3px drum slot ticks on far left edge
    Column {
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        visible: root.itemCount > 1
        Repeater {
            model: Math.min(root.itemCount, 7)
            Rectangle {
                property bool activeDot: index === Math.round((root.selectedIndex / Math.max(1, root.itemCount - 1)) * (Math.min(root.itemCount, 7) - 1))
                width: 3
                height: activeDot ? 16 : 4
                radius: 1.5
                color: activeDot ? "#ededed" : Qt.rgba(1, 1, 1, 0.28)
                Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
        }
    }
}
