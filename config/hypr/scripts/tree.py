#!/usr/bin/env python3
"""bspc node -f @{brother,first,second}, -f {next,prev}.local.!hidden.window, -z and @parent -R 90 on Hyprland's dwindle layout.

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
                cuts.append((abs((cut - lo) / max(hi - lo, 1) - 0.5), a, b, axis))
    if not cuts:  # overlapping (should not happen for tiled windows)
        return {"children": [wins[0], build(wins[1:])], "axis": None}
    best = min(cuts, key=lambda c: c[0])
    if len(cuts) > 1:
        here = {w["address"] for w in wins}
        pair = next((p for p in SPLITS if p[0] in here and p[1] in here), None)
        if pair:
            sep = [c for c in cuts if {w["address"] for w in c[1]} & set(pair) and {w["address"] for w in c[2]} & set(pair)
                   and len({w["address"] for w in c[1]} & set(pair)) == 1]
            if sep:
                best = min(sep, key=lambda c: c[0])
    return {"children": [build(best[1]), build(best[2])], "axis": best[3]}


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


def cycle(jump, active, clients):
    """bspc node -f {next,prev}.local.!hidden.window: the next/previous window of the
    desktop in tree order (in-order leaves), wrapping around. Floating windows are
    leaves of bspwm's tree too, where they were inserted; that place is not known
    here, so they follow the tiled ones in creation order."""
    ws = active["workspace"]["id"]
    on = [c for c in clients if c["workspace"]["id"] == ws and c["mapped"] and not c["hidden"]]
    tiled = [c for c in on if not c["floating"]]
    order = leaves(build(tiled)) if tiled else []
    order += [c for c in on if c["floating"]]
    addrs = [c["address"] for c in order]
    if len(addrs) < 2 or active["address"] not in addrs:
        return
    i = addrs.index(active["address"]) + (1 if jump == "next" else -1)
    subprocess.run(["hyprctl", "dispatch", "focuswindow", "address:" + addrs[i % len(addrs)]], capture_output=True)


_GEOM = {}


def _geom():
    """gaps_in / gaps_out (top right bottom left), border and the work area per monitor."""
    if not _GEOM:
        css = lambda o: [int(v) for v in (hypr("getoption", o).get("custom") or "0").split()]
        four = lambda v: (v * 4)[:4] if len(v) == 1 else v + v[:4 - len(v)] if len(v) < 4 else v[:4]
        _GEOM["in"], _GEOM["out"] = four(css("general:gaps_in")), four(css("general:gaps_out"))
        _GEOM["border"] = hypr("getoption", "general:border_size").get("int", 0)
        _GEOM["area"] = {m["id"]: (m["x"] + m["reserved"][0], m["y"] + m["reserved"][1],
                                   m["x"] + m["width"] - m["reserved"][2], m["y"] + m["height"] - m["reserved"][3])
                         for m in hypr("monitors")}
    return _GEOM


def node_box(w):
    """The dwindle node box of a tiled window: its geometry plus border and gaps
    (gaps_out on a work-area edge, the side's gaps_in inside)."""
    g = _geom()
    ax0, ay0, ax1, ay1 = g["area"].get(w["monitor"], (0, 0, 1 << 30, 1 << 30))
    x0, y0 = w["at"]
    x1, y1 = x0 + w["size"][0], y0 + w["size"][1]
    bd, gi, go = g["border"], g["in"], g["out"]  # top right bottom left
    pad = lambda edge, i: bd + (go[i] if edge else gi[i])
    return (x0 - pad(abs(x0 - bd - go[3] - ax0) <= 1, 3), y0 - pad(abs(y0 - bd - go[0] - ay0) <= 1, 0),
            x1 + pad(abs(x1 + bd + go[1] - ax1) <= 1, 1), y1 + pad(abs(y1 + bd + go[2] - ay1) <= 1, 2))


def hypr_ratio(node):
    """Hyprland split ratio (0..2, size of the first half) of an internal node."""
    axis = node["axis"]
    a, b = [node_box(w) for w in leaves(node["children"][0])], [node_box(w) for w in leaves(node["children"][1])]
    lo = min(bx[axis] for bx in a + b)
    hi = max(bx[axis + 2] for bx in a + b)
    cut = min(bx[axis] for bx in b)
    return 2 * (cut - lo) / max(hi - lo, 1)


FENCE = {"left": (0, 1), "right": (0, 0), "top": (1, 1), "bottom": (1, 0)}  # handle -> (axis, side of the node)


def proxy(node, axis):
    """A window whose nearest `axis` split above it is the parent of `node`."""
    if "address" in node:
        return node
    if node["axis"] == axis:
        return None
    for c in node["children"]:
        w = proxy(c, axis)
        if w:
            return w
    return None


def resize(handle, dx, dy, active, clients):
    """bspc node -z HANDLE DX DY: move the window's HANDLE side by (DX, DY). A tiled
    window moves the fence on that side (its nearest ancestor split there); without
    one nothing happens. Hyprland's resize moves a window's nearest split instead, so
    it is applied to a window under that fence whose nearest split is the fence."""
    a = active["address"]
    if active["floating"]:
        x, y = (dx if handle == "left" else 0), (dy if handle == "top" else 0)
        w, h = {"left": (-dx, 0), "right": (dx, 0), "top": (0, -dy), "bottom": (0, dy)}[handle]
        batch = f"dispatch resizewindowpixel exact {active['size'][0] + w} {active['size'][1] + h},address:{a}"
        if x or y:
            batch += f";dispatch movewindowpixel exact {active['at'][0] + x} {active['at'][1] + y},address:{a}"
        subprocess.run(["hyprctl", "--batch", batch], capture_output=True)
        return
    ws = active["workspace"]["id"]
    wins = [c for c in clients if c["workspace"]["id"] == ws and c["mapped"] and not c["floating"] and not c["hidden"]]
    if len(wins) < 2:
        return
    relink_moved(STATE, wins)
    path = find_path(build(wins), a)
    axis, side = FENCE[handle]
    fence = next((path[i] for i in range(len(path) - 2, -1, -2)
                  if path[i]["axis"] == axis and path[i + 1] == side), None)
    if fence is None:
        return
    w = proxy(fence["children"][0], axis) or proxy(fence["children"][1], axis)
    if w is None:  # both sides split again along the axis: Hyprland cannot move this fence alone
        return
    d = (dx, 0) if axis == 0 else (0, dy)
    subprocess.run(["hyprctl", "dispatch", "--", "resizewindowpixel", f"{d[0]} {d[1]},address:{w['address']}"],
                   capture_output=True)


def rotate(active, clients):
    """bspc node @parent -R 90: rotate the focused window's parent subtree clockwise
    (bspwm rotate_tree_rec: every split flips; a top/bottom split first swaps its
    halves and takes ratio 1 - r). Hyprland only flips (togglesplit) or swaps
    (swapsplit) the split right above a window, so each split is reached through one
    of its own windows; a split whose two halves are both split again has none and
    is left as it is."""
    ws = active["workspace"]["id"]
    wins = [c for c in clients if c["workspace"]["id"] == ws and c["mapped"] and not c["floating"] and not c["hidden"]]
    if len(wins) < 2 or active["floating"]:
        return
    relink_moved(STATE, wins)
    path = find_path(build(wins), active["address"])
    if not path:
        return
    ops = []

    def walk(n):
        if "address" in n:
            return
        leaf = next((c for c in n["children"] if "address" in c), None)
        if leaf and n["axis"] is not None:
            focus = f"dispatch focuswindow address:{leaf['address']}"
            ops.append(focus)
            if n["axis"] == 1:  # top/bottom: swap halves, ratio 1 - r (Hyprland ratios run 0..2)
                r = hypr_ratio(n)
                ops.extend(["dispatch layoutmsg swapsplit", f"dispatch splitratio exact {2 - r:.4f}"])
            ops.append("dispatch layoutmsg togglesplit")
        for c in n["children"]:
            walk(c)

    walk(path[-2])
    ops.append(f"dispatch focuswindow address:{active['address']}")
    subprocess.run(["hyprctl", "--batch", ";".join(ops)], capture_output=True)


def spot(active, clients):
    """Where a tiled window sits in the tree, printed as "SIBLING DIR RATIO": the
    window it splits, its side (l/r/u/d) and the split's Hyprland ratio. bspwm keeps
    floating windows in the tree; node.sh puts a window back there when it is tiled
    again. When the sibling is itself split, its window nearest to us is taken."""
    ws = active["workspace"]["id"]
    wins = [c for c in clients if c["workspace"]["id"] == ws and c["mapped"] and not c["floating"] and not c["hidden"]]
    if len(wins) < 2:
        return
    relink_moved(STATE, wins)
    path = find_path(build(wins), active["address"])
    if not path or path[-2]["axis"] is None:
        return
    parent, idx = path[-2], path[-1]
    axis, sib = parent["axis"], parent["children"][1 - idx]
    cx, cy = (active["at"][i] + active["size"][i] / 2 for i in (0, 1))
    leaf = min(leaves(sib), key=lambda w: abs(w["at"][0] + w["size"][0] / 2 - cx) + abs(w["at"][1] + w["size"][1] / 2 - cy))
    d = ("l", "r") if axis == 0 else ("u", "d")
    print(leaf["address"], d[idx], f"{hypr_ratio(parent):.4f}")


def main():
    jump = sys.argv[1] if len(sys.argv) > 1 else ""
    active = hypr("activewindow") or {}
    addr = active.get("address")
    if not addr:
        return
    clients = hypr("clients")
    SPLITS[:] = load_splits()
    if jump == "spot":
        return spot(active, clients)
    if jump == "rotate":
        return rotate(active, clients)
    if jump == "resize":
        return resize(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), active, clients)
    if jump in ("next", "prev"):
        relink_moved(STATE, [c for c in clients if c["workspace"]["id"] == active["workspace"]["id"]
                             and c["mapped"] and not c["floating"] and not c["hidden"]])
        return cycle(jump, active, clients)
    if active.get("floating"):
        return
    ws = active["workspace"]["id"]
    wins = [c for c in clients if c["workspace"]["id"] == ws and c["mapped"]
            and not c["floating"] and not c["hidden"]]
    if len(wins) < 2:
        return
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
