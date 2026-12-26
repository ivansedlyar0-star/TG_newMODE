import QtQuick
import QtQuick.Controls

// Real Telegram MTProto Login & Setup Overlay:
// 1. API ID & API Hash setup (from my.telegram.org)
// 2. Phone Number + Login Code + 2FA Cloud Password
// 3. Real Telegram QR Code Login (pure C++ QR encoder!)
// 4. Honest notice if Telegram returns SignUpRequired
// 5. Instant "Открыть студию тем (превью)" button to explore & customize immediately!
Item {
    id: root
    anchors.fill: parent
    z: 300
    visible: tg.authState !== "ready"

    // Subtle frosted veil over animated wallpaper
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.05, 0.10, 0.45)
    }

    GlassPanel {
        anchors.centerIn: parent
        width: Math.min(parent.width - 40, 440)
        height: contentCol.implicitHeight + 48
        radius: 30
        baseColor: "#1B2032"
        glassOpacity: 0.78
        edgeColor: "#FFFFFF"
        edgeWidth: 1.2

        Column {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 28
            spacing: 14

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

            Text {
                width: parent.width
                text: tg.authMessage
                color: "#DCE3F5"
                font.family: theme.fontFamily
                font.pixelSize: 13
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }

            // STEP 1: Telegram API Credentials (api_id / api_hash)
            Column {
                width: parent.width
                spacing: 10
                visible: tg.authState === "need_api"

                Text {
                    width: parent.width
                    text: "Получи бесплатные api_id и api_hash на my.telegram.org → API development tools (хранятся только локально):"
                    color: "#9AA7C7"
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                TextField {
                    id: apiIdField
                    width: parent.width
                    height: 42
                    placeholderText: "API ID (например, 12345678)"
                    text: tg.apiId > 0 ? String(tg.apiId) : ""
                    color: "#FFFFFF"
                    placeholderTextColor: "#7F8BA8"
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                }
                TextField {
                    id: apiHashField
                    width: parent.width
                    height: 42
                    placeholderText: "API Hash (32 символа)"
                    text: tg.apiHash
                    echoMode: TextInput.Password
                    color: "#FFFFFF"
                    placeholderTextColor: "#7F8BA8"
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                }
                Rectangle {
                    width: parent.width; height: 44; radius: 22
                    color: theme.accentColor
                    Text { anchors.centerIn: parent; text: "Подключиться к Telegram"; color: "#121726"; font.pixelSize: 14; font.weight: Font.DemiBold }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tg.saveApiCredentials(parseInt(apiIdField.text) || 0, apiHashField.text)
                    }
                }
            }

            // STEP 2: Phone Number or QR switch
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
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                    Keys.onReturnPressed: tg.submitPhone(phoneField.text)
                }
                Row {
                    width: parent.width; spacing: 10
                    Rectangle {
                        width: (parent.width - 10) * 0.62; height: 44; radius: 22
                        color: theme.accentColor
                        Text { anchors.centerIn: parent; text: "Получить код"; color: "#121726"; font.pixelSize: 14; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitPhone(phoneField.text) }
                    }
                    Rectangle {
                        width: (parent.width - 10) * 0.38; height: 44; radius: 22
                        color: Qt.rgba(1, 1, 1, 0.16)
                        border.color: Qt.rgba(1, 1, 1, 0.28); border.width: 1
                        Text { anchors.centerIn: parent; text: "Вход по QR"; color: "#FFFFFF"; font.pixelSize: 13 }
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
                    width: 160; height: 38; radius: 19
                    color: Qt.rgba(1, 1, 1, 0.16)
                    Text { anchors.centerIn: parent; text: "Отмена / По номеру"; color: "#FFFFFF"; font.pixelSize: 12 }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { tg.cancelQrLogin(); tg.connectTelegram() }
                    }
                }
            }

            // STEP 3: SMS / Telegram Code
            Column {
                width: parent.width; spacing: 10
                visible: tg.authState === "need_code"
                TextField {
                    id: codeField
                    width: parent.width; height: 44
                    placeholderText: "Код из Telegram (например, 12345)"
                    color: "#FFFFFF"
                    placeholderTextColor: "#7F8BA8"
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                    Keys.onReturnPressed: tg.submitCode(codeField.text)
                }
                Rectangle {
                    width: parent.width; height: 44; radius: 22
                    color: theme.accentColor
                    Text { anchors.centerIn: parent; text: "Войти"; color: "#121726"; font.pixelSize: 14; font.weight: Font.DemiBold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitCode(codeField.text) }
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
                    background: Rectangle { radius: 14; color: Qt.rgba(0, 0, 0, 0.34); border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1 }
                    Keys.onReturnPressed: tg.submitPassword(pwField.text)
                }
                Rectangle {
                    width: parent.width; height: 44; radius: 22
                    color: theme.accentColor
                    Text { anchors.centerIn: parent; text: "Подтвердить пароль"; color: "#121726"; font.pixelSize: 14; font.weight: Font.DemiBold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tg.submitPassword(pwField.text) }
                }
            }

            // Divider
            Rectangle {
                width: parent.width; height: 1
                color: Qt.rgba(1, 1, 1, 0.12)
            }

            // Instant Preview Studio Mode button (so user can inspect & tweak ALL visuals immediately!)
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
