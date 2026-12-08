-- Omarchy look'n'feel: master layout, no gaps, sharp corners, no animations/blur/shadow.
hl.config({
  general = {
    gaps_in = 0,
    gaps_out = 0,
    border_size = 2,
    layout = "master",
    resize_on_border = false,
    allow_tearing = false,
    col = {
      -- Focused window: bright gradient border. Unfocused: transparent (no border).
      active_border = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
      inactive_border = "rgba(00000000)",
    },
  },

  decoration = {
    rounding = 0,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    shadow = {
      enabled = false,
    },
    blur = {
      enabled = false,
    },
  },

  animations = {
    enabled = false,
  },

  dwindle = {
    preserve_split = true,
  },

  master = {
    orientation = "left",
  },
})

-- Physical keyboard-layout overlay: float, center, pin, no border or effects.
hl.window_rule({
  name = "kb-overlay",
  match = { title = "^kb-overlay$" },
  float = true,
  center = true,
  pin = true,
  no_anim = true,
  no_blur = true,
  no_shadow = true,
  border_size = 0,
})
