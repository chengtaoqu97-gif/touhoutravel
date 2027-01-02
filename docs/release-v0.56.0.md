# v0.56.0 · 日轮花野

[网页游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=560) · [Windows 电脑版 (.exe)](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.56.0/TouhouTravel-v0.56.0-Windows-x64.zip) · [安卓 R2 通用包 APK](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.56.0/TouhouTravel-v0.56.0-R2-Parallel.apk) · [安卓 R2 ARM64 小包](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.56.0/TouhouTravel-v0.56.0-R2-ARM64.apk)

**安卓安装兼容更新 R2**　遇到“软件包似乎无效”或“缺乏开发者证书”时，请重新下载上方带 R2 的 APK，保留原并行版直接覆盖安装。不要卸载或清除应用数据。已正常运行的玩家无需重装。

R2 沿用原证书、包名和版本号 560。签名清单与证书放在包头，支持顺序读取。Android 14 模拟器已验证原通用包覆盖升级、启动和两种 R2 包的全新安装，尚未在 vivo 真机验证。[R2 校验清单](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.56.0/TouhouTravel-v0.56.0-R2-SHA256SUMS.txt)

## 太阳花田与山野

从迷途竹林向西南飞，越过北岭，沿着金色山坡上弯曲的花径下行。穿过松绿色山门，前方就是夜会舞台。也可以在大地图上点「太阳花田」查看路线。

![从花径望向夜会舞台](v0560/field.jpg)

| 地点 | 世界坐标 X、Z | 沿路看点 |
| --- | --- | --- |
| 北岭 | -1598，3562 | 从山口俯瞰花海，顺坡往南穿过双扇山门 |
| 夜会舞台 | -1595，3677 | 从长凳中间上台，绕到后廊找琴盒和乐谱 |
| 南径 | -1590，3788 | 从坡底回望舞台和随风起伏的花田 |

三处新魔法阵沿用原有激活规则，全地图共有 34 处。旧存档里的 31 处魔法阵编号不变。

| 山门与风铃 | 暮色中的夜会舞台 |
| --- | --- |
| ![北侧山门](v0560/gate.jpg) | ![夜会舞台](v0560/stage.jpg) |

![后廊的提琴、弓和乐谱](v0560/violin.jpg)

## 场景制作

- 改编自 Chaotic Pendulum 的 [Gensokyo 3D 第 07 号场景](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/tag/v0.1.0)。根据当前地图的南部边界调整了距离，保留相对方位和原工程的山坡、林缘、花径与舞台布局。
- 为魔法阵和通道留出空间后保留 194,325 个向日葵种植点。近景展示折瓣、叶片和花盘，远处用简化花冠与地表着色延续花色。按距离分区载入，在离开花田后释放植被。
- 舞台、乐器和行灯可近距离观赏。此次只增加探索场景，沿用已有昼夜、音频、任务和战斗系统。

图片为 Godot 4.6.3 Compatibility 固定机位实景，隐藏了 HUD。不同画质档的远近景细节有所不同。[查看场景来源和转换方法](../tools/sun/README.md)。
