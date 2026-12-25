import QtQuick
import "themes.js" as Themes

// PanelBar.qml - the SysPulse panel bar: lays out the CPU / RAM / GPU / swap MetricBadge
// items in the configured order inside a style-specific frame (pill, HUD chassis,
// terminal line, ...). Supports horizontal and vertical panels.
// The SysPulse panel bar. Used by the real panel widget AND by the settings previews,
// so previews are rendered by exactly the same code as the live widget.
Item {
    id: bar
    // Design style identifier and the current metric values (percent, 0..100).
    property string style: "glass_pill"
    property real cpu: 0
    property real ram: 0
    property real gpu: 0
    property real swap: 0
    // Recent history of each metric, forwarded to styles that draw sparklines.
    property var cpuHist: []
    property var ramHist: []
    property var gpuHist: []
    property var swapHist: []
    // Height available in the panel (the panel thickness minus layout padding).
    property real barHeight: 36
    // Block order setting; "order" is its parsed, validated list of metric keys.
    property string metricOrder: "cpu,ram,gpu,swap"
    readonly property var order: Themes.order(metricOrder)
    // extra pixels the frame may grow beyond barHeight (into the panel padding)
    // Extra pixels the frame may grow beyond barHeight (into the panel padding).
    property real extraHeight: 0
    // User setting "animateIcons": forwarded to every MetricBadge (real-time icon animation on/off).
    property bool animateIcons: true

    // Normalised style identifier and its theme definition.
    readonly property string st: Themes.norm(style)
    readonly property var th: Themes.get(st)

    implicitWidth: frame.implicitWidth
    implicitHeight: barHeight
    width: implicitWidth
    height: implicitHeight

    // retro terminal blinking cursor phase
    // Retro terminal style: blinking cursor phase.
    property bool cursorOn: true
    Timer { interval: 530; repeat: true; running: bar.st === "retro_terminal"; onTriggered: bar.cursorOn = !bar.cursorOn }

    Item {
        id: frame
        x: Math.round((parent.width - width) / 2)
        y: Math.round((parent.height - height) / 2)
        height: {
            switch (bar.st) {
            // Fill the panel height with ~2 px breathing room top and bottom.
            case "minimal_mono": return Math.max(12, bar.barHeight + bar.extraHeight - 4)
            case "brutalist_bold": return bar.barHeight + bar.extraHeight - 6   // leaves room for the 3 px hard shadow below
            default: return Math.max(12, bar.barHeight + bar.extraHeight - 4)
            }
        }
        width: implicitWidth
        implicitWidth: {
            var extra = 18
            switch (bar.st) {
            case "minimal_mono": extra = 4; break
            case "clean_rings": case "pure_icons": extra = 4; break
            case "cyber_neon": extra = 26; break
            case "retro_terminal": extra = 18 + retroPrefix.implicitWidth + retroCursor.implicitWidth + 4; break
            case "brutalist_bold": extra = 16; break
            case "dynamic_island": extra = 22; break
            }
            return row.implicitWidth + extra
        }

        // ── backgrounds ──
        // glass pill
        Rectangle {
            anchors.fill: parent
            visible: bar.st === "glass_pill"
            radius: height / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.045) }
            }
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.15)
            Rectangle {
                anchors.top: parent.top; anchors.topMargin: 1; anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width * 0.7; height: 1; radius: 0.5; color: Qt.rgba(1, 1, 1, 0.10)
            }
        }
        // cyber neon chamfered chassis
        Canvas {
            id: cyberBg
            anchors.fill: parent
            visible: bar.st === "cyber_neon"
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"); ctx.reset()
                var c = Math.min(9, height * 0.3)
                /** Trace the style-specific outline of the bar frame, inset by the given amount (used for fills and clips). */
                function path(inset) {
                    var w = width - inset, h = height - inset, o = inset / 2
                    ctx.beginPath()
                    ctx.moveTo(o + c, o); ctx.lineTo(w - c, o); ctx.lineTo(w, o + c)
                    ctx.lineTo(w, h); ctx.lineTo(o + c, h); ctx.lineTo(o, h - c); ctx.lineTo(o, o + c)
                    ctx.closePath()
                }
                path(1)
                ctx.fillStyle = "#070914"; ctx.fill()
                ctx.lineWidth = 1.2; ctx.strokeStyle = "#00f0ff"; ctx.shadowColor = "#00f0ff"; ctx.shadowBlur = 5; ctx.stroke()
                // corner accents
                ctx.shadowBlur = 0
                ctx.fillStyle = "#ff2bd6"
                ctx.fillRect(width - c - 1, 1, c, 2)
                ctx.fillRect(1, height - 3, c, 2)
            }
        }
        // liquid bars container
        Rectangle {
            anchors.fill: parent
            visible: bar.st === "liquid_bars"
            radius: 8
            color: Qt.rgba(0.04, 0.07, 0.13, 0.55)
            border.width: 1; border.color: Qt.rgba(0.5, 0.7, 1, 0.18)
        }
        // retro terminal
        Rectangle {
            anchors.fill: parent
            visible: bar.st === "retro_terminal"
            radius: 2
            color: "#020a02"
            border.width: 1; border.color: "#1f8f3a"
            clip: true
            Column {
                anchors.fill: parent
                Repeater {
                    model: Math.ceil(frame.height / 3)
                    Rectangle { width: frame.width; height: 1; color: "#33ff66"; opacity: 0.06; }
                }
            }
        }
        // dynamic island
        Rectangle {
            anchors.fill: parent
            visible: bar.st === "dynamic_island"
            radius: height / 2
            color: "#000000"
            border.width: 1; border.color: "#1f1f22"
        }
        // brutalist slab
        Item {
            anchors.fill: parent
            visible: bar.st === "brutalist_bold"
            Rectangle { x: 3; y: 3; width: parent.width; height: parent.height; color: "#000000" }
            Rectangle { anchors.fill: parent; color: "#f4f1e8"; border.width: 3; border.color: "#000000" }
        }
        // aurora
        Rectangle {
            anchors.fill: parent
            visible: bar.st === "aurora_glow"
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(0.08, 0.25, 0.27, 0.75) }
                GradientStop { position: 0.35; color: Qt.rgba(0.18, 0.14, 0.36, 0.75) }
                GradientStop { position: 0.7; color: Qt.rgba(0.30, 0.12, 0.30, 0.72) }
                GradientStop { position: 1.0; color: Qt.rgba(0.08, 0.24, 0.22, 0.75) }
            }
            border.width: 1; border.color: Qt.rgba(0.75, 0.7, 1, 0.28)
            // drifting aurora band, clipped to the rounded pill (inset by the 1px border)
            // so it never paints outside the rounded boundary. Canvas clipping does not
            // use a layer/FBO, so the foreground text stays crisp.
            Canvas {
                id: band
                anchors.fill: parent
                antialiasing: true
                property real bandX: -width * 0.3
                readonly property real bandW: width * 0.35
                onBandXChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: requestPaint()
                SequentialAnimation on bandX {
                    running: bar.st === "aurora_glow"; loops: Animation.Infinite
                    NumberAnimation { from: -frame.width * 0.3; to: frame.width * 0.95; duration: 5200; easing.type: Easing.InOutSine }
                    NumberAnimation { from: frame.width * 0.95; to: -frame.width * 0.3; duration: 5200; easing.type: Easing.InOutSine }
                }
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    if (width <= 2 || height <= 2) return
                    var inset = 1
                    var x0 = inset, y0 = inset, w = width - 2 * inset, h = height - 2 * inset
                    var r = h / 2
                    ctx.beginPath()
                    ctx.moveTo(x0 + r, y0)
                    ctx.lineTo(x0 + w - r, y0)
                    ctx.arc(x0 + w - r, y0 + r, r, -Math.PI / 2, Math.PI / 2)
                    ctx.lineTo(x0 + r, y0 + h)
                    ctx.arc(x0 + r, y0 + r, r, Math.PI / 2, 3 * Math.PI / 2)
                    ctx.closePath()
                    ctx.clip()
                    var g = ctx.createLinearGradient(bandX, 0, bandX + bandW, 0)
                    g.addColorStop(0, "rgba(167,243,208,0)")
                    g.addColorStop(0.5, "rgba(167,243,208,0.18)")
                    g.addColorStop(1, "rgba(167,243,208,0)")
                    ctx.fillStyle = g
                    ctx.fillRect(bandX, 0, bandW, height)
                }
            }
        }
        // analog instrument cluster
        Rectangle {
            anchors.fill: parent
            visible: bar.st === "analog_dial"
            radius: 5
            gradient: Gradient { GradientStop { position: 0; color: "#2a2d35" } GradientStop { position: 1; color: "#14161b" } }
            border.width: 1; border.color: "#4b5563"
        }
        // spark live
        Rectangle {
            anchors.fill: parent
            visible: bar.st === "spark_live"
            radius: 6
            color: Qt.rgba(0.04, 0.06, 0.10, 0.7)
            border.width: 1; border.color: Qt.rgba(0.4, 0.6, 0.9, 0.22)
        }

        // retro prefix
        Text { renderType: Text.NativeRendering;
            id: retroPrefix
            visible: bar.st === "retro_terminal"
            text: "> "
            color: "#33ff66"; font.family: "DejaVu Sans Mono"; font.bold: true; font.pixelSize: (Math.max(9, Math.min(12, Math.round(frame.height * 0.34)))) | 0
            anchors.verticalCenter: parent.verticalCenter
            x: 9
        }
        Text { renderType: Text.NativeRendering;
            id: retroCursor
            visible: bar.st === "retro_terminal"
            text: "█"
            opacity: bar.cursorOn ? 0.9 : 0.0
            color: "#33ff66"; font.family: "DejaVu Sans Mono"; font.pixelSize: retroPrefix.font.pixelSize
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right; anchors.rightMargin: 8
        }

        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            x: {
                if (bar.st === "retro_terminal") return 9 + retroPrefix.implicitWidth
                if (bar.st === "cyber_neon") return 13
                if (bar.st === "minimal_mono") return 2
                if (bar.st === "clean_rings" || bar.st === "pure_icons") return 2
                if (bar.st === "brutalist_bold") return 8
                if (bar.st === "dynamic_island") return 11
                return 9
            }
            spacing: {
                switch (bar.st) {
                case "minimal_mono": return 14
                case "clean_rings": return 12
                case "pure_icons": return 12
                case "retro_terminal": return 8
                case "brutalist_bold": return 10
                case "dynamic_island": return 12
                case "analog_dial": return 9
                case "spark_live": return 9
                case "liquid_bars": return 10
                default: return 11
                }
            }
            readonly property real ih: frame.height

            component Sep: Rectangle { anchors.verticalCenter: parent ? parent.verticalCenter : undefined }

            Repeater {
                model: bar.order
                Row {
                    id: cell
                    required property int index
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: row.spacing
                    readonly property string k: modelData
                    readonly property bool sepVisible: index > 0 && (bar.st === "glass_pill" || bar.st === "cyber_neon" || bar.st === "retro_terminal" || bar.st === "spark_live" || bar.st === "aurora_glow" || bar.st === "brutalist_bold")

                    Rectangle {
                        visible: cell.sepVisible
                        anchors.verticalCenter: parent.verticalCenter
                        width: bar.st === "brutalist_bold" ? 2 : 1
                        height: bar.st === "brutalist_bold" ? row.ih * 0.7 : row.ih * 0.55
                        color: {
                            switch (bar.st) {
                            case "cyber_neon": return Qt.rgba(0, 0.94, 1, 0.35)
                            case "retro_terminal": return Qt.rgba(0.2, 1, 0.4, 0.3)
                            case "brutalist_bold": return "#000000"
                            case "spark_live": return Qt.rgba(0.5, 0.7, 1, 0.18)
                            default: return Qt.rgba(1, 1, 1, 0.10)
                            }
                        }
                    }
                    MetricBadge {
                        anchors.verticalCenter: parent.verticalCenter
                        style: bar.st
                        kind: cell.k
                        h: row.ih
                        loadShift: bar.th.loadShift
                        animateIcons: bar.animateIcons
                        baseColor: Themes.color(bar.st, cell.k)
                        value: cell.k === "cpu" ? bar.cpu : cell.k === "ram" ? bar.ram : cell.k === "gpu" ? bar.gpu : bar.swap
                        history: cell.k === "cpu" ? bar.cpuHist : cell.k === "ram" ? bar.ramHist : cell.k === "gpu" ? bar.gpuHist : bar.swapHist
                    }
                }
            }
        }
    }
}
