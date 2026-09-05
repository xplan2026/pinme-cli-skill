#!/usr/bin/env bash
# pm-status.sh — 只读状态检查（不消耗账户余额）
#
# 显示：认证状态、钱包余额、已绑定域名、上传历史
# 全部为只读命令（show-appkey / wallet / my-domains / list）
#
# 用法：
#   pm-status.sh                  # 查看全部状态
#   pm-status.sh auth             # 仅认证状态
#   pm-status.sh wallet           # 仅钱包余额
#   pm-status.sh domains          # 仅已绑定域名
#   pm-status.sh history          # 仅上传历史

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pm-lib.sh
source "$SCRIPT_DIR/pm-lib.sh"

section="${1:-all}"

require_pinme || exit 1

show_auth() {
  pm_banner "认证状态 (show-appkey)"
  pinme show-appkey 2>&1 || true
  echo ""
}

show_wallet() {
  pm_banner "钱包余额 (wallet)"
  pinme wallet 2>&1 || true
  echo ""
}

show_domains() {
  pm_banner "已绑定域名 (my-domains)"
  pinme my-domains 2>&1 || true
  echo ""
}

show_history() {
  pm_banner "上传历史 (list)"
  pinme list 2>&1 || true
  echo ""
}

case "$section" in
  auth)    show_auth ;;
  wallet)  show_wallet ;;
  domains) show_domains ;;
  history) show_history ;;
  all)
    show_auth
    show_wallet
    show_domains
    show_history
    ;;
  *)
    echo "用法: $0 [auth|wallet|domains|history|all]" >&2
    exit 1
    ;;
esac
