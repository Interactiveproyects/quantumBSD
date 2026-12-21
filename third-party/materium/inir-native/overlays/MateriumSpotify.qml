pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.services

Singleton {
    id: root

    property string source: ""
    readonly property var spotifyPlayers: Mpris.players.values.filter(matches)
    readonly property var player: spotifyPlayers.find(player => player.isPlaying) ?? spotifyPlayers[0] ?? null
    readonly property var desktopEntry: AppSearch.lookupDesktopEntry("com.spotify.Client")
        ?? AppSearch.lookupDesktopEntry("spotify")

    function matches(player: var): bool {
        if (!player) return false;
        const entry = String(player.desktopEntry ?? "").toLowerCase().replace(/\.desktop$/, "");
        return entry === "spotify" || entry === "com.spotify.client"
            || String(player.identity ?? "").toLowerCase() === "spotify"
            || /^org\.mpris\.MediaPlayer2\.spotify(?:\.|$)/i.test(player.dbusName ?? "")
            || /^https?:\/\/open\.spotify\.com(?:\/|$)/i.test(player.metadata?.["xesam:url"] ?? "");
    }

    function open(candidate: var): void {
        const active = matches(candidate) ? candidate : root.player;
        if (active?.canRaise) {
            active.raise();
        } else if (!AppSearch.launchEntry(root.desktopEntry)) {
            Qt.openUrlExternally("https://open.spotify.com/");
        }
    }

    function showYoutubePanel(): string {
        root.source = "youtube";
        return DevNavigation.request("sidebar-left/ytmusic");
    }

    function showPanel(): string {
        root.source = "spotify";
        return DevNavigation.request("sidebar-left/ytmusic");
    }
}
