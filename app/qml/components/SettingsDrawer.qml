import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs

// Adaptive Liquid Glass / Graphite settings sheet:
// - Dark / Light theme toggle right in Header + Tab 0
// - iOS 26 Liquid Glass controls (blur, Fresnel highlight, bezel refraction, panel/control/bubble radii)
// - Concentric rounding via theme.controlRadius
Item {
    id: root
    property bool open: false
    property int activeTab: 0
    property bool autoUploadMedia: true
    property var communityThemes: []
    property bool themesLoadedOnce: false
    signal closed()

    anchors.fill: parent
    visible: opacity > 0.005
    opacity: root.open ? 1.0 : 0.0
    z: 250
    Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    onOpenChanged: {
        if (open && activeTab === 3 && !themesLoadedOnce && syncClient.connected) {
            themesLoadedOnce = true
            syncClient.fetchCommunityThemes()
        }
    }
    onActiveTabChanged: {
        if (open && activeTab === 3 && syncClient.connected) {
            themesLoadedOnce = true
            syncClient.fetchCommunityThemes()
        }
    }

    Connections {
        target: syncClient
        function onCommunityThemesLoaded(themes) {
            root.communityThemes = themes || []
        }
    }

    Rectangle {
        anchors.fill: parent
        color: theme.isLight ? Qt.rgba(0.92, 0.94, 0.97, 0.34) : Qt.rgba(0.04, 0.04, 0.05, 0.48)
        MouseArea { anchors.fill: parent; onClicked: root.closed() }
    }

    function maybeUpload(url, field) {
        if (root.autoUploadMedia && syncClient.connected) {
            syncClient.uploadMedia(url, field)
        }
    }

    FileDialog {
        id: filePicker
        property string targetField: ""
        title: "Выбор файла"
        nameFilters: targetField === "import_json"
            ? ["JSON (*.json)"]
            : (targetField === "avatar_frame" || targetField === "status_image"
                ? ["Изображения / GIF (*.png *.webp *.gif *.apng *.jpg *.jpeg)"]
                : ["Медиа (*.png *.jpg *.jpeg *.webp *.gif *.mp4 *.webm)"])
        onAccepted: {
            var u = selectedFile.toString()
            if (targetField === "wallpaper") { theme.wallpaperUrl = u; theme.save(); root.maybeUpload(u, "wallpaper") }
            else if (targetField === "chat_backdrop") { theme.chatBackdropUrl = u; theme.save() }
            else if (targetField === "banner") { theme.myBannerUrl = u; theme.save(); root.maybeUpload(u, "banner") }
            else if (targetField === "profile_bg") { theme.myProfileBgUrl = u; theme.save(); root.maybeUpload(u, "profile_bg") }
            else if (targetField === "avatar_frame") { theme.myAvatarFrameUrl = u; theme.save(); root.maybeUpload(u, "avatar_frame") }
            else if (targetField === "status_image") { theme.myStatusImageUrl = u; theme.save(); root.maybeUpload(u, "status_image") }
            else if (targetField === "import_json") {
                if (theme.importThemeFromFile(u)) tg.showToast("Тема импортирована")
                else tg.showToast("Не удалось прочитать файл")
            }
        }
    }

    FileDialog {
        id: exportPicker
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: ["JSON (*.json)"]
        onAccepted: {
            if (theme.exportThemeToFile(selectedFile.toString())) tg.showToast("Тема сохранена")
        }
    }

    Item {
        id: drawerSheet
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 12
        width: Math.min(parent.width - 24, 396)
        transform: Translate {
            id: drawerTx
            x: root.open ? 0 : (drawerSheet.width + 24)
            Behavior on x { enabled: theme.animationsEnabled; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }

        GlassPanel {
            anchors.fill: parent
            radius: Math.min(28, Math.max(14, theme.panelRadius))
            baseColor: theme.uiSurface
            glassTrack: drawerTx.x
            glassOpacity: theme.liquidGlassEnabled ? (theme.isLight ? 0.72 : 0.68) : 0.96
        }

        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            // Header with Dark/Light icon toggle + close button
            Item {
                width: parent.width
                height: 32
                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Настройки"
                    color: theme.uiText
                    font.family: theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Medium
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Rectangle {
                        width: 28; height: 28
                        radius: Math.min(14, theme.controlRadius)
                        color: dlM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent"
                        Icon { anchors.centerIn: parent; name: theme.isLight ? "moon" : "sun"; size: 15; color: theme.uiTextMuted }
                        MouseArea { id: dlM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: theme.toggleColorScheme() }
                    }
                    Rectangle {
                        width: 28; height: 28
                        radius: Math.min(14, theme.controlRadius)
                        color: closeM.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.10) : "transparent"
                        Icon { anchors.centerIn: parent; name: "close"; size: 15; color: theme.uiTextMuted }
                        MouseArea { id: closeM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.closed() }
                    }
                }
            }

            // Segmented tabs
            Rectangle {
                width: parent.width
                height: 36
                radius: Math.min(18, Math.max(8, theme.controlRadius))
                color: theme.isLight ? Qt.rgba(0, 0, 0, 0.06) : "#111113"
                border.color: theme.colorWithAlpha(theme.uiBorder, 0.09)
                border.width: 1

                Row {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 2
                    Repeater {
                        model: ["Макет", "Стекло", "Профиль", "Система"]
                        Rectangle {
                            required property int index
                            required property string modelData
                            width: (parent.width - 6) / 4
                            height: 30
                            radius: Math.min(15, Math.max(6, theme.controlRadius - 2))
                            color: root.activeTab === index ? (theme.isLight ? "#ffffff" : "#232325") : "transparent"
                            Behavior on color { enabled: theme.animationsEnabled; ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: root.activeTab === index ? theme.uiText : theme.uiTextMuted
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                                font.weight: root.activeTab === index ? Font.Medium : Font.Normal
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.activeTab = index }
                        }
                    }
                }
            }

            Flickable {
                width: parent.width
                height: parent.height - 96
                contentHeight: tabCol.implicitHeight + 24
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: tabCol
                    width: parent.width
                    spacing: 12

                    // === TAB 0: LAYOUT, DARK/LIGHT & PRESETS ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 0

                        Text { text: "Тема оформления"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Row {
                            width: parent.width
                            spacing: 8
                            Repeater {
                                model: [
                                    { id: "dark",  label: "Тёмная", icon: "moon" },
                                    { id: "light", label: "Светлая", icon: "sun" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    width: (parent.width - 8) / 2
                                    height: 36
                                    radius: Math.min(18, theme.controlRadius)
                                    color: theme.colorScheme === modelData.id ? theme.uiSurfaceAlt : "transparent"
                                    border.color: theme.colorScheme === modelData.id ? theme.colorWithAlpha(theme.uiBorder, 0.28) : theme.colorWithAlpha(theme.uiBorder, 0.10)
                                    border.width: 1
                                    Row {
                                        anchors.centerIn: parent; spacing: 8
                                        Icon { name: modelData.icon; size: 15; color: theme.colorScheme === modelData.id ? theme.uiText : theme.uiTextMuted; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: modelData.label; color: theme.colorScheme === modelData.id ? theme.uiText : theme.uiTextMuted; font.pixelSize: 13; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.colorScheme = modelData.id; theme.save() } }
                                }
                            }
                        }

                        Text { text: "Список чатов"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Row {
                            width: parent.width
                            spacing: 8
                            Repeater {
                                model: [
                                    { id: "revolver", label: "Револьвер", icon: "revolver" },
                                    { id: "classic",  label: "Классический", icon: "list" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    width: (parent.width - 8) / 2
                                    height: 36
                                    radius: Math.min(18, theme.controlRadius)
                                    color: theme.layoutMode === modelData.id ? theme.uiSurfaceAlt : "transparent"
                                    border.color: theme.layoutMode === modelData.id ? theme.colorWithAlpha(theme.uiBorder, 0.28) : theme.colorWithAlpha(theme.uiBorder, 0.10)
                                    border.width: 1
                                    Row {
                                        anchors.centerIn: parent; spacing: 8
                                        Icon { name: modelData.icon; size: 15; color: theme.layoutMode === modelData.id ? theme.uiText : theme.uiTextMuted; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: modelData.label; color: theme.layoutMode === modelData.id ? theme.uiText : theme.uiTextMuted; font.pixelSize: 13; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.layoutMode = modelData.id; theme.save() } }
                                }
                            }
                        }

                        Text { text: "Положение панели чатов"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Row {
                            width: parent.width
                            spacing: 8
                            Repeater {
                                model: [
                                    { id: "left",  label: "Слева", icon: "chevron-left" },
                                    { id: "right", label: "Справа", icon: "chevron-right" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    width: (parent.width - 8) / 2
                                    height: 34
                                    radius: Math.min(17, theme.controlRadius)
                                    color: theme.sidebarSide === modelData.id ? theme.uiSurfaceAlt : "transparent"
                                    border.color: theme.sidebarSide === modelData.id ? theme.colorWithAlpha(theme.uiBorder, 0.28) : theme.colorWithAlpha(theme.uiBorder, 0.10)
                                    border.width: 1
                                    Row {
                                        anchors.centerIn: parent; spacing: 6
                                        Icon { name: modelData.icon; size: 14; color: theme.sidebarSide === modelData.id ? theme.uiText : theme.uiTextMuted; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: modelData.label; color: theme.sidebarSide === modelData.id ? theme.uiText : theme.uiTextMuted; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.sidebarSide = modelData.id; theme.save() } }
                                }
                            }
                        }

                        SliderRow {
                            label: "Ширина панели (0 = авто)"
                            value: theme.sidebarWidth
                            from: 0; to: 560; stepSize: 4; decimals: 0; suffix: " px"
                            onMoved: (v) => {
                                theme.sidebarWidth = (v < 220 && v > 0) ? 0 : v
                                theme.save()
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08) }
                        Text { text: "Пресеты"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Column {
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: [
                                    { id: "liquid_dark",  name: "Liquid Glass Dark",  meta: "iOS 26 · тёмная" },
                                    { id: "liquid_light", name: "Liquid Glass Light", meta: "iOS 26 · светлая" },
                                    { id: "rei",          name: "Rei Glass",          meta: "револьвер" },
                                    { id: "sakura",       name: "Sakura Glass",       meta: "классический" },
                                    { id: "snow",         name: "Snow Light",         meta: "светлая матовая" },
                                    { id: "transparent",  name: "Прозрачные баблы",   meta: "0% баблы" },
                                    { id: "obsidian",     name: "Obsidian Aurora",    meta: "шейдер" },
                                    { id: "cyber",        name: "Cyber Grid",         meta: "сетка" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    width: parent.width; height: 34
                                    radius: Math.min(17, theme.controlRadius)
                                    color: pHover.containsMouse ? theme.colorWithAlpha(theme.uiBorder, 0.08) : "transparent"
                                    Text { anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: theme.uiText; font.pixelSize: 13 }
                                    Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.meta; color: theme.uiTextMuted; font.family: "monospace"; font.pixelSize: 10 }
                                    MouseArea { id: pHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: theme.applyPreset(modelData.id) }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08); visible: theme.layoutMode === "revolver" }
                        Text { text: "Параметры барабана"; color: theme.uiTextMuted; font.pixelSize: 12; visible: theme.layoutMode === "revolver" }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Сдвиг по горизонтали"; value: theme.revolverOffsetX; from: -64; to: 64; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.revolverOffsetX = v; theme.save() } }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Кривизна дуги"; value: theme.revolverCurve; from: 0; to: 130; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.revolverCurve = v; theme.save() } }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Уменьшение краёв"; value: theme.revolverScaleTaper; from: 0; to: 0.30; stepSize: 0.01; onMoved: (v) => { theme.revolverScaleTaper = v; theme.save() } }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Наклон 3D"; value: theme.revolverTilt; from: 0; to: 26; stepSize: 1; decimals: 0; suffix: "°"; onMoved: (v) => { theme.revolverTilt = v; theme.save() } }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Радиус капсул"; value: theme.revolverRadius; from: 12; to: 60; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.revolverRadius = v; theme.save() } }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08) }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Экспорт JSON"; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: exportPicker.open() }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Импорт JSON"; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "import_json"; filePicker.open() } }
                            }
                        }
                    }

                    // === TAB 1: LIQUID GLASS, WALLPAPER & BUBBLES ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 1

                        Text { text: "Liquid Glass (как на iPhone)"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.liquidGlassEnabled ? theme.uiAccentBtnBg : theme.uiSurfaceAlt
                                border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                                Row {
                                    anchors.centerIn: parent; spacing: 6
                                    Icon { name: "droplet"; size: 14; color: theme.liquidGlassEnabled ? theme.uiAccentBtnFg : theme.uiText; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: theme.liquidGlassEnabled ? "Стекло: Вкл" : "Стекло: Выкл"; color: theme.liquidGlassEnabled ? theme.uiAccentBtnFg : theme.uiText; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.liquidGlassEnabled = !theme.liquidGlassEnabled; theme.save() } }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                                Text { anchors.centerIn: parent; text: theme.isLight ? "Перейти на тёмную" : "Перейти на светлую"; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: theme.toggleColorScheme() }
                            }
                        }

                        SliderRow { label: "Размытие под стеклом"; value: theme.panelBlur; from: 0; to: 48; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.panelBlur = v; theme.save() } }
                        SliderRow { label: "Блик и грань Френеля"; value: theme.glassHighlight; from: 0; to: 1.0; stepSize: 0.02; onMoved: (v) => { theme.glassHighlight = v; theme.save() } }
                        SliderRow { label: "Преломление линзы"; value: theme.glassRefraction; from: 0; to: 1.0; stepSize: 0.02; onMoved: (v) => { theme.glassRefraction = v; theme.save() } }
                        SliderRow { label: "Скругление панелей"; value: theme.panelRadius; from: 0; to: 32; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.panelRadius = v; theme.save() } }
                        SliderRow { label: "Скругление кнопок"; value: theme.controlRadius; from: 4; to: 28; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.controlRadius = v; theme.save() } }
                        SliderRow { label: "Непрозрачность панелей"; value: theme.panelOpacity; from: 0.05; to: 1.0; stepSize: 0.01; onMoved: (v) => { theme.panelOpacity = v; theme.save() } }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08) }
                        Text { text: "Фон окна"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) * 0.62; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.uiAccentBtnBg
                                Text { anchors.centerIn: parent; text: "Выбрать обои / видео"; color: theme.uiAccentBtnFg; font.pixelSize: 12; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "wallpaper"; filePicker.open() } }
                            }
                            Rectangle {
                                width: (parent.width - 8) * 0.38; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Фон: " + theme.shaderStyle; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var styles = ["aurora", "sakura", "cyber", "none"]
                                        theme.shaderStyle = styles[(styles.indexOf(theme.shaderStyle) + 1) % styles.length]
                                        if (theme.shaderStyle !== "none" && theme.shaderStyle !== "sakura") {
                                            theme.wallpaperUrl = ""; theme.wallpaperKind = "shader"
                                        }
                                        theme.save()
                                    }
                                }
                            }
                        }

                        SliderRow { label: "Затемнение фона"; value: theme.wallpaperDim; from: 0; to: 0.85; stepSize: 0.01; onMoved: (v) => { theme.wallpaperDim = v; theme.save() } }
                        SliderRow { label: "Размытие фона"; value: theme.wallpaperBlur; from: 0; to: 48; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.wallpaperBlur = v; theme.save() } }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08) }
                        Text { text: "Сообщения"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        SliderRow { label: "Непрозрачность входящих"; value: theme.bubbleInOpacity; from: 0; to: 1.0; stepSize: 0.01; onMoved: (v) => { theme.bubbleInOpacity = v; theme.save() } }
                        SliderRow { label: "Непрозрачность исходящих"; value: theme.bubbleOutOpacity; from: 0; to: 1.0; stepSize: 0.01; onMoved: (v) => { theme.bubbleOutOpacity = v; theme.save() } }
                        SliderRow { label: "Радиус сообщений"; value: theme.bubbleRadius; from: 0; to: 26; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.bubbleRadius = v; theme.save() } }
                        SliderRow { label: "Размер шрифта"; value: theme.baseFontSize; from: 11; to: 20; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.baseFontSize = Math.round(v); theme.save() } }

                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Подложка чата"; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "chat_backdrop"; filePicker.open() } }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Убрать подложку"; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.chatBackdropUrl = ""; theme.chatBackdropOpacity = 0; theme.save() } }
                            }
                        }
                    }

                    // === TAB 2: PROFILE, FRAMES & CUSTOM STATUS ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 2

                        Rectangle {
                            width: parent.width
                            height: 84
                            radius: Math.min(20, theme.panelRadius)
                            color: theme.isLight ? Qt.rgba(0, 0, 0, 0.05) : "#111113"
                            border.color: theme.colorWithAlpha(theme.uiBorder, 0.09)
                            border.width: 1

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 18

                                AvatarBadge {
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: 50
                                    avatarPath: tg.me.avatar_path || ""
                                    avatarColor: tg.me.avatar_color || "#3a3f4b"
                                    initials: tg.me.initials || "ME"
                                    framePreset: theme.myAvatarFramePreset
                                    frameUrl: theme.myAvatarFrameUrl
                                    showModDot: false
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Row {
                                        spacing: 6
                                        Text {
                                            text: tg.me.display_name || "Профиль"
                                            color: theme.uiText
                                            font.pixelSize: 14
                                            font.weight: Font.Medium
                                        }
                                        StatusBadge {
                                            anchors.verticalCenter: parent.verticalCenter
                                            statusEmoji: theme.myStatusEmoji
                                            statusImageUrl: theme.myStatusImageUrl
                                            size: 16
                                        }
                                    }
                                    Text {
                                        text: theme.myAvatarFrameUrl.length > 0
                                            ? "Своя рамка"
                                            : ("Рамка: " + theme.myAvatarFramePreset)
                                        color: theme.uiTextMuted
                                        font.family: "monospace"
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }

                        Text { text: "Рамка аватарки (Steam / Discord)"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: [
                                    { id: "none",    label: "Нет" },
                                    { id: "corners", label: "Скобы" },
                                    { id: "orbit",   label: "Орбита" },
                                    { id: "cyber",   label: "Октагон" },
                                    { id: "aurora",  label: "Дуги" },
                                    { id: "halo",    label: "Нимб" },
                                    { id: "crystal", label: "Грани" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    readonly property bool activeFrame: theme.myAvatarFrameUrl.length === 0 && theme.myAvatarFramePreset === modelData.id
                                    height: 28
                                    width: fLbl.implicitWidth + 18
                                    radius: Math.min(14, theme.controlRadius)
                                    color: activeFrame ? theme.uiAccentBtnBg : theme.uiSurfaceAlt
                                    border.color: activeFrame ? theme.uiAccentBtnBg : theme.colorWithAlpha(theme.uiBorder, 0.12)
                                    border.width: 1
                                    Text {
                                        id: fLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: activeFrame ? theme.uiAccentBtnFg : theme.uiText
                                        font.pixelSize: 12
                                        font.weight: activeFrame ? Font.Medium : Font.Normal
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            theme.myAvatarFrameUrl = ""
                                            theme.myAvatarFramePreset = modelData.id
                                            theme.save()
                                        }
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: theme.myAvatarFrameUrl.length > 0 ? (parent.width - 78) : parent.width
                                height: 32; radius: Math.min(16, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Своя рамка (PNG / GIF / WebP)"; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "avatar_frame"; filePicker.open() } }
                            }
                            Rectangle {
                                visible: theme.myAvatarFrameUrl.length > 0
                                width: 70; height: 32; radius: Math.min(16, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Сброс"; color: theme.uiTextMuted; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.myAvatarFrameUrl = ""; theme.save() } }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08) }

                        Text { text: "Баннер и фон профиля"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: Math.min(17, theme.controlRadius); color: theme.uiAccentBtnBg
                                Text { anchors.centerIn: parent; text: "Баннер (GIF/MP4/IMG)"; color: theme.uiAccentBtnFg; font.pixelSize: 12; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "banner"; filePicker.open() } }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: Math.min(17, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Фон карточки"; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "profile_bg"; filePicker.open() } }
                            }
                        }

                        Text { text: "Цвет карточки (вместо голубого)"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Row {
                            spacing: 8
                            Repeater {
                                model: ["#1c1c1f", "#27272a", "#2b2530", "#1f2933", "#24302a", "#f2f3f7"]
                                Rectangle {
                                    required property string modelData
                                    width: 28; height: 28; radius: Math.min(14, theme.controlRadius)
                                    color: modelData
                                    border.color: theme.myProfileBgColor === modelData ? theme.uiAccentBtnBg : theme.colorWithAlpha(theme.uiBorder, 0.22)
                                    border.width: theme.myProfileBgColor === modelData ? 2 : 1
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.myProfileBgColor = modelData; theme.save() } }
                                }
                            }
                        }

                        SliderRow { label: "Непрозрачность карточки"; value: theme.myProfileBgOpacity; from: 0.1; to: 1.0; stepSize: 0.01; onMoved: (v) => { theme.myProfileBgOpacity = v; theme.save() } }

                        Text { text: "Статус рядом с именем (текст или картинка/GIF)"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 12; text: theme.myStatusEmoji; color: theme.uiText; placeholderText: "Эмодзи или короткий текст"
                            onTextEdited: { theme.myStatusEmoji = text; theme.save() }
                            background: Rectangle { radius: Math.min(18, theme.controlRadius); color: theme.isLight ? Qt.rgba(0, 0, 0, 0.05) : "#111113"; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1 }
                        }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: theme.myStatusImageUrl.length > 0 ? (parent.width - 78) : parent.width
                                height: 32; radius: Math.min(16, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Статус-картинка / GIF (TG Premium)"; color: theme.uiText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "status_image"; filePicker.open() } }
                            }
                            Rectangle {
                                visible: theme.myStatusImageUrl.length > 0
                                width: 70; height: 32; radius: Math.min(16, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Убрать"; color: theme.uiTextMuted; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.myStatusImageUrl = ""; theme.save() } }
                            }
                        }

                        Text { text: "Трек в профиле"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 12; text: theme.myTrackTitle; color: theme.uiText; placeholderText: "deftones-sl.."
                            onTextEdited: { theme.myTrackTitle = text; theme.save() }
                            background: Rectangle { radius: Math.min(18, theme.controlRadius); color: theme.isLight ? Qt.rgba(0, 0, 0, 0.05) : "#111113"; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1 }
                        }

                        Text { text: "Бейдж / баланс"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 12; text: theme.myCustomBadgeText; color: theme.uiText; placeholderText: "баланс: 7.4 gram"
                            onTextEdited: { theme.myCustomBadgeText = text; theme.save() }
                            background: Rectangle { radius: Math.min(18, theme.controlRadius); color: theme.isLight ? Qt.rgba(0, 0, 0, 0.05) : "#111113"; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1 }
                        }

                        Text { text: "Описание профиля"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 12; text: theme.myBioText; color: theme.uiText
                            onTextEdited: { theme.myBioText = text; theme.save() }
                            background: Rectangle { radius: Math.min(18, theme.controlRadius); color: theme.isLight ? Qt.rgba(0, 0, 0, 0.05) : "#111113"; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1 }
                        }

                        CheckBox {
                            checked: root.autoUploadMedia
                            text: "Загружать выбранные медиа на sync-сервер"
                            palette.windowText: theme.uiText
                            onToggled: root.autoUploadMedia = checked
                        }

                        Rectangle {
                            width: parent.width; height: 38; radius: Math.min(19, theme.controlRadius); color: theme.uiAccentBtnBg
                            Text { anchors.centerIn: parent; text: "Опубликовать профиль"; color: theme.uiAccentBtnFg; font.pixelSize: 13; font.weight: Font.Medium }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var m = theme.myProfileCustomizationMap(tg.me.id || 0, tg.me.username || "", tg.me.display_name || "")
                                    syncClient.pushMyProfile(tg.me.id || 0, m)
                                }
                            }
                        }
                    }

                    // === TAB 3: SYNC, COMMUNITY THEMES & PERFORMANCE ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 3

                        Text { text: "Сервер синхронизации"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 12; text: theme.syncServerUrl; color: theme.uiText; font.family: "monospace"; font.pixelSize: 12
                            placeholderText: "http://127.0.0.1:8787"
                            onEditingFinished: { theme.syncServerUrl = text; theme.save() }
                            background: Rectangle { radius: Math.min(18, theme.controlRadius); color: theme.isLight ? Qt.rgba(0, 0, 0, 0.05) : "#111113"; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1 }
                        }
                        Row {
                            spacing: 8
                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: syncClient.connected ? "#4cc38a" : theme.uiTextMuted
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: syncClient.connected ? "Подключён" : "Не подключён"
                                color: theme.uiTextMuted; font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08) }
                        Row {
                            width: parent.width
                            spacing: 8
                            Text { text: "Темы сообщества"; color: theme.uiTextMuted; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                            Item { width: Math.max(0, parent.width - 208); height: 1 }
                            Rectangle {
                                width: 88; height: 24; radius: Math.min(12, theme.controlRadius)
                                color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1
                                Text { anchors.centerIn: parent; text: "Обновить"; color: theme.uiText; font.pixelSize: 11 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: syncClient.fetchCommunityThemes() }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 8
                            TextField {
                                id: themePubName
                                width: parent.width - 108; height: 34; leftPadding: 12
                                placeholderText: "Название своей темы"
                                color: theme.uiText
                                background: Rectangle { radius: Math.min(17, theme.controlRadius); color: theme.isLight ? Qt.rgba(0, 0, 0, 0.05) : "#111113"; border.color: theme.colorWithAlpha(theme.uiBorder, 0.10); border.width: 1 }
                            }
                            Rectangle {
                                width: 100; height: 34; radius: Math.min(17, theme.controlRadius); color: theme.uiAccentBtnBg
                                Text { anchors.centerIn: parent; text: "Опубликовать"; color: theme.uiAccentBtnFg; font.pixelSize: 11; font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var nm = themePubName.text.trim()
                                        if (nm.length === 0) { tg.showToast("Введите название темы"); return }
                                        var obj = JSON.parse(theme.exportThemeJson())
                                        syncClient.publishCommunityTheme(tg.me.id || 0, tg.me.display_name || "user", nm, "", theme.layoutMode, obj)
                                        themePubName.text = ""
                                    }
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 4
                            visible: root.communityThemes.length > 0
                            Repeater {
                                model: root.communityThemes
                                Rectangle {
                                    required property var modelData
                                    width: parent.width; height: 38; radius: Math.min(19, theme.controlRadius)
                                    color: ctM.containsMouse ? theme.uiSurfaceAlt : (theme.isLight ? Qt.rgba(0, 0, 0, 0.04) : "#111113")
                                    border.color: theme.colorWithAlpha(theme.uiBorder, 0.08); border.width: 1
                                    Row {
                                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                        Text {
                                            text: modelData.name || "Без названия"
                                            color: theme.uiText; font.pixelSize: 12; font.weight: Font.Medium
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 100; elide: Text.ElideRight
                                        }
                                        Text {
                                            text: (modelData.layout_mode || "") + " · " + (modelData.author_name || "")
                                            color: theme.uiTextMuted; font.family: "monospace"; font.pixelSize: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 100; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                                        }
                                    }
                                    MouseArea {
                                        id: ctM
                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.theme_json) {
                                                theme.importThemeJson(JSON.stringify(modelData.theme_json))
                                                tg.showToast("Применена тема: " + (modelData.name || ""))
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: root.communityThemes.length === 0
                            text: syncClient.connected ? "Каталог пуст — опубликуй первую тему." : "Подключи sync-сервер, чтобы загрузить каталог."
                            color: theme.uiTextMuted; font.pixelSize: 11; wrapMode: Text.Wrap; width: parent.width
                        }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08) }
                        CheckBox {
                            checked: theme.animationsEnabled
                            text: "Анимации и живые обои"
                            palette.windowText: theme.uiText
                            onToggled: { theme.animationsEnabled = checked; theme.save() }
                        }
                        CheckBox {
                            checked: theme.globalBlurEnabled
                            text: "Размытие фона на GPU"
                            palette.windowText: theme.uiText
                            onToggled: { theme.globalBlurEnabled = checked; theme.save() }
                        }

                        Rectangle { width: parent.width; height: 1; color: theme.colorWithAlpha(theme.uiBorder, 0.08) }
                        Text { text: "Производительность"; color: theme.uiTextMuted; font.pixelSize: 12 }
                        Rectangle {
                            width: parent.width
                            height: 104
                            radius: Math.min(20, theme.panelRadius)
                            color: theme.isLight ? Qt.rgba(0, 0, 0, 0.05) : "#111113"
                            border.color: theme.colorWithAlpha(theme.uiBorder, 0.09)
                            border.width: 1
                            Column {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6
                                Item { width: parent.width; height: 16; Text { text: "Рендерер"; color: theme.uiTextMuted; font.pixelSize: 12 } Text { anchors.right: parent.right; text: perf.rhiBackend; color: theme.uiText; font.family: "monospace"; font.pixelSize: 12 } }
                                Item { width: parent.width; height: 16; Text { text: "Память (RSS)"; color: theme.uiTextMuted; font.pixelSize: 12 } Text { anchors.right: parent.right; text: perf.rssMb.toFixed(1) + " MB"; color: theme.uiText; font.family: "monospace"; font.pixelSize: 12 } }
                                Item { width: parent.width; height: 16; Text { text: "Старт"; color: theme.uiTextMuted; font.pixelSize: 12 } Text { anchors.right: parent.right; text: perf.startupMs.toFixed(0) + " ms"; color: theme.uiText; font.family: "monospace"; font.pixelSize: 12 } }
                                Item { width: parent.width; height: 16; Text { text: "Кадры"; color: theme.uiTextMuted; font.pixelSize: 12 } Text { anchors.right: parent.right; text: perf.fps.toFixed(1) + " FPS · " + perf.frameMsP95.toFixed(1) + " ms"; color: theme.uiText; font.family: "monospace"; font.pixelSize: 12 } }
                            }
                        }

                        Rectangle {
                            width: parent.width; height: 36; radius: Math.min(18, theme.controlRadius)
                            color: theme.uiSurfaceAlt; border.color: theme.colorWithAlpha(theme.uiBorder, 0.12); border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: tg.previewMode ? "Перейти ко входу в Telegram" : "Выйти из аккаунта"
                                color: theme.uiText
                                font.pixelSize: 12
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.closed()
                                    if (tg.previewMode) tg.exitPreviewMode()
                                    else tg.logout()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
