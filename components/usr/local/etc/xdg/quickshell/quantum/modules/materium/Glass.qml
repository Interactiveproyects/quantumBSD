import QtQuick
import QtQuick.Effects

Item {
    id: root

    required property Item backdrop
    property real strength: 0.78
    property real radius: 23
    property color tint: Qt.rgba(0.045, 0.10, 0.10, strength > 0 ? 0.34 : 0.64)
    property color outline: Qt.rgba(0.9, 1, 0.97, 0.23)

    Loader {
        anchors.fill: parent
        active: root.visible && root.strength > 0 && root.width > 0 && root.height > 0
        sourceComponent: Item {
            ShaderEffectSource {
                id: sample
                visible: false
                sourceItem: root.backdrop
                sourceRect: {
                    let x = 0;
                    let y = 0;
                    for (let item = root; item && item !== root.backdrop.parent; item = item.parent) {
                        x += item.x;
                        y += item.y;
                    }
                    return Qt.rect(x - root.backdrop.x, y - root.backdrop.y, root.width, root.height);
                }
                textureSize: Qt.size(Math.ceil(root.width / 2), Math.ceil(root.height / 2))
            }
            Rectangle {
                id: shape
                anchors.fill: parent
                radius: root.radius
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: sample
                maskEnabled: true
                maskSource: shape
                blurEnabled: true
                blur: root.strength
                blurMax: 48
                autoPaddingEnabled: false
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        border.color: root.outline
        border.width: 1
    }
}
