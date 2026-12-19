# v0.33.0 · 绯红流光：馆内精修、画质修复与自由缩放视角

基于 Godot **4.6.3**（GL Compatibility · WebGL 2 / Android GLES 3.0）。继续保留原有存档与红美铃 3D 骨骼模型（仅合入获准的 Web / Android 游戏包，源码仓库保持零私有模型与私钥文件）。

## 更新内容

### 1. 红魔馆内魔理莎深度一致性精修
- **修正馆内主光方向**：修复 `scarlet_visit.gd` 中 `DirectionalLight3D` 俯仰角为正导致光从地板下方逆射的问题，改为斜上方暖光（`-48°, -28°, 0°`，`#fff0dc`，能量 `1.05`）。
- **隔绝室外湖面反光污染**：新增全局着色器参数 `genso_indoor`（`hemisphere.gdshaderinc`），在馆内屏蔽雾之湖水岸青绿反射，并同步写入室内日照方向与昼夜权重，离馆及退出树时归零并刷新室外光照。
- **对齐色调映射与环境光**：室内环境与室外 ACES 参数对齐（`tonemap_exposure = 0.96`、`tonemap_white = 4.2`、`adjustment_saturation = 1.04`、`adjustment_contrast = 1.045`），门厅环境光由 `0.72` 调至 `0.44`，图书馆／宴会礼厅由 `0.76` 调至 `0.46`。
- **修复骑乘抬升与落地阴影**：馆内 `set_mounted()` 与召唤动画改为抬升 `rider` 与 `broom_pivot`（`SUMMON_RISE = 0.78`），避免坐姿陷入地面；飞行姿势速度缩放统一为 `flown * 1.25`；新增脚底柔和接触阴影圆盘（飞行时按向下射线自动贴合地面并随高度缩放）。

### 2. 精简符卡弹出动画
- 移除琪露诺解锁技（`ice`）与露米娅解锁技（`moon`）的符卡弹出动画，仅保留「极限火花」（`spark`）及 Boss 符卡特写。
- 缩短并收敛符卡条表现（原生端约 `1.02s`：进场 `0.12s`、停留 `0.74s`、淡出 `0.16s`，避免连续触发叠加；Web 端 `1.05s` / `1100ms` 自动收起），降低横条高度并增强背景通透度，减少视野遮挡。

### 3. 修复移动端／Android 切换高画质闪退
- 移动端／Android GLES 3.0 路径关闭全屏拷贝后处理（`film_finish.gdshader` / `edge_filter`）、`atmosphere.glow_enabled`（RGBA16F HDR 多级 Glow）、第三盏补光灯及室内 `environment.glow_enabled`，避免驱动在 FBO／辉光管线切换时崩溃。
- 阴影图集尺寸与软阴影质量仅在值变化时更新；`world.gd` 在手动切换画质时清除 `android_recovery`，并对渲染比例、`MSAA`（Android 固定关闭）和室内 `SubViewport`（上限 2560，仅在变化时重设尺寸）增加防抖与保护。

### 4. 原神风格自由镜头与双指缩放
- 室外与红魔馆内镜头距离范围扩展至 **`1.45 m – 8.5 m`**（网页滑动条同步更新），支持平滑阻尼缩放、旋转与轻微位移滞后。
- 平时探索采用居中构图，战斗或瞄准时平滑偏移至肩后；低角度自动抬高并压缩俯仰，极近距离自动隐藏头部模型防止穿模。
- 动态视野：步行 `64°` → 冲刺 `68.5°` → 飞行 `69.5°`（加速 `+6.5°`）。
- 手机原生端与 Web 触控端新增右半屏**双指捏合缩放**，桌面端支持**鼠标滚轮缩放**（室外与馆内通用）。

## 回归验证与已知限制
- 已在 Godot 4.6.3（headless / Compatibility）通过 14 项既有回归测试、`visual_budget.gd`、`visual_native.gd -- --native-ui` 与新增 `tests/v33_fixes.gd`，Web 脚本通过 `node --check` 与 `tests/visual_canvas.cjs`。
- 红美铃模型已通过 `verify_meiling_pck.gd` 与 `aster_motion_integration.gd` 校验。
- 注：本环境无物理 Android 真机，高画质闪退修复基于渲染管线根因消除与便携档位回归测试；真机 GPU 表现请在实际设备上覆盖安装后体验。
