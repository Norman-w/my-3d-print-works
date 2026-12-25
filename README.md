# 我的 3D 打印作品

收集自己设计、打印和验证过的 3D 打印作品。这里是后续 3D 打印模型、打印文件、预览图和说明的维护入口；原仓库保留作历史来源。

## 作品总索引

| 类别 | 项目与用途 | 项目 README | 缩略图 | 原仓库 |
|---|---|---|---|---|
| 卫浴 | 洗手盆下水管转接件：连接两种外丝、带连续过渡和梅花握持纹 | [打开](works/bathroom/sink-drain-adapter/README.md) | <img src="works/bathroom/sink-drain-adapter/output/previews/sink_drain_adapter_v0.1_isometric_axes.png" alt="洗手盆下水管转接件" width="180"> | — |
| 光学 / 收纳 | 角膜塑形镜清洁套装盒：铰链、锁扣和清洁收纳结构 | [打开](works/optics/orthokeratology-lens-cleaning-kit-box/README.md) | <img src="works/optics/orthokeratology-lens-cleaning-kit-box/output/previews/closed_preview.png" alt="角膜塑形镜清洁套装盒" width="180"> | [原仓库](https://github.com/Norman-w/OrthokeratologyLensCleaningKitBox) |
| 健康 / 设备保护 | 理疗仪线缆串联保护盒：保护控制板、线缆出线和散热区域 | [打开](works/health/therapy-cable-inline-box/README.md) | <img src="works/health/therapy-cable-inline-box/output/previews/therapy-cable-inline-box_assembly.png" alt="理疗仪线缆串联保护盒" width="180"> | [原仓库](https://github.com/Norman-w/therapy-cable-inline-box-for-physio) |
| 浇注工具 | PU AB 胶电钻搅拌棒：Ø10 mm 夹持段、三叶轴流桨和近底搅拌结构 | [打开](works/tools/pu-mixer/README.md) | — | — |
| 工具 / 收纳 | 折叠式硅胶批头软盒：相向 C 槽、混合错位、紧凑渐变铰链、圆孔蘑菇按扣（v0.6 候选，3MF 切片通过） | [打开](works/silicone-bit-roll/README.md) | <img src="works/silicone-bit-roll/output/previews/mixed/layout.png" alt="折叠式硅胶批头软盒" width="180"> | — |
| 打印机配件 | X1 Carbon 硅胶减振脚座：低矮宽底，PETG 三种可换承压盘与 TPU 对照试样（实物待试配） | [打开](works/x1c-silicone-feet/README.md) | <img src="works/x1c-silicone-feet/output/previews/x1c_feet_v0.2_isometric_axes.png" alt="X1C 硅胶减振脚座" width="180"> | — |
| 设备保护 | KICKPI K11C 广告机外壳：底壳+顶盖分体、4×M3 侧插螺母、散热风道与 4010 兼容（v1.1，X1C PETG/AMS4 切片通过，待实物核对） | [打开](works/kickpi-k11c-enclosure/README.md) | <img src="works/kickpi-k11c-enclosure/output/previews/kickpi_k11c_v1.1_isometric_axes.png" alt="KICKPI K11C 广告机外壳" width="180"> | — |

> 收录标准：优先收录体量较小、生活中直接使用、以 3D 打印件为主体的作品。大型体育设备、复杂机构、电路和完整业务工程保留在原仓库，不进入这里。智能拖挂房车项目也保持在原仓库。

## 目录

```text
works/<作品名>/      作品源文件、打印文件、预览和验证记录
templates/work/     新作品模板
scripts/             工具脚本
```

每个作品至少记录：用途、尺寸、配套实物、`.scad` 源文件、STL / 3MF、预览图、验证结果、打印参数和未完成项。

## 状态

`concept` → `digital-verified` → `sliced` → `printed` → `assembled` → `accepted`

数字模型通过、切片成功或网页预览，都不等于实物装配验收。

## 新建作品

```sh
sh scripts/new-work.sh my-object
```

纯链接版索引：[`works/catalog.md`](works/catalog.md)
