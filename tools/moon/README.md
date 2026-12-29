# 迷途竹林、永远亭与命莲寺

[游戏实景、地图和坐标](../../docs/release-v0.53.0.md) · [已转换的模型与植被](../../godot/architecture/moon) · [保留的许可证](../../godot/architecture/moon/LICENSE.txt)

## 上游文件

原模型由 Chaotic Pendulum 制作，来自 [Gensokyo 3D v0.1.0](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/tag/v0.1.0)。下表为压缩包 SHA-256，与上游 [Scenes/index.json](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/Scenes/index.json) 一致。

| Blender 5.2.1 工程 | SHA-256 |
| --- | --- |
| [06-Bamboo-Forest.zip](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/download/v0.1.0/06-Bamboo-Forest.zip) | `888c49f0aaf00145c0ca2374d42ca31419e0ca77d6cebb3c0fa94f49df7df419` |
| [08-Myouren-Temple.zip](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/download/v0.1.0/08-Myouren-Temple.zip) | `cbac70d6bc9a3c44d6ba36412ed960f2e98d21cbba1d68f34a85c1bd62997e02` |

包内 NOTICE.txt 保留了早期私有审阅字样。与人间之里采用同样的范围，依据公开发行页的 [MIT 许可](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/LICENSE) 及团队[开源范围声明](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/NOTICE.md) 使用原创几何，保留第三方字体声明。原始 Blender 工程请直接从作者发行页下载。东方 Project 原作及世界观归 ZUN 与上海爱丽丝幻乐团，另请遵守[二次创作指南](https://touhou-project.news/guideline/)。

## 方位依据

- [《东方求闻史纪》迷途竹林](https://thwiki.cc/东方求闻史纪/迷途竹林/中日对照)以人里为视点，把竹林置于妖怪之山的反方向。[永远亭](https://thwiki.cc/东方求闻史纪/永远亭/中日对照)藏在林中深处。本作地图向北为负 Z，山峰位于人里西北，故竹林向东南延伸，竹门朝向来路。
- [命莲寺的原作资料](https://thwiki.cc/命莲寺)说明寺院在靠近人里的村外空地。东北方位由[上游地理草案](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/Generators/terrain/地理草案.json)及[导航数据](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/Scenes/navigation.json)中 17 号北郊参道的出口推定。村庄中心加偏移 (225, -434) 正好接上寺院南端 (0, 76)。
- 天际线、坐标与间距是本作的地形选择。06 的朝向为 -150°，08 保持 0°。导出从 (x,y,z) 转为 (x,z,-y)，保持 1 Blender 单位为 1 米。竹门以北的小径接到原有森林至湖岸的道路上。

## 重建

已有导出资源的项目可以直接运行。重建需要 Godot 4.6.3、Python、bpy 5.2.1、NumPy、SciPy、Pillow、meshoptimizer 0.2.30a0、带 OpenMP 的 C++17 编译器。若 bpy 使用独立 Python 环境，在首个循环用该解释器。把两个原始 .blend 文件放进一个空的工作目录并设置环境变量 MOON_INPUT。以下命令从仓库根目录运行，重新生成游戏资源。

```bash
set -eu
repo="$PWD"
(
  cd "$MOON_INPUT"
  c++ -std=c++17 -O3 -fopenmp "$repo/tools/village/transport.cpp" -o transport
  for n in 06 08; do
    python3 "$repo/tools/moon/read_scene.py" "$n"-*.blend
    python3 "$repo/tools/moon/bake.py" "$n"
    ./transport "$n"/beams.bin "$n"/detail*.bin
  done
  python3 "$repo/tools/moon/plants.py"
  python3 "$repo/tools/moon/reflection.py"
)
godot --headless --path godot --script ../tools/moon/pack.gd -- "$MOON_INPUT"
godot --headless --path godot --script ../tools/moon/pack.gd -- "$MOON_INPUT" --plants
godot --headless --path godot --import
godot --headless --path godot --script ../tests/moon_sites.gd
```

建筑分为远景、骨架和局部饰件，屋面和回廊使用离线三角面光照烘焙。踏板保留逐级高度。池面沿反射方向采样四面立面，灯窗掩码写在透明通道。植物按原工程落点重新生成模型，外围竹林按地形延展，法阵和通行路线留空。调整位置时需同步核对 moon_sites.gd、moon_sites.gdshaderinc、plants.py 与导航测试。
