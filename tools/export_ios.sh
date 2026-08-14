#!/usr/bin/env bash
# 导出 iOS Xcode 工程并打开，便于装到真机试玩。
# 用法：
#   ./tools/export_ios.sh
#   TEAM_ID=XXXXXXXXXX ./tools/export_ios.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

GODOT="${GODOT:-$HOME/Applications/Godot/Godot.app/Contents/MacOS/Godot}"
PRESET="${PRESET:-iOS}"
OUT_DIR="$ROOT/ios_export"
OUT_PROJ="$OUT_DIR/OrbitalLine.xcodeproj"
PRESETS="$ROOT/export_presets.cfg"
BUNDLE_ID="com.zjw.orbitalline"

if [[ ! -x "$GODOT" ]]; then
  echo "找不到 Godot：$GODOT"
  echo "请设置 GODOT=/path/to/Godot"
  exit 1
fi

if [[ ! -f "$PRESETS" ]]; then
  echo "缺少 export_presets.cfg"
  exit 1
fi

# Team ID：优先环境变量，否则尝试从已有配置读取
TEAM_ID="${TEAM_ID:-}"
if [[ -z "$TEAM_ID" ]]; then
  TEAM_ID="$(sed -n 's/^application\/app_store_team_id="\(.*\)"/\1/p' "$PRESETS" | head -1)"
fi

if [[ -z "$TEAM_ID" || "$TEAM_ID" == "REPLACE_ME" ]]; then
  cat <<EOF
还差一步：填写 Apple Team ID

1. 打开 Xcode → Settings → Accounts → 登录 Apple ID
2. 选中账号，右侧 Team 旁有一串 Team ID（10 位左右）
3. 再运行：

   TEAM_ID=你的TeamID ./tools/export_ios.sh

或在 Godot 里打开 Project → Export → iOS，把 App Store Team ID 填上后保存，再重新运行本脚本。
EOF
  exit 1
fi

# 写回 Team ID / Bundle ID（不改动其他项）
python3 - <<PY
from pathlib import Path
p = Path("$PRESETS")
text = p.read_text(encoding="utf-8")
import re
text = re.sub(r'application/app_store_team_id="[^"]*"', 'application/app_store_team_id="$TEAM_ID"', text)
text = re.sub(r'application/bundle_identifier="[^"]*"', 'application/bundle_identifier="$BUNDLE_ID"', text)
text = re.sub(r'application/export_project_only=(true|false)', 'application/export_project_only=true', text)
p.write_text(text, encoding="utf-8")
print("Team ID = $TEAM_ID")
print("Bundle ID = $BUNDLE_ID")
PY

mkdir -p "$OUT_DIR"
rm -rf "$OUT_DIR"/*

echo "正在用 Godot 导出 iOS 工程…"
"$GODOT" --headless --path "$ROOT" --export-debug "$PRESET" "$OUT_PROJ"

# 兼容不同导出目录结构
PROJ="$(find "$OUT_DIR" -name "*.xcodeproj" -maxdepth 3 | head -1 || true)"
if [[ -z "$PROJ" ]]; then
  echo "导出完成，但没找到 .xcodeproj，请检查 $OUT_DIR"
  ls -la "$OUT_DIR" || true
  exit 1
fi

echo "导出成功：$PROJ"
echo "正在打开 Xcode…"
open "$PROJ"

cat <<EOF

接下来在 Xcode 里：
1. 顶部选中你的 iPhone
2. Signing & Capabilities → 勾选 Automatically manage signing → Team 选你的账号
3. 点 ▶ Run 安装到手机
4. 手机：设置 → 通用 → VPN与设备管理 → 信任开发者

Bundle ID: $BUNDLE_ID
EOF
