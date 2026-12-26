import QtQuick

// Quiet frosted/neutral surface: depth comes from surface opacity steps and an 8% hairline.
// No hue gradients, no inner specular banding, no colored glows.
Rectangle {
    id: root
    property string baseColor: theme.panelColor
    property real glassOpacity: theme.panelOpacity
    property string edgeColor: theme.panelBorderColor
    property real edgeWidth: theme.panelBorderWidth

    color: theme.colorWithAlpha(baseColor, glassOpacity)
    border.color: (edgeWidth > 0 && glassOpacity > 0.02)
        ? theme.colorWithAlpha(edgeColor, Math.min(0.14, glassOpacity * 0.14 + 0.04))
        : "transparent"
    border.width: edgeWidth
    radius: theme.panelRadius
}
