import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Io
import qs.services
import "../serpantium"

// Pantalla de bloqueo (protocolo seguro de Wayland + PAM).
Scope {
    id: root

    property string password: ""
    // al volver a escribir, se quita el aviso de error
    onPasswordChanged: if (password.length && error) error = ""
    property bool busy: false
    property string error: ""
    // animación de salida: la pantalla se despide y recién entonces se desbloquea
    property bool leaving: false
    property bool success: false

    // Tras 30 s sin tocar nada el campo «se duerme» (y se borra lo escrito). La siguiente tecla solo lo despierta y
    // no se escribe: así la tecla con la que se enciende la pantalla apagada no queda en la contraseña.
    property bool asleep: false
    function poke(): void { sleepTimer.restart(); }
    function wake(): bool {
        if (!asleep) { poke(); return false; }
        asleep = false; poke(); return true;
    }
    Timer {
        id: sleepTimer
        interval: 30000
        running: lock.locked && !root.asleep && !root.busy && !root.leaving
        onTriggered: { root.password = ""; root.error = ""; root.asleep = true; }
    }

    Timer {
        id: demo
        property string left: ""
        interval: 110; repeat: true
        onTriggered: {
            if (!left.length) { stop(); return; }
            root.password += left.charAt(0);
            left = left.substring(1);
        }
    }
    Timer {
        id: leaveTimer
        interval: 650
        onTriggered: {
            if (root.previewOpen) root.previewOpen = false;
            else { lock.locked = false; Shell.locked = false; }
            root.leaving = false;
            root.success = false;
        }
    }
    function leave(): void {
        if (leaving) return;
        leaving = true;
        if (success) Sounds.play("unlock");
        leaveTimer.start();
    }

    function tryUnlock(): void {
        if (busy || password === "")
            return;
        busy = true;
        error = "";
        pam.start();
    }

    Connections {
        target: Shell
        function onLockRequested() {
            if (Quickshell.env("QUANTUM_LIVE") === "1") return;
            root.password = "";
            root.error = "";
            root.leaving = false;
            root.asleep = false;
            lock.locked = true;
            Shell.locked = true;
            Sounds.play("lock");
        }
    }

    PamContext {
        id: pam
        configDirectory: Quickshell.shellDir + "/pam"
        config: "password.conf"

        onPamMessage: {
            if (responseRequired)
                respond(root.password);
        }
        onCompleted: result => {
            root.busy = false;
            if (result === PamResult.Success) {
                root.success = true;
                root.password = "";
                root.leave();
            } else {
                root.error = I18n.t("Contraseña incorrecta");
                root.password = "";
                Sounds.play("error");
            }
        }
        onError: {
            root.busy = false;
            root.error = I18n.t("No se pudo verificar la contraseña");
        }
    }

    WlSessionLock {
        id: lock

        WlSessionLockSurface {
            color: Theme.surface
            Loader {
                anchors.fill: parent
                sourceComponent: Serp.on ? serpSurface : normalSurface
                Component { id: normalSurface; LockSurface { lock: root } }
                Component { id: serpSurface; SerpLock { lock: root } }
            }
        }
    }

    // Vista previa (Personalizar → Bloqueo): la misma pantalla en una capa normal,
    // sin bloquear la sesión. Se cierra con Esc o Enter.
    property bool previewOpen: false
    LazyLoader {
        active: root.previewOpen
        PanelWindow {
            screen: Wm.screen
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quantum-lock-preview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: Theme.surface
            Loader {
                anchors.fill: parent
                sourceComponent: Serp.on ? serpPreview : normalPreview
                Component { id: normalPreview; LockSurface { lock: root; preview: true; onClosePreview: { root.password = ""; root.leave(); } } }
                Component { id: serpPreview; SerpLock { lock: root; preview: true; onClosePreview: { root.password = ""; root.leave(); } } }
            }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { Shell.lock(); }
        // bloqueo automático (inactividad o antes de suspender): el campo empieza dormido, porque la próxima tecla
        // será la que enciende la pantalla
        function lockAsleep(): void {
            if (Quickshell.env("QUANTUM_LIVE") === "1") return;
            Shell.lock(); root.asleep = true;
        }
        function preview(): void {
            if (Quickshell.env("QUANTUM_LIVE") === "1") return;
            root.previewOpen = true; Sounds.play("lock");
        }
        function closePreview(): void { root.leave(); }
        // solo en la vista previa (para videos y pruebas): escribe letras de a una
        function demoType(text: string): void {
            if (!root.previewOpen) return;
            demo.left = text;
            demo.start();
        }
        function demoError(): void { if (root.previewOpen) { root.password = ""; root.error = ""; root.error = I18n.t("Contraseña incorrecta"); Sounds.play("error"); } }
        function demoUnlock(): void { if (root.previewOpen) { root.success = true; root.password = ""; root.leave(); } }
    }
}
