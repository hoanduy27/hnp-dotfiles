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
    tiles = tiled(ws, clients)
    relink_moved(STATE, tiles)
    order = leaves(build(tiles)) if tiles else []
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


RATIOS = os.path.join(STATE, "ratios.json")   # exact ratios set by rebuild(), by split


def split_key(node):
    return "|".join(",".join(sorted(w["address"] for w in leaves(c))) for c in node["children"]) + f"/{node['axis']}"


def hypr_ratio(node):
    """Hyprland split ratio (0..2, size of the first half) of an internal node.
    Measured from pixels; the exact value rebuild() set is used when it agrees
    within rounding, so repeated rebuilds do not drift."""
    axis = node["axis"]
    a, b = [node_box(w) for w in leaves(node["children"][0])], [node_box(w) for w in leaves(node["children"][1])]
    lo = min(bx[axis] for bx in a + b)
    hi = max(bx[axis + 2] for bx in a + b)
    cut = min(bx[axis] for bx in b)
    r = 2 * (cut - lo) / max(hi - lo, 1)
    try:
        with open(RATIOS) as f:
            known = json.load(f).get(split_key(node))
    except (OSError, ValueError):
        known = None
    if known is not None and abs(known - r) * (hi - lo) / 2 <= 1.5:
        return known
    nice = round(r / 2, 2) * 2   # bspwm ratios are mostly 2-decimal: 0.52, 1 - 0.52, presel 0.1..0.9
    if abs(nice - r) * (hi - lo) / 2 <= 1:
        return nice
    return r


def with_ratios(n):
    """Annotate every split of a rebuilt tree with its current Hyprland ratio."""
    if "address" not in n:
        n["ratio"] = hypr_ratio(n)
        for c in n["children"]:
            with_ratios(c)
    return n


def leftmost(n):
    return n if "address" in n else leftmost(n["children"][0])


def rebuild(tree, ws, focus, pre=(), first_here=False):
    """rebuild_tree() without the flash: the windows leave for a hidden workspace and
    come back, and each played its close / open animation (fade + slide), and every
    focus change on the way faded the inactive opacity. Those animations are off for
    the rebuild; windowsMove stays, so the windows still glide to their new places
    (rotate's transpose animation). The settings are put back exactly as they were,
    even if the rebuild fails."""
    saved = quiet_animations()
    try:
        rebuild_tree(tree, ws, focus, pre, first_here)
    finally:
        restore_animations(saved)


QUIET = ("windowsIn", "windowsOut", "fadeIn", "fadeOut", "fadeSwitch")


def quiet_animations():
    """Turn off the QUIET animations that are on; returns their settings."""
    try:
        out = subprocess.run(["hyprctl", "-j", "animations"], capture_output=True, text=True).stdout
        saved = [a for a in json.loads(out)[0] if a["name"] in QUIET and a["enabled"] and a["overridden"]]
    except (ValueError, OSError, IndexError, KeyError):
        return []
    if saved:
        subprocess.run(["hyprctl", "--batch", ";".join(f"keyword animation {a['name']},0" for a in saved)],
                       capture_output=True)
    return saved


def restore_animations(saved):
    if not saved:
        return
    ops = []
    for a in saved:
        spec = f"{a['name']},1,{a['speed']:g},{a['bezier']}" + (f",{a['style']}" if a["style"] else "")
        ops.append(f"keyword animation {spec}")
    subprocess.run(["hyprctl", "--batch", ";".join(ops)], capture_output=True)


def rebuild_tree(tree, ws, focus, pre=(), first_here=False):
    """Make the desktop's dwindle tree exactly `tree` (splits with "axis" and "ratio").

    Every binary tree can be grown top-down by splitting windows: a split is made by
    inserting its second half's first window next to the window standing for the
    whole split (its first window), on the right or below, then setting the ratio.
    All windows but the first leave for a hidden workspace and come back in that
    order, in one hyprctl batch. bspwmd.sh ignores the moves between the two events."""
    keep_float_rects([w["address"] for w in leaves(tree)])
    first = leftmost(tree)
    ops = ["dispatch event hnp-rebuild-start", *pre]
    # a maximized (monocle) or fullscreen window leaves that state while the tree is
    # remade and gets it back after: bspwm keeps it in the tree all along
    full = {c["address"]: c["fullscreen"] for c in hypr("clients") if c["fullscreen"]
            and c["address"] in {w["address"] for w in leaves(tree)}}
    for a in full:
        ops += [f"dispatch focuswindow address:{a}", "dispatch fullscreenstate 0 -1"]
    ops += [f"dispatch movetoworkspacesilent special:hnp-move,address:{w['address']}"
            for w in leaves(tree) if w is not first]
    sel = str(ws["id"]) if ws["id"] > 0 else "name:" + ws["name"]
    if first_here:   # the first window may be on another desktop (a drag across monitors)
        ops.append(f"dispatch movetoworkspacesilent {sel},address:{first['address']}")
    splits = []

    def place(n, rep):
        if "address" in n:
            return
        b = leftmost(n["children"][1])
        n["ratio"] = round(min(max(n["ratio"], 0.1), 1.9), 4)   # what Hyprland gets, and what is remembered
        ops.extend([f"dispatch focuswindow address:{rep['address']}",
                    "dispatch layoutmsg preselect " + ("r" if n["axis"] == 0 else "d"),
                    f"dispatch movetoworkspacesilent {sel},address:{b['address']}",
                    f"dispatch focuswindow address:{rep['address']}",
                    f"dispatch splitratio exact {n['ratio']}"])
        splits.append((b["address"], rep["address"]))
        place(n["children"][0], rep)
        place(n["children"][1], b)

    place(tree, first)
    for a, mode in full.items():
        if mode == 2:
            ops += [f"dispatch focuswindow address:{a}", "dispatch fullscreenstate 2 -1"]
    ops.append(f"dispatch focuswindow address:{focus}")
    if ws["id"] in monocle_ws() and full.get(focus, 0) != 2:
        ops.append("dispatch fullscreenstate 1 -1")   # monocle: the focused window maximized
    ops.append("dispatch event hnp-rebuild-end")
    subprocess.run(["hyprctl", "--batch", ";".join(ops)], capture_output=True)
    ratios = {}

    def remember(n):
        if "address" not in n:
            ratios[split_key(n)] = n["ratio"]
            for c in n["children"]:
                remember(c)

    remember(tree)
    try:
        with open(RATIOS) as f:
            old = json.load(f)
    except (OSError, ValueError):
        old = {}
    mine0 = {w["address"] for w in leaves(tree)}
    old = {k: v for k, v in old.items() if not set(k.split("/")[0].replace("|", ",").split(",")) & mine0}
    with open(RATIOS, "w") as f:
        json.dump({**old, **ratios}, f)
    # the split log now describes this tree: drop these windows' old pairs, add the new ones
    mine = {w["address"] for w in leaves(tree)}
    keep = [p for p in load_splits() if p[0] not in mine and p[1] not in mine]
    with open(os.path.join(STATE, "splits"), "w") as f:
        f.writelines(f"{x} {y}\n" for x, y in keep + splits)


FLOATRECT = os.path.join(STATE, "floatrect")   # bspwm floating_rectangle: "ADDR X Y W H"


def float_rects():
    try:
        with open(FLOATRECT) as f:
            return {l.split()[0]: l.split()[1:5] for l in f if len(l.split()) == 5}
    except OSError:
        return {}


def keep_float_rects(addrs):
    """Moving a window between workspaces makes Hyprland forget the size the app asked
    for (its floating size becomes the tiled one). bspwm floats a window at that size,
    centred on the monitor, until it is moved: read it now for windows that have no
    floating rectangle yet, by floating them for a moment."""
    known = float_rects()
    todo = [a for a in addrs if a not in known]
    if not todo:
        return
    subprocess.run(["hyprctl", "--batch", ";".join(["dispatch event hnp-rebuild-start"]
                    + [f"dispatch setfloating address:{a}" for a in todo])], capture_output=True)
    mons = {m["id"]: m for m in hypr("monitors")}
    with open(FLOATRECT, "a") as f:
        for c in hypr("clients"):
            if c["address"] in todo:
                m = mons.get(c["monitor"]) or next(iter(mons.values()))
                w, h = c["size"]
                f.write(f"{c['address']} {m['x'] + (m['width'] - w) // 2} {m['y'] + (m['height'] - h) // 2} {w} {h}\n")
    subprocess.run(["hyprctl", "--batch", ";".join([f"dispatch settiled address:{a}" for a in todo]
                    + ["dispatch event hnp-rebuild-end"])], capture_output=True)


def monocle_ws():
    try:
        with open(os.path.join(STATE, "monocle")) as f:
            return {int(l) for l in f if l.strip().lstrip("-").isdigit()}
    except OSError:
        return set()


def tiled(ws, clients):
    """The tiled windows of workspace id `ws`. A maximized (monocle) or fullscreen
    window reports the monitor's geometry, not its place in the tree: that place is
    the part of the work area the other windows leave free, as dwindle tiles it all."""
    wins = [dict(c) for c in clients if c["workspace"]["id"] == ws and c["mapped"]
            and not c["floating"] and not c["hidden"]]
    full = [w for w in wins if w["fullscreen"]]
    rest = [w for w in wins if not w["fullscreen"]]
    if len(full) != 1 or not rest:
        return wins
    g = _geom()
    w = full[0]
    ax0, ay0, ax1, ay1 = g["area"].get(w["monitor"], (0, 0, 1 << 30, 1 << 30))
    boxes = [node_box(c) for c in rest]
    xs = sorted({ax0, ax1, *[b[0] for b in boxes], *[b[2] for b in boxes]})
    ys = sorted({ay0, ay1, *[b[1] for b in boxes], *[b[3] for b in boxes]})
    free = [(x0, y0, x1, y1) for x0, x1 in zip(xs, xs[1:]) for y0, y1 in zip(ys, ys[1:])
            if x1 - x0 > 3 and y1 - y0 > 3 and ax0 <= x0 and x1 <= ax1 and ay0 <= y0 and y1 <= ay1
            and not any(b[0] <= (x0 + x1) / 2 < b[2] and b[1] <= (y0 + y1) / 2 < b[3] for b in boxes)]
    if not free:
        return wins
    h = (min(f[0] for f in free), min(f[1] for f in free), max(f[2] for f in free), max(f[3] for f in free))
    bd, gi, go = g["border"], g["in"], g["out"]
    pad = lambda edge, i: bd + (go[i] if edge else gi[i])
    x0 = h[0] + pad(abs(h[0] - ax0) <= 1, 3)
    y0 = h[1] + pad(abs(h[1] - ay0) <= 1, 0)
    x1 = h[2] - pad(abs(h[2] - ax1) <= 1, 1)
    y1 = h[3] - pad(abs(h[3] - ay1) <= 1, 2)
    w["at"], w["size"] = [x0, y0], [x1 - x0, y1 - y0]
    return wins


def can_rebuild(tree):
    def ok(n):
        return "address" in n or (n["axis"] is not None and all(ok(c) for c in n["children"]))
    return ok(tree)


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
    wins = tiled(ws, clients)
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
    if any(c["fullscreen"] for c in wins):
        w = None   # resizing next to a maximized window: rebuild with the new ratio
    if w is None:  # both halves split again along the axis: no window resizes this fence alone
        tree = with_ratios(path[0])
        bx = [node_box(l) for l in leaves(fence)]
        span = max(b[axis + 2] for b in bx) - min(b[axis] for b in bx)
        fence["ratio"] += 2 * (dx if axis == 0 else dy) / max(span, 1)
        if can_rebuild(tree):
            rebuild(tree, active["workspace"], a)
        return
    d = (dx, 0) if axis == 0 else (0, dy)
    subprocess.run(["hyprctl", "dispatch", "--", "resizewindowpixel", f"{d[0]} {d[1]},address:{w['address']}"],
                   capture_output=True)


def rotate(active, clients):
    """bspc node @parent -R 90: rotate the focused window's parent subtree clockwise,
    as bspwm's rotate_tree_rec: every split flips, and a top/bottom split first swaps
    its halves and takes ratio 1 - r. The rotated tree is then rebuilt exactly."""
    ws = active["workspace"]["id"]
    wins = tiled(ws, clients)
    if len(wins) < 2 or active["floating"]:
        return
    relink_moved(STATE, wins)
    tree = with_ratios(build(wins))
    path = find_path(tree, active["address"])
    if not path or not can_rebuild(tree):
        return

    def rot(n):
        if "address" in n:
            return
        if n["axis"] == 1:
            n["children"].reverse()
            n["ratio"] = 2 - n["ratio"]   # Hyprland ratios run 0..2: 1 - r
        n["axis"] = 1 - n["axis"]
        for c in n["children"]:
            rot(c)

    rot(path[-2])
    rebuild(tree, active["workspace"], active["address"])


def spot(active, clients):
    """Where a tiled window sits in the tree, printed as "SIBLING DIR RATIO": the
    window it splits, its side (l/r/u/d) and the split's Hyprland ratio. bspwm keeps
    floating windows in the tree; node.sh puts a window back there when it is tiled
    again. When the sibling is itself split, its window nearest to us is taken."""
    ws = active["workspace"]["id"]
    wins = tiled(ws, clients)
    if len(wins) < 2:
        return
    relink_moved(STATE, wins)
    active = next((w for w in wins if w["address"] == active["address"]), active)
    path = find_path(build(wins), active["address"])
    if not path or path[-2]["axis"] is None:
        return
    parent, idx = path[-2], path[-1]
    axis, sib = parent["axis"], parent["children"][1 - idx]
    cx, cy = (active["at"][i] + active["size"][i] / 2 for i in (0, 1))
    leaf = min(leaves(sib), key=lambda w: abs(w["at"][0] + w["size"][0] / 2 - cx) + abs(w["at"][1] + w["size"][1] / 2 - cy))
    d = ("l", "r") if axis == 0 else ("u", "d")
    print(leaf["address"], d[idx], f"{hypr_ratio(parent):.4f}", ",".join(w["address"] for w in leaves(sib)))


def retile(addr, side, ratio, group, active, clients):
    """Tile a floating window again, back beside
    the windows `group` it split before floating, on `side` with `ratio`: bspwm keeps
    floating windows in the tree. Only when those windows still form one subtree."""
    ws = active["workspace"]["id"]
    wins = [c for c in tiled(ws, clients) if c["address"] != addr]
    me = next((c for c in clients if c["address"] == addr), None)
    if not me or len(wins) < 2:
        return
    relink_moved(STATE, wins)
    tree = with_ratios(build(wins))
    want = set(group.split(","))

    def find(n, up=None, i=None):
        if {w["address"] for w in leaves(n)} == want:
            return n, up, i
        for j, c in enumerate(n.get("children", [])):
            r = find(c, n, j)
            if r:
                return r
        return None

    hit = find(tree)
    if not hit or not can_rebuild(tree):
        return
    node, up, i = hit
    kids = [me, node] if side in ("l", "u") else [node, me]
    split = {"children": kids, "axis": 0 if side in ("l", "r") else 1, "ratio": float(ratio)}
    if up is None:
        tree = split
    else:
        up["children"][i] = split
    rebuild(tree, active["workspace"], addr, pre=[f"dispatch settiled address:{addr}"])
    return True


def snapshot(clients):
    """The trees of the desktops shown on every monitor, taken when super goes down
    (node.sh snapshot): a super + drag starts from them."""
    out = []
    for m in hypr("monitors"):
        ws = m["activeWorkspace"]
        wins = tiled(ws["id"], clients)
        relink_moved(STATE, wins)
        tree = with_ratios(build(wins)) if wins else None
        focus = min(wins, key=lambda c: c["focusHistoryID"])["address"] if wins else None
        out.append({"monitor": m["id"], "rect": [m["x"], m["y"], m["x"] + m["width"], m["y"] + m["height"]],
                    "workspace": ws, "tree": tree, "focus": focus,
                    "fullscreen": any(c["fullscreen"] == 2 for c in wins),
                    "monocle": ws["id"] in monocle_ws()})
    print(json.dumps({"mons": out}))


def layout(tree, mon):
    """bspwm/dwindle node rectangles of a tree on its monitor: (x0, y0, x1, y1) per leaf."""
    g = _geom()
    ax0, ay0, ax1, ay1 = g["area"].get(mon, (0, 0, 1 << 30, 1 << 30))
    go = g["out"]
    boxes = {}

    def go_(n, r):
        if "address" in n:
            boxes[n["address"]] = r
            return
        x0, y0, x1, y1 = r
        if n["axis"] == 0:
            cut = x0 + (x1 - x0) * n["ratio"] / 2
            go_(n["children"][0], (x0, y0, cut, y1)); go_(n["children"][1], (cut, y0, x1, y1))
        else:
            cut = y0 + (y1 - y0) * n["ratio"] / 2
            go_(n["children"][0], (x0, y0, x1, cut)); go_(n["children"][1], (x0, cut, x1, y1))

    if tree:
        go_(tree, (ax0 + go[3], ay0 + go[0], ax1 - go[1], ay1 - go[2]))
    return boxes


def detach(tree, addr):
    """bspwm remove_node: the window's sibling takes the place of their parent."""
    if tree is None or "address" in tree:
        return None if tree and tree["address"] == addr else tree
    path = find_path(tree, addr)
    if not path:
        return tree
    parent, i = path[-2], path[-1]
    sib = parent["children"][1 - i]
    if len(path) == 2:
        return sib
    gp, j = path[-4], path[-3]
    gp["children"][j] = sib
    return tree


def attach(tree, mon, focus, me):
    """bspwm insert_node beside the desktop's focus: automatic_scheme longest_side,
    initial_polarity second_child, split_ratio."""
    if tree is None:
        return me
    boxes = layout(tree, mon)
    if focus not in boxes:
        focus = leftmost(tree)["address"]
    box, path = boxes[focus], find_path(tree, focus)
    leaf = next(w for w in leaves(tree) if w["address"] == focus)
    ratio = float(hypr("getoption", "dwindle:default_split_ratio").get("float", 1.0))
    split = {"children": [leaf, me], "axis": 0 if box[2] - box[0] > box[3] - box[1] else 1, "ratio": ratio}
    if path == ():
        return split
    path[-2]["children"][path[-1]] = split
    return tree


def dropswap(addr, clients):
    """bspwm move_client for a tiled window: while button 1 is held, the window swaps with
    each tiled window the pointer goes over on its monitor; when the pointer reaches
    another monitor, the window moves to the desktop shown there (beside its focus,
    focus following) and goes on swapping there. Replayed on the trees from before the
    drag over the recorded pointer path, then rebuilt."""
    try:
        with open(os.path.join(STATE, "drag.tree")) as f:
            mons = {m["monitor"]: m for m in json.load(f)["mons"]}
        with open(os.path.join(STATE, "drag.path")) as f:
            lines = [l.split() for l in f]
        path = [tuple(map(int, l)) for l in lines if len(l) == 2]   # recorded from the drag start
    except (OSError, ValueError, KeyError):
        return True
    start = next((m for m in mons.values() if m["tree"] and addr in {w["address"] for w in leaves(m["tree"])}), None)
    if start is None or not path:
        return True
    for m in mons.values():   # the snapshot must still describe the desktops (the dragged window aside)
        now = {c["address"] for c in clients if c["workspace"]["id"] == m["workspace"]["id"] and c["mapped"]
               and not c["floating"] and not c["hidden"]} - {addr}
        want = {w["address"] for w in leaves(m["tree"])} - {addr} if m["tree"] else set()
        if now != want:
            return True   # out of date: keep Hyprland's drop
    hist = {c["address"]: c["focusHistoryID"] for c in clients}
    cur, touched = start["monitor"], [start["monitor"]]
    me = next(w for w in leaves(start["tree"]) if w["address"] == addr)
    for x, y in path:
        pm = next((m for m in mons.values() if m["rect"][0] <= x < m["rect"][2] and m["rect"][1] <= y < m["rect"][3]), None)
        if pm is None:
            continue
        if pm["monitor"] == cur:
            if pm["fullscreen"]:
                continue   # over a fullscreen window: not tiled, nothing happens
            if pm.get("monocle"):
                hit = pm["focus"]   # every window fills the desktop; the focused one is on top
            else:
                boxes = layout(mons[cur]["tree"], cur)
                hit = next((a for a, b in boxes.items() if b[0] + 2 <= x < b[2] - 2 and b[1] + 2 <= y < b[3] - 2), None)
            if hit is None or hit == addr:
                continue
            for w in leaves(mons[cur]["tree"]):   # swap_nodes
                if w["address"] == hit:
                    w["address"] = addr
                elif w["address"] == addr:
                    w["address"] = hit
            continue
        old = mons[cur]
        old["tree"] = detach(old["tree"], addr)
        rest = [w["address"] for w in leaves(old["tree"])] if old["tree"] else []
        old["focus"] = min(rest, key=lambda a: hist.get(a, 1 << 30)) if rest else None
        pm["tree"] = attach(pm["tree"], pm["monitor"], pm["focus"], {"address": addr})
        pm["focus"], cur = addr, pm["monitor"]
        if cur not in touched:
            touched.append(cur)
    if cur == start["monitor"] and len(touched) == 1:
        rebuild(start["tree"], next(c for c in clients if c["address"] == addr)["workspace"], addr)
        return True
    for mid in sorted(touched, key=lambda t: t == cur):   # the monitor focus ends on goes last
        m = mons[mid]
        if m["tree"] is None:
            continue
        if not can_rebuild(m["tree"]):
            return False
        rebuild(m["tree"], m["workspace"], addr if mid == cur else m["focus"], first_here=True)
    return True


def main():
    jump = sys.argv[1] if len(sys.argv) > 1 else ""
    SPLITS[:] = load_splits()
    if jump == "snapshot":
        return snapshot(hypr("clients"))
    if jump == "dropswap":
        sys.exit(0 if dropswap(sys.argv[2], hypr("clients")) else 1)
    active = hypr("activewindow") or {}
    addr = active.get("address")
    if not addr:
        return
    clients = hypr("clients")
    if jump == "keep-float-rects":
        return keep_float_rects(sys.argv[2:])
    if jump == "retile":
        sys.exit(0 if retile(*sys.argv[2:6], active, clients) else 1)
    if jump == "spot":
        return spot(active, clients)
    if jump == "rotate":
        return rotate(active, clients)
    if jump == "resize":
        return resize(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), active, clients)
    if jump in ("next", "prev"):
        return cycle(jump, active, clients)
    if active.get("floating"):
        return
    ws = active["workspace"]["id"]
    wins = tiled(ws, clients)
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
    if len(sys.argv) > 1 and sys.argv[1] in ("rotate", "resize", "retile"):
        # the layout changed: a super + drag that follows starts from the new tree
        subprocess.run([os.path.abspath(__file__).replace("tree.py", "node.sh"), "snapshot"])
