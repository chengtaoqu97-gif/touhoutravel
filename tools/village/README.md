# 重建人间之里外观

游戏已包含转换后的资源，日常导出无需安装 Blender。模型来自 Chaotic Pendulum 的 [Gensokyo 3D v0.1.0](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/tag/v0.1.0) 发行包 [02-Human-Village.zip](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/download/v0.1.0/02-Human-Village.zip)，SHA-256 为 `7c103c6d20dd5622b21b91290300ecd93a979879f567a3166a8e8174ce8d5c4e`。

采用公开发行页与[版权声明](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/0f4b4c13c4bd850d8136ff0e98b4234c78c7b6a1/NOTICE.md)中针对团队原创内容的 MIT 许可。包内 NOTICE.txt 另有私有审阅字样。只抽取本项目所需的建筑外观几何，使用本项目的材质、光照、植被表现和碰撞。保留 [MIT 及字体许可](../../godot/architecture/village/LICENSE.txt)，不在仓库中另发原始工程。

## 操作

使用 Python、bpy 5.2.1、NumPy、SciPy、Pillow、支持 OpenMP 的 C++17 编译器和 Godot 4.6.3。先解压原工程，设置环境变量 `BLEND` 为 .blend 文件的绝对路径。在仓库根目录执行下列命令。生成的资源会写入工作区，运行前注意保存本地美术改动。

```bash
set -eu
repo="$PWD"
scratch="$(mktemp -d)"
for f in human_village.scn human_village_far.scn; do
    git show "83f23de:godot/architecture/village/$f" > "$scratch/$f"
done
(
    cd "$scratch"
    python3 "$repo/tools/village/extract.py" "$BLEND"
    python3 "$repo/tools/village/bake.py"
)
godot --headless --path godot --script ../tools/village/pack.gd -- "$scratch"
cp "$scratch"/{blocks.gd,banks.png,street_light.png} godot/architecture/village/
godot --headless --path godot --import
python3 tools/village_probes.py
```

提取阶段关闭工程脚本执行。烘焙阶段把 Blender 的 Z 轴转换成 Godot 的 Y 轴，按店面墙体范围重建轻量墙面及外圈民居，合并屋顶、窗格、桥梁、招牌和垂柳。顶点色 RGB 表示色板，A 存放材质编号除以 32，配套着色器是 canal.gdshader。打包阶段从 480 原始场景保留外围，避免和运河商铺重叠。每次从 83f23de 的两份场景开始，勿将已经裁过的文件再次作为原件。

如果只更新水街，打包命令末尾可加 `--canal-only`，跳过旧外围场景的裁剪。其余步骤仍需执行。streets.py 生成门窗、灯市、街景陈设、垂柳叶片和两张线性查找贴图。banks.png 的上下两半分别投影两侧立面，street_light.png 的 RGB 分别表示地面遮蔽、灯光分布（含纸灯笼与稗田邸石灯笼）和屋檐覆盖（含瓦顶与茅草顶）。willows.res 单独使用现有柳枝贴图及 canal_willow.gdshader。

细节网格在村庄本地坐标中以 24 米网格分组（当前 73 块），并从 `02-Human-Village.blend` 完整还原了全街区 35+ 间临街町屋的 `奉書` 挂牌书法（含雾雨道具店）、铃奈庵窗贴（文文新闻/贷本返还）与青铜店铃、桥南二八荞麦、稗田邸正门匾额/池泉/36 座石灯笼、寺子屋竹垣与匾额、田端稻荷祠与朱红鸟居、柳桥纳凉川床、运松庵石置屋顶、足洗邸（河童旧仓库）与雷木山鼠祠、双荷车、里中井户、四口道标以及带斜撑木梯与半钟的火见橹。打包脚本会自动清理过期 `craft/blockNN.res` 并把各块包围球写入 `canal2.res` 的 `craft_extents`。

## v0.52.0 的模型和光照

`courtyards.py` 在村庄本地坐标中生成门楼、灯饰、石狐、庭院、钟楼和仓库细节。它与 `streets.py` 共用原有色板及 24 米分块。光照贴图应在这些模型生成之后绘制。

`bake.py` 通过 `CXX` 指定的编译器（默认 `c++`）用 `-std=c++17 -fopenmp` 编译 `transport.cpp`。可通过 `OMP_NUM_THREADS` 设置烘焙线程数。烘焙器在临时目录处理 canal0、canal1 和所有 carving 网格，排除水面、细字和微小遮挡物，构建三角形 BVH。在 32 个球面方向中选法线朝向的半球，按余弦和距离加权，将遮蔽和一次漫反射写回顶点 RGB。材质编号、发光表面和透明水色保留。远景直接复用烘焙结果。不要对已经烘焙的缓冲区重复运行烘焙器，重新运行 bake.py 即可。

`street_light.png` 的 A 通道是 1024 × 1024 的建筑高度图。村中心对应 UV (0.5, 0.5)，每格 25 厘米，每个量化单位为 1/16 米，空地取 1 以防导入时扩边。着色器采样值乘 15.9375 得到米数。保留线性数据和 mipmap，禁止预乘 Alpha。现场遮挡按画质使用 4 或 7 个高度样本，池面反射最多追踪 7 步。该图只参与渲染。

线路及法阵改动后运行 `godot --headless --path godot --script ../tests/village_atlas.gd` 检查通行和地图定位。当前测试覆盖 20 条路线、关键互动点、面积、坐标变换以及水街分块的进出与排序。
