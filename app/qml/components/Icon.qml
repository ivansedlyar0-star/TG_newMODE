import QtQuick
import QtQuick.Shapes

// Single monochrome line icon set (Lucide-inspired, uniform 1.5 stroke, round caps/joins).
// Replaces all emoji icons across UI chrome (per unslop by @heydamir, CC BY 4.0).
Item {
    id: root
    property string name: ""
    property color color: "#a1a1a6"
    property real size: 16
    property real strokeWidth: 1.5

    width: size
    height: size
    implicitWidth: size
    implicitHeight: size

    readonly property var paths: ({
        "menu":         "M4 6h16M4 12h16M4 18h16",
        "search":       "M11 4a7 7 0 1 0 0 14a7 7 0 0 0 0-14zM20 20l-3.5-3.5",
        "settings":     "M12 9a3 3 0 1 0 0 6a3 3 0 0 0 0-6zM19.4 15a1.6 1.6 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.6 1.6 0 0 0-1.8-.3a1.6 1.6 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.6 1.6 0 0 0-1-1.5a1.6 1.6 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.6 1.6 0 0 0 .3-1.8a1.6 1.6 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.6 1.6 0 0 0 1.5-1a1.6 1.6 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.6 1.6 0 0 0 1.8.3h.1a1.6 1.6 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.6 1.6 0 0 0 1 1.5a1.6 1.6 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.6 1.6 0 0 0-.3 1.8v.1a1.6 1.6 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.6 1.6 0 0 0-1.5 1z",
        "revolver":     "M12 3a9 9 0 1 0 0 18a9 9 0 0 0 0-18zM12 8a4 4 0 1 0 0 8a4 4 0 0 0 0-8zM12 3v3M12 18v3M3 12h3M18 12h3",
        "list":         "M9 6h11M9 12h11M9 18h11M4 6h.01M4 12h.01M4 18h.01",
        "close":        "M18 6L6 18M6 6l12 12",
        "send":         "M22 2L11 13M22 2l-7 20l-4-9l-9-4l20-7z",
        "paperclip":    "M21.4 11.1l-8.5 8.5a5 5 0 0 1-7.1-7.1l8.5-8.5a3 3 0 1 1 4.2 4.2l-8.5 8.5a1 1 0 0 1-1.4-1.4l7.8-7.8",
        "smile":        "M12 2a10 10 0 1 0 0 20a10 10 0 0 0 0-20zM8 14s1.5 2 4 2s4-2 4-2M9 9h.01M15 9h.01",
        "mic":          "M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3zM19 10v2a7 7 0 0 1-14 0v-2M12 19v3",
        "pin":          "M12 17v5M9 10.8a2 2 0 0 1-1.1 1.8l-1.8.9A2 2 0 0 0 5 15.2V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.8a2 2 0 0 0-1.1-1.8l-1.8-.9A2 2 0 0 1 15 10.8V7a1 1 0 0 1 1-1a2 2 0 0 0 0-4H8a2 2 0 0 0 0 4a1 1 0 0 1 1 1z",
        "bookmark":     "M19 21l-7-4l-7 4V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2z",
        "reply":        "M9 14L4 9l5-5M20 20v-7a4 4 0 0 0-4-4H4",
        "check":        "M20 6L9 17l-5-5",
        "check-double": "M18 6L7 17l-5-5M22 10l-7.5 7.5L13 16",
        "globe":        "M12 2a10 10 0 1 0 0 20a10 10 0 0 0 0-20zM2 12h20M12 2a15.3 15.3 0 0 1 4 10a15.3 15.3 0 0 1-4 10a15.3 15.3 0 0 1-4-10a15.3 15.3 0 0 1 4-10z",
        "external":     "M15 3h6v6M10 14L21 3M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6",
        "upload":       "M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M17 8l-5-5l-5 5M12 3v12",
        "download":     "M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M7 10l5 5l5-5M12 15V3",
        "swatch":       "M12 2L2 7l10 5l10-5l-10-5zM2 17l10 5l10-5M2 12l10 5l10-5",
        "rotate":       "M3 12a9 9 0 1 0 3-6.7L3 8M3 3v5h5",
        "disc":         "M12 2a10 10 0 1 0 0 20a10 10 0 0 0 0-20zM12 9a3 3 0 1 0 0 6a3 3 0 0 0 0-6z",
        "image":        "M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM8.5 8.5h.01M21 15l-5-5L5 21",
        "arrow-left":   "M19 12H5M12 19l-7-7l7-7",
        "trash":        "M3 6h18M8 6V4a1 1 0 0 1 1-1h6a1 1 0 0 1 1 1v2M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6",
        "folder":       "M4 20h16a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.7-.9l-.8-1.2A2 2 0 0 0 7.9 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z",
        "verified":     "M12 2l2.4 2.1l3.2-.2l1 3.1l2.8 1.6l-1 3.1l1 3.1l-2.8 1.6l-1 3.1l-3.2-.2L12 22l-2.4-2.1l-3.2.2l-1-3.1l-2.8-1.6l1-3.1l-1-3.1l2.8-1.6l1-3.1l3.2.2zM9 12l2 2l4-4",
        "edit":         "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1l1-4Z",
        "copy":         "M9 9h10a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H9a2 2 0 0 1-2-2V11a2 2 0 0 1 2-2zM5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1",
        "plus":         "M12 5v14M5 12h14",
        "swap":         "M7 16l-4-4l4-4M3 12h18M17 8l4 4l-4 4",
        "chevron-left": "M15 18l-6-6l6-6",
        "chevron-right":"M9 18l6-6l-6-6",
        "sun":          "M12 7a5 5 0 1 0 0 10a5 5 0 0 0 0-10zM12 1v2M12 21v2M4.22 4.22l1.42 1.42M18.36 18.36l1.42 1.42M1 12h2M21 12h2M4.22 19.78l1.42-1.42M18.36 5.64l1.42-1.42",
        "moon":         "M21 12.79A9 9 0 1 1 11.21 3a7 7 0 0 0 9.79 9.79z",
        "droplet":      "M12 2.69l5.66 5.66a8 8 0 1 1-11.31 0z",
    })

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        scale: root.size / 24.0
        transformOrigin: Item.TopLeft

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: root.strokeWidth * (24.0 / Math.max(12, root.size))
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg { path: root.paths[root.name] || "" }
        }
    }
}
