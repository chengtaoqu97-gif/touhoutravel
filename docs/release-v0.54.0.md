# v0.54.0 · 星帽绘影

[网页游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=540) · [Windows 电脑版 (.exe / zip)](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.54.0/TouhouTravel-v0.54.0-Windows-x64.zip) · [安卓通用包 APK](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.54.0/TouhouTravel-v0.54.0-Parallel.apk) · [安卓 ARM64 小包 APK](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.54.0/TouhouTravel-v0.54.0-ARM64.apk) · [SHA-256 校验](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.54.0/TouhouTravel-v0.54.0-SHA256SUMS.txt)

![全新魔理沙模型与林间丁达尔光影](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v054/marisa_forest.jpg)

## 全新雾雨魔理沙高精度模型全面实装

全面替换原有主角模型，并在幻想乡室外飞行／步行／游泳／施法／自拍与红魔馆室内保持完全一致：

- **精细造型与物理动态**：深午夜绒面魔女帽配白色蕾丝花边与垂坠金星挂饰、金发波浪与招牌侧麻花辫、暖金瞳孔、领结飘带、金星镶边魔女裙、后腰大蝴蝶结飘带与搭扣短靴。接入全部 131 根骨骼（含 12 片裙摆、7 组发丝、帽星挂坠、领结与后腰飘带物理随风摆动）。
- **表情与眼神系统**：新增眨眼、微笑、 Wink、战斗凝神等面部形态键与眼球追踪，在飞行冲刺、符卡释放、扫帚召唤与拍照模式下自然联动；自动隔离瞳孔／睫毛／高光层，描边永不遮挡双眸。
- **全动作与场景兼容**：步行、奔跑、骑扫帚、高速冲刺扶帽檐、红魔馆室内外无缝一致，第一人称视角自动隐藏头帽与发丝不挡视野。

| 永远亭竹门实景 | 高速冲刺扶帽姿态 |
| --- | --- |
| ![全新魔理沙在永远亭](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v054/marisa_eientei.jpg) | ![骑扫帚冲刺扶帽](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v054/marisa_broom.jpg) |

![红魔馆大厅室内一致性](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v054/marisa_sdm.jpg)

## 画质增强：全角色描黑边与多重抗锯齿

- **统一动漫墨黑描边**：升级 [`marisa_ink.gdshader`](https://github.com/chengtaoqu97-gif/touhoutravel/blob/main/godot/shaders/marisa_ink.gdshader) 为深墨黑屏幕空间等宽描边，并为新魔理沙预烘焙顶点平滑法线至 `COLOR_0`，消除所有 UV 与材质接缝处的断线；同步强化琪露诺、露米娅、射命丸文、红美铃、帕秋莉、野外妖精与人间之里过路行人的黑边轮廓。
- **多重抗锯齿（MSAA + FXAA 3.11 + 8× 各向异性过滤）**：
  - 桌面端「精致」档位升级为 **4× 硬件 MSAA + FXAA 3.11 边缘搜索抗锯齿 + 自适应清晰度（CAS）**，兼顾几何轮廓与树叶／草丛／墨线抗锯齿；「均衡」档位启用 **2× MSAA + FXAA 3.11**。
  - 网页端「精致／均衡」档位启用完整 **FXAA 3.11**；全平台默认开启 **8× 各向异性纹理过滤**，显著改善石板、走廊与远景地面清晰度。
  - 安卓端维持 GLES 3.0 零额外 FBO 安全策略，切换画质稳定不闪退。

## 永远亭、命莲寺与植被写实化重制

- **永远亭与命莲寺建模／材质修复**：修复 40 组建筑网格的屋瓦与青石板倒置法线及黑斑问题；补全永远亭赏月团子案、雪见石灯笼、鹿威蹲踞、盛放荷花与药房药罐，以及命莲寺手水舍、青铜常香炉、双石灯与圣辇船甲板索具木桶等 3D 细节；修复命莲寺黄昏地面过黑并升级荷塘水面光学反射。
- **树木与草丛写实增强**：重绘写实树皮与多层树冠枝叶贴图，优化竹林、樱花、杉林与多叶动态草丛的透光次表面散射与随风起伏。

| 永远亭庭院写实对比 | 命莲寺参道写实对比 |
| --- | --- |
| ![永远亭写实升级](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v054/eientei_upgrade.jpg) | ![命莲寺写实升级](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v054/myouren_upgrade.jpg) |

![写实树木与动态草丛实景](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v054/foliage_grass.jpg)

## 首次同步推出 Windows 电脑版（.exe）

自 `v0.54.0` 起，每次发布将永久同步提供 **Windows x64 桌面版**、**Web 网页版** 与 **Android 通用／ARM64 双 APK**：

- **Windows 桌面版**：下载 `TouhouTravel-v0.54.0-Windows-x64.zip` 完整解压后双击 `TouhouTravel.exe` 即可运行（已内置完整红美铃等角色资源包，桌面端可开启完整 4× MSAA + FXAA 3.11 精致画质）。
- **安卓安装说明**：两款 APK 均使用原并行版官方签名（`io.github.chengtaoqu97.touhoutravel.parallel`，`versionCode 540`），直接覆盖安装即可保留全部存档与进度。

### 下载与校验清单

| 平台 | 安装包 | 大小 | SHA-256 |
| --- | --- | ---: | --- |
| **Web 网页版** | [立即在线游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=540) | — | GitHub Pages (`?v=540`) |
| **Windows x64** | [TouhouTravel-v0.54.0-Windows-x64.zip](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.54.0/TouhouTravel-v0.54.0-Windows-x64.zip) | 195 MB | `e8413b1bcecd72c7d73e7ec2787027a31dcf45214a16f1c4e0da862a3223c208` |
| **Android 通用包** | [TouhouTravel-v0.54.0-Parallel.apk](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.54.0/TouhouTravel-v0.54.0-Parallel.apk) | 243 MB | `2182fb5577d3519d254d0bd6fa3970edc17343577db374cfb023535db3fde0f8` |
| **Android ARM64 小包** | [TouhouTravel-v0.54.0-ARM64.apk](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.54.0/TouhouTravel-v0.54.0-ARM64.apk) | 194 MB | `6f8f80ff2f73f01fcb393b9bbc8f5b62b2cab1f243d4a2c116f2eae58a51c1db` |

