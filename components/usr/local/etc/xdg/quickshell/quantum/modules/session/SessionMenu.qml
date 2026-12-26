import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import Quickshell.Widgets

// Menú de apagado «Órbita» (estilo Nimbus): tu foto al centro y los cinco botones girando a su alrededor
// (bloquear, cerrar sesión, suspender, reiniciar y apagar). El elegido brilla en verde agua y su nombre va abajo.
PanelWindow {
    id: win

    readonly property bool open: Shell.sessionOpen
    property real progress: 0

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quantum-session"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.alpha(Theme.scrim, 0.62 * Math.min(1, progress))

    readonly property var actions: [
        { icon: "lock", label: I18n.t("Bloquear"), hint: I18n.t("Super + L"), say: I18n.t("Cuidaré tus cosas mientras no estás… supongo."), run: () => Shell.lock() },
        { icon: "logout", label: I18n.t("Cerrar sesión"), hint: "", say: I18n.t("Vuelve pronto… supongo."), run: () => Wm.logout() },
        { icon: "bedtime", label: "Suspender", hint: "", say: "Una siesta cortita… supongo.", run: () => Quickshell.execDetached(["quantum-session-control", "suspend"]) },
        { icon: "restart_alt", label: "Reiniciar", hint: "", say: "Ahora mismo vuelvo… supongo.", run: () => Quickshell.execDetached(["quantum-session-control", "reboot"]) },
        { icon: "power_settings_new", label: "Apagar", hint: "", say: "Hasta luego… supongo.", run: () => Quickshell.execDetached(["quantum-session-control", "poweroff"]) },
    ]
    property int current: 0
    readonly property string user: Quickshell.env("USER") ?? ""

    // abrir con rebote; cerrar rápido
    function syncOpen(): void {
        anim.to = open ? 1 : 0;
        anim.duration = open ? 620 : 200;
        anim.easing.type = open ? Easing.OutCubic : Easing.InCubic;
        anim.restart();
        if (open) { current = 0; orbit.forceActiveFocus(); Sounds.play("whoosh"); }
    }
    onOpenChanged: syncOpen()
    Component.onCompleted: if (open && !anim.running) syncOpen()   // LazyLoader: se crea ya abierto
    NumberAnimation { id: anim; target: win; property: "progress" }
    // 0 → 1 para el elemento i (el reloj es -1, los botones 0..4)
    function stage(i: int): real { return Math.max(0, Math.min(1, (progress - 0.1 - (i + 1) * 0.08) / 0.4)); }

    function run(i: int): void {
        Shell.sessionOpen = false;
        actions[i].run();
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.sessionOpen = false
    }

    readonly property color teal: "#9FE0CC"
    readonly property color pill: Qt.rgba(0.086, 0.118, 0.118, 0.94)
    readonly property real radius: Math.max(170, Math.min(250, height * 0.235))
    // un toque suave al cambiar de opción con el teclado
    function pick(i: int): void { if (i !== current) { current = i; Sounds.play("nimbus-tab"); } }

    // ------------------------------------------------------------ la órbita
    Item {
        id: orbit
        width: win.radius * 2; height: width
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -50
        focus: true
        Keys.onEscapePressed: Shell.sessionOpen = false
        Keys.onLeftPressed: win.pick((win.current + win.actions.length - 1) % win.actions.length)
        Keys.onUpPressed: win.pick((win.current + win.actions.length - 1) % win.actions.length)
        Keys.onRightPressed: win.pick((win.current + 1) % win.actions.length)
        Keys.onDownPressed: win.pick((win.current + 1) % win.actions.length)
        Keys.onReturnPressed: win.run(win.current)
        Keys.onEnterPressed: win.run(win.current)

        // el anillo: crece desde el centro al abrir y gira muy despacio (un punto de luz lo recorre)
        Rectangle {
            id: ring
            anchors.centerIn: parent
            width: parent.width * (0.55 + 0.45 * win.stage(-1)); height: width; radius: width / 2
            color: "transparent"
            border.width: 2; border.color: Theme.alpha(win.teal, 0.28)
            opacity: win.stage(-1)
            Rectangle {
                property real a: 0
                NumberAnimation on a { from: 0; to: Math.PI * 2; duration: 9000; loops: Animation.Infinite; running: win.visible }
                width: 8; height: 8; radius: 4; color: win.teal
                x: ring.width / 2 + ring.width / 2 * Math.cos(a) - 4
                y: ring.height / 2 + ring.height / 2 * Math.sin(a) - 4
                opacity: 0.8
            }
        }

        // tu foto al centro, con un halo verde agua que respira
        Item {
            id: face
            anchors.centerIn: parent
            width: Math.round(win.radius * 0.78); height: width
            scale: 0.6 + 0.4 * win.stage(-1)
            opacity: win.stage(-1)
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 1.45; height: width; radius: width / 2
                color: Theme.alpha(win.teal, 0.18)
                property real b: 0
                SequentialAnimation on b { running: win.visible; loops: Animation.Infinite
                    NumberAnimation { to: 1; duration: 1800; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0; duration: 1800; easing.type: Easing.InOutSine } }
                scale: 0.92 + 0.08 * b
            }
            ClippingRectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.surfaceHigh
                border.width: 3; border.color: Theme.alpha("white", 0.85)
                Image {
                    id: photo
                    anchors.fill: parent
                    readonly property string home: Quickshell.env("HOME") ?? ""
                    readonly property var sources: ["file://" + home + "/.face", "file:///var/lib/AccountsService/icons/" + (Quickshell.env("USER") ?? "")]
                    property int si: 0
                    source: sources[0]
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                    onStatusChanged: if (status === Image.Error) { si++; source = si < sources.length ? sources[si] : ""; }
                }
                // sin foto: el logo de Quantum
                Image {
                    visible: photo.status !== Image.Ready
                    anchors.centerIn: parent
                    width: parent.width * 0.62; height: width
                    source: Quickshell.shellDir + "/assets/quantum-mark.svg"
                    sourceSize: Qt.size(width * 2, height * 2)
                }
            }
        }

        // los cinco botones alrededor (salen del centro uno tras otro al abrir)
        Repeater {
            model: win.actions
            Item {
                id: btn
                required property var modelData
                required property int index
                readonly property bool selected: win.current === index
                readonly property real k: win.stage(index)
                readonly property real ang: (-90 + index * 360 / win.actions.length) * Math.PI / 180
                readonly property real dist: win.radius * (0.2 + 0.8 * k)
                property real bsize: selected ? 124 : 100
                width: bsize; height: bsize
                Behavior on bsize { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.8 } }
                x: orbit.width / 2 + dist * Math.cos(ang) - width / 2
                y: orbit.height / 2 + dist * Math.sin(ang) - height / 2
                opacity: k

                // brillo del elegido
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 1.7; height: width; radius: width / 2
                    color: Theme.alpha(win.teal, 0.22)
                    opacity: btn.selected ? 1 : 0
                    scale: btn.selected ? 1 : 0.6
                    Behavior on opacity { NumberAnimation { duration: 240 } }
                    Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: btn.selected ? win.teal : win.pill
                    border.width: btn.selected ? 0 : 1
                    border.color: Theme.alpha("white", ma.containsMouse ? 0.3 : 0.12)
                    Behavior on color { ColorAnimation { duration: 220 } }
                    scale: ma.pressed ? 0.92 : 1
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Icon {
                        anchors.centerIn: parent
                        text: btn.modelData.icon
                        size: Math.round(btn.width * 0.38)
                        fill: btn.selected ? 1 : 0
                        color: btn.selected ? "#0E221E" : "#E8F1EE"
                    }
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: win.current = btn.index
                    onClicked: win.run(btn.index)
                }
            }
        }
    }

    // ------------------------------------------------------------ el nombre del elegido y su frase
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: orbit.bottom
        anchors.topMargin: 64
        spacing: 10
        opacity: win.stage(5)
        transform: Translate { y: (1 - win.stage(5)) * 20 }
        Txt {
            id: label
            anchors.horizontalCenter: parent.horizontalCenter
            text: win.actions[win.current].label
            color: "white"
            font.pixelSize: 40; font.weight: Font.Bold
            // al cambiar, el nombre da un pequeño salto
            property real pop: 0
            onTextChanged: popAnim.restart()
            NumberAnimation { id: popAnim; target: label; property: "pop"; from: 1; to: 0; duration: 380; easing.type: Easing.OutCubic }
            scale: 1 + 0.08 * pop
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: win.actions[win.current].say + (win.actions[win.current].hint ? "  ·  " + win.actions[win.current].hint : "")
            color: Theme.alpha("white", 0.65)
            font.pixelSize: Theme.textLarge; font.italic: true
        }
    }

    // ayuda abajo
    Txt {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40
        text: I18n.t("← → para elegir · Enter para confirmar · Esc para volver")
        color: Theme.alpha("white", 0.45)
        opacity: win.stage(5)
    }
}
