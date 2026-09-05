#!/usr/bin/env bash
# pm-auth.sh — 使用 AppKey 完成 PinMe CLI 认证（离线/无浏览器方案）
#
# 背景：`pinme login` 需打开官网浏览器授权，可能受网络白名单限制。
#       `pinme set-appkey` 使用 AppKey 走 API，不依赖官网页面，可在受限网络完成。
# 本脚本自动从项目 .env 或环境变量读取 AppKey，并注入 pinme 完成认证。
#
# 凭据来源（优先级由高到低）：
#   1. 环境变量 Pinme_Account_AppKey
#   2. 由 PINME_ENV_FILE / PM_PROJECT_ROOT 指定的 .env 文件
#   3. 当前/上层目录中的 .env
#
# 用法：
#   pm-auth.sh                 # 认证（已认证则跳过）
#   pm-auth.sh --force         # 强制重新认证（切换账户）
#   PINME_ENV_FILE=/path/.env pm-auth.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pm-lib.sh
source "$SCRIPT_DIR/pm-lib.sh"

ensure_auth "${1:-}" || exit 1

# 打印认证结果（脱敏）
echo ""
echo "[pm-auth] 当前认证账户："
pinme show-appkey 2>&1 | sed -E 's/([A-Za-z0-9]{6})[A-Za-z0-9._-]+([A-Za-z0-9]{4})/\1***\2/g' || true
