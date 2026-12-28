pragma Singleton

import QtQuick
import Quickshell
import qs.services

// Serpantium: la segunda forma de Quantum Shell (se elige en la bienvenida o en
// Personalizar → Estilos). Barra de píldoras arriba, paneles que bajan desde ella,
// letra monoespaciada y tonos rosados. Inspirado en Serpantinum de ilyamiro.
Singleton {
    id: root

    readonly property bool on: Parts.top === "serpantium"   // la barra de arriba es la de Serpantium (también al mezclar)

    // Colores (fijos: así Serpantium siempre se ve como Serpantium)
    readonly property color bg: "#17111A"
    readonly property color card: "#1F171D"
    readonly property color cardHi: "#2A2027"
    readonly property color pill: Qt.rgba(0.11, 0.08, 0.10, 0.88)
    readonly property color line: Qt.rgba(1, 1, 1, 0.07)
    // el acento de Personalizar (al elegir Serpantium se pone su rosado)
    readonly property color pink: Settings.appearance.dynamicColors ? Theme.primary : Settings.appearance.accent
    readonly property color pinkSoft: Qt.rgba(pink.r, pink.g, pink.b, 0.16)
    readonly property color pinkFg: Qt.darker(pink, 4.2)
    readonly property color fg: "#F3E7ED"
    readonly property color muted: "#A3919B"
    readonly property string font: "JetBrains Mono"
    readonly property string wallpaper: (Quickshell.env("QUANTUM_WALLPAPERS") || "/usr/local/share/backgrounds/quantum") + "/serpantium.jpg"

    // «viernes 30 de octubre» → «Viernes 30 de octubre»
    function cap(t: string): string { return t.length ? t.charAt(0).toUpperCase() + t.slice(1) : t; }

    // Panel abierto bajo la barra: "" | "media" | "clock" | "control"
    property string panel: ""
    function toggle(name: string): void {
        panel = panel === name ? "" : name;
        if (panel !== "") {
            Shell.launcherOpen = false;
            Shell.sessionOpen = false;
        }
    }

    // Elegir la forma del shell.
    //  - keepLook: la persona ya eligió colores (paso 2 de la bienvenida): se respetan.
    //  - keepWallpaper: el fondo no se toca (en la bienvenida siempre: el fondo que eligió,
    //    en el paso 1 o en el 2, se queda). Desde Personalizar, Serpantium trae su fondo rosado.
    // Al volver a Caelestial se recupera lo que tenías antes.
    function choose(id: string, keepLook: bool, keepWallpaper: bool): void {
        if (id === Settings.ui.shell) return;
        const a = Settings.appearance;
        // todo en una sola escritura: dos seguidas se pisaban al recargar el archivo
        if (id === "winztum") {
            const look = keepLook ? {} : { mode: "dark", accent: "#69C8EB", dynamicColors: false, blur: true, glassTint: "#143D53" };
            if (!keepWallpaper) look.wallpaper = Settings.winztumWallpaper;
            Settings.setMany({ appearance: look, layout: { launcher: "quantum", style: "split" },
                               ui: { shell: id, style: "winztum", mixTop: "", mixDock: "", mixDesk: "", mixCc: "", mixLauncher: "" } });
        } else if (id === "lunarium") {
            Settings.ui.before = { wallpaper: a.wallpaper, accent: a.accent, dynamicColors: a.dynamicColors, mode: a.mode };
            const look = keepLook ? {} : { mode: "dark", accent: "#CBA6F7", dynamicColors: false, blur: true, glassTint: "#181825" };
            if (!keepWallpaper) look.wallpaper = "/usr/local/share/backgrounds/quantum/lunarium.jpg";
            Settings.setMany({ appearance: look, layout: { launcher: "quantum", style: "split" },
                ui: { shell: id, style: "custom", mixTop: "", mixDock: "", mixDesk: "", mixCc: "", mixLauncher: "" } });
        } else if (id === "materium") {
            Settings.ui.before = { wallpaper: a.wallpaper, accent: a.accent, dynamicColors: a.dynamicColors, mode: a.mode };
            const look = keepLook ? {} : { mode: "dark", dynamicColors: false, accent: "#B6A0FF", blur: true, panelOpacity: 0.64, glassTint: "#43266a" };
            if (!keepWallpaper) look.wallpaper = Settings.materiumYami;
            Settings.setMany({ appearance: look, layout: { launcher: "quantum", style: "split" },
                               ui: { shell: id, style: "materium", mixTop: "", mixDock: "", mixDesk: "", mixCc: "", mixLauncher: "" } });
        } else if (Settings.ui.shell === "materium") {
            const b = Settings.ui.before ?? {};
            const look = { accent: b.accent ?? Settings.defaults.appearance.accent, mode: b.mode ?? "dark", dynamicColors: b.dynamicColors ?? false };
            if (a.wallpaper === Settings.cordilleraWallpaper || a.wallpaper === Settings.materiumYami) look.wallpaper = b.wallpaper ?? Settings.defaultWallpaper;
            Settings.setMany({ appearance: look, ui: { shell: id, style: "custom" } });
        } else if (id === "serpantium" || id === "nimbus") {
            // lo de antes se guarda solo al salir de Caelestial (entre Serpantium y Nimbus se conserva)
            if (Settings.ui.shell !== "serpantium" && Settings.ui.shell !== "nimbus")
                Settings.ui.before = { wallpaper: a.wallpaper, accent: a.accent, dynamicColors: a.dynamicColors, mode: a.mode };
            const look = {};
            if (!keepLook) Object.assign(look, { mode: "dark", dynamicColors: false, accent: id === "serpantium" ? "#F4A7C9" : "#9FE0CC" });
            if (!keepWallpaper && id === "serpantium") look.wallpaper = root.wallpaper;
            if (!keepWallpaper && id === "nimbus" && a.wallpaper === root.wallpaper) look.wallpaper = (Settings.ui.before ?? {}).wallpaper ?? Settings.defaultWallpaper;
            Settings.setMany(Object.keys(look).length ? { appearance: look, ui: { shell: id } } : { ui: { shell: id } });
        } else if (id === "aurora" && Settings.ui.shell === "caelestial") {
            // de Caelestial a Aurora: tus colores y tu fondo se quedan como están
            Settings.setMany({ ui: { shell: id } });
        } else {
            const b = Settings.ui.before ?? {};
            const back = { accent: b.accent ?? Settings.defaults.appearance.accent, dynamicColors: b.dynamicColors ?? false, mode: b.mode ?? "dark" };
            // si el fondo de ahora no es el rosado de Serpantium, lo eligió la persona: se queda
            if (a.wallpaper === root.wallpaper) back.wallpaper = b.wallpaper ?? Settings.defaultWallpaper;
            Settings.setMany({ appearance: back, ui: { shell: id } });
        }
        panel = "";
    }
}
