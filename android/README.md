# Android 导出

Android 版将网页游戏和 Godot WebGL 资源打包至 APK。应用使用全屏 WebView，资源从 APK 内部读取，存档保存在应用本地。没有声明互联网权限。

1. 安装 Godot 4.6.3、同版本单线程 Web 导出模板、JDK 17 或更新版本、Android SDK Platform 35 与 Build Tools 35.0.0。
2. 在仓库根目录运行 `python3 build_web.py`。本地补充的第三方素材会随网页与 APK 导出，公开发布前应保留其适用许可。
3. 设置 `ANDROID_SDK_ROOT`、`TOUHOU_SIGNING_KEY`（PKCS12 或 JKS 密钥库路径）以及 `TOUHOU_SIGNING_PASSWORD_FILE`（密钥库密码文件路径）。默认别名为 `touhoutravel`，可用 `TOUHOU_SIGNING_ALIAS` 指定。
4. 运行 `android/build_apk.sh TouhouTravel-v0.12.1.apk`。构建包含 APK 签名与对齐校验。更新同一应用时沿用原签名密钥并增加 `AndroidManifest.xml` 的版本号。

APK 最低要求 Android 8.0（API 26）以及支持 WebGL 2 的 Android System WebView。设备的系统版本与 WebView 更新状况分别影响兼容性。
