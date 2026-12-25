import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support 2.0 as P5Support
import "i18n.js" as I18n
import "themes.js" as Themes

// main.qml - root component of the SysPulse widget.
// Periodically runs contents/code/syspulse-stats.py, stores the CPU / RAM / GPU / swap
// readings and their recent history, and shows them in the panel (compactRepresentation,
// drawn by PanelBar) and in the detail popup (fullRepresentation, four BentoCard items).
PlasmoidItem {
    id: root

    // Latest telemetry received from syspulse-stats.py (percentages are 0..100, memory values are bytes).
    property real cpu: 0
    property real ram: 0
    property real swap: 0
    property real gpu: 0
    property int cores: 0
    property var loadAvg: [0, 0, 0]
    property real ramUsed: 0
    property real ramTotal: 0
    property real swapUsed: 0
    property real swapTotal: 0
    property string gpuName: ""
    property real gpuMemUsed: 0
    property real gpuMemTotal: 0
    property var gpuTemp: null
    property bool gpuSuspended: false
    property bool gpuAvailable: false
    property bool haveData: false
    property string lastError: ""

    // Rolling history (last 30 samples) of each metric, used by the sparklines.
    property var cpuHist: []
    property var ramHist: []
    property var gpuHist: []
    property var swapHist: []

    // Normalised settings: interface language, design style and metric block order.
    readonly property string lang: I18n.norm(Plasmoid.configuration.language)
    readonly property string styleId: Themes.norm(Plasmoid.configuration.themeStyle)
    readonly property var metricOrder: Themes.order(Plasmoid.configuration.metricOrder)
    // User setting "animateIcons": real-time, load-driven animation of the CPU / RAM / GPU / swap icons.
    readonly property bool animateIcons: Plasmoid.configuration.animateIcons !== false
    /** Translate a string key into the configured interface language. */
    function tr(key) { return I18n.t(lang, key) }

    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground

    /** Format a byte count as "x.y GiB" with the localised unit. */
    function gib(bytes) { return (bytes / 1073741824).toFixed(1) + " " + tr("gib") }
    /** Return a copy of the history array with v appended, keeping at most the last 30 samples. */
    function pushHist(arr, v) {
        var a = arr.slice()
        a.push(v)
        while (a.length > 30) a.shift()
        return a
    }
    /** Return the local filesystem path of contents/code/syspulse-stats.py inside the installed package. */
    function scriptPath() {
        var u = Qt.resolvedUrl("../code/syspulse-stats.py").toString()
        if (u.indexOf("file://") === 0) u = u.substring(7)
        return decodeURIComponent(u)
    }
    readonly property string command: "python3 '" + scriptPath() + "'"

    /** Run the telemetry script once; the result arrives in statsSource.onNewData. */
    function poll() {
        statsSource.disconnectSource(command)
        statsSource.connectSource(command)
    }

    // Runs syspulse-stats.py and parses its JSON output into the properties above.
    P5Support.DataSource {
        id: statsSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            var out = data["stdout"]
            disconnectSource(sourceName)
            if (!out || out.length === 0) { root.lastError = "no data"; return }
            try {
                var d = JSON.parse(out)
                root.cpu = d.cpu; root.ram = d.ram; root.swap = d.swap
                root.cores = d.cores; root.loadAvg = d.load
                root.ramUsed = d.ram_used; root.ramTotal = d.ram_total
                root.swapUsed = d.swap_used; root.swapTotal = d.swap_total
                var gp = d.gpu
                root.gpuAvailable = gp.available
                root.gpuSuspended = gp.suspended
                root.gpu = gp.suspended ? 0 : gp.util
                if (gp.name) root.gpuName = gp.name
                root.gpuMemUsed = gp.mem_used; root.gpuMemTotal = gp.mem_total
                root.gpuTemp = gp.temp
                root.cpuHist = pushHist(root.cpuHist, root.cpu)
                root.ramHist = pushHist(root.ramHist, root.ram)
                root.gpuHist = pushHist(root.gpuHist, root.gpu)
                root.swapHist = pushHist(root.swapHist, root.swap)
                root.haveData = true
                root.lastError = ""
            } catch (e) {
                root.lastError = String(e)
            }
        }
    }

    // Update interval from settings (ms); default 1500, clamped to 250..60000.
    readonly property int updateIntervalMs: {
        var v = parseInt(Plasmoid.configuration.updateIntervalMs)
        if (isNaN(v) || v <= 0) v = 1500
        return Math.max(250, Math.min(60000, v))
    }
    /** Build the localised "refresh 1.5 s" label shown in the popup header. */
    function refreshLabel() {
        var ms = root.updateIntervalMs
        var txt
        if (ms % 1000 === 0) txt = (ms / 1000) + " " + root.tr("sec")
        else if (ms >= 1000) txt = (ms / 1000).toFixed(1).replace(".", root.lang === "ru" || root.lang === "de" ? "," : ".") + " " + root.tr("sec")
        else txt = ms + " " + root.tr("ms")
        return root.lang === "zh" ? "每 " + txt + " " + root.tr("refreshWord") : root.tr("refreshWord") + " " + txt
    }

    // Periodic refresh at the configured interval; polls immediately when the interval changes.
    Timer {
        id: pollTimer
        interval: root.updateIntervalMs
        onIntervalChanged: if (root.haveData) root.poll()
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.poll()
    }

    toolTipMainText: "SysPulse"
    toolTipSubText: "CPU " + Math.round(cpu) + "%  ·  RAM " + Math.round(ram) + "%  ·  GPU "
                    + (gpuSuspended ? tr("sleep") : Math.round(gpu) + "%") + "  ·  Swap " + Math.round(swap) + "%"
                    + "\n" + I18n.f(lang, "tooltipCpu", cores, loadAvg.join(" / "))
                    + "\nRAM " + gib(ramUsed) + " / " + gib(ramTotal)
                    + "\nGPU " + gpuName + (gpuTemp !== null ? ", " + Math.round(gpuTemp) + " °C" : "")
                    + (gpuMemTotal > 0 ? ", VRAM " + Math.round(gpuMemUsed) + " / " + Math.round(gpuMemTotal) + " " + tr("mib") : "")
                    + "\nSwap " + gib(swapUsed) + " / " + gib(swapTotal)

    // Panel representation: the compact PanelBar; a left click toggles the detail popup.
    compactRepresentation: Item {
        id: compact
        readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
        // Panel windows are exactly the panel thickness; the panel layout insets the
        // applet by its padding. Grow the bar into that inset, leaving ~2 px.
        readonly property real panelThickness: {
            var w = compact.Window.window
            if (!w) return 0
            return vertical ? w.width : w.height
        }
        readonly property real panelExtra: {
            var h = vertical ? compact.width : compact.height
            if (panelThickness <= 0 || h <= 0 || panelThickness > 200) return 0
            return Math.max(0, panelThickness - h)
        }
        Layout.minimumWidth: vertical ? 30 : bar.implicitWidth + 4
        Layout.minimumHeight: vertical ? bar.implicitWidth + 4 : 24
        Layout.preferredWidth: Layout.minimumWidth
        Layout.preferredHeight: Layout.minimumHeight

        // Custom compact representations do not get the default click handler:
        // toggle the detail popup on left click (same as DefaultCompactRepresentation).
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: root.expanded = !root.expanded
        }

        PanelBar {
            id: bar
            // whole-pixel placement keeps glyphs crisp
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            barHeight: vertical ? parent.width : parent.height
            extraHeight: compact.panelExtra
            metricOrder: root.metricOrder.join(",")
            style: root.styleId
            animateIcons: root.animateIcons
            cpu: root.cpu; ram: root.ram; gpu: root.gpu; swap: root.swap
            cpuHist: root.cpuHist; ramHist: root.ramHist; gpuHist: root.gpuHist; swapHist: root.swapHist
        }
    }

    // Detail popup: header with status dot and refresh label, plus a 2x2 grid of BentoCard items in the configured order.
    fullRepresentation: Item {
        id: full
        Layout.minimumWidth: 380
        Layout.minimumHeight: 330
        Layout.preferredWidth: 470
        Layout.preferredHeight: 400

        readonly property string st: root.styleId
        readonly property bool brutal: st === "brutalist_bold"
        readonly property color headFg: brutal ? "#000000" : "#f3f5fa"
        readonly property color subFg: brutal ? "#333333" : (st === "retro_terminal" ? "#3fbf5f" : "#8b91a1")
        readonly property string headFont: (st === "retro_terminal" || st === "cyber_neon") ? "DejaVu Sans Mono" : Qt.application.font.family

        // style-specific popup backdrop (drawn over the default dialog background)
        Rectangle {
            anchors.fill: parent
            anchors.margins: -20
            visible: Themes.get(full.st).popupBg !== ""
            color: Themes.get(full.st).popupBg || "transparent"
            border.width: full.st === "retro_terminal" ? 1 : (full.st === "brutalist_bold" ? 3 : 0)
            border.color: full.st === "retro_terminal" ? "#1f8f3a" : "#000000"
            // aurora gradient overlay
            Gradient {
                id: auroraGrad
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#0b1f2a" }
                GradientStop { position: 0.5; color: "#1d1640" }
                GradientStop { position: 1; color: "#2a1230" }
            }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -20
            visible: full.st === "aurora_glow"
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#0b1f2a" }
                GradientStop { position: 0.5; color: "#1d1640" }
                GradientStop { position: 1; color: "#2a1230" }
            }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -20
            color: "transparent"
            Column {
                visible: full.st === "retro_terminal"
                anchors.fill: parent
                Repeater { model: Math.ceil(parent.height / 3); Rectangle { width: full.width + 40; height: 1; color: "#33ff66"; opacity: 0.05 } }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                spacing: 8
                Rectangle {
                    width: 8; height: 8; radius: full.st === "brutalist_bold" || full.st === "retro_terminal" || full.st === "cyber_neon" ? 0 : 4
                    color: root.haveData ? (full.st === "retro_terminal" ? "#33ff66" : "#34d399") : "#fb7185"
                    SequentialAnimation on opacity {
                        running: root.haveData; loops: Animation.Infinite
                        NumberAnimation { from: 1; to: 0.35; duration: 750 }
                        NumberAnimation { from: 0.35; to: 1; duration: 750 }
                    }
                }
                Text { renderType: Text.NativeRendering;
                    text: full.st === "retro_terminal" ? "syspulse@plasma:~$" : "SysPulse"
                    color: full.st === "retro_terminal" ? "#33ff66" : full.headFg
                    font.pixelSize: 15
                    font.family: full.headFont
                    font.weight: full.brutal || full.st === "dynamic_island" ? Font.Black : Font.DemiBold
                }
                Text { renderType: Text.NativeRendering;
                    text: root.tr("subtitle")
                    color: full.subFg
                    font.pixelSize: 11
                    font.family: full.headFont
                    Layout.fillWidth: true
                }
                Text { renderType: Text.NativeRendering;
                    text: root.refreshLabel()
                    color: full.brutal ? "#333333" : "#6f7585"
                    font.pixelSize: 10
                    font.family: full.headFont
                }
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 2
                columnSpacing: full.brutal ? 14 : 10
                rowSpacing: full.brutal ? 14 : 10

                Repeater {
                    model: root.metricOrder
                    BentoCard {
                        id: bento
                        required property string modelData
                        readonly property string k: modelData
                        Layout.fillWidth: true; Layout.fillHeight: true
                        style: root.styleId
                        kind: k
                        animateIcons: root.animateIcons
                        title: root.tr(k + "Title")
                        baseColor: Themes.color(root.styleId, k)
                        value: k === "cpu" ? root.cpu : k === "ram" ? root.ram : k === "gpu" ? root.gpu : root.swap
                        history: k === "cpu" ? root.cpuHist : k === "ram" ? root.ramHist : k === "gpu" ? root.gpuHist : root.swapHist
                        primary: {
                            switch (k) {
                            case "cpu": return I18n.f(root.lang, "cpuAvg", root.cores)
                            case "ram": return root.gib(root.ramUsed) + " / " + root.gib(root.ramTotal)
                            case "gpu": return root.gpuSuspended ? root.tr("gpuSleep") : (root.gpuName || root.tr("gpuNA"))
                            default: return root.swapTotal > 0 ? root.gib(root.swapUsed) + " / " + root.gib(root.swapTotal) : root.tr("swapOff")
                            }
                        }
                        secondary: {
                            switch (k) {
                            case "cpu": return root.tr("la") + " " + root.loadAvg.map(function(x) { return Number(x).toFixed(2) }).join("  ")
                            case "ram": return I18n.f(root.lang, "free", root.gib(root.ramTotal - root.ramUsed))
                            case "gpu": return (root.gpuMemTotal > 0 ? "VRAM " + Math.round(root.gpuMemUsed) + " / " + Math.round(root.gpuMemTotal) + " " + root.tr("mib") : "")
                                        + (root.gpuTemp !== null && !root.gpuSuspended ? "  ·  " + Math.round(root.gpuTemp) + " °C" : "")
                            default: return root.swapTotal > 0 ? I18n.f(root.lang, "free", root.gib(root.swapTotal - root.swapUsed)) : ""
                            }
                        }
                    }
                }
            }
        }
    }
}
