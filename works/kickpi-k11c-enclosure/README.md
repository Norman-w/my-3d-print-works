# KICKPI K11C（RK3566）广告机外壳

**状态：`sliced`（已完成 NDDS MCP 可重放建模、三维/剖面验收、UI 实机重建校验、STL 封闭性与 9 组布尔干涉检查，以及 Bambu Lab X1C 0.4 / Generic PETG（AMS 4 参考）整盘 3MF 切片校验；尚未自动打印、实物卡尺核对、装配试配与热测试。）**

![KICKPI K11C 广告机外壳等轴预览](output/previews/kickpi_k11c_v1.1_isometric_axes.png)

## 整盘切片与明天打印指引

- 直接用 Bambu Studio 打开 [kickpi_k11c_enclosure_PETG_plate_v1.1.3mf](output/3d-print/kickpi_k11c_enclosure_PETG_plate_v1.1.3mf)（123 KB，已排好一盘 2 件，**未内嵌 G-code、未自动下发打印**）。
- **打印前必核对**：
  1. 本机 `BambuStudio.conf` 记录当前 X1C 的 **AMS 4 槽位为 `GFG99`（Generic PETG）**；切片已按 `Generic PETG` + `Bambu Lab X1 Carbon 0.4 nozzle` + `Textured PEI Plate` 完成参考配置，请在发送前确认实物 AMS 4 实际料卷品牌/颜色/烘干状态，并在界面内将对象耗材映射到 **AMS 4**。
  2. 工艺参数：`0.20 mm` 层高、**4 壁、5 顶/底实心层、20% gyroid 填充、无支撑（support=0）、无裙边（no_brim）**。
  3. 预估耗时：**10,078 秒（约 2 小时 48 分钟）**；耗材：**83.90 g（27.47 m）**；越界：`false`；支撑：`false`。
  4. 详见 [plate-v1.1-check.txt](output/validation/plate-v1.1-check.txt)。

![一盘两件排版预览](output/previews/kickpi_k11c_v1.1_plate_preview.png)

## 结构与机械契约

- **工艺/材料**：FDM，Bambu Lab X1 Carbon，0.4 mm 喷嘴，PETG（RF 透明，不屏蔽板载 Wi-Fi/BT 信号）。
- **单位/坐标**：mm；沿用原厂 `docs/board-reference.json` 约定——PCB 左上角为 XY 原点，`+X` 指向千兆网口，`+Y` 指向 30Pin GPIO 排针边，`+Z` 指向元件面，**`Z = 0.0` 为 PCB 背面基准**。
- **总成尺寸**：
  - 主体外壳：**120.0 × 83.6 × 33.9 mm**（均匀壁厚/底板/顶盖 **2.4 mm**，外圆角 R4.8 mm，内圆角 R2.4 mm）。
  - 含 4 个外耳锁紧柱总宽：**138.4 × 83.6 × 33.9 mm**（底壳高 10.6 mm，顶盖高 24.9 mm）。
  - 内部净空：PCB 背面 **5.0 mm**（避让焊脚、背面 DRAM 与 MIPI CSI FPC）；PCB 正面 **22.5 mm**（避让最高双层 USB-A ≈16 mm，及约 10–11 mm 散热片 + 4010 风扇 ≈21.2 mm，顶部保留约 1.3 mm 进风间隙）。
- **分型与免支撑打印**：分型面位于 `Z = +1.6 mm`（PCB 上表面）。
  - **底壳**：纯平底面直接贴 PEI 热床（`Z_world = -7.4 → Z_bed = 0`），**无桥接、无支撑**；内壁自带 **1.0 mm 厚内插定位唇边**（0.2 mm 滑动间隙，根部加宽连入侧壁），直插顶盖完整 2.4 mm 实心内壁，消除薄皮。
  - **顶盖**：绕 X 轴翻转 180° 后外顶面贴 PEI 热床（`Z_world = 26.5 → Z_bed = 0`）；所有侧向接口开窗均为从分型面起算的 **开放式 U 槽**，免除大跨度桥接与支撑。
- **受力与紧固路径**：
  - **壳体锁紧（与 PCB 孔径解耦）**：四角外耳 `(-9.2, 1.4)`、`(119.2, 1.4)`、`(-9.2, 73.6)`、`(119.2, 73.6)` 采用 **4× M3×16 内六角圆柱头螺钉**自底面沉头孔向上穿入，锁入顶盖 **4 处侧插式 DIN 934 M3 六角螺母防转槽**（5.75 mm 对边，2.8 mm 高，下方保留 4.0 mm 承力肩）。
  - **PCB 支撑与防脱**：按原厂标称坐标 `(3.1, 3.1)`、`(106.9, 3.1)`、`(3.1, 71.9)`、`(106.9, 71.9)` 布置 **4× Ø6.0 mm 底壳支撑柱**，预留 **Ø2.5 mm 盲孔**（避免在未卡尺核实 M2.5/M3 前强拧开裂，如需直锁 M3 可用 Ø2.7–2.8 mm 钻头轻扩）；顶盖四角设 **Ø5.0 mm 防脱止挡柱**停在 `Z = 3.8 mm`（距 PCB 上表面 2.2 mm，避让可能的圆头螺钉帽）。
- **接口插拔空间**：
  - 主 IO 边（`-Y`）：双段宽窗 + **2.6 mm 承力中立柱**（位于 HDMI 与双层 USB 之间）——左窗 `X = 5.0..64.9, Z = 1.6..14.6`（容纳 DC 12V、Type-C OTG、3.5 mm 耳机与 HDMI 粗护套插头）；右窗 `X = 67.5..102.0, Z = 1.6..18.6`（容纳双层 USB2/3 与千兆 RJ45）。
  - 左边（`-X`）：MIPI/LVDS LCD + 背面 MIPI CSI 排线复合槽（`Y = 16.5..37.5, Z = -2.6..6.2`）、TF 卡槽（`Y = 50.5..66.5`）。
  - 后边（`+Y`）：30Pin GPIO 排针窗（`X = 6.5..45.4`）、eDP 30Pin FPC 槽（`X = 48.0..65.2`）、RS232 + USB2.0 PH2.0 双座窗（`X = 67.8..90.0`），立柱宽均为 2.6 mm。
  - 右边（`+X`）：RST / RECOVERY / POWER 侧按键槽（`Y = 8.0..23.0`）、PWR/SYS 状态灯侧窗（`Y = 44.2..50.3`）、双 IPEX Wi-Fi/BT 天线出线槽（`Y = 53.0..66.5`）。
- **散热风道与风扇兼容**：
  - 顶盖正对 `grid` 标定后的 SoC / 散热器中心 `(64.5, 44.5)` 开设 Ø40 mm 圆形格栅风窗（3.0 mm 槽宽），四周预留 **4× Ø3.3 mm 可选 4010 风扇安装孔（32×32 mm 孔距）**，并附 PMIC 电感区（左侧 4 槽）、网口变压器区（右侧 3 槽）散热槽及 **2× Ø2.2 mm 顶部 LED 观景孔**。
  - 底壳底面开设 9 条 3.0 mm 进风槽，两侧壁开低位进风槽与高位排风槽，支持主动风扇吹扫或被动对流；四角底面保留纯平供贴装选配 Ø8–10 mm 硅胶脚垫以抬高进风。

## 配套非打印五金清单

| 物品 | 数量 | 用途 |
|---|---|---|
| M3×16 内六角圆柱头螺钉（ISO 4762） | 4 | 底壳沉头向上锁紧顶盖 |
| M3 六角螺母（DIN 934，对边 5.5 mm） | 4 | 顶盖四角外侧槽推入防转 |
| M2.5 或 M3 短螺钉（选装，先实测孔径） | 4 | 直接锁固 PCB 到四角支撑柱 |
| Ø8–10 mm 背胶硅胶脚垫（选装） | 4 | 抬高底部进风槽、减振防滑 |

## 原厂尺寸核对与证据边界

已目视并像素标定核对原厂 [K11C_V1.1 PCB 尺寸图](https://tanzhtanzh.oss-cn-shenzhen.aliyuncs.com/img/image-20261030153928490.png)（正交校准 `4.0067 × 4.0084 px/mm`）与多张原厂 **K11C_V1.2** 高清实拍图（[正视图](https://tanzhtanzh.oss-cn-shenzhen.aliyuncs.com/img/image-20261030155447658.png)、[装风扇图](https://tanzhtanzh.oss-cn-shenzhen.aliyuncs.com/img/image-20261102142918948.png)、[按键/天线图](https://tanzhtanzh.oss-cn-shenzhen.aliyuncs.com/img/image-20261102150251253.png)），确认 V1.1 与 V1.2 的板框、四角孔、八角散热框、所有外接端口、按键、LED 与 Wi-Fi 天线位置一致。完整来源与待测项见 [docs/board-reference.json](docs/board-reference.json)。

| 类别 | 状态说明 |
|---|---|
| 已确认（原厂 CAD 标注） | PCB 110.0×75.0 mm、R3.2 圆角、四角孔心 `(3.1, 3.1)` 等（孔距 103.8×68.8 mm）、6 个主 IO 口 X 中心、左/后/右边接口与按键/LED 坐标 |
| 原厂图估算（含 ±0.5–1.0 mm 裕量） | 接口外壳宽度/外凸量、40×40 mm 风扇中心 `(64.5, 44.5)`、标准连接器 Z 高（最高双层 USB-A ≈16 mm） |
| **仍待实物/淘宝核对（未瞎猜）** | 用户已购板次（淘宝 MCP 扩展桥离线 `bridgeConnected=false`）、PCB 实测厚度、安装孔实测内径（M2.5 vs M3）、散热片+风扇实际总高、实际插头护套尺寸 |

## 预览与剖面验收

````carousel
![爆炸装配视图](output/previews/kickpi_k11c_v1.1_exploded_axes.png)
<!-- slide -->
![M3 锁紧外耳与侧插六角螺母剖面 (Y=1.4)](output/previews/kickpi_k11c_v1.1_section_lug.png)
<!-- slide -->
![RK3566 散热片与 4010 风扇风道剖面 (Y=44.5)](output/previews/kickpi_k11c_v1.1_section_mid_y.png)
<!-- slide -->
![顶盖倒装免支撑打印姿态](output/previews/kickpi_k11c_v1.1_lid_print_pose.png)
<!-- slide -->
![底壳打印姿态与内插定位唇边](output/previews/kickpi_k11c_v1.1_bot_print_pose.png)
````

## 装配顺序（对应 NDDS 装配工序）

1. **检查底壳**：确认底壳四角支撑柱和内插唇边无毛刺。
2. **拆除原装底部铜柱**：若主板出厂带有短铜柱/螺丝，先拆下铜柱再将 PCB 对齐四角支撑柱 `(3.1, 3.1)` 落入（如需直锁 PCB，先用卡尺确认孔径为 M2.5 或 M3）。
3. **装入侧插螺母**：从顶盖四个外耳槽推入 4 颗 DIN 934 M3 六角螺母到底。
4. **扣合顶盖**：对齐主 IO 双窗、TF/FPC、GPIO/eDP/PH2.0 及按键/天线 U 槽，沿 `-Z` 垂直扣合。
5. **底面锁紧**：自底壳四角沉头孔拧入 4× M3×16 螺钉至贴紧即可，勿过度施力；可选在底壳四角贴装 Ø8–10 mm 硅胶脚垫。

## Norman Device Design Studio MCP 可重放建模

本项目全部对象、受控 `Shape v1` 几何、装配树与装配工序步骤均通过 NDDS MCP 创建并验证（`http://127.0.0.1:45679/mcp`）：

- **参数单真源**：[docs/board-reference.json](docs/board-reference.json)、[params/enclosure-params.json](params/enclosure-params.json)
- **重放脚本**：[scripts/build_enclosure_shapes.py](scripts/build_enclosure_shapes.py)（纯幂等 MCP 调用，连续执行两次 `digest` 完全一致、变更数为 0）
- **根总成**：[component-composition.scad](component-composition.scad)（`已装 2 件打印件 + 4 参照件`，所有参考件显式标记 `role="reference"`，不参与发布/打印/BOM）
- **实机 UI 验证**：`http://127.0.0.1:45678/#/component-composition?file=component-composition.scad` 已完成加载、6 部件显示、隐藏/隔离 `top-lid`、顶视图核验 4 个风扇孔与 2 个 LED 孔、恢复显示全部，0 控制台报错、0 告警。
- **说明**：实测宿主 `cut_scad_hole` 在替换形状后存在写盘后返回错误现象，且顶层 `difference()` 包装不会被总成的 `use <...>` 模块调用带入；因此将 4× 4010 风扇孔与 2× LED 观景孔直接内嵌于 `top-lid` 的受控 `Shape v1` 模块内，确保单件、总成、UI 与导出 STL 100% 一致。

```sh
# 1. 从单一参数源通过 NDDS MCP 幂等重放建模
python3 scripts/build_enclosure_shapes.py --replay-mcp

# 2. 导出 STL、校验拓扑与 9 组布尔干涉、渲染预览并调用 Bambu Studio 切片校验 3MF
bash scripts/export_and_slice.sh
```

## 交付文件与验收记录

- 可打印 STL：[底壳 v1.1](output/3d-print/kickpi_k11c_bottom_shell_v1.1.stl)、[顶盖 v1.1](output/3d-print/kickpi_k11c_top_lid_v1.1.stl)
- Bambu Studio 整盘项目 3MF：[kickpi_k11c_enclosure_PETG_plate_v1.1.3mf](output/3d-print/kickpi_k11c_enclosure_PETG_plate_v1.1.3mf)（复开切片已通过）
- 验证证据：[mesh-check.txt](output/validation/mesh-check.txt)、[plate-v1.1-check.txt](output/validation/plate-v1.1-check.txt)、[manifest.json](output/validation/manifest.json)

| 阶段 | 状态 | 说明 |
|---|---|---|
| 原厂二维资料与实拍对核 | 已完成 | V1.1 CAD 图 + V1.2 官方实拍一致 |
| NDDS MCP 可重放建模与 UI | 已完成 | 两次幂等重放通过；45678 页面渲染与隔离核验通过 |
| 网格封闭性与 9 组干涉检查 | 已完成 | 两件均 `watertight=True`、0 退化/边界/非流形/反向边、9 组 0 重叠 |
| Bambu Studio 切片与 3MF 复开 | 已完成 | X1C 0.4 / Generic PETG（AMS4 ref）/ Textured PEI，10,078 s，83.90 g，无支撑 |
| 实物打印 / 卡尺试配 / 热测试 | pending | 需确认实物 AMS 4 料卷、板次/孔径/散热高、插头插拔及连续轮播温升 |

- 2026-12-25：完成 v1.1 参数化 MCP 建模、三维/剖面验收、UI 验证与 X1C PETG（AMS 4 参考）整盘 3MF 切片；未自动打印。
