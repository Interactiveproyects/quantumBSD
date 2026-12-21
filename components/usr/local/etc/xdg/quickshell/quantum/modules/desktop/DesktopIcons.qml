import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.components
import qs.modules.materium

// Escritorio como en Windows: íconos (clic selecciona, Ctrl+clic suma, doble clic abre), cuadro de selección celeste
// al arrastrar sobre el escritorio vacío, mover varios íconos a la vez y el menú del clic derecho (Ver, Ordenar por,
// Actualizar, Nuevo…). También los widgets. Va encima del fondo y debajo de las ventanas.
PanelWindow {
    id: win

    screen: Quickshell.screens[0]
    readonly property var widgets: Settings.appearance.desktopWidgets ?? []
    // aunque los íconos estén ocultos, el escritorio sigue recibiendo el clic derecho (para volver a mostrarlos)
    visible: Desktop.dir !== "" || widgets.length > 0
    WlrLayershell.namespace: "quantum-desktop-icons"
    WlrLayershell.layer: WlrLayer.Bottom
    // las notas necesitan teclado: se le da al escritorio solo al hacer clic en él
    WlrLayershell.keyboardFocus: widgets.some(x => x.type === "notes") ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal          // respeta la barra y el dock
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    // tamaño de los íconos (Ver › grandes / medianos / pequeños)
    readonly property string iconSize: Settings.appearance.desktopIconSize ?? "medium"
    readonly property var sizes: ({ small: [78, 92, 32], medium: [96, 108, 48], large: [124, 142, 72] })
    readonly property int cellW: (sizes[iconSize] ?? sizes.medium)[0]
    readonly property int cellH: (sizes[iconSize] ?? sizes.medium)[1]
    readonly property int iconPx: (sizes[iconSize] ?? sizes.medium)[2]
    readonly property int pad: 14
    readonly property int rows: Math.max(1, Math.floor((height - 2 * pad) / cellH))
    readonly property int cols: Math.max(1, Math.floor((width - 2 * pad) / cellW))
    // se recalcula cuando cambian los archivos o las casillas guardadas
    property var slots: ({})
    function relayout(): void { Desktop.sortRows = rows; slots = Desktop.layout(rows); }
    onRowsChanged: relayout()
    Connections { target: Desktop.files; function onCountChanged() { win.relayout(); } }
    Connections { target: Desktop; function onDirChanged() { win.relayout(); } }
    Timer { interval: 400; running: true; onTriggered: win.relayout() }   // la carpeta termina de leerse

    // ------------------------------------------------------------ selección (varios íconos)
    property var sel: ({})                       // nombre → true
    readonly property var selKeys: Object.keys(sel)
    function isSel(k: string): bool { return sel[k] === true; }
    function selectOnly(k: string): void { const o = {}; o[k] = true; sel = o; }
    function toggleSel(k: string): void { const o = Object.assign({}, sel); if (o[k]) delete o[k]; else o[k] = true; sel = o; }
    function clearSel(): void { sel = ({}); }

    // cuadro de selección (celeste, como en Windows)
    property bool banding: false
    property point bandA: Qt.point(0, 0)
    property point bandB: Qt.point(0, 0)
    property var bandBase: ({})                  // con Ctrl: lo que ya estaba seleccionado
    function bandUpdate(): void {
        const x0 = Math.min(bandA.x, bandB.x), x1 = Math.max(bandA.x, bandB.x);
        const y0 = Math.min(bandA.y, bandB.y), y1 = Math.max(bandA.y, bandB.y);
        const o = Object.assign({}, bandBase);
        for (const k of Object.keys(slots)) {
            if (!Desktop.enabled) continue;
            const ix = pad + slots[k][0] * cellW, iy = pad + slots[k][1] * cellH;
            if (ix + cellW - 8 > x0 && ix + 8 < x1 && iy + cellH - 8 > y0 && iy + 8 < y1) o[k] = true;
        }
        sel = o;
    }

    // arrastre de varios: el ícono que se arrastra y cuánto se movió (los demás seleccionados lo siguen)
    property string dragKey: ""
    property real dragDx: 0
    property real dragDy: 0

    // la Papelera: se abre cuando le acercas un archivo arrastrándolo, y al soltarlo encima se elimina
    readonly property string trashKey: "\u0001papelera"
    readonly property bool trashHot: {
        if (dragKey === "" || dragKey === trashKey || !Desktop.enabled) return false;
        const s = slots[dragKey], t = slots[trashKey];
        if (!s || !t) return false;
        const dx = (s[0] - t[0]) * cellW + dragDx, dy = (s[1] - t[1]) * cellH + dragDy;
        return Math.abs(dx) < cellW * 0.62 && Math.abs(dy) < cellH * 0.62;
    }

    // menú: "" = cerrado; si no, a qué pertenece (escritorio vacío "\u0002", varios "\u0005", widget "\u0004")
    property string menuFor: ""
    property var menuItem: null
    property point menuAt: Qt.point(0, 0)
    property int subOpen: -1                     // fila con submenú abierto
    function openMenu(key: string, item: var, x: real, y: real): void {
        menuFor = key; menuItem = item; subOpen = -1;
        menuAt = Qt.point(x, y);
    }
    function closeMenu(): void { menuFor = ""; menuItem = null; subOpen = -1; }

    // escritorio vacío: clic quita la selección, arrastrar dibuja el cuadro, clic derecho abre el menú
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: e => {
            if (e.button === Qt.RightButton) { win.clearSel(); win.openMenu("\u0002", null, e.x, e.y); return; }
            win.closeMenu();
            const ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
            win.bandBase = ctrl ? Object.assign({}, win.sel) : ({});
            if (!ctrl) win.clearSel();
            win.bandA = Qt.point(e.x, e.y); win.bandB = win.bandA;
            win.banding = true;
        }
        onPositionChanged: e => { if (win.banding) { win.bandB = Qt.point(e.x, e.y); win.bandUpdate(); } }
        onReleased: win.banding = false
    }
    Rectangle {
        visible: win.banding && (Math.abs(win.bandB.x - win.bandA.x) > 2 || Math.abs(win.bandB.y - win.bandA.y) > 2)
        x: Math.min(win.bandA.x, win.bandB.x); y: Math.min(win.bandA.y, win.bandB.y)
        width: Math.abs(win.bandB.x - win.bandA.x); height: Math.abs(win.bandB.y - win.bandA.y)
        color: Qt.rgba(0.27, 0.6, 1.0, 0.22)
        border.width: 1; border.color: Qt.rgba(0.45, 0.74, 1.0, 0.95)
        z: 50
    }

    // ------------------------------------------------------------ un ícono
    component DeskIcon: Item {
        id: ic
        property string key: ""           // nombre del archivo (o la Papelera)
        property string path: ""
        property string title: ""
        property string iconName: ""
        property string thumb: ""
        property bool isDesktopFile: false
        readonly property var slot: win.slots[key] ?? [0, 0]
        readonly property real homeX: win.pad + slot[0] * win.cellW
        readonly property real homeY: win.pad + slot[1] * win.cellH
        readonly property bool on: win.isSel(key)
        readonly property bool isTrash: key === win.trashKey
        readonly property bool hot: isTrash && win.trashHot          // la Papelera, con un archivo encima
        // los otros seleccionados siguen al que se arrastra
        readonly property bool follows: win.dragKey !== "" && win.dragKey !== key && on
        width: win.cellW; height: win.cellH
        x: homeX + (follows ? win.dragDx : 0)
        y: homeY + (follows ? win.dragDy : 0)
        z: area.drag.active || follows ? 10 : 0
        Behavior on x { enabled: !area.drag.active && win.dragKey === ""; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: !area.drag.active && win.dragKey === ""; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        opacity: area.drag.active || follows ? 0.8 : 1
        // lo que se arrastra se achica al pasar sobre la Papelera
        scale: (area.drag.active || follows) && win.trashHot ? 0.72 : 1
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent; anchors.margins: 3
            radius: 4
            color: ic.on ? Qt.rgba(0.47, 0.73, 1.0, area.containsMouse ? 0.38 : 0.30) : area.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
            border.width: ic.on ? 1 : 0
            border.color: Qt.rgba(0.6, 0.82, 1.0, 0.75)
        }
        Item {
            id: pic
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8; width: win.iconPx + 4; height: win.iconPx + 4
            scale: ic.hot ? 1.22 : 1
            Behavior on scale { SpringAnimation { spring: 4; damping: 0.22; epsilon: 0.002 } }
            // brillo detrás de la Papelera abierta
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 1.5; height: width; radius: width / 2
                color: Theme.alpha(Theme.primary, 0.28)
                opacity: ic.hot ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }
            AppIcon { anchors.centerIn: parent; size: win.iconPx; name: ic.iconName; visible: ic.thumb === ""
                      opacity: ic.hot ? 0 : 1; Behavior on opacity { NumberAnimation { duration: 140 } } }
            // la Papelera abierta: el tacho con la tapa levantada (dibujado, para poder abrirla)
            Item {
                visible: ic.isTrash
                anchors.centerIn: parent
                width: win.iconPx; height: win.iconPx
                opacity: ic.hot ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 140 } }
                readonly property real u: width / 48
                Rectangle {        // el cuerpo
                    x: 10 * parent.u; y: 16 * parent.u; width: 28 * parent.u; height: 28 * parent.u
                    radius: 4 * parent.u
                    gradient: Gradient { GradientStop { position: 0; color: "#F2F4F8" } GradientStop { position: 1; color: "#C9D0DB" } }
                    border.width: Math.max(1, 1.5 * parent.u); border.color: "#7D8796"
                    Row {
                        anchors.centerIn: parent; spacing: 5 * parent.parent.u
                        Repeater { model: 3; Rectangle { width: Math.max(1, 2 * parent.parent.parent.u); height: 18 * parent.parent.parent.u; radius: 1; color: "#8E98A8" } }
                    }
                }
                Item {             // la tapa, que se levanta y gira
                    x: 7 * parent.u; y: 10 * parent.u; width: 34 * parent.u; height: 6 * parent.u
                    transformOrigin: Item.BottomLeft
                    rotation: ic.hot ? -32 : 0
                    Behavior on rotation { SpringAnimation { spring: 3.5; damping: 0.2; epsilon: 0.2 } }
                    Rectangle { anchors.fill: parent; radius: 3 * parent.parent.u; color: "#E7EBF1"; border.width: Math.max(1, 1.5 * parent.parent.u); border.color: "#7D8796" }
                    Rectangle { x: parent.width / 2 - 5 * parent.parent.u; y: -4 * parent.parent.u; width: 10 * parent.parent.u; height: 5 * parent.parent.u
                                radius: 2 * parent.parent.u; color: "transparent"; border.width: Math.max(1, 1.5 * parent.parent.u); border.color: "#7D8796" }
                }
            }
            ClippingRectangle {
                visible: ic.thumb !== ""
                anchors.centerIn: parent
                width: win.iconPx + 4; height: Math.round(win.iconPx * 0.82); radius: 6
                color: "transparent"
                border.width: 2; border.color: "white"
                Image { anchors.fill: parent; source: ic.thumb; sourceSize: Qt.size(win.iconPx * 2, win.iconPx * 2); fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
        }
        // nombre con sombra, legible sobre cualquier fondo
        Txt {
            x: 5; y: pic.y + pic.height + 7; width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            text: ic.hot ? I18n.t("Suelta para eliminar") : ic.title; color: Qt.rgba(0, 0, 0, 0.75)
            font.pixelSize: Theme.textSmall; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
        }
        Txt {
            x: 4; y: pic.y + pic.height + 6; width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            text: ic.hot ? I18n.t("Suelta para eliminar") : ic.title; color: "white"
            font.pixelSize: Theme.textSmall; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            drag.target: ic
            drag.threshold: 8
            property bool ctrl: false
            onPressed: e => {
                ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
                if (e.button === Qt.RightButton) {
                    if (!win.isSel(ic.key)) win.selectOnly(ic.key);
                    const p = ic.mapToItem(win.contentItem, e.x, e.y);
                    win.openMenu(win.selKeys.length > 1 ? "\u0005" : ic.key, ic, p.x, p.y);
                    return;
                }
                win.closeMenu();
                if (ctrl) win.toggleSel(ic.key);
                else if (!win.isSel(ic.key)) win.selectOnly(ic.key);
            }
            onPositionChanged: {
                if (drag.active) {
                    win.dragKey = ic.key;
                    win.dragDx = ic.x - ic.homeX; win.dragDy = ic.y - ic.homeY;
                }
            }
            onDoubleClicked: e => { if (e.button === Qt.LeftButton) Desktop.open(ic.path, ic.isDesktopFile); }
            onReleased: {
                const moved = win.dragKey === ic.key;
                // soltado sobre la Papelera: a la papelera (todos los seleccionados), sin mover nada
                if (moved && win.trashHot) {
                    for (const p of win.paths()) Desktop.toTrash(p);
                    Sounds.play("whoosh");
                    win.clearSel();
                    win.dragKey = ""; win.dragDx = 0; win.dragDy = 0;
                    ic.x = Qt.binding(() => ic.homeX + (ic.follows ? win.dragDx : 0));
                    ic.y = Qt.binding(() => ic.homeY + (ic.follows ? win.dragDy : 0));
                    return;
                }
                if (!moved) {
                    // clic sin arrastrar sobre uno de varios seleccionados: queda solo ese (como en Windows)
                    if (!ctrl && win.selKeys.length > 1) win.selectOnly(ic.key);
                    return;
                }
                const dc = Math.round(win.dragDx / win.cellW), dr = Math.round(win.dragDy / win.cellH);
                if (win.selKeys.length > 1) {
                    Desktop.moveMany(win.selKeys, dc, dr, win.slots, win.cols, win.rows);
                } else {
                    // a la casilla más cercana
                    const c = Math.max(0, Math.min(win.cols - 1, Math.round((ic.x - win.pad) / win.cellW)));
                    const r = Math.max(0, Math.min(win.rows - 1, Math.round((ic.y - win.pad) / win.cellH)));
                    Desktop.move(ic.key, c, r, win.slots);
                }
                win.dragKey = ""; win.dragDx = 0; win.dragDy = 0;
                win.relayout();
                ic.x = Qt.binding(() => ic.homeX + (ic.follows ? win.dragDx : 0));
                ic.y = Qt.binding(() => ic.homeY + (ic.follows ? win.dragDy : 0));
            }
        }
    }

    // ------------------------------------------------------------ widgets
    readonly property var widgetTypes: [
        { type: "clock", i: "schedule", t: I18n.t("Reloj") }, { type: "weather", i: "partly_cloudy_day", t: I18n.t("Clima") },
        { type: "notes", i: "sticky_note_2", t: I18n.t("Notas") }, { type: "sysmon", i: "monitoring", t: I18n.t("Uso del PC") }]
    function addWidget(type: string, x: real, y: real): void {
        const list = (Settings.appearance.desktopWidgets ?? []).slice();
        list.push({ id: type + Date.now(), type: type, x: Math.max(0, Math.min(1, x)), y: Math.max(0, Math.min(1, y)), text: "" });
        Settings.set("appearance", "desktopWidgets", list);
    }
    function removeWidget(id: string): void {
        Settings.set("appearance", "desktopWidgets", (Settings.appearance.desktopWidgets ?? []).filter(o => o.id !== id));
    }
    Repeater {
        model: win.widgets
        DesktopWidget {
            required property var modelData
            data_: modelData
            area: win.contentItem
            z: 5
            onMenu: (d, x, y) => win.openMenu("\u0004", d, x, y)
        }
    }

    // ------------------------------------------------------------ los íconos
    DeskIcon {
        visible: Desktop.enabled
        key: "\u0001papelera"
        path: "trash"
        title: I18n.t("Papelera")
        iconName: Desktop.trashFull ? "user-trash-full" : "user-trash"
    }
    Repeater {
        model: Desktop.enabled ? Desktop.files : null
        DeskIcon {
            id: f
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            required property string fileSuffix
            // la extensión es lo que va tras el ÚLTIMO punto (fileSuffix devuelve «google.Chrome.desktop» en las apps
            // de Flatpak, y por eso no se reconocían como apps)
            readonly property string ext: fileName.indexOf(".") > 0 ? fileName.split(".").pop().toLowerCase() : ""
            key: fileName
            path: filePath
            isDesktopFile: !fileIsDir && ext === "desktop"
            // los .desktop muestran el nombre y el ícono de la app
            title: isDesktopFile ? (entry.name || fileName.replace(/\.desktop$/, "")) : fileName
            iconName: fileIsDir ? "folder" : isDesktopFile ? entry.icon : Desktop.iconForSuffix(ext)
            thumb: !fileIsDir && ["png", "jpg", "jpeg", "webp", "gif", "bmp"].includes(ext) ? "file://" + filePath : ""

            QtObject {
                id: entry
                property string name: ""
                property string icon: "application-x-executable"
            }
            FileView {
                path: f.isDesktopFile ? f.filePath : ""
                printErrors: false
                // al anclar una app el archivo aparece antes de terminar de copiarse: se vuelve a leer al cambiar
                // (si no, quedaba con el nombre del archivo, p. ej. «com.google.Chrome.desktop»)
                watchChanges: true
                onFileChanged: reload()
                onLoaded: {
                    const t = text();
                    const sec = t.split(/^\[/m).find(s => s.startsWith("Desktop Entry]")) ?? t;
                    const loc = I18n.qlocale.name;                 // p. ej. es_CL
                    const get = k => {
                        for (const key of [k + "[" + loc + "]", k + "[" + loc.split("_")[0] + "]", k]) {
                            const m = sec.match(new RegExp("^" + key.replace(/[\[\]]/g, "\\$&") + "=(.*)$", "m"));
                            if (m) return m[1].trim();
                        }
                        return "";
                    };
                    entry.name = get("Name");
                    entry.icon = get("Icon") || "application-x-executable";
                }
            }
        }
    }

    // ------------------------------------------------------------ menú de clic derecho (como el de Windows)
    function paths(): var {
        const out = [];
        for (let i = 0; i < Desktop.files.count; i++) {
            const n = Desktop.files.get(i, "fileName");
            if (win.isSel(n)) out.push(Desktop.files.get(i, "filePath"));
        }
        return out;
    }
    readonly property var menuItems: {
        const k = menuFor;
        // el elemento se guarda aquí: al tocar una opción el menú se cierra (menuItem = null) antes de ejecutarla
        const it = win.menuItem;
        if (k === "\u0004") return [{ i: "close", t: I18n.t("Quitar widget"), f: () => win.removeWidget(it.id), danger: true }];
        if (k === "\u0002") {
            const sz = win.iconSize;
            return [
                { i: "visibility", t: I18n.t("Ver"), sub: [
                    { t: I18n.t("Íconos grandes"), check: sz === "large", f: () => Settings.set("appearance", "desktopIconSize", "large") },
                    { t: I18n.t("Íconos medianos"), check: sz === "medium", f: () => Settings.set("appearance", "desktopIconSize", "medium") },
                    { t: I18n.t("Íconos pequeños"), check: sz === "small", f: () => Settings.set("appearance", "desktopIconSize", "small") },
                    { sep: true },
                    { t: I18n.t("Mostrar los íconos del escritorio"), check: Desktop.enabled, f: () => Settings.set("appearance", "desktopIcons", !Desktop.enabled) }] },
                { i: "sort", t: I18n.t("Ordenar por"), sub: [
                    { t: I18n.t("Nombre"), f: () => Desktop.sortBy("name") },
                    { t: I18n.t("Tamaño"), f: () => Desktop.sortBy("size") },
                    { t: I18n.t("Tipo de elemento"), f: () => Desktop.sortBy("type") },
                    { t: I18n.t("Fecha de modificación"), f: () => Desktop.sortBy("date") }] },
                { i: "refresh", t: I18n.t("Actualizar"), f: () => win.relayout() },
                { sep: true },
                { i: "add_box", t: I18n.t("Nuevo"), sub: [
                    { i: "create_new_folder", t: I18n.t("Carpeta"), f: () => Desktop.newFolder() },
                    { i: "description", t: I18n.t("Documento de texto"), f: () => Desktop.newTextFile() }] },
                ...(Shell.materiumNativeReady ? [
                    { i: "widgets", t: I18n.t("Widgets de iNiR"), f: () => Quickshell.execDetached(["qs", "-p", Quickshell.shellDir + "/modules/materium/inir-native/runtime/materium.qml", "ipc", "call", "materiumStart", "widgets"]) }
                ] : []),
                { i: "widgets", t: I18n.t("Widgets"), sub: win.widgetTypes.map(o => ({ i: o.i, t: o.t,
                    f: () => win.addWidget(o.type, win.menuAt.x / Math.max(1, win.width - 260), win.menuAt.y / Math.max(1, win.height - 200)) })) },
                { sep: true },
                { i: "terminal", t: I18n.t("Abrir en Terminal"), f: () => Desktop.openTerminal() },
                { i: "folder_open", t: I18n.t("Abrir la carpeta Escritorio"), f: () => Desktop.open(Desktop.dir, false) },
                { sep: true },
                { i: "wallpaper", t: I18n.t("Cambiar fondo de pantalla"), f: () => Shell.toggleWallpapers() },
                { i: "desktop_windows", t: I18n.t("Configuración de pantalla"), f: () => Shell.personalizePage("display") },
                { i: "dashboard_customize", t: I18n.t("Editar escritorio"), f: () => Shell.editDesktop() },
                { i: "palette", t: I18n.t("Personalizar"), f: () => Shell.personalize() }];
        }
        if (k === "\u0005") return [
            { i: "open_in_new", t: I18n.t("Abrir"), f: () => { for (const p of win.paths()) Desktop.open(p, p.endsWith(".desktop")); } },
            { sep: true },
            { i: "delete", t: I18n.t("Mover a la papelera"), f: () => { for (const p of win.paths()) Desktop.toTrash(p); win.clearSel(); }, danger: true }];
        if (k === "\u0001papelera") return [
            { i: "open_in_new", t: I18n.t("Abrir"), f: () => Desktop.open("trash", false) },
            { i: "delete_forever", t: I18n.t("Vaciar la papelera"), f: () => Desktop.emptyTrash(), danger: true }];
        if (k !== "") return [
            { i: "open_in_new", t: I18n.t("Abrir"), f: () => Desktop.open(it.path, it.isDesktopFile) },
            { i: "folder_open", t: I18n.t("Mostrar en Archivos"), f: () => Desktop.showInFiles(it.path) },
            { sep: true },
            { i: "delete", t: I18n.t("Mover a la papelera"), f: () => Desktop.toTrash(it.path), danger: true }];
        return [];
    }

    component MenuList: Rectangle {
        id: ml
        property var items: []
        property bool isSub: false
        signal rowHovered(int index, real rowY)
        width: isSub ? 310 : 250
        height: listCol.implicitHeight + 12
        radius: Theme.radius
        readonly property bool materiumGlass: Parts.shell === "materium" && Settings.appearance.blur
        color: materiumGlass ? "transparent" : Theme.alpha(Theme.surface, 0.98)
        border.width: materiumGlass ? 0 : 1; border.color: Theme.outlineVariant
        Loader {
            anchors.fill: parent
            active: ml.visible && ml.materiumGlass
            sourceComponent: PanelGlass {
                radius: ml.radius
                position: Qt.point(ml.x, ml.y)
                screenSize: Qt.size(win.width, win.height)
            }
        }
        Column {
            id: listCol
            x: 6; y: 6; width: parent.width - 12
            Repeater {
                model: ml.items
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: listCol.width
                    height: row.modelData.sep ? 9 : 36
                    Rectangle { visible: !!row.modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Theme.outlineVariant }
                    Rectangle {
                        visible: !row.modelData.sep
                        anchors.fill: parent; radius: Theme.radiusSmall
                        color: rowArea.containsMouse || (!ml.isSub && win.subOpen === row.index) ? Theme.surfaceHigh : "transparent"
                    }
                    Icon {
                        visible: !row.modelData.sep && (!!row.modelData.i || !!row.modelData.check)
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.check !== undefined ? (row.modelData.check ? "check" : "") : (row.modelData.i ?? "")
                        size: 18
                        color: row.modelData.danger ? Theme.error : row.modelData.check ? Theme.primary : Theme.fgMuted
                    }
                    Txt {
                        visible: !row.modelData.sep
                        x: 40; anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.t ?? ""
                        color: row.modelData.danger ? Theme.error : Theme.fg
                    }
                    Icon {
                        visible: !!row.modelData.sub
                        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                        text: "chevron_right"; size: 18; color: Theme.fgMuted
                    }
                    MouseArea {
                        id: rowArea
                        enabled: !row.modelData.sep
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: if (containsMouse) ml.rowHovered(row.index, row.y)
                        onClicked: {
                            if (row.modelData.sub) { ml.rowHovered(row.index, row.y); return; }
                            const f = row.modelData.f; win.closeMenu(); f();
                        }
                    }
                }
            }
        }
    }
    MenuList {
        id: menu
        visible: win.menuFor !== ""
        items: win.menuItems
        x: Math.min(win.menuAt.x, win.width - width - 8)
        y: Math.min(win.menuAt.y, win.height - height - 8)
        z: 100
        property real subY: 0
        onRowHovered: (i, ry) => { win.subOpen = (items[i] && items[i].sub) ? i : -1; subY = ry; }
    }
    MenuList {
        id: submenu
        isSub: true
        visible: menu.visible && win.subOpen >= 0 && !!(win.menuItems[win.subOpen] && win.menuItems[win.subOpen].sub)
        items: visible ? win.menuItems[win.subOpen].sub : []
        // a la derecha del menú (o a la izquierda si no cabe), a la altura de su fila
        x: menu.x + menu.width + width + 4 < win.width ? menu.x + menu.width + 2 : menu.x - width - 2
        y: Math.min(menu.y + menu.subY, win.height - height - 8)
        z: 101
    }

    IpcHandler {
        target: "desktop"
        function pin(id: string): void { Desktop.pinApp(id); }
        function newFolder(): void { Desktop.newFolder(); }
    }
}
