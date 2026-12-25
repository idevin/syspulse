import QtQuick

// MetricBadge.qml - one metric indicator (icon / ring / bar / dial plus percentage)
// for a single metric (cpu, ram, gpu or swap). Rendering depends on "style", one of
// the 12 SysPulse styles; each style is a separate component loaded on demand.
// One metric indicator. Rendering depends on "style" (one of the 12 SysPulse styles).
Item {
    id: m
    // Design style identifier; selects which of the 12 visual variants below is loaded.
    property string style: "glass_pill"
    property string kind: "cpu"          // cpu | ram | gpu | swap
    // Current metric value in percent (0..100).
    property real value: 0
    // Accent colour of this metric in the current style.
    property color baseColor: "#38bdf8"
    // Recent values of this metric, drawn by the sparkline style.
    property var history: []
    property real h: 30                  // available height
    property bool loadShift: true        // shift hue toward amber/red with load (glass/liquid)
    // User setting "animateIcons": when false, the hardware icons are drawn static (no animation clock runs).
    property bool animateIcons: true

    // Animated value that smoothly follows "value".
    property real shown: 0
    Behavior on shown { NumberAnimation { duration: 750; easing.type: Easing.OutCubic } }
    onValueChanged: shown = Math.max(0, Math.min(100, value))
    Component.onCompleted: shown = Math.max(0, Math.min(100, value))

    /** Linearly interpolate between two colours a and b by factor t (0..1). */
    function mix(a, b, t) {
        a = Qt.color(a); b = Qt.color(b); t = Math.max(0, Math.min(1, t))
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
    }
    /** Return colour c with alpha a (0..1). */
    function alpha(c, a) { c = Qt.color(c); return Qt.rgba(c.r, c.g, c.b, a) }
    // Effective accent colour: baseColor, shifted toward amber/red with load when loadShift is enabled.
    property color accent: {
        if (!loadShift) return baseColor
        var v = shown
        if (v < 50) return baseColor
        if (v < 80) return mix(baseColor, "#fbbf24", (v - 50) / 30)
        return mix("#fbbf24", "#fb7185", (v - 80) / 20)
    }
    Behavior on accent { ColorAnimation { duration: 600; easing.type: Easing.OutCubic } }
    // True when the load is high (80 % or more).
    readonly property bool hot: value >= 80
    // Display strings: rounded percentage, upper-case metric tag and the monospace font family.
    readonly property string pct: Math.round(shown) + "%"
    readonly property string tag: kind.toUpperCase()
    readonly property string mono: "DejaVu Sans Mono"

    implicitWidth: content.item ? content.item.implicitWidth : 40
    implicitHeight: h

    Loader {
        id: content
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        sourceComponent: {
            switch (m.style) {
            case "cyber_neon": return cyberC
            case "liquid_bars": return liquidC
            case "minimal_mono": return minimalC
            case "retro_terminal": return retroComp
            case "dynamic_island": return islandC
            case "brutalist_bold": return brutalC
            case "aurora_glow": return auroraC
            case "analog_dial": return analogC
            case "spark_live": return sparkC
            case "clean_rings": return ringsC
            case "pure_icons": return pureC
            default: return glassC
            }
        }
    }

    // shared breathing glow helper used by several styles
    component HotGlow: Rectangle {
        property bool active: false
        opacity: 0
        visible: opacity > 0.01
        SequentialAnimation on opacity {
            running: active
            loops: Animation.Infinite
            NumberAnimation { from: 0.10; to: 0.40; duration: 850; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.40; to: 0.10; duration: 850; easing.type: Easing.InOutSine }
        }
    }

    // Shared crisp vector hardware icon (CPU chip / RAM stick / GPU fan / swap arrows),
    // reused by every style that draws an icon: Glass Pill (panel + popup cards),
    // Clean Rings and Pure Icons. Set "kind", "tint", "load" and "animated".
    //
    // Real-time, load-driven animation:
    //   cpu  - core "heartbeat": the core and its halo pulse, and a brightness wave
    //          runs around the pins; the beat speeds up and gets stronger with load.
    //   ram  - a bright scan band travels across the three memory chips, left to right;
    //          faster and brighter as memory usage climbs.
    //   gpu  - the fan rotor spins; its speed (RPM) grows with GPU load and it stops
    //          completely while the GPU is idle / sleeping (load < 1 %).
    //   swap - two transfer arrows shuttle in opposite directions between the layers;
    //          still at 0 % swap, faster with a longer travel as swap usage rises.
    // The clock is a single 30 fps Timer that only runs while the icon is shown,
    // animation is enabled and the metric is above idle, so a static icon costs nothing.
    // Every moving part stays inside the fixed icon box and only opacity / rotation /
    // translation change, so the icon size (and the panel width) never changes.
    component HwIcon: Item {
        id: icon
        property string kind: "cpu"
        property color tint: "#38bdf8"
        property real load: 0
        // User setting "animateIcons": false keeps the icon crisp and completely static.
        property bool animated: true

        width: parent.width * 0.46; height: width

        // Load clamped to 0..1.
        readonly property real lv: Math.max(0, Math.min(1, load / 100))
        // Animation runs only when enabled, visible and the metric is active
        // (the GPU fan rests below 1 % load, i.e. idle or runtime-suspended GPU).
        readonly property bool motionOn: animated && visible && (kind === "gpu" ? load >= 1 : load > 0)

        // Seconds of animation time (advanced only while motionOn) and GPU rotor angle (degrees).
        property real animTime: 0
        property real rotorAngle: 0

        // CPU: beats per second, ~0.55 Hz at idle .. ~2.6 Hz at full load.
        readonly property real cpuHz: 0.55 + 2.05 * lv
        // CPU heartbeat envelope 0..1 (sharp rise, softer fall).
        readonly property real beat: {
            if (!motionOn) return 0.6
            var p = (animTime * cpuHz) % 1
            return p < 0.35 ? Math.sin(p / 0.35 * Math.PI / 2) : 0.5 + 0.5 * Math.cos((p - 0.35) / 0.65 * Math.PI)
        }
        // RAM: scan cycles per second, ~0.35 Hz .. ~1.8 Hz.
        readonly property real ramHz: 0.35 + 1.45 * lv
        // RAM scan position 0..1 across the chips.
        readonly property real scan: motionOn ? (animTime * ramHz) % 1 : -1
        // SWAP: shuttle cycles per second, ~0.3 Hz .. ~1.6 Hz.
        readonly property real swapHz: 0.3 + 1.3 * lv
        // SWAP shuttle phase -1..1 (eased back-and-forth).
        readonly property real shuttle: motionOn ? Math.sin(animTime * swapHz * 2 * Math.PI) : 0
        // GPU: rotor speed in degrees per second, ~45 deg/s just above idle .. ~720 deg/s (2 rev/s) at 100 %.
        readonly property real rotorSpeed: 45 + 675 * lv

        // 30 fps timer instead of a per-frame animation: halves the repaint rate on
        // 60 Hz panels while the motion stays smooth, keeping plasmashell CPU low.
        // The clock only runs while motionOn (enabled, visible, metric active).
        Timer {
            id: iconClock
            interval: 33
            repeat: true
            running: icon.motionOn
            property double last: 0
            onRunningChanged: last = Date.now()
            onTriggered: {
                var now = Date.now()
                var dt = (now - last) / 1000
                last = now
                // guard against stalls / clock jumps
                if (!(dt > 0) || dt > 0.2) dt = 0.033
                icon.animTime += dt
                if (icon.kind === "gpu")
                    icon.rotorAngle = (icon.rotorAngle + dt * icon.rotorSpeed) % 360
            }
        }
        // When animation is switched off, return to the neutral static pose.
        onAnimatedChanged: if (!animated) { animTime = 0; rotorAngle = 0 }

        /** Brightness wave 0..1 for pin group i (0..2) of the CPU chip. */
        function pinWave(i) {
            if (!motionOn) return 0.75
            var p = (animTime * cpuHz - i * 0.18) % 1
            if (p < 0) p += 1
            return 0.45 + 0.55 * Math.max(0, 1 - p * 2.2)
        }
        /** Highlight 0..1 of RAM chip i (0..2) under the moving scan band. */
        function chipScan(i) {
            if (scan < 0) return 0
            var c = (i + 0.5) / 3
            var d = Math.abs(scan - c)
            return Math.max(0, 1 - d / 0.34)
        }

        // ── CPU chip: outline, beating core with halo, 3 pins per side ──
        Item {
            anchors.fill: parent; visible: icon.kind === "cpu"
            Rectangle { anchors.fill: parent; anchors.margins: parent.width * 0.2; radius: 2; color: "transparent"; border.width: 1.4; border.color: icon.tint }
            // soft halo behind the core, breathing with the heartbeat (stays inside the chip outline)
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.4; height: width; radius: width / 2
                color: icon.tint
                opacity: icon.motionOn ? (0.08 + 0.30 * icon.beat * (0.4 + 0.6 * icon.lv)) : 0.10
            }
            // core: opacity and a slight size pulse follow the heartbeat
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.26; height: width; radius: 1; color: icon.tint
                opacity: icon.motionOn ? (0.45 + 0.55 * icon.beat) : 1.0
                scale: icon.motionOn ? (0.86 + 0.14 * icon.beat + 0.06 * icon.lv * icon.beat) : 1.0
            }
            Repeater {
                model: 3
                Item {
                    anchors.fill: parent
                    required property int index
                    readonly property real pw: icon.pinWave(index)
                    Rectangle { width: 1.3; height: parent.height * 0.17; color: icon.tint; opacity: pw; x: parent.width * (0.3 + index * 0.2) - 0.65; y: 0 }
                    Rectangle { width: 1.3; height: parent.height * 0.17; color: icon.tint; opacity: pw; x: parent.width * (0.3 + index * 0.2) - 0.65; y: parent.height * 0.83 }
                    Rectangle { height: 1.3; width: parent.width * 0.17; color: icon.tint; opacity: pw; y: parent.height * (0.3 + index * 0.2) - 0.65; x: 0 }
                    Rectangle { height: 1.3; width: parent.width * 0.17; color: icon.tint; opacity: pw; y: parent.height * (0.3 + index * 0.2) - 0.65; x: parent.width * 0.83 }
                }
            }
        }

        // ── RAM stick: outline, three memory chips lit by a moving scan band, bottom contacts ──
        Item {
            anchors.fill: parent; visible: icon.kind === "ram"
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: parent.height * 0.62; radius: 1.5; color: "transparent"; border.width: 1.4; border.color: icon.tint }
            Row {
                anchors.centerIn: parent; spacing: parent.width * 0.08
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: icon.width * 0.2; height: icon.height * 0.32; radius: 0.8; color: icon.tint
                        // base fill level shows how much memory is used (chips fill left to right)
                        readonly property real fill: Math.max(0, Math.min(1, icon.load / 100 * 3 - index))
                        // scan highlight: stronger at higher load
                        readonly property real glow: icon.chipScan(index) * (0.35 + 0.65 * icon.lv)
                        opacity: Math.min(1, 0.30 + 0.55 * fill + 0.45 * glow)
                        Behavior on opacity { enabled: !icon.motionOn; NumberAnimation { duration: 500 } }
                    }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.81; spacing: 1.5
                Repeater { model: 5; Rectangle { width: 1.2; height: icon.height * 0.14; color: icon.tint; opacity: 0.8 } }
            }
        }

        // ── GPU fan: static outer ring, rotor with three blades spinning by load, static hub ──
        Item {
            id: fan
            anchors.fill: parent; visible: icon.kind === "gpu"
            Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: 1.3; border.color: icon.tint; opacity: 0.9 }
            Item {
                id: rotorItem
                anchors.fill: parent
                transform: Rotation { origin.x: rotorItem.width / 2; origin.y: rotorItem.height / 2; angle: icon.rotorAngle }
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: fan.width * 0.2; height: fan.height * 0.36; radius: width / 2; color: icon.tint
                        x: fan.width / 2 - width / 2; y: fan.height * 0.08
                        transform: Rotation { origin.x: width / 2; origin.y: fan.height / 2 - fan.height * 0.08; angle: index * 120 }
                    }
                }
            }
            Rectangle { anchors.centerIn: parent; width: fan.width * 0.22; height: width; radius: width / 2; color: "#1b1d24"; border.width: 1.2; border.color: icon.tint }
        }

        // ── SWAP: two memory layers with two transfer arrows moving in opposite directions ──
        Item {
            id: swapIcon
            anchors.fill: parent; visible: icon.kind === "swap"
            // travel amplitude grows with swap usage (fraction of icon width)
            readonly property real amp: icon.width * (0.04 + 0.10 * icon.lv)
            readonly property real ah: Math.max(1.2, icon.height * 0.075)   // arrow stroke
            readonly property real head: icon.width * 0.17                  // arrow head size

            // upper layer (outlined) and lower layer (filled by swap usage)
            Rectangle { x: 0; y: parent.height * 0.02; width: parent.width * 0.62; height: parent.height * 0.22; radius: 1.5; color: "transparent"; border.width: 1.2; border.color: icon.tint; opacity: 0.9 }
            Rectangle {
                x: parent.width * 0.38; y: parent.height * 0.76; width: parent.width * 0.62; height: parent.height * 0.22
                radius: 1.5; color: icon.tint; opacity: 0.25 + 0.6 * icon.lv
                Behavior on opacity { NumberAnimation { duration: 500 } }
                border.width: 1.2; border.color: icon.tint
            }

            // upper arrow pointing right (RAM -> swap), moves right on the forward stroke
            Item {
                x: icon.shuttle * swapIcon.amp
                y: parent.height * 0.30
                width: parent.width; height: parent.height * 0.18
                Rectangle { x: parent.width * 0.06; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.80; height: swapIcon.ah; radius: height / 2; color: icon.tint }
                Rectangle { width: swapIcon.head; height: swapIcon.ah; radius: height / 2; color: icon.tint; x: parent.width * 0.86 - width * 0.75; y: parent.height / 2 - height * 0.85; rotation: 45; transformOrigin: Item.Right }
                Rectangle { width: swapIcon.head; height: swapIcon.ah; radius: height / 2; color: icon.tint; x: parent.width * 0.86 - width * 0.75; y: parent.height / 2 - height * 0.15; rotation: -45; transformOrigin: Item.Right }
            }
            // lower arrow pointing left (swap -> RAM), moves opposite to the upper arrow
            Item {
                x: -icon.shuttle * swapIcon.amp
                y: parent.height * 0.52
                width: parent.width; height: parent.height * 0.18
                opacity: 0.85
                Rectangle { x: parent.width * 0.14; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.80; height: swapIcon.ah; radius: height / 2; color: icon.tint }
                Rectangle { width: swapIcon.head; height: swapIcon.ah; radius: height / 2; color: icon.tint; x: parent.width * 0.14 - width * 0.25; y: parent.height / 2 - height * 0.85; rotation: -45; transformOrigin: Item.Left }
                Rectangle { width: swapIcon.head; height: swapIcon.ah; radius: height / 2; color: icon.tint; x: parent.width * 0.14 - width * 0.25; y: parent.height / 2 - height * 0.15; rotation: 45; transformOrigin: Item.Left }
            }
        }
    }

    // ───────────────────────── 1. GLASS PILL: ring + vector icon + % ─────────────────────────
    Component {
        id: glassC
        Item {
            id: g
            readonly property real rs: Math.max(18, Math.min(28, m.h - 6))
            implicitWidth: rs + 5 + gl.width
            implicitHeight: rs
            HotGlow {
                active: m.hot
                anchors.centerIn: rb
                width: g.rs + 8; height: width; radius: width / 2
                color: m.accent
            }
            Item {
                id: rb
                width: g.rs; height: g.rs
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    property real v: m.shown
                    property color c: m.accent
                    onVChanged: requestPaint()
                    onCChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        var lw = Math.max(2.2, width * 0.085)
                        var r = width / 2 - lw / 2 - 0.5
                        ctx.lineWidth = lw; ctx.lineCap = "round"
                        ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, Math.PI * 2)
                        ctx.strokeStyle = "rgba(255,255,255,0.13)"; ctx.stroke()
                        if (v > 0.3) {
                            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * v / 100)
                            ctx.strokeStyle = c; ctx.stroke()
                        }
                    }
                }
                HwIcon {
                    anchors.centerIn: parent
                    width: parent.width * 0.46; height: width
                    kind: m.kind; tint: m.accent; load: m.shown
                    animated: m.animateIcons
                }
            }
            Text { renderType: Text.NativeRendering;
                id: gl
                anchors.left: rb.right; anchors.leftMargin: 5; anchors.verticalCenter: parent.verticalCenter
                text: m.pct
                color: m.shown >= 50 ? m.accent : "#e8eaf0"
                Behavior on color { ColorAnimation { duration: 600 } }
                font.pixelSize: (Math.max(10, Math.round(g.rs * 0.4))) | 0
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
                // reserve room for "100%" so 9% -> 12% -> 100% never resizes the panel
                TextMetrics { id: glTm; font: gl.font; text: "100%" }
                width: Math.ceil(glTm.advanceWidth) + 2
                horizontalAlignment: Text.AlignLeft
            }
        }
    }

    // ───────────────────────── 2. CYBER NEON: tag + segmented glowing bar + % ─────────────────────────
    Component {
        id: cyberC
        Row {
            spacing: 4
            property real bh: Math.max(16, Math.min(26, m.h - 8))
            Text { renderType: Text.NativeRendering;
                text: m.tag; color: m.baseColor
                font.family: m.mono; font.pixelSize: (Math.max(8, Math.round(parent.bh * 0.42))) | 0; font.bold: true; font.letterSpacing: 0.5
                anchors.verticalCenter: parent.verticalCenter
                style: Text.Outline; styleColor: m.alpha(m.baseColor, 0.35)
            }
            Item {
                width: Math.round(parent.bh * 1.25); height: parent.bh
                anchors.verticalCenter: parent.verticalCenter
                Canvas {
                    anchors.fill: parent
                    property real v: m.shown
                    onVChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        var n = 6, gap = 1.5
                        var sw = (width - gap * (n - 1)) / n
                        var lit = v / 100 * n
                        for (var i = 0; i < n; i++) {
                            var x = i * (sw + gap)
                            var skew = height * 0.25
                            ctx.beginPath()
                            ctx.moveTo(x + skew, 0); ctx.lineTo(x + sw + skew * 0.2, 0)
                            ctx.lineTo(x + sw - skew * 0.0, height); ctx.lineTo(x, height)
                            ctx.closePath()
                            var f = Math.max(0, Math.min(1, lit - i))
                            if (f > 0) {
                                ctx.shadowColor = m.baseColor; ctx.shadowBlur = 6
                                ctx.fillStyle = m.alpha(m.baseColor, 0.35 + 0.65 * f)
                            } else {
                                ctx.shadowBlur = 0
                                ctx.fillStyle = "rgba(255,255,255,0.08)"
                            }
                            ctx.fill()
                        }
                    }
                }
            }
            Text { renderType: Text.NativeRendering;
                text: m.pct; color: m.hot ? "#ff3b3b" : m.baseColor
                Behavior on color { ColorAnimation { duration: 400 } }
                font.family: m.mono; font.pixelSize: (Math.max(9, Math.round(parent.bh * 0.5))) | 0; font.bold: true
                font.features: ({ "tnum": 1 })
                anchors.verticalCenter: parent.verticalCenter
                id: cyT
                TextMetrics { id: cyTm; font: cyT.font; text: "100%" }
                width: Math.ceil(cyTm.advanceWidth) + 2
            }
        }
    }

    // ───────────────────────── 3. LIQUID BARS: vertical capsule filled from bottom ─────────────────────────
    Component {
        id: liquidC
        Row {
            spacing: 4
            property real bh: Math.max(20, Math.min(32, m.h - 4))
            Item {
                width: Math.round(parent.bh * 0.42); height: parent.bh
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    color: Qt.rgba(1, 1, 1, 0.07)
                    border.width: 1; border.color: m.alpha(m.accent, 0.55)
                    clip: true
                    Item {
                        id: fillArea
                        anchors.fill: parent; anchors.margins: 1.5
                        clip: true
                        Rectangle {
                            id: liquid
                            width: parent.width
                            height: parent.height * m.shown / 100
                            anchors.bottom: parent.bottom
                            radius: width / 2
                            gradient: Gradient {
                                GradientStop { position: 0; color: m.mix(m.accent, "#ffffff", 0.35) }
                                GradientStop { position: 1; color: m.accent }
                            }
                            // wave meniscus
                            Rectangle {
                                width: parent.width * 1.6; height: width; radius: width / 2
                                x: -parent.width * 0.3 + Math.sin(wavePhase) * parent.width * 0.25
                                y: -width * 0.86
                                color: m.mix(m.accent, "#ffffff", 0.25)
                                opacity: 0.9
                                visible: m.shown > 2 && m.shown < 99
                                property real wavePhase: 0
                                NumberAnimation on wavePhase { running: true; loops: Animation.Infinite; from: 0; to: 2 * Math.PI; duration: 2200 }
                            }
                        }
                    }
                }
                HotGlow { active: m.hot; anchors.fill: parent; anchors.margins: -3; radius: width / 2; color: m.accent }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: -1
                Text { renderType: Text.NativeRendering; text: m.tag; color: m.alpha(m.accent, 0.95); font.pixelSize: (Math.max(7, Math.round(liquidC.bh * 0.27))) | 0; font.weight: Font.DemiBold; font.letterSpacing: 0.8 }
                Text { renderType: Text.NativeRendering;
                    text: m.pct; color: "#f1f5f9"; font.pixelSize: (Math.max(9, Math.round(liquidC.bh * 0.4))) | 0; font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                    id: lqT
                    TextMetrics { id: lqTm; font: lqT.font; text: "100%" }
                    width: Math.ceil(lqTm.advanceWidth) + 2
                }
            }
        }
    }

    // ───────────────────────── 4. MINIMAL MONO: typography + hairline ─────────────────────────
    Component {
        id: minimalC
        Column {
            spacing: 2
            property real bh: Math.max(18, Math.min(30, m.h - 6))
            Row {
                spacing: 4
                anchors.horizontalCenter: parent.horizontalCenter
                Text { renderType: Text.NativeRendering; text: m.tag; color: "#9ca3af"; font.pixelSize: (Math.max(8, Math.round(minimalC.bh * 0.36))) | 0; font.weight: Font.Light; font.letterSpacing: 1.2; anchors.baseline: mv.baseline }
                Text { renderType: Text.NativeRendering;
                    id: mv
                    text: Math.round(m.shown); color: "#f3f4f6"
                    font.pixelSize: (Math.max(11, Math.round(minimalC.bh * 0.56))) | 0; font.weight: Font.Light
                    font.features: ({ "tnum": 1 })
                    // reserve room for "100" (the % sign is a separate Text)
                    TextMetrics { id: mvTm; font: mv.font; text: "100" }
                    width: Math.ceil(mvTm.advanceWidth) + 2
                    horizontalAlignment: Text.AlignRight
                }
                Text { renderType: Text.NativeRendering; text: "%"; color: "#6b7280"; font.pixelSize: (Math.max(8, Math.round(minimalC.bh * 0.34))) | 0; font.weight: Font.Light; anchors.baseline: mv.baseline }
                Item {
                    width: 4; height: 4
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.fill: parent; radius: 2
                        color: m.value >= 90 ? "#ef4444" : "#f59e0b"
                        opacity: m.value >= 75 ? 1 : 0
                        SequentialAnimation on opacity { running: m.value >= 75; loops: Animation.Infinite; NumberAnimation { from: 1; to: 0.3; duration: 700 } NumberAnimation { from: 0.3; to: 1; duration: 700 } }
                        onOpacityChanged: if (!(m.value >= 75) && opacity !== 0) opacity = 0
                    }
                }
            }
            Item {
                width: Math.max(44, parent.children[0].implicitWidth + 4); height: 1
                anchors.horizontalCenter: parent.horizontalCenter
                Rectangle { anchors.fill: parent; color: Qt.rgba(1, 1, 1, 0.14) }
                Rectangle { height: 1; width: parent.width * m.shown / 100; color: m.value >= 75 ? (m.value >= 90 ? "#ef4444" : "#f59e0b") : "#e5e7eb" }
            }
        }
    }

    // ───────────────────────── 5. RETRO TERMINAL: block bars ─────────────────────────
    Component {
        id: retroComp
        Row {
            id: retroC
            spacing: 0
            property real fs: Math.max(9, Math.min(12, Math.round(m.h * 0.3)))
            property color phos: m.kind === "gpu" ? "#ffb000" : "#33ff66"
            Text { renderType: Text.NativeRendering; text: m.tag + "["; color: parent.phos; font.family: m.mono; font.pixelSize: (parent.fs) | 0; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
            Text { renderType: Text.NativeRendering;
                font.family: m.mono; font.pixelSize: (retroC.fs) | 0; font.bold: true
                textFormat: Text.RichText
                anchors.verticalCenter: parent.verticalCenter
                property int blocks: 5
                property int lit: Math.round(m.shown / 100 * blocks)
                TextMetrics { id: rbFull; font.family: m.mono; font.pixelSize: (retroC.fs) | 0; font.bold: true; text: "█████" }
                TextMetrics { id: rbEmpty; font.family: m.mono; font.pixelSize: (retroC.fs) | 0; font.bold: true; text: "░░░░░" }
                width: Math.ceil(Math.max(rbFull.advanceWidth, rbEmpty.advanceWidth)) + 1
                text: "<font color='" + retroC.phos + "'>" + "█".repeat(lit) + "</font><font color='" + Qt.darker(retroC.phos, 2.6) + "'>" + "░".repeat(blocks - lit) + "</font>"
            }
            Text { renderType: Text.NativeRendering;
                text: "] " + (Math.round(m.shown) < 10 ? "  " : (Math.round(m.shown) < 100 ? " " : "")) + Math.round(m.shown) + "%"
                color: m.hot ? "#ff5555" : retroC.phos
                font.family: m.mono; font.pixelSize: (retroC.fs) | 0; font.bold: true
                anchors.verticalCenter: parent.verticalCenter
                id: rtT
                TextMetrics { id: rtTm; font: rtT.font; text: "] 100%" }
                width: Math.ceil(rtTm.advanceWidth) + 1
            }
        }
    }

    // ───────────────────────── 6. DYNAMIC ISLAND: thick activity ring with % inside ─────────────────────────
    Component {
        id: islandC
        Row {
            spacing: 5
            property real rs: Math.max(20, Math.min(32, m.h - 4))
            Canvas {
                width: parent.rs; height: parent.rs
                anchors.verticalCenter: parent.verticalCenter
                antialiasing: true
                property real v: m.shown
                onVChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var lw = width * 0.17
                    var r = width / 2 - lw / 2
                    ctx.lineWidth = lw; ctx.lineCap = "round"
                    ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, Math.PI * 2)
                    ctx.strokeStyle = m.alpha(m.baseColor, 0.22); ctx.stroke()
                    if (v > 0.5) {
                        ctx.beginPath(); ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(v, 100) / 100)
                        ctx.strokeStyle = m.baseColor; ctx.stroke()
                    }
                }
                Text { renderType: Text.NativeRendering;
                    anchors.centerIn: parent
                    text: Math.round(m.shown)
                    color: "#ffffff"; font.pixelSize: (Math.max(7, Math.round(parent.width * 0.3))) | 0; font.weight: Font.Black
                    font.features: ({ "tnum": 1 })
                }
            }
            Text { renderType: Text.NativeRendering;
                text: m.tag; color: m.baseColor
                font.pixelSize: (Math.max(9, Math.round(parent.rs * 0.36))) | 0; font.weight: Font.Black; font.letterSpacing: 0.4
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // ───────────────────────── 7. NEO-BRUTALIST: flat badge block + big number ─────────────────────────
    Component {
        id: brutalC
        Row {
            spacing: 5
            property real bh: Math.max(18, Math.min(28, m.h - 10))
            Rectangle {
                height: parent.bh
                width: tagT.implicitWidth + 8
                color: m.baseColor
                border.width: 2; border.color: "#000000"
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { x: 2; y: 2; width: parent.width; height: parent.height; color: "#000000"; z: -1 }
                Text { renderType: Text.NativeRendering; id: tagT; anchors.centerIn: parent; text: m.tag; color: "#000000"; font.pixelSize: (Math.max(8, Math.round(brutalC.bh * 0.46))) | 0; font.weight: Font.Black }
            }
            Text { renderType: Text.NativeRendering;
                text: Math.round(m.shown) + "%"; color: m.hot ? "#d00000" : "#000000"
                font.pixelSize: (Math.max(11, Math.round(brutalC.bh * 0.68))) | 0; font.weight: Font.Black
                font.features: ({ "tnum": 1 })
                anchors.verticalCenter: parent.verticalCenter
                id: brT
                TextMetrics { id: brTm; font: brT.font; text: "100%" }
                width: Math.ceil(brTm.advanceWidth) + 2
            }
        }
    }

    // ───────────────────────── 8. AURORA: gradient ring with soft halo ─────────────────────────
    Component {
        id: auroraC
        Row {
            spacing: 5
            property real rs: Math.max(18, Math.min(28, m.h - 6))
            Item {
                width: parent.rs; height: parent.rs
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.95; height: width; radius: width / 2
                    color: m.baseColor
                    opacity: 0.22
                    SequentialAnimation on opacity {
                        running: true; loops: Animation.Infinite
                        NumberAnimation { from: 0.14; to: 0.34; duration: 1800; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 0.34; to: 0.14; duration: 1800; easing.type: Easing.InOutSine }
                    }
                }
                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    property real v: m.shown
                    onVChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        var lw = Math.max(3, width * 0.14)
                        var r = width / 2 - lw / 2 - 0.5
                        ctx.lineWidth = lw; ctx.lineCap = "round"
                        ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, Math.PI * 2)
                        ctx.strokeStyle = "rgba(255,255,255,0.10)"; ctx.stroke()
                        var grad = ctx.createLinearGradient(0, 0, width, height)
                        grad.addColorStop(0, m.baseColor)
                        grad.addColorStop(0.5, m.mix(m.baseColor, "#f0abfc", 0.55))
                        grad.addColorStop(1, m.mix(m.baseColor, "#a5f3fc", 0.5))
                        if (v > 0.3) {
                            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * v / 100)
                            ctx.strokeStyle = grad; ctx.stroke()
                        }
                    }
                    Text { renderType: Text.NativeRendering;
                        anchors.centerIn: parent
                        text: m.kind === "swap" ? "S" : m.tag.charAt(0)
                        color: m.mix(m.baseColor, "#ffffff", 0.4)
                        font.pixelSize: (Math.max(7, Math.round(parent.width * 0.34))) | 0; font.weight: Font.DemiBold
                    }
                }
            }
            Text { renderType: Text.NativeRendering;
                text: m.pct; color: m.mix(m.baseColor, "#ffffff", 0.25)
                font.pixelSize: (Math.max(10, Math.round(auroraC.rs * 0.42))) | 0; font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
                anchors.verticalCenter: parent.verticalCenter
                id: auT
                TextMetrics { id: auTm; font: auT.font; text: "100%" }
                width: Math.ceil(auTm.advanceWidth) + 2
            }
        }
    }

    // ───────────────────────── 9. ANALOG DIAL: 240° gauge with needle ─────────────────────────
    Component {
        id: analogC
        Column {
            spacing: -2
            property real ds: Math.max(22, Math.min(32, m.h - 9))
            Canvas {
                width: parent.ds; height: parent.ds
                anchors.horizontalCenter: parent.horizontalCenter
                antialiasing: true
                property real v: m.shown
                onVChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var cx = width / 2, cy = height / 2 + height * 0.08
                    var r = width / 2 - 1.5
                    var a0 = Math.PI * 0.75, sweep = Math.PI * 1.5
                    // face
                    ctx.beginPath(); ctx.arc(width / 2, height / 2, width / 2 - 0.5, 0, Math.PI * 2)
                    ctx.fillStyle = "#1c1f26"; ctx.fill()
                    ctx.lineWidth = 1; ctx.strokeStyle = "#4b5563"; ctx.stroke()
                    // arc track
                    ctx.lineWidth = 2
                    ctx.beginPath(); ctx.arc(cx, cy, r - 2, a0, a0 + sweep); ctx.strokeStyle = "#374151"; ctx.stroke()
                    ctx.beginPath(); ctx.arc(cx, cy, r - 2, a0, a0 + sweep * v / 100); ctx.strokeStyle = v >= 80 ? "#ef4444" : "#f59e0b"; ctx.stroke()
                    // ticks
                    ctx.lineWidth = 1; ctx.strokeStyle = "#9ca3af"
                    for (var i = 0; i <= 4; i++) {
                        var a = a0 + sweep * i / 4
                        ctx.beginPath()
                        ctx.moveTo(cx + Math.cos(a) * (r - 3.5), cy + Math.sin(a) * (r - 3.5))
                        ctx.lineTo(cx + Math.cos(a) * (r - 6), cy + Math.sin(a) * (r - 6))
                        ctx.stroke()
                    }
                    // red zone
                    ctx.lineWidth = 1.5; ctx.strokeStyle = "#ef4444"
                    ctx.beginPath(); ctx.arc(cx, cy, r - 0.5, a0 + sweep * 0.8, a0 + sweep); ctx.stroke()
                    // needle
                    var na = a0 + sweep * v / 100
                    ctx.lineWidth = 1.4; ctx.strokeStyle = "#f9fafb"; ctx.lineCap = "round"
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(na) * (r - 5), cy + Math.sin(na) * (r - 5)); ctx.stroke()
                    ctx.beginPath(); ctx.arc(cx, cy, 1.8, 0, Math.PI * 2); ctx.fillStyle = "#f59e0b"; ctx.fill()
                }
            }
            Text { renderType: Text.NativeRendering;
                text: m.tag + " " + Math.round(m.shown)
                color: "#d1d5db"; font.pixelSize: (Math.max(7, Math.round(analogC.ds * 0.27))) | 0; font.weight: Font.DemiBold; font.letterSpacing: 0.5
                anchors.horizontalCenter: parent.horizontalCenter
                font.features: ({ "tnum": 1 })
                id: anT
                // widest label is "SWAP 100"
                TextMetrics { id: anTm; font: anT.font; text: "SWAP 100" }
                width: Math.ceil(anTm.advanceWidth) + 2
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    // ───────────────────────── 10. LIVE SPARKLINES: rolling waveform + % ─────────────────────────
    Component {
        id: sparkC
        Row {
            id: sparkRoot
            spacing: 4
            property real bh: Math.max(18, Math.min(28, m.h - 8))
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: -2
                Text { renderType: Text.NativeRendering; text: m.tag; color: m.alpha(m.baseColor, 0.9); font.pixelSize: (Math.max(7, Math.round(sparkRoot.bh * 0.3))) | 0; font.weight: Font.DemiBold; font.letterSpacing: 0.6 }
                Text { renderType: Text.NativeRendering; text: m.pct; color: "#f8fafc"; font.pixelSize: (Math.max(9, Math.round(sparkRoot.bh * 0.46))) | 0; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 })
                id: spT
                TextMetrics { id: spTm; font: spT.font; text: "100%" }
                width: Math.ceil(spTm.advanceWidth) + 2 }
            }
            Canvas {
                width: Math.round(sparkRoot.bh * 1.6); height: sparkRoot.bh
                anchors.verticalCenter: parent.verticalCenter
                antialiasing: true
                property var vals: m.history
                onValsChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var v = vals && vals.length ? vals : [m.value, m.value]
                    if (v.length < 2) v = [v[0], v[0]]
                    var n = v.length, cap = 30
                    var step = width / (cap - 1)
                    var x0 = width - (n - 1) * step
                    ctx.strokeStyle = "rgba(255,255,255,0.08)"; ctx.lineWidth = 1
                    ctx.beginPath(); ctx.moveTo(0, height - 0.5); ctx.lineTo(width, height - 0.5); ctx.stroke()
                    function yOf(val) { return height - 2 - (Math.max(0, Math.min(100, val)) / 100) * (height - 4) }
                    var c = Qt.color(m.baseColor)
                    var grad = ctx.createLinearGradient(0, 0, 0, height)
                    grad.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.45)); grad.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0.02))
                    ctx.beginPath(); ctx.moveTo(x0, height)
                    for (var i = 0; i < n; i++) ctx.lineTo(x0 + i * step, yOf(v[i]))
                    ctx.lineTo(x0 + (n - 1) * step, height); ctx.closePath()
                    ctx.fillStyle = grad; ctx.fill()
                    ctx.beginPath()
                    for (var j = 0; j < n; j++) { var x = x0 + j * step, y = yOf(v[j]); if (j === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y) }
                    ctx.strokeStyle = m.baseColor; ctx.lineWidth = 1.5; ctx.lineJoin = "round"; ctx.stroke()
                    ctx.beginPath(); ctx.arc(x0 + (n - 1) * step - 1, yOf(v[n - 1]), 1.8, 0, Math.PI * 2); ctx.fillStyle = m.baseColor; ctx.fill()
                }
            }
        }
    }

    // ───────────────────────── 11. CLEAN RINGS: frameless ring + icon + left-aligned % ─────────────────────────
    Component {
        id: ringsC
        Row {
            id: cr
            spacing: 4
            readonly property real rs: Math.max(18, Math.min(28, m.h - 6))
            Item {
                width: cr.rs; height: cr.rs
                anchors.verticalCenter: parent.verticalCenter
                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    property real v: m.shown
                    property color c: m.accent
                    onVChanged: requestPaint()
                    onCChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        var lw = Math.max(2.2, width * 0.085)
                        var r = width / 2 - lw / 2 - 0.5
                        ctx.lineWidth = lw; ctx.lineCap = "round"
                        ctx.beginPath(); ctx.arc(width / 2, height / 2, r, 0, Math.PI * 2)
                        ctx.strokeStyle = "rgba(255,255,255,0.16)"; ctx.stroke()
                        if (v > 0.3) {
                            ctx.beginPath(); ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * v / 100)
                            ctx.strokeStyle = c; ctx.stroke()
                        }
                    }
                }
                HwIcon {
                    anchors.centerIn: parent
                    width: parent.width * 0.46; height: width
                    kind: m.kind; tint: m.accent; load: m.shown; animated: m.animateIcons
                }
            }
            Text {
                id: crT
                renderType: Text.NativeRendering
                anchors.verticalCenter: parent.verticalCenter
                text: m.pct
                color: "#e8eaf0"
                font.pixelSize: (Math.max(10, Math.round(cr.rs * 0.42))) | 0
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
                TextMetrics { id: crTm; font: crT.font; text: "100%" }
                width: Math.ceil(crTm.advanceWidth) + 2
                horizontalAlignment: Text.AlignLeft
            }
        }
    }

    // ───────────────────────── 12. PURE ICONS: frameless colored icon + left-aligned bold % ─────────────────────────
    Component {
        id: pureC
        Row {
            id: pi
            spacing: 5
            readonly property real is: Math.max(16, Math.min(24, m.h - 12))
            HwIcon {
                width: pi.is; height: pi.is
                anchors.verticalCenter: parent.verticalCenter
                kind: m.kind; tint: m.accent; load: m.shown; animated: m.animateIcons
            }
            Text {
                id: piT
                renderType: Text.NativeRendering
                anchors.verticalCenter: parent.verticalCenter
                text: m.pct
                color: "#f1f5f9"
                font.pixelSize: (Math.max(10, Math.round(pi.is * 0.56))) | 0
                font.weight: Font.Bold
                font.features: ({ "tnum": 1 })
                TextMetrics { id: piTm; font: piT.font; text: "100%" }
                width: Math.ceil(piTm.advanceWidth) + 2
                horizontalAlignment: Text.AlignLeft
            }
        }
    }
}
