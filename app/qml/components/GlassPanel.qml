import QtQuick

// Adaptive glass surface supporting BOTH:
// 1) True iOS 26 Liquid Glass (shared single-pass blurred wallpaper + GLSL optical refraction shader)
// 2) Clean matte architectural glass fallback (when liquidGlassEnabled is false)
Item {
    id: root
    property string baseColor: theme.panelColor
    property real glassOpacity: theme.panelOpacity
    property string edgeColor: theme.panelBorderColor
    property real edgeWidth: theme.panelBorderWidth
    property real radius: theme.panelRadius
    property bool liquidOverride: true
    property bool showShadow: true
    property real glassTrack: 0

    readonly property bool useLiquid: liquidOverride
        && theme.liquidGlassEnabled
        && glassOpacity > 0.02
        && typeof win !== "undefined"
        && Boolean(win && win.liquidBackdrop && win.liquidCoordItem)

    property real mappedX: 0
    property real mappedY: 0

    function refreshRect() {
        if (!root.useLiquid || !root.visible) return
        var pt = root.mapToItem(win.liquidCoordItem, 0, 0)
        if (Math.abs(pt.x - mappedX) > 0.25) mappedX = pt.x
        if (Math.abs(pt.y - mappedY) > 0.25) mappedY = pt.y
    }

    onXChanged: refreshRect()
    onYChanged: refreshRect()
    onWidthChanged: refreshRect()
    onHeightChanged: refreshRect()
    onVisibleChanged: if (visible) Qt.callLater(refreshRect)
    onGlassTrackChanged: refreshRect()
    onUseLiquidChanged: if (useLiquid) Qt.callLater(refreshRect)
    Component.onCompleted: Qt.callLater(refreshRect)

    Connections {
        target: typeof win !== "undefined" ? win : null
        ignoreUnknownSignals: true
        function onWidthChanged() { Qt.callLater(root.refreshRect) }
        function onHeightChanged() { Qt.callLater(root.refreshRect) }
    }
    Connections {
        target: theme
        function onChanged() { Qt.callLater(root.refreshRect) }
    }

    // Soft outer depth shadow separating Liquid Glass capsules from wallpaper
    Rectangle {
        visible: root.useLiquid && root.showShadow
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.bottomMargin: -2
        radius: root.radius
        color: "transparent"
        border.color: theme.isLight ? Qt.rgba(0.08, 0.10, 0.16, 0.10) : Qt.rgba(0, 0, 0, 0.24)
        border.width: 2
        opacity: 0.85
    }

    // True iOS 26 Liquid Glass GLSL optical refraction shader (compiled via Qt Shader Baker)
    ShaderEffect {
        id: liquidShader
        anchors.fill: parent
        visible: root.useLiquid
        supportsAtlasTextures: false
        blending: true

        property var srcTex: root.useLiquid ? win.liquidBackdrop : null
        property size itemSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
        property size sourceSize: root.useLiquid
            ? Qt.size(Math.max(1, win.liquidCoordItem.width), Math.max(1, win.liquidCoordItem.height))
            : Qt.size(1, 1)
        property vector4d sourceRectPx: Qt.vector4d(root.mappedX, root.mappedY, Math.max(1, root.width), Math.max(1, root.height))
        property real cornerRadius: Math.min(root.radius, Math.min(root.width, root.height) * 0.5)
        property real glassOpacity: root.glassOpacity
        property real highlightStrength: theme.glassHighlight
        property real refractionStrength: theme.glassRefraction
        property real isLight: theme.isLight ? 1.0 : 0.0
        property color tintColor: Qt.color(root.baseColor)

        fragmentShader: "qrc:/shaders/liquid_glass.frag.qsb"
    }

    // Clean matte fallback (used when Liquid Glass shader is turned off)
    Rectangle {
        anchors.fill: parent
        visible: !root.useLiquid
        radius: root.radius
        color: theme.colorWithAlpha(root.baseColor, root.glassOpacity)
        border.color: (root.edgeWidth > 0 && root.glassOpacity > 0.02)
            ? theme.colorWithAlpha(root.edgeColor, theme.isLight ? 0.22 : Math.min(0.16, root.glassOpacity * 0.14 + 0.04))
            : "transparent"
        border.width: root.edgeWidth
    }
}
