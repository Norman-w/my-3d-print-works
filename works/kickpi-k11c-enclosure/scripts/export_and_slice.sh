#!/usr/bin/env bash
# ===== 分区：常量/配置 =====
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$(pwd)"

VERSION="$(python3 -c 'import json; print(json.load(open("params/enclosure-params.json"))["version"])')"
OUT_PRINT="${ROOT}/output/3d-print"
OUT_PREV="${ROOT}/output/previews"
OUT_VAL="${ROOT}/output/validation"
TMP_DIR="$(mktemp -d /tmp/k11c-export.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT

OPENSCAD_BIN="$(command -v openscad || true)"
[[ -n "$OPENSCAD_BIN" ]] || { echo "未找到 openscad" >&2; exit 1; }

BAMBU_BIN="${BAMBU_BIN:-/Applications/BambuStudio.app/Contents/MacOS/BambuStudio}"
[[ -x "$BAMBU_BIN" ]] || { echo "未找到可执行 BambuStudio: $BAMBU_BIN" >&2; exit 1; }
BAMBU_SYS="${BAMBU_SYS:-${HOME}/Library/Application Support/BambuStudio/system/BBL}"
[[ -d "$BAMBU_SYS" ]] || { echo "未找到 BambuStudio 系统预设目录: $BAMBU_SYS" >&2; exit 1; }
BAMBU_VER="$( (cd "$TMP_DIR" && "$BAMBU_BIN" --help 2>&1) | sed -n 's/^\(BambuStudio-[0-9.]*\).*/\1/p' | head -n 1 )"
BAMBU_VER="${BAMBU_VER:-BambuStudio}"

INSPECT_STL="${INSPECT_STL:-}"
if [[ -z "$INSPECT_STL" ]]; then
  for cand in \
    "${HOME}/.codex/skills/openscad-stl-print/scripts/inspect_stl.py" \
    "${HOME}/.agents/skills/openscad-stl-print/scripts/inspect_stl.py" \
    "${HOME}/.gemini/config/skills/openscad-stl-print/scripts/inspect_stl.py"; do
    if [[ -f "$cand" ]]; then INSPECT_STL="$cand"; break; fi
  done
fi
[[ -n "$INSPECT_STL" && -f "$INSPECT_STL" ]] || { echo "未找到 inspect_stl.py（可通过 INSPECT_STL 指定）" >&2; exit 1; }

BOT_STL="${OUT_PRINT}/kickpi_k11c_bottom_shell_${VERSION}.stl"
LID_STL="${OUT_PRINT}/kickpi_k11c_top_lid_${VERSION}.stl"
OUT_3MF="${OUT_PRINT}/kickpi_k11c_enclosure_PETG_plate_${VERSION}.3mf"

mkdir -p "$OUT_PRINT" "$OUT_PREV" "$OUT_VAL"

# ===== 分区：方法/工具 =====
# 从单一参数源推导打印床 Z 偏移与剖面坐标
eval "$(python3 - <<'PY'
import json
p = json.load(open("params/enclosure-params.json"))
s = p["shell"]
pc = p["printChecks"]
z_floor_out = -float(s["bottomClearance"]) - float(s["floor"])
z_lid_out = float(s["partingPlaneZ"]) + float(s["topClearance"]) + float(s["lid"])
print(f"BOT_PRINT_Z={-z_floor_out:.4f}")
print(f"LID_PRINT_Z={z_lid_out:.4f}")
print(f"SEC_LUG_Y={float(pc['sectionLugCutY']):.4f}")
print(f"SEC_MID_Y={float(pc['sectionMidYCut']):.4f}")
print(f"PLATE_GAP={float(p['manufacturing']['plateGapMm']):.4f}")
PY
)"

# 1. 导出打印朝向二进制 STL
cat > "${TMP_DIR}/export_bottom.scad" <<EOF
use <${ROOT}/parts/bottom-shell.scad>
translate([0, 0, ${BOT_PRINT_Z}]) k11c_bottom_shell();
EOF

cat > "${TMP_DIR}/export_lid.scad" <<EOF
use <${ROOT}/parts/top-lid.scad>
translate([0, 0, ${LID_PRINT_Z}]) rotate([180, 0, 0]) k11c_top_lid();
EOF

echo "[1/5] 导出 STL (${VERSION}) ..."
"$OPENSCAD_BIN" --quiet --export-format binstl -o "$BOT_STL" "${TMP_DIR}/export_bottom.scad"
"$OPENSCAD_BIN" --quiet --export-format binstl -o "$LID_STL" "${TMP_DIR}/export_lid.scad"

# 2. 导出验证用参考件与 25 mm 插头扫掠包络 STL，严格验证网格 + 11 组布尔干涉（绝不吞错误）
echo "[2/5] 校验网格与 11 组布尔干涉（含 25 mm 插头扫掠体） ..."
for ref in k11c-pcb k11c-connectors k11c-heatsink-fan m3-fasteners; do
  "$OPENSCAD_BIN" --quiet --export-format binstl -o "${TMP_DIR}/${ref}.stl" "${ROOT}/reference/parts/${ref}.scad"
done
"$OPENSCAD_BIN" --quiet --export-format binstl -o "${TMP_DIR}/bot_world.stl" "${ROOT}/parts/bottom-shell.scad"
"$OPENSCAD_BIN" --quiet --export-format binstl -o "${TMP_DIR}/lid_world.stl" "${ROOT}/parts/top-lid.scad"

python3 "${ROOT}/scripts/build_enclosure_shapes.py" --dump-plug-sweeps "${TMP_DIR}/plug-sweeps.shape.json" >/dev/null
python3 - <<PY
import json
from pathlib import Path
# 直接调用 NDDS MCP generate_scad_shape 生成验证用 plug-sweeps.scad（不污染项目目录）
import sys
import os
sys.path.insert(0, "${ROOT}/scripts")
import build_enclosure_shapes as bes
c = bes._McpClient(os.environ.get("K11C_MCP_URL", bes.DEFAULT_MCP_URL))
doc = json.loads(Path("${TMP_DIR}/plug-sweeps.shape.json").read_text(encoding="utf-8"))
res = c.call("generate_scad_shape", {"shapeJson": json.dumps(doc, ensure_ascii=False)})
Path("${TMP_DIR}/plug-sweeps.scad").write_text(res["sourceText"], encoding="utf-8")
PY
"$OPENSCAD_BIN" --quiet --export-format binstl -o "${TMP_DIR}/plug-sweeps.stl" "${TMP_DIR}/plug-sweeps.scad"

{
  echo "KICKPI K11C 广告机外壳 (${VERSION}) 网格与干涉检查"
  echo "Generated: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  echo "Source SHA256:"
  shasum -a 256 \
    project.json \
    directory.meta.json \
    docs/board-reference.json \
    params/enclosure-params.json \
    params/norman-wordmark-loops.json \
    component-composition.scad \
    .ndds/semantic-object-registry.json \
    parts/bottom-shell.scad \
    parts/top-lid.scad \
    reference/parts/k11c-pcb.scad \
    reference/parts/k11c-connectors.scad \
    reference/parts/k11c-heatsink-fan.scad \
    reference/parts/m3-fasteners.scad \
    scripts/build_enclosure_shapes.py \
    scripts/export_and_slice.sh
  echo ""
  echo "=== 可打印 STL 拓扑与单连通壳/有向体积硬门禁 (print-bed oriented) ==="
  python3 "$INSPECT_STL" --require-watertight "output/3d-print/kickpi_k11c_bottom_shell_${VERSION}.stl" | sed "s|${ROOT}/||g"
  echo "---"
  python3 "$INSPECT_STL" --require-watertight "output/3d-print/kickpi_k11c_top_lid_${VERSION}.stl" | sed "s|${ROOT}/||g"
  python3 - <<PY
import struct
from collections import Counter, defaultdict, deque
from pathlib import Path

for rel in [
    "output/3d-print/kickpi_k11c_bottom_shell_${VERSION}.stl",
    "output/3d-print/kickpi_k11c_top_lid_${VERSION}.stl",
]:
    data = Path(rel).read_bytes()
    n = struct.unpack("<I", data[80:84])[0]
    edge_tris = defaultdict(list)
    signed_vol = 0.0
    off = 84
    for ti in range(n):
        vals = struct.unpack("<12fH", data[off:off+50])
        x0,y0,z0, x1,y1,z1, x2,y2,z2 = vals[3:12]
        signed_vol += (x0*(y1*z2-y2*z1) - y0*(x1*z2-x2*z1) + z0*(x1*y2-x2*y1)) / 6.0
        pts = [(round(x0,4),round(y0,4),round(z0,4)), (round(x1,4),round(y1,4),round(z1,4)), (round(x2,4),round(y2,4),round(z2,4))]
        for i in range(3):
            a, b = pts[i], pts[(i+1)%3]
            edge_tris[(min(a,b), max(a,b))].append(ti)
        off += 50
    adj = [[] for _ in range(n)]
    for tris in edge_tris.values():
        if len(tris) == 2:
            adj[tris[0]].append(tris[1]); adj[tris[1]].append(tris[0])
    seen = [False] * n
    comps = 0
    for i in range(n):
        if not seen[i]:
            comps += 1
            q = deque([i]); seen[i] = True
            while q:
                u = q.popleft()
                for v in adj[u]:
                    if not seen[v]:
                        seen[v] = True; q.append(v)
    print(f"SHELL GATE {rel}: edge_components={comps}, signed_vol={signed_vol:.2f} mm^3")
    if comps != 1:
        raise SystemExit(f"FAIL: {rel} 存在 {comps} 个分离闭合壳（要求 == 1）！")
    if signed_vol <= 0:
        raise SystemExit(f"FAIL: {rel} 有向体积为负（{signed_vol:.2f}），存在绕向反转！")
PY
  echo ""
  echo "=== 装配坐标 11 组布尔干涉检查（严格校验 stderr='Current top level object is empty.'） ==="
  for pair in \
    "bot_world:lid_world" \
    "bot_world:k11c-pcb" \
    "lid_world:k11c-pcb" \
    "bot_world:k11c-connectors" \
    "lid_world:k11c-connectors" \
    "bot_world:k11c-heatsink-fan" \
    "lid_world:k11c-heatsink-fan" \
    "bot_world:m3-fasteners" \
    "lid_world:m3-fasteners" \
    "bot_world:plug-sweeps" \
    "lid_world:plug-sweeps"; do
    a="${pair%%:*}"; b="${pair##*:}"
    cat > "${TMP_DIR}/chk_${a}_${b}.scad" <<EOF
intersection() {
  import("${TMP_DIR}/${a}.stl");
  import("${TMP_DIR}/${b}.stl");
}
EOF
    out="${TMP_DIR}/chk_${a}_${b}.stl"
    errf="${TMP_DIR}/chk_${a}_${b}.err"
    rc=0
    "$OPENSCAD_BIN" --export-format binstl -o "$out" "${TMP_DIR}/chk_${a}_${b}.scad" >"$errf" 2>&1 || rc=$?
    if grep -q "Current top level object is empty" "$errf"; then
      echo "PASS CLEAR: ${a} vs ${b} (confirmed empty intersection, rc=${rc})"
    elif [[ "$rc" -ne 0 ]]; then
      echo "FAIL ERROR: ${a} vs ${b} (openscad failed unexpectedly, rc=${rc})"
      cat "$errf"
      exit 1
    elif [[ -s "$out" && "$(wc -c < "$out")" -gt 84 ]]; then
      echo "FAIL OVERLAP: ${a} vs ${b}"
      python3 "$INSPECT_STL" "$out"
      exit 1
    else
      echo "FAIL UNKNOWN: ${a} vs ${b} (empty output without explicit empty-object message)"
      cat "$errf"
      exit 1
    fi
  done
} > "${OUT_VAL}/mesh-check.txt"
cat "${OUT_VAL}/mesh-check.txt"

# 3. 渲染预览图与分色剖面图（不同零件独立着色，便于清晰验收）
echo "[3/5] 渲染等轴、爆炸、正俯视、分色剖面与打印姿态预览 ..."
cat > "${TMP_DIR}/views.scad" <<EOF
use <${ROOT}/parts/bottom-shell.scad>
use <${ROOT}/parts/top-lid.scad>
use <${ROOT}/reference/parts/k11c-pcb.scad>
use <${ROOT}/reference/parts/k11c-connectors.scad>
use <${ROOT}/reference/parts/k11c-heatsink-fan.scad>
use <${ROOT}/reference/parts/m3-fasteners.scad>

mode = is_undef(mode) ? "iso" : mode;

module cut_box_y(y_keep_min) {
  translate([-40, y_keep_min, -30]) cube([200, 160, 90]);
}

module sec_part(col) {
  color(col) intersection() {
    children();
    cut_box_y(y_cut);
  }
}

module full_asm() {
  color("#2563EB") k11c_bottom_shell();
  color("#60A5FA", 0.72) k11c_top_lid();
  color("#1E6B45") k11c_ref_pcb();
  color("#CBD5E1") k11c_ref_connectors();
  color("#374151") k11c_ref_heatsink_fan();
  color("#D97706") k11c_ref_fasteners();
}

if (mode == "iso") {
  full_asm();
} else if (mode == "exploded") {
  color("#2563EB") k11c_bottom_shell();
  translate([0, 0, 24]) {
    color("#1E6B45") k11c_ref_pcb();
    color("#CBD5E1") k11c_ref_connectors();
    color("#374151") k11c_ref_heatsink_fan();
  }
  translate([0, 0, 62]) color("#60A5FA") k11c_top_lid();
  translate([0, 0, -14]) color("#D97706") k11c_ref_fasteners();
} else if (mode == "sec_y") {
  // 分色剖面：保留 Y >= y_cut 一侧，自 -Y 朝 +Y 观察
  sec_part("#1D4ED8") k11c_bottom_shell();
  sec_part("#60A5FA") k11c_top_lid();
  sec_part("#15803D") k11c_ref_pcb();
  sec_part("#94A3B8") k11c_ref_connectors();
  sec_part("#334155") k11c_ref_heatsink_fan();
  sec_part("#F59E0B") k11c_ref_fasteners();
} else if (mode == "lid_print") {
  translate([0, 0, ${LID_PRINT_Z}]) rotate([180, 0, 0]) color("#60A5FA") k11c_top_lid();
} else if (mode == "bot_print") {
  translate([0, 0, ${BOT_PRINT_Z}]) color("#2563EB") k11c_bottom_shell();
} else if (mode == "top_ortho") {
  color("#1E6B45") k11c_ref_pcb();
  color("#CBD5E1") k11c_ref_connectors();
  color("#374151", 0.5) k11c_ref_heatsink_fan();
  color("#60A5FA", 0.55) k11c_top_lid();
}
EOF

# 从主 IO 边 (+Y) 与右角 (+X) 视角展示等轴图；正俯视图用于对照原厂图纸验证无镜像
"$OPENSCAD_BIN" --quiet --render --projection=o --view=axes --imgsize=1500,950 --camera=55,38,11,55,0,135,380 -D 'mode="iso"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_isometric_axes.png" "${TMP_DIR}/views.scad"
"$OPENSCAD_BIN" --quiet --render --projection=o --view=axes --imgsize=1400,1000 --camera=55,38,34,58,0,132,460 -D 'mode="exploded"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_exploded_axes.png" "${TMP_DIR}/views.scad"
"$OPENSCAD_BIN" --quiet --render --projection=o --imgsize=1280,680 --camera=55,${SEC_LUG_Y},10,90,0,0,340 -D 'mode="sec_y"' -D "y_cut=${SEC_LUG_Y}" -o "${OUT_PREV}/kickpi_k11c_${VERSION}_section_lug.png" "${TMP_DIR}/views.scad"
"$OPENSCAD_BIN" --quiet --render --projection=o --imgsize=1280,680 --camera=55,${SEC_MID_Y},11,90,0,0,340 -D 'mode="sec_y"' -D "y_cut=${SEC_MID_Y}" -o "${OUT_PREV}/kickpi_k11c_${VERSION}_section_mid_y.png" "${TMP_DIR}/views.scad"
"$OPENSCAD_BIN" --quiet --render --projection=o --imgsize=1280,860 --camera=55,-38,14,45,0,30,390 -D 'mode="lid_print"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_lid_print_pose.png" "${TMP_DIR}/views.scad"
"$OPENSCAD_BIN" --quiet --render --projection=o --imgsize=1280,860 --camera=55,38,6,45,0,30,390 -D 'mode="bot_print"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_bot_print_pose.png" "${TMP_DIR}/views.scad"
"$OPENSCAD_BIN" --quiet --render --projection=o --imgsize=1200,860 --camera=55,37.5,12,0,0,0,260 -D 'mode="top_ortho"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_top_ortho.png" "${TMP_DIR}/views.scad"

# 4. 生成合并预设（含 arachne + detect_thin_wall），用 Bambu Studio CLI 排版（先用 --orient 0 --arrange 1 或显式间距）并切片校验
echo "[4/5] 调用 Bambu Studio CLI 排版并切片 (${BAMBU_VER}) ..."
python3 - <<PY
import json
from pathlib import Path

params = json.loads(Path("params/enclosure-params.json").read_text(encoding="utf-8"))
m = params["manufacturing"]
sys_dir = Path("${BAMBU_SYS}")

def load_merged(rel: str) -> dict:
    p = sys_dir / rel
    d = json.loads(p.read_text(encoding="utf-8"))
    if "inherits" in d:
        pn = d["inherits"]
        pp = p.parent / f"{pn}.json"
        if pp.exists():
            base = load_merged(str(pp.relative_to(sys_dir)))
            base.update(d)
            d = base
    return d

proc = load_merged("process/0.20mm Standard @BBL X1C.json")
proc.update({
    "layer_height": str(m["layerHeightMm"]),
    "wall_loops": str(m["wallLoops"]),
    "wall_generator": str(m["wallGenerator"]),
    "detect_thin_wall": str(m["detectThinWall"]),
    "top_shell_layers": str(m["topShellLayers"]),
    "bottom_shell_layers": str(m["bottomShellLayers"]),
    "sparse_infill_density": str(m["sparseInfillDensity"]),
    "sparse_infill_pattern": str(m["sparseInfillPattern"]),
    "enable_support": str(m["enableSupport"]),
    "brim_type": str(m["brimType"]),
    "curr_bed_type": str(m["bedType"]),
})
proc.pop("inherits", None)
Path("${TMP_DIR}/process_petg_x1c.json").write_text(json.dumps(proc, ensure_ascii=False, indent=2), encoding="utf-8")

mach = load_merged("machine/Bambu Lab X1 Carbon 0.4 nozzle.json")
mach.update({"curr_bed_type": str(m["bedType"])})
mach.pop("inherits", None)
Path("${TMP_DIR}/machine_x1c.json").write_text(json.dumps(mach, ensure_ascii=False, indent=2), encoding="utf-8")

fil = load_merged(f"filament/{m['filamentPreset']}.json")
fil.pop("inherits", None)
fil["default_filament_colour"] = [str(m["filamentColorHex"])]
fil["filament_colour"] = [str(m["filamentColorHex"])]
Path("${TMP_DIR}/filament_petg.json").write_text(json.dumps(fil, ensure_ascii=False, indent=2), encoding="utf-8")
PY

# 为确保双件在 256×256 热床间距 >= plateGapMm (10 mm)，先预置平移后 STL 坐标再用 --arrange 0 保持确定间距
python3 - <<PY
import struct, json
from pathlib import Path

def read_bounds(stl_path: Path):
    data = stl_path.read_bytes()
    n = struct.unpack("<I", data[80:84])[0]
    xs, ys, zs = [], [], []
    off = 84
    for _ in range(n):
        vals = struct.unpack("<12fH", data[off:off+50])
        for i in range(3, 12, 3):
            xs.append(vals[i]); ys.append(vals[i+1]); zs.append(vals[i+2])
        off += 50
    return min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)

def translate_stl(src: Path, dst: Path, dx: float, dy: float, dz: float):
    data = bytearray(src.read_bytes())
    n = struct.unpack("<I", data[80:84])[0]
    off = 84
    for _ in range(n):
        vals = list(struct.unpack("<12fH", data[off:off+50]))
        for i in range(3, 12, 3):
            vals[i] += dx; vals[i+1] += dy; vals[i+2] += dz
        data[off:off+50] = struct.pack("<12fH", *vals)
        off += 50
    dst.write_bytes(data)

gap = ${PLATE_GAP}
bot = Path("${BOT_STL}")
lid = Path("${LID_STL}")
bx0, bx1, by0, by1, bz0, bz1 = read_bounds(bot)
lx0, lx1, ly0, ly1, lz0, lz1 = read_bounds(lid)
bw, bd = bx1 - bx0, by1 - by0
lw, ld = lx1 - lx0, ly1 - ly0
total_d = bd + gap + ld
# 居中放到 256×256 热床（128, 128）
y_start = 128.0 - total_d / 2.0
translate_stl(bot, Path("${TMP_DIR}/kickpi_k11c_bottom_shell_${VERSION}.stl"), 128.0 - (bx0 + bx1) / 2.0, y_start - by0, -bz0)
translate_stl(lid, Path("${TMP_DIR}/kickpi_k11c_top_lid_${VERSION}.stl"), 128.0 - (lx0 + lx1) / 2.0, y_start + bd + gap - ly0, -lz0)
print(f"确定性排版: bottom Y=[{y_start:.2f},{y_start+bd:.2f}], gap={gap:.1f}mm, top Y=[{y_start+bd+gap:.2f},{y_start+total_d:.2f}] (bed 0..256)")
PY

SLICE_OUT="${TMP_DIR}/slice_out"
mkdir -p "$SLICE_OUT"
(cd "$TMP_DIR" && "$BAMBU_BIN" \
  --load-settings "${TMP_DIR}/machine_x1c.json;${TMP_DIR}/process_petg_x1c.json" \
  --load-filaments "${TMP_DIR}/filament_petg.json" \
  --arrange 0 --orient 0 \
  --slice 0 \
  --outputdir "$SLICE_OUT" \
  --export-3mf "plate_sliced.3mf" \
  "${TMP_DIR}/kickpi_k11c_bottom_shell_${VERSION}.stl" \
  "${TMP_DIR}/kickpi_k11c_top_lid_${VERSION}.stl") > "${TMP_DIR}/bambu_cli.log" 2>&1

# 从已切片项目 3MF 剥离内嵌 G-code，得到轻量化项目 3MF（保留全部配置与 slice_info.config；G-code 不入库）
python3 - <<PY
import zipfile
from pathlib import Path
src = Path("${SLICE_OUT}/plate_sliced.3mf")
dst = Path("${OUT_3MF}")
with zipfile.ZipFile(src, "r") as zin, zipfile.ZipFile(dst, "w", compression=zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        if "gcode" in item.filename.lower():
            continue
        zout.writestr(item, zin.read(item.filename))
PY

# 复开轻量化 3MF 执行独立切片校验
REOPEN_OUT="${TMP_DIR}/reopen_out"
mkdir -p "$REOPEN_OUT"
(cd "$TMP_DIR" && "$BAMBU_BIN" --slice 0 --outputdir "$REOPEN_OUT" "$OUT_3MF") > "${TMP_DIR}/reopen.log" 2>&1

# 5. 复核 3MF 并写出报告与 manifest.json
echo "[5/5] 复核 3MF 与生成 validation 报告 ..."
python3 - <<PY
import hashlib, json, zipfile, xml.etree.ElementTree as ET
from pathlib import Path

threemf = Path("${OUT_3MF}")
bot_stl = Path("${BOT_STL}")
lid_stl = Path("${LID_STL}")

with zipfile.ZipFile(threemf) as z:
    names = z.namelist()
    assert "Metadata/slice_info.config" in names
    assert "Metadata/project_settings.config" in names
    assert not any("gcode" in n.lower() for n in names), f"轻量 3MF 不应残留任何 gcode 条目: {[n for n in names if 'gcode' in n.lower()]}"
    slice_xml = z.read("Metadata/slice_info.config").decode("utf-8")
    proj_cfg = json.loads(z.read("Metadata/project_settings.config").decode("utf-8"))
    plate_json = json.loads(z.read("Metadata/plate_1.json").decode("utf-8")) if "Metadata/plate_1.json" in names else {}
    if "Metadata/plate_1.png" in names:
        Path("${OUT_PREV}/kickpi_k11c_${VERSION}_plate_preview.png").write_bytes(z.read("Metadata/plate_1.png"))

root = ET.fromstring(slice_xml)
plates = root.findall("plate")
assert len(plates) == 1
plate = plates[0]
meta = {m.attrib.get("key"): m.attrib.get("value") for m in plate.findall("metadata")}
objs = plate_json.get("bbox_objects") or plate.findall("object")
assert len(objs) == 2, f"期望 2 件对象，实际 {len(objs)}"
fils = [f.attrib for f in plate.findall("filament")]

def sha256(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()

sha3mf = sha256(threemf)
report = [
    f"3MF SHA256: {sha3mf}",
    f"${BAMBU_VER} CLI: slice all plates exit 0; reopen stripped 3MF slice exit 0",
    f"Plates: {len(plates)} | Objects on plate 1: {len(objs)} | Plate Y gap: ${PLATE_GAP} mm",
    f"Printer: {proj_cfg.get('printer_settings_id')} | Process: {proj_cfg.get('print_settings_id')}",
    f"Filament: {proj_cfg.get('filament_settings_id')} (filament_ids={proj_cfg.get('filament_ids')}, color={proj_cfg.get('filament_colour')}; local BambuStudio.conf AMS4 = GFG99 Generic PETG)",
    f"Bed: {proj_cfg.get('curr_bed_type')} | layer_height={proj_cfg.get('layer_height')} mm | walls={proj_cfg.get('wall_loops')} ({proj_cfg.get('wall_generator')}, detect_thin_wall={proj_cfg.get('detect_thin_wall')}) | top/bottom={proj_cfg.get('top_shell_layers')}/{proj_cfg.get('bottom_shell_layers')} | infill={proj_cfg.get('sparse_infill_density')} {proj_cfg.get('sparse_infill_pattern')} | support={proj_cfg.get('enable_support')}",
    f"Objects outside plate: {meta.get('outside', 'unknown')} | Support used: {meta.get('support_used', 'unknown')}",
    f"Estimated time (s): {meta.get('prediction', 'unknown')} | Weight (g): {meta.get('weight', 'unknown')}",
    f"Filament breakdown: {json.dumps(fils, ensure_ascii=False)}",
    "Note: Embedded Metadata/plate_1.gcode was stripped after CLI slice verification; CLI assigns tray 1 for single-material 3MF. Open in Bambu Studio, select AMS 4 (verify real spool brand/color/dryness & PEI plate), re-slice, then print.",
    "Physical board revision, hole ID (M2.5 vs M3), heatsink+fan height, plug boots, self-tap torque, and thermal soak remain pending."
]
Path("${OUT_VAL}/plate-${VERSION}-check.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
print("\n".join(report))

src_files = [
    "project.json",
    "directory.meta.json",
    "docs/board-reference.json",
    "params/enclosure-params.json",
    "params/norman-wordmark-loops.json",
    "component-composition.scad",
    ".ndds/semantic-object-registry.json",
    "parts/bottom-shell.scad",
    "parts/top-lid.scad",
    "reference/parts/k11c-pcb.scad",
    "reference/parts/k11c-connectors.scad",
    "reference/parts/k11c-heatsink-fan.scad",
    "reference/parts/m3-fasteners.scad",
    "scripts/build_enclosure_shapes.py",
    "scripts/export_and_slice.sh",
]
manifest = {
    "schema": "k11c.print-package.v2",
    "version": "${VERSION}",
    "units": "mm",
    "coordinateSystem": "right-handed-3d (x=x_cad, y=75-y_cad, z=z; +X x +Y = +Z)",
    "printer": "Bambu Lab X1 Carbon 0.4 nozzle",
    "materialReference": "Generic PETG (GFG99, AMS slot 4 ref; 3MF assigns tray 1 — remap to AMS 4 before printing)",
    "sources": {p: sha256(Path(p)) for p in src_files},
    "printableParts": [
        {
            "partId": "bottom-shell",
            "stl": str(bot_stl.relative_to(Path("${ROOT}"))),
            "sha256": sha256(bot_stl),
            "quantity": 1,
            "orientation": f"exterior flat base down on bed (translate Z +{float('${BOT_PRINT_Z}'):.1f} mm -> Z_bed=0)",
            "supportRequired": False,
            "postPrintNote": "Pierce 0.2 mm sacrificial bridge layer inside each of the 4 bottom counterbores before inserting screws.",
        },
        {
            "partId": "top-lid",
            "stl": str(lid_stl.relative_to(Path("${ROOT}"))),
            "sha256": sha256(lid_stl),
            "quantity": 1,
            "orientation": f"flipped 180 deg around X, exterior roof down on bed (translate Z +{float('${LID_PRINT_Z}'):.1f} mm -> Z_bed=0)",
            "supportRequired": False,
            "postPrintNote": "Zero nut pockets and zero cantilevered mullions; 4 solid Ø10.4 mm self-tap bosses (Ø2.5 mm blind pilot).",
        },
    ],
    "hardwareNotPrinted": [
        {"item": "M3x16 or ST2.9x16 cup-head (socket-head) self-tapping screw (12~18 mm compatible)", "quantity": 4, "purpose": "Drive upward through bottom counterbores directly into solid top-lid lugs"},
        {"item": "M2.5 or M3 short PCB screws (optional; measure hole ID first)", "quantity": 4, "purpose": "Optional direct PCB retention into corner standoffs"},
        {"item": "Stick-on silicone feet Ø8~10 mm (optional)", "quantity": 4, "purpose": "Elevate bottom intake slots off desk for extra convection"},
    ],
    "plate3mf": {
        "path": str(threemf.relative_to(Path("${ROOT}"))),
        "kind": "sliced-validated-lightweight-project-3mf (G-code stripped after CLI slice verification; re-slice and select AMS 4 in Bambu Studio)",
        "sha256": sha3mf,
        "plates": len(plates),
        "objects": len(objs),
        "plateGapMm": float("${PLATE_GAP}"),
        "estimatedTimeSeconds": meta.get("prediction"),
        "estimatedWeightGrams": meta.get("weight"),
        "outsidePlate": meta.get("outside"),
        "supportUsed": meta.get("support_used"),
    },
    "pendingGates": [
        "Verify physical board revision (V1.1 vs V1.2), hole ID (M2.5 vs M3), PCB thickness, heatsink+fan total height (including screw heads)",
        "Verify actual mated plug boots on DC 12V, USB-C OTG, 3.5 mm, HDMI, USB-A, RJ45, PH2.0, TF card, and cables",
        "Confirm actual filament brand/color/dryness in X1C AMS slot 4, 0.4 mm nozzle, Textured PEI plate; remap tray 1 -> AMS 4 and re-slice",
        "Verify first-layer bed adhesion, self-tap screw torque, button/LED/WiFi check, and continuous ad-playback thermal soak",
    ],
}
Path("${OUT_VAL}/manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
PY

echo "v1.2 全部完成！"
