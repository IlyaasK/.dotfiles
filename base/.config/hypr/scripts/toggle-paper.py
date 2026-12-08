#!/usr/bin/env python3
"""Toggle White + Paper; preserve the prior GTK settings and screen shader."""
import json
import os
from pathlib import Path
import subprocess
import sys
import time

HOME = Path.home()
STATE = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state")) / "hypr-paper-mode.json"
OVERRIDE = HOME / ".config/ghostty/paper-mode.conf"
SHADER = HOME / ".config/hypr/shaders/paper.glsl"
WALLPAPER = HOME / ".config/hypr/paper-white.png"
BIGME = "CPO ICND 8001H0"
LAPTOP = "eDP-1"
SCHEMA = "org.gnome.desktop.interface"
WHITE = """# Omarchy White palette; managed by toggle-paper.py
background = ffffff
foreground = 000000
cursor-color = 000000
selection-foreground = ffffff
selection-background = 1a1a1a
"""


def run(*args):
    return subprocess.run(args, check=True, text=True, capture_output=True).stdout.strip()


def shader():
    value = json.loads(run("hyprctl", "-j", "getoption", "decoration:screen_shader"))["str"]
    return "" if value == "[[EMPTY]]" else value


def set_shader(path):
    result = run("hyprctl", "eval", "hl.config({ decoration = { screen_shader = " + json.dumps(str(path)) + " } })")
    if result and result != "ok":
        raise RuntimeError(result)


def set_gtk(key, value):
    run("gsettings", "set", SCHEMA, key, value)



def monitors():
    return json.loads(run("hyprctl", "-j", "monitors", "all"))


def find_bigme(displays):
    for display in displays:
        if display.get("disabled"):
            continue
        if BIGME in display.get("description", ""):
            return display
        if (display["name"] == "HDMI-A-1" and not display.get("description")
                and any(mode.startswith("3200x2400@") for mode in display.get("availableModes", []))):
            return display
    return None


def scale_display(name, scale, mode=None):
    fields = "output = " + json.dumps(name) + ", scale = " + str(float(scale))
    if mode:
        fields += ", mode = " + json.dumps(mode)
    result = run("hyprctl", "eval", "hl.monitor({ " + fields + " })")
    if result and result != "ok":
        raise RuntimeError(result)


def laptop(enabled):
    if enabled:
        rule = '{ output = "eDP-1", disabled = false, mode = "preferred", position = "0x0", scale = 2, bitdepth = 10, supports_hdr = 1, supports_wide_color = 1 }'
    else:
        rule = '{ output = "eDP-1", disabled = true }'
    result = run("hyprctl", "eval", "hl.monitor(" + rule + ")")
    if result and result != "ok":
        raise RuntimeError(result)
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        display = next((m for m in monitors() if m["name"] == LAPTOP), None)
        if display and display.get("disabled") != enabled:
            return
        time.sleep(0.1)
    raise RuntimeError("laptop display did not change state")


def wallpapers():
    result = {}
    for line in run("hyprctl", "hyprpaper", "listactive").splitlines():
        name, separator, path = line.partition(": ")
        if separator:
            result[name] = path
    return result


def set_wallpaper(monitor, path):
    result = run("hyprctl", "hyprpaper", "wallpaper", f"{monitor}, {path}, cover")
    if result and result != "ok":
        raise RuntimeError(result)


def restore_wallpapers(saved):
    active = {m["name"] for m in monitors() if not m.get("disabled")}
    pending = {name: path for name, path in saved.items() if name in active}
    deadline = time.monotonic() + 5
    while pending:
        ready = wallpapers()
        for name in list(pending):
            if name in ready:
                set_wallpaper(name, pending.pop(name))
        if pending:
            if time.monotonic() >= deadline:
                raise RuntimeError("hyprpaper did not initialize: " + ", ".join(pending))
            time.sleep(0.1)

def reload_ghostty():
    # Ghostty 1.4 supports SIGUSR2 as a config reload, without closing terminals.
    subprocess.run(["pkill", "-USR2", "-x", "ghostty"], check=False)


def main():
    if len(sys.argv) > 2 or (len(sys.argv) == 2 and sys.argv[1] not in ("light", "dark", "recover", "sync")):
        raise SystemExit("Usage: toggle-paper.py [light|dark|recover|sync]")
    mode = sys.argv[1] if len(sys.argv) == 2 else ("dark" if STATE.exists() else "light")
    if mode in ("recover", "sync"):
        if not STATE.exists():
            return
        displays = monitors()
        bigme = find_bigme(displays)
        internal = next((m for m in displays if m["name"] == LAPTOP), None)
        if not bigme and internal and internal.get("disabled"):
            laptop(True)
            restore_wallpapers({LAPTOP: str(WALLPAPER)})
        elif mode == "sync" and bigme:
            scale_display(bigme["name"], 2.67, "3200x2400@60")
            if internal and not internal.get("disabled"):
                laptop(False)
            restore_wallpapers({bigme["name"]: str(WALLPAPER)})
            set_shader("")
        return
    if mode == "light":
        if STATE.exists():
            set_shader("")
            return
        displays = monitors()
        bigme = find_bigme(displays)
        previous = {"color-scheme": run("gsettings", "get", SCHEMA, "color-scheme"),
                    "gtk-theme": run("gsettings", "get", SCHEMA, "gtk-theme"),
                    "shader": shader(),
                    "wallpapers": wallpapers(),
                    "laptop_enabled": any(m["name"] == LAPTOP and not m.get("disabled") for m in displays)}
        if bigme:
            previous["bigme"] = {"name": bigme["name"], "scale": bigme["scale"],
                                 "mode": f'{bigme["width"]}x{bigme["height"]}@{bigme["refreshRate"]}'}
        STATE.parent.mkdir(parents=True, exist_ok=True)
        STATE.write_text(json.dumps(previous) + "\n")
        try:
            OVERRIDE.write_text(WHITE)
            set_gtk("gtk-theme", "adw-gtk3")
            set_gtk("color-scheme", "prefer-light")
            for name in previous["wallpapers"]:
                set_wallpaper(name, WALLPAPER)
            set_shader("")
            if bigme:
                scale_display(bigme["name"], 2.67, "3200x2400@60")
            if bigme and previous["laptop_enabled"]:
                laptop(False)
            elif not bigme:
                print("Bigme not detected; leaving the laptop display enabled", file=sys.stderr)
        except Exception:
            if previous.get("bigme"):
                scale_display(previous["bigme"]["name"], previous["bigme"]["scale"], previous["bigme"].get("mode"))
            if previous["laptop_enabled"]:
                laptop(True)
            restore_wallpapers(previous["wallpapers"])
            OVERRIDE.unlink(missing_ok=True)
            set_gtk("gtk-theme", previous["gtk-theme"])
            set_gtk("color-scheme", previous["color-scheme"])
            set_shader(previous["shader"])
            STATE.unlink(missing_ok=True)
            raise
    elif STATE.exists():
        previous = json.loads(STATE.read_text())
        if previous.get("bigme") and find_bigme(monitors()):
            scale_display(previous["bigme"]["name"], previous["bigme"]["scale"], previous["bigme"].get("mode"))
        if previous.get("laptop_enabled"):
            laptop(True)
        restore_wallpapers(previous.get("wallpapers", {}))
        set_gtk("gtk-theme", previous["gtk-theme"])
        set_gtk("color-scheme", previous["color-scheme"])
        if shader() in ("", str(SHADER)):
            set_shader(previous["shader"])
        OVERRIDE.unlink(missing_ok=True)
        STATE.unlink()
    else:
        return
    reload_ghostty()
    print("White + Paper" if mode == "light" else "Restored previous appearance")
    subprocess.run(["hyprctl", "notify", "-1", "3000", "rgb(ffffff)", "White + Paper" if mode == "light" else "Previous appearance restored"], check=False)


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.CalledProcessError, RuntimeError, ValueError) as error:
        detail = error.stderr.strip() if isinstance(error, subprocess.CalledProcessError) and error.stderr else str(error)
        print(f"Paper mode: {detail}", file=sys.stderr)
        subprocess.run(["hyprctl", "notify", "-1", "8000", "rgb(ff5555)", f"Paper mode: {detail}"], check=False)
        raise SystemExit(1)
