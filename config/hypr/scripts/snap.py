#!/usr/bin/env python3
"""Edge snap for floating windows (Windows / GNOME), the watcher behind snap.sh.

Drag a floating window to a screen edge and a preview (Quickshell SnapPreview.qml) shows
where it goes; release to snap:
    left / right edge   left / right half      top edge      maximize (work area)
    corners             quarters                bottom edge   nothing
An edge shared with another monitor is for crossing over, not snapping. A snapped
window dragged away gets its size from before the snap back.

Hyprland raises no event for a move, so this polls while the button is down: the
focused window and the pointer, read straight from Hyprland's socket (about a
millisecond, read close together). A tiled window that is dragged floats meanwhile:
only windows already floating when the watcher started (super or the button went
down) snap, so a tiled drag is left to Hyprland. Monitor sizes are logical (divided
by the scale, rotated ones swapped), so the zones fit any resolution, aspect ratio
or scale; EDGE and the other px values are pointer distances in those units.
"""
import json
import os
import socket
import sys
import time

RUNTIME = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
STATE = os.path.join(RUNTIME, "hnp-bspwm")
J = os.path.join(STATE, "snap.json")       # current preview: {"monitor","x","y","w","h"}
RUN = os.path.join(STATE, "snap.run")      # watcher pid
STOP = os.path.join(STATE, "snap.stop")    # the button went up
SAVED = os.path.join(STATE, "snap.saved")  # "ADDR W H": size before a snap
MOVING = os.path.join(STATE, "snap.moving")
SOCK = os.path.join(RUNTIME, "hypr", os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", ""), ".socket.sock")
EDGE = 8          # px from the monitor edge that count as "at the edge"
CORNER = 0.12     # fraction of the edge, from a corner, that makes a quarter
POLL = 0.015
NO_DRAG = 10      # s: no drag started (super held without one)
MAX = 120         # s


def hypr(cmd):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.connect(SOCK)
        s.sendall(cmd.encode())
        out = b""
        while chunk := s.recv(65536):
            out += chunk
    return out.decode()


def hj(cmd):
    try:
        return json.loads(hypr("j/" + cmd))
    except (json.JSONDecodeError, OSError):
        return {}


def zone(px, py, mons, pad):
    """The snap rectangle (inside the border) for the pointer at px, py, or None."""
    def open_at(x, y):
        return not any(m["x"] <= x < m["x"] + m["w"] and m["y"] <= y < m["y"] + m["h"] for m in mons)
    for m in mons:
        if not (m["x"] <= px < m["x"] + m["w"] and m["y"] <= py < m["y"] + m["h"]):
            continue
        L = px - m["x"] < EDGE and open_at(m["x"] - 1, py)
        R = m["x"] + m["w"] - px <= EDGE and open_at(m["x"] + m["w"], py)
        T = py - m["y"] < EDGE and open_at(px, m["y"] - 1)
        nt, nb = py - m["y"] < m["h"] * CORNER, m["y"] + m["h"] - py <= m["h"] * CORNER
        nl, nr = px - m["x"] < m["w"] * CORNER, m["x"] + m["w"] - px <= m["w"] * CORNER
        if (L and nt) or (T and nl):  f = (0, 0, .5, .5)
        elif (R and nt) or (T and nr): f = (.5, 0, .5, .5)
        elif L and nb:                 f = (0, .5, .5, .5)
        elif R and nb:                 f = (.5, .5, .5, .5)
        elif L:                        f = (0, 0, .5, 1)
        elif R:                        f = (.5, 0, .5, 1)
        elif T:                        f = (0, 0, 1, 1)
        else:
            return None
        wx, wy, ww, wh = m["wx"], m["wy"], m["ww"], m["wh"]
        return {"monitor": m["name"], "x": int(wx + ww * f[0] + pad), "y": int(wy + wh * f[1] + pad),
                "w": int(ww * f[2] - 2 * pad), "h": int(wh * f[3] - 2 * pad)}
    return None


def write_preview(z):
    if z is None:
        try: os.remove(J)
        except FileNotFoundError: pass
        return
    with open(J + ".tmp", "w") as f:
        json.dump(z, f)
    os.replace(J + ".tmp", J)


def main():
    os.makedirs(STATE, exist_ok=True)
    try:   # one watcher at a time
        pid = int(open(RUN).read())
        os.kill(pid, 0)
        return
    except (OSError, ValueError):
        pass
    with open(RUN, "w") as f:
        f.write(str(os.getpid()))
    for p in (STOP, J):
        try: os.remove(p)
        except FileNotFoundError: pass

    floating = {c["address"] for c in hj("clients") if c.get("floating")}
    mons = []
    for m in hj("monitors"):
        s = m.get("scale", 1) or 1
        w, h = round(m["width"] / s), round(m["height"] / s)
        if m.get("transform", 0) % 2:
            w, h = h, w
        r = m["reserved"]
        mons.append({"name": m["name"], "x": m["x"], "y": m["y"], "w": w, "h": h,
                     "wx": m["x"] + r[0], "wy": m["y"] + r[1], "ww": w - r[0] - r[2], "wh": h - r[1] - r[3]})
    gap = str(hj("getoption general:gaps_out").get("custom", "0")).split()
    pad = int(float(gap[0]) if gap else 0) + int(hj("getoption general:border_size").get("int", 0))

    t0 = time.monotonic()
    addr, last, cur = None, None, None
    moving = False
    while not os.path.exists(STOP):
        now = time.monotonic() - t0
        if (not moving and now > NO_DRAG) or now > MAX:
            return
        if not moving:
            w, c = hj("activewindow"), hj("cursorpos")
            if w and c and w.get("floating") and not w.get("fullscreen") and w.get("address") in floating:
                pos, size, cpos = tuple(w["at"]), tuple(w["size"]), (c["x"], c["y"])
                if last and last[0] == w["address"] and pos != last[1] and size == last[2]:
                    # the window moved with the pointer (keeps its offset): a drag; its
                    # size stays (dragging the left / top border also moves it, but resizes)
                    if abs((pos[0] - cpos[0]) - (last[1][0] - last[3][0])) <= 2 and \
                       abs((pos[1] - cpos[1]) - (last[1][1] - last[3][1])) <= 2:
                        moving, addr = True, w["address"]
                        open(MOVING, "w").close()
                last = (w["address"], pos, size, cpos)
        if moving:
            c = hj("cursorpos")
            if c:
                z = zone(c["x"], c["y"], mons, pad)
                if z != cur:
                    cur = z
                    write_preview(z)
        time.sleep(POLL)

    if not moving:
        return
    time.sleep(0.05)      # let Hyprland end its own move first
    saved = {}
    try:
        for line in open(SAVED):
            a, w, h = line.split()
            saved[a] = (int(w), int(h))
    except FileNotFoundError:
        pass
    if cur:
        if addr not in saved:      # the size from before the first snap, for later
            c = next((c for c in hj("clients") if c["address"] == addr), None)
            if c:
                saved[addr] = tuple(c["size"])
        hypr(f"[[BATCH]]dispatch resizewindowpixel exact {cur['w']} {cur['h']},address:{addr};"
             f"dispatch movewindowpixel exact {cur['x']} {cur['y']},address:{addr}")
    elif addr in saved:
        # dragged off a snap: its old size back, still under the pointer
        sw, sh = saved.pop(addr)
        c = hj("cursorpos")
        hypr(f"[[BATCH]]dispatch resizewindowpixel exact {sw} {sh},address:{addr};"
             f"dispatch movewindowpixel exact {c['x'] - sw // 2} {c['y'] - 12},address:{addr}")
    with open(SAVED + ".tmp", "w") as f:
        f.writelines(f"{a} {w} {h}\n" for a, (w, h) in saved.items())
    os.replace(SAVED + ".tmp", SAVED)


if __name__ == "__main__":
    try:
        main()
    finally:
        try:
            if open(RUN).read().strip() == str(os.getpid()):
                for p in (RUN, STOP, J, MOVING):
                    try: os.remove(p)
                    except FileNotFoundError: pass
        except FileNotFoundError:
            pass
    sys.exit(0)
