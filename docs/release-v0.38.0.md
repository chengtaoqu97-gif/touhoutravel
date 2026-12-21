# v0.38.0 · 幻想音律

[在线游玩](https://chengtaoqu97-gif.github.io/touhoutravel/?v=380)

围绕 **东方 Project 街机声学与 ZUN / Edirol SD-90 配器风格** 对游戏音频进行全面重构，彻底告别单薄的单一振荡器「塑料/AI 味」音效，并同步补齐 Android 端缺失的全部音效与环境声。

## 1. 全新统一音效引擎（`TouhouSfx`）与 36 项东方风格音效
- 采用 **`FluidR3_GM.sf2` 实采样音源 + 多层街机 FM / 滤波拟音 + 立体声房间卷积混响** 制作，全部导出为 44.1 kHz 立体声 OGG Vorbis（总计仅 **835 KB**）。
- 16 路优先级声道池 + 频率节流 + 微音高随机化，确保连射星弹（`shoot`）绝不会淹没 `pichuun`、`spell_declare` 或 BGM。
- 核心弹幕与符卡全面重做：
  - **射击 / 命中 / 低血命中 / 擦弹 / 道具**：`shoot`（`se_plst00`）、`hit`（`se_damage00`）、`hit_low`（Boss 血量 ≤28% `se_damage01`）、`graze`（`se_graze`）、`pickup`（`se_item00`）。
  - **恋符「极限火花」与符卡宣言**：`spell_declare`（`se_cat00`）、`charge`（`se_ch00`）、`spark`（`se_nep00` 多层低频爆裂 + 彩虹等离子炮 + 钟琴星弹瀑布）、`laser`（无缝循环）与 `laser_stop`。
  - **受击 / 击破 / 符卡破除**：标志性 `pichuun`（`se_pldead00` ぴちゅーん！）、`retreat`（`se_enep00`）、`break`（`se_enep02`）、`defeat`（`se_enep01`）。
  - **技能独立音效**：`ice`、`shatter`、`moon`、`wind`、`rainbow`、`book`、`book_cycle`、`potion`、`heal`（`se_extend`）。
  - **探索、神社、飞行与潜水**：`shrine_activate`、`shrine_warp`、`bell`（神乐铃）、`coin`（赛钱箱）、`shutter`（天狗相机机械快门）、`water`（入水浪花 + 气泡）、`broom_mount`、`ui_ok`、`ui_select`、`ui_cancel`，以及无缝循环环境音 `broom_wind`（高空风声）与 `underwater`（水下潜流与气泡）。
- 网页端（`combat-v38.0.js` / `app-v38.0.js`）关闭旧版 `OscillatorNode` 合成蜂鸣，统一由 Godot 原生 `TouhouSfx` 播放，避免双声叠播。

## 2. 7 首 ZUN / Roland SD-90 风格循环配乐
全部使用 `FluidR3_GM.sf2` 渲染并在小节线做尾音回绕无缝循环（总计 **3.85 MB**）：
- **升级现有 3 首（严格锁定音游谱面 BPM / 时长）**：
  - `summer_wind_letters.ogg`（94 BPM / 61.277 s，保留原 `MELODY` 拍点对齐太鼓音游）
  - `cirno_battle.ogg`（144 BPM / 26.667 s，D 和声小调 ZUNpet 小号 + 16 分钢琴琶音）
  - `rumia_battle.ogg`（126 BPM / 30.476 s，E 和声小调大键琴 + 双簧管 + 夜色竖琴）
- **新增 4 首专属场景 / Boss 曲**：
  - `meiling_battle.ogg`（142 BPM，中国五声音阶竹笛 + ZUNpet + 古筝 + 太鼓）
  - `aya_battle.ogg`（156 BPM，高速天狗尺八 + ZUNpet + 急促钢琴）
  - `scarlet_mansion.ogg`（116 BPM，红魔馆大厅/宴会厅大键琴 + 管风琴 + 弦乐）
  - `patchouli_battle.ogg`（138 BPM，帕秋莉大图书馆管风琴 + 大键琴 + ZUNpet 对决）

## 3. Higgsfield Audio 无缝替换工作流
- 附带完整英文 Prompt 清单：[docs/higgsfield-audio-prompts.md](higgsfield-audio-prompts.md)
- 附带自动转码导入器：`python3 tools/import_higgsfield_audio.py <下载目录>`（自动裁静音、响度标准化、44.1 kHz OGG Vorbis 替换同名资源）。

## 校验说明
- 通过 `tests/audio_smoke.gd` 与新增 `tests/v38_touhou_audio.gd` 全量校验（36 项 SFX + 7 首 BGM 加载、时长、循环标记、声道池、静音、环境音切换与零报错）。
- 本次构建已完成签名与 16 KB 对齐校验，但云端无物理 Android GPU，真机听感与性能欢迎反馈。
