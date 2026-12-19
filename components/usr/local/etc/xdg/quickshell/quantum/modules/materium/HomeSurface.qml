import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import qs.components
import qs.services
import "inir/vidrio" as Inir

Item {
    id: root

    required property Item wallpaperTexture
    required property bool wallpaperReady
    required property ShellScreen screen
    required property url foregroundSource

    readonly property var options: Settings.materium
    readonly property bool software: Quickshell.env("QUANTUM_GRAPHICS_MODE") === "pixman" || Quickshell.env("QT_QUICK_BACKEND") === "software"
    readonly property var battery: UPower.displayDevice
    readonly property real clockStrength: Settings.appearance.blur && !software ? Math.max(0, Math.min(1, options.clockBlur)) : 0
    readonly property real strength: Math.max(0, Math.min(1, options.blur)) * (Settings.appearance.blur && !software ? 1 : 0)
    readonly property real scaleFactor: Math.max(0.65, Math.min(1.35, options.clockScale))
    readonly property int digits: Math.round(Math.min(width * 0.13, height * 0.21, 210) * scaleFactor)
    readonly property rect freeBand: Qt.rect(width * 0.08, height * 0.18, width * 0.84, 0)
    readonly property var cards: [
        { active: options.weather, icon: Weather.ready ? Weather.icon : "partly_cloudy_day",
          title: I18n.t("Clima"), value: Weather.ready ? Math.round(Weather.temp) + "° · " + Weather.text : I18n.t("Sin datos") },
        { active: options.media, icon: "music_note", title: I18n.t("Música"),
          value: player?.trackTitle || I18n.t("Sin reproducción") },
        { active: options.resources, icon: "memory", title: I18n.t("Recursos"),
          value: "CPU " + Math.round(SysInfo.cpu * 100) + "%  ·  RAM " + Math.round(SysInfo.ram * 100) + "%" },
        { active: options.battery && (battery?.isLaptopBattery ?? false), icon: "battery_full", title: I18n.t("Batería"), value: Math.round((battery?.percentage ?? 0) * 100) + "%" }
    ].filter(card => card.active && (options.extraCards || !(Settings.appearance.desktopWidgets ?? []).length))
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool metricsActive: visible && options.resources

    onMetricsActiveChanged: {
        if (metricsActive)
            SysInfo.users++;
        else if (metricsRegistered)
            SysInfo.users--;
        metricsRegistered = metricsActive;
    }
    property bool metricsRegistered: false
    Component.onDestruction: if (metricsRegistered) SysInfo.users--
    Component.onCompleted: if (options.weather) Weather.refresh()
    Connections {
        target: root.options
        function onWeatherChanged(): void { if (root.options.weather) Weather.refresh(); }
    }

    SystemClock {
        id: clock
        precision: Settings.clock.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
        enabled: root.visible && (root.options.clock || root.options.date)
    }

    component HomeGlass: Loader {
        id: plate
        required property point position
        required property real strength
        property real radius: 23
        sourceComponent: strength > 0 ? liquid : flat
        Component {
            id: liquid
            Inir.LiquidGlass {
                textureSource: root.wallpaperTexture
                textureReady: root.wallpaperReady
                position: plate.position
                screenSize: Qt.size(root.width, root.height)
                radius: plate.radius
                surface: Settings.materium.inirLayout ? Theme.materiumChrome : "#182826"
                highlight: Settings.materium.inirLayout ? Theme.materiumInk : "#d2ece1"
                light: false
                amount: plate.strength
            }
        }
        Component {
            id: flat
            Rectangle {
                radius: plate.radius
                color: Settings.materium.inirLayout ? Theme.alpha(Theme.materiumChrome, .64) : Qt.rgba(0.045, 0.10, 0.10, 0.64)
                border.color: Qt.rgba(0.9, 1, 0.97, 0.23)
            }
        }
    }

    Column {
        id: group

        x: root.freeBand.x + (root.freeBand.width - width) / 2
        y: root.freeBand.y
        width: Math.min(root.freeBand.width, 670)
        spacing: 14

        Item {
            id: clockBox
            width: group.width
            height: visible ? timeLabel.height + dateLabel.height + 28 : 0
            visible: root.options.clock || root.options.date

            HomeGlass {
                anchors.fill: parent
                position: Qt.point(group.x + clockBox.x, group.y + clockBox.y)
                strength: root.clockStrength
                visible: root.options.clockGlass
                active: visible
            }

            Column {
                width: parent.width - 24
                anchors.centerIn: parent
                spacing: 0

                Txt {
                    id: dateLabel
                    width: parent.width
                    height: visible ? implicitHeight : 0
                    visible: root.options.date
                    horizontalAlignment: Text.AlignHCenter
                    color: "#d2ece1"
                    font.pixelSize: Math.max(14, Math.min(25, root.digits * .15))
                    font.weight: Font.DemiBold
                    text: clock.date.toLocaleDateString(I18n.qlocale, Locale.LongFormat)
                }
                Txt {
                    id: timeLabel
                    width: parent.width
                    height: visible ? implicitHeight : 0
                    visible: root.options.clock
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: root.digits
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 22
                    font.weight: Font.DemiBold
                    font.letterSpacing: -root.digits * .047
                    color: "#effbf4"
                    style: Text.Outline
                    styleColor: "#24372f"
                    text: Qt.formatTime(clock.date, Settings.clock.format24h
                        ? (Settings.clock.showSeconds ? "HH:mm:ss" : "HH:mm")
                        : (Settings.clock.showSeconds ? "h:mm:ss AP" : "h:mm AP"))
                }
            }
        }

        Loader {
            width: group.width
            height: item?.visible ? Math.max(42, item.implicitHeight) : 0
            active: Settings.materium.inirLayout && root.options.media && !!root.player
            visible: height > 0
            sourceComponent: TrackLyrics { player: root.player }
        }

        GridLayout {
            id: cardGrid
            width: group.width
            visible: root.cards.length > 0
            columns: Math.max(1, Math.min(root.cards.length, Math.floor((width + 10) / 155)))
            rowSpacing: 10
            columnSpacing: 10
            Repeater {
                model: root.cards
                Item {
                    id: card

                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 155
                    implicitHeight: 82

                    HomeGlass {
                        anchors.fill: parent
                        position: Qt.point(group.x + cardGrid.x + card.x, group.y + cardGrid.y + card.y)
                        strength: root.strength
                        radius: 19
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
                        Icon { text: card.modelData.icon; size: 24; color: Settings.materium.inirLayout ? Theme.materiumInk : "#a2e2cb" }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            Txt { Layout.fillWidth: true; text: card.modelData.title; font.pixelSize: 12; color: "#bdd8d0"; elide: Text.ElideRight }
                            Txt { Layout.fillWidth: true; text: card.modelData.value; font.pixelSize: 14; font.weight: Font.DemiBold; color: "#effbf4"; elide: Text.ElideRight }
                        }
                    }
                }
            }
        }
    }

    Spectrum {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 72
        height: Math.min(110, root.height * .14)
        active: root.visible && Settings.materium.inirLayout && root.options.media
            && root.screen === Quickshell.screens[0] && !!root.player && root.player.isPlaying
            && !Shell.locked && !Shell.gameMode && !(Wm.active?.fullscreen ?? false) && !(Wm.active?.maximized ?? false)
    }

    Item {
        x: group.x
        y: group.y + clockBox.height * 0.58
        width: clockBox.width
        height: clockBox.height * 0.42
        clip: true
        visible: root.options.depth && root.options.clock && root.foregroundSource.toString() !== ""
        Image {
            x: -parent.x
            y: -parent.y
            width: root.width
            height: root.height
            asynchronous: true
            source: parent.visible ? root.foregroundSource : ""
            fillMode: Image.PreserveAspectCrop
        }
    }
}
