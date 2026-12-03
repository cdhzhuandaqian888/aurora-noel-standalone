#!/usr/bin/env bash
# 极光圣诞 · 本地预览启动脚本（macOS / Linux）
set -e
cd "$(dirname "$0")"

if ! command -v python3 >/dev/null 2>&1; then
  echo "需要 Python 3 才能启动本地服务器。"
  echo "macOS:  brew install python3   /   Linux:  sudo apt install python3"
  exit 1
fi

exec python3 serve.py
