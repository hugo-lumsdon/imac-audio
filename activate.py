#!/usr/bin/python3
"""Select the speaker profile and stereo sink in the calling desktop session."""
import json, os
from pathlib import Path
import subprocess
import time
import sys

def graph():
    return json.loads(subprocess.check_output(["pw-dump"]))

def control(*args):
    subprocess.run(["wpctl", *map(str, args)], check=True)

def find(objects, key, value):
    return next((o for o in objects if
                 o.get("info", {}).get("props", {}).get(key) == value), None)

CARD = "alsa_card.pci-0000_00_1b.0"
OUTPUT = "alsa_output.pci-0000_00_1b.0."
PROFILE = "output:analog-surround-40+input:analog-stereo"

def configured_sink(objects):
    for obj in objects:
        if obj.get("props", {}).get("metadata.name") == "default":
            for entry in obj.get("metadata", []):
                if entry["key"] == "default.configured.audio.sink":
                    return (entry.get("value") or {}).get("name")
    return None

def level(node):
    for item in node["info"]["params"]["Props"]:
        if item.get("channelVolumes"):
            return max(item["channelVolumes"]) ** (1/3)
    raise RuntimeError("Missing volume information")

def repair(startup=False):
    changed = False
    for _ in range(40):
        time.sleep(.2)
        objects = graph()
        selected = configured_sink(objects)
        # Only migrate built-in defaults at login. Never fight an explicit switch.
        if selected != "imac.stereo" and not (startup and
                (not selected or selected.startswith(OUTPUT+"analog-"))):
            return
        card = find(objects, "device.name", CARD)
        sink = find(objects, "node.name", "imac.stereo")
        stream = find(objects, "node.name", "imac.four")
        if not card or not sink or not stream:
            continue
        params = card["info"].get("params", {})
        if any(r.get("name") == "analog-output-headphones" and
               r.get("available") == "yes" for r in params.get("EnumRoute", [])):
            return
        profile = next((p for p in params.get("EnumProfile", [])
                        if p["name"] == PROFILE), None)
        if not profile or not params.get("Profile"):
            continue
        if not any(p["index"] == profile["index"] for p in params["Profile"]):
            if not changed:
                control("set-profile", card["id"], profile["index"])
                changed = True
            continue
        raw = find(objects, "node.name", OUTPUT + "analog-surround-40")
        if not raw:
            continue
        state = Path(os.environ.get("XDG_STATE_HOME") or Path.home()/".local/state") / "imac-audio"
        state.mkdir(parents=True, exist_ok=True)
        marker = state / "levels-v1"
        gain = level(stream)
        volume = level(sink)
        # wpctl uses cubic volume. Offset restored attenuation before raising gain.
        target = min(volume, .60 if not marker.exists() else volume)
        if 0 < gain < .999:
            target = min(target, volume * gain)
        if target < volume:
            control("set-volume", sink["id"], f"{target:.6f}")
        if gain > 0 and abs(gain-1) > .001:
            control("set-volume", stream["id"], "100%")
        if level(raw) > 0 and abs(level(raw)-.70) > .001:
            control("set-volume", raw["id"], "70%")
        if not marker.exists():
            marker.touch()
        if selected != "imac.stereo":
            control("set-default", sink["id"])
        return
    print("Waiting for the next output selection: iMac route unavailable", file=sys.stderr)

def monitor():
    # Subscribe before setup so changes during device discovery are not lost.
    with subprocess.Popen(["stdbuf","-oL","pw-metadata","-m","-n","default"],
                          stdout=subprocess.PIPE, text=True) as events:
        try:
            time.sleep(1)
            repair(startup=True)
            for line in events.stdout:
                if "key:'default.configured.audio.sink'" in line or "key:'default.audio.sink'" in line:
                    repair()
        finally:
            events.terminate()
    sys.exit("PipeWire metadata monitor disconnected")

if __name__ == "__main__":
    monitor()
