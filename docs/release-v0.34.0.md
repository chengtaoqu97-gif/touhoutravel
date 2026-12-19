# v0.34.0 · 绘卷同调：UI 风格统一、四技能上限与 Android 高画质稳定修复

基于 Godot **4.6.3**（GL Compatibility · WebGL 2 / Android GLES 3.0）。继续保留原有存档与红美铃 3D 骨骼模型（仅合入获准的 Web / Android 游戏包，源码仓库保持零私有模型与私钥文件）。

## 更新内容

### 1. 全面统一触控按键与藏书栏 UI 风格
- 新增 9 枚与各套皮肤像素级一致的定制图标（`godot/ui/themes/{note,stg,wa}/{wind,rainbow,seat}.png` 及对应 Web `.webp` 资源）：
  - **手账 (`note`)**：奶油纸底 + 手绘墨线圆环 + 「疾风」「华彩」「横坐」手写风格图标。
  - **原作 (`stg`)**：半透明青灰圆盘 + 柔白描边 + 暗边白字。
  - **和风 (`wa`)**：与光符同规格的和纸朱框符札（「风符」「彩符」）以及木纹圆形「坐」键。
- 移除原本与主题格格不入的暗金圆徽 SVG 覆盖（仅「经典」皮肤保留原 `rainbow.svg` / `wind.svg`），统一 `wind` / `rainbow` 尺寸为标准技能键规格，`seat`（横坐）改为图标按键置于「扫帚」左侧。
- 重绘室外（`outdoor.gd`）与馆内／网页藏书快捷栏（`.combat-folio`），按当前皮肤切换配色与边框，下移避开魔理莎头部位置，移动端移除桌面键位前缀（`K` / `U` → `施放` / `换书`）。

### 2. 技能最多同时携带 4 个（超出须前往传送点更换）
- `FlightInventory` 新增 `MAX_EQUIPPED_SKILLS = 4` 与 `SKILL_IDS`：默认携带「激光」「极限火花」（2/4）；新领悟的第 3、4 个技能自动装备，第 5、6 个自动放入后备栏并提示玩家前往已激活的传送魔法阵更换。
- 旧存档恢复时自动调用 `enforce_skill_limit()` 将超过 4 个的装备裁剪至 4 个，确保不突破上限。
- `world.gd` 的 `toggle_skill` 对全部技能统一校验已激活魔法阵与 4/4 上限；魔法阵整备面板（原生与 Web `flight-panel-v34.0.js`）实时显示 `已携带 X/4`，已满时锁定多余技能的装备按钮。
- 触控技能圆弧升级为动态 `_layout_skill_arc()`，将当前携带的最多 4 个技能整齐排布于射击键周围弧线。

### 3. 进一步消除 Android 切换高画质闪退根因
- 在 **Android GLES 3.0** 运行路径（`day_lighting.gd`、`world.gd`）：
  - 永久固定阴影滤波质量为 `SHADOW_QUALITY_HARD`，运行时绝不调用 `directional_shadow_atlas_set_size()` 或切至 `SHADOW_QUALITY_SOFT_LOW`（消除中帧 PCF 着色器同步重编译与阴影 FBO 重建闪退）。
  - Android 端 `genso_visual_quality` 封顶为 `[0.82, 0.50, 0.0]`，避开高开销移动分支，同时保留 精致 > 均衡 > 流畅 的清晰阶梯；`advance()` 内二次保护禁止边缘补光灯重新开启。
  - 新增 `android_safe_scale()` 对 Android 3D 渲染比例按档位安全封顶（精致最高 `900×1920` / `0.85`、均衡 `800×1680` / `0.75`、流畅 `680×1280` / `0.65`），并通过 `call_deferred("_apply_deferred_render_scale")` 将 `scaling_3d_scale` 的 FBO 调整延迟至帧边界执行，避免在设置按钮点击回调内同步重建渲染缓冲导致闪退。

## 回归验证与已知限制
- 已在 Godot 4.6.3（headless / Compatibility）通过全部回归测试（含新增 `tests/v34_fixes.gd`、`v33_fixes.gd`、`visual_budget.gd`、`visual_native.gd -- --native-ui`、`meiling_ui.gd`、`scarlet_android_hud.gd -- --native-ui`、`patchouli.gd` 等）以及 `node --check` / `tests/visual_canvas.cjs`。
- 红美铃模型已通过 `verify_meiling_pck.gd` 与 APK zip 校验。
- 注：本环境无物理 Android 真机；本次已消除已知 GLES 3.0 着色器重编译、阴影图集重建、大尺寸 FBO 分配与按钮回调同步改分辨率四项高危触发路径。若个别机型仍出现闪退，欢迎提供机型／GPU 或 logcat 信息继续定位。
