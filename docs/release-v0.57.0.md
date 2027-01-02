# v0.57.0 · 曜影流岚

[网页游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=570) · [Windows 电脑版 (.exe / zip)](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.57.0/TouhouTravel-v0.57.0-Windows-x64.zip) · [安卓通用包 APK](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.57.0/TouhouTravel-v0.57.0-Parallel.apk) · [安卓 ARM64 小包 APK](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.57.0/TouhouTravel-v0.57.0-ARM64.apk) · [SHA-256 校验](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.57.0/TouhouTravel-v0.57.0-SHA256SUMS.txt)

本版本完整同步 `v0.56.1`（太阳花田、闭眼修补与显存/抗锯齿优化）并实施 **7 大渲染管线与画质全面重构**：全场景统一 PBR 物理材质、全角色皮肤预积分 SSS 次表面散射 + 非皮肤二次元 NPR 材质、真线性颜色空间 + AgX 电影级 Tonemapping + 颜色校正、多级线性 HDR Bloom、速度驱动飞行径向模糊后处理，以及桌面高画质 **MSAA 8× + 真实 TAA 时域抗锯齿**。

| 魔理沙 SSS 皮肤 + NPR 服装近景 | 全角色皮肤 SSS + 非皮肤 NPR 实机阵容 |
| --- | --- |
| ![魔理沙 SSS 皮肤与 NPR 特写](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v057/v57_marisa_sss_portrait.jpg) | ![全角色 SSS 皮肤与 NPR 服装](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v057/v57_cast_sss_npr.jpg) |

| 人间之里夜景 PBR 与灯笼多级 HDR Bloom | 红魔馆大厅室内 PBR 反射与烛火 Bloom |
| --- | --- |
| ![人间之里夜景 HDR Bloom](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v057/v57_pbr_village_dusk_bloom.jpg) | ![红魔馆室内 PBR 与 Bloom](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v057/v57_sdm_interior_hall.jpg) |

| 太阳花田 PBR 植物与 AgX 金色花海 | 永远亭竹林庭院 PBR 琉璃瓦与天光反射 |
| --- | --- |
| ![太阳花田 PBR 实景](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v057/v57_pbr_sun_garden.jpg) | ![永远亭 PBR 庭院实景](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v057/v57_pbr_eientei.jpg) |

![高速骑帚冲刺飞行径向模糊后处理](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v057/v57_flight_radial_blur.jpg)

## 七大画质核心升级详情

1. **全场景统一 PBR 物理材质 (`pbr_common.gdshaderinc`)**：
   - 全幻想乡室外与室内全部 20+ 场景着色器统一接入 **Cook-Torrance GGX 微表面高光 + 高度相关 Smith 可见性函数 + Disney-Burley 能量守恒漫反射 + 解析天空/室内 IBL 反射 + Tokuyoshi 几何高光抗锯齿（Geometric Specular AA）**。
   - 完整覆盖魔法森林、雾之湖与湖岸悬崖、博丽神社、妖怪之山、红魔馆外景、红魔馆大厅/大图书馆/宴会厅室内（大理石地砖、红丝绒地毯 Charlie 光泽、雕花核桃木与烫金典籍）、人间之里与运河街市、迷途竹林、永远亭、命莲寺、圣辇船、太阳花田以及全部树木、草丛与水域反射。
2. **全角色非皮肤部分全面 NPR 升级 (`character_sss_npr.gdshaderinc`, `cast_npr_sss.gdshader`)**：
   - 涵盖雾雨魔理沙、琪露诺、露米娅、射命丸文（含乌鸦羽翼）、红美铃、帕秋莉（完整保留顶点色）、人间之里全部居民及野外妖精/向日葵妖精。
   - 实装主流二次元多段色阶赛璐璐明暗（高光/暖色明暗交界带/冷薰衣草与深靛蓝阴影色偏）、**双带 Kajiya-Kay 头发天使光环**、金属星饰/金边高光闪烁、丝绸与丝绒掠射光泽、干净通透的眼眸高光（保持眼部无描边遮挡）以及轻量色彩融合描边。
3. **全角色皮肤升级预积分 SSS 次表面散射**：
   - 全员面部、颈部与肢体肌肤升级为**预积分 RGB 皮肤次表面散射（Pre-Integrated SSS）**，基于屏幕空间表面曲率动态控制红/绿/蓝三通道真皮散射宽度，在鼻梁、面颊与下颌交界处呈现自然温润的血红素红晕，叠加逆光耳缘/指尖透光与柔和双瓣肌肤微光，彻底告别发灰阴影与塑料感。
4. **真线性颜色空间 + AgX 电影级 Tonemapping + 颜色校正**：
   - 室外与红魔馆室内统一升级至 **AgX 电影级色调映射（`TONE_MAPPER_AGX`）** 与重调的 `paint_curve.tres` 曲线，高光过曝时不偏黄失真，忠实保留白瓷肌肤、太阳花田金黄、红魔馆深红丝绒与翠绿竹影的饱满色相。
   - 后处理管线 `film_finish.gdshader` 全面迁移至**严格 IEC 61966-2-1 线性光空间**，执行三段 Lift/Gamma/Gain 分区调色、保护肤色的自然鲜艳度（Vibrance）与 4×4 Bayer 抖动防色带。
5. **高速飞行速度感升级：速度驱动径向模糊后处理**：
   - 新增线性空间 10 采样抖动**飞行径向模糊（Flight Radial Motion Blur）**，按骑帚速度、冲刺权重、俯冲加速度与压弯倾斜实时动态驱动，并在边缘叠加以速度比例缩放的轻微光学色散。
   - 中心区域设有按画面宽高比校正的**锐利保护安全区**，确保高速冲刺时画面中央的魔理沙、瞄准准星与正前方弹幕依然 100% 清晰锐利，步行/待机/游泳时零开销自动归零；室外与红魔馆室内飞行均已打通。
6. **全场景与战斗自发光升级为多级线性 HDR Bloom 后处理**：
   - 室外与室内启用多层级 Screen 混合 **HDR Bloom 金字塔**，并将人间之里灯笼、石灯笼火箱、町屋纸窗、红魔馆吊灯烛火与彩色玻璃花窗、魔法森林荧光蘑菇、传送魔法阵、Boss 魔法阵、极限火花与金色扫帚星尾统一提升至真实线性 HDR 辐射度（`> 1.15–4.0`），绽放层次丰富的自然光晕。
7. **全面消除锯齿感：MSAA 8× + 真实 TAA 时域抗锯齿 + FXAA 3.11**：
   - 桌面端「精致」画质保持 **8× 硬件 MSAA**（「均衡」4× MSAA）并新增面向 GL Compatibility 的**真实 TAA 控制器（`taa_controller.gd`）**：采用 8 相位 Halton(2, 3) 亚像素视锥抖动 + 纯 GPU 前帧 `SubViewport` 历史缓冲 + 无抖动相机重投影矩阵 + 线性 **YCoCg 3×3 邻域方差裁剪（Variance Clipping）** + 运动自适应权重，在传切场景/传送时自动清零历史防止残影，并与 FXAA 3.11 极致档协同工作，彻底抹平草叶、屋瓦、发丝与远景边缘锯齿闪烁。
   - 安卓与移动端继续维持 GLES 3.0 零崩溃安全策略（自动关闭硬件 MSAA、高显存 Bloom 与 TAA，固定安全分辨率与硬阴影）。

## 全平台直连下载与校验清单（全部托管于 GitHub Releases）

> [!NOTE]
> - **Windows 电脑版**：下载压缩包后完整解压至同一目录（保持 `TouhouTravel.exe` 与 `TouhouTravel.pck` 同级），双击即可运行；内置完整红美铃等角色资源包。
> - **Android 安装说明**：通用包与 ARM64 小包均采用原并行版官方签名（`io.github.chengtaoqu97.touhoutravel.parallel`，`versionCode 570`），可直接覆盖安装并保留全部存档。

| 平台 | 安装包 | 大小 | SHA-256 |
| --- | --- | ---: | --- |
| **Web 网页版** | [立即在线游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=570) | — | GitHub Pages (`?v=570`) |
| **Windows x64** | [TouhouTravel-v0.57.0-Windows-x64.zip](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.57.0/TouhouTravel-v0.57.0-Windows-x64.zip) | 214 MB | `8fda89e87f2f9c986bb3ff5a6fdb214b36b3a157ecb74ef31ab9ec6fade2cbd9` |
| **Android 通用包** | [TouhouTravel-v0.57.0-Parallel.apk](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.57.0/TouhouTravel-v0.57.0-Parallel.apk) | 265 MB | `a61c9c15d4715c9c042548b372f60714c3ae553e1b3ca8099d3c5e1091798dbe` |
| **Android ARM64 小包** | [TouhouTravel-v0.57.0-ARM64.apk](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.57.0/TouhouTravel-v0.57.0-ARM64.apk) | 217 MB | `be295078a3fb1bb16ce6edfadfede17f27cbc0048964ae5901d5ee7b9563e2a9` |
