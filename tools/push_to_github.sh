#!/usr/bin/env bash
# 创建 GitHub 仓库 firstgame 并推送（需已 gh auth login）
set -euo pipefail
cd "$(dirname "$0")/.."

GH="${GH_BIN:-gh}"
USER="${GITHUB_USER:-zhengjinwei-china}"
REPO="firstgame"

if ! command -v "$GH" >/dev/null 2>&1; then
  echo "请先安装 GitHub CLI: https://cli.github.com/"
  exit 1
fi

"$GH" auth status || { echo "请先运行: gh auth login"; exit 1; }

if ! "$GH" repo view "${USER}/${REPO}" >/dev/null 2>&1; then
  "$GH" repo create "$REPO" --public --description "Orbital Line / 轨道防线 — Godot 4.7 竖屏塔防"
fi
if ! git remote get-url origin >/dev/null 2>&1; then
  git remote add origin "https://github.com/${USER}/${REPO}.git"
else
  git remote set-url origin "https://github.com/${USER}/${REPO}.git"
fi

git push -u origin main
echo "Done: https://github.com/${USER}/${REPO}"
