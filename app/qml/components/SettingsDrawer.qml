import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs

// Quiet Graphite settings sheet (unslop: 4px grid, nested 16/8 radii, line icons,
// calm Russian copy, tabular mono stats, zero exclamation marks or neon pills).
Item {
    id: root
    property bool open: false
    property int activeTab: 0
    signal closed()

    anchors.fill: parent
    visible: root.open
    z: 250

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.04, 0.05, 0.48)
        MouseArea { anchors.fill: parent; onClicked: root.closed() }
    }

    FileDialog {
        id: filePicker
        property string targetField: ""
        title: "Выбор файла"
        nameFilters: targetField === "import_json"
            ? ["JSON (*.json)"]
            : ["Медиа (*.png *.jpg *.jpeg *.webp *.gif *.mp4 *.webm)"]
        onAccepted: {
            var u = selectedFile.toString()
            if (targetField === "wallpaper") { theme.wallpaperUrl = u; theme.save() }
            else if (targetField === "chat_backdrop") { theme.chatBackdropUrl = u; theme.save() }
            else if (targetField === "banner") { theme.myBannerUrl = u; theme.save() }
            else if (targetField === "profile_bg") { theme.myProfileBgUrl = u; theme.save() }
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

    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 12
        width: Math.min(parent.width - 24, 384)
        radius: 16
        color: Qt.rgba(0.086, 0.086, 0.094, 0.96) // #161618
        border.color: Qt.rgba(1, 1, 1, 0.08)
        border.width: 1

        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 16

            // Header
            Item {
                width: parent.width
                height: 32
                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Настройки"
                    color: "#ededed"
                    font.family: theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Medium
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 28; radius: 6
                    color: closeM.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                    Icon { anchors.centerIn: parent; name: "close"; size: 15; color: "#a1a1a6" }
                    MouseArea { id: closeM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.closed() }
                }
            }

            // Segmented tabs (8 outer / 6 inner)
            Rectangle {
                width: parent.width
                height: 34
                radius: 8
                color: "#111113"
                border.color: Qt.rgba(1, 1, 1, 0.07)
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
                            height: 28
                            radius: 6
                            color: root.activeTab === index ? "#232325" : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: root.activeTab === index ? "#ededed" : "#85858b"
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
                contentHeight: tabCol.implicitHeight + 16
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

                        Text { text: "Список чатов"; color: "#85858b"; font.pixelSize: 12 }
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
                                    height: 36; radius: 8
                                    color: theme.layoutMode === modelData.id ? "#232325" : "transparent"
                                    border.color: theme.layoutMode === modelData.id ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                                    border.width: 1
                                    Row {
                                        anchors.centerIn: parent; spacing: 8
                                        Icon { name: modelData.icon; size: 15; color: theme.layoutMode === modelData.id ? "#ededed" : "#85858b"; anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: modelData.label; color: theme.layoutMode === modelData.id ? "#ededed" : "#a1a1a6"; font.pixelSize: 13; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.layoutMode = modelData.id; theme.save() } }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
                        Text { text: "Пресеты"; color: "#85858b"; font.pixelSize: 12 }
                        Column {
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: [
                                    { id: "rei",         name: "Rei Glass",        meta: "револьвер" },
                                    { id: "sakura",      name: "Sakura Glass",     meta: "классический" },
                                    { id: "transparent", name: "Прозрачные баблы", meta: "0% непрозрачности" },
                                    { id: "obsidian",    name: "Obsidian Aurora",  meta: "процедурный фон" },
                                    { id: "cyber",       name: "Cyber Grid",       meta: "сетка" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    width: parent.width; height: 34; radius: 8
                                    color: pHover.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                                    Text { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: "#ededed"; font.pixelSize: 13 }
                                    Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData.meta; color: "#78787f"; font.family: "monospace"; font.pixelSize: 11 }
                                    MouseArea { id: pHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: theme.applyPreset(modelData.id) }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07); visible: theme.layoutMode === "revolver" }
                        Text { text: "Параметры барабана"; color: "#85858b"; font.pixelSize: 12; visible: theme.layoutMode === "revolver" }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Кривизна дуги"; value: theme.revolverCurve; from: 0; to: 130; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.revolverCurve = v; theme.save() } }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Уменьшение краёв"; value: theme.revolverScaleTaper; from: 0; to: 0.30; stepSize: 0.01; onMoved: (v) => { theme.revolverScaleTaper = v; theme.save() } }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Наклон 3D"; value: theme.revolverTilt; from: 0; to: 26; stepSize: 1; decimals: 0; suffix: "°"; onMoved: (v) => { theme.revolverTilt = v; theme.save() } }
                        SliderRow { visible: theme.layoutMode === "revolver"; label: "Радиус капсул"; value: theme.revolverRadius; from: 12; to: 60; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.revolverRadius = v; theme.save() } }

                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: 8
                                color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1
                                Text { anchors.centerIn: parent; text: "Экспорт JSON"; color: "#ededed"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: exportPicker.open() }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: 8
                                color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1
                                Text { anchors.centerIn: parent; text: "Импорт JSON"; color: "#ededed"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "import_json"; filePicker.open() } }
                            }
                        }
                    }

                    // === TAB 1: WALLPAPER & GLASS ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 1

                        Text { text: "Фон окна"; color: "#85858b"; font.pixelSize: 12 }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) * 0.62; height: 34; radius: 8
                                color: "#ededed"
                                Text { anchors.centerIn: parent; text: "Выбрать обои / видео"; color: "#141415"; font.pixelSize: 12; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "wallpaper"; filePicker.open() } }
                            }
                            Rectangle {
                                width: (parent.width - 8) * 0.38; height: 34; radius: 8
                                color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1
                                Text { anchors.centerIn: parent; text: "Фон: " + theme.shaderStyle; color: "#ededed"; font.pixelSize: 12 }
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

                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
                        Text { text: "Сообщения и панели"; color: "#85858b"; font.pixelSize: 12 }
                        SliderRow { label: "Непрозрачность входящих"; value: theme.bubbleInOpacity; from: 0; to: 1.0; stepSize: 0.01; onMoved: (v) => { theme.bubbleInOpacity = v; theme.save() } }
                        SliderRow { label: "Непрозрачность исходящих"; value: theme.bubbleOutOpacity; from: 0; to: 1.0; stepSize: 0.01; onMoved: (v) => { theme.bubbleOutOpacity = v; theme.save() } }
                        SliderRow { label: "Радиус сообщений"; value: theme.bubbleRadius; from: 0; to: 20; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.bubbleRadius = v; theme.save() } }
                        SliderRow { label: "Непрозрачность панелей"; value: theme.panelOpacity; from: 0; to: 1.0; stepSize: 0.01; onMoved: (v) => { theme.panelOpacity = v; theme.save() } }
                        SliderRow { label: "Размер шрифта"; value: theme.baseFontSize; from: 11; to: 20; stepSize: 1; decimals: 0; suffix: " px"; onMoved: (v) => { theme.baseFontSize = Math.round(v); theme.save() } }

                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: 8
                                color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1
                                Text { anchors.centerIn: parent; text: "Подложка чата"; color: "#ededed"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "chat_backdrop"; filePicker.open() } }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: 8
                                color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1
                                Text { anchors.centerIn: parent; text: "Убрать подложку"; color: "#ededed"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.chatBackdropUrl = ""; theme.chatBackdropOpacity = 0; theme.save() } }
                            }
                        }
                    }

                    // === TAB 2: PROFILE & BANNER ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 2

                        Text { text: "Баннер и фон профиля"; color: "#85858b"; font.pixelSize: 12 }
                        Row {
                            width: parent.width; spacing: 8
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: 8; color: "#ededed"
                                Text { anchors.centerIn: parent; text: "Баннер (GIF/MP4/IMG)"; color: "#141415"; font.pixelSize: 12; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "banner"; filePicker.open() } }
                            }
                            Rectangle {
                                width: (parent.width - 8) / 2; height: 34; radius: 8
                                color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1
                                Text { anchors.centerIn: parent; text: "Фон карточки"; color: "#ededed"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { filePicker.targetField = "profile_bg"; filePicker.open() } }
                            }
                        }

                        Text { text: "Цвет карточки (вместо голубого)"; color: "#85858b"; font.pixelSize: 12 }
                        Row {
                            spacing: 8
                            Repeater {
                                model: ["#1c1c1f", "#27272a", "#2b2530", "#1f2933", "#24302a", "#302428"]
                                Rectangle {
                                    required property string modelData
                                    width: 28; height: 28; radius: 6
                                    color: modelData
                                    border.color: theme.myProfileBgColor === modelData ? "#ededed" : Qt.rgba(1, 1, 1, 0.14)
                                    border.width: theme.myProfileBgColor === modelData ? 1.5 : 1
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { theme.myProfileBgColor = modelData; theme.save() } }
                                }
                            }
                        }

                        SliderRow { label: "Непрозрачность карточки"; value: theme.myProfileBgOpacity; from: 0.1; to: 1.0; stepSize: 0.01; onMoved: (v) => { theme.myProfileBgOpacity = v; theme.save() } }

                        Text { text: "Трек в профиле"; color: "#85858b"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 10; text: theme.myTrackTitle; color: "#ededed"; placeholderText: "deftones-sl.."
                            onTextEdited: { theme.myTrackTitle = text; theme.save() }
                            background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1 }
                        }

                        Text { text: "Бейдж / баланс"; color: "#85858b"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 10; text: theme.myCustomBadgeText; color: "#ededed"; placeholderText: "баланс: 7.4 gram"
                            onTextEdited: { theme.myCustomBadgeText = text; theme.save() }
                            background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1 }
                        }

                        Text { text: "Статус рядом с именем"; color: "#85858b"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 10; text: theme.myStatusEmoji; color: "#ededed"
                            onTextEdited: { theme.myStatusEmoji = text; theme.save() }
                            background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1 }
                        }

                        Text { text: "Описание профиля"; color: "#85858b"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 10; text: theme.myBioText; color: "#ededed"
                            onTextEdited: { theme.myBioText = text; theme.save() }
                            background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1 }
                        }

                        Rectangle {
                            width: parent.width; height: 38; radius: 8; color: "#ededed"
                            Text { anchors.centerIn: parent; text: "Опубликовать профиль"; color: "#141415"; font.pixelSize: 13; font.weight: Font.Medium }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var m = theme.myProfileCustomizationMap(tg.me.id || 0, tg.me.username || "", tg.me.display_name || "")
                                    syncClient.pushMyProfile(tg.me.id || 0, m)
                                }
                            }
                        }
                    }

                    // === TAB 3: SYNC & PERFORMANCE ===
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.activeTab === 3

                        Text { text: "Сервер синхронизации"; color: "#85858b"; font.pixelSize: 12 }
                        TextField {
                            width: parent.width; height: 36; leftPadding: 10; text: theme.syncServerUrl; color: "#ededed"; font.family: "monospace"; font.pixelSize: 12
                            placeholderText: "http://127.0.0.1:8787"
                            onEditingFinished: { theme.syncServerUrl = text; theme.save() }
                            background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1 }
                        }
                        Row {
                            spacing: 8
                            Rectangle {
                                width: 6; height: 6; radius: 3
                                color: syncClient.connected ? "#4cc38a" : "#78787f"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: syncClient.connected ? "Подключён" : "Не подключён"
                                color: "#a1a1a6"; font.pixelSize: 12
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
                        CheckBox {
                            checked: theme.animationsEnabled
                            text: "Анимации и живые обои"
                            palette.windowText: "#ededed"
                            onToggled: { theme.animationsEnabled = checked; theme.save() }
                        }
                        CheckBox {
                            checked: theme.globalBlurEnabled
                            text: "Размытие фона на GPU"
                            palette.windowText: "#ededed"
                            onToggled: { theme.globalBlurEnabled = checked; theme.save() }
                        }

                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
                        Text { text: "Производительность"; color: "#85858b"; font.pixelSize: 12 }
                        Rectangle {
                            width: parent.width
                            height: 104
                            radius: 8
                            color: "#111113"
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1
                            Column {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6
                                Item { width: parent.width; height: 16; Text { text: "Рендерер"; color: "#85858b"; font.pixelSize: 12 } Text { anchors.right: parent.right; text: perf.rhiBackend; color: "#ededed"; font.family: "monospace"; font.pixelSize: 12 } }
                                Item { width: parent.width; height: 16; Text { text: "Память (RSS)"; color: "#85858b"; font.pixelSize: 12 } Text { anchors.right: parent.right; text: perf.rssMb.toFixed(1) + " MB"; color: "#ededed"; font.family: "monospace"; font.pixelSize: 12 } }
                                Item { width: parent.width; height: 16; Text { text: "Старт"; color: "#85858b"; font.pixelSize: 12 } Text { anchors.right: parent.right; text: perf.startupMs.toFixed(0) + " ms"; color: "#ededed"; font.family: "monospace"; font.pixelSize: 12 } }
                                Item { width: parent.width; height: 16; Text { text: "Кадры"; color: "#85858b"; font.pixelSize: 12 } Text { anchors.right: parent.right; text: perf.fps.toFixed(1) + " FPS · " + perf.frameMsP95.toFixed(1) + " ms"; color: "#ededed"; font.family: "monospace"; font.pixelSize: 12 } }
                            }
                        }

                        Rectangle {
                            width: parent.width; height: 36; radius: 8
                            color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: tg.previewMode ? "Перейти ко входу в Telegram" : "Выйти из аккаунта"
                                color: "#ededed"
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
