"""Materium integration transformations from the supplied GPL-3.0 source."""
import os
from pathlib import Path
import re
import shutil

HERE = Path(__file__).resolve().parent

def merge_overlays(runtime):
    for source in (HERE / "overlays").rglob("*.qml"):
        relative = source.relative_to(HERE / "overlays")
        target = runtime / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)

        manifest = target.parent / "qmldir"
        if manifest.is_file():
            contents = manifest.read_text()
            if not re.search(r"(?m)^[^\n#]*\b" + re.escape(target.name) + r"(\s|$)", contents):
                kind = "singleton " if source.read_text().startswith("pragma Singleton") else ""
                with manifest.open("a") as file:
                    file.write(f"\n{kind}{target.stem} 1.0 {target.name}\n")

    for manifest in (HERE / "overlays").rglob("qmldir"):
        target = runtime / manifest.relative_to(HERE / "overlays")
        if not target.exists():
            shutil.copy2(manifest, target)


def wire_quantum_controls(runtime):
    dock = runtime / "modules/ii/dock/Dock.qml"
    text = dock.read_text()
    text = text.replace('GlobalStates.toggleOverview(dockRoot.screen?.name ?? "")',
                        'MateriumStart.toggle(dockRoot.screen?.name ?? "")')
    dock.write_text(text)
    bar = runtime / "modules/ii/bar/BarContent.qml"
    text = bar.read_text().replace('GlobalStates.toggleOverview(root.screen?.name ?? "")',
                                   'MateriumStart.toggle(root.screen?.name ?? "")')
    bar.write_text(text)

    if not os.environ.get("WAYFIRE_SOCKET") or os.environ.get("NIRI_SOCKET"):
        return

    qml = runtime / "modules/ii/bar/Workspaces.qml"
    original = qml.read_text()
    marker = "    id: root\n"
    if "function switchToSlot(slotNumber)" not in original or marker not in original:
        return
    text = original.replace("import Quickshell.Wayland", "import Quickshell.Io\nimport Quickshell.Wayland", 1)
    text = text.replace(marker, marker + """
    property int wayfireIndex: 0
    property int wayfireCount: 1
    property var wayfireWindows: []
    Process {
        running: true
        command: ["quantum-wf", "ws"]
        stdout: SplitParser {
            onRead: line => {
                const bits = line.trim().split(/\\s+/);
                if (bits.length < 2 || !Number.isFinite(Number(bits[0])) || !Number.isFinite(Number(bits[1])))
                    return;
                root.wayfireIndex = Number(bits[0]);
                root.wayfireCount = Math.max(1, Number(bits[1]));
                root.wayfireWindows = (bits[2] ?? "").split(",").map(Number);
                root.updateWorkspaceOccupied();
            }
        }
    }
""", 1)
    text = text.replace("    function switchToSlot(slotNumber) {",
                        '    function switchToSlot(slotNumber) {\n'
                        '        Quickshell.execDetached(["quantum-wf", "ws", String(slotNumber - 1)]);\n'
                        '        return;')
    text = text.replace("        return 1\n    }\n    \n    // Dynamic workspace count",
                        "        return root.wayfireIndex + 1\n    }\n    \n    // Dynamic workspace count")
    text = text.replace("            return root.configuredWorkspaceCount", "            return root.wayfireCount")
    text = text.replace("    function doUpdateWorkspaceOccupied() {",
                        "    function doUpdateWorkspaceOccupied() {\n"
                        "        workspaceOccupied = Array.from({ length: root.workspacesShown }, (_, i) => (root.wayfireWindows[i] ?? 0) > 0);\n"
                        "        return;")
    text = text.replace("onPressed: if (CompositorService.isNiri) root.switchToSlot(workspaceValue)",
                        "onPressed: root.switchToSlot(workspaceValue)")
    text = text.replace("            const direction = delta > 0 ? 1 : -1",
                        "            const direction = delta > 0 ? 1 : -1\n"
                        "            const next = root.currentWorkspaceNumber + direction;\n"
                        "            if (next >= 1 && next <= root.workspacesShown) root.switchToSlot(next);\n"
                        "            return;")
    qml.write_text(text)


def wire_desktop_overlay(runtime):
    path = runtime / "modules/shared/background/Background.qml"
    source = path.read_text()
    # Quantum retains the wallpaper and empty-desktop input. iNiR owns the
    # widget regions and uses the synchronized still as a texture for glass.
    replacements = {
        'readonly property Item wallpaperLayer: glyphsLoader.item':
            'readonly property Item wallpaperLayer: !editStaged ? null : glyphsLoader.item',
        'readonly property bool rinBackgroundLayerActive: CompositorService.isRin':
            'readonly property bool rinBackgroundLayerActive: false && CompositorService.isRin',
        'readonly property bool externalMainWallpaperEligible: !wallpaperSafetyTriggered':
            'readonly property bool externalMainWallpaperEligible: false && !wallpaperSafetyTriggered',
        '        WlrLayershell.namespace: "quickshell:background"':
            '        WlrLayershell.namespace: "quantum-materium-widgets"\n'
            '        mask: bgRoot.editStaged || bgRoot._menuOpen ? null : widgetInput\n'
            '        MateriumWidgetInput {\n'
            '            id: widgetInput\n'
            '            widgets: widgetCanvas._loadedDesktopWidgets()\n'
            '        }',
        '                id: wallpaperContainer':
            '                id: wallpaperContainer\n'
            '                visible: bgRoot.editStaged',
        '                id: dimOverlay':
            '                id: dimOverlay\n'
            '                opacity: bgRoot.editStaged ? 1 : 0',
        '                id: vignetteOverlay':
            '                id: vignetteOverlay\n'
            '                opacity: bgRoot.editStaged ? 1 : 0',
    }
    for old, new in replacements.items():
        if source.count(old) != 1:
            raise ValueError("El fondo del runtime iNiR no coincide con la integración de widgets.")
        source = source.replace(old, new, 1)
    path.write_text(source)
    widget_base = runtime / "modules/shared/background/widgets/AbstractBackgroundWidget.qml"
    source = widget_base.read_text()
    source = source.replace(
        '    draggable: (placementStrategy === "free" || GlobalStates.widgetEditMode)',
        '    draggable: (GlobalStates.widgetEditMode || (placementStrategy === "free"\n'
        '        && root.configEntryName !== "mediaControls" && !MateriumStart.passiveWidget(root.configEntryName)))',
        1,
    )
    widget_base.write_text(source)
    editor = runtime / "modules/ii/edit/MaterialEditDesk.qml"
    source = editor.read_text()
    editor.write_text(source.replace("presentation: desk.p", "presentation: 0", 1))
    theme = runtime / "services/MaterialThemeLoader.qml"
    source = theme.read_text()
    theme.write_text(source.replace("readonly property bool defaultApplyExternal:",
                                    'readonly property bool defaultApplyExternal: !Quickshell.env("MATERIUM_QUANTUM_SHELL") &&', 1))
    palette = runtime / "scripts/colors/switchwall.sh"
    source = palette.read_text()
    palette.write_text(source.replace("pre_process() {", "pre_process() {\n    local GSETTINGS_BACKEND=memory\n    export GSETTINGS_BACKEND", 1))


def wire_desktop_glass(runtime):
    menu = runtime / "modules/common/widgets/ContextMenu.qml"
    source = menu.read_text()
    marker = "        GlassBackground {\n            id: realContent"
    if marker not in source:
        raise ValueError("No se encontró la superficie del menú de iNiR.")
    menu.write_text(source.replace(marker, "        MateriumGlass {\n            id: realContent", 1))

    background = runtime / "modules/shared/background/Background.qml"
    source = background.read_text()
    marker = '                    { text: Translation.tr("Edit widgets"), iconName: "edit", monochromeIcon: true,'
    if marker not in source:
        raise ValueError("No se encontró el menú del escritorio de iNiR.")
    source = source.replace(marker, '                    { text: "Widgets", iconName: "widgets", monochromeIcon: true,\n'
        '                        action: () => { GlobalStates.setWidgetEditMode(true); GlobalStates.widgetSearchOpen = true } },\n'
        + marker, 1)
    background.write_text(source)


    plate = runtime / "modules/shared/background/widgets/WidgetPlate.qml"
    source = plate.read_text()
    source = source.replace("    property bool glass: false", """    readonly property bool materiumLiquid: root.backed && MateriumStart.glassStrength > 0
        && Appearance.effectsEnabled
    property bool glass: root.materiumLiquid""", 1)
    source = source.replace("    property bool liquid: false", "    property bool liquid: root.materiumLiquid", 1)
    source = source.replace('color: root.backed ? root.flatFill : "transparent"',
                            'color: root.backed && !root.liquid ? root.flatFill : "transparent"', 1)
    source = source.replace("blur: Math.min(64, LiquidStyle.blur * (root.surface.widget?.blurStrength ?? 1))",
                            "blur: Math.min(24, root.materiumLiquid ? 13 * MateriumStart.glassStrength : LiquidStyle.blur * (root.surface.widget?.blurStrength ?? 1))", 1)
    plate.write_text(source)

    material = runtime / "modules/ii/widgets/MaterialWidgetPlate.qml"
    source = material.read_text()
    source = source.replace("    glass: !plate.island", "    glass: plate.materiumLiquid || (!plate.island", 1)
    source = source.replace("&& (!plate.editorial || Appearance.editorial.glassActive)",
                            "&& (!plate.editorial || Appearance.editorial.glassActive))", 1)
    source = source.replace('    liquid: plate.dialect === "aurora" && Appearance.liquidEverywhere',
                            '    liquid: plate.materiumLiquid || (plate.dialect === "aurora" && Appearance.liquidEverywhere)', 1)
    material.write_text(source)


def wire_quantum_widgets(runtime):
    panel = runtime / "modules/ii/edit/MaterialEditPanel.qml"
    source = panel.read_text()
    marker = "                return list\n            }"
    if marker not in source:
        raise ValueError("No se encontró la galería de widgets de Materium.")
    source = source.replace(marker, """                for (const entry of MateriumStart.quantumWidgetEntries)
                    list.push(materialFace.prepare(Object.assign({}, entry)))
                return list
            }""", 1)
    # The iNiR history owns its own widgets. Quantum's notes and other widgets
    # retain their original per-widget removal and persisted data.
    source = source.replace("if (shelf.enabledOf(entry.key))",
                             "if (!MateriumStart.isQuantumWidget(entry.key) && shelf.enabledOf(entry.key))", 1)
    source = source.replace("shelf.entries.some(entry => shelf.enabledOf(entry.key))",
                             "shelf.entries.some(entry => !MateriumStart.isQuantumWidget(entry.key) && shelf.enabledOf(entry.key))", 1)
    panel.write_text(source)
    shelf = runtime / "modules/shared/background/edit/WidgetShelf.qml"
    source = shelf.read_text()
    source = source.replace("keys: root.entries.map(entry => entry.key)", "keys: root.entries.map(entry => entry.key).filter(key => !MateriumStart.isQuantumWidget(key))", 1)
    source = source.replace("    function enabledOf(key: string): bool {",
                             "    function enabledOf(key: string): bool {\n        if (MateriumStart.isQuantumWidget(key)) return MateriumStart.quantumWidgetEnabled(key)", 1)
    source = source.replace("    function use(tile: Item): void {", """    function use(tile: Item): void {
        if (MateriumStart.isQuantumWidget(tile.key)) {
            if (!tile.on) {
                const index = MateriumStart.quantumWidgetEntries.findIndex(entry => entry.key === tile.key)
                MateriumStart.addQuantumWidget(tile.key, index % 2 === 0 ? 0.22 : 0.68, index < 2 ? 0.18 : 0.62)
            }
            return
        }""", 1)
    source = source.replace("    function putBack(tile: Item): void {", """    function putBack(tile: Item): void {
        if (MateriumStart.isQuantumWidget(tile.key)) {
            if (tile.on) MateriumStart.removeQuantumWidget(tile.key)
            return
        }""", 1)
    source = source.replace('        DesktopArrange.begin(root.outputName, root.outputName + "::" + tile.key)',
                             '        if (!MateriumStart.isQuantumWidget(tile.key)) DesktopArrange.begin(root.outputName, root.outputName + "::" + tile.key)', 1)
    source = source.replace("    function planCarry(): void {", """    function planCarry(): void {
        if (root.carried && MateriumStart.isQuantumWidget(root.carried.key)) return""", 1)
    source = source.replace("    function drop(): void {\n        const tile = root.carried", """    function drop(): void {
        const tile = root.carried
        if (tile && MateriumStart.isQuantumWidget(tile.key)) {
            if (root.overCard) MateriumStart.addQuantumWidget(tile.key,
                (root.carryAt.x - root.cardRect.x) / Math.max(1, root.cardRect.width),
                (root.carryAt.y - root.cardRect.y) / Math.max(1, root.cardRect.height))
            ghost.ride = false
            ghost.visible = false
            root.carried = null
            return
        }""", 1)
    source = source.replace("readonly property string pictureUrl: portraits.url(tile.key)",
                             'readonly property string pictureUrl: MateriumStart.isQuantumWidget(tile.key) ? "" : portraits.url(tile.key)', 1)
    shelf.write_text(source)


def wire_search_glass(runtime):
    overview = runtime / "modules/shared/overview"
    search = overview / "SearchWidget.qml"
    source = search.read_text().replace(
        "GlassBackground { // Background", "MateriumGlass { // Background", 1)
    source = source.replace("        auroraTransparency: Appearance.aurora.popupTransparentize\n", "", 1)
    source = source.replace("wallpaperBackdropEnabled: root.panelVisible", "backdropAllowed: root.panelVisible", 1)
    search.write_text(source)

    field = overview / "SearchBar.qml"
    source = field.read_text().replace("        id: searchInput\n", """        id: searchInput
        Binding on colBackground {
            when: MateriumStart.glassStrength > 0
            value: Qt.alpha(Appearance.colors.colLayer1, 0.26)
        }
""", 1)
    field.write_text(source)

    pill = runtime / "modules/ii/pill/Pill.qml"
    source = pill.read_text().replace('    property string surface: ""\n', '''    property string surface: ""
    readonly property bool materiumLauncherGlass: surface === "launcher" && MateriumStart.glassStrength > 0
''', 1)
    source = source.replace("readonly property bool active: pill.visible\n",
                            "readonly property bool active: pill.visible && !pill.materiumLauncherGlass\n", 1)
    before, marker, body = source.partition("        id: body\n")
    if not marker:
        raise ValueError("El runtime iNiR no ofrece la superficie Pill esperada.")
    body = body.replace("        gradient: Gradient {\n", '''        color: "transparent"
        gradient: pill.materiumLauncherGlass ? null : pillGradient
        readonly property Gradient pillGradient: Gradient {
''', 1)
    body = body.replace("        Rectangle {\n", '''        MateriumGlass {
            anchors.fill: parent
            visible: pill.materiumLauncherGlass
            backdropAllowed: visible
            radius: body.radius
            overlayColor: PillTheme.cardBot
            liquidLight: false
        }

        Rectangle {
''', 1)
    pill.write_text(before + marker + body)


def wire_media_glass(runtime):
    widget = runtime / "modules/shared/background/widgets/mediaControls/MediaControlsWidget.qml"
    source = widget.read_text()
    before, marker, content = source.partition("    Loader {\n        anchors.fill: parent\n        active: !root.familyFaced\n")
    if not marker:
        raise ValueError("El runtime iNiR no ofrece la superficie multimedia esperada.")
    plate = '''    readonly property bool materiumGlass: !root.familyFaced && root.showBackground && root.useBlur
        && root.blurStrength > 0 && MateriumStart.glassStrength > 0 && Appearance.effectsEnabled

    MateriumGlass {
        anchors.fill: parent
        anchors.margins: Appearance.sizes.elevationMargin / 2
        visible: root.materiumGlass
        backdropAllowed: visible
        strength: MateriumStart.glassStrength * root.blurStrength
        radius: root.popupRounding
        overlayColor: root.widgetPlateColor
        fallbackColor: root.mediaPlate
        liquidLight: root.forceDarkInk || (!root.forceLightInk && !Appearance.m3colors.darkmode)
        auroraTransparency: 0.60
    }

'''
    content = content.replace("                                            item.player = delegateRoot.modelData\n",
                              """                                            item.player = delegateRoot.modelData
                                            if ("externalGlass" in item)
                                                item.externalGlass = Qt.binding(() => root.materiumGlass)
                                            if ("spotifyCover" in item)
                                                item.spotifyCover = true
""", 1)
    content = content.replace("                        shown: !root.familyFaced\n",
                              "                        shown: !root.familyFaced && !root.materiumGlass\n", 1)
    content = content.replace("                            id: playerLive\n",
                              "                            id: playerLive\n"
                              "                            // Keep playback controls and their glass on the same input surface.\n"
                              "                            allowed: false\n", 1)
    widget.write_text(before + plate + marker + content)

    presets = runtime / "modules/shared/mediaControls/presets"
    for name in ("AlbumArt", "Classic", "Compact", "ExpandingLyrics", "Full",
                 "Lyrics", "LyricsSplit", "Minimal", "Shape", "Visualizer"):
        path = presets / f"{name}Player.qml"
        source = path.read_text().replace("    id: root\n", "    id: root\n    property bool externalGlass: false\n", 1)
        before, marker, card = source.partition("        id: card\n")
        card = card.replace("        color: ", '        color: root.externalGlass ? "transparent" : ', 1)
        if name == "Full":
            card = card.replace("visible: Appearance.auroraEverywhere &&", "visible: !root.externalGlass && Appearance.auroraEverywhere &&")
        if name in ("Full", "Compact", "Shape"):
            card = card.replace("visible: !Appearance.editorialEverywhere && playerBase.",
                                "visible: !root.externalGlass && !Appearance.editorialEverywhere && playerBase.", 1)
        if name in ("Visualizer", "AlbumArt"):
            comment = "Gradient overlay for readability" if name == "Visualizer" else "Dark gradient overlay for text visibility"
            card = card.replace(f"        // {comment}\n        Rectangle {{\n",
                                f"        // {comment}\n        Rectangle {{\n            visible: !root.externalGlass\n", 1)
        if name == "AlbumArt":
            card = card.replace("opacity: Appearance.zzzEverywhere ? 0.32 : 1",
                                "opacity: root.externalGlass ? 0.28 : Appearance.zzzEverywhere ? 0.32 : 1", 1)
            card = card.replace("color: Appearance.inirEverywhere ",
                                'color: root.externalGlass ? "transparent" : Appearance.inirEverywhere ', 1)
        if name in ("Lyrics", "LyricsSplit"):
            art = "playerBase.displayedArtFilePath" if name == "Lyrics" else "!Appearance.zzzEverywhere"
            card = card.replace(f"visible: {art}", f"visible: !root.externalGlass && {art}", 1)
        path.write_text(before + marker + card)


def wire_spotify(runtime):
    media = runtime / "modules/shared/mediaControls"
    artwork = media / "components/PlayerArtwork.qml"
    source = artwork.read_text().replace("import QtQuick\n", "import QtQuick\nimport qs\n", 1)
    source = source.replace("    required property bool downloaded\n", '''    required property bool downloaded
    property var spotifyPlayer: null

    TapHandler {
        enabled: MateriumSpotify.matches(root.spotifyPlayer)
        acceptedButtons: Qt.LeftButton
        onTapped: MateriumSpotify.open(root.spotifyPlayer)
    }
    HoverHandler {
        enabled: MateriumSpotify.matches(root.spotifyPlayer)
        cursorShape: Qt.PointingHandCursor
    }
''', 1)
    artwork.write_text(source)

    for name in ("AlbumArt", "Classic", "Compact", "Disc", "ExpandingLyrics", "Full",
                 "LyricsSplit", "Minimal", "Shape", "Visualizer"):
        path = media / f"presets/{name}Player.qml"
        source = path.read_text()
        if "\nimport qs\n" not in source:
            source = source.replace("import QtQuick\n", "import QtQuick\nimport qs\n", 1)
        source = source.replace("    id: root\n", "    id: root\n    property bool spotifyCover: false\n", 1)
        source = re.sub(r"(?m)^([ \t]*)PlayerArtwork \{\n",
                        r"\1PlayerArtwork {\n\1    spotifyPlayer: root.spotifyCover ? root.player : null\n", source)
        if name in ("ExpandingLyrics", "Shape"):
            art = "artRect" if name == "ExpandingLyrics" else "shapeArtBox"
            before, marker, rest = source.partition(f"id: {art}\n")
            offset = "                    " if name == "ExpandingLyrics" else "                "
            handlers = (
                "TapHandler { enabled: root.spotifyCover && MateriumSpotify.matches(root.player); "
                "acceptedButtons: Qt.LeftButton; onTapped: MateriumSpotify.open(root.player) }",
                "HoverHandler { enabled: root.spotifyCover && MateriumSpotify.matches(root.player); "
                "cursorShape: Qt.PointingHandCursor }",
            )
            source = before + marker + "".join(offset + item + "\n" for item in handlers) + rest
        elif name == "Disc":
            source = source.replace(
                "            onClicked: playerBase.togglePlaying()\n",
                "            onClicked: {\n"
                "                if (root.spotifyCover && MateriumSpotify.matches(root.player)) MateriumSpotify.open(root.player);\n"
                "                else playerBase.togglePlaying();\n"
                "            }\n", 1)
        elif name == "AlbumArt":
            source = source.replace("        // Controls overlay at bottom\n", '''        MouseArea {
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: parent.height * 0.64
            enabled: root.spotifyCover && MateriumSpotify.matches(root.player)
            cursorShape: Qt.PointingHandCursor
            onClicked: MateriumSpotify.open(root.player)
        }

        // Controls overlay at bottom
''', 1)
        path.write_text(source)

    sidebar = runtime / "modules/ii/sidebarLeft/SidebarLeftContent.qml"
    source = sidebar.read_text().replace(
        '        if (root.ytMusicEnabled) result.push({ id: "ytmusic", icon: "library_music", name: Translation.tr("YT Music") })',
        '        if (root.ytMusicEnabled || MateriumSpotify.player || MateriumSpotify.desktopEntry)\n'
        '            result.push({ id: "ytmusic", icon: "library_music", name: "YouTube Music y Spotify" })',
        1,
    )
    source = source.replace("Component { id: ytMusicComp; InnerTuneView {} }",
                            "Component { id: ytMusicComp; MateriumMusicView { youtubeEnabled: root.ytMusicEnabled } }", 1)
    sidebar.write_text(source)


