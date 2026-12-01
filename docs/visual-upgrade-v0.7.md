# v0.7 场景视觉升级与接入

## 整体架构

```text
World
├── Camera3D
├── SummerLighting  (day_lighting.gd)
│   ├── SkyAndAtmosphere  (WorldEnvironment)
│   ├── Sun  (DirectionalLight3D)
│   └── Moon  (DirectionalLight3D)
├── 动态地形  (atlas_terrain.gd)
├── 近景植被与区域森林  (nature.gd、regional_forest.gd)
└── 湖泊、河道与水池  (atlas_water.gd)
    └── 桌面端附近水域的镜面相机  (lake_reflection.gd)
```

`day_cycle.gd` 以同一个游戏时钟计算太阳和月亮的世界方向，以及日光、晨雾、晚霞和夜色权重。环境光、移动阴影、天空和水面同时读取这些值。日照由太阳与月亮各自的方向光提供。接近零贡献时才关闭对应阴影绘制，交接区间保留连续光照。林下光束与湖边雾层使用少量世界空间半透明片，环境雾叠加距离和林冠高度衰减。

### 一轮时间

| 阶段 | 区间 | 时长 | 天象与光照 |
|---|---|---:|---|
| 凌晨 | 0 ≤ t < 60 | 60 秒 | 太阳在东方由地平线下升起。浅蓝晨雾逐渐淡去 |
| 大白天 | 60 ≤ t < 360 | 300 秒 | 从东方扫过南侧高空，向西降到仰角 15°。方向光和地物投影持续移动 |
| 黄昏 | 360 ≤ t < 450 | 90 秒 | 太阳越过西侧地平线，火烧云由橙金过渡到粉紫 |
| 午夜 | 450 ≤ t < 600 | 150 秒 | 月亮沿自身轨迹升高。冷色环境光维持道路、树干和岩岸可读性 |

初次进入位于第 151 秒，开场为晴朗白天。坐标以 +X 为东、−X 为西、+Z 为南，表格里的 15° 按太阳在西侧天空距地平线的仰角处理。轨迹使用连续的三次插值，色彩在配色节点间平滑插值，600 秒与 0 秒的天空、光色和天体方向相接。界面的四个预览时间只改变渲染取样点，切换约用 0.95 秒淡入。

## 模块及可调参数

### 昼夜与节点

- [day_cycle.gd](../godot/scripts/env/day_cycle.gd) 包含周期、阶段区间、太阳和月亮的角度关键点、配色权重及预览插值。
- [day_lighting.gd](../godot/scripts/env/day_lighting.gd) 建立天空和两盏方向光，设置时间、环境雾、环境光和阴影预算。
- [world.gd](../godot/scripts/world.gd) 挂载光照节点，在相机更新后推进时钟，同步神社行灯和网页阶段标签。
- [project.godot](../godot/project.godot) 声明共享全局 Shader 参数。太阳和月亮使用单位方向向量。天空、雾片及水面共享连续的权重，无需分别计时。

### 天空、环境雾与光束

- [sky.gdshader](../godot/shaders/sky.gdshader) 计算太阳、月亮、星空和绘制云层。
- [summer_sky.gdshaderinc](../godot/shaders/summer_sky.gdshaderinc) 提供天空与水面共用的色彩和光晕模型。
- [bake_sky_cloud_layers.py](../bake_sky_cloud_layers.py) 把绘制云层浓淡、边缘和薄云烘焙进一张 `sky_cloud_layers.webp`。天空和水面使用同一张图。
- [airlight.gdshader](../godot/shaders/airlight.gdshader) 控制林下光束和湖面低雾。用 `span` 调整范围，用 `density` 调整密度。

### 水面

- [atlas_water.gd](../godot/scripts/env/atlas_water.gd) 为湖和河建立共享遮罩与材质，水池单独传入边界和水位。
- [water.gdshader](../godot/shaders/water.gdshader) 将波纹法线、景深折射、光谱吸收、岸边焦散、天光和反射融合。
- [mobile_water.gdshader](../godot/shaders/mobile_water.gdshader) 使用预烘焙的水深与远景山脊倒影。手机端不采样主画面颜色或深度，也不建立第二相机。
- [water_optics.gdshaderinc](../godot/shaders/water_optics.gdshaderinc) 集中定义水面光学函数。
- [lake_reflection.gd](../godot/scripts/env/lake_reflection.gd) 从主相机生成桌面端附近水域的镜像。远离水域和反射范围时平滑淡出。

### 树木、树叶与地面

- [atlas_ground.gdshader](../godot/shaders/atlas_ground.gdshader) 处理路径、泥土、砂砾、潮湿岸地和岩层，靠近相机时增加表面起伏表现。
- [atlas_terrain.gd](../godot/scripts/env/atlas_terrain.gd) 维护大地图地形的分块细节等级。
- [atlas_surface_scatter.gd](../godot/scripts/env/atlas_surface_scatter.gd) 用批绘制补充小径、湖岸和神社近处的落叶与小石。用 [bake_atlas_ground.py](../bake_atlas_ground.py) 更新岩层和表面纹理。
- [nature.gd](../godot/scripts/env/nature.gd) 负责近景树根、树皮、树冠及林下植被。
- [regional_forest.gd](../godot/scripts/env/regional_forest.gd) 和 [regional_foliage.gdshader](../godot/shaders/regional_foliage.gdshader) 批绘制中远景森林与树叶。层次由大面积色块、成簇轮廓和有限的光照色阶组成。透光响应由 [foliage_lighting.gdshaderinc](../godot/shaders/foliage_lighting.gdshaderinc) 提供。叶簇贴图由 [bake_canopy_sprigs.py](../bake_canopy_sprigs.py) 生成。

### 参数速查

| 参数 | 默认值 | 用途 |
|---|---|---|
| `SECONDS`、`INITIAL_TIME` | 600 秒、151 秒 | 昼夜周期及开场位置。改周期时同步调整四阶段、轨迹和配色关键点 |
| `SUN_TRACK`、`MOON_TRACK` | 时间、方位角、仰角 | 每个周期的首尾方位角相差 360°，首尾仰角相等 |
| `clarity` | 1.0，范围 0.3–2.0 | 越大时水下可见范围越深 |
| `wave_strength` | 1.0，范围 0–2.0 | 缩放两端共享的波纹法线及高光起伏 |
| `distortion` | 0.88，范围 0–2.0 | 桌面浅水折射幅度。偏移采样遇到遮挡时回退，减少岸线拖影 |
| `RESOLUTION_SCALE`、`MAX_WIDTH` | 0.50、1152 像素 | 桌面实时倒影视口。相机移动间隔 0.08 秒，静止间隔 0.32 秒 |
| 太阳及月亮阴影 | 电脑 2048、4 级联，手机 1024、2 级联 | 太阳绘制距离为 154 / 68 米，月亮为 109 / 54 米 |
| `relief_strength`、`geology_strength` | 1.15、0.76 | 地表微起伏与岩层。微起伏在电脑的 25–62 米、手机的 13–33 米之间淡出 |
| 地面散布物距离 | 电脑 66 米，手机 38 米 | 远处保留地表材质，近处才批绘制碎石和落叶 |
| 区域森林近景淡出 | 电脑 75–97 米，手机 53–71 米 | 用低模树冠接续远景，保留区域森林的轮廓 |
| 手工树近景淡出 | 电脑 69–82 米，手机 37–50 米 | 板根、枝杈与不同叶簇集中在走动时能看清的区域 |

## 整体接入与导出

源码包含完整的 Godot 工程、着色器、烘焙贴图和网页外壳。将整套源码解压后用 Godot 4.6.3 打开 `godot/project.godot`，主场景为 `res://world.tscn`。将模块合并到已有分支时，先合入 Shader globals 和昼夜节点，再合入水面与环境资产，最后更新网页回调 `clockPhase(stage)`。调整美术参数时同时在桌面实时水面和手机烘焙水面下检查湖岸。

安装 Godot 4.6.3 单线程 Web 发布模板后，从工程根目录运行 `python3 build_web.py`。部署 `dist` 即可。渲染器为 GL Compatibility，浏览器需支持 WebGL 2。桌面与手机维持各自既有的输出分辨率。性能差异来自阴影级联、反射调用和距离细节，而非缩小手机画布。
