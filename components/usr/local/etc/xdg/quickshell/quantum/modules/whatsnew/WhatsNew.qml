import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.components

// Novedades: después de actualizar Quantum a una versión nueva, al volver a encender el PC
// aparece una vez con lo nuevo de esa versión. En una instalación nueva no sale (ya está la bienvenida).
// Para probar: qs -c quantum ipc call whatsnew open
PanelWindow {
    id: win

    property bool open: false
    property real progress: 0
    property string version: ""

    // lo nuevo de cada versión (la primera línea es la más importante)
    readonly property var notes: ({
        "2.9": [
            { i: "zoom_in", t: I18n.t("Nuevas animaciones de ventanas"), d: I18n.t("Las ventanas crecen al abrirse y se contraen al cerrarse.") },
            { i: "dark_mode", t: "Lunarium", d: I18n.t("Un escritorio orbital con satélites, controles y lanzador de aplicaciones.") },
            { i: "desktop_windows", t: "Winztum", d: I18n.t("AeroShell nativo en gráficas compatibles, con una ruta de arranque alternativa para el Live.") },
            { i: "update", t: I18n.t("Actualizaciones firmadas"), d: I18n.t("Prepara las actualizaciones del escritorio y aplícalas al reiniciar.") }
        ],
        "2.0": [
            { i: "android", t: I18n.t("Andrómeda"), d: I18n.t("Tus apps y juegos de Android en el PC: desde Explorar, con Aurora Store o con doble clic en un .apk.") },
            { i: "widgets", t: I18n.t("Widgets en el escritorio"), d: I18n.t("Reloj, clima, notas y uso del PC sobre tu fondo. Agrégalos con clic derecho en el escritorio.") },
            { i: "sports_esports", t: I18n.t("Controles en Fotón"), d: I18n.t("Prueba los botones y la vibración de tu control y mira cuánta batería le queda.") },
            { i: "self_improvement", t: I18n.t("Modos"), d: I18n.t("Relajación, Concentración, Noche o los tuyos: cambian varias cosas a la vez, como en el celular.") },
            { i: "security", t: I18n.t("Antivirus"), d: I18n.t("Analiza tus descargas y documentos desde Centro Quantum → Sistema.") },
            { i: "translate", t: I18n.t("Português (Brasil)"), d: I18n.t("Quantum ahora también habla portugués.") },
            { i: "lock_clock", t: I18n.t("Bloqueo automático"), d: I18n.t("Elige a los cuántos minutos se bloquea el PC y se apaga la pantalla.") },
            { i: "keyboard", t: I18n.t("Luz del teclado"), d: I18n.t("Enciéndela o cambia su brillo desde el panel rápido.") }
        ]
    })
    readonly property var items: notes[version] ?? []
    readonly property string codename: ({ "2.0": "Pulsar", "2.9": "Pulsar" })[version] ?? ""

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quantum-whatsnew"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    onOpenChanged: {
        anim.to = open ? 1 : 0;
        anim.duration = open ? 650 : 240;
        anim.easing.type = open ? Easing.OutCubic : Easing.InCubic;
        anim.restart();
    }
    NumberAnimation { id: anim; target: win; property: "progress" }
    function stage(i: int): real { return Math.max(0, Math.min(1, (progress - 0.1 - i * 0.06) / 0.5)); }

    function show(): void { if (items.length) open = true; }
    function done(): void { Settings.setUi("lastVersion", version); open = false; }

    // versión instalada y si ya se reinició desde que se actualizó (el PC encendió después de que cambió os-release)
    Process {
        running: true
        command: ["sh", "-c", "f=${QUANTUM_OS_RELEASE:-/usr/local/share/quantum/os-release}; . \"$f\"; b=$(/sbin/sysctl -n kern.boottime | /usr/bin/awk -F'[, ]+' '{print $4}'); m=$(/usr/bin/stat -f %m \"$f\"); "
                  + "echo \"$VERSION_ID $([ \"$b\" -gt \"$m\" ] && echo reiniciado || echo pendiente)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(" ");
                win.version = p[0] ?? "";
                const last = Settings.ui.lastVersion ?? "";
                if (!win.version || last === win.version)
                    return;
                // instalación nueva (la bienvenida dejó «fresh») o versión sin novedades: se anota y listo
                if (last === "fresh" || !win.items.length) { Settings.setUi("lastVersion", win.version); return; }
                if (p[1] === "reiniciado") openTimer.start();
            }
        }
    }
    Timer { id: openTimer; interval: 2500; onTriggered: win.show() }

    Component.onCompleted: Shell.whatsNew = win
    Component.onDestruction: if (Shell.whatsNew === win) Shell.whatsNew = null

    // ---------------------------------------------------------------- fondo
    Rectangle { anchors.fill: parent; color: Qt.rgba(0.03, 0.03, 0.06, 0.62); opacity: win.progress }
    MouseArea { anchors.fill: parent; enabled: win.open }

    Item {
        anchors.fill: parent
        focus: win.open
        Keys.onEscapePressed: win.done()
        Keys.onReturnPressed: win.done()
    }

    // ---------------------------------------------------------------- tarjeta
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 1040)
        height: Math.min(parent.height - 80, body.implicitHeight + 88)
        radius: 34
        color: Theme.panelBase
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.08)
        opacity: win.stage(0)
        scale: 0.94 + 0.06 * win.stage(0)
        transform: Translate { y: (1 - win.stage(0)) * 30 }

        ColumnLayout {
            id: body
            anchors.fill: parent
            anchors.margins: 44
            spacing: 26

            // cabecera
            RowLayout {
                Layout.fillWidth: true
                spacing: 22
                opacity: win.stage(1)
                Image {
                    source: Qt.resolvedUrl("../../assets/pulsar.svg")
                    sourceSize: Qt.size(160, 160)
                    Layout.preferredWidth: 80; Layout.preferredHeight: 80
                    visible: status === Image.Ready
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Txt { text: I18n.t("Novedades"); color: Theme.fgMuted; font.pixelSize: Theme.textNormal; font.weight: Font.DemiBold; font.letterSpacing: 2 }
                    Txt { text: "QuantumBSD " + win.version + (win.codename ? "  «" + win.codename + "»" : ""); font.pixelSize: 40; font.weight: Font.Black }
                    Txt { text: I18n.t("Esto es lo nuevo. Ya está todo listo para usar."); color: Theme.fgMuted; font.pixelSize: Theme.textNormal + 1 }
                }
            }

            // lo nuevo
            GridLayout {
                Layout.fillWidth: true
                columns: card.width > 860 ? 2 : 1
                columnSpacing: 16; rowSpacing: 16
                Repeater {
                    model: win.items
                    Rectangle {
                        id: it
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitHeight: 86
                        radius: 22
                        color: Theme.surfaceHigh
                        opacity: win.stage(2 + index * 0.6)
                        transform: Translate { y: (1 - win.stage(2 + it.index * 0.6)) * 16 }
                        RowLayout {
                            anchors.fill: parent; anchors.margins: 16
                            spacing: 16
                            Rectangle {
                                implicitWidth: 52; implicitHeight: 52; radius: 16
                                color: it.index === 0 ? Theme.primary : Theme.alpha(Theme.primary, 0.14)
                                Icon { anchors.centerIn: parent; text: it.modelData.i; size: 26; fill: 1; color: it.index === 0 ? Theme.primaryFg : Theme.primary }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                Txt { Layout.fillWidth: true; text: it.modelData.t; font.weight: Font.Bold; font.pixelSize: Theme.textNormal + 2 }
                                Txt { Layout.fillWidth: true; text: it.modelData.d; color: Theme.fgMuted; font.pixelSize: Theme.textSmall + 1; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                opacity: win.stage(4)
                Txt { Layout.fillWidth: true; text: I18n.t("Lo encuentras todo en el menú Inicio y en Personalizar."); color: Theme.fgMuted }
                PillButton { primary: true; icon: "arrow_forward"; text: I18n.t("Empezar"); onClicked: win.done() }
            }
        }
    }
}
