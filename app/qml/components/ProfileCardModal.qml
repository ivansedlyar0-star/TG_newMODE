import QtQuick
import QtQuick.Effects

// Floating profile card (Moment 2 from unslop direction):
// Full-bleed static/animated banner, custom non-blue body background, overlapping avatar,
// quiet matte track chip (disc icon) + custom badge chip, calm typography, zero bounce/glow.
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
    readonly property string ringStyle: isSelf ? theme.myAvatarRingStyle : (hasSynced && synced.avatar_ring_style ? synced.avatar_ring_style : "none")
    readonly property string ringColor: isSelf ? theme.myAvatarRingColor : (hasSynced && synced.avatar_ring_color ? synced.avatar_ring_color : "#ededed")
    readonly property string trackTitle: isSelf ? theme.myTrackTitle : (hasSynced ? (synced.track_title || "") : "")
    readonly property string badgeText: isSelf ? theme.myCustomBadgeText : (hasSynced ? (synced.custom_badge_text || "") : "")
    readonly property string badgeColor: isSelf ? theme.myCustomBadgeColor : (hasSynced && synced.custom_badge_color ? synced.custom_badge_color : "#2a2a2e")
    readonly property string bioText: isSelf ? theme.myBioText : (hasSynced && synced.bio_text ? synced.bio_text : (profileUser.bio || ""))
    readonly property string bioFont: isSelf ? theme.myBioFont : (hasSynced && synced.bio_font ? synced.bio_font : "Georgia")
    readonly property string bioColor: isSelf ? theme.myBioColor : (hasSynced && synced.bio_color ? synced.bio_color : "#ededed")

    anchors.fill: parent
    visible: root.open
    z: 200

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.04, 0.05, 0.56)
        MouseArea { anchors.fill: parent; onClicked: root.closed() }
    }

    Item {
        id: card
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: parent.width > 1050 ? -64 : 0
        width: Math.min(parent.width - 32, 360)
        height: Math.min(parent.height - 32, 464)
        opacity: root.open ? 1.0 : 0.0
        Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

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

            // User-customized profile body background (replaces Telegram blue!)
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
                height: Math.min(184, Math.round(card.height * 0.41))
                clip: true

                MediaLayer {
                    anchors.fill: parent
                    sourceUrl: root.bannerUrl
                    kind: root.bannerKind
                    shaderStyle: root.bannerUrl.length === 0 ? "aurora" : "none"
                    dimOpacity: 0.16
                    active: root.open
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 80
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.62) }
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
                    width: 32; height: 32; radius: 8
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

                AvatarBadge {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 24
                    size: Math.min(96, Math.max(76, bannerArea.height - 84))
                    avatarPath: root.profileUser.avatar_path || ""
                    avatarColor: root.profileUser.avatar_color || "#3a3f4b"
                    initials: root.profileUser.initials || "ИГ"
                    ringStyle: root.ringStyle
                    ringColor: root.ringColor
                    isModUser: root.isSelf || root.hasSynced
                    showModDot: false
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    spacing: 8
                    Text {
                        text: root.profileUser.display_name || "Пользователь"
                        color: root.nameColor
                        font.family: theme.fontFamily
                        font.pixelSize: 20
                        font.weight: Font.Medium
                    }
                    Text {
                        visible: root.statusEmoji.length > 0
                        text: root.statusEmoji
                        font.pixelSize: 18
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            Column {
                anchors.top: bannerArea.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 20
                anchors.topMargin: 16
                spacing: 12

                // Track chip + Custom badge chip (nested radius: 8px, matte neutral)
                Flow {
                    width: parent.width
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
                    width: parent.width
                    visible: root.bioText.length > 0
                    text: root.bioText
                    color: root.bioColor
                    font.family: root.bioFont
                    font.pixelSize: 14
                    lineHeight: 1.3
                    wrapMode: Text.Wrap
                }

                Column {
                    width: parent.width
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

                Item { width: 1; height: 8 }

                // Actions: off-white primary + hairline secondary (radius 8)
                Row {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        visible: !root.isSelf
                        width: (parent.width - (root.hasSynced && Boolean(root.synced.theme_json) ? 8 : 0)) / (root.hasSynced && Boolean(root.synced.theme_json) ? 2 : 1)
                        height: 36; radius: 8
                        color: "#ededed"
                        Text { anchors.centerIn: parent; text: "Написать"; color: "#141415"; font.family: theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.messageUser(root.uid); root.closed() } }
                    }

                    Rectangle {
                        visible: !root.isSelf && root.hasSynced && Boolean(root.synced.theme_json)
                        width: (parent.width - 8) / 2
                        height: 36; radius: 8
                        color: Qt.rgba(1, 1, 1, 0.10)
                        border.color: Qt.rgba(1, 1, 1, 0.14); border.width: 1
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
                        width: (parent.width - 8) / 2
                        height: 36; radius: 8
                        color: "#ededed"
                        Text { anchors.centerIn: parent; text: "Настроить"; color: "#141415"; font.family: theme.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.closed(); root.openSettings() } }
                    }

                    Rectangle {
                        visible: root.isSelf
                        width: (parent.width - 8) / 2
                        height: 36; radius: 8
                        color: Qt.rgba(1, 1, 1, 0.10)
                        border.color: Qt.rgba(1, 1, 1, 0.14); border.width: 1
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

        // Quiet 1px hairline outer border (no thick white rim)
        Rectangle {
            anchors.fill: parent
            radius: 16
            color: "transparent"
            border.color: Qt.rgba(1, 1, 1, 0.12)
            border.width: 1
        }
    }
}
