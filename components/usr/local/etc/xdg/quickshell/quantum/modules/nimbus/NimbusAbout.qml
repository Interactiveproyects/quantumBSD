import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import qs.services
import qs.components

// Acerca de: el sistema con su engranaje y el aviso de actualizaciones (el engranaje gira rápido mientras actualiza).
NimbusPage {
    id: page
    property bool updating: false
    RowLayout {
        Layout.fillWidth: true
        spacing: 24
        Gear {
            implicitWidth: 120; implicitHeight: 120
            hovered: gArea.containsMouse
            busy: page.updating
            Image { anchors.centerIn: parent; width: 64; height: 64; source: Quickshell.shellDir + "/assets/quantum-mark.svg"; sourceSize: Qt.size(128, 128)
                    layer.enabled: true; layer.effect: MultiEffect { brightness: -0.85; saturation: -1 } }
            MouseArea { id: gArea; anchors.fill: parent; hoverEnabled: true }
        }
        ColumnLayout {
            spacing: 2
            Txt { text: I18n.t("Tu sistema"); color: Nimbus.accent; font.weight: Font.Bold; font.pixelSize: Theme.textSmall }
            Txt { text: I18n.t("QuantumBSD"); color: Nimbus.fg; font.pixelSize: 34; font.weight: Font.Black }
            Txt { text: "2.9 «Pulsar» · Nimbus · " + (Quickshell.env("USER") ?? ""); color: Nimbus.muted }
        }
    }
    NimbusCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            Gear {
                implicitWidth: 52; implicitHeight: 52
                busy: page.updating
                Icon { anchors.centerIn: parent; text: Updates.count > 0 ? "download" : "check"; size: 24; color: Nimbus.accentFg }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 0
                Txt { color: Nimbus.fg; font.weight: Font.Bold; font.pixelSize: Theme.textLarge
                      text: page.updating ? I18n.t("Actualizando…") : Updates.count > 0 ? (Updates.count === 1 ? I18n.t("Hay 1 mejora lista") : I18n.t("Hay ") + Updates.count + I18n.t(" mejoras listas")) : I18n.t("Todo al día") }
                Txt { color: Nimbus.muted; font.pixelSize: Theme.textSmall
                      text: Updates.quantumCount > 0 ? Updates.quantumCount + I18n.t(" son de Quantum") : Updates.checking ? I18n.t("Revisando…") : I18n.t("Quantum se mantiene al día solo") }
            }
            Rectangle {
                visible: Updates.count > 0 && !page.updating
                implicitWidth: ubt.implicitWidth + 40; implicitHeight: 44; radius: 22
                color: uArea.containsMouse ? Qt.lighter(Nimbus.accent, 1.08) : Nimbus.accent
                scale: uArea.pressed ? 0.95 : 1
                Behavior on scale { NumberAnimation { duration: 120 } }
                Txt { id: ubt; anchors.centerIn: parent; text: I18n.t("Actualizar ahora"); color: Nimbus.accentFg; font.weight: Font.Bold }
                MouseArea { id: uArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { page.updating = true; Updates.update(); doneTimer.restart(); } }
            }
        }
    }
    Timer { id: doneTimer; interval: 8000; onTriggered: page.updating = false }
}
