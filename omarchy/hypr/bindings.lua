-- Personal Omarchy keybinding overrides (loaded after Omarchy's defaults).
-- Keep only personal overrides; Omarchy owns the rest.
-- Uses hl.unbind + o.bind (compatible with both older Omarchy and quattro's o.rebind).
-- See live bindings:  omarchy menu keybindings --print

local home = os.getenv("HOME")

-- learnomarchy (overrides Omarchy's SUPER+ALT+L reverse layout cycle)
hl.unbind("SUPER + ALT + L")
o.bind("SUPER + ALT + L", "Learnomarchy", home .. "/.local/bin/learnomarchy")

-- Close windows with Super+Q (harmonized with the Asahi/Mac setup).
hl.unbind("SUPER + W")
hl.unbind("SUPER + Q")
o.bind("SUPER + Q", "Close window", hl.dsp.window.close())

-- Launcher: Super+R (moved from Super+SPACE; matches the Asahi/Mac muscle memory).
hl.unbind("SUPER + SPACE")
hl.unbind("SUPER + R")
o.bind("SUPER + R", "Omarchy menu", "omarchy-menu toggle")

-- Apps (Asahi muscle memory)
hl.unbind("SUPER + E")
o.bind("SUPER + E", "File manager", { omarchy = "files" })
hl.unbind("SUPER + B")
o.bind("SUPER + B", "Browser", { omarchy = "browser" })
hl.unbind("SUPER + N")
o.bind("SUPER + N", "Standard Notes", "env DESKTOPINTEGRATION=false /usr/bin/standard-notes")
-- Overrides Omarchy's default SUPER+S scratchpad toggle (magic scratchpad lives on SUPER+M below).
hl.unbind("SUPER + S")
o.bind("SUPER + S", "Signal", "signal-desktop")

-- Special workspace / scratchpad (overrides Omarchy's SUPER+M minimize-to-dock).
hl.unbind("SUPER + M")
hl.unbind("SUPER + SHIFT + M")
o.bind("SUPER + M", "Toggle magic scratchpad", hl.dsp.workspace.toggle_special("magic"))
o.bind("SUPER + SHIFT + M", "Move window to magic scratchpad", hl.dsp.window.move({ workspace = "special:magic" }))

-- Note: SUPER+V is left as Omarchy's universal paste (use SUPER+T to toggle floating).
-- Uncomment to restore Asahi's float toggle on SUPER+V:
-- hl.unbind("SUPER + V")
-- o.bind("SUPER + V", "Toggle floating", hl.dsp.window.float({ action = "toggle" }))

-- Physical keyboard layout overlay on Super+Shift+K (keeps Omarchy's Super+K keybindings sheet).
hl.unbind("SUPER + SHIFT + K")
o.bind("SUPER + SHIFT + K", "Keyboard layout", home .. "/.config/hypr/scripts/kb-layout-overlay.sh toggle")

-- White + Paper mode toggle (Bigme B13 Pro / e-ink friendly theme & display switch).
hl.unbind("SUPER + SHIFT + P")
o.bind("SUPER + SHIFT + P", "Toggle White + Paper mode", "python3 " .. home .. "/.config/hypr/scripts/toggle-paper.py")

-- Keyboard backlight toggle (overrides Omarchy's SUPER+L layout cycle).
hl.unbind("SUPER + L")
o.bind(
  "SUPER + L",
  "Toggle keyboard backlight",
  "brightnessctl -d kbd_backlight g | grep -q '^0$' && brightnessctl -d kbd_backlight s 1% || brightnessctl -d kbd_backlight s 0"
)

-- Distraction-free X posting (overrides Omarchy's SUPER+X universal cut).
hl.unbind("SUPER + X")
o.bind(
  "SUPER + X",
  "Quick X post",
  [[sh -c 'zen-browser --new-window "https://x.com/intent/tweet" & sleep 1.2 && hyprctl dispatch setfloating active && hyprctl dispatch resizeactive exact 600 650 && hyprctl dispatch centerwindow && hyprctl dispatch pin active']]
)

-- Screenshots (uses hyprshot if installed, falls back to Omarchy's capture tool).
hl.unbind("SUPER + P")
o.bind("SUPER + P", "Screenshot region", "sh -c 'command -v hyprshot >/dev/null && exec hyprshot -m region || exec omarchy-capture-screenshot'")
hl.unbind("SUPER + SHIFT + PRINT")
o.bind("SUPER + SHIFT + PRINT", "Screenshot region (clipboard)", "sh -c 'command -v hyprshot >/dev/null && exec hyprshot -m region --clipboard-only || exec omarchy-capture-screenshot'")

-- Move active window across monitors (overrides Omarchy's SUPER+CTRL+LEFT/RIGHT group focus).
hl.unbind("SUPER + CTRL + LEFT")
hl.unbind("SUPER + CTRL + RIGHT")
hl.unbind("SUPER + CTRL + UP")
hl.unbind("SUPER + CTRL + DOWN")
o.bind("SUPER + CTRL + LEFT", "Move window to left monitor", "hyprctl dispatch movewindow mon:l")
o.bind("SUPER + CTRL + RIGHT", "Move window to right monitor", "hyprctl dispatch movewindow mon:r")
o.bind("SUPER + CTRL + UP", "Move window to upper monitor", "hyprctl dispatch movewindow mon:u")
o.bind("SUPER + CTRL + DOWN", "Move window to lower monitor", "hyprctl dispatch movewindow mon:d")

-- Hex dictation GlobalShortcuts portal bindings.
hl.bind("CTRL + grave", hl.dsp.global("hex:dictation"))
hl.bind("CTRL + ALT + V", hl.dsp.global("hex:paste-last"))
hl.bind("F9", hl.dsp.global("hex:capture"))
