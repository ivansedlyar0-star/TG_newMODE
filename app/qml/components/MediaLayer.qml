import QtQuick
import QtQuick.Effects
import QtMultimedia

Item {
    id: root
    property string sourceUrl: ""
    property string kind: "image" // "image" | "animated" | "video" | "shader" | "none"
    property string shaderStyle: "none" // "none" | "aurora" | "sakura" | "cyber"
    property real dimOpacity: 0.0
    property real blurRadius: 0.0
    property bool active: true
    property int fillMode: Image.PreserveAspectCrop

    clip: true

    Item {
        id: mediaContent
        anchors.fill: parent

        // Static image fallback & primary renderer
        Image {
            anchors.fill: parent
            source: (root.kind === "image" && root.sourceUrl.length > 0) ? root.sourceUrl : ""
            visible: root.kind === "image" && root.sourceUrl.length > 0
            fillMode: root.fillMode
            asynchronous: true
            cache: true
            mipmap: true
            smooth: true
        }

        // Animated GIF / APNG banner or wallpaper
        AnimatedImage {
            anchors.fill: parent
            source: (root.kind === "animated" && root.sourceUrl.length > 0) ? root.sourceUrl : ""
            visible: root.kind === "animated" && root.sourceUrl.length > 0
            fillMode: root.fillMode
            playing: visible && root.active && theme.animationsEnabled
            cache: true
            asynchronous: true
            smooth: true
        }

        // Hardware-decoded MP4 / WebM animated wallpaper or profile banner
        Loader {
            anchors.fill: parent
            active: root.kind === "video" && root.sourceUrl.length > 0
            sourceComponent: Item {
                anchors.fill: parent
                MediaPlayer {
                    id: player
                    source: root.sourceUrl
                    loops: MediaPlayer.Infinite
                    audioOutput: AudioOutput { muted: true }
                    videoOutput: vidOut
                    Component.onCompleted: {
                        if (root.active && theme.animationsEnabled) play()
                    }
                }
                Connections {
                    target: root
                    function onActiveChanged() {
                        if (root.active && theme.animationsEnabled) player.play()
                        else player.pause()
                    }
                }
                VideoOutput {
                    id: vidOut
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectCrop
                }
            }
        }

        // Procedural lightweight GPU-friendly animated wallpapers (0 KB asset overhead!)
        Rectangle {
            anchors.fill: parent
            visible: root.shaderStyle === "aurora" || (root.kind === "shader" && root.shaderStyle === "none")
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0B0E1A" }
                GradientStop { position: 0.55; color: "#151930" }
                GradientStop { position: 1.0; color: "#0E1624" }
            }

            property real t: 0
            NumberAnimation on t {
                running: parent.visible && root.active && theme.animationsEnabled
                from: 0; to: Math.PI * 2; duration: 18000; loops: Animation.Infinite
            }

            Rectangle {
                width: parent.width * 0.72; height: width
                radius: width / 2
                x: parent.width * 0.1 + Math.sin(parent.t) * 90
                y: parent.height * -0.15 + Math.cos(parent.t * 0.7) * 50
                opacity: 0.42
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#6A5CFF" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Rectangle {
                width: parent.width * 0.65; height: width
                radius: width / 2
                x: parent.width * 0.35 + Math.cos(parent.t * 0.8) * 110
                y: parent.height * 0.25 + Math.sin(parent.t) * 65
                opacity: 0.36
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#2DE2C6" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Rectangle {
                width: parent.width * 0.52; height: width
                radius: width / 2
                x: parent.width * 0.0 + Math.cos(parent.t * 1.1) * 70
                y: parent.height * 0.45 + Math.sin(parent.t * 0.9) * 40
                opacity: 0.28
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#FF5CB8" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        // Cyber grid procedural theme
        Rectangle {
            anchors.fill: parent
            visible: root.shaderStyle === "cyber"
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0D071A" }
                GradientStop { position: 0.52; color: "#1A0E33" }
                GradientStop { position: 1.0; color: "#2D1245" }
            }
            Canvas {
                id: cyberCanvas
                anchors.fill: parent
                property real phase: 0
                NumberAnimation on phase {
                    running: cyberCanvas.visible && root.active && theme.animationsEnabled
                    from: 0; to: 1; duration: 6000; loops: Animation.Infinite
                }
                onPhaseChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    var horizon = height * 0.55
                    ctx.strokeStyle = "rgba(0, 245, 212, 0.22)"
                    ctx.lineWidth = 1
                    for (var i = -12; i <= 12; i++) {
                        ctx.beginPath()
                        ctx.moveTo(width / 2 + i * 28, horizon)
                        ctx.lineTo(width / 2 + i * 180, height)
                        ctx.stroke()
                    }
                    ctx.strokeStyle = "rgba(255, 79, 163, 0.26)"
                    for (var j = 0; j < 10; j++) {
                        var p = (j + phase) / 10
                        var y = horizon + Math.pow(p, 2.2) * (height - horizon)
                        ctx.beginPath()
                        ctx.moveTo(0, y)
                        ctx.lineTo(width, y)
                        ctx.stroke()
                    }
                }
            }
        }

        // Soft drifting sakura petals overlay on top of Sakura wallpaper
        Item {
            anchors.fill: parent
            visible: root.shaderStyle === "sakura" && theme.animationsEnabled && root.active
            Repeater {
                model: 14
                Rectangle {
                    id: petal
                    property real seed: index * 1.73
                    width: 8 + (index % 4) * 3
                    height: width * 0.62
                    radius: height / 2
                    rotation: 25 + drift * 220
                    color: (index % 3 === 0) ? "#B8F7FF" : "#FFC2E2"
                    opacity: 0.68
                    property real drift: 0
                    NumberAnimation on drift {
                        running: petal.visible
                        from: (index * 0.09) % 1.0
                        to: ((index * 0.09) % 1.0) + 1.0
                        duration: 9000 + (index % 5) * 1800
                        loops: Animation.Infinite
                    }
                    x: ((seed * 197) % Math.max(100, root.width)) + Math.sin(drift * 6.28 + seed) * 55
                    y: ((drift % 1.0) * (root.height + 60)) - 30
                }
            }
        }
    }

    // Optional GPU blur on background wallpaper itself
    MultiEffect {
        source: mediaContent
        anchors.fill: mediaContent
        visible: root.blurRadius > 0.5 && theme.globalBlurEnabled
        blurEnabled: visible
        blur: Math.min(1.0, root.blurRadius / 48.0)
        blurMax: 48
        autoPaddingEnabled: false
    }

    // Dimming scrim
    Rectangle {
        anchors.fill: parent
        color: "#090B14"
        opacity: root.dimOpacity
        visible: root.dimOpacity > 0.001
    }
}
