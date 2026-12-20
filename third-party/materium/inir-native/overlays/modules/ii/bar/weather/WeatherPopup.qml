pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

import QtQuick
import QtQuick.Layouts
import qs.modules.ii.bar

/**
 * WeatherPopup — estilo "dashboard clima"
 *
 *  - Izquierda: calendario (navegable), fecha, fases de la luna.
 *  - Derecha: temperatura grande (clic = °C/°F), reloj al centro con las horas
 *    orbitando en una elipse punteada.
 *  - Clic en la hora: la órbita da una vuelta completa y cambia entre
 *    "horas de hoy" y "próximos días".
 *  - Abajo: arco del sol + anillos (viento, humedad, lluvia, sensación).
 *
 * Solo datos reales de services/Weather.qml.
 */
StyledPopup {
    id: root
    liquidGlass: true
    sticky: true

    Item {
        id: card
        implicitWidth: 840
        implicitHeight: 350
        anchors.centerIn: parent

        // ── Estado ───────────────────────────────────────────────
        readonly property bool live: root.active
        property bool _fahrenheit: Weather.useUSCS
        property string _mode: "hours"      // "hours" | "days"
        property real _spin: 0              // giro al hacer clic
        property real _drift: 0             // movimiento continuo
        property real _t: 0
        property var _now: new Date()
        property int _calYear: new Date().getFullYear()
        property int _calMonth: new Date().getMonth()
        property int _hovOrb: -1

        // ── Colores ──────────────────────────────────────────────
        // Usar el acento del tema sin desplazar su tono ni su saturación.
        readonly property color _accentBase: Appearance.colors.colPrimary
        readonly property color colPrimary: _accentBase
        readonly property color colText: ColorUtils.mix("#ffffff", _accentBase, 0.82)
        readonly property color colSub: ColorUtils.applyAlpha(colText, 0.62)
        readonly property color colTile: ColorUtils.applyAlpha(colText, 0.05)
        readonly property color colTileHover: ColorUtils.applyAlpha(colText, 0.12)
        readonly property color colOnPrimary: colPrimary.hslLightness > 0.6 ? "#0d0d12" : "#ffffff"

        // ── Helpers ──────────────────────────────────────────────
        function _num(str): real {
            const m = String(str ?? "").match(/-?\d+(\.\d+)?/);
            return m ? parseFloat(m[0]) : NaN;
        }
        function _unitOf(str): string {
            return String(str ?? "").replace(/^\s*-?\d+(\.\d+)?\s*/, "");
        }
        function _fmtTemp(str, withUnit): string {
            const n = card._num(str);
            if (isNaN(n))
                return "--";
            const u = card._unitOf(str);
            const srcF = u.indexOf("F") >= 0 || (u.indexOf("C") < 0 && Weather.useUSCS);
            let v = n;
            if (card._fahrenheit && !srcF)
                v = n * 9 / 5 + 32;
            else if (!card._fahrenheit && srcF)
                v = (n - 32) * 5 / 9;
            const r = Math.round(v);
            return withUnit ? r + "°" : String(r);
        }
        function _pad(n): string {
            return (n < 10 ? "0" : "") + n;
        }
        function cap(s): string {
            s = String(s);
            return s.charAt(0).toUpperCase() + s.slice(1);
        }

        readonly property var _monthNames: ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"]
        readonly property var _dayNames: ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"]
        readonly property var _monthNamesLow: ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]

        readonly property string _dateLong: card._dayNames[card._now.getDay()] + ", " + card._monthNamesLow[card._now.getMonth()] + " " + card._now.getDate()
        readonly property int _h12: (card._now.getHours() % 12) === 0 ? 12 : card._now.getHours() % 12

        // Viento
        readonly property real _windNum: card._num(Weather.data?.wind)
        readonly property string _windUnit: card._unitOf(Weather.data?.wind)
        readonly property real _windKmh: {
            const n = isNaN(card._windNum) ? 0 : card._windNum;
            return card._windUnit.indexOf("mph") >= 0 ? n * 1.609 : (card._windUnit.indexOf("m/s") >= 0 ? n * 3.6 : n);
        }
        readonly property real _hum: isNaN(card._num(Weather.data?.humidity)) ? 0 : card._num(Weather.data?.humidity)
        readonly property real _precip: isNaN(card._num(Weather.data?.precip)) ? 0 : card._num(Weather.data?.precip)
        readonly property real _feels: card._num(card._fmtTemp(Weather.data?.tempFeelsLike, false))

        // Items que orbitan alrededor del reloj
        readonly property var _orbitItems: {
            if (card._mode === "days") {
                const d = (Weather.data?.forecast ?? []).slice(0, 8);
                return d.map((x, i) => ({
                    label: i === 0 ? "Hoy" : String(x.dayName ?? ""),
                    code: x.code, isNight: false,
                    temp: x.hi, sub: card._fmtTemp(x.lo, true)
                }));
            }
            const h = (Weather.data?.hourly ?? []).slice(0, 8);
            return h.map((x, i) => ({
                label: i === 0 ? "Ahora" : String(x.label),
                code: x.code, isNight: x.isNight,
                temp: x.temp, sub: ""
            }));
        }

        // ── Fases de la luna (cálculo local, sin servicios) ──────
        function _moonFrac(date): real {
            const syn = 29.530588853;
            const ref = Date.UTC(2000, 0, 6, 18, 14);
            const days = (date.getTime() - ref) / 86400000;
            return (((days % syn) + syn) % syn) / syn;
        }

        // ── Reloj y animación ────────────────────────────────────
        Timer {
            interval: 1000
            repeat: true
            running: card.live
            triggeredOnStart: true
            onTriggered: card._now = new Date()
        }
        Timer {
            interval: 40
            repeat: true
            running: card.live
            onTriggered: {
                card._t += 0.04;
                card._drift += 0.0035;
                orbitCanvas.requestPaint();
            }
        }
        SequentialAnimation {
            id: spinAnim
            NumberAnimation { target: card; property: "_spin"; from: 0; to: Math.PI; duration: 480; easing.type: Easing.InQuad }
            ScriptAction { script: card._mode = (card._mode === "hours") ? "days" : "hours" }
            NumberAnimation { target: card; property: "_spin"; from: Math.PI; to: Math.PI * 2; duration: 480; easing.type: Easing.OutQuad }
            ScriptAction { script: card._spin = 0 }
        }
        readonly property real _swap: Math.abs(Math.sin(card._spin / 2))   // 0 = visible, 1 = a mitad del giro

        Connections {
            target: Weather
            function onSunProgressChanged() { sunCanvas.requestPaint(); }
        }
        Connections {
            target: card
            function onColPrimaryChanged() {
                sunCanvas.requestPaint();
            }
        }

        // ═══════════════ IZQUIERDA ═══════════════
        ColumnLayout {
            id: leftCol
            x: 8
            y: 4
            width: 330
            spacing: 8

            // Cabecera calendario
            RowLayout {
                Layout.fillWidth: true
                MaterialSymbol {
                    text: "chevron_left"
                    iconSize: 22
                    color: card.colText
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (card._calMonth === 0) { card._calMonth = 11; card._calYear--; }
                            else card._calMonth--;
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                StyledText {
                    text: card._monthNames[card._calMonth] + " " + card._calYear
                    font.pixelSize: Appearance.font.pixelSize.large
                    font.weight: Font.Medium
                    color: card.colText
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            card._calMonth = new Date().getMonth();
                            card._calYear = new Date().getFullYear();
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                MaterialSymbol {
                    text: "chevron_right"
                    iconSize: 22
                    color: card.colText
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (card._calMonth === 11) { card._calMonth = 0; card._calYear++; }
                            else card._calMonth++;
                        }
                    }
                }
            }

            // Días de la semana
            Row {
                Layout.fillWidth: true
                Repeater {
                    model: ["dom", "lun", "mar", "mié", "jue", "vie", "sáb"]
                    delegate: StyledText {
                        required property string modelData
                        width: leftCol.width / 7
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.Medium
                        color: card.colSub
                    }
                }
            }

            // Rejilla del mes
            Grid {
                id: calGrid
                Layout.fillWidth: true
                columns: 7
                readonly property real cw: leftCol.width / 7
                readonly property date first: new Date(card._calYear, card._calMonth, 1)
                Repeater {
                    model: 42
                    delegate: Item {
                        id: cell
                        required property int index
                        readonly property date d: new Date(card._calYear, card._calMonth, 1 - calGrid.first.getDay() + cell.index)
                        readonly property bool inMonth: cell.d.getMonth() === card._calMonth
                        readonly property bool today: cell.d.getFullYear() === card._now.getFullYear()
                            && cell.d.getMonth() === card._now.getMonth()
                            && cell.d.getDate() === card._now.getDate()
                        width: calGrid.cw
                        height: 26
                        Rectangle {
                            anchors.centerIn: parent
                            width: 26
                            height: 26
                            radius: cell.today ? 10 : 13
                            color: cell.today ? card.colPrimary : (cellMouse.containsMouse ? card.colTileHover : "transparent")
                        }
                        StyledText {
                            anchors.centerIn: parent
                            text: cell.d.getDate()
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: cell.today ? Font.Bold : Font.Normal
                            color: cell.today ? card.colOnPrimary : (cell.inMonth ? card.colText : ColorUtils.applyAlpha(card.colText, 0.28))
                        }
                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                    }
                }
            }

            // Fecha de hoy
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                MaterialSymbol { text: "calendar_today"; iconSize: 16; color: card.colSub }
                StyledText {
                    text: card.cap(card._dayNames[card._now.getDay()]) + ", " + card._now.getDate() + " " + card._monthNamesLow[card._now.getMonth()]
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.Medium
                    color: card.colText
                }
            }

            // Fases de la luna
            Row {
                id: moonRow
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 7
                Repeater {
                    model: 7
                    delegate: Item {
                        id: mItem
                        required property int index
                        readonly property bool cur: mItem.index === 3
                        width: mItem.cur ? 40 : 34
                        height: 40
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width + 4
                            height: 40
                            radius: 14
                            visible: mItem.cur
                            color: "transparent"
                            border.width: 2
                            border.color: card.colText
                        }
                        Canvas {
                            anchors.centerIn: parent
                            width: 28
                            height: 28
                            property real frac: card._moonFrac(new Date(card._now.getTime() + (mItem.index - 3) * 86400000))
                            onFracChanged: requestPaint()
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                const w = width, h = height, r = w / 2 - 1;
                                ctx.clearRect(0, 0, w, h);
                                const cx = w / 2, cy = h / 2;
                                // disco oscuro
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                ctx.fillStyle = ColorUtils.applyAlpha(card.colText, 0.18);
                                ctx.fill();
                                // parte iluminada
                                const f = frac;
                                const waxing = f < 0.5;
                                const k = Math.cos(f * Math.PI * 2);   // 1 nueva .. -1 llena
                                ctx.fillStyle = ColorUtils.applyAlpha(card.colText, 0.92);
                                for (let py = -r; py <= r; py += 0.5) {
                                    const xr = Math.sqrt(Math.max(0, r * r - py * py));
                                    const t = k * xr;
                                    const x0 = waxing ? cx + t : cx - xr;
                                    const x1 = waxing ? cx + xr : cx - t;
                                    if (x1 > x0)
                                        ctx.fillRect(x0, cy + py, x1 - x0, 0.7);
                                }
                            }
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    text: String(Weather.moonPhaseName ?? "")
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.Medium
                    color: card.colText
                }
                Item { Layout.fillWidth: true }
                StyledText {
                    text: Math.round((Weather.moonIllumination ?? 0) * 100) + "%"
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: card.colSub
                }
            }
        }

        // ═══════════════ DERECHA ═══════════════
        // Temperatura grande (clic = °C/°F)
        Column {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 10
            anchors.topMargin: 0
            spacing: 0
            StyledText {
                anchors.right: parent.right
                text: card._fmtTemp(Weather.data?.temp, false) + (card._fahrenheit ? "°F" : "°C")
                font.pixelSize: 54
                font.weight: Font.Bold
                color: card.colPrimary
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card._fahrenheit = !card._fahrenheit
                }
            }
            StyledText {
                anchors.right: parent.right
                text: String(Weather.data?.description ?? "")
                font.pixelSize: Appearance.font.pixelSize.small
                color: card.colSub
            }
            StyledText {
                anchors.right: parent.right
                visible: !!Weather.data?.tempMax
                text: "↑ " + card._fmtTemp(Weather.data?.tempMax, true) + "   ↓ " + card._fmtTemp(Weather.data?.tempMin, true)
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: card.colSub
            }
        }

        // Ciudad + refrescar (arriba, junto al calendario)
        Row {
            x: 360
            y: 6
            spacing: 8
            MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: "location_on"
                iconSize: 16
                color: card.colPrimary
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: Weather.showVisibleCity ? Weather.visibleCity : ""
                font.pixelSize: Appearance.font.pixelSize.small
                color: card.colText
            }
            Rectangle {
                width: 26
                height: 26
                radius: 13
                color: refMouse.containsMouse ? card.colTileHover : card.colTile
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "refresh"
                    iconSize: 16
                    color: card.colText
                    RotationAnimation on rotation {
                        id: refSpin
                        running: false
                        from: 0
                        to: 360
                        duration: 700
                        easing.type: Easing.InOutCubic
                    }
                }
                MouseArea {
                    id: refMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Weather.forceRefresh();
                        refSpin.restart();
                    }
                }
            }
            Rectangle {
                width: 26
                height: 26
                radius: 13
                color: appMouse.containsMouse ? card.colTileHover : card.colTile
                Accessible.role: Accessible.Button
                Accessible.name: "Abrir Clima"
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "open_in_new"
                    iconSize: 16
                    color: card.colText
                }
                MouseArea {
                    id: appMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.env("MATERIUM_QUANTUM_SHELL"),
                        "ipc", "call", "shell", "climate"])
                }
            }
        }

        // Zona de la órbita
        Item {
            id: orbitArea
            x: 350
            y: 30
            width: 470
            height: 215
            readonly property real cx: width / 2
            readonly property real cy: height / 2 + 4
            readonly property real ra: 195
            readonly property real rb: 72

            Canvas {
                id: orbitCanvas
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.save();
                    ctx.translate(orbitArea.cx, orbitArea.cy);
                    ctx.scale(1, orbitArea.rb / orbitArea.ra);
                    ctx.beginPath();
                    ctx.arc(0, 0, orbitArea.ra, 0, Math.PI * 2);
                    ctx.restore();
                    ctx.setLineDash([6, 6]);
                    ctx.lineDashOffset = -card._t * 6;
                    ctx.strokeStyle = ColorUtils.applyAlpha(card.colPrimary, 0.40);
                    ctx.lineWidth = 1.6;
                    ctx.stroke();
                }
            }

            // Reloj central (clic = girar y cambiar horas/días)
            Item {
                id: clockBox
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 4
                width: 270
                height: 90
                z: 5
                scale: clockMouse.containsMouse ? 1.03 : 1
                Behavior on scale {
                    enabled: Appearance.animationsEnabled
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }
                Row {
                    id: clockRow
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 4
                    spacing: 3
                    StyledText {
                        id: bigTime
                        text: card._h12 + ":" + card._pad(card._now.getMinutes())
                        font.pixelSize: 58
                        font.weight: Font.Bold
                        color: card.colPrimary
                    }
                    Column {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 8
                        StyledText {
                            text: ":" + card._pad(card._now.getSeconds())
                            font.pixelSize: 24
                            font.weight: Font.DemiBold
                            color: card.colSub
                        }
                        StyledText {
                            text: card._now.getHours() < 12 ? "AM" : "PM"
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: card.colSub
                        }
                    }
                }
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: clockRow.bottom
                    anchors.topMargin: -2
                    text: card._mode === "hours" ? card._dateLong : "próximos días"
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: card.colSub
                }
                MouseArea {
                    id: clockMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (!spinAnim.running) spinAnim.restart()
                }
            }

            // Planetas orbitando
            Repeater {
                model: card._orbitItems
                delegate: Item {
                    id: ob
                    required property var modelData
                    required property int index
                    readonly property int n: Math.max(1, card._orbitItems.length)
                    readonly property real ang: Math.PI + (ob.index / ob.n) * Math.PI * 2 + card._spin + card._drift
                    readonly property real depth: Math.sin(ob.ang)
                    readonly property real near: (ob.depth + 1) / 2
                    readonly property bool first: ob.index === 0
                    readonly property bool hot: obMouse.containsMouse

                    width: 62
                    height: ob.first ? 72 : 64
                    x: orbitArea.cx + Math.cos(ob.ang) * orbitArea.ra - ob.width / 2
                    y: orbitArea.cy + ob.depth * orbitArea.rb - ob.height / 2
                    z: ob.depth > 0 ? 10 : 1
                    scale: (0.72 + 0.28 * ob.near) * (ob.hot ? 1.12 : 1) * (1 - 0.35 * card._swap)
                    opacity: (0.42 + 0.58 * ob.near) * (1 - 0.8 * card._swap)
                    Behavior on scale {
                        enabled: Appearance.animationsEnabled
                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 24
                        color: ob.first ? ColorUtils.applyAlpha(card.colText, 0.82)
                                        : (ob.hot ? card.colTileHover : ColorUtils.applyAlpha(card.colText, 0.07))
                    }
                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ob.modelData.label
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: ob.first ? Appearance.colors.colLayer0 : card.colText
                        }
                        MaterialSymbol {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Icons.getWeatherIcon(ob.modelData.code, ob.modelData.isNight) ?? "cloud"
                            iconSize: 22
                            color: ob.first ? Appearance.colors.colLayer0 : card.colText
                        }
                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: card._fmtTemp(ob.modelData.temp, false) + (card._fahrenheit ? "°F" : "°C")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Bold
                            color: ob.first ? Appearance.colors.colLayer0 : card.colText
                        }
                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: ob.modelData.sub !== ""
                            text: "↓ " + ob.modelData.sub
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: ob.first ? Appearance.colors.colLayer0 : card.colSub
                        }
                    }
                    MouseArea {
                        id: obMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }

        // ═══════════════ ABAJO DERECHA ═══════════════
        // Arco del sol
        Item {
            id: sunBox
            x: 372
            y: 258
            width: 130
            height: 84

            Canvas {
                id: sunCanvas
                x: 0
                y: 0
                width: 100
                height: 54
                onWidthChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    const w = width, h = height;
                    ctx.clearRect(0, 0, w, h);
                    const cx = w / 2, base = h - 4, R = Math.min(w / 2 - 6, h - 8);
                    ctx.lineCap = "round";
                    ctx.lineWidth = 4;
                    ctx.strokeStyle = ColorUtils.applyAlpha(card.colPrimary, 0.22);
                    ctx.beginPath();
                    ctx.arc(cx, base, R, Math.PI, Math.PI * 2);
                    ctx.stroke();
                    const p = Weather.sunProgress ?? 0;
                    if (p > 0.001) {
                        ctx.strokeStyle = card.colPrimary;
                        ctx.beginPath();
                        ctx.arc(cx, base, R, Math.PI, Math.PI + Math.PI * Math.min(1, p));
                        ctx.stroke();
                    }
                    const ang = Math.PI + Math.PI * Math.min(1, Math.max(0, p));
                    const sx = cx + Math.cos(ang) * R, sy = base + Math.sin(ang) * R;
                    ctx.beginPath();
                    ctx.fillStyle = Weather.sunState === "day" ? card.colPrimary : card.colText;
                    ctx.arc(sx, sy, 5, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
            Row {
                x: 0
                y: 62
                spacing: 6
                MaterialSymbol { text: "wb_twilight"; iconSize: 15; color: card.colSub; anchors.verticalCenter: parent.verticalCenter }
                StyledText {
                    text: String(Weather.data?.sunrise ?? "--:--")
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.Medium
                    color: card.colText
                }
                StyledText {
                    text: String(Weather.data?.sunset ?? "--:--")
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.Medium
                    color: card.colText
                }
                MaterialSymbol { text: "bedtime"; iconSize: 15; color: card.colSub; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        // Anillos
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 4
            y: 250
            spacing: 12

            Ring {
                icon: "air"
                frac: Math.min(1, card._windKmh / 60)
                valueText: isNaN(card._windNum) ? "--" : Math.round(card._windNum) + " " + card._windUnit
                label: "Viento"
            }
            Ring {
                icon: "water_drop"
                frac: Math.min(1, card._hum / 100)
                valueText: Math.round(card._hum) + "%"
                label: "Humedad"
            }
            Ring {
                icon: "rainy"
                frac: Math.min(1, card._precip / 10)
                valueText: String(Weather.data?.precip ?? "--")
                label: "Lluvia"
            }
            Ring {
                icon: "thermostat"
                frac: isNaN(card._feels) ? 0 : Math.max(0, Math.min(1, (card._feels + 5) / 45))
                valueText: card._fmtTemp(Weather.data?.tempFeelsLike, true) + (card._fahrenheit ? "F" : "C")
                label: "Sensación"
            }
        }
    }

    // ═══════════════ Componentes ═══════════════
    component Ring: Item {
        id: ring
        property string icon: ""
        property real frac: 0
        property string valueText: ""
        property string label: ""
        width: 66
        height: 92

        property real shown: 0
        Component.onCompleted: ring.shown = ring.frac
        Behavior on shown {
            enabled: Appearance.animationsEnabled
            NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
        }
        onFracChanged: ring.shown = ring.frac
        onShownChanged: ringCanvas.requestPaint()

        Canvas {
            id: ringCanvas
            x: 1
            y: 0
            width: 64
            height: 64
            Component.onCompleted: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const c = width / 2, r = c - 5;
                ctx.lineCap = "round";
                ctx.lineWidth = 5;
                ctx.strokeStyle = ColorUtils.applyAlpha(card.colPrimary, 0.22);
                ctx.beginPath();
                ctx.arc(c, c, r, 0, Math.PI * 2);
                ctx.stroke();
                if (ring.shown > 0.005) {
                    ctx.strokeStyle = card.colPrimary;
                    ctx.beginPath();
                    ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * ring.shown);
                    ctx.stroke();
                }
            }
        }
        MaterialSymbol {
            x: 1 + 32 - width / 2
            y: 32 - height / 2
            text: ring.icon
            iconSize: 20
            color: card.colPrimary
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 66
            text: ring.valueText
            font.pixelSize: Appearance.font.pixelSize.small
            font.weight: Font.Bold
            color: card.colPrimary
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 80
            text: ring.label
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: card.colSub
        }
    }
}
