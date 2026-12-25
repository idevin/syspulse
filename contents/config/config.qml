import QtQuick
import org.kde.plasma.configuration 2.0

// config.qml - registers the two settings pages of SysPulse in the Plasma configuration dialog:
// "General" (configGeneral.qml) and "Appearance" (configAppearance.qml).
ConfigModel {
    ConfigCategory {
        name: i18nc("@title", "General")
        icon: "configure"
        source: "configGeneral.qml"
    }
    ConfigCategory {
        name: i18nc("@title", "Appearance")
        icon: "preferences-desktop-theme"
        source: "configAppearance.qml"
    }
}
