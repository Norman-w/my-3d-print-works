# KICKPI K11C（RK3566）广告机外壳

**状态：`sliced`（v1.2 — 已修复 v1.1 盲审的左手系镜像错误与多项 P0/P1 问题，并完成两轮盲审整改：修复 NDDS `loft` 顶点环顺逆向导致的负体积分离壳，确保 STL 与 3MF 内两件均为单连通正有向体积闭合流形；按用户要求改为 4× 杯头自攻螺钉直锁实心外耳；已完成 NDDS MCP 幂等重放与注册表同步、原厂 CAD 俯视叠加校核、11 组严格布尔干涉检查含 25 mm 插头扫掠体、分色剖面验收及 Bambu Lab X1C 0.4 / Generic PETG（AMS 4 参考）整盘 3MF 切片复开校验。未自动打印、未完成实物卡尺核对与热测试。）**

> **v1.1 废弃声明**：提交 `78ff32c` 的 v1.1 因直接将 2D 俯视图坐标写入 3D 右手系造成镜像反掉（盲审 P0-1），且存在螺母槽悬空桥接、开窗过窄等问题，**已从 `output/` 清除，严禁打印 v1.1**。

![KICKPI K11C 广告机外壳 v1.2 等轴预览](output/previews/kickpi_k11c_v1.2_isometric_axes.png)

## 分件双色打印（2026-12-26 用户指定）

独立单件 3MF，保持 v1.2 原 STL 和打印朝向、X1C 0.4mm / PETG / 0.20mm 原参数；均已真实切片、复开切片、确认不越界且无需支撑。打印一件并取下后再打另一件。

| 3MF | 颜色 / 发送时AMS映射 | 预计时间 | 重量 |
|---|---|---:|---:|
| [底壳](output/3d-print/kickpi_k11c_bottom_shell_v1.2_black_AMS4.3mf) | 黑色 / 4 | 1h03m26s | 32.42g |
| [Norman凹刻顶盖](output/3d-print/kickpi_k11c_top_lid_v1.2_white_AMS2.3mf) | 白色 / 2 | 1h48m48s | 52.58g |

3MF 单材的内部耗材编号仍为 1；实际发送时按表选择 AMS 槽，核对实物耗材、颜色和热床。重建脚本：`python3 scripts/slice_separate_plates.py`。验证记录：`output/validation/separate-plates-v1.2.json`。

## 整盘切片与打印指引（Bambu Lab X1C / AMS 4）

- 用 Bambu Studio 打开 [kickpi_k11c_enclosure_PETG_plate_v1.2.3mf](output/3d-print/kickpi_k11c_enclosure_PETG_plate_v1.2.3mf)（1 盘 2 件，**Y 向间距 10.0 mm**，已剥离内嵌 G-code，**未自动下发打印**）。
- **打印前必做**：
  1. 本机 `BambuStudio.conf` 记录当前 X1C 的 **AMS 4 槽位为 `GFG99`（Generic PETG）**（1/2/4 槽均为 `GFG99`，配置中无品牌/颜色/烘干记录）。CLI 单材 3MF 默认映射托盘 1（颜色 `#3B82F6`），请在 Bambu Studio 中**核对实物 AMS 4 耗材、0.4 mm 喷嘴与 Textured PEI Plate，将对象手动映射到 AMS 4 后重新切片再发送打印**。
  2. 工艺：`0.20 mm` 层高、4 壁（**`arachne`**，`detect_thin_wall=1`）、5 顶/底实心层、20% gyroid 填充、`enable_support=0`、`no_brim`。
  3. 预估耗时：**10,281 秒（约 2 小时 51 分钟）**；耗材：**84.91 g（27.80 m）**；越界：`false`；支撑：`false`。
  4. 详见 [plate-v1.2-check.txt](output/validation/plate-v1.2-check.txt)。

![一盘两件排版预览（10 mm 间距）](output/previews/kickpi_k11c_v1.2_plate_preview.png)

## 原厂 CAD 俯视叠加校核（右手系修正证明）

本版通过 `x_model = x_cad, y_model = 75.0 - y_cad, z_model = z` 严格转换为右手系（`(+X)×(+Y)=(+Z)`，`det=+1`），正俯视图直接叠加原厂 `K11C_V1.1` 正交尺寸图，四角安装孔、主 IO 六口、TF/MIPI/RTC/SPK/MIC、GPIO/eDP/PH2.0、三按键、双 LED 观景孔、双 Wi-Fi IPEX 天线及 40×40 mm 风扇格栅全部零镜像对齐：

![原厂 CAD 俯视叠加校验图](output/previews/kickpi_k11c_v1.2_cad_overlay.png)

## 结构与机械契约（v1.2 杯头自攻螺钉版）

- **工艺/材料**：FDM，Bambu Lab X1 Carbon 0.4 mm 喷嘴，PETG（RF 透明，不屏蔽 Wi-Fi/BT）。
- **单位/坐标**：mm；右手系，PCB 左下（GPIO/eDP/PH2.0 左端）为 XY 原点，`+X` 沿排针/主 IO 向网口/按键，`+Y` 由排针边指向主 IO 边，`+Z` 指向元件面，`Z = 0.0` 为 PCB 背面。
- **外形与净空**：
  - 主体：**120.0 × 83.4 × 36.9 mm**（含 4 个外耳总尺寸 **138.8 × 83.6 × 36.9 mm**；壁厚/底板/顶盖统一 **2.4 mm**）。
  - 分型面 `Z = +1.6 mm`：底壳实体高 **9.0 mm**（`Z = -7.4..+1.6`，另加 **1.8 mm** 内插定位唇边，故 STL 包围盒总高 **10.8 mm**）；顶盖高 **27.9 mm**（`Z = +1.6..+29.5`）；合盖后总高 `9.0 + 27.9 = 36.9 mm`。
  - 内部净空：PCB 背面 **5.0 mm**；正面 **25.5 mm**（兼容双层 USB-A ≈16 mm 与保守散热器+4010 风扇包络 ≈22.2 mm，并留出风扇螺丝帽与走线余量）。
- **紧固与打印**：
  - **4× 外耳杯头自攻螺钉**（**无需六角螺母，无水平悬空螺母槽**）：底壳 `(-9.2, 1.4)`、`(119.2, 1.4)`、`(-9.2, 73.6)`、`(119.2, 73.6)` 设 Ø10.4 mm 实心外耳（`R5.2`），底面 Ø6.6×3.5 mm 沉头孔内留 **0.2 mm 单层牺牲桥接层**（装机前用螺钉尖或钻头捅穿）；顶盖对应实心柱留 **Ø2.5 mm 盲底孔（深 14.4 mm，带锥形导入）**，周边肉厚 **3.95 mm**，兼容 **M3/ST2.9×12~18 mm 杯头自攻螺钉（推荐 ×16 mm，螺头外径 ≤ 6.2 mm，请勿使用 ×20 mm 以免顶穿顶盖）**。
  - **PCB 支撑与防脱**：四角 `(3.1, 3.1)` 等（RHS）设 **Ø6.4 mm** 底壳支撑柱与 Ø2.5 mm 盲孔（若实物为 M3 螺钉先用 Ø2.7–2.8 mm 钻头轻扩）；顶盖设 **Ø5.0 mm** 防脱止挡柱（停在 **`Z = 4.4 mm`**，距 PCB 顶面 **2.8 mm**，避开标准 M3 盘头螺钉帽高 ≈2.3–2.4 mm，带两级加强领口防倒装断裂）。
  - **内插定位唇边**：4 段均置于无槽实心墙段上（`-X` `2.0..6.5` / `60.0..67.5`，`-Y` `0.2..3.6` / `93.5..108.0`），底部带 45° 斜坡根部（NDDS `loft` 已按顺时针 2D 顶点环输出，确保正有向体积与主体完全融合）。
- **全边接口与指腹操作空间**（已通过 25 mm 外伸插头扫掠体 11 组布尔干涉校验，含 `SPK/MIC` 与 `RTC/FAN` 线缆包络）：
  - 主 IO 边（`+Y`）：整段无细柱宽窗 **`X = 4.6..103.5, Z = -2.2..19.6`**，清除粗护套 HDMI/Type-C/3.5mm/DC/双层 USB-A 与 RJ45 底部卡扣。
  - 后边（`-Y`）：整段无细柱宽窗 **`X = 5.0..91.5, Z = -0.6..14.0`**，容纳 30Pin GPIO 杜邦/IDC 排线、eDP 翻盖 FPC 与 RS232/USB2.0 PH2.0 双插头。
  - 左边（`-X`）：合并宽槽 **`leftTfAndAuxBay`（`Y = 8.5..36.0, Z = -0.2..7.0`）**，统一覆盖 MicroSD TF 卡（外指腹斜槽中心 `Y = 16.5`）、`SPK/MIC`（RHS `Y = 25.8`）与 `RTC/FAN`（RHS `Y = 33.0`）；另设 MIPI/LVDS + 背面 MIPI CSI 复合槽 `Y = 39.0..58.0, Z = -3.2..6.6`。
  - 右边（`+X`）：双 IPEX 天线出口 `Y = 8.5..22.0`、LED 侧窗 `Y = 24.8..30.8`、三按键槽 `Y = 52.0..67.0`（带外指腹斜槽）。
- **散热风道**：顶盖正对 `(64.5, 30.5)` 开设 7 条 3.0 mm 风扇格栅 + 4× Ø3.3 mm 4010 安装孔（距格栅最小实体筋 **≥2.8 mm**）+ 左侧 3 条 PMIC 散热槽 + 右侧 2 条网口 PHY 散热槽 + 2× **Ø2.1 mm** 顶部 LED 观景孔（`108.0, 29.4 / 26.1`，孔间筋厚 **1.2 mm**）；底壳底面 9 条进风槽，且 `-X`/`+X` 侧壁均开低位辅助进风槽与高位排风槽，平放桌面仍可进风。
- **顶盖字标**：前侧大空白区（中心 `(55.0, 63.8)`）凹刻 **`Norman`**（`DIN Alternate:style=Bold`，**55.4 × 12.0 mm**，深 **0.40 mm** = 2 层 @ 0.20 mm，底留 2.0 mm 实壁），轮廓固化于 [norman-wordmark-loops.json](params/norman-wordmark-loops.json)，经受控 `polygon` 布尔切除重建，跨机器重放零字体依赖。

## 配套非打印五金

| 物品 | 数量 | 用途 |
|---|---|---|
| M3×16 或 ST2.9×16 杯头自攻螺钉（螺头外径 ≤ 6.2 mm，兼容 12~18 mm，勿用 ×20 mm） | 4 | 底面沉头直锁顶盖实心柱 |
| M2.5 或 M3 短螺钉（选装，先实测孔径） | 4 | 可选直锁 PCB 到四角支撑柱 |
| Ø8–10 mm 背胶硅胶脚垫（选装） | 4 | 抬高底部进风槽、减振防滑 |

## 预览与分色剖面

````carousel
![爆炸装配视图](output/previews/kickpi_k11c_v1.2_exploded_axes.png)
<!-- slide -->
![分色剖面：杯头自攻外耳与牺牲桥接层 (Y=73.6)](output/previews/kickpi_k11c_v1.2_section_lug.png)
<!-- slide -->
![分色剖面：RK3566 散热片与 4010 风扇风道 (Y=30.5)](output/previews/kickpi_k11c_v1.2_section_mid_y.png)
<!-- slide -->
![顶盖倒装免支撑打印姿态](output/previews/kickpi_k11c_v1.2_lid_print_pose.png)
<!-- slide -->
![底壳打印姿态与 45° 斜根定位唇边](output/previews/kickpi_k11c_v1.2_bot_print_pose.png)
````

## 装配顺序（对应 NDDS 4 步工序）

1. **放置底壳**：捅破底壳四角沉头孔内 `0.2 mm` 牺牲桥接层，检查内插定位唇边无毛刺。
2. **落入 K11C 主板**：拆下出厂底部铜柱后，将主板正面朝上对齐四角支撑柱落入（主 IO 朝 `+Y`，TF/MIPI 朝 `-X`，按键/Wi-Fi 朝 `+X`）。
3. **沿 `-Z` 扣合顶盖**：对齐四边开窗与定位唇边垂直扣合。
4. **底面拧入 4× 杯头自攻螺钉**：从底壳沉头孔垂直拧入 M3×16 / ST2.9×16 自攻螺钉至贴紧即可，勿过拧滑牙。

## NDDS MCP 可重放重建与导出

- 参数单真源：[docs/board-reference.json](docs/board-reference.json)、[params/enclosure-params.json](params/enclosure-params.json)
- MCP 幂等重放（已修复 `roots`/`changed`/`candidates` 字段解析、支持 `init_project` 冷启动、写入精简 4 步装配工序并严格校验 `sync_object_registry` 复核 `changed=False`）：[scripts/build_enclosure_shapes.py](scripts/build_enclosure_shapes.py)
- 导出、11 组严格非吞错误干涉校验、单连通壳/正有向体积硬门禁（`edge_components == 1`、`signed_vol > 0`）与切片校验：[scripts/export_and_slice.sh](scripts/export_and_slice.sh)

> **已知 NDDS 平台小缺口**：现有 `save_composition` MCP 工具不支持更新已有总成的 `note`（仅 `update_assembly_name` 可改 `@assembly-name`），因此 `component-composition.scad` 第 3 行历史 `dl_state` 备注仍留有旧文案；按 NDDS 边界原则**未手改载体文件**，待平台补充接口后同步。注册表 `reference/parts/m3-fasteners` 的 `displayName` 已通过 `register_object(replaceExisting=true)` 正式更新为 `4×M3/ST2.9 杯头自攻螺钉参考`。

```sh
python3 scripts/build_enclosure_shapes.py --replay-mcp
bash scripts/export_and_slice.sh
```

## 验证与仍待确认项

| 阶段 | 状态 | 证据 / 说明 |
|---|---|---|
| 原厂图纸与实拍对核 | 已完成 | [board-reference.json](docs/board-reference.json)、[CAD 叠加图](output/previews/kickpi_k11c_v1.2_cad_overlay.png) |
| NDDS MCP 幂等重放与注册表同步 | 已完成 | 两次重放 SHA 一致，`changed=False`，4 步工序，无重复 |
| 网格封闭性、单连通壳/正有向体积与 11 组严格干涉（含 25 mm 插头扫掠体） | 已完成 | [mesh-check.txt](output/validation/mesh-check.txt)：STL 与 3MF 内两件均为 `watertight=True`、`edge_components=1`、`signed_vol > 0`（底壳 `28712.41 mm³` / 顶盖 `48457.48 mm³`），11 组均确认 `Current top level object is empty.` |
| Bambu Studio 切片与轻量 3MF 复开 | 已完成 | [plate-v1.2-check.txt](output/validation/plate-v1.2-check.txt)、[manifest.json](output/validation/manifest.json) |
| 实物卡尺 / 打印 / 扭矩 / 热测试 | pending | 淘宝 MCP 离线；板次、孔径（M2.5 vs M3）、板厚、散热器+风扇实高、插头护套、AMS 4 实物料卷、自攻扭矩与连续轮播温升均待实物验证 |

- 2026-12-26：顶盖前侧大空白区新增 `Norman` 凹刻字标（`0.40 mm` 深、`55.4 × 12.0 mm`，`params/norman-wordmark-loops.json` 固化轮廓），重新通过 NDDS MCP 双次幂等重放、单连通门禁、11 组干涉与 X1C PETG 3MF 切片复开；未自动打印。
