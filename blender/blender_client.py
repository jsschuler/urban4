import asyncio
import json
import math
import queue
import threading

import bpy
import websockets


WS_URL = "ws://127.0.0.1:8765"
MATERIALS = {}
SNAPSHOTS = queue.Queue()

# Switch between "land_use", "land_rent", or "farm_surplus"
VISUALIZATION_MODE = "land_use"

LAND_USE_COLORS = {
    "empty":          (0.435, 0.498, 0.416, 1.0),  # muted gray-green  #6F7F6A
    "farm":           (0.859, 0.753, 0.439, 1.0),  # straw             #DBC070
    "central_market": (0.545, 0.184, 0.184, 1.0),  # dark brick        #8B2F2F
    "residential":    (0.290, 0.471, 0.659, 1.0),  # blue              #4A78A8
    "commercial":     (0.478, 0.310, 0.639, 1.0),  # purple            #7A4FA3
    "road":           (0.204, 0.204, 0.204, 1.0),  # dark gray         #343434
}


def material(name, color):
    if name not in MATERIALS:
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = color
        MATERIALS[name] = mat
    else:
        MATERIALS[name].diffuse_color = color
    return MATERIALS[name]


def clear_scene():
    for obj in list(bpy.context.scene.objects):
        if obj.name.startswith("lot_"):
            bpy.data.objects.remove(obj, do_unlink=True)


def _gradient_color(val, max_val):
    t = min(1.0, val / max(1e-6, max_val))
    r = 0.078 + 0.859 * t   # 20/255 → 219/255
    g = 0.078 + 0.753 * t   # 20/255 → 192/255
    b = 0.039 + 0.439 * t   # 10/255 → 112/255
    return (r, g, b, 1.0)


def lot_color(lot, mode, max_rent, max_surplus):
    if mode == "land_rent":
        if lot["land_use"] == "central_market":
            return LAND_USE_COLORS["central_market"]
        return _gradient_color(lot["land_rent"], max_rent)
    elif mode == "farm_surplus":
        if lot["land_use"] == "central_market":
            return LAND_USE_COLORS["central_market"]
        return _gradient_color(lot["farm_surplus"], max_surplus)
    else:
        return LAND_USE_COLORS.get(lot["land_use"], LAND_USE_COLORS["empty"])


def lot_height(lot):
    lu = lot["land_use"]
    if lu == "central_market":
        return 1.4
    elif lu == "farm":
        return max(0.1, lot["land_rent"] / 6.0)
    elif lu in ("residential", "commercial"):
        return max(0.2, lot.get("land_rent", 0.2))
    else:
        return 0.04


def make_lot(lot, scale, mode, max_rent, max_surplus):
    lu = lot["land_use"]
    if lu == "empty":
        # render as a thin slab so the grid is visible but clearly empty
        pass

    height = lot_height(lot)
    color  = lot_color(lot, mode, max_rent, max_surplus)
    mat_name = f"lot_{lu}_{mode}"

    bpy.ops.mesh.primitive_cube_add(
        size=1,
        location=(lot["x"] * scale, lot["y"] * scale, height / 2),
    )
    obj = bpy.context.object
    obj.name = f"lot_{lot['id']}"
    obj.dimensions = (scale * 0.92, scale * 0.92, height)
    obj.data.materials.append(material(mat_name, color))


def render_snapshot(payload):
    clear_scene()
    scale = payload.get("lot_scale", 2)
    mode  = VISUALIZATION_MODE

    lots = payload.get("lots", [])
    max_rent    = max((l["land_rent"]    for l in lots), default=1.0)
    max_surplus = max((l["farm_surplus"] for l in lots), default=1.0)

    for lot in lots:
        make_lot(lot, scale, mode, max_rent, max_surplus)

    bpy.context.view_layer.update()


async def listen():
    async with websockets.connect(WS_URL) as ws:
        async for msg in ws:
            payload = json.loads(msg)
            if payload.get("type") == "blender_snapshot":
                SNAPSHOTS.put(payload)


def network_thread():
    asyncio.run(listen())


def pump_snapshots():
    latest = None
    while True:
        try:
            latest = SNAPSHOTS.get_nowait()
        except queue.Empty:
            break
    if latest is not None:
        render_snapshot(latest)
    return 0.25


def start_client():
    thread = threading.Thread(target=network_thread, daemon=True)
    thread.start()
    bpy.app.timers.register(pump_snapshots)


if __name__ == "__main__":
    start_client()
