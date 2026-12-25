import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import "i18n.js" as I18n
import "themes.js" as Themes

// configGeneral.qml - "General" settings page: interface language, update interval
// and block order (move blocks left / right, reset), with a compact live preview.
// SysPulse settings · section "General": language, update interval, block order + compact live preview
KCM.SimpleKCM {
    id: root

    // Settings values exposed by the Plasma config dialog (cfg_<key> is saved on Apply).
    property string cfg_language
    property string cfg_languageDefault
    property int cfg_updateIntervalMs
    property int cfg_updateIntervalMsDefault
    property string cfg_metricOrder
    property string cfg_metricOrderDefault
    // Real-time icon animation toggle (saved as "animateIcons"); default on.
    property bool cfg_animateIcons: true
    property bool cfg_animateIconsDefault

    // Normalised interface language used for the labels on this page.
    readonly property string lang: I18n.norm(cfg_language)
    // preview follows the style chosen in the Appearance section: the dialog's pending
    // cfg_themeStyle when it is exposed here, otherwise the saved widget style
    property string cfg_themeStyle
    // Pending state of the icon animation switch, used by the live preview for immediate feedback.
    readonly property bool animateIcons: cfg_animateIcons !== false
    readonly property string styleId: Themes.norm(cfg_themeStyle ? cfg_themeStyle : savedCfg("themeStyle", cfg_themeStyle))
    readonly property var orderList: Themes.order(cfg_metricOrder)
    readonly property string orderStr: orderList.join(",")
    /** Move the metric block at index i one position left (dir = -1) or right (dir = +1) and store the new order in cfg_metricOrder. */
    function moveBlock(i, dir) {
        var a = orderList.slice()
        var j = i + dir
        if (j < 0 || j >= a.length) return
        var t = a[i]; a[i] = a[j]; a[j] = t
        cfg_metricOrder = a.join(",")
    }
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
    // Compact page: just tall enough for the controls, the animation switch and the live preview.
    implicitHeight: Kirigami.Units.gridUnit * 19

    // gently fluctuating sample telemetry for the live previews
    // Gently fluctuating sample telemetry for the live preview.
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

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        // ── Language selector ──
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            QQC2.Label {
                text: root.tr("language")
                font.weight: Font.DemiBold
            }
            RowLayout {
                spacing: 6
                Layout.fillWidth: true
                Repeater {
                    model: [ { id: "en", label: "EN" }, { id: "ru", label: "RUS" }, { id: "de", label: "DE" }, { id: "zh", label: "中文" } ]
                    QQC2.Button {
                        id: langBtn
                        required property var modelData
                        text: modelData.label
                        checkable: true
                        checked: root.lang === modelData.id
                        onClicked: root.cfg_language = modelData.id
                        Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 3)
                        background: Rectangle {
                            radius: height / 2
                            color: langBtn.checked ? Kirigami.Theme.highlightColor : (langBtn.hovered ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05))
                            border.width: 1
                            border.color: langBtn.checked ? Kirigami.Theme.highlightColor : Qt.rgba(1, 1, 1, 0.15)
                            Behavior on color { ColorAnimation { duration: 200 } }
                        }
                        contentItem: Text {
                            text: langBtn.text
                            color: langBtn.checked ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.weight: langBtn.checked ? Font.DemiBold : Font.Normal
                        }
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }

        // ── Update interval (ms) ──
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            QQC2.Label {
                text: root.tr("interval")
                font.weight: Font.DemiBold
            }
            QQC2.SpinBox {
                id: intervalSpin
                from: 250
                to: 60000
                stepSize: 100
                editable: true
                value: root.cfg_updateIntervalMs
                Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                validator: IntValidator { bottom: 250; top: 60000 }
                textFromValue: function(value, locale) { return Number(value).toLocaleString(locale, "f", 0) + " " + root.tr("ms") }
                valueFromText: function(text, locale) {
                    var digits = String(text).replace(/[^0-9]/g, "")
                    var v = digits.length ? parseInt(digits, 10) : root.cfg_updateIntervalMs
                    return Math.max(250, Math.min(60000, v))
                }
                onValueModified: root.cfg_updateIntervalMs = value
            }
            QQC2.Label {
                text: root.tr("intervalHint")
                opacity: 0.6
                font.pixelSize: 11
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        // ── Block order ──
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            QQC2.Label {
                text: root.tr("blockOrder")
                font.weight: Font.DemiBold
            }
            QQC2.Label {
                text: root.tr("blockOrderHint")
                opacity: 0.6
                font.pixelSize: 11
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            QQC2.Button {
                text: root.tr("resetOrder")
                enabled: root.orderStr !== Themes.order(root.cfg_metricOrderDefault).join(",")
                onClicked: root.cfg_metricOrder = Themes.order(root.cfg_metricOrderDefault).join(",")
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: root.orderList
                Rectangle {
                    id: chip
                    required property int index
                    required property string modelData
                    readonly property color chipColor: Themes.color(root.styleId, modelData)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: 8
                    color: Qt.rgba(chipColor.r, chipColor.g, chipColor.b, 0.12)
                    border.width: 1
                    border.color: Qt.rgba(chipColor.r, chipColor.g, chipColor.b, 0.55)
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        spacing: 2
                        QQC2.ToolButton {
                            text: "←"
                            enabled: chip.index > 0
                            Layout.preferredWidth: 30
                            onClicked: root.moveBlock(chip.index, -1)
                        }
                        Text {
                            renderType: Text.NativeRendering
                            text: (chip.index + 1) + ". " + chip.modelData.toUpperCase()
                            color: chip.chipColor
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            Layout.fillWidth: true
                        }
                        QQC2.ToolButton {
                            text: "→"
                            enabled: chip.index < root.orderList.length - 1
                            Layout.preferredWidth: 30
                            onClicked: root.moveBlock(chip.index, 1)
                        }
                    }
                }
            }
        }

        // ── Real-time icon animation switch ──
        // Turns the load-driven animation of the CPU / RAM / GPU / swap icons on or off.
        // The live preview below reacts immediately because it is bound to cfg_animateIcons.
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            QQC2.Label {
                text: root.tr("animateIcons")
                font.weight: Font.DemiBold
            }
            QQC2.Switch {
                id: animSwitch
                checked: root.cfg_animateIcons !== false
                onToggled: root.cfg_animateIcons = checked
                Layout.alignment: Qt.AlignVCenter
            }
            QQC2.Label {
                text: root.tr("animateIconsHint")
                opacity: 0.6
                font.pixelSize: 11
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        // ── Compact live preview (immediate feedback when reordering blocks) ──
        // ── Large live preview ──
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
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
        }

        // Absorb any extra vertical space below the preview so the preview stays
        // directly under the controls instead of being pushed to the bottom.
        Item { Layout.fillHeight: true; Layout.minimumHeight: 0 }
    }
}
