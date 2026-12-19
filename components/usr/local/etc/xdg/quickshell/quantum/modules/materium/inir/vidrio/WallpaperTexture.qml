import QtQuick

Item {
    id: frame

    required property url wallpaper
    property bool active: false
    readonly property alias texture: sample
    readonly property bool ready: active && photo.status === Image.Ready
    visible: false

    Image {
        id: photo
        anchors.fill: parent
        visible: false
        source: frame.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    ShaderEffectSource {
        id: sample
        visible: false
        sourceItem: frame.active ? photo : null
        mipmap: true
        smooth: true
    }
}
