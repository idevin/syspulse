import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import "i18n.js" as I18n
import "themes.js" as Themes

// configAppearance.qml - "Appearance" settings page: a pinned live preview of the
// panel bar and a scrollable gallery of the 12 design styles; clicking a card sets cfg_themeStyle.
// SysPulse settings · section "Appearance": pinned live preview + scrollable design style cards
KCM.SimpleKCM {
    id: root

    // Settings values exposed by the Plasma config dialog (cfg_<key> is saved on Apply).
    property string cfg_themeStyle
    property string cfg_themeStyleDefault
    // language and block order are edited in the General section; use the dialog's pending
    // cfg_ values when exposed here, otherwise the saved widget configuration
    property string cfg_language
    property string cfg_metricOrder
    // Real-time icon animation setting (edited in the General section); pending dialog value when exposed.
    property bool cfg_animateIcons
    readonly property bool animateIcons: (cfg_animateIcons === undefined ? savedCfg("animateIcons", true) : cfg_animateIcons) !== false

    // Normalised language, selected style and block order used by the previews.
    readonly property string lang: I18n.norm(cfg_language ? cfg_language : savedCfg("language", cfg_language))
    readonly property string styleId: Themes.norm(cfg_themeStyle)
    readonly property var orderList: Themes.order(cfg_metricOrder ? cfg_metricOrder : savedCfg("metricOrder", cfg_metricOrder))
    readonly property string orderStr: orderList.join(",")
    /** Translate a string key into the current interface language. */
    function tr(key) { return I18n.t(lang, key) }

    // Read a saved value from the widget config (plasmoid is provided by the Plasma config dialog;
    // absent in plain offscreen tests, hence the guarded lookup).
    function savedCfg(key, fallback) {
        try {
            if (typeof plasmoid !== "undefined" && plasmoid && plasmoid.configuration
                    && plasmoid.configuration[key] !== undefined && plasmoid.configuration[key] !== null)
                return plasmoid.configuration[key]
        } catch (e) {}
        return fallback
    }

    implicitWidth: Kirigami.Units.gridUnit * 36
    implicitHeight: Kirigami.Units.gridUnit * 34
    headerPaddingEnabled: true
    bottomPadding: 24

    // gently fluctuating sample telemetry for the live previews
    // Gently fluctuating sample telemetry for the live previews.
    property real sCpu: 42
    property real sRam: 64
    property real sGpu: 29
    property real sSwap: 11
    property var hCpu: [30, 35, 41, 38, 45, 50, 44, 40, 36, 42, 47, 43, 39, 42]
    property var hRam: [60, 61, 62, 62, 63, 63, 64, 64, 63, 64, 65, 64, 64, 64]
    property var hGpu: [10, 18, 35, 60, 48, 30, 22, 25, 40, 33, 27, 31, 29, 29]
    property var hSwap: [8, 8, 9, 9, 10, 10, 10, 11, 11, 10, 11, 11, 11, 11]
    /** Random-walk a sample value by up to amp/2, clamped to [lo, hi]. */
    function walk(v, amp, lo, hi) { return Math.max(lo, Math.min(hi, v + (Math.random() - 0.5) * amp)) }
    /** Append v to a sample history array, keeping at most 30 values. */
    function push(arr, v) { var a = arr.slice(); a.push(v); while (a.length > 30) a.shift(); return a }
    Timer {
        interval: 900; repeat: true; running: true
        onTriggered: {
            root.sCpu = root.walk(root.sCpu, 14, 8, 92)
            root.sRam = root.walk(root.sRam, 3, 40, 85)
            root.sGpu = root.walk(root.sGpu, 22, 0, 97)
            root.sSwap = root.walk(root.sSwap, 2, 2, 40)
            root.hCpu = root.push(root.hCpu, root.sCpu)
            root.hRam = root.push(root.hRam, root.sRam)
            root.hGpu = root.push(root.hGpu, root.sGpu)
            root.hSwap = root.push(root.hSwap, root.sSwap)
        }
    }

    // ── Pinned large live preview in SimpleKCM header ──
    header: ColumnLayout {
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            QQC2.Label { text: root.tr("preview"); font.weight: Font.DemiBold }
            QQC2.Label { text: "· " + I18n.styleName(root.lang, root.styleId); opacity: 0.8 }
            Item { Layout.fillWidth: true }
            QQC2.Label { text: root.tr("previewHint"); opacity: 0.55; font.pixelSize: 11 }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 84
            radius: 10
            clip: true
            // dark panel-like backdrop
            gradient: Gradient {
                GradientStop { position: 0; color: "#1b1d24" }
                GradientStop { position: 1; color: "#101116" }
            }
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
            // faux panel strip
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                height: 44
                color: Qt.rgba(1, 1, 1, 0.035)
                Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
            }
            // No scaling: any scale != 1.0 resamples the text and makes it blurry.
            Item {
                width: big.implicitWidth; height: 42
                x: Math.round((parent.width - width) / 2)
                y: Math.round((parent.height - height) / 2)
                PanelBar {
                    id: big
                    anchors.centerIn: parent
                    barHeight: 42
                    style: root.styleId
                    animateIcons: root.animateIcons
                    metricOrder: root.orderStr
                    cpu: root.sCpu; ram: root.sRam; gpu: root.sGpu; swap: root.sSwap
                    cpuHist: root.hCpu; ramHist: root.hRam; gpuHist: root.hGpu; swapHist: root.hSwap
                }
            }
        }
        QQC2.Label {
            text: root.tr("style")
            font.weight: Font.DemiBold
            Layout.topMargin: 4
        }
    }

    // ── Style gallery directly inside SimpleKCM's native ScrollablePage Flickable ──
    ColumnLayout {
        spacing: 10

        Repeater {
            model: Themes.ORDER
            Rectangle {
                id: tile
                required property string modelData
                readonly property string sid: modelData
                readonly property bool sel: root.styleId === sid
                Layout.fillWidth: true
                Layout.preferredHeight: 104
                radius: 10
                color: sel ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.16)
                           : (tileMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.035))
                border.width: sel ? 2 : 1
                border.color: sel ? Kirigami.Theme.highlightColor : Qt.rgba(1, 1, 1, 0.10)
                Behavior on color { ColorAnimation { duration: 180 } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 3
                    RowLayout {
                        Layout.fillWidth: true
                        QQC2.Label {
                            text: I18n.styleName(root.lang, tile.sid)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            visible: tile.sel
                            width: 16; height: 16; radius: 8
                            color: Kirigami.Theme.highlightColor
                            Text { renderType: Text.NativeRendering; anchors.centerIn: parent; text: "✓"; color: Kirigami.Theme.highlightedTextColor; font.pixelSize: 11; font.bold: true }
                        }
                    }
                    QQC2.Label {
                        text: I18n.styleDesc(root.lang, tile.sid)
                        opacity: 0.65
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    // authentic live miniature rendered by the real panel component
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 6
                        color: "#14161c"
                        clip: true
                        // No downscaling: shrinking the miniature blurred the text.
                        Item {
                            width: mini.implicitWidth; height: 42
                            x: Math.round((parent.width - width) / 2)
                            y: Math.round((parent.height - height) / 2)
                            PanelBar {
                                id: mini
                                anchors.centerIn: parent
                                barHeight: 42
                                style: tile.sid
                                animateIcons: root.animateIcons
                                metricOrder: root.orderStr
                                cpu: root.sCpu; ram: root.sRam; gpu: root.sGpu; swap: root.sSwap
                                cpuHist: root.hCpu; ramHist: root.hRam; gpuHist: root.hGpu; swapHist: root.hSwap
                            }
                        }
                    }
                }
                MouseArea {
                    id: tileMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cfg_themeStyle = tile.sid
                }
            }
        }
    }
}
