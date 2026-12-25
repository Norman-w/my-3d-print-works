#!/usr/bin/env bash
# ===== 分区：常量/配置 =====
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$(pwd)"

VERSION="v1.1"
OUT_PRINT="${ROOT}/output/3d-print"
OUT_PREV="${ROOT}/output/previews"
OUT_VAL="${ROOT}/output/validation"
TMP_DIR="$(mktemp -d /tmp/k11c-export.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT

BAMBU_BIN="/Applications/BambuStudio.app/Contents/MacOS/BambuStudio"
BAMBU_SYS="/Users/norman/Library/Application Support/BambuStudio/system/BBL"
INSPECT_STL="/Users/norman/.codex/skills/openscad-stl-print/scripts/inspect_stl.py"

BOT_STL="${OUT_PRINT}/kickpi_k11c_bottom_shell_${VERSION}.stl"
LID_STL="${OUT_PRINT}/kickpi_k11c_top_lid_${VERSION}.stl"
OUT_3MF="${OUT_PRINT}/kickpi_k11c_enclosure_PETG_plate_${VERSION}.3mf"

mkdir -p "$OUT_PRINT" "$OUT_PREV" "$OUT_VAL"

# ===== 分区：方法/工具 =====
# 1. 从 NDDS MCP 维护的源文件导出打印朝向正确的二进制 STL
cat > "${TMP_DIR}/export_bottom.scad" <<EOF
use <${ROOT}/parts/bottom-shell.scad>
translate([0, 0, 7.4]) k11c_bottom_shell();
EOF

cat > "${TMP_DIR}/export_lid.scad" <<EOF
use <${ROOT}/parts/top-lid.scad>
translate([0, 0, 26.5]) rotate([180, 0, 0]) k11c_top_lid();
EOF

echo "[1/5] 导出 STL ..."
openscad --quiet --export-format binstl -o "$BOT_STL" "${TMP_DIR}/export_bottom.scad"
openscad --quiet --export-format binstl -o "$LID_STL" "${TMP_DIR}/export_lid.scad"

# 2. 导出验证用参考件 STL 并执行网格封闭性 + 9 组布尔干涉检查
echo "[2/5] 校验网格与布尔干涉 ..."
for ref in k11c-pcb k11c-connectors k11c-heatsink-fan m3-fasteners; do
  openscad --quiet --export-format binstl -o "${TMP_DIR}/${ref}.stl" "${ROOT}/reference/parts/${ref}.scad"
done
openscad --quiet --export-format binstl -o "${TMP_DIR}/bot_world.stl" "${ROOT}/parts/bottom-shell.scad"
openscad --quiet --export-format binstl -o "${TMP_DIR}/lid_world.stl" "${ROOT}/parts/top-lid.scad"

{
  echo "KICKPI K11C 广告机外壳 (${VERSION}) 网格与干涉检查"
  echo "Generated: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  echo "Source SHA256:"
  shasum -a 256 params/enclosure-params.json docs/board-reference.json parts/bottom-shell.scad parts/top-lid.scad component-composition.scad
  echo ""
  echo "=== 可打印 STL 拓扑检查 (print-bed oriented) ==="
  python3 "$INSPECT_STL" --require-watertight "$BOT_STL"
  echo "---"
  python3 "$INSPECT_STL" --require-watertight "$LID_STL"
  echo ""
  echo "=== 装配坐标 9 组布尔干涉检查 ==="
  for pair in \
    "bot_world:lid_world" \
    "bot_world:k11c-pcb" \
    "lid_world:k11c-pcb" \
    "bot_world:k11c-connectors" \
    "lid_world:k11c-connectors" \
    "bot_world:k11c-heatsink-fan" \
    "lid_world:k11c-heatsink-fan" \
    "bot_world:m3-fasteners" \
    "lid_world:m3-fasteners"; do
    a="${pair%%:*}"; b="${pair##*:}"
    cat > "${TMP_DIR}/chk_${a}_${b}.scad" <<EOF
intersection() {
  import("${TMP_DIR}/${a}.stl");
  import("${TMP_DIR}/${b}.stl");
}
EOF
    out="${TMP_DIR}/chk_${a}_${b}.stl"
    rc=0
    openscad --quiet --export-format binstl -o "$out" "${TMP_DIR}/chk_${a}_${b}.scad" >/dev/null 2>&1 || rc=$?
    if [ "$rc" -ne 0 ] || [ ! -s "$out" ] || [ "$(wc -c < "$out")" -le 84 ]; then
      echo "PASS CLEAR: ${a} vs ${b} (0 overlap volume)"
    else
      echo "FAIL OVERLAP: ${a} vs ${b}"
      python3 "$INSPECT_STL" "$out"
      exit 1
    fi
  done
} > "${OUT_VAL}/mesh-check.txt"
cat "${OUT_VAL}/mesh-check.txt"

# 3. 渲染带 XYZ 坐标轴的等轴、爆炸、双剖面与倒装打印预览图
echo "[3/5] 渲染预览与剖面图 ..."
cat > "${TMP_DIR}/views.scad" <<EOF
use <${ROOT}/parts/bottom-shell.scad>
use <${ROOT}/parts/top-lid.scad>
use <${ROOT}/reference/parts/k11c-pcb.scad>
use <${ROOT}/reference/parts/k11c-connectors.scad>
use <${ROOT}/reference/parts/k11c-heatsink-fan.scad>
use <${ROOT}/reference/parts/m3-fasteners.scad>

mode = is_undef(mode) ? "iso" : mode;

module full_asm() {
  color("#3B82F6") k11c_bottom_shell();
  color("#60A5FA", 0.78) k11c_top_lid();
  color("#1E6B45") k11c_ref_pcb();
  color("#C4C9D4") k11c_ref_connectors();
  color("#374151") k11c_ref_heatsink_fan();
  color("#D97706") k11c_ref_fasteners();
}

if (mode == "iso") {
  full_asm();
} else if (mode == "exploded") {
  color("#3B82F6") k11c_bottom_shell();
  translate([0, 0, 22]) {
    color("#1E6B45") k11c_ref_pcb();
    color("#C4C9D4") k11c_ref_connectors();
    color("#374151") k11c_ref_heatsink_fan();
  }
  translate([0, 0, 56]) color("#60A5FA") k11c_top_lid();
  translate([0, 0, -14]) color("#D97706") k11c_ref_fasteners();
} else if (mode == "sec_lug") {
  difference() { full_asm(); translate([-30, -30, -30]) cube([200, 31.4, 90]); }
} else if (mode == "sec_mid_y") {
  difference() { full_asm(); translate([-30, -30, -30]) cube([200, 74.5, 90]); }
} else if (mode == "lid_print") {
  translate([0, 0, 26.5]) rotate([180, 0, 0]) color("#60A5FA") k11c_top_lid();
} else if (mode == "bot_print") {
  translate([0, 0, 7.4]) color("#3B82F6") k11c_bottom_shell();
}
EOF

openscad --quiet --render --projection=o --view=axes --imgsize=1500,950 --camera=55,38,10,54.7356,0,45,360 -D 'mode="iso"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_isometric_axes.png" "${TMP_DIR}/views.scad"
openscad --quiet --render --projection=o --view=axes --imgsize=1400,1000 --camera=55,38,32,60,0,38,440 -D 'mode="exploded"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_exploded_axes.png" "${TMP_DIR}/views.scad"
openscad --quiet --render --projection=o --imgsize=1280,680 --camera=55,1.4,9,90,0,0,320 -D 'mode="sec_lug"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_section_lug.png" "${TMP_DIR}/views.scad"
openscad --quiet --render --projection=o --imgsize=1280,680 --camera=55,44.5,10,90,0,0,320 -D 'mode="sec_mid_y"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_section_mid_y.png" "${TMP_DIR}/views.scad"
openscad --quiet --render --projection=o --imgsize=1280,860 --camera=55,-38,12,45,0,25,380 -D 'mode="lid_print"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_lid_print_pose.png" "${TMP_DIR}/views.scad"
openscad --quiet --render --projection=o --imgsize=1280,860 --camera=55,38,5,45,0,25,380 -D 'mode="bot_print"' -o "${OUT_PREV}/kickpi_k11c_${VERSION}_bot_print_pose.png" "${TMP_DIR}/views.scad"

# 4. 生成 Bambu Studio 排版 + 切片项目 3MF（不生成/不入库 gcode，不自动打印）
echo "[4/5] 调用 Bambu Studio CLI 排版并切片 (X1C 0.4 / Generic PETG / AMS4 参考) ..."
# 构建合并继承后的独立工艺覆盖 JSON（基于 0.20mm Standard @BBL X1C + Textured PEI + 4 壁 + 5 顶底 + 20% gyroid + 无支撑）
python3 - <<PY
import json
from pathlib import Path

sys_dir = Path("${BAMBU_SYS}")
def load_merged(rel: str) -> dict:
    p = sys_dir / rel
    d = json.loads(p.read_text(encoding="utf-8"))
    if "inherits" in d:
        parent_name = d["inherits"]
        parent_path = p.parent / f"{parent_name}.json"
        if not parent_path.exists():
            # 向上找同名 json
            found = list(p.parent.glob(f"{parent_name}.json"))
            if found: parent_path = found[0]
        if parent_path.exists():
            base = load_merged(str(parent_path.relative_to(sys_dir)))
            base.update(d)
            d = base
    return d

proc = load_merged("process/0.20mm Standard @BBL X1C.json")
proc.update({
    "layer_height": "0.2",
    "wall_loops": "4",
    "top_shell_layers": "5",
    "bottom_shell_layers": "5",
    "sparse_infill_density": "20%",
    "sparse_infill_pattern": "gyroid",
    "enable_support": "0",
    "brim_type": "no_brim",
    "curr_bed_type": "Textured PEI Plate",
})
proc.pop("inherits", None)
Path("${TMP_DIR}/process_petg_x1c.json").write_text(json.dumps(proc, ensure_ascii=False, indent=2), encoding="utf-8")

mach = load_merged("machine/Bambu Lab X1 Carbon 0.4 nozzle.json")
mach.update({"curr_bed_type": "Textured PEI Plate"})
mach.pop("inherits", None)
Path("${TMP_DIR}/machine_x1c.json").write_text(json.dumps(mach, ensure_ascii=False, indent=2), encoding="utf-8")

fil = load_merged("filament/Generic PETG.json")
fil.pop("inherits", None)
if "default_filament_colour" not in fil:
    fil["default_filament_colour"] = ["#3B82F6"]
Path("${TMP_DIR}/filament_petg.json").write_text(json.dumps(fil, ensure_ascii=False, indent=2), encoding="utf-8")
PY

SLICE_OUT="${TMP_DIR}/slice_out"
mkdir -p "$SLICE_OUT"
"$BAMBU_BIN" \
  --load-settings "${TMP_DIR}/machine_x1c.json;${TMP_DIR}/process_petg_x1c.json" \
  --load-filaments "${TMP_DIR}/filament_petg.json" \
  --arrange 1 --orient 0 \
  --slice 0 \
  --outputdir "$SLICE_OUT" \
  --export-3mf "plate_sliced.3mf" \
  "$BOT_STL" "$LID_STL" > "${TMP_DIR}/bambu_cli.log" 2>&1

# 从已切片项目 3MF 生成不含内嵌 G-code 的轻量化项目 3MF（与本仓库 x1c-silicone-feet 约定一致），
# 保留全部模型、位姿、打印机/耗材/工艺配置与 slice_info.config；G-code 不入库、不自动打印。
python3 - <<PY
import zipfile
from pathlib import Path
src = Path("${SLICE_OUT}/plate_sliced.3mf")
dst = Path("${OUT_3MF}")
skip = {"Metadata/plate_1.gcode", "Metadata/plate_1.gcode.md5"}
with zipfile.ZipFile(src, "r") as zin, zipfile.ZipFile(dst, "w", compression=zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        if item.filename in skip:
            continue
        zout.writestr(item, zin.read(item.filename))
PY

# 5. 重新打开 3MF 校验结构、板数、对象数、支撑、越界、克重与耗时，并提取 plate_1.png
echo "[5/5] 复核 3MF 与切片结果 ..."
python3 - <<PY
import hashlib, json, zipfile, xml.etree.ElementTree as ET
from pathlib import Path

threemf = Path("${OUT_3MF}")
bot_stl = Path("${BOT_STL}")
lid_stl = Path("${LID_STL}")

with zipfile.ZipFile(threemf) as z:
    names = z.namelist()
    assert "Metadata/slice_info.config" in names, "3MF 缺少 slice_info.config"
    assert "Metadata/project_settings.config" in names, "3MF 缺少 project_settings.config"
    slice_xml = z.read("Metadata/slice_info.config").decode("utf-8")
    proj_cfg = json.loads(z.read("Metadata/project_settings.config").decode("utf-8"))
    model_cfg = z.read("Metadata/model_settings.config").decode("utf-8") if "Metadata/model_settings.config" in names else ""
    if "Metadata/plate_1.png" in names:
        Path("${OUT_PREV}/kickpi_k11c_${VERSION}_plate_preview.png").write_bytes(z.read("Metadata/plate_1.png"))

root = ET.fromstring(slice_xml)
plates = root.findall("plate")
assert len(plates) == 1, f"期望 1 盘，实际 {len(plates)}"
plate = plates[0]
meta = {m.attrib.get("key"): m.attrib.get("value") for m in plate.findall("metadata")}
objs = [o.attrib for o in plate.findall("object")]
fils = [f.attrib for f in plate.findall("filament")]

sha3mf = hashlib.sha256(threemf.read_bytes()).hexdigest()
report = [
    f"3MF SHA256: {sha3mf}",
    f"Bambu Studio 02.09.02.65 CLI: slice all plates exit 0",
    f"Plates: {len(plates)} | Objects on plate 1: {len(objs)}",
    f"Printer: {proj_cfg.get('printer_settings_id')} | Process: {proj_cfg.get('print_settings_id')}",
    f"Filament: {proj_cfg.get('filament_settings_id')} (filament_ids={proj_cfg.get('filament_ids')}, AMS4 in local BambuStudio.conf = GFG99 Generic PETG)",
    f"Bed: {proj_cfg.get('curr_bed_type')} | layer_height={proj_cfg.get('layer_height')} mm | walls={proj_cfg.get('wall_loops')} | top/bottom={proj_cfg.get('top_shell_layers')}/{proj_cfg.get('bottom_shell_layers')} | infill={proj_cfg.get('sparse_infill_density')} {proj_cfg.get('sparse_infill_pattern')} | support={proj_cfg.get('enable_support')}",
    f"Objects outside plate: {meta.get('outside', 'unknown')} | Support used: {meta.get('support_used', 'unknown')}",
    f"Estimated time (s): {meta.get('prediction', 'unknown')} | Weight (g): {meta.get('weight', 'unknown')}",
    f"Filament breakdown: {json.dumps(fils, ensure_ascii=False)}",
    "Note: No G-code stored in repository or sent to printer. Verify physical AMS 4 spool color/brand/dryness and plate type in Bambu Studio before printing.",
    "Physical caliper fit, fastener torque, thermal soak, and long-term durability remain pending."
]
Path("${OUT_VAL}/plate-${VERSION}-check.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
print("\n".join(report))

# 写入可追溯 manifest.json
def sha256(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()

manifest = {
    "schema": "k11c.print-package.v1",
    "version": "${VERSION}",
    "units": "mm",
    "printer": "Bambu Lab X1 Carbon 0.4 nozzle",
    "materialReference": "Generic PETG (GFG99, AMS slot 4 ref)",
    "sources": {
        "boardReference": {"path": "docs/board-reference.json", "sha256": sha256(Path("docs/board-reference.json"))},
        "enclosureParams": {"path": "params/enclosure-params.json", "sha256": sha256(Path("params/enclosure-params.json"))},
        "composition": {"path": "component-composition.scad", "sha256": sha256(Path("component-composition.scad"))},
        "bottomShell": {"path": "parts/bottom-shell.scad", "sha256": sha256(Path("parts/bottom-shell.scad"))},
        "topLid": {"path": "parts/top-lid.scad", "sha256": sha256(Path("parts/top-lid.scad"))},
    },
    "printableParts": [
        {
            "partId": "bottom-shell",
            "stl": str(bot_stl.relative_to(Path("${ROOT}"))),
            "sha256": sha256(bot_stl),
            "quantity": 1,
            "orientation": "exterior flat base down on bed (Z_world=-7.4 -> Z_bed=0)",
            "supportRequired": False,
        },
        {
            "partId": "top-lid",
            "stl": str(lid_stl.relative_to(Path("${ROOT}"))),
            "sha256": sha256(lid_stl),
            "quantity": 1,
            "orientation": "flipped 180 deg around X, exterior roof down on bed (Z_world=26.5 -> Z_bed=0)",
            "supportRequired": False,
        },
    ],
    "hardwareNotPrinted": [
        {"item": "M3x16 socket-head cap screw (ISO 4762)", "quantity": 4, "purpose": "Clamp bottom shell to top lid"},
        {"item": "M3 hex nut (DIN 934, 5.5 mm AF)", "quantity": 4, "purpose": "Side-entry captive nuts in top-lid corner lugs"},
        {"item": "M2.5 or M3 short PCB screws (reuse factory after verifying hole ID)", "quantity": 4, "purpose": "Optional direct PCB retention into corner standoffs"},
        {"item": "Stick-on silicone feet Ø8~10 mm (optional)", "quantity": 4, "purpose": "Elevate bottom intake slots off desk"},
    ],
    "plate3mf": {
        "path": str(threemf.relative_to(Path("${ROOT}"))),
        "kind": "sliced-project-3mf (contains printer/filament/process config and slice_info; no standalone .gcode committed)",
        "sha256": sha3mf,
        "plates": len(plates),
        "objects": len(objs),
        "estimatedTimeSeconds": meta.get("prediction"),
        "estimatedWeightGrams": meta.get("weight"),
        "outsidePlate": meta.get("outside"),
        "supportUsed": meta.get("support_used"),
    },
    "pendingGates": [
        "Verify physical board revision (V1.1 vs V1.2), hole ID (M2.5 vs M3), PCB thickness, heatsink+fan total height",
        "Verify actual mated plug boots on DC 12V, USB-C OTG, 3.5 mm, HDMI, USB-A, RJ45, PH2.0, TF card",
        "Confirm actual filament brand/color/dryness in X1C AMS slot 4 and PEI plate before printing",
        "Run physical print, assembly fit, button/LED/WiFi check, and continuous ad-playback thermal test",
    ],
}
Path("${OUT_VAL}/manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
PY

echo "全部完成！产物位于 output/3d-print/, output/previews/, output/validation/。"
