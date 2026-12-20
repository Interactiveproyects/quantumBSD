import QtQuick
import qs
import qs.modules.common
import qs.modules.common.widgets

GlassBackground {
    id: plate

    property bool backdropAllowed: true
    property real strength: MateriumStart.glassStrength
    followWindow: true
    wallpaperBackdropEnabled: backdropAllowed && strength > 0
    forceBackdrop: wallpaperBackdropEnabled
    liquid: wallpaperBackdropEnabled
    liquidBlur: 13 * strength
    auroraTransparency: 0.64
}
