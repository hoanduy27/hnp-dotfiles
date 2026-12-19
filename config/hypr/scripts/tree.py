#!/usr/bin/env python3
"""bspc node -f @{brother,first,second} on Hyprland's dwindle layout.

Hyprland does not expose the dwindle tree over IPC, so it is rebuilt from the
tiled windows' geometry: every dwindle split is a straight cut through the
workspace, so the tree is recovered by recursively finding that cut. When
several cuts are possible (three windows side by side), bspwmd.sh's split log
decides: a group's root cut is the one between the first window pair split
inside it, since every later split happens on one side of it. Without a usable
log entry the cut closest to the middle is taken (the root at default ratios).

Like bspwm, focusing an internal node gives input focus to the most recently
focused window inside it; @first/@second from a window (a leaf) do nothing.
"""
import json
import os
import subprocess
import sys

TOL = 12  # px: gaps + borders between neighbours


def hypr(*args):
    return json.loads(subprocess.run(["hyprctl", "-j", *args], capture_output=True, text=True).stdout or "null")


STATE = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "hnp-bspwm")


def load_splits():
    path = os.path.join(STATE, "splits")
    try:
        with open(path) as f:
            return [tuple(l.split()[:2]) for l in f if len(l.split()) >= 2]
    except OSError:
        return []


SPLITS = []


def full_edge(a, b):
    """b shares a whole edge with a, i.e. a and b together fill one rectangle (dwindle siblings)."""
    (ax, ay), (aw, ah) = a["at"], a["size"]
    (bx, by), (bw, bh) = b["at"], b["size"]
    same_rows = abs(ay - by) <= TOL and abs(ah - bh) <= TOL
    same_cols = abs(ax - bx) <= TOL and abs(aw - bw) <= TOL
    return (same_rows and (abs(ax + aw - bx) <= TOL or abs(bx + bw - ax) <= TOL)) or \
           (same_cols and (abs(ay + ah - by) <= TOL or abs(by + bh - ay) <= TOL))


def relink_moved(state, wins):
    """Windows re-inserted by a mouse drop or a desktop move (logged by node.sh / bspwmd.sh)
    lose their old place in the tree and become the sibling of the window they landed on."""
    path = os.path.join(state, "reinserted")
    try:
        with open(path) as f:
            moved = [l.split() for l in f if l.strip()]
    except OSError:
        return
    here = {w["address"]: w for w in wins}
    keep = []
    for m in moved:
        addr = m[0]
        w = here.get(addr)
        if w is None:
            keep.append(m)          # not on this desktop (or not tiled): resolve later
            continue
        cand = [o for o in wins if o is not w and full_edge(w, o)]
        if len(cand) > 1 and len(m) == 3 and m[1] != "-":
            cx, cy = int(m[1]), int(m[2])

            def union_has(o):
                x0 = min(w["at"][0], o["at"][0]); y0 = min(w["at"][1], o["at"][1])
                x1 = max(w["at"][0] + w["size"][0], o["at"][0] + o["size"][0])
                y1 = max(w["at"][1] + w["size"][1], o["at"][1] + o["size"][1])
                return x0 <= cx <= x1 and y0 <= cy <= y1 and not (
                    w["at"][0] <= cx <= w["at"][0] + w["size"][0] and w["at"][1] <= cy <= w["at"][1] + w["size"][1])
            cand = [o for o in cand if union_has(o)] or cand
        SPLITS[:] = [p for p in SPLITS if addr not in p]
        if cand:
            other = min(cand, key=lambda o: o.get("focusHistoryID", 1 << 30))
            SPLITS.append((addr, other["address"]))
    with open(os.path.join(state, "splits"), "w") as f:
        f.writelines(f"{a} {b}\n" for a, b in SPLITS)
    with open(path, "w") as f:
        f.writelines(" ".join(m) + "\n" for m in keep)


def build(wins):
    if len(wins) == 1:
        return wins[0]
    cuts = []
    for axis in (0, 1):
        lo = min(w["at"][axis] for w in wins)
        hi = max(w["at"][axis] + w["size"][axis] for w in wins)
        for cut in sorted({w["at"][axis] for w in wins}):
            a = [w for w in wins if w["at"][axis] + w["size"][axis] <= cut + TOL]
            b = [w for w in wins if w["at"][axis] >= cut - TOL]
            if a and b and len(a) + len(b) == len(wins):
                cuts.append((abs((cut - lo) / max(hi - lo, 1) - 0.5), a, b))
    if not cuts:  # overlapping (should not happen for tiled windows)
        return {"children": [wins[0], build(wins[1:])]}
    best = min(cuts, key=lambda c: c[0])
    if len(cuts) > 1:
        here = {w["address"] for w in wins}
        pair = next((p for p in SPLITS if p[0] in here and p[1] in here), None)
        if pair:
            sep = [c for c in cuts if {w["address"] for w in c[1]} & set(pair) and {w["address"] for w in c[2]} & set(pair)
                   and len({w["address"] for w in c[1]} & set(pair)) == 1]
            if sep:
                best = min(sep, key=lambda c: c[0])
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
    SPLITS[:] = load_splits()
    relink_moved(STATE, wins)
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
