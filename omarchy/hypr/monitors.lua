-- Personal Omarchy monitor profiles (loaded after Omarchy's defaults).
-- Lid switch events (including Apple SMC power/lid events) are left to Omarchy's defaults.

hl.monitor({
  output = "HDMI-A-1",
  mode = "preferred",
  position = "auto-up",
  scale = 1,
})

-- Bigme B13 Pro (13.3" Kaleido 3 E-Ink, 3200x2400 @ 60Hz, SDR 8-bit, 2x integer scale)
hl.monitor({
  output = "desc:CPO ICND 8001H0",
  mode = "3200x2400@60",
  position = "auto-up",
  scale = 2,
  bitdepth = 8,
  cm = "srgb",
})

hl.monitor({
  output = "desc:AOC 27E2UA RLTR9HA000910",
  mode = "preferred",
  position = "auto-left",
  scale = 1,
  bitdepth = 10,
  cm = "hdr",
})

hl.monitor({
  output = "desc:Technical Concepts Ltd 55S421",
  mode = "3840x2160@60",
  position = "auto-up",
  scale = 2,
  bitdepth = 10,
  cm = "hdr",
})

hl.monitor({
  output = "eDP-1",
  mode = "preferred",
  position = "0x0",
  scale = 2,
  bitdepth = 10,
  supports_hdr = 1,
  supports_wide_color = 1,
})

-- Keep a usable screen if the Bigme disappears during Paper mode.
hl.on("monitor.removed", function()
  hl.exec_cmd("python3 " .. os.getenv("HOME") .. "/.config/hypr/scripts/toggle-paper.py recover")
end)
hl.on("config.reloaded", function()
  hl.exec_cmd("python3 " .. os.getenv("HOME") .. "/.config/hypr/scripts/toggle-paper.py sync")
end)
