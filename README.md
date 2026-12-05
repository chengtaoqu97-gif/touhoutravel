# 幻想乡巡游 · 扫帚飞行

Godot 4.6.3 制作的《东方Project》同人网页 Demo。玩家可以步行、跑步、跃起，也能骑魔法扫帚探索幻想乡。

## 立即游玩与下载

- **浏览器**支持桌面键鼠和手机触屏，需要支持 WebGL 2 的浏览器。[打开游戏](https://chengtaoqu97-gif.github.io/touhoutravel/)
- **Android** 支持 Android 7.0 及以上，需 64 位系统（ARM64 或 x86-64）并支持 Vulkan 或 OpenGL ES 3.0。原生 APK 自带关卡资源，安装后可离线玩。[下载 APK](https://chengtaoqu97-gif.github.io/touhoutravel/downloads/TouhouTravel-v0.15.0.apk)
- **网页导出包**可在本地静态服务器运行。[查看发布页](https://github.com/chengtaoqu97-gif/touhoutravel/releases/tag/v0.15.0)

## 运行

用 Godot **4.6.3** 导入 `godot/project.godot`，按 F5 进入场景。全新克隆使用棱晶标记和程序化扫帚，可探索、采集并使用战斗技能。

安装同版本 Godot 的单线程 Web 导出模板，在工程根目录先运行 `python3 build_web.py`。导出后运行 `python3 -m http.server 8080 --directory dist`，在支持 WebGL 2 的浏览器打开 `http://localhost:8080`。网页开局可选电脑或手机。电脑默认 1440p，手机默认 1080p。资源缓存需使用 HTTPS 或 localhost。

电脑用 WASD 或方向键移动，鼠标拖动转向。步行时按 Shift 跑步、空格跳跃。R 上下扫帚，骑行时用空格和 Q 升降，向前飞时可随视线俯仰，按住 Shift 加速。V 切换第一和第三人称，E 互动，左键射击、右键激光、轻点 Q 释放极限火花。B 打开背包，J 打开飞行手记。第三人称可在视角按钮旁调节镜头距离。手机端可双指同时移动和转向，并用屏幕按钮跑、跳、上下扫帚、升降和全力加速。

## 玩法

- 妖精和首领战败后会回到自然中休养。游玩满一个幻想乡昼夜（10 分钟）后，琪露诺会回到雾之湖。也可打开设置，点琪露诺旁的「立即复活」。休养进度与冰晶分别存档。
- 从雾之湖南岸朝湖面飞，靠近琪露诺约 35 米后进入六阶段弹幕战。擦弹回 0.08 P；击败后收取冰晶，在森林炼药台永久习得冰锥（F 或触屏冰锥键）。

- 背包容量为 24 件。同种道具合并显示，每件都占用容量。网页版保留原有采集记录、背包和任务进度。
- 魔法森林小屋旁有两处制作点。西侧用三朵米色蘑菇炖火锅，东侧用红色、蓝色或彩虹蘑菇炼药。料理与药剂收入背包，使用后会短时间改变扫帚的飞行性能。
- 从妖怪之山南侧接近，依次通过三道金色航标。飞行手记可以追踪下一道航标，显示方向、距离和所需高度。
- 抵达博丽神社后，飞到拜殿东侧居所，在缘侧互动拜访灵梦。飞行手记会记录这次拜访。

## 可选角色素材

GitHub Pages 与 Android 发布包内置配布版魔理莎。自行从源码导出时可按下列方式接入角色模型。

将已获许可的 `marisa.glb`、`marisa_broom.glb` 和配套 UV 贴图放到 `godot/rider/local_assets/`，由 Godot 自动导入。模型沿用 v0.12 工程的骨骼及表情形态。可将已适配的 `walk.tres` 和 `run.tres` 放到该目录的 `gaits/` 子目录，或运行 `python3 bake_ground_gaits.py walk.vmd run.vmd` 从本地 VMD 烘焙。烘焙需要 NumPy 和 SciPy，走路压缩包需先解出 VMD。

代码使用 MIT 许可证，素材署名和适用条款另列。[许可证](LICENSE) · [素材署名](THIRD_PARTY.md)

## 地形与美术

采用 1 个 Godot 单位对应 1 米。参考用户提供的春川露诺《航拍幻想乡（城市天际线版）》的山河轮廓，Demo 的可探索范围为 12 × 10 公里，北部最高峰约 1921 米。三地之间有约 6 公里的连续小径。双叶湖水面约 2.80 平方公里，占划定湖区的 70%。参考图未附比例尺，以上为本 Demo 采用的尺度。神社台地约 98 × 114 米。石阶、鸟居、参道与拜殿参考原作图像。居所、缘侧、回廊、仓房、手水舍和茶亭参考东方 MMD 的院落演绎，建筑尺寸采用本 Demo 设定。

桌面模式采用动态平面倒影与折射。手机模式采用预烘焙的山脊倒影、短距离高精度植被和独立水面着色器。两端共享夏季天空、太阳和月亮的轨迹及岸边水色。600 秒昼夜循环依次经历凌晨、白天、黄昏和午夜。方向光随天体移动，入夜后居所和庭院的行灯发光。

一迅社世界设定、《东方求闻史纪》与原作图像资料的链接收录于网页的「场景手记」。设定原作属上海爱丽丝幻乐团。神社院落参考 [NuKasa 的博麗神社 mk2](https://seiga.nicovideo.jp/seiga/im6465125) 和 [THBWiki 原作建筑资料](https://thwiki.cc/博丽神社#结构与造型)。光色参考 [用户提供的演示视频](https://www.bilibili.com/video/BV1H5sm6vE5k/)。

技术架构、完整模块和参数见 [v0.7 场景视觉升级与接入](docs/visual-upgrade-v0.7.md)。

AI 与开发者交接见 [AI_CONTEXT.md](AI_CONTEXT.md)。

## 再次导出

安装 Godot 4.6.3 及其 Web 单线程发布模板，运行 `python3 build_web.py`。修改地理配置后，依次运行 `terrain_bake_v3.py`、`bake_atlas_ground.py` 和 `bake_water.py` 更新高程、地形材质与水域数据，再次导出。地形烘焙需要 NumPy、SciPy 和 Pillow。
