"""Types HELIUS_API_KEY from Configuration/Local.xcconfig into the focused field with AXe.

Run it with the key field focused and the on-screen keyboard showing. It never prints the key.
Usage: python3 -I type-key.py <simulator UDID>
"""

import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

simulator = sys.argv[1]
root = Path(subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True, check=True).stdout.strip())


def developer_dir():
    """Returns a Developer folder whose PrivateFrameworks holds SimulatorKit, which AXe expects there."""
    xcode = Path(subprocess.run(["xcode-select", "-p"], capture_output=True, text=True, check=True).stdout.strip()).parent
    fake = Path.home() / "Library/Caches/app-store-screenshots/Xcode.app/Contents"
    frameworks = fake / "Developer/Library/PrivateFrameworks"
    if not (frameworks / "SimulatorKit.framework").exists():
        frameworks.mkdir(parents=True, exist_ok=True)
        for item in xcode.iterdir():
            if item.name != "Developer" and not (fake / item.name).exists():
                (fake / item.name).symlink_to(item)
        for item in (xcode / "Developer").iterdir():
            if item.name != "Library" and not (fake / "Developer" / item.name).exists():
                (fake / "Developer" / item.name).symlink_to(item)
        for item in (xcode / "Developer/Library").iterdir():
            if item.name != "PrivateFrameworks" and not (fake / "Developer/Library" / item.name).exists():
                (fake / "Developer/Library" / item.name).symlink_to(item)
        (frameworks / "SimulatorKit.framework").symlink_to(xcode / "SharedFrameworks/SimulatorKit.framework")
    return str(fake / "Developer")


environment = dict(os.environ, DEVELOPER_DIR=developer_dir())


def axe(*arguments):
    return subprocess.run(["axe", *arguments, "--udid", simulator], capture_output=True, text=True, env=environment)


def label(x, y):
    match = re.search(r'"AXLabel" : "([^"]*)"', axe("describe-ui", "--point", f"{x},{y}").stdout)
    return match.group(1) if match else None


def screen_size():
    devices = json.loads(subprocess.run(["xcrun", "simctl", "list", "devices", "-j"], capture_output=True, text=True, check=True).stdout)
    name = next(d["name"] for runtime in devices["devices"].values() for d in runtime if d["udid"] == simulator)
    with tempfile.NamedTemporaryFile(suffix=".png") as shot:
        subprocess.run(["xcrun", "simctl", "io", simulator, "screenshot", shot.name], capture_output=True, check=True)
        pixels = struct.unpack(">II", Path(shot.name).read_bytes()[16:24])
    scale = 2 if "iPad" in name else 3
    return pixels[0] // scale, pixels[1] // scale


def keyboard(size):
    width, height = size
    keys = {}
    for y in range(int(height * 0.55), height, 14):
        for x in range(8, width, 16):
            output = axe("describe-ui", "--point", f"{x},{y}").stdout
            if not output.strip():
                continue
            element = json.loads(output)
            if element.get("type") in ("Button", "Key") and element.get("AXLabel"):
                frame = element["frame"]
                keys.setdefault(element["AXLabel"], (round(frame["x"] + frame["width"] / 2), round(frame["y"] + frame["height"] / 2)))
    return keys


def tap(point):
    axe("tap", "-x", str(point[0]), "-y", str(point[1]))
    time.sleep(0.15)


key = next((m.group(1) for line in (root / "Configuration/Local.xcconfig").open()
            if (m := re.match(r"\s*HELIUS_API_KEY\s*=\s*(\S+)", line))), None)
if not key:
    sys.exit("Set HELIUS_API_KEY in Configuration/Local.xcconfig.")

size = screen_size()
letters = keyboard(size)
if "numbers" not in letters:
    sys.exit("Show the on-screen keyboard with its letter keys first.")
tap(letters["numbers"])
time.sleep(0.8)
numbers = keyboard(size)
back = next((numbers[name] for name in ("letters", "ABC") if name in numbers), None)
if back is None or "1" not in numbers:
    sys.exit("The number keys didn't appear. Restart the simulator if AXe taps don't reach it.")
if any(c not in numbers and c.lower() not in letters for c in key):
    sys.exit(f"The key has a character missing from the keyboard map. Number keys found: {sorted(numbers)}")

layer = numbers
for character in key:
    wanted = numbers if character in numbers else letters
    if wanted is not layer:
        tap(back if wanted is letters else letters["numbers"])
        time.sleep(0.6)
        layer = wanted
    if character.isupper():
        tap(letters["shift"])
        tap(letters[character.lower()])
    elif character in layer:
        tap(layer[character])
    else:
        sys.exit("The key has a character this script can't type.")

print(f"Typed {len(key)} characters.")
