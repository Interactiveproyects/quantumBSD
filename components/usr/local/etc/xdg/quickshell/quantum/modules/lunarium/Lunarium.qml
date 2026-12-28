import QtQuick
import Quickshell
import qs.services
Scope {
    LazyLoader { active: Shell.lunariumAppsOpen && !Shell.locked; LauncherWindow {} }
    Variants {
        model: Quickshell.screens
        Scope {
            id: output
            required property var modelData
            Stars { screen: output.modelData }
            Moon { screen: output.modelData }
        }
    }
}
