import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.services
import qs.components
import "../materium" as Materium

// Un widget del escritorio: reloj, clima, notas o uso del PC. Se arrastra para moverlo (la posición
// se guarda como fracción de la pantalla) y con clic derecho se quita. Settings.appearance.desktopWidgets
Rectangle {
    id: w
    required property var data_           // {id, type, x, y, text}
    required property Item area
    signal menu(var data, real x, real y)

    readonly property string type: data_.type
    readonly property bool clock: type === "clock"
    width: type === "aero-clock" ? 154 : clock ? 320 : type === "notes" ? 260 : type === "sysmon" ? 270 : 290
    height: type === "aero-clock" ? 154 : clock ? 150 : type === "notes" ? 220 : type === "sysmon" ? 150 : 128
    x: Math.round((data_.x ?? 0.7) * Math.max(1, area.width - width))
    y: Math.round((data_.y ?? 0.1) * Math.max(1, area.height - height))
    radius: Theme.radius + 6
    readonly property bool clockBlur: clock && Settings.appearance.blur && Settings.appearance.glass.panels
    readonly property bool liquidGlass: !clock && Settings.appearance.blur && Settings.appearance.glass.panels
    color: clock || liquidGlass ? "transparent" : Theme.alpha(Theme.panelBase, Theme.glassOpacity("panel"))
    border.width: clock || liquidGlass ? 0 : 1
    border.color: Theme.alpha(Theme.fg, 0.08)

    Loader {
        anchors.fill: parent
        active: w.visible && w.liquidGlass
        sourceComponent: Materium.PanelGlass {
            radius: w.radius
            position: Qt.point(w.x, w.y)
            screenSize: Qt.size(w.area.width, w.area.height)
            surfaceColor: Theme.panelBase
            highlightColor: Theme.primary
        }
    }

    function save(fields: var): void {
        const list = (Settings.appearance.desktopWidgets ?? []).map(o => o.id === w.data_.id ? Object.assign({}, o, fields) : o);
        Settings.set("appearance", "desktopWidgets", list);
    }

    // mover
    DragHandler {
        id: drag
        target: w
        enabled: w.type !== "notes" || !note.activeFocus
        xAxis.minimum: 0; xAxis.maximum: w.area.width - w.width
        yAxis.minimum: 0; yAxis.maximum: w.area.height - w.height
        onActiveChanged: if (!active) w.save({ x: w.x / Math.max(1, w.area.width - w.width), y: w.y / Math.max(1, w.area.height - w.height) })
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: (p) => w.menu(w.data_, w.x + p.position.x, w.y + p.position.y)
    }
    HoverHandler { cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.ArrowCursor }

    // ------------------------------------------------------------ reloj
    ColumnLayout {
        visible: w.clock
        anchors.centerIn: parent
        spacing: -4
        Txt {
            id: clockTime
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatTime(clockTimer.now, Settings.clock.format24h ? "HH:mm" : "h:mm AP")
            font.pixelSize: 84; font.weight: Font.Light
            color: "white"
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25)

            Loader {
                active: w.clockBlur
                z: -1
                sourceComponent: Item {
                    Txt {
                        id: digits
                        visible: false
                        text: Qt.formatTime(clockTimer.now, Settings.clock.format24h ? "HH:mm" : "h:mm")
                        font: clockTime.font
                        color: "#111827"
                    }

                    MultiEffect {
                        anchors.fill: digits
                        source: digits
                        blurEnabled: true
                        blurMax: 20
                        blur: 0.72
                        opacity: 0.80
                    }
                }
            }
        }
        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: I18n.qlocale.toString(clockTimer.now, I18n.t("dddd d 'de' MMMM"))
            font.pixelSize: 19; font.weight: Font.Medium
            color: Qt.rgba(1, 1, 1, 0.85)
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25)
        }
    }
    Timer {
        id: clockTimer
        property date now: new Date()
        interval: 1000; running: w.clock || w.type === "aero-clock"; repeat: true; triggeredOnStart: true
        onTriggered: now = new Date()
    }

    Loader {
        anchors.centerIn: parent
        width: 130
        height: 130
        active: w.type === "aero-clock"
        sourceComponent: Item {
            // Clock artwork from AeroShell Gadgets (AGPL-3.0).
            property url directory: Qt.resolvedUrl("../../assets/winztum/clock/")
            Image { anchors.fill: parent; source: parent.directory + "clock.png" }
            Repeater {
                model: [
                    {file: "hour.png", angle: (clockTimer.now.getHours() % 12) * 30 + clockTimer.now.getMinutes() / 2},
                    {file: "minute.png", angle: clockTimer.now.getMinutes() * 6},
                    {file: "second.png", angle: clockTimer.now.getSeconds() * 6}
                ]
                Image {
                    required property var modelData
                    anchors.centerIn: parent
                    source: parent.directory + modelData.file
                    mirrorVertically: true
                    rotation: modelData.angle
                }
            }
            Image { anchors.centerIn: parent; source: parent.directory + "pin.png" }
            Image { anchors.centerIn: parent; source: parent.directory + "shine.png" }
        }
    }

    // ------------------------------------------------------------ clima
    Component.onCompleted: if (w.type === "weather") Weather.refresh()
    Timer { interval: 30 * 60 * 1000; repeat: true; running: w.type === "weather"; onTriggered: Weather.refresh() }
    RowLayout {
        visible: w.type === "weather"
        anchors.fill: parent; anchors.margins: 20
        spacing: 16
        Icon { text: Weather.ready ? Weather.icon : "cloud_off"; size: 58; fill: 1; color: Theme.primary }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Txt { text: Weather.ready ? Math.round(Weather.temp) + "°" : "--"; font.pixelSize: 40; font.weight: Font.Bold }
            Txt { Layout.fillWidth: true; text: Weather.ready ? Weather.text : I18n.t("Sin datos del clima"); color: Theme.fgMuted; elide: Text.ElideRight }
            Txt { visible: Weather.ready; text: I18n.t("Máx ") + Math.round(Weather.high) + "°  ·  " + I18n.t("Mín ") + Math.round(Weather.low) + "°"
                  color: Theme.fgMuted; font.pixelSize: Theme.textSmall }
        }
    }

    // ------------------------------------------------------------ notas
    ColumnLayout {
        visible: w.type === "notes"
        anchors.fill: parent; anchors.margins: 16
        spacing: 8
        RowLayout {
            Icon { text: "sticky_note_2"; size: 20; fill: 1; color: Theme.primary }
            Txt { text: I18n.t("Notas"); font.weight: Font.Bold }
        }
        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true
            contentHeight: note.implicitHeight
            clip: true
            TextEdit {
                id: note
                width: parent.width
                text: w.data_.text ?? ""
                wrapMode: TextEdit.Wrap
                color: Theme.fg
                font.family: Theme.font; font.pixelSize: Theme.textNormal + 1
                selectionColor: Theme.alpha(Theme.primary, 0.4)
                onTextChanged: if (activeFocus) noteSave.restart()
                Txt { visible: !note.text && !note.activeFocus; text: I18n.t("Escribe algo para no olvidarlo…"); color: Theme.fgMuted; font.pixelSize: Theme.textNormal + 1 }
            }
            TapHandler { onTapped: note.forceActiveFocus() }
        }
    }
    Timer { id: noteSave; interval: 800; onTriggered: w.save({ text: note.text }) }

    // ------------------------------------------------------------ uso del PC
    ColumnLayout {
        visible: w.type === "sysmon"
        anchors.fill: parent; anchors.margins: 18
        spacing: 10
        Component.onCompleted: if (w.type === "sysmon") SysInfo.users++
        Component.onDestruction: if (w.type === "sysmon") SysInfo.users--
        Repeater {
            model: [{ t: I18n.t("Procesador"), v: SysInfo.cpu, i: "memory" }, { t: I18n.t("Memoria"), v: SysInfo.ram, i: "memory_alt" },
                    { t: I18n.t("Disco"), v: SysInfo.disk, i: "hard_drive" }]
            ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    Icon { text: modelData.i; size: 16; color: Theme.fgMuted }
                    Txt { Layout.fillWidth: true; text: modelData.t; font.pixelSize: Theme.textSmall + 1 }
                    Txt { text: Math.round(modelData.v * 100) + " %"; font.pixelSize: Theme.textSmall + 1; font.weight: Font.Bold }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 6; radius: 3; color: Theme.alpha(Theme.fg, 0.1)
                    Rectangle { width: parent.width * Math.min(1, modelData.v); height: parent.height; radius: 3
                                color: modelData.v > 0.85 ? Theme.error : Theme.primary
                                Behavior on width { NumberAnimation { duration: 400 } } }
                }
            }
        }
    }
}
