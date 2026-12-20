import QtQuick
import Quickshell
import qs

Region {
    id: root

    property var widgets: []
    property var pieces: []
    onWidgetsChanged: {
        const interactive = widgets.filter(widget => !MateriumStart.passiveWidget(widget.configEntryName));
        while (pieces.length < interactive.length) {
            const piece = widgetHit.createObject(root);
            regions.push(piece);
            pieces.push(piece);
        }
        for (let i = 0; i < pieces.length; i++)
            pieces[i].item = interactive[i] ?? null;
    }

    property Component widgetHit: Component {
        Region {}
    }
}
