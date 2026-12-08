#!/usr/bin/env bash
set -euo pipefail

# 上传本地 Android APK 到 dev 服务器的 /uploads 静态目录，并输出可直接下载的 URL。
# 默认上传最新 release APK；也可以显式传入 APK 路径：
#   bash scripts/upload_apk_to_dev_server.sh build/app/outputs/apk/release/xxx.apk

SSH_TARGET="${SSH_TARGET:-hesi}"
REMOTE_DIR="${REMOTE_DIR:-/opt/ecareai-server/dev/data/uploads/app/android}"
#BASE_URL="${BASE_URL:-http://221.237.11.62:11088/uploads/app/android}"
BASE_URL="${BASE_URL:-http://192.168.110.127:11088/uploads/app/android}"
APK_PATH="${1:-}"

if [[ -z "$APK_PATH" ]]; then
  APK_PATH="$(
    find build/app/outputs/apk/release -type f -name '*.apk' -print0 2>/dev/null \
      | xargs -0 ls -t 2>/dev/null \
      | head -n 1
  )"
fi

if [[ -z "$APK_PATH" ]]; then
  APK_PATH="$(
    find build/app/outputs/flutter-apk -type f -name 'app-release.apk' -print0 2>/dev/null \
      | xargs -0 ls -t 2>/dev/null \
      | head -n 1
  )"
fi

if [[ -z "$APK_PATH" || ! -f "$APK_PATH" ]]; then
  echo "未找到 APK，请先执行 flutter build apk --release，或传入 APK 路径。" >&2
  exit 1
fi

APK_BASENAME="$(basename "$APK_PATH")"
VERSION="$(printf '%s' "$APK_BASENAME" | grep -Eo 'v[0-9]+([.][0-9]+)+' | head -n 1 || true)"
BUILD_TIME="$(printf '%s' "$APK_BASENAME" | grep -Eo '[0-9]{12}' | tail -n 1 || true)"
NOW="$(date +%Y%m%d%H%M%S)"
REMOTE_NAME="ecare-ai-${VERSION:-release}-${BUILD_TIME:-$NOW}.apk"

echo "APK: $APK_PATH"
echo "上传目标: $SSH_TARGET:$REMOTE_DIR/$REMOTE_NAME"

ssh "$SSH_TARGET" "mkdir -p '$REMOTE_DIR'"
scp "$APK_PATH" "$SSH_TARGET:$REMOTE_DIR/$REMOTE_NAME"

DOWNLOAD_URL="${BASE_URL%/}/$REMOTE_NAME"
echo
echo "下载地址:"
echo "$DOWNLOAD_URL"
