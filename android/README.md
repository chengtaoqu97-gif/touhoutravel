# Android 导出

v0.21.5 提供 Godot 原生 Android 安装包。原生版包含独立触屏界面，游戏可离线运行，存档保存在应用本地。早期网页封装版的 WebView 存档需要另行迁移。

Android 使用 OpenGL ES 3.0。加载页先绘制两帧，再读取世界，场景组装阶段暂停 3D 渲染。首次绘制使用轻量档，帧率稳定后自动恢复均衡档。

预设 `Android Parallel` 可覆盖 v0.21.3 并行版，使用独立包名  io.github.chengtaoqu97.touhoutravel.parallel，名称为「幻想乡巡游 · 并行版」。使用标准预设做原版覆盖更新时需使用 v0.21.0 同一签名。

1. 安装 Godot 4.6.3、同版本 Android 导出模板、JDK 17 或更新版本，以及 Android SDK Build Tools 35.0.0 或更新版本。将 Java 与 SDK 路径填入 Godot 编辑器设置。
2. 若要打包魔理莎，将获得许可的模型移入 `godot/rider/local_assets/`。GLB 内嵌贴图推荐使用 ASCII 文件名，确保 APK 归档条目能够通过签名和安装校验。运行飞行回归测试确认模型。
3. 在仓库根目录用 `godot --headless --path godot --script "$PWD/android/check_mesh.gd" -- --native-ui` 验证彩色网格上传。修改野外模型后，运行 `godot --headless --path godot --script "$PWD/android/bake_wild.gd"` 更新已提交的安卓网格资源。
4. 从仓库根目录运行 `godot --headless --path godot --export-release 'Android Parallel' /绝对路径/TouhouTravel-unsigned.apk`。
5. 运行 `python3 android/compact_gles.py /绝对路径/TouhouTravel-unsigned.apk compact.apk` 限制旧版 GLES 链接器统计的 uniform 数组长度。仅支持当前 Godot 4.6.3 原生模板。并行版使用下方的兼容签名流程。发布更新时沿用签名密钥并增加导出预设的版本号。

`build_apk.sh` 仍可生成 v0.12.1 的 WebView 封装版，供需要该版本的开发者使用。

## 并行版安装兼容封装

使用 JDK 17+ 和官方 Build Tools 35 的 apksigner、zipalign。密钥放在仓库外，以环境变量 ANDROID_KEYSTORE_PASSWORD 传入密码。先完成资源补齐、GLES 处理和 ABI 拆分，再分别执行下列命令。输出文件必须尚不存在。

```bash
bash android/compat_sign.sh compact.apk /private/release.p12 Parallel.apk
bash android/compat_sign.sh arm64.apk /private/release.p12 ARM64.apk
```

脚本把 META-INF/MANIFEST.MF、CERT.SF、CERT.RSA 放在最前面，重新对齐，通过 Android SDK 的 apksig 保留 JAR 签名并对最终归档生成 v2 签名。签名后不能再修改 APK。最后用 apksigner 指定最低验证 API 23 强制检查 v1，同时验证 v2、原证书、16 KB 对齐和 JarInputStream 顺序验签。应用最低安装版本仍是 API 24。
