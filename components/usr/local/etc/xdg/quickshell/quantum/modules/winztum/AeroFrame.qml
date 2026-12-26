import QtQuick
import Quickshell

// Nine-slice rendering of the actual AeroShell Vista-Black SVG frame elements.
BorderImage {
    property string frame: "panel"
    source: Quickshell.shellDir + "/assets/winztum/aero/" + frame + ".png"
    border { top: 8; bottom: 8; left: 8; right: 8 }
    horizontalTileMode: BorderImage.Stretch
    verticalTileMode: BorderImage.Stretch
    asynchronous: true
    smooth: true
}
