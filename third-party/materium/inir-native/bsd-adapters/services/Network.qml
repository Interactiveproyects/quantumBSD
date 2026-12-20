pragma Singleton
pragma ComponentBehavior: Bound

// Took many bits from https://github.com/caelestia-dots/shell (GPLv3)

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.common.functions
import qs.services
import qs.services.network

/**
 * Network service using the native FreeBSD network helper.
 */
Singleton {
    id: root

    property bool wifi: false
    property bool ethernet: false
    // A Wi-Fi adapter is there, its radio on or off.
    property bool wifiDevice: false

    property bool wifiEnabled: false
    property bool wifiScanning: false
    property bool wifiConnecting: change.running && requestAction === "connect"
    property WifiAccessPoint wifiConnectTarget
    readonly property list<WifiAccessPoint> wifiNetworks: []
    readonly property WifiAccessPoint active: wifiNetworks.find(n => n.active) ?? null
    property string wifiStatus: "disconnected"

    property string networkName: ""
    property int networkStrength

    // NetworkManager's own check: full | limited | portal | none | unknown. Unknown (no check
    // configured, NM absent, not read yet) counts as online so nothing is hidden on a guess.
    property string connectivity: "none"
    property string simulatedConnectivity: ""
    // `inir network simulateLink "wifi 40"` stands in for NetworkManager's link state (wifi strength, searching,
    // connecting, radio off, cable, no adapter) until `off` or a restart; the probes stop writing while it holds.
    property string simulatedLink: ""
    readonly property string effectiveConnectivity: simulatedConnectivity || connectivity
    readonly property bool online: effectiveConnectivity === "full" || effectiveConnectivity === "unknown"
    readonly property string offlineReason: online ? ""
        : effectiveConnectivity === "portal" ? Translation.tr("Sign in to the network to go online")
        : effectiveConnectivity === "limited" ? Translation.tr("Connected, but no internet")
        : Translation.tr("No internet connection")
    // Gated on being *connected*, not on the radio being powered. wifiStatus is
    // only ever "connecting"/"disconnected" while the radio is on — i.e. while
    // wifiEnabled is true — so keying the strength icons off wifiEnabled both
    // rendered a stale full-strength icon after disconnecting and left the
    // "not_connected"/"wifi_find" branches permanently unreachable.
    property string materialSymbol: root.ethernet
        ? "lan"
        : !root.wifiEnabled
            ? "signal_wifi_off"
            : (root.wifiStatus === "connected" || root.wifiStatus === "limited")
                ? (
                    Network.networkStrength > 83 ? "signal_wifi_4_bar" :
                    Network.networkStrength > 67 ? "network_wifi" :
                    Network.networkStrength > 50 ? "network_wifi_3_bar" :
                    Network.networkStrength > 33 ? "network_wifi_2_bar" :
                    Network.networkStrength > 17 ? "network_wifi_1_bar" :
                    "signal_wifi_0_bar"
                )
                : (root.wifiStatus === "connecting")
                    ? "signal_wifi_statusbar_not_connected"
                    : (root.wifiStatus === "disconnected")
                        ? "wifi_find"
                        : (root.wifiStatus === "disabled")
                            ? "signal_wifi_off"
                            : "signal_wifi_bad"

    function accessPointDetails(accessPoint, includeBssid = false): string {
        if (!accessPoint) return "";
        const details = [];
        if (accessPoint.strength >= 0)
            details.push(`${accessPoint.strength}%`);
        if (accessPoint.bandLabel.length > 0) {
            details.push(accessPoint.frequency > 0
                ? `${accessPoint.bandLabel} (${accessPoint.frequency} MHz)`
                : accessPoint.bandLabel);
        }
        if (accessPoint.rate.length > 0)
            details.push(accessPoint.rate);
        if (includeBssid && accessPoint.bssid.length > 0)
            details.push(accessPoint.bssid);
        return details.join(" | ");
    }

    function connectionTooltip(includeBssid = false): string {
        if (!root.wifiEnabled) return Translation.tr("Wi-Fi is disabled");
        if (root.ethernet) return Translation.tr("Ethernet connected");
        if (!root.networkName) return Translation.tr("Not connected");
        const details = root.accessPointDetails(root.active, includeBssid);
        return details.length > 0 ? `${root.networkName} | ${details}` : root.networkName;
    }


    property string request: ""
    property string requestAction: ""
    property bool scanPending: false
    property string linkKey: ""
    property string lastError: ""
    property var snapshot: ({ devices: [], wifiEnabled: false, networks: [], wifi: null })
    signal networkChanged()
    function update(): void { if (!status.running) status.running = true; }
    function refreshActiveNetworkDetails(): void { update(); }
    function apply(action, accessPoint, secret): void {
        if (change.running) { if (action === "scan") scanPending = true; return; }
        lastError = "";
        requestAction = action;
        const net = snapshot.networks.find(n => n.name === accessPoint?.ssid);
        request = JSON.stringify({action: action, ssid: accessPoint?.ssid ?? "", security: net?.security ?? "", password: secret ?? ""});
        wifiConnectTarget = accessPoint;
        change.running = true;
    }
    function enableWifi(enabled = true): void { if (wifiEnabled !== enabled) apply(enabled ? "enable" : "disable", null, ""); }
    function toggleWifi(): void { enableWifi(!wifiEnabled); }
    function rescanWifi(): void { wifiScanning = wifiDevice; if (wifiDevice) apply("scan", null, ""); else update(); }
    function connectToWifiNetwork(accessPoint: WifiAccessPoint): void {
        const net = snapshot.networks.find(n => n.name === accessPoint.ssid);
        if (accessPoint.isSecure && !net?.known) { accessPoint.askingPassword = true; return; }
        accessPoint.askingPassword = false;
        apply("connect", accessPoint, "");
    }
    function changePassword(network: WifiAccessPoint, password: string, username = ""): void {
        network.askingPassword = false;
        apply("connect", network, password);
    }
    function disconnectWifiNetwork(): void { if (active) apply("disconnect", active, ""); }
    function openPublicWifiPortal(): void { Qt.openUrlExternally("https://nmcheck.gnome.org/"); }
    Component { id: accessPointComponent; WifiAccessPoint {} }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.update() }
    Process {
        id: status
        command: ["/usr/local/libexec/quantum-bsd/network", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                let data;
                try { data = JSON.parse(text); } catch (_) { return; }
                if (!data.devices) return;
                root.snapshot = data;
                root.wifiDevice = data.devices.some(d => d.type === "wifi");
                root.ethernet = data.devices.some(d => d.type === "wired" && d.connected);
                root.wifiEnabled = !!data.wifiEnabled;
                root.wifi = !!data.wifi;
                root.wifiStatus = root.wifiConnecting ? "connecting" : root.wifi ? "connected" : root.wifiEnabled ? "disconnected" : "disabled";
                root.connectivity = data.connectivity ?? (root.ethernet || root.wifi ? "unknown" : "none");
                root.networkName = data.wifi?.name ?? (root.ethernet ? "Ethernet" : "");
                root.networkStrength = Math.round((data.wifi?.signalStrength ?? 0) * 100);
                const nets = (data.networks ?? []).map(n => ({ssid:n.name,bssid:n.bssid ?? "",strength:Math.round((n.signalStrength ?? 0)*100),frequency:n.frequency ?? 0,rate:n.rate ?? "",security:n.security === "open" ? "" : n.security ?? "",active:!!n.connected}));
                for (const old of [...root.wifiNetworks]) if (!nets.some(n => n.ssid === old.ssid)) root.wifiNetworks.splice(root.wifiNetworks.indexOf(old),1)[0].destroy();
                for (const net of nets) {
                    const existing = root.wifiNetworks.find(n => n.ssid === net.ssid);
                    if (existing) existing.lastIpcObject = net;
                    else root.wifiNetworks.push(accessPointComponent.createObject(root, {lastIpcObject:net}));
                }
                if (!change.running && !root.scanPending) root.wifiScanning = false;
                const key = JSON.stringify([root.ethernet, root.wifiEnabled, root.wifiStatus, root.networkName, root.connectivity, data.defaultRoute]);
                if (key !== root.linkKey) {
                    root.linkKey = key;
                    root.networkChanged();
                }
            }
        }
    }
    Process {
        id: change
        command: ["pkexec", "/usr/local/libexec/quantum-bsd/network", "apply"]
        stdinEnabled: true
        onStarted: { write(root.request + "\n"); root.request = ""; }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const response=JSON.parse(text);
                    if (!response.ok) {
                        root.lastError = response.message || Translation.tr("Network operation failed");
                        if (root.requestAction === "connect" && root.wifiConnectTarget)
                            root.wifiConnectTarget.askingPassword = true;
                        Quickshell.execDetached(["notify-send", "QuantumBSD", root.lastError]);
                    }
                } catch (_) {}
            }
        }
        onExited: code => {
            if (code !== 0 && !root.lastError) Quickshell.execDetached(["notify-send", "QuantumBSD", Translation.tr("Network operation failed")]);
            root.wifiConnectTarget=null;
            root.update();
            if (root.scanPending) { root.scanPending=false; Qt.callLater(() => root.rescanWifi()); }
            else root.wifiScanning=false;
        }
    }
}
