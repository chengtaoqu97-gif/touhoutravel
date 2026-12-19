# v0.32.0 · 绯红飞翔：红美铃回归、馆内飞行与华丽弹幕升级

- **恢复红美铃 3D 骨骼模型（Web 游戏包）**：
  - 说明：依据 `.gitignore` 与第三方模型许可要求，红美铃转换模型（`boss/meiling/meiling.glb`、`.import` 及 `.godot/imported/meiling.glb-*.scn`）不随公开源码仓库分发，仅注入获准的 Web 发布游戏包。v0.31.0 从纯净源码导出时遗漏了该资源，导致回退到占位模型。
  - v0.32.0 导出流程已从 `v30.0` 游戏包完整合入红美铃 `.scn` 与 `.import`（MD5 与 GDPC v3 目录校验通过），并在 Godot 4.6.3 `--main-pack` 下实测加载出完整骨骼、材质与表情，同时保持 `main` 源码仓库零私有模型文件。
- **红魔馆室内魔理莎与室外完全一致 + 开放馆内扫帚飞行**：
  - 直接沿用室外同源角色外观、扫帚模型（`marisa_broom.glb`）、金色尾迹（`BroomGoldTrail`）、召唤光环／星尘、分层配置、ACES 色调映射、`paint_curve.tres` 色彩曲线、HDR 泛光、补光亮度、视野（FOV 69°）、肩后距离（4.35 m）及步行／疾跑／跳跃物理参数。
  - 开放门厅、不动的大图书馆与宴会礼厅全区域 3D 扫帚飞行：支持 `R` 上下扫帚、`Space`/`Q` 升降、`C` 切换横坐／跨坐、`Shift` 加速、`V` 切换第一／第三人称与镜头距离调节；同步打通桌面键鼠、Web 触控与 Android 原生 HUD（含 `seat` 与 `camera_distance` 命令）。
  - 帕秋莉战中角色受击核心改用 `visit.core_position()`，精确适配飞行与步行两种姿态。
- **帕秋莉六阶段 3D 元素弹幕与双重魔法阵全面升级**：
  - `orb_pool.gd` 扩大敌弹池至 **1600**、玩家室内弹池至 **320**，拉长立体光带尾迹并加入节奏脉动；`voile_ink.gdshader` 强化 HDR 晶体高光、棱镜菲涅尔边缘、双刻环与高亮拖尾。
  - 六阶段符卡（火／水／木／月／日／贤者之石）全面加密立体层次，同时保留公平的避弹空隙与原有 Difficulty 3 可通关平衡性。
  - 魔法阵几何实例上限升至 **520**，新增反向旋转内环、六芒星、外环元素卫星连线与地面旋转符文阵。
- **全套玩家攻击特效华丽升级（Godot 4.6.3 Compatibility 零单弹动态灯）**：
  - **普通星弹／命中反馈**：拉长星弹棱镜尾迹、增强命中火花密度与 8 芒星爆／双色冲击波环（`combat_pool.gd`、`rainbow_rush.gdshader`、`pool_sprite.gdshaderinc`）。
  - **极限火花／激光**：冲击波环由 7 扩至 **11**、聚气星尘由 32 扩至 **56**，激光阶段显示迷你八卦炉法阵；核心光束加入高频谐波脉冲，外层升级三股彩虹螺旋与电弧细丝（`spell_visuals.gd`、`spell_core.gdshader`、`spell_column.gdshader`）。
  - **华彩乱战**：拉长七彩尾迹并触发命中星爆（`rainbow_rush.gd`）。
  - **疾风红叶刃**：容量由 32 扩至 **48**，双层月牙风刃残影、旋转风涡环、更密枫叶轨迹及命中星爆（`maple_gale.gd`、`maple_gale.gdshader`）。
  - **水镜针／月光弹／15 本魔导藏书**：强化冰晶切面与青色电弧边缘、月光彗星长尾与紫银光晕，并触发命中闪光；藏书池升至 **128**（保留全部原波次、弹道数与伤害数值）。
- **版本与 Android 签名说明**：
  - `godot/project.godot` 升至 **0.32.0**，`export_presets.cfg` Android 并行版升至 **320 / 0.32.0**。
  - 注意：本次收到的 `TouhouTravel-Parallel-signing-certificate.pem` 仅包含 X.509 **公钥证书**（`BEGIN CERTIFICATE`），不包含私钥或 `.keystore`／`.jks`，因此未生成不匹配签名的 APK，以防止覆盖安装失败或存档丢失。

非官方非商业二创。原作：ZUN／上海爱丽丝幻乐团。`godot-aster-motion` 依据 MIT 许可证集成，红美铃模型许可及素材来源见 [THIRD_PARTY.md](../THIRD_PARTY.md)。
