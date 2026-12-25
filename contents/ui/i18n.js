.pragma library

/**
 * @file i18n.js
 * Interface translations for SysPulse (loaded as a .pragma library).
 * Supported languages: "en" (English, default), "ru" (Russian), "de" (German)
 * and "zh" (Simplified Chinese). Strings may contain the placeholders %1 and %2,
 * which f() replaces with values. Style names and descriptions live under the
 * "styles" key as [name, description] pairs indexed by style identifier.
 */
// SysPulse interface strings: en, ru, de, zh (Simplified Chinese)
/**
 * Translation table: language code -> { string key -> text }.
 * @type {Object.<string, Object.<string, *>>}
 */
var S = {
en: {
  subtitle: "· real-time system",
  refresh: "refresh 1.5 s",
  cpuTitle: "CPU · PROCESSOR", ramTitle: "RAM · MEMORY", gpuTitle: "GPU · GRAPHICS", swapTitle: "SWAP",
  cpuAvg: "Average over %1 threads",
  la: "LA",
  free: "Free %1",
  gib: "GiB", mib: "MiB",
  gpuSleep: "NVIDIA asleep (0%)",
  gpuNA: "GPU unavailable",
  swapOff: "Swap disabled",
  sleep: "sleep",
  tooltipCpu: "CPU average over %1 threads, LA %2",
  settingsTitle: "SysPulse settings",
  language: "Interface language",
  interval: "Update interval",
  intervalHint: "How often CPU, RAM, GPU and swap are read (250–60000 ms)",
  blockOrder: "Block order",
  blockOrderHint: "Move blocks left or right",
  resetOrder: "Reset order",
  ms: "ms",
  sec: "s",
  refreshWord: "refresh",
  style: "Design style",
  preview: "Live preview",
  previewHint: "Sample data, gently animated",
  animateIcons: "Icon animation",
  animateIconsHint: "Animate the CPU, RAM, GPU and swap icons in real time according to load",
  selected: "Selected",
  styles: {
    glass_pill: ["Glass Pill", "Frosted dark pill with animated progress rings"],
    cyber_neon: ["Cyber Neon", "Chamfered HUD chassis with glowing segmented bars"],
    liquid_bars: ["Liquid Bars", "Vertical liquid-fill capsules with a glowing surface"],
    minimal_mono: ["Minimal Mono", "Swiss monochrome type with hairline meters, no frame"],
    retro_terminal: ["Retro Terminal", "Phosphor CRT monospace with block bars ████░░"],
    dynamic_island: ["Dynamic Island", "Pitch-black pill with bold activity rings"],
    brutalist_bold: ["Neo-Brutalist", "Hard-edge blocks, thick borders, chunky numbers"],
    aurora_glow: ["Aurora Gradient", "Northern-lights pastel gradients and soft halo"],
    analog_dial: ["Analog Dials", "Miniature 240° speedometer dials with needles"],
    spark_live: ["Live Sparklines", "Rolling waveform charts beside each percentage"],
    clean_rings: ["Clean Rings", "Transparent progress rings with icons and percentages, no background"],
    pure_icons: ["Pure Icons", "Frameless colored icons and percentages directly on the panel"]
  }
},
ru: {
  subtitle: "· система в реальном времени",
  refresh: "обновление 1,5 с",
  cpuTitle: "CPU · ПРОЦЕССОР", ramTitle: "RAM · ПАМЯТЬ", gpuTitle: "GPU · ВИДЕОКАРТА", swapTitle: "SWAP · ПОДКАЧКА",
  cpuAvg: "Среднее по %1 потокам",
  la: "LA",
  free: "Свободно %1",
  gib: "ГиБ", mib: "МиБ",
  gpuSleep: "NVIDIA спит (0%)",
  gpuNA: "GPU недоступен",
  swapOff: "Swap отключён",
  sleep: "сон",
  tooltipCpu: "CPU среднее по %1 потокам, LA %2",
  settingsTitle: "Настройки SysPulse",
  language: "Язык интерфейса",
  interval: "Интервал обновления",
  intervalHint: "Как часто считываются CPU, RAM, GPU и swap (250–60000 мс)",
  blockOrder: "Порядок блоков",
  blockOrderHint: "Перемещайте блоки влево или вправо",
  resetOrder: "Сбросить порядок",
  ms: "мс",
  sec: "с",
  refreshWord: "обновление",
  style: "Стиль оформления",
  preview: "Живое превью",
  previewHint: "Пример данных, плавно меняется",
  animateIcons: "Анимация иконок",
  animateIconsHint: "Анимировать иконки CPU, RAM, GPU и swap в реальном времени в зависимости от нагрузки",
  selected: "Выбрано",
  styles: {
    glass_pill: ["Стеклянная капсула", "Матовая тёмная капсула с анимированными кольцами"],
    cyber_neon: ["Кибер-неон", "Срезанный HUD-корпус со светящимися сегментными шкалами"],
    liquid_bars: ["Жидкие столбики", "Вертикальные капсулы с жидкой заливкой и свечением"],
    minimal_mono: ["Минимал моно", "Швейцарская монохромная типографика, тонкие линии, без рамки"],
    retro_terminal: ["Ретро-терминал", "Моноширинный CRT-стиль с блочными шкалами ████░░"],
    dynamic_island: ["Динамический остров", "Чёрная капсула с жирными кольцами активности"],
    brutalist_bold: ["Необрутализм", "Рубленые блоки, толстые рамки, массивные цифры"],
    aurora_glow: ["Сияние авроры", "Пастельные градиенты северного сияния и мягкое свечение"],
    analog_dial: ["Аналоговые циферблаты", "Мини-спидометры на 240° с плавными стрелками"],
    spark_live: ["Живые спарклайны", "Бегущие графики-волны рядом с процентами"],
    clean_rings: ["Чистые кольца", "Прозрачные кольца с иконками и процентами без фона"],
    pure_icons: ["Только иконки", "Цветные иконки и проценты прямо на панели без фона и рамок"]
  }
},
de: {
  subtitle: "· System in Echtzeit",
  refresh: "Aktualisierung 1,5 s",
  cpuTitle: "CPU · PROZESSOR", ramTitle: "RAM · SPEICHER", gpuTitle: "GPU · GRAFIK", swapTitle: "SWAP · AUSLAGERUNG",
  cpuAvg: "Mittel über %1 Threads",
  la: "LA",
  free: "Frei %1",
  gib: "GiB", mib: "MiB",
  gpuSleep: "NVIDIA im Ruhezustand (0 %)",
  gpuNA: "GPU nicht verfügbar",
  swapOff: "Swap deaktiviert",
  sleep: "Ruhezustand",
  tooltipCpu: "CPU-Mittel über %1 Threads, LA %2",
  settingsTitle: "SysPulse-Einstellungen",
  language: "Sprache der Oberfläche",
  interval: "Aktualisierungsintervall",
  intervalHint: "Wie oft CPU, RAM, GPU und Swap gelesen werden (250–60000 ms)",
  blockOrder: "Blockreihenfolge",
  blockOrderHint: "Blöcke nach links oder rechts verschieben",
  resetOrder: "Reihenfolge zurücksetzen",
  ms: "ms",
  sec: "s",
  refreshWord: "Aktualisierung",
  style: "Designstil",
  preview: "Live-Vorschau",
  previewHint: "Beispieldaten, sanft animiert",
  animateIcons: "Symbolanimation",
  animateIconsHint: "CPU-, RAM-, GPU- und Swap-Symbole in Echtzeit je nach Auslastung animieren",
  selected: "Ausgewählt",
  styles: {
    glass_pill: ["Glaskapsel", "Mattierte dunkle Kapsel mit animierten Fortschrittsringen"],
    cyber_neon: ["Cyber-Neon", "Abgeschrägtes HUD-Gehäuse mit leuchtenden Segmentbalken"],
    liquid_bars: ["Flüssigkeitssäulen", "Vertikale Kapseln mit Flüssigkeitsfüllung und Leuchten"],
    minimal_mono: ["Minimal Mono", "Schweizer Monochrom-Typografie, Haarlinien, ohne Rahmen"],
    retro_terminal: ["Retro-Terminal", "Phosphor-CRT-Monospace mit Blockbalken ████░░"],
    dynamic_island: ["Dynamic Island", "Tiefschwarze Kapsel mit kräftigen Aktivitätsringen"],
    brutalist_bold: ["Neo-Brutalismus", "Kantige Blöcke, dicke Rahmen, wuchtige Zahlen"],
    aurora_glow: ["Aurora-Verlauf", "Pastellverläufe wie Polarlicht mit sanftem Schein"],
    analog_dial: ["Analoge Anzeigen", "Mini-Tachometer über 240° mit gleitenden Nadeln"],
    spark_live: ["Live-Sparklines", "Laufende Wellenform-Diagramme neben den Prozentwerten"],
    clean_rings: ["Klare Ringe", "Transparente Fortschrittsringe mit Symbolen und Prozentwerten, ohne Hintergrund"],
    pure_icons: ["Nur Symbole", "Rahmenlose farbige Symbole und Prozentwerte direkt auf der Leiste"]
  }
},
zh: {
  subtitle: "· 实时系统状态",
  refresh: "每 1.5 秒刷新",
  cpuTitle: "CPU · 处理器", ramTitle: "RAM · 内存", gpuTitle: "GPU · 显卡", swapTitle: "SWAP · 交换空间",
  cpuAvg: "%1 个线程的平均值",
  la: "负载",
  free: "可用 %1",
  gib: "GiB", mib: "MiB",
  gpuSleep: "NVIDIA 休眠中 (0%)",
  gpuNA: "GPU 不可用",
  swapOff: "交换空间已禁用",
  sleep: "休眠",
  tooltipCpu: "CPU %1 个线程平均值，负载 %2",
  settingsTitle: "SysPulse 设置",
  language: "界面语言",
  interval: "刷新间隔",
  intervalHint: "读取 CPU、RAM、GPU 和交换空间的频率（250–60000 毫秒）",
  blockOrder: "模块顺序",
  blockOrderHint: "向左或向右移动模块",
  resetOrder: "重置顺序",
  ms: "毫秒",
  sec: "秒",
  refreshWord: "刷新",
  style: "设计风格",
  preview: "实时预览",
  previewHint: "示例数据，轻柔变化",
  animateIcons: "图标动画",
  animateIconsHint: "根据负载实时动画显示 CPU、RAM、GPU 和交换空间图标",
  selected: "已选择",
  styles: {
    glass_pill: ["玻璃胶囊", "磨砂深色胶囊，带动态进度环"],
    cyber_neon: ["赛博霓虹", "切角 HUD 外壳，发光分段条"],
    liquid_bars: ["液态柱", "垂直液面填充胶囊，带发光液面"],
    minimal_mono: ["极简单色", "瑞士风格单色排版，细线指示，无边框"],
    retro_terminal: ["复古终端", "磷光 CRT 等宽字体，方块进度条 ████░░"],
    dynamic_island: ["灵动岛", "纯黑胶囊，粗体活动圆环"],
    brutalist_bold: ["新粗野主义", "硬边方块、粗边框、粗体数字"],
    aurora_glow: ["极光渐变", "北极光般的柔和渐变与光晕"],
    analog_dial: ["模拟仪表", "240° 微型速度表，指针平滑摆动"],
    spark_live: ["实时波形", "每个百分比旁的滚动波形图"],
    clean_rings: ["透明圆环", "透明进度环，带图标和百分比，无背景"],
    pure_icons: ["纯图标", "无边框的彩色图标和百分比，直接显示在面板上"]
  }
}
};

/**
 * Normalise a language code to one of "en", "ru", "de", "zh".
 * Accepts aliases ("rus", "chinese", "cn") and regional forms such as "zh_CN";
 * unknown or empty values fall back to "en".
 * @param {string} lang Language code from the widget configuration.
 * @returns {string} A supported language code.
 */
function norm(lang) {
    lang = String(lang || "en").toLowerCase();
    if (lang === "rus") lang = "ru";
    if (lang.indexOf("zh") === 0 || lang === "chinese" || lang === "cn") lang = "zh";
    return S[lang] ? lang : "en";
}
/**
 * Look up a translated string.
 * Falls back to the English text when the key is missing in the chosen language,
 * and to the key itself when it is missing in English too.
 * @param {string} lang Language code (normalised internally).
 * @param {string} key String key, e.g. "settingsTitle".
 * @returns {*} Translated text (or the styles object for key "styles").
 */
function t(lang, key) {
    var l = S[norm(lang)];
    var v = l[key];
    if (v === undefined) v = S.en[key];
    return v === undefined ? key : v;
}
/**
 * Look up a translated string and substitute the placeholders %1 and %2.
 * @param {string} lang Language code.
 * @param {string} key String key of a template containing %1 (and optionally %2).
 * @param {*} a Value for %1.
 * @param {*} [b] Value for %2.
 * @returns {string} Formatted text.
 */
function f(lang, key, a, b) {
    return String(t(lang, key)).replace("%1", a).replace("%2", b);
}
/**
 * Return the localised display name of a design style (or the id if unknown).
 * @param {string} lang Language code.
 * @param {string} id Style identifier.
 * @returns {string}
 */
function styleName(lang, id) { var s = t(lang, "styles")[id]; return s ? s[0] : id; }
/**
 * Return the localised short description of a design style (or "" if unknown).
 * @param {string} lang Language code.
 * @param {string} id Style identifier.
 * @returns {string}
 */
function styleDesc(lang, id) { var s = t(lang, "styles")[id]; return s ? s[1] : ""; }
