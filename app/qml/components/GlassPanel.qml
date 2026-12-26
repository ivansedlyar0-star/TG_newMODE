import QtQuick

Rectangle {
    id: root
    property string baseColor: theme.panelColor
    property real glassOpacity: theme.panelOpacity
    property string edgeColor: theme.panelBorderColor
    property real edgeWidth: theme.panelBorderWidth
    property real specularAlpha: 0.14
    property bool useGradient: true

    color: useGradient ? "transparent" : theme.colorWithAlpha(baseColor, glassOpacity)
    border.color: (edgeWidth > 0 && glassOpacity > 0.02)
        ? theme.colorWithAlpha(edgeColor, Math.min(0.42, glassOpacity * 0.45 + 0.12))
        : "transparent"
    border.width: edgeWidth
    radius: theme.panelRadius
    clip: false

    // Single smooth frosted gradient — zero seam banding, zero extra FBO cost!
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        visible: root.useGradient && root.glassOpacity > 0.005
        gradient: Gradient {
            GradientStop { position: 0.0; color: theme.colorWithAlpha(root.baseColor, Math.min(1.0, root.glassOpacity + 0.08)) }
            GradientStop { position: 0.42; color: theme.colorWithAlpha(root.baseColor, root.glassOpacity) }
            GradientStop { position: 1.0; color: theme.colorWithAlpha(root.baseColor, Math.max(0.0, root.glassOpacity - 0.06)) }
        }
    }

    // Ultra-subtle inner top rim highlight line
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Math.min(parent.width * 0.25, Math.max(12, root.radius * 0.65))
        anchors.rightMargin: Math.min(parent.width * 0.25, Math.max(12, root.radius * 0.65))
        anchors.topMargin: Math.max(1, root.edgeWidth)
        height: 1
        radius: 0.5
        visible: root.glassOpacity > 0.05 && root.specularAlpha > 0.01
        color: Qt.rgba(1, 1, 1, Math.min(0.55, root.specularAlpha * 2.0))
    }
}
