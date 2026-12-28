pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Estado de la interfaz (qué panel está abierto). Los atajos de teclado los
// define Wayfire (plugin command) y llaman a: qs -c quantum ipc call shell <función>
Singleton {
    id: root

    property bool launcherOpen: false
    property bool clipboardMode: false
    property bool controlCenterOpen: false
    property bool sessionOpen: false
    property bool dashboardOpen: false
    property bool materiumNativeReady: false
    property bool nativeSessionReady: false
    property bool caelestiaNativeReady: false
    property bool caelestiaNativeFailed: false
    readonly property bool caelestiaNativeRequested: nativeSessionReady && Parts.shell === "caelestial" && !Parts.metro && !Parts.mixed && !caelestiaNativeFailed
    function caelestiaCall(action: string, drawer: string): void {
        const args = ["qs", "-p", Quickshell.shellDir + "/modules/caelestial/native/runtime/quantum.qml", "ipc", "call", "quantumCaelestia", action];
        if (drawer) args.push(drawer);
        Quickshell.execDetached(args);
    }
    property bool serpNativeReady: false
    property bool serpNativeFailed: false
    readonly property bool serpNativeRequested: nativeSessionReady && Parts.shell === "serpantium" && !Parts.metro && !Parts.mixed && !serpNativeFailed
    function serpCall(action: string): void {
        Quickshell.execDetached(["qs", "-p", Quickshell.shellDir + "/modules/serpantium/native/src/quickshell/quantum.qml", "ipc", "call", "quantumSerp", action]);
    }
    function materiumCall(action: string): void {
        Quickshell.execDetached(["qs", "-p", Quickshell.shellDir + "/modules/materium/inir-native/runtime/materium.qml", "ipc", "call", "quantumMaterium", action]);
    }
    property bool lunariumAppsOpen: false
    property bool materiumMusicOpen: false
    function toggleMateriumMusic(): void {
        if (locked) return;
        if (materiumNativeReady) { materiumCall("music"); return; }
        const opening = !materiumMusicOpen;
        closeAll();
        materiumMusicOpen = opening;
    }
    // abierto al pasar el mouse por el borde de arriba: se cierra solo al salir
    property bool dashboardHover: false
    property bool dashboardZoneHovered: false
    property bool wallpapersOpen: false
    property bool personalizeOpen: false
    property bool aiOpen: false
    // «Editar escritorio» (clic derecho): tocar cada parte para cambiarla por la de otro estilo y mover las cosas
    property bool editMode: false
    function editDesktop(): void { closeAll(); editMode = true; }
    property bool gameMode: false
    readonly property bool gameModePending: gameModeProcess.running
    property bool gameBarOpen: false

    function toggleGameBar(): void {
        if (locked) return;
        const opening = !gameBarOpen;
        closeAll();
        gameBarOpen = opening;
    }
    // El centro de control mostrando la lista de redes Wi-Fi
    property bool wifiPage: false
    signal lockRequested
    signal snapRequested                    // diseños de ventanas (modules/snap)
    // La bienvenida solo se carga si falta completarla o si alguien la pide (ahorra memoria)
    property bool welcomeRequested: false
    property var welcome: null              // la bienvenida cargada (para el IPC de shell.qml)
    property var whatsNew: null             // la ventana de Novedades (después de actualizar y reiniciar)
    // colores de la carátula de lo que suena (los pone la isla); vacío = los de Quantum
    property var musicColors: []
    function tint(i: int, fallback: color): color { return musicColors.length ? musicColors[i % musicColors.length] : fallback; }
    property bool locked: false             // lo marca Lock.qml (pausa el fondo animado)

    function closeAll(): void {
        gameBarOpen = false;
        lunariumAppsOpen = false;
        launcherOpen = false;
        controlCenterOpen = false;
        sessionOpen = false;
        dashboardOpen = false;
        materiumMusicOpen = false;
        wallpapersOpen = false;
        aiOpen = false;
        wifiPage = false;
        Serp.panel = "";
    }

    function toggleLauncher(clipboard: bool): void {
        if (caelestiaNativeReady && !clipboard) { caelestiaCall("toggle", "launcher"); return; }
        if (serpNativeReady) { serpCall(clipboard ? "clipboard" : "launcher"); return; }
        if (materiumNativeReady && !clipboard) { materiumCall("launcher"); return; }
        // Aurora: Inicio es Spotlight (y el portapapeles, el suyo)
        if (Parts.launcher === "aurora" && Aurora.on) { closeAll(); Aurora.call("spotlight", clipboard ? "clipboard" : "toggle"); return; }
        const opening = !launcherOpen || clipboardMode !== clipboard;
        closeAll();
        clipboardMode = clipboard;
        launcherOpen = opening;
    }

    function toggleControlCenter(): void {
        if (caelestiaNativeReady) { caelestiaCall("toggle", "sidebar"); return; }
        if (serpNativeReady) { serpCall("control"); return; }
        if (materiumNativeReady) { materiumCall("control"); return; }
        if (Parts.cc === "aurora" && Aurora.on) { closeAll(); Aurora.call("controlcenter", "toggle"); return; }
        if (Serp.on) { const p = Serp.panel; closeAll(); Serp.panel = p; Serp.toggle("control"); return; }
        const opening = !controlCenterOpen;
        closeAll();
        controlCenterOpen = opening;
    }

    // Abre el centro de control en la página de redes Wi-Fi.
    function openWifi(): void {
        closeAll();
        wifiPage = true;
        controlCenterOpen = true;
    }

    function toggleDashboard(): void {
        if (caelestiaNativeReady) { caelestiaCall("toggle", "dashboard"); return; }
        if (serpNativeReady) { serpCall("dashboard"); return; }
        if (Serp.on) { const p = Serp.panel; closeAll(); Serp.panel = p; Serp.toggle("clock"); return; }
        const opening = !dashboardOpen;
        closeAll();
        dashboardHover = false;
        dashboardOpen = opening;
    }

    function hoverDashboard(): void {
        if (dashboardOpen || launcherOpen || controlCenterOpen || sessionOpen || wallpapersOpen || aiOpen)
            return;
        dashboardHover = true;
        dashboardOpen = true;
    }

    function toggleWallpapers(): void {
        if (serpNativeReady) { serpCall("wallpaper"); return; }
        const opening = !wallpapersOpen;
        closeAll();
        wallpapersOpen = opening;
    }

    function toggleSession(): void {
        if (caelestiaNativeReady) { caelestiaCall("toggle", "session"); return; }
        const opening = !sessionOpen;
        closeAll();
        sessionOpen = opening;
    }

    function lock(): void {
        if (Quickshell.env("QUANTUM_LIVE") === "1") {
            Quickshell.execDetached(["notify-send", "QuantumBSD", I18n.t("La sesión live no tiene contraseña. El bloqueo estará disponible después de instalar.")]);
            return;
        }
        if (serpNativeReady) serpCall("close");
        if (caelestiaNativeReady) caelestiaCall("close", "");
        closeAll();
        lockRequested();
    }

    function toggleAi(): void {
        const opening = !aiOpen;
        closeAll();
        aiOpen = opening;
    }

    // Personalizar es una ventana normal: abrirla no cierra ni la cierran los paneles.
    function personalize(): void {
        closeAll();
        personalizeOpen = !personalizeOpen;
    }

    // Abre Personalizar directo en una página (ej. «display» desde la luz nocturna)
    function personalizePage(page: string): void {
        closeAll();
        Settings.setUi("page", page);
        personalizeOpen = true;
    }

    function toggleNightLight(): void {
        Settings.set("display", "nightLight", !Settings.display.nightLight);
    }

    // Modo juego: quita animaciones y desenfoque de Wayfire para ganar FPS.
    function requestGameMode(on: bool): void {
        if (!gameBarOpen || locked || gameModeProcess.running)
            return;
        gameModeProcess.command = ["quantum-theme", "gamemode", on ? "on" : "off"];
        gameModeProcess.running = true;
    }

    Process {
        id: gameModeProcess
        command: ["quantum-theme", "gamemode", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const result = text.trim();
                if (result === "on" || result === "off")
                    root.gameMode = result === "on";
            }
        }
    }

    function focusInstallationMedia(): void {
        const job = Wm.windows.find(w =>
            ["quantum-install-media", "quantum-welcome-media"].includes(w.appId)
            || w.title === "QuantumBSD · Instalando"
            || (w.appId === "quantum-installer" && w.fullscreen));
        if (job && !job.activated) job.activate();
    }

    function addQuantumWidget(type: string, x: real, y: real): void {
        if (!["clock", "aero-clock", "weather", "notes", "sysmon"].includes(type)) return;
        const widgets = (Settings.appearance.desktopWidgets ?? []).slice();
        widgets.push({id: type + Date.now(), type: type,
            x: Math.max(0, Math.min(1, x)), y: Math.max(0, Math.min(1, y)), text: ""});
        Settings.set("appearance", "desktopWidgets", widgets);
    }

    function placeQuantumWidget(type: string, x: real, y: real): void {
        const widgets = (Settings.appearance.desktopWidgets ?? []).slice();
        const index = widgets.findIndex(widget => widget.type === type);
        if (index < 0) { root.addQuantumWidget(type, x, y); return; }
        widgets[index] = Object.assign({}, widgets[index], {
            x: Math.max(0, Math.min(1, x)), y: Math.max(0, Math.min(1, y))});
        Settings.set("appearance", "desktopWidgets", widgets);
    }

    function removeQuantumWidget(type: string): void {
        const widgets = (Settings.appearance.desktopWidgets ?? []).slice();
        const index = widgets.findIndex(widget => widget.type === type);
        if (index < 0) return;
        widgets.splice(index, 1);
        Settings.set("appearance", "desktopWidgets", widgets);
    }

    IpcHandler {
        target: "shell"
        function addQuantumWidget(type: string, x: real, y: real): void { root.addQuantumWidget(type, x, y); }
        function placeQuantumWidget(type: string, x: real, y: real): void { root.placeQuantumWidget(type, x, y); }
        function removeQuantumWidget(type: string): void { root.removeQuantumWidget(type); }

        function focusInstallationMedia(): void { root.focusInstallationMedia(); }
        function climate(): void { Weather.openApp(); }

        function launcher(): void { root.toggleLauncher(false); }
        function clipboard(): void { root.toggleLauncher(true); }
        function controlCenter(): void { root.toggleControlCenter(); }
        function materiumMusic(): void { root.toggleMateriumMusic(); }
        function wifi(): void { root.openWifi(); }
        function session(): void { root.toggleSession(); }
        function dashboard(): void { root.toggleDashboard(); }
        function wallpapers(): void { root.toggleWallpapers(); }
        function setWallpaper(path: string): void {
            if (path.startsWith("/") && /\.(png|jpe?g|webp|bmp|gif|mp4|webm|mkv|mov|m4v)$/i.test(path))
                Settings.set("appearance", "wallpaper", path);
        }
        function personalize(): void { root.personalize(); }
        function editDesktop(): void { root.editDesktop(); }
        function personalizePage(page: string): void { root.personalizePage(page); }   // la usa Aurora («Estilos de Quantum…»)
        function nightLight(): void { root.toggleNightLight(); }
        function ai(): void { root.toggleAi(); }
        function snapLayouts(): void { root.snapRequested(); }
        function sound(name: string): void { Sounds.play(name); }
        function lock(): void { root.lock(); }
        // Los atajos de instalaciones anteriores llamaban a gameMode.
        function gameMode(): void { root.toggleGameBar(); }
        function gameBar(): void { root.toggleGameBar(); }
        function gameCapture(): void { GameTools.action("screenshot"); }
        function gameRecord(): void { GameTools.action("record"); }
        function gameReplay(): void { GameTools.action("save"); }
        function appSlot(n: int): void { Wm.activateSlot(n); }
        function brightnessUp(): void { Brightness.step(0.05); }
        function brightnessDown(): void { Brightness.step(-0.05); }
    }
}
