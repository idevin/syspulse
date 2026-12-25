.pragma library

/**
 * @file themes.js
 * Design-style definitions for SysPulse, shared by the panel bar, the popup
 * cards and both settings pages (loaded as a .pragma library).
 *
 * @typedef {Object} Theme
 * @property {{cpu: string, ram: string, gpu: string, swap: string}} colors
 *   Accent colour (CSS hex) of each metric block in this style.
 * @property {boolean} loadShift
 *   When true, MetricBadge shifts the accent hue toward amber/red as the load rises.
 * @property {string} popupBg
 *   Background colour of the detail popup; an empty string keeps the default Plasma background.
 * @property {number} cardRadius  Corner radius of the popup Bento cards, in pixels.
 * @property {number} cardBorder  Border width of the popup Bento cards, in pixels.
 * @property {boolean} mono       Whether the style prefers a monospace font.
 * @property {boolean} upper      Whether the style prefers upper-case labels.
 */

/**
 * Style identifiers in the order they are listed in the Appearance settings gallery.
 * @type {string[]}
 */
var ORDER = ["glass_pill", "cyber_neon", "liquid_bars", "minimal_mono", "retro_terminal",
             "dynamic_island", "brutalist_bold", "aurora_glow", "analog_dial", "spark_live",
             "clean_rings", "pure_icons"];

/**
 * Theme table: style identifier -> Theme object (see the Theme schema above).
 * @type {Object.<string, Theme>}
 */
var T = {
  glass_pill:     { colors: { cpu: "#38bdf8", ram: "#a78bfa", gpu: "#34d399", swap: "#f472b6" }, loadShift: true,
                    popupBg: "", cardRadius: 14, cardBorder: 1, mono: false, upper: false },
  cyber_neon:     { colors: { cpu: "#00f0ff", ram: "#ff2bd6", gpu: "#b6ff3b", swap: "#ffe600" }, loadShift: false,
                    popupBg: "#070914", cardRadius: 0, cardBorder: 1, mono: true, upper: true },
  liquid_bars:    { colors: { cpu: "#22d3ee", ram: "#818cf8", gpu: "#2dd4bf", swap: "#fb923c" }, loadShift: true,
                    popupBg: "#0b1220", cardRadius: 18, cardBorder: 1, mono: false, upper: false },
  minimal_mono:   { colors: { cpu: "#e5e7eb", ram: "#e5e7eb", gpu: "#e5e7eb", swap: "#e5e7eb" }, loadShift: false,
                    popupBg: "", cardRadius: 0, cardBorder: 0, mono: false, upper: true },
  retro_terminal: { colors: { cpu: "#33ff66", ram: "#33ff66", gpu: "#ffb000", swap: "#33ff66" }, loadShift: false,
                    popupBg: "#020a02", cardRadius: 0, cardBorder: 1, mono: true, upper: true },
  dynamic_island: { colors: { cpu: "#0a84ff", ram: "#bf5af2", gpu: "#30d158", swap: "#ff375f" }, loadShift: false,
                    popupBg: "#000000", cardRadius: 26, cardBorder: 0, mono: false, upper: false },
  brutalist_bold: { colors: { cpu: "#ffe600", ram: "#ff5c8a", gpu: "#7cf03d", swap: "#5cc8ff" }, loadShift: false,
                    popupBg: "#f4f1e8", cardRadius: 0, cardBorder: 3, mono: false, upper: true },
  aurora_glow:    { colors: { cpu: "#5eead4", ram: "#c4b5fd", gpu: "#86efac", swap: "#fda4af" }, loadShift: false,
                    popupBg: "#0f1226", cardRadius: 20, cardBorder: 1, mono: false, upper: false },
  analog_dial:    { colors: { cpu: "#f59e0b", ram: "#f59e0b", gpu: "#f59e0b", swap: "#f59e0b" }, loadShift: false,
                    popupBg: "#15171c", cardRadius: 10, cardBorder: 1, mono: false, upper: true },
  spark_live:     { colors: { cpu: "#60a5fa", ram: "#f472b6", gpu: "#4ade80", swap: "#facc15" }, loadShift: false,
                    popupBg: "#0a0f1a", cardRadius: 8, cardBorder: 1, mono: false, upper: false },
  clean_rings:    { colors: { cpu: "#38bdf8", ram: "#a78bfa", gpu: "#34d399", swap: "#f472b6" }, loadShift: false,
                    popupBg: "", cardRadius: 14, cardBorder: 1, mono: false, upper: false },
  pure_icons:     { colors: { cpu: "#38bdf8", ram: "#a78bfa", gpu: "#34d399", swap: "#f472b6" }, loadShift: false,
                    popupBg: "", cardRadius: 14, cardBorder: 1, mono: false, upper: false }
};

/**
 * Return the Theme object for a style identifier, falling back to "glass_pill".
 * @param {string} id Style identifier.
 * @returns {Theme}
 */
function get(id) { return T[id] ? T[id] : T.glass_pill; }
/**
 * Normalise a style identifier: return it unchanged if known, otherwise "glass_pill".
 * @param {string} id Style identifier from the widget configuration.
 * @returns {string} A valid style identifier.
 */
function norm(id) { return T[id] ? id : "glass_pill"; }
/**
 * Return the accent colour of one metric in a style.
 * @param {string} id Style identifier.
 * @param {string} kind Metric key: "cpu", "ram", "gpu" or "swap".
 * @returns {string} CSS colour.
 */
function color(id, kind) { return get(id).colors[kind] || "#38bdf8"; }

// Metric block order: parse "cpu,ram,gpu,swap" safely (dedupe, drop invalid keys,
// append any missing metric so all four blocks are always present).
/**
 * Default order of the four metric blocks.
 * @type {string[]}
 */
var DEFAULT_ORDER = ["cpu", "ram", "gpu", "swap"];
/**
 * Parse a block-order setting such as "cpu,ram,gpu,swap" into a list of metric keys.
 * Commas, semicolons and whitespace are accepted as separators; duplicates and
 * unknown keys are dropped, and any missing metric is appended so that all four
 * blocks are always present exactly once.
 * @param {string} str Order string from the widget configuration.
 * @returns {string[]} Four metric keys in display order.
 */
function order(str) {
    var out = [];
    var parts = String(str || "").toLowerCase().split(/[,;\s]+/);
    for (var i = 0; i < parts.length; i++) {
        var k = parts[i].trim();
        if (DEFAULT_ORDER.indexOf(k) >= 0 && out.indexOf(k) < 0) out.push(k);
    }
    for (var j = 0; j < DEFAULT_ORDER.length; j++)
        if (out.indexOf(DEFAULT_ORDER[j]) < 0) out.push(DEFAULT_ORDER[j]);
    return out;
}
