import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

// Floating profile card: full-bleed static/animated banner, custom non-blue body background,
// overlapping avatar WITH Steam/Discord frames, custom image/emoji status badge,
// smooth open/close fade + scale + vertical rise animation.
Item {
    id: root
    property bool open: false
    property var profileUser: ({})
    signal closed()
    signal openSettings()
    signal messageUser(var userId)

    readonly property var uid: profileUser.id || 0
    readonly property bool isSelf: Boolean(profileUser.is_self) || (uid !== 0 && uid === tg.me.id)
    readonly property var synced: isSelf ? ({}) : syncClient.getCachedProfile(uid)
    readonly property bool hasSynced: !isSelf && syncClient.hasProfile(uid)

    readonly property string bannerRaw: isSelf ? theme.myBannerUrl : (hasSynced ? (synced.banner_url || "") : "")
    readonly property string bannerUrl: syncClient.resolveMediaUrl(bannerRaw)
    readonly property bool bannerAnim: isSelf ? theme.myBannerIsAnimated : Boolean(synced.banner_is_animated)
    readonly property string bannerKind: bannerUrl.length === 0 ? "shader" : (theme.detectMediaKind(bannerUrl))

    readonly property string bodyBgRaw: isSelf ? theme.myProfileBgUrl : (hasSynced ? (synced.profile_bg_url || "") : "")
    readonly property string bodyBgUrl: syncClient.resolveMediaUrl(bodyBgRaw)
    readonly property string bodyColor1: isSelf ? theme.myProfileBgColor : (hasSynced && synced.profile_bg_color ? synced.profile_bg_color : "#1c1c1f")
    readonly property string bodyColor2: isSelf ? theme.myProfileBgGradientEnd : (hasSynced && synced.profile_bg_gradient_end ? synced.profile_bg_gradient_end : "#141416")
    readonly property real bodyOpacity: isSelf ? theme.myProfileBgOpacity : (hasSynced && synced.profile_bg_opacity !== undefined ? synced.profile_bg_opacity : 0.90)
    readonly property string nameColor: isSelf ? theme.myNameColor : (hasSynced && synced.name_color ? synced.name_color : "#ededed")
    readonly property string statusEmoji: isSelf ? theme.myStatusEmoji : (hasSynced ? (synced.status_emoji || "") : "")
    readonly property string statusImageUrl: isSelf ? theme.myStatusImageUrl : (hasSynced ? (synced.status_image_url || "") : "")
    readonly property string framePreset: isSelf ? theme.myAvatarFramePreset : (hasSynced ? (synced.avatar_frame_preset || "none") : "none")
    readonly property string frameUrl: isSelf ? theme.myAvatarFrameUrl : (hasSynced ? (synced.avatar_frame_url || "") : "")
    readonly property string ringStyle: isSelf ? theme.myAvatarRingStyle : (hasSynced && synced.avatar_ring_style ? synced.avatar_ring_style : "none")
    readonly property string ringColor: isSelf ? theme.myAvatarRingColor : (hasSynced && synced.avatar_ring_color ? synced.avatar_ring_color : "#ededed")
    readonly property string trackTitle: isSelf ? theme.myTrackTitle : (hasSynced ? (synced.track_title || "") : "")
    readonly property string badgeText: isSelf ? theme.myCustomBadgeText : (hasSynced ? (synced.custom_badge_text || "") : "")
    readonly property string badgeColor: isSelf ? theme.myCustomBadgeColor : (hasSynced && synced.custom_badge_color ? synced.custom_badge_color : "#2a2a2e")
    readonly property string bioText: isSelf ? theme.myBioText : (hasSynced && synced.bio_text ? synced.bio_text : (profileUser.bio || ""))
    readonly property string bioFont: isSelf ? theme.myBioFont : (hasSynced && synced.bio_font ? synced.bio_font : "Georgia")
    readonly property string bioColor: isSelf ? theme.myBioColor : (hasSynced && synced.bio_color ? synced.bio_color : "#ededed")

    anchors.fill: parent
    visible: opacity > 0.005
    opacity: root.open ? 1.0 : 0.0
    z: 200
    Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.04, 0.05, 0.56)
        MouseArea { anchors.fill: parent; onClicked: root.closed() }
    }

    Item {
        id: card
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: parent.width > 1050 ? (theme.sidebarSide === "right" ? 64 : -64) : 0
        width: Math.min(parent.width - 32, 360)
        height: Math.min(parent.height - 32, 476)
        scale: root.open ? 1.0 : 0.965
        transform: Translate {
            y: root.open ? 0 : 12
            Behavior on y { enabled: theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }
        Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }

        Rectangle {
            id: cardMask
            anchors.fill: parent
            radius: 16
            visible: false
            layer.enabled: true
        }

        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: cardMask }

            // User-customized profile body background (replaces Telegram blue)
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: theme.colorWithAlpha(root.bodyColor1, root.bodyOpacity) }
                    GradientStop { position: 1.0; color: theme.colorWithAlpha(root.bodyColor2, Math.min(1.0, root.bodyOpacity + 0.06)) }
                }
            }

            Image {
                anchors.fill: parent
                source: root.bodyBgUrl
                visible: root.bodyBgUrl.length > 0
                fillMode: Image.PreserveAspectCrop
                opacity: 0.5
                asynchronous: true
            }

            // Full-bleed banner (static / GIF / MP4 / WebM)
            Item {
                id: bannerArea
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(188, Math.round(card.height * 0.40))
                clip: true

                MediaLayer {
                    anchors.fill: parent
                    sourceUrl: root.bannerUrl
                    kind: root.bannerKind
                    shaderStyle: root.bannerUrl.length === 0 ? "aurora" : "none"
                    dimOpacity: 0.16
                    active: root.visible
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 80
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.66) }
                    }
                }

                // Quiet mono indicator when banner is animated video/GIF
                Rectangle {
                    visible: root.bannerAnim || root.bannerKind === "video" || root.bannerKind === "animated"
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 12
                    width: animTxt.implicitWidth + 12
                    height: 20; radius: 4
                    color: Qt.rgba(0.06, 0.06, 0.07, 0.68)
                    Text {
                        id: animTxt
                        anchors.centerIn: parent
                        text: "Live"
                        color: "#ededed"
                        font.family: "monospace"
                        font.pixelSize: 10
                    }
                }

                // Top-right settings / close button
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    width: 32; height: 32; radius: Math.min(16, theme.controlRadius)
                    color: gearM.containsMouse ? Qt.rgba(0.08, 0.08, 0.09, 0.72) : Qt.rgba(0.08, 0.08, 0.09, 0.48)
                    border.color: Qt.rgba(1, 1, 1, 0.14); border.width: 1
                    Icon {
                        anchors.centerIn: parent
                        name: root.isSelf ? "settings" : "close"
                        size: 16
                        color: "#ededed"
                    }
                    MouseArea {
                        id: gearM
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.isSelf) { root.closed(); root.openSettings() }
                            else root.closed()
                        }
                    }
                }

                // Overlapping avatar with Steam / Discord frame drawn over it
                AvatarBadge {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.max(22, Math.round((bannerArea.height - 48 - size) * 0.5))
                    size: Math.min(90, Math.max(70, bannerArea.height - 92))
                    avatarPath: root.profileUser.avatar_path || ""
                    avatarColor: root.profileUser.avatar_color || "#3a3f4b"
                    initials: root.profileUser.initials || "ИГ"
                    framePreset: root.framePreset
                    frameUrl: root.frameUrl
                    ringStyle: root.ringStyle
                    ringColor: root.ringColor
                    isModUser: root.isSelf || root.hasSynced
                    showModDot: false
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10
                    spacing: 8
                    Text {
                        text: root.profileUser.display_name || "Пользователь"
                        color: root.nameColor
                        font.family: theme.fontFamily
                        font.pixelSize: 19
                        font.weight: Font.Medium
                    }
                    StatusBadge {
                        anchors.verticalCenter: parent.verticalCenter
                        statusEmoji: root.statusEmoji
                        statusImageUrl: root.statusImageUrl
                        size: 19
                    }
                }
            }

            ColumnLayout {
                anchors.top: bannerArea.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 18
                anchors.topMargin: 14
                spacing: 10

                // Track chip + Custom badge chip
                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        visible: root.trackTitle.length > 0
                        height: 28
                        width: Math.min(parent.width * 0.54, trackRow.implicitWidth + 16)
                        radius: 6
                        color: Qt.rgba(1, 1, 1, 0.12)
                        border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1

                        Row {
                            id: trackRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { name: "disc"; size: 14; color: "#ededed"; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: root.trackTitle
                                color: "#ededed"
                                font.family: "monospace"
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, 124)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    Rectangle {
                        visible: root.badgeText.length > 0
                        height: 28
                        width: Math.min(parent.width * 0.54, badgeTxt.implicitWidth + 16)
                        radius: 6
                        color: Qt.rgba(1, 1, 1, 0.10)
                        border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                        Text {
                            id: badgeTxt
                            anchors.centerIn: parent
                            text: root.badgeText
                            color: "#ededed"
                            font.family: "monospace"
                            font.pixelSize: 11
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.bioText.length > 0
                    text: root.bioText
                    color: root.bioColor
                    font.family: root.bioFont
                    font.pixelSize: 14
                    lineHeight: 1.28
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    maximumLineCount: 3
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        visible: (root.profileUser.username || "").length > 0
                        text: "@" + (root.profileUser.username || "")
                        color: Qt.rgba(0.93, 0.93, 0.93, 0.65)
                        font.family: "monospace"
                        font.pixelSize: 12
                    }
                    Row {
                        spacing: 6
                        Rectangle {
                            width: 6; height: 6; radius: 3
                            color: (root.isSelf && syncClient.connected) || root.hasSynced ? "#4cc38a" : "#78787f"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: root.isSelf
                                ? (syncClient.connected ? "Синхронизация активна" : "Локальный режим")
                                : (root.hasSynced ? "Профиль синхронизирован" : "Обычный профиль Telegram")
                            color: Qt.rgba(0.93, 0.93, 0.93, 0.58)
                            font.family: theme.fontFamily
                            font.pixelSize: 11
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                // Actions: off-white primary + hairline secondary (always docked inside card)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        visible: !root.isSelf
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: Math.min(18, theme.controlRadius)
                        color: "#ededed"
                        Text { anchors.centerIn: parent; text: "Написать"; color: "#141415"; font.family: theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.messageUser(root.uid); root.closed() } }
                    }

                    Rectangle {
                        visible: !root.isSelf && root.hasSynced && Boolean(root.synced.theme_json)
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: Math.min(18, theme.controlRadius)
                        color: Qt.rgba(1, 1, 1, 0.12)
                        border.color: Qt.rgba(1, 1, 1, 0.16); border.width: 1
                        Text { anchors.centerIn: parent; text: "Применить тему"; color: "#ededed"; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                theme.applyFriendThemeTemporary(root.synced.theme_json)
                                tg.showToast("Тема применена")
                            }
                        }
                    }

                    Rectangle {
                        visible: root.isSelf
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: Math.min(18, theme.controlRadius)
                        color: "#ededed"
                        Text { anchors.centerIn: parent; text: "Настроить"; color: "#141415"; font.family: theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.closed(); root.openSettings() } }
                    }

                    Rectangle {
                        visible: root.isSelf
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: Math.min(18, theme.controlRadius)
                        color: Qt.rgba(1, 1, 1, 0.12)
                        border.color: Qt.rgba(1, 1, 1, 0.16); border.width: 1
                        Row {
                            anchors.centerIn: parent; spacing: 6
                            Icon { name: "upload"; size: 14; color: "#ededed"; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "Опубликовать"; color: "#ededed"; font.family: theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var m = theme.myProfileCustomizationMap(tg.me.id || 0, tg.me.username || "", tg.me.display_name || "")
                                syncClient.pushMyProfile(tg.me.id || 0, m)
                            }
                        }
                    }
                }
            }
        }

        // Quiet 1px hairline outer border
        Rectangle {
            anchors.fill: parent
            radius: 16
            color: "transparent"
            border.color: Qt.rgba(1, 1, 1, 0.12)
            border.width: 1
        }
    }
}
