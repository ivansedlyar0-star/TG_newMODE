import QtQuick
import QtQuick.Controls

// Quiet Graphite architectural auth sheet (following unslop by @heydamir, CC BY 4.0):
// 4px grid, nested radius (16 outer / 8 controls), off-white primary button,
// line icons, cancelable request state, zero glow/sparkle/emoji chrome.
Item {
    id: root
    property int authTab: 0 // 0: TG Web, 1: API ID
    anchors.fill: parent
    z: 300
    opacity: tg.authState !== "ready" ? 1.0 : 0.0
    visible: opacity > 0.005
    Behavior on opacity { enabled: theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.05, 0.05, 0.06, 0.62)
    }

    Rectangle {
        id: sheet
        anchors.centerIn: parent
        width: Math.min(parent.width - 32, 420)
        height: Math.min(parent.height - 32, contentCol.implicitHeight + 48)
        radius: 16
        color: Qt.rgba(0.098, 0.098, 0.106, 0.96) // #19191b
        border.color: Qt.rgba(0.93, 0.93, 0.93, 0.09)
        border.width: 1
        scale: tg.authState !== "ready" ? 1.0 : 0.97
        Behavior on scale { enabled: theme.animationsEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Column {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            spacing: 16

            // Wordmark — flat geometric ring mark + product name in medium weight, no badges
            Row {
                spacing: 10
                Rectangle {
                    width: 24; height: 24; radius: 12
                    color: "transparent"
                    border.color: "#ededed"
                    border.width: 2
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.centerIn: parent
                        width: 6; height: 6; radius: 3
                        color: "#ededed"
                    }
                }
                Text {
                    text: "RevolverTG"
                    color: "#ededed"
                    font.family: theme.fontFamily
                    font.pixelSize: 18
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Segmented tab control (nested radius: 8 outer / 6 inner)
            Rectangle {
                visible: tg.authState === "need_api"
                width: parent.width
                height: 36
                radius: 8
                color: "#111113"
                border.color: Qt.rgba(0.93, 0.93, 0.93, 0.08)
                border.width: 1

                Row {
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 4
                    Repeater {
                        model: ["Через Telegram Web", "API ID вручную"]
                        Rectangle {
                            required property int index
                            required property string modelData
                            width: (parent.width - 4) / 2
                            height: 28
                            radius: 6
                            color: root.authTab === index ? "#232325" : "transparent"
                            border.color: root.authTab === index ? Qt.rgba(0.93, 0.93, 0.93, 0.10) : "transparent"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: root.authTab === index ? "#ededed" : "#85858b"
                                font.family: theme.fontFamily
                                font.pixelSize: 12
                                font.weight: root.authTab === index ? Font.Medium : Font.Normal
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.authTab = index
                            }
                        }
                    }
                }
            }

            // === STEP 1A: Official my.telegram.org confirmation code flow ===
            Column {
                width: parent.width
                spacing: 12
                visible: tg.authState === "need_api" && root.authTab === 0

                Text {
                    width: parent.width
                    text: webAuth.statusText.length > 0
                        ? webAuth.statusText
                        : "Вход через официальный my.telegram.org. Код подтверждения придёт в чат Telegram."
                    color: webAuth.step === "error" ? "#e57376" : "#a1a1a6"
                    font.family: theme.fontFamily
                    font.pixelSize: 13
                    lineHeight: 1.35
                    wrapMode: Text.Wrap
                }

                // Step indicator — thin 2px neutral track
                Row {
                    width: parent.width
                    spacing: 8
                    Rectangle { width: (parent.width - 16) / 3; height: 2; radius: 1; color: "#ededed" }
                    Rectangle {
                        width: (parent.width - 16) / 3; height: 2; radius: 1
                        color: (webAuth.step === "code_sent" || webAuth.step === "verifying" || webAuth.step === "creating_app" || webAuth.step === "done")
                            ? "#ededed" : Qt.rgba(1, 1, 1, 0.14)
                    }
                    Rectangle {
                        width: (parent.width - 16) / 3; height: 2; radius: 1
                        color: webAuth.step === "done" ? "#ededed" : Qt.rgba(1, 1, 1, 0.14)
                    }
                }

                // Indeterminate calm loading bar while network call is active
                Rectangle {
                    visible: webAuth.busy
                    width: parent.width
                    height: 2
                    radius: 1
                    color: Qt.rgba(1, 1, 1, 0.10)
                    clip: true
                    Rectangle {
                        width: parent.width * 0.35
                        height: 2
                        radius: 1
                        color: "#ededed"
                        NumberAnimation on x {
                            running: webAuth.busy
                            from: -sheet.width * 0.35
                            to: sheet.width
                            duration: 1100
                            loops: Animation.Infinite
                        }
                    }
                }

                // Phone input
                Column {
                    width: parent.width
                    spacing: 12
                    visible: webAuth.step === "idle" || webAuth.step === "sending" || webAuth.step === "error"

                    TextField {
                        id: webPhoneField
                        width: parent.width
                        height: 40
                        leftPadding: 12
                        rightPadding: 12
                        placeholderText: "+7 999 123 45 67"
                        color: "#ededed"
                        placeholderTextColor: "#78787f"
                        font.family: "monospace"
                        font.pixelSize: 13
                        enabled: !webAuth.busy
                        background: Rectangle {
                            radius: 8
                            color: "#111113"
                            border.color: webPhoneField.activeFocus ? Qt.rgba(0.93, 0.93, 0.93, 0.28) : Qt.rgba(0.93, 0.93, 0.93, 0.10)
                            border.width: 1
                        }
                        Keys.onReturnPressed: webAuth.sendConfirmationCode(webPhoneField.text)
                    }

                    Row {
                        width: parent.width
                        spacing: 8
                        Rectangle {
                            width: parent.width - 120 - 8
                            height: 40
                            radius: 8
                            color: webAuth.busy ? "#232325" : "#ededed"
                            border.color: webAuth.busy ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: webAuth.busy ? "Отмена запроса" : "Отправить код"
                                color: webAuth.busy ? "#ededed" : "#141415"
                                font.family: theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (webAuth.busy) webAuth.cancel()
                                    else webAuth.sendConfirmationCode(webPhoneField.text)
                                }
                            }
                        }

                        Rectangle {
                            width: 120
                            height: 40
                            radius: 8
                            color: tgWebM.containsMouse ? "#2a2a2d" : "#232325"
                            border.color: Qt.rgba(0.93, 0.93, 0.93, 0.10)
                            border.width: 1
                            Row {
                                anchors.centerIn: parent
                                spacing: 8
                                Icon { name: "globe"; size: 15; color: "#a1a1a6"; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: "TG Web"
                                    color: "#ededed"
                                    font.family: theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea {
                                id: tgWebM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: webAuth.openTelegramWeb()
                            }
                        }
                    }

                    Row {
                        visible: webAuth.showPortalLink
                        spacing: 6
                        Icon { name: "external"; size: 14; color: "#a1a1a6"; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: "Открыть my.telegram.org/apps"
                            color: "#a1a1a6"
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.underline: true
                            anchors.verticalCenter: parent.verticalCenter
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: webAuth.openMyTelegramPortal()
                            }
                        }
                    }
                }

                // Code confirmation input
                Column {
                    width: parent.width
                    spacing: 12
                    visible: webAuth.step === "code_sent" || webAuth.step === "verifying" || webAuth.step === "creating_app"

                    TextField {
                        id: webCodeField
                        width: parent.width
                        height: 40
                        leftPadding: 12
                        rightPadding: 12
                        placeholderText: "Код из чата Telegram"
                        color: "#ededed"
                        placeholderTextColor: "#78787f"
                        font.family: "monospace"
                        font.pixelSize: 13
                        enabled: !webAuth.busy
                        background: Rectangle {
                            radius: 8
                            color: "#111113"
                            border.color: webCodeField.activeFocus ? Qt.rgba(0.93, 0.93, 0.93, 0.28) : Qt.rgba(0.93, 0.93, 0.93, 0.14)
                            border.width: 1
                        }
                        Keys.onReturnPressed: webAuth.verifyConfirmationCode(webCodeField.text)
                    }

                    Row {
                        width: parent.width
                        spacing: 8
                        Rectangle {
                            width: parent.width - 120 - 8
                            height: 40
                            radius: 8
                            color: webAuth.busy ? "#232325" : "#ededed"
                            Text {
                                anchors.centerIn: parent
                                text: webAuth.busy ? "Отмена" : "Подтвердить"
                                color: webAuth.busy ? "#ededed" : "#141415"
                                font.family: theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (webAuth.busy) webAuth.cancel()
                                    else webAuth.verifyConfirmationCode(webCodeField.text)
                                }
                            }
                        }
                        Rectangle {
                            width: 120
                            height: 40
                            radius: 8
                            color: "#232325"
                            border.color: Qt.rgba(0.93, 0.93, 0.93, 0.10)
                            border.width: 1
                            Row {
                                anchors.centerIn: parent
                                spacing: 8
                                Icon { name: "globe"; size: 15; color: "#a1a1a6"; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "TG Web"; color: "#ededed"; font.pixelSize: 13; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: webAuth.openTelegramWeb() }
                        }
                    }

                    Row {
                        spacing: 6
                        Icon { name: "arrow-left"; size: 14; color: "#85858b"; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: "Изменить номер"
                            color: "#85858b"
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: webAuth.reset() }
                        }
                    }
                }
            }

            // === STEP 1B: Manual API ID / Hash ===
            Column {
                width: parent.width
                spacing: 12
                visible: tg.authState === "need_api" && root.authTab === 1

                Text {
                    width: parent.width
                    text: "Ключи с my.telegram.org сохраняются только локально."
                    color: "#a1a1a6"
                    font.family: theme.fontFamily
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
                TextField {
                    id: apiIdField
                    width: parent.width; height: 40; leftPadding: 12; rightPadding: 12
                    placeholderText: "API ID"
                    text: tg.apiId > 0 ? String(tg.apiId) : ""
                    color: "#ededed"; placeholderTextColor: "#78787f"
                    font.family: "monospace"; font.pixelSize: 13
                    background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(0.93, 0.93, 0.93, 0.10); border.width: 1 }
                }
                TextField {
                    id: apiHashField
                    width: parent.width; height: 40; leftPadding: 12; rightPadding: 12
                    placeholderText: "API Hash"
                    text: tg.apiHash
                    echoMode: TextInput.Password
                    color: "#ededed"; placeholderTextColor: "#78787f"
                    font.family: "monospace"; font.pixelSize: 13
                    background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(0.93, 0.93, 0.93, 0.10); border.width: 1 }
                }
                Rectangle {
                    width: parent.width; height: 40; radius: 8
                    color: "#ededed"
                    Text { anchors.centerIn: parent; text: "Подключиться"; color: "#141415"; font.pixelSize: 13; font.weight: Font.Medium }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: tg.saveApiCredentials(parseInt(apiIdField.text) || 0, apiHashField.text)
                    }
                }
            }

            // Status line for MTProto steps
            Text {
                visible: tg.authState !== "need_api"
                width: parent.width
                text: tg.authMessage
                color: tg.authState === "error" ? "#e57376" : "#a1a1a6"
                font.family: theme.fontFamily
                font.pixelSize: 13
                wrapMode: Text.Wrap
            }

            // Connecting progress bar + cancel back to API setup
            Column {
                width: parent.width
                spacing: 12
                visible: tg.authState === "connecting"

                Rectangle {
                    width: parent.width; height: 2; radius: 1
                    color: Qt.rgba(1, 1, 1, 0.10); clip: true
                    Rectangle {
                        width: parent.width * 0.35; height: 2; radius: 1; color: "#ededed"
                        NumberAnimation on x { running: tg.authState === "connecting"; from: -140; to: 420; duration: 1100; loops: Animation.Infinite }
                    }
                }
                Rectangle {
                    width: 120; height: 36; radius: 8
                    color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                    Text { anchors.centerIn: parent; text: "Назад"; color: "#ededed"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.exitPreviewMode() }
                }
            }

            // === STEP 2: Phone or QR ===
            Column {
                width: parent.width; spacing: 12
                visible: tg.authState === "need_phone" || tg.authState === "error" || tg.authState === "signup_required"

                TextField {
                    id: phoneField
                    width: parent.width; height: 40; leftPadding: 12; rightPadding: 12
                    placeholderText: "+7 999 123 45 67"
                    color: "#ededed"; placeholderTextColor: "#78787f"
                    font.family: "monospace"; font.pixelSize: 13
                    background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(0.93, 0.93, 0.93, 0.10); border.width: 1 }
                    Keys.onReturnPressed: tg.submitPhone(phoneField.text)
                }
                Row {
                    width: parent.width; spacing: 8
                    Rectangle {
                        width: parent.width - 116 - 8; height: 40; radius: 8
                        color: "#ededed"
                        Text { anchors.centerIn: parent; text: "Получить код"; color: "#141415"; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitPhone(phoneField.text) }
                    }
                    Rectangle {
                        width: 116; height: 40; radius: 8
                        color: "#232325"; border.color: Qt.rgba(0.93, 0.93, 0.93, 0.10); border.width: 1
                        Text { anchors.centerIn: parent; text: "QR-код"; color: "#ededed"; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.startQrLogin() }
                    }
                }
            }

            // === STEP 2B: QR ===
            Column {
                width: parent.width; spacing: 12
                visible: tg.authState === "qr_ready"
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 204; height: 204; radius: 12; color: "#ffffff"
                    Image {
                        anchors.centerIn: parent
                        width: 184; height: 184
                        source: tg.qrUrl.length > 0 ? ("image://qr/" + encodeURIComponent(tg.qrUrl)) : ""
                        smooth: false; cache: false
                    }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 160; height: 36; radius: 8
                    color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                    Text { anchors.centerIn: parent; text: "Вход по номеру"; color: "#ededed"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { tg.cancelQrLogin(); tg.connectTelegram() } }
                }
            }

            // === STEP 3: 5-digit Code ===
            Column {
                width: parent.width; spacing: 12
                visible: tg.authState === "need_code"
                TextField {
                    id: codeField
                    width: parent.width; height: 40; leftPadding: 12; rightPadding: 12
                    placeholderText: "Код из Telegram"
                    color: "#ededed"; placeholderTextColor: "#78787f"
                    font.family: "monospace"; font.pixelSize: 14
                    background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(0.93, 0.93, 0.93, 0.18); border.width: 1 }
                    Keys.onReturnPressed: tg.submitCode(codeField.text)
                }
                Row {
                    width: parent.width; spacing: 8
                    Rectangle {
                        width: parent.width - 120 - 8; height: 40; radius: 8; color: "#ededed"
                        Text { anchors.centerIn: parent; text: "Войти"; color: "#141415"; font.pixelSize: 13; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitCode(codeField.text) }
                    }
                    Rectangle {
                        width: 120; height: 40; radius: 8
                        color: "#232325"; border.color: Qt.rgba(1, 1, 1, 0.10); border.width: 1
                        Row {
                            anchors.centerIn: parent; spacing: 8
                            Icon { name: "globe"; size: 15; color: "#a1a1a6"; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "TG Web"; color: "#ededed"; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: webAuth.openTelegramWeb() }
                    }
                }
            }

            // === STEP 4: 2FA ===
            Column {
                width: parent.width; spacing: 12
                visible: tg.authState === "need_password"
                Text {
                    visible: tg.authHint.length > 0
                    text: "Подсказка: " + tg.authHint
                    color: "#85858b"
                    font.pixelSize: 12
                }
                TextField {
                    id: pwField
                    width: parent.width; height: 40; leftPadding: 12; rightPadding: 12
                    placeholderText: "Пароль 2FA"
                    echoMode: TextInput.Password
                    color: "#ededed"; placeholderTextColor: "#78787f"
                    font.pixelSize: 13
                    background: Rectangle { radius: 8; color: "#111113"; border.color: Qt.rgba(0.93, 0.93, 0.93, 0.10); border.width: 1 }
                    Keys.onReturnPressed: tg.submitPassword(pwField.text)
                }
                Rectangle {
                    width: parent.width; height: 40; radius: 8; color: "#ededed"
                    Text { anchors.centerIn: parent; text: "Подтвердить"; color: "#141415"; font.pixelSize: 13; font.weight: Font.Medium }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitPassword(pwField.text) }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Qt.rgba(0.93, 0.93, 0.93, 0.08)
            }

            // Quiet secondary text link to open Theme Studio preview
            Item {
                width: parent.width
                height: 24
                Text {
                    anchors.centerIn: parent
                    text: "Открыть превью тем"
                    color: prevM.containsMouse ? "#ededed" : "#85858b"
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: prevM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tg.enterPreviewMode()
                }
            }
        }
    }
}
