#!/usr/bin/env python3
"""
从单一参数源 (docs/board-reference.json + params/enclosure-params.json) 生成
KICKPI K11C 广告机外壳 v1.2（右手系 3D 坐标 + 杯头自攻螺钉版）的受控 Shape v1 JSON，
并通过官方 Norman Device Design Studio MCP HTTP 接口幂等重放构建整个项目。

坐标系约定（右手系 det=+1）：
  x_model = x_cad
  y_model = pcb.lengthY - y_cad   (主 IO 边在 Y=75，GPIO/eDP/PH2.0 边在 Y=0)
  z_model = z                     (Z=0 为 PCB 背面，+Z 朝元件面)
  (+X) × (+Y) = (+Z)，正俯视图与原厂 dim_drawing.png 一致，无镜像。

严禁绕过 MCP 修改 .ndds/semantic-object-registry.json 或 SQLite。
"""
# ===== 分区：导入/依赖 =====
from __future__ import annotations

import argparse
import json
import math
import os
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
    assert x1 > x0 and y1 > y0 and z1 > z0, f"非法 box: {(x0, y0, z0, x1, y1, z1)}"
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


def cone(cx: float, cy: float, z0: float, z1: float, r_base: float, r_top: float, facets: int = 36) -> dict[str, Any]:
    return {
        "kind": "cone",
        "origin": pt3(cx, cy, z0),
        "baseRadius": round(r_base, 4),
        "topRadius": round(r_top, 4),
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


def rounded_rect_poly(x0: float, y0: float, x1: float, y1: float, r: float, segs: int = 12) -> list[dict[str, float]]:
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


def poly_z(verts: list[dict[str, float]], z0: float, z1: float) -> dict[str, Any]:
    return {"kind": "polygon", "vertices": verts, "z": round(z0, 4), "height": round(z1 - z0, 4)}


def loft_circle(cx: float, cy: float, z_b: float, r_b: float, z_t: float, r_t: float, segs: int = 28) -> dict[str, Any]:
    # NDDS loft 按顺时针 (CW) 2D 顶点环生成外法向 polyhedron 面，反写会导致 OpenSCAD Manifold 产生负体积反转壳
    return {
        "kind": "loft",
        "facets": segs,
        "sections": [
            {"z": round(z_b, 4), "vertices": [pt2(cx + r_b * math.cos(-2 * math.pi * i / segs), cy + r_b * math.sin(-2 * math.pi * i / segs)) for i in range(segs)]},
            {"z": round(z_t, 4), "vertices": [pt2(cx + r_t * math.cos(-2 * math.pi * i / segs), cy + r_t * math.sin(-2 * math.pi * i / segs)) for i in range(segs)]},
        ],
    }


def loft_rect(
    x0_b: float, y0_b: float, x1_b: float, y1_b: float, z_b: float,
    x0_t: float, y0_t: float, x1_t: float, y1_t: float, z_t: float,
) -> dict[str, Any]:
    # 必须传顺时针 (CW) 顶点环：[左下, 左上, 右上, 右下]，确保 OpenSCAD 输出正有向体积与外法向
    return {
        "kind": "loft",
        "facets": 4,
        "sections": [
            {"z": round(z_b, 4), "vertices": [pt2(x0_b, y0_b), pt2(x0_b, y1_b), pt2(x1_b, y1_b), pt2(x1_b, y0_b)]},
            {"z": round(z_t, 4), "vertices": [pt2(x0_t, y0_t), pt2(x0_t, y1_t), pt2(x1_t, y1_t), pt2(x1_t, y0_t)]},
        ],
    }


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
                "clientInfo": {"name": "k11c-enclosure-replay", "version": "1.2.0"},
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
        if "structuredContent" in result and result["structuredContent"] is not None:
            return result["structuredContent"]
        content = result.get("content", [])
        if content and content[0].get("type") == "text":
            txt = content[0]["text"]
            try:
                return json.loads(txt)
            except json.JSONDecodeError:
                return txt
        return result


def _collect_tree_paths(tree: dict[str, Any]) -> set[str]:
    paths: set[str] = set()

    def walk(nodes: list[dict[str, Any]]) -> None:
        for node in nodes:
            entry = node.get("entry") or {}
            path = entry.get("path")
            if path:
                paths.add(path)
            walk(node.get("children") or [])

    walk(tree.get("roots") or [])
    return paths


def _cad_to_rhs_y(board: dict[str, Any], y_cad: float) -> float:
    return float(board["pcb"]["lengthY"]) - float(y_cad)


def _cad_span_to_rhs_y(board: dict[str, Any], span_cad: list[float]) -> tuple[float, float]:
    y0 = _cad_to_rhs_y(board, span_cad[1])
    y1 = _cad_to_rhs_y(board, span_cad[0])
    return (min(y0, y1), max(y0, y1))


# ===== 分区：业务逻辑 =====
def compute_bounds(board: dict[str, Any], params: dict[str, Any]) -> dict[str, float]:
    s = params["shell"]
    pcb_w = float(board["pcb"]["widthX"])
    pcb_l = float(board["pcb"]["lengthY"])
    ix0 = -float(s["pcbGapX"])
    ix1 = pcb_w + float(s["pcbGapX"])
    iy0 = -float(s["pcbGapRearY"])        # GPIO / eDP / PH2.0 边 (Y=0)
    iy1 = pcb_l + float(s["pcbGapIoY"])   # 主 IO 边 (Y=75)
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


def _side_cut(b: dict[str, float], side: str, lo: float, hi: float, z0: float, z1: float, pad: float = EPS) -> dict[str, Any]:
    if side == "+Y":
        return box(lo, b["iy1"] - pad, z0, hi, b["oy1"] + pad, z1)
    if side == "-Y":
        return box(lo, b["oy0"] - pad, z0, hi, b["iy0"] + pad, z1)
    if side == "-X":
        return box(b["ox0"] - pad, lo, z0, b["ix0"] + pad, hi, z1)
    if side == "+X":
        return box(b["ix1"] - pad, lo, z0, b["ox1"] + pad, hi, z1)
    raise ValueError(f"未知侧边: {side}")


def _alignment_lips(b: dict[str, float], params: dict[str, Any]) -> list[dict[str, Any]]:
    # 内插定位唇边全部位于无开槽的实心墙段上，底部带 45° 斜坡根部（零 90° 悬空！）
    lip = params["alignmentLips"]
    lw = float(lip["width"])
    lh = float(lip["height"])
    clr = float(lip["clearance"])
    rc = float(lip["rootChamfer"])
    z_top = b["z_part"] + lh
    z_root_top = b["z_part"]
    z_root_bot = b["z_part"] - rc
    ops: list[dict[str, Any]] = []
    for seg in lip["segments"]:
        side = seg["side"]
        s0, s1 = float(seg["start"]), float(seg["end"])
        if side == "-X":
            x_out = b["ix0"] + clr
            x_in = x_out + lw
            ops.append(box(x_out, s0, z_root_top - 0.2, x_in, s1, z_top))
            ops.append(loft_rect(
                b["ix0"] - 0.6, s0 + 0.01, b["ix0"] + 0.05, s1 - 0.01, z_root_bot,
                b["ix0"] - 0.6, s0 + 0.01, x_in - 0.02, s1 - 0.01, z_root_top - 0.02,
            ))
        elif side == "-Y":
            y_out = b["iy0"] + clr
            y_in = y_out + lw
            ops.append(box(s0, y_out, z_root_top - 0.2, s1, y_in, z_top))
            ops.append(loft_rect(
                s0 + 0.01, b["iy0"] - 0.6, s1 - 0.01, b["iy0"] + 0.05, z_root_bot,
                s0 + 0.01, b["iy0"] - 0.6, s1 - 0.01, y_in - 0.02, z_root_top - 0.02,
            ))
        else:
            raise ValueError(f"暂未支持唇边侧: {side}")
    return ops


def _finger_scoop_cut(b: dict[str, float], side: str, center: float, width: float, depth: float, z0: float, z1: float) -> dict[str, Any]:
    half = width / 2.0
    if side == "-X":
        # 外壁 X=ox0 向内切出斜坡指腹凹槽
        return loft_rect(
            b["ox0"] - EPS, center - half, b["ox0"] + depth, center + half, z0,
            b["ox0"] - EPS, center - half + 1.5, b["ox0"] + 0.2, center + half - 1.5, z1,
        )
    if side == "+X":
        return loft_rect(
            b["ox1"] - depth, center - half, b["ox1"] + EPS, center + half, z0,
            b["ox1"] - 0.2, center - half + 1.5, b["ox1"] + EPS, center + half - 1.5, z1,
        )
    raise ValueError(f"未知指槽侧: {side}")


def _top_logo_cut(params: dict[str, Any], z_lid_out: float) -> dict[str, Any] | None:
    logo = params.get("topLogo") or {}
    if not logo.get("enabled"):
        return None
    loops_path = PROJECT_ROOT / str(logo["loopsFile"])
    data = json.loads(loops_path.read_text(encoding="utf-8"))
    cx, cy = float(logo["centerXY"][0]), float(logo["centerXY"][1])
    depth = float(logo["depthMm"])
    z0 = z_lid_out - depth
    z1 = z_lid_out + EPS
    glyph_ops: list[dict[str, Any]] = []
    for g in data["glyphs"]:
        outer = poly_z([pt2(cx + float(p[0]), cy + float(p[1])) for p in g["outer"]], z0, z1)
        holes = [poly_z([pt2(cx + float(p[0]), cy + float(p[1])) for p in h], z0 - 0.1, z1 + 0.1) for h in g.get("holes") or []]
        glyph_ops.append(diff(outer, holes))
    return union(glyph_ops)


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

    shelled = diff(
        union([outer_body, *lugs]),
        [poly_z(rounded_rect_poly(b["ix0"], b["iy0"], b["ix1"], b["iy1"], b["ir"], b["segs"]), b["z_floor_in"], b["z_part"] + 0.5)],
    )

    # 4 根 PCB 四角支撑柱（RHS 坐标，外径 Ø6.4）+ 45° 斜根定位唇边
    pcb_holes_rhs = [(hx, _cad_to_rhs_y(board, hy)) for hx, hy in board["pcb"]["mountingHoleCentersXY"]]
    standoffs = [
        cyl(hx, hy, b["z_floor_in"] - 0.1, 0.0, float(st["outerDiameter"]) / 2.0, 40)
        for hx, hy in pcb_holes_rhs
    ]
    lips = _alignment_lips(b, params)
    with_features = union([shelled, *standoffs, *lips])

    cuts: list[dict[str, Any]] = []
    # PCB 支撑柱盲孔（Ø2.5 mm，未实测 M2.5/M3 前防止撑裂）
    for hx, hy in pcb_holes_rhs:
        cuts.append(cyl(hx, hy, -float(st["boreDepth"]), 0.2, float(st["pilotBoreDiameter"]) / 2.0, 28))

    # 4 个外耳杯头自攻螺钉沉头孔 + 0.2 mm 单层牺牲桥接层（消除悬空环！）
    cb_r = float(f["counterboreDiameter"]) / 2.0
    cb_d = float(f["counterboreDepth"])
    sac = float(f["counterboreSacrificialThickness"])
    z_cb_top = b["z_floor_out"] + cb_d
    for lx, ly in f["lugCentersXY"]:
        cuts.append(cyl(lx, ly, b["z_floor_out"] - EPS, z_cb_top, cb_r, 36))
        cuts.append(cyl(lx, ly, z_cb_top + sac, b["z_part"] + EPS, float(f["screwClearanceDiameter"]) / 2.0, 32))

    # 四边开窗在底壳部分的切口（主 IO 边下沿降至 Z=-2.2，后边降至 Z=-0.6，MIPI/CSI 降至 Z=-3.2）
    for key in ("ioEdgeMainBay", "rearEdgeHeaderBay"):
        o = op[key]
        if float(o["zMin"]) < b["z_part"]:
            cuts.append(_side_cut(b, o["side"], o["xMin"], o["xMax"], o["zMin"], b["z_part"] + EPS))
    for key in ("leftTfAndAuxBay", "leftMipiAndCsi", "rightWifiAntenna", "rightLedSlot", "rightButtons"):
        o = op[key]
        if float(o["zMin"]) < b["z_part"]:
            cuts.append(_side_cut(b, o["side"], o["yMin"], o["yMax"], o["zMin"], b["z_part"] + EPS))

    # 底部进风槽（单真源自 cooling.bottomIntakeSlots）
    bs = cool["bottomIntakeSlots"]
    for xs in bs["xList"]:
        cuts.append(capsule_z(float(xs), float(bs["yMin"]), float(xs), float(bs["yMax"]), b["z_floor_out"] - EPS, b["z_floor_in"] + EPS, float(bs["width"]) / 2.0, 20))

    # 底壳低位侧向辅助进风槽（即使不贴脚垫平放桌面也能进风）
    sv_w = float(cool["sideVents"]["slotWidth"]) / 2.0
    for grp in cool["sideVents"]["bottomShell"]:
        for c in grp["centers"]:
            cuts.append(_side_cut(b, grp["side"], float(c) - sv_w, float(c) + sv_w, float(grp["zMin"]), float(grp["zMax"])))

    return wrap_doc(
        "k11c_bottom_shell_v12",
        "k11c_bottom_shell",
        diff(with_features, cuts),
        {"source": "params/enclosure-params.json", "revision": params["version"], "role": "printable-owned", "coordSystem": "right-handed-3d"},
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

    shelled = diff(
        union([outer_body, *lugs]),
        [poly_z(rounded_rect_poly(b["ix0"], b["iy0"], b["ix1"], b["iy1"], b["ir"], b["segs"]), b["z_part"] - 0.5, b["z_ceil_in"])],
    )

    # 4 根 PCB 四角防脱止挡柱（带根部锥形加强过渡，倒装打印更稳固）
    pcb_holes_rhs = [(hx, _cad_to_rhs_y(board, hy)) for hx, hy in board["pcb"]["mountingHoleCentersXY"]]
    stops: list[dict[str, Any]] = []
    stop_r = float(st["lidStopOuterDiameter"]) / 2.0
    flare_r = float(st["lidStopFlareDiameter"]) / 2.0
    flare_h = float(st["lidStopFlareHeight"])
    for hx, hy in pcb_holes_rhs:
        stops.append(cyl(hx, hy, float(st["lidStopBottomZ"]), b["z_ceil_in"] + 0.5, stop_r, 32))
        # 两级阶梯加强领口（确保 100% 流形闭合，杜绝倒装打印根部应力集中）
        mid_r = (stop_r + flare_r) / 2.0
        stops.append(cyl(hx, hy, b["z_ceil_in"] - flare_h, b["z_ceil_in"] + 0.5, mid_r, 32))
        stops.append(cyl(hx, hy, b["z_ceil_in"] - flare_h / 2.0, b["z_ceil_in"] + 0.5, flare_r, 32))
    with_features = union([shelled, *stops])

    cuts: list[dict[str, Any]] = []
    # 4 个实心外耳杯头自攻螺钉底孔（Ø2.5 盲孔 + 锥形导向入口，零螺母槽、零水平悬空桥接！）
    lead_r = float(f["selfTapLeadInRadius"])
    lead_h = float(f["selfTapLeadInHeight"])
    pilot_r = float(f["selfTapPilotDiameter"]) / 2.0
    for lx, ly in f["lugCentersXY"]:
        cuts.append(cone(lx, ly, b["z_part"] - 0.05, b["z_part"] + lead_h, lead_r, pilot_r, 32))
        cuts.append(cyl(lx, ly, b["z_part"] - EPS, float(f["upperBoreTopZ"]), pilot_r, 32))

    # 主 IO 面（+Y）与后排针/FPC/PH2.0 面（-Y）：整段宽窗，无脆弱 2.6 mm 细柱，倒装零桥接
    for key in ("ioEdgeMainBay", "rearEdgeHeaderBay"):
        o = op[key]
        cuts.append(_side_cut(b, o["side"], o["xMin"], o["xMax"], b["z_part"] - EPS, o["zMax"]))

    # 左（-X）与右（+X）所有接口 U 槽
    for key in ("leftTfAndAuxBay", "leftMipiAndCsi", "rightWifiAntenna", "rightLedSlot", "rightButtons"):
        o = op[key]
        cuts.append(_side_cut(b, o["side"], o["yMin"], o["yMax"], b["z_part"] - EPS, o["zMax"]))

    # TF 卡与侧按键外壁指腹让位斜槽（TF 合并 SPK/MIC、RTC/FAN 后，指槽中心由 scoopCenterY 显式指定）
    tf = op["leftTfAndAuxBay"]
    cuts.append(_finger_scoop_cut(b, tf["side"], float(tf["scoopCenterY"]), float(tf["scoopWidth"]), float(tf["scoopDepth"]), b["z_part"] - EPS, float(tf["zMax"]) + 2.0))
    bt = op["rightButtons"]
    cuts.append(_finger_scoop_cut(b, bt["side"], (bt["yMin"] + bt["yMax"]) / 2.0, float(bt["scoopWidth"]), float(bt["scoopDepth"]), b["z_part"] - EPS, float(bt["zMax"]) + 2.0))

    # 顶盖侧散热排风槽（单真源自 cooling.sideVents）
    sv_w = float(cool["sideVents"]["slotWidth"]) / 2.0
    for grp in cool["sideVents"]["topLid"]:
        for c in grp["centers"]:
            cuts.append(_side_cut(b, grp["side"], float(c) - sv_w, float(c) + sv_w, float(grp["zMin"]), float(grp["zMax"])))

    # 顶部 4010 风扇主风窗（正对 RHS (64.5, 30.5)，与 32×32 安装孔留 ≥2.8 mm 实体筋）
    fcx, fcy = cool["topFanCenterXY"]
    for slot in cool["topFanSlots"]:
        hl = float(slot["halfLen"])
        dy = float(slot["dy"])
        sr = float(slot["width"]) / 2.0
        cuts.append(capsule_z(fcx - hl, fcy + dy, fcx + hl, fcy + dy, b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, sr, 20))

    # 4× 可选 4010 风扇安装孔
    half_p = float(cool["topFanHolePitch"]) / 2.0
    fan_r = float(cool["topFanHoleDiameter"]) / 2.0
    for dx in (-half_p, half_p):
        for dy in (-half_p, half_p):
            cuts.append(cyl(fcx + dx, fcy + dy, b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, fan_r, 32))

    # PMIC / 电感区与网口 PHY 辅助散热槽
    pmic = cool["topPmicSlots"]
    for xs in pmic["xList"]:
        cuts.append(capsule_z(float(xs), float(pmic["yMin"]), float(xs), float(pmic["yMax"]), b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, float(pmic["width"]) / 2.0, 18))
    phy = cool["topPhySlots"]
    for xs in phy["xList"]:
        cuts.append(capsule_z(float(xs), float(phy["yMin"]), float(xs), float(phy["yMax"]), b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, float(phy["width"]) / 2.0, 18))

    # 2× 顶部 PWR / SYS LED 观景孔
    led_r = float(cool["topLedSightHoleDiameter"]) / 2.0
    for lx, ly in cool["topLedSightHolesXY"]:
        cuts.append(cyl(float(lx), float(ly), b["z_ceil_in"] - EPS, b["z_lid_out"] + EPS, led_r, 28))

    # 顶盖前侧大空白区凹刻字标（单色无原生 text，经受控 polygon 布尔切除实现）
    logo_cut = _top_logo_cut(params, b["z_lid_out"])
    if logo_cut is not None:
        cuts.append(logo_cut)

    return wrap_doc(
        "k11c_top_lid_v12",
        "k11c_top_lid",
        diff(with_features, cuts),
        {"source": "params/enclosure-params.json", "revision": params["version"], "role": "printable-owned", "coordSystem": "right-handed-3d"},
    )


def build_ref_pcb_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    ref_r = float(params["referenceAssumptions"]["pcbRefHoleRadius"])
    plate = poly_z(rounded_rect_poly(0.0, 0.0, b["pcb_w"], b["pcb_l"], float(board["pcb"]["cornerRadius"]), 10), 0.0, b["pcb_t"])
    holes = [cyl(hx, _cad_to_rhs_y(board, hy), -EPS, b["pcb_t"] + EPS, ref_r, 28) for hx, hy in board["pcb"]["mountingHoleCentersXY"]]
    return wrap_doc(
        "k11c_ref_pcb_v12",
        "k11c_ref_pcb",
        diff(plate, holes),
        {"source": "docs/board-reference.json", "role": "reference-only", "coordSystem": "right-handed-3d"},
    )


def build_ref_connectors_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    zt = b["pcb_t"]
    pl = b["pcb_l"]
    ops: list[dict[str, Any]] = []
    # 主 IO 边（RHS Y = 75.0，向外伸出为 +Y）
    for cfg in board["mainConnectorEdgeReference"]["envelopesApprox"].values():
        ops.append(box(cfg["xMin"], pl - float(cfg["depthIn"]), zt, cfg["xMax"], pl + float(cfg["protrusionOut"]), zt + float(cfg["heightAbovePcb"])))
    # 左边（RHS X = 0.0）
    tf0, tf1 = _cad_span_to_rhs_y(board, board["leftEdgeReference"]["tfCardSpanY"])
    ops.append(box(0.0, tf0, zt, 13.0, tf1, zt + 2.6))
    spk_y = _cad_to_rhs_y(board, board["leftEdgeReference"]["spkAndMicY"])
    ops.append(box(0.0, spk_y - 2.0, zt, 5.5, spk_y + 2.0, zt + 4.5))
    rtc_y = _cad_to_rhs_y(board, board["leftEdgeReference"]["rtcAndFanY"])
    ops.append(box(0.0, rtc_y - 2.2, zt, 5.5, rtc_y + 2.2, zt + 4.5))
    m0, m1 = _cad_span_to_rhs_y(board, board["leftEdgeReference"]["mipiLvdsLcdSpanY"])
    ops.append(box(0.0, m0, zt, 5.0, m1, zt + 2.5))
    c0, c1 = _cad_span_to_rhs_y(board, board["leftEdgeReference"]["undersideMipiCsiCameraSpanY"])
    ops.append(box(0.0, c0, -2.0, 5.0, c1, 0.0))
    # 后边（RHS Y = 0.0）
    g0, g1 = board["bottomEdgeReference"]["gpio30PinSpanX"]
    ops.append(box(g0, 0.0, zt, g1, 5.5, zt + float(board["bottomEdgeReference"]["gpio30PinHeightAbovePcbApprox"])))
    e0, e1 = board["bottomEdgeReference"]["edpLcdSpanX"]
    ops.append(box(e0, 0.0, zt, e1, 5.0, zt + 2.5))
    r0, r1 = board["bottomEdgeReference"]["rs232Ph20SpanX"]
    ops.append(box(r0, -0.5, zt, r1, 6.0, zt + 5.5))
    u0, u1 = board["bottomEdgeReference"]["usb20Ph20SpanX"]
    ops.append(box(u0, -0.5, zt, u1, 6.0, zt + 5.5))
    # 右边（RHS X = 110.0）
    for key in ("rstButtonY", "recoveryButtonY", "powerButtonY"):
        ky = _cad_to_rhs_y(board, board["rightEdgeReference"][key])
        ops.append(box(106.5, ky - 1.5, zt, 111.0, ky + 1.5, zt + 3.0))
    wx0, wx1 = board["rightEdgeReference"]["wifiModuleSpanX"]
    wy0, wy1 = _cad_span_to_rhs_y(board, board["rightEdgeReference"]["wifiModuleSpanY"])
    ops.append(box(wx0, wy0, zt, wx1, wy1, zt + 2.8))
    return wrap_doc(
        "k11c_ref_connectors_v12",
        "k11c_ref_connectors",
        union(ops),
        {"source": "docs/board-reference.json", "role": "reference-only", "coordSystem": "right-handed-3d"},
    )


def build_plug_sweep_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    """生成各接口向外扫掠 25 mm 的插头护套/线缆验证包络（仅用于干涉脚本校验，不入装配）。"""
    b = compute_bounds(board, params)
    ra = params["referenceAssumptions"]
    sweep = float(ra["plugSweepOutMm"])
    pl = b["pcb_l"]
    zt = b["pcb_t"]
    ops: list[dict[str, Any]] = []
    # 主 IO 边所有典型大护套插头扫掠（从连接器口开始向外伸 25 mm）
    for cfg in board["mainConnectorEdgeReference"]["envelopesApprox"].values():
        cx = (float(cfg["xMin"]) + float(cfg["xMax"])) / 2.0
        hw = float(cfg["plugW"]) / 2.0
        hh = float(cfg["plugH"]) / 2.0
        cz = float(cfg["plugCenterZ"])
        y_start = pl + float(cfg["protrusionOut"])
        ops.append(box(cx - hw, y_start, cz - hh, cx + hw, y_start + sweep, cz + hh))
    # 后边 GPIO 排线/杜邦头 (40 mm 宽)、eDP FPC、PH2.0 双插头向外扫掠
    g0, g1 = board["bottomEdgeReference"]["gpio30PinSpanX"]
    ops.append(box(g0 - 1.0, -sweep, 0.0, g1 + 1.0, 0.0, zt + 10.5))
    e0, e1 = board["bottomEdgeReference"]["edpLcdSpanX"]
    ops.append(box(e0 - 0.5, -sweep, zt, e1 + 0.5, 0.0, zt + 3.5))
    r0, _ = board["bottomEdgeReference"]["rs232Ph20SpanX"]
    _, u1 = board["bottomEdgeReference"]["usb20Ph20SpanX"]
    ops.append(box(r0 - 0.5, -sweep, zt, u1 + 0.5, 0.0, zt + 6.5))
    # 左边 TF 卡（宽 11 mm 取出扫掠）、SPK/MIC、RTC/FAN、MIPI/CSI FPC 线缆扫掠
    tf0, tf1 = _cad_span_to_rhs_y(board, board["leftEdgeReference"]["tfCardSpanY"])
    ops.append(box(-sweep, tf0 + 1.0, zt - 0.5, 0.0, tf1 - 1.0, zt + 3.5))
    spk_y = _cad_to_rhs_y(board, board["leftEdgeReference"]["spkAndMicY"])
    ops.append(box(-sweep, spk_y - 2.0, zt - 0.2, 0.0, spk_y + 2.0, zt + 5.0))
    rtc_y = _cad_to_rhs_y(board, board["leftEdgeReference"]["rtcAndFanY"])
    ops.append(box(-sweep, rtc_y - 2.2, zt - 0.2, 0.0, rtc_y + 2.2, zt + 5.0))
    m0, m1 = _cad_span_to_rhs_y(board, board["leftEdgeReference"]["mipiLvdsLcdSpanY"])
    ops.append(box(-sweep, m0, zt, 0.0, m1, zt + 3.5))
    c0, c1 = _cad_span_to_rhs_y(board, board["leftEdgeReference"]["undersideMipiCsiCameraSpanY"])
    ops.append(box(-sweep, c0, -2.5, 0.0, c1, 0.0))
    # 右边 WiFi 同轴线、按键按压柱
    w0, w1 = _cad_span_to_rhs_y(board, board["rightEdgeReference"]["wifiIpexAntennasSpanY"])
    ops.append(box(b["pcb_w"], w0, zt, b["pcb_w"] + sweep, w1, zt + 4.0))
    for key in ("rstButtonY", "recoveryButtonY", "powerButtonY"):
        ky = _cad_to_rhs_y(board, board["rightEdgeReference"][key])
        ops.append(box(b["pcb_w"] + 1.0, ky - 1.6, zt, b["pcb_w"] + sweep, ky + 1.6, zt + 4.5))
    return wrap_doc("k11c_plug_sweeps_v12", "k11c_plug_sweeps", union(ops), {"role": "validation-only"})


def build_ref_heatsink_fan_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    ra = params["referenceAssumptions"]
    zt = float(ra["heatsinkBaseZ"])
    hs_h = float(ra["heatsinkHeight"])
    fan_h = float(ra["fanHeight"])
    cx_cad, cy_cad = board["thermalAndFanReference"]["fanCenterXY"]
    cx, cy = float(cx_cad), _cad_to_rhs_y(board, cy_cad)
    fw, fd = [float(v) for v in board["thermalAndFanReference"]["fanSizeXY"]]
    heatsink = box(cx - fw / 2.0, cy - fd / 2.0, zt, cx + fw / 2.0, cy + fd / 2.0, zt + hs_h)
    fan_frame = box(cx - fw / 2.0, cy - fd / 2.0, zt + hs_h, cx + fw / 2.0, cy + fd / 2.0, zt + hs_h + fan_h)
    fan_bore = cyl(cx, cy, zt + hs_h - EPS, zt + hs_h + fan_h + EPS, float(ra["fanBoreRadius"]), 48)
    fan_hub = cyl(cx, cy, zt + hs_h, zt + hs_h + fan_h - 0.4, float(ra["fanHubRadius"]), 32)
    return wrap_doc(
        "k11c_ref_heatsink_fan_v12",
        "k11c_ref_heatsink_fan",
        union([heatsink, diff(fan_frame, [fan_bore]), fan_hub]),
        {"source": "docs/board-reference.json", "role": "reference-only", "coordSystem": "right-handed-3d"},
    )


def build_ref_fasteners_doc(board: dict[str, Any], params: dict[str, Any]) -> dict[str, Any]:
    b = compute_bounds(board, params)
    f = params["caseFasteners"]
    ra = params["referenceAssumptions"]
    head_r = float(ra["screwHeadRadius"])
    head_h = float(ra["screwHeadHeight"])
    shaft_r = float(ra["screwShaftRadius"])
    shaft_len = float(ra["screwLength"])
    z_head_top = b["z_floor_out"] + float(f["counterboreDepth"])
    z_shaft_start = z_head_top + float(f["counterboreSacrificialThickness"])
    # 自攻螺钉参考实体（代表捅破 0.2 mm 牺牲层后的已安装姿态；杆径略缩于 Ø2.5 底孔仅用于干涉示意）
    ops: list[dict[str, Any]] = []
    for lx, ly in f["lugCentersXY"]:
        ops.append(cyl(lx, ly, z_head_top - head_h, z_head_top, head_r, 28))
        ops.append(cyl(lx, ly, z_shaft_start, z_head_top + shaft_len, min(shaft_r, float(f["selfTapPilotDiameter"]) / 2.0 - 0.05), 24))
    return wrap_doc(
        "k11c_ref_fasteners_v12",
        "k11c_ref_fasteners",
        union(ops),
        {"source": "params/enclosure-params.json", "role": "reference-only", "note": "Representative cup-head self-tapping screw (shaft drawn cleared to pilot bore for intersection check)."},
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


def _sync_registry_strict(client: _McpClient) -> dict[str, Any]:
    plan = client.call("sync_object_registry", {"mode": "dry-run"})
    candidates = plan.get("candidates") or []
    changed = bool(plan.get("changed"))
    print(f"对象注册表 dry-run: changed={changed}, candidates={len(candidates)}")
    if changed:
        res = client.call("sync_object_registry", {
            "mode": "apply",
            "expectedDigest": plan["beforeDigest"],
            "expectedSourceDigest": plan["sourceDigest"],
        })
        print(f"对象注册表 apply 完成: changed={res.get('changed')}")
    verify = client.call("sync_object_registry", {"mode": "dry-run"})
    if verify.get("changed"):
        raise RuntimeError(f"注册表同步后仍不一致: {verify}")
    print("对象注册表复核: changed=False (完全同步)")
    return verify


# ===== 分区：公开 API =====
def replay_via_mcp(mcp_url: str, activate: bool = True) -> None:
    board, params, docs = generate_all_docs()
    client = _McpClient(mcp_url)

    # 1. 支持冷启动：无 project.json 时先通过 MCP generate_scad_shape + init_project 引导
    manifest_file = PROJECT_ROOT / "project.json"
    if not manifest_file.exists():
        starter_rel = "parts/bottom-shell.scad"
        starter_path = PROJECT_ROOT / starter_rel
        if not starter_path.exists():
            starter_path.parent.mkdir(parents=True, exist_ok=True)
            emitted = client.call("generate_scad_shape", {"shapeJson": json.dumps(docs["bottom-shell"], ensure_ascii=False)})
            starter_path.write_text(emitted["sourceText"], encoding="utf-8")
        print(f"冷启动初始化项目: {PROJECT_ROOT}")
        client.call("init_project", {
            "path": str(PROJECT_ROOT),
            "name": "KICKPI K11C 广告机外壳",
            "entry": starter_rel,
        })

    proj = client.call("get_project", {})
    if activate and Path(proj["root"]).resolve() != PROJECT_ROOT.resolve():
        print(f"切换项目至 {PROJECT_ROOT} ...")
        client.call("switch_project", {"root": str(PROJECT_ROOT)})
        proj = client.call("get_project", {})
    if Path(proj["root"]).resolve() != PROJECT_ROOT.resolve():
        raise RuntimeError(f"当前活动项目不是本项目：{proj['root']}")

    # 2. 创建容器目录（按真实 MCP roots 结构遍历）
    tree = client.call("list_object_tree", {})
    existing_paths = _collect_tree_paths(tree)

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

    ensure_dir("", "parts", "外壳打印件", "assembly")
    ensure_dir("", "reference", "参考包络件（不参与打印/BOM）", "bundle")
    ensure_dir("reference", "parts", "参考件定义", "bundle")

    # 3. 创建或替换受控 Shape v1 零件（无单独 cut_scad_hole，确保总成/单件/UI/STL 100% 一致）
    part_specs = [
        ("parts", "bottom-shell", "底壳（Bottom Shell）", "parts/bottom-shell.scad", docs["bottom-shell"]),
        ("parts", "top-lid", "顶盖（Top Lid）", "parts/top-lid.scad", docs["top-lid"]),
        ("reference/parts", "k11c-pcb", "K11C PCB 参考板 (110x75x1.6)", "reference/parts/k11c-pcb.scad", docs["k11c-pcb"]),
        ("reference/parts", "k11c-connectors", "K11C 接口与按键包络参考", "reference/parts/k11c-connectors.scad", docs["k11c-connectors"]),
        ("reference/parts", "k11c-heatsink-fan", "RK3566 散热片与 4010 风扇参考", "reference/parts/k11c-heatsink-fan.scad", docs["k11c-heatsink-fan"]),
        ("reference/parts", "m3-fasteners", "4×M3/ST2.9 杯头自攻螺钉参考", "reference/parts/m3-fasteners.scad", docs["m3-fasteners"]),
    ]

    for parent, path_name, display, scad_rel, doc in part_specs:
        shape_json = json.dumps(doc, ensure_ascii=False)
        if not (PROJECT_ROOT / scad_rel).exists():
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
            print(f"更新零件: {scad_rel} (sha={sha[:12]}...)")
            client.call("replace_scad_shape_source", {
                "file": scad_rel,
                "shapeJson": shape_json,
                "expectedSha256": sha,
            })

    # 4. 创建/更新根总成 component-composition.scad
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
            "label": "参考：4×M3/ST2.9 杯头自攻螺钉",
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
            "note": "v1.2 右手系修正 + 4×杯头自攻螺钉直锁实心外耳（免螺母、免支撑）",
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

    # 5. 确保 project.json 入口指向根总成
    insp = client.call("inspect_project", {"path": str(PROJECT_ROOT)})
    if insp.get("entry") != comp_rel:
        print(f"更新项目入口至 {comp_rel}")
        client.call("update_project", {
            "root": str(PROJECT_ROOT),
            "name": "KICKPI K11C 广告机外壳",
            "entry": comp_rel,
            "expectedDigest": insp["manifestDigest"],
        })

    # 6. 通过 save_assembly_process_steps 幂等写入精简装配步骤（消除 11 步重复 LoadPart）
    cur_steps = client.call("get_assembly_process_steps", {"file": comp_rel})
    expected_version = cur_steps.get("version")
    clean_steps = [
        {"id": None, "kind": "LoadPart", "title": "放置底壳", "primaryInstancePath": ["bottom-shell"], "secondaryInstancePath": None,
         "description": "捅破底壳四角沉头孔内的 0.2 mm 牺牲桥接层，检查内插定位唇边无毛刺。", "beforePos": [0, 0, 0], "afterPos": [0, 0, 0], "beforeRot": [0, 0, 0], "afterRot": [0, 0, 0]},
        {"id": None, "kind": "LoadPart", "title": "落入 K11C 主板", "primaryInstancePath": ["ref-pcb"], "secondaryInstancePath": ["bottom-shell"],
         "description": "拆下出厂底部铜柱后，将主板正面朝上对齐四角支撑柱落入（主 IO 朝 +Y，TF/MIPI 朝 -X，按键/Wi-Fi 朝 +X）。", "beforePos": [0, 0, 22], "afterPos": [0, 0, 0], "beforeRot": [0, 0, 0], "afterRot": [0, 0, 0]},
        {"id": None, "kind": "Translate", "title": "沿 -Z 扣合顶盖", "primaryInstancePath": ["top-lid"], "secondaryInstancePath": ["bottom-shell"],
         "description": "对齐主 IO 宽窗、后排针/FPC/PH2.0 宽窗、TF/MIPI/按键/LED/Wi-Fi 开口与定位唇边，沿 -Z 垂直扣合。", "beforePos": [0, 0, 32], "afterPos": [0, 0, 0], "beforeRot": [0, 0, 0], "afterRot": [0, 0, 0]},
        {"id": None, "kind": "Custom", "title": "底面拧入 4×杯头自攻螺钉", "primaryInstancePath": ["ref-fasteners"], "secondaryInstancePath": ["bottom-shell"],
         "description": "自底壳四角沉头孔垂直拧入 M3×16 或 ST2.9×16 杯头自攻螺钉至贴紧，避免过拧滑牙。", "beforePos": [0, 0, -14], "afterPos": [0, 0, 0], "beforeRot": [0, 0, 0], "afterRot": [0, 0, 0]},
    ]
    step_titles = [s.get("title") for s in cur_steps.get("steps") or []]
    target_titles = [s["title"] for s in clean_steps]
    if step_titles != target_titles:
        print("写入精简 4 步装配工序（覆盖旧重复记录）")
        client.call("save_assembly_process_steps", {
            "file": comp_rel,
            "expectedVersion": int(expected_version or 0),
            "stepList": clean_steps,
        })

    # 7. 严格同步语义对象注册表，并通过 register_object 刷新过期的 displayName
    _sync_registry_strict(client)
    tree_now = client.call("list_object_tree", {})
    entries_by_path: dict[str, dict[str, Any]] = {}

    def _collect_entries(nodes: list[dict[str, Any]]) -> None:
        for node in nodes:
            entry = node.get("entry") or {}
            path = entry.get("path")
            if path:
                entries_by_path[path] = entry
            _collect_entries(node.get("children") or [])

    _collect_entries(tree_now.get("roots") or [])
    for parent, path_name, display, _, _ in part_specs:
        full_path = f"{parent}/{path_name}"
        cur_entry = entries_by_path.get(full_path)
        if cur_entry and cur_entry.get("displayName") != display:
            print(f"更新对象显示名: {full_path} -> {display}")
            updated_entry = dict(cur_entry)
            updated_entry.pop("parentPath", None)
            updated_entry["displayName"] = display
            client.call("register_object", {
                "expectedDigest": tree_now["digest"],
                "replaceExisting": True,
                "entry": updated_entry,
            })
            tree_now = client.call("list_object_tree", {})
    _sync_registry_strict(client)
    print("NDDS MCP v1.2 重放完成。")


def main() -> None:
    parser = argparse.ArgumentParser(description="KICKPI K11C 外壳 v1.2 Shape v1 生成与 NDDS MCP 重放脚本")
    parser.add_argument("--dump-dir", type=Path, help="导出全部 Shape v1 JSON")
    parser.add_argument("--dump-plug-sweeps", type=Path, help="导出 25 mm 插头扫掠验证 Shape JSON")
    parser.add_argument("--replay-mcp", action="store_true", help="通过 NDDS MCP 接口幂等重放构建项目")
    parser.add_argument("--mcp-url", default=os.environ.get("K11C_MCP_URL", DEFAULT_MCP_URL), help="NDDS MCP HTTP 端点")
    args = parser.parse_args()

    if args.dump_dir:
        args.dump_dir.mkdir(parents=True, exist_ok=True)
        _, _, docs = generate_all_docs()
        for name, doc in docs.items():
            out = args.dump_dir / f"{name}.shape.json"
            out.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            print(f"已导出 {out}")

    if args.dump_plug_sweeps:
        board = json.loads(BOARD_REF_PATH.read_text(encoding="utf-8"))
        params = json.loads(PARAMS_PATH.read_text(encoding="utf-8"))
        args.dump_plug_sweeps.parent.mkdir(parents=True, exist_ok=True)
        args.dump_plug_sweeps.write_text(json.dumps(build_plug_sweep_doc(board, params), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"已导出插头扫掠包络 {args.dump_plug_sweeps}")

    if args.replay_mcp:
        replay_via_mcp(args.mcp_url)


if __name__ == "__main__":
    main()
