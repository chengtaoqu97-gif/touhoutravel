# Higgsfield Audio 替换指南与东方 Project 风格 Prompt 清单

本游戏（**v0.38.0 · 幻想音律**）已内置使用 `FluidR3_GM.sf2` 实采样音源 + 多层街机 FM/滤波拟音工艺制作的 **36 项东方风格音效** 与 **7 首 ZUN / Edirol SD-90 配器风格循环配乐**。

如果你希望用 **Higgsfield Audio**（`Seed Audio 1.5` 制作音效 / `Sonilo Music` 制作配乐）进一步升级或替换任意音频，只需按下方文件名生成音频，放进同一个文件夹，然后运行一行命令即可自动完成裁静音、响度标准化、44.1 kHz 立体声 OGG Vorbis 转码与目录替换：

```bash
python3 tools/import_higgsfield_audio.py /path/to/your_higgsfield_downloads
/home/antigravity/.local/bin/godot --headless --path godot --quit -e
```

> [!TIP]
> 无需一次性全部替换——脚本按文件名 ID 逐个匹配，只覆盖你提供的文件。替换后重新跑 `tests/audio_smoke.gd` 与 `tests/v38_touhou_audio.gd` 即可校验时长与循环标记。

---

## 一、背景音乐 BGM（`godot/audio/*.ogg`，全部 `loop=true`）

推荐使用 **Higgsfield Audio / Sonilo Music** 生成。**前 3 首与神社太鼓音游谱面锁定 BPM 和总拍数，替换时请严格保持时长一致。**

| 文件名 | 时长 / BPM | 场景 | Higgsfield Audio Prompt (English) |
| --- | --- | --- | --- |
| `summer_wind_letters.ogg` | **61.277 s** · 94 BPM (96 beats) | 幻想乡野外探索 / 音游曲 1 | `Seamless looping Touhou Project style gentle summer exploration BGM, 94 BPM, D major pentatonic, bright acoustic concert flute melody over flowing grand piano and harp arpeggios, warm string ensemble pad, delicate glockenspiel sparkles, light shaker rhythm, Edirol SD-90 retro Japanese doujin game aesthetic, nostalgic shrine breeze atmosphere, clean loop ending, no vocals` |
| `cirno_battle.ogg` | **26.667 s** · 144 BPM (64 beats) | 琪露诺 Boss 战 / 音游曲 2 | `Seamless looping Touhou Project EoSD style energetic ice fairy boss battle BGM, 144 BPM, D harmonic minor, bold ZUNpet trumpet lead melody, frantic 16th-note bright piano ostinato, sparkling celesta and glockenspiel ice chimes, punchy octave bass, driving Japanese arcade rock drums, playful yet intense danmaku shmup energy, Roland SD-90 timbre, no vocals` |
| `rumia_battle.ogg` | **30.476 s** · 126 BPM (64 beats) | 露米娅 Boss 战 / 音游曲 3 | `Seamless looping Touhou Project nocturnal stage boss BGM, 126 BPM, E harmonic minor, gothic baroque harpsichord rapid arpeggios, haunting oboe and romantic trumpet lead, dark sweeping string ensemble, moonlit harp flourishes, walking electric bass, crisp arcade drums, mysterious twilight lakeside atmosphere, Edirol SD-90 style, no vocals` |
| `meiling_battle.ogg` | **27.042 s** · 142 BPM (64 beats) | 红美铃 Boss 战 | `Seamless looping Touhou Project Chinese-inspired gatekeeper boss battle BGM, 142 BPM, B minor / D pentatonic, soaring bamboo dizi flute and heroic ZUNpet trumpet chorus, rapid koto flourishes, expressive strings, punchy taiko accents layered with driving rock drums, vibrant Scarlet Devil Mansion courtyard energy, no vocals` |
| `aya_battle.ogg` | **24.615 s** · 156 BPM (64 beats) | 射命丸文 Boss 战 | `Seamless looping Touhou Project Mountain of Faith style high-speed tengu wind boss battle BGM, 156 BPM, A minor, blistering shakuhachi and heroic trumpet unison melody, frantic 16th-note bright piano riffs, taiko percussion with rapid arcade rock drums, exhilarating high-altitude gale speed, Edirol SD-90 timbre, no vocals` |
| `scarlet_mansion.ogg` | **33.103 s** · 116 BPM (64 beats) | 红魔馆大厅 / 宴会厅 | `Seamless looping Touhou Project Scarlet Devil Mansion gothic chamber BGM, 116 BPM, G minor, elegant baroque harpsichord ostinato, stately church pipe organ chords, velvety string ensemble melody, sparkling celesta highlights, subtle timpani rolls, ornate crimson vampire manor atmosphere, Edirol SD-90 style, no vocals` |
| `patchouli_battle.ogg` | **27.826 s** · 138 BPM (64 beats) | 帕秋莉大图书馆 Boss 战 | `Seamless looping Touhou Project Voile Magic Library boss battle BGM, 138 BPM, C# minor, dramatic gothic pipe organ and frantic harpsichord arpeggios, expressive romantic trumpet and orchestral strings dual melody, thunderous timpani and tight arcade rock drums, five-element arcane duel tension, Edirol SD-90 sound, no vocals` |

---

## 二、音效 SFX（`godot/audio/sfx/*.ogg`）

推荐使用 **Higgsfield Audio / Seed Audio 1.5** 生成（单声道或立体声均可，导入器会自动转为 44.1 kHz 立体声 OGG）。除标注 `LOOP` 外其余均为单次触发音效（无音乐、无混响过长拖尾）。

### A. 核心弹幕与战斗

| ID | 时长 | 对应东方经典 | Higgsfield Audio Prompt (English) |
| --- | --- | --- | --- |
| `shoot` | 0.09s | `se_plst00` | `Crisp rapid-fire magic star bullet shot SFX, Japanese arcade danmaku shmup style, quick bright FM chirp transient with tiny crystalline sparkle, very short 85ms, ear-friendly soft top end, no reverb, no music` |
| `hit` | 0.08s | `se_damage00` | `Tight punchy danmaku enemy hit impact SFX, damped mid-low arcade thud with crisp tiny tick, 80ms dry transient, classic Japanese bullet hell shooter feel, no music` |
| `hit_low` | 0.10s | `se_damage01` | `Urgent low-HP boss damage hit SFX, sharp metallic crunch with bright high ping overtone, crisp 95ms arcade shooter feedback, no music` |
| `graze` | 0.07s | `se_graze` | `Touhou style bullet graze spark SFX, razor-crisp electrostatic hiss zip with tiny upward crystal micro-ping, 65ms ultra-snappy high-frequency tick, dry, no music` |
| `pickup` | 0.25s | `se_item00` | `Bright arcade item pickup chime SFX, sparkling two-note ascending fifth glockenspiel celesta ding, clean magical shimmer, classic Japanese shmup reward sound, 240ms, no music` |
| `pichuun` | 0.80s | `se_pldead00` | `Iconic Touhou style player miss pichuun SFX, sharp glass crack impact followed by resonant pitch-falling arcade whine from high to low with subtle vibrato, sub-bass shockwave thump and crystalline scatter tail, dramatic bullet hell hit, 0.8s, no music` |
| `spell_declare` | 0.75s | `se_cat00` | `Dramatic anime danmaku spell card declaration SFX, brief reverse air suction leading into a grand gong, brass chord stab, tubular bell ring and sweeping energy whoosh, crisp theatrical boss spell announcement, 0.75s, no music` |
| `charge` | 1.45s | `se_ch00` | `Magical energy charging swell SFX for anime spell beam, rising swirling arcane wind, ascending string and brass harmonic tension with accelerating sparkling chimes, building to climax, 1.45s, no music` |
| `spark` | 3.25s | `se_nep00` | `Massive iconic Master Spark laser cannon blast SFX, explosive sub-bass detonation followed by roaring multi-layered plasma rainbow beam cannon rumble, glittering crystalline star harmonics cascading over full energy discharge, epic arcade spell card climax, 3.25s, no music` |
| `laser` | 2.40s **LOOP** | `se_lazer00` | `Seamless looping continuous magical arcane laser beam hum SFX, steady warm resonant harmonic fifth plasma shimmer with gentle pulsing energy hiss, no abrupt onset or decay, 2.4s clean loop, no music` |
| `laser_stop` | 0.18s | — | `Quick magical laser beam shutdown SFX, brief downward energy drop with soft air hiss closure, 180ms, no music` |
| `danmaku` | 0.13s | `se_tan00` | `Classic Touhou enemy danmaku bullet-ring fire blip SFX, crisp percussive crystalline pop with subtle descending pitch chirp, light non-fatiguing 125ms, no music` |

### B. 技能、符卡与 Boss 事件

| ID | 时长 | 对应东方经典 | Higgsfield Audio Prompt (English) |
| --- | --- | --- | --- |
| `ice` | 0.40s | `se_kira00` / `se_msl` | `Frost crystal ice shard volley cast SFX, shimmering celesta bell cluster with crisp frozen crackle and chilly air glint, bright anime ice magic, 0.4s, no music` |
| `shatter` | 0.38s | — | `Crisp shattering ice crystals SFX, sharp frozen snap bursting into tiny tinkling glass shard sprinkles and cold mist, 0.38s, no music` |
| `moon` | 0.48s | — | `Mysterious dark moonlight orb cast SFX, eerie minor-ninth harp pluck over hollow nocturnal swirling wind whoosh, magical darkness feel, 0.48s, no music` |
| `wind` | 0.42s | `se_slash` | `Tengu maple leaf wind blade slice SFX, razor whip-crack air slash with airy bamboo shakuhachi flute glint and crisp gust flutter, 0.42s, no music` |
| `rainbow` | 1.22s | — | `Colorful martial-arts rainbow danmaku rush SFX, rapid ascending-descending Chinese pentatonic harp and glockenspiel sparkle cascade with crisp qi-burst whooshes, 1.2s, no music` |
| `book` | 0.46s | — | `Arcane library grimoire spell cast SFX, crisp parchment page flip followed by sparkling harpsichord and celesta magic arpeggio, 0.46s, no music` |
| `book_cycle` | 0.16s | — | `Tactile spell book page flip SFX, soft crisp paper rustle with tiny delicate bell tick, 160ms, no music` |
| `potion` | 0.40s | — | `Alchemy potion bottle throw SFX, tiny glass cork pop, brisk air whoosh, and sparkling crystalline burst chime, 0.4s, no music` |
| `heal` | 0.65s | `se_extend` | `Uplifting Touhou extend/heal recovery chime SFX, sparkling ascending major-ninth glockenspiel and harp arpeggio with warm sacred bell tail, 0.65s, no music` |
| `break` | 0.86s | `se_enep02` | `Spell card barrier break victory SFX, resonant taiko boom and shattering glass burst followed by triumphant ascending star-bell cascade, 0.86s, no music` |
| `retreat` | 0.32s | `se_enep00` | `Snappy fairy enemy defeat pop SFX, quick bright descending arcade puff pop with delicate sparkle tail, 0.32s, no music` |
| `defeat` | 1.48s | `se_enep01` | `Epic anime shmup boss defeat explosion SFX, reverberant double sub-bass detonation, sweeping energy shockwave, crash cymbal and triumphant tubular bell shimmer tail, 1.48s, no music` |

### C. 神社、探索、移动、环境与 UI

| ID | 时长 | 对应东方经典 | Higgsfield Audio Prompt (English) |
| --- | --- | --- | --- |
| `shrine_activate` | 1.18s | — | `Sacred Shinto teleport magic circle activation SFX, resonant bronze tubular bell strike with ascending Japanese pentatonic koto and harp glissando shimmer, 1.18s, no music` |
| `shrine_warp` | 0.72s | `se_warpl` | `Spatial fold magic teleport warp SFX, swirling crystalline bandpass whoosh sweeping upward with ethereal chime chord, 0.72s, no music` |
| `bell` | 1.50s | — | `Traditional Shinto shrine suzu brass bell shake followed by warm resonant bronze temple bell overtone decay, crisp authentic Japanese shrine foley, 1.5s, no music` |
| `coin` | 0.50s | — | `Japanese 5-yen coin toss into wooden saisen offering box SFX, crisp hollow wood clatter, metallic coin ring and tiny lucky sparkle chime, 0.5s, no music` |
| `shutter` | 0.24s | — | `Vintage mechanical SLR camera shutter click SFX, crisp mirror slap and dual curtain snap with faint tiny flash capacitor whine, Aya Shameimaru tengu camera feel, 240ms, no music` |
| `water` | 0.48s | `se_water` | `Clean lakeside water plunge splash SFX, resonant liquid plop followed by crisp sparkling spray and gentle rising bubble pops, 0.48s, no music` |
| `broom_mount` | 0.48s | — | `Magical flying broom summon and takeoff SFX, bright ascending harp star-wand flourish layered with brisk breezy air whoosh, 0.48s, no music` |
| `ui_ok` | 0.16s | `se_ok00` | `Crisp warm Touhou menu confirm chime SFX, quick two-note wooden-bell click ding, clean gentle resonance, 160ms, no music` |
| `ui_select` | 0.09s | `se_select00` | `Soft lacquer woodblock menu cursor tick SFX, subtle crisp 85ms UI navigation blip, gentle and tactile, no music` |
| `ui_cancel` | 0.16s | `se_cancel00` | `Gentle descending two-note soft bell menu cancel SFX, classic Japanese RPG/shmup back tone, 160ms, no music` |
| `broom_wind` | 3.20s **LOOP** | — | `Seamless looping silky high-altitude wind rush ambience while flying on a broom, gentle stereo air breeze swaying smoothly without harsh hiss, 3.2s clean loop, no music` |
| `underwater` | 3.60s **LOOP** | — | `Seamless looping calm muffled underwater lake current ambience with low-pass water rumble and sparse gentle rising bubble pops, 3.6s clean loop, no music` |
