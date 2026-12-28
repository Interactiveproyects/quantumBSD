import QtQuick

QtObject {
    id: root
    property real currentWidth: 1920

    function s(val) {
        return Math.round(val * currentWidth / 1920)
    }
}
