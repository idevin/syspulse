import QtQuick
import QtQuick.Layouts
import "themes.js" as Themes

// BentoCard.qml - one detail card of the popup (Bento grid): metric indicator, big
// percentage, title, detail lines and a history sparkline.
// Popup detail card; appearance follows the selected style.
// Popup detail card; appearance follows the selected style.
Rectangle {
    id: card
    // Design style identifier.
    property string style: "glass_pill"
    // Card title, e.g. "CPU · PROCESSOR".
    property string title: ""
    // Metric shown by this card: cpu | ram | gpu | swap.
    property string kind: "cpu"
    // Metric value in percent (0..100).
    property real value: 0
    // Accent colour of the metric.
    property color baseColor: "#38bdf8"
    // Detail lines under the percentage (e.g. memory used / total, GPU name, load average).
    property string primary: ""
    property string secondary: ""
    // Recent values drawn as a sparkline at the bottom of the card.
    property var history: []
    // User setting "animateIcons": forwarded to the embedded MetricBadge icon.
    property bool animateIcons: true

    // Normalised style, its theme definition, and text colours for dark / light styles.
    readonly property string st: Themes.norm(style)
    readonly property var th: Themes.get(st)
    readonly property bool mono: th.mono
    readonly property bool dark: st !== "brutalist_bold"
    readonly property color fg: dark ? "#f3f5fa" : "#000000"
    readonly property color fg2: dark ? "#d7dbe5" : "#1f1f1f"
    readonly property color fg3: dark ? "#8b91a1" : "#444444"

    radius: th.cardRadius
    color: {
        switch (st) {
        case "cyber_neon": return "#0b0f22"
        case "liquid_bars": return Qt.rgba(1, 1, 1, 0.05)
        case "minimal_mono": return "transparent"
        case "retro_terminal": return "#041204"
        case "dynamic_island": return "#1c1c1e"
        case "brutalist_bold": return baseColor
        case "aurora_glow": return Qt.rgba(1, 1, 1, 0.05)
        case "analog_dial": return "#1c1f26"
        case "spark_live": return "#0f172a"
        default: return Qt.rgba(1, 1, 1, 0.045)
        }
    }
    border.width: th.cardBorder
    border.color: {
        switch (st) {
        case "cyber_neon": return baseColor
        case "retro_terminal": return "#1f8f3a"
        case "brutalist_bold": return "#000000"
        case "aurora_glow": return Qt.rgba(baseColor.r, baseColor.g, baseColor.b, 0.35)
        case "analog_dial": return "#4b5563"
        case "spark_live": return Qt.rgba(baseColor.r, baseColor.g, baseColor.b, 0.25)
        case "liquid_bars": return Qt.rgba(baseColor.r, baseColor.g, baseColor.b, 0.25)
        default: return Qt.rgba(1, 1, 1, 0.08)
        }
    }
    implicitHeight: 150
    clip: true

    // brutalist hard shadow
    Rectangle {
        visible: card.st === "brutalist_bold"
        x: 4; y: 4; width: parent.width; height: parent.height
        color: "#000000"; z: -1
    }
    // retro scanlines
    Column {
        visible: card.st === "retro_terminal"
        anchors.fill: parent
        Repeater { model: Math.ceil(card.height / 3); Rectangle { width: card.width; height: 1; color: "#33ff66"; opacity: 0.05 } }
    }
    // liquid fill from bottom
    Rectangle {
        visible: card.st === "liquid_bars"
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: parent.height * Math.max(0, Math.min(100, card.value)) / 100
        Behavior on height { NumberAnimation { duration: 750; easing.type: Easing.OutCubic } }
        opacity: 0.22
        gradient: Gradient { GradientStop { position: 0; color: card.baseColor } GradientStop { position: 1; color: Qt.rgba(card.baseColor.r, card.baseColor.g, card.baseColor.b, 0.4) } }
    }
    // aurora corner glow
    Rectangle {
        visible: card.st === "aurora_glow"
        width: parent.width * 0.9; height: width; radius: width / 2
        x: -width * 0.45; y: -height * 0.55
        color: card.baseColor; opacity: 0.16
    }
    // minimal: hairline under card
    Rectangle {
        visible: card.st === "minimal_mono"
        anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
        height: 1; color: Qt.rgba(1, 1, 1, 0.14)
        Rectangle { height: 1; width: parent.width * card.value / 100; color: "#e5e7eb" }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            // indicator: only the ring / style graphic of MetricBadge is shown (clipped to it),
            // its small duplicate percentage / tag is cut off so it never runs into the big percentage
            Item {
                id: indicator
                readonly property bool shown: card.st !== "spark_live" && card.st !== "retro_terminal" && card.st !== "minimal_mono" && card.st !== "brutalist_bold"
                visible: shown
                // No clipping here: the duplicate percentage / tag of the embedded badge is hidden
                // instead (hideLabels), so rings, icons and glow halos that extend past the graphic
                // bounds (glass-pill hot glow: 4 px on every side, aurora halo) are never cut off.
                clip: false
                Layout.preferredWidth: shown ? graphicWidth : 0
                Layout.preferredHeight: 40

                // width of the left-most graphic (ring / tube / dial) inside the badge, in badge coordinates
                property real graphicWidth: 28
                property int revision: 0
                /** Return true if the item is a Text element (labels are excluded from the graphic bounds). */
                function isText(o) { return o.text !== undefined && o.font !== undefined }
                /** Return true if the item is the Loader that holds the style component inside MetricBadge. */
                function isLoader(o) { return o.item !== undefined && o.status !== undefined && o.sourceComponent !== undefined }
                /** Hide every Text item inside the embedded MetricBadge (its small duplicate percentage / tag). */
                function hideLabels(o) {
                    if (isText(o)) { o.visible = false; return }
                    for (var i = 0; i < o.children.length; i++) hideLabels(o.children[i])
                }
                /** Measure the style graphic inside the embedded MetricBadge and set graphicWidth / graphicBottom so only the graphic, not its label, is shown. */
                function recompute() {
                    hideLabels(badge)
                    var loader = null
                    for (var i = 0; i < badge.children.length; i++)
                        if (isLoader(badge.children[i])) loader = badge.children[i]
                    if (!loader || !loader.item) return
                    var root = loader.item
                    var best = -1
                    var kids = root.children
                    for (var j = 0; j < kids.length; j++) {
                        var c = kids[j]
                        if (isText(c) || c.width <= 0 || c.height <= 0) continue
                        // skip decorative glows that stick out to the left of the graphic
                        if (c.x < -0.5) continue
                        var right = c.x + c.width + root.x + loader.x
                        if (best < 0 || c.x < bestX) { best = right; bestX = c.x }
                    }
                    if (best > 0) graphicWidth = Math.ceil(best + 1)
                    // bottom of the graphic children (used by analog dial)
                    var bottom = -1
                    for (var k = 0; k < kids.length; k++) {
                        var g = kids[k]
                        if (isText(g) || g.width <= 0 || g.height <= 0 || g.x < -0.5) continue
                        bottom = Math.max(bottom, g.y + g.height + root.y + loader.y)
                    }
                    if (bottom > 0) graphicBottom = bottom
                }
                property real bestX: 0
                // analog dial: the dial sits above its "CPU 100" label, which is wider than the dial,
                // so clip vertically below the dial instead of horizontally
                property real graphicBottom: 40
                readonly property bool analog: card.st === "analog_dial"
                Item {
                    id: analogClip
                    visible: indicator.analog
                    clip: false
                    anchors.left: parent.left
                    anchors.top: parent.top
                    width: parent.width
                    height: Math.min(parent.height, indicator.graphicBottom + 2)
                }
                Timer { id: recomputeTimer; interval: 0; onTriggered: indicator.recompute() }
                onRevisionChanged: recomputeTimer.restart()
                Component.onCompleted: recomputeTimer.restart()

                MetricBadge {
                    id: badge
                    style: card.st === "analog_dial" || card.st === "spark_live" || card.st === "liquid_bars" || card.st === "dynamic_island" ? card.st : "glass_pill"
                    kind: card.kind
                    value: card.value
                    history: card.history
                    baseColor: card.st === "glass_pill" ? card.baseColor : Themes.color(card.st, card.kind)
                    loadShift: card.st === "glass_pill"
                    animateIcons: card.animateIcons
                    h: 40
                    width: implicitWidth
                    height: 40
                    parent: indicator.analog ? analogClip : indicator
                    x: 0
                    y: 0
                    onImplicitWidthChanged: indicator.revision++
                    onStyleChanged: indicator.revision++
                }
            }
            // brutalist / retro / minimal big tag
            Rectangle {
                visible: card.st === "brutalist_bold"
                Layout.preferredWidth: 44; Layout.preferredHeight: 44
                color: "#ffffff"; border.width: 3; border.color: "#000000"
                Text { renderType: Text.NativeRendering; anchors.centerIn: parent; text: card.kind === "swap" ? "SW" : card.kind.toUpperCase().substring(0, 3); color: "#000"; font.weight: Font.Black; font.pixelSize: 13 }
            }
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Text { renderType: Text.NativeRendering;
                    text: card.st === "retro_terminal" ? "> " + card.title : card.title
                    color: card.st === "retro_terminal" ? "#33ff66" : (card.st === "cyber_neon" ? card.baseColor : (card.dark ? "#a7adbb" : "#111111"))
                    font.pixelSize: 11
                    font.weight: card.st === "brutalist_bold" || card.st === "dynamic_island" ? Font.Black : Font.Medium
                    font.letterSpacing: card.st === "minimal_mono" ? 1.6 : 0.6
                    font.family: card.mono ? "DejaVu Sans Mono" : Qt.application.font.family
                }
                Text { renderType: Text.NativeRendering;
                    text: Math.round(card.value) + "%"
                    color: card.st === "retro_terminal" ? (card.kind === "gpu" ? "#ffb000" : "#33ff66") : card.fg
                    font.pixelSize: card.st === "brutalist_bold" ? 28 : (card.st === "minimal_mono" ? 30 : 22)
                    font.weight: card.st === "brutalist_bold" || card.st === "dynamic_island" ? Font.Black : (card.st === "minimal_mono" ? Font.Light : Font.DemiBold)
                    font.family: card.mono ? "DejaVu Sans Mono" : Qt.application.font.family
                    font.features: ({ "tnum": 1 })
                }
            }
        }
        Text { renderType: Text.NativeRendering;
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: card.primary
            color: card.st === "retro_terminal" ? "#7CFFA0" : card.fg2
            font.pixelSize: 11
            font.family: card.mono ? "DejaVu Sans Mono" : Qt.application.font.family
            elide: Text.ElideRight
            font.features: ({ "tnum": 1 })
        }
        Text { renderType: Text.NativeRendering;
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: card.secondary
            color: card.st === "retro_terminal" ? "#3fbf5f" : card.fg3
            font.pixelSize: 10
            font.family: card.mono ? "DejaVu Sans Mono" : Qt.application.font.family
            elide: Text.ElideRight
            visible: text.length > 0
            font.features: ({ "tnum": 1 })
        }
        Sparkline {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 34
            values: card.history
            lineColor: card.st === "brutalist_bold" ? "#000000" : (card.st === "retro_terminal" ? (card.kind === "gpu" ? "#ffb000" : "#33ff66") : card.baseColor)
        }
    }
}
