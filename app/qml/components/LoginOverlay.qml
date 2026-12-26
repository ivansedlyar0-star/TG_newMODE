import QtQuick
import QtQuick.Controls

// Sleek Telegram Web + Confirmation Code Login Overlay:
// Mode 0 (default): «TG Web + код» — user enters phone number, confirms via code sent
//                   straight to their Telegram app / Telegram Web (opens web.telegram.org
//                   in 1 click!), client fetches their own official api_id/api_hash from
//                   my.telegram.org with ZERO hardcoded keys, then logs into real MTProto!
// Mode 1: «API ID вручную» — for users who already have api_id/api_hash.
// Also supports 5-digit Telegram code, 2FA Cloud Password, real QR login, and Preview Studio!
Item {
    id: root
    property int authTab: 0 // 0: TG Web + код, 1: API ID вручную
    anchors.fill: parent
    z: 300
    visible: tg.authState !== "ready"

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.05, 0.10, 0.45)
    }

    GlassPanel {
        anchors.centerIn: parent
        width: Math.min(parent.width - 36, 456)
        height: Math.min(parent.height - 24, contentCol.implicitHeight + 38)
        radius: 28
        baseColor: "#161B2B"
        glassOpacity: 0.88
        edgeColor: "#FFFFFF"
        edgeWidth: 1.1
        specularAlpha: 0.12

        Column {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            spacing: 11

            // Header brand
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                Text { text: "◎"; color: theme.accentColor; font.pixelSize: 28; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: "RevolverTG"
                    color: "#FFFFFF"
                    font.family: theme.fontFamily
                    font.pixelSize: 24
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 48; height: 20; radius: 10
                    color: theme.colorWithAlpha(theme.accentSecondary, 0.30)
                    Text { anchors.centerIn: parent; text: "MOD"; color: theme.accentSecondary; font.pixelSize: 10; font.weight: Font.Bold }
                }
            }

            // Segmented mode switcher when credentials aren't configured yet
            Row {
                visible: tg.authState === "need_api"
                width: parent.width
                spacing: 6
                Repeater {
                    model: ["TG Web + код", "API ID вручную"]
                    Rectangle {
                        required property int index
                        required property string modelData
                        width: (parent.width - 6) / 2
                        height: 34; radius: 17
                        color: root.authTab === index ? theme.colorWithAlpha(theme.accentColor, 0.32) : Qt.rgba(1, 1, 1, 0.08)
                        border.color: root.authTab === index ? theme.accentColor : Qt.rgba(1, 1, 1, 0.14)
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: "#FFFFFF"
                            font.family: theme.fontFamily
                            font.pixelSize: 12
                            font.weight: root.authTab === index ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.authTab = index
                        }
                    }
                }
            }

            // STEP 1A: TG Web + Confirmation Code (NO manual api_id/api_hash hunting!)
            Column {
                width: parent.width
                spacing: 10
                visible: tg.authState === "need_api" && root.authTab === 0

                Text {
                    width: parent.width
                    text: webAuth.statusText.length > 0
                        ? webAuth.statusText
                        : "Введи номер Telegram — мы отправим код подтверждения через официальный my.telegram.org прямо в твой Telegram / Telegram Web и автоматически подключим клиент."
                    color: webAuth.step === "error" ? "#FFB3C1" : "#D4DCF2"
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }

                // Step progress dots
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    Rectangle {
                        width: 68; height: 4; radius: 2
                        color: theme.accentColor
                    }
                    Rectangle {
                        width: 68; height: 4; radius: 2
                        color: (webAuth.step === "code_sent" || webAuth.step === "verifying" || webAuth.step === "creating_app" || webAuth.step === "done")
                            ? theme.accentColor : Qt.rgba(1, 1, 1, 0.18)
                    }
                    Rectangle {
                        width: 68; height: 4; radius: 2
                        color: webAuth.step === "done" ? theme.accentSecondary : Qt.rgba(1, 1, 1, 0.18)
                    }
                }

                // Phone input stage
                Column {
                    width: parent.width
                    spacing: 9
                    visible: webAuth.step === "idle" || webAuth.step === "sending" || webAuth.step === "error"

                    TextField {
                        id: webPhoneField
                        width: parent.width; height: 44
                        placeholderText: "+7 999 123 45 67"
                        color: "#FFFFFF"
                        placeholderTextColor: "#7F8BA8"
                        enabled: !webAuth.busy
                        background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.36); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                        Keys.onReturnPressed: webAuth.sendConfirmationCode(webPhoneField.text)
                    }

                    Row {
                        width: parent.width; spacing: 8
                        Rectangle {
                            width: (parent.width - 8) * 0.62; height: 42; radius: 21
                            color: webAuth.busy ? theme.colorWithAlpha(theme.accentColor, 0.5) : theme.accentColor
                            Text {
                                anchors.centerIn: parent
                                text: webAuth.busy ? "Отправляем..." : "Отправить код в TG"
                                color: "#121726"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !webAuth.busy
                                cursorShape: Qt.PointingHandCursor
                                onClicked: webAuth.sendConfirmationCode(webPhoneField.text)
                            }
                        }
                        Rectangle {
                            width: (parent.width - 8) * 0.38; height: 42; radius: 21
                            color: Qt.rgba(1, 1, 1, 0.14)
                            border.color: Qt.rgba(1, 1, 1, 0.24); border.width: 1
                            Text { anchors.centerIn: parent; text: "🌐 TG Web"; color: "#FFFFFF"; font.pixelSize: 12 }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: webAuth.openTelegramWeb()
                            }
                        }
                    }

                    // Link to open my.telegram.org directly if error happens
                    Text {
                        visible: webAuth.step === "error"
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Открыть my.telegram.org/apps ↗"
                        color: theme.accentColor
                        font.pixelSize: 12
                        font.underline: true
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: webAuth.openMyTelegramPortal()
                        }
                    }
                }

                // Confirmation code input stage
                Column {
                    width: parent.width
                    spacing: 9
                    visible: webAuth.step === "code_sent" || webAuth.step === "verifying" || webAuth.step === "creating_app"

                    TextField {
                        id: webCodeField
                        width: parent.width; height: 44
                        placeholderText: "Код подтверждения из чата Telegram"
                        color: "#FFFFFF"
                        placeholderTextColor: "#7F8BA8"
                        enabled: !webAuth.busy
                        background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.36); border.color: theme.colorWithAlpha(theme.accentColor, 0.55); border.width: 1 }
                        Keys.onReturnPressed: webAuth.verifyConfirmationCode(webCodeField.text)
                    }

                    Row {
                        width: parent.width; spacing: 8
                        Rectangle {
                            width: (parent.width - 8) * 0.62; height: 42; radius: 21
                            color: webAuth.busy ? theme.colorWithAlpha(theme.accentColor, 0.5) : theme.accentColor
                            Text {
                                anchors.centerIn: parent
                                text: webAuth.busy ? "Проверяем..." : "Подтвердить код"
                                color: "#121726"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !webAuth.busy
                                cursorShape: Qt.PointingHandCursor
                                onClicked: webAuth.verifyConfirmationCode(webCodeField.text)
                            }
                        }
                        Rectangle {
                            width: (parent.width - 8) * 0.38; height: 42; radius: 21
                            color: Qt.rgba(1, 1, 1, 0.14)
                            border.color: Qt.rgba(1, 1, 1, 0.24); border.width: 1
                            Text { anchors.centerIn: parent; text: "🌐 TG Web"; color: "#FFFFFF"; font.pixelSize: 12 }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: webAuth.openTelegramWeb()
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "← Изменить номер"
                        color: "#9AA7C7"
                        font.pixelSize: 12
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: webAuth.reset()
                        }
                    }
                }
            }

            // STEP 1B: Manual API ID / API Hash (power users)
            Column {
                width: parent.width
                spacing: 10
                visible: tg.authState === "need_api" && root.authTab === 1

                Text {
                    width: parent.width
                    text: "Получи бесплатные api_id и api_hash на my.telegram.org → API development tools (хранятся только локально):"
                    color: "#9AA7C7"
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                }
                TextField {
                    id: apiIdField
                    width: parent.width; height: 42
                    placeholderText: "API ID (например, 12345678)"
                    text: tg.apiId > 0 ? String(tg.apiId) : ""
                    color: "#FFFFFF"
                    placeholderTextColor: "#7F8BA8"
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.36); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                }
                TextField {
                    id: apiHashField
                    width: parent.width; height: 42
                    placeholderText: "API Hash (32 символа)"
                    text: tg.apiHash
                    echoMode: TextInput.Password
                    color: "#FFFFFF"
                    placeholderTextColor: "#7F8BA8"
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.36); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                }
                Rectangle {
                    width: parent.width; height: 42; radius: 21
                    color: theme.accentColor
                    Text { anchors.centerIn: parent; text: "Подключиться к Telegram"; color: "#121726"; font.pixelSize: 13; font.weight: Font.DemiBold }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tg.saveApiCredentials(parseInt(apiIdField.text) || 0, apiHashField.text)
                    }
                }
            }

            // Status message for MTProto stages
            Text {
                visible: tg.authState !== "need_api"
                width: parent.width
                text: tg.authMessage
                color: "#DCE3F5"
                font.family: theme.fontFamily
                font.pixelSize: 13
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }

            // STEP 2: Phone Number or QR switch (MTProto ready)
            Column {
                width: parent.width
                spacing: 10
                visible: tg.authState === "need_phone" || tg.authState === "error" || tg.authState === "signup_required"

                TextField {
                    id: phoneField
                    width: parent.width; height: 44
                    placeholderText: "+7 999 123 45 67"
                    color: "#FFFFFF"
                    placeholderTextColor: "#7F8BA8"
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.36); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                    Keys.onReturnPressed: tg.submitPhone(phoneField.text)
                }
                Row {
                    width: parent.width; spacing: 8
                    Rectangle {
                        width: (parent.width - 8) * 0.60; height: 42; radius: 21
                        color: theme.accentColor
                        Text { anchors.centerIn: parent; text: "Получить код входа"; color: "#121726"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitPhone(phoneField.text) }
                    }
                    Rectangle {
                        width: (parent.width - 8) * 0.40; height: 42; radius: 21
                        color: Qt.rgba(1, 1, 1, 0.16)
                        border.color: Qt.rgba(1, 1, 1, 0.28); border.width: 1
                        Text { anchors.centerIn: parent; text: "Вход по QR"; color: "#FFFFFF"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.startQrLogin() }
                    }
                }
            }

            // STEP 2B: Real QR Code Display
            Column {
                width: parent.width
                spacing: 12
                visible: tg.authState === "qr_ready"

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 216; height: 216; radius: 18
                    color: "#FFFFFF"
                    Image {
                        anchors.centerIn: parent
                        width: 196; height: 196
                        source: tg.qrUrl.length > 0 ? ("image://qr/" + encodeURIComponent(tg.qrUrl)) : ""
                        smooth: false
                        cache: false
                    }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 170; height: 38; radius: 19
                    color: Qt.rgba(1, 1, 1, 0.16)
                    Text { anchors.centerIn: parent; text: "Отмена / По номеру"; color: "#FFFFFF"; font.pixelSize: 12 }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { tg.cancelQrLogin(); tg.connectTelegram() }
                    }
                }
            }

            // STEP 3: 5-digit MTProto Telegram Code
            Column {
                width: parent.width; spacing: 10
                visible: tg.authState === "need_code"
                TextField {
                    id: codeField
                    width: parent.width; height: 44
                    placeholderText: "5-значный код из Telegram / TG Web"
                    color: "#FFFFFF"
                    placeholderTextColor: "#7F8BA8"
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.36); border.color: theme.colorWithAlpha(theme.accentColor, 0.55); border.width: 1 }
                    Keys.onReturnPressed: tg.submitCode(codeField.text)
                }
                Row {
                    width: parent.width; spacing: 8
                    Rectangle {
                        width: (parent.width - 8) * 0.62; height: 42; radius: 21
                        color: theme.accentColor
                        Text { anchors.centerIn: parent; text: "Войти"; color: "#121726"; font.pixelSize: 14; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitCode(codeField.text) }
                    }
                    Rectangle {
                        width: (parent.width - 8) * 0.38; height: 42; radius: 21
                        color: Qt.rgba(1, 1, 1, 0.14)
                        border.color: Qt.rgba(1, 1, 1, 0.24); border.width: 1
                        Text { anchors.centerIn: parent; text: "🌐 TG Web"; color: "#FFFFFF"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: webAuth.openTelegramWeb() }
                    }
                }
            }

            // STEP 4: 2FA Cloud Password
            Column {
                width: parent.width; spacing: 10
                visible: tg.authState === "need_password"
                Text {
                    visible: tg.authHint.length > 0
                    text: "Подсказка: " + tg.authHint
                    color: "#BAC6E3"
                    font.pixelSize: 12
                }
                TextField {
                    id: pwField
                    width: parent.width; height: 44
                    placeholderText: "Облачный пароль 2FA"
                    echoMode: TextInput.Password
                    color: "#FFFFFF"
                    placeholderTextColor: "#7F8BA8"
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.36); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                    Keys.onReturnPressed: tg.submitPassword(pwField.text)
                }
                Rectangle {
                    width: parent.width; height: 42; radius: 21
                    color: theme.accentColor
                    Text { anchors.centerIn: parent; text: "Подтвердить пароль"; color: "#121726"; font.pixelSize: 13; font.weight: Font.DemiBold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitPassword(pwField.text) }
                }
            }

            // Divider
            Rectangle {
                width: parent.width; height: 1
                color: Qt.rgba(1, 1, 1, 0.12)
            }

            // Preview Studio button
            Rectangle {
                width: parent.width; height: 40; radius: 20
                color: Qt.rgba(1, 1, 1, 0.10)
                border.color: theme.colorWithAlpha(theme.accentSecondary, 0.55)
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "✦ Открыть студию тем (демо-превью)"
                    color: "#FFFFFF"
                    font.family: theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tg.enterPreviewMode()
                }
            }
        }
    }
}
