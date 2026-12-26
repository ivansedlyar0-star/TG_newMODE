import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs

// Complete Unlimited Customization Studio & Settings Drawer
Item {
    id: root
    property bool open: false
    property int activeTab: 0 // 0: Макет/Пресеты, 1: Фон/Стекло, 2: Профиль/Баннер, 3: Sync/Производительность
    signal closed()

    anchors.fill: parent
    visible: root.open
    z: 250

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.02, 0.03, 0.06, 0.36)
        MouseArea { anchors.fill: parent; onClicked: root.closed() }
    }

    FileDialog {
        id: filePicker
        property string targetField: ""
        title: "Выбери файл (изображение, GIF, MP4, WebM или тему JSON)"
        nameFilters: targetField === "import_json"
            ? ["Тема JSON (*.json)"]
            : ["Медиа (*.png *.jpg *.jpeg *.webp *.gif *.mp4 *.webm)"]
        onAccepted: {
            var u = selectedFile.toString()
            if (targetField === "wallpaper") {
                theme.wallpaperUrl = u
                theme.save()
            } else if (targetField === "chat_backdrop") {
                theme.chatBackdropUrl = u
                theme.save()
            } else if (targetField === "banner") {
                theme.myBannerUrl = u
                theme.save()
            } else if (targetField === "profile_bg") {
                theme.myProfileBgUrl = u
                theme.save()
            } else if (targetField === "import_json") {
                if (theme.importThemeFromFile(u)) tg.showToast("Тема импортирована!")
                else tg.showToast("Ошибка чтения файла темы")
            }
        }
    }

    FileDialog {
        id: exportPicker
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: ["Тема JSON (*.json)"]
        onAccepted: {
            if (theme.exportThemeToFile(selectedFile.toString())) tg.showToast("Тема сохранена!")
        }
    }

    GlassPanel {
        id: drawer
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 12
        width: Math.min(parent.width - 28, 430)
        radius: 26
        baseColor: "#10131F"
        glassOpacity: 0.94
        edgeColor: "#FFFFFF"
        edgeWidth: 1.0
        specularAlpha: 0.10

        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Header
            Row {
                width: parent.width
                Text {
                    text: "Студия кастомизации"
                    color: "#FFFFFF"
                    font.family: theme.fontFamily
                    font.pixelSize: 19
                    font.weight: Font.Bold
                    width: parent.width - 34
                    anchors.verticalCenter: parent.verticalCenter
                }
                Rectangle {
                    width: 30; height: 30; radius: 15
                    color: Qt.rgba(1, 1, 1, 0.14)
                    Text { anchors.centerIn: parent; text: "✕"; color: "#FFFFFF"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.closed() }
                }
            }

            // Segmented Tabs
            Row {
                width: parent.width
                spacing: 6
                Repeater {
                    model: ["Макет", "Стекло", "Профиль", "Sync/FPS"]
                    Rectangle {
                        required property int index
                        required property string modelData
                        width: (parent.width - 18) / 4
                        height: 32; radius: 16
                        color: root.activeTab === index ? theme.accentColor : Qt.rgba(1, 1, 1, 0.10)
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: root.activeTab === index ? "#121726" : "#FFFFFF"
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeTab = index
                        }
                    }
                }
            }

            // Scrollable tab body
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

                    // === TAB 0: LAYOUT & PRESETS ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 0

                        Text { text: "Режим списка чатов"; color: "#AAB6D6"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Row {
                            width: parent.width; spacing: 8
                            Repeater {
                                model: [
                                    { id: "revolver", label: "◎ Револьвер" },
                                    { id: "classic",  label: "☰ Классический" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    width: (parent.width - 8) / 2
                                    height: 44; radius: 18
                                    color: theme.layoutMode === modelData.id ? theme.colorWithAlpha(theme.accentColor, 0.36) : Qt.rgba(1, 1, 1, 0.08)
                                    border.color: theme.layoutMode === modelData.id ? theme.accentColor : Qt.rgba(1, 1, 1, 0.16)
                                    border.width: 1.4
                                    Text { anchors.centerIn: parent; text: modelData.label; color: "#FFFFFF"; font.pixelSize: 14; font.weight: Font.DemiBold }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { theme.layoutMode = modelData.id; theme.save() }
                                    }
                                }
                            }
                        }

                        Text { text: "Готовые пресеты"; color: "#AAB6D6"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Flow {
                            width: parent.width; spacing: 8
                            Repeater {
                                model: [
                                    { id: "rei",         name: "Rei Glass (Револьвер)" },
                                    { id: "sakura",      name: "Sakura Glass (Классика)" },
                                    { id: "transparent", name: "0% Прозрачные баблы" },
                                    { id: "obsidian",    name: "Obsidian Aurora" },
                                    { id: "cyber",       name: "Cyber Grid" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    width: pName.implicitWidth + 24
                                    height: 32; radius: 16
                                    color: Qt.rgba(1, 1, 1, 0.12)
                                    border.color: theme.colorWithAlpha(theme.accentColor, 0.50); border.width: 1
                                    Text { id: pName; anchors.centerIn: parent; text: modelData.name; color: "#FFFFFF"; font.pixelSize: 12 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: theme.applyPreset(modelData.id)
                                    }
                                }
                            }
                        }

                        Text { text: "Физика револьвера"; color: "#AAB6D6"; font.pixelSize: 12; font.weight: Font.DemiBold; visible: theme.layoutMode === "revolver" }
                        SliderRow {
                            visible: theme.layoutMode === "revolver"
                            label: "Кривизна дуги"; value: theme.revolverCurve; from: 0; to: 130; stepSize: 1; decimals: 0; suffix: " px"
                            onMoved: (v) => { theme.revolverCurve = v; theme.save() }
                        }
                        SliderRow {
                            visible: theme.layoutMode === "revolver"
                            label: "Уменьшение краёв"; value: theme.revolverScaleTaper; from: 0; to: 0.30; stepSize: 0.01
                            onMoved: (v) => { theme.revolverScaleTaper = v; theme.save() }
                        }
                        SliderRow {
                            visible: theme.layoutMode === "revolver"
                            label: "3D наклон барабана"; value: theme.revolverTilt; from: 0; to: 26; stepSize: 1; decimals: 0; suffix: "°"
                            onMoved: (v) => { theme.revolverTilt = v; theme.save() }
                        }
                        SliderRow {
                            visible: theme.layoutMode === "revolver"
                            label: "Скругление капсул"; value: theme.revolverRadius; from: 12; to: 65; stepSize: 1; decimals: 0; suffix: " px"
                            onMoved: (v) => { theme.revolverRadius = v; theme.save() }
                        }

                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 36; radius: 18
                                color: Qt.rgba(1, 1, 1, 0.12)
                                Text { anchors.centerIn: parent; text: "Экспорт JSON"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: exportPicker.open() }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 36; radius: 18
                                color: Qt.rgba(1, 1, 1, 0.12)
                                Text { anchors.centerIn: parent; text: "Импорт JSON"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { filePicker.targetField = "import_json"; filePicker.open() }
                                }
                            }
                        }
                    }

                    // === TAB 1: WALLPAPER & TRANSPARENT BUBBLES ===
                    Column {
                        width: parent.width
                        spacing: 10
                        visible: root.activeTab === 1

                        Text { text: "Фон окна (PNG/JPG/WebP/GIF/MP4/WebM)"; color: "#AAB6D6"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) * 0.65; height: 36; radius: 18
                                color: theme.colorWithAlpha(theme.accentColor, 0.30)
                                Text { anchors.centerIn: parent; text: "📁 Выбрать обои / видео"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { filePicker.targetField = "wallpaper"; filePicker.open() }
                                }
                            }
                            Rectangle {
                                width: (parent.width - 8) * 0.35; height: 36; radius: 18
                                color: Qt.rgba(1, 1, 1, 0.12)
                                Text { anchors.centerIn: parent; text: "Шейдер"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var styles = ["aurora", "sakura", "cyber", "none"]
                                        var idx = (styles.indexOf(theme.shaderStyle) + 1) % styles.length
                                        theme.shaderStyle = styles[idx]
                                        if (theme.shaderStyle !== "none" && theme.shaderStyle !== "sakura") {
                                            theme.wallpaperUrl = ""
                                            theme.wallpaperKind = "shader"
                                        }
                                        theme.save()
                                    }
                                }
                            }
                        }

                        SliderRow {
                            label: "Затемнение фона"; value: theme.wallpaperDim; from: 0; to: 0.85; stepSize: 0.01
                            onMoved: (v) => { theme.wallpaperDim = v; theme.save() }
                        }
                        SliderRow {
                            label: "Blur фона (GPU)"; value: theme.wallpaperBlur; from: 0; to: 48; stepSize: 1; decimals: 0; suffix: " px"
                            onMoved: (v) => { theme.wallpaperBlur = v; theme.save() }
                        }

                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }
                        Text { text: "Прозрачность сообщений (вплоть до 0%!)"; color: "#AAB6D6"; font.pixelSize: 12; font.weight: Font.DemiBold }

                        SliderRow {
                            label: "Прозрачность входящих баблов"; value: theme.bubbleInOpacity; from: 0; to: 1.0; stepSize: 0.01
                            onMoved: (v) => { theme.bubbleInOpacity = v; theme.save() }
                        }
                        SliderRow {
                            label: "Прозрачность исходящих баблов"; value: theme.bubbleOutOpacity; from: 0; to: 1.0; stepSize: 0.01
                            onMoved: (v) => { theme.bubbleOutOpacity = v; theme.save() }
                        }
                        SliderRow {
                            label: "Скругление баблов"; value: theme.bubbleRadius; from: 0; to: 30; stepSize: 1; decimals: 0; suffix: " px"
                            onMoved: (v) => { theme.bubbleRadius = v; theme.save() }
                        }
                        SliderRow {
                            label: "Прозрачность панелей"; value: theme.panelOpacity; from: 0; to: 1.0; stepSize: 0.01
                            onMoved: (v) => { theme.panelOpacity = v; theme.save() }
                        }
                        SliderRow {
                            label: "Размер шрифта сообщений"; value: theme.baseFontSize; from: 11; to: 20; stepSize: 1; decimals: 0; suffix: " px"
                            onMoved: (v) => { theme.baseFontSize = Math.round(v); theme.save() }
                        }

                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: 17
                                color: Qt.rgba(1, 1, 1, 0.12)
                                Text { anchors.centerIn: parent; text: "Фон внутри чата"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { filePicker.targetField = "chat_backdrop"; filePicker.open() }
                                }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: 17
                                color: Qt.rgba(1, 1, 1, 0.12)
                                Text { anchors.centerIn: parent; text: "Убрать фон чата"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { theme.chatBackdropUrl = ""; theme.chatBackdropOpacity = 0; theme.save() }
                                }
                            }
                        }

                        Text { text: "Быстрые цвета (баблы / панели / акцент)"; color: "#AAB6D6"; font.pixelSize: 12 }
                        Row {
                            spacing: 8
                            Repeater {
                                model: ["#C9D8FF", "#C9A8FF", "#FF8BC2", "#4CE0C5", "#00F5D4", "#FFD166", "#241E30"]
                                Rectangle {
                                    required property string modelData
                                    width: 30; height: 30; radius: 15
                                    color: modelData
                                    border.color: theme.accentColor === modelData ? "#FFFFFF" : "transparent"
                                    border.width: 2
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { theme.accentColor = modelData; theme.save() }
                                    }
                                }
                            }
                        }
                    }

                    // === TAB 2: MY PROFILE, BANNER & CUSTOM BADGES ===
                    Column {
                        width: parent.width
                        spacing: 10
                        visible: root.activeTab === 2

                        Text { text: "Баннер профиля (JPG / PNG / GIF / MP4 / WebM)"; color: "#AAB6D6"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) * 0.6; height: 36; radius: 18
                                color: theme.colorWithAlpha(theme.accentColor, 0.32)
                                Text { anchors.centerIn: parent; text: "🖼 Выбрать баннер"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { filePicker.targetField = "banner"; filePicker.open() }
                                }
                            }
                            Rectangle {
                                width: (parent.width - 8) * 0.4; height: 36; radius: 18
                                color: Qt.rgba(1, 1, 1, 0.12)
                                Text { anchors.centerIn: parent; text: "Фон карточки"; color: "#FFFFFF"; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { filePicker.targetField = "profile_bg"; filePicker.open() }
                                }
                            }
                        }

                        Text { text: "Цвет фона карточки профиля (вместо голубого)"; color: "#AAB6D6"; font.pixelSize: 12 }
                        Row {
                            spacing: 8
                            Repeater {
                                model: ["#5B6580", "#2B1E38", "#18202F", "#2D3A32", "#3B232B", "#141418"]
                                Rectangle {
                                    required property string modelData
                                    width: 30; height: 30; radius: 15
                                    color: modelData
                                    border.color: theme.myProfileBgColor === modelData ? "#FFFFFF" : "transparent"
                                    border.width: 2
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { theme.myProfileBgColor = modelData; theme.save() }
                                    }
                                }
                            }
                        }

                        SliderRow {
                            label: "Прозрачность карточки профиля"; value: theme.myProfileBgOpacity; from: 0.1; to: 1.0; stepSize: 0.01
                            onMoved: (v) => { theme.myProfileBgOpacity = v; theme.save() }
                        }

                        Text { text: "Трек в профиле (пилюля с диском)"; color: "#AAB6D6"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; text: theme.myTrackTitle; color: "#FFFFFF"
                            placeholderText: "Например: deftones-sl.."
                            onTextEdited: { theme.myTrackTitle = text; theme.save() }
                            background: Rectangle { radius: 12; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.16); border.width: 1 }
                        }

                        Text { text: "Кастомный бейдж / баланс"; color: "#AAB6D6"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; text: theme.myCustomBadgeText; color: "#FFFFFF"
                            placeholderText: "Например: баланс:7.4 gram"
                            onTextEdited: { theme.myCustomBadgeText = text; theme.save() }
                            background: Rectangle { radius: 12; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.16); border.width: 1 }
                        }

                        Text { text: "Статус-эмодзи рядом с ником"; color: "#AAB6D6"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; text: theme.myStatusEmoji; color: "#FFFFFF"
                            onTextEdited: { theme.myStatusEmoji = text; theme.save() }
                            background: Rectangle { radius: 12; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.16); border.width: 1 }
                        }

                        Text { text: "Био / описание (кастомный шрифт)"; color: "#AAB6D6"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; text: theme.myBioText; color: "#FFFFFF"
                            onTextEdited: { theme.myBioText = text; theme.save() }
                            background: Rectangle { radius: 12; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.16); border.width: 1 }
                        }

                        Text { text: "Рамка аватарки"; color: "#AAB6D6"; font.pixelSize: 12 }
                        Row {
                            width: parent.width; spacing: 6
                            Repeater {
                                model: ["none", "solid", "glow", "spin"]
                                Rectangle {
                                    required property string modelData
                                    width: (parent.width - 18) / 4; height: 30; radius: 15
                                    color: theme.myAvatarRingStyle === modelData ? theme.accentColor : Qt.rgba(1, 1, 1, 0.12)
                                    Text {
                                        anchors.centerIn: parent; text: modelData
                                        color: theme.myAvatarRingStyle === modelData ? "#121726" : "#FFFFFF"
                                        font.pixelSize: 12; font.weight: Font.DemiBold
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { theme.myAvatarRingStyle = modelData; theme.save() }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width; height: 42; radius: 21
                            color: theme.accentColor
                            Text {
                                anchors.centerIn: parent
                                text: "↑ Опубликовать кастом для всех юзеров мода"
                                color: "#121726"
                                font.pixelSize: 12
                                font.weight: Font.Bold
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

                    // === TAB 3: SYNC SERVER & PERFORMANCE ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 3

                        Text { text: "Сервер синхронизации кастома (tg-sync-server)"; color: "#AAB6D6"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        TextField {
                            width: parent.width; height: 38
                            text: theme.syncServerUrl
                            color: "#FFFFFF"
                            placeholderText: "http://127.0.0.1:8787"
                            onEditingFinished: { theme.syncServerUrl = text; theme.save() }
                            background: Rectangle { radius: 12; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.16); border.width: 1 }
                        }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: 12; height: 12; radius: 6
                                color: syncClient.connected ? "#4CE0C5" : "#FF708D"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: syncClient.connected ? "Онлайн (WebSocket live-синхронизация)" : "Офлайн — запусти tg-sync-server"
                                color: "#DCE3F5"; font.pixelSize: 12
                            }
                        }

                        // Switch checkboxes
                        Row {
                            width: parent.width; spacing: 10
                            CheckBox {
                                checked: theme.animationsEnabled
                                text: "Анимации и живые обои"
                                palette.windowText: "#FFFFFF"
                                onToggled: { theme.animationsEnabled = checked; theme.save() }
                            }
                        }
                        Row {
                            width: parent.width; spacing: 10
                            CheckBox {
                                checked: theme.globalBlurEnabled
                                text: "GPU Blur (MultiEffect)"
                                palette.windowText: "#FFFFFF"
                                onToggled: { theme.globalBlurEnabled = checked; theme.save() }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }
                        Text { text: "Монитор производительности (живой)"; color: "#AAB6D6"; font.pixelSize: 12; font.weight: Font.DemiBold }

                        GlassPanel {
                            width: parent.width
                            height: 112
                            radius: 16
                            baseColor: "#0B0E17"
                            glassOpacity: 0.56
                            Column {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 5
                                Text { text: "Рендерер:  " + perf.rhiBackend; color: "#8EA4FF"; font.family: "monospace"; font.pixelSize: 12 }
                                Text { text: "Память (RSS):  " + perf.rssMb.toFixed(1) + " MB"; color: "#4CE0C5"; font.family: "monospace"; font.pixelSize: 12 }
                                Text { text: "Старт:  " + perf.startupMs.toFixed(0) + " ms"; color: "#FFFFFF"; font.family: "monospace"; font.pixelSize: 12 }
                                Text { text: "FPS:  " + perf.fps.toFixed(1) + "  |  p95 frame: " + perf.frameMsP95.toFixed(2) + " ms"; color: "#FFD166"; font.family: "monospace"; font.pixelSize: 12 }
                            }
                        }

                        Rectangle {
                            width: parent.width; height: 38; radius: 19
                            color: Qt.rgba(1, 0.35, 0.45, 0.25)
                            border.color: Qt.rgba(1, 0.35, 0.45, 0.55); border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: tg.previewMode ? "Перейти ко входу в реальный Telegram" : "Выйти из аккаунта Telegram"
                                color: "#FFD6DE"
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
