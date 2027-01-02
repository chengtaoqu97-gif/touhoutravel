# AI_CONTEXT

## v0.56.1 · 花影流光

- 从 main 1c73a05、gh-pages 2fe1965 接续。[实景与下载](docs/release-v0.56.1.md) · [花田资源重建](tools/sun/README.md)。Web app/boot/resources v56.1，Android versionCode 561。延续 R2 的签名、16 KB 对齐和清单前置流程。保留原包名、存档键与路线。
- 太阳花田以 54、18、8 三角面的新花株承接原始近景。中远景共享花瓣、花盘与叶片图集，分区仍为 8 米。远坡使用有 mipmap 的花簇覆盖图。sun_trace.gdshaderinc 由 sun_meadow 与 marisa_surface 共用，在高度场上做日照遮挡采样，配合 16 向天空遮蔽与局部反光。单层高度场不能区分同一位置上下重叠的物体。
- 魔理莎使用单套半球光照和高光压缩，保留表情和描边。对照坐标 X −1559、Z 3724，白昼、月夜都需检查。tests/sun_garden.gd 增加屋顶和魔法阵遮蔽、图集与网格预算检查。另跑 moon_sites、v551_clarity、visual_budget、light_transport、scarlet_android_hud（原生参数 -- --native-ui）。真机帧率与 vivo 安装待验证。

## v0.56.0 R2 · Android 安装兼容

- 仅重封装现有 Android 并行版，版本号 560、原签名证书、游戏资源不变。发布页优先 R2，旧版下载保留。网页版与 Windows 不变。
- 旧包通过官方验签，但 JarInputStream 读不到位于尾部的清单。vivo 报错的具体原因还需真机确认。后续并行版使用 [兼容封装](android/README.md)，检查 CERT 文件、16 KB 对齐、v1/v2、原证书和顺序读取。务必保留原 release.p12，不要上传密钥或密码到仓库。
- [Android 14 检查](https://github.com/chengtaoqu97-gif/touhoutravel/actions/runs/53183302364) 已通过原版通用包覆盖安装、启动及 R2 通用包和 ARM64 包全新安装。

## v0.56.0 · 日轮花野

- 由 main e0fb346、gh-pages 8f26a36 接续。[实景与路线](docs/release-v0.56.0.md) · [07 号原工程出处、许可边界、坐标和重建命令](tools/sun/README.md)。按开源项目编号补上 06 和 08 之间的太阳花田与山野。地图北朝上，中心 (-1590, 250, 3680)，从迷途竹林往西南。地理草案只作为相对方位参考。
- sun_field.gd 与 moon_precinct.gd 共用建筑材质、树干空间索引和扫掠碰撞。moon_sites.gd、moon_sites.gdshaderinc、atlas_ground.gdshader 与 tools/sun/bake.py 的地形坐标必须成套修改。舞台前阶、西阶与山门可通行。提琴、太鼓和灯笼为陈设，无新增剧情或演奏交互。
- 大地图显示花田、小径和建筑。原 31 个魔法阵顺序保留，追加 sun_pass、sun_stage、sun_trail 至 34 个。同步 Android 和 Web 地区名称及两份中文子集。延续并行版包名与签名，Android code 560，Web v56.0 增量复用 v55.1。导出仍按之前的流程补回红美铃资源与署名。
- 验证入口为 tests/sun_garden.gd、moon_sites.gd、v551_clarity.gd、visual_budget.gd 和 scarlet_android_hud.gd -- --native-ui。测试验证游览路线、落点、网格接缝和植被释放。手机性能仍需真机测量。

## v0.55.1 · 清影明眸

- 同步 main d6e3928 和 gh-pages 86474e5。[本次说明](docs/release-v0.55.1.md)。补接 [v0.54.0 新模型、场景、Windows](docs/release-v0.54.0.md) 和 [v0.55.0 表情与抗锯齿](docs/release-v0.55.0.md)。Godot 4.6.3 Compatibility。Android Parallel 551，签名和存档键不变。
- marisa_face.gd 将表情权重和最终眨眼遮罩分离。marisa_surface.gdshader 的眼睑补色须用显式 mip，退回隐式各向异性采样会在 Mesa 上复现闭眼整脸变黑。四张非面部图使用 S3TC / ETC2，Web 同时导出两种格式。外部红美铃运行时模型和署名仍须打入三个平台。
- world.gd 的渲染档位独立于原生 HUD，Windows 不能因原生菜单被归到移动 GPU。移动端使用 film_finish 的紧凑分支，手动流畅、内存警告和超过 280 万像素的移动画布关闭它。超宽屏室内只缩放一次。filtered_joint.gdshaderinc 供村庄与月庭共用。32 个全局槽未增加。
- Web app-v55.1、boot-v55.1、resources-v55.1。使用 v55.0 分块复用与 v26.0 引擎。回归见 tests/v551_clarity.gd、visual_budget.gd、visual_native.gd（独立空 XDG_DATA_HOME，传 -- --native-ui）及 visual_canvas.cjs。缺少崩溃设备日志，真机长时间稳定性待验证。

## v0.53.0 · 竹影月庭（Godot 4.6.3 Compatibility）

- 基于 main 701b7d8 和 gh-pages e78725a。[地图与实景](docs/release-v0.53.0.md) · [原作方位、Gensokyo 3D 06 和 08 号场景来源及转换](tools/moon/README.md)。地图北为负 Z。人里东北命莲寺 (-2295,-1410) 接北郊参道。竹林位于人里东南，与妖怪之山相反。永远亭 (-145,2386) 旋转 -150°。本次开放地表与登船栈桥，不包含可切入的室内或地下场景。
- MoonSites 与同名着色器处理地面和路径。月庭与寺院由 moon_precinct.gd 按距离分区加载，步行、镜头、飞行共用 moon_bounds.gd 凸包和近处树干网格。调整源模型后重新烘焙并测试登船长梯。大地图与网页、原生地名使用 bamboo / eientei / myouren。魔法阵在原有 26 个 ID 后追加 bamboo_entry、bamboo_kiln、eientei_gate、myouren_sando、myouren_hall。
- 网页 app-v53.0、boot-v53.0、resources-v53.0。Android Parallel versionCode 530，保留并行版证书、包名和旧存档键。导出须保留新场景 LICENSE.txt 和原红美铃模型、署名，执行 compact_gles.py、16 KB 对齐与签名。测试 moon_sites、village_atlas、visual_budget、light_transport、danmaku_readability、v39_shore_flight 及两个原生 HUD 场景。每个原生测试使用独立的空 XDG_DATA_HOME 并追加 -- --native-ui。安卓真机画质、帧率待验证。

## v0.52.0 · 檐下晴光（Godot 4.6.3 Compatibility）

- [实景与版本说明](docs/release-v0.52.0.md)。源码基于 2a13c66，网页基于 f3871c7。保留前版地标、交互、20 条路线、86 处建筑占地、279 个碰撞体、26 座法阵、包名及存档键。新增稻荷祠石狐与曲面鸟居、稗田邸池庭、寺子屋木廊、半钟、足洗邸及柳桥装饰，仍为 73 个流式分块。
- [重建说明](tools/village/README.md)。courtyards.py 负责新增模型。bake.py 调用 transport.cpp 离线构建 BVH 并沿半球追踪可见性和一次漫反射，写入既有顶点色。street_light.png 的 A 通道记录每格最高三角面的高度，红绿蓝三通道沿用原义。street_transport.gdshaderinc 用于建筑与行人的日光遮挡，庭院水面也采样此高度图。修改村庄时一起重建网格和光照贴图。
- 地面、树冠、草、光束与湖面反射使用分档的高度场和探针追踪，未增加全局参数槽、全屏拷贝或光源。树下补光和透光见 canopy_raytrace.gdshaderinc、hemisphere.gdshaderinc。保留移动端禁用 HDR 后处理的限制。
- Web 使用 app-v52.0、boot-v52.0 与 resources-v52.0，复用 51 及更早的相同分块。Android Parallel 版本码 520，同一证书的通用包和 ARM64 包。保留运行时红美铃导入文件和署名，继续执行 compact_gles.py、16 KB 对齐和 v1/v2/v3 签名。
- village_atlas 增加实测街区高度图、通道和分块包围球检查。另跑 light_transport、visual_budget、danmaku_readability、v39_shore_flight、v43_lock、scarlet_android_hud。末两项分别使用空 XDG_DATA_HOME 并传 -- --native-ui。已做 Godot 实景、打包资源和 WebGL 触控布局检查。安卓真机体验待验证。

## v0.51.0 · 里巷百景（Godot 4.6.3 Compatibility）

- [实景与版本说明](docs/release-v0.51.0.md)。基于 4b203d9，深度挖掘开源 `Chaotic-Pendulum/Gensokyo-3D` `02-Human-Village.blend` 并对照东方 Project 原作设定补全人间之里全地标：35+ 间临街町屋原版 `奉書` 竖挂招牌（含雾雨道具店）、铃奈庵《文文。新闻》/贷本返还窗贴与青铜店铃、桥南二八荞麦、稗田邸金字匾额/池泉水景/36 座夜光石灯笼/稗田文库挂牌、寺子屋 442 根竹垣与运松庵石置屋顶、柳桥北岸可行走纳凉川床、东门外田端稻荷祠与朱红鸟居、西门外足洗邸（河童旧仓库）茅草顶与雷木山鼠祠、里中井户 `(1.8, -16.8)`、双木荷车、四口道标、带四面斜撑木梯与半钟的火见橹，以及龙神像天气联动双眸。保留主村 45,944 m² 面积、86 处占地、20 条行人路线、26 座法阵 ID、Atlas.otf 字体子集和全部存档键。
- 全部新增几何仍合入单材质 `canal.gdshader`（扩展 `k=20` 茅草、`k=21` 池泉、`k=22` 天气联动龙眼、`k=23` 石灯笼暖芯，零新增全局参数槽位维持 32/32，零片段 `varying` 写入）与 73 个 24 m 空间流式细节块（`craft/block00..72.res`，`pack.gd` 自动清理过期分块）。`canal0.res` 2.9 MB、`canal1.res` 3.8 MB、`canal2.res` 441 KB。刷新 `banks.png`、`street_light.png` 与 `canopy_probes.png`。`world.gd` 新增 6 处地标交互（雾雨道具店、鲵吞亭、稗田邸、寺子屋、田端稻荷祠、足洗邸），龙神像云量改读 `clouds.density` 避免运行时调用编辑器专用接口。
- Web 用 `app-v51.0.js`、`boot-v51.0.json` 与 `resources-v51.0.json`，复用 `v26.0` 引擎与 `v50.0` 及以前未变分块；保留红美铃运行时 `.scn`/`.import`（不入 `main` 源码库）。Android Parallel 版本码 **510**，导出通用包（ARMv7 + ARM64 + x86_64）与 ARM64 精简包，均保留红美铃导入文件与 `MEILING-CREDITS.txt`、执行 `compact_gles.py`、`zipalign -P 16` 与原并行版证书 v1/v2/v3 签名。
- 回归覆盖 `tests/village_atlas.gd`（新增 6 处新地标通行、川床可行走高度与足洗邸平地验证）、`light_transport.gd`、`visual_budget.gd`、`danmaku_readability.gd`、`v39_shore_flight.gd`、`v43_lock.gd`、`scarlet_android_hud.gd` 及 OpenGL Compatibility 6 机位实景截图。

## v0.50.0 · 柳影灯市（Godot 4.6.3 Compatibility）

- [实景与版本说明](docs/release-v0.50.0.md)。基于 5a292dc，范围为人间之里街道、建筑外观、运河和四种行人模型。保留 86 处占地、263 个碰撞体、20 条路线、法阵 ID、地图和存档。建筑来源与生成命令见 [tools/village](tools/village/README.md)。
- canal0/1/2 分别承载主体、中景和远景。canal2.res 的 craft_extents 与 craft/blockNN.res 一起生成。当前为 67 块，低档或普通档按距包围球 32 或 52 米加载，离开时留 18 米，按距离每帧最多加载一块。旧版 canal1 的 123 米阈值已改为低档 178 米、普通档 206 米。willows.res 使用柳条图集。banks.png 为两岸立面反射贴图，street_light.png 提供接触阴影与灯色。只动村内地面分支。
- Web 用 app-v50.0、boot-v50.0 和 resources-v50.0，保留 launch-v49.0 和 minimap-v49.0。Android Parallel 版本码 500，通用包和 ARM64 包共用旧签名，保留红美铃导入文件和署名，继续 compact_gles.py、16 KB 对齐、v1/v2/v3 签名。
- village_atlas 回归增加分块加载顺序、进出村卸载与返回，配合 visual_budget、danmaku_readability、v39_shore_flight。安装验证用 Android 14 模拟器，尚未在安卓真机验证。

## v0.49.1 · Android 安装兼容更新

- 仅安卓并行版升至 491，网页沿用 490。Android Parallel 开启 armeabi-v7a，保留 arm64-v8a、x86_64。另提供只带 arm64-v8a 的小包。沿用原证书，两个包同包名、同版本号。保留红美铃模型和署名，运行 compact_gles.py，在签名前执行 zipalign -P 16，开启 v1、v2、v3。检查旧包升级和新装。

## v0.49.0 · 柳桥人家（Godot 4.6.3 Compatibility）

- [游玩说明及实景](docs/release-v0.49.0.md)。源码基于 83f23de 的 Gemini v0.48.0 同步，网页从 v45.0 升至 v49.0，Android Parallel 版本码 490。包名、签名、存档键和 26 座魔法阵 ID 沿用 480。保留红美铃导入模型及署名，继续使用 compact_gles.py 和 16 KB 对齐。
- 人间之里中心 (-2520, -900)，地面高度 18.4 米。村区 224 × 208 米，四角各裁 18 米的等腰直角三角形，面积 45,944 平方米，不计村外食堂和太鼓桥。运河街区用 Gensokyo 3D v0.1.0 的 02-Human-Village 外观改造，保留原版城门、外围建筑与外部过河路线，不开放新室内。来源、许可及重建见 [tools/village](tools/village/README.md)。
- architecture/village/blocks.gd 是建筑占地、高度、碰撞、地图和探针的共同数据。Site.CROSSINGS 为三座桥，龙神像广场沿用 village_plaza，480 存档落入新建筑时放到柳桥南岸。canal0 为主体，canal1 为近景，canal2 为远景。低档在 123 米裁掉细节，235 米外切远景，回程留 25 米缓冲。四组 MultiMesh 行人共 20 条路线，远处和夜间减量，无独立物理和动态灯。
- 点击小地图或按 M 打开 scripts/ui/travel_atlas.gd，触摸拖动和双指缩放，电脑支持鼠标拖动及滚轮。安卓返回键和网页后退先收地图。网页保留原有导览，Shift+M 收起小地图。更新地名后留意 Atlas.otf 字体子集。
- 回归命令为 `godot --headless --path godot --script ../tests/village_atlas.gd`，检查面积、通行、交互点和地图坐标。另跑 visual_budget、danmaku_readability、v39_shore_flight。Android 已校验签名和对齐，尚未真机测试。

## v0.48.0 · Gemini 并行版同步

- 来源为用户提供的并行版 APK（480），SHA-256 为 35be2594d592a1f3087766f49d2671162e3cd57a1f467f01f4a55cd9e8c09c76，签名与 450 一致。以 fcbe204 为基础按差异还原变更脚本、着色器、树冠和湖面探针，保留其他工程源码。重新导出的脚本字节码逐个比对，只有 human_village.gd 因模型路径不同而变化。没有收到原始工程或建模文件。
- architecture/village 下的近远景使用交付包的导入态 .scn 直接加载。保留人间之里广场、夜雀食堂、太鼓桥、建筑碰撞、互动和 3 座魔法阵，连同树冠光照和战斗判定显示调整一并同步。canopy_probes 与 lake_probes 导入产物已与 480 核对。旧版 bake_light.py 不包含人间之里和新树冠数据，不可直接覆盖。
- 此为 Android 版本的源码同步节点。网页整合在下一版完成，仍须保留原来的红美铃模型和署名。

## v0.45.0 · 光渡山湖（Godot 4.6.3 Compatibility）

- [更新记录和实机对比](docs/release-v0.45.0.md)基于 main de08e91。仅调整室外光影，不改地图、碰撞、战斗、操作、音频、UI 或存档。保留 v0.44.0 的星轨读谱。
- 完成 Godot 资源导入后在仓库根运行 `python3 tools/bake_light.py` 可重烘焙，需要 PATH 内的 godot 4.6.3、NumPy、SciPy 和 Pillow。读取 atlas_height 和额外的博丽丘陵。sun_paths.png 左半 RGB 为东、东南、南地平线高度角正弦，A 为 24 方位余弦加权遮挡，右半 RGB 为西南、西、北，A 原样复用 scarlet_trail_mask。不要开 alpha 边界修复，保持线性无损与 mipmap。地貌、路径遮罩或树木布局改变后重烘。
- tools/shore_probes.gd 在独立用户目录内读取便携端场景固定树木和区域格点。lake_probes.png 是 4 m 栅格，记录水平空程、地面和树冠顶高。water_optics 在主湖区按反射线查询，精致最多 8 步、均衡最多 5 步、流畅直接跳过。原生电脑精致档优先保留平面镜像。
- day_lighting.key_path 与 ridge_light 配合。按 project.godot 实际声明，全局参数从 31 个到 **32/32**，已达 compact_gles.py 限额。不要再直接增加槽位。桌面精致档在 film_finish 中按投影太阳位置做亮度遮挡采样，手机不启用这层屏幕拷贝或 HDR 辉光。
- 回归含 tests/light_transport.gd、visual_budget、v36_surfaces、v39_shore_flight、danmaku_readability 和 Chromium WebGL。手机截屏使用桌面 Compatibility 的便携渲染路径，Android 真机未测。Web 用 v26.0 引擎、v45.0 清单，复用 v44.0 清单中的 24 个包分块。Android Parallel 450，导出时继续从已验证的上版包保留红美铃运行时模型、执行 compact_gles.py、16 KB 对齐和原并行版签名。

## v0.44.0 · 星轨读谱（Godot 4.6.3 Compatibility）

- [更新记录](docs/release-v0.44.0.md)基于 main 1420720（完整保留 v0.43.0 动态晨曦标题、四组加载卡、独立自动锁定与切锁、安卓横屏/返回确认与低内存保护），合入完整 3D 东方弹幕「星轨读谱」系统与星光特效精修。
- `godot/project.godot` 新增 3 个全局着色器参数（`genso_player_core`、`genso_battle_axis`、`genso_focus_weight`，总槽位 23 ≤ 32 满足 `android/compact_gles.py`）。`scripts/combat/danmaku_guide.gd` + `shaders/combat/danmaku_guide.gdshader` 单批 MultiMesh 渲染星盘躲避切面（空中 Boss 垂面+水平参考环，地面/大图书馆腰高 XZ 平面并过滤头顶弹）、1.6 秒曲线/重力前瞻落点、4 星光珠收缩时序环、双菱直击锁、双层星光轨迹丝带、光束双环六角预警及擦弹金青涟漪。
- `scripts/combat/waist_markers.gd` + `shaders/combat/focus_core_ring.gdshader` + `shaders/combat/graze_shell.gdshader` 升级相机朝向双向八芒星判定光环与虹光扫描擦弹护罩；`scripts/combat/danmaku_overlay.gd` 负责盲区高对比方向箭头、`<0.42 s` 直击心跳边警、低速四角星纹及左下角「`◇ 低速读谱`」按钮（桌面按 **O** 切换或按住 **Alt/Ctrl**，避开网页 **B** 背包键）；`marisa_combat.gd` 擦弹联动星盘涟漪与限频星芒火花。
- 四套弹幕着色器（`boss/ice.gdshader`、`shaders/boss/meiling_qi.gdshader`、`shaders/boss/aya_wind.gdshader`、`scripts/patchouli/voile_ink.gdshader`）统一接入读谱景深对比、深墨外廓、48% 致死白芯、0.18 秒虹光出生绽放及冰晶棱面闪光；重构琪露诺暴风雪走廊/完美冻结/前倾冰雹、露米娅夜雀与暮色帷幕、帕秋莉六阶段立体符卡及大图书馆读谱支持。
- 回归：`tests/danmaku_readability.gd`（21/21）、`tests/v43_lock.gd -- --native-ui`（13/13）、`tests/scarlet_android_hud.gd -- --native-ui`（42/42）、`tests/patchouli.gd`（155/155）及全套 Boss/音画/飞行/预算测试全通过，8 个着色器经 Mesa OpenGL Compatibility 零错误编译。Web 复用 `v26.0` 运行时与 `boot-v43.0.json` 分块；Android Parallel `versionCode 440`、`compact_gles.py`、16 KB 页对齐并保留红美铃运行时资源与原并行版签名。

## v0.43.0 · 晨曦启程（Godot 4.6.3 Compatibility）

- [更新记录](docs/release-v0.43.0.md)基于 main 63a68c5。动态标题由 ui/dawn.png、sunrise_backdrop.gd 和 touhou-title-sunrise.gdshader 组成。启动渐黑后进入原生 android_boot 或网页 startWorld。travel_card.gd 与 dist/launch-v43.0.js 复用现有飞行和三位 Boss 的插图。安卓只加载一张，兼容模式跳过。Dawn.otf 是补字字体。
- Voyage 处理原生返回确认，禁用直接退出。Android 横屏允许左右翻转。网页首次触控请求全屏和横屏，浏览器可能拒绝。网页的返回确认依赖浏览器历史及用户交互。
- 自动锁定首选项保存在 journey.cfg，默认开。I 和 Tab 对应 combat/autolock、combat/switch_lock。通过 lockState 同步两端，保留 combatState 参数。多目标按有效实例 ID 切换，死亡、遮挡或移出范围后取消固定。自动射击独立。图书馆单 Boss 战也能关闭锁定。
- 自动画质从均衡档启动，保留动态升档。系统内存警告启用当前会话的低档保护，合并同帧安卓缩放请求。安卓真机闪退原因未确认。网页 v43.0 复用 v26.0 引擎和 24 个旧分块，新增 9 个分块。Parallel versionCode 430，沿用原签名。导出仍需从上一包保留红美铃资源。
- tests/v43_lock.gd 要用空 XDG_DATA_HOME 加 -- --native-ui。已验证锁定与实弹、返回和内存告警。原生加载与旧存档恢复通过 scarlet_android_boot，战斗界面通过 scarlet_android_hud、v42_hud.py。旧 combat_smoke 在 63a68c5 和本版同样有 23 处断言失败，涉及早期灵力、技能等规则。

## v0.42.1 · 技能与任务图标（Godot 4.6.3 Compatibility）

- [更新记录](docs/release-v0.42.1.md)基于 574b72e。仅替换射击、六个技能与任务图标。保留 v0.42.0 的排布、动效、小地图和横坐图标。
- 网页 icons-v42.1.css 复用触屏主题的 --emblem 和电脑端原有 SVG。原生 orbit.gd 按主题加载 v0.41.0 的独立纹理，orbit_seal.gdshader 按整张纹理取 UV。任务入口和指引共用 godot/ui/quest_scroll.svg，网页副本为 dist/assets/quest-scroll-v42.1.svg。
- 已检查四套主题的 28 个战斗图标，通过 tests/v42_hud.py 和原生 scarlet_android_hud.gd 的 42 项检查。网页 v42.1 复用 v26.0 引擎和 22 个旧分块，新增 9 个分块。Android Parallel versionCode 421，沿用原并行版签名，未做安卓真机测试。

## v0.42.0 · 星轨巡游（Godot 4.6.3 Compatibility）

- [更新记录](docs/release-v0.42.0.md)基于 e408517。本次只改游玩界面。网页从 dist/index.html 加载 minimap-v42.0.js、orbit-v42.0.css 和 orbit-v42.0.js。沿用原有指令、触控捕获及四套主题。技能显隐仍由 CombatHUD 管理。
- 安卓原生入口在 godot/scripts/mobile/android_hud.gd，图标和动效在 orbit.gd。小地图使用 orbit_map.gdshader 裁圆，技能用 orbit_seal.gdshader 处理图集内的冷却与充能。室外藏书按钮移到生命条上方，修改位置时要同步网页摇杆和视角区域的裁剪。
- 图标源文件为 tools/hud-orbit.svg，6 列 5 行，每格 144 px。用 Inkscape 导出 godot/ui/orbit.png 并同步转为 dist/assets/orbit-v42.0.webp。格子顺序对应 Orbit.KEYS 和 CSS 中的背景位置。
- tests/v42_hud.py --chrome /usr/bin/chromium 覆盖网页多指操作、四套主题、六种手机尺寸与两种桌面尺寸。原生 scarlet_android_hud.gd 和 v39_shore_flight.gd 分别使用空的 XDG_DATA_HOME 与 -- --native-ui。安卓未实机测试。
- 网页 v42.0 复用 v26.0 引擎和 boot-v41.0.json 中 20 个数据分块，新生成 10 个分块。红美铃沿用上一版导出资源。Android Parallel versionCode 420，旧并行版签名与 16 KB 对齐校验通过。

## v0.41.0 · 幻想乡的日常（Godot 4.6.3 Compatibility）

- [更新记录](docs/release-v0.41.0.md)基于 df29469。四位室外角色各自在 *_pose.gd 控制待机手势和视线，帕秋莉在 controller.gd 换坐姿、站姿和 LOD 时重绑。复用 marisa_ink.gdshader，跳过眼部贴片和透明特效。
- scripts/boss/cast_motion.gd 用 SkeletonModifier3D 在原动作后为五套现有蒙皮叠加肩臂、躯干惯性与衣发延迟。引擎在渲染后还原基础姿势。妖精共用 npr_common.gdshaderinc，保持原 MultiMesh、刷怪与战斗规则。灵梦目前只以文字出场。
- 用导出包运行 tests/v41_cast.gd 检查五人及帕秋莉两档模型。通过角色动作、战斗、拜访、图书馆与 v35_routes 检查。旧 wild_ecology.gd 仍按旧版出生距离和安全范围断言，未通过，未改刷怪逻辑。
- 网页 v41.0 沿用 v26.0 引擎。用 boot-v40.0.json 和所引用分块复用 21 块，新增 7 块。红美铃模型沿用上一版导出资源。Android Parallel versionCode 410，同签名、16 KB 对齐，未做安卓真机测试。

## v0.40.0 · 墨线与衣褶（Godot 4.6.3 Compatibility）

- [本版更新](docs/release-v0.40.0.md)基于 v0.39.0 的 6ba9d2b，仅改玩家角色。角色 GLB 保留原文件。marisa.glb.import 引用 rider/soft_skin.gd，在编辑器导入时细分指定衣片、生成褶皱与缝边数据、追加 12 根有权重的骨骼。旧工程若仍显示 298 根骨骼，重新导入 marisa.glb 后应为 310 根。脸部保持 45 个形态。
- marisa_appearance.gd 仅为角色的实体表面挂接 marisa_ink.gdshader，眼部贴片和扫帚跳过描边。marisa_surface.gdshader 与 Finish 枚举对应，裙面顶点色 R 存褶皱明暗，G 存离自由边的距离。
- marisa_dynamics.gd 在 marisa_rider.gd 完成姿态和手脚 IK 后处理局部惯性、发束和 22×8 段裙骨。横坐保留原来的膝部折角，自拍重复提交时跳过二次积分。未改移动控制、碰撞、剧情、UI 或音频。
- tests/v40_rider.gd 可检查蒙皮权重、描边、30 与 60 帧下的回弹、骑乘与横坐接缝，在工程和导出包上均已通过。另通过 ground_gaits、flight_smoke、aster_motion_integration、v39_shore_flight -- --native-ui、v37_dive_flight 和 scarlet_third_person。
- 网页清单 v40.0 继续使用 v26.0 运行时和 flight-controls-v39.0.js。分块前准备 boot-v39.0.json 及其引用的 v35.0、v36.0、v37.0、v39.0 分块，本次复用 20 块、新增 6 块。导出 Web 和 Android 时继续保留上一版包内的红美铃模型。
- Android Parallel versionCode 400，沿用原并行版签名。已核对两端玩家模型与脚本一致，APK 经 compact_gles、16 KB 对齐与签名校验，未做安卓真机测试。

## v0.39.0 · 潜游雾湖，漫步林间（Godot 4.6.3 Compatibility）

- [本版更新和操作](docs/release-v0.39.0.md)基于 v0.38.0 的 ccb2336，保留其 TouhouSfx 和七首配乐。移除 Voyage、Android HUD 和 Web 按钮音触发以及对应选项。spark 主音量从 0.76 降至 0.45。已发布过的音频资源 ID 仍保留。
- world.gd 的 _fly 在主动下降时允许穿过深水水面。电脑按住 Q 达 220 毫秒，触屏用下降。broom_flight.gd 依据浸入程度降低巡航速度至 68%，限制向下穿透与湖底间隙。swim.active 也适用于骑乘入水及换气阶段，判断徒手游泳要同时检查 not pilot.mounted。swimming.breathe 按头部高度统一扣氧，水下切换到游泳保留气量和眼睛高度。读档回到水面。
- lake_headlands 移除 LakeRockShelves 长条石台，只沿等高线布置独立岸景。habitat.gd 在相机附近复用 8 米网格，按道路、水深、坡度和交互物筛选实例。habitat_meshes 生成 11 组近景模型，另有 1 批接触阴影。MultiMesh 保持 use_colors=true 和白色实例色以免 GLES 显黑。睡莲和水面共用 surface_waves.gdshaderinc。新场景装饰不参与碰撞或采集。
- Android HUD 按触点起始区域固定摇杆与视角，优先处理已捕获的拖动。Web 加载 flight-controls-v39.0.js。摇杆操作期间禁用捏合。地面动作在 marisa_rider.gd 保留原脚底支撑和 IK，按速度变化和朝向叠加转身、起停、手腕与腿部动作。
- 回归用 tests/v39_shore_flight.gd，另加 -- --native-ui 检查触屏按下顺序，网页手势用 node tests/v39_touch.js。已检查 ground_gaits、v37_dive_flight、flight_smoke、audio_smoke、v38_touhou_audio、mountain_trees、v36_surfaces 与 v35_routes。未做安卓真机测试。
- 网页清单 v39.0 沿用 v26.0 运行时。当前导出布局与 v37.0 相近，执行 web_chunks.py 前需复制 boot-v37.0.json 和它引用的 v35.0 至 v37.0 分块。本版复用 18 块、新增 7 块。Pages 目录约 1093 MiB，清理时注意跨版依赖。Android Parallel 390 / 0.39.0。两端保留上版红美铃运行时模型，安卓执行 compact_gles.py、16 KB 对齐及同证书签名，签名材料不入库。

## v0.37.0 · 风行碧波（Godot 4.6.3 Compatibility）

- [本版更新与操作](docs/release-v0.37.0.md)基于 v0.36.0。swimming.gd 管理入水、划水、浮力与换气。浅滩可走，深水游速 1.42 米/秒，按住 Shift 下潜、空格上浮，触屏用升降键。头部入水才消耗氧气，30 秒耗尽后自动上浮，恢复至 25% 后可继续下潜。水中读档回到原横向坐标的水面。水面按 R 骑乘。
- broom_flight.gd 和 marisa_rider.gd 负责转弯倾斜、俯冲增速、爬升减速、滑行和游泳姿态。战斗时收敛镜头变化。breath_meter.gd 同时显示氧气和水深，Web 和 Android 触屏同步切换提示。
- atlas_water.gd 在近处使用 96 米波浪网格，远处衔接平面。water_optics 按风向计算法线、反光、泡沫和尾迹。移动端水面单次绘制并写入深度，避免起伏处的白色裂纹。lake_bed 与 motion_traces 用 MultiMesh 绘制水草、石块、气泡和飞行气流。神社浅池不生成湖底场景。
- day_lighting 更新 genso_cloud_flow，weather_light 统一场景和人物的云影。电脑精致档手动选择 2160p 时允许更高的三维分辨率，保留性能降档和移动端上限。未新增动态光源。
- tests/v37_dive_flight.gd 覆盖岸边切换、潜水、暂停、换气、读档、复活、骑乘及飞行速度。已检查桌面、原生触屏模拟、WebGL 和 visual_budget、flight_smoke、v36_surfaces、mountain_trees、v34_fixes、v35_routes。尚未验证安卓真机和实机 4K 帧率。
- 网页使用 v37.0 清单和 v26.0 运行时。执行 web_chunks.py 前将 gh-pages 的 world/boot-v36.0.json 和它引用的 v35.0、v36.0 分块放到 dist/world。本版复用 18 个游戏分块，新增 5 个。Pages 目录约 994 MiB，接近容量上限，清理前要核对各清单的引用。
- Android Parallel 版本 370 / 0.37.0。网页与 APK 保留上版红美铃运行时资源。安卓执行 compact_gles.py、16 KB 对齐、原并行版证书比对和签名验证。签名材料放在仓库之外。

## v0.36.0 · 林间光影（Godot 4.6.3 Compatibility）

- [本版更新](docs/release-v0.36.0.md)以 v0.35.0 为基础。地图、采集规则、角色、操作和存档格式保持原样。
- 在仓库根执行 `godot --headless --path godot --script ../tools/bake_surface_marks.gd` 可重建 512×512 的 surface_marks.png。RGBA 分别记录草叶笔触、碎石高度、落叶高度和树冠间隙。按线性数据读取，开启 mipmap，关闭 fix_alpha_border。atlas_ground 与 scarlet_surfaces 共用此图。
- 林道近景对道路距离做插值。日照控制林间光斑，远景与流畅档降低采样。nature.gd 用一个 MultiMesh 处理蘑菇贴地阴影，随节点离树隐藏，重新长出时复用原槽位。
- regional_forest 为枝干生成环绕 UV，foliage_lighting 统一树叶明暗。shrine_surfaces 处理木纹、朱漆与瓦釉。scarlet_surfaces 以 estate_origin 计算砖墙、彩窗和入口灯光。day_lighting 调整晨昏补光和林雾，安卓继续用固定阴影设置，未新增灯光节点。
- 回归脚本 tests/v36_surfaces.gd 可在无窗口模式检查采集与昼夜，使用 Compatibility 图形环境时还会核对贴图 mipmap 和阴影实例位置。另测 visual_budget、mountain_trees、v34_fixes、v35_routes 和 WebGL 启动。安卓尚未真机验证。
- Web 使用 v36.0 清单和 v26.0 运行时。web_chunks.py 可复用已校验的 v35.0 分块。重新打包前将 gh-pages 的 boot-v35.0.json 和对应分块放入 dist/world。发布和清理旧版本时须保留新清单引用的旧文件，避免误删。Pages 空间已接近上限。
- Android Parallel 版本为 360 / 0.36.0。两端继续保留上一版红美铃运行时资源，仅放入游戏包。执行 compact_gles.py、16 KB 对齐、原并行版证书比对和签名验证。签名材料保留在仓库之外。

## v0.35.0 · 山路与野遇（Godot 4.6.3 Compatibility）

- 在 v0.34.0 的基础上，为魔法森林、雾之湖、博丽神社、红魔馆外、妖怪之山、河谷原野各新增 3 个传送点，共 23 个。详见 [区域清单](docs/release-v0.35.0.md)。保留原有 5 个 ID 和顺序，存档继续沿用 activated_circles 和 last_circle。
- teleport_shrines.gd 输出 region 分组和坐标。Web flight-panel-v35.0.js 与 Android HUD 均按区域折叠，默认展开当前位置。北谷登山路和妖怪之山的未激活标记探测距离提高到 900 米，其余 350 米。远处法阵暂停视觉更新。Routes.otf 为 Noto Sans CJK SC 补字子集，许可见 licenses/OFL-Noto-Sans-CJK.txt。
- regional_catalog.gd 中每区 4 个稳定存档键，依次对应 wild_regional.gd 行为、regional_models.gd 造型及 android_meshes/regional_XX.res。改模型后在桌面执行 godot --headless --path godot --script ../android/bake_wild.gd。新增 24 种野怪按需创建对象池，每种 1 个 MultiMesh，复用原弹幕池和总组数上限。
- wild_ecology.gd 以 geo.area 和红魔馆外的专属范围判断区域，生成和移动时均检查边界，通用种保留昼夜限制。法阵周围 12 米保护，射命丸文战斗期间清退野怪。未改动室内剧情。
- 回归入口为 tests/v35_routes.gd，覆盖普通模式和 -- --native-ui、落点、存档、分组交互、自然刷新、区域限制、弹幕、掉落与计数。另有 tests/v34_fixes.gd 和 tests/world_chests.gd。旧 tests/wild_ecology.gd 在上版即有与实际参数不符的断言。
- Web 使用 v35.0 分块和原 v26.0 运行时，部署到 gh-pages。Android Parallel 版本为 350 / 0.35.0，包名不变。Web 与原生包均需从上一版已发布 PCK 保留红美铃的运行时 .scn 和 .import，禁止单独公开模型。原生 APK 执行 compact_gles.py、16 KB 对齐，发布前核对旧并行版证书并签名。签名材料不得进入仓库。

## v0.34.0 · 绘卷同调：UI 风格统一、四技能上限与 Android 高画质稳定修复（Godot 4.6.3 Compatibility）

- **UI 风格全皮肤统一**：生成 `godot/ui/themes/{note,stg,wa}/{wind,rainbow,seat}.png` 与 `dist/assets/ui/{note,stg,wa}/*.webp`（精确复用各皮肤纸底／木纹／朱框／圆盘），`android_hud.gd` 统一 `wind`/`rainbow` 尺寸为标准技能键、`seat` 在非 `classic` 皮肤使用图标按键，`_layout_skill_arc()` 动态排布最多 4 个已携带技能；重绘 `patchouli/outdoor.gd`、室内 `book_button`/`cycle_button` 及 Web `.combat-folio` 适配四皮肤并下移至 `-68`，移动端去掉 `K`/`U` 键位前缀。
- **4 技能携带上限**：`flight_inventory.gd` 新增 `MAX_EQUIPPED_SKILLS = 4`、`SKILL_IDS`、`is_skill_unlocked()`、`equipped_skill_count()`、`enforce_skill_limit()`、`_auto_equip_if_room()`；`world.gd` `toggle_skill` 统一校验已激活魔法阵与 4/4 上限；`android_hud.gd` `_show_circle()` 与 `dist/flight-panel-v34.0.js` 显示 `已携带 X/4` 并禁用第 5 个装备按钮；`_craft()` 与 `meiling_story.gd` 在满格时提示前往传送点更换。
- **Android 高画质闪退深度修复**：`day_lighting.gd` 在 `OS.has_feature("android")` 下永久固定 `SHADOW_QUALITY_HARD`、不再运行时调用 `directional_shadow_atlas_set_size()`、`genso_visual_quality` 封顶 `[0.82, 0.50, 0.0]` 并在 `advance()` 二次禁止 `rim`；`world.gd` 新增 `android_safe_scale()`（精致 `900×1920/0.85`、均衡 `800×1680/0.75`、流畅 `680×1280/0.65`）并通过 `call_deferred("_apply_deferred_render_scale")` 延迟执行 `scaling_3d_scale` 写入。
- **Web 与 Android 版本**：`web_chunks.py` `BUILD = "v34.0"`、`dist/app-v34.0.js`、`dist/flight-panel-v34.0.js`、`dist/sw.js` `gensokyo-summer-v34.0`；`godot/project.godot` `0.34.0`、`export_presets.cfg` Android Parallel `340` / `"0.34.0"`。新增 `tests/v34_fixes.gd`。参考 [发行日志](docs/release-v0.34.0.md)。

## v0.33.0 · 绯红流光：馆内精修、画质修复与自由缩放视角（Godot 4.6.3 Compatibility）

- **红魔馆内魔理莎深度一致性**：`scarlet_visit.gd` 修正 `DirectionalLight3D` 为向下斜暖光（`-48°, -28°, 0°`、`#fff0dc`、`1.05`）；新增 `genso_indoor` 全局着色器参数（`project.godot`、`hemisphere.gdshaderinc`）屏蔽室外湖岸水反光并在离馆／`_exit_tree()` 归零；对齐 ACES（`tonemap_exposure = 0.96`、`tonemap_white = 4.2`、`saturation = 1.04`、`contrast = 1.045`）与环境光（门厅 `0.44`、副房 `0.46`）；`set_mounted()` 与 `_step_summon()` 抬升 `rider` 与 `broom_pivot`（`SUMMON_RISE = 0.78`），飞行姿势改为 `flown * 1.25`，新增脚底 `_shadow_disc` 接触阴影。
- **符卡动画精简**：`marisa_combat.gd` 移除 `"ice"` 与 `"moon"` 的 `spellCutin`；`galgame_dialogue.gd` 缩短至 `0.12s / 0.74s / 0.16s` 并防重叠、缩小与半透明化；新增 `dist/galgame-v33.0.js`、`dist/galgame-v33.0.css`（`1100ms` 超时 / `1.05s` 动画）。
- **Android / 移动端高画质闪退修复**：`day_lighting.gd` 在 `portable || OS.has_feature("android")` 时禁用 `frame.visible`、`edge_filter`、`atmosphere.glow_enabled` 与 `rim.visible`，并对阴影图集／质量变更去重；`scarlet_visit.gd` 在移动端／Android 禁用 `environment.glow_enabled` 并保护 `SubViewport`（封顶 2560，防重设）；`world.gd` 手动切换画质时清除 `android_recovery` 并排除 Android 的 `MSAA_2X`。
- **原神风格自由镜头与双指缩放**：`broom_flight.gd` 与 `scarlet_visit.gd` 扩展距离 `1.45–8.5 m`，支持平滑阻尼缩放／旋转／滞后、探索居中／战斗肩后、动态 FOV（`64° → 68.5° → 69.5° → +6.5°`）与近距离自动隐藏头部；`android_hud.gd` 与 `dist/flight-controls.js` 新增双指捏合 `camera_zoom`；桌面 `world.gd`、`scarlet_visit.gd`、`dist/app-v33.0.js` 支持滚轮缩放。
- **Web 与 Android 版本**：`web_chunks.py` `BUILD = "v33.0"`、`dist/app-v33.0.js`、`dist/sw.js` `gensokyo-summer-v33.0`；`godot/project.godot` 0.33.0、`export_presets.cfg` Android Parallel `330` / `"0.33.0"`。回归新增 `tests/v33_fixes.gd`。参考 [发行日志](docs/release-v0.33.0.md)。

## v0.32.0 · 绯红飞翔：红美铃回归、馆内飞行与华丽弹幕升级（Godot 4.6.3 Compatibility）

- **红美铃模型 Web PCK 合入**：红美铃 `meiling.glb`／`.import`／`.scn` 因 `.gitignore` 与第三方模型许可不进入 `main` 源码分支；导出 Web 包 `summer-v32.0.pck` 时从 `summer-v30.0.pck` 精确合入 `.godot/imported/meiling.glb-a461bd44a8ed2ef11a487a9d1fa7dccd.scn` 与 `boss/meiling/meiling.glb.import`（GDPC v3、MD5 校验并通过 Godot `--main-pack` 实测）。
- **馆内魔理莎与室外一致 + 全区域扫帚飞行**（`scripts/interior/scarlet_visit.gd`、`scripts/patchouli/encounter.gd`、`scripts/world.gd`、`scripts/mobile/android_hud.gd`、`dist/index.html`、`dist/app-v32.0.js`）：复用 `marisa_broom.glb`、`BroomGoldTrail`、ACES + `paint_curve.tres` + HDR Glow、FOV 69°、肩后 4.35 m 及完整步态／跳跃／飞行速度曲线；打通 `mount`、`jump`、`rise`、`boost`、`run`、`seat`／`side_seat`、`speed`、`camera`、`camera_distance`／`distance` 室内转发；帕秋莉战使用 `visit.core_position()` 同步飞行／步行受击核心。
- **帕秋莉六阶段 3D 弹幕与双重魔法阵**（`scripts/patchouli/{orb_pool.gd,voile_ink.gdshader,elemental.gd}`）：敌弹池 1600、室内玩家池 320、法阵几何上限 520；强化晶体高光／棱镜边缘／拖尾光带，加密六阶段立体弹幕并新增反向旋转内环、六芒星、卫星连线及地面符文阵。
- **全套玩家攻击特效升级**（零单弹动态灯）：`combat_pool.gd`、`rainbow_rush.gdshader`、`pool_sprite.gdshaderinc`、`spell_visuals.gd`（11 冲击波环、56 聚气星尘、激光八卦阵）、`spell_core.gdshader`、`spell_column.gdshader`（三股彩虹螺旋 + 电弧细丝）、`rainbow_rush.gd`、`maple_gale.gd`（容量 48、双层月牙残影、双风涡环、22 枫叶）、`maple_gale.gdshader`、`ice_field.gd`、`boss/ice.gdshader`、`patchouli/folio.gd`（池 128，原波次／弹道／伤害不变）。
- **Web 与 Android 版本**：`web_chunks.py` `BUILD = "v32.0"`、`dist/app-v32.0.js`、`dist/sw.js` `gensokyo-summer-v32.0`；`godot/project.godot` 0.32.0、`export_presets.cfg` Android 并行版 320 / 0.32.0（用户提供的 `.pem` 仅为公钥证书，不含私钥，未生成不匹配签名的 APK）。参考 [发行日志](docs/release-v0.32.0.md)。

## v0.31.0 · 灵动幻想乡（Aster Motion 动作与表演层，Godot 4.6.3 Compatibility）

- 集成 [`29551noname-code/godot-aster-motion`](https://github.com/29551noname-code/godot-aster-motion) 核心纯 GDScript 模块至 `godot/addons/aster_motion/`（MIT 许可，保留原 `LICENSE`，零 Vulkan / Forward+ 依赖，兼容 WebGL 2 与 Android GLES 3.0）。包含 `breath_cycle.gd`、`rest_performance.gd`、`expressive_gaze.gd`、`foot_support.gd`、`pose_transition.gd`、`motion_digits.gd`、`skeleton_contract.gd`、`motion_retarget.gd` 及完整的 `motion_score.gd` / `motion_text.gd` / `motion_player.gd` / `motion_queue.gd` 语义动作管线。
- 新增统一适配桥接 `godot/scripts/player/aster_actor.gd`（`AsterActor`）：提供呼吸节律与运动疲劳恢复、39.4 秒待机表演、视线微动与眼球骨驱动、五指放松级联（`MotionDigits.relax()`）以及 54 骨骼语义合同绑定（`CIRNO_CONTRACT` 可直接通过 `SkeletonContract` + `MotionRetarget` 捕获/回放无损姿势，供后续新角色复用）。
- 魔理莎升级（`scripts/player/marisa_rider.gd`、`scripts/player/marisa_face.gd`）：接入 `BreathCycle`（跑/飞/施法动态呼吸引发与颈肩反向补偿）、`RestPerformance` 静止待机重心与微仰望、`FootSupport` 双足承重与落地缓冲、`MotionDigits.LOOSE` 地面自然指节递进弯曲、`PoseTransition.smootherstep` 五次平滑切换，以及 `ExpressiveGaze` 视线微动与待机眼动同步（保留原 5 秒眨眼周期和 `ground_gaits.gd` 贴地约束）。
- Boss / NPC 统一动作层升级（`scripts/boss/aya_pose.gd`、`cirno_pose.gd`、`rumia_pose.gd`、`meiling_pose.gd`）：射命丸文与琪露诺绑定双侧五指 `MotionDigits` 与实体眼球骨追踪；露米娅湖边待机、红美铃门番待机/打盹接入 `BreathCycle` + `RestPerformance`。
- Web 入口升至 `dist/app-v31.0.js`、`web_chunks.py` `BUILD = "v31.0"`（继续复用 `v26.0` Godot 4.6.3 Web 引擎），Android 并行包预设版本码升至 **310**（仍需原并行发行证书签名）。
- 回归入口：`tests/aster_motion_integration.gd`（叠加 `ground_gaits.gd`、`flight_smoke.gd`、`scarlet_third_person.gd`、`cirno_motion.gd`、`rumia_schedule.gd`、`aya_battle.gd`、`meiling_battle.gd`、`character_schedule.gd`）。参考 [发行日志](docs/release-v0.31.0.md)。

## v0.30.0 · 幻想乡的一天（原计划 0.26.5）

- 以 v0.29.0 共享游戏日为准：每 600 秒推进 `world_day`，缺省为 0，三个存档独立。角色表位于 `scripts/boss/character_schedule.gd`。露米娅、琪露诺在偶数游戏日于日间出现，午夜只有露米娅在魔法森林；文只在日间 (60–360 秒) 的妖怪之山。美铃在午夜 (450–600 秒) 离岗，帕秋莉全天在图书馆。露米娅首战仍要求日间见面。
- 作息仅管闲置角色，分离在场、离开、离线、返回与休养；保留原首胜旗标、掉落、剧情触发与再战，不强制结束战斗。暂停、对话、其他 Boss 再战期间不推进换班。进馆期间室外位置冻结，出馆按共享时间继续；室外运行时没有图书馆角色实例。
- `scripts/combat/skill_power.gd` 统一 P 点判定：常规攻击技能（含华彩乱战与全部 15 本藏书）统一为 10 P；华彩乱战冷却 4.5 秒，极限火花单独保留 100 P，星光治愈仍为 50 P，满生命不扣 P；200 P 满灵五星弹，低于 200 为三星；成功擦弹固定额外 +1 P，不受增益倍乘。普通星弹采用实际立体网格 + 对象池／MultiMesh，共享材质无单发光源。图书馆战斗使用同一扣除与星弹数规则。
- 红魔馆内第三人称：`scripts/interior/scarlet_visit.gd` 在独立物理世界只实例化一次室外同源 `rider/marisa_rider.tscn`，沿用原始骨架、材质、步态和表情；主楼、图书馆、礼厅切换复用，不新建背包或战斗数据。摄像机采用肩后球扫，近墙升高；图书馆对话特写临时隐藏角色，战斗软锁带动整个镜头，判定仍取行走节点脚底上方 0.91 m。进馆门扇补齐实体厚度。验证见 `tests/scarlet_third_person.gd`。
- 馆内复用室外 HUD、地图样式及原触控键，室内雷达用本地坐标，不污染室外存档；图书馆漫画、交互、借阅与再战仍独立。Godot `scripts/interior/scarlet_hud.gd` 复用战斗状态接口并提供 `indoorHud`，旧屏幕保留回退；Web 本版地图脚本为 `dist/minimap-v30.0.js`。
- 场景画质：保留原部件、地理、碰撞和美术模型。神社新增分批的杉林、岩石、低植被、预烘针叶遮罩及无额外灯源的夜灯光晕；红魔馆外立面强化砖缝、石材磨损与地面接触，深度偏移修正限于两处建筑周边。馆内用独立烘焙材质强化窗影、石材、织物、暖灯与远近书脊，战斗地面降低对比。移动端仍以短边 1080p 为目标，并保留 3D 自适应降档；没有物理手机测试数据。详见 [馆内材质](docs/scarlet-finishes.md)。
- Web 入口为 `dist/app-v30.0.js`、`combat-v30.0.js`、`flight-panel-v30.0.js`。沿用 v26.0 引擎，旧版本 JS 及打包分片不改。Android 并行包版本码 300，包名、存档和所需签名沿用。
- 回归入口：`tests/character_schedule.gd`、`tests/skill_power.gd`、`tests/patchouli_world.gd`、`tests/skill_power_mobile.py`。参考 [发行日志](docs/release-v0.30.0.md)。

## v0.29.0 · 雾里的藏书（原计划 0.26-2）

- 以公开 v0.28.0 为基线，恢复已精修的红魔馆门厅、客房和神社外景新版材质。红美铃为调查异变第四章，正门外新增魔法阵；已击败红美铃的老存档可直接进主楼。白天锁蕾米莉亚寝室，夜间开放；芙兰朵露的寝室不开放。
- `godot/scripts/interior/scarlet_visit.gd`：门厅、独立图书馆、独立宴会礼厅有物理碰撞与独立的渲染世界。入馆停外景；出馆停内景。进入副房则卸下门厅实例；关掉外景实时湖面和模拟，只共享 600 秒游戏日。存档加 `world_day`、`scarlet_room`、`patchouli_study`，不改原键或三档数据，馆内加载到保存房间的入口。室内跟随 v0.28.0 的物理分辨率与缩放；有效弹幕计入降档/回升预算，室内没有单颗弹幕实时光源。
- 地下铁门迷雾可选择进入或折返。真 3D 大图书馆是 69.4m 直径的圆形书墙与环廊，首层约 3,783 m²，是旧 28×27m 主层的约 5 倍。两段弧形楼梯可步行上楼，六辐圆天窗下是半径 14 米的净空战区；宴会礼厅 46×94m，巨钟同步馆外时间；右墙为项目作者提供的蕾米莉亚肖像。原作资料和布局改编边界在 `docs/scarlet-interior-sources.md`，不声称官方蓝图等比复制。此版未做十六夜咲夜 Boss。
- `godot/scripts/patchouli/`：点击逐格显现的开场四格、静步接近／连续跑步超 2 秒／攻击三类察觉路径、六阶段三维弹幕、首胜对话、中立闲聊与三档再战、15 本藏书。每日闲聊最多 +30，60／120 信任升级，每级开放五本。选中的书可在馆内战斗和户外用 K（U 换书）或点按释放。原有技能 P 点规则和普通攻击弹数此版不改。四格漫画使用项目作者提供的四图逐格显现。素材格式见 `docs/release-v0.29.0.md`。
- Web 新壳 `dist/app-v29.0.js`，共享输入桥和 v0.28 画质设置。复用 v26.0 Godot 4.6.3 Web 引擎及完整签名分片校验；并行包预设版本码 290、包名不变。根视口的首帧加载遮罩和室内渲染分开持有关闭权：冷启从室内存档恢复时只绘制室内，出门后恢复户外。
- 回归：`godot/tests/scarlet_{polish_world,annexes,encounter_route}.gd`、`tests/patchouli{,_world}.gd`、`tests/visual_{budget,native}.gd`。Godot 4.6.3 Compatibility。非真机帧率保证。

## v0.28.0 · 远山与琉璃（原计划 0.25.1）

- 基于公开 v0.27.0，未并入私测室内场景、任务、弹幕密度、角色或存档变更。Android Parallel versionCode 280，包名与签名沿用并行版；标准包不变。
- `scripts/env/visual_budget.gd`：移动设备自动／精致默认以真实短边 1080、长边封顶 2560（不超过物理尺寸）为目标，均衡 900/2000、流畅 720/1280；超宽设备可能先触及长边限制。持续慢帧逐档降低；密集期不升档；有余量再回升，刚恢复就超载则延长下次等待。画质仅为上限，不是帧率保证。Web 入口 `dist/app-v28.0.js` 避免旧自动 720p 画布与 3D 缩放叠加，手选画布和恢复模式保留。原生 960×540 是触控布局单位，不是物理 3D 分辨率。
- `scripts/env/day_lighting.gd` 移动端保持 1024 单级方向阴影、无第三盏补光灯、30 Hz 环境参数更新，不增加屏幕拷贝；精致档仍保留辉光。室内等附加视口应跟随主视口实际尺寸和 `scaling_3d_scale`，不要再乘折扣。
- `scarlet_exterior.gd` 与 `scarlet_surfaces.gdshader` 仅为既有近景六种材质覆盖，复用贴图与法线，玻璃随昼夜变色，远景保持原 LOD。神社木漆、石阶和瓦片，森林树冠、山地、湖岸增强；移动端只细化最靠近镜头的地形网格。碰撞、世界坐标与 3D 弹体、角色风格不变。
- 独立临时存档运行 `tests/visual_budget.gd`、`tests/visual_native.gd -- --native-ui`；`node tests/visual_canvas.cjs` 校验手机画布。固定机位对照见 `tests/visual_capture.gd`，设独立 XDG_DATA_HOME 与 TEST_OUT 目录，Godot 4.6.3 使用 `--resolution 1920x1080 --fixed-fps 60 --script <绝对路径> -- --native-ui`。冻结世界只比较画面和含回读的开销，不得作为手机帧率。
- Web 复用 v26.0 引擎，清单和包切换至 v28.0。转换美铃模型仍仅在获准游戏包内注入，不能随源码分发。

## v0.27.0 · 红魔馆门番红美铃

- 入口在雾之湖畔红魔馆正门外的砖柱旁。只有手动交互才进入闭目打盹、惊醒与拒绝借书对白；「稍后再来」原地退回，只有「硬闯」走后续台词并启用结界。首胜后从原门口进行闲聊或选择三档再战，奖励只解锁一次。未开放室内或更改已发布 v0.26.1。
- 原作基准是 ZUN《东方红魔乡》第三面红美铃：华符「芳华绚烂」、彩符「极彩台风」（日文「極彩颱風」）、彩符「彩光乱舞」均是第三面原作符卡。此处六段顺序、剧情、三维弹道和武术动作是本同人游戏改编，不是原作事件或弹道复刻。
- `scripts/boss/meiling_{story,battle,barrage,pose}.gd`：分支、状态与战区；六段锁血、交错七色轨道与公平预警；有上限的七色敌弹池、连续命中／擦弹及少量合并结界几何；模型使用入睡／惊醒与分段发劲骨骼动作。WebGL Compatibility。敌方光球、瓣弹、光针、气波与玩家星弹／光球均使用封闭立体网格，按运动轴和实例种类整形，不做镜头朝向贴片。实例色驱动受控发光，不使用单弹灯光；预警轨迹与八卦特效可使用独立批次。沿用全局视效档位，不更改其他场景灯光。
- `scripts/world.gd`、`scripts/boss/cirno_encounter.gd` 的共享 HUD、`scripts/ui/boss_visit.gd`：首次交互、分支和中立再战。共用 3 HP、200 P、符卡 100 P 与既有擦弹、受击保护和阵亡复活；胜利不自动回复生命。
- `scripts/combat/rainbow_rush.gd`、`marisa_combat.gd`、`player/flight_inventory.gd`：首胜后解锁「华彩乱战」，在魔法阵整备开关；N 键／星芒按钮，0 P、4.5 秒冷却、0.9 秒散射。原存档键不变，附加 `rainbow_unlocked`、`equipped_skills.rainbow` 及门番剧情旗标；不消费极限火花的 P 或冷却。Web 渲染和移动端 UI 接口见相应 `dist/` 与 `scripts/mobile/` 文件。
- 美铃模型来自用户提供的アールビット PMX，ZUN／上海アリス幻樂団原角色；立绘为用户提供。根据用户确认来自作者原包的 ReadMe，仅在非商业游戏包内分发转换模型并注明出处；不在源码仓库单独发布 PMX、贴图原件或转换模型。立绘由项目作者制作并授权随游戏公开。
- Godot 4.6.3：`tests/meiling_journey.gd`、`tests/meiling_battle.gd`、`tests/rainbow_rush.gd`、`tests/meiling_volumes.gd`。浏览器取图用私有测试构建中的定位工具，不进入可玩的预览包。软件 WebGL 渲染不代表手机真机帧率。

版本 **v0.25.0** · Boss 再战（基于 v0.23.0，Godot 4.6.3 Compatibility）。

- 首次战斗仍沿用原剧情。已击败的琪露诺、露米娅与射命丸文在休养结束后中立巡游。接近交谈可选择再战、闲聊或离开；未选择再战不主动开战。
- Web 和 Android 共用 Godot 再战选择界面。普通、困难、最高共三档；血量分别为 1×、2×、3×，普通弹幕为 1×、约 1.5×、2×。最高档特殊攻击为 2×，施放间隔为原来的 75%。
- 保留 v0.23 的三档存档、首胜道具和天狗相机。Web 新增独立 v25.0 启动清单及缓存，保留既有存档键和旧版本资源。Android versionCode 250，标准包和并行包的包名保持不变。

版本 **v0.23.0** · 外观优化与天狗相机（基于 v0.22.6，Godot 4.6.3 Compatibility）。

- Web 与 Android 使用同一套 Godot 动态森林晨曦主菜单，提供开始游戏、存档、设置、退出游戏。浏览器壳只保留真实加载进度与恢复选项，不再显示旧入口；浏览器不允许自动关闭时提示手动关闭标签页。
- 三个存档位独立保存，设置可另存，覆盖需确认。旧单档作为第一档读取，旧数据不删除；神乐成绩仍独立。Web 缓存升级为 23.0，Android versionCode 为 230，并行包 ID 保持不变。
- 击败射命丸文后追加「天狗的相机」掉落，保留原来的天狗疾风羽。相机可拍风景及自拍，自拍提供微笑、wink、哭笑，胸前与左上方两套剪刀手动作。已击败文的旧档可补领相机一次。
- 移除草地燃烧和极限火花破坏地形，保留极限火花战斗与风场效果。新界面字型沿用 Noto Sans CJK 的 SIL OFL 1.1 授权。
- Android 下载只发布与 v0.22.6 并行版相同签名的成品。不要用调试签名或其他证书替代；保持旧应用安装以保留原有存档。

## 之前的版本

版本 **v0.22.6** · 云上横坐与林间风火（基于 v0.22.5，Godot 4.6.3 Compatibility）。后续迭代同步维护本文件。

## v0.22.6 · 世界交互与光影
- `scripts/env/atlas_water.gd`、`lake_reflection.gd` 和 `shaders/water*.gdshader*`、`mobile_water.gdshader` 统一使用世界 XZ 采样双层法线及焦散。高档原生镜像在相机更新后逐帧同步，Web、移动端和降档时使用天空与山脊反射。屏幕纹理仅参与水底深度与折射。`field_warmup.gd` 用一次 32×32 离屏绘制预热水、草、火。
- `cloud_banks.gd` 与同名 Shader 用 4 种分层立体云团替换平面云。世界时间每 600 秒跨日重抽，低于 0.12 时平滑转晴。原有星空和日月色温保留。
- `flight_grass.gd` 按 14 m 分块加载，读取 `landscape.gd` 道路双掩码和模型膝高。森林每组短草、长草、花簇各 2、2、1。`meadow_state.gd` 用米级稀疏单元和 256² 滑动纹理记录热量、灰烬、裸土、冲击。离开视野及重建地块保留，退出游戏不存档。连续灼烧 5 秒引燃，2.5 秒后只蔓延一圈，各燃烧 10 秒。极限火花立即清除，满一日恢复，最后 48 秒渐显。
- `marisa_combat.gd`、`maple_gale.gd` 传递弹道和持续时间。`spark_wind_strength`、`spark_wind_dir` 驱动树冠与落叶，角色使用同一力度。火星、扬尘、落叶共用一个 MultiMesh。
- `broom_flight.gd`、`marisa_rider.gd` 通过 C 或触控「横坐」切换，0.58 秒平滑过渡，速度封顶同档 40%（最高按巡航计算），禁迅飞，激光和符卡自动跨坐。Web 入口 `app-v22.6.js`、`flight-panel-v22.6.js`，缓存与分片清单 v22.6。安卓导出版本码 226，发布 v0.22.6 Android Parallel，沿用 v0.21.5 并行版签名，和 v0.22.5 正式版独立存档。
- 自检用 `godot --path godot --rendering-driver opengl3_es --audio-driver Dummy --script ../tests/field_rules.gd`。16 项通过，包含 2,715 簇路面排除和配比、跨日、燃烧及限速。另已核对 GLES 场景、相机变焦、触控切换和 Chromium WebGL 2 加载。网页导出共 20 个分片，未测手机真机帧率。

## v0.22.5 · 自然走跑步态重制与无限分类行囊
- **魔理莎地面漫步 / 疾跑步态重制（`godot/rider/gaits/walk.tres`、`run.tres`、`godot/scripts/player/marisa_rider.gd`）**：
  - 修正原步态的同手同脚与僵直垂臂问题，改为柔和自然的异侧手脚协调摆动（漫步时手臂微曲轻摆并配合 8 字形骨盆重心与上身反向扭转，疾跑时保持轻盈前倾、小臂收至胸腹高度弧线内摆与干脆后踢腿步幅），同步微调内收步幅轨道与裙摆/手腕过渡，彻底消除切换卡顿（`tests/ground_gaits.gd` 零报错全项通过）。
- **无限背包与三分类 UI 重构（`godot/scripts/player/flight_inventory.gd`、`dist/flight-panel-v21.5.js`、`dist/style-v6.css`、`dist/transitions-v19.css`、`godot/scripts/mobile/android_hud.gd`）**：
  - 移除 `CAPACITY := 24` 容量限制，改为无限收纳（单品叠加上限提升至 `999999`，Boss 掉落冰晶/宵暗结晶/天狗疾风羽及野外拾取不再被背包上限阻挡）。
  - 新增 `Inventory.category_of(item)` 并在双端重做背包界面：支持 **「全部」**、**「日常道具」**（采集蘑菇、森林素材与炼药原料）、**「重要线索」**（Boss 结晶、天狗疾风羽、幻想乡秘核）、**「消耗道具」**（料理、秘药与攻击魔药）页签切换，附带角标数量统计与卡片交错淡入/悬停反馈过渡动效。
  - 验证：完整运行 `ground_gaits.gd`、`world_chests.gd`、`aya_battle.gd`、`cirno_battle.gd`、`dense_barrage.gd`、`rhythm_duel.gd`、`rhythm_mode.gd`、`check_mesh.gd` 与 ANGLE 3D / 双端 UI 截图查验，并同步导出网页端与正式签名安卓 APK（`TouhouTravel-v0.22.5.apk`）。

## v0.22.4 · 大世界宝箱、解谜、宝箱怪与原创攻击魔药
- **三区 165 处宝箱生态（`godot/scripts/env/world_chests.gd`、`chest_models.gd`）**：
  - 在**魔法森林、雾之湖、妖怪之山**按分层网格均布 **150 个真实宝箱**（每区均含 **30 末吉 + 15 中吉 + 5 大吉 = 50 个**）与 **15 只宝箱怪（每区 5 只）**，雾之湖严格落于干燥岸地/岛屿，妖怪之山避开陡峭悬崖与魔法阵安全区。
  - **差异化外观与视觉粒子**：末吉为经典银边棕皮并沾有泥沙；中吉提高银甲占比并有少量金色微粒环绕；大吉显著大一圈（`1.34×`）、金边银皮皇冠饰件、大量金色菱形粒子环绕，并由 **红色魔法阵封印 + 3~4 只守护妖精（`WildBatch` 合批）** 看守，全灭守护妖精后方可破封开启。
  - **塞尔达式东方小解谜（每区 7 个中吉宝箱，共 21 处）**：包含击破环绕「封印阴阳靶」、点亮三盏「神社石灯笼」、24 秒穿过三道「金星穿越环」、追捕「调皮光灵」等世界观机关。
- **魔理莎专属动作、宝箱怪挣脱与彩蛋（`marisa_rider.gd`、`aya_story.gd`）**：
  - `pose_chest_open` 实现魔理莎蹲下并用双手从下至上掀起宝箱盖的自然 IK 动画（无穿模）；`pose_mimic_struggle` 在触发假宝箱时显现利齿深渊一口咬住上半身，魔理莎双腿疯狂扑腾并配合键盘/触屏连按挣脱，脱困后触发台词「这是谁的恶作剧……居然是个假宝箱。」，且与射命丸文对话时动态插入文文回应「好像是三只调皮活泼的小妖精做的。」
- **原创宝藏材料与 4 种可投掷攻击魔药（`flight_inventory.gd`、`marisa_combat.gd`、`flight-panel-v21.5.js`、`android_hud.gd`）**：
  - 保留 `20 = 天狗疾风羽` 与 `WIND_RECIPE = 21` 兼容 v0.21.5，在其后追加宝藏原材（`21..26`）：星屑矿砂、红魔胡椒粉、霜华冰魄、天狗雷羽屑、蓬莱玉露珠（可食用 +1 HP & +50 P）、幻想星辉核。
  - 炼药台新增 **4 种攻击魔药（`27..30`，快捷键 `Z` 快捷投掷或背包点击投掷）**：爆裂星火药（`10.5m` 65 伤爆炸）、极寒冰爆瓶（`11.5m` 55 伤 + 清散 `12m` 弹幕 + 震慑 4s）、疾雷连锁瓶（最多 4 连跳劈 75 伤 +15 P）、八卦星陨瓶（三连波合计 180 伤轰炸 + 清场弹幕 +30 P）。
  - 验证：`tests/world_chests.gd`、`tests/aya_battle.gd`、`tests/dense_barrage.gd`、`tests/rhythm_duel.gd`、`tests/rhythm_mode.gd` 及 `godot --check-only` / `node --check` 全项通过，并完成四组 ANGLE 3D 截图直观验收。

版本 **v0.21.5** · 射命丸文与风符「疾风红叶刃」（Web / Android）

## 射命丸文 · 步骤四
- `godot/scripts/boss/aya_battle.gd` 记录第六段胜利，`godot/scripts/combat/maple_gale.gd` 等战后对白结束再显示「天狗疾风羽」，16 m 内吸附。满包或读档保留 `feather_drops` 和 `feather_pos`。旧档有 `aya_defeated` 且无 `aya_rewarded` 时只补发一次。
- `godot/scripts/player/flight_inventory.gd` 定义物品 20、配方 21。炼制前保护最后一根羽毛。`godot/scripts/world.gd` 在已激活魔法阵校验 `_craft(21)`，消耗一根，写入 `wind_unlocked` 并自动装备。整备走 `toggle_skill` + `wind`，持久化到 `equipped_skills.wind`。
- `marisa_combat.gd` 接入 X 键与触屏风符，零 P、冷却 4 s。风刃从八卦炉飞出，82 m/s，射程 144 m，单目标伤害 56。扫掠检测分八段，单次施法对每个目标只结算一次。与 `godot/shaders/boss/maple_gale.gdshader` 共用 32 槽 MultiMesh，低画质减半飘叶。
- 网页入口 `dist/app-v21.5.js`，清单 `world/boot-v21.5.json` 和 `assets/resources-v21.5.json`，缓存 `gensokyo-summer-v21.5-gale`。原生触屏入口 `godot/scripts/mobile/android_hud.gd`。Android Parallel 版本号 216，签名与 v0.21.3 并行版相同。
- Godot 4.6.3 GLES3 下运行 `godot --path godot --audio-driver Dummy --script ../tests/aya_battle.gd`，41 项通过，模拟峰值 210 弹。见[游戏截图](docs/aya-step4/)。未做手机真机帧率测试。

## 射命丸文 · 步骤三
- `godot/scripts/boss/aya_story.gd` 沿用步骤二模型和战前战后对白。骑扫帚飞到北岭魔法阵东 48 m、南 36 m，中心 XZ (-5322, -4924)，离地 14 m。触发范围水平 28 m、垂直 ±26 m，离开 45 m 后可重新触发。
- `aya_battle.gd` 在 `aya_intro` 结束时启用 40 m 半径天狗风壁。每段 280 HP，换段清弹，偶数段调用 `spellCutin("aya", …)`。疾风试探 → 红叶扇风（四柱）→ 鸦群掠风（预警 1.05 s）→ 风神木叶隐身术（现身前 0.6 s 示警）→ 独家取材连拍（1 s 后按取景框局部坐标判定）→ 幻想风靡（5 次固定轨迹冲刺，每次预警 1.10 s，冲刺 0.42 s，滞留 0.70 s 后分裂）。
- `aya_wind.gd` 与 `godot/shaders/boss/aya_wind.gdshader` 共用两批 MultiMesh，敌弹上限桌面 512、移动及低画质 320。用相对运动线段检测腰部命中，风刃按弧段检测。复用原有 3 HP、200 P、擦弹增益、护盾及魔法阵复活。胜利写入 `aya_defeated`，开始休息并进入 `aya_outro`。

## 射命丸文 · 步骤二（3D 三渲二模型、乌鸦生态与阻尼弹簧过渡动画）
- **3D 模型转换与三渲二着色**（`godot/boss/aya/aya.glb`、`godot/scripts/boss/aya_pose.gd`）：
  - 使用 Blender 4.3.2 将 `射命丸文.blend`（Myoldswan）转换导出为轻量 `aya.glb`（4.94 MB，保留 163 根骨骼、表情形态键与全部贴图，关闭冗余实体化外扩描边并将贴图压缩至 `<=1024px` 兼顾 WebGL/低端机），在 Godot 中应用 `DIFFUSE_TOON`/`SPECULAR_TOON` + 暖色边缘光（Rim）三渲二材质，并挂载复古照相机与双翼黑鸦羽翼。
- **GPU 乌鸦生态与枫叶视觉**：
  - `godot/shaders/boss/aya_crows.gdshader` 配合单个 `MultiMeshInstance3D` 绘制 3 只环绕盘旋的黑色乌鸦剪影（纯顶点扇翅动画，零 CPU 网格重建），叠加身后红青双层旋风魔法阵与轻量化飘落枫叶粒子。
- **阻尼弹簧自然动画与三段式战斗过渡**：
  - `aya_pose.gd` 实现速度/加速度驱动的阻尼弹簧姿态混合（平飞前倾、横移 `±22°` 侧倾与急停回弹、头发/帽穗/领巾/裙摆风压延迟飘动），以及「引扇蓄力 -> 挥扇斩风 -> 收势缓冲」三段挥扇、「悬停收翼 -> 展翼扩散风环」符卡架势与相机闪光动作；同步接入 `aya_story.gd` 与 [THIRD_PARTY.md](THIRD_PARTY.md)。

## 射命丸文 · 步骤一（2D 剧情立绘、符卡全身立绘与妖怪之山 Galgame 对话接入）
- **一致表情半身立绘与符卡全身 Cut-in**：
  - `godot/ui/portraits/aya/` 与 `dist/assets/portraits/aya/` 同步新增射命丸文 7 种一致性透明 PNG 抠图立绘（`normal`/`talk`/`smile`/`sad`/`blush`/`angry`/`speechless`，`768×1024`）及 1 张认真全身符卡 Cut-in（`serious_full.jpg`，展露黑鸦翼、挥动枫叶团扇、一本齿红木屐与红叶疾风）。
- **双端 Galgame 对话与快门特效**（`godot/scripts/mobile/galgame_dialogue.gd`、`dist/galgame-v20.js`、`dist/galgame-v20.css`）：
  - 新增 `aya` 角色配色（`#ff6b4a`）与透明抠图立绘模式（说话方高亮微放大，未说话方压暗变灰），并针对全身动作图适配完整显示裁切框。
  - 新增 `"fx": "shutter"` 相机快门机制：战前首句触发全屏白闪过渡并伴随双段合成机械快门“咔嚓”音效。
- **触发位置与主线任务线**（`godot/scripts/boss/aya_story.gd`、`godot/scripts/player/quest_system.gd`、`godot/scripts/world.gd`）：
  - 在妖怪之山北面魔法阵外侧 60 米入口空域（`(-5322, -4924)` 附近高空，不覆盖魔法阵安全区）设置轻量风环浮标与雷达标记，靠近即可平滑切入战前 Galgame 剧情（战前 7 句、战后 5 句原文台词均已接入）。
  - 任务志新增主线第三章「**主线 · 调查异变 · 其三：射命丸文**」（小地图金星与 3D 金色任务光柱同步指引），并在击败露米娅后自动切换追踪。

## v0.21.3 · 神乐之夜（PR #1）

博丽神社参道右侧的太鼓是唯一入口。位置为 `Shrine.DRUM`，以眼睛为中心判定 4 米，E 或触屏经 interact，Y 与 rhythm 指令也受同一距离限制。网页通过 `Genso.rhythmMode` 隐藏探索 HUD，Android 通过同名接口切换。对话、首领战、巡游及过场中禁入。退出恢复探索相机与音乐。最高分存入独立的 `user://kagura.cfg`。

- `godot/scripts/rhythm/chart.gd` 为三段本地 Ogg 编排谱面。每小节预留移动开口，局部随机种子只影响弹幕。更换音频后需核对曲长、BPM 和旋律落点。
- `mode.gd` 以播放位置加上次混音后经过的时间，再减输出延迟。独立的非循环播放副本不会改变探索曲的循环属性。`duel.gd` 对越过玩家平面的每一波弹幕插值判定，结算需同时满足破阵和生存。
- `stage.gd` 用第 19 渲染层与独立相机。守铃巫女与星燕由 `paper.gd` 生成。敌弹、星屑和反击共用 1024 个 MultiMesh 实例。界面与触控共用 `hud.gd` 的缩放坐标。

合并后用 Godot 4.6.3 通过 48 轮谱面、神社入口、退出恢复与原生触控 HUD 模拟检查。Web 使用 app-v21.3.js、boot-v21.3.json 和独立缓存。安卓并行包 versionCode 215，沿用启动恢复和 GLES 兼容处理。未进行真机测试。

从仓库根目录执行以下回归。最后一条会实时播放一轮《冰湖追逐》，用模拟输入检查整曲判定。

```sh
godot --headless --path godot --import
godot --headless --path godot --script ../tests/rhythm_duel.gd
godot --headless --path godot --script ../tests/rhythm_mode.gd
godot --headless --path godot --script ../tests/rhythm_mode.gd -- --full-song
```

Godot 4.7.2 下上述检查通过。三首曲目、四档难度各跑四个种子，30 FPS 模拟均可沿提示无伤通关。另用 OpenGL 兼容模式检查画面，在桌面 `--native-ui` 模拟双指操作。Web 与 Android Native 的 PCK 资源打包通过。原作者未在浏览器或 Android 真机验收。与未改动的 `27a4735` 对照，`combat_smoke`、`cirno_battle`、`ground_gaits` 仍失败，`wild_ecology` 仍在第 128 行越界后超时。

## v0.21.2.2 · Android 启动闪退与黑屏

- 并行包 versionCode 214，保留签名及存档。Android 15 x86_64 复现 GLThread SIGSEGV，Godot 4.6.3 的 `_surface_set_data` (0x3420794) 经 ArrayMesh / SurfaceTool 打包顶点颜色，分别在向日葵妖精和神社处触发。
- `android/bake_wild.gd` 预制 12 份网格，Web 不导出。`mobile/mesh_upload.gd` 给 CPU 颜色缓冲留余量，保留顶点数和材质。若升级引擎，复核 CowData 缩容规则。两组 4517 / 22992 顶点回归和 12 份预制数组比对通过。
- 导出后按 `android/README.md` 操作。旧 SwiftShader 对 uniform 块计数过高，`compact_gles.py` 在签名前收紧内嵌 GLSL 数组。新增 shader globals、instance uniform 或 2D 灯光时需重算容量。
- `android_boot.gd` 序章结束后才开启 3D，首帧后再过 12 帧清除 user://android-start-v214.pending。中途退出则下次同步读取、关闭阴影、限制视距和分辨率，保留玩家设置。桌面 GLES 首次进入与模拟中断恢复均进入 3D。

## v0.21.2.1 · 启动兼容修复

- Android 并行版沿用 v0.21.2 包名和签名，versionCode 213。指定 GLES3，`android_boot.gd` 先显示加载页，读取失败重试，场景首帧完成后撤去遮罩。A01 为场景读取失败，A02 为场景脚本初始化失败。
- `world.gd` 启动时采用第 2 档，控制 3D 像素和阴影开销，保持 HUD 原分辨率。沿用原有帧耗时调节，不修改风场、飞行或存档。
- Web 由 `web_chunks.py` 分块，`app-v21.2.1.js` 校验、重试并支持存储受限的浏览器。兼容入口为 `?safe=1`，使用低画质，绕过旧缓存。
- 验证了并行签名、16 KB 对齐、APK 内资源在桌面 Godot 原生触屏模式下的首次与再次进场、Chromium 禁用本地存储启动。尚无手机崩溃日志和 Android 真机验证。

## v0.21.2 · 夏林风场与穿叶飞行

- `leaf_boughs.gd` 在建树时生成多方向叶簇，采用 `bake_canopy_sprigs.py` 生成的四格图集。UV2.y 为叶尖权重，近远景共享裁剪阴影和透光。主林区和山地仍使用 MultiMesh。
- `woodland_wind.gdshaderinc` 是树、柳条、林下植物与花草的共用风场。`FlightAtmosphere` 维护世界坐标 `genso_wake_elbow` 和 `genso_wake_tail`（xyz 位置，w 强度），转向、刹车平滑衰减，传送清空。
- `tree_volumes.gd` 与 `combat_trace.gd` 只保留实木阻挡，手工林按树干中轴分段。测试覆盖 `woodland_wind`、`mountain_trees`、`flight_smoke`、`dense_barrage`。旧 `combat_smoke` 在基线与本版均有相同的 20 项失败，仍断言满 P=4、符卡消耗=1，现行规则是 200/100。
- Web 资源与缓存 v21.2，Android versionCode 212。本次提供并行安装包，沿用 v0.21.1 并行版签名。正式版需使用原发布密钥另行签名。

## v0.21.1 · 弹幕性能与近景材质

- 逻辑池仍为 1024 发。IceField 先做相对运动包围检测，再做近距离扫掠。渲染按主相机分流，近弹原网格、远弹简化、视野外只模拟。第 10 渲染层排除湖面重复绘制。用 godot --headless --path godot --script ../tests/dense_barrage.gd 回归。
- world.gd 在 160 发以上按持续帧耗时提前降档，稳定 4 秒再升档。低档使用烘焙山体和动态天空反射。Web 自动像素预算跟随屏幕，手动分辨率保留。
- bake_atlas_ground.py 生成每格 384px + 64px 循环边的地表细节。近景树皮、岩面用现有颜色求表面梯度，树冠用预烘焙笔触，增加近镜头渐隐、湖岸焦散和细碎反光。
- 本次发布的 Android 并行版使用 io.github.chengtaoqu97.touhoutravel.parallel，存档独立。标准导出预设仍供持有 v0.21.0 发布签名者升级原应用。
- **官方覆盖升级版同步构建完成**：已使用标准预设（`io.github.chengtaoqu97.touhoutravel`，`versionCode=211`）与正式发布签名密钥打包 16 KB 对齐 + v2/v3 验签通过的 `TouhouTravel-v0.21.1.apk`（83.58 MB）及同步 `TouhouTravel-v0.21.1-Web.zip`（56.97 MB），通过 `tests/dense_barrage.gd`、`world.gd`、`android_hud.gd` 严格校验并上传至 `v0.21.1` Release，可直接覆盖升级 `v0.21.0` 无损保留存档。

## v0.21.0 · 可扩展任务系统（调查异变）、地图下方指引、横屏滑动弹窗 & 魔法阵状态同步修复
- **修复魔法阵状态不同步 Bug**：`teleport_shrines.gd` 在 `step()` 中自动检测 `is_activated` 与视觉状态差异并同步，且 `world._configure()` 读档后立即刷新全部魔法阵 3D 光柱、水晶颜色与浮标文字，彻底杜绝「显示未激活却可用」问题。
- **横屏弹窗滑动滚动重构**：Android 端 `bag` 居中面板全面改用安全区高度限制（4%～96%）+ `ScrollContainer` + 自研单指拖滑滚动逻辑（兼容 `emulate_mouse_from_touch=false`），魔法阵 4 大功能、背包、任务志、设置横屏均可顺滑上下滑动浏览；Web 端弹窗同步加上顺滑内滚动。
- **全新可扩展任务系统（`quest_system.gd`）**：
  - 彻底删除旧的炖蘑菇火锅、炼药、拜访灵梦、跨越妖怪之山任务与旧航标环。
  - 首期主线「**调查异变**」含「**其一 · 琪露诺**」（雾之湖湖面）与「**其二 · 露米娅**」（智能两阶段动态指引：先指路白天雾之湖南岸对话，对话后自动切换指路午夜魔法森林入口），支持后续直接追加任意主线章节与支线委托（含全部 / 主线 / 支线标签页）。
  - **地图下方实时任务追踪卡 + 三位一体地点指引**：左上角小地图正下方展示当前任务名、相对方位箭头与实时距离，点击即可进入任务志查看完整剧情、步骤、触发条件与奖励并切换追踪；同步提供**小地图金色星标（`kind=5`）**与**3D 世界金色任务光柱浮标**。

## v0.20.3 · Banana 3 全套原画实装（序幕完整 7 镜 + 透明立绘 + 三角色符卡全身 Cut-in）
- **序幕漫画完整原画化**：`p5.jpg`（握紧扫把）、`p6.jpg`（骑扫把飞越魔法森林）全面替换为 Banana 3《东方三月精》原画，全 6 幕 7 镜达成 100% 统一水彩绘本漫画风格。
- **琪露诺 & 露米娅真透明 PNG 抠图立绘**：全部替换为 Banana 3 生成的透明通道 PNG 表情立绘（双端 Galgame 对话支持透明抠图直接浮于 3D 幻想乡画面之上，发言高亮 + 未发言压暗变灰）。
- **三角色符卡全身认真立绘升级**：魔理莎「恋符『极限火花』」、琪露诺冰晶雪暴、露米娅宵暗漩涡全部实装 Banana 3 全身动作原画 Cut-in。

## v0.20.2 · 修复露米娅终极阶段 1 米视角渐变黑暗（含 v0.20.1 Android 触屏修复）
- **露米娅终极阶段黑暗重构**：移除会遮挡魔理莎本体的 3D 黑球（`darkness_sphere`），改为 2D 屏幕空间径向渐变遮罩（`godot/shaders/boss/darkness_screen.gdshader`，`CanvasLayer` 层级 `2` 位于 HUD 下方、3D 世界上方）。实时将魔理莎坐标投影至屏幕中心点，并按当前镜头距离与 FOV 精确换算真实 1 米屏幕半径：离魔理莎 0～0.42 米完全清晰，0.42～1.05 米丝滑渐变为深暗，1 米外玩家视野完全漆黑。
- **包含 v0.20.1 修复**：彻底解决 Android 序幕漫画与 Boss Galgame 对话触屏点击无响应问题。

## v0.20.1 · 紧急修复 Android 序幕剧情与 Boss 对话触屏无响应
- **根因**：`android_hud.gd` 设置了 `Input.emulate_mouse_from_touch = false` 并自管 `InputEventScreenTouch`，导致独立 `CanvasLayer`（`prologue_manga.gd` 与 `galgame_dialogue.gd`）上的原生 `Button.pressed` 无法被触屏触发。
- **修复**：在 `prologue_manga.gd` 与 `galgame_dialogue.gd` 中直接实现 `InputEventScreenTouch` 触屏命中分发（覆盖「跳过」「上一格」「下一格」与点击任意处继续）并阻止事件透传至底层摇杆/按钮；同步在 `android_hud.gd` 的 `_input`/`_unhandled_input` 增加剧情覆盖层激活守卫。

## v0.20.0 · Boss Galgame 双立绘剧情、露米娅白昼前置与符卡全身 Cut-in（大更新收官里程碑）
- **Galgame 双立绘对话系统（Web + Android）**：左右双立绘自动高亮发言者、压暗变灰未发言者；魔理莎、琪露诺、露米娅各 7 种表情（`normal`/`talk`/`blush`/`angry`/`sad`/`speechless`/`smile`）+ `serious_full` 共 24 槽位标准立绘目录 `portraits/<char>/<expr>.jpg`，支持后续零代码热替换。
- **琪露诺 / 露米娅战前战后剧情**：遭遇 Boss 触发 Galgame 对话，对话结束后自动开战；击败后触发战后台词。
- **露米娅白昼前置条件**：仅当白天在雾之湖南岸与露米娅对话过（`pack.rumia_met_day` 持久化保存），夜晚露米娅才会现身魔法森林入口触发 Boss 战。
- **符卡全身 Cut-in**：魔理莎释放极限火花/冰瀑/月光，以及琪露诺、露米娅进入偶数符卡阶段时，屏幕实时滑入斜切全身认真立绘与符卡名横幅。

## v0.19.6 · 序幕漫画分镜剧情剧场（v0.20 路线图第 1 步）

- **漫画分镜式序幕剧场**（`dist/prologue-v19.js`、`dist/prologue-v19.css`、`godot/scripts/mobile/prologue_manga.gd`、`android_hud.gd`）：
  - 初次进入游戏自动弹入全屏漫画分镜序幕（画面锁定在每一步分镜上，播完无缝进入魔法森林；网页与 Android 原生设置均提供「重温序幕」入口）。
  - 完整呈现 6 幕 7 格连环漫画分镜（内置 5 张《东方三月精》风格高清 Banana 原画 `p1/p2/p3a/p3b/p4.jpg` + `p5/p6.jpg` 过渡分镜，后续可零改代码一键热替换原画）：左上角「幻想乡的一天」和风角标、坩埚滴试管炼药、山林震动手滑掉锅（震屏+集中线+拟声词）、锅爆炸被炸一身黑（白光爆破闪屏）、窗边思索混乱魔力流（云朵思考框）、坚定拿起扫把、飞越森林自信宣言「我不能落在灵梦后面Daze ☆」。网页缓存与导出包升至 `v19.6`。

## v0.19.5 · 低端机与网页端全面性能优化、全局 UI 过渡动画与 Boss 动作过渡（v0.20 路线图第 7 步）

- **低端机与 Web 端架构级性能优化**：
  - **动态自适应帧率管家**（`world.gd` `_step_perf_governor` + `day_lighting.gd` `set_perf_tier`）：持续监控帧耗时，若帧率低于 26 FPS 自动平滑下调 3D 渲染缩放（`0.84 → 0.72`）、切换轻量化阴影图集与关闭高耗后处理，帧率充裕（>48 FPS）时自动恢复高清画质。
  - **水面反射大瘦身**（`lake_reflection.gd`）：移动端/低配平面反射上限由 `960×540` 降至 `480×270`（像素量降为 1/4）、裁剪远景视距至 `1800 m` 并放宽刷新间隔，雾之湖帧率大幅飙升。
  - **高密弹幕 CPU 减负**（`ice_field.gd`）：各向同性球形弹幕跳过每帧 `Basis.looking_at` 矩阵计算，密集弹幕场景 CPU 开销锐减 50%+。
  - **Web 端默认分辨率友好化**（`app-v19.5.js`）：`auto` 默认调整为手机 `720p` / 桌面 `1080p`（新增 `720p 极速流畅` 档并保留 `1440p / 2160p` 可选）。
- **全局 UI 丝滑过渡动画与微交互**（`dist/transitions-v19.css`、`android_hud.gd`）：所有弹窗（背包、设置、地图、手记、魔法阵）、右侧菜单抽屉、小地图收展、互动提示、Boss 血条与全部按钮点击均加入弹性缩放/滑入淡入过渡动画。
- **Boss 动作过渡润色**（`rumia_pose.gd`、`rumia_encounter.gd`）：露米娅扑击前摇蓄力、冲刺流线前倾与后摇回正改为平滑权重混合过渡。网页缓存与导出包升至 `v19.5`。

## v0.19.4 · 四地传送魔法阵、华丽激活动画、休息/整备/传送/炼药与魔法阵复活（v0.20 路线图第 6 步）

- **四座传送魔法阵**（`godot/scripts/env/teleport_shrines.gd`、`flight_inventory.gd`、`world.gd`）：分别设置在**魔法森林（出生地旁）**、**雾之湖湖边**、**博丽神社入口处**、**妖怪之山北面**。靠近 68 米内触发方向与距离指引提示并显示浮空铭牌，小地图同步标出未激活（青蓝）与已激活（金光）魔法阵。
- **华丽激活演出**：靠近按 `E`/互动触发 2 秒冲天金蓝光柱 + 三层上升旋转符文星环 + 星尘爆发动画，激活后永久点亮并自动设为当前复活点。
- **魔法阵四大功能**（Web `flight-panel-v19.4.js` 与 Android `android_hud.gd` 同步实装）：① **休息**（一键回满 3/3 生命） ② **整备**（自由装备/卸下激光、极限火花符卡、冰锥、宵暗月光弹） ③ **传送**（在任意已激活魔法阵间瞬移并更新复活点） ④ **炼药**（随时借魔法阵魔力炼制药剂与永久魔法）。
- **魔法阵复活机制**：魔理莎在野外或 Boss 战生命归零死亡后，自动在最后传送/激活的魔法阵满血复活。网页缓存与导出包升至 `v19.4`。

## v0.19.3 · 魔理莎「迅飞」速度减半与热修角色/露米娅加载问题（v0.20 路线图第 5 步）

- **关键热修**（`marisa_combat.gd`、`android_hud.gd`）：修复 v0.19.2 中 `marisa_combat.gd` 3 处静态类型推断错误导致战斗节点加载中断、进而引发角色不可见与露米娅/毛玉消失的问题；修复 Android 原生小地图底图按实际宽高比满幅绘制，消除左右黑边；构建脚本升级为双路（stdout+stderr）严格 `--check-only` 零错误门禁。
- **迅飞速度减半**（`broom_flight.gd`）：将魔理莎扫帚「迅飞」档位最高水平航速从 `184.0 m/s` 精确削弱为原来的 1/2（`92.0 m/s`），同步将迅飞冲刺（`Shift` / 触屏「疾」）基础速度保底从 `105.0 m/s` 减半至 `52.5 m/s`（迅飞加速由 `261.3 m/s` 降至 `130.6 m/s`），并将迅飞垂直升降上限从 `103.0 m/s` 减半至 `51.5 m/s`，大幅提升高速战斗与绕障操控精准度。网页端档位标签统一为「迅飞」，缓存与导出包升至 `v19.3`。

## v0.19.2 · Boss 华丽美术、冰冻射线、露米娅扑击与 1 米黑暗存活、严谨判定、自瞄自射与极限火花修复（v0.20 路线图第 3 步）

- **Boss 美术华丽升级**（`boss_magic_circle.gdshader`、`cirno_pose.gd`、`rumia_pose.gd`）：琪露诺身后新增双层反向旋转六芒冰晶魔法阵与 6 枚环绕浮游发光冰棱，晶翼升级高光发散；露米娅身后新增双层紫红宵暗魔法阵与 4 颗环绕浮游暗影魔球并加密暗影粒子。
- **琪露诺升级**（`ice_patterns.gd`、`cirno_encounter.gd`）：全 6 阶段弹幕进一步加密（完美冻结 144 颗七彩球阵、高密暴风雪冰瀑）；自第 3 阶段起新增「冰冻射线」（预警瞄准后发射冰蓝射线，命中不扣血但用 3D 冰晶笼冻结魔理莎 3 秒，连按任意按键或狂点挣脱框每次减免 0.38s 加速破冰）。
- **露米娅升级**（`dusk_patterns.gd`、`rumia_encounter.gd`、`darkness_veil.gdshader`）：全阶段弹幕更密集华丽；第 2~5 阶段新增「暗影扑击」（猩红警戒线前摇 0.8s 后以 38 m/s 高速冲撞并抛洒暗星弹）；第 6 阶段（暗符「Demarcation」）启用贴身 1 米黑暗穹球（仅四周 1 米可见）且露米娅隐身不可锁定，胜利条件改为在黑暗弹幕中存活 30 秒。
- **严谨实体判定点**（`waist_markers.gd`、`ice_field.gd`）：升级魔理莎腰部经典红白双层实心判定点核心（`HIT_RADIUS = 0.22 m`），移除模糊双中心偏移，改用严格单点连续扫掠实体碰撞（`HIT_RADIUS + bullet_r * 0.65`），所见即所得。
- **智能自动瞄准与自动射击**（`marisa_combat.gd`、Web/Android HUD）：默认开启智能锁定+速度提前量预判+自动射击（快捷键 `T` 或 HUD 按钮切换），准星显示「◎ 锁定 · 目标名」，彻底解决打不中高速 Boss 的痛点。
- **修复并升级极限火花特效**（`spell_core.gdshader`、`spell_column.gdshader`、`spell_ripples.gdshader`、`spell_visuals.gd`）：修复背面剔除与透明覆盖发暗问题，Web 与 Android 统一实装高能炽白内芯 + 双面叠加彩虹螺旋魔炮壳 + 7 道虹彩冲击波环 + 全程展开旋转八卦魔阵。网页缓存与导出包升至 `v19.2`。

## v0.19.1 · 左上角可收起小地图、常驻 3 点生命值与 200 P 灵力系统（v0.20 路线图第 2 步）

- **左上角可收起实时小地图**（`dist/minimap-v19.js`、`dist/minimap-v19.css`、`android_hud.gd` `MiniMap`、`world.gd` / `marisa_combat.gd` `radar_points`）：网页端与 Android 原生端均在左上角新增可收起小地图（桌面快捷键 `M`），加载真实幻想乡地形底图（`atlas-v3.webp` / `atlas_minimap.webp`）与主干道，实时显示当前地区名、精确坐标 `(X, Z)`、魔理莎朝向指针与视野扇、可切换视野半径（220m / 420m），并以发光红点实时标出周围小怪与脉冲红菱标出 Boss 位置；收起时平滑折叠为带红点敌情计数的紧凑胶囊。
- **常驻魔理莎生命值（3 点，脱战不回血）**：统一全游戏魔理莎生命值到 `marisa_combat.gd`（`MAX_HP = 3`），彻底移除野外脱战自动回血，被弹一次扣 1 点血；恢复生命仅可通过食物/药剂（苹果/梨/花蜜/虹彩药 +1、蘑菇火锅/日影护身药 +2）、神社事件（投赛钱 +1、缘侧拜访灵梦喝茶回满）及「星光治愈」回复魔法（消耗 50 P 恢复 1 点生命，快捷键 `H` 或 HUD 治愈按钮）。
- **200 P 灵力系统**：灵力上限统一升级为 `200 P`，释放符卡「恋符·极限火花」消耗 `100 P`，常驻魔理莎状态卡以双段 100 P 蓄能槽与 3 颗发光星心生命图标同步呈现。网页资源缓存与导出包同步升至 `v19.1`。

## v0.18.0 · 真 3D 弹幕、强敌首领、光影升级与角色立绘

- **野外刷怪频率与逻辑修复**（`wild_ecology.gd`）：开局暖机 `15s → 1.5s`，刷新冷却缩至 `0.55–1.55s`（场上不足 4 组时每跳最多连刷 2 组），并发上限增至 `14` 组（低档 `10` 组），刷新环带改为 `24–68 m`（36 m 外允许视锥内淡入），并补全山谷/草地 `"meadow"` 兜底栖息地与白昼湖面浅水区标签，消除大片空刷死区。同步提升四种野外小怪的弹速与攻频。
- **场景光影升级**（`day_lighting.gd`）：增强日月方向光能量与色温对比，新增反向天光补光 `SkyRimFill`，扩展阴影距离（桌面 `220 m` / 手机 `92 m` 且手机升至 2 级级联阴影），强化阳光散射雾（`fog_sun_scatter`）与 ACES/Bloom 层次。
- **真 3D 渲染弹幕与精准 3D 判定**（`ice_field.gd`、`boss/ice.gdshader`、`combat_pool.gd`）：将 2D 公告牌弹幕彻底重构为 `SphereMesh` 实例化真 3D 体积弹幕（按弹种在 3D 空间塑形为冰矛、晶菱、球玉、大玉、月光彗星），结合 3D 法线明暗、白芯与 Fresnel HDR 边缘发光；敌弹池扩容至 `1024`。碰撞判定按各弹种真实 3D 半径（`radius_of()`）叠加魔理沙核心半径，并在腰部与胸口双中心执行连续扫掠检测。
- **Boss 强度全面提升**（`cirno_encounter.gd`、`ice_patterns.gd`、`rumia_encounter.gd`、`dusk_patterns.gd`、`marisa_combat.gd`）：琪露诺（1320 HP）与露米娅（1380 HP）六阶段血量大幅增强、机动更快、全阶段追加高密立体弹幕与高低角瞄准，收紧被弹无敌（1.15 s）与消弹半径（11 m），并平衡激光/极限火花对 Boss 的瞬杀倍率。
- **魔理沙角色立绘接入背包**：生成专属二次元立绘（`dist/assets/portraits/marisa.jpg` 与 `godot/ui/portraits/marisa.jpg`），在网页端（`flight-panel-v18.js` + `style-v6.css`）与 Android 原生背包面板（`android_hud.gd`）同步展示角色立绘、容量、已掌握魔法与野外退治统计。网页缓存和导出包版本升至 `v18.0`。

## v0.17.0 · 野外小怪生态

`combat.wild`（`scripts/wild/wild_ecology.gd`）管理正史四种野外小怪。`WildEnemyBase`（`wild_enemy_base.gd`）派生 `wild_fairy`、`wild_kedama`、`wild_sunflower` 和 `wild_phantom`，每种预建节点池，节点只承载判定中心与行为。

- **刷新**：同时最多 8 组（`low` 为 6 组），区域上限为森林 3、湖 3、神社外围 2。每 2.2 秒在玩家 45–90 米环带内试点，候选点须在视锥外。进场后 15 秒内不刷，组离玩家 120 米外回收，回收点 45 秒内不再刷。栖息地按 `habitat_at()` 判定：森林 trail/woods/edge/deep/glade，湖 shore/slope/water/trail，神社 outskirts/backhill。
- **昼夜**：使用 `day_cycle.phase_at`，0 为凌晨，1 为白天，2 为黄昏，3 为午夜。妖精 0–1、2–4 只一组；毛玉全天、3–5 只一列；向日葵妖精只在 1 出现，权重 0.22，半数带 1–2 只妖精护卫；幽灵 2–3，单只，25% 带第二只。时段不符的非交战组会淡出。
- **避让**：赛钱箱 25 米、炼药台与火锅 20 米为安全区，刷点再留 16 米余量，玩家进入后立即脱战。琪露诺或露米娅进战，或结界 `level` 未归零时，全体淡出并清弹，战后 6 秒恢复。
- **交战**：靠近 18–24 米（幽灵 10 米）或被击中时整组进战。最近成员离玩家超过 45 米即脱战。敌弹复用 `ice_field.gd` 的 512 实例 MultiMesh，种类为 RED/BLUE/GREEN/PEARL/GOLD/INDIGO，速度 8–10 m/s，复用擦弹与受击。野外生命为 3 格，18 秒无战斗回 1 格；打空后扣 1.00 P，并有 8 秒全体不再攻击。腰部擦弹球在野外交战时同样显示。
- **掉落**：`wild_loot.gd` 为对象池加 MultiMesh。小 [P] +0.15，大 [P] +0.60（向日葵必掉），蓝 [点] 计入 `pack.wild.points`。特殊掉落为物品 12–16，概率与原需求表一致，悬浮在光柱下，靠近 7 米磁吸入包，背包满时暂停 4 秒。
- **渲染**：`wild_models.gd` 以 SurfaceTool 生成网格，面朝 −Z，顶点色 r 为区域/15，g 为摆动权重，b 为举花权重，a 为描边宽度。每种小怪 1 个 MultiMesh。`shaders/wild/`：`npr_toon` 为二阶赛璐璐、暖色明暗交界和随日月方向的 Fresnel 逆光，`npr_outline` 为外扩描边，另有 `npr_wing`、`kedama_core/fluff`、`phantom`、`wild_loot/pillar/motes`。INSTANCE_CUSTOM 为（变体+闪白小数，种子，淡入，摆动或举花）。**Compatibility 渲染器会把顶点 COLOR 乘以实例颜色**，所以 `wild_batch.gd` 开启 `use_colors` 并填白。没有任何 OmniLight，发光靠高亮度配合 Bloom。
- **物品与配方**：`flight_inventory.gd` 物品 12–19 为自然灵露、亮晶晶的文钱、软绵魔力绒球、日向花蜜、冰冷灵质、星辉回灵药、疾风轻身药、日影护身药。配方 17、18、19 在炼药台制作。`Inventory.usable()` 统一可食用和可饮用判断，花蜜作食材使用时与水果效果相同。存档新增 `wild`（点数、四种击败数、赛钱次数）和 `seen`。
- **魔药与神社**：效果计时在 `wild_buffs.gd`。17 号药 30 秒内每秒 +0.10 P。18 号药复用 `buff`，45 秒内航速 ×1.25、转向 ×1.2（`world._turn_boost`）。19 号药回复 2 格生命（首领战同样生效），并给 30 秒护盾，抵挡一次被弹（首领的 `strike()` 先调用 `combat.shield_absorb`）。背包有文钱时，「投入赛钱」会摇铃、播放投币与铃声、显示灵梦台词，并给 180 秒大吉：`combat.graze_gain()` 0.08→0.12，首领擦弹同样适用。
- **UI**：网页 `flight-panel-v17.js` 把炼药台分为「实用魔药」和「永久魔法 · 首领结晶」，手记新增「野外见闻」（统计和已获得物品的魔理莎简介），效果标签显示 `telemetry` 第 5 个参数（生命、回灵、护盾、大吉）。Android `android_hud.gd` 同步配方分区、可用物品与手记统计。网页资源版本升至 v17.0（`app-v17.0.js`、`sw.js`、`build_web.py`）。

验证：新增 `tests/wild_ecology.gd` 58 项通过（刷新距离与上限、昼夜、安全区、Boss 避让、交战与脱战、弹速、擦弹、掉落概率、拾取、三种魔药、护盾、赛钱大吉、存档兼容、合批绘制）。`combat_smoke`、`cirno_battle`、`rumia_schedule`、`cirno_motion`、`flight_smoke`、`mountain_trees`、`audio_smoke` 全部通过。`ground_gaits` 在改动前已失败，为既有的约 18 cm 步态跳变。另用 Godot 4.6.3 opengl3 软件渲染截取四种模型与掉落物的日夜画面，并用无头 Chrome 检查炼药台、背包、手记和效果标签，无脚本错误。

限制：练习毛玉靶保留，供回归测试使用。`NativeHud.otf` 与 `ui/themes/fonts/*.ttf` 缺少「幽护文星绒绵葵蜜软辉」等新字（「旋逐」原本就缺），目前依赖系统字体回退，需要用原字体重新子集化。本轮已导出并发布 Web（`summer-v17.0.pck`）与 16 KB 对齐签名版原生 Android APK（v0.17.0 起更换为新维护发布签名密钥，旧版 v0.16.8 用户首次升级需先卸载重装），尚未在实体手机上实测帧率。

## v0.16.8 · 修复战斗音乐

Godot 进战直接切换到独立合成的本地循环《冰湖追逐》或《宵暗回旋》，网页和 APK 共用。退场恢复探索配乐。原曲按钮主动展开哔哩哔哩播放器，关闭、静音、暂停或退战时释放播放器。网页默认不依赖第三方或浏览器预先授权的嵌入媒体权限。

## v0.16.7 · Boss 曲目与魔理沙判定

网页进入琪露诺及露米娅战斗时加载哔哩哔哩嵌入播放器，并显示曲名和出处。曲目切换、暂停、退场和音频开关会管理播放器生命周期。原生 Android 提供曲名和出处，原曲在线播放接入仅用于网页。弹幕和魔法光束以腰部骨骼坐标为中心判定，战斗 HUD 显示 3 格生命值，敌弹临近才淡入擦弹球。

## v0.16.6 · 露米娅常服补全与退治音效

露米娅的 GLB 保留原 PMX 的裙内衬和完整连接到衬里的腿部几何，使用原骨骼权重，修补低视角可见的网格断口。毛玉退场和首领最终退治触发短促的双音提示，网页和原生 Android 共用战斗事件，音效跟随游戏音频设置。

## v0.16.5 · 正式替换露米娅

网页和 Android 共用 moto 的《ルーミア Ver.1.1》常服模型，启动时直接使用 `boss/rumia/moto_rumia.glb`。湖边与战斗使用同一个角色实例，保留 56 个骨骼和微笑、眨眼、皱眉、口型 4 个表情。模型仅限非商用，见 THIRD_PARTY.md。

## v0.16.4 · 露米娅自动加载

删除游戏内的模型面板，湖南岸互动恢复为直接对话。个人 Android 构建从包内的原 PMX 自动加载。个人 HTML 提供同一文件的本地字节，公开游戏资源仍由原站提供。既有本机模型缓存继续可读，公开发行包采用可公开的默认素材。

## v0.16.3 · 露米娅原模型入口

湖南岸互动按钮在未导入原模型时打开露米娅面板，可继续交谈或从本机选择 PMX。模型面板由 Godot 回报实际载入状态，并直接显示导入反馈。网页地址参数 `?rumia=1` 打开模型面板并选中雾之湖。

## v0.16.2 · 露米娅模型与动作

「设置 → 露米娅模型」可导入 Aluda 的柔軟剤版 PMX，另选原配 PNG/JPG 自动应用到对应部位。原网格、蒙皮、UV 和表情数据在本机读取，使用移动端适配的 56 骨骼。常态表情包括微笑、眨眼、说话及施法时的眉眼变化。素材未含完整外部贴图时使用分部位配色。
森林入口上空以 5.5 米半径巡飞，每圈约 18 秒。支撑骨骼根据速度、转向、施法前摇与松手调整，发梢、红丝带、裙摆略微滞后。午夜蓄力时沿圆周平滑减速，黎明飞回南岸。公开发布包保留独立制作的模型，以便直接游玩。

## v0.16.1 · 移除战斗慢动作

命中反馈使用镜头抖动、闪光、消弹和音效。击败毛玉、首领阶段切换和玩家受击过程中，游戏时钟保持原速。网页缓存和 Android 安装包更新到 v0.16.1。

## v0.16.0 · 界面风格与原作弹幕

**界面风格**　网页与 Android 设置里新增「界面风格」：原作（STG 白字描边、符卡宣言、八卦炉魔法阵）、手账（魔理莎笔记本、贴纸、手写字）、和风（木牌、绘马、御札、八卦炉）、经典（v0.15 魔法阵图标）。网页存于 `localStorage['ui-theme-v16']`，Android 存于 `user://ui.cfg`，默认原作。
- 网页：`dist/themes-v16.css` 以 `html[data-ui]` 限定，经典不受影响；`dist/ui-theme-v16.js` 负责切换、触屏菜单抽屉（地图/留影/昼夜/视角/远近/设置/说明代理原按钮）和被弹闪屏与振动。触屏布局为右下弧形技能盘、左侧移动键、右上手记·背包·菜单。
- Android：`android_hud.gd` 重写为 `_build()`/`_rebuild()`，切换风格时整体重建，世界接口不变；`--native-ui` 可在桌面检视。
- 图标与纹理：`dist/assets/ui/<风格>/*.webp` 与 `godot/ui/themes/<风格>/*.png` 同源，由 HTML/SVG 渲染。字体为马善政、龙藏（OFL），按工程用字子集化为 `assets/ui/fonts/*.woff2` 与 `godot/ui/themes/fonts/*.ttf`；新增 UI 文案若出现子集外的字，需重新子集化。
- 网页文件与缓存版本升至 v16（`app-v16.js`、`combat-v16.js`、`flight-panel-v16.js`、`summer-v16.pck`、`resources-v16.json`）。

**弹幕**　`boss/ice.gdshader` 改为原作式白芯、彩体、深边与光晕：琪露诺米弹与冰晶弹、完美冻结七色中玉与白色冻结玉、露米娅小玉与大玉。魔理莎普攻为半透明星弹。`ice_field.gd` 的 kind 编号未变。

**受击**　`combat_pool.gd` 新增 `HitFlares`（`pool_flare.gdshader`，加法混合、关闭深度测试）：命中闪光、被弹环、消弹环、符卡击破，以及飞向魔理莎的消弹点。`marisa_combat.gd` 提供 `shake()`、`hitstop()`（真实时间计时恢复 `Engine.time_scale`）、首领受击叠加闪白（`hit_flash.gdshader` 作为 material_overlay），以及 `spell_break()`、`player_hit()`。首领阶段切换与击破时清屏转点；被弹时 18 米内消弹（在 `step_enemy` 迭代结束后执行）。事件 `pichuun`/`break`/`defeat` 驱动网页与 Android 的闪屏、音效和振动。

验证：combat_smoke、cirno_battle、rumia_schedule、cirno_motion、audio_smoke、mountain_trees 共 114 项通过；Godot 4.6.3 软件渲染截取弹幕、击破、被弹画面；Android 四种风格以 `--native-ui` 截图核对；Web 导出包在无头浏览器手机模式进场、开菜单无脚本错误。本轮未在实体手机测试帧率与振动；APK 未重新签名打包。

## v0.15.1 · 露米娅的昼夜行程

`rumia_routine.gd` 以实际森林出生点、初始朝向和湖南岸水线计算驻点。默认白天在湖南岸可互动；黄昏末段飞往森林，午夜阶段靠近至 27 米才开战。黎明收弹、解除结界并飞回。白天在湖边微笑，对话后望向魔理莎。台词为据《红魔乡》一面对话创作的湖边闲谈。[魔理莎线原作对话](https://thbwiki.cc/游戏对话:东方红魔乡/雾雨魔理沙)

`tests/rumia_schedule.gd` 检查出生点视线、日夜往返、对话、退战及复活。`docs/rumia-three-views.webp` 为公开模型正交实拍。名称标记和 Android 对话使用同一套补全字形的 HUD 字体。

## v0.15.0 · 雾之湖与露米娅

- `water_optics.gdshaderinc` 在水面视线上积分 0.5–8 米薄雾。雾片与光柱复用昼夜方向参数，手机减少实例。
- 森林西北空地（X −3275，Z 1050）为露米娅战区。`rumia_encounter.gd` 管理结界、六段血量和休养，`dusk_patterns.gd` 驱动慢弹、月光夹击及 0.8 秒定格折线。`ice_field.gd` 复用实例池与擦弹判定。
- 宵暗结晶是背包物品 11，炼制命令 12 解锁 `moon_unlocked`。G 键或月牙按钮施放追踪月光弹。未拾取掉落、复活倒计时和琪露诺分别保存。
- 公开资源 `boss/rumia/dusk_fairy.glb` 是单独制作的模型。编辑器可读取本地 `boss/rumia/local/rumia.glb`。原 PMX 的分发限制见 THIRD_PARTY.md。
- 网页与原生 HUD 共用同一套 16 枚透明图标，图案与按钮输入逻辑独立。Web 缓存和导出包版本为 v15。
- 发行检查通过 Godot 脚本解析、Web/Android 导出、APK v2/v3 签名与导出资源目录核对。两包均含魔理莎、公开版露米娅、16 枚 HUD 图标。本轮未重做实机游玩测试。

## v0.14.0 · 休养与妖怪之山

妖精与首领战败后休养一个幻想乡昼夜。背包存档的 `rest_seconds` 按实体 ID 保存剩余游戏秒数，与天空共用 600 秒周期。暂停和离线期间停止。网页和原生设置可单独召回琪露诺（`cirno`）。旧档没有计时记录时，琪露诺直接返回。未领取的冰晶按数量保留，复活独立于背包及炼药进度。普通练习毛玉沿用短时刷新。

山林近中景、角色和相机共用同一套确定性树木布局。近景树网格生成时记录枝干胶囊与树冠椭球，连续扫掠按附近网格取样，远景林簇仅作绘制。手工林沿用场景碰撞索引。高处树线、山脊岩层和苔斑按高度与坡向着色。`tests/cirno_battle.gd` 覆盖休养到期、手动召回、重复击败和冰晶存取；`tests/mountain_trees.gd` 用实际绘制坐标检查了两类山林树木的步行、飞行与树顶净空。本版通过两项回归及原有飞行和战斗测试。

## 技术栈与目录

Godot **4.6.3**，Compatibility 渲染器，WebGL 2，单线程 Web 模板。坐标单位为米，北向为 −Z。网页入口是 `dist/index.html`，Godot 入口是 `godot/project.godot`。

```text
godot/
├── world.tscn             主场景与 World 脚本入口
├── scripts/
│   ├── world.gd           场景组装、输入路由、互动与 JS 桥接
│   ├── player/            飞行、蒙皮姿势、表情、背包与扫帚轨迹
│   ├── wild/              野外小怪生态、程序化三渲二模型、掉落与增益
│   └── env/               地理、地形、植被、神社、昼夜、水和飞行反馈
├── shaders/               三渲二地表、天空、水面、草和轨迹
├── audio/                 原创 OGG 循环与音量控制
└── rider/                 魔理莎及扫帚的场景、GLB 和贴图
dist/                      网页 UI、触控、缓存与 Godot Web 产物
docs/                      美术模块及参数
```

## 系统约定

- `broom_flight.gd` 管走跑跳、召唤状态和飞行速度。角色基于现有 298 骨骼皮肤。跑步骨骼姿态、扫帚坐姿、加速预姿和次级摆动共用同一套骨架，表情脚本独立驱动眨眼与单眼神态。
- `day_cycle.gd` 与 `day_lighting.gd` 驱动 600 秒循环。太阳、月亮、晨昏色与光照继续使用 `genso_sun_*`、`genso_moon_*`、`genso_daylight`、`genso_dawn`、`genso_dusk`、`genso_night`。天空及水反光共用对应值。
- 草地按小区块批绘制并按距离淡出。着色器驱动风动和起飞气浪。水浪为近水尾迹着色与定额复用水花。发辫、衣物与帽子使用骨骼弹簧。手机档降低草、水花及阴影预算。
- 音轨《夏风来信》由 `bake_music.py` 生成。Godot 循环配乐及网页轻环境音共用声音开关。进入游戏后开始播放，切离游戏时淡出。

| Shader 全局参数 | 类型与单位 | 用途 |
|---|---|---|
| `genso_rider_position` | vec3，米 | 风压与贴水尾迹的位置 |
| `genso_flight_velocity` | vec3，米/秒 | 飞行方向与风压强度 |
| `genso_flight_active` | float，0 或 1 | 已完成上扫帚过渡的飞行 |
| `genso_takeoff_position` | vec3，米 | 保持在地面的起飞冲击起点 |
| `genso_takeoff_impulse` | float，0–1 | 衰减中的起飞冲击强度 |
| `genso_takeoff_radius` | float，米 | 气浪环扩散半径 |
| `genso_water_contact` | float，0–1 | 低空接触权重，由地形水深和相对水位高度决定 |

## 验证和发布

- 编辑器导入 `godot/project.godot`。导出命令为 `python3 build_web.py`。网页脚本用 `node --check`。对导出后的 PCK 分别运行 `godot --headless --main-pack dist/world/summer-v12.pck --script "$(pwd)/tests/flight_smoke.gd"` 和同目录的 `audio_smoke.gd`。
- 每次更新网页资源版本后，同步入口脚本、Service Worker 缓存键及包清单。新旧两站从同一份 `dist` 发布，只有各站的 `.openai/hosting.json` 身份不同。浏览器存档按来源隔离。
- 资源署名见 [README](README.md)。GitHub 版本从 Godot 源文件独立导出，实体手机的网页帧率需另测。

## GitHub 源码发布

首次克隆可用棱晶标记和程序化扫帚运行，原版角色和动作可在 `godot/rider/local_assets/` 接入。Web 导出文件由 `build_web.py` 生成，素材许可见 [THIRD_PARTY.md](THIRD_PARTY.md)。`combat_smoke.gd` 与 `audio_smoke.gd` 可在无外部角色素材的版本运行。`flight_smoke.gd` 和 `ground_gaits.gd` 检查原模型和动作，需先添加相应资源。

## 网页与 Android 发布

GitHub Pages 从 `gh-pages` 的根目录发布。每次先使用 `python3 build_web.py` 生成 `dist/`，再将其中的内容同步到发布分支。Android 打包说明见 [android/README.md](android/README.md)，发布包使用相同的 WebGL 资源，安装包、网页压缩包和 SHA-256 文件由发布分支的 `downloads/` 目录提供。

## v0.13.1 琪露诺的飞行动作与表情

- `cirno_pose.gd` 在原 PMX 骨架上驱动翼拍、收腿、转弯侧倾与刹停回弹。两段式手臂 IK 通过实际的扭转骨链延伸至手掌，腿部驱动带 D 后缀的蒙皮骨。冰翼和蝴蝶结分别跟随胸骨与头骨。
- 三张符卡从弹幕发射时钟采样收手、前挥、停顿与回收。「完美冻结」在彩球散开、冻结和解冻时各做一次手势。面部单独蒙皮，沿用原 PMX 的眨眼、微笑、眉形、眯眼、张口与睁眼形态。
- `tests/cirno_motion.gd` 检查转向、手脚与冰翼活动范围、三张符卡双手前伸的距离、面部形态和逐帧连续性。战斗规则用 `tests/cirno_battle.gd` 回归。

## v0.13.0 雾之湖琪露诺

- `godot/scripts/boss/` 管理湖岸触发、同一血条的六阶段、冻结与解冻、骨骼姿态、结界和敌我冰弹。敌弹与玩家冰锥各使用一个 MultiMesh，敌弹池上限 512，玩家冰锥池上限 25。
- 弹幕以相对运动扫过半径 0.35 m 的受击核和 2 m 的擦弹圈，单弹首次擦弹增加 0.08 P。网页和 Android 共用 `bossState`，学习后用 F 或冰锥键发射。
- 背包槽 10 为冰晶，炼药配方 11 永久解锁冰锥。待拾取掉落位置、背包和解锁状态随原存档保存。原 PMX 引用的外部纹理目录缺失，运行模型使用重配的色材质与虹膜，去除了猫耳。
- 从仓库根目录运行 `godot --headless --path godot --script ../tests/cirno_battle.gd` 验证从入战到炼制的完整闭环。

## v0.12.4 Android 符卡和步态

- Android 的极限火花使用单层光柱，将彩色边缘和推进波纹合并到同一着色器，沿用蓄力、P 点、伤害、反冲和场景反馈。用 `tests/combat_smoke.gd -- --android-effects` 检查该特效路径。
- 魔理莎走路时的双腕 IK 目标各向外偏移 1.5 cm，偏移随起步、跑步和离地渐变。现有配布骨架的走跑切换测试在前后两个版本均有同一处约 18 cm 的单帧最大骨骼位移。

## v0.12.3 Android 启动改进

- `godot/android_boot.tscn` 先绘制独立加载页，随后在线程中读取场景。安卓启动过程中按场景部件显示进度，组装完地图才开放触控。
- Android 优先使用 Mobile 渲染、默认降低 3D 缩放。修复天空函数形参与湖面 Shader 的同名变量冲突，保持 Web 渲染管线。发布包包含中文 HUD 字体和贴图模型。

## v0.12.2 原生 Android

- `godot/scripts/mobile/android_hud.gd` 为 Android 提供移动、视角、扫帚、普攻、激光、极限火花、收集、制作和背包等触屏操作，沿用世界场景的命令和战斗状态接口。
- `Android Native` 预设支持 ARM64 和 x86-64，采用原版本签名覆盖升级。原生存档与旧 WebView 存档分开。

## v0.12.1 发布修复

- GitHub Pages 和 APK 打包时接入带贴图的魔理莎与扫帚。先将获准分发的模型及 UV 贴图放入 `godot/rider/local_assets/`，再导出并运行 `tests/flight_smoke.gd` 验证实际角色骨架和表情。
- 将网页资源和缓存版本同步切换至 `v12.1`。Android 的全屏设置在视图附着后才执行，使用原签名升级，保留旧应用数据。

## v0.12 八卦炉与恋符

- `scripts/combat/marisa_combat.gd` 将掌心炉口、相机准星、灵力和技能时钟接到步行及骑乘。每次进入从 4.00 P 开始。普通激光结束或取消后冷却 7 秒。恋符在施放时扣 1.00 P 并开始 4 秒冷却，分为 0.8 秒蓄力和 3.2 秒洪流。
- `combat_trace.gd` 复用世界高度与树岩分布。光弹逐段检测，光束贯穿毛玉直到遇到场景表面。三个 MultiMesh 池分别容纳 80 颗弹、128 个 P 道具和 192 个命中微粒。草地、湖面通过 `genso_spell_start/end`（世界坐标）及 `genso_spell_power`（0–1）读取光柱范围。
- `dist/combat-v12.js` 接收 Genso.combatState / combatEvent，并通过原游戏回调发送 combat 操作。鼠标左键连射，右键开关激光，附近无交互时 E 也可开关；轻点 Q 释放恋符，长按 Q 下降，R 骑乘。移动端三个技能按钮支持同时移动、瞄准和施法。
- `tests/combat_smoke.gd` 检查命中掉落、磁吸、走跑飞行兼容、激光边界、四连符卡、反冲和脱战恢复。实体手机帧率尚未实测。

## v0.11 魔理莎步行与跑步

- 用 `bake_ground_gaits.py` 从两份 VMD 采样骨盆、脊柱、头部、双臂和足部 IK，输出 `godot/rider/gaits/` 下的内嵌资源。步行取第 30 至 60 帧，跑步取第 26 至 44 帧，首尾共用一个落脚相位。
- `marisa_rider.gd` 根据实际移动距离推进步态，相同落脚相位下混合走与跑。支撑脚绕鞋跟或前掌滚动，摆动脚保留参考动作的抬脚节奏。模型骨架、控制速度和其余动作接口沿用现有工程。
- 对导出包运行 `tests/ground_gaits.gd`，检查支撑脚鞋底滑动、抬脚高度和走跑停的手脚连续性。另用游戏内移动端输入在神社录制走跑对照，飞行和音频回归均通过。

## v0.10 渲染与验证

- `day_lighting.gd` 在主视口应用 ACES、`paint_curve.tres` 色调曲线及高阈值 Bloom。`film_finish.gdshader` 最后处理暗角、有序抖动和手机档的方向性边缘抗锯齿。桌面使用 2× MSAA；手机档使用单级平行光阴影。镜像视口不重复调色。
- `hemisphere.gdshaderinc` 在角色、树冠、草地表面与岩壁间共享天光和地面反光。静态树石根部按地形切线合批绘制接触阴影，`rider_contact.gdshaderinc` 在地面、神社地板和水面上计算角色投影。
- `summer_sky.gdshaderinc` 根据连续三维视线计算瑞利、米氏相位及复用噪声的云边银光；`sky.gdshader` 处理星河和闪烁。`atlas_ground.gdshader` 和 `lake_slate.gdshader` 使用三平面投影。远景手机档将地质纹理的低频部分移到顶点阶段。
- `water_optics.gdshaderinc` 统一水深吸光、Schlick 反射和贴水尾环。手机取烘焙水深，在岸边十余厘米内用有序覆盖露出实际沙底，使开阔水面保留在不透明绘制阶段。前一帧超过 44 毫秒时，移动镜像捕捉至少间隔三个主视图帧。两档镜面均为半宽半高。
- `marisa_surface.gdshader` 为原模型的 Hair 网格单独处理发束高光；眼眉继续使用原图集。`broom_gold_trail.gd` 复用轨迹采样绘制最多六颗星屑。加速镜头逐渐增加 6.5° 视野，再随减速复原。
- 验证口径为 Web 出口 WASM 编译、导出 PCK 的桌面与手机渲染配置、飞行与音频回归、天空经线和低飞角色倒影像素测量。1080p 计时代码在 Mesa 软件渲染器上强制逐帧回读。浏览器预览中继超时，无实体手机 FPS 数据。

## v0.9 画面更新

- `day_lighting.gd` 管理 ACES、高阈值泛光和分时距雾。`summer_sky.gdshaderinc` 按连续方向采样周期云噪声，天空与远景水面共用；远方飞鸟为顶点动画实例。
- `lake_reflection.gd` 共用一个半宽半高的平面反射目标，反射相机额外覆盖画面边缘，并包含魔理莎头部图层。桌面上限 1280×720 等量像素，手机上限 960×540 等量像素，手机移动/静止更新间隔分别为 0.135/0.40 秒。离开可见湖区后停绘。
- `water_optics.gdshaderinc` 从同一张纹理读取双层微波法线及浅滩水沫。森林草地、野花与岩岸使用地形采样定位，分级树冠和垂柳采用批绘制。`broom_gold_trail.gd` 记录有限长度的世界坐标轨迹，角色材质随日月方向调整轮廓光。
- Web 导出包已通过飞行及音频回归。桌面和手机配置在 Compatibility 渲染器通过低飞角色倒影及天空经线像素检查；浏览器预览中继超时，本次没有实体手机帧率数据。

## v0.8 更新

- 新增原创钢琴、笛子及弦乐无缝循环和低量环境声。
- 新增林地和湖岸草丛、扩散起飞冲击、湖面尾波及水花。
- 重做跑步、召唤上扫帚和加速姿态，加入俯仰飞行与协调转弯。手机端新增「疾」切换。
- 整理脚本、Shader 与音频目录，保留连续地图、物品、制作和任务数据。

## 红魔馆扩建 · 独立大图书馆、宴会礼厅（待集成发布）

- 改动入口：`godot/scripts/interior/scarlet_visit.gd`、`scarlet_annex.gd`、`scarlet_threshold.gd`、`scarlet_mist.gdshader`、`scripts/world.gd` 和原生 HUD。Web 版本创建新入口后执行 `apply_scarlet_web.py`。建模、交互路线和复测说明见 `docs/scarlet-interior-sources.md`。
- 地下铁门“前有迷雾笼罩……”可进退；左楼梯通往图书馆，主廊尽头通往礼厅。书库首层从 756 m² 到 3,780 m²（五倍），三层环廊；4,324 m² 礼厅实时钟表。右墙尚为蔷薇挂毯预留位，非用户肖像原图。不含咲夜 Boss。
- 已保留 `scarlet_interior`、室外位置和门锁；附加 `scarlet_room` 与零起始 `world_day`（每 600 秒加一），旧档安全落在门厅或原室外。入馆后暂停室外包括休养倒计时；非当前室内场景离树停用或释放，时钟共享，3D 分辨率与外界同档。战斗由独立 `res://scripts/patchouli/encounter.gd` 挂到书库 `ReaderSeat`，若未安装仍能分别验证场景。
