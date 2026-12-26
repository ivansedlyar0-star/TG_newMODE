import QtQuick
import QtQuick.Controls
import QtQuick.Window
import "components"

ApplicationWindow {
    id: win
    visible: true
    width: 1260
    height: 780
    minimumWidth: 820
    minimumHeight: 560
    title: "RevolverTG — TG_newMODE"
    color: "#111420"

    property bool profileOpen: initialOpenProfile
    property var profileData: ({})
    property bool settingsOpen: initialOpenSettings

    Component.onCompleted: {
        if (profileOpen) {
            profileData = tg.me
        }
    }

    function openProfileFor(userId) {
        if (!userId || userId === tg.me.id) {
            profileData = tg.me
        } else {
            tg.openUserProfile(userId)
            var c = chatModel.getById(userId)
            profileData = {
                id: userId,
                display_name: c.title || "Пользователь",
                username: c.username || "",
                bio: "",
                is_self: false,
                avatar_path: c.avatarPath || "",
                avatar_color: c.avatarColor || "#5E81AC",
                initials: c.initials || "?"
            }
            syncClient.fetchProfile(userId)
        }
        profileOpen = true
    }

    Connections {
        target: tg
        function onViewedProfileChanged() {
            if (win.profileOpen && tg.viewedProfile && tg.viewedProfile.id) {
                win.profileData = tg.viewedProfile
            }
        }
    }

    Connections {
        target: syncClient
        function onSyncMessage(text, isError) {
            tg.showToast(text)
        }
    }

    // Keyboard shortcuts: Ctrl+, settings, Ctrl+R switch Revolver/Classic, Esc close modals
    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: (ev) => {
            if (ev.key === Qt.Key_Escape) {
                if (win.settingsOpen) win.settingsOpen = false
                else if (win.profileOpen) win.profileOpen = false
            } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_Comma) {
                win.settingsOpen = !win.settingsOpen
            } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_L) {
                theme.layoutMode = (theme.layoutMode === "revolver") ? "classic" : "revolver"
                theme.save()
                tg.showToast(theme.layoutMode === "revolver" ? "Режим: Револьвер" : "Режим: Классический")
            }
        }
    }

    // 1. GLOBAL WALLPAPER LAYER (static image / GIF / MP4 / WebM / procedural shader!)
    MediaLayer {
        anchors.fill: parent
        sourceUrl: theme.wallpaperUrl
        kind: theme.wallpaperKind
        shaderStyle: theme.shaderStyle
        dimOpacity: theme.wallpaperDim
        blurRadius: theme.wallpaperBlur
        active: win.visibility !== Window.Minimized
    }

    // 2. MAIN WORKSPACE: Revolver mode OR Classic Sakura glass mode!
    Item {
        anchors.fill: parent
        anchors.margins: theme.layoutMode === "revolver" ? 18 : 12
        visible: tg.authState === "ready"

        // Left Chat List — only instantiates active mode (Classic OR Revolver) to minimize RAM!
        Loader {
            id: leftPaneLoader
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: theme.layoutMode === "revolver"
                ? Math.min(440, Math.max(290, parent.width * 0.42))
                : Math.min(312, Math.max(246, parent.width * 0.29))
            sourceComponent: theme.layoutMode === "revolver" ? revolverComp : classicComp
        }

        Component {
            id: classicComp
            ClassicChatList {
                onChatActivated: (cid) => {
                    tg.openChat(cid)
                    if (theme.applyFriendChatTheme && syncClient.hasProfile(cid)) {
                        var p = syncClient.getCachedProfile(cid)
                        if (p && p.theme_json) theme.applyFriendThemeTemporary(p.theme_json)
                    }
                }
                onMenuRequested: win.openProfileFor(tg.me.id)
                onProfileRequested: (uid) => win.openProfileFor(uid)
                onSettingsRequested: win.settingsOpen = true
            }
        }

        Component {
            id: revolverComp
            RevolverChatList {
                onChatActivated: (cid) => tg.openChat(cid)
                onMenuRequested: win.openProfileFor(tg.me.id)
                onProfileRequested: (uid) => win.openProfileFor(uid)
            }
        }

        // Right Chat View
        ChatView {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.left: leftPaneLoader.right
            anchors.leftMargin: theme.layoutMode === "revolver" ? 14 : 10
            onProfileRequested: (uid) => win.openProfileFor(uid)
            onSettingsRequested: win.settingsOpen = true
        }
    }

    // 3. FLOATING GLASS PROFILE CARD (Reference 1 bottom mockup!)
    ProfileCardModal {
        open: win.profileOpen
        profileUser: win.profileData
        onClosed: win.profileOpen = false
        onOpenSettings: {
            win.settingsOpen = true
            settingsDrawer.activeTab = 2
        }
        onMessageUser: (uid) => tg.openChat(uid)
    }

    // 4. UNLIMITED CUSTOMIZATION SETTINGS DRAWER
    SettingsDrawer {
        id: settingsDrawer
        open: win.settingsOpen
        onClosed: win.settingsOpen = false
    }

    // 5. REAL TELEGRAM LOGIN / API SETUP OVERLAY
    LoginOverlay {}

    // 6. Quiet toast notification
    Rectangle {
        visible: tg.statusToast.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        width: Math.min(parent.width - 32, toastTxt.implicitWidth + 24)
        height: 36
        radius: 8
        color: Qt.rgba(0.086, 0.086, 0.094, 0.94)
        border.color: Qt.rgba(1, 1, 1, 0.10)
        border.width: 1
        z: 400
        Text {
            id: toastTxt
            anchors.centerIn: parent
            text: tg.statusToast
            color: "#ededed"
            font.family: theme.fontFamily
            font.pixelSize: 12
        }
    }
}
