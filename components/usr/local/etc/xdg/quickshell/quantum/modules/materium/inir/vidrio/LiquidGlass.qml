import QtQuick

// Uses the iNiR Liquid Glass shader with Quantum's wallpaper and surface coordinates.
ShaderEffect {
    id: glass

    required property Item textureSource
    required property bool textureReady
    required property point position
    required property size screenSize
    required property real radius
    required property color surface
    required property color highlight
    required property bool light
    property real amount: 1

    readonly property var behind: textureSource
    readonly property vector4d box: Qt.vector4d(width, height, 1 / Math.max(0.5, Screen.devicePixelRatio), 64)
    readonly property vector4d radii: Qt.vector4d(radius, radius, radius, radius)
    readonly property vector4d lens: Qt.vector4d(210 * amount, 1 - 1 / 1.52, 0.4, 0.05)
    readonly property vector4d tone: Qt.vector4d(surface.r, surface.g, surface.b,
        textureReady ? (light ? 0.40 : 0.36) : 0.96)
    readonly property vector4d rim: Qt.vector4d(highlight.r, highlight.g, highlight.b, light ? 0.22 : 0.29)
    readonly property vector4d place: Qt.vector4d(position.x, position.y, screenSize.width, screenSize.height)
    readonly property vector4d back: Qt.vector4d(textureReady ? 1 : 0, 13 * amount / 3, screenSize.width, screenSize.height)
    readonly property vector4d read: Qt.vector4d(0.35, 1, light ? 1 : 0, 0)

    fragmentShader: Qt.resolvedUrl("LiquidGlass.frag.qsb")
}
