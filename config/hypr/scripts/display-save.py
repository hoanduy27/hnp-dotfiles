#!/usr/bin/env python3
"""display-save.py [--print]

Save the current display layout (from Hyprland) as the kanshi profile for exactly the
displays connected now, so kanshi re-applies it whenever that combination is plugged in
again (like Windows remembers a layout per set of displays).

Arrange with nwg-displays first, then run this. The laptop panel (eDP-*) is matched by
its port; other displays by "make model serial", so a monitor keeps its profile whichever
port or dock it is on. A profile for the same set of displays is replaced; the others are
kept. --print only shows the profile.
"""
import json
import os
import re
import subprocess
import sys

CONFIG = os.path.expanduser("~/.config/kanshi/config")
TRANSFORMS = ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"]


def monitors():
    out = subprocess.run(["hyprctl", "-j", "monitors", "all"], capture_output=True, text=True, check=True).stdout
    return json.loads(out)


def criteria(m):
    if m["name"].startswith("eDP"):
        return m["name"]
    desc = " ".join(p for p in (m.get("make", ""), m.get("model", ""), m.get("serial", "")) if p)
    return '"%s"' % (desc or m["description"]).replace('"', "")


def slug(m):
    if m["name"].startswith("eDP"):
        return "laptop"
    s = re.sub(r"[^a-z0-9]+", "-", (m.get("make", "").split()[0] + " " + m.get("model", "")).lower())
    return s.strip("-") or m["name"].lower()


def profile(mons):
    on = [m for m in mons if not m["disabled"]]
    # kanshi wants the layout from 0,0
    x0 = min((m["x"] for m in on), default=0)
    y0 = min((m["y"] for m in on), default=0)
    lines = []
    for m in sorted(mons, key=lambda m: (m["disabled"], m["x"])):
        if m["disabled"]:
            lines.append("    output %s disable" % criteria(m))
            continue
        lines.append("    output %s enable mode %dx%d@%.3fHz position %d,%d scale %s transform %s" % (
            criteria(m), m["width"], m["height"], m["refreshRate"], m["x"] - x0, m["y"] - y0,
            ("%.4f" % m["scale"]).rstrip("0").rstrip("."), TRANSFORMS[m["transform"] % 8]))
    name = "+".join(slug(m) for m in sorted(mons, key=lambda m: (not m["name"].startswith("eDP"), m["x"])))
    return name, sorted(criteria(m) for m in mons), "profile %s {\n%s\n}\n" % (name, "\n".join(lines))


def blocks(text):
    """[(outputs criteria, block text)] of the profiles in a kanshi config; other text kept as is."""
    out, i = [], 0
    for m in re.finditer(r"(?ms)^profile\b[^{]*\{.*?^\}\n?", text):
        if m.start() > i:
            out.append((None, text[i:m.start()]))
        crit = sorted(re.findall(r'^\s*output\s+("[^"]*"|\S+)', m.group(0), re.M))
        out.append((crit, m.group(0)))
        i = m.end()
    if i < len(text):
        out.append((None, text[i:]))
    return out


def main():
    mons = monitors()
    name, crit, block = profile(mons)
    if "--print" in sys.argv:
        print(block, end="")
        return
    old = open(CONFIG).read() if os.path.exists(CONFIG) else ""
    parts, replaced = [], False
    for c, text in blocks(old):
        if c == crit:
            if not replaced:
                parts.append(block)
                replaced = True
            continue
        parts.append(text)
    if not replaced:
        parts.append(("\n" if old and not old.endswith("\n\n") else "") + block)
    os.makedirs(os.path.dirname(CONFIG), exist_ok=True)
    with open(CONFIG, "w") as f:     # in place: the file may be a link into the dotfiles
        f.write("".join(parts))
    subprocess.run(["pkill", "-HUP", "-x", "kanshi"], capture_output=True)   # reread (no kanshictl here)
    print("%s profile '%s':\n%s" % ("Updated" if replaced else "Saved", name, block), end="")


if __name__ == "__main__":
    main()
