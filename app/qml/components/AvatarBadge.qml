import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: root
    property real size: 40
    property string avatarPath: ""
    property string avatarColor: "#3a3f4b"
    property string initials: "?"
    property string ringStyle: "none" // legacy: "none" | "solid" | "glow" | "spin"
    property string ringColor: theme.accentColor
    property string framePreset: "none" // "none" | "corners" | "orbit" | "cyber" | "aurora" | "halo" | "crystal"
    property string frameUrl: ""
    property bool isModUser: false
    property bool showModDot: true

    readonly property bool hasImage: root.avatarPath.length > 0
    readonly property string resolvedFrameUrl: root.frameUrl.length > 0 ? syncClient.resolveMediaUrl(root.frameUrl) : ""
    readonly property bool hasCustomFrame: root.resolvedFrameUrl.length > 0
    readonly property bool hasPresetFrame: !hasCustomFrame && root.framePreset.length > 0 && root.framePreset !== "none"
    readonly property bool animateFrame: typeof theme !== "undefined" ? theme.animationsEnabled : true

    width: size
    height: size

    // Legacy quiet ring (only if explicitly enabled and no Steam/Discord frame overrides it)
    Rectangle {
        anchors.centerIn: parent
        width: root.size + 4
        height: width
        radius: width / 2
        visible: !root.hasCustomFrame && !root.hasPresetFrame && root.ringStyle !== "none"
        color: "transparent"
        border.width: 1.5
        border.color: theme.colorWithAlpha(root.ringColor, root.ringStyle === "glow" ? 0.72 : 0.55)
    }

    // Matte solid initials circle
    Rectangle {
        anchors.centerIn: parent
        width: root.size
        height: root.size
        radius: width / 2
        visible: !root.hasImage
        color: root.avatarColor
        Text {
            anchors.centerIn: parent
            text: root.initials
            color: "#ededed"
            font.family: theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(root.size * 0.34))
            font.weight: Font.Medium
        }
    }

    Loader {
        anchors.centerIn: parent
        width: root.size
        height: root.size
        active: root.hasImage
        sourceComponent: Item {
            anchors.fill: parent
            Rectangle {
                id: maskRect
                anchors.fill: parent
                radius: width / 2
                visible: false
                layer.enabled: true
            }
            Image {
                id: img
                anchors.fill: parent
                source: (root.avatarPath.startsWith("http") || root.avatarPath.startsWith("qrc:") || root.avatarPath.startsWith("file:"))
                    ? root.avatarPath
                    : "file://" + root.avatarPath
                visible: false
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
            }
            MultiEffect {
                source: img
                anchors.fill: parent
                visible: img.status === Image.Ready
                maskEnabled: true
                maskSource: maskRect
            }
        }
    }

    // Built-in Steam / Discord-style avatar frames drawn OVER the avatar
    Loader {
        id: presetFrameLoader
        anchors.centerIn: parent
        width: root.size * 1.32
        height: root.size * 1.32
        z: 10
        active: root.hasPresetFrame
        sourceComponent: root.framePreset === "corners" ? cornersComp
            : (root.framePreset === "orbit" ? orbitComp
            : (root.framePreset === "cyber" ? cyberComp
            : (root.framePreset === "aurora" ? auroraComp
            : (root.framePreset === "halo" ? haloComp
            : (root.framePreset === "crystal" ? crystalComp : null)))))
    }

    // Tactical corner brackets + thin rim (crisp Steam-like avatar border)
    Component {
        id: cornersComp
        Item {
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0.93, 0.93, 0.95, 0.24)
                    strokeWidth: Math.max(1.0, root.size * 0.018)
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.405; radiusY: height * 0.405
                        startAngle: 0; sweepAngle: 360
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "#d9dee8"
                    strokeWidth: Math.max(1.5, root.size * 0.028)
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: {
                            var s = width
                            var m = s * 0.09
                            var l = s * 0.21
                            return "M" + m + " " + (m + l) + "L" + m + " " + m + "L" + (m + l) + " " + m
                                 + "M" + (s - m - l) + " " + m + "L" + (s - m) + " " + m + "L" + (s - m) + " " + (m + l)
                                 + "M" + m + " " + (s - m - l) + "L" + m + " " + (s - m) + "L" + (m + l) + " " + (s - m)
                                 + "M" + (s - m - l) + " " + (s - m) + "L" + (s - m) + " " + (s - m) + "L" + (s - m) + " " + (s - m - l)
                        }
                    }
                }
            }
        }
    }

    // Discord-style tilted orbital ring with quiet orbiting node
    Component {
        id: orbitComp
        Item {
            id: orbitRoot
            property real orbitPhase: 0
            NumberAnimation on orbitPhase {
                running: root.animateFrame && root.visible && root.size >= 34
                from: 0; to: Math.PI * 2
                duration: 6200
                loops: Animation.Infinite
            }

            // Outer subtle circular frame rim
            Rectangle {
                anchors.centerIn: parent
                width: root.size + 5
                height: width
                radius: width / 2
                color: "transparent"
                border.color: Qt.rgba(0.62, 0.71, 0.86, 0.45)
                border.width: Math.max(1.2, root.size * 0.02)
            }

            Item {
                anchors.fill: parent
                rotation: -20
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.rgba(0.85, 0.89, 0.96, 0.72)
                        strokeWidth: Math.max(1.2, root.size * 0.022)
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: width / 2; centerY: height / 2
                            radiusX: width * 0.47; radiusY: height * 0.19
                            startAngle: -10; sweepAngle: 200
                        }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.rgba(0.62, 0.71, 0.86, 0.34)
                        strokeWidth: Math.max(1.0, root.size * 0.016)
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: width / 2; centerY: height / 2
                            radiusX: width * 0.47; radiusY: height * 0.19
                            startAngle: 190; sweepAngle: 160
                        }
                    }
                }
                Rectangle {
                    width: Math.max(4, root.size * 0.075)
                    height: width
                    radius: width / 2
                    color: "#ededed"
                    x: parent.width * 0.5 + Math.cos(orbitRoot.orbitPhase) * parent.width * 0.47 - width / 2
                    y: parent.height * 0.5 + Math.sin(orbitRoot.orbitPhase) * parent.height * 0.19 - height / 2
                }
            }
        }
    }

    // Beveled HUD octagon frame
    Component {
        id: cyberComp
        Item {
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "#8ea8d4"
                    strokeWidth: Math.max(1.4, root.size * 0.026)
                    joinStyle: ShapePath.BevelJoin
                    PathSvg {
                        path: {
                            var s = width
                            var p1 = s * 0.08
                            var p2 = s * 0.28
                            return "M" + p2 + " " + p1
                                 + "L" + (s - p2) + " " + p1
                                 + "L" + (s - p1) + " " + p2
                                 + "L" + (s - p1) + " " + (s - p2)
                                 + "L" + (s - p2) + " " + (s - p1)
                                 + "L" + p2 + " " + (s - p1)
                                 + "L" + p1 + " " + (s - p2)
                                 + "L" + p1 + " " + p2 + "Z"
                        }
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0.93, 0.94, 0.97, 0.55)
                    strokeWidth: Math.max(1.0, root.size * 0.018)
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.405; radiusY: height * 0.405
                        startAngle: -135; sweepAngle: 90
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0.93, 0.94, 0.97, 0.55)
                    strokeWidth: Math.max(1.0, root.size * 0.018)
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.405; radiusY: height * 0.405
                        startAngle: 45; sweepAngle: 90
                    }
                }
            }
        }
    }

    // Dual-tone subtle rotating arc ring
    Component {
        id: auroraComp
        Item {
            id: aurRoot
            RotationAnimator on rotation {
                running: root.animateFrame && root.visible && root.size >= 34
                from: 0; to: 360
                duration: 12000
                loops: Animation.Infinite
            }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(1, 1, 1, 0.14)
                    strokeWidth: Math.max(1.2, root.size * 0.022)
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.415; radiusY: height * 0.415
                        startAngle: 0; sweepAngle: 360
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "#9db4dc"
                    strokeWidth: Math.max(1.8, root.size * 0.032)
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.415; radiusY: height * 0.415
                        startAngle: -70; sweepAngle: 125
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "#b8a9d9"
                    strokeWidth: Math.max(1.8, root.size * 0.032)
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.415; radiusY: height * 0.415
                        startAngle: 110; sweepAngle: 115
                    }
                }
            }
        }
    }

    // Minimalist floating halo ellipse above the avatar
    Component {
        id: haloComp
        Item {
            Rectangle {
                anchors.centerIn: parent
                width: root.size + 6
                height: width
                radius: width / 2
                color: "transparent"
                border.color: Qt.rgba(0.91, 0.87, 0.78, 0.36)
                border.width: Math.max(1.0, root.size * 0.018)
            }
            Shape {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.02
                width: root.size * 0.86
                height: root.size * 0.24
                preferredRendererType: Shape.CurveRenderer
                rotation: -6
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "#e8dec8"
                    strokeWidth: Math.max(1.6, root.size * 0.028)
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.45; radiusY: height * 0.34
                        startAngle: 0; sweepAngle: 360
                    }
                }
            }
        }
    }

    // Faceted double ring with four diamond pips
    Component {
        id: crystalComp
        Item {
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0.86, 0.90, 0.95, 0.60)
                    strokeWidth: Math.max(1.2, root.size * 0.022)
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.415; radiusY: height * 0.415
                        startAngle: 0; sweepAngle: 360
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0.70, 0.78, 0.88, 0.28)
                    strokeWidth: Math.max(1.0, root.size * 0.014)
                    PathAngleArc {
                        centerX: width / 2; centerY: height / 2
                        radiusX: width * 0.455; radiusY: height * 0.455
                        startAngle: 0; sweepAngle: 360
                    }
                }
            }
            Repeater {
                model: [
                    { ax: 0.5, ay: 0.06 },
                    { ax: 0.94, ay: 0.5 },
                    { ax: 0.5, ay: 0.94 },
                    { ax: 0.06, ay: 0.5 }
                ]
                Rectangle {
                    required property var modelData
                    width: Math.max(4, root.size * 0.085)
                    height: width
                    x: parent.width * modelData.ax - width / 2
                    y: parent.height * modelData.ay - height / 2
                    rotation: 45
                    color: "#e6ecf5"
                    border.color: "#1c1f26"
                    border.width: 0.8
                }
            }
        }
    }

    // Custom uploaded PNG / APNG / GIF / WebP avatar decoration overlay (Steam/Discord style)
    Loader {
        anchors.centerIn: parent
        width: root.size * 1.34
        height: root.size * 1.34
        z: 12
        active: root.hasCustomFrame
        sourceComponent: AnimatedImage {
            anchors.fill: parent
            source: root.resolvedFrameUrl
            fillMode: Image.PreserveAspectFit
            playing: root.animateFrame
            asynchronous: true
            cache: true
            smooth: true
        }
    }

    // Signature quiet sync indicator dot for mod users (no glow)
    Rectangle {
        width: 8
        height: 8
        radius: 4
        z: 15
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: root.isModUser && root.showModDot
        color: theme.accentColor
        border.color: "#141415"
        border.width: 1.5
    }
}
