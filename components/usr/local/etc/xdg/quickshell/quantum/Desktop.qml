import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "modules"
import "modules/bar"
import "modules/launcher"
import "modules/controlcenter"
import "modules/dashboard"
import "modules/wallpapers"
import "modules/notifications"
import "modules/personalize"
import "modules/assistant"
import "modules/snap"
import "modules/island"
import "modules/gamemode"
import "modules/osd"
import "modules/session"
import "modules/welcome"
import "modules/whatsnew"
import "modules/lock"
import "modules/serpantium"
import "modules/caelestial"
import "modules/desktop"
import "modules/nimbus"
import "modules/materium"
import "modules/lunarium"
import "modules/updates"
import "modules/editmode"

Scope {
    id: desktopRoot
    property bool startupRevealed: false
    onStartupRevealedChanged: Shell.nativeSessionReady = startupRevealed
    // Los paneles grandes se crean la primera vez que se abren (ahorra memoria en reposo).
    property bool launcherLoaded: false
    property bool controlCenterLoaded: false
    property bool dashboardLoaded: false
    property bool sessionLoaded: false
    property int pendingDashboardTab: 0
    Connections {
        target: Shell
        function onLauncherOpenChanged(): void { if (Shell.launcherOpen) desktopRoot.launcherLoaded = true; }
        function onControlCenterOpenChanged(): void { if (Shell.controlCenterOpen) desktopRoot.controlCenterLoaded = true; }
        function onDashboardOpenChanged(): void { if (Shell.dashboardOpen) desktopRoot.dashboardLoaded = true; }
        function onSessionOpenChanged(): void { if (Shell.sessionOpen) desktopRoot.sessionLoaded = true; }
    }
    Background {}
    LazyLoader { active: Parts.top === "lunarium"; Lunarium {} }
    MateriumNative {}
    SerpantinumNative {}
    CaelestiaNative {}
    // íconos del escritorio: los de Quantum, o los de Aurora (ver Parts: se pueden mezclar)
    LazyLoader { active: Parts.desk !== "aurora"; DesktopIcons {} }   // (los íconos se ocultan con appearance.desktopIcons; el clic derecho sigue)
    BatteryWatch {}
    OutputsWatch {}
    // La barra de arriba y el dock salen de Parts: los del estilo, o mezclados (Personalizar → Estilos → Mezclar)
    LazyLoader { active: Parts.top === "caelestial" && !Shell.caelestiaNativeReady; Scope { Bar {} DashboardZone {} } }
    // Nimbus: píldoras arriba (la del centro se vuelve el panel)
    LazyLoader { active: Parts.top === "nimbus"; NimbusBar {} }
    LazyLoader { active: Parts.top === "materium" && !Shell.materiumNativeReady; Scope { MateriumBar {} DashboardZone {} } }
    LazyLoader { active: Parts.shell === "materium" && Shell.materiumMusicOpen && !Shell.locked; MateriumMusicPanel {} }
    LazyLoader { active: Parts.top === "serpantium" && !Shell.serpNativeReady; Scope { SerpBar {} SerpPanels {} SerpLauncher {} } }
    // abajo: el dock de Quantum (con los colores del estilo de arriba)
    LazyLoader { active: Parts.dock === "quantum" && !Shell.materiumNativeReady && !Shell.serpNativeReady && !Shell.caelestiaNativeReady; Dock {} }
    Lock {}
    Popups {}
    Osd {}
    LazyLoader { active: desktopRoot.launcherLoaded; Launcher {} }
    LazyLoader { active: desktopRoot.controlCenterLoaded; ControlCenter {} }
    LazyLoader {
        id: dashboardLoader
        active: desktopRoot.dashboardLoaded
        Dashboard {}
        onItemChanged: if (item) { item.tab = desktopRoot.pendingDashboardTab; desktopRoot.pendingDashboardTab = 0; }
    }
    IpcHandler {
        target: "dashboard"
        function open(tab: int): void {
            if (!dashboardLoader.item) desktopRoot.pendingDashboardTab = tab;
            if (!Shell.dashboardOpen) Shell.toggleDashboard();
            if (dashboardLoader.item) dashboardLoader.item.tab = tab;
        }
    }
    WallpaperPicker {}
    Personalize {}
    Assistant {}
    LazyLoader { active: desktopRoot.sessionLoaded; SessionMenu {} }
    SnapLayouts {}
    LazyLoader { active: !Aurora.bar && !Shell.materiumNativeReady; Island {} }   // con la barra de Aurora no hay isla
    GameModeFx {}
    LazyLoader { active: Shell.gameBarOpen && !Shell.locked; GameBar {} }
    CursorTrail {}
    LazyLoader { active: Shell.editMode; EditMode {} }   // «Editar escritorio» (clic derecho)
    LazyLoader { active: desktopRoot.startupRevealed && (!Settings.ui.welcomed || Shell.welcomeRequested); Welcome {} }
    IpcHandler {
        target: "welcome"
        function open(): void { if (Shell.welcome) Shell.welcome.show(); else Shell.welcomeRequested = true; }
        function close(): void { if (Shell.welcome) Shell.welcome.open = false; }
        function next(): void { if (Shell.welcome) Shell.welcome.step = Math.min(4, Shell.welcome.step + 1); }
        function step(n: int): void { if (Shell.welcome) Shell.welcome.step = n; }
        function shell(id: string): void { if (Shell.welcome) Serp.choose(id, Shell.welcome.lookTouched, true); }
        function pick(id: string): void { if (Shell.welcome) Shell.welcome.pick(id); }
    }
    // Novedades: una vez, después de actualizar a una versión nueva y reiniciar
    LazyLoader { active: desktopRoot.startupRevealed && Settings.ui.welcomed; WhatsNew {} }
    IpcHandler {
        target: "whatsnew"
        function open(): void { if (Shell.whatsNew) Shell.whatsNew.show(); }
    }
    // el aviso de reinicio solo existe cuando hace falta reiniciar
    LazyLoader { active: Updates.rebootNeeded; RebootPrompt {} }
}
