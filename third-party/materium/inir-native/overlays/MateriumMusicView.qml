pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.sidebarLeft.innertune
import qs.modules.shared.mediaControls.components
import qs.services

ColumnLayout {
    id: root

    spacing: 8
    property bool youtubeEnabled: true
    readonly property bool spotifySelected: !youtubeEnabled || MateriumSpotify.source === "spotify"
        || (MateriumSpotify.source === "" && MateriumSpotify.player !== null)
    readonly property Item inputField: youtube.item?.inputField ?? null
    readonly property color primaryInk: Appearance.colors.colOnLayer0

    component MusicButton: Controls.Button {
        id: button
        property bool selected: false
        implicitHeight: 40
        leftPadding: 16
        rightPadding: 16
        hoverEnabled: true
        contentItem: StyledText {
            text: button.text
            font.weight: button.selected ? Font.DemiBold : Font.Normal
            color: root.primaryInk
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: button.selected || button.hovered || button.down
                ? Qt.alpha(root.primaryInk, button.down ? 0.24 : 0.17)
                : Qt.alpha(Appearance.colors.colLayer0Base, 0.52)
            border.width: 1
            border.color: Qt.alpha(root.primaryInk, button.selected || button.activeFocus ? 0.55 : 0.18)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.margins: 8
        spacing: 6

        MusicButton {
            visible: root.youtubeEnabled
            Layout.fillWidth: true
            text: "YouTube Music"
            selected: !root.spotifySelected
            onClicked: MateriumSpotify.source = "youtube"
        }
        MusicButton {
            Layout.fillWidth: true
            text: "Spotify"
            selected: root.spotifySelected
            onClicked: MateriumSpotify.source = "spotify"
        }
    }

    Loader {
        id: youtube
        Layout.fillWidth: true
        Layout.fillHeight: true
        active: root.youtubeEnabled && !root.spotifySelected
        visible: active
        sourceComponent: InnerTuneView {}
    }

    Controls.ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.spotifySelected
        contentWidth: availableWidth

        Item {
            id: spotify
            width: parent?.width ?? 0
            implicitHeight: playerLayout.implicitHeight + 32

            PlayerBase {
                id: playback
                player: spotify.visible ? MateriumSpotify.player : null
                positionUpdatesActive: root.spotifySelected
            }

            MateriumGlass {
                anchors.fill: parent
                anchors.margins: 6
                radius: 24
                fallbackColor: Appearance.colors.colLayer1
                overlayColor: Appearance.colors.colLayer0Base
                border.width: 1
                border.color: Qt.alpha(root.primaryInk, 0.16)
            }

            ColumnLayout {
                id: playerLayout
                x: 20
                y: 16
                width: Math.max(0, spotify.width - 40)
                spacing: 12

                PlayerArtwork {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.min(194, playerLayout.width)
                    Layout.preferredHeight: Layout.preferredWidth
                    visible: playback.player !== null
                    spotifyPlayer: playback.player
                    artSource: playback.displayedArtFilePath
                    downloaded: playback.downloaded
                    artRadius: 16
                    transitionKey: playback.mediaTransitionKey
                }
                StyledText {
                    Layout.fillWidth: true
                    text: playback.effectiveTitle || "Spotify"
                    font.weight: Font.DemiBold
                    font.pixelSize: 20
                    color: root.primaryInk
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
                StyledText {
                    Layout.fillWidth: true
                    text: playback.player ? playback.effectiveArtist : "Abrí Spotify para reproducir música."
                    color: Appearance.colors.colSubtext
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
                PlayerProgress {
                    Layout.fillWidth: true
                    visible: playback.player !== null && playback.effectiveLength > 0
                    position: playback.effectivePosition
                    length: playback.effectiveLength
                    live: playback.effectiveIsLive
                    canSeek: playback.effectiveCanSeek
                    isPlaying: playback.effectiveIsPlaying
                    onSeekRequested: seconds => playback.seek(seconds)
                }
                PlayerControls {
                    Layout.alignment: Qt.AlignHCenter
                    visible: playback.player !== null
                    isPlaying: playback.effectiveIsPlaying
                    canGoPrevious: playback.effectiveCanGoPrevious
                    canGoNext: playback.effectiveCanGoNext
                    onPreviousClicked: playback.previous()
                    onPlayPauseClicked: playback.togglePlaying()
                    onNextClicked: playback.next()
                }
                MusicButton {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Abrir Spotify"
                    onClicked: MateriumSpotify.open(playback.player)
                }
            }
        }
    }
}
