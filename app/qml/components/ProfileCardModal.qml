import QtQuick
import QtQuick.Effects

// Hero feature from Reference 1 (bottom mockup: floating glassmorphic profile card!):
// - Custom static OR animated GIF/MP4/WebM profile banner
// - Overlapping circular avatar + animated ring
// - Top-right gear button -> opens Customization & Settings
// - Custom NON-BLUE profile body background (color, gradient, or image + opacity + blur!)
// - Display name + custom status emoji next to name
// - Music / now-playing pill ("deftones-sl.." with spinning vinyl icon!)
// - Custom badge / balance pill ("баланс:7.4 gram"!)
// - Styled bio text (custom font + color!)
// - Live cross-user custom sync: shows ANY other mod user's exact profile card + "Apply their chat theme" button!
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

    // Resolved visual properties (self reads ThemeEngine live; friend reads synced server profile!)
    readonly property string bannerRaw: isSelf ? theme.myBannerUrl : (hasSynced ? (synced.banner_url || "") : "")
    readonly property string bannerUrl: syncClient.resolveMediaUrl(bannerRaw)
    readonly property bool bannerAnim: isSelf ? theme.myBannerIsAnimated : Boolean(synced.banner_is_animated)
    readonly property string bannerKind: bannerUrl.length === 0 ? "shader" : (theme.detectMediaKind(bannerUrl))

    readonly property string bodyBgRaw: isSelf ? theme.myProfileBgUrl : (hasSynced ? (synced.profile_bg_url || "") : "")
    readonly property string bodyBgUrl: syncClient.resolveMediaUrl(bodyBgRaw)
    readonly property string bodyColor1: isSelf ? theme.myProfileBgColor : (hasSynced && synced.profile_bg_color ? synced.profile_bg_color : "#3D445C")
    readonly property string bodyColor2: isSelf ? theme.myProfileBgGradientEnd : (hasSynced && synced.profile_bg_gradient_end ? synced.profile_bg_gradient_end : "#262C3D")
    readonly property real bodyOpacity: isSelf ? theme.myProfileBgOpacity : (hasSynced && synced.profile_bg_opacity !== undefined ? synced.profile_bg_opacity : 0.78)
    readonly property string nameColor: isSelf ? theme.myNameColor : (hasSynced && synced.name_color ? synced.name_color : "#FFFFFF")
    readonly property string statusEmoji: isSelf ? theme.myStatusEmoji : (hasSynced ? (synced.status_emoji || "") : "")
    readonly property string ringStyle: isSelf ? theme.myAvatarRingStyle : (hasSynced && synced.avatar_ring_style ? synced.avatar_ring_style : "glow")
    readonly property string ringColor: isSelf ? theme.myAvatarRingColor : (hasSynced && synced.avatar_ring_color ? synced.avatar_ring_color : theme.accentColor)
    readonly property string trackTitle: isSelf ? theme.myTrackTitle : (hasSynced ? (synced.track_title || "") : "")
    readonly property string badgeText: isSelf ? theme.myCustomBadgeText : (hasSynced ? (synced.custom_badge_text || "") : "")
    readonly property string badgeColor: isSelf ? theme.myCustomBadgeColor : (hasSynced && synced.custom_badge_color ? synced.custom_badge_color : "#C2C6D1")
    readonly property string bioText: isSelf ? theme.myBioText : (hasSynced && synced.bio_text ? synced.bio_text : (profileUser.bio || ""))
    readonly property string bioFont: isSelf ? theme.myBioFont : (hasSynced && synced.bio_font ? synced.bio_font : "Georgia")
    readonly property string bioColor: isSelf ? theme.myBioColor : (hasSynced && synced.bio_color ? synced.bio_color : "#FFFFFF")

    anchors.fill: parent
    visible: root.open
    z: 200

    // Click outside backdrop to close
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.03, 0.04, 0.08, 0.42)
        MouseArea {
            anchors.fill: parent
            onClicked: root.closed()
        }
    }

    // Floating Profile Card (exact proportions & composition of Reference 1 bottom mockup!)
    Item {
        id: card
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: parent.width > 1050 ? -80 : 0
        width: Math.min(parent.width - 48, 368)
        height: 492

        scale: root.open ? 1.0 : 0.94
        Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

        MouseArea { anchors.fill: parent } // swallow clicks inside card

        Rectangle {
            id: cardMask
            anchors.fill: parent
            radius: 26
            visible: false
            layer.enabled: true
        }

        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: cardMask
            }

            // Custom profile card body background (NOT default Telegram blue!)
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: theme.colorWithAlpha(root.bodyColor1, root.bodyOpacity) }
                    GradientStop { position: 1.0; color: theme.colorWithAlpha(root.bodyColor2, Math.min(1.0, root.bodyOpacity + 0.08)) }
                }
            }

            // Optional custom background image inside profile body
            Image {
                anchors.fill: parent
                source: root.bodyBgUrl
                visible: root.bodyBgUrl.length > 0
                fillMode: Image.PreserveAspectCrop
                opacity: 0.55
                asynchronous: true
            }

            // TOP BANNER: Supports static JPG/PNG/WebP AND animated GIF/MP4/WebM!
            Item {
                id: bannerArea
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 196
                clip: true

                MediaLayer {
                    anchors.fill: parent
                    sourceUrl: root.bannerUrl
                    kind: root.bannerKind
                    shaderStyle: root.bannerUrl.length === 0 ? "aurora" : "none"
                    dimOpacity: 0.14
                    active: root.open
                }

                // Bottom scrim so display name pops crisply over any banner art
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 76
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.58) }
                    }
                }

                // Animated badge indicator when banner is GIF/MP4/WebM
                Rectangle {
                    visible: root.bannerAnim || root.bannerKind === "video" || root.bannerKind === "animated"
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 12
                    width: animTxt.implicitWidth + 14
                    height: 22; radius: 11
                    color: Qt.rgba(0, 0, 0, 0.48)
                    Text {
                        id: animTxt
                        anchors.centerIn: parent
                        text: "LIVE BANNER"
                        color: "#FFFFFF"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }

                // Top-right gear settings button (exact Reference 1 mockup!)
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    width: 34; height: 34; radius: 17
                    color: gearM.containsMouse ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.34)
                    Text {
                        anchors.centerIn: parent
                        text: root.isSelf ? "⚙" : "✕"
                        color: "#FFFFFF"
                        font.pixelSize: 17
                    }
                    MouseArea {
                        id: gearM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.isSelf) {
                                root.closed()
                                root.openSettings()
                            } else {
                                root.closed()
                            }
                        }
                    }
                }

                // Overlapping circular avatar inside banner lower-center
                AvatarBadge {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 22
                    size: 110
                    avatarPath: root.profileUser.avatar_path || ""
                    avatarColor: root.profileUser.avatar_color || "#5E81AC"
                    initials: root.profileUser.initials || "ИГ"
                    ringStyle: root.ringStyle
                    ringColor: root.ringColor
                    isModUser: root.isSelf || root.hasSynced
                    showModDot: false
                }

                // Display name + custom status emoji next to it (exact mockup placement!)
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    spacing: 8
                    Text {
                        text: root.profileUser.display_name || "Пользователь"
                        color: root.nameColor
                        font.family: theme.fontFamily
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.55)
                    }
                    Text {
                        visible: root.statusEmoji.length > 0
                        text: root.statusEmoji
                        font.pixelSize: 20
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Card Body below banner
            Column {
                anchors.top: bannerArea.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 16
                anchors.topMargin: 12
                spacing: 14

                // Pills Row: Now-Playing Track pill ("deftones-sl..") + Custom Balance/Badge pill ("баланс:7.4 gram")
                Flow {
                    width: parent.width
                    spacing: 10

                    // Music / Track Pill with spinning vinyl disc!
                    Rectangle {
                        visible: root.trackTitle.length > 0
                        height: 28
                        width: Math.min(parent.width * 0.54, trackRow.implicitWidth + 18)
                        radius: 14
                        color: theme.colorWithAlpha("#D8DDE6", 0.52)
                        border.color: theme.colorWithAlpha("#FFFFFF", 0.35)
                        border.width: 1

                        Row {
                            id: trackRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                width: 16; height: 16; radius: 8
                                color: "#1B1E28"
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 5; height: 5; radius: 2.5
                                    color: "#FFFFFF"
                                }
                                RotationAnimation on rotation {
                                    running: root.open && theme.animationsEnabled
                                    from: 0; to: 360; duration: 4000; loops: Animation.Infinite
                                }
                            }
                            Text {
                                text: root.trackTitle
                                color: "#FFFFFF"
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, 128)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    // Custom Badge / Balance Pill ("баланс:7.4 gram")
                    Rectangle {
                        visible: root.badgeText.length > 0
                        height: 28
                        width: Math.min(parent.width * 0.56, badgeTxt.implicitWidth + 22)
                        radius: 14
                        color: theme.colorWithAlpha(root.badgeColor, 0.55)
                        border.color: theme.colorWithAlpha("#FFFFFF", 0.30)
                        border.width: 1
                        Text {
                            id: badgeTxt
                            anchors.centerIn: parent
                            text: root.badgeText
                            color: "#FFFFFF"
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                    }
                }

                // Styled custom Bio (serif / mono / custom color!)
                Text {
                    width: parent.width
                    visible: root.bioText.length > 0
                    text: root.bioText
                    color: root.bioColor
                    font.family: root.bioFont
                    font.pixelSize: 15
                    wrapMode: Text.Wrap
                    lineHeight: 1.25
                }

                // Username & Mod sync status
                Column {
                    width: parent.width
                    spacing: 4
                    Text {
                        visible: (root.profileUser.username || "").length > 0
                        text: "@" + (root.profileUser.username || "")
                        color: theme.colorWithAlpha("#FFFFFF", 0.78)
                        font.family: "monospace"
                        font.pixelSize: 12
                    }
                    Text {
                        text: root.isSelf
                            ? (syncClient.connected ? "✦ Синхронизировано (видят все юзеры мода)" : "○ Локальный режим (подключи tg-sync-server)")
                            : (root.hasSynced ? "✦ Кастом получен с tg-sync-server" : "Стандартный профиль Telegram")
                        color: (root.isSelf && syncClient.connected) || root.hasSynced ? theme.accentSecondary : theme.colorWithAlpha("#FFFFFF", 0.58)
                        font.pixelSize: 12
                    }
                }

                Item { width: 1; height: 6 }

                // Action buttons row
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    Rectangle {
                        visible: !root.isSelf
                        width: 126; height: 38; radius: 19
                        color: theme.colorWithAlpha(theme.accentColor, 0.85)
                        Text {
                            anchors.centerIn: parent
                            text: "Написать"
                            color: "#141926"
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.messageUser(root.uid)
                                root.closed()
                            }
                        }
                    }

                    Rectangle {
                        visible: !root.isSelf && root.hasSynced && Boolean(root.synced.theme_json)
                        width: 162; height: 38; radius: 19
                        color: theme.colorWithAlpha("#FFFFFF", 0.22)
                        border.color: theme.colorWithAlpha("#FFFFFF", 0.40)
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "🎨 Применить тему"
                            color: "#FFFFFF"
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                theme.applyFriendThemeTemporary(root.synced.theme_json)
                                tg.showToast("Применена тема " + (root.profileUser.display_name || "юзера"))
                            }
                        }
                    }

                    Rectangle {
                        visible: root.isSelf
                        width: 176; height: 38; radius: 19
                        color: theme.colorWithAlpha(theme.accentColor, 0.82)
                        Text {
                            anchors.centerIn: parent
                            text: "✦ Настроить профиль"
                            color: "#141926"
                            font.family: theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.closed()
                                root.openSettings()
                            }
                        }
                    }

                    Rectangle {
                        visible: root.isSelf
                        width: 132; height: 38; radius: 19
                        color: theme.colorWithAlpha("#FFFFFF", 0.20)
                        border.color: theme.colorWithAlpha("#FFFFFF", 0.35)
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "↑ Опубликовать"
                            color: "#FFFFFF"
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var m = theme.myProfileCustomizationMap(tg.me.id || 0, tg.me.username || "", tg.me.display_name || "")
                                syncClient.pushMyProfile(tg.me.id || 0, m)
                            }
                        }
                    }
                }
            }
        }

        // Crisp hairline outer rim around floating profile card
        Rectangle {
            anchors.fill: parent
            radius: 26
            color: "transparent"
            border.color: theme.colorWithAlpha("#FFFFFF", 0.38)
            border.width: 1.2
        }
    }
}
