# v0.51.0 · 里巷百景

[进入网页版](https://chengtaoqu97-gif.github.io/touhoutravel/?v=510) · [安卓通用包](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.51.0/TouhouTravel-v0.51.0-Parallel.apk) · [安卓 ARM64 小包](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.51.0/TouhouTravel-v0.51.0-ARM64.apk)

![黄昏的稗田邸正门与暖灯](v051/hieda.jpg)

本次基于开源项目 [Chaotic-Pendulum/Gensokyo-3D](https://github.com/Chaotic-Pendulum/Gensokyo-3D)（`02-Human-Village.zip`，MIT 授权）并对照东方 Project 原作设定，全面补全人间之里的标志性建筑、临街招牌书法、庭园水景与六处经典地标交互，同时保持安卓（ARMv7/ARM64/GLES 3.0）与 WebGL 2 全平台兼容。

## 新增还原的原作地标与实景

![火见橹斜撑木构、木梯半钟与黄昏鲵吞亭](v051/watchtower.jpg)

- **稗田邸与池泉庭园**　恢复此前遗漏的「稗田邸」金字正门匾额、院内「泉水」庭园池景、石岸与 36 座黄昏自动点亮的石灯笼，并还原西侧「稗田文庫」挂牌与正门拜访交互。
- **寺子屋、运松庵与里中井户**　补全寺子屋全周 442 根竹垣围栏与门匾，在西侧嵌入石置屋顶的「运松庵」，并在北巷石板广场安置带滑轮木桶的里中井户。
- **雾雨道具店与 35+ 间町屋挂牌**　逐一还原全街区 35+ 间临街商铺的竖挂奉书招牌与木托（含魔理莎老家「霧雨」、吴服、和纸、茶房、药铺、煎饼、二八荞麦、竹细工、酒藏、米屋等），并为雾雨道具店与鲵吞亭新增专属剧情交互。
- **铃奈庵与火见橹精修**　补全铃奈庵窗畔《文文。新闻》与贷本返还札、铸铜店铃及二楼虫笼窗格栅；将火见橹底座升级为带四面斜撑、木梯、瞭望栏杆与铜制半钟的完整木构。
- **柳桥纳凉川床**　在柳桥东侧北岸还原延伸至水面的木质纳凉川床，玩家可直接步上川床近距离赏水。
- **田端稻荷祠与足洗邸（河童旧仓库）**　在东门外还原「田端稻荷祠」并配朱红鸟居、石灯笼与红枫（参拜回复灵力）；在西门外平地还原茅草顶「足洗邸 · 河童旧仓库」、「立入禁止」木牌与雷木山鼠祠；同步补齐双木荷车与四口出村道标（`神社 / 寺 / 竹 / 木`）。
- **龙神像天气联动双眸**　依照《东方求闻史纪》设定，龙神像双眸随游戏内云量与昼夜在晴朗明珠、浮云碧蓝与暮色赤霞间实时变化。

| 田端稻荷祠与朱红鸟居 | 足洗邸 · 河童旧仓库 |
| --- | --- |
| ![田端稻荷祠](v051/inari.jpg) | ![河童旧仓库](v051/kappa.jpg) |

| 雾雨道具店与柳桥纳凉川床 | 寺子屋竹垣、运松庵与里中井户 |
| --- | --- |
| ![雾雨道具店与纳凉川床](v051/kirisame.jpg) | ![寺子屋与里中井户](v051/terakoya.jpg) |

## 安装、存档与跨端兼容

- 安卓并行版沿用原包名（`io.github.chengtaoqu97.touhoutravel.parallel`）与原发布证书，版本码升至 **510**，已有 v0.50.0 / v0.49.1 并行版可直接覆盖安装并完整保留存档。提供通用包（含 ARMv7 + ARM64 + x86_64）与 ARM64 精简小包两个版本，机型不确定时请选通用包。
- 网页版沿用原网址与浏览器三档存档，复用 `v26.0` Godot 4.6.3 引擎及既有分块，仅增量下载更新区块。
- 全新增地标均合入单材质 `canal.gdshader` 与 73 个 24 m 空间流式细节分块，零新增 Draw Call，全局着色器参数维持 `32/32`（满足 `compact_gles.py`），保留村庄 `45,944 m²` 面积、26 座魔法阵与 20 条行人路线。
- 建筑外观改编自 Chaotic Pendulum 的 [Gensokyo 3D v0.1.0](https://github.com/Chaotic-Pendulum/Gensokyo-3D/releases/tag/v0.1.0)（MIT 授权），详见 [tools/village/README.md](../tools/village/README.md)。东方 Project 原作归 ZUN／上海爱丽丝幻乐团所有。
