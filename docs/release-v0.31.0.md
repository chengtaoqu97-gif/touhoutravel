# v0.31.0 · 灵动幻想乡（Aster Motion 动作与表演层）

- **集成 `godot-aster-motion` 纯 GDScript 核心动作模块**（`godot/addons/aster_motion/`，MIT 许可）。不依赖 Vulkan 或 Forward+，与 Godot 4.6.3 Compatibility 渲染器、网页 WebGL 2 与 Android GLES 3.0 完全兼容。
- **魔理莎呼吸、待机、步态缓冲与手部表现升级**：
  - 接入 `BreathCycle` 动态呼吸节律，疾跑、跳跃、高速扫帚飞行与施法后呼吸频率自然升高并在静止时逐步平复，配合颈部与双肩反向补偿保持视线稳定。
  - 地面静止时平滑过渡到 `RestPerformance` 39.4 秒自然待机重心与环顾微动（红魔馆第三人称漫步同样生效），起步、跳跃或施法瞬间无跳变退让。
  - 接入 `FootSupport` 双足承重转移与落地／急停缓冲、`MotionDigits` 地面空闲手指自然递进弯曲级联、`PoseTransition.smootherstep` 五次平滑切换，以及 `ExpressiveGaze` 视线微动与待机眼动同步（保留原 5 秒眨眼周期）。
- **Boss / NPC 统一动作与表演层**（`godot/scripts/player/aster_actor.gd`）：
  - **射命丸文**：绑定双侧五指 `MotionDigits` 自然放松与 `eye.L`／`eye.R` 眼球骨追踪，悬停待机接入呼吸与自然环顾。
  - **琪露诺**：绑定完整 54 骨骼 `SkeletonContract` 与 `MotionRetarget`（供后续新角色跨骨架动作复用）、双侧五指自然放松与 `左目`／`右目` 眼球追踪，保留全部六阶段弹幕动作曲线。
  - **露米娅与红美铃**：露米娅雾之湖南岸待机交谈、红美铃正门待机／打盹均接入 `BreathCycle` 与 `RestPerformance`。
- **完整兼容原有存档、日程与玩法**：保留 v0.30.0 角色日程、200 P 灵力规则、红魔馆室内第三人称与全部原有存档。
- 安卓并行包预设版本码升至 **310**，包名不变；正式安装包仍需原并行发行证书签名覆盖安装。

非官方非商业二创。原作：ZUN／上海爱丽丝幻乐团。`godot-aster-motion` 依据 MIT 许可证集成，素材许可见 [THIRD_PARTY.md](../THIRD_PARTY.md)。
