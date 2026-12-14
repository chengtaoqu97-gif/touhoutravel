# Android 导出

v0.21.5 提供 Godot 原生 Android 安装包。原生版包含独立触屏界面，游戏可离线运行，存档保存在应用本地。早期网页封装版的 WebView 存档需要另行迁移。

Android 使用 OpenGL ES 3.0。加载页先绘制两帧，再读取世界，场景组装阶段暂停 3D 渲染。首次绘制使用轻量档，帧率稳定后自动恢复均衡档。

预设 `Android Parallel` 可覆盖 v0.21.3 并行版，使用独立包名  io.github.chengtaoqu97.touhoutravel.parallel，名称为「幻想乡巡游 · 并行版」。使用标准预设做原版覆盖更新时需使用 v0.21.0 同一签名。

1. 安装 Godot 4.6.3、同版本 Android 导出模板、JDK 17 或更新版本，以及 Android SDK Build Tools 35.0.0 或更新版本。将 Java 与 SDK 路径填入 Godot 编辑器设置。
2. 若要打包魔理莎，将获得许可的模型移入 `godot/rider/local_assets/`。GLB 内嵌贴图推荐使用 ASCII 文件名，确保 APK 归档条目能够通过签名和安装校验。运行飞行回归测试确认模型。
3. 在仓库根目录用 `godot --headless --path godot --script "$PWD/android/check_mesh.gd" -- --native-ui` 验证彩色网格上传。修改野外模型后，运行 `godot --headless --path godot --script "$PWD/android/bake_wild.gd"` 更新已提交的安卓网格资源。
4. 从仓库根目录运行 `godot --headless --path godot --export-release 'Android Parallel' /绝对路径/TouhouTravel-unsigned.apk`。
5. 运行 `python3 android/compact_gles.py /绝对路径/TouhouTravel-unsigned.apk compact.apk` 限制旧版 GLES 链接器统计的 uniform 数组长度。仅支持当前 Godot 4.6.3 原生模板。用 `zipalign -P 16 -f 4 compact.apk aligned.apk` 对齐，再通过 `apksigner` 签名和验证。发布更新时沿用签名密钥并增加导出预设的版本号。

`build_apk.sh` 仍可生成 v0.12.1 的 WebView 封装版，供需要该版本的开发者使用。
