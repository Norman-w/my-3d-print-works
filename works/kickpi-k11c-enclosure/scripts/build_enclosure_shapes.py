#!/usr/bin/env python3
"""
从单一参数源 (docs/board-reference.json + params/enclosure-params.json) 生成
Norman Device Design Studio 受控 Shape v1 JSON，并通过官方 MCP HTTP 接口
重放创建/更新所有语义对象、零件几何、装配与装配工序步骤。

严禁绕过 MCP 直接写入 .scad、.ndds/object-registry.json 或 SQLite。
"""
# ===== 分区：导入/依赖 =====
from __future__ import annotations

import argparse
import json
import math
import urllib.request
from pathlib import Path
from typing import Any

# ===== 分区：常量/配置 =====
PROJECT_ROOT = Path(__file__).resolve().parents[1]
BOARD_REF_PATH = PROJECT_ROOT / "docs" / "board-reference.json"
PARAMS_PATH = PROJECT_ROOT / "params" / "enclosure-params.json"
DEFAULT_MCP_URL = "http://127.0.0.1:45679/mcp"
EPS = 0.2


# ===== 分区：模型/类型 =====
def pt2(x: float, y: float) -> dict[str, float]:
    return {"x": round(x, 4), "y": round(y, 4)}


def pt3(x: float, y: float, z: float) -> dict[str, float]:
    return {"x": round(x, 4), "y": round(y, 4), "z": round(z, 4)}


def box(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> dict[str, Any]:
    return {
        "kind": "box",
        "origin": pt3(x0, y0, z0),
        "width": round(x1 - x0, 4),
        "depth": round(y1 - y0, 4),
        "height": round(z1 - z0, 4),
    }


def cyl(cx: float, cy: float, z0: float, z1: float, r: float, facets: int = 40) -> dict[str, Any]:
    return {
        "kind": "cylinder",
        "origin": pt3(cx, cy, z0),
        "radius": round(r, 4),
        "height": round(z1 - z0, 4),
        "facets": facets,
    }


def capsule_z(ax: float, ay: float, bx: float, by: float, z0: float, z1: float, r: float, facets: int = 32) -> dict[str, Any]:
    return {
        "kind": "capsule",
        "centerA": pt2(ax, ay),
        "centerB": pt2(bx, by),
        "radius": round(r, 4),
        "height": round(z1 - z0, 4),
        "z": round(z0, 4),
        "facets": facets,
    }


def rounded_rect_poly(x0: float, y0: float, x1: float, y1: float, r: float, segs: int = 10) -> list[dict[str, float]]:
    r = min(r, (x1 - x0) / 2.0 - 0.01, (y1 - y0) / 2.0 - 0.01)
    corners = [
        (x1 - r, y0 + r, -90.0, 0.0),
        (x1 - r, y1 - r, 0.0, 90.0),
        (x0 + r, y1 - r, 90.0, 180.0),
        (x0 + r, y0 + r, 180.0, 270.0),
    ]
    pts: list[dict[str, float]] = []
    for cx, cy, a0, a1 in corners:
        for i in range(segs + 1):
            ang = math.radians(a0 + (a1 - a0) * i / segs)
            pts.append(pt2(cx + r * math.cos(ang), cy + r * math.sin(ang)))
    return pts


def hex_poly(cx: float, cy: float, width_af: float, extend_dir: float | None = None, extend_len: float = 0.0) -> list[dict[str, float]]:
    # 平边沿 Y 方向（±Y 留出更厚实体壁），顶点沿 ±X 方向插入
    r = width_af / math.sqrt(3.0)
    half_y = width_af / 2.0
    if extend_dir is None:
        return [pt2(cx + r * math.cos(math.radians(60 * i)), cy + r * math.sin(math.radians(60 * i))) for i in range(6)]
    # 沿 +X (extend_dir > 0) 或 -X (extend_dir < 0) 拉伸成带六角锁止头的侧插螺母槽
    if extend_dir > 0:
        x_end = cx + extend_len
        return [
            pt2(cx - r, cy),
            pt2(cx - r / 2.0, cy - half_y),
            pt2(x_end, cy - half_y),
            pt2(x_end, cy + half_y),
            pt2(cx - r / 2.0, cy + half_y),
        ]
    x_end = cx - extend_len
    return [
        pt2(x_end, cy - half_y),
        pt2(cx + r / 2.0, cy - half_y),
        pt2(cx + r, cy),
        pt2(cx + r / 2.0, cy + half_y),
        pt2(x_end, cy + half_y),
    ]


def poly_z(verts: list[dict[str, float]], z0: float, z1: float) -> dict[str, Any]:
    return {"kind": "polygon", "vertices": verts, "z": round(z0, 4), "height": round(z1 - z0, 4)}


def union(ops: list[dict[str, Any]]) -> dict[str, Any]:
    return ops[0] if len(ops) == 1 else {"kind": "boolean", "operation": "union", "operands": ops}


def diff(base: dict[str, Any], cuts: list[dict[str, Any]]) -> dict[str, Any]:
    return base if not cuts else {"kind": "boolean", "operation": "difference", "operands": [base, *cuts]}


def wrap_doc(shape_id: str, module_name: str, definition: dict[str, Any], provenance: dict[str, Any]) -> dict[str, Any]:
    return {
        "schemaVersion": 1,
        "shapeId": shape_id,
        "units": "mm",
        "moduleName": module_name,
        "definition": definition,
        "provenance": provenance,
    }


# ===== 分区：私有成员 =====
class _McpClient:
    """最小 Streamable HTTP JSON-RPC MCP 客户端。"""

    def __init__(self, url: str) -> None:
        self._url = url
        self._session_id: str | None = None
        self._next_id = 1
        self._initialize()

    def _post(self, payload: dict[str, Any]) -> dict[str, Any]:
        headers = {
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
        }
        if self._session_id:
            headers["Mcp-Session-Id"] = self._session_id
        req = urllib.request.Request(
            self._url,
            data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
            headers=headers,
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=180) as resp:
            sid = resp.headers.get("Mcp-Session-Id")
            if sid:
                self._session_id = sid
            body = resp.read().decode("utf-8")
        if not body.strip():
            return {}
        if body.lstrip().startswith("{"):
            return json.loads(body)
        for line in body.splitlines():
            if line.startswith("data:"):
                data = line[5:].strip()
                if data:
                    return json.loads(data)
        raise RuntimeError(f"无法解析 MCP 响应：{body[:300]}")

    def _initialize(self) -> None:
        self._post({
            "jsonrpc": "2.0",
            "id": self._next_id,
            "method": "initialize",
            "params": {
                "protocolVersion": "2025-03-26",
                "capabilities": {},
                "clientInfo": {"name": "k11c-enclosure-replay", "version": "1.0.0"},
            },
        })
        self._next_id += 1
        self._post({"jsonrpc": "2.0", "method": "notifications/initialized", "params": {}})

    def call(self, name: str, arguments: dict[str, Any]) -> Any:
        call_id = self._next_id
        self._next_id += 1
        resp = self._post({
            "jsonrpc": "2.0",
            "id": call_id,
            "method": "tools/call",
            "params": {"name": name, "arguments": arguments},
        })
        if "error" in resp:
            raise RuntimeError(f"MCP 工具 {name} 报错: {resp['error']}")
        result = resp.get("result", {})
        if result.get("isError"):
            raise RuntimeError(f"MCP 工具 {name} 返回错误: {result}")
        content = result.get("content", [])
        if content and content[0].get("type") == "text":
            txt = content[0]["text"]
            try:
                return json.loads(txt)
            except json.JSONDecodeError:
                return txt
        return result


# ===== 分区：业务逻辑 =====
def compute_bounds(board: dict[str, Any], params: dict[str, Any]) -> dict[str, float]:
    s = params["shell"]
    pcb_w = float(board["pcb"]["widthX"])
    pcb_l = float(board["pcb"]["lengthY"])
    ix0 = -float(s["pcbGapX"])
    ix1 = pcb_w + float(s["pcbGapX"])
    iy0 = -float(s["pcbGapYFront"])
    iy1 = pcb_l + float(s["pcbGapYBack"])
    wall = float(s["wall"])
    ox0 = ix0 - wall
    ox1 = ix1 + wall
    oy0 = iy0 - wall
    oy1 = iy1 + wall
    z_floor_in = -float(s["bottomClearance"])
    z_floor_out = z_floor_in - float(s["floor"])
    z_part = float(s["partingPlaneZ"])
    z_ceil_in = z_part + float(s["topClearance"])
    z_lid_out = z_ceil_in + float(s["lid"])
    return {
        "pcb_w": pcb_w, "pcb_l": pcb_l, "pcb_t": float(s["pcbThickness"]),
        "ix0": ix0, "ix1": ix1, "iy0": iy0, "iy1": iy1,
        "ox0": ox0, "ox1": ox1, "oy0": oy0, "oy1": oy1,
        "z_floor_out": z_floor_out, "z_floor_in": z_floor_in,
        "z_part": z_part, "z_ceil_in": z_ceil_in, "z_lid_out": z_lid_out,
        "wall": wall, "ir": float(s["innerCornerRadius"]), "or": float(s["outerCornerRadius"]),
        "segs": int(s["arcSegments"]),
    }


def _alignment_lips(b: dict[str, float], params: dict[str, Any]) -> list[dict[str, Any]]:
    # 内插式定位唇边（0.2 mm 配合间隙）：
    # 立在底壳内壁内侧 0.2 mm 处，直插进顶盖完整 2.4 mm 实心内壁，顶盖零开槽、零薄皮！
    lip = params["alignmentLip"]
    lw = float(lip["width"])
    lh = float(lip["height"])
    clr = float(lip["clearance"])
    z0 = b["z_part"] - 0.6
    z1 = b["z_part"] + lh
    # 根部（Z <= parting plane）加宽连入底壳侧壁，保证层间强度
    r0 = b["z_part"] - 1.2
    r1 = b["z_part"] + 0.0
    segs = [
        # (x0_lip, y0_lip, x1_lip, y1_lip, x0_root, y0_root, x1_root, y1_root)
        # 左上角 (-X)
        (b["ix0"] + clr, 4.0, b["ix0"] + clr + lw, 14.0, b["ix0"] - 0.5, 4.0, b["ix0"] + clr + lw, 14.0),
        # 左下角 (-X)
        (b["ix0"] + clr, 68.0, b["ix0"] + clr + lw, 74.5, b["ix0"] - 0.5, 68.0, b["ix0"] + clr + lw, 74.5),
        # 右上角 (+X)
        (b["ix1"] - clr - lw, 4.0, b["ix1"] - clr, 6.2, b["ix1"] - clr - lw, 4.0, b["ix1"] + 0.5, 6.2),
        # 右下角 (+X)
        (b["ix1"] - clr - lw, 68.0, b["ix1"] - clr, 74.5, b["ix1"] - clr - lw, 68.0, b["ix1"] + 0.5, 74.5),
        # 后侧左/右 (+Y)
        (0.5, b["iy1"] - clr - lw, 4.8, b["iy1"] - clr, 0.5, b["iy1"] - clr - lw, 4.8, b["iy1"] + 0.5),
        (92.0, b["iy1"] - clr - lw, 109.5, b["iy1"] - clr, 92.0, b["iy1"] - clr - lw, 109.5, b["iy1"] + 0.5),
    ]
    ops: list[dict[str, Any]] = []
    for x0, y0, x1, y1, rx0, ry0, rx1, ry1 in segs:
        ops.append(box(x0, y0, z0, x1, y1, z1))
        ops.append(box(rx0, ry0, r0, rx1, ry1, r1))
    return ops


def build_bottom_shell_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    f = params["caseFasteners"]
    st = params["pcbStandoffs"]
    op = params["openings"]
    cool = params["cooling"]

    outer_body = poly_z(rounded_rect_poly(b["ox0"], b["oy0"], b["ox1"], b["oy1"], b["or"], b["segs"]), b["z_floor_out"], b["z_part"])
    lugs = []
    for lx, ly in f["lugCentersXY"]:
        anchor_x = b["ox0"] + 1.8 if lx < 0 else b["ox1"] - 1.8
        lugs.append(capsule_z(lx, ly, anchor_x, ly, b["z_floor_out"], b["z_part"], float(f["lugRadius"]), 36))

    solid_shell = union([outer_body, *lugs])
    inner_cavity = poly_z(rounded_rect_poly(b["ix0"], b["iy0"], b["ix1"], b["iy1"], b["ir"], b["segs"]), b["z_floor_in"], b["z_part"] + 0.5)

    # 先挖空内腔，再加回 4 根 PCB 四角支撑柱与角落止口唇边
    shelled = diff(solid_shell, [inner_cavity])
    standoffs = [
        cyl(hx, hy, b["z_floor_in"] - 0.1, 0.0, float(st["outerDiameter"]) / 2.0, 40)
        for hx, hy in board["pcb"]["mountingHoleCentersXY"]
    ]
    lips = _alignment_lips(b, params)
    with_features = union([shelled, *standoffs, *lips])

    cuts: list[dict[str, Any]] = []
    # 4 颗 PCB 定位底孔（盲孔，不穿破底板，兼容 M2.5/M3 确认）
    for hx, hy in board["pcb"]["mountingHoleCentersXY"]:
        cuts.append(cyl(hx, hy, -float(st["boreDepth"]), 0.2, float(st["pilotBoreDiameter"]) / 2.0, 28))

    # 4 个外耳 M3 过孔 + 底面沉头孔（从底面向内锁紧，螺钉头完全沉入底面）
    cb_r = float(f["counterboreDiameter"]) / 2.0
    cb_d = float(f["counterboreDepth"])
    for lx, ly in f["lugCentersXY"]:
        cuts.append(cyl(lx, ly, b["z_floor_out"] - EPS, b["z_part"] + EPS, float(f["screwClearanceDiameter"]) / 2.0, 32))
        cuts.append(cyl(lx, ly, b["z_floor_out"] - EPS, b["z_floor_out"] + cb_d, cb_r, 36))

    # 左侧 MIPI CSI（背面 FPC）+ 顶面各端口避让 U 槽
    mipi = op["leftMipiAndCsi"]
    cuts.append(box(b["ox0"] - EPS, mipi["yMin"], mipi["zMin"], b["ix0"] + EPS, mipi["yMax"], b["z_part"] + EPS))
    for key in ("frontMainIoLeftBay", "frontMainIoRightBay"):
        o = op[key]
        cuts.append(box(o["xMin"], b["oy0"] - EPS, o["zMin"], o["xMax"], b["iy0"] + EPS, b["z_part"] + EPS))
    tf = op["leftTfCard"]
    cuts.append(box(b["ox0"] - EPS, tf["yMin"], tf["zMin"], b["ix0"] + EPS, tf["yMax"], b["z_part"] + EPS))
    bt = op["rightButtons"]
    cuts.append(box(b["ix1"] - EPS, bt["yMin"], bt["zMin"], b["ox1"] + EPS, bt["yMax"], b["z_part"] + EPS))
    wf = op["rightWifiAntenna"]
    cuts.append(box(b["ix1"] - EPS, wf["yMin"], wf["zMin"], b["ox1"] + EPS, wf["yMax"], b["z_part"] + EPS))

    # 底部散热进风槽（避开四角支撑柱）
    sw = float(cool["slotWidthBottom"])
    sp = float(cool["slotPitchBottom"])
    x = 24.0
    while x <= 88.0:
        cuts.append(capsule_z(x, 20.0, x, 56.0, b["z_floor_out"] - EPS, b["z_floor_in"] + EPS, sw / 2.0, 20))
        x += sp

    # 底面保持纯平无桥接，确保 PEI 首层附着稳定；用户可在四角直接贴装 Ø8~10mm 硅胶脚垫。

    # 底壳在分型面以下侧壁开低位辅助进风槽，平放桌面也能形成下进上出/侧排风道
    for y_slot in (10.5, 42.5, 47.0):
        cuts.append(box(b["ox0"] - EPS, y_slot - 1.1, b["z_floor_in"] + 1.0, b["ix0"] + EPS, y_slot + 1.1, b["z_part"] - 1.2))
    for y_slot in (28.0, 32.5, 37.0, 41.5):
        cuts.append(box(b["ix1"] - EPS, y_slot - 1.1, b["z_floor_in"] + 1.0, b["ox1"] + EPS, y_slot + 1.1, b["z_part"] - 1.2))

    return wrap_doc(
        "k11c_bottom_shell_v1",
        "k11c_bottom_shell",
        diff(with_features, cuts),
        {"source": "params/enclosure-params.json", "revision": "v1.1", "role": "printable-owned"},
    )


def build_top_lid_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    f = params["caseFasteners"]
    st = params["pcbStandoffs"]
    op = params["openings"]
    cool = params["cooling"]

    outer_body = poly_z(rounded_rect_poly(b["ox0"], b["oy0"], b["ox1"], b["oy1"], b["or"], b["segs"]), b["z_part"], b["z_lid_out"])
    lugs = []
    for lx, ly in f["lugCentersXY"]:
        anchor_x = b["ox0"] + 1.8 if lx < 0 else b["ox1"] - 1.8
        lugs.append(capsule_z(lx, ly, anchor_x, ly, b["z_part"], b["z_lid_out"], float(f["lugRadius"]), 36))

    solid_lid = union([outer_body, *lugs])
    inner_cavity = poly_z(rounded_rect_poly(b["ix0"], b["iy0"], b["ix1"], b["iy1"], b["ir"], b["segs"]), b["z_part"] - 0.5, b["z_ceil_in"])

    shelled = diff(solid_lid, [inner_cavity])
    # 4 根 PCB 四角防脱压紧止挡柱（停在 Z=3.8mm，为潜在圆头螺钉保留 2.2mm 空间）
    # 仅贴四角空区，避免触碰 DC/RJ45/GPIO/WiFi 元件
    stops = [
        cyl(hx, hy, float(st["lidStopBottomZ"]), b["z_ceil_in"] + 0.1, float(st["lidStopOuterDiameter"]) / 2.0, 32)
        for hx, hy in board["pcb"]["mountingHoleCentersXY"]
    ]
    with_features = union([shelled, *stops])

    cuts: list[dict[str, Any]] = []
    # 顶盖保留完整 2.4 mm 实心内壁，直接套接底壳内插定位唇边（0.2 mm 间隙）

    # 4 个外耳 M3 过孔 + 侧插式 M3 DIN934 六角螺母防转槽
    nut_z0 = float(f["nutPocketBottomZ"])
    nut_z1 = nut_z0 + float(f["nutPocketHeight"])
    for lx, ly in f["lugCentersXY"]:
        cuts.append(cyl(lx, ly, b["z_part"] - EPS, float(f["upperBoreTopZ"]), float(f["screwClearanceDiameter"]) / 2.0, 32))
        ext_dir = -1.0 if lx < 0 else 1.0
        pocket = hex_poly(lx, ly, float(f["nutWidthAcrossFlats"]), extend_dir=ext_dir, extend_len=float(f["lugRadius"]) + 1.0)
        cuts.append(poly_z(pocket, nut_z0, nut_z1))

    # 主 IO 面（-Y）：双段宽窗 + 2.2 mm 中间立柱，保证大插头护套完整插入，且倒装打印免支撑
    for key in ("frontMainIoLeftBay", "frontMainIoRightBay"):
        o = op[key]
        cuts.append(box(o["xMin"], b["oy0"] - EPS, b["z_part"] - EPS, o["xMax"], b["iy0"] + EPS, o["zMax"]))

    # 左侧面（-X）：MIPI/LVDS、TF 卡、侧散热槽
    for key in ("leftMipiAndCsi", "leftTfCard"):
        o = op[key]
        cuts.append(box(b["ox0"] - EPS, o["yMin"], b["z_part"] - EPS, b["ix0"] + EPS, o["yMax"], o["zMax"]))
    for y_slot in (10.5, 42.5, 47.0):
        cuts.append(box(b["ox0"] - EPS, y_slot - 1.1, 6.0, b["ix0"] + EPS, y_slot + 1.1, 20.5))

    # 后侧面（+Y）：GPIO 30Pin、eDP FPC、RS232+USB2.0 PH2.0、后散热槽
    for key in ("backGpio", "backEdp", "backPh20Pair"):
        o = op[key]
        cuts.append(box(o["xMin"], b["iy1"] - EPS, b["z_part"] - EPS, o["xMax"], b["oy1"] + EPS, o["zMax"]))
    for x_slot in (96.0, 100.5, 105.0):
        cuts.append(box(x_slot - 1.1, b["iy1"] - EPS, 5.0, x_slot + 1.1, b["oy1"] + EPS, 20.5))

    # 右侧面（+X）：三颗侧按键、散热排风槽、LED 侧窗、WiFi 天线出线
    for key in ("rightButtons", "rightLedSlot", "rightWifiAntenna"):
        o = op[key]
        cuts.append(box(b["ix1"] - EPS, o["yMin"], b["z_part"] - EPS, b["ox1"] + EPS, o["yMax"], o["zMax"]))
    for y_slot in (27.0, 31.5, 36.0, 40.5):
        cuts.append(box(b["ix1"] - EPS, y_slot - 1.1, 5.0, b["ox1"] + EPS, y_slot + 1.1, 21.0))

    # 顶盖主散热风窗：正对 RK3566 + 4010 风扇中心 (64.5, 44.5)
    fcx, fcy = cool["topFanCenterXY"]
    gr = float(cool["topFanGrillRadius"])
    sw = float(cool["slotWidthTop"])
    sp = float(cool["slotPitchTop"])
    for idx in range(-3, 4):
        dy = idx * sp
        if abs(dy) >= gr - 1.0:
            continue
        half_len = math.sqrt(max(0.0, gr * gr - dy * dy)) - sw / 2.0
        if half_len >= 1.5:
            cuts.append(capsule_z(fcx - half_len, fcy + dy, fcx + half_len, fcy + dy, b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, sw / 2.0, 20))

    # PMIC / 电感区辅助散热槽
    for x_slot in (20.0, 25.6, 31.2, 36.8):
        cuts.append(capsule_z(x_slot, 24.0, x_slot, 49.0, b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, 1.3, 18))

    # 千兆网口变压器 / PHY 辅助散热槽
    for x_slot in (92.0, 97.4, 102.8):
        cuts.append(capsule_z(x_slot, 25.5, x_slot, 39.5, b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, 1.3, 18))

    # 4× 可选 4010 风扇安装孔（32×32 mm 孔距）— 内嵌于受控 Shape v1 模块内，
    # 确保 component-composition.scad (use 模块调用)、UI 预览和独立 STL 100% 一致
    half_p = float(cool["topFanHolePitch"]) / 2.0
    fan_hole_r = float(cool["topFanHoleDiameter"]) / 2.0
    for dx in (-half_p, half_p):
        for dy in (-half_p, half_p):
            cuts.append(cyl(fcx + dx, fcy + dy, b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, fan_hole_r, 32))

    # 2× 顶部 PWR / SYS LED 观景孔
    led_r = float(cool["topLedSightHoleDiameter"]) / 2.0
    for lx, ly in cool["topLedSightHolesXY"]:
        cuts.append(cyl(lx, ly, b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, led_r, 28))

    return wrap_doc(
        "k11c_top_lid_v1",
        "k11c_top_lid",
        diff(with_features, cuts),
        {"source": "params/enclosure-params.json", "revision": "v1.1", "role": "printable-owned"},
    )


def build_ref_pcb_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    plate = poly_z(rounded_rect_poly(0.0, 0.0, b["pcb_w"], b["pcb_l"], float(board["pcb"]["cornerRadius"]), 10), 0.0, b["pcb_t"])
    holes = [cyl(hx, hy, -EPS, b["pcb_t"] + EPS, 1.5, 28) for hx, hy in board["pcb"]["mountingHoleCentersXY"]]
    return wrap_doc(
        "k11c_ref_pcb_v1",
        "k11c_ref_pcb",
        diff(plate, holes),
        {"source": "docs/board-reference.json", "role": "reference-only"},
    )


def build_ref_connectors_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    zt = b["pcb_t"]
    env = board["mainConnectorEdgeReference"]["envelopesApprox"]
    ops: list[dict[str, Any]] = []
    # 主 IO 边（-Y）
    for cfg in env.values():
        ops.append(box(cfg["xMin"], cfg["protrusionY"], zt, cfg["xMax"], 13.0, zt + cfg["heightAbovePcb"]))
    # TF 卡槽、MIPI/LVDS LCD、背面 CSI
    tf_lo, tf_hi = board["leftEdgeReference"]["tfCardSpanY"]
    ops.append(box(0.0, tf_lo, zt, 13.0, tf_hi, zt + 2.6))
    m_lo, m_hi = board["leftEdgeReference"]["mipiLvdsLcdSpanY"]
    ops.append(box(0.0, m_lo, zt, 5.0, m_hi, zt + 2.5))
    c_lo, c_hi = board["leftEdgeReference"]["undersideMipiCsiCameraSpanY"]
    ops.append(box(0.0, c_lo, -2.0, 5.0, c_hi, 0.0))
    # 底部排针 / eDP / PH2.0
    g_lo, g_hi = board["bottomEdgeReference"]["gpio30PinSpanX"]
    ops.append(box(g_lo, 69.5, zt, g_hi, 75.0, zt + float(board["bottomEdgeReference"]["gpio30PinHeightAbovePcbApprox"])))
    e_lo, e_hi = board["bottomEdgeReference"]["edpLcdSpanX"]
    ops.append(box(e_lo, 70.0, zt, e_hi, 75.0, zt + 2.5))
    r_lo, r_hi = board["bottomEdgeReference"]["rs232Ph20SpanX"]
    ops.append(box(r_lo, 69.0, zt, r_hi, 75.5, zt + 5.5))
    u_lo, u_hi = board["bottomEdgeReference"]["usb20Ph20SpanX"]
    ops.append(box(u_lo, 69.0, zt, u_hi, 75.5, zt + 5.5))
    # 右侧按键与 WiFi 模块
    for ky in (board["rightEdgeReference"]["rstButtonY"], board["rightEdgeReference"]["recoveryButtonY"], board["rightEdgeReference"]["powerButtonY"]):
        ops.append(box(106.5, ky - 1.5, zt, 111.0, ky + 1.5, zt + 3.0))
    wx0, wx1 = board["rightEdgeReference"]["wifiModuleSpanX"]
    wy0, wy1 = board["rightEdgeReference"]["wifiModuleSpanY"]
    ops.append(box(wx0, wy0, zt, wx1, wy1, zt + 2.8))
    return wrap_doc(
        "k11c_ref_connectors_v1",
        "k11c_ref_connectors",
        union(ops),
        {"source": "docs/board-reference.json", "role": "reference-only"},
    )


def build_ref_heatsink_fan_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    zt = b["pcb_t"]
    cx, cy = board["thermalAndFanReference"]["fanCenterXY"]
    fw, fd = board["thermalAndFanReference"]["fanSizeXY"]
    # 假设散热片基座+鳍片 11.2 mm（含 SoC 1.2），上方 4010 风扇 10 mm，总高 21.2 mm（留 1.3 mm 顶盖进风间隙）
    heatsink = box(cx - 20.0, cy - 20.0, zt, cx + 20.0, cy + 20.0, zt + 11.2)
    fan_frame = box(cx - fw / 2.0, cy - fd / 2.0, zt + 11.2, cx + fw / 2.0, cy + fd / 2.0, zt + 21.2)
    fan_bore = cyl(cx, cy, zt + 11.0, zt + 21.4, 18.0, 48)
    fan_hub = cyl(cx, cy, zt + 11.2, zt + 20.8, 7.0, 32)
    return wrap_doc(
        "k11c_ref_heatsink_fan_v1",
        "k11c_ref_heatsink_fan",
        union([heatsink, diff(fan_frame, [fan_bore]), fan_hub]),
        {"source": "docs/board-reference.json", "role": "reference-only"},
    )


def build_ref_fasteners_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    f = params["caseFasteners"]
    nut_z0 = float(f["nutPocketBottomZ"])
    nut_z1 = nut_z0 + 2.4
    ops: list[dict[str, Any]] = []
    for lx, ly in f["lugCentersXY"]:
        # M3×16 内六角圆柱头螺钉（头高 3.0mm，杆长 16.0mm，自 Z=-4.2 至 Z=+11.8）
        ops.append(cyl(lx, ly, b["z_floor_out"] + 0.5, b["z_floor_out"] + 3.5, 2.75, 28))
        ops.append(cyl(lx, ly, b["z_floor_out"] + 3.5, b["z_floor_out"] + 19.5, 1.5, 24))
        # M3 DIN 934 六角螺母（厚 2.4mm，对边 5.5mm）
        ops.append(poly_z(hex_poly(lx, ly, 5.5), nut_z0, nut_z1))
    return wrap_doc(
        "k11c_ref_fasteners_v1",
        "k11c_ref_fasteners",
        union(ops),
        {"source": "params/enclosure-params.json", "role": "reference-only"},
    )


def generate_all_docs() -> tuple[dict[str, Any], dict[str, Any], dict[str, dict[str, Any]]]:
    board = json.loads(BOARD_REF_PATH.read_text(encoding="utf-8"))
    params = json.loads(PARAMS_PATH.read_text(encoding="utf-8"))
    docs = {
        "bottom-shell": build_bottom_shell_doc(board, params),
        "top-lid": build_top_lid_doc(board, params),
        "k11c-pcb": build_ref_pcb_doc(board, params),
        "k11c-connectors": build_ref_connectors_doc(board, params),
        "k11c-heatsink-fan": build_ref_heatsink_fan_doc(board, params),
        "m3-fasteners": build_ref_fasteners_doc(board, params),
    }
    return board, params, docs


# ===== 分区：公开 API =====
def replay_via_mcp(mcp_url: str, activate: bool = True) -> None:
    board, params, docs = generate_all_docs()
    b = compute_bounds(board, params)
    cool = params["cooling"]
    client = _McpClient(mcp_url)

    proj = client.call("get_project", {})
    if activate and Path(proj["root"]).resolve() != PROJECT_ROOT.resolve():
        print(f"切换项目至 {PROJECT_ROOT} ...")
        client.call("switch_project", {"root": str(PROJECT_ROOT)})
        proj = client.call("get_project", {})
    if Path(proj["root"]).resolve() != PROJECT_ROOT.resolve():
        raise RuntimeError(f"当前活动项目不是本项目：{proj['root']}")

    # 1. 创建容器目录（若不存在）
    tree = client.call("list_object_tree", {})
    existing_paths = {node["path"] for node in tree.get("objects", [])}

    def ensure_dir(parent: str, name: str, display: str, ctype: str = "assembly") -> None:
        full = f"{parent}/{name}" if parent else name
        if full not in existing_paths and not (PROJECT_ROOT / full).exists():
            print(f"创建目录: {full} ({ctype})")
            client.call("create_directory", {
                "parentPath": parent,
                "pathName": name,
                "displayName": display,
                "containerType": ctype,
            })
            existing_paths.add(full)
        else:
            print(f"目录已存在，跳过创建: {full}")

    ensure_dir("", "parts", "外壳打印件", "assembly")
    ensure_dir("", "reference", "参考包络件（不参与打印/BOM）", "bundle")
    ensure_dir("reference", "parts", "参考件定义", "bundle")

    # 2. 创建或替换受控 Shape v1 零件
    part_specs = [
        ("parts", "bottom-shell", "底壳（Bottom Shell）", "parts/bottom-shell.scad", docs["bottom-shell"]),
        ("parts", "top-lid", "顶盖（Top Lid）", "parts/top-lid.scad", docs["top-lid"]),
        ("reference/parts", "k11c-pcb", "K11C PCB 参考板 (110x75x1.6)", "reference/parts/k11c-pcb.scad", docs["k11c-pcb"]),
        ("reference/parts", "k11c-connectors", "K11C 接口与按键包络参考", "reference/parts/k11c-connectors.scad", docs["k11c-connectors"]),
        ("reference/parts", "k11c-heatsink-fan", "RK3566 散热片与 4010 风扇参考", "reference/parts/k11c-heatsink-fan.scad", docs["k11c-heatsink-fan"]),
        ("reference/parts", "m3-fasteners", "M3x16 螺钉与六角螺母参考", "reference/parts/m3-fasteners.scad", docs["m3-fasteners"]),
    ]

    for parent, path_name, display, scad_rel, doc in part_specs:
        shape_json = json.dumps(doc, ensure_ascii=False)
        full_file = PROJECT_ROOT / scad_rel
        if not full_file.exists():
            print(f"创建零件: {parent}/{path_name}")
            client.call("create_part_from_shape", {
                "parentPath": parent,
                "pathName": path_name,
                "displayName": display,
                "shapeJson": shape_json,
            })
        else:
            info = client.call("read_scad_shape", {"file": scad_rel})
            sha = info["sourceSha256"]
            print(f"更新零件: {scad_rel} (expectedSha={sha[:12]}...)")
            client.call("replace_scad_shape_source", {
                "file": scad_rel,
                "shapeJson": shape_json,
                "expectedSha256": sha,
            })

    # 2. 确保 parts/bottom-shell 语义对象已注册（首次通过 init_project 引导时可能未登记）
    tree = client.call("list_object_tree", {})
    all_paths: set[str] = set()

    def _collect(nodes: list[dict[str, Any]]) -> None:
        for node in nodes:
            all_paths.add(node["entry"]["path"])
            _collect(node.get("children", []))

    _collect(tree.get("roots", []))
    if "parts/bottom-shell" not in all_paths and (PROJECT_ROOT / "parts/bottom-shell.scad").exists():
        print("注册语义对象: parts/bottom-shell")
        client.call("register_object", {
            "expectedDigest": tree["digest"],
            "entry": {
                "path": "parts/bottom-shell",
                "kind": "Part",
                "status": "Draft",
                "displayName": "底壳（Bottom Shell）",
                "source": {"path": "parts/bottom-shell.scad", "fingerprint": None},
                "artifacts": [],
                "placeholderFiles": [],
                "release": None,
            },
        })

    # 3. 4× 4010 风扇孔和 2× LED 观景孔已内嵌于 top-lid 受控 Shape v1 模块，保证总成与单件完全一致

    # 4. 创建/更新根总成 component-composition.scad（reference 零件显式 role='reference'）
    parts_manifest = [
        {
            "id": "bottom-shell",
            "file": "parts/bottom-shell.scad",
            "module": "k11c_bottom_shell",
            "compositionModule": None,
            "releaseModule": None,
            "group": "enclosure",
            "label": "底壳（PETG 打印件）",
            "color": "#3B82F6",
            "pos": [0, 0, 0],
            "rot": [0, 0, 0],
            "external": False,
            "assembly": False,
            "sourceComposition": None,
            "role": "owned",
        },
        {
            "id": "top-lid",
            "file": "parts/top-lid.scad",
            "module": "k11c_top_lid",
            "compositionModule": None,
            "releaseModule": None,
            "group": "enclosure",
            "label": "顶盖（PETG 打印件）",
            "color": "#60A5FA",
            "pos": [0, 0, 0],
            "rot": [0, 0, 0],
            "external": False,
            "assembly": False,
            "sourceComposition": None,
            "role": "owned",
        },
        {
            "id": "ref-pcb",
            "file": "reference/parts/k11c-pcb.scad",
            "module": "k11c_ref_pcb",
            "compositionModule": None,
            "releaseModule": None,
            "group": "reference",
            "label": "参考：K11C 主板 110×75×1.6",
            "color": "#1E6B45",
            "pos": [0, 0, 0],
            "rot": [0, 0, 0],
            "external": True,
            "assembly": False,
            "sourceComposition": None,
            "role": "reference",
        },
        {
            "id": "ref-connectors",
            "file": "reference/parts/k11c-connectors.scad",
            "module": "k11c_ref_connectors",
            "compositionModule": None,
            "releaseModule": None,
            "group": "reference",
            "label": "参考：接口与按键包络",
            "color": "#C4C9D4",
            "pos": [0, 0, 0],
            "rot": [0, 0, 0],
            "external": True,
            "assembly": False,
            "sourceComposition": None,
            "role": "reference",
        },
        {
            "id": "ref-heatsink-fan",
            "file": "reference/parts/k11c-heatsink-fan.scad",
            "module": "k11c_ref_heatsink_fan",
            "compositionModule": None,
            "releaseModule": None,
            "group": "reference",
            "label": "参考：散热片 + 4010 风扇",
            "color": "#374151",
            "pos": [0, 0, 0],
            "rot": [0, 0, 0],
            "external": True,
            "assembly": False,
            "sourceComposition": None,
            "role": "reference",
        },
        {
            "id": "ref-fasteners",
            "file": "reference/parts/m3-fasteners.scad",
            "module": "k11c_ref_fasteners",
            "compositionModule": None,
            "releaseModule": None,
            "group": "reference",
            "label": "参考：4×M3×16 螺钉与六角螺母",
            "color": "#D97706",
            "pos": [0, 0, 0],
            "rot": [0, 0, 0],
            "external": True,
            "assembly": False,
            "sourceComposition": None,
            "role": "reference",
        },
    ]

    comp_rel = "component-composition.scad"
    if not (PROJECT_ROOT / comp_rel).exists():
        print("创建根总成 component-composition.scad")
        client.call("create_composition", {
            "file": comp_rel,
            "name": "KICKPI K11C 广告机外壳总成",
            "note": "底壳 + 顶盖（PETG 分体外壳，4×M3×16 侧插六角螺母锁紧），主板/接口/散热器/紧固件为 reference 参照",
            "parts": parts_manifest,
        })
    else:
        cur = client.call("get_composition", {"file": comp_rel})
        print(f"保存根总成 component-composition.scad (digest={cur['digest'][:12]}...)")
        client.call("save_composition", {
            "file": comp_rel,
            "expectedDigest": cur["digest"],
            "parts": parts_manifest,
        })

    # 5. 记录可重放装配步骤（先放底壳，装入主板参照，从 +Z 扣合顶盖，侧插螺母并底面锁紧 M3×16）
    steps = [
        ("LoadPart", "放置底壳", ["bottom-shell"], None, [0, 0, 0], [0, 0, 0], "将底壳平放于工作台，确认四角支撑柱无打印毛刺。"),
        ("LoadPart", "落入 K11C 主板", ["ref-pcb"], ["bottom-shell"], [0, 0, 20], [0, 0, 0], "拆除原装底部铜柱后，将主板对齐四角 (3.1, 3.1) 等支撑柱落入。"),
        ("LoadPart", "侧插 4×M3 六角螺母", ["ref-fasteners"], ["top-lid"], [0, 0, 0], [0, 0, 0], "从顶盖四角外侧槽推入 4 颗 DIN 934 M3 六角螺母。"),
        ("Translate", "沿 -Z 扣合顶盖", ["top-lid"], ["bottom-shell"], [0, 0, 28], [0, 0, 0], "对齐四组接口豁口与角落止口，沿 -Z 垂直扣合顶盖。"),
        ("Custom", "从底面拧入 4×M3×16 螺钉", ["ref-fasteners"], ["bottom-shell"], [0, 0, 0], [0, 0, 0], "自底壳四角沉头孔拧入 M3×16 内六角圆柱头螺钉至贴紧即可。"),
    ]
    existing_steps = client.call("get_assembly_process_steps", {"file": comp_rel})
    if existing_steps.get("isDerived") or not existing_steps.get("steps"):
        for kind, title, pri, sec, before_pos, after_pos, desc in steps:
            print(f"记录装配工序: {title}")
            payload: dict[str, Any] = {
                "file": comp_rel,
                "kind": kind,
                "title": title,
                "primaryInstancePath": pri,
                "description": desc,
                "beforePos": before_pos,
                "afterPos": after_pos,
                "beforeRot": [0, 0, 0],
                "afterRot": [0, 0, 0],
            }
            if sec is not None:
                payload["secondaryInstancePath"] = sec
            client.call("record_assembly_process_step", payload)

    # 6. 确保 project.json 入口指向根总成 component-composition.scad
    insp = client.call("inspect_project", {"path": str(PROJECT_ROOT)})
    if insp.get("entry") != comp_rel:
        print(f"更新项目入口至 {comp_rel}")
        client.call("update_project", {
            "root": str(PROJECT_ROOT),
            "name": "KICKPI K11C 广告机外壳",
            "entry": comp_rel,
            "expectedDigest": insp["manifestDigest"],
        })

    # 7. 同步并校验语义对象注册表
    plan = client.call("sync_object_registry", {"mode": "dry-run"})
    print("对象注册表 dry-run 变更数:", len(plan.get("changes", [])))
    if plan.get("changes"):
        client.call("sync_object_registry", {
            "mode": "apply",
            "expectedDigest": plan["beforeDigest"],
            "expectedSourceDigest": plan["sourceDigest"],
        })
    print("NDDS MCP 重放完成。")


def main() -> None:
    parser = argparse.ArgumentParser(description="KICKPI K11C 外壳 Shape v1 生成与 NDDS MCP 重放脚本")
    parser.add_argument("--dump-dir", type=Path, help="可选：将生成的 Shape v1 JSON 导出到指定目录检查")
    parser.add_argument("--replay-mcp", action="store_true", help="通过 NDDS MCP 接口重放构建项目")
    parser.add_argument("--mcp-url", default=DEFAULT_MCP_URL, help="NDDS MCP HTTP 端点")
    args = parser.parse_args()

    if args.dump_dir:
        args.dump_dir.mkdir(parents=True, exist_ok=True)
        _, _, docs = generate_all_docs()
        for name, doc in docs.items():
            out = args.dump_dir / f"{name}.shape.json"
            out.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            print(f"已导出 {out}")

    if args.replay_mcp:
        replay_via_mcp(args.mcp_url)


if __name__ == "__main__":
    main()
