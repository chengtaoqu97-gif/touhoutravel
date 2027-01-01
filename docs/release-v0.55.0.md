# v0.55.0 · 绘颜星华

[网页游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=550) · [Windows 电脑版 (.exe / zip)](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.0/TouhouTravel-v0.55.0-Windows-x64.zip) · [安卓通用包 APK](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.0/TouhouTravel-v0.55.0-Parallel.apk) · [安卓 ARM64 小包 APK](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.0/TouhouTravel-v0.55.0-ARM64.apk) · [SHA-256 校验](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.0/TouhouTravel-v0.55.0-SHA256SUMS.txt)

![雾雨魔理沙动态表情系统 12 表情实机总览](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v055/marisa_expressions.jpg)

## 全新动态与交互式二游表情系统（告别永久微笑）

彻底告别此前固定的微笑面容，为雾雨魔理沙从零打造 **18 组动漫面部形态键 + UV 锁定双颊腮红 + 黄金瞳孔反光 + 闭眼无缝眼睑着色器**，支持日常自然情绪演变、全场景玩法触发与随时手动切换：

- **默认平静，不再僵硬微笑**：放松模型基础网格嘴角，日常探索默认呈现清澈自然的「**平静**」神态；静止待机时在 **平静 → 好奇环顾 → 经典东方「盯—（じと目）」放空 → 偶现标志性坏笑** 之间有机轮换，配合自然眼球追踪与 5 秒节奏眨眼。
- **全玩法动态情绪联动**：
  - **高速骑帚冲刺**：自信坏笑（にやり）+ 单眉上挑 + 迎风微眯。
  - **战斗 / 低速读谱凝神**：锐利专注神情（キリッ + 轻抿嘴），零笑容干扰。
  - **极限火花 / 大符卡宣言**：怒眉大口呐喊（あ）+ 瞳孔爆闪高光。
  - **擦弹成功**：一闪而过的魔理沙招牌得意坏笑。
  - **弹幕受击 / 宝箱怪咬伤**：瞬间痛哼紧闭双眼（> <）+ 咬牙。
  - **雾之湖潜水闭气**：鼓嘴憋气（むぅ），氧气偏低时自动转为慌张困扰神态。
  - **对话与开箱**：对话期间自然口型动画；开启宝箱或击败 Boss 自动触发开心弯眼笑（^ ^），遭遇宝箱怪自动触发惊讶瞪眼（びっくり）。
- **随时自由切换 & 拍照模式 11 表情**：
  - **室外与红魔馆自由切表情**：按 `[` / `]` 随时在 11 种预设表情间循环切换，按 `\` 恢复自动动态表情。
  - **自拍拍照模式扩容**：表情栏升级为双排 **11 种表情**（微笑 / Wink / 哭笑 / 平静 / 得意 / 开心 / 认真 / 惊讶 / 害羞 / 盯— / 鼓嘴），其中害羞自带精致粉色双颊腮红与二次元斜线红晕，哭笑继续联动立体泪珠。

## 二游级雾雨魔理沙建模、材质与轻量彩色描边升级

全面重制魔理沙的法线、AO、贴图分辨率与卡通着色管线，并减轻全角色厚重黑边，呈现更接近常规二游水准的通透角色质感：

![魔理沙二游级建模与画质对比](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v055/marisa_compare.jpg)

- **建模、椭球动漫法线与环境光遮蔽（AO）**：取消此前魔女帽破坏性减面，完整保留缎面大蝴蝶结与蕾丝花边的平滑四边面；为头部烘焙**椭球体动漫面部法线**消除生硬鼻影，为全部 12 组部件烘焙 **BVHTree 柔和环境光遮蔽（`UV2`）**；头部与服饰贴图全面升级至 **2048px** 高清精度。
- **分区材质与 Kajiya-Kay 天使光环**：在着色器内自动区分白瓷肌肤（蜜桃色赛璐璐明暗交界线）、珍珠白围裙／蕾丝（冷薰衣草阴影与正午高光防过曝肩部保护）、哑光绒面魔女帽与连衣裙、半光皮革短靴及金属金星高光，并为金色波浪发丝接入双带 **Kajiya-Kay 天使光环**。
- **全角色轻盈色彩融合描边**：将魔理沙、琪露诺、露米娅、射命丸文、红美铃、帕秋莉、野外妖精与人间之里行人的描边统一收细为 **0.46–1.08 px 细线**，并与局部材质色相融合（肌肤暖玫棕、金发暖栗棕、白蕾丝柔和淡紫灰、深衣深靛蓝），彻底消除此前过粗的“死黑边”。

| 角色近景与白瓷质感 | 全角色细描边与红魔馆对比 |
| --- | --- |
| ![魔理沙高清近景](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v055/marisa_portrait.jpg) | ![全角色细描边对比](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v055/cast_outline_compare.jpg) |

| 魔法森林林间实景 | 永远亭与红魔馆实景一致性 |
| --- | --- |
| ![魔法森林实景](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v055/marisa_forest.jpg) | ![红魔馆室内一致](https://raw.githubusercontent.com/chengtaoqu97-gif/touhoutravel/main/docs/v055/marisa_sdm.jpg) |

## 全管线抗锯齿升级（8× MSAA + FXAA 3.11 极致档 + 16× AF + A2C 植被）

- **桌面端硬件抗锯齿再提级**：Windows 电脑版「精致」档升级为 **8× 硬件 MSAA + FXAA 3.11 Extreme（8 步 21.5px 长边搜索 + 感知伽马亮度 + 边缘保护内部锐化 CAS）+ 16× 各向异性过滤**；「均衡」档升级为 **4× MSAA + FXAA 3.11**。
- **网页端与植被边缘平滑**：桌面 WebGL 2「精致」档启用 **2× MSAA + FXAA 3.11**；为林木枝叶、竹林、草丛着色器接入 **Alpha-to-Coverage（A2C）** 与各向异性过滤，消除树冠与蕨类边缘锯齿闪烁。
- **安卓端零崩溃安全策略**：移动端继续保持 GLES 3.0 安全管线（关闭硬件 MSAA 以避免 FBO 切换闪退），兼容全部机型流畅游玩。

## 全平台下载与校验清单

> [!NOTE]
> - **Windows 电脑版**：下载压缩包后完整解压至同一目录（保留 `TouhouTravel.exe` 与 `TouhouTravel.pck` 同级），双击即可运行；内置完整红美铃等角色资源包。
> - **Android 安装说明**：通用包与 ARM64 小包均采用原并行版官方签名（`io.github.chengtaoqu97.touhoutravel.parallel`，`versionCode 550`），直接覆盖安装保留全部存档。

| 平台 | 安装包 | 大小 | SHA-256 |
| --- | --- | ---: | --- |
| **Web 网页版** | [立即在线游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=550) | — | GitHub Pages (`?v=550`) |
| **Windows x64** | [TouhouTravel-v0.55.0-Windows-x64.zip](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.0/TouhouTravel-v0.55.0-Windows-x64.zip) | 202 MB | `0be7093c530218cf173481ec5a910c5caf08a48e8ed58016e845122e7c15c4ea` |
| **Android 通用包** | [TouhouTravel-v0.55.0-Parallel.apk](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.0/TouhouTravel-v0.55.0-Parallel.apk) | 249 MB | `562ecf363cf7d171913f51f901c90c40e4c81915493039a4277dc33ffc6129e1` |
| **Android ARM64 小包** | [TouhouTravel-v0.55.0-ARM64.apk](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.0/TouhouTravel-v0.55.0-ARM64.apk) | 200 MB | `fcebf8a7ce328ec35976195eed925f332e69ac274c0d372917829122366a314f` |
