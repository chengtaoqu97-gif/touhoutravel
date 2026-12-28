# v0.52.0 · 檐下晴光

[进入网页版](https://chengtaoqu97-gif.github.io/touhoutravel/?v=520) · [安卓通用包](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.52.0/TouhouTravel-v0.52.0-Parallel.apk) · [安卓 ARM64 小包](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.52.0/TouhouTravel-v0.52.0-ARM64.apk)

![田端稻荷祠的石狐与注连绳](v052/fox.jpg)

这次更新保留了 v0.51.0 的地标和交互。白天从东门外的稻荷祠出发，沿运河往西走，在柳桥看灯格映着水色。等天色暗下来，再去稗田邸的池边看石灯笼的倒影。

## 人间之里同机位对比

以下画面均由游戏引擎渲染，拍摄时隐藏操作界面。前后两版的云层和风向会随游戏变化。

| v0.51.0 | v0.52.0 |
| --- | --- |
| ![原先的田端稻荷祠](v052/shrine-old.jpg) | ![新鸟居、石狐和参道](v052/shrine.jpg) |
| ![原先的稗田邸门前](v052/gate-old.jpg) | ![门廊木作、铜饰和石灯](v052/gate.jpg) |
| ![原先的足洗邸](v052/store-old.jpg) | ![新做的茅檐、晒网、木桶和门板](v052/store.jpg) |

- **田端稻荷祠**　朱柱改成圆柱，黑色笠木两头翘起。柱间挂注连绳与纸垂，参道两侧添了戴红围巾的石狐和带灯格的石灯笼。
- **稗田邸与寺子屋**　门梁补上层叠木构、金属包角与花纹。院内铺设石径，池边增加竹制引水槽、石钵、睡莲、茶席和庭树。寺子屋增设木廊和花圃。
- **水街与足洗邸**　桥灯增加菱格和梅花纹章，火见橹重新铸造半钟并配上木撞槌。临街店面添了风铃和花箱。河童旧仓库补全茅檐、格门、晒网、木桶和绳圈。

![柳桥的灯格、铜饰和临水町屋](v052/lamp.jpg)

![傍晚从庭院望向稗田邸池泉](v052/pond.jpg)

## 全境光影

林间的树冠、树干和草地会按太阳方向检查遮挡。斜射光穿过树叶时，树下能看到柔和的亮边与叶色反光。草地也会根据实际位置接收不同的天光、水岸反光和地面反光。

![魔法森林林间斜光](v052/forest.jpg)

雾之湖会从倒影中的岸边向太阳方向再次检查遮挡。稗田邸的池面通过庭院高度图计算建筑倒影和灯光，走近水边时能看到反射随视角变化。

![雾之湖的晚霞和水面](v052/lake.jpg)

为兼容 WebGL 2 和安卓 GLES，建筑采用离线三角面光线追踪烘焙，游戏运行时结合高度图和光照探针追踪阴影与反射。采样数量随画质分档，未启用硬件全场景实时光追。

## 安装

不确定手机架构时选择通用包。两款 APK 使用同一并行版包名和签名，任选一个覆盖安装即可。请保留原应用和存档。

街区沿用 Chaotic Pendulum 的 [Gensokyo 3D](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/tag/v0.1.0) 建筑外观。[来源、许可与重建方法](https://github.com/chengtaoqu97-gif/touhoutravel/blob/v0.52.0/tools/village/README.md)
