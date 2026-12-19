import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Effects
import QtQuick.Layouts

Controls.ApplicationWindow {
    id: window
    objectName: "climaWindow"
    width: 1080
    height: 800
    minimumWidth: 420
    minimumHeight: 520
    visible: true
    title: "Clima · QuantumBSD"
    color: "#0c191b"

    readonly property color ink: "#eff8f3"
    readonly property color muted: "#afc9bf"
    readonly property color mint: "#ace5cd"
    readonly property color stroke: "#36584f"
    readonly property color surface: "#162b2a"
    readonly property var snapshot: climate.state
    palette.text: ink
    palette.windowText: ink
    palette.highlight: mint
    palette.highlightedText: "#14392d"

    component Copy: Text {
        color: window.ink
        font.pixelSize: 14
        textFormat: Text.PlainText
    }

    component Action: Controls.Button {
        id: action
        property bool accent: false
        leftPadding: 13
        rightPadding: 13
        topPadding: 8
        bottomPadding: 8
        font.pixelSize: 14
        font.weight: accent ? Font.DemiBold : Font.Normal
        opacity: enabled ? 1 : 0.48
        contentItem: Copy {
            text: action.text
            font: action.font
            color: action.accent ? "#123127" : window.ink
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 10
            color: action.accent ? (action.down ? "#8cceb1" : window.mint)
                    : action.down ? "#355d51" : action.hovered ? "#315248" : "#223e37"
            border.width: action.activeFocus ? 2 : 1
            border.color: action.accent ? "#93c9b2" : action.activeFocus ? window.mint : window.stroke
        }
    }

    component Panel: Rectangle {
        color: window.surface
        border.color: window.stroke
        border.width: 1
        radius: 17
    }

    header: Rectangle {
        height: headerGrid.implicitHeight + 20
        color: "#112321"

        GridLayout {
            id: headerGrid
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 10
            columnSpacing: 10
            rowSpacing: 7
            columns: window.width < 650 ? 2 : 3

            RowLayout {
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    radius: 11
                    color: "#31594d"
                    Image { anchors.centerIn: parent; width: 30; height: 30; source: "../../../assets/quantum-mark.svg"; fillMode: Image.PreserveAspectFit }
                }
                Copy { text: "Clima"; font.pixelSize: 20; font.weight: Font.DemiBold }
            }

            RowLayout {
                Layout.row: window.width < 650 ? 1 : 0
                Layout.column: window.width < 650 ? 0 : 1
                Layout.columnSpan: window.width < 650 ? 2 : 1
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignRight
                Layout.maximumWidth: window.width >= 650 ? 460 : Infinity
                spacing: 6

                Controls.TextField {
                    id: query
                    objectName: "buscarCiudad"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 125
                    implicitHeight: 37
                    maximumLength: 100
                    placeholderText: "Buscar ciudad"
                    color: window.ink
                    placeholderTextColor: window.muted
                    Accessible.name: "Ciudad o código postal"
                    selectByMouse: true
                    background: Rectangle {
                        radius: 10
                        color: "#152925"
                        border.width: query.activeFocus ? 2 : 1
                        border.color: query.activeFocus ? window.mint : window.stroke
                    }
                    onAccepted: climate.search(text)
                }

                Action {
                    objectName: "buscarBoton"
                    text: "Buscar"
                    accent: true
                    onClicked: climate.search(query.text)
                }
            }

            RowLayout {
                Layout.row: 0
                Layout.column: window.width < 650 ? 1 : 2
                Layout.alignment: Qt.AlignRight
                spacing: 4
                Action { objectName: "celsius"; text: "°C"; accent: window.snapshot.unit === "C"; onClicked: climate.setUnit("C") }
                Action { objectName: "fahrenheit"; text: "°F"; accent: window.snapshot.unit === "F"; onClicked: climate.setUnit("F") }
            }
        }
    }

    Controls.ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff

        Item {
            width: scroll.availableWidth
            implicitHeight: content.implicitHeight + 34
            ColumnLayout {
                id: content
                x: 17
                y: 13
                width: parent.width - 34
                spacing: 12

                Panel {
                    visible: window.snapshot.message !== ""
                    Layout.fillWidth: true
                    implicitHeight: status.implicitHeight + 19
                    color: window.snapshot.failed ? "#553d3d" : "#254b3d"
                    Copy {
                        id: status
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 12
                        text: window.snapshot.message
                        wrapMode: Text.Wrap
                        Accessible.role: Accessible.StaticText
                    }
                }

                Panel {
                    visible: window.snapshot.results.length > 0
                    Layout.fillWidth: true
                    implicitHeight: resultArea.implicitHeight + 24
                    ColumnLayout {
                        id: resultArea
                        x: 14
                        y: 12
                        width: parent.width - 28
                        spacing: 6
                        Copy { text: "Elegí una ciudad"; font.weight: Font.DemiBold }
                        Repeater {
                            model: window.snapshot.results
                            Action {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                enabled: !window.snapshot.busy
                                text: [modelData.name, modelData.region].filter(value => value).join(" · ")
                                onClicked: climate.pick(index)
                            }
                        }
                    }
                }

                Panel {
                    id: hero
                    Layout.fillWidth: true
                    implicitHeight: heroData.implicitHeight + 46
                    radius: 23
                    color: "#1c3c33"

                    Image {
                        id: landscape
                        anchors.fill: parent
                        source: wallpaper
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: false
                    }
                    Rectangle {
                        id: heroMask
                        anchors.fill: parent
                        radius: hero.radius
                        visible: false
                        layer.enabled: true
                    }
                    MultiEffect {
                        anchors.fill: parent
                        source: landscape
                        maskEnabled: true
                        maskSource: heroMask
                        autoPaddingEnabled: false
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: hero.radius
                        color: "#47101f1d"
                        border.color: window.stroke
                    }

                    GridLayout {
                        id: heroData
                        x: 22
                        y: 21
                        width: parent.width - 44
                        columns: parent.width < 620 ? 1 : 2
                        columnSpacing: 14
                        rowSpacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            Copy { text: window.snapshot.region; color: window.mint; font.weight: Font.DemiBold }
                            Copy {
                                objectName: "ciudadActual"
                                Layout.fillWidth: true
                                text: window.snapshot.city
                                font.pixelSize: hero.width < 580 ? 32 : 44
                                font.weight: Font.DemiBold
                                wrapMode: Text.Wrap
                            }
                            RowLayout {
                                spacing: 15
                                Copy { text: window.snapshot.glyph; font.family: "Material Symbols Rounded"; font.pixelSize: hero.width < 580 ? 35 : 46 }
                                Copy { objectName: "temperaturaActual"; text: window.snapshot.temperature; font.pixelSize: hero.width < 580 ? 51 : 68; font.weight: Font.Light }
                            }
                            Copy { text: window.snapshot.weather; font.pixelSize: 16; font.weight: Font.DemiBold }
                            Copy { text: window.snapshot.range; color: window.muted }
                        }

                        ColumnLayout {
                            Layout.alignment: heroData.columns === 1 ? Qt.AlignLeft : Qt.AlignRight | Qt.AlignBottom
                            spacing: 8
                            Rectangle {
                                implicitWidth: sourceLabel.implicitWidth + 20
                                implicitHeight: sourceLabel.implicitHeight + 11
                                color: "#2b5749"
                                radius: height / 2
                                Copy {
                                    id: sourceLabel
                                    objectName: "indicadorDemo"
                                    anchors.centerIn: parent
                                    text: window.snapshot.demo ? "Demo · datos ficticios" : "Datos del pronóstico"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                            }
                            Copy { text: window.snapshot.time; color: window.muted; font.pixelSize: 12 }
                            Action {
                                text: "Actualizar"
                                visible: !window.snapshot.demo
                                enabled: !window.snapshot.busy
                                onClicked: climate.refresh()
                            }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: width < 620 ? 2 : 4
                    columnSpacing: 9
                    rowSpacing: 8
                    Repeater {
                        model: window.snapshot.metrics
                        Panel {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 150
                            implicitHeight: 62
                            Column {
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                Copy { text: parent.parent.modelData.title; color: window.muted; font.pixelSize: 12 }
                                Copy { text: parent.parent.modelData.value; font.pixelSize: 18; font.weight: Font.DemiBold }
                            }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: width < 815 ? 1 : 2
                    columnSpacing: 12
                    rowSpacing: 12

                    Panel {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 520
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: hourly.implicitHeight + 24
                        ColumnLayout {
                            id: hourly
                            x: 12
                            y: 12
                            width: parent.width - 24
                            spacing: 7
                            Copy { text: "Próximas horas"; font.pixelSize: 17; font.weight: Font.DemiBold }
                            Copy { text: "Temperatura y probabilidad de lluvia"; font.pixelSize: 12; color: window.muted }
                            GridLayout {
                                Layout.fillWidth: true
                                columns: width < 380 ? 4 : 6
                                columnSpacing: 5
                                rowSpacing: 5
                                Repeater {
                                    model: window.snapshot.hours
                                    Rectangle {
                                        id: hourCell
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 56
                                        implicitHeight: 79
                                        radius: 9
                                        color: "#243e39"
                                        border.color: window.stroke
                                        Accessible.name: modelData.time + ", " + modelData.text + ", "
                                            + modelData.temperature + ", lluvia " + modelData.rain
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 1
                                            Copy { anchors.horizontalCenter: parent.horizontalCenter; text: hourCell.modelData.time; font.pixelSize: 11; color: window.muted }
                                            Copy { anchors.horizontalCenter: parent.horizontalCenter; text: hourCell.modelData.glyph; font.family: "Material Symbols Rounded"; font.pixelSize: 16 }
                                            Copy { anchors.horizontalCenter: parent.horizontalCenter; text: hourCell.modelData.temperature; font.weight: Font.DemiBold }
                                            Copy { anchors.horizontalCenter: parent.horizontalCenter; text: hourCell.modelData.rain; font.pixelSize: 11; color: window.mint }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Panel {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 435
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: daily.implicitHeight + 24
                        ColumnLayout {
                            id: daily
                            x: 12
                            y: 12
                            width: parent.width - 24
                            spacing: 3
                            Copy { text: "Próximos 7 días"; font.pixelSize: 17; font.weight: Font.DemiBold }
                            Copy { text: "Mínima y máxima"; font.pixelSize: 12; color: window.muted; Layout.bottomMargin: 3 }
                            Repeater {
                                model: window.snapshot.days
                                RowLayout {
                                    id: day
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 25
                                    spacing: 8
                                    Accessible.name: modelData.date + ", " + modelData.text + ", "
                                        + modelData.min + " a " + modelData.max
                                    Copy { Layout.preferredWidth: 30; text: day.modelData.date }
                                    Copy { Layout.preferredWidth: 24; text: day.modelData.glyph; font.family: "Material Symbols Rounded" }
                                    Copy { Layout.preferredWidth: 27; horizontalAlignment: Text.AlignRight; text: day.modelData.min; color: window.muted }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 30
                                        implicitHeight: 6
                                        radius: 3
                                        color: "#365450"
                                        Rectangle {
                                            x: parent.width * day.modelData.offset
                                            width: parent.width * day.modelData.length
                                            height: parent.height
                                            radius: 3
                                            color: "#a7dfc0"
                                        }
                                    }
                                    Copy { Layout.preferredWidth: 27; horizontalAlignment: Text.AlignRight; text: day.modelData.max; font.weight: Font.DemiBold }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    Action { text: "Volver a la demo"; visible: !window.snapshot.demo; onClicked: climate.reset() }
                    Action { text: "Open-Meteo"; onClicked: Qt.openUrlExternally("https://open-meteo.com/") }
                }
            }
        }
    }
}
