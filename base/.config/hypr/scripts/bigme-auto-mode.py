#!/usr/bin/env python3
"""Select the B13's refresh preset for the visible Hyprland window."""
import json
import os
import select
import socket
import struct
import subprocess
import sys
import time

import usb.core
import usb.util

MONITOR = "HDMI-A-1"
VID, PID = 0x0483, 0x0011
MODES = {"web": 0, "text": 1, "video": 3}
BROWSERS = {"zen", "firefox", "chromium", "chromium-browser", "google-chrome", "brave-browser", "microsoft-edge"}
TEXT_APPS = {"com.mitchellh.ghostty", "kitty", "alacritty", "foot", "code", "code-oss", "codium", "emacs", "org.wezfurlong.wezterm"}
VIDEO_APPS = {"mpv", "vlc", "org.videolan.vlc", "celluloid", "io.github.celluloid_player.celluloid"}


def hypr_json(command):
    return json.loads(subprocess.check_output(["hyprctl", "-j", command], timeout=3))


def wanted_mode(monitors, clients):
    monitor = next((m for m in monitors if m.get("name") == MONITOR and not m.get("disabled")), None)
    if monitor is None:
        return None
    workspace = monitor.get("activeWorkspace", {}).get("id")
    visible = [c for c in clients if c.get("mapped") and not c.get("hidden")
               and c.get("monitor") == monitor["id"] and c.get("workspace", {}).get("id") == workspace]
    if not visible:
        return None
    window = min(visible, key=lambda c: c.get("focusHistoryID", 1 << 30))
    app = window.get("class", "").lower()
    if app in BROWSERS:
        return "web"
    if app in TEXT_APPS:
        return "text"
    if app in VIDEO_APPS:
        return "video"
    return None


def find_bigme():
    for device in usb.core.find(find_all=True, idVendor=VID, idProduct=PID):
        if (usb.util.get_string(device, device.iManufacturer) == "BIGMEUNT Vctronics"
                and usb.util.get_string(device, device.iProduct) == "BIGMEUNT VCPHID"):
            return device
    return None


def set_mode(device, mode):
    value = MODES[mode]
    packet = bytes((0xA0, 0xB0, 0xA2, 0x02, value, 0xA2 ^ 0x02 ^ value))
    claimed = []
    try:
        for interface in (2, 3):
            usb.util.claim_interface(device, interface)
            claimed.append(interface)
        device.ctrl_transfer(0x21, 0x20, 0, 2, struct.pack("<IBBB", 115200, 0, 0, 8), timeout=1000)
        if device.write(0x07, packet, timeout=1000) != len(packet):
            raise RuntimeError("short USB write")
    finally:
        for interface in reversed(claimed):
            usb.util.release_interface(device, interface)
        usb.util.dispose_resources(device)


def run():
    path = os.path.join(os.environ["XDG_RUNTIME_DIR"], "hypr", os.environ["HYPRLAND_INSTANCE_SIGNATURE"], ".socket2.sock")
    last = None
    while True:
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as events:
                events.connect(path)
                events.setblocking(False)
                last = None
                while True:
                    device = find_bigme()
                    if device is None:
                        last = None
                    else:
                        mode = wanted_mode(hypr_json("monitors"), hypr_json("clients"))
                        key = (device.bus, device.address, mode)
                        if mode and key != last:
                            set_mode(device, mode)
                            last = key
                            print(f"Bigme: requested {mode} mode", flush=True)
                    readable, _, _ = select.select([events], [], [], 5)
                    if readable:
                        if not events.recv(65536):
                            raise ConnectionError("Hyprland event socket closed")
                        time.sleep(0.3)
        except (OSError, RuntimeError, ValueError, subprocess.SubprocessError, usb.core.USBError) as error:
            print(f"Bigme auto mode: {error}", file=sys.stderr, flush=True)
            time.sleep(5)


if __name__ == "__main__":
    run()
