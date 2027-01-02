#!/usr/bin/env bash
# Unified multi-platform release builder for 幻想乡巡游 (TouhouTravel).
# Builds and verifies ALL release targets together:
#   1. Windows PC x64 EXE + PCK (TouhouTravel-v<VER>-Windows-x64.zip)
#   2. Web chunked HTML5/WebGL2 build (dist/world/ + dist/assets/resources-v<VER>.json)
#   3. Android Parallel APK (signed & 16KB-aligned TouhouTravel-v<VER>-Parallel.apk)
#   4. Android ARM64 Native APK (signed & 16KB-aligned TouhouTravel-v<VER>-ARM64.apk)
#
# Optional env vars for injecting licensed Meiling assets (not kept in git main):
#   MEILING_PCK=/path/to/summer-v30.0.pck
#   MEILING_APK=/path/to/TouhouTravel-v0.30.0-Parallel.apk
#
# Usage:
#   VERSION=0.54.0 KEYSTORE=/path/to/release.p12 KEYSTORE_PASS=... \
#   MEILING_PCK=... MEILING_APK=... ./tools/build_release.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${VERSION:-$(grep -oP 'config/version="\K[^"]+' "$REPO_ROOT/godot/project.godot")}"
OUT_DIR="${OUT_DIR:-$REPO_ROOT/dist/release-v${VERSION}}"
ANDROID_SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/opt/android-sdk}}"
BUILD_TOOLS="${ANDROID_BUILD_TOOLS:-$ANDROID_SDK/build-tools/35.0.0}"
KEYSTORE="${KEYSTORE:-}"
KEYSTORE_PASS="${KEYSTORE_PASS:-${ANDROID_KEYSTORE_PASSWORD:-}}"
KEY_ALIAS="${KEY_ALIAS:-}"
MEILING_PCK="${MEILING_PCK:-}"
MEILING_APK="${MEILING_APK:-}"

mkdir -p "$OUT_DIR" "$REPO_ROOT/dist/windows"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "=== [1/5] Re-importing Godot 4.6.3 project ==="
godot --headless --path "$REPO_ROOT/godot" --import --quit

echo "=== [2/5] Exporting Windows Desktop x64 (.exe + .pck) ==="
WIN_STAGE="$WORK_DIR/win_stage"
mkdir -p "$WIN_STAGE"
godot --headless --path "$REPO_ROOT/godot" --export-release "Windows Desktop" "$WIN_STAGE/TouhouTravel.exe"
test -s "$WIN_STAGE/TouhouTravel.exe"
test -s "$WIN_STAGE/TouhouTravel.pck"
file "$WIN_STAGE/TouhouTravel.exe" | grep -q "PE32+"
if [[ -n "$MEILING_PCK" && -f "$MEILING_PCK" ]]; then
  echo "Injecting licensed Meiling assets into Windows TouhouTravel.pck..."
  python3 "$REPO_ROOT/tools/merge_meiling_pck.py" "$MEILING_PCK" "$WIN_STAGE/TouhouTravel.pck" "$WIN_STAGE/TouhouTravel.merged.pck"
  mv "$WIN_STAGE/TouhouTravel.merged.pck" "$WIN_STAGE/TouhouTravel.pck"
fi
if [[ -n "$MEILING_APK" && -f "$MEILING_APK" ]]; then
  unzip -p "$MEILING_APK" "assets/MEILING-CREDITS.txt" > "$WIN_STAGE/MEILING-CREDITS.txt" || true
fi
cp "$REPO_ROOT/LICENSE" "$REPO_ROOT/THIRD_PARTY.md" "$WIN_STAGE/"
cp -a "$REPO_ROOT/licenses" "$WIN_STAGE/"
cat > "$WIN_STAGE/README-Windows.txt" <<EOF
幻想乡巡游 (TouhouTravel) v${VERSION} - Windows x64 桌面版
====================================================

运行说明：
1. 请将压缩包内全部文件完整解压至同一文件夹（保持 TouhouTravel.exe 与 TouhouTravel.pck 同目录）。
2. 双击 TouhouTravel.exe 即可直接启动，无需安装额外运行库。
3. 推荐环境：Windows 10 / 11 (64位)，支持 OpenGL 3.3+ 显卡。
4. 画质与抗锯齿：桌面端「精致」画质默认开启全场景 PBR、全角色皮肤预积分 SSS + 非皮肤 NPR、
   线性颜色空间 + AgX Tonemapping + 多级 HDR Bloom、飞行径向模糊后处理，以及 8x MSAA + TAA + FXAA 3.11 + 16x 各向异性过滤，
   「均衡」画质开启 4x MSAA，可在游戏内设置面板自由调节画质档位与镜头视距。
5. 常用键位：
   - WASD 移动 / Shift 奔跑或冲刺 / Space 跳跃或上浮 / C 下降
   - B 或 Tab 召唤/收起扫帚飞行 / 左键 弹幕射击 / 右键或 Q 释放符卡
   - F / E 互动 / V 切换第一/第三人称 / 滚轮拉近拉远镜头 / M 打开地图
   - [ / ] 随时切换魔理沙表情（11种表情），\ 恢复自动动态表情（战斗/擦弹/受击/潜水/自拍联动）
EOF
WIN_ZIP="$OUT_DIR/TouhouTravel-v${VERSION}-Windows-x64.zip"
rm -f "$WIN_ZIP"
(cd "$WIN_STAGE" && zip -q -r "$WIN_ZIP" .)
cp "$WIN_STAGE/TouhouTravel.exe" "$WIN_STAGE/TouhouTravel.pck" "$REPO_ROOT/dist/windows/"
echo "Windows x64 package ready: $WIN_ZIP ($(du -h "$WIN_ZIP" | cut -f1))"

echo "=== [3/5] Exporting Web build ==="
WEB_TMP="$WORK_DIR/web_export"
mkdir -p "$WEB_TMP" "$REPO_ROOT/dist/world"
godot --headless --path "$REPO_ROOT/godot" --export-release "Web" "$WEB_TMP/game.html"
WEB_PCK="$WEB_TMP/game.pck"
if [[ -n "$MEILING_PCK" && -f "$MEILING_PCK" ]]; then
  echo "Injecting licensed Meiling assets into Web PCK..."
  python3 "$REPO_ROOT/tools/merge_meiling_pck.py" "$MEILING_PCK" "$WEB_PCK" "$WEB_TMP/game.merged.pck"
  WEB_PCK="$WEB_TMP/game.merged.pck"
fi
python3 - "$REPO_ROOT" "$WEB_TMP" "$WEB_PCK" << 'PYEOF'
import shutil, sys
from pathlib import Path
repo = Path(sys.argv[1])
target = Path(sys.argv[2])
pck_path = Path(sys.argv[3])
sys.path.insert(0, str(repo))
from web_chunks import ENGINE, split_assets

world = repo / "dist" / "world"
world.mkdir(parents=True, exist_ok=True)
loader = (target / "game.js").read_text()
orig1 = "return fetch(file).then(function (response) {"
assert loader.count(orig1) == 1, "Unexpected Godot loader fetch pattern"
loader = loader.replace(orig1, "return window.gensoAsset(file).then(function (response) {")
orig2 = "onloadprogress(reader, controller).then(function () {"
assert loader.count(orig2) == 1, "Unexpected Godot stream tracker pattern"
loader = loader.replace(orig2, "return " + orig2)
(world / f"{ENGINE}.js").write_text(loader)
for suffix in (".audio.worklet.js", ".audio.position.worklet.js"):
    shutil.copyfile(target / f"game{suffix}", world / f"{ENGINE}{suffix}")
shutil.copyfile(repo / "godot" / "geography-v3.json", world.parent / "assets" / "geography-v3.json")
wasm_bytes = None if (world / f"boot-v26.0.json").exists() else (target / "game.wasm").read_bytes()
split_assets(world, wasm_bytes, pck_path.read_bytes())
print("Web build chunks generated cleanly in", world)
PYEOF

if [[ -n "$KEYSTORE" && -f "$KEYSTORE" && -n "$KEYSTORE_PASS" ]]; then
  if [[ -z "$KEY_ALIAS" ]]; then
    KEY_ALIAS="$(keytool -list -keystore "$KEYSTORE" -storepass "$KEYSTORE_PASS" 2>/dev/null | grep -m1 'PrivateKeyEntry' | cut -d, -f1 || true)"
  fi
  echo "=== [4/5] Exporting & signing Android APKs (alias=${KEY_ALIAS}) ==="
  for entry in "Android Parallel:Parallel" "Android Parallel ARM64:ARM64"; do
    PRESET="${entry%%:*}"
    SUFFIX="${entry##*:}"
    RAW_APK="$WORK_DIR/unsigned-${SUFFIX}.apk"
    MERGED_APK="$WORK_DIR/merged-${SUFFIX}.apk"
    ALIGNED_APK="$WORK_DIR/aligned-${SUFFIX}.apk"
    FINAL_APK="$OUT_DIR/TouhouTravel-v${VERSION}-${SUFFIX}.apk"
    godot --headless --path "$REPO_ROOT/godot" --export-release "$PRESET" "$RAW_APK"
    if [[ -n "$MEILING_APK" && -f "$MEILING_APK" ]]; then
      echo "Injecting licensed Meiling assets into Android ${SUFFIX} APK..."
      python3 "$REPO_ROOT/tools/merge_meiling_apk.py" "$MEILING_APK" "$RAW_APK" "$MERGED_APK"
    else
      cp "$RAW_APK" "$MERGED_APK"
    fi
    "$BUILD_TOOLS/zipalign" -P 16 -f 4 "$MERGED_APK" "$ALIGNED_APK"
    "$BUILD_TOOLS/apksigner" sign \
      --ks "$KEYSTORE" \
      --ks-key-alias "$KEY_ALIAS" \
      --ks-pass "pass:$KEYSTORE_PASS" \
      --out "$FINAL_APK" \
      "$ALIGNED_APK"
    "$BUILD_TOOLS/apksigner" verify "$FINAL_APK"
    "$BUILD_TOOLS/zipalign" -c -P 16 4 "$FINAL_APK"
    echo "Signed Android APK ready: $FINAL_APK ($(du -h "$FINAL_APK" | cut -f1))"
  done
else
  echo "=== [4/5] Skipping Android signing (set KEYSTORE and KEYSTORE_PASS to sign APKs) ==="
fi

echo "=== [5/5] Writing SHA-256 checksums ==="
rm -f "$OUT_DIR"/*.idsig
(cd "$OUT_DIR" && sha256sum TouhouTravel-v${VERSION}-*.zip TouhouTravel-v${VERSION}-*.apk 2>/dev/null > "TouhouTravel-v${VERSION}-SHA256SUMS.txt" || true)
cat "$OUT_DIR/TouhouTravel-v${VERSION}-SHA256SUMS.txt"
