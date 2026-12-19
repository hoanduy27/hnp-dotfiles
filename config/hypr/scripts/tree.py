#!/usr/bin/env python3
"""bspc node -f @{brother,first,second} on Hyprland's dwindle layout.

Hyprland does not expose the dwindle tree over IPC, so it is rebuilt from the
tiled windows' geometry: every dwindle split is a straight cut through the
workspace, so the tree is recovered by recursively finding that cut. When
several cuts are possible (three windows side by side) the one closest to the
middle is taken, which is the root for the default split ratio.

Like bspwm, focusing an internal node gives input focus to the most recently
focused window inside it; @first/@second from a window (a leaf) do nothing.
"""
import json
import subprocess
import sys

TOL = 12  # px: gaps + borders between neighbours


def hypr(*args):
    return json.loads(subprocess.run(["hyprctl", "-j", *args], capture_output=True, text=True).stdout or "null")


def build(wins):
    if len(wins) == 1:
        return wins[0]
    best = None
    for axis in (0, 1):
        lo = min(w["at"][axis] for w in wins)
        hi = max(w["at"][axis] + w["size"][axis] for w in wins)
        for cut in sorted({w["at"][axis] for w in wins}):
            a = [w for w in wins if w["at"][axis] + w["size"][axis] <= cut + TOL]
            b = [w for w in wins if w["at"][axis] >= cut - TOL]
            if a and b and len(a) + len(b) == len(wins):
                score = abs((cut - lo) / max(hi - lo, 1) - 0.5)
                if best is None or score < best[0]:
                    best = (score, a, b)
    if best is None:  # overlapping (should not happen for tiled windows)
        return {"children": [wins[0], build(wins[1:])]}
    return {"children": [build(best[1]), build(best[2])]}


def find_path(node, addr, path=()):
    if "address" in node:
        return path if node["address"] == addr else None
    for i, child in enumerate(node["children"]):
        p = find_path(child, addr, path + (node, i))
        if p is not None:
            return p
    return None


def leaves(node):
    return [node] if "address" in node else [l for c in node["children"] for l in leaves(c)]


def main():
    jump = sys.argv[1] if len(sys.argv) > 1 else ""
    active = hypr("activewindow") or {}
    addr = active.get("address")
    if not addr or active.get("floating"):
        return
    ws = active["workspace"]["id"]
    wins = [c for c in hypr("clients") if c["workspace"]["id"] == ws and c["mapped"]
            and not c["floating"] and not c["hidden"]]
    if len(wins) < 2:
        return
    tree = build(wins)
    if jump in ("first", "second"):
        return  # the focused node is a leaf: it has no children (bspwm fails silently)
    if jump != "brother":
        return
    path = find_path(tree, addr)
    if not path:
        return
    parent, idx = path[-2], path[-1]
    target = parent["children"][1 - idx]
    leaf = min(leaves(target), key=lambda w: w.get("focusHistoryID", 1 << 30))
    subprocess.run(["hyprctl", "dispatch", "focuswindow", "address:" + leaf["address"]], capture_output=True)


if __name__ == "__main__":
    main()
