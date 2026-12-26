import QtQuick
import QtQuick.Controls
import QtQuick.Effects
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
    color: theme.isLight ? "#eceef4" : "#111420"

    property bool profileOpen: initialOpenProfile
    property var profileData: ({})
    property bool settingsOpen: initialOpenSettings

    // Shared backdrop references for zero-overhead single-pass Liquid Glass sampling
    readonly property alias liquidBackdrop: liquidBackdropTex
    readonly property alias liquidCoordItem: wallpaperLayer

    readonly property bool isRightSidebar: theme.sidebarSide === "right"
    readonly property int gapWidth: theme.layoutMode === "revolver" ? 14 : 10
    readonly property real workspaceMargin: theme.layoutMode === "revolver" ? 16 : 12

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

    // Keyboard shortcuts: Ctrl+, settings, Ctrl+L Revolver/Classic, Ctrl+Shift+S swap panel, Ctrl+Shift+T Dark/Light, Ctrl+F search, Esc close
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
            } else if ((ev.modifiers & Qt.ControlModifier) && (ev.modifiers & Qt.ShiftModifier) && ev.key === Qt.Key_S) {
                theme.sidebarSide = (theme.sidebarSide === "right") ? "left" : "right"
                theme.save()
                tg.showToast(theme.sidebarSide === "right" ? "Панель чатов: справа" : "Панель чатов: слева")
            } else if ((ev.modifiers & Qt.ControlModifier) && (ev.modifiers & Qt.ShiftModifier) && ev.key === Qt.Key_T) {
                theme.toggleColorScheme()
                tg.showToast(theme.isLight ? "Светлая тема" : "Тёмная тема")
            } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_F) {
                chatView.toggleSearch()
            }
        }
    }

    // 1. GLOBAL WALLPAPER LAYER (static image / GIF / MP4 / WebM / procedural shader)
    MediaLayer {
        id: wallpaperLayer
        anchors.fill: parent
        sourceUrl: theme.wallpaperUrl
        kind: theme.wallpaperKind
        shaderStyle: theme.shaderStyle
        dimOpacity: theme.wallpaperDim
        blurRadius: theme.wallpaperBlur
        active: win.visibility !== Window.Minimized
    }

    // Soft bright fallback wash in light mode when no wallpaper/shader is set
    Rectangle {
        anchors.fill: parent
        visible: theme.isLight && theme.wallpaperUrl.length === 0 && (theme.shaderStyle === "none" || theme.shaderStyle.length === 0)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#f3f5fa" }
            GradientStop { position: 1.0; color: "#e5e9f2" }
        }
    }

    // Single shared half-res blurred texture for ALL Liquid Glass panels (ultra-fast 60 FPS!)
    MultiEffect {
        id: sharedBlurEffect
        anchors.fill: parent
        source: wallpaperLayer
        visible: false
        blurEnabled: theme.liquidGlassEnabled && theme.panelBlur > 0.5
        blur: Math.min(1.0, theme.panelBlur / 42.0)
        blurMax: 48
        autoPaddingEnabled: false
    }

    ShaderEffectSource {
        id: liquidBackdropTex
        visible: false
        sourceItem: (theme.liquidGlassEnabled && theme.panelBlur > 0.5) ? sharedBlurEffect : wallpaperLayer
        textureSize: Qt.size(Math.max(64, Math.round(win.width * 0.5)), Math.max(64, Math.round(win.height * 0.5)))
        live: theme.liquidGlassEnabled && win.visibility !== Window.Minimized
        hideSource: false
        smooth: true
    }

    // 2. MAIN WORKSPACE: Revolver mode OR Classic Sakura glass mode, movable left/right + resizable!
    Item {
        id: workspace
        anchors.fill: parent
        anchors.margins: win.workspaceMargin
        visible: tg.authState === "ready"
        opacity: tg.authState === "ready" ? 1.0 : 0.0
        Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        readonly property real autoSideWidth: theme.layoutMode === "revolver"
            ? Math.min(460, Math.max(300, width * 0.43))
            : Math.min(312, Math.max(246, width * 0.29))
        readonly property real clampedSideWidth: {
            var desired = theme.sidebarWidth >= 220 ? theme.sidebarWidth : autoSideWidth
            return Math.min(Math.max(230, width - 340), Math.max(220, desired))
        }

        // Chat List Panel — anchored left or right per theme.sidebarSide; only instantiates active mode!
        Loader {
            id: sidePaneLoader
            x: win.isRightSidebar ? (workspace.width - width) : 0
            y: 0
            width: workspace.clampedSideWidth
            height: workspace.height
            opacity: status === Loader.Ready ? 1.0 : 0.0
            sourceComponent: theme.layoutMode === "revolver" ? revolverComp : classicComp
            Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on x { enabled: theme.animationsEnabled && !resizeHandle.dragging; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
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

        // Main Chat View — mirrors automatically against sidePaneLoader
        ChatView {
            id: chatView
            x: win.isRightSidebar ? 0 : (workspace.clampedSideWidth + win.gapWidth)
            y: 0
            width: Math.max(300, workspace.width - workspace.clampedSideWidth - win.gapWidth)
            height: workspace.height
            onProfileRequested: (uid) => win.openProfileFor(uid)
            onSettingsRequested: win.settingsOpen = true
            Behavior on x { enabled: theme.animationsEnabled && !resizeHandle.dragging; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        // Draggable splitter handle between chat panel and ChatView
        Item {
            id: resizeHandle
            property bool dragging: false
            property real dragStartX: 0
            property real dragStartWidth: 0
            x: win.isRightSidebar
                ? (workspace.width - workspace.clampedSideWidth - win.gapWidth)
                : workspace.clampedSideWidth
            y: 12
            width: Math.max(8, win.gapWidth)
            height: workspace.height - 24
            z: 80

            Rectangle {
                anchors.centerIn: parent
                width: (resizeMouse.containsMouse || resizeHandle.dragging) ? 3 : 2
                height: (resizeMouse.containsMouse || resizeHandle.dragging) ? 72 : 36
                radius: 2
                color: (resizeMouse.containsMouse || resizeHandle.dragging)
                    ? theme.colorWithAlpha(theme.uiText, 0.65)
                    : theme.colorWithAlpha(theme.uiText, 0.22)
                Behavior on height { enabled: theme.animationsEnabled; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }

            MouseArea {
                id: resizeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.SizeHorCursor
                onPressed: (mouse) => {
                    resizeHandle.dragging = true
                    resizeHandle.dragStartX = mapToItem(workspace, mouse.x, 0).x
                    resizeHandle.dragStartWidth = workspace.clampedSideWidth
                }
                onPositionChanged: (mouse) => {
                    if (!pressed) return
                    var curX = mapToItem(workspace, mouse.x, 0).x
                    var delta = curX - resizeHandle.dragStartX
                    var nextW = win.isRightSidebar
                        ? (resizeHandle.dragStartWidth - delta)
                        : (resizeHandle.dragStartWidth + delta)
                    var maxW = Math.max(240, workspace.width - 340)
                    theme.sidebarWidth = Math.max(220, Math.min(Math.min(560, maxW), nextW))
                }
                onReleased: {
                    resizeHandle.dragging = false
                    theme.save()
                }
                onDoubleClicked: {
                    theme.sidebarWidth = 0
                    theme.save()
                    tg.showToast("Ширина панели сброшена")
                }
            }
        }
    }

    // 3. FLOATING GLASS PROFILE CARD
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

    // 6. Quiet toast notification with smooth fade+rise
    Rectangle {
        readonly property bool showing: tg.statusToast.length > 0
        opacity: showing ? 1.0 : 0.0
        visible: opacity > 0.01
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: showing ? 20 : 12
        width: Math.min(parent.width - 32, toastTxt.implicitWidth + 24)
        height: 36
        radius: Math.min(18, theme.controlRadius)
        color: theme.colorWithAlpha(theme.uiSurface, 0.94)
        border.color: theme.colorWithAlpha(theme.uiBorder, theme.isLight ? 0.12 : 0.10)
        border.width: 1
        z: 400
        Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on anchors.bottomMargin { enabled: theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Text {
            id: toastTxt
            anchors.centerIn: parent
            text: tg.statusToast
            color: theme.uiText
            font.family: theme.fontFamily
            font.pixelSize: 12
        }
    }
}
