import QtQuick
import QtCore

QtObject {
    id: root
    readonly property url defaultBackground: "file:///usr/local/share/backgrounds/quantum/winztum.jpg"
    readonly property string homePath: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString()
    readonly property string username: homePath.replace(/\/$/, "").split("/").pop()
    readonly property url currentBackground: preview.status === Image.Ready ? preview.source : defaultBackground
    property Image preview: Image {
        source: "file:///var/lib/quantum/login/" + encodeURIComponent(root.username) + ".jpg"
        sourceSize: Qt.size(1, 1)
        asynchronous: true
    }
}
