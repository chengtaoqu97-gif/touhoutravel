# v0.55.1 · 清影明眸

[网页游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=551) · [Windows 电脑版 (.exe)](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.1/TouhouTravel-v0.55.1-Windows-x64.zip) · [安卓通用包 APK](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.1/TouhouTravel-v0.55.1-Parallel.apk) · [安卓 ARM64 小包](https://github.com/chengtaoqu97-gif/touhoutravel/releases/download/v0.55.1/TouhouTravel-v0.55.1-ARM64.apk)

### 魔理莎的表情

- 修复在部分显卡上眨眼、单眼笑和闭眼大笑时整张脸变黑的问题。闭眼时保留原有情绪，睁眼后直接恢复，避免眼睑变形叠加。
- 调整眼神、嘴型与腮红的过渡速度。对话中加入短暂停顿，高速飞行时双眼自然眯起。淡化远处的腮红细纹，减少闪点。

| 单眼笑 | 开心 |
| --- | --- |
| ![单眼笑](v0551/wink.png) | ![开心](v0551/laugh.png) |

上图为 Godot 内的角色近景测试，使用固定机位和灯光。

### 画面清晰度

- Windows 从主菜单进入后使用桌面渲染策略。1080p 精致档请求 8× MSAA，均衡档请求 4×，实际采样数受显卡支持限制。手动选择 4K 时下调多重采样开销。
- 手机和自动降档时采用轻量边缘过滤，保留发丝和帽檐轮廓。人间之里、命莲寺和永远亭的屋瓦、木板、石缝与竹节按画面像素过滤，减少远景闪烁。
- 桌面 1080p 均衡档保留原生分辨率。2400 × 1080 安卓屏幕的常规流畅档由 1280 × 576 提高至 1600 × 720。修复超宽屏进入红魔馆后重复缩放的问题。

### 稳定性和安装

- 对服装、饰品与头发贴图启用显存压缩，面部贴图保留原精度。合并同一帧的画质和尺寸变更，限制手机网页画布，降低旋转屏幕和切换画质的内存峰值。
- 手动流畅档、低内存保护和超大手机画布会跳过额外的边缘过滤。收到系统内存警告后，本次运行保持保护，建议关闭后台应用后重启游戏。
- 安卓并行版沿用原包名和签名，两个 APK 任选一个覆盖安装，无需卸载。Windows 请完整解压，保留同目录下的 EXE 与 PCK。
- 未在安卓真机复现玩家报告的闪退。若仍有闪退，请记录机型、画质档位、所在区域和闪退前的操作。
