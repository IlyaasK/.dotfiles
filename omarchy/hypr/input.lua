-- Personal Omarchy input overrides (loaded after Omarchy's defaults).
-- Note: Omarchy already binds 3-finger horizontal swipe to workspace switching
-- (Hyprland rejects duplicate gestures on the same fingers/direction).
hl.config({
  input = {
    kb_layout = "us",
    kb_variant = "",
    kb_model = "",
    kb_options = "caps:swapescape",
    kb_rules = "",

    follow_mouse = 1,
    sensitivity = 0,

    touchpad = {
      natural_scroll = false,
      disable_while_typing = true,
    },
  },
})
