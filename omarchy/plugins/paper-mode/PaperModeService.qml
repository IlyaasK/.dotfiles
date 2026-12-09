import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root

  // Injected by omarchy-shell (the first-party service loader).
  property var shell: null

  // --- State ---
  property bool enabled: false
  property string currentPreset: "normal"
  property string lastPreset: "eink"

  // Per-preset intensity, 0–100 percent. Defaults of 100 reproduce the
  // original V1.1 shader output exactly (static shader files are used).
  // Survives preset changes and Normal; persisted across shell restarts.
  property var intensity: ({ "grayscale": 100, "paper": 100, "eink": 100 })
  property bool intensityLoaded: false

  // Shader directory: resolve from the known plugin install path.
  readonly property string pluginId: "io.github.prathamesh913.paper-mode"
  readonly property string home: Quickshell.env("HOME")
  readonly property string shaderDir: home + "/.config/omarchy/plugins/" + pluginId + "/shaders"

  // Generated variant cache (regenerable files) + persisted state.
  // Paths match the documented layout (see README/DEVELOPMENT).
  readonly property string cacheDir: home + "/.cache/paper-mode/shaders"
  readonly property string intensityPath: home + "/.local/state/omarchy/paper-mode.json"
  readonly property string prevThemePath: home + "/.local/state/omarchy/paper-mode-prev-theme"
  readonly property string currentThemeNamePath: home + "/.local/state/omarchy/current/theme.name"
  property string pendingShaderAfterTheme: ""

  // --- Preset definitions ---
  readonly property var presets: ({
    "normal": "",
    "grayscale": shaderDir + "/grayscale.glsl",
    "paper": shaderDir + "/paper.glsl",
    "eink": shaderDir + "/eink.glsl"
  })

  // --- Public API ---

  // Single preset mutation path: state update → shader → feedback.
  // All preset entry points (CLI, widget, menu) funnel through here.
  function setPreset(preset) {
    if (!(preset in presets)) {
      console.warn("PaperMode: unknown preset '" + preset + "'")
      return false
    }
    var wasEnabled = root.enabled
    root.currentPreset = preset
    root.enabled = preset !== "normal"
    if (root.enabled) root.lastPreset = preset
    var targetShader = shaderPathFor(preset)
    if (!wasEnabled && root.enabled) {
      // Entering paper mode: switch Omarchy theme to White first (saving prior theme),
      // then apply the paper shader once the theme's hyprctl reload completes.
      root.pendingShaderAfterTheme = targetShader
      themeProcess.running = false
      themeProcess.command = ["bash", "-c",
        "cur=$(cat \"$1\" 2>/dev/null || true); " +
        "if [ -n \"$cur\" ] && [ \"${cur,,}\" != \"white\" ]; then printf '%s\\n' \"$cur\" > \"$2\"; fi; " +
        "omarchy theme set white",
        "--", root.currentThemeNamePath, root.prevThemePath]
      themeProcess.running = true
    } else if (wasEnabled && !root.enabled) {
      // Leaving paper mode: clear shader and restore previous Omarchy theme.
      root.pendingShaderAfterTheme = ""
      applyShader("")
      themeProcess.running = false
      themeProcess.command = ["bash", "-c",
        "if [ -s \"$1\" ]; then prev=$(cat \"$1\"); rm -f \"$1\"; omarchy theme set \"$prev\"; fi",
        "--", root.prevThemePath]
      themeProcess.running = true
    } else {
      applyShader(targetShader)
    }
    notify(preset)
    return true
  }

  function enable(preset) {
    setPreset(preset)
  }

  function disable() {
    setPreset("normal")
  }

  function toggle() {
    setPreset(root.enabled ? "normal" : root.lastPreset)
  }

  // Mode-specific toggle: if the given preset is already active, disable it.
  // Otherwise, enable that preset. Used by keyboard shortcuts.
  function togglePreset(preset) {
    if (root.enabled && root.currentPreset === preset) {
      disable()
    } else {
      enable(preset)
    }
  }

  // Deterministic cycle: Normal → Grayscale → Paper → E-Ink → Normal.
  readonly property var cycleOrder: ["normal", "grayscale", "paper", "eink"]

  function next() {
    var idx = cycleOrder.indexOf(root.currentPreset)
    setPreset(cycleOrder[(idx + 1) % cycleOrder.length])
  }

  // --- Intensity ---

  // Single intensity mutation path. Returns "" on success or an error
  // message; state is never modified on invalid input. Any integer 0–100
  // is accepted (menu steps 10 for coarse control, CLI takes exact values).
  // Silent by design: menu steps show the reactive % text, the CLI call
  // emits one OSD via the IPC handler, and preset toasts carry the value.
  function setIntensity(preset, rawValue) {
    if (!(preset in presets) || preset === "normal") {
      return "Unknown preset: " + preset + " (expected grayscale, paper, or eink)"
    }
    var text = String(rawValue === undefined || rawValue === null ? "" : rawValue).trim()
    if (text === "") {
      return "Invalid intensity: " + rawValue + " (expected a value between 0 and 100)"
    }
    var n = Number(text)
    if (!isFinite(n)) {
      return "Invalid intensity: " + rawValue + " (expected a value between 0 and 100)"
    }
    var value = Math.round(n)
    if (value < 0 || value > 100) {
      return "Invalid intensity: " + rawValue + " (expected a value between 0 and 100)"
    }
    var next = {
      "grayscale": root.intensity.grayscale,
      "paper": root.intensity.paper,
      "eink": root.intensity.eink
    }
    next[preset] = value
    root.intensity = next
    scheduleIntensitySave()
    if (root.enabled && root.currentPreset === preset) {
      applyShader(shaderPathFor(preset))
    }
    return ""
  }

  // Resolve the shader file for a preset at its current intensity.
  // 100% uses the static V1.1 file (identical behavior); 0% clears the
  // shader (no visible effect, no GPU cost); anything between uses a
  // cached generated variant with the blend baked in.
  function shaderPathFor(preset) {
    if (preset === "normal" || !(preset in presets)) return ""
    var pct = root.intensity[preset]
    if (pct === undefined || pct === null) pct = 100
    if (pct <= 0) return ""
    if (pct >= 100) return presets[preset]
    return ensureVariant(preset, pct)
  }

  function ensureVariant(preset, pct) {
    var path = cacheDir + "/" + preset + "-" + pct + ".glsl"
    variantFile.path = path
    variantFile.setText(variantSource(preset, pct))
    return path
  }

  // Hyprland 0.56 screen shaders take no dynamic uniforms (verified:
  // compositor-internal uniform enum only, undeclared `time` never fed),
  // so intensity is a baked compile-time constant per variant file.
  // Each variant computes the full V1.1 effect, then blends it with the
  // original frame — at 100% this reduces to the V1.1 output exactly.
  function variantSource(preset, pct) {
    // Two decimals render every integer percent exactly (65 → 0.65).
    var k = (pct / 100).toFixed(2)
    var head = "// PaperDock — " + preset + " @ " + pct + "% (generated, do not edit)\n"
      + "#version 300 es\n"
      + "precision mediump float;\n"
      + "in vec2 v_texcoord;\n"
      + "layout(location = 0) out vec4 fragColor;\n"
      + "uniform sampler2D tex;\n"
      + "const float INTENSITY = " + k + ";\n"
    if (preset === "paper") {
      return head
        + "void main() {\n"
        + "    vec4 pixColor = texture(tex, v_texcoord);\n"
        + "    float gray = dot(pixColor.rgb, vec3(0.2126, 0.7152, 0.0722));\n"
        + "    gray = gray * gray * (3.0 - 2.0 * gray);\n"
        + "    vec3 paperColor = vec3(gray * 1.02, gray * 1.0, gray * 0.95);\n"
        + "    vec3 outColor = mix(pixColor.rgb, paperColor, INTENSITY);\n"
        + "    fragColor = vec4(outColor, pixColor.a);\n"
        + "}\n"
    }
    if (preset === "eink") {
      return head
        + "float bayer4x4(vec2 pos) {\n"
        + "    int x = int(mod(pos.x, 4.0));\n"
        + "    int y = int(mod(pos.y, 4.0));\n"
        + "    int index = x + y * 4;\n"
        + "    float m[16] = float[16](\n"
        + "         0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,\n"
        + "        12.0/16.0,  4.0/16.0, 14.0/16.0,  6.0/16.0,\n"
        + "         3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,\n"
        + "        15.0/16.0,  7.0/16.0, 13.0/16.0,  5.0/16.0\n"
        + "    );\n"
        + "    return m[index];\n"
        + "}\n"
        + "void main() {\n"
        + "    vec4 pixColor = texture(tex, v_texcoord);\n"
        + "    float gray = dot(pixColor.rgb, vec3(0.2126, 0.7152, 0.0722));\n"
        + "    gray = smoothstep(0.1, 0.9, gray);\n"
        + "    float dither = bayer4x4(gl_FragCoord.xy) - 0.5;\n"
        + "    gray = gray + dither * 0.08;\n"
        + "    gray = floor(gray * 5.0 + 0.5) / 5.0;\n"
        + "    vec3 outColor = mix(pixColor.rgb, vec3(gray), INTENSITY);\n"
        + "    fragColor = vec4(outColor, pixColor.a);\n"
        + "}\n"
    }
    return head
      + "void main() {\n"
      + "    vec4 pixColor = texture(tex, v_texcoord);\n"
      + "    float gray = dot(pixColor.rgb, vec3(0.2126, 0.7152, 0.0722));\n"
      + "    vec3 outColor = mix(pixColor.rgb, vec3(gray), INTENSITY);\n"
      + "    fragColor = vec4(outColor, pixColor.a);\n"
      + "}\n"
  }

  // --- Intensity persistence (FileView + debounced save, notifications pattern) ---

  FileView {
    id: intensityFile
    path: root.intensityPath
    watchChanges: false
    atomicWrites: true
    printErrors: false
    onLoaded: root.loadIntensity(text())
    onLoadFailed: root.loadIntensity("")
  }

  FileView {
    id: variantFile
    path: root.cacheDir + "/.placeholder"
    watchChanges: false
    atomicWrites: true
    printErrors: false
  }

  Timer {
    id: intensitySaveTimer
    interval: 200
    repeat: false
    onTriggered: intensityFile.setText(JSON.stringify(root.intensity) + "\n")
  }

  function scheduleIntensitySave() {
    if (!root.intensityLoaded) return
    intensitySaveTimer.restart()
  }

  function loadIntensity(raw) {
    if (root.intensityLoaded) return
    var next = { "grayscale": 100, "paper": 100, "eink": 100 }
    try {
      var parsed = JSON.parse(raw || "{}")
      var keys = ["grayscale", "paper", "eink"]
      for (var i = 0; i < keys.length; i++) {
        var v = parsed[keys[i]]
        if (typeof v === "number" && isFinite(v)) {
          v = Math.round(v)
          if (v >= 0 && v <= 100) next[keys[i]] = v
        }
      }
    } catch (e) {
      console.warn("PaperMode: intensity state parse failed, using defaults")
    }
    root.intensity = next
    root.intensityLoaded = true
  }

  Process {
    id: ensureDirs
    command: ["mkdir", "-p", home + "/.local/state/omarchy", root.cacheDir]
    running: false
  }

  Component.onCompleted: {
    ensureDirs.running = true
    Qt.callLater(function() { intensityFile.reload() })
  }

  // --- Feedback ---

  readonly property var labelFor: ({
    "normal": "Normal",
    "grayscale": "Grayscale",
    "paper": "Paper",
    "eink": "E-Ink"
  })

  function notify(preset) {
    try {
      // Same feedback path Omarchy itself uses (see AppLibrary.qml):
      // fire-and-forget IPC to the OSD plugin. Non-default intensity
      // rides along so the toast always describes what is on screen.
      var msg = "PaperDock · " + (labelFor[preset] || preset)
      if (preset !== "normal") {
        var pct = root.intensity[preset]
        if (pct !== undefined && pct !== null && pct < 100) msg += " · " + pct + "%"
      }
      Quickshell.execDetached(["omarchy-shell", "osd", "show", JSON.stringify({
        icon: "\u{F0301}",
        message: msg,
        duration: 1200
      })])
    } catch (e) {
      console.warn("PaperMode: osd feedback failed:", e)
    }
  }

  // One toast per explicit CLI intensity change (menu steps stay silent;
  // the reactive % text is their feedback).
  function notifyIntensity(preset, pct) {
    try {
      Quickshell.execDetached(["omarchy-shell", "osd", "show", JSON.stringify({
        icon: "\u{F0301}",
        message: "PaperDock · " + (labelFor[preset] || preset) + " · " + pct + "%",
        duration: 1200
      })])
    } catch (e) {
      console.warn("PaperMode: osd feedback failed:", e)
    }
  }

  // --- Internal ---

  function applyShader(path) {
    applyProcess.command = ["hyprctl", "eval",
      "hl.config({ decoration = { screen_shader = \"" + path + "\" } })"]
    applyProcess.running = true
  }

  Process {
    id: themeProcess
    onExited: function(exitCode) {
      if (root.enabled && root.pendingShaderAfterTheme !== "") {
        applyShader(root.pendingShaderAfterTheme)
        reapplyShaderTimer.restart()
      }
    }
  }

  Timer {
    id: reapplyShaderTimer
    interval: 600
    repeat: false
    onTriggered: {
      if (root.enabled && root.pendingShaderAfterTheme !== "") {
        applyShader(root.pendingShaderAfterTheme)
      }
    }
  }

  Process {
    id: applyProcess
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        console.warn("PaperMode: hyprctl eval failed with exit code " + exitCode)
        // Fail safe: reflect reality (Normal/full color) instead of an
        // ambiguous state where the widget shows a preset that isn't applied.
        root.currentPreset = "normal"
        root.enabled = false
        root.notify("normal")
      }
    }
  }

  // --- IPC interface for CLI/external control ---

  IpcHandler {
    target: "paper-mode"

    function status(): string {
      return JSON.stringify({
        enabled: root.enabled,
        preset: root.currentPreset,
        lastPreset: root.lastPreset,
        intensity: root.intensity
      })
    }

    function enablePreset(preset: string): string {
      root.enable(preset)
      return JSON.stringify({ enabled: root.enabled, preset: root.currentPreset })
    }

    function disable(): string {
      root.disable()
      return JSON.stringify({ enabled: root.enabled, preset: root.currentPreset })
    }

    function toggle(): string {
      root.toggle()
      return JSON.stringify({ enabled: root.enabled, preset: root.currentPreset })
    }

    function togglePreset(preset: string): string {
      root.togglePreset(preset)
      return JSON.stringify({ enabled: root.enabled, preset: root.currentPreset })
    }

    function next(): string {
      root.next()
      return JSON.stringify({ enabled: root.enabled, preset: root.currentPreset, lastPreset: root.lastPreset })
    }

    // Note: qs enforces IPC arity, so read-all lives on intensities();
    // a bare `intensity` call reports "Function not found".
    function intensity(preset: string, value: string): string {
      var err = root.setIntensity(preset, value)
      if (err !== "") return err
      var pct = root.intensity[preset]
      root.notifyIntensity(preset, pct)
      return JSON.stringify({ preset: preset, value: pct })
    }

    function intensities(): string {
      return JSON.stringify(root.intensity)
    }
  }
}
