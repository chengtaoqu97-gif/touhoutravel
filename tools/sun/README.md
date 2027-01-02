# 07 · 太阳花田与山野

原工程由 Chaotic Pendulum 制作，来自 [Gensokyo 3D v0.1.0](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/tag/v0.1.0) 的 [07-Garden-of-the-Sun.zip](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/download/v0.1.0/07-Garden-of-the-Sun.zip)。参见[上游清单](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/Scenes/index.json)、[上游 NOTICE](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/NOTICE.md) 和[随游戏分发的许可证](../../godot/architecture/moon/LICENSE.txt)。

压缩包内 NOTICE.txt 仍留有早期私有审阅文字。与 06、08 号场景相同，本次依据上游公开的 [README](https://github.com/Chaotic-Pendulum/Gensokyo-3D#readme)、[MIT 许可证](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/LICENSE) 和 NOTICE 对团队原创内容的授权，仅转换该团队的原始几何、地形和种植数据。材质由本项目重新着色。未打包原工程、外部贴图、音频或第三方角色。东方 Project 原作与设定归 ZUN / 上海爱丽丝幻乐团所有。

| 文件 | SHA-256 |
| --- | --- |
| 07-Garden-of-the-Sun.zip | 6ce4dfabe779c132194d2529452ef40985ba35f9bc096365cf695e35a58cb10b |
| 07-Garden-of-the-Sun.blend | 451d80cc3cc8cc8d929faa5871d6ea971ea66955815f67f6bea3848ef2744772 |

## 可复现转换

从项目根目录运行。读取阶段使用 bpy 5.2.1 和 NumPy，烘焙阶段另需 SciPy 和 meshoptimizer 0.2.30a0。最后一步使用 Godot 4.6.3。临时文件放在项目外。

```sh
work=$(mktemp -d)
python3 tools/sun/read.py /path/to/07-Garden-of-the-Sun.blend "$work/raw"
python3 tools/sun/bake.py "$work/raw" "$work/bake"
godot --headless --path godot --script ../tools/sun/pack.gd -- "$work/bake"
godot --headless --path godot --script ../tools/sun/corolla.gd
godot --headless --path godot --script ../tools/sun/lightmap.gd -- "$work"
python3 tools/sun/field.py "$work"
godot --headless --path godot --script ../tools/sun/lightmap.gd -- "$work" pack
godot --headless --path godot --import
godot --headless --path godot --script ../tests/sun_garden.gd
```

- 一米对应一个游戏单位，Blender 的东、北、上转为 Godot 的 X、负 Z、Y。以[地理草案](https://github.com/Chaotic-Pendulum/Gensokyo-3D/blob/main/Generators/terrain/地理草案.json)中花田相对人里和竹林的方位为依据，按当前地图南界调整距离，中心为 (-1590, 250, 3680)。保留南向坡地、曲径和山门，未连接上游传送特效。
- 主地形为 336 × 264 米，四周各补 36 米过渡坡。地面显示、脚下高度和魔法阵共享一米网格。修改边缘高度须同时更新 bake.py、moon_sites.gd、moon_sites.gdshaderinc。
- 将 194,561 个原始花点中占用新魔法阵与桥面的点让开，保留 194,325 个。近处保留原始花株，向外依次切换为带纹理的 54、18、8 三角面花株和远坡花簇。花株以 8 米分区，树木以 64 米分区，在视野附近创建 MultiMesh。场景资源见 [architecture/sun](../../godot/architecture/sun)。

## 花田光照

已有 slope、flowers 和 tree 资源时，从 corolla.gd 开始即可，无需再次导入 Blender。field.py 使用 NumPy 与 SciPy。horizon.res 的 RGBA 依次记录地面高度、遮挡物高度、16 个方向的天空遮蔽和花丛密度。坐标、范围与 sun_trace.gdshaderinc 成对维护。改动花田地形、种植位置、树冠或屋顶后需要重新烘焙。floret 和 clusters 由同一脚本生成，使用带 mipmap 的颜色和覆盖率数据。
